# Plano: fatia 1 do Apokelypse2 (clareira, Charmander, três ataques)

- Data: 2026-11-28
- Pedido original: Criar o plano completo da primeira fatia do Apokelypse2 em Godot 4.7 (projeto em `/home/gustavo/godot-projects/apokelypse-2`, referência o jogo web em `/home/gustavo/Work/personal/apokelypse`). A fatia cobre um mapa pequeno jogável, um personagem e três ataques para testar o visual; a direção visual organizada e agradável, em cima dos sprites públicos e do VFX do jogo web; os próximos passos concretos no Godot. Também começar a criar esse mapa, o personagem e os três ataques. Não rodar o jogo nem exportar.
- Resultado visível ao jogador: ao dar play na cena principal, o Charmander anda numa clareira fechada do Bosque Umbrío, mira com o mouse, e três ataques de fogo (Ascuas, Lança-chamas, Giro de Fogo) aparecem sozinhos para comparar o visual com o jogo web.
- Fora de escopo: inimigos, dano, level-up, gemas, horda, Firebase, cooperativo, gacha, i18n do jogo web, changelog, Discord, outras espécies, outros golpes, shiny, export, lojas.

Estado: a fatia já está criada neste repositório. Um modelo que receber este plano **não recria** os arquivos. Só mexe num arquivo se um critério de aceite falhar quando o dono abrir o Godot. Não roda export. Não abre o jogo se o dono não pediu para ver.

## 1. Contexto atual (como está hoje)

- Jogo web de referência: canvas, mundo em pixels de tela. `G.Sprites.PX = 2` em `js/core/sprites.js` (1 px de arte = 2 px de mundo). Direções da folha: 0 baixo, 1 baixo-direita, 2 direita, 3 cima-direita, 4 cima, 5 cima-esquerda, 6 esquerda, 7 baixo-esquerda. Função `dirFromAngle`.
- Charmander é o dex 4. Ficha em `js/data/pokedex.js`: `hp 88`, `spd 105`, tipo fogo, starter. Golpe inicial `ember` em `js/data/starters.js`.
- Geometria da folha em `js/data/sprites-meta.js`, chave `4`:
  - Idle: w 32, h 40, n 4, r 8, d `[12, 8, 8, 8]`, ax 15.5, ay 23.5
  - Walk: w 32, h 32, n 4, r 8, d `[6, 8, 6, 8]`, ax 15.5, ay 19.5
  - Shoot: w 32, h 40, n 10, r 8, d dez vezes `2`, ax 16.5, ay 23.5
  - Charge: w 32, h 40, n 10, r 8, d dez vezes `2`, ax 16.5, ay 23.5
  - `d` é duração do quadro em 1/60 s. Os pés ficam no pixel (ax, ay).
