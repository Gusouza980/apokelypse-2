# Plano: Moltres — A Última Volta da Chama (entrada e arena do Moltres na fenda)

- Data: 2026-12-04
- Pedido original: criar a **cinemática de entrada** e a **arena** do chefe de fenda Moltres (dex 146),
  com sons e música gerados por nós, "muito bonito e épico", aproveitando o Godot (shaders,
  partículas, luz, paralaxe, squash/stretch, easing), sem copiar o desenho do web. O roteiro do dono é
  a fonte da verdade. **Revisão do dono no meio da fatia** ("ele simplesmente é plotado na tela"): o
  surgimento vira uma erupção com a silhueta aparecendo dentro do fogo e as asas abrindo com força
  (seção 3.1); essa direção prevalece sobre o roteiro original onde conflita.
- Resultado visível ao jogador: quando a fenda sorteia o Moltres, a viagem termina no **Estádio das
  Cinzas**, um estádio de montanha ao entardecer sobre um mar de nuvens. A última brasa da tocha de
  revezamento dá a volta na pista, as bandeirolas se erguem atrás dela, uma arquibancada vazia
  aplaude, a brasa sobe a escadaria e cai na pira; a chama vira erupção, a silhueta do Moltres aparece
  dentro do fogo, ele abre as asas e dispersa as chamas, a batida varre a cinza e revela o mosaico de
  uma ave de fogo que ocupa o campo inteiro, com o parceiro no peito da figura. Moltres mergulha rente
  ao mosaico, passa pelo parceiro, reacende a tocha, faz meia volta e para diante da pira: barra
  MOLTRES, música, controle de volta.
- Fora de escopo: ataques novos do Moltres (a luta usa o comportamento atual de lendário da fenda:
  `wild_enemy.gd` + `mewtwo_boss.gd` por ser de fogo); entradas de Zapdos/Articuno; slider de volume;
  Firebase/ranking/i18n (CLAUDE.md 2.4).

Regras: `CLAUDE.md` 1 (massa em lote, medir), 2.1–2.3, 3 (determinismo, sem duplicação, verificar).

## 1. Roteiro do dono (resumo)

Arena: fim de tarde num estádio de montanha; três degraus largos de arquibancada em volta da arena
circular; bandeirolas índigo desbotadas; capim entre os assentos; só o som de uma argola batendo num
mastro ao vento. Piso de terracota coberto de cinza clara, pista escura na borda. Ao norte, escadaria
curta até uma grande pira de bronze; ao sul, junto à entrada, a tocha de revezamento deitada no
primeiro degrau com um ponto vermelho na ponta. Sob a cinza, um mosaico que ocupa o campo inteiro,
guardado para a primeira batida de asas.

Entrada (15 s): 1) a brasa larga sozinha (0–3 s); 2) uma volta diante das arquibancadas vazias
(3–6 s); 3) a chama desce da pira (6–9 s) — **substituído pela erupção (3.1)**; 4) a primeira batida
de asas (9–12 s) — a batida revela o mosaico e o quadro principal; 5) o voo rasante (12–15 s).
Durante a luta: mosaico fosco, a tocha do sul continua acesa.

## 2. Contexto do jogo web (somente leitura)

| Item | Web | Arquivo |
| --- | --- | --- |
| Entrada do Moltres | "A Chama da Ilha", 33,4 s (`MOLTRES_T`: BEAT0 1,0 … FRAME 31,4, END 33,4); **substituída** pelo roteiro do dono | `js/systems/rift-boss.js:7949` |
| Arena | cratera vulcânica de basalto, lajes hexagonais, fosso de lava; raio 11 tiles (`arenaR = ts * 11`) | `js/systems/moltres-fx.js`, `rift-boss.js:8372` |
| Pilares | `MOLTRES_PILLARS` [[-6,-2],[5,-2],[-2,-6],[-2,5]] tiles | `rift-boss.js:80` |
| Ataques | llamarada, tornado, fisura, pluma, incendio (fora de escopo) | `js/data/rift-bosses.js:43` |
| Música | `G.MUSIC.rift`: 164 bpm, lá menor (genérica da fenda) | `js/data/music.js:106` |

No Godot antes desta fatia: o Moltres usava a arena genérica (`rift_arena.gd`), raio 11 tiles,
limite de movimento 9,6 tiles (`rift_system._keep`), 150 s de arena, vida `3200 + 18·t`.
Conversões: 1 px de arte = 2 px de mundo (`PmdSprite.ART`); quadros das folhas em 1/60 s; tile 32 px.

Sprite real usado (assets/pokemon/146): Idle 80×96 (4 quadros: 0 asas abertas, 1 asas erguidas,
3 asas baixas junto ao corpo), Walk 80×96, Charge 96×104 (asas estendidas na horizontal), Shoot. Não
há quadro "pousado com asas fechadas" nem "asas abrindo": a transição é feita com o quadro 3 do Idle
→ quadro 0 do Charge, escondida pelo clarão e pelo fogo da batida (desvio 4).

