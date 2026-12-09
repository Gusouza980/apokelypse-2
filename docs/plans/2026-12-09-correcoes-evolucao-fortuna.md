# Correções: evolução com IV/brilhante e Vínculo da Fortuna no pagamento

## Pedido original
1. Evolução durante a run ignora o IV e o brilhante do Pokémon: a forma nova deve manter o IV (stats) e o brilhante do
   Pokémon do jogador, como no web.
2. O vínculo de companheiro "Fortuna" (`AllyBonus.coins`) nunca entra no pagamento de moedas ao fim da run: fazer valer,
   com o mesmo número do web.

## Resultado visível ao jogador
- Um Pokémon com IV alto (ou brilhante) que evolui na run continua forte: vida, velocidade, ataques e defesas da forma
  nova saem com o mesmo IV, o ×1,15 do brilhante e a natureza da linha. Folha e brilhos seguem brilhantes.
- Companheiros com Vínculo da Fortuna aumentam as moedas recebidas no fim da run.

## Fora de escopo
- `G.Evo.playMul` (papel evolutivo em util.js playStats) não existe no port; não foi portado aqui.
- Outras fontes de `coinMul` do web (Moeda Amuleto em items.js:33, habilidades pickup/honey-gather em ability-fx.js:152)
  não foram revistas nesta correção.
- Valores da tabela de traits: o port usa a tabela rebalanceada de `data/allies.json` (decisão Q1 do plano
  2026-12-03-companheiros-captura; Fortuna 10/16/26% contra 8/12/18% do web, guardados em `"web"`). A fórmula é a do web.

## 1. Evolução mantém IV e brilhante

### O que o web faz
- `js/entities/player.js:537-571` `evolveTo(dex)`: guarda a fração de vida, aplica a natureza da linha à forma nova
  (`G.Mons.applyNature(next, natureOf(next.dex))`), recalcula com `G.U.playStats(natMon, this.shinyWanted, null,
  masteryOn)` e troca `maxHp` (pela diferença de base), `baseAtk`, `basePa`, `baseSa`, `df`, `sd`, `baseSpd`. O sprite
  fica brilhante se `shinyWanted` e a espécie tem folha brilhante (`this.shiny = shinyWanted && hasShiny(next.dex)`).
- `js/core/util.js:104-130` `playStats`: maestria no base → brilhante (`SHINY_STAT`) → `playMul` → IV. Com `iv` nulo,
  `G.IVs.of(mon.dex)`.
- `js/data/ivs.js:57-61` `of(dex)`: lê o IV de `owned[rootDex(dex)]` — o IV é da linha, então a forma nova usa o mesmo
  IV da cópia do jogador.

### O que estava errado
`run_director.gd _apply_evo_job` montava a forma nova com a vida crua do pokedex (`mon.hp`) mais `Mastery.hp_evo`, e a
velocidade crua só com a natureza: sem IV, sem o ×1,15 do brilhante, e sem trocar ataques/defesas (que ficavam os da
forma anterior). Além disso `hp_evo` somava o `hp_add` temático da maestria, que já entra por `perks.hp` (contado duas
vezes). O sprite já mantinha a folha brilhante (`body_sprite.shiny` não muda em `use_line`).

### Correção
- `scripts/charmander.gd`: o IV e o brilhante da run ficam em `_run_iv`/`_run_shiny` ao começar; o cálculo dos
  atributos de base virou `_set_species_stats(dex, mode_spd)` (natureza da linha → `Stats.play_stats` com IV e brilhante
  → `Mastery.add_base`), usado no começo e na nova `evolve_species(dex, mode_spd)`, que também reaplica vitaminas
  (`_apply_side`), refaz `rebuild_stats` e mantém a fração de vida.
- `scripts/run_director.gd _apply_evo_job` chama `evolve_species`; o `_evo_job` não leva mais `life`/`spd`.
- `scripts/mastery.gd`: removido `hp_evo` (sem uso).

### Checks
- Novo `tools/check_evolution_iv_shiny.gd`: Charmander IV 31 em tudo e brilhante evolui; vida, velocidade, pa/sa/df/sd
  e o ataque do combate batem com `play_stats` da forma nova com IV e ×1,15; fração de vida mantida; folha e brilhos
  brilhantes; sem brilhante e com IV neutro dá os números comuns.
- Ajustados (esperavam os números crus do pokedex na forma nova): `check_vitamin_stats.gd` (a Proteína segue por cima do
  ataque **da forma nova**), `check_upgrades_t2.gd`, `check_t15.gd` e `check_title_t7.gd` (vida/velocidade da forma
  nova com o IV neutro e a natureza da linha: 95 em vez de 96 no Charmeleon, 119 em vez de 120 de velocidade no Charizard).

## 2. Vínculo da Fortuna no pagamento

### O que o web faz
- `js/data/ally-traits.js:22` família `coins` (8/12/18% nas raridades 2–4) e `:220` `mul(pl, 'coinMul', 1 + v)` — cada
  trait multiplica `pl.coinMul`.
- `js/game.js:470` o snapshot leva `coinMul: pl.coinMul × goldMul`; `js/game.js:520-521` `applyPayout`:
  `coins = round((tiempo + derrotados + jefes + recogidas) × coinMul)`.

### O que estava errado
`AllyBonus.coins` era somado (`ally_bonus.gd`), mas `SaveGame.record_run` (`scripts/save_game.gd`) só multiplicava pela
Fortuna do treinador, a Moeda Amuleto (`run_held_coin`) e o Emblema da Fortuna (`Traits.coin`). O bônus do companheiro
nunca chegava.

### Correção
- `SaveGame.record_run(..., pickup_coins, ally_coin_mul := 1.0)`: multiplica `coin_mul` por `ally_coin_mul`.
- `RunDirector._show_end` passa `_ally_coin_mul()` (o `bonus.coins` do jogador, que `AllyTeam` mantém com os
  companheiros no time).

### Checks
- Novo `tools/check_ally_coins_payout.gd`: sem companheiro o fator é 1; duas Fortunas multiplicam; o `RunDirector` lê o
  bônus do jogador; o pagamento com o fator é `round(soma × fatores × Fortuna)`.

## Verificação
- `tools/run_checks.sh evol evo ally allies vitamin trait shiny mastery upgrades save chests_b2 end payout natures ivs`:
  52 checks, 0 falhas.
- Suíte inteira: 256 checks, 2 falhas (`check_t15`, `check_title_t7`, que esperavam a vida crua); corrigidos e
  refeitos: 0 falhas.
- Não verificado em jogo real (só headless).
