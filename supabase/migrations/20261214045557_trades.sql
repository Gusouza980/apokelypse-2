-- Online 09 — trocas de cartas (docs/plans/2026-12-13-online-trades.md). Só acrescenta.
create table game.trade_config (
    id boolean primary key default true check (id),
    friend_hours integer not null default 24,
    proposal_hours integer not null default 24,
    open_limit integer not null default 5,
    daily_limit integer not null default 5
);
insert into game.trade_config default values;
-- offered fica reservada enquanto a proposta está aberta; requested não (senão um amigo travaria as cartas do outro).
create table game.trades (
    id bigint generated always as identity primary key,
    proposer uuid not null references game.profiles(user_id),
    recipient uuid not null references game.profiles(user_id),
    offered uuid not null references public.card_instances(id),
    requested uuid not null references public.card_instances(id),
    status text not null default 'open' check (status in ('open','done','declined','cancelled','expired')),
    created_at timestamptz not null default now(),
    expires_at timestamptz not null,
    closed_at timestamptz,
    operation uuid not null,
    accept_operation uuid,
    unique (proposer, operation),
    check (proposer <> recipient)
);
create unique index trades_reserved_idx on game.trades(offered) where status = 'open';
create index on game.trades(proposer, id);
create index on game.trades(recipient, id);
create table game.card_transfers (
    id bigint generated always as identity primary key,
    card_instance uuid not null references public.card_instances(id),
    from_user uuid not null references game.profiles(user_id),
    to_user uuid not null references game.profiles(user_id),
    trade_id bigint not null references game.trades(id),
    at timestamptz not null default now()
);
create index on game.card_transfers(card_instance);
alter table game.trade_config enable row level security;
alter table game.trades enable row level security;
alter table game.card_transfers enable row level security;
revoke all on game.trade_config, game.trades, game.card_transfers from public, anon, authenticated;

-- Desfazer amizade ou bloquear (que também apaga a amizade) cancela as propostas abertas do par.
create function game_api.cancel_pair_trades()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
    update game.trades set status = 'cancelled', closed_at = now() where status = 'open'
        and least(proposer,recipient) = old.user_a and greatest(proposer,recipient) = old.user_b;
    return old;
end $$;
create trigger cancel_trades after delete on game.friendships
    for each row execute function game_api.cancel_pair_trades();

create function game_api.expire_trades(uid uuid)
returns void language sql security definer set search_path = ''
as $$
    update game.trades set status = 'expired', closed_at = expires_at
    where status = 'open' and expires_at <= now() and uid in (proposer, recipient)
$$;

create function game_api.copies(owner uuid, card text)
returns bigint language sql stable security definer set search_path = ''
as $$ select count(*) from public.card_instances where owner_id = owner and card_id = card $$;

-- Exemplar que sairia: o de maior série fora da vitrine e sem reserva. Null quando só resta a última cópia livre.
create function game_api.spare_copy(owner uuid, card text)
returns public.card_instances language sql stable security definer set search_path = ''
as $$
    select c.* from public.card_instances c
    where c.owner_id = owner and c.card_id = card
        and c.id <> all(coalesce((select showcase from game.profiles where user_id = owner), '{}'))
        and not exists (select from game.trades t where t.status = 'open' and t.expires_at > now() and t.offered = c.id)
        and game_api.copies(owner, card) - (select count(*) from game.trades t join public.card_instances r on r.id = t.offered
            where t.status = 'open' and t.expires_at > now() and t.proposer = owner and r.card_id = card) >= 2
    order by c.serial_no desc limit 1
$$;

create function game_api.done_today(uid uuid)
returns bigint language sql stable security definer set search_path = ''
as $$
    select count(*) from game.trades where status = 'done' and uid in (proposer, recipient)
        and (closed_at at time zone 'America/Sao_Paulo')::date = (now() at time zone 'America/Sao_Paulo')::date
$$;

