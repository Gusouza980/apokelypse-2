-- Alterações da prévia são recuperáveis sem perder a base confiada no vínculo.
create table game.preview_progress (
    user_id uuid primary key references public.player_progress(user_id),
    sections jsonb not null check (jsonb_typeof(sections) = 'object' and not sections ? 'tcg'),
    last_operation uuid not null,
    last_hash bytea not null
);
alter table game.preview_progress enable row level security;
revoke all on game.preview_progress from public, anon, authenticated;

-- O bootstrap já adquire o mesmo lock de transação usado na escrita.
create function game_api.load_player(action text, legacy jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := auth.uid();
    result jsonb;
begin
    if uid is null then raise insufficient_privilege; end if;
    result := game_api.bootstrap(action, legacy);
    if result->>'status' <> 'ready' then return result; end if;
    return result || (
        select jsonb_build_object('revision',p.revision,
            'state',p.state || coalesce(b.sections,'{}'::jsonb))
        from public.player_progress p left join game.preview_progress b using (user_id)
        where p.user_id = uid
    );
end $$;
revoke all on function game_api.load_player(text,jsonb) from public, anon;
grant execute on function game_api.load_player(text,jsonb) to authenticated;
create or replace function public.bootstrap_player(action text, legacy jsonb default null)
returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.load_player(action,legacy) $$;
revoke execute on function game_api.bootstrap(text,jsonb) from authenticated;

create function game_api.save_preview(expected bigint, operation uuid, changes jsonb)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := auth.uid();
    rev bigint;
    original jsonb;
    prior game.preview_progress%rowtype;
    current_doc jsonb;
    merged jsonb;
    digest bytea;
    item record;
    field text;
begin
    if uid is null then raise insufficient_privilege; end if;
    if expected is null or operation is null or jsonb_typeof(changes) is distinct from 'object'
       or changes = '{}'::jsonb or octet_length(changes::text) > 4194304 then
        raise exception 'invalid_change';
    end if;
    perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
    select revision,state into rev,original from public.player_progress where user_id = uid for update;
    if not found then raise exception 'missing_player'; end if;
    select * into prior from game.preview_progress where user_id = uid;
    digest := sha256(convert_to(changes::text,'UTF8'));
    if prior.last_operation = operation and prior.last_hash = digest and expected = rev - 1 then
        return jsonb_build_object('status','saved','revision',rev);
    end if;
    if expected <> rev or prior.last_operation = operation then
        return jsonb_build_object('status','conflict','revision',rev);
    end if;
    current_doc := original || coalesce(prior.sections,'{}'::jsonb);
    for item in select * from jsonb_each(changes) loop
        if item.key in ('coins','partner') then
            if jsonb_typeof(item.value) <> 'number' or item.value::text !~ '^[0-9]{1,10}$'
                or item.value::bigint > 2147483647 then raise exception 'invalid_amount'; end if;
        elsif item.key in ('owned','seen','shiny','shinyOff','skins','skinPick','tickets',
            'pupg','tupg','pstart','pstart2','pbond','mstones','mseq','pdiff','pmastery',
            'pmasteryXp','pmasteryOver','bag','tms','ptm','pnat','ptraitOwn','ptraitSel',
            'tmbuy','regions','stats','legends','missions','ach','evoMoves') then
            if jsonb_typeof(item.value) <> 'object' then raise exception 'invalid_section'; end if;
        else
            raise exception 'protected_section';
        end if;
    end loop;
    if changes ? 'tickets' then
        foreach field in array array['t1','t10'] loop
            if jsonb_typeof(changes->'tickets'->field) is distinct from 'number'
                or changes->'tickets'->>field !~ '^[0-9]{1,9}$' then raise exception 'invalid_tickets'; end if;
        end loop;
    end if;
    if changes ? 'stats' then
        foreach field in array array['runs','bestTime','bestLevel','totalKills','pulls','coinsEarned','shinies'] loop
            if jsonb_typeof(changes->'stats'->field) is distinct from 'number'
                or changes->'stats'->>field !~ '^[0-9]{1,15}$'
                or (changes->'stats'->>field)::bigint < coalesce((current_doc->'stats'->>field)::bigint,0)
                then raise exception 'invalid_stats'; end if;
        end loop;
    end if;
    if changes ? 'owned' then
        if exists(select from jsonb_each(changes->'owned') e where e.key !~ '^[1-9][0-9]{0,5}$'
            or jsonb_typeof(e.value) <> 'object')
            or exists(select from jsonb_object_keys(current_doc->'owned') k where not (changes->'owned' ? k))
            then raise exception 'invalid_owned'; end if;
    end if;
    if changes ? 'partner' and not (coalesce(changes->'owned',current_doc->'owned') ? (changes->>'partner'))
        then raise exception 'invalid_partner'; end if;
    merged := coalesce(prior.sections,'{}'::jsonb) || changes ||
        jsonb_build_object('updated',floor(extract(epoch from clock_timestamp())*1000)::bigint);
    if octet_length((original || merged)::text) > 4194304 then raise exception 'progress_too_large'; end if;
    insert into game.preview_progress(user_id,sections,last_operation,last_hash)
        values(uid,merged,operation,digest)
        on conflict (user_id) do update set sections = excluded.sections,
            last_operation = excluded.last_operation, last_hash = excluded.last_hash;
    update public.player_progress set revision = revision + 1, updated_at = clock_timestamp()
        where user_id = uid returning revision into rev;
    return jsonb_build_object('status','saved','revision',rev);
end $$;
revoke all on function game_api.save_preview(bigint,uuid,jsonb) from public, anon;
grant execute on function game_api.save_preview(bigint,uuid,jsonb) to authenticated;
create function public.save_preview_progress(expected bigint, operation uuid, changes jsonb)
returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.save_preview(expected,operation,changes) $$;
revoke all on function public.save_preview_progress(bigint,uuid,jsonb) from public, anon;
grant execute on function public.save_preview_progress(bigint,uuid,jsonb) to authenticated;
