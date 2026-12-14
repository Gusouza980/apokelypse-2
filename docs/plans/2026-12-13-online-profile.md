# Online 06 — Perfil público e vitrine TCG

Situação: **planejado, não implementado**. Contrato comum e decisões: `2026-12-13-online-social-roadmap.md`.

## Pedido original

Identidade social de cada jogador antes de amigos, chat e trocas: apelido, avatar, estatísticas e cartas em
destaque.

## Resultado visível ao jogador

- No acampamento e no menu há um botão **Social**. No primeiro acesso ele pede um apelido e avisa que não muda.
- **Meu perfil**: apelido, avatar (o parceiro atual, com shiny e skin), álbum (cartas diferentes / total do
  catálogo), total de cópias, partidas jogadas e até **6 cartas na vitrine**.
- No álbum, uma carta possuída ganha "Pôr na vitrine" / "Tirar da vitrine".
- Cartas vindas do vínculo beta mostram o selo **Beta** (decisão D9).

## Fora de escopo

Amigos, busca de outros jogadores (07), nível de jogador, conquistas no perfil, avatar enviado pelo jogador,
troca de apelido e perfil acessível fora do jogo.

## Contexto do jogo web

`js/net/social.js` (cabeçalho e `claimNick`): apelido único sem diferenciar maiúsculas, 3 a 16 caracteres, escolhido
uma vez. Regex do web: `^[A-Za-z0-9_ñÑáéíóúÁÉÍÓÚ]{3,16}$`. **Desvio intencional:** o port aceita também os acentos
do português (`âêôãõàç` e maiúsculas). O web não tem vitrine.

## Passos

1. Migração:
   - `game.profiles(user_id pk → player_progress, nickname text not null, nickname_key text unique not null,
     showcase uuid[] not null default '{}' com no máximo 6, created_at)`. `nickname_key` é o apelido em minúsculas.
   - RPC `claim_nickname(name)`: valida, recusa se já houver perfil ou o apelido estiver em uso.
   - RPC `set_showcase(card_ids uuid[])`: todas as instâncias têm de ser do chamador, sem repetição, até 6.
   - RPC `my_profile()`: perfil, vitrine (`id`, `card_id`, `serial_no`, `source`, `acquired_at`) e contagens
     calculadas no servidor a partir de `card_instances` e de `state.stats` (partidas).
2. `scripts/online/profile_service.gd` e a tela social (aba Perfil), aberta por `scripts/title_screen.gd` e
   `scripts/camp_menu.gd` como o Álbum (`open_tcg`).
3. Botão de vitrine e selo Beta em `scripts/tcg_album_ui.gd`. O cliente hoje só conhece a quantidade por
   `card_id`; para a vitrine, a tela pede as instâncias da carta escolhida (RPC `my_copies(card_id)`) e usa a de
   menor número de série.
4. `supabase/tests/profile.sql` e `tools/check_online_profile.gd`.

## Critérios de aceite

- [x] Dois usuários não conseguem o mesmo apelido variando maiúsculas; apelido inválido é recusado no servidor.
- [x] Não dá para pôr na vitrine carta de outra conta, repetir instância nem passar de 6.
- [x] Nenhum acesso direto à tabela por cliente autenticado ou anônimo.
- [ ] Fechar e abrir o jogo mostra o mesmo perfil e vitrine.
- [x] Sem apelido, o resto do jogo funciona como hoje.
- [ ] Captura da tela em 800 × 450 aprovada por você; checks passam.

## Observação sobre confiança

"Partidas" e outras estatísticas vêm do progresso que o cliente ainda influencia (ver a etapa 05). O álbum e o
total de cópias são do servidor.

## Resultado (2026-12-13)

- Banco: migração `20261214004259_public_profile.sql` aplicada no projeto. Só acrescenta; a v0.1.14 não muda.
  `supabase/tests/profile.sql` passou (`PROFILE_OK`, em transação desfeita) antes de aplicar. Chamada anônima ao
  servidor real devolve 401; nenhum perfil de teste ficou gravado.
- Cliente: `scripts/online/profile_service.gd`, `scripts/online/social_ui.gd`, botão "Social" na aba Coleção,
  "Pôr na vitrine [V]" (Y no controle) e selo Beta no álbum.
- Desvios: `my_profile` devolve `beta` (verdadeiro/falso) em vez de `source` e `acquired_at`, e a lista
  `beta_cards` para o selo no álbum.
- Correção de passagem: a caixa de situação do álbum podia ficar alta demais dentro do título e cobrir o botão.
- Checks: suíte inteira, 322 checks, 0 falhas (um falhou em paralelo e passou sozinho). Sem estresse: não toca
  em sistema de massa nem em VFX de partida.

Falta conferir:

- Fechar e abrir o jogo com uma conta real (criar o apelido é permanente, por isso não foi feito aqui).
- Aprovação das capturas em 800 × 450 (`tools/capture_online_social.gd` gera de novo).
- Digitar o apelido com teclado real, acentos e teclado virtual do controle.
