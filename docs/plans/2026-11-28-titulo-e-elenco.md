# Plano: tela de título e elenco completo

- Data: 2026-11-28
- Pedido original: Planejar a tela de título do apokelypse-2: escolha de modo, escolha de Pokémon e tudo o que essa tela precisa. Como parte disso, planejar a adição de todos os outros Pokémon além do Charmander: tipos, ataques, evoluções e dados ligados (stats, sprites, conjuntos de golpes). Voltar com um plano em fases e a lista de tasks da tela de título e da expansão do elenco, ordenada por dependência.
- Resultado visível ao jogador: o jogo abre numa tela de título com o parceiro atual em destaque. O parceiro é escolhido na **Pokédex** do título. Jogar leva à escolha de Fácil, Normal ou Difícil, e Continuar começa a run com o parceiro, o golpe inicial dele e a evolução de nível dele. (Revisado em 2026-11-29; ver seção 12.)
- Fora de escopo: teste de personalidade, shiny, skin, gacha, login, loja, ranking, cooperativo, outras regiões, Endless, affixes, tabela de efetividade 18×18, golpes com mecânica única fora dos três de fogo já feitos, buffs, tradução dos 969 nomes.

## 1. Contexto atual (como está hoje)

### Jogo web (o que a tela e o elenco já são)

- Menu: `js/ui/menu.js` → `startRun` abre a dificuldade, não a partida. O botão Jogar chama isso. O companheiro escolhido está em `G.DB.save.partner` (dex). A coleção filtra por geração: Kanto, Johto, Hoenn, Sinnoh, Teselia, Kalos, Alola, Galar, Paldea.
- Dificuldade: `js/ui/diff-ui.js` mostra os cartões de `js/data/tiers.js`. Nesta tela do Godot entram só os três primeiros.
  - Fácil (id 0): jogador velocidade ×1,20, dano ×1,15, XP ×1,25. Selvagem ×0,85 de velocidade. Chefe final: vida ×0,75, dano ×0,80, velocidade ×0,88, recarga do tiro ×1,20. Relógio 15:00.
  - Normal (id 1): todos os multiplicadores 1. Chefe final sem o desconto do Fácil.
  - Difícil (id 2): jogador ×1. Chefe final: vida ×1,45, dano ×1,15, velocidade ×1,08, recarga ×0,88. Não há papéis de curandeiro neste Godot, então o Difícil não ganha isso.
  - Endless fica de fora.
- Pokédex: `js/data/pokedex.js` → `G.DEX`, 969 fichas. Campos usados: `dex`, `name`, `types`, `hp`, `spd`, `atk`, `rarity`, `gen`, `starter`, `pa`, `sa`. Exemplo: Charmander dex 4, fogo, hp 88, spd 105. Bulbasaur dex 1, grama/veneno, hp 90, spd 97.
- Evolução de espécie: `js/data/evo.js` → `G.EVO[dex] = { root, next, stage, len, at }`. Charmander `at: 15` → 5. Charmeleon `at: 40` → 6. `pending` é verdadeiro quando `level >= at` e aquele `at` ainda não foi marcado.
- Golpe inicial: `js/data/starters.js` tem `start` para os iniciais. Os outros usam `G.Moves.startFor`: o primeiro tipo da ficha na tabela `START` de `js/data/moves.js` (fogo `ember`, água `water-gun`, grama `vine-whip`, elétrico `thunder-shock`, psíquico `confusion`, veneno `sludge`, terra `mud-shot`, voador `gust`, inseto `bug-bite`, pedra `rock-throw`, gelo `ice-beam`, lutador `karate-chop`, fantasma `shadow-ball`, dragão `dragon-rage`, fada `fairy-wind`, aço `metal-claw`, noturno `bite`, normal `tackle`).
- Ataques: 18 arquivos `js/data/moves/<tipo>.js`, cada um com `raw`, `physical`, `evo`, `evoMods`. As escadas `LADDERS` e o `maxLvl = ups.length + 1` estão em `js/data/moves.js`. O pool de um Pokémon é os golpes dos tipos dele mais os de normal (`poolFor`).
- Folhas: `assets/pokemon/<dex>/Idle.png` existe para cerca de 970 pastas no jogo web, inclusive Walk na maior parte. Geometria em `js/data/sprites-meta.js` → `G.SPRITE_META[dex].a.Idle` (e Walk, Shoot, Charge) com `w`, `h`, `n`, `r`, `d`, `ax`, `ay`.
- Habilidade: `js/data/abilities.js` no formato `4:["blaze",0,"solar-power"]`. O efeito simples de `blaze`, `overgrow`, `torrent` e `swarm` em `js/data/ability-fx.js` é ×1,35 do tipo quando a vida está abaixo de 1/3. O Godot já faz isso só para fogo (`blaze_mul` em `scripts/charmander.gd`).

### Godot hoje

