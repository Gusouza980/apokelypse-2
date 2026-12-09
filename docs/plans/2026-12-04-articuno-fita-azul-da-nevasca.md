# Plano: Articuno — A Fita Azul da Nevasca (entrada e arena do Articuno na fenda)

- Data: 2026-12-04
- Pedido original: criar a **cinemática de entrada** e a **arena** do chefe de fenda Articuno (dex 144),
  "muito bonito e épico", aproveitando o Godot (shaders, partículas, luz, câmera), com sons e música
  gerados por nós, seguindo a arquitetura das entradas do Mew e do Moltres. O roteiro do dono (abaixo) é
  a fonte da verdade; o web só serve de referência de dimensões e contexto.
- Resultado visível ao jogador: quando a fenda sorteia o Articuno, a viagem termina no **Passo das
  Fitas**, um mirante no alto de uma serra. A fita vermelha da entrada bate frouxa na estaca, estica, as
  outras esticam em onda; os dois picos somem atrás de faixas brancas; a nevasca apaga a trilha; um
  **rastro de cristais de gelo** que anda contra o vento leva o parceiro até o abrigo do paredão, sobe
  por um caminho comprido até o norte, onde o Articuno surge entre duas cortinas de neve ganhando cor
  (cauda do sprite, peito, crista) e os cristais se apagam girando em volta dele; ele abre as asas de uma
  vez, varre a neve em duas frentes, revela a placa de gelo diante dos dois picos e pousa na borda norte;
  o parceiro dá um passo no gelo, o Articuno o encara e vai para a posição de batalha: barra ARTICUNO,
  música, controle. (A fita azul do roteiro original foi substituída pelo dono: seção 10.)
- Fora de escopo: ataques novos do Articuno (a luta usa o lendário genérico da fenda: `wild_enemy.gd` +
  `mewtwo_boss.gd` por ser de gelo); entradas de Zapdos; Firebase/ranking/i18n (CLAUDE.md 2.4).

Regras: `CLAUDE.md` 1 (massa em lote, medir), 2.1–2.3, 3 (determinismo, sem duplicação, verificar).

## 1. Roteiro do dono (16 s)

**Título:** "Articuno — A Fita Azul da Nevasca". Quando a nevasca apaga a trilha, o parceiro ainda vê
uma fita azul entre as estacas; segue-a até um trecho abrigado; ela se ergue, faz uma curva comprida e
revela o que era desde o início: a cauda do Articuno (lenda da Pokédex: ele aparece para pessoas
perdidas nas montanhas geladas).

**Arena — O Passo das Fitas:** mirante circular no alto de uma serra; terra marrom, cascalho ocre,
lajes escuras; a trilha entra pelo sul, perde definição no meio e reaparece ao norte ao lado de uma
encosta; paredão a oeste que protege parte do piso; precipício a leste com dois picos distantes (a
primeira coisa que a tempestade tira). Estacas com fitinhas vermelhas curtas, desbotadas, presas por um
nó visível, apresentadas logo no início.

1. O vento muda (0–3 s) · 2. A trilha desaparece (3–6 s) · 3. A fita que não obedece ao vento (6–9 s) ·
4. Articuno abre as asas (9–13 s) · 5. O convite (13–16 s); na luta, a neve densa fica além do
precipício e a fita do sul volta a bater frouxa: tac… tac… (texto completo no pedido da fatia).

## 2. Contexto do jogo web (somente leitura)

| Item | Web | Arquivo |
| --- | --- | --- |
| Entrada | "A Chegada da Nevasca", 40 s (`ARTIC_T`: WIND 0,5 … FLASH 15,6, OPEN 26,4, CALL 32,0, LAND 36,0, END 40,0): dia claro, vento, picos somem, nevasca, clarão e silhueta, desce em círculos, abre as asas, onda de frio congela, cristais se fincam. **Substituída** pelo roteiro do dono | `js/systems/rift-boss.js:8523` |
| Arena | raio 11 tiles (arena genérica da fenda); 4 rochas `ARTICUNO_PILLARS` [[-6,-3],[6,-3],[-5,5],[5,5]] tiles; chão que esfria e congela | `rift-boss.js:81`, `js/systems/articuno-fx.js` |
| Ataques | rajada, estilhaços, tornados, estacas, cierre-helado (fora de escopo) | `js/data/rift-bosses.js:7` |
| Tempos de intro do kit | `stormSec 1.25, freezeSec 1.85, dive0Sec 3.55, dive1Sec 7.15` | `rift-bosses.js:23` |
| Música | `music: 'rift'` (a genérica da fenda) | `rift-bosses.js:10` |

