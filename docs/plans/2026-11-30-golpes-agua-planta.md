# Plano: golpes de Água e Planta

- Data: 2026-11-30
- Pedido original (dono): "Voltar para a run". Entre as opções, o dono escolheu
  **Golpes de Água e Planta**: mecânica e VFX próprios, como foi feito com o fogo, para que
  Squirtle e Bulbasaur fiquem tão bons de jogar quanto o Charmander.

## Resultado visível ao jogador

- Squirtle e Bulbasaur (e as linhas deles) atacam com golpes que se comportam como no web, cada
  tipo de golpe com a mecânica dele:
  - Hidrobomba é um raio;
  - Bolha estoura em leque à volta;
  - Bolha Saltitante quica entre inimigos;
  - Redemoinho prende e gira os inimigos;
  - Bola de Energia persegue;
  - Raio Solar carrega e dispara;
  - Abrir Caminho avança com o corpo.
  - Hoje, quase tudo vira um projétil simples ou um anel sem desenho.
- **Água:** jatos e gotas com brilho e reflexo, bolhas translúcidas que estouram em respingos,
  espuma, redemoinho com espiral de água.
- **Planta:** folhas que giram no ar, chicote de vinha que estala, sementes que explodem em
  brotos, bola de energia verde pulsante, raio solar com carga de luz, rastro de folhas no
  avanço.
- A horda continua leve com Squirtle ou Bulbasaur, como com o Charmander.

## Fora de escopo

- Os golpes de buff, sem ataque: Aqua Anel, Dança da Chuva, Crescimento e Campo de Grama.
- O VFX das evoluções desses golpes. Quem evolui herda o visual do golpe base com os números
  novos, como foi feito no fogo.
- VFX dos outros 15 tipos. Eles ganham as mecânicas certas do T2, mas continuam com desenho
  genérico.
- Habilidades dos iniciais além das que já existem (Torrent e Overgrow, que já valem pelo
  `pinch_type`).

Regras: `CLAUDE.md` 1.1 e 1.2 (projéteis são massa: sistema em lote com arrays tipados, pool fixo
e `MultiMeshInstance2D`), 1.3 (colisão pela grade do `Combat`), 1.4 (laço sem alocar), 1.5 (VFX no
GL Compatibility), 1.6 (medir) e 2.2 (números do web).

## 1. O que existe hoje

- `data/moves.json` (exportado do web) tem 10 golpes de Água e 12 de Planta.
  - Água: `water-gun` (projétil, golpe inicial do Squirtle), `bubble` (nova), `hydro-pump`
    (beam), `bubble-beam` (jet), `aqua-cutter` (melee), `bouncy-bubble` (bounce),
    `water-shuriken` (projétil), `whirlpool` (vortex), `aqua-ring` e `rain-dance` (buffs).
  - Planta: `vine-whip` (melee, golpe inicial do Bulbasaur), `razor-leaf`, `seed-bomb`,
    `leaf-tornado` e `bullet-seed` (projéteis), `leaf-storm` e `giga-drain` (aura),
    `energy-ball` (homing), `solar-beam` (charge), `trailblaze` (dash), `growth` e
    `grassy-terrain` (buffs).
- **Problemas do caminho genérico atual:**
  - `charmander._tick_generic`, que trata todo golpe que não é de fogo, chama `_json()` em
    `type_color.json` **a cada quadro**: lê e interpreta o arquivo por quadro.
  - `_spawn_generic` cria um `Node2D` (`generic_move.gd`) **por projétil** e duplica o
    `Dictionary` do golpe por disparo, o que fere `CLAUDE.md` 1.1 e 1.4.
  - `generic_move.gd` só conhece `projectile`, `jet`, `orbit`, `pulse`, `nova` e `aura`. O resto
    vira projétil. Não há raio, quique, perseguição, carga, avanço, redemoinho nem golpe
    corpo a corpo.
