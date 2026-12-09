# Plano: surgimento épico do Mewtwo (visual da cinemática e da arena final)

- Data: 2026-11-29
- Pedido original: refazer o visual da cinemática de surgimento do Mewtwo e da arena do chefe
  final, "mais bonito, realista e com cara de momento épico", para testar o que o Godot oferece.
  O roteiro continua **exatamente igual**: mesma sequência de eventos, mesmos tempos, textos e
  gatilhos. Só mudam os elementos visuais (desenho da arena, luz, partículas, shaders, tremor,
  brilho).
- Resultado visível ao jogador: título com raios psíquicos girando, halo e brilho no texto; um
  laboratório de verdade (placas de aço com rebites, grelhas, escotilhas, faixas de perigo, sulcos
  que acendem em roxo, plataforma elevada, parede norte com painéis); telas que desligam como CRT;
  cápsulas de vidro com líquido, bolhas e reflexo; a porta abre e joga um feixe de luz no piso,
  com o Mewtwo em contraluz (silhueta escura com contorno roxo) que ganha cor ao entrar; energia
  das cápsulas voando até ele; aura com faíscas; mãos acesas; fragmentos presos pela psicocinese
  com sombra no chão; compressão do ar com linhas convergindo; onda de choque que entorta a tela
  com aberração cromática; poeira subindo e caindo; breu com buracos de luz em vez de faixas
  escuras nas bordas.
- Fora de escopo: roteiro (tempos, textos, gatilhos), câmera (alvo e zoom), comportamento e
  números do chefe, o `horde_system.gd`, `combat.gd`, `flow_field.gd`, áudio (o Godot ainda não
  toca os sons do lab-fx.js).

Regras: `CLAUDE.md`, seções 1.5 (efeitos visuais), 1.6 (medir) e 2.2 (fidelidade).

## 1. Roteiro (fonte: web `js/systems/lab-fx.js`, Godot `scripts/mewtwo_intro.gd` + `scripts/lab_arena.gd`)

O port já seguia o `M` do web (`lab-fx.js:634`). Relógio global `t` da cinemática; depois do
teleporte, tempo local `L = t − 3,5`.

| t (s) | L (s) | Evento | Onde |
| --- | --- | --- | --- |
| 0,00 | — | árvore pausada, HUD some, véu `SHADOW` sobe até 0,86 em 1 s, tremor 0,9 | `mewtwo_intro.play/_cross` |
| 0,55–1,00 | — | título "MEWTWO" e "Laboratório da Ilha Nova" aparecem; somem em 3,00–3,35 | `_title_alpha` |
| 3,20 | — | clarão `#f2e6ff` 0,9 | `_cross` |
| 3,50 | 0 | teleporte: limpa horda e tiros, cria `LabArena` em (0,0), jogador em (0,210) virado para o norte, `open_disc` 24 tiles | `_arrive` |
| 3,75–5,65 | 0,25–2,15 | luz corre pelas 16 cápsulas (CHASE) | `_lit` |
| 5,95 | 2,45 | OFF: telas desligam em 0,22 s, tremor 0,35 | `_cross`, `_draw_screens` |
| 6,55 | 3,05 | EMERG: lâmpada de emergência pulsa, cápsulas em espera | `_lamp`, `_lit` |
| 7,05–8,55 | 3,55–5,05 | porta abre; barras de cinema entram em 4,05–4,85; tremor 0,4 em 5,05 | `_door_open`, `bars` |
| 8,60 | 5,10 | SIL: Mewtwo aparece na porta | `_pose` |
| 9,20–12,20 | 5,70–8,70 | caminhada até o centro; cabos sobem (5,75 + 0,3·n), fragmentos soltam (5,85 + …), drenagem das cápsulas (6,05 + 0,22·i) | `_path`, `_cable_points`, `_frag_at` |
| 12,60 | 9,10 | HAND: pose de carga, tremor 0,4 | `_cross` |
| 13,50 | 10,00 | PUSH: tremor 0,8, clarão `#d8c0ff` 0,28; fragmentos empurrados até a borda (até 11,0) | `_cross`, `_frag_at` |
| 15,30 | 11,80 | EYES: clarão `#f2e6ff` 0,18; olhos acendem em 0,25 s | `_cross`, `eyes` |
| 15,80 | 12,30 | SURGE: animação de carga, sobe 12 px, sulcos acendem, zoom 1,32 | `_pose`, `_ring_alpha`, `camera_at` |
| 17,30 | 13,80 | WAVE: tremor 1,1, clarão `#e6d4ff` 0,3, onda no piso (520 px/s, 2 s) | `_cross` |
| 18,50 | 15,00 | LOWER | `_pose` |
| 19,10 | 15,60 | FALL: tremor 1,15, clarão 0,22, fragmentos e cabos caem | `_cross`, `_frag_at` |
| 19,50 | 16,00 | TILT (inclina −0,09 rad) | `_pose` |
| 20,20 | 16,70 | BACK: barras saem em 0,8 s, câmera volta, desce ao chão | `bars`, `camera_at` |
| 21,20 | 17,70 | fim: `settle`, câmera e HUD voltam, `finished` → `_on_mewtwo_cine` → Mewtwo nasce no centro, faixa "Mewtwo despertou" por 3 s | `_finish`, `run_director` |

