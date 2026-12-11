# Mapas interativos: o chão de cada fase com mecânica própria (2026-12-11)

## Pedido original

A ideia do jogo é que cada mapa tenha mecânicas e interações únicas, para cada fase ser uma experiência nova. Jogando o
Ginásio de Fuchsia, o dono viu várias poças de veneno que não fazem nada. Ele pediu:

1. **Poças de veneno que envenenam de verdade** quem pisa nelas.
2. **Partes de água que deixam lentos os Pokémon que não são do tipo Água nem Voador.**
3. **Uma análise dos mapas criados e do que cada um entrega**, para os elementos ficarem mais interativos e trazerem mais
   mecânicas.

## Resultado visível ao jogador

- **Fuchsia**: pisar numa poça de lodo roxo ou no pântano envenena (estado **Envenenado**: o sprite fica arroxeado, sobem
  bolhas roxas de 1 px de arte, um ícone de gota roxa aparece sobre a cabeça e "ENVENENADO" sobe por 1,8 s). O veneno fere
  a cada 0,5 s e dura 3 s depois de sair. Pokémon de Veneno e de Aço não sentem. Os selvagens também se envenenam (o
  indicador roxo de veneno da horda, que já existia). O pântano ainda deixa lento (×0,45).
- **Água**: em todo mapa, quem não é de Água nem Voador anda mais devagar na água (jogador ×0,6, selvagem ×0,55), com
  círculos d'água e gotas no pé, o ícone de onda sobre a cabeça e "LENTO NA ÁGUA" ao entrar. Quem é Voador ou tem Levitação não sente o chão.
