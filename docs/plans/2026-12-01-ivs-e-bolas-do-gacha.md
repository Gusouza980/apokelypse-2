# Plano: IVs e bolas no gacha (sem raridade de Pokémon)

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T1 a T9). Aprovada em 2026-12-01 ("Aprovar e começar"; respostas da seção 7).
- Pedido original (dono):
  1. "No web, os pokemons possuem IV, sendo que no gacha eles saem com Ivs sorteados, dando a opção do
     jogador manter o pokemon com os ivs que ele veio no gacha, ou manter o que já tinha. No gacha
     desse jogo não tem a informação do IV. precisamos considerar isso, montando uma UX bonita,
     organizada e clara para o jogador visualizar e comparar o IV que veio no gacha com o que ele já
     possuia (no caso de pokemons repetidos). Inclusive, uma coisa que percebi é que os IVs de def e
     def especial estão sem informação nesse jogo. No web eles existem. Precisamos entender o por
     que."
  2. "Vi que você reproduziu um conceito antigo do jogo web, que não é mais utilizado. Esse conceito
     é o de raridade dos pokemons no gacha. Atualmente, no web, os pokemons não possuem mais
     raridade. Qualquer pokemon pode sair de qualquer bola (qualquer pokemon inicial, isto é,
     pokemons cuja primeira forma são daquela região). A raridade da bola influencia na chance do
     pokemon vir com IVs melhores do que o que o jogador já possui."

## Resultado visível ao jogador

**A bola é a "raridade" da tiragem; o Pokémon não tem raridade.**
- A cápsula do gacha passa a ser a **bola** que o jogador tirou: **Poké** (vermelha, 50 %), **Super**
  (azul, 30 %), **Ultra** (amarela e preta, 18 %) ou **Master** (roxa, 2 %). Ela já cai na cor da
  bola, treme mais forte nas melhores e abre com raios na cor dela. Brilhante continua sendo 1 em 100
  e troca a cápsula pelo arco-íris.
- Qualquer inicial do banner pode sair de qualquer bola. As molduras e os rótulos "RARA!", "ÉPICA!" e
  a legenda por raridade saem da tela; a legenda passa a mostrar as **bolas e o que cada uma faz com
  os IVs**.

**Todo Pokémon tem IVs (0 a 31 em seis atributos).**
- **Novo:** o cartão mostra os seis IVs sorteados e a nota total ("IV 74 %"), sem comparação.
- **Repetido:** o cartão mostra **"SEU" contra "NOVO"**, atributo por atributo, com setas verde e
  vermelha, a diferença, o total e um veredito grande ("MELHOR +9 %", "PIOR -12 %", "IGUAL"). Dois
  botões: **Ficar com o novo** e **Manter o meu**; o foco já vem no melhor dos dois, e sair da tela
  sem escolher mantém o seu (como no web).
- **×10:** cada casa da grade mostra a bola e o IV %; as repetidas abrem o mesmo cartão de
  comparação (setas e Enter, mouse ou controle). Se saírem duas cópias da mesma espécie, só uma pode
  ser a conservada (como no web).
- **Pokédex, aba Dados:** as seis barras de atributo (agora com **Defesa** e **Def. Esp.**) e o bloco
  **IVS** do que você tem, com a nota total.

## Respostas às perguntas do dono

**Por que Def e Def. Esp. estão sem informação neste jogo.** Não é um defeito: nunca foram portadas.
Três causas, na ordem em que aparecem:
1. **Os dados não vieram.** `tools/export_roster.js` copia só `dex, name, types, hp, spd, atk, rarity,
   gen, starter, pa, sa`. O `pokedex.js` do web tem também `df`, `sd` e `bst`, e o `data/pokedex.json`
   do port nunca recebeu os três.
2. **O port não tem IVs.** Nem no save (`owned` só guarda `at` e `from`) nem na partida.
3. **O port não tem o sistema de atributos físicos e especiais.** O parceiro usa só `hp` e `spd` do
   Pokédex (`charmander.gd` `_apply_species`): o ataque base (`atk`, `pa`, `sa`) não entra no dano e
   o dano recebido não tem categoria, então Defesa e Def. Esp. não teriam onde agir. O `moves.json` já
   traz `cat` (físico ou especial) por golpe, o que ajuda.

**Sobre a raridade.** No clone local do web (`a8ed181e`, 9 commits atrás do `origin/main`, nenhum
toca `gacha.js` nem `ivs.js`), o código ainda calcula `G.Evo.gachaRarity` e a usa para as moedas do
repetido (`REFUND`), as estrelas e a cor do cartão; a tabela das bolas diz explicitamente que ela é
"independente da raridade do Pokémon". Eu portei esse resto como se fosse a regra do gacha. Pelo que
o dono diz, a raridade do Pokémon saiu do jogo; o plano **remove** o que foi portado
(`data/gacha_rarity.json`, `Roll.rarity_of`, nomes e cores por raridade, molduras) e põe a bola no
lugar. O que decide o reembolso do repetido é a Q1.

## Fora de escopo

- **Mão experta** (perk do treinador que empurra para bolas melhores): o port ainda não tem esse
  upgrade; o roll da bola fica pronto para receber o deslocamento depois.
- Traços, Halloween, brilhante como coleção, sons.
- Maestria, bônus de shiny (×1,15) e o multiplicador de papel evolutivo (`Evo.playMul`) nos atributos:
  existem no `playStats` do web; o port não tem esses sistemas. Só entram espécie e IV.

## 1. O que existe hoje no port