- **No web:** `js/systems/combat.js` despacha por `kind` (`fireProjectiles`, `melee`, `beam`,
  `nova`, `aura`, `dash`, `jet`, `chargeUp`, `vortex`; `homing` e `bounce` passam por
  `fireProjectiles`). Há código próprio de Planta em `js/systems/combat-grass.js` (187 linhas) e
  definições e evoluções por tipo em `js/data/moves/water.js` e `js/data/moves/grass.js`.
  - Antes de cada passo, os números e as regras de cada `kind` são lidos nesses arquivos e
    anotados aqui.

## 2. Decisões técnicas

- **`ShotSystem` em lote** (`scripts/shot_system.gd`), para tudo o que voa: `projectile`,
  `bounce`, `homing` e as bolhas da `nova`.
  - Arrays paralelos (posição, velocidade, vida, dano, raio, tipo de golpe, quiques, alvo),
    capacidade fixa e swap-remove.
  - Um `_physics_process` para todos.
  - Colisão pela grade do `Combat`, com distância ao quadrado.
  - Desenho num `MultiMeshInstance2D` por visual (gota, bolha, folha, semente, bola de energia),
    com shader e dados por instância.
  - Substitui o `generic_move.gd` para esses kinds, em todos os tipos.
- **Golpes de área** (`melee`, `beam`, `jet`, `aura`, `vortex`, `charge`, `dash`): o acerto é uma
  consulta à grade no instante do golpe, ou a cada tique enquanto dura, com as regras do web.
  - O desenho vai para uma camada de efeitos em lote por tipo (`WaterFx`, `GrassFx`), no mesmo
    molde do `FireFx` (quads em `MultiMesh`, estado em arrays).
- **Cores por tipo:** `type_color.json` é lido **uma vez**. A correção do caminho genérico vale
  para todos os tipos.
- **Dano:** as mesmas regras do fogo (ataque, STAB, `pinch` e melhorias). O cálculo é feito uma
  vez por disparo e gravado no array; nada de `Dictionary` por projétil.
- **Teste de estresse:** `stress_horde` ganha `--dex=7` (Squirtle) e `--dex=1` (Bulbasaur), com
  golpes fixos por argumento, para medir cada linha com a mesma seed.

## 3. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 ✅ | Base em lote | `ShotSystem` para `projectile`, `bounce`, `homing` e `nova`; `type_color` lido uma vez; `_spawn_generic` sem nó por tiro; números do web; medição antes e depois com Squirtle (Jato d'Água) e Bulbasaur (Folha Navalha) |
| T2 ✅ | Mecânicas de área | `melee`, `beam`, `jet`, `aura`, `vortex`, `charge` e `dash` com as regras do web (alcance, largura, tiques, puxão, carga, avanço), para todos os tipos |
| T3 ✅ | VFX de Água | 8 golpes de ataque: Jato d'Água, Bolha, Hidrobomba, Raio de Bolhas, Hidrocorte, Bolha Saltitante, Shuriken d'Água e Redemoinho |
| T4 ✅ | VFX de Planta | 10 golpes de ataque: Chicote de Vinha, Folha Navalha, Tempestade de Folhas, Gigadreno, Bomba de Sementes, Bola de Energia, Raio Solar, Tornado de Folhas, Semente Metralhadora e Abrir Caminho |
| T5 ✅ | Verificação | checks por kind (números do web, quique, perseguição, puxão, carga), estresse com as duas linhas, capturas |

## 4. Medição

- **Antes:** `stress_horde` 1000 + fogo (Charmander, referência atual) e o mesmo com Squirtle e
  Bulbasaur no caminho genérico de hoje. A segunda medição mostra o custo atual do JSON por
  quadro e dos nós por tiro.
- **Depois de cada passo:** as mesmas três. Meta: Squirtle e Bulbasaur no máximo no custo do
  Charmander com o fogo completo, com as mesmas mortes entre execuções repetidas.
- GPU livre (`nvidia-smi` sem `0x24`), na tomada, 2 execuções por caso.

