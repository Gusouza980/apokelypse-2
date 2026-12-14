-- Online 09. Rodar com privilégios administrativos em sessão isolada; tudo é revertido.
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
-- a–b amigos há 2 dias; c–b amigos agora
insert into game.friendships(user_a,user_b,requested_by,status,accepted_at)
select least(x,y), greatest(x,y), x, 'ok', now() - age from (values
    (current_setting('test.a')::uuid, current_setting('test.b')::uuid, interval '2 days'),
    (current_setting('test.c')::uuid, current_setting('test.b')::uuid, interval '0')) v(x,y,age);
-- a: 8× base1-1, 1× base1-2; b: 8× base1-3, 1× base1-4; c: 2× base1-5
insert into public.card_instances(card_id,owner_id,original_owner_id,source,operation_id,copy_index)
select v.card, current_setting('test.' || v.k)::uuid, current_setting('test.' || v.k)::uuid, 'victory_chest', gen_random_uuid(), i
from (values ('a','base1-1',8),('a','base1-2',1),('b','base1-3',8),('b','base1-4',1),('c','base1-5',2)) v(k,card,n),
    generate_series(1,v.n) i;
update game.profiles set showcase = array[(select id from public.card_instances
    where owner_id = current_setting('test.a')::uuid and card_id = 'base1-1' order by serial_no desc limit 1)]
where user_id = current_setting('test.a')::uuid;
create temp table totals on commit drop as select card_id, count(*) n from public.card_instances group by card_id;
do $$
declare t text;
begin
    foreach t in array array['trade_config','trades','card_transfers'] loop
        assert not has_table_privilege('authenticated','game.' || t,'select'), t;
        assert not has_table_privilege('anon','game.' || t,'select'), t;
    end loop;
    assert not has_function_privilege('anon','public.trades_list()','execute');
    assert not has_function_privilege('authenticated','game_api.trades_doc(uuid)','execute');
    assert not has_table_privilege('authenticated','public.card_instances','update');
end $$;
set local role authenticated;
do $$
declare
    a text := current_setting('test.a');
    b text := current_setting('test.b');
    c text := current_setting('test.c');
    op uuid := gen_random_uuid();
    r jsonb;
    give bigint;
    want bigint;
    t bigint;
    first_trade bigint;
