# Plano: altares de poder, fontes de cura e armadilhas do mapa

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono aprovou: "Aprovo")
- Pedido original (dono): "Vamos seguir com altares, fontes e armadilhas".

## 1. Resultado visível ao jogador

- O mapa ganha três peças raras, espalhadas fora do claro inicial:
  - **Altar de poder** (4 cores, **sólido**: o Pokémon não o atravessa, os tiros batem nele e a horda o contorna): encostar dá um poder de 25 s (Fúria ×2 de dano, Raio +45% de velocidade, Ímã ×4 de alcance, Pressa −40% de recarga) e o altar se apaga. A HUD mostra o nome do poder com a contagem, e um aro da cor do poder pulsa sob os pés do Pokémon.
  - **Fonte** (chão plano): cura 14% da vida máxima por segundo enquanto o Pokémon está em cima; esgota e recarrega sozinha em 45 s.
  - **Armadilha** (chão plano, 3 tipos): estoura quando o Pokémon pisa ou quando um inimigo terrestre passa por cima, e afeta tudo num raio de 74 px, inimigos **e o próprio jogador**: veneno (roxa), pegajosa (verde, deixa lento) ou explosiva (laranja, dano alto e tremor de câmera).
- O **baú com cadeado** (da fatia anterior) também passa a ser sólido, como no web, e deixa de bloquear quando abre.
- O radar do Mapa do tesouro (já feito) não muda: baús e inimigos continuam sendo o que ele mostra.

## 2. Fora de escopo

- Tornar o baú pequeno e as pedras sólidos (só altar e baú com cadeado nesta fatia).
- Cooperativo (os altares e fontes "de cada um" do web).
- `Progress.event('chest')` e missões do diário (fatia própria).
- Marcar altares/fontes/armadilhas no radar (o web não marca; fica como está).
- Som novo: reaproveitar os sons existentes do port; o que não existir fica mudo e é registrado.

## 3. Contexto: web (fonte) e port

| Regra | Número real | Arquivo web |
| --- | --- | --- |
| Sorteio por tile | só em tile aberto (3×3 de chão), a mais de 12 tiles do início: `hs = H(tx,ty,seed+909)`; `hs<0,0004` altar, `<0,0008` fonte, `<0,0011` baú com cadeado, senão armadilha até `trapHi`; tipo/cor = `floor(H(tx,ty,seed+910) × 4)` para altar e `× 3` para o resto | `world/world.js:397–403` |
| `trapHi` | 0,0055 nos biomas de índice múltiplo de 3 (e que não são arena), 0,0032 nos outros | `world.js:398` |
| Raio de cada peça | altar 9 (sólido), fonte 22 (plana), baú cadeado 14 (sólido), armadilha 9 (plana) | `world.js:431–437` |
| Altar | toca se `d² < max(30, r + r_jogador + 14)²`, uma vez (`used`); poder dura 25 s; novo poder troca o antigo | `interact.js:34–40, 85–93` |
| Poderes | Fúria `atkMul ×2`; Raio `spdMul ×1,45`; Ímã `magnet ×4`; Pressa `cdMul ×0,6` | `interact.js:20–25` |
| Fonte | distância ≤ 26 px do ponto `y−8`; cura `maxHp × 0,14/s`; `charge` gasta 0,09/s e recarrega `1/45` por s; some o efeito com `charge ≤ 0,02` (aviso "secou") | `interact.js:55–76` |
| Armadilha: gatilho | jogador a menos de 13 px do ponto `y−8`, ou inimigo **terrestre** a menos de 3 px | `interact.js:48–51` |
| Armadilha: efeito | raio 74. Veneno: 5 pilhas de veneno + `14 + 3·nível` de dano. Pegajosa: lentidão 0,65 por 4,5 s + 4 de dano. Explosiva: `90 + 18·nível` com empurrão 220. Jogador dentro de 0,7·74 px: veneno 10% da vida máx.; pegajosa lento ×0,5 por 3,5 s; explosiva 20% da vida máx.; ignora a invulnerabilidade | `interact.js:96–130` |
| Poder na HUD | texto `NOME 25s` com a cor do poder | `ui/hud.js:768–778` |
| Aro do poder | elipse sob os pés, alfa 0,35 ± 0,15, traço 3 | `entities/player.js:822–829` |

