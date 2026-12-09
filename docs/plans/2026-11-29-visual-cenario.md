# Plano: visual novo do cenário da clareira

- Data: 2026-11-29
- Pedido original (dono): "Quero montar um visual bem mais bonito, charmoso e realista, sem perder
  a identidade da pixel art". Testar o que o Godot oferece: shaders `canvas_item` (vento na grama e
  nas copas, água animada com reflexo e espuma, variação de cor), sombras projetadas, luz ambiente,
  `PointLight2D`/`CanvasModulate`, partículas ambientes (folhas, poeira, vaga-lumes) e decoração em
  camadas.
- Resultado visível ao jogador: o chão deixa de ser um chuvisco de pixels marrons e verdes. A grama
  tem tons que variam em manchas grandes, folhas de capim e ondas de vento que passam por cima. A
  terra forma manchas orgânicas com borda, e o claro inicial tem contorno irregular. Sombras de nuvem
  passam devagar pelo chão, pelos muros, pela água e pelas árvores. As árvores (seis silhuetas, como
  no web) balançam ao vento e projetam sombra no chão. Os muros viram rochedos com topo de musgo,
  face de pedra e sombra. A água tem fundo e raso, ondinhas que andam, espuma que vai e volta na
  margem, reflexo das nuvens e brilhos de sol. Tufos de capim, flores, juncos, pedrinhas e cogumelos
  enfeitam o mapa, balançam e se afastam quando o Charmander passa. No ar, pólen, folhas caindo das
  copas, névoa sobre os lagos e vaga-lumes.
- Fora de escopo: colisão, `world_gen.gd`, `walk_grid.bin`, flow field, o que é sólido, props
  interativos do web (pedra quebrável, baú, altar, armadilha, fonte), troca de bioma, a arena da
  fenda e o laboratório do Mewtwo, a horda (só conferir a ordem de desenho).

Regras: `CLAUDE.md` 1.1 (massa x nó), 1.5 (VFX no GL Compatibility), 1.6 (medir), 2.2 (fidelidade).

## 1. Como o web desenha o mapa (fonte)

| Peça | Arquivo | Como é |
| --- | --- | --- |
| Chunk do chão | `js/world/world.js:703` `chunkImage`, `js/world/tiles.js:390` `paintChunk` | imagem por chunk, tile de 16 px de arte, `PX = 2` (tile de 32 px de mundo) |
| Chão | `tiles.js:433` `paintFloor` | paleta `floor` de 3 verdes + pontos `speck`/`light`; terra vem de um campo contínuo `fbm(gx/S, gy/S, seed+303)` com `S = 6·T` (manchas orgânicas), lábio escuro em cima e grama invadindo embaixo; detalhes por tile: matojo (`d < 0,18`), flor (`< 0,26`), pedrinha (`< 0,32`) |
| Muro | `tiles.js:479` `paintWall` | topo com tramado `wallTop`, cara frontal de 6 px quando o sul não é muro, cantos arredondados, luz ao norte |
| Água | `tiles.js:516` `paintLiquid` | distância à margem `d` dentro do tile (inclui cantos internos): `d<1` margem, `<2` espuma, `<4` raso, `<6` misto, fundo; ondas de 3 px |
| Brilho na água | `world.js:921` `drawLiquid` | um traço de `3×1` px de arte por tile, alfa `k·0,7`, `k = (sin(t·1,6 + fase)+1)/2` |
| Árvore | `tiles.js` `PAINT.tree` | 6 silhuetas (`variant = H(tx,ty,51)·6`): bolas, pino, roble, bifurcada, baixa, torcida; `lumpy` + `leafShade` (luz de cima-esquerda), contorno `#14200f` |
| Sombra de prop | `world.js:1003` | elipse `rgba(0,0,0,.3)`, raios `r·1,1 × r·0,38` (árvore `r = 13`) |
| Capim (prop) | `world.js:406`, `tiles.js:762` | onde `fbm(tx/5, ty/5, seed+707) > 0,66` e `H(...,808) < 0,75`; 2 quadros, o segundo "mecido" (`sin(t·2,4 + wiggle) > 0,55`) |
| Vinheta | `world.js:1076` | radial, 0 → 0,5 de preto |

