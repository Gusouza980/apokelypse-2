# Plano: golpes Psíquicos e de Veneno

- Data: 2026-11-30
- Estado: **concluída** em 2026-12-01 (T5). Ver a seção 8.
- Pedido original (dono): "Próxima fatia". O dono escolheu:
  - **Golpes de outros tipos**: mecânica do web e visual novo, no estilo aprovado (seção 8 de
    `2026-11-30-golpes-eletrico-normal.md`), para tipos que ainda caem no projétil genérico. Os tipos
    são escolhidos pelos Pokémon do elenco e propostos aqui.
  - **As pendências rápidas** (seed na Erupção e variáveis sem uso) entram como primeiro passo.

## Resultado visível ao jogador

- **Psíquico:**
  - Psyduck e Slowpoke começam a partida com Confusão. Ela passa a funcionar como no web: onda que
    persegue ondulando e deixa o inimigo **confuso**.
  - Inimigo confuso anda torto. Com muita confusão, entra em **Desvarío**: anda a esmo e solta um
    estalo que fere quem estiver perto.
  - Golpes psíquicos fazem mais dano em quem está confuso.
- **Veneno:**
  - Os Bulbasaur recebem cartas de Veneno. Envenenar vira um estado de verdade, que fere ao longo do
    tempo e acumula.
  - Há poças, espinhos no chão, ácido que corrói e golpes que caçam envenenados.
- **Visual:** os 19 golpes de ataque desses dois tipos ganham animação própria, em pixel art
  animado.
- **Pendências:**
  - a Erupção fica reproduzível (sorteio com seed);
  - saem duas variáveis sem uso.

## Escolha dos tipos

- O gacha dá qualquer Pokémon da geração, então todos os tipos aparecem.
- O critério foi o que mais aparece desde o início:

| tipo | motivo | golpes de ataque |
| --- | --- | --- |
| **Psíquico** | Psyduck e Slowpoke, iniciais, começam com Confusão; 96 Pokémon do pokedex | 11 |
| **Veneno** | a linha do Bulbasaur (Planta/Veneno) recebe cartas de Veneno; 78 Pokémon | 8 |

- Próximos candidatos: Voador (103 Pokémon; Charizard e Rowlet), Lutador (evoluções de Torchic,
  Chimchar, Tepig e Chespin) e Terra (linhas de Mudkip e Turtwig).

## Fora de escopo

- **Buffs** (Meditação, Poder Cósmico, Armadura Ácida, Enrolar), como nas fatias anteriores.
- **Regras das evoluções** (Psíquico em espiral, Bola de Névoa que implode, Veneno X que voa etc.):
  usam a mecânica base com os números evoluídos.
- **Estados de tipo dos golpes já portados**: encharcado (Água), dreno (Planta), paralisia leve
  (Elétrico) etc. Ver Q2.
- **Cooperativo** (`ghost`, `G.Coop.status`) e o medidor de dano.
- **Fator de área do jogador** em `melee`, `beam`, `jet` e `dash`: ainda espera decisão (Q4).

Regras: `CLAUDE.md` 1.2 e 1.4 (estados novos da horda em arrays tipados, sem alocar), 1.5, 1.6, 2.2
e 3 (seed). Visual sem copiar o web, por pedido do dono.

## 1. O que existe hoje

- **Estados na horda:** só queimadura (`burn_stacks`, `burn_left`) e paralisia (`stun`). Nos nós
  (`wild_enemy`), o mesmo.
- **Kinds sem sistema** que estes tipos usam: `boomerang`, `shove`, `meteor` (fora do Fogo), `mine`,
  `trail`, `pulse` e `orbit` (fora do Giro de Fogo). Hoje caem no projétil genérico
  (`generic_move.gd`).
- **Golpes que já usam um sistema** (`ShotSystem` ou `AreaSystem`), mas sem as regras do tipo:

| golpe | kind | campos próprios ignorados hoje |
| --- | --- | --- |
| Confusão | projectile | `weave` (ondula), `homing` 1,2, `conf` |
| Psicorraio | beam | `focus` (mira o mais confuso), `conf` |
| Psíquico | nova | `homing`, `reap` 2 |
| Bola de Névoa | homing | `mist` (névoa no chão, 3 de dano, raio 40, 2 s), `slow` 0,3 |
| Psicocolisão | chain | `carry` (a cadeia passa a confusão) |
| Teletransporte | dash | `blink`, `invuln` 0,35, `echo` 0,9, `echoPull` 90 |
| Sala Invertida | vortex | `mindZone` (zona que freia 40% e segura a confusão), `holdConf` |
| Lama Tóxica | projectile | `poison` 1, `splat` 3 gotas, `splatK` 0,35 |
| Ferrão Venenoso | projectile | `poison` 1, `seekClean` (mira quem não está envenenado) |
| Spray Ácido | bounce | `poison` 1, `corrode` 4 (Corroído: veneno ×1,5) |
| Venenochoque | homing | `poison` 1, `venom` 1,35 (×1,35 contra envenenados) |
| Corte Venenoso | melee | `poison` 1, `rapid` 2 (dois cortes a 0,08 s, em X), `critVsPoison` |

