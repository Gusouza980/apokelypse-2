# HD-2D, nível 2: piloto de profundidade na Floresta de Viridian

**Estado:** P0 a P4 prontos (2026-12-29), com o critério 5 (custo) não cumprido na Intel integrada e pendente na RTX 3050. Piloto: o dono decide, por capturas e jogo, se o nível 2 vai para outros mapas.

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

### P1 e P2 (2026-12-29)
**Como ficou montado**
- Campo `hd2d_depth` no bloco `terrain` do tema (só `viridian_forest`). `Hd2dStyle` chama `ClearingMap.set_depth_style`, que
  liga o uniforme `f_depth` do chão e do mato. Nos outros locais o ramo do chão nem é compilado (`GroundShader`).
- `shaders/low_sun.gdshaderinc`: um só vetor de sol (`LOW_SUN`) para árvore e muro. A árvore desfaz a projeção e testa tronco e
  copa pela mesma silhueta sorteada do sprite (6 perfis, com o pinheiro em cone); ~8 leituras por pixel, contra 12 da elipse. O muro
  caminha pelas bordas de tile até o sol, no máximo 3 leituras.
- **Chão ao sol mais claro** (`SUNLIT`): só escurecer não aparecia, porque o musgo já é quase preto em HD-2D.
- **Desvio do plano: o mato também entra na sombra** (`scenery_deco.gdshader`, calculado por vértice). Sem isso o capim claro
  tapava a sombra das árvores nas clareiras.
- A sombra da árvore também sobe no muro e cai na água, mais fraca (60 %).
- Muro: cara de 13 px dos 16 do tile (era 9), topo mais claro, quina iluminada em cima, ao norte e a oeste, borda leste e pé escuros.

**Capturas** (`docs/hd2d-floresta/`): `classico-antes-depois-1280x720.jpg` (400 inimigos) e `-1920x1080.jpg` (1000), colunas
Clássico | HD-2D antes | HD-2D depois, com recorte 2×; `ampliado-muro-antes-depois.jpg` e `ampliado-arvores-antes-depois.jpg`. Refazer:
`tools/capture_hd2d.gd -- --size=1920x1080 --site=viridian_forest --at=-1136,592 --count=1000`.

**Medição** (mesma GPU e linha de comando do P0; nós, derrotas e draws iguais aos do P0):

| ponto | janela | Clássico (ms) | HD-2D depois (ms) | HD-2D sobre o Clássico | HD-2D depois − antes |
|---|---|---|---|---|---|
| (0, 0) | 1280×720 | 14,90 / 14,88 | 16,63 / 16,88 | +1,9 | 0,0 |
| (-1136, 592) | 1280×720 | 15,77 / 15,91 | 16,59 / 16,64 | +0,8 | −0,3 |
| (0, 0) | 1920×1080 | 19,40 / 19,56 | 25,59 / 25,73 | **+6,2** | +0,1 |
| (-1136, 592) | 1920×1080 | 19,09 / 18,08 | 24,98 / 25,05 | **+6,4** | +0,4 |

Esta fatia custa até +0,4 ms, perto do ruído (rodadas iguais variam até 1,5 ms). O **critério 5 não é cumprido na Intel**: em 1080p
e em (0, 0) a 720p o HD-2D passa de +1,5 ms, e quase todo o custo já era do nível 1. Falta medir na RTX 3050.

**Conferido**
- Clássico na floresta, HD-2D em Pewter e HD-2D no mapa sem local: capturas antes × depois diferem em 108 a 449 px de 921.600, a
  mesma faixa de duas execuções do mesmo código (171 a 500 px).
- Janela do mapa movida com a câmera parada: a diferença fica em duas linhas de arredondamento que já existem com a
  profundidade desligada (7364 contra 6961 px). As sombras não mudam de lugar.
- `tools/check_hd2d.gd` ampliado: liga só na floresta, alterna na hora, não liga em Pewter nem no mapa sem local, não cria nó no
  mapa e não muda grade de tiro nem colisão. 17 checks das áreas tocadas passaram.

**Não verificado:** jogo na mão (passar por trás e contornar); RTX 3050; clima (neve, chuva) e a luta final da floresta com a
profundidade ligada; legibilidade de gemas de XP em captura (só o baú aparece); suíte inteira (fica para o P4).

### P3 e P4 (2026-12-29)
O dono aprovou P0 a P2 e mandou seguir.

**Como ficou montado**
- Folhagem procedural no próprio `hd2d_screen.gdshader`, sem textura, nó nem passe novo: um ruído largo decide onde há galho e onde
  há vão, e cada célula de 48 px tem uma folha com forma, direção e luz sorteadas. A folha cresce com a densidade do lugar, então
  não aparece cortada. Fora da faixa das bordas o shader nem calcula.
