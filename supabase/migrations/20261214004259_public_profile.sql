-- Online 06 — perfil público e vitrine (docs/plans/2026-12-13-online-profile.md). Só acrescenta.
create table game.profiles (
    user_id uuid primary key references public.player_progress(user_id),
    nickname text not null check (nickname ~ '^[A-Za-z0-9_ÁÀÂÃÉÊÍÓÔÕÚÜÇÑáàâãéêíóôõúüçñ]{3,16}$'),
    nickname_key text not null unique check (nickname_key = lower(nickname)),
    showcase uuid[] not null default '{}' check (cardinality(showcase) <= 6),
    created_at timestamptz not null default now()
);
alter table game.profiles enable row level security;
revoke all on game.profiles from public, anon, authenticated;

-- Identidade de todas as RPCs sociais: conta confirmada e com progresso.
create function game_api.require_player()
returns uuid language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := auth.uid();
begin
    if uid is null or not exists (select from auth.users u where u.id = uid
        and u.email_confirmed_at is not null and not u.is_anonymous)
        or not exists (select from public.player_progress p where p.user_id = uid) then
        raise exception 'authentication_required' using errcode = '42501';
    end if;
    return uid;
end $$;

create function game_api.my_profile()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    me game.profiles%rowtype;
    shown jsonb;
begin
    select * into me from game.profiles where user_id = uid;
    -- Só o que ainda é do jogador: uma carta que saiu da conta some da vitrine.
    select coalesce(jsonb_agg(jsonb_build_object('id',c.id,'card_id',c.card_id,'serial_no',c.serial_no,
        'beta',c.source = 'beta_migration') order by s.n), '[]'::jsonb) into shown
    from unnest(me.showcase) with ordinality as s(id,n)
    join public.card_instances c on c.id = s.id and c.owner_id = uid;
    return jsonb_build_object(
        'nickname', me.nickname,
        'showcase', shown,
        'unique_cards', (select count(distinct card_id) from public.card_instances where owner_id = uid),
        'total_copies', (select count(*) from public.card_instances where owner_id = uid),
        'catalog_total', (select count(*) from game.card_catalog),
        'runs', (select coalesce((state->'stats'->>'runs')::bigint, 0) from public.player_progress where user_id = uid),
        'beta_cards', (select coalesce(jsonb_agg(distinct card_id), '[]'::jsonb) from public.card_instances
            where owner_id = uid and source = 'beta_migration'));
end $$;

create function game_api.claim_nickname(name text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    current_name text;
begin
    perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
    select nickname into current_name from game.profiles where user_id = uid;
    if found then
        -- Reenvio do mesmo pedido não é erro; trocar de apelido não existe.
        if current_name is distinct from name then raise exception 'profile_exists'; end if;
        return game_api.my_profile();
    end if;
    if name is null or name !~ '^[A-Za-z0-9_ÁÀÂÃÉÊÍÓÔÕÚÜÇÑáàâãéêíóôõúüçñ]{3,16}$' then
        raise exception 'nickname_invalid';
    end if;
    begin
        insert into game.profiles(user_id,nickname,nickname_key) values(uid,name,lower(name));
    exception when unique_violation then
        raise exception 'nickname_taken';
    end;
    return game_api.my_profile();
end $$;

create function game_api.set_showcase(instances uuid[])
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    wanted integer := cardinality(instances);
begin
    perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
    if not exists (select from game.profiles where user_id = uid) then raise exception 'profile_required'; end if;
    if instances is null or wanted > 6
        or (select count(*) from public.card_instances where owner_id = uid and id = any(instances)) <> wanted then
        raise exception 'showcase_invalid';
    end if;
    update game.profiles set showcase = instances where user_id = uid;
    return game_api.my_profile();
end $$;

create function game_api.my_copies(card text)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
begin
    return (select coalesce(jsonb_agg(jsonb_build_object('id',id,'card_id',card_id,'serial_no',serial_no,
        'beta',source = 'beta_migration') order by serial_no), '[]'::jsonb)
        from public.card_instances where owner_id = uid and card_id = card);
end $$;

revoke all on function game_api.require_player(), game_api.my_profile(), game_api.claim_nickname(text),
    game_api.set_showcase(uuid[]), game_api.my_copies(text) from public, anon, authenticated;
grant execute on function game_api.my_profile(), game_api.claim_nickname(text),
    game_api.set_showcase(uuid[]), game_api.my_copies(text) to authenticated;

create function public.my_profile()
returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.my_profile() $$;
create function public.claim_nickname(name text)
returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.claim_nickname(name) $$;
create function public.set_showcase(instances uuid[])
returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.set_showcase(instances) $$;
create function public.my_copies(card text)
returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.my_copies(card) $$;
revoke all on function public.my_profile(), public.claim_nickname(text), public.set_showcase(uuid[]),
    public.my_copies(text) from public, anon;
grant execute on function public.my_profile(), public.claim_nickname(text), public.set_showcase(uuid[]),
    public.my_copies(text) to authenticated;
