# Plano: melhorias do Treinador que cabem no port (Instinto múltiplo, Mão do gacha, Ojo de águila)

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono aprovou: "Pode seguir")
- Pedido original (dono): "Vamos para as melhorias do treinador".

## 1. Situação das 12 melhorias que faltam

| Id | Web | Pode entrar agora? |
| --- | --- | --- |
| `multihit` Instinto múltiplo | +1 no mínimo e no máximo do multigolpe, máx. 3, 1800 × 1,85^n | **Sim**: o port já tem multigolpe (`multi_add`) |
| `gachaball` Mão experta do gacha | +3% por nível para uma bola melhor (desloca `[50,30,18,2]`), máx. 5, 1900 × 1,85^n | **Sim**: `gacha_roll.gd` já sorteia a bola; `AllyRoll.shifted` já é o `shiftWeights` |
| `eye` Ojo de águila | +90 px de aviso shiny (a seta de borda fica maior, margem 42 em vez de 34, escala ×1,25, ícone 30 em vez de 24), máx. 5, 1500 × 1,8^n | **Sim, com a seta de borda**: o port não tem o aviso de shiny fora da tela; entra o aviso do web com o bônus (visual) |
| `chest` Cazatesoros, `map` Mapa del tesoro | baús no mapa e radar | Não: o port não tem baús |
| `legcap` Cazador de grietas | +5% de captura de lendário na fenda | Não: o port não tem captura de lendário |
| `megabracelet`, `megaluck` | megaevolução e megapedra | Não: não há megaevolução |
| `slots` Bolsa grande, `itemluck` Olfato de tesoro | itens ativos | Não: não há itens ativos |
| `heldslots` Bolsillos de objeto | objetos equipáveis | Não: não há objetos |
| `pokepoints` Poképuntos | pool de pontos por Pokémon | Não: não há Poképontos |

As 9 que ficam fora dependem de sistemas inteiros (baús, megas, itens, objetos, captura de lendários), cada um uma fatia própria.

## 2. Resultado visível ao jogador

- A aba Treinador ganha 3 melhorias: **Instinto múltiplo**, **Mão experta do gacha** e **Ojo de águila**.
- Golpes de vários acertos acertam 1 a mais, no mínimo e no máximo, por nível.
- No gacha, a bola Poké sai menos e as melhores mais; a tela da máquina mostra os "SAI %" já deslocados.
- Quando há um inimigo brilhante fora da tela, uma seta azul pulsa na borda apontando para ele; com Ojo de águila ela fica maior.

## 3. Fora de escopo

- As 9 melhorias da tabela acima.
- Cooperativo e PvP.

## 4. Contexto: web e port

| Regra | Número real | Arquivo web |
| --- | --- | --- |
| Instinto múltiplo | `bonus = multiAdd + multiHit`; `min = clamp(hitsMin + bonus, 1, 12)`, `max = max(min, clamp(hitsMax + bonus, 1, 12))` | `data/moves.js:803`, `systems/combat.js:311` |
| Mão do gacha | `shiftWeights(pesos, nível, 0,03)` sobre `IV_BALL_WEIGHTS = [50,30,18,2]` | `systems/gacha.js:44` |
| Ojo de águila | `shinyPad = 90 × nível`; seta de borda: margem 34→42, escala 1→1,25, ícone 24→30; o `shinyPad` também alarga a margem de inimigos desenhados | `ui/hud.js:672–690`, `entities/enemy.js:1553` |

Port: `Charmander.multi_add` (`charmander.gd:347`, `move_caster.gd:186`), `gacha_roll.gd` `_roll_ball`, `gacha_ui.gd:297` (os "SAI"), `AllyRoll.shifted` (por nível 3 pontos do primeiro peso, piso 5), grupo `shiny` em `shiny_wild.gd`, HUD em `slice_hud.gd`.

Desvio previsto: no web o `shinyPad` também alarga o recorte de desenho; o port desenha o mundo todo, então só a seta muda.

## 5. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| T1 | Dados e lógica: `port` do `trainer.json` ganha os 3 ids; `Perks.multi_trainer`, `gacha_ball_shift`, `eye_pad`; `multi_add` soma o nível de Instinto múltiplo; `_roll_ball` usa `AllyRoll.shifted(pesos, nível)` | `check_trainer_t1` |
| T2 | Visual (subagente): ícones e nomes na aba; "SAI %" deslocado na máquina; seta de borda de shiny com versão Ojo de águila; texto do golpe mostra o multigolpe somado | capturas + `check_trainer_ui_t2` |
| T3 | Suíte, estresse (a seta é um laço pequeno sobre o grupo `shiny`, que tem poucos nós), plano | suíte sem falhas |

## 6. Equilíbrio e riscos

- Instinto múltiplo soma ao Multigolpe do Pokémon (máx. 4): o teto de 12 acertos do web continua.
- Mão do gacha com nível 5: bola Poké de 50% para 35%, as outras três ganham 5 pontos cada.
- A seta só varre o grupo `shiny` (poucos nós); sem inimigo brilhante não custa nada.

## 7. Critérios de aceite

1. Instinto múltiplo nível N soma N ao mínimo e ao máximo dos golpes de multigolpe, com teto 12.
2. Mão do gacha nível 5 muda os pesos para 35/35/23/7 (`AllyRoll.shifted` divide os 15 pontos tirados da Poké igualmente) (medido em muitos sorteios com a seed) e a tela mostra o mesmo.
3. Seta de shiny aparece na borda só com brilhante fora da tela e fica maior com Ojo de águila.
4. A Tenda mostra as 3 melhorias com ícone, compra e efeito conferidos (aba Treinador de 19 fichas rola).
5. Suíte inteira sem falhas e estresse sem mudança de ms.

