# Plano: uma partida completa no Apokelypse2

- Data: 2026-11-28
- Pedido original: Analisar o código do jogo antigo e mapear cada mecânica de uma partida completa (combate, subida de nível, escolha de status/habilidade depois do nível, progressão, vitória/derrota e o resto que uma run precisa). Depois produzir um plano em fases, com tasks concretas, para o jogo atual (apokelypse-2), cobrindo tudo o que é preciso para executar uma partida do começo ao fim, inclusive level up e escolhas de melhoria. Voltar com a divisão em fases e a lista de tasks, ordenada por dependência.
- Resultado visível ao jogador: uma run Fácil solo com o Charmander, do primeiro segundo até a vitória ou a derrota. O jogador mata selvagens, coleta experiência, sobe de nível, escolhe uma de três cartas (golpe novo, melhoria de golpe ou status), evolui de espécie no nível certo, aguenta os chefes de minuto e, aos 15:00, derrota o Mewtwo. Se a vida chega a zero, a run acaba. Não há revive no meio do mapa.
- Fora de escopo: ver a seção 3. Resumo: nada de conta, loja, gacha, cooperativo, ranking, outras regiões, outros tipos de golpe, fenda, Sentencia, aliados, mega, vitaminas, itens segurados, tickets e moedas.

## 1. Contexto atual (como está hoje)

### Jogo web (a partida de verdade)

A run vive em `js/game.js` → `G.Game`. `startRun` (por volta da linha 111) zera o mundo, cria o jogador, dá o golpe inicial e põe `state = 'playing'`. `update` (por volta da linha 1188) avança o relógio, o jogador, o spawn, os inimigos, o combate, os pickups e, no fim, `maybeLevelUp`. Estados que param a escolha: `playing`, `levelup`, `evolve`, `choice` (item), `paused`, `over`.

O que o jogador sente numa run solo Fácil, na ordem em que o código liga:

1. **Dificuldade.** `js/data/tiers.js`, id 0, chave `easy`. Relógio do chefe final `finaleAt = 15 * 60`. Jogador: velocidade ×1,20, dano ×1,15, XP ×1,25. Selvagens ×0,85 de velocidade (`Tiers.enemySpdMul`). O chefe final no Fácil usa `DIFF[0]` em `js/systems/region-boss.js`: vida ×0,75, dano ×0,80, velocidade ×0,88, recarga dos tiros ×1,20. Sem Sentencia (`judge: false`). Sem limite que dê vitória só por tempo (`cap: 0`).
2. **Personagem.** Dex 4, Charmander, fogo puro. Vida de jogo 88, velocidade 105 (`js/data/pokedex.js`). Golpe inicial `ember` (`js/data/moves.js` → `startFor`, tipo fire). Habilidade `blaze` (`js/data/abilities.js`, linha do dex 4; efeito em `js/data/ability-fx.js`: +35% de dano de fogo com vida abaixo de 1/3). Dois golpes de dano no máximo (`player.js`: `maxDmg = 2`), dois buffs (`maxBuf = 2`), três status diferentes (`maxStat = 3`). Esta partida não usa buff.
3. **Combate do jogador.** Os golpes equipados disparam sozinhos no `G.Combat.tick`. Dano passa por `Player.atkFor`: ataque × encaixe físico/especial × STAB ×1,2 se o Pokémon é de um tipo só e o golpe é desse tipo (`Player.MONO_K`). Charmander e Charmeleon são fogo puro (STAB). Charizard é fogo/voador (sem STAB). Recarga usa `cdMul`. Área usa `radiusMul`. Projéteis extras usam `countAdd`.
4. **Selvagens.** `js/systems/spawner.js` solta a horda. Ao morrer, `js/entities/enemy.js` chama `G.Pickups.dropXp`. XP do tramo 0: `Math.round(3.5) = 4` (`js/data/enemies.js`, `TIERS[0].xp`). Papéis extras (curandeiro, escudo, invocador, corredor, bomba) e golpes próprios de cada espécie existem no web e **não** entram neste plano.
5. **Chefes de minuto.** `BOSS_SLOTS` em `js/data/enemies.js`: aos 240 s, 360 s, 540 s, 720 s e 900 s. Vida/dano/XP: 1400/34/220, 3200/42/420, 5600/48/680, 9000/56/1000, 16000/68/1800. Enquanto um chefe desses está vivo, as ondas caem. O de 900 s coincide com o chefe final; no Godot o de 900 s não nasce.
6. **Chefe final.** `js/systems/region-boss.js` → `update`: quando `time >= finaleAt` (900 s) chama `start`. Kanto é o Mewtwo, dex 150 (`js/data/regions.js`). `spawnBoss`: vida `max(35 * 900 * 0,75, DPS * 22)`, velocidade 96, dano de contato 18, tiro 14 a cada 2,2 s, alcance 260. No Fácil esses números ainda multiplicam pelo `DIFF[0]`. Vida mínima no Fácil, um jogador, sem amostra de DPS: `35 * 900 * 0,75 = 23625`. Ao morrer, `onDead` arma a vitória e 1,05 s depois `G.Game.win` → `winRun` → `endRun(false)`.
7. **Morte.** `Player.hurt`: vida 0, `dead = true`. Em `game.js`, solo, `deathT > 1,3` chama `endRun(true)`. Não revive no mapa. O Godot hoje revive em `(0, 0)` depois de 1,6 s (`scripts/charmander.gd`). Isso sai.
8. **XP e nível.** `Player.xpFor(level) = floor((8 + level * 6 + level^1,75 * 1,6) * 4)`. Nível 1 pede 62. `gainXp` pode subir vários níveis de uma vez e devolve a quantidade. `pendingLevels` guarda a fila. `maybeLevelUp` só abre carta com `state == 'playing'` e o jogador vivo. A tela para o jogo.
9. **Três cartas.** `js/systems/levelup.js` → `offer`. Tipos: `new` (golpe novo), `up` (próximo degrau do golpe), `stat` (melhoria da run), `evo` (golpe no nível máximo cuja condição já foi pega; peso 40 e entra sempre). Três cartas distintas, sorteio por peso. Teclas 1, 2 e 3 escolhem (`game.js` `handleKeys`). Sem reroll e sem veto nesta partida (isso é perk de conta, `js/data/trainer.js`).
10. **Status da carta.** Os que esta run usa, com o efeito de `LevelUp.STATS`:
    - `hp` Vigor: +20 de vida máxima e recupera 20. Sem teto de pilhas, mas ocupa um dos 3 tipos de status.
    - `atk` Potência: `atkMul *= 1,10`, máximo 40 pilhas.
    - `spd` Corrida: `spdMul *= 1,07`, máximo 8.
    - `cd` Reflexos: `cdMul *= 0,92`, máximo 10.
    - `def` Couraça: `dmgReduce += 0,06`, teto 0,70, máximo 12.
    - `rgn` Síntese: `regenFlat += 0,9` por segundo.
    - `mag` Ímã: `magnet *= 1,30`, base 78, máximo 6.
    - `xp` Aprendizado: `xpMul *= 1,12`, máximo 8.
    - `heal` Fruta: cura 45% agora. Não ocupa vaga.
    - `area` Extensão: `radiusMul *= 1,12`, máximo 8. Só se houver golpe com tag `area` (jato ou órbita).
    - `shots` Saraivada: `countAdd += 1`, máximo 2. Só se houver golpe `projectile` (Ascuas).
    - `syn_orbit` Órbita extra: `orbitAdd += 1`, máximo 2. Só se houver Giro de Fogo.
