# Plano: tela inicial nova, "Acampamento"

- Data: 2026-11-29
- Pedido original (dono): "Agora vamos dar uma pausa na run e começar a trabalhar na página
  inicial, que hoje está bem crua e inspirada no jogo antigo. Quero dar uma repaginada total, pois
  o layout dessa tela era muito voltada a um browser game. Quero que você me ajude a pensar em um
  layout novo, com bastante identidade, já pensando em tudo o que temos na tela inicial do outro
  jogo (pokedex, configurações, lojas, melhorias, ranking, etc)". Entre três conceitos, o dono
  escolheu **A + C**: o acampamento vivo como cenário, com a barra de abas de console por cima.

## Resultado visível ao jogador

- A tela inicial é um acampamento de sobreviventes, à noite, numa clareira em pixel art. Fica no
  mesmo mundo da run: grama, árvores e rochas da clareira.
- No centro há uma fogueira acesa, que é o lugar de **Jogar**:
  - a luz da fogueira tremula e ilumina o chão, as tendas e o parceiro;
  - sobem brasas e fumaça.
- O parceiro escolhido fica ao lado do fogo, em idle, com o nome, os tipos e as estrelas numa
  placa de madeira.
- Em volta da fogueira, cada pilar do menu é um lugar do acampamento.
- Na borda da mata, de vez em quando, piscam pares de olhos. É o apocalipse lá fora, só como
  ambientação.
- **Barra de abas** no topo: `Jogar · Coleção · Progresso · Mercado · Diário`.
  - Com Q/E, LB/RB ou clique, a câmera desliza até o lugar da aba.
  - O painel da aba abre à direita, sobre o cenário escurecido.
  - Setas ou analógico escolhem os itens. Enter/A confirma e Esc/B volta.
  - A engrenagem de **Ajustes** fica no canto superior direito.
- Rodapé com as dicas de controle do dispositivo em uso (teclado ou controle) e as moedas e
  ingressos.
- Lugares de pilares que ainda não existem aparecem fechados: tenda amarrada e placa "Em breve".
  Não abrem nada.

## Fora de escopo

- **Saves em disco.** Hoje tudo vive em `RunConfig`, só na memória.
  - O painel de recordes e estatísticas (runs, melhor tempo, melhor nível e derrotados, como em
    `menu.js:107`) fica para a fatia de persistência.
  - Nesta fatia o painel de Jogar mostra só o que já existe: modo, 15:00 e o Mewtwo, Kanto aberta.
- **Conteúdo dos pilares novos:** Melhorias, Maestria, Pesquisa, Lojas Kecleon e Mimikyu, Mochila,
  Personalização, Missões e Conquistas. Cada um é uma fatia própria.
- **Amigos, Ranking online, contas e Firebase** (`CLAUDE.md` 2.4).
  - Ranking vira **Recordes locais** no Diário, quando existir save.
- Áudio e música: o port ainda não tem áudio.
- Ciclo de dia e noite, clima e eventos sazonais (o banner da Mimikyu e o evento da semana).
- Novo visual do Pokédex e do Gacha por dentro. Eles só passam a abrir a partir do acampamento.

Regras: `CLAUDE.md` 1.1 (a tela é toda de nós únicos, sem massa), 1.5 (VFX no GL Compatibility),
1.6 (medir), 2.2 (fidelidade ao que a tela do web oferece) e 3 (verificar).

## 1. O que a tela inicial do web tem (fonte)

