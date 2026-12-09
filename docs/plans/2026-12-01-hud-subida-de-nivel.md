# Plano: HUD de subida de nível

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T5). Aprovada com Q1, Q2 e Q3 pela proposta. Ver a seção 8.
- Pedido original (dono): "Vamos dar uma pausa nos ataques agora e seguir pra HUDs que ainda estão com
  placeholders e são essenciais pra uma run prazerosa. A primeira HUD que temos que melhorar é a de
  escolha de level up. Preciso que você pense em um layout bonito, com bastante identidade e que se
  encaixe em padrões de UX de jogos. O usuário deve conseguir ver detalhes da melhoria, assim como
  temos hoje no web."

## Resultado visível ao jogador

Ao subir de nível, o jogo pausa e abre uma tela própria, em pixel art (fonte Silkscreen, cores do
bosque), no lugar dos três botões de texto de hoje:

- **Faixa de título:** retrato do Pokémon, "Nível N!", barra de XP cheia que estoura e um resumo das
  vagas (ataques e melhorias ocupados).
- **Três cartas lado a lado**, cada uma com:
  - selo do tipo de carta: **Novo**, **Melhora**, **Evolução** (dourada) ou **Atributo**;
  - emblema do golpe (tipo + forma, os mesmos da barra de golpes) ou ícone do atributo;
  - nome e a mudança principal em uma linha;
  - nível em pontos (■■□□□) nas melhoras;
  - a tecla [1]/[2]/[3].
- **Carta em foco:** sobe alguns pixels, ganha borda na cor do tipo e um brilho.
- **Ficha de detalhes** embaixo, sempre da carta em foco (como o painel `lvl-detail` do web):
  - nome, tipo, categoria, forma e nível (Nv atual → próximo / máximo);
  - descrição do golpe e "Esta melhora: …";
  - tabela de números com **atual → próximo**, o valor que muda em verde (ou vermelho se piora):
    dano, recarga, quantidade, DPS aprox., área, duração, largura, perfuração, velocidade;
  - efeitos ao acertar (queimadura, veneno, Encharcado, Paralisia, Drenado, confusão…) com os
    números reais;
  - com que atributo o golpe evolui;
  - aviso de troca quando as vagas estão cheias;
  - para atributo: o efeito e "você tem ×n → ×n+1 / máx.".
- **Rodapé de atalhos:** [1][2][3] escolher · [← →] navegar · [Enter] confirmar.
- **Proteção contra clique acidental:** nos primeiros 0,6 s depois de abrir, nenhuma escolha vale
  (o `GUARD` do web), porque a tela abre no meio do combate, com o jogador apertando teclas.
- **Troca** (vagas cheias): a mesma tela vira "Soltar qual golpe?" / "Soltar qual melhoria?", com as
  cartas do que você tem e [Esc] para voltar.
- **Animação:**
  - entrada: o fundo escurece, a faixa desce e as cartas sobem uma a uma;
  - ao confirmar: a carta escolhida pulsa e as outras saem.
  - Tudo com o jogo pausado, curto (≤ 0,35 s) e sem segurar o jogador.

## Fora de escopo

- Do web, ficam para depois: trocar opções (`reroll`), vetar (`ban`), pular por vitamina, raridade
  das cartas (`tier`), segunda carta, cooperativo e toque (mobile).
- O sorteio das cartas (`level_offer.gd`) e as regras de aplicar a carta (`run_director.gd`) não
  mudam.
- Outras HUDs (pausa, fim de run, barra de golpes): próximas fatias.
- Som: o port ainda não tem sistema de áudio.

## 1. O que existe hoje

- **`scripts/level_ui.gd`:**
  - um `CanvasLayer` com um `ColorRect` escuro, um `Label` "Nível N" e três `Button` de 520 × 88 com
    "título\ndescrição";
  - teclas 1–3, botão "Pular melhoria" só no build de debug, troca de golpe ou atributo nos mesmos
    botões;
  - nomes de troca escritos à mão em `_swap_label`, só para golpes de fogo.
- **`scripts/level_offer.gd`:** monta as cartas
  `{kind: new|up|stat|evo, id, title, desc, replace, w, key}`. A descrição de "up" é
  `Nv. a → b. <texto da melhora>`.