begin
    perform set_config('request.jwt.claim.sub',a,true);
    r := public.trade_options('zz_teste_b');
    assert jsonb_array_length(r->'mine') = 1 and jsonb_array_length(r->'theirs') = 1, r::text;
    give := (r->'mine'->0->>'serial_no')::bigint;
    want := (r->'theirs'->0->>'serial_no')::bigint;
    -- a vitrine fica de fora: sai a segunda maior série
    assert (select (x->>'serial_no')::bigint from jsonb_array_elements(public.my_copies('base1-1')) x
        order by 1 desc offset 1 limit 1) = give, r::text;
    assert public.trade_propose('zz_teste_b','base1-2','base1-3',0,want,gen_random_uuid())->>'error' = 'card_unavailable';
    assert public.trade_propose('zz_teste_b','base1-1','base1-4',give,0,gen_random_uuid())->>'error' = 'card_unavailable';
    assert public.trade_propose('zz_teste_b','base1-1','base1-1',give,want,gen_random_uuid())->>'error' = 'same_card';
    assert public.trade_propose('zz_teste_b','base1-1','base1-3',give+999,want,gen_random_uuid())->>'error' = 'card_changed';
    r := public.trade_propose('zz_teste_b','base1-1','base1-3',give,want,op);
    assert jsonb_array_length(r->'trades') = 1 and r->'locked'->>'base1-1' = '1', r::text;
    first_trade := (r->'trades'->0->>'id')::bigint;
    assert jsonb_array_length(public.trade_propose('zz_teste_b','base1-1','base1-3',give,want,op)->'trades') = 1, 'reenvio';
    assert public.card_history('base1-1')->'copies' @> jsonb_build_array(jsonb_build_object('serial_no',give,'locked',true));
    assert public.trade_accept(first_trade, gen_random_uuid())->>'error' = 'trade_not_found', 'quem propôs não aceita';
    perform set_config('request.jwt.claim.sub',c,true);
    assert public.trade_accept(first_trade, gen_random_uuid())->>'error' = 'trade_not_found';
    assert public.trade_cancel(first_trade)->>'error' = 'trade_not_found';
    assert public.trade_options('zz_teste_b')->>'error' = 'friendship_new';
    assert public.trade_propose('zz_teste_b','base1-5','base1-3',0,want,gen_random_uuid())->>'error' = 'friendship_new';
    assert public.trade_options('zz_teste_a')->>'error' = 'not_friend';
    -- aceite
    perform set_config('request.jwt.claim.sub',b,true);
    op := gen_random_uuid();
    r := public.trade_accept(first_trade, op);
    assert r->'trades'->0->>'status' = 'done' and r->'cards'->'base1-1'->>'count' = '1'
        and r->'cards'->'base1-3'->>'count' = '7' and r->>'done_today' = '1', r::text;
    assert public.trade_accept(first_trade, op)->'cards' = r->'cards', 'reenvio não troca de novo';
    assert public.trade_accept(first_trade, gen_random_uuid())->>'error' = 'trade_closed';
    assert public.card_history('base1-1')->'copies'->0->>'trades' = '1';
    perform set_config('request.jwt.claim.sub',a,true);
    r := public.trades_list();
    assert r->'cards'->'base1-1'->>'count' = '7' and r->'cards'->'base1-3'->>'count' = '1'
        and r->'locked' = '{}' and jsonb_array_length(public.my_profile()->'showcase') = 1, r::text;
    -- limite de 5 abertas
    for i in 1..5 loop
        r := public.trade_options('zz_teste_b');
        r := public.trade_propose('zz_teste_b','base1-1','base1-3',(r->'mine'->0->>'serial_no')::bigint,
            (r->'theirs'->0->>'serial_no')::bigint, gen_random_uuid());
        assert r ? 'trades', i || ' ' || r::text;
    end loop;
    r := public.trade_options('zz_teste_b');
    assert public.trade_propose('zz_teste_b','base1-1','base1-3',(r->'mine'->0->>'serial_no')::bigint,
        (r->'theirs'->0->>'serial_no')::bigint, gen_random_uuid())->>'error' = 'open_limit';
    -- cinco propostas pedem o mesmo exemplar de b: só a primeira aceitação conclui
    r := public.trades_list();
    select (x->>'id')::bigint into t from jsonb_array_elements(r->'trades') x where x->>'status' = 'open' order by 1 limit 1;
    perform set_config('request.jwt.claim.sub',b,true);
    assert public.trade_accept(t, gen_random_uuid()) ? 'trades';
    r := public.trades_list();
    select (x->>'id')::bigint into t from jsonb_array_elements(r->'trades') x where x->>'status' = 'open' order by 1 limit 1;
    assert public.trade_accept(t, gen_random_uuid())->>'error' = 'card_unavailable';
    assert public.trade_decline(t)->'trades' @> jsonb_build_array(jsonb_build_object('id',t,'status','declined'));
    assert public.trade_accept(t, gen_random_uuid())->>'error' = 'trade_closed';
    perform set_config('request.jwt.claim.sub',a,true);
    select (x->>'id')::bigint into t from jsonb_array_elements(public.trades_list()->'trades') x where x->>'status' = 'open' order by 1 limit 1;
    assert public.trade_cancel(t)->'trades' @> jsonb_build_array(jsonb_build_object('id',t,'status','cancelled'));
    perform set_config('test.open', (select x->>'id' from jsonb_array_elements(public.trades_list()->'trades') x
        where x->>'status' = 'open' limit 1), true);
end $$;
reset role;
-- nenhuma cópia criada ou perdida
do $$
begin
    assert not exists (select from totals o full join (select card_id, count(*) n from public.card_instances group by card_id) q
        using (card_id) where o.n is distinct from q.n);
    assert (select count(*) from game.card_transfers) = 4;
end $$;
-- prazo
update game.trades set expires_at = now() - interval '1 second' where id = current_setting('test.open')::bigint;
set local role authenticated;
do $$
begin
    perform set_config('request.jwt.claim.sub',current_setting('test.b'),true);
    assert public.trade_accept(current_setting('test.open')::bigint, gen_random_uuid())->>'error' = 'trade_expired';
    perform set_config('test.open', (select x->>'id' from jsonb_array_elements(public.trades_list()->'trades') x
        where x->>'status' = 'open' limit 1), true);
end $$;
reset role;
-- limite diário
update game.trade_config set daily_limit = 2;
set local role authenticated;
do $$
declare r jsonb;
begin
    perform set_config('request.jwt.claim.sub',current_setting('test.b'),true);
    assert public.trade_accept(current_setting('test.open')::bigint, gen_random_uuid())->>'error' = 'daily_limit';
    perform set_config('request.jwt.claim.sub',current_setting('test.a'),true);
    r := public.trade_options('zz_teste_b');
    assert public.trade_propose('zz_teste_b','base1-1','base1-3',(r->'mine'->0->>'serial_no')::bigint,
        (r->'theirs'->0->>'serial_no')::bigint, gen_random_uuid())->>'error' = 'daily_limit';
    -- bloqueio cancela as abertas do par
    assert exists (select from jsonb_array_elements(public.trades_list()->'trades') x where x->>'status' = 'open');
    perform public.block('zz_teste_b');
    assert not exists (select from jsonb_array_elements(public.trades_list()->'trades') x where x->>'status' = 'open');
    assert public.trades_list()->'locked' = '{}';
    assert public.trade_options('zz_teste_b')->>'error' = 'not_friend';
end $$;
reset role;
select 'TRADES_OK' as result;
rollback;
