# Online 06–10 — social e trocas: visão geral, contrato comum e decisões

Situação: **planejado em 2026-12-13, nada implementado**. As etapas 01–05 estão na release v0.1.14.

## Pedido original

"Inicialmente o que eu quero é troca de cartas do album TCG, chat ingame e lista de amigos", com "uma camada de
segurança para que as cartas sejam algo valioso entre os jogadores" (conversa com o outro modelo). Depois: "Verifique
se tem escrito o planejamento delas para você seguir" e "Sim, escreva".

## Etapas e ordem

| Etapa | Plano | Depende de |
|---|---|---|
| 06 Perfil público e vitrine | `2026-12-13-online-profile.md` | 05 |
| 07 Amigos e presença | `2026-12-13-online-friends.md` | 06 |
| 08 Chat privado | `2026-12-13-online-chat.md` | 07 |
| 09 Trocas de cartas | `2026-12-13-online-trades.md` | 07 (o chat não é obrigatório) |
| 10 Lista de desejos | `2026-12-13-online-wishlist.md` | 09 |

Uma etapa só começa quando a anterior cumpre os critérios de aceite (`CLAUDE.md` §2.1).

## Fora de escopo (todas)

Coop, PvP, ranking, chat global, grupos, mercado, comércio por moedas, presentes, Steam e login por Google.

## Contrato comum

Segue o que as etapas 01–05 já fazem (`supabase/migrations/`):

- Tabelas novas com RLS ligada e **nenhum** acesso direto para `anon` e `authenticated`. O cliente só chama RPCs.
- Cada RPC: função `security definer` em `game_api`, com `search_path = ''`, e invólucro `security invoker` em
  `public`. A identidade vem de `auth.uid()`; nunca há argumento com o ID de quem chama. Exige e-mail confirmado e
  conta não anônima, como em `game_api.bootstrap`.
- Nenhuma resposta leva e-mail, ID interno do save ou dados de outra conta além do que o plano lista.
- Só migrações aditivas: um cliente antigo (v0.1.14) continua funcionando.
- No cliente, um script por serviço em `scripts/online/` (pedidos HTTP com o token de `OnlineAuth`), sem tocar em
  cena de partida nem em sistemas de massa. Nada é gravado em disco.
- Testes: SQL em `supabase/tests/` com duas contas temporárias e `rollback`; `tools/check_online_*.gd` com
  respostas simuladas, sem rede; suíte completa ao fechar a etapa.
- Telas em 800 × 450 no GL Compatibility, navegáveis por mouse, teclado e controle, com `UiStyle`. A parte visual
  vai para o subagente Opus 5.5 em esforço médio, como nas outras fatias.

## Por que consulta periódica, e não Realtime

A conversa de desenho sugeriu Supabase Realtime. O Godot não tem cliente pronto, e seria preciso implementar o
protocolo sobre WebSocket, com reconexão e autorização por canal. Com poucos testadores, consultas HTTP periódicas
(só com a tela social aberta, e um aviso leve fora dela) resolvem, são testáveis como o resto e não mudam o
contrato das RPCs. Realtime fica como troca futura se o número de jogadores pedir.

## Decisões que são suas

Cada plano assume a recomendação abaixo. Mudar qualquer uma antes da etapa começar é barato.

| # | Decisão | Recomendação | Etapa |
|---|---|---|---|
| D1 | Como adicionar amigo | **Apelido único exato**, como no web. A sugestão de código de amizade fica de fora | 06, 07 |
| D2 | Apelido pode mudar? | **Não**, como no web | 06 |
| D3 | Cartas na vitrine | **6** | 06 |
| D4 | Chat durante a partida | **Não**; na partida só um aviso de mensagem nova, desligável | 08 |
| D5 | Trocar a última cópia de uma carta | **Proibido** | 09 |
| D6 | Amizade mínima para trocar | **24 h** | 09 |
| D7 | Trocas concluídas por dia | **5** por jogador | 09 |
| D8 | Raridades diferentes | **Permitido**, com aviso | 09 |
| D9 | Selo "Beta" nas cartas migradas | **Sim**, só visual (os dados já existem: `source`) | 06 |

D5 a D9 vieram como sugestão do outro modelo. Em 2026-12-13 as recomendações D1 a D9 foram aceitas ao pedir o início
da etapa 06.

## Antes de começar a 06

- A homologação da v0.1.14 continua aberta: conferir a importação do save, a gravação após reabrir e uma partida
  completa em tempo real (ver `2026-12-13-online-economy.md`, "Limites da prévia").
- `CLAUDE.md` §2.4 ainda lista "contas" como fora de escopo. Vale atualizar.
