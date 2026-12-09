# Plano: baús no mapa, Cazatesoros e Mapa do tesouro (radar com inimigos)

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono aprovou: "Aprovo")
- Pedido original (dono): "implementar os baús e mapa. Lembrando que o mapa deve mostrar, também, os inimigos (pontos vermelhos)".

## 1. Resultado visível ao jogador

- O mapa da run passa a ter **baús** espalhados (os mesmos do web: o baú pequeno que se quebra e o **baú com cadeado** que se abre ficando perto).
- Quebrar um baú solta moedas, cura ou ímã e experiência; o baú com cadeado solta mais (moedas, tickets e um nível de experiência).
- Na Tenda do Treinador, **Cazatesoros** (`chest`, +35% de baús por nível) e **Mapa do tesouro** (`map`, radar) passam a valer.
- Com o Mapa do tesouro, aparece um **radar redondo** no canto da tela: terreno, **baús** (ícone) e **inimigos (pontos vermelhos**; chefes maiores), com o jogador no centro e a mira. O alcance cresce com o nível (1800 a 3400 px).

## 2. Fora de escopo

- Os outros objetos interativos do web (altar, fonte, armadilha): só o baú com cadeado entra, por ser o outro baú.
- O item sorteado do baú (8% no pequeno, 50% no grande): o port não tem itens ativos.
- A missão `chest` do diário: o sorteio do diário só bate com o web depois que ela existir; fica para uma fatia à parte (risco de mudar as missões já sorteadas).
- Cooperativo e espectador.

## 3. Contexto: web (fonte) e port

| Regra | Número real | Arquivo web |
| --- | --- | --- |
| Baú pequeno | tile livre (sem muro, líquido ou vizinho bloqueado) com hash `seed+404` em (0,985; 0,992] e hash `seed+606` < 0,07 × `chestMul`; sólido, vida 22, raio 12; fica fora do raio 12 do início só para o cadeado | `world/world.js:401-407`, `PROP` 431 |
| Baú com cadeado | tile livre a mais de 12 tiles do início, `hs` (`seed+909`) em [0,0008; 0,0011); raio 14, vida infinita; abre ficando a ≤ max(46, r+raio do jogador+24) px por 3,5 s (a barra volta a 1,5× se sair) | `world.js:401`, `systems/interact.js:40-45` |
| Loot do baú pequeno | 4 a 7 moedas de valor 3; 50% cura ou 50% ímã; 20 de XP; 8% item | `world.js:673-683` |
| Loot do baú com cadeado | 9 moedas de valor 4; 1 a 3 tickets; 15% de ticket×10; 50% item; XP = um nível (`levelXp`) | `world.js:684-695` |
| Cazatesoros | `chestMul = 1 + 0,35 × nível`; máx. 5; 1500 × 1,8^n | `data/trainer.js` |
| Mapa do tesouro | `mapRange = 1400 + 400 × nível` (0 sem a melhoria); máx. 5; 1600 × 1,8^n | `trainer.js` |
| Radar | círculo de raio `radarRadius(h)` (h < 520: 38–50; senão 64–86); terreno recortado, anel a 50%, ícone de baú 12 px, inimigos em `#ff3b3b` com raio 2,4 (chefe 4), fora do alcance o ponto fica na borda; jogador branco com a mira | `ui/hud.js:343-346, 705-760` |

Port:
- Mundo fechado de 128 × 96 tiles (`world_gen.gd`, `walk_grid.bin`), sem objetos quebráveis; árvores sorteadas por `PmdHash.unit(tx,ty,SEED+404)`; só uma semente (`SEED := 1`).
- Alvos de combate: horda em lote e nós registrados em `Combat` (`register`/`each_in_circle`/`strike`).
- Loot: `wild_enemy.gd` (`drop_item`, `drop_gem`, `drop_extra`) e `pickups.gd` (heal, magnet, ticket, bomb, fichas). **Não há moeda de run**: a moeda do port sai só do pagamento do fim da run (`record_run`).
- HUD: peças em `slice_hud.gd` `PIECES` (a seta de brilhante já é uma).
- Desvio previsto: contagem. No web o mapa é infinito; aqui a mesma regra sobre 12 288 tiles dá poucos baús (cerca de 3 pequenos e 2 com cadeado sem melhoria; cerca de 8 com Cazatesoros no máximo). Fica assim (fiel); ajuste de densidade só se o dono pedir.

