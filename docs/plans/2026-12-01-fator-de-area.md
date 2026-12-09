# Plano: fator de área

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T2). Aprovada com Q1 e Q2 pela proposta. Ver a seção 8.
- Pedido original (dono): "Sim, aplicar" (Q3 da fatia `2026-12-01-estados-de-tipo.md`, antes Q4 de
  `2026-11-30-golpes-psiquico-veneno.md`), seguido de "Abrir a fatia". O dono aprovou aplicar o fator
  de área "como no web". Ao ler o web, apareceu uma regra por golpe e um upgrade sem efeito. Por isso
  a correção virou esta fatia.

## Resultado visível ao jogador

- **Amplitude (+5% de área por nível) funciona como no web:**
  - Golpes que ganham área no web ficam maiores com o upgrade. Exemplos: corpo a corpo (Bite, Dragon
    Claw, Fire Punch…), raios (Psybeam, Hydro Pump), jatos (Bubble Beam) e investidas (Aerial Ace,
    Iron Head). Hoje não crescem.
  - Golpes que o web desenha como "projétil pequeno" (gota, bolha, folha, raio, estrela, rocha…)
    **não** ganham área. Exemplos: Discharge, Whirlpool, Toxic Spikes, meteoros e Quick Attack.
    Alguns deles hoje crescem no port e vão parar de crescer.
  - Projéteis com área ficam com o tiro maior, como no web.
- **Braços Longos (+6% de alcance corpo a corpo por nível):** passa a ser vendido no acampamento e a
  funcionar. Hoje está em `data/upgrades.json`, mas fora da lista `port` (o painel não mostra) e
  nenhum script lê o seu nível.
- **Sem o upgrade,** nada muda: o fator vale 1.

## Fora de escopo

- Mudar os números de qualquer golpe ou upgrade. Só o fator de área entra.
- Bônus do web que o port ainda não tem: `synMine`, `synAura` (sinergias) e o fator de área dos aliados
  (`run-ally.js`), que é do futuro sistema de parceiro.
- Golpes de chefes e inimigos (`invasion.js` usa `1,12^n` próprio).
- Visual novo: o desenho só acompanha o alcance que já usa hoje.

## 1. O que existe hoje

- **Upgrades:** `scripts/upgrades.gd:75` calcula `radius_mul = 1 + 0,05 × nível de "area"`. A carta de
  nível multiplica por 1,12 (`charmander.gd:334`). O upgrade `mreach` está em `data/upgrades.json`, mas
  fora da lista `port` (o acampamento não o mostra), e nenhum script lê o seu nível.
- **Golpes com fator** (`_area()` em `area_system.gd`, `_area_mul()` em `shot_system.gd`, e
  `_radius_mul()` em `fire_spin.gd` e `flame_cone.gd`), aplicado **sem olhar o golpe**:
  - em `area_system.gd`: aura, shove, Thunder Wave, spin, pulse, meteoros, minas, espinhos, rastro,
    orbit, vortex, Trailblaze, Future Sight, Blink, Mind Zone, névoa;
  - em `shot_system.gd`: ida do bumerangue e explosão de `bullet-seed`;
  - nos golpes de fogo do Charmander: Fire Spin, cone e Lança-chamas.
- **Golpes sem fator:** `_melee`, `_vine_whip`, `_beam`, `_dash`, largura do Trailblaze, `_jet`, e o
  tamanho de todos os projéteis.

## 2. Regras do web

- `js/systems/combat.js:122-149`:
  - `radMul(pl)` = `pl.radiusMul` (ou 1);
  - `rad(pl, m)` = `m.radius` × `meleeReachMul` (só `kind === 'melee'`) × `radMul` (se o golpe tem a
    marca `area`);
  - `wid(pl, m)` = `m.width` × `radMul` (se `area`);
  - `sz(pl, m)` = `m.size` × `radMul` (se `area`).
  - Todos os golpes leem alcance, largura e tamanho por essas três funções (`combat*.js`).
- **Marca `area`** (`js/data/moves.js:712-756`, `tagsOf`):
  - vem do `kind` (`KIND_TAGS`): todos ganham `area`, menos `chain` e `buff`;
  - Thunder Wave: sempre `area`;
  - perde `area` se o desenho do golpe está em `NO_AREA_SHAPES`
    (`js/entities/vfx.js:1066`, "projéteis pequenos": `bone`, `fire`, `drop`, `bubble`, `leaf`,
    `shard`, `bolt`, `rock`, `blob`, `needle`, `star`, `streak`, `shuriken`, `ghostbone`, `leafblade`,
    `bseed`, `nodraw`, `spur`, `scale`, `dbreath`, `earthspike`, `stake`, `grain`);
  - Fire Spin (desenho `firearc`) ganha `area`.