Breu (`darkness`): 0,55 antes de OFF; 0,72 → 0,62 até SURGE; 0,62 → 0,4 até BACK; 0,4 → 0,12 no fim.
Espaço/Esc/Enter (só debug) pula para `END − 0,05`.

**Depois da fatia: a mesma tabela.** As funções de roteiro de `lab_arena.gd` (`camera_at`, `bars`,
`darkness`, `eyes`, `_ring_alpha`, `_lit`, `_pose`, `_path`, `_hover`, `_frag_at`, `_orbit`,
`_cable_points`, `_build`) e as constantes de tempo foram comparadas texto a texto com a versão
anterior: idênticas. Em `mewtwo_intro.gd`, `_process`, `_cross`, `_arrive`, `_finish`, `skip`,
`seek` e `run_director.gd` não mudaram; o diff só tira linhas de desenho e o tremor aleatório.
Os eventos visuais novos (anéis de energia do web, faíscas, poeira) nascem nesses mesmos marcos.

## 2. Como ficou

Arquivos novos:
- `shaders/lab_floor.gdshader`: piso, borda da parede e parede norte num único quad (3600² px de
  mundo, só os pixels da tela custam). Placas de 64 px (`PLN = 32` células × `PX = 2`) com
  juntas, chanfro, rebites, aço escovado, sujeira, grelha, escotilha, faixa de perigo, riscos e
  queimado, como em `lab-fx.js:makeFloor`; sulcos em `GRV = 5 / 8,4 / 12,6 / 17,4 / 21,4` tiles; 12
  raios até 8,4; plataforma `RP = 3,7` com medalhão; parede norte com `FACE_H = 5,4`. Luz por pixel:
  ambiente, teto (laboratório ligado até OFF), 16 poças das cápsulas, poça e reflexo do Mewtwo,
  mãos, feixe da porta, lâmpada de emergência, onda. Na luta, os sulcos pulsam com `TIME`
  (antes eram estáticos porque a arena não redesenhava).
- `shaders/lab_shade.gdshader`: um quad de tela na camada da cinemática, mistura pré-multiplicada:
  véu e raios do título (14 raios + 28 finos ao contrário, halo, brilho no centro), breu com
  vinheta e até 24 buracos de luz (Mewtwo, mãos, porta, lâmpada, telas, cápsulas, onda),
  compressão do ar entre SURGE e WAVE (vinheta que fecha e 28 linhas que convergem, como em
  `lab-fx.js:drawLight`).
- `shaders/psy_shock.gdshader`: onda de choque que entorta a cópia da tela com aberração cromática;
  visível só no PUSH (1,05 s, até 1100 px) e na WAVE (1,6 s, até 1500 px).
