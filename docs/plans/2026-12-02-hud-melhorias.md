# Plano: HUD das melhorias (Tenda de Pesquisa)

- Data: 2026-12-02
- Estado: **concluída** em 2026-12-02 (T1 a T7). Aprovada em 2026-12-02 ("Aprovar e começar"; Q1 a Q5 pela proposta).
- Pedido original (dono): "A próxima melhoria de HUD que vamos fazer é na tela de melhorias (de pokemon e
  de treinador). a versão inicial que criamos está muito simples e fora dos padrões visuais que estamos
  aplicando no restante do jogo. Crie uma nova versão pra ele, com bastante identidade, e que seja claro,
  organizado e fácil de usar".

## Resultado visível ao jogador

A aba **Progresso** vira a **Tenda de Pesquisa**: uma tela cheia, no mesmo padrão da Pokédex e do gacha
(abre por cima do acampamento, Esc volta), aberta pela aba Progresso ou **clicando na tenda do cenário**.
O visual é o de um **caderno de campo**: um quadro de madeira escura à luz de lampião, com **fichas de
papel** presas por fita, cada uma com um ícone em pixel art e tinta, no estilo do resto do jogo (contorno
escuro, Silkscreen).

```
┌─ TENDA DE PESQUISA ──────────────── [POKÉMON] [TREINADOR] ───── ◉ 4.200 moedas ── [Esc] ─┐
│ ┌─ Ficha do parceiro ──┐  ┌────────────┐ ┌────────────┐ ┌────────────┐                  │
│ │  (sprite animado     │  │ ♥ VITALIDADE│ │ ✊ FORÇA    │ │ 👢 PASSADA │                  │
│ │   no palco)          │  │ +8 de vida  │ │ +4% de dano│ │ +3% veloc. │                  │
│ │  CHARMANDER   ◀ ▶    │  │ ▮▮▮▯▯▯▯▯▯▯  │ │ ▮▮▮▮▮▯▯▯▯▯ │ │ ▮▮▯▯▯▯▯▯   │                  │
│ │  Charmander›Charm.›  │  │ +24 → +32   │ │ +20% → +24%│ │ +6% → +9%  │                  │
│ │  PONTOS  12 / 60     │  │ [◉ 98 comprar]│ [◉ 143    ] │ [◉ 120    ] │                  │
│ │  ▮▮▮▮▮▯▯ medalhas    │  └────────────┘ └────────────┘ └────────────┘   (3 × 3 fichas)   │
│ │  SEU BÔNUS           │  ┌────────────┐ ┌────────────┐ ┌────────────┐                  │
│ │  ♥ +24  ✊ +20% ...  │  │ ⏱ REFLEXOS │ │ 🛡 COURAÇA  │ │ 🌱 SÍNTESE │                  │
│ └──────────────────────┘  └────────────┘ └────────────┘ └────────────┘                  │
│ [aviso: por que não dá para comprar, ou o que a compra fez]            Setas · Enter comprar │
└─────────────────────────────────────────────────────────────────────────────────────────┘
```

**Aba Pokémon**
- **Ficha do parceiro (esquerda):**
  - o sprite animado num palco com a cor do tipo, o nome e os tipos;
  - **◀ ▶ trocam o Pokémon** (qualquer um que o jogador tenha; as melhorias valem para a linha evolutiva
    dele; Q2);
  - a **linha evolutiva** ("Charmander › Charmeleon › Charizard");
  - o **medidor de pontos** ("12 / 60") em segmentos, com as três **medalhas** (Fácil, Normal, Difícil)
    acesas conforme o jogador venceu com a linha e o que cada uma dá (teto 70, 85, 100);
  - o **"Seu bônus"**: o total de cada melhoria já comprada, numa lista curta com os ícones (vida +24,
    dano +20 %...), para o jogador ver o que tem sem somar de cabeça.
- **Fichas (direita), 3 × 3:** cada melhoria é uma ficha com
  - o **ícone** num medalhão na cor do atributo, o nome e o efeito por nível ("+8 de vida");
  - o **nível em marcas** (um segmento por nível, até 10), preenchidas com tinta;
  - **"agora → próximo"** ("+24 → +32 de vida"), para decidir sem calcular;
  - o **preço** num selo de moeda: dourado se dá para pagar, apagado com "faltam 120" se não, "MÁXIMO"
    carimbado no último nível e "TETO" quando a linha usou todos os pontos.

