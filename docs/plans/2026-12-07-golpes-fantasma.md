# Plano: golpes de Fantasma (regra do tipo + Maldição + evoluções + 2 golpes novos + pares que combinam)

- Data: 2026-12-07
- Estado: **concluído em 2026-12-07** (T0 a T7 feitos; dono aprovou a proposta: regra do web inteira e Laço Espiritual + Rancor como os 2 novos). Equilíbrio dentro da faixa (+6% da mediana no bot): ver T7.
- Pedido original (dono), o mesmo das fatias de Lutador, Pedra, Dragão, Fada, Aço e Sombrio: (A) refatorar os ataques que já existem (animação,
  equilíbrio e evoluções que hoje são genéricas e sem efeito marcante); (B) planejar ataques e potenciadores novos da franquia, de
  modo que o tipo fique com **12 golpes no total** (10 ataques + 2 potenciadores); e pensar em **sinergias entre os golpes do tipo**
  para o jogador montar a combinação de que mais gosta (sem texto na carta). Pedido de hoje: "Aceito assim [o Sombrio]... Pode seguir"
  (a próxima da ordem de `docs/ataques-sem-animacao.md` é o **Fantasma**, 60 espécies, 8 ataques sem animação).
- Regra do dono que vale aqui: todo trabalho visual vai para um subagente Opus 5.5, esforço médio (T6).
- **Fonte no web (`a8ed181e`): regra e golpes já existem no código, sem ficha.** Não há `docs/ataques/fantasma-fichas.md` nem `combat-ghost.js`. O que existe:
  `js/data/moves/ghost.js` (8 ataques + 2 buffs, **com `evoMods` próprios**), `js/data/type-status.js` (`hasDot`, `ghostDotMul`) e, em `js/systems/combat.js`,
  a regra **etérea** (`pierceOf`: projétil de Fantasma atravessa todos, exceto o Osso), o **×1,22 contra quem tem dano contínuo** (`dressHit`), o `hexStrike` e as
  **maldições** (`addCurse`, `updateCurses`), `edgeBlast`, `splinterHit`, a chama da Sombra Furtiva, o `thiefDash` e o fim do redemoinho (`endBlast`). O Fantasma é, no web, o tipo que **multiplica o dano contínuo**.

## 1. Resultado visível ao jogador

- O Fantasma passa a ser o tipo do **assombrador**: seus golpes **atravessam tudo** (etéreo), batem **×1,22 em quem já está sofrendo dano contínuo**
  (queimadura, veneno, dreno ou Maldição) e **deixam Maldição** que arde por segundos. Hoje os 8 ataques são genéricos e nenhuma dessas regras existe no port.
- Os 8 ataques ganham as evoluções do web (**3 chicotadas da lambida**, **explosões no fim do alcance**, **maldição que arde 4 s**, **sombra que ricocheteia e acende a chama**,
  **explosão final do redemoinho**, **fantasmas que batem em área**, **osso que estilhaça em cone**, **cópia sombria que repete o golpe**).
- Entram **2 ataques novos** (proposta Q2: Laço Espiritual e Rancor) e **pares** de golpes que se reforçam, sem texto na carta.
- Cada golpe tem desenho próprio em azul-fantasma, verde-espectral e roxo pálido (hoje todos usam o desenho provisório).

## 2. Fora de escopo

- Outros tipos (Gelo). Coop, PvP, discos (MT), Firebase e clima (CLAUDE.md 2.4). Mexer nos potenciadores além do desenho e dos pares (Maldição e Passo Fantasma funcionam e ficam como estão).
- O equilíbrio por tipo já foi mexido uma vez (plano `2026-12-06-balanceamento-fogo-fantasma.md`: dano ×1,4 e recargas menores nos golpes de Fantasma); **não repetir** esse ajuste no T7.

## 3. Contexto: o que já existe no port e o que falta

Os 8 ataques e os 2 potenciadores **já estão em `data/moves.json`**, com os números do web já ajustados para cima (dano ×1,4 e recarga ×0,65 no `hex`, etc.) e os campos das evoluções (`rapid`, `edgeBlast`, `curse`, `flame`,
`endBlast`, `splash`, `splinter`, `twin`). O `docs/ataques-mapa.md` diz que só a **Lambida** e as **Últimas Honras** têm a evolução funcionando; **nenhuma regra do tipo existe** (nem o etéreo, nem o ×1,22, nem a Maldição).

