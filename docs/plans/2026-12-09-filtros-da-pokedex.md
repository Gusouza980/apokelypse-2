# Plano: filtros da Pokédex

- Data: 2026-12-09
- Estado: **concluída** em 2026-12-09. Ver a seção 8.
- Pedido original (dono, aprovado): adicionar **filtros** à Pokédex, como no web (`js/ui/menu.js`, `DEX0`/`SORTS` e
  `dexList`). Proposta aprovada:
  1. faixa de filtros no aparelho (lado direito, entre a busca e a lista), teclas pequenas no estilo LCD: Situação
     (Todos/Tenho/Faltam), Tipo (seletor com os 18 tipos em ícones), Shiny (liga/desliga), Ordem (Nº, Nome, Raridade,
     Recém-conseguidos), Limpar; LED âmbar com filtro ativo; contador "N de M" quando filtrado; "esconder formas
     evoluídas" (rootsOnly) como tecla, com o padrão avaliado;
  2. as teclas de geração continuam; filtros combinam com geração e busca (a busca por texto ignora a geração); só em
     memória;
  3. atalho para a situação sem quebrar ↑↓ nem Q/E; todo filtro acessível por foco/teclado; estado vazio claro;
  4. fora de escopo: Maestria, Favoritos, "Mais usados" (só ganchos);
  5. lista virtual sem criar/destruir nós; cabe em 1280×720, 1280×800 e 1920×1080;
  6. plano, checks, capturas.

## Resultado visível ao jogador

Na metade direita do aparelho, logo abaixo da busca, uma **faixa de teclas de LCD** com um LED:

- **LED âmbar** à esquerda: acende (com halo) quando há algo para limpar (filtro, ordem ou busca).
- **TODOS / TENHO / FALTAM** — alterna a situação. Atalho **[S]** (controle: **Select/Back**).
- **TIPO** — abre o **seletor de tipo** sobre a tela da lista: "Todos" e os 18 tipos, cada um com a plaquinha do
  tipo, o nome e quantos a lista mostraria com ele; tipos sem ninguém ficam apagados. Atalho **[T]**; Esc fecha só o
  seletor. Com um tipo escolhido, a tecla mostra a plaquinha e o nome do tipo.
- **✦** — só os que o jogador tem na versão brilhante.
- **1ª FORMA** — esconde as formas evoluídas (só a primeira forma de cada linha).
- **ORD Nº / ORD A-Z / ORD NOVOS** — cicla a ordem.
- **LIMPAR** — zera filtros, ordem e busca (a geração fica). Atalho **[Del]**. Apagada quando não há o que limpar.

Teclas ligadas ficam em âmbar (a cor do LED). O contador do topo vira **"N de M"** com filtro ou busca (M = quantos a
geração, ou a busca, deixam antes dos filtros). Sem ninguém: "Nenhum com estes filtros. Limpar (ou [Del]) zera tudo."
Com texto na busca, nenhuma tecla de geração fica acesa (a busca vale para todas).

## Fora de escopo

- **Maestria, Favoritos e "Mais usados"**: o port não tem esses sistemas. Gancho no código (`pokedex_ui.gd`, comentário
  sobre `_f_*`): um campo a mais, um teste em `_passes_filters`, uma tecla na faixa e, para "Mais usados", uma chave em
  `_sort_key` (o web usa `save.pused[dex]`).
- **Ordem por Raridade**: omitida, ver a decisão D2.
- Persistir os filtros (ficam só em memória, como pedido; o web também não grava `dexF`).
- Contagem "tem/total" em cada tecla de geração (o web mostra; não foi pedido).

## 1. Contexto do web (`/home/gustavo/Work/personal/apokelypse/js/ui/menu.js`)

