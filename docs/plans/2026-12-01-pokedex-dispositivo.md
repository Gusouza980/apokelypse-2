# Plano: Pokédex como aparelho

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T5). Aprovada com Q1 e Q2 pela proposta. Ver a seção 8.
  T0).
- Pedido original (dono): "um problema que quero que corrija, acontece na pokedex. Ao selecionar um
  pokemon nela, a lista de pokemons, do lado esquerdo, é imediatamente jogada para baixo. Um outro
  ponto é que ali o layout foi totalmente copiado do jogo web. Contudo, quero algo muito mais bonito
  e com mais identidade. Se possível, algo que reproduzisse e se inspirasse na pokedex original do
  anime".

## Resultado visível ao jogador

A Pokédex deixa de ser uma página com lista e ficha e vira um **aparelho portátil vermelho, aberto
em duas metades**, em pixel art própria. A inspiração é a ideia do aparelho do anime: corpo vermelho,
lente azul, luzes, tela grande e teclado. O desenho é nosso; não copia a arte nem a marca de nenhum
aparelho existente.

- **Metade esquerda (o Pokémon):**
  - **Topo:** lente azul grande com brilho e três luzes (vermelha, amarela e verde), que piscam ao
    trocar de Pokémon, como se o aparelho "lesse" o registro.
  - **Tela principal:** moldura clara com o canto chanfrado e tela verde-escura com linhas de
    varredura. Mostra o sprite grande, animado (a pose parada), com "Nº 007", o tipo e o nome, em
    fonte de LCD verde.
  - **Pokémon que você não tem:** silhueta e "???".
  - **Ao trocar:** a tela "acende" de cima para baixo (varredura) em ~0,25 s.
  - **Abaixo da tela:** três abas, como teclas do aparelho, trocadas com [Q]/[E] ou clique:
    - **Dados:** barras de LCD em segmentos (vida, ataque, at. esp., defesa, def. esp., velocidade),
      raridade e a frase do Pokémon (o "Pega melhor com…");
    - **Golpes:** golpe inicial e os que pode aprender, com o emblema de cada um;
    - **Evolução:** a linha evolutiva com os sprites e o nível.
- **Dobradiça** no meio, com as juntas.
- **Metade direita (a lista):**
  - **LCD pequeno de busca:** "> buscar: _", digitando direto.
  - **LCD da lista:** linhas "001 Bulbasaur", com o selecionado em vídeo inverso (barra clara, texto
    escuro); os que você não tem em verde apagado com "???"; o parceiro com ★.
  - **Teclado de gerações:** 10 teclas azuis (Todos, Kanto … Paldea), a ativa mais clara.
  - **Botões:** amarelo "Escolher parceiro" e escuro "Voltar".
- **Navegação:**
  - ↑↓ na lista (sem pular: o defeito do T0 não volta);
  - ←→ ou [Q]/[E] nas abas;
  - [Tab] nas gerações;
  - Enter escolhe o parceiro;
  - Esc volta.
  - Mouse em tudo; controle pelas ações `ui_*`.
- **Contador** no canto da lista: "4 / 969 registrados".

## Fora de escopo

- Sons de bipe do aparelho: o port ainda não tem áudio.
- Mudar o que a Pokédex sabe: os mesmos dados de hoje (números, tipos, raridade, atributos, golpes,
  evolução, parceiro).
- O gacha e o acampamento, além do botão que abre a Pokédex.

## 1. O que existe hoje

- **`scripts/pokedex_ui.gd`** (652 linhas), um `Control` dentro do título (`title_screen.gd:75`), com
  os sinais `closed` e `partner_changed`:
  - título "Pokémon" com contagem e "Voltar";
  - abas de geração;
  - busca;
  - lista de botões (sprite, nome, "Nº · região") num `ScrollContainer` com `follow_focus`;
  - ficha num painel azul: palco com o sprite, número, nome, tipos, estrelas, barras de atributos e
    os blocos "Golpes" e "Linha evolutiva";
  - botão dourado "Escolher como parceiro".
