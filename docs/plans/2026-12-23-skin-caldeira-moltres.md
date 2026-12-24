# Skin Caldeira do Moltres (2026-12-23)

**Pedido do dono:** cinco ideias de skin original para o Moltres; escolheu a Caldeira, pediu para lapidar e ver o idle de frente,
de lado e de costas, e depois "Fazer completa".

**Resultado:** o Moltres (146) tem a aparência "Caldeira" na ficha, no acampamento e na partida: ave a vapor de latão, cobre e
aço, com engrenagens que giram, fumaça e jatos. 8 direções em Idle, Walk, Shoot e Charge, versão brilhante e cores próprias
para Fogo e Voador.

**Como se ganha (decisão do dono):** vencer a Estrada Vitória no Difícil, na primeira vitória ou depois. Sai de `hard_skin` do
local em `data/regions.json`, fora de `first_reward`, então `rules.js` e o servidor não mudam.

## Como foi feita
- `tools/paint_moltres_caldeira.py` desenha 4 poses (asas no meio, em cima, embaixo e ataque) em 5 direções; as outras 3 são
  espelho, como no original. A pose e o deslocamento de cada quadro vêm da folha original, então a geometria é a de
  `data/sprites_meta.json` e não há `sprite_meta` próprio.
- Registro em `data/skins_port.json` (`how` = `{via: "secret", mode: "hard"}`). Desvio das outras skins do port: é redesenho, não recoloração.
- Brilhante: aço negro, esmalte índigo, frisos de ouro e fogo azul. Hoje o jogador não a alcança, porque lendário não tem
  brilhante (`ShinyCollection.can_hold`). As cores dos golpes são as mesmas nas duas versões (o formato não separa).
- Painel de depuração (F3): "Vestir Moltres Caldeira" troca só o desenho até o fim da run e alterna normal e brilhante.

## Aceite
- [x] Folhas nas 4 animações, normal e brilhante, com a geometria certa (`check_skins`).
- [x] Vista na ficha, no acampamento e em partida (`tools/capture_skin_caldeira.gd`).
- [ ] O dono joga com ela e aprova.
- [x] Fonte: Estrada Vitória no Difícil (`check_secret_rewards`), citada no painel do local, no fim da run e na ficha.

Sobra conhecida: a ponta de alguns jatos sai do quadro nas poses de ataque (até 15 px por quadro).