| Peça | Arquivo | Como é |
| --- | --- | --- |
| Navegação | `js/ui/shell.js:5-19` | barra lateral com 13 entradas e Ajustes: Jogar, Pokémon, Melhorias, Maestria (`0 / 540`), Investigação (`0 / 144`), Gacha, Loja Kecleon, Loja Mimikyu (só na temporada), Mochila, Personalização, Missões, Amigos e Ranking |
| Subtítulos | `shell.js:37-52` | cada entrada tem uma linha de estado (ex.: Pokémon `possuídos / total · N shiny`, Missões `N prêmios por pegar` em dourado) |
| Fundo | `index.html` `#menu-bg-video` | vídeo `assets/videos/opening.mp4` em loop, escurecido |
| Parceiro | `menu.js:74-79` | sprite `lively`, escala 4, cor do palco = cor do 1º tipo (azul `#9ae6ff` se shiny), nome, chips de tipo, estrelas de raridade e slots de traço |
| Shiny/skin | `menu.js:80-95` | seletor Normal/Shiny no próprio cartão (só aparece se o jogador tem o shiny) e seletor de skin |
| Jogar | `index.html` `#menu-play-cta` | botão dourado "Selecionar dificuldade" que leva a `scr-diff` (`diff-ui.js`) |
| Estatísticas | `menu.js:107-110` | runs, melhor tempo, melhor nível e derrotados |
| Evento | `menu.js:63-71`, `:134-150` | faixa sazonal (Mimikyu) e evento da semana (Koffing contra Cresselia) |
| Ajustes | `js/core/settings.js:4-21` | abas Som, Gráficos, Controles e Conta. Chaves: `quality` (`auto/high/mid/low`), `dmgNumbers`, `calm` (menos tremor e flashes), `gachaAnim`, `fps`, `gamepad`, `padRumble`, `skillOpacity` (0..1) |

O que o port já tem (`scripts/title_screen.gd`, 548 linhas):
- barra lateral com Jogar, Pokédex e Gacha, mais o botão Sair;
- logo duplicado;
- cartão do parceiro (`_refresh_partner`, animado pela folha `Idle`);
- painel fixo de texto;
- seletor de modos (`_build_modes`: Fácil, Normal e Difícil);
- `pokemon_picker.gd`, `pokedex_ui.gd` (sinais `partner_changed` e `closed`) e `gacha_ui.gd`
  (`closed` e `refresh()`).

O estado fica em `RunConfig`: `mode`, `dex`, `owned`, `tickets` e `tickets_ten`.

## 2. Pilares (arquitetura da informação)

As 14 entradas do web viram 5 abas e mais Ajustes:

| Aba | Lugar no acampamento | Conteúdo (web) | Nesta fatia |
| --- | --- | --- | --- |
| Jogar | fogueira e parceiro | dificuldade, eventos | **funciona**: parceiro, modos, Partir |
| Coleção | livro (Pokédex) e máquina de gacha | Pokémon, Gacha, Personalização | **funciona**: abre `pokedex_ui` e `gacha_ui` |
| Progresso | tenda de pesquisa e bigorna | Melhorias, Maestria, Investigação | fechado ("Em breve") |
| Mercado | tenda do Kecleon e mochila | Kecleon, Mimikyu, Mochila | fechado |
| Diário | mural de recados | Missões, Conquistas, Perfil, Recordes | fechado |
| Ajustes (⚙) | — | Som, Gráficos, Controles | **funciona**: tela cheia, contador de FPS, números de dano, Sair do jogo |

Ajustes só leva chaves que o port já consegue honrar. As outras entram quando o sistema existir.

## 3. Decisões técnicas

- **Cena.** `scenes/title.tscn` vira o acampamento com duas camadas:
  - um `Node2D` de mundo, com `Camera2D` e o cenário;
  - um `CanvasLayer` de UI, com a barra de abas, os painéis e o rodapé.
- **Responsabilidades separadas** (`CLAUDE.md` 3):
  - `camp_scene.gd`: cenário, luz e lugares;
  - `camp_menu.gd`: abas, foco, painéis e entrada;
  - `title_screen.gd`: só a orquestração e a troca de cena.
- **Cenário.** Reaproveitar a arte e os shaders do visual novo da clareira (sessão
  `2026-11-29-visual-cenario.md`): chão, grama ao vento, árvores e rochas.
  - Não duplicar shader. Se um shader estiver preso ao mapa da run, extrair para um recurso
    compartilhado.
