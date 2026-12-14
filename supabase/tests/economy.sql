begin;
set local plpgsql.check_asserts = on;
select set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
insert into auth.users(id,email_confirmed_at,is_anonymous) values(auth.uid(),now(),false);
select public.bootstrap_player('new');
do $$
begin
    assert not has_function_privilege('authenticated','public.economy_read(uuid,uuid,text)','execute');
    assert not has_function_privilege('anon','public.economy_commit(uuid,uuid,text,bigint,jsonb,jsonb,jsonb,jsonb,jsonb)','execute');
    assert not has_function_privilege('authenticated','public.economy_commit(uuid,uuid,text,bigint,jsonb,jsonb,jsonb,jsonb,jsonb)','execute');
    assert not has_function_privilege('authenticated','public.save_preview_progress(bigint,uuid,jsonb)','execute');
end $$;
set local role service_role;
do $$
declare
    uid uuid := auth.uid();
    op uuid := gen_random_uuid();
    run uuid := gen_random_uuid();
    doc jsonb := public.economy_read(uid,op,'a')->'state';
    answer jsonb;
begin
    assert doc->>'coins' = '500';
    answer := public.economy_commit(uid,op,'a',1,doc,jsonb_build_object('run',jsonb_build_object('id',run)),'{}','{}','[]');
    assert answer->>'revision' = '2';
    assert public.economy_read(uid,op,'a')->'replay'=answer;
    assert public.economy_read(uid,op,'x')#>>'{replay,status}'='conflict';
    assert public.economy_commit(uid,gen_random_uuid(),'a',1,doc,'{}','{}','{}','[]')->>'status'='conflict';
    op := gen_random_uuid();
    begin
        perform public.economy_commit(uid,op,'b',2,doc,'{}','{}',jsonb_build_object('victory',run),'["base1-1","invalid"]');
        raise exception 'invalid accepted';
    exception when foreign_key_violation then null; end;
    assert public.economy_read(uid,op,'b')->'cards'='{}'::jsonb;
    answer := public.economy_commit(uid,op,'b',2,doc,'{}','{}',jsonb_build_object('victory',run),'["base1-1","base1-1"]');
    assert answer->>'revision'='3';
    assert public.economy_commit(uid,op,'b',2,doc,'{}','{}',jsonb_build_object('victory',run),'["base1-1","base1-1"]')=answer;
    assert public.economy_read(uid,gen_random_uuid(),'c')#>>'{cards,base1-1}'='2';
    assert (select count(*)=2 from game.economy_log where user_id=uid);
end $$;
reset role;
do $$ begin assert public.bootstrap_player('inspect')#>>'{cards,base1-1,count}'='2'; end $$;
rollback;