11. **Degraus dos três golpes.** `maxLvl = ups.length + 1` = 5. Escada em `js/data/moves.js`:
    - Ascuas (`ladder: 'ember'`): +1 projétil; +45% dano; −25% recarga; +1 projétil e `grow` 0,75.
    - Lança-chamas (`ladder: 'flame'`): +40% dano; alcance ×1,30 e espessura ×1,15; recarga ×0,80; duração ×1,35 e dano ×1,30.
    - Giro de Fogo (kind `orbit`, sem ladder próprio): +1 orbe; +55% dano; raio ×1,25 e velocidade ×1,35; +1 orbe e +55% dano.
    - Multiplicador de dano/recarga/raio é o `m` do degrau (`applyMods`). `count` soma. `cd` multiplica (0,75 = −25%).
12. **Evolução do golpe.** No nível 5, se o status pedido já foi pego alguma vez (`evoInfo`):
    - Ascuas pede Potência (`atk`): dano ×1,4, tamanho ×1,2, e uma explosão no impacto (no web, estrela de 5 braços, raio 64).
    - Lança-chamas pede Reflexos (`cd`): dano ×1,2, recarga ×0,74, e o jato não apaga enquanto houver inimigo na mira, com calor até ×2,5.
    - Giro de Fogo pede Órbita extra (`syn_orbit`): dano ×1,5, raio ×1,15, anel contínuo.
13. **Evolução da espécie.** `js/data/evo.js`: Charmander (4) → Charmeleon (5) no nível 16; Charmeleon → Charizard (6) no nível 36. `pending` é verdadeiro quando `level >= at` e `evoDone[at]` ainda não foi marcado. `maybeLevelUp` evolui a espécie **antes** da carta. Stats de jogo: Charmeleon vida 96, velocidade 112; Charizard vida 105, velocidade 120, tipos fogo e voador.
14. **Pickups.** `js/entities/pickup.js`. XP voa até o jogador dentro do raio `magnet` (78). Cura solta em 1,2% das mortes e cura 30% da vida. Ímã em seguida até 2,0% e puxa todos os orbes. Bomba até 2,6%: 60 + nível × 14 em quem está na tela. Moeda, ticket, item segurado e ativo existem e ficam de fora.
15. **Pausa.** Escape ou P (`game.js` `handleKeys`). O relógio não anda.
16. **Fim.** `endRun` abre o resumo (`G.RunUI.showOver`): vitória ou derrota, tempo, nível, abates. Conta, ranking e desbloqueio da próxima dificuldade ficam de fora.

### Godot hoje (`/home/gustavo/godot-projects/apokelypse-2`)

Cena `scenes/slice_clearing.tscn`, nó raiz `SliceClearing` (grupo `world`). Já existe e **não se recria**:

- `scripts/charmander.gd`: anda a 126 (105 × 1,20), vida 88, mira mouse ou inimigo mais próximo (tecla Q), três golpes sempre ligados (teclas 1, 2, 3), revive em `(0, 0)` após 1,6 s. Iframe de contato 0,55 s.
- `scripts/ember_shot.gd`, `scripts/flame_cone.gd`, `scripts/fire_spin.gd`, `scripts/fire_vfx.gd`: dano com `EASY_DAMAGE_MUL = 1,15`. Ascuas 18 × (1 + 0,5 × distância/320). Lança-chamas 6 a cada 0,085 s por 0,46 s, comprimento 116,6. Giro: raio 62, 3 pontos, 18 de dano, rehit 0,34 s.
- `scripts/wild_enemy.gd` + `scripts/easy_phase.gd`: horda contínua, teto 96, XP de espécie não existe, morte não solta orbe. Cinco espécies em `data/wild_easy.json`.
- `scripts/flow_field.gd` + `data/walk_grid.bin`: desvio em volta de muro, água e árvore. Não recalcular o ruído.
- `scripts/clearing_map.gd`, `scripts/world_gen.gd`, `scripts/camera_follow.gd`: mapa e câmera no Charmander.
- `scripts/training_dummy.gd`: alvo parado, grupo `target`. Não é alvo da mira automática e não dá XP.
- `scripts/slice_hud.gd`: título e linha de ajuda.
- `scripts/pmd_sprite.gd`: folha do dex 4 fixa; `use_mon(dex, idle, walk)` para os outros.

Unidade de mundo = pixel do canvas web. Não mudar zoom, semente do mapa, teto de 96, nem o caminho.

## 2. Objetivo da mudança

Uma run Fácil solo, jogável do início ao fim, com estes números fixos:

- Relógio começa em 0. Chefe final aos **900 s**. Chefes de minuto aos **240, 360, 540 e 720 s**. Não há chefe de minuto aos 900 s.
- XP do selvagem comum: **4**. Fácil multiplica por **1,25** na hora de ganhar (vira 5). Aprendizado e o ímã entram depois, em cima disso.
- Curva: `xp_for(level) = int(floor((8.0 + float(level) * 6.0 + pow(float(level), 1.75) * 1.6) * 4.0))`. Nível começa em 1, XP em 0, próximo custo 62.
- Sobe de nível: o mundo para. Saem 3 cartas. Teclas 1, 2, 3 ou clique. Se subiu dois níveis de uma vez, a segunda carta abre depois da primeira, ainda com o mundo parado.
- Começa só com **Ascuas**. Lança-chamas e Giro de Fogo entram por carta. No máximo **2** golpes de dano. Terceiro golpe pede troca.
- No máximo **3** tipos de status ao mesmo tempo. A fruta não ocupa vaga. Pilhas respeitam o `max` da seção 1.
- Nível 16: vira Charmeleon antes da carta. Nível 36: vira Charizard antes da carta. Uma vez cada.
- Vida 0: 1,3 s de queda e tela de derrota. Sem teleport para a origem.
- Mewtwo morto: 1,05 s e tela de vitória.
- Pausa: Escape ou P. Não abre em cima da carta de nível.
- Habilidade Mar das Chamas: golpe de fogo ×1,35 enquanto `hp < max_hp / 3`.
- STAB ×1,2 só enquanto o Pokémon tem um único tipo (Charmander e Charmeleon). Charizard não.
- Dano final do golpe = dano já modificado pelo nível e pela evolução × 1,15 (Fácil) × `atk_mul` × STAB × Mar das Chamas.
- Textos novos nascem em português do Brasil, frase inteira, nos scripts Godot. Não há chave espanhola.

## 3. O que não se deve fazer

- Não editar o jogo web (`/home/gustavo/Work/personal/apokelypse`): nem `js/`, nem `index.html`, nem changelog, nem `lang-pt.js`, nem Discord.
- Não colocar texto de jogador em espanhol no Godot.
- Não recriar a cena, o mapa, o caminho, a câmera, os cinco selvagens, o alvo de treino nem os três visuais de fogo.
- Não recalcular ruído do terreno. `terrain` e `is_tree` continuam lendo `data/walk_grid.bin`.
- Não subir o teto de 96. Chefe de minuto e Mewtwo não entram na conta dos 96.
- Não revive no `(0, 0)`.
- Não manter as teclas 1, 2 e 3 como liga/desliga de golpe. Durante a carta elas escolhem. Fora da carta não fazem nada. Q continua trocando a mira.
- Não portar os 18 tipos, a fenda, a Sentencia, aliados, mega, vitaminas, itens segurados, ativos, clima, invasão, evento semanal, cooperativo, gacha, loja, ranking, tickets, moedas, reroll, veto, papéis de curandeiro/escudo/invocador.
- Não copiar o kit de milhares de linhas do Mewtwo (`LabFX`, clones, portões em 70% e 35%). O chefe final é um corpo com vida, contato e um tiro telegrafado.
- Não inventar queimadura contínua, veneno, nem a estrela de cinco braços desenhada. A evolução da Ascuas usa uma explosão redonda de raio 64.
- Não mudar GL Compatibility, viewport, filtro nearest, nem a velocidade base 126 do Charmander antes dos status.
- Não fazer deploy, commit nem export.
- Não apagar o alvo de treino. Ele continua sem XP e fora da mira automática.
- Não usar `class_name` novo como única forma de chamar script. Quem chama no carregamento usa `preload`.
- Não deixar `:=` em valor sem tipo. Godot 4.7 recusa. Tipar (`var x: InputEventKey = ...`).
- Não escrever lixo no fim da linha (`:ds`, letras soltas). Isso já quebrou `charmander.gd`.

