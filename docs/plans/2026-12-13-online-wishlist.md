# Online 10 — Lista de desejos e sugestões de troca

Situação: **implementado; falta teste real entre contas**. Contrato comum e decisões: `2026-12-13-online-social-roadmap.md`.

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

- [x] Limite de 20 e restrição a cartas não possuídas valem no servidor. (`supabase/tests/wishlist.sql`)
- [x] Só amigos veem a lista. (`wishlist.sql`)
- [x] Toda sugestão aceita pela interface passa nas regras da troca. (`wishlist.sql` propõe e aceita uma sugestão; a
  proposta da interface continua sendo conferida pelo servidor.)
- [x] A carta sai da lista quando é obtida. (Troca e inserção de baú, no `wishlist.sql` e em teste revertido com o
  papel `service_role`.)

## Banco e serviço (14/12/2026)

Migração `20261214054920_wishlist.sql` aplicada, depois do teste passar em transação revertida. Um gatilho em
`card_instances` tira a carta da lista. Serviço: `wish_set`, `wish_list` e `trade_suggestions` em `OnlineTrades`.
Não testado: servidor real com duas contas e controle físico.

## Interface

- **Álbum** (`scripts/tcg_album_ui.gd`): só com sessão. Abrir o álbum pede `wish_list`. Na carta que falta, [H] / X do
  controle (a tecla de "Cópias e trocas") vira **Desejar**/**Não desejar**; o estado da carta mostra "Desejos n/20".
  Carta desejada ganha estrela desenhada (`scripts/online/wish_icon.gd`) no lugar da silhueta, "DESEJADA" no bolso e
  na carta grande. Carta possuída nunca mostra estrela. Lista cheia ou recusa do servidor aparecem em vermelho no
  estado da carta, sem pedido extra.
- **Perfil do amigo** (`friends_page.gd`): abas **Vitrine**/**Procura · n** no alto do painel. Procura mostra até 20
  cartas (5 por linha). As que eu tenho repetidas e livres (contagem − reservadas ≥ 2) vêm primeiro, em dourado e com
  "xN". O selo vermelho da aba conta essas cartas. Também há os estados carregando, vazio e falha; escolher Procura de
  novo repete o pedido.
- **Aba Trocas** (`trades_page.gd`): bloco **Sugestões** entre Recebidas e Enviadas, com uma linha por amigo, as duas
  cartas sugeridas, o texto (singular, plural e lado vazio) e quantas das minhas repetidas ele deseja. **Propor** abre
  a proposta (`trade_proposer.gd`, agora também por cima desta aba) com `give[0]` e `get[0]`. Uma carta que não
  estiver mais nas opções fica de fora, e o jogador escolhe esse lado. As sugestões são pedidas ao mostrar a aba
  (depois de `trades_list`), em Atualizar e depois de enviar uma proposta. Não são pedidas de novo quando uma troca é
  concluída; a proposta lida sozinha com uma carta que sumiu. Também há os estados carregando, sem resposta e vazio,
  este último explicando como usar Desejar.
- **Defeitos da etapa 09 corrigidos**: em "Cópias e trocas", a lista desceu 12 px (o texto de 3 linhas encostava no
  primeiro cartão); o aviso da aba Trocas quebra em até 2 linhas, em vez de ser cortado com "…".
- **Verificação**: `tools/check_online_wishlist_ui.gd` (serviço falso). Ajustado `tools/check_online_trades_ui.gd`
  (responde aos pedidos novos de desejos e sugestões). `tools/run_checks.sh online tcg camp title`: 28/28.
  Capturas em 1280x720 e 800x450: `tools/capture_online_wishlist.gd`.
