-- Online 10. Rodar com privilégios administrativos em sessão isolada; tudo é revertido.
begin;
set local plpgsql.check_asserts = on;
select set_config('test.a',gen_random_uuid()::text,true), set_config('test.b',gen_random_uuid()::text,true),
    set_config('test.c',gen_random_uuid()::text,true);
insert into auth.users(id,email_confirmed_at,is_anonymous)
select current_setting('test.' || k)::uuid, now(), false from unnest(array['a','b','c']) k;
insert into public.player_progress(user_id,state)
select current_setting('test.' || k)::uuid, '{}' from unnest(array['a','b','c']) k;
insert into game.profiles(user_id,nickname,nickname_key)
select current_setting('test.' || k)::uuid, 'Zz_Teste_' || k, 'zz_teste_' || k from unnest(array['a','b','c']) k;
-- a–b amigos há 2 dias; a–c amigos agora
insert into game.friendships(user_a,user_b,requested_by,status,accepted_at)
select least(x,y), greatest(x,y), x, 'ok', now() - age from (values
    (current_setting('test.a')::uuid, current_setting('test.b')::uuid, interval '2 days'),
    (current_setting('test.a')::uuid, current_setting('test.c')::uuid, interval '0')) v(x,y,age);
-- a: 2× base1-1; b: 2× base1-3, 1× base1-4; c: 2× base1-3
insert into public.card_instances(card_id,owner_id,original_owner_id,source,operation_id,copy_index)
select v.card, current_setting('test.' || v.k)::uuid, current_setting('test.' || v.k)::uuid, 'victory_chest', gen_random_uuid(), i
from (values ('a','base1-1',2),('b','base1-3',2),('b','base1-4',1),('c','base1-3',2)) v(k,card,n), generate_series(1,v.n) i;
do $$
begin
    assert not has_table_privilege('authenticated','game.wishlist','select');
    assert not has_table_privilege('anon','game.wishlist','select');
    assert not has_function_privilege('anon','public.wish_list(text)','execute');
    assert not has_function_privilege('authenticated','game_api.wishes(uuid)','execute');
end $$;
set local role authenticated;
do $$
declare
    a text := current_setting('test.a');
    b text := current_setting('test.b');
    c text := current_setting('test.c');
    r jsonb;
begin
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.wish_set('base1-1', true)->>'error' = 'already_owned';
    assert public.wish_set('nada-0', true)->>'error' = 'card_unknown';
    assert public.wish_set('base1-3', true)->'wishes' = '["base1-3"]';
    assert public.wish_set('base1-3', true)->'wishes' = '["base1-3"]', 'repetir não duplica';
    perform public.wish_set('base1-4', true);
    for i in 5..22 loop r := public.wish_set('base1-' || i, true); assert r ? 'wishes', i || ' ' || r::text; end loop;
    assert jsonb_array_length(public.wish_list()->'wishes') = 20;
    assert public.wish_set('base1-23', true)->>'error' = 'wish_limit';
    for i in 5..22 loop perform public.wish_set('base1-' || i, false); end loop;
    assert jsonb_array_length(public.wish_list()->'wishes') = 2;
    -- sugestões: só b (c é amizade nova); base1-4 é a última cópia de b e fica de fora
    r := public.trade_suggestions()->'suggestions';
    assert jsonb_array_length(r) = 1 and r->0->>'nickname' = 'Zz_Teste_b' and r->0->'get' = '["base1-3"]'
        and r->0->'give' = '[{"card_id":"base1-1","wished":false}]', r::text;
    -- quem vê a lista
    perform set_config('request.jwt.claim.sub',b,true);
    assert jsonb_array_length(public.wish_list('zz_teste_a')->'wishes') = 2;
    perform public.wish_set('base1-1', true);
    assert public.wish_list('zz_teste_c')->>'error' = 'not_friend';
    perform set_config('request.jwt.claim.sub',c,true);
    assert public.wish_list('zz_teste_b')->>'error' = 'not_friend';
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.trade_suggestions()->'suggestions'->0->'give'->0->>'wished' = 'true';
    -- a sugestão passa nas regras da troca
    r := public.trade_options('zz_teste_b');
    assert public.trade_propose('zz_teste_b','base1-1','base1-3',(r->'mine'->0->>'serial_no')::bigint,
        (r->'theirs'->0->>'serial_no')::bigint, gen_random_uuid()) ? 'trades';
    -- a única repetida ficou reservada: nada mais a oferecer
    assert public.trade_suggestions()->'suggestions'->0->'give' = '[]';
    perform set_config('request.jwt.claim.sub',b,true);
    r := public.trade_accept(((public.trades_list()->'trades'->0->>'id'))::bigint, gen_random_uuid());
    assert r ? 'trades', r::text;
    -- as cartas desejadas saem das duas listas
    assert public.wish_list()->'wishes' = '[]';
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.wish_list()->'wishes' = '["base1-4"]';
end $$;
reset role;
-- baú (inserção) também tira da lista
insert into public.card_instances(card_id,owner_id,original_owner_id,source,operation_id,copy_index)
values('base1-4',current_setting('test.a')::uuid,current_setting('test.a')::uuid,'victory_chest',gen_random_uuid(),0);
do $$
begin
    assert not exists (select from game.wishlist where user_id = current_setting('test.a')::uuid);
end $$;
select 'WISHLIST_OK' as result;
rollback;