- **Arte nova** (tendas, fogueira, toras, livro, máquina de gacha, bigorna, mural e placas):
  - pixel art com `PX = 2`, na paleta do Bosque Umbrío (`tiles.js:13`), contorno escuro como as
    árvores;
  - gerada por um script de ferramenta, `tools/paint_camp.gd`, em `assets/camp/*.png`, para poder
    ajustar e regenerar;
  - se o dono preferir arte feita à mão, os PNGs são trocáveis com o mesmo nome e tamanho.
- **Noite e fogo:**
  - `CanvasModulate` azul-escuro;
  - um `PointLight2D` na fogueira, com energia e escala tremulando por ruído com seed;
  - `GPUParticles2D` de brasas (`assets/vfx/ember.png`) e de fumaça (`smoke.png`);
  - tudo no GL Compatibility.
  - Luzes extras (lampião em cada tenda aberta) só se a medição deixar.
- **Foco e câmera.** Cada aba tem um ponto de câmera. Na troca, um `Tween` de posição e zoom de
  0,45 s com ease out. O lugar focado ganha contorno claro (shader de outline, 1 px de arte).
  - Mouse: passar sobre um lugar o destaca, e clicar troca a aba.
- **Entrada.**
  - Ações novas no `InputMap`: `ui_tab_prev` (Q, LB), `ui_tab_next` (E, RB) e `ui_settings`
    (F1, Start).
  - Navegação nos painéis pelos `focus_neighbor` do Godot.
  - O rodapé troca as dicas ao detectar o último dispositivo usado.
- **Olhos na mata:** no máximo 6 pares, posições por RNG com seed. É um único `Node2D` com `_draw`,
  não um nó por par.
- **Compatibilidade com os checks.** `check_title_t1..t11` usam:
  - `$Nome`, `$Jogar`, `$Sair`;
  - `open_modes()`, `confirm_mode()`, `back_to_title()`, `_pick()`, `get("_chosen")`.

  A API pública de `title_screen.gd` continua (`open_modes`, `open_dex`, `open_gacha`,
  `back_to_title`, `confirm_mode`). Os nós antigos de nome fixo saem, e os checks são atualizados
  para os nós novos. Cada check alterado fica anotado aqui.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 ✅ | Esqueleto | cena nova com mundo, câmera e `CanvasLayer`; abas trocam a câmera; checks de título atualizados e passando |
| T2 ✅ | Arte do acampamento | `tools/paint_camp.gd` e `assets/camp/*.png`; lugares posicionados; o cenário da clareira reaproveitado em volta |
| T3 ✅ | Noite e fogueira | `CanvasModulate`, luz tremulando, brasas e fumaça, sombras dos lugares |
| T4 ✅ | Jogar | parceiro ao lado do fogo (folha `Idle`, cor do tipo na placa), painel com modos e "Partir" → `slice_clearing.tscn` |
| T5 ✅ | Coleção | livro → `pokedex_ui`, máquina → `gacha_ui`; ao fechar, volta para a aba Coleção (e não para a home); `partner_changed` atualiza o parceiro no fogo |
| T6 ✅ | Lugares fechados e Ajustes | tendas amarradas com "Em breve"; painel de Ajustes com as 4 opções; Sair |
| T7 ✅ | Controle e polimento | foco por teclado e controle em tudo, dicas no rodapé, olhos na mata, hover do mouse |
| T8 ✅ | Medição e verificação | números na seção 5, captura das 5 abas, todos os checks |

## 5. Medição

