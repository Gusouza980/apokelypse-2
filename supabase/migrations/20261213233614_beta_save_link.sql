-- Acesso concedido pelo administrador, nunca pelo cliente.
create table game.beta_access (
    user_id uuid primary key references auth.users(id) on delete cascade,
    max_copies integer not null check (max_copies between 0 and 100000),
    expires_at timestamptz not null
);
alter table game.beta_access enable row level security;
revoke all on game.beta_access from public, anon, authenticated;

create schema game_api;
revoke all on schema game_api from public, anon;
grant usage on schema game_api to authenticated;

-- Único ponto de escrita inicial. Sem argumento de identidade nem SQL dinâmico.
create function game_api.bootstrap(action text, legacy jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := auth.uid();
    doc jsonb;
    cards jsonb;
    entry record;
    qty jsonb;
    total integer := 0;
    budget integer;
    stamp bigint := (extract(epoch from now()) * 1000)::bigint;
    digest bytea;
    receipt integer;
    field text;
begin
    if uid is null or not exists (select from auth.users u where u.id = uid
        and u.email_confirmed_at is not null and not u.is_anonymous) then
        raise exception 'authentication_required' using errcode = '42501';
    end if;
    perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
    select state into doc from public.player_progress where user_id = uid;
    if not found then
        if action = 'inspect' then
            return jsonb_build_object('status','empty');
        elsif action = 'new' then
            -- Snapshot de data/balance.json payout.start_coins e SaveGame.new_save v4.
            doc := jsonb_build_object('v',4,'created',stamp,'updated',stamp,'coins',500,
                'owned',jsonb_build_object('4',jsonb_build_object('at',stamp,'from','starter')),
                'starter',4,'partner',4,'legend_legacy',false,'tcg','{"chests_opened":0}'::jsonb);
            insert into public.player_progress(user_id,state) values(uid,doc);
        elsif action = 'link' then
            select max_copies into budget from game.beta_access
                where user_id = uid and expires_at > now() for update;
            if not found then
                raise exception 'beta_access_required';
            end if;
            if legacy is null or octet_length(legacy::text) > 4194304
                or jsonb_typeof(legacy) <> 'object'
                or jsonb_typeof(legacy->'owned') is distinct from 'object'
                or legacy->'owned' = '{}'::jsonb then
                raise exception 'invalid_save';
            end if;
            foreach field in array array['v','created','coins'] loop
                if jsonb_typeof(legacy->field) is distinct from 'number'
                    or legacy->>field !~ '^[0-9]{1,15}$' then
                    raise exception 'invalid_save';
                end if;
            end loop;
            if (legacy->>'coins')::bigint > 2147483647 or (legacy->>'v')::bigint not between 1 and 4 or (legacy->>'created')::bigint = 0 then
                raise exception 'invalid_save';
            end if;
            foreach field in array array['stats','tickets','tcg','shiny','skins','regions','bag','seen','pupg','tupg','shinyOff','skinPick','pstart','pstart2','pbond','mstones','mseq','pdiff','pmastery','pmasteryXp','pmasteryOver','tms','ptm','pnat','ptraitOwn','ptraitSel','tmbuy'] loop
                if legacy ? field and jsonb_typeof(legacy->field) <> 'object' then
                    raise exception 'invalid_save';
                end if;
            end loop;
            if exists (select from jsonb_object_keys(legacy->'owned') k where k !~ '^[1-9][0-9]{0,5}$') then
                raise exception 'invalid_save';
            end if;
            foreach field in array array['t1','t10'] loop
                if (legacy->'tickets') ? field and (jsonb_typeof(legacy->'tickets'->field) <> 'number'
                    or legacy->'tickets'->>field !~ '^[0-9]{1,9}$') then
                    raise exception 'invalid_save';
                end if;
            end loop;
            cards := coalesce(legacy #> '{tcg,cards}', '{}'::jsonb);
            if jsonb_typeof(cards) <> 'object' then
                raise exception 'invalid_cards';
            end if;
            for entry in select * from jsonb_each(cards) loop
                qty := coalesce(entry.value->'count',entry.value);
                if jsonb_typeof(qty) <> 'number' or qty::text !~ '^[0-9]{1,6}$'
                    or not exists(select from game.card_catalog where card_id = entry.key) then
                    raise exception 'invalid_cards';
                end if;
                if jsonb_typeof(entry.value) = 'object' and entry.value ? 'at'
                    and (jsonb_typeof(entry.value->'at') <> 'number'
                         or entry.value->>'at' !~ '^[0-9]{1,15}$') then
                    raise exception 'invalid_cards';
                end if;
                total := total + qty::integer;
                if total > budget then
                    raise exception 'review_copies';
                end if;
            end loop;
            doc := legacy #- '{tcg,cards}';
            digest := sha256(convert_to((legacy - 'updated')::text,'UTF8'));
            insert into public.player_progress(user_id,state) values(uid,doc);
            insert into game.beta_imports(user_id,save_sha256,copy_count)
                values(uid,digest,total) on conflict (save_sha256) do nothing;
            if not found then
                raise exception 'already_linked';
            end if;
            insert into public.card_instances(card_id,owner_id,original_owner_id,source,
                operation_id,copy_index,acquired_at)
            select c.key,uid,uid,'beta_migration',uid,
                row_number() over(order by c.key, n) - 1,
                case when n = 1 then to_timestamp(nullif(c.value->>'at','0')::bigint / 1000.0) end
            from jsonb_each(cards) c
            cross join lateral generate_series(1,coalesce(c.value->'count',c.value)::integer) n;
            get diagnostics receipt = row_count;
            if receipt <> total then
                raise exception 'incomplete_import';
            end if;
            delete from game.beta_access where user_id = uid;
        else
            raise exception 'invalid_action';
        end if;
    end if;
    select copy_count into receipt from game.beta_imports where user_id = uid;
    select coalesce(jsonb_object_agg(card_id, jsonb_strip_nulls(jsonb_build_object(
        'count',copies,'at',first_at))), '{}'::jsonb) into cards
    from (select card_id,count(*) copies,
        (extract(epoch from min(acquired_at))*1000)::bigint first_at
        from public.card_instances where owner_id = uid group by card_id) counts;
    return jsonb_build_object('status','ready','state',doc,'cards',cards,'imported',receipt);
end $$;

revoke all on function game_api.bootstrap(text,jsonb) from public, anon;
grant execute on function game_api.bootstrap(text,jsonb) to authenticated;
create function public.bootstrap_player(action text, legacy jsonb default null)
returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.bootstrap(action,legacy) $$;
revoke all on function public.bootstrap_player(text,jsonb) from public, anon;
grant execute on function public.bootstrap_player(text,jsonb) to authenticated;
