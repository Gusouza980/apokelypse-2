# Plano: golpes de Sombrio (regra do tipo + evoluções + 5 golpes novos + pares que combinam)

- Data: 2026-12-07
- Estado: **concluído em 2026-12-07** (T0 a T7 feitos; dono aprovou a proposta: regra Anticura + Medo e os 5 golpes novos). Equilíbrio fora da faixa (−31% da mediana no bot): ver T7.
- Pedido original (dono), o mesmo das fatias de Lutador, Pedra, Dragão, Fada e Aço: (A) refatorar os ataques que já existem (animação,
  equilíbrio e evoluções que hoje são genéricas e sem efeito marcante); (B) planejar ataques e potenciadores novos da franquia, de
  modo que o tipo fique com **12 golpes no total** (10 ataques + 2 potenciadores); e pensar em **sinergias entre os golpes do tipo**
  para o jogador montar a combinação de que mais gosta (sem texto na carta). Pedido de hoje: "Aceito assim [o Aço]... Perfeito. Pode
  seguir" (a próxima da ordem de `docs/ataques-sem-animacao.md` é o **Sombrio**, 61 espécies, 5 ataques sem animação).
- Regra do dono que vale aqui: todo trabalho visual vai para um subagente Opus 5.5, esforço médio (T6).
- **Fonte no web (`a8ed181e`): quase nada.** O web não tem `docs/ataques/sombrio-fichas.md` nem `combat-dark.js`. Só existem
  `js/data/moves/dark.js` (5 ataques e 2 buffs, **`evoMods` vazio**: todos evoluem pela regra genérica do `kind`) e a **Anticura**
  (`healCut`, em `js/data/type-status.js`: cap 8, 5 s, metade para o Sombrio, `max(0,2; 1 − 0,1 × acúmulos)` na **cura do inimigo**). No web
  não há inimigo que cure (os curandeiros foram tirados "por ora"), e o port também não tem: **a Anticura não faz nada hoje, nos dois jogos.** Então este
  tipo é um desenho novo do port, como o Lutador e a Pedra (que também não tinham regra no web), e o desvio da regra do tipo fica documentado aqui.

## 1. Resultado visível ao jogador

- O Sombrio passa a ser o tipo do **traiçoeiro**: golpes rápidos e baixos que **põem medo** (o inimigo foge e não fere), **caçam quem foge ou está
  distraído** e **tiram o que o inimigo tem** (escudo, direção, calma). Hoje são 5 golpes genéricos sem efeito do tipo.
- Os 5 ataques de hoje deixam de ser "projétil/área genérica": cada um faz o que a ficha diz, com **evolução que muda o golpe**.
- Entram os **5 ataques novos** (proposta Q2) e **pares** de golpes que se reforçam, sem texto na carta.
- Cada golpe tem desenho próprio em roxo-noite e magenta-escuro (hoje todos usam o desenho provisório).

## 2. Fora de escopo

- Outros tipos (Fantasma, Gelo). Coop, PvP, discos (MT), Firebase e clima (CLAUDE.md 2.4). Mexer nos potenciadores além de `desc` e desenho
  (Trama Maldosa e Afiar Garras continuam como estão; só entram nos pares).
- Curandeiros inimigos (a Anticura de cura continua inerte: não criamos inimigo curandeiro só para ela).

## 3. Contexto: o que já existe no port e o que falta

Os 5 ataques e os 2 potenciadores **já estão em `data/moves.json`** (números do web, com o bônus de corpo a corpo na Mordida: dano 14 → 17, raio 46 → 58,
arco 1,5 → 1,88). Nenhum tem comportamento do tipo; o port nem tem a Anticura. O `level_offer.gd` já mapeia `"dark": "healcut"` no rótulo da carta.

| Golpe (id) | Forma | Números de hoje (dados) | Evolução já nos dados (genérica do `kind`) |
| --- | --- | --- | --- |
| Mordida (`bite`) | melee | cd 0,45 · dano 17 · raio 58 · arco 1,88 · empurra 70 | ×1,9 dano, +30% raio, 360° |
| Pulso Sombrio (`dark-pulse`) | nova | cd 1,15 · dano 14 · 10 projéteis · vel 240 · fura 1 · vida 1,1 s | +6 projéteis, ×1,6 dano, +1 fura |
| Sombra Noturna (`night-shade`) | aura | cd 0,5 · dano 9 · raio 72 | ×1,8 dano, +35% raio |
| Soco Enganador (`sucker-punch`) | homing | cd 0,7 · dano 22 · vel 330 · `homing` 6 | ×1,8 dano, +2 projéteis maiores |
| Talho Noturno (`night-slash`) | spin | cd 1,0 · dano 11 × 3 voltas · raio 62 | ×1,8 dano, +1 giro, +20% raio |
| Trama Maldosa (`nasty-plot`) | buff | +13% ataque especial, 5 acúmulos, 7 s | não evolui |
| Afiar Garras (`hone-claws`) | buff | +10% ataque físico, 5 acúmulos, 7 s | não evolui |