- **Texto:** `moves.json` ainda tem descrições e textos de melhora em espanhol. Exemplos: "Dos
  látigos de cepa azotan…" e "+30% de distancia del látigo". Há cerca de 200 de 752 textos de
  melhora com marcas de espanhol, e o painel de detalhes vai deixar isso à vista (Q2).
- **O que dá para reaproveitar:**
  - `hud_paint.gd` já desenha em pixel art os ícones de atributo (`_ui_icon`, `STAT_ICON`) e os
    emblemas de golpe por tipo e forma (`_emblem`), em Silkscreen;
  - `move_bag.gd:81` `level_up` tem a conta de subir um nível (multiplica `dmg`, `cd`, `radius`…),
    que a ficha precisa para mostrar o "próximo".

## 2. Regras do web

- **Tela** (`index.html:816`, `#scr-levelup`):
  - `lvl-split`: lista de cartas à esquerda (`#cards`) e ficha à direita (`#lvl-detail`);
  - título "¡Nivel N!";
  - dica de teclas `<kbd>1</kbd>…`;
  - botões de trocar, vetar, pular e voltar.
- **Carta** (`js/ui/run-ui.js:523`, `renderCards`):
  - ícone no fundo da cor do tipo (`color33`), nome, selo "Nueva" / "Sustituir", chip do tipo e
    descrição, tecla;
  - foco por mouse ou teclado (`markLvlPick`) atualiza a ficha.
- **Ficha** (`run-ui.js:470`, `paintLvlDetail`; `:400`, `moveDetailHtml`):
  - cabeçalho: ícone, nome e meta (tipo · categoria · forma · `Nv.a → b/max`);
  - descrição, "Esta mejora: …" e aviso de vaga cheia;
  - linhas `ldRow` "rótulo · atual → próximo", com `up`/`down` pela direção (`low` para recarga):
    Dano base, Dano com seu ataque, Recarga (`cdUse`, piso), Quantidade, Dano por uso, DPS aprox.
    (`perUse / cdUse`, só nos kinds de `DPS_KINDS`), Área, Duração, Largura, Multi-golpe,
    Perfuração, Rebotes, Velocidade, Carga;
  - "Efeitos ao acertar" (`moveEffectsHtml`, `:300`): queimadura, veneno, lentidão, atordoamento,
    infestação, empurrão, dreno, o estado do tipo com teto e duração, teledirigido;
  - "Evolui com …" ou "Pronto para evoluir";
  - atributo: "Você tem ×n/máx → ×n+1".
- **Proteção:** `GUARD = 0.6` s (`run-ui.js:8`), em que cliques e teclas não escolhem.
- **Troca** (`run-ui.js:592`, `showReplace`): as cartas viram o que você tem, com "¿Cuál
  sustituyes? El nuevo entra al nivel 1" e [Esc] para voltar.

## 3. Decisões técnicas

- **Nós de UI:** a tela é UI e pode ser nó (`CLAUDE.md` 1.1).
  - Uma cena `scenes/ui/level_up.tscn` com `Control`s e um `Theme` próprio
    (`assets/ui/level_up_theme.tres`): Silkscreen, `StyleBoxFlat` de borda reta 2 px, cores do bosque.
  - A carta é uma cena (`level_card.tscn`) instanciada 3 vezes ao abrir a tela, não durante o
    combate.
- **Layout para 1280 × 720:**
  - faixa no topo;
  - três cartas de ~250 × 230 centradas;
  - ficha com toda a largura das cartas embaixo.
  - É o padrão de Brotato e Hades: cartas grandes, comparação fácil. O web usa lista à esquerda e
    ficha à direita (Q1).
  - `Container`s com âncoras, para escalar em outras resoluções.
- **Navegação:**
  - ações `ui_left`/`ui_right`/`ui_accept`/`ui_cancel` do Godot, então teclado e controle funcionam
    juntos;
  - mouse: passar por cima foca e clicar confirma;
  - teclas 1–3 continuam;
  - o foco abre na carta do meio.