- Cena principal: `project.godot` → `run/main_scene="res://scenes/slice_clearing.tscn"`. F5 entra direto na run.
- O corpo do jogador é o nó `Charmander` com `scripts/charmander.gd`. Espécie 4, vida 88, `speed_base` 126, `mono_fire` verdadeiro. A evolução 15/40 está escrita só para 4 → 5 → 6 em `scripts/run_director.gd` (`_begin_species`, `_become`).
- Golpes: `data/fire_moves.json` e `scripts/move_bag.gd`. A oferta em `scripts/level_offer.gd` só conhece Ascuas, Lança-chamas e Giro de Fogo.
- `scripts/pmd_sprite.gd`: dex 4 usa o dicionário `SHEETS`. Os outros usam `use_line(species, book)`.
- Dificuldade Fácil está espalhada: velocidade 126, `FireVfx.EASY_DAMAGE_MUL` 1,15, XP ×1,25 em `scripts/xp_gem.gd`, selvagem ×0,85 em `scripts/wild_enemy.gd`, Mewtwo com `FINALE_HP := 23625` (que é `35 * 900 * 0,75`).
- `De novo` em `scripts/run_director.gd` → `play_again` recarrega `slice_clearing.tscn`.
- HUD em `scripts/slice_hud.gd`. Não mexer na faixa de cima (contagem | tempo | vida) salvo se um texto novo tiver de caber nela.

## 2. Objetivo da mudança

O jogador vê, nesta ordem:

1. Título **Apokelypse**. Botões **Jogar** e **Sair**.
2. **Modo**. Três cartões: Fácil, Normal, Difícil. Fácil começa selecionado. Texto de cada um, frase inteira:
   - Fácil: `15:00 e depois o Mewtwo. Você anda e bate mais forte. Os selvagens são mais lentos.`
   - Normal: `15:00 e depois o Mewtwo. Sem bônus nem penalidade.`
   - Difícil: `15:00 e depois o Mewtwo na forma mais dura.`
3. ~~**Pokémon**. Abas Kanto até Paldea. Grade com nome e número. Charmander começa marcado. Ao lado: nome, tipos, vida, velocidade, golpe inicial, habilidade. Botões **Confirmar** e **Voltar**.~~ Substituído pela Pokédex do título (seção 12): o parceiro é escolhido antes de Jogar, e Continuar no modo já entra na run.
4. A run usa o modo escolhido e o parceiro de `RunConfig.dex`. Esc no modo volta ao título. Esc na run continua sendo a pausa que já existe.
5. Qualquer espécie da Pokédex com `Idle.png` e `Walk.png` pode ser escolhida. Começa com um golpe. Sobe de nível com cartas do pool dos tipos dela. Evolui no `at` do `evo.json`, quantas vezes a linha tiver, antes da carta.
6. Números do modo, aplicados em cima da ficha (`hp` e `spd` da Pokédex, não do Charmander fixo):
   - Fácil: velocidade ×1,20, dano ×1,15, XP ×1,25, selvagem ×0,85, chefe vida ×0,75, dano ×0,80, velocidade ×0,88, recarga do tiro ×1,20.
   - Normal: tudo ×1. Vida do Mewtwo = `35 * 900 * 1` = 31500.
   - Difícil: jogador e selvagem ×1. Chefe vida ×1,45 (= 45675), dano ×1,15, velocidade ×1,08, recarga ×0,88.
7. STAB ×1,2 só se o Pokémon tem um tipo só e o golpe é desse tipo. O pinch ×1,35 abaixo de 1/3 da vida vale para `blaze` (fogo), `overgrow` (grama), `torrent` (água) e `swarm` (inseto). As outras habilidades aparecem pelo nome e não mudam número.
8. Textos de botão e de tela nascem em português do Brasil. Nomes de Pokémon e de golpe ficam como estão na Pokédex e nos arquivos de golpe (não traduzir 969 nomes).

## 3. O que não se deve fazer

- Não editar o jogo web. O export só lê `js/data` e `assets/pokemon`.
- Não desenhar folha à mão e não inventar Pokémon que não está na Pokédex.
- Não copiar shiny, Attack, Hurt, Faint, nem a pasta `9999`.
- Não fazer o teste de personalidade, nem trancar espécie atrás de conta. (O trancamento por posse, via gacha, entrou depois; ver seção 12.)
- Não colocar Endless, região, Hyper, Ultra, affix, login, loja, ranking.
- Não implementar a tabela de efetividade. Contato do selvagem continua sem tipo.
- Não reescrever a mecânica única de cada golpe (mina, meteoro, torreta, buff, estrela de fogo, etc.). Kind sem visual próprio dispara como projétil colorido pelo tipo. Ascuas, Lança-chamas e Giro de Fogo continuam nos scripts que já existem quando o id é `ember`, `flamethrower` ou `fire-spin`.
- Não renomear o nó `Charmander` da cena da run. Vários scripts procuram esse caminho. A espécie muda por dado, não pelo nome do nó.
- Não recolocar a faixa do HUD (contagem, tempo, vida) uma em cima da outra.
- Não deixar `:=` sem tipo. Não usar `class_name` novo como única forma de achar o script: quem chama no carregamento usa `preload`.
- Não fazer deploy, commit nem export de build.
- Não apagar o alvo de treino, o caminho, nem `data/walk_grid.bin`.

