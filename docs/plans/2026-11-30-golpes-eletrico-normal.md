# Plano: golpes Elétricos e Normais

- Data: 2026-11-30
- Pedido original (dono): "Próxima fatia". Entre as opções, o dono escolheu
  **Golpes Elétrico e Normal**: o mesmo trabalho de Água e Planta (mecânica do web e visual
  próprio) para os golpes Elétricos e os Normais, que as cartas oferecem a todo Pokémon.

## Resultado visível ao jogador

- **Elétricos:** jogando com a linha do Pikachu (o Pichu sai no gacha de Johto), os golpes
  Elétricos se comportam e aparecem como no web:
  - Choque do Trovão: faísca rápida que perfura;
  - Descarga: pulso elétrico em volta;
  - Relâmpago: raio que salta de inimigo em inimigo;
  - Onda de Trovão: leque de raios que paralisa;
  - Bola Elétrica: esfera que quica.
- **Normais comuns**, que qualquer Pokémon pode receber nas cartas, ganham a regra própria do web:
  - Investida: combo de três toques;
  - Ataque Rápido: avanço;
  - Pancada: golpe pesado que acumula Revancha;
  - Hipervoz: onda de som que perde força com a distância;
  - Hiper-raio: carrega e escolhe a fileira com mais inimigos, abrindo-os para os lados;
  - Giro Rápido: giros em volta, com corrida mais rápida.
- **Inimigos paralisados** pela Onda de Trovão param no lugar por um instante.
- **Correção do sorteio:** golpes Normais exclusivos de Pokémon Normal (`normalOnly` no web) param
  de aparecer para quem não é Normal.

## Fora de escopo

- **Os 6 golpes `normalOnly`** (Superpresa, Rapidez, Triataque, Explosão, Falso Golpe e
  Retaliação). Têm regras próprias pesadas: alvo mais distante, estado triplo, custo de vida,
  susto. Ficam para uma fatia de Pokémon Normal. Nesta fatia eles só deixam de ser oferecidos a
  quem não é Normal.
- **Substituição** (`turret`, isca que atrai a horda): pede mudar o alvo da IA da horda.
  Fica com os `normalOnly`.
- **Buffs:** Carga, Campo Elétrico, Esquentar, Enrolar, Desejo, Dança das Espadas e Tambor.
- **Lentidão e empurrão gerais** (`slow`, `knock`). Nesta fatia entra só a paralisia, que a Onda
  de Trovão precisa.
- **Evoluções com regra própria:** usam a mecânica base com os números evoluídos, como em Água e
  Planta.

Regras: `CLAUDE.md` 1.2 e 1.4 (estado novo da horda em array tipado, sem alocar), 1.5, 1.6 e 2.2.

## 1. O que existe hoje

**Elétricos** (`data/moves.json`), 5 de ataque:

| golpe | kind |
| --- | --- |
| `thunder-shock` | projectile (480 px/s, perfura 2) |
| `discharge` | aura (70) |
| `thunderbolt` | **chain** (4 saltos, 140 px) |
| `thunder-wave` | **stun** (102, paralisa 1 s) |
| `electro-ball` | bounce (3) |

**Normais comuns** (sem `normalOnly`), 7 de ataque:

| golpe | kind e regra própria |
| --- | --- |
| `tackle` | melee com `combo` 3 |
| `quick-attack` | dash |
| `body-slam` | melee com `grit` (Revancha) |
| `hyper-voice` | nova com `falloff` 0,5 |
| `substitute` | **turret**, fora de escopo |
| `hyper-beam` | charge com `bestLine` e `part` |
| `rapid-spin` | **spin** com `spinSpd` |

**Hoje no port:**
- `chain`, `stun`, `spin` e `turret` caem no `generic_move.gd` (projétil genérico).
- `combo`, `grit`, `falloff`, `bestLine` e `part` são ignorados.
- A horda não tem paralisia.
- O sorteio (`level_offer._pool`) inclui todo golpe Normal, sem olhar `normalOnly`.

**No web**, a ler e anotar antes de cada passo:
- `js/systems/combat.js`: `chain` (762), `spin` e o tique `spin`, `thunderWave` e `stunZone`
  (`stun`), `fireProjectiles` com `falloff` (`projectile.js`), `beam` com `part`;
- `js/systems/combat-normal.js`: `tackle`, `bestLine`, `gritMul`, `rapidSpin`;
- os desenhos em `js/entities/vfx.js` (`lightningPulse`, raio do `chain`, `brawl`) e
  `js/entities/vfx-normal.js`.

## 2. Decisões técnicas

- **Kinds novos no `AreaSystem`**: `chain` (saltos para o mais perto ainda não atingido) e `spin`
  (vários giros ao longo do tempo, como os golpes que duram). Ficam disponíveis a todos os tipos.
- **Paralisia na horda:** um `PackedFloat32Array` de tempo atordoado no `HordeSystem`. Enquanto
  é maior que zero, o inimigo não anda nem fere.
  - Para nós, a mesma variável no `wild_enemy`.
  - O `Combat` ganha `stun(ref, s)`.
  - Chefes: a regra do web (normalmente imunes ou com tempo reduzido) anotada no T1.
- **Regras extras** nos sistemas existentes:
  - `falloff` no `ShotSystem`: o dano cai com a distância ao início do tiro;
  - `combo` e `grit` no `melee`;
  - `bestLine` e `part` no `charge`;
  - `spinSpd`: bônus de velocidade do jogador por alguns segundos, como no web.