- **Gacha:** `gacha_roll.gd` sorteia a espécie, o brilhante e a raridade (a que sai agora); `gacha_ui.gd`
  e `gacha_machine.gd` usam raridade para cor, tremor, moldura, legenda e rótulo.
- **IVs:** nenhum. `save_game.gd` (`VERSION = 4`) guarda `owned[dex] = {at, from}`; `RunConfig.owned`
  é um `Array[int]`.
- **Atributos do parceiro:** `hp` e `spd` do `pokedex.json`; os golpes escalam por upgrades, não pelo
  `atk` da espécie.

## 2. Regras do web (a fonte)

`js/data/ivs.js`:
- **Modelo:** seis IVs `hp, atk, spa, def, sdf, spd`, cada um de 0 a 31. O multiplicador do atributo
  é `0,70 + n/31 × 0,65` (0 vale 70 %, 31 vale 135 %). Cópia antiga sem IV: neutro 14 (~99 %); save só
  com `hp/atk/spd`: `spa` copia `atk`, `def` e `sdf` valem 14. Nota total = soma / 186.
- **Efeito:** `apply` multiplica `hp`, `pa`, `sa`, `df`, `sd`, `spd` da espécie
  (`js/core/util.js` `playStats`).
- **Novo:** cada IV uniforme de 0 a 31 (`roll`).
- **Repetido (`rollGacha(bola, copia atual)`)**, por soma total contra a cópia atual:

  | Bola | Pior | Igual | Melhor |
  | --- | --- | --- | --- |
  | 1 Poké | 60 % | 20 % | 20 % |
  | 2 Super | 45 % | 15 % | 40 % |
  | 3 Ultra | 30 % | 10 % | 60 % |
  | 4 Master | 10 % | 5 % | 85 % |

  Casos de borda: se a cópia atual está em 0 não há "pior", se está em 186 não há "melhor". Com Master
  e resultado "melhor", **40 %** vêm com **todos os seis IVs acima** dos da cópia atual
  (`GACHA_MASTER_PERFECT`).
- **Bola:** pesos 50 / 30 / 18 / 2 (`IV_BALL_WEIGHTS`, `js/systems/gacha.js:44`), independente da
  espécie e do brilhante.
- **Guardar:** `owned[raiz da linha].iv`; o IV é **da linha evolutiva** (`rootDex`). O merge de saves
  (`js/core/db.js:756`) mantém o de maior soma.
- **Tela (`js/ui/gacha-ui.js` `fillCmp`):** colunas "Tuyo" e "Nuevo", seis linhas mais o total em %,
  setas de melhor/pior, botão "Conservar" que troca o IV da espécie e desliga os "Conservar" das
  outras cópias da mesma espécie na tiragem. Sair sem clicar mantém o que o jogador tinha.
- **Dano e defesas (`js/systems/stats.js`):** `guard(def) = clamp((75 / def)^0,35, 0,78, 1,25)`;
  inimigos têm lado forte (`sideOf`: físico se `pa >= sa`) e o jogador se defende com `df` ou `sd`
  conforme o lado; golpes físicos usam `pa` e especiais `sa` (`fit`).

## 3. Decisões técnicas

- **Dados:** `export_roster.js` passa a gravar também `df`, `sd`, `bst` e `leg` (lendário ou singular,
  hoje deduzido da tabela de raridade que será removida). O banner volta a filtrar por `leg`, como o
  `pullable` do web (sem lendário, com sprite, forma inicial).
- **Balanceamento em `data/balance.json`** (seção `ivs`, com `_src` para `ivs.js` e `gacha.js`):
  `max`, `min_mul`, `max_mul`, `neutral`, a tabela de resultado por bola, `master_perfect` e os pesos e
  nomes das bolas. Carregado uma vez pelo `Balance`.
- **Módulo `scripts/ivs.gd`** (funções estáticas, sem estado de partida): `roll`, `total`, `pct`, `mul`,
  `apply`, `roll_gacha(bola, ref, rng)`; todas usam a `Rng.gacha` com seed (CLAUDE.md, seção 3).
  IV como `PackedInt32Array` de 6 posições, ordem do web (`hp, atk, spa, def, sdf, spd`).
- **Save:** `owned[raiz].iv = {hp, atk, spa, def, sdf, spd}` (formato do web), `RunConfig.ivs`
  (`Dictionary` raiz → IV, carregado uma vez). Save antigo sem `iv`: neutro 14 em tudo (Q4).
- **A decisão de conservar** vira dado da tiragem: `Roll.pull` devolve `ball`, `iv` e, nos
  repetidos, `ref` (o IV atual no momento da tiragem). Conservar chama `RunConfig.set_iv` e grava.
  **A tiragem não troca o IV sozinha.**
- **Cena:** o cartão de IV é uma peça nova (`iv_card.gd`, em código como o resto da UI) usada pelo ×1
  e pelo ×10; os atributos com `UiIcons.stat_icon` e barras de segmentos como a Pokédex.