Consultado e **não** copiado: a ideia de picos sumindo e de cristais fincados existe no web, mas o
desenho, a ordem e a mecânica da fita são do roteiro do dono. No Godot antes desta fatia o 144 usava a
arena genérica (`rift_arena.gd`), raio 11 tiles, limite de movimento 9,6 tiles, 150 s, vida
`3200 + 18·t`. Conversões: 1 px de arte = 2 px de mundo (`PmdSprite.ART`); quadros em 1/60 s; tile 32 px.

### Folhas do Articuno (assets/pokemon/144) e a cauda

Idle 88×88 (4 quadros), Walk 88×88, Charge 72×96 (10 quadros iguais), Shoot 104×104. Linhas PMD
(0 baixo … 2 direita … 4 cima … 6 esquerda). Medido nos quadros (pixel opaco mais baixo à esquerda):

| Pose | Uso | Ponta da cauda (texel) | Âncora |
| --- | --- | --- | --- |
| Idle linha 3 quadro 3 (cima-direita, asas meio recolhidas) | descida; a cauda pende para baixo-esquerda, para o parceiro | (21,5; 57,5) | (43,5; 47,5) |
| Charge linha 3 (cima-direita, asas abertas para cima) | "abre as duas asas de uma vez" | (14,5; 59,5) | (36,5; 51,5) |
| Idle linha 6 quadro 3 (esquerda) | pousado: a cauda comprida em ondas sobre o gelo | (84,5; 38,5) | (43,5; 47,5) |
| Idle linha 7 quadro 3 (baixo-esquerda) | volta a cabeça para o parceiro | (69,5; 19,5) | |
| Idle linha 0 (de frente) | posição de batalha (a cauda fica atrás: "recolhe a cauda") | — | |

## 3. Tabela de tempos (fonte única: `scripts/articuno_cue.gd`)

Segundos desde a chegada (depois de 1,15 s de viagem pela fenda). Total 16,0 s.

| t (s) | Evento | Som |
| --- | --- | --- |
| 0–0,85 | plano geral: mirante, estacas, os dois picos; o parceiro entra pelo sul | brisa (loop), passos no cascalho (a cada 0,36 s) |
| 0,75 / 1,45 | a fita da entrada (estaca 0), frouxa, bate na madeira; a câmera vai ao nó (0,85–1,4) | `ribbon_tac` posicional |
| 1,9 | ela estica na horizontal e fica; as outras esticam em onda da borda leste ao centro (até ~2,65) | `ribbon_snap` (+3 estalos mais longe) |
| 1,9–2,55 | a câmera volta ao plano geral, fixa até 9 s | |
| 2,35 / 2,6 / 3,1 | rajada ao longe; o pico da esquerda some numa faixa branca; meio segundo depois, o outro | `gust_far`, vento da nevasca começa baixo |
| 3,3 | primeiros grãos: fitas de neve fina riscam a terra junto aos pés | `snow_hiss` |
| 3,5–5,4 | a nevasca entra pela direita: neve rente ao chão, flocos grandes passando diante da câmera, a neve cobre a terra | `gust`, vento da nevasca sobe, assobio |
| 4,05 / 4,95 | atrás de cada estaca a neve se divide e deixa uma faixa de terra; na rajada seguinte a faixa some | `gust` ×2 |
| 4,45 / 4,75 / 5,15 | a próxima fita (estaca 4) some, reaparece mais fraca, some de vez | |
| 5,3 | o parceiro para (perdido) | |
| 6,0 | a ponta azul aparece no nó da estaca mais próxima (parece amarrada); as ondas dela correm contra o vento | `blue_motif` |
| 6,9–7,35 / 7,6 | avança para o paredão, para, volta quase tocando o parceiro | |
| 7,75 / 8,05 / 8,35 | três passos automáticos atrás dela até o abrigo (−215, 22); a câmera acompanha | `gravel_step` ×3 |
| 8,5 | abrigo: a neve cai quase na vertical perto dele, o assobio quase some, o vento abaixa | |
| 8,75–9,9 | o rastro de cristais se ergue (a ponta primeiro), depois um caminho comprido até a metade norte; 9,25 o parceiro levanta a cabeça | `crystal_rise` |
| 9,05–10,35 | a câmera sobe com a curva até a silhueta | |
| 9,85 | entre duas cortinas, num vão escuro e frio, a silhueta do Articuno desce (Idle 3/3) com luz de contorno | |
| 10,25–11,6 | a cor corre de forma contínua da ponta da cauda do sprite até a crista | |
| 10,3–10,95 | os cristais chegam, giram em volta do corpo, cada vez mais perto, e se apagam | |
| 11,75 | abre as asas de uma vez (Charge 3): golpe seco de ar, tremor, frentes de neve para os dois lados, 26 lascas de gelo | `wing_burst`, `shard_ricochet`/`shard_stick` em cada toque |
| 11,8–12,0 | o ar limpa: os dois picos voltam; por um segundo o mirante inteiro (plano geral) | |
| 11,9–12,6 | a neve varrida revela a placa azul de gelo no centro, com o caminho e as lajes visíveis por baixo | `freeze` |
| 12,15 | o chamado, diante dos picos | `articuno_cry` |
| 12,85–13,4 | desce para a borda norte, virando de cima-direita para a esquerda (linhas 3→4→5→6) | `land` |
| 14,0 | o parceiro sai do abrigo e dá um passo: toque no gelo (bem diferente do cascalho) | `ice_step` |
| 14,35 | o Articuno volta a cabeça para ele (linha 7) | `ice_creak` |
| 14,85 | posição de batalha (de frente, linha 0) e avança em voo baixo até (34, −104) | |
| 14,9 / 15,0 | música / nome ARTICUNO ("O Passo das Fitas · A Fita Azul da Nevasca") | `articuno_theme` |
| 16,0 | controle, HUD e barra ARTICUNO; o chefe nasce em (34, −104) | |

