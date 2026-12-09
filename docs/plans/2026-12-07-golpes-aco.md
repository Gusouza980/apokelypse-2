# Plano: golpes de Aço (Ímã + lastro/marcha + Armadura rota + evoluções + 2 golpes novos + pares que combinam)

- Data: 2026-12-07
- Estado: **concluído em 2026-12-07** (T0 a T7 feitos; dono aprovou a proposta, com Soco Bala e Corpo Pesado como os 2 novos). Equilíbrio fora da faixa (−37% da mediana no bot): ver T7.
- Pedido original (dono), o mesmo das fatias de Lutador, Pedra, Dragão e Fada: (A) refatorar os ataques que já existem (animação,
  equilíbrio e evoluções que hoje são genéricas e sem efeito marcante); (B) planejar ataques e potenciadores novos da franquia, de
  modo que o tipo fique com **12 golpes no total** (10 ataques + 2 potenciadores); e pensar em **sinergias entre os golpes do tipo**
  para o jogador montar a combinação de que mais gosta (sem texto na carta). Pedido de hoje: "pode aceitar a Fada assim, vamos para
  a próxima etapa". A próxima da ordem de `docs/ataques-sem-animacao.md` é o **Aço** (62 espécies, 8 ataques sem animação).
- Regra do dono que vale aqui: todo trabalho visual vai para um subagente Opus 5.5, esforço médio (T6).
- Fonte no web (repositório de referência, `a8ed181e`): `docs/ataques/aco-fichas.md` (fichas aprovadas, alternativa A, 19-11-2026),
  `js/systems/combat-steel.js` (381 linhas, todo o comportamento), `js/data/moves/steel.js` (dados e `evoMods`),
  `js/data/type-status.js` (Armadura rota), `js/entities/vfx-steel.js` e `js/systems/registeel-fx.js` (só como referência de
  fantasia: o visual do Godot **não copia o desenho do web**).

## 1. Resultado visível ao jogador

- O Aço passa a ter **dois eixos**, sem estado novo no jogador:
  1. **Lastro × marcha** (no jogador): Defesa de Ferro forja lastro (peso), Troca de Marcha forja marcha (engrenagem). A Girobola e
     os Espinhos querem o peso; a Cabeçada quer a marcha. Cada buff puxa para um lado, então equipar tudo não vira um super-build.
  2. **Ímã** (no inimigo): Canhão de Clarão, Tiro Espelhado e (evoluída) Bomba Ímã marcam; Soco Meteoro e Bomba Ímã leem a marca.
- Os 8 ataques de hoje deixam de ser "projétil/área genérica": cada um faz o que a ficha diz, com **evolução que muda o golpe**
  (segundo talho, trilho no chão, meteoro que esmaga, estilhaços, última volta pesada, canteiro, segunda cabeçada, bomba que gruda).
- Entram os **2 ataques novos** (proposta Q2: Soco Bala e Corpo Pesado) e os **pares** de golpes que se reforçam.
- **Armadura rota** passa a existir (só reduz o escudo dos inimigos escudeiros, como no web).
- Cada golpe tem desenho próprio em aço azulado e prata (hoje todos usam o desenho provisório).

## 2. Fora de escopo

- Outros tipos (Sombrio, Fantasma, Gelo). Coop, PvP, discos (MT) e Firebase (CLAUDE.md 2.4). Rede: o código de rede `'n'` do ímã
  não se aplica (sem coop).
- Mexer nos potenciadores além do necessário: `drag` do Defesa de Ferro, a leitura de acúmulos e o desenho. Eles não evoluem.
- Clima e habilidades. Alargar a Armadura rota para dano (decisão do web: **fica só no escudo**).

## 3. Contexto: o que já existe no port e o que falta

Os 8 ataques e os 2 potenciadores **já estão em `data/moves.json`** com os números e campos do web (`magnet`, `magnetDmg`,
`magnetDmgCap`, `magnetSeek`, `seekFew`, `seekMost`, `pull`, `inertia`, `lastroR`, `slow`, `marcha`, `lastroPen`, `drag`). Pelo
`docs/ataques-mapa.md` nenhum desses campos é lido por script e as evoluções ainda são só números (`rail`, `crush`, `shard`, `slam`,
`bed`, `bash`/`bashK`, `stick`). O que falta é o **comportamento** e a **marca de ímã**. Não há `break` no port (só `shield` na horda).

