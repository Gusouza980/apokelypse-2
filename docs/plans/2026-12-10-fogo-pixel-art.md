# Golpes de Fogo em pixel art

## Pedido original

O Fogo foi o primeiro tipo feito: ficou bonito, mas fora do estilo pixel art do jogo (suave, degradês, brilho
contínuo). Refazer a animação de **todos** os golpes de Fogo do jogador (Brasa, Lança-chamas, Giro de Fogo, Onda de
Calor, Fogo-fátuo, Roda de Fogo, Ataque de Chamas, Soco de Fogo, Erupção, Superaquecimento e as regras de evolução que
eles desenham: estrela, língua, cometa, coluna, combustão, ar em chamas, aviso da rocha gigante, Nitro, roda nos pés,
puxão do fantasma) no estilo dos tipos mais novos: grade de arte (1 px de arte = 2 px de mundo, `PX = 2`), paleta curta
e dura, bordas em Bayer, grãos de pixel esparsos, sprites visíveis por baixo. Referência: perigos dos lendários
(`shaders/legend_*.gdshader`, `legend_common.gdshaderinc`) e golpes de ginásio (`shaders/gym_hazard.gdshader`).
Preservar gameplay, números, dados e desempenho; só o desenho. Preferências do dono: pixel art fiel, sem copiar o web,
animação rica (poucos quadros, partículas de pixel).

## Resultado visível ao jogador

- Todos os golpes de Fogo do jogador ficam na grade de arte do mundo: cada "pixel" do fogo é um bloco de 2 × 2 px
  alinhado com o chão e os sprites, em qualquer escala e giro do quad.
- Paleta de 5 tons duros (vermelho-escuro, vermelho, laranja, amarelo, amarelo-claro; a mesma do Moltres em
  `legend_fire.gdshader`) e 5 do fogo-fátuo (violeta-escuro, violeta, azul, ciano, branco-ciano). Troca de tom com
  pontilhado de 1/16 só na divisa, sem degradê.
- Cobertura em Bayer 4 × 4: borda serrilhada, sem alfa liso. A parte fria de cada chama vira pixel solto (vermelho-escuro
  em 1/4 das células, vermelho em 3/4); só o miolo quente é cheio. O chão e os inimigos aparecem entre os pixels.
- Os halos aditivos (brilho contínuo) viraram grãos de 1 pixel de arte que piscam e sobem (`fp_glints`).
- Animação em poses: 12 poses por segundo nas chamas (`fp_time`), explosão em 10 quadros.
- Faíscas e fuligem dos golpes (rastro da Brasa, Lança-chamas, Giro, fantasma) são quadradinhos de 1–2 pixels de arte, sem
  filtro, em mistura normal e com rampa em degraus.
- Sem luzes contínuas (`PointLight2D`) nos golpes: saíram do jato, do Giro, do Superaquecimento, do fantasma e dos
  emissores da Brasa. Os clarões e a luz no chão que ficam são os do `FireFx` (`fx_glow.gdshader`), já em pontilhado.
- Distorção de calor em blocos: desloca a tela em pixels de arte inteiros, em poses, com borda Bayer.
- Aviso da Erupção e da rocha gigante no padrão do aviso dos lendários: contorno escuro de 1 pixel, fio tracejado que
  corre, miolo pontilhado que adensa, rachaduras de 1 pixel que acendem.
- Rocha de lava: 3 tons com contorno escuro e rachaduras em brasa que giram em poses.

## Fora de escopo

- Gameplay, números, dados (`data/*.json`), acertos, recargas: nada muda.
- Corpo/aura de fogo do Charmander, Charizard, Moltres e cenários (`fire_common.gdshaderinc` segue igual: é usado pelo
  Moltres, Articuno, Zapdos, laboratório e outros), `arena_fire.gd`, acampamento.
- `FireVfx.spark_material`/`soot_material`/`particles`/`emitter` (usados pelo Moltres, acampamento e arenas): ficam;
  os golpes passam a usar as versões `px_*` novas.
- Partículas em lote do `FxParticles` (já em pixel art) e as camadas de luz `fx_glow` (já pontilhadas): ficam.
- Modos 5 (golpe interrompido, Tornado de Folhas) e 10 (sombra, também da Semente) do `fx_evo.gdshader`: ficam como eram.
- O passe de tela do estilo HD-2D (bloom e tilt-shift) amacia tudo que é claro, inclusive o fogo novo; é do estilo, não
  do golpe.

## Contexto