## 3. Tabela de tempos (fonte única: `scripts/moltres_cue.gd`)

Segundos desde a chegada ao estádio (depois de 1,15 s de viagem pela fenda). Total 15,2 s.

| t (s) | Evento | Som |
| --- | --- | --- |
| 0–2,6 | parceiro entra pelo túnel sul (passa pela tocha em ~0,7 s) até o peito do mosaico (0, 62) | vento de montanha (loop), argola (0,25) |
| 0,50 | rajada: todas as bandeirolas estalam | `gust`, `flag_snap` (estéreo) |
| 0,62–0,98 | a brasa sai do pavio e cai na pista | `ember_pluck`, `ember_bounce` |
| 0,98–1,18 | quica uma vez | `ember_bounce` |
| 1,18–4,45 | corre pela raia de dentro (r 304), uma volta inteira | `ember_run` posicional (segue a brasa: o pan dá a volta) |
| 1,9 | o vento leva 26 folhas secas para fora do estádio | `leaves` |
| (ao passar) | cada bandeirola se ergue quando a brasa passa por ela | `flag_flap` posicional em cada mastro |
| 3,0 | palmas espaçadas que crescem até a arquibancada inteira | `applause` (estéreo) |
| 4,45–5,15 | sai da pista e cruza o campo em diagonal | |
| 5,15–5,8 | 6 saltos de degrau em degrau | `ember_bounce` subindo de tom |
| 6,0 | cai na pira; as palmas cessam de uma vez | `ember_drop` |
| 6,35 | a argola de novo | `ring_clink` posicional |
| 6,45 | chama pequena pega no fundo da taça | `flame_catch` |
| 6,9–9,8 | **erupção**: jorro turbulento cresce em 5 pulsos (7,25 · 7,85 · 8,45 · 9,0 · 9,45), cada um com jorros laterais alternados e 3 bombas incandescentes em arco com rastro que caem na arquibancada/pista e deixam marca que brilha e esfria; chama transbordando a taça dos dois lados; fumaça espessa com luz por baixo; distorção de calor; tremor e luz pulsando juntos | `eruption` (rugido) + `erupt_pulse` a cada pulso + `bomb_land` a cada impacto |
| 7,5–9,8 | **silhueta** evolui o tempo todo: surge pequena e longe (0,72×), fragmentada; os pulsos a engolem e a devolvem; cresce até 1,22× e sobe; respira; agita as asas no pulso de 9,0 (quadro de asas erguidas); penacho/olhos acendem (8,1); rachaduras de brasa se espalham do peito | |
| 9,8–10,2 | **antecipação**: encolhe, o fogo é sugado para dentro; 10,2 silêncio | `suck` (corta o rugido e o vento) |
| 10,35 | **batida**: asas abertas com força, clarão, onda de choque, fogo rasgado para os lados, as duas frentes de cinza saem | `wing_burst`, `ash_sweep` |
| 10,4 | o canto, nota longa com três ecos das montanhas | `moltres_song` |
| 10,35–11,3 | ganha as cores do sprite (mesma posição, escala e quadro) | |
| 10,55–11,6 | o fogo desce a escadaria como líquido em chamas (a cauda); apaga de 12,6 a 13,7 e deixa o queimado | `tail_fire` |
| 10,9–11,7 | desce até pousar na borda da taça | |
| 11,15 | o mosaico inteiro revelado | |
| 11,4–12,5 | quadro principal: pira, Moltres, mosaico e parceiro | |
| 12,6 | salta da pira; mergulha rente ao mosaico (sombra pelo pescoço e peito) | `dive` |
| 13,25 | vira de lado e passa pelo parceiro (sobressalto do parceiro) | `flyby` |
| 13,47 | a ponta da asa cruza a tocha: o pavio reacende | `relight`, `torch_crackle` posicional (fica na luta) |
| 13,47–14,6 | meia volta pela pista (leste) e para diante da pira | |
| 14,55 / 14,65 | música / nome MOLTRES ("Estádio das Cinzas · A Última Volta da Chama") | `moltres_theme` |
| 15,2 | controle, HUD e barra MOLTRES; o chefe nasce em (0, −128) | |

Câmera por planos (retângulos de mundo que precisam caber na tela, então o enquadramento é o mesmo no
celular e no monitor): entrada junto à tocha → estádio inteiro (a volta da brasa) → escadaria → pira →
erupção (mais aberta, jorro saindo do quadro) → na batida, recua em 0,7 s até o quadro principal
enquanto as frentes varrem o campo → no rasante, fica no parceiro (zoom da partida), um pouco ao norte
enquanto o Moltres faz a volta, e termina exatamente no parceiro (sem pulo ao devolver). Os limites da
câmera da partida são suspensos na cena e devolvidos no fim. Na erupção a câmera abre até caber o
jorro com a fumaça (8,0–8,55 s) e depois se aproxima da silhueta (até 9,7 s), sem cortar o topo seco.

### 3.1 Revisão do surgimento (direção do dono)

