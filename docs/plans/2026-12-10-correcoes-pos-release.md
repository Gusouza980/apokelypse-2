# Correções pós-release v0.1.0 (8 itens)

## Pedido original
Oito problemas achados jogando o executável da release: (1) shiny sem visual shiny no gacha, na Pokédex e na partida;
(2) árvores balançam rápido demais ao andar para cima/baixo; (3) controles do menu de pausa estouram o container;
(4) vencer a Floresta libera todos os locais de Kanto; (5) botão Difícil ainda fala do Mewtwo; (6) o gacha não mostra a
trait de cada Pokémon e o resultado da tiragem de 10 precisa de mais informação; (7) gacha sem som; (8) menus sem som,
inclusive ao completar missões. Regra do dono: validar só o necessário em cada item e rodar a suíte completa **uma vez no fim**.

## Resultado visível ao jogador
Shiny aparece como shiny nos três lugares; árvores com balanço calmo em qualquer direção; configurações com rolagem;
Kanto abre em sequência (com os locais opcionais); texto do Difícil correto; tiragem de 10 legível, com trait, bola, IV e
shiny por Pokémon; gacha, menus e missões com som.

## Fora de escopo
Calibragem (K8), Android, novos sons autorais além dos já existentes em `assets/audio/sfx`, mudança de balanceamento.

## Diagnóstico até agora (só leitura)
- **1 Shiny.** O código parece certo (`PokemonSprites.sheet_path` troca para `assets/pokemon/<dex>/s/`, `data/shiny_species.json`
  tem 955 espécies, as folhas existem, diferem das normais e estão dentro do `.pck`). Então a causa não está nos dados:
  precisa ser **reproduzida no build exportado** (e no editor) antes de mexer. Suspeitas: o gacha/Pokédex/partida chegam ao
  sprite por um caminho que ignora `shiny` (cache `_tex_cache` por dex em `gacha_ui.gd`, o toggle `_view_shiny` da Pokédex,
  `body_sprite.shiny` em `charmander.gd`), ou algo exclusivo do export (carga de `.ctex`/`ResourceLoader.exists`).
- **2 Árvores.** `shaders/tree_sway.gdshader` usa `TIME` e `origin` (posição do nó). Nada óbvio depende da direção; precisa de
  captura em movimento vertical vs horizontal. Suspeitas: árvores reposicionadas por quadro (wrap do mapa) mudando
  `tree_cell`/fase; amostragem sub-texel (`fwidth`) cintilando com a câmera em y fracionário.
- **3 Controles.** `pause_page_settings.gd`: a coluna direita (`right`, VBoxContainer) empilha HUD, 4+ volumes e a lista
  `CONTROLS` sem rolagem. Solução: `ScrollContainer` na coluna direita (ou só na seção Controles), com foco por
  teclado/controle rolando junto.
- **4 Progressão.** `data/regions.json`: todos os locais têm `requires.sites = [viridian_forest]`. Basta redesenhar os
  `requires` (a trava e o texto "Antes, vença: X" já existem em `Regions.lock_reason`).
- **5 Texto.** `region_map_ui.gd:21` (`MODE_TEXTS.hard`): "O Mewtwo entra na forma mais dura."
- **6 Gacha, trait.** `_build_grid()` (10 casas de 168 px) já tem um selo de trait (`SeloTrait`, 8 pt, 94×17 px), pequeno
  demais e sem o efeito; na tiragem única a trait só aparece no rótulo central.
- **7 e 8 Som.** `gacha_ui.gd` não tem nenhuma chamada `Sfx.*`; `title_screen.gd` e `pause_tabs.gd` também não; o
  `camp_menu.gd` tem 3. Os sons existem (`click`, `hover`, `confirm`, `select`, `back`, `error`, `buy`, `ball`, `shake`,
  `chest`, `shiny`, `shiny_get`, `levelup`, `coin`...). O diário (`journal.gd`) mostra o aviso de missão sem som.

## Passos

