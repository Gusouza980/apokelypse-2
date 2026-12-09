# Plano: horda em lote (desempenho, fatia 1 de 4)

- Data: 2026-11-28
- Pedido original: depois da auditoria contra o `CLAUDE.md`, escrever o plano da fatia de
  desempenho, começando pela cena de estresse e pelos inimigos.
- Resultado visível ao jogador: nenhum comportamento novo. A horda anda, bate, queima, morre e
  solta loot como hoje, mas o jogo aguenta muito mais inimigos na tela. O dono ganha uma cena de
  estresse que mede o FPS com N inimigos.
- Fora de escopo: pool de projéteis e VFX da brasa, sistema de gemas e pickups, números de dano
  em lote (fatias 2–4, seção 8), mudança de balanceamento, chefes e legendários, jogo web.

Regras que governam esta fatia: `CLAUDE.md`, seções 1 (desempenho), 2.3 (dados) e 3 (qualidade).

## 1. Contexto atual (como está hoje)

### Inimigo comum
- `scripts/wild_enemy.gd` é um `Node2D` por inimigo, com filho `PmdSprite` (`Sprite2D`),
  `_process` próprio e `_draw` próprio (barra de vida). É usado tanto pela horda quanto pelos
  chefes (`run_director.gd:124` milestone, `run_director.gd:185` finale) e pelo legendário
  (`rift_system.gd:258`), que se diferenciam por grupos (`boss`, `milestone`, `finale`, `legend`)
  e por um filho `Brain`.
- Por frame, cada inimigo:
  - busca o flow field com `get_first_node_in_group("path")` (linha 215);
  - chama `steer()`, que pode chamar `_clear()`, e `_clear()` aloca um `Array[float]` por
    chamada (`flow_field.gd:137`);
  - testa o passo com `_free_step`, com até 8 tentativas de ângulo, cada uma com `_can_step`
    lendo `Gen.terrain`/`Gen.is_tree` numa vizinhança 3×3;
  - aplica dano de contato (raio `RADIUS + 12`, recarga 0,7 s), tique de queimadura
    (0,55 s, `stacks × 2` de dano, perde 1 stack por tique) e flash de 0,16 s.
- Morte (`hurt`, linha 74): `run.note_kill()`, `_drop_loot()` (gema via `xp_gem.gd`, chances de
  cura 1,2%, ímã 0,8%, bomba 0,6%, ticket 1/750) e `queue_free()`.
- Cada acerto cria um `Label` + `Tween` (`_floater`, linha 128).

### Spawn
- `scripts/easy_phase.gd`: taxa `(1.6 + t·0.028 + (t/60)^1.6 · 0.5) · 0.24 · pressão_de_chefe`
  por segundo, teto `ALIVE_CAP = 96`, gira entre 4 cantos a 760 px do jogador. Conta os vivos
  percorrendo o grupo `enemy` a cada frame.
- Elenco: `data/wild_easy.json` (dex, nome, hp, spd, dmg, xp, folhas `idle` e `walk`).

### Quem consulta inimigos (todos pelos grupos, toda vez)
- `fire_vfx.gd:27` `victims()`: junta `target` + `enemy` num Array novo. É usado por
  `ember_shot.gd`, `generic_move.gd`, `flame_cone.gd`, `fire_spin.gd` e `fire_cast.gd` (6 lugares),
  por projétil e por frame.
- `charmander.gd:339` `_nearest_enemy()`, `fire_cast.gd:260` `_nearest()`,
  `pickups.gd:56` bomba, `mewtwo_intro.gd:216` `_sweep()`, `dev_panel.gd:157` `_wipe()`,
  `rift_system.gd:347`, `easy_phase.gd:38` contagem.
- Testes que carregam `wild_enemy.gd` direto: `tools/check_t2.gd:56`, `tools/check_t10.gd:23`.

### O que já está no padrão e deve ser reaproveitado
- `flow_field.gd`: BFS em `PackedInt32Array`, raio de 28 tiles, recálculo a cada 0,35 s.
- `pixel_sparks.gd`: um sistema único que desenha tudo num `_draw`.

### Medição
- Nenhuma. Não existe cena de estresse nem número de linha de base.

## 2. Objetivo da mudança

1. Uma **cena de estresse** que mede o tempo de frame com N inimigos e gera números comparáveis
   antes e depois da mudança.
2. Inimigos **comuns** da horda passam a viver num **`HordeSystem`** em arrays (struct-of-arrays),
   com uma **grade espacial** e desenho por **`MultiMeshInstance2D`**. Chefes, legendário e
   finale continuam como nós (`wild_enemy.gd`), conforme `CLAUDE.md` 1.1.
3. Uma API única de combate (**`Combat`**) substitui `Vfx.victims()` e as varreduras de grupo.
   Os golpes perguntam "quem está neste círculo/segmento?" e não percorrem a árvore.
4. Números de balanceamento da horda e do spawn saem do código para `data/balance.json`, e a
   aleatoriedade da horda passa a usar RNG com seed.
5. **Paridade**: o jogador não percebe diferença de comportamento, salvo os desvios listados na
   seção 10.

## 3. O que não se deve fazer

- Não transformar chefes, legendário ou finale em entradas do `HordeSystem`. Eles continuam
  como nós e entram no `Combat` por registro (seção 5, T6).
- Não usar `Area2D`, `CharacterBody2D` ou `PhysicsServer2D` para a horda.
- Não mexer no visual dos golpes, nos projéteis, nas gemas ou nos números de dano além do
  mínimo para usarem o `Combat`. Isso fica para as fatias 2–4.
- Não mudar números de balanceamento. Mover para `data/` mantendo os mesmos valores.
- Não otimizar nada sem antes ter a linha de base da T1.
- Não editar o jogo web.

## 4. Arquivos que serão tocados

| Arquivo | Ação |
|---|---|
| `scenes/stress_horde.tscn`, `scripts/stress_horde.gd` | novo: cena de estresse |
| `scripts/rng.gd` (autoload `Rng`) | novo: RNG com seed |
| `data/balance.json` | novo: horda, spawn e drops |
| `scripts/balance.gd` (autoload `Balance`) | novo: carrega e tipa os dados uma vez |
| `scripts/spatial_grid.gd` | novo: grade espacial |
| `scripts/horde_system.gd` | novo: estado, movimento, dano e morte da horda |
| `scripts/horde_render.gd`, `shaders/horde_sheet.gdshader` | novo: MultiMesh por folha |
| `scripts/combat.gd` (autoload `Combat`) | novo: consultas e dano unificados |
| `scripts/easy_phase.gd` | spawn via `HordeSystem` |
| `scripts/fire_vfx.gd` | remover `victims()` depois da migração |
| `ember_shot.gd`, `generic_move.gd`, `flame_cone.gd`, `fire_spin.gd`, `fire_cast.gd`, `pickups.gd`, `charmander.gd`, `mewtwo_intro.gd`, `dev_panel.gd`, `rift_system.gd` | trocar varredura de grupo por `Combat` |
| `scripts/wild_enemy.gd` | só chefes: registrar no `Combat`, tirar a busca de `path` por frame |
| `scripts/flow_field.gd` | remover alocações por chamada |
| `tools/check_t2.gd`, `tools/check_t10.gd`, `tools/check_horde.gd` (novo) | testes |
| `project.godot` | registrar os autoloads |
| `CLAUDE.md` | ajustar a meta da seção 1.6 com os números reais |

## 5. Tasks (ordem de implementação)