O primeiro surgimento (chama se inclina, garras na borda, cabeça se ergue, asas abrem devagar) foi
recusado. Agora:
1. **Erupção**: `moltres_stadium.erupt_at(t)` (0 → 1) dirige tudo: a chama da pira escala até
   ~2,2 × 3,3, línguas na frente da silhueta com força que oscila, lufadas cuspidas pelo jorro,
   pedaços incandescentes (pixel art 6×6, giram e caem em arco), fumaça escura com a barriga acesa,
   distorção de calor (`moltres_heat.gdshader`, uma cópia de tela, só durante a erupção), luz laranja
   no estádio (brilho aditivo + véu laranja na tela), cinza do campo empurrada, tremor da câmera
   crescente, rugido.
2. **Silhueta**: o próprio quadro do sprite é a máscara (`moltres_body.gdshader`): miolo de carvão,
   contorno em brasa, dissolve por ruído de dentro para fora que oscila (ora se distingue, ora some),
   o alto do corpo (penacho/olhos) acende antes. Nenhum alfa simples nem pop.
3. **Clímax**: encolhe, anel de fogo converge, silêncio; na batida o quadro de asas estendidas entra
   esticado (1,32 → 1) sob o clarão, onda de choque dupla, duas frentes de fogo para os lados,
   tremor, canto; `sil` vai de 1 a 0 em ~0,9 s no mesmo quadro, mesma posição e escala: a cor chega
   sem corte. A mesma batida solta as frentes de cinza.

Montagem da sequência (0,15 s, de 6,5 a 11,75 s) conferida quadro a quadro; ver seção 7.

### 3.2 Segunda revisão (dono, sobre a montagem)

1. **Erupção** deixou de ser uma língua lisa: `moltres_flame.gdshader` ganhou `turb` (a coluna se
   torce, as bordas rasgam em lobos e o alto se solta em línguas); pulsos em estágios
   (`Cue.PULSES`, `moltres_stadium.pulse_at`); chama que transborda a taça; jorros laterais
   alternados; 15 bombas incandescentes (struct-of-arrays, seed 153, função do tempo, um `_draw`)
   com rastro, faíscas no impacto e marca no chão que brilha, esfria e fica na luta; fumaça mais
   espessa e acesa por baixo. Tremor, luz laranja e distorção seguem a mesma curva.
2. **Silhueta** nunca fica parada (tabela acima); contraste forte (miolo de carvão, só os pixels mais
   claros do alto acendem, veios finos de brasa). Câmera mais perto (`SH_SIL`).
3. **Fogo da escadaria**: as 8 chamas iguais saíram; um quad com `moltres_stairfire.gdshader`
   desenha um córrego que serpenteia com um braço que se separa, empoça nos pisos, cai brilhando pelos
   espelhos, tem crosta escura correndo, línguas que sobem, frente torta, poça arredondada no pé; apaga
   de cima para baixo em manchas e deixa o queimado com brasas. Halo nos degraus e brasas soltas.

### 3.3 A tocha (terceira revisão do dono)

A tocha parecia jogada na tela (meio no patamar da entrada, meio nos degraus, sem sombra nem
perspectiva). Agora ela repousa inteira no piso do primeiro degrau, a leste da entrada (70° do centro,
r 383, altura 14; nada dela sobre a passagem de x ±58), deitada ao longo da curva do degrau: a arte
(`tools/gen_moltres_art.py`, `torch()`) já sai na orientação da tangente, com volume cilíndrico em
faixas de luz do sol baixo do oeste, empunhadura de couro com tira enrolada, haste e anel de bronze,
taça que se abre com a boca escura virada para a entrada, sombra de contato para leste-sudeste, mancha
de fuligem e cinza sob a taça e um calço de pedra do lado do cabo. O ponto vermelho fica dentro da
boca da taça (com brilho fraco no degrau); a brasa sai dali. Reacesa, a chama nasce dentro da taça,
com turbulência leve e inclinada pelo vento, e projeta luz quente achatada no degrau. No rasante, a
câmera desce um pouco enquanto a asa cruza a tocha (para o reacender entrar no quadro) e depois volta
ao norte. O parceiro entra pelo meio da passagem e não cruza a tocha.

## 4. Como ficou

### Arquivos novos
- `scripts/moltres_cue.gd` — tempos.
- `scripts/moltres_stadium.gd` — a arena (nó `RiftArena`, substitui `rift_arena.gd` só para o 146):
  vale com paralaxe (`moltres_sky.gdshader`, só onde o estádio é transparente, com saída antecipada
  nos pixels cobertos), piso assado `stadium.png`, mosaico com cinza (`moltres_mosaic.gdshader`:
  cinza opaca com falhas de terracota que não revelam o desenho, frentes com crista, resto no
  rejunte, fosco na luta), tocha, 10 mastros e 10 bandeirolas (um MultiMesh cada; bandeirolas
  tremulam e se erguem por shader, `moltres_pennant.gdshader`), pira (fundo/frente), chamas
  procedurais (`moltres_flame.gdshader`; a cauda da escadaria é um MultiMesh de 8), brasa, 26 folhas
  (MultiMesh, atlas `mew_atlas.gdshader` reaproveitado), partículas GPU, música e crepitar da tocha.
  Esconde o `Atmosphere` da clareira enquanto existe (pólen/folhas/fachos apareceriam sobre o vale).