- **Ficha com números reais:**
  - a conta de subir nível sai de `move_bag.gd` para uma função estática
    `MoveBag.leveled(move) -> Dictionary`, usada por `level_up` e pela ficha. É uma conta só, sem
    duplicar;
  - o DPS e o "dano com seu ataque" usam `atk_mul` e `cd_mul` do jogador;
  - os efeitos ao acertar leem `data/balance.json` "status" (tetos e durações, os mesmos do combate).
- **Ícones:** reaproveitar `_ui_icon` e `_emblem` de `hud_paint.gd`, movidos para um script de ícones
  compartilhado. A barra de golpes e a tela usam o mesmo desenho.
- **Animação:** `Tween` com `process_mode = ALWAYS` (a árvore está pausada).
  - O brilho da carta em foco é um shader de borda (GL Compatibility), só nas 3 cartas.
- **Desempenho:** a tela só existe com o jogo pausado, então não há laço quente. Ainda assim, nada
  é criado ou destruído por quadro; as cartas são montadas ao abrir.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T0 | Textos | descrições e textos de melhora de `moves.json` que restam em espanhol passam para o português; números intactos (Q2) |
| T1 | Esqueleto | cena, tema, faixa, 3 cartas com selo/emblema/nome/linha/pontos/tecla; foco por teclado, mouse e controle; proteção de 0,6 s; check de navegação e escolha |
| T2 | Ficha | `MoveBag.leveled`; ficha de golpe (atual → próximo, efeitos, evolução, aviso de troca) e de atributo; check com os números de um golpe conhecido |
| T3 | Troca | modo "Soltar qual…" com as cartas do que você tem, [Esc] para voltar; nomes vindos dos dados (sai o `_swap_label` à mão) |
| T4 | Acabamento | animações de entrada, foco e confirmação; brilho da carta; capturas (golpe novo, melhora, evolução, atributo, troca) |
| T5 | Verificação | checks, partida curta com subidas de nível, critérios |

## 5. Medição

- A tela abre com o jogo pausado. Medir o tempo para abrir (montar as cartas e a ficha) com o
  profiler: meta < 5 ms, para não dar um tranco ao subir de nível no meio da horda.
- Conferir que o `stress_horde` não muda (a tela não abre nele): mortes e tempo iguais.

## 6. Critérios de aceite

1. A tela mostra as três cartas com selo, emblema ou ícone, nome, mudança, pontos de nível e tecla,
   e a ficha da carta em foco com os números atual → próximo corretos. Conferido em check contra a
   conta de `level_up`.
2. Teclado (1–3, setas, Enter), mouse e controle escolhem; nos primeiros 0,6 s nada é escolhido.
3. A troca funciona com vagas cheias e volta com [Esc].
4. Capturas dos 5 estados: novo, melhora, evolução, atributo e troca.
5. Abrir a tela leva < 5 ms; checks passam.

## 7. Perguntas abertas para o dono

- **Q1 — Layout:**
  - cartas lado a lado com a ficha embaixo (proposta; padrão de Brotato e Hades, mais "jogo");
  - ou lista à esquerda com a ficha à direita, como o web (mais espaço para a ficha, menos
    identidade).
- **Q2 — Textos em espanhol:** traduzir as descrições e os textos de melhora que restam em
  `moves.json` como um passo desta fatia (proposta: T0, antes do T1, só os textos, sem mudar
  números)? Ou deixar para uma fatia de textos?
- **Q3 — Controle:** incluir navegação por controle (proposta: sim, sai de graça com as ações `ui_*`
  do Godot)?

## 8. Registro

### T0 — textos (2026-12-01) ✅

- **Descrições:** 176 das 188 de `data/moves.json` foram reescritas em português. As 12 restantes
  (golpes de Fogo) já estavam em português.
  - Muitas estavam misturadas, com palavras trocadas por máquina ("acertas todo a tu ao redor").
  - Os nomes de golpes citados em espanhol viraram os nomes do port: Dança das Espadas, Defesa de
    Ferro, Troca de Marcha, Girobola, Cabeçada de Ferro.