Paleta do Bosque Umbrío (`tiles.js:13`): chão `#3e7a39 #44813d #397134`, terra `#7d6742 #735e3b
#86704a`, muro topo `#5d6e49 #677a50 #566544`, cara `#3e4934 #363f2d`, água `#3b7fc6`, fundo
`#2c64a6`, espuma `#b3defa`, margem `#2b5b2a`, folhas `#235a2b #2f7535 #45943f #64b252`, tronco
`#5b3b22 #7a5130`, capim `#2f6b2c #4c9a3f #7cc45a`.

No Godot hoje (`scripts/clearing_map.gd`): chunks de 16×16 tiles pintados pixel a pixel em
GDScript (`Image.set_pixel`), com cache por "variante" de tile (o chão se repete), terra por hash em
blocos de 4 px (vira chuvisco), só 3 árvores (`Sprite2D` por árvore, 210 no mapa), sem capim nem
pedras. `atmosphere.gd` põe pólen, névoa e fachos em posições fixas do mapa antigo (perto de
`(544, 340)`), que não acompanham a câmera.

## 2. Como fica no Godot

### 2.1 Chão, muros e água: um shader só (`shaders/terrain.gdshader`)
- Um único `CanvasItem` (`TerrainLayer`, `_draw` de um retângulo do tamanho do mapa, z −5) com
  `terrain.gdshader`. Entrada: textura de dados `SPAN_X × SPAN_Y` (128 × 96, um texel por tile,
  `R = tipo`, `G = árvore`), lida com `texelFetch` (sem filtro). Fora do mapa conta como muro, como
  em `WorldGen.terrain`.
- Tudo é calculado na grade de **pixel de arte** (`floor(mundo / PX)`), então os pixels saem nítidos
  com `PX = 2`, sem borrar. Cores vêm de paletas fixas (quantizadas com pontilhado ordenado), não de
  gradientes suaves.
- Substitui os chunks pintados em GDScript: some o custo de pintar (e o engasgo ao entrar em chunk
  novo) e o chão deixa de repetir.
- Chão: grama com variação de tom em manchas grandes (ruído de baixa frequência, duas paletas: verde
  frio e verde-amarelado), folhas de capim verticais de 2–3 px, matojos e flores como no web, ondas
  de vento (faixa que anda e clareia a ponta do capim). Terra: campo contínuo como no web (lábio
  escuro em cima, grama invadindo embaixo); claro inicial com borda irregular.
- Sombras projetadas (sol de cima-esquerda, coerente com a luz das copas): elipse pontilhada sob
  cada árvore deslocada para baixo-direita (lida de `G` nos 3×3 tiles vizinhos), faixa de sombra ao
  sul e a leste dos muros.
- Muros: mesmo desenho do web (topo, cara de 6 px, cantos arredondados), com topo de musgo e pedra,
  franja de grama pendurada na borda e cara com veios.
- Água: faixas por distância à margem como no web, espuma que oscila, ondinhas de 3 px que andam,
  reflexo das nuvens (o mesmo campo das sombras, invertido) e brilhos de sol que piscam.
- Sombra de nuvem: ruído lento em coordenadas de mundo, escurece ~12%; a mesma função entra no
  shader das árvores para elas escurecerem junto.
- `uniform veil`: quando a fenda ou o Mewtwo escondem as árvores (`hold_disc`/`open_disc`), a sombra
  delas some no mesmo raio.

### 2.2 Árvores (`clearing_map.gd` + `shaders/tree_sway.gdshader`)
- As 6 silhuetas do web (`lumpy`, `leafShade`, `pineLayer`) portadas, com 5 tons de folha (realce na
  borda iluminada e reflexo frio na sombra) e 3 px de folga lateral para o balanço.
- Continuam um `Sprite2D` por árvore (precisam do Y-sort com o jogador; 210 no mapa todo, criadas por
  chunk perto da câmera como hoje). Um `ShaderMaterial` compartilhado: o balanço desloca cada linha
  da copa por um número **inteiro** de pixels de arte (mais no topo, nada no tronco), com fase pela
  posição da árvore; nuvens passam por cima.

### 2.3 Decoração em lote (`scripts/scenery_deco.gd` + `shaders/scenery_deco.gdshader`)
- Um `MultiMeshInstance2D` (z −4: acima do chão, abaixo de tudo o que anda) com todas as peças do
  mapa, colocadas uma vez por hash determinístico por tile. Atlas pintado em código (células de
  16×16 px de arte): 2 tufos de capim, 3 flores, junco, 2 pedrinhas, cogumelo, samambaia.
- Regras: capim onde o web põe capim (`fbm(tx/5, ty/5, 708) > 0,66`); tufos soltos e flores
  esparsos; juncos em tiles de chão vizinhos à água; cogumelos e samambaias perto de árvores;
  pedrinhas na terra e ao pé dos muros. Nada em muro, água ou tile de árvore.