- **Visual:** mais camadas do `FireFx` com `fx_electric.gdshader` e `fx_normal.gdshader`, e
  visuais novos no `shot_blob.gdshader` (faísca, esfera elétrica, onda de som).
  - Paletas `electric` e `normal` de `js/entities/vfx.js`.
- **Sorteio:** `level_offer._pool` respeita `normalOnly` (só para quem tem tipo Normal).

## 3. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 ✅ | Mecânicas | `chain`, `spin`, paralisia (horda e nós, `Combat.stun`), `stun` (Onda de Trovão), `falloff`, `combo`, `grit`, `bestLine`/`part`, `spinSpd`; `normalOnly` no sorteio; check com números do web |
| T2 ✅ | VFX Elétrico | os 5 golpes; medição com a linha do Pikachu |
| T3 ✅ | VFX Normal | os 6 golpes comuns de ataque (sem Substituição); medição |
| T3b ✅ | Visual novo | refazer os 11 golpes com animação própria do Godot, em pixel art animado (seção 8) |
| T4 ✅ | Verificação | checks, estresse (Pikachu e Charmander com Normais), capturas, critérios |

## 4. Medição

- `stress_horde` 1000 + fogo como referência (Charmander), mais Pikachu (`--dex=25`) com golpes
  Elétricos e Charmander com golpes Normais.
- A paralisia mexe no laço da horda: medir antes e depois do T1, com as mesmas mortes entre
  execuções.
- GPU livre, na tomada, 2 execuções.

## 5. Critérios de aceite

1. Os 5 Elétricos e os 6 Normais comuns usam a mecânica e os números do web, conferidos em check:
   saltos do Relâmpago, paralisia da Onda de Trovão, combo da Investida, Revancha da Pancada,
   queda da Hipervoz, fileira do Hiper-raio e giros do Giro Rápido.
2. Inimigo paralisado não anda nem fere enquanto dura. O laço da horda não aloca.
3. Os 11 golpes têm visual próprio, em capturas, no estilo da seção 8 (animação própria do Godot,
   não cópia do desenho do web).
4. Um Pokémon sem tipo Normal não recebe carta de golpe `normalOnly`.
5. Estresse da linha do Pikachu e do Charmander com Normais no máximo no custo de referência, com
   as mesmas mortes entre execuções. Os checks passam.

## 6. Perguntas abertas para o dono

- **Q1 — Substituição e os `normalOnly`:** deixar os 7 (Substituição + 6 `normalOnly`) para uma
  fatia própria de Pokémon Normal, como o plano propõe?
- **Q2 — Paralisia em chefes:** seguir o web (ler e aplicar a regra exata dele no T1)?

Respostas assumidas (o dono aprovou sem responder): **Q1** — os 6 `normalOnly` e a Substituição ficam
para uma fatia de Pokémon Normal. **Q2** — paralisia em chefes segue o web (anotada no T1).

## 7. Registro

### T1 — mecânicas (2026-11-30) ✅

**Regras do web portadas:**

- **Paralisia** (`js/entities/enemy.js` `applyStun` e `update`, linha 654; contato em
  `combat.js:2531`).
  - O maior tempo vence. Chefe final: no máximo 0,15 s; lendário na fase 2 ou mais: no máximo 0,2 s.
  - Paralisado fica em Idle, não anda e não fere. A queimadura continua contando.
  - Horda: `stun` (`PackedFloat64Array`, 64 bits como os outros tempos da horda) e `stun_for(i, s)`.
    No laço, um teste e um `continue`, sem alocar.
  - Nós: `stun_t` e `stun(s)` no `wild_enemy`. Para os dois: `Combat.stun(ref, s)`.
- **Relâmpago** (`chain`, `combat.js:762`).
  - Primeiro alvo: o mais perto a até 280 px (`reach` do chain).
  - Depois, `count` saltos para o mais perto ainda não atingido a menos de `radius` (140) do último.
  - Cada salto vale 85% do anterior. Sem o fator de área (o chain não tem a marca `area`).
  - Os alvos já atingidos ficam num `PackedInt32Array` fixo de 32.
- **Onda de Trovão** (`thunderWave`, `combat.js:1417`).
  - Leque de 0,72 rad; o alcance é `R·(0,62 + 0,38·cos(u·π/2))`, com `u` = desvio ÷ meio leque, mais
    o corpo do alvo. `R` = `radius` × área.
  - Fere e paralisa `stun` s; chefe (grupo `boss`) 35% disso.
  - Só a Onda de Trovão vai para o `AreaSystem`. As zonas de paralisia de outros tipos (`stunZone`:
    Soco Dinâmico, Pisotear etc.) seguem no genérico.
- **Giro** (`spin`, `combat.js:1595`).
  - `count` giros, um a cada `gap` (0,13 s), o primeiro na hora.
  - Cada giro fere todos a até `radius` × área em volta do jogador, onde ele estiver.
  - O corte gira 2,2 rad por giro.
  - Giro Rápido (`spinSpd`, `combat-normal.js` `rapidSpin`): corrida ×(1 + 0,15) por 1,5 s
    (`player.js:219`).