**Aba Treinador:** as 5 fichas do treinador (Fortuna, Sorte de tickets, Ímã, Ímã de tickets, Arranque)
no mesmo desenho, com a frase "valem em todas as partidas, com qualquer Pokémon" e o **"Seu bônus"** ao lado
(por exemplo "+16 % de moedas").

**Comprar:** Enter, A ou clique, **na hora**: a marca nova acende com um estalo de luz, o saldo desce contando,
o selo de preço faz um pulinho, faíscas saem da ficha; ao fechar o último nível, o carimbo "MÁXIMO" bate na
ficha. Sem moedas, a ficha balança e a barra de aviso diz quanto falta. As setas andam entre as fichas (o
foco fica na que acabou de comprar, para comprar de novo), Q/E (ou LB/RB) trocam de aba.

**A aba Progresso do acampamento** passa a mostrar o resumo (parceiro, pontos, moedas) e um botão grande
"Abrir a tenda", e a tenda do cenário também abre a tela.

## Fora de escopo

- **Mecânicas novas:** Redistribuir com reembolso (`respec`), Poképontos, as melhorias do web que o port
  ainda não honra (moves iniciais, espaços, crítico, veneno, shiny, baús, itens...), Maestria e Pesquisa.
  A tela deixa espaço para o Redistribuir, mas ele é uma fatia própria.
- Sons (o port ainda não tem áudio).

## 1. O que existe hoje

Captura: `docs/plans/hud-melhorias-hoje.png`.

- **`camp_menu.gd`** (`_build_progress`, `show_upgrade_kind`, `set_upgrades`, `_upgrade_row`, ~150 linhas): o
  painel direito do acampamento (430 px de largura) com duas abas de texto, a linha de saldo e uma **lista
  rolável de botões** com quatro textos cada (nome, efeito, "Nv. 3/10", "98 moedas").
- **`title_screen.gd`** (`_refresh_upgrades`, `_on_upgrade`, `upgrade_note`): monta as linhas a partir do
  autoload `Upgrades` e compra no `Upgrades.buy`.
- **Problemas:** sem ícones nem cor; o nível é só um número; o efeito é "+8 de vida" sem dizer quanto o
  jogador já tem nem quanto ganha; só se vê ~5 linhas sem rolar; não dá para ver as melhorias de outro
  Pokémon; o teto de pontos e as medalhas são uma frase; a compra não tem retorno visual (só o texto muda);
  o painel é estreito e destoa da Pokédex e do gacha.
- **Dados (`data/upgrades.json` e `data/trainer.json`):** do Pokémon (9, as que o port honra): Vitalidade
  (+8 de vida, máx 10), Força (+4 % de dano, 10), Passada (+3 % de velocidade, 8), Reflexos (−3 % de
  recarga, 8), Couraça (+2 % de defesa, 8), Síntese (+0,2 de vida/s, 5), Sabedoria (+5 % de experiência,
  8), Amplitude (+5 % de área, 8) e Braços Longos (+6 % de alcance corpo a corpo, 8). Do treinador (5):
  Sorte de tickets, Ímã, Fortuna, Ímã de tickets e Arranque. Custo do nível: `round(base · grow^nível /
  10) · 10` (`Upgrades.cost`). Teto de pontos do Pokémon: 60, ou 70/85/100 conforme a dificuldade mais
  alta vencida com a linha (`Upgrades.cap_of`, `beaten_of`).

## 2. Como o web faz (fonte)

`index.html` `#scr-upgrades` e `js/ui/menu.js renderUpgrades`: duas abas (Pokémon, Treinador); na aba
Pokémon, o sprite no palco, um **seletor de Pokémon** (qualquer um que o jogador tenha), "Puntos: 0 / 60",
a dica "Vence Fácil para subir el tope a 70", o botão Redistribuir (modo de edição com reembolso de 50 %) e a
lista de melhorias; na aba Treinador, a frase "valem en todas las partidas". O web é uma lista; a
inspiração visual aqui é nossa (Q3). Mecânica e números ficam como no web.