- `scripts/moltres_actor.gd` — o Moltres: só o sprite real (escala, squash, giro, quadro, direção) com
  `moltres_body.gdshader`; aura aditiva de fogo. Nenhuma parte do corpo desenhada.
- `scripts/moltres_intro.gd` — diretor (CanvasLayer 40): relógio, parceiro, Moltres, câmera, sons
  (posicionais com `AudioStreamPlayer2D`), véu, faixas, clarão, véu laranja e nome MOLTRES em letras
  vetoriais. Espaço/Esc/Enter pula (só debug, como no Mew).
- `scripts/cine_kit.gd` — **comum ao Mew e ao Moltres** (CLAUDE.md 3): easing, esconder HUD, carregar
  tema com loop do .json e volume da música, banco de sons, letras vetoriais (M, E, W do Mew sem
  mudança + O, L, T, R, S).
- Shaders: `moltres_sky`, `moltres_mosaic`, `moltres_pennant`, `moltres_flame`, `moltres_body`,
  `moltres_heat`, `moltres_stairfire` (todos `canvas_item`, GL Compatibility).
- `tools/gen_moltres_art.py` (Pillow, seed 146) → `assets/arena/moltres/*.png`: mosaico (tesselas de
  verdade: contorno em fileira escura que segue a figura, fileira interna, halo claro, fundo em anéis
  concêntricos com raios de sol, borda em dentes de serra; Voronoi com rejunte e chanfro), estádio
  (pintado por camadas em projeção oblíqua: penhasco, platô, pista com raias, meio-fio, três degraus
  com espelhos iluminados pelo sol do oeste, assentos cortados, capim, parapeito, escadaria, estrado de
  lajes com borda de bronze, entrada, sombras compridas dos mastros, gradação de fim de tarde), pira
  de bronze em duas metades, tocha, mastro com argola, bandeirola, folhas (carvalho, oval com cabinho,
  bordo).
- `tools/gen_moltres_audio.py` (só biblioteca padrão, seed 146; importa as peças de síntese de
  `gen_mew_audio.py`) → `assets/audio/moltres/` (25 efeitos + tema).
- `tools/check_moltres_intro.gd`, `tools/capture_moltres_intro.gd` (estende o capture do Mew).

### Arquivos alterados (cirurgicamente; cópias em diretório temporário antes de editar)
- `scripts/rift_system.gd`: `MOLTRES_DEX`, monta o estádio, `_begin_moltres`; `_on_mew_intro` agora
  usa o dex da cena (vale para os dois).
- `scripts/run_director.gd`: `debug_moltres_rift()`.
- `scripts/dev_panel.gd`: botão **"Fenda do Moltres (entrar já)"** logo abaixo do do Mew (painel 38 px
  mais alto).
- `scripts/mew_intro.gd`, `scripts/mew_garden.gd`: passam a usar `cine_kit.gd` (sem mudança de
  comportamento; quadros da cena do Mew idênticos pixel a pixel antes/depois, só o contador de FPS
  difere).
- `tools/capture_mew_intro.gd`: prefixo das linhas de medição numa variável (`_label`).
- `scripts/stress_horde.gd`: `--garden=3` (estádio do Moltres já na luta).

### Parceiro
Posto e animado pelo diretor com a árvore pausada: anda (Walk) do sul, olha a brasa durante a volta e
o Moltres no rasante (`dir_from_angle`), sobressalto quando ele passa. O rasante passa mais longe de
parceiros grandes (meia largura do quadro Idle). Conferido com Charmander (4), Pikachu (25), Onix
(95, grande) e Charizard (6, voador).

## 5. Áudio

`tools/gen_moltres_audio.py`, seed 146, byte a byte reproduzível (conferido com md5). Nada amostrado.
- Efeitos (44,1 kHz; palmas e estalo das bandeirolas em estéreo): `wind` (loop 8 s, assobio nas
  frestas), `gust`, `flag_snap`, `flag_flap`, `ring_clink` (argola, dois quiques), `ember_pluck`,
  `ember_bounce`, `ember_run` (loop), `leaves`, `applause` (palmas espaçadas → arquibancada),
  `ember_drop`, `flame_catch`, `eruption`, `erupt_pulse`, `bomb_land`, `suck`, `wing_burst`, `tail_fire`, `moltres_song` (voz por
  formantes saturada + 3 ecos cada vez mais escuros), `ash_sweep` (varredura + brilho pentatônico das
  pedras), `dive`, `flyby` (efeito Doppler), `relight`, `torch_crackle` (loop).