- **Textos de melhora:** os 752 (123 diferentes) passaram por uma tabela de tradução, sem nenhum
  texto de fora.
  - Termos fixados: "recarga", "raio", "alcance", "largura" (para `grosor`), "acúmulo",
    "perfuração", "ricochete" (para `rebote`), "projétil".
  - O sinal de menos é o hífen ASCII, como no resto do HUD, porque a Silkscreen pode não ter o "−"
    tipográfico.
- **Só texto mudou:** comparei campo a campo com a cópia anterior.
  - Fora `desc` e `ups[].text`, tudo é idêntico, inclusive a ordem das chaves e o formato compacto
    do arquivo.
  - Números, `kind`, `no_area` e o resto ficaram intactos.
- **Ferramenta:** a migração foi feita por um script de uma vez (no scratchpad, fora do repositório).
  `tools/export_roster.js` reexportaria os textos em espanhol do web, então ele não deve ser rodado
  de novo sem cuidado. Isso já valia antes, por causa dos nomes traduzidos.
- **Checks:** 56 de 56.
- **Não verificado:** a tradução foi revisada por leitura, não jogando. Alguns textos citam
  mecânicas que o port ainda não tem (crítico, clima, acúmulos de potencializador), porque a
  tradução é fiel ao web.

### T1 — esqueleto (2026-12-01) ✅

**Tela** (`scripts/level_ui.gd`, reescrito):
- **Desvio:** montada em código, como `camp_menu.gd`, e não em `.tscn`/`.tres`. A UI do port é toda
  em código, e assim cores, tamanhos e lógica ficam juntos.
- Os nós são criados uma vez no `_ready`; abrir só preenche.
- **Faixa:**
  - retrato do Pokémon (o quadro atual do sprite, num `AtlasTexture`);
  - "Nível N!" em Silkscreen 28 dourado com contorno;
  - barra verde;
  - nome do Pokémon e "a/2 ataques · b/3 melhorias".
- **Cartas:** 240 × 250, lado a lado, cada uma com:
  - selo colorido: Novo, Melhora, Evolução, Atributo, "Trocar" (golpe novo com vagas cheias) e
    "Soltar" (modo de troca);
  - tecla [n];
  - emblema de golpe ou ícone de atributo ampliado em 64 px sobre fundo da cor do tipo;
  - nome;
  - linha de mudança: tipo · forma no golpe novo, o texto da melhora na melhora, o efeito no
    atributo.
- **Pontos de nível:** quadrados desenhados, verde o que já tem e dourado o que a carta dá. A
  Silkscreen só cobre ASCII e Latin-1: não tem ■ □ nem setas, então "→" virou "»" e "← →" virou
  "[setas]".
- **Foco:** a carta em foco sobe 10 px (pela margem do suporte), ganha fundo mais claro e borda de
  3 px na cor do tipo (dourada na evolução, azul-acinzentada no atributo).
- **Ficha provisória** (o T2 a completa): nome, tipo · forma · nível, descrição e "Esta melhora: …"
  ou o aviso de vagas cheias.
- **Rodapé:** atalhos e "Pular melhoria" (só no build de debug, como antes).
- **Troca:** já usa as cartas novas, com os nomes vindos da bolsa e da tabela de atributos. Saiu a
  lista `_swap_label` escrita à mão, que só tinha golpes de Fogo. O T3 fica com o acabamento.

**Entrada:**
- **Ações do Godot:** `ui_left`, `ui_right`, `ui_accept` e `ui_cancel`, então teclado e controle
  funcionam juntos.
- **Teclas e mouse:** 1–3 escolhem direto; o mouse por cima foca e o clique escolhe.
- **Foco inicial:** a carta do meio.
- **Proteção `GUARD` = 0,6 s:** vale só para a escolha do jogador (`_player_pick`). O `_choose`
  direto, usado pelo diretor e pelos checks, não passa por ela.

**Compartilhado:**
- `scripts/ui_icons.gd` (`UiIcons`, novo): ícones de atributo, emblemas de golpe e cor do tipo, com
  cache estático. Saíram de `hud_paint.gd`, que agora usa os mesmos.
- `scripts/move_text.gd` (`MoveText`, novo): nomes em português de tipo, forma, contagem e
  categoria, com as chaves das tabelas do web.

