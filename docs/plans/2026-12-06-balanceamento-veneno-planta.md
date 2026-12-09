# Plano: balancear para baixo Planta e Veneno

- Data: 2026-12-06
- Estado: **concluído em 2026-12-06** (só dados e checks; nenhuma lógica de script mudou).
- Pedido original (dono): "Veneno e Planta estão muito acima da média; precisamos balanceá-los para baixo um pouco."
  Não é para destruí-los: ficam na mesma faixa dos outros tipos já reformulados.
- Fora de escopo: golpes de outros tipos, evoluções (`evo_mods`), lógica de scripts, visuais, Articuno/Mew/Moltres e demais
  arquivos de outras frentes, `save.json`.

## 1. Resultado visível ao jogador

Quem joga com Planta ou Veneno continua forte, mas deixa de ser o tipo que ganha sozinho: o Drenado cura menos, o veneno
corrói um pouco menos por tique e os golpes dos dois tipos causam 10% menos dano base.

## 2. Medição do bot e meta

Bot em modo fácil (`tools/sim_run.gd`, `--fixed-fps 60 --mode=easy --secs=900`, sementes 1 a 4, soma de abates). Mediana dos
controles (Squirtle 1004, Caterpie 1064, Marowak 870, Charmander 561, Gastly 515, Lutador 789) ≈ 1004.
**Meta: Planta e Veneno entre ~800 e ~1200 de soma (±20%), de preferência perto de 1100.**

O bot escolhe sempre a primeira carta de nível; o primeiro golpe de Pokémon puro de Veneno é `sludge`, e o de Planta vem de
`data/starters.json` (`vine-whip` ou `razor-leaf`).

## 3. O que a investigação mostrou (antes de mudar)

- Teste só de dano (Planta ×0,8, Veneno ×0,85 no `dmg` de todos os golpes de ataque): os Pokémon **Planta/Veneno duplos**
  quase não caíram (Bulbasaur 1733 → 1609, Oddish 1770 → 1430, Bellsprout 1584 → 1405), enquanto os puros caíram muito
  (Treecko 1780 → 970, Ekans 1405 → 925). Ou seja, o que sustentava os duplos eram os **estados**, não o dano.
- Teste só de estados (`leech_heal` 0,5 → 0,2, `poison_stack_flat` 0,8 → 0,6, `poison_hp_pct` 0,004 → 0,003): Bulbasaur
  1733 → 1221, Oddish 1770 → 1358, Bellsprout 1584 → 1220, Koffing 1506 → 1316, Ekans 1405 → 999; Chikorita (Planta pura,
  sem muito Drenado) não mexeu (1111 → 1114).
- Conclusão: os estados (cura do Drenado e dano contínuo do veneno) fazem o grosso do trabalho; um corte pequeno de dano
  base fecha o restante nos puros. O teste de estresse da horda (`stress_horde`) não serve para achar golpe-outlier: ele
  mata ~8245 inimigos mesmo sem golpe nenhum (bombas e gemas), então a medição por golpe foi feita só pelo bot.

## 4. Números mudados (antes → depois)

`data/balance.json`, seção `status`:

| Chave | Antes | Depois | Motivo |
|---|---|---|---|
| `leech_heal` | 0,5 | 0,2 | Drenado curava metade do dano; era o que mantinha os Planta duplos vivos 900 s. |
| `poison_hp_pct` | 0,004 | 0,003 | Veneno: parte por vida máxima do inimigo por acúmulo por tique. |
| `poison_stack_flat` | 0,8 | 0,6 | Veneno: parte fixa por acúmulo por tique. |

(`_src` de `poison_*` e `leech_*` ganhou a menção ao desvio de equilíbrio.)

`data/moves.json`, `dmg` base (×0,9) dos 18 golpes de ataque de Planta e Veneno; os `ups`/`evo_mods` são multiplicadores e
herdam o corte:

| Golpe | Antes | Depois | Golpe | Antes | Depois |
|---|---|---|---|---|---|
| vine-whip | 19 | 17,1 | sludge | 17 | 15,3 |
| razor-leaf | 10 | 9 | poison-sting | 8 | 7,2 |
| leaf-storm | 12 | 10,8 | toxic | 8 | 7,2 |
| giga-drain | 9 | 8,1 | toxic-spikes | 9 | 8,1 |
| seed-bomb | 15 | 13,5 | acid-spray | 9 | 8,1 |
| energy-ball | 19 | 17,1 | venoshock | 16 | 14,4 |
| solar-beam | 40 | 36 | sludge-wave | 18 | 16,2 |
| leaf-tornado | 11 | 9,9 | cross-poison | 16 | 14,4 |
| bullet-seed | 6 | 5,4 | | | |
| trailblaze | 22 | 19,8 | | | |

Nenhum `cd` mudou; os potenciadores (growth, grassy-terrain, acid-armor, coil) não mudaram. Conferido por comparação: só
a chave `dmg` desses 18 golpes difere do arquivo anterior.

Sem número de balanço tocado: `bad_poison_*`, `corrode_mul`, `syn.*`, `leech_cap/dur/every/per/level`, evoluções.