| Golpe (id) | Forma | Números (dados) | Evolução (web `evoMods`) |
| --- | --- | --- | --- |
| Garra de Metal (`metal-claw`) | melee | cd 0,5 · dano 18 · raio 63 · arco 2 · empurra 60 | ×1,35, arco ×1,12, **segundo talho do outro lado** (`rapid` 2, `side` 0,9) |
| Canhão de Clarão (`flash-cannon`) | beam | cd 1,05 · dano 26 · alcance 220 · largura 30 · `magnet` 1 · `magnetDmg` 0,10 (teto 0,30) | ×1,45, cd ×0,9, **trilho no chão** 1,2 s que imanta quem cruza (`rail`, sem dano) |
| Soco Meteoro (`meteor-mash`) | meteor | cd 1,4 · dano 34 · 2 punhos · raio 54 · empurra 80 · `magnetSeek` · `magnetDmg` 0,08 | ×1,45, raio ×1,1, **esmaga** (`crush`: puxa marcados a 80 px, gasta 1 ímã, onda a 50%) |
| Tiro Espelhado (`mirror-shot`) | bounce | cd 0,64 · dano 10 · vel 340 · 3 rebotes · `magnet` 1 · `seekFew` | ×1,45, +1 rebote, **estilhaços** no último salto (`shard` 36 px, 50%, imanta) |
| Girobola (`gyro-ball`) | spin | cd 1,05 · dano 6 × 3 voltas · raio 60 · `inertia` | ×1,4, raio ×1,12, **última volta pesada** (`slam`: ×1,45, empurra 160, raio ×1,2) |
| Espinhos de Aço (`steel-spikes`) | mine | cd 1,2 · dano 24 · 2 minas · raio 44 · `lastroR` 0,06 · `slow` 0,22 | ×1,4, raio ×1,15, **canteiro** 2 s (`bed`: 70% do raio, 25% do dano a cada 0,5 s) |
| Cabeçada de Ferro (`iron-head`) | dash | cd 1,0 · dano 30 · distância 120 · largura 34 · empurra 160 · `marcha` 0,08 · `lastroPen` 0,05 | ×1,25, cd ×0,9, **segunda cabeçada** 0,16 s depois (`bash` 2, `bashK` 0,7) |
| Bomba Ímã (`magnet-bomb`) | homing | cd 1,15 · dano 26 · raio 48 · `seekMost` · `pull` 64 | ×1,35, raio ×1,25, **gruda** 0,35 s puxando e imanta no estouro (`stick`, `magnet` 1) |
| Defesa de Ferro (`iron-defense`) | buff | +11% defesa, 5 acúmulos, 7 s · `drag` 0,03 | não evolui |
| Troca de Marcha (`shift-gear`) | buff | +8% ataque físico e +10% velocidade por acúmulo, 5 acúmulos, 7 s | não evolui |

### 3.1 Regras do web a portar (de `combat-steel.js` e `type-status.js`)

- **Lastro** = `min(6, acúmulos vivos de iron-defense)`; **marcha** = `min(6, acúmulos vivos de shift-gear)`. Lidos **por id** do
  buff (`buffs.stacks_of`), nunca do canal fundido de defesa/velocidade (Rizo Defensa e Vento Afim não contam).
- `giroMul = clamp((1 + 0,10·lastro) × (1 − 0,08·marcha), 0,50, 1,70)`; `headMul = clamp((1 + marcha_k·marcha) × (1 − pen·lastro),
  0,70, 1,55)` (`marcha_k` 0,08 e `pen` 0,05 vêm do golpe); `raio das minas ×(1 + 0,06·lastro)`; `drag`: −3% de velocidade de andar
  por acúmulo de lastro, só no lançador.
- **Ímã:** cap **4**, **5 s**, renova ao aplicar. Quem aplica: golpe com `magnet` (canhão, espelho, bomba evoluída). Aplicar vale
  `magnet × statusK` (Potência Bruta, `sk = 0`, não marca). Inimigo de tipo Aço **pode** ser imantado. Chefes entram.
- **Canhão:** dano ×(1 + `magnetDmg` × ímã que o alvo **já** tinha, teto `magnetDmgCap`), depois marca. Evoluído: trilho no chão.
- **Meteoro:** cai primeiro nos de **mais ímã** (empate: o mais perto); estouro ×(1 + 0,08 × ímã já presente, teto +32%). Evoluído:
  se cai sobre marcado, atrai os marcados (80 px; chefes 25%), gasta 1 ímã do principal e dá onda a 50%.
- **Espelho:** o próximo salto vai a quem tem **menos** ímã (raio 220, sem repetir). Evoluído: no último salto, anel de 36 px a
  50% que imanta quem está em volta.
- **Bomba:** voa ao de **mais ímã** (se ninguém, o mais perto); o dano é o estouro, não a viagem. Puxa marcados até 40 px (chefes
  25%) antes de estourar. Evoluída: gruda 0,35 s puxando (160 px/s), estoura e imanta quem estava limpo.
- **Girobola:** cada volta × `giroMul`, empurra 40; evoluída, a última volta ×1,45, empurra 160 e raio ×1,2.
- **Espinhos:** mina com `slow` 0,22; evoluída deixa o canteiro.
- **Cabeçada:** dano × `headMul`; evoluída, segundo cabeçada pelo mesmo traço, 0,16 s depois, ×0,7.
- **Armadura rota (`break`):** cap **6**, **4 s**, imune se o inimigo é Aço; todo acerto de golpe de Aço aplica 1 acúmulo. Efeito
  **só no escudo**: absorção × `max(0,28, 1 − 0,12·n)` e duração × `max(0,10, 1 − 0,15·n)`. Inimigos sem escudo não sentem nada
  (decisão do web, mantida: não alargar para dano).

## 4. Os 12 golpes (proposta)

**Identidade do tipo:** peso contra marcha, e ímã à parte. Papéis: **Marcar** (Canhão, Espelho), **Esmagar** (Meteoro, Bomba),
**Girar/Pesar** (Girobola, Espinhos, Corpo Pesado), **Investir** (Garra, Cabeçada, Soco Bala), **Buffs** (Defesa, Marcha).

### 4.1 Os 8 de hoje e os 2 potenciadores
Como na tabela da seção 3, com as evoluções do web mantidas (Q4).

### 4.2 Os 2 ataques novos (propostas, ver Q2)
O web fechou o Aço em 8 ataques + 2 buffs (10); para chegar a 12 faltam **2 ataques**. Cada um fecha um buraco de build:

| Golpe | Forma | Ideia | Lê |
| --- | --- | --- | --- |
| **Soco Bala** (`bullet-punch`) | melee, rajada | rajada curta de socos rápidos à frente (3 socos em 0,3 s), dano baixo por soco. Evolução: um quarto soco que atordoa 0,3 s o primeiro alvo | **marcha** (físico, e `+1 soco` com marcha ≥ 4): par natural da Lâmina |
| **Corpo Pesado** (`heavy-slam`) | área em volta, esmagamento | pulo curto e queda em círculo, empurra. Evolução: onda de choque que dá a metade do dano num anel maior | **lastro**: dano ×(1 + 0,10·lastro) e raio ×(1 + 0,06·lastro): fecha a Bigorna |