- **Sistema físico e especial (Q3 = portar já), fiel a `js/systems/stats.js`:**
  - **`scripts/stats.gd`** (estático): `guard(def) = clamp((75 / max(5, def))^0,35, 0,78, 1,25)`,
    `taken(df, sd, cat)`, `side_of(pa, sa)` (físico se `pa >= sa`) e `fit(cat)` = `(cat == "special" ?
    sa : pa) / atk`. Os números (75, 0,35, 0,78, 1,25) vão para `data/balance.json` (`stats`, com `_src`).
  - **Atributos do parceiro:** `play_stats(dex, iv)` = espécie (`hp, pa, sa, atk = max(pa, sa), df, sd,
    spd` do `pokedex.json`) × `mul(iv)`. Entra em `charmander._apply_species`: `hp` e `spd` como hoje,
    mais `pa`, `sa`, `df`, `sd`.
  - **Dano que o jogador causa:** hoje o port multiplica só por `Combat.player_mul()` (melhorias); o
    ataque da espécie não entra. Passa a valer `player_mul × atk × fit(cat do golpe)`, como o web
    (`player.js:204`). Isso muda o dano de cada parceiro (Charmander 1,03, Bulbasaur 1,06, Mewtwo
    1,55...): é fidelidade ao web, e fica registrado e medido.
  - **Defesa do inimigo:** cada inimigo tem `df` e `sd` (do `pokedex.json`, pela espécie). O fator de
    cada categoria é **pré-calculado por espécie na carga** (duas tabelas pequenas) e o golpe soma
    `taken(inimigo, cat do golpe)` como fator, sem `pow` por golpe no laço (CLAUDE.md 1.4). Os
    golpes do port já têm `cat` (`moves.json`; a Família do Fogo está em `fire_moves.json`, a
    conferir no T6).
  - **Defesa do jogador:** cada inimigo bate com o lado forte (`side_of(pa, sa)` da espécie dele);
    `Charmander.hurt` recebe a categoria e aplica `taken(df, sd, cat)` do parceiro (com IV).
    Chefes e armadilhas que ignoram defesa (Arceus "pure", armadilhas) seguem ignorando, como no web.
  - **Tabelas por espécie, sem objeto por inimigo:** a horda guarda só o índice da espécie; os
    fatores ficam em arrays tipados por espécie.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Dados e IVs | `df`, `sd`, `bst`, `leg` no `pokedex.json`; seção `ivs` no `balance.json`; `ivs.gd` com seed; IV no save e no `RunConfig` (migração para neutro 14); check com seed (distribuição por bola, bordas, 40 % do Master) |
| T2 | Gacha sem raridade | tira `gacha_rarity.json` e `rarity_of`; banner por `leg`; `Roll.pull` sorteia a bola, o IV e devolve `ball`, `iv`, `ref` e o reembolso por bola (12/23/45/90); adapta os checks `gacha_t1` a `t5` |
| T3 | Bolas na tela | cápsula, cúpula, tremor, raios e rótulos pela bola; grade do banner sem molduras de raridade; legenda das bolas e o que fazem com os IVs; capturas |
| T4 | IV no ×1 | cartão de IV na revelação: novo (valores) e repetido ("SEU" contra "NOVO", veredito, botões, escolha opcional); conservar grava; capturas |
| T5 | IV no ×10 | IV % e bola em cada casa; navegação e cartão de comparação nas repetidas; uma conservada por espécie; resumo; capturas |
| T6 | Atributos e dano | `stats.gd`; `play_stats` com IV no parceiro (hp, spd, pa, sa, df, sd); `atk × fit(cat)` no dano que o jogador causa (inventário de todos os pontos de dano e da `cat` de cada golpe); medição antes e depois |
| T7 | Defesas | `df`/`sd` do inimigo (tabelas por espécie) e do jogador (`hurt` com categoria; lado do inimigo); chefes e armadilhas que ignoram; check; medição com `stress_horde` |
| T8 | Pokédex | seis barras (com Defesa e Def. Esp., já com IV) e bloco IVS na aba Dados |
| T9 | Verificação | checks, uso completo com entrada real, tempos, critérios |

## 5. Medição

- Tela do gacha: sem `stress_horde`; mesma meta do plano anterior (sem quadro acima de 18–21 ms,
  abrir a tela < 16 ms).
- **T6 e T7 mexem no laço quente** (dano causado e recebido): medir com
  `scenes/stress_horde.tscn --fixed-fps 60` antes e depois, ref e Squirtle, duas rodadas cada, mesma
  seed, na tomada (runner `scratchpad/ab_area.sh`). Os fatores de defesa são tabelas por espécie lidas
  por índice; sem `pow`, `Dictionary` nem alocação por golpe.
- **Balanceamento:** registrar o dano por segundo de cada parceiro de teste (Charmander, Squirtle,
  Bulbasaur, Mewtwo) antes e depois do `atk × fit`, para o dono ver o que mudou.

## 6. Critérios de aceite

1. Os números das tabelas da seção 2 saem em amostra grande com seed (bolas, resultado por bola,
   40 % do Master, bordas 0 e 186).
2. Nenhum Pokémon tem raridade no gacha: nada de moldura, rótulo ou legenda por raridade; qualquer
   inicial sai de qualquer bola.
3. Todo Pokémon que o jogador tem possui IV (migração do save antigo para neutro, sem perda).
4. A comparação "SEU" contra "NOVO" mostra os seis atributos, o total e o veredito; conservar troca o
   IV, sair mantém o seu; no ×10 só uma cópia por espécie fica.
5. A aba Dados da Pokédex mostra as seis barras e os IVs.
6. Defesa e Def. Esp. aparecem com valor real (dados do web) e **agem**: o dano que o inimigo causa
   usa a defesa do parceiro conforme o lado do inimigo, e o dano do golpe usa a defesa do inimigo
   conforme a categoria do golpe, com os números de `stats.js`; os IVs mexem em `hp`, `pa`, `sa`,
   `df`, `sd` e `spd`.