## 4. Arquivos que serão tocados

| Arquivo | Por quê | Task |
|---|---|---|
| `scenes/title.tscn` | Tela de título, modo e seletor | T1 T2 T10 |
| `scripts/title_screen.gd` | Fluxo das três telas | T1 T2 T10 |
| `scripts/run_config.gd` | Modo e dex escolhidos, autoload | T2 |
| `project.godot` | Cena principal e autoload | T1 T2 |
| `scripts/charmander.gd` | Stats, golpe inicial, STAB, pinch | T3 T6 T8 |
| `scripts/run_director.gd` | Evolução genérica, vida do Mewtwo, voltar ao título | T3 T7 T11 |
| `scripts/wild_enemy.gd` | Velocidade do modo | T3 |
| `scripts/xp_gem.gd` | XP do modo | T3 |
| `scripts/fire_vfx.gd` | Dano do modo no lugar do 1,15 fixo | T3 |
| `tools/export_roster.js` | Lê o web e grava JSON | T4 |
| `data/pokedex.json`, `data/evo.json`, `data/starters.json`, `data/moves.json`, `data/sprites_meta.json`, `data/abilities.json`, `data/type_color.json` | Saída do export | T4 |
| `tools/copy_sprites.js` | Copia Idle, Walk, Shoot, Charge | T5 |
| `assets/pokemon/<dex>/` | Folhas copiadas | T5 |
| `scripts/move_bag.gd`, `scripts/level_offer.gd` | Pool da espécie | T9 |
| `scripts/generic_move.gd` | Visual simples por kind | T8 |

Arquivos que não tocar: `scripts/flow_field.gd`, `scripts/world_gen.gd`, `scripts/clearing_map.gd`, `data/walk_grid.bin`, `scripts/training_dummy.gd`, qualquer `js/` do jogo web.

## 5. Tasks (ordem de implementação)

Fases:

1. Fase A — Título e modo: T1, T2, T3
2. Fase B — Dados e folhas: T4, T5
3. Fase C — Jogar com qualquer espécie: T6, T7, T8, T9
4. Fase D — Seletor e volta: T10, T11

Nada em paralelo. A cena da run e o `charmander.gd` aparecem em várias tasks; a seguinte lê o arquivo já mudado.

### Task T1 — Tela de título

- **Dependências:** nenhuma
- **Arquivos:** `scenes/title.tscn`, `scripts/title_screen.gd`, `project.godot`
- **Contexto para o implementador:** hoje F5 abre `slice_clearing.tscn`. O nó da run continua existindo. Esta task só coloca uma cena na frente.
- **Fazer:**
  1. Criar `title.tscn` com um `CanvasLayer`, fundo escuro `#142018`, título `Apokelypse`, botões `Jogar` e `Sair`.
  2. `Jogar` ainda não muda de cena (T2 abre o modo). Pode deixar o botão chamando um método vazio `open_modes`.
  3. `Sair` chama `get_tree().quit()`.
  4. Em `project.godot`, `run/main_scene` passa a `res://scenes/title.tscn`.
- **Não fazer:** não apagar `slice_clearing.tscn`. Não colocar Pokémon ainda.
- **Textos:** `Apokelypse`, `Jogar`, `Sair`.
- **Critérios de aceite:**
  - [x] F5 mostra o título, não o Charmander.
  - [x] Sair fecha o jogo.
- **Validação:** o binário em `/home/gustavo/Área de trabalho/Games/Godot/Godot_v4.7.2-stable_linux.x86_64` com `--headless --path /home/gustavo/godot-projects/apokelypse-2 --quit-after 20` não imprime `SCRIPT ERROR` nem `Parse Error`.

### Task T2 — Escolha de modo

- **Dependências:** T1
- **Arquivos:** `scripts/run_config.gd`, `scripts/title_screen.gd`, `scenes/title.tscn`, `project.godot`
- **Contexto:** os números estão na seção 2. Guardar num autoload para a run ler depois.
- **Fazer:**
  1. Autoload `RunConfig` com `mode` (`easy`, `normal`, `hard`), `dex` (int, padrão 4) e funções `spd_mul()`, `atk_mul()`, `xp_mul()`, `enemy_spd_mul()`, `boss_hp_mul()`, `boss_dmg_mul()`, `boss_spd_mul()`, `boss_cd_mul()` devolvendo os números da seção 2.
  2. Tela de modo com os três cartões e o texto de cada um. Fácil selecionado. **Continuar** guarda o modo e, até a T10, chama `change_scene_to_file("res://scenes/slice_clearing.tscn")` com dex 4.
  3. **Voltar** mostra de novo o título.
