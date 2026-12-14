# Elite 4: golpes com identidade por integrante e por Pokémon (2026-12-12)

Situação: **E0 concluída em 2026-12-12** (infraestrutura, ver §12). **E1 (Lorelei, lógica e dados) concluída em
2026-12-12** (ver §13). **E1v (visual da Lorelei) concluída em 2026-12-12** (ver §14). Bruno: E2, E2v e E2w (§15 a §17).
**E3 (Agatha, lógica e dados) em 2026-12-13** (ver §18) e E3v (§19). **E4 (Lance, lógica e dados) em 2026-12-13** (ver §20; o
visual E4v vem depois). Nenhum Pokémon da Liga usa mais o sorteio antigo. O dono aprovou todas as
recomendações do §10 (P1 a P8). Depende da fatia `2026-12-11-elite-four.md`, que já está jogável.

## Pedido original

O dono jogou Lorelei e Bruno. Pareceu que todos os Pokémon tinham os mesmos ataques e que nada lembrava a tipagem.
"Cada batalha precisa ser única e obrigar o jogador a se adaptar, perder, aprender e voltar." A dificuldade continua
**alta**.

## Resultado visível ao jogador

- Cada integrante tem uma **regra própria** que vale para a equipe toda e se aprende numa luta:
  - **Lorelei**: o gelo acumula no jogador e no chão.
  - **Bruno**: os ataques vêm em combos com ritmo e terminam numa janela de punição.
  - **Agatha**: algumas telegrafias são falsas, mas a verdadeira sempre tem um sinal visível.
  - **Lance**: ataca do céu. O Hiper-raio deixa o Pokémon em recarga e a Fúria do Dragão causa dano fixo.
- Cada Pokémon tem um **kit fixo** de 3 a 5 golpes da espécie, com nome, forma e ritmo próprios. Os golpes
  aparecem conforme a barra de vida (fases 1, 2 e 3). Os ases têm um golpe final que só sai na fúria.
- A mesma seed e o mesmo ponto da luta dão o mesmo repertório. Quem perde volta sabendo o que vem.
- Cada golpe tem uma telegrafia própria em pixel art, distinta das demais, com tempo de reação justo
  (≥ 0,45 s). Os golpes grandes mostram também o tempo restante.

## Fora de escopo

- Ginásios comuns. A infraestrutura nova serve para eles, mas a troca seria outra fatia.
- Lendários e Mewtwo. Só a extração de código compartilhado entra aqui, sem mudar o comportamento deles.
- Rival e campeão. Hoje a Liga termina no Dragonite de Lance (`docs/plans/2026-12-11-elite-four.md`) e não existe
  quinta luta.
- Novas folhas de sprite. As fichas da Liga têm só `Idle`, `Walk`, `Shoot` e `Charge` em
  `assets/pokemon/<dex>/`. Os quadros do corpo saem dessas quatro animações, de tinta e de partículas.
- Músicas e sons novos. Usar o `Sfx` existente.
- Horda, eventos de câmara (`arena_league.gd`, `league_halls.json`) e elenco selvagem.

---

## 1. Como a Elite 4 funciona hoje (código lido)

### 1.1 Fluxo

- `data/elite_four.json` traz quatro `leaders`. Cada um tem `waves` (horda) e `team` (cinco Pokémon). Cada Pokémon traz
  `hp`, `spd`, `touch`, `scale`, `radius_k` e `moves: {slots, every, dmg}`. Na raiz ficam `bars: 3` e
  `bar_bonus: 0.08`.
- `scripts/gyms.gd` `_load_league()` reaproveita a ficha de ginásio (`_gym_from`). Cada câmara vira um `Gyms.Gym` com
  `league_stage` de 0 a 3. Cada membro recebe `bars = 3`, `bars_before = j × 3` e `bar_bonus = 0,08`.
- `scripts/gym_battle.gd` `_spawn()` cria o corpo (`WildEnemy`) com o cérebro `GymMon` (`scripts/gym_mon.gd`). Os
  multiplicadores são `dmg_k = boss_dmg_mul × ameaça` e `cd_k = boss_cd_mul`. A ameaça da Liga é **1,4**
  (`data/regions.json`).
- O cérebro é o mesmo dos ginásios. A Liga não tem código de golpe próprio. `arena_league.gd` cuida só do evento
  periódico da câmara.

### 1.2 Como cada Pokémon escolhe os golpes (`GymMon`)

1. `_roll_moves()` chama `Gyms.pool_of(member)`. Essa função junta **todos os golpes dos tipos do Pokémon** em
   `data/gym_moves.json` `types.<tipo>`, a mesma lista usada pelos ginásios. Depois sorteia `slots` golpes com
   `Rng.elite`. Nada depende da espécie, do integrante ou da posição na equipe.
2. `_roll_level()` devolve **sempre o nível 5** quando `bars > 1`, o que vale para todos na Liga. Por isso todo
   golpe sai com dano ×1,6, +2 na quantidade, tamanho ×1,3 e aviso ×0,9 (`levels` de `gym_moves.json`).
3. `_pick()` sorteia um golpe sem repetir o anterior. Só o último golpe do ás fica `rage_only` e sai na fúria, abaixo
   de 50%.
4. `_cast()` e `_spawn()` traduzem o golpe num dos **13 padrões genéricos**: `fan`, `beam`, `cone`, `burst`, `rain`,
   `nova`, `pulse`, `mines`, `vortex`, `quake`, `spin`, `homing` e `dash`. Os perigos vão para `LegendHazards`.
5. `_update_bars()` aplica +8% de dano e de frequência a cada barra perdida. A conta é **cumulativa na equipe**
   (`lost = bars_before + bars − left`). O primeiro Pokémon começa em ×1,00 e o ás em ×1,96, chegando a ×2,12.
6. O visual vem de `GymMon._mark()`, com skin `SK_GYM0 + tipo do golpe`, desenhada na família
   `shaders/gym_hazard.gdshader`. É **um estilo por tipo**, não por golpe.

### 1.3 Números atuais por Pokémon

Dano efetivo por golpe = `moves.dmg × k × 1,6 (nível 5) × 1,4 (ameaça)` × dificuldade × fator de barras. A tabela
usa a dificuldade Normal. "Pausa real" é `every ÷ fator de barras` na entrada do Pokémon. A fúria do ás ainda
multiplica por 0,6.

| Integrante | Pokémon | Tipos | Golpes possíveis (padrões distintos) | Sorteados | Dano × k | Barras | Pausa real |
|---|---|---|---|---|---|---|---|
| Lorelei | Dewgong | Água/Gelo | 14 (9) | 4 | 15,7 | ×1,00–1,16 | 2,40 s |
| | Cloyster | Água/Gelo | 14 (9) | 4 | 15,7 | ×1,24–1,40 | 1,94 s |
| | Slowbro | Água/Psíquico | 16 (10) | 4 | 15,7 | ×1,48–1,64 | 1,62 s |
| | Jynx | Gelo/Psíquico | 16 (11) | 4 | 15,7 | ×1,72–1,88 | 1,40 s |
| | Lapras (ás) | Água/Gelo | 14 (9) | 5 | 15,7 | ×1,96–2,12 | 1,22 s (fúria 0,73 s) |
| Bruno | Onix | Pedra/Terra | 17 (12) | 4 | 17,9 | ×1,00–1,16 | 2,30 s |
| | Hitmonchan | Lutador | **6** (6) | 4 | 17,9 | ×1,24–1,40 | 1,85 s |
| | Hitmonlee | Lutador | **6** (6) | 4 | 17,9 | ×1,48–1,64 | 1,55 s |
| | Onix | Pedra/Terra | 17 (12) | 4 | 17,9 | ×1,72–1,88 | 1,34 s |
| | Machamp (ás) | Lutador | **6** (6) | **5** | 17,9 | ×1,96–2,12 | 1,17 s (fúria 0,70 s) |
| Agatha | Gengar | Fantasma/Veneno | 13 (9) | 4 | 20,2 | ×1,00–1,16 | 2,20 s |
| | Golbat | Veneno/Voador | 13 (10) | 4 | 20,2 | ×1,24–1,40 | 1,77 s |
| | Haunter | Fantasma/Veneno | 13 (9) | 4 | 20,2 | ×1,48–1,64 | 1,49 s |
| | Arbok | Veneno | 7 (6) | 4 | 20,2 | ×1,72–1,88 | 1,28 s |
| | Gengar (ás) | Fantasma/Veneno | 13 (9) | 5 | 20,2 | ×1,96–2,12 | 1,12 s (fúria 0,67 s) |
| Lance | Gyarados | Água/Voador | 13 (8) | 4 | 22,4 | ×1,00–1,16 | 2,10 s |
| | Dragonair | Dragão | **6** (6) | 4 | 22,4 | ×1,24–1,40 | 1,69 s |
| | Dragonair | Dragão | **6** (6) | 4 | 22,4 | ×1,48–1,64 | 1,42 s |
| | Aerodactyl | Pedra/Voador | 14 (10) | 4 | 22,4 | ×1,72–1,88 | 1,22 s |
| | Dragonite (ás) | Dragão/Voador | 12 (8) | 5 | 22,4 | ×1,96–2,12 | 1,07 s (fúria 0,64 s) |

Toque: de 14 a 28 × `dmg_k`. Os golpes têm 30% de dano real (`balance.json` `boss.true_frac`) e a regeneração pausa
por 3 s após dano (`boss.regen_pause`). O dano que cada membro recebe por acerto tem teto de 1% da vida máxima
(`gyms.json` `frame.hit_cap_pct`, `WildEnemy.hurt`).

Para comparar:

- **Ginásios** (`data/gyms.json`): `dmg` de 11 a 14, `every` 1,7 e ás 1,4, nível sorteado de 1 a 3 (ás de 3 a 5),
  ameaça de 0,9 a 1,3. O ás de Giovanni dá cerca de 13 × 1,4 × 1,3 ≈ 23,7 × k a cada 1,4 s.
- **Lendários** (`data/legend_attacks.json`, `rift_system.gd`): `power ≈ 18 + t/40`, cerca de 33 aos 10 min,
  × k de 0,5 a 1,4. Fases ×1,12 e ×1,2, pausas de 2,4, 1,9 e 1,45 s, aviso de 0,5 a 1,3 s × `tele_k`.

### 1.4 Causa raiz da repetição

1. **O sorteio é por tipo, não por espécie nem por integrante.** `Gyms.pool_of` junta as listas de tipo de
   `gym_moves.json`, as mesmas dos ginásios.
   - Hitmonchan, Hitmonlee e Machamp saem da **mesma lista de 6** golpes de Lutador. Sorteando 4, 4 e 5, dois deles
     dividem em média 2,7 golpes. O Machamp tem 5 dos 6.
   - Dewgong, Cloyster e Lapras saem da mesma lista de 14 golpes de Água e Gelo.
   - Os dois Dragonair sorteiam da mesma lista de 6.
2. **Só existem 13 geometrias em todo o jogo.** Cada golpe de tipo é um apelido para um dos 13 padrões, com números
   quase iguais. Exemplos:
   - Estilhaço de Gelo, Esfera de Aura, Corte Aéreo e Psicocorte são `fan` de 3 linhas, `spread` 0,2–0,22 e `len` 440.
   - Todo `cone` tem k de 0,8 a 0,9 e todo `dash` tem k de 1,8 a 2,2.
   - Entre Água e Gelo, 4 dos 14 golpes são `fan`.
   Dois tipos diferentes desenham a mesma forma.
3. **O visual é por tipo.** `SK_GYM0 + tipo` faz Raio de Gelo, Nevasca e Granizo terem o mesmo motivo. Só mudam a
   forma genérica e a cor. O nome do golpe nunca aparece na tela, porque `Move.name` não é exibido em lugar nenhum.
4. **Na Liga, tudo é igual por construção.**
   - Nível fixo 5: todo lançamento tem o mesmo tamanho e a mesma quantidade.
   - Mesmos `every` e `dmg` para os cinco Pokémon do integrante.
   - Um golpe isolado por vez, sem combo, janela de punição ou fase por vida. Só a fúria genérica do ás muda isso.
   - O corpo só anda até o jogador, para durante o aviso e às vezes investe.
5. **O sorteio muda a cada entrada** (`Rng.elite`). Mesmo um kit bom não poderia ser aprendido, porque a próxima
   tentativa traz outro repertório.
6. **A pressão cresce por cadência, não por leitura.** O fator de barras chega a ×2,12. Somado à fúria, o ás ataca a
   cada 0,64–0,73 s. A dificuldade vira volume de perigos genéricos, não padrões para aprender.

O que já é temático: o evento de câmara (`arena_league.gd` + `league_halls.json`) e o piso e o relevo de cada câmara.

---

## 2. Catálogo que já existe (reaproveitar antes de criar)

### 2.1 Primitivas de perigo (`scripts/legend_hazards.gd`)

- Tipos: `LINE`, `CIRCLE`, `CONE`, `RING` (com abertura) e `BOLT`. Ciclo: atraso → aviso (não fere) → golpe → some.
- Flags:
  - `F_BLOCK`: para em bloqueador.
  - `F_ZONE`: tique de 0,5 s.
  - `F_PULL`: puxa com força `thick`. **Com `thick` negativo, empurra, sem código novo.**
  - `F_AIM`: a mira segue até `ring0` s antes do golpe.
  - `F_HOME`: a bola persegue.
  - `F_TRAIL`: deixa poças.
- `spin` gira linha, cone e bola. `vel` move qualquer perigo, inclusive uma **linha que anda como parede**.
- `add_blocker` cria bloqueadores temporários: cristais da Ruptura e da Barreira.
- Pool fixo de 160, swap-remove, um `_physics_process` e um `_draw`. Arte: `LegendHazardArt`, com 64 slots
  desenhados por quadro e **uma família de shader por canvas item**, escolhida pela faixa da skin em `family_of`. Uma
  skin de lendário funciona num `GymHazards`, porque a família vem da skin e não do dono.
- Dano: `hurt(dmg, src, cat, type_a, -1, _true_frac)`.

### 2.2 Ataques compostos dos lendários (`scripts/legend_brain.gd`, `data/legend_attacks.json`)

| Cast | O que faz | Skin | Reuso proposto |
|---|---|---|---|
| `blizzard` | cone que gira depois de travar a mira | `SK_BLIZZARD` | Nevasca do Lapras |
| `shards` | ondas radiais de bolas com a abertura girando | `SK_SHARD` | Canhão de Espinhos do Cloyster |
| `twisters` | zonas que andam e puxam | `SK_TWISTER` | Tornado do Gyarados e do Dragonair 2 |
| `spikes` + `freeze` | 4 setores com 1 seguro e anel que fecha com abertura | `SK_SPIKE`/`SK_FREEZE` | Zero Absoluto do Lapras e Olhar Malicioso do Haunter, só o anel |
| `thunder` | 5 raios no jogador, a cada 0,5 s | `SK_THUNDER` | Trovão do Dragonite |
| `drill` / `decoys` | investida rápida pela pista, troca de posição | `SK_DRILL` / `SK_DECOY` | Duplicata do Gengar |
| `shadow_ball` | salvas intercaladas | `SK_SHADOW_BALL` | Bola Sombria do Gengar ás |
| `psychic` (marcas) | círculos com antecipação do movimento | `SK_PSYCHIC` | Previsão do Slowbro e Soco Dinâmico do Machamp |
| `clones` | linhas saindo dos flancos | `SK_CLONE` | Desfile Fantasma e Velocidade Extrema |
| `mind_wave` | anel com abertura perto do eixo | `SK_MIND_WAVE` | Psíquico do Slowbro |
| `fissure` | linhas do centro, uma a uma | `SK_FISSURE` (fogo) | Fenda Sísmica do Onix, só a geometria, com skin de terra nova |

### 2.3 Outras peças reaproveitáveis

- `GymMon`:
  - Investida `dash`, com aviso na pista, `hold_t` e `Wild.free_step` para respeitar a `ArenaGrid`.
  - `mimic(from, mv, k, color)`: clones repetem o golpe (arena de Koga).
  - `ring_at`, para anéis de outro ponto.
- `arena_ground.gd`: o Dugtrio cava e reaparece, com `visible = false`, `hold_t`, partículas `DEBRIS`/`DUST` e
  `ArenaGrid.nearest_free` na saída. É referência do Cavar do Onix.
- `arena_poison.gd`: o gás fecha a visão em volta do jogador. É referência do Pesadelo do Gengar.
- Estados do jogador que já existem: `slow_t`, com fator `Specials.trap_player_slow` 0,5 (Maré Polar, armadilhas),
  e `confuse(secs)`, que inverte o movimento (pólen de Erika).
- Partículas `fx_particles.gd` (`SPARK`, `DUST`, `EMBER`, `DEBRIS`), `Cam.kick_in` e `body.play_attack("Charge"|"Shoot")`.
- Includes de tipo em `shaders/`: `earth_common`, `fight_common`, `dragon_common`, `dark_common`,
  `electric_common` e `legend_common`. As novas skins devem usá-los em vez de reescrever motivos.

---

## 3. Desenho

### 3.1 Princípios

1. **Kit fixo por Pokémon**, em dados. Sem sorteio de repertório na Liga. A ordem dentro do kit usa peso e fase,
   com `Rng.elite` só para variar a ordem e a posição.
2. **Fases por barra.** Os 3 segmentos de vida que já existem viram as fases 1, 2 e 3 do Pokémon, com
   `phase = barras perdidas por ele + 1`. Cada golpe tem `phase`. A fúria do ás continua abaixo de 50% e libera o
   golpe com `rage: true`.
3. **Leitura antes de volume.** Todo golpe pesado deixa uma janela de punição:
   - `recover`: o Pokémon fica parado, com o marcador **Exposto**.
   - `channel`: um canal que o jogador interrompe causando dano.
   A cadência do bônus de barras ganha teto. Ver P1.
4. **Uma regra por integrante**, explicada no cartão de apresentação (`GymIntro`, uma linha) e que vale para a
   equipe toda.
5. **Reaproveitar** padrões de ginásio, com parâmetros sobrescritos, e casts de lendário (extraídos para módulo
   comum). Cast novo só quando a mecânica pede.
6. **Telegrafia mínima de 0,45 s.** Golpes de área grande ficam de 0,8 a 1,4 s. O aviso nunca fere, como já
   acontece em `LegendHazards`.
   **Substituído em 2026-12-13** (`2026-12-13-elite-four-avisos-curtos.md`): avisos ~30% menores, mínimo 0,3 s.

### 3.2 Dano e cadência

- Dano de golpe = `moves.dmg × k × 1,6 × dmg_k × fator de barras`. A conta atual fica, mas o `1,6` passa a vir de
  `levels.dmg[4]` explicitamente, sem `_roll_level`.
- **Dano fixo** (`fixed`), para Sombra Noturna e Fúria do Dragão: `fixed × boss_dmg_mul` da dificuldade, com 100% de
  dano real. Fica sem ameaça e sem barras e é anunciado como dano fixo.
- **Cadência**: pausa = `rest` do golpe (ou `moves.every`) × `cd_k` ÷ `min(fator de barras, bar_cd_cap)`.
  Proposta: `bar_cd_cap: 1.35`. O dano continua acumulando até ×2,12. Ver P1.
- **Exposto** (`recover`): parado, pixels de tontura sobre a cabeça e dano recebido ×`exposed_k` = 1,25, aplicado
  **depois** do teto de 1% por acerto. Ver P2.
- **Guarda** (Hitmonchan, Cloyster): dano recebido ×0,4 a ×0,5, aplicado depois do teto.
- **Canal** (`channel`): interrompido quando o Pokémon perde `break_pct` da vida máxima durante o canal. Com o teto
  de 1% por acerto, `break_pct: 0.05` pede pelo menos 5 acertos. Calibrar em jogo.

Meta de dificuldade:

- O dano médio por segundo de cada Pokémon fica **igual ou até 10% acima** do atual, que é dano × k médio de cerca
  de 0,9 ÷ pausa real.
- Os picos ficam concentrados em golpes legíveis. A janela de punição existe para quem lê, não para baixar a pressão.
- Primeiro passo de calibragem: manter `dmg` 7, 8, 9 e 10 e os `k` abaixo. Depois, bot e partida do dono.

### 3.3 Formato dos dados (`data/elite_four.json`)

Cada membro de `team` ganha `kit`, e cada integrante ganha `rule`. `moves.slots` sai da Liga. Os ginásios seguem com
`slots`. Exemplo completo do Lapras:

```json
{"dex": 131, "hp": 7500, "spd": 72, "touch": 18, "scale": 1.9, "radius_k": 1.8,
 "moves": {"every": 2.4, "dmg": 7},
 "kit": [
  {"id": "blizzard", "name": "Nevasca", "cast": "rot_cone", "phase": 1, "weight": 1.0,
   "tele": 0.9, "k": 0.8, "half": 0.44, "len": 430, "spin": 1.9, "act": 2.0, "onhit": "frost"},
  {"id": "surf", "name": "Surfar", "cast": "wave_wall", "phase": 1, "weight": 1.0,
   "tele": 1.0, "k": 1.0, "width": 70, "speed": 240, "gap": 90, "push": 120, "n": 1, "n_phase3": 2},
  {"id": "confuse-ray", "name": "Raio Confuso", "cast": "homing", "phase": 2, "weight": 0.8,
   "tele": 0.6, "k": 0.4, "n": 1, "r": 14, "speed": 110, "life": 4.5, "onhit": "confuse", "onhit_s": 2.0},
  {"id": "body-slam", "name": "Pancada", "cast": "leap", "phase": 1, "weight": 1.0,
   "tele": 0.9, "lock": 0.35, "k": 1.5, "r": 72, "recover": 1.0},
  {"id": "sheer-cold", "name": "Zero Absoluto", "cast": "sectors_close", "rage": true,
   "tele": 1.3, "k": 1.3, "rest": 1.5, "leave": "ice_patch"}
 ]}
```

Campos do golpe:

- `id`, `name`: o nome em português fica no próprio kit, porque vários golpes não existem em `moves.json`.
- `cast`, `phase` (1–3), `rage`, `weight`, `tele`, `k`, `fixed`, `rest`, `recover`.
- `onhit`: `slow`, `confuse`, `frost`, `drowsy` ou `grab`. `onhit_s` dá a duração.
- `leave`: `ice_patch`, `poison_pool` ou `fire_pool`.
- `steps`: combo, uma lista de `{at, use}`. `use` aponta para um `id` do kit marcado com `sub: true`, que nunca sai
  sozinho.
- `channel`: `{secs, break_pct, done}`.
- Geometria: `n`, `r`, `width`, `len`, `half`, `spread`, `speed`, `spin`, `gap`, `gap_spin`, `life`, `act`, `lock`,
  `push` e `pull`.
- `use_gym`: `"<tipo>/<id>"` herda o golpe de `gym_moves.json`, e os campos do kit sobrescrevem os herdados.

O loader converte tudo **uma vez** em `Gyms.Move` tipado (`cast` vira enum `int`, `steps` vira
`PackedInt32Array`/`PackedFloat32Array`). Nada de `Dictionary` no `_physics_process` (CLAUDE.md 2.3). O formato
segue o de `legend_attacks.json` (`phase`, `tele`, `k`), mas troca `w` por `weight` para não colidir com o `w`
(largura) de `gym_moves.json`.

Regra do integrante:

```json
"rule": {"id": "frost", "text": "O gelo acumula: três acertos de gelo te deixam congelado.",
         "frost_max": 3, "frost_decay_s": 4.0, "frost_slow_s": 1.4}
```

```json
"rule": {"id": "rhythm", "text": "Combos de três tempos. Depois do último, ele fica exposto.",
         "beat_pips": true}
```

```json
"rule": {"id": "deceit", "text": "Nem toda sombra ataca. A verdadeira tem sombra no chão.",
         "fake_alpha": 0.5}
```

```json
"rule": {"id": "sky", "text": "O Hiper-raio cobra recarga. A Fúria do Dragão ignora a defesa.",
         "fixed_dragon_rage": 18}
```

Na raiz do arquivo: `"exposed_k": 1.25`, `"bar_cd_cap": 1.35` e `"tele_min": 0.45`.

### 3.4 Casts

Casts **reaproveitados sem mudança** (padrões de `GymMon`): `fan`, `beam`, `cone`, `burst`, `rain`, `nova`, `pulse`,
`mines`, `vortex`, `quake`, `spin`, `homing` e `dash`.

Casts **extraídos de `LegendBrain`** para `scripts/hazard_casts.gd` (estático, com um `CastCtx` pré-alocado contendo
`hazards`, `rng`, `center`, `arena_r`, `tint`, `body`, `player`, `motion` e a linha do tempo). `LegendBrain` passa a
chamar esses casts com o mesmo resultado:

| Cast | Vem de | Usos na Liga |
|---|---|---|
| `rot_cone` | `_cast_blizzard` | Lapras |
| `radial_waves` | `_cast_shards` | Cloyster |
| `drift_zones` | `_cast_twisters` | Gyarados, Dragonair 2 |
| `sectors_close` | `_cast_spikes(close)` | Lapras; Haunter só com o anel |
| `strikes` | `_cast_thunder` + evento `strike` | Dragonite |
| `volley` | `_cast_shadow_ball` | Gengar ás |
| `marks` | `_cast_marks` + evento `psychic` | Slowbro, Machamp |
| `edge_lines` | `_cast_clones` (generalizado para N) | Gengar ás, Dragonite |
| `fissures` | `_cast_fissure` (só as linhas; a pista fica no Moltres) | Onix 2 |

Casts **novos** (`hazard_casts.gd`, todos com primitivas existentes):

| Cast | Como | Primitiva |
|---|---|---|
| `beam_sweep` | `beam` que gira `spin` rad/s depois de travar a mira. Seta de sentido no aviso | `LINE` + `spin` (já suportado) |
| `wave_wall` | parede (linha perpendicular à mira, comprimento 2 × raio da arena) que anda com `vel`. A abertura são duas linhas com vão de `gap` px a ≥ 120 px do ponto projetado do jogador | `LINE` + `vel` |
| `cage` | anel de raio constante (`ring0 = reach`) com abertura, `F_ZONE`, que dura `act` | `RING` |
| `coil` | anel que fecha de `r0` a `r1` com a **abertura girando** (`gap_spin`) | `RING` + 3 linhas novas em `_step` |
| `cross` | duas linhas de comprimento `len` cruzadas no jogador a ±45° da mira | `LINE` ×2 |
| `elemental` | `burst` com o elemento em ciclo fixo (fogo, gelo, trovão) e efeito por elemento | `CIRCLE` |
| `orbit_launch` | N bolas orbitam o corpo durante o aviso e saem em espiral | `BOLT` + `vel` + `spin` |
| `edge_converge` | N bolas nascem na borda da arena e convergem para o jogador com atraso escalonado | `BOLT` |
| `combo` | só `steps`: chama sub-golpes no tempo certo | linha do tempo |

Operações de corpo, em `GymMon`, sem nó novo:

| Op | Como | Base |
|---|---|---|
| `leap` / `dive` | o corpo sai do chão. Em `dive` some do quadro. A sombra (círculo de aviso) segue o jogador até `lock` s antes. Pousa com `ArenaGrid.nearest_free` | `arena_ground._emerge`, `_dash_tick` |
| `burrow` | some (`visible = false`). Rachaduras perseguem o jogador a `speed` px/s e ele sai com círculo | `arena_ground._burrow` (mesmo desenho de partículas) |
| `blink` / `blink_behind` | some 0,25 s e reaparece. Em `blink_behind`, o ponto fica atrás do jogador pela direção do movimento | `LegendBrain._cast_decoys` (troca de posição) |
| `guard` | canal com dano recebido × `guard_k`, que termina num golpe | novo, pequeno |
| `channel` | canal que pode ser interrompido. Se não for, aplica `done`: `heal`, `buff_dmg` ou `buff_cd` | novo, pequeno |
| `recover` | `hold_t` + Exposto | `hold_t` existente |
| `mirror` | 2 imagens paradas que repetem os próximos 2 golpes com k 0,5 | `GymMon.mimic` existente |
| `dark` | escurece a arena e deixa visão de raio `r` em volta do jogador por `secs` | ideia do gás de `arena_poison` |

Efeitos de acerto em `LegendHazards`: um `PackedInt32Array onhit` e um `PackedFloat32Array onhit_s`, preenchidos ao
criar o perigo. No acerto, um `match` sem alocação:

- `slow`: `slow_t = max(slow_t, s)`.
- `confuse`: `player.confuse(s)`.
- `frost`: sinal único para o `GymMon` dono somar o acúmulo.
- `drowsy`: lentidão atrasada.
- `grab`: puxão instantâneo de `s` px para o dono.

Dano fixo: `PackedFloat32Array true_k`, que vale 1,0 no dano fixo e `_true_frac` nos demais.

### 3.5 Regras por integrante

- **Lorelei, Geada.** Cada acerto com `onhit: frost` soma 1 acúmulo de Frio no jogador (máximo 3, que somem 4 s após
  o último). No terceiro, `slow_t = 1,4 s` e o contador zera. Visual: 1 a 3 flocos de 5 × 5 px de arte sobre a cabeça
  do jogador, desenhados no `_draw` do `GymMon`, que é nó único. `ice_patch`: zona `F_ZONE` com dano 0 e `onhit: slow`
  0,6 s, que dura de 2,5 a 4 s. O piso de gelo vira terreno a evitar.
- **Bruno, Ritmo.** Combos de 2 a 4 tempos. Cada tempo acende um ponto no círculo do chão, e o último é sempre maior.
  Depois do finalizador vem `recover` com Exposto. O Sfx de batida (já existente) marca o tempo.
- **Agatha, Engano.** Alguns golpes criam cópias falsas: cópias do corpo ou telegrafias. **A verdadeira sempre tem
  sombra elíptica no chão e um brilho vermelho nos olhos.** As falsas tremulam com pontilhado de 50% e não têm sombra.
  Veneno vira zona roxa persistente (`poison_pool`).
- **Lance, Céu.**
  - Todo Pokémon tem uma forma própria de **Hiper-raio**, sempre seguida de **Recarga** (Exposto de 1,8 a 2,2 s).
  - **Fúria do Dragão** causa 18 de dano fixo × dificuldade.
  - **Dança do Dragão** é um canal que se interrompe. Se ninguém interromper, acelera o Pokémon (até 3 vezes).

---

## 4. Antes e depois por Pokémon

O "antes" é o sorteio atual: `slots` golpes de N possíveis, nível 5. Pausa = `every` do membro.

### 4.1 Lorelei (Gelo e Água), `dmg` 7, `every` 2,4. Regra: Geada

| Pokémon | Antes | Depois: kit (fase) | Identidade |
|---|---|---|---|
| Dewgong (3000) | 4 de 14, Água/Gelo | Raio Aurora (1), Deslize Glacial (1), Granizo (1), Onda Gélida (2), Chifre de Gelo (3) | Abre a luta e ensina a Geada e o gelo no chão |
| Cloyster (3600) | 4 de 14 | Canhão de Espinhos (1), Lança de Gelo (1), Recolher (1), Espinhos Fixos (2), Quebra-Concha (3) | Fortaleza: alterna guarda e explosão. Na fase 3 fica rápido e frágil |
| Slowbro (4500) | 4 de 16 | Previsão (1), Bocejo (1), Hidrobomba (1), Ócio (2), Onda Mental (3) | Lento (`every` 3,2), golpes atrasados, cura se ninguém o interromper |
| Jynx (5100) | 4 de 16 | Beijo Doce (1), Soco de Gelo (1), Dança Gélida (1), Espelho Gélido (2); na fase 3 a dança inverte o giro | Hipnótica: confusão, imagens espelhadas, giro que inverte |
| Lapras ás (7500) | 5 de 14 | Nevasca (1), Surfar (1), Pancada (1), Raio Confuso (2), Zero Absoluto (fúria) | A maré que congela: paredes de onda com vão e arena que fecha |

