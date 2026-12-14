-- Online 10 — lista de desejos e sugestões de troca (docs/plans/2026-12-13-online-wishlist.md). Só acrescenta.
create table game.wishlist (
    user_id uuid not null references public.player_progress(user_id),
    card_id text not null references game.card_catalog(card_id),
    added_at timestamptz not null default now(),
    primary key (user_id, card_id)
);
alter table game.wishlist enable row level security;
revoke all on game.wishlist from public, anon, authenticated;

-- Carta que chega à conta (baú, importação ou troca) sai da lista.
create function game_api.drop_wish()
returns trigger language plpgsql security definer set search_path = ''
as $$
begin
    delete from game.wishlist where user_id = new.owner_id and card_id = new.card_id;
    return new;
end $$;
create trigger drop_wish after insert or update of owner_id on public.card_instances
    for each row execute function game_api.drop_wish();

create function game_api.wishes(target uuid)
returns jsonb language sql stable security definer set search_path = ''
as $$
    select jsonb_build_object('wishes', coalesce(jsonb_agg(card_id order by added_at, card_id), '[]'::jsonb))
    from game.wishlist where user_id = target
$$;

create function game_api.wish_set(card text, wanted boolean)
returns jsonb language plpgsql security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
begin
    perform pg_advisory_xact_lock(hashtextextended(uid::text, 0));
    if not coalesce(wanted, false) then
        delete from game.wishlist where user_id = uid and card_id = card;
        return game_api.wishes(uid);
    end if;
    if not exists (select from game.card_catalog where card_id = card) then return '{"error":"card_unknown"}'; end if;
    if game_api.copies(uid, card) > 0 then return '{"error":"already_owned"}'; end if;
    if not exists (select from game.wishlist where user_id = uid and card_id = card)
        and (select count(*) from game.wishlist where user_id = uid) >= 20 then
        return '{"error":"wish_limit"}';
    end if;
    insert into game.wishlist(user_id,card_id) values(uid, card) on conflict do nothing;
    return game_api.wishes(uid);
end $$;

-- Sem apelido = a minha; com apelido, só de amigo.
create function game_api.wish_list(nickname text)
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    peer uuid;
begin
    if nickname is null then return game_api.wishes(uid); end if;
    peer := game_api.chat_peer(uid, nickname);
    if peer is null then return '{"error":"not_friend"}'; end if;
    return game_api.wishes(peer);
end $$;

-- Só amigos com quem já dá para trocar e só cartas que sairiam de fato (spare_copy).
create function game_api.trade_suggestions()
returns jsonb language plpgsql stable security definer set search_path = ''
as $$
declare
    uid uuid := game_api.require_player();
    spares text[];
    found_rows jsonb;
begin
    select coalesce(array_agg(q.card_id order by q.card_id), '{}') into spares
    from (select card_id from public.card_instances where owner_id = uid group by card_id having count(*) > 1) q,
        lateral game_api.spare_copy(uid, q.card_id) s where s.id is not null;
    select coalesce(jsonb_agg(jsonb_build_object('nickname', p.nickname, 'get', g.cards, 'give', v.cards)
        order by jsonb_array_length(g.cards) desc, p.nickname_key), '[]'::jsonb) into found_rows
    from game.friendships f
    join game.profiles p on p.user_id = case when f.user_a = uid then f.user_b else f.user_a end
    cross join lateral (select coalesce(jsonb_agg(w.card_id order by w.added_at, w.card_id), '[]'::jsonb) as cards
        from game.wishlist w, lateral game_api.spare_copy(p.user_id, w.card_id) s
        where w.user_id = uid and s.id is not null) g
    cross join lateral (select coalesce(jsonb_agg(jsonb_build_object('card_id', m.card, 'wished', w.card_id is not null)
            order by (w.card_id is null), m.card), '[]'::jsonb) as cards,
            coalesce(bool_or(w.card_id is not null), false) as wished
        from unnest(spares) as m(card)
        left join game.wishlist w on w.user_id = p.user_id and w.card_id = m.card
        where game_api.copies(p.user_id, m.card) = 0) v
    where uid in (f.user_a, f.user_b) and f.status = 'ok' and game_api.trade_refusal(uid, p.user_id) is null
        and (jsonb_array_length(g.cards) > 0 or v.wished);
    return jsonb_build_object('suggestions', found_rows);
end $$;

revoke all on function game_api.drop_wish(), game_api.wishes(uuid), game_api.wish_set(text,boolean),
    game_api.wish_list(text), game_api.trade_suggestions() from public, anon, authenticated;
grant execute on function game_api.wish_set(text,boolean), game_api.wish_list(text), game_api.trade_suggestions()
    to authenticated;

create function public.wish_set(card text, wanted boolean) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.wish_set(card, wanted) $$;
create function public.wish_list(nickname text default null) returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.wish_list(nickname) $$;
create function public.trade_suggestions() returns jsonb language sql security invoker set search_path = ''
as $$ select game_api.trade_suggestions() $$;
revoke all on function public.wish_set(text,boolean), public.wish_list(text), public.trade_suggestions() from public, anon;
grant execute on function public.wish_set(text,boolean), public.wish_list(text), public.trade_suggestions() to authenticated;