| Golpe (id) | Forma | Números de hoje (dados) | Evolução do web (já nos dados) |
| --- | --- | --- | --- |
| Lambida (`lick`) | melee | cd 0,31 · dano 19,6 · raio 60 · arco 2,25 · lento 0,4 | +10% dano, +30% raio, **3 chicotadas** (`rapid`; **já funciona**) |
| Bola Sombria (`shadow-ball`) | projectile | cd 0,43 · dano 26,6 · vel 280 · fura 2 · vida 1,6 s | ×1,6, +1 bola e **explosões no fim do alcance** (`edgeBlast`) |
| Feitiço (`hex`) | chain | cd 0,585 · dano 23,8 · 4 saltos · alcance 150 · `hex` 1,7 | ×1,5 e **Maldição de 4 s**, até 4 acúmulos (`curse` 4) |
| Sombra Furtiva (`shadow-sneak`) | homing | cd 0,29 · dano 19,6 · vel 300 · `homing` 6 | ×1,6, +1 sombra, **ricocheteia em até 5** e acende a chama (`flame`, `bounce` 4) |
| Vento Sinistro (`ominous-wind`) | vortex | cd 1,95 · dano 12,6 · raio 74 · 2,6 s · puxa 140 | ×1,6, +20% raio e **explosão final** (`endBlast`) |
| Últimas Honras (`last-respects`) | turret | cd 3,9 · dano 14 · 2 fantasmas · 7 s | ×1,3, +50% de área e mais rápidos (`splash`; **já funciona**) |
| Osso Sombrio (`shadow-bone`) | projectile | cd 0,62 · dano 30,8 · vel 330 · não fura | ×1,6, +2 ossos e **estilhaços em cone** (`splinter`) |
| Ladrão Espectral (`spectral-thief`) | dash | cd 1,56 · dano 28 · raio 54 · distância 190 · 5 acúmulos | ×1,2 e **cópia sombria** (`twin`) |
| Maldição (`curse`) | buff | +13% ataque físico, 5 acúmulos, custa 0,1% da vida por nível | não evolui |
| Passo Fantasma (`phantom-force`) | buff | +8% velocidade e +5% defesa, 5 acúmulos | não evolui |

### 3.1 Regra do tipo (do web, `type-status.js` e `combat.js`; Q1)

- **Etéreo:** todo golpe de Fantasma de forma `projectile`, `cone`, `jet`, `homing`, `bounce`, `boomerang`, `beam`, `charge` ou `nova` atravessa todos (`pierce` 999), **menos o Osso Sombrio**, que se parte no primeiro acerto.
- **Assombrar:** dano de Fantasma × **1,22** contra o inimigo que tem **dano contínuo**: Queimadura, Veneno, Dreno (`leech`) ou **Maldição** (a deste tipo).
- **Feitiço (`hex` 1,7):** o golpe base do Feitiço bate ×1,7 em quem tem dano contínuo, **lentidão** ou Maldição.
- **Maldição (evolução do Feitiço):** cada acerto põe uma Maldição que arde `curse` s, **1 tique por segundo com o dano completo do golpe**, no máximo 4 por inimigo (a quinta renova a mais velha).
  Aqui a Maldição de Fantasma é **estado do inimigo** (não confundir com o potenciador `curse`, nem com a Anticura do Sombrio, campo `curse` só do tipo Sombrio).

## 4. Os 12 golpes (proposta)

**Identidade do tipo:** assombrar o que já está ferido. Papéis: **Marcar com dano contínuo** (Feitiço evoluído, Rancor), **Prender** (Laço Espiritual, Vento Sinistro), **Cobrar o ×1,22** (Bola, Osso, Sombra Furtiva, Lambida),
**Invocar/repetir** (Últimas Honras, Ladrão), **Buffs** (Maldição, Passo Fantasma).

### 4.1 Os 8 de hoje (evoluções do web mantidas)
Como na tabela da seção 3. A Lambida e as Últimas Honras já funcionam; as outras 6 evoluções entram no T3.

### 4.2 Os 2 ataques novos (propostas, ver Q2)
O web fechou o Fantasma em 8 ataques + 2 buffs (10); para chegar a 12 faltam **2 ataques**:

| Golpe | Forma | Ideia (golpe da franquia) | Papel |
| --- | --- | --- | --- |
| **Laço Espiritual** (`spirit-shackle`) | homing | uma corrente espectral que **prende**: o alvo fica 60% mais lento por 2 s (a lentidão conta para o `hex` ×1,7). Evolução: a corrente liga o alvo ao vizinho mais perto e os dois ficam presos | Prender |
| **Rancor** (`grudge`) | patch (poça no chão) | névoa de rancor por 4 s que **põe Maldição** em quem pisa (1 acúmulo por tique de 0,5 s, até 4) e fere pouco. Evolução: quem morre na névoa deixa uma poça nova menor | Marcar com dano contínuo |

