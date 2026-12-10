# Ataques dos lendários de Kanto

## Pedido original
"Hoje [os lendários] estão apenas atirando projéteis no jogador. A ideia é que cada lendário de fenda tenha em torno de
6 ataques e cada boss de região tenha em torno de 10. Os ataques que eles podem soltar aumentam a cada fase, juntamente
com o aumento da velocidade de ataque e dano. Planejar e implementar os ataques dos lendários de Kanto. Os ataques devem
ser desafiadores e exigir reflexo e conhecimento do padrão; ter pelo menos 1 ataque que usa o cenário como mecânica;
animação bonita, fiel ao pixel art do jogo."

## Resultado visível ao jogador
- Articuno, Zapdos, Moltres e Mew (fenda): 6 ataques cada, liberados por fase (70% e 35% da vida): fase 1 = 2 ataques,
  fase 2 = +2, fase 3 = +2. Mewtwo (boss da Caverna Cerúlea): 10 ataques em 3 fases.
- Todo ataque tem **aviso** (telégrafo) legível antes de ferir; a duração do aviso encurta e o dano sobe a cada fase.
- Cada lendário tem 1 ataque que usa o cenário (pilar, cristal, haste, fenda de lava, bloco) como proteção ou como perigo.
- O tiro único atual (`mewtwo_boss.gd`) deixa de ser o único ataque: vira o "ataque de preenchimento" entre os especiais.

## Fora de escopo
Lendários de Johto/Hoenn etc. (continuam no tiro genérico), cinemáticas novas, sons novos além de reaproveitar `Sfx`
(som próprio por ataque fica para um passo de áudio), balanceamento fino pelo bot (o bot não mede ataques de chefe).

## Contexto do jogo web (js/data/rift-bosses.js; js/systems/rift-boss.js tem 14,7 mil linhas, só os ids e descrições foram portados)
Web, 5 ataques por lendário, `minPhase` 1/2/3:
- Articuno 144: rajada(1), estilhaços(1), tornados(2), estacas(2), cierre-helado(3).
- Zapdos 145: thundershock(1), drill-peck(1), thunderbolt(2), zap-cannon(2), high-voltage(3).
- Moltres 146: llamarada(1), tornado(1), fisura(2), pluma(2), incendio(3).
- Mew 151: abanico(1), astillas(2), fintas(2), anillos(2), ruptura(3).
Aqui o web é só referência de nomes e ideias: o dono pediu 6 e fidelidade visual ao Godot, então cada lendário ganha um
ataque a mais e os números são novos (abaixo). Desvio intencional.

## Números globais (data/legend_attacks.json)
- Base atual: `dmg = 18 + when/40` por tiro (rift_system `_spawn_legend`), vida `3200 + when*18`; fases multiplicam o dano
  ×1,12 (fase 2) e ×1,2 (fase 3) em `wild_enemy._legend_advance` (mantido).
- Pausa entre ataques (`rest`): fase 1 = 2,4 s, fase 2 = 1,9 s, fase 3 = 1,45 s. Aviso (`tele`): × 1,0 / 0,88 / 0,76.
- Dano de cada ataque = `power × dmg_k` do ataque (aviso longo e esquiva fácil = k alto; aviso curto = k baixo).
- Escolha: sorteio ponderado com RNG com seed, nunca o mesmo ataque duas vezes seguidas; a fase 2 favorece os novos.
- Entre especiais o tiro simples continua a cada `gap` (0,9 s → 0,8 → 0,7) só quando não há ataque em curso.

## Catálogo
Legenda: F = fase em que entra; T = aviso (s, fase 1); k = fator de dano.

### Articuno (arena `articuno_pass.gd`: 4 postes de gelo "STAKES", cristais, neve)
1. **Rajada de Neve** (F1, T 0,9, k 0,8): cone de nevasca de 50° mira o jogador e gira devagar (110°/s) por 2 s.
2. **Estilhaços de Gelo** (F1, T 0,5, k 0,5): 12 estilhaços em 360° soltos em 3 ondas, cada onda gira 15°; lacuna de 30°.
3. **Tornados de Gelo** (F2, T 1,0, k 0,6): 3 colunas de raio 44 px andam em curva; puxam quem está a menos de 90 px.
4. **Estacas** (F2, T 1,2, k 1,4): a arena em 4 setores; 3 recebem estacas (aviso, golpe), o 4º é a saída.
5. **Sopro Polar** (F3, T 1,3, k 1,2) — **CENÁRIO**: raio largo (70 px) cruza a arena. Os 4 postes de gelo **bloqueiam** o
   raio (o jogador se esconde atrás); um poste que absorve 2 sopros racha e quebra, então o abrigo some.
6. **Cierre Helado** (F3, T 0,9, k 1,0): as estacas voltam: o setor seguro fecha mais rápido, depois um anel de gelo se
   fecha do borda para o centro (brecha de 40°).