## 5. Critérios de aceite

1. Cada um dos 18 golpes de ataque de Água e Planta usa a mecânica do `kind` com os números do
   web. Os checks conferem pelo menos dano, recarga, alcance ou raio e a regra própria (quique,
   perseguição, puxão, carga).
2. Nenhum projétil é nó: `projectile`, `bounce`, `homing` e as bolhas da `nova` vivem no
   `ShotSystem`. `_tick_generic` não lê arquivo nem aloca por quadro.
3. Os 18 golpes têm visual próprio, conferido em capturas.
4. O estresse com Squirtle e Bulbasaur fica no máximo no custo do Charmander, com as mesmas
   mortes entre execuções.
5. Os checks passam, inclusive os do fogo.

## 6. Perguntas abertas para o dono

- **Q1 — Ordem:** começar pela base e pelas mecânicas (T1 e T2), que beneficiam os 18 tipos, e
  depois o visual? Ou começar pelo visual da Água (T3) por cima do caminho atual, para ver o
  resultado antes?
- **Q2 — Buffs:** os 4 buffs (Aqua Anel, Dança da Chuva, Crescimento, Campo de Grama) ficam fora.
  Quer incluí-los nesta fatia?

## 7. Registro

O dono aprovou o plano sem responder às perguntas. Seguem os padrões propostos: Q1 com a base e as
mecânicas primeiro e Q2 com os buffs fora.

### T1 — base em lote (2026-11-30) ✅

**Regras do web portadas** (`js/systems/combat.js` `fireProjectiles`, `nova`, `spawnPin`,
`rebound`, `pierceOf`, `payload`; `js/entities/projectile.js` `update`; `combat-grass.js`
`seedBlast`, `impactEnd`):

- **Nascimento.** A 3 px na mira, com tremor de ±0,03 rad.
  - `count` tiros abertos em `(i/(n−1) − 0,5) · spread · n`.
  - `nova`: `max(3, count)` tiros em volta, com tremor de ±0,06 rad.
  - `hitsMin`/`hitsMax`: entre os dois, um disparo a cada 0,08 s (`spawnPin`).
- **Perseguição (`homing`).** Sem alvo vivo, procura o mais perto a até 340 px a cada 0,1 s.
  Com alvo, `damp(v, dir · |v|, homing, dt)`.
- **Colisão varrida.** Segmento do passo anterior contra `raio do tiro + raio do alvo`.
  - Cada alvo uma vez; com `tick`, de novo depois do intervalo (Tornado de Folhas, 0,28 s).
- **Ao acertar.**
  - Quique (`bounce`): o mais perto a até 220 px ainda não atingido; o tiro volta 0,5 s na vida.
  - Perfuração (`pierce`): continua.
  - Senão, o fim. A Bomba de Sementes (`blast`) explode em `radius` × área do jogador, com 75%
    nos vizinhos quando há alvo direto e 100% quando expira sem acertar.
- **Fora da vista** com 260 px de margem, o tiro some.

**`ShotSystem`** (`scripts/shot_system.gd`, `class_name`, um por mundo, sob demanda):
- arrays paralelos, capacidade 2048 (meta do `CLAUDE.md`: ~2000 projéteis) e swap-remove;
- acertos num anel de 8 por tiro;
- rajadas numa fila tipada;
- um `_physics_process`;
- desenho num `MultiMeshInstance2D` com buffer escrito direto e uma chamada
  `RenderingServer.multimesh_set_buffer` por quadro, com `custom_aabb` do mapa (o achado da
  horda);
- shader provisório `shaders/shot_blob.gdshader` (disco com brilho, na cor do tipo); o visual por
  golpe entra no T3 e no T4;
- novo stream `Rng.combat` (`rng.gd`) para o tremor da mira e as rajadas.

**Jogador** (`charmander.gd`):
- `projectile`, `bounce`, `homing` e `nova` de qualquer tipo que não seja fogo vão para o
  `ShotSystem`. Os de área seguem no `generic_move.gd` até o T2.
