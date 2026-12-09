# Plano: horda variada e personalidades dos inimigos

- Data: 2026-12-02
- Estado: **aprovada** em 2026-12-02 ("Aprovar e começar"; Q1 a Q5 pela proposta). T1 a T6 concluídos. Plano encerrado (com pendências na seção 9, T6).
- Pedido original (dono): "O que acha interessante fazermos agora para que cheguemos mais perto das features
  que temos no jogo web?" Resposta dada: começar pela horda variada com personalidades, e o dono disse
  "Sim, plano da horda".
- Fonte dos números: `origin/main` do repositório web (`Gusouza980/apokelypse`, commit `a31cc598`), lido com
  `gh api`, porque o clone local em `/home/gustavo/Work/personal/apokelypse` está 9 commits atrás
  (ver a memória "web local pode estar defasado"). Os arquivos desta fatia (`js/data/enemies.js`,
  `js/entities/enemy.js`, `js/systems/spawner.js`, `hazards.js`, `elite.js`) não mudaram nesses 9 commits;
  `js/data/tiers.js` e `js/game.js` mudaram e foram lidos do `origin`.

## 1. Onde estamos e onde o web está

**No Godot hoje** (lido de `data/wild_easy.json`, `scripts/easy_phase.gd`, `scripts/horde_system.gd`):

- A horda tem **5 espécies fixas** (dex 10, 16, 19, 25, 41) com `hp/spd/dmg/xp` escritos à mão (`hp: 90`).
- Todo inimigo comum faz a mesma coisa: **anda atrás do jogador** e fere ao encostar. Não há investida,
  tiro, aviso no chão, escudo, invocação, explosão nem salto.
- O spawn usa **4 cantos rotativos** a 760 px (`data/balance.json` `spawn.corner_*`, "nasceu no Godot").
- Não há escala dos inimigos com o tempo (vida, dano, XP), nem marés, nem elite por teto de vivos.
- A parte técnica é boa e fica: `HordeSystem` em arrays, `HordeRender` com **um atlas e um único
  MultiMesh**, grade espacial, flow field. Os 969 Pokémon têm `Idle/Walk/Charge/Shoot` em `assets/pokemon/`
  e `data/pokedex.json` traz `types`, `hp`, `spd`, `bst`, `rarity`.

**No web** (números reais, com a origem):

| Peça | Regra | Origem |
| --- | --- | --- |
| Tramos de força | 6 tramos, entram aos 0, 70, 160, 260, 380 e 500 s; cada um filtra os Pokémon por `bst`: [180,330], [300,405], [385,465], [445,515], [495,560], [530,620] | `enemies.js:36-43` |
| Stats do tramo | `hp` 17, 32, 52, 88, 150, 250; `spd` 56, 62, 60, 70, 66, 72; `dmg` 6, 8,5, 11, 14, 22, 28; `xp` 3,5, 5, 8, 13, 24, 38 | `enemies.js:36-43` |
| Elenco da run | `cast: 10` espécies por tramo, sorteadas a cada run entre os Pokémon com `rarity < 5` (sem lendário) e sprite disponível. O tramo 0 só admite chase/charger/ranged/tank | `enemies.js:36-43, 273-277` |
| Ajuste por espécie | `hpK = clamp(baseHp/65, 0,7, 1,6)`, `spdK = clamp(0,75 + baseSpd/260, 0,75, 1,3)`, `baseHp = (hp-70)/0,45`, `baseSpd = (spd-78)/0,42`; tanque ×1,5 de vida, ×0,7 de velocidade, ×1,2 de dano, ×1,3 de XP | `enemies.js:55-56, 99-104` |
| Comportamento da espécie | `behaviorOf(p)`: bomber (lista fixa de 12 dex), beamer, zoner, fan, jumper, ranged, charger, tank, chase, decididos por **tipo e um hash por dex** (`H(dex, 11)`) | `enemies.js:60-76` |
| Escala no tempo | `scale(t)`: vida `1 + t/95`, dano `1 + t/420`, velocidade `1 + min(0,35; t/1400)`. Sobre isso: `hpK(t) = 2,4 + min(2,6; t/140)`, `dmgK(t) = 1,7 + min(0,7; t/210)`, `XP_K = 5,6`, e picos de vida de ×2,167 aos 9 min até ×8 aos 30 min | `enemies.js:297-299`, `spawner.js:28-47` |
| Sacola de spawn | cada espécie dos tramos já abertos entra na sacola com peso 10, e 3 depois de 260 s do início do tramo | `enemies.js:339-348` |
| Taxa de spawn | `(1,6 + t·0,028 + (t/60)^1,6 · 0,5) · 0,24` por segundo (já portada em `Balance.spawn_rate`) | `spawner.js:95` |
| Teto de vivos | 64 (Fácil), 96 (Normal), 128 (Difícil); chegando a 85% do teto, quem nasce vira "reforçado": vida ×1,6, dano ×1,25, XP ×1,6 | `spawner.js:20-23, 148` |
| Maré | a cada 38 a 56 s, `min(teto − vivos, round((14 + floor(t/22)) · 0,4 · spawnMul))` inimigos de um lado só, com ângulo de ±0,55 rad; não rola com chefe vivo | `spawner.js:253-262` |
| Posição de nascimento | anel logo fora da tela: `raio externo da câmera + rand(10, 70)`, ângulo sorteado; 8 tentativas para achar chão livre | `spawner.js:98-112` |

