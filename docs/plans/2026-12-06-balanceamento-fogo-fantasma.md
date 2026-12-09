# Plano: balancear para cima Fogo e Fantasma

- Data: 2026-12-06
- Estado: **concluído em 2026-12-06** (só dados e checks; nenhuma lógica de script mudou).
- Pedido original (dono): "Fogo e Fantasma ainda estão abaixo da média (são os dois na faixa de 500 abates)." Não é para
  exagerar: ficam na mesma faixa dos tipos já reformulados (é o trabalho inverso de `2026-12-06-balanceamento-veneno-planta.md`).
- Fora de escopo: golpes de outros tipos (inclusive Lutador, Pedra, Terra, Planta, Veneno e os números `fight`, `rock`,
  `ground`), evoluções (`evo_mods`), lógica de scripts, visuais, Articuno/Mew/Moltres, `rift_system`, `run_director`,
  `dev_panel`, `dev_move_picker`, `level_offer`, `save.json`.

## 1. Resultado visível ao jogador

Quem joga com Fogo ou Fantasma deixa de ser o tipo fraco: os golpes dos dois tipos ficam mais fortes e disparam mais
depressa, e cada acúmulo de Queimadura passa a queimar 50% mais por tique.

## 2. Medição do bot e meta

Bot em modo fácil (`tools/sim_run.gd`, `--fixed-fps 60 --mode=easy --secs=900`, sementes 1 a 4, soma de abates). Mediana dos
controles ≈ 1004 (Squirtle 1004, Caterpie 1064, Marowak 870, Lutador 789, Pedra ~839, Planta 1040, Veneno 1107).
**Meta: Fogo e Fantasma entre ~800 e ~1200 de soma (±20%), de preferência perto de 900–1000.**

O bot escolhe sempre a primeira carta de nível e a sacola leva no máximo **2 golpes** (`MoveBag.MAX_DMG`). Pokémon de Fogo
e Fantasma terminam a partida com golpes do tipo mais golpes Normais (corpo-a-corpo, Hiper-raio...), então o tipo só
controla metade do que acontece. Todos os Pokémon medidos morrem entre ~100 s e ~600 s (nenhum chega aos 900 s), e uma
semente sozinha varia de ~10 a ~450 abates: julgue pela média do grupo.

## 3. O que a investigação mostrou (antes de mudar)

Linha de base (8 Pokémon, 4 sementes): Fogo 640 de média, Fantasma 721. (Gastly deu 523; o valor de 515 citado no pedido vem
de uma medição anterior.)

Testes isolados, sobre Charmander, Vulpix e Growlithe (Fogo) e Gastly, Shuppet, Duskull e Yamask (Fantasma), média por
Pokémon (referência sem mudança: Fogo 667 com Charmander, Vulpix e Growlithe, e Fantasma 721):

| Teste (só isto muda) | Fogo | Fantasma |
|---|---|---|
| dano ×1,3 | 707 | 735 |
| só estado: `burn_damage_per_stack` 2 → 3 | 653 | 721 (Fantasma não tem estado) |
| recarga ×0,8 | 812 | 698 |
| dano ×1,6 | 751 | 801 |
| recarga ×0,7 | 749 | 792 |
| recarga ×0,5, dano ×1,4 | 771 | 1041 |
| dano ×1,3 e recarga ×0,8 | 764 | 924 |
| dano ×1,5 e recarga ×0,8 | 728 | 867 |
| dano ×1,8, recarga ×0,7, queima 4 | 787 | 851 |
| dano ×2,2, recarga ×0,7, queima 3 | 833 | 949 |

Conclusões:

- **Fantasma não tem estado** (nenhuma chave em `status` é dele): o tipo só se mexe por dano e recarga. Responde mais à
  **recarga** (golpes de arco curto e de invocar valem pela frequência) do que ao dano.
- **Fogo**: o estado (Queimadura, `horde.burn_damage_per_stack`) sozinho não mexe (653 contra 667) porque a queimadura
  quase nunca derruba o que importa antes de a horda chegar. Só dano ou só recarga também dão ganho pequeno: ao dobrar o dano
  o ganho satura (+25%), então a partida é limitada pela sobrevivência do jogador (2 golpes, horda de ~96 vivos),
  não por um golpe só. Foi preciso combinar dano e recarga.
