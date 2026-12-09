# Fogo no sistema comum de golpes

## Pedido original

Os golpes de Fogo (Brasa, Lança-chamas, Giro de Fogo e os outros sete) foram os primeiros feitos e serviram de teste:
têm lançadores próprios (`charmander.gd` + `ember_shot.gd`, `flame_cone.gd`, `fire_spin.gd`, `fire_cast.gd`,
`fire_wisp.gd`, `overheat_fx.gd`) e **não** passam pelo `MoveCaster` → `ShotSystem`/`AreaSystem` como os golpes de todos
os outros tipos. Consequência conhecida: o Emblema Teleguiado (`Traits.homing`, `ShotSystem._homing_of`) não curva a
Brasa, e nada que atue no `ShotSystem` (pendência de `2026-12-09-traits.md` e `traits-captura.md`) alcança o Fogo.

Decisão do dono: reformular os ataques de Fogo para entrarem no mesmo sistema que os demais. Projéteis vão para o
`ShotSystem`; jato, giro, área e fantasma usam o sistema que os outros tipos já usam para o mesmo formato
(`AreaSystem`), não um caminho exclusivo do Fogo. Migrar por etapas pequenas, com os checks de fogo a cada etapa, e
remover o caminho antigo no fim (sem dois caminhos). Medir estresse antes e depois. Cobrir o ganho com check.

## Resultado visível ao jogador

Nenhuma mudança de números nem de aparência nos dez golpes de Fogo e nas evoluções especiais (estrela da Brasa, calor
do Lança-chamas, anel do Giro, ar em chamas, laço da Roda, Nitro, tocha lançada, rocha gigante, combustão em volta,
fantasma que atrai), **exceto** o que o sistema comum dá a todos os tipos:

- **Emblema Teleguiado** curva as brasas (do Charmander e as do Fogo-fátuo), como os tiros dos outros tipos.
- O que o `Combat.strike` dá a qualquer golpe passa a valer no Fogo: objetos equipados que mexem no crítico, no dano em
  elite e no "ao acertar" (`HeldItems.crit_dmg`, `elite_mul`, `on_hit`) e o bônus de maestria "golpe do tipo em alvo
  com o estado do tipo" (`Mastery.state_hit`: Fogo em quem já queima). Antes o Fogo usava `crit_hurt`, que não os lia.
- O companheiro de Fogo usa as mesmas regras e o mesmo desenho do jogador na Brasa, no Lança-chamas e no Giro (antes
  ia pelo caminho comum com disco genérico, sem crescer, sem estrela, sem calor e sem queimar).

## Fora de escopo

- Balanceamento: nenhum número muda (`data/moves.json` só ganha as duas chaves de regra abaixo).
- Desenho novo: os shaders e o visual dos golpes de Fogo ficam os mesmos; só mudam de dono (de nós próprios para o lote
  do `ShotSystem` e para vistas acionadas pelo `AreaSystem`).
- Diferenças antigas do Godot em relação aos dados que **não** são desta fatia (ficam como estão, para decisão do dono):
  Lança-chamas e Giro de Fogo **não queimam** apesar de `burn: 1` nos dados; o Giro de Fogo **não segura** (`hold: 0.6`).

## Contexto

Referência web: `js/systems/combat-fire.js` (regras de evolução do Fogo), `js/systems/combat.js` (`chargeUp`:1343 —
a recarga conta do lançamento e nada trava durante a carga). Números atuais (`data/moves.json`, `balance.json evo`):

| Golpe | kind | cd | dmg | Código próprio hoje | Sistema comum do formato |
| --- | --- | --- | --- | --- | --- |
| Brasa `ember` | projectile | 0,364 | 32,4 | `charmander._spawn_ember` + `ember_shot.gd` (um nó por brasa, com 2 GPUParticles2D e uma luz) | `ShotSystem` (projectile) |
| Lança-chamas `flamethrower` | jet | 0,735 | 10,8 | `charmander` + `flame_cone.gd` (nó `FlameJet` na cena) | `AreaSystem` JET (Jato de Bolhas, Combate Corpo a Corpo, Furação) |
| Giro de Fogo `fire-spin` | orbit | 0,21 | 32,4 | `charmander` + `fire_spin.gd` (nó `FireSpin` na cena) | `AreaSystem` ORBIT (Rajada, Poder Armazenado) |
| Onda de Calor `heat-wave` | pulse | 0,875 | 25,2 | `fire_cast._ring`, `_haze` | `AreaSystem` PULSE |
| Fogo-fátuo `will-o-wisp` | turret | 2,8 | 25,2 | `fire_cast._wisp` + `fire_wisp.gd` (nó por fantasma) + brasas `ember_shot` | `AreaSystem` turret (fantasmas, boneco) + `ShotSystem` |
| Roda de Fogo `flame-wheel` | trail | 0,196 | 21,6 | `fire_cast` (poças em `Array` de `Dictionary`), `_loop` | `AreaSystem` PATCH (Tóxico, Rancor) |
| Ataque de Chamas `flame-charge` | dash | 0,56 | 39,6 | `fire_cast._dash`, Nitro | `AreaSystem` dash |
| Soco de Fogo `fire-punch` | melee | 0,63 | 64,8 | `fire_cast._punch`, `_torch` (timers), `_throw` | `AreaSystem` melee |
| Erupção `eruption` | meteor | 1,68 | 79,2 | `fire_cast._erupt`, `_giant` | `AreaSystem` METEOR |
| Superaquecimento `overheat` | charge | 2,24 | 108 | `fire_cast` (timer) + `overheat_fx.gd` | `AreaSystem` CHARGE |