**As 11 personalidades** (cadência, alcance e números), todas em `enemy.js` salvo indicação:

| Personalidade | O que faz | Números |
| --- | --- | --- |
| chase | vai direto | |
| charger | a menos de 200 px, mira 0,55 s e investe 0,42 s a 3,4× a velocidade; descansa 1,1 s | `:762-780` |
| tank | vida ×1,5, velocidade ×0,7 | `enemies.js:99-104` |
| runner | corredor frágil (vida ×0,7, velocidade ×1,6) que mira para onde você vai estar: `lead = clamp(dist / max(60, spd), 0, 1,4)`; um por tramo, o mais rápido | `:701-707`, `enemies.js:119-121` |
| ranged | fica a 82% do alcance (190 + 6/tramo), recua se estiver a menos de 75% disso; atira a cada `2,2 − 0,15·tramo` s, dano 0,8× do tramo, projétil a 190 px/s, raio 7, vida 2,4 s | `:781-796, 1002`, `enemies.js:108-117` |
| fan | tiro em leque (3 até o tramo 1, 5 depois), dano 0,7×, recarga `3,2 − 0,15·tramo`; no jogo todo: 1 tiro até 4 min, 2 até 8 min, depois o leque cheio; **no Fácil fica em 1** | `:1031-1035`, `enemies.js:155-160` |
| beamer | rayo: aviso de **1,0 s** em faixa 360 × 22 px no chão, dano 1,05× do tiro, alcance 260 | `:1036-1041` |
| zoner | de 1 a 3 círculos de raio 44 px sobre você (aviso 1,2 s), dano 0,95×, recarga `4,6 − 0,2·tramo`; 1 círculo até o tramo 1, 2 até o 3, 3 depois | `:1042-1050` |
| jumper | a menos de 250 px, agacha 0,45 s, salta 0,6 s e cai onde você estava; aviso no chão de raio 50 px e 1,05 s, dano 1,2×; recarga de 5 a 7 s | `:718-725, 1115-1122` |
| bomber | a menos de `r + r do jogador + 26` px, acende o pavio por 1,0 s e explode em círculo de raio 62 px, dano 1,4×; vida ×0,8, velocidade ×1,25 | `:710-717, 1110-1114` |
| shielder | a cada 6 s, escudo de 35% da vida máxima por 8 s nos 6 mais próximos dentro de 160 px | `:718-721, 1078-1090` |
| summoner | a cada 7 s chama 2 crias (vida 0,35×, velocidade 1,1×, dano 0,6×, XP 0,25×), no máximo 4 vivas por invocador | `:1091-1109` |
| healer | cura 7% (× no máximo 2,5) a cada 3,5 s em 150 px. **O web desligou os curandeiros por ora** (`NO_HEAL = true`, `enemies.js:151`): fora desta fatia | `:1057-1077` |

Avisos no chão (`hazards.js`): `zone` (círculo) e `beam` (faixa) enchem até o tempo do aviso, piscam no fim
(k > 0,75), e então ferem quem está dentro. Detonam com anel e partículas.

**Papéis extras** (`spawner.js:44-46, 196-216`): depois de 120 s, 3% dos plain ganham papel de apoio (peso
× `supportMul`: **0,6 no Fácil**) e 3% de corredor ou bomba; tetos vivos: curandeiro 2, escudo 2, invocador 2,
corredor 4, bomba 3. O elenco já estampa 1 apoio por tramo (2 no Difícil) e 1 corredor.

**Campeões** (`spawner.js:44, 169-174`): 3,5% dos spawns, a partir de 120 s, no máximo 3 vivos (escudo, estala,
presteza, tipo reforçado, golpe puro; o de cura está desligado).

## 2. Resultado visível ao jogador

Ao fim da fatia:

- Cada partida traz **inimigos diferentes**: a cada minuto entram espécies maiores (tramo a tramo), e a horda
  fica mais forte com o tempo, como no web.
- Os inimigos **fazem coisas**: uns investem depois de se agachar, outros explodem, saltam, atiram, lançam
  raios e círculos que **avisam no chão** antes de ferir. O jogador aprende a ler o chão.
- Aparecem escudeiros e invocadores, marés de uma direção só e inimigos reforçados quando o campo enche.
- Tudo isso com a horda ainda em lote (1000 inimigos, 60 FPS) e cada aviso no chão desenhado em lote.

## 3. Fora de escopo (decisão do dono para entrar depois)

Curandeiros (desligados no web), élites com 8 afixos (`elite.js`, uma fatia própria), campeões
(tratados só como possível extra, ver T5), chefes de minuto aleatórios (`BOSS_SLOTS`; o port já tem um chefe de
minuto), tema de maré escolhido pelo jogador (`spawn-theme.js`), biomas e clima, eventos de horda
(`events.js`), shiny selvagem, cooperativo e jogadores em rede. Nenhum aviso de chão para chefes (já existem no
port à parte).