- A tela não tem massa, mas tem luz, partículas e shader de cenário. Por isso, medir o tempo de
  quadro **na tela inicial parada** e **durante a troca de aba**:
  - `--fixed-fps 60`, `--disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, ligado na tomada;
  - duas execuções de cada caso.
- Meta: média abaixo de **4 ms** e p99 abaixo de **8 ms** por quadro. Ela vale só para esta tela e
  deixa folga para a run carregar por trás no futuro.
- Registrar a contagem de nós e de draw calls.

| Caso | média | p95 | p99 | nós | draws |
| --- | --- | --- | --- | --- | --- |
| Título atual (antes) | 0,16–0,22 | 0,23–0,28 | 0,47–0,83 | 4074 | 24 |
| T1, parado (blocos provisórios) | 0,20–0,25 | 0,32–0,41 | 0,66–0,74 | 4113 | 55 |
| T1, trocando abas a cada 45 quadros | 0,22 | 0,42–0,43 | 1,13 | 4113 | 43 |
| T2, parado (arte, chão com shader, 180 árvores) | 0,65–0,66 | 1,05 | 1,27–1,45 | 4499 | 74 |
| T2, trocando abas | 0,63–0,66 | 1,14 | 1,44–1,45 | 4499 | 52 |
| T3, parado (noite, luz, partículas, sombras) | 0,93–0,94 | 1,45 | 1,66–1,72 | 4507 | 112 |
| T3, trocando abas | 0,93 | 1,50 | 1,75–1,79 | 4507 | 90 |
| T4, parado | 0,99–1,01 | 1,45–1,47 | 1,69–1,72 | 4509 | 114 |
| T5, parado | 0,96–0,98 | 1,34–1,43 | 1,48–1,62 | 4511 | 114 |
| T6, parado | 0,98–1,00 | 1,52–1,56 | 1,88–1,94 | 4520 | 114 |
| T7, parado (plano aberto, zoom 1) | 1,05–1,07 | 1,53–1,63 | 1,88–1,92 | 4538 | 198 |
| T7, trocando abas | 1,02 | 1,56–1,61 | 1,90–1,93 | 4538 | 111 |
| **Acampamento final, parado** | **1,05–1,06** | **1,51–1,52** | **1,72–1,74** | 4535 | 194 |
| **Acampamento final, trocando abas** | **1,00–1,03** | **1,57–1,60** | **1,73–1,84** | 4535 | 109 |

Ferramenta: `tools/bench_title.gd` (60 quadros de aquecimento e 900 medidos; `-- --tabs` troca
de aba). Os ~4000 nós já existiam antes: são as linhas da Pokédex, montadas escondidas na
abertura. Não pesam no quadro, mas ficam anotados caso a abertura da tela fique lenta.

## 6. Critérios de aceite

1. A tela abre no acampamento noturno com a fogueira animada, o parceiro atual e a barra de 5 abas
   mais Ajustes.
2. Q/E, LB/RB e clique trocam de aba. A câmera desliza até o lugar certo, e o painel muda.
3. Dá para chegar a tudo com teclado só, com controle só e com mouse só. Isso inclui começar uma
   run em cada modo e voltar.
4. Jogar → modo → Partir abre a run com `RunConfig.mode` e `RunConfig.dex` certos.
5. Coleção abre a Pokédex e o Gacha. Trocar o parceiro na Pokédex atualiza o parceiro no fogo.
   Fechar volta para a aba Coleção.
6. Progresso, Mercado e Diário mostram o lugar fechado com "Em breve" e não quebram a navegação.
7. Ajustes liga e desliga tela cheia, o contador de FPS e os números de dano. Sair fecha o jogo.
8. Os scripts carregam sem erro no Godot 4.7.2, e os checks passam: os de título atualizados e
   todos os outros.
9. A medição da seção 5 está preenchida e dentro da meta, ou o desvio está explicado.

### Conferência dos critérios (T8, 2026-11-29)

| # | Critério | Situação | Como foi conferido |
| --- | --- | --- | --- |
| 1 | Abre no acampamento noturno, com fogueira, parceiro e abas | ✅ | capturas das 5 abas (T8), `check_title_t1` |
| 2 | Q/E, LB/RB e clique trocam aba; câmera e painel acompanham | ✅ | `check_title_t1` (passo e volta, câmera no alvo), `check_camp_t5` (clique em peça) |
| 3 | Tudo com teclado só, com controle só e com mouse só | ✅ com ressalva | foco em cada painel, Pokédex e Gacha (`check_camp_t4`, `_t5`, `_t7`); Esc/B voltam (`_t6`, `title_screen._unhandled_input`). **Controle físico não testado**, só eventos sintéticos. A volta da run para o título é a de `check_title_t11` |
| 4 | Partir abre a run com modo e dex certos | ✅ | `check_camp_t4` (normal + Bulbasaur, depois do fade), `check_title_t2`, `check_title_t3` |
| 5 | Coleção abre Pokédex e Gacha; parceiro troca no fogo; volta para Coleção | ✅ | `check_camp_t5` |
| 6 | Lugares fechados com "Em breve", sem quebrar a navegação | ✅ | `check_camp_t6`, `check_camp_t5` (mural leva ao Diário) |
| 7 | Ajustes ligam e desligam; Sair fecha | ✅ com ressalva | `check_camp_t6`. **Não verificados na prática:** a tela cheia numa janela real (os testes rodam headless) e o "Sair", que chama `get_tree().quit()` e não é acionado nos testes para não encerrar a bateria |
| 8 | Scripts carregam sem erro; todos os checks passam | ✅ | 35 de 35 `tools/check_*.gd`. Os 2 avisos de âncora que todo check de título mostrava (do `gacha_ui.gd`, que definia o tamanho depois das âncoras de tela cheia) foram removidos no T8 |
| 9 | Medição preenchida e dentro da meta | ✅ | seção 5: 1,05 ms de média e 1,74 ms de p99, contra a meta de 4 ms e 8 ms |

### T8 — ajustes finais

- `gacha_ui.gd` deixou de chamar `_fit()`, que definia o tamanho depois de ancorar em tela cheia.
  Fim dos avisos do Godot nos checks de título.
- `camp_scene._near_place()` deixa 150 px sem árvore nem rocha em volta de cada lugar. A clareira
  menor do T7 tinha espremido a tenda e o mural na mata.
- Ferramenta de medição: `tools/bench_title.gd`.

## 7. Perguntas abertas para o dono

Sem resposta até o fim da fatia. Seguiram os padrões: arte por script e logo pequeno na barra.

- **Q1 — Arte:** tendas e objetos gerados por script na paleta da clareira, como o plano propõe? Ou
  você vai fornecer arte própria depois? O plano segue com script; os PNGs são trocáveis.
- **Q2 — Logo:** o logo atual (`assets/ui/logo.png`) fica pequeno no canto da barra de abas? Ou
  aparece grande só na primeira abertura, numa tela de "aperte qualquer tecla" antes do
  acampamento?

## 8. Registro

### T1 — esqueleto (2026-11-29) ✅

- **Cena.** `scenes/title.tscn` agora tem só a raiz `Title` (`Node`). `title_screen.gd` monta:
  - `Acampamento` (`camp_scene.gd`, com `Camera2D`);
  - `UI/Menu` (`camp_menu.gd`, `CanvasLayer` 1);
  - `Telas/Fundo/Moldura` (`CanvasLayer` 2), com Pokédex, Gacha e o seletor, numa moldura de
    1056 px centralizada sobre um fundo escuro.
- **Pokédex e Gacha.** `pokedex_ui.gd` e `gacha_ui.gd` perderam o recuo de 224 px da barra
  lateral e agora ocupam o pai.
- **Ações de entrada.** `ui_tab_prev` (Q/LB), `ui_tab_next` (E/RB) e `ui_settings` (F1/Start) são
  registradas em código por `camp_menu.gd`. Esc/B fecha Pokédex, Gacha e Ajustes.
- **Lugares.** Ainda são blocos provisórios desenhados por `_draw`. O parceiro já é um
  `PmdSprite` ao lado da fogueira.
- **Checks alterados:**
  - `check_title_t1`: a estrutura nova (5 abas e Ajustes, Partir, Sair, Q/E com volta, câmera no
    alvo, Ajustes sem mexer a câmera);
  - `check_title_t2`: modos na aba Jogar, Pokédex por cima e voltar sem entrar na run;
  - `check_title_t10`: o seletor é lido por `_picker` e não mais como filho direto.
- **Verificação:**
  - 31 de 31 checks passam;
  - capturas de Jogar, Coleção, Progresso, Ajustes, Pokédex e Gacha conferidas.

### T2 — arte do acampamento (2026-11-29) ✅

- **`tools/paint_camp.gd`** (novo) pinta 10 peças em `assets/camp/`:
  - fogueira, tora, tenda de pesquisa, banca do Kecleon, mural, livro no toco, máquina de gacha,
    caixote, barril e a placa "Em breve";
  - pixel art em px de arte, com luz de cima-esquerda e contorno `#1a120c`.
  - Para regenerar: `godot --headless --path . -s tools/paint_camp.gd`, depois `--import`.