Como o Fogo era feito (planos `2026-11-29-vfx-fogo*.md`, `2026-11-30-visual-agua-planta-fogo.md`,
`2026-12-09-fogo-no-sistema-comum.md`): shaders com `fire_fbm` + `fire_ramp` (rampa contínua de temperatura) e
`fire_out` (alfa liso + parte somada como brilho), halos `exp(-d)` somados, `TIME` contínuo; partículas `GPUParticles2D`
com texturas borradas (`spark.png`, `smoke.png`) filtradas e aditivas; `PointLight2D` tremulando em cada vista.

Onde cada golpe é desenhado:

| Golpe / peça | Desenho |
| --- | --- |
| Brasa (bola, cauda) | `fire_ball.gdshader` (lote do `ShotSystem`), rastro em `shot_system.gd` (`_rig_make`) |
| Impacto da Brasa, estrela | `FireFx.FLARE` (`fx_blast`), `E_STAR` (`fx_evo` modo 0) |
| Lança-chamas | `flame_cone.gd` + `flame_jet.gdshader` + `heat_haze.gdshader` |
| Giro de Fogo | `fire_spin.gd` + `fire_orbit.gdshader` + `heat_haze` |
| Onda de Calor, ar em chamas | `FireFx.WAVE` (`fx_shape` modo 0), `E_HAZE` (`fx_evo` modo 8) |
| Fogo-fátuo | `fire_wisp.gd` + `wisp_ghost.gdshader` + `wisp_lure.gdshader` |
| Roda de Fogo, laço | `FireFx.PATCH` (`fx_ground` modo 2), `E_PILLAR` (`fx_evo` 3), `SCORCH`; roda nos pés `fire_body.gd` (`fire_orbit`) |
| Ataque de Chamas, Nitro | `FireFx.STREAK` (`fx_shape` 2), `BLAST`, `FLARE`; aura `fire_body.gd` (`fire_aura.gdshader`) |
| Soco de Fogo, tocha | `FireFx.SLASH` (`fx_shape` 1), `FLARE`, `E_COMET` (`fx_evo` 2), `E_PILLAR`, `BLAST`, `SCORCH` |
| Erupção, rocha gigante | `FireFx.MARK` (`fx_ground` 1), `ROCK` (`fx_rock`), `BLAST`, `SCORCH`, `E_GIANT` (`fx_evo` 9), `E_PILLAR`, `E_COMBUST` |
| Superaquecimento, combustão | `overheat_fx.gd` + `overheat_charge.gdshader` + `flame_jet` + `heat_haze`; `E_TONGUE` (`fx_evo` 1), `E_COMBUST` (4) |

## O que mudou (arquivos)

- **Novo** `shaders/fire_pixel.gdshaderinc`: grade de arte do mundo (`fp_snap`: UV do centro da célula de 2 × 2 px de
  mundo por derivadas, vale para quad girado e escalado, de `Sprite2D` ou de `MultiMesh`), `fp_time` (poses), Bayer 4 × 4,
  paletas, `fp_fire` (no lugar de `fire_out`/`wisp_out`), `fp_grain`/`fp_glints` (grãos no lugar de halo).
- Shaders reescritos sobre ele (mesmas formas, envelopes e tempos; só o desenho): `fire_ball`, `flame_jet`, `fire_orbit`,
  `fire_aura`, `overheat_charge`, `fx_blast`, `fx_ground`, `fx_shape`, `fx_rock`, `fx_evo` (modos de Fogo), `wisp_ghost`,
  `wisp_lure`, `heat_haze`.
- `scripts/fire_vfx.gd`: `px_dot`, `px_ramp`, `px_spark_material`, `px_soot_material`, `px_wisp_spark_ramp`,
  `px_particles` (novos; os antigos ficam para quem não é golpe).
- `scripts/flame_cone.gd`, `fire_spin.gd`, `fire_wisp.gd`, `overheat_fx.gd`, `shot_system.gd` (rastro da Brasa): partículas
  de pixel, sem `PointLight2D`.
- `scripts/area_system.gd` (`_fire_jet`): saiu a faixa de luz `L_STREAK` ao longo do Lança-chamas (uma mancha laranja
  larga de 70 px que ficava por cima do jato inteiro); fica a luz pontilhada pequena no chão da ponta. Só desenho.
- `tools/capture_fire_vfx.gd`: `--style=classic|hd2d` (captura sem gravar o ajuste de quem joga).

## Medições