- **Checks** que usam a Pokédex: `check_camp_t4/t5/t7`, `check_title_t1/t2/t6` e
  `check_pokedex_scroll` (novo, T0). Eles procuram nós como `_list`, linhas com `meta("dex")`,
  `_select`, `focus_default` e o foco inicial no parceiro.
- **O layout copia o web,** que o dono não quer manter.

## 2. Referências

- **Web** (`js/ui/` da Pokédex): só para conferir os dados mostrados (números, textos). O desenho
  não vem do web.
- **Direção visual do dono:** pixel art própria e animada com os recursos do Godot (memória
  `visual-direction-godot`).

## 3. Decisões técnicas

- **Corpo do aparelho desenhado em código** (`_draw` num `Control` próprio, `scripts/dex_device.gd`):
  - retângulos e círculos alinhados a uma grade de 2 px, com contorno escuro, luz no alto e sombra
    embaixo, do jeito pixel art do resto do port;
  - lente com brilho, luzes, dobradiça, alto-falante e parafusos.
  - Sem imagem externa: escala para outras resoluções sem borrar.
- **Telas de LCD:**
  - um shader de tela (`shaders/dex_lcd.gdshader`, GL Compatibility): fundo verde-escuro, linhas de
    varredura, leve grade de pixels e a varredura de "acender" ao trocar;
  - o sprite e os textos ficam por cima, em verde de LCD (`Silkscreen`).
- **Lista virtual:** a lista desenha só as ~12 linhas visíveis e troca o conteúdo ao rolar.
  - São 969 Pokémon; hoje são 969 botões com sprite cada, o que deixa abrir e filtrar lento.
  - A seleção não refaz nada, só move a barra, então o pulo do T0 não tem como voltar.
- **Os mesmos dados e as mesmas funções de hoje:** filtro por geração e busca, `_sprite`, `_line`
  (evolução), `_moves_text`, `_start_id`, `choose_partner`. O arquivo é reorganizado, mas a interface
  usada pelo título e pelos checks continua: `refresh`, `focus_default`, `_select`, sinais e o foco
  no parceiro.
- **Animação:** `Tween`s curtos (luzes, lente, varredura). O sprite animado usa a folha `Idle` que o
  jogo já tem.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T0 | Correção do pulo | ✅ feito (seção 8) |
| T1 | Aparelho | corpo vermelho em duas metades (lente, luzes, moldura, dobradiça, teclado, botões) no lugar do layout atual, com as mesmas funções; capturas |
| T2 | Telas | shader de LCD; tela principal (sprite grande animado, número, tipo, nome, silhueta); lista virtual em vídeo inverso; busca em LCD; teclas de geração; contador |
| T3 | Abas | Dados (barras em segmentos), Golpes (com emblemas), Evolução (sprites e nível); [Q]/[E] |
| T4 | Vida | varredura ao trocar, luzes piscando, brilho da lente, foco por teclado e controle em tudo |
| T5 | Verificação | checks (os de hoje adaptados e os novos), tempo para abrir e filtrar, capturas, critérios |

## 5. Medição

- A Pokédex fica fora da run: nada de `stress_horde`.
- Medir o tempo para abrir, para trocar de geração e para buscar (hoje são 969 botões com sprite).
  Meta: < 16 ms cada, ou seja, sem travar um quadro.

## 6. Critérios de aceite

1. Escolher um Pokémon não rola a lista (`check_pokedex_scroll`, já passando).
2. A Pokédex é o aparelho de duas metades, com lente, luzes, tela de LCD, abas, lista em LCD, teclado
   de gerações e botões. Capturas.
3. Tudo o que a Pokédex mostra hoje continua lá (número, nome, tipos, raridade, atributos, golpes,
   evolução, parceiro, silhueta e "???" de quem você não tem), conferido em check.
4. Teclado, mouse e controle navegam lista, abas, gerações e botões. Os checks de hoje passam
   (adaptados onde o nó mudou).