### Zapdos (arena `zapdos_stadium.gd`: 4 hastes `RODS`, sulcos do circuito, laje `PLAT_R`)
1. **Choque do Trovão** (F1, T 1,0, k 0,7): 7 linhas de aviso em leque a partir do Zapdos; raios saem por elas.
2. **Bico Broca** (F1, T 0,8, k 1,3): marca o jogador, avisa a linha e investe em linha reta (voo 0,35 s); sombra no chão.
3. **Trovoada** (F2, T 0,9, k 0,9): 5 círculos de sombra caem em sequência perto do jogador (raio 52 px).
4. **Canhão Zap** (F2, T 1,1, k 1,1): 2 bolas grandes (raio 20) perseguem lento por 3 s e explodem em onda curta.
5. **Para-raios** (F3, T 1,0, k 1,0) — **CENÁRIO**: 2 das 4 hastes acendem e ligam um arco entre si (faixa de 36 px). Quem
   está atravessando o arco é ferido; a haste acesa também atrai o raio seguinte, então ficar perto dela é pior.
6. **Alta Voltagem** (F3, T 1,3, k 1,1): os sulcos do circuito se carregam e eletrificam em anéis; só a laje entre sulcos
   é segura (3 anéis em sequência, o anel seguro muda).

### Moltres (arena `moltres_stadium.gd`: crateras, fendas de lava, pontes)
1. **Chamarada** (F1, T 1,0, k 0,7): 3 linhas de fogo saem em leque (±12°).
2. **Tornado de Fogo** (F1, T 1,2, k 0,8): um tornado (raio 54) cruza a cratera e puxa quem entra; só uma investida sai.
3. **Fissura** (F2, T 1,3, k 1,3) — **CENÁRIO**: as fendas de lava acendem do fosso ao centro; o chão aberto entre as
   fendas aguenta (4 fendas, janela de 0,6 s).
4. **Pluma Ígnea** (F2, T 0,8, k 0,7): 2 plumas em curva deixam rastro que queima 3 s (zona).
5. **Incêndio** (F3, T 1,4, k 1,0): o setor do jogador acende; depois o centro; a saída é uma ponte ou outro setor.
6. **Chuva de Brasas** (F3, T 0,9, k 0,6): 14 brasas em arco, cada uma deixa uma poça pequena (raio 24, 2 s).

### Mew (arena `mew_garden.gd`: pilares de pedra, cristais)
1. **Leque Psíquico** (F1, T 0,9, k 0,6): círculo rosa e 5 linhas estreitas em leque; raios após 0,6 s de mira.
2. **Esferas Gêmeas** (F1, T 0,6, k 0,5): 2 esferas orbitam o jogador e disparam em seguida (reflexo curto).
3. **Estilhaços Telecinéticos** (F2, T 1,0, k 0,8): 3 cristais marcam a linha e disparam; um pilar de pedra **quebra o
   tiro** (proteção).
4. **Fintas** (F2, T 1,1, k 1,3): 3 cópias; só a verdadeira tem sombra nítida e avisa o círculo da investida.
5. **Onda de Anéis** (F3, T 1,0, k 0,9): 3 ondas com uma abertura cada, a abertura muda de lugar a cada onda.
6. **Ruptura do Início** (F3, T 1,6, k 1,6) — **CENÁRIO**: sobe ao centro; o chão se levanta; uma onda cruza a arena e
   só um bloco ou cristal grande a corta; depois de absorver, o bloco quebra.

### Mewtwo (boss da região, Caverna Cerúlea; mundo aberto, sem arena própria)
Fases por vida: 70% e 35% (`finale`, mesmo mecanismo de `legend_phase`). 10 ataques:
F1: 1 Bola Sombra (tiro mirado ×3, k 0,6) · 2 Psíquico (círculos sob o jogador, T 0,9, k 0,9) · 3 Barreira (cria um
muro de cristal curto; **cenário criado pelo chefe**: o muro bloqueia os tiros dele e do jogador, T 0,8)
F2: 4 Onda Mental (anel com abertura) · 5 Raio Confuso (feixe fino que varre, só dano) ·
6 Telecinese (arremessa 3 pedras do chão do local, T 1,0, k 1,0) · 7 Clones (2 clones atiram, só 1 real)
F3: 8 Pulso Psíquico (anel duplo, abertura gira) · 9 Aura Quebra-Chão (setores que explodem, cenário do local) ·
10 Tempestade Mental (chuva de círculos densa, T 1,5, k 1,5, só abaixo de 20% de vida).
Mewtwo é implementado por último (fatia M5), pois o chão do local varia (cavernas, mapa aberto).

## Arquitetura (regras 1.x do CLAUDE.md)
- **Não são massa**: no máximo ~20 perigos por vez (linhas, círculos, zonas, cones). Um nó `LegendAttacks` por luta, com
  arrays tipados paralelos (tipo, posição, direção, raio, tempo, aviso, dano, flags), pool fixo (64), um
  `_physics_process`, um `_draw` (e shader `legend_hazard.gdshader` para aviso pulsante e golpe). Os tiros em quantidade
  (estilhaços, brasas, raios) reutilizam `EnemyShots` (lote, já existente).