- **Golpes que ainda caem no genérico:**
  - Psíquico: Corte Psíquico (`boomerang`), Extrassensorial (`shove`), Visão do Futuro (`meteor`),
    Poder Armazenado (`orbit`);
  - Veneno: Tóxico (`trail`), Espinhos Tóxicos (`mine`), Onda de Lama (`pulse`).

## 2. Regras do web (a confirmar linha a linha no T1–T4)

**Veneno** (`js/entities/enemy.js` 28–32, 395 e 624–646):
- Acumula até 8. Cada aplicação renova 4 s.
- Fere a cada 0,6 s:
  `(vida máx. × 0,004 × acúmulos + 0,8 × acúmulos × (1 + nível × 0,04)) × multiplicadores`.
- Gravemente envenenado (`badPoison`) dá +10% por ponto; Corroído dá ×1,5. Juntos, no máximo ×2,5.
- Chefe: cada tique é no máximo 0,25% da vida.

**Confusão** (`js/data/type-status.js` 13–14, 43, 103–111, 177–179 e 235–247):
- Acumula até 6 e dura 3,5 s. Cada golpe põe `conf` acúmulos (padrão 1; 0 não põe).
- **Ressonância:** dano psíquico × `(1 + 0,04 × k × acúmulos)`, com `k` = `mindK` (2 em golpes
  pesados).
- **Colheita** (`reap: n`): o golpe gasta até n acúmulos, com +12% de dano por acúmulo gasto.
- **Andar torto:** a cada 0,35 s, desvia `±(0,25 + 0,08 × acúmulos)` rad.
- **Desvarío** (`combat-psychic.js` 158): ao chegar a 6 acúmulos, o inimigo anda a esmo por 2 s
  (direção sorteada a cada 0,3 s) e solta um estalo.
  - O estalo fere quem está a até 44 px a cada 0,6 s, com metade do dano que causou o Desvarío
    (mínimo 4).
  - No máximo 4 inimigos em Desvarío por jogador; carência de 5 s.
  - Chefe e elite levam um estalo só e não perdem o rumo; carência de 6 s.
  - O relógio da confusão para durante o Desvarío.

**Kinds novos** (`js/systems/combat.js`; ler no T2): `boomerang` (vai até `radius` e volta), `shove`
(empurra em volta), `meteor` (marca, cai depois de `fall`, área), `mine` (fica no chão e dispara ao
ser pisado), `trail` (poças ao andar), `pulse` (anel que se abre) e `orbit` (orbes em volta do
jogador).

## 3. Decisões técnicas

- **Estados em arrays tipados** na horda: `poison`, `poison_left`, `poison_tick`, `bad_poison`,
  `corrode_left`, `conf`, `conf_left`, `conf_step`, `conf_ang` e `desv_left`.
  - Mesmos campos nos nós (`wild_enemy`).
  - `Combat` ganha `poison()`, `confuse()`, `poison_stacks()`, `conf_stacks()` e afins, como já tem
    para a queimadura.
- **Andar torto:** o laço da horda gira a direção de passo pelo ângulo da confusão, sem alocar.
- **Ressonância e colheita:** ficam no ponto em que o golpe fere (`Combat.hurt` com o golpe), num
  lugar só para todos os sistemas.
- **Aleatoriedade:** o andar torto e o Desvarío usam `Rng.combat` (seed), não `randf()`.
- **Kinds novos** no sistema que couber:
  - `boomerang` → `ShotSystem` (tiro que volta);
  - `shove`, `pulse`, `meteor` → `AreaSystem` (instantâneos ou que duram);
  - `mine`, `trail` → `AreaSystem`, com poças e minas em arrays de capacidade fixa;
  - `orbit` genérico → `AreaSystem` (orbes em volta do jogador). O Giro de Fogo continua no nó dele.
- **Visual no estilo aprovado:** pixel art animado; marcas no chão (névoa, poças, espinhos); luz
  rosa e roxa; partículas em lote. Um shader por tipo (`fx_psychic`, `fx_poison`) e visuais de tiro
  novos no `shot_blob`.
- **Medir como no T2 da fatia anterior:** alternar referência e caso na mesma sessão, e comparar a
  diferença.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T0 | Pendências | Erupção com `Rng.combat`; sai `SPIN_CD` e `_down_t`; checks |
| T1 | Estados | veneno (com Gravemente envenenado e Corroído) e confusão (Ressonância, Colheita, andar torto, Desvarío) na horda e nos nós; check com os números do web; medição antes e depois (o laço da horda muda) |
| T2 | Kinds novos | `boomerang`, `shove`, `pulse`, `meteor`, `mine`, `trail`, `orbit`; check |
| T3 | Psíquico | regras próprias dos 11 golpes e visual; capturas; medição com o Slowpoke |
| T4 | Veneno | regras próprias dos 8 golpes e visual; capturas; medição com o Bulbasaur |
| T5 | Verificação | checks, estresse, capturas, critérios |

## 5. Medição