- Shader: balanço por linhas inteiras (como as árvores) e, perto do jogador (`uniform push`), a
  ponta se inclina para longe dele.

### 2.4 Ar e luz (`scripts/atmosphere.gd`)
- Pólen/poeira: quadradinhos de 1 px de arte, em coordenadas de mundo, com o emissor seguindo a
  câmera.
- Folhas caindo: `GPUParticles2D` com pontos de emissão nas copas de todas as árvores (textura de
  pontos), 4 quadros de folha virando (`particles_anim`).
- Névoa sobre os lagos: pontos de emissão nos tiles de água.
- Vaga-lumes: aditivos, piscando (rampa de cor), emitidos perto das árvores e da água.
- Fachos de sol: os 3 de hoje, presos à câmera (com leve paralaxe).
- `CanvasModulate` (`Grade`) um pouco mais quente; as luzes de fogo (`PointLight2D`, já existentes)
  continuam somando por cima.

### 2.5 Ordem de desenho (horda)
Chão z −5, decoração z −4, raiz com Y-sort z 0 (jogador, árvores), horda z 1 (MultiMesh, Y-sort só
entre si). Não muda: a Q1 de `2026-11-28-horda-em-lote.md` continua como está (opção (a), horda
na frente das árvores).

### 2.6 Desvios intencionais do web
1. Chão, muro e água por shader em vez de chunk pintado: mesma regra de tile e mesmas faixas, mas o
   padrão de pixels (hash) não é idêntico ao do web, e há animação (vento, ondas, espuma, nuvens).
2. Sombras de nuvem, sombras projetadas de árvore/muro, folhas, vaga-lumes e névoa não existem no web.
3. Capim do web é prop Y-sortido e quebrável; aqui é decoração em lote, sem colisão nem dano, por
   baixo dos personagens (seção 1.1).
4. Paletas ganharam tons intermediários (5 verdes, 5 terras) para o pontilhado; os tons do web estão
   entre eles.
5. Cara do muro com 9 px de arte (`FACE_H` em `terrain.gdshader`; 6 no web), para o rochedo ter
   mais volume. É só desenho, dentro do próprio tile do muro: a colisão não muda.
6. Árvores sem espelhamento (o web não espelha; o Godot antigo espelhava por hash) e com o pé em
   `p.y = fundo do tile − 4`, como no web (o Godot antigo usava o centro do tile).

## 3. Desempenho
- Medir antes e depois (seção 1.6) com
  `__GL_SYNC_TO_VBLANK=0 godot --path . --disable-vsync --fixed-fps 60 res://scenes/stress_horde.tscn -- --count=1000 --fire=1 --horde=1`
  e com `--count=0`, duas vezes cada, na tomada.
- Custo esperado: o shader do chão roda uma vez por pixel da tela (≈ 13 leituras de textura e alguns
  hashes); sai o custo de CPU de pintar chunks. Decoração: um draw call. Partículas: 4 emissores.

## 4. Passos e critérios de aceite
1. Shaders e scripts novos; cena da clareira com o visual novo.
2. Capturas (`tools/capture_scenery.gd`, salva `root.get_texture().get_image()`) mostradas ao dono
   antes de polir.
3. Medição antes/depois, ≥ 2 execuções por caso, sem regressão relevante (média ≤ 16,6 ms, p99 ≤ 25 ms
   com 1000 + tiro).
4. `tools/check_*.gd` continuam passando.
5. Colisão e geração iguais: `solid()` e `WorldGen` sem mudança.

## 5. Resultados

### Medição antes (2026-11-29, na tomada, i7-13620H + RTX 3050 Laptop, NVIDIA/Linux)

| Caso | Execução | avg (ms) | p95 | p99 | max | nós | draws |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1000 + tiro | antes r1 | 9,42 | 16,03 | 21,30 | 27,81 | 957 | 162 |
| | antes r2 | 9,66 | 16,19 | 22,34 | 28,29 | 957 | 162 |
| 0 + tiro (cenário) | antes r1 | 1,27 | 1,45 | 6,00 | 7,06 | 185 | 64 |
| | antes r2 | 1,25 | 1,48 | 5,89 | 6,16 | 185 | 64 |

Scripts antigos guardados nas notas da sessão (`visual-cenario-antes/`).