## 4. Arquivos que serão tocados

| Arquivo | Por quê | Task |
|---------|---------|------|
| `scripts/run_director.gd` | Relógio, estado, pausa, fila de nível, fim | T1 T10 |
| `scripts/xp_gem.gd` | Orbe de XP | T2 |
| `scripts/pickups.gd` | Cura, ímã, bomba | T9 |
| `scripts/move_bag.gd` | Golpes equipados, degraus, evolução de golpe | T3 T6 T7 |
| `data/fire_moves.json` | Números base, escadas e evolução dos 3 golpes | T3 |
| `scripts/level_offer.gd` | Sorteio das 3 cartas | T4 T7 T8 |
| `scripts/level_ui.gd` | Painel das cartas | T4 T8 |
| `scripts/charmander.gd` | Vida, status, STAB, habilidade, espécie, morte | T3 T5 T10 T13 T15 |
| `scripts/ember_shot.gd` | Dano, contagem, tamanho, explosão evoluída | T6 T7 |
| `scripts/flame_cone.gd` | Dano, alcance, duração, jato evoluído | T6 T7 |
| `scripts/fire_spin.gd` | Dano, orbes, raio, anel evoluído | T6 T7 |
| `scripts/fire_vfx.gd` | Um único multiplicador de dano lido do jogador | T5 |
| `scripts/wild_enemy.gd` | Solta XP; modo chefe | T2 T11 |
| `scripts/easy_phase.gd` | Para o spawn no Mewtwo; não conta chefes no teto | T11 T12 |
| `scripts/milestone_boss.gd` | Chefe de minuto | T11 |
| `scripts/mewtwo_boss.gd` | Chefe final | T12 |
| `scripts/boss_shot.gd` | Tiro do chefe | T11 T12 |
| `scripts/run_end_ui.gd` | Vitória e derrota | T10 |
| `scripts/slice_hud.gd` | Relógio, nível, barra de XP, golpes | T14 |
| `scripts/pmd_sprite.gd` | Troca de espécie sem quebrar o dex 4 | T15 |
| `scenes/slice_clearing.tscn` | Liga os nós novos | T1 em diante |
| `assets/pokemon/5/`, `6/`, `150/` | Folhas copiadas, sem desenhar por cima | T15 T12 |

Arquivos que **não** tocar: `scripts/flow_field.gd`, `scripts/world_gen.gd`, `scripts/clearing_map.gd`, `scripts/camera_follow.gd`, `scripts/pmd_hash.gd`, `data/walk_grid.bin`, `scripts/training_dummy.gd`, qualquer coisa no repositório web.

## 5. Tasks (ordem de implementação)

Fases, na ordem em que uma destrava a outra:

1. Fase A — Relógio e estados: T1
2. Fase B — Experiência e nível: T2, T14
3. Fase C — Golpes equipados e cartas: T3, T4, T5, T6, T8
4. Fase D — Evolução do golpe e da espécie: T7, T15
5. Fase E — Drops, habilidade, morte: T9, T13, T10
6. Fase F — Chefes e vitória: T11, T12

Nada em paralelo. `charmander.gd` e a cena aparecem em várias tasks; a task seguinte lê o arquivo já mudado.

### Task T1 — Relógio, pausa e estados

- **Dependências:** nenhuma
- **Arquivos:** `scripts/run_director.gd`, `scenes/slice_clearing.tscn`
- **Contexto para o implementador:** hoje ninguém guarda o tempo da run. `FaseFacil` só spawna. A pausa do Godot é `get_tree().paused`. Nó com `process_mode = Node.PROCESS_MODE_ALWAYS` continua rodando enquanto a árvore está pausada.
- **Fazer:**
  1. Criar `RunDirector` como filho de `SliceClearing`, grupo `run`. `process_mode = PROCESS_MODE_ALWAYS`.
  2. Variáveis: `time: float = 0`, `state: String = "playing"` (`playing`, `paused`, `levelup`, `evolve`, `over`), `pending_levels: int = 0`, `won: bool = false`.
  3. Em `_process`, se `state == "playing"`, somar `delta` em `time`. Nos outros estados, não somar.
  4. `set_paused(on: bool)`: se `state` é `levelup`, `evolve` ou `over`, ignorar. Senão `state = "paused"` ou `"playing"` e `get_tree().paused = on`.
  5. Escape ou P, só neste nó, chama `set_paused`. De novo, despausa.
  6. Em build de debug (`OS.is_debug_build()`): F8 põe `time = 899` se `state == "playing"`. F9 soma `pending_levels += 1` e chama o gancho de nível (T2 ainda pode ser uma função vazia `func request_level_up() -> void`). Não escrever essas teclas no HUD.
  7. `func playing() -> bool`: verdadeiro só em `playing`. Spawn, inimigo, caminho, gemas e golpes checam isso **ou** simplesmente param porque a árvore pausou. Os nós de jogo ficam no modo padrão (pausável). Não marcar o Charmander como ALWAYS.
- **Não fazer:** não abrir carta ainda. Não mudar o spawn. Não pausar no meio do `queue_free`.
- **Textos (se houver):** nenhum.
- **Critérios de aceite:**
  - [x] O tempo sobe só com o jogo rodando.
  - [x] Escape congela selvagens, spawn e o Charmander. Escape de novo solta.
  - [x] F8/F9 não existem em build que não seja debug.
- **Validação desta task:**
  - Comando: `"/home/gustavo/Área de trabalho/Games/Godot/Godot_v4.7.2-stable_linux.x86_64" --headless --path /home/gustavo/godot-projects/apokelypse-2 --quit-after 30`
  - Não pode imprimir `SCRIPT ERROR` nem `Parse Error`.
  - F5: andar, Escape, ver a horda parada, Escape, ver a horda andar.

### Task T2 — Orbe de experiência e curva de nível

- **Dependências:** T1
- **Arquivos:** `scripts/xp_gem.gd`, `scripts/wild_enemy.gd`, `scripts/run_director.gd`, `data/wild_easy.json`
- **Contexto para o implementador:** `wild_enemy.gd` `hurt` dá `queue_free` em `hp <= 0`. O pai é o mundo (`SliceClearing`). `dropXp` no web cria um orbe com o valor inteiro; se `value >= 20`, é orbe grande (só o desenho muda). Raio de coleta inicial 78. Puxão: se a distância < magnet, velocidade em direção ao jogador `240 + 1400 / distância`, amortecida. Coleta quando a distância < 16.
- **Fazer:**
  1. Em cada entrada de `data/wild_easy.json`, colocar `"xp": 4`.
  2. Ao morrer, o selvagem instancia um orbe no `SliceClearing` na posição dele, valor 4. Não soltar orbe do alvo de treino (ele não é do grupo `enemy` de XP; se o dummy não chama este código, não mexer nele).
  3. Orbe: círculo amarelo de raio 5 (grande, raio 8, se valor ≥ 20). Não usa física. Anda para o Charmander dentro do raio. O raio lido é `player.magnet` se a propriedade existir, senão 78.
  4. Ao coletar: `ganho = valor * 1.25 * xp_mul` (`xp_mul` do jogador, senão 1). Chamar `RunDirector.add_xp(ganho)`.
  5. `add_xp`: soma em `xp`. Enquanto `xp >= xp_next` e o número de níveis ganhos neste chamado for < 500: `xp -= xp_next`, `level += 1`, `pending_levels += 1`, recalcular `xp_next` com a fórmula da seção 2. Se `pending_levels` passou de 0 e o estado é `playing`, ir para `levelup`, pausar a árvore e chamar `request_level_up`. T4 implementa a tela; até lá a função pode só existir.
  6. Nível inicial 1, `xp_next` 62. Guardar `level` e `xp` no director, não no HUD ainda (T14 lê).