5. Abrir, trocar de geração e buscar levam < 16 ms.

## 7. Perguntas abertas para o dono

- **Q1 — Cor da tela:** verde de LCD (proposta, mais "aparelho") ou azul-escuro com texto claro?
- **Q2 — Abas:** Dados, Golpes e Evolução (proposta) ou tudo numa tela só, rolando?

## 8. Registro

### T0 — correção do pulo da lista (2026-12-01) ✅

**Causa:**
- `_select` chamava `refresh()`, que refazia a lista inteira com `queue_free` nas linhas velhas.
- Elas só saíam no fim do quadro, então por um instante a lista tinha as velhas e as novas.
- `focus_default()` dava foco à linha nova do selecionado, que ficava depois de todas as velhas.
- O `ScrollContainer` com `follow_focus` rolava até ela: de 1200 para 57.582 px, medido.

**Correção** (`scripts/pokedex_ui.gd`):
- `_select` não refaz a lista: repinta o destaque das linhas (`_paint_row`) e a ficha, e dá foco à
  linha escolhida, que já está no lugar (a rolagem só anda se ela estiver fora da vista).
- Quando a lista precisa ser refeita (busca, geração), as linhas velhas saem da árvore na hora
  (`remove_child` antes do `queue_free`).

**Check novo** `tools/check_pokedex_scroll.gd`:
- abre a Pokédex pelo título;
- rola a lista para 1200;
- clica numa linha à vista;
- a rolagem não pode mudar mais que 4 px.
- Antes da correção, falhava ("rolagem 1200 → 57582"); depois, passa.
- `check_camp_t4/t5/t7` e `check_title_t1/t2/t6` continuam passando (o `t7` confere que o foco segue
  a linha escolhida).

### T1 — aparelho (2026-12-01) ✅

**Corpo** (`scripts/dex_body.gd`, `DexBody`, novo): uma metade do aparelho desenhada em `_draw`, em
grade de 2 px.
- vermelho com contorno escuro, cantos em escada, luz em cima e sombra embaixo;
- juntas da dobradiça na borda de dentro.
- **Metade esquerda:** lente azul com moldura clara e dois brilhos, três luzes (vermelha, amarela
  e verde, com `led_glow` para piscar no T4) e a grade do alto-falante.
- **Metade direita:** quatro parafusos.
- **Molduras:** as telas registradas com `watch()` ganham moldura (clara com o canto de baixo
  chanfrado na esquerda; escura e fina na direita).
  - O corpo redesenha quando a tela muda de lugar ou tamanho (`item_rect_changed`).
  - Na primeira captura, as molduras saíram no lugar velho, porque só redesenhavam ao redimensionar
    o corpo.

**Pokédex** (`scripts/pokedex_ui.gd`, `_build` reescrito): fundo escurecido e o aparelho centrado
(até 1240 × 690), num `HBoxContainer` com as duas metades e a dobradiça.
- **Esquerda:** a tela principal (LCD verde-escuro, `TelaPrincipal`) com a ficha de antes dentro. O
  T2 e o T3 a refazem.
- **Direita:**
  - título "Pokédex" e a contagem;
  - busca em LCD ("> buscar nome ou número");
  - a lista numa tela de LCD (`TelaLista`), com o selecionado em verde claro;
  - o teclado de gerações com 10 teclas azuis (a ativa clara);
  - os botões "Escolher como parceiro" e "Voltar".
- **Interface mantida:** os mesmos nós e funções (`_list`, `_body`, `_search`, `_pick`,
  `_tab_buttons`, `_select`, `focus_default`, sinais), então o título e os checks não mudaram.

**Checks:** 64 de 64, com `check_pokedex_scroll` e os seis checks do acampamento e do título que
abrem a Pokédex.

**Captura:** `pokedex-dispositivo-t1.png`. O aviso dourado no alto é a conquista "Primeiro parceiro"
do jogo, que aparece porque a captura dá Pokémon ao jogador; não é da Pokédex.

