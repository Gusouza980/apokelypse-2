-- Online 08 — chat privado entre amigos (docs/plans/2026-12-13-online-chat.md). Só acrescenta.
create table game.messages (
    id bigint generated always as identity primary key,
    sender uuid not null references game.profiles(user_id),
    recipient uuid not null references game.profiles(user_id),
    body text not null check (length(body) <= 300),
    card_id text references game.card_catalog(card_id),
    operation uuid not null,
    sent_at timestamptz not null default now(),
    read_at timestamptz,
    unique (sender, operation),
    check (sender <> recipient),
    check (body <> '' or card_id is not null)
);
create index on game.messages (least(sender,recipient), greatest(sender,recipient), id);
create index on game.messages (recipient) where read_at is null;
create index on game.messages (sender, sent_at);
-- A denúncia guarda uma cópia da mensagem e das 10 anteriores: a conversa é podada, a denúncia não.
create table game.reports (
    id bigint generated always as identity primary key,
    reporter uuid not null references game.profiles(user_id),
    reported uuid not null references game.profiles(user_id),
    message_id bigint not null,
    reason text not null check (length(reason) <= 200),
    context jsonb not null,
    created_at timestamptz not null default now(),
    unique (reporter, message_id)
);
create table game.mutes (
    user_id uuid not null references game.profiles(user_id),
    other uuid not null references game.profiles(user_id),
    primary key (user_id, other)
);
alter table game.messages enable row level security;
alter table game.reports enable row level security;
alter table game.mutes enable row level security;
revoke all on game.messages, game.reports, game.mutes from public, anon, authenticated;

-- Amigo com quem se pode conversar; null para não amigo, bloqueado, removido ou apelido inexistente.
create function game_api.chat_peer(uid uuid, name text)
returns uuid language sql stable security definer set search_path = ''
as $$
    select p.user_id from game.profiles p
    join game.friendships f on f.status = 'ok' and f.user_a = least(uid,p.user_id) and f.user_b = greatest(uid,p.user_id)
    where p.user_id = game_api.find_player(uid, name)
$$;

