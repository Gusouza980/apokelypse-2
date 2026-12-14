-- Regressão da etapa 04. A etapa 05 bloqueia a escrita da prévia.
-- Restaura as permissões antigas exclusivamente dentro desta transação revertida.
begin;
grant execute on function public.save_preview_progress(bigint,uuid,jsonb) to authenticated;
grant execute on function game_api.save_preview(bigint,uuid,jsonb) to authenticated;
set local plpgsql.check_asserts = on;
select set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
select set_config('test.other',gen_random_uuid()::text,true);
insert into auth.users(id,email_confirmed_at,is_anonymous)
values(auth.uid(),now(),false),(current_setting('test.other')::uuid,now(),false);
do $$
begin
    assert not has_function_privilege('anon','public.save_preview_progress(bigint,uuid,jsonb)','execute');
    assert not has_table_privilege('authenticated','game.preview_progress','update');
end $$;
set local role authenticated;
do $$
declare
    player uuid := auth.uid();
    op uuid := gen_random_uuid();
    patch jsonb := '{"coins":450,"tickets":{"t1":1,"t10":0},"owned":{"4":{},"7":{}},
        "partner":7,"pupg":{"7":{"speed":1}},"ach":{"first":400},"regions":{"kanto":{}},
        "stats":{"runs":1,"totalKills":30,"bestTime":61,"bestLevel":5,"pulls":0,"shinies":0,"coinsEarned":20}}';
    result jsonb;
    bad jsonb;
begin
    assert public.bootstrap_player('new')->>'revision' = '1';
    result := public.save_preview_progress(1,op,patch);
    assert result = '{"status":"saved","revision":2}'::jsonb;
    assert public.save_preview_progress(1,op,patch) = result;
    assert public.save_preview_progress(1,gen_random_uuid(),patch)->>'status' = 'conflict';
    assert public.save_preview_progress(2,op,'{"coins":1}')->>'status' = 'conflict';
    foreach bad in array array['{"tcg":{"cards":{"base1-1":999}}}'::jsonb,
        '{"user_id":"other"}','{"created":1}','{"coins":-1}','{"tickets":{"t1":-1}}',
        '{"owned":{"4":{}}}','{"partner":12}','{"stats":{"runs":0}}'] loop
        begin
            perform public.save_preview_progress(2,gen_random_uuid(),bad);
            raise exception 'invalid accepted';
        exception when raise_exception then
            assert sqlerrm in ('protected_section','invalid_amount','invalid_tickets','invalid_owned','invalid_partner','invalid_stats');
        end;
    end loop;
    assert public.save_preview_progress(2,gen_random_uuid(),'{"bag":{"mint":1}}')->>'revision' = '3';
    result := public.bootstrap_player('inspect');
    assert result->>'revision' = '3' and result->'state' @> patch;
    assert result #>> '{state,bag,mint}' = '1' and result->'cards' = '{}'::jsonb;
    assert (select state->>'coins' = '500' from public.player_progress where user_id = player);
    perform set_config('request.jwt.claim.sub',current_setting('test.other'),true);
    assert public.bootstrap_player('inspect')->>'status' = 'empty';
    assert public.bootstrap_player('new') #>> '{state,coins}' = '500';
    assert public.save_preview_progress(1,op,'{"coins":420}')->>'revision' = '2';
    perform set_config('request.jwt.claim.sub',player::text,true);
    assert public.bootstrap_player('inspect') #>> '{state,coins}' = '450';
end $$;
rollback;