- **Não fazer:** não implementar Difícil com curandeiros. Não mostrar Endless.
- **Textos:** `Modo`, `Fácil`, `Normal`, `Difícil`, `Continuar`, `Voltar`, e as três frases da seção 2.
- **Critérios de aceite:**
  - [x] Os três cartões aparecem. Continuar no Fácil entra na run.
  - [x] Voltar não entra na run.
- **Validação:** headless `--quit-after 20` sem `SCRIPT ERROR`. Um script curto instancia `RunConfig` e confere Fácil `atk_mul() == 1.15` e Difícil `boss_hp_mul() == 1.45`.

### Task T3 — A run obedece o modo

- **Dependências:** T2
- **Arquivos:** `scripts/charmander.gd`, `scripts/wild_enemy.gd`, `scripts/xp_gem.gd`, `scripts/fire_vfx.gd`, `scripts/run_director.gd`, `scripts/mewtwo_boss.gd`
- **Contexto:** hoje o Fácil está fixo: velocidade 126, dano 1,15, XP 1,25, selvagem ×0,85, Mewtwo 23625, tiro 11,2 a cada 2,64 s, corpo 14,4, velocidade 84,48. Isso é a ficha do Charmander (105 e os números do chefe 96, 18, 14, 2,2) vezes o Fácil. Normal e Difícil têm de sair dessa conta, não de um segundo conjunto inventado.
- **Fazer:**
  1. `speed_base = spd_da_ficha * RunConfig.spd_mul()`. No Charmander a ficha é 105. Não multiplicar 126 de novo.
  2. `FireVfx.player_mul` usa `RunConfig.atk_mul()` no lugar da constante 1,15.
  3. O orbe usa `RunConfig.xp_mul()` no lugar do 1,25 fixo.
  4. `wild_enemy` usa `spd * RunConfig.enemy_spd_mul()`.
  5. Mewtwo: vida `int(35.0 * 900.0 * boss_hp_mul())`, contato `18.0 * boss_dmg_mul()`, velocidade `96.0 * boss_spd_mul()`, tiro `14.0 * boss_dmg_mul()` a cada `2.2 * boss_cd_mul()`.
  6. Fácil continua 23625. Normal 31500. Difícil 45675. Esses três números têm de aparecer se alguém imprimir a função, e o Fácil tem de continuar 23625 no cálculo, não numa constante solta que ignore o modo.
- **Não fazer:** não mudar o teto de 96 nem o relógio de 900 s.
- **Critérios de aceite:**
  - [x] Fácil mantém velocidade 126 no Charmander e vida 23625 no Mewtwo.
  - [x] Normal deixa a velocidade em 105 e a vida do Mewtwo em 31500.
  - [x] Difícil deixa a vida do Mewtwo em 45675.
- **Validação:** headless sem `SCRIPT ERROR`, mais o script do modo chamando as contas acima.

### Task T4 — Exportar a Pokédex, golpes e evoluções

- **Dependências:** nenhuma de código Godot. Fazer depois da T3 para não misturar com o modo.
- **Arquivos:** `tools/export_roster.js` e os JSON em `data/` listados na seção 4.
- **Contexto:** os arquivos web são JS com `G.DEX =`, `G.EVO =`, `G.STARTERS =`, `G.SPRITE_META =`, `G.MoveDefs[tipo] =`. Dá para lê-los num `node` com `vm.runInNewContext`, definindo `G = {}` antes, sem alterar o arquivo.
- **Fazer:**
  1. O script recebe a raiz do web `/home/gustavo/Work/personal/apokelypse` e grava em `data/` deste projeto.
  2. `pokedex.json`: as 969 fichas com os campos da seção 1. Não incluir o texto gerado de comentário.
  3. `evo.json`: um objeto por dex com `root`, `next`, `stage`, `len`, `at` (omitir `at` se não houver).
  4. `starters.json`: dex → golpe `start`.
  5. `moves.json`: cada golpe de cada `raw`, com `id`, `name`, `type`, `kind`, `cd`, `dmg` e o resto dos números, mais `ups` da escada do kind ou do `ladder`, `max_lvl`, `evo_needs`, `evo_mods`. A regra da escada é a de `applyMods` em `moves.js`: `count` soma, `dmg`/`cd`/`radius`/`speed`/`width`/`dur`/`size`/`life`/`rate`/`spread` multiplicam, o resto substitui. `cd` não desce de ×0,2.
  6. `sprites_meta.json`: só `Idle`, `Walk`, `Shoot`, `Charge` de cada dex que tenha essas chaves em `G.SPRITE_META[dex].a`.
  7. `abilities.json`: dex → id da habilidade do slot 0 (o primeiro string do array em `abilities.js`). Mais um mapa `pinch` com `blaze: fire`, `overgrow: grass`, `torrent: water`, `swarm: bug`.
  8. `type_color.json`: copiar `G.U.TYPE_COLOR` de `js/core/util.js`.
  9. O script imprime as contagens e termina com erro se a Pokédex tiver menos de 900 fichas ou se não existir o golpe `ember`.