### Andamento
- Arquivos novos: `shaders/scenery_common.gdshaderinc` (hash igual a `PmdHash.unit`, ruído e fbm
  iguais a `WorldGen`, pontilhado 4×4, nuvens, rajadas), `shaders/terrain.gdshader`,
  `shaders/tree_sway.gdshader`, `shaders/scenery_deco.gdshader`, `scripts/scenery_deco.gd`,
  `tools/capture_scenery.gd`. Reescritos: `scripts/clearing_map.gd` (sem pintura de chunk em
  GDScript; `solid()`, `bounds()` e o esconder de árvores iguais), `scripts/atmosphere.gd`.
- Capturas: `godot --path . --fixed-fps 60 -s res://tools/capture_scenery.gd -- --out=/pasta --tag=x [--foes=20]`
  (precisa de janela). Comparativo: `tools/visual-cenario-capturas.png`.
- Ajustes feitos depois da 1ª captura: água funda por manchas de ruído (o fundo por tile fazia
  quadrados); muros com pedras irregulares e cara de 9 px (`FACE_H`, era 6 no web) para dar volume;
  menos cogumelos e pedrinhas.

### Medição intermediária (versão das capturas, antes de polir)

| Caso | Execução | avg (ms) | p95 | p99 | max | nós | draws |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1000 + tiro | v3 r1 | 9,54 | 16,24 | 21,35 | 90,08 | 947 | 161 |
| | v3 r2 | 9,79 | 16,65 | 22,49 | 29,95 | 947 | 161 |
| 0 + tiro (cenário) | v3 r1 | 1,76 | 2,22 | 6,10 | 6,94 | 175 | 63 |
| | v3 r2 | 1,81 | 3,69 | 5,84 | 15,22 | 175 | 63 |

Leitura: com 1000 + tiro, a diferença fica dentro do ruído entre execuções (antes 9,42–9,66). O pico
de 90 ms apareceu só em r1 e não se repetiu. O cenário sozinho custa +0,5 ms (1,26 → 1,78), em
troca de não pintar mais chunks na CPU. Esse custo é provavelmente o shader do chão rodando em cada
pixel da tela. A medição final vem depois do polimento.

### Polimento pós-aprovação (dono aprovou a direção em 2026-11-29)
- Névoa sobre os lagos menor e mais leve (escala 0,8–1,5, alfa 0,09); nas capturas aparecia
  como manchas brancas grandes.

### Medição final (2026-11-29, na tomada, mesmo hardware)

| Caso | Execução | avg (ms) | p95 | p99 | max | nós | draws |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1000 + tiro | final r1 | 9,35 | 15,82 | 20,92 | 28,03 | 947 | 161 |
| | final r2 | 9,70 | 16,70 | 21,70 | 30,08 | 947 | 161 |
| 0 + tiro (cenário) | final r1 | 1,78 | 2,30 | 5,88 | 10,20 | 175 | 63 |
| | final r2 | 1,76 | 2,22 | 5,88 | 6,04 | 175 | 63 |

Contagem de nós e mortes (8143) idêntica entre execuções e igual à de antes: a simulação não
mudou. Leitura:
- 1000 + tiro: média 9,54 → 9,53 ms e p99 21,8 → 21,3 ms (antes → depois, média das duas
  execuções). Sem regressão; dentro da meta (≤ 16,6 / ≤ 25).
- Cenário sozinho: +0,5 ms (1,26 → 1,77), custo do `terrain.gdshader` em cada pixel. −10 nós
  (sem os 9 `Sprite2D` de chunk, +1 polígono e +1 MultiMesh).
- Se faltar folga em GPU fraca, o primeiro corte é a sombra das árvores no shader do chão
  (12 leituras de textura por pixel), depois o reflexo de nuvem na água.

### Critérios de aceite
- [x] Visual novo, capturas mostradas e direção aprovada pelo dono (2026-11-29).
- [x] Medição antes/depois, 2 execuções por caso, sem regressão relevante.
- [x] `tools/check_*.gd`: 30 de 30 passam. `check_title_t9` saiu com código 1 uma vez, sem
  mensagem de erro guardada, e passou nas 6 execuções seguintes. Ele sorteia golpes sem seed e
  não usa o cenário. Fica anotado como teste instável, de antes desta fatia.
- [x] Colisão e geração iguais: `solid()`, `bounds()` e `world_gen.gd` não foram tocados.
- [ ] Não verificado: o jogo rodando de verdade numa partida longa, a fenda e o Mewtwo **na tela**
  (a sombra das árvores escondidas some pelo `veil`; `check_rift` e `check_mewtwo_intro`
  passam, mas rodam sem janela) e GPU integrada.