- **Resultado nos 148 golpes do port que não são `buff`** (calculado rodando `tagsOf` do web):
  - **89 com área.**
  - **59 sem área:**
    - `projectile`: bullet-seed, ember, mud-bomb, pin-missile, poison-sting, razor-leaf, rock-throw,
      scale-shot, shadow-bone, sludge, thunder-shock, tri-attack, water-gun, water-shuriken;
    - `dash`: brave-bird, dig, flame-charge, quick-attack, spirit-break, teleport, u-turn;
    - `homing`: dragon-pulse, ice-shard, retaliate, swift, venoshock;
    - `aura`: bulldoze, dazzling-gleam, discharge, powder-snow;
    - `meteor`: eruption, moonblast, rock-slide, thousand-arrows;
    - `mine`: fairy-lock, spikes, steel-spikes, toxic-spikes;
    - `vortex`: sand-field, spacial-rend, whirlpool;
    - `chain`: hex, psyshock, thunderbolt;
    - `bounce`: acid-spray, electro-ball, mirror-shot;
    - `nova`: bubble, mud-shot;
    - `stun`: rock-tomb, stomping-tantrum;
    - um de cada: `beam` ice-beam, `jet` drill-run, `cone` dragon-breath, `charge` overheat,
      `boomerang` bonemerang, `quake` magnitude, `trail` toxic, `turret` substitute.
- **Jato** (`combat.js:1075`, `jetMetrics`): o comprimento sempre multiplica por `radMul`, mesmo sem
  `area` (Drill Run). A largura segue `wid`.
- **Bônus fixos:** alguns efeitos secundários usam `radMul` direto, sem olhar a marca. Exemplos:
  explosão de borda da Shadow Ball (`34 × radMul`, `combat.js:399`), choque do Tackle (`40 × radMul`,
  `combat-normal.js:143`), fragmentos do Dragon (`90 × radMul`, `combat-dragon.js:194`). Cada um
  segue o web onde o port já tem o efeito.
- **Braços Longos** (`js/data/upgrades.js:24`, `:171`): `meleeReachMul = 1 + 0,06 × nível`, máximo 8;
  só no `rad` de `kind === 'melee'`.

## 3. Decisões técnicas

- **Dado como fonte de verdade:** cada golpe sem área recebe `"no_area": true` em `data/moves.json`
  (59 golpes, incluindo os `chain`). O port não tem os desenhos do web, então a marca vem pronta no
  dado, e não da forma. Sem o campo, o golpe tem área. `tools/export_area.js` grava o campo rodando
  `tagsOf` do web e mexe só nele (o resto do `moves.json` já foi traduzido e não pode ser
  reexportado).
- **Um cálculo só:** `Combat.area_of(move) -> float` e `Combat.reach_of(move) -> float` são lidos
  **uma vez**, quando o golpe é lançado (nunca por entidade no laço).
  - Em `area_system.gd`, `_rad(s, fallback)`, `_wid(s, fallback)` e `_sz(s, fallback)` substituem
    as leituras de `radius`, `width` e `size`, como o `rad`/`wid`/`sz` do web.
  - `shot_system.gd`, `fire_spin.gd`, `flame_cone.gd` e `charmander.gd` usam o mesmo cálculo.
  - Os helpers antigos (`_area()`, `_area_mul()`, `_radius_mul()`) saem, para não ter dois caminhos.
- **Braços Longos:** `upgrades.gd` calcula `melee_reach_mul = 1 + 0,06 × nível de "mreach"`, guardado
  no jogador ao lado de `radius_mul`; `mreach` entra na lista `port` de `data/upgrades.json`.
- **Desempenho:** o fator é uma multiplicação no lançamento. O laço da horda não muda.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Regra | `no_area` nos 59 golpes; cálculo único; todos os tipos de golpe passam por ele; Braços Longos; check com upgrade ligado e desligado; medição |
| T2 | Verificação | checks, estresse, critérios |

## 5. Medição