- **Corrigido:** `_tick_generic` lia e interpretava `type_color.json` a cada quadro. Agora as cores
  são lidas uma vez.
- **Corrigido:** `_single_type()` relia o `pokedex.json` inteiro a cada disparo. Agora fica
  guardado por espécie.

**Desvios.**
- A lentidão da Bolha (`slow`) não entra: a horda do port não tem lentidão.
- O raio da explosão usa a área do jogador (`radius_mul`), como `rad()` do web faz com golpes de
  área.

**Bolha mais fraca, como no web.** A Bolha genérica antiga era um anel que feria **todos** os
inimigos em volta a cada 0,34 s. No web são 8 bolhas, uma por inimigo, e é o que entrou. Por
isso as mortes do Squirtle e do Bulbasaur antes e depois não se comparam: era um golpe de área
gratuito.

**Estresse:**
- `--dex=N` joga com outro Pokémon.
- `--aim=auto` força a mira no inimigo. Ficou redundante: a cena já desliga a mira pelo mouse.

**Medições** (na tomada, perfil `performance`, GPU livre, 2 execuções):

| Caso | antes | depois |
| --- | --- | --- |
| Charmander (fogo), horda 1000 | 9,58–9,87 ms, 7647 mortes | 9,23–9,28 ms, 7647 mortes (inalterado) |
| Squirtle, Jato d'Água + Bolha | 9,97–10,28 ms, 1007 nós (um por tiro), 8383 mortes (anel genérico) | 4,87–4,89 ms, 174 nós, 27 mortes (bolhas do web) |
| Bulbasaur, Chicote + Folha Navalha | 5,08–5,25 ms, 10 mortes | 4,77–4,98 ms, 13 mortes (o Chicote segue genérico até o T2) |
| `bench_shots`: 1000 inimigos parados + 2000 tiros voando (novo `tools/bench_shots.gd`) | — | sem tiros 8,67–8,74 ms; com 2000 vivos 12,32–12,38 ms (+3,6 ms, ~1,8 µs por tiro) |

- A primeira versão desenhava com 3 chamadas por tiro e tinha pool de 1024: +2,3 ms com 1024
  tiros. O buffer único e o pool de 2048 levaram aos números da tabela.
- O primeiro `bench_shots` (perfuração 999 no meio da horda) media o dano em massa com os números
  de dano: 152 ms. Foi descartado como teste do sistema.

**Check novo `tools/check_shots_t1.gd`:**
- Jato d'Água perfura 1 e acerta exatamente 2 em fila;
- Bolha Saltitante quica e acerta 4 espalhados;
- Bola de Energia, disparada de lado, faz a curva e acerta. Disparada exatamente de costas, a
  velocidade cai a zero, como no web, onde a mira sempre aponta para um inimigo;
- Bomba de Sementes: 20 no alvo direto, 15 no vizinho;
- Semente Metralhadora: entre 2 e 4 acertos;
- Tornado de Folhas repete o acerto;
- Bolha solta 8;
- 10 disparos no mesmo quadro não criam nó.

**Verificação:** 46 de 46 checks passam (4 execuções seguidas do `check_shots_t1`); captura das
bolhas e do Jato conferida.

### T2 — mecânicas de área (2026-11-30) ✅

**Regras do web portadas** (`js/systems/combat.js`, salvo indicação):

- **`melee`** (`meleeStrike`; `aquaCutter` no golpe base é o mesmo): arco de `arc` rad à frente,
  alcance `radius`.
- **Chicote de Vinha** (`combat-grass.js` `vineWhip`): dois cipós retos de `radius`, afastados
  `6 + 0,3·w` e abrindo 6 px; acerta quem está a `w/2 + raio` do segmento, uma vez.
- **`beam`**: raio de `radius` cortado na primeira parede, testada a cada 8 px; acerta na faixa
  `width`. O Raio Solar dá 45%.