Câmera por planos (retângulos de mundo que precisam caber na tela): geral → nó da estaca 0 → geral fixo
(3–6 s a câmera não se mexe: quem perde as referências é o jogador) → um pouco a oeste com o parceiro
até o abrigo → sobe com a curva → silhueta → mirante inteiro com os picos → desce até o parceiro (zoom da
partida) e termina exatamente nele. Limites da câmera suspensos na cena e devolvidos no fim.

## 4. Como ficou

### Arquivos novos
- `scripts/articuno_cue.gd` — tempos.
- `scripts/articuno_pass.gd` — a arena (nó `RiftArena`, substitui `rift_arena.gd` só para o 144): fundo
  (`articuno_sky.gdshader`: céu frio, mar de nuvens, os dois picos com paralaxe e as faixas brancas que
  os apagam; só onde o mirante é transparente), chão (`articuno_floor.gdshader`: neve que cobre em
  manchas alongadas pelo vento, ondulações azuladas, faixas de terra atrás das estacas, neve fina
  rente ao chão, varredura das asas, placa de gelo com rachaduras, reflexo e geada), montes de neve da
  borda (`drifts.png`), 12 estacas (MultiMesh) e 12 fitas vermelhas (MultiMesh,
  `articuno_flag.gdshader`: frouxa pendendo ou esticada com ondas), a fita azul, o Articuno, 26 lascas
  (struct-of-arrays, seed 147, função do tempo, um `_draw`), a cortina da nevasca
  (`articuno_storm.gdshader`, um quad do tamanho da vista, mistura alfa, sem ler a tela) e partículas GPU
  (neve fina 900, flocos grandes 46, neve vertical no abrigo 150, duas frentes 220, pouso 70, cintilas
  do gelo 60). Na luta: música, vento baixo e o tac da estaca 0 a cada 3,4 s (só na fase "fight").
- `scripts/articuno_crystals.gd` — o rastro de cristais de gelo (seção 10.1; substituiu a fita azul).
- `scripts/articuno_actor.gd` — o Articuno: só o sprite real com `articuno_body.gdshader` (silhueta na
  neve com contorno de geada; a cor chega por regiões com frente de geada; estrias de neve por cima;
  aparece por ruído). Tabela `POSES` com a ponta da cauda e a crista nas poses em que a cor chega.
- `scripts/articuno_intro.gd` — diretor (CanvasLayer 40): relógio, parceiro, Articuno, câmera, sons
  (quatro camadas de vento em loop com volumes pelo roteiro; tac/estalo posicionais), véu, frio, faixas,
  clarão e nome em letras vetoriais. Espaço/Esc/Enter pula (só debug, como nas outras).
- Shaders: `articuno_sky`, `articuno_floor`, `articuno_storm`, `articuno_flag`,
  `articuno_body` (todos `canvas_item`, GL Compatibility).
