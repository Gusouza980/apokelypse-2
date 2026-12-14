-- Online 08. Rodar com privilégios administrativos em sessão isolada; tudo é revertido.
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
insert into game.friendships(user_a,user_b,requested_by,status)
values(least(current_setting('test.a'),current_setting('test.b'))::uuid,
    greatest(current_setting('test.a'),current_setting('test.b'))::uuid, current_setting('test.a')::uuid, 'ok');
insert into public.card_instances(card_id,owner_id,original_owner_id,source,operation_id,copy_index)
values('base1-1',current_setting('test.a')::uuid,current_setting('test.a')::uuid,'victory_chest',gen_random_uuid(),0);
do $$
declare t text;
begin
    foreach t in array array['messages','reports','mutes'] loop
        assert not has_table_privilege('authenticated','game.' || t,'select'), t;
        assert not has_table_privilege('anon','game.' || t,'select'), t;
    end loop;
    assert not has_function_privilege('anon','public.chat_unread()','execute');
    assert not has_function_privilege('authenticated','game_api.chat_peer(uuid,text)','execute');
end $$;
select set_config('request.jwt.claim.sub',current_setting('test.a'),true);
set local role authenticated;
do $$
declare
    a text := current_setting('test.a');
    b text := current_setting('test.b');
    c text := current_setting('test.c');
    op uuid := gen_random_uuid();
    r jsonb;
    last bigint;
begin
    r := public.chat_send('ZZ_TESTE_B', '  [b]oi[/b]  ', null, op);
    assert r->'message'->>'body' = '[b]oi[/b]' and r->'message'->>'mine' = 'true', r::text;
    assert public.chat_send('zz_teste_b', 'outra', null, op) = r, 'reenvio não duplica';
    assert jsonb_array_length(public.chat_fetch('zz_teste_b', 0)->'messages') = 1;
    assert public.chat_send('zz_teste_b', '   ', null, gen_random_uuid())->>'error' = 'message_invalid';
    assert public.chat_send('zz_teste_b', repeat('x',301), null, gen_random_uuid())->>'error' = 'message_invalid';
    assert public.chat_send('zz_teste_b', E'a\nb', null, gen_random_uuid())->>'error' = 'message_invalid';
    assert public.chat_send('zz_teste_b', repeat('é',300), null, gen_random_uuid()) ? 'message';
    assert public.chat_send('zz_teste_b', '', 'base1-1', gen_random_uuid())->'message'->>'card_id' = 'base1-1';
    assert public.chat_send('zz_teste_b', '', 'base1-2', gen_random_uuid())->>'error' = 'card_not_owned';
    -- destinatário
    perform set_config('request.jwt.claim.sub',b,true);
    r := public.chat_unread()->'unread';
    assert r->0->>'nickname' = 'Zz_Teste_a' and r->0->>'count' = '3' and r->0->>'muted' = 'false', r::text;
    r := public.chat_fetch('zz_teste_a', 0);
    assert jsonb_array_length(r->'messages') = 3 and r->'messages'->0->>'mine' = 'false'
        and (r->'messages'->0->>'id')::bigint < (r->'messages'->2->>'id')::bigint, r::text;
    last := (r->'messages'->2->>'id')::bigint;
    assert jsonb_array_length(public.chat_fetch('zz_teste_a', last - 1)->'messages') = 1;
    assert public.chat_report((r->'messages'->0->>'id')::bigint, 'teste')->>'ok' = 'true';
    assert public.chat_report((r->'messages'->0->>'id')::bigint, 'de novo')->>'ok' = 'true';
    assert public.chat_mute('zz_teste_a', true)->>'muted' = 'true';
    assert public.chat_unread()->'unread'->0->>'muted' = 'true';
    assert public.chat_fetch('zz_teste_a', 0)->>'muted' = 'true';
    assert public.chat_mute('zz_teste_a', false)->>'muted' = 'false';
    perform public.chat_mark_read('zz_teste_a', last);
    assert public.chat_unread()->'unread' = '[]';
    -- quem enviou não denuncia a própria mensagem
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.chat_report(last, 'x')->>'error' = 'message_not_found';
    -- estranho não lê, não envia, não denuncia
    perform set_config('request.jwt.claim.sub',c,true);
    assert public.chat_fetch('zz_teste_a', 0)->>'error' = 'not_friend';
    assert public.chat_send('zz_teste_a', 'oi', null, gen_random_uuid())->>'error' = 'not_friend';
    assert public.chat_report(last, 'x')->>'error' = 'message_not_found';
    -- frequência: A já mandou 3 no último minuto
    perform set_config('request.jwt.claim.sub',a,true);
    for i in 4..20 loop assert public.chat_send('zz_teste_b', 'm' || i, null, gen_random_uuid()) ? 'message', i::text; end loop;
    assert public.chat_send('zz_teste_b', 'demais', null, gen_random_uuid())->>'error' = 'too_fast';
    assert public.chat_send('zz_teste_b', 'outra', null, op) ? 'message', 'reenvio passa do limite';
end $$;
reset role;
-- poda: só as 200 mais novas da conversa; a denúncia fica
update game.messages set sent_at = now() - interval '1 hour';
insert into game.messages(sender,recipient,body,operation,sent_at)
select current_setting('test.a')::uuid, current_setting('test.b')::uuid, 'v' || i, gen_random_uuid(), now() - interval '1 hour'
from generate_series(1,200) i;
set local role authenticated;
do $$
declare
    a text := current_setting('test.a');
    b text := current_setting('test.b');
begin
    assert public.chat_send('zz_teste_b', 'nova', null, gen_random_uuid()) ? 'message';
    assert jsonb_array_length(public.chat_fetch('zz_teste_b', 0)->'messages') = 200;
    -- bloqueado e removido
    perform set_config('request.jwt.claim.sub',b,true);
    perform public.block('zz_teste_a');
    assert public.chat_fetch('zz_teste_a', 0)->>'error' = 'not_friend';
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.chat_fetch('zz_teste_b', 0)->>'error' = 'not_friend';
    assert public.chat_send('zz_teste_b', 'oi', null, gen_random_uuid())->>'error' = 'not_friend';
    assert public.chat_mute('zz_teste_b', true)->>'error' = 'not_friend';
    assert public.chat_unread()->'unread' = '[]';
end $$;
-- amizade removida (A volta a ser amigo de C, C remove)
reset role;
insert into game.friendships(user_a,user_b,requested_by,status)
values(least(current_setting('test.a'),current_setting('test.c'))::uuid,
    greatest(current_setting('test.a'),current_setting('test.c'))::uuid, current_setting('test.a')::uuid, 'ok');
update game.messages set sent_at = now() - interval '1 hour';
set local role authenticated;
do $$
declare
    a text := current_setting('test.a');
    c text := current_setting('test.c');
begin
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.chat_send('zz_teste_c', 'oi', null, gen_random_uuid()) ? 'message';
    perform set_config('request.jwt.claim.sub',c,true);
    perform public.friend_remove('zz_teste_a');
    assert public.chat_fetch('zz_teste_a', 0)->>'error' = 'not_friend';
    assert public.chat_unread()->'unread' = '[]';
    perform set_config('request.jwt.claim.sub',a,true);
    assert public.chat_send('zz_teste_c', 'oi', null, gen_random_uuid())->>'error' = 'not_friend';
end $$;
reset role;
do $$
begin
    assert (select count(*) from game.reports where reporter = current_setting('test.b')::uuid
        and jsonb_array_length(context) = 1 and context->0->>'body' = '[b]oi[/b]') = 1;
end $$;
select 'CHAT_OK' as result;
rollback;
