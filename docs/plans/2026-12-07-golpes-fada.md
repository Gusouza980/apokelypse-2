# Plano: golpes de Fada (Fraqueza + evoluções + 2 golpes novos + pares que combinam)

- Data: 2026-12-07
- Estado: **aprovado em 2026-12-07, com as propostas Q1 a Q9; concluído em 2026-12-07** (T0 a T7 feitos).
- Pedido original (dono), repetindo o que foi feito com Lutador, Pedra e Dragão: (A) refatorar os ataques que já existem (animação,
  equilíbrio e evoluções que hoje são genéricas e sem efeito marcante); (B) planejar ataques e potenciadores novos da franquia, de
  modo que o tipo fique com **12 golpes no total** (10 ataques + 2 potenciadores); e pensar em **sinergias entre os golpes do tipo**
  para o jogador montar a combinação de que mais gosta (sem texto na carta, no estilo Fogo Fátuo com Brasa). Pedido de hoje: "Fada".
- Regra do dono que vale aqui: todo trabalho visual vai para um subagente Opus 5.5, esforço médio (T6).
- Fonte no web (`origin/main`, commit `a31cc598`): `js/data/type-status.js` (Fraqueza, `outgoingMul`), `js/systems/combat-fairy.js`
  (265 linhas, todo o comportamento do tipo), `js/data/moves/fairy.js`, `docs/ataques/fada-fichas.md` (as fichas aprovadas lá).

## 1. Resultado visível ao jogador

- A Fada passa a ser o tipo do **encanto que desarma**: cada acerto de Fada soma **Fraqueza** no inimigo (até 6 acúmulos, 4 s; cada um
  tira 8% do dano que ele causa, até −45%). É o único estado **defensivo** do jogo. Hoje o port não tem esse estado.
- Os 8 ataques de hoje deixam de ser "projétil/área genérica": cada um faz o que a ficha diz, com **evolução que muda o golpe**
  (segunda espiral ao contrário, clarão que atordoa, beijo que volta e relança, nuvem de briga que rola, eco que fraqueja tudo, lua
  que se parte, fechadura que puxa, investida que volta).
- Entram **2 ataques novos** (propostas na seção 4.3) para chegar a 10 ataques + 2 potenciadores, e 6 **pares** que se reforçam,
  sem texto na carta.
- Cada golpe tem desenho próprio rosa/prata/lavanda com brilhos (hoje todos usam o desenho provisório).

## 2. Fora de escopo

- Outros tipos. Coop, PvP, discos (MT) e Firebase (CLAUDE.md 2.4). Clima e habilidades.
- Mexer nos potenciadores (Geocontrol e Luar funcionam e ficam como estão; só entram nos pares e ganham desenho). A frase
  "(más lento)" do Geocontrol é do web e não aparece no port.
- Melhoria nova `syn_meteor` "Chuva extra" do web (serviria a outros tipos): fica fora; a Explosão Lunar evolui pela condição que
  já existe nos dados.

## 3. Contexto: o que já existe no port e o que falta

Os 8 ataques e os 2 potenciadores **já estão em `data/moves.json`**, com os números e os campos do web (`curl`, `flash`, `kissBack`,
`rapid`/`brawl`, `echo`, `weakAdd`/`aimed`, `stun`, `bowl`...). Pelo `docs/ataques-mapa.md`, só o `curl` tem leitor parcial (o
zigue-zague do Psíquico); o resto não é lido por script, e **não existe o estado Fraqueza** (`weak`) em `combat.gd`,
`horde_system.gd` nem `wild_enemy.gd`. As espécies de Fada têm ataque só com os números.

| Golpe (id) | Forma | Números de hoje (dados) | Evolução já nos dados (não funciona) |
| --- | --- | --- | --- |
| Vento de Fada (`fairy-wind`) | nova | cd 1,0 · dano 9 · 8 pétalas · vel 210 · vida 1,25 · `curl` 2,2 | ×1,25 dano, `twinSpiral` |
| Brilho Deslumbrante (`dazzling-gleam`) | aura | cd 0,5 · dano 6 · raio 72 · `flash` 4 | ×1,6, +20% raio, `dazzle` |
| Beijo Drenante (`draining-kiss`) | homing | cd 0,55 · dano 16 · vel 280 · `drain` 1 · `kissBack` | ×1,5, +1 beijo, `relaunch` 2 |
| Brincadeira Brutal (`play-rough`) | melee | cd 0,7 · dano 10 · raio 55 · `rapid` 3 · `brawl` · knock 30 | ×1,3, `rollCloud` |
| Voz Desarmante (`disarming-voice`) | shove | cd 1,15 · dano 8 · raio 96 · knock 140 · `echo` 3 | ×1,7, +20% raio, `echo` 4, `charmMax` |
| Explosão Lunar (`moonblast`) | meteor | cd 2,4 · dano 44 · raio 66 · queda 0,7 · `weakAdd` 2 · `aimed` | ×1,6, +15% raio, `shards` 4 |
| Fechadura de Fada (`fairy-lock`) | mine | cd 1,6 · dano 24 · raio 62 · 8 s · `stun` 1 | ×1,8, +20% raio, `lockPull` |
| Quebra Espiritual (`spirit-break`) | dash | cd 1,4 · dano 36 · distância 130 · knock 260 · `bowl` 0,6 | ×1,5, cd ×0,85, `hitRun` |
| Geocontrol / Luar | buff | já funcionam | — |

