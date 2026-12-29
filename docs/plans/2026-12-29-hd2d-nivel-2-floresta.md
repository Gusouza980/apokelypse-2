# HD-2D, nível 2: piloto de profundidade na Floresta de Viridian

**Estado:** em execução (2026-12-29). Piloto: o dono decide, por capturas e jogo, se o nível 2 vai para outros mapas.

## Pedido original
"Pode planejar o 2D-HD. Vamos aplicar ele apenas ao primeiro mapa, por enquanto."

Entendido como: o **nível 2** (profundidade) só na Floresta de Viridian (`viridian_forest`), o primeiro mapa de Kanto. O nível 1 (tilt-shift, bloom, grade e luz) continua como está, em todos os mapas.

## Frase do lugar (skill `criar-mapa`)
O sol entra baixo pela mata e alonga a sombra de troncos e barrancos; o jogador lê melhor onde há obstáculo e a floresta ganha volume, sem que rota, colisão ou onda mudem.

## O que o mapa já tem (lido em 2026-12-29)
- Árvores (`set: forest`) são `Sprite2D` com Y-sort no pé, profundidade para a horda e copa balançando (`scripts/clearing_map.gd`, `shaders/tree_sway.gdshader`). Passar por trás **já funciona**.
- `shaders/terrain.gdshader` (`ground_style` 1): sombra de árvore é uma elipse curta de 15,5 × 6 px de arte (`tree_shadow`), sombra de muro de 6 px e 4 px (`wall_shadow`), cara do muro de 9 px de 16 (`FACE_H`).
- `data/site_themes.json`: `dapple` 0.2 (manchas de sol), `air` com névoa 0.34, feixes de luz 0.26 e 70 esporos.

Portanto o piloto **reforça o volume**, sem arte nova nos passos 1 e 2, e não duplica feixes, névoa nem manchas de sol.

## Resultado visível ao jogador (só em HD-2D, só nesta floresta)
1. **Sombras longas** de árvores, com perfil de tronco e copa no lugar da elipse, e de muros, todas na mesma direção.
2. **Muros mais altos**: cara maior, quina iluminada no topo e escurecimento no pé.
3. **Copas em primeiro plano** nas bordas da tela, com parallax: andam em ritmo diferente do chão, suaves e sem cobrir o centro, inimigos próximos, tiros nem avisos.

## Fora de escopo
Outros mapas e arenas (inclusive a arena do chefe deste local, se houver troca de ambiente), normal maps, sombra projetada de personagens e inimigos, mudança de colisão ou caminho, câmera 3D. O Clássico não muda.

## Referência web
Não há equivalente: desvio intencional, como o nível 1. O Clássico segue o web.

## Regras
- Colisão, grade de tiro, spawns, mecânicas do chão e profundidade das árvores **não mudam**. A cara mais alta do muro é desenhada dentro do próprio tile de muro.
- Ligado por uniformes (padrão desligado = shader atual). A escolha do mapa vem de um campo `hd2d_depth` no tema do local (`data/site_themes.json`), não de um `if` com o nome do mapa.
- Sem nó por árvore além dos que já existem e sem passe de tela novo: o primeiro plano entra em `shaders/hd2d_screen.gdshader`.
- Orçamento: o HD-2D inteiro continua em **até +1,5 ms** sobre o Clássico.

## Passos
0. **P0, base.** Capturas reais da floresta em escala de jogo (Clássico e HD-2D) e medição no `stress_horde` com `--site=viridian_forest --seed=1 --fixed-fps 60`, 1280×720 e 1920×1080, duas rodadas. Os números do nível 1 são de outro cenário e não servem de base.
1. **P1, sombras longas** de árvore e muro. Conferir o alcance entre tiles (mais leituras por pixel) e as emendas da janela móvel.
2. **P2, volume dos muros**: cara, quina e pé, só neste estilo de chão.
3. **Parada para aprovação:** capturas lado a lado e teste na mão.
4. **P3, copas em primeiro plano** com parallax.
5. **P4, fechamento:** medição, capturas, `tools/check_hd2d.gd` ampliado (liga só na floresta, desliga no Clássico e em outro mapa), suíte inteira e registro.

Um commit por passo, direto na `main`. P1 a P3 e as capturas vão para **subagente Opus 5.6, esforço médio**.

## Critérios de aceite
1. Clássico e os outros mapas em HD-2D: capturas e custo iguais aos de antes.
2. Na floresta em HD-2D: sombras longas e muros mais altos visíveis na escala de jogo; inimigos, tiros, avisos e itens legíveis na onda densa.
3. Passar por trás, encostar e contornar árvore e muro se comporta como antes.
4. Sem emendas entre pedaços nem sombra "andando" quando a janela do mapa se move.
5. Dentro de +1,5 ms sobre o Clássico nas duas resoluções.
6. Checks da área e suíte inteira passam.
7. Decisão do dono: estender a outros mapas, ajustar ou reverter.

## Registro
### P0, base (2026-12-29)
Captura: `docs/hd2d-floresta/base-classico-hd2d-1920x1080.jpg` (Clássico | HD-2D nível 1, ponto com árvores e muros em
(-1136, 592), 1000 inimigos).

**GPU desta sessão: Intel integrada** (`Mesa Intel(R) Graphics (RPL-P)`). O driver da NVIDIA não estava carregado
(`nvidia-smi` falha), então os números **não** se comparam com os do nível 1 (RTX 3050).

`stress_horde -- --site=viridian_forest --seed=1 --count=1000 --horde=1 --cast=1 --fire=1 --duration=12`, `--fixed-fps 60
--disable-vsync`, duas rodadas. Nós e derrotas iguais entre rodadas e entre estilos (HD-2D tem 4 nós a mais, os do nível 1).

| ponto | janela | Clássico avg (ms) | HD-2D nível 1 avg (ms) | diferença | derrotas |
|---|---|---|---|---|---|
| (0, 0) | 1280×720 | 16,77 / 15,28 | 16,68 / 16,86 | +0,7 | 6801 |
| (-1136, 592) | 1280×720 | 16,32 / 15,80 | 16,44 / 17,38 | +0,9 | 4547 |
| (0, 0) | 1920×1080 | 19,35 / 19,57 | 25,62 / 25,56 | **+6,1** | 6801 |
| (-1136, 592) | 1920×1080 | 18,75 / 18,53 | 24,44 / 24,72 | **+5,9** | 4547 |

Nesta GPU o **nível 1 sozinho já passa** do orçamento de +1,5 ms em 1080p, antes de qualquer mudança desta fatia.