- No disco do jogo web, `assets/pokemon/4/Charge.png` é o mesmo arquivo que `Shoot.png` (mesmo md5). Não desenhar outra Charge. O gesto do Giro de Fogo usa essa folha; a forma que gira é outra.
- Animação de cast em `js/entities/player.js`, `Player.cast`: projectile e beam → Shoot; orbit → Charge. Não reinicia se `_castAnimT > 0` (trava de 0,2 s) nem se a animação atual ainda não passou de 65% (`progress() < 0.65`). Velocidade da animação = `max(1, duração / (cd * 0.9))`. Andar usa Walk a `spd / 110`; parado usa Idle.
- Mira desta fatia é a manual do web (`applyManualAim`): o mouse define `aim`. Com mira manual o corpo olha sempre para o `aim`, não para o lado do passo.
- Paleta do chão: bioma 0 de `js/world/tiles.js`, nome `Bosque Umbrío` (grama `#3e7a39` `#44813d` `#397134`, terra `#7d6742`, água `#3b7fc6` / fundo `#2c64a6`, espuma `#b3defa`, muro `#5d6e49`, face `#3e4934`, borda `#26301f`, folha e tronco nas mesmas linhas).
- Três ataques, todos em `js/data/moves/fire.js`, visual em `js/entities/vfx.js` e `js/entities/fx.js`:
  - `ember` / Ascuas: kind projectile, cd 0.52, speed 310, life 1.6, size 7. Forma `fire` (15×11, 3 quadros). Desenho centrado, escala `PX * drawScale`, `drawScale` começa em 1 (raio &lt; 8) e vai a `×1,6` em 320 px (`projectile.js`). Sobe `G.LIFT` (18). Some no muro. Estela `ember`: pixel de 2 px, cor da paleta índice 2 ou 3, velocidade para trás ×30 e vy −40, vida 0,35 s, a cada 0,04 s.
  - `flamethrower` / Lança-chamas: kind jet, cd 1.05, dur 0.46, radius 118, width 22. O desenho **não** é o sprite `flamejet`. É `drawFlameCone` em `js/entities/fx.js`: comprimento `10 + 17 * 2 * 3.41 * 0.92` = 116,6, meia-altura visual `flameVisHalf(22)` = 42, `JET_PAD` = 10. Boca a 26 px na frente (`raio 12 + 14`), desenho em `y - 18`. O cone para no primeiro muro (`ray` de 8 em 8 px).
  - `fire-spin` / Giro de Fogo: kind orbit, count 3, radius 62, speed 3 rad/s. Forma `firearc` (15×11, 3 quadros), escala `1.05 * PX` = 2,1. Elipse: `y *= 0.7`. Rotação do sprite `oa + π/2`, quebrada em 16 direções (`π/8`). Lift 18.
- Paleta fire de `js/entities/vfx.js`: `#6b1200`, `#b8300a`, `#ff6a1f`, `#ffb22e`, `#fff2a0` (contorno, escuro, médio, claro, branco).
- Hash do ruído: `G.U.hash` em `js/core/util.js`. Vetores fixos: `hash(3,5,1) = 0.82870252`, `hash(0,0,0) = 0`, `hash(12,4,7) = 0.98089057`.
- Projeto Godot antes desta fatia: só `project.godot` (Godot 4.7, GL Compatibility), `icon.svg`. Sem cenas.

## 2. Objetivo da mudança

- Cena principal `res://scenes/slice_clearing.tscn`. Play mostra a clareira e o Charmander no centro `(560, 368)`.
- Mundo usa a mesma unidade do canvas web (PX = 2). Câmera com zoom 2 só amplia: cada px de arte vira 4 px na tela de 1280×720. A velocidade em relação ao sprite continua a do web.
- Andar: WASD ou setas, 105 px/s, diagonal normalizada. Corpo `CharacterBody2D` flutuante (sem gravidade), círculo de raio 12. Não atravessa muro, lago, árvore nem pedra.
- Mira: mouse. O Charmander olha para o mouse nas 8 direções da folha. Walk ao andar, Idle parado, Shoot ao soltar Ascuas ou Lança-chamas, Charge ao ligar o Giro de Fogo.
- Os três golpes começam ligados e disparam sozinhos. Teclas `1`, `2`, `3` (e o teclado numérico) desligam e ligam. Texto do HUD em português do Brasil.
- Números que não podem “melhorar” sem pedido do dono:
  - Mapa 34×22 tiles, tile 32 px de mundo → 1088×704. Muro de 2 tiles na borda. Lago tiles x 6–10, y 5–7. Caminho de terra na coluna 17, linhas 15–19, alargado em 16–18 nas linhas 18–19.
  - Ascuas: cd 0,52 (primeira espera 0,15), velocidade 310, vida 1,6, cresce até ×1,6 em 320 px, escala base 2.
  - Lança-chamas: cd 1,05 (primeira espera 0,55), dura 0,46, comprimento máx. 116,6, meia-altura 42, pad 10.
  - Giro de Fogo: 3 orbes, raio 62, 3 rad/s, escala 2,1, lift 18. Não dispara de novo a cada 0,3 s; o anel fica enquanto a tecla 3 estiver ligada.
- Idioma: não há i18n no Godot ainda. Texto visível nasce em PT-BR, frase inteira, neste HUD:
  - Título: `Clareira — Bosque Umbrío`
  - Ajuda: `WASD anda   ·   mouse mira   ·   1 Ascuas   ·   2 Lança-chamas   ·   3 Giro de Fogo`
  - Com o golpe desligado, o nome ganha ` (fora)`. Exemplo: `1 Ascuas (fora)`.