**Achado de desempenho, corrigido:**
- Abrir a tela levava ~4,5 ms e o sorteio (`level_offer.build`) ~5,5 ms: um tranco de ~10 ms a cada
  subida de nível.
- **Causa:** `charmander._mon` relia o `pokedex.json` inteiro (900+ Pokémon) a cada chamada, e o
  sorteio relia o `moves.json`.
- **Correção:** os dois ficam guardados na primeira leitura (`_dex_by`, `_book_cache`;
  `CLAUDE.md` 2.3).
- **Resultado:** na primeira subida da run, sorteio 2,1 ms + tela 1,3 ms; nas seguintes, 0,2 +
  0,5–0,9 ms. A meta era < 5 ms.

**Checks:**
- `tools/check_level_ui_t1.gd` (novo):
  - foco inicial no meio;
  - tecla e Enter não escolhem nos primeiros 0,6 s;
  - setas param nas pontas;
  - mouse foca;
  - depois da proteção, Enter escolhe a carta em foco e a tecla 3 escolhe a terceira, com o efeito
    no jogador.
  - Com `GUARD` zerado numa mudança temporária, falha ("escolheu dentro da proteção").
- `check_t4.gd`: passa a ler `shown_texts()` e confere que toda carta tem nome e linha.
- **57 de 57.**

**Estresse** (uma rodada da referência):
- mortes iguais (7351);
- nós 978 → 1048: os ~70 nós da tela, criados uma vez e escondidos, que não são processados nem
  desenhados;
- tempo 10,30 ms, dentro do ruído das sessões anteriores. Não fiz A/B porque a tela não toca em
  sistema de massa.

**Capturas:** `hud-subida-de-nivel-t1.png` mostra as cartas sorteadas, uma mistura (melhora, golpe
novo com troca, atributo), o foco no atributo e o modo de troca.

**Não verificado:**
- controle de verdade (as ações `ui_*` foram testadas por evento, não com um controle ligado);
- outras resoluções além de 1280 × 720;
- a tela numa partida real, abrindo no meio da horda.

### T2 — ficha (2026-12-01) ✅

**Conta compartilhada:** `MoveBag.leveled(move)` (estática, em `move_bag.gd`) devolve o golpe no
nível seguinte sem mexer no original. `level_up` passou a usá-la (`merge`), então a ficha e a subida
de verdade fazem a mesma conta.

**Ficha** (`scripts/move_sheet.gd`, `MoveSheet`, novo). Mesma escolha de linhas do web
(`run-ui.js` `moveDetailHtml`, `ldRow`), com as contas do port:
- **Linhas `{rótulo, atual, próximo, direção}`:**
  - Dano base;
  - Dano com seu ataque (× `Combat.player_mul()`, só quando difere);
  - Recarga (× `cd_mul` do jogador; menor é melhor);
  - a contagem da forma (Projéteis, Orbes, Minas…, de `MoveText.COUNT_LABEL`);
  - Dano por uso (com mais de 1 por uso);
  - DPS aprox. (só nas formas de `DPS_KINDS`);
  - Área, Duração, Largura, Perfuração, Ricochetes, Velocidade e Carga, quando o golpe tem.
- **Golpe novo:** só os valores.
- **Melhora:** "atual » próximo", com o próximo em verde se melhora e vermelho se piora. Sem
  mudança, só o valor.
- **Efeitos ao acertar,** com os números de `data/balance.json`:
  - Queimadura (2 por acúmulo a cada 0,55 s);
  - Veneno (teto, % da vida, valor fixo, ritmo, duração);
  - Lentidão, Atordoa, Empurrão, Absorve vida, Teleguiado;
  - o estado do tipo: Encharcado, Paralisia, Drenado ou Confusão, com teto, duração e efeito.
- **Evolução:** "Evolui no nível máximo com <atributo>" ou "Pronto para evoluir" (`evo_needs` e os
  acúmulos do jogador).
- **Atributo:** "Você tem ×n » ×n+1/máx." (a Fruta não acumula e fica sem linha).

**Tela:**
- A ficha tem 196 px e duas colunas: à esquerda nome, meta, descrição, a mudança da carta, efeitos e
  evolução; à direita, a tabela.