## 3. Decisões técnicas

- **Tela própria em código** (`scripts/upgrades_ui.gd`), no padrão da Pokédex e do gacha: nós criados uma
  vez, `UiStyle`/`UiIcons`, Silkscreen; aberta por `title_screen._show_screen("upgrades")`. O painel
  antigo sai do `camp_menu` (sem código morto): a aba Progresso vira o resumo.
- **Fichas por papel desenhado em código** (grade de 3 px, contorno, fita, sombra), como o corpo da
  Pokédex e a máquina do gacha; nada de imagem nova além dos ícones.
- **Ícones em pixel art** (estendem `UiIcons`): hoje há coração, punho, bota, relógio, escudo, broto,
  ímã, livro e área. Faltam alcance, moeda, ticket e arranque; saem do mesmo desenho em grade.
- **Texto "agora → próximo":** o `unit` do web ("+8 de vida", "+3% de velocidade", "-3% de recarga") é
  analisado uma vez numa pequena `UpgradeText` (valor por nível, sinal e resto da frase): "agora" = valor ×
  nível, "próximo" = valor × (nível + 1), sem texto novo nos dados.
- **Seletor de Pokémon:** `Upgrades.level/cost/buy` já recebem o `dex`; a tela só passa o escolhido.
  `RunConfig.owned` dá a lista.
- **"Seu bônus":** soma `valor × nível` de cada melhoria, pelo mesmo `UpgradeText`; vale a linha inteira.
- **Compra viva:** `Tween`s na própria tela (marca que acende, contagem do saldo, pulinho do preço, faíscas
  com poucos `CPUParticles2D`, carimbo). Tudo é UI, não é massa.
- **Entrada:** foco por geometria entre as fichas; Q/E e LB/RB trocam a aba; ←→ no palco trocam o Pokémon;
  mouse com hover; o foco volta para a ficha comprada.
- **Dados e regras:** `Upgrades` continua sendo a fonte da verdade (custo, teto, bloqueios, compra). Nenhum
  número muda.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Texto e dados | `UpgradeText` (valor por nível, agora e próximo, soma do bônus), lista dos Pokémon que o jogador tem, ícones que faltam; check |
| T2 | Tela e quadro | `upgrades_ui.gd`: quadro de madeira e lampião, cabeçalho (abas, saldo, voltar), abertura pela aba e pela tenda, Esc; o resumo na aba Progresso; capturas |
| T3 | Fichas | fichas de papel 3 × 3 com ícone, marcas de nível, agora → próximo, selo de preço e seus estados (comprar, faltam moedas, máximo, teto); foco e mouse; capturas |
| T4 | Ficha do parceiro | palco com o sprite animado, nome e tipos, ◀ ▶ (Q2), linha evolutiva, medidor de pontos com medalhas, "Seu bônus"; capturas |
| T5 | Comprar com vida | marca que acende, saldo contando, pulinho, faíscas, carimbo MÁXIMO, balançar sem moedas, barra de aviso |
| T6 | Aba Treinador e limpeza | as 5 fichas e o bônus; tira o painel antigo e o `_upgrade_*` do `camp_menu`; adapta os checks de hoje |
| T7 | Verificação | checks, uso completo com entrada real, tempos, critérios |

## 5. Medição

- Fora da run: nada de `stress_horde`. Abrir a tela e trocar de aba ou de Pokémon sem passar de um quadro
  (< 16 ms); a tela parada e as animações a 60 FPS (a oscilação de vsync da máquina mostrou 18 a 20 ms).

## 6. Critérios de aceite

1. A tela abre pela aba Progresso e pela tenda do cenário, e Esc volta ao acampamento com o foco certo.
2. Cada ficha mostra ícone, nome, efeito, nível em marcas, "agora → próximo" e o preço com o estado certo
   (comprar, faltam N moedas, máximo, teto), com os números de `Upgrades`.
3. Comprar muda nível, saldo, pontos e "Seu bônus" na hora, com o retorno visual; sem moedas, avisa quanto
   falta; nada além do que `Upgrades.buy` já fazia.