### 4.2 Bruno (Lutador e Pedra), `dmg` 8, `every` 2,3. Regra: Ritmo

| Pokémon | Antes | Depois | Identidade |
|---|---|---|---|
| Onix (9000) | 4 de 17, Pedra/Terra | Tumba de Rochas (1), Cavar (1), Cauda de Ferro (1), Terremoto (3) | Muro vivo: cela de pedras e ataques de baixo da terra |
| Hitmonchan (10500) | 4 de 6, Lutador | Sequência Mach (1), Socos Elementais (1), Contra-Ataque (2), Soco Dinâmico (3) | Boxeador: combos curtos, guarda e contragolpe |
| Hitmonlee (12000) | 4 de 6, Lutador | Chute Alto (1), Chute Giratório (1), Chute Elástico (1), Rasteira + Chute Alto (3) | Pernas de mola: alcance longo e queda punível quando erra |
| Onix 2 (15000) | 4 de 17 | Pedras Furtivas (1), Constrição (1), Deslize de Pedras (1), Fenda Sísmica + Cavar (3) | Pedreira: arena minada e anel que fecha girando |
| Machamp ás (21000) | 5 de 6 | Golpe Cruzado (1), Quatro Braços (1), Arremesso Sísmico (1), Fortalecer (2), Mil Punhos (fúria) | Quatro braços: X, combo de 4 com agarrão e buff interrompível |

### 4.3 Agatha (Fantasma e Veneno), `dmg` 9, `every` 2,2. Regra: Engano

| Pokémon | Antes | Depois | Identidade |
|---|---|---|---|
| Gengar (18000) | 4 de 13, Fantasma/Veneno | Soco Sombrio (1), Raio Confuso (1), Tóxico (1), Duplicata (3) | Trapaceiro: aparece atrás e se duplica |
| Golbat (21000) | 4 de 13, Veneno/Voador | Supersônico (1), Rasante (1), Presa Venenosa (1), Revoada (3) | Rasante: cruza a arena e chama o enxame |
| Haunter (25500) | 4 de 13 | Sombra Noturna (1), Lambida (1), Hipnose (1), Olhar Malicioso (3) | Assombro: dano fixo e cela que encolhe |
| Arbok (30000) | 4 de 7, Veneno | Olhar Paralisante (1), Bote (1), Enrolar (1), Lixo Tóxico (2), Troca de Pele (3) | Serpente: botes rápidos e anel que aperta |
| Gengar ás (40500) | 5 de 13 | Bola Sombria (1), Bomba de Lodo (1), Comedor de Sonhos (1), Pesadelo (2), Desfile Fantasma (fúria) | Pesadelo: escuridão, punição por confusão, desfile de clones |

### 4.4 Lance (Dragão e céu), `dmg` 10, `every` 2,1. Regra: Céu

| Pokémon | Antes | Depois | Identidade |
|---|---|---|---|
| Gyarados (27000) | 4 de 13, Água/Voador | Hiper-raio (1), Fúria do Dragão (1), Tornado (1), Mordida (2), Furacão (3) | Fúria: raio reto e redemoinhos |
| Dragonair (33000) | 4 de 6, Dragão | Onda de Trovão (1), Pancada de Cauda (1), Fúria do Dragão dupla (1), Hiper-raio em varredura (3) | Serpente do trovão: lentidão e varredura |
| Dragonair 2 (39000) | 4 de 6 | Dança do Dragão (1), Cauda Aquática (1), Tornado triplo (1), Ultraje (3) | Serpente da aurora: buff para interromper e investidas em cadeia |
| Aerodactyl (48000) | 4 de 14, Pedra/Voador | Mergulho (1), Poder Ancestral (1), Deslize de Pedras (1), Ataque de Asa (1), Hiper-raio Aéreo (3) | Predador: some no céu e cai na sombra |
| Dragonite ás (66000) | 5 de 12 | Ultraje (1), Hiper-raio Triplo (1), Trovão (1), Meteoro do Dragão (2), Velocidade Extrema (fúria) | Campeão do céu: tudo junto, com janelas claras |

Repetições **intencionais**:

- O Hiper-raio de Lance é a assinatura do integrante, com cinco formas.
- A Fúria do Dragão aparece no Gyarados (1 orbe) e no Dragonair 1 (2 orbes).
- O Ultraje aparece no Dragonair 2 (3 investidas) e no Dragonite (4 investidas com onda).
- O Tornado aparece no Gyarados (2 zonas) e no Dragonair 2 (3).
- O anel `coil` aparece no Onix 2 (Constrição) e no Arbok (Enrolar), com alcance e giro diferentes.

Nenhum outro golpe se repete dentro de um integrante. Um check garante isso (§7).

---

## 5. Catálogo dos golpes novos e alterados

Colunas: **tele** = aviso em s no nível 5, já com o ×0,9 embutido. **k** = dano relativo. **Rec.** = `recover` em s.
O dano efetivo de cada linha é `dmg do integrante × k × 2,24` na Normal, antes das barras. Parâmetros em px de mundo
(PX = 2 px por pixel de arte) e s. Os valores de `rest` não listados usam o `every` do membro.

### 5.1 Lorelei

| id / nome | Quem | cast | tele | k | Parâmetros | Rec. | Efeito e leitura |
|---|---|---|---|---|---|---|---|
| `aurora-beam` Raio Aurora | Dewgong | `beam_sweep` | 0,8 (trava 0,3 antes) | 0,9 | width 30, len 520, spin ±1,0, act 0,9 | — | Feixe que varre cerca de 52° no sentido da seta. Frio +1 |
| `icy-slide` Deslize Glacial | Dewgong | `dash` + `leave` | 0,7 | 1,6 | speed 420, dur 0,5; rastro de 5 `ice_patch` r 26, life 3,0 | 0,6 | Investida que deixa placas de gelo pela pista |
| `hail` Granizo | Dewgong | `use_gym: ice/hail` | 0,75 | 0,8 | n 6 (+2), r 44 × 1,3; cada impacto deixa `ice_patch` r 30, life 2,5 | — | Chuva que transforma o chão |
| `icy-wave` Onda Gélida | Dewgong | `nova` | 0,7 | 0,9 | 24→300, thick 28 × 1,3, gap 0,5 | — | Anel com abertura. Frio +1 |
| `ice-horn` Chifre de Gelo | Dewgong | `combo` (2 × `dash`) | 0,6 e 0,5 | 1,4 | steps 0 e 0,9 | 1,0 | Duas investidas. A segunda mira de novo |
| `spike-cannon` Canhão de Espinhos | Cloyster | `radial_waves` | 0,6 | 0,55 | 2 ondas × 10 bolas, speed 150, r 7, giro 0,31 rad por onda, life 3,2 | — | Abertura entre os espinhos que muda a cada onda |
| `icicle-spear` Lança de Gelo (alterado) | Cloyster | `use_gym: ice/icicle-spear` | 0,6 | 0,45 | n 5 (+2), spread 0,15, **stagger 0,08 s da esquerda para a direita** | — | Leque escalonado: dá para correr contra a ordem |
| `withdraw` Recolher | Cloyster | `guard` | 2,0 (o canal) | — | guard_k 0,4; ao fim, sempre Canhão de Espinhos | — | Concha fechada. Não vale gastar dano agora |
| `ice-spikes` Espinhos Fixos | Cloyster | `mines` | 0,6 | 0,5 | n 4, r 30, life 6,0 | — | Estacas que ficam e fecham rotas |
| `shell-smash` Quebra-Concha | Cloyster | `channel` | 1,0 | — | uma vez ao entrar na fase 3; depois rest ×0,7 e dano recebido ×1,25 até cair | — | Risco e recompensa visíveis: a concha racha |
| `future-sight` Previsão | Slowbro | `marks` | **1,4** | 1,2 | count 3, radius 56, beat 0,5, antecipação 0,5 nos ímpares | — | Marca onde o jogador vai estar. Mudar de rumo é a defesa |
| `yawn` Bocejo | Slowbro | `homing` | 0,5 | 0,3 | n 1, r 16, speed 80, life 6,0; onhit `drowsy`: lentidão de 1,8 s depois de 1,5 s | — | Bolha lenta que persegue enquanto o resto acontece |
| `hydro-pump` Hidrobomba (alterado) | Slowbro | `use_gym: water/hydro-pump` | 0,8 | 1,3 | r 78 × 1,3, **push 160** | — | Empurra para fora. Cuidado com a borda e com o gelo |
| `slack-off` Ócio | Slowbro | `channel` | 2,5 | — | break_pct 0,05; se ninguém interromper, cura 8% da vida máxima | — | Senta e cura: ensina a usar o dano em rajada |
| `psychic` Onda Mental | Slowbro | `mind_wave` | 0,8 | 1,0 | anel 20→420, abertura perto do eixo | — | Anel com saída no lado certo |
| `sweet-kiss` Beijo Doce | Jynx | `homing` | 0,55 | 0,6 | n 3, spread 0,5, speed 150, life 2,5, r 12; onhit `confuse` 1,6 | — | Corações lentos. Acertar inverte o controle |
| `ice-punch` Soco de Gelo | Jynx | `combo` | 0,45 cada | 0,6 / 0,6 / 1,0 | deslize de 0,25 s e 3 círculos r 46 à frente, beat 0,35; o último r 60, Frio +1 | 0,8 | Três tapas: o último é maior |
| `frost-spin` Dança Gélida | Jynx | `spin` | 0,7 | 0,6/tique | n 3, len 240, width 24, act 2,0, spin 1,4; **fase 3: inverte o giro aos 1,0 s** (seta pisca) | — | Giro que muda de sentido |
| `mirror-ice` Espelho Gélido | Jynx | `mirror` | 0,6 | — | 2 imagens a ±150 px do jogador, life 6 s; repetem os 2 golpes seguintes com k 0,5 | — | Três pontos de origem |
| `blizzard` Nevasca | Lapras | `rot_cone` | 0,9 | 0,8 | half 0,44, len 430, spin ±1,9, act 2,0; Frio +1 | — | O cone gira: corra no sentido do giro |
| `surf` Surfar | Lapras | `wave_wall` | 1,0 | 1,0 | width 70, speed 240, gap 90 a ≥ 120 px do jogador, push 120; fase 3: 2 paredes a 0,9 s, vãos em lados opostos | — | Achar o vão |
| `confuse-ray` Raio Confuso | Lapras | `homing` | 0,6 | 0,4 | n 1, r 14, speed 110, life 4,5; `confuse` 2,0 | — | Orbe lento junto com a onda |
| `body-slam` Pancada | Lapras | `leap` | 0,9 (trava 0,35) | 1,5 | r 72 | 1,0 | Sombra que cresce. Depois vem a janela |
| `sheer-cold` Zero Absoluto | Lapras (fúria) | `sectors_close` | 1,3 | 1,3 | 4 setores, 1 seguro, anel fecha com a abertura no seguro; deixa `ice_patch` por 4 s | rest 1,5 | Golpe final de leitura: achar o setor |

### 5.2 Bruno

| id / nome | Quem | cast | tele | k | Parâmetros | Rec. | Efeito e leitura |
|---|---|---|---|---|---|---|---|
| `rock-tomb` Tumba de Rochas | Onix | `combo`: `cage` + `rain` | 0,8 / 0,6 | 1,0 (cela), 0,5/tique, 0,8 (chuva) | cela r 120, thick 34, gap 0,5 no lado oposto ao Onix, act 2,6; 4 pedras r 40 dentro dela, aos 0,6 s | — | Saia pelo vão antes da chuva |
| `dig` Cavar | Onix | `burrow` | entrada 0,5; saída 0,6 | 1,6 | debaixo da terra 1,4 s; rachaduras a 170 px/s; saída r 84 | 0,8 | A rachadura persegue. A saída é a janela |
| `iron-tail` Cauda de Ferro | Onix | `cone` | 0,7 (trava 0,25) | 1,3 | half 1,2, len 190, push 140 | — | Varrida larga e curta: afaste-se |
| `earthquake` Terremoto | Onix | `combo`: 3 × `nova` | 0,8 | 0,9 | 24→360, thick 30, atrasos 0 / 0,55 / 1,1, aberturas alternadas ±0,45 | 0,8 | Três ondas com saída mudando de lado |
| `mach-combo` Sequência Mach | Hitmonchan | `combo`: 3 × `dash` curto | 0,45 cada | 0,7 / 0,7 / 1,2 | dur 0,22, speed 520; círculos r 48, 48 e 70 (finalizador) | **1,1** | Um, dois, TRÊS e depois Exposto |
| `elemental-punch` Socos Elementais | Hitmonchan | `elemental` | 0,7 | 1,0 | burst r 62; ciclo fixo: fogo (`fire_pool` 2,5 s, 0,3/tique), gelo (`slow` 1,2), trovão (+2 círculos r 40 a 90 px, 0,25 s depois) | — | O elemento seguinte é previsível |
| `counter` Contra-Ataque | Hitmonchan | `guard` → `pulse` | 1,1 (a guarda é o aviso) | 1,5 | guard_k 0,5, pulso r 140 com anel no chão desde o início | — | Guarda erguida: saia do anel |
| `dynamic-punch` Soco Dinâmico | Hitmonchan | `burst` | 0,95 | 1,6 | r 96, n 1; `confuse` 1,5 | 0,9 | Golpe enorme e lento |
| `hi-jump-kick` Chute Alto | Hitmonlee | `leap` | 0,9 (trava 0,35) | 1,9 | r 66; **se não acertar, Queda: Exposto 1,8 s e 3% da vida dele** | 0,6 (acerto) | Esquivar é recompensado |
| `rolling-kick` Chute Giratório (refeito no §17) | Hitmonlee | `combo`: 2 × `cone` | 0,7 (trava 0,25) | 0,45 cada | meia-lua half 1,35, len 170 na frente; aos 0,5 s o calcanhar de volta, o mesmo cone para trás (`offset` π) | 0,5 | Sair da frente e depois das costas (ou do alcance) |
| `stretch-kick` Chute Elástico | Hitmonlee | `combo`: 3 linhas | 0,5 / 0,45 / 0,6 | 0,9 | len 360, width 34, F_AIM trava 0,2, desvio ±0,35 rad alternado | 0,9 | Tesoura: esquerda, direita, centro |
| `low-kick` Rasteira | Hitmonlee | `combo`: `nova` + Chute Alto | 0,6 | 1,0 | 24→240, thick 26, gap 0,5 a ±90° do jogador; Chute Alto aos 0,7 s | — | Contornar e logo depois desviar |
| `stealth-rock` Pedras Furtivas | Onix 2 | `mines` | 0,6 | 0,5/tique | n 5, r 28, life 9,0; recolocadas a cada fase | — | Arena minada que muda por fase |
| `bind` Constrição | Onix 2 | `coil` | 0,9 | 0,6/tique | 260→90 em 2,4 s, thick 40, gap 0,45, **gap_spin 0,9** | — | Seguir a abertura que gira |
| `rock-slide` Deslize de Pedras | Onix 2, Aerodactyl | `use_gym: rock/rock-slide` | 0,75 | 0,9 | n 6 (+2), r 44 × 1,3, escalonado 0,09 | — | Chuva de sombras |
| `fault-line` Fenda Sísmica | Onix 2 | `combo`: `fissures` + Cavar | 0,8 | 1,0 | 4 linhas do corpo, len 380, width 44, uma a cada 0,3 s; Cavar aos 1,6 s | — | Entre as fendas e depois fugir da rachadura |
| `cross-chop` Golpe Cruzado | Machamp | `cross` | 0,7 | 1,4 | len 320, width 40, ±45° | — | Sair pela diagonal |
| `four-arms` Quatro Braços | Machamp | `combo` | 0,5 cada | 0,6 ×3; 1,3 no último | 4 círculos r 52 no ponto do jogador a cada 0,38 s; finalizador Submissão r 70, `grab` 120 px | **1,3** | Combo de 4 com agarrão no fim |
| `seismic-toss` Arremesso Sísmico | Machamp | `combo`: `vortex` + `pulse` | 0,8 | 0,2/tique e 1,7 | vórtice no corpo r 170, pull 90, act 1,2; pulso r 120 aos 1,2 s | — | Fugir do puxão a tempo |
| `bulk-up` Fortalecer | Machamp | `channel` | 1,6 | — | break_pct 0,05; se ninguém interromper, +15% de dano (máximo 3) | — | Interromper ou pagar depois |
| `thousand-fists` Mil Punhos | Machamp (fúria) | `combo`: `spin` + `marks` | 0,9 | 0,7 (linhas), 1,4 (marcas) | spin n 4, len 280, width 30, act 2,4, spin 1,2; 3 marcas r 70, beat 0,6 com antecipação | **2,0** | Golpe final e janela longa |

### 5.3 Agatha

| id / nome | Quem | cast | tele | k | Parâmetros | Rec. | Efeito e leitura |
|---|---|---|---|---|---|---|---|
| `shadow-punch` Soco Sombrio | Gengar, Gengar ás | `blink_behind` | 0,55 | 1,2 | some 0,25 s; círculo r 58 atrás do jogador pela direção do movimento | — | Inverter o rumo |
| `confuse-ray` Raio Confuso | Gengar | `homing` | 0,55 | 0,4 | r 14, speed 120, life 4,0; `confuse` 1,8 | — | — |
| `toxic` Tóxico | Gengar | `use_gym: poison/toxic` | 0,55 | 0,35/tique | n 3, r 36, **life 4,5** | — | Zonas que ficam |
| `double-team` Duplicata | Gengar | `decoys` + linha | 0,7 | 1,3 | 3 corpos a 170 px do jogador; cada um mira uma linha width 40; **só a verdadeira tem sombra e dispara** | — | Ler a sombra |
| `supersonic` Supersônico | Golbat | `cone` | 0,6 | 0,5 | half 0,45, len 320; `confuse` 1,2 | — | Arcos de som |
| `swoop` Rasante | Golbat | `combo`: 2 × `dash` longo | 0,6 cada | 1,3 | speed 620, dur 0,9 (atravessa a arena), volta pelo outro lado 0,6 s depois; rastro de 4 `poison_pool` r 24, life 2,5 | 0,7 | Ida e volta |
| `poison-fang` Presa Venenosa | Golbat | `homing` | 0,45 | 0,7 | n 2, speed 260, life 1,4, r 10 | — | Rápido e curto |
| `zubat-swarm` Revoada | Golbat | `edge_converge` | 0,6 | 0,6 | 6 bolas da borda, uma a cada 0,12 s, speed 300, r 12 | — | Enxame vindo de toda parte |
| `night-shade` Sombra Noturna | Haunter | `combo`: 3 × `burst` | 0,7 | **fixo 12** | r 50, beat 0,5 | — | Dano fixo: nenhuma defesa ajuda |
| `lick` Lambida | Haunter | `blink` + `cone` | 0,45 | 0,9 | reaparece a 90 px; half 0,6, len 140; `slow` 1,0 | — | Curta e de perto |
| `hypnosis` Hipnose | Haunter, Gengar ás | `coil` (abrindo) | 0,8 | 0,4 | 24→340 em 2,2 s, thick 30, gap 0,4, gap_spin 1,2; `confuse` 2,0 | — | Espiral que abre |
| `mean-look` Olhar Malicioso | Haunter | anel de `sectors_close` | 1,0 | 0,8 | o anel fecha da borda até r 200 e **fica 5 s**: a arena encolhe | — | Lutar no espaço curto |
| `glare` Olhar Paralisante | Arbok | `cone` | 0,6 (F_AIM) | 0,4 | half 0,5, len 300; `slow` 2,0 | — | — |
| `strike` Bote | Arbok | `combo`: 2 × `dash` | 0,45 cada | 1,5 | speed 700, dur 0,3, steps 0 e 0,8 | 0,7 | Duplo, muito rápido |
| `wrap` Enrolar | Arbok | `coil` | 0,9 | 0,6/tique | 240→80, thick 40, gap 0,45, gap_spin −1,1 (gira ao contrário do Onix) | — | — |
| `gunk-shot` Lixo Tóxico | Arbok | `marks` | 0,8 | 1,0 | 3 bolhas r 46 com antecipação e `poison_pool` r 34, life 3,5, 0,3/tique | — | — |
| `shed-skin` Troca de Pele | Arbok | `dash` + círculo | 0,6 / 1,2 | 1,2 | a pele fica onde ele estava e explode com r 90 aos 1,2 s, enquanto ele foge | — | O perigo fica para trás |
| `shadow-ball` Bola Sombria | Gengar ás | `volley` | 0,75 | 0,9 | count 5, spread 14°, speed 330, r 14, 2 salvas (3 na fase 3) | — | — |
| `sludge-bomb` Bomba de Lodo | Gengar ás | `burst` + `poison_pool` | 0,75 | 1,0 | n 3, r 58; poças r 36, life 3,0, 0,3/tique | — | — |
| `dream-eater` Comedor de Sonhos | Gengar ás | `combo`: Hipnose → condicional | 0,6 | 1,6 | só se o jogador estiver confuso no fim da Hipnose: círculo r 80 e Gengar cura 4% | 0,6 | A punição só vem para quem falhou |
| `nightmare` Pesadelo | Gengar ás | `dark` + 2 × Soco Sombrio | 0,8 | — | 5 s com visão r 190; só os olhos do Gengar e as telegrafias ficam visíveis | — | Jogar no escuro |
| `phantom-parade` Desfile Fantasma | Gengar ás (fúria) | `edge_lines` (5) | 0,7 | 1,0 | 5 clones a r 220 numerados pela ordem; cada um cruza a posição do jogador, beat 0,45, width 34 | **1,5** | Ler a ordem dos números |

### 5.4 Lance

| id / nome | Quem | cast | tele | k | Parâmetros | Rec. | Efeito e leitura |
|---|---|---|---|---|---|---|---|
| `hyper-beam` Hiper-raio | Gyarados | `beam` | 1,1 (trava 0,4) | 2,0 | len 760, width 64, act 0,5 | **2,0 (Recarga)** | Raio reto e janela longa |
| `dragon-rage` Fúria do Dragão | Gyarados (1), Dragonair (2) | `homing` | 0,6 | **fixo 18** | r 16, speed 140, life 4,0 | — | Dano fixo verdadeiro |
| `twister` Tornado | Gyarados (2), Dragonair 2 (3) | `drift_zones` | 1,0 | 0,6/tique | r 44, speed 46, pull 70, life 5,0 | — | — |
| `bite` Mordida | Gyarados | `dash` + `cone` | 0,5 | 1,5 | cone no fim: half 0,7, len 120 | 0,5 | — |
| `hurricane` Furacão | Gyarados | `vortex` | 0,8 | 0,4/tique | r 90, pull 110, act 2,0, segue o jogador a 40 px/s | — | — |
| `thunder-wave` Onda de Trovão | Dragonair | `nova` | 0,65 | 0,6 | 24→320, gap 0,5; `slow` 1,6 | — | — |
| `tail-slam` Pancada de Cauda | Dragonair | `cone` | 0,6 | 1,3 | half 1,0, len 200, push 160 | — | — |
| `hyper-beam-sweep` Hiper-raio em varredura | Dragonair | `beam_sweep` | 1,0 | 1,6 | width 54, len 700, spin 0,9, act 1,0 | **1,8** | — |
| `dragon-dance` Dança do Dragão | Dragonair 2, Dragonite | `channel` | 1,8 | — | break_pct 0,05; se ninguém interromper, pausa ×0,88 e velocidade ×1,1 (máximo 3) | — | Interromper |
| `aqua-tail` Cauda Aquática | Dragonair 2 | `leap` + `nova` | 0,8 | 1,4 / 0,7 | pouso r 70; anel 24→140, gap 0,6 | 0,6 | — |
| `outrage` Ultraje | Dragonair 2 (3 investidas), Dragonite (4 + onda r 60) | `combo` de `dash` | 0,5 / 0,4 / 0,35 (/ 0,35) | 1,4 | speed 520→620→720(→800) | **1,6 / 2,0 (confuso, cambaleia)** | Fim confuso = janela |
| `sky-dive` Mergulho | Aerodactyl | `dive` | 1,0 (trava 0,4) | 1,8 | some 1,0 s; sombra r 72 segue o jogador | 0,7 | — |
| `ancient-power` Poder Ancestral | Aerodactyl | `orbit_launch` | 0,9 | 0,8 | 6 pedras, órbita r 60, speed 220, spin 0,8 | — | Espiral que se abre |
| `wing-attack` Ataque de Asa | Aerodactyl | `fan` | 0,5 | 0,9 | n 2, spread 0,3, len 380, width 28 | — | — |
| `sky-beam` Hiper-raio Aéreo | Aerodactyl | `blink` à borda + `beam` | 1,0 | 2,0 | linha de borda a borda (2 × raio) passando pelo jogador, width 60 | **1,8** | — |
| `hyper-beam-triple` Hiper-raio Triplo | Dragonite | `fan` de `beam` | 1,15 | 1,8 | n 3, spread 0,35, width 54, len 760 | **2,2** | — |
| `thunder` Trovão | Dragonite | `strikes` | 0,85 × aviso | 0,9 | 5 raios r 52 a cada 0,5 s | — | — |
| `draco-meteor` Meteoro do Dragão | Dragonite | `rain` | 0,9 | 1,0 | n 10 (14 na fase 3), r 54, escalonado 0,12 | — | — |
| `extreme-speed` Velocidade Extrema | Dragonite (fúria) | `dive` + `edge_lines` (4) | 0,6 cada | 1,2 | sai 0,6 s e cruza a arena 4 vezes por linhas width 56 pela posição prevista; beat 0,55 | **2,2** | Golpe final |

### 5.5 Teto de perigos

- O pior caso previsto é o Zero Absoluto, com cerca de 3 setores, o anel e até 8 placas. A Revoada também fica perto:
  6 bolas e as placas de gelo que restarem. O Desfile Fantasma tem 5 linhas e as poças da Bomba de Lodo.
- Todos ficam **≤ 40 perigos vivos** (`CAP` 160, `SLOTS` 64 desenhados).
- O check exige ≤ 48 por Pokémon num cenário de pior caso, igual ao da medição dos ginásios.

---

## 6. Direção visual (pixel art, para o subagente)

Regras comuns, iguais às de `shaders/gym_hazard.gdshader` e das famílias de lendário:

- Grade de **PX = 2** (1 pixel de arte = 2 px de mundo). Contorno escuro de 1 pixel de arte. Paleta curta, de 4 a 5
  cores por skin. Pontilhado ordenado (Bayer 4 × 4) no lugar de gradiente. **Nada de área cheia**, pedido do dono:
  - Aviso: contorno com falhas, fio tracejado correndo, frente fina mostrando o tempo e motivos ralos.
  - Golpe: grãos de 1 pixel de arte e motivos densos, sempre com o chão e os sprites visíveis entre eles.
- Animação em quadros: tempo quantizado em 10 a 12 quadros por segundo, nada de deslize contínuo suave. Só
  `texelFetch` e GL Compatibility.
- Uma **família nova `shaders/elite_hazard.gdshader`** (7º canvas item), escolhida pela faixa `SK_E4_0..` em
  `LegendHazardArt.family_of`. Ela inclui `legend_common` e **um `.gdshaderinc` por integrante**:
  `elite_lorelei`, `elite_bruno`, `elite_agatha` e `elite_lance`. Assim cada subagente mexe em um arquivo só e
  reaproveita `earth_common`, `fight_common`, `dragon_common` e `electric_common`.
- Os golpes reaproveitados de lendário mantêm a skin do lendário, tingida pela cor do integrante (`tint`). Exemplos:
  `SK_BLIZZARD`, `SK_SHARD`, `SK_TWISTER`, `SK_FREEZE`, `SK_THUNDER`, `SK_SHADOW_BALL` e `SK_CLONE`. Os golpes
  herdados de ginásio (`use_gym`) mantêm a skin do tipo.
- Sinais no corpo, no `GymMon`, sem textura nova:
  - Canal: tinta pulsando e anel de partículas de pixel.
  - Exposto: 3 estrelas de 3 × 3 pixels de arte orbitando a cabeça e o sprite levemente dessaturado.
  - Recarga de Lance: o mesmo, com fumaça de pixel.
  - Guarda: borda clara de 1 pixel.
  - Pista da investida: hoje é `draw_line` liso. Passa a usar segmentos tracejados na grade de pixel.

| Integrante | Paleta | Motivos e quadros |
|---|---|---|
| Lorelei | contorno `#0b1830`, fundo `#1f4f8a`, médio `#3fa7d6`, cor `#91f6ff`, brilho `#e8fdff`; aurora `#7af0c0` / `#b49cff` | Floco hexagonal de 5 × 5. Pingente de gelo de 3 × 7 que racha em 3 quadros. Placa de gelo com borda serrilhada e 2 reflexos que piscam. Aurora em faixas de 2 pixels de arte que deslizam um pixel por quadro. Parede de onda com crista de espuma em degraus e vão marcado por gotas. Flocos de Frio sobre o jogador |
| Bruno | contorno `#1a120a`, terra `#6b4a2a`, poeira `#d8c09a`, cor `#ffae61`, impacto `#fff2b0` | Estrela de impacto de 7 × 7 com 8 pontas, em 3 quadros (abre, pisca, some). Pontos de ritmo (3 a 4 bolinhas de 2 × 2 na borda do círculo que acendem em sequência). Rachaduras em zigue-zague que crescem pixel a pixel. Pedras de 4 × 4 com 1 pixel de brilho. Linhas de velocidade de 1 pixel na pista |
| Agatha | contorno `#0e0814`, fundo `#2a1840`, cor `#c09aff`, veneno `#8cff6a`, olho `#ff4fa0` | Chama-fantasma de 3 × 6 em 3 quadros. Pares de olhos de 2 × 1 pixels. Bolhas de veneno de 3 × 3 que estouram. Cópia falsa: pontilhado de 50% que tremula, sem sombra. Real: elipse de sombra e brilho vermelho. Espiral da Hipnose em 2 cores alternadas. Escuridão do Pesadelo: borda pontilhada de 3 faixas, sem degradê |
| Lance | contorno `#1a2140`, cor `#8caaff`, fogo de dragão `#ff9a3c`, núcleo do raio `#fff6d0`, céu `#eef6fa` | Hiper-raio com núcleo de 3 pixels claro, borda laranja e faíscas laterais em 4 quadros; na recarga, fumaça de pixel. Escamas em divisas na borda dos avisos de Dragão. Raio em zigue-zague (padrão de `electric_common`). Meteoros com rastro pontilhado de 3 pixels e sombra no chão que cresce. Riscos de vento de 1 pixel no Mergulho |

Capturas: estender `tools/capture_gym_moves.gd` com `--league=<estágio>` em vez de criar outra ferramenta. Saída em
`docs/elite-four-moves/<integrante>.png`, com aviso em cima e golpe embaixo, uma linha por Pokémon.

---

## 7. Passos (fatias)

A divisão segue a memória do dono: a lógica, os dados e os checks ficam na sessão principal. **Todo o visual vai para
subagente `model: opus`, `effort: medium`**, só depois da lógica pronta. Nunca dois subagentes nos mesmos arquivos.

### E0. Infraestrutura (sem visual novo) — concluída em 2026-12-12 (registro em §12)

1. `hazard_casts.gd`: extrair os casts da tabela de §3.4 de `LegendBrain` com `CastCtx` pré-alocado. A linha do tempo
   passa a ser tipada (`PackedFloat32Array` de tempos, `PackedInt32Array` de operações e argumentos), no lugar do
   `Array[Dictionary]` de `_events`. `LegendBrain` passa a delegar.
   - **Critério**: `check_legend_attacks`, `check_legend_fight` e `capture_legend_attacks` com a mesma contagem e as
     mesmas posições de perigos numa seed fixa, antes e depois.