- `stress_horde` 1000 + fogo, `--fixed-fps 60`, `--disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, na
  tomada, GPU livre.
- Casos:
  - Charmander de referência;
  - Slowpoke (`--dex=79`) com os 11 Psíquicos;
  - Bulbasaur (`--dex=1`) com os 8 de Veneno.
- Antes do T1 (base) e depois de cada passo. Referência e caso alternados na mesma sessão, 3
  rodadas.

## 6. Critérios de aceite

1. Os 19 golpes usam a mecânica e os números do web, conferidos em check. Vale também para veneno,
   confusão, Ressonância, Colheita e Desvarío.
2. Os estados novos ficam em arrays tipados, e o laço da horda não aloca. Toda aleatoriedade usa
   seed.
3. Os 19 golpes têm visual próprio no estilo aprovado, em capturas.
4. A Erupção é reproduzível (mesma seed, mesmas rochas).
5. As linhas do Slowpoke e do Bulbasaur (Veneno) ficam no custo da sua base, e a referência não fica
   mais cara pelo laço da horda. Mortes iguais entre execuções. Os checks passam.

## 7. Perguntas abertas para o dono

- **Q1 — Tipos:** começar por Psíquico e Veneno, como o plano propõe? Ou outra dupla, como Voador e
  Lutador?
- **Q2 — Estados dos tipos já portados:** no web, todo golpe aplica o estado do seu tipo ao acertar
  (Água encharca, Planta drena, Elétrico paralisa de leve, Gelo esfria…). O port não tem nenhum
  desses. Proposta: nesta fatia, montar a base de estados com veneno e confusão, e depois fazer uma
  fatia própria "Estados de tipo" para Água, Planta e Elétrico.
- **Q3 — Escopo:** é a fatia mais pesada até aqui (2 estados, 7 kinds, 19 golpes). Se preferir,
  divido em duas: Psíquico primeiro, Veneno depois.
- **Q4 — Fator de área** em `melee`, `beam`, `jet` e `dash` (achado da fatia Golpes Elétrico e
  Normal): aplicar agora no T0, como no web? Isso aumenta o alcance desses golpes quando o jogador
  pega o upgrade de área.

Respostas assumidas (o dono aprovou sem responder): **Q1** Psíquico e Veneno; **Q2** montar a base de
estados com veneno e confusão agora e deixar os outros tipos para uma fatia "Estados de tipo";
**Q3** fatia inteira, sem dividir; **Q4** o fator de área continua esperando decisão (não entra no T0).

## 8. Registro

### T0 — pendências (2026-11-30) ✅

**Sorteios de gameplay sem seed** (`CLAUDE.md` 3):
- Procurei `randf`, `randi` e `randf_range` globais nos scripts e achei três lugares de gameplay:
  - Erupção, rochas sem alvo (`fire_cast.gd` `_erupt`): agora `Rng.combat`;
  - Fogo-fátuo, ângulo em que o fantasma nasce (`fire_cast.gd` `_wisp`): agora `Rng.combat`;
  - Fenda (`rift_system.gd`): a chance de abrir, o lugar e o lendário sorteado usam um stream novo,
    `Rng.rift`, para não mudar a sequência dos outros.
- Os outros usos são só visuais e ficaram como estão: partículas da fenda em `rift_portal.gd` e a
  cinemática de evolução em `evolve_cine.gd`.

**Código sem uso:** saíram `SPIN_CD` e `_down_t` do `charmander.gd`.

**Check novo** `tools/check_seed_t0.gd`:
- a Erupção sem inimigos, com a mesma seed, sorteia as mesmas 4 rochas;
- com outra seed, rochas diferentes;
- o stream da fenda se reproduz com a mesma seed.

**Checks:** 49 de 49 passam (48 + o novo).

**Efeito na medição:** o Fogo-fátuo agora consome `Rng.combat`. As mortes do caso de Fogo podem
mudar em relação à fatia anterior. A base desta fatia é medida no começo do T1.

### T1 — estados (2026-12-01) ✅

**Números em `data/balance.json`, seção `status`** (lidos pelo `Balance`), com a origem no web em
`_src`:
- veneno: teto 8, 4 s, tique 0,6 s, `0,004 × vida + 0,8 × (1 + nível × 0,04)` por acúmulo, Gravemente
  envenenado +10% por ponto (até 8), Corroído ×1,5, juntos até ×2,5, chefe no máximo 0,25% da vida por
  tique;
- confusão: teto 6, 3,5 s, andar torto a cada 0,35 s com ±(0,25 + 0,08 × acúmulos) rad,
  Ressonância +0,04 × k por acúmulo, Colheita +12% por acúmulo gasto;
- Desvarío: 2 s, direção sorteada a cada 0,3 s, estalo a cada 0,6 s em 44 px com 50% do golpe
  (mínimo 4), no máximo 4 ao mesmo tempo, carência de 5 s (chefe: 6 s, um estalo só).

**Horda (`horde_system.gd`):**
- 14 arrays tipados novos (veneno, tempo, tique, Gravemente envenenado, Corroído, resto de dano,
  confusão, tempo, passo e ângulo do andar torto, Desvarío e seus tempos), com spawn, troca com o
  último e alocação como os outros.
- Bandeira `FLAG_PSYCHIC` por espécie (imune à confusão).
- No tique, depois da queimadura: veneno, Corroído, carência, Desvarío (o relógio da confusão para
  durante ele) e confusão.
- No andar, a direção gira pelo ângulo da confusão. O sorteio usa `Rng.horde`, com seed.
- **Resto de dano:** a horda fere em inteiros e ignora menos de 1. O veneno guarda a fração por
  inimigo (`dot_acc`); sem isso, 1 acúmulo num inimigo fraco (~0,9 por tique) nunca feriria.
- O estalo usa um buffer fixo para os vizinhos. Morrer em Desvarío libera a vaga.

**Nós (`wild_enemy.gd`):** os mesmos estados. Chefe, lendário e chefe final têm teto no tique do
veneno e, no Desvarío, levam um estalo (máx(4, golpe)) e não perdem o rumo.

**`Combat`:**
- `profile(move)` registra, uma vez por lançamento, o perfil do golpe: veneno, Gravemente
  envenenado, Corroído, confusão por golpe, Colheita, `mindK` e se é Psíquico.
- `strike(ref, dmg, nome, perfil)` faz o que o `hit()` do web faz, na mesma ordem: Ressonância e
  Colheita nos Psíquicos, o dano, e depois os estados.
- Ganhou também a API dos estados (`poison`, `confuse` etc.) e a contagem de Desvarío.
- **`ShotSystem` e `AreaSystem`** registram o perfil no lançamento e ferem com `strike`. Com isso,
  todo golpe já portado aplica o estado do seu tipo, se tiver: Confusão, Psicorraio, Lama Tóxica,
  Spray Ácido etc.

**Check novo** `tools/check_status_t1.gd`, 8 casos:

| caso | esperado (web) | resultado |
| --- | --- | --- |
| veneno 3 por 1,3 s | 3 tiques de 14,496 = 43 (com o resto) | ok |
| teto e duração | 10 → 8; zerado depois de 4,2 s | ok |
| Gravemente envenenado 3 + Corroído | 1º tique 18,84 → 18 | ok |
| confusão | 5 acúmulos; Psíquico imune; zera depois de 3,6 s | ok |
| Ressonância e Colheita | 100 com 3 de confusão: 112 (k 1), 124 (k 2), 138 (Colheita 2); depois, confusão 4 e 2 | ok |
| Desvarío | 2 s, estalo de 20 no vizinho (que ganha 1 de confusão), no máximo 4 | ok |
| andar torto | o confuso sai da linha reta; o livre não | ok |
| chefe (nó) | Desvarío vira estalo de 30 nele mesmo, carência 6 s; veneno 8 no máximo 250 por tique | ok |

**Checks:** 50 de 50.

**Medição** (na tomada, GPU `0x1`, alternando na mesma sessão; Slowpoke com os 11 Psíquicos e
Bulbasaur com os 8 de Veneno):

| caso | base: média / nós / mortes | T1: média / nós / mortes |
| --- | --- | --- |
| referência | 10,14–10,36 / 970 / 7351 | 9,59–9,65 / 970 / 7351 |
| Slowpoke, Psíquicos | 10,36–10,76 / 822 / 4842 | 10,97–11,23 / 1183 / 7898 |
| Bulbasaur, Veneno | 10,78–11,13 / 1159 / 9554 | 9,99–10,18 / 1102 / 8883 |

- **Referência:** nós e mortes iguais à base. O laço novo da horda não custa nada que se meça (a
  sessão do T1 estava mais rápida que a da base).
- **Veneno:** a diferença para a referência caiu de 0,75 para ~0,5 ms.
- **Psíquico:** a diferença subiu de 0,28 para ~1,45 ms. Investiguei na mesma sessão:
  - **sem confusão** (teto 0): 9,93–10,08 ms, com **822 nós e 4842 mortes, iguais à base**. O código
    novo não custa nada que se meça; o que custa é o efeito da confusão no jogo;
  - **sem Desvarío**: 10,73 ms, com 1320 nós e 5770 mortes. O Desvarío custa ~0,3–0,4 ms (estalos que
    ferem vizinhos, mais mortes e números de dano);
  - **mais nós:** com a confusão, ficam vivos uns 500 nós a mais. São tiros do projétil genérico (um
    nó por tiro) dos 4 Psíquicos cujo kind ainda não tem sistema: Corte Psíquico (`boomerang`),
    Extrassensorial (`shove`), Visão do Futuro (`meteor`) e Poder Armazenado (`orbit`). Com os
    inimigos andando tortos, esses tiros erram mais e vivem mais.
- **O que fazer:**
  - o T2 leva esses kinds para os sistemas em lote, e aí a linha Psíquica é medida de novo;
  - a base desta linha mediu golpes que não funcionavam (sem confusão, sem Desvarío). No T5, o
    critério 5 vai comparar a linha completa com essa base e explicar a diferença que vier do jogo
    novo (mais mortes), separada do custo do código.

### T2 — kinds novos (2026-12-01) ✅

**Regras do web portadas** (`js/systems/combat.js` e `js/entities/projectile.js`):

| kind | sistema | regra |
| --- | --- | --- |
| `boomerang` | `ShotSystem` | n lâminas abertas em `spread × min(n, 3)`. Ida de `radius ÷ speed` s, vira (zera os acertos: pode acertar os mesmos na volta), volta 1,1× mais rápido amortecendo para o jogador (taxa 7) e some a 8 px do corpo. Perfura sem limite; vida de ida × 4 + 1,5 s |
| `shove` | `AreaSystem` | fere todos a até `radius` × área e empurra para fora; chefe não é empurrado |
| `pulse` | `AreaSystem` | anel que segue o jogador e abre até `radius` em 0,62 s (`pulseGrow`); cada um leva um acerto |
| `meteor` | `AreaSystem` | n meteoros sobre inimigos sorteados a até 340 px (±8 / ±6 px), ou num lugar sorteado em volta; caem `fall` s depois (0,5 s padrão), 0,09 s após o anterior |
| `mine` | `AreaSystem` | no jogador (uma) ou espalhadas a 18–46 px; armam em 0,35 s; disparam com um inimigo a 14 px + corpo; ao acabar sem disparar, estouram com 50%; no máximo 4 + 2n por golpe |
| `trail` | `AreaSystem` | poça no jogador; parado, não põe outra em cima da última enquanto ela tem menos de 1 s; fere na hora e a cada 0,5 s; no máximo 18 por golpe (Veneno: 30) |
| `orbit` | `AreaSystem` | orbes em volta do jogador a `radius`, girando a `speed` rad/s, com raio de acerto `size`; o mesmo alvo de novo só depois de máx(0,12; cd). Uma entrada por golpe, renovada a cada lançamento; some se o golpe sair da bolsa |

**Desvios:**
- **Empurrão do `shove`:** o port não tem empurrão amortecido. Aplica de uma vez o deslocamento
  total, `knock ÷ ln(1/0,0015)` (240 → 36,9 px), como no afastamento do Hiper-raio.
- **Pulso:** o web guarda um `Set` de atingidos. Aqui acerta quem está na faixa entre a frente
  anterior e a atual. Um inimigo que ande para dentro da parte já varrida não leva o acerto.
- **Sorteios** (meteoro, mina) usam `Rng.combat`, com seed.
- **Fogo:** golpes de Fogo com estes kinds (Giro de Fogo, Roda de Fogo, Onda de Calor, Erupção)
  continuam nos nós próprios do Fogo. Os kinds novos valem para os outros tipos.

**Outras mudanças:**
- A capacidade de entradas que duram no `AreaSystem` subiu de 32 para 128.
- Marcas provisórias no `_draw` (anel do pulso, sombra do meteoro, mina, poça, orbes) até o visual
  do T3/T4.
- O roteamento do jogador (`SHOT_KINDS` e `AREA_KINDS`) ganhou os 7 kinds. Golpes desses kinds
  deixam o projétil genérico, que cria um nó por tiro.

**Check novo** `tools/check_kinds_t2.gd`, 10 casos:
- bumerangue acerta os dois alvos na ida e na volta (20 e 20) e some ao voltar;
- empurrão fere e afasta 36,9 px;
- pulso acerta cada um uma vez;
- meteoro não cai antes de 0,5 s e cai depois;
- mina pisada dá 100%;
- mina que acaba dá 50%;
- poça fere 3 vezes em 1,1 s e não duplica no mesmo lugar;
- órbita acerta e some sem novo lançamento.
- O alvo de treino da clareira foi tirado do check, porque o meteoro também o sorteia (como o
  Relâmpago na fatia anterior).
- Um erro meu no check: eu esperava que a mina a 24 px não disparasse. O gatilho do web inclui o
  corpo do inimigo (`queryCircle`: 14 + 14 = 28 px). O código estava certo; o alvo do caso foi para
  30 px.

**Checks:** 51 de 51.

**Medição** (alternando na mesma sessão):

| caso | base | T1 | T2 |
| --- | --- | --- | --- |
| referência | 10,14–10,36 | 9,59–9,65 | 9,52–9,76 |
| Slowpoke, Psíquicos (diferença) | 0,28 | ~1,45 | **~0,15** |
| Slowpoke: nós / mortes | 822 / 4842 | 1183 / 7898 | 908 / 5917 |
| Bulbasaur, Veneno (diferença) | 0,75 | ~0,50 | ~0,73 |

- A linha Psíquica voltou para baixo do custo da base. O custo do T1 vinha mesmo dos tiros
  genéricos (um nó por tiro) dos 4 kinds sem sistema.
- As mortes do Psíquico mudaram de novo: os golpes de bumerangue, empurrão, meteoro e órbita agora
  seguem as regras do web.
- Nós e mortes iguais nas 3 execuções de cada caso, sem erros.

### T3 — Psíquico (2026-12-01) ✅ (com uma pendência levada ao T4)

**Regras do web portadas** (`js/systems/combat-psychic.js`, `js/entities/projectile.js`):

| golpe | campo | regra |
| --- | --- | --- |
| Confusão | `weave` | o tiro se curva 2,6 rad/s e troca de lado a cada 0,35 s (a 1ª troca em 0,175 s) |
| Psicorraio | `focus` | mira no mais confuso a até ±1,05 rad da mira e a até `radius` + 20 px (empate: o mais perto); sem confuso, a mira não muda |
| Psicocorte | `backMul`, `reapBack` | na volta: dano × 1,3, Colheita 3 e não põe confusão |
| Extrassensorial | `equalize` | com 2 ou mais atingidos vivos, quem está abaixo da média arredondada da confusão sobe até ela |
| Bola de Névoa | `mist` | no 1º acerto deixa uma névoa (raio 40 × área, 2 s): dano da bola × `mistDmg` ÷ `dmg`, em 0,25 s e depois a cada 0,5 s; só confunde quem tem menos de 4; até 6 névoas |
| Psicocolisão | `carry` | começa no mais confuso a até 280 px; cada salto passa a confusão do anterior menos 1 |
| Visão do Futuro | `future` | marca os n mais confusos a até 340 px (+1 de confusão) e cai `fall` s depois onde cada um vai estar (anda até o jogador por `predict` s, até 240 px/s, com a lentidão; parede → onde está); sem alvo, cai à frente; a queda não põe confusão; 0,25 s entre quedas |
| Teletransporte | `blink` | salta `radius` × área na direção em que anda (parado: para longe do grupo a até 220 px), tentando desvios de 0, ±0,6, ±1,2 e ±2 rad; invulnerável 0,35 s; eco no ponto de saída que, em 0,9 s, puxa 80% da distância (chefe 20%, mín. 8 px) e fere todos a até `echoPull` |
| Sala Invertida | `mindZone` | zona no grupo mais denso a até 220 px (centro dos vizinhos); a cada 0,4 s fere, segura o relógio da confusão 0,6 s e freia (`slow`, 0,8 s); nos tiques ímpares põe +1 em quem tem menos de `holdConf`; até 3 zonas; não puxa |
| Poder Guardado | — | sem buffs no port, os acúmulos são 0: funciona como `orbit` base |

**Desvios:**
- **Variantes de perfil:** cada golpe Psíquico ganha dois perfis derivados, sem confusão e com 1
  (`id#c0`, `id#c1`). A névoa, a queda do Futuro e a Sala usam esses perfis em vez de montar o golpe
  no acerto. Ressonância, Colheita e `mindK` continuam valendo.