### 3.1 Fraqueza (web `type-status.js`)

- Cada golpe de Fada que acerta soma **1** acúmulo (os de outro tipo no mesmo inimigo somam metade); teto **6**, duração **4 s**
  (renova a cada acerto, como Veneno e Confusão no port).
- Dano causado pelo inimigo (contato, tiros, chefe) × `max(0,55; 1 − 0,08 × acúmulos)`.
- O Brilho soma +1 extra no clarão; a Explosão Lunar soma +2 em todos dentro; a Voz evoluída leva quem recebe 3 ecos ao máximo
  (chefes +2). O Beijo cura × (1 + 0,1 por acúmulo do alvo), até ×1,6; o clarão evoluído atordoa 0,5 s quem está com 6 (chefes não).

### 3.2 Mecânicas do web por golpe (`combat-fairy.js`)

- **Vento:** pétalas que curvam (`curl`); evoluído, 2.ª espiral girando ao contrário, a meio passo.
- **Brilho:** a cada 4 pulsos um clarão (×3 de dano, +1 Fraqueza); evoluído, atordoa 0,5 s os com Fraqueza máxima (1 vez por 3 s).
- **Beijo:** o coração acerta, **volta ao jogador** atravessando com 50%, e a cura chega com ele; evoluído, com vida cheia o beijo se
  relança contra outro inimigo (até 2×).
- **Brincadeira:** 3 golpes rápidos (0,12 s) em arco, lado sorteado; evoluído, a nuvem sai rolando 150 px (80% do dano, tiques de 0,2 s).
- **Voz:** `echo` anéis (0,18 s entre eles, 50% a 100% do raio); evoluída, 3 ecos = Fraqueza máxima.
- **Lua:** cai sobre o alvo (`aimed`), +2 Fraqueza; evoluída, 4 lascas em X (40% do dano, perfuram 1).
- **Fechadura:** mina que, ao ser pisada, atordoa 1 s (chefes ×0,35) todos dentro; evoluída, puxa antes (raio ×1,6).
- **Quebra:** o último inimigo cruzado leva 40% do dano e sai voando (bola de boliche: bate nos outros com 60%); evoluída, volta
  ao ponto de partida 0,15 s depois.

## 4. Os 12 golpes do tipo

### 4.1 Os 8 de hoje, com as evoluções do web (mantidas, ver Q4)

Os números e as evoluções do web ficam; o equilíbrio por `dmg`/`cd` é decidido pelo bot no T7.

### 4.2 Potenciadores

Geocontrol (ATQ esp +8%, DEF +4%, VEL +8%, 5 acúmulos) e Luar (regeneração 1,7 × 4, ×1,25 sol, ×0,85 chuva): ficam iguais.

### 4.3 Os 2 ataques novos (propostas, ver Q2)

O tipo ainda não tem: **controle de elite**, nem **zona de chão que fraqueja** quem fica dentro.

| Candidato | Ideia | Por que sim | Por que não |
| --- | --- | --- | --- |
| **Encanto** (`charm`) *(proposta)* | coração lento e teleguiado que procura o inimigo **mais forte** (mais vida) perto e o deixa com **Fraqueza máxima** e atordoado 0,6 s | a ficha do web já o propõe (alternativa C); dá controle de elite que a Voz e a Fechadura (grupo) não dão | dois golpes de controle no mesmo tipo |
| **Névoa Encantada** (`misty-terrain`) *(proposta)* | névoa no chão (raio 80, 5 s) que **segue o jogador de longe**: a cada 0,5 s soma +1 Fraqueza e dá pouco dano aos de dentro | jogo de posição, combina com tudo (acumula Fraqueza barato) | parecida com as auras do jogo (Brilho) |
| Explosão Nebulosa (`misty-explosion`) | explosão de grande raio centrada no jogador, com recarga longa | área enorme | repete o Meteoro e a Voz |

Números de partida (ajuste fino pelo bot no T7): Encanto cd 2,2 · dano 28 · vel 170 · `homing` 6 · alvo de maior vida em 300 px ·
`weakMax` 1 · `stun` 0,6 (chefes ×0,35) · evolução "Encanto Duplo" (`charm2`): ×1,5 dano, +1 coração em outro inimigo forte e, se o
alvo já tinha Fraqueza máxima, o coração rebate em até 2 vizinhos. Névoa cd 3,0 · dano 4 por tique · raio 80 · dura 5 s · `weakTick`
0,5 s · evolução "Névoa Densa": ×1,5, raio +30% e quem sai da névoa leva um estouro (50% do dano acumulado).

## 5. Pares que combinam (sinergia sem texto na carta)

Cada par muda o comportamento de um golpe **se o outro estiver equipado** (ou se o efeito do outro existe no mundo), e cada efeito é
visível. Valem também para companheiros com o mesmo conjunto quando possível.