**Ainda do jeito antigo** (T2 e T3): o conteúdo da tela principal (palco azul, barras amarelas,
blocos de texto) e as linhas da lista (fonte comum, sprite pequeno).

### T2 — telas (2026-12-01) ✅

**LCD** (`shaders/dex_lcd.gdshader`, GL Compatibility):
- **Camada 0 (fundo):** verde-escuro com o centro mais claro e uma grade de pixels de 3 px.
- **Camada 1 (vidro, por cima do conteúdo):** linhas de varredura a cada 3 px e um reflexo diagonal
  fraco; o parâmetro `power` faz a tela "acender" de cima para baixo (animado no T4).
- Cada tela é um `PanelContainer` com o fundo, o conteúdo e o vidro (`_lcd_panel`).

**Tela principal** (`TelaPrincipal`, 258 px de altura):
- "Nº 007 · Kanto" à esquerda e os tipos à direita;
- o sprite em escala inteira 4×, animado com a pose parada de frente (linha 0 da folha `Idle`, com a
  duração de cada quadro da folha);
- o nome grande e as estrelas de raridade embaixo.
- **Quem você não tem:** silhueta, "???" e "Registro incompleto" na tela de dados.
- **Silhuetas:** passaram de azul para verde apagado de LCD.
- **Ajuste:** o primeiro modo de esticar mostrava o sprite no tamanho original; agora ele fica num
  `CenterContainer` com o tamanho mínimo × 4.

**Tela de dados** (`TelaDados`, provisória até o T3): atributos, golpes e evolução, como antes, em
LCD.

**Lista virtual** (`TelaLista`):
- 24 linhas reaproveitadas (`POOL`), postas pela rolagem (`_layout_rows`).
- **Medida de cada linha:** 30 px, com número em verde apagado, mini sprite, nome e ★ do parceiro.
- **O selecionado** fica em vídeo inverso (barra verde clara, texto escuro).
- **↑↓ e PgUp/PgDn** são tratados pela própria linha (`gui_input`): escolhem o vizinho e rolam só o
  necessário (`_ensure_visible`). A lista não segue o foco (`follow_focus` desligado), então escolher
  nunca a faz pular.
- **Contador:** "possuídos / total" no alto da metade direita.

**Desempenho** (o ganho que justificou a lista virtual):

| ação | antes | depois |
| --- | --- | --- |
| abrir | 148–206 ms | 4,7–6,5 ms |
| trocar para Kanto | 37–38 ms | 5,2–5,6 ms |
| voltar a Todos | 138–149 ms | 5,4–5,7 ms |
| escolher um Pokémon | 55–56 ms | 5,4 ms (10,5 na primeira vez) |

- O `_foot` (pé do sprite na linha evolutiva) guarda o resultado; antes refazia a varredura de
  pixels a cada escolha.

**Limpeza:** saíram `_stage`, `_tab` e `_chip`, sem uso depois da mudança. O `_list` passou a ser um
`Control` (a lista virtual).

**Checks:** 64 de 64 (`check_pokedex_scroll`, `check_camp_t5` e `check_camp_t7` com a lista virtual).

**Captura:** `pokedex-dispositivo-t2.png` mostra o Squirtle (tem) e o nº 005 (não tem, silhueta). O
aviso dourado é a conquista do jogo.

**Ainda do jeito antigo** (T3): o conteúdo da tela de dados (barras amarelas, blocos de texto).

### T3 — abas (2026-12-01) ✅

**Teclas de aba** entre a tela principal e a de dados: "Dados", "Golpes" e "Evolução", com "[Q]
[E]" ao lado.
- A ativa é uma tela escura com texto de LCD; as outras são vermelho-escuro.
- Trocam com [Q]/[E] (com volta nas pontas), com ←→ quando o foco está numa linha da lista
  (`_row_input`) e com clique.
- **A aba fica ao trocar de Pokémon.**