- **Desenho da Psicocolisão:** a cadeia elétrica (`_strike`) continua para o Choque do Trovão e o
  Hex. A Psicocolisão tem fita própria.

**Visual novo** (pedido do dono: pixel art animado, sem copiar o web):
- `shaders/fx_psychic.gdshader` com a paleta própria `psychic_common.gdshaderinc` (rosa-violeta com
  brilho ciano, contorno escuro, células de 2 px). 11 efeitos:
  - névoa que gira e ferve na borda;
  - Sala Invertida: piso em xadrez que gira ao contrário, borda tracejada e pulso a cada 0,4 s;
  - eco: anéis que se fecham e implodem;
  - olho do Futuro: abre, olha em volta e pisca;
  - queda do Futuro: coluna de luz que desce e anel de impacto;
  - Psicorraio: fitas trançadas rosa e ciano com anéis correndo;
  - elo da Psicocolisão com pulso;
  - estalo em estrela (Desvarío e acertos);
  - onda dupla do Extrassensorial;
  - tontura: três brilhos girando sobre cada confuso;
  - fenda do Teletransporte.
- Camadas novas no FireFx: Psíquico no ar (14) e no chão (15), mais a tontura (16). A tontura tem
  camada própria porque pode haver centenas, e uma camada cheia descarta o efeito mais antigo.