## 6. Correção pedida pelo dono: colisão com árvores e montanhas (2026-11-29)

Pedido: "o jogador está atravessando as árvores e montanhas. Apenas pokemons voadores devem poder
sobrevoar as árvores e montanhas. O restante deve travar ao encostar nelas. No caso da árvore, é
importante ter uma noção de profundidade, isto é, o jogador consegue passar atrás dela, mas o início
do caule deve bloquear".

Causa: o jogador usava só `move_and_slide()`, e o mapa não tem colisor de física (nem antes desta
fatia), então nada o parava. Inimigos voadores, ao contrário, eram barrados por muro e árvore
(`wild_enemy.can_step` só liberava a água para eles).

Web (fonte): `js/world/world.js:573` `collide(e)`: muro = caixa do tile (empurra o círculo para
fora, duas passadas); árvore = círculo `r + 13` no pé `p = (centro do tile, fundo − 4)`. O
jogador sempre colide (`player.js:679`); inimigo com `flying` (`G.Sprites.hovers(dex)`, campo
`hv` de `sprites-meta.js`) não colide e anda reto (`pathing.js:11`).

Feito:
- `ClearingMap.push_out(pos, r)`: porte de `collide()`. Dentro da fenda/laboratório (`veil`), só o
  anel de muro dela vale (como em `solid()`).
- Tronco no pé da árvore, raio 13, como no web (`ClearingMap.tree_foot`, `TREE_R`), em `solid()`,
  `push_out()` e `wild_enemy.can_step`. Antes era raio 16 no centro do tile. O pé é também a origem
  do Y-sort do `Sprite2D` da árvore: quem está acima do pé passa por trás da copa; o pé trava.
- `charmander.gd`: depois do `move_and_slide()`, `_collide_map()` empurra o corpo (raio 12) para
  fora, salvo se a espécie flutua.
- `data/hovers.json` (140 dex com `hv = 1`, gerado de `sprites-meta.js` por `tools/export_hovers.js`).
  "Voador" aqui é "flutua no sprite", o mesmo critério dos inimigos no web. Ex.: Zubat (41) voa;
  Pidgey (16) não (anda no chão no SpriteCollab).
- Inimigo que flutua passa por cima de muro, árvore e água e ignora o flow field (`horde_system`,
  `wild_enemy`).
- Desvio do web: no web o **jogador** voador também colide; aqui ele sobrevoa (pedido do dono).

Teste: `tools/check_collision.gd` (muro para o jogador encostado; tronco trava de baixo e de lado;
por trás da copa passa e fica com Y menor que o pé; voador entra no muro; `can_step` de inimigo
que anda/voa em muro e tronco; `solid()` no pé). 31 de 31 `tools/check_*.gd` passam.

Medição (na tomada, 2 execuções). Mortes mudaram (8143 → 8806) porque os voadores agora vão reto;
iguais entre execuções.

| Caso | Execução | avg (ms) | p95 | p99 | max | nós | draws |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1000 + tiro | r1 | 8,68 | 14,60 | 18,78 | 26,28 | 1009 | 171 |
| | r2 | 8,70 | 14,78 | 17,86 | 24,49 | 1009 | 171 |
| 0 + tiro | r1 | 1,73 | 2,40 | 5,92 | 6,52 | 175 | 63 |
| | r2 | 1,74 | 2,43 | 5,92 | 6,57 | 175 | 63 |

Não verificado: andar de verdade com o teclado numa partida (o teste chama o mesmo
`_collide_map()`, mas move o jogador à mão).

Pendente (dono): "as árvores ainda estão muito feias" — próxima fatia de visual das árvores.

## 7. Árvores novas (pedido do dono: "as árvores ainda estão muito feias")

- `scripts/tree_painter.gd` (novo) pinta as árvores no carregamento; `clearing_map.gd` só escolhe a
  textura. Saiu o porte direto de `PAINT.tree` do web (discos chapados de 4 tons + contorno preto).
- Mantido do web: as 6 silhuetas e a ordem (`variant = H(tx, ty, 51)·6`: bolas, pino, roble,
  bifurcada, baixa, torcida), tamanho parecido (30–44 px de arte de largura), luz de cima-esquerda.