### 1. Shiny (diagnóstico primeiro)
1. Reproduzir: script de captura que sorteia um shiny (`GachaRoll`) e mostra as três telas; conferir o caminho do sprite
   usado em cada uma e rodar o mesmo no build de debug exportado (`--export-debug`).
2. Corrigir a causa raiz (sem remendo por tela) e cobrir com um check que falha se algum dos três caminhos usar a folha
   normal para um shiny.
3. Validar: o check novo + captura dos três lugares. Sem suíte.

### 2. Árvores
1. Capturar quadros em movimento horizontal e vertical; medir o deslocamento por quadro das copas.
2. Corrigir (fase estável por árvore, câmera/posição arredondada, ou amplitude/frequência) e comparar antes/depois.
3. Validar: capturas + estresse (`stress_horde`, 2 rodadas, `--fixed-fps 60`) só se mexer no shader do cenário em lote.

### 3. Controles na pausa
`ScrollContainer` na coluna direita de `pause_page_settings.gd` (barra visível, rolagem por roda/teclado/controle, foco
rolando junto). Validar: captura em 1280×720 com a lista cheia; `check_pause*` da área.

### 4. Progressão de Kanto (proposta, ajustável)
Cadeia principal, cada ginásio exige o anterior; opcionais abrem junto com o ginásio indicado:

| Local | Requer |
|---|---|
| Floresta de Viridian | — |
| Ginásio de Pewter | Floresta |
| Monte Lua (opcional) | Pewter |
| Ginásio de Cerulean | Pewter |
| Ginásio de Vermilion | Cerulean |
| Torre Pokémon (opcional) | Vermilion |
| Ginásio de Celadon | Vermilion |
| Esconderijo Rocket (opcional) | Celadon (pedido do dono) |
| Ginásio de Fuchsia | Celadon (pedido do dono: abre junto com o Esconderijo) |
| Ginásio de Saffron | Fuchsia |
| Ginásio de Cinnabar | Saffron |
| Ginásio de Viridian | Cinnabar + 7 insígnias |
| Caverna Cerúlea | Viridian + 8 insígnias |

Os opcionais não travam ninguém. Saves existentes: quem já venceu locais mantém o progresso; o que passa a ficar fechado
é só o que ainda não foi vencido (conferir a migração: um local vencido nunca volta a ficar travado). Validar:
`check_regions_k0` + `check_regions_map_k1` + checks de dados K2–K7 (eles assumem a ordem livre; ajustar) e captura do mapa.

### 5. Texto do Difícil
Trocar por um texto sobre o que o Difícil realmente faz (inimigos mais fortes e o bônus de recompensa; conferir os números
em `RunConfig`/`Balance`, sem inventar). Validar: leitura do texto na captura do mapa.

### 6. Tiragem de 10 do gacha (trabalho visual, vai para subagente Opus 5.5, esforço médio)
Redesenhar as casas: sprite menor, e por casa mostrar nome, bola, IV, shiny e a **trait** (nome na cor da raridade,
efeito curto e "NOVA"/"JÁ TINHA"). Ao focar/selecionar uma casa, um painel de detalhe lateral/inferior com o texto completo
da trait e o botão de manter/trocar. Manter a regra atual de escolha (quem fica) e o foco por teclado/controle. Validar:
check do gacha + capturas com tiragem de 10 com traits de todas as raridades e um shiny, em 1280×720.

### 7. Som no gacha
Ligar: manivela (`CLICK`/`shake`), cápsula caindo (`BALL`), abertura por raridade (`CHEST` nas raras), shiny (`SHINY` e
`SHINY_GET`), revelar cada casa da tiragem de 10 (`SELECT`), escolher/manter (`CONFIRM`), erro/sem fichas (`ERROR`).
Validar: contar as chamadas por um check (som é desligado em headless: expor um contador testável) e escuta manual do dono.

### 8. Som nos menus e nas missões
Um gancho único e central em vez de editar tela por tela: o `AudioDirector` (autoload) observa botões novos na árvore
(`node_added`) e liga `HOVER` (foco/mouse), `CLICK`/`CONFIRM` (pressed) e `BACK`; telas com som próprio podem desligar o
automático. O aviso do diário (`Journal._queue_toast`) toca um som de conquista (`levelup`/`coin`, sem repetir a cada
quadro). Validar: check que instancia um menu e confere o disparo; escuta manual do dono.

