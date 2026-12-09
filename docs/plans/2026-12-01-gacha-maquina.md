# Plano: gacha como máquina de cápsulas

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T1 a T5). Aprovada em 2026-12-01 ("Aprovar e começar"; Q1, Q2 e Q3 pela proposta).
- Pedido original (dono): "A próxima coisa que vamos refatorar visualmente é o Gatcha, que hoje está
  extremamente simples e mal feito. Preciso que pense em uma HUD bem bonita, com bastante identidade,
  seguindo o padrão de arte que estamos utilizando no jogo. Ela deve transmitir a emoção e dopamina de
  um gatcha".

## Resultado visível ao jogador

O gacha vira uma **máquina de cápsulas em pixel art**, no mesmo estilo do acampamento e da Pokédex
(contorno escuro, cores fortes, Silkscreen). A tela tem três momentos.

**1. A máquina (escolher e girar):**
- **Máquina no centro:**
  - letreiro vermelho com a região do banner ("◀ KANTO ▶", trocada com ←→ ou clique);
  - cúpula de vidro cheia de cápsulas coloridas que balançam de leve;
  - corpo com a manivela e a boca de saída.
- **Ao lado, o que pode sair:** os sprites dos iniciais do banner, em fileira, com silhueta para os
  que você ainda não tem e a contagem "12 / 63 seus".
- **Tickets** como canhotos: "🎫 12" e "×10 1".
- **Botões:** **[Enter] Girar ×1** e **[X] Girar ×10**; com ticket ×10 e menos de 10 tickets comuns,
  o ×10 usa o ticket ×10 (a regra de hoje).