## 4. Desenho técnico (regras do CLAUDE.md)

- **Dados em JSON** (`data/enemies.json`): tramos, caps por modo, escala, números de cada personalidade, com
  `_src` apontando para o arquivo e a linha do web. Os scripts leem uma vez e convertem para arrays tipados.
- **Elenco por run em `scripts/run_cast.gd`** (RefCounted): sorteio com `Rng.spawn` (seed), `behavior_of(dex)`
  pelo hash portado (`PmdHash`), `def_for`, `bag_at(t)` e as funções de escala do tempo. Sem Dictionary no laço
  quente: o `HordeSystem` recebe o elenco já em arrays.
- **HordeSystem ganha estado de comportamento em arrays**: `kind` (personalidade), `phase`, `phase_t`, `cd`,
  `dash_dir`, `shield`, `shield_t`. Um único `_physics_process`, swap-remove e handles como hoje.
- **`HazardSystem`** (novo, em lote): zonas e faixas com aviso, uma `PackedFloat32Array` por campo, um único
  nó, desenhado num `_draw` (ou MultiMesh) com shader do preenchimento e do pisca. Serve a bomba, salto, raio e
  zoner.
- **`EnemyShots`** (novo, em lote): projéteis inimigos em arrays, colisão contra o jogador por distância ao
  quadrado, sem nó por tiro (podem passar de 50). Visual do tipo via os VFX em lote que já existem.
- **Atlas da horda por run:** hoje é montado no `_ready` a partir de 5 espécies. Com 60 (6 × 10) o atlas
  cresce; o plano mede o tamanho e o tempo de montagem (T1) e leva isso para o loading da run
  (`RunLoader`, etapa "Acordando a horda"). Se passar do limite de textura, o atlas é dividido em páginas e o
  desenho continua num draw call por página (ver risco 1).

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T1 | Elenco por run e escala | `data/enemies.json` (tramos, escala, caps), `scripts/run_cast.gd`; `HordeSystem` carrega o elenco da run (60 espécies) em vez de `wild_easy.json`; atlas montado no loading; a horda nasce por tramo e fica mais forte com o tempo; o Fácil usa `spd ×0,85`; todos ainda **perseguem** | check: mesma seed → mesmo elenco; tramos respeitam `bst`; sem lendário; `stress_horde` e o probe da run sem regressão; captura de 3 elencos diferentes |
| T2 | Avisos no chão + investida, corredor, bomba e salto | `HazardSystem` (zona e faixa, pisca, detona com anel); charger, runner, bomber, jumper, tank | check por personalidade (tempos e raios acima); captura de cada aviso; medição com 1000 inimigos |
| T3 | Distância: ranged, fan, beamer, zoner | `EnemyShots` em lote, manter 82% do alcance, leque por tempo (`fanCap`), faixa de raio e círculos de zoner; tiro do inimigo fere o jogador pela defesa do jogador | check de cadência e leque; `fan` fica em 1 no Fácil; medição com 2000 projéteis |
| T4 | Apoio: escudeiro e invocador | escudo de 35% e 8 s nos 6 mais próximos; cria de 2 com tetos; papéis estampados no elenco e sorteio de papéis (3%, depois de 120 s, tetos 2/2/4/3); `supportMul` 0,6 no Fácil | check de escudo (absorve antes da vida), invocador com teto de 4; captura do anel azul e do roxo |
| T5 | Marés e reforçados | maré de um lado a cada 38 a 56 s; quem nasce com ≥ 85% do teto vira reforçado (×1,6 vida, ×1,25 dano, ×1,6 XP, com contorno visível); os 3% de campeões só se o dono pedir | check do cálculo da maré; captura da maré vindo de um lado |
| T6 | Fechamento | medição completa (60 FPS com 1000 inimigos e 2000 projéteis), probe de entrada na run, suíte, balanço de 3 partidas de 15 min na horda | números no plano, `save.json` intacto |

Cada passo termina jogável (a partida abre, termina e o `RunDirector` segue igual). Uma fatia só começa
depois da anterior cumprir os critérios.

## 6. Critérios de aceite

1. Mesma seed, mesmo elenco, as mesmas mortes e a mesma contagem de nós em `stress_horde` (determinismo).
2. Os 6 tramos entram nos tempos do web e só com Pokémon do `bst` do tramo; sem lendários.
3. Cada personalidade bate com os números da seção 1 (tempo do aviso, raio, cadência, tetos), conferida por
   check automatizado.
4. Todo aviso de chão aparece **antes** do dano e some depois dele; o dano só atinge quem está dentro da forma
   no instante da detonação.
5. **Desempenho:** 60 FPS estáveis com 1000 inimigos comuns de personalidades variadas e 2000 projéteis, na
   `stress_horde` (`--fixed-fps 60`, duas rodadas), com os números antes e depois no plano.