- Música `moltres_theme.wav` (estéreo 32 kHz, 96 bpm, ré menor cerimonial): introdução de 2 compassos
  (rufo de tímpano e chamada dos metais) + loop de 16 compassos (40 s): metais sintetizados (três
  serras com filtro que abre no ataque), ostinato de cordas, tímpanos, tambor grande, caixa de
  marcha e trompas na parte B, rufo e prato nas viradas. Loop sem emenda: segunda volta de uma
  renderização dupla (`loop_begin` 160000, `loop_end` 1440000 em `moltres_theme.json`).
- Buses existentes: efeitos no `Sfx`, música no `Music` (abaixa na pausa, some no fim da luta).
- Os sons posicionais (brasa, bandeirolas, argola, pira, tocha) usam `AudioStreamPlayer2D`: o pan dá a
  volta na arena porque o ouvinte é a câmera.

## 6. Critérios de aceite

- [x] A cena roda quando a fenda sorteia o Moltres; Mew e os outros lendários como antes
  (`check_rift.gd` 4×, `check_mew_intro.gd`, `check_mewtwo_intro.gd` passam).
- [x] Durante a cena: árvore pausada, sem chefe, HUD escondida, tempo da arena parado (conferido em
  todo quadro por `check_moltres_intro.gd`).
- [x] Marcos conferidos na cena inteira (dex 4, 95 e 6): ponto vermelho na tocha, brasa na raia,
  parceiro no peito, todas as bandeirolas erguidas na volta, brasa na pira, erupção ≥ 0,5 com a
  silhueta aparecendo (sil 1, 0 < reveal < 1), fogo sugado na antecipação, cores do sprite em 11,3 s,
  asas abertas e mosaico varrido, rasante a < 140 px do parceiro, tocha reacesa.
- [x] Fim: um lendário 146 na metade norte, câmera de volta (`top_level` falso, posição zero, limites
  da partida restaurados), parceiro sem inclinação, música, mosaico fosco, tocha acesa, arena entre
  140 e 150 s.
- [x] Limpeza na vitória e na derrota por tempo, cena inteira e pulada: estádio, diretor, lendário,
  sons e o crepitar somem; jogador volta ao ponto da fenda; estado "playing". (O check segura a oferta
  de nível do XP do chefe, que pausaria a árvore no meio da limpeza.)
- [x] Pular (debug) cai no estado final e ainda inicia a música.
- [x] Shaders `canvas_item` GL Compatibility; execuções com janela sem `ERROR`.
- [x] Save real intocado (md5 de `save.json`, `save.bak.json`, `settings.cfg` iguais antes e depois).
- [x] Arte e áudio reproduzíveis (gerados de novo em diretório temporário: md5 iguais).
- [ ] F5 pelo dono, **com som** (não pude ouvir nada).

## 7. Medições (seção 1.6)

i7-13620H + RTX 3050 Laptop, NVIDIA/Linux, `__GL_SYNC_TO_VBLANK=0 --disable-vsync --fixed-fps 60`.

### Horda de 1000 (`stress_horde.tscn -- --count=1000 --fire=1 --horde=1 --garden=N`)
Mortes 8245 e nível 29 iguais em todas as execuções (determinístico).

| Caso | avg | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| arena genérica (antes, `garden=2`) r1 | 10,86 | 17,20 | 20,01 | 27,55 | 218 | 1327 |
| arena genérica r2 | 10,98 | 17,17 | 20,22 | 29,19 | 218 | 1327 |
| estádio, 1ª versão (`garden=3`) r1 | 10,74 | 17,08 | 19,41 | 27,14 | 190 | 1357 |
| estádio, 1ª versão r2 | 10,58 | 16,52 | 19,77 | 26,73 | 190 | 1357 |
| sem arena (`garden=0`), rodada final | 10,91 | 17,29 | 20,93 | 31,40 | 189 | 1326 |
| arena genérica, rodada final r1 / r2 | 11,42 / 11,72 | 18,00 / 18,25 | 21,12 / 22,09 | 30,31 / 31,10 | 218 | 1327 |
| estádio com erupção, rodada final r1 / r2 | 11,44 / 11,72 | 17,96 / 18,46 | 21,73 / 21,47 | 30,43 / 33,24 | 190 | 1365 |

O estádio fica igual à arena genérica (máquina mais ruidosa na rodada final). Menos chamadas de
desenho porque o `Atmosphere` da clareira fica escondido no estádio.

### Cena e luta (`capture_moltres_intro.gd --bench=1 --fight=10`, janela 1920×1080, sem horda)

| Caso | avg | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| cena, 1ª versão | 2,89 | 3,43 | 5,19 | 6,14 | 43 | 583 |
| cena com erupção r1 / r2 | 3,02 / 2,92 | 5,17 / 5,15 | 6,32 / 5,88 | 9,31 / 13,50 | 45 | 592 |
| luta no estádio, antes da saída antecipada do céu | 6,18 / 4,26 | 6,20 / 6,09 | 10,47 / 11,67 | 885 / 168 | 143 | 635 |
| luta no estádio, final r1 / r2 | 4,01 / 3,67 | 6,58 / 6,47 | 11,06 / 10,30 | 139 / 137 | 143 | 635 |
| luta na arena genérica (Zapdos), mesma rodada | 3,44 / 3,30 | 5,59 / 6,00 | 6,70 / 6,73 | 132 / 139 | 89 | 596 |