- Tiros no `shot_blob`: onda de confusão (13), orbe com espiral e brilhos (Psíquico, 14), lâmina
  crescente com eco (Psicocorte, 15) e bola de bruma com tufos (Bola de Névoa, 16).
- Luz `LIGHT_PSYCHIC` no `fx_glow`. Motas rosa, tremor de câmera na queda e no eco, rastro do corpo
  no Teletransporte e salto na Sala.
- A tontura é renovada a cada 12 tiques por inimigo, escalonada como a estática da paralisia.
- Capturas: `docs/plans/golpes-psiquico-capturas.png`.

**Defeito antigo corrigido:** no `shot_blob.gdshader` havia um ramo vazio duplicado
(`else if (look > 10.5) {} else if (look > 10.5)`). Ele deixava a Hipervoz (visuais 11 e 12)
invisível.

**Pendência levada ao T4:** os orbes do Poder Guardado ainda são a marca provisória do `_draw`
(kind `orbit`). O visual entra no T4 junto com `mine`, `trail` e `patch`, que são os kinds do
Veneno. Calma Mental e Poder Cósmico são `buff` e seguem fora da fatia.

**Check novo** `tools/check_psychic_t3.gd`, 9 casos: onda, foco, volta do Psicocorte, igualar,
névoa, cadeia, Futuro, Teletransporte com eco e Sala. O dano de cada acerto na horda é truncado
(`HordeSystem.hurt`: `int`, mín. 1), e as contas do check consideram isso.