2. `LegendHazards`:
   - `onhit`, `onhit_s` e `true_k` (swap-remove inclusive).
   - Giro da abertura do anel (`gap_spin`, reaproveitando `spin` em `RING`).
   - Empurrão por `thick < 0`, já suportado, só documentar.
   - Sinal de Frio para o dono.
3. `Gyms`: carregar `kit` e `rule` em `Move` e `Member` tipados. `cast` vira enum. `steps` são resolvidos por índice.
   `use_gym` é herdado e sobrescrito. Novos campos de `Move`: `phase`, `rage`, `weight`, `cast`, `rest`, `recover`,
   `fixed`, `onhit`, `onhit_s`, `leave`, `steps_*`, `channel_*` e geometria.
4. `GymMon`:
   - Com `kit`, não chama `_roll_moves`.
   - `_pick` por fase, peso e fúria.
   - Fase a partir das barras.
   - Operações de corpo (`leap`/`dive`, `burrow`, `blink`, `guard`, `channel`, `recover`, `mirror`).
   - Linha do tempo de combo.
   - Teto `bar_cd_cap`.
   - `set_arena(arena.center, arena.radius − 28)` só na Liga, para não mudar ginásios.
   - Golpe grande adiado quando `arena_league` está em aviso ou ativo, com `arena_league.busy()`.
5. `WildEnemy.hurt`: multiplicador `taken_k`, usado por Exposto e Guarda, aplicado **depois** do teto de 1%.
6. `GymIntro`: uma linha com a regra do integrante. HUD: nome do golpe por 1,2 s sob a barra do chefe (ver P4).
7. Check novo `tools/check_elite_four_kits.gd` (passo fixo):
   - Todo golpe do kit resolve, e cada Pokémon tem ≥ 3 golpes na fase 1.
   - Dentro de um integrante, nenhum `id` se repete fora da lista intencional (§4.4).
   - `tele ≥ tele_min` e nada fere no aviso.
   - Fase 2 e 3 liberam os golpes certos, e a fúria libera o `rage`.
   - Mesma seed dá a mesma sequência.
   - Combo dispara os passos no tempo (±1 quadro). `recover` deixa o corpo parado e com `taken_k`.
   - `channel` é interrompido com `break_pct` e completa sem ele.
   - Dano fixo ignora barras e ameaça e passa 100% real.
   - `onhit` aplica `slow_t`, `confuse` e Frio.
   - Pior caso ≤ 48 perigos.

   Ajustar `check_elite_four.gd` para o nível 5 vir de `levels` e não do sorteio.
8. Rodar `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`.

### E1. Lorelei: lógica e dados — concluída em 2026-12-12 (registro em §13)

Kit completo de §5.1, regra Geada, `ice_patch`, `wave_wall`, `beam_sweep`, `mirror` e `frost-spin` com inversão.

- Check: Frio 3 → `slow_t` de 1,4 s. A placa de gelo aplica lentidão. A parede de Surfar tem vão ≥ 90 px e a ≥ 120 px
  da posição projetada. Ócio cura 8% sem dano e não cura com dano.
- Bot (`sim_run --site=elite_four`, easy e normal, seed 1) para comparar a morte e o tempo de luta com o antes. O
  dono joga a câmara.

### E1v. Visual Lorelei (subagente) — concluída em 2026-12-12 (registro em §14)

Skins `SK_E4` de Lorelei em `elite_lorelei.gdshaderinc`, flocos de Frio, sinais de canal, Exposto e guarda, pista
pixelada e capturas.

### E2 / E2v. Bruno — E2 (lógica e dados) concluída em 2026-12-12 (registro em §15); E2v concluída em 2026-12-12 (registro em §16)

Mesma estrutura de E1 e E1v. Check do ritmo: os pontos de batida acendem nos tempos certos e cada finalizador deixa
Exposto. Check da Queda do Chute Alto ao errar. Check do `coil` com a abertura girando e do agarrão.

### E3 / E3v. Agatha — E3 (lógica e dados) em 2026-12-13 (registro em §18); E3v em 2026-12-13 (registro em §19)

Check de Engano: só a cópia real fere e só ela tem a marca `shadow = 1`. A escuridão do Pesadelo dura 5 s e não
afeta o HUD. Sombra Noturna faz 12 × dificuldade. Comedor de Sonhos só sai com o jogador confuso. Visual com o
`dark`, feito como **um** quad de tela pixelado com borda pontilhada, um único material e sem `BackBufferCopy`
(CLAUDE.md 1.5).

### E4 / E4v. Lance — E4 (lógica e dados) em 2026-12-13 (registro em §20); E4v em 2026-12-13 (registro em §21)

Check: Recarga depois de todo Hiper-raio. Dança do Dragão é interrompível e acumula até 3. Fúria do Dragão dá 18 ×
dificuldade. Velocidade Extrema cruza a arena 4 vezes.

### E5. Fechamento

- Bot nas quatro câmaras (easy e normal).
- Partida do dono.
- Ajuste de `k` e `rest` só nos dados.
- Medição de desempenho: `capture_gym_moves --league --bench=1`, pior caso de cada integrante, 2 rodadas, mais
  `stress_horde.tscn --site=elite_four` 2 vezes antes e depois. Usar `--fixed-fps 60 --disable-vsync` e
  `__GL_SYNC_TO_VBLANK=0`.
- Suíte inteira.

Uma fatia só começa quando a anterior cumpre os critérios (CLAUDE.md 2.1). E1v pode rodar em paralelo com E2
(lógica), porque os arquivos são diferentes: `.gdshaderinc` de um lado, dados e `GymMon` do outro. Os dois não podem
mexer em `legend_hazard_art.gd` ao mesmo tempo. Por isso as faixas de skin `SK_E4_*` de todos os integrantes são
reservadas já em E0.

---

## 8. Critérios de aceite

- [ ] Nenhum Pokémon da Liga usa `_roll_moves`. O repertório vem do `kit` e é o mesmo a cada entrada com a mesma seed.
- [ ] Cada Pokémon tem ≥ 3 golpes próprios na fase 1 e ganha pelo menos um golpe novo na fase 2 ou 3. Cada ás tem um
  golpe de fúria único.
- [ ] Nenhum `id` se repete dentro de um integrante, exceto a lista intencional do §4.4, conferida em check.
- [ ] A regra de cada integrante aparece no cartão e funciona em jogo: Geada, Ritmo, Engano e Céu.
- [ ] Todo aviso dura ≥ 0,45 s e não fere. Todo golpe com `recover` deixa o corpo parado e com dano recebido ×1,25.
- [ ] O dano médio por segundo de cada Pokémon na Normal fica entre 100% e 110% do atual, numa conta de referência
  registrada no plano. A morte do bot na primeira câmara não pode ficar mais fácil que hoje: era aos 126 s na
  Normal e aos 246 s na Fácil.
- [ ] O pior caso de cada integrante fica ≤ 48 perigos e o custo do desenho fica dentro de +0,6 ms (meta dos
  ginásios). Estresse com o mesmo número de nós entre repetições e média sem regressão acima do ruído (≤ 0,5 ms).
- [ ] As capturas mostram os 20 Pokémon com telegrafias distintas entre si, conferidas pela sessão principal.
- [ ] `check_legend_*` dá o mesmo resultado antes e depois da extração. Os ginásios não mudam: `check_gym_*` verdes.
- [ ] A suíte inteira passa em `tools/run_checks.sh`.
- [ ] Sem alocação no `_physics_process` de `GymMon`, `LegendHazards` e `hazard_casts`. A linha do tempo é tipada e
  pré-alocada. Tipos estáticos em tudo.

---

## 9. Riscos

1. **Extrair casts do `LegendBrain`** pode mudar as lutas dos lendários. Mitigação: comparação de perigos por seed
   antes e depois (E0.1) e mais nada mudando no mesmo commit.
2. **Shader novo compila no meio do aviso.** O primeiro uso de uma família custou cerca de 0,27 s no passado. O
   aquecimento atual (`_warm_family`) aquece uma família só. Mitigação: na Liga, aquecer a família de ginásio, a
   nova família e as famílias de lendário usadas (gelo, elétrico e Mewtwo) na apresentação do integrante, com o jogo
   parado.
3. **Leitura sobreposta.** O evento da câmara mais um golpe grande podem ficar ilegíveis. Mitigação: `busy()` e só
   golpes leves durante o evento.
4. **Efeitos que irritam.** Confusão e lentidão em sequência frustram. Mitigação: durações curtas, de 1,2 a 2,0 s,
   e nenhum golpe que confunde enquanto `conf_t > 0` (o golpe troca para outro do kit).
5. **Fator de barras cumulativo.** Com combos, ×2,12 na cadência sufoca. Mitigação: `bar_cd_cap` (P1).
6. **Teto de 1% por acerto** torna `break_pct` dependente do número de acertos do jogador. Mitigação: calibrar com a
   partida do dono, e talvez trocar por contagem de acertos.
7. **Corpo saindo da arena** em `leap`, `dive`, `burrow` ou `blink`. Mitigação: `ArenaGrid.nearest_free` e o centro
   e raio da `GymArena`, como em `arena_ground._emerge`.
8. **O bot não mede leitura**: ele foge da horda e não lê telegrafias. A calibragem final depende da partida do dono.
9. **Escopo grande.** São 20 Pokémon e cerca de 90 golpes. Por isso as fatias são por integrante, e cada uma é
   jogável sozinha: as câmaras sem kit continuam no sorteio antigo até a fatia delas.

---

## 10. Perguntas ao dono, com recomendação

1. **P1. Bônus de barras na cadência.** Hoje é cumulativo na equipe (×2,12 no ás). A recomendação é manter o
   acúmulo no dano e limitar a cadência a ×1,35 (`bar_cd_cap`). Os combos e as fases já aumentam a pressão.
2. **P2. Janela de punição.** Ela deve aumentar o dano recebido ou só deixar o Pokémon parado? A recomendação é
   ×1,25 (Exposto), com sinal visual claro, porque dá recompensa a quem lê.
3. **P3. Estados novos no jogador (sono e paralisia).** A recomendação é não criar. Usar `slow_t`, `confuse` e o
   Frio de Lorelei, que se apoia em `slow_t`.
4. **P4. Nome do golpe na tela.** A recomendação é um rótulo pequeno sob a barra do chefe por 1,2 s, só na Liga. O
   dono prefere HUD mínimo, por isso a pergunta.
5. **P5. Dano fixo.** A recomendação é Fúria do Dragão 18 e Sombra Noturna 12, × dificuldade, 100% real, sem
   ameaça nem barras.
6. **P6. Equipes repetidas** (Onix, Gengar e Dragonair duas vezes). Manter as equipes canônicas de RBY com kits
   diferentes (recomendado) ou trocar o segundo por outra espécie?
7. **P7. Cura e buff do chefe** (Ócio, Fortalecer, Dança do Dragão, Comedor de Sonhos). A recomendação é manter,
   todos interrompíveis ou condicionais, porque ensinam a usar o dano em rajada.
8. **P8. Ginásios.** A infraestrutura de `kit` vale também para os 8 líderes. A recomendação é aplicar numa fatia
   futura, depois de validar a Liga.

## 11. Verificação deste plano

- Lidos: `data/elite_four.json`, `league_halls.json`, `gym_moves.json`, `gyms.json`, `legend_attacks.json`,
  `balance.json` (`boss`), `difficulty.json`, `regions.json` (ameaça), `scripts/gyms.gd`, `gym_mon.gd`,
  `gym_battle.gd`, `legend_hazards.gd`, `legend_hazard_art.gd` (famílias), `legend_brain.gd`, `rift_system.gd`
  (poder dos lendários), `arena_league.gd`, `arena_ground.gd` (Cavar do Dugtrio), `charmander.gd` (`slow_t`,
  `confuse`), `wild_enemy.gd` (`hurt` e teto de 1%) e os planos `2026-12-11-elite-four`,
  `2026-12-10-ataques-dos-lideres` e `2026-12-11-chefes-dano-real-e-regen`.
- A tabela de §1.3 saiu dos JSON com Python: tipos de `pokedex.json`, tamanho do pool por tipo e fator de barras
  `1 + 0,08 × (3j .. 3j+2)`.
- O jogo web (`/home/gustavo/Work/personal/apokelypse`) **não tem Elite 4**: a busca por "lorelei", "elite four" e
  "bruno" em `js/` não encontrou nada. Os números deste plano são do port. Os do web se limitam aos já usados pelos
  sistemas reaproveitados.
- Nada foi jogado nem executado no Godot para este plano.

## 12. Registro da fatia E0 (2026-12-12)

### 12.1 O que entrou

- `scripts/hazard_casts.gd` (novo, `HazardCasts`, estático): `CastCtx` pré-alocado e `Timeline` tipada (64 passos,
  compacta os feitos quando enche). Casts extraídos do `LegendBrain`: `rot_cone`, `radial_waves`, `drift_zones`,
  `sectors_close` (com `sectors = false` para só o anel), `strikes` (+ `OP_STRIKE`), `volley`, `marks` (+ `OP_MARK` e
  `OP_MARK_STORM`), `edge_lines` (generalizado para N) e `fissures` (só as linhas). Casts novos: `beam_sweep`,
  `wave_wall`, `cage`, `coil`, `cross`, `elemental`, `orbit_launch` e `edge_converge`. O `combo` é a linha do tempo
  (`OP_SUB`) no `GymMon`.
- `scripts/legend_brain.gd`: delega esses casts e troca o `Array[Dictionary] _events` pela `Timeline` (`OP_DASH` e
  `OP_TWINS` continuam tratados no próprio cérebro). Os demais casts de lendário ficaram no lugar.
- `scripts/legend_hazards.gd`: `onhit`, `onhit_s`, `true_k` e `tag` (todos no swap-remove); efeitos `ON_SLOW`,
  `ON_CONFUSE`, `ON_FROST` (contador `frost_hits` para o dono), `ON_DROWSY` (`drowsy_s` para o dono) e `ON_GRAB`
  (puxa para `grab_to`); a abertura do `RING` gira com `spin` depois do aviso; o empurrão por `thick < 0` ficou
  documentado; faixas `SK_E4_0` + 16 × estágio reservadas (sem desenho).
- `scripts/gyms.gd`: enum `C_*` e `CAST_NAMES` (os 13 padrões de ginásio também viram `cast`); `Move` com os campos do
  kit; `Rule`; `Member.kit` e `Member.rule`; `Gym.rule`; `kit_from` (uma vez, tipado, `steps` por índice, `use_gym`
  herdado no nível 5 e sobrescrito), `rule_from`, `gym_move`, `kit_repeats`; raiz da Liga lida em `exposed_k`,
  `bar_cd_cap`, `league_tele_min` e `repeat_ok`. `moves.slots` virou opcional.
- `data/elite_four.json`: só a raiz nova (`exposed_k` 1,25, `bar_cd_cap` 1,35, `tele_min` 0,45, `repeat_ok` com
  `dragon-rage`, `outrage`, `twister`, `dragon-dance`, `shadow-punch` e `hypnosis`). **Nenhum kit nem regra**: a Liga
  segue com o sorteio antigo até a fatia de cada integrante.
- `scripts/gym_mon.gd`: caminho com `kit` (sem `_roll_moves`): `_pick_kit` por fase, peso (× 1,6 no recém-liberado) e
  fúria, sem repetir o último e sem golpe grande (`big` = fúria ou aviso ≥ 0,9 s) durante `arena_league.busy()`; fase pelas
  barras; operações de corpo (`leap`/`dive`/`burrow` com sombra que segue até `lock` e pouso em
  `ArenaGrid.nearest_free`, `blink`/`blink_behind`, `guard`, `channel` com `heal`/`buff_dmg`/`buff_cd`, `recover` com
  Exposto, `mirror`); linha do tempo de combo; Frio e Bocejo; dano fixo (100% real, `fixed × boss_dmg_mul`); poças
  (`leave`); rótulo do golpe. Teto `bar_cd_cap` na pausa. `setup(..., arena)` recebe a arena só na Liga
  (`hazards.set_arena(center, radius − 28)`).
- `scripts/wild_enemy.gd`: `taken_k`, aplicado depois do teto de 1% por acerto.
- `scripts/arena_league.gd`: `busy()`.
- `scripts/gym_battle.gd`: passa a arena ao `GymMon` na Liga.
- `scripts/gym_intro.gd`: linha "REGRA" quando o integrante tem `rule`. `scripts/hud_bosses.gd`: chip com o nome do
  golpe sob a placa por 1,2 s, só para cérebro com kit (P4).
- `tools/check_elite_four_kits.gd` (novo, passo fixo) e `tools/check_elite_four.gd` (nível máximo lido de `levels`).

### 12.2 Desvios e decisões

- **Tempos da linha do tempo em 64 bits** (`PackedFloat64Array`), e `true_k` também, em vez de 32 bits: o
  `Array[Dictionary]` antigo comparava em 64 bits e o `hurt` recebia `_true_frac` sem arredondar. Com 32 bits um passo
  podia cair num quadro diferente e o dano real mudar no último dígito.
- **`bar_cd_cap` só vale para quem tem kit.** Sem kit, a cadência continua × 2,12 no ás (o `check_elite_four` segue
  igual). Cada integrante ganha o teto na fatia dele.
- **`set_arena` vale para a Liga inteira**, com ou sem kit. Efeito único: bola que sai do disco some (o jogador não sai
  do disco).
- **Números do kit são finais**: `tele` absoluto (mínimo 0,45), geometria do kit sem × tamanho do nível. O que vem de
  `use_gym` é convertido para o nível 5 no carregamento (aviso × 0,9, `r`/`w` × 1,3, `n` + 2) e o kit sobrescreve.
  Dano do kit: `dmg × k × levels.dmg[4] × dmg_k × buff`.
- Campo novo `waves` (ondas de `radial_waves`, salvas de `volley`).
- O check carrega `gym_mon.gd` em tempo de execução: ele usa autoloads (`Rng`, `Balance`), que não existem quando um
  script `SceneTree` compila.

### 12.3 O que ficou para as fatias seguintes

- `mind_wave` (`_cast_wave`) e `decoys` não foram extraídos (Slowbro em E1, Gengar em E3). Também ficaram no
  `LegendBrain` todos os casts fora da tabela do §3.4.
- `wave_wall` sem `push` (o `F_PULL` puxa para a origem da linha, não para o ponto mais próximo): E1.
- `orbit_launch`: as bolas nascem no anel e saem em espiral no golpe; não orbitam durante o aviso (E4/E4v).
- `leap`: o corpo fica parado e aparece no pouso; sem animação de salto (E1v).
- `mirror` só repete casts de padrão de ginásio (via `mimic`) e não desenha as imagens (E1/E1v).
- `dark`, a troca de golpe que confunde enquanto `conf_t > 0` (risco 4) e o aquecimento das famílias de shader (risco
  2) não entraram.
- Corpo sumido (`dive`, `burrow`, `blink`) continua sendo alvo dos tiros do jogador; decidir em E1/E3.
- Dois `dash` num combo com intervalo menor que aviso + corrida reiniciam a investida. O Chifre de Gelo (§5.1, passos
  0 e 0,9 com aviso 0,6 + corrida 0,5) precisa de ajuste de dados em E1.

### 12.4 Verificação

- **Lendários iguais antes e depois (critério de E0.1).** Antes de mexer no `LegendBrain`, um script temporário
  (`tools/tmp_legend_ref.gd`, apagado no fim) gravou numa seed fixa, para Articuno, Zapdos, Moltres, Mew e Mewtwo: cada
  ataque disparado à mão por 7 s (420 quadros, instantâneo a cada 6) e o sorteio natural por 25 s em cada fase.
  Cada instantâneo traz a posição do corpo, o `hold_t`, os acertos e o dano no jogador falso (com a parte real) e,
  por perigo, tipo, flags, skin, posição, velocidade, direção, raio, alcance, espessura, tempo, aviso, golpe, dano,
  giro, abertura e `ring0`. São 17 848 linhas, iguais em duas rodadas. Depois da extração, depois de `onhit`/`true_k`/
  `gap_spin` no `LegendHazards` e depois do `GymMon`, o arquivo saiu **idêntico byte a byte** (`cmp`).
  `check_legend_attacks` e `check_legend_fight` passam. O `capture_legend_attacks` precisa de janela e não foi rodado.
  Só foi ajustada a leitura de `_safe` para `_ctx.safe`.
- `tools/check_elite_four_kits.gd` passa. Usa um kit de teste com 34 golpes e cobre todos os casts e operações. Pior
  caso: 20 perigos (`radial_waves`, 2 × 10).
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 25 checks verdes. Na primeira rodada falhou
  `check_legend_fight`: um `print` de depuração lia `brain._events`. Ele passou a ler `_ctx.tl.left` e o check voltou a
  passar.
- Suíte inteira (`tools/run_checks.sh`): **311 checks, 0 falhas** (304 s).
- **Desempenho.** O laço de perigos ganhou 1 ramo (abertura do anel) e 4 cópias no swap-remove. Medição com
  `tools/bench_gym_k3.gd` (Pewter, chefe atirando, 20 s depois de 3 s), `__GL_SYNC_TO_VBLANK=0 --fixed-fps 60
  --disable-vsync`, intercalando antes (`git stash`) e depois:
  - antes: média 2,39 / 2,39 / 2,58 / 2,51 ms (≈ 2,47);
  - depois: média 2,40 / 2,58 / 2,57 / 2,55 / 2,56 / 2,43 ms (≈ 2,52);
  - `nodes` 1043 e `draws` 92 iguais nos dois casos.
  A diferença de 0,05 ms fica dentro do ruído, abaixo do limite de 0,5 ms. A horda não foi tocada, por isso o
  `stress_horde.tscn` não foi rodado.
- **Não verificado**: nada foi jogado. O HUD do nome do golpe e a linha "REGRA" do cartão não foram vistos na tela,
  porque a produção ainda não tem kit nem regra. Também não foram vistos o pouso dentro do disco com a `ArenaGrid` real
  e o `busy()` com o evento real da câmara (o check usa um evento falso).

## 13. Registro da fatia E1, Lorelei (2026-12-12)

### 13.1 O que entrou

- `data/elite_four.json`: `rule` da Lorelei (`id` frost, `name` "Geada", `frost_max` 3, `frost_decay_s` 4,0,
  `frost_slow_s` 1,4, "Três acertos de gelo te deixam lento.") e o `kit` dos cinco Pokémon com os golpes, fases, avisos,
  parâmetros e `recover` do §5.1. `moves` ficou só com `every` 2,4 e `dmg` 7 (sem `slots`). Bruno, Agatha e Lance não
  mudaram (sorteio antigo).
- `scripts/gyms.gd`: cast `mind_wave` (antes de `combo` no enum); campos novos de `Move`: `opener`, `leave_n`,
  `channel_taken`, `ahead`, `offset`, `n_phase3`, `flip_at`, `flip_phase`, `gap_min`; fim de canal `smash`;
  `Rule.name`; um passo de combo pode apontar para qualquer outro golpe do kit (o Recolher termina no Canhão de Espinhos,
  que também sai sozinho); canal com `recover` vira erro de dados (o Exposto atropelaria o canal).
- `scripts/hazard_casts.gd`: `mind_wave` extraído do `LegendBrain._cast_wave` (mesma ordem de chamadas ao RNG;
  `LegendBrain` delega); `wave_wall` com lado do vão escolhido (`side`), devolve o lado usado e arrasta (`push`).
- `scripts/legend_hazards.gd`: `F_PULL` numa `LINE` que anda arrasta o jogador no sentido de `vel` a `thick` px/s (a
  parede do Surfar). Nenhum lendário usa `F_PULL` em linha.
- `scripts/gym_mon.gd`:
  - Surfar: parede com vão ≥ 90 px a ≥ `gap_min` (120) px do jogador projetado; na fase 3 a segunda parede nasce 0,9 s
    depois (`OP_OWN`/`OWN_WALL` na linha do tempo), com o vão medido nessa hora e do outro lado do jogador; arrasto de
    120 px/s. O corpo volta a agir aos aviso + 0,6 s (+ 0,9 s), enquanto a onda anda.
  - Onda Mental (`mind_wave`, skin `SK_MIND_WAVE` do Mewtwo).
  - Pancada (`leap`): a sombra segue o jogador até `lock`; depois o corpo voa em linha reta até ela nos últimos `lock` s
    e pousa em `_clamp_arena` (disco + `ArenaGrid.nearest_free`). O arco no ar fica para o E1v.
  - Espelho Gélido: imagens a ±150 px do jogador (cortadas na arena), desenhadas no `_draw` da `DashLane` (filho do
    corpo, sem nó novo) com o quadro atual do sprite do próprio Pokémon a 45%; os 2 golpes de topo seguintes, e os
    passos deles, se repetem de cada imagem com k 0,5 (padrões de ginásio; a investida não).
  - Dança Gélida: sentido do giro sorteado; na fase 3 os perigos do golpe (e das imagens) ganham uma marca e o giro
    inverte aos aviso + 1,0 s (`OWN_FLIP`).
  - Recolher (guarda × 0,4 por 2 s, termina no Canhão de Espinhos), Ócio (canal de 2,5 s, cura 8% se não perder 5%),
    Quebra-Concha (`opener`: sai uma vez assim que a fase 3 chega; canal de 1 s sem interrupção; depois pausa × 0,7 e
    dano recebido × 1,25 até cair, também por cima do Exposto e da guarda via `_taken_base`).
  - O Exposto não começa com canal ou guarda em curso e segura o corpo até o fim (a investida que acaba não o solta).
  - Placas de gelo (`ice_patch`, zona sem dano, lentidão 0,6 s): do Granizo (uma por pedra, só dos perigos com dano), do
    Deslize Glacial (`leave_n` 5 pela pista, no meio de cada quinto da corrida) e do Zero Absoluto (`leave_n` 2 por setor
    que feriu, a 1/3 e 2/3 do raio, 4 s).
  - Frio (regra), Bocejo e efeitos já vinham do E0; agora com dados reais.
  - Golpe que confunde não é sorteado com o jogador confuso (`conf_t > 0`): sai outro do kit (risco 4).
  - Combo: um passo de investida espera a investida anterior acabar (Chifre de Gelo com passos em 0 e 1,2 s).
  - `burst` do kit com `ahead` (o Soco de Gelo bate à frente de quem golpeia); `fan` do kit com `stagger` (Lança de
    Gelo escalonada da esquerda para a direita); investida com k 0 não fere (o deslize do Soco de Gelo).
  - O empurrão (`push`) saiu dos padrões `cone`/`pulse` e ficou num lugar só (`_post`): círculo e cone empurram para
    fora, a linha arrasta no sentido dela.
- `scripts/gym_intro.gd`: a linha REGRA mostra o selo com o nome ("GEADA") e o texto; a linha de cima diz "Golpes fixos
  por Pokémon" quando a equipe tem kit.
- Ferramentas: `tools/check_elite_four_lorelei.gd` (novo), `tools/check_elite_four.gd` (kit só na Lorelei e o nome do
  golpe sob a barra do chefe, lido da HUD real), `tools/capture_gym_moves.gd --league=<estágio>` (folha por integrante
  e cartão; com `--bench=1`, o pior caso por Pokémon), `tools/capture_elite_duel.gd` (novo: duelo real com HUD),
  `tools/sim_run.gd` (linhas do duelo: quem entra, quando, com quanta vida) e `tools/elite_dps.py` (a conta do §13.3).

### 13.2 Desvios e decisões

- **Calibragem (§13.3) mexeu em `rest` e `k`, como o §7 E5 prevê.** Com os `k` do §5.1 e `every` 2,4, a conta dava 96%,
  35%, 69%, 63% e 32% do antes. O teto de cadência (P1), as janelas de Exposto e a duração dos golpes longos (Nevasca 2 s,
  Recolher 2 s, Zero Absoluto ~4,8 s) cortam o ritmo; o antes do Lapras chegava a um golpe a cada 0,73 s com ×2,12 no
  dano. Ficou: `rest` 2,2 (Dewgong), 1,45 (Cloyster), 2,6 (Slowbro), 1,45 (Jynx), 1,2 (Lapras; Zero Absoluto 0,75) e
  `k` do §5.1 × 1,0 / 1,45 / 1,36 / 1,35 / 2,5. O Lapras precisou de × 2,5: Pancada k 3,75 (≈ 115 a 125 de dano na Normal
  com o fator de barras do ás), Surfar 2,5, Nevasca 2,0, Zero Absoluto 3,25. É o pico concentrado em golpe legível que
  o §3.2 pede, mas é o número que mais pede a partida do dono.
- **Slowbro "lento"**: `every` 3,2 virou `rest` 2,6 por golpe (o membro segue com `every` 2,4, como pedido); ele continua
  o mais lento da equipe.
- **Chifre de Gelo**: passos em 0 e 1,2 s (o §5.1 dizia 0,9; a primeira investida dura 0,6 + 0,5 s), e o combo espera a
  investida anterior.
- **Soco de Gelo**: deslize de investida curta (360 px/s, 0,25 s, aviso 0,45) sem dano; tapas `burst` r 46 a 70 px à
  frente e o último r 60 a 84 px, com Frio. O §5.1 não dava o dano do deslize.
- **Quebra-Concha não se interrompe** (`break_pct` 0): o risco dele é para o próprio Cloyster.
- **Hidrobomba** herda `n` 3 do `use_gym` (nível 5); cada explosão empurra a 160 px/s.
- **Segunda parede do Surfar** mede o vão na hora em que nasce (0,9 s depois), do outro lado do jogador. Medido na hora
  da primeira, o jogador teria de cruzar 330 px em 0,9 s.
- **Pancada fica alvo dos tiros**: o corpo continua visível no salto. Os golpes que somem com o corpo (`dive`, `burrow`,
  `blink`) já não são alvo: o `Combat` ignora nó invisível (`each_in_circle`, `nearest_ref`). A Lorelei não tem nenhum.
- **`big` false** no Recolher, no Ócio e no Quebra-Concha (não são ataques; não esperam o evento da câmara).
- **Tipos dos golpes**: Beijo Doce Fada, Raio Confuso Fantasma, Pancada/Bocejo/Ócio/Quebra-Concha Normal, Recolher Água;
  os demais Gelo, Água ou Psíquico. O tipo decide a defesa do jogador e a skin provisória.
- **Skins provisórias**: os casts novos usam a skin de ginásio do tipo do golpe (`_skin_of`); os reaproveitados de
  lendário usam a do lendário (`SK_BLIZZARD`, `SK_SHARD`, `SK_PSYCHIC`, `SK_MIND_WAVE`, `SK_SPIKE`/`SK_FREEZE`). Nada
  usa `SK_E4_*` ainda.

### 13.3 Números

**Dano médio por segundo (Normal, `tools/elite_dps.py 0`)**, em "k por segundo" (× 7 × 1,6 × 1,4 = dano por segundo se
cada lançamento acertasse uma vez; o modelo está no cabeçalho da ferramenta):

| Pokémon | Antes | Depois (§5.1 puro) | Depois (calibrado) |
|---|---|---|---|
| Dewgong | 0,364 (5,7/s) | 0,351 (96%) | 0,368 (101%) |
| Cloyster | 0,543 (8,5/s) | 0,193 (35%) | 0,570 (105%) |
| Slowbro | 0,765 (12,0/s) | 0,524 (69%) | 0,801 (105%) |
| Jynx | 1,022 (16,0/s) | 0,640 (63%) | 1,079 (106%) |
| Lapras | 1,750 (27,4/s) | 0,554 (32%) | 1,818 (104%) |

**Bot** (`sim_run --site=elite_four --secs=600 --dex=4 --allies=2 --every=30`, passo fixo; "antes" = os mesmos dados sem o
kit e a regra da Lorelei):