## 4. Decisões que preciso do dono

1. **Como o baú pequeno se quebra.** No web, qualquer golpe o quebra. Recomendo o mesmo: o baú vira um alvo de combate (nó registrado em `Combat`) marcado como *inerte*, que os golpes acertam mas que a mira automática, os contadores de inimigos e a Maldição/estados ignoram. Se a auditoria mostrar que isso quebra algo, o plano cai para "abrir ao encostar", sem mexer no `Combat`.
2. **Moedas do baú.** O port não tem moeda de run. Recomendo criar o pickup `coin` (soma numa moeda da run, que entra no pagamento do fim com o multiplicador de moedas), como o web (`pl.coins`). A alternativa é pagar o baú só em XP e cura, sem moedas.

## 5. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| B1 | Dados e posições: `trainer.json` `port` ganha `chest` e `map`; `Perks.chest_mul`, `map_range`; gerador de baús em `world_gen.gd` (regra do web, mesma máscara de tile livre das árvores), lista ordenada e estável | `check_chests_b1` (contagem, nenhum em muro/líquido/árvore, o início livre, mais baús com o nível) |
| B2 | Baú pequeno: nó `chest.gd` registrado como alvo inerte; vida 22; ao quebrar solta o loot (moedas, cura ou ímã, XP) com `Rng.loot`; auditoria do `Combat` (mira, contadores, estados) | `check_chests_b2` |
| B3 | Baú com cadeado: abre ficando perto 3,5 s (barra), loot grande; tickets via `RunConfig` | `check_chests_b3` |
| B4 | Moeda de run (se aprovada): pickup `coin`; soma no pagamento do fim | `check_chests_b4` |
| B5 | Radar: peça de HUD com o terreno do mapa (textura única de 1 px por tile feita uma vez, recortada por shader circular), anel a 50%, baús, inimigos (pontos vermelhos, chefes maiores, da horda e dos nós) e o jogador com a mira; sem a melhoria não existe | `check_radar_b5` + capturas (subagente) |
| B6 | Visual dos baús (subagente): sprites/desenho dos dois baús e do cadeado, partículas de abrir, barra de abertura, ícone da moeda | capturas |
| B7 | Suíte, estresse com radar ligado, bot, registro | suíte sem falhas |

## 6. Equilíbrio e riscos

- Baús dão XP e moedas: o bot não os coleta, então não mede o ganho. O XP do baú com cadeado (um nível) é forte: no web também.
- O radar é o único custo novo por quadro: o desenho dos inimigos lê direto os arrays da horda (sem alocar), com teto de pontos; medir com o estresse (1000 inimigos) ligado.
- Chefes e o início da run: baús nunca nascem no disco do início.
- Mexer no `Combat` é o maior risco (passo B2): a auditoria vem antes de qualquer outra coisa.

## 7. Critérios de aceite

1. A mesma semente dá os mesmos baús; nenhum em muro, líquido ou árvore; nenhum no início.
2. Cazatesoros nível 5 multiplica a chance por 2,75.
3. Um golpe qualquer quebra o baú pequeno em até a vida (22) e ele solta o loot; a mira automática e os contadores de inimigos não o veem.
4. O baú com cadeado abre em 3,5 s ao lado e solta o loot; sair faz a barra voltar.
5. O radar só existe com o Mapa do tesouro; mostra baús e inimigos (vermelho, chefe maior) até o alcance e prende os fora do alcance na borda.
6. Suíte inteira sem falhas; estresse com o radar ligado dentro de +0,5 ms.

## 8. Decisões do dono (já dadas)

- Implementar os baús e o Mapa do tesouro, com os inimigos como pontos vermelhos no mapa.

## 9. Registro

### B5 — Radar do Mapa do tesouro (subagente)

