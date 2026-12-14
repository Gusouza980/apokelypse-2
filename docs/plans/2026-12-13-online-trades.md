# Online 09 — Trocas de cartas

Situação: **implementado; faltam os testes reais entre duas contas**. Contrato comum e decisões: `2026-12-13-online-social-roadmap.md`.

## Pedido original

"Troca de cartas do album TCG", com "uma camada de segurança para que as cartas sejam algo valioso entre os
jogadores".

## Resultado visível ao jogador

- No amigo, **Propor troca**: escolho uma repetida minha e uma repetida dele. Aviso se as raridades diferem.
- Aba **Trocas**: recebidas, enviadas e histórico. O amigo aceita ou recusa, mesmo dias depois de eu enviar (até a
  proposta expirar); eu posso cancelar.
- A carta oferecida fica com um cadeado no álbum enquanto a proposta está aberta.
- Ao aceitar, as duas cartas mudam de dono na hora, com uma animação.
- O detalhe da carta mostra o número de série, a data e quantas vezes foi trocada.

## Regras (todas validadas no servidor)

| Regra | Valor | Decisão |
|---|---|---|
| Participantes | amigos há pelo menos 24 h | D6 |
| Quantidade | 1 carta por 1 carta | — |
| Última cópia | não pode sair | D5 |
| Raridades diferentes | permitido, com aviso | D8 |
| Validade da proposta | 24 h | — |
| Propostas abertas enviadas | 5 | — |
| Trocas concluídas por dia (Brasília) | 5 por jogador | D7 |
| Moedas, presente, mercado | não existem | — |

Os valores ficam numa tabela `game.trade_config`, para ajustar sem nova versão do jogo.

**Qual exemplar sai:** o jogador escolhe a carta; o servidor entrega a cópia de **maior número de série** que não
esteja na vitrine nem reservada. Assim as mais antigas ficam com quem as tem. O exemplar escolhido é mostrado antes
de confirmar.

## Fora de escopo

Trocas de várias cartas, contraproposta, troca ao vivo com os dois na tela, desfazer troca e trocar outra coisa que
não carta.

## Contexto

O web **não tem trocas**. Base no port: `public.card_instances` (UUID, `serial_no`, `owner_id`,
`original_owner_id`, `source`) e `data/tcg_catalog.json` (309 cartas, 9 raridades). A economia conta as cartas do
jogador direto em `card_instances` (`economy_read`), então a troca não precisa tocar em `player_progress.state`.

## Passos

1. Migração:
   - `game.trades(id, proposer, recipient, offered uuid → card_instances, requested uuid → card_instances, status
     'open'|'done'|'declined'|'cancelled'|'expired', created_at, expires_at, closed_at, operation)`.
   - Índice único parcial: uma instância só pode estar em **uma** proposta aberta.
   - `game.card_transfers(id, card_instance, from_user, to_user, trade_id, at)`, só inserção.
   - RPCs: `trade_options(nickname)` (repetidas dos dois lados), `trade_propose(nickname, give_card_id,
     want_card_id, operation)`, `trade_accept(id, operation)`, `trade_decline(id)`, `trade_cancel(id)`,
     `trades_list()`, `card_history(instance)`.
2. **Aceite em uma única transação:** pega `pg_advisory_xact_lock` dos dois jogadores em ordem de ID (o mesmo lock
   que `economy_commit` usa), revalida tudo (amizade, bloqueio, posse, última cópia, limites, prazo), troca os
   `owner_id`, grava o histórico, tira as cartas da vitrine de quem as perdeu e fecha a proposta. Qualquer falha
   desfaz tudo. Repetir o mesmo `operation` devolve o mesmo resultado.
3. Cliente: `scripts/online/trade_service.gd`. Depois de uma troca, e a cada consulta da aba, o álbum recarrega as
   cartas do servidor. A revisão do progresso **não** muda, para não derrubar a sessão de quem está jogando com o
   aviso de "outra sessão salvou primeiro" (`progress_sync.gd`).
4. Bloquear ou desfazer amizade cancela as propostas abertas do par.
5. `supabase/tests/trades.sql` (incluindo corrida: duas aceitações da mesma carta) e
   `tools/check_online_trades.gd`.