Leitura:
- O céu cobria a tela inteira e calculava ruído em todo pixel; com a saída antecipada onde o estádio
  cobre, a luta caiu ~0,5 ms. Resta ~+0,4 ms de média e p99 ~11 ms a 1080p sobre a arena genérica
  (partículas GPU paradas e camadas a mais: +54 chamadas). Dentro da meta de 16,6 ms.
- O pico de ~130–880 ms nos primeiros quadros da luta aparece também na arena genérica (primeiro
  tiro do lendário / compilação de shader); anterior a esta fatia, não investigado.

### Depois da segunda revisão (erupção, silhueta, escadaria)

| Caso | avg | p95 | p99 | max | draws | nós |
| --- | --- | --- | --- | --- | --- | --- |
| cena 1080p r1 / r2 | 2,75 / 2,72 | 4,32 / 4,25 | 5,64 / 5,32 | 12,5 / 5,7 | 68 | 608 |
| luta no estádio 1080p r1 / r2 / r3 / r4 | 4,12 / 3,32 / 3,41 / 4,06 | 6,1–7,0 | 9,6–11,8 | 134–554 (1º tiro) | 173 | 647 |
| luta na arena genérica, mesma rodada | 2,92 / 3,41 | 5,37 / 5,29 | 10,60 / 6,16 | 126–129 | 88 | 596 |
| horda 1000, arena genérica r1 / r2 | 12,03 / 11,88 | 18,76 / 18,49 | 21,97 / 21,51 | 32,5 / 31,2 | 218 | 1327 |
| horda 1000, estádio r1 / r2 / r3 / r4 | 12,19 / 11,96 / 12,16 / 12,01 | 18,4–20,4 | 21,6–25,6 | 31–276 | 222 | 1377 |

Mortes 8245 e nível 29 iguais em todas. A cena ficou até mais leve que a primeira erupção (sem o
fogo da escada em 8 quads e com o céu de saída antecipada). Na luta, +~30 chamadas (bombas, marcas,
o queimado da escada) e média dentro do ruído da arena genérica; um pico isolado de 276 ms numa das
quatro execuções da horda não se repetiu.

## 8. Desvios intencionais

1. **Roteiro do dono no lugar do web** (outra arena e outra cena).
2. **Surgimento refeito pela direção do dono** (seções 3.1 e 3.2): no lugar de "a chama se inclina, agarra
   a borda com duas garras, ergue a cabeça, sobe na borda, desenrola a cauda, abre as asas devagar e
   dá uma batida", há erupção → silhueta no fogo → antecipação → asas abertas com força. O canto vem
   com a batida. A cena passou de 14,95 s para 15,2 s.
3. **Garras**: não há garras desenhadas (regra do dono); com a erupção o momento saiu.
4. **Asas abrindo**: a folha não tem quadro intermediário; o quadro 3 do Idle (asas baixas) vira o
   quadro 0 do Charge (asas estendidas) no instante da batida, escondido pelo clarão, pela onda de
   choque e pelas frentes de fogo, com o sprite entrando esticado para os lados (1,32 → 1). Alternativa,
   se o dono quiser mais: arte nova de 2–3 quadros de asas abrindo no estilo da folha.
5. **Cauda**: o sprite de frente não mostra cauda; "a cauda desenrola escadaria abaixo" virou fogo
   líquido que escorre degrau a degrau logo depois da batida (efeito de fogo, não membro).
6. **Mosaico**: o desenho é arte nova gerada por script (é o piso, não o Moltres): ave de fogo de
   emblema, cabeça de perfil para oeste. Arte em 1 texel = 1 px (as tesselas ficam finas; o resto da
   arena segue 1 texel = 2 px).
7. **Vale com paralaxe** além do penhasco (não está no roteiro): o estádio "de montanha" no alto de um
   platô sobre um mar de nuvens; o `Atmosphere` da clareira fica escondido no estádio.
8. **Escala do Moltres**: 1,22 na pira e no rasante, volta a 1 ao parar (o chefe usa 1).
9. **Ponto do chefe** em (0, −128) (metade norte, diante da pira) para caber na tela com a câmera no
   parceiro.
10. **Nome MOLTRES** no terço inferior, até ~1 s depois do controle (como o do Mew).
11. **Pular a cena** só em build de debug.
12. `check_moltres_intro.gd` segura a oferta de nível (`_offering`) antes de matar o chefe: o XP do
    lendário abriria as cartas (árvore pausada) no meio da limpeza; é só do teste.

## 9. Não verificado

- O som: não posso ouvir. Conferi durações, reprodutibilidade e o loop nos dados; volume relativo,
  timbre do canto e do rugido precisam do ouvido do dono.
- Tela de celular real: a janela não aceitou tamanho menor; como o stretch é `canvas_items` e os
  planos são retângulos de mundo, julguei reduzindo as capturas de 1080p para 844 px (brasa, quadro
  principal e nome legíveis).