- **Não fazer:** não curar, não soltar bomba, não dar XP do Mewtwo (ainda não existe). Não pausar se o jogador já está morto.
- **Textos (se houver):** nenhum.
- **Critérios de aceite:**
  - [x] Matar um selvagem solta um orbe que chega no Charmander.
  - [x] 62 de XP base não sobem nível; com o ×1,25, 13 orbes de 4 (13 × 5 = 65) sobem para o nível 2 e param o jogo.
  - [x] O alvo de treino não solta orbe.
- **Validação desta task:**
  - Headless `--quit-after 30` sem `SCRIPT ERROR`.
  - F5: matar selvagens até o jogo parar ao subir de nível. Se a tela da carta ainda não existe, o mundo fica parado de propósito. F9 no debug também tem de pausar.

### Task T3 — Bolsa de golpes: só Ascuas no começo

- **Dependências:** T1
- **Arquivos:** `data/fire_moves.json`, `scripts/move_bag.gd`, `scripts/charmander.gd`
- **Contexto para o implementador:** hoje `ember_on`, `jet_on` e `spin_on` começam verdadeiros e as teclas 1, 2, 3 invertem. O nó `FireSpin` e o `FlameJet` são filhos do Charmander. Ascuas nasce em ` _spawn_ember`.
- **Fazer:**
  1. Gravar `data/fire_moves.json` com três golpes. Campos iguais ao web, mais a escada e a evolução. Ascuas: `id ember`, `cd 0.52`, `dmg 18`, `speed 310`, `count 1`, `spread 0.12`, `life 1.6`, `size 7`, `grow 0.5`, `max_lvl 5`, escada da seção 1. Lança-chamas: `id flamethrower`, `cd 1.05`, `dmg 6`, `radius 118`, `width 22`, `dur 0.46`, `rate 0.085`, `max_lvl 5`, escada flame. Giro: `id fire-spin`, `cd 0.30`, `dmg 18`, `count 3`, `radius 62`, `speed 3.0`, `max_lvl 5`, escada orbit. Cada um tem `evo_needs` (`atk`, `cd`, `syn_orbit`) e `evo_mods` da seção 1.
  2. `MoveBag` no Charmander. Lista `moves`. No `_ready`, equipar só `ember` no nível 1, não evoluído. `max_dmg = 2`. `has(id)`, `get(id)`, `try_add(id) -> bool` (falso se já tem ou se já há 2), `replace(old_id, new_id)`.
  3. Charmander só dispara o golpe se `bag.has`. Giro e jato ficam desligados no início (`visible` e o script não aplicam dano).
  4. Apagar o liga/desliga das teclas 1, 2, 3. Q permanece.
- **Não fazer:** não sortear carta ainda. Não mudar o visual de quem está desligado além de não causar dano e não aparecer.
- **Textos (se houver):**
  - A linha de ajuda passa a: `WASD anda   ·   Q mira: mouse   ·   sobe de nível para aprender golpes`
  - Quando a mira estiver no inimigo, a frase do Q é `Q mira: inimigo`, o resto igual.
- **Critérios de aceite:**
  - [x] Ao dar play, só Ascuas sai.
  - [x] Lança-chamas e Giro não queimam ninguém até serem equipados.
  - [x] 1, 2 e 3 não ligam golpe.
- **Validação desta task:** F5 e olhar os três. Headless sem erro de parse.

### Task T4 — Três cartas de nível

- **Dependências:** T2, T3
- **Arquivos:** `scripts/level_offer.gd`, `scripts/level_ui.gd`, `scripts/run_director.gd`, `scenes/slice_clearing.tscn`
- **Contexto para o implementador:** `offer` no web monta candidatos com peso e tira 3 sem repetir `key`. Evolução pronta entra primeiro. Algoritmo do sorteio: soma os pesos, tira um aleatório, remove, repete. Carta `new` de golpe com vaga: peso 10. Sem vaga: peso 2 e `replace = true`. Carta `up`: peso 8, some se o golpe está no nível 5. Carta `stat` sem tag especial: peso 4, ou 7 se os dois golpes de dano estão cheios. `heal` não marca `replace`. Status com `affects` só entra se a bolsa tem o golpe. Status no teto de pilhas não entra. Status novo com 3 tipos já tomados: peso ×0,2 e `replace = true` (a troca de status fica na T8; nesta task, se `replace` de status, a carta ainda aplica só se houver vaga — a T8 completa a troca).
- **Fazer:**
  1. `LevelOffer.build(bag, stats) -> Array` de no máximo 3 dicionários: `kind` (`new`, `up`, `stat`), `id`, `title`, `desc`, `replace`.
  2. Golpes novos possíveis: `flamethrower` e `fire-spin`, se ainda não estão na bolsa.
  3. Status possíveis, com estes textos e estes ids:
     - `hp` / Vigor / `+20 de vida máxima, e recupera esses 20.`
     - `atk` / Potência / `+10% de dano em todos os golpes.`
     - `spd` / Corrida / `+7% de velocidade.`
     - `cd` / Reflexos / `-8% de recarga em todos os golpes.`
     - `def` / Couraça / `+6% de redução do dano recebido.`
     - `rgn` / Síntese / `+0,9 de vida por segundo.`
     - `mag` / Ímã / `+30% no raio de coleta.`
     - `xp` / Aprendizado / `+12% de experiência.`
     - `heal` / Fruta / `Recupera 45% da vida agora.`
     - `area` / Extensão / `+12% de área em todos os golpes.` (só com Lança-chamas ou Giro)
     - `shots` / Saraivada / `+1 projétil na Ascuas.` (só com Ascuas)
     - `syn_orbit` / Órbita extra / `+1 orbe no Giro de Fogo.` (só com Giro)
  4. UI: `CanvasLayer` filho da cena, `process_mode = PROCESS_MODE_ALWAYS`, `layer = 20`. Três botões. Título `Nível %d`. Esconder quando não está em `levelup`. Teclas 1, 2, 3 e clique chamam `apply` e fecham. Se `pending_levels > 0`, abrir de novo sem despausar.
  5. `request_level_up` no director mostra essa UI. Ao aplicar, `pending_levels` já foi decrementado **uma** vez ao abrir. Não decrementar de novo no clique.
  6. Aplicar de verdade:
     - `new` com vaga: `bag.try_add`.
     - `up`: T6. Até a T6, guardar o nível do golpe em +1 e não estourar.
     - `stat`: T5. Até a T5, guardar `stat_stacks[id] += 1` num dicionário do jogador.
     - `heal`: `hp = min(max_hp, hp + max_hp * 0.45)`.
  7. Se houver menos de 3 candidatos, mostrar os que existem. Nunca cartão vazio clicável.
- **Não fazer:** não implementar troca de golpe nem evolução dourada aqui (T7 e T8). Não traduzir para espanhol. Não usar reroll.
- **Textos (se houver):** título `Nível %d`. Botões usam `title` e `desc` acima, frase inteira.
- **Critérios de aceite:**
  - [ ] Subir de nível para o mundo e abre três cartas em português.
  - [ ] Escolher Vigor aumenta a vida máxima em 20 e enche esses 20.
  - [ ] Escolher Lança-chamas passa a disparar o jato.
  - [ ] Dois níveis de uma vez abrem duas vezes, em sequência.
  - [ ] Escape não fecha a carta.
- **Validação desta task:** F9 duas vezes no debug, escolher, ver o efeito. Headless sem erro.