| Modo, seed | Antes | Depois |
|---|---|---|
| Normal, 1 a 6 | morre antes do duelo (93, 101, 146, 111, 101 e 119 s) | igual (o duelo não chega) |
| Fácil, 1 | entra no duelo aos 180 s; morre aos 238 s na Jynx (57 s de duelo, Jynx com 80%) | morre aos 283 s no Lapras (103 s de duelo, Lapras com 98%) |
| Fácil, 2 | vence a Lorelei em 38 s; morre aos 344 s com o Bruno | vence em 41 s; morre aos 357 s com o Bruno |
| Fácil, 3 | vence a Lorelei em 84 s; morre aos 348 s com o Bruno | morre aos 251 s no Lapras (71 s de duelo, Lapras com 8%) |
| Fácil, 4 a 6 | morre antes do duelo | igual |

Na seed 1 (a do critério do §8) o bot foi mais longe: o critério "não pode ficar mais fácil" **não passa nela**. Na seed 3
ficou mais difícil e na 2 igual. O bot anda em círculo a 126 px/s o tempo todo e não lê aviso: os golpes do kit miram o
ponto em que ele está, e o movimento constante esquiva por acaso (Dewgong tirou 9 de vida em 17 s, antes 29). A conta de
dano ficou dentro da meta; subir mais a cadência só pelo bot passaria de 110%. Decisão do dono na partida (risco 8).

**Pior caso de perigos**: 44 (Cloyster, dois Canhões de Espinhos seguidos depois do Quebra-Concha), na luta natural de
45 s por fase do check. Teto 48.

**Desempenho** (`__GL_SYNC_TO_VBLANK=0 godot --fixed-fps 60 --disable-vsync -s tools/capture_gym_moves.gd -- --league=0
--bench=1`, todos os golpes de ataque de cada Pokémon juntos, perigos visíveis × escondidos, 2 rodadas, RTX 3050 Laptop,
1280 × 720):

| Pokémon | Δ médio (rodadas 1 / 2) | `_draw` médio / máx | perigos máx |
|---|---|---|---|
| Dewgong | +0,04 / +0,04 ms | 29 / 57 µs | 18 |
| Cloyster | +0,03 / +0,03 ms | 46 / 95 µs | 31 |
| Slowbro | +0,12 / +0,12 ms | 25 / 41 µs | 8 |
| Jynx | +0,03 / +0,03 ms | 27 / 51 µs | 8 |
| Lapras | +0,10 / +0,09 ms | 36 / 91 µs | 16 |

Dentro de +0,6 ms. `tools/bench_gym_k3.gd` (Pewter, para ver se o ramo novo do `F_PULL` mudou algo): 2,37 e 2,38 ms,
`nodes` 1043 e `draws` 92, iguais ao E0 (2,39 a 2,58 ms). A horda não foi tocada; `stress_horde.tscn` não foi rodado.

### 13.4 Verificação

- `tools/check_elite_four_lorelei.gd` (novo, passo fixo, produção): regra e kits do §5.1 (ids na ordem, sem `slots`,
  ≥ 3 golpes na fase 1 e ≥ 1 depois, fúria só no ás, sem repetição, aviso ≥ 0,45, canal sem Exposto, outros
  integrantes ainda sem kit); Frio (2 sem lentidão, decai aos 4 s, 3 → `slow_t` 1,4 e zera; o Raio Aurora soma);
  Granizo com 8 placas sem dano e com lentidão de 0,6 s; Deslize Glacial com 5 placas e Exposto; Chifre de Gelo com 2
  investidas inteiras e Exposto; Recolher (× 0,4, nada na guarda, Canhão no fim); Quebra-Concha (abre a fase 3, uma vez,
  × 1,25 e pausa × 0,7, guarda × 0,5 depois); Ócio (cura 8% sem dano; interrompido com 5%, não cura); Bocejo (lentidão
  1,5 s depois do acerto); Hidrobomba (3 explosões que empurram); Onda Mental; Espelho (imagens a 150 px, repete o 1º
  golpe com k 0,5 e o efeito, repete os passos do Soco de Gelo, o 3º não); Dança Gélida (não inverte na fase 2, inverte
  aos 1,0 s na 3); Beijo Doce e Raio Confuso fora com o jogador confuso; Surfar em 5 posições (vão ≥ 90 px a ≥ 120 px,
  arrasto), fase 3 com a segunda parede aos 0,9 s do outro lado; Pancada pousa na sombra travada e fica Exposto; fúria
  com Zero Absoluto e 6 placas sem dano; nada fere no aviso; luta natural de 3 × 45 s por Pokémon (fases e fúria na
  hora certa, todos os golpes saem, mesma seed = mesma sequência, pior caso ≤ 48).
- `tools/check_elite_four.gd`: kit só na Lorelei; o nome do golpe aparece no chip da HUD real sob a barra.
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 26 verdes. Suite inteira (`tools/run_checks.sh`):
  **312 checks, 0 falhas** (305 s).
- Capturas (olhadas): `docs/elite-four-moves/lorelei.png` (cada golpe de topo dos 5, aviso em cima e golpe embaixo),
  `lorelei-cartao.png` (selo GEADA e texto, sem encostar na borda da faixa) e `lorelei-duelo.png` (duelo real: arena,
  golpes e o chip do nome sob a barra).
- **Não verificado**: ninguém jogou. A leitura dos avisos provisórios (skins de ginásio por tipo), a placa de gelo no
  chão real e o Espelho só com o sprite transparente dependem do E1v. O `mind_wave` extraído não teve a comparação byte a
  byte do E0 (o script temporário foi apagado); a ordem de chamadas é a mesma e `check_legend_*` passa.

### 13.5 Para o E1v (visual Lorelei)

- Trocar `_skin_of` (um lugar só) e a skin passada a `_leave_at` por `SK_E4_0 + n` na família `elite_hazard` com
  `elite_lorelei.gdshaderinc`: Raio Aurora (faixas de aurora e seta do sentido), Deslize Glacial (pista), placas de gelo
  (borda serrilhada, reflexos), Granizo, Onda Gélida, Chifre de Gelo, Lança de Gelo, Espinhos Fixos, Hidrobomba
  (empurrão), Bocejo (bolha), Beijo Doce (corações), Soco de Gelo, Dança Gélida (seta que pisca na inversão), Surfar
  (crista e vão marcado), Raio Confuso, Pancada (sombra que cresce) e as placas do Zero Absoluto. Os reaproveitados de
  lendário ficam com a skin dele, tingida.
- Corpo: flocos de Frio sobre o jogador (`GymMon.frost` 0..3), sinais de guarda (`op` 3), canal (`op` 4), Exposto
  (`op` 5) e a concha rachada depois do Quebra-Concha (`_taken_base` > 1); arco do salto (`op` 1 com `_op_fly`,
  `_op_t`/`lock`); imagens do Espelho (`_draw_mirror`, `MIRROR_TINT`); pista tracejada da investida (`_draw_lane`).
- Não mudar números de jogo; o `tag` dos perigos é usado pela sombra do salto e pela inversão do giro.

### 13.6 Riscos para o E2 (Bruno)

- O Lapras × 2,5 e o bot da seed 1 mostram que a conta e o bot discordam; o E2 deve rodar o bot em mais de uma seed.
- Combos com investidas seguidas já esperam a anterior; passos podem apontar para golpes de topo.
- Faltam para o Bruno: Queda do Chute Alto ao errar, pontos de ritmo, finalizador sempre com Exposto, agarrão com
  combo de 4, `coil` com o Onix 2. `cage`, `cross`, `elemental` e `burrow` existem desde o E0, mas só o check de teste
  os usa.
- `capture_elite_duel.gd` só chega à primeira câmara; para o Bruno ela precisa avançar a run.

## 14. Registro da fatia E1v, visual da Lorelei (2026-12-12)

### 14.1 O que entrou

- **Família nova `shaders/elite_hazard.gdshader`** (7ª, `LegendHazardArt.ELITE_FAMILY` = 6, escolhida em `family_of` para
  `skin ≥ SK_E4_0`; o shader recebe `n = skin − SK_E4_0` e despacha por `n / E4_PER_STAGE`). Peças comuns aos quatro
  integrantes: `EPal` (paleta curta), tempo em quadros de 12 por segundo (`e4_q`, `e4_frame`), contorno de aviso com
  falhas e fio tracejado (`e4_edge`), contorno tracejado do golpe (`e4_rim`), camada de motivos (`e4_cell`) e
  deslocamento girado na grade de arte (`e4_rot_off`). Inclui `legend_common` e um `.gdshaderinc` por integrante.
  `elite_bruno`, `elite_agatha` e `elite_lance` são stubs (uma função que devolve `sk_basic`).
- **`shaders/elite_lorelei.gdshaderinc`**: 17 skins (`L_*`, ordem de `GymMon.E4_SKINS[0]`): Raio Aurora (colchetes,
  seta verde do sentido; faixas de aurora de 2 pixels verdes e violeta com vãos que deslizam 1 pixel por quadro, cortinas e
  fio do eixo), placa de gelo (borda serrilhada, diagonais ralas, trincas, 2 reflexos em cruz que piscam alternados, nasce
  crescendo e some em pontilhado), Granizo (pedra 5×5 caindo sobre a sombra que cresce, mira em cruz; estilhaços, flocos e
  onda de choque), Onda Gélida (abertura em verde da aurora, raio final pontilhado; faixa de flocos com crista e geada
  atrás), Canhão de Espinhos (pingente 3×7 apontando o rumo, rastro), Lança de Gelo (pingente na ponta; três pingentes
  correndo que racham em 3 quadros), Espinhos Fixos (estacas caindo; estacas em pé com sombra, borda serrilhada e pulso da
  zona), Previsão (relógio de 12 marcas violeta que se apagam no sentido horário = tempo que falta, olho que pisca; jorro
  em anéis), Bocejo (bolha que balança em degraus, brilho, dois "z" subindo), Hidrobomba (setas para fora nos 8 rumos;
  ondas, gotas e espuma), Beijo Doce (coração 7×6 violeta, rastro de brilhos), Soco de Gelo (quatro nós fecham das
  diagonais; choque e 8 pingentes), Dança Gélida (seta do sentido na ponta, que pisca em violeta quando o giro vai
  inverter; fileira de flocos por braço, grãos atrás do giro), Surfar (crista de espuma em degraus, linhas de onda
  tracejadas, borrifo atrás; o vão marcado por gotas que caem e um fio verde), Pancada (sombra pontilhada que cresce e
  marcas de impacto; trincas, anel de neve e flocos), Zero Absoluto/setores (geada que se ramifica até a frente do tempo;
  raios de gelo do centro) e Raio Confuso (orbe com espiral verde e violeta que gira).
- **Skins por golpe** (`scripts/gym_mon.gd`): tabela `E4_SKINS` (id → n por integrante; `@ice_patch` para a placa). Um
  lugar só decide: `_skin_of` (kit → elite, senão o tipo), `_skin_or` (kit → elite, senão o lendário), `_e4_skin`. Os
  golpes de padrão de ginásio do kit (`_spawn`) também recebem a skin do integrante, inclusive nas imagens do Espelho.
  `_leave_at` usa a placa da Lorelei. O integrante (`_stage`) sai de `Gyms.league` no `setup` (com ou sem arena).
- **Lendário tingido**: `LegendHazards.league` (todo `GymMon` com kit) faz `LegendHazardArt` somar 4 ao sentido do giro em
  T1.z das skins de lendário; `legend_common.hz_load` lê a marca e `hz_league` (chamado no fim das 5 famílias de lendário)
  leva a cor para a rampa da tinta do integrante, por luminância em 4 degraus, meio a meio com a original. Sem a marca
  nada muda (lendários iguais). Na Lorelei: Nevasca (`SK_BLIZZARD`), Onda Mental (`SK_MIND_WAVE`) e o anel do Zero
  Absoluto (`SK_FREEZE`).
- **`hz_sd`** em `legend_common` (a forma que fere, a conta de `_overlaps`); `gym_hazard.shape_sd` passou a chamá-la.
- **Sinais no corpo** (`GymMon._draw_signs`, só com kit; itens do RenderingServer, sem nó novo, limpos e redesenhados só
  enquanto algo aparece; `shaders/elite_body_sign.gdshader` com 3 materiais estáticos compartilhados): guarda (silhueta
  clara deslocada 1 pixel de arte para os 4 lados, atrás do sprite, com uma falha que corre), canal (o sprite pulsa na cor
  do integrante em degraus e um anel de 16 partículas de pixel fecha nos pés), Exposto (sprite dessaturado a 60% e 3
  estrelas 3×3 com sombra orbitando a cabeça), concha rachada (`_taken_base > 1`: trinca escura com borda clara),
  arco do salto (`set_pose` do `PmdSprite` em degraus de 2 px, altura 46 px, e sombra pontilhada no chão), imagens do
  Espelho (quadro atual do sprite em Bayer 4×4 por pixel de arte, tinta ciano, tremulando a 12 qps) e Frio (1 floco
  hexagonal 5×5 com sombra por acerto sobre o jogador, um ponto apagado por acerto que falta). A pista da investida
  (`_draw_lane`, ginásios inclusive) virou dois trilhos tracejados que correm na grade de arte, a frente do tempo no eixo e
  a ponta em seta; ginásios mantêm o vermelho.
- **Aquecimento** (risco 2): `GymMon.kit_families` lista as famílias do kit (ginásio, elite e as de lendário
  reaproveitadas). `LegendHazards.warm_families` faz o `_warm_up` da entrada aquecer todas, e `GymBattle._start_intro`
  (Liga, árvore parada) chama `LegendHazardArt.prewarm` no cartão: um quad de 2 px por família e um retângulo
  transparente por material dos sinais, soltos ao fim do cartão.
- Ferramentas: `capture_gym_moves.gd --league` agora também salva `<integrante>-sinais.png`; `capture_elite_duel.gd`
  recusa a oferta de item no meio do duelo (antes travava na Jynx) e salva `<integrante>-duelo-1x.png` (2 quadros em
  tamanho real).

### 14.2 Desvios e decisões

- **`E4_PER_STAGE` 16 → 20**: a Lorelei precisou de 17 skins e o Lance tem perto de 20 golpes. Nada usava a faixa.
- **Granizo, Lança de Gelo e Hidrobomba** (herdados por `use_gym`) ganharam skin da Lorelei, como pede o §13.5, e não a
  do tipo do ginásio (o §6 dizia manter): assim os 5 Pokémon ficam distintos dos ginásios.
- **Previsão e Canhão de Espinhos** ganharam skin própria (eram `SK_PSYCHIC` e `SK_SHARD`). O anel do Zero Absoluto ficou
  com `SK_FREEZE` tingido (os setores têm skin própria).
- **Nevasca** fica com a skin do Articuno tingida: o aviso dela é um pontilhado denso e o golpe uma neve densa, mais
  cheios que o resto da Lorelei. Mudar seria mexer no Articuno; fica registrado para o dono.
- As faixas cheias ciano e vermelhas que aparecem no duelo são do evento da câmara (`arena_league`, Maré Polar), fora
  desta fatia.

### 14.3 Números

Desempenho (`__GL_SYNC_TO_VBLANK=0 godot --fixed-fps 60 --disable-vsync -s tools/capture_gym_moves.gd -- --league=0
--bench=1`, 2 rodadas, RTX 3050 Laptop, 1280 × 720; Δ = visíveis − escondidos):

| Pokémon | Δ antes (r1 / r2) | Δ depois (r1 / r2) | `_draw` médio antes → depois | perigos máx |
|---|---|---|---|---|
| Dewgong | +0,06 / +0,04 ms | +0,26 / −0,05 ms | 30 → 37–46 µs | 18 |
| Cloyster | +0,03 / −0,00 ms | +0,15 / +0,15 ms | 47–49 → 62–64 µs | 31 |
| Slowbro | +0,11 / +0,11 ms | +0,26 / +0,24 ms | 24–25 → 39–40 µs | 8 |
| Jynx | +0,02 / +0,03 ms | +0,19 / +0,14 ms | 27–28 → 41–46 µs | 8 |
| Lapras | +0,10 / +0,09 ms | +0,07 / +0,24 ms | 36 → 48–55 µs | 16 |

Pior caso +0,26 ms, dentro de +0,6 ms. Nas rodadas de depois a máquina estava mais carregada: o tempo médio com os
perigos escondidos também subiu (1,80 → 1,90–2,36 ms), então parte da diferença é ruído. O `_draw` (CPU) não mudou de
código além de 1 ramo por perigo; a alta de 10 a 15 µs acompanha a carga. Nós: nenhum novo (sinais e aquecimento são
itens do RenderingServer). Draw calls: +1 lote da família elite quando há golpe da Liga; os sinais só desenham com algo
a mostrar (até 6 itens pequenos). Sem alocação no laço por perigo.

### 14.4 Verificação

- Capturas olhadas (`docs/elite-four-moves/`): `lorelei.png` (aviso em cima e golpe embaixo, uma linha por Pokémon),
  `lorelei-sinais.png` (Exposto dos 5, pista, guarda, concha, canal, Espelho, salto e Frio 1 e 2), `lorelei-duelo.png`
  (duelo real dos 5 com HUD) e `lorelei-duelo-1x.png` (tamanho real: o chip "RAIO AURORA"/"DESLIZE GLACIAL" sob a barra
  fica legível). Cada Pokémon tem motivo próprio: Dewgong aurora e placas, Cloyster pingentes e estacas, Slowbro relógio
  violeta, bolha e setas de empurrão, Jynx corações, nós e flocos em braços, Lapras onda em degraus, sombra do salto e
  orbe em espiral.
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 26 verdes. Suíte inteira (`tools/run_checks.sh`): **312 checks, 0 falhas** (342 s).
- **Não verificado**: a animação só foi vista em quadros parados (o deslize das faixas, o piscar dos reflexos e da seta
  da inversão, a tremulação do Espelho e o arco do salto em movimento). O ganho do aquecimento não foi medido (o engasgo
  da 1ª compilação depende do cache de shader do driver). O aviso do Surfar nasce fora do recorte da folha (a parede
  começa atrás do centro da arena); aparece no duelo. A leitura dos avisos claros sobre o chão azul da câmara é mais fraca
  que no chão de pedra das folhas; o dono deve conferir jogando.

### 14.5 Para o E2 (Bruno) em relação à `elite_hazard`

- Preencher só `shaders/elite_bruno.gdshaderinc` (função `e4_bruno(Hz h, int n)`, paleta própria em `EPal`) e a entrada
  1 de `GymMon.E4_SKINS`. As peças comuns (`e4_edge`, `e4_rim`, `e4_cell`, `e4_rot_off`, `e4_q`) já existem; o que for de
  uso de mais de um integrante sobe para `elite_hazard.gdshader`.
- Golpe sem entrada na tabela cai na skin do tipo (ginásio) ou do lendário tingido, sem quebrar nada.
- Placas/poças de veneno e fogo: seguir o padrão `@ice_patch` (`LEAVE_ICE_KEY`) com uma chave por tipo de poça.
- Os sinais do corpo já valem para o Bruno (Exposto, guarda do Contra-Ataque, canal do Fortalecer). Faltam os pontos
  de ritmo e a Recarga com fumaça (Lance).


## 15. Registro da fatia E2, Bruno: lógica e dados (2026-12-12)

### 15.1 O que entrou

- `data/elite_four.json`: `rule` do Bruno (`id` rhythm, `name` "Ritmo", "Combos de até 4 tempos. No fim, fica exposto.",
  `beat_pips`) e o `kit` dos cinco Pokémon do §4.2/§5.2. `moves` ficou só com `every` 2,3 e `dmg` 8 (sem `slots`). Agatha e
  Lance não mudaram (sorteio antigo).
  - Onix: Tumba de Rochas (combo cela + 4 pedras dentro dela aos 0,6 s), Cavar, Cauda de Ferro (cone que empurra 140),
    Terremoto (fase 3: 3 anéis aos 0 / 0,55 / 1,1 s com a abertura a +0,45 / −0,45 / +0,45 rad do eixo do jogador).
  - Hitmonchan: Sequência Mach (3 investidas curtas de 0,22 s a 520 px/s, cada uma fecha com um soco r 48 / 48 / 70 na ponta
    da pista), Socos Elementais (ciclo fogo → gelo → trovão), Contra-Ataque (guarda × 0,5 de 1,1 s com o pulso r 140 avisado
    desde o início), Soco Dinâmico (fase 3, r 96, confusão 1,5 s).
  - Hitmonlee: Chute Alto (salto r 66; errou = Queda), Chute Giratório (`use_gym` com n 2, len 260), Chute Elástico (tesoura:
    3 linhas a −0,35 / +0,35 / 0 rad do jogador, a mira segue com o desvio até travar 0,2 s antes), Rasteira (fase 3: anel com
    a abertura a 90° do jogador e o Chute Alto aos 0,7 s).
  - Onix 2: Pedras Furtivas (5 minas de 9 s; saem de novo a cada fase nova e trocam as antigas), Constrição (anel 260 → 90 em
    volta do corpo, abertura girando 0,9 rad/s), Deslize de Pedras (`use_gym`), Fenda Sísmica (fase 3: 4 fendas do corpo, uma
    a cada 0,3 s, e o Cavar aos 1,6 s).
  - Machamp: Golpe Cruzado, Quatro Braços (3 socos r 52 a cada 0,38 s e a Submissão r 70 com agarrão de 120 px), Arremesso
    Sísmico (vórtice r 170 no corpo, puxão 90, e pulso r 120 quando o puxão acaba), Fortalecer (fase 2: canal de 1,6 s,
    +15% de dano até 3, interrompível com 5%), Mil Punhos (fúria: giro de 4 linhas e 3 marcas r 70 a cada 0,6 s).
- `scripts/gyms.gd`: campos novos de `Move`: `fall`, `fall_pct` (Queda), `sink` (entrada visível do Cavar), `in_cage` (chuva
  dentro da cela), `on_body` (vórtice no corpo) e `reopen` (golpe que reabre cada fase).
- `scripts/legend_hazards.gd`: `hit_tag` (marca do último perigo marcado que feriu, para o dono saber se o pouso acertou) e
  desvio da mira `F_AIM` em `gap_a` na linha/cone (0 em tudo que já existia; só o anel usava `gap_a`).
- `scripts/hazard_casts.gd`: `CastCtx.t0`. `marks` e `strikes` gravam os passos a partir do relógio do dono; antes, marcas
  lançadas no meio de um combo saíam todas de uma vez (os passos já estavam "atrasados"). Os lendários não mexem em `t0` (0).
- `scripts/gym_mon.gd`:
  - **Ritmo** (`beat_pips`): ao começar um combo de 2 a 4 passos, `_set_beats` grava um tempo por passo, no instante em que
    ele começa a ferir (fim do aviso; na investida com soco, a chegada). `beat_t` conta; cada tempo que bate acende um ponto
    (`beat_lit`) e toca o som de golpe corpo a corpo lutador (`Sfx.shot_id("melee", "fighting")`; o finalizador toca
    `Sfx.LAND`). Os tempos ficam até o fim do Exposto. Ponto de leitura para o E2v: `beat_n`, `beat_at`, `beat_lit`,
    `beat_t`, `beat_big` (comentado no topo do GymMon).
  - Todo combo do Bruno tem `recover`: o finalizador sempre deixa Exposto.
  - **Queda do Chute Alto**: no pouso, o golpe guarda a marca do círculo; no fim do golpe (depois do impacto), se
    `hazards.hit_tag` não é a marca, ele cai: Exposto de `fall` (1,8 s), perde `fall_pct` (3%) da vida máxima (nunca abaixo
    de 1) e `fallen` fica ligado até levantar. Acertou: o `recover` do salto (0,6 s). Vale também no fim da Rasteira.
  - **Cavar**: visível por `sink` (0,5 s), depois some (`_hide`: invisível, `taken_k` 0) — o Combat ignora nó invisível, então
    os tiros não o miram, e nem dano já a caminho (queimadura, veneno) entra. A frente persegue a 170 px/s até travar 0,6 s
    antes da saída; o rastro fica em `dig_trail[0 .. dig_n − 1]` (um ponto a cada 0,1 s, até 16). Na saída volta visível com
    o dano recebido de antes. O mergulho (`dive`) usa o mesmo `_hide`.
  - **Investida com soco** (`r` > 0 numa investida do kit): o círculo avisado nasce na ponta da pista, acompanha a mira
    enquanto ela acompanha e fere na chegada; a corrida em si não fere.
  - Desvio `offset` nos padrões de ginásio do kit: `nova` (a abertura fica a `offset` rad do eixo do jogador) e `beam` (a
    mira fica `offset` rad ao lado do jogador). O lado sai sorteado uma vez por golpe (`_combo_sign`), só para golpes que
    usam desvio (a Lorelei não sorteia nada a mais).
  - Cela guarda centro e raio (`_cage_at`, `_cage_r`) para a chuva `in_cage`; `coil` passou a fechar em volta do corpo.
  - `reopen`: sai uma vez a cada fase nova (como o `opener`, mas também sai no sorteio) e o lançamento novo expira as minas
    antigas (marca `MINE_TAG + índice`).
- Ferramentas: `tools/check_elite_four_bruno.gd` (novo); `check_elite_four.gd` (kit na Lorelei e no Bruno; o chip do nome do
  golpe conferido nas duas câmaras); `check_elite_four_lorelei.gd` (só Agatha e Lance sem kit); `elite_dps.py` (`vortex` ×
  0,4 por tique, duração de `fissures`, `cage` e `coil`); `capture_gym_moves.gd` (instante do golpe de `cage` e `coil`).

### 15.2 Desvios e decisões

- **Contra-Ataque na fase 1** (o §4.2 dizia 2): com ele na fase 2 o Hitmonchan teria só 2 golpes na fase 1, e o §8 pede ≥ 3.
  O golpe novo dele continua sendo o Soco Dinâmico (fase 3).
- **`recover` nos combos sem Rec. no §5.2** (a regra pede Exposto depois de todo finalizador): Tumba de Rochas 0,6, Rasteira
  0,6 (ou a Queda de 1,8 se o Chute Alto errar), Fenda Sísmica 0,8 e Arremesso Sísmico 0,7. O Contra-Ataque é guarda com um
  passo só: não tem pontos de ritmo nem Exposto.
- **Pontos de ritmo = passos do combo**. Mil Punhos tem 2 tempos (o giro e a primeira das 3 marcas); a Fenda Sísmica, 2 (as
  fendas e a saída do Cavar). Contar cada marca ou fenda passaria de 4 tempos.
- **Terremoto**: abertura de meio-ângulo 0,5 rad (o padrão do `nova`) e centro a ±0,45 rad do eixo do jogador, alternando.
  As duas aberturas se sobrepõem perto do eixo: dá para passar parado no centro ou andando pouco de lado a cada onda. Trocar
  de lado inteiro em 0,55 s pediria ~330 px/s.
- **Tumba de Rochas**: a cela fere 0,5 × k por tique (`F_ZONE`); o "1,0 (cela)" do §5.2 não virou um golpe à parte.
- **Constrição em volta do corpo** (no E0 o `coil` nascia no jogador e nunca fechava sobre um jogador parado). A abertura
  começa num ângulo sorteado; sair do alcance (> 260 px) também escapa.
- **Sequência Mach**: o dano é só do soco na ponta (k 0,75 / 0,75 / 1,28 depois da calibragem); a corrida não fere. Passos em
  0 / 0,7 / 1,4 s (aviso 0,45 + corrida 0,22 = 0,67 s, sem esperar a anterior).
- **Chute Elástico**: o desvio da mira é de ±0,35 rad com `F_AIM` acompanhando (desvio guardado em `gap_a` da linha); o lado
  da tesoura sai espelhado por sorteio.
- **Cavar sem ser alvo**: além de invisível, `taken_k` 0 enquanto some (nada fere o corpo escondido).
- **Tipos**: Cauda de Ferro Aço, Constrição Normal, Cavar/Terremoto/Fenda Terra, Tumba/Pedras/Deslize Pedra, o resto Lutador.
- **Skins provisórias**: tudo cai em `_skin_of` (skin de ginásio do tipo do golpe) ou na do lendário (marcas do Mil Punhos,
  `SK_PSYCHIC` tingido). `E4_SKINS[1]` continua vazio; `elite_bruno.gdshaderinc` não foi tocado.
- **Capturas** precisam de `--resolution 1280x720`: com a janela no tamanho padrão desta máquina o recorte de 440 × 330 saía
  com a câmera em outra escala e o jogador fora da célula.

### 15.3 Números

**Dano médio por segundo (Normal, `tools/elite_dps.py 1`)**, em "k por segundo" (× 8 × 1,6 × 1,4 = dano por segundo):

| Pokémon | Antes | Depois (§5.2 puro, `rest` = `every` 2,3) | Depois (calibrado) | Calibragem |
|---|---|---|---|---|
| Onix | 0,451 | 0,340 (75%) | 0,467 (104%) | `rest` 1,8; k × 1,25 |
| Hitmonchan | 0,740 | 0,615 (83%) | 0,772 (104%) | `rest` 1,6; k × 1,07 |
| Hitmonlee | 1,033 | 0,743 (72%) | 1,069 (103%) | `rest` 1,6; k × 1,25 |
| Onix 2 | 1,249 | 0,375 (30%) | 1,297 (104%) | `rest` 1,3; k × 2,8 |
| Machamp | 2,385 | 1,041 (44%) | 2,490 (104%) | `rest` 1,2; k × 2,0 |

O Onix 2 (× 2,8: Fenda k 2,8, Cavar da Fenda 4,48, Deslize 2,52) e o Machamp (× 2,0: Arremesso 3,4, Mil Punhos 2,8 por
marca) concentram o dano em golpes longos e legíveis, como o Lapras no E1. São os números que mais pedem a partida do dono.
A Lorelei não mudou (101 / 105 / 105 / 106 / 104%).

**Bot** (`sim_run --site=elite_four --secs=600 --dex=4 --allies=2 --every=30`, passo fixo; "antes" = HEAD sem o kit do
Bruno, rodado antes de qualquer mudança):

| Modo, seeds | Antes | Depois |
|---|---|---|
| Normal 1 a 6 | morre antes do duelo da Lorelei (93, 101, 146, 111, 101, 119 s) | igual |
| Fácil 1, 3 | morre no Lapras (283 s; 251 s) | igual |
| Fácil 2 | vence a Lorelei; morre aos 352 s na horda do Bruno | morre aos 357 s na horda do Bruno |
| Fácil 4 a 6 | morre antes do duelo (159, 162, 155 s) | igual |
| Fácil 7, 8, 9, 10, 12 (só antes) | morre na Lorelei (257, 242 s) ou antes do duelo (167, 154, 158 s) | — |
| Fácil 11 | vence a Lorelei; morre aos 344 s na horda do Bruno | igual |

**O bot nunca chega ao duelo do Bruno** (a horda da câmara dura 180 s e ele morre nela), então o critério "a morte do bot não
fica mais fácil" não mede o kit do Bruno: antes e depois são a mesma luta até a morte. A diferença de 5 s na seed 2 é da
horda (o kit só existe no duelo); o próprio E1 registrou 357 s nessa seed. Medir o Bruno pede um bot que comece na câmara 2
ou que sobreviva à horda (fora desta fatia); fica com a partida do dono (risco 8).

**Pior caso de perigos**: 13 na luta natural de 3 × 45 s do check (Onix 2, Deslize de Pedras com as minas). Teto 48. Com
todos os golpes de ataque juntos (bench), 18 (Onix 2).

**Desempenho** (`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s
tools/capture_gym_moves.gd -- --league=1 --bench=1`, todos os golpes de ataque juntos menos investidas/saltos/cavar/canal,
perigos visíveis × escondidos, 2 rodadas, RTX 3050 Laptop):