Quem lança: `MoveCaster._handled_elsewhere` deixa de fora todo golpe de Fogo do jogador (`fire_special`) e os sete do
`fire_cast.IDS` do companheiro; o jogador tem `FireCast` + `FlameJet` + `FireSpin`, o companheiro um `FireCast`.

`fire_fx.gd` (FireFx, o lote de efeitos curtos de **todos** os tipos) e `fire_vfx.gd` (FireVfx, construtores de material)
não são caminho próprio do Fogo: ficam.

## Como cada golpe entra

- **Brasa** → `ShotSystem`, desenhada numa camada própria do lote (um `MultiMeshInstance2D` com `fire_ball.gdshader`; a
  paleta fogo/fogo-fátuo vai no `INSTANCE_CUSTOM.x` de cada brasa), com rastro de faíscas/fumaça e luz num **conjunto fixo** de
  emissores reaproveitados (`EMBER_RIGS`; brasas além disso voam sem rastro). Regras: dano × (1 + `grow` × mín(1,
  voado/320)), queima 1 ao acertar, estrela de `star` braços na evolução (sem estrela, estouro de `radius`), raio de
  acerto 10 px (o de hoje), leque `spreadTotal` (nova chave: o `spread` é o leque inteiro e sem tremor, como hoje; o
  padrão do `ShotSystem` é `spread` × n com ±0,03).
- **Lança-chamas** → `AreaSystem` JET, ramo de Fogo: tique `rate` × `cd_mul` (hoje), calor da evolução (`heat`,
  `heatMax`, o jato não se apaga enquanto acerta). Vista `flame_cone.gd` só desenha (criada pelo `AreaSystem` como filha
  de quem lança, nome `FlameJet`).
- **Giro de Fogo** → `AreaSystem` ORBIT, ramo de Fogo: um alvo por orbe em 12 px, recarga 0,34 × `cd_mul` por orbe; o
  anel evoluído fere quem cruza (±18 px) com recarga por alvo. Vista `fire_spin.gd` só desenha (`FireSpin`).
- **Onda de Calor** → PULSE (instantânea, como hoje) + zonas HAZE (ar em chamas) no `AreaSystem`.
- **Roda de Fogo** → PATCH (tique 0,35, 35% do dano, queima 1) + caminho do laço no `AreaSystem`; roda nos pés vira vista.
- **Ataque de Chamas** → dash, ramo de Fogo (cápsula, Nitro e combustão); aura do Nitro vira vista.
- **Soco de Fogo** → melee, ramo de Fogo; tochas viram entradas TORCH (no lugar dos `create_timer`), voo THROW.
- **Erupção** → METEOR com a queda de lava; rocha gigante.
- **Superaquecimento** → CHARGE, ramo de Fogo; vista `overheat_fx.gd`. Nova chave `cdAfterCharge` (MoveCaster soma a
  carga à recarga), para manter a frequência de hoje (2,24 + 0,6 s).
- **Fogo-fátuo** → turret, ramo de Fogo: entradas WISP que andam, puxam (`lure`) e disparam brasas pelo `ShotSystem`
  (mesma rajada de hoje: a Brasa do dono × `wisp_ember_mul`). Vista `fire_wisp.gd` só desenha.

## Desvios intencionais (registrados)

1. **Bônus do sistema comum** (Teleguiado, objetos, maestria de estado): ver Resultado visível. É o pedido.
2. **Trava da carga**: o `fire_cast` parava os outros seis golpes dele durante a carga do Superaquecimento (artefato do
   laço único dele; o web não trava). No sistema comum os outros golpes seguem a recarga deles.
3. **Alcance do Lança-chamas**: o `charmander.gd` sobrescrevia a cada quadro o comprimento do jato por 116,6 × área,
   então a melhoria "+30% de alcance" não valia. Agora o jato usa `radius` × área (118, ×1,3 com a melhoria), como o
   texto da melhoria e o web.