- `scripts/hud_radar.gd` (peça `Radar` em `slice_hud.gd` PIECES, logo depois do cartão do parceiro): só aparece com
  `Upgrades.run_map_range > 0`. Canto de cima à esquerda em (10, 112), abaixo do cartão (10 + 92 + 10); raio
  `radar_radius(h)` do web (h < 520: 38–50; senão 64–86). Os cartões dos companheiros (`hud_allies.gd`) descem para
  `112 + 2·raio + 10` quando o radar existe (em 720 px: y 294; com 2 companheiros terminam em ~500, acima do dock).
- Terreno: uma textura 128 × 96 (1 px por tile: chão, muro com a borda escura, líquido, árvore como ponto escuro, o claro
  do início em terra; cores do `terrain.gdshader`/`tree_painter.gd`) feita uma vez e guardada (estática). O shader
  `shaders/radar_map.gdshader` (GL Compatibility: `texture`, `fwidth`, aritmética) recorta [jogador ± alcance] num círculo,
  com filtro nearest, terreno a 80% e alpha 0,86; fora do mapa vale a cor da borda do muro. Por quadro só mudam dois uniformes.
- Camadas: Map → Marks (anel a 50% rgba(255,210,63,.18) e os baús fechados, ícones 12 px `treasure_chest` e `chest_lock`;
  fora do alcance presos na borda, inset 12) → Dots (MultiMesh, disco branco 16 px escalado e tingido #ff3b3b; raio 2,4,
  chefe/lendário/final 4; horda lida direto de `HordeSystem.pos/flags`, sem alocar; nós dos grupos `enemy`/`boss` de
  uma lista relida só quando a contagem muda ou a cada 0,5 s; só dentro do alcance; teto 1200 pontos; um buffer
  pré-alocado enviado com `multimesh_set_buffer`) → Top (jogador branco raio 3,5, linha da mira de 10 px com o `aim` do
  Charmander, borda rgba(255,210,63,.55)). Camada da HUD (1): a subida de nível (20) e a pausa (55) ficam por cima.
- Tenda: Caça-tesouros e Mapa do tesouro com ícones de pixel próprios (`treasure_chest`: baú de madeira com cintas
  douradas; `treasure_map`: pergaminho com X vermelho e trilha), cores próprias e nomes curtos "BAÚS" e "PX DE RADAR".
  O Mapa mostra o alcance real (`AMOUNT_BASE` 1400 + 400/nível): "AGORA 1800 px" e "1800 PX DE RADAR".
  Com 21 fichas o "Seu bônus" do Treinador aperta (passo 20 px): a letra cai de 20 para 17 e a coluna do valor passa a
  depender da letra (não do ícone), para "+15% BOLA MELHOR" não encostar.
- Checks: `tools/check_chests_ui_b5.gd` (CHESTS_UI_B5_OK, sem `--fixed-fps`). Contagens de fichas 19 → 21 atualizadas em
  `check_upgrades_t1`, `check_upgrades_ui_t2`, `check_cards_ui_c4`, `check_rarity_ui_r4`, `check_trainer_ui_t2` (linhas
  da aba 10 → 11) e os ícones novos em `check_upgrade_text_t1`. Todos passam.
- **Custo** (`stress_horde.tscn -- --count=1000 --horde=1 --cast=1 [--radar=1800]`, `--fixed-fps 60`, sem vsync,
  `__GL_SYNC_TO_VBLANK=0`, 1280×720, RTX 3050 Laptop; 2 rodadas cada, nós 1832 e abates 10271 iguais em todas):

  | Caso | avg (ms) | p95 | proc | draws |
  | --- | --- | --- | --- | --- |
  | sem radar | 12,93 / 12,81 (12,87) | 19,48 / 19,51 | 11,92 / 11,80 | 256 / 257 |
  | radar 1800 px | 13,12 / 13,23 (13,18) | 19,46 / 19,73 | 11,88 / 11,84 | 266 / 266 |

  +0,3 ms de média e +10 draw calls, dentro do +0,5 ms do critério 6. `stress_horde.gd` ganhou `--radar=N`.