- **Sem tickets:** o botão treme e mostra de onde eles vêm ("caem na partida: 1 a cada 750
  selvagens; os chefes podem soltar o ×10").

**2. A cápsula (a expectativa):**
- A manivela gira, a cúpula sacode e uma cápsula rola pela boca e quica no chão.
- **A cápsula já tem a cor da raridade:** cinza (comum), verde (incomum), azul (rara) ou roxa
  (épica). Brilhante tem uma faixa de arco-íris. É a dica antes da revelação, para criar expectativa.
- A cápsula treme mais forte quanto maior a raridade, racha e abre com **raios de luz na cor da
  raridade**, um clarão e faíscas. Rara para cima tem um pequeno tremor de tela; brilhante tem o
  dobro de faíscas, com estrelas.

**3. A revelação (a recompensa):**
- O Pokémon sobe do clarão como silhueta e ganha cor num estalo, com a raridade ("Rara!") e o nome.
- **Novo:** selo verde "NOVO!" que bate na tela com um pulinho.
- **Repetido:** "+23 moedas", com as moedas voando até o contador (o reembolso do web; ver Fora de
  escopo e Q2).
- **×10:**
  - as 10 cápsulas caem numa grade 5 × 2 e abrem uma a uma, rápido;
  - **a de maior raridade fica por último**, com a abertura completa;
  - [Enter] adianta;
  - no fim, o resumo: quantos novos, as moedas dos repetidos e o melhor da tiragem em destaque.
- [Enter] volta à máquina para girar de novo. Esc fecha.

**Proteção:** durante a animação, Enter só adianta; nunca gasta outro ticket sem querer.

## Fora de escopo

- Do web: bolas do caça-níqueis e IVs, traços (`Traits`), banner de Halloween e "Mão experta".
  O port não tem esses sistemas.
- Brilhante como coleção própria (o web guarda `save.shiny`). No port, o brilhante só desbloqueia a
  espécie, como hoje; a tela o celebra, mas não há sprite brilhante salvo. Ver Q3.
- Sons: o port ainda não tem áudio.

## 1. O que existe hoje

- **`scripts/gacha_ui.gd`** (167 linhas): título, linha de tickets, abas de geração, um parágrafo de
  regras, botões "Tirar 1" e "Tirar 10", e um sprite com "Nome · novo/repetido" em texto. Sem
  animação.
- **`scripts/gacha_roll.gd`:** a regra. Cada forma inicial (raiz da linha evolutiva, sem lendário,
  com sprite) da geração tem a mesma chance; brilhante 1%; ×10 usa um ticket ×10 se não houver 10
  comuns. Usa a RNG `Rng.gacha` (seed). **Repetidos não dão nada.**
- **Abertura:** a máquina de gacha do cenário do acampamento abre a tela (`title_screen.open_gacha`).
  O `check_camp_t5` usa isso.

## 2. Regras do web

`js/systems/gacha.js`:
- 9 banners de região;
- cada forma inicial do banner com a mesma chance (`G.U.pick`), sem lendário;
- brilhante 1/100 (`SHINY_RATE`);
- custo: ×1 = 1 ticket, ×10 = 10 tickets ou 1 ticket ×10 (`costOf`).
- **Repetido vira moedas:** `REFUND = {1: 12, 2: 23, 3: 45, 4: 90, 5: 225}` pela raridade; brilhante
  repetido vale o triplo.
- **Raridade do gacha:** `G.Evo.gachaRarity` (`js/data/evo.js:1029`), a raridade da raiz da linha,
  com um cache próprio. Ler `buildGachaRarity` no T1 para conferir se bate com `pokedex.json`.
- **Nomes e cores:** `RARITY_NAME` (Comum, Pouco comum, Rara, Épica, Lendária) e `RARITY_COLOR`
  (`#9fb1c9`, `#5fe08a`, `#4fb4ff`, `#c47bff`, `#ffcb3d`).
- **Banner de Kanto no port:** 32 comuns, 23 incomuns, 4 raras e 4 épicas.

## 3. Decisões técnicas

- **Máquina e cápsula desenhadas em código** (`scripts/gacha_machine.gd`), como o corpo da Pokédex:
  - pixel art em grade de 2 px, com contorno, luz e sombra;
  - a cúpula com cápsulas que balançam (seno por cápsula, sem física);
  - a manivela com ângulo animado.
- **Luz e efeitos:**
  - raios da abertura num shader (`shaders/gacha_burst.gdshader`, GL Compatibility): raios em
    leque girando, na cor da raridade;
  - faíscas com `CPUParticles2D` na camada da UI (poucas; é UI, não massa);
  - tremor de tela com `Cam`/offset da própria tela.
- **Sequência:** uma máquina de estados simples (`idle → girando → caindo → tremendo → abrindo →
  revelado`, e a grade do ×10). Cada estado é um `Tween`. A tiragem é feita antes da animação
  (`Roll.pull`), então fechar no meio não perde nada.
- **Reembolso dos repetidos** (Q2): `REFUND` vai para `data/balance.json` ("gacha") com a origem;
  `Roll.pull` devolve `refund` e soma as moedas no `SaveGame`, como o web.
- **Estilo comum:** `UiStyle` (fim de run) e `UiIcons`. A tela segue montada em código.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Regra | raridade do gacha conferida com o web; `refund` dos repetidos em `balance.json`; `Roll.pull` devolve raridade e reembolso; check com seed |
| T2 | Máquina | máquina desenhada (letreiro, cúpula com cápsulas, manivela), banner com ←→, fileira do que pode sair, tickets, botões, falta de ticket; capturas |
| T3 | Cápsula e revelação ×1 | manivela, queda, tremor pela raridade, abertura com raios e faíscas, revelação com raridade, NOVO ou moedas; Enter adianta; capturas |
| T4 | Tiragem ×10 | grade 5 × 2, abertura em sequência com a melhor por último, resumo; capturas |
| T5 | Verificação | checks (os de hoje e os novos), uso completo, tempos, critérios |

## 5. Medição

- Fora da run: nada de `stress_horde`.
- Tempo para abrir a tela e girar (sem travar um quadro: < 16 ms). A animação roda a 60 FPS.

## 6. Critérios de aceite

1. A regra continua: mesma chance por inicial, brilhante 1%, custos e ticket ×10. Repetidos devolvem
   as moedas do web pela raridade (check com seed).
2. A máquina, a cápsula com a cor da raridade, a abertura com luz e a revelação existem para ×1 e
   ×10, com a melhor por último no ×10. Capturas de cada momento.
3. Enter adianta sem gastar ticket a mais; Esc fecha; teclado, mouse e controle.
4. Os checks de hoje passam (`check_camp_t5` abre o gacha pelo cenário).

## 7. Perguntas abertas para o dono

- **Q1 — Visual:** máquina de cápsulas (proposta; combina com o acampamento e com a ideia de "tirar
  uma cápsula") ou outra ideia (caça-níqueis como o web, ovo chocando, Poké Bola abrindo)?
- **Q2 — Reembolso:** dar moedas pelos repetidos, como o web (proposta)? Hoje o repetido não dá nada,
  o que tira a graça de girar quando já se tem quase tudo.
- **Q3 — Brilhante:** só celebrar na revelação (proposta, sem sistema novo) ou já guardar os
  brilhantes numa coleção (fatia própria)?

## 8. Registro

### T1 — Regra (2026-12-01)

- **Raridade do gacha:** a do `pokedex.json` não batia com a do web (Kanto: 32/23/4/4 no port contra
  32/18/9/4 no web). O web calcula a raridade em `buildGachaRarity` (`js/data/evo.js:1000-1035`):
  por geração, lendário = 5 e o resto das formas iniciais ordenado pela soma de atributos (`bst`),
  50 % comuns, 28 % incomuns, 14 % raros e o resto épicos. O port não tem `bst` nem a marca de
  lendário, então **`tools/export_gacha.js`** roda o código do web e grava
  **`data/gacha_rarity.json`** (512 formas iniciais: 219 / 122 / 61 / 30 / 80 lendários).
- **Banner:** `gacha_roll.banner(gen)` (antes `_banner`) usa essa tabela para tirar os lendários.
  Tamanho por geração igual ao `bannerList` do web nas 9: 63, 48, 63, 38, 63, 31, 43, 36, 47.
- **Reembolso:** seção `gacha` no `data/balance.json` (`refund` 12/23/45/90/225, `shiny_refund_mul`
  3, `shiny_one_in` 100, com `_src`), lida pelo `Balance`. `Roll.pull` devolve `rarity` e `refund`
  por item e soma as moedas com o novo `SaveGame.add_coins` (a gravação vem do `changed` da tirada,
  uma vez por tirada, como antes).
- **Desvio (Q3):** o port não guarda brilhantes; o brilhante conta como repetido quando a espécie já
  é sua e paga o triplo. No web, o brilhante é repetido quando a linha já tem um brilhante.
- **Check `tools/check_gacha_t1.gd`:** banner de Kanto 63 com 32/18/9/4 e sem lendário; reembolso
  do `balance.json`; tiragem de 10 só de repetidos devolve REFUND pela raridade e soma no SaveGame;
  mesma seed, mesma tiragem; novos sem reembolso; brilhante 22 em 3000 (seed 99); ×10 com ticket ×10;
  sem ticket não tira.

### T2 — Máquina (2026-12-01)

- **`scripts/gacha_machine.gd` (`GachaMachine`):** a máquina em pixel art numa grade de 3 px, desenhada
  em código: letreiro vermelho com lâmpadas que piscam em pares e nove pontos do banner; cúpula de
  vidro com 28 cápsulas (pilha de seed fixa, uma brilhante de arco-íris) que balançam; corpo com
  manivela, fenda do ticket e boca de saída. Guarda também `capsule(idx)` (a cápsula em pixel art
  por raridade e a brilhante, para a revelação do T3), `draw_ticket` (canhoto) e as cores e nomes
  das raridades. `crank_angle`, `agitation` e `shake` já existem para o T3 animar.
- **`scripts/gacha_ui.gd` reescrito:** fundo noturno com feixe de luz e piso; título e canhotos de
  ticket (comum laranja, ×10 verde-água) com a quantidade; máquina com o nome do banner no letreiro
  e setas `<` `>`; painel "O QUE PODE SAIR" com uma célula por inicial do banner (melhores
  primeiro, moldura na cor da raridade, silhueta pelo shader da Pokédex para quem você não tem,
  sprites por carga em thread), contagem "N / 63 SEUS", legenda por raridade e as chances;
  botões grandes GIRAR x1 [Enter] e GIRAR x10 [X] com o custo embaixo (usa o ticket ×10 quando
  faltam comuns). Sem ticket: botão treme e a mensagem diz de onde eles vêm.
- **Controles:** ←→ (nos botões), setas do letreiro e LB/RB trocam o banner com volta; X (ou X do
  controle) gira ×10; Enter gira ×1; Esc fecha (o título cuida).
- **`Roll.can_pull(count)`:** a regra de custo num lugar só; `pull` a usa.
- **Temporário:** `_spin` mostra o resultado em uma linha de texto; a cápsula e a revelação
  entram no T3 e substituem isso.
- **`tools/check_gacha_t2.gd`:** abre em < 16 ms, uma célula por inicial, a mais rara primeiro, os
  sprites carregam, só os 3 seus sem silhueta, ←→ com volta (troca de banner < 16 ms), x1, X com 10
  comuns, X só com o ticket ×10, e sem ticket nada é gasto com a mensagem. **`tools/capture_gacha.gd`**
  salva as capturas (máquina, banner de Teselia, depois de girar, sem ticket); revistas à mão.
- **Achado:** `set_anchors_preset` sozinho deixava a tela com tamanho 0 (as âncoras da direita
  caíam fora); usa `set_anchors_and_offsets_preset`.
- **Verificação:** 68 checks passam (`check_camp_t7` pedia o botão `Tirar1`; o nome foi mantido).
  `save.json` intacto. Não conferido: controle físico (LB/RB/X) e o tempo em máquina fraca.

### T3 — Cápsula e revelação ×1 (2026-12-01)

- **Sequência (≈5,4 s), toda em `Tween`, a tiragem já feita antes de começar:** véu escurece; a
  manivela dá duas voltas com as cápsulas da cúpula agitadas e a máquina tremendo; a cápsula (na cor
  da raridade; arco-íris se brilhante) sai pela boca, quica no chão e vai ao centro crescendo;
  treme cada vez mais forte (amplitude, batidas e duração crescem com a raridade, e mais ainda no
  brilhante) com um brilho crescendo por trás; abre num clarão com as metades voando, raios na cor da
  raridade, faíscas (16 + 14 por nível, o dobro no brilhante, com arco-íris) e, de Rara para cima ou
  brilhante, tremor de tela; o Pokémon sobe como mancha de luz e ganha as cores num estalo; entram
  a raridade ("RARA!", "BRILHANTE!" com cor que gira), o nome e o selo **NOVO!** que bate na tela,
  ou "REPETIDO +N MOEDAS" com moedas voando até o contador do cabeçalho (o número sobe no fim).
- **Contador de moedas** novo no cabeçalho (ícone de moeda em pixel art), que só sobe no fim da cena.
- **Enter / X / clique** adiantam (`custom_step` em todas as animações) e, no fim, voltam à máquina;
  nenhum ticket extra é gasto durante a cena. Fechar a tela no meio recolhe a cena (a tiragem e as
  moedas já estavam no save).
- **Shaders:** `shaders/gacha_burst.gdshader` (brilho + raios em fatias e degraus, `blend_add`, cor
  ou arco-íris) e `shaders/gacha_reveal.gdshader` (silhueta clara que ganha cor com um clarão). Ambos
  em GL Compatibility.
- **Sprite recortado no conteúdo** (`Image.get_used_rect`; as folhas têm folga e o Gyarados saía
  pequeno) com escala inteira até 240 px.
- **Medição (janela, 60 FPS):** chamar `_spin` custava 16 ms e a cena tinha dois engasgos de 20–22 ms.
  A causa era o carregamento síncrono da folha do sprite e a compilação dos shaders na primeira
  vez. Agora a folha é pedida em thread ao girar e usada depois da manivela, e a cena é desenhada
  uma vez, quase transparente, ao abrir a tela (`_warm`). Resultado: `_spin` 1 ms e nenhum quadro
  acima de 18 ms (jitter do vsync) em 540 quadros.
- **`tools/check_gacha_t3.gd`:** gira gasta o ticket e abre a cena; contador de moedas fixo até o fim;
  a manivela gira; adiantar leva ao fim com o Pokémon; repetido mostra moedas e não o selo; contador
  final = save; Enter volta; novo mostra o selo e não as moedas; brilhante tem rótulo e arco-íris;
  fechar no meio recolhe. `tools/capture_gacha_spin.gd` salva 8 quadros de cada fase de três tiragens
  (comum novo, brilhante épico novo, rara repetida); revistos à mão.
- **Verificação:** 69 checks passam; `save.json` intacto. Não conferido: sensação de tempo em
  máquina fraca e com controle físico; o ×10 ainda mostra o resumo em texto (T4).

### T4 — Tiragem ×10 (2026-12-01)

- **Sequência (≈8,5 s, tudo adiantável):** véu, manivela e as **dez cápsulas** saem da boca e caem cada
  uma na sua casa de uma **grade 5 × 2** (176 × 210 px, escalonadas de 70 ms); depois abrem **da pior
  para a melhor, uma a cada 0,22 s**: a cápsula some, a moldura ganha a cor da raridade (branca no
  brilhante), o Pokémon estala (silhueta que ganha cor), com nome, selo (NOVO!, +moedas ou
  BRILHANTE!) e faíscas próprias da casa; Rara para cima dá um tremorzinho de tela.
- **A melhor por último:** nota = raridade × 2 + 1 se brilhante (empate: a que saiu antes). Ela
  deixa a casa, vai ao centro e faz a **abertura completa do ×1** (a grade escurece): mesma função
  `_finale` do ×1, sem duplicar. Em seguida a cena do centro se apaga e a casa dela ganha a moldura
  grossa.
- **Resumo:** "N NOVOS  +M MOEDAS" (as moedas voam e o contador do cabeçalho sobe) e "MELHOR DA
  TIRAGEM: NOME (RARIDADE)". Enter volta à máquina.
- **Limpeza:** as faíscas viraram um emissor por casa mais o do centro (`_spark_burst`; o emissor de
  arco-íris à parte saiu); o resumo temporário em texto do T3 foi removido.
- **Medição (janela, 60 FPS, 840 quadros):** `_spin(10)` 1,1 ms; quadros entre 18,5 e 20,9 ms em
  alguns pontos da sequência (a linha de base da tela, sem cena, já mostrou 18 ms por jitter de
  vsync; a abertura de cada casa recorta o sprite, ~2 ms); nenhum engasgo isolado. Não medido em
  máquina fraca.
- **`tools/check_gacha_t4.gd`:** x10 gasta 10 tickets e abre a cena; contador de moedas fixo até o
  fim; no meio já há casas abertas (e não todas); adiantar chega ao fim; a melhor tem a maior nota e
  abre por último; as dez casas terminam (sprite, nome, selo, sem cápsula); resumo com novos e moedas
  certos; contador final = save; o Pokémon do centro sai; Enter volta e esconde a grade; só
  repetidos: moedas pagas = save. `tools/capture_gacha_ten.gd` salva 12 quadros da sequência
  (seed 5: 8 novos, melhor = Tangela, rara); revistos à mão.
- **Verificação:** 70 checks passam; `save.json` intacto.

### T5 — Verificação (2026-12-01)

- **`tools/check_gacha_t5.gd` (entrada de verdade pelo `Input`):** o foco abre em Tirar1; → e ←
  trocam o banner; Enter gira (1 ticket); Enter na cena adianta sem gastar; Enter no fim volta;
  X gira o ×10 usando o ticket ×10; o clique do mouse adianta e volta; Enter gira de novo; Esc no meio
  da cena fecha o gacha e recolhe a cena, com os tickets gastos só uma vez cada.
  (Achado do teste: ganhar Pokémon novos pode completar missões do diário, que dão tickets; isso é
  do diário, não do gacha.)
- **Checks:** 71 passam (os 66 antigos, `check_gacha_t1` a `t5`); `check_camp_t5` e `check_camp_t7`
  abrem o gacha pelo cenário. `save.json` intacto (mesmo carimbo e md5).
- **Critérios de aceite:**
  1. **Regra:** mesma chance por inicial (banners com o tamanho do web nas 9 gerações), brilhante
     1 em 100, custos e ticket ×10, moedas dos repetidos pela raridade (×3 no brilhante) — `check_gacha_t1`.
  2. **Máquina, cápsula na cor da raridade, abertura com luz e revelação, ×1 e ×10 com a melhor por
     último, capturas de cada momento** — `capture_gacha.gd`, `capture_gacha_spin.gd`,
     `capture_gacha_ten.gd`; `check_gacha_t2` a `t4`.
  3. **Enter adianta sem ticket a mais; Esc fecha; teclado e mouse** — `check_gacha_t5`. O controle
     (X, LB/RB) está ligado mas **não foi testado com um controle físico**.
  4. **Checks de hoje** — todos passam.
- **Tempos:** abrir a tela < 16 ms; trocar de banner < 16 ms; `_spin` 1 ms (×1 e ×10); quadros da
  cena em 18–21 ms em alguns pontos, com vsync a 60 Hz (a tela parada já mostrava 18 ms).
- **Não verificado:** máquina fraca, controle físico, e o jogo web lado a lado em estatística de
  tiragens (a regra foi conferida por código e por seed, não por amostra grande do web).
- **Fora de escopo mantido:** bolas e IVs, traços, banner de Halloween, brilhante como coleção
  (Q3), sons.