**Conteúdo:**
- **Dados:** "ATRIBUTOS" com 4 barras de LCD de 10 segmentos (vida, ataque, at. esp. e velocidade,
  com os mesmos tetos de antes) e o valor ao lado; "ESTILO" com a frase do Pokémon (`_lead_text`).
  - Defesa e Def. Esp. ("—") saíram: o port não tem esses atributos.
- **Golpes:** "GOLPE INICIAL" com o emblema em 32 px, nome e "tipo · forma"; "PODE APRENDER" em duas
  colunas, cada golpe com o emblema em 16 px (`_learnable`, a mesma regra de antes).
- **Evolução:** "LINHA EVOLUTIVA" com os sprites, nomes e níveis em cores de LCD.
  - As colunas passaram de 84 para 112 px, porque a Silkscreen é mais larga que a fonte antiga e os
    nomes encostavam no nível ("BULBASAURNV.15", visto na captura).

**Limpeza:** saíram `_moves_text`, `_bars`, `_bar` e `_block`.
- **Achado no caminho:** a remoção automática por texto apagou junto duas funções novas, que vinham
  depois de um comentário de documentação. O parse acusou, e elas foram repostas.
- Conferi a lista de funções contra a cópia antiga: só saiu o que devia.

**Check novo** `tools/check_pokedex_tabs.gd`:
- conteúdo das três abas;
- [Q] e [E] com volta;
- os emblemas, um por golpe;
- a aba que fica ao trocar de Pokémon;
- → na lista;
- "Registro incompleto" para quem você não tem.

**Checks:** 65 de 65.

**Escolher um Pokémon por aba:** 4,8–15,5 ms (o maior é a primeira vez de um sprite). Fica abaixo de
um quadro.

**Captura:** `pokedex-dispositivo-t3.png` mostra o Bulbasaur nas abas Dados, Golpes e Evolução.

### T4 — vida (2026-12-01) ✅

**Ao trocar de Pokémon** (`_power_on`; só quando o Pokémon mostrado muda):
- a tela principal acende de cima para baixo em 0,25 s (`power` do vidro de LCD, com a linha de
  varredura clara);
- as três luzes piscam em sequência (0,07 s entre elas) e apagam em 0,3 s;
- a lente pulsa com um halo claro (`DexBody.lens_glow`) em 0,45 s.
- O estado inicial (tela apagada, luzes e lente acesas) vale já no quadro da troca: o `tween_method`
  só aplicaria no quadro seguinte, o que o check acusou.

**Ao abrir:** o aparelho sobe 40 px e aparece em 0,22 s, e a tela acende.

**Atalhos e controle:**
- [Z]/[C] e os gatilhos de ombro do controle trocam a geração, com volta nas pontas;
- [Q]/[E] e ←→ trocam a aba;
- ↑↓ e PgUp/PgDn andam na lista;
- **Enter na linha já escolhida** escolhe o parceiro (o clique só seleciona, para evitar troca sem
  querer);
- Esc volta (tratado pelo título).

**Correções:**
- **★ do parceiro:** ficava na linha velha depois de "Escolher parceiro", porque a linha só se
  repreenchia quando o número mudava. Agora as linhas se repreenchem ao escolher.
- **Trocar de geração:** a lista rola até o selecionado (antes, a rolagem antiga podia deixá-lo fora
  da vista).
