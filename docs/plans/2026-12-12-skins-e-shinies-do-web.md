# Plano: skins e shinies do web no Godot

- Data: 2026-12-12
- Estado: **fatias 1, 2 e 3 feitas** (F2 e F3 em 2026-12-13; ver seções 7 a 10)
- Pedido original (dono): "Precisamos trazer do web as skins de halloween que foram implementadas no jogo, as skins de natal, o tóxico aurora do koffing e o aurora boreal do charmander. Tiveram shinies que foram reformulados, como o do abra. Precisamos de tudo isso presente aqui no Godot, pois iremos construir uma feature para trazer tudo o que o jogador tem no web, para a versão do godot (pokemons liberados, skins liberadas, traits, shinies, etc)."
- Referência: `origin/main` do repositório web (`/home/gustavo/Work/personal/apokelypse`). O checkout local estava 23 commits atrás; a comparação é com `origin/main` (commit `44e667a1`).

## 1. Resultado visível ao jogador

- Fatia 1 (sem tela nova): as folhas e os dados de todas as skins e shinies do web ficam no port. Nada muda na tela ainda.
- Fatia 2: a skin escolhida aparece no Pokémon do jogador e do parceiro, e o ataque do elemento troca de cor como no web.
- Fatia 3: o jogador só vê as skins que tem, com a mesma regra do web (`owned`, `skinPick`, linha evolutiva).
- Pedido da F3 (dono, 2026-12-13): "O que ficou faltando agora é uma forma do jogador selecionar a skin/shiny que ele quer
  utilizar em um pokemon. Provavelmente isso deve ficar na pokedex. (...) garantindo que o visual fique bem bonito, dentro da
  arte do jogo e fácil do jogador acessar e modificar a skin/shiny que vai utilizar."

## 2. Fora de escopo

- Importar o save do web (a feature que o dono vai construir depois). Este plano só garante que os **ids** e a **forma dos dados** batem com o save do web: `save.skins[dex][id] = {at}`, `save.skinPick[dex] = id`, `save.shiny[dex] = {at, from}`, `save.partnerShiny`.
- Eventos e lojas que dão as skins (Loja do Delibird, Loja Mimikyu, evento semanal). O Godot ainda não tem esses sistemas; a fonte de desbloqueio fica no campo `how` do dado, para quando existirem.
- Gigamax do Delibird (`225/gmax`): é chefe de evento, não skin do jogador. Fica para decisão do dono.
- Kyurem Branco e Negro (`646/white`, `646/black`): são formas de chefe regional, não do jogador. Fica para decisão.
- Pastas `mega/` de 12 e 213 existentes só no web: não estão em `js/data/mega-sprites.js`, então o jogo não as usa.
- Folhas `Attack`, `Hurt` e `Faint` das skins: o Godot não usa essas animações (nenhum `"Attack"` nos scripts; `pmd_sprite.gd` cai para `Idle`). Copiamos só `Idle`, `Walk`, `Shoot` e `Charge`, como as folhas normais do port.

## 3. Contexto do web (com arquivos e números)

Inventário em `origin/main`:

| Item | Web (arquivo) | Pokémon | Pastas no web | Godot hoje |
| --- | --- | --- | --- | --- |
| Halloween | `js/data/skins.js` (`halloween`) | 1–9, 25, 26, 81, 82, 92–94, 150, 172, 249, 384, 462, 487 | `assets/pokemon/<dex>/halloween/` (+ `s/`), 22 espécies | não existe |
| Halloween shiny | pastas `halloween/s/` | as mesmas 22 | 22 | não existe |
| Pão de Mel (Natal) | `skins.js` (`pao-de-mel`) | 172, 25, 26 | `<dex>/pao-de-mel/` (+ `s/`) | não existe |
| Boneco de Neve (Natal) | `skins.js` (`boneco-de-neve`) | 446, 143 | `<dex>/boneco-de-neve/` (+ `s/`) | não existe |
| Suéter Natalino (Natal) | `skins.js` (`sueter-natalino`) | 10, 11, 12 | `<dex>/sueter-natalino/` (+ `s/`) | não existe |
| Copo de Neve (Natal) | `skins.js` (`floco-de-neve`) | 251 | `251/floco-de-neve/` (+ `s/`) | não existe |
| Tóxico Aurora (shiny) | `skins.js` (`toxico-aurora`, `shiny: true`) | 109, 110 | `<dex>/toxico-aurora/s/` (só brilhante) | não existe |
| Aurora Boreal (shiny, Charmander) | `skins.js` (`gelo-aurora`, `shiny: true`, `mega: [6]`) | 4, 5, 6 + Mega Charizard Y | `<dex>/gelo-aurora/s/` e `6/gelo-aurora/mega/s/` | não existe |
| Abra, Kadabra, Alakazam (shiny reformulado) | commit `daa79116` | 63, 64, 65 | `<dex>/s/` (4 folhas mudaram) | versão antiga |