| O quê | Onde | Como é |
| --- | --- | --- |
| Estado padrão | `menu.js:6` `DEX0` | `status 'all'`, `shiny false`, `fav false`, `mastery 'all'`, `rootsOnly true`, `type ''`, `q ''`, `sort 'num'` |
| Ordens | `menu.js:8` `SORTS` | Nº, Nome, Raridade, Recém-conseguidos, Mais usados |
| Teclas de filtro | `menu.js:343-353` | Todos/Tengo/Me faltan, Shiny, Favoritos, Maestría, Sin maestría, "No mostrar formas evolucionadas" |
| Tipo | `menu.js:367-373` | `<select>` com todos os tipos |
| Limpar | `menu.js:384` | `dexF = DEX0()` (a geração `dexGen` fica) |
| Escolhido some | `menu.js:389-390` | vai para o parceiro, se visível; senão o primeiro |
| Busca | `menu.js:393-398` | `fold` (minúsculas, sem acento); só dígitos (`^#?\d+$`) = nº exato; nome só de quem o jogador **tem**; com texto, ignora a geração |
| Filtros | `menu.js:399-406` | `own`/`miss`; shiny = `save.shiny[dex]`; tipo só casa com quem o jogador **tem**; `rootsOnly` = `Evo.isRoot` (`evo.js:985`: `rootOf(dex) === dex`) |
| Ordem | `menu.js:408-414` | desempate pelo nº; Nome põe quem tem primeiro; Recém = `save.owned[dex].at` decrescente |
| Ocupado | `menu.js:434` | qualquer filtro, busca ou ordem ≠ Nº mostra o "Limpar" |
| Vazio | `menu.js:438` | "Ninguno con estos filtros." |

No port:
- **Data de obtenção:** existe. `save.owned[dex].at` (ms), gravado por `SaveGame.pull_from_config` e `grant_shiny`
  (`scripts/save_game.gd:196, 219`), no formato do web.
- **Brilhante:** `save.shiny[dex]` (`ShinyCollection.owns`).
- **Raiz da linha:** `data/evo.json` (`root`).
- **Raridade de Pokémon:** não existe (ver D2).
- **Contador de uso, Maestria, Favoritos:** não existem.

## 2. Decisões

- **D1 — "1ª forma" (rootsOnly) desligada por padrão** (o web liga). No port, quem o jogador tem quase sempre é primeira
  forma (o gacha dá iniciais), e as formas evoluídas aparecem como **VISTO** (companheiro capturado ou evoluído na run,
  plano companheiros-captura T6) ou por brilhante da linha. Ligar por padrão esconderia justamente esses registros e o
  "· N vistos" do contador, e mudaria a lista que o jogador já conhece (hoje mostra todas). A tecla esconde quando ele
  quer. Achado: o Pikachu não é raiz (a linha começa no Pichu), então "1ª forma" o esconde, como no web.
- **D2 — Sem ordem por Raridade.** O dono disse que Pokémon não tem mais raridade no gacha (plano
  `2026-12-01-ivs-e-bolas-do-gacha`; memória "web local pode estar defasado"); o port não mostra raridade em lugar
  nenhum. O `rarity` que sobra em `data/pokedex.json` é resto do web antigo. Ordenar por ele mostraria uma escala que o
  jogador não vê. Fica Nº, Nome e Recém-conseguidos.
- **D3 — Recém-conseguidos implementado** com `save.owned[dex].at`. Quem o jogador não tem (ou não tem data) vai para o
  fim, pelo nº.
- **D4 — Tipo e busca por nome casam com quem o jogador conhece (tem ou viu).** O web usa "tem" porque lá não existe
  "visto"; no port o visto mostra nome e tipos na Pokédex, então filtrar por eles não revela nada novo. Quem nem foi
  visto ("???") só aparece pela busca de nº.
- **D5 — Busca de nº exata** (`#25` ou `25`), como no web. Antes o port achava qualquer nº que **contivesse** o texto.
- **D6 — Nome: conhecidos primeiro**, em ordem alfabética, e os "???" depois pelo nº (o web põe "tem" primeiro).
- **D7 — Limpar também zera a ordem e a busca** (o web zera `q` e `sort`); o LED acende com qualquer um deles. O
  contador "N de M" só aparece quando a lista encolhe (ordem não conta).
- **D8 — Atalhos:** [S] situação (controle: Select/Back), [T] seletor de tipo, [Del] limpar. ↑↓, PgUp/PgDn, Q/E, ←→,
  Z/C, V e as teclas da aba Mega seguem iguais. As teclas da faixa e do seletor recebem foco (Tab, setas, Enter/A).