| Par | Quem lê quem | Efeito |
| --- | --- | --- |
| **P1 — Vento de Fada + Brilho Deslumbrante** | o clarão lê as pétalas | as pétalas dentro do raio do Brilho no clarão ficam **brilhantes**: +50% de dano naquele tiro e +1 perfuração |
| **P2 — Beijo Drenante + Luar** | o beijo lê o potenciador | cada acúmulo do Luar soma +10% à cura do beijo (até +40%) |
| **P3 — Brincadeira Brutal + Voz Desarmante** | a nuvem lê o eco | cada anel da Voz incha a nuvem de briga em +20% de raio por 1 s (até +60%) |
| **P4 — Explosão Lunar + Fechadura de Fada** | a lua lê as fechaduras | a lua cai na fechadura mais perto do alvo e a **dispara**; quem estava preso leva +30% de dano |
| **P5 — Quebra Espiritual + Fechadura de Fada** | a investida lê as fechaduras | atravessar uma fechadura a dispara; o inimigo arremessado também a dispara ao cruzar |
| **P6 — Geocontrol + Encanto** | o encanto lê o potenciador | cada 2 acúmulos do Geocontrol, o Encanto soma +1 de Fraqueza extra no alvo |

Se a Névoa entrar, ela ganha o P7 (opcional, fora dos 6): **Névoa Encantada + Brilho Deslumbrante** — o clarão que acende dentro da
névoa soma +1 Fraqueza extra em todos nela.

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com Cleffa (173), Togepi (175), Snubbull (209) e Flabébé (669) (Fada pura,
  primeiro estágio), comparando com os controles nas **mesmas sementes**.
- **Meta:** soma de abates dentro de **±20% da mediana** dos tipos já reformulados (≈ 1004 no T7 do Dragão; Dragão fechou em 810,
  Pedra em 839; reler a mediana no T7). Ajuste por `dmg` e `cd`, não por código.
- **Cuidados:** a Fraqueza reduz o dano **recebido**, que o bot mede indiretamente (sobrevive mais, mata mais). A Voz evoluída e o
  clarão que atordoa juntos deixam a Fada muito defensiva: limites nos chefes (só +2 acúmulos, nunca atordoados pelo clarão). O Beijo
  cura: vigiar com a regeneração alta.
