# Online 10 — Lista de desejos e sugestões de troca

Situação: **planejado, não implementado**. Contrato comum e decisões: `2026-12-13-online-social-roadmap.md`.

## Pedido original

"Lista de desejos": marcar cartas que quero receber e ver trocas compatíveis com os amigos.

## Resultado visível ao jogador

- No álbum, uma carta que não tenho ganha **Desejar** (até 20), com um marcador.
- O perfil de um amigo mostra o que ele procura, destacando as que eu tenho repetidas.
- Na aba Trocas, **Sugestões**: "Fulano tem 4 cartas que você deseja; você tem 7 repetidas que faltam para ele". Um
  clique abre a proposta já preenchida.

## Fora de escopo

Busca de cartas entre desconhecidos, proposta automática e aviso fora do jogo.

## Contexto

O web não tem lista de desejos. Depende de `trade_options` e das regras da etapa 09.

## Passos

1. Migração: `game.wishlist(user_id, card_id → card_catalog, added_at)`, chave `(user_id, card_id)`; RPCs
   `wish_set(card_id, on)` (recusa acima de 20 ou carta já possuída), `wish_list(nickname null)` e
   `trade_suggestions()` (só amigos, só cartas que podem mesmo ser trocadas).
2. Uma carta desejada que chega ao álbum (baú ou troca) sai da lista no servidor.
3. Marcador no álbum, seção no perfil do amigo e bloco de sugestões.
4. `supabase/tests/wishlist.sql` e `tools/check_online_wishlist.gd`.

## Critérios de aceite

- [ ] Limite de 20 e restrição a cartas não possuídas valem no servidor.
- [ ] Só amigos veem a lista.
- [ ] Toda sugestão aceita pela interface passa nas regras da troca.
- [ ] A carta sai da lista quando é obtida.