### Task T5 — Status entram no combate e no corpo

- **Dependências:** T4
- **Arquivos:** `scripts/charmander.gd`, `scripts/fire_vfx.gd`, `scripts/ember_shot.gd`, `scripts/flame_cone.gd`, `scripts/fire_spin.gd`, `scripts/xp_gem.gd`
- **Contexto para o implementador:** o dano hoje é `18 * (1 + 0.5 * u) * 1.15` na Ascuas, `6 * 1.15` no jato, `18 * 1.15` no giro. A velocidade de andar é a constante 126. O iframe de contato é 0,55 s. Não mudar o iframe.
- **Fazer:**
  1. No Charmander, campos: `atk_mul`, `spd_mul`, `cd_mul`, `radius_mul`, `xp_mul` começam em 1. `dmg_reduce` 0. `regen` 0. `magnet` 78. `count_add` 0. `orbit_add` 0. `stat_stacks` e `stat_order` (os ids que ocupam vaga, sem a fruta).
  2. Ao aplicar status (menos fruta): se é a primeira pilha e `stat_order.size() >= 3` e o id não está na lista, recusar (a T8 troca). Senão aplicar o efeito da seção 1 em cima do valor atual, sem passar do `max`. Couraça não passa de 0,70.
  3. Andar: `126 * spd_mul` (126 já é o Fácil).
  4. Regenerar `regen * delta` por segundo, sem passar de `max_hp`.
  5. Dano recebido de selvagem e de tiro: multiplicar por `1 - dmg_reduce` depois do cálculo atual, mínimo 1.
  6. `FireVfx.player_mul(player) -> float`: `1.15 * atk_mul * stab * blaze`. STAB é 1,2 se `mono_fire` (T15 põe falso no Charizard; até lá verdadeiro). Blaze é 1 até a T13, depois 1,35 com vida baixa. Os três golpes usam essa função em vez de espalhar o 1,15.
  7. Recarga da Ascuas: `cd * cd_mul`. O mesmo para o intervalo do jato e o rehit do giro.
  8. Raio e comprimento: multiplicar por `radius_mul` (giro, jato, explosão).
  9. Orbe usa `magnet` e `xp_mul`. O ×1,25 do Fácil continua por fora: `valor * 1.25 * xp_mul`.
- **Não fazer:** não rebalancear os 18, 6 e 18 de base. Não aplicar status de mina, torreta, meteoro, veneno.
- **Textos (se houver):** nenhum novo.
- **Critérios de aceite:**
  - [ ] Duas Potências deixam o dano visivelmente maior (×1,21 em cima do 1,15, não ×1,10 uma vez só).
  - [ ] Corrida aumenta o passo. Reflexos encurta a espera da Ascuas.
  - [ ] Ímã aumenta a distância em que o orbe começa a voar.
  - [ ] Couraça deixa o mesmo tranco tirar menos vida.
- **Validação desta task:** F9, escolher Potência, comparar um tiro da Ascuas no alvo antes e depois (o número flutuante já existe no selvagem e no alvo).

### Task T6 — Degraus dos três golpes

- **Dependências:** T3, T4, T5
- **Arquivos:** `scripts/move_bag.gd`, `scripts/ember_shot.gd`, `scripts/flame_cone.gd`, `scripts/fire_spin.gd`, `scripts/level_offer.gd`
- **Contexto para o implementador:** `applyMods` no web multiplica os campos de `m` quando a chave é de escala, e soma `count`. A carta `up` mostra o texto do próximo degrau e some no nível 5.
- **Fazer:**
  1. `level_up(id)` aplica o degrau `lvl - 1` da escada e soma 1 no nível. No nível 5, devolve falso.
  2. Ascuas lê `count`, `dmg`, `cd`, `grow`, `size` da bolsa. `count` final = count do golpe + `count_add` do jogador. Dispara esse tanto de brasas com o `spread` acumulado.
  3. Jato lê `dmg`, `radius`, `width`, `cd`, `dur`.
  4. Giro lê `dmg`, `count` (orbes) + `orbit_add`, `radius`, `speed`.
  5. Textos da carta `up`, em português, um por degrau:
     - Ascuas: `+1 projétil`; `+45% de dano`; `-25% de recarga`; `+1 projétil e as brasas crescem mais`.
     - Lança-chamas: `+40% de dano`; `+30% de alcance e +15% de espessura`; `-20% de recarga`; `+35% de duração e +30% de dano`.
     - Giro de Fogo: `+1 orbe`; `+55% de dano`; `+25% de raio e gira mais rápido`; `+1 orbe e +55% de dano`.
  6. Título da carta: nome do golpe. Linha de baixo: `Nv. %d → %d`.
- **Não fazer:** não evoluir no nível 5 nesta task. Não criar golpe novo além dos três.
- **Critérios de aceite:**
  - [ ] Quatro melhorias de Ascuas deixam duas brasas a mais que o começo (degrau 1 e degrau 4) e a carta de melhoria da Ascuas some.
  - [ ] O degrau de recarga é multiplicar, não somar segundos.
- **Validação desta task:** F9 até a carta de melhoria da Ascuas aparecer, escolher quatro vezes, contar os projéteis.

### Task T7 — Evolução do golpe

- **Dependências:** T5, T6
- **Arquivos:** `scripts/level_offer.gd`, `scripts/move_bag.gd`, `scripts/ember_shot.gd`, `scripts/flame_cone.gd`, `scripts/fire_spin.gd`
- **Contexto para o implementador:** a carta dourada só existe com nível 5 e o status pedido já pegue pelo menos uma vez. Peso 40 e ela ocupa uma das três vagas de preferência (entra antes do sorteio). Evoluir não troca o nome.
- **Fazer:**
  1. Se a condição bate, a carta `kind = evo` entra sempre. Título continua o nome do golpe. Descrição:
     - Ascuas: `No impacto, explode num raio de 64 e o dano sobe.`
     - Lança-chamas: `O jato não apaga enquanto houver inimigo na mira.`
     - Giro de Fogo: `O anel fica contínuo, maior e mais forte.`
  2. Ao aplicar, marcar `evolved` e multiplicar os mods da seção 1 uma vez. Segunda vez não faz nada.
  3. Ascuas evoluída: além do dano e do tamanho, no primeiro acerto de cada brasa causa o mesmo dano numa área de raio 64 em volta do impacto. Um inimigo não toma a explosão duas vezes da mesma brasa.
  4. Lança-chamas evoluído: se existe inimigo dentro do cone, a duração não chega a zero (o jato segue). O multiplicador de calor sobe 0,12 por tique no mesmo alvo e para em 2,5. Sem inimigo, o jato acaba como hoje e o calor volta.
  5. Giro evoluído: o dano do anel vale para quem está na faixa do raio, não só nos três pontos. Rehit continua 0,34 s vezes `cd_mul`.
- **Não fazer:** não desenhar cinco braços. Não prender o inimigo no giro (o `hold` do web fica de fora). Não mudar o nome na UI.
- **Critérios de aceite:**
  - [ ] Sem Potência, Ascuas no nível 5 não oferece evolução.
  - [ ] Com Potência e nível 5, a carta de evolução aparece e, depois dela, a brasa explode no hit.
  - [ ] Evoluir duas vezes não multiplica de novo.
- **Validação desta task:** debug F9, forçar as pilhas se precisar escolhendo de propósito Potência e quatro ups. Headless sem erro.

### Task T8 — Troca quando a vaga está cheia