## 5. Checks ajustados (consequência dos números novos)

- `tools/check_moves_t1_levels.gd`: nova tabela `BALANCE_MUL` (id do golpe → fator por chave) com a constante
  `GRASS_POISON_DMG = 0.9`, comentada como "desvio de equilíbrio do plano 2026-12-06-balanceamento-veneno-planta"; a regra do
  Lutador (`FIGHT_DMG`) fica como estava.
- `tools/check_type_status_t1.gd` (caso do Drenado): a cura esperada passa a ler `Balance.leech_heal` em vez do literal 0,5.
- `tools/check_status_t1.gd` (veneno): o dano esperado dos casos "Veneno 3" e "Gravemente envenenado + Corroído" passa a ser
  calculado a partir de `poison_hp_pct`, `poison_stack_flat`, `poison_level_scale`, `poison_state_cap` e `corrode_mul`
  (hoje 32 e 14; antes 43 e 18).

## 6. Resultado do bot (soma de abates, sementes 1 a 4)

| Pokémon | Tipo | Antes | Depois |
|---|---|---|---|
| Bulbasaur (1) | Planta/Veneno | 1733 | 937 |
| Oddish (43) | Planta/Veneno | 1770 | 1121 |
| Bellsprout (69) | Planta/Veneno | 1584 | 1177 |
| Chikorita (152) | Planta | 1111 | 1058 |
| Treecko (252) | Planta | 1780 | 1121 |
| Turtwig (387) | Planta | 1384 | 823 |
| **Média Planta** | | **1560** | **1040** |
| Koffing (109) | Veneno | 1506 | 1317 |
| Ekans (23) | Veneno | 1405 | 1113 |
| Grimer (88) | Veneno | 1254 | 1323 |
| Nidoran♀ (29) | Veneno | 1189 | 1020 |
| Zubat (41) | Veneno/Voador | 997 | 762 |
| **Média Veneno** | | **1270** | **1107** |

Controles (iguais aos medidos antes, prova de que só Planta e Veneno mudaram): Charmander 561, Squirtle 1004, Caterpie 1064,
Marowak 870.

Variantes intermediárias testadas: dano ×0,9 Planta e ×0,95 Veneno (Koffing 1692, ruído de uma semente de 857 abates) e a de
cima (×0,9 nos dois, escolhida, por ser número redondo e deixar a média do Veneno em 1107).

## 7. Estresse determinístico (`stress_horde`, `--fixed-fps 60`, 2 rodadas, 1000 inimigos)

- Referência sem golpes de Planta/Veneno: `ref` 8245 abates e `ref_cast` 7844, **iguais ao de antes**; 0 `SCRIPT ERROR`.
- Todas as configurações com golpes de Planta (`--dex=1`) e Veneno (`--dex=109`), sem evolução, com evolução e com
  `--cast=1`: 0 erros e abates idênticos entre as duas rodadas (determinismo confirmado).
- Quadro médio (ms): `ref` 10,7 → 10,4; `ref_cast` 11,1 → 11,2; Planta 11,1 → 11,1; Planta evoluída 9,8 → 11,0; Veneno
  10,7 → 10,1; Veneno evoluído 11,1 → 11,4; Veneno com elenco 11,9 → 13,1.
  Só números mudaram (nenhum código), então o custo por quadro não tem motivo para mudar. As diferenças acima vêm de a
  partida divergir (mais ou menos abates, nível e quantidade de nós: ex.: Planta evoluída, 2364 → 8757 abates, e Veneno com
  elenco, 6242 → 11436) e não de custo de sistema; por isso não vale tratá-las como piora ou melhora.

## 8. Suíte

Suíte inteira (137 checks, comando do projeto com `--fixed-fps 60` nos de Raiz e Lutador): **0 falhas** na rodada final, sem
`SCRIPT ERROR`, e `save.json` **igual** ao de antes. Na primeira rodada falhou só `check_status_t1` (esperava o dano de
veneno antigo), corrigido como na seção 5. A edição de texto de `_src` no `balance.json` aconteceu durante a rodada final
(só texto, o JSON continua válido); `check_status_t1` e `check_type_status_t1` e `check_moves_t1_levels` também passaram
isolados antes.

## 9. Limites honestos

- O bot tem muito ruído: uma semente varia de ~70 a ~860 abates; julgue pelo grupo. Koffing (1317) e Grimer (1323) ficaram
  ~10% acima da faixa de 1200, e Zubat (762) ~5% abaixo de 800; Turtwig (823) e Bulbasaur (937) estão perto do piso.
  Sem cortar um Pokémon às custas de outro não dá para apertar mais só com dados.
- Pokémon só testados nesta rodada: os listados acima (11); Planta/Veneno com Inseto, Fantasma etc. (Gastly, Weedle...)
  não foram medidos, mas passam pelos mesmos números de estado e de golpe.
- Só o modo fácil e o bot que escolhe sempre a primeira carta foram medidos; modos mais difíceis e jogo humano não.
- Visual e som não foram conferidos (nada visual mudou).