6. O loading da run segue sem quadro acima de 100 ms (o atlas maior entra no loading, não no jogo).
7. As 84 verificações de hoje passam; `save.json` intacto.

## 7. Perguntas abertas (com a minha proposta)

- **Q1 — Spawn em anel ou cantos?** O web nasce num anel logo fora da tela; o port nasce em 4 cantos a 760 px.
  Proposta: **ir para o anel** do web em T1, porque a maré de um lado só (T5) e a cobertura de tela dependem
  disso. Em compensação muda o ritmo da partida.
- **Q2 — Dificuldades.** Proposta: implementar tudo com os **três modos** (Fácil, Normal, Difícil) já
  parametrizados, testando mais o Fácil (o que o dono usa).
- **Q3 — Campeões.** Proposta: **fora**, deixar para depois do T6 junto com as élites de afixos.
- **Q4 — Os 4 papéis de "extra" (bomba e corredor sorteados em inimigos plain)** entram no T4 ou ficam
  no T2? Proposta: no T4, junto com o sorteio de papéis, para ficar num lugar só.
- **Q5 — Atlas único grande ou páginas?** Decido pela medição do T1; se o atlas de 60 espécies passar de
  4096 px de altura, uso páginas.

## 8. Riscos

1. **Memória e tempo do atlas:** 60 espécies × 2 folhas (Idle e Walk) em 8 direções. Mitigação: medir no T1;
   montar no loading; se necessário, só as espécies dos tramos próximos (preparar o tramo seguinte 60 s antes,
   como o web faz com `upcomingDex`).
2. **Visibilidade dos avisos com 1000 inimigos:** zonas e faixas somem na bagunça. Mitigação: cor pelo tipo do
   atacante, pisca no fim, borda tracejada como no web; olhar nas capturas.
3. **Balanço:** somar as escalas do web (`hpK`, `dmgK`, picos de vida) pode deixar a partida dura demais ou
   fácil demais com o dano do jogador do port. Mitigação: números do web entram primeiro e o ajuste só com
   desvio documentado.
4. **Projéteis do inimigo no Fácil:** `fan` fica em 1 e a velocidade do tiro vem de `Tiers.shotSpdMul`
   (1 sem perk): conferir que o Fácil não fica tedioso.

## 9. Registro

- **Análise (2026-12-02):** leitura de `enemies.js`, `enemy.js`, `spawner.js`, `hazards.js`, `elite.js`,
  `tiers.js` e `game.js` do `origin/main` e dos arquivos do port acima. Nada implementado.
- **T1 (2026-12-02), elenco por run e escala.** Novos: `data/enemies.json`, `scripts/run_cast.gd` (`RunCast`),
  `tools/check_run_cast_t1.gd`. `HordeSystem` ganhou `set_cast(cast)`, `run_cast` e `spawn(sid, at, hp_mul,
  dmg_mul, spd_mul)`; `HordeRender.rebuild_atlas()`; o `RunLoader` sorteia o elenco e monta o atlas (etapa
  "Sorteando a horda"); `EasyPhase` sorteia a espécie na sacola do tempo e aplica a escala; spawn em **anel**
  (Q1), com `spawn.ring_margin_*` em `data/balance.json` no lugar de `corner_*`. Decisões e fatos:
  - **Região:** o web filtra os inimigos pela geração da região (Kanto = 1), então o elenco é só de Kanto, não de
    todas as gerações como a seção 1 deste plano dizia. Por isso o elenco tem **57** espécies, não 60: o tramo 5
    (bst 530 a 620) só tem 7 não lendários em Kanto. Os intervalos de bst dos tramos se sobrepõem: a mesma
    espécie pode estar em dois tramos (como no web), com stats do tramo de cada um.
  - **Elenco fixo de teste:** `wild_easy.json` continua sendo o elenco de qualquer cena que não passe pelo
    `RunLoader` (checks e `stress_horde`), para essas medições não dependerem do sorteio.
  - **Atlas:** 57 espécies deram 2048 × 4200 a 5100 px (passava de 4096 de altura). `ATLAS_WIDTH` foi para 4096:
    pior de 12 elencos = **4096 × 2890** (47 MB de GPU), sem passar do limite, então não precisou de páginas (Q5).
    Sortear (≈ 17 ms) e montar o atlas (≈ 100 a 130 ms) passam por um quadro do loading.
  - **Ritmo da partida muda de propósito**, porque os números do web entram como estão: vida do inimigo cresce
    de ×2,4 (início) para ≈ ×19 aos 5 min (e até ×8 de pico aos 30 min), o XP por abate passou de 4 para
    `xp do tramo × 5,6` (≈ 20 no tramo 0, igual ao web), e a vida inicial dos inimigos comuns é menor que os
    90 antigos. Vale uma partida de teste do dono para ajustar o balanço (risco 3 da seção 8).
  - **Não portado ainda:** papéis de apoio, corredor, bomba extra e campeões (T4); marés e reforçados (T5);
    todo inimigo ainda **persegue** (T2 e T3). Os 11 comportamentos já são calculados por `RunCast.behavior_of`
    (só o tramo 0 usa, para filtrar `chase/charger/ranged/tank`), prontos para o T2.
  Medições (`stress_horde`, `--fixed-fps 60`, 1000 inimigos, `--dex=4`, mesma seed, 2 rodadas cada):
  elenco fixo (`--cast=0`): 9,9 a 10,0 ms/quadro, p95 15,2 a 15,6, `nodes=1188 draws=194 kills=8245`, **idêntico**
  ao de antes do T1; elenco da run (`--cast=1`, 57 espécies, `stress_horde` novo argumento): **8,35 a 8,39 ms**,
  p95 15,2 a 15,3, `nodes=922 draws=148 kills=5872`, determinístico. Sem regressão. Probe de entrada na run:
  loading 1,2 s, pior quadro do loading 211 ms (era 170 ms), primeiro quadro 16,6 ms, 0 quadros acima de 20 ms
  em 25 s. Suíte: 85 verificações passam (a nova `check_run_cast_t1` e a `check_horde`, que trocou as chaves
  `corner_*` pelas do anel); `save.json` intacto. Captura de tela com o elenco da run (`--shot`): espécies de
  Kanto variadas, com os sprites certos no atlas novo.