- `tools/gen_articuno_art.py` (Pillow, seed 144; reaproveita ruído e cores de `gen_moltres_art.py`) →
  `assets/arena/articuno/`: `mirante.png` (o paredão é um maciço desenhado coluna a coluna: a face olha
  para sudeste e aparece inteira na projeção oblíqua, com estratos, sulcos, liquens e pé escuro; o topo
  com rocha e cascalho; a encosta norte; a trilha; lajes em grupos com chanfro e sombra; cascalho em
  manchas; lábio de rocha na borda do vazio; penhasco só sob as bordas que olham para o sul, sumindo na
  névoa), `mirante_mask.png` (piso, laje, trilha, acúmulo), `drifts.png`, `stake.png` (madeira com
  veio, bisel, o nó vermelho enrolado com o laço, pedras no pé, sombra), `flag.png`, `peaks.png`.
- `tools/gen_articuno_audio.py` (biblioteca padrão, seed 144; peças de `gen_mew_audio.py` e
  `gen_moltres_audio.py`) → `assets/audio/articuno/` (20 efeitos + tema).
- `tools/check_articuno_intro.gd`, `tools/capture_articuno_intro.gd` (estende o capture do Mew; `--hide=`
  esconde camadas para diagnóstico).

### Arquivos alterados (edições pontuais)
- `scripts/rift_system.gd`: `ARTICUNO_DEX`, monta o Passo das Fitas, `_begin_articuno` (mesmo
  `_on_mew_intro`: o lendário nasce onde a cena o deixou).
- `scripts/run_director.gd`: `debug_articuno_rift()`.
- `scripts/dev_panel.gd`: botão **"Fenda do Articuno (entrar já)"** abaixo do do Moltres.
- `scripts/cine_kit.gd`: letras vetoriais A, I, C, U, N (as outras sem mudança).
- `scripts/stress_horde.gd`: `--garden=4` (Passo das Fitas já na luta).
- `tools/check_rift_death.gd`: `LEGEND := 145` (o 144 ganhou cena de entrada).

### Parceiro
Posto e animado pelo diretor com a árvore pausada: anda (Walk) pela trilha, para, olha a ponta azul, dá
três passos até o abrigo, levanta a cabeça, encolhe no golpe das asas, dá um passo no gelo. Conferido
com Charmander (4), Pikachu (25), Onix (95, grande; cena inteira) e Charizard (6).

## 5. Áudio

`tools/gen_articuno_audio.py`, seed 144, byte a byte reproduzível (md5 iguais ao gerar de novo em
outra pasta). Nada amostrado. Efeitos 44,1 kHz mono: `wind_breeze`, `wind_storm`, `wind_whistle`,
`snow_hiss` (loops; o diretor dosa: brisa → rajada ao longe → nevasca com assobio → no abrigo o
assobio some e o vento abaixa → as asas limpam o ar), `gust_far`, `gust`, `gravel_step`, `ribbon_tac`
(toque oco de madeira + pano), `ribbon_snap`, `blue_motif` (sinos de vidro mi–si–fá–ré#–mi, com
reverb longo), `ribbon_rise`, `articuno_cry` (voz de ave por formantes + parciais de cristal + 3 ecos
da serra), `wing_burst` (golpe seco, sem cauda), `shard_ricochet`, `shard_stick`, `freeze` (estalos,
rangido, brilho), `land`, `tail_swish`, `ice_step` (estalo limpo + ressonância de vidro, sem grão),
`ice_creak`. Música `articuno_theme.wav` (estéreo 32 kHz, 104 bpm, mi menor com segundo grau frígio e
dominante maior): 2 compassos de introdução (rufo de tímpano, sinos, chamada dos metais) + loop de 16
compassos (36,9 s): cordas em semicolcheias, pads, sinos de gelo em arpejo, tímpano, tambor grande,
chocalho, metais; caixa e trompas na parte B. Loop sem emenda (segunda volta de uma renderização dupla;
`loop_begin` 147692, `loop_end` 1329231 em `articuno_theme.json`). Buses: efeitos `Sfx`, música `Music`.

## 6. Critérios de aceite

- [x] A cena roda quando a fenda sorteia o Articuno; Mew, Moltres e os outros como antes
  (`check_mew_intro`, `check_moltres_intro`, `check_rift`, `check_rift_death` passam).