- **Não fazer:** não formatar nome para português. Não gravar por cima de `data/walk_grid.bin` nem de `data/wild_easy.json`.
- **Critérios de aceite:**
  - [x] `node tools/export_roster.js` termina 0.
  - [x] Charmander na Pokédex tem hp 88 e spd 105.
  - [x] `evo.json` do dex 4 tem `at` 15 e `next` contendo 5.
  - [x] `ember` está em `moves.json` com `kind` `projectile` e quatro degraus.
- **Validação:** rodar o node e conferir essas três fichas com `node -e`.

### Task T5 — Copiar as folhas

- **Dependências:** T4
- **Arquivos:** `tools/copy_sprites.js`, `assets/pokemon/<dex>/`
- **Contexto:** a origem é `/home/gustavo/Work/personal/apokelypse/assets/pokemon/<dex>/`. O Godot só anima espécie que tem Idle e Walk. Shoot e Charge entram se existirem. Sem eles, o cast usa Idle.
- **Fazer:**
  1. Para cada dex de `pokedex.json`, se a origem tiver `Idle.png` e `Walk.png`, copiar esses dois e, se existirem, `Shoot.png` e `Charge.png`.
  2. Não copiar se o destino já tiver o mesmo tamanho em bytes.
  3. Pular dex `9999`.
  4. Imprimir quantas pastas foram copiadas.
  5. Rodar o Godot `--headless --import --quit` uma vez no fim. Não abrir cada PNG.
- **Não fazer:** não converter, não redimensionar, não apagar o que já existe de Charmander, Charmeleon, Charizard e Mewtwo se o arquivo for idêntico.
- **Critérios de aceite:**
  - [x] `assets/pokemon/1/Idle.png` e `Walk.png` existem (Bulbasaur).
  - [x] `assets/pokemon/4/Idle.png` continua existindo.
  - [x] O import termina sem `No loader found` ao carregar a Idle do dex 1.
- **Validação:** `node tools/copy_sprites.js` e o import. Um script Godot de uma linha `load("res://assets/pokemon/1/Idle.png")` não pode ser null.

### Task T6 — A run nasce da ficha escolhida

- **Dependências:** T3, T4, T5
- **Arquivos:** `scripts/charmander.gd`, `scripts/pmd_sprite.gd`
- **Contexto:** `use_line` já troca a folha se o dex não for 4. O dicionário `SHEETS` do dex 4 não pode ser apagado. `RunConfig.dex` diz quem jogar.
- **Fazer:**
  1. No `_ready` do jogador, ler `RunConfig.dex`. Achar a ficha em `pokedex.json` e a geometria em `sprites_meta.json`.
  2. `species`, `max_hp` e a velocidade base saem da ficha. A velocidade ainda multiplica `spd_mul()` do modo (T3). A vida atual começa cheia.
  3. Chamar `use_line` com Idle, Walk e, se existirem, Shoot e Charge. Se o dex for 4 e a geometria bater com `SHEETS`, pode continuar no caminho do dex 4. Não substituir `SHEETS` por JSON ruim.
  4. `mono_fire` deixa de ser fixo. Vira verdadeiro só quando `types.size() == 1`. O STAB ×1,2 só entra se esse único tipo for o tipo do golpe. Um Pokémon de dois tipos não leva STAB.
  5. Se a habilidade do dex estiver no mapa `pinch`, o ×1,35 vale para golpes daquele tipo com vida abaixo de 1/3. Fogo continua `Mar das Chamas` no HUD. Os outros três podem mostrar o id da habilidade (`overgrow`, `torrent`, `swarm`) sem traduzir o id. O rótulo visível pode ser a frase `Habilidade ativa` junto do id, frase inteira.
  6. Golpe inicial: `starters.json` se tiver, senão `startFor` da seção 1. Equipar só esse golpe, nível 1. Se o id for `ember`, `flamethrower` ou `fire-spin`, usar o comportamento que já existe. Qualquer outro id fica para a T8. Até a T8, se o golpe não for um desses três, equipar mesmo assim e não disparar nada (não inventar dano).
- **Não fazer:** não evoluir aqui (T7). Não abrir o seletor (T10). Testar mudando `RunConfig.dex` para 1 num teste.
- **Critérios de aceite:**
  - [x] Dex 4 continua Charmander, vida 88, velocidade 126 no Fácil, Ascuas.
  - [x] Dex 1 fica com vida 90 e velocidade `97 * 1,20` no Fácil, e a folha não é a do Charmander.
- **Validação:** headless sem `SCRIPT ERROR`. Script que sobe a cena com dex 1 e lê `species`, `max_hp` e `speed_base`.

### Task T7 — Evolução de qualquer linha