Diferenças de conteúdo, comparando **todos** os PNGs comuns entre o `origin/main` e o Godot (md5): só **12 arquivos** diferentes, todos em `63/s`, `64/s` e `65/s`. O resto dos sprites e brilhantes do port é idêntico ao web.

Geometria: as folhas de skin têm as mesmas dimensões das folhas base do Godot, em `Idle`, `Walk`, `Shoot` e `Charge`, exceto a **Giratina Halloween (487)**, que usa geometria própria em `js/data/skin-sprites.js` (`s: 2, sh: 1, hv: 0, vs: 0.5` e os quadros em `a`).

Os dados de skin e de cor de ataque: `skins.js` define `colors[dex][tipo]` como 5 paradas de cor (ou um hex, que vira 5 paradas por `ramp`). O desbloqueio por evento está em `js/data/event-week.js` (`koffing-cresselia` → Tóxico Aurora; `charmander-suicune` → Aurora Boreal).

## 4. Passos (cada um é jogável ou verificável)

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| F1 | Folhas e dados | Copiar as pastas da tabela (só `Idle`, `Walk`, `Shoot`, `Charge`, e `s/`) para `assets/pokemon/`; trocar as 12 folhas do Abra; gerar `data/skins.json` a partir de `skins.js` e `skin-sprites.js` (uma conversão, feita por script em `tools/`) | md5 de cada arquivo igual ao `origin/main`; JSON lê e tem as 7 skins/variantes com os ids do web; Godot importa sem erro |
| F2 | Carregar e aplicar | `scripts/skins.gd` lê `data/skins.json` uma vez e expõe as mesmas consultas do web (`of`, `owns`, `selected`, `forRun`, `attackTint`); o `PmdSprite` do jogador e do parceiro usa a skin escolhida; cor do ataque por elemento | check novo que carrega cada skin e confere o caminho da folha; medir o laço da horda antes/depois (CLAUDE 1.6) |
| F3 | Pokédex e escolha | Ficha mostra skins que tem e as trancadas (sem desenhar a folha, como no web); escolha no menu | check de `owned`/`skinPick` com save de teste; visual por subagente Opus 5.5 (regra da memória) |

## 5. Critérios de aceite (fatia 1)

- [x] Lista de skins e shinies do web conferida contra `origin/main` (não contra o checkout local antigo).
- [x] Todos os arquivos copiados têm conteúdo igual ao do `origin/main` (260 PNGs, `cmp`, 0 diferenças).
- [x] `data/skins.json` tem as 7 entradas (halloween, pao-de-mel, boneco-de-neve, sueter-natalino, floco-de-neve, toxico-aurora, gelo-aurora) com os mesmos `id`, `dex`, `shiny`, `mega` e `how` do web.
- [x] O projeto importa no Godot 4.7.2 (`godot --headless --import`, exit 0). Há dois ERROs, ambos em `default_bus_layout.tres` (UID `boq16uaukb2iq` não reconhecido) e no salvamento desse mesmo recurso; o arquivo não foi tocado nesta fatia, então é anterior a ela e não foi investigado.
- [ ] Nada além dos dados e das folhas foi tocado (sem código novo nesta fatia).

## 6. Desempenho

- As folhas de skin não entram no atlas da horda. Carregam sob demanda, como as folhas brilhantes (plano `2026-12-08-shinies.md`, seção 5).
- Tamanho: as pastas somam cerca de 6 MB (7 animações cada no web; no port ficam as 4 usadas).

## 7. Fatias 2 e 3: o que foi feito (2026-12-13)

Regras copiadas de `origin/main` do web (`js/data/skins.js`, `js/core/sprites.js`, `js/systems/combat.js` castLook,
`js/entities/player.js`, `js/systems/evolve.js`, `js/ui/menu.js` paintSkinSeg/openSkinPicker, `js/core/db.js`):

| Regra do web | Godot |
| --- | --- |
| `save.skins[dex][id] = {at}`, `save.skinPick[dex] = id` | mesmas chaves no save (`SaveGame.new_save`, migrate) |
| `grantLine`: ganhar vale para a linha; quem tinha a escolhida numa forma ganha a escolha nas formas novas | `Skins.grant_line` |
| `backfillSave` na leitura, `sanitize` no migrate | `SaveGame.migrate`: `Skins.backfill` e depois `Skins.sanitize` |
| `selected`: a escolhida só vale se o jogador a tem | `Skins.selected` |
| `forRun`: na run a skin segue na evolução se a forma nova a tem; senão a escolhida da forma | `Skins.for_run`, `Charmander.apply_skin` (começo, evolução, mega) |
| skin `shiny: true` só vale com o Pokémon brilhante (Animator larga a forma) | `Skins.effective`; `PmdSprite.skin` |
| folhas `<dex>/<id>/`, `<id>/s/`, mega da variante em `<id>/mega/s/` | `Skins.sheet_path` |
| `G.SKIN_SPRITE[487]` (geometria e `vs` 0,5) | `Skins.book`, `Skins.visual_scale`; `PmdSprite` usa `_skin_book` e `_skin_mul` |
| `attackTint(dex, skin, type)`: 5 paradas; na mega só a skin com folha mega própria | `Skins.attack_tint`; `Charmander.skin_tints`, `attack_color` |

