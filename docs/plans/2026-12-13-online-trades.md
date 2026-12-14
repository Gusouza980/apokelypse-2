# Online 09 — Trocas de cartas

Situação: **planejado, não implementado**. Contrato comum e decisões: `2026-12-13-online-social-roadmap.md`.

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

## Riscos

- **Contas secundárias** para juntar cartas: os limites D6 e D7 atrasam, não impedem.
- **Origem das cartas:** o combate ainda é simulado no cliente; um cliente alterado pode relatar vitórias falsas e
  gerar baús dentro dos limites de `data/online_economy.json`. A troca preserva a unicidade, mas não prova que a
  partida aconteceu. Convém acompanhar emissões por jogador antes de abrir as trocas.
- **Cartas beta** vieram de saves locais não verificáveis. Ficam marcadas (`source = 'beta_migration'`).

## Critérios de aceite

- [ ] Nenhuma sequência de chamadas duplica, cria ou some com uma cópia: o total por carta é igual antes e depois.
- [ ] Duas aceitações simultâneas envolvendo a mesma cópia: só uma conclui.
- [ ] Todas as regras da tabela são recusadas pelo servidor, mesmo com o cliente alterado.
- [ ] Trocar enquanto o outro está em partida não gera conflito de sessão, e o álbum dele atualiza.
- [ ] Teste real completo entre duas contas.