4. A ficha do parceiro mostra pontos, medalhas e teto certos, e trocar o Pokémon (Q2) mostra e compra as
   melhorias dele.
5. A aba Treinador tem as 5 fichas e o bônus total.
6. Teclado, mouse e controle (foco, Q/E, Enter, Esc); nenhum painel antigo sobra.
7. Os checks de hoje passam (adaptados onde a tela mudou) e o `save.json` do dono fica intacto nos testes.

## 7. Perguntas abertas para o dono

- **Q1 — Formato:** **tela cheia "Tenda de Pesquisa"**, aberta pela aba Progresso (que vira um resumo com o
  botão "Abrir a tenda") e pela tenda do cenário, no padrão da Pokédex e do gacha (proposta); ou **um painel
  largo no lugar**, mantendo o cenário visível à esquerda?
- **Q2 — Escolher o Pokémon:** **◀ ▶ na ficha do parceiro para ver e comprar as melhorias de qualquer
  Pokémon que você tem**, como no web (proposta); ou só o parceiro atual, como hoje?
- **Q3 — Identidade visual:** **caderno de campo** (quadro de madeira, fichas de papel presas com fita,
  lampião) (proposta, combina com a tenda e destoa de propósito da Pokédex e do gacha); ou algo mais
  "tecnológico" (laboratório) ou no estilo de cartas escuras da subida de nível?
- **Q4 — Comprar:** **na hora, sem confirmar** (proposta: os preços são baixos e a compra é do que você
  escolheu); ou pedir um segundo Enter?
- **Q5 — Melhorias que o port ainda não honra:** **ficam escondidas** (proposta); ou aparecem como fichas
  "em breve", apagadas, para mostrar o que vem?

## 8. Registro


### T1 — Texto e dados (2026-12-02)

- **`scripts/upgrade_text.gd` (`UpgradeText`):** o `unit` do web ("+8 de vida", "-3% de recarga", "+0,2 de
  vida/s", "+40 moedas ao começar") é analisado uma vez (valor por nível com sinal, se é %, e o resto da
  frase, com o espaço). `total(unit, nível)` dá o efeito naquele nível ("+24 de vida", "-6% de recarga",
  "+0,6 de vida/s"; decimais com vírgula, inteiros sem casa), `next(unit, nível, máx)` o do próximo (vazio no
  máximo) e `value` o número, para somar o "seu bônus". Sem texto novo nos dados; frase sem número volta como
  veio.
- **Ícones** (`UiIcons`): `UPGRADE_ICON` liga cada id das 14 melhorias que o port honra a um desenho de
  12 × 12 e `upgrade_icon(id)` o devolve. Os que existiam (coração, punho, bota, relógio, escudo, broto,
  livro, área, ímã) foram reaproveitados; **novos: `reach` (braço com punho, Braços Longos), `coin`
  (Fortuna), `coins` (pilha de moedas, Arranque), `ticket` (Sorte de tickets) e `tmag` (ímã laranja, Ímã de
  tickets)**. Conferidos numa folha ampliada.
- **`tools/check_upgrade_text_t1.gd`:** os 6 formatos de `unit` dos dados (valor, % e resto), totais (inteiro,
  decimal, negativo, zero), próximo nível e máximo, frase sem número; todo `unit` das melhorias do port
  analisa; todo id tem ícone de 12 × 12, e os cinco novos são desenhos diferentes entre si e do coração.
  `tools/capture_upgrades.gd` salva a tela de hoje (usada nas comparações).
- **Verificação:** 78 checks passam; `save.json` sem alteração.

### T2 — Tela e quadro (2026-12-02)

- **`scripts/upgrades_ui.gd`:** a Tenda de Pesquisa em tela cheia, no mesmo padrão da Pokédex e do gacha
  (um filho da moldura do título, `_show_screen("upgrades")`, fade de entrada, Esc volta). Visual: o interior
  da **tenda de lona** (degradê com emendas verticais) à luz de um **lampião pendurado** em pixel art, com um
  halo de cinco círculos que treme de leve (soma de senos, sem aleatoriedade); um **quadro de madeira** com
  tábuas de tons e veios diferentes (seed fixa), moldura com bisel e quatro pregos.