## Ordem sugerida
4, 5, 3 (rápidos, dados/UI) → 8, 7 (som, o 8 prepara o gancho do 7) → 1, 2 (diagnóstico) → 6 (subagente) → suíte completa
uma única vez → commit (e nova release, se o dono quiser).

## Critérios de aceite
- Shiny sorteado aparece com a folha shiny no gacha (sorteio e tiragem de 10), na ficha da Pokédex e na partida.
- Andar em y por 10 s: copas com amplitude e frequência iguais às de andar em x (medido em captura).
- Controles da pausa rolam e nada passa da borda do papel em 1280×720.
- Num save novo só a Floresta está aberta; vencer cada local abre exatamente o da tabela.
- O texto do Difícil não cita o Mewtwo.
- Cada Pokémon da tiragem de 10 mostra nome, bola, IV, shiny e trait sem abrir nada; o detalhe mostra o efeito.
- Gacha, menus e o aviso de missão tocam sons; a suíte completa passa.

## Perguntas em aberto
1. A tabela do item 4 está certa? (principalmente Torre Pokémon depois de Vermilion e Monte Lua depois de Pewter)
2. No item 6, a escolha de manter/trocar continua por Pokémon como hoje, ou muda?

## Registro itens 1, 6 e 7

### 1. Shiny: causa raiz
Reproduzido com `tools/check_shiny_paths.gd` (sorteia um brilhante pelo `GachaRoll` com chance 1 e save em memória e lê a folha
de cada lugar), no editor e com o pacote exportado (`--export-debug "Linux"` → `godot --main-pack apk.pck --script ...`; o binário
exportado com `--script` trava sem saída, por isso o pacote foi rodado pelo executável do editor). Achados:
- **O caminho da folha estava certo no gacha** (×1, ×10 e a melhor no centro usam `assets/pokemon/<dex>/s/`), no editor e no
  pacote exportado. Nada exclusivo do export (`ResourceLoader.exists`, `.ctex`, `load_threaded_request`) falhava.
- **Causa 1 (gacha e Pokédex): os shaders elevavam a folha ao quadrado.** `gacha_reveal.gdshader` e `shiny_glint.gdshader` faziam
  `texture(TEXTURE, UV) * COLOR` no `fragment()`, mas ali o `COLOR` já vem multiplicado pela textura. Resultado: cor², folha
  escura e saturada. Medido na captura do Diglett brilhante: corpo `af6a4d` saía `782c17` (= 0,686² etc.), vermelho-marrom,
  quase igual ao Diglett normal (`a75f1f`). O brilho da Pokédex (`shiny_glint`) só entra na versão brilhante, então a versão
  normal saía certa e a brilhante "parecia a normal". Correção: o modulate do nó passa a ser lido no `vertex()` (varying),
  como `tree_sway`/`enemy_shot` já faziam. Vale também para o inimigo selvagem brilhante (mesmo shader).
- **Causa 2 (Pokédex e partida): o brilhante só aparecia se o jogador ligasse.** `partnerShiny` era um liga/desliga único, falso
  por padrão; a ficha só abria brilhante para o parceiro com ele ligado, e a partida só usava a folha brilhante com ele ligado.
  Quem tirava um brilhante não o via em lugar nenhum fora do gacha. Correção num ponto só (`SaveGame.plays_shiny(dex)`):
  quem tem o brilhante joga e é visto com ele, salvo se escolheu a versão normal para a linha (`shinyOff`: raiz → true).
  `partner_shiny()`, a ficha da Pokédex (`_view_shiny` inicial), acampamento, HUD, pausa e melhorias leem dali. Ganhar um
  brilhante novo tira a linha de `shinyOff`. Migração: `partnerShiny` sai do save (saves antigos passam a ver o brilhante).