### Task T1 — Cena de estresse e linha de base (antes de qualquer refatoração)
- `stress_horde.tscn` instancia o mapa da clareira e o jogador. Parâmetros exportados:
  `count` (N inimigos), `duration` (padrão 20 s), `warmup` (3 s), `seed`, `player_fires` (bool),
  `floaters` (bool). O jogador fica parado no centro.
- Mantém N vivos o tempo todo: quando um morre, outro nasce num anel de 400–760 px.
- Depois do `warmup`, registra o tempo de cada frame e, no fim, imprime e grava em
  `user://stress_<data>.txt`:
  - média, p95 e p99 do tempo de frame em ms;
  - `Performance.TIME_PROCESS` e `TIME_PHYSICS_PROCESS` médios;
  - `OBJECT_NODE_COUNT` e `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` médios.
- Rodar com o código **atual** (inimigos `wild_enemy.gd`) para N = 100, 300, 600 e 1000, com
  `player_fires` ligado e desligado. Anotar a tabela na seção 12 deste plano.
- Aceite: os 8 números de linha de base estão na seção 12, com máquina, SO e resolução.

### Task T2 — RNG com seed ✅ feita em 2026-11-28
- Autoload `Rng` (`scripts/rng.gd`) com três streams tipados e fixos: `Rng.spawn`, `Rng.horde`
  e `Rng.loot` (`RandomNumberGenerator`). Cada um é semeado com `run_seed ^ hash(nome)`.
  `begin_run()` só ressemeia os streams, então referências guardadas no `_ready` continuam
  válidas entre runs.
- `RunDirector._ready` chama `Rng.begin_run()`. A seed é `Rng.fixed_seed`, se definida
  (testes, cena de estresse), ou uma nova seed sorteada por run.
- Migrados: `easy_phase.gd` (escolha da espécie e jitter do canto) usa `Rng.spawn`, e o loot
  de `wild_enemy.gd` usa `Rng.loot`. `Rng.horde` fica para a T5. O resto do jogo (cartas de
  nível, golpes, fenda) ainda usa `randf()` global e migra nas próximas fatias.
- `stress_horde.gd` define `Rng.fixed_seed` a partir de `--seed`.
- Teste: `tools/check_horde.gd` verifica que:
  - a mesma seed repete os streams `spawn` e `loot`;
  - sortear loot não altera o `spawn`;
  - seeds diferentes geram sequências diferentes;
  - a mesma seed repete as espécies de 12 spawns da fase fácil.

  Teste de mutação: voltar o `easy_phase` para `randi()` global faz o teste falhar. Limitação:
  os 12 spawns do teste caem no primeiro ponto livre do canto, então o jitter não é exercitado.
- Achado: `tools/check_t4.gd` é **instável desde antes** (falhou 7 de 8 vezes com a T2
  revertida). Ele escolhe a carta 0 de um sorteio com `randf()` global sem seed e depois espera
  poder aprender o Lança-chamas. Isso será corrigido quando as cartas migrarem para o `Rng`.

### Task T3 — Dados de balanceamento ✅ feita em 2026-11-28
- `data/balance.json` com os valores de hoje, **sem mudança**:
  - `horde`: raio 14, `stop` (raio + 12), recarga de contato 0,7, tique de queimadura 0,55,
    dano por stack 2, flash 0,16, multiplicador de velocidade do modo;
  - `spawn`: base 1,6, linear 0,028, expoente 1,6, peso 0,5, densidade 0,24, teto 96, distância
    760, passo 56, jitter 48, pressão de chefe 0,25;
  - `loot`: cura 0,012, ímã 0,008, bomba 0,006, ticket 1/750.
- Para cada valor, o implementador localiza a origem no jogo web
  (`/home/gustavo/Work/personal/apokelypse/js/...`) e anota `arquivo:linha` numa chave `_src` ao
  lado, ou escreve "sem origem no web" quando o valor nasceu no Godot.
- `Balance` carrega o JSON uma vez no `_ready` e expõe constantes tipadas (`var horde_radius: float`
  etc.). Nenhum `Dictionary` é consultado no laço.
- Aceite: `grep` não acha mais esses números literais em `easy_phase.gd` e `wild_enemy.gd`.

**Feito:**
- `data/balance.json` com as seções `horde`, `spawn` e `loot`, cada uma com um `_src` que aponta
  a origem no web ou o desvio. O ticket fica como `ticket_one_in: 750`, para repetir 1/750 sem
  arredondar.
- Autoload `Balance` (`scripts/balance.gd`), registrado antes de `RunConfig`. Lê o JSON no
  `_init` e expõe variáveis tipadas, mais `spawn_rate(t)` com a fórmula de
  `js/systems/spawner.js:95`.
- `easy_phase.gd`, `wild_enemy.gd` e `run_config.gd` (`enemy_spd_mul`) leem do `Balance`. O
  `status_line` do fácil mostra o teto de vivos lido do JSON, em vez de "96" fixo.
- `check_horde.gd` ganhou `_check_balance`: compara cada valor e `spawn_rate` em 4 tempos com os
  literais de antes. Teste de mutação: `touch_cooldown` 0,7 → 0,75 no JSON faz o teste falhar.

**Desvios do web encontrados (valores mantidos, decisão do dono numa fatia futura):**

| Valor | Godot | Web | Origem |
|---|---|---|---|
| Recarga de contato | 0,7 | 0,55 | `js/systems/combat.js:2532` |
| Tique de queimadura | 0,55 | max(0,2; 0,5 × dotCdMul) | `js/entities/enemy.js:614` |
| Dano da queimadura | 2 × stacks | 1,6 × stacks × (1 + nível × 0,06) × dotDmgMul | `js/entities/enemy.js:615` |
| Flash de golpe | 0,16 | 0,09 | `js/entities/enemy.js:362` |
| Teto de vivos no fácil | 96 | 64 (`CAP_BY_DIFF[0]`) | `js/systems/spawner.js:21` |
| Raio do corpo | 14 para todos | `bodyRadius(dex, scale)` por espécie | `js/entities/enemy.js:136` |
| Ponto de spawn | canto rotativo, 760 + 56·i, jitter 48 | anel em `outerRadius + rand(10, 70)` | `js/systems/spawner.js:98-100` |

Batem com o web: fórmula de taxa e densidade 0,24, pressão de chefe 0,25, velocidade 0,85 no
fácil (`js/data/tiers.js:285`), chances de cura, ímã, bomba e ticket (`js/entities/pickup.js`).

**Ficou fora (não estava na lista da T3):** ticket de chefe e lendário (1/12, 0,2) e as fases do
lendário em `wild_enemy.gd`. Vão junto com a migração de chefes, que continuam nós.

**Verificação:**
- `check_horde`: ok. Demais checks com o mesmo resultado de antes (`check_t4` instável;
  `t13`, `t15`, `title_t2`, `title_t7`, `title_t10` com as falhas antigas).
- Estresse 300 + tiro, seed 1: 880 nós / 512 draws, igual nas duas execuções e igual ao
  `wild_enemy.gd` com os literais de antes. A T3 não mudou a simulação. Média 7,7–7,9 ms nos
  dois casos.
- A linha de base de 12.1 com tiro (988 nós em 300, 3068 em 1000) é de **antes da T2**. Com o
  loot no `Rng.loot` a sequência de drops mudou (880 nós em 300, 3079 em 1000). Na T10, refazer o
  "Antes" com tiro no estado pós-T2, ou comparar só os casos sem tiro.