- **Cérebro por lendário** = `legend_brain.gd` (substitui o uso do `mewtwo_boss.gd` nos lendários): lê
  `data/legend_attacks.json` (ataques, fase, aviso, k, peso, recarga) carregado uma vez em estruturas tipadas; escolhe com
  RNG seed; executa o roteiro do ataque (`_run_<id>`: poucos passos com tempo) usando as primitivas de `LegendAttacks`.
- **Cenário**: cada arena expõe `hazard_blockers() -> Array` (posição e raio dos postes/cristais/pilares/hastes) e o
  `LegendAttacks` consulta uma lista pré-alocada; nada de raycast por perigo.
- Movimento do chefe durante o ataque: pára no aviso (`legend_lock`-like), volta a andar depois.
- Visual (cor, aviso, golpe, partículas de cada ataque): subagente Opus 5.5, esforço médio, pixel art (retícula grossa,
  paleta do tipo, sem gradientes suaves nem blur; `PX = 2`), shaders GL Compatibility.

## Fatias
- **L0** Framework: `LegendAttacks` (primitivas: linha, círculo, cone, zona, anel com abertura, tiro), `legend_brain.gd`,
  `data/legend_attacks.json`, ligação em `rift_system._spawn_legend` e `note_phase`, check `check_legend_attacks`.
- **L1** Articuno (6 ataques + cenário Sopro Polar). **L2** Zapdos. **L3** Moltres. **L4** Mew. **L5** Mewtwo.
Cada fatia só começa depois da anterior cumprir os critérios. Estresse (`--fixed-fps 60`) ao fim de L0 e de L5.

## Critérios de aceite
1. Cada lendário tem exatamente 6 ataques em `data/legend_attacks.json`; Mewtwo 10; fase 1 libera 2, fase 2 4, fase 3 6.
2. Todo ataque mostra aviso ≥ 0,45 s antes de ferir; o dano só acontece depois do aviso (check).
3. Aviso e recarga encurtam, dano sobe por fase (check numérico por fase).
4. Cada lendário tem 1 ataque de cenário que muda onde o jogador está seguro (check: com e sem bloqueio, o dano difere).
5. Nenhum ataque fere fora do desenho (geometria do golpe = a do aviso).
6. Cenas com `--fixed-fps 60` sem queda perceptível (meta CLAUDE.md 1.6) com 1 chefe + 20 perigos.
7. Capturas de cada ataque em `docs/` conferidas.

## Registro
- **L0–L5 (lógica)**: `legend_hazards.gd` (perigos), `legend_brain.gd` (cérebro por fase), `data/legend_attacks.json`
  (Articuno, Zapdos, Moltres, Mew com 6 ataques e Mewtwo com 10), `hazard_blockers()`/`hazard_points()` nas arenas de
  Articuno, Zapdos e Mew. Mewtwo: sem arena, fases pela vida (70 %/35 %), centro = jogador; `run_director` troca o
  `mewtwo_boss.gd` pelo cérebro novo. Desvio documentado: Mewtwo tem Barreira como cenário criado pelo chefe.
- Checks: `check_legend_attacks` (unitário: ciclo aviso→golpe, bloqueadores, 6/10 ataques, 2/4/6 e 3/7/10 por fase, nada fere
  no aviso) e `check_legend_fight -- <dex>` (luta real, só ataques da fase, todos saem na fase 3). Bug achado pelo agente visual:
  `set_arena` com parâmetro de mesmo nome do campo (centro ficava em 0,0); corrigido.
- Visual: Articuno pronto (docs/legend-attacks/articuno-*.png); Zapdos, Moltres e Mew em andamento; Mewtwo depois.
- Visual do Mewtwo: família própria `shaders/legend_mewtwo.gdshader` (família 4 em `legend_hazard_art.gd`), paleta
  roxa/lilás/azul-cristal com tinta quase preta; as peças comuns do Mew e do Mewtwo (faixa psíquica em grãos, cristal,
  prisma, cristal temporário) foram para `shaders/legend_psy_common.gdshaderinc`, cada um com a sua paleta (os cristais
  da Barreira saem na cor do Mewtwo). Capturas: `capture_legend_attacks.gd -- --dex=150` (run da Caverna Cerúlea, horda,
  fenda e elite paradas, `RunDirector._spawn_mewtwo(false)`) em docs/legend-attacks/mewtwo-*.png. Custo (RTX 3050 laptop,
  1920×1080, `--fixed-fps 60`, vsync desligado, 2 execuções): Δ de quadro visível − escondido ≤ +0,20 ms (Quebra-Chão
  +0,19/+0,20, Tempestade +0,02/+0,03, os dois juntos +0,18/+0,17); `_draw` médio 20–35 µs.