- **Dependências:** T4, T3
- **Arquivos:** `scripts/level_ui.gd`, `scripts/level_offer.gd`, `scripts/move_bag.gd`, `scripts/charmander.gd`
- **Contexto para o implementador:** no web, carta `replace` abre uma segunda escolha: qual golpe ou qual status sai. Escape nessa segunda tela volta para as três cartas e não consome o nível (o nível já está consumido da fila, mas a carta continua aberta até escolher de verdade).
- **Fazer:**
  1. Se a carta de golpe novo tem `replace` (já há 2 golpes), o painel troca para dois botões com o nome dos golpes equipados. Teclas 1 e 2. Texto: `Soltar qual golpe?`
  2. Confirmar chama `bag.replace`. O golpe que saiu para de causar dano na hora. O novo entra no nível 1.
  3. Escape nessa tela volta às três cartas. Não abre outra subida. Não devolve `pending_levels`.
  4. Status novo com 3 tipos já tomados: mesma segunda tela, `Soltar qual melhoria?`, listando os três nomes. A fruta não aparece nessa lista. Ao trocar, zerar as pilhas do id antigo e aplicar uma pilha do novo. Recalcular `atk_mul`, `spd_mul`, `cd_mul`, `radius_mul`, `xp_mul`, `dmg_reduce`, `regen`, `magnet`, `count_add` e `orbit_add` a partir das pilhas que sobraram, não somar em cima do valor velho sem tirar o que saiu. A vida máxima perdida na troca de Vigor não mata: `hp = min(hp, max_hp)`.
- **Não fazer:** não trocar por carta de melhoria de um golpe que já está equipado. Não oferecer troca da fruta.
- **Textos (se houver):** `Soltar qual golpe?` e `Soltar qual melhoria?`
- **Critérios de aceite:**
  - [ ] Com Ascuas e Lança-chamas, a carta do Giro pede qual sai.
  - [ ] Escape volta às três cartas.
  - [ ] Depois da troca, o golpe que saiu não acerta.
- **Validação desta task:** F5 ou F9 até encher as duas vagas e pegar o terceiro golpe.

### Task T9 — Cura, ímã e bomba

- **Dependências:** T2, T5
- **Arquivos:** `scripts/pickups.gd`, `scripts/wild_enemy.gd`
- **Contexto para o implementador:** no web, depois do orbe de XP, um `random()`: `< 0,012` cura, `< 0,020` ímã, `< 0,026` bomba. Cura = 30% da vida máxima. Ímã marca todos os orbes como puxados. Bomba = `60 + level * 14` em inimigos visíveis; aqui, inimigos num raio de 560 (meia largura da vista antiga, 1130/2).
- **Fazer:**
  1. No mesmo ponto em que o selvagem solta XP, rolar um `randf()`. Soltar no máximo um extra.
  2. Cura: orbe verde. Ao pegar, `heal(max_hp * 0.3)`.
  3. Ímã: orbe rosa. Ao pegar, todo orbe de XP, cura, ímã e bomba no mapa passa a ser puxado mesmo fora do raio.
  4. Bomba: orbe laranja. Ao pegar, cada inimigo do grupo `enemy` a menos de 560 px toma `60 + level * 14` pelo `hurt` que já existe. O alvo de treino também toma se estiver nesse raio (é um alvo de dano). Não solta XP extra da bomba além do que o `hurt` já faz ao matar.
- **Não fazer:** não soltar ticket, moeda nem item. Não rolar de novo no chefe final (XP 0).
- **Textos (se houver):** nenhum.
- **Critérios de aceite:**
  - [ ] Os três extras existem e fazem o efeito da lista. Não precisam aparecer na primeira morte.
  - [ ] Cura não passa da vida máxima.
- **Validação desta task:** no debug, se for preciso, chamar o drop direto uma vez de cada para ver o efeito, sem deixar esse botão na build. Headless sem erro.

### Task T13 — Mar das Chamas

- **Dependências:** T5
- **Arquivos:** `scripts/charmander.gd`, `scripts/fire_vfx.gd`
- **Contexto para o implementador:** `blaze` em `ability-fx.js` é `pinch('fire')`: se o golpe é de fogo e `hp < maxHp / 3`, o multiplicador de dano é 1,35. Os três golpes desta run são de fogo.
- **Fazer:**
  1. `blaze_mul() -> float`: 1,35 se `hp < max_hp / 3.0` e `hp > 0`, senão 1.
  2. `player_mul` multiplica por isso.
  3. Uma linha no HUD (T14 pode mostrar; se o HUD ainda não tiver a faixa, um `Label` filho do HUD basta): `Mar das Chamas` quando o bônus está ligado, string vazia quando não está.
- **Não fazer:** não dar o bônus com vida 0. Não aplicar em dano de bomba.
- **Critérios de aceite:**
  - [ ] Com vida em 32% ou menos, o número do dano da Ascuas sobe ×1,35 em relação ao mesmo tiro com vida cheia (mesma distância, mesmos status).
  - [ ] Em 34% não sobe.
- **Validação desta task:** tomar dano até o limiar e olhar o número no alvo.

### Task T15 — Evolução de espécie

- **Dependências:** T4
- **Arquivos:** `scripts/charmander.gd`, `scripts/pmd_sprite.gd`, `scripts/run_director.gd`, `assets/pokemon/5/`, `assets/pokemon/6/`
- **Contexto para o implementador:** `G.Evo.pending`: nível >= `at` e ainda não marcou `evoDone[at]`. Charmander `at` 16 → dex 5. Charmeleon `at` 36 → dex 6. Isso roda **antes** de abrir a carta. Folhas no web: `assets/pokemon/5/` e `assets/pokemon/6/` (Idle, Walk, Shoot, Charge). Geometria em `js/data/sprites-meta.js` nas chaves desses dex. `PmdSprite.use_mon` já troca Idle/Walk dos selvagens. O dex 4 não pode passar por esse caminho e quebrar a folha fixa (já aconteceu um replace em `SHEETS`).
- **Fazer:**
  1. Copiar Idle, Walk, Shoot e Charge dos dex 5 e 6 para `assets/pokemon/5` e `assets/pokemon/6`. Não editar os pixels. Rodar o import do Godot (`--headless --import --quit`) para nascer o `.import`.
  2. Ler `sprites-meta.js` e passar ax, ay, largura, altura e durações para o sprite do jogador no formato que `use_mon` já espera. Se `use_mon` só guarda Idle e Walk, estender o mínimo para Shoot e Charge sem alterar o dicionário do dex 4.
  3. Quando `add_xp` deixar o nível >= 16 e a espécie ainda for 4: pausar, `state = evolve`, trocar para dex 5, `max_hp = 96`, `speed` base passa a 112 × 1,20 (o `spd_mul` das cartas continua por cima), `hp` mantém a fração da vida, `mono_fire = true`, marcar evolução 16 feita. Cartaz `Charmander evoluiu para Charmeleon!` por 2,2 s. Depois, se há `pending_levels`, abrir a carta. Senão voltar a `playing`.
  4. O mesmo no nível 36 para dex 6: `max_hp = 105`, velocidade base 120 × 1,20, `mono_fire = false` (perde o STAB ×1,2). Cartaz `Charmeleon evoluiu para Charizard!`
  5. Não evoluir de novo se já marcou aquele `at`.
- **Não fazer:** não animar 90 partículas. Não gravar em conta. Não evoluir selvagens. Não mudar o dex 4 no primeiro frame.
- **Textos (se houver):** as duas frases do cartaz, inteiras.
- **Critérios de aceite:**
  - [ ] Nível 16 troca o sprite e a vida máxima antes da carta.
  - [ ] Nível 36 tira o STAB (dano de fogo sem o ×1,2, com os mesmos status).
  - [ ] Recarregar a cena começa de novo no Charmander.
- **Validação desta task:** no debug, um laço temporário não pode ficar no arquivo. Subir com F9 até 16 é aceitável na mão. Confirmar que o `.import` existe, senão `load` diz `No loader found`.

### Task T10 — Derrota e vitória