- Novo (desvio intencional, para ficar "bonito, charmoso e realista" sem sair da pixel art):
  - copa feita de cachos (elipses) com volume (normal de esfera) e textura de montinhos de folha
    (células de 5 px), quantizada em 7 tons; sol no alto da copa, sombra embaixo;
  - borda escura onde um cacho da frente encontra um de trás, borda clara do lado do sol;
  - contorno verde-escuro, mais claro no lado do sol (em vez de `#14200f` em volta toda);
  - tronco com casca (luz à esquerda, veios, sombra da copa no alto) e raízes; galhos à mostra na
    bifurcada; pinheiro em camadas com franja dentada e agulhas;
  - 2 paletas (verde frio e verde-amarelado, `H(tx, ty, 52) < 0,3`), 12 texturas no total.
- Pé, colisão e Y-sort não mudam (`tree_foot`, raio 13).
- Comparativo: `tools/visual-cenario-arvores.png`.

Medição com as árvores novas (na tomada, 2 execuções; mesmas mortes, nós e draws da seção 6):

| Caso | Execução | avg (ms) | p95 | p99 | max |
| --- | --- | --- | --- | --- | --- |
| 1000 + tiro | r1 | 9,08 | 15,42 | 18,88 | 26,56 |
| | r2 | 9,11 | 15,27 | 19,60 | 27,09 |
| 0 + tiro | r1 | 1,78 | 2,48 | 5,94 | 11,98 |
| | r2 | 1,75 | 2,41 | 5,96 | 6,69 |

+0,4 ms na média com 1000 (8,69 → 9,10), p99 19,2; dentro da meta. Pode ser a copa um pouco maior
(mais pixels no `tree_sway`) ou variação entre rodadas. 31 de 31 `tools/check_*.gd` passam.

Árvores novas aprovadas pelo dono (2026-11-29).

## 8. Horda atrás das árvores e travada no tronco (pedido do dono, 2026-11-29)

Pedido: "os selvagens estão passando por cima das árvores. Não tão passando por trás, nem sendo
bloqueados".

Causas: (1) a horda é um único `MultiMeshInstance2D` em z 1, acima de tudo o que é Y-sortido (a
opção (a) da Q1 de `2026-11-28-horda-em-lote.md`), então sempre aparecia por cima das copas; (2)
`wild_enemy.can_step` testava só o ponto dos pés contra o tronco (raio 13), então o corpo do
inimigo invadia a árvore.

Feito:
- Teste de profundidade por pixel no `horde_sheet.gdshader`: `ClearingMap` carimba uma vez a
  silhueta parada de cada árvore numa textura R8 do mapa (2048 × 1536, 1 byte por pixel de arte, 3 MB)
  com a linha de tile do pé da árvore mais à frente. O `HordeRender` manda o Y dos pés de cada
  inimigo no canal r da cor da instância (o shader usa 1 como tinta). Se a árvore que cobre o
  pixel tem o pé abaixo do pé do inimigo, o pixel do inimigo some e a copa aparece. Mesmo
  resultado do Y-sort dos nós, sem dividir a horda (a Q1 continua na opção (a): a ordem de desenho
  não mudou; só a copa passa a cobrir quem está atrás).
- Árvores escondidas pela fenda/Mewtwo (`veil`) não cobrem a horda.
- Tronco: `can_step` usa raio 13 + corpo (`balance.json` `horde.radius` = 14), como o
  `collide()` do web (`r + p.r`).
- Limites: a silhueta é a da árvore parada (o balanço mexe até 2 px no topo da copa); a barra de
  vida da horda continua por cima de tudo. Inimigos que são nó (`wild_enemy`, z 1) e chefes não
  usam esse teste.

Teste: `tools/check_collision.gd` ganhou o corpo do inimigo no tronco e a copa no mapa de
profundidade; captura conferida (Rattata e Caterpie somem atrás das copas). 31 de 31 checks passam.

Medição (na tomada, 2 execuções; mortes 7647, iguais entre execuções, mudam porque o tronco
segura mais os inimigos):

| Caso | Execução | avg (ms) | p95 | p99 | max | nós | draws |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 1000 + tiro | r1 | 9,49 | 15,35 | 18,13 | 24,21 | 912 | 153 |
| | r2 | 9,52 | 15,18 | 18,12 | 26,42 | 912 | 153 |
| 0 + tiro | r1 | 1,76 | 2,52 | 5,91 | 9,08 | 175 | 62 |
| | r2 | 1,75 | 2,52 | 5,80 | 7,12 | 175 | 62 |

Dentro da meta. Não medido: o tempo extra de carregamento para montar o mapa de profundidade.