- **Dependências:** T6
- **Arquivos:** `scripts/run_director.gd`
- **Contexto:** `_begin_species` hoje só conhece 4, 5 e 6. `evo.json` tem o `at` e o `next`.
- **Fazer:**
  1. Ao subir de nível, se `evo.json` do dex atual tiver `at` e `level >= at` e esse `at` ainda não estiver em `evo_done`, evoluir para `next[0]` antes da carta.
  2. Vida máxima e velocidade base passam a ser as da ficha nova, vezes o modo na velocidade. A fração de vida atual se mantém.
  3. Trocar a folha com `use_line`. Atualizar o tipo único para o STAB e o pinch.
  4. Cartaz `X evoluiu para Y!` por 2,2 s, com os nomes da Pokédex.
  5. Se um salto de nível cruzar dois `at`, mostrar uma evolução, depois a outra, e só então a carta. Não evoluir duas vezes o mesmo `at`.
  6. Apagar os `if` fixos de Charmander, Charmeleon e Charizard. Eles têm de continuar verdadeiros porque os dados dizem isso, não porque o código cita o dex 4.
- **Não fazer:** não oferecer escolha quando `next` tem mais de um. Usar o primeiro. Não animar 90 partículas.
- **Critérios de aceite:**
  - [x] Charmander ainda evolui no 15 e no 40, com vida 96 e 105.
  - [x] Bulbasaur (dex 1, `at` 15 → 2) evolui no nível 15 para Ivysaur, vida 97.
  - [x] Uma espécie sem `at` não evolui no 15.
- **Validação:** headless e um script que força o nível 15 nos dex 4, 1 e num dex sem `at` (Mewtwo 150).

### Task T8 — Golpe genérico por kind

- **Dependências:** T6
- **Arquivos:** `scripts/generic_move.gd`, `scripts/charmander.gd`
- **Contexto:** o combate de fogo especial fica. O resto precisa sair da run sem copiar `combat-<tipo>.js`.
- **Fazer:**
  1. Se o golpe equipado é `ember`, `flamethrower` ou `fire-spin`, não mudar o que já dispara.
  2. Senão, ler `moves.json`. Disparar no `cd` do golpe vezes `cd_mul`.
  3. Kind `orbit`: usar o giro já existente, cor do tipo, `count`, `radius`, `dmg`.
  4. Kind `jet`: usar o cone já existente, cor do tipo, `dmg`, `radius`, `dur`.
  5. Kind `pulse`, `nova` ou `aura`: um anel da cor do tipo, raio do golpe ou 80 se não houver, dano do golpe.
  6. Qualquer outro kind, inclusive `melee`, `beam`, `dash`, `mine`, `meteor`: um projétil da cor do tipo, velocidade do golpe ou 310, dano do golpe, `count` tiros. Não é o visual final desse kind. É o fallback para a espécie poder jogar.
  7. O dano passa por `player_mul` (modo, STAB, pinch).
  8. Cor vem de `type_color.json`. Se faltar o tipo, usar `#cccccc`.
- **Não fazer:** não apagar o visual especial dos três ids de fogo. Não aplicar queimadura, veneno nem recuo.
- **Critérios de aceite:**
  - [x] Bulbasaur com `vine-whip` dispara alguma coisa que dá dano no alvo.
  - [x] Charmander com Ascuas continua com a brasa que cresce, não com o projétil genérico.
- **Validação:** headless sem `SCRIPT ERROR`. Script com dex 1 que chama o disparo uma vez e vê um nó de golpe na árvore.

### Task T9 — Cartas do pool da espécie

- **Dependências:** T4, T8
- **Arquivos:** `scripts/move_bag.gd`, `scripts/level_offer.gd`
- **Contexto:** a oferta hoje lista só os três de fogo. `poolFor` no web é: golpes cujo tipo está nos tipos do Pokémon, mais os de tipo normal, excluindo `kind == buff`.
- **Fazer:**
  1. `move_bag` carrega `moves.json` inteiro, não só `fire_moves.json`.
  2. Golpe novo na carta: até 8 candidatos do pool que ainda não estão na bolsa, peso 10 com vaga e 2 sem vaga. Continua o teto de 2 golpes.
  3. Melhoria e evolução de golpe usam `ups`, `max_lvl`, `evo_needs` e `evo_mods` do JSON. A regra de somar `count` e multiplicar `dmg`/`cd` permanece.
  4. Os status (Vigor, Potência, e o resto já escrito em `level_offer.gd`) continuam. `area`, `shots` e `syn_orbit` só entram se o kind da bolsa servir: `shots` se houver `projectile`, `syn_orbit` se houver `orbit`, `area` se houver `jet`, `orbit`, `pulse`, `nova` ou `aura`.
  5. Nome do golpe na carta é o `name` do JSON, sem traduzir.
- **Não fazer:** não oferecer buff. Não aumentar o teto de 2.
- **Critérios de aceite:**
  - [x] Com Bulbasaur, a carta pode oferecer um golpe de grama ou de veneno ou de normal, e não oferece Ascuas.
  - [x] Com Charmander, Ascuas ainda pode ser melhorada nos quatro degraus.