Números iniciais para o T4 (a confirmar com a medição do T7, mesma régua do `ataques_balance` do web): Soco Bala cd 0,7, dano 8 × 3,
alcance 70; Corpo Pesado cd 2,0, dano 40, raio 70, empurra 140. Cada um com escada de 4 melhorias e evolução como os demais.

## 5. Pares que combinam (sinergia sem texto na carta)

As três builds do web já são pares; cada par só vale com o outro golpe/buff equipado (lido por `buffs.stacks_of` ou por MoveBag).

| # | Par | O que muda | Não combina com |
| --- | --- | --- | --- |
| P1 | Girobola + Defesa de Ferro (**Bigorna**) | `giroMul` ×1,50 em lastro 5; Espinhos e Corpo Pesado crescem | Troca de Marcha (giro ×0,60 em 5) |
| P2 | Espinhos de Aço + Defesa de Ferro | raio ×1,30 em lastro 5 e `slow` mais forte | — |
| P3 | Cabeçada + Troca de Marcha (**Lâmina**) | `headMul` ×1,40 em marcha 5, mais o ataque físico do buff; Soco Bala ganha o 4º soco | Defesa de Ferro (cabeçada ×0,75) |
| P4 | Canhão **ou** Espelho + Soco Meteoro (**Ímã**) | o marcador espalha o ímã; o meteoro cai nos marcados e rende até +32% | — |
| P5 | Canhão **ou** Espelho + Bomba Ímã | a bomba voa ao mais marcado e junta os outros; evoluída, a bomba também marca | — |
| P6 | Corpo Pesado + Defesa de Ferro | dano ×1,50 e raio ×1,30 em lastro 5 (fecha a Bigorna com 3 golpes) | Troca de Marcha |
| P7 | Soco Bala + Troca de Marcha | 4º soco com marcha ≥ 4 | Defesa de Ferro |

Números dos pares ficam em `data/balance.json` (seção `steel`), para o dono ajustar sem mexer em código.
Reprovado de propósito (como no web): os dois buffs ao mesmo tempo (ninguém fica no pico); não há um build único.

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com 4 espécies de Aço puro ou dominante (a escolher no T0 na Pokédex do port),
  comparando com os controles nas **mesmas sementes**.
- **Meta:** soma de abates dentro de **±20% da mediana** dos tipos já reformulados (≈ 1004; Dragão 810, Pedra 839, Fada 795 aceita
  em −21%). Ajuste por `dmg` e `cd`, não por código. Aprendizado da Fada: o bot morre cedo e o resultado trava num platô, então
  ajustes finos de recarga não movem a média; tentar primeiro o dano.
- **Cuidados:** a Girobola é a mais forte pelo web (nv1 ×1,86 da mediana): o dano cru tem que descer (ficha do web) e o bot tem que
  equipar a Defesa de Ferro para medir a Bigorna. Soco Meteoro cai em área que o modelo do web exagera: **não nerfar o dano cru**
  só por isso. O bot auto-lança o que está equipado, o que afeta checks de pares.