7. Os checks de hoje passam (adaptados onde a raridade saiu); `save.json` do dono intacto nos testes.
8. 60 FPS estáveis com a meta do CLAUDE.md (1000 inimigos, 2000 projéteis) no `stress_horde`, sem
   perda medida em T6 e T7; números registrados.

## 7. Perguntas do dono e respostas (2026-12-01)

- **Q1 — Moedas do repetido:** **por bola** (12 / 23 / 45 / 90, os quatro primeiros valores do web).
- **Q2 — Decisão no repetido:** **escolher é opcional**: sair da tela mantém o IV que o jogador tinha.
- **Q3 — Efeito dos IVs:** **portar já o sistema físico e especial** (`fit` pela categoria do golpe e
  `guard` pelo lado do inimigo), no lugar da proposta de só `hp` e `spd`. O plano ganhou T6 e T7 e a
  medição com o `stress_horde`.
- **Q4 — Cópias antigas:** **IV neutro** (14 em tudo, regra do web). O inicial do save novo também.
- **Q5 — Brilhante:** **segue só celebrado** (1 em 100, sem coleção), com a cápsula de arco-íris por
  cima da cor da bola.

## 8. Registro


### T1 — Dados e IVs (2026-12-01)

- **Dados do web que faltavam:** `tools/export_roster.js` agora grava também `df`, `sd`, `bst` e `leg`
  e ganhou **`--only=pokedex`**, que escreve só `data/pokedex.json`. A exportação completa
  reescreveria `moves.json` (traduções e `no_area` à mão) e outros arquivos ajustados depois;
  por isso foi usada só a parcial. Conferido: as 969 linhas, nenhum campo antigo mudou; todas têm `df`
  e `sd`; 87 são `leg` (Charmander: df 43, sd 50, bst 309). Esta é a causa 1 da Defesa e da Def. Esp.
  sem informação.
- **`data/balance.json`, seção `ivs`** (com `_src` para `ivs.js` e `gacha.js`): `max` 31, `min_mul` 0,70,
  `max_mul` 1,35, `neutral` 14, `outcome` por bola (60/20/20, 45/15/40, 30/10/60, 10/5/85),
  `master_perfect` 0,4 e `ball_weights` 50/30/18/2; lidos pelo `Balance` (`iv_*`).
- **`scripts/ivs.gd` (`Ivs`):** `roll`, `total`, `pct`, `mul`, `neutral`, `from_dict` e `to_dict`
  (regras de migração do web: só hp/atk/spd faz `spa` copiar `atk` e as defesas valerem 14) e
  `roll_gacha(bola, cópia atual, rng)`, com pior/igual/melhor pela soma, as bordas 0 e 186, os 40 % do
  Master e o plano B de montar a soma à mão. Tudo recebe uma `RandomNumberGenerator` (seed).
  Aplicar o IV nos atributos fica para o T6 (`mul` já está pronto).
- **Save e `RunConfig`:** `RunConfig.ivs` (id → IV), `iv_of` (neutro se não houver), `set_iv` e
  `grant(id, iv)`; o `SaveGame` lê `owned[id].iv` (formato do web) na carga e grava o IV de cada
  Pokémon em `pull_from_config`. Quem não tem IV no save vale neutro 14 (Q4). O save do dono só
  ganha o campo `iv` na próxima gravação do jogo, sem perder nada.
- **`tools/check_ivs_t1.gd`:** números do balance; neutro (84, 45 %); `mul` 0,70, 1,35 e 0,9935;
  migração de save antigo e limites 0 a 31; ida e volta do dicionário; Pokémon novo uniforme (média
  15,5 ± 0,35 em 12 000); gacha por bola contra uma cópia de 90: pior/igual/melhor dentro de ±2 pontos
  da tabela em 20 000 sorteios por bola; bordas 0 e 186; Master com todos acima: 38,6 % (esperado
  ~39 %); mesma seed repete; save e `RunConfig` (neutro, IV antigo, `set_iv`, `grant` com IV).
- **Verificação:** 72 checks passam. O `save.json` do dono mudou **entre os meus passos** (17:51; ele
  jogou: 55 tiragens e 2 runs); não tem o campo `iv`, então não foi o meu código (os checks usam `-s`,
  com o SaveGame desligado). Novas referências: carimbo 1796158264, md5 `76d678f3d5d3`.
- **Não verificado:** o save real com IV (nada é gravado fora do jogo); a UI ainda não mostra IV.

### T2 — Gacha sem raridade (2026-12-01)

- **`Roll.pull`:** cada item traz `ball` (0 Poké a 3 Master, pesos 50/30/18/2 do `Balance`, sorteada
  depois da espécie e do brilhante), `iv` (novo: `Ivs.roll`; repetido: `Ivs.roll_gacha(bola, atual)`),
  `ref` (o IV atual do jogador, vazio no novo) e `refund`. Novo grava o IV no `RunConfig`;
  **repetido não troca o IV do jogador**: a escolha é da tela (T4). Moedas do repetido pela bola
  (12/23/45/90, `balance.json`; brilhante repetido ×3), como na Q1.
- **Sem raridade de Pokémon:** `data/gacha_rarity.json`, `tools/export_gacha.js`, `Roll.rarity_of` e
  os nomes/cores por raridade saíram. O banner filtra por `leg` do `pokedex.json` (forma inicial,
  com sprite, sem lendário) e dá **os mesmos 9 tamanhos do web** (63, 48, 63, 38, 63, 31, 43, 36, 47).