- A miniatura da lista da Pokédex continua a normal com a marca ✦ (como o check S7 pede); só a ficha mudou.

### 6. Tiragem de 10
Casas de 192×214 (eram 176×210 com sprite de 112 px): sprite de 64 px; em cada casa a bola (ícone e nome na cor), a nota do IV,
a estrela do brilhante, o nome (dourado no brilhante), a situação (NOVO!/BRILHANTE!/+moedas) e o IV (ATUAL/MELHOR!), e a faixa
da trait (borda e nome na cor da raridade, raridade, NOVA!/JÁ TINHA e o efeito curto em até 2 linhas; nome longo perde o
"Emblema" da frente; sem trait, "SEM TRAIT" apagado). Embaixo, o painel `DetalheDaCasa` mostra a casa com foco (teclado,
controle ou mouse): bola, IV (com o seu, se repetido), moedas, o que Enter faz e a trait inteira (raridade, NOVA/JÁ TINHA, nome
e efeito completo). Casas opacas; ao abrir o cartão a grade escurece em vez de ficar transparente; anel de foco por fora da
moldura. Regra de escolha inalterada. Capturas: `docs/gacha-tiragem-10.png`, `-detalhe.png`, `-cartao.png` (1280×720,
`tools/capture_gacha_traits.gd`).

### 7. Som do gacha
`Sfx.record`/`Sfx.counts`: contagem por efeito em `Sfx.ui` para os checks (um bool fora do laço quente). Ligados: manivela
(3× `CLICK`), cápsula caindo (`BALL`, também as 10 da tiragem), tremor (`SHAKE`), abertura (Poké `SELECT`, Super `CONFIRM`,
Ultra/Master `CHEST`, Master + `LEVELUP`), brilhante (`SHINY` na abertura, `SHINY_GET` com o selo dourado), cada casa do ×10
(`SELECT`, `CHEST` nas raras, `SHINY`), moedas dos repetidos (`COIN`), escolher no cartão (`CONFIRM`), sem tickets (`ERROR`).
Botões comuns sem hover/click próprios (fica com o gancho global do AudioDirector).

### Verificação
- Checks novos: `check_shiny_paths` (3 lugares + shaders sem `* COLOR` no fragment), `check_gacha_sfx`. Atualizados:
  `check_shiny_s2` (padrão ligado, `shinyOff`, migração), `check_trait_ui` (casas novas e painel).
- `tools/run_checks.sh gacha shiny trait pokedex save_t evolution_iv_shiny title_t1 camp_t5 camp_t7 trainer_ui ivs_t1`: 42 checks;
  41 passaram de primeira, `check_trait_ui` falhou pelo layout antigo e passou depois de atualizado (rodado sozinho).
- Capturas conferidas: `docs/shiny-tres-lugares.png` (gacha, ficha da Pokédex sem clicar e partida, com as folhas normal e
  brilhante de referência) e as três da tiragem de 10.
- **Não verificado:** escuta dos sons (headless não toca; só a contagem); o binário exportado rodando `--script` (trava sem
  saída; usei o pacote exportado pelo editor); a suíte completa (fica para o fim). Outros shaders com o mesmo padrão
  `texture * COLOR` no fragment (ex.: `kecleon_hue`, `moltres_body`, `mew_glow_pulse`, `mega_dither`, `loading_logo`) ficaram
  fora do escopo e podem ter o mesmo escurecimento.


## Registro itens 2 e 3

### 2. Árvores: não reproduzido (shader sem mudança)
Medição com `tools/capture_tree_sway.gd` (novo), `--fixed-fps 60`, 1920×1080 (ajuste salvo), bosque a leste (tile 33,−12),
8 copas, a câmera andando a 126 px/s (velocidade do Charmander) só em x, só em y e na diagonal. Cada trajeto roda com
`sway_px = 0` (referência) e com o balanço normal nos mesmos pixels de câmera; repetir a rodada dá números idênticos. A coluna
do desvio é do shader original; as outras foram medidas com a variante (a) abaixo e repetidas iguais com a (b).

