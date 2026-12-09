# Plano: estados de tipo (Água, Elétrico e Planta)

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T3). Ver a seção 8.
- Pedido original (dono): "Estados de tipo", a próxima fatia sugerida no fechamento de
  `2026-11-30-golpes-psiquico-veneno.md` (Q2 daquele plano). No web, todo golpe aplica o estado do seu
  tipo ao acertar. O port já tem a base (veneno e confusão, T1 daquela fatia), mas Água, Planta e
  Elétrico ainda não aplicam nada.

## Resultado visível ao jogador

- **Água — Encharcado:** cada acerto de Água molha o inimigo. Molhado, ele ataca mais devagar e leva
  mais dano de golpes Elétricos. Gotas pingam dele.
- **Elétrico — Paralisia:** cada acerto Elétrico acumula carga. O inimigo fica mais lento e, com a
  carga cheia, trava por um instante. Faíscas estalam no corpo.
- **Planta — Drenado:** cada acerto de Planta planta uma semente. A semente suga vida ao longo do
  tempo e cura o jogador com metade do dano. Fios verdes de vida voam do inimigo para o jogador.
- **Combinação:** Água prepara o Elétrico (molhado leva até +48% de dano Elétrico). Hoje nenhum
  inicial tem cartas dos dois tipos; ver Q2.
- **Leitura na tela:** cada inimigo mostra **um** indicador de estado por vez, o de maior prioridade
  (ver seção 3). Isso evita poluir a horda e mantém o custo baixo.

## Fora de escopo

- Os estados dos outros tipos do web: Gelo (`cold` e congelar), Lutador (`vuln`), Terra (`root`),
  Voador (`blind`), Pedra (`shatter`), Sombrio (`healCut`), Aço (`break`), Fada (`weak`) e a Herida do
  Dragão. Os golpes desses tipos ainda nem foram portados.
- Habilidades que mudam a força dos estados (`statusK`: Sheer Force 0, Serene Grace 2). O port não
  tem habilidades; `statusK` = 1.
- Fogo: a queimadura já existe no port, nos nós próprios do Fogo.
- Firebase, coop e ranking (CLAUDE.md 2.4). Os códigos de rede do web (`k`, `q`, `l`) não entram.

## 1. O que existe hoje

- **Base de estados** (golpes-psiquico-veneno, T1):
  - `Combat.profile(move)` registra, por golpe, o que ele aplica no acerto;
  - `Combat.strike(ref, dmg, nome, prof)` aplica o dano e depois os estados;
  - horda com arrays paralelos (`poison`, `conf`, `slow`...) e o mesmo nos nós (`wild_enemy.gd`).
- **Imunidade por tipo:** a horda guarda `FLAG_PSYCHIC` (tipo Psíquico, imune à confusão), lido do
  `dex_types` do diário.
- **Lentidão:** `slow` com teto 0,85 (`Balance.slow_cap`), já usada no passo da horda e dos nós.
- **Paralisia por golpe:** Onda de Trovão (`stun`) já trava 1 s (chefe 35%). É regra do golpe, à parte
  do estado do tipo, e continua.
- **Ataque do inimigo:** a horda tem `touch_cd` e os nós `_touch_cd`; os dois descontam `delta` a cada
  tique.
- **Golpes afetados:** 8 de Água, 10 de Planta, 5 de Elétrico, todos já no `ShotSystem` e no
  `AreaSystem` (passam por `Combat.strike`).
- **Indicadores de estado:** tontura (confusão, a cada 12 tiques) e bolhas (veneno, a cada 30), cada
  um em camada própria do FireFx; estática sobre o paralisado (Onda de Trovão).

## 2. Regras do web

Fonte: `js/data/type-status.js` (FIELD, `applyLocal`, `onHit`, `tick`, `soakElectricMul`, `atkRate`,
`slowAdd`), `js/systems/combat.js` (`dressHit`:222, `hit`:2310, acerto de projétil:2480) e
`js/entities/enemy.js` (`atkDt`:240, passo:681, `applyStun`:372).

**Como se aplica** (`onHit`):
- Todo acerto de golpe do tipo (projétil ou área), exceto `buff`, aplica `statusK` acúmulos (1).
- Resistência por tipo: `immune` zera; `half` aplica `ceil(n × 0,5)`. Com n = 1, `half` ainda dá 1.
- Cada aplicação soma até o teto e **renova** a duração.

