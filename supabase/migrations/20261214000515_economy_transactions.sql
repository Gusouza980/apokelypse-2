-- A prévia anterior não tem saldos confiáveis. Exigir revisão em vez de mesclar.
do $$
begin
    if exists (select from game.preview_progress) then raise exception 'preview_review_required'; end if;
end $$;
revoke all on function public.save_preview_progress(bigint,uuid,jsonb) from public, anon, authenticated;
revoke all on function game_api.save_preview(bigint,uuid,jsonb) from public, anon, authenticated;

create table game.economy_state (
    user_id uuid primary key references public.player_progress(user_id),
    meta jsonb not null default '{}',
    last_result jsonb not null
);
create table game.economy_log (
    user_id uuid not null references public.player_progress(user_id),
    operation uuid not null,
    revision bigint not null,
    fingerprint text not null,
    recorded_at timestamptz not null default now(),
    details jsonb not null,
    primary key(user_id,operation),
    unique(user_id,revision)
);
alter table game.economy_state enable row level security;
alter table game.economy_log enable row level security;
revoke all on game.economy_state, game.economy_log from public, anon, authenticated;
grant usage on schema game to service_role;
grant select,insert,update on game.economy_state to service_role;
grant select,insert on game.economy_log to service_role;
grant select,update on public.player_progress to service_role;
grant select,insert on public.card_instances to service_role;

-- Somente a Edge Function pode ler e confirmar uma transação econômica.
create function public.economy_read(player uuid, op uuid, fingerprint text)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
    p public.player_progress%rowtype;
    e game.economy_state%rowtype;
    prior game.economy_log%rowtype;
    cards jsonb;
begin
    select * into strict p from public.player_progress where user_id=player;
    select * into e from game.economy_state where user_id=player;
    select * into prior from game.economy_log where user_id=player and operation=op;
    if found then
        if prior.fingerprint = economy_read.fingerprint and prior.revision = p.revision then
            return jsonb_build_object('replay',e.last_result);
        end if;
        return jsonb_build_object('replay',jsonb_build_object('status','conflict'));
    end if;
    select coalesce(jsonb_object_agg(card_id,n),'{}'::jsonb) into cards
    from (select card_id,count(*) n from public.card_instances where owner_id=player group by card_id) q;
    return jsonb_build_object('revision',p.revision,'state',p.state,'meta',coalesce(e.meta,'{}'::jsonb),
        'cards',cards,'now',floor(extract(epoch from clock_timestamp())*1000)::bigint);
end $$;

create function public.economy_commit(player uuid, op uuid, fingerprint text, expected bigint,
    doc jsonb, metadata jsonb, result jsonb, details jsonb, issuance jsonb)
returns jsonb language plpgsql security invoker set search_path = ''
as $$
declare
    p public.player_progress%rowtype;
    prior game.economy_log%rowtype;
    response jsonb;
    old_run jsonb;
begin
    perform pg_advisory_xact_lock(hashtextextended(player::text,0));
    select * into strict p from public.player_progress where user_id=player for update;
    select * into prior from game.economy_log where user_id=player and operation=op;
    if found and prior.fingerprint = economy_commit.fingerprint and prior.revision = p.revision then
        return (select last_result from game.economy_state where user_id=player);
    end if;
    if found or expected is distinct from p.revision then return '{"status":"conflict"}'; end if;
    if doc->'created' is distinct from p.state->'created' or doc->'v' is distinct from p.state->'v'
        or octet_length(doc::text)>4194304 or jsonb_typeof(issuance) <> 'array'
        or jsonb_array_length(issuance)>3 then raise exception 'invalid_commit'; end if;
    if jsonb_array_length(issuance)>0 then
        select meta->'run' into old_run from game.economy_state where user_id=player;
        if old_run->>'id' is null or metadata ? 'run' or old_run->>'id' is distinct from details->>'victory'
            then raise exception 'invalid_victory'; end if;
        insert into public.card_instances (card_id,owner_id,original_owner_id,source,operation_id,copy_index,acquired_at)
        select id,player,player,'victory_chest',(old_run->>'id')::uuid,idx-1,now()
        from jsonb_array_elements_text(issuance) with ordinality as t(id,idx);
    end if;
    response := result || jsonb_build_object('status','saved','revision',expected+1);
    insert into game.economy_log(user_id,operation,revision,fingerprint,details)
        values(player,op,expected+1,fingerprint,details);
    insert into game.economy_state(user_id,meta,last_result) values(player,metadata,response)
        on conflict(user_id) do update set meta=excluded.meta,last_result=excluded.last_result;
    update public.player_progress set revision=expected+1,state=doc,updated_at=now() where user_id=player;
    return response;
end $$;
revoke all on function public.economy_read(uuid,uuid,text),
    public.economy_commit(uuid,uuid,text,bigint,jsonb,jsonb,jsonb,jsonb,jsonb) from public,anon,authenticated;
grant execute on function public.economy_read(uuid,uuid,text),
    public.economy_commit(uuid,uuid,text,bigint,jsonb,jsonb,jsonb,jsonb,jsonb) to service_role;