- **Tela (o mínimo; o desenho das bolas é o T3):** `GachaMachine.BALL_NAME`/`BALL_COLOR` no lugar das
  raridades (Poké vermelha, Super azul, Ultra amarela, Master roxa; brilhante é o índice 4); a cápsula,
  o tremor, os raios e o rótulo ("ULTRA BALL!") seguem a bola; a melhor do ×10 é a de maior bola
  (brilhante à frente); a grade do banner ficou por número da Pokédex, sem molduras de raridade; a
  legenda mostra as bolas e a chance de cada uma.
- **Estrelas de raridade removidas** também do cartão do parceiro no acampamento e da tela principal
  da Pokédex (a espécie não tem mais raridade).
- **Checks adaptados:** `check_gacha_t1` (banners do web, item sem `rarity`, bola em 0 a 3, bolas
  1492/898/551/59 em 3000, IV novo guardado, repetido paga pela bola e não troca o IV, mesma seed
  repete espécie, brilhante, bola e IV), `t2` (ordem da Pokédex e legenda das bolas), `t3`, `t4`,
  capturas. **72 checks passam**; `save.json` do dono sem alteração desde o T1.
- **Não verificado:** o visual final das bolas (T3) e a escolha de IV na tela (T4).

### T3 — Bolas na tela (2026-12-01)

- **As quatro bolas em pixel art** (`GachaMachine.capsule`): Poké (vermelha e branca), Super (azul com
  duas listras vermelhas), Ultra (preta com barra amarela) e Master (roxa com marcas rosa), todas com o
  botão na costura; a brilhante segue de arco-íris. Estão na cúpula da máquina, na queda, na grade do
  ×10 e nos cartões do painel. As cores de brilho, raios e faíscas (`BALL_COLOR`) são vermelho, azul,
  amarelo e roxo.
- **Por bola:** a cápsula cai na cor da bola; treme com amplitude, batidas e duração crescentes
  (Poké 5° e 4 batidas em 0,7 s; Master 14° e 10 batidas em 1,3 s); os raios giram em número crescente
  (10, 12, 14, 16); de Ultra para cima a tela treme na abertura; o rótulo diz "POKÉ BALL!" a "MASTER
  BALL!" e o brilhante mostra "BRILHANTE!" com a bola ao lado do nome.
- **Painel "O que pode sair":** a grade ficou de células iguais (44 px, sem molduras de raridade) e
  ganhou **quatro cartões de bola**: cápsula, nome, "SAI 50 %" e "IV+ 20 %" (a chance de um repetido
  vir com IV melhor, da tabela do `balance.json`), com a explicação "IV+" e "cada inicial: 1 em N, de
  qualquer bola" embaixo. O painel e os botões desceram um pouco (`PANEL_H`).
- **Checks:** `check_gacha_t2` confere os textos dos cartões (as quatro bolas, chance de sair e de IV
  melhor) e o texto das chances; 72 checks passam. Capturas revistas: cúpula, as quatro cápsulas,
  Poké, Ultra e Master brilhante. `save.json` sem alteração.
- **Não verificado:** a escolha de IV na tela (T4).

### T4 — IV no ×1 (2026-12-01)

- **`scripts/iv_card.gd` (`IvCard`):** o cartão de IVs, montado em código. **Novo:** título "IVS DO NOVO", a
  nota total em % no canto, seis barras de 31 segmentos (uma por atributo: Vida, Ataque, At. Esp.,
  Defesa, Def. Esp., Veloc.) na cor da bola, o número de cada um e o total (soma / 186); "IV PERFEITO!"
  quando os seis são 31. **Repetido:** "COMPARAR IVS" com a mesma barra mostrando o IV **novo** em verde
  (acima do seu), vermelho (abaixo) ou cinza (igual), um **traço branco no IV que o jogador tem**, o
  número "14 > 29" e a diferença ("+10", "-8", "="), o total ("54% > 61%"), um veredito grande
  ("MELHOR +7%", "PIOR -12%", "IGUAL"; em pontos quando a diferença em % é 0) e dois botões. A dica
  "o traço branco é o seu IV" fica no cabeçalho.
- **Escolha opcional (Q2):** **FICAR COM O NOVO** troca o IV da espécie (`RunConfig.set_iv`, que o
  SaveGame grava) e **MANTER O MEU** não muda nada; depois de escolher o cartão responde "CONSERVADO"
  e não aceita outra escolha; sair sem escolher (Enter fora do cartão, clique no fundo, Esc) mantém
  o seu. O **foco já vem no melhor botão** (o novo só se é melhor; igual ou pior, manter), então
  Enter sozinho nunca piora o parceiro. O item da tiragem guarda `kept`.
- **Cena do ×1:** a cena foi para a esquerda (centro em x = 380) para o cartão caber à direita; ele
  desliza e as barras enchem em 0,8 s, junto com o selo e as moedas. O aviso de baixo vira "[ENTER]
  ESCOLHER  [ESC] MANTER O MEU" quando há escolha. O ×10 segue centrado e ainda sem cartão (T5).
- **`tools/check_gacha_iv_t4.gd`:** novo (valores, nota, sem botões), repetido melhor (diferenças por
  atributo, veredito, total, foco em FICAR COM O NOVO, o IV troca, o cartão responde uma vez), pior
  (foco em manter, manter não troca), igual, sair sem escolher, e uma tiragem real pelo `Roll` com a
  seed (o cartão traz o IV sorteado e conservar o grava). `check_gacha_t3` e `capture_gacha_spin`
  passaram a levar `iv` e `ref`; `check_gacha_t5` fixa a seed.