- `Hd2dStyle` manda a posição da câmera × 1,45 (`CANOPY_PARALLAX`; o chão é 1). O desenho se repete a cada 6144 px de camada, uns
  4200 px de mundo.
- Liga com `ClearingMap.depth_active()` (HD-2D e tema com `hd2d_depth`).
- **Decisão minha, fora do plano:** as copas somem em 0,6 s quando um disco de luta esconde as árvores do mapa (fenda, laboratório).
  O final próprio da floresta (Beedrill-rei) não abre disco, então ali elas continuam.
- As folhas ficam sobre tudo o que é do mundo naquela faixa, com até 92 % de cobertura: um inimigo, tiro ou gema colado na borda
  da tela pode ficar tapado até a câmera andar. Números de dano e HUD passam por cima.

**Medido no passe isolado** (40 posições de câmera sorteadas, 1280×720, 1280×800 e uma janela pedida em 1920×1080): as copas cobrem em média
11 % da tela, no máximo 15 %, e entram até 103 px pelos lados e 73 px em cima e embaixo (px lógicos). Andar 1 px muda cada ponto em no máximo 0,10
de brilho (sem salto), e a volta do desenho não tem emenda (diferença de 1/255).

**Custo** (Intel integrada; mesma linha de comando do P0, duas rodadas; nós, draws e derrotas iguais). `nvidia-smi` segue falhando.

| ponto | janela | Clássico (ms) | HD-2D antes do P3 (ms) | HD-2D com P3 (ms) | P3 (médias) | HD-2D sobre o Clássico |
|---|---|---|---|---|---|---|
| (0, 0) | 1280×720 | 15,36 / 14,89 | 16,91 / 16,57 | 16,89 / 17,01 | +0,2 | +1,8 |
| (-1136, 592) | 1280×720 | 15,46 / 15,84 | 16,21 / 16,54 | 16,28 / 16,26 | −0,1 | +0,6 |
| (0, 0) | 1920×1080 | 19,58 / 19,48 | 25,60 / 25,67 | 25,89 / 25,90 | +0,3 | **+6,4** |
| (-1136, 592) | 1920×1080 | 18,06 / 18,36 | 25,06 / 25,20 | 25,05 / 25,22 | 0,0 | **+6,9** |

O P3 fica dentro do alvo de 0,3 ms, na faixa do ruído. Depois da medição só mudou a transição no script, não o shader.

**Capturas novas** (`docs/hd2d-floresta/`): `copas-parallax-1280x720.jpg`, `-1280x800.jpg` e `-1920x1080.jpg` (sem copas | com copas | câmera
andada 140, 60, com recorte 2×); `ampliado-copas-parallax.jpg` (as duas posições); `final-classico-nivel1-nivel2-1920x1080.jpg` e
`final-arvores-classico-nivel1-nivel2-1920x1080.jpg` (Clássico | nível 1 | nível 2, 1000 inimigos). Refazer: `tools/capture_hd2d.gd` com
`--walk=140,60` para o parallax.

**Critérios de aceite**
1. *Clássico e outros mapas iguais:* imagem **cumprida** em Pewter (Clássico e HD-2D) e no Clássico da floresta: 0 a 177 px diferentes de
   921.600, contra 75 a 188 entre duas execuções do mesmo código. Os demais mapas não foram capturados, só o check de temas. O custo em outros
   mapas não foi medido (lá o ramo do passe de tela fica desligado).
2. *Sombras, muros e legibilidade:* **cumprido em captura** com 1000 inimigos, com a ressalva da faixa da borda acima. Gemas não aparecem isoladas nas capturas.
3. *Passar por trás, encostar, contornar:* grade de tiro e colisão iguais no check; **não testado na mão**.
4. *Sem emendas:* **cumprido** (P1 para o chão; passe isolado para as copas).
5. *Até +1,5 ms:* **não cumprido na Intel** em 1080p (+6,4 e +6,9) nem em (0, 0) a 720p (+1,8); quase tudo já era do nível 1. **RTX 3050 não medida.**
6. *Checks:* **cumprido**: suíte inteira no código final, 374 checks, 0 falhas (576 s), na árvore de trabalho com alterações não commitadas de outras sessões.
7. *Decisão do dono:* pendente.

**Não verificado:** jogo na mão, inclusive o conforto do parallax em movimento contínuo; RTX 3050; clima (chuva, neve) e a luta final com o
nível 2 ligado; as copas durante cinemáticas com zoom.

## Remoção do P3 (2026-12-29)

O dono não gostou das copas em primeiro plano nos cantos da tela. O código do P3 (e os trechos
de check e captura que o cobriam) voltou ao estado de `c0796436`. Ficam as sombras longas e os
muros mais altos. As capturas `copas-parallax-*` ficam só como registro.