create function game_api.instance_json(instance uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
    select jsonb_build_object('card_id', card_id, 'serial_no', serial_no, 'beta', source = 'beta_migration')
    from public.card_instances where id = instance
$$;

-- Tudo que a aba precisa, inclusive as cartas do próprio jogador, para o álbum acompanhar a troca.
create function game_api.trades_doc(uid uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    cfg game.trade_config%rowtype;
    listed jsonb;
    locked jsonb;
    cards jsonb;
begin
    select * into strict cfg from game.trade_config;
    select coalesce(jsonb_agg(jsonb_build_object('id', t.id, 'nickname', p.nickname, 'sent', t.proposer = uid,
        'status', t.status,
        'give', game_api.instance_json(case when t.proposer = uid then t.offered else t.requested end),
        'get', game_api.instance_json(case when t.proposer = uid then t.requested else t.offered end),
        'expires_at', floor(extract(epoch from t.expires_at))::bigint,
        'closed_at', floor(extract(epoch from t.closed_at))::bigint) order by t.id desc), '[]'::jsonb) into listed
    from (select * from game.trades x where uid in (x.proposer, x.recipient) and x.status = 'open'
        union all
        (select * from game.trades x where uid in (x.proposer, x.recipient) and x.status <> 'open'
            order by x.closed_at desc, x.id desc limit 20)) t
    join game.profiles p on p.user_id = case when t.proposer = uid then t.recipient else t.proposer end;
    select coalesce(jsonb_object_agg(card_id, n), '{}'::jsonb) into locked
    from (select c.card_id, count(*) n from game.trades t join public.card_instances c on c.id = t.offered
        where t.status = 'open' and t.proposer = uid group by c.card_id) q;
    select coalesce(jsonb_object_agg(card_id, jsonb_strip_nulls(jsonb_build_object('count',n,'at',first_at))), '{}'::jsonb)
    into cards from (select card_id, count(*) n, (extract(epoch from min(acquired_at))*1000)::bigint first_at
        from public.card_instances where owner_id = uid group by card_id) q;
    return jsonb_build_object('trades', listed, 'locked', locked, 'cards', cards,
        'done_today', game_api.done_today(uid), 'daily_limit', cfg.daily_limit, 'open_limit', cfg.open_limit);
end $$;

-- Condições para negociar com alguém: devolve o erro, ou null quando pode.
create function game_api.trade_refusal(uid uuid, peer uuid)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    ready timestamptz;
begin
    if peer is null then return '{"error":"not_friend"}'; end if;
    select f.accepted_at + make_interval(hours => c.friend_hours) into ready
    from game.friendships f, game.trade_config c
    where f.user_a = least(uid,peer) and f.user_b = greatest(uid,peer) and f.status = 'ok';
    if not found then return '{"error":"not_friend"}'; end if;
    if ready > now() then
        return jsonb_build_object('error','friendship_new','ready_at',ceil(extract(epoch from ready))::bigint);
    end if;
    return null;
end $$;

create function game_api.trade_options(nickname text)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    peer uuid := game_api.find_player(uid, nickname);
    refusal jsonb := game_api.trade_refusal(uid, peer);
begin
    if refusal is not null then return refusal; end if;
    perform game_api.expire_trades(uid);
    perform game_api.expire_trades(peer);
    return jsonb_build_object(
        'mine', (select coalesce(jsonb_agg(game_api.instance_json(s.id) || jsonb_build_object('copies', q.n) order by q.card_id), '[]'::jsonb)
            from (select card_id, count(*) n from public.card_instances where owner_id = uid group by card_id having count(*) > 1) q,
            lateral game_api.spare_copy(uid, q.card_id) s where s.id is not null),
        'theirs', (select coalesce(jsonb_agg(game_api.instance_json(s.id) || jsonb_build_object('copies', q.n) order by q.card_id), '[]'::jsonb)
            from (select card_id, count(*) n from public.card_instances where owner_id = peer group by card_id having count(*) > 1) q,
            lateral game_api.spare_copy(peer, q.card_id) s where s.id is not null));
end $$;

-- As séries são as que o jogador viu ao confirmar: se o exemplar mudou, recusa em vez de trocar outro.
create function game_api.trade_propose(nickname text, give_card text, want_card text,
    give_serial bigint, want_serial bigint, operation uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    peer uuid := game_api.find_player(uid, nickname);
    cfg game.trade_config%rowtype;
    refusal jsonb;
    mine public.card_instances%rowtype;
    theirs public.card_instances%rowtype;
begin
    if peer is null then return '{"error":"not_friend"}'; end if;
    perform game_api.lock_pair(uid, peer);
    perform game_api.expire_trades(uid);
    perform game_api.expire_trades(peer);
    if exists (select from game.trades t where t.proposer = uid and t.operation = trade_propose.operation) then
        return game_api.trades_doc(uid);
    end if;
    refusal := game_api.trade_refusal(uid, peer);
    if refusal is not null then return refusal; end if;
    select * into strict cfg from game.trade_config;
    if give_card is not distinct from want_card then return '{"error":"same_card"}'; end if;
    if (select count(*) from game.trades t where t.proposer = uid and t.status = 'open') >= cfg.open_limit then
        return '{"error":"open_limit"}';
    end if;
    if game_api.done_today(uid) >= cfg.daily_limit then return '{"error":"daily_limit"}'; end if;
    mine := game_api.spare_copy(uid, give_card);
    theirs := game_api.spare_copy(peer, want_card);
    if mine.id is null or theirs.id is null then return '{"error":"card_unavailable"}'; end if;
    if mine.serial_no is distinct from give_serial or theirs.serial_no is distinct from want_serial then
        return '{"error":"card_changed"}';
    end if;
    insert into game.trades(proposer,recipient,offered,requested,expires_at,operation)
    values(uid, peer, mine.id, theirs.id, now() + make_interval(hours => cfg.proposal_hours), trade_propose.operation);
    return game_api.trades_doc(uid);
end $$;

-- Uma transação só, com o mesmo lock por jogador de economy_commit: revalida tudo e troca os donos.
create function game_api.trade_accept(trade bigint, operation uuid)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    t game.trades%rowtype;
    cfg game.trade_config%rowtype;
    refusal jsonb;
    give public.card_instances%rowtype;
    want public.card_instances%rowtype;
begin
    select * into t from game.trades x where x.id = trade and x.recipient = uid;
    if not found then return '{"error":"trade_not_found"}'; end if;
    perform game_api.lock_pair(t.proposer, t.recipient);
    perform game_api.expire_trades(t.proposer);
    perform game_api.expire_trades(t.recipient);
    select * into strict t from game.trades x where x.id = trade for update;
    if t.status = 'done' and t.accept_operation = trade_accept.operation then return game_api.trades_doc(uid); end if;
    if t.status = 'expired' then return '{"error":"trade_expired"}'; end if;
    if t.status <> 'open' then return '{"error":"trade_closed"}'; end if;
    refusal := game_api.trade_refusal(uid, t.proposer);
    if refusal is not null then return refusal; end if;
    select * into strict cfg from game.trade_config;
    if game_api.done_today(uid) >= cfg.daily_limit then return '{"error":"daily_limit"}'; end if;
    if game_api.done_today(t.proposer) >= cfg.daily_limit then return '{"error":"friend_daily_limit"}'; end if;
    select * into strict give from public.card_instances where id = t.offered for update;
    select * into strict want from public.card_instances where id = t.requested for update;
    if give.owner_id <> t.proposer or want.owner_id <> uid
        or game_api.copies(t.proposer, give.card_id) < 2 or game_api.copies(uid, want.card_id) < 2 then
        return '{"error":"card_unavailable"}';
    end if;
    if exists (select from game.trades x where x.status = 'open' and x.offered = want.id) then
        return '{"error":"card_reserved"}';
    end if;
    update public.card_instances set owner_id = uid where id = give.id;
    update public.card_instances set owner_id = t.proposer where id = want.id;
    insert into game.card_transfers(card_instance,from_user,to_user,trade_id)
    values(give.id, t.proposer, uid, t.id), (want.id, uid, t.proposer, t.id);
    update game.profiles set showcase = array_remove(showcase, give.id) where user_id = t.proposer;
    update game.profiles set showcase = array_remove(showcase, want.id) where user_id = uid;
    update game.trades x set status = 'done', closed_at = now(), accept_operation = trade_accept.operation where x.id = t.id;
    return game_api.trades_doc(uid);
end $$;

-- Recusar (quem recebeu) ou cancelar (quem enviou).
create function game_api.trade_close(trade bigint, mine boolean)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    t game.trades%rowtype;
    wanted text := case when mine then 'cancelled' else 'declined' end;
begin
    select * into t from game.trades x where x.id = trade and uid = case when mine then x.proposer else x.recipient end;
    if not found then return '{"error":"trade_not_found"}'; end if;
    perform game_api.lock_pair(t.proposer, t.recipient);
    perform game_api.expire_trades(uid);
    update game.trades x set status = wanted, closed_at = now() where x.id = trade and x.status = 'open';
    if not found and (select x.status from game.trades x where x.id = trade) <> wanted then
        return '{"error":"trade_closed"}';
    end if;
    return game_api.trades_doc(uid);
end $$;

create function game_api.trades_list()
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
begin
    perform game_api.expire_trades(uid);
    return game_api.trades_doc(uid);
end $$;

create function game_api.card_history(card text)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
begin
    return jsonb_build_object('copies', (select coalesce(jsonb_agg(jsonb_build_object(
        'serial_no', c.serial_no, 'beta', c.source = 'beta_migration',
        'issued_at', floor(extract(epoch from coalesce(c.acquired_at, c.issued_at)))::bigint,
        'trades', (select count(*) from game.card_transfers x where x.card_instance = c.id),
        'locked', exists (select from game.trades t where t.status = 'open' and t.expires_at > now() and t.offered = c.id)
    ) order by c.serial_no), '[]'::jsonb) from public.card_instances c where c.owner_id = uid and c.card_id = card));
end $$;

revoke all on function game_api.cancel_pair_trades(), game_api.expire_trades(uuid), game_api.copies(uuid,text),
    game_api.spare_copy(uuid,text), game_api.done_today(uuid), game_api.instance_json(uuid), game_api.trades_doc(uuid),
    game_api.trade_refusal(uuid,uuid), game_api.trade_options(text), game_api.trade_propose(text,text,text,bigint,bigint,uuid),
    game_api.trade_accept(bigint,uuid), game_api.trade_close(bigint,boolean), game_api.trades_list(),
    game_api.card_history(text) from public, anon, authenticated;
grant execute on function game_api.trade_options(text), game_api.trade_propose(text,text,text,bigint,bigint,uuid),
    game_api.trade_accept(bigint,uuid), game_api.trade_close(bigint,boolean), game_api.trades_list(),
    game_api.card_history(text) to authenticated;

create function public.trade_options(nickname text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.trade_options(nickname) $$;
create function public.trade_propose(nickname text, give_card text, want_card text, give_serial bigint,
    want_serial bigint, operation uuid) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.trade_propose(nickname, give_card, want_card, give_serial, want_serial, operation) $$;
create function public.trade_accept(trade bigint, operation uuid) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.trade_accept(trade, operation) $$;
create function public.trade_decline(trade bigint) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.trade_close(trade, false) $$;
create function public.trade_cancel(trade bigint) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.trade_close(trade, true) $$;
create function public.trades_list() returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.trades_list() $$;
create function public.card_history(card text) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.card_history(card) $$;
revoke all on function public.trade_options(text), public.trade_propose(text,text,text,bigint,bigint,uuid),
    public.trade_accept(bigint,uuid), public.trade_decline(bigint), public.trade_cancel(bigint),
    public.trades_list(), public.card_history(text) from public, anon;
grant execute on function public.trade_options(text), public.trade_propose(text,text,text,bigint,bigint,uuid),
    public.trade_accept(bigint,uuid), public.trade_decline(bigint), public.trade_cancel(bigint),
    public.trades_list(), public.card_history(text) to authenticated;