- **Golpe isolado** (Charmander com o golpe inicial trocado, 4 sementes, antes de mudar; ruidoso, só para achar golpe fraco):
  Fogo: Brasa 561, Lança-chamas 628, Giro de Fogo 1035, Onda de Calor 647, Fogo Fátuo 617, Roda de Fogo 530, Ataque de
  Chamas 577, Soco de Fogo 548, Erupção 560, Superaquecimento 427. Fantasma: Lambida 488, Bola Sombria 820, Feitiço 507,
  Sombra Furtiva 588, Vento Sinistro 922, Últimas Honras 565, Osso Sombrio 559, Ladrão Espectral 436. Referências: Jato
  d'Água 862, Bolha 602. Sem um outlier claro e consistente (as pontas variam de semente para semente); os mais fracos
  (Superaquecimento, Ladrão Espectral, Lambida, Feitiço) recebem o mesmo fator dos outros: sem prova, não vale tratá-los
  em separado. O estresse de horda também não serve para achar esse golpe (mata ~8000 inimigos com bombas e gemas).

Escolha final: Fogo dano ×1,8 e recarga ×0,7, queimadura 2 → 3; Fantasma dano ×1,4 e recarga ×0,65. Variantes testadas no
caminho: Fogo 1,8/0,8 (836), 2,0/0,8 (819) e 2,0/0,75 (803): ruído de ±100, e 1,8/0,7 deu a melhor média (932).

## 4. Números mudados (antes → depois)

`data/balance.json`, seção `horde`:

| Chave | Antes | Depois | Motivo |
|---|---|---|---|
| `burn_damage_per_stack` | 2,0 | 3,0 | Queimadura rende mais por acúmulo e por tique (`_src` ganhou a menção ao desvio). |

`data/moves.json`: só `dmg` e `cd` base dos 18 golpes de ataque de Fogo e Fantasma (os `ups` e `evo_mods` são
multiplicadores e herdam). Conferido por comparação com o arquivo de antes: só esses 18 golpes diferem, só nessas duas chaves.

| Golpe (Fogo, dano ×1,8, recarga ×0,7) | dmg antes → depois | cd antes → depois |
|---|---|---|
| ember | 18 → 32,4 | 0,52 → 0,364 |
| flamethrower | 6 → 10,8 | 1,05 → 0,735 |
| fire-spin | 18 → 32,4 | 0,3 → 0,21 |
| heat-wave | 14 → 25,2 | 1,25 → 0,875 |
| will-o-wisp | 14 → 25,2 | 4 → 2,8 |
| flame-wheel | 12 → 21,6 | 0,28 → 0,196 |
| flame-charge | 22 → 39,6 | 0,8 → 0,56 |
| fire-punch | 36 → 64,8 | 0,9 → 0,63 |
| eruption | 44 → 79,2 | 2,4 → 1,68 |
| overheat | 60 → 108 | 3,2 → 2,24 |

| Golpe (Fantasma, dano ×1,4, recarga ×0,65) | dmg antes → depois | cd antes → depois |
|---|---|---|
| lick | 14 → 19,6 | 0,48 → 0,312 |
| shadow-ball | 19 → 26,6 | 0,66 → 0,429 |
| hex | 17 → 23,8 | 0,9 → 0,585 |
| shadow-sneak | 14 → 19,6 | 0,45 → 0,2925 |
| ominous-wind | 9 → 12,6 | 3 → 1,95 |
| last-respects | 10 → 14 | 6 → 3,9 |
| shadow-bone | 22 → 30,8 | 0,95 → 0,6175 |
| spectral-thief | 20 → 28 | 2,4 → 1,56 |

Os potenciadores (sunny-day, morning-sun, curse, phantom-force) não mudaram. Também não mudou nenhum número de Articuno, Mew,
Moltres nem de outro tipo. `data/fire_moves.json` não é lido por nenhum script e não foi tocado.

## 5. Checks ajustados (consequência dos números novos)

- `tools/check_moves_t1_levels.gd`: `BALANCE_MUL` ganhou os 18 golpes, com as constantes `FIRE_DMG` 1,8, `FIRE_CD` 0,7,
  `GHOST_DMG` 1,4 e `GHOST_CD` 0,65, comentadas como desvio do plano 2026-12-06-balanceamento-fogo-fantasma.
- `tools/check_horde.gd`: o valor esperado de `burn_damage_per_stack` passa de 2,0 para 3,0 (comentado).
- `tools/check_infest_t1.gd`: o tique de queimadura repartido passa a ser calculado de `Balance.burn_damage_per_stack`
  (antes o literal 10, 11 e 7; agora 15, 16 e 10).