| caso | velocidade da copa (px de tela/quadro) | desvio calculado no shader (px de arte/quadro) | tremor com / sem balanço |
|---|---|---|---|
| parado | 0,021 | 0,0114 | 0,57 / 0,13 |
| só x | 0,025 | 0,0157 | 1,56 / 1,26 |
| só y | 0,031 | 0,0107 | 1,71 / 1,09 |
| diagonal | 0,032 | 0,0160 | 1,39 / 1,31 |

- O desvio que o próprio shader calcula (sonda: fase e `off_x` pintados na copa) anda ~0,7–1 px de arte por segundo nos
  quatro casos, e a fase `ph` nunca trocou andando em x ou y: o balanço em y é tão calmo quanto em x.
- Com HD-2D (`--hd2d`): tremor x 1,80/1,61, y 2,00/1,46. Com o jogador andando de verdade pelas teclas (`--live`, física,
  clareira inicial): x 1,56/1,37, y 1,09/1,15. Nenhum caso mostra o balanço acelerando em y; faixas ampliadas da copa quadro
  a quadro (`--out`) também não.
- Suspeitas testadas e descartadas pela medição: (a) `tree_cell = floor(origin·0,125 + 0,5)` cai exatamente na borda da célula
  em y (pé em 32·ty + 28 → 4·ty + 4,0), e o erro do snap de transform poderia trocar a fase: trocado para `+ 0,75`, zero trocas
  de fase antes e depois; (b) desvio calculado por pixel da tela em vez de por texel (escadinhas mudando com a fase sub-texel
  da câmera): calculado por texel, números iguais aos de antes. Como nada mudou na medição, as duas mudanças foram
  **revertidas** (regra 1.6: sem número, não complica o shader). Árvores não são reposicionadas por quadro (pool só troca nas
  vagas que saem da janela) e a câmera não tem suavização.
- Por isso o estresse não foi rodado (o shader e o cenário em lote ficaram como estavam).
- **Não verificado / em aberto:** o jogo em tempo real com monitor acima de 60 Hz (física a 60 Hz e desenho mais rápido) e em
  outros locais. Ler a tela a cada quadro em tempo real derruba o FPS, então essa condição não dá para medir com a ferramenta.
  Para reproduzir: em que local, com Clássico ou HD-2D, qual taxa do monitor/FPS, e se possível um vídeo curto. Com isso a
  ferramenta mede o caso exato.

### 3. Controles na pausa
- `scripts/pause_page_settings.gd`: a coluna da direita (HUD e som + Controles) está num `ScrollContainer` (`Rolagem`) sem
  barra horizontal, com `follow_focus`; barra de 10 px no papel (trilho `WELL` com borda `WELL_EDGE`, pegador `SOFT`, `HEAD`
  no hover e `INK` arrastando). Roda do mouse por cima da coluna rola. No foco por setas: o primeiro item da coluna leva a
  rolagem ao topo (título "HUD e som" à vista) e o último (Efeitos) ao fim, mostrando a lista de controles, que não tem foco.
  Alavanca direita do controle rola a coluna (o menu de pausa ainda não navega por controle; isso ficou como está).
- A coluna da esquerda também passava do papel (página 399 px num espaço de 380): o texto de abertura virou uma linha só
  ("Ficam neste computador e valem na hora.") e o espaçamento das linhas caiu de 8 para 6 px. Página agora com 380 px.
- `tools/capture_pause_settings.gd` (novo) confere que a página e a rolagem cabem no papel e que o foco no último volume rola
  até o fim, em 1280×720 e 1920×1080; captura em `docs/pausa-configuracoes.png` (topo | fim, 720p em cima, 1080p embaixo).
- `tools/check_pause_menu.gd`: confere a rolagem (segue o foco, volumes dentro dela, sem rolagem horizontal).
- Checks: `tools/run_checks.sh pause hud_size visual_style resolution enemy_attack_visuals` → 5/5.
- **Não verificado:** rolagem com controle físico (sem controle aqui); a 1080p o layout é o mesmo esticado (stretch
  `canvas_items`), conferido pela captura.