### Task T4 — Grade espacial ✅ feita em 2026-11-28
- `spatial_grid.gd` (`RefCounted`): célula de 64 px, implementada com contagem + prefix sum
  (`cell_start`, `cell_items` em `PackedInt32Array`) e reconstruída a cada tick de física a
  partir das posições da horda. Nada de `Dictionary` de listas.
- `query_circle(center, radius, out: PackedInt32Array) -> int` escreve num buffer do chamador e
  devolve a quantidade. Sem alocação por chamada.
- Aceite: teste em `check_horde.gd` compara `query_circle` com força bruta em 1000 pontos
  aleatórios (seed fixa) e os resultados batem.

**Feito:**
- `scripts/spatial_grid.gd` (`class_name SpatialGrid`, `RefCounted`). Grade retangular fixa,
  sem hash: o mapa é limitado (`WorldGen.bounds()`, 4096 × 3072 px = 64 × 48 células de 64 px).
  Pontos fora dos limites caem na célula de borda, e a consulta limita o intervalo de células do
  mesmo jeito, então nada se perde.
- `rebuild(positions, count)`: contagem, prefix sum inclusivo e distribuição de trás para
  frente (um laço só sobre as células). Guarda também as posições na ordem das células, para a
  consulta ler de forma contínua. Só aloca quando `count` passa da capacidade.
- `query_circle(center, radius, out) -> int`: distância ao quadrado, inclusiva (`<=`), para ao
  encher `out`. Conferido no Godot 4.7 que um `PackedInt32Array` passado como argumento é
  escrito por referência, então o buffer do chamador recebe o resultado.
- Teste em `check_horde.gd` (`_check_grid`): 1000 consultas (500 com 1500 itens, 500 depois de
  reconstruir com 1000) contra força bruta. Inclui itens até 300 px fora dos limites, dois
  itens no mesmo ponto, raio zero e buffer pequeno. Mutações pegas: `<` no lugar de `<=` e
  intervalo de colunas sem a última.
- Classe nova exige `godot --headless --path . --import` uma vez para entrar no cache de
  classes globais (senão `check_horde` dá erro de parse).

**Custo** (`tools/bench_grid.gd`, GDScript, horda num disco de 760 px, média de 2 execuções):

| Inimigos | `rebuild` | 2000 consultas r = 24 (projéteis) | 1 consulta r = 40 por inimigo |
|---|---|---|---|
| 300 | 0,13 ms | 1,37 ms | 0,24 ms |
| 1000 | 0,32 ms | 1,68 ms | 1,07 ms |
| 2000 | 0,60 ms | 2,09 ms | 2,86 ms |

Na meta (1000 inimigos + 2000 projéteis), `rebuild` + consultas dos projéteis ≈ 2 ms por tick.
A força bruta seriam 2 milhões de comparações. O contato inimigo × jogador é **uma** consulta
centrada no jogador (como `js/systems/combat.js:2527`), não uma por inimigo, então a terceira
coluna é o pior caso. Sem otimizar além disso até a T10 mostrar que a grade pesa.

### Task T5 — HordeSystem ✅ feita em 2026-11-28
- Nó único (`Node2D`, grupo `horde`) filho do `world`.
- Estado em arrays paralelos com capacidade fixa (padrão 2048):
  - `pos`, `vel`: `PackedVector2Array`;
  - `hp`, `max_hp`, `speed`, `touch`, `touch_cd`, `flash`, `burn_left`, `anim_t`: `PackedFloat32Array`;
  - `species`, `burn_stacks`, `facing`, `frame`, `flags` (hovers, moving): `PackedInt32Array`;
  - `handle`: `PackedInt32Array` com geração, para referência estável (ver abaixo).
- **Handles estáveis**: remover usa swap-remove, o que muda índices. Quem guarda referência
  (mira no mais próximo, listas de "já acertei" dos golpes) guarda um `handle` (índice de slot +
  geração), validado por `is_alive(handle)`.
- Um `_physics_process` percorre todos os vivos e porta, linha a linha, a lógica de
  `wild_enemy._process`: queimadura, contato, `steer` do flow field (referência guardada no
  `_ready`), `_free_step`/`_can_step`, facing e animação (avançar `frame` pelas durações da folha,
  como `PmdSprite.advance`).
- `hurt(slot, amount, nome)` e `ignite(slot, stacks)` com a mesma matemática de hoje. Na morte:
  `note_kill`, loot (mesma lógica de `_drop_loot`, por enquanto ainda criando os nós de gema e
  pickup) e swap-remove.
- `spawn(species_id, at) -> handle`. As espécies vêm de `wild_easy.json`, convertidas uma vez em
  arrays tipados (hp, spd, dmg, xp e a geometria das folhas).
- Números de dano: usa `DamageNumbers.emit(...)` (já em lote, seção 12.3), igual ao
  `wild_enemy._floater`.
- Aceite: na cena de estresse com N = 300, a horda persegue o jogador, contorna árvore e lago
  pelo flow field, queima, morre e solta gema, como antes.

**Feito:**
- `scripts/horde_system.gd` (`class_name HordeSystem`, `Node2D`, grupo `horde`). Arrays
  paralelos com capacidade fixa (2048), um `_physics_process` que chama `tick(delta)`, handles
  com 12 bits de slot e geração (`spawn`, `index_of`, `is_alive`), `hurt`, `ignite` e
  `alive_count`. Espécies e folhas de `wild_easy.json` viram arrays tipados no `_ready`
  (`species_*`, `sheet_*`, durações planas em `sheet_durs`) para a T6 usar.
- **Morte adiada**: `hurt` marca `FLAG_DEAD`, chama `note_kill` e solta o loot na hora. A remoção
  (swap-remove) acontece no fim do tick, logo antes de reconstruir a grade. Entre dois ticks,
  os índices da grade continuam válidos mesmo com mortes no meio, o que a T7 vai precisar.
- **Sem código duplicado**: o loot comum (`drop_gem`, `drop_extra`, `drop_ticket_roll`,
  `drop_item`) e o movimento (`free_step`, `can_step`) viraram funções estáticas do
  `wild_enemy.gd`, usadas pelos dois. A ordem dos sorteios no `Rng.loot` não mudou (estresse com
  nós continua em 880 nós). `can_step` passou a comparar distância ao quadrado.
- O 0,2 do primeiro tique ao acender foi para `balance.json` (`horde.burn_first_tick`).
- Cena de estresse: `--horde=1` usa o `HordeSystem`; `--horde_draw=0|1` liga o desenho
  provisório (um círculo por inimigo, `debug_draw`) até a T6.

**Desvios do texto da task (intencionais):**
- Vida e tempos em `PackedFloat64Array`, não `Float32`: o `float` do `wild_enemy` é 64 bits, e
  assim o porte bate tick a tick. O custo de memória é desprezível.
- Sem array `vel`: o `wild_enemy` não guarda velocidade. Entraria como código morto.
- Inimigo morto pela queimadura pára no mesmo tick. No `wild_enemy`, o `queue_free` deixa o
  resto do `_process` rodar e ele ainda pode encostar no jogador naquele frame.
- Um script `-s` que cite `HordeSystem` direto não compila (a classe usa autoloads, que ainda
  não existem quando o script de teste é carregado). Os testes carregam com `load()`.