- **Cabeçalho:** título "TENDA DE PESQUISA", abas **POKÉMON** e **TREINADOR** como etiquetas de madeira (a
  ativa em dourado, com Q e E ao lado; Q e E também trocam), o saldo com a moeda em pixel art e **VOLTAR [ESC]**.
- **`scripts/paper_card.gd` (`PaperCard`):** a ficha de papel reutilizável (sombra no quadro, contorno escuro,
  linhas de caderno, faixa de cor na borda e fita no alto), em código. O quadro já tem os lugares: a **ficha
  do parceiro** (288 × 548) e **9 fichas** (3 × 3, 208 × 174) na aba Pokémon ou **5** na aba Treinador, ainda
  vazias; o conteúdo vem nos T3 e T4.
- **Como abre:** o botão **Tenda de Pesquisa** no alto da aba Progresso (`camp_menu`, sinal
  `upgrades_requested`) e **a tenda do cenário** (`PROP_ACTIONS`: `tent_research_open` → "upgrades"); abrir
  marca a aba Progresso, e Esc fecha com o foco de volta no botão da tenda.
- **Estado intermediário:** a lista antiga das melhorias continua na aba Progresso até o T6 (a nova ainda não
  tem as fichas para comprar); então a tela nova é só o quadro por enquanto.
- **Medição (janela):** abrir 1,2 ms, trocar de aba 0,4 ms e nenhum quadro acima de 20 ms nos 360 seguintes
  (o lampião redesenha o fundo a cada quadro).
- **`tools/check_upgrades_ui_t2.gd`:** não começa aberta; o botão da aba abre e marca Progresso; saldo certo;
  9 e 5 lugares de ficha; Q e E trocam a aba e o título da ficha lateral; Esc volta com o foco em "Tenda"; o
  clique na tenda do cenário abre a tela. `tools/capture_upgrades.gd` ganhou `--tenda`; capturas revistas
  (Pokémon e Treinador).
- **Verificação:** 79 checks passam; `save.json` sem alteração.

### T3 — Fichas (2026-12-02)

- **A ficha de melhoria** (`upgrades_ui._build_card`, 208 × 168, `PaperCard` com a faixa na cor da melhoria): um
  **medalhão** redondo em pixel art com o ícone (cor por melhoria: vida vermelha, dano laranja, velocidade
  azul, recarga amarela, defesa aço, regeneração verde, experiência roxa, área ciano, alcance rosa, moedas
  e arranque dourados, tickets laranja, ímã vermelho); o **nome** e o **efeito por nível** ("+8 de vida"); "NÍVEL
  3 / 10" e as **marcas** (um segmento por nível, cheios com a cor da melhoria e brilho em cima, vazios como
  casas de tinta); **"AGORA +24"** e **"PRÓXIMO +32"** (só o valor, `UpgradeText.amount`; "nada ainda" no nível 0,
  "NO MÁXIMO" no fim); e o **selo de preço** em quatro estados: **COMPRAR 190** (dourado, com a moeda),
  **FALTAM 3980** (cinza-papel, vermelho-tinta), **MÁXIMO** (verde) e **TETO ATINGIDO** (vinho, quando a
  linha usou todos os pontos).
- **Grade 3 × 3** na aba Pokémon e 5 fichas na aba Treinador, com os números todos do `Upgrades` (nível, custo,
  bloqueio). Um botão transparente cobre cada ficha: **foco por geometria** (anel branco), hover claro, clique
  ou **Enter compram**; Q e E trocam a aba e levam o foco para a primeira ficha; ao abrir, o foco vai para a
  primeira.
- **Comprar** (`_buy`): chama `Upgrades.buy`, repinta todas as fichas e o saldo e mostra o aviso na barra de baixo
  (vermelho: "Faltam N moedas.", "Esta melhoria já está no máximo.", o texto do teto); a barra de baixo também
  tem a dica dos controles. Nada mudou nas regras.
- **Limpeza:** a frase do bloqueio saiu do `title_screen` (`_block_text`) para `Upgrades.block_text`, usada pela
  tela nova e pelo painel antigo (uma só cópia).