- **D9 — Sem faixa compactada:** a faixa custa 24 px + 12 de espaço; a lista segue com 13 linhas à vista em 1280×720
  (antes 14). Não foi preciso encolher as teclas de geração.

## 3. Técnica

- **Arrays tipados montados uma vez** (`_load_index`): `_r_dex`, `_r_gen`, `_r_types` (máscara de 18 bits),
  `_r_root`, `_r_fold` (nome dobrado), `_r_rank` (posição alfabética).
- **Coleção por nº** (`_sync_have`), refeita a cada filtragem em buffers reaproveitados: `_have`
  (possui/conhece/brilhante em bits) e `_got_at` (data). Troca 969 chamadas a `owns()` por um laço sobre `owned`.
- **Filtragem** (`_fill_list`): um laço sobre a Pokédex, `_in_scope` (geração/busca) e `_passes_filters`.
- **Ordem:** chave inteira com o nº nos 11 bits de baixo (`_sort_key`), ordenada pelo `PackedInt64Array.sort()` nativo
  (sem lambda por comparação).
- **Lista virtual intacta:** as 24 linhas do pool continuam; filtrar só troca `_rows_dex` e reposiciona.
- **Seletor de tipo:** montado uma vez dentro da tela da lista, sob o vidro do LCD; abrir só repinta as 19 teclas e
  esconde a rolagem.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| F1 | Dados e filtros | arrays tipados, `_sync_have`, situação/tipo/brilhante/1ª forma, busca como no web, ordem, contador, seleção |
| F2 | Faixa e seletor | LED, teclas de LCD, seletor de tipo, atalhos, estado vazio |
| F3 | Verificação | `check_pokedex_filters`, checks da Pokédex e suíte inteira, tempos, capturas em 3 resoluções |

## 5. Critérios de aceite

1. Situação × tipo × geração × busca × brilhante × 1ª forma dão as listas esperadas num save de teste.
2. Ordem por nº, nome e recém-conseguidos; Limpar zera filtros, ordem e busca e mantém a geração.
3. Contador "N de M" com filtro; LED aceso e Limpar ligado só com algo para limpar.
4. O escolhido que some vai para o parceiro (se ficou) ou o primeiro; lista vazia mantém a ficha e mostra o aviso.
5. [S], [T], Esc (fecha só o seletor) e [Del] funcionam; ↑↓ e Q/E seguem iguais.
6. Filtrar não cria nem destrói nós da lista; cada filtragem < 16 ms.
7. Cabe em 1280×720 (lista boa), 1280×800 e 1920×1080. Capturas com e sem filtro, vazio e seletor.
8. `tools/run_checks.sh pokedex dex` e a suíte inteira passam.

## 6. Medição

A Pokédex fica fora da run: nada de `stress_horde`. Tempos com o relógio (melhor de 5, Pokédex com 969, janela).

## 7. Perguntas abertas para o dono

- Ligar a "1ª forma" por padrão, como no web (D1)?
- Faz falta alguma ordem no lugar de Raridade (por exemplo, BST ou tipo)?

## 8. Registro

### F1–F3 (2026-12-09) ✅

**Arquivos:**
- `scripts/pokedex_ui.gd`: filtros, faixa, seletor de tipo, atalhos; `_set_gen` passou a usar `_apply_filters`
  (mesmo efeito de antes: lista refiltrada, selecionado à vista, foco segue a linha).
- `tools/check_pokedex_filters.gd` (novo; o `run_checks.sh` acha `tools/check_*.gd` sozinho).
- `tools/capture_pokedex_filters.gd` (novo): as quatro capturas e o mosaico.
- `docs/pokedex-filtros.png`: mosaico 2 × 2 em 1280×720 — sem filtro; Tenho + Ord. Novos (LED aceso, "14 de 969");
  seletor de tipo; vazio (Faltam + Fogo + ✦).

**Check novo** `check_pokedex_filters`: tenho/faltam; fogo; fogo × Kanto ("3 de 151"); × tenho; × brilhante;
brilhante; tenho × 1ª forma; busca em outra geração, "char", nome de quem não conhece, "#3", "25", busca × faltam,
busca × água; tecla de geração apagada na busca; ordem por nome (e "???" depois), recém-conseguidos; Limpar; seleção que
some (parceiro, depois o primeiro, ficha junto); vazio; [Del], [S], Select/Back, [T], Esc; contagem do seletor (fogo 5, gelo
apagado); escolher água no seletor; nós da lista iguais.