- `tools/bench_mewtwo.gd`: roda a partida real até o chefe (`debug_to_boss`), mede a cinemática e
  10 s de luta e, com `--out`, salva quadros.

`scripts/lab_arena.gd` (desenho refeito, roteiro igual):
- Filhos: `Floor` (shader, atrás do pai), `Glow` (mistura aditiva: cápsulas, porta, feixe, lâmpada,
  telas, pontas dos cabos, fragmentos presos, energia das cápsulas, aura, mãos, anéis), `Shock`
  (z 40 absoluto) e `CineFx` (partículas).
- Partículas GPU (`GPUParticles2D`, só na cinemática, apagadas no `settle`): aura (14/s → 40/s
  depois do SURGE, como no web), poeira subindo (SURGE → WAVE + 0,3), poeira da queda (FALL),
  drenagem ciano (4 emissores reaproveitados), faíscas nas pontas dos 9 cabos.
- Durante a cinemática o nó processa com a árvore pausada (`PROCESS_MODE_ALWAYS`) para as
  partículas andarem; volta a `INHERIT` no `settle`.
- Peças desenhadas com retângulos e texturas (degradês e sombras são `draw_texture_rect`), para o
  Godot juntar em poucos lotes. A primeira versão, com polígonos e círculos, subia a luta de 135
  para 742 chamadas de desenho; agora 193.
- `lights()` e `surge()` são novos e só leem o roteiro.

`scripts/mewtwo_intro.gd`: véu, raios, breu e compressão passam ao shader (`Shade`, atrás do
`_draw`); título com brilho, sombra, leve zoom de entrada e traço; barras com fio roxo; olhos
com halo e reflexo horizontal (web). Mesmos textos, tamanhos e curvas de alfa; clarões iguais.

`scripts/stress_horde.gd`: `--lab=1` monta a arena já assentada em volta do jogador.

### Desvios intencionais
1. Arte procedural suave em vez de pixel art em células de `PX` (pedido: "realista"). Formas,
   medidas e paleta (`ST`, `CY`, `PU`, `AMB`) seguem o web.
2. Tremor de câmera: mesma amplitude (10 px × `_shake`) e mesmos gatilhos e decaimento, mas com
   soma de senos em vez de `randf` por quadro (sem serrilhado). Efeito colateral: a cinemática não
   consome mais o `randf()` global, então o que ainda usa o RNG global depois dela recebe outros
   números (a jogabilidade usa os fluxos com seed do `Rng`).
3. Anéis de energia do PUSH, WAVE e FALL, faíscas, poeira e energia das cápsulas existem no web
   (`lab-fx.js:tick`, `drawLight`) e faltavam no Godot; entram nos mesmos marcos.
4. Onda de choque com distorção, contraluz na porta, reflexo no piso e luz por pixel não existem no
   web.
5. O breu agora cobre a tela inteira (com vinheta e buracos de luz), como `MewFX.drawLighting` no
   web; antes eram só faixas nas bordas.

## 3. Desempenho (seção 1.6)

Máquina: i7-13620H + RTX 3050 Laptop, NVIDIA/Linux, na tomada. Todas as medições com
`__GL_SYNC_TO_VBLANK=0 --disable-vsync --fixed-fps 60`. "Antes" = scripts antigos guardados em
`side-session-notes/…/mewtwo-antes/`, trocados só durante a medição.

### Cinemática + 10 s de luta (`tools/bench_mewtwo.gd`, sem `--out`)