- **Chão.** É o `terrain.gdshader` da clareira, sem cópia, com um mapa próprio de 64 × 40 tiles
  feito em `camp_scene.gd`:
  - o claro de terra do centro, que o shader já desenha na origem, vira o chão do acampamento;
  - mata em volta, fora de uma elipse de 15 × 9,5 tiles;
  - algumas rochas na borda e um laguinho a noroeste.
- **Árvores.** Usam `tree_painter.gd` e `tree_sway.gdshader`. Escolhem a silhueta por
  `ClearingMap.tree_index`, que passou de método a `static` para ser reaproveitado sem duplicar.
- **Peças.** São `Sprite2D` com Y-sort junto com as árvores e o parceiro.
  - Os lugares fechados ganham a placa "Em breve".
  - Um anel dourado pulsa no chão sob o lugar da aba aberta.
- **Zoom.** 1,5 em Jogar e 2,0 nos outros lugares. São inteiros em px de tela por px de arte
  (3 e 4), para os pixels saírem iguais. A primeira versão usava 1,75 e deixava pixels desiguais.
- **Painéis.** Coleção e as abas fechadas agora encolhem até o conteúdo.
- **Desvio:** a decoração em lote da clareira (`scenery_deco.gd`) não entrou, porque é presa ao
  `WorldGen`. O capim e as flores do próprio shader bastam por ora.
