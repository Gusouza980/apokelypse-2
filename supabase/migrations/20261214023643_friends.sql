-- Online 07 — amigos e presença (docs/plans/2026-12-13-online-friends.md). Só acrescenta.
create table game.friendships (
    user_a uuid not null references game.profiles(user_id),
    user_b uuid not null references game.profiles(user_id),
    requested_by uuid not null,
    status text not null default 'pending' check (status in ('pending','ok')),
    created_at timestamptz not null default now(),
    accepted_at timestamptz,
    primary key (user_a, user_b),
    check (user_a < user_b),
    check (requested_by in (user_a, user_b))
);
create index on game.friendships(user_b);
create table game.blocks (
    blocker uuid not null references game.profiles(user_id),
    blocked uuid not null references game.profiles(user_id),
    created_at timestamptz not null default now(),
    primary key (blocker, blocked),
    check (blocker <> blocked)
);
create index on game.blocks(blocked);
create table game.friend_request_log (
    user_id uuid not null references game.profiles(user_id),
    at timestamptz not null default now()
);
create index on game.friend_request_log(user_id, at);
-- dex, shiny e skin são só o desenho do avatar, declarado pelo cliente.
create table game.presence (
    user_id uuid primary key references game.profiles(user_id),
    last_seen timestamptz not null,
    playing boolean not null default false,
    dex integer not null check (dex between 1 and 1025),
    shiny boolean not null default false,
    skin text not null default '' check (length(skin) <= 40)
);
alter table game.friendships enable row level security;
alter table game.blocks enable row level security;
alter table game.friend_request_log enable row level security;
alter table game.presence enable row level security;
revoke all on game.friendships, game.blocks, game.friend_request_log, game.presence from public, anon, authenticated;

-- O que um perfil mostra a quem pode vê-lo (o dono e os amigos).
create function game_api.profile_public(target uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    me game.profiles%rowtype;
    shown jsonb;
begin
    select * into me from game.profiles where user_id = target;
    select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'card_id',c.card_id,'serial_no',c.serial_no,
        'beta',c.source = 'beta_migration') order by s.n), '[]'::jsonb) into shown
    from unnest(me.showcase) with ordinality as s(id,n)
    join public.card_instances c on c.id = s.id and c.owner_id = target;
    return jsonb_build_object(
        'nickname', me.nickname,
        'showcase', shown,
        'unique_cards', (select count(distinct card_id) from public.card_instances where owner_id = target),
        'total_copies', (select count(*) from public.card_instances where owner_id = target),
        'catalog_total', (select count(*) from game.card_catalog),
        'runs', (select coalesce((state->'stats'->>'runs')::bigint, 0) from public.player_progress where user_id = target));
end $$;

create or replace function game_api.my_profile()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
begin
    return game_api.profile_public(uid) || jsonb_build_object('beta_cards',
        (select coalesce(jsonb_agg(distinct card_id), '[]'::jsonb) from public.card_instances
            where owner_id = uid and source = 'beta_migration'));
end $$;

