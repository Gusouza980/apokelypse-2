# Plano: Mew — O Jogo da Imitação (entrada e arena do Mew na fenda)

- Data: 2026-12-04
- Pedido original: criar a **cinemática de entrada** e a **arena** do chefe de fenda Mew (dex 151),
  com sons e música gerados por nós, "muito bonito e épico", aproveitando o Godot (shaders,
  partículas, luz, squash/stretch, easing) e sem copiar o desenho do web. O roteiro do dono (abaixo)
  é a fonte da verdade e prevalece sobre o web.
- Resultado visível ao jogador: quando a fenda sorteia o Mew, a viagem termina no **Jardim das
  Pegadas** (pedra violeta, musgo nas juntas, pólen, trilhas de pegadas de várias espécies, cristais
  rosados de pontas polidas, blocos enormes na borda, céu aberto com sombras de nuvem). Uma cópia
  exata do parceiro da partida brinca de imitar, o jardim inteiro salta com ela, a cópia vira Mew
  numa cambalhota, uma bolha o lança ao cristal, os blocos encaixam com um único som grave, o parceiro
  imita o Mew, a música entra com o nome MEW e a luta começa com a última folha ainda caindo.
- Fora de escopo: ataques novos do Mew (a luta usa o comportamento atual de lendário da fenda:
  `wild_enemy.gd` + `mewtwo_boss.gd` por ser psíquico); entradas dos outros lendários; sliders de
  volume (ver desvios); Firebase/ranking/i18n (CLAUDE.md 2.4).

Regras: `CLAUDE.md` 1 (massa em lote, medir), 2.1–2.3 (fatia, fidelidade, dados), 3 (determinismo,
verificar antes de dizer que terminou).

## 1. Roteiro do dono (resumo fiel)

**Mew — O Jogo da Imitação.** Ao entrar no Templo Mental, o jogador encontra um Pokémon idêntico ao
seu parceiro, escondido atrás de um cristal estreito demais. Ele copia cada movimento com um pequeno
atraso. A virada acontece quando o jogador para, a cópia dá mais um salto e o templo inteiro salta com
ela. (Inspiração: Lucario e o Mistério de Mew.)

**Arena — O Jardim das Pegadas.** Jardim circular a céu aberto; piso de pedra violeta, musgo entre as
lajes, pólen claro; cristais rosados em grupos na borda, alguns com pontas gastas e polidas; trilhas
no pólen: patas redondas da entrada até um cristal → do outro lado, três dedos → linha sinuosa que
termina sob uma folha larga; dezenas de espécies; nenhuma trilha leva à saída. Centro livre; um único
cristal alto e estreito na metade norte.

**Detalhe:** a cópia usa o sprite e a coloração exatos do parceiro (shiny inclusive); giros e saltos
são coreografados com direção e deslocamento vertical, para servir a quem voa ou não tem patas.

## 2. Contexto do jogo web (somente leitura)