Port (o que já existe):
- `WorldGen.chest_spots`, `ChestField.spawn`, `chest.gd` (nó em `group "chest"`), `PmdHash.unit` (mesmo hash do web). O baú com cadeado já usa `hs ∈ [0,0008; 0,0011)`, então os três sorteios novos entram na mesma faixa de `seed+909` sem mexer nele.
- O jogador tem `atk_mul`, `spd_mul`, `cd_mul`, `magnet`, `hurt()` e `_hurt_cd`; `Combat.each_in_circle`, `poison`, `slow`, `hurt`, `displace` já existem; `Combat.nearest_ref` etc. já ignoram o grupo `prop`.
- A horde não tem inimigo voador (só chão), então "terrestre" vale para todos os inimigos de massa e para os nós de chefe sem `hovers`.

Bloqueio (decisão do dono: "Quero que bloqueie"). Web: `collide` empurra o corpo para fora do círculo `r + p.r` do prop sólido (altar r 9, baú com cadeado r 14), `projectileBlock` faz o tiro parar nele e `isFree` o recusa (`world.js:502–512, 573–612, 615–623`). Port, hoje: o mapa só conhece muro, lago e árvore, todos do grid baixado de `walk_grid.bin`:
- Corpo do jogador e dos aliados: `ClearingMap.push_out` (caixa do tile para muro; círculo `r + TREE_R` para tronco).
- Tiros: `shot_grid` (montado uma vez no `ClearingMap`, copiado pelo `ShotSystem`; os tiros inimigos e as áreas chamam `shot_block`/`solid`).
- Horde: só o `FlowField._open` (por tile); o inimigo de massa não faz colisão de corpo.
Plano do bloqueio: o `ClearingMap` ganha uma lista pequena de **obstáculos circulares** (posição + raio, no máximo algumas dezenas). Altar e baú com cadeado se registram ao nascer, e o baú sai da lista ao abrir. A lista é lida em quatro lugares: `push_out` (varre só os obstáculos perto do corpo), `solid`, o `shot_grid` (as células cobertas pelo círculo viram bloqueio; ao abrir o baú elas são limpas e o `ShotSystem` relê a grade por um contador de versão) e `FlowField._blocked` (o tile do obstáculo fica fechado; o campo já é refeito a cada 0,35 s). Quem flutua (`hovers`) passa por cima, como passa por árvore. Os 3×3 de chão ao redor garantem que o obstáculo nunca fecha um corredor de 1 tile. Baú pequeno e pedras continuam não sólidos (decisão da fatia de baús).

Desvios previstos (a confirmar com o dono, seção 6):
1. **Poder = multiplicadores à parte**, não mutação de `atk_mul`/`spd_mul`/`cd_mul`/`magnet`, porque `rebuild_stats` recalcula esses campos e apagaria o poder. O poder entra nos pontos de leitura (`atk_total`, `speed_now`, o cooldown e o ímã).
2. **Lentidão do jogador** nova (`slow_t`, ×0,5): o port só tem `tire_t` (−15%) e `drag_factor` de Buffs, nenhum com esse valor.

## 4. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| P1 | Dados e sorteio: `WorldGen.special_spots(trap_hi)` com o mesmo sorteio do web (altar/fonte/armadilha, `seed+909` e `seed+910`), contagem por tipo; constantes em `data/world_specials.json` (raios, tempos, danos, cores) | `check_specials_p1` (contagens, mesmas posições a cada chamada, nada a menos de 12 tiles do início, nada em árvore) |
| P2 | Lógica: obstáculos circulares no `ClearingMap` (registro, `push_out`, `solid`, `shot_grid` com versão, `FlowField._blocked`) usados pelo altar e pelo baú com cadeado; `special_field.gd` (nó por peça; poucas dezenas por run), `altar.gd`, `spring.gd`, `trap.gd`; `Player`: `power` (id, tempo, cor) + multiplicadores lidos em `atk_total/speed_now/cd/magnet`, `slow_t`; armadilha varre `Combat.each_in_circle(…, 3, props=false)` só para as ainda armadas, com a lista pré-alocada | `check_specials_p2` |
| P2b | Medir o bloqueio sozinho (antes de ligar a armadilha): estresse com os obstáculos presentes | `check_specials_block` (corpo não entra, tiro para, flow field contorna, baú aberto libera) |
| P3 | Visual (subagente Opus 5.5, esforço médio): arte dos 4 altares (aceso/apagado), fonte (cheia/seca, brilho), 3 armadilhas (plana, discreta), efeito de estouro de cada uma com o poder do Godot (shader/partículas, sem copiar o desenho do web), aro do poder, texto da HUD, aviso de "fonte secou" | capturas + `check_specials_ui_p3` |
| P4 | Suíte, estresse, bot, registro | suíte sem falhas, estresse sem mudança de ms |