- **Investida** (`combo`, `combat-normal.js` `tackle`): contador por golpe. No `combo`-ésimo toque,
  Derribo com dano ×1,8 e arco ×1,2. O empurrão ×2 fica de fora (sem empurrão geral nesta fatia).
- **Revancha** (`grit`, `combat-normal.js` 26–70).
  - +1 por golpe levado, só com um golpe que a usa (`grit` ou `gritGain`); no máximo 5.
  - Tudo some 4 s depois do último ganho.
  - Dano ×(1 + `grit` do golpe × Revancha), aplicado no `_spawn_generic` (vale para área e tiro, como
    `meleeStrike` e `fireProjectiles` do web).
- **Hipervoz** (`falloff`, `projectile.js:153`): o dano cai até −`falloff` (50%) no alcance
  `speed × life` (234 px), medido da origem do tiro. No `ShotSystem`, calculado no acerto.
- **Hiper-raio** (`bestLine`, `combat-normal.js:312`; `part`, `combat.js:663`).
  - Nos últimos 0,2 s da carga, escolhe a direção entre 16 ângulos e os ângulos dos 10 inimigos mais
    perto. Vence a fileira (`radius` × `width`) com mais inimigos; no empate, a do inimigo mais perto.
  - `part`: cada atingido é afastado para o lado em que já está. Chefe não.
  - **Desvio:** o web dá 120 px/s de empurrão, amortecido por 0,0015^dt, o que soma
    120 ÷ ln(1/0,0015) ≈ 18,5 px. O port ainda não tem empurrão: aplica os 18,5 px de uma vez com
    `Combat.displace`.
- **Ataque Rápido** (`priority`, `combat-normal.js` `priorityFire`): ao levar golpe, se a recarga já
  passou de 40%, avança na hora contra o mais perto a até 320 px e reinicia a recarga.
- **Sorteio:** `level_offer._pool` pula golpe `normalOnly` para quem não tem o tipo Normal.

**Arquivos:** `scripts/horde_system.gd`, `scripts/wild_enemy.gd`, `scripts/combat.gd`,
`scripts/area_system.gd` (kinds `chain`, `stun`, `spin`; `_tackle`; `best_line`; `part` no `_beam`),
`scripts/shot_system.gd` (`falloff`, `frange`, `origin`), `scripts/charmander.gd` (Revancha, corrida
do giro, prioridade, roteamento) e `scripts/level_offer.gd`.

**Desenho:** provisório (marcas do `_draw`: linhas do raio e do leque, arco do giro). O visual
próprio entra no T2 e no T3.

**Check** `tools/check_moves_en_t1.gd` (11 casos, dano 10 e vida alta):

| caso | esperado (web) | resultado |
| --- | --- | --- |
| Relâmpago, 5 alvos a 120 px | 10, 8, 7, 6, 0 (85% por salto, 4 saltos) | ok |
| Onda de Trovão | frente a 90 e 0,3 rad a 60 sim; 0,3 rad a 100 e de lado não; paralisia 1 s | ok |
| Paralisado | não anda nem fere; o livre anda | ok |
| Fim da paralisia | volta a ferir | ok |
| Limites nos nós | chefe final 0,15; lendário fase 2 0,2; o maior vence | ok |
| Investida ×3 | 10 + 10 + 18; o alvo a 1,2 rad só no Derribo (18) | ok |
| Revancha | sem golpe de Revancha não acumula; máximo 5; 4 s; Pancada ×1,4 | ok |
| Hipervoz | perto 9–10; a 200 px 5–7 | ok |
| Hiper-raio | mira a leste, sai ao sul (3 em fila); afasta ~18,5 px | ok |
| Giro Rápido | 3 giros (30) a 40 px, nada a 100; corrida 1,5 s com +15% | ok |
| Ataque Rápido | com 30% de recarga não sai; com 50% sai e acerta | ok |

- O Relâmpago também salta para nós de treino: na clareira há um a leste. Por isso o caso usa
  alvos a oeste.
- `check_title_t9` sorteava uma tiragem só e esperava golpe novo nela. Com o filtro `normalOnly`, o
  sorteio da seed 1 mudou. Agora o check tira 12 vezes, confere o tipo de toda carta nova e
  confere também que nenhuma é `normalOnly` para o Bulbasaur.
- Bateria: **48 checks passam** (47 + o novo).

**Execução de fumaça** (headless, sem tempo válido), `stress_horde` 1000 com 6 s:
- Pikachu com os 5 Elétricos, e Charmander com os 6 Normais: sem erros nem avisos.

**Medição pendente.** A paralisia mexe no laço da horda. Durante o T1 a máquina estava na bateria e
a GPU com motivo de limite `0x24`, então nenhum tempo vale. A referência "antes" é a última válida
(Charmander 1000 + fogo: 9,11–9,16 ms, fatia Água e Planta, T5). A medição "depois" (Charmander de
referência, Pikachu com Elétricos e Charmander com Normais, 2 execuções cada) fica para quando a
máquina estiver na tomada, antes de fechar o T2. **Feita no T2:** a referência ficou em 9,07–9,08 ms.

**Achado fora do escopo:** no port, `melee`, `beam`, `jet` e `dash` (fatia Água e Planta) não aplicam
o fator de área do jogador (`radius_mul`). O web aplica em todo golpe com a marca `area` (`rad`/`wid`
em `combat.js:132`). Os kinds novos (`stun` e `spin`) já aplicam. Corrigir os antigos muda o
alcance de golpes já fechados: fica para decisão do dono.