create function game_api.message_json(m game.messages, uid uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
    select jsonb_build_object('id', m.id, 'mine', m.sender = uid, 'body', m.body, 'card_id', m.card_id,
        'sent_at', floor(extract(epoch from m.sent_at))::bigint)
$$;

create function game_api.chat_send(nickname text, body text, card text, operation uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    peer uuid := game_api.chat_peer(uid, nickname);
    words text := btrim(coalesce(body, ''));
    sent game.messages%rowtype;
begin
    if peer is null then return '{"error":"not_friend"}'; end if;
    perform game_api.lock_pair(uid, peer);
    -- Reenvio do mesmo pedido devolve a mensagem já gravada.
    select * into sent from game.messages m where m.sender = uid and m.operation = chat_send.operation;
    if found then return jsonb_build_object('message', game_api.message_json(sent, uid)); end if;
    if length(words) > 300 or words ~ '[[:cntrl:]]' or (words = '' and card is null) or operation is null then
        return '{"error":"message_invalid"}';
    end if;
    if card is not null and not exists (select from public.card_instances c where c.owner_id = uid and c.card_id = card) then
        return '{"error":"card_not_owned"}';
    end if;
    if (select count(*) from game.messages m where m.sender = uid and m.sent_at > now() - interval '1 minute') >= 20 then
        return '{"error":"too_fast"}';
    end if;
    insert into game.messages(sender,recipient,body,card_id,operation)
    values(uid, peer, words, card, chat_send.operation) returning * into sent;
    delete from game.messages m where least(m.sender,m.recipient) = least(uid,peer)
        and greatest(m.sender,m.recipient) = greatest(uid,peer)
        and m.id <= (select o.id from game.messages o where least(o.sender,o.recipient) = least(uid,peer)
            and greatest(o.sender,o.recipient) = greatest(uid,peer) order by o.id desc offset 200 limit 1);
    return jsonb_build_object('message', game_api.message_json(sent, uid));
end $$;

create function game_api.chat_fetch(nickname text, after_id bigint)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    peer uuid := game_api.chat_peer(uid, nickname);
begin
    if peer is null then return '{"error":"not_friend"}'; end if;
    return jsonb_build_object(
        'muted', exists (select from game.mutes where user_id = uid and other = peer),
        'messages', (select coalesce(jsonb_agg(game_api.message_json(m, uid) order by m.id), '[]'::jsonb)
            from game.messages m where least(m.sender,m.recipient) = least(uid,peer)
                and greatest(m.sender,m.recipient) = greatest(uid,peer) and m.id > coalesce(after_id, 0)));
end $$;

create function game_api.chat_mark_read(nickname text, up_to bigint)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    peer uuid := game_api.chat_peer(uid, nickname);
begin
    if peer is null then return '{"error":"not_friend"}'; end if;
    update game.messages m set read_at = now()
        where m.recipient = uid and m.sender = peer and m.id <= up_to and m.read_at is null;
    return '{"ok":true}';
end $$;

-- Só de amigos; o total não soma quem está silenciado.
create function game_api.chat_unread()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    rows jsonb;
begin
    select coalesce(jsonb_agg(jsonb_build_object('nickname', p.nickname, 'count', u.total, 'last_id', u.last_id,
        'muted', exists (select from game.mutes x where x.user_id = uid and x.other = u.sender))
        order by u.last_id desc), '[]'::jsonb) into rows
    from (select m.sender, count(*) as total, max(m.id) as last_id from game.messages m
        where m.recipient = uid and m.read_at is null group by m.sender) u
    join game.profiles p on p.user_id = u.sender
    join game.friendships f on f.status = 'ok' and f.user_a = least(uid,u.sender) and f.user_b = greatest(uid,u.sender);
    return jsonb_build_object('unread', rows);
end $$;

create function game_api.chat_report(message_id bigint, reason text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    target game.messages%rowtype;
begin
    perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
    select * into target from game.messages m where m.id = chat_report.message_id and m.recipient = uid;
    if not found then return '{"error":"message_not_found"}'; end if;
    if (select count(*) from game.reports r where r.reporter = uid and r.created_at > now() - interval '1 day') >= 20 then
        return '{"error":"report_limit"}';
    end if;
    insert into game.reports(reporter,reported,message_id,reason,context)
    select uid, target.sender, target.id, left(btrim(coalesce(reason,'')), 200),
        jsonb_agg(jsonb_build_object('id',t.id,'sender',t.sender,'body',t.body,'card_id',t.card_id,'sent_at',t.sent_at) order by t.id)
    from (select * from game.messages m where least(m.sender,m.recipient) = least(uid,target.sender)
        and greatest(m.sender,m.recipient) = greatest(uid,target.sender) and m.id <= target.id
        order by m.id desc limit 11) t
    on conflict do nothing;
    return '{"ok":true}';
end $$;

create function game_api.chat_mute(nickname text, muted boolean)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    peer uuid := game_api.chat_peer(uid, nickname);
begin
    if peer is null then return '{"error":"not_friend"}'; end if;
    if muted then
        insert into game.mutes(user_id,other) values(uid,peer) on conflict do nothing;
    else
        delete from game.mutes m where m.user_id = uid and m.other = peer;
    end if;
    return jsonb_build_object('muted', coalesce(muted, false));
end $$;

revoke all on function game_api.chat_peer(uuid,text), game_api.message_json(game.messages,uuid),
    game_api.chat_send(text,text,text,uuid), game_api.chat_fetch(text,bigint), game_api.chat_mark_read(text,bigint),
    game_api.chat_unread(), game_api.chat_report(bigint,text), game_api.chat_mute(text,boolean)
    from public, anon, authenticated;
grant execute on function game_api.chat_send(text,text,text,uuid), game_api.chat_fetch(text,bigint),
    game_api.chat_mark_read(text,bigint), game_api.chat_unread(), game_api.chat_report(bigint,text),
    game_api.chat_mute(text,boolean) to authenticated;

create function public.chat_send(nickname text, body text, card text, operation uuid) returns jsonb
language sql security invoker set search_path = '' as $$ select game_api.chat_send(nickname, body, card, operation) $$;
create function public.chat_fetch(nickname text, after_id bigint) returns jsonb
language sql security invoker set search_path = '' as $$ select game_api.chat_fetch(nickname, after_id) $$;
create function public.chat_mark_read(nickname text, up_to bigint) returns jsonb
language sql security invoker set search_path = '' as $$ select game_api.chat_mark_read(nickname, up_to) $$;
create function public.chat_unread() returns jsonb
language sql security invoker set search_path = '' as $$ select game_api.chat_unread() $$;
create function public.chat_report(message_id bigint, reason text) returns jsonb
language sql security invoker set search_path = '' as $$ select game_api.chat_report(message_id, reason) $$;
create function public.chat_mute(nickname text, muted boolean) returns jsonb
language sql security invoker set search_path = '' as $$ select game_api.chat_mute(nickname, muted) $$;
revoke all on function public.chat_send(text,text,text,uuid), public.chat_fetch(text,bigint),
    public.chat_mark_read(text,bigint), public.chat_unread(), public.chat_report(bigint,text),
    public.chat_mute(text,boolean) from public, anon;
grant execute on function public.chat_send(text,text,text,uuid), public.chat_fetch(text,bigint),
    public.chat_mark_read(text,bigint), public.chat_unread(), public.chat_report(bigint,text),
    public.chat_mute(text,boolean) to authenticated;