- **T2 (2026-12-03), avisos no chão e investida, bomba e salto.** Novos: `scripts/hazard_system.gd`
  (`HazardSystem`, filho do `HordeSystem`, nó "Perigos"), `tools/check_behaviors_t2.gd`; `data/enemies.json`
  ganhou a seção `behaviors` (com origem) e o `RunCast` a expõe. No `HordeSystem`: personalidade por espécie
  (`species_kind`), estado por inimigo em arrays (`phase`, `phase_t`, `skill_cd`, `ai_a`, `ai_b`, `lift`),
  `_special()` chamado só de quem tem personalidade, e `_atk_dt()` (o Encharcado atrasa os ataques, antes
  repetido na linha do toque). `HordeRender` ergue o sprite do saltador (`lift`). Números conferidos pelo
  check: **charger** mira 0,55 s parado (sem andar), investe 0,42 s a 3,4× a velocidade e descansa 1,1 s, só a
  menos de 200 px; **bomber** acende o pavio ao encostar (`raio do corpo + 12 + 26` px), aviso de 62 px por
  1,0 s, dano ×1,4, e morre no fim (com XP e loot de abate); **jumper** a cada 5 a 7 s (1 a 4 s no primeiro),
  a menos de 250 px: agacha 0,45 s, voa 0,6 s, cai no ponto onde o jogador estava (erro < 2 px), aviso de 50 px
  por 1,05 s na cor do tipo, dano ×1,2. O aviso enche, pisca no último quarto, detona com faíscas e anel, e fere
  mesmo com o jogador em recuperação (como `pl.invuln = 0` no web).
  - **Desvios do plano:** (1) o **corredor** (runner) ficou para o T4, onde ele passa a existir (só nasce do
    papel estampado no elenco); (2) a **faixa** (beam) do `HazardSystem` entra no T3, com o raio, para não haver
    código sem uso; (3) o tank é só de stats (vida ×1,5, velocidade ×0,7), já no T1.
  - **Desempenho** (`stress_horde`, 1000 inimigos, `--fixed-fps 60`, `--dex=4`): elenco fixo (`--cast=0`) segue
    idêntico (`kills=8245`, 194 desenhos, +1 nó pelo "Perigos"). Elenco da run (`--cast=1`, agora com
    bombas, saltos e investidas): 10,9 a 11,0 ms por quadro, p95 17,1 a 17,5, p99 21,2 a 21,7,
    `kills=7925 level=90`, determinístico (antes do T2: 8,4 ms; a diferença vem de a partida simulada mudar, com
    mais abates e mais níveis, não do código novo: com o desenho dos avisos desligado a média é a mesma, 10,9 a
    11,1 ms). Avisos simultâneos no estresse: **pico 14, média 2,5**; o desenho custa +37 chamadas (232 contra
    195) e nenhum tempo mensurável. Probe de entrada na run: 0 quadros acima de 20 ms em 20 s (pior 18,0 a 18,1).
  - Captura de tela (bombas e saltadores perto do jogador): círculos laranja com borda tracejada, pavio piscando e
    explosão com faíscas.