| Pokémon | Δ médio (rodadas 1 / 2) | `_draw` médio / máx | perigos máx |
|---|---|---|---|
| Onix | +0,16 / +0,21 ms | 29 / 112–138 µs | 8 |
| Hitmonchan | +0,12 / +0,03 ms | 26–27 / 126–137 µs | 6 |
| Hitmonlee | +0,16 / +0,18 ms | 32–33 / 131–137 µs | 6 |
| Onix 2 | −0,01 / +0,07 ms | 33–35 / 131–243 µs | 18 |
| Machamp | +0,14 / +0,14 ms | 36–38 / 101–160 µs | 10 |

Dentro de +0,6 ms. `tools/bench_gym_k3.gd` (Pewter, para os 2 ramos novos do `LegendHazards`), intercalando HEAD (`git
stash`) e o E2: antes 2,64 / 2,69 ms, depois 2,66 / 2,63 ms; `nodes` 1043 e `draws` 92 iguais (a máquina estava ~0,25 ms
mais lenta que no E1 nos dois lados). Horda não tocada: `stress_horde.tscn` não foi rodado. Sem alocação nova no laço:
tempos de batida e rastro do Cavar em arrays pré-alocados (`BEAT_MAX` 8, `DIG_TRAIL` 16); o id do som é lido uma vez no
`setup`.

### 15.4 Verificação

- `tools/check_elite_four_bruno.gd` (novo, passo fixo, produção): regra e kits do §5.2 (ids na ordem, dmg 8, every 2,3, sem
  `slots`, ≥ 3 golpes na fase 1 e ≥ 1 depois, fúria só no ás, aviso ≥ 0,45, canal sem Exposto, combos de 2 a 4 passos com
  Exposto, sem repetição, Agatha e Lance ainda sem kit); **ritmo** nos 9 combos (tempos = passo + aviso [+ corrida], cada
  ponto acende no quadro certo ±1 e junto com um perigo começando a ferir, o finalizador deixa Exposto × 1,25 com todos os
  pontos acesos e os pontos somem no fim do Exposto); **Queda** (errou: Exposto de 108 quadros, −3% da vida, `fallen`;
  acertou: 36 quadros, sem perda; Rasteira que erra também cai); Chute Elástico (±0,35 rad dos dois lados e o centro);
  **Constrição** (anel 260 → 90 no corpo, abertura gira 0,45 rad em 0,5 s); Pedras Furtivas (5 minas de 9 s, abrem as fases 2
  e 3, as novas trocam as antigas, não ficam presas); Fenda Sísmica (4 fendas do corpo e o Cavar aos 1,6 s); **agarrão**
  (Quatro Braços acerta 4 vezes e a Submissão puxa 120 px para o Machamp); Arremesso Sísmico (vórtice r 170 no corpo que
  puxa); Fortalecer (+15% até 3; 5% de dano interrompe); Mil Punhos (marcas aos 0,9 / 1,5 / 2,1 s); **Cavar** com o corpo
  registrado no Combat real (visível e alvo na entrada; depois invisível, `taken_k` 0 e `first_in_circle` vazio; a frente
  anda 200–232 px em 1,33 s; volta visível na saída, acerta e fica Exposto); Tumba de Rochas (cela no jogador, vão do lado
  oposto ao Onix, 4 pedras dentro); Cauda de Ferro (empurra); Terremoto (3 anéis, abertura a 0,45 rad, lados alternados);
  Sequência Mach (3 investidas, socos 48/48/70, corrida sem dano); Socos Elementais (poça de fogo r 40 de 2,5 s, gelo lento
  1,2 s, trovão com 2 círculos); Contra-Ataque (guarda × 0,5, pulso r 140 avisado desde o início, golpe no quadro 66); nada
  fere no aviso; luta natural de 3 × 45 s por Pokémon (fases e fúria na hora certa, todos os golpes saem, mesma seed = mesma
  sequência, pior caso ≤ 48).
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 27 verdes. Suíte inteira (`tools/run_checks.sh`): **313
  checks, 0 falhas** (322 s; o `check_elite_four_lorelei` falhou só em paralelo e passou ao ser refeito em série).
- Capturas (olhadas, `--resolution 1280x720`): `docs/elite-four-moves/bruno.png` (aviso em cima e golpe embaixo, uma linha por
  Pokémon: cela com vão, sombra do Cavar e a saída, cone largo, anéis do Terremoto; soco na ponta da Mach, círculo
  elemental, anel do Contra-Ataque, Soco Dinâmico; sombra do Chute Alto, linhas do Giratório e da tesoura, anel da
  Rasteira; minas, anel da Constrição, chuva, fendas; X do Cruzado, socos dos Quatro Braços, vórtice e pulso, Fortalecer,
  giro e marcas do Mil Punhos), `bruno-cartao.png` (selo RITMO e o texto dentro da faixa; o primeiro texto, mais longo,
  vazava e foi encurtado) e `bruno-sinais.png` (Exposto, guarda, salto e canal, já do E1v).
- **Não verificado**: ninguém jogou. As skins são as provisórias de ginásio (tipo do golpe), então as telegrafias do Bruno
  ainda não têm identidade visual. O bot não chega ao duelo do Bruno. O duelo real do Bruno (arena da câmara 2, evento
  Punho Sísmico com `busy()`, pouso na `ArenaGrid` real, chip do nome) só foi exercitado pelo `check_elite_four` (nome do
  golpe na HUD) e não foi capturado: `capture_elite_duel.gd` só chega à primeira câmara. O som de batida não foi ouvido (o
  Sfx é desligado no headless).

### 15.5 Para o E2v (visual Bruno)

- Skins `SK_E4_0 + 20 + n` em `shaders/elite_bruno.gdshaderinc` e a entrada 1 de `GymMon.E4_SKINS` (ids de golpe e de passo:
  `rock-tomb-cage`, `rock-tomb-rain`, `dig`/`fault-line-dig` (círculo de saída), `iron-tail`, `earthquake-a`/`-b`,
  `mach-jab`/`mach-last` (soco na ponta), `elemental-punch` (+ poça de fogo: seguir o padrão `@ice_patch` com uma chave
  `@fire_pool` em `_leave_at`/`_cast_elemental`), `counter-blow`, `dynamic-punch`, `hi-jump-kick`, `rolling-kick`,
  `stretch-kick-l/r/c`, `low-kick-sweep`, `stealth-rock`, `bind`, `rock-slide`, `fault-line-cracks`, `cross-chop`,
  `four-arms-jab`, `four-arms-grab`, `seismic-toss-pull`, `seismic-toss-slam`, `thousand-fists-spin`; as marcas do Mil
  Punhos usam `_skin_or(..., SK_PSYCHIC)`).
- **Pontos de ritmo** (§3.5 e §6): ler `beat_n`, `beat_at`, `beat_lit`, `beat_t`, `beat_big` do GymMon; 2 a 4 bolinhas de
  2 × 2 na borda de um círculo nos pés do corpo, acesas em sequência, a do finalizador maior. Desenhar em `_draw_signs`
  (incluir `beat_n > 0` no `want`).
- **Queda** (`fallen`): Hitmonlee caído (pose deitada/estrelas mais longas); hoje só o Exposto comum.
- **Rachadura do Cavar**: zigue-zague que cresce pixel a pixel por `dig_trail[0 .. dig_n − 1]` até a frente (o círculo de
  saída), enquanto `op` = 1 e o corpo está invisível; na entrada (`sink`, corpo visível e `op` = 1) poeira afundando.
- Pista da investida da Mach com linhas de velocidade de 1 pixel; o soco na ponta já é um círculo avisado.
- Não mudar números de jogo nem as marcas (`tag`) dos perigos: o soco da Mach, a sombra do salto e as minas recolocadas usam.

### 15.6 Riscos para o E2v e o E3

- `_hide` zera `taken_k`; se o E3 usar `blink` com dano no corpo escondido, decidir se o `blink` também chama `_hide`
  (hoje só fica invisível).
- `hit_tag` guarda só o último perigo marcado que feriu; dois golpes marcados acertando no mesmo quadro (ex.: soco da Mach e
  a sombra de um salto) não se distinguem. Hoje nenhum kit faz isso.
- `offset` em `nova`/`beam` vale para qualquer kit: o Hiper-raio e a Onda de Trovão do Lance não devem pôr `offset` sem
  querer desvio.
- `CastCtx.t0` muda as marcas e os raios dentro de combos: a Previsão, o Trovão e o Lixo Tóxico como golpe de topo não mudam
  (relógio 0), mas qualquer `marks`/`strikes` dentro de combo do E3/E4 agora espera o tempo certo.
- A calibragem do Onix 2 (× 2,8) e do Machamp (× 2,0) é a mais agressiva até agora; o E5 deve revisar com a partida do dono.


## 16. Registro da fatia E2v, visual do Bruno (2026-12-12)

### 16.1 O que entrou

- **`shaders/elite_bruno.gdshaderinc`**: 27 skins (`B_*`, ordem de `GymMon.E4_SKINS[1]`), paleta do §6 (contorno `#1a120a`, terra
  `#6b4a2a`, poeira `#d8c09a`, cor `#ffae61`, impacto `#fff2b0`; acento só nos Socos Elementais e na poça: fogo `#e84a1c`, gelo
  `#9ee8ff`, trovão `#ffe84a`). Motivos na grade de arte, 12 quadros por segundo: estrela de impacto 7×7 de 8 pontas em 3 quadros
  (abre, pisca, some; ampliada 2× a 4× nos socos grandes), rachadura em zigue-zague (`br_zz`/`br_crack`, nós a cada 3 pixels
  alternando de lado) que cresce pixel a pixel, pedra 4×4 com 1 pixel de brilho, laje 6×8 (Tumba), lasca 3×5 (Pedras
  Furtivas), punho 6×5 (luva com faixa no pulso), chama 3×5, cristal e raiozinho dos elementos, linhas de velocidade de 1
  pixel (`br_speed`) e poeira em grãos (`grain`). Aviso comum `br_warn`: contorno de pedregulho com falhas, fio tracejado,
  miolo ralo e a frente do tempo **tracejada** (a da Lorelei é contínua). A saída segura dos anéis (cela, Terremoto, Rasteira) é
  marcada por **divisas claras (>) saindo pela abertura** (a Lorelei usa o verde da aurora).
  - Onix: cela de duas fileiras de pedras que assentam uma a uma no aviso e desabam em pontilhado; laje da Tumba caindo sobre a
    sombra retangular, cravada no 1º quadro e estilhaçada em 4 pedras; Cavar com rachaduras radiais crescendo na saída e 8
    pedras saltando; Cauda de Ferro com arcos ")" correndo para fora e a frente da varrida com arcos de velocidade; Terremoto
    com rachaduras que correm à frente do tempo e faixa de entulho (rachadura ao longo do anel, pedras pulando, poeira atrás).
  - Hitmonchan: Mach com 3 anéis de mira fechando e a estrela (maior no finalizador) com 8 riscos para fora; Socos Elementais
    com o elemento **seguinte** em 8 motivos girando na borda (chama, cristal, raio) e poça de fogo com fendas em brasa
    (`ea_col` 41–43 de earth_common), chamas e brasas; Contra-Ataque com 4 punhos nas diagonais apontando para fora e onda de
    choque com 8 estrelas; Soco Dinâmico com punho grande descendo, estrelinhas da confusão e estrela 4×.
  - Hitmonlee: Chute Alto com divisas "V" descendo, cantoneiras e X; golpe com cratera (`ea_cracks`); Giratório com divisas de
    través para o lado do giro; Elástico com mola em zigue-zague que estica até a frente do tempo e vira linhas retas;
    Rasteira com traços de poeira girando rente ao chão e faixa de linhas de velocidade em arco (sem pedras).
  - Onix 2: Pedras Furtivas com 3 lascas que caem e depois boiam com brilho que corre; Constrição como **corrente de pedras
    8×8 (o corpo do Onix)** que gira com a abertura, divisas nas bordas da abertura no sentido do giro e riscos de aperto;
    Deslize de Pedras com pedras rolando do alto com riscos e a sombra pontilhada; Fenda Sísmica com a rachadura crescendo
    até a frente e a fenda aberta (miolo escuro, bordas em brasa) com pedras pulando.
  - Machamp: Golpe Cruzado com divisas de lâmina e X no cruzamento, lâmina clara que cruza a faixa; Quatro Braços com
    cantoneiras que fecham e duas estrelas alternadas; Submissão com 4 divisas para dentro e riscos convergindo; Arremesso
    Sísmico com espiral de 3 braços (puxão) e duas ondas, 8 estrelas e cratera (queda); Mil Punhos com punhos ao longo dos braços
    que trocam de lugar a cada quadro e marcas com punho descendo e 4 punhos para fora.
- **Uma família de shader por integrante** (desvio, §16.2): `shaders/elite_common.gdshaderinc` (o que era o corpo de
  `elite_hazard.gdshader`, mais forms_common e earth_common) e `shaders/elite_hazard_<integrante>.gdshader` (lorelei, bruno,
  agatha, lance). `LegendHazardArt.ELITE_SHADERS` e `set_elite_stage` trocam o shader do material da família elite;
  `LegendHazards.elite_stage` (posto pelo `GymMon.setup`) chega ao `art` quando ele nasce e `GymBattle` chama
  `set_elite_stage` no `_warm` antes do `prewarm`.
- **`GymMon`**: `E4_SKINS[1]` (ids de golpe e de passo, `@fire_pool`, `@punch-ice`, `@punch-thunder`), `LEAVE_FIRE_KEY` em
  `_leave_at` (como `@ice_patch`), skin por elemento em `_cast_elemental` (só a skin muda). Sinais (`_draw_signs`, sem nó novo):
  **pontos de batida** (`_draw_beats`: elipse pontilhada nos pés e `beat_n` bolinhas 2×2 no arco da frente, a do finalizador
  3×3; acesas por `beat_lit` com sombra, a que acabou de acender em branco por 0,17 s, a próxima pisca na cor do golpe 0,2 s
  antes de bater; ficam até o fim do Exposto), **Queda** (`fallen`: sprite deitado com `set_tilt` 90° nos pés, 4 estrelas numa
  órbita 1,4× mais larga em volta da cabeça), **Cavar** (`_draw_dig`: na entrada `sink` o sprite afunda em degraus achatado
  com um anel de poeira; debaixo da terra, a rachadura em zigue-zague de `dig_trail` até a frente, no item sobre os perigos
  porque o corpo está invisível, com o começo pontilhado e poeira pulando na frente), **Fortalecer** (uma divisa "^" por
  acúmulo de `buff_stacks` sobre a cabeça). Pista da investida do Bruno (`_draw_lane`, regra com `beat_pips`): linhas de
  velocidade de 1 pixel entre os trilhos, traços de 4 que correm 2 por quadro.
- Ferramentas: `capture_gym_moves.gd` força a janela de 1280 × 720 (a tela cheia salva nas Configurações mudava o recorte e o
  custo medido), `--only=sinais` (só a folha de sinais), `--only=<Pokémon>` no `--bench`, sinais novos (ritmo, queda, entrada
  e cavar, pista do combo de investidas) e recorte dos sinais em volta do corpo ampliado 2×; `capture_elite_duel.gd
  --stage=<n>` vence as câmaras anteriores (horda pulada, Pokémon derrubados) e também força a janela.

### 16.2 Desvios e decisões

- **`E4_PER_STAGE` 20 → 32**: o Bruno precisou de 27 skins (golpes, passos de combo, 3 elementos e a poça).
- **Shader por integrante** no lugar de um só com os quatro `.gdshaderinc`: com o Bruno incluído, o shader único custava até
  +1,5 ms no Onix e também piorou a Lorelei (Lapras +0,66 ms, Slowbro +0,49 ms; no E1v eram +0,24/+0,26): o código de todos os
  integrantes pesava em cada pixel. Cada duelo só tem um integrante, então o material da família troca de shader e o número de
  famílias, itens e lotes não muda.
- **Corte antecipado nos anéis**: o Terremoto (3 anéis de 770 px de lado, quase a tela) era o golpe mais caro (+0,6 ms sozinho).
  `br_quake_idle` decide com o raio, antes do ângulo e da forma, e as rachaduras do aviso são só os 64 px atrás da frente do
  tempo (antes iam do centro até a frente). Anéis em geral saem cedo fora do raio maior; a cela só desenha perto do anel;
  itens radiais (pedras, estrelas, punhos) pegam o do setor do pixel (`br_sector`) em vez de laço.
- **Punho próprio 6×5** em vez do `ft_fist` de fight_common: na escala dos avisos (5 a 7 px) o `ft_fist` virava uma pílula
  ilegível. O fight_common não entrou; o earth_common sim (cratera e brasa).
- **Socos Elementais**: três skins (a do golpe é o fogo; gelo e trovão por chave própria) para o desenho mostrar o elemento.
- **Marcas do Mil Punhos** ganharam skin própria (eram `SK_PSYCHIC` tingido); `kit_families` do Bruno ficou só ginásio + elite.
- **Fortalecer**: além do canal do E1v, as divisas dos acúmulos (o pedido "canal com buff").

### 16.3 Números

Desempenho (`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tools/capture_gym_moves.gd --
--league=<n> --bench=1`, RTX 3050 Laptop, janela 1280 × 720 conferida na saída; Δ = visíveis − escondidos):

| Pokémon | Δ antes (r1 / r2) | Δ depois (r1 / r2) | `_draw` médio antes → depois | perigos máx |
|---|---|---|---|---|
| Onix | +0,14 / +0,14 ms | +0,08 / +0,09 ms | 24–27 → 24–26 µs | 8 |
| Hitmonchan | +0,17 / −0,11 ms | +0,02 / +0,01 ms | 20–30 → 20–21 µs | 6 |
| Hitmonlee | +0,13 / +0,12 ms | +0,03 / +0,04 ms | 27–28 → 26 µs | 6 |
| Onix 2 | −0,02 / +0,18 ms | +0,04 / +0,04 ms | 32–39 → 29–30 µs | 18 |
| Machamp | +0,15 / +0,13 ms | +0,10 / +0,11 ms | 32–39 → 31–33 µs | 10 |

Lorelei depois da troca para shader por integrante (2 rodadas): Dewgong +0,05/+0,01, Cloyster +0,04/+0,03, Slowbro +0,11/+0,11,
Jynx +0,05/+0,05, Lapras +0,08/+0,08 ms (E1v: até +0,26). Pior caso do Bruno +0,11 ms, dentro de +0,6 ms. Caminho medido: com um
shader só para os quatro, Onix +1,52/+1,52 ms; por integrante, +0,97; com o corte do Terremoto e da cela, +0,08. Nós: nenhum
novo (sinais são itens do RenderingServer já criados no E1v). Draw calls: os mesmos (a família elite continua um lote). Sem
alocação no laço: os sinais usam os arrays pré-alocados do E2 e constantes; o CPU do `_draw` não mudou.

### 16.4 Verificação

- Capturas olhadas (`--resolution 1280x720`): `docs/elite-four-moves/bruno.png` (aviso em cima e golpe embaixo, uma linha por
  Pokémon), `bruno-sinais.png` (Exposto, ritmo, entrada e rachadura do Cavar, pista da Mach com linhas de velocidade, guarda,
  salto, Queda, canal com acúmulos), `bruno-duelo.png` e `bruno-duelo-1x.png` (duelo real na 2ª câmara com HUD: Cauda de
  Ferro, cela da Tumba, Mach, Contra-Ataque, Giratório, Elástico, Constrição, Pedras Furtivas, Deslize, Cruzado, Quatro
  Braços) e `bruno-cartao.png`.
- Checks: §16.6.
- **Não verificado**: a animação só foi vista em quadros parados (estrela em 3 quadros, pedras assentando, mola, corrente
  girando, punhos trocando de lugar, divisas correndo). Ninguém jogou. O chão da câmara do Bruno é de tijolo laranja: o fio
  laranja do aviso perde contraste nele (o contorno escuro e os motivos claros seguram a leitura); o dono deve conferir. A
  primeira frente das rachaduras do Terremoto ficou mais curta (corte de custo) e o aviso dele fica mais ralo que o resto. Na
  folha de golpes, o quadro do Fortalecer não mostra o canal (o instante do recorte); a folha de sinais mostra. Na execução
  completa da captura, os sinais saem com o jogador deslocado para o lugar do corpo; a folha foi gerada com `--only=sinais`.
  O ganho do aquecimento não foi medido (depende do cache de shader do driver); o `prewarm` já cobre a família elite com o
  shader do Bruno e os 3 materiais dos sinais (o kit do Bruno não usa mais família de lendário).

### 16.5 Para o E3 (Agatha) em relação à `elite_hazard`

- Preencher só `shaders/elite_agatha.gdshaderinc` (`e4_agatha(Hz h, int n)`, com n já descontado do estágio) e
  `GymMon.E4_SKINS[2]`; o shader `elite_hazard_agatha.gdshader` já existe e inclui `elite_common`. Faixa de 32 skins.
- Medir com `--bench=1` desde o começo e ler o custo por golpe com `--only=<Pokémon>`: o custo vem dos quads grandes (anéis e
  escuridão de tela). Sair cedo com o raio antes de ângulo e forma; nada de laço por item radial (`br_sector` é o modelo).
- A escuridão do Pesadelo (`dark`) é um quad de tela: o mesmo cuidado, e um material só.
- `br_rays`, `br_crack`, `br_speed`, `br_chev`, `br_sector` ficaram no `elite_bruno`; se o E3 precisar, subir para
  `elite_common` (não duplicar).

### 16.6 Checks

- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 27 verdes (antes e depois da troca para shader por
  integrante).
- Suíte inteira (`tools/run_checks.sh`): 313 checks, 312 verdes e 1 falha que não é desta fatia: `check_gacha_iv_t9`
  ("↓ não chegou ao Continuar", navegação de interface do gacha) falhou em paralelo **e** no refazer em série da mesma
  rodada, e passou sozinho duas vezes seguidas logo depois (`tools/run_checks.sh gacha_iv_t9`). O `check_elite_four_lorelei`
  falhou só em paralelo e passou em série (igual ao E2).


## 17. Registro da fatia E2w, identidade dos golpes do Bruno (2026-12-12)

### 17.1 Pedido do dono e o problema

"Ainda sinto que os ataques estão sem identidade. No Bruno, o Hitmonlee usa um ataque que é uma linha girando em torno
dele; não consigo enxergar como isso pode ser um golpe lutador. Além disso, sinto falta de partículas e desenhos que dão
identidade ao ataque. Exemplo: um ataque do Hitmonchan em que ele corre pra frente na direção do jogador; a ideia parecia
ser simular um soco forte, mas não há nada na animação indicando que é um soco."

O E2v (§16) desenhou motivos de 4 a 7 pixels (estrela 7×7, punho 6×5, pedra 4×4) sobre geometria genérica: círculos,
linhas, cones e anéis com pontilhado. Na tela só mudava a cor. Faltava o **desenho do golpe**: olhar e reconhecer um
soco, um chute, uma cauda, uma pedra caindo, sem ler o nome.

### 17.2 O que entrou

- **Atlas de motivos** `assets/vfx/elite_bruno_motifs.png` (512 × 320, células de 64 × 64, 35 desenhos), gerado por
  `tools/make_elite_bruno_motifs.py` (formas + luz de cima à esquerda + contorno de 1 pixel): luva de boxe, punho nu,
  perna enfaixada com o pé de três garras, pegada, estrela de impacto de quadrinho em 2 quadros, nuvem de poeira em 3
  quadros, pedras (3 tamanhos), gomo e ponta da cauda do Onix, mão aberta, mão em cutelo, lasca, estrelinha, chama (2
  quadros), cristal, raio, cratera. Os grandes são **desenhados no tamanho certo** (× 2 e × 2,4), não ampliados: a
  primeira tentativa ampliava o de 32 × 32 e os pixels dobrados destoavam do resto da tela. O atlas guarda o **índice
  de cor** no vermelho; o shader troca pela rampa do golpe (11 rampas: luva vermelha, pedra, aço, pele do Hitmonlee, pele
  do Machamp, fogo, gelo, trovão, poeira, impacto, terra), então o mesmo desenho serve à luva de fogo, de gelo e de trovão.
- **`shaders/elite_bruno.gdshaderinc` reescrito** (as 27 skins; o `uniform sampler2D motifs` fica em
  `elite_hazard_bruno.gdshader`). `br_put` põe um motivo num ponto do mundo, girado para a direção do golpe, na grade de
  arte (só `texelFetch`). Peças compostas: `br_punch` (soco que entra no círculo), `br_fall` (o que cai do alto com a
  sombra crescendo), `br_leg`/`br_limb` (perna e braço), `br_swoosh` (rastro em meia-lua), `br_pow` (estrela de impacto),
  `br_puffs` (nuvens de poeira), `br_debris` (pedras que saltam em arco), `br_crater`. As peças procedurais do E2v que
  continuam: contorno de aviso com falhas e frente do tempo (`br_warn`: a área que fere é a mesma de antes, pixel a
  pixel), rachaduras, linhas de velocidade, divisas de saída, corte antecipado do Terremoto.
- **Três tempos por golpe**: aviso (o contorno exato e o desenho do que vem: punho armado na borda recuando, perna
  recolhida, cauda erguida, pedra no ar), golpe (o desenho bate, com clarão de 1 quadro, estrela e linhas de
  velocidade) e **eco** (novo): `LegendHazards.echo` (0 por padrão; o `GymMon` põe 0,45 s nos integrantes de
  `E4_DRAWN`) deixa o perigo com skin da Liga vivo depois de `act` só como desenho (poeira, cratera, entulho, o punho
  que recolhe). No eco ele não passa por `_step`: não fere, não anda, não gira.
- **Direção nos círculos**: `GymMon._face` grava em `dir`/`reach` do círculo (campos que o círculo não usa na conta) de
  onde vem o golpe e a que distância está o corpo; o `LegendHazardArt` manda isso como eixo do desenho (o quad do
  círculo continua reto). Assim o punho entra pelo lado do Hitmonchan e a luva da Sequência Mach vem **na mão dele**
  durante a corrida.
- **Quads maiores só onde o desenho sai da forma**: `LegendHazardArt.BRUNO_PAD` e `BRUNO_SKY` (px por skin; o que cai do
  alto sobe o quad). Sem nó novo, sem família nova, sem alocação: duas tabelas constantes e uma textura a mais no material.
- **Corpo** (`GymMon`, sem nó novo): fila de poses pré-alocada (`_pose_*`, 6 lugares) lida em `_draw_signs`. Por golpe:
  soco (recua 6 px inclinado, brilho de 4 pontas crescendo no punho, avança 14 px e estica), chute (inclina para trás e
  agacha, avança inclinado para a frente), cauda (ergue e gira o corpo), pisão (sobe e achata no chão), cutelo (estica
  para cima e desce), giro (o corpo estreita e alarga), canal (flexiona), guarda (encolhe), voadora do Chute Alto
  (inclina 0,55 rad para o lado do pouso). Na investida, **4 cópias residuais** do sprite (o quadro atual, pontilhado,
  material do Espelho) ficam para trás por 0,24 s. Tudo em degraus de 2 px, com `set_pose`/`set_tilt` do `PmdSprite`.
- **Forma mudada: Chute Giratório** (§17.4).
- Ferramentas: `capture_gym_moves.gd --anim=1` (tira de 6 quadros por golpe em `<integrante>-animacao.png`),
  `--only=<Pokémon>` também na folha, `--out=` nas folhas da Liga.

### 17.3 Golpe a golpe

| Golpe | Antes (E2v) | Depois |
|---|---|---|
| Tumba de Rochas, cela | Duas fileiras de pedras 4 × 4 no anel | Muralha de pedras grandes que caem uma a uma no aviso, tremem ao fechar e desabam em nuvens de poeira |
| Tumba de Rochas, pedras | Laje 6 × 8 sobre uma sombra pequena | Pedregulho de 33 px que desce do alto sobre a sombra que cresce, crava com clarão, racha em pedras que saltam; fica cratera e entulho |
| Cavar (saída) | Rachaduras radiais e 8 pedras 4 × 4 | Terra tremendo (pedras pulando, poeira no centro), erupção com estrela grande, 8 pedras em arco, coluna de poeira e cratera |
| Cauda de Ferro | Cone com arcos tracejados e um risco claro varrendo | **A cauda**: 4 gomos de aço e a ponta, erguida na borda com o brilho correndo; varre o cone em 4 quadros com rastro em meia-lua, faísca na ponta e risco no chão; o Onix gira o corpo |
| Terremoto | Anel com rachadura e pedras 4 × 4 | Onix sobe e bate no chão; onda de entulho com pedras grandes pulando e nuvens de poeira atrás |
| Sequência Mach | Três anéis de mira e estrela 7 × 7 na ponta da pista | **Luva de boxe** na mão do Hitmonchan: recua com brilho, vem com ele na corrida (cópias residuais do corpo), atravessa o círculo com linhas de velocidade e abre a estrela; a do finalizador é em dobro, com pedras |
| Socos Elementais | 8 motivos de 3 × 5 girando e estrela | Luva grande na cor do elemento armada na borda, 5 chamas/cristais/raios girando; soco com a estrela na cor do elemento; os raios extras do trovão caem do alto em zigue-zague |
| Poça de fogo | Fendas em brasa e chamas 3 × 5 | Igual, com chamas maiores do atlas |
| Contra-Ataque | 4 punhos 6 × 5 nas diagonais | Duas luvas rodando em volta do corpo cada vez mais rápido; no revide, 4 luvas disparam até a borda com estrela em cada uma e onda de choque |
| Soco Dinâmico | Punho 6 × 5 ampliado descendo | Luva gigante (2,4×) caindo do alto sobre a sombra, estrelinhas da confusão; crava, estrela enorme, pedras e cratera |
| Chute Alto | Divisas "V", cantoneiras e X | Pegada do pé no alvo; com a mira travada, a perna grande desce piscando; o Hitmonlee voa inclinado; pé cravado, estrela, cratera e pedras |
| Chute Giratório | **Duas linhas girando 1,5 s** com divisas | **Dois chutes em meia-lua** (frente e calcanhar de volta): a perna enfaixada com o pé varre o cone em 3 quadros com rastro em arco; o corpo inclina |
| Chute Elástico | Mola de 1 pixel na faixa | Perna encolhida em mola com o pé na ponta; dispara reta com ataduras esticadas, linhas de velocidade e estrela na sola; recolhe |
| Rasteira | Traços de poeira e linhas em arco | A perna varre o chão em volta do corpo (uma volta, com rastro) e levanta a onda de nuvens de poeira que corre para fora |
| Pedras Furtivas | 3 lascas 3 × 5 | Lasca grande que cai, flutua com brilho e duas pedrinhas em órbita; estilhaça no fim |
| Constrição | Corrente de pedras 8 × 8 | O corpo do Onix: gomos redondos em corrente com a ponta da cauda numa borda da abertura, tremendo ao apertar |
| Deslize de Pedras | 2 pedras 4 × 4 rolando | Pedregulhos que vêm rolando de lado e do alto com riscos, cravam e racham |
| Fenda Sísmica | Rachadura e pedras 4 × 4 | Rachadura mais grossa com pedras pulando na frente; a fenda abre com pedras maiores e fecha em poeira |
| Golpe Cruzado | Divisas e X | Duas **mãos em cutelo** erguidas; descem cortando a faixa e deixam o talho claro, estrela no cruzamento |
| Quatro Braços | Cantoneiras e duas estrelas | **Punho grande** do Machamp entrando no círculo, cada soco por um lado (um braço diferente) |
| Submissão | 4 divisas para dentro | **Mão aberta** que vem, fecha no alvo e puxa (riscos para o Machamp) |
| Arremesso Sísmico, puxão | Espiral de 3 braços | A espiral e 4 mãos abertas em volta, viradas para dentro, puxando |
| Arremesso Sísmico, queda | Sombra, pedrinhas e ondas | Os dois punhos erguidos dos lados do corpo descem no chão: duas estrelas, ondas, pedras e crateras |
| Mil Punhos, giro | Punhos 6 × 5 ao longo das linhas | Cada linha é um **braço** com o punho na ponta e riscos atrás; o corpo gira |
| Mil Punhos, marcas | Punho 6 × 5 descendo | Punho grande caindo do alto, estrela, pedras e cratera |
| Fortalecer | Canal e divisas dos acúmulos | O mesmo, com o corpo flexionando |