### 3.1 Regra do tipo (proposta, ver Q1): Anticura vira **Medo**

- **Anticura** (web, mantida): cada golpe de Sombrio que não é buff soma **1 acúmulo** (cap 8, 5 s, renova; Sombrio recebe metade) e, como no web,
  `max(0,2; 1 − 0,1 × acúmulos)` na cura do inimigo (inerte hoje, fica para quando houver curandeiro).
- **Medo (novo, desvio do port):** com **6 ou mais** acúmulos, o inimigo **foge** do jogador por 1,5 s (não fere no contato nem atira) e a Anticura
  cai para 2; o mesmo inimigo só se assusta de novo depois de 4 s. Chefe, juiz e final: não fogem, só ficam 35% mais lentos por 1,5 s (como a Paralisia nos chefes).
  Alguns golpes assustam direto (`fear` segundos), sem esperar os 6 acúmulos.
- **Perseguição:** golpes com `chase` causam ×1,5 em quem **está fugindo** (Medo) ou foi **empurrado** nos últimos 0,5 s (o web chama de Pursuit).
- Os números ficam em `data/balance.json` (`status`: `curse_*`, `fear_*`) e `dark` (pares), para o dono ajustar sem mexer em código.

## 4. Os 12 golpes (proposta)

**Identidade do tipo:** assustar, perseguir e tirar o que o inimigo tem. Papéis: **Assustar** (Pulso, Rosnado), **Perseguir** (Soco Enganador, Perseguição,
Mordida), **Tirar** (Derrubar, Retaliação), **Girar/cercar** (Talho, Sombra), **Buffs** (Trama, Garras).

### 4.1 Os 5 de hoje, com evolução com comportamento (propostas; hoje a evolução é só número)
| Golpe | Comportamento base | Evolução (muda o golpe) |
| --- | --- | --- |
| Mordida | morde e, se o inimigo tem Medo, ×1,5 (Perseguição); empurra | 360° + **segunda mordida** em quem fugiu (salta até 110 px) |
| Pulso Sombrio | onda que **assusta** (`fear` 1 s) quem atravessa | onda dupla: a segunda vai 0,3 s depois e assusta de novo |
| Sombra Noturna | aura que dá Anticura a cada tique | **rouba**: quem morre dentro dá 1 acúmulo de Trama (buff) ao jogador |
| Soco Enganador | teleguiado que **busca o mais longe do jogador / quem foge** | +2 socos e quem leva dois seguidos fica com Medo |
| Talho Noturno | giro; cada volta dá +1 Anticura | a última volta é um **talho em cruz** que atravessa o Medo |

### 4.2 Potenciadores
Trama Maldosa e Afiar Garras como estão (só ganham desenho e entram nos pares).

### 4.3 Os 5 ataques novos (propostas, ver Q2)
| Golpe (id) | Forma | Ideia (golpe da franquia) | Papel |
| --- | --- | --- | --- |
| **Rosnado** (`snarl`) | cone | cone que assusta (`fear` 1,2 s) e **enfraquece** o ataque dos atingidos (a Fraqueza da Fada não, só −15% de dano causado por 3 s) | Assustar |
| **Perseguição** (`pursuit`) | dash curto | investida que atinge o mais longe/fugindo, ×1,5 em quem foge, e volta | Perseguir |
| **Derrubar** (`knock-off`) | melee pesado | pancada que **tira o escudo** do alvo (e a Armadura/Anticura vira Medo se tinha 4+) e empurra | Tirar |
| **Retaliação** (`payback`) | área em volta | guarda o dano que você recebeu nos últimos 4 s e o **devolve** em área quando lança (×0,5 do guardado, mín. 20) | Tirar |
| **Ladrão** (`thief`) | homing curto | bolinha que rouba XP: o inimigo atingido solta uma gema extra (chance 15%), sem vida nova | Tirar |

Os números iniciais (cd, dano, raio) ficam para o T4, na mesma régua dos 5 de hoje; o bot ajusta no T7.

## 5. Pares que combinam (sinergia sem texto na carta; propostas)

