# Plano: tela de loading do Pikachu carregando a bateria

- Data: 2026-12-03
- Estado: **concluída** (feita sem perguntas ao dono; as decisões tomadas estão na seção 5).
- Pedido original (dono): "A tela de loading hoje é muito simples, com uma fogueira jogada no final sem
  sentido. Quero uma tela de loading personalizada, bonita e com bastante identidade. Pensei em um Pikachu
  enchendo uma bateria com seus ataques elétricos. A carga da bateria acompanha o loading."

## 1. Resultado visível ao jogador

Ao partir para a run, a tela inteira vira uma clareira à noite em pixel art: céu em faixas pontilhadas com
estrelas que piscam e uma lua crescente, duas fileiras de pinheiros em silhueta com neblina na base, chão de
capim com tufos, pirilampos amarelos e cianos passeando e vinheta. No alto, o logotipo **APOKELYPSE** em
Silkscreen Bold com contorno escuro, sombra, degradê amarelo-elétrico e um lampejo que corre pelas letras,
entre dois raios de pixel art.

No chão, o **Pikachu** (sempre o dex 25, não o parceiro da run) solta o Choque do Trovão desde o primeiro
quadro: raios em ziguezague pixelados das bochechas até a bobina de cobre de uma **bateria grande** deitada
(carcaça cilíndrica azul-petróleo com reflexo, tampas de latão com frisos, sinais "−" e "+", polo positivo,
janela de vidro com reflexo diagonal e uma faixa de latão em ziguezague). Cada raio é refeito 20 vezes por
segundo, com halo, um galho, a estrela do impacto, estalos nas bochechas e faíscas que caem do impacto e
quicam no chão. O Pikachu alterna dois disparos (folha Shoot) e uma carga (folha Charge, raio mais fraco e
bochechas estalando).