- `stress_horde` 1000 + fogo, `--fixed-fps 60`, `--disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, na
  tomada. Referência (Charmander) e Squirtle com os 8 de Água, alternados, 3 rodadas, antes e depois.
- O estresse roda sem upgrades (fator 1). Por isso as mortes devem continuar **iguais** às de antes:
  é a prova de que, sem o upgrade, nada mudou.

## 6. Critérios de aceite

1. Com `radius_mul` 1,4, os golpes com área do web crescem 40% no alcance, na largura e no tamanho,
   e os 59 sem área não crescem. O check confere pelo menos um golpe de cada `kind` portado.
2. Braços Longos multiplica só o alcance dos golpes `melee`.
3. Jato: o comprimento cresce sempre, e a largura só com área.
4. Sem upgrade, mortes e nós do estresse iguais aos de antes da fatia; tempo de quadro igual dentro do
   ruído. Os checks passam.

## 7. Perguntas abertas para o dono

- **Q1 — Golpes que perdem área:** hoje cerca de 25 golpes ganham área no port, mas não no web
  (Discharge, Whirlpool, Toxic Spikes, meteoros, Bonemerang, a explosão do Bullet Seed…). Alinhar ao
  web reduz o alcance deles para quem tem o upgrade. A proposta é alinhar.
- **Q2 — Regra do desenho:** o web decide a área pelo desenho do golpe, uma regra herdada de quando
  projéteis pequenos não deviam crescer. A proposta é copiar o resultado (a lista dos 59) como está.
  A alternativa é decidir golpe a golpe, o que fica fora desta fatia.

## 8. Registro

### T1 — regra (2026-12-01) ✅

**Dado:**
- `tools/export_area.js` (novo) roda `tagsOf` e `skipsArea` do web e grava `"no_area": true` nos golpes
  sem área: 89 com área e 59 sem, os mesmos da seção 2.
  - Confere alguns golpes fixos: Ember, Discharge, Quick Attack e Thunderbolt sem área; Bite,
    Psybeam, Thunder Wave e Fire Spin com área.
  - O resto de `data/moves.json` ficou idêntico, conferido campo a campo contra a cópia anterior.
- `mreach` entrou na lista `port` de `data/upgrades.json`.

**Cálculo único** (`scripts/combat.gd`), lido só no lançamento do golpe:
- `area_of(player, move)`: `radius_mul`, ou 1 com `no_area`.
- `reach_of(player, move)`: `area_of` × Braços Longos, só nos golpes `melee`.
- `area_mul(player)`: o `radMul` puro, para o comprimento do jato.
- **Braços Longos:** `upgrades.gd` (`melee_reach_mul = 1 + 0,06 × nível`) e `charmander.gd` guardam o
  valor ao lado de `radius_mul`.

**Leituras trocadas:**
- **`area_system.gd`:**
  - `_rad`, `_wid` e `_sz` substituem `_area()` (17 leituras de `radius` e o `size` do orbit).
  - Ganharam o fator: `_melee`, `_vine_whip`, `_beam` (alcance, largura e mira do Psybeam), `_dash`,
    largura do Trailblaze, `_chain` (sem área: continua 1) e `_jet` (comprimento com `area_mul`,
    largura com `_wid`).
- **`shot_system.gd`:**
  - o tamanho do tiro e o raio da explosão saem já com `area_of` no `_proto`;
  - o bumerangue usa `reach_of`.
  - **Mudança de comportamento:** a explosão do Bullet Seed e a ida do Bonemerang (ambos sem área)
    deixam de crescer.
- **`fire_spin.gd` e `flame_cone.gd`:**
  - os dois `_radius_mul()` saíram;
  - o cone segue a regra do jato.
- **`fire_cast.gd`:** os golpes de fogo do caminho antigo passam pelo mesmo cálculo: Heat Wave,
  Flame Wheel, Flame Charge, Fire Punch, Overheat e Eruption.
- **Golpes sem sistema** (`charmander.gd` → `generic_move.gd`): o raio passa por `reach_of`.

**Check novo** `tools/check_area_factor_t1.gd`:
- **Contas diretas:** `reach_of` em 9 golpes, `area_of` ignorando Braços Longos, `mreach` no painel.
- **10 casos na horda**, com o alvo entre o alcance base e o alcance com o fator:
  - Bite: com área 1,4, com Braços Longos 1,3, e sem nenhum dos dois;
  - Hydro Pump: Braços Longos não vale, área vale;
  - Leaf Storm cresce e Discharge não;
  - Aerial Ace com e sem área; Quick Attack não cresce.
- **Jato:** Drill Run com comprimento × 1,4 e largura 22; Bubble Beam com os dois × 1,4.
- **Tiro:** Seed Bomb 7 → 9,8; Ember sem mudança.
- **Prova de que o check pega erro:** rodado contra a cópia do código de antes da fatia, falha
  ("bite área 1.4 … acertou false").

**Checks:** 55 de 55. Dois precisaram de ajuste:
- `check_upgrades_t1.gd`: a lista do painel tem 9 ids, não 8.
- `check_shots_t1.gd`: falhava às vezes no Shuriken, com 77 de dano ou 0 acertos.
  - **Causa:** o check não fixava a seed. Matar os alvos de um caso podia soltar uma bomba de loot
    (60 + 14 × nível = 74 no nível 1, mais 3 acertos = 77).
  - Não tem relação com o fator: no check, `radius_mul` é 1.
  - **Correção:** seed fixa, como nos outros checks. Passou 8 vezes seguidas e na suíte.

**Medição** (antes = cópia do projeto tirada antes da fatia; alternando antes/depois na mesma
sessão; na tomada):

| caso | r1 | r2 | r3 | média |
| --- | --- | --- | --- | --- |
| referência antes | 10,95 | 10,84 | 10,78 | 10,86 |
| referência depois | 10,77 | 11,03 | 10,51 | 10,77 |
| Squirtle, Água, antes | 11,80 | 12,13 | 11,55 | 11,83 |
| Squirtle, Água, depois | 11,97 | 11,51 | 11,43 | 11,64 |

- **Mortes e nós:** iguais antes e depois em todas as rodadas (referência 7351 e 977; Água 8716 e
  1106). Sem upgrade, o jogo não mudou.
- **Tempo de quadro:** igual dentro do ruído (diferenças de −0,09 e −0,19 ms).
- **Máquina:** está ~1 ms mais lenta nesta sessão que nas medições anteriores (referência 9,8 →
  10,8) nos dois lados. Por isso a comparação vale só dentro desta sessão.

**Não verificado:**
- A compra do Braços Longos no acampamento, na tela: o check só confere que ele está na lista do
  painel.
- O visual dos golpes com área no jogo: o desenho segue o alcance onde já seguia antes. Não conferi
  em captura se Bite, Psybeam ou Hydro Pump crescem o desenho junto.

### T2 — verificação (2026-12-01) ✅

**O desenho acompanha o alcance:**
- `capture_fire_vfx.gd` ganhou `--area=F`, que fixa o `radius_mul` do jogador.
- Squirtle com Hidrobomba e Corte d'Água, capturado com área 1,0 e 1,4 nos mesmos quadros:
  `fator-de-area-capturas.png`.
  - A Hidrobomba sai mais longa e mais grossa.
  - O arco do Corte d'Água fica maior.
- Pelo código, o desenho de melee, beam, dash e jato usa o mesmo `r`, `length` e `w` já multiplicados.

**Braços Longos no acampamento:** `check_upgrades_t3.gd` agora compra o Braços Longos pela linha
`Melhoria_poke_mreach` do painel Progresso e confere três coisas:
- nível 1, 120 moedas descontadas e linha "Nv. 1/8";
- `perks_for(4).melee_reach_mul` = 1,06.

**Checks:** 55 de 55, em duas rodadas seguidas da suíte.

**Critérios de aceite:**
1. ✅ **Fator de área por golpe:** com área 1,4, os golpes com área crescem e os sem área não.
   `check_area_factor_t1.gd` confere `melee`, `beam`, `aura` com e sem área, `dash` com e sem área,
   jato com e sem área, e projétil com e sem área. As contas diretas cobrem também `stun` (Thunder
   Wave), `chain` e o Trailblaze.
   - **Ressalva:** não há caso na horda para cada `kind`. `orbit`, `meteor`, `mine`, `vortex`,
     `pulse`, `trail` e outros passam pelo mesmo `_rad`/`_sz`, e o check cobre essa função pelas
     contas diretas, não por golpe.
2. ✅ **Braços Longos só no `melee`:** Bite cresce com ele, Hydro Pump não, e `area_of` o ignora.
3. ✅ **Jato:** o comprimento cresce sempre (Drill Run sem área: 110 × 1,4) e a largura só com área
   (22 contra 24 × 1,4).
4. ✅ **Sem upgrade, nada muda:** mortes e nós iguais antes e depois; tempo de quadro igual dentro
   do ruído (T1). Não repeti o estresse: nenhum arquivo de `scripts/`, `shaders/`, `data/` ou
   `scenes/` mudou depois da medição. Só mudaram ferramentas e checks.

**Não verificado:**
- Partida manual com o upgrade comprado: a sensação de alcance e o equilíbrio.
  - O Squirtle com Amplitude 8 ganha 40% na Hidrobomba.
  - Discharge e Whirlpool perdem o bônus que tinham no port.
- Capturas dos outros `kind` com área (aura, orbit, vortex…): o desenho deles já seguia o raio com
  o fator antes desta fatia.
