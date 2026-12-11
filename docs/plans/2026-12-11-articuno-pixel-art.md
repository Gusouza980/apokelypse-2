# Articuno em pixel art — roteiro da arena e da entrada ("O Gelo que Respira")

## Pedido original
"Peça para um subagente com sonnet 5.5 criar o roteiro de entrada e de arena, assim como fizemos com o Zapdos, levando
em conta o padrão visual do jogo e o que se encaixa nele. Depois peça para o subagente com fable 5.2 recriar toda a
arena e animação com base nesse roteiro."

Contexto do pedido: a arena e a entrada atuais do Articuno (Passo das Fitas, `docs/plans/2026-12-04-articuno-fita-azul-da-nevasca.md`)
foram feitas cedo, quando o dono testava o que o Godot fazia. Ficaram fora do padrão de pixel art do jogo (glow suave,
fumaça, zoom de câmera, degradês; ver `docs/zapdos-comparacao.png`). Refazer do zero, como foi feito com o Zapdos:
etapa 1 = este roteiro; etapa 2 = arena e entrada reconstruídas a partir dele.

## Resultado visível ao jogador
Quando a fenda sorteia o Articuno, a viagem termina na **Câmara Funda das Ilhas Espuma**: uma gruta de gelo sobre o
mar, com um lago congelado no meio, quatro colunas de gelo e, ao norte, uma cachoeira congelada com uma sombra azul
lá dentro. O parceiro sobe da água pela rampa de pedra, pisa no gelo e o gelo **canta**; a geada cresce em penas pelo
chão a partir da cachoeira, a corrente sob o gelo para, a gota que pingava congela no ar; a cachoeira respira duas
vezes, bate como um coração, um olho brilha dentro dela. Silêncio. Três rachaduras, e a cachoeira estoura: o Articuno
estava ali dentro, congelado. A cor volta ao corpo dele, ele abre as asas, grita com o eco da gruta, a umidade do ar
vira neve que cai pelo buraco do teto, e ele dá uma volta rasante pela gruta, passa sobre o parceiro e para diante dele:
barra ARTICUNO, música, controle. Tudo em pixel art na grade do jogo (1 px de arte = 2 px de mundo), com a câmera no
zoom da partida, como a Usina do Zapdos. A luta é a mesma de hoje (6 ataques), com as quatro colunas de gelo como o
cenário do Sopro Polar, que racham e quebram à vista.

## Fora de escopo
- Ataques, números e regras da luta do Articuno (`data/legend_attacks.json`, `legend_brain.gd`, `legend_hazards.gd`):
  ficam como estão. Só muda **qual** cenário o Sopro Polar usa (as quatro colunas no lugar das estacas; ver seção
  "Peças de jogo").
- Piso escorregadio, água que fere ou qualquer terreno novo na luta.
- Esfera/relíquia da Ilha do Gelo do filme *Pokémon 2000* (seria repetir o altar com esfera do Zapdos).
- Mudar Mew, Moltres, Zapdos, `mega_cinematic.gd` e os perigos dos lendários (`legend_hazard_art.gd`, shaders `legend_*`).
- Música nova (o `articuno_theme.wav` atual fica), Firebase/ranking/i18n (CLAUDE.md 2.4), Android.

## Contexto (o que existe hoje e os números)

### Arena e entrada atuais (a substituir)
| Peça | Hoje | Arquivo |
| --- | --- | --- |
| Arena | Passo das Fitas: mirante na serra, paredão a oeste, precipício a leste com dois picos; 12 estacas com fitas vermelhas (nós com Y-sort, pé sólido `POST_R` 8 px) | `scripts/articuno_pass.gd` (1042 linhas), arte `assets/arena/articuno/` (`mirante.png` 760×760, `mirante_mask.png` 760×760, `drifts.png` 760×760, `peaks.png` 360×200, `stake.png` 20×40, `flag.png` 24×6) |
| Entrada | "A Fita Azul da Nevasca", 16,0 s: fitas esticam, nevasca, rastro de 44 cristais, silhueta entre cortinas, asas, placa de gelo, pouso | `articuno_intro.gd` (622), `articuno_cue.gd` (61), `articuno_actor.gd` (165), `articuno_crystals.gd` (215) |
| Shaders | `articuno_sky`, `articuno_floor`, `articuno_storm`, `articuno_flag`, `articuno_body` | `shaders/` |
| Geradores | `tools/gen_articuno_art.py`, `tools/gen_articuno_audio.py` (seed 144) | |
| Checks | `tools/check_articuno_intro.gd`, `tools/capture_articuno_intro.gd` | |
| Ligação | `rift_system.gd`: `ARTICUNO_DEX` 144, `ArticunoPass` montado em `ARENA_AT` (1280, 640), `_begin_articuno` → `_on_mew_intro(at)` (o chefe nasce onde a cena o deixa); `run_director.debug_articuno_rift`; botão do `dev_panel`; `stress_horde --garden=4` | |
| Fim da cena | o chefe nasce em (34, −104) local à arena | `articuno_pass.BATTLE_FEET` |
| Custo (Zapdos log, RTX 3050, 1920×1080, `--bench=1 --fight=5`) | cena 4,67/4,64 ms, 215 draws; luta 8,12/8,15 ms, 412 draws. Zapdos para comparar: cena 2,86/2,79 ms, 36 draws; luta 6,08/6,21 ms, 71 draws | `docs/plans/2026-12-11-correcoes-2.md` |

### A luta (fica igual)
- Arena da fenda: raio 11 tiles (352 px), limite de movimento 9,6 tiles (307 px, `rift_system._keep`), 150 s; vida
  `3200 + 18·t`, tiro base `18 + t/40` (`rift_system._spawn_legend`).
- Ataques do 144 (`data/legend_attacks.json`, `legend_brain.gd` `_cast_*`): Rajada de Neve (F1, cone 0,44 rad × 430 px,
  gira 1,9 rad/s), Estilhaços de Gelo (F1, 3 ondas × 12, `F_BLOCK`), Tornados de Gelo (F2, 3 × raio 44 a 230 px do centro,
  puxam), Estacas (F2, 4 setores, 1 seguro), **Sopro Polar** (F3, linha 760 × 70 px, `F_AIM | F_BLOCK`, **cenário**),
  Cierre Helado (F3, setores + anel com brecha).
- Bloqueadores: `hazard_blockers()` da arena, `LegendHazards.set_arena(..., hp = 2)` (`legend_brain._block_hp` = 2 para o
  144); cada absorção tira 1 (`_absorb`), em 0 o raio vai a 0 e sai `blocker_broken(i)`. Hoje são as estacas a menos de
  328 px do centro (9 delas), raio 18 px; a arena **não mostra** rachar nem quebrar.
- Web (`js/systems/rift-boss.js:81`, `:1670`, `:8702`): `ARTICUNO_PILLARS = [[-6,-3],[6,-3],[-5,5],[5,5]]` em tiles, centro
  em `(p + 0,5)·tile`, rocha 2×2 tiles que bloqueia a rajada num raio de `1,35·tile`. O catálogo dos ataques
  (`2026-12-10-ataques-dos-lendarios.md`) também fala em "4 postes de gelo".