- Não criar chave espanhola nem linha em `js/data/lang-pt.js`. Isto não é o jogo web.

## 3. O que não se deve fazer

- Não editar `index.html`, `dev.html`, `js/`, `tools/build.js`, changelog, `lang-pt.js`, Firebase, `updater.js` do jogo web.
- Não colocar texto de jogador em espanhol nesta cena.
- Não exportar o Godot, não gerar build de Android/Web/Windows, não mudar de GL Compatibility para Forward+.
- Não adicionar inimigo, dano, XP, câmera shake de gameplay, áudio, save.
- Não trocar o Charmander por outro Pokémon.
- Não substituir Ascuas / Lança-chamas / Giro de Fogo por outros golpes.
- Não desenhar o Lança-chamas com o sprite pequeno `flamejet`. O cone é o de `drawFlameCone`.
- Não “corrigir” `Charge.png` do dex 4. Ele é igual ao Shoot no repositório de origem.
- Não animar com filtro linear, mipmap ou suavização. Pixel art, filtro nearest, `fix_alpha_border` desligado nos `.import`.
- Não usar um nó por futuro inimigo. Esta fatia não tem horda; não antecipar a arquitetura com um gerenciador vazio.
- Não refatorar o jogo web “já que o número foi lido”.
- Não rodar o jogo nem o export enquanto o dono não pedir para ver. A criação desta fatia parou antes do F5 de propósito.

## 4. Arquivos que serão tocados

| Arquivo | Por quê | Task |
|---------|---------|------|
| `project.godot` | Cena principal, 1280×720, stretch keep + integer, filtro nearest, cor de fundo | T1 |
| `assets/pokemon/4/{Idle,Walk,Shoot,Charge}.png` | Folhas copiadas do web, sem edição | T2 |
| `assets/CREDITS.txt` | CC BY-NC 4.0 do SpriteCollab | T2 |
| `tools/gen_slice_assets.py` | Gera chão, props, sprites de VFX e `clearing.json` | T3 |
| `assets/maps/clearing.png` | Chão 1088×704 | T3 |
| `assets/props/tree_a.png`, `tree_b.png`, `rock.png` | Props em px de mundo (arte ×2) | T3 |
| `assets/vfx/ember.png`, `firearc.png` | Tiras de 3 quadros, 45×11 | T3 |
| `data/clearing.json` | Tiles sólidos, spawn, props | T3 |
| `scripts/pmd_hash.gd` | `G.U.hash` | T3 |
| `scripts/pmd_sprite.gd` | Animator da folha, pés na origem | T4 |
| `scripts/clearing_map.gd` | Colisão + sprites de prop no pai (Y-sort) | T5 |
| `scripts/charmander.gd` | Andar, mira, cast | T5 T6 |
| `scripts/camera_follow.gd` | Segue e trava na grade do zoom | T5 |
| `scripts/flame_cone.gd` | Cone do Lança-chamas | T6 |
| `scripts/fire_spin.gd` | Três arcos | T6 |
| `scripts/ember_shot.gd` + `scenes/ember_shot.tscn` | Brasa | T6 |
| `scripts/pixel_sparks.gd` | Faísca de 2 px | T6 |
| `scripts/slice_hud.gd` | Textos PT-BR | T7 |
| `scenes/slice_clearing.tscn` | Cena principal | T5 T7 |

Arquivos que **não** tocar:

- Qualquer coisa em `/home/gustavo/Work/personal/apokelypse` exceto, se o dono quiser a cópia do plano, `docs/plans/2026-11-28-godot-fatia-1.md`.
- `icon.svg` do Godot.
- `.godot/` (cache local; está no `.gitignore`).

Os `.import` ao lado dos PNG ficam no Git. `process/fix_alpha_border` tem que ser `false` (borda fantasma no pixel com alpha). `mipmaps/generate` fica `false`. `compress/mode` fica `0` (sem perda).

## 5. Tasks (ordem de implementação)