**Verificação:**
- `check_horde` (`_check_horde_port`): 60 inimigos como nós `wild_enemy` e no `HordeSystem`,
  na clareira real com flow field, 300 ticks lado a lado, 6 deles queimando. Posição, direção,
  quadro, vida e recarga de contato batem em todo tick. Depois: morte com `note_kill` e gema,
  handle morto, remoção só no tick seguinte, o último inimigo assume o índice livre, e o slot
  reaproveitado com geração nova não revive o handle antigo. Mutações pegas: sem o desvio do
  flow field, sem reiniciar a folha na troca Idle/Walk, tique de queimadura 10% maior.
- Cena de estresse `--horde=1` com desenho: a horda cerca o jogador e contorna as árvores.
  Golpes ainda não acertam a horda (a T7 liga isso). Por isso a parte "morre e solta gema" do
  aceite foi conferida no teste headless, não na cena.
- Demais checks: mesmas falhas antigas.

**Medição (notebook na bateria, governor `powersave`; não comparar com 12.1)**, sem tiro, seed 1,
média de frame em ms:

| N | Nós `wild_enemy` | `HordeSystem` sem desenho | `HordeSystem` + círculos provisórios |
|---|---|---|---|
| 300 | 14,09 (798 nós, 617 draws) | 11,46 (199 nós, 43 draws) | 12,97 |
| 1000 | 20,64 (2198 nós, 1958 draws) | 13,63 (199 nós, 43 draws) | 19,14 |

Os monitores `proc` e `phys` passam do tempo do frame nas duas versões, então não servem como
número absoluto. Para isso foi feito `tools/bench_horde.gd` (headless, mesma clareira):

| N | `tick` inteiro | só `FlowField.steer` | só `free_step` |
|---|---|---|---|
| 300 | 5,27 ms | 3,57 ms | 1,01 ms |
| 1000 | 16,60 ms | 11,10 ms | 3,38 ms |

**Achado para a T9:** dois terços do tick estão no `steer`. A alocação do `_clear` é o menor
dos problemas. Ele percorre a linha do inimigo até o jogador a cada 12,8 px com 3 amostras
(~165 leituras de tile por inimigo a 700 px), em todo tick. Tirar só o `Array` não resolve. A
T9 deve medir e propor mudar o algoritmo, por exemplo: marcar, a cada reconstrução do campo
(0,35 s), quais tiles têm linha livre até o jogador, e o `steer` lê esse marcador. Isso muda o
comportamento por tile e precisa de OK do dono.

### Task T6 — Desenho da horda ✅ feita em 2026-11-29
- `horde_render.gd`: um `MultiMeshInstance2D` por par (espécie, folha), porque cada folha
  (`Idle.png`, `Walk.png`) é uma textura. Quad de 1×1 escalado no transform da instância.
- `horde_sheet.gdshader` (canvas_item, compatível com GL Compatibility): recebe em
  `INSTANCE_CUSTOM` a coluna, a linha e o flash, e calcula a UV do quadro na folha. A âncora
  (`ax`, `ay`) e a escala `ART = 2` entram no transform da instância.
- Filtro nearest, igual ao `PmdSprite`.
- A cada frame, as instâncias de cada MultiMesh são escritas em ordem de Y (de cima para baixo)
  com `visible_instance_count` igual aos vivos daquela folha.
- Barra de vida: desenhada só para quem levou dano (`hp < max_hp`), num único `_draw` do
  sistema.
- Aceite: as mesmas folhas, direções e âncoras do `PmdSprite` (pé no chão, sem pulo entre
  Idle e Walk), conferidas lado a lado com um chefe que ainda é nó.

**Feito:**
- `scripts/horde_render.gd` (`class_name HordeRender`), criado pelo `HordeSystem` no `_ready`
  (`render = false` desliga, para medir só a simulação). `shaders/horde_sheet.gdshader`.
- **Desvio: um atlas e um MultiMesh só**, em vez de um por (espécie, folha). Com vários, a ordem
  por Y valeria só dentro de cada espécie (um Pidgey sempre por cima de qualquer Caterpie). As 10
  folhas do elenco (0,74 Mpx) viram um atlas 2048 × 706 montado no `_ready`, e a horda inteira
  sai em 1 draw call, ordenada por Y entre si.
- Buffer do MultiMesh escrito de uma vez (`RenderingServer.multimesh_set_buffer`), sem alocação:
  chave de ordenação `(y·256 + offset) << 12 | índice` num `PackedInt64Array` com `sort()`
  nativo. O `y` vai em 1/256 px, porque o Y-sort dos nós compara o `y` real.
- `INSTANCE_CUSTOM` = recorte do quadro no atlas, em px. A cor da instância leva o flash.
  Achado: no `fragment()` de um `canvas_item`, o `COLOR` de entrada já vem multiplicado por
  `texture(TEXTURE, UV)` (o atlas inteiro). Por isso a cor da instância vai por uma varying
  lida no `vertex()`.
- `z_index = 1`, igual ao `wild_enemy`: hoje a horda já fica por cima das árvores e só se
  ordena por Y entre si. Isso é a opção (a) da Q1, sem mudança de comportamento.
- Barra de vida só com dano, como no web (`js/entities/enemy.js:1274`). O `wild_enemy` desenha
  sempre. Constantes da barra e do flash extraídas para o `wild_enemy.gd` e usadas pelos dois.
- `process_priority = 1000`: o render roda depois do `Camera2D` e lê o transform da câmera do
  mesmo quadro.

**Alinhamento de pixel (achado):** com zoom 1,1327 e `snap_2d_transforms_to_pixel`, o Godot
arredonda a origem de cada `CanvasItem` na tela, e o pai arredondado passa para os filhos. As
instâncias de MultiMesh não são arredondadas uma a uma, mas os vértices delas são (medido). O
render reproduz a cadeia mundo → corpo → sprite e põe cada instância no pixel calculado. Mesmo
assim, numa parte das posições o `Sprite2D` cai 1 px adiante, por uma regra interna que não foi
isolada (testado com quads brancos sobre fundo liso). Por isso o teste de pixel idêntico foi
trocado por um teste de dados com tolerância de 1 px. É imperceptível. Se a T11 mostrar algo
estranho, este é o lugar.

**Verificação:**
- `check_horde` (`_check_render`, headless, câmera com zoom 1,1327): 50 pares nó × instância
  (5 espécies, Idle e Walk, 5 direções, quadros variados, posições fracionárias, flash). Confere
  o recorte do atlas contra o `region_rect` do `PmdSprite` (pixel a pixel), a âncora e o tamanho
  na tela (diferença máxima de 0,77 px em relação à origem sem arredondamento), o flash e a
  ordem por Y. Mutações pegas: linha trocada por quadro, `ay` no lugar de `ax`, sem ordenação.
- Capturas da cena de estresse com 300 inimigos, nós e lote: mesmas posições e quadros. Muda só
  a barra de quem tem vida cheia.
- **Achado fora do escopo:** nas capturas, a horda (nós ou lote) aparece por cima do HUD. Isso
  já acontecia com os nós e não foi mexido.

**Medição** (na tomada, governor `powersave` padrão do intel_pstate; seed 1, sem tiro, média de
2 rodadas, ms):

| N | Nós `wild_enemy` | Lote sem desenho | Lote com desenho | Draws (nós → lote) |
|---|---|---|---|---|
| 300 | 5,40 (p95 10,4) | 3,46 (p95 8,2) | 3,70 (p95 8,2) | 617 → 44 |
| 1000 | 15,01 (p95 28,8) | 8,57 (p95 22,3) | 9,59 (p95 23,3) | 1958 → 44 |