### Folhas do Articuno (`assets/pokemon/144`, PMD; linhas 0 baixo … 2 direita … 4 cima … 6 esquerda)
Idle 88×88 (4 quadros), Walk 88×88 (4), Charge 72×96 (10, asas para cima), Shoot 104×104 (19). Há folha brilhante em
`assets/pokemon/144/s/`. Nenhum quadro de "dormindo" nem de "asas abrindo": escolher quadros e esconder a troca no
clarão, como o Zapdos fez (desvio 3 do registro dele).

### Dependências que não podem quebrar
- `mega_cinematic.gd` usa `articuno/crystal_rise`, `articuno/ribbon_snap`, `articuno/freeze`, `articuno/ice_creak`:
  esses quatro arquivos de áudio **ficam** mesmo que a cena nova não os use.
- `cine_kit.gd` letras vetoriais: A, I, C, U, N foram postas só para o título atual do Articuno (MEW e MOLTRES não as
  usam); se o título novo for em bitmap, elas saem. As outras ficam (Mew e Moltres).
- `check_legend_fight` (dex padrão 144), `check_legend_attacks`, `capture_legend_attacks` (desenha os bloqueadores).

## Roteiro do Articuno

**Título: "Articuno — O Gelo que Respira".** Lugar: a **Câmara Funda das Ilhas Espuma** (Seafoam Islands), as ilhas
gêmeas entre Fúcsia e Canela, em Kanto. Nos jogos RBY e FRLG o Articuno dorme no andar mais fundo da caverna (B4F),
numa plataforma de gelo cercada de água; em FRLG o jogador precisa empurrar pedras (Força) para dentro dos buracos para
parar as correntes geladas e conseguir surfar até ele. A Pokédex diz que ele congela a umidade do ar para fazer neve e
que aparece a viajantes perdidos no gelo. Daí a gruta: um lago congelado no fundo da caverna, corrente correndo sob o
gelo, as pedras de Força perto da entrada pela água, e o Articuno **dentro** da cachoeira congelada.

A ideia central: **o Articuno não chega; ele já estava aqui, dormindo dentro do gelo.** A gruta inteira é a respiração
dele: a geada que cresce no chão, a gota que congela no ar, a corrente que para, a batida dentro da cachoeira. A entrada
é a gruta acordando, e o Articuno nasce quando o gelo que o guarda se quebra. (Contraponto das outras: Moltres = fogo que
se acende, Zapdos = circuito que se carrega, Articuno = gelo que respira e desperta. Moltres e Zapdos chegam com
barulho; o Articuno chega com silêncio, e o som só volta quando o gelo quebra.)

### Arena (visão de cima, 3/4, como as outras; raio 11 tiles, mesmo contrato do `rift_system`)
Coordenadas em px de mundo, locais à arena (y para baixo; "tela" = y − altura). Tile = 32 px; 1 px de arte = 2 px.

- **Lago congelado** no centro: círculo de raio 232 px (7,25 tiles). Gelo grosso e escuro, transparente: por baixo se
  vê a água funda azul-escura e, presas no gelo, colunas de **bolhas** brancas (1–2 px de arte, empilhadas, como no gelo
  de lago de verdade). Sob o gelo, a **corrente** das Ilhas Espuma: duas faixas largas (de oeste para leste, levemente
  curvas) onde riscos mais escuros e claros andam devagar (shader). Na entrada ela corre; quando o Articuno respira, ela
  para e fica parada na luta.
- **Anel de rocha** de 232 a 352 px: rocha escura úmida com geada nas fendas, montes baixos de neve encostados na
  parede, poças de gelo pequenas. O jogador anda nele (até 307 px).
- **Paredes da gruta** além de 352 px: rocha escura em blocos, face voltada para o sul aparecendo no norte (altura
  ~96 px de tela), com **franja de pingentes** na borda de cima (de onde caem as gotas). Nada de teto visível: o teto é
  sugerido pela sombra das bordas e pelo **buraco do teto** (abaixo).
- **Cachoeira congelada** ao norte, base em (0, −372), face de 320 × 256 px de mundo (160 × 128 de arte), encostada na
  parede, além do limite de movimento. Gelo em camadas verticais (escorridos), mais claro nas bordas, com pingentes
  embaixo. Atrás dela, uma **alcova** escura (a cavidade onde o Articuno dorme). O gelo da frente é "translúcido" em
  pixel art: texels opacos e vazados em xadrez (nunca alfa parcial), então o corpo dele aparece por trás como uma
  **sombra azul** em retícula. Quem olha bem vê a ave desde o primeiro quadro; quem não olha acha que é rocha.
- **Buraco do teto**: luz pálida que entra de cima e cai num **oval de luz** no lago em (24, −40), 240 × 168 px, em 3
  bandas (núcleo, meio, borda em xadrez); o **feixe** sobe do oval para o alto-esquerda da tela como uma faixa inclinada
  pontilhada. É onde a neve cai depois que ele desperta, e na luta.
- **Entrada pelo sul**: um canal de mar escuro com **espuma** (as "Espuma" do nome) na parte de baixo da arte, de onde
  sobe uma **rampa de pedra molhada** de (0, 470) até a borda do anel (0, 330). Duas **pedras de Força** redondas (com o
  sulco da rocha que o jogador empurrou) ao lado da rampa, em (−104, 348) e (112, 360) — além do limite, sem colisão,
  aceno ao puzzle de FRLG.
- **Quatro colunas de gelo** (as únicas peças de jogo; ver abaixo), subindo do lago/anel: estalagmites grossas de gelo
  azul com miolo mais escuro, base de rocha e neve, pingentes no alto.

Paleta de arena (12 cores + 2 luzes; sem degradê liso, só bandas e xadrez de 2 px):

| # | Cor | Uso |
| --- | --- | --- |
| 1 | `#070b16` | abismo: água funda, alcova, sombra mais escura |
| 2 | `#121a2e` | rocha escura |
| 3 | `#1f2c45` | rocha |
| 4 | `#33476a` | rocha clara, gelo velho na sombra |
| 5 | `#4f6a94` | geada na sombra |
| 6 | `#2a5578` | gelo fundo (lago) |
| 7 | `#3f7ea6` | gelo |
| 8 | `#6fa9cc` | gelo claro |
| 9 | `#a8d2e8` | geada |
| 10 | `#dcecf6` | neve |
| 11 | `#3a6b6a` | mar do canal sul |
| 12 | `#8fc1b8` | espuma do mar |
| luz A | `#f2fbff` | branco gelado: clarão, brilhos, feixe do teto, contorno da geada crescendo |
| luz B | `#9ff3ff` | ciano frio: o anel do gelo que canta, a frente da geada, o brilho do olho |