- **Desempenho:** 60 FPS com os 10 ataques lançando; abates iguais entre as duas rodadas; sem alocar no laço (pétalas, lascas, ecos
  e anéis em arrays de capacidade fixa).

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; medição antes (bot com os 8 ataques de hoje, estresse); conferir os números dos dados contra o web; confirmar onde o port calcula o dano que o inimigo causa (contato, tiros, chefes) | números no registro |
| T1 | Fraqueza | estado (acúmulos + tempo) na horda e nos nós (arrays tipados), aplicado por golpe de Fada; multiplicador no dano causado pelo inimigo; `weak_apply`/`weak_n` | check com a tabela 3.1 |
| T2 | Mecânica base dos 8 | `curl` no Vento, `flash` do Brilho, `kissBack`, `rapid`/`brawl`, `echo`, `aimed`/`weakAdd`, `stun`, `bowl` | check por golpe |
| T3 | Evoluções | `twinSpiral`, `dazzle`, `relaunch`, `rollCloud`, `charmMax`, `shards`, `lockPull`, `hitRun` | check por golpe e evolução |
| T4 | 2 ataques novos | Encanto e Névoa (ou os que o dono escolher) com escada de 4 melhorias e evolução | check por golpe |
| T5 | Pares | P1 a P6 (e P7), lidos se o outro golpe está equipado | check par a par; medição |
| T6 | Visual | **subagente Opus 5.5 médio:** 10 golpes, evoluções, marca de Fraqueza no inimigo, pares | folha de capturas; medição |
| T7 | Fechamento | suíte, desempenho, bot (seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — "12 no total":** 10 ataques + 2 potenciadores; a Fada tem 8 ataques, então entram **2 novos**. *Proposta: assim.*
- **Q2 — Os 2 ataques novos:** Encanto e Névoa Encantada, ou outro par da tabela 4.3? *Proposta: Encanto + Névoa Encantada.*
- **Q3 — Fraqueza como no web** (cap 6, 4 s, −8% por acúmulo até −45%, metade se o golpe não é de Fada)? *Proposta: sim, sem mudar os números.*
- **Q4 — Evoluções do web mantidas** (as 8 já impactantes). *Proposta: manter; só trocar se a medição mostrar golpe fraco ou forte demais.*
- **Q5 — Vento de Fada (inicial) com menos dano no início** (como no web: dano 9 e 8 pétalas, ~40% abaixo do antigo). *Proposta: aceitar,
  e deixar o bot decidir no T7.*
- **Q6 — Quebra Espiritual move o jogador** (investida de 130 px e, evoluída, volta). *Proposta: sim, como no web.*
- **Q7 — Aturdimento:** clarão evoluído atordoa 0,5 s (1 vez por 3 s, chefes não) e Fechadura 1 s (chefes ×0,35). *Proposta: como no web.*
- **Q8 — Pares:** os 6 de 5 (e o P7 se a Névoa entrar). Quer trocar algum? *Proposta: esta lista.*
- **Q9 — Subagente do visual:** Opus 5.5, esforço médio, como no Lutador, na Pedra e no Dragão. *Proposta: sim (regra permanente).*

## 9. Critérios de aceite

1. A Fraqueza bate com a seção 3.1, conferida em check (acúmulos, teto, 4 s, renovação, multiplicador do dano causado, metade fora do tipo).
2. Os 10 ataques existem, saem nas cartas do tipo Fada e as 10 evoluções fazem o que a seção 3 diz, em check por golpe.
3. Cada par P1 a P6 muda o resultado de forma medida (com o par × sem o par).
4. Os 10 golpes, as evoluções e a marca de Fraqueza têm visual próprio, em capturas.
5. Estado novo e golpes em arrays tipados, sem alocar no laço; abates iguais entre execuções.
6. Sem regressão: sem golpe de Fada, mesmas mortes e custo; 60 FPS de média também com os 10 ataques lançando.
7. Equilíbrio dentro da meta da seção 6 (ou desvio justificado no plano).
8. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- A Fraqueza precisa chegar a **todo** dano que o inimigo causa (contato da horda, tiros, chefes, nós selvagens): localizar os pontos
  no T0 e mexer o mínimo; um multiplicador por inimigo lido de um array tipado, sem alocar.
- O beijo que volta e a nuvem que rola criam projéteis novos: usar o `ShotSystem` (arrays fixos), nunca nós.
- A investida e o arremesso movem o jogador e inimigos: respeitar a colisão do mapa (`walk_grid`), como o `dash` existente, e não
  arremessar chefes.
- Atordoar em área com recarga curta é forte: manter os limites (3 s por inimigo, chefes ×0,35).
- Há outra sessão do Claude trabalhando em Articuno, Mew e Moltres, `rift_system`, `run_director`, `dev_panel`, `dev_move_picker` e
  `level_offer`: não mexer neles.

## 11. Registro

- **T0 (2026-12-07) — base:** cópia do projeto de antes em `base_fada` (scratchpad; com `assets` por link e o cache `.godot`).
  - **Números conferidos contra o web** (`js/data/moves/fairy.js`): os 8 ataques e os 2 potenciadores batem. Os de corpo a corpo estão nos dados
    **já com o bônus de corpo a corpo** (Brincadeira 8 → 10, raio 44 → 55, arco 2,0 → 2,5); Quebra Espiritual 36 e os demais iguais. Os `evo_mods` já trazem
    `twinSpiral`, `dazzle`, `relaunch`, `rollCloud`, `charmMax`, `shards`, `lockPull` e `hitRun`.
  - **A Fraqueza não existe no port** (nenhum `weak` em `combat.gd`, `horde_system.gd`, `wild_enemy.gd`, `balance.gd`). Onde o inimigo causa dano ao
    jogador (para o multiplicador do T1): contato da horda em `horde_system.gd:1199` (`_player.call("hurt", touch[i], ...)`), contato dos selvagens em
    `wild_enemy.gd:765`, tiros em `enemy_shots.gd:127` (o dano já sai do tiro; aplicar ao disparar, com o atirador na mão) e chefes em `boss_shot.gd:27`.
  - **Bot antes** (modo fácil, 900 s, sementes 1 a 4, soma de abates; morre aos 110–330 s): Cleffa (173) 425, Togepi (175) 423, Snubbull (209) 494,
    Flabébé (669) 465; **média 452**, na mesma faixa baixa do Dragão antes (505), longe da mediana ≈ 1004 (meta de ±20%: 800 a 1200).
  - **Estresse antes** (Cleffa, 2 rodadas, abates iguais, 0 erros; ms / abates): `ref` 10,8 / 5852 e `ref_cast` 13,3 / 10271 (o `ref` não é de Fada); golpes sozinhos:
    Brilho 10,2 / 7345, Brincadeira 10,6 / 8508, Voz 9,1 / 5284, Lua 10,2 / 8199, Fechadura 11,3 / 9678, Vento 5,4 / **14** e Beijo 5,6 / **24** (quase não matam: hoje
    só têm os números, sem curva/volta), Quebra 8,4 / 488 (o dash sozinho quase não mata); os 8 juntos `fad_all` 10,7 / 5578, evoluídos `fad_evo` 10,6 / 5887,
    `fad_cast` 12,1 / 2973. Scripts no scratchpad: `meas_fada.sh <dir>`, `fada_jobs0.txt`, `fada_bot_antes.txt`, `fada_t0_meas.txt`.
  - Limites: sem desenho; nenhuma mecânica de Fada lida pelo código.
- **T1 (2026-12-07) — Fraqueza** (só lógica; o desenho vem no T6):
  - `data/balance.json` `status`: `weak_cap 6`, `weak_dur 4.0`, `weak_per 0.08`, `weak_floor 0.55` (com `_src`); `scripts/balance.gd` os lê.
  - `horde_system.gd`: arrays `weak` (acúmulos) e `weak_left` (tempo), zerados no spawn, descontados no tique, trocados no swap-remove e no resize; `FLAG_FAIRY`
    (4096, detectado no elenco) para o inimigo de Fada receber metade; `weak_add(i, n)` e `weak_mul(i)`. O dano que o inimigo causa passa por `weak_mul` no contato
    (`touch`), nos tiros (`_fire`) e nas zonas da bomba e do pulo.
  - `wild_enemy.gd`: `weak`, `_weak_left`, `_fairy`, `weak_add(n)`, `weak_mul()`; o contato usa `touch × weak_mul()`.
  - `combat.gd`: perfil `_p_weak` (todo golpe de Fada que não é potenciador soma `weak` acúmulos por acerto, padrão 1; os outros tipos não), aplicado em `strike`; `weak_apply(ref, n)` e `weak_stacks(ref)`.
  - Check `tools/check_fada_t1.gd` (`FADA_T1_OK`, `--fixed-fps 60`): só golpe de Fada aplica, 1 por acerto e `weak` 2 soma 2, teto 6, 4 s e renova, some depois de 4 s, Fada recebe
    metade (3 → 2, 1 → 1), multiplicador 0,76 com 3 e piso 0,55 com 6, swap-remove, nó selvagem e **contato real**: o jogador perde ~55% da vida com o inimigo com 6 acúmulos.
  - Suíte: 148 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas, abates **iguais aos do T0**, 0 erros; ms 9,1–13,6, ~+0,6 ms acima do T0 em todos os casos, inclusive no `ref`,
    então é variação da máquina): Brilho 7345, Brincadeira 8508, Voz 5284, Lua 8199, Fechadura 9678, Vento 14, Beijo 24, Quebra 488, os 8 juntos 5578, evoluídos 5887.
  - Limites: sem desenho da Fraqueza (T6); os tiros dos chefes do `milestone_boss`/`mewtwo_boss` (`boss_shot.gd`, nós próprios que não são `WildEnemy`) não leem a Fraqueza; o teste
    não tem uma espécie de Fada no elenco, então a metade foi testada marcando o tipo à mão (a detecção usa o mesmo código das outras).