| estado | tipo do golpe | teto | dura | resistência | efeito |
| --- | --- | --- | --- | --- | --- |
| Encharcado (`soak`) | Água | 6 | 4 s | Planta: metade | dano Elétrico × (1 + mín(0,48; 0,08 × acúmulos)); ataques do inimigo no ritmo máx(0,52; 1 − mín(0,48; 0,08 × acúmulos)) |
| Paralisia (`para`) | Elétrico | 8 | 3,5 s | Elétrico: imune | +0,04 de lentidão por acúmulo (somada à `slow`, teto 0,85); ao **chegar** a 8, trava 0,28 s (chefe, juiz e final: × 0,35) |
| Drenado (`leech`) | Planta | 6 | 4 s | Planta: metade | a cada 0,55 s fere 0,9 × acúmulos × (1 + 0,06 × nível do jogador) e cura o jogador com metade |

- **Trava:** `applyStun` mantém o maior tempo. O chefe final limita a 0,15 s e o lendário na fase 2 a
  0,2 s; no port, esses casos caem no × 0,35 de "pesado" (`Combat.is_heavy`). Confirmar no T1.
- **Ritmo de ataque:** o web multiplica o `dt` dos relógios de ataque (`touchCd`, tiros, finale) por
  `atkRate`. No port: `touch_cd` da horda e dos nós (o port não tem inimigo que atira).
- **Dano Elétrico:** `dressHit` multiplica antes do dano, junto com as regras dos outros tipos.

## 3. Decisões técnicas

- **Perfil:** `Combat.profile` ganha `soak`, `para` e `leech` pelo tipo do golpe (1 cada), e
  `strike` aplica o ×Encharcado nos Elétricos antes do dano. Nada de `Dictionary` no acerto.
- **Horda:** arrays novos `soak`, `soak_left`, `para`, `para_left`, `leech`, `leech_left`,
  `leech_tick` e `dot_acc` (já existe) para o dano fracionado do Drenado. Flags novas `FLAG_GRASS` e
  `FLAG_ELECTRIC` para as resistências.
- **Nós** (`wild_enemy.gd`): os mesmos campos tipados.
- **Cura do jogador:** soma por tique da horda e cura uma vez por tique, sem chamada por inimigo.
- **Lentidão:** o passo da horda e dos nós usa `mín(0,85; slow + 0,04 × para)`.
- **Indicador único por inimigo:** um só efeito por vez, o de maior prioridade. Ordem (do web,
  `DRAW`): confusão > paralisia > drenado > veneno > encharcado. Um laço escalonado, a cada 12 tiques
  por inimigo, decide qual mostrar. A tontura e as bolhas do T3/T4 passam a usar essa escolha.
- **Números** em `data/balance.json` "status", com `_src`.
- **Visual** (pixel art animado, desenho novo; ver `memory/visual-direction-godot`):
  - gotas que pingam do corpo e respingam no chão (Encharcado);
  - faíscas curtas que estalam e um arco que pula entre as patas (Paralisia), e um clarão na trava;
  - broto com cipó enrolado no corpo e fios de vida que voam até o jogador a cada tique (Drenado).

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Regras | perfil, horda, nós, lentidão, ritmo de ataque, ×Elétrico, trava, Drenado com cura; `balance.json`; check com os números do web; medição |
| T2 | Visual | indicador único por prioridade; gotas, faíscas e semente; clarão da trava; fios de vida; capturas; medição |
| T3 | Verificação | checks, estresse, capturas, critérios |

## 5. Medição