- **Validação:** headless sem `SCRIPT ERROR`. Script que monta a oferta com a bolsa do dex 1 e confere que todo id pertence ao pool.

### Task T10 — Seletor de Pokémon (substituída; ver seção 12)

> Esta task descreve o seletor original. O fluxo do jogo hoje passa pela Pokédex do título, e o passo 1 abaixo (abrir o seletor depois de Continuar) não vale mais. O `pokemon_picker.gd` continua no projeto, criado pelo `title_screen.gd`, mas nenhum botão o abre. O `tools/check_title_t10.gd` o abre à mão com `open_picker()`.


- **Dependências:** T1, T2, T5, T6
- **Arquivos:** `scripts/title_screen.gd`, `scenes/title.tscn`
- **Contexto:** a grade só lista dex que passaram na T5 (Idle e Walk no projeto). Ordem por número. Abas na ordem da seção 1, `gen` 1 a 9.
- **Fazer:**
  1. Depois de Continuar no modo, abrir o seletor em vez de ir direto para a run.
  2. Nove botões de geração. A grade mostra nome e `#dex`. Charmander começa selecionado quando a aba é Kanto.
  3. O painel lateral mostra nome, tipos, `Vida %d`, `Velocidade %d`, o nome do golpe inicial e o id da habilidade.
  4. A miniatura usa a Idle do dex, escala 2, filtro nearest, no quadro 0 da direção baixo (linha 0). Não precisa animar as 8 direções nesta tela.
  5. **Confirmar** grava `RunConfig.dex` e troca para `slice_clearing.tscn`.
  6. **Voltar** volta ao modo sem trocar de cena.
  7. Se uma geração não tiver ninguém com folha, a grade fica vazia e o texto é `Ninguém desta região tem folha ainda.` Confirmar fica desligado enquanto a seleção não tiver folha.
- **Não fazer:** não filtrar por “eu possuo”. Não mostrar shiny.
- **Textos:** `Escolha seu Pokémon`, `Confirmar`, `Voltar`, `Vida %d`, `Velocidade %d`, `Golpe: %s`, `Habilidade: %s`, e a frase da grade vazia. Nomes das regiões: `Kanto`, `Johto`, `Hoenn`, `Sinnoh`, `Teselia`, `Kalos`, `Alola`, `Galar`, `Paldea`.
- **Critérios de aceite:**
  - [x] Dá para escolher Bulbasaur e a run abre com ele (vida 90 no Fácil, velocidade 97×1,20).
  - [x] Voltar não começa a run.
  - [x] Charmander continua disponível e jogável como antes.
- **Validação:** headless sem `SCRIPT ERROR`. Script que chama o método de confirmar com dex 1 e vê `RunConfig.dex == 1`. O F5 visual desta tela fica para o dono: abrir, trocar a aba, confirmar.

### Task T11 — De novo volta ao título

- **Dependências:** T1, T10
- **Arquivos:** `scripts/run_director.gd`
- **Contexto:** `play_again` recarrega a cena da run e a espécie antiga continuaria. O jogador precisa poder trocar de modo e de Pokémon.
- **Fazer:**
  1. `play_again` despausa a árvore e troca para `res://scenes/title.tscn`.
  2. Não guardar o dex da run por cima do que o título ainda não confirmou. O título mostra de novo o modo e o seletor.
- **Não fazer:** não apagar `RunConfig` no meio da run. Só a próxima confirmação muda o dex.
- **Textos:** nenhum novo. O botão continua `De novo`.
- **Critérios de aceite:**
  - [x] Depois da derrota, De novo mostra o título, não o Charmander no meio do mapa.
  - [x] A árvore não fica pausada no título.
- **Validação:** headless sem `SCRIPT ERROR`. Script que chama `play_again` e vê `paused == false`.

## 6. Critérios de aceite globais

- [ ] F5 abre o título. Pokédex → escolher parceiro → Jogar → modo → run.
- [ ] Fácil com Charmander conserva vida 88, velocidade 126, Ascuas e Mewtwo com 23625.
- [ ] Bulbasaur joga, dispara o golpe inicial e evolui no nível 15.
- [ ] A grade não oferece espécie sem Idle e Walk.
- [ ] Normal e Difícil mudam a vida do Mewtwo para 31500 e 45675.
- [ ] Nenhum botão novo está em espanhol. Nomes de Pokémon e de golpe não foram traduzidos à força.
- [ ] Changelog, Discord e `lang-pt.js`: N/A. Isto não é o jogo web.

## 7. Validação final

1. `node tools/export_roster.js` e `node tools/copy_sprites.js`.
2. Godot `--headless --import --quit` e depois `--quit-after 30`. Sem `SCRIPT ERROR`.
3. F5, nesta ordem: título (Charmander de parceiro), Jogar, Fácil, Continuar, ver Ascuas. Morrer, De novo, ver o título. Na Pokédex, escolher outra espécie que já se possui como parceiro, Jogar, Continuar, ver outra folha.
4. Não rodar `tools/build.js` do web. Não enviar Discord.