- **Dependências:** T1
- **Arquivos:** `scripts/charmander.gd`, `scripts/run_director.gd`, `scripts/run_end_ui.gd`, `scenes/slice_clearing.tscn`
- **Contexto para o implementador:** `hurt` do Charmander hoje, com vida 0, espera 1,6 s e volta para `(0, 0)` com vida cheia. O web espera 1,3 s e chama `endRun(true)`. Vitória é `endRun(false)` com `won`.
- **Fazer:**
  1. Tirar o revive. Vida 0: `state` do director = `over`, `won = false`, pausar a árvore, esperar 1,3 s (o director é ALWAYS, então o timer da tela roda mesmo pausado) e mostrar o painel.
  2. Painel, `process_mode = ALWAYS`: título `Derrota` ou `Vitória`. Linhas: `Tempo %s`, `Nível %d`, `Abates %d`. Tempo no formato `m:ss`.
  3. Botão `De novo` recarrega `res://scenes/slice_clearing.tscn` e despausa a árvore **antes** do reload (`paused = false`), senão a cena nova nasce parada.
  4. `win()` no director: se já está `over`, não fazer nada. `won = true`, pausar, esperar 1,05 s, mesmo painel com `Vitória`. T12 chama `win()`.
  5. Contar abates no director quando um nó do grupo `enemy` morre. Chefe conta. Alvo de treino não.
- **Não fazer:** não voltar a um menu que não existe. Não salvar nuvem. Não dar recompensa.
- **Textos (se houver):** `Derrota`, `Vitória`, `Tempo %s`, `Nível %d`, `Abates %d`, `De novo`.
- **Critérios de aceite:**
  - [ ] Morrer não teleporta para a origem.
  - [ ] `De novo` começa no nível 1, tempo 0, só com Ascuas, Charmander.
  - [ ] A árvore não fica pausada depois do reload.
- **Validação desta task:** F5, morrer para a horda, ler o painel, clicar `De novo`.

### Task T14 — HUD da run

- **Dependências:** T1, T2, T3
- **Arquivos:** `scripts/slice_hud.gd`
- **Contexto para o implementador:** `slice_hud.gd` já mostra a linha da fase e a ajuda do jogador. Não apagar a linha `Fácil · n/96 · canto`.
- **Fazer:**
  1. Acrescentar `Tempo m:ss`, `Nível N` e uma barra de `xp / xp_next`.
  2. Listar os golpes equipados e o nível de cada um: `Ascuas Nv.1`.
  3. Se a Mar das Chamas estiver ativa, mostrar a frase da T13.
  4. A ajuda continua a da T3.
- **Não fazer:** não cobrir o personagem no centro. Não usar espanhol.
- **Critérios de aceite:**
  - [ ] O relógio acompanha o director e congela na pausa e na carta.
  - [ ] A barra enche e zera ao subir de nível, com o resto visível.
- **Validação desta task:** F5, olhar o canto, pausar, ver o relógio parado.

### Task T11 — Chefes de minuto

- **Dependências:** T1, T2, T10
- **Arquivos:** `scripts/milestone_boss.gd`, `scripts/boss_shot.gd`, `scripts/easy_phase.gd`, `scripts/run_director.gd`
- **Contexto para o implementador:** slots do web aos 240, 360, 540 e 720 s. O Godot só tem cinco espécies. Usar o Pikachu (dex 25), folhas que já estão em `assets/pokemon/25/`. Não é um selvagem comum: não entra no teto de 96, vida e dano são os do slot, XP é o do slot (220, 420, 680, 1000) e **não** passa pelo × do tramo. Ainda assim o Fácil multiplica o XP por 1,25 na coleta. Anda com o mesmo caminho dos selvagens. Enquanto existir um chefe de minuto vivo, `easy_phase` spawna com a taxa ×0,25.
- **Fazer:**
  1. Director, em `playing`, ao cruzar 240, 360, 540 e 720, spawna um chefe se aquele minuto ainda não spawnou. Guardar os quatro flags.
  2. Vida, dano de contato e XP: os quatro tuplos da seção 1. Velocidade 66 × 0,85 (Fácil). Nome na barra: `Chefe`.
  3. A cada 2,2 s, se o jogador está a menos de 260 px, solta um tiro amarelo, velocidade 180, raio 8, dano 34, 42, 48 ou 56 conforme o minuto. O tiro não atravessa muro (`clearing_map` / `WorldGen`). Acerta pelo `hurt` do Charmander.
  4. Morreu: orbe de XP com o valor do slot (grande, porque ≥ 20) e rola cura/ímã/bomba como o selvagem. Conta como abate.
  5. Não spawnar o quinto slot (900 s).
- **Não fazer:** não criar espécie nova. Não aplicar o papel de curandeiro. Não deixar o chefe prender o spawn para sempre se ele estiver vivo: a taxa só cai, não zera.
- **Textos (se houver):** `Chefe`.
- **Critérios de aceite:**
  - [ ] Com F8 (tempo 899) não nascem os quatro de uma vez. Para testar, o debug pode ter F6, que soma 60 s uma vez por aperto, só em debug, e aí os flags disparam na ordem.
  - [ ] O chefe não aumenta o `n/96`.
  - [ ] O tiro dói e some no muro.
- **Validação desta task:** F6 no debug até passar 4:00, ver um Pikachu grande, levar um tiro, matar, ver o orbe grande.

### Task T12 — Mewtwo aos 15:00 e vitória

- **Dependências:** T10, T11
- **Arquivos:** `scripts/mewtwo_boss.gd`, `scripts/boss_shot.gd`, `scripts/easy_phase.gd`, `scripts/run_director.gd`, `assets/pokemon/150/`
- **Contexto para o implementador:** `finaleAt` 900. Vida fixa desta versão: **23625** (o piso do Fácil; o web ainda pode subir se o DPS do jogador × 22 for maior — não copiar essa amostra). Velocidade 96 × 0,88 = 84,48. Dano de contato 18 × 0,80 = 14,4. Tiro a cada 2,2 × 1,20 = 2,64 s, dano 14 × 0,80 = 11,2, alcance 260, velocidade do tiro 180. XP 0. Ao morrer, director `win()`. Enquanto ele está vivo, `easy_phase` não spawna selvagem nenhum (o web dá return cedo). Não nasce chefe de minuto junto.
- **Fazer:**
  1. Copiar Idle, Walk, Shoot e Charge de `assets/pokemon/150` do web. Importar. Ler a geometria em `sprites-meta.js` na chave 150.
  2. Aos 900 s, se o estado é `playing` e o Mewtwo ainda não nasceu, criar o chefe perto do jogador, a 200 px, numa casa livre (`WorldGen` chão, sem árvore). Cartaz `Mewtwo apareceu!` por 2 s.
  3. Ele anda com o campo de caminho. Contato usa o dano 14,4. Tiro usa o `boss_shot` com o dano 11,2 e a recarga 2,64.
  4. Barra de vida própria, larga, no HUD: `Mewtwo`.
  5. `hp <= 0`: não solta XP. Chama `win()`. O painel da T10 abre depois de 1,05 s com `Vitória`.
  6. Se o jogador morre primeiro, é derrota, mesmo com o Mewtwo na tela.
  7. Spawn comum fica em zero enquanto o nó do Mewtwo existir e não estiver morto.
- **Não fazer:** não clonar o Mewtwo, não mudar de arena, não tocar música nova, não usar a amostra de DPS, não spawnar o chefe de 900 s da T11.
- **Textos (se houver):** `Mewtwo apareceu!` e o nome `Mewtwo` na barra.
- **Critérios de aceite:**
  - [ ] F8 e um segundo de jogo trazem um Mewtwo só.
  - [ ] A horda para de nascer.
  - [ ] Matá-lo abre `Vitória`. Morrer antes abre `Derrota`.
  - [ ] `De novo` não traz o Mewtwo no segundo zero.