- **`aura`**: tudo a até `radius` × área em volta. `drain` cura até 6 por pulso, como no web
  (nenhum golpe de Água ou Planta do port tem `drain`).
- **`dash`**: avança `radius` na mira até a parede, fere quem cruzou a faixa `width` (34 px por
  padrão) e dá 0,3 s sem dano (`_hurt_cd`).
- **Abrir Caminho** (`combat-grass.js` `trailblaze`): avança até o inimigo mais perto + 10 px
  (no máximo `dist` 175). Quem é atropelado leva 80%; a explosão de `radius` no fim dá 100% em
  quem não foi atropelado.
- **`jet`** (`jet`, `jetStrike`): chorro a partir da boca (corpo + 14 px), que segue a mira por
  `dur` s e fere a cada `rate` s. Um por golpe; lançar de novo renova.
- **`charge`** (`chargeUp` e o tique `charge`): carrega `charge` s e dispara o `beam`. O Raio
  Solar segue `dur` s acertando a cada 0,12 s. Um por golpe.
- **`vortex`** (`vortex` e o tique `vortex`): nasce no inimigo mais perto (alcance 300) ou 120 px
  à frente.
  - Puxa quem está a até 1,4 × raio a `pull` px/s (chefe a 25%) e fere a cada 0,4 s.
  - No máximo 2 por jogador: o mais velho some.

**`AreaSystem`** (`scripts/area_system.gd`, `class_name`, um por mundo, sob demanda):
- golpes instantâneos acertam na hora;
- jato, carga e redemoinho vivem em arrays pequenos (capacidade 32);
- um `_draw` provisório (arco, faixa e anel na cor do tipo; marcas em arrays, capacidade 64).
  O visual por golpe vem no T3 e no T4.
- **`Combat`** ganhou `displace(ref, delta)`, que move alvo da horda ou nó, e `is_heavy(ref)`
  (grupo `boss`).

**Jogador:** `melee`, `beam`, `aura`, `dash`, `jet`, `charge` e `vortex` vão para o
`AreaSystem`.
- Golpes `buff` não saem mais. Antes caíam no genérico como projétil: um defeito antigo.
- Os kinds que nenhum sistema cobre ainda (`orbit`, `pulse`, `meteor`, `mine`, `spin`, `stun`,
  `shove`, `chain`, `turret`, `gust`, `cone`, `trail`, `boomerang`, `sting`, `sweep`, `quake`)
  seguem no `generic_move.gd`. Nenhum é de Água ou Planta.

**Desvios.**
- O empurrão dos golpes (`knock`) não entra, por enquanto: o `Combat` do port não empurra.
- O comprimento e a largura do `jet` usam `radius` e `width` direto. O web os deriva do
  desenho da chama (`jetMetrics`).
- A área do jogador (`radius_mul`) vale para `aura`, `vortex` e as explosões. O web só a aplica a
  golpes com a etiqueta `area`, que os dados do port não trazem.
- As evoluções com regra própria (Chicote em arco, Hidrocorte nos dois lados) ainda não têm
  mecânica própria. Usam a do golpe base com os números evoluídos.

**Checks:**
- Novo `tools/check_areas_t2.gd`:
  - Hidrocorte: frente sim; costas e longe não;
  - Chicote: eixo sim; 46 px de lado e 140 à frente não;
  - Hidrobomba: 50 e 200 sim; lado e 280 não;
  - Tempestade de Folhas: 60 em qualquer lado sim; 130 não;
  - Abrir Caminho: 80% no caminho, 100% na explosão, nada longe;
  - Raio de Bolhas: 5 a 7 tiques em 0,5 s;
  - Raio Solar: nada antes da carga, depois 3 a 5 acertos de 4 (45% de 10, que a horda arredonda
    para 4);
  - Redemoinho puxa e fere de novo, no máximo 2.
  - Passou 8 de 8 com a fase fácil removida e a seed fixa. Antes, falhou 1 vez em 10: o
    Redemoinho nascia num inimigo solto pela fase fácil.