- As 12 linhas são montadas uma vez e só preenchidas ao abrir.
- O "»" separa atual e próximo, porque a Silkscreen não tem "→".

**Check novo** `tools/check_level_ui_t2.gd`:
1. `next_of` bate campo a campo com o `level_up` de verdade (alcance, dano, recarga, largura, nível).
2. A linha de Área do Chicote de Vinha é "115 » 150" e melhora. Uma recarga igual fica sem seta; uma
   recarga maior aparece como pior, já com `cd_mul`.
3. Os efeitos de Planta trazem o Drenado com o teto de `balance.json`.
4. Na tela, a ficha da carta de melhora mostra Área 115 » 150, e a de atributo, ×0 » ×1/10.

Com a direção invertida numa mudança temporária, o check falha ("linha de Área… dir: -1").

**Checks:** 58 de 58.

**Abrir a tela** (sorteio + tela): na primeira vez da run, 4,0 + 3,2 ms; nas seguintes, 0,2 + ~1 ms.
A meta é < 5 ms para a tela.

**Capturas:** `hud-subida-de-nivel-t2.png` mostra a ficha de melhora (Chicote de Vinha), de golpe
novo com troca (Tempestade de Folhas) e de atributo (Reflexos).

**Não verificado:**
- Golpes com `evo_mods` (evolução): a ficha mostra os números atuais, não os da evolução.
- Linhas de formas raras (Carga, Ricochetes) só foram vistas por leitura do código, não em captura.

### T3 — troca (2026-12-01) ✅

**Visual da troca** (`run-ui.js` `setReplaceLook`):
- título "Soltar qual golpe?" ou "Soltar qual melhoria?";
- a barra da faixa fica vermelha;
- uma linha dourada diz o que entra ("Entra: Tempestade de Folhas · nível 1"; "Entra: Couraça" no
  atributo, que não tem nível);
- as cartas são o que você tem, com selo "Soltar" e borda vermelha no foco. A ficha mostra os
  números e efeitos do golpe que sai.
- O foco abre na primeira carta.

**Entrada:**
- **Botão "Voltar [Esc]"** no rodapé, só na troca, para quem joga com o mouse. Faz o mesmo que [Esc]
  e o `ui_cancel` do controle.
- **Proteção ao entrar na troca:** os 0,6 s valem de novo. A troca abre na hora do clique, e um
  clique duplo soltaria um golpe sem querer.
- **Ao voltar:** sem nova proteção (voltar é de propósito), e o foco volta para a carta que abriu a
  troca.
- **Rodapé:** mostra só as teclas que existem ([1][2] com dois golpes), aqui e nas cartas normais.

**Check novo** `tools/check_level_ui_t3.gd`:
- **Golpe novo com vagas cheias:**
  - abre a troca com título, "Entra: …", Voltar, barra vermelha, teclas certas e foco na primeira
    carta;
  - soltar dentro da proteção não vale;
  - [Esc] volta sem proteção e com o foco na carta da troca;
  - o botão Voltar faz o mesmo;
  - soltar a Folha Navalha troca pela Tempestade de Folhas.
