# Partida cancelada após 6 horas aberta

**Pedido (dono, 2026-12-29):** ao enfrentar o líder de Fuchsia, o jogo disse que não foi possível salvar na nuvem e cancelou a partida.

**Causa:** a função `economy` recusava qualquer aviso de partida com mais de 6 h de relógio desde o início (`max_age` = 21600 s).
A partida começou às 17:35 e foi recusada às 23:35, com 465 s de jogo; o servidor respondeu 422 no aviso automático de 30 s.
A luta com o Koga não teve relação. A pausa conta no relógio do servidor.

**Correção:** o limite saiu de `runs.js` e de `data/online_economy.json`. As outras proteções continuam: o tempo de jogo não pode
passar do relógio em nenhum aviso, e um salto maior que `max_gap` ainda impede a vitória.

**Aceite:** partida pausada por 10 h no meio continua e vence (`supabase/tests/economy.mjs`; o teste falhava antes com `invalid_run`).
19 checks da área, 0 falhas. Só muda o servidor; o jogo publicado não precisa de atualização.

**Publicado em 2026-12-29**, com o código no ar conferido. Falta ver uma partida real de mais de 6 h.