Já feitas em 2026-11-28. A tarefa do próximo modelo é **conferir**, não reescrever. Se um aceite falhar, corrigir só o arquivo citado.

### Task T1 — Projeto Godot 4.7

- **Dependências:** nenhuma
- **Arquivos:** `project.godot`
- **Contexto para o implementador:** o renderer continua `gl_compatibility` no desktop e no mobile. `config/features` contém `"4.7"`.
- **Fazer:**
  1. `run/main_scene="res://scenes/slice_clearing.tscn"`.
  2. Viewport 1280×720, `window/stretch/mode="canvas_items"`, `aspect="keep"`, `scale_mode="integer"`.
  3. `textures/canvas_textures/default_texture_filter=0` (nearest).
  4. `environment/defaults/default_clear_color=Color(0.12, 0.18, 0.1, 1)`.
  5. Snap 2D de transform e vértice ligados.
- **Não fazer:** não trocar o driver Windows `d3d12` nem o Jolt. Não criar autoload.
- **Textos (se houver):** nenhum.
- **Critérios de aceite:**
  - [x] Abrir o projeto não pede conversão de versão.
  - [x] A cena principal é `slice_clearing.tscn`.
- **Validação desta task:** inspeção de `project.godot`. Não abrir o jogo nesta entrega.

### Task T2 — Folhas do Charmander

- **Dependências:** T1
- **Arquivos:** `assets/pokemon/4/Idle.png`, `Walk.png`, `Shoot.png`, `Charge.png`, `assets/CREDITS.txt`
- **Contexto para o implementador:** copiar de `/home/gustavo/Work/personal/apokelypse/assets/pokemon/4/`. Dimensões obrigatórias: Idle 128×320, Walk 128×256, Shoot 320×320, Charge 320×320.
- **Fazer:**
  1. Copiar os quatro PNG sem redimensionar e sem recompressão.
  2. Deixar o crédito CC BY-NC 4.0 no `CREDITS.txt`, com a nota de que Charge e Shoot são o mesmo arquivo na origem.
- **Não fazer:** não copiar shiny, halloween, Attack, Hurt, Faint. Não editar pixel.
- **Textos (se houver):** só o crédito, que não aparece no jogo.
- **Critérios de aceite:**
  - [x] Idle 128×320, Walk 128×256, Shoot e Charge 320×320.
  - [x] Charge e Shoot continuam byte a byte iguais entre si, como na origem.
- **Validação desta task:** `python3 -c` lendo o IHDR, ou `md5sum` comparado ao web. Não abrir o Godot.

### Task T3 — Chão, props e sprites de golpe

- **Dependências:** T2
- **Arquivos:** `tools/gen_slice_assets.py` e os PNG/JSON que ele escreve; `scripts/pmd_hash.gd`
- **Contexto para o implementador:** o gerador é a fonte do mapa. Não pintar o chão à mão no editor. `PmdHash.unit` tem que bater com `G.U.hash` (os três vetores da seção 1). O gerador já confere isso e sai com erro se divergir.
- **Fazer:**
  1. Rodar `python3 tools/gen_slice_assets.py` na raiz do Godot **só** se for preciso regenerar a arte. Não é o play do jogo.
  2. Saída esperada: mapa `1088×704`, spawn `[560, 368]`, 8 props, 223 tiles bloqueados (muro + lago). `ember.png` e `firearc.png` em 45×11 (3×15 por 11).
  3. Props no JSON (pés / centro do tile): árvores (272, 496) r 18, (848, 464) r 18, (688, 176) r 16, (944, 304) r 18, (432, 560) r 16; pedras (368, 336) r 14, (752, 528) r 14, (528, 240) r 12. Nenhuma em cima do spawn (tile 17, 11) nem no lago.
- **Não fazer:** não gerar o sprite `flamejet`. Não colocar árvore dentro do PNG do chão (a árvore é sprite solto, para passar na frente e atrás do Charmander).
- **Textos (se houver):** nenhum.
- **Critérios de aceite:**
  - [x] `python3 tools/gen_slice_assets.py` termina com `mapa 1088x704 spawn (560, 368) props 8 blocked 223`.
  - [x] `PmdHash` documenta os três vetores. No primeiro Lança-chamas, `PmdHash.check()` emite erro no console do Godot se o hash divergir.
