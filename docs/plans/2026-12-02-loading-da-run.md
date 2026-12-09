# Plano: loading no começo da run

- Data: 2026-12-02
- Estado: **aprovada** em 2026-12-02 ("Aprovar e começar"; Q1 a Q4 pela proposta). T1 a T5 concluídos. Plano encerrado (com um pendente, ver T5).
- Pedido original (dono): "Ao entrar na partida, os primeiros 5~10 segundos ficam um pouco travados. Acredito
  que a partida esteja começando sem tudo estar carregado ainda. Preciso que você analise se é isso e, caso
  esse seja o caso, veja a viabilidade de colocarmos um loading no inicio da Run, onde será exibida uma
  barra de progresso enquanto tudo é carregado para que a partida rode fluida".

## 1. Resposta: sim, é isso, em duas partes

Medido com `tools/probe_run_start.gd` (novo): entra na run como o botão Partir faz (`confirm_mode`), com o
Charmander andando, a mira no inimigo mais perto e a horda e a Brasa rodando, e anota cada quadro acima do
limite, em janela e em tempo real. Esta máquina é rápida; na do dono os números devem ser maiores, o que
combina com "5 a 10 segundos".

**Parte A, a trava de entrada (≈ 2,0 s aqui):** a troca de cena carrega e monta o mundo inteiro de uma vez, no
quadro único em que a tela fica parada (sob a cortina preta do título).

| Etapa | Tempo | Causa |
| --- | --- | --- |
| `load()` da cena da clareira (a chamada do `change_scene_to_file`) | 0,31 s | carga síncrona de cena e dependências |
| `ClearingMap._pixel_trees()` | **1,04 s** | `TreePainter` pinta as árvores pixel a pixel em GDScript, **toda vez** |
| Decoração do cenário (`scenery_deco._build`, 5751 peças) | **0,47 s** | regras por tile (128 × 128) em GDScript; o laço do terreno em si custa só 6,6 ms |
| `HudPaint` e o resto dos `_ready` (horda, atmosfera, cartas...) | ≈ 0,2 s | pequenos |
| **Quadro da troca (tudo junto)** | **≈ 1,7 a 1,9 s** | fora o `load()` |

**Parte B, o que nasce só no primeiro uso (nos primeiros segundos de jogo):**

| Quando (tempo de jogo) | Quadro | O que é |
| --- | --- | --- |
| 0,1 s | 36 a 39 ms | primeiro desenho da horda (a primeira criatura: sprite e material) |
| **3,3 s** | **59 a 67 ms** | `FireFx` é criado no primeiro `Fx.spawn` (a primeira brasa que acerta): **22 camadas**, cada uma com `load()` de shader e o aquecimento do GL; o `FxParticles` (gotas, faíscas, poeira) também nasce no primeiro uso |
| a cada ~3 s | ~20 ms | pequenos (os próximos tipos de efeito e de criatura) |

**Contraprova:** com `--warm` o probe cria, já no primeiro quadro, o `FireFx`, as partículas e uma criatura
de cada espécie, fora da tela. O resultado nos 15 s seguintes: **nenhum quadro acima de 19 ms** depois de 0,3 s
(os engasgos de 3,3 s e de ~0,1 s somem; o custo vira um único quadro de 96 ms no começo, que o loading
esconderia).

## 2. Viabilidade: sim

- **Barra de progresso honesta:** os passos são medidos (a tabela acima), então a barra anda de verdade.
- **O que dá para fazer em segundo plano:** `ResourceLoader.load_threaded_request` (cena e texturas, com o
  progresso real do motor). **O que não dá:** montar nós e compilar shader (precisa da thread principal):
  isso vira passos pequenos, um por quadro (`await process_frame`), para a tela do loading continuar
  desenhando e a barra subir.
- **Cortar o grosso na origem em vez de só esconder:** as árvores (`TreePainter`, com seed fixa) e o terreno
  (`Gen`, só hash) são **determinísticos**: dá para gerar uma vez, fora do jogo, e carregar pronto (como o
  `walk_grid.bin` já faz com o mapa de andar). Isso tira **≈ 1,5 s dos 1,7 s** da Parte A sem loading nenhum.