- **Validação desta task:** debug F8, esperar 1 s, confirmar o spawn e, se a vida 23625 for longa demais para a mão, reduzir **só na sessão de teste** e devolver 23625 antes de dar a task por fechada. O arquivo final tem de ter 23625. Headless `--quit-after 60` sem `SCRIPT ERROR`.

## 6. Critérios de aceite globais

- [ ] Dá para perder e dá para ganhar, e os dois mostram o painel certo.
- [ ] Subir de nível para o jogo, oferece carta em português e a escolha muda o personagem de forma visível.
- [ ] Charmander evolui no 16 e no 36, uma vez cada, antes da carta.
- [ ] Os três golpes sobem até o nível 5 e evoluem só com a condição.
- [ ] Com duas vagas cheias, o terceiro golpe pede troca.
- [ ] Chefes de minuto nos quatro tempos e Mewtwo aos 15:00, com a vida 23625 no arquivo.
- [ ] Câmera, caminho, teto 96, mira Q e alvo de treino continuam como antes.
- [ ] Nenhum texto novo em espanhol.
- [ ] Changelog, Discord e `lang-pt.js`: N/A. Isto não é o jogo web.

## 7. Validação final (o implementador executa)

1. Não subir servidor na porta 5599. Este plano é o Godot.
2. `"/home/gustavo/Área de trabalho/Games/Godot/Godot_v4.7.2-stable_linux.x86_64" --headless --path /home/gustavo/godot-projects/apokelypse-2 --import --quit` se tiver PNG novo.
3. O mesmo binário com `--quit-after 60`. A saída não pode ter `SCRIPT ERROR` nem `Parse Error`.
4. F5, nesta ordem:
   - Andar, Q troca a mira, só Ascuas no começo.
   - Matar até subir de nível. Escolher Potência. Ver o dano subir.
   - Escape pausa e solta. A carta de nível não fecha com Escape.
   - Morrer. `Derrota`. `De novo` volta ao início com a árvore despausada.
   - F6 até um chefe de minuto. F8 até o Mewtwo. Confirmar que a horda parou.
5. Não rodar `tools/build.js` do jogo web. Não enviar Discord.

## 8. Ordem e tamanho

- Ordem: T1 → T2 → T3 → T4 → T5 → T6 → T8 → T7 → T9 → T13 → T15 → T10 → T14 → T11 → T12.
- T10 está depois de T15 na lista de fazer porque a morte mexe no mesmo `hurt` que a espécie. Pode ser codada logo depois da T1 se o implementador não quiser esperar, mas o aceite global só fecha no fim.
- Nada em paralelo.
- Tamanho: T1 M, T2 M, T3 M, T4 L, T5 M, T6 M, T7 M, T8 M, T9 S, T13 S, T15 M, T10 M, T14 S, T11 M, T12 L.

## 9. Riscos e regressões

| Risco | Por que pode acontecer | Como o implementador evita / testa |
|-------|------------------------|-------------------------------------|
| A cena nova nasce pausada | `paused = true` sobrevive ao `change_scene` | Despausar antes do reload e testar `De novo` |
| Carta não recebe clique | O painel é pausável | `PROCESS_MODE_ALWAYS` no layer da carta e no director |
| Godot não infere tipo | `:=` em Variant, como o `key_event` | Tipar a variável. Não inventar nome de classe |
| Dex 4 perde a folha | `use_mon` ou replace em `SHEETS` | Não editar o dicionário do dex 4. Testar o Charmander no frame 1 |
| PNG sem loader | Falta `.import` | `--import` depois de copiar 5, 6 e 150 |
| Caminho volta a travar o jogo | Alguém volta a chamar `is_tree` em massa | Não tocar em `flow_field.gd` nem em `world_gen.gd` |
| STAB fica no Charizard | `mono_fire` não vira falso | Medir o dano antes e depois do nível 36 |
| Vida 23625 “ajustada” para testar | O teste do chefe é longo | Testar com F8 e devolver o número no arquivo |
| Teclas 1, 2, 3 fazem as duas coisas | O liga/desliga antigo ficou | Durante a carta escolhem; fora dela não disparam toggle |
| Dois níveis abrem duas telas por cima | `pending` decrementado duas vezes ou nenhuma | Decrementar ao abrir, e só reabrir se ainda sobrou |

## 10. Decisões já tomadas

- A partida implementada é **uma run Fácil solo de Kanto, com o Charmander e os três golpes de fogo que o Godot já desenha**. O web tem dezenas de sistemas a mais; eles estão mapeados na seção 1 e ficam fora das tasks.
- Vitória é matar o Mewtwo. Derrota é vida zero. Não há vitória por tempo.
- A vida do Mewtwo é o piso 23625, sem a amostra de DPS do web.
- Não há chefe de minuto aos 15:00. O Mewtwo ocupa esse instante.
- Chefes de minuto usam o sprite do Pikachu com os números do slot. Não há elenco novo.
- Queimadura contínua, estrela de cinco braços, clones e troca de arena não entram. A evolução da Ascuas é uma explosão de raio 64.
- Itens segurados, tickets, moedas, reroll, veto, conta e ranking não entram. A run não guarda nada depois do `De novo`.
- O alvo de treino permanece.
- Textos do Godot nascem em PT-BR. O i18n espanhol do web não se aplica.
- Teclas de debug F6, F8 e F9 só em `OS.is_debug_build()`, fora do texto de ajuda.

Nada ficou em aberto que mude o escopo. Se o dono quiser os outros tipos de golpe ou o kit inteiro do Mewtwo, é outro plano.

## 11. Prompt curto para o modelo implementador

Implemente o plano em `docs/plans/2026-11-28-partida-completa.md` do repositório `/home/gustavo/godot-projects/apokelypse-2`, na ordem da seção 8. Não saia da seção 3. Não edite o jogo web. Feche os critérios de aceite de cada task antes da próxima. Textos de jogador em português do Brasil, frase inteira. Não faça deploy nem commit a menos que eu peça. Ao terminar cada task, rode o Godot headless citado na task e não deixe `SCRIPT ERROR`. A vida do Mewtwo no arquivo final é 23625.

## Nota (2026-11-29): sorteio das cartas de nível sem seed

**Achado.** `scripts/level_offer.gd` usava `new_ids.shuffle()` e `randf()` da RNG global, sem seed. As cartas mudavam entre execuções. Por isso `tools/check_t4.gd` falhou uma vez em 19 ("nao voltou a jogar"): a primeira carta escolhida às vezes era uma carta de troca, que abre a tela de substituição em vez de voltar ao jogo.

**Correção.** O autoload `Rng` (`scripts/rng.gd`) ganhou o stream `offer`, ressemeado em `begin_run()` como `spawn`, `horde` e `loot`. `level_offer.gd` embaralha os golpes novos com Fisher-Yates (`_shuffle`) e sorteia os pesos em `_pick` com `Rng.offer`. Regras e pesos não mudaram. Como o stream é separado, os outros sorteios da run (spawn e loot) mantêm a mesma sequência. `tools/check_t4.gd` fixa `Rng.fixed_seed = 1`.

**Verificação.** `check_t4` deu `T4_OK` em 20 de 20 execuções, e passou também com as seeds 1 a 40. Os 34 `tools/check_*.gd` passam. `stress_horde.tscn` (`--count=1000 --fire=1 --horde=1`, `--fixed-fps 60`) deu `nodes=915 kills=7647 level=28` nas duas execuções.

**Em aberto.** Ainda usam a RNG global: `rift_system.gd` (chance e posição da fenda, escolha do pool), `gacha_roll.gd` e `fire_cast.gd:201`. Os VFX (`evolve_cine.gd`, `rift_portal.gd`) são só visuais.