## 8. Decisões do dono (já dadas)

- Seguir com as melhorias do Treinador.

## Registro

### T2 (visual), 2026-12-08

- **Tenda, aba Treinador (19 fichas, 10 linhas, rola)**: ícones de pixel novos em `ui_icons.gd`, diferentes de todos os
  das duas abas: `claws` (três marcas de garra magenta, Instinto múltiplo, via `TRAINER_ICON`, porque o id `multihit` é
  também o Multigolpe do Pokémon), `ball_up` (Ultra Ball com seta verde, Mão experiente no gacha) e `eagle` (cabeça de
  águia com a cintila azul da seta, Olho de águia). Cores próprias (`TRAINER_ACCENT` magenta `e05fd0`, `5a7cff`,
  `c8843a`). "Seu bônus": `+2 MULTIGOLPE`, `+15% BOLA MELHOR`, `+180 PX DE AVISO`; na ficha, "AGORA +180 px"
  (`AMOUNT_SUFFIX`). No "Seu bônus" o "px" vai no nome curto: a coluna do valor (92 px) não cabe "+450 px".
- **Gacha**: os "SAI %" das quatro bolas são refeitos no `refresh` a partir de `GachaRoll.ball_weights` (`odds_text`:
  inteiro sem casa, senão 1 casa com vírgula). Nível 5 mostra **35 / 35 / 23 / 7** (o `AllyRoll.shifted` reparte os 15
  pontos tirados da Poké igualmente entre as outras três). O critério 2 acima ("35/35/26,7/3,3") não bate com o que o
  T1 implementou; a tela mostra o que o sorteio usa.
- **Seta de brilhante**: peça de HUD `hud_shiny_arrows.gd` (`ShinyArrows` no `SliceHud`, camada 1, abaixo da subida de
  nível 20 e da pausa 55). Números do web (hud.js 670-700): margem 34/42, faixa de cima 60 e de baixo 70, escala 1/1,25,
  ícone 24/30, alpha 0,6 + 0,4·sin(t/160 ms); com o Olho, a distância em metros (32 px = 1 m), como no web. Acréscimos
  de leitura (desvio visual): contorno escuro no triângulo e halo claro pulsante atrás do ícone. Sem brilhante: só
  `has_group` por quadro. Com brilhante: lista do grupo relida só quando a contagem muda ou a cada 0,5 s; posições em
  arrays pré-alocados; texto da distância formatado só quando o número muda.
- **Desvio**: a seta de mundo do S7 (`ShinyFx.ShinyAura` → `ShinyPointer`, estrela dourada tingida pela luz do dia) foi
  **removida**; a seta da HUD a substitui (duas setas para o mesmo brilhante seriam duplicadas). `check_shiny_s7` passou
  a conferir a seta da HUD. Com o brilhante vivo há 1 nó a menos que o registrado no S7.
- **Checks**: `tools/check_trainer_ui_t2.gd` → `TRAINER_UI_T2_OK` (sem `--fixed-fps`). Contagens 16 → 19 em
  `check_upgrades_t1`, `check_upgrades_ui_t2`, `check_cards_ui_c4`, `check_rarity_ui_r4`; `check_upgrade_text_t1`
  passa a pedir o ícone com a aba e confere os três desenhos novos. Também passam: `check_upgrades_ui_t3/t4/t5/t7`,
  `check_upgrades_t2/t3`, `check_tent_ui_m3`, `check_hud_run`, `check_trainer_t1`, `check_shiny_s2/s3/s4/s6`,
  `check_shiny_s7` (com `--fixed-fps 60`), `check_gacha_t1..t5`, `check_gacha_iv_t4/t5/t9`, `check_camp_t5/t7`.
- **Capturas**: `docs/treinador-capturas-2.png` (`tools/capture_trainer_t2.gd`, 4 quadros 1280×720 empilhados): aba
  Treinador rolada até as fichas novas; gacha com a Mão no nível 5; run com um brilhante fora da tela sem e com o Olho.
- **Não medido**: estresse (fica para o T3; `stress_horde.tscn` instancia a clareira com a HUD e põe brilhantes, então
  a seta entra na medição).
- **T1 (2026-12-08) — lógica:** `trainer.json` `port` ganhou multihit, gachaball, eye; `Perks.multi_hit` soma em `multi_add`; `GachaRoll.ball_weights` aplica `AllyRoll.shifted`; `Upgrades.run_eye`. Check `tools/check_trainer_t1.gd` (TRAINER_T1_OK).
- **T3 (2026-12-08) — fechamento:** suíte completa (195 checks) sem falhas, save igual. Estresse `ref` com `--fixed-fps 60`: 10,50 e 10,77 ms médio, p99 19–20 ms, 0 erros, 5852 mortes, nível 27, 1403 nós (a seta de brilhante está dentro da medição). Bot: média 927, igual à de antes (o bot não compra estas melhorias). **Não verificado:** controle físico, outras resoluções, run longa com os níveis máximos; aliados não somam o Instinto múltiplo (`run_ally.multi_add` só lê o Multigolpe do Pokémon).

### Remoção do Instinto múltiplo (2026-12-08)

- Pedido do dono: tirar o Instinto múltiplo (`multihit`) da aba Treinador, porque o Multigolpe do Pokémon já cobre o efeito. Saíram: o id no `port` de `trainer.json`, `Perks.multi_hit` e a soma em `charmander.gd`, o ícone `claws` e os acentos próprios da aba. A aba Treinador passa a ter 20 fichas (10 linhas). Checks e contagens ajustados (21 → 20). As seções acima ficam como histórico.