5. **Investida para na parede**: o Ataque de Chamas usa o avanço das outras investidas (`_free_len`/`_move_player`);
   antes o `fire_cast` teleportava `radius` px mesmo através de muro.
4. **Geometria fina**: o jato e as brasas acertam a partir do chão (varredura do `ShotSystem`, retângulo do JET), não
   18 px acima (a bola e o jato continuam desenhados na mesma altura). A espera do primeiro disparo da run (Brasa 0,15 s,
   Lança-chamas 0,55 s) fica, posta no `generic_cd` do MoveCaster do jogador.

## Riscos

- Visual: a brasa sai de nó próprio para o lote; conferir em captura (`tools/capture_fire_vfx.gd`).
- Determinismo do estresse: a ordem dos sorteios de `Rng.combat` muda (brasa sem tremor; nada de timers) — as contagens
  de abates mudam entre antes e depois; comparar só ms, nós e chamadas.
- `AreaSystem.CAP` (128) pode encher com poças + tochas + rochas. Não foi preciso subir: no estresse com os dez golpes
  evoluídos nada faltou (entrada recusada só perde aquela poça/tocha).
- Checks que mexem nos internos do `fire_cast` precisam passar a usar o `AreaSystem`/`ShotSystem`.

## Passos

1. Brasa (e rajada do Fogo-fátuo) no `ShotSystem`.
2. Lança-chamas no JET.
3. Giro de Fogo no ORBIT.
4. Onda de Calor, Roda de Fogo.
5. Ataque de Chamas, Soco de Fogo.
6. Erupção, Superaquecimento.
7. Fogo-fátuo.
8. Remover `fire_cast.gd`, `ember_shot.*`, `fire_special`, os nós `FlameJet`/`FireSpin` da cena; checks; Teleguiado.

## Critérios de aceite

- Nenhum golpe de Fogo fora do `MoveCaster`; `fire_cast.gd` e `ember_shot.*` não existem; sem `fire_special`.
- Checks de fogo e de evolução passam (`tools/run_checks.sh fire charmander evol t3 t4 t5 t6 t7 wisp moves`) e a suíte
  inteira passa.
- Novo check: com `Traits.homing` > 0 a brasa curva para o alvo; sem, segue reta.
- Estresse (`stress_horde.tscn --fixed-fps 60`, duas rodadas por caso, nós iguais entre rodadas) não piora.
- Captura do visual de Fogo conferida.

## Registro

### O que mudou (todos os dez golpes migraram; nenhum ficou de fora)

- `MoveCaster` lança todo golpe de Fogo, do jogador e do companheiro (saiu `_handled_elsewhere`; `fire_special` virou
  `is_player`, que só a cura da Bolha usa). `cast_pose` (novo, opcional no host) dá a pose "Shoot" da Brasa e do
  Lança-chamas no Charmander, como antes; a espera inicial (0,15 / 0,55 s) foi para o `generic_cd`.
- `ShotSystem`: brasa (regras, camada de desenho, 24 emissores de rastro reaproveitados, impacto, estrela), chave
  `spreadTotal`. `fire_ball.gdshader`: paleta por instância; o ramo de clarão (não usado desde que o impacto foi para o
  FireFx) saiu.
- `AreaSystem`: `_fire_cast` despacha pulse/turret/trail/dash/melee/meteor/charge do Fogo; ramos de Fogo no JET e no
  ORBIT; entradas novas HAZE, TORCH, THROW, WISP; PATCH/METEOR/CHARGE com o fim de Fogo; Nitro e laço da Roda no
  sistema (por dono). Os acertos usam `Combat.strike` + `Combat.ignite`.
- Vistas só de desenho, filhas de quem lança e criadas no primeiro uso: `flame_cone.gd` (`FlameJet`), `fire_spin.gd`
  (`FireSpin`), `overheat_fx.gd` (`OverheatFx`), `fire_body.gd` (novo: roda nos pés e aura do Nitro, `FireBody`);
  `fire_wisp.gd` (poucas, reaproveitadas pelo AreaSystem). Efeitos curtos em `fire_type_fx.gd` (novo, como `ice_fx.gd`).
- Removidos: `fire_cast.gd`, `ember_shot.gd`/`.tscn`, os nós `FlameJet`/`FireSpin` de `slice_clearing.tscn`, os
  lançadores do `charmander.gd`, `Combat.hit_capsule` (só o `fire_cast` usava). `data/moves.json`: `spreadTotal` na Brasa
  e `cdAfterCharge` no Superaquecimento.