| Caso | Versão | avg (ms) | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- | --- |
| cinemática (1269 quadros) | antes r1 | 0,76 | 0,93 | 1,18 | 4,44 | 89 | 170 |
| | antes r2 | 0,74 | 0,90 | 0,98 | 4,18 | 89 | 170 |
| | depois r1 | 0,93 | 1,47 | 1,71 | 10,45 | 145 | 188 |
| | depois r2 | 0,93 | 1,36 | 2,06 | 10,58 | 145 | 188 |
| | depois r3 | 0,94 | 1,50 | 1,74 | 11,17 | 145 | 188 |
| luta (600 quadros) | antes r1 | 1,27 | 4,78 | 5,91 | 9,25 | 135 | 185 |
| | antes r2 | 1,26 | 4,68 | 6,03 | 9,56 | 135 | 185 |
| | depois r1 | 1,38 | 4,97 | 6,12 | 9,66 | 193 | 189 |
| | depois r2 | 1,33 | 4,94 | 6,28 | 10,08 | 193 | 189 |
| | depois r3 | 1,37 | 4,84 | 6,31 | 9,46 | 193 | 189 |

### Horda de 1000 na arena (`stress_horde.tscn -- --count=1000 --fire=1 --horde=1 --lab=1`)

Mortes (8143), nível (28) e nós iguais entre execuções do mesmo caso: simulação determinística.

| Caso | avg (ms) | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| sem arena (`--lab=0`) r1 | 9,90 | 17,06 | 22,71 | 29,31 | 162 | 957 |
| sem arena r2 | 9,47 | 16,07 | 21,16 | 28,50 | 162 | 957 |
| arena antiga r1 | 9,64 | 16,33 | 21,13 | 28,13 | 241 | 957 |
| arena antiga r2 | 10,07 | 17,11 | 22,79 | 30,23 | 241 | 957 |
| arena nova r1 | 10,26 | 17,38 | 23,15 | 30,80 | 299 | 961 |
| arena nova r2 | 10,29 | 17,73 | 22,94 | 30,73 | 299 | 961 |

Leitura:
- Cinemática: +0,18 ms na média (0,75 → 0,93), máximo ~11 ms. Não há horda nela; sobra folga.
- Luta com 1000 inimigos: +0,4 ms na média (9,86 → 10,28) e +0,6 ms no p99 (22,0 → 23,0). A
  diferença entre as duas execuções "antes" já é de 0,43 ms, então o custo real é dessa ordem.
  Dentro da meta (média ≤ 16,6, p99 ≤ 25). Aceito como preço do visual.
- Custo vem de: shader do piso em cada pixel de tela (16 poças de cápsula por pixel) e +58
  chamadas de desenho (fragmentos e cápsulas). Primeiro corte se faltar folga: na luta, assar o
  desenho estático da arena numa textura ou limitar as poças de cápsula às mais próximas.
- Primeira execução numa máquina sem cache de shader: houve picos de 75–175 ms (compilação dos
  shaders e partículas no teleporte e no primeiro uso). Com o cache do driver aquecido, o máximo é
  ~11 ms. Não foi feito pré-aquecimento de shader.

## 4. Critérios de aceite

- [x] Roteiro igual: funções e constantes de tempo idênticas à versão anterior (comparação texto a
  texto); `check_mewtwo_intro.gd` passa (teleporte, chefe só depois, HP 23625, posição, estado).
- [x] Roda no GL Compatibility: shaders `canvas_item` sem compute; o projeto já usa
  `gl_compatibility`; execuções com janela sem `ERROR` nem aviso.
- [x] `tools/check_*.gd`: 29 de 29 passam. Observação: `check_t4.gd` (cartas de nível) falha às vezes
  sem relação com esta fatia; com os scripts antigos falhou 4 de 30 vezes ("nao voltou a jogar").
- [x] Custo medido (seção 3), 2–3 execuções por caso.
- [ ] F5 visual pelo dono (quadros de conferência em `side-session-notes/…/cap-depois/` e grades
  `antes-grade.png` / `depois-grade.png`).

Não verificado: o jogo aberto com F5 (só quadros capturados), o pulo da cinemática com Espaço na
janela (coberto só pelo `check_mewtwo_intro.gd` sem janela), outras GPUs e o Windows (driver
`d3d12` no projeto não se aplica ao GL Compatibility, mas não foi testado), e o primeiro uso sem
cache de shader em hardware médio.