- **`check_title_t8`:** o Chicote do Bulbasaur agora é conferido pelo `AreaSystem`, e não pelo
  `generic_move`.

**Medições** (na tomada, perfil `performance`, GPU livre):

| Caso | média | mortes | nós |
| --- | --- | --- | --- |
| Charmander (fogo) | 9,15 ms | 7647 | 924 |
| Bulbasaur, Chicote + Folha Navalha (2×) | 8,86–8,97 ms | 7893 | 901 |
| Bulbasaur, Chicote + Tempestade de Folhas | 9,77 ms | 9476 | 1114 |
| Squirtle, Jato d'Água + Redemoinho | 9,42 ms | 8305 | 996 |

- No T1, o Bulbasaur matava 13 em toda a medição, porque o Chicote ainda era genérico. Agora ele
  mata como o Charmander, a um custo parecido.
- Os nós a mais são as gemas de XP dos abates (nós, como antes), não os golpes.
- Os casos de Bulbasaur e Squirtle ficam no máximo no custo do Charmander; a Tempestade de
  Folhas fica 0,6 ms acima, com 24% mais mortes.

**Verificação:** 47 de 47 checks passam.

### T3 — VFX de Água (2026-11-30) ✅

**Paleta do web** (`js/entities/vfx.js`, `water`): `#0f2f78` contorno, `#1f56c4` escuro,
`#3d8bff` médio, `#8ccaff` claro e `#eaf7ff` brilho. Os shaders quantizam em 5 tons com pontilhado
4×4 e alfa em degraus (`stepA` do web), para ficar na pixel art.

**Tiros** (`shaders/shot_blob.gdshader`, `ShotSystem.LOOK_OF` no `INSTANCE_CUSTOM.w`):
- Jato d'Água: gota com cabeça redonda, cauda afinando e brilho;
- Bolha e Bolha Saltitante: película clara na borda, centro translúcido, reflexo e leve tremida;
- Shuriken d'Água: estrela de 4 pontas girando;
- os outros tipos seguem com o disco genérico.

**Fim do tiro:** respingo da gota e da estrela ao acertar; a bolha estoura ao acertar, ao quicar e
ao acabar (`projectile.js` `p.pop` → `bubblePop`).

**Efeitos de área**, em duas camadas novas do `FireFx` (ar z 3, chão z −2) com
`shaders/fx_water.gdshader`. A máquina em lote do fogo foi reaproveitada, sem duplicar sistema:
- respingo: clarão e 7 gotas em arco;
- estouro de bolha: película que vira arcos e gotículas;
- Hidrobomba: coluna com fluxo, borda de espuma e borrifo na ponta, mais um respingo no fim;
- Raio de Bolhas: cone com bolhas que correm e brilho, renovado a cada tique do jato;
- Hidrocorte: lâmina que se forma, varre o arco e se desfaz;
- Redemoinho: funil em espiral no chão, por baixo dos inimigos, com espuma na borda, durante a
  vida do redemoinho.

As referências de desenho são `js/entities/vfx-water.js` (`hydroBeam`, `bubbleCone`,
`drawWhirlpool`, `waterBlade`, `bubblePop`). O desenho foi refeito em shader, sem copiar os
traços do canvas.

**Capturas:** `docs/plans/golpes-agua-capturas.png` (Bolha, Hidrobomba, Raio de Bolhas,
Hidrocorte, Shuriken). O Redemoinho e a Bolha Saltitante foram conferidos em quadros inteiros
separados.

**Medições** (na tomada, perfil `performance`, GPU livre, 2 execuções):

| Caso | média | mortes |
| --- | --- | --- |
| Squirtle, Jato + Redemoinho | 9,48–9,56 ms (T2: 9,42) | 8305 |
| Squirtle, Jato + Hidrobomba | 8,84–8,88 ms | 7525 |
| Squirtle, Jato + Raio de Bolhas | 9,04–9,09 ms | 7544 |
| Squirtle, Jato + Bolha | 4,95–5,01 ms | 27 |
| `bench_shots`, 2000 gotas voando | 12,47–12,60 ms (T1, disco: 12,32–12,38) | — |