- **Validação desta task:** rodar o gerador de novo tem que ser estável (mesmo JSON). Não abrir o Godot.

### Task T4 — Animator da folha

- **Dependências:** T2
- **Arquivos:** `scripts/pmd_sprite.gd`
- **Contexto para o implementador:** copiar o contrato de `G.Sprites.Animator` em `js/core/sprites.js`: `loop` não reinicia se já é a animação de fundo; `play` é one-shot e volta ao `loop`; quadro avança com `delta * 60 * speed` contra o array `d`. Direção: `int(round((PI/2 - angle) / (PI/4)))` com `posmod(..., 8)`.
- **Fazer:**
  1. `class_name PmdSprite` em um `Sprite2D`.
  2. Região do quadro `(coluna * w, linha * h, w, h)`, `centered = false`, `scale = (2, 2)`, `position = (-ax, -ay) * 2` para o pixel da âncora cair na origem do pai (os pés).
  3. `texture_filter = NEAREST` (valor 1 no nó).
  4. Quem chama `advance(delta)` é o Charmander, no `_physics_process`. O sprite não tem `_process`.
- **Não fazer:** não usar `AnimatedSprite2D` nem `SpriteFrames` (a âncora muda por animação; o quadro não pode pular o pé).
- **Textos (se houver):** nenhum.
- **Critérios de aceite:**
  - [ ] No play, parado, olhando para baixo (mouse abaixo do corpo): linha 0 do Idle, pé no chão, sem flutuar nem afundar quando troca para Walk ou Shoot.
  - [ ] Mouse à direita → linha 2. Mouse acima → linha 4. Mouse à esquerda → linha 6.
- **Validação desta task:** só quando o dono pedir F5. Olhar os quatro lados e um cast de Shoot.

### Task T5 — Mapa jogável e câmera

- **Dependências:** T3 T4
- **Arquivos:** `scripts/clearing_map.gd`, `scripts/charmander.gd`, `scripts/camera_follow.gd`, `scenes/slice_clearing.tscn`
- **Contexto para o implementador:** o chão é um `Sprite2D` com `centered = false` e o PNG. O nó `ClearingMap` fica com `z_index = -1` para o desenho do chão não participar do Y-sort. Árvores e pedras são `Sprite2D` filhos da raiz (grupo `world`), nome `GenProp*`, base no `position` do JSON, `offset.y = -altura/2` com `centered = true`, filtro nearest. Colisão (retângulos do tile e círculos dos props) fica **dentro** de `ClearingMap`, nomes `GenWall*` e `GenPropBody*`. `solid(point)` lê o JSON, não a física. `ray_len` anda de 8 em 8 px e devolve o último ponto livre.
- **Fazer:**
  1. `CharacterBody2D` em `(560, 368)`, `motion_mode = 1` (flutuante), máscara 1, círculo raio 12.
  2. Velocidade 105. WASD e setas físicas (`is_physical_key_pressed`). Diagonal normalizada.
  3. Câmera irmã do Charmander, zoom `(2, 2)`, limites 0,0–1088,704, sem smoothing. Posição = `(pés * zoom).round() / zoom`.
  4. Raiz com `y_sort_enabled = true` e grupo `world`.
- **Não fazer:** não parentar a câmera no Charmander (o arredondamento briga com o pai). Não deixar o jogador sair da clareira. Não fazer o lago queimar nem molhar.
- **Textos (se houver):** nenhum nesta task.
- **Critérios de aceite:**
  - [ ] Andar encosta no muro e no lago e não atravessa.
  - [ ] Árvore e pedra bloqueiam o corpo e desenham na frente quando o pé do Charmander está abaixo da base, e atrás quando está acima.
  - [ ] A câmera não mostra o verde-escuro de fora do mapa no centro da clareira. Pode mostrar a borda do muro.
  - [ ] Pixel do chão e do sprite não fica borrado.
- **Validação desta task:** F5 só com pedido do dono. Caminhar o contorno interno e passar por cima e por baixo de uma árvore.

### Task T6 — Três ataques