**Checks:** 52 de 52.

**Medição** (alternando na mesma sessão; na tomada, GPU em P0, sem limitação):

| caso | r1 | r2 | r3 |
| --- | --- | --- | --- |
| referência | 10,11 | 9,90 | 9,75 |
| Slowpoke, 11 Psíquicos | 9,81 | 9,79 | 9,38 |

- Diferença média do Slowpoke: **−0,26 ms** (o T2 tinha ~+0,15).
- Nós e mortes: referência 973 / 7351 (3 nós a mais que antes: as camadas novas do FireFx);
  Slowpoke 871 / 3487. Iguais nas 3 execuções, sem erros.
- As mortes do Slowpoke caíram de 5917 para 3487 porque Teletransporte e Sala Invertida seguem
  agora o web: o Teletransporte não fere no caminho e afasta o jogador, e a Sala não puxa. Com menos
  mortes, a carga ficou mais leve. A diferença negativa não prova que o visual sai de graça; prova
  só que a linha cabe na base.

### T4 — Veneno (2026-12-01) ✅

**Regras do web portadas** (`js/systems/combat-poison.js`, `js/systems/combat.js`):

| golpe | campo | regra |
| --- | --- | --- |
| Lama Tóxica | `splat`, `splatK` | no acerto, `splat` gotas em leque de 1,22 rad (±0,05) na direção do voo, a 300 px/s por 0,2 s, com `splatK` do dano, raio máx(3; 0,55 × o do tiro) e o veneno do golpe; não acertam o mesmo alvo e não respingam |
| Ferrão Venenoso | `seekClean` | cada ferrão mira um inimigo, primeiro os sem veneno (por distância) a até mín(520, alcance); com menos alvos que ferrões, repete; mira manual: respeita a do jogador |
| Tóxico | `badPoison` | a poça põe veneno e +1 de Gravemente envenenado a cada tique (já valia pelo perfil do T1; agora em check) |
| Espinhos Tóxicos | `carpet` | `count` espinhos em leque de 1,1 rad (±0,08) a 70–130 px à frente (y × 0,85; parede: recua de 20 em 20 px); voam 0,25 s, ficam `dur` s e não explodem; a cada 0,1 s ferem e envenenam quem pisa, o mesmo inimigo só a cada 0,8 s; até 12 + 2n por golpe |
| Spray Ácido | `corrode` + `bounce` | o rebote prefere envenenado ainda não Corroído a até 220 px; senão, o mais perto |
| Venenochoque | `venom` | cada esfera caça um envenenado a até 340 px (os mais perto primeiro; repete se faltar); dano × `venom` (1,35) contra quem já estava envenenado antes do acerto |
| Onda de Lama | — | `pulse` com veneno 2 (perfil do T1) |
| Corte Venenoso | `rapid`, `rapidGap`, `side`, `xcut` | 2 cortes, 0,08 s entre eles, cada um deslocado `side` (0,5 rad) para um lado: esquerda, direita; a mira de cada corte é a do jogador naquela hora |