- `stress_horde` 1000 + fogo, `--fixed-fps 60`, `--disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, na
  tomada, GPU livre.
- Casos:
  - Charmander de referência;
  - Squirtle (`--dex=7`) com os 8 de Água;
  - Pikachu (`--dex=25`) com os 5 Elétricos;
  - Bulbasaur (`--dex=1`) com os 10 de Planta.
- Antes do T1 (base) e depois de cada passo. Referência e casos alternados na mesma sessão, 3
  rodadas.
- Atenção: com a horda inteira molhada, paralisada ou drenada, o laço da horda faz mais trabalho por
  inimigo. O indicador único existe para não somar três efeitos por inimigo.

## 6. Critérios de aceite

1. Água, Elétrico e Planta aplicam Encharcado, Paralisia e Drenado com os números do web (teto,
   duração, resistência, efeitos, trava, cura), conferidos em check na horda e num nó de chefe.
2. Estados em arrays tipados; laço da horda sem alocação; nenhum sorteio novo sem seed.
3. Cada inimigo mostra um indicador por vez, pela prioridade; os três estados novos têm visual próprio
   em capturas.
4. As linhas de Squirtle, Pikachu e Bulbasaur ficam a até +0,3 ms da sua base; a referência (sem
   estados novos) não fica mais cara. Mortes iguais entre execuções. Os checks passam.

## 7. Perguntas abertas para o dono

- **Q1 — Indicador único:** mostrar só o estado de maior prioridade por inimigo (proposta, mais
  limpo e barato) ou todos ao mesmo tempo, como o web (até 3)?
- **Q2 — Mistura de tipos:** as cartas saem pelos tipos do Pokémon (Bulbasaur: Planta e Veneno;
  Slowpoke: Água e Psíquico), e nenhum tem Água e Elétrico. Vale oferecer cartas de Água ao Pikachu
  (ou Elétricas ao Squirtle) para a combinação aparecer? Isso muda o sorteio de cartas e fica fora
  desta fatia, salvo pedido.
- **Q3 — Fator de área** (Q4 do plano anterior) continua esperando decisão.

## 8. Registro

### T1 — regras (2026-12-01) ✅

Respostas assumidas (o dono aprovou sem responder):
- **Q1:** indicador único por inimigo, pela prioridade.
- **Q2:** sorteio de cartas sem mudança.
- **Q3:** o fator de área continua esperando decisão.

**Feito** (números em `data/balance.json` "status", com `_src` para `type-status.js`, `combat.js` e
`enemy.js`):
- **Perfil:** `Combat.profile` marca `soak`, `para` e `leech` pelo tipo do golpe (1 por acerto;
  `buff` não aplica). `Combat.strike` multiplica o dano Elétrico por (1 + mín(0,48; 0,08 ×
  Encharcado)) antes do dano e aplica os estados depois. Funções `soak`, `para`, `leech` e
  `soak_mul` por referência, para a horda e para os nós.
- **Horda:**
  - arrays `soak`, `soak_left`, `para`, `para_left`, `leech`, `leech_left`, `leech_tick`;
  - flags `FLAG_GRASS` e `FLAG_ELECTRIC` pelos tipos da espécie (`dex_types`).
- **Tique:**
  - o tempo corre antes do efeito, como no web;
  - o Drenado fere pelo `_hurt_dot` (resto fracionário em `dot_acc`) e soma metade numa cura única
    do jogador no fim do tique.
- **Ritmo de ataque:** o `touch_cd` corre a máx(0,52; 1 − mín(0,48; 0,08 × Encharcado)).
- **Lentidão:** passa a ser `slow + 0,04 × Paralisia`, com teto 0,85.
- **Trava:** ao chegar a 8 de Paralisia, trava 0,28 s (`stun_for`).
- **Nós** (`wild_enemy.gd`): os mesmos campos e regras. A trava é × 0,35 em chefe, lendário e final.
  O `stun()` ainda aplica os limites do final (0,15 s) e do lendário na fase 2 (0,2 s).
- **Resistência:** Planta recebe metade do Encharcado e do Drenado (`ceil(n / 2)`; com 1 por acerto
  continua 1, igual ao web); Elétrico é imune à Paralisia.

**Check novo** `tools/check_type_status_t1.gd`, 7 casos:
- Encharcado: teto 6, 4 s, e Planta com 1;
- Elétrico molhado 100 → 148 e +1 de Paralisia, com o Elétrico imune;
- Paralisia: teto 8 e trava de 0,28 s;
- Paralisia 5: anda 80% do livre;
- Drenado 3 em 1,2 s: dano de 3 tiques e cura de metade;
- relógio do toque a 52% com Encharcado 6;
- nó de chefe: trava de 0,098 s e ×1,24 Elétrico com Encharcado 3.

**Check ajustado:** em `check_areas_t2`, o Raio Solar agora também drena. Os acertos passam a ser
contados pelos acúmulos de Drenado, e o dano deve ser pelo menos 4 × acertos.

**Checks:** 54 de 54.

**Medição** (alternando na mesma sessão; na tomada, GPU em P8 nas duas sessões):

| caso | base: média (dif.) | T1: média (dif.) | T1 − base | nós / mortes (base → T1) |
| --- | --- | --- | --- | --- |
| referência | 9,75 | 9,73 | — | 976 / 7351 → 976 / 7351 |
| Squirtle, 8 de Água | 10,54 (+0,79) | 10,56 (+0,83) | +0,04 | 1105 / 8716 → 1105 / 8716 |
| Pikachu, 5 Elétricos | 10,34 (+0,60) | 9,81 (+0,08) | −0,52 | 1044 / 8588 → 943 / 8144 |
| Bulbasaur, 10 de Planta | 10,23 (+0,48) | 10,25 (+0,52) | +0,04 | 1370 / 7632 → 1287 / 7565 |

- Os três casos estão dentro de +0,3 ms da base. A referência não mudou.
- **Pikachu:** ficou mais barato e matou menos porque a Paralisia freia e trava a horda. Com menos
  gente perto, há menos acertos e menos nós de morte.
- **Bulbasaur:** o Drenado mata um pouco antes, com menos inimigos vivos ao mesmo tempo.
- **Squirtle:** sem Elétrico, o Encharcado só atrasa o toque, então as mortes não mudam.
- Nós e mortes são iguais nas 3 execuções de cada caso, sem erros.

### T2 — visual (2026-12-01) ✅

**Indicador único** (resposta assumida da Q1):
- **Horda:** `_status_fx` roda a cada 12 tiques por inimigo, escalonado, e mostra só o estado de
  maior prioridade: confusão > paralisia > drenado > veneno > encharcado (ordem do `DRAW` do web).
- **Ritmo:** veneno (bolhas, 0,5 s) e Encharcado (gotas, 0,6 s) têm animação mais longa e só
  renovam a cada 3ª vez (36 tiques).
- **Constantes:** saíram `DAZE_EVERY` e `BUBBLE_EVERY`; a tontura e as bolhas do plano anterior
  passaram a usar essa escolha.
- **Nós:** fazem o mesmo, a cada 12 quadros.

**Visual novo** (`shaders/fx_status.gdshader`, camada própria 20 do FireFx; pixel art de 2 px com
contorno):
- **Encharcado:** 3 gotas nascem na borda do corpo, escorrem, caem acelerando até os pés e respingam
  em dois pingos.
- **Paralisia:** 3 raiozinhos de 3 trechos estalam em volta do corpo, sorteados de novo a cada 1/15
  s e piscando.
- **Drenado:** semente cravada no alto do corpo, com duas folhas que balançam e um cipó que abraça a
  barriga, com um pulso verde-claro correndo por ele.
- **Trava** (chegar a 8 de Paralisia): estalo `E_SPARK`, clarão de paralisia e 4 faíscas.
- **Fios de vida do Drenado:** a cada tique, uma mota verde voa do inimigo até o jogador.
  - Na horda, 1 em cada 3 inimigos drenados solta mota (pelo índice), para não encher a camada.
  - Nos nós, sempre: 2 motas.

**Ferramenta:** `capture_fire_vfx.gd --status=1` põe 5 inimigos parados (velocidade 0, sem trava),
cada um com um estado, sem golpes. Capturas: `docs/plans/estados-de-tipo-capturas.png`. Da esquerda
para a direita: Encharcado, Paralisia, Drenado, veneno e confusão, em 4 momentos.

**Achado:** a primeira captura travava os inimigos para segurá-los parados, e a estática da trava
cobria os indicadores. Na partida, o mesmo vale para quem está travado: a estática da trava aparece
por cima do indicador. Isso é esperado, porque a trava é o estado mais forte.

**Checks:** 54 de 54.

**Medição** (alternando na mesma sessão; na tomada, GPU em P8):

| caso | r1 | r2 | r3 | média | dif. T2 | dif. base |
| --- | --- | --- | --- | --- | --- | --- |
| referência | 10,18 | 9,58 | 9,83 | 9,86 | — | — |
| Squirtle, Água | 10,39 | 10,61 | 10,24 | 10,41 | +0,55 | +0,79 |
| Pikachu, Elétrico | 10,27 | 9,81 | 10,35 | 10,14 | +0,28 | +0,60 |
| Bulbasaur, Planta | 10,18 | 10,79 | 10,32 | 10,43 | +0,57 | +0,48 |

- Os três ficam dentro de +0,3 ms da base. O Bulbasaur é o mais perto do limite (+0,09) e tem a
  rodada mais ruidosa (r2 10,79, p95 17,84).
- A referência variou 0,6 ms entre rodadas nesta sessão. As diferenças por rodada têm esse ruído.
- Nós e mortes são iguais aos do T1 em todos os casos: o visual não muda a lógica. Sem erros.

### T3 — verificação (2026-12-01) ✅

**Checks:** 54 de 54, em duas rodadas seguidas da suíte inteira.
- **Achado:** na primeira rodada, `check_shots_t1.gd` falhou de vez em quando no caso do Bullet Seed
  ("acertou 6 vezes", "acertou 8 vezes"). O caso media os acertos pela vida perdida, com 1 de dano
  por acerto. Desde o T1, cada acerto de Planta põe Drenado, e o dano do Drenado entra na mesma conta.
  - Como o número de tiques do Drenado na janela varia, a falha aparecia só às vezes.
  - Correção: o caso conta os acertos pelos acúmulos de Drenado (2 a 4) e exige pelo menos 1 de dano
    por acerto, como já faz o Raio Solar em `check_areas_t2.gd`.
  - Passou 5 vezes seguidas sozinho e nas duas rodadas da suíte. Só o check mudou: a regra do jogo
    está certa.

**Critérios de aceite:**
1. ✅ **Números do web:** `check_type_status_t1.gd` confere, na horda e num nó de chefe:
   - teto e duração do Encharcado, e a metade para Planta;
   - ×1,48 no dano Elétrico com 6 de Encharcado, e Elétrico imune à Paralisia;
   - teto, duração e trava da Paralisia (0,28 s), a trava de chefe (×0,35) e a lentidão de 80%;
   - dano e cura do Drenado;
   - ritmo de ataque molhado (0,74 contra 0,5 seco).
2. ✅ **Arrays e sorteio:**
   - Os estados estão em arrays empacotados (`soak`, `soak_left`, `para`, `para_left`, `leech`,
     `leech_left`, `leech_tick`).
   - Nada de `Array`, `Dictionary`, `String` ou lambda nas funções novas do laço da horda.
   - Todo sorteio de `horde_system.gd`, `wild_enemy.gd` e `combat.gd` passa pelo `Rng` com seed.
   - O visual não sorteia em script: o raio da faísca vem do hash no shader.
3. ✅ **Indicador e visual:** um indicador por inimigo, pela prioridade, e os três estados novos
   com desenho próprio em `estados-de-tipo-capturas.png` (T2).
4. ✅ **Desempenho e mortes:** medidos no T2.
   - Squirtle, Pikachu e Bulbasaur ficam a até +0,3 ms da base; o Bulbasaur é o mais perto do
     limite (+0,09).
   - Nós e mortes são iguais nas 3 rodadas e iguais aos do T1.
   - Não repeti o estresse no T3: nenhum arquivo de `scripts/`, `shaders/` ou `data/` mudou depois
     da medição e das capturas do T2. Só mudou um check.

**Não verificado:**
- Jogo manual com os três estados numa partida normal: ritmo do indicador e leitura em movimento,
  com a horda andando.
- A animação ao vivo: as capturas mostram 4 quadros parados por estado.
- Os visuais de Água e Planta no `shot_blob` podem ter a mesma luz invertida em y que foi corrigida
  no veneno (T4 da fatia anterior). Ainda não foram revisados.
- A combinação Água + Elétrico em jogo: nenhum Pokémon jogável tem os dois tipos de carta (Q2). Só o
  check confere o ×Elétrico.
- Perguntas ainda abertas: Q3 (fator de área).

**Resposta do dono (2026-12-01):** Q2 — manter as cartas pelos tipos do Pokémon. A combinação Água +
Elétrico vai aparecer naturalmente com o futuro sistema de parceiro.