- **Dependências:** T4 T5
- **Arquivos:** `scripts/flame_cone.gd`, `scripts/fire_spin.gd`, `scripts/ember_shot.gd`, `scripts/pixel_sparks.gd`, `scenes/ember_shot.tscn`, o cast em `scripts/charmander.gd`
- **Contexto para o implementador:** números da seção 2. Ascuas é filho da raiz (`world`), para o Y-sort usar o Y do chão; o sprite filho fica em `(0, -18)` e gira no próprio centro, em passos de π/8. O cone é filho do Charmander, `follow(aim)` põe a boca em `(cos*26, -18+sin*26)` e `rotation = aim`. O comprimento usado no `_draw` é `jet.max_len`, cortado por `ray_len` no ponto de boca do chão `(pés + (cos*26, sin*26*0.85))`. Giro de Fogo são 3 `Sprite2D` com `hframes = 3` em `firearc.png`.
- **Fazer:**
  1. Ascuas e Lança-chamas chamam `try_cast("Shoot", cd)`. Ligar o Giro chama `try_cast("Charge", 0.30)` uma vez.
  2. `try_cast` respeita a trava de 0,2 s e o `progress() < 0.65`.
  3. Os três começam ligados. `1` `2` `3` alternam. Giro desligado esconde os orbes (`set_spin_enabled`).
  4. Faísca da Ascuas pelo nó `Sparks` (`z_index` 5): no máximo 80, quadrado de 2 px na grade par.
  5. Cone: paleta fire, stride 2, halo laranja translúcido atrás, alpha em degraus 1 / 0,66 / 0,33 nos últimos 0,07 s.
- **Não fazer:** não aplicar dano. Não adicionar queimadura, nitro, calor azul. Não usar partícula de GPU nesta fatia (o pixel do web é o teste). Não deixar a brasa atravessar o muro.
- **Textos (se houver):** os nomes PT-BR ficam na T7. Aqui os ids internos continuam ember / flamethrower / fire-spin só nos comentários, se precisarem ser citados. O HUD não mostra o id inglês.
- **Critérios de aceite:**
  - [ ] Ascuas sai da frente do corpo, aponta para o mouse (16 direções), cresce ao longo do voo e some ao bater no muro ou em 1,6 s.
  - [ ] Lança-chamas é um cone pixelado, não uma bola esticada. Dura menos de um segundo e espera o cd antes de repetir. Encosta no muro e encurta.
  - [ ] Giro de Fogo são três arcos em elipse em volta do corpo, girando sem parar enquanto a tecla 3 está ligada. Desligar esconde os três.
  - [ ] Com os três ligados, o Shoot não recomeça a cada brasa (a trava segura). O anel não depende dessa animação para existir.
- **Validação desta task:** F5 com pedido do dono. Olhar cada golpe sozinho (desligar os outros com 1, 2, 3) e os três juntos. Mirar para um muro de perto no Lança-chamas.

### Task T7 — HUD

- **Dependências:** T6
- **Arquivos:** `scripts/slice_hud.gd`, rótulos em `scenes/slice_clearing.tscn`
- **Contexto para o implementador:** `CanvasLayer`. Os `Label` usam `mouse_filter = 2` (ignorar o mouse) para não roubar a mira. Sombra preta de 1 px. Título 20 px, ajuda 16 px, cor `Color(0.97, 0.95, 0.88)`.
- **Fazer:**
  1. Título fixo `Clareira — Bosque Umbrío`.
  2. A ajuda chama `hud_line()` no grupo `player` e troca o nome por `Nome (fora)` quando o golpe está desligado.
- **Não fazer:** não traduzir para espanhol. Não usar fonte pixel ainda (não há arquivo de fonte no projeto; a fonte padrão do Godot fica nesta fatia).
- **Textos (se houver):**
  - Chave ES: N/A (não é o i18n do web).
  - PT-BR: as duas frases da seção 2, mais o sufixo ` (fora)`.
  - EN (changelog): N/A.
- **Critérios de aceite:**
  - [ ] O jogador não vê “Ember”, “Flamethrower”, “Fire Spin”, “Lanzallamas” nem “Giro Fuego”.
  - [ ] A tecla 1 muda a linha da ajuda na hora.