### T2 — VFX Elétrico (2026-11-30) ✅

**Referência do web:** `js/entities/vfx.js` (`drawArcBolt`, `jagWorld`, `strokeWorld`,
`drawLightningPulse`, `drawThunderShock`, `drawElectroBall`) e `js/entities/fx.js` (`arcBolt`,
`lightningPulse`, alfa em degraus). O web pinta células de 2 px (`PX`) em 5 tons da paleta `electric`
(`#6b4300`, `#c48a00`, `#ffd21a`, `#fff36a`, `#ffffff`), com contorno no tom mais escuro.

**Como ficou:**
- O desenho é em shader. Cada fragmento avalia a forma no centro da sua célula de 2 px, em eixos do
  mundo, então as células ficam alinhadas como no web mesmo com o quad girado.
- As peças comuns (paleta, hash, distância a segmento, ziguezague `jagWorld`) ficam em
  `shaders/electric_common.gdshaderinc`, incluído pelos dois shaders.
- `shaders/fx_electric.gdshader`, numa camada nova do `FireFx` (no ar, z 3):
  - modo 0, raio `arcBolt`: ziguezague de 4 ou 5 trechos que treme a 18 quadros/s, corpo de um lado
    acima de 48 px, galho no 2º ponto e contorno a partir de 40 px;
  - modo 1, pulso `lightningPulse`: 8 raios do centro até R, galhos nos raios pares acima de 36 px,
    8 arcos tortos na borda, crescimento até 68% da vida e sumiço depois de 84%;
  - modo 2, faísca de impacto: clarão que encolhe e 6 riscos. É do port; o web usa o `impact`
    genérico.
- `shot_blob.gdshader` ganhou os visuais 9 e 10:
  - Choque do Trovão: bola de 4 células com brilho no alto à esquerda, cauda em ziguezague de 28 a
    6 px atrás com galho, e 4 faíscas;
  - Bola Elétrica: esfera de 6 células com anel, cintilação, 3 filamentos, rastro de 4 células e
    5 faíscas.
  - O quad desses dois tem tamanho fixo (84 e 72 px), porque a cauda e as faíscas passam do corpo
    do tiro.
- O `FireFx` passou a ter efeitos que andam com o jogador (`E_FAN`, `E_PULSE`): a posição fica
  guardada relativa a ele, como o `track` do web.

**Ligação dos golpes:**

| golpe | efeito |
| --- | --- |
| Choque do Trovão | visual 9 no tiro; faísca de 36 px no fim |
| Bola Elétrica | visual 10 no tiro; faísca de 52 px a cada quique e no fim |
| Relâmpago | um raio (spread 0,72, 0,32 s) do jogador ao 1º alvo e de alvo em alvo |
| Onda de Trovão | 5 raios em leque (spread 0,55, 0,32 s), com o jogador |
| Descarga | pulso de 0,48 s no raio do golpe, com o jogador |

**Desvios:**
- Os raios do Relâmpago ficam parados entre os pontos do lançamento. No web eles seguem os alvos
  durante os 0,32 s.
- O leque da Onda de Trovão anda com o jogador, mas não gira com a mira depois de lançado.
- A faísca de acerto por inimigo (`G.FX.spark` em todo `hit` do web) não entrou. Vale para todos os
  tipos e fica para uma fatia de efeitos de acerto.

**Capturas:** `docs/plans/golpes-eletrico-capturas.png`, com o Pikachu:
- leque da Onda de Trovão, Relâmpago e Choque do Trovão;
- Relâmpago com galho;
- Descarga cheia e Bola Elétrica;
- Descarga sumindo, Bola Elétrica voltando do quique e faísca de impacto.

A ferramenta `tools/capture_fire_vfx.gd` ganhou `--dex` e `--frames`.

**Checks:** 48 passam.

**Medições** (na tomada, perfil `performance`, GPU com motivo `0x1`, `stress_horde` 1000 + fogo,
20 s):

| Caso | média | p95 | mortes |
| --- | --- | --- | --- |
| Charmander de referência (antes do T1: 9,11–9,16) | 9,07–9,08 ms | 14,3–14,4 | 7647 |
| Pikachu com os 5 Elétricos (4 execuções) | 8,99 / 9,08 / 9,22 / 9,59 ms | 14,3–15,7 | 8109 |
| Charmander com os 6 Normais (visual provisório) | 8,87–8,98 ms | 14,1–14,2 | 5941 |

- A paralisia no laço da horda não tem custo que se meça: a referência ficou em 9,07–9,08 ms, contra
  9,11–9,16 ms antes.
- O Pikachu fica no custo da referência em 3 das 4 execuções. A de 9,59 ms teve as mesmas mortes;
  é ruído da máquina, não do jogo.
- As mortes batem entre execuções em todos os casos.

### T3 — VFX Normal (2026-11-30) ✅

**Referência do web:** `js/entities/vfx-normal.js`. Usados aqui: `tackleDust`, `takeDown`,
`bodySlam`, `drawSlam`, `shellSpin`, `hyperCharge`, `drawHCharge`, `paintBeam`, `beamDust`,
`drawVein`, as formas `soundArc`, `musicnote` e `qstreak`, e `drawVoice`. Também o `drawSlash` e o
`drawBeam` de `fx.js`, e a forma `impact` de `vfx.js`.
Paletas: `normal`, `speed`, `voice`, `hyperbeam`, `anger` e a poeira vermelha (`REDDUST`).