### 17.4 Desvios e decisões

- **Chute Giratório virou combo de dois cones** (`rolling-kick-front` e `rolling-kick-back`: half 1,35, len 170, aviso
  0,7 com trava 0,25, golpe 0,25; o de trás sai 0,5 s depois com `offset` π; `recover` 0,5). O padrão `spin` (linha
  girando) contradizia o golpe. A varrida segue o mesmo sentido nos dois, como uma volta inteira do corpo. O que se vê é
  o que fere: o cone inteiro fere no instante do golpe, e a perna cruza esse cone nos 3 quadros do golpe. `cone` do kit
  passou a aceitar `offset` (o desvio da mira fica em `gap_a`, como na linha). Como todo combo do Bruno, tem pontos de
  ritmo (2) e Exposto.
  - **Orçamento**: `spin` valia 0,45 k por lançamento num ciclo de 3,8 s no modelo; dois cones de k 0,45 num ciclo de
    3,55 s deixam o Hitmonlee em **108%** (era 103%), dentro de 100–110%. Com k 0,40 daria 106%. Na prática o jogador
    leva no máximo um dos dois chutes (o modelo soma os dois). O dono deve conferir se 0,45 não ficou fraco demais.
- **Eco nos perigos** (0,45 s): `hazards.count` e `busy()` contam o eco. O `check_elite_four_bruno` passou a contar os
  vivos (`_live`) onde importa. O teto de 48 perigos continua folgado (pior caso 13 no check, 18 no bench).
- **Rampas fora da paleta de 5 cores do §6**: luva vermelha (a do Hitmonchan), aço, peles e os três elementos. Sem
  isso o punho e a perna não se separavam do chão laranja da câmara. O contorno, a poeira, a cor e o impacto são os do §6.
- **O desenho cobre o alvo por 2 a 3 quadros** no instante do impacto (luva, pedra, pé). No aviso, o punho fica fora do
  círculo e o que cai do alto só chega ao chão no golpe; o resto continua sem área cheia (contorno, pontilhado, motivos).
- **Motivos girados sem filtro**: a luva e a perna giram para qualquer ângulo por `texelFetch` na grade de arte. Em
  ângulos quebrados o contorno fica com degraus. Aceito; a alternativa (8 direções desenhadas) triplicaria o atlas.
- **Ataque do corpo por transformação** (não há folha `Attack` no contrato de sprites: só Idle, Walk, Shoot, Charge).

### 17.5 Números

Dano médio por segundo (Normal, `tools/elite_dps.py 1`): Onix 104%, Hitmonchan 104%, **Hitmonlee 108%** (era 103%),
Onix 2 104%, Machamp 104%.

Desempenho (`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s
tools/capture_gym_moves.gd -- --league=1 --bench=1`, RTX 3050 Laptop, 2 rodadas, Δ = visíveis − escondidos):

| Pokémon | Δ antes (r1 / r2) | Δ depois (r1 / r2) | `_draw` médio antes → depois | perigos máx antes → depois |
|---|---|---|---|---|
| Onix | +0,10 / +0,08 ms | +0,10 / +0,09 ms | 24–25 → 26 µs | 8 → 9 |
| Hitmonchan | +0,02 / +0,02 ms | +0,07 / +0,07 ms | 19–20 → 22–23 µs | 6 → 6 |
| Hitmonlee | +0,06 / +0,05 ms | +0,10 / +0,09 ms | 25 → 27–28 µs | 6 → 7 |
| Onix 2 | +0,04 / +0,04 ms | +0,10 / +0,09 ms | 29 → 33–34 µs | 18 → 18 |
| Machamp | +0,11 / +0,09 ms | +0,18 / +0,19 ms | 31 → 36–38 µs | 10 → 12 |

Pior aumento **+0,10 ms** (Machamp), dentro da meta de +0,6 ms. O quadro com os perigos escondidos (que já inclui as
poses e as cópias residuais do corpo) ficou em 1,82–2,11 ms contra 1,79–2,05 ms antes: dentro do ruído das rodadas. Nós:
nenhum novo. Draw calls: os mesmos (a família elite continua um lote; uma textura a mais no material). Sem alocação no
laço: filas de pose e de cópias pré-alocadas, tabelas constantes. O bench não lança investida, salto, cavar nem canal
(como no §16), então a luva da Mach e a perna do Chute Alto não entram na medida do pior caso; cada uma é um círculo só.
A Lorelei não muda: `echo` 0, quads iguais (conferido no check). `stress_horde.tscn` não foi rodado (horda não tocada).

### 17.6 Verificação

- `tools/check_elite_four_bruno.gd`: tudo do §15.4, mais o Chute Giratório novo (cone de 1,35 rad e 170 px na frente,
  acerto no quadro 42; com a mira travada, quem passa para as costas só leva o calcanhar no quadro 72; fora de 170 px não
  fere e termina Exposto; ritmo de 2 tempos nos quadros 42 e 72), o eco (depois do golpe o perigo fica 0,45 s, não fere
  quem entra nele e some) e a direção dos círculos (`dir` do corpo para o alvo, `reach` = distância). Lorelei sem eco.
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 27 verdes. Suíte inteira: ver §17.9.
- Capturas olhadas uma a uma (`--resolution 1280x720`): `docs/elite-four-moves/bruno.png` (folha de golpes),
  `bruno-animacao.png` (**nova**: 12 golpes × 6 quadros em sequência: Tumba, Cauda de Ferro, Terremoto, Mach, Soco
  Dinâmico, Chute Alto, Giratório, Elástico, Rasteira, Cruzado, Quatro Braços, Arremesso), `bruno-sinais.png`,
  `bruno-duelo.png` e `bruno-duelo-1x.png` (duelo real na 2ª câmara, com o `PmdSprite` de verdade) e `bruno-cartao.png`.

### 17.7 O que não pôde ser verificado

- **Animação em movimento**: só quadros parados (a tira de 6 quadros por golpe). O ritmo de 12 quadros por segundo, o
  clarão de 1 quadro e as cópias residuais não foram vistos rodando. Ninguém jogou.
- A pose do corpo foi vista na ferramenta de captura com um `Sprite2D` simples (posição, escala e rotação diretas) e, no
  duelo real, em poucos quadros com o `PmdSprite` (`set_pose`/`set_tilt`). O Onix inclinado 0,5 rad na Cauda de Ferro é
  o caso que mais pede o olho do dono (sprite alto, gira nos pés).
- A mão aberta da Submissão é o desenho mais fraco do atlas (lê-se como garra). A perna do Hitmonlee em ângulos quebrados
  fica com degraus no contorno.
- O brilho do preparo (estrela de 4 pontas no punho) é pequeno (até 5 pixels de arte) e some na folha reduzida.
- O bot não chega ao duelo do Bruno (§15.3), então o novo Chute Giratório não tem medida de equilíbrio além do modelo.
- Som: nenhum som novo; o impacto usa a batida do ritmo que já existia.

### 17.8 Lições para Agatha e Lance: cada golpe precisa de um desenho reconhecível

1. **Comece pela pergunta "o que é isto?"** para cada golpe, antes de pensar em forma: Soco Sombrio é um punho de
   sombra saindo do chão atrás do jogador; Hiper-raio é a boca aberta e o feixe; Rasante é o morcego com as asas
   abertas cruzando a tela. Se a resposta for "um círculo roxo", o golpe ainda não tem desenho.
2. **Desenho grande no tamanho certo**. Motivos de 5 a 7 pixels viram ruído. O que deu leitura foram desenhos de 20 a
   60 pixels de arte, feitos nesse tamanho (não ampliados), com contorno de 1 pixel e luz de um lado só.
3. **Atlas com índice de cor + rampa no shader** em vez de `if` por pixel no shader: o desenho sai de um gerador
   (`tools/make_elite_bruno_motifs.py` é o modelo: formas, luz, contorno), custa um `texelFetch` e troca de cor de graça.
   Faça `elite_agatha_motifs.png` (chama-fantasma, olhos, mão de sombra, presa, bolha de veneno, morcego, língua) e
   `elite_lance_motifs.png` (cabeça de dragão, garra, asa, meteoro, cauda, nuvem de tempestade); ligue em
   `LegendHazardArt.ELITE_ATLAS` e ponha o `uniform sampler2D motifs` no shader do integrante. `br_spr`/`br_ink`/`br_put`
   podem subir para `elite_common` na hora (não duplicar).
4. **Três tempos**: aviso com o desenho do que vem (fora da área ou fantasma, para não tapar o jogador), golpe com o
   desenho batendo, e eco (`E4_DRAWN` no `GymMon` liga o eco, a direção dos círculos e as poses do corpo de uma vez).
5. **O corpo participa**: recuar no aviso, avançar no golpe, inclinar, achatar, cópias residuais. É barato (fila
   pré-alocada, `set_pose`/`set_tilt`) e é o que liga o desenho no chão ao Pokémon. Para Agatha: sumir em pontilhado e
   reaparecer; para Lance: abrir as asas (esticar) antes do raio e recuar com o coice.
6. **Forma que contradiz o golpe se troca** (com o orçamento de `elite_dps.py` e o check junto). Candidatos: no Lance, a
   Mordida e a Pancada de Cauda devem ser a boca e a cauda, não um cone liso; na Agatha, a Lambida é a língua.
7. **Capture em sequência** (`--anim=1`; acrescente os ids em `ANIM_AT`) e olhe cada tira perguntando "isso parece o
   golpe?". A folha de dois quadros esconde se a animação conta a história.
8. **Custo**: os motivos saem cedo (caixa de 46 pixels antes do `texelFetch`); quads maiores só nas skins que precisam
   (tabela de folga por skin). Medir com `--bench=1` como no §16.

### 17.9 Checks
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 27 verdes (depois da última mudança de código).
- Suíte inteira (`tools/run_checks.sh`): 313 checks, 312 verdes e 1 falha que não é desta fatia: `check_gacha_iv_t9`
  ("↓ não chegou ao Continuar", navegação de interface do gacha) falhou em paralelo e no refazer em série da rodada, como
  no §16.6; sozinho (`tools/run_checks.sh gacha_iv_t9`, duas vezes) falhou uma vez em paralelo, passou no refazer e passou
  inteiro na segunda. O `check_elite_four_lorelei` falhou só em paralelo e passou em série (igual ao E2 e ao E2v).


## 18. Registro da fatia E3, Agatha: lógica e dados (2026-12-13)

### 18.1 O que entrou

- `data/elite_four.json`: `rule` da Agatha (`id` deceit, `name` "Engano", "Cópias não ferem: a real tem sombra no chão.",
  `fake_alpha` 0,5) e o `kit` dos cinco Pokémon do §4.3/§5.3. `moves` ficou só com `every` 2,2 e `dmg` 9 (sem `slots`). Lance
  não mudou (sorteio antigo).
  - Gengar: Soco Sombrio (some e reaparece 110 px atrás do jogador pelo rumo dele; soco r 58 a 50 px do ponto de chegada, ou
    seja 60 px atrás do jogador; **isca** do outro lado, na frente, com uma cópia-isca do corpo), Raio Confuso, Tóxico
    (`use_gym`, 3 zonas r 36 de 4,5 s), Duplicata (fase 3: 3 corpos a 170 px, cada um mira uma linha width 40 / len 420 com
    trava 0,25 s; só a verdadeira fere e o corpo some e reaparece nela).
  - Golbat: Supersônico (cone que confunde 1,2 s), Rasante (2 passagens de 620 px/s por 0,9 s, a segunda 0,6 s depois do fim da
    primeira, 4 poças de veneno r 24 / 2,5 s por passagem, Exposto 0,7), Presa Venenosa, Revoada (fase 3: 6 morcegos da borda
    com sombra + **3 iscas**).
  - Haunter: Sombra Noturna (3 tempos a cada 0,5 s; cada tempo é um **par real + isca** r 50 em volta do jogador, a 45 px de cada
    lado num rumo sorteado; **dano fixo 12** × dificuldade, 100% real, sem barras, P5), Lambida (some e reaparece a 90 px do
    jogador do lado dele; cone half 0,6 / 140 px com lentidão 1,0 s), Hipnose (espiral `coil` do corpo 24 → 340 px em 2,2 s,
    abertura girando 1,2 rad/s, confusão 2,0 s), Olhar Malicioso (fase 3: a arena fecha da borda até r 200 em 1,0 s e fica 5 s;
    fora de r 200 fere por tique).
  - Arbok: Olhar Paralisante (cone que segue a mira, lentidão 2,0 s), Bote (2 investidas de 700 px/s, passos 0 e 0,8, Exposto
    0,7), Enrolar (`coil` 240 → 80, abertura −1,1 rad/s), Lixo Tóxico (fase 2: 3 marcas r 46 com antecipação e poças r 34 /
    3,5 s), Troca de Pele (fase 3: a pele fica onde ele estava e explode r 90 aos 1,2 s, enquanto ele foge 520 px/s por 0,4 s).
  - Gengar ás: Bola Sombria (2 salvas; 3 na fase 3), Bomba de Lodo (3 círculos r 58 com poças r 36 / 3 s), Comedor de Sonhos
    (Hipnose e, aos 3,0 s, mordida r 80 **só se o jogador estiver confuso**; acertou = cura 4%; Exposto 0,6), Pesadelo (fase 2:
    escuridão com aviso de 0,8 s e 5 s de escuro, visão r 190; Soco Sombrio aos 1,0 e 2,4 s), Desfile Fantasma (fúria: 5 clones
    numerados a 220 px do jogador, cada linha width 34 cruza a posição dele, beat 0,45; Exposto 1,5).
- `scripts/legend_hazards.gd`: flags `F_SHADOW` (o verdadeiro de um golpe com cópias) e `F_FAKE` (a isca: anda, mira e some
  como a real, mas nunca fere: sem dano, efeito, puxão, rastro nem desgaste de bloqueador); `make_fake` e `copy_fake` (tinta com
  alfa × `fake_alpha`). O laço só ganhou um teste de bit no ramo do acerto.
- `scripts/hazard_casts.gd`: cast `shrink` (dois anéis sem abertura, `gap_h` −1: a faixa da borda até r que fecha e a que fica);
  `edge_lines(..., from_body)` (padrão `true`, Mewtwo igual; `false` no Desfile: as 5 linhas saem de clones).
- `scripts/gyms.gd`: casts `decoys`, `dark`, `shrink` (no fim do enum); campos `fakes`, `fake_d`, `dist`, `flee`, `shed`,
  `clones`, `if_confused`, `heal_hit`; `n_phase3` passou a valer também para as salvas do `volley`.
- `scripts/gym_mon.gd`:
  - **Engano**: `_deceive` (iscas dos padrões de ginásio: o par do círculo em volta do jogador), iscas no `blink`/
    `blink_behind` (perigo e cópia do corpo do lado oposto do jogador), na Revoada (bolas da borda) e o `_cast_decoys`
    (Duplicata). `_post` ignora as iscas (nada de dano fixo, efeito, empurrão ou poça nelas).
  - Cópias do corpo para o visual: `decoy_at/t/life/kind/ord` (8 lugares pré-alocados; `DC_FAKE`, `DC_SHED`, `DC_CLONE`).
  - `blink`: usa `dist` (antes `len`) para a distância; com `half`, cone saindo do ponto de chegada (Lambida); com `ahead`, o
    círculo fica entre o ponto de chegada e o jogador. O corpo some com `_hide` (invisível e `taken_k` 0, como o Cavar) e
    volta com `_hide(false)`; `blink_to` diz onde ele reaparece.
  - Pesadelo: `dark_wait`, `dark_t`, `dark_len`, `dark_r` (escuridão zera se ele cai).
  - Comedor de Sonhos: passo `if_confused` (pula com o jogador não confuso, `cond_skips`) e `heal_hit` (marca o golpe e cura
    quando `hazards.hit_tag` bate, `heals`).
  - Troca de Pele: investida `flee` (foge do jogador, também na mira do aviso) e `shed` (o círculo é a pele verdadeira, com
    sombra, `DC_SHED`).
  - Golpe que confunde fica fora com o jogador confuso também quando é o **primeiro passo** do combo (`_confuses`: o Comedor
    de Sonhos). Lorelei e Bruno não têm combo assim (nada mudou neles).
  - Poça de veneno com chave `@poison_pool` em `_leave_at` (como `@ice_patch`/`@fire_pool`), para o E3v.
- Ferramentas: `tools/check_elite_four_agatha.gd` (novo); `check_elite_four.gd` (kit também na Agatha; o golpe sob a barra na 3ª
  câmara; bate de novo até cair, porque o Pokémon sumido não recebe dano); `check_elite_four_lorelei.gd` e `_bruno.gd` (só o Lance
  sem kit); `elite_dps.py` (dano fixo, passo condicional, casts novos, salvas e linhas em sequência); `capture_gym_moves.gd`
  (instante do golpe dos casts novos).

### 18.2 Desvios e decisões

- **Soco Sombrio: o soco fica atrás, a isca na frente.** O §5.3 dizia "círculo r 58 atrás do jogador" e "inverter o rumo". O
  círculo a 90 px atrás não pegava quem ficava parado (90 > 58 + 12). Ficou: corpo 110 px atrás, soco a 60 px atrás do jogador
  (pega quem para ou volta) e a isca espelhada na frente. A leitura é o contrário da isca: quem vê o círculo na frente e
  inverte o rumo cai no verdadeiro; quem lê a sombra segue em frente, pela isca.
- **Iscas escolhidas** (o §5.3 só falava da Duplicata): Soco Sombrio (Gengar e no Pesadelo), Sombra Noturna (Haunter) e
  Revoada (Golbat). O Arbok não tem isca: a Troca de Pele é a lição ao contrário (a cópia do corpo que fica é a verdadeira e
  tem sombra). O Desfile Fantasma tem clones todos verdadeiros, numerados.
- **Sombra Noturna**: o par real + isca fica dos dois lados do jogador (45 px cada); os dois cobrem o jogador. Andar para o lado
  da isca ou de través escapa; ficar parado ou ir para o lado do real fere.
- **Olhar Malicioso** fecha em volta do **centro da arena** (não do jogador), da borda até r 200, e fica 5 s; o corpo volta a agir
  depois do fechamento (1,0 + 1,0 s). A faixa fere por tique (0,5 s) com k 2,18 depois da calibragem. Na emenda dos dois anéis
  pode cair um tique a mais.
- **Comedor de Sonhos**: a mordida sai aos 3,0 s (aviso 0,8 + abertura 2,2 da Hipnose); cura 4% no acerto (não ao lançar).
  O Exposto de 0,6 vem mesmo sem mordida.
- **Pesadelo**: escuridão de 5 s **depois** do aviso de 0,8 s; os dois socos caem no escuro (1,0 e 2,4 s). O resto do kit
  continua no escuro até ele acabar.
- **Sumir sem dano**: o `blink` (Soco Sombrio, Lambida, Duplicata) usa `_hide` como o Cavar (risco do §15.6): por 0,25 s o corpo
  não é alvo nem recebe dano já a caminho. O `check_elite_four` passou a bater de novo até o Pokémon cair.
- **`blink` mede a distância em `dist`** (antes `len`, que a Lambida precisa para o cone). Nenhum kit de produção usava `blink`.
- **Tipos**: Supersônico, Olhar Malicioso, Olhar Paralisante, Enrolar e Troca de Pele Normal; Rasante Voador; Hipnose e Comedor
  de Sonhos Psíquico; Tóxico, Presa, Revoada, Bote, Lixo Tóxico e Bomba de Lodo Veneno; o resto Fantasma.
- **Skins provisórias**: `E4_SKINS[2]` continua vazio; tudo cai na skin de ginásio do tipo ou na do lendário tingida (Bola
  Sombria `SK_SHADOW_BALL`, Desfile `SK_CLONE`). **As iscas ainda são desenhadas iguais às verdadeiras** (a família de ginásio
  não lê `F_FAKE`/`F_SHADOW`); a diferença é trabalho do E3v.
- **Estados do jogador** (P3): só confusão, lentidão e veneno como poça (dano por tique); nada de sono ou paralisia.

### 18.3 Números

**Dano médio por segundo (Normal, `tools/elite_dps.py 2`)**, em "k por segundo" (× 9 × 1,6 × 1,4 = dano por segundo). Dano fixo
entra como 12 ÷ (9 × 2,24) = 0,595 k por acerto, sem barras; o passo condicional conta × 0,5:

| Pokémon | Antes | Depois (§5.3 puro, `rest` 2,2) | Depois (calibrado) | Calibragem |
|---|---|---|---|---|
| Gengar | 0,411 | 0,276 (67%) | 0,428 (104%) | `rest` 1,8; k × 1,35 |
| Golbat | 0,699 | 0,458 (66%) | 0,726 (104%) | `rest` 1,6; k × 1,37 |
| Haunter | 0,857 | 0,361 (42%) | 0,894 (104%) | `rest` 1,3; k × 2,72 (o fixo 12 não muda) |
| Arbok | 1,043 | 0,793 (76%) | 1,085 (104%) | `rest` 1,3; k × 1,12 |
| Gengar ás | 1,977 | 1,028 (52%) | 2,053 (104%) | `rest` 1,2; k × 1,71 |

O Haunter precisou de × 2,72 porque a Sombra Noturna (fixa, sem o fator de barras ×1,48–1,64) e o Olhar Malicioso (longo)
pesam pouco no modelo: Lambida ficou k 2,45, Hipnose 1,09/tique, Olhar Malicioso 2,18/tique. É o número que mais pede a
partida do dono, como o Onix 2 e o Machamp do Bruno. Lorelei e Bruno não mudaram (101–106% e 104–108%).

**Pior caso de perigos**: 18 na luta natural de 3 × 45 s do check (Gengar ás, Desfile Fantasma); 27 no bench com todos os
golpes juntos (Gengar ás). Teto 48.

**Desempenho**: ver §18.4 (o bench saiu na GPU integrada; não vale para a meta).

**Bot**: ver §18.5.

### 18.4 Medição de desempenho

`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tools/capture_gym_moves.gd -- --league=2
--bench=1`, 2 rodadas, Δ = visíveis − escondidos. **A máquina reiniciou no meio da fatia e o driver da NVIDIA não subiu**
(`nvidia-smi` falha): as rodadas válidas saíram na **Intel integrada (Mesa RPL-P)**. Para dar a escala do ruído, o Bruno (§17.5:
+0,02 a +0,19 ms na RTX 3050) foi medido junto, intercalado:

| Pokémon | Δ r1 / r2 (Intel) | `_draw` médio | perigos máx |
|---|---|---|---|
| Gengar | −0,05 / +0,02 ms | 116–174 µs | 7 |
| Golbat | +0,24 / +0,36 ms | 118–182 µs | 14 |
| Haunter | **+1,87 / +1,30 ms** | 119–155 µs | 7 |
| Arbok | +0,15 / +0,03 ms | 107–166 µs | 8 |
| Gengar ás | **+1,61 / +0,71 ms** | 145–169 µs | 27 |
| (Bruno, mesmo GPU) Onix / Hitmonchan / Hitmonlee / Onix 2 / Machamp | +1,75 / −0,19; −1,52 / +2,92; −1,85 / +3,46; +0,61 / +0,69; +1,13 / +1,89 ms | 77–130 µs | 6–18 |

Na Intel o ruído entre rodadas chega a 5 ms (o Hitmonlee foi de −1,85 a +3,46), então **a meta de +0,6 ms não foi verificada**.
O único sinal que se repete nas duas rodadas é o Haunter acima (+1,3 a +1,9): o suspeito é o Olhar Malicioso, cujos dois anéis
cobrem a arena inteira (quad de ~1100 px de lado) com a skin provisória de ginásio. Uma rodada anterior na RTX 3050, antes do
reinício, saiu com o quadro preso em ~16,7 ms pelo compositor (Δ de −7 a +6 ms) e também foi descartada. **O E3v precisa medir
na RTX 3050** e, no desenho do Olhar Malicioso e da escuridão, sair cedo pelo raio (o modelo é o `br_quake_idle` do §16.2).
O CPU do `_draw` não ganhou código por perigo; o laço do `LegendHazards` ganhou um teste de bit. Nós: nenhum novo (cópias do
corpo e escuridão são só estado para o E3v). Sem alocação no laço: cópias em arrays pré-alocados, iscas no pool fixo.
`stress_horde.tscn` não foi rodado (horda não tocada).

### 18.5 Bot e checks

**Bot** (`sim_run --site=elite_four --secs=600 --dex=4 --allies=2 --every=30`, passo fixo, com o kit da Agatha):

| Modo, seeds | Resultado |
|---|---|
| Normal 1 a 6 | morre antes do duelo da Lorelei (93, 101, 146, 111, 101, 119 s), igual ao E1/E2 |
| Fácil 1, 3 | morre no Lapras (283 s; 251 s), igual |
| Fácil 2 | vence a Lorelei; morre aos 357 s na horda do Bruno, igual ao E2 |
| Fácil 4 a 6 | morre antes do duelo (159, 162, 155 s), igual |

**O bot nunca chega à câmara da Agatha** (3ª): antes e depois são a mesma luta. O equilíbrio do kit fica com a conta do §18.3 e a
partida do dono (risco 8).

**Checks**:

- `tools/check_elite_four_agatha.gd` (novo, passo fixo, produção): regra e kits do §5.3 (ids na ordem, dmg 9, every 2,2, sem
  `slots`, ≥ 3 golpes na fase 1, ≥ 3/3/4 golpes liberados nas fases 1/2/3, ≥ 1 depois da fase 1, fúria só no ás, aviso ≥ 0,45,
  sem repetição, Lance ainda sem kit); a isca não fere nem aplica efeito (`copy_fake`/`make_fake`); **Duplicata** (1 linha real
  com sombra e 2 iscas, corpos a 170 px, o corpo some sem dano e reaparece na real, as 3 linhas cruzam o jogador e **só a real
  fere**, as cópias somem com o golpe); **Soco Sombrio** (soco real 60 px atrás com sombra, isca 60 px na frente, cópia-isca do
  corpo na frente, some e reaparece 110 px atrás, parado leva só o real, seguir em frente escapa); Tóxico; **Revoada** (6 com
  sombra + 3 iscas, as iscas não ferem); Rasante (2 passagens, poças, Exposto); Supersônico; golpe que confunde fora com o
  jogador confuso; **Sombra Noturna** (par real + isca cobrindo o jogador, 3 pares, 3 acertos de 12 × dificuldade com 100% real,
  igual na fase 3); Lambida (some, reaparece a 90 px, cone 0,6/140, lentidão); Hipnose (24 → 340 no corpo, confunde); **Olhar
  Malicioso** (2 anéis no centro, nada no aviso, fora de r 200 fere, dentro não, fica 5 s e some); Bote; Enrolar (−1,1 rad/s);
  Lixo Tóxico (3 poças r 34 / 3,5 s); **Troca de Pele** (pele com sombra no lugar dele, ele foge, explode no quadro 72); Olhar
  Paralisante; Bola Sombria (9 bolas; 14 na fase 3); Bomba de Lodo (3 poças); **Comedor de Sonhos** (longe = pula a mordida;
  confuso = mordida r 80 e cura 4%; fora do sorteio com o jogador confuso); **Pesadelo** (aviso 0,8 s, escuro de 300 quadros, 2
  sumiços, acaba quando ele cai); **Desfile Fantasma** (5 clones numerados a 220 px, 5 linhas com sombra que cruzam o jogador,
  Exposto de 90 quadros); nada fere no aviso; luta natural de 3 × 45 s por Pokémon (fases e fúria na hora certa, todos os golpes
  saem, mesma seed = mesma sequência, pior caso 18 ≤ 48).
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 28 verdes. Suíte inteira (`tools/run_checks.sh`): **314
  checks, 0 falhas** (413 s).
- `python3 tools/elite_dps.py 0` e `1`: Lorelei e Bruno com os mesmos números de antes.

### 18.6 Não verificado

- Ninguém jogou. A leitura do Engano depende do E3v: hoje a isca e a verdadeira se desenham iguais (só a lógica as separa).
- A meta de desempenho (§18.4): medida só na Intel integrada, com ruído maior que a meta.
- A escuridão do Pesadelo existe só como estado (`dark_*`); "não afeta o HUD" é do E3v (um quad de tela, um material, sem
  `BackBufferCopy`).
- O duelo real da 3ª câmara só foi exercitado pelo `check_elite_four` (nome do golpe sob a barra); não houve captura do duelo.
- Captura `docs/elite-four-moves/agatha.png` olhada só para a geometria: pares do Soco Sombrio e da Sombra Noturna em volta do
  jogador, as 3 linhas da Duplicata cruzando o jogador, a pele do Arbok no lugar dele, as 5 linhas do Desfile. O Olhar Malicioso
  e a Revoada nascem fora do recorte da folha (borda da arena). `agatha-sinais.png` e `agatha-cartao.png` são do método antigo
  (Exposto e pista; o cartão com o selo ENGANO).

### 18.7 Para o E3v (visual Agatha)

Preencher `shaders/elite_agatha.gdshaderinc` (o shader `elite_hazard_agatha.gdshader` já existe), a entrada 2 de
`GymMon.E4_SKINS` e, se seguir o método do §17 (aprovado pelo dono), `E4_DRAWN[2]`, o atlas `elite_agatha_motifs.png` e as
poses. **Regra de ouro: o que tem `F_FAKE` nunca fere; o que tem `F_SHADOW` é o verdadeiro.** O desenho precisa separar os dois
sem depender da cor: a verdadeira tem a sombra elíptica no chão (e, no corpo, os olhos vermelhos); a isca tremula em pontilhado
de 50% (`Rule.fake_alpha`, já no alfa de `tint`) e não tem sombra. **Não pode haver nenhum outro sinal que favoreça a isca** (a
isca não pode ser mais nítida, maior nem mais "ameaçadora" que a verdadeira), e a verdadeira não pode ficar sem sombra em nenhum
quadro do aviso. Hoje o `LegendHazardArt` não manda os flags para a família elite: será preciso passá-los (por exemplo em T3.a,
como já faz para as skins de ginásio nos círculos).

Golpes e passos (ids da tabela de skins) e a função de cada desenho:

| id | O que é | Real / isca | O que o desenho precisa dizer |
|---|---|---|---|
| `shadow-punch` (Gengar; passo do Pesadelo no ás) | círculo r 58 | **real atrás (F_SHADOW) + 1 isca na frente (F_FAKE)** | punho de sombra saindo do chão atrás do jogador; a isca é o mesmo punho, pontilhado, sem sombra |
| `confuse-ray` | bola que persegue | real | orbe hipnótico (Gengar; o da Lorelei é outra skin) |
| `toxic` | 3 zonas r 36, 4,5 s | real | poça roxa borbulhando que fica |
| `double-team` | 3 linhas width 40 | **1 real (F_SHADOW) + 2 iscas (F_FAKE)** | rastro do corpo que avança na linha; cada linha sai de um Gengar |
| `supersonic` | cone que confunde | real | arcos de som saindo da boca do Golbat |
| `swoop-pass` | investida (pista do corpo) | real | morcego de asas abertas cruzando; poças pelo caminho |
| `@poison_pool` | poça de veneno (Rasante, Lixo Tóxico, Bomba de Lodo) | real | bolhas de veneno 3 × 3 que estouram |
| `poison-fang` | 2 bolas rápidas | real | presas |
| `zubat-swarm` | 6 bolas da borda + 3 iscas | **6 reais (F_SHADOW) + 3 iscas (F_FAKE)** | morcegos; os reais com sombra no chão, as iscas pontilhadas |
| `night-shade-hit` | círculo r 50, dano fixo | **real (F_SHADOW) + isca (F_FAKE) em cada tempo** | olhos/sombra que caem no chão; marcar dano fixo |
| `lick` | cone 140 px | real | a língua |
| `hypnosis` (Haunter; passo do Comedor de Sonhos) | anel que abre com abertura girando | real | espiral em 2 cores alternadas |
| `mean-look` | 2 anéis sem abertura, da borda até r 200 | real | olhos na borda que fecham a arena; a área livre é o disco r 200 |
| `glare` | cone, lentidão | real | olhar (olhos na boca do cone) |
| `strike-lunge` | investida curta | real | bote da cobra |
| `wrap` | anel que fecha girando | real | corpo do Arbok enrolando |
| `gunk-shot` | 3 marcas r 46 + poças | real | lixo caindo e virando poça |
| `shed-skin-burst` | círculo r 90 na pele | **real (F_SHADOW, `DC_SHED`)** | a pele (cópia do corpo) que incha e explode |
| `shadow-ball` | salvas de bolas | real | (hoje `SK_SHADOW_BALL` tingido) |
| `sludge-bomb` | 3 círculos r 58 + poças | real | bomba de lodo caindo |
| `dream-eater-bite` | círculo r 80 condicional | real | boca que morde o jogador confuso |
| `phantom-parade` | 5 linhas width 34 | **todas reais (F_SHADOW)** | 5 clones numerados (1 a 5) correndo pela linha |

Sinais do corpo e estado (ler do `GymMon`, sem nó novo):

- **Cópias do corpo**: para cada `k` com `decoy_t[k] > 0`: `DC_FAKE` = cópia-isca (pontilhada, sem sombra, sem olhos
  vermelhos) em `decoy_at[k]`; `DC_SHED` = a pele do Arbok (verdadeira: com sombra); `DC_CLONE` = clone do Desfile com o número
  `decoy_ord[k] + 1`. Some quando `decoy_t` chega a 0 (`decoy_life` dá a fração para o desvanecer).
- **Corpo verdadeiro**: sempre o próprio sprite; desenhar sombra elíptica e olhos vermelhos (regra Engano). **Não pôr esses
  sinais nas cópias-isca.**
- **Sumiço** (`op` = 2, `OP_BLINK`): corpo invisível; a sombra do ponto de chegada em `blink_to` (é onde ele vai aparecer).
- **Escuridão do Pesadelo**: `dark_wait` > 0 = aviso (a escuridão chegando); `dark_t` > 0 = escuro com visão de raio `dark_r` em
  volta do jogador. Um quad de tela pixelado com borda pontilhada de 3 faixas, um material, sem `BackBufferCopy`; só os olhos do
  Gengar e as telegrafias ficam visíveis; a HUD fica de fora.
- **Exposto**: o do E1v (Rasante, Bote, Comedor de Sonhos, Desfile).

Não mudar números nem as marcas (`tag`) dos perigos: a cura do Comedor de Sonhos usa a marca da mordida.


## 19. Registro da fatia E3v, visual da Agatha (2026-12-13)

Método do §17 (o que o dono aprovou no Bruno): cada golpe com um desenho reconhecível vindo de um atlas de motivos, três
tempos (aviso, golpe, eco) e o corpo participando. A lógica, os números, os kits, os tempos e as marcas (`tag`) do E3
(§18) não mudaram.

### 19.1 O que entrou

- **Atlas de motivos** `assets/vfx/elite_agatha_motifs.png` (512 × 384, células de 64 × 64, 42 desenhos), gerado por
  `tools/make_elite_agatha_motifs.py` (reusa a classe `Cell` e a fumaça de `make_elite_bruno_motifs.py`): punho
  espectral com o pulso em línguas de sombra, olho malvado em 3 quadros (fechado, meio, aberto; grande e pequeno), ponta
  da língua e língua enrolada, espiral hipnótica (grande e pequena), bola das sombras (2 quadros), chama-fantasma (2
  quadros; pequena e grande), dentadura de presas (aberta e fechada), arcada da mandíbula, morcego (asas para cima e
  para baixo), bolhas de veneno (pequena, grande, estouro), caveira com ossos, bola de lodo, respingo (2 quadros), saco
  de lixo com espinha de peixe, cabeça de capelo, gomo e ponta da cauda da Arbok, lasca de pele, escudo rachado,
  fantasma (silhueta do Gengar, 2 tamanhos), fumaça (3 quadros) e gota. Índice de cor no vermelho; o shader troca pela
  rampa do golpe (12 rampas de 5 cores: sombra, fantasma claro, veneno, lodo, língua, olho, olho de cobra, Arbok,
  morcego, presas, hipnose, pele).
- **Folha de sinais do corpo** `assets/vfx/elite_agatha_signs.png` (256 × 96, cor de verdade, gerada pelo mesmo
  script): fumaça roxa do sumiço (4 quadros), números 1 a 5, olhos e sorriso do Gengar no escuro (2 quadros), cabeça da
  cobra do Bote (aberta e fechada) e a **sombra elíptica** em 4 tamanhos. O `GymMon` desenha direto com
  `canvas_item_add_texture_rect_region` (um comando por sinal, sem shader e sem nó).
- **`shaders/elite_agatha.gdshaderinc`** (era stub; as 20 skins A_*) e `elite_hazard_agatha.gdshader` (decodifica os
  flags e faz o pontilhado da isca). Peças que subiram para `elite_common.gdshaderinc` em vez de duplicar (lição 3 do
  §17.8): o `uniform motifs`, `e4_spr`/`e4_spr_raw` (leitura do atlas), `e4_limb` (membro: perna, braço, língua),
  `e4_warn` (aviso com a frente do tempo) e a struct `BC` com `e4_bc`. O `elite_bruno.gdshaderinc` passou a chamar
  essas peças (`br_spr`, `br_limb`, `br_warn` viraram cascas); o desenho do Bruno não mudou (checks e captura iguais).
- **`shaders/elite_dark.gdshader`** (novo): a escuridão do Pesadelo.
- **`scripts/legend_hazard_art.gd`**: `ELITE_ATLAS[2]`, `AGATHA_PAD`/`AGATHA_SKY` (folga do quad por skin) e os flags
  do Engano para o shader da Agatha: a skin vai com +256 na isca (`F_FAKE`) e +512 na verdadeira (`F_SHADOW`); a isca
  leva o alfa da tinta (`Rule.fake_alpha`) no campo extra.
- **`scripts/gym_mon.gd`**: `E4_SKINS[2]` (20 ids), `E4_DRAWN[2]` (eco de 0,45 s, direção dos círculos, poses), pose
  `PO_LOOM` (o corpo sobe e incha no aviso e se joga para a frente no golpe: fantasma e cobra não socam), `_draw_deceit`
  (sombra do verdadeiro, cópias, fumaça, números, olhos no escuro), `_draw_dark` (escuridão), a cabeça da cobra na ponta
  da pista do Bote e o rastro da investida em silhueta roxa cheia. `elite_body_sign.gdshader` ganhou os modos 3 (cópia
  em pontilhado na densidade do alfa) e 4 (cópia cheia tingida).
- **Ferramentas**: `capture_gym_moves.gd` com as tiras da Agatha em `ANIM_AT`, `--wide=1` (quadros de tela inteira em
  `<integrante>-tela.png`, para os golpes do tamanho da arena) e os sinais `engano`, `sumico`, `pele`, `clone` e
  `escuro` na folha de sinais; `check_elite_four_agatha.gd` conta os perigos vivos onde o eco aparece e confere a skin
  e a direção do Soco Sombrio.

### 19.2 Engano: como a isca e a verdadeira se separam

A regra é uma só, igual no chão (shader) e no corpo (`GymMon`):

| | Verdadeira (`F_SHADOW`, o corpo, a pele, os clones do Desfile) | Isca (`F_FAKE`, `DC_FAKE`) |
|---|---|---|
| Desenho | o motivo cheio | **o mesmo motivo, no mesmo quadro, no mesmo tamanho** |
| Sombra elíptica no chão | **sempre** (aviso, golpe; no sumiço já está em `blink_to`) | **nunca** |
| Textura | cheia | pontilhado Bayer que tremula a 12 quadros/s, densidade `Rule.fake_alpha` (0,5) |
| Fere | sim | não (lógica do E3) |

- No shader a isca passa pela **mesma função** da verdadeira; a única ramificação é `ag_shadow(..., fake)` e o descarte
  do pontilhado no fim do `fragment`. Não há cor, tamanho, brilho, ordem nem instante diferente.
- No corpo: a cópia-isca é o quadro atual do sprite, sem tinta, no pontilhado do modo 3. O verdadeiro e as iscas
  **surgem na mesma fumaça roxa, no mesmo instante** (as iscas ficam escondidas na fumaça pelos 0,25 s do sumiço, senão o
  corpo que demora a aparecer denunciaria qual é o real pelo relógio).
- Para o pontilhado só querer dizer "isca", o resto da Agatha não usa miolo pontilhado em silhueta de corpo: o motivo
  "fantasma" do aviso é só contorno (o do Bruno tinha miolo ralo) e o rastro da investida é silhueta roxa cheia.
- Os olhos vermelhos do verdadeiro, que o §6 e o §18.7 previam, **não entraram fora do Pesadelo**: seriam um segundo
  sinal além da sombra (pedido desta fatia: nada mais pode denunciar). Só aparecem no escuro, onde o corpo some.
- Todo objeto que fere e flutua (punho, morcego, presas, bolas, lodo no ar) tem sombra, mesmo nos golpes sem cópia: a
  leitura "tem sombra, fere" vale para o kit inteiro.

### 19.3 Golpe a golpe

| Golpe (skin) | Aviso | Golpe | Eco |
|---|---|---|---|
| Soco Sombrio (`A_PUNCH`) | **Punho de sombra** grande armado atrás do Gengar que reapareceu, recuando em degraus e piscando; sombra embaixo | O punho atravessa o círculo num clarão, com riscos | Chamas-fantasma saltam e fumaça roxa |
| Raio Confuso (`A_RAY`) | Espiral rosa e amarela girando no lugar | A espiral voa com 3 faíscas em órbita e sombra | Nuvem |
| Tóxico (`A_TOXIC`) | Gotas caem do alto; caveira em contorno | Poça roxa de borda irregular borbulhando, **caveira com ossos cruzados** boiando | Some em pontilhado |
| Poça de veneno (`A_POOL`) | — | Poça verde com bolhas que crescem e estouram | Some em pontilhado |
| Duplicata (`A_TEAM`) | 3 Gengars saem da fumaça; trilhos e a silhueta do que vem, um passo à frente | O fantasma do Gengar dispara pela linha em 3 quadros com rastro e sombra | Chamas ao longo da linha |
| Supersônico (`A_SONIC`) | Cone com arcos finos tracejados | **Ondas de som** onduladas, brancas e rosa, correndo para fora | As últimas somem |
| Rasante (corpo) | Pista tracejada | O Golbat cruza com silhuetas roxas atrás e deixa 4 poças de veneno | — |
| Presa Venenosa (`A_FANG`) | Dentadura de presas piscando e o rumo pontilhado | **Presas** que voam mordendo (abre e fecha), pingando veneno | Nuvem verde |
| Revoada (`A_BAT`) | Morcegos batendo asas na borda, com o rumo | **Morcegos** voando; os 6 reais com sombra, as 3 iscas pontilhadas sem sombra | Nuvem |
| Sombra Noturna (`A_NIGHT`) | Um par de **olhos** abre sobre o círculo (fechado, meio, aberto); escudo rachado embaixo (dano fixo) | Chama-fantasma grande e duas pequenas sobem | Chamas pequenas que somem |
| Lambida (`A_LICK`) | **Língua** enrolada na boca, tremendo | A língua sai inteira e lambe o cone de um lado ao outro em 3 quadros, com rastro e baba | Recolhe; baba no chão |
| Hipnose (`A_HYPNO`) | **Disco em espiral** girando em cima da cabeça | O anel é uma faixa de riscos em espiral rosa e amarelos que gira; espiral pequena em cada ponta da abertura | — |
| Olhar Malicioso (`A_LOOK`) | **Roda de 12 olhos enormes** na beira da arena, abrindo | Os olhos fecham o cerco até r 200 e ficam encarando (piscam); borda rosa tracejada e faixa rala escura por fora | Os olhos fecham |
| Olhar Paralisante (`A_GLARE`) | Dois **olhos de cobra** amarelos, de fenda, abrem no meio do cone | Arregalam num clarão; raios finos pelo cone | Fecham |
| Bote (corpo) | Pista com a **cabeça da cobra** de boca aberta na ponta; fecha piscando | A Arbok dispara com silhuetas atrás | — |
| Enrolar (`A_WRAP`) | Gomos aparecem um a um no anel | **Corpo da Arbok**: corrente de gomos roxos de barriga amarela ondulando, cabeça de capelo numa ponta da abertura e cauda na outra | Vira fumaça |
| Lixo Tóxico (`A_GUNK`) | **Saco de lixo** com espinha de peixe cai em arco sobre a sombra que cresce | Estoura em respingo, gotas voam | Respingo desmancha (fica a poça) |
| Troca de Pele (`A_SHED` + `DC_SHED`) | A **pele** (cópia clara do sprite, com sombra) fica e incha em degraus; lascas giram em volta | Pisca e estoura: lascas em arco, anel de choque | Fumaça e lascas |
| Bola Sombria (`A_BALL`) | Esferas escuras piscando no corpo, rumo pontilhado | **Bolas das sombras** com redemoinho, rastro de fiapos e sombra | Nuvem |
| Bomba de Lodo (`A_SLUDGE`) | **Bolas de lodo** caem do alto sobre as sombras | Respingo roxo com gotas | Desmancha (fica a poça) |
| Comedor de Sonhos (`A_BITE`) | **Mandíbula**: duas arcadas de presas abertas em cima e embaixo, fechando em degraus | Batem no meio num clarão | Abrem; chamas-fantasma (o sonho) sobem |
| Pesadelo (`dark`) | A escuridão fecha de fora para dentro em 8 degraus | Tela escura fora do disco r 190 em volta do jogador, borda de 3 faixas pontilhadas, **pares de olhos** que abrem no escuro; os olhos e o sorriso do Gengar por cima; avisos visíveis | Abre nos últimos 0,4 s |
| Desfile Fantasma (`A_PARADE` + `DC_CLONE`) | 5 clones (cópias do sprite, com sombra) **numerados 1 a 5** | Cada um corre a sua linha na ordem | Chamas na linha |

### 19.4 Escuridão do Pesadelo

Um retângulo do tamanho da tela (mais 160 px de margem) em coordenadas de mundo, num canvas item filho do nó dos
perigos com z −1 (z absoluto 2: acima do chão e dos sprites, abaixo dos perigos, que ficam em 3). Um material, uma
passada, sem `BackBufferCopy` e sem ler a tela. A HUD é outra camada (`CanvasLayer`) e não é tocada. O shader descarta o
disco de visão logo no começo (distância ao quadrado), pinta 3 faixas de 14 px (25%, 50%, 75%) e o resto em 15/16 (nunca
massa cheia). O material é aquecido no cartão de apresentação junto com os sinais do corpo. Sem nó novo.

### 19.5 Desvios e decisões

- **Sem olhos vermelhos no verdadeiro fora do escuro** (§19.2).
- **Sombra elíptica também nos golpes sem cópia** (§19.2).
- **Rampas fora da paleta de 5 cores do §6** (como no Bruno): língua rosa, olhos, amarelo de cobra, azul do morcego,
  branco das presas. Contorno, fundo, cor, veneno e olho são os do §6. A rampa de sombra ficou mais clara que o fundo
  `#2a1840` porque o chão da cripta é roxo escuro e o punho sumia nele.
- **O desenho cobre o alvo por 2 a 3 quadros** no golpe (punho, mandíbula, chamas, língua), como no Bruno.
- **Olhar Malicioso**: os olhos ficam do lado de fora da borda (na faixa que fere); no aviso, com a faixa ainda fora da
  arena, aparecem 100 px para dentro (na beira) e voltam para fora conforme fecha. Só a coroa de 96 px é pintada.
- **`_face` não mexe em círculo com o corpo sumido** e o `_begin_blink` aponta `dir`/`reach` do soco a partir do ponto
  de chegada (a isca espelhada). São campos que o círculo não usa na conta (§17.2); a lógica não muda.
- **Fuga da Troca de Pele sem pista e sem rastro**: a investida de fuga tem `k` 0; uma pista avisaria um golpe que
  não existe, e o rastro tapava a pele.
- **Motivos em pé**: fantasmas, morcegos, presas e olhos não giram com o golpe (viram de lado por espelho).
- **Problemas de lógica achados**: nenhum que impedisse o desenho. Observação: no Soco Sombrio o corpo reaparece a
  50 px do centro do círculo de r 58, ou seja, dentro dele; o punho é desenhado armado atrás do corpo.

### 19.6 Números

Dano por segundo: nada mudou (kits e `elite_dps.py` intocados).

Desempenho (`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s
tools/capture_gym_moves.gd -- --league=2 --bench=1`, Δ = visíveis − escondidos). **O driver da NVIDIA continua sem
subir (`nvidia-smi` falha, kernel 7.0.0-44): tudo foi medido na Intel integrada (Mesa RPL-P)**, intercalando o Bruno
como controle a cada rodada.

| Pokémon | E3, skin provisória (§18.4) | E3v, 1ª versão (3 rodadas) | E3v final (2 rodadas) | `_draw` médio | perigos máx |
|---|---|---|---|---|---|
| Gengar | −0,05 / +0,02 | +0,33 / +0,15 / +0,35 | +0,19 / +0,29 ms | 110–115 µs | 7 |
| Golbat | +0,24 / +0,36 | +0,21 / +0,19 / +0,26 | +0,20 / −0,13 ms | 124–125 µs | 15 |
| Haunter | **+1,87 / +1,30** | +1,19 / +0,77 / +0,93 | **+0,36 / +0,73 ms** | 99–120 µs | 9 |
| Arbok | +0,15 / +0,03 | +0,36 / +0,37 / +0,47 | +0,56 / +0,31 ms | 108–119 µs | 9 |
| Gengar ás | +1,61 / +0,71 | +1,27 / +1,44 / +1,07 | **+1,26 / +0,76 ms** | 133–157 µs | 28 |
| Controle (Bruno, mesmas rodadas) Onix / Hitmonchan / Hitmonlee / Onix 2 / Machamp | | +0,24 a +0,68 / +0,52 a +1,50 / −1,64 a +3,42 / +0,60 a +0,76 / +0,71 a +1,17 | +1,29, +0,43 / −0,70, +0,43 / +1,21, −1,85 / +0,93, +0,68 / +0,68, +1,14 ms | 92–149 µs | 6–18 |

- Entre a 1ª versão e a final: saída cedo dos anéis (Hipnose e Enrolar: só a coroa do anel atual passa do teste de raio,
  antes do ângulo e da distância à forma) e o sorteio dos olhos do escuro só no miolo da célula. O Olhar Malicioso já
  nasceu com `ag_look_idle` (o modelo do `br_quake_idle`). O Haunter caiu de +1,3 a +1,9 para +0,4 a +0,7.
- **A meta de +0,6 ms não foi verificada**: na Intel o próprio controle passa dela (o Machamp, que na RTX 3050 mede
  +0,18 ms, aqui dá +0,7 a +1,2; o Hitmonlee oscila de −1,9 a +3,4). O pior da Agatha (Gengar ás, +0,8 a +1,3, com a
  escuridão de tela inteira e 28 perigos) fica na mesma faixa do Machamp nesta GPU, o que sugere algo perto de +0,2 ms
  na RTX, mas isso é estimativa, não medida. **Falta medir na RTX 3050.**
- Nós: nenhum novo. Canvas items novos pelo `RenderingServer` (só na Agatha): 4 (sombras, cópias-isca, cópias cheias,
  escuridão). Draw calls: a família elite continua um lote; a escuridão é 1 retângulo; cada sinal do corpo é 1 comando
  (pior caso do Desfile: 6 sombras, 5 cópias, 5 números). Sem alocação por quadro (arrays e tabelas pré-alocados). O
  bench não lança investida nem sumiço (como no §16 e §17): Soco Sombrio, Lambida, Duplicata, Rasante e Bote não entram
  no pior caso medido, mas o Soco Sombrio entra pelo Pesadelo. `stress_horde.tscn` não foi rodado (horda não tocada).

### 19.7 Verificação

- Capturas olhadas uma a uma (`--resolution 1280x720`), em `docs/elite-four-moves/`: `agatha.png` (folha: aviso e golpe
  por golpe), `agatha-animacao.png` (20 golpes × 6 quadros em sequência; Soco Sombrio, Duplicata, Revoada e Sombra
  Noturna mostram a verdadeira e a isca lado a lado), `agatha-tela.png` (tela inteira: Duplicata, Revoada, Olhar
  Malicioso, Pesadelo e Desfile), `agatha-sinais.png` (corpo: verdadeiro com sombra × isca pontilhada, sumiço, pele,
  clone numerado, olhos no escuro, pista do Bote), `agatha-duelo.png` e `agatha-duelo-1x.png` (duelo real da 3ª
  câmara, com o `PmdSprite` e o chão roxo da cripta) e `agatha-cartao.png`.
- Checks: ver §19.9.

### 19.8 O que não pôde ser verificado

- **Desempenho na RTX 3050** (§19.6): só Intel integrada, ruído maior que a meta.
- **Animação em movimento**: só quadros parados. O tremular da isca, o piscar dos olhos e o ritmo de 12 quadros/s não
  foram vistos rodando. Ninguém jogou.
- **Se o jogador aprende a regra jogando**: a sombra e o pontilhado se separam bem nos quadros parados e ampliados; a
  1280 × 720, em movimento e com a horda de tiros do jogador por cima, depende do olho do dono. No chão roxo da cripta a
  sombra (xadrez quase preto) contrasta menos que no chão claro das capturas da ferramenta.
- **Duelo real**: os quadros saíram de Soco Sombrio, Tóxico, Supersônico, Rasante, Hipnose, Lambida, Olhar Paralisante,
  Enrolar, Bola Sombria e Comedor de Sonhos. Duplicata, Revoada, Olhar Malicioso, Troca de Pele, Lixo Tóxico, Pesadelo e
  Desfile (fases 2 e 3 e fúria) só foram vistos na ferramenta de captura, com `Sprite2D` simples e chão de Pewter. Em
  especial a **escuridão sobre a arena real** (paredes, estandartes, evento da câmara) não foi capturada.
- Desenhos mais fracos: a cabeça da cobra na ponta da pista do Bote (pequena, lê-se como "bicho de boca aberta"), a
  dentadura da Presa Venenosa (lê-se como dentes, não necessariamente de morcego) e a Sombra Noturna, que fica
  carregada quando os 3 pares se sobrepõem (6 círculos em 1 s em volta do jogador).
- Som: nenhum som novo.

### 19.9 Checks

- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 28 verdes (antes do último ajuste de desempenho e da sombra maior do corpo; os mesmos checks passaram de novo dentro da suíte inteira, rodada depois de tudo).
- Suíte inteira (`tools/run_checks.sh`): **314 checks, 0 falhas** (395 s); `check_mewtwo_intro` falhou só em paralelo e passou no refazer em série.


## 20. Registro da fatia E4, Lance: lógica e dados (2026-12-13)

### 20.1 O que entrou

- `data/elite_four.json`: `rule` do Lance (`id` sky, `name` "Céu", "Hiper-raio cobra recarga. Fúria do Dragão: dano fixo." — a
  primeira versão, mais longa, encostava na borda do cartão, `fixed_dragon_rage` 18) e o `kit` dos cinco Pokémon. `moves` ficou só com `every` 2,1 e `dmg` 10 (sem `slots`):
  **nenhum Pokémon da Liga sorteia mais golpes**.
  - Gyarados: Hiper-raio (feixe reto 760 × 64, trava 0,4 s antes; Recarga 2,0), Fúria do Dragão (1 orbe, fixo 18), Tornado (2
    zonas), Mordida (fase 2), Furacão (fase 3).
  - Dragonair: Onda de Trovão (anel 24 → 320, lentidão 1,6 s), Pancada de Cauda (meia-lua half 1,2 / 200 px que empurra 160
    px/s), Fúria do Dragão dupla (2 orbes), Hiper-raio em Varredura (fase 3, 54 × 700, gira 0,9 rad/s; Recarga 1,8).
  - Dragonair 2 (kit **sem nenhum golpe em comum** com o Dragonair, P6): Dança do Dragão, Cauda Aquática (salto r 70 e, do
    pouso, anel 24 → 140), Tornado triplo, Hiper-raio Duplo (fase 2: dois feixes, o 2º 0,7 s depois; Recarga 2,0), Ultraje
    (fase 3: 3 investidas a 520, 620 e 720 px/s; cambaleio 1,6 s).
  - Aerodactyl: Mergulho (some, sombra r 72 segue o jogador até 0,4 s antes; Exposto 0,7), Poder Ancestral (6 pedras em órbita
    r 60 que saem em espiral), Deslize de Pedras (`use_gym rock/rock-slide`), Ataque de Asa (investida em faixa de 96 px),
    Hiper-raio Aéreo (fase 3: some, reaparece na borda da arena do lado dele e dispara um feixe de borda a borda, width 60, que
    mira o jogador; Recarga 1,8).
  - Dragonite ás: Ultraje (4 investidas a 520/620/720/800 px/s; a 4ª termina numa onda r 60; cambaleio 2,0 s), Hiper-raio
    Triplo (leque de 3 feixes, spread 0,35; Recarga 2,2), Trovão (5 raios r 52, um a cada 0,5 s), Meteoro do Dragão (fase 2: 10
    meteoros r 54, 14 na fase 3), Dança do Dragão (fase 2, peso 0,8), Velocidade Extrema (fúria: some e cruza a arena 4 vezes;
    Exposto 2,2).
- `scripts/gyms.gd`: cast `rush` (no fim do enum, `C_RUSH`); campos `recharge`, `dazed`, `chase`, `lead` e `channel.spd`
  (`channel_spd`).
- `scripts/gym_mon.gd`:
  - **Recarga**: o Hiper-raio é um golpe com `recover` e `recharge: true`; `recharging()` diz se o Exposto em curso é Recarga.
    `dazed()` idem para o cambaleio do Ultraje.
  - **Velocidade Extrema** (`_begin_rush`, `_rush_line`, passo próprio `OWN_RUSH`): o corpo some (como o `blink`: invisível e
    sem receber dano) por todo o golpe; a cada `beat` s uma travessia é uma **corda de borda a borda** (`HazardCasts.chord`)
    que passa pela posição prevista do jogador (`lead` 0,35 s de antecipação); cada travessia vem de um rumo
    `π − π/n` depois da anterior (sai perto de onde a anterior chegou: o corpo ricocheteia). Reaparece no fim da última
    (`blink_to`). `_kit_end` agora encerra um sumiço que ainda esteja em curso antes do Exposto (nunca fica escondido).
  - **Mordida** (investida com `half`): a corrida para 36 px antes do jogador (entre 40 px e o máximo `speed × act`), a
    distância acompanha o jogador enquanto a mira acompanha, e só a mandíbula (cone half 0,7 / 120 px na chegada) fere.
  - **Ataque de Asa** (investida com `width`): a faixa que fere e os trilhos da pista ficam na meia largura das asas (48 px),
    não no raio do corpo.
  - **Hiper-raio Aéreo** (`blink` com `width`): linha que mira desde o ponto de chegada na borda (`len` padrão = 2 × raio).
  - **Furacão** (`chase`): o vórtice ganha `F_HOME` e segue o jogador a 40 px/s depois do aviso.
  - **Dança do Dragão** (`buff_cd`): pausa × 0,88 e velocidade × `channel.spd` (1,1) por acúmulo, até 3. A velocidade agora é
    `base × 1,1^acúmulos × fúria`: a fúria do ás não apaga mais a Dança (antes o `_enrage` sobrescrevia; nenhum kit usava
    `buff_cd`).
  - Meteoro do Dragão: `n_phase3` passou a valer também para os padrões de ginásio do kit (`rain`).
  - `_clamp_arena` limita ao disco do `_ctx` sempre que há kit (antes só com `GymArena`; na produção nada muda, nos checks e na
    captura o disco é o posto à mão).
- `scripts/legend_hazards.gd`: círculo com `F_HOME` segue o jogador a |`vel`| px/s depois do aviso (um teste de bit no laço).
- `scripts/hazard_casts.gd`: `chord` (linha de borda a borda por um ponto, sem alocação).
- Ferramentas: `tools/check_elite_four_lance.gd` (novo); `check_elite_four.gd` (kit em todos os integrantes; o nome do golpe
  sob a barra também no Lance; bate até 240 quadros porque o Lance some até ~2,5 s); `check_elite_four_lorelei/_bruno/_agatha`
  (agora exigem kit e nenhum `slots` em toda a Liga); `elite_dps.py` (`strikes` e `rush` contam um acerto por raio/travessia);
  `capture_gym_moves.gd` (instante do golpe dos casts do Lance).

### 20.2 Desvios e decisões

- **Hiper-raio do Dragonair 2.** O §4.4 não dava Hiper-raio ao Dragonair 2, mas a regra Céu diz "cada Pokémon tem a sua forma"
  e o §4.4 fala em cinco formas. Entrou o **Hiper-raio Duplo** (dois feixes em sequência, o segundo re-mira), distinto do reto
  (Gyarados), da varredura (Dragonair), do aéreo (Aerodactyl) e do leque (Dragonite).
- **Formas trocadas pela lição do dono (§17.8)**:
  - Ataque de Asa: o §5.4 dizia `fan` de 2 linhas finas (len 380, width 28), o que não é uma asa. Virou **investida com as asas
    abertas**: faixa larga de 96 px que anda com o corpo (o que se vê é a pista do tamanho das asas).
  - Mordida: o §5.4 dizia "dash + cone" com corrida de tamanho fixo, que passava do jogador e mordia o vazio. A corrida agora
    para na frente dele e a **mandíbula** fecha ali; a corrida em si não fere.
  - Pancada de Cauda: half 1,0 → **1,2** (meia-lua do chicote de cauda).
  - Velocidade Extrema: o §5.4 dizia `edge_lines` (linhas cruzando a posição do jogador no lançamento, a partir dos flancos).
    Virou `rush`: cada travessia é uma **corda inteira da arena** mirada na hora dela (posição prevista), e o corpo some durante
    tudo. Lê-se como "cruza a arena 4 vezes", que é o pedido do §7.
- **Avisos do Ultraje**: o §5.4 dizia 0,5 / 0,4 / 0,35 (/ 0,35); abaixo de `tele_min` 0,45. Ficaram 0,5 / 0,45 / 0,45 (/ 0,45).
- **Trovão**: o aviso de cada raio é 0,85 × `tele`; `tele` 0,65 dá 0,55 s (≥ 0,45, conferido no check).
- **Dança do Dragão no Dragonite**: o §5.4 a lista no Dragonite e o §4.4 não. Entrou na fase 2, peso 0,8.
- **Meteoro do Dragão**: fase 2 (como o §4.4/§5.4), não na fúria; a fúria é a Velocidade Extrema.
- **Cambaleio do Ultraje**: só o Pokémon fica "confuso" (Exposto com `dazed`); nada novo no jogador (P3).
- **Tipos**: Hiper-raio (todas as formas) e Velocidade Extrema Normal; Fúria do Dragão, Tornado, Pancada de Cauda, Dança,
  Ultraje e Meteoro Dragão; Mordida Sombrio; Furacão, Mergulho e Ataque de Asa Voador; Onda de Trovão e Trovão Elétrico;
  Cauda Aquática Água; Poder Ancestral e Deslize de Pedras Pedra.