| Item | Web | Arquivo |
| --- | --- | --- |
| Entrada do Mew | 31,6 s, outro roteiro (orbe, cópias, onda); **substituído** pelo roteiro do dono | `js/systems/rift-boss.js:22` (`MEW_T`), `updateMewIntro` (10404) |
| Arena | "Santuário Psíquico", raio 11 tiles (`arenaR = ts * 11`) | `rift-boss.js:8372`, `js/systems/mew-fx.js` |
| Cristais / pilares | `MEW_CRYSTALS` [[-8,-1],[8,-1],[-7,-6],[7,-6],[-7,6],[7,6]] tiles; `MEW_PILLARS` 4 pilares | `rift-boss.js:42–43` |
| Paletas | roxo `PU` (#0b0814…#8873b4), rosa `PK` (#1c0a2c…#fff0fa) | `mew-fx.js:61–63` |
| Ataques | abanico, astillas, fintas, anillos, ruptura (fora de escopo) | `js/data/rift-bosses.js:62` |
| Música da fenda | `G.MUSIC.rift`: 164 bpm, lá menor | `js/data/music.js:106` |
| Volume | `G.Audio.setVolume('music'|'sfx')` no localStorage | `js/core/audio.js:6,84` |

No Godot (antes desta fatia): `rift_system.gd` — arena em `ARENA_AT = (1280, 640)`, raio 11 tiles,
limite de movimento 9,6 tiles (`_keep`), 150 s de arena, lendário nasce em (0, −3,5 tiles), vida
`3200 + 18·t`. A arena genérica é `rift_arena.gd`.

Conversões: 1 px de arte = 2 px de mundo (`PmdSprite.ART`, `PX = 2` do web); quadros das folhas em
1/60 s (`d`). Tile = 32 px de mundo.

## 3. Tabela de tempos (fonte única: `scripts/mew_cue.gd`)

Segundos desde a chegada ao jardim (depois dos 1,15 s da viagem pela fenda).

| t (s) | Evento | Som |
| --- | --- | --- |
| 0,00–1,50 | o parceiro entra pelo sul (de y +330 a +100); véu roxo se abre em 0,7 s; faixas de cinema | vento nas folhas (loop), 5 passos no pólen |
| 1,05–1,55 | a cópia põe a cabeça para fora pela esquerda do cristal (inclina 0,7 rad) | `peek` |
| 1,55–1,70 | se recolhe e passa do ponto: metade do corpo do outro lado | `peek` grave |
| 2,00–2,25 | percebe (sobressalto), arrasta-se em dois passinhos para a esquerda | `scoot` |
| 2,25 | a cabeça fica de fora de novo (inclina para o outro lado) | |
| 2,45 | (a cauda escapa por trás do cristal: só o som; ver desvio 4) | `tail` |
| 3,05–3,75 | a cópia sai de trás do cristal e para no centro, ~2 corpos à frente | 3 passos leves |
| 3,90 / 4,40 | parceiro vira à esquerda / cópia 0,5 s depois | `turn` ×2 |
| 4,75 / 5,25 | parceiro vira à direita / cópia 0,5 s depois | `turn` ×2 |
| 5,35 / 5,45 → 5,75 | os dois saltam e pousam juntos; dois tufos de pólen por pouso | `hop` ×2, `land` |
| 6,00–6,45 | o parceiro fica parado; a cópia espera, inclina a cabeça, espera | |
| 6,70–6,85 | a vez dela: agacha e salta (mesmo saltinho) | `hop` |
| 6,90 | sobem as folhas | `rise_leaves` |
| 7,20 | sobem os seixos | `rise_pebbles` |
| 7,50–8,70 | sobem os blocos enormes (tremor de 0,18 s, depois sobem até 74–120 px); faixa de terra escura embaixo, sombras no chão, terra caindo, contorno psíquico rosa; vinheta rosa-violeta | `rise_blocks` |
| 7,30–9,75 | a cópia fica suspensa a 46 px; 8,35 olha à esquerda, 8,70 à direita, 9,05 de frente | |
| 8,45–8,85 | o vento cessa (e o ronco dos blocos some junto) | silêncio |
| 9,10 | o primeiro "Mew" | `mew_call` |
| 9,75–10,15 | cambalhota no ar; na metade (de cabeça para baixo) a silhueta encolhe e clareia | `somersault` |
| 10,15 | vira Mew: clarão, faíscas (a cauda é a do sprite) | `reveal` |
| 10,15–10,60 | Mew completa a volta e termina de rosto invertido, patas junto ao peito (quadro 2 de Charge) | |
| 10,60–11,10 | pose segurada (meio segundo) | |
| 11,10 | a bolha rosada se forma às costas | `bubble` |
| 11,35–11,70 | Mew senta na bolha, ela afunda com o peso | `bounce` (11,55) |
| 11,70–12,25 | a bolha devolve e lança o Mew em arco até a ponta polida do cristal; a bolha estoura em 11,86 | |
| 12,25 | pouso na ponta | `crystal_land` |
| 12,25–12,45 | os blocos descem aos encaixes (aceleram) e os seixos com eles | `blocks_land` (**um único som grave**) + poeira, tremor 0,5 |
| 12,25–15,40 | as folhas, mais leves, continuam caindo, balançando | |
| 12,70 | do alto do cristal, Mew inclina a cabeça à esquerda | |
| 13,20 | o parceiro imita, 0,5 s depois | |
| 13,45 | trinado curto | `trill` |
| 13,70–14,15 | Mew se joga de costas do cristal e dá uma volta inteira no ar | `fall` |
| 14,15–14,60 | sai da queda já flutuando sobre a metade norte (84, −150) | música entra (14,15) |
| 14,20 | nome MEW (com "Templo Mental · Jardim das Pegadas") | |
| 14,60 | controle devolvido, HUD e barra de chefe voltam, chefe nasce onde o Mew flutua | |
| 15,40 | a última folha pousa (luta já começada) | |
| 15,90 | o nome some | |

Câmera: fixa em (0, −80) em relação ao centro, zoom 0,82 × o da partida, a cena toda; nos últimos
0,5 s desliza suave até o parceiro e o zoom normal.

## 4. Como ficou

### Arquivos novos
- `scripts/mew_cue.gd` — tabela de tempos (uma constante por evento).
- `scripts/mew_garden.gd` — o Jardim das Pegadas (substitui `rift_arena.gd` só para o 151, com o
  mesmo nome de nó `RiftArena`, então a limpeza do `rift_system._finish` vale igual):
  - **Piso** assado uma vez numa `SubViewport` (`UPDATE_ONCE`, 1120² texels, 1 texel = 2 px) com
    `shaders/mew_garden_floor.gdshader`: lajes Voronoi de pedra violeta com chanfro e rachaduras,
    musgo nas juntas, pólen que engrossa perto da borda, meio-fio entalhado com sulco e a entrada sul
    com soleira, gramado com flores em manchas, moitas com volume. Sombras de nuvem andando ficam num
    quad à parte (`shaders/mew_garden_clouds.gdshader`).
  - **Pegadas**: carimbos de 6 espécies (patas redondas, três dedos, pássaro, cascos, patinhas,
    garras) num atlas gerado, desenhados num `MultiMeshInstance2D` (`shaders/mew_atlas.gdshader`); a
    trilha sinuosa é uma polilinha. Trilhas: patas redondas da entrada até o grupo de cristais oeste →
    três dedos do outro lado → linha sinuosa até a folha larga; cascos a leste, pássaro a nordeste,
    patinhas em volta do cristal alto, garras a noroeste, patinhas a sudeste. Nenhuma vai à saída.
  - **Soltos** (64 folhas, 64 seixos): struct-of-arrays (`Packed*Array`), seed 151, um
    `MultiMeshInstance2D` (1 chamada de desenho). No ar ficam acima de tudo e um pouco maiores; as
    sombras ficam no chão.
  - **Cristais**: 8 grupos na borda (3–5 cristais, ~45 % com ponta polida) e o cristal alto do norte
    (prisma de três faces, ponta lisa onde o Mew pousa, dois cristais pequenos na base). Cada grupo é
    uma `ArrayMesh` com cor por vértice (classe `Tris`), com brilho aditivo pulsando.
  - **Blocos** (revisão a pedido do dono: antes eram retângulos chapados): 10 blocos de templo da
    borda, cada um uma `ArrayMesh` com textura e cor por vértice (classe `Quads`, uma chamada de
    desenho por bloco; refeita só quando o bloco se mexe). Volume: face lateral em perspectiva (o
    topo desliza `PARALLAX` = 0,2 px por px de altura para longe do centro da arena, mostrando a face
    que olha para o centro), frente e topo; luz por vértice (topo aceso, frente escurecendo até o
    chão, lateral na sombra) e arestas acesas; lascas nas arestas da textura. Erguido: base irregular
    de pedra quebrada e terra (mais funda no meio), pedras presas, 5 raízes e 4 torrões pendurados
    balançando, terra caindo (forte ao soltar, um fio enquanto suspenso), leve giro de balanço. O
    encaixe: borda de grama arrancada, fundo de terra úmida, parede do fundo com estratos que
    escurecem para baixo, paredes laterais (a da esquerda na sombra), sombra interna e aresta clara
    na frente. Sombra retangular macia no chão que cresce, suaviza, enfraquece e se desloca para
    sudeste com a altura. Descida acelerada, afunda 3 px no encaixe por 0,16 s, poeira maior e lascas
    pulando no impacto. Na luta, assentados com oclusão no pé. O maior tem 224 × 224 px (topo 224 ×
    112 e face de 112 px), uns 5 corpos do Charmander, em (440, −24).
  - **Partículas GPU**: pólen no sol (sempre, 56), tufos de pouso (6 reaproveitados), terra caindo dos
    blocos (10), poeira do encaixe (10), faíscas da revelação, estouro da bolha, rastro do Mew.
  - **Música** (bus Music): entra no roteiro, abaixa no menu de pausa, some na vitória/derrota/fim
    de run e para quando o jardim sai.
- `scripts/mew_actor.gd` — a cópia/Mew: desenha o quadro da folha do parceiro com o **material, a cor
  e o filtro do sprite dele** (shiny sai igual quando o sprite do parceiro tiver), o Mew
  (`assets/pokemon/151`), a silhueta clara da transformação (`shaders/mew_flash.gdshader`), a bolha (corpo, aro iridescente, reflexo) e a
  aura aditiva. Giro em volta do centro do corpo, inclinação em volta dos pés, squash/stretch.
- Folhas (revisão): 4 silhuetas em pixel art (lança, oval pontuda, coração com entalhe, três lobos)
  com cabinho, nervura central e laterais; cor por instância (variação de brilho, ~8 % rosadas) e, no
  ar, a folha gira no próprio eixo (achatamento, o verso aparece mais claro). Continua num MultiMesh.
- `scripts/mew_intro.gd` — diretor (CanvasLayer 40): relógio, parceiro, ator, câmera, sons, vinheta
  (`shaders/mew_vignette.gdshader`), véu, faixas de cinema, clarão e nome MEW. O nome é desenhado com
  letras vetoriais (a Silkscreen faz o M parecer H): traços com brilho, sombra e reflexo, cada letra
  cai com quique, um brilho corre pelas letras, estrelinhas piscam; tudo num `CanvasGroup` para
  esmaecer sem o alfa dobrar nas juntas. O subtítulo usa a fonte padrão. Espaço/Esc/Enter pula
  (só debug, como no Mewtwo).
- `tools/gen_mew_audio.py` + `assets/audio/mew/*.wav` + `mew_theme.json` — ver seção 5.
- `default_bus_layout.tres` — buses `Music` e `Sfx` (antes só havia o Master).
- `tools/check_mew_intro.gd`, `tools/capture_mew_intro.gd` — verificação e capturas/medição.

### Arquivos alterados (cirurgicamente)
- `scripts/rift_system.gd`: `MEW_DEX`; fase nova `"intro"` (árvore pausada, sem chefe, `arena_left()`
  = −1, `_process` não conta tempo); o Mew monta o jardim (`mount`) e o diretor; no fim
  (`_on_mew_intro`) o lendário nasce onde o Mew flutua e a luta começa; `phase()`, `intro()`,
  `debug_force(dex)`; `_spawn_legend(..., at)` opcional; `_pick_legend` respeita o forçado.
- `scripts/run_director.gd`: `debug_mew_rift()`.
- `scripts/dev_panel.gd`: botão **"Fenda do Mew (entrar já)"** (painel 38 px mais alto).
- `scripts/pmd_sprite.gd`: `sheet_book()` e `set_tilt(angle, pivot)` (inclinação da cabeça do
  parceiro na cena; `_place` aplica o pivô).
- `scripts/stress_horde.gd`: `--garden=1` (jardim do Mew) e `--garden=2` (arena genérica); a linha
  STRESS ganhou `garden=N` no fim.

### Parceiro
O parceiro é posto e animado pelo diretor (a árvore está pausada): anda (Walk) do sul, vira (direção
6/2), salta com `set_pose` (antecipação, esticada, achatada), inclina a cabeça com `set_tilt`. No
fim tudo volta (`set_tilt(0)`, `set_pose(0, 1)`, Idle, olhando para o norte). Funciona igual para
quem voa ou não tem patas: os saltos e giros são deslocamento vertical e troca de direção.

## 5. Áudio

Tudo gerado por `tools/gen_mew_audio.py` (Python só com a biblioteca padrão, seed 151; rodar de novo
dá os mesmos bytes; ~25 s). Nada amostrado; a melodia é composição própria (ré dórico com toques
lídios), sem material de Pokémon.

- Efeitos (mono, 44,1 kHz): `wind_leaves` (loop de 7,75 s com emenda cruzada), `step_1..3`, `peek`,
  `scoot`, `tail`, `turn`, `hop`, `land`, `rise_leaves`, `rise_pebbles`, `rise_blocks`, `mew_call`
  (voz por formantes), `somersault`, `reveal` (sinos em tons inteiros), `bubble`, `bounce`,
  `crystal_land`, `blocks_land` (um baque grave, 34–84 Hz), `trill`, `fall`.
- Música `mew_theme.wav` (estéreo, 32 kHz, 126 bpm): introdução de 2 compassos (caixinha de música
  em tons inteiros, 3,81 s) e um loop de 16 compassos (30,48 s): parte A misteriosa e lúdica (celesta,
  pizzicato, estalos de dedo, chocalho), parte B que cresce para a batalha (flauta + caixinha, bumbo,
  caixa, tambores, cordas em staccato). Loop sem emenda: o trecho é a **segunda volta** de uma
  renderização dupla com a mesma sequência aleatória (as caudas da volta anterior já estão no começo);
  `AudioStreamWAV.loop_begin/loop_end` em quadros vêm de `mew_theme.json`. Conferido nos dados: os
  últimos quadros do loop (−2687, −2983, −3199) seguem para o primeiro (−3275).
- Buses: efeitos e vento no `Sfx`, música no `Music`.

## 6. Critérios de aceite

- [x] A cena roda quando a fenda sorteia o Mew; os outros lendários continuam com a arena genérica
  (`check_rift.gd` passa; `--legend=145/144` no capture mostra a arena antiga).
- [x] Durante a cena: árvore pausada, sem chefe (grupo `legend` vazio), HUD escondida, tempo da arena
  parado (`arena_left() == −1`), câmera fixa. Conferido em todo quadro pelo `check_mew_intro.gd`.
- [x] Fim: música, nome MEW, controle devolvido, HUD visível, câmera de volta (`top_level` falso,
  posição zero), parceiro sem inclinação, um lendário dex 151 na metade norte, tempo da arena entre
  140 e 150 s.
- [x] Limpeza na vitória e na derrota (tempo esgotado): jardim, `MewProps`, diretor, lendário e sons
  somem; jogador volta ao ponto da fenda; estado "playing" e árvore solta. Sem vazamento de objetos
  (o check espera meio segundo de relógio para o servidor de áudio soltar a música parada).
- [x] Cópia com a folha e o material exatos do parceiro: conferida com Charmander (4), Pikachu (25),
  Gastly (92, flutua, sem patas) e Onix (95, grande); capturas olhadas.
- [x] Marcos do roteiro conferidos na cena inteira (dex 4): cópia atrás do cristal em 2,0 s, parceiro
  no lugar em 5,0 s, maior bloco acima de 100 px em 8,8 s, Mew em 10,8 s, blocos encaixados em 12,6 s.
- [x] Pular (Espaço/Esc/Enter, só debug) cai no estado final e ainda inicia a música.
- [x] Shaders `canvas_item` sem recursos fora do GL Compatibility; execuções com janela sem `ERROR`.
- [x] `check_mew_intro.gd`, `check_rift.gd` e `check_mewtwo_intro.gd` passam. O save real não foi
  alterado (md5 de `save.json`, `save.bak.json` e `settings.cfg` iguais antes e depois).
- [ ] F5 pelo dono, **com som** (não pude ouvir nada; só conferi os dados dos arquivos).

## 7. Medições (seção 1.6)

Máquina: i7-13620H + RTX 3050 Laptop, NVIDIA/Linux. Sempre `__GL_SYNC_TO_VBLANK=0 --disable-vsync
--fixed-fps 60`.

### Horda de 1000 na arena (`stress_horde.tscn -- --count=1000 --fire=1 --horde=1 --garden=N`, 1280×720)
Mortes (8245), nível (29) e nós iguais entre execuções do mesmo caso: determinístico.

| Caso | avg (ms) | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| sem arena (`garden=0`) r1 | 10,76 | 16,86 | 19,92 | 29,81 | 189 | 1322 |
| sem arena r2 | 10,04 | 15,72 | 18,33 | 26,72 | 189 | 1322 |
| arena genérica (`garden=2`) r1 | 10,66 | 16,47 | 19,98 | 31,45 | 218 | 1323 |
| arena genérica r2 | 10,08 | 15,70 | 18,42 | 26,64 | 218 | 1323 |
| jardim, 1ª versão (um `_draw` por folha/pegada) r1 | 11,36 | 17,55 | 20,56 | 29,81 | 387 | 1395 |
| jardim, 1ª versão r2 | 10,60 | 16,50 | 19,12 | 26,91 | 387 | 1395 |
| jardim + MultiMesh e malhas dos cristais r1 | 10,48 | 16,49 | 19,60 | 26,29 | 227 | 1396 |
| jardim + MultiMesh e malhas dos cristais r2 | 10,95 | 17,04 | 20,38 | 29,61 | 227 | 1396 |
| jardim final (piso assado, brilho por shader) r1 | 10,23 | 15,90 | 18,66 | 26,24 | 229 | 1399 |
| arena genérica, mesma rodada r1 | 10,42 | 15,98 | 19,27 | 28,77 | 218 | 1323 |
| jardim final r2 | 10,33 | 16,03 | 18,21 | 26,39 | 229 | 1399 |
| arena genérica, mesma rodada r2 | 10,56 | 16,54 | 19,55 | 26,32 | 218 | 1323 |

A primeira versão ainda mudava `modulate` dos 8 brilhos de cristal a cada quadro em `_process`; isso
pesava no passo de processo (experimento com `set_process(false)` e sem as peças altas). O pulso foi
para o shader `mew_glow_pulse.gdshader` e o `_process` do jardim na luta só olha a música.

### Cena e luta (`capture_mew_intro.gd --bench=1 --fight=10`, janela 1920×1080, sem horda)

| Caso | avg (ms) | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| cena, piso por pixel r1 | 3,56 | 4,24 | 4,42 | 4,95 | 71 | 613 |
| cena, piso por pixel r2 | 3,58 | 4,24 | 4,47 | 4,88 | 71 | 613 |
| cena, piso assado r1 | 2,38 | 3,07 | 3,37 | 5,19 | 73 | 616 |
| cena, piso assado r2 | 2,39 | 3,08 | 3,44 | 8,80 | 73 | 616 |
| luta no jardim, piso por pixel | 4,20 / 4,22 | 4,98 / 5,03 | 5,23 / 5,35 | 103 / 106 | 80 | 667 |
| luta no jardim, piso assado | 3,10 / 3,18 | 4,96 / 5,04 | 5,37 / 7,15 | 107 / 113 | 82 | 670 |
| luta na arena genérica (Zapdos / Articuno) | 2,83 / 2,83 | 5,01 / 4,96 | 6,17 / 5,53 | 109 / 109 | 90 | 593 |

Leitura:
- A primeira versão custava +169 chamadas de desenho (uma por folha, seixo e pegada com
  `draw_set_transform`, e polígonos dos cristais). Com MultiMesh (folhas/seixos, pegadas) e uma malha
  por grupo de cristais, ficou em 227 (+9 sobre a arena genérica).
- O piso por pixel (Voronoi com 34 vizinhos) custava ~1,4 ms a 1080p; assado, o jardim custa
  +0,3 ms na luta sobre a arena genérica e a cena inteira roda a ~2,4 ms.
- Com 1000 inimigos o jardim final fica igual à arena genérica (10,23/10,33 contra 10,42/10,56 ms;
  a diferença entre execuções do mesmo caso chega a 0,7 ms). Meta (média ≤ 16,6 ms) folgada.
- A coluna `proc` da linha STRESS (Performance.TIME_PROCESS) passa da média do quadro e não serviu
  para comparar; uso avg/p95/p99.
- O pico de ~105 ms no quadro 69 da luta (≈1,15 s) aparece igual na arena genérica (Zapdos,
  Articuno): é anterior a esta fatia (primeiro tiro/efeito do lendário), não do jardim. Não investigado.

### Blocos com volume (revisão): antes × depois (mesmas condições)

| Caso | antes avg | antes p99 | antes draws | depois avg | depois p99 | depois draws |
| --- | --- | --- | --- | --- | --- | --- |
| horda 1000, 1280×720, r1 | 11,09 | 21,38 | 229 | 10,81 | 20,43 | 249 |
| horda 1000, r2 | 12,20 | 21,94 | 229 | 11,23 | 20,63 | 249 |
| arena genérica na mesma rodada | — | — | — | 11,50 | 21,25 | 218 |
| cena, 1080p, r1 | 2,40 | 3,29 | 77 | 2,62 | 6,05 | 106 |
| cena, r2 | 2,79 | 4,75 | 77 | 2,60 | 4,99 | 106 |
| luta, 1080p, r1 | 3,13 | 6,51 | 103 | 3,25 | 6,90 | 124 |
| luta, r2 | 3,29 | 8,17 | 103 | 3,22 | 6,86 | 124 |

Mortes 8245 e nível 29 iguais em todas. A máquina estava mais ruidosa nesta rodada (a arena genérica
deu 11,50). Leitura: +20 chamadas de desenho (encaixes, sombras e malhas), +0,1–0,2 ms na cena e na
luta, dentro do ruído com a horda. Na cena há picos isolados de 12–15 ms (quadros ~709 e ~845, quando
as malhas dos blocos são refeitas); ainda abaixo de 16,6 ms.

## 8. Desvios intencionais

1. **Roteiro do dono no lugar do web**: tempos, eventos e arena novos (o web tem 31,6 s e outro
   santuário). Os números do web ficam só como contexto (seção 2).
2. **Tempos**: o roteiro diz ~14 s; a cena tem 14,6 s (a brincadeira vai até 6,7 s em vez de 6 s para
   caber "espera, inclina a cabeça, espera mais um instante"; a revelação até 12,45 s).
3. **Música entra em 14,15 s**, no fim da queda, junto com o nome (o roteiro: "Ele sai da queda já
   flutuando… A música entra, aparece o nome MEW e o jogador recupera o controle").
4. **Sem cauda desenhada** (pedido do dono: a cauda procedural era feia e, depois da revelação,
   somava com a do sprite e ficavam duas). Toda cauda desenhada saiu (código, constantes e
   campos do ator). Ficam só o sprite real: a espiada atrás do cristal (2,45 s) não mostra cauda e a
   pista vira **só o som** `tail` (um chicote fino que vem de trás do cristal); na revelação a cauda é a
   do sprite do Mew; na queda de costas, a volta é do corpo inteiro. Tempos e ritmo iguais.
   Alternativa possível com o sprite real (não feita, depende do dono): em 2,45 s mostrar por um
   instante o próprio Mew (folha 151, virado para a esquerda) atrás do cristal, recortado pelo
   cristal, como um "erro" de disfarce.
5. **Cambalhota**: o giro é do sprite inteiro (π na cópia, depois mais 2π no Mew) para terminar de
   rosto invertido; o Mew "senta" na bolha voltando a ficar de pé.
6. **Pequeno tremor (0,5) no encaixe dos blocos**: a câmera fica fixa no salto do templo, como pedido;
   o tremor só acompanha o som grave.
7. **Vinheta rosa-violeta e contorno psíquico** enquanto tudo está no ar: não estão no roteiro; dão
   leitura de que o Mew segura o jardim.
8. **Nome MEW no terço inferior** e só até 1,3 s depois de o controle voltar, para não cobrir a barra
   de chefe nem o Mew.
9. **Sem banner "esperava você na fenda"** para o Mew: o nome já aparece na cena.
10. **Volume**: o `game_settings.gd` ainda não tem volume (o web tem `setVolume('music'|'sfx')`). Criei
    os buses `Music` e `Sfx` e todo som do Mew passa por eles; o slider fica para uma fatia de ajustes.
11. **Shiny**: o sprite do parceiro na partida ainda não tem variação shiny no port; a cópia copia o
   material, a cor e o filtro do sprite dele, então acompanha quando houver.
12. **Pular a cena** só em build de debug, como a do Mewtwo.

## 9. Não verificado

- O som: não posso ouvir. Conferi só durações, picos, a emenda do loop nos dados e que cada efeito
  toca no instante do roteiro (código). Volume relativo entre efeitos e a música, timbre do "Mew" e
  do trinado precisam do ouvido do dono.
- F5 com a janela pelo dono; outras GPUs; Windows; primeiro uso sem cache de shader.
- O pico pré-existente de ~105 ms no começo das lutas de fenda.
