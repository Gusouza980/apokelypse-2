begin;
set local plpgsql.check_asserts = on;
select set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
select set_config('test.other',gen_random_uuid()::text,true);
insert into auth.users(id,email_confirmed_at,is_anonymous)
values(auth.uid(),now(),false),(current_setting('test.other')::uuid,now(),false);
insert into game.beta_access values(auth.uid(),3,now()+interval '1 day');
do $$
begin
    assert not has_function_privilege('anon','public.bootstrap_player(text,jsonb)','execute');
end $$;
set local role authenticated;
do $$
declare
    player uuid := auth.uid();
    doc jsonb := jsonb_build_object('v',4,'coins',700,'created',12345,'extra',player,
        'owned','{"4":{}}'::jsonb,'tcg','{"cards":{"base1-1":{"count":2,"at":1734567890123},"base1-2":1},"chests_opened":2}'::jsonb);
    result jsonb;
begin
    assert public.bootstrap_player('inspect')->>'status' = 'empty';
    begin
        perform public.bootstrap_player('link',jsonb_set(doc,'{tcg,cards,unknown}','1'));
        raise exception 'unknown accepted';
    exception when raise_exception then assert sqlerrm = 'invalid_cards'; end;
    begin
        perform public.bootstrap_player('link',jsonb_set(doc,'{tcg,cards,base1-2}','2'));
        raise exception 'over budget';
    exception when raise_exception then assert sqlerrm = 'review_copies'; end;
    assert public.bootstrap_player('inspect')->>'status' = 'empty';
    result := public.bootstrap_player('link',doc);
    assert result->'state' = doc #- '{tcg,cards}';
    assert result->>'imported' = '3';
    assert result #>> '{cards,base1-1,at}' = '1734567890123';
    assert result #>> '{cards,base1-1,count}' = '2';
    assert public.bootstrap_player('new') = result;
    assert public.bootstrap_player('link',doc) = result;
    assert (select count(distinct id) = 3 and count(acquired_at) = 1 from public.card_instances);
    perform set_config('request.jwt.claim.sub',current_setting('test.other'),true);
    assert public.bootstrap_player('inspect')->>'status' = 'empty';
    begin
        perform public.bootstrap_player('link',doc);
        raise exception 'unauthorized';
    exception when raise_exception then assert sqlerrm = 'beta_access_required'; end;
    perform set_config('test.doc',doc::text,true);
end $$;
reset role;
insert into game.beta_access values(auth.uid(),3,now()+interval '1 day');
set local role authenticated;
do $$
declare
    result jsonb;
begin
    begin
        perform public.bootstrap_player('link',current_setting('test.doc')::jsonb || '{"updated":999}'::jsonb);
        raise exception 'duplicate';
    exception when raise_exception then assert sqlerrm = 'already_linked'; end;
    assert public.bootstrap_player('inspect')->>'status' = 'empty';
    result := public.bootstrap_player('new');
    assert result #>> '{state,coins}' = '500' and result->'cards' = '{}'::jsonb;
    assert public.bootstrap_player('link',current_setting('test.doc')::jsonb) = result;
end $$;
rollback;