Números iniciais para o T4 (a ajustar com o bot no T7): Laço cd 1,6, dano 12, vel 280, vida 1,4 s, `slow` 0,6 por 2 s; Rancor cd 4,0, dano 8 por tique, raio 60, 4 s, Maldição 3 s.

## 5. Pares que combinam (sinergia sem texto na carta; propostas)

| # | Par | O que muda |
| --- | --- | --- |
| P1 | Laço Espiritual + Feitiço | quem está preso conta como "com dano contínuo" para **todo** golpe de Fantasma (×1,22) além do ×1,7 do Feitiço |
| P2 | Rancor + Feitiço | o Feitiço sobre a névoa põe Maldição mesmo sem a evolução (2 s) |
| P3 | Vento Sinistro + Bola Sombria | quem está no redemoinho leva ×1,5 da Bola |
| P4 | Últimas Honras + Maldição (buff) | cada acúmulo do buff soma +10% ao dano dos fantasmas |
| P5 | Ladrão Espectral + Passo Fantasma | cada acúmulo do buff soma +1 ao empilhamento inicial do Ladrão (até +3) |
| P6 | Osso Sombrio + Rancor | o osso que estilhaça sobre a névoa deixa Maldição nos atingidos |
| P7 | Lambida + Laço Espiritual | a Lambida em quem está preso bate 3 chicotadas mesmo sem a evolução |