Peças novas e mexidas:

- `scripts/skins.gd` (`class_name Skins`): lê `data/skins.json` uma vez e expõe `of`, `owns`, `selected`, `for_run`,
  `select`, `grant_line`, `backfill`, `sanitize`, `effective`, `sheet_path`, `book`, `visual_scale`, `attack_tint`,
  `how_text`, `display_name`.
- `SaveGame`: `owns_skin`, `plays_skin`, `partner_skin`, `set_appearance(dex, shiny, skin)`, `appearances(dex)`,
  `appearance(dex)`. **Ponto único** da aparência: brilhante (`shinyOff` por linha, já existente) e skin (`skinPick` por forma).
- `PmdSprite.skin`: folha da skin sob demanda (load na troca, fora do atlas da horda). Usam: jogador na run, parceiro na
  fogueira, retrato da pausa, Tenda (upgrades), seletor de Pokémon, retrato do cartão da HUD (`HudKit.idle_portrait`) e a
  cinemática da mega.
- Cor do ataque: `MoveCaster` passa a cor da skin no lugar da cor do tipo (tiros, áreas, aura do potenciador). O
  `ShotSystem` marca por slot qual paleta o golpe usa (`set_skin_tints`, até 2 tipos) e soma 1000/2000 ao visual do tiro no
  buffer; `shot_blob.gdshader` e `fire_ball.gdshader` trocam a cor final pela parada da mesma luminosidade
  (`shaders/skin_tint.gdshaderinc`). As faíscas do rastro da Brasa usam a rampa da skin. Tiros de companheiro nunca.
- Pokédex: aba **Visual** (6ª aba; tecla [V] ou o botão "Aparência [V]" na tela principal). Cartões com a prévia animada
  (pose parada recortada, escala inteira), estrela na versão brilhante, selo EM USO, cadeado e silhueta na trancada; a linha
  embaixo diz o estado ou como conseguir. Um clique usa e grava; [A]/[D] ou ←→ escolhem (passando do primeiro/último, troca
  de aba); [X] (teclado ou controle) usa. A tela principal mostra a aparência escolhida (a trancada só em silhueta).
- Lista da Pokédex: camiseta lilás na linha de quem tem skin (acesa = tem alguma; apagada = a forma tem skin que falta).
- Acampamento, aba Jogar: botão "Visual n/m" na placa do parceiro abre a Pokédex já no parceiro e na aba Visual (2 cliques
  do acampamento até trocar). A Coleção diz "Veja a coleção, o parceiro e o visual."
- Importação do web: `skins`/`skinPick` entram pela fusão comum e o migrate completa e limpa; `partnerShiny` do web vira a
  versão (`shinyOff`) da linha do parceiro do web.

## 8. Desvios do web (intencionais)

- **Um lugar só para a aparência.** O web tem `partnerShiny` (um liga/desliga global, no menu) e o seletor de skin (modal da
  ficha). O Godot já tinha trocado `partnerShiny` por `shinyOff` por linha (plano 2026-12-10-correcoes-pos-release); agora o
  "Ver brilhante" da Pokédex e o "Escolher como parceiro (brilhante)" saíram, e brilhante e skin se escolhem juntos na aba
  Visual. Escolher o parceiro não muda a aparência.
- **Ficha com as combinações.** O web lista as skins (o desenho segue o `partnerShiny`); aqui cada combinação é um cartão:
  Normal, Brilhante, cada skin, a versão brilhante dela e as variantes do brilhante. O brilhante vale para a linha toda
  (como o `shinyOff` já fazia); a skin, para a forma (como `skinPick`).
- **Variante do brilhante** (Tóxico Aurora, Aurora Boreal) só aparece para quem tem o brilhante da forma ou já tem a
  skin (o web só a lista com o Pokémon brilhante). Sem brilhante possível (legendários: `ShinyCollection.can_hold`; Q7 do
  plano de shinies), não há cartões brilhantes.
- **Como conseguir.** O web não tem texto para isso (só `how: {via, id}` nas variantes). `Skins.HOW_BY_SKIN` e
  `HOW_BY_EVENT` dizem a fonte do web (Loja Mimikyu/Halloween, Loja do Delibird/Natal, evento semanal Cresselia/Suicune),
  porque nenhuma delas existe no Godot ainda: hoje as skins chegam pela importação.