- [x] Durante a cena: árvore pausada, sem chefe, HUD escondida, tempo da arena parado (todo quadro).
- [x] Marcos conferidos na cena inteira (dex 4 e 95): fita da entrada frouxa e as outras paradas antes
  do vento; todas esticadas; os dois picos escondidos; nevasca, parceiro parado, a próxima fita sumida;
  a ponta azul perto do parceiro; parceiro no abrigo com o abrigo ativo; a fita na metade norte; cor na
  ordem cauda > peito > crista; a fita sumida e a cauda colorida depois da fusão; asas abertas com o
  mirante visível (picos de volta, nevasca < 0,3); placa de gelo e varredura; pouso de lado (linha 6);
  cabeça virada (linha 7).
- [x] **Nunca duas caudas**: em todo quadro em que a fita existe e o Articuno aparece, a ponta presa da
  fita coincide (≤ 3 px) com a ponta da cauda do quadro do sprite (59 quadros conferidos por cena).
- [x] Fim: um lendário 144 na metade norte, onde a cena o deixou; câmera de volta (`top_level` falso,
  posição zero, limites restaurados); parceiro sem inclinação; música; gelo; neve densa só além do
  precipício; a fita do sul frouxa; arena entre 140 e 150 s.
- [x] Limpeza na vitória e na derrota por tempo (cena inteira e pulada): arena, diretor, lendário,
  música, vento e o tac somem; jogador volta ao ponto da fenda; estado "playing".
- [x] Pular (debug) cai no estado final e ainda inicia a música.
- [x] Shaders `canvas_item` GL Compatibility; execuções com janela sem `ERROR`.
- [x] Save real intocado (md5 de `save.json`, `save.bak.json`, `settings.cfg` iguais antes e depois).
- [x] Arte e áudio reproduzíveis (md5 iguais ao gerar de novo em outra pasta).
- [ ] F5 pelo dono, **com som** (não pude ouvir nada).

## 7. Medições (seção 1.6)

i7-13620H + RTX 3050 Laptop, NVIDIA/Linux, `__GL_SYNC_TO_VBLANK=0 --disable-vsync --fixed-fps 60`.
Outra sessão do Claude trabalhava no projeto ao mesmo tempo (rodando checks); cada caso rodou 2×.

### Cena e luta (`capture_*_intro.gd --bench=1 --fight=10`, janela 1920×1080, sem horda)

| Caso | avg | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| cena do Articuno, 1ª versão r1 / r2 | 4,22 / 4,25 | 4,96 / 5,00 | 6,50 / 6,51 | 6,9 | 92 | 577 |
| luta no Passo das Fitas, 1ª versão r1 / r2 | 5,08 / 5,15 | 6,42 / 6,90 | 10,15 / 9,82 | 13,8 / 14,9 | 200 | 602 |
| cena do Articuno, final r1 / r2 | 3,35 / 3,37 | 4,19 / 4,09 | 6,40 / 6,51 | 7,3 | 92 | 577 |
| luta no Passo das Fitas, final r1 / r2 | 4,13 / 3,92 | 6,55 / 6,52 | 9,69 / 10,57 | 149,5 (1º quadro) / 14,0 | 200 | 602 |
| cena do Moltres, mesma rodada r1 / r2 | 2,86 / 2,69 | 4,32 | 5,40 / 5,22 | 113,6 / 5,9 | 68 | 615 |
| luta no Estádio do Moltres r1 / r2 | 3,41 / 3,30 | 5,76 / 5,94 | 9,61 / 9,71 | 122 / 126 | 174 | 655 |
| luta na arena genérica (Zapdos) r1 / r2 | 2,77 / 2,77 | 4,91 / 4,90 | 5,67 / 5,94 | 117 | 89 | 603 |

Esconder camadas na luta (`--hide=`) mostrou que o chão custava ~1,4 ms a 1080p (vários fbm por pixel em
todo o mirante). Depois: o gelo só é calculado perto da placa, a neve só onde ainda pode haver neve
(a varredura e o gelo zeram o resto), o laço das estacas só enquanto há faixa atrás delas, e a cortina
da nevasca sai cedo fora do precipício na luta: −1,1 ms na luta e −0,9 ms na cena. Resta ~+1,2 ms de
média sobre a arena genérica (+0,7 sobre o Moltres); p99 igual ao do Moltres. O pico do primeiro quadro
da luta é o mesmo pré-existente das outras arenas (primeiro tiro do lendário / compilação de shader).

### Horda de 1000 (`stress_horde.tscn -- --count=1000 --fire=1 --horde=1 --garden=N`, janela 1280×720)