**Como ficou:**
- `shaders/fx_normal.gdshader`, numa camada nova do `FireFx` (no ar, z 3), com 12 modos:
  - brilho `impact`;
  - poeira da Investida;
  - Derribo: 7 raios no arco e 4 nuvens;
  - Pancada: 8 nuvens em meia-lua aos pés e 3 rachaduras; a poeira fica vermelha com Revancha 3 ou
    mais;
  - casco do Giro Rápido: anel achatado e 3 braços a 11 rad/s;
  - carga do Hiper-raio: 12 partículas sugadas para um orbe que cresce;
  - seta da fileira escolhida, piscando a 22 Hz;
  - feixe do Hiper-raio: faixa laranja com núcleo branco, boca larga, ponta fina, pulso e faíscas
    a 520 px/s;
  - poeira nas bordas do feixe;
  - traço do Ataque Rápido;
  - corte genérico (paleta `speed`);
  - veia da Revancha: pisca e pulsa mais rápido com mais acúmulos.
- Nuvens e blocos seguem `puff`, `puffField` e `blk` do web, em células de 2 px.
- `shot_blob.gdshader` ganhou o visual 11 (arco sonoro) e o 12 (nota musical).
  - O arco sonoro tem 3, 2 e 1 arcos conforme o tiro envelhece; encolhe e some até a metade.
  - A nota sai em um tiro de Hipervoz a cada 4, como `p.id % 4` no web, por contador no
    `ShotSystem`.
- Seguem o jogador: o casco, a carga, a seta e a veia.

**Ligação dos golpes:**

| golpe | efeito |
| --- | --- |
| Investida | toque: brilho e 2 nuvens de lado; Derribo (3º toque): brilho ×2,4, raios e 4 nuvens |
| Ataque Rápido | um traço a cada 22 px do caminho (0,22 s) e o corte no fim (raio 34, arco 2,2) |
| Pancada | brilho ×2,1, meia-lua de poeira e rachaduras (vermelha com Revancha ≥ 3) |
| Revancha | veia sobre a cabeça, renovada a cada 0,25 s enquanto houver acúmulo |
| Hipervoz | arcos sonoros e notas nos tiros |
| Hiper-raio | carga com orbe; seta da fileira nos últimos 0,2 s; feixe de 0,2 s girado em passos de π/16, poeira nas bordas (0,55 s) e brilhos na boca e na ponta |
| Giro Rápido | casco girando enquanto os giros duram, mais 0,3 s |

**Desvios:**
- O "!" sobre a cabeça quando o Ataque Rápido sai por prioridade (`FX.priority`) não entrou.
- O orbe da carga fica na direção da mira do início. No web ele vai para a fileira escolhida; aqui
  a seta mostra essa fileira.
- O casco do Giro Rápido é um efeito só, com a duração dos giros. No web ele é renovado a cada
  giro; a aparência é a mesma.
- Os brilhos da boca e da ponta do Hiper-raio usam a paleta `normal`. No web usam a do feixe
  (laranja).
- Nuvens que se sobrepõem não somam transparência como no canvas: vale a de cima.
- A altura da cabeça da veia é fixa (32 px), porque o port não tem o `bodyH` por espécie.
- A onda de choque do Derribo evoluído (`shock`) fica com as evoluções.

**Capturas:** `docs/plans/golpes-normal-capturas.png`, com o Pikachu:
- Giro Rápido, Pancada com poeira vermelha e a veia (Revancha 4);
- Derribo;
- Ataque Rápido (traços e corte);
- Hipervoz (arcos e notas);
- carga do Hiper-raio;
- feixe do Hiper-raio.

A ferramenta de captura ganhou `--grit=N`.

**Checks:** 48 passam.

**Medições** (na tomada, perfil `performance`, GPU com motivo `0x1`, `stress_horde` 1000 + fogo,
20 s, 2 execuções):

| Caso | média | p95 | mortes |
| --- | --- | --- | --- |
| Charmander de referência | 9,08–9,16 ms | 14,5–14,7 | 7647 |
| Charmander com os 6 Normais (T2, visual provisório: 8,87–8,98) | 8,98–9,10 ms | 14,2–14,3 | 5941 |
| Pikachu com os 5 Elétricos | 9,07–9,12 ms | 14,5–14,6 | 8109 |

O visual Normal custa cerca de 0,1 ms e fica dentro do custo de referência. As mortes batem entre
execuções.


## 8. Visual novo (T3b) — pedido do dono

Pedido (2026-11-30, depois do T3): "eu vi que você está reproduzindo fielmente o visual dos ataques
vindos do web. Eu não quero isso. Quero que você atualize eles usando o poder do godot. Quero
animações mais realistas, que condizem mais com o que é o ataque."

Respostas do dono:
- **Escopo:** Elétrico e Normal agora. Água, Planta e Fogo ficam para uma fatia própria logo depois,
  com o estilo aprovado aqui.
- **Estilo:** pixel art animado. Combina com os sprites, mas com animação rica: partículas, brilho
  aditivo, luz que pisca, rastro, tremor da câmera e movimento do próprio Pokémon.

A fidelidade ao web continua valendo para mecânica e números (`CLAUDE.md` 2.2). O desenho do web
vira só referência do que o golpe é. Este desvio é intencional.