- **Skins provisórias**: `E4_SKINS[3]` continua vazio e `E4_DRAWN[3]` false: tudo sai na skin de ginásio do tipo do golpe
  (Tornado `SK_TWISTER` e Trovão `SK_THUNDER` tingidos). Trabalho do E4v.
- `run_checks.sh` dá "OK" quando a saída contém `_ok` (o padrão `_OK` é sem caixa): uma função chamada `_recharge_ok` no
  backtrace de um erro mascarou a primeira falha do check novo. O helper virou `_recharge_test`. **O `_deceit_ok` do
  `check_elite_four_agatha.gd` tem o mesmo risco** (só mascara falhas dentro dele); não mexi no script de checks.

### 20.3 Números

**Dano médio por segundo (Normal, `tools/elite_dps.py 3`)**, em "k por segundo" (× 10 × 1,6 × 1,4 = dano por segundo). A
Fúria do Dragão entra como 18 ÷ (10 × 2,24) = 0,80 k por acerto, sem barras:

| Pokémon | Antes | Depois (§5.4 puro, `rest` 2,1) | Depois (calibrado) | Calibragem |
|---|---|---|---|---|
| Gyarados | 0,502 | 0,313 (62%) | 0,522 (104%) | `rest` 1,4; k × 1,46 |
| Dragonair | 0,658 | 0,433 (66%) | 0,686 (104%) | `rest` 1,4; k × 1,34 |
| Dragonair 2 | 0,919 | 0,549 (60%) | 0,956 (104%) | `rest` 1,2; k × 1,45 |
| Aerodactyl | 1,490 | 0,700 (47%) | 1,550 (104%) | `rest` 1,0; k × 1,62 |
| Dragonite | 2,512 | 1,330 (53%) | 2,612 (104%) | `rest` 1,0; k × 1,70 |

Os `k` finais mais altos: Hiper-raio Aéreo 3,23, Hiper-raio Triplo 3,07, Hiper-raio 2,92, Mergulho 2,91 (todos com aviso de
1,0 a 1,15 s, e os Hiper-raios com Recarga). As Recargas (1,8 a 2,2 s) e os cambaleios do Ultraje entram no ciclo, por isso as
pausas caíram tanto (`rest` 1,0 a 1,4). Lorelei, Bruno e Agatha não mudaram (101–108%).

**Pior caso de perigos**: 14 na luta natural de 3 × 45 s do check (Aerodactyl, Deslize de Pedras); 21 no bench com todos os
golpes juntos (Dragonite). Teto 48.

### 20.4 Medição de desempenho

`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tools/capture_gym_moves.gd -- --league=3
--bench=1`, 2 rodadas, **intercaladas com o Bruno** (`--league=1`) como controle de ruído. O driver da NVIDIA continua sem
subir (`nvidia-smi` falha); tudo saiu na **Intel integrada (Mesa RPL-P)**. Δ = visíveis − escondidos:

| Pokémon | Δ r1 / r2 | `_draw` médio | perigos máx |
|---|---|---|---|
| Gyarados | +0,04 / +0,11 ms | 59–65 µs | 5 |
| Dragonair | +0,15 / +0,20 ms | 61–71 µs | 5 |
| Dragonair 2 | −0,43 / +0,07 ms | 57–60 µs | 7 |
| Aerodactyl | +0,49 / +0,09 ms | 69–83 µs | 14 |
| Dragonite | −1,22 / +1,08 ms | 72–93 µs | 21 |
| (controle) Onix / Hitmonchan / Hitmonlee / Onix 2 / Machamp | +1,98 / +1,01; −0,62 / +0,33; +0,67 / +1,61; +0,90 / +0,50; +1,62 / +1,60 ms | 47–90 µs | 6–18 |

O controle varia até 1 ms entre rodadas e fica acima do Lance; **a meta de +0,6 ms não pode ser verificada nesta GPU**. O Lance
não mostra sinal acima do ruído (o Dragonite oscila de −1,2 a +1,1). O desenho ainda é o provisório (skins de ginásio): a
medida que importa é a do E4v, na RTX 3050. CPU: o `_draw` não ganhou código por perigo; o laço do `LegendHazards` ganhou um
teste de bit (círculo que persegue). Nós: nenhum novo. Sem alocação no laço: travessias na linha do tempo pré-alocada,
perigos no pool fixo. `stress_horde.tscn` não foi rodado (horda não tocada).

### 20.5 Bot e checks

**Bot** (`sim_run --site=elite_four --secs=600 --dex=4 --allies=2 --every=30`, passo fixo):

| Modo, seeds | Resultado |
|---|---|
| Normal 1 a 6 | morre antes do duelo da Lorelei (93, 101, 146, 111, 101, 119 s), igual ao E1/E2/E3 |
| Fácil 1, 3 | morre no Lapras (283 s; 251 s), igual |
| Fácil 2 | vence a Lorelei; morre aos 357 s na horda do Bruno, igual |
| Fácil 4 a 6 | morre antes do duelo (159, 162, 155 s), igual |

**O bot nunca chega à câmara do Lance** (4ª): o equilíbrio fica com a conta do §20.3 e a partida do dono (risco 8).

**Checks**:

- `tools/check_elite_four_lance.gd` (novo, passo fixo, produção): regra e kits do §5.4 (ids na ordem, dmg 10, every 2,1, sem
  `slots`, ≥ 3 golpes na fase 1 e ≥ 1 depois, fúria só no ás, aviso ≥ 0,45 e 0,85 × aviso dos raios ≥ 0,45, canal sem Exposto,
  sem repetição fora da lista, **um Hiper-raio próprio por Pokémon com Recarga de 1,8 a 2,2 s**, Fúria do Dragão = fixo da
  regra, Dragonair 2 sem golpe do Dragonair); **Recarga** nas cinco formas (o feixe acerta; depois Exposto da duração certa com
  `recharging()`, dano recebido × 1,25 e corpo parado); Hiper-raio (760 × 64, mira até 0,4 s); **Fúria do Dragão** (1 orbe no
  Gyarados, 2 no Dragonair, 18 × dificuldade com 100% real, igual na fase 3); Tornado (2 e 3 zonas que puxam); **Mordida**
  (mandíbula a 36 px do jogador, um acerto só, Exposto 0,5, o corpo chega); **Furacão** (parado no aviso, depois segue a 40
  px/s); Onda de Trovão (lentidão 1,6); Pancada de Cauda (meia-lua que empurra); Hiper-raio em Varredura; **Dança do Dragão**
  (5% interrompe; sem interrupção acumula até 3 com pausa × 0,88³ e velocidade × 1,1³; a fúria mantém a velocidade); Cauda
  Aquática (pousa no jogador, anel 24 → 140 do pouso, Exposto 0,6); Hiper-raio Duplo (2º feixe aos 0,7 s); **Ultraje** (3 e 4
  investidas a 520/620/720(/800) px/s, a onda r 60 no fim do Dragonite, cambaleio `dazed()` de 1,6 s); Mergulho (some sem dano,
  sombra segue, cai nela, Exposto 0,7); Poder Ancestral (6 pedras r 60, giro 0,8); Deslize de Pedras herdado; **Ataque de Asa**
  (a 40 px do eixo fere, a 70 não); **Hiper-raio Aéreo** (reaparece na borda do lado dele, feixe de borda a borda que passa pelo
  jogador); Hiper-raio Triplo (3 feixes, o do meio acerta); Trovão (5 raios, 5 acertos parado); Meteoro (10 e 14); **Velocidade
  Extrema** (some, 4 travessias com as duas pontas na borda e passando pelo jogador, 4 acertos parado, sumido 149 quadros,
  reaparece no fim da última, Exposto 2,2); nada fere no aviso; luta natural de 3 × 45 s por Pokémon (fases e fúria na hora,
  todos os golpes saem, mesma seed = mesma sequência, pior caso 14 ≤ 48).
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 29 verdes. Os cinco checks da Liga rodados também à mão
  (saída lida, não só o "OK" do script).
- Suíte inteira: ver §20.8.
- `python3 tools/elite_dps.py 0`, `1` e `2`: Lorelei, Bruno e Agatha com os mesmos números de antes.

### 20.6 Não verificado

- Ninguém jogou. Os golpes do Lance saem com as skins provisórias de ginásio.
- A meta de desempenho (§20.4): medida só na Intel integrada, com ruído maior que a meta.
- O duelo real da 4ª câmara só foi exercitado pelo `check_elite_four` (nome do golpe sob a barra, barras, queda); sem captura
  do duelo. As travessias da Velocidade Extrema e o Hiper-raio Aéreo dependem do raio real da arena (`arena.radius − 28`);
  nos checks e na captura o disco é r 388 posto à mão.
- Captura `docs/elite-four-moves/lance.png` olhada só para a geometria: feixe reto, varredura, os dois feixes do Duplo, o leque
  triplo e o feixe do Aéreo saindo da borda; a mandíbula da Mordida na frente do jogador; a pista larga do Ataque de Asa; a
  meia-lua da Pancada de Cauda; o vórtice; os meteoros; as cordas da Velocidade Extrema. Os Tornados nascem fora do recorte
  (a 230 px do centro). `lance-sinais.png` e `lance-cartao.png` são do método antigo (Exposto, pista, canal, salto; o cartão
  com o selo CÉU).

### 20.7 Para o E4v (visual Lance)

Preencher `shaders/elite_lance.gdshaderinc` (o shader `elite_hazard_lance.gdshader` já existe), a entrada 3 de
`GymMon.E4_SKINS` e, pelo método do §17 (aprovado pelo dono), `E4_DRAWN[3]`, o atlas `elite_lance_motifs.png` (§17.8: cabeça
de dragão, garra, asa, meteoro, cauda, nuvem de tempestade) e as poses (abrir as asas antes do raio, recuar com o coice). **Não
mudar números, tempos nem marcas (`tag`)**: a mandíbula da Mordida é achada pela marca `_dash_end`.

| id (skin) | O que é | O que o desenho precisa dizer |
|---|---|---|
| `hyper-beam` | linha 760 × 64 que mira até 0,4 s antes | boca aberta e o feixe reto: núcleo claro de 3 px, borda laranja, faíscas |
| `hyper-beam-sweep` | linha 700 × 54 que varre ±0,9 rad/s | o mesmo feixe, com a seta do sentido no aviso |
| `hyper-beam-twin-1`, `-2` | duas linhas 760 × 56, a 2ª 0,7 s depois | dois disparos: o 2º re-mira (pode carregar enquanto o 1º sai) |
| `sky-beam` | linha de borda a borda (2 × raio) × 60 que sai da borda | o Aerodactyl na borda, o feixe cruzando a arena inteira |
| `hyper-beam-triple` | 3 linhas 760 × 54 em leque | três bocas/feixes; o vão entre eles é a saída |
| `dragon-rage` | bola que persegue (r 16), dano fixo | chama de dragão azul-laranja; marcar que é dano fixo |
| `twister` | 2 ou 3 zonas r 44 que andam e puxam | redemoinhos (hoje `SK_TWISTER` tingido) |
| `bite` | cone half 0,7 / 120 px no fim da corrida | a mandíbula do Gyarados fechando |
| `hurricane` | círculo r 90 que puxa e persegue a 40 px/s | furacão / nuvem girando que anda |
| `thunder-wave` | anel 24 → 320 com abertura, lentidão | onda elétrica em zigue-zague (`electric_common`) |
| `tail-slam` | meia-lua half 1,2 / 200 px que empurra | a cauda varrendo |
| `aqua-tail-leap` | círculo r 70 do pouso | a sombra do salto; cauda d'água batendo |
| `aqua-tail-splash` | anel 24 → 140 do pouso | o respingo |
| `outrage-1..4` | investidas (pista); a 4ª do Dragonite tem círculo r 60 na ponta | fúria: pista cada vez mais rápida; a onda de impacto no fim |
| `sky-dive` | círculo r 72 que segue o jogador (corpo sumido) | a sombra crescendo, riscos de vento |
| `ancient-power` | 6 bolas que orbitam e saem em espiral | pedras antigas brilhando |
| `rock-slide` | chuva de círculos (`use_gym`) | pedras caindo com sombra |
| `wing-attack` | investida com pista de 96 px | as asas abertas varrendo a faixa |
| `thunder` | 5 círculos r 52 em sequência | raio caindo (hoje `SK_THUNDER` tingido) |
| `draco-meteor` | 10 (14) círculos r 54 escalonados | meteoros com rastro pontilhado e sombra que cresce |
| `extreme-speed` | 4 linhas de borda a borda × 56, uma a cada 0,55 s | o Dragonite como borrão cruzando a arena; ordem das travessias |

Sinais do corpo e estado (ler do `GymMon`, sem nó novo):

- **Recarga** (`recharging()`): Exposto depois de um Hiper-raio, 1,8 a 2,2 s; o do E1v **com fumaça de pixel** (§6).
- **Cambaleio** (`dazed()`): Exposto do fim do Ultraje (1,6 s no Dragonair 2, 2,0 s no Dragonite); o Pokémon confuso
  (estrelas tontas, balanço), diferente da Recarga.
- **Dança do Dragão**: canal (o do E1v) e as divisas `buff_stacks` (1 a 3) como o Fortalecer; dá para trocar por aura de dragão.
- **Sumiço**: `op` = 2 (OP_BLINK). No Hiper-raio Aéreo dura 0,25 s e ele reaparece em `blink_to` (a borda). Na Velocidade
  Extrema dura o golpe todo (~2,5 s) e `blink_to` muda a cada travessia (o fim da última lançada); `rush_lines` conta quantas
  já saíram.
- **Mergulho**: `op` = 1 com o corpo invisível (a sombra é o círculo do golpe).
- **Pista larga** do Ataque de Asa: `_draw_lane` já põe os trilhos a `_dash_w` (48 px).

### 20.8 Suíte inteira

- `tools/run_checks.sh` (suíte inteira): **315 checks, 0 falhas** (322 s); `check_gacha_iv_t9` falhou só em paralelo e passou no
  refazer em série (o mesmo do §17.9). O texto da regra foi encurtado depois; `check_elite_four_lance` rodado de novo à mão: OK.


## 21. Registro da fatia E4v, visual do Lance (2026-12-13)

Método do §17 (o que o dono aprovou no Bruno e que a Agatha seguiu no §19): cada golpe com um desenho reconhecível vindo de
um atlas de motivos, três tempos (aviso, golpe, eco) e o corpo participando. A lógica, os números, os kits, os tempos e as
marcas (`tag`) do E4 (§20) não mudaram.

### 21.1 O que entrou

- **Atlas de motivos** `assets/vfx/elite_lance_motifs.png` (512 × 384, células de 64 × 64, 42 desenhos), gerado por
  `tools/make_elite_lance_motifs.py` (reusa `Cell`, pedras, estrelas, cratera, fumaça e chama do gerador do Bruno e o
  respingo, a gota e o escudo rachado do da Agatha): as duas mandíbulas do Gyarados (a de cima azul, com a crista e o olho;
  a de baixo creme), orbe de energia (2 tamanhos × 2 quadros), chama de dragão com cara (2 quadros), funil de tornado (3
  quadros), nuvem de tempestade, raio grande (2 formas), faísca, ponta da cauda do Dragonair com as pérolas, coroa d'água
  (2 quadros), gota, garras (3 talhos, 2 quadros), Aerodactyl visto de cima (silhueta da sombra em 2 tamanhos e o mergulho
  colorido), pedras (3 tamanhos), pedra com runa, meteoro com cauda de fogo (2 quadros), estrelas de impacto, cratera,
  fumaça (3 quadros), Dragonite voando, folha, pena, chama e escudo rachado. Índice de cor no vermelho; 16 rampas de 5 cores
  em `LA_RAMP`.
- **Folha de sinais do corpo** `assets/vfx/elite_lance_signs.png` (256 × 96, cor de verdade, mesmo script): fumaça (4
  quadros; cinza na Recarga, tingida de azul no sumiço), espiral tonta (2), chama azul da Dança do Dragão (2), asa do
  Aerodactyl (aberta e recolhida), garras (2) e a sombra elíptica em 4 tamanhos.
- **`shaders/elite_lance.gdshaderinc`** (era stub; 20 skins `L_*`). `elite_hazard_lance.gdshader` não mudou. Nada novo em
  `elite_common` (só uso: `e4_spr`, `e4_limb`, `e4_warn`, `e4_rim`, `BC`); o desenho de Bruno, Agatha e Lorelei não foi tocado.
- **`scripts/legend_hazard_art.gd`**: `ELITE_ATLAS[3]`, `LANCE_PAD`/`LANCE_SKY` (folga do quad por skin) e o estágio 3 no
  mesmo ramo das folgas de Bruno e Agatha.
- **`scripts/gym_mon.gd`**: `E4_SKINS[3]` (21 ids → 20 skins), `E4_DRAWN[3]` (eco de 0,45 s, direção dos círculos, poses),
  pose `PO_BEAM` (ergue e incha enquanto a boca carrega; recua e treme durante o feixe), `_pose_of` do Lance (Hiper-raio →
  `PO_BEAM`, cone → `PO_TAIL`, o resto → `PO_LOOM`), `_draw_sky` (sombra de quem voa, asas, garras, nuvens de vento do
  sumiço), Recarga, cambaleio, Dança do Dragão e as garras na ponta da pista do Ultraje. Sem nó novo e sem canvas item
  novo (usa os itens de sinais que já existiam); sem alocação por quadro.
- **Ferramentas** (`tools/capture_gym_moves.gd`): tiras do Lance em `ANIM_AT` (com `<id>@ace` para a versão do ás),
  `WIDE_AT`, os sinais `recarga`, `cambaleio`, `asa` e `sumico` (também para `rush` e para o `blink` com feixe) e
  `--move=<id>` no `--bench` da Liga (mede um golpe só).

### 21.2 Hiper-raio: a assinatura e as cinco formas

Todas: **orbe de energia que carrega na boca** (pequeno, depois grande; faíscas convergem; pisca com a mira travada), aviso
em laranja (o resto do kit avisa em azul: laranja = custa Recarga), clarão de 1 quadro, **núcleo claro cheio**, faixa do
meio em pontilhado, **borda laranja em dentes que correm**, divisas ">" correndo e **faíscas laterais em 4 quadros**. No
eco o núcleo apaga em pontilhado e sobe fumaça ao longo do feixe; o corpo entra em Recarga (§21.4).

| Forma | Pokémon | O que muda |
|---|---|---|
| Reto (`L_BEAM`) | Gyarados | o mais largo; faixa amarela; dentes da borda em dobro |
| Varredura (`L_SWEEP`) | Dragonair | faixa azul; no aviso, setas duplas do lado para onde vai varrer |
| Duplo (`L_TWIN`) | Dragonair 2 | dois fios trançados (branco e rosa) no lugar do núcleo; dois fios de mira no aviso; o 2º feixe carrega enquanto o 1º sai |
| Aéreo (`L_SKY`) | Aerodactyl | sai da borda da arena e cruza tudo; faixa lilás; anéis de vento juntos e virados ao contrário; o corpo paira com a sombra no chão |
| Triplo (`L_TRIPLE`) | Dragonite | três feixes da mesma boca; faixa ouro; faíscas verdes |

### 21.3 Golpe a golpe

| Golpe (skin) | Aviso | Golpe | Eco |
|---|---|---|---|
| Hiper-raio, 5 formas | §21.2 | §21.2 | fumaça ao longo do feixe |
| Fúria do Dragão (`L_RAGE`) | **Chama de dragão** (azul por fora, laranja por dentro, focinho, chifres, olho) parada, rumo pontilhado, **escudo rachado** em cima (dano fixo) | A chama persegue com a cauda em línguas, duas brasas em órbita, o escudo junto e a sombra no chão | Nuvem |
| Tornado (`L_TWISTER`) | **Funil** em fantasma sobre o círculo | Funil cheio em 3 quadros, entulho e folha girando, riscos em espiral no chão | Desmancha em pontilhado |
| Mordida (`L_BITE`) | **Mandíbulas do Gyarados** abertas nas duas bordas do cone (a dobradiça na origem), tremendo | Fecham num clarão; estrela no meio | Reabrem e somem |
| Furacão (`L_HURRICANE`) | Cristas tracejadas em espiral crescendo do centro | **Tempestade vista de cima**: três braços de nuvem girando em volta do olho, folhas, pena e pedra rodando; anda atrás do jogador | Braços somem em pontilhado |
| Onda de Trovão (`L_TWAVE`) | Faíscas estalando em volta do corpo; duas linhas tracejadas marcam a abertura | Anel de **raio em ziguezague** (dois fios que mudam a cada 2 quadros) e faíscas saltando | — |
| Pancada de Cauda (`L_TAIL`) | **Cauda do Dragonair** (azul, barriga branca, as duas pérolas) erguida numa borda; arco tracejado do sentido | Varre o cone em 4 passos com rastro em arco; o corpo gira | Poeira na borda |
| Cauda Aquática, pouso (`L_AQUA`) | Sombra do salto cresce, gotas giram fechando; o corpo sobe no arco | A cauda d'água bate num clarão; **coroa de água**; gotas em arco | Ondas no chão |
| Cauda Aquática, respingo (`L_SPLASH`) | Círculo fino tracejado até onde chega | **Onda em anel**: crista de espuma recortada, miolo azul pontilhado, gotas saltando à frente | Espuma some |
| Ultraje, investidas (corpo) | Pista com as **garras** na ponta, que engrossam piscando | Corpo com rastro em brasa e as garras rasgando à frente (alternam o lado) | Cambaleio (§21.4) |
| Ultraje, onda final (`L_CLAW`) | Três talhos finos sobre o círculo | Talhos cheios num clarão, estrela, anel de choque, pedras | Talhos escuros no chão |
| Mergulho (`L_DIVE`) | **Sombra do Aerodactyl** de asas abertas (pequena, depois grande), riscos de vento; nos últimos 0,25 s ele desce de cima | Estrela, anel de choque, penas e pedras em arco (o corpo já pousou) | Cratera e poeira |
| Poder Ancestral (`L_ANCIENT`) | **Pedras com runa acesa** flutuando, três faíscas em órbita | Saem em espiral com rastro de brilho e sombra | Poeira |
| Deslize de Pedras (`L_ROCK`) | Pedregulho cai do alto sobre a sombra que cresce | Crava num clarão, racha em pedras que saltam | Cratera e poeira |
| Ataque de Asa (corpo) | **Asas** recolhidas atrás do corpo, que paira (sombra no chão); abrem piscando; trilhos na largura da faixa | Asas abertas à frente do corpo, de trilho a trilho; riscos de vento nas pontas | — |
| Trovão (`L_THUNDER`) | **Nuvem de tempestade** se junta em cima do círculo; fio pontilhado mostra por onde o raio desce | **Raio grande** cai da nuvem (clarão, duas formas), estrela e faíscas | Nuvem desmancha; marca no chão |
| Meteoro do Dragão (`L_METEOR`) | **Meteoro** (rocha roxa em fogo, cauda em línguas) desce em diagonal com rastro pontilhado; sombra cresce | Explode: estrela, chamas em roda, pedras, anel de fogo | Cratera e fumaça |
| Velocidade Extrema (`L_SPEED`) | Divisas ">" correndo no rumo; o **Dragonite** em fantasma na entrada | Cruza a faixa em 3 quadros com imagens residuais pontilhadas, linhas de velocidade e sombra | Poeira ao longo da linha |
| Dança do Dragão (corpo) | Passo de dança (balanço), quatro chamas azuis sobem girando em volta | Cada acúmulo vira uma chama acesa sobre a cabeça (no lugar das divisas) | — |

### 21.4 Sinais do corpo

- **Recarga** (`recharging()`): dessaturado e estrelas do Exposto (§6), mais **fumaça subindo da cabeça** (três nuvens em
  fila) e o corpo **curvado para o lado do disparo, ofegando**.
- **Cambaleio** (`dazed()`): no lugar das estrelas, **duas espirais tontas** girando; o corpo balança de um lado para o outro.
- **Sumiço** (Mergulho, Hiper-raio Aéreo, Velocidade Extrema): nuvem de vento azulada onde ele sumiu e onde reaparece. Na
  Velocidade Extrema o corpo fica sumido o golpe todo; quem se vê é o Dragonite do shader, na linha.
- **No ar**: Ataque de Asa e Hiper-raio Aéreo erguem o corpo 12 px e deixam a sombra elíptica no chão; a Cauda Aquática usa o
  arco e a sombra que já existiam; o que cai ou voa no shader (chama, pedras, meteoro, Dragonite) tem sombra.

### 21.5 Desvios e decisões

- **Rampas fora da paleta de 5 cores do §6** (como Bruno e Agatha): azul e creme do Gyarados, Dragonair, água, Aerodactyl,
  Dragonite, pedra, tempestade. Contorno, cor, fogo, núcleo e céu são os do §6.
- **Clarão do feixe**: 1 quadro com o miolo branco cheio e o resto em xadrez, do tamanho do feixe. É a maior área clara da
  Liga (760 × 64 px por 1/12 s); depois dele só o núcleo fino é cheio.
- **Asas do Ataque de Asa à frente do corpo na corrida**: atrás do sprite a asa de cima sumia (o sprite é alto); abertas à
  frente as duas aparecem em qualquer rumo. Vão de trilho a trilho (48 px de cada lado, a faixa que fere).
- **Recarga com estrelas e fumaça** (o §6 diz "o mesmo, com fumaça"); o cambaleio troca as estrelas por espirais para os
  dois não se confundirem.
- **Orbe na origem do feixe** (14 px acima dos pés), não na cabeça do sprite: é de onde o feixe sai de verdade.
- **Dança do Dragão**: os acúmulos do Lance são chamas, não as divisas "^" (que continuam no Fortalecer do Bruno).
- **Problemas de lógica achados**: nenhum. Observações: a Mordida avisa pelo tempo da corrida inteira (as mandíbulas ficam
  abertas no destino desde o começo); o `check_elite_four_lance` passou sem mudança com o eco ligado (pior caso da luta
  natural 14 → 17 perigos, por causa do eco; teto 48).

### 21.6 Números

Dano por segundo: nada mudou (kits e `elite_dps.py` intocados).

Desempenho (`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s
tools/capture_gym_moves.gd -- --league=3 --bench=1`, Δ = visíveis − escondidos, 2 rodadas intercaladas com o Bruno). **O
driver da NVIDIA continua sem subir: tudo na Intel integrada (Mesa RPL-P), com Chrome e outro aplicativo usando a GPU.**

| Pokémon | E4, skin provisória (§20.4) | E4v r1 / r2 | `_draw` médio | perigos máx |
|---|---|---|---|---|
| Gyarados | +0,04 / +0,11 | +1,71 / +2,73 ms | 126–128 µs | 5 |
| Dragonair | +0,15 / +0,20 | +0,27 / −0,62 ms | 78–103 µs | 5 |
| Dragonair 2 | −0,43 / +0,07 | +0,10 / −1,09 ms | 91–99 µs | 7 |
| Aerodactyl | +0,49 / +0,09 | +0,28 / +0,95 ms | 108–125 µs | 14 |
| Dragonite | −1,22 / +1,08 | +0,99 / +0,99 ms | 103–126 µs | 23 |
| (controle) Onix / Hitmonchan / Hitmonlee / Onix 2 / Machamp | | +0,84 / +0,48 / +0,66 / +0,67 / +1,28 e (r2) … / … / +0,69 / **+4,16** / +1,57 ms | 88–156 µs | 6–18 |

- O Gyarados destoou; medido golpe a golpe (`--move=`): Tornado −0,26, Furacão −0,39, Fúria do Dragão −0,32 e Hiper-raio
  +2,62 ms. O Hiper-raio sozinho, mais seis vezes: +3,15, −1,48, −0,61, +1,54, −1,40, +0,17 ms (o quadro com os perigos
  escondidos variou de 5,8 a 10,1 ms entre execuções). Não há sinal acima do ruído, mas também não há prova.
- **A meta de +0,6 ms não foi verificada**: o controle passa dela e varia até 3,5 ms entre rodadas. **Falta medir na RTX 3050.**
- Saídas cedo no shader: anel só na coroa do raio atual (Onda de Trovão, respingo); o que cai do alto (raio, pedra,
  meteoro, tornado) só na coluna em cima do círculo; feixe fora de 16 px da borda; a corda da Velocidade Extrema fora das
  pontas; todo motivo sai na caixa de 46 pixels antes do `texelFetch`.
- Nós: nenhum novo. Canvas items: nenhum novo. Draw calls: a família elite continua um lote (uma textura no material);
  sinais do corpo: 1 comando por sinal (pior caso: 4 chamas + 3 acúmulos na Dança). O bench não lança investida, salto,
  mergulho nem sumiço: Mordida, Ultraje, Ataque de Asa, Mergulho, Cauda Aquática e Hiper-raio Aéreo ficam fora do pior caso
  medido. `stress_horde.tscn` não foi rodado (horda não tocada).

### 21.7 Verificação

- Capturas olhadas uma a uma (`--resolution 1280x720`), em `docs/elite-four-moves/`: `lance.png` (folha: aviso e golpe),
  `lance-animacao.png` (21 golpes × 6 quadros em sequência), `lance-tela.png` (tela inteira: Tornado, Furacão, Onda de
  Trovão, Hiper-raio em Varredura, Aéreo e Triplo, Trovão, Meteoro, Velocidade Extrema), `lance-sinais.png` (Exposto,
  Recarga, cambaleio, canal com chamas, salto, pista, asas, sumiço), `lance-duelo.png` e `lance-duelo-1x.png` (duelo real da
  4ª câmara, com o `PmdSprite` e o chão azul do terraço) e `lance-cartao.png`.
- Checks: ver §21.9.

### 21.8 O que não pôde ser verificado

- **Desempenho na RTX 3050** (§21.6).
- **Animação em movimento**: só quadros parados. Ninguém jogou.
- **Duelo real**: os quadros saíram de Tornado, Fúria do Dragão, Onda de Trovão, Pancada de Cauda, Cauda Aquática, Dança do
  Dragão, Poder Ancestral, Deslize de Pedras, Ataque de Asa, Trovão e Hiper-raio Triplo. Os outros (Mordida, Furacão,
  Mergulho, Hiper-raio Aéreo, Ultraje, Meteoro, Velocidade Extrema, as outras formas do Hiper-raio) só foram vistos na
  ferramenta, com `Sprite2D` simples, raio do corpo 16 e chão de Pewter. As poses (`set_pose`/`set_tilt` do `PmdSprite`) da
  Recarga, do cambaleio e do coice do feixe não foram vistas no duelo real.
- O evento da câmara (Ira dos Céus) também desenha faixas amarelas com ziguezague; ao lado dele o Hiper-raio se separa pela
  borda laranja e pelo orbe, mas isso depende do olho do dono.
- Desenhos mais fracos: no Gyarados a fumaça da Recarga e as estrelas ficam altas (o quadro do sprite tem folga em cima da
  cabeça); as asas do Ataque de Asa são vistas de cima sobre um sprite de frente; o Dragonite da Velocidade Extrema lê-se
  como "bicho voando", não necessariamente Dragonite; a sombra do Mergulho no chão azul-escuro do terraço contrasta menos
  que no chão claro das capturas; a nuvem do Trovão é escura sobre o chão escuro (o raio é que marca).
- Som: nenhum som novo.

### 21.9 Checks

- Os cinco checks da Liga (`check_elite_four`, `_lorelei`, `_bruno`, `_agatha`, `_lance`) rodados à mão com a saída lida
  (sem `SCRIPT ERROR`, última linha "OK").
- `tools/run_checks.sh elite_four legend gym_moves gym_k boss_true`: 29 verdes (101 s).
- Suíte inteira: `tools/run_checks.sh`, **315 checks, 0 falhas** (327 s); `check_gacha_iv_t9` falhou só em paralelo e passou no
  refazer em série (o mesmo do §17.9 e do §20.8). Rodada depois da última mudança de código.