## 5. Equilíbrio e riscos

- **Risco do bloqueio:** o `shot_grid` e o `FlowField` são compartilhados com a horda e com os tiros (laço quente). A lista de obstáculos só é consultada em `push_out` (1 corpo por vez, dezenas de itens no máximo) e no `_blocked` por tile; o `shot_grid` continua sendo uma leitura de byte. Medir antes e depois no estresse (passo P2b).
- Altares são raros (algumas unidades no mapa de 128×96); um poder de 25 s é pequeno diante de uma run de 15 min, mas **Fúria ×2** é forte: o bot não os pega, então a medição é só de custo.
- A armadilha machuca o jogador de propósito (10% / 20% da vida máx.). Sem invulnerabilidade (como no web); só os 0,55 s de `_hurt_cd` são zerados no estouro.
- Custo: nós de peça única, **sem laço por entidade na horda**. Cada armadilha armada faz uma consulta de raio 3 na grade por tick; o número de armadilhas perto do jogador é pequeno (só varrem as dentro de 720 px, como o web `specialsNear`). Medir no estresse (`--fixed-fps 60`).
- Armadilha explosiva e `hit_circle`: usar `Combat.strike`/`hurt` com o mesmo nome de dano para entrar no medidor (`damage_meter`) sem categoria especial.

## 6. Decisões que preciso do dono

1. Aceita os 2 desvios acima (poder como multiplicador à parte; lentidão nova do jogador)? O bloqueio do altar e do baú com cadeado já está no plano.
2. `trapHi`: o web usa 0,0055 em biomas de índice múltiplo de 3 e 0,0032 nos outros. O port tem um bioma só; uso **0,0032** (mais raro) ou **0,0055** (mais armadilhas)? Proponho 0,0032 e ajusto pelo número real depois da contagem do P1.
3. Armadilhas ferem o jogador como no web, ou prefere que elas só afetem os inimigos? Proponho **como no web** (é o risco do mapa).

## 7. Critérios de aceite

1. As posições dos altares, fontes e armadilhas batem com o sorteio do web (`seed+909`/`seed+910`) e nenhuma fica a menos de 12 tiles do início nem em árvore.
2. Tocar um altar dá o poder certo por 25 s, o altar se apaga, a HUD mostra o nome com a contagem e o poder some no fim; um segundo altar troca o poder; `rebuild_stats` (subir de nível) não apaga o poder.
3. A fonte cura 14%/s da vida máx. só com o Pokémon em cima e abaixo da vida cheia, esgota e recarrega em ~45 s.
4. A armadilha estoura com o jogador (13 px) ou com um inimigo da horda (3 px), uma vez só; aplica veneno/lentidão/dano nos inimigos do raio de 74 px e no jogador conforme a tabela; a explosiva empurra e faz a câmera tremer.
5. Altar e baú com cadeado fechado bloqueiam corpo, tiro (do jogador e inimigo) e flow field; o baú aberto libera os três; quem flutua passa por cima.
6. Sem impacto de ms no estresse e nenhuma mudança no bot (ele não usa as peças); suíte inteira sem falhas.
7. Os efeitos visuais e a HUD ficam legíveis em 1280×720 e em janela estreita.

## 8. Decisões do dono (já dadas)

- Seguir com altares, fontes e armadilhas.

## Registro

### P1 — sorteio e dados (2026-12-08)
- `WorldGen.special_spots()` repete o sorteio do web (`seed+909` para o tipo, `seed+910` para a cor ou o tipo de armadilha; tile de chão com 3×3 de chão, sem árvore, a mais de 12 tiles do início). Com `trap_hi` 0,0032 saem **9 altares, 3 fontes e 23 armadilhas** no mapa de 128×96. `chest_spots` agora pula o tile que uma peça já ocupa (no web o tipo sorteado primeiro vale). Dados em `data/world_specials.json`, lidos uma vez por `scripts/specials.gd`. Check: `tools/check_specials_p1.gd` (SPECIALS_P1_OK).