- **T3 (2026-12-03), ataques à distância.** Novos: `scripts/enemy_shots.gd` (`EnemyShots`, nó "Tiros"),
  `shaders/enemy_shot.gdshader`, `shaders/hazard_warning.gdshader`, `tools/check_shooters_t3.gd`. `HazardSystem`
  ganhou a faixa (`add_beam`, geometria do `inside` do web) e passou a desenhar **num único MultiMesh** com o shader
  (zona enchendo, anel, faixa, clarão), no lugar do `_draw`. `RunCast` calcula por espécie `shot_dmg`, `shot_cd`,
  `range`, `fan_n` e `zones` por tramo; `HordeSystem` ganhou as personalidades ranged, fan, beamer e zoner
  (`_shoot_logic`, `_fire`, `_fan_cap`). Números conferidos pelo check: mantêm **82%** do alcance e **recuam em
  linha reta** a 0,8× a velocidade se você chegar a menos de 75% disso; tiro a 190 px/s, dano pela defesa do lado
  forte do atacante; leque (fan) **1 tiro no Fácil sempre**, no Normal 1 até 4 min, 2 até 8 min e depois os 5 da
  espécie, com abertura de 0,9 rad e dano ×0,65; raio (beamer) de 360 × 22 px com aviso de 1,0 s e dano ×1,05,
  que só fere quem está na faixa (testado com uma faixa de lado e outra curta); zoner de 1 a 3 círculos de 44 px
  (aviso de 1,2 s), o primeiro sobre o jogador. A recarga inicial é sorteada de 0,3 s até a da espécie.
  - **Desempenho** (`stress_horde`, 1000 inimigos, `--fixed-fps 60`, `--dex=4`): com `_draw` os avisos e os tiros
    subiram os desenhos de 195 para 401 e a média para 12,4 a 12,7 ms; passando os tiros e os avisos para
    MultiMesh + shader os desenhos voltaram a **192 a 194** (o mesmo de antes do T2) e a média a **10,6 a 10,9 ms**
    (p95 16,6 a 17,3, p99 20,3 a 20,4), `nodes=1137 kills=7548`, determinístico em duas rodadas. Elenco fixo
    (`--cast=0`) segue com `kills=8245`. Probe de entrada na run: 0 quadros acima de 20 ms em 20 s, duas rodadas
    (pior 18,1 e 18,9 ms; uma rodada anterior, ainda com o `_draw`, teve 2 quadros de 34 ms).
  - Captura de tela com um de cada personalidade: zona roxa sob o jogador, faixa azul tracejada e tiros coloridos.
  - **Não portado ainda** (fora do T3): animação `Shoot`/`Charge` dos atiradores (a horda só tem as folhas Idle e
    Walk no atlas) e a VFX do tipo no tiro (hoje é um disco na cor do tipo com miolo branco).
- **T4 (2026-12-03), apoio, corredor e papéis.** Novos: `shaders/horde_overlay.gdshader`, `tools/check_support_t4.gd`.
  `RunCast` (agora com `mode`) estampa os papéis por tramo (`_stamp_roles`: `1 + extra` apoios, o corredor entre
  as espécies que sobram, a cria do invocador como espécie à parte), pesa os apoios na sacola (`× (1 + extra) ×
  modo`: Fácil 0,6, Difícil +1 papel) e sorteia o papel por indivíduo (`wild_role`: 3% depois de 120 s, tetos
  2/2/4/3). `HordeSystem` ganhou a personalidade por inimigo (`kind`), o escudo (`shield`, `shield_t`, absorvendo no
  `hurt`), o dono das crias (`summoner_of`, `minions`), `_cast_shields`, `_summon`, `role_counts` e o corredor
  (`_sp_lead`: mira adiantada `lead = clamp(dist / max(60, vel), 0, 1,4)`). Conferido pelo check: 1 apoio por
  tramo (2 no Difícil) e no máximo 1 corredor; pesos 10 (Normal), 6 (Fácil) e 20 (Difícil); papel por indivíduo só
  depois de 120 s, ≈ 1,5% por papel e nunca acima do teto; escudo de 35% da vida por 8 s nos 6 mais próximos
  (e não em quem está além de 160 px) que absorve antes da vida; invocador com no máximo 4 crias (vida 0,35× na
  escala do invocador) e a vaga volta quando uma cria morre; corredor com velocidade 1,6× e vida 0,7×.
  - **Desvios:** (1) o curandeiro continua fora, como no web (`NO_HEAL`): quando o sorteio dá o papel a uma espécie,
    ela ocupa a vaga e não nasce (9 espécies no tramo, não 10); (2) o invocador de papel sorteado por indivíduo usa a
    própria espécie como cria (o web usa a forma básica), para não aumentar o atlas; o invocador estampado tem a
    cria da lista do web (`summon_dex`) ou a raiz da evolução, como espécie extra no atlas (62 espécies com as
    crias, em vez de 57); (3) o alcance do invocador é 230 px fixo (o web soma 6 px por tramo); (4) a bolha do
    escudo e o marcador de apoio (losango azul do escudeiro, roxo do invocador) saem num MultiMesh à parte com
    shader: desenhar com `draw_circle` e `draw_arc` levantou os desenhos de 197 para 719 num estresse com muitos
    escudos.
  - **Desempenho** (`stress_horde`, 1000 inimigos, `--fixed-fps 60`, `--dex=4`; o `--cast=1` agora sorteia pela
    sacola do segundo 600, com os pesos reais de apoio, em vez de uniforme): `--cast=0` segue com
    `kills=8245`; `--cast=1`: 12,4 a 12,5 ms por quadro, p95 20,4 a 20,5, 197 desenhos, `nodes=1161`,
    `kills=7844`, determinístico. A máquina estava mais lenta nesta rodada (um renderer do Chrome do dono usando
    ≈ 25% de CPU: o `--cast=0` deu 12,0 ms, contra 10 a 11 antes), então o p95/p99 absolutos não são comparáveis
    com as rodadas anteriores.
  - **Pendente a investigar (T6):** o probe de entrada na run teve, em 6 de 10 rodadas com a bolha ligada, um ou
    dois quadros de 34 ms (dois quadros de 60 Hz) e 0 em 3 rodadas com a bolha desligada; nas últimas 4 rodadas só
    uma teve (aos 2,2 s, na hora do primeiro escudo). O tempo do `_fill` do overlay é ≤ 0,4 ms. Hipótese: um
    custo único do primeiro desenho do overlay ou ruído do sistema; medir de novo sem o Chrome aberto.