- **T2 (2026-12-07) — mecânica base dos 8** (só lógica; o desenho vem no T6; as evoluções ficam para o T3):
  - **Vento de Fada (`curl`):** cada pétala do `nova` gira a velocidade a 2,2 rad/s e desenha a espiral (reusa o laço do zigue-zague do Psíquico com a troca de lado adiada para nunca).
  - **Brilho Deslumbrante (`flash`):** contador por golpe em `_aura`: a cada 4 pulsos o clarão bate ×3 (`FLASH_MUL`) e soma +1 de Fraqueza em quem pega.
  - **Beijo Drenante (`kissBack`, `drain`):** ao acertar, o beijo dá a volta para o jogador (reusa o voo de volta do bumerangue), atravessa todos com 50% do dano e a cura chega com ele:
    `drain` × (1 + 0,1 por acúmulo de Fraqueza do alvo), até ×1,6 (`_kiss_turn`, `_kiss_home`; o número de acúmulos fica em `roll_n`, porque `fight` é de 8 bits).
  - **Brincadeira Brutal (`rapid`, `scatter`):** os 3 golpes já saíam pelo `rapid` do melee; agora cada um sai para um lado sorteado de ±0,4 rad (só para Fada).
  - **Voz Desarmante (`echo`):** `_echo` e `PEND_ECHO`: 3 anéis (o 1º já e os outros a cada 0,18 s) de 50% a 100% do raio, cada um fere e empurra.
  - **Explosão Lunar (`aimed`, `weakAdd`):** a primeira lua cai no inimigo mais perto (`nearest_ref`), e ao pousar soma +2 de Fraqueza em todos dentro (`_weak_burst`).
  - **Fechadura de Fada (`stun`):** quando o anel é pisado, todos dentro ficam presos 1 s (chefes ×0,35) (`_lock_stun`).
  - **Quebra Espiritual (`bowl`):** `_bowl`: o último cruzado leva a investida e mais o soco de 40% do dano e voa 100 px; quem está no caminho leva 60% do dano.
    **Desvio:** o voo é instantâneo (no web o inimigo é seguido por 0,45 s e bate nos outros durante o voo); chefes e pesados não voam.
  - Check `tools/check_fada_t2.gd` (`FADA_T2_OK`, `--fixed-fps 60`), um bloco por golpe: curva de ~1,1 rad em 0,5 s, pulsos 1 a 3 iguais e o 4º ×3 com 5 de Fraqueza, cura 1,1 e 1,6, 3 golpes
    contra 1, anéis por distância (3, 2 e 1), lua no mais perto com 3 de Fraqueza, fechadura que prende 1 s, investida que lança o último.
  - Suíte: 149 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas, abates iguais, 0 erros; ms 5,8–14,7; ms ~+1 sobre o T0 em todos, inclusive no `ref`, é a máquina): antes → depois
    (abates): Beijo 24 → **6244**, Voz 5284 → **8006**, Quebra 488 → **8061**, Brilho 7345 → 8211, Lua 8199 → 8600, Brincadeira 8508 → 8183, Fechadura 9678 → 9488, Vento 14 → 13 (as pétalas
    sozinhas, 9 de dano, não matam a horda: fica para o balanceamento do T7); os 8 juntos 5578 → 6222, evoluídos `fad_evo` 5887 → 4973 (as evoluções ainda são só números), `fad_cast` 2973 → 4982.
  - Limites: sem desenho; as evoluções vêm no T3; a Fechadura não faz o inimigo "saltar" como no web.