### P2 — lógica e bloqueio (2026-12-08)
- `scripts/obstacles.gd`: círculos sólidos (altar r 9, baú com cadeado r 14) com um mapa de tiles de um byte para a pergunta comum. Lido em `ClearingMap.push_out` e `solid`, no `shot_grid` (células `SHOT_PROP`, refeitas quando `Obstacles.version` muda; o `ShotSystem` relê a grade por `shot_version`), em `FlowField` (`close_tiles`) e em `WildEnemy.can_step` (a horda e os nós). O baú com cadeado se registra ao nascer e sai ao abrir.
- Peças: `special_field.gd` (chamado pelo `RunDirector`), `altar.gd`, `spring.gd`, `trap.gd` (+ `trap_burst.gd` provisório). O poder do altar é aplicado dentro de `Charmander.rebuild_stats` (`_apply_power`), exatamente a conta do web e sem desvio: subir de nível não o apaga. `slow_t` (×0,5) e `power`/`power_t` novos no jogador. Armadilha: `Combat.each_in_circle(…, props=false)`, veneno/lentidão/dano nos inimigos do raio, empurrão `knock × 0,1 s`, e o jogador a menos de 0,7 × 74 px (zera `_hurt_cd` antes). Gatilho por inimigo só vale para terrestres (horda sem `FLAG_HOVERS`, nós sem `hovers`).
- Desvio: o empurrão da explosiva é um deslocamento de `220 px/s × 0,1 s = 22 px` (o web usa impulso com decaimento); câmera `kick 8`.
- Check: `tools/check_specials_p2.gd` (SPECIALS_P2_OK): peças existem, bloqueio de corpo, tiro, solid e lista, poder (cor certa, multiplicador, sobrevive a `rebuild_stats`, expira), fonte cura e gasta, armadilha de jogador e de inimigo da horda (veneno no vizinho), baú aberto libera. `check_chests_b1/b2` seguem passando.

### P2b — medida do bloqueio (2026-12-08)
- A simulação do estresse é **caótica**: com tudo desligado dá 5852 mortes, 1411 nós e 10,8–11,0 ms, mas só trocar `--count=1000` por 1001 dá 9002 mortes e 1689 nós (11,25 ms), e por 1003, 8279 mortes (11,41 ms). Qualquer peça nova desvia a trajetória (mortes 8683–9354, nós 1694–1750, 11,4–11,8 ms), então **o ms do estresse não isola o custo do bloqueio**; ele só mostra que não há salto fora dessa faixa de ruído (+0,3 a +0,8 ms junto de +300 nós e +50% de mortes).
- Custo isolado por microbenchmark (chamada dinâmica, então é teto): `Obstacles.blocks` 0,30 µs longe e 0,37 µs perto; com 1000 inimigos e um passo por tique, ≈0,3 ms/tique no pior caso, menos com chamada tipada. O `FlowField` e o `shot_grid` só fazem uma passada por refeita (a cada 0,35 s e a cada mudança da lista).
- Os ganchos (can_step, flow field, grade) foram ligados e desligados um a um no estresse: cada um sozinho já desvia a trajetória, e com os quatro desligados a run volta a 5852 mortes e 1420 nós (os 9 altares).