Os números dos pares ficam em `data/balance.json` (seção `ghost`), para o dono ajustar sem mexer em código. Pares entre tipos (Fogo ou Veneno + Fantasma, e as espécies Gastly, Litwick, Spiritomb) já saem da regra do ×1,22 e não precisam de código.

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com 4 espécies de Fantasma puro no primeiro estágio: Misdreavus (200), Shuppet (353), Duskull (355) e Yamask (562), comparando com os controles nas **mesmas sementes**.
- **Meta:** soma de abates dentro de **±20% da mediana** (≈ 1004). Aprendizado da Fada, do Aço e do Sombrio: o bot trava num platô de 600–800 e não mede combinações; o dano já foi elevado no plano de 2026-12-06 (não repetir o ×1,7), então o T7 só **mede e registra**, e o dono decide.
- **Cuidados:** o etéreo (fura tudo) e o ×1,22 podem inflar a Bola e o Osso; vigiar com a Maldição empilhada (4 acúmulos de dano completo por segundo no Feitiço evoluído).
- **Desempenho:** 60 FPS com os 10 ataques lançando; só o tempo por quadro conta (o número de abates do estresse varia com qualquer mudança no código). Sem alocar no laço (Maldição em arrays da horda).

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; bot e estresse antes; conferir os números dos dados contra o web; achar o estado de queimadura, veneno e dreno na horda | números no registro |
| T1 | Regra do tipo e Maldição | etéreo (`pierce` 999), ×1,22 contra dano contínuo, estado de Maldição na horda e nos nós (arrays tipados, tique de 1 s, teto 4) | check com a seção 3.1 |
| T2 | Mecânica base dos 8 | `hex` ×1,7 no Feitiço, fura de tudo, lentidão conta como dano contínuo, o que faltar dos 8 | check por golpe |
| T3 | Evoluções | `edgeBlast`, `curse`, `flame`+`bounce`, `endBlast`, `splinter`, `twin` (a Lambida e as Últimas Honras já funcionam) | check por golpe e evolução |
| T4 | 2 ataques novos | Laço Espiritual e Rancor (ou os que o dono escolher) com escada de 4 melhorias e evolução | check por golpe |
| T5 | Pares | P1 a P7, lidos se o outro golpe/buff está equipado | check par a par |
| T6 | Visual | **subagente Opus 5.5 médio:** 10 golpes, evoluções, marca de Maldição no inimigo, buffs, pares | folha de capturas; medição |
| T7 | Fechamento | suíte, desempenho, bot (seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — Regra do tipo:** (A) a do web inteira (**etéreo + ×1,22 contra dano contínuo + Maldição**); (B) só o ×1,22, sem fura-tudo; (C) outra regra. *Proposta: A, porque é a regra do web e o fura-tudo é o que faz o tipo parecer fantasma.*
- **Q2 — Os 2 ataques novos:** Laço Espiritual e Rancor, ou trocar (ex.: Susto, Soco Sombrio, Elo Fatal)? *Proposta: esta dupla, porque cada uma fecha um papel que falta (prender e pôr dano contínuo).*
- **Q3 — Evoluções do web mantidas** (as 8 já têm comportamento). *Proposta: manter.*
- **Q4 — Maldição como no web** (até 4 por inimigo, cada uma com tempo próprio; no port, um contador por inimigo com o tempo renovado a cada acerto, o dano `n × tique`). *Proposta: a versão simplificada do port.*
- **Q5 — Etéreo vale para os golpes que não são de Fantasma?** Não: só para os do tipo. *Proposta: assim.*
- **Q6 — Pares:** os 7 da seção 5. Quer trocar algum? *Proposta: esta lista.*
- **Q7 — Subagente do visual:** Opus 5.5, esforço médio (regra permanente). *Proposta: sim.*

## 9. Critérios de aceite

1. O etéreo, o ×1,22 e a Maldição batem com a seção 3.1, conferidos em check (fura 999 menos o Osso, ×1,22 só com dano contínuo, tique de 1 s com o dano completo, teto 4).
2. Os 10 ataques existem, saem nas cartas do tipo Fantasma e as 10 evoluções fazem o que a seção 3 diz, em check por golpe.
3. Cada par P1 a P7 muda o resultado de forma medida (com o par × sem o par).
4. Os 10 golpes, as evoluções e a marca de Maldição têm visual próprio, em capturas.
5. Estado novo e golpes em arrays tipados, sem alocar no laço.
6. Sem regressão: sem golpe de Fantasma, mesmo custo por quadro; 60 FPS de média também com os 10 ataques lançando.
7. Equilíbrio medido e registrado (dentro da faixa de ±20% ou desvio aceito pelo dono).
8. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- O fura-tudo pode deixar a Bola Sombria e o Osso fortes demais contra hordas densas: medir no T1 antes de ligar (os dados do plano de equilíbrio de 2026-12-06 já foram feitos sem ele).
- A Maldição é dano contínuo por inimigo: um contador e um tempo em array tipado, tique de 1 s escalonado por inimigo (nada de `Timer` por inimigo).
- O Feitiço usa o raio elétrico amarelo hoje (mapa de ataques); o T6 troca para o desenho próprio, sem mudar a lógica.
- Há outra sessão do Claude trabalhando em Articuno, Mew e Moltres, `rift_system`, `run_director`, `dev_panel`, `dev_move_picker` e
  `level_offer`: não mexer neles.

## 11. Registro

- **T0 (2026-12-07) — base:** cópia do projeto de antes em `base_fantasma` (scratchpad).
  - **Números conferidos contra o web** (`js/data/moves/ghost.js`): os 8 ataques e os 2 potenciadores existem; os dados do port estão **já com o ajuste de equilíbrio de 2026-12-06** (dano ×1,4 e recargas ×0,65 em vários golpes: Feitiço 17 → 23,8 e 0,9 → 0,585 s, Lambida 14 → 19,6 e 0,48 → 0,312 s, etc.) e, na Lambida, com o bônus de corpo a corpo.
    Os `evo_mods` já trazem `rapid`, `edgeBlast`, `curse`, `flame`/`bounce`, `endBlast`, `splash`, `splinter` e `twin`.
  - **Estados de dano contínuo no port** (para o ×1,22): Queimadura `burn_stacks[i]`, Veneno `poison[i]`, Dreno `leech[i]` e lentidão `slow[i]`, na horda; `burn_stacks`, `poison`, `leech` e `slow` nos nós. A Maldição e o fura-tudo **não existiam**.
  - **Espécies do bot** (Fantasma puro no 1º estágio): Misdreavus 200, Shuppet 353, Duskull 355, Yamask 562.
  - **Bot antes** (modo fácil, 900 s, sementes 1 a 4, soma de abates): Misdreavus 1194, Shuppet 946, Duskull 828, Yamask 1084; **média 1013** (mediana alvo ≈ 1004; faixa 800–1200). **O Fantasma já está dentro da faixa** (efeito do ajuste de 2026-12-06): o T7 só precisa **não piorar**.
  - **Estresse antes** (Misdreavus, `--fixed-fps 60`, 0 erros; ms / abates): `ref` 10,3 / 5852, `ref_cast` 12,6 / 10271; golpes sozinhos: Lambida 10,4 / 8231, Vento 11,2 / 9305, Ladrão 10,7 / 7777, Feitiço 7,2 / 2692, Bola 5,5 / 72, Sombra Furtiva 6,2 / 1511, Últimas Honras 6,1 / 1511 e Osso 6,1 / 1508 (os quatro últimos
    quase não matam no estresse, como a Fada: só têm os números); os 8 juntos `gst_all` 11,2 / 6684, evoluídos `gst_evo` 11,8 / 9489, `gst_cast` 13,8 / 10541, `gst_evo_cast` 14,2 / 13303. Scripts no scratchpad: `meas_ghost.sh <dir>`, `ghost_bot.sh <dir> <saida>`.
- **T1 (2026-12-07) — regra do tipo e Maldição** (só lógica; o desenho vem no T6):
  - **Etéreo** (`shot_system.gd` `_pierce_of`): todo tiro de Fantasma atravessa todos (`Balance.ghost.pierce` 999), menos o Osso Sombrio. **×1,22** (`combat.gd` `strike`, perfil `_p_ghost`): contra quem tem dano contínuo (`has_dot`: Queimadura, Veneno, Dreno ou Maldição). **Feitiço `hex`** (`_p_hex`): ×1,7 contra quem tem dano
    contínuo **ou está lento** (`is_slowed`; a lentidão sozinha não dá o ×1,22).
  - **Maldição** (`curse` do golpe de Fantasma, `_p_hexc`): cada acerto soma 1 acúmulo (teto 4, `Balance.ghost.curse_cap`) que arde `curse` s; 1 tique por segundo com o dano do acerto por acúmulo (`hexc_pow`; arrays `hexc`, `hexc_left`, `hexc_tick`, `hexc_pow`,
    `hexc_prof` na horda; campos `hexc` e `_hexc_*` nos nós). O tique usa `Combat.strike(..., -1)` e o nome do golpe (`prof_name`, novo `_prof_name` por perfil), para o dano contínuo aparecer como "Feitiço" no resumo. **Desvio do web:** um contador por inimigo com o tempo renovado a cada acerto
    (no web cada acúmulo tem o próprio tempo e expira sozinho).
  - **Dados:** `balance.json` `ghost` (`dot_mul` 1,22, `pierce` 999, `curse_cap` 4, `curse_tick` 1,0), lidos por `balance.gd`.
  - **Check:** `tools/check_ghost_t1.gd` (`GHOST_T1_OK`): fura 999 na Bola e na Sombra Furtiva, não no Osso nem no Ember; ×1,22 com Queimadura, Veneno, Dreno e Maldição (e golpe de outro tipo não lê); Feitiço ×1,7 em lento, ×1,7 × 1,22 queimando, ×1 sem nada; Maldição com teto 4, tique de 1 s com 4 × 10, some em 3 s, o Feitiço
    com `curse` deixa 1; swap-remove; nó. Sem regressão: `check_dark_t1`, `check_aco_t1`, `check_fada_t1`, `check_horde`, `check_moves_t1_levels`, `check_lutador_t1` e `check_infest_t2` passam.
- **T2 (2026-12-07) — mecânica base dos 8** (só lógica; o desenho vem no T6): o etéreo, o ×1,22 e o `hex` ×1,7 do Feitiço já saíram do T1; **faltava o Ladrão Espectral**, que no port era um `dash` de linha sem acúmulos.
  - **Ladrão Espectral** (`area_system.gd` `_thief_dash`, combat.js `thiefDash`): corre até o inimigo mais perto (até `dist` 190 px, para junto dele) e salta em baixo dele ferindo em área (`radius` 54); cada uso soma um acúmulo (até `stacks` 5, `dur` 3 s sem usar) que dá +15% ao próximo
    (`_thief_stk`, `_thief_t`). O jogador fica sem dano pela janela de 0,3 s do `dash`.
  - **Check:** `tools/check_ghost_t2.gd` (`GHOST_T2_OK`): a Bola fere 3 em fila e o Osso para no primeiro, o Feitiço ×1,7 em quem está lento, o Ladrão fere em baixo do inimigo, 2º uso +15%, 3º +30% e os acúmulos acabam em 3 s.
- **T3 (2026-12-07) — evoluções** (só lógica; o desenho vem no T6; a Lambida e as Últimas Honras já funcionavam e a Maldição do Feitiço veio no T1):
  - **Bola Sombria** (`edgeBlast`): no fim do alcance, 3 explosões (raio 34, 55% do dano, 14–30 px entre elas, 0,13 s de intervalo; `AreaSystem.blast_later` sobre a entidade `LEAP`). **Feitiço** (`curse` 4): a Maldição arde com o **dano base** do acerto (não os multiplicadores; `base_dmg` em `strike`).
    **Sombra Furtiva** (`flame`, `bounce` 4): a chama bate de novo 60% em quem a sombra acerta (o ricochete era genérico). **Vento Sinistro** (`endBlast`): ao acabar, estouro de raio ×1,15 com ×(2,2 + 0,28 por preso, até 14) do dano do tique.
    **Osso Sombrio** (`splinter`): cone de ±0,6 rad até 125 px atrás do alvo com 60% do dano. **Ladrão** (`twin`): uma cópia repete o golpe 0,16 s depois com 90% do raio.
  - **Conflito resolvido:** o campo `splinter` já era da Pedra (lascas do Arremesso de Pedra); o gancho da Pedra ficou restrito a `type == "rock"` e o do Osso usa um bit próprio (`_ghost_of`).
  - **Check:** `tools/check_ghost_t3.gd` (`GHOST_T3_OK`): explosões só na evolução, Maldição com o dano base, chama ×1,6, estouro final ≈ ×3,04 por preso, cone atrás e não de lado, cópia ×2.
- **T4 (2026-12-07) — os 2 ataques novos** (propostas Q2 aprovadas; só lógica, o desenho vem no T6). O Fantasma fica com 12 golpes (10 ataques + 2 buffs). Dados em `data/moves.json` (os 2 em `NEW_MOVES` de `check_moves_t1_levels.gd`).
  - **Laço Espiritual (`spirit-shackle`)**, `homing` especial: cd 1,6 · dano 12 · vel 280 · vida 1,4 s · `slow` 0,6 por `slowDur` 2 s (campo novo, padrão `slow_dur`). Evolução (`cd`, `link` 110): ×1,5, +1 projétil e a corrente prende o vizinho mais perto (até 110 px) e dá 50% nele.
  - **Rancor (`grudge`)**, `trail` especial: cd 2,5 · dano 8 por tique · raio 60 · 4 s · `curse` 3 (a névoa deixa Maldição em quem pisa). Evolução (`cd`, `spawnOnKill`): ×1,4, +20% de raio, Maldição de 5 s e, onde um inimigo morre na névoa, nasce uma névoa filha (60% do raio, 2 s, até 2 por tique, sem netas).
  - **Check:** `tools/check_ghost_t4.gd` (`GHOST_T4_OK`): o Laço prende a 60% por ~2 s e o Feitiço bate ×1,7 no preso, a evolução prende o vizinho mas não quem está longe; a névoa soma 3 a 4 Maldições e a evolução deixa a névoa filha.
- **T5 (2026-12-07) — os pares** (sem texto na carta; cada par só vale com o outro golpe/buff equipado; números em `balance.json` `ghost`; só lógica, o desenho vem no T6).
  - **P1 Laço + Feitiço:** com os dois equipados, quem está preso conta como "com dano contínuo" (×1,22) para todo golpe de Fantasma. **P2 Rancor + Feitiço:** o Feitiço (sem evolução) deixa Maldição de 2 s. **P3 Vento + Bola:** ×1,5 no redemoinho (`AreaSystem.in_wind`).
    **P4 Últimas Honras + Maldição:** +10% por acúmulo ao dano dos fantasmas. **P5 Ladrão + Passo Fantasma:** +1 de empilhamento de partida por acúmulo (até +3). **P6 Osso + Rancor:** os estilhaços deixam Maldição de 3 s. **P7 Lambida + Laço:** com alguém preso ao alcance, 3 chicotadas sem a evolução.
  - **Check:** `tools/check_ghost_t5.gd` (`GHOST_T5_OK`): cada par com × sem o outro golpe (×1,22, 0 → 1 Maldição, ×1,5, ×1,50, +45%, 0 → 1+, ×3). Sem regressão: `check_ghost_t1` a `t4`, `check_dark_t5`, `check_aco_t5`, `check_fada_t5`, `check_pedra_t5`, `check_moves_t1_levels` e `check_dev_move_picker` passam.
- **T6 — visual (feito em 2026-12-07, subagente).** Desenho próprio do Godot (não o do web): translúcido (etéreo; o corpo cobre pouco e o
  brilho soma), azul-fantasma, verde-espectral e roxo pálido, fiapos de ectoplasma, chamas frias, rostos de lençol que gemem e correntes
  etéreas. Liso (sem células de 2 px). Só desenho: nenhum número, dado ou lógica mudou (`combat.gd`, `balance.gd`, `buffs.gd`, `move_bag.gd`,
  `data/moves.json` e `data/balance.json` iguais à cópia `base_t6ghost`, por `cmp`; abates do estresse idênticos antes e depois em todos os
  casos). Folha: `docs/plans/golpes-fantasma-capturas.png`.
  - Arquivos novos: `scripts/ghost_fx.gd` (efeitos e o nó `GhostAura` dos potenciadores), `shaders/fx_ghost_type.gdshader` (modos 0–11, 30,
    40–42, 50–51, 60–63, 70–71; `blend_premul_alpha`), `shaders/ghost_common.gdshaderinc` (paleta, chama fria, rosto, corrente, fiapos, osso;
    usa as ferramentas de `dark_common.gdshaderinc`), `tools/check_ghost_t6.gd` (`GHOST_T6_OK`, `--fixed-fps 60`). FireFx ganhou 4 camadas de
    Fantasma (ar, chão, acertos, Maldição/preso; `GH_*`) e as luzes `LIGHT_GHOST`/`LIGHT_GHOST_GREEN` (`fx_glow.gdshader`, cores 16 e 17); o
    ShotSystem ganhou os looks 71 (Bola Sombria: esfera índigo que ferve, olhos e caudas de ectoplasma), 72 (Sombra Furtiva: vulto rasteiro com
    olhos; evoluída, chama verde), 73 (Osso Sombrio girando com ecos) e 74 (Laço: algema etérea com a corrente atrás) no `shot_blob.gdshader`
    (`COLOR.r` leva os bits de `_ghost_of`). O AreaSystem ganhou duas camadas vivas de Fantasma (`_draw_ghost`: redemoinho do Vento Sinistro no
    chão e no ar, névoa do Rancor e das filhas no chão e no ar), no padrão da Fada e do Aço.
  - Ganchos (só chamadas de desenho): `area_system.gd` `_melee` (`lick`: a língua espectral varre o arco, cada chicotada do outro lado; baba em
    cada acerto), `_chain` (o Feitiço deixa o raio elétrico: fios trançados de alvo em alvo e o olho que abre; verde na evoluída), `_thief_dash`
    (sai a marca provisória: corrida de sombra com vultos e mãos que sobem do chão sob o alvo), o `LEAP` (estouro da Bola no fim do alcance;
    cópia sombria verde e espelhada do Ladrão; antes os dois desenhavam as fauces do Sombrio), `_vortex_end` (onda de névoa e rostos que
    fogem), `_grudge_tick` (a alma sobe e nasce a névoa filha), `_summon_ghosts` (névoa de túmulo onde cada fantasma nasce), `_step_ghost`
    (respingo lilás das Últimas Honras evoluídas), e o Vento e o Rancor saíram das marcas provisórias do `_draw`; `shot_system.gd` `_collide`
    (algema em quem o Laço prende, chama na Sombra Furtiva evoluída), `_shackle_link` (corrente entre os dois), `_bone_cone` (lascas em cone),
    `_end_fx` (o tiro etéreo atravessa: ondulação translúcida em cada inimigo atravessado e em cada ricochete; o osso racha); `horde_system.gd`:
    Maldição na batida lenta (uma chama fria por acúmulo sobre a cabeça, de azul a verde; elo etéreo com 3+; pulsa com 4), fora da fila, com o
    `to` do FireFx, e a chaminha quando a Maldição arde; `wild_enemy.gd`: as mesmas marcas; `move_caster.gd`: lançamento dos potenciadores
    (selo roxo com chamas / véu que gira) e o nó único `GhostAura` (chamas roxas em volta dos pés e névoa, anel de runas com 4+, da Maldição;
    véu translúcido, brilhos frios e pegadas fantasmas no chão ao andar, do Passo Fantasma).
  - Tetos por tique: acertos pequenos 8; algemas, almas da névoa filha e tiques da Maldição 4. As marcas usam a camada própria (192, descarta a
    mais velha).
  - Estresse (Misdreavus, `meas_ghost.sh` e o novo `meas_ghost10.sh`, que cobre o Laço e o Rancor; 2 rodadas cada, abates iguais antes e depois,
    0 erros; antes = `base_t6ghost` → depois, ms avg / p99): `ref` 10,4–10,6 / 19,4–20,3 → 10,4–10,6 / 19,6–19,8; `ref_cast` 12,8–12,9 / 25,1 →
    12,8–13,2 / 25,7–26,6; sozinhos: Lambida 11,0–11,2 → 10,9–11,2; Bola 10,8 → 11,0–11,1; Feitiço 11,1 → 10,9–11,2; Sombra Furtiva 10,9–11,0 →
    11,1–11,2; Vento 11,3–11,5 → 11,4–11,5; Últimas Honras 11,0–11,1 → 11,3–11,4; Osso 10,5–10,6 → 10,6–10,7; Ladrão 10,9–11,1 → 11,0–11,1; Laço
    10,9–11,2 → 11,0–11,2; Rancor 11,0–11,1 → 11,2; `gst_all` 11,1 / 18,0–18,2 → 11,2 / 18,2–18,6; `gst_evo` 11,8–11,9 → 11,7; `gst_cast`
    13,3–13,5 / 24,3–24,9 → 13,2–13,4 / 24,5–25,3; `gst_evo_cast` 14,2–14,3 / 25,2–25,4 → 14,4–14,5 / 25,2–25,3; com os 10 ataques: `gst10_all`
    11,4–11,6 → 11,4–11,8; `gst10_cast` 13,9–14,0 / 26,5–27,1 → 13,9–14,0 / 26,7–26,9; `gst10_evo_cast` 13,4–13,6 / 22,7–23,4 → 13,6–13,9 /
    23,4–23,8. Custo +0,0–0,3 ms (dentro do ruído do estresse). Nós: +4 fixos sem golpe de Fantasma (as 4 camadas novas do FireFx) e +73 a +79
    fixos nos casos de Fantasma (FireFx, partículas e as 2 camadas vivas passam a nascer); nenhum por golpe ou inimigo.
  - Verificado: `check_ghost_t1` a `t6`, `check_moves_t1_levels`, `check_dark_t1` a `t6`, `check_aco_t1` a `t6`, `check_fada_t6`, `check_dragao_t6`
    e `check_dev_move_picker` passam, 0 `SCRIPT ERROR`; capturas em janela (GL Compatibility) de todos os golpes, evoluções, buffs e marcas, sem
    erro de shader (script `cap_ghost.gd`/`caps_gh.sh` no scratchpad).
  - Limites: os pares (P1–P7) não têm brilho próprio (o que muda aparece no golpe: mais chamas acesas, três chicotadas, algema no preso); a
    corrida do Ladrão é curta e some atrás das mãos; com 3 ossos evoluídos no mesmo alvo os 3 cones se sobrepõem num leque claro; a Bola e a
    Sombra Furtiva são pequenas (raio 9 e 7 dos dados); a algema do Laço fica no ponto do acerto pelo tempo da lentidão (não segue o preso que
    ainda anda a 40% nem some se ele morrer antes); a pegada do Passo Fantasma é discreta; não foi visto em partida real com hordas (só no estresse e na clareira de captura).
- **T7 (2026-12-07) — equilíbrio e fechamento.**
  - **Bot depois** (modo fácil, 900 s, sementes 1 a 4, soma de abates): Shuppet 1091, Misdreavus 1077, Duskull 1059, Yamask 1057; **média 1071**
    contra 1013 antes (+6%; mediana alvo ≈ 1004, faixa 800–1200). **Dentro da faixa**: nenhum ajuste de dano ou recarga foi necessário (o dano ×1,7 já
    estava nos dados desde 2026-12-06). O bot usa só o golpe inicial e não equipa buffs, então não mede os pares nem a Maldição em conjunto.
  - **Suíte completa** (`--fixed-fps 60`): 171 testes, 0 falhas, `save.json` igual ao de antes (`SAVE_IGUAL`).
  - **Estresse** (Misdreavus, 2 rodadas cada, 0 erros, abates iguais entre rodadas; só ms por quadro vale): golpes sozinhos 10,7–11,4 ms avg / 18,8–20,1 p99;
    `gst_all` 10,95 / 17,5–18,5; `gst_evo` 11,8; `gst_cast` 13,2–13,4 / 24,7–25,2; `gst_evo_cast` 14,3 / 25,0; com os 10 ataques (`gst10_*`) 11,0–11,5 sozinhos,
    `gst10_cast` 13,9 / 26,0–26,4, `gst10_evo_cast` 13,5–13,7 / 22,9–23,5. Sem diferença do T6 (ruído de até 0,3 ms). Médias abaixo de 16,7 ms em todos os casos; o p99 chega a 25–26 ms só com os potenciadores lançados (mesmo nível do T6).
  - **Não verificado:** os 12 golpes na tela de cartas (UI) e uma partida real com hordas, a olho; a avaliação do bot não cobre buffs.