- **Verificação:**
  - 31 de 31 checks passam;
  - capturas das 5 abas conferidas;
  - medição na tabela da seção 5: +0,45 ms de média, quase tudo do shader de chão.

### T3 — noite e fogueira (2026-11-29) ✅

- **Noite.** `CanvasModulate` azul `(0,32; 0,36; 0,56)`. Ele tinge só o mundo; a UI fica nas
  `CanvasLayer`.
- **Luz da fogueira.** `PointLight2D` aditiva com textura radial de 256 px, escala 2,9 (cerca de
  370 px de raio) e cor `(1; 0,6; 0,28)`.
  - A energia (1,35 ± 0,22), o alcance (± 5%) e um deslocamento de 2 px tremulam por um
    `FastNoiseLite` com seed 7.
  - Um brilho frio pequeno na cúpula do gacha chama o olho para a Coleção.
- **Partículas** (`GPUParticles2D`, com seed fixa e as rampas do `FireVfx`):
  - chamas: 36, com `flame.png`, aditivas;
  - brasas: 16, com `spark.png` e turbulência, em coordenadas de mundo;
  - fumaça: 9, com `smoke.png`, crescendo e indo para a direita;
  - vaga-lumes: 36, num anel achatado na borda da mata, com cor acima de 1 para vencer o
    `CanvasModulate`.
- **Sombras (desvio do plano).** A primeira versão usava as sombras do `Light2D` com
  `LightOccluder2D`. Com a luz tão perto das toras e do parceiro, elas viravam cunhas pretas até
  a borda da luz.
  - Trocadas por sombras desenhadas no `_draw` da camada de marcas: elipse de contato sob cada
    peça e uma elipse alongada que sai do pé para longe do fogo, mais longa e mais fraca com a
    distância (some a 380 px). Elas seguem o tremor da luz.
- **Verificação:**
  - 31 de 31 checks passam;
  - capturas de Jogar e Coleção conferidas;
  - medição na seção 5: +0,28 ms de média sobre o T2 e 112 draw calls, ainda bem abaixo da meta.

### T4 — Jogar (2026-11-29) ✅