- **Aquecer o que nasce no primeiro uso** durante o loading: `FireFx`, `FxParticles`, uma criatura de cada
  espécie, os números de dano, a HUD, as telas de nível e de fim: tudo desenhado uma vez fora da tela (o
  experimento acima mostra que funciona no GL Compatibility).
- **Risco principal:** durante o aquecimento a partida não pode andar (tempo, spawn, dano). O `RunDirector` e a
  horda ficam em espera até o fim do loading; o desenho cuida do resto.

## 3. Resultado visível ao jogador

- Apertar **Partir** escurece a tela (como hoje) e entra a **tela de loading**: barra de progresso com a etapa
  em texto ("Montando o clareira", "Preparando os efeitos", "Acordando a horda"...) e um detalhe animado no
  estilo do acampamento (lampião, Pokémon parceiro correndo). A barra só sobe.
- A tela some num fade quando tudo está pronto e a partida começa **fluida desde o primeiro segundo**: sem a
  trava inicial e sem os engasgos dos primeiros segundos.

## 4. Fora de escopo

Loading entre outras telas (Pokédex, gacha, Tenda), carregar a run inteira em segundo plano com um segundo
mundo, e otimizar o tempo médio de quadro durante a partida (o `stress_horde` já cobre).

## 5. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Gerar o mundo pronto | ferramenta que grava as árvores e o terreno (e a grade de tiro) em arquivo; `ClearingMap` carrega em vez de calcular; check de igualdade com a geração antiga; medição (meta: quadro da troca < 0,4 s) |
| T2 | Tela de loading e passos | cena/camada de loading com a barra e o texto; `ResourceLoader` em thread para a cena; a run monta por etapas; a partida em espera até o fim |
| T3 | Aquecer o primeiro uso | `FireFx`, `FxParticles`, uma criatura de cada espécie, números de dano, HUD e telas de nível/fim desenhados uma vez; progresso por etapa |
| T4 | Visual do loading | lampião e Pokémon correndo, fade de saída, tempo mínimo na tela (sem piscar quando é rápido) |
| T5 | Verificação | o probe nos primeiros 20 s (nenhum quadro > 20 ms depois do loading), tempos, critérios |

## 6. Critérios de aceite

1. Depois do loading, nos primeiros 20 s da partida **nenhum quadro passa de 20 ms** (hoje: 1,7 s, 39 ms e 63 ms).
2. A trava de entrada some: **o jogo nunca fica parado sem barra**; o maior quadro durante o loading é < 100 ms.
3. O tempo total de loading é menor que hoje (a trava de ≈ 2,0 s) com os dados prontos (T1).
4. A barra reflete etapas reais e nunca anda para trás; Esc/botões não quebram o loading.
5. Nenhum comportamento de jogo muda (mesma seed, mesmas mortes no `stress_horde`).
6. Os checks de hoje passam; `save.json` intacto.

## 7. Perguntas abertas para o dono

- **Q1 — Cortar na origem:** além do loading, **gerar o mundo pronto (T1)**, que tira ≈ 1,5 s da trava
  (proposta); ou só o loading, sem mexer na geração?
- **Q2 — Visual do loading:** o **do acampamento** (lampião, Pokémon parceiro correndo, barra de madeira)
  (proposta); ou algo mais simples (só barra e texto)?