### 8.1 Ferramentas

- **Faíscas, detritos e poeira em lote:** um `GPUParticles2D` por material, sem nó por efeito, com
  `emit_particle()` na posição do golpe. Partículas são pixels de 2 px, com gravidade, quique no
  chão e vida curta.
- **Brilho aditivo:** halos e clarões numa camada com `blend_add`, sem `BackBufferCopy`.
- **Pixel art em movimento:** os shaders do T2/T3 continuam desenhando em células de 2 px, mas o
  efeito ganha tempo: o raio nasce, estala e deixa brasa; a poeira sobe e se desfaz em ruído.
- **Corpo do Pokémon:** avanço, pulo, giro e recuo do sprite do jogador (é um nó só, permitido pela
  seção 1.1). Cópias fantasmas do sprite para o Ataque Rápido.
- **Câmera:** tremor curto nos golpes pesados (Derribo, Pancada, Hiper-raio, Relâmpago).
- **Estado na horda:** inimigo paralisado solta estalos de estática enquanto dura, emitidos em lote
  a partir do array de paralisia.

### 8.2 Golpe a golpe

| golpe | animação proposta |
| --- | --- |
| Choque do Trovão | Faísca que voa estalando, com filamentos que mudam a cada quadro e um rastro elétrico que se apaga. No acerto: clarão e faíscas que quicam no chão. |
| Descarga | O corpo do Pokémon crepita. Arcos serpenteiam do Pokémon até os inimigos atingidos e até pontos soltos em volta. Anel de luz no chão e faíscas. |
| Relâmpago | O raio "procura" o alvo em ~60 ms, depois vem o clarão branco de retorno e pisca 2 ou 3 vezes antes de virar brasa. Cada salto repete isso. Tremor leve. |
| Onda de Trovão | Ondas em leque que viajam e se dissolvem em estática. Os paralisados ficam com estalos sobre o corpo enquanto dura. |
| Bola Elétrica | Esfera que pulsa, com arcos orbitando e halo. Em cada quique, uma pequena explosão de arcos. |
| Investida | O Pokémon avança de verdade (alguns px) e volta. Clarão no impacto e poeira chutada dos pés. No Derribo: avanço maior, onda no chão, detritos e tremor. |
| Ataque Rápido | Rastro de cópias fantasmas do sprite e linhas de velocidade. Poeira no ponto de saída e no de chegada. |
| Pancada | O Pokémon pula e cai. Rachadura no chão que dura um pouco, anel de poeira, detritos e tremor. Com Revancha ≥ 3, poeira e veia vermelhas. |
| Hipervoz | Anéis sonoros que se expandem e tremem, com notas que flutuam e somem. |
| Hiper-raio | Carga: partículas sugadas, orbe que cresce e luz no chão. Disparo: núcleo branco com bordas turbulentas, brilho aditivo, marca queimada no chão que esfria, recuo do Pokémon e tremor. |
| Giro Rápido | O sprite gira de verdade (troca de direção rápida), com um anel de vento e poeira em espiral. |

### 8.3 Ordem e medição

1. A base: partículas em lote, camada aditiva, tremor da câmera e movimento do sprite.
2. Os 5 Elétricos, com capturas para o dono ver.
3. Os 6 Normais, com capturas.
4. Medição com Pikachu e Charmander com Normais. O custo fica no da referência (~9,1 ms), com as
   mesmas mortes. O que passar disso é cortado ou otimizado antes de fechar.

Os visuais do T2/T3 que copiam o web saem; o que for reaproveitado (o ziguezague do raio, as
nuvens) ganha a animação nova.

### T3b — visual novo (2026-11-30) ✅

Pedido e respostas do dono na seção 8. O web ficou só como referência do que cada golpe é.