- **Atributo com as três vagas cheias:** a troca solta Vigor e entra Couraça.
- Sem a proteção ao entrar na troca, numa mudança temporária, o check falha ("soltou dentro da
  proteção da troca").

**Checks:** 59 de 59.

**Capturas:** `hud-subida-de-nivel-t3.png` mostra a troca de golpe e a de atributo.

**Não verificado:** a troca com controle de verdade (testada só com o evento `ui_cancel`).

### T4 — acabamento (2026-12-01) ✅

**Animações** (`Tween` do próprio `CanvasLayer`, que roda com o jogo pausado):
- **Entrada:**
  - o fundo e a faixa acendem em 0,12 s;
  - a coluna desce 16 px;
  - as cartas aparecem uma a uma (0,05 s entre elas), crescendo de 90% para 100% com um leve
    passo além (`TRANS_BACK`).
  - A coluna fica num suporte livre (`_slider`), porque os contêineres não deixam animar posição.
- **Foco:** a carta sobe 10 px em 0,08 s, por um `tween_method` na margem do suporte.
- **Brilho:** a borda da carta em foco pulsa entre a cor do tipo e um tom 45% mais claro (0,45 s
  cada meia volta).
  - É uma `StyleBoxFlat` própria, para não mexer no cache das outras.
  - **Desvio:** o plano previa um shader de borda. A `StyleBoxFlat` animada dá o mesmo efeito sem
    material novo.
- **Saída ao confirmar (0,2 s):** a escolha é aplicada na hora e o jogo volta a correr. A carta
  escolhida cresce para 108%, as outras e o fundo apagam, e a tela some.
  - Durante a saída, a tela não aceita entrada e não bloqueia o mouse.
  - `is_open()` diz se ela está aberta de fato. `close_cards(true)` fecha sem animação.
  - Uma nova subida no meio da saída cancela a saída e reabre a tela.

**Ajuste de ficha:** na carta de evolução, sai a linha "Evolui no nível máximo com…", porque a carta
já é a evolução.

**Checks:**
- `tools/check_level_ui_t4.gd` (novo):
  - a entrada começa transparente e termina opaca, com escala 1 e coluna no lugar;
  - o brilho roda;
  - ao escolher, a tela fica fechada para entrada mas visível, sem bloquear o mouse e recusando
    outra tecla;
  - some depois da saída;
  - uma nova subida na saída reabre.
- `check_t4.gd` e `check_level_ui_t1`/`t3` passam a usar `is_open()`.
- **60 de 60.**

**Abrir a tela** (sorteio + tela): na primeira vez da run, 2,1 + 1,8 ms; nas seguintes,
0,2 + 0,8–1,3 ms.

**Estresse** (uma rodada da referência):
- mortes iguais (7351);
- nós 1115: 1048 no T1, mais as linhas da ficha (T2), o Voltar e a linha "Entra" (T3) e o suporte
  da animação. Tudo é criado uma vez e fica escondido.
- tempo 10,01 ms.

**Capturas:** `hud-subida-de-nivel-t4.png` mostra a entrada (2 quadros depois de abrir), golpe novo,
melhora, atributo, evolução (borda dourada) e troca.

**Não verificado:** o movimento das animações ao vivo (as capturas são quadros parados) e a sensação
numa partida.

### T5 — verificação (2026-12-01) ✅

**Partida curta automatizada** (script temporário, já apagado):
- Bulbasaur na clareira com a horda e `dev_god`, `--fixed-fps 60`, seed 7.
- A cada 4 s, ganha XP para duas subidas.
- As escolhas entram pelo caminho real de entrada (`Input.parse_input_event` com teclas 1–3, 50
  quadros depois de abrir).
- **Resultado:** do nível 1 ao 18, 20 escolhas, 6 delas trocas (golpe e atributo), sem erro.
- **Captura:** `hud-subida-de-nivel-partida.png` mostra a tela no meio da partida (nível 8, vagas
  cheias, "Trocar" e atributo, com a horda atrás).

**Pico de ~80–90 ms (corrigido depois da fatia):** na partida, três quadros passaram de 80 ms, 4
quadros depois de uma subida abrir a tela. A investigação separada (`2026-12-01-pico-subida-de-nivel.md`)
mostrou que era a **própria sonda**: ela capturava a tela (`get_image` + `save_png`, ~86 ms) justamente
nesses quadros, o que explica também o mesmo pico na cópia anterior à fatia. Não era o jogo. A mesma
investigação achou e corrigiu um travamento real de até 174 ms no primeiro uso de um golpe (shaders
frios do FireFx), fora desta fatia.

- **Ganho medido de quebra:** o `add_xp` que abre a tela caiu de 7–12 ms (antes) para 3–4 ms
  (depois), efeito do cache de JSON do T1.

**Ajuste visto na partida:** a Perfuração 999 (o "atravessa tudo" de `moves.json`) aparecia como
"999" na ficha. Agora aparece como "todos".

**Checks:** 60 de 60, em duas rodadas seguidas da suíte.

**Critérios de aceite:**
1. ✅ **Cartas e ficha:** as três cartas mostram selo, emblema ou ícone, nome, mudança, pontos e
   tecla, e a ficha mostra atual » próximo. `check_level_ui_t2` confere os números contra o
   `level_up` de verdade.
2. ✅ **Entrada:**
   - teclado (1–3, setas, Enter), mouse e controle (ações `ui_*`) escolhem;
   - nada é escolhido nos primeiros 0,6 s (`check_level_ui_t1`);
   - na partida, a escolha entrou pelo caminho real de entrada.
3. ✅ **Troca:** funciona com vagas cheias, volta com [Esc] e com o botão Voltar, e tem a proteção ao
   entrar (`check_level_ui_t3`); 6 trocas na partida.
4. ✅ **Capturas dos 5 estados:** golpe novo, melhora, evolução, atributo e troca
   (`hud-subida-de-nivel-t4.png`), mais a entrada e a partida.
5. ✅ **Tempo para abrir:** < 5 ms (~1 ms; 1,8–3,2 ms na primeira vez da run). Checks passam.

**Não verificado:**
- controle de verdade ligado (só eventos `ui_*` simulados);
- outras resoluções além de 1280 × 720;
- a sensação das animações ao vivo, jogando à mão;
- os números do golpe evoluído na ficha da carta de evolução (mostra os atuais);

### T6 — ajustes do dono (2026-12-01) ✅

Pedido (depois do T5): "1 - Não precisa ter o pokemon […] aquela barra superior pode ser trocada
apenas por uma mensagem de level up, indicando o novo nível dele. 2 - O ícone das habilidades está
muito grande. 3 - Na seção de baixo […] o texto está muito jogado. Tudo está quase na mesma fonte.
"Encharcado:" é um exemplo. 4 - Melhorias, como Reflexo, não tem um indicador de quantas o jogador
já possui e quanto é o limite."

1. **Faixa:** sem retrato, nome e vagas. Fica só "Subiu de nível!" (verde, 12) sobre "Nível N" (32,
   dourado com contorno) e um traço de 220 px, tudo centrado. Na troca: "Vagas cheias" e a barra em
   vermelho, com o título "Soltar qual…" e "Entra: …".
2. **Ícone:** saiu o quadro de 72 px acima do nome. Agora há um quadro de 44 px ao lado do nome, com
   escala inteira para a pixel art ficar nítida (emblema 16 px × 2, ícone de atributo 12 px × 3). A
   carta baixou de 250 para 172 px.
3. **Hierarquia da ficha:**
   - nome em 16 branco;
   - meta apagada;
   - descrição em 12 clara;
   - os blocos são `RichTextLabel` com o rótulo em negrito e colorido: "Esta melhora" e "Vagas
     cheias" em dourado; o nome de cada efeito na cor do tipo, com "•"; "Evolução" em dourado;
   - o detalhe vem em texto normal ao lado;
   - "Ao acertar" vira um cabeçalho pequeno.
   - O texto que vem dos dados passa por escape de `[`.
4. **Acúmulos de atributo:**
   - a carta mostra pontos (verde o que tem, dourado o que esta carta dá) quando o teto cabe em 12
     (Reflexos 10, Corrida 8, Couraça 12…), mais a contagem "n/teto";
   - teto maior (Potência 40) fica só no número;
   - sem teto (Vigor, Síntese) aparece "×n · sem limite";
   - a ficha continua com "Você tem ×n » ×n+1/teto".

**Texto errado corrigido:**
- A captura do dono mostrava "Saraivada: +1 projétil na Brasa" para o Squirtle. No port, o
  `count_add` vale para qualquer golpe do sistema de tiros (`charmander.gd:640`), e no web é "+1
  proyectil en los ataques que disparan". O texto virou "+1 projétil nos golpes que disparam".
- "Órbita extra" virou "+1 orbe nos golpes de órbita" (`orbit_add` vale para toda órbita).

**Checks:** 60 de 60 (os títulos "Nível N" seguem compatíveis com os checks).

**Capturas:** `hud-subida-de-nivel-ajustes.png` mostra o Squirtle com melhora (Jato d'Água), golpe
novo (Raio de Bolhas) e atributo (Reflexos 3/10).