`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, `--count=1000 --horde=1 --aim=auto`, RTX 3050
Laptop. "Antes" = cópia do projeto com os arquivos de antes desta fatia, rodada alternada com o "depois" no mesmo momento.
A = Brasa, Lança-chamas e Giro; B = A + os outros sete (`--moves=` os nove, `--evo=1`).

| Caso | avg ms | p95 ms | p99 ms | proc | phys | nós | draws | abates | nível |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| A antes 1 / 2 | 11,22 / 11,45 | 18,03 / 18,73 | 22,33 / 22,21 | 12,2 / 12,0 | 15,7 / 16,1 | 2189 | 292 | 8933 | 30 |
| A depois 1 / 2 | 11,43 / 11,43 | 18,45 / 18,71 | 22,80 / 22,43 | 12,2 / 12,9 | 17,1 / 15,9 | 2181 | 293 | 8933 | 30 |
| B antes 1 / 2 | 11,13 / 10,99 | 14,60 / 14,52 | 17,56 / 17,64 | 7,8 / 8,0 | 11,5 / 11,7 | 1611 | 140 | 998 | 10 |
| B depois 1 / 2 | 10,82 / 11,01 | 14,41 / 14,82 | 17,20 / 17,62 | 11,3 / 7,9 | 11,6 / 11,7 | 1596 | 140 | 998 | 10 |

- Sem diferença fora do ruído. Abates e nível iguais (o desenho não mexe no jogo; a rodada é a mesma), nós iguais entre
  as rodadas de cada lado. −8 / −15 nós = as `PointLight2D` que saíram (emissores da Brasa, jato, Giro, fantasma,
  Superaquecimento).
- Os shaders novos fazem um pouco mais de conta por fragmento (derivadas, Bayer), mas descartam o halo `exp` e o
  `fire_out` com brilho; no GPU não apareceu custo.

## Verificação visual

`tools/capture_fire_vfx.gd --style=classic` antes (cópia) e depois, mesmos quadros, normal e evoluído. Imagens em
`docs/fire-pixel/` (em cada folha: linha de cima antes, de baixo depois; nas folhas de 4 linhas: antes, depois, antes
evoluído, depois evoluído; `zoom-*`: esquerda antes, direita depois, 1 pixel de arte = 2 px de tela × ampliação):

- `brasa-jato-giro.png`, `zoom-jato.png`: bola da Brasa com cabeça cheia e cauda em pixels, rastro em quadradinhos;
  jato com miolo amarelo-claro e borda/ponta esfarelando; Giro em cometas de pixel; anel evoluído com borda serrilhada.
- `onda-fatuo-erupcao.png`, `zoom-onda-fatuo.png`, `zoom-fatuo-evoluido.png`, `zoom-erupcao.png`: anel da Onda de Calor,
  fantasma azul em 5 tons com olhos de pixel, puxão em espiral pontilhada e fios de 1 pixel, ar em chamas com
  linguinhas de pixel, aviso da rocha (contorno escuro, fio tracejado, rachaduras), rocha com contorno e cauda em pixels.
- `roda-investida-soco.png`, `zoom-estrela-roda.png`: poças da Roda, rastro da investida, arco do soco, estrela da Brasa
  evoluída e colunas de chamas em pixels.
- `superaquecimento.png`, `superaquecimento-disparo.png`: carga com faíscas de pixel e anel tracejado que fecha; jato.

## Checks

- `tools/run_checks.sh fire vfx`: 1 check (`check_fire_homing`; nenhum check tem "vfx" no nome), 0 falhas.
- `tools/run_checks.sh t3 t4 t6 wisp evol charmander hd2d shot title_t8 moves_t5 moves_t7 area_factor seed_t0`: 71 checks,
  0 falhas.

## Não verificado

- Capturas no estilo HD-2D (o ajuste do dono é HD-2D): o passe de tela (bloom, tilt-shift) amacia os pixels claros de
  tudo; não foi comparado lado a lado. As capturas são no Clássico.
- `sunny-day` e `morning-sun` (apoio, tipo fire nos dados) não usam nenhum dos desenhos acima; não foram mexidos nem
  capturados. O companheiro de Fogo usa as mesmas vistas e shaders do jogador, mas não foi capturado.
- Não houve sessão jogada à mão; só capturas em quadros fixos.
- As luzes pontilhadas compartilhadas (`fx_glow`: `L_GROUND`/`L_FLASH` laranja nos impactos, na Onda de Calor e no
  disparo do Superaquecimento) ficaram: são o padrão dos outros tipos, mas ainda aparecem como uma mancha clara
  pontilhada em volta de alguns golpes. Se o dono quiser menos brilho, é o próximo passo (só reduzir/remover os spawns
  em `fire_type_fx.gd` e `shot_system.gd`).