| Caso | avg | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| arena genérica (`garden=2`) r1 / r2 | 10,39 / 10,00 | 16,29 / 15,65 | 19,17 / 18,71 | 27,9 / 27,3 | 218 | 1334 |
| Passo das Fitas (`garden=4`) r1 / r2 | 10,65 / 10,66 | 16,32 / 16,42 | 19,40 / 18,91 | 27,0 / 27,8 | 268 | 1357 |

Mortes 8245 e nível 29 iguais em todas (determinístico). +0,3–0,6 ms de média com a horda, dentro da meta.

## 8. Desvios intencionais

1. **Roteiro do dono no lugar do web** (outra arena, outra cena, 16 s em vez de 40 s).
2. **A fita e a cauda.** A fita é um elemento próprio (malha com shader) só até a fusão: a ponta presa
   dela é, quadro a quadro, a ponta da cauda do sprite (tabela `POSES`), e na fusão a ponta livre sobe
   pela própria curva até lá e some. Assim o "trecho comprido" é uma extensão da cauda real que se
   recolhe para dentro dela; nunca há duas caudas nem cauda desenhada solta (conferido pelo check).
3. **Pose da descida.** "Descendo com a cauda pendendo na direção do parceiro" pede a vista de
   cima-direita (Idle/Charge linha 3), a única em que a cauda da folha aponta para baixo-esquerda (para
   o parceiro). Nessa vista o peito branco quase não aparece: "o peito claro" é a região do corpo
   (mais clara) que ganha cor depois da cauda; o peito branco aparece por inteiro na posição de batalha.
4. **Abrir as asas:** Idle 3/3 (asas meio recolhidas) → Charge 3 (asas para cima), mesma direção, mesma
   ponta de cauda; entra esticado (1,22 → 1) com o golpe seco e o clarão. A folha não tem quadros
   intermediários.
5. **Cauda em curva longa sobre o gelo:** é a cauda real da vista lateral (Idle linha 6, ondas
   compridas); por isso o Articuno vira no pouso (linhas 3→4→5→6, como numa andança da folha) e ganha
   sombra de contato ao longo da cauda. "Recolhe a cauda" = vira de frente (a cauda fica atrás do corpo).
6. **Posição de batalha** em (34, −104), não na borda: com a câmera no parceiro, um chefe a 270 px ao
   norte ficava atrás da barra do chefe e da HUD do topo. Ele pousa na borda norte e avança em voo baixo.
7. **Escala do Articuno** 1,28 na descida (peça principal), 1 no pouso (tamanho do chefe).
8. **Vento de leste** (as fitas vermelhas esticam para a esquerda; a nevasca entra pela direita); a
   fita azul ondula com as ondas correndo para leste e a outra ponta se perde a leste, contra o vento.
9. **Paredão como maciço em diagonal** (sudoeste → norte-noroeste): em projeção oblíqua uma parede
   norte–sul fica de perfil; com a face voltada para sudeste ela aparece inteira e protege o abrigo.
10. **Plano de abertura:** 0–0,85 s plano geral (os picos já aparecem), depois o nó da estaca em
    primeiro plano (o detalhe pedido) e de volta ao geral antes de os picos sumirem; daí a câmera fica
    fixa até 9 s (pequeno deslocamento a oeste junto com o parceiro entre 7,35 e 8,5 s).
11. **Pular a cena** só em build de debug; o check segura a oferta de nível antes de matar o chefe
    (como no Moltres).

## 9. Não verificado / fraco

- O som: não posso ouvir. Conferi duração, reprodutibilidade e o loop nos dados; timbre do chamado,
  volume relativo das camadas de vento e a música precisam do ouvido do dono.
- A neve que cobre a terra (3,5–9 s) ainda forma manchas marrons um pouco "recortadas" na transição; a
  silhueta (9,9–10,7 s) é um cinza-azulado chapado (lê como silhueta, mas sem volume); as cortinas de neve
  ao lado dela são sutis; a face do paredão tem contorno em degraus de pixel; a borda da encosta norte
  tem um trecho reto. Bons candidatos para uma revisão do dono.
- F5 pelo dono; outras GPUs; Windows; primeiro uso sem cache de shader; tela de celular real.
- Observado e não mexido (fora desta fatia): `moltres_intro.gd` chama `PmdSprite.dir_from_angle` com
  `atan2(-dy, dx)`, mas a função espera o ângulo de tela (`Vector2.angle()`, como o resto do jogo): o
  parceiro e o Moltres podem olhar para o lado vertical oposto na cena dele. E no Godot 4 o `COLOR` de
  entrada do fragment já vem multiplicado pela textura: shaders que fazem `COLOR = vec4(...) * COLOR`
  depois de ler `texture(TEXTURE, UV)` elevam a cor ao quadrado (aqui corrigido; `moltres_body.gdshader`
  faz isso e pode estar escurecendo o Moltres — não conferido).