**Teclas reais** (script temporário): [T] abriu o seletor com o foco em "Todos", ↓ foi para Água, Esc fechou só o
seletor (foco na tecla Tipo, Pokédex aberta), [S] → Tenho ("1 de 969" com só o inicial), o segundo Esc fechou a Pokédex.

**Tempos** (melhor de 5; cada um refiltra e refaz a ficha, como a troca de geração já fazia):

| ação | ms |
| --- | --- |
| refazer (Todos) | 5,3 |
| situação | 6,3 |
| ordem | 6,6 |
| abrir o seletor de tipo | 3,2 |
| limpar | 6,8 |
| trocar de geração | 6,4 |

**Capturas:** 1280×720 (lista com 13 linhas à vista), 1280×800 (14 linhas) e 1920×1080 (escala do `canvas_items`;
a janela ficou em 1920×1008 pela tela, conteúdo igual). Nada estourou; "1ª FORMA" cortava na primeira versão e as
proporções das teclas foram ajustadas.

**Checks:** `run_checks.sh pokedex dex` 5 de 5; suíte inteira 231 de 231 (163 s), que inclui os checks que abrem a Pokédex (`camp_t7`, `title_t1/t2`, `shiny_s7`, `mega_ui_m4`).

**Não verificado:**
- controle de verdade ligado (só eventos: Select/Back está no check);
- dica (tooltip) das teclas ao passar o mouse;
- ordem por nome com acentos de verdade na Pokédex (os nomes são em inglês; o `fold` cobre á/é/ç etc.).

## 9. Ajuste: filtro de Maestria (2026-12-09)

Pedido do dono (depois do sistema de maestria, plano `2026-12-09-maestria`, seção 8): teclas "Maestria" e "Sem
maestria" na faixa, com a lógica do web (`menu.js:410-411`).

- **Uma tecla que cicla** (desvio de forma): **MAESTRIA** → **MAESTRIA** acesa (só os seus com a 1ª medalha do tipo
  principal da linha) → **SEM MAEST.** acesa (os seus ainda sem) → apagada. O web tem dois botões, mas os dois mexem no
  mesmo campo (`dexF.mastery`), então nunca ficam ligados juntos; o port já juntou os três botões de situação do web
  numa tecla que cicla, e a faixa não tinha largura para duas teclas novas sem cortar texto. Atalho **[M]**; foco e
  Enter como as outras; o Limpar zera; o LED acende; conta no "N de M".
- **Lógica:** `_have` ganhou `MASTERY_BIT` (`Mastery.done` de cada possuído, refeito em `_sync_have`, como o brilhante);
  `_passes_filters` testa possui + medalha (com) ou possui sem medalha (sem). Quem só foi visto não entra em nenhum dos
  dois, como no web. O seletor de tipo conta com a maestria ligada (usa o mesmo `_passes_filters`).
- **Faixa:** 8 teclas cabem em 1280×720 sem cortar texto: separação 4 → 3, margem interna das teclas 4 → 3 e
  proporções iguais à largura do texto mais longo de cada tecla. A tecla do Tipo com um tipo escolhido continua cortando
  nomes longos, como antes.
- **Lista e ficha:** "MAESTRIA OBTIDA"/"MAESTRIA x%" e as medalhas na linha; 5ª aba "Maestria" (teclas de aba
  104 → 78 px e fonte 11 → 10 para as 5 caberem com o "[Q] [E]"). Ver o plano da maestria, seção 8.
- **Checks:** `check_pokedex_filters` (com maestria, sem maestria, × fogo, × faltam = vazio, [M] cicla, Limpar zera,
  LED); `check_pokedex_mastery` (linha, aba, nenhuma tecla de aba ou de filtro corta em 1280×720 em nenhum estado);
  `check_pokedex_tabs` (Q da primeira aba vai para a Maestria). Captura `docs/pokedex-maestria.png`.