- Todos no máximo no custo do Charmander (9,15–9,28 ms).
- Mortes iguais entre execuções: o visual não muda a run.
- Nós: +7 (o `FireFx` e as suas 6 camadas, que agora nascem também com o Squirtle).

**Verificação:** 47 de 47 checks passam.

### T4 — VFX de Planta (2026-11-30) ✅

**Paletas do web:**
- `js/entities/vfx.js` `grass`: `#14400f`, `#24721e`, `#45b23c`, `#97e36c`, `#eaffd0`;
- `vfx-grass.js` `POLLEN`: `#a8b83a`, `#dbe85a`, `#f7e45c`, `#fff6b0`;
- luz quente e miolo branco no Raio Solar (no web, `sunbeam` com paleta de fogo).

Mesma quantização em tons com pontilhado e alfa em degraus da Água.

**Tiros** (`shot_blob.gdshader`, `ShotSystem.LOOK_OF`):
- Folha Navalha: folha em losango com nervura, girando;
- Bomba de Sementes: casca marrom com broto verde;
- Semente Metralhadora: semente pequena com brilho;
- Bola de Energia: núcleo claro, anel verde pulsando e halo;
- Tornado de Folhas: espiral verde girando.

**Fim do tiro:** folhas voando no acerto da Folha Navalha e da Semente Metralhadora; clarão e anel
da Bola de Energia (`energyBurst`); nuvem de pólen do tamanho da explosão da Bomba de Sementes
(`pollenBurst`), no acerto e no fim.

**Efeitos de área**, em mais duas camadas do `FireFx` (ar z 3, chão z −2) com
`shaders/fx_grass.gdshader`:
- Chicote de Vinha: cada cipó estala, ondula com folhinhas e recolhe em 0,42 s (`FX.vine`);
- Tempestade de Folhas: anel de folhas girando que se abre (`leafStorm`);
- Gigadreno: anel que se fecha e motas verdes vindo para o dono;
- Raio Solar: halo quente que se fecha na carga (`sunCharge`) e faixa larga de luz com miolo
  branco, bordas verdes e faíscas, acesa por `dur` + 0,1 s (`sunbeam`);
- Abrir Caminho: grama alta clara e folhas soltas no caminho (`grassTrail`), mais a explosão de
  folhas e tufos no fim (`grassBurst`). A primeira versão do rastro era verde sobre grama verde e
  sumia; ganhou tons claros e folhas.

**`check_title_t8`:** o Chicote passou a ser conferido pelo registro do golpe no `AreaSystem`. O
desenho foi para o `FireFx`, então não há mais marca provisória para olhar.

**Capturas:**
- `docs/plans/golpes-planta-capturas.png`: os 9 golpes no estresse;
- `docs/plans/golpes-planta-capturas-2.png`: Gigadreno e Abrir Caminho, numa captura dirigida
  com poucos inimigos, porque na horda cheia não se viam.

**Medições** (na tomada, perfil `performance`, GPU livre, 2 execuções):

| Caso | média | mortes |
| --- | --- | --- |
| Bulbasaur, Chicote + Folha Navalha | 8,79–8,80 ms (T2: 8,86–8,97) | 7893 |
| Bulbasaur, Chicote + Tempestade de Folhas | 9,52–9,63 ms (T2: 9,77) | 9476 |
| Bulbasaur, Chicote + Raio Solar | 9,30–9,35 ms | 8330 |
| Bulbasaur, Chicote + Bomba de Sementes | 9,36–9,38 ms | 8641 |
| Charmander (fogo), referência | 9,11 ms | 7647 |

- A Folha Navalha fica abaixo do Charmander.
- Tempestade de Folhas, Raio Solar e Bomba de Sementes ficam 0,2 a 0,5 ms acima, com 9% a 24% mais
  mortes, isto é, mais gemas e números de dano. É o mesmo custo por abate.