O desenho de 1000 inimigos custa ~1 ms. O p95 com lote ainda passa de 16,6 ms: o tick da
simulação, quase todo `steer` (T5), é o próximo gargalo, assunto da T9.

### Task T7 — Combat ✅ feita em 2026-11-29
- Autoload `Combat` com:
  - `hit_circle(center, radius, dmg, nome, burn := 0) -> int`
  - `hit_capsule(a, b, width, dmg, nome, burn := 0) -> int` (dash, cone, jato)
  - `each_in_circle(center, radius, out_handles: PackedInt32Array) -> int`
  - `nearest(at, max_dist := INF) -> Vector2` (+ `nearest_handle`)
  - `common_alive() -> int`, `boss_alive(kind) -> bool` (contadores mantidos por registro, sem
    varrer grupo).
- Alvos que são nós (chefes, legendário, finale, `training_dummy`) entram com
  `Combat.register(node)` no `_ready` e saem com `unregister` no `_exit_tree`. A lista é pequena
  e é percorrida diretamente.
- `player_mul()` passa a ser calculado uma vez por frame (ou quando o jogador muda de status) e
  é lido como `float`.
- Migrar cada uso listado na seção 1 ("Quem consulta inimigos"). Golpes com "acerta uma vez"
  (`generic_move._hit`) guardam handles em vez de `instance_id`.
- Remover `Vfx.victims()`.
- Aceite: `grep -n 'get_nodes_in_group("enemy")\|victims(' scripts/` não retorna nada.

**Feito:**
- Autoload `Combat` (`scripts/combat.gd`). Alvo = `ref` inteira: handle da horda (>= 0) ou
  slot + geração de nó registrado (<= -2); `NONE` = -1. API: `each_in_circle` (candidatos:
  círculo do alvo encostando no pedido), `all`, `first_in_circle`, `hit_circle`, `hit_capsule`,
  `nearest_ref`/`nearest`, `common_alive`, `enemy_nodes`, `horde`, e acesso por ref (`is_alive`,
  `node_of`, `pos`, `radius`, `hurt`, `ignite`, `burn_stacks`, `set_burn_stacks`).
  `player_mul()` é calculado uma vez por quadro.
- **Desvio de API:** em vez de cada golpe virar um `hit_*`, o `Combat` entrega candidatos e cada
  golpe mantém o próprio teste exato (cone por ângulo, anel, retângulo do jato, faixa do dash).
  Assim a regra de cada golpe não mudou. `hit_circle` e `hit_capsule` cobrem os casos que já eram
  círculo e faixa (`_hurt_radius`, dash).
- Nós registrados: `wild_enemy` (inimigo) e `training_dummy` (alvo de treino: apanha, mas não
  entra na mira nem nas contagens), no `_ready`/`_exit_tree`. A ordem é a de registro, igual à
  do antigo grupo `enemy`, porque ela decide quem o golpe de alvo único acerta.
- Migrados: `ember_shot`, `generic_move` (o "acerta uma vez" guarda refs), `flame_cone`,
  `fire_spin` (a recarga por alvo apaga quem zera, para o dicionário não crescer na run),
  `fire_cast` (onda, dash, soco + tocha por ref, erupção, superaquecimento), mira do
  `charmander`, bomba do `pickups`, fenda (`HordeSystem.set_stashed`), `mewtwo_intro._sweep`
  (`HordeSystem.clear`), `dev_panel._wipe`, contagem do `easy_phase`. `Vfx.victims()` removido.
- Golpes guardam um buffer `static` por script (`Combat.MAX_REFS`), sem alocar por projétil.
- Cena de estresse: `kills=` e `level=` na linha `STRESS`, e `--moves=` para isolar golpes.

**Mudanças de comportamento (pequenas, intencionais):**
- Inimigos escondidos pela fenda não são mais alvo nem mira. Antes, a mira automática podia
  apontar para um inimigo guardado.
- Distâncias ao quadrado no lugar de `distance_to` (regra 1.3).

**Verificação:**
- Aceite: `grep -rn 'get_nodes_in_group("enemy")\|victims(' scripts/` não retorna nada.
- `check_horde` (`_check_combat`): 400 da horda, 6 nós e o boneco. 200 consultas
  `each_in_circle` contra força bruta, `first_in_circle` (existência e prioridade do nó),
  `nearest_ref` contra força bruta e centrado no boneco (que não pode ser mira), `hit_capsule`
  contra força bruta, morte da horda, nó liberado, slot reaproveitado, `burn_stacks`,
  `common_alive` e fenda. Mutações pegas: sem o raio do alvo nos nós, boneco na mira, fenda
  ignorada.
- Demais checks: mesmas falhas antigas.
- Estresse com nós, 300 + tiro, seed 1: 881 nós (antes da T7: 880). É determinístico (repetido
  4 vezes), mas a diferença de 1 nó na média não foi isolada. Não é o cache do `player_mul`
  nem a troca de `distance_to` por distância ao quadrado (os dois foram testados e revertidos).
  Sem git, não deu para comparar com o código anterior linha a linha.
- **Nós x lote com tiro:** com 300 inimigos, os abates batem (47 × 48 em 10 s; 517 × 518 em
  14 s), golpe a golpe (`--moves=`) também. Depois disso divergem (709 × 522 em 20 s): quando
  muitos morrem no mesmo quadro (bomba), a ordem dos abates muda a ordem dos sorteios do
  `Rng.loot`, e outra posição recebe a próxima bomba. É divergência caótica, não perda de dano.
  Testado e descartado: escolher o mais antigo da horda no alvo único (mesmo resultado, 522).

**Medição** (na tomada; seed 1, com tiro, média de 2 rodadas, ms):

| N | Nós | Lote | Nós / draws (nós → lote) |
|---|---|---|---|
| 300 | 8,02 (p99 15,1) | 6,55 (p99 13,8) | 881 / 512 → 295 / 63 |
| 1000 | 30,30 (p99 44,1) | 24,26 (p99 35,1) | 3080 / 1251 → 947 / 144 |

Com 1000 + tiro, a meta (16,6 ms) ainda não foi batida. O que sobra: o tick da horda (quase todo
`steer`, T9) e ~750 nós de gema, pickup e projétil (fatias 2 e 3).

### Task T8 — Spawn e contagens ✅ feita em 2026-11-29
- `easy_phase.gd` usa `HordeSystem.spawn` e `Combat.common_alive()`. `_boss_pressure()` e
  `_finale_up()` leem contadores do `Combat`.
- `dev_panel._wipe()` e `mewtwo_intro._sweep()` chamam `HordeSystem.clear()`.
- `wild_enemy.gd` deixa de ser usado para inimigos comuns. Ele guarda a referência ao flow field
  no `_ready` em vez de buscar por frame.

**Feito:**
- `slice_clearing.tscn` ganhou o nó `Horda` (`HordeSystem`), antes de `FaseFacil`.
- `easy_phase.gd` cria inimigos com `Horda.spawn`, na mesma ordem de sorteios do `Rng.spawn`
  (espécie, depois o desvio do canto), e conta com `Combat.common_alive()`. Não carrega mais
  `wild_enemy.gd` nem `wild_easy.json` (as espécies vêm do `HordeSystem`).
- `Combat.boss_alive(kind)`: `_boss_pressure()` (`milestone`) e `_finale_up()` (`finale`)
  leem a lista curta de nós registrados, sem varrer grupo.
