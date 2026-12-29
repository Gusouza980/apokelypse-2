# Recusa do servidor não derruba a partida

**Pedido (dono, 2026-12-29):** depois da partida perdida contra o Koga (plano `2026-12-29-partida-pausada-6h.md`), mudar o jogo
para que uma recusa no meio da luta não encerre a partida.

**Como fica** (`scripts/online/progress_sync.gd`), quando o servidor responde 400 ou 422:
1. O aviso automático de 30 s sai do envio e o resto é reenviado. O servidor não gravou nada, então a chave de operação é nova.
2. Se ainda assim recusar durante uma partida, o save volta ao último estado confirmado e a partida segue. Perde-se só o que mudou
   desde a última gravação aceita (um ticket, um brilhante, progresso de missão), nunca a partida.
3. O jogador vê "O servidor recusou um registro • A partida continua", e o motivo vai para o log do jogo.

**Continua encerrando:** início da partida recusado (nada dela seria gravado), fim da partida recusado (é o pagamento), outra
sessão que salvou primeiro e recusa fora da partida.

**Fora de escopo:** as regras do servidor não mudam.

**Aceite:** `tools/check_online_refusal.gd` (aviso sozinho, aviso com ticket, ticket recusado, fim com aviso, e os quatro bloqueios).

Suíte inteira: total=374 falhas=0 tempo=700s.