- **T5 (2026-12-03), marés e reforçados.** Novo: `tools/check_tide_t5.gd`. `data/balance.json` `spawn` ganhou
  `tide_*` e `packed_*` (com origem) e o `Balance` os lê. `EasyPhase`: a **maré** vem aos 50 s e depois a cada 38 a
  56 s, num lado só (ângulo base ± 0,55 rad), com `round((14 + floor(t/22)) × 0,4)` inimigos limitados pelo teto
  de vivos, e o relógio da maré para com chefe de minuto vivo; avisa "Maré de Pokémon!" no HUD por 2,2 s
  (`RunDirector.announce`). O **reforçado**: quem nasce com 85% do teto ou mais (82 de 96 vivos) vem com vida
  ×1,6, dano ×1,25 e XP ×1,6 (`FLAG_PACKED`, `HordeSystem.spawn(..., packed)`, XP no abate). Conferido: 6 inimigos na
  maré aos 0 s e 10 aos 220 s, todos dentro do arco, próxima maré entre 38 e 56 s, só 4 cabem com 92 vivos; com 81
  vivos o nascido é comum e com 82 é reforçado, com os números de vida e dano certos.
  - **Desvio de visual:** o web não desenha o reforçado (só guarda `packed`); aqui ele ganha um **contorno dourado**
    de 1 px de arte no shader da horda (`horde_sheet.gdshader`, sinalizado pelo alfa da instância, 4 leituras de
    textura só dos reforçados), para o jogador ler "este é mais forte". Captura de tela conferida (reforçados
    alternados com comuns). Os campeões ficaram de fora (Q3).
  - **Desempenho:** `stress_horde` com 1000 inimigos, `--cast=0`: 11,1 ms, `kills=8245` (idêntico); `--cast=1`: 11,9 ms,
    197 desenhos. Probe de 60 s (com a primeira maré aos 50 s): 0 a 1 quadro acima de 30 ms por rodada, o 34 ms
    isolado do T4 (aos ~4 s), nenhum depois da maré.
