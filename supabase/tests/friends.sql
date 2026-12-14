-- Online 07. Rodar com privilégios administrativos em sessão isolada; tudo é revertido.
begin;
set local plpgsql.check_asserts = on;
select set_config('test.a',gen_random_uuid()::text,true), set_config('test.b',gen_random_uuid()::text,true),
    set_config('test.c',gen_random_uuid()::text,true);
insert into auth.users(id,email_confirmed_at,is_anonymous)
select current_setting('test.' || k)::uuid, now(), false from unnest(array['a','b','c']) k;
insert into public.player_progress(user_id,state)
select current_setting('test.' || k)::uuid, '{"partner":7}' from unnest(array['a','b','c']) k;
insert into game.profiles(user_id,nickname,nickname_key)
select current_setting('test.' || k)::uuid, 'Zz_Teste_' || k, 'zz_teste_' || k from unnest(array['a','b','c']) k;
do $$
declare t text;
begin
    foreach t in array array['friendships','blocks','friend_request_log','presence'] loop
        assert not has_table_privilege('authenticated','game.' || t,'select'), t;
        assert not has_table_privilege('anon','game.' || t,'select'), t;
    end loop;
    assert not has_function_privilege('anon','public.friends_list()','execute');
    assert not has_function_privilege('authenticated','game_api.profile_public(uuid)','execute');
    assert not has_function_privilege('authenticated','game_api.friends_doc(uuid)','execute');
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.a'),true);
set local role authenticated;
do $$
declare
    a text := current_setting('test.a');
    b text := current_setting('test.b');
    c text := current_setting('test.c');
    r jsonb;
begin
    assert public.friend_request('ninguem_aqui')->>'error' = 'player_not_found';
    assert public.friend_request('zz_teste_a')->>'error' = 'friend_self';
    assert public.presence_beat(false,4,false,'')->>'friends' = '0';
    r := public.friend_request('ZZ_TESTE_B');
    assert r->'outgoing' = '["Zz_Teste_b"]' and r->'friends' = '[]', r::text;
    assert public.friend_accept('zz_teste_b')->>'error' = 'request_not_found', 'aceitar o próprio pedido';
    assert public.friend_profile('zz_teste_b')->>'error' = 'not_friend', 'pendente não lê';
    -- cancelar
    assert public.friend_remove('zz_teste_b')->'outgoing' = '[]';
    r := public.friend_request('zz_teste_b');
    -- recusar
    perform set_config('request.jwt.claim.sub',b,true);
    assert public.friends_list()->'incoming' = '["Zz_Teste_a"]';
    assert public.friend_remove('zz_teste_a')->'incoming' = '[]';
    -- pedido cruzado vira amizade
    perform set_config('request.jwt.claim.sub',a,true);
    perform public.friend_request('zz_teste_b');
    perform set_config('request.jwt.claim.sub',b,true);
    r := public.friend_request('zz_teste_a');
    assert jsonb_array_length(r->'friends') = 1 and r->'incoming' = '[]' and r->'outgoing' = '[]', r::text;
    assert r->'friends'->0->>'online' = 'false' and r->'friends'->0->>'dex' = '7', r::text;
    assert public.presence_beat(true,25,true,'x')->>'friends' = '1';
    perform set_config('request.jwt.claim.sub',a,true);
    r := public.friends_list()->'friends'->0;
    assert r->>'online' = 'true' and r->>'playing' = 'true' and r->>'dex' = '25' and r->>'shiny' = 'true', r::text;
    r := public.friend_profile('zz_teste_b');
    assert r->>'nickname' = 'Zz_Teste_b' and r ? 'showcase' and r ? 'total_copies' and not r ? 'beta_cards', r::text;
    assert public.my_profile() ? 'beta_cards' and public.my_profile()->>'nickname' = 'Zz_Teste_a';
    perform set_config('request.jwt.claim.sub',c,true);
    assert public.friend_profile('zz_teste_b')->>'error' = 'not_friend', 'estranho';
    assert public.friends_list()->'friends' = '[]';
end $$;
reset role;
update game.presence set last_seen = now() - interval '151 seconds';
set local role authenticated;
do $$
declare
    a text := current_setting('test.a');
    b text := current_setting('test.b');
    r jsonb;
begin
    perform set_config('request.jwt.claim.sub',a,true);
    r := public.friends_list()->'friends'->0;
    assert r->>'online' = 'false' and r->>'playing' = 'false' and (r->>'seen_ago')::int >= 151, r::text;
    -- remover
    assert public.friend_remove('zz_teste_b')->'friends' = '[]';
    perform public.friend_request('zz_teste_b');
    perform set_config('request.jwt.claim.sub',b,true);
    assert jsonb_array_length(public.friend_accept('zz_teste_a')->'friends') = 1;
    -- bloquear
    r := public.block('zz_teste_a');
    assert r->'friends' = '[]' and r->'blocked' = '["Zz_Teste_a"]', r::text;
    assert public.friend_request('zz_teste_a')->>'error' = 'blocked_by_you';
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.friend_request('zz_teste_b') = public.friend_request('ninguem_aqui'), 'bloqueio = não existe';
    assert public.block('zz_teste_b') = public.block('ninguem_aqui');
    assert public.friend_profile('zz_teste_b') = public.friend_profile('ninguem_aqui');
    assert public.friend_accept('zz_teste_b') = public.friend_accept('ninguem_aqui');
    assert public.friends_list()->'friends' = '[]' and public.friends_list()->'blocked' = '[]';
    perform public.unblock('zz_teste_b');
    assert public.friend_request('zz_teste_b')->>'error' = 'player_not_found', 'só o dono desbloqueia';
    perform set_config('request.jwt.claim.sub',b,true);
    assert public.unblock('zz_teste_a')->'blocked' = '[]';
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.friend_request('zz_teste_b')->'outgoing' = '["Zz_Teste_b"]';
    -- limite por hora (conta também as tentativas que falham)
    perform set_config('request.jwt.claim.sub',current_setting('test.c'),true);
    for i in 1..30 loop assert public.friend_request('ninguem_aqui')->>'error' = 'player_not_found', i::text; end loop;
    assert public.friend_request('zz_teste_a')->>'error' = 'rate_limited';
end $$;
select 'FRIENDS_OK' as result;
rollback;