A carga é a barra de progresso: **10 células** atrás do vidro acendem uma a uma (laranja-quente → amarelo →
ciano), a célula atual enche de baixo para cima com a superfície ondulando, cada célula que completa dá um
estalo branco, as cheias têm bolhas e uma varredura de luz. A porcentagem fica em cima da bateria; arcos
correm pela borda de cima (mais arcos com mais carga), um halo pulsa em volta, a luz da bateria ilumina o chão
e o céu em volta, e pulsos de energia correm pelo cabo que sai do polo "+" para fora da tela. A etapa
("Carregando a clareira", "Montando o mundo", "Sorteando a horda", "Preparando os efeitos", "Acordando a
horda", "Pronto") aparece numa plaquinha escura embaixo.

No 100%: a bateria completa com um **clarão** (estouro de luz em volta dela, células e logotipo
branqueando), o Pikachu para de atacar e se vira para a tela (Idle), "Pronto" fica dourado, e a tela some
com o fade de 0,25 s enquanto o clarão se apaga.

Capturas: `loading-pikachu-progresso.png` (0 %, 30 %, 60 %, 90 %, 100 % e o loading de verdade a 65 %),
`loading-pikachu-60.png`, `loading-pikachu-completa.png`, `loading-pikachu-real.png` (RunLoader.start com o
título atrás, no meio do caminho).

## 2. Fora de escopo

- Dicas na tela (decisão antiga do dono: sem dicas).
- Mudar as etapas, o carregamento em thread, o aquecimento ou os tempos do RunLoader.
- Som (o jogo ainda não tem áudio no loading).
- Usar o parceiro da run na tela (o pedido é o Pikachu).

## 3. Contexto

- Não há tela de loading no jogo web (o web não carrega cena); a referência é o loading do plano
  `2026-12-02-loading-da-run` (barra, fogueira e o parceiro correndo), que este substitui só na parte visual.
- Folhas do Pikachu (`data/sprites_meta.json`, chave "25"): Idle 40×56×6 (d 40,2,3,3,3,2), Shoot 40×56×11
  (d 1,2,6,2,…; 25 ticks = 0,42 s; os 3 primeiros quadros são o preparo), Charge 40×40×10 (d 2×10 = 0,33 s).
  Direção 2 (direita) fica de frente para a bateria; direção 1 (baixo-direita) no fim, de frente para a tela.
- Paleta electric do jogo (`shaders/electric_common.gdshaderinc`: C1–C5 e o ziguezague `jag`) é reaproveitada
  nos raios, nas faíscas e nos arcos da bateria.
- O loading dura ~1,3 s aqui; dois quadros travam ~200 ms (troca de cena e set_cast+atlas).

## 4. Passos

1. `scripts/battery_painter.gd` (BatteryPainter): carcaça da bateria pintada uma vez em `Image` (104×50 px de
   arte), com cilindro sombreado, tampas, bobina, janela e contorno 1 px; textura guardada em `static var`
   (pintada só na primeira tela do processo). As medidas (corpo, janela, células) são constantes
   compartilhadas com o shader e com a cena.
2. `shaders/loading_backdrop.gdshader`: o fundo inteiro num quad (céu, estrelas, lua, pinheiros, chão,
   sombras, cabo com pulsos, luz da bateria, pirilampos, vinheta, clarão).
3. `shaders/loading_battery.gdshader`: células, reflexo, estalo da célula, halo, arcos e clarão.
4. `shaders/loading_bolt.gdshader`: raios, galho, impacto, estalos nas bochechas e faíscas que quicam.
5. `shaders/loading_logo.gdshader`: degradê e lampejo do logotipo.
6. `scripts/loading_scene.gd` (LoadingScene): monta a composição num palco de 1280×720 centralizado (o fundo
   cobre a tela toda), recebe `set_progress(valor, texto)`, suaviza a carga, anima o Pikachu e passa o
   relógio e a carga aos shaders; `is_finished()` avisa quando o clarão chegou ao auge.
7. `scripts/run_loader.gd`: só orquestração. Saíram a barra, a fogueira, o corredor (`_add_runner`), `BAR_W`,
   `BAR_Y` e o `+0,1 s` de espera da fogueira; entrou a espera pela bateria completar (`is_finished`, com
   limite `FINISH_WAIT` de 0,6 s). `start`, `_set_progress` monotônico, etapas, `MIN_SHOW` (0,8 s) e o fade
   de 0,25 s ficaram iguais.
8. `tools/check_loading_screen.gd`: verificação nova (seção 6).

## 5. Decisões tomadas sem o dono

- **Grade de 4 px de tela por px de arte nesta tela** (o mundo usa 2). Com 2 (e mesmo com 3, primeira
  versão) o Pikachu ficava minúsculo perto da bateria e a cena não lia bem em ~1 s. É uma tela de UI, não o
  mundo; a regra `PX = 2` segue valendo no jogo. Todas as peças da tela (Pikachu, bateria, fundo, raios)
  usam a mesma grade de 4, sem mistura.
- **Relógio próprio com passo máximo de 1/30 s** em vez de `TIME` nos shaders: depois de um quadro travado
  de ~200 ms a animação continua de onde estava, sem salto.
- **Suavização da carga**: aproxima-se do real com constante de tempo 1/16 s e velocidade mínima de 2,2/s,
  nunca passa do real e nunca recua. Uma primeira versão (1/10 s e 0,9/s, esperando 0,14 s de clarão)
  deixava o loading **~230 ms mais longo** (1.510–1.560 ms); com estes valores e o fade começando no auge do
  clarão (0,06 s), o loading voltou ao tempo de antes. Não são números de balanceamento, por isso ficam como
  constantes no script, e não em `data/*.json`.
- **`MIN_SHOW` ficou em 0,8 s**: as etapas reais já levam ~0,95 s até o 100% e a bateria fecha ~0,13 s
  depois, então dá para ver a bateria completar sem aumentar a espera mínima.
- **10 células** (uma a cada 10 %), cores laranja → amarelo → ciano ao longo da bateria.
- **Fim**: o Pikachu vira para a tela em Idle (a Charge em laço, na direção da bateria, parecia uma
  investida para fora da cena).
- **Logotipo**: Label com fonte Silkscreen Bold 64 e shader (não um sprite pintado), para continuar nítido e
  fácil de mudar.
- Os raios do logotipo e a bateria são pintados em código (`Image`), como `tree_painter.gd`; o resto é shader
  (GL Compatibility, sem compute, sem `BackBufferCopy`).

## 6. Critérios de aceite e verificação

| Critério | Como foi conferido | Resultado |
| --- | --- | --- |
| Scripts e shaders carregam sem erro no Godot 4.7.2 | `--headless --import` e as verificações | ok |
| Pikachu (dex 25) atacando desde o primeiro quadro, usa Shoot e Charge | `check_loading_screen` (folhas carregadas, começa no Shoot) e captura a 0 % | ok |
| Carga monotônica, nunca passa do real, inclusive tentando recuar | `check_loading_screen` (15 passos com recuos, 30 quadros cada) | ok |
| Quadro travado não faz a carga saltar | `check_loading_screen` (`step(0.25)` limitado a 1/30 s) | ok |
| 100%: bateria cheia, 10 células, rótulo 100%, clarão termina, Pikachu para | `check_loading_screen` e captura `loading-pikachu-completa.png` | ok |
| Sem sobrar nó ao tirar a tela da árvore | `check_loading_screen` (contagem de nós antes/depois) | ok |
| Composição legível e sem nada cortado em 1280×720 | capturas em janela a 0/30/60/90/100 % e do loading real | ok |
| O loading não fica mais lento nem piora o pior quadro | `probe_run_start` 3× antes/depois (tabela abaixo) | ok |
| Suíte completa (91 verificações) e save real intacto | laço em todas as `tools/check_*.gd` e `cmp` do save | ok (91/91) |

### Medições (`probe_run_start.gd -- --secs=15 --thr=25`, janela, 3 rodadas)

| | loading (ms) | pior quadro do loading (ms) | quadros > 25 ms depois do loading |
| --- | --- | --- | --- |
| Antes (fogueira) | 1.321 / 1.305 / 1.305 | 259,4 / 218,4 / 227,2 | 0 / 0 / 0 |
| Primeira versão (descartada) | 1.544 / 1.510 / 1.560 | 216,1 / 195,8 / 221,4 | 1 / 1 / 1 (34 ms, vsync) |
| Depois (final) | 1.327 / 1.310 / 1.310 | 207,0 / 209,1 / 213,3 | 1 / 0 / 1 (34 ms, a 6,4 s e 8,2 s) |

Custo da tela: o `_ready` da LoadingScene (pintar a bateria e ler o `sprites_meta.json`) leva ~24 ms no
quadro do clique (a bateria fica em cache para as próximas runs). Por quadro: 5 desenhos (fundo, bateria,
Pikachu, raios, logotipo + 3 textos), uns 15 `set_shader_parameter` com `StringName` literal e nenhuma
alocação (o texto da porcentagem só muda quando o número muda).

## 7. Registro final

- Suíte completa: **91/91 verificações passam** (as 90 de antes + `check_loading_screen`), sem "SCRIPT ERROR";
  `check_gacha_t5` passou de primeira.
- Save real (`~/.local/share/godot/app_userdata/Apokelypse2/save.json`): igual byte a byte (`cmp`) depois da
  suíte, das capturas e das medições.
- Loading: 1.310–1.327 ms (antes 1.305–1.321 ms), pior quadro 207–213 ms (antes 218–259 ms): sem piora
  mensurável. Os quadros de 34 ms depois do loading caem em momentos aleatórios (6,4 s e 8,2 s de partida, com a
  tela de loading já fora da árvore) e somem numa das rodadas: é o quadro de vsync ocasional citado no pedido,
  não esta tela.
- Não verificado: a aparência em resolução diferente de 1280×720 com proporção diferente (o palco é
  centralizado e o fundo cobre tudo, mas só 1280×720 foi capturado) e a sensação em hardware mais lento (onde o
  loading dura mais e a bateria só anda mais devagar, sempre seguindo o real).