**Desvios:**
- **Crítico:** o port não tem sistema de crítico, então o `critVsPoison` do Corte Venenoso (+15%
  de chance contra envenenado) não entra. Fica para quando o crítico for portado.
- **Evoluções** (`sludgeBomb`, `venomPierce`, `gasCloud`, `spikeJump`, `acidBurst`, `venomBurst`,
  `moat`, `crossFly`) ficam fora, como nas fatias anteriores.
- Armadura Ácida e Enrolar são `buff` e seguem fora da fatia.
- **Fila dos golpes rápidos:** usa a fila de pendentes do `AreaSystem` (`PEND_MELEE`); o dano e o
  passo vão no `Vector2` da posição, e o slot no parâmetro.

**Visual novo** (pixel art animado; paleta própria `poison_common.gdshaderinc`, lodo roxo e ácido
verde):
- `shaders/fx_poison.gdshader`, 9 efeitos:
  - respingo de bolotas;
  - poça que borbulha (com brilhos de ácido no Tóxico);
  - espinho que voa girando em arco e fica cravado, brilhando, até afundar;
  - corte diagonal que pinga ácido (os dois cortes cruzam em X);
  - anel da Onda de Lama no ritmo do `pulseGrow`;
  - estouro de bolhas (maior contra envenenado);
  - chiado do ácido;
  - bolhas sobre os envenenados (verdes se Corroído; a cada 30 tiques por inimigo, em camada
    própria);
  - anel de orbes do **Poder Guardado**, pendência do T3. O anel segue o jogador e gira no ângulo
    da lógica: o quad vem girado na fase inicial e o shader soma o giro.
- Tiros no `shot_blob`:
  - bolota de lodo (17);
  - ferrão (18);
  - gota de ácido (19);
  - esfera de veneno (20).
- As marcas provisórias do `_draw` saíram para poça e pulso de Veneno e para a órbita Psíquica.
- **Correção:** o UV do quad dos tiros sobe em y, e os desenhos Psíquicos e de Veneno do
  `shot_blob` saíam com a luz embaixo. Os dois ramos agora invertem y. Os visuais antigos de Água e
  Planta não foram revistos.
- Capturas: `docs/plans/golpes-veneno-capturas.png`.