- `dev_panel._wipe()` (fere tudo menos chefe e boneco, como antes) e `mewtwo_intro._sweep()`
  (`HordeSystem.clear()`, sem loot) já tinham vindo na T7.
- `wild_enemy.gd` (agora só chefe, lendário e finale) guarda o flow field no `_ready` e só busca
  de novo se a referência cair.
- Cena de estresse: `--horde=1` usa a `Horda` da clareira. Sem ela, o nó `Horda` é removido e a
  população é de nós, como antes, para as medições continuarem comparáveis.
- Testes (`check_horde`, `bench_horde`) usam a `Horda` da cena em vez de criar outra. O teste
  de spawn com seed lê espécie e posição dos arrays da horda.

**Verificação:**
- `check_horde`: ok (inclui a mesma seed repetindo 12 spawns reais da fase, agora na horda).
  Demais checks: mesmas falhas antigas. Nenhum teste dependia do grupo `enemy`.
- Clareira rodando 40 s em passo fixo (script temporário, sem a run normal): a horda enche pelos
  cantos (6, 10, 13, 17 vivos em 10, 20, 30, 40 s; com 2 iniciais + 0,384/s no começo, como a
  fórmula), o status do HUD conta a horda ("Fácil · 17/96") e os abates chegam ao contador.
- Fenda real (`RiftSystem._stash` e `_finish`, com 30 na horda): `common_alive` vai a 0, a
  horda some e volta inteira.
- Estresse 300 + tiro, seed 1: nós 881 / 709 abates; lote 295 / 522. Igual à T7.
- **Não verificado:** chefe de marco reduzindo o spawn (`boss_pressure`) numa run real. O
  `check_t11` (marcos) passa, mas não mede a taxa de spawn.

### Task T9 — Flow field sem alocação ✅ feita em 2026-11-29
- `_clear()`: o array de offsets vira três floats locais (sem `Array[float]`).
- `_build()`: o buffer `queue` passa a ser um membro alocado uma vez no `_ready`.
- Aceite: mesmo resultado de `steer` em `check_horde.gd` antes e depois (posições fixas).

**Feito:**
- `flow_field.gd`: `_build()` usa a fila `_queue` alocada uma vez; `_DX`/`_DY` viraram
  `Array[int]` constantes; o teste de linha (`clear_line`, antes `_clear`) não aloca e testa as
  três bordas em linha, sem `Array[float]` nem chamada por amostra.
- **Cache de linha livre, como no web.** O `pathing.js:80-82` só refaz o teste de linha livre
  até o jogador (a parte mais cara) a cada 0,2 s por inimigo e guarda o resultado (`e.losAt`,
  `e.los`). O port refazia esse teste em todo tick. Agora segue o web:
  - `FlowField.LOS_EVERY = 0.2`; o `steer` virou três passos: `path_tile(from)` (precisa do
    campo?), `clear_line(a, b, radius)` e `next_dir(from, tile, radius)` (vizinho com menos
    passos; o atalho até ele continua testado todo tick, como no web, pathing.js:98).
  - Horda: `los_age` por inimigo (`PackedFloat64Array`, `INF` no spawn, movido no swap-remove)
    e `FLAG_LOS` com o último resultado. `wild_enemy` (chefes): `_los_age` e `_los`.
  - A idade conta em tempo de simulação (soma do `delta`), não no relógio de parede do web
    (`performance.now()`), para manter o determinismo. O modo de efeitos baixos do web (450 ms)
    não existe no port.
- A ideia da T5 (marcar, a cada reconstrução do campo, os tiles com linha livre até o jogador)
  não foi preciso: o cache do web resolveu sem mudar a regra por tile.
- Desvio antigo, mantido: o teste de linha usa raio 12 para todos (`FlowField.LINE_RADIUS`); o
  web usa o raio de cada inimigo (`e.r`).

**Mudança de comportamento (volta ao web):** quem tinha linha livre continua indo reto por até
0,2 s mesmo se um obstáculo entra na frente, e quem estava contornando continua contornando por
até 0,2 s depois de a linha abrir. A simulação do estresse muda por isso (abates diferentes da
T8); a sensação fica para a T11.

**Verificação:**
- Aceite: `check_horde` (`_check_steer`) compara o steer sem cache com o de antes da T9 em
  20 000 posições fixas (seed 7, até 950 px do jogador): mesmo hash (2948974496) e os mesmos
  6452 desvios.
- `_check_horde_port` (60 nós x horda, 300 ticks) continua idêntico com o cache nos dois.
  Primeira versão da horda usava um relógio global (`_clock - los_at`) e divergia no tick 65 por
  arredondamento; trocada por idade por inimigo, somada no mesmo ponto do tick que o `wild_enemy`.
- Demais checks: mesmas falhas antigas (t4, t13, t15, title_t2, title_t7, title_t10).
- Estresse determinístico: as duas rodadas de cada caso deram os mesmos nós e abates.

**Medição** (na tomada, `powersave`; ms):

`bench_horde` (jogador parado, horda em anel de 60–760 px, média de 2 rodadas):

| N | tick antes | tick depois | linha sem cache, antes → depois |
|---|---|---|---|
| 300 | 5,01 | 1,77 | 3,37 → 3,25 |
| 1000 | 15,93 | 5,49 | 10,82 → 10,15 |

Estresse com tiro, seed 1, média de 2 rodadas:

| N | Nós (T8 → T9) | Lote (T8 → T9) | Nós / draws do lote (T9) |
|---|---|---|---|
| 300 | 8,02 → 4,57 (p99 10,4) | 6,55 → 3,35 (p99 8,8) | 271 / 66 |
| 1000 | 30,30 → 15,01 (p99 28,6) | 24,26 → 9,62 (p99 22,0) | 988 / 153 |

Com 1000 + tiro, o lote fica dentro da meta da seção 6 (média ≤ 16,6 ms, p99 ≤ 25 ms). Abates
com 1000 + tiro na T9: nós 8992, lote 8143 (a divergência caótica da T7 continua). Os nós de
chefe também ganham o cache, por isso a coluna "Nós" caiu junto.

### Task T10 — Medir de novo e fechar ✅ feita em 2026-11-29 (com ressalva)
- Rodar a T1 de novo, nas mesmas condições, e preencher a coluna "depois" da seção 12.
- Atualizar `tools/check_t2.gd` e `tools/check_t10.gd` para a horda nova. Todos os
  `tools/check_*.gd` passam.
- Ajustar a meta da seção 1.6 do `CLAUDE.md` se os números mostrarem outro patamar realista.

**Feito:**
- Seção 12.1, coluna "Depois", com a horda em lote; leitura em 12.5. Meta da seção 6 batida.
- `check_t2` e `check_t10` criam e matam o inimigo comum pela `Horda` (antes, um nó
  `wild_enemy`). Os dois passam.
- `HordeSystem._kill` acha o `RunDirector` sozinho se ainda não tiver a referência: um golpe que
  mata antes do primeiro tick da horda deixava de contar o abate (pego pelo `check_t10`).
- Meta do `CLAUDE.md` mantida (12.5, item 5).

**Ressalva: nem todos os checks passam.** Seis falham, todos antes desta fatia e fora dela (nenhum
usa a horda): `check_t4` (cartas de nível), `check_t13` (rótulo do HUD que não existe mais),
`check_t15` e `check_title_t7` (esperam evolução imediata; hoje ela passa pela cinemática, coberta
pelo `check_evo_cine`, que passa), `check_title_t2` (aviso de recurso vazado) e
`check_title_t10` ("ficha incompleta"). Corrigir esses testes fica para uma tarefa à parte.