- O visual não mudou a run: as mortes são iguais às do T2 nos casos repetidos.

**Verificação:** 47 de 47 checks passam.

### T5 — verificação (2026-11-30) ✅

**Checks completados:**
- `check_shots_t1` ganhou a Folha Navalha (perfura 2: a folha da fila acerta 3) e o Shuriken
  d'Água (2 a 3 disparos).
- `check_areas_t2` ganhou o Gigadreno (aura de 76 px).
- Os 18 golpes de ataque agora têm caso próprio num check.
- Os dois passaram 3 de 3 seguidos.

**Medição final** (na tomada, perfil `performance`, GPU livre com motivo `0x1`, 2 execuções):

| Caso | média | p99 | mortes |
| --- | --- | --- | --- |
| Charmander (fogo), referência | 9,11–9,16 ms | 17,9 | 7647 |
| Squirtle, Jato d'Água + Raio de Bolhas | 9,14–9,15 ms | 18,3–18,4 | 7544 |
| Bulbasaur, Chicote de Vinha + Folha Navalha | 9,09–9,14 ms | 18,6–19,2 | 7893 |
| `bench_shots`: 1000 inimigos + 2000 gotas voando | 12,13–12,23 ms (sem tiros: 8,78–8,89) | — | — |

**Critérios de aceite:**

| # | Critério | Situação | Como foi conferido |
| --- | --- | --- | --- |
| 1 | 18 golpes com a mecânica do `kind` e os números do web | ✅ com desvios | `check_shots_t1`: Jato d'Água, Bolha, Bolha Saltitante, Shuriken d'Água, Folha Navalha, Bomba de Sementes, Bola de Energia, Tornado de Folhas, Semente Metralhadora. `check_areas_t2`: Hidrocorte, Chicote de Vinha, Hidrobomba, Tempestade de Folhas, Gigadreno, Abrir Caminho, Raio de Bolhas, Raio Solar, Redemoinho. Desvios (T1, T2): sem lentidão da Bolha e do Raio de Bolhas; sem empurrão; `jet` com `radius` e `width` direto; evoluções com regra própria usam a mecânica base |
| 2 | Nenhum projétil é nó; `_tick_generic` não lê arquivo nem aloca por quadro | ✅ | `check_shots_t1` (10 disparos sem nó novo). Por leitura do código: as cores dos tipos são lidas uma vez (`charmander.gd:431`, dentro de `if _type_colors.is_empty()`) e o tipo único fica guardado por espécie. O `generic_move.gd` só sobra para kinds que nenhum golpe de Água ou Planta usa |
| 3 | Os 18 golpes com visual próprio, em capturas | ✅ | `docs/plans/golpes-agua-capturas.png`, `golpes-planta-capturas.png`, `golpes-planta-capturas-2.png` e quadros inteiros do Redemoinho e da Bolha Saltitante (T3). **Só quadros parados:** o movimento (fluxo, giro, estalo) não foi conferido jogando |
| 4 | Estresse das duas linhas no máximo no custo do Charmander, mortes iguais entre execuções | ✅ | tabela acima: Squirtle e Bulbasaur 9,09–9,15 ms contra 9,11–9,16 ms, com mortes idênticas nas duas execuções. Golpes que matam mais (Tempestade, Raio Solar, Bomba de Sementes) ficam até 0,5 ms acima, pelo custo dos abates (T4) |
| 5 | Checks passam, inclusive os do fogo | ✅ | 47 de 47 |

**Também visto:** o `user://` do jogo tem `save.json` e `settings.cfg` de 29/11 às 21:47, com
tela cheia e contador de FPS ligados, 600 moedas (500 + 100 da conquista "Primeiro parceiro").
Vieram de uma sessão real do dono depois do reinício, não dos testes. Confirma, na prática, que
o save e os ajustes gravam (pendência das fatias de persistência e do acampamento).