- **T3 (2026-12-07) — evoluções** (só lógica; o desenho vem no T6):
  - `twinSpiral` (Vento: segunda espiral girando ao contrário), `dazzle` (Brilho: clarão atordoa 0,5 s quem está com Fraqueza no teto; 1 vez a cada 3 s por inimigo, chefes não),
    `relaunch` (Beijo: com a vida cheia sai de novo contra outro inimigo), `rollCloud` (Brincadeira: nuvem rolando 150 px, 80% do dano), `echo` 4 + `charmMax` (Voz: quem leva 3 anéis
    fica com a Fraqueza no teto; chefes +2), `shards` (Lua: 4 lascas em X, 40% do dano, atravessam 1), `lockPull` (Fechadura: puxa quem está num raio 1,6× maior), `hitRun` (Quebra: volta
    ao ponto de partida 0,15 s depois).
  - Check `tools/check_fada_t3.gd` (`FADA_T3_OK`, `--fixed-fps 60`): espiral dupla, atordoamento do clarão, nuvem a 140 px, Fraqueza no teto, lascas, puxão e volta. O `relaunch` não tem
    bloco próprio no check (só o código e o dado); conferir no T7 com o bot.
- **T4 (2026-12-07) — os 2 ataques novos** (propostas Q2: Encanto e Névoa Encantada; só lógica, o desenho vem no T6):
  - **Encanto (`charm`)**, `homing`: cd 2,2 · dano 28 · vel 170 · vida 2,4 s · `homing` 6 · alcance de mira 300 · `stun` 0,6. O coração sai para o inimigo de **maior vida atual**
    (`Combat.strongest_pick`, empate pelo mais perto); ao acertar deixa a Fraqueza no teto e o prende 0,6 s (chefes ×0,35). Escada: +45% dano, −20% cd, +1 coração, +40% dano e −20% cd.
    Evolução "Encanto Duplo" (`charm2`, `evo_needs` atk): ×1,5 dano, +1 coração em outro forte e, se o alvo já estava no teto, rebate em até 2 vizinhos (110 px, 60% do dano).
    **Desvio:** o rebote é instantâneo (sem coração voando).
  - **Névoa Encantada (`misty-terrain`)**, `kind` `vortex` com `terrain` 1 (reusa a entidade `ZONE`; a primeira versão usava um kind `mist` que o `MoveCaster` não conhecia, corrigido no T5): cd 3,0 · dano 4 · raio 80 · 5 s · tique 0,5 s com +1 de Fraqueza (além do +1 do próprio acerto), segue o jogador a 60 px/s,
    no máximo 3. Escada: +40% dano, +25% raio, +40% duração, −20% cd e +40% dano. Evolução "Névoa Densa" (`mistBurst`, `evo_needs` area): ×1,5 dano, +30% raio e, ao se dissipar,
    estoura em quem ficou com 50% do dano total que a névoa deu. **Desvio:** estoura ao fim (o plano dizia "quem sai da névoa").
  - Dados em `data/moves.json`; `charm` e `misty-terrain` entram em `NEW_MOVES` de `check_moves_t1_levels.gd`. Código: `_charm_targets`/`_charm_hit` em `shot_system.gd`, `strongest_pick` em `combat.gd`, `_mist_terrain`/`_mist_step` em `area_system.gd`.
  - Check `tools/check_fada_t4.gd` (`FADA_T4_OK`): mira no mais forte, Fraqueza no teto e preso, 2 corações e rebote, névoa que soma e some em 5 s, estouro final.
  - Verificado: checks de golpes, upgrades, dragão e Fada passam; `check_upgrades_ui_t5` falha igual à cópia de base (já falhava antes). Suíte completa e estresse **não** rodados neste passo (ficam para o T7).
  - Limites: sem desenho (T6); P6 (Geocontrol + Encanto) e P7 (Névoa + Brilho) entram no T5; números finos pelo bot no T7; a carta dos 2 golpes e a lista de golpes de Fada no jogo
    (o dono chama de "12 no total") não foram conferidas na interface.
- **T5 (2026-12-07) — os pares** (lógica sem texto na carta; cada par só vale com o outro golpe/efeito presente; números em `balance.json` `fairy`; só lógica, o desenho vem no T6):
  - **P1 Vento + Brilho:** no clarão, as pétalas dentro do raio ficam com ×1,5 de dano e +1 perfuração (`ShotSystem.brighten_petals`). Sem guarda de "já brilhante": um 2º clarão sobre a mesma pétala soma de novo (o clarão sai a cada ~2 s e a pétala vive menos).
  - **P2 Beijo + Luar:** cura × (1 + 0,1 por acúmulo do Luar, até +40%) (`ShotSystem.kiss_heal`).
  - **P3 Brincadeira + Voz:** cada anel da Voz incha o raio da briga +20% por 1 s (até +60%, `_swell`).
  - **P4 Lua + Fechadura:** a primeira lua cai na fechadura mais perto do alvo e a dispara; quem estava preso leva +30% do dano da lua (`_lock_near`, `_moon_lock`).
  - **P5 Quebra + Fechadura:** a investida, e o inimigo lançado, disparam as fechaduras que cruzam (`_lock_cross`).
  - **P6 Geocontrol + Encanto:** **desvio:** o plano pedia +1 de Fraqueza extra a cada 2 acúmulos, mas o Encanto já deixa a Fraqueza no teto; então cada 2 acúmulos alongam o atordoamento em 0,15 s.
  - **P7 Névoa + Brilho:** o clarão soma +1 de Fraqueza em todos que estão dentro de qualquer névoa (`_mist_weak`).
  - Check `tools/check_fada_t5.gd` (`FADA_T5_OK`), com e sem cada par (P1, P4, P5 e P7 comparam com o golpe parceiro fora da mão). Atenção para quem escrever novos checks: o jogador lança sozinho o que está equipado,
    então equipar o golpe muda o estado; os checks controlam isso (por exemplo, P6 não equipa o Geocontrol).
  - Verificado: checks de golpes, Fada, Dragão, Pedra, Lutador e upgrades passam (exceto `check_upgrades_ui_t5`, que já falhava na cópia de base). Suíte completa e estresse **não** rodados neste passo (T7).
  - Limites: companheiros não leem pares; sem desenho dos pares (T6); números dos pares de partida, ajuste pelo bot no T7.