**Base nova:**
- **`scripts/fx_particles.gd`** — partículas em lote: faísca (aditiva, esfria de branco para a
  cor, estica na direção do voo e quica), detrito (cai e quica), poeira (disco que cresce e se
  desfaz) e brasa (sobe e pisca).
  - Arrays paralelos, capacidade fixa (384/192/192/192), swap-remove e um MultiMesh por tipo com
    o buffer enviado uma vez por quadro.
  - Desenho em `shaders/fx_particle_draw.gdshader` e `fx_particle_add.gdshader`, com a parte
    comum em `fx_particle_common.gdshaderinc`.
  - **Desvio de `CLAUDE.md` 1.5:** a primeira versão usava `GPUParticles2D` com `emit_particle()`.
    O renderer GL Compatibility não emite partículas assim ("does not support manually emitting
    particles"): nada aparecia, e o custo medido (~0,7 ms) era só dos quatro sistemas parados.
    Como a emissão tem de ser no ponto exato do golpe e a simulação é simples, ficou na CPU.
- **Luz** (`shaders/fx_glow.gdshader`): duas camadas do `FireFx` somadas à cena, uma no ar e uma
  no chão.
  - Modos: clarão, luz no chão, brilho que cresce e faixa ao longo de um eixo.
  - A queda da luz é em 4 degraus com pontilhado, para combinar com a pixel art.
  - Cinco cores: elétrico, branco-azulado, laranja do Hiper-raio, branco quente e azul da
    paralisia.
- **`FireFx`:** efeito com atraso (cada salto do Relâmpago cai depois do anterior) e uma camada
  Normal no chão.
- **Câmera:** `camera_follow.gd` ganhou `kick(px)` e `kick_in(tree, px)`, um tremor que decai a 9/s
  com teto de 10 px.
- **Corpo do Pokémon:** `PmdSprite.set_pose()` desloca e achata em volta dos pés.
  - `charmander.gd` ganhou `pose()`: avanço, pulo, recuo e giro.
  - `afterimage()` cria até 6 cópias do quadro, num pool, somadas à cena, que somem em 0,28 s.

**Elétricos:**

| golpe | animação |
| --- | --- |
| Relâmpago | modo 3 de `fx_electric`: o líder cresce tateando (0–22% da vida), vem o clarão de retorno branco e largo, o canal pisca e vira brasa que se parte. Halo ao longo do canal, clarão e luz no chão no alvo, faíscas que quicam. Cada salto cai 0,06 s depois do anterior; tremor de 2 px. |
| Onda de Trovão | modo 4: duas frentes de estática correm pelo leque (na forma da área do golpe) e deixam estática para trás. Clarão azulado e faíscas na boca. |
| Paralisia | o paralisado da horda solta faíscas azuladas a cada 12 tiques (escalonado por índice, sem alocar), e um arco pequeno no corpo a cada 24. Os nós (`wild_enemy`) soltam faíscas a cada 0,1 s. |
| Descarga | arcos do Pokémon até até 4 atingidos (em tempos diferentes) e 2 arcos soltos; luz no chão, clarão no corpo e brasas. |
| Choque do Trovão e Bola Elétrica | rastro de brasas no voo (20/s); no impacto e no quique, clarão, luz no chão e faíscas que quicam. A Bola pulsa. |

**Normais:**

| golpe | animação |
| --- | --- |
| Investida | o Pokémon avança 9 px e volta; clarão, faíscas no contato e poeira chutada dos pés. |
| Derribo | avanço de 16 px; onda de choque no chão, detritos e tremor de 4 px. |
| Ataque Rápido | 4 cópias fantasmas no caminho, linhas de velocidade espalhadas, halo, poeira na saída e na chegada, corte no fim. |
| Pancada | o Pokémon pula 16 px e cai achatando. A aterrissagem vem 0,24 s depois: rachadura no chão que dura 1,2 s, onda de choque, luz, anel de poeira, detritos e tremor de 5 px. Com Revancha ≥ 3, rachadura e poeira vermelhas. |
| Hipervoz | 3 anéis lilás abrem e tremem em volta do Pokémon. Os tiros são arcos que nascem e correm para fora sem parar; as notas balançam. |
| Hiper-raio | carga com brilho laranja que cresce e brasas puxadas para a boca. Disparo: feixe de 0,3 s com halo laranja, trilha queimada no chão que esfria em 1,8 s, brasas nas bordas, clarões na boca e na ponta, recuo de 8 px e tremor de 6 px. |
| Giro Rápido | o sprite gira 3 voltas, com o anel de vento e poeira levantada em espiral a cada giro. |

**Saiu (cópia do web sem uso):**
- no `FireFx`: `E_BOLT`, `E_FAN`, `E_PULSE`, `N_IMPACT`, `N_DUST`, `N_TAKEDOWN`, `N_SLAM` e
  `N_EDUST`;
- nos shaders: os modos 0 e 1 de `fx_electric` e os modos 0–3 e 8 de `fx_normal`, com as funções
  `impact_sprite`, `puff`, `puff_field` e `ell`;
- em `area_system.gd`: `_bolt`, `_impact`, `WAVE_BOLTS` e as constantes órfãs.

**Mantidos do T2/T3:** o desenho dos tiros Elétricos (agora com rastro e impacto novos), o feixe
do Hiper-raio, o orbe e a seta da carga, o casco do Giro Rápido, o corte e o traço do Ataque Rápido,
e a veia da Revancha.

**Medições** (na tomada, `performance`, GPU `0x1`, `stress_horde` 1000 + fogo, 20 s):
- **1ª versão com partículas de verdade:** Pikachu 9,29–9,45 ms. Sem a estática dos paralisados,
  9,25–9,30.
- **Cortes:** estática a cada 12 tiques (era 6); Descarga com até 4 arcos aos atingidos (eram 6) e 2
  soltos (eram 3), sem halo ao longo dos arcos.
- **Depois dos cortes:** Pikachu 9,19 / 9,19 ms, contra a referência da mesma sessão
  9,19–9,21 ms.
- **Medição final** (a máquina subiu um pouco ao longo da sessão):

| Caso | média | p95 | mortes |
| --- | --- | --- | --- |
| Charmander de referência | 9,25–9,32 ms | 14,5–14,8 | 7647 |
| Pikachu com os 5 Elétricos | 9,38–9,42 ms | 14,7–15,0 | 8109 |
| Charmander com os 6 Normais | 9,07–9,21 ms | 14,7 | 5941 |

- O Pikachu fica ~0,1 ms acima da referência na medição final e igual a ela na anterior. Está no
  limite do critério 5; o T4 volta a medir.
- As mortes batem entre execuções em todos os casos.

**Capturas:**
- `docs/plans/golpes-eletrico-capturas-v2.png`: líder e retorno do Relâmpago, frentes da Onda de
  Trovão, Descarga com a Bola Elétrica, Choque do Trovão e o Relâmpago apagando;
- `docs/plans/golpes-normal-capturas-v2.png`: Derribo, Giro Rápido, aterrissagem da Pancada,
  rachadura que fica, Ataque Rápido com fantasmas, anéis da Hipervoz, carga e feixe do Hiper-raio,
  e a Hipervoz com o Relâmpago juntos.
- As capturas do T2/T3 ficam como histórico do visual anterior.

**Checks:** 48 passam.

**Para depois:** o `pixel_sparks.gd` (faíscas antigas do fogo, um `Dictionary` por partícula) deve
passar para `fx_particles.gd` na fatia do visual de Fogo.

### T4 — verificação (2026-11-30) ✅

**Checks:** a bateria passa, **48 de 48**.

**Medição final e varredura de erros:**
- condições: na tomada, perfil `performance`, GPU com motivo `0x1` antes e depois, `stress_horde`
  1000 + fogo, 20 s, 3 execuções por caso, janela real;
- em cada execução, contei `ERROR` e `WARNING` na saída.

| Caso | média | p95 | mortes | erros/avisos |
| --- | --- | --- | --- | --- |
| Charmander de referência | 9,49 / 9,43 / 9,63 ms | 14,9–15,5 | 7647 (3×) | 0 / 0 |
| Pikachu com os 5 Elétricos | 9,58 / 9,50 / 9,59 ms | 15,1–15,5 | 8109 (3×) | 0 / 0 |
| Charmander com os 6 Normais | 9,17 / 9,11 / 9,32 ms | 14,6–14,7 | 5941 (3×) | 0 / 0 |

- A máquina esquentou ao longo do dia: a referência subiu de 9,07 ms (T2) para 9,4–9,6 ms. A
  comparação vale só dentro da mesma sessão.
- O Pikachu fica dentro da faixa da referência (média 9,56 contra 9,52 ms; as faixas se cruzam).
- Os Normais ficam abaixo.

**Critérios de aceite:**

| # | critério | situação |
| --- | --- | --- |
| 1 | Mecânica e números do web nos 11 golpes | ✅ `check_moves_en_t1` confere os saltos do Relâmpago, o leque e a paralisia da Onda de Trovão, o combo da Investida, a Revancha da Pancada, a queda da Hipervoz, a fileira e o afastamento do Hiper-raio, os giros e a corrida do Giro Rápido e a prioridade do Ataque Rápido. Choque do Trovão e Bola Elétrica usam as regras de perfurar e quicar do `ShotSystem`, conferidas em `check_shots_t1`. A Descarga é o kind `aura`, conferido em `check_areas_t2`. |
| 2 | Paralisado não anda nem fere; o laço da horda não aloca | ✅ Casos `stun_still` e `stun_ends` do check. A alocação foi conferida lendo o código: o ramo de paralisia só faz conta com valores (`Vector2`, `Color`, `float`) e escreve em arrays já alocados do `FxParticles` e do `FireFx`. Não foi medida com monitor de memória. |
| 3 | Os 11 golpes têm visual próprio, no estilo da seção 8 | ✅ `golpes-eletrico-capturas-v2.png` e `golpes-normal-capturas-v2.png` (T3b) |
| 4 | Quem não é Normal não recebe carta `normalOnly` | ✅ `check_title_t9` tira 12 vezes as cartas do Bulbasaur e confere que nenhuma é `normalOnly` |
| 5 | Estresse do Pikachu e do Charmander com Normais no custo da referência, mesmas mortes | ✅ Tabela acima. O Pikachu fica no limite, dentro do ruído da máquina. |

**Não verificado:**
- Partida longa jogada à mão com o Pikachu: os golpes só rodaram no estresse, nos checks e nas
  capturas dirigidas.
- O visual nos lendários e no chefe final paralisados: o limite de tempo foi conferido no check,
  mas as faíscas nos nós só foram vistas em código.

**Fatia fechada.**

**Pendências para as próximas fatias:**
- Visual novo de Água, Planta e Fogo, no estilo da seção 8 (escopo combinado com o dono).
- `pixel_sparks.gd` passa para o `fx_particles.gd`.
- Fator de área do jogador em `melee`, `beam`, `jet` e `dash`: no T1, decisão do dono.
- Pokémon Normal: os 6 golpes `normalOnly` e a Substituição.

### Correção das medições (2026-11-30, achada no T1 de `2026-11-30-visual-agua-planta-fogo.md`)

**O que estava errado.** As medições desta fatia com `--moves` não cobriam todos os golpes. O
`stress_horde.gd` adicionava a lista com `MoveBag.try_add`, que para no limite de 2 golpes de dano
(`MAX_DMG`). Como o Pokémon já começa com um golpe, só o primeiro da lista entrava:
- "Pikachu com os 5 Elétricos" mediu só Choque do Trovão + Descarga;
- "Charmander com os 6 Normais" mediu só Brasa + Investida (mais o Lança-chamas, que não passa pela
  bolsa).

As capturas não tinham esse problema: a ferramenta de captura põe todos os golpes direto.

**Correção.** `stress_horde.gd` agora põe todos os golpes da lista, além do limite, como a
ferramenta de captura. É o pior caso.
- Isso muda também o caso de referência: o Giro de Fogo, que antes ficava de fora, agora entra.
- Por isso as mortes da referência mudam (de 7647 para 7351).
- Os números novos, com todos os golpes, estão no T1 da fatia seguinte.