- **Parceiro.** Fica ao lado do fogo, virado para baixo-direita (linha 1 da folha
  SpriteCollab), olhando a fogueira e a câmera.
  - Ao trocar de parceiro na Pokédex, ele dá um pulinho de 10 px em 0,32 s, com uma lufada de
    14 faíscas.
  - A lufada é um `GPUParticles2D` temporário, criado por evento de UI e não por quadro.
  - `camp_scene.partner_dex()` expõe o parceiro do mundo para os testes.
- **Placa.** O nome, os tipos e as estrelas ficam numa placa de madeira no painel Jogar, com a
  borda na cor do primeiro tipo (como o palco do parceiro no web, `menu.js:75`).
- **Partir.** `title_screen.depart()` escurece a tela em 0,35 s, trava a entrada e chama
  `confirm_mode()`. Um segundo clique não faz nada. `confirm_mode()` continua direto, para os
  checks antigos.
- **Check novo `tools/check_camp_t4.gd`:**
  - o foco por teclado escolhe o modo;
  - os 3 modos chegam ao título;
  - a troca de parceiro atualiza o mundo e a placa;
  - "Partir" leva à run com o modo e o dex certos, só depois do fade.
- **Verificação:**
  - 32 de 32 checks passam;
  - capturas antes e depois da troca e do pulinho conferidas;
  - medição na seção 5.

### T5 — Coleção (2026-11-29) ✅

- **Clique no cenário.** `camp_scene.click_at()` testa o pixel da peça: pixel transparente não
  conta, e a peça da frente ganha. Ela emite `prop_clicked(tab, action)`.
  - O livro abre a Pokédex direto, e a máquina abre o Gacha.
  - As outras peças levam à aba do lugar mais perto.
  - `get_image()` só roda no clique, nunca por quadro.
- **Abrir e fechar.**
  - `open_dex` e `open_gacha` marcam a aba Coleção, então fechar sempre volta para ela.
  - O foco volta para a opção que abriu a tela (`camp_menu.refocus`).
  - As telas entram com fade de 0,15 s.
- **Troca de parceiro.** Só aparece ao fechar a Pokédex (`back_to_title` → `_refresh_partner`),
  para o pulinho do T4 acontecer à vista e não atrás da tela escura.
- **Contadores no painel**, como as linhas de estado do web (`shell.js` `NAV_SUB`/`setSub`):
  - Pokédex: `possuídos / total` (969 de `data/pokedex.json`);
  - Gacha: tickets e tickets ×10.
- **Check novo `tools/check_camp_t5.gd`:**
  - contadores;
  - clique no livro a partir de Jogar;
  - parceiro só troca ao fechar;
  - foco volta para Pokédex e Gacha;
  - pixel transparente não conta;
  - mural leva ao Diário.
- **Verificação:**
  - 33 checks: todos passam;
  - `check_t4` falhou 1 vez na bateria e passou nas 18 execuções seguintes.
- **Achado fora desta fatia.** `check_t4` só abre a run, e a falha vem de
  `scripts/level_offer.gd:28` e `:150`: `shuffle()` e `randf()` sem seed, que quebram o
  determinismo (`CLAUDE.md` 3). As cartas variam entre execuções. Fica proposto como tarefa
  separada.

### T6 — lugares fechados e Ajustes (2026-11-29) ✅

- **Lugares fechados.** As placas "Em breve" no cenário (T2) e no painel já existiam. O T6 só as
  conferiu no check.
- **Autoload novo `GameSettings`** (`scripts/game_settings.gd`), como `js/core/settings.js`:
  - os ajustes valem por dispositivo e ficam em `user://settings.cfg` (`ConfigFile`), fora do
    progresso;
  - chaves `fullscreen`, `fps` e `damage_numbers`, com os padrões do web (`fps` desligado,
    `dmgNumbers` ligado);
  - cada mudança vale na hora: modo da janela (ignorado no headless), `DamageNumbers.enabled` e o
    contador de FPS;
  - o contador é uma `CanvasLayer` 100 no canto inferior direito, atualizado 4 vezes por segundo e
    criado no `_init` para os scripts de teste lerem ajustes antes do `_ready`.