- F5 pelo dono; outras GPUs; Windows; primeiro uso sem cache de shader.
- O pico pré-existente no começo das lutas de fenda.

## Revisão pixel art (2026-12-11)

### Pedido
O Estádio das Cinzas e a entrada do Moltres foram feitos no começo do projeto, quando o dono testava o poder do
Godot: chama, fumaça e brilho suaves, mosaico em resolução dobrada, sprite esticado. Pedido do dono: **manter o mesmo
roteiro de arena e a mesma animação de chegada, mas com o visual pixel art do jogo**. Referência: a Usina do Zapdos
(`docs/plans/2026-12-11-correcoes-2.md`, item 4) e os golpes de Fogo (`docs/plans/2026-12-10-fogo-pixel-art.md`).

### O que ficou igual
- `moltres_cue.gd` inteiro (nenhum tempo mudou), os sons e a música, a geometria da arena, o trajeto da brasa, as
  bandeirolas em sequência, as folhas, a erupção em pulsos, as 15 bombas (mesma seed, mesmos pontos de queda), a
  antecipação, a batida de asas, a varredura da cinza, o fogo da escadaria, o rasante, a tocha que reacende, o nome.
- Os planos de câmera (retângulos de mundo e zoom de cada plano) e o ponto onde o chefe nasce.
- A luta (a de lendário da fenda), o raio de movimento, a ligação em `rift_system.gd`. Nenhum dado, dano ou balanço.
- O Moltres continua sendo só o sprite real (`assets/pokemon/146`).

### O que mudou (só o desenho)
| Peça | Antes | Agora |
| --- | --- | --- |
| `stadium.png`, pira, tocha, mastro, bandeirola, folhas | sombreado contínuo (12 384 cores no estádio) | presos a paleta curta por `pixelize` no gerador (16 cores no estádio; 6–10 nas peças), pontilhado 2 × 2 só na beirada das faixas, alfa em tudo ou nada |
| `mosaic.png` | 576 × 576, 1 texel = 1 px, 32 mil cores, chanfro e ruído por pedra | 288 × 288, **1 texel = 2 px** como o resto; tesselas 1,5× maiores (≈3 texels + 1 de rejunte), cor chapada por pedra tirada da paleta (o degradê das penas vira mistura de pedras) |
| Vale (`moltres_sky`) | nuvens e cristas em degradê | por texel de arte, 10 tons em faixas, pontilhado na divisa, paralaxe e deriva em passos de 1 px de arte (como `zapdos_sky`) |
| Cinza do mosaico (`moltres_mosaic`) | ruído liso, frente esfumada | 3 tons chapados + terracota gasta, frente e crista com borda Bayer, fosco em 4 degraus |
| Chamas da pira, da tocha e do transbordo (`moltres_flame`) | rampa contínua + brilho somado | `fire_pixel.gdshaderinc`: grade de arte do mundo, 5 tons duros, borda Bayer, 12 poses/s |
| Fogo da escadaria (`moltres_stairfire`) | idem | idem; crosta e queimado em cor chapada, brasas de 1 pixel |
| Brilhos (`glow.png` em 14 lugares) | textura borrada somada | `moltres_light.gdshader` (novo): luz somada em 4 degraus com pontilhado Bayer na grade de arte, como `fx_glow`; ondas de choque como anel de fio cheio + rastro pontilhado |
| Luz laranja que tomava o estádio | brilho gigante + véu contínuo | só o véu de tela, em 4 degraus |
| Distorção de calor (`moltres_heat`) | lia a tela num quad (e deixava um retângulo visível em volta da pira) | **removida** (uma passada de tela a menos) |
| Partículas (17 emissores) | `smoke.png`/`spark.png`/`flame.png` filtradas, aditivas, com giro e escala contínua | pontos de 1–3 px de arte (`FireVfx.px_dot`) ou lufadas de folha (`puff.png`/`puff_big.png`, 6 quadros tocados uma vez na vida), sem filtro nem giro, mistura normal, rampa em degraus |
| Bombas, marcas, brasa, ponto vermelho da tocha, sombra | círculos e linhas antisserrilhados | blocos de arte; sombra e queimado em elipse de xadrez |
| Bandeirolas (`moltres_pennant`) | faixa de 12 segmentos dobrada por vértice | colunas da arte deslocadas em px inteiros, 10 poses/s, dobra escurece um tom |
| Folhas | giro e achatamento contínuos, filtro linear, 3× | 2× (1 texel = 1 px de arte), na grade, giro de 90° em 90°, verso mais escuro |
| Moltres (`moltres_actor`, `moltres_body`) | escala 0,72–1,22, achatamento, giro; dissolve e brasa contínuos; aura de `glow.png` | **sempre escala 1 na grade de arte**; silhueta, borda em brasa, rachaduras, troca para as cores e chama decididas por texel com a paleta do fogo; aura em degraus |
| Diretor (`moltres_intro`) | tremor contínuo, véu e clarão em fade, nome em traços vetoriais com brilho | câmera em px inteiros, tremor em px de arte (troca a cada 2 quadros), véu/clarão/luz em degraus, **nome em blocos 5 × 7** (como ZAPDOS) com subtítulo na Silkscreen |