- **Desempenho:** 60 FPS com os 10 ataques lançando; abates iguais entre duas rodadas (`--fixed-fps 60`); sem alocar no laço (ímã e
  trilhos em arrays de capacidade fixa; sem `Dictionary` por inimigo; os 160 px/s de puxão por array).

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; medição antes (bot com os 8 ataques de hoje, estresse); conferir os números dos dados contra o web; localizar onde entram dano de golpe, escudo da horda e empurrão | números no registro |
| T1 | Ímã, Armadura rota e eixo lastro/marcha | `magnet`/`magnet_t` na horda e nos nós (arrays tipados), `magnet_apply`/`magnet_n`; `break` e multiplicador do escudo; leitura de lastro/marcha por id; `drag` no andar do jogador | check com a tabela 3.1 |
| T2 | Mecânica base dos 8 | bônus do canhão, `magnetSeek`, `seekFew`, `seekMost`/`pull`, `inertia`, `lastroR`/`slow`, `marcha`/`lastroPen` | check por golpe |
| T3 | Evoluções | `rapid`/`side`, `rail`, `crush`, `shard`, `slam`, `bed`, `bash`/`bashK`, `stick` | check por golpe e evolução |
| T4 | 2 ataques novos | Soco Bala e Corpo Pesado (ou os que o dono escolher) com escada de 4 melhorias e evolução | check por golpe |
| T5 | Pares | P1 a P7, lidos se o outro golpe/buff está equipado | check par a par; medição |
| T6 | Visual | **subagente Opus 5.5 médio:** 10 golpes, evoluções, marca de ímã e de Armadura rota no inimigo, pares | folha de capturas; medição |
| T7 | Fechamento | suíte, desempenho, bot (seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — "12 no total":** 10 ataques + 2 potenciadores; o Aço tem 8 ataques, então entram **2 novos**. *Proposta: assim.*
- **Q2 — Os 2 ataques novos:** Soco Bala (Lâmina) e Corpo Pesado (Bigorna), ou outro par (por exemplo Asa de Aço ou Desejo Fatal)?
  *Proposta: Soco Bala + Corpo Pesado, porque cada um fecha um dos dois eixos.*
- **Q3 — Armadura rota como no web** (só escudo, cap 6, 4 s). *Proposta: sim, sem alargar para dano.*
- **Q4 — Evoluções do web mantidas** (as 8 já têm comportamento). *Proposta: manter; só trocar se a medição mostrar golpe fraco ou forte
  demais.*
- **Q5 — Girobola:** o web manda descer o dano cru (nv1 ×1,86 da mediana). *Proposta: aplicar a ficha aprovada e deixar o bot decidir
  no T7.*
- **Q6 — Pares:** os 7 da seção 5. Quer trocar algum? *Proposta: esta lista.*
- **Q7 — Subagente do visual:** Opus 5.5, esforço médio (regra permanente). *Proposta: sim.*

## 9. Critérios de aceite

1. Ímã e Armadura rota batem com a seção 3.1, conferidos em check (acúmulos, teto, tempo, renovação, bônus, escudo, imunidade).
2. Os 10 ataques existem, saem nas cartas do tipo Aço e as 10 evoluções fazem o que a seção 3 diz, em check por golpe.
3. Lastro e marcha leem o buff **por id** (Rizo Defensa e Vento Afim não mexem na Girobola/Cabeçada), em check.
4. Cada par P1 a P7 muda o resultado de forma medida (com o par × sem o par).
5. Os 10 golpes, as evoluções e as marcas de ímã e de Armadura rota têm visual próprio, em capturas.
6. Estado novo e golpes em arrays tipados, sem alocar no laço; abates iguais entre execuções.
7. Sem regressão: sem golpe de Aço, mesmas mortes e custo; 60 FPS de média também com os 10 ataques lançando.
8. Equilíbrio dentro da meta da seção 6 (ou desvio justificado no plano).
9. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- O ímã precisa de estado por inimigo em **três** lugares (horda, nós selvagens, chefes): um `PackedInt32Array`/`PackedFloat32Array`
  na horda e campos nos nós, sem `Dictionary` por inimigo.
- Puxar inimigos (meteoro e bomba) mexe em posição: respeitar a grade do mapa (`walk_grid`) e não puxar chefes além de 25%.
- Bomba e Espelho criam projéteis/áreas novos: usar `ShotSystem` e `AreaSystem` (arrays fixos), nunca nós. O estouro da bomba
  grudada precisa de um `PEND_*` na fila do `AreaSystem`.
- Girobola com `giroMul` ×1,70 pode quebrar o equilíbrio: o clamp do web (0,50–1,70) fica e o bot mede a Bigorna.
- Há outra sessão do Claude trabalhando em Articuno, Mew e Moltres, `rift_system`, `run_director`, `dev_panel`, `dev_move_picker` e
  `level_offer`: não mexer neles.

## 11. Registro

- **T0 (2026-12-07) — base:** cópia do projeto de antes em `base_aco` (scratchpad).
  - **Números conferidos:** os 8 ataques e os 2 buffs em `data/moves.json` batem com `js/data/moves/steel.js` (corpo a corpo já com o bônus: Garra 15 → 18,
    raio 50 → 63, arco 1,6 → 2). Os campos `magnet*`, `seek*`, `pull`, `inertia`, `lastroR`, `marcha`, `lastroPen`, `drag` já estão nos dados; nenhum é lido por script.
  - **Não existem no port:** ímã, Armadura rota. Há `shield`/`shield_t` na horda (`horde_system.gd:300`, `_cast_shields` 1388, absorção em 655), que é onde a
    Armadura rota entra. O molde para o estado novo é a Fraqueza (`weak`/`weak_left`, `weak_add`, `combat.weak_apply`/`weak_stacks`, `_p_weak` por projétil).
  - **Espécies do bot** (Aço no 1º estágio): Klink 599 (Aço puro), Aron 304, Beldum 374, Bronzor 436.
  - **Bot antes** (modo fácil, 900 s, sementes 1 a 4, soma de abates): Klink 741, Aron 640, Beldum 490, Bronzor 525; **média 599** (mediana alvo ≈ 1004;
    faixa 800–1200).
  - **Estresse antes** (Klink, `--fixed-fps 60`, 0 erros; ms / abates): `ref` 10,8 / 5852, `ref_cast` 13,5 / 10271; golpes sozinhos: Garra 10,1 / 8097, Canhão 10,9 / 9000,
    Meteoro 11,1 / 8627, Espelho 10,9 / 9126, Girobola 10,2 / 5926, Espinhos 10,7 / 8789, Cabeçada 10,1 / 4661, Bomba 10,1 / 6643; os 8 juntos `aco_all` 11,3 / 7309,
    evoluídos `aco_evo` 11,6 / 7530, `aco_cast` 12,6 / 4119, `aco_evo_cast` 13,2 / 7150. Scripts no scratchpad: `meas_aco.sh <dir>`, `aco_bot.sh <dir> <saida>`.
  - Limites: sem desenho; nenhuma mecânica própria do Aço lida pelo código.
- **T1 (2026-12-07) — Ímã, Armadura rota e eixo lastro/marcha** (só lógica; o desenho vem no T6):
  - **Horda** (`horde_system.gd`): arrays tipados `magnet`/`magnet_left` e `brk`/`brk_left`, zerados no spawn, copiados no swap-remove, redimensionados com a capacidade e
    contados no tick. `FLAG_STEEL` (tipo Aço) torna o inimigo imune à Armadura rota; ímã vale para todos. `magnet_add(i, n)` (n < 0 gasta sem renovar), `brk_add`,
    `brk_absorb` e `brk_dur`: o escudo absorve `max(0,28; 1 − 0,12 n)` e dura `max(0,10; 1 − 0,15 n)` (o tempo do escudo corre `1 / brk_dur` mais rápido; a vida que passa do escudo é o
    resto). **Nós** (`wild_enemy.gd`): `magnet`, `brk`, `_steel`, `magnet_add`, `brk_add` (selvagens e chefes não têm escudo no port: o estado existe para o desenho e para os pares).
  - **Combate** (`combat.gd`): `_p_break` por perfil (todo golpe de Aço que não é buff soma 1), `break_apply`, `magnet_apply`, `magnet_stacks`, e a leitura `steel_lastro`,
    `steel_marcha`, `steel_giro_mul`, `steel_head_mul(up, pen)`, `steel_spike_mul(per)` (por id do buff via `buffs.stacks_of`; Rizo Defensa não conta). O `drag` do Defesa de Ferro **já existia**
    em `buffs.gd` (`drag_factor`, usado em `charmander.gd`): nada a fazer.
  - **Dados:** `balance.json` `status` (`magnet_*`, `break_*`) e a seção nova `steel` (`giro_*`, `head_*`, `spike_per`, `stack_cap`), lidas por `balance.gd`.
  - **Check:** `tools/check_aco_t1.gd` (`ACO_T1_OK`): só Aço aplica (buff e outros tipos não), teto 6/4 s/renova, Aço imune à Armadura rota mas imantável, ímã teto 4/5 s e gasto, escudo
    (28% absorvido, 22 passam; dura menos), swap-remove, nós, lastro/marcha por id e as fórmulas (lastro 5: giro ×1,50, cabeçada ×0,75, espinhos ×1,30; os dois em 5: giro ×0,90, cabeçada ×1,05).
    Sem regressão: `check_fada_t1`, `check_fada_t6`, `check_dragao_t1`, `check_moves_t1_levels`, `check_horde` passam.
- **T2 (2026-12-07) — mecânica base dos 8** (só lógica; o desenho vem no T6; as evoluções ficam para o T3):
  - **Bônus e marca por perfil** (`combat.gd`): `_p_magnet`, `_p_magdmg`, `_p_magcap`. No `strike`, o golpe com `magnetDmg` multiplica o dano por `1 + min(teto, magnetDmg × Ímã que o alvo já tinha)` (Canhão
    +10% por acúmulo, teto +30%; Meteoro +8%, teto padrão 4 × 0,08 = +32%) **antes** de marcar; depois o campo `magnet` soma o Ímã. Serve a todo golpe, de qualquer forma (raio, meteoro, tiro, estouro).
  - **Escolha e puxão** (`combat.gd`): `magnet_most` (mais Ímã no alcance, empate o mais perto, sem marcado o mais perto) e `magnet_pull` (puxa quem tem Ímã até `cap` px, chefes 25%, sem passar do centro), sem alocar.
  - **Soco Meteoro** (`area_system.gd`): com `magnetSeek`, os punhos caem em quem tem mais Ímã (`_magnet_order`, inserção sobre o buffer, sem sorteio); sem Ímã na tela cai no mais perto, como o web.
  - **Tiro Espelhado e Bomba Ímã** (`shot_system.gd`, `_steel_of` por golpe): o ricochete do Espelho (`seekFew`) escolhe quem tem **menos** Ímã (empate o mais perto) e o tiro marca; a Bomba (`seekMost`) sai para o
    mais imantado, **não fere no voo** e, no impacto (`_magnet_boom`), puxa 40 px quem já tem Ímã (`pull` 64) e estoura com o dano do golpe no raio.
  - **Lastro e marcha** (`area_system.gd`): a Girobola (`inertia`) causa × `steel_giro_mul`, as minas dos Espinhos (`lastroR`) crescem `1 + 0,06 × lastro` no raio e a Cabeçada (`marcha`) causa × `steel_head_mul`,
    tudo lido no lançamento.
  - **Check:** `tools/check_aco_t2.gd` (`ACO_T2_OK`): bônus ×1,10/×1,30 (Canhão) e ×1,24 (Meteoro), marca só no raio, punho em quem tem mais Ímã, ricochete ao limpo e não ao mais perto, bomba ignora o limpo,
    fere o alvo e puxa o outro marcado, e lastro/marcha na Girobola (×1,50 e ×0,60), nos Espinhos (×1,30) e na Cabeçada (×1,40 e ×0,75). `check_aco_t1`, `check_fada_t3`, `check_fada_t5`, `check_dragao_t3`
    e `check_moves_t1_levels` seguem passando.
  - Desvios: o estouro da Bomba não fere os adereços do mapa e não tem desenho (T6); o web faz o mesmo cálculo no lançamento da Girobola? Não: lê a cada volta. No port lê uma vez por lançamento (a diferença é de 3 voltas em 0,4 s).
  - **Medição depois do T2** (Klink, `--fixed-fps 60`, 0 erros; ms / abates, entre parênteses o antes): Canhão 10,7 / 8523 (10,9 / 9000), Meteoro 10,7 / 5847 (11,1 / 8627: agora cai no mais perto e não num sorteado,
    então acerta menos longe), Espelho 10,5 / 8396 (10,9 / 9126), Girobola 10,2 / 5926 (igual), Espinhos 10,9 / 8789 (igual), Cabeçada 10,2 / 4661 (igual), Bomba 10,9 / 8655 (10,1 / 6643: a Bomba acerta mais ao ir ao
    mais perto e estourar), `aco_all` 10,8 / 4997 (11,3 / 7309), `aco_evo` 11,6 / 8451, `aco_cast` 13,8 / 8882. **Custo igual** (±0,4 ms). **Bot** (4 espécies × 4 sementes): Klink 695, Aron 612, Beldum 536, Bronzor 525;
    média **592** (antes 599: ruído de ±50).
- **T3 (2026-12-07) — evoluções** (só lógica; o desenho vem no T6): quatro entidades novas na `AreaSystem` (`RAIL`, `BED`, `STICK`, `BASH`; sem campos novos, só reaproveitam os arrays; o trilho guarda os "vistos" em `_orb_ref`).
  - **Garra de Metal:** a evolução (`rapid` 2, `side`) já funcionava (segundo talho do outro lado): nada novo.
  - **Canhão (`rail`):** o feixe vira um trilho de 1,2 s no chão; a cada 0,1 s imanta (1) quem o cruza, uma vez por inimigo; quem o raio já marcou entra como visto. Sem dano.
  - **Soco Meteoro (`crush`):** se algum atingido tem Ímã, puxa os marcados a até 80 px, gasta 1 Ímã de quem está mais perto e dá uma segunda onda com 50%.
  - **Espelho (`shard` 36):** no impacto final (`_impact`), estilhaços de 36 px com 50% do dano ferem os de volta; o `magnet` do golpe os marca.
  - **Girobola (`slam`):** a última volta ×1,45, raio ×1,2 e empurra 160 px (as outras voltas empurram 40; chefes não). **Espinhos (`bed`):** o estouro deixa um canteiro de 70% do raio, 2 s, 25% do dano a cada 0,5 s.
  - **Cabeçada (`bash`, `bashK`):** 0,16 s depois, um segundo golpe (70% do dano, já com `headMul`) pelo mesmo traço; o jogador não se move. **Bomba (`stick` 0,35):** grudada, puxa os marcados a 160 px/s por 0,35 s (até ~56 px, sem o teto
    de 40 px por inimigo do web: desvio pequeno) e estoura maior, marcando quem estava dentro.
  - **Check:** `tools/check_aco_t3.gd` (`ACO_T3_OK`): trilho (marca quem cruza depois, uma vez, some em 1,2 s, sem evolução não há), esmagar (gasta 1 Ímã e puxa; sem evolução não), estilhaços, volta pesada (só ela alcança a borda,
    empurra, +15% no centro), canteiro, 2ª cabeçada (×1,7 no total) e bomba grudada (puxa mais que um impulso e imanta o limpo). `check_aco_t1`, `check_aco_t2`, `check_fada_t3`, `check_dragao_t3` e `check_moves_t1_levels` passam.
  - **Medição depois do T3:** custo igual (evoluídos 9,1–10,5 ms por golpe contra 11,0 do `ref`; `aco_all` 10,3 / `aco_cast` 12,9). O **número de abates do estresse não serve para comparar**: com qualquer mudança no código o mesmo golpe vai de 2461 a 9415
    (testado na Girobola evoluída ligando e desligando o empurrão, o raio e o dano da volta pesada), porque a mudança desloca o sorteio da horda; só o tempo por quadro é confiável aqui. **Bot** (4 espécies × 4 sementes): Klink 740, Aron 609,
    Beldum 536, Bronzor 525; média **602** (T0: 599).
- **T4 (2026-12-07) — os 2 ataques novos** (propostas Q2 aprovadas: Soco Bala e Corpo Pesado; só lógica, o desenho vem no T6). O Aço fica com 12 golpes (10 ataques + 2 buffs).
  - **Soco Bala (`bullet-punch`)**, `melee` físico: cd 0,75 · dano 8 · alcance 70 · arco 1,6 · empurra 40 · `rapid` 3 (um soco a cada 0,1 s; reusa a rajada do corte do melee). Escada: +40% dano, +25% alcance, −25% cd,
    +45% dano e arco maior. Evolução "Soco Bala" (`punchStun`, `evo_needs` atk): ×1,35 dano, **4 socos** e o último atordoa 0,3 s quem acerta (chefes não).
  - **Corpo Pesado (`heavy-slam`)**, `shove` físico: cd 2,0 · dano 40 · raio 70 · empurra 140; a **Defesa de Ferro** soma 10% de dano (`lastroDmg`) e 6% de alcance (`lastroR`) por acúmulo (lastro 5: ×1,50 e ×1,30) e o golpe tem o pulo curto
    do jogador (pose `HOP`). Escada: +40% dano, +25% alcance, −20% cd, +45% dano e empurra mais. Evolução (`shock`, `evo_needs` def): ×1,4 dano, +10% alcance e, **0,25 s depois**, uma onda de choque dá 50% do dano no anel entre o
    raio e 1,6 × o raio (nova entidade `SHOCK` da `AreaSystem`).
  - Dados em `data/moves.json`; `bullet-punch` e `heavy-slam` entram em `NEW_MOVES` de `check_moves_t1_levels.gd`. Números de partida: o bot ajusta no T7. A Troca de Marcha dar um soco a mais (par P3/P7) entra no T5.
  - **Check:** `tools/check_aco_t4.gd` (`ACO_T4_OK`): rajada de 3 socos (e 4 na evolução), só o último da evolução atordoa, Corpo Pesado fere e empurra, lastro 5 dá ×1,50 e alcança a borda, onda de choque só no anel, com metade do dano, e só na evolução.
    `check_aco_t1` a `t3`, `check_fada_t4`, `check_dev_move_picker` e `check_moves_t1_levels` passam.
  - Limites: sem desenho (T6); a carta dos dois golpes na interface não foi conferida.
- **T5 (2026-12-07) — os pares** (lógica sem texto na carta; cada par só vale com o outro golpe/buff equipado; só lógica, o desenho vem no T6). Seis dos sete pares **já saem das mecânicas do T2 e do T4** porque lastro, marcha e
  Ímã são lidos por id/estado, não por lista de golpes equipados; só o P7 precisava de código novo.
  - P1 Girobola + Defesa de Ferro ×1,50 (a Troca de Marcha dá ×0,60; os dois em 5, ×0,90); P2 Espinhos + Defesa, raio ×1,30; P3 Cabeçada + Marcha ×1,40 (a Defesa a freia, ×0,75); P4 marcador + Meteoro (×1,32 em quem tem 4 Ímãs);
    P5 Canhão + Bomba (a Bomba voa ao marcado pelo Canhão); P6 Corpo Pesado + Defesa ×1,50 de dano e ×1,30 de alcance.
  - **P7 Soco Bala + Troca de Marcha** (`area_system.gd`, `_punch_extra`): com marcha ≥ 4 a rajada ganha 1 soco (3 → 4; na evolução, o último atordoa). Números em `balance.json` `steel` (`punch_marcha` 4, `punch_extra` 1).
  - **Check:** `tools/check_aco_t5.gd` (`ACO_T5_OK`): cada par com × sem a outra peça (valores acima), o P7 só com marcha ≥ 4 e a Garra de Metal sem mudança com a Defesa. `check_aco_t3`, `check_aco_t4` e `check_moves_t1_levels` passam.
- **T6 — visual (feito em 2026-12-07, subagente).** Desenho próprio do Godot (não o do web): aço azul-acinzentado e prata com reflexo cromado,
  brilho frio somado, faíscas de esmeril em branco-palha (sem laranja de fogo), engrenagens e placas; o Ímã em azul-elétrico e magenta frio com
  linhas de campo; a Armadura rota com rachaduras e lascas. Liso (sem células de 2 px). Só desenho: nenhum número, dado ou lógica mudou
  (`combat.gd`, `balance.gd`, `buffs.gd`, `move_bag.gd`, `data/moves.json` e `data/balance.json` iguais à cópia `base_t6aco`, por `cmp`; o
  `area_system.gd` só perdeu chamadas `_mark` e ganhou chamadas de desenho). Folha: `docs/plans/golpes-aco-capturas.png`.
  - Arquivos novos: `scripts/steel_fx.gd` (efeitos e o nó `SteelAura` dos potenciadores), `shaders/fx_steel_type.gdshader` (modos 0–12, 30,
    40–43, 50, 60–65, 70–71; `blend_premul_alpha`), `shaders/steel_common.gdshaderinc` (paleta, cromado, engrenagem, espinho, faísca, punho e
    bomba), `tools/check_aco_t6.gd` (`ACO_T6_OK`, `--fixed-fps 60`). FireFx ganhou 4 camadas de Aço (ar, chão, acertos, marca do Ímã/Armadura rota;
    `ST_*`, a Girobola segue o jogador) e as luzes `LIGHT_STEEL`/`LIGHT_MAGNET` (`fx_glow.gdshader`, cores 12 e 13); o ShotSystem ganhou os looks
    65 (espelho hexagonal cromado que vira, com ecos de luz) e 66 (Bomba Ímã com polos e laços de campo) no `shot_blob.gdshader`; o AreaSystem
    ganhou 2 camadas vivas de Aço (`_draw_steel`: punho de aço caindo e a mira, azul-magenta se o alvo tem Ímã; estrepe armado; trilho do Canhão
    evoluído; canteiro; bomba grudada puxando).
  - Ganchos (só chamadas de desenho): `area_system.gd` `_melee` (`metal-claw`: três talhos, o 2.º talho da evoluída varre do outro lado;
    `bullet-punch`: punho que dispara, soco que atordoa maior; faísca de metal por acerto e engrenagem sobre o atordoado), `_beam` (`flash-cannon`),
    `_dash` (`iron-head`), `_bash_hit` (eco frio da 2.ª cabeçada), `_spin_hit` (`gyro-ball`: anel de engrenagem; volta pesada), `_shove`
    (`heavy-slam`: chão rachado, cresce com o lastro), `_shock_add`/`_shock_hit` (aviso e onda de choque), `_meteors` (`_vis` = alvo com Ímã),
    pouso do `METEOR`, `_crush` (campo que se fecha, implosão e 2.ª onda), estouro da `MINE` de Aço, fim da `STICK`, `_rail_scan` (Ímã que pega),
    `_draw` (sem as marcas provisórias de meteoro e mina de Aço), `_draw_live` → `_draw_steel`; `shot_system.gd` `_impact` (estilhaços do espelho),
    `_magnet_boom` (estouro), `_end_fx` (reflexo em cada salto), `_block_fx`, `LOOK_OF`/`LOOK_MUL`; `horde_system.gd` e `wild_enemy.gd`: marca do Ímã
    (laços de campo em volta do corpo e 1 a 4 pontos sobre a cabeça) e da Armadura rota (1 a 6 rachaduras, lascas a partir de 3), num quad só
    (`z` = Ímã + 10 × Armadura rota), na batida lenta, fora da fila de indicadores, como a Fraqueza; `move_caster.gd`: lançamento dos potenciadores
    de Aço (casca fria que se fecha / engrenagem pequena que engata sobre a cabeça) e o nó único `SteelAura` no lançador, que lê `stacks_of` por id
    a cada quadro: placas com rebites (Defesa de Ferro) e engrenagens que giram (Troca de Marcha), uma por acúmulo, com passada atrás e na frente
    do sprite. `check_fada_t6.gd` passou a aceitar camadas depois das de Fada.
  - Tetos por tique: acertos pequenos (faísca, reflexo, atordoado) 8; Ímã que pega pelo trilho 4. A marca usa a camada própria (192, descarta a mais
    velha), como a Fraqueza.
  - Estresse (Klink, `meas_aco.sh` e `meas_aco10.sh`, 2 rodadas cada, abates iguais antes e depois e entre rodadas, 0 erros; antes = `base_t6aco` →
    depois, ms avg / p99): `ref` 10,3–10,4 / 19,0–19,8 → 10,6–10,7 / 19,4–19,7; `ref_cast` 12,7–13,0 / 25,5–26,8 → 12,7–12,8 / 25,7–26,3; golpes
    sozinhos 9,7–10,4 → 9,7–10,7 (Garra 9,9 → 10,1; Canhão 10,1 → 10,2; Meteoro 10,3 → 10,4; Espelho 10,1 → 10,2; Girobola 9,7 → 9,8; Espinhos
    10,4 → 10,6; Cabeçada 9,8 → 9,9; Bomba 10,4 → 10,5; Soco Bala 8,8 → 8,8; Corpo Pesado 9,7 → 9,7); `aco_all` 10,4 / 19,1–19,7 → 10,5 / 19,4–19,8;
    `aco_evo` 9,9–10,1 → 10,1–10,2; `aco_cast` 13,0–13,1 / 23,8–24,0 → 13,1 / 23,2–23,5; `aco_evo_cast` 12,9–13,0 / 23,1–23,2 → 13,0–13,3 / 22,7–23,0;
    com os 10 ataques: `aco10_cast` 12,7 / 25,4–25,5 → 12,8–13,1 / 25,9–26,4; `aco10_evo_cast` 13,0–13,1 / 25,2–26,5 → 13,1 / 25,9–26,2. Custo
    dentro do ruído (+0,0–0,3 ms). Nós: +75 fixos nos casos só de Aço (antes o Aço desenhava só com `_mark` e o FireFx, 64 camadas, e as partículas,
    9, nem nasciam; nos outros tipos já existem); nenhum por golpe ou inimigo.
  - Verificado: `check_aco_t1` a `t6`, `check_moves_t1_levels`, `check_fada_t6`, `check_dragao_t6` e `check_dev_move_picker` passam, 0 `SCRIPT ERROR`;
    capturas em janela (GL Compatibility) de todos os golpes, evoluções, buffs e marcas, sem erro de shader.
  - Limites: os pares (P1–P7) não têm desenho próprio além do que já muda no golpe (lastro no Corpo Pesado, alvo com Ímã no Soco Meteoro, soco
    extra do P7 com a mesma rajada); o Canhão continua um feixe forte (pode ofuscar inimigos atrás por 0,3 s); a marca da Armadura rota é pequena no
    tamanho real e pode ficar escondida em inimigos grandes; não foi visto em partida real com hordas (só no estresse e na clareira de captura);
    suíte completa e bot não rodados (T7).
- **T7 (2026-12-07) — equilíbrio e fechamento.**
  - **Bot** (modo fácil, 900 s, sementes 1 a 4, soma de abates; Klink 599, Aron 304, Beldum 374, Bronzor 436): **antes** (T0) Klink 741, Aron 640, Beldum 490, Bronzor 525, média **599**; com a lógica, os 2 golpes novos e o visual (dano de
    antes) 654, 547, 598, 587, média **597**; **dano ×1,7 nos 10 ataques** 580, 594, 579, 779, média **633**; dano ×2,5: 593, 611, 644, 663, média **628**. A mediana dos tipos reformulados é ≈ 1004 (faixa 800–1200): o Aço **não entra na faixa** (−37%).
  - **Decisão:** ficou **dano ×1,7** (`data/moves.json`; `STEEL_DMG` 1,7 em `tools/check_moves_t1_levels.gd` para os 8 antigos; os 2 novos já nasceram com o dano de partida), recarga igual ao web, como na Fada. Subir o dano de ×1,7 para ×2,5 não moveu a média
    (633 → 628): é o mesmo platô da Fada e do Dragão, em que o bot morre aos 100–400 s e o resultado trava. O Aço é o tipo que mais depende de buffs (lastro, marcha) e de equipar mais de um golpe, coisa que o bot não faz; por isso a média do bot
    **subestima** o tipo. Alavancas que sobram e não foram aplicadas: a defesa (a Armadura rota, por decisão do web, só afeta escudos) e o bot equipar Defesa de Ferro + Girobola. O dono decide se aceita (como a Fada em −21%).
  - **Desempenho** (Klink, `--fixed-fps 60`, 0 erros; ms avg / p99): `ref` 10,4 / 19,5 e `ref_cast` 12,7 / 25,3; golpes sozinhos 9,9–11,3 / 19–21; os 8 juntos `aco_all` 11,1 / 18,9, `aco_cast` 12,8 / 26,6, `aco_evo_cast` 13,4 / 25,7. O número de abates varia de uma execução para a outra
    conforme o código muda (T3) e não vale como comparação; o custo por quadro, sim, e ficou igual ao de antes (T0: `aco_all` 11,3, `aco_cast` 12,6, `aco_evo_cast` 13,2).
  - **Suíte inteira:** 159 checks, **0 falhas** (inclui `check_aco_t1` a `check_aco_t6`, `check_moves_t1_levels`, os de Fada e Dragão) e `save.json` igual ao de antes. As falhas "vazadas ao sair" da lista antiga não apareceram nesta rodada.
  - **Documentos:** `docs/ataques-mapa.md` (Aço: 10 ataques com visual, evoluções feitas) e `docs/ataques-sem-animacao.md` (o Aço sai da lista: 18 dos 158 ataques seguem provisórios, de 3 tipos).
  - **Não verificado:** os 12 golpes na tela de cartas/loadout da interface; uma partida real com hordas (só estresse, bot e capturas); o equilíbrio dentro da faixa de ±20% (ver a decisão acima).