| # | Par | O que muda |
| --- | --- | --- |
| P1 | Soco Enganador + Pulso Sombrio | o Pulso assusta e o Soco **caça os assustados** (mira neles, ×1,5) |
| P2 | Mordida + Rosnado | quem o Rosnado assustou leva a Mordida ×1,5 e a Mordida não perde o alvo quando ele foge |
| P3 | Perseguição + Pulso | a Perseguição salta até 140 px para o último assustado e recarrega 30% mais rápido |
| P4 | Derrubar + Sombra Noturna | quem perde o escudo dentro da Sombra ganha 3 de Anticura de uma vez |
| P5 | Retaliação + Afiar Garras | cada acúmulo de Afiar Garras soma +10% ao dano devolvido |
| P6 | Talho Noturno + Trama Maldosa | cada volta soma +1 de Anticura por acúmulo de Trama (até +3) |
| P7 | Ladrão + Sombra Noturna | quem morre dentro da Sombra solta uma gema extra (chance +10%) |

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com 4 espécies de Sombrio puro no primeiro estágio: Poochyena (261), Purrloin (509), Zorua (570) e
  Absol (359), comparando com os controles nas **mesmas sementes**.
- **Meta:** soma de abates dentro de **±20% da mediana** dos tipos já reformulados (≈ 1004). Aprendizado da Fada e do Aço: o bot trava num platô de 600–800 e não mede buffs; tentar **dano ×1,7 uma vez**, registrar, e deixar o dono decidir se o resultado fica fora da faixa.
- **Cuidados:** o Medo tira inimigos da frente e pode inflar a sobrevivência do bot; limites nos chefes e nos 4 s entre sustos. Perseguição ×1,5 em quem foge soma com o dano de Sombrio, vigiar o teto.
- **Desempenho:** 60 FPS com os 10 ataques lançando; abates iguais entre duas rodadas só valem no mesmo código (o estresse varia com qualquer mudança); só o tempo por quadro conta. Sem alocar no laço (estado de Medo e Anticura em arrays da horda).

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; bot e estresse antes; conferir os números dos dados contra o web; achar onde o inimigo se move e fere (contato, tiros, chefes) | números no registro |
| T1 | Anticura e Medo | `curse`/`curse_left`/`fear_left` na horda e nos nós (arrays tipados), aplicado por golpe de Sombrio; fuga do inimigo e sem dano de contato; chefes ×0,35; `balance.json` | check com a tabela 3.1 |
| T2 | Mecânica base dos 5 | `fear` do Pulso, Perseguição ×1,5 (`chase`), busca do Soco, Anticura dos tiques | check por golpe |
| T3 | Evoluções | segunda mordida, onda dupla, roubo da Sombra, socos que assustam, talho em cruz | check por golpe e evolução |
| T4 | 5 ataques novos | Rosnado, Perseguição, Derrubar, Retaliação e Ladrão (ou os que o dono escolher) com escada de 4 melhorias e evolução | check por golpe |
| T5 | Pares | P1 a P7, lidos se o outro golpe/buff está equipado | check par a par; medição |
| T6 | Visual | **subagente Opus 5.5 médio:** 10 golpes, evoluções, marca de Anticura e Medo no inimigo, buffs, pares | folha de capturas; medição |
| T7 | Fechamento | suíte, desempenho, bot (seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — Regra do tipo:** (A) **Anticura + Medo** (seção 3.1: 6 acúmulos assustam, golpes de Perseguição batem ×1,5 em quem foge); (B) **só Perseguição**: sem estado novo, ×1,5 em quem foi empurrado ou atordoado e a Anticura inerte do web; (C) **Anticura inerte** como no web, e a identidade vem só dos golpes e dos pares.
  *Proposta: A, porque dá ao Sombrio um papel que ninguém tem (afastar a horda) e usa o estado do web.*
- **Q2 — Os 5 ataques novos:** Rosnado, Perseguição, Derrubar, Retaliação e Ladrão, ou trocar algum (ex.: Ataque Surpresa, Surra, Provocação)? *Proposta: esta lista.*
- **Q3 — 12 no total:** 10 ataques + 2 potenciadores, então entram **5 novos**. *Proposta: assim.*
- **Q4 — Medo foge de verdade** (o inimigo anda para longe 1,5 s): exige um modo de movimento novo na horda. *Proposta: sim, reaproveitando o campo de fluxo ao contrário (ou o vetor oposto ao jogador, sem pathfinding).*
- **Q5 — Evoluções da seção 4.1** (todas com comportamento novo; o web só tem números). *Proposta: esta lista.*
- **Q6 — Pares:** os 7 da seção 5. Quer trocar algum? *Proposta: esta lista.*
- **Q7 — Subagente do visual:** Opus 5.5, esforço médio (regra permanente). *Proposta: sim.*

## 9. Critérios de aceite

1. Anticura e Medo batem com a seção 3.1, conferidos em check (acúmulos, teto, 5 s, metade em Sombrio, susto aos 6, 4 s de carência, chefe ×0,35, fuga sem dano de contato).
2. Os 10 ataques existem, saem nas cartas do tipo Sombrio e as 10 evoluções fazem o que a seção 4 diz, em check por golpe.
3. Cada par P1 a P7 muda o resultado de forma medida (com o par × sem o par).
4. Os 10 golpes, as evoluções e as marcas de Anticura e Medo têm visual próprio, em capturas.
5. Estado novo e golpes em arrays tipados, sem alocar no laço.
6. Sem regressão: sem golpe de Sombrio, mesmo custo por quadro; 60 FPS de média também com os 10 ataques lançando.
7. Equilíbrio dentro da meta da seção 6 (ou desvio justificado e aceito pelo dono).
8. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- O Medo mexe no movimento da horda (`horde_system.gd`) e dos nós: o menor desvio possível (um vetor oposto ao jogador com a velocidade do inimigo), testado com o campo de fluxo e as paredes (`walk_grid`).
- Inimigo assustado não pode atravessar parede nem sair do mapa; chefes e juízes ficam fora da fuga.
- Retaliação guarda dano recebido: ler no `hurt` do jogador sem alocar (anel de capacidade fixa, 4 s).
- Ladrão mexe em drops (gema extra): só pela API existente de soltar gema, sem inflar XP além da meta.
- Há outra sessão do Claude trabalhando em Articuno, Mew e Moltres, `rift_system`, `run_director`, `dev_panel`, `dev_move_picker` e
  `level_offer`: não mexer neles (o rótulo `healcut` do `level_offer` já existe).

## 11. Registro

- **T0 (2026-12-07) — base:** cópia do projeto de antes em `base_sombrio` (scratchpad).
  - **Números conferidos contra o web** (`js/data/moves/dark.js`): os 5 ataques e os 2 potenciadores batem; a Mordida está nos dados **já com o bônus de corpo a corpo** (14 → 17, raio 46 → 58, arco 1,5 → 1,88). `evoMods` está vazio no web.
  - **Onde o inimigo se move e fere:** o movimento da horda e o toque estão no laço de `horde_system.gd` (`tick`, depois do bloco do atordoado), com `Wild.free_step` para as paredes; o tiro e o salto saem de `_special`;
    os nós usam `wild_enemy.gd` `_physics_process` (bloco `stun_t`). A Paralisia (cap 8, trava ao chegar) é o molde do Medo.
  - **Espécies do bot** (Sombrio puro no 1º estágio): Poochyena 261, Purrloin 509, Zorua 570, Absol 359.
  - **Bot antes** (modo fácil, 900 s, sementes 1 a 4, soma de abates): Poochyena 462, Purrloin 464, Zorua 574, Absol 806; **média 577** (mediana alvo ≈ 1004; faixa 800–1200).
  - **Estresse antes** (Poochyena, `--fixed-fps 60`, 0 erros; ms / abates): `ref` 10,7 / 5852, `ref_cast` 13,7 / 10271; golpes sozinhos: Mordida 10,5 / 8552, Pulso 10,7 / 8590, Sombra 9,7 / 4489, Soco 10,8 / 8714, Talho 10,1 / 5951; os 5 juntos
    `drk_all` 11,2 / 9568, evoluídos `drk_evo` 10,9 / 6670, `drk_cast` 13,9 / 11035, `drk_evo_cast` 14,7 / 12402 (p99 27–29). Scripts no scratchpad: `meas_dark.sh <dir>`, `dark_bot.sh <dir> <saida>`. (Como no Aço, o número de abates do estresse só serve entre execuções do mesmo código.)
- **T1 (2026-12-07) — Anticura e Medo** (só lógica; o desenho vem no T6):
  - **Horda** (`horde_system.gd`): arrays tipados `curse`/`curse_left` e `fear_left`/`fear_cool`, zerados no spawn, copiados no swap-remove, redimensionados e contados no tick; `FLAG_DARK` (Sombrio recebe metade). `curse_add(i, n)` soma até 8 e renova 5 s e, ao chegar a 6, chama
    `fear_add`: foge 1,5 s, a Anticura cai para 2 e há carência de 4 s (o mesmo inimigo só se assusta de novo depois). `heal_mul(i)` = `max(0,2; 1 − 0,1 × acúmulos)` (a cura do web, inerte). **Fuga:** o bloco do Medo vem logo depois do bloco do atordoado,
    foge pelo vetor oposto ao jogador com a velocidade normal (lentidões valem) e `Wild.free_step` (paredes), vira o sprite e **não ataca nem atira** (`continue` antes dos especiais e do toque).
  - **Nós** (`wild_enemy.gd`): `curse`, `_fear_left`, `_fear_cool`, `curse_add`, `fear_add`; o selvagem comum foge pelo mesmo vetor; **chefe, lendário e final não fogem, só ficam 35% mais lentos** pelo mesmo tempo (`slow`).
  - **Combate** (`combat.gd`): `_p_curse` (todo golpe de Sombrio que não é buff soma `curse`, padrão 1) e `_p_fear` (segundos de Medo direto, campo `fear`), `curse_apply`, `curse_stacks`, `fear_apply`, `is_afraid`.
  - **Dados:** `balance.json` `status` (`curse_*`, `fear_*`), lidos por `balance.gd`.
  - **Check:** `tools/check_dark_t1.gd` (`DARK_T1_OK`): só Sombrio aplica (buff e outros tipos não), 1 por acerto e `curse` 2, 5 s e renova, teto 8, metade em Sombrio, cura a 70% com 3 acúmulos, susto aos 6 (não aos 5), carência, `fear` direto, fuga real sem ferir o jogador, swap-remove, nós (comum foge, chefe 35% mais lento).
    Sem regressão: `check_aco_t1`, `check_fada_t1`, `check_dragao_t1`, `check_horde` e `check_moves_t1_levels` passam.
- **T2 (2026-12-07) — mecânica base dos 5** (só lógica; o desenho vem no T6): todo golpe de Sombrio já soma Anticura por acerto (T1), então a **Sombra Noturna** (1 por tique) e o **Talho** (1 por volta) dão Anticura sem código novo.
  - **Mordida** (`chase` 1,5): dano ×1,5 em quem foge de medo (`_p_chase` em `combat.gd`). **Pulso Sombrio** (`fear` 1,0): a onda assusta por 1 s quem atravessa (`_p_fear`). **Soco Enganador** (`seekFear`): sai para o assustado mais perto
    (`Combat.afraid_pick`, alcance de vel × vida), senão como antes.
  - **Desvio:** a Perseguição do plano valia também para "empurrado nos últimos 0,5 s"; ficou só em **quem foge de medo** (rastrear o empurrão pedia um estado por inimigo sem ganho de jogo).
  - **Check:** `tools/check_dark_t2.gd` (`DARK_T2_OK`): ×1,5 só na Mordida (o Pulso não lê o medo), a onda assusta e soma Anticura (o Soco só soma), 1 por tique da Sombra e 3 por Talho, e o Soco vai ao assustado mesmo mais longe.
- **T3 (2026-12-07) — evoluções** (só lógica; o desenho vem no T6; campos novos em `data/moves.json` `evo_mods`):
  - **Mordida** (`leapBite` 110): 0,2 s depois, uma segunda mordida cai em quem fugiu de medo a até 110 px além do alcance (entidade `LEAP`; **desvio:** a mordida cai no inimigo, o jogador não salta). **Pulso** (`echoWave` 0,3): segunda onda 0,3 s depois (`_queue_pin`).
    **Sombra** (`steal`, o próprio dicionário do buff em `evo_mods`): quem morre dentro dá +1 acúmulo de Trama Maldosa (teto 5). **Soco** (`fearAt` 2, `fearSecs` 1): quem já tinha 2 de Anticura fica com medo ao ser acertado (lido em `strike`).
    **Talho** (`xslash`, `chase` 1,5): a última volta tem um segundo corte (50% do dano, raio ×1,25) e quem foge leva ×1,5. **Desvio:** o web não tem evolução própria aqui; "atravessa o Medo" do plano virou o `chase` do Talho.
  - **Check:** `tools/check_dark_t3.gd` (`DARK_T3_OK`): a mordida salta só em quem foge e só na evolução, segunda onda 0,3 s depois (e não sem a evolução), Trama +1 ao matar (e 0 sem a evolução), medo aos 2 de Anticura (e não aos 1), corte em cruz alcança a borda, ~+17% no centro e ×1,5 em quem foge.
  - Verificado: `check_dark_t1`, `check_aco_t3`, `check_aco_t6`, `check_fada_t3`, `check_dragao_t3` e `check_moves_t1_levels` passam.
- **T4 (2026-12-07) — os 5 ataques novos** (propostas Q2 aprovadas; só lógica, o desenho vem no T6). O Sombrio fica com 12 golpes (10 ataques + 2 buffs). Dados em `data/moves.json` (os 5 em `NEW_MOVES` de `check_moves_t1_levels.gd`); escadas de 4 melhorias como as dos outros.
  - **Rosnado (`snarl`)**, `cone` especial: cd 1,4 · dano 9 · 7 projéteis · arco 1,0 · vel 280 · vida 0,4 s · `fear` 1,2. Evolução (`shots`): ×1,5, +3 projéteis, medo de 1,8 s. **Desvio do plano:** sem o "−15% de dano causado" (a Fraqueza da Fada já cobre essa ideia).
  - **Perseguição (`pursuit`)**, `dash` físico: cd 1,3 · dano 28 · distância 150 · largura 30 · `chase` 1,5 · `hitRun` (volta ao ponto de partida) · `seekFear` (corre atrás de quem foge, mesmo atrás de você). Evolução (`syn_dash`): ×1,3, cd ×0,85, segunda corrida pelo mesmo caminho (`bash` 2, 80%).
  - **Derrubar (`knock-off`)**, `melee` físico: cd 1,2 · dano 36 · raio 60 · arco 1,7 · empurra 160 · `strip` (arranca o escudo da horda) · `fearAt` 4 (assusta por 1,5 s quem já tinha 4 de Anticura). Evolução (`atk`): ×1,45, +15% de alcance, `fearAt` 2.
  - **Retaliação (`payback`)**, `shove` físico: cd 3,0 · dano mínimo 20 · raio 90 · empurra 160 · devolve `payK` 0,5 do dano sofrido nos últimos 4 s (livro de 32 acertos em `Combat.note_hurt`/`recent_hurt`, alimentado por uma linha em `charmander.hurt`). Evolução (`def`): ×1,4, +30% de alcance, `payK` 0,9.
  - **Ladrão (`thief`)**, `homing` físico: cd 1,0 · dano 14 · vel 300 · `thief` 0,15 (chance de o acerto soltar uma gema extra com metade do XP do inimigo, `Balance.dark.thief_xp`). Evolução (`atk`): ×1,5, +1 projétil, chance 35%.
  - **Código:** `strip_shield`, `steal_gem`, `note_hurt`, `recent_hurt` e `afraid_pick` em `combat.gd`; `drop_stolen_gem` na horda; `_dash` (seekFear), `_shove` (payback) na `AreaSystem`.
  - **Check:** `tools/check_dark_t4.gd` (`DARK_T4_OK`): cone assusta e a evolução solta +3, a corrida vai a quem foge (×1,5) e a evolução corre duas vezes, o escudo é arrancado e o medo vem aos 4 (aos 2 na evolução), a Retaliação devolve o dobro do mínimo com 400 sofridos e esquece depois de 4 s, e a gema extra só com chance.
- **T5 (2026-12-07) — os pares** (sem texto na carta; cada par só vale com o outro golpe/buff equipado; números em `balance.json` `dark`; só lógica, o desenho vem no T6).
  - **P1 Soco Enganador + Pulso:** com o Pulso equipado o Soco bate ×1,5 em quem foge (já caça os assustados desde o T2). **P2 Mordida + Rosnado:** o ×1,5 da Mordida em quem foge vira ×2,0 com o Rosnado. **P3 Perseguição + Pulso:** a corrida alcança 40% mais longe (e acha quem está mais longe).
    **P4 Derrubar + Sombra:** quem perde o escudo com a Sombra equipada ganha 3 de Anticura de uma vez. **P5 Retaliação + Afiar Garras:** +10% ao dano devolvido por acúmulo (até 5). **P6 Talho + Trama:** cada volta soma até +3 de Anticura (um por acúmulo de Trama).
    **P7 Ladrão + Sombra:** +10 pontos na chance de roubar. **Desvio:** o P3 do plano dizia "salta e recarrega 30% mais rápido"; o port só alarga o alcance (a recarga ficaria fora do código do golpe, e o ganho de alcance já muda o jogo).
  - **Código:** pares de golpe de acerto em `Combat.strike` (`_p_pair` por id do golpe, `owns(id)` lê o `MoveBag`), pares de área na `AreaSystem` (`has_move`, `_stacks`).
  - **Check:** `tools/check_dark_t5.gd` (`DARK_T5_OK`): cada par com × sem o outro golpe (×1,5, ×1,33, alcance 200 px, 1 → 4 de Anticura, ×1,50 devolvido, 1 → 4 por volta, 0 → 15+ gemas em 400 acertos).
    `check_dark_t1` a `t4`, `check_aco_t4`, `check_fada_t4` e `check_moves_t1_levels` seguem passando.
- **T6 — visual (feito em 2026-12-07, subagente).** Desenho próprio do Godot (não o do web): sombra preto-azulada que cobre, roxo-noite e
  magenta-escuro somados nas bordas, olhos que acendem no escuro, presas de osso lilás, fumaça que escorre; o Medo em lilás pálido com gotas
  de suor; a Anticura como um selo de espinhos no chão. Liso (sem células de 2 px). Só desenho: nenhum número, dado ou lógica mudou
  (`combat.gd`, `balance.gd`, `buffs.gd`, `move_bag.gd`, `data/moves.json` e `data/balance.json` iguais à cópia `base_t6dark`, por `cmp`; o
  `area_system.gd` só perdeu chamadas `_mark` e ganhou chamadas de desenho). Folha: `docs/plans/golpes-sombrio-capturas.png`.
  - Arquivos novos: `scripts/dark_fx.gd` (efeitos e o nó `DarkAura` dos potenciadores), `shaders/fx_dark_type.gdshader` (modos 0–11, 30,
    40–42, 50–51, 70–71; `blend_premul_alpha`), `shaders/dark_common.gdshaderinc` (paleta, fumaça, olhos, mandíbula com presas),
    `tools/check_dark_t6.gd` (`DARK_T6_OK`, `--fixed-fps 60`). FireFx ganhou 4 camadas de Sombrio (ar, chão, acertos, Anticura/Medo; `DK_*`;
    a Sombra Noturna e o Talho seguem o jogador) e as luzes `LIGHT_DARK`/`LIGHT_FEAR` (`fx_glow.gdshader`, cores 14 e 15); o ShotSystem ganhou os
    looks 67 (fiapo crescente da onda do Pulso), 68 (punho de sombra do Soco Enganador, com olho), 69 (rosnado em zigue-zague) e 70 (bolinha do
    Ladrão com garrinhas e gema) no `shot_blob.gdshader`. Sem camada viva nova: as peças que esperam (segunda mordida) são efeitos do FireFx com
    a vida do atraso.
  - Ganchos (só chamadas de desenho): `area_system.gd` `_melee` (`bite`: fauces que fecham, a 360° vira anel de presas; `knock-off`: patada
    pesada; presas ou sombra em cada acerto e o escudo arrancado, lido antes do golpe), `_leap_bite` (a sombra com olhos cai sobre quem fugiu) e
    o `LEAP` (as fauces fecham; sai o `_mark` provisório), `_aura` (`night-shade`: poça e fiapos; na evoluída, a alma de quem cai voa até o
    jogador, até 4 por pulso), `_dash` (`pursuit`), `_bash_hit` (2.ª corrida em lilás; a Cabeçada de Ferro segue com o eco do Aço),
    `_spirit_back` (agora recebe o slot: a volta da Perseguição é um fiapo de sombra; antes saía o desenho da Fada), `_shove` (`payback`:
    espinhos e chão rachado, mais altos e rubros com o dano devolvido), `_spin_hit` (`night-slash`: lâmina que gira na cintura; o corte em
    cruz); `shot_system.gd` `fire` (onda do Pulso e a 2.ª onda com atraso), `_fire_cone` (bafo do Rosnado), `_end_fx`, `LOOK_OF`/`LOOK_MUL`;
    `horde_system.gd`: Anticura na batida lenta (selo com 8 espinhos, um aceso por acúmulo; gavinhas a partir de 3; pulsa a partir de 6) e
    Medo a cada batida (arrepio e gotas de suor), fora da fila de indicadores, com o `to` do FireFx para a marca acompanhar quem anda/foge;
    estalo do susto em `fear_add` e a gema roubada em `drop_stolen_gem`; `horde_render.gd`: o assustado treme 1 px e puxa para o lilás (lê
    `fear_left`, sem alocar); `wild_enemy.gd`: as mesmas marcas e o susto; `move_caster.gd`: lançamento dos potenciadores (selo que se fecha /
    garras que raspam) e o nó único `DarkAura` (selos que giram, fumaça e olhos com 4+ acúmulos da Trama; garras de aço escuro do Afiar Garras).
    `check_aco_t6.gd` passou a aceitar camadas depois das de Aço.
  - Tetos por tique: acertos pequenos 8; sustos 4; almas 4 por pulso. As marcas usam a camada própria (192, descarta a mais velha).
  - Estresse (Poochyena, `meas_dark.sh` e `meas_dark10.sh`, 2 rodadas cada, abates iguais antes e depois, 0 erros; antes = `base_t6dark` →
    depois, ms avg / p99): `ref` 10,3–10,6 / 18,7–19,8 → 10,6–10,9 / 19,6–20,5; `ref_cast` 12,9 / 25,4–26,4 → 12,8 / 24,9–25,1; sozinhos: Mordida
    10,0–10,2 → 10,2–10,4; Pulso 10,1 → 10,0–10,2; Sombra 9,3 → 9,4; Soco 10,2–10,4 → 10,3–10,4; Talho 9,7–9,8 → 9,9–10,1; Rosnado 10,3 → 10,6;
    Perseguição 9,6–9,7 → 9,8–9,9; Derrubar 10,4–10,5 → 10,6; Retaliação 10,3–10,4 → 10,5–10,7; Ladrão 10,3–10,4 → 10,4; `drk_all` 9,6 / 19,7–20,7
    → 9,7–9,9 / 19,8–20,3; `drk_evo` 9,4–9,5 → 9,8–9,9; `drk_cast` 12,6–12,7 / 24,4–24,6 → 12,8–12,9 / 24,2–24,6; `drk_evo_cast` 12,0–12,6 → 12,4;
    com os 10 ataques: `drk10_all` 9,3–9,4 → 9,5–9,6; `drk10_cast` 13,4–13,5 / 25,9–26,7 → 13,6–13,8 / 25,8–26,6; `drk10_evo_cast` 13,3–14,0 /
    26,9–27,7 → 13,4–13,5 / 26,3–26,5. Custo +0,0–0,4 ms (dentro do ruído do estresse). Nós: +4 fixos sem golpe de Sombrio (as 4 camadas novas
    do FireFx) e +69 fixos nos casos só de Sombrio (antes o Sombrio desenhava só com `_mark`, e o FireFx e as partículas nem nasciam); nenhum
    por golpe ou inimigo.
  - Verificado: `check_dark_t1` a `t6`, `check_moves_t1_levels`, `check_aco_t1` a `t6`, `check_fada_t6`, `check_dragao_t6` e
    `check_dev_move_picker` passam, 0 `SCRIPT ERROR`; capturas em janela (GL Compatibility) de todos os golpes, evoluções, buffs e marcas, sem
    erro de shader.
  - Limites: os pares (P1–P7) não têm brilho próprio (o que muda aparece no golpe: mais Anticura acesa no selo, Retaliação mais rubra, mais
    gemas roubadas); a marca da Anticura é forte (8 espinhos) e, com centenas de inimigos marcados, a camada de 192 descarta as mais velhas;
    o tremor do Medo é só na horda (os nós comuns que fogem só têm a marca); o Soco Enganador evoluído sai com os 3 punhos no mesmo alvo e eles
    se sobrepõem; a Perseguição tem rastro rosa forte; não foi visto em partida real com hordas (só no estresse e na clareira de captura); suíte
    completa e bot não rodados (T7).
- **T7 (2026-12-07) — equilíbrio e fechamento.**
  - **Bot** (modo fácil, 900 s, sementes 1 a 4, soma de abates; Poochyena 261, Purrloin 509, Zorua 570, Absol 359): **antes** (T0) 462, 464, 574, 806, média **577**; com a lógica, os 5 golpes novos e o visual (dano de antes) 665, 675, 527, 719, média **647**;
    **dano ×1,7 nos 10 ataques** 711, 530, 750, 771, média **691** (mediana dos tipos reformulados ≈ 1004; faixa 800–1200).
  - **Decisão:** ficou **dano ×1,7** (`data/moves.json`; `DARK_DMG` 1,7 em `tools/check_moves_t1_levels.gd` para os 5 antigos), recarga igual ao web, como na Fada e no Aço. O Sombrio fica em **−31%**, fora da faixa: o mesmo platô do bot (morre aos 100–400 s; a média pouco
    sobe com o dano). O Medo e a Perseguição afastam a horda, o que o bot mede só de forma indireta, e ele só usa o golpe inicial, não combina golpes nem buffs. O dono decide se aceita (como a Fada em −21% e o Aço em −37%).
  - **Desempenho** (Poochyena, `--fixed-fps 60`, 0 erros; ms avg / p99): `ref` 10,4 / 19,2; golpes sozinhos 9,6–10,8 / 16,8–21,3; os 5 antigos `drk_cast` 14,2 / 26,9 e `drk_evo_cast` 14,2 / 26,8; os 10 `drk10_cast` 14,1 / 28,6 e `drk10_evo_cast` 14,2 / 26,6
    (antes do visual: 13,9 / 29,1 e 14,7 / 27,3). Custo igual. O número de abates do estresse não serve de comparação (varia com qualquer mudança no código).
  - **Suíte inteira:** 165 checks, **0 falhas** (inclui `check_dark_t1` a `check_dark_t6`) e `save.json` igual ao de antes.
  - **Documentos:** `docs/ataques-mapa.md` (Sombrio: 10 ataques com visual, evoluções feitas) e `docs/ataques-sem-animacao.md` (o Sombrio sai da lista: 13 dos 163 ataques seguem provisórios, de 2 tipos).
  - **Não verificado:** os 12 golpes na tela de cartas/loadout da interface; uma partida real com hordas (só estresse, bot e capturas); o equilíbrio dentro da faixa de ±20% (ver a decisão acima); o tremor do Medo nos inimigos-nó (só a marca).