## 10. Revisão do dono e rodada de acabamento (prevalecem sobre as seções acima onde conflitam)

### 10.1 Pedido do dono
1. **Estacas em pé de verdade**: o parceiro passava por cima delas, "como se estivessem desenhadas no
   chão". Agora cada estaca é um nó (12 peças únicas do mapa, seção 1.1) num contêiner `ArticunoPosts`
   com `y_sort_enabled`, filho do mundo (ordenação por Y junto com o parceiro, na cena e na luta; sai com
   a arena em `_exit_tree`); a origem é o pé, então o parceiro passa na frente abaixo do pé e atrás acima
   dele, coberto pelo poste. A fita vermelha é filha da sua estaca (mesma ordem; o shader passou de
   `INSTANCE_CUSTOM` para uniformes, um material por fita). **Base sólida**: `articuno_pass.push_out`
   (raio do pé 8 px); a arena não tinha obstáculos e o mapa só conhece o disco da fenda, então o
   `rift_system._keep` (que já segura o jogador e o lendário dentro da arena a cada quadro) passou a
   chamar `push_out` da arena quando ela tiver um. Duas estacas mudaram de lugar para o caminho
   automático do parceiro não as atravessar (folga mínima 28 px). Os montes de neve são baixos (o
   parceiro anda sobre eles), as lajes são planas e o paredão fica além do limite de movimento.
   O chefe é voador e é desenhado em z 1 (como em todas as fendas): bate no pé das estacas, mas fica
   sempre por cima delas na tela.
2. **Sem cauda desenhada**: a fita azul (`articuno_ribbon.gd`, `articuno_ribbon.gdshader`), a sombra
   da cauda e o pouso de lado com a cauda comprida no gelo saíram. O Articuno usa só a cauda do próprio
   sprite (desce na vista cima-direita; pousa virando de frente: linhas 3→2→1→0; olha o parceiro na
   linha 7; batalha na linha 0). O chamariz agora é o **rastro de cristais de gelo**
   (`scripts/articuno_crystals.gd`): 44 cristais em struct-of-arrays (seed 145), um `_draw` para os
   cristais (bipirâmide hexagonal facetada que gira, face clara e escura, aresta branca, contorno), um
   aditivo para o brilho e as cintilações e um para as sombras no chão. Seguem um ponto-guia com atraso
   (o rastro é o caminho dele), derivam para leste — contra o vento — e ondulam; mesmas batidas (junto
   à estaca mais próxima, ao paredão, volta quase tocando o parceiro, três passos até o abrigo, sobe pelo
   caminho comprido até o norte) e no fim giram em volta do corpo e se apagam. Sons: `crystal_lure`
   (tilintar cristalino) e `crystal_rise` no lugar de `blue_motif`/`ribbon_rise`; `tail_swish` saiu.

### 10.2 Rodada de acabamento
- Bordas retas: o penhasco agora some com transição macia só sob as bordas que olham para o sul (sem
  corte em x); o chão é opaco no quadrado todo (o fundo cobre onde a arte é transparente, sem o mapa
  aparecer por baixo); a borda leste da encosta norte tem ruído; a cortina da nevasca e o fundo seguem a
  câmera no mesmo quadro (`sync_camera`, chamado pelo diretor depois de mover a câmera). **Defeito
  achado e corrigido**: o quad da nevasca era movido para a câmera e o shader lia as coordenadas como se
  fossem da arena, então o abrigo, o vão das cortinas e o "só além do precipício" da luta estavam no
  lugar errado; agora o nó fica na origem e só o retângulo segue a vista.
- Silhueta: câmera bem mais perto (`SH_SIL`, ave ocupando ~2/3 da altura), vão escuro e frio entre duas
  cortinas brancas que escorrem, silhueta ardósia com volume pela luminância do quadro, luz de contorno
  do lado de cima, bordas que se desfazem em neve e a cor correndo continuamente da ponta da cauda à
  crista (um eixo, sem regiões recortadas). O Articuno fica acima da cortina (z 6).