### P3 (visual) — arte, estouros, HUD e aro (2026-12-08)
- **Feito.** Arte em código no traço dos baús (pixel art em `PX = 2`, filtro nearest), luz somada em degraus com pontilhado e volume por shader; nada de nó por partícula (o miúdo é o `FxParticles` em lote).
  - **Altar:** pedestal de pedra velha (capitel com a cuba, coluna com a runa do poder entalhada — chama, raio, ímã, ampulheta —, dois degraus, musgo e rachadura) e um orbe de cristal que flutua tingido da cor. Aceso: orbe, runa e uma poça de luz no chão respiram (shader, fase por posição) e brasas da cor sobem; apagado: pedra e orbe escuros, orbe assentado na cuba, sem luz. Pé no fundo do tile no y-sort do mundo (à frente de quem está acima, atrás de quem está abaixo; a luz do chão fica em z −2).
  - **Fonte:** bacia rasa de pedras em elipse no chão (z −2, o Pokémon pisa em cima) e a água em `spring_water.gdshader`, que recebe a carga: cheia = azul fundo/raso, anéis, faixa de reflexo e cintilas, mais um brilho somado e brasas claras subindo; a carga baixando encolhe e turva a água de forma contínua (redesenha a cada 0,01 de carga); seca (< 0,15) = água baixa, barrenta, sem reflexo nem brilho.
  - **Armadilhas** (z −2, discretas): esporos roxos num tufo escuro, gosma verde, mina escura de espinhos com runa laranja; o glifo respira de leve em luz somada (alfa 0,5), sem redesenho.
  - **Estouros** (`special_burst.gd`, substitui o `trap_burst.gd` provisório, que foi apagado): veneno = nuvem roxa de ruído que incha, sobe e se desfaz em fiapos + bolhas e poeira; pegajosa = poça verde viscosa que se espalha no chão (elipse achatada, brilho molhado) e seca + gotas que respingam; explosiva = clarão, bola de fogo que vira fumaça, onda de choque e marca queimada no chão + faíscas, brasas, lascas e fumaça. Cobrem o raio de 74 px (retângulos de 1,12 × 74). O mesmo nó faz o **clarão do altar tocado** (coluna de luz, anel no chão, clarão e faíscas da cor). Cada estouro é um nó curto que se apaga sozinho (0,9–2,2 s).
  - **Poder:** cápsula `NOME 25s` na cor do poder (`hud_power.gd`, nova peça `Power` no `PIECES` do `slice_hud.gd`), logo abaixo do cartão do parceiro e encostada na borda direita dele: não cobre a barra de vida, fica à direita do radar e do chip do Mar das Chamas e acima dos cartões dos companheiros; runa do altar, contagem, um fio que esvazia, pulo de brilho ao acender e pisca nos últimos 3 s. O "s" vai mais apagado porque na fonte de pixel "24s" se lia "245". **Aro** sob os pés (`power_ring.gd`, filho do jogador, criado pelo altar): elipse com traço de 3 px e contorno escuro, quatro brilhos correndo, abre com clarão e pisca nos últimos 3 s; desliga sozinho e para de processar quando o poder acaba.
  - **Avisos:** "A fonte secou" e "Pegajoso!" passaram para `DamageNumbers.emit_notice` (novo: fonte 15, contorno escuro, centrado, 1,4 s e só some no último terço); antes viviam 0,45 s com sombra fina e mal se liam. Só a chamada de apresentação mudou em `spring.gd` e `trap.gd`.