- **T6 (2026-12-03), fechamento.** Novos: `tools/sim_run.gd` (partida simulada), `--cast=1` no `tools/bench_shots.gd`.
  - **O 34 ms do probe foi vsync, não código.** Rodando a entrada na run com `--disable-vsync` (6 rodadas de 25 s,
    ≈ 700 quadros por segundo no começo), o pior quadro foi **8,2 a 14,4 ms** e nenhum passou de 25 ms. Com vsync, os
    34 ms são exatamente dois quadros de 60 Hz: um vblank perdido (o Chrome do dono estava usando ≈ 25% de CPU e a
    GPU). Nenhuma personalidade tinha agido nos primeiros 25 s (instrumentei as chamadas e nada disparou), então
    também não é a bolha nem o apoio. Fica como ruído da máquina, não como defeito.
  - **Critérios do plano (seção 6):**
    1. *Determinismo:* **cumprido.** Mesma seed, mesmo elenco (`check_run_cast_t1`) e mesmos `kills=7844 nodes=1161`
       em 3 rodadas do estresse com o elenco da run.
    2. *Tramos e bst, sem lendários:* **cumprido** (`check_run_cast_t1`, 62 espécies com as crias).
    3. *Cada personalidade com os números do web:* **cumprido** (checks T2 a T5: investida, bomba, salto, tiro,
       leque, raio, zona, escudo, invocador, corredor, maré, reforçado).
    4. *Aviso antes do dano, dano só dentro da forma:* **cumprido** (`check_behaviors_t2`, `check_shooters_t3`:
       faixa de lado e faixa curta não ferem).
    5. *Desempenho (1000 inimigos variados e 2000 projéteis):* **parcial.** `stress_horde` (`--fixed-fps 60`, 1000
       inimigos, duas rodadas cada): elenco fixo **11,1 a 11,4 ms**, p95 17,9, 194 desenhos, `kills=8245` (antes do plano, no
       mesmo dia: 11,15 ms, `phys` 15,6; agora `phys` 14,4 a 15,1: **sem regressão**); elenco da run com todas as
       personalidades **11,9 a 12,5 ms**, p95 19,4 a 20,4, 197 desenhos. A média fica bem dentro dos 16,7 ms, mas o
       p95 passa dele nas duas configurações nesta máquina, com o Chrome do dono ocupando CPU (a mesma máquina deu
       10,2 ms no elenco fixo em 2026-12-01). O `bench_shots` (1000 inimigos + 2000 tiros do jogador voando,
       elenco antigo parado): sem tiros 10,1 a 10,7 ms, com 2000 tiros **15,2 a 16,0 ms** (p95 29 a 30; em 2026-12-01
       eram 8,7 e 12,3 ms): +3,6 ms pelos 2000 tiros, como antes, mas o patamar subiu ≈ 1,5 ms, o mesmo que o ruído
       da máquina; sem baseline do mesmo dia para separar. Com `--cast=1` (inimigos variados, andando e agindo)
       só cabem ≈ 80 tiros vivos, porque eles batem nos inimigos: 10,9 a 11,7 ms, p95 15,3 a 16,0. **Refazer com a
       máquina quieta antes de dar o critério como cumprido.**
    6. *Loading sem quadro > 100 ms:* **não cumprido** (herdado do plano do loading): o quadro da troca de cena
       leva ≈ 200 a 216 ms (era 170 ms antes do elenco da run; o sorteio e o atlas de 62 espécies somam ≈ 40 ms);
       primeiro quadro da partida 16,6 ms.
    7. *Suíte:* **cumprida.** 89 verificações passam; `save.json` intacto.
  - **Balanço (partida simulada, `tools/sim_run.gd`, seed 1, bot que foge do aglomerado e escolhe sempre a primeira
    carta; 15 min não foram alcançados):** Fácil morre aos **110 s** (nível 9, 73 abates), Normal aos 103 s (nível 7) e
    Difícil aos 92 s (nível 5). Com o elenco antigo de antes do plano, o mesmo bot no Fácil morria aos **185 s** (nível
    6). Ou seja: com os números do web, o começo fica ≈ 1,7× mais letal e o nível sobe ≈ 2,5× mais rápido que no
    port antigo (XP por abate de 4 para ≈ 20; dano dos comuns de 6 para 10 no começo). O bot não esquiva de verdade
    nem escolhe cartas de defesa, então **não é uma medida de dificuldade para um jogador**: serve para comparar
    antes e depois. Decisão do dono: se o começo ficar duro demais numa partida de verdade, os botões são
    `data/enemies.json` (`spawn_k.hp_base`, `spawn_k.dmg_base`, `xp_k`) e a Q2 (parametrizar o Fácil).
  - **Fora do que foi pedido:** campeões (Q3) e élites com 8 afixos continuam para outra fatia; a animação Shoot/Charge dos
    atiradores (a horda só tem Idle e Walk no atlas) idem.
- **Ajuste de balanço do Fácil (2026-12-03, a pedido do dono).** Decisão do dono: suavizar **só o Fácil** e usar como
  régua o bot do `sim_run` (meta ≈ 185 s, como o port antigo). Novo: `data/enemies.json` `easy_ramp` (vida 0,5×, dano
  0,25×, subindo linearmente até 1 em 600 s) aplicado em `RunCast.hp_mul`, `dmg_mul` e `scale_dmg` (a cria herda);
  Normal e Difícil seguem os números do web. É um **desvio intencional do web**, anotado no `_src` do JSON, e o check
  (`check_run_cast_t1`) cobre: começo, meio e fim da rampa no Fácil e o Difícil igual ao web.
  - **Calibração** (`sim_run`, 3 seeds, Fácil; tempo de sobrevivência do bot): sem rampa **105 s** em média; com
    vida 0,8 e dano 0,7: ≈ 120 s; vida 0,4 e dano 0,15: 163 s; **vida 0,5 e dano 0,25 (escolhido): 147 s** (159, 117,
    167 s; níveis 13, 7, 11), o que dá **+40%** sobre o web puro. O elenco antigo dava 185, 171 e 349 s (média 235 s).
  - **A meta de ≈ 185 s não foi atingida, e não dá para atingir só com vida e dano:** a curva satura. Mesmo com o dano
    a 0,15 o bot morre aos ≈ 150 a 170 s. Mediu-se de onde vem o dano que o mata (seed 2): são poucas pancadas grandes
    (um Poliwhirl de 16 por golpe, 3 tiros, uma zona) sobre 87 de vida, num bot que não esquiva e é cercado. Os outros
    botões seriam a taxa e o teto de spawn, o tamanho da maré e o tramo 1 entrando aos 70 s: **não mexi neles** para não
    afastar o port do web além do que o dono pediu.
  - **Resultado final** (bot, 3 seeds): Fácil **147 s** (níveis 13, 7, 11), Normal **100 s** (7, 4, 4) e Difícil **89 s**
    (5, 4, 4): a ordem Fácil > Normal > Difícil se mantém. 89 verificações passam; `save.json` intacto.
  - **Para o dono:** jogue uma partida no Fácil. Se ainda estiver dura, os botões, do mais suave ao mais forte, são
    `easy_ramp.dmg_start` e `hp_start` (menores = mais fácil) e `easy_ramp.secs`; depois a taxa de spawn em
    `data/balance.json`.