- **Ajustes depois da primeira captura:** o "por nível" repetido saiu (as frases longas quebravam em três linhas
  e batiam no nível), e "agora" e "próximo" passaram a mostrar só o valor (a frase inteira era cortada); os
  nomes foram para 11 px para caber "Sorte de tickets".
- **`tools/check_upgrades_ui_t3.gd`:** textos, marcas, agora e próximo e o selo de compra da Vitalidade; Reflexos no
  máximo; Síntese sem nível; foco inicial na primeira ficha; **Enter de verdade** compra o nível, desconta as
  moedas, repinta a ficha e o saldo; sem moedas avisa quanto falta e o selo vira FALTAM; no máximo avisa; o teto
  de 60 pontos mostra TETO ATINGIDO; E leva o foco ao Treinador. `check_upgrade_text_t1` cobre `amount`.
- **Verificação:** 80 checks passam; `save.json` sem alteração. Capturas revistas (Pokémon e Treinador).
- **Pendente:** a ficha do parceiro e o "Seu bônus" ainda estão em branco (T4); o retorno visual da compra (T5).

### T4 — Ficha do parceiro (2026-12-02)

- **A ficha lateral (aba Pokémon)**, em papel com a faixa dourada:
  - **Palco** (240 × 124): o **sprite animado** do Pokémon (`PmdSprite` da pose parada, na maior escala inteira de
    1 a 3 que cabe) sobre um piso em degraus, com o fundo na cor do primeiro tipo; **◀ ▶** nas pontas
    (botões com foco: da primeira coluna de fichas, ← leva ao ◀, o que dá acesso ao controle).
  - **Nome**, "Nº 004" e os **tipos** em etiquetas na cor do tipo.
  - **Linha evolutiva**: "Charmander > Charmeleon > Charizard" (o primeiro ramo, "(+N)" se há mais).
  - **Pontos**: "PONTOS 27 / 70" e uma **barra de 100 pontos** com marcas em 60, 70, 85 e 100: dourada até o gasto,
    **riscada acima do teto que a linha tem hoje**; embaixo as **três medalhas** (Fácil, Normal, Difícil) acesas
    com um visto quando o jogador venceu com a linha, cada uma com o teto que dá; e a dica "Vença o Normal com
    esta linha para subir o teto a 85." (ou "Esta linha já tem o teto máximo.").
  - **"Seu bônus"**: o total de cada melhoria comprada ("+24 VIDA", "+20% DANO", "-24% RECARGA"), com o ícone, em
    duas colunas; só entra o que tem nível ("Nenhuma melhoria ainda." se nada).
- **Escolher o Pokémon (Q2):** ◀ ▶ (e **Z e C**) andam entre os que o jogador tem, por número, com volta; as
  fichas, o saldo de pontos, as medalhas e o bônus passam a ser os dele, e **comprar vale para a linha dele**.
  Abrir a tela de novo volta ao parceiro (`open()`; o título chama `open` em vez de `refresh`).
- **Aba Treinador:** a ficha lateral vira só o **"Seu bônus"** do treinador, em uma coluna maior ("+16% MOEDAS"),
  com a frase "Valem em todas as partidas, com qualquer Pokémon."
- **`Upgrades.cap_at(tier)`:** o teto de cada dificuldade (60, 70, 85, 100), para a barra e as medalhas.
- **`tools/check_upgrades_ui_t4.gd`:** nome, número, tipo, linha evolutiva, pontos (16 / 70) e dica; bônus certo
  e só do que tem nível; ▶ para o Squirtle (0 / 60, dica do Fácil, fichas dele); comprar para o Squirtle não toca
  o Charmander; C para o Bulbasaur (dois tipos), Z Z de volta; o bônus do treinador; abrir de novo volta ao
  parceiro. Capturas revistas; um ajuste: os rótulos do "Seu bônus" batiam no valor.
- **Medição (janela):** abrir 1,9 ms, trocar de Pokémon 1 a 2,5 ms, nenhum quadro acima de 20 ms em 360.
- **Verificação:** 81 checks passam; `save.json` sem alteração.