## 8. Ordem e tamanho

- Ordem: T1 → T2 → T3 → T4 → T5 → T6 → T7 → T8 → T9 → T10 → T11.
- Nada em paralelo.
- Tamanho: T1 S, T2 M, T3 M, T4 L, T5 L, T6 M, T7 M, T8 L, T9 M, T10 L, T11 S.
- T5 é L por causa do volume de arquivos e do import, não por decisão de arte.

## 9. Riscos e regressões

| Risco | Por que pode acontecer | Como o implementador evita / testa |
|---|---|---|
| F5 não entra mais na run | A cena principal mudou | O título tem Continuar até a run. Testar os dois caminhos |
| Charmander perde a folha | `SHEETS` foi substituído | Não editar `SHEETS`. Testar dex 4 no primeiro frame |
| Velocidade 126 aplicada duas vezes | Alguém multiplica o modo em cima de 126 | A base é a `spd` da ficha. 105 × 1,20 = 126 só no Fácil |
| Mewtwo fica 23625 no Difícil | A constante antiga ficou | A vida sai de `35 * 900 * boss_hp_mul()` |
| Import trava ou falta loader | Milhares de PNG novos | Um `--import` só, no fim da T5 |
| Carta oferece golpe de outro tipo | O pool não filtrou | O teste da T9 recusa id fora do pool |
| HUD volta a se sobrepor | Label novo no mesmo canto | Contagem, tempo e vida continuam em três colunas |
| `De novo` nasce pausado | `paused` não foi limpo | T11 confere `paused == false` |

## 10. Decisões já tomadas

- A tela não tem teste de personalidade. A escolha é direta, com os iniciais no meio da geração deles, sem fila especial além de Charmander começar marcado.
- ~~Toda espécie com Idle e Walk é jogável, sem conta e sem gacha.~~ Revisto em 2026-11-29: é jogável quem tem Idle e Walk **e** está em `RunConfig.owned` (seção 12).
- Quando a evolução tem mais de um `next`, entra o primeiro.
- Kind sem visual próprio usa projétil colorido. Os três ids de fogo já feitos não passam por esse fallback.
- Só quatro habilidades mudam dano: blaze, overgrow, torrent, swarm. As outras aparecem no painel e não alteram número.
- Não há tabela de efetividade neste plano.
- Nomes de Pokémon e de golpe ficam no texto original dos dados. A interface em volta é português do Brasil.
- O nó do jogador continua se chamando `Charmander`.

Nada ficou em aberto que mude o escopo. Se o dono quiser a mecânica única de um tipo inteiro, ou o teste de personalidade, é outro plano.

## 11. Prompt curto para o modelo implementador

Implemente o plano em `docs/plans/2026-11-28-titulo-e-elenco.md` do repositório `/home/gustavo/godot-projects/apokelypse-2`, na ordem da seção 8. Não saia da seção 3. Não edite o jogo web; o export só lê. Feche os critérios de aceite de cada task antes da próxima. Textos de botão e de tela em português do Brasil. Não traduza os nomes da Pokédex. Não faça deploy nem commit a menos que eu peça. Fácil com Charmander tem de continuar com velocidade 126 e Mewtwo em 23625.

## 12. Revisão 2026-11-29 — parceiro pela Pokédex

Desvio intencional, decidido pelo dono depois da implementação: o fluxo do título passou a seguir o do jogo web (`G.DB.save.partner`), com o parceiro escolhido na Pokédex, e não num seletor depois do modo.

- **Fluxo atual:** título (mostra o parceiro) → **Pokédex** → `Escolher como parceiro` → volta ao título → **Jogar** → modo → **Continuar** → `slice_clearing.tscn`.
- **Código:** `scripts/pokedex_ui.gd` → `_choose()` chama `RunConfig.choose_partner(dex)` e emite `partner_changed`. `scripts/title_screen.gd` → `_refresh_partner()` redesenha o parceiro, e `confirm_mode()` grava o modo e troca direto para a run.
- **Posse:** `choose_partner` só aceita dex em `RunConfig.owned` (começa com `[4]`). Espécies novas entram por `grant()`, vindo do gacha (`gacha_ui.gd`). Sem posse, a Pokédex mostra `Ainda não o tem`. Isso substitui a decisão “toda espécie com Idle e Walk é jogável”.
- **Seletor antigo:** `scripts/pokemon_picker.gd` segue instanciado pelo `title_screen.gd`, mas sem caminho no jogo até ele. Só o `tools/check_title_t10.gd` o exercita. Removê-lo, ou religá-lo, é decisão à parte.
- **Testes:** `tools/check_title_t2.gd` cobre modo → run. `tools/check_title_t10.gd` cobre o seletor aberto à mão. Não há check para a escolha de parceiro na Pokédex.