### Peças de jogo
- **Colunas de gelo (Sopro Polar).** Quatro, nas posições do web (`ARTICUNO_PILLARS`, centro do tile):
  `PILLARS = [(-176, -80), (208, -80), (-144, 176), (176, 176)]` (pé no chão). Bloqueador do perigo com raio **43 px**
  (`1,35 · tile` do web), aguentando **2** sopros (o `hp` que o cérebro já passa). Pé sólido para andar: raio **22 px**
  (`push_out`, chamado pelo `rift_system._keep` como hoje). As colunas são nós (4 peças únicas do mapa, CLAUDE.md 1.1)
  num contêiner com `y_sort_enabled` no mundo, como as estacas de hoje (o parceiro passa na frente abaixo do pé e atrás
  acima dele).
  Estados visíveis, lidos do `LegendHazards` (`blocker_hp[i]` e `blocker_broken`): **0 limpa** (gelo escuro, só na
  entrada antes da geada), **1 com geada** (depois que a geada chega a ela; é o estado de início da luta), **2 rachada**
  (`hp` 1: rachadura branca diagonal, uma lasca solta no pé), **3 quebrada** (`hp` 0: toco de 1/3 da altura com a ponta
  em estilhaço, cacos no chão; o raio sólido vai a 0). Na troca 1→2: `pillar_crack`, 6 lascas; 2→3: `pillar_break`,
  14 lascas que deslizam no gelo e param (as mesmas lascas do estouro, mesmo `_draw`). Desvio intencional: hoje são 9
  estacas de raio 18; o catálogo e o web pedem 4 rochas grandes (raio 43), que dão abrigo de verdade contra uma linha
  de 70 px.
  Para a arena ler o estado, o `legend_brain._bind_arena` passa o `hazards` à arena (`arena.call("bind_hazards", hazards)`
  se o método existir; uma linha). A arena lê os 4 `blocker_hp` por quadro na luta (4 leituras, fora de laço de massa).
- Nada mais tem colisão. O lago não escorrega. A cachoeira, as paredes e as pedras ficam além do limite.

### Entrada (≈ 15,2 s, tabela de tempos única em `articuno_cue.gd`, como `zapdos_cue.gd`)
Segundos desde a chegada (fim da viagem pela fenda). Câmera sempre no zoom da partida (vista ~1130 × 635 px de mundo em
16:9), só panorâmica, posição arredondada, tremor em passos de 2 px. Cada evento é uma constante; arena e diretor leem
daqui.

1. **0–3,2 s — Silêncio da gruta.** A câmera abre na cachoeira congelada (`CAM_FALLS` (0, −420)): a sombra azul na
   retícula do gelo, a franja de pingentes, a alcova escura. Só o ar da gruta (tom baixo) e **gotas**: dos pingentes da
   cachoeira e da parede caem gotas de 1 × 2 px de arte, que estouram em 3 px no chão (`DRIPS` = 0,30; 0,95; 1,50; 2,20;
   2,75; 3,40; 4,05 — som `drip` com eco curto, tom variando). Sob o gelo a corrente corre (riscos andando, som abafado
   `under_current` em loop). O parceiro entra pela rampa do sul (`WALK0` 0,2) com passos em pedra molhada a cada 0,32 s
   (`gravel_step`, tom 0,85); a câmera desce até ele (`PAN_DOWN` 1,3 → 2,4, até (0, 200)). Em 2,35 ele pisa no gelo
   (`ice_step`) e anda até (0, 120), onde para (`WALK1` 3,2). Do focinho dele saem **baforadas** de vapor (3–5 px de
   arte, 4 degraus até sumir) a cada 1,1 s desde 1,0.