- **Corpo com tamanho zero** (antes do layout): o polígono dos cantos saía degenerado ("Invalid
  polygon data, triangulation failed" no log). Agora o corpo e as molduras pequenas não são
  desenhados.

**Check novo** `tools/check_pokedex_life.gd`:
- abertura animada que termina;
- a troca acende a tela, as luzes e a lente, e isso termina;
- o mesmo Pokémon não acende de novo;
- [Z] e [C] com volta;
- Enter na linha escolhida troca o parceiro, e só a linha dele tem a ★.

**Checks:** 66 de 66.

**Captura:** `pokedex-dispositivo-t4.png` mostra a abertura, o meio do acender (Pikachu, varredura e
luzes acesas) e o fim.

### T5 — verificação (2026-12-01) ✅

**Uso completo com teclas reais** (script temporário, já apagado; com `-s` o save fica desligado):
- abriu no parceiro;
- ↓↓ foi ao nº 006;
- [E] foi para Golpes;
- Enter no 006, que o jogador não tem, não trocou o parceiro;
- [C] foi para Kanto;
- PgDn desceu 10;
- digitar "eev" na busca deixou só o Eevee;
- Esc fechou e o foco voltou ao botão "Pokédex" do acampamento.

**Achados e correções:**
- **Esc na busca:** o campo de texto comia o primeiro Esc, e era preciso apertar duas vezes para
  fechar. Agora o Esc na busca fecha a Pokédex direto.
- **Primeira troca de geração** acima da meta (Paldea 33,7 e 21,6 ms). Duas causas:
  - a silhueta era pintada pixel a pixel em GDScript para cada Pokémon novo. Virou um shader
    (`shaders/dex_silhouette.gdshader`), e os quadros viraram `AtlasTexture` da folha `Idle`, sem
    cópia de imagem;
  - as 24 folhas de sprite novas eram carregadas do disco de uma vez. Os mini sprites da lista agora
    são pedidos em segundo plano (`ResourceLoader.load_threaded_request`) e entram quando chegam;
    numa captura, já estavam lá no quadro seguinte.
  - A contagem de registrados usa o tamanho de `owned`, em vez de 969 chamadas a `owns()`.
- **Foco depois de trocar de geração:** o anel de foco ficava numa linha reaproveitada que passava a
  mostrar outro Pokémon. Agora o foco que estava na lista segue o selecionado. O
  `check_pokedex_life` confere isso.
- **★ do parceiro:** a primeira versão do carregamento em segundo plano saía de `_fill_row` antes de
  pôr a ★. O `check_pokedex_life` pegou, e a ★ foi para antes.

**Tempos finais** (3 rodadas; abrir, gerações 9, 5 e 0, busca, escolher):

| ação | primeira vez | depois |
| --- | --- | --- |
| abrir | 1,4 ms | 1,6–2,1 ms |
| trocar de geração | 8,7–10,3 ms | 4,9–11,0 ms |
| buscar | 1,7 ms | 1,6 ms |
| escolher um Pokémon | 8,8 ms | 6,2–6,3 ms |

Tudo abaixo de 16 ms. No começo da fatia: abrir ~150 ms, trocar para Todos ~140 ms, escolher ~55 ms.

**Checks:** 66 de 66, em duas rodadas seguidas. O `user://save.json` ficou intacto (mesmo horário e
hash).

**Critérios de aceite:**
1. ✅ **A lista não rola ao escolher:** `check_pokedex_scroll` e o uso com teclas.
2. ✅ **Aparelho de duas metades:** lente, luzes, telas de LCD, abas, lista em LCD, teclado de
   gerações e botões. Capturas T1 a T5.
3. ✅ **Conteúdo mantido:** número, nome, tipos, raridade, atributos, golpes, evolução, parceiro,
   silhueta e "???" (`check_pokedex_tabs`, `check_pokedex_life`).
   - **Mudança deliberada:** Defesa e Def. Esp. ("—") saíram, porque o port não tem esses
     atributos.
4. ✅ **Navegação:**
   - teclado (↑↓, PgUp/PgDn, Q/E, ←→, Z/C, Enter, Esc), mouse e controle (`ui_*` e ombros) em lista,
     abas, gerações e botões;
   - os checks de hoje passam (o `check_camp_t7` também na lista virtual).
5. ✅ **Tempos:** abrir, trocar de geração e buscar < 16 ms.

**Não verificado:**
- controle de verdade ligado (só eventos);
- outras resoluções além de 1280 × 720;
- Pokémon sem a folha `Idle` no projeto (o mini sprite fica vazio; não achei nenhum entre os
  testados);
- a sensação das animações ao vivo.

**Captura:** `pokedex-dispositivo-t5.png` mostra o uso (Kanto depois de PgDn, aba Golpes) e a busca
"eev".