**Check novo** `tools/check_poison_t4.gd`, 7 casos:
- respingo;
- ferrão que procura os limpos;
- Venenochoque ×1,35 (o tique do veneno é descontado com um gêmeo envenenado);
- rebote do ácido no envenenado não Corroído;
- espinho que fere duas vezes sem explodir;
- dois cortes alternados;
- Tóxico com Gravemente envenenado.

**Checks:** 53 de 53.

**Medição** (alternando na mesma sessão; na tomada, GPU em P0, sem limitação):

| caso | r1 | r2 | r3 | média | diferença |
| --- | --- | --- | --- | --- | --- |
| referência | 10,31 | 9,84 | 10,04 | 10,06 | — |
| Slowpoke, 11 Psíquicos | 10,03 | 9,68 | 9,43 | 9,71 | −0,35 |
| Bulbasaur, 8 de Veneno | 10,11 | 10,09 | 10,06 | 10,09 | **+0,03** |

- Na base, o Veneno custava +0,75 ms e no T2 +0,73; agora fica no ruído.
- Nós e mortes, iguais nas 3 execuções e sem erros:
  - referência 976 / 7351 (3 nós a mais: as camadas novas do FireFx);
  - Slowpoke 874 / 3487;
  - Bulbasaur 842 / 5944 (T2: 1128 / 9499).
- As mortes do Bulbasaur caíram porque os golpes seguem o web:
  - os espinhos não explodem mais;
  - o Ferrão espalha os tiros pelos limpos em vez de concentrar na mira;
  - o Venenochoque caça envenenados.
- Com menos mortes, a carga é mais leve. A diferença mostra que a linha cabe na base, não que o
  visual não custa nada.

### T5 — verificação (2026-12-01) ✅

**Critérios de aceite (seção 6):**

| # | critério | resultado |
| --- | --- | --- |
| 1 | os 19 golpes com mecânica e números do web, em check | ✅ Os 11 Psíquicos e os 8 de Veneno estão cobertos por `check_status_t1` (veneno, confusão, Ressonância, Colheita, Desvarío), `check_kinds_t2` (os 7 kinds), `check_psychic_t3` (9 regras) e `check_poison_t4` (7 regras). O Psíquico (`nova` com Colheita 2) usa as regras do T1; a Onda de Lama usa o `pulse` do T2 com o veneno do perfil; o Poder Guardado usa o `orbit` do T2. **Exceção:** `critVsPoison` do Corte Venenoso (o port não tem crítico) |
| 2 | estados em arrays tipados; laço da horda sem alocação; aleatoriedade com seed | ✅ Os estados estão em `Packed*Array` na horda e em campos tipados nos nós. O laço só chama `Fx.spawn` com valores (tontura e bolhas, escalonadas). A busca por `randf`/`randi` fora do `Rng` no código mexido não achou nada. Buffers do Ferrão e do Venenochoque são reutilizados e montados no lançamento, não por tiro |
| 3 | os 19 golpes com visual próprio no estilo aprovado, em capturas | ✅ `golpes-psiquico-capturas.png` e `golpes-veneno-capturas.png`. A Confusão usa o tiro 13, o Psíquico o 14, e cada um dos outros tem efeito próprio (T3/T4) |
| 4 | Erupção reproduzível | ✅ `check_seed_t0` (T0) |
| 5 | Slowpoke e Bulbasaur no custo da base; referência sem ficar mais cara; mortes iguais; checks passam | ✅ Medição do T4: Slowpoke −0,35 ms e Bulbasaur +0,03 ms contra a referência na mesma sessão (base: +0,28 e +0,75). A referência vai de 9,84 a 10,31, na faixa das sessões anteriores (9,5–10,4). Nós e mortes são iguais nas 3 execuções de cada caso, sem erros. **53 checks de 53** |

**Resultado visível ao jogador (seção de abertura), conferido nos dados:**
- **Golpe inicial:** Psyduck (54) e Slowpoke (79) começam com Confusão (`data/starters.json`).
- **Cartas:** o Bulbasaur é Planta/Veneno, e as cartas de Veneno entram no sorteio pelo tipo
  (`level_offer._pool`).
- **Erupção e variáveis sem uso:** resolvidas no T0.

**O que não foi verificado:**
- Partida jogada à mão: o dono ainda não abriu o jogo com essas mudanças. Comportamento e visual
  foram vistos só em checks, capturas e na cena de estresse.
- As capturas mostram os efeitos em poucos quadros. Animação contínua (ritmo da névoa, da sala, das
  bolhas) não foi vista em movimento.
- Os visuais de Água e Planta no `shot_blob` podem ter a mesma inversão de y corrigida no T4 para
  Psíquico e Veneno. Não foram revistos.

**Pendências para o dono:**
- **Q4** (fator de área em `melee`, `beam`, `jet` e `dash`) segue sem resposta.
- **Fora desta fatia:** o sistema de crítico (para o `critVsPoison`), as evoluções dos golpes e os
  buffs (Calma Mental, Poder Cósmico, Armadura Ácida, Enrolar).
- **Próxima fatia sugerida no plano:** "Estados de tipo" para Água, Planta e Elétrico (Q2).