### Task T11 — Ver com o dono (não fazer sozinho)
- O dono joga uma run do modo Fácil e compara a sensação da horda com a de antes (velocidade,
  contorno de árvore, dano de contato, queimadura, loot).
- O dono decide a questão em aberto Q1 (seção 10) olhando o resultado.

**Achados da T11 (2026-11-29):**
- **Horda invisível a partir de ~60 s (corrigido).** O dono viu os inimigos "nascendo
  invisíveis". Causa: o `HordeRender` escreve o buffer direto (`multimesh_set_buffer`), e o
  retângulo de culling do `MultiMesh` não acompanhava as instâncias. Ele ficava onde os primeiros
  inimigos nasceram (um canto, a ~760 px), e o Godot recortava a horda inteira quando a câmera não
  cruzava esse canto. A barra de vida (outro `CanvasItem`) continuava aparecendo. A cena de
  estresse não mostrava o problema porque lá a horda nasce em volta do jogador.
  Correção: `MultiMesh.custom_aabb` fixo, cobrindo o mundo (`world_gen.bounds()`) com 512 px de
  folga. Reproduzido e conferido numa run de 90 s em passo fixo com quadros salvos (antes: 20
  vivos e nenhum sprite na tela aos 49 s; depois: horda inteira visível aos 79 s).
  `check_horde` confere o retângulo (e falha se a linha da correção sai).

## 6. Critérios de aceite globais

- Linha de base (antes) e resultado (depois) registrados na seção 12, nas mesmas condições.
- **Meta**: com N = 1000 e `player_fires` ligado, média ≤ 16,6 ms e p99 ≤ 25 ms na máquina do
  dono. Se não for atingida, registrar onde está o tempo (profiler) antes de seguir para a
  fatia 2.
- Nenhuma chamada de `get_nodes_in_group`/`get_first_node_in_group` dentro de laço por entidade.
- Nenhuma alocação (`Array`, `Dictionary`, `String`, `.new()`) dentro de
  `HordeSystem._physics_process`, `SpatialGrid.query_circle` e `Combat.hit_*`.
- Comportamento igual ao de antes, salvo os itens da seção 10.
- Todos os `tools/check_*.gd` passam.

## 7. Validação final (o implementador executa)

1. Rodar os testes headless, um por um:
   `godot --headless --path . -s tools/check_horde.gd` (idem para os demais `check_*.gd`).
   O binário `godot` não está no PATH. Nesta máquina ele fica em
   `"/home/gustavo/Área de trabalho/Games/Godot/Godot_v4.7.2-stable_linux.x86_64"`.
2. Rodar `stress_horde.tscn` para N = 100, 300, 600 e 1000, preencher a seção 12.
3. Não dar Play na run normal para "ver como ficou" sem o dono pedir (T11 é com ele).

## 8. Ordem e tamanho

T1 → T2 → T3 → T4 → T5 → T6 → T7 → T8 → T9 → T10 → T11. A T1 vem **antes** de tudo, porque sem
linha de base não há como provar ganho. T4 e T9 são pequenas. T5, T6 e T7 são o grosso.

Próximas fatias de desempenho, cada uma com plano próprio e a mesma cena de estresse:
2. **Gemas e pickups em lote** (subiu de prioridade: ~870 nós com 1000 inimigos + tiro, seção
   12.2): arrays + MultiMesh, ímã sem varrer a árvore, lógica de atração única.
3. **Projéteis em pool**: `ember_shot`, `generic_move` e `boss_shot` num sistema único, com
   materiais de partícula compartilhados, rastro num emissor único e sem `PointLight2D` por tiro.
4. ~~Números de dano em lote~~: **feito** em 2026-11-28 (seção 12.3).

## 9. Riscos e regressões

| Risco | Por que pode acontecer | Como evitar / testar |
|---|---|---|
| Profundidade errada (inimigo aparece na frente da árvore) | MultiMesh desenha a horda inteira numa camada só e não entra no Y-sort dos props | Q1 da seção 10. Testar perto das árvores na T11 |
| Golpe acerta inimigo morto ou outro no lugar | Índice reaproveitado depois do swap-remove | Handles com geração. Teste em `check_horde.gd` |
| Dano dobrado ou perdido no "acerta uma vez" | Troca de `instance_id` por handle | Comparar o dano total em 10 s na cena de estresse com seed fixa, antes e depois |
| Inimigo trava no muro | Port incorreto de `_free_step`/`_can_step` | Porte linha a linha. Estresse com o jogador encostado no lago |
| Pé flutua | Âncora da folha aplicada errado no transform | Comparação lado a lado com um chefe (nó) na T6 |
| Shader não roda no Compatibility | Recurso exclusivo do Forward+ | Só `INSTANCE_CUSTOM` e `texture()`. Testar no renderer do projeto |
| Testes antigos quebram | `check_t2`/`check_t10` carregam `wild_enemy.gd` | T10 atualiza esses testes |
| Desempenho continua ruim por causa da gema/floater | Morte ainda cria nós de gema e `Label` | A cena de estresse liga e desliga `floaters` e reporta os dois cenários. A gema é da fatia 3 |

## 10. Decisões já tomadas e questões em aberto

- Chefes, legendário e finale continuam nós (`CLAUDE.md` 1.1). Só a horda comum vai para o lote.
- Uma `MultiMeshInstance2D` por (espécie, folha). O elenco do modo Fácil tem poucas espécies,
  então o número de draw calls fica pequeno.
- Grade espacial com célula de 64 px (cerca de 4× o raio do inimigo).
- Números de balanceamento ficam idênticos. Esta fatia não rebalanceia nada.
- O loot continua criando nós de gema e pickup até a fatia 3.
- **Q1 (em aberto, decide o dono na T11)**: como a horda se ordena com árvores e props.
  Opções: (a) a horda numa camada entre o chão e as copas, ordenada por Y só entre si
  (recomendado: simples e barato); (b) dividir a horda em faixas de Y intercaladas com os props
  (mais fiel ao Y-sort, mais complexo).
  - Atualização (2026-11-29, plano `2026-11-29-visual-cenario.md` seção 8): continua (a), mas o
    `horde_sheet.gdshader` agora esconde os pixels do inimigo que estão atrás de uma copa (teste de
    profundidade por pixel com um mapa das árvores). Visualmente equivale a (b) para as árvores.

## 11. Prompt curto para o modelo implementador

Leia `CLAUDE.md` e `docs/plans/2026-11-28-horda-em-lote.md` no projeto
`/home/gustavo/godot-projects/apokelypse-2`. Faça as tasks na ordem, começando pela T1 com o
código atual, e registre a linha de base antes de mudar qualquer outra coisa. Não saia da seção 3.
Não mude valores de balanceamento. Não edite o jogo web. Pergunte ao dono o caminho do binário do
Godot 4.7 antes de rodar testes. Não faça a T11 sozinho.

## 12. Medições

Máquina: notebook i7-13620H, 15 GB, GeForce RTX 3050 Laptop (OpenGL 3.3 NVIDIA 595.91,
Compatibility), Linux Mint 22.3, X11, na tomada, perfil de energia "balanced", janela 1280×720.

Comando de cada linha (20 s de simulação medidos após 3 s de aquecimento, seed 1):