- Checks reescritos para o sistema comum: `check_t3`, `check_t4` (sem mudança), `check_t6`, `check_title_t8`,
  `check_wisp`, `check_moves_t5_evo`, `check_moves_t7_fix`, `check_seed_t0`, `check_moves_t5b_normal`,
  `check_area_factor_t1` (a Brasa acerta a 10 px fixos), `check_horde` (saiu o caso do `hit_capsule`). Novo:
  `tools/check_fire_homing.gd` (sem trait a Brasa segue reta; com `homing:4` curva para o alvo; a rajada do Fogo-fátuo
  também curva).

### Medições (`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, `--count=1000 --horde=1
--aim=auto`, RTX 3050 Laptop)

A primeira rodada "antes" foi feita com a máquina mais calma; depois um editor Godot de outro agente ficou aberto e
tudo subiu ~1,5 ms. Para comparar no mesmo momento, o caminho antigo da Brasa, do Lança-chamas e do Giro foi remontado
numa cópia do projeto (mesmos scripts de antes; `fire_cast` em branco, sem efeito com esses três golpes) e rodado
alternado com o novo. A cópia reproduz os abates do "antes" (8591), o que confirma o caminho antigo.

| Caso | avg ms | p95 ms | proc | phys | nós | abates | nível |
| --- | --- | --- | --- | --- | --- | --- | --- |
| A antes 1 / 2 (máquina calma) | 11,72 / 11,77 | 17,7 / 18,1 | 10,7 | 14,8 | 2104 | 8591 | 30 |
| A antigo (cópia) 1 / 2 | 13,32 / 13,34 | 19,6 / 20,0 | 12,4 | 15,0–16,0 | 2103 | 8591 | 30 |
| A novo 1 / 2 (alternado com a cópia) | 12,86 / 13,52 | 19,1 / 19,9 | 12,4–12,8 | 15,5–16,0 | 2128 | 8797 | 30 |
| A novo sem emissores de rastro (diagnóstico) | 13,16 | 20,0 | 13,0 | 17,2 | 2108 | 8797 | 30 |
| B antes 1 / 2 (`--moves=` os nove + `--evo=1`) | 12,70 / 12,56 | 17,3 / 17,0 | 11,5 | 12,0 | 2321 | 6620 | 28 |
| B novo 1 / 2 | 12,10 / 12,30 | 15,8 / 16,1 | 9,1 | 12,0–12,5 | 1425 | 1248 | 13 |

- **A** (Brasa, Lança-chamas, Giro; jogador parado): sem diferença fora do ruído entre o antigo e o novo no mesmo
  momento. +24 nós = os emissores de rastro da brasa (criados uma vez, reaproveitados) no lugar de 3 nós por brasa
  criados e liberados a cada disparo. Abates 8591 → 8797 (+2,4%): o jato agora vai a 118 px (melhoria de alcance, desvio
  3) e os acertos passam pelo `Combat.strike` (desvio 1).
- **B** não é comparável: o Ataque de Chamas mexe o jogador, e agora ele para nas paredes (desvio 5); a trajetória
  muda, as bombas da horda recolhidas mudam (no "antes" elas fazem a maior parte dos abates) e a run toma outro rumo
  (nível 13 contra 28). Nós iguais entre as rodadas de cada lado (determinístico). Com 5× menos abates o custo por
  quadro não diz nada sobre o Fogo; fica registrado só que roda sem erro, com os dez golpes evoluídos, em 12 ms.
- Conferência de dano por golpe (DamageMeter, 15 s, 600 inimigos, os dez golpes, normal e evoluído): todos ferem
  (incluindo Tocha, Fogo Fátuo e Queimadura).

### Visual

`tools/capture_fire_vfx.gd` no caminho antigo (cópia) e no novo, quadros 30/45/60/90: Brasa (bola, cauda, faíscas e
luz), Lança-chamas e Giro iguais lado a lado. Evoluídos no novo (`--evolved=1 --moves=will-o-wisp,heat-wave,eruption,
fire-punch`): ar em chamas, fantasma, estrela da Brasa, rocha gigante com colunas, conferidos na captura.

### Checks

- Área de Fogo (`run_checks.sh t3 t4 t5 t6 t7 t8 t14 title wisp moves seed area shot horde audio psychic poison
  charmander evol fire ally`): 107 checks, 0 falhas. `check_fire_homing`: ok.
- Suíte inteira (`tools/run_checks.sh`): **258 checks, 0 falhas** (222 s; 1 falhou só sob carga e passou ao refazer em série).

### Não verificado

- Comparação de tempo do caso com os dez golpes (B) com o caminho antigo inteiro (a cópia não tem o `fire_cast` antigo).
- Paridade numérica golpe a golpe entre o antigo e o novo além da Brasa/Lança-chamas/Giro (as regras foram copiadas;
  os checks de evolução e de Erupção conferem os números principais).