- **Validação desta task:** F5 com pedido do dono. Ler o texto. Apertar 1, 2 e 3.

### Task T8 — Ver com o dono (não fazer sozinho)

- **Dependências:** T1–T7
- **Arquivos:** nenhum, a menos que o dono aponte um defeito da seção 6.
- **Contexto para o implementador:** esta entrega foi feita sem abrir o Godot, por pedido. O binário não estava no `PATH` quando a fatia foi escrita (`.import` pode ter sido gerado pelo editor se ele já estava aberto; isso não é play).
- **Fazer:**
  1. Esperar o dono pedir para ver.
  2. Aí sim abrir **Godot 4.7** neste projeto e apertar F5 (ou Play). Não usar a porta 5599. Não exportar.
- **Não fazer:** não “aproveitar” o F5 para já colocar um inimigo.
- **Textos (se houver):** nenhum novo.
- **Critérios de aceite:**
  - [ ] O dono viu a cena e disse o que ajustar, ou aceitou o visual como base.
- **Validação desta task:** o roteiro da seção 7.

## 6. Critérios de aceite globais

- [ ] Play abre direto na clareira, com o Charmander no centro, sem menu e sem erro no console (`PmdHash` incluso).
- [ ] Dá para andar a clareira inteira por dentro do muro. Lago, árvore e pedra seguram o corpo.
- [ ] Os três ataques são reconhecíveis como Ascuas (brasa que voa), Lança-chamas (cone) e Giro de Fogo (anel de três arcos), no pixel e na paleta do web.
- [ ] HUD em PT-BR. Desligar um golpe tira ele da tela e marca `(fora)`.
- [ ] Nada do jogo web foi editado para esta fatia.
- [ ] Changelog / Discord / `lang-pt.js`: N/A. Não é patch do jogo no ar.
- [ ] Sem inimigo, sem dano, sem export.

## 7. Validação final (o implementador executa)

Não executar enquanto o dono não pedir para ver. Quando pedir:

1. Confirmar que não há outro Godot aberto exportando. Não subir `tools/dev_server.sh`. Esta fatia não usa `http://127.0.0.1:5599`.
2. Abrir `/home/gustavo/godot-projects/apokelypse-2` no Godot 4.7 e dar Play na cena `scenes/slice_clearing.tscn`. Se o binário entrar no PATH: `godot --path /home/gustavo/godot-projects/apokelypse-2`. Isso **é** rodar o jogo; só com pedido.
3. Roteiro:
   - Caminho feliz: andar em volta do centro, mirar o mouse nos quatro lados, ver os três golpes. Passar acima e abaixo de uma árvore. Atirar Ascuas e Lança-chamas contra o muro e contra o lago.
   - Borda: encostar o corpo no muro, no lago e numa pedra. Desligar os três golpes (1, 2, 3) e religar. O Giro some e volta. A brasa não continua infinita com a tecla 1 desligada.
   - Idioma: ler o HUD. Tem que estar em português. Não há seletor ES/EN nesta cena.
4. Não rodar `node tools/discord_patch_notes.js`. Não há changelog.
5. Não rodar `tools/build.js` nem export do Godot.

O que já foi conferido sem abrir o Godot, em 2026-11-28: dimensões dos PNG do Charmander; hash do gerador contra o JS; mapa 1088×704; tira de fogo 45×11; scripts `.gd` só com indentação em tab.

## 8. Ordem e tamanho

- Ordem já seguida: T1 → T2 → T3 → T4 → T5 → T6 → T7. T8 espera o dono.
- O que pode ser paralelo: nada. T8 não começa sozinha.
- Estimativa: T1 S, T2 S, T3 M, T4 M, T5 M, T6 L, T7 S, T8 S (é olhar, não código).

## 9. Riscos e regressões