## Interface (parte visual)

- **Propor** (`trade_proposer.gd`): "Trocar" na linha do amigo e "Propor troca" no perfil dele. Passo 1, a sua repetida;
  passo 2, a dele (`card_picker.gd` com `open_entries`: busca, Q/E pulam 10, "Nova" marca o que falta no álbum); depois
  a revisão lado a lado (`trade_review.gd`: série, selo Beta, aviso de raridades diferentes, foco em Cancelar). Estados
  sem escolha: carregando, falha (Tentar de novo), amizade nova (horário local de quando libera), limites do dia e sem
  repetidas de um dos lados. "O exemplar mudou" volta à revisão com o exemplar novo e o aviso.
- **Aba Trocas** (`trades_page.gd`): recebidas (Aceitar pede confirmação; Recusar é direto), enviadas (Cancelar, prazo
  restante), histórico; contador do dia e das abertas. `set_watching` só com a aba à vista. Selo na aba e no botão Social
  (somado a pedidos e mensagens; com as três partes, o texto usa a forma curta).
- **Animação** (`trade_fx.gd`): as duas cartas trocam de lado em arco (tweens e o shader das cartas), ~2,9 s, pulável.
- **Álbum**: cadeado no bolso da carta com cópia reservada, "x reservada em troca" no estado e "Cópias" [H / X do
  controle] com série, desde quando é sua e quantas vezes foi trocada. Sem sessão, nada disso aparece.
- O serviço passou a emitir `updated` ao começar um pedido e depois do histórico, para os botões desligarem e religarem
  com `busy()`.
- Checks: `tools/check_online_trades_ui.gd`; capturas: `tools/capture_online_trades.gd`.

## Riscos

- **Contas secundárias** para juntar cartas: os limites D6 e D7 atrasam, não impedem.
- **Origem das cartas:** o combate ainda é simulado no cliente; um cliente alterado pode relatar vitórias falsas e
  gerar baús dentro dos limites de `data/online_economy.json`. A troca preserva a unicidade, mas não prova que a
  partida aconteceu. Convém acompanhar emissões por jogador antes de abrir as trocas.
- **Cartas beta** vieram de saves locais não verificáveis. Ficam marcadas (`source = 'beta_migration'`).

## Implementação (14/12/2026)

- Migração `20261214045557_trades.sql` aplicada; teste `supabase/tests/trades.sql` passou antes, em transação
  revertida. Chamada sem login: 401.
- Cliente: autoload `OnlineTrades` (`scripts/online/trade_service.gd`); `SaveGame.apply_online_cards` atualiza o
  álbum sem enviar nada ao servidor.
- Desvios do desenho original:
  - `trade_propose` recebe também as séries mostradas na confirmação e recusa (`card_changed`) se mudaram.
  - `card_history` é por carta (todas as minhas cópias), não por exemplar.
  - Só o exemplar oferecido fica reservado; o pedido não, para um amigo não travar as cartas do outro. Se ele sair
    antes, o aceite recusa.
  - Trocar uma carta por outra igual é recusado.
  - A data mostrada é a de emissão da cópia ("Criada em"), não a de quando chegou ao dono atual.
- Começou com os testes de duas contas da 07 e da 08 ainda sem confirmação (desvio da regra 2.1 do CLAUDE.md).

## Critérios de aceite

- [x] Nenhuma sequência de chamadas duplica, cria ou some com uma cópia: o total por carta é igual antes e depois.
  (`trades.sql`, para as sequências do teste)
- [ ] Duas aceitações simultâneas envolvendo a mesma cópia: só uma conclui. (Verificado em sequência; o lock por
  jogador serializa, mas a corrida com duas conexões não foi rodada.)
- [x] Todas as regras da tabela são recusadas pelo servidor, mesmo com o cliente alterado. (`trades.sql`)
- [ ] Trocar enquanto o outro está em partida não gera conflito de sessão, e o álbum dele atualiza. (A troca não
  toca em `player_progress`; falta ver com duas contas.)
- [ ] Teste real completo entre duas contas.