- `tools/check_t5.gd` e `tools/check_t6.gd`: a recarga base esperada da Brasa passa de 0,52 para a constante `EMBER_CD`
  0,364 (0,52 × 0,7).
- `tools/check_wisp.gd`: o dano base esperado da Brasa passa de 18 para a constante `EMBER_DMG` 32,4.

## 6. Resultado do bot (soma de abates, sementes 1 a 4)

| Pokémon | Tipo | Antes | Depois |
|---|---|---|---|
| Charmander (4) | Fogo | 561 | 1041 |
| Vulpix (37) | Fogo | 775 | 840 |
| Cyndaquil (155) | Fogo | 561 | 1041 |
| Growlithe (58) | Fogo | 665 | 807 |
| **Média Fogo** | | **640** | **932** |
| Gastly (92) | Fantasma/Veneno | 523 | 791 |
| Shuppet (353) | Fantasma | 922 | 946 |
| Duskull (355) | Fantasma | 651 | 828 |
| Yamask (562) | Fantasma | 789 | 1084 |
| **Média Fantasma** | | **721** | **912** |

Controles (iguais antes e depois, prova de que só Fogo e Fantasma mudaram): Squirtle (7) 1004, Caterpie (10) 1064, Marowak
(105) 870. Charmander e Cyndaquil dão o mesmo número porque jogam com os mesmos golpes e quase os mesmos números.

Os números de Fogo vêm da rodada com os dados finais de Fogo (recarga ×0,7) e os de Fantasma e controles da rodada completa
com Fantasma final; os arquivos de dados dos dois são idênticos aos de agora nas chaves de cada tipo.

## 7. Estresse determinístico (`stress_horde`, `--fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, 2 rodadas, 1000 inimigos)

- 0 `SCRIPT ERROR` em todas; abates e nós **iguais entre as duas rodadas** em todos os casos (determinismo confirmado).
- `ref` (`--fire=0`): 0 abates, 507 nós, quadro médio 5,0 → 5,0 ms (igual a antes e depois).
- Abates e nós, antes → depois (a partida diverge porque os golpes ficam mais fortes, então não é custo de sistema):
  Lança-chamas + Giro de Fogo 8245 → 5852 abates, 1356 → 1191 nós, 10,4 → 10,3 ms; Brasa + Erupção 7646 → 2440, 1460 → 1760,
  10,5 → 9,3 ms; Bola Sombria + Feitiço 49 → 5409, 595 → 1065, 5,7 → 8,5 ms; Últimas Honras + Lambida 7801 → 5910,
  1358 → 1191, 10,1 → 10,0 ms. Só números mudaram (nenhum código); as diferenças vêm de a partida divergir, não de
  custo por quadro, e o teste não serve para julgar o balanço por golpe.

## 8. Suíte

Suíte inteira (142 checks, comando do projeto com `--fixed-fps 60` nos de Raiz t2–5, Lutador t2–6 e Pedra t2–6):
**0 falhas** na rodada final, sem `SCRIPT ERROR`, e `save.json` **igual** ao de antes (`cmp`). Na primeira rodada falharam
5 checks que comparavam com literais antigos (`check_horde`, `check_infest_t1`, `check_t5`, `check_t6`, `check_wisp`),
corrigidos como na seção 5.

## 9. Limites honestos

- O bot é ruidoso (uma semente de ~10 a ~450 abates; só a soma de 4 sementes com um Pokémon por vez). Vulpix (840) e
  Growlithe (807) ficaram perto do piso de 800 e Yamask (1084) e Charmander (1041) acima de 1000; Fogo ficou em 932 e Fantasma em 912
  (alvo 900–1000). Apertar mais só com dados exigiria cortar um Pokémon às custas de outro.
- As escolhas entre variantes (1,8/0,7 contra 1,8/0,8 ou 2,0/0,8) diferem por menos que o ruído; ficou a de melhor média.
- Só medidos 8 Pokémon (4 Fogo, 4 Fantasma, Gastly é Fantasma/Veneno); duplos como Charizard (Fogo/Voador) herdam os
  mesmos números de golpe mas não foram medidos.
- Só o modo fácil e o bot que escolhe sempre a primeira carta foram medidos; modos mais difíceis e jogo humano não.
- Visual e som não foram conferidos (nada visual mudou). `docs/ataques-mapa.md` não foi alterado.