### B6 — Visual dos baús (subagente)

- `scripts/chest_art.gd` (`ChestArt`): pixel art por linhas de caracteres, feita uma vez (PX = 2): baú pequeno 16 × 13
  (madeira clara, cintas douradas, lingueta), baú com cadeado 22 × 16 (madeira vermelha, moldura dourada) e o cadeado
  8 × 10 à parte; rachaduras em duas etapas (vida < 2/3 e < 1/3); tampa e corpo recortados na junta; silhuetas brancas.
- `chest.gd` `_draw`: sombra elíptica no pé, golpe = clarão branco + amassado a partir do pé e tremor de lado (0,12 s) e
  3 lascas (`FxParticles.DEBRIS`) por golpe novo; estrelinha que passa pela cinta a cada 2,6 s (fase pelo tile, só
  redesenha enquanto passa); no baú com cadeado: o cadeado treme e a junta vaza luz conforme `open_t`, a barra é um arco
  dourado sobre o baú (anel escuro, enche de cima no sentido do relógio) e o aviso "fique perto" (letra 9, contorno) a
  até 150 px, sumindo nos últimos 40. Longe e parado, o baú com cadeado não redesenha mais a cada tique.
- Estouro (`scripts/chest_burst.gd`, nó curto por baú aberto, 0,8 s, no y-sort do mundo): clarão, dois anéis dourados,
  tampa que salta girando e quica; tábuas no pequeno; no com cadeado, o cadeado pula, o corpo aberto some com raios de
  luz. Mais faíscas douradas, lascas e poeira em `FxParticles` e `CameraFollow.kick_in` (3 px pequeno, 5 px com cadeado).
- Moeda (`pickups.gd`): elipse que estreita (largura max(0,25, |cos(t·0,9)|), t = 4·s), quique |sin(t·0,8)|·3, miolo
  #b8860b, sombra no chão, fase própria por moeda e um brilho em cruz quando a face fica de frente. Desvio: o halo é
  dourado claro em dois discos, em vez do #b8860b a 30% do web (escuro demais no chão de terra).
- Capturas: `docs/baus-capturas.png` (`tools/capture_chests_b6.gd`, 2 quadros 1280 × 720): baú pequeno inteiro e um
  rachado, o com cadeado com a barra em 60% e o aviso, moedas, horda e o radar com baús e dezenas de pontos; o mesmo
  instante logo depois de o baú pequeno estourar.

### B1–B4 — lógica (2026-12-08)

- `WorldGen.chest_spots(chest_mul)` sorteia os pontos com o hash do web (1 baú pequeno + 2 grandes de base; 13 no Cazatesoros 5); `chest.gd` (nó, baú pequeno entra no `Combat` no grupo `prop`, baú grande abre em 3,5 s); `chest_field.gd` instancia na clareira; moedas viram o pickup `coin` (`record_run` soma `pickup × coin_mul`). `Combat._prop` faz seletores e `nearest_ref` ignorarem baús. Checks: `check_chests_b1`, `check_chests_b2`.

### B7 — fechamento (2026-12-08)

- Instinto múltiplo saiu da aba Treinador a pedido do dono (ver plano `melhorias-treinador`): aba com 20 fichas.
- Suíte completa: 198 checks, 0 falhas, save igual (inclui `check_shiny_s7`, que o subagente via falhar; passou na suíte com `--fixed-fps 60`).
- Estresse `ref`, `--fixed-fps 60`, duas execuções: 10,45 e 10,83 ms médio, p99 18,9–20,0 ms, 0 erros, 5852 mortes, nível 27, 1411 nós (antes ~10,5–10,8 ms e 1403 nós; +8 nós = baús e radar).
- Bot (4 espécies): média 927 (775/905/1136/892), igual à de antes; o bot não compra estas melhorias.
- **Não verificado:** sensação em jogo, controle físico, janelas abaixo de 520 px de altura (layout só por fórmula), custo do radar com a medição final do subagente, `check_pause_menu` com erro de caminho em `pause_page_settings.gd` (anterior a esta fatia).