### T5 — Comprar com vida (2026-12-02)

- **Compra que deu certo** (`upgrades_ui._celebrate`, tudo em `Tween`s da própria tela, sem massa):
  - **a marca nova acende**: um clarão branco com um halo que cresce 3 px e apaga em 0,5 s sobre o segmento que
    acabou de ser preenchido (`_draw_marks` lê `flash_i` e `flash`);
  - **o saldo desce contando** do valor de antes ao novo em 0,4 s, com um piscar rosado;
  - **o selo de preço pula** (sobe 8 px e quica de volta) e **a ficha dá um tranco** para cima;
  - **faíscas** na cor da melhoria saem da marca nova (14; **36 no último nível**), por um `CPUParticles2D`
    compartilhado;
  - **o "Seu bônus" da melhoria pisca** e a **barra de pontos** também;
  - **no último nível, o carimbo "MÁXIMO!"** (verde, torto) bate no meio da ficha (escala 3 → 1 com um estalo),
    fica 1,1 s e some;
  - **a barra de baixo** diz o que aconteceu, em dourado: "VITALIDADE  NÍVEL 4: +32 DE VIDA".
- **Compra que não dá** (sem moedas, no máximo ou no teto): a ficha **balança** (±7 px em 6 passos de 40 ms) e
  volta ao lugar, o selo pisca em vermelho e a barra diz o motivo ("Faltam N moedas." e as outras frases do
  `Upgrades.block_text`), em vermelho.
- **Um efeito por ficha por vez:** cada efeito guarda o seu `Tween` (`_tweens`) e o anterior é morto antes do
  novo, então comprar várias vezes seguidas não deixa a ficha fora do lugar.
- **`tools/check_upgrades_ui_t5.gd`:** a marca nova é a certa (índice 3), faíscas 14 e sem carimbo; o saldo
  começa no valor de antes e chega ao certo; o clarão e o bônus piscando; o selo, a ficha e a marca voltam ao
  lugar; o último nível dá carimbo, 36 faíscas e o selo MÁXIMO, e o carimbo bate (escala 1, opaco) e some;
  sem moedas a ficha balança, avisa quanto falta e volta ao lugar. `check_upgrades_ui_t3` passou a esperar a
  animação do saldo e a mensagem de sucesso. `capture_upgrades --compra` salva quadros no meio das animações;
  revistos (marca acendendo; carimbo).
- **Verificação:** 82 checks passam; `save.json` sem alteração.

### T6 — Aba Treinador e limpeza (2026-12-02)