Arquivos: `scripts/moltres_stadium.gd`, `moltres_actor.gd`, `moltres_intro.gd`; `shaders/moltres_{sky,mosaic,flame,stairfire,body,pennant}.gdshader`
(reescritos), `shaders/moltres_light.gdshader` (novo), `shaders/moltres_heat.gdshader` (apagado);
`tools/gen_moltres_art.py` (`pixelize`, mosaico em 2 px, `puff`); `assets/arena/moltres/*` (regerados + `puff.png`,
`puff_big.png`).

### Desvios desta revisão (substituem os itens 4, 6 e 8 da seção 8)
1. **Sprite sem esticar**: o Moltres não cresce mais de 0,72 a 1,22 nem volta a 1; fica em 1 o tempo todo. A silhueta
   "que cresce" virou só o quanto dela aparece; a antecipação é o corpo baixando e esquentando; a batida de asas troca
   de quadro num **quadro branco** de 2/30 s (no lugar do esticão 1,32 → 1); o agachar antes do salto desce 1–2 px de
   arte; o giro de −0,22 rad ao passar pelo parceiro saiu (a linha do sprite já vira de lado). O sobressalto do
   parceiro é só o pulinho, sem achatar.
2. **Zoom da câmera mantido**: a regra do Zapdos é câmera sempre no zoom da partida; aqui os planos (estádio inteiro,
   pira de perto) são o próprio roteiro, então ficaram. Em cada plano o mundo inteiro é ampliado junto (não há pixels
   de tamanhos diferentes no mesmo quadro), mas o pixel de arte muda de tamanho entre planos. **Decisão do dono**: se
   preferir o padrão do Zapdos (só panorâmica), a cena precisa ser recoreografada.
3. **Sem distorção de calor** e sem a luz gigante somada da erupção.
4. As lufadas e os pontos das partículas não ficam presos à grade de arte (andam em subpixel), como as `px_*` dos
   golpes de Fogo.

### Verificação
- **Capturas** (`tools/capture_moltres_intro.gd`, 1920 × 1080, `--fixed-fps 60`), todas olhadas uma a uma:
  `docs/moltres-pixel-art-entrada.png` (12 marcos da cena), `docs/moltres-pixel-art-antes-depois.png` (8 pares),
  `docs/moltres-pixel-art-comparacao.png` (ao lado do Zapdos), `docs/moltres-pixel-art-detalhe.png` (erupção e luta em
  resolução nativa).
- **Checks**: `tools/run_checks.sh moltres legend rift` → 8/8 ok, rodados numa cópia isolada (worktree do `HEAD` + só os
  arquivos do Moltres). Na árvore de trabalho, no mesmo momento, os mesmos 8 davam 6 falhas, todas por
  `articuno_sky.gdshader`/`articuno_floor.gdshader` ausentes (o Articuno estava sendo refeito em paralelo; o
  `rift_system.gd` pré-carrega os scripts dele). **Rodar de novo na árvore quando o Articuno fechar.**
- **Desempenho** (RTX 3050 Laptop, `__GL_SYNC_TO_VBLANK=0 --fixed-fps 60 --disable-vsync`, 2 rodadas alternadas,
  antes = `HEAD`, depois = `HEAD` + esta revisão):

| Caso | antes r1 / r2 | depois r1 / r2 |
| --- | --- | --- |
| cena 1080p, avg ms | 3,67 / 3,57 | 3,38 / 3,26 |
| cena, p95 ms | 5,43 / 5,04 | 4,25 / 4,17 |
| cena, draws | 95 | 62 |
| luta 1080p (5 s), avg ms | 7,82 / 7,22 | 6,64 / 6,47 |
| luta, draws | 283 | 91 |
| horda 1000 no estádio (`stress_horde --count=1000 --horde=1 --fire=1 --duration=10 --garden=3`, 720p), avg ms | 10,34 / 11,92 | 10,70 / 10,91 |
| horda, draws / nós / mortes | 218 / 1780 / 2712 | 199 / 1780 / 2712 |

  Mais leve na cena e na luta (menos chamadas: as marcas de queimado viraram uma textura cada, saiu a cópia de tela do
  calor); na horda, dentro do ruído, com nós e mortes iguais. O pico de ~270–400 ms no começo da luta (nascimento do
  chefe) é o mesmo antes e depois.
- **Não verificado**: a cena em movimento por olho humano (só quadros parados: o ritmo das poses, das bandeirolas e
  das lufadas precisa do F5 do dono); 1280 × 720 e celular; outras GPUs; o som (não mudou). O passe HD-2D do jogo
  (bloom e tilt-shift) continua amaciando as bordas da tela, como no resto do jogo. Os pedestais vermelhos na arena são
  especiais do mapa da clareira, fora do escopo (como no Zapdos).
