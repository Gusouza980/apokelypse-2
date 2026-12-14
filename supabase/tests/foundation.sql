begin;
set local plpgsql.check_asserts = on;
select set_config('request.jwt.claim.sub', gen_random_uuid()::text, true);
select set_config('test.other', gen_random_uuid()::text, true);
insert into auth.users (id) values (auth.uid()), (current_setting('test.other')::uuid);
insert into public.player_progress (user_id, state)
    values (auth.uid(), '{}'), (current_setting('test.other')::uuid, '{}');
insert into public.card_instances
    (serial_no, card_id, owner_id, original_owner_id, source, operation_id, copy_index)
    overriding system value
    select -row_number() over (), 'base1-1', user_id, user_id, 'beta_migration', user_id, 0
    from public.player_progress where user_id in (auth.uid(), current_setting('test.other')::uuid);

do $$
declare
    fingerprint bytea := sha256(gen_random_uuid()::text::bytea);
begin
    assert not has_table_privilege('anon','public.player_progress','select');
    assert not has_any_column_privilege('anon','public.card_instances','select');
    assert not has_schema_privilege('authenticated','game','usage');
    assert not has_any_column_privilege('authenticated','public.card_instances','insert,update');
    assert not has_any_column_privilege('authenticated','public.player_progress','insert,update');
    assert not has_table_privilege('authenticated','public.player_progress','delete,truncate');
    assert not has_table_privilege('authenticated','public.card_instances','delete,truncate');
    insert into game.beta_imports values (auth.uid(), fingerprint, 1);
    begin
        insert into game.beta_imports values (auth.uid(), sha256(fingerprint), 1);
        raise exception 'second import';
    exception when unique_violation then null;
    end;
    begin
        insert into game.beta_imports values (current_setting('test.other')::uuid, fingerprint, 1);
        raise exception 'reused save';
    exception when unique_violation then null;
    end;
    begin
        insert into public.card_instances
            (serial_no, card_id, owner_id, original_owner_id, source, operation_id, copy_index)
            overriding system value values (-3,'base1-1',auth.uid(),auth.uid(),'beta_migration',auth.uid(),0);
        raise exception 'duplicate issuance';
    exception when unique_violation then null;
    end;
    begin
        update public.player_progress set state = '{"tcg":{"cards":{}}}' where user_id = auth.uid();
        raise exception 'duplicated inventory';
    exception when check_violation then null;
    end;
end $$;

set local role authenticated;
do $$
begin
    assert (select count(*) = 1 and bool_and(user_id = auth.uid()) from public.player_progress);
    assert (select count(id) = 1 and bool_and(owner_id = auth.uid()) from public.card_instances);
end $$;
rollback;