- **T6 — visual (feito em 2026-12-07, subagente).** Desenho próprio do Godot (não o do web): encanto em rosa, prata e lavanda, com brilhos de
  quatro pontas, corações e purpurina, liso (sem células de 2 px), com luz somada; menta só na cura do Beijo e dourado pálido só nos pares; sem
  laranja de fogo. Só desenho: nenhum número, dado ou lógica mudou (`combat.gd`, `balance.gd`, `buffs.gd`, `move_bag.gd`, `move_caster.gd`,
  `data/moves.json` e `data/balance.json` iguais à cópia `base_t5fada`, por `cmp`).
  - Arquivos novos: `scripts/fairy_fx.gd` (efeitos), `shaders/fx_fairy_type.gdshader` (modos 0–14, 30, 40–43, 50, 60–63; `blend_premul_alpha`:
    brilho somado e corpo na mesma passada), `shaders/fairy_common.gdshaderinc` (paleta, brilho, coração, pétala, crescente, raios, ruído),
    `tools/check_fada_t6.gd` (`FADA_T6_OK`, `--fixed-fps 60`). FireFx ganhou 4 camadas de Fada (ar, chão, acertos, Fraqueza) e as luzes
    `LIGHT_FAIRY`/`LIGHT_FAIRY_SILVER` (`fx_glow.gdshader`, cores 10 e 11); o ShotSystem ganhou os looks 60 (pétala), 61 (beijo), 62 (coração do
    Encanto), 63 (lasca da lua, `moonblast#shard`) e 64 (nuvem rolando, `play-rough#roll`) no `shot_blob.gdshader`, com a cor de desenho escrita
    no `_sync_draw` (lado da curva e pétala acesa; beijo que volta, relançado e força da cura); o AreaSystem ganhou 2 camadas vivas de Fada (lua
    caindo e alvo, fechadura armada com o anel de fadas, Névoa Encantada com o pulso do tique).
  - Ganchos (só chamadas de desenho): `area_system.gd` `_melee` (`play-rough`, com `_swell` do P3), `_aura` (`dazzling-gleam`: pulso e clarão;
    atordoado do `dazzle`; P1 pelo retorno de `brighten_petals`), `_dash`/`_bowl`/`_spirit_back`, `_echo_ring` (anel e o coração do `charmMax`),
    `_meteors` (`_vis` = lua na fechadura, P4), pouso do `METEOR`, `_moon_lock` (P4), `_lock_cross` (P5), estouro da `MINE` de Fada (salto, anel que
    prende `stun` s, puxão do `lockPull`), `_mist_weak` (P7), `_mist_step` (estouro do `mistBurst`), `_roll_cloud`, `_draw` (sem as marcas
    provisórias de lua e mina de Fada), `_draw_live` → `_draw_fairy`; `shot_system.gd` `fire` (flor de saída da nova), `_kiss_turn` (marca),
    `_kiss_home` (cura, lua do Luar no P2, relançamento), `_charm_hit` (rebote), `_charm_apply` (selo que vive o atordoamento; maior com o
    Geocontrol, P6), `brighten_petals` (marca de desenho na cor), `_end_fx`, `_sync_draw`; `horde_system.gd` e `wild_enemy.gd`: marca da Fraqueza
    (anel rosa-prata no pé com 1 a 6 pontos acesos e purpurina que escorre), fora da fila de indicadores, na batida lenta, como a Ferida.
    `check_dragao_t6.gd` passou a aceitar camadas depois das de Dragão.
  - Tetos por tique: acertos pequenos (pétala, beijo, coração, lasca, nuvem, atordoado do clarão, coração da Voz) 8; fechadura disparada por fora,
    rebote do Encanto e onda da névoa 4. A marca da Fraqueza usa a camada própria (192, descarta a mais velha), como a Ferida.
  - Estresse (Cleffa, 2 rodadas cada, abates e nós iguais entre rodadas, 0 erros; antes = cópia `base_t6fada` → depois, ms / abates): `ref`
    10,1–10,3 / 5852 → 10,1–10,2 / 5852; Vento 5,3 / 13 → 5,4 / 13; Brilho 10,0–10,1 / 8211 → 10,2 / 8211; Beijo 9,0–9,1 / 6244 → 8,9–9,1 / 6244;
    Brincadeira 9,9–10,0 / 8183 → 10,1–10,3 / 8183; Voz 10,1 / 8006 → 10,2–10,4 / 8006; Lua 10,1–10,2 / 8600 → 10,2 / 8600; Fechadura 10,8–11,1 /
    9488 → 10,6–10,9 / 9488; Quebra 10,2 / 8061 → 10,5–10,7 / 8061; Encanto 5,3 / 15 → 5,4–5,5 / 15; Névoa 9,7–9,8 / 7388 → 9,8–10,0 / 7388; os 10
    `all10` 10,6 / 5362 → 10,6–10,8 / 5362; evoluídos `evo10` 11,0 / 8739 → 11,0–11,1 / 8739; evoluídos com `--cast` 13,7–13,8 / 12378 →
    13,9–14,1 / 12378. **Abates idênticos** (o visual não mexeu na lógica); custo +0,0 a +0,4 ms. Nós: +4 (as 4 camadas do FireFx) e, onde antes
    nenhum efeito nascia (Vento sozinho 511 → 572), o FireFx inteiro passa a existir; nenhum nó por entidade. Script `meas_fada6.sh` no scratchpad.
  - Capturas em `docs/plans/golpes-fada-capturas.png` (janela real, `--fixed-fps 60`, clareira com inimigos parados): os 10 golpes, as evoluções,
    a marca da Fraqueza e os 7 pares.
  - Limites: Geocontrol e Luar não ganharam desenho próprio (só aparecem nos pares P2 e P6); as lascas da lua evoluída são pequenas e rápidas e
    pouco aparecem na folha; a marca da Fraqueza com centenas de inimigos ao mesmo tempo pode piscar (a camada descarta a mais velha, como a
    Ferida); o rastro da Quebra fica em parte fora do recorte da folha; a curva da pétala no desenho é exagerada (só o desenho); companheiros
    usam o mesmo desenho, sem conferência própria; sem conferência à mão numa partida jogada.