- **Medição (janela, 60 FPS):** `_spin` 0,6 ms e nenhum quadro acima de 18,5 ms em 420 quadros, com o
  cartão de comparação. Capturas revistas (novo, perfeito, repetido melhor).
- **Verificação:** 73 checks passam; `save.json` do dono sem alteração. Não verificado: controle
  físico no cartão.

### T5 — IV no ×10 (2026-12-01)

- **Casas:** cada casa revelada mostra a **bola** (cápsula de 24 px no canto), a **nota do IV** em % (cor:
  dourada se melhor que o atual, vermelha se pior) e um selo: **"IV ATUAL"** (verde) quando o IV da
  cópia é o que o jogador tem agora e **"IV MELHOR!"** (dourado) num repetido melhor que o atual.
- **Depois do resumo:** o texto ganhou "N COM IV MELHOR: ESCOLHA PARA COMPARAR" (ou "NENHUM REPETIDO TRAZ
  IV MELHOR") e um botão **CONTINUAR**. As casas viram botões (setas, Enter ou mouse; anel branco no foco)
  e o foco já vai para a primeira com IV melhor (ou para Continuar). Enter, Enter escolhe o melhor.
- **Cartão por casa:** repetida com IV diferente do atual = a comparação do T4 (centralizada, grade
  escurecida), com o foco no melhor botão; escolher fecha o cartão em 0,45 s. Casa nova ou cópia já
  conservada = o cartão só para ver, com **FECHAR** (`IvCard.show_for(..., closable)` e sinal `closed`).
  Esc fecha só o cartão; um clique fora ou X também.
- **Uma cópia por espécie:** a comparação é sempre contra o **IV atual** (não contra o do sorteio), que
  muda a cada escolha; quando uma cópia é conservada, a anterior da mesma espécie perde o selo
  "IV ATUAL" (as casas se repintam). Manter o meu não muda nada.
- **Correção no shader da revelação:** ele ignorava o `modulate` do nó (os sprites da grade não
  escureciam com o cartão aberto); agora multiplica por ele.
- **`tools/check_gacha_iv_t5.gd`:** bola e nota em todas as casas; selos; resumo "2 COM IV MELHOR";
  foco na primeira melhor; conservar a casa 0 (compara com 10) e depois a casa 1 (compara com 20 e
  deixa a casa 0 sem selo); manter o meu; casa nova só para ver com FECHAR; Esc fecha só o cartão;
  Continuar volta. `check_gacha_t5` agora clica numa área vazia (a casa do meio virou botão).
  `capture_gacha_ten` refeito (resultado e cartão aberto).
- **Medição (janela, 60 FPS, 700 quadros do ×10 com cartão aberto):** nenhum quadro acima de 20 ms.
- **Verificação:** 74 checks passam. O `save.json` do dono foi regravado pelo jogo às 18:59 (o dono
  jogou): **37 Pokémon, todos com `iv` neutro 14**, ou seja, a migração do T1 funcionou no save real.
- **Não verificado:** controle físico nas casas e no cartão.

### T6 — Atributos e dano (2026-12-01)

- **`scripts/stats.gd` (`Stats`):** `play_stats(mon, iv)` = os atributos da espécie (`pokedex.json`: `hp`,
  `pa`, `sa`, `df`, `sd`, `spd`) vezes o multiplicador do IV de cada um (`ivs.js apply`: vida, defesas e
  velocidade arredondadas; ataques com 2 casas; `atk` = o maior dos dois); `cat_index` (físico 0, especial
  1, nenhum −1). Sem maestria, shiny e papel evolutivo (o port não os tem).
- **Dano que o jogador causa:** o web multiplica o golpe por `atk × fit(cat)`, que é o **`pa` da espécie
  nos físicos e o `sa` nos especiais** (`player.js atkFor`, `stats.js fit`). O port só tinha
  `player_mul()` (melhorias, modo, STAB); agora `Combat.attack_mul(cat)` = `player_mul()` × ataque da
  espécie, com `Combat.set_species_attack(pa, sa)` chamado ao montar o parceiro e `Combat.cat_of(move)`
  lendo o `cat` do `moves.json`. **Inventário dos pontos de dano** (todos migrados): o despacho do
  `charmander._cast` (projéteis e área, que cobrem `shot_system` e `area_system`, e o golpe genérico via
  `generic_move`, que guarda `cat`), o `fire_cast._dmg` (Onda de Calor, Roda e Carga de Fogo, Soco de Fogo,
  Erupção, Superaquecimento, Fogo-fátuo), `ember_shot`, `flame_cone` e `fire_spin` (os três especiais), e os
  números mostrados na subida de nível (`level_ui`). Ficam sem o ataque da espécie, como no web: bomba do
  loot, Desvarío e o dano de estados.
- **Atributos do parceiro:** `charmander._apply_species` passa a usar `Stats.play_stats` com o IV do
  parceiro (`RunConfig.iv_of`): vida e velocidade agora vêm de lá. **IV neutro (14) vale ×0,9935** (regra do
  web: "~99 %"): todo parceiro perde cerca de 1 % de vida e velocidade em relação ao que o port fazia
  (Charmander 88 → 87 de vida, 105 → 104 de velocidade). Cinco checks que fixavam esses números foram
  atualizados (`check_t4`, `t8`, `t9`, `title_t3`, `title_t6`, `upgrades_t2`).
- **Medição do dano nominal do golpe inicial** (`tools/measure_partner_damage.gd`: dano × multiplicadores ÷
  recarga, modo fácil, IV neutro, mesma fórmula do jogo, sem aleatoriedade):

  | Parceiro | Golpe | Antes | Depois | Mudança |
  | --- | --- | --- | --- | --- |
  | Charmander | Brasa (esp.) | 24,84 por golpe, 47,8/s | 25,34, 48,7/s | +2 % |
  | Squirtle | Jato d'Água (esp.) | 16,10, 36,6/s | 15,46, 35,1/s | −4 % |
  | Bulbasaur | Chicote de Vinha (fís.) | 21,85, 35,2/s | 20,98, 33,8/s | −4 % |
  | Mewtwo | Confusão (esp.) | 12,65, 23,0/s | 19,48, 35,4/s | **+54 %** |

  O Mewtwo, com `sa` 1,55, sai bem mais forte como parceiro (como no web); os iniciais mexem poucos %.
- **`tools/check_stats_t6.gd`:** `play_stats` neutro, IV 0 e 31 e IV por atributo; categorias de golpes
  (Brasa especial, Picada física, Pique de Trabalho nenhuma); `attack_mul` por categoria; golpe genérico
  com a categoria; parceiro da run com IV 31 (Squirtle: 122 de vida e ataques ×1,30 e ×1,31).
- **Medição de desempenho:** `attack_mul` troca a chamada de `player_mul` (que continua em cache por quadro)
  por ela mais uma leitura num array de 2 posições, uma vez por lançamento de golpe e, nos três golpes de
  fogo por tique (Giro, Lança-chamas, Brasa), por acerto. Nenhuma alocação nova. A medição com
  `stress_horde` fica junto com o T7 (que mexe no dano recebido).
- **Verificação:** 75 checks passam; `save.json` sem alteração (carimbo 1796162347, md5 `39934ea9d3ad`).
- **Não verificado:** jogar uma run inteira com cada parceiro (só o dano nominal e os checks).

### T7 — Defesas (2026-12-01)

- **`data/balance.json`, seção `stats`** (com `_src` para `stats.js:16`): `guard_ref` 75, `guard_exp` 0,35,
  `guard_lo` 0,78, `guard_hi` 1,25. **`Stats.guard(def)`** = `clamp((75 / def)^0,35, 0,78, 1,25)`: 75 não
  muda o dano, pouca defesa aumenta até 25 %, muita reduz até 22 %. Também `Stats.mon_of` (a Pokédex lida
  uma vez; o `Charmander._mon` passou a usá-la, sem a cópia própria), `guards`, `guards_of_dex` e
  `side_of_dex` (lado forte: especial se `sa > pa`, empate físico).
- **Defesa do inimigo (o que o jogador causa):** `Combat.hurt(ref, dano, nome, cat)` multiplica pelo fator
  da espécie do alvo. **Horda:** `species_guard` (2 fatores por espécie, físico e especial) e
  `species_side`, preenchidos ao carregar; lido por índice, **sem `pow`, `Dictionary` nem alocação por
  golpe**. **Inimigo único** (`wild_enemy`): `guard` e `side` da espécie no `setup`. A categoria vem do
  perfil do golpe (`_p_cat`, preenchido em `Combat.profile`), então todo `Combat.strike` (`shot_system` e
  `area_system`) já a leva; os golpes de fogo e os genéricos passam a categoria direto (`hit_circle` e
  `hit_capsule` ganharam o parâmetro). **Sem categoria** (bomba do loot, Desvarío, estados e danos de
  veneno/queimadura) o dano passa inteiro, como no web.
- **Defesa do jogador (o que ele recebe):** `Charmander.hurt(dano, nome, cat)` multiplica por
  `guard[cat]`, calculado em `_apply_species` da Defesa e da Def. Esp. **com IV**. Quem bate informa o
  lado forte da espécie dele: a horda (`species_side`) no contato, o inimigo único (`side`) no contato, e
  os tiros de chefe (`boss_shot.launch(..., side)`; Mewtwo e chefe de marco pegam o `side` do corpo).
- **Efeito médio na horda fácil:** as 5 espécies têm defesa baixa (fator médio 1,25 contra físico e 1,23
  contra especial): o jogador causa cerca de 23 a 25 % mais dano a elas do que antes do T7.
- **Checks:** `tools/check_stats_t7.gd` (fatores e limites, lado forte, tabelas da horda iguais às de
  `Stats`, golpe com categoria na horda e no inimigo único, sem categoria passa inteiro, `strike` com o
  perfil, `guard` do parceiro com IV, dano recebido por categoria e o tiro de chefe). Três checks de
  mecânica (`areas_t2`, `moves_en_t1`, `shots_t1`) medem o dano no alvo e agora igualam a defesa da horda
  a 1 para continuarem medindo só o golpe. 76 checks passam; `save.json` sem alteração.
- **Medição com `stress_horde` (`--fixed-fps 60`, 1000 inimigos, mesma seed, 3 rodadas, na tomada), antes
  (T6) e depois (T7), tempo médio por quadro / p95:**

  | Caso | Antes | Depois |
  | --- | --- | --- |
  | Charmander (referência) | 10,14 ms / 15,98 | 10,29 ms / 16,19 |
  | Squirtle com 8 golpes de água | 11,14 ms / 17,30 | 10,38 ms / 16,95 |

  Sem perda: a referência varia 1,5 % (dentro do ruído entre rodadas, 9,9 a 10,5) e a água ficou mais
  leve. As mortes divergem (referência 7351 para 8245; água 8574 para 5718), mas é efeito das **bombas do
  loot**, que dependem da ordem das mortes (CLAUDE.md 1.6), e não de perda de dano: rodando cada golpe de
  água sozinho nas duas versões, as mortes ficam iguais ou maiores com o T7 (hidrocorte 7742 → 8273,
  hidrobomba 7525 → 8484, redemoinho 8352 → 8522, jato d'água 16 → 20, raio de bolhas 7632 → 7608).
- **Não verificado:** jogar uma run inteira para sentir o equilíbrio (dano recebido e causado mudaram: ver as
  mudanças do T6 e a de +23 % contra a horda); o dano dos chefes por categoria só foi testado com o tiro.

### T8 — Pokédex (2026-12-01)

- **Aba Dados** (`pokedex_ui._tab_data`): agora são **seis barras** de segmentos: Vida, Ataque, At. Esp.,
  **Defesa e Def. Esp.** (as duas que faltavam) e Velocidade, com os valores **do Pokémon do jogador, já com
  os IVs** (`Stats.play_stats` com `RunConfig.iv_of`; Squirtle com IV de vida 31: 90 vira 122), nas escalas do
  web (vida 340, ataques 3,1, defesas 160, velocidade 230). À direita de cada barra, o **IV dele** ("IV 17"; 31
  em dourado), e embaixo uma barra **"IV total"** com a nota em %. A cobertura de "Ainda não o tem" segue:
  quem o jogador não tem mostra só "Registro incompleto".
- **Compacto:** os IVs foram para a mesma linha de cada atributo (uma primeira versão com uma grade de IVs
  separada empurrava o total e o estilo para fora da tela do aparelho).
- **Checks:** `check_pokedex_tabs` confere o cabeçalho "Atributos e IVs (0 a 31)", os seis nomes, o "IV total",
  os valores de IV (31, 0, 20, 14, 7), a vida já com o IV (122) e a nota total certa. `capture_pokedex_data`
  salva a aba (Squirtle com IVs variados e Charmander neutro); revisadas. 76 checks passam; `save.json` sem
  alteração.

### T9 — Verificação (2026-12-01)

- **`tools/check_gacha_iv_t9.gd` (só entrada de verdade pelo `Input`, rodado com 7 seeds):** Enter gira o ×1
  (repetido); Enter adianta; o foco já está num botão do cartão; ← leva a FICAR COM O NOVO; Enter conserva
  e o IV vai para o `RunConfig`; o foco volta ao botão girar e Enter só volta à máquina, sem gastar ticket;
  o parceiro com esse IV entra na run com a **vida certa** (`Stats.play_stats`); X gira o ×10; Enter adianta;
  Enter abre o cartão da casa com IV melhor e conserva; ↓ até o Continuar e Enter volta à máquina.
- **Checks:** **77 passam** (os 66 de antes do gacha, os do gacha, `ivs_t1`, `gacha_iv_t4`, `gacha_iv_t5`,
  `gacha_iv_t9`, `stats_t6`, `stats_t7`). `save.json` do dono sem alteração pelos testes (carimbo e md5
  iguais desde a última jogada dele).
- **Tempos (janela, 60 FPS):** abrir o gacha 1,1 ms; `_spin` do ×1 0,5 ms e do ×10 0,8 ms; trocar de banner
  9 ms (< 16); 1 quadro de 20,4 ms em 1200 (o resto sem passar de 20). `stress_horde`: sem perda (T7).
- **Varredura de raridade de Pokémon:** só sobraram comentários que falam da bola; o campo `rarity` do
  `pokedex.json` (do web) não é mais lido por nada do gacha, do acampamento nem da Pokédex (`level_offer`
  usa "raridade" para os tiers das cartas de nível, que é outra coisa).
- **Critérios de aceite:**
  1. **Tabelas do web em amostra grande com seed:** bolas 50/30/18/2, pior/igual/melhor por bola dentro de ±2
     pontos em 20 000 sorteios, bordas 0 e 186, Master com todos acima ~39 % (`check_ivs_t1`,
     `check_gacha_t1`).
  2. **Nenhuma raridade de Pokémon no gacha:** sem moldura, rótulo ou legenda por raridade; qualquer inicial
     sai de qualquer bola (banners com os 9 tamanhos do web); a bola é a raridade da tiragem.
  3. **Todo Pokémon tem IV:** migração para neutro 14; o save real do dono (37 Pokémon) já foi regravado
     pelo jogo com `iv` em todos.
  4. **Comparação "SEU" contra "NOVO":** os seis atributos, total e veredito; conservar troca o IV; sair
     mantém o seu; no ×10, uma cópia por espécie (`check_gacha_iv_t4`, `t5`, `t9`).
  5. **Pokédex, aba Dados:** seis barras com os IVs aplicados, o IV de cada atributo e o total
     (`check_pokedex_tabs`).
  6. **Defesa e Def. Esp. com valor real e agindo:** dados exportados do web (causa 1), ataque físico e
     especial da espécie no dano (T6), defesa do inimigo e do parceiro com IV (T7).
  7. **Checks de hoje passam, `save.json` intacto nos testes.**
  8. **Desempenho:** `stress_horde` sem perda medida em T6 e T7 (T7: referência 10,14 para 10,29 ms; água
     11,14 para 10,38 ms).
- **Não verificado:** controle físico em todas as telas novas; máquina fraca; jogar uma run inteira com
  cada parceiro e sentir o equilíbrio (o dano causado e recebido mudou, ver T6 e T7); o dano dos chefes
  por categoria além do tiro; o web lado a lado em tiragens reais.
- **Fora de escopo, mantido:** Mão experta, traços, Halloween, brilhante como coleção, maestria, bônus de
  shiny e papel evolutivo nos atributos, sons.