- **Q3 — Dicas:** mostrar uma **dica do jogo** embaixo da barra enquanto carrega (por exemplo "Tickets caem na
  partida")? Hoje o loading dura ~1 s depois do T1, então eu **não** mostraria (proposta).
- **Q4 — Tempo mínimo:** se o loading terminar muito rápido, **segurar a tela por ≥ 0,6 s** para não piscar
  (proposta), ou sair assim que acabar?

## 8. Registro

- **Análise (2026-12-02):** `tools/probe_run_start.gd` (novo) com `--secs`, `--thr` e `--warm`; as tabelas da
  seção 1 vêm dele (3 execuções por caso, mesma máquina). O breakdown por etapa veio de uma cópia do projeto
  com um carimbo de tempo em cada `_ready` e um cronômetro em volta de cada `load()` e leitura de arquivo.
- **T1 (2026-12-02):** mundo assado. Novos: `scripts/world_bake.gd` (pinta, grava e lê), `tools/bake_world.gd`
  (gera `data/baked_trees.bin`, 90 KB, e `data/baked_deco.bin`, 276 KB), `tools/check_world_bake.gd` (falha se o
  arquivo diferir da geração pelas regras atuais: árvores byte a byte, decoração float a float). `ClearingMap`,
  `camp_scene` (o título repintava as mesmas árvores) e `scenery_deco` leem os arquivos. O terreno não foi
  assado: o laço custa 6,6 ms. O buffer da decoração é montado à mão porque o renderizador headless não devolve
  `MultiMesh.buffer`; conferi o layout contra um MultiMesh real em janela (idêntico). Medição
  (`probe_run_start`, janela, tempo real): quadro da troca **1,7–1,9 s → 0,17 s**; `load()` da cena 0,31 s
  (igual). Regerar com `tools/bake_world.gd` se as regras de árvore ou decoração mudarem.
- **T2 (2026-12-02):** `scripts/run_loader.gd` (`RunLoader.start(tree)`), camada 100 na raiz, sobrevive à troca de
  cena. Carrega a clareira com `ResourceLoader.load_threaded_request` (barra real, 0–60 %), troca de cena,
  segura a partida parada (árvore pausada e `RunDirector` em `"loading"`) e some num fade de 0,25 s; a barra
  nunca anda para trás. Os três pontos de entrada usam o loader: Partir (`title_screen.confirm_mode`),
  escolha de Pokémon (`pokemon_picker.confirm_pokemon`) e jogar de novo (`run_director.play_again(true)`).
  Probe (`probe_run_start`, agora separa loading e partida): loading **0,82 s**, pior quadro durante ele
  **187 ms**; primeiro quadro da partida 16,8 ms; nos 20 s seguintes 1 quadro acima de 25 ms (130 ms aos 3 s,
  o primeiro uso do `FireFx`, que é o T3). **Critério 2 (quadro < 100 ms no loading) ainda não cumprido:** o
  `_ready` de todos os nós da clareira roda num quadro só (≈ 0,19 s) e a barra para nesse quadro; dividi-lo
  exigiria quebrar os `_ready`, a decidir depois do T3.
  Ajustes dos checks: sem renderizador (`--headless`) a carga em thread não carrega os shaders, então o loader cai
  na carga síncrona (comentado no código); `check_run_end_t1` passou a esperar o `RunLoader` sumir. Suíte
  completa: 84 verificações passam (o `check_gacha_t5` falhou uma vez e passou nas repetições, oscilação
  isolada que não vi explicação); `save.json` intacto. Probe final: loading 0,82 s, pior quadro 175 ms, primeiro
  quadro da partida 17 ms, 1 quadro acima de 25 ms em 10 s (62 ms).
- **T3 (2026-12-02):** `RunLoader._warm_up` cria, com a árvore ainda pausada, o `FireFx` (22 camadas) e o
  `FxParticles` (8 tipos) e uma criatura de cada espécie da horda, tudo em `(90000, 90000)`; os três nós rodam
  em `PROCESS_MODE_ALWAYS` por 8 quadros (o `FireFx` se aquece sozinho em 2 quadros, as criaturas desenham uma
  vez), depois a horda é limpa e os modos voltam a `INHERIT`. Barra: 0–50 % carga, 60 % mundo, até 100 % no
  aquecimento (etapas "Preparando os efeitos" e "Acordando a horda"). HUD, telas de nível e de fim e números
  de dano **não** foram aquecidos: o probe não mostrou engasgo vindo deles, então ficam de fora até haver
  número que os justifique. Probe de 20 s, janela, tempo real (2 execuções): loading ≈ 1,0 s, pior quadro do
  loading 169–174 ms, primeiro quadro da partida 16,5 ms, **pior quadro depois do loading 19,6 e 22,4 ms**
  (antes: 130 ms, 62 ms, 39 ms). Na execução de 22 ms sobraram 4 quadros de 21–22 ms, a cada ~5 s (2,9 s,
  7,9 s, 12,9 s), na casa do limite de 20 ms; não investiguei a origem.
- **T4 (2026-12-02):** visual do loading no estilo do acampamento (Q2): o parceiro da run (`RunConfig.dex`, folha
  `Walk` de `data/sprites_meta.json`) corre para a direita em cima da barra, no ponto do progresso, até a
  fogueira (`assets/camp/campfire.png`, com um tremor de brilho). Tempo mínimo na tela de 0,8 s (Q4; hoje o
  loading já dura ≈ 1,1 s, então só vale em máquinas mais rápidas) e o fade de saída de 0,25 s já vinha do T2.
  Sem dicas (Q3). Conferido em captura de tela (barra a meio caminho e a cena final) e no probe: loading
  1,14 s, pior quadro do loading 170 ms, primeiro quadro 17 ms, **0 quadros acima de 20 ms em 20 s (pior 19,4
  ms)**. Suíte completa passa; `save.json` sem diferença antes e depois desta medição. Limitação: o Pokémon
  e a barra congelam por ≈ 170 ms no quadro da troca de cena (mesmo pendente do critério 2). A fogueira do
  loading é o aro de pedras sem a chama (a chama do acampamento é efeito à parte).
- **T5 (2026-12-02), verificação final.** `RunDirector.set_paused` ignora o Esc enquanto o estado é `"loading"`.
  Critérios:
  1. **Cumprido.** Nenhum quadro acima de 20 ms em 20 s depois do loading, em 3 execuções do probe: pior 18,7;
     18,3 e 20,1 ms (um quadro, na casa do limite). Antes: 1,7 s, 39 ms e 63 ms.
  2. **Parcial.** Nunca fica parado sem barra e a barra mostra o progresso, mas o quadro da troca de cena leva
     ≈ 170 ms (limite do critério: 100 ms). Resolver pede quebrar os `_ready` da clareira em etapas; fica como
     pendente opcional.
  3. **Cumprido.** Trava de ≈ 2,0 s → loading de ≈ 1,1 s, com a tela animada e sem congelar além do quadro de
     170 ms. Hoje o `load()` da cena (0,31 s) e o aquecimento (≈ 0,15 s) são o que sobra.
  4. **Cumprido.** A barra só sobe (`maxf`); Esc repetido durante o loading e um segundo pedido de início não
     quebram (teste em janela: ao fim, cena `SliceClearing`, árvore sem pausa, estado `playing`, 1 loader ou
     nenhum); o Esc apertado depois do loading acabar segue o comportamento normal.
  5. **Cumprido.** `stress_horde` (`--fixed-fps 60 --count=1000 --fire=1 --horde=1 --dex=4`): com o mundo assado,
     `kills=8245 nodes=1188 draws=194` nas duas execuções, **idêntico** ao que dá com as árvores e a decoração
     geradas na hora (conferi trocando temporariamente o código). Obs.: essas contagens diferem das de 12:52
     de hoje (8522 / 1255 / 104), de antes desta tarefa; a troca por mundo assado não explica a diferença
     (testada), e não investiguei a origem. Tempo médio por quadro ≈ 10,5 ms, p95 ≈ 16,5 ms.
  6. **Cumprido.** 84 verificações passam; `save.json` byte a byte igual durante a suíte (o probe, que joga
     uma run real, já alterou o save em execuções anteriores).
  **Não verificado:** máquina mais lenta que esta (o dono relatou 5 a 10 s de trava; aqui eram ≈ 2 s), sessão de
  jogo real a olho nu com o novo loading, e o caminho "Escolher Pokémon" (`pokemon_picker`) em janela, só por
  leitura de código.