create function game_api.avatar(target uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
    select jsonb_build_object(
        'nickname', p.nickname,
        'online', coalesce(s.last_seen > now() - interval '150 seconds', false),
        'playing', coalesce(s.playing and s.last_seen > now() - interval '150 seconds', false),
        'dex', coalesce(s.dex, (g.state->>'partner')::integer, 4),
        'shiny', coalesce(s.shiny, false),
        'skin', coalesce(s.skin, ''),
        'seen_ago', floor(extract(epoch from now() - s.last_seen))::bigint)
    from game.profiles p
    join public.player_progress g on g.user_id = p.user_id
    left join game.presence s on s.user_id = p.user_id
    where p.user_id = target
$$;

create function game_api.friends_doc(uid uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
    with pairs as (
        select case when user_a = uid then user_b else user_a end as other, status, requested_by
        from game.friendships where uid in (user_a, user_b)
    )
    select jsonb_build_object(
        'friends', (select coalesce(jsonb_agg(a.doc order by (a.doc->>'online')::boolean desc, lower(a.doc->>'nickname')), '[]'::jsonb)
            from (select game_api.avatar(other) as doc from pairs where status = 'ok') a),
        'incoming', (select coalesce(jsonb_agg(p.nickname order by p.nickname_key), '[]'::jsonb)
            from pairs join game.profiles p on p.user_id = other where status = 'pending' and requested_by <> uid),
        'outgoing', (select coalesce(jsonb_agg(p.nickname order by p.nickname_key), '[]'::jsonb)
            from pairs join game.profiles p on p.user_id = other where status = 'pending' and requested_by = uid),
        'blocked', (select coalesce(jsonb_agg(p.nickname order by p.nickname_key), '[]'::jsonb)
            from game.blocks b join game.profiles p on p.user_id = b.blocked where b.blocker = uid))
$$;

-- Apelido → conta. Quem bloqueou `uid` é indistinguível de quem não existe.
create function game_api.find_player(uid uuid, name text)
returns uuid language sql stable security definer set search_path = ''
as $$
    select p.user_id from game.profiles p where p.nickname_key = lower(name)
        and not exists (select from game.blocks b where b.blocker = p.user_id and b.blocked = uid)
$$;

create function game_api.lock_pair(a uuid, b uuid)
returns void language plpgsql security definer set search_path = ''
as $$
begin
    perform pg_advisory_xact_lock(hashtextextended(least(a,b)::text, 0));
    perform pg_advisory_xact_lock(hashtextextended(greatest(a,b)::text, 0));
end $$;

create function game_api.friend_count(target uuid)
returns bigint language sql stable security definer set search_path = ''
as $$ select count(*) from game.friendships where status = 'ok' and target in (user_a, user_b) $$;

create function game_api.friends_list()
returns jsonb language sql stable security definer set search_path = ''
as $$ select game_api.friends_doc(game_api.require_player()) $$;

-- Recusas voltam como {"error":...}, sem exceção: o registro do limite por hora precisa ficar gravado.
create function game_api.friend_request(nickname text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    target uuid;
    pair game.friendships%rowtype;
begin
    if not exists (select from game.profiles where user_id = uid) then
        return '{"error":"profile_required"}';
    end if;
    target := game_api.find_player(uid, nickname);
    perform game_api.lock_pair(uid, coalesce(target, uid));
    delete from game.friend_request_log l where l.user_id = uid and l.at <= now() - interval '1 hour';
    if (select count(*) from game.friend_request_log l where l.user_id = uid) >= 30 then
        return '{"error":"rate_limited"}';
    end if;
    insert into game.friend_request_log(user_id) values(uid);
    if target is null then return '{"error":"player_not_found"}'; end if;
    if target = uid then return '{"error":"friend_self"}'; end if;
    if exists (select from game.blocks where blocker = uid and blocked = target) then
        return '{"error":"blocked_by_you"}';
    end if;
    select * into pair from game.friendships where user_a = least(uid,target) and user_b = greatest(uid,target);
    if found then
        if pair.status = 'pending' and pair.requested_by = target then
            if game_api.friend_count(uid) >= 100 or game_api.friend_count(target) >= 100 then
                return '{"error":"friend_limit"}';
            end if;
            update game.friendships set status = 'ok', accepted_at = now()
                where user_a = pair.user_a and user_b = pair.user_b;
        end if;
    else
        if game_api.friend_count(uid) >= 100 or game_api.friend_count(target) >= 100 then
            return '{"error":"friend_limit"}';
        end if;
        if (select count(*) from game.friendships where status = 'pending' and requested_by = uid) >= 50 then
            return '{"error":"request_limit"}';
        end if;
        insert into game.friendships(user_a,user_b,requested_by) values(least(uid,target), greatest(uid,target), uid);
    end if;
    return game_api.friends_doc(uid);
end $$;

create function game_api.friend_accept(nickname text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    target uuid := game_api.find_player(uid, nickname);
begin
    if target is null then return '{"error":"request_not_found"}'; end if;
    perform game_api.lock_pair(uid, target);
    if not exists (select from game.friendships where user_a = least(uid,target) and user_b = greatest(uid,target)
        and status = 'pending' and requested_by = target) then
        return '{"error":"request_not_found"}';
    end if;
    if game_api.friend_count(uid) >= 100 or game_api.friend_count(target) >= 100 then
        return '{"error":"friend_limit"}';
    end if;
    update game.friendships set status = 'ok', accepted_at = now()
        where user_a = least(uid,target) and user_b = greatest(uid,target);
    return game_api.friends_doc(uid);
end $$;

-- Recusa, cancela e desfaz.
create function game_api.friend_remove(nickname text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    target uuid := (select user_id from game.profiles p where p.nickname_key = lower(friend_remove.nickname));
begin
    if target is not null then
        perform game_api.lock_pair(uid, target);
        delete from game.friendships where user_a = least(uid,target) and user_b = greatest(uid,target);
    end if;
    return game_api.friends_doc(uid);
end $$;

create function game_api.block(nickname text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    target uuid := game_api.find_player(uid, nickname);
begin
    if not exists (select from game.profiles where user_id = uid) then
        return '{"error":"profile_required"}';
    end if;
    if target is null then return '{"error":"player_not_found"}'; end if;
    if target = uid then return '{"error":"friend_self"}'; end if;
    perform game_api.lock_pair(uid, target);
    if (select count(*) from game.blocks where blocker = uid) >= 500 then return '{"error":"block_limit"}'; end if;
    insert into game.blocks(blocker,blocked) values(uid,target) on conflict do nothing;
    delete from game.friendships where user_a = least(uid,target) and user_b = greatest(uid,target);
    return game_api.friends_doc(uid);
end $$;

create function game_api.unblock(nickname text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
begin
    delete from game.blocks b using game.profiles p
        where b.blocker = uid and b.blocked = p.user_id and p.nickname_key = lower(unblock.nickname);
    return game_api.friends_doc(uid);
end $$;

create function game_api.friend_profile(nickname text)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    target uuid := game_api.find_player(uid, nickname);
begin
    if target is null or not exists (select from game.friendships where status = 'ok'
        and user_a = least(uid,target) and user_b = greatest(uid,target)) then
        return '{"error":"not_friend"}';
    end if;
    return game_api.profile_public(target) || game_api.avatar(target);
end $$;

-- Só quem tem amigo grava presença.
create function game_api.presence_beat(playing boolean, dex integer, shiny boolean, skin text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    total bigint := game_api.friend_count(uid);
begin
    if total > 0 then
        insert into game.presence as p(user_id,last_seen,playing,dex,shiny,skin)
        values(uid, now(), coalesce(presence_beat.playing,false), presence_beat.dex,
            coalesce(presence_beat.shiny,false), coalesce(presence_beat.skin,''))
        on conflict (user_id) do update set last_seen = excluded.last_seen, playing = excluded.playing,
            dex = excluded.dex, shiny = excluded.shiny, skin = excluded.skin;
    end if;
    return jsonb_build_object('friends', total);
end $$;

revoke all on function game_api.profile_public(uuid), game_api.avatar(uuid), game_api.friends_doc(uuid),
    game_api.find_player(uuid,text), game_api.lock_pair(uuid,uuid), game_api.friend_count(uuid),
    game_api.friends_list(), game_api.friend_request(text), game_api.friend_accept(text),
    game_api.friend_remove(text), game_api.block(text), game_api.unblock(text), game_api.friend_profile(text),
    game_api.presence_beat(boolean,integer,boolean,text) from public, anon, authenticated;
grant execute on function game_api.friends_list(), game_api.friend_request(text), game_api.friend_accept(text),
    game_api.friend_remove(text), game_api.block(text), game_api.unblock(text), game_api.friend_profile(text),
    game_api.presence_beat(boolean,integer,boolean,text) to authenticated;

create function public.friends_list() returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.friends_list() $$;
create function public.friend_request(nickname text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.friend_request(nickname) $$;
create function public.friend_accept(nickname text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.friend_accept(nickname) $$;
create function public.friend_remove(nickname text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.friend_remove(nickname) $$;
create function public.block(nickname text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.block(nickname) $$;
create function public.unblock(nickname text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.unblock(nickname) $$;
create function public.friend_profile(nickname text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.friend_profile(nickname) $$;
create function public.presence_beat(playing boolean, dex integer, shiny boolean, skin text) returns jsonb
language sql security invoker set search_path = ''
as $$ select game_api.presence_beat(playing, dex, shiny, skin) $$;
revoke all on function public.friends_list(), public.friend_request(text), public.friend_accept(text),
    public.friend_remove(text), public.block(text), public.unblock(text), public.friend_profile(text),
    public.presence_beat(boolean,integer,boolean,text) from public, anon;
grant execute on function public.friends_list(), public.friend_request(text), public.friend_accept(text),
    public.friend_remove(text), public.block(text), public.unblock(text), public.friend_profile(text),
    public.presence_beat(boolean,integer,boolean,text) to authenticated;