- **Uma mecânica por ginásio** (e nos outros locais), todas com ícone, partículas e o nome ao pisar:
  Pewter (matacões atrasam), Cerulean (Água nada mais rápido na piscina; poças freiam), Vermilion (tanque elétrico dá
  choque), Celadon (azaleia cura), Fuchsia (lodo e pântano envenenam), Saffron (espelho d'água confunde os selvagens),
  Cinnabar (lava queima), Viridian (terra fofa atola), Floresta de Viridian (teias prendem), Torre Pokémon (névoa: Fantasma
  passa), Caverna Cerúlea (o rio arrasta para leste).
- **Mapa regional**: a ficha de cada local ganha a linha **Mapa: …** dizendo o que o chão faz.

## Fora de escopo

Mapas regionais e mapa-múndi (arte e estrutura), arenas dos líderes (já têm mecânica própria e o chão de lá não muda),
balanceamento por bot, peças novas de decoração, quebra/estado persistente de peças (caixotes que quebram, válvulas que
abrem) e efeitos para chefes, elites e lendários em nó (eles só sentem a lentidão e a correnteza do líquido, que ficam no
`WildEnemy.free_step`).

## Contexto do jogo web (arquivos e números)

- `js/world/world.js:471-478` (LIQ), efeito do líquido por tipo do bioma:
  `water {slow 0.6, immune water}`, `swamp {slow 0.45, immune water}`,
  `lava {dmg 0.06, flat 5, every 0.5, immune fire}`, `poison {dmg 0.035, flat 3, every 0.5, immune poison, steel}`,
  `spark {dmg 0.045, flat 4, every 0.7, immune electric, ground}`, `ice {slide, immune ice}`.
- `js/entities/player.js:682-695`: no líquido que fere, a cada `every` s, `hurt(max(flat, maxHp × dmg × 0,5))`; no que
  freia, a velocidade × slow. `levitate` não sente.
- `js/entities/enemy.js:670-682`: inimigo que não voa (e não é lendário) no líquido que fere leva `6 + maxHp × 0,04` a cada
  `every` s; no que freia anda ×0,55 (×0,45 se slow < 0,5).
- `js/world/world.js:492-497`: no web o líquido que fere é parede no caminho dos inimigos. Aqui o flow field já trata
  líquido como bloqueado (`flow_field.gd _blocked`), mas quem tem linha livre atravessa: os selvagens caem na lava e no
  pântano quando vêm reto atrás do jogador (é a escolha de atrair a horda pelo perigo).

## Análise dos mapas (antes desta fatia)

Os 13 locais de Kanto e a run avulsa usam o mesmo mapa infinito (`world_gen.gd`: chão, muro, líquido e árvore por hash),
com o visual do local (`site_themes.json`: `terrain.style` no `terrain.gdshader`, que desenha o líquido de cada local de um
jeito em `water()`) e as peças de decoração de `scenery_deco.gd` (MultiMesh, sem colisão). Antes desta fatia:

- **Líquido** (`WorldGen.LIQUID`): um tile só, andável por todos. Os selvagens já andavam ×0,55 nele (água para todos,
  plano 2026-12-11-correcoes-2), o jogador andava normal. Não existe "água funda" no mapa de andar: muro é `WALL`, o líquido
  é sempre atravessável; o flow field desvia dele, mas quem vê o jogador vem reto. Então "tratar só a que se pode pisar" é
  todo o líquido.
- **Peças**: só decoração (desenho e balanço no shader); nenhuma faz nada.
- **Mecânicas que já existiam por local**: eventos (`hive` Colmeia na Floresta, `moon_dance` no Monte Lua, `heist` Assalto
  no Esconderijo, `marowak` na Torre), Meowth ladrão e emboscadas da Equipe Rocket (Esconderijo), escuridão do Monte Lua,
  fantasmas que só aparecem perto (Torre), clima (`weather.json`) e as arenas dos líderes (`arena_*.gd`). Nada disso olha o
  chão do mapa aberto.

| Local | Líquido (desenho) | Peças de chão | O que faziam | Implementado nesta fatia | Proposto (próximos passos) |
|---|---|---|---|---|---|
| Run avulsa | lago | capim, flores, juncos, pedrinhas | nada; selvagem ×0,55 na água | água: jogador ×0,6, Água/Voador imunes | — |
| Floresta de Viridian | lago | tronco, moita, cogumelo que brilha, **teia** | nada | **teia**: quem não é Inseto ×0,5 (jogador e selvagem, 0,6 s depois de sair); água freia | cogumelo que brilha solta esporos (sono curto nos selvagens); moita esconde o jogador da mira dos atiradores |
| Ginásio de Pewter | lago | pedras, **matacão**, matinho de fresta | nada | **matacão**: ×0,7 para quem não é Pedra/Terra/Aço/Voador (jogador e selvagem) | matacão como cobertura que segura tiros (precisa entrar na grade de tiro) e racha com golpe de Lutador/Água |
| Ginásio de Cerulean | **piscina** | palmeira, boia, **poça** | nada | **piscina**: freia quem não é Água/Voador e Água nada ×1,25 (jogador e selvagem); **poças** freiam (×0,6/×0,55) | boia: pisar dá um empurrão (impulso de velocidade curto) |
| Ginásio de Vermilion | **tanque de resfriamento** (faíscas) | gerador, poste, rolo de cabo, placa | nada | **tanque**: choque `spark` do web (jogador max(4, 2,25% vida)/0,7 s; selvagem 6 + 4%/0,7 s), Elétrico/Terra imunes | gerador que, de tempos em tempos, solta um anel de choque (Paralisia nos selvagens; o jogador Elétrico recarrega) |
| Ginásio de Celadon | lago de carpas | lanterna, **azaleia**, bambu, íris | nada | **azaleia**: cura o jogador (3% da vida/s); lago freia | lanterna de pedra acesa: área sem Confusão/Sono; bambu esconde do tiro |
| Ginásio de Fuchsia | **pântano tóxico** | barril, **poça de lodo**, estandarte, espinheiro | nada | **lodo e pântano envenenam** (jogador e selvagem, Veneno/Aço imunes); pântano freia ×0,45 | barril que vaza ao ser atingido e vira poça nova; espinheiro fere quem passa (Planta imune) |
| Ginásio de Saffron | **espelho d'água** | poste, hidrante, banco, cone | nada | **espelho**: confunde os selvagens que entram (até 2 acúmulos; Psíquico/Sombrio imunes) e freia | hidrante que estoura e molha (Encharcado) os selvagens perto; banco: parado nele, recupera vida |
| Ginásio de Cinnabar | **lava** | fumarola, rocha de magma, toco, entulho | nada | **lava**: queima `lava` do web (jogador max(5, 3% vida)/0,5 s; selvagem 6 + 4%/0,5 s), Fogo imune | fumarola que entra em erupção em ritmo (aviso de vapor, depois Queimadura em área) |
| Ginásio de Viridian | cava alagada | **terra escavada**, canos, cavalete, caixote Rocket | nada | **terra fofa**: atola (Ancorado até 3) os selvagens e freia o jogador ×0,65, Terra/Voador imunes; cava freia | caixote Rocket que se quebra e solta um item (precisa estado por peça e redesenho da janela) |
| Monte Lua | lago subterrâneo | cristal, cogumelo azul, estalagmite, pedra da lua | luzes na escuridão | água freia | pedra da lua: parado perto, Fada ganha força; cristal que reflete tiros |
| Esconderijo Rocket | poço de rejeito sob **grade** | painel, giroflex, rack, válvula | nada | a grade é chão: sem lentidão (decisão) | válvula que solta gás (Veneno) em ritmo; painel que, tocado, apaga o alarme por um tempo |
| Torre Pokémon | **poço de névoa** | lápide, velas, incensário, coroa | nada | **névoa**: freia, mas Fantasma/Água/Voador passam | incensário: afasta os fantasmas da horda (área de medo); velas que, apagadas, chamam Marowak |
| Caverna Cerúlea | **rio subterrâneo** (corre para leste) | agulha de cristal, pedra que flutua, nascente, monólito | nada | **correnteza**: arrasta 46 px/s para leste quem não está no ar (jogador e selvagem) e freia quem não é Água/Voador | nascente cura; monólito psíquico: parado perto, recarga mais rápida |

## Decisões (o dono pode querer rever)

1. **Os selvagens também sentem o chão** (veneno, lava, choque, confusão, terra fofa, teia, matacão, correnteza). Motivo: o
   pedido fala de "algo que afeta os inimigos também" e isso cria escolha (atrair a horda pelo pântano ou pela lava). O
   desenho de veneno/confusão da horda já existia. Chefes, elites e lendários (nós) não: só a lentidão/correnteza do líquido.
2. **Imunes ao lodo**: Veneno e **Aço** (como o `poison` do web). Imunes à água: **Água e Voador** (pedido do dono; o web só
   tinha Água); quem está no ar (tipo Voador ou habilidade Levitação, bloco `airborne` de `map_mechanics.json`) não sente nenhum chão. Decisão do dono (2026-12-11): o sprite flutuar (`hovers.json`, ex.: Abra) não dá imunidade; só vale para passar por cima de muro e árvore.
3. **Envenenado do jogador é um estado novo** (o web só feria enquanto estava dentro): fere max(3, 1,75% da vida) a cada
   0,5 s (os números do `poison` do web) e **dura 3 s depois de sair** (número novo). Usa o `hurt_area` (não cria a proteção
   de quem apanhou; respeita a proteção que já existe). Nos selvagens: +1 acúmulo de veneno da horda por checagem, até 3.
4. **Pântano de Fuchsia** = lentidão do `swamp` do web (×0,45) **e** o veneno do lodo. É área grande: pode pesar. Alternativa
   simples: tirar o bloco `poison` de `toxic_swamp` em `data/map_mechanics.json`.
5. **Espelho de Saffron confunde só os selvagens**; o jogador só fica lento (confundir o jogador inverteria os controles).
6. **Grade do Esconderijo não freia** (o líquido de lá é desenhado sob uma grade de metal).
7. **Lava e choque no jogador**: `pct` já é o `dmg × 0,5` do web (lava 3%, choque 2,25%).
8. **Correnteza** 46 px/s (número novo; o jogador anda 126): dá para subir o rio, devagar.

## Como foi feito (técnico)

- `data/map_mechanics.json`: tipos de chão (`kinds`) com `slow`, `swim`, `poison`, `burn`, `confuse`, `root`, `heal`, `push`,
  `foot` (pegada da peça em px de arte) e `look` (partículas); por local (`sites`): `liquid`, `props` (célula de
  `SceneryDeco` → tipo) e `text` (linha do mapa regional).
- `scripts/map_fx.gd` (`MapFx`, estático): lê o JSON uma vez por run e monta arrays tipados por código; imunidades viram
  máscara de bits de tipo. **Grade do chão** na janela do ClearingMap (128 × 80 tiles, endereçamento toroidal igual ao dele):
  um int por tile = código << 16 | máscara 4 × 4 de células de 8 px. O ClearingMap carimba o líquido (`_stamp_ground`) e a
  pegada elíptica de cada peça ligada (`_stamp_deco`) quando o pedaço entra na janela; a vaga nova é zerada
  (`clear_slot`). Consulta = uma leitura de array (`code_at`); nada de nó, Area2D ou laço pelas poças.
- `scripts/map_mechanics.gd` (nó filho do ClearingMap, só quando o local tem efeito): jogador a cada tique; **horda
  escalonada** (cada inimigo a cada 8 tiques, consulta da grade em linha, zero alocação) e só se o local tem efeito na horda
  (`foe_any`; a run avulsa não roda o laço).
- `scripts/wild_enemy.gd`: o `free_step` (já por inimigo por tique) passa a usar o líquido do local: fator, imunidade por
  máscara de tipos, nado e correnteza (`liquid_*`, configurados pelo MapFx). Sem máscara, vale o comportamento antigo.
- `scripts/horde_system.gd`: `species_tmask` (tipos da espécie em bits, montado uma vez no elenco).
- `scripts/charmander.gd`: `ground_k`/`ground_t` (velocidade do chão), estado Envenenado do chão (`map_poison`), `types_now()`.
- `scripts/map_status_view.gd`: ícone 5 × 5 px de arte sobre a cabeça, nome ao pisar, tinta roxa no envenenado e partículas
  de 1 px de arte (bolhas, gotas, círculos d'água, brasas, faíscas, motas, poeira).
- `scripts/region_map_ui.gd`: linha "Mapa" na ficha do local.
- `scripts/stress_horde.gd`: `--map_fx=0` desliga as mecânicas (medir com e sem) e a linha STRESS ganha `mapfx_us`.

## Passos

1. Ler o web (LIQ, player, enemy) e o mapa (WorldGen, SceneryDeco, ClearingMap, free_step). ✔
2. `map_mechanics.json` + `MapFx` (grade e tabelas). ✔
3. Carimbo no ClearingMap; `free_step` com o líquido do local; `species_tmask`. ✔
4. `MapMechanics` (jogador e horda) e estado do jogador. ✔
5. Indicadores (`MapStatusView`) e a linha do mapa regional. ✔
6. Checks, estresse e capturas. ✔

## Critérios de aceite

- [x] A poça de lodo envenena um Pokémon que não é de Veneno (Charmander) e não envenena o de Veneno (Ekans) nem o de Aço
  (Magnemite); o veneno dura depois de sair e fere (`check_map_fx_fuchsia`).
- [x] Selvagem sem Veneno parado na poça fica envenenado; o de Veneno não (`check_map_fx_fuchsia`).
- [x] A água deixa lento o jogador de Fogo e não o de Água nem o Voador; os selvagens de Fogo andam ×0,55 e os de
  Água/Voador ×1 (pela máscara de tipos da horda), e na horda de verdade o de Fogo anda menos (`check_map_fx_water`).
- [x] Cada mecânica extra confere velocidade, vida, correnteza e o estado da horda, com espécie que sente e imune
  (`check_map_fx_sites`, 13 casos).
- [x] Consulta por grade; tipos da horda em máscara no carregamento; números em `data/map_mechanics.json`; sem RNG novo de
  jogo (as partículas usam RNG próprio só visual).
- [x] Medido com `stress_horde.tscn --fixed-fps 60` (abaixo).
- [x] Capturas em `docs/map-mechanics/`.
- [ ] Jogado à mão e equilíbrio pelo bot: **não feito** nesta fatia.

## Medições

`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, `--count=1000 --horde=1 --fire=1 --duration=10`,
1280×720, RTX 3050 Laptop. "Sem" = `--map_fx=0` (mesmo binário, mecânicas desligadas; a água volta a só frear a horda), rodado
alternado com o "com". Os ms do quadro desta máquina variaram muito nesta sessão (22 a 59 ms de média no mesmo caso, sem
mudança de código), então o número que vale é o custo medido do próprio sistema (`mapfx_us`, µs por tique de física):

| Caso | mapfx_us (µs/tique) | phys (ms) com / sem | nós com / sem | mortes com / sem |
|---|---|---|---|---|
| Run avulsa (só o jogador; a horda não tem laço) | 14,2 / 18,3 | 17,7 · 18,9 / 17,2 · 16,7 | 1729 / 1727 | 2712 / 2712 |
| Ginásio de Fuchsia (lodo e pântano; laço da horda escalonado) | 70,4 / 61,0 / 63,0 / 61,2 / 64,1 | 15,5 a 16,7 / 15,4 a 23,0 | 1427 / 1478 | 3229 / 3599 |

- Custo: ≤ 0,07 ms por tique com 1000 selvagens (0,4% do orçamento de 16,7 ms); +2 nós (MapMechanics e MapStatusView).
- Antes desta fatia (mesma máquina, código antigo, primeira rodada da sessão): avulsa avg 32,9/33,0 ms, phys 16,4/16,8;
  Fuchsia avg 32,6/32,5 ms, phys 15,2/15,2 — o mesmo patamar do "com".
- Em Fuchsia a horda muda de comportamento (pântano a ×0,45 e veneno), então mortes e nós diferem do "sem"; com as
  mecânicas ligadas, 5 de 6 rodadas deram 3229 mortes / 1427 nós e uma deu 3708 / 1562 com os mesmos 389 selvagens
  atingidos pelo chão (a divergência não vem do laço do chão; não investigado).

## Capturas

`docs/map-mechanics/` (geradas por `tools/shot_map_fx.gd`, em janela; cada uma com o quadro inteiro e um `-zoom` ×3 em volta
do jogador): `fuchsia-lodo-envenenado` (ícone de gota, tinta roxa, "ENVENENADO"), `fuchsia-pantano`, `agua-lento` (círculos
d'água, ícone de onda, "LENTO NA ÁGUA"), `cerulean-piscina-nado` (Squirtle, seta para cima, "NADANDO MAIS RÁPIDO"),
`cinnabar-lava`, `celadon-azaleia`, `cerulean-cave-correnteza`.

## Notas

- Mudança de comportamento antigo: a lentidão do líquido no `free_step` agora não vale dentro do disco do ClearingMap
  (fenda, arena do Mewtwo), onde o terreno de baixo está escondido.
- Checks: `tools/check_map_fx_fuchsia.gd`, `tools/check_map_fx_water.gd`, `tools/check_map_fx_sites.gd` (no `FIXED` do
  `run_checks.sh`, rodam com `--fixed-fps 60`).

## Revisão do dono (2026-12-11)
- **Imunidade ao chão**: só quem está no ar (tipo Voador ou habilidade Levitação, `airborne` em `map_mechanics.json`). O
  sprite flutuar (`hovers.json`, ex.: Abra) não dá mais imunidade; vale só para passar por cima de muro e árvore.
- **Selvagens não sentem o chão** (`wild_feel_ground: false`): a horda ficava fraca. Água, poças, pântano, lava, choque,
  espelho, terra fofa, teia, matacão e correnteza só afetam o Pokémon do jogador; nos selvagens, só as armadilhas
  (`trap.gd`). Isso também tira a lentidão na água dos selvagens que vinha do web (`enemy.js:677`). Os textos "Mapa:"
  dos locais foram reescritos sem efeito nos selvagens. `true` volta ao comportamento da fatia.

## Musgo roxo de Fuchsia (2026-12-11)

**Pedido do dono**: na clareira do Ginásio de Fuchsia havia muitas poças com cara de veneno; algumas eram só enfeite, e o
jogador achava que ia ser envenenado. Tornar todas veneno deixaria o mapa difícil demais. Decisão: as poças que não são o
líquido de veneno de verdade viram **tapetes de musgo roxo que deixam lento**; o pântano tóxico (`toxic_swamp`, o líquido
do mapa) fica como está (envenena e freia ×0,45).

**O que eram as poças** (duas origens):
1. Manchas de lodo do chão (`shaders/terrain.gdshader`, `swamp_ground`: `sc_fbm(p / 46, 654) > 0,71`, com bolhas que
   estouram): **só desenho**, sem código no `MapFx`. Eram as maiores e as que mais confundiam.
2. Peça de decoração `OOZE` (`scripts/scenery_deco.gd`, chance 0,018 por tile, ×3 na beira do pântano): ligada ao tipo
   `ooze` de `data/map_mechanics.json`, que **envenenava** o jogador.

**O que mudou**:
- `terrain.gdshader`: as manchas de lodo soltas saíram do chão de Fuchsia (o roxo no chão agora é sempre musgo).
- `OOZE` virou `MOSS` (mesmo índice do atlas) e entrou `MOSS_B` (segunda almofada, outros tufos e sem hastes), as duas
  ligadas ao tipo novo `moss` (`sites.fuchsia_gym.props`). O tipo `ooze` saiu do `map_mechanics.json`.
- Colocação (`SceneryDeco._moss`): avulsa (`deco.moss` = 0,006 por tile, ×3 na beira do pântano) ou em **canteiros**
  (`deco.moss_bed` = 0,76: limiar de `fbm(tx/5, ty/5, SEED + 1013)`; no canteiro, almofada com chance 0,7 por tile e
  segunda almofada com 0,45), para o musgo formar tapetes. Nunca nas passarelas de tábua (o campo de terra). Contagem em
  100 × 100 tiles: 475 almofadas (antes: as poças de lodo da decoração e as manchas do shader).
- Desenho (`_paint_moss`): tufos baixos sobrepostos com luz de cima à esquerda, folhinhas em blocos de 2 px, fiapos soltos
  na beira (sem contorno duro), beira de baixo escura, sombra no chão e, no `MOSS`, hastes avermelhadas com a cápsula de
  esporo. Animação no `scenery_deco.gdshader` (`moss_cell`, `moss_cell_b`), sem nó por peça: metade das almofadas
  espelhada, as hastes balançam com o vento e se afastam do jogador, a almofada afunda 1 px de arte quando pisada, uma
  faixa de brilho de vento corre pelo tapete (presa ao mundo, pontilhada) e as cápsulas pulsam, cada uma na sua fase.
- `map_status_view.gd`: no musgo (`look` novo `spore`, `MapFx.LOOK_SPORE`), o ícone de lento fica roxo, o nome "LENTO NO
  MUSGO" aparece ao pisar e sobem esporos roxos do pé (sem tinta de envenenado).
- Texto do local: "O pântano envenena (Veneno e Aço imunes) e deixa lento; o musgo roxo deixa lento (×0,7) quem não é
  Planta nem Voador."

**Números** (`data/map_mechanics.json` `kinds.moss`, novos desta mudança): `slow.k` **0,7** (moderado, igual ao matacão de
Pewter; teia 0,5, água/espelho 0,6), `foe_k` 0,7 (sem efeito: `wild_feel_ground` é false), `hold` 0,2 s, imunes **Planta e
Voador** (Planta anda no mato; quem está no ar já ignora o chão pela regra `airborne`). Sem veneno. Pegada `foot`
[8; 11,2; 7,4; 4,4] (px de arte da célula), a mesma nas duas peças.

**Fora de escopo**: as poças da arena do dojo do Koga (`arena_poison.gd`, peça `ooze` de `gyms.json`), que são do combate do
ginásio e não do chão da clareira; o lodo pintado no barril de veneno (é a peça do barril).

**Verificação**:
- `tools/check_map_fx_fuchsia.gd` reescrito: células `MOSS`/`MOSS_B` ligadas a `moss`; `ooze` não existe mais; Charmander no
  musgo fica com `ground_k` = 0,7 (lido dos dados), conta como efeito e **não** é envenenado; Bulbasaur (Planta) passa sem
  lentidão; o pântano ainda envenena (o veneno dura e fere) e freia ×0,45; Ekans (Veneno) e Magnemite (Aço) não são
  envenenados pelo pântano; selvagens parados no musgo não ficam lentos nem envenenados e o pântano não freia selvagens.
  `check_map_fx_sites.gd` não tem caso de Fuchsia.
- `tools/run_checks.sh map_fx gym_k5d_data gym_k5e_data gym_k5f_data gym_k5g_data cerulean_cave_data site_k6_data`: 9/9 OK.
- Estresse (`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, `--count=1000 --horde=1 --fire=1
  --duration=10 --site=fuchsia_gym`, RTX 3050 Laptop), musgo desligado (`moss` e `moss_bed` = 0) / ligado: avg 27,4 · 27,2 /
  27,8 · 27,6 · 26,6 · 26,6 ms; phys 15,4 · 15,3 / 15,9 · 15,5 · 15,6 · 15,6 ms; nós 1476, draws 102, mortes 3599 nos dois.
  Diferença dentro do ruído (o MultiMesh da decoração já existia; o canteiro custa um fbm por tile de chão na carimbagem
  do pedaço, `stream_max` 0,03 a 0,05 ms). Uma rodada ligada divergiu (1936 nós, 1576 mortes; ms ainda mais baixos, 19,7),
  como a divergência já anotada em "Medições".
- Capturas: `docs/map-mechanics/fuchsia-musgo-lento.png` e `-zoom.png` (canteiro de musgo ao lado do pântano, ícone roxo,
  "LENTO NO MUSGO"), `fuchsia-pantano.png` refeita (`tools/shot_map_fx.gd -- --only=fuchsia`; o caso `moss` procura o trecho
  com mais musgo). As antigas `fuchsia-lodo-envenenado*.png` ficaram na pasta e mostram o comportamento antigo.
- Não verificado: jogado à mão (a animação foi vista só em quadro parado) e equilíbrio pelo bot.