- **A aba Treinador** já estava pronta nos T3 a T5 (as 5 fichas, o "Seu bônus" do treinador e a frase "valem em
  todas as partidas"); aqui entrou só a limpeza e a ligação final.
- **A aba Progresso do acampamento virou o resumo:** a frase de sempre, o botão **Tenda de Pesquisa** com o
  parceiro, os pontos da linha e as moedas ("Charmander · 0 / 60 pontos · 500 moedas") e a nota de que a tenda
  do cenário também abre o caderno; o painel ficou compacto como o das outras abas (antes era alto, para a
  lista). O foco da aba cai no botão. `camp_menu.set_upgrades_summary` substitui `set_upgrades`.
- **Código antigo removido (sem código morto):**
  - do `camp_menu`: as duas abas internas, a lista rolável de botões, a linha de saldo e de pontos, o aviso, o
    sinal `upgrade_requested`, `UPGRADE_KINDS` e os nove campos `_upgrade_*`, `_kind_buttons`, `_points`,
    `_purse`, `show_upgrade_kind`, `_upgrade_row`, `upgrade_note` e `_top_of_upgrades` (~130 linhas);
  - do `title_screen`: `buy_upgrade`, `_block_text` (já movido no T3) e `_partner_dex`; `_refresh_upgrades` só
    monta o resumo.
- **Checks adaptados:** `check_upgrades_t3` (que testava o painel antigo) foi reescrito para o fluxo novo e
  mantém o que importava: resumo e foco no botão, Braços Longos comprado pela tenda (+6% de alcance e custa
  120), compra do treinador, trocar de parceiro muda o resumo e a tenda do cenário aberta. `capture_upgrades`
  sem `--tenda` salva o resumo.
- **Verificação:** 82 checks passam; `save.json` sem alteração pelos testes (o carimbo e o md5 são os da última
  jogada do dono). Capturas revistas.

### T7 — Verificação (2026-12-02)

- **Achado na verificação:** com o balanço e o tranco da compra movendo a ficha inteira (o botão de foco era filho
  dela), apertar ↓ logo depois de comprar, no meio do quadro da animação, pulava o foco para a primeira ficha
  (a navegação por foco olha a posição). Os **botões de foco agora ficam na tela, parados no lugar da ficha**;
  o papel é que balança e dá o tranco. Os botões ganharam nome próprio (`Botao_tipo_id`).
- **`tools/check_upgrades_ui_t7.gd` (só entrada de verdade pelo `Input`):** Enter no botão da tenda abre; o foco
  cai na Vitalidade e Enter compra (nível e saldo conferem com o `Upgrades`); → leva à Força e Enter compra;
  ↓ leva à Couraça e Enter compra; ← leva aos Reflexos e, na primeira coluna, o foco passa para os botões do
  palco, e Enter troca para o Squirtle (as melhorias dele começam zeradas, as do Charmander não mudam); E vai
  ao Treinador com o foco na primeira ficha e Enter compra a Fortuna; Q volta; Esc volta ao acampamento com o
  foco no botão da tenda e o resumo certo ("Charmander · 3 / 60 pontos"); o clique na tenda do cenário abre
  de novo (no parceiro) e Esc fecha.
- **Checks:** **83 passam** (os 78 de antes da fatia, mais `upgrade_text_t1`, `upgrades_ui_t2` a `t5` e `t7`,
  com o `check_upgrades_t3` reescrito). `save.json` sem alteração pelos testes.
- **Tempos (janela, 60 FPS):** abrir a tela 1,9 ms; trocar de Pokémon 1 a 2,5 ms; **50 compras seguidas, uma a
  cada dois quadros** (todas as animações juntas), a pior levou 2,3 ms e nenhum quadro passou de 20 ms em 375.
- **Varredura:** nenhuma referência ao painel antigo no código (`show_upgrade_kind`, `upgrade_requested`,
  `set_upgrades`, `upgrade_note`, `buy_upgrade`, `Melhoria_*`).
- **Critérios de aceite:**
  1. **Abre pela aba Progresso e pela tenda do cenário; Esc volta com o foco certo:** `check_upgrades_ui_t2`, `t7`.
  2. **Cada ficha mostra ícone, nome, efeito, nível em marcas, "agora → próximo" e o preço com o estado certo,
     com os números do `Upgrades`:** `check_upgrades_ui_t3` (COMPRAR, FALTAM n, MÁXIMO, TETO ATINGIDO).
  3. **Comprar muda nível, saldo, pontos e bônus na hora, com retorno visual; sem moedas avisa quanto falta:**
     `check_upgrades_ui_t3`, `t5`; as regras são as de `Upgrades.buy`, sem mudança.
  4. **Ficha do parceiro com pontos, medalhas e teto; trocar de Pokémon mostra e compra as melhorias dele:**
     `check_upgrades_ui_t4`, `t7`.
  5. **Aba Treinador com as 5 fichas e o bônus total:** `check_upgrades_ui_t4`, `t7`, `check_upgrades_t3`.
  6. **Teclado, mouse e controle; nenhum painel antigo sobra:** `check_upgrades_ui_t7` (teclado real), botões e
     hover por mouse nas fichas, ◀ ▶ alcançáveis pela seta (controle); varredura sem sobras. **O controle físico
     não foi testado.**
  7. **Checks de hoje passam, `save.json` intacto nos testes:** 83 de 83.
- **Não verificado:** controle físico; máquina fraca; o jogo web lado a lado (o desenho é nosso, de propósito); a
  redistribuição com reembolso, que ficou fora de escopo e é uma fatia própria.
- **Fora de escopo, mantido:** Redistribuir com reembolso, Poképontos, as melhorias do web que o port ainda não
  honra, Maestria e Pesquisa, sons.