| Risco | Por que pode acontecer | Como o implementador evita / testa |
|-------|------------------------|-------------------------------------|
| Pé do Charmander flutua ao atacar | Shoot tem ax/ay diferentes do Idle. Se a origem do sprite não usar a âncora da animação atual, o corpo pula | `pmd_sprite.gd` recalcula `position` em todo quadro. No F5, alternar Idle e Shoot olhando para baixo |
| Pixel borrado | Filtro linear, mipmap, ou `fix_alpha_border=true` | Projeto em nearest; nós com `texture_filter = 1`; `.import` com mipmap off e `fix_alpha_border=false` |
| Lança-chamas “não parece o do site” | Alguém desenha o sprite `flamejet` esticado, ou o hash do cone não é o do web | Manter `flame_cone.gd`. Se o console gritar `PmdHash divergiu`, corrigir `pmd_hash.gd`, não o desenho |
| Brasa atravessa o muro | `solid()` leu o JSON vazio | `clearing_map.gd` chama `_load()` no `_ready`, antes do primeiro disparo (a primeira Ascuas espera 0,15 s) |
| Árvore não passa na frente do corpo | Sprite da árvore ficou filho do mapa, e o mapa inteiro ordena no Y 0 | Props `GenProp*` são filhos da raiz, que tem `y_sort_enabled` |
| Câmera treme o pixel | Zoom 2 com posição fracionária | `camera_follow.gd` arredonda `(posição * zoom)` |
| Cena suja no editor | Script `@tool` movendo `position` | Nenhum script desta fatia é `@tool`. Árvore e golpe nascem no play |
| Charge “errada” | O arquivo de origem é cópia do Shoot | Não substituir o PNG. O anel é que identifica o Giro de Fogo |
| Jogo web quebra | Edição acidental em `js/` ou `dev.html` | Esta fatia não tem tarefa nesse repositório, fora a cópia deste plano |

Pontos frágeis do jogo web (cooperativo, i18n, Novidades, cloud save, `updater.js`): não se aplicam. Não foram tocados.

## 10. Decisões já tomadas

- Personagem: Charmander (dex 4), porque é starter de fogo, a folha existe em `assets/pokemon/4/`, e os três golpes abaixo são do mesmo tipo. Não usar Bulbasaur nem Squirtle nesta fatia.
- Os três golpes são Ascuas (projétil), Lança-chamas (cone) e Giro de Fogo (órbita). São três silhuetas diferentes. Não é Puño Fuego / Eruption / Sofoco.
- Unidade de mundo = pixel do canvas web (escala 2). Zoom da câmera = 2, só para ler o pixel na janela 720p. Não é uma segunda escala de gameplay.
- Chão gerado por script a partir da paleta do Bosque Umbrío, não um tileset pintado no editor. Árvore e pedra são sprites à parte por causa do Y-sort.
- Lança-chamas copia `drawFlameCone` em `_draw`, não GPUParticles. O teste desta fatia é “parece o pixel do web?”, não “partícula nova”.
- Mira sempre manual (mouse). Não há inimigo para a mira automática do web.
- GL Compatibility permanece. É o renderer que a fatia multiplataforma vai usar.
- Texto do Godot em PT-BR direto, sem dicionário, até existir i18n no Godot. O jogo web não ganha chave nova.
- Lago não dá dano. É parede azul, para o teste de colisão e de cor.
- Próximo marco **não** entra nesta entrega: um alvo parado, depois a comparação lado a lado com o web, e só então a horda. Ver seção 8 e o prompt.

Nada ficou em aberto que mude o escopo. O ajuste fino do desenho (lago retangular, caminho em T no sul, flores pequenas) espera o olho do dono na T8. Não redesenhar antes disso.

## 11. Prompt curto para o modelo implementador

A fatia 1 já está implementada. Leia `docs/plans/2026-11-28-godot-fatia-1.md` no projeto `/home/gustavo/godot-projects/apokelypse-2`. Não recrie cenas nem PNG. Não saia da seção 3. Não edite o jogo web em `/home/gustavo/Work/personal/apokelypse` (js, dev.html, changelog, lang-pt). Não dê Play e não exporte enquanto o dono não pedir para ver. Quando ele pedir, siga a seção 7 e corrija só o critério que falhar. Não comece inimigo, dano nem horda. Idioma do que o jogador lê: português do Brasil, frases inteiras já listadas na seção 2.