- Asas: anéis de pressão (no ar e no chão), tremor, lascas maiores (1,2–2,1×) girando, faísca fria no
  ricochete (sempre dentro do mirante) e sopro de neve onde se fincam, frentes de neve mais largas e
  crista de varredura mais forte. O Articuno paira a nordeste (220, −240), sobre a borda do precipício,
  e os picos voltam inteiros atrás dele no plano geral (trocados de lugar enquanto estão escondidos:
  licença de cena, a câmera olha para nordeste).
- Neve no chão: transição larga (neve fina antes de cobrir), relevo (sombra azulada embaixo e brilho em
  cima de cada monte), sem exceção para as lajes (ficam em relevo sob a neve), nevasca menos densa na
  arena, sombra fria do paredão sobre o abrigo, mais neve vertical no abrigo.
- Paredão: arte com supersample 2×2 nas bordas, contorno menos serrilhado, contrafortes (a normal gira
  ao longo da face), saliências dos estratos onde a neve pega e recuos escuros.
- Título: entra em 14,8 s e fica 2,2 s; "ARTICUNO" inteiro de ~15,4 s a ~16,3 s (capturas em 15,6 e
  15,9 s).

### 10.3 Medições depois da revisão (mesma máquina e método da seção 7; 2× cada)

| Caso | avg | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| cena r1 / r2 | 3,59 / 3,62 | 5,76 / 5,78 | 6,67 / 6,83 | 7,4 / 7,5 | 184 | 613 |
| luta r1 / r2 | 3,93 / 3,93 | 6,79 / 6,81 | 11,62 / 11,73 | 125 / 124 (1º tiro) | 233 | 662 |
| horda 1000, arena genérica r1 / r2 | 10,32 / 10,54 | 16,05 / 16,55 | 19,20 / 20,69 | 27,6 / 29,7 | 218 | 1334 |
| horda 1000, Passo das Fitas r1 / r2 | 10,59 / 10,88 | 16,20 / 16,86 | 19,17 / 19,59 | 28,0 / 28,6 | 293 | 1393 |

Mortes 8245 e nível 29 iguais. As estacas como nós (sprite + fita com material próprio cada) somam
~+75 chamadas de desenho; o custo de quadro ficou no ruído (+0,3 ms na horda).

### 10.4 Checks
`check_articuno_intro` (4, 25, 95, 6; cena inteira com 4 e com 95) agora confere em todo quadro da
cena que a fita não existe (nó e arquivo), que as estacas estão no mundo com ordenação por Y e o mesmo
z do parceiro, que o parceiro nunca entra no pé de nenhuma estaca; os marcos dos cristais (perto do
parceiro, no alto ao norte, apagados depois da chegada) e, na luta, que o parceiro posto dentro do pé
de uma estaca é empurrado para fora. `capture_articuno_intro.gd --posts=1` salva o parceiro na frente
e atrás de uma estaca. `check_moltres_intro`, `check_mew_intro`, `check_rift`, `check_rift_death`
passam; save real intacto.

### 10.5 Ainda fraco / não verificado
- Som não ouvido (inclusive os novos tilintares).
- No plano aberto (6–9 s) os cristais são pequenos na tela; leem como brilhos frios, não como facetas.
- O paredão ainda mostra degraus nas bordas de perto (arte a 2 px por texel).
- Os picos atrás do Articuno são uma licença de cena (mudam de lugar enquanto estão escondidos).
- Nada dos itens antigos sobre a fita (seções 6 e 8, itens 2 e 5) vale mais; o resto continua.

### 10.6 Lascas fincadas (pedido do dono)
As lascas paradas tinham um disco branco chapado embaixo (parecia adesivo) e eram desenhadas em z 6, por
cima das estacas. Agora, em `articuno_pass._draw_rest_shards` (na camada do chão, `GroundFx`, abaixo
das estacas e do parceiro; continua um `_draw` para todas):
- a lasca fincada mostra só o que sai do solo (o pé cortado na linha do chão), com duas faces e contorno;
- sombra de contato curta, macia e direcional (para noroeste, oposta à luz);
- no gelo e na terra: trincas finas saindo do ponto de entrada e três lasquinhas soltas;
- na neve da borda: ninho baixo e irregular (seis montinhos achatados de tamanhos diferentes) só na
  frente do pé;
- na hora do impacto, um respingo de neve/lasquinhas em vez do anel;
- as que ricochetearam ficam deitadas no gelo, com sombra pequena, e se desfazem.
Nenhuma para no pé de uma estaca nem logo atrás dela (`_clear_of_posts`: a 46 px do pé e fora da faixa
logo ao norte do poste), então a camada do chão basta para a ordem com estacas e parceiro. Os cinco
checks passam; save intacto.
