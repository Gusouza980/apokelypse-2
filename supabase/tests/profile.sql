-- Online 06. Rodar com privilégios administrativos em sessão isolada; tudo é revertido.
begin;
set local plpgsql.check_asserts = on;
select set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
select set_config('test.other',gen_random_uuid()::text,true);
insert into auth.users(id,email_confirmed_at,is_anonymous)
values(auth.uid(),now(),false),(current_setting('test.other')::uuid,now(),false);
insert into public.player_progress(user_id,state)
values(auth.uid(),'{"stats":{"runs":3}}'),(current_setting('test.other')::uuid,'{}');
insert into public.card_instances(card_id,owner_id,original_owner_id,source,operation_id,copy_index)
select 'base1-' || n, auth.uid(), auth.uid(), 'beta_migration', auth.uid(), n from generate_series(1,8) n;
insert into public.card_instances(card_id,owner_id,original_owner_id,source,operation_id,copy_index)
values('base1-9',current_setting('test.other')::uuid,current_setting('test.other')::uuid,'victory_chest',gen_random_uuid(),0);
select set_config('test.mine',(select string_agg(id::text,',' order by copy_index) from public.card_instances
    where owner_id = auth.uid()),true);
select set_config('test.theirs',(select id::text from public.card_instances
    where owner_id = current_setting('test.other')::uuid),true);
do $$
begin
    assert not has_table_privilege('authenticated','game.profiles','select');
    assert not has_table_privilege('anon','game.profiles','select');
    assert not has_function_privilege('anon','public.my_profile()','execute');
    assert not has_function_privilege('authenticated','game_api.require_player()','execute');
end $$;
set local role authenticated;
do $$
declare
    mine uuid[] := string_to_array(current_setting('test.mine'),',')::uuid[];
    theirs uuid := current_setting('test.theirs')::uuid;
    result jsonb;
    bad text;
begin
    result := public.my_profile();
    assert result->'nickname' = 'null'::jsonb and result->>'total_copies' = '8'
        and result->>'runs' = '3' and jsonb_array_length(result->'beta_cards') = 8, result::text;
    begin
        perform public.set_showcase(mine[1:1]); assert false, 'sem perfil';
    exception when raise_exception then assert sqlerrm = 'profile_required', sqlerrm;
    end;
    foreach bad in array array['ab','nome com espaco','abcdefghijklmnopq','<b>x</b>',''] loop
        begin
            perform public.claim_nickname(bad); assert false, bad;
        exception when raise_exception then assert sqlerrm = 'nickname_invalid', sqlerrm;
        end;
    end loop;
    result := public.claim_nickname('João_Teste');
    assert result->>'nickname' = 'João_Teste';
    assert public.claim_nickname('João_Teste')->>'nickname' = 'João_Teste';
    begin
        perform public.claim_nickname('Outro'); assert false, 'troca';
    exception when raise_exception then assert sqlerrm = 'profile_exists', sqlerrm;
    end;
    result := public.set_showcase(array[mine[2],mine[1]]);
    assert result->'showcase'->0->>'card_id' = 'base1-2' and jsonb_array_length(result->'showcase') = 2, result::text;
    begin
        perform public.set_showcase(array[theirs]); assert false, 'carta alheia';
    exception when raise_exception then assert sqlerrm = 'showcase_invalid', sqlerrm;
    end;
    begin
        perform public.set_showcase(array[mine[1],mine[1]]); assert false, 'repetida';
    exception when raise_exception then assert sqlerrm = 'showcase_invalid', sqlerrm;
    end;
    begin
        perform public.set_showcase(mine[1:7]); assert false, 'sete';
    exception when raise_exception then assert sqlerrm = 'showcase_invalid', sqlerrm;
    end;
    assert jsonb_array_length(public.set_showcase(mine[1:6])->'showcase') = 6;
    assert public.set_showcase('{}')->'showcase' = '[]'::jsonb;
    assert public.my_copies('base1-9') = '[]'::jsonb;
    assert jsonb_array_length(public.my_copies('base1-1')) = 1;
    perform set_config('request.jwt.claim.sub',current_setting('test.other'),true);
    begin
        perform public.claim_nickname('JOÃO_TESTE'); assert false, 'maiúsculas';
    exception when raise_exception then assert sqlerrm = 'nickname_taken', sqlerrm;
    end;
    assert public.my_profile()->>'total_copies' = '1';
    perform set_config('request.jwt.claim.sub',gen_random_uuid()::text,true);
    begin
        perform public.my_profile(); assert false, 'sem conta';
    exception when insufficient_privilege then null;
    end;
end $$;
select 'PROFILE_OK' as result;
rollback;