- **Desvios intencionais:** aro com alfa 0,6 ± 0,2 (web 0,35 ± 0,15), porque a gradação de cor da clareira (CanvasModulate) apagava o aro na grama; estouros com volume e partículas próprios (direção do dono: não copiar o desenho do web).
- **Desempenho:** altar e fonte só animam perto da tela (`SpecialArt.on_screen`, uma checagem a cada 0,25 s); o orbe redesenha só quando o balanço muda de pixel (2 px); fonte só ao mudar 0,01 de carga; armadilha nunca redesenha (o pulso é do shader). Materiais compartilhados (um por modo), texturas feitas uma vez.
- **Arquivos novos:** `scripts/special_art.gd`, `scripts/special_burst.gd`, `scripts/power_ring.gd`, `scripts/hud_power.gd`, `shaders/special_glow.gdshader`, `shaders/spring_water.gdshader`, `shaders/special_burst.gdshader`, `tools/check_specials_ui_p3.gd`, `tools/capture_specials_p3.gd`, `docs/altares-capturas.png`. **Alterados:** `altar.gd`, `spring.gd`, `trap.gd` (só visual: `_draw`, camadas filhas, `_process` de animação, `_burst`, avisos; `_physics_process` e números intactos), `slice_hud.gd` (+ peça `Power`), `damage_numbers.gd` (+ `emit_notice`; `add` devolve o slot), `chest_art.gd` (`_image` → `rows_image`, público, para a arte nova usar o mesmo construtor). **Apagado:** `trap_burst.gd`.
- **Estresse** (`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, `--count=1000 --horde=1 --aim=auto`, RTX 3050 Laptop, 2 rodadas cada):

  | caso | antes do P3 (avg / p95 ms; nós; draws; mortes) | depois do P3 |
  | --- | --- | --- |
  | `--specials=0` | 11,50 e 11,02 / 17,6 e 16,4; 1411; 186; 5852 | 11,41 e 11,40 / 17,6 e 17,2; 1412; 186–187; 5852 |
  | `--specials=1` | 12,23 e 11,85 / 18,0 e 17,6; 1750; 230; 8591 | 12,06 e 12,12 / 17,8 e 17,9; 1794; 237; 8591 |

  As mortes e o nível ficaram **idênticos** antes e depois (a lógica não mudou de trajetória). +1 nó sem peças (a peça `Power` da HUD); +44 nós e +7 draws com as peças (camadas de luz e de água: 2 por altar, 2 por fonte, 1 por armadilha). O ms fica dentro da faixa de ruído já registrada (10,5–11,8 sem peças; diferença entre as duas rodadas do mesmo caso até 0,5 ms); não dá para afirmar custo nem ganho.
- **Checks:** `--import` sem erros novos (só os avisos antigos de UID duplicado); `check_specials_p1` SPECIALS_P1_OK; `check_specials_p2` (`--fixed-fps 60`) SPECIALS_P2_OK; `check_specials_ui_p3` (`--fixed-fps 60`) **SPECIALS_UI_P3_OK** (cada variante de altar e armadilha e a fonte desenham; a fonte cheia, a seca e a carga voltando se redesenham com a carga certa; o altar tocado se redesenha apagado e solta o clarão; HUD `NOME Ns` com a contagem andando; aro liga e desliga e para de processar; cápsula some; os 3 estouros nascem, um de cada tipo, e somem sem nó sobrando). Também passam `check_hud_run`, `check_chests_b1`, `check_chests_b2`, `check_chests_ui_b5`, `check_camp_t6`, `check_root_t5` e `check_pause_menu` (este imprime um erro de `get_node` com caminho absoluto em `pause_page_settings.gd` que não vem desta fatia).
- **Capturas:** `docs/altares-capturas.png` (`tools/capture_specials_p3.gd`, 7 quadros 1280×720): visão geral (4 altares acesos e 1 apagado, fonte cheia e seca, 3 armadilhas), estouros no começo e no meio, toque no altar (coluna, anel, aro, `FÚRIA 25s`), um segundo depois, "Pegajoso!" sobre a poça e "A fonte secou".
- **Não verificado:** janela estreita (as capturas são só 1280×720; a cápsula se ancora no cartão do parceiro, então deve acompanhá-lo, mas não foi olhado); o chip do Mar das Chamas e o radar junto da cápsula ao mesmo tempo (não aparecem nas capturas); possível engasgo na primeira compilação dos shaders novos no GL Compatibility (o primeiro estouro da run) — não medido; leitura em monitores/gamas diferentes; o nome do Ímã está "Imán" em `data/world_specials.json` (fora do contrato desta fatia, não mexido).

### P4 — fechamento (2026-12-08)
- Suíte completa com o novo `tools/run_checks.sh` (paralelo, save isolado): **201 checks, 0 falhas, 134 s**, save real igual (antes eram ~14 min em série). `check_specials_p1/p2/ui_p3` entram na suíte.
- Estresse `ref`, `--fixed-fps 60`, duas execuções: 12,39 e 12,57 ms médio, p99 21,8 ms, 0 erros, 1794 nós, 8591 mortes, nível 30. Está na faixa do ruído caótico medido no P2b (11,2–11,8 ms com tudo ligado, +0,3 a +0,8 ms por causa de mais nós e mortes), um pouco acima; **não** dá para atribuir esse ms ao bloqueio, mas o P3 mediu as mesmas 8591 mortes com 12,06–12,12 ms, então a diferença de 0,3–0,5 ms entre rodadas é ruído da máquina.
- Bot (4 espécies): média **1047** (923/996/1042/1226), contra ~927–970 nas rodadas anteriores. A alta provavelmente vem de o bot passar por altares e fontes por acaso (o plano supôs que ele não usaria as peças); como o ruído do bot já é alto (±10%), fica anotado e não é tratado como regressão nem como ganho medido.
- **Não verificado:** controle físico; janela estreita (capturas só em 1280×720); a chip do poder junto do chip do Mar das Chamas e do radar; o primeiro estouro com os shaders novos (possível engasgo de compilação); o ms isolado do bloqueio (a simulação é caótica); equilíbrio real de Fúria ×2 e das armadilhas em partida longa.