```bash
__GL_SYNC_TO_VBLANK=0 godot --path . --disable-vsync --fixed-fps 60 res://scenes/stress_horde.tscn -- --count=N --fire=0|1
```

- `--fixed-fps 60` deixa a simulação em passo fixo. Sem ele, o número de mortes, bombas e gemas
  depende do tempo de cada frame e varia entre execuções. Com ele, a contagem de nós bate
  exatamente entre execuções repetidas.
- `__GL_SYNC_TO_VBLANK=0`: sem isso, o driver NVIDIA mantém o vsync.
- "Tiro" = Ascuas + Lança-chamas + Giro de Fogo, com mira automática no mais próximo.
- "Nós" = `OBJECT_NODE_COUNT` médio. "Draws" = `RENDER_TOTAL_DRAW_CALLS_IN_FRAME` médio.

### 12.1 Linha de base (passo fixo; números de dano já em lote, ver 12.3)

| N | Tiro | Antes: média / p95 / p99 (ms) | Antes: nós / draws | Depois: média / p95 / p99 (ms) | Depois: nós / draws |
|---|---|---|---|---|---|
| 0 | não | 0,87 / 1,17 / 5,84 | 196 / 43 | 1,00 / 1,56 / 5,58 | 202 / 43 |
| 0 | sim | 1,24 / 2,14 / 6,07 | 215 / 61 | 1,30 / 2,65 / 5,90 | 221 / 61 |
| 100 | não | 2,30 / 6,33 / 8,31 | 396 / 233 | 1,34 / 2,80 / 6,10 | 202 / 44 |
| 100 | sim | 3,25 / 6,87 / 8,76 | 421 / 222 | 1,82 / 5,95 / 6,59 | 207 / 58 |
| 300 | não | 4,61 / 8,57 / 12,13 | 796 / 617 | 2,15 / 6,13 / 7,43 | 202 / 44 |
| 300 | sim | 8,98 / 12,22 / 15,81 | 988 / 441 | 3,50 / 7,62 / 9,47 | 271 / 66 |
| 600 | não | 8,36 / 16,65 / 18,97 | 1396 / 1194 | 3,13 / 7,06 / 10,96 | 202 / 44 |
| 600 | sim | 16,52 / 22,30 / 26,38 | 1813 / 844 | 6,08 / 11,10 / 14,00 | 590 / 101 |
| 1000 | não | 13,41 / 26,41 / 27,51 | 2196 / 1958 | 4,61 / 8,76 / 18,29 | 202 / 44 |
| 1000 | sim | 29,28 / 38,03 / 42,29 | 3068 / 1250 | 9,41 / 15,96 / 21,28 | 988 / 153 |

Coluna "Depois": 2026-11-29, fim da T10, com `--horde=1` (horda em lote), mesma máquina, na
tomada, perfil "balanced", média de 2 rodadas (as duas deram os mesmos nós e abates). Nas linhas
com tiro, a simulação não é a mesma do "Antes": o RNG com seed (T2) e o cache de linha livre (T9)
mudam quem morre e onde cai o loot (com 1000 + tiro: 8143 abates, nível 28).

### 12.2 Leitura da linha de base

1. **A cena sem horda é barata** (0,6–0,9 ms). Todo o custo vem de horda, tiro e loot.
2. **A horda como nós custa cerca de 13 µs por inimigo** (13,4 ms com 1000, sem tiro), com cerca
   de **2 draw calls por inimigo** (sprite + barra de vida). É o que esta fatia ataca
   (MultiMesh + sistema único).
3. **O tiro dobra o custo com a horda grande** (13,4 → 29,3 ms com 1000). Duas causas:
   - colisão de cada projétil contra todos os alvos via `victims()`, que roda em `_process` e
     por isso não aparece em `TIME_PHYSICS_PROCESS`;
   - **~870 nós de gema e pickup** que se acumulam no chão (3068 − 2196 nós).

   A colisão é atacada na T4/T7. As gemas ficam para a fatia 3, que sobe de prioridade.
4. Meta da seção 6 (1000 + tiro, média ≤ 16,6 e p99 ≤ 25 ms): hoje está em 29,3 / 42,3.

### 12.3 Números de dano em lote (feito antes desta fatia, 2026-11-28)

Antecipado da fatia 4. `scripts/damage_numbers.gd` (`DamageNumbers`) é um pool fixo de 256
entradas, com texto moldado uma vez em `TextLine` e desenhado num único `_draw`. Substitui o
`Label` + `Tween` por acerto em `wild_enemy.gd` e `training_dummy.gd`. O visual é o mesmo:
sobe 40 px e some em 0,45 s.

Comparação com 1000 inimigos + tiro, passo fixo, duas execuções de cada:

| Versão | média (ms) | p99 (ms) | nós | draws |
|---|---|---|---|---|
| sem números (`--floaters=0`) | 29,2–30,6 | 44,7–45,8 | 3067 | 1249 |
| `Label` + `Tween` (antigo) | 32,3–32,6 | 59,4–60,4 | 3320 | 1568 |
| lote com `draw_string` (1ª versão) | 33,3–34,7 | 58,8–65,5 | 3068 | 1250 |
| **lote com `TextLine` (atual)** | **31,0–31,2** | **50,5–51,5** | 3068 | 1250 |

Lições:
- `draw_string` refaz o shaping do texto a cada frame e ficou **pior** que o `Label`. Texto que
  dura vários frames deve ser moldado uma vez (`TextLine`/`TextParagraph`).
- O ganho real é de ~1,4 ms na média e ~9 ms no p99, com ~250 nós e ~320 draw calls a menos.

### 12.4 Medições anteriores descartadas

A primeira rodada da T1, feita sem `--fixed-fps`, foi descartada:
- duas execuções idênticas diferiram em até 7 ms de média, e a contagem de nós variou entre
  2200 e 3176 por causa de gemas e bombas;
- a cena vazia medida naquele momento deu ~11 ms, mas medida de novo (nos dois modos) deu
  0,6–0,9 ms. Provavelmente havia carga externa na máquina.

Por isso, a análise de "custo fixo de HUD e mapa" daquela rodada e a conclusão "números de dano
custam 13 ms" estavam **erradas**. Os ~950 nós a mais eram gemas, não `Label`s.

### 12.5 Leitura do resultado (T10)

1. **Meta da seção 6 batida:** 1000 + tiro foi de 29,3 / p99 42,3 para **9,4 / p99 21,3 ms**.
2. **Sem tiro, a horda ficou ~3× mais barata** (13,4 → 4,6 ms com 1000) e o custo não depende
   mais de nós: 202 nós e 44 draw calls para qualquer N (antes, 2 draws por inimigo).
3. **O p99 sem tiro com 1000 (18,3 ms) é alto para a média de 4,6.** Picos de até 26 ms, que não
   aparecem com 600. Não foram isolados; suspeitos: a reconstrução do flow field (a cada 0,35 s)
   coincidindo com muitos testes de linha livre vencidos no mesmo tick, ou o `sort` das chaves
   de Y. Fica para medir com o profiler numa fatia futura.
4. **Com tiro, o resto do custo são nós de loot e projétil** (988 − 202 ≈ 790 nós com 1000):
   gemas e pickups (fatia 3) e projéteis (fatia 2), que continuam sendo um nó cada.
5. **Meta do CLAUDE.md (seção 1.6) mantida:** 1000 inimigos já cabem com folga; os ~2000
   projéteis ainda não foram testados (projéteis são nós até a fatia 2). Não há número que
   justifique mudar a meta agora.