2. **3,2–6 s — O gelo canta.** O último passo faz o gelo **cantar** (`SING` 3,3; som `ice_sing`: o "piu" metálico
   descendente que o gelo de lago faz de verdade): um **anel** ciano (luz B) de 2 px de arte sai dos pés do parceiro e
   corre pelo gelo até 420 px em 0,9 s, em 3 degraus de brilho; cada coluna que ele toca dá um brilho de 2 quadros; a
   câmera recua para o lago (`CAM_LAKE` (0, −90), 3,3 → 3,9). Quando o anel bate na cachoeira (`ANSWER` 4,15), um
   brilho branco sobe pela face dela, de baixo para cima, em 4 degraus: a gruta respondeu. Em `FROST0` 4,3 a **geada em
   penas** começa a crescer da base da cachoeira para o sul: linhas ramificadas de cristal (como a geada de penas de
   verdade, fractal, em ângulos de 60°), frente em luz B e corpo em geada (#9). A frente chega às colunas do norte em
   ~5,4 s (elas passam ao estado "com geada" quando a frente as alcança). Em `DRIP_FREEZE` 4,8 a gota que caía
   **congela no ar** (vira um cristal de 2 × 2 px que cai girando em 4 poses e tilinta: `drip_freeze`); não pinga mais.
   As baforadas do parceiro ficam maiores.
3. **6–9 s — A respiração.** A cachoeira **expira** duas vezes (`EXHALE` = 6,0 e 7,4): uma névoa fria rola do norte
   para o sul pelo chão em 3 faixas pontilhadas (xadrez, 1,1 s cada, som `exhale`, grave e lento), e a cada expiração a
   geada dá um **salto** (a frente cresce em pulsos presos às expirações e às batidas, não em velocidade constante).
   `CURRENT_STOP` 6,6 → 7,2: a corrente sob o gelo desacelera e para; as bolhas param; o loop `under_current` cai até
   calar. `AIR_SNOW` 6,8: no feixe do teto aparecem os primeiros grãos de neve, quase parados no ar (a umidade
   congelando). A frente da geada chega às colunas do sul (~7,0), aos pés do parceiro (~7,6) e à borda sul (8,4, fim da
   janela `FROST_T` (4,3, 8,4)). `HEART` = 7,7 e 8,25: duas **batidas** abafadas dentro do gelo (som `heartbeat`); a cada
   uma o contorno da cachoeira acende um degrau e a geada do chão salta um anel; o parceiro estremece (1 px de arte para
   o lado, ida e volta) e, na segunda, vira a cabeça para o norte (linha 4). A câmera sobe para a cachoeira (`PAN_FALLS`
   8,4 → 9,0, até (0, −410)). `EYE` 8,8: dentro do gelo, um **olho** brilha (2 × 1 px de arte, luz B, 3 quadros acesos e
   3 degraus apagando; som `eye_glint`, um sino curto).
4. **9–10,4 s — O ar para (antecipação).** `HUSH` 9,0: corta tudo de uma vez (ar da gruta, estalos da geada, gotas):
   silêncio total. Os grãos de neve no feixe **param no ar** (o relógio da neve para). A cena escurece um degrau.
   Três **rachaduras** (`CRACK` = 9,2; 9,65; 10,05; som `wall_crack`, tom descendo em cada uma) descem pela face da
   cachoeira como polilinhas de vértices inteiros (2 px de arte de espessura, núcleo branco e borda #8), ramificando a
   cada estágio (quadros 1–3 de `falls.png`); a cada uma caem 6 lasquinhas; na terceira, tremor de 1 passo. Em 10,3 um
   fio de vapor frio escapa da rachadura maior (a respiração de dentro).
5. **10,4–12 s — O despertar.** `BURST` 10,4: clarão branco de 2 quadros de tela cheia e 4 degraus de queda; a
   cachoeira estoura (quadro 4, aberto, com a moldura quebrada); **48 lascas** voam para o sul em arco, caem no chão entre
   10,6 e 11,0 e **deslizam no gelo** com atrito até parar (11,8), cada toque com `shard_stick` (no máximo 6 sons);
   tremor de 3 passos; som `shatter`. Na luz, o **Articuno congelado**: o sprite real, de frente, asas fechadas, todo em
   tons de gelo com geada em xadrez e contorno de 1 px de arte branco. `THAW` 10,6 → 11,15: a **cor volta** do peito
   para fora (frente em Bayer 4 × 4, 6 degraus), e lascas de geada de 1 px se soltam do corpo e caem. `WINGS` 11,2: abre
   as asas de uma vez (troca para Charge, linha 0, num quadro branco) com `wing_burst`: um anel de pressão pixelado no
   chão (3 degraus), a névoa é soprada para os lados, as lascas no chão deslizam mais um pouco para fora. `CRY` 11,3: o
   grito (`articuno_cry`, cristalino) com 3 ecos da gruta (0,35 s entre eles). `SNOW` 11,4 → 12,0: a neve parada no
   feixe volta a cair e engrossa; neve de verdade cai pelo buraco do teto sobre o lago (densidade 0 → 1).
6. **12–15,2 s — O voo da nevasca.** `TAKEOFF` 12,0: sai da alcova e dá **uma volta rasante** pela gruta, no sentido
   horário, rente à parede: pontos (pés, altura) e instantes
   `LAP = [(0, −392, 40) 12,0; (250, −140, 70) 12,6; (190, 210, 70) 13,15; (0, 150, 90) 13,4; (−230, 40, 70) 13,8;
   (0, −112, 40) 14,4]`, com o Walk na linha da direção de tela (`Vector2.angle()`, ver nota do Moltres no plano antigo).
   A câmera abre para a volta (`CAM_WIDE` (0, −60), 12,0 → 12,7). Atrás dele cai uma **cortina de neve** na linha do voo
   (flocos de 2 × 2 px soltos do rastro, 0,6 s de vida); a sombra dele passa no gelo. `PASS` 13,4: passa sobre o parceiro
   (som `flyover`); a sombra cobre o parceiro e ele olha para cima. `HOVER` 14,4: para pairando diante do parceiro em
   (0, −112), de frente (Idle linha 0). `SETTLE` 14,4: a geada do lago dá um último brilho em varredura (do norte para o
   sul, 0,5 s) e assenta fosca; `MUSIC` 14,4; `TITLE` 14,6 ("ARTICUNO", subtítulo "Ilhas Espuma · O Gelo que Respira");
   a câmera desce até o parceiro (14,4 → 15,2, termina exatamente nele). `END` 15,2: barra ARTICUNO, HUD, controle; o
   chefe nasce em (0, −112).

### Tabela de tempos (fonte única: `scripts/articuno_cue.gd`)
| Constante | s | Evento | Som |
| --- | --- | --- | --- |
| `FRAME` | 1/60 | um quadro de tela (clarões contam em quadros) | |
| `WALK0` / `WALK1` / `STEP` | 0,2 / 3,2 / 0,32 | parceiro sobe a rampa e para em (0, 120) | `gravel_step` (rocha), `ice_step` (gelo, a partir de `ICE_ON` 2,35) |
| `DRIPS` | 0,30 0,95 1,50 2,20 2,75 3,40 4,05 | gotas dos pingentes | `drip` |
| `BREATH0` / `BREATH_EVERY` | 1,0 / 1,1 | baforadas do parceiro (até `END`) | |
| `PAN_DOWN` | (1,3, 2,4) | cachoeira → parceiro | |
| `SING` / `SING_FOR` | 3,3 / 0,9 | o gelo canta: anel até 420 px | `ice_sing` |
| `CAM_LAKE_T` | (3,3, 3,9) | câmera recua para o lago | |
| `ANSWER` | 4,15 | brilho sobe pela cachoeira | `frost_grow` (loop começa) |
| `FROST_T` | (4,3, 8,4) | janela da geada em `frost.png` | |
| `DRIP_FREEZE` | 4,8 | gota congela no ar | `drip_freeze` |
| `EXHALE` | 6,0 · 7,4 | névoa fria rola; geada salta | `exhale` |
| `CURRENT_STOP` | (6,6, 7,2) | corrente sob o gelo para | `under_current` cala |
| `AIR_SNOW` | 6,8 | grãos de neve no feixe | |
| `HEART` | 7,7 · 8,25 | batidas no gelo; parceiro estremece e olha | `heartbeat` |
| `PAN_FALLS` | (8,4, 9,0) | câmera sobe à cachoeira | |
| `EYE` | 8,8 | o olho brilha | `eye_glint` |
| `HUSH` | 9,0 | silêncio total; neve para no ar | (corta loops) |
| `CRACK` | 9,2 · 9,65 · 10,05 | rachaduras 1–3 | `wall_crack` ×3 |
| `BURST` | 10,4 | clarão (2 + 4 quadros), estouro, 48 lascas | `shatter` |
| `SHARD_REST` | 11,8 | lascas paradas no gelo | `shard_stick` |
| `THAW` | (10,6, 11,15) | a cor volta, do peito para fora | `freeze` (tom 1,3, baixo) |
| `WINGS` | 11,2 | abre as asas | `wing_burst` |
| `CRY` | 11,3 | o grito, 3 ecos | `articuno_cry` |
| `SNOW` | (11,4, 12,0) | neve cai pelo teto | `snow_fall` (loop) |
| `TAKEOFF` / `LAP` | 12,0 / ver acima | volta rasante | |
| `CAM_WIDE_T` | (12,0, 12,7) | câmera abre | |
| `PASS` | 13,4 | sobre o parceiro | `flyover` (em 13,25) |
| `HOVER` / `SETTLE` / `MUSIC` | 14,4 | para; geada assenta | `settle`, `articuno_theme` |
| `TITLE` | 14,6 | nome (1,8 s) | |
| `END` | 15,2 | controle | |

### O que o jogador vê (resumo por plano)
- 0–1,3 s: a cachoeira congelada de perto, escura, pingando; uma sombra de ave na retícula do gelo.
- 1,3–3,9 s: a rampa, o parceiro saindo da água para o gelo, o lago com a corrente andando por baixo, o oval de luz.
- 3,9–8,4 s: o lago inteiro (com a base da cachoeira no alto do quadro): o anel que canta, a geada em penas tomando o
  chão em pulsos, as colunas embranquecendo, a névoa rolando, a corrente parando, o parceiro tremendo.
- 8,4–12 s: a cachoeira de perto: o olho, as rachaduras, o estouro, o Articuno congelado ganhando cor, as asas.
- 12–15,2 s: plano aberto da gruta com neve caindo, a volta rasante, o pouso no ar diante do parceiro, o nome.

### Depois da entrada (a luta)
- O lago fica coberto de geada fosca (penas visíveis em tom #5/#9), com cintilações de 1 px de arte que acendem e
  apagam em degraus (~30 de cada vez, no shader, sem nós). A corrente fica parada.
- O oval de luz e o feixe ficam; neve cai devagar só dentro do oval e do feixe (densidade 0,35), da mesma fonte da cena.
- Ambiente: o ar da gruta baixo e uma gota a cada ~4,2 s (posicional, de um pingente da parede norte) no lugar do
  "tac… tac…" da fita. Música do Articuno (bus Music).
- As quatro colunas no estado "com geada", que racham e quebram com o Sopro Polar (estados 2 e 3). Os ataques e os
  perigos (`legend_hazard_art`) ficam como estão.
- Limpeza na vitória e na derrota por tempo como hoje (`RiftArena` sai, música e ambiente param).

### Assets a desenhar (`tools/gen_articuno_art.py`, Pillow, seed 144, reescrito; arte em `assets/arena/articuno/`)
| Arquivo | Tamanho (px de arte) | Conteúdo |
| --- | --- | --- |
| `grotto.png` | 640 × 640 (cobre [−640, 640] de mundo, `GROTTO_HALF` 640) | tudo o que é estático: lago (gelo escuro, água por baixo, bolhas), anel de rocha com geada nas fendas e montes de neve, paredes com face sul e franja de pingentes, alcova escura atrás da cachoeira, canal do mar com espuma no sul, rampa molhada, 2 pedras de Força; opaca até a borda (a gruta é fechada: rocha e abismo em volta, sem céu nem mapa aparecendo) |
| `frost.png` | 352 × 352 (cobre [−352, 352]) | dados do shader do chão: R = instante de chegada da geada (0–1 na janela `FROST_T`, já com os pulsos das expirações e batidas gravados), G = desenho das penas (0, 1/3, 2/3, 1), B = máscara do lago (0 rocha, 1 gelo), A = máscara das duas faixas da corrente |
| `falls.png` | 5 quadros × 160 × 128 = 800 × 128 | a face da cachoeira: 0 inteira, 1–3 rachaduras, 4 aberta (moldura quebrada); gelo da frente em xadrez opaco/vazado sobre a área onde o Articuno fica |
| `falls_back.png` | 160 × 128 | o fundo da alcova (rocha e gelo escuro), desenhado sob o Articuno |
| `pillar.png` | 4 quadros × 32 × 64 = 128 × 64 | coluna de gelo: 0 limpa, 1 com geada, 2 rachada, 3 quebrada (toco); pé em (16, 60) |
| `shard.png` | 6 quadros × 8 × 8 = 48 × 8 | lasca de gelo em 6 poses de giro (gira trocando quadro, nunca girando o quad) |
| `crack.png` (opcional) | — | as rachaduras podem ser parte de `falls.png` (preferido) ou polilinhas rasterizadas em código |
Neve, gotas, baforadas, lasquinhas e o anel são desenhados em código em blocos de 2 px (sem textura borrada). Tudo
reproduzível (md5 iguais ao gerar de novo em outra pasta).

### Camadas (nó `RiftArena` em z −1, como as outras; o que fica acima do jogador usa z absoluto)
1. `Grotto` (`grotto.png`).
2. `Ice` (`shaders/articuno_ice.gdshader`, um quad de 704 × 704 com `frost.png`): corrente sob o gelo, geada crescendo e
   assentada, o anel que canta, a névoa rolando, a varredura do `SETTLE`, cintilações da luta. Descarta fora da máscara
   e onde não há nada a desenhar.
3. `FallsBack`, `ArticunoActor`, `FallsFront` (`falls.png`) — nessa ordem, para o corpo aparecer por trás da retícula.
4. `GroundFx` (um `_draw`): sombras (Articuno, colunas), lascas no chão (SoA, 48 + 14 por coluna quebrada, pool fixo),
   gotas e respingos, baforadas.
5. `Pillars` (4 nós com Y-sort no mundo, como `ArticunoPosts` hoje).
6. `Air` (`shaders/articuno_snow.gdshader`, um quad do tamanho da vista que segue a câmera como o `zapdos_storm`): feixe
   do teto em bandas, neve como flocos de hash em blocos de 2 px por um relógio próprio `snow_t` (para poder **parar no
   ar** em `HUSH` e voltar em `SNOW`; determinístico e pulável), cortina de neve do voo. Sem `GPUParticles2D` para a neve
   (precisa parar no ar e cair no estado certo ao pular).
7. Diretor (`CanvasLayer` 40): véu, faixas de cinema, clarões, nome.

### Limites de pixel art (obrigatórios para o implementador)
- 1 px de arte = 2 px de mundo (`PmdSprite.ART`); tile = 32 px. Nada de blur, glow suave nem degradê contínuo: luz por
  bandas/xadrez/Bayer 4×4, só as 14 cores da paleta acima mais as do sprite.
- Rachaduras e linhas de geada = polilinhas de vértices inteiros de arte (Bresenham), 1–2 px de arte; nunca curva suave.
- Clarões em quadros discretos (2 de tela cheia, depois 4 degraus). Tremor em passos de 2 px. Níveis de luz da cena em
  degraus (4).
- Câmera sempre no zoom da partida, só panorâmica, posição arredondada (como o Zapdos; nada do zoom do Passo das Fitas).
- Articuno e parceiro em escala 1 (sem esticar o sprite). Só o sprite real do 144 (`assets/pokemon/144`), com
  `shaders/articuno_body.gdshader` **reescrito**: modo 0 cores; modo 1 congelado (luminância do quadro mapeada em 4 tons
  de gelo #4/#7/#8/#10, geada em xadrez por cima, contorno de 1 px de arte #f2fbff); modo 2 degelo (frente Bayer a partir
  de um ponto do peito, `thaw` 0–1 em 6 degraus); quadro branco do clarão. Sem silhueta "chapada" sem volume.
- Quadros a conferir na folha (como no plano do Moltres/Zapdos): congelado = Idle linha 0 quadro 0 (de frente, asas
  fechadas); o olho = medir no quadro a posição do olho (texel) e guardar na tabela de poses; asas = Charge linha 0
  (asas para cima), troca no quadro branco do `WINGS`; voo = Walk nas linhas da direção; pairando = Idle linha 0.
- Nome em blocos de bitmap 5×7 (como o ZAPDOS) e subtítulo na Silkscreen. As letras do Zapdos (`GLYPHS` em
  `zapdos_intro.gd`) vão para `cine_kit.gd` como tabela compartilhada, com R, T, I, C, U, N novas (sem duplicar).
- Nada de assets externos; arte e áudio gerados por script.

### Áudio (`tools/gen_articuno_audio.py`, biblioteca padrão, seed 144, reescrito; `assets/audio/articuno/`)
- **Novos:** `cave_room` (loop, ar grave da gruta), `under_current` (loop, água abafada sob o gelo), `drip` (gota com eco
  curto de gruta), `drip_freeze` (tilintar de cristal caindo), `ice_sing` (o "piu" descendente com dispersão metálica do
  gelo de lago), `frost_grow` (loop de estalos finos de cristal), `exhale` (sopro grave e lento), `heartbeat` (batida
  abafada, grave, dentro do gelo), `eye_glint` (sino curto), `wall_crack` (estalo seco de gelo grosso; tocado com 3 tons),
  `shatter` (gelo grande estourando, cacos), `snow_fall` (loop suave), `flyover` (sopro de asas passando), `settle`
  (cintilar descendente), `pillar_crack`, `pillar_break`.
- **Reaproveitados:** `gravel_step` (rampa), `ice_step`, `shard_stick`, `wing_burst`, `articuno_cry` (regerar com 3 ecos
  curtos de gruta no lugar dos ecos da serra), `freeze`, `articuno_theme.wav/.json` (música igual).
- **Ficam por causa do `mega_cinematic.gd`:** `crystal_rise`, `ribbon_snap`, `freeze`, `ice_creak`.
- **Saem** (se nenhum outro script usar; conferir com grep): `wind_breeze`, `wind_storm`, `wind_whistle`, `snow_hiss`,
  `gust_far`, `gust`, `ribbon_tac`, `crystal_lure`, `shard_ricochet`, `land`.
- Buses: efeitos `Sfx`, música `Music`. Silêncio do `HUSH` = parar os loops e não tocar nada até `CRACK[0]`.

### O que reaproveitar e o que substituir
| Peça | Ação |
| --- | --- |
| `scripts/zapdos_intro.gd`, `zapdos_actor.gd`, `zapdos_stadium.gd`, `zapdos_cue.gd` | **modelo** de estrutura: diretor com relógio `t`, câmera só panorâmica, clarões em quadros, sons numa tabela `SOUNDS`, tudo função de `t` (pular cai no estado final), arena dona da música |
| `scripts/articuno_pass.gd` | **substituir** por `scripts/articuno_grotto.gd` (nó `RiftArena`); aproveitar dele o padrão das estacas como nós com Y-sort (`_build_posts`), `push_out`, `sync_camera`, `start_music`, `_exit_tree` |
| `scripts/articuno_crystals.gd`, `shaders/articuno_sky/floor/storm/flag.gdshader`, `assets/arena/articuno/{mirante,mirante_mask,drifts,peaks,stake,flag}.png` | **remover** (sem código morto), depois de grep |
| `scripts/articuno_cue.gd`, `articuno_intro.gd`, `articuno_actor.gd`, `shaders/articuno_body.gdshader` | **reescrever** (mesmos nomes, para a ligação continuar) |
| `tools/gen_articuno_art.py`, `gen_articuno_audio.py` | **reescrever** (seed 144) |
| `tools/check_articuno_intro.gd`, `capture_articuno_intro.gd` | **reescrever** nos moldes dos do Zapdos |
| `rift_system.gd` | trocar o preload `ArticunoPass` pelo novo script; `_begin_articuno` e `_on_mew_intro` iguais |
| `legend_brain._bind_arena` | uma linha: `bind_hazards(hazards)` se a arena tiver o método |
| `stress_horde.gd --garden=4`, `run_director.debug_articuno_rift`, `dev_panel` | apontar para o novo script / atualizar comentários |
| `cine_kit.gd` | receber as letras de bitmap 5×7 compartilhadas; remover as vetoriais do Articuno só se ninguém mais usar |

## Passos para a implementação
1. Ler este roteiro, `zapdos_*.gd` e `articuno_pass.gd`. Conferir nas folhas do 144 os quadros (congelado, olho, asas,
   voo) e anotar as poses na tabela do ator.
2. `tools/gen_articuno_art.py`: `grotto.png`, `frost.png`, `falls.png`, `falls_back.png`, `pillar.png`, `shard.png`
   (paleta acima, seed 144). Conferir as imagens a olho e o md5 em duas gerações.
3. `tools/gen_articuno_audio.py`: novos efeitos e o grito regerado; remover os que saem (grep antes).
4. `articuno_cue.gd` com a tabela acima.
5. `articuno_grotto.gd` + `articuno_ice.gdshader` + `articuno_snow.gdshader`: camadas, colunas (nós, Y-sort, estados,
   `hazard_blockers` com raio 43 e `push_out` com raio 22, `bind_hazards`), lascas em SoA (pool fixo, um `_draw`),
   ambiente e música da luta. A linha em `legend_brain._bind_arena`.
6. `articuno_actor.gd` + `articuno_body.gdshader` (congelado, degelo, branco), nos moldes do `zapdos_actor.gd`.
7. `articuno_intro.gd` (diretor), nos moldes do `zapdos_intro.gd`; letras de bitmap compartilhadas em `cine_kit.gd`.
8. Ligação (`rift_system`, `stress_horde`, comentários do `run_director`/`dev_panel`); remover os arquivos antigos.
9. Checks e capturas (abaixo); medir (CLAUDE.md 1.6); registrar no fim deste arquivo (feito, desvios, desempenho,
   checks, não verificado).

## Critérios de aceite
- [ ] A cena roda quando a fenda sorteia o Articuno; a arena é `articuno_grotto.gd` (nó `RiftArena`); Mew, Moltres e
  Zapdos como antes (`check_mew_intro`, `check_moltres_intro`, `check_zapdos_intro`, `check_rift`, `check_rift_death`).
- [x] Durante a cena (todo quadro): árvore pausada, sem chefe, HUD escondida, tempo da arena parado; câmera no zoom da
  partida, posição inteira; Articuno e parceiro em escala 1.
- [x] `check_articuno_intro` (parceiros 4, 25, 95, 6; cena inteira com 4 e 95) confere os marcos: gotas antes de
  `DRIP_FREEZE` e nenhuma depois; anel do `SING` saindo dos pés do parceiro; corrente andando antes de 6,6 e parada
  depois de 7,2; geada crescendo sem voltar e cobrindo o lago em 8,4; colunas no estado 1 depois que a frente passa;
  duas batidas; nenhum som tocando entre `HUSH` e `CRACK[0]`; quadros 1–3 da cachoeira nas rachaduras e 4 depois do
  `BURST`; exatamente 2 quadros de clarão cheio; 48 lascas dentro da arena e paradas em `SHARD_REST`; Articuno congelado
  em 10,45, cor completa em 11,15, Charge em `WINGS`; volta passando a menos de 40 px (no chão) do parceiro em `PASS`;
  Articuno em (0, −112) em `END`.
- [x] Fim: um lendário 144 nasce na metade norte onde a cena o deixou; câmera de volta (`top_level` falso, limites
  restaurados); música; neve só no oval/feixe; corrente parada; 4 colunas no estado 1.
- [x] Luta: `hazard_blockers()` devolve 4 bloqueadores (raio 43) nas posições do web; o parceiro posto dentro do pé de
  uma coluna é empurrado para fora (22 px); depois de 1 Sopro Polar absorvido a coluna fica no estado 2, depois de 2 no
  estado 3 e o pé deixa de ser sólido. `check_legend_fight -- 144` e `check_legend_attacks` passam.
- [x] Limpeza na vitória e na derrota por tempo (cena inteira e pulada): arena, diretor, lendário, música, ambiente e
  colunas somem; jogador volta ao ponto da fenda.
- [x] Pular (debug) cai no estado final e ainda inicia a música.
- [x] Shaders `canvas_item` GL Compatibility; execuções com janela sem `ERROR`. Sem `BackBufferCopy`.
- [x] Save real intocado (md5 de `save.json`, `save.bak.json`, `settings.cfg`).
- [x] Arte e áudio reproduzíveis (md5 iguais em duas gerações).
- [x] `mega_cinematic.gd` ainda acha os 4 sons do Articuno que usa (`check` da mega, ou grep + carga).
- [x] **Capturas** (`capture_articuno_intro.gd`, janela 1920 × 1080, parceiro 4), conferidas a olho e montadas em
  `docs/articuno-entrada.png`: 0,6 (cachoeira com a sombra), 2,0 (rampa), 3,5 (anel do gelo), 5,0 (geada e corrente),
  6,4 (expiração), 7,25 (corrente parada, neve no feixe), 7,72 (batida), 8,82 (olho), 9,4 / 9,8 / 10,1 (rachaduras),
  10,42 (clarão), 10,5 (estouro e congelado), 10,9 (degelo), 11,25 (asas), 11,9 (neve), 12,8, 13,4 (sobre o parceiro),
  14,45 (pairando), 15,0 (título); `--fight=5`; `--pillars=1` com os 4 estados da coluna e o parceiro na frente e atrás
  de uma coluna. Comparação lado a lado com o Zapdos (cena e luta) em `docs/articuno-comparacao.png`: o Articuno novo
  tem de ler como o mesmo jogo (grade de 2 px, sem glow suave). Refazer `capture_legend_attacks.gd -- --dex=144` (Sopro
  Polar com as colunas) em `docs/legend-attacks/articuno-*.png`.
- [x] **Medição** (CLAUDE.md 1.6; RTX 3050, `__GL_SYNC_TO_VBLANK=0 --disable-vsync --fixed-fps 60`, 2 rodadas cada):
  `capture_articuno_intro.gd --bench=1 --fight=5` (cena e luta, avg/p95/draws/nós) contra os números de hoje (cena
  4,67/4,64 ms, luta 8,12/8,15 ms) e os do Zapdos (cena ~2,8 ms, luta ~6,1 ms): meta cena ≤ 3,0 ms e luta ≤ 6,5 ms de
  média. `stress_horde.tscn -- --count=1000 --horde=1 --fire=1 --duration=10 --garden=4` contra `--garden=2`, mesmas
  mortes nas rodadas; a gruta no ruído da arena genérica.
- [ ] Checks: `tools/run_checks.sh articuno zapdos moltres mew legend rift cerulean_cave trait_capture mega` no dia a
  dia e a suíte inteira para fechar a fatia.
- [ ] F5 pelo dono, com som (os sons não podem ser ouvidos pelo agente).

## Registro (2026-12-11, etapa 2: arena e entrada reconstruídas)

### Feito
- **Arte** (`tools/gen_articuno_art.py`, reescrito, seed 144, Pillow): `grotto.png` 640×640 (lago com água funda, rachaduras,
  96 colunas de bolhas e o oval de luz em 3 bandas; anel de lajes de rocha com geada nas fendas, poças e montes de neve;
  paredes com face sul de 48 px de arte, franja de pingentes e topo que some no abismo; rampa em degraus molhados; canal do
  mar com ondas e espuma; 2 pedras de Força com sulco e buraco), `frost.png` 352×352 (R chegada, G penas em 60°, B lago,
  A disco/faixas da corrente), `falls.png` 5×160×128, `falls_back.png`, `pillar.png` 4×32×64, `shard.png` 6×8×8.
- **Áudio** (`tools/gen_articuno_audio.py`, reescrito): 16 sons novos (`cave_room`, `under_current`, `frost_grow`, `snow_fall`
  em loop; `drip`, `drip_freeze`, `ice_sing`, `exhale`, `heartbeat`, `eye_glint`, `wall_crack`, `shatter`, `flyover`, `settle`,
  `pillar_crack`, `pillar_break`); `articuno_cry` regerado com 3 ecos de 0,35 s; cada som com a sua seed (`SEED_OF`), então
  `crystal_rise`, `ribbon_snap`, `freeze`, `ice_creak`, `gravel_step`, `ice_step`, `shard_stick`, `wing_burst` e o tema saíram
  **iguais byte a byte** (md5 conferido). Saíram: `wind_breeze`, `wind_storm`, `wind_whistle`, `snow_hiss`, `gust_far`,
  `gust`, `ribbon_tac`, `crystal_lure`, `shard_ricochet`, `land` (grep: ninguém mais usava).
- **Código**: `scripts/articuno_cue.gd` (tabela única), `articuno_grotto.gd` (arena, nó `RiftArena`; substitui
  `articuno_pass.gd`), `articuno_actor.gd`, `articuno_intro.gd` (diretor), shaders `articuno_ice`, `articuno_snow`,
  `articuno_falls` (novo) e `articuno_body` (reescrito). Números das colunas em `data/legend_attacks.json`
  (`legends.144.arena`: posições do web em tiles, raio de bloqueio 1,35 tile = 43 px, pé sólido 22 px).
- **Ligação**: `rift_system.gd` (preload `ArticunoGrotto`, comentários), `legend_brain._bind_arena` (uma linha:
  `bind_hazards`), `stress_horde.gd --garden=4`, comentário do `run_director.debug_articuno_rift`, `tools/check_rift.gd`
  (comentário). `cine_kit.gd`: tabela `BITMAP_GLYPHS` 5×7 compartilhada (as letras do ZAPDOS saíram de `zapdos_intro.gd`,
  mais R, T, I, C, U, N); as vetoriais A, I, C, U, N saíram.
- **Removido**: `scripts/articuno_pass.gd`, `articuno_crystals.gd`, shaders `articuno_sky/floor/storm/flag`,
  `assets/arena/articuno/{mirante,mirante_mask,drifts,peaks,stake,flag}.png`, os 10 sons acima (e os `.uid`/`.import`).
- **Ferramentas**: `tools/check_articuno_intro.gd` e `capture_articuno_intro.gd` reescritos; `tools/check_articuno_pillars.gd`
  novo (colunas).

### Como cada batida foi feita
1. **Silêncio**: câmera em `CAM_FALLS`; o Articuno já está atrás da cachoeira (modo 3 do shader do corpo: sombra azul em
   2 tons) e aparece pela retícula de `falls.png`, que é a silhueta dele com 3 texels de folga; gotas (função de `t`, 1×2 px,
   respingo de 3 px), corrente no shader do chão (riscos de 1 px por fileira, `flow` = integral da velocidade), parceiro pela
   rampa (`gravel_step` até `ICE_ON`, depois `ice_step`), baforadas em 4 degraus.
2. **O gelo canta**: anel de 2 px de arte no shader do chão (3 degraus), colunas piscam 2 quadros quando o anel passa,
   `answer` sobe pela face da cachoeira em 4 faixas, geada em penas pela textura `frost.png` (frente branca 0,05 s, ciano
   0,2 s, corpo em geada), gota que congela (cristal 2×2 em 4 poses) e tilinta.
3. **A respiração**: névoa em 3 faixas de tufos (xadrez/pontilhado) no shader do chão; os saltos da geada estão gravados no
   canal R (`FROST_KEYS`); corrente para (6,6 → 7,2) junto com o loop; grãos de neve no feixe pelo relógio `snow_t`; batidas
   acendem o contorno da cachoeira (shader `articuno_falls`), parceiro estremece 1 px de arte; olho 2×1 px em 4 degraus.
4. **O ar para**: todos os loops e sons cortados no `HUSH`, luz da cena um degrau abaixo (0,78 → 0,62), `snow_t` parado;
   quadros 1–3 da cachoeira, 6 lasquinhas por rachadura, tremor de 1 passo na terceira, fio de vapor em 10,3.
5. **O despertar**: clarão 2 quadros cheios + 4 degraus; quadro 4 da cachoeira; 48 lascas em SoA (pool fixo de 128, função de
   `t`: arco, queda entre 10,6 e 11,0, deslize com atrito, empurrão das asas, paradas em 11,8); congelado (modo 1: 4 tons de
   gelo, geada em xadrez, contorno branco), degelo em 6 degraus com frente Bayer 4×4 a partir do peito, Charge no quadro
   branco do `WINGS`, anel de pressão no chão, grito com 3 ecos, neve engrossando em 4 degraus.
6. **O voo**: spline (Catmull-Rom) pelos 6 pontos de `LAP` nos instantes `LAP_T`, Walk na linha da direção de tela, sombra em
   xadrez, cortina de neve solta do rastro (30 flocos, função de `t`), passa a 30 px do parceiro em `PASS`, varredura do
   `SETTLE` de norte a sul, nome ARTICUNO em blocos 5×7 com régua de geada e subtítulo na Silkscreen, câmera de volta.
- **Luta**: geada fosca com ~30 cintilações (shader), corrente parada, feixe e neve só na caixa do feixe/oval (densidade
  0,35), ar da gruta e uma gota posicional a cada 4,2 s; colunas leem `blocker_hp` por quadro: rachada (6 lascas,
  `pillar_crack`), quebrada (14 lascas, `pillar_break`, pé deixa de ser sólido).

### Desvios do roteiro (intencionais)
1. **Congelado/dormindo = Idle linha 0 quadro 3**, não o quadro 0: no quadro 0 as asas estão abertas; o 3 é o de asas
   fechadas (conferido na folha). Olho medido nesse quadro: texel (42, 30).
2. **`CAM_LAKE` = (0, −130)** em vez de (0, −90): com as faixas de cinema, em (0, −90) a base da cachoeira ficava fora do
   quadro; em −130 cabem a base e o parceiro.
3. **Shader a mais: `articuno_falls.gdshader`** (contorno que acende nas batidas, brilho da resposta, luz da cena) — mais
   barato e mais nítido que desenhar o contorno em retângulos.
4. **Modo 3 do `articuno_body`** (sombra dentro do gelo) além dos 3 do roteiro: antes do estouro ele precisa ler como
   sombra, não como o congelado de contorno branco.
5. **Retícula da cachoeira = silhueta do Articuno** (com folga), não uma área retangular: sem ele por trás, lê como gelo.
6. **Canal A de `frost.png`**: 0 marca "fora do disco" (o importador mexe no RGB de texels com alfa 0), 1 "sem corrente",
   64–255 as faixas.
7. **Feixe do teto com 300 px** (não vai até a borda da tela): acima disso ele saía da gruta e pontilhava o abismo.
8. **Altares e armadilhas do mapa dentro da gruta ficam guardados** enquanto ela existe (`mount`/`_exit_tree` da arena): o
   `rift_system._stash` não os esconde e um altar aparecia dentro da alcova. Nas outras arenas (Zapdos inclusive) eles
   continuam aparecendo: vale levar isso para o `_stash`.
9. `cine_kit.gd` ainda tem as vetoriais O, L, T, R, S, que eram do Moltres; não mexi (o Moltres está sendo refeito em
   paralelo com tabela própria em `moltres_intro.gd`).
10. A tela inteira passa por uma gradação de cor do jogo (o ciano `#9ff3ff` sai `#9ce5e1` na captura): vale para todas as
    arenas, não é desta fatia.

### Desempenho (RTX 3050 Laptop, 1920×1008, `__GL_SYNC_TO_VBLANK=0 --disable-vsync --fixed-fps 60`)
| Caso | Antes (Passo das Fitas) | Agora (4 rodadas) | Zapdos hoje (2 rodadas) | Meta |
| --- | --- | --- | --- | --- |
| Cena, média | 4,67 / 4,64 ms, 215 draws | **2,01 / 1,97 / 2,18 / 2,09 ms**, 18 draws, 1142 nós | 2,13 / 2,05 ms, 33 draws | ≤ 3,0 |
| Luta (5 s), média | 8,12 / 8,15 ms, 412 draws | **5,10 / 5,31 / 5,51 / 5,42 ms**, 56–58 draws, 1236 nós | 6,20 / 5,26 ms, 70 draws | ≤ 6,5 |
- p95: cena 2,3–3,0 ms; luta 6,0–6,8 ms. O máximo da luta (215–236 ms, quadro 40–45) é o engasgo do primeiro ataque do
  chefe, que o Zapdos também tem (225–303 ms).
- `stress_horde.tscn -- --count=1000 --horde=1 --fire=1 --duration=10`: `--garden=4` 11,04 / 11,26 ms (111 draws, 1744 nós)
  contra `--garden=2` 11,34 / 11,05 ms (139 draws, 1726 nós); 2712 mortes em todas as rodadas. A gruta fica no ruído.

### Checks
- `tools/run_checks.sh articuno legend rift zapdos mega`: 14 checks, 0 falhas (2 rodadas): `check_articuno_intro`
  (4 e 95 com a cena inteira, 25 e 6 pulando; vitória e derrota por tempo), `check_articuno_pillars`, `check_legend_fight`,
  `check_legend_attacks`, `check_legend_capture_*`, `check_rift`, `check_rift_death`, `check_zapdos_intro`, `check_mega_*`.
  `check_mew_intro` à parte: passou.
- md5 de `save.json`, `save.bak.json` e `settings.cfg` iguais antes e depois; arte e áudio com md5 iguais em duas gerações.
- Capturas: `docs/articuno-entrada.png` (20 batidas, luta e colunas), `docs/articuno-comparacao.png` (com o Zapdos),
  `docs/legend-attacks/articuno-*.png` (18, refeitas; o Sopro Polar para na coluna).

### Não verificado
- **Som**: nenhum som foi ouvido (F5 do dono). Volumes e timbres são estimativa.
- `check_moltres_intro`, `cerulean_cave`, `trait_capture` e a **suíte inteira** não foram rodados (o Moltres está sendo
  refeito em paralelo; a suíte fica para fechar a fatia).
- A limpeza foi conferida com cena inteira + vitória e cena pulada + derrota (não as outras duas combinações).
- A captura dos ataques falhou uma vez com "a luta não começou" e passou nas duas seguintes sem mudança; não achei a causa
  (provável disputa de janela com outra execução).
- Ecrãs diferentes de 16:9 e o Android.