- **Desvio:** guardar os ajustes em disco não estava na lista de "saves em disco" fora de escopo.
  É o equivalente do `localStorage` do web, não progresso.
- **Painel Ajustes.**
  - Três `CheckButton`, que Enter/A alterna, com explicação e "Sair do jogo".
  - O foco começa em "Tela cheia".
  - Esc e F1 voltam para a aba de onde veio (`_before_settings`).
  - Os interruptores acompanham mudanças feitas por fora (sinal `changed`).
- **Check novo `tools/check_camp_t6.gd`:**
  - 3 placas e "Em breve" nos 3 painéis;
  - padrões;
  - os botões gravam e valem na hora;
  - uma instância nova lê o arquivo;
  - Esc volta ao Diário.
  - Usa `user://settings_check.cfg` e apaga ao fim. Conferido que não fica arquivo de ajustes no
    `user://` do jogo.
- **Verificação:**
  - 34 de 34 checks passam;
  - captura do painel conferida, depois de corrigir o texto sobreposto e o sincronismo do
    interruptor;
  - medição na seção 5.

### T7 — controle e polimento (2026-11-29) ✅

- **Rodapé.** Troca as dicas pelo último dispositivo usado (`camp_menu._input`):
  - teclado e mouse: "Q / E … F1";
  - controle (botão ou analógico acima de 0,5): "LB / RB … Start".
- **Foco por teclado e controle** nas telas da Coleção:
  - `pokedex_ui.focus_default()` foca a linha do Pokémon selecionado, com anel branco de foco.
    Depois de `_select`, que refaz a lista, o foco segue a linha escolhida. A lista rola até o
    foco (`follow_focus`).
  - `gacha_ui.focus_default()` foca "Tirar 1".
- **Hover do mouse.** Peça sob o cursor: anel branco no lugar dela e cursor de mão.
  - Usa o mesmo teste de pixel do clique, com a imagem de cada textura guardada uma vez.
  - A peça é identificada pelo meta `prop`, porque o nome do nó muda quando se repete.
- **Olhos na mata.**
  - 6 pares num único `_draw`, com estado em arrays, RNG com seed 99 e nenhum nó por par.
  - Ficam abertos de 1,4 a 3,2 s, piscam uma vez e somem por 3 a 9 s.
  - Reaparecem num canto escuro **do que a câmera mostra**: a mais de 330 px do fogo, a mais de
    120 px dos lugares, fora das peças e fora do painel.
  - A primeira versão os punha na borda da mata, quase sempre fora de vista ou atrás do painel.
- **Desvio do T2 e T3: plano aberto na aba Jogar.** `ZOOM_PLAY` passou de 1,5 para 1,0 (ainda
  inteiro: 2 px de tela por px de arte), e a clareira encolheu de 15 × 9,5 para 12,5 × 8 tiles.
  - A tela inicial agora mostra o acampamento inteiro cercado pela mata escura.
  - Os outros lugares seguem com zoom 2,0.
  - As rochas da borda caíram de 16% para 10%.
  - Os vaga-lumes vieram para 0,6–1,1 da clareira, onde a câmera alcança.
  - Custo: 198 draw calls na aba Jogar, contra 114, pelas árvores à vista. A média sobe só
    0,07 ms.
- **Check novo `tools/check_camp_t7.gd`:**
  - rodapé por dispositivo (o analógico parado não troca);
  - hover no livro e no vazio;
  - olhos fora da luz e das peças;
  - foco ao abrir a Pokédex e depois de selecionar;
  - foco no Gacha.
- **Verificação:**
  - 35 de 35 checks passam;
  - captura de Jogar com os olhos abertos e o hover conferida;
  - medição na seção 5.
- **Não verificado:** controle físico. As ações são as padrão do Godot (`ui_*` com o direcional e
  A/B) mais LB/RB/Start, testadas só por eventos sintéticos.