- **T7 (2026-12-07) — equilíbrio e fechamento.**
  - **Bot** (`tools/sim_run.gd`, modo fácil, 900 s, sementes 1 a 4, soma de abates por espécie; o bot morre aos 110–390 s): com os 10 ataques, pares e visual, sem ajuste: Cleffa 767, Togepi 692, Snubbull 624, Flabébé 680, média **691**
    (−31% da mediana ≈ 1004). Com dano ×1,25: 681 (sem ganho, o bot é ruidoso). Com **dano ×1,7** nos 8 ataques que vêm do web (`FAIRY_DMG` em `check_moves_t1_levels.gd`; `data/moves.json`):
    Cleffa 739, Togepi 770, Snubbull 869, Flabébé 802, média **795** (−21%; repetido, mesmo resultado). Com ×1,9 deu 744: o dano é uma alavanca fraca, a faixa de 740–800 é o platô.
    **Desvio aceito:** −21% fica 1 ponto fora dos ±20%; o Dragão fechou em −19%, a Pedra em 839. Para entrar na faixa o caminho é a recarga (`cd`), como no Fogo, não feito aqui. Encanto e Névoa ficaram com os números de partida.
  - **Suíte:** 150 checks; passam todos, menos 5 que **falham igual na cópia de antes (`base_fada`)**: `check_gacha_t3`, `check_gacha_t4`, `check_run_end_t3`, `check_tide_t5`, `check_upgrades_ui_t5`.
    Nenhum toca nos golpes de Fada; as causas não foram investigadas. `save.json` igual (hash antes e depois, nos 2 projetos de usuário).
  - **Estresse** (Cleffa, `--fixed-fps 60`, 1000 inimigos, 2 rodadas, 0 erros, abates e nós iguais entre as rodadas): `ref` 11,1–11,4 ms / 5852; Brilho 11,8 / 9291; Beijo 10,8 / 7352; Brincadeira 11,5 / 8687; Voz 10,0 / 4046; Lua 12,1–12,3 / 9807; Fechadura 12,1 / 9465;
    Quebra 11,0–11,6 / 5707; Névoa 10,6 / 7570; os 10 juntos 12,2–13,1 / 8770 (nós 1642); os 10 evoluídos 12,2–12,6 / 9655; evoluídos com `--cast` 14,7–15,0 / 10174 (nós 2158). Meta de 60 FPS (≤ 16,7 ms de média) cumprida.
    Vento e Encanto sozinhos matam quase nada (30 e 35 abates): as pétalas e o coração único não limpam a horda; só têm efeito somados aos outros.
  - **Docs:** `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` atualizados (Fada sai da lista de provisórios: 156 ataques, 135 com visual, 26 provisórios).
  - **Critérios de aceite (seção 9):** 1 a 6 conferidos nos checks T1 a T6 e no estresse; 7 com o desvio acima; 8: suíte com as 5 falhas antigas e `save.json` igual.
  - **Não verificado:** partida jogada à mão; a Fada com companheiros e os pares lidos por eles; a carta dos 2 golpes novos na interface; o bot com as espécies de dois tipos; Fraqueza em centenas de inimigos ao mesmo tempo (a marca pode piscar).
- **T7, balanceamento extra (2026-12-07):** tentativa de entrar nos ±20% pela recarga, com o dano em ×1,7. Bot, 4 espécies × 4 sementes, média de abates: recarga ×1,0 **795**; ×0,8 **793** (Cleffa 885, Togepi 817, Snubbull 604, Flabébé 866); ×0,65 **772**.
  A recarga não move o resultado: o bot morre aos 110–390 s e o platô é 750–800, com ruído de ±50 entre execuções parecidas. **Mantido ×1,7 de dano e a recarga do web** (menos desvios nos dados). −21% fica dentro do ruído da medição e perto do Dragão (−19%).
  Se o dono quiser mais, a alavanca que falta é a defesa (a Fraqueza fica como no web, Q3), não o dano nem a recarga.