- **Nomes em português**: Boneco de Neve, Suéter Natalino e Floco de Neve (o web os nomeia em espanhol; os ids são os mesmos).
- **Cor do ataque**: o web recolore a paleta do desenho do golpe; aqui o desenho é outro (shaders próprios), então a troca é
  por luminosidade na cor final, nos tiros (`shot_blob`) e na bola da Brasa (`fire_ball`) e nas faíscas dela. Golpes de
  área (`AreaSystem`: feixes, jatos, golpes corpo a corpo, vórtices…) recebem só a cor base da skin, que a maioria dos
  desenhos de área não usa: **ficam com a cor do tipo** (pendente, ver seção 10).

## 9. Critérios de aceite (F2 e F3)

- [x] `scripts/skins.gd` carrega `data/skins.json` uma vez e responde as consultas do web (check `check_skins`).
- [x] Cada skin de cada forma (33 × 4 animações) tem a folha no caminho certo, com a largura e a altura que a geometria
  pede; a mega da Aurora Boreal; a Giratina Halloween com geometria e escala próprias (check).
- [x] Posse e escolha seguem o web: linha toda ao ganhar, escolha só do que tem, `for_run` na evolução, variante só com o
  brilhante; `set_appearance` recusa o que não tem (check).
- [x] Persistência: save novo com as chaves, migrate completa e limpa, o arquivo grava e relê `skins`/`skinPick` (check).
- [x] Importação do web leva skins, escolha e o `partnerShiny` (check).
- [x] Na run, o jogador começa com a skin escolhida; o tipo dela muda de cor no `MoveCaster` e no `ShotSystem`; a evolução
  segue ou larga a skin (check; captura `visual_7_partida`: Brasa verde do Charmander Halloween).
- [x] Acampamento, HUD e pausa usam a skin (captura `visual_6_acampamento`, retrato da HUD em `visual_7_partida`).
- [x] Pokédex: aba Visual com liberadas e trancadas, prévia animada, EM USO e troca com um clique; camiseta na lista;
  atalho na placa do parceiro (capturas `visual_0` a `visual_5c`, 1280×720).
- [x] `check_shiny_s7`, `check_pokedex_tabs` e `check_pokedex_mastery` atualizados (aba Visual; última aba agora é a Visual).
- [x] Suíte inteira: `tools/run_checks.sh` 317 checks, 0 falhas (514 s, JOBS=4).
- [x] Medição dos tiros com e sem skin (seção 10); sem a do código anterior.

## 10. Desempenho e pendências

- Folhas de skin: `load` só quando a forma/skin muda (PmdSprite, Pokédex, retratos), nunca no atlas da horda.
- Laço quente: no desenho dos tiros, um `if` por tiro (`_skin_any` e o bit de companheiro) e uma leitura de
  `PackedByteArray` por slot; nada alocado. Nos shaders, um `if` e uma rampa de 5 cores só nos tiros marcados.
- Medição (`tools/bench_shots.gd --shots=2000`, 1000 inimigos + 2000 tiros, `--fixed-fps 60 --disable-vsync`, Intel
  Mesa RPL-P, 2 rodadas de cada; `--skin=1` novo liga a paleta de skin em todos os tiros, o pior caso):

  | Caso | sem tiros (ms) | 2000 tiros (ms) | nós |
  | --- | --- | --- | --- |
  | sem skin (o caminho de todo jogador sem skin) | 10,89 / 10,66 | 19,72 / 19,82 | 1183 / 1186 |
  | com skin em todos os tiros | 10,71 / 10,66 | 19,91 / 19,81 | 1183 / 1186 |

  Diferença dentro do ruído (≤ 0,2 ms). Não houve medição do código de antes desta fatia nesta máquina (o worktree não
  podia trocar de versão); o caminho sem skin só ganhou um `if` por tiro. A cena `stress_horde` não foi rodada: a horda não
  foi tocada.
- Pendente: cor da skin nos golpes de área (`AreaSystem`) e nos efeitos próprios de tipo (`FireFx`, `GhostFx`…), que têm
  paletas próprias; Kyurem e Delibird Gigamax continuam fora (seção 2).

## Ajuste do dono (2026-12-13): só a forma inicial começa a run

- Só a forma inicial da linha pode ser parceiro (`RunConfig.choose_partner`, `pokemon_picker`, botão da Pokédex), como no web (`menu.js`, `db.js`). A forma evoluída é registro.
- `migrate` troca um parceiro evoluído pela forma inicial e dá a inicial a quem só tem a evoluída. A linha do Pikachu começa no Pichu.
- A skin escolhida na ficha de qualquer forma vale para a linha toda (desvio do web, que guarda por forma); uma forma que não a tenha fica sem (hoje toda skin cobre a linha inteira).
