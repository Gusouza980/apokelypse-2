# Líderes de ginásio no padrão da Elite 4

Situação: **em andamento** (fatia 1, Brock). Vem antes da Torre de Batalha.

## Pedido original

"Precisamos dar uma lapidada nos ataques dos líderes de ginásios, assim como fizemos com a Elite 4. Analise bem como
fizemos com eles, os padrões visuais, de dificuldade, etc, e aplique nos ataques de todos os líderes de ginásio do
jogo que ainda não estão dentro do padrão."

Decisões do dono (14/12/2026): dificuldade em **curva crescente** (a Elite 4 segue sendo o topo); desenho por
**subagente Fable 5.2**, pelo método aprovado no Bruno; **Brock primeiro**, para o dono jogar e aprovar.

## Situação atual

Os 8 líderes (29 Pokémon) sorteiam 3 golpes (o ás, 4) da lista do tipo em `data/gym_moves.json`: 13 geometrias
genéricas, um visual por tipo, repertório diferente a cada tentativa. Nenhum está no padrão.

## O padrão (do plano `2026-12-12-elite-quatro-ataques.md`, §3, §6 e §17)

1. Kit fixo por Pokémon, em dados; o sorteio só varia a ordem.
2. Fases por vida e fúria no ás.
3. Leitura antes de volume: golpe pesado deixa janela de punição (`recover`, Exposto) ou canal que se interrompe.
4. Uma regra por líder, escrita no cartão de apresentação.
5. Cada golpe tem **desenho reconhecível** (atlas de motivos), em três tempos: aviso, golpe e eco; o corpo faz a pose.
6. Aviso nunca fere; nada de área cheia; pixel art em grade de 2 px.

## Curva de dificuldade

Valores na dificuldade Normal. O dano por segundo de cada Pokémon fica igual ao atual ou até 10% acima.

| Ginásio | Aviso mínimo | Golpes (equipe / ás) | Fases | Combos | Punição (`recover`) |
|---|---|---|---|---|---|
| Brock | 0,6 s | 3 / 4 | 2 | só na fúria do ás | longa (1,2–1,6 s) |
| Misty, Surge | 0,55 s | 3 / 4 | 2 | ás | 1,0–1,4 s |
| Erika, Koga | 0,5 s | 3 / 4–5 | 2 | ás | 0,9–1,2 s |
| Sabrina, Blaine | 0,45 s | 4 / 5 | 3 | ás e um da equipe | 0,8–1,0 s |
| Giovanni | 0,4 s | 4 / 5 | 3 | vários | 0,6–0,9 s |
| Elite 4 (referência) | 0,3 s | 4 / 5 | 3 | muitos | 0,6–1,2 s |

## Fora de escopo

Mecânicas de arena (pedregulhos, muros etc.), horda, vida e velocidade, recompensas, Elite 4, lendários, Torre.

## Contexto do jogo web

Os kits são desenho próprio deste port, como na Elite 4; não há número do web a seguir.

## Brock (fatia 1)

Regra **Guarda de Pedra**: "A defesa dele é dura. Depois de um golpe pesado, fica exposto: ataque nessa hora."
Ensina a janela de punição no primeiro ginásio.

| Pokémon | Golpe (fase) | O que faz | Desenho |
|---|---|---|---|
| Geodude | Rolamento (1) | duas investidas seguidas; depois fica exposto | Geodude vira pedra rolando, sulco no chão |
| | Arremesso de Pedra (1) | 3 pedras onde o jogador está | braço que arremessa e pedra caindo com sombra |
| | Magnitude (2) | anel com abertura saindo do corpo | punhos no chão, onda de entulho |
| Onix | Tumba de Rochas (1) | cela de pedras com uma saída e pedras dentro | muralha que cai pedra a pedra |
| | Constrição (1) | anel que fecha com a abertura girando | o corpo do Onix em gomos apertando |
| | Paciência (2) | canal; se não for interrompido, solta um anel forte | Onix encolhe, pedras sobem, explode |
| Kabutops | Foice Cruzada (1) | duas linhas em X no jogador | dois cortes de foice |
| | Jato d'Água (1) | investida rápida com rastro de água (a poça lenta ficou de fora) | foices à frente, rastro de água |
| | Deslize de Pedras (2) | pedras em sequência pela arena | avalanche com sombras |
| | Dança das Foices (fúria) | combo: jato, cruz e giro; exposto no fim | arcos de foice e estrela de impacto |

## Passos

1. **B0. Infraestrutura:** kit em ginásio comum (fase por fração de vida, regra no cartão, skins por líder, família de
   shader); nada muda para quem não tem kit.
2. **B1. Brock, lógica e dados:** kits em `data/gyms.json`, check novo, ajuste dos checks K3.
3. **B1v. Brock, visual:** subagente Fable 5.2; capturas em `docs/gym-moves/brock*.png`. Feito em 2026-12-14 (registro na seção B1v).
   **M1v. Misty, visual:** mesmo método; capturas em `docs/gym-moves/misty*.png`. Feito em 2026-12-14 (registro na seção M1v).
   **S1v. Lt. Surge, visual:** mesmo método; capturas em `docs/gym-moves/surge*.png`. Feito em 2026-12-14 (registro na seção S1v).
   **E1v. Erika, visual:** mesmo método; capturas em `docs/gym-moves/erika*.png`. Feito em 2026-12-14 (registro na seção E1v).
   **K1v. Koga, visual:** mesmo método; capturas em `docs/gym-moves/koga*.png`. Feito em 2026-12-14 (registro na seção K1v).
   **Bl1v. Blaine, visual:** mesmo método; capturas em `docs/gym-moves/blaine*.png`. Feito em 2026-12-14 (registro na seção Bl1v).
   **G1v. Giovanni, visual:** mesmo método; capturas em `docs/gym-moves/giovanni*.png`. Feito em 2026-12-14 (registro na seção G1v).
4. **Dono joga** e aprova o padrão. Só então os outros 7, um por fatia, na ordem de Kanto.

## Critérios de aceite (Brock)

- [ ] Cada Pokémon do Brock tem kit fixo, igual em toda tentativa.
- [ ] Todo golpe avisa por 0,6 s ou mais e nenhum fere no aviso.
- [ ] Golpe pesado deixa o Exposto; Paciência pode ser interrompida.
- [ ] Os outros 7 ginásios se comportam como antes.
- [ ] Cada golpe é reconhecível na captura sem ler o nome.
- [ ] Desempenho: pior caso com até 48 perigos, custo do desenho < 0,6 ms.
- [ ] O dono jogou e aprovou.

## B1v. Registro do visual do Brock (2026-12-14)

### O que entrou

- **Lugar do líder nas tabelas da Liga**: `GymMon.BROCK = 4` (`LEADER_STAGE`), depois dos quatro integrantes. As skins
  ficam na faixa `SK_E4_0 + 32 × 4`; `LegendHazardArt` ganhou o 5º shader (`shaders/gym_hazard_brock.gdshader`), o atlas
  e as tabelas de folga `BROCK_PAD` / `BROCK_SKY`. O Brock passa a ter eco (0,45 s), direção nos círculos e poses do
  corpo (`E4_DRAWN[4]`). Quem não está em `LEADER_STAGE` segue com o visual por tipo: os outros 7 ginásios não mudam.
- **Atlas** `assets/vfx/gym_brock_motifs.png` (`tools/make_gym_brock_motifs.py`): as 35 células do Bruno na mesma ordem
  (o gerador importa o do Bruno, sem cópia) e 9 novas: braço de pedra do Geodude, cabeça do Onix, foice do Kabutops (2
  tamanhos), corte em meia-lua, gota, respingo (2 quadros) e proa d'água.
- **Shader** `shaders/gym_brock.gdshaderinc` (12 skins `GB_*`), incluído depois de `elite_bruno.gdshaderinc`: as peças
  do Bruno (`br_boulder`, `br_cage`, `br_quake`, poeira, cratera, estrela) são chamadas, não copiadas. Paleta de aviso
  por tipo do golpe: areia (pedra e terra), azul (água) e verde (inseto). `BR_RAMP` ganhou duas rampas no fim (água e
  casca); as do Bruno não mudaram.
- **Pista desenhada das investidas**: uma linha de **dano 0** no lote dos perigos (`_dash_lane`), na mesma faixa por onde
  o corpo corre; quem fere continua sendo o corpo. O shader desenha aviso, corrida e eco. A pista de pixels antiga
  (`_draw_lane`) não desenha quando há pista do líder. O canal da Paciência usa um círculo de dano 0 (`@charge`) para
  as pedras que sobem; se o canal quebra, o círculo expira.
- **Corpo**: pose nova `PO_BURST`; o Geodude **gira** no Rolamento (passos de 45° em volta do meio do corpo: `set_tilt`
  passou a receber o pivô); o Onix encolhe durante o canal e salta aberto no estouro.
- `GymBattle` aquece o shader do líder no cartão de apresentação, como na Liga (`GymMon.skin_stage`).
- `tools/capture_gym_moves.gd --gym=pewter_gym` (folha, `--anim=1`, `--wide=1`, `--bench=1`).

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Rolamento | pedra-fantasma rolando pela pista, divisas, Geodude girando no lugar | o corpo gira e abre o sulco; torrões saltam, poeira atrás | o sulco some em pontilhado |
| Arremesso de Pedra | o braço de trás arma com a pedra na mão, o da frente lança; a pedra voa em arco até a sombra | crava, racha, pedras saltam | cratera e entulho |
| Magnitude | dois punhos de pedra descem dos lados do corpo; rachaduras até o alcance | punhos cravam com estrelas; onda de entulho | punhos e crateras |
| Tumba de Rochas | muralha que cai pedra a pedra; pedregulhos descendo dentro | muralha treme; pedregulhos cravam | poeira |
| Constrição | corpo-fantasma em gomos no raio de fora, com a cabeça e a cauda nas bordas da abertura | os gomos apertam tremendo; a cabeça avança com a abertura | poeira |
| Paciência | Onix encolhe; 8 pedras saem do chão e giram em volta; no fim chegam perto | estrela grande e anel de pedregulhos rolando para fora | cratera e poeira |
| Foice Cruzada | duas foices erguidas no começo de cada linha, X no alvo | cortes em meia-lua e talho claro; estrela no cruzamento | talho some |
| Jato d'Água | foices cruzadas à frente, proa-fantasma correndo, gotas na faixa | foices e proa d'água na frente, esteira em V, gotas | esteira some, respingo no fim |
| Deslize de Pedras | pedregulhos rolando de lado com riscos, sombras | cravam e racham | cratera e entulho |
| Dança das Foices | jato, cruz e giro acima | no giro, as duas foices dão a volta com rastro em arco | poeira na borda |

### Números (desempenho)

`__GL_SYNC_TO_VBLANK=0 godot --resolution 1280x720 --fixed-fps 60 --disable-vsync -s tools/capture_gym_moves.gd --
--gym=pewter_gym --bench=1`, 2 rodadas. **A máquina desta sessão só tinha a GPU integrada (Mesa Intel RPL-P)**; os
números de referência dos planos anteriores são da RTX 3050. Por isso o Bruno e o visual por tipo foram medidos de novo
aqui, na mesma GPU, para comparar.

| Caso (Intel integrada) | Δ visíveis − escondidos (r1 / r2) | `_draw` médio | perigos máx |
|---|---|---|---|
| Brock, Geodude | +0,52 / +0,54 ms | 45 µs | 6 |
| Brock, Onix | +0,52 / +0,53 ms | 44–48 µs | 5 |
| Brock, Kabutops | +0,89 / +0,93 ms | 51–52 µs | 12 |
| Bruno (Onix, Hitmonchan, Hitmonlee, Onix 2, Machamp) | +0,64 / +0,39 / +0,73 / +0,63 / +1,02 ms | 44–58 µs | 6–18 |
| Visual por tipo (o de antes; 6 tipos) | +0,26 a +0,33 ms | 58–69 µs | 28–29 |

Leitura: o Brock custa o mesmo que o Bruno nesta GPU (0,5–0,9 contra 0,4–1,0 ms). Na RTX 3050 o Bruno mediu
+0,07 a +0,19 ms (§17.5 do plano da Liga) e o visual por tipo +0,07 ms; pela mesma proporção o Brock ficaria perto de
0,1–0,2 ms. **A meta de < 0,6 ms na RTX 3050 não pôde ser medida**; na GPU integrada o Kabutops passa dela (0,9 ms),
puxado pelos 7 pedregulhos do Deslize (peça do Bruno, quads altos). CPU: `_draw` de 44–52 µs. Nós novos: nenhum. O
bench não lança investida nem canal (uma linha ou um círculo cada). `stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes (o `check_elite_four_lorelei` falhou em paralelo e passou em série, como
  nas fatias da Liga). O `check_gym_kits` ganhou: skin do líder em todo perigo do Brock, pista e canal com dano 0, eco
  ligado, e `skin_stage` −1 nos outros ginásios.
- Elite 4 sem mudança de desenho: `--league=1 --anim=1 --only=Onix` antes e depois difere só no quadro de animação do
  jogador (47 × 52 px por célula); os perigos saem idênticos, pixel a pixel.
- Capturas olhadas: `docs/gym-moves/brock.png`, `brock-animacao.png` (10 golpes × 6 quadros), `brock-tela.png`
  (Magnitude, Constrição e Paciência em tela inteira), `brock-sinais.png`, `brock-cartao.png`.

### Não verificado e pontos fracos

- Ninguém jogou. Só quadros parados, com um `Sprite2D` simples na ferramenta; o giro do Geodude com o `PmdSprite` real
  (pivô no meio do corpo) e o raio real do corpo (a pista tem a largura dele) não foram vistos no duelo.
- Desenhos mais fracos: **Rolamento** (a pista é curta, 150 px, e o sulco é discreto; o que lê é o corpo girando e a
  poeira); **Jato d'Água** (as foices cruzadas na frente leem menos que a proa e a esteira); o **braço** do Arremesso é
  grande perto do Geodude.
- Tumba de Rochas e Deslize de Pedras usam as peças do Bruno sem mudança (só a cor do aviso).

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Jato d'Água**: o plano diz "deixa poça lenta", mas o kit não tem `leave`. O desenho mostra a esteira sumindo; se a
  poça for desejada, falta `leave`/`leave_n`/`leave_r` nos dados.
- **Rolamento**: `speed` 300 × `act` 0,5 dá 150 px. Uma pista de ~220 px (act 0,7) deixaria o rolar e o sulco mais
  legíveis; mexe no alcance do golpe.

## M1v. Registro do visual da Misty (2026-12-14)

Regra **Ritmo da Maré**. Kits e números já estavam em `data/gyms.json` (`leaders.cerulean_gym`); esta fatia só desenha.

### O que entrou

- **Lugar da líder**: `GymMon.MISTY = 5` em `LEADER_STAGE` (skins na faixa `SK_E4_0 + 32 × 5`, 11 skins `GM_*`). O
  `LegendHazardArt` ganhou o 6º shader (`shaders/gym_hazard_misty.gdshader`), o atlas e as tabelas `MISTY_PAD` /
  `MISTY_SKY`. Eco de 0,45 s e poses como no Brock. Brock, Elite 4 e os outros 6 ginásios não mudam.
- **Atlas** `assets/vfx/gym_misty_motifs.png` (`tools/make_gym_misty_motifs.py`): as 44 células do Brock na mesma ordem
  (o gerador importa o dele) e 21 novas: estrela amarela e estrela ninja (2 giros cada), brilhos, orbe d'água, espiral
  e raio da dor, joia do núcleo, cruz da cura, coroa de respingo (2 quadros), bolhinhas, cabeça do jato (2 tamanhos),
  onda que enrola (2 quadros) e a divisa dourada do vão.
- **Shader** `shaders/gym_misty.gdshaderinc`, incluído depois de `elite_bruno`, `elite_lorelei` e `gym_brock`. Reaproveita
  sem cópia: leitura do atlas, sombra, rastro em meia-lua, divisas, nuvens e estrela de impacto (Bruno); grade, frente da
  pista e gota (Brock); seta da varrida e rumo pontilhado (Lorelei: `lo_sweep_arrow`, `lo_route`). O Surfar dela
  (`lo_surf`) não serviu: é ciano claro e some no piso de Cerulean; a muralha da Misty é desenho novo. Nenhum arquivo da
  Lorelei, do Bruno ou do Brock foi alterado.
- **Leitura sobre o piso de Cerulean** (claro, azulado, com raias): todo desenho tem contorno azul-marinho; o aviso de
  água usa azul vivo alternado com branco; estrelas em dourado com contorno marrom; psíquico em rosa; o vão seguro do
  Surfar em dourado.
- **Corpo**: pose nova `PO_ACHE` (o Psyduck encolhe e treme cada vez mais, e salta no estouro); o Starmie **gira** no
  Giro Rápido (o mesmo giro do Rolamento) e gira solto enquanto as Estrelas saem; coice no Jato e na Hidrobomba
  (`PO_BEAM`); o Gyarados se ergue antes do Surfar (`PO_LOOM`).
- A cabeça do Psyduck e a joia do Starmie ficam em alturas diferentes conforme a escala do sprite: o `GymMon` manda a
  altura em px no `reach` do círculo (`MISTY_HEAD_UP`, `MISTY_GEM_UP` × escala; o círculo não usa `reach` na conta).
- Canal quebrado: o círculo do canal leva `ring0 = 1` antes de expirar, e o desenho mostra a joia apagando em vez do
  clarão da cura. No Brock nada muda (as pedras dele somem igual).
- `tools/check_gym_kits.gd`: a skin é conferida no lugar de cada líder (`leader_stage`), dentro da tabela dele, e cada
  líder com kit precisa de lugar próprio, shader, atlas e tabela. O check também passou a segurar a pausa do kit em
  todo passo: o golpe sorteado depois deixava o "Exposto não terminou" falhar na Hidrobomba e no Maremoto.

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Jato de Água | orbe d'água enche no bico, bolhinhas chegam, a cabeça do jato corre em fantasma, colchetes fecham | jato com cabeça arredondada, espuma em gomos, gotas de lado | some em pontilhado, borrifo no fim |
| Dor de Cabeça | três raios de dor apontam para a cabeça, espirais giram, ondas rosa fecham; o Psyduck treme | estrela na cabeça e três anéis serrilhados que saem, espirais soltas | espirais rodando na cabeça (fica Exposto) |
| Bolhas | contorno tracejado que cresce, bolhinhas subindo | bolha grande com aro, brilho e reflexo; bolhinhas atrás; pisca antes de acabar | estoura em oito gotas |
| Giro Rápido | estrela ninja fantasma corre a pista; o Starmie gira no lugar | o corpo gira com duas meias-luas em volta; rastro de estrelas e vento | estrelas viram brilhos |
| Estrelas | estrelas-fantasma em roda fecham sobre o corpo | estrelas amarelas de 5 pontas girando, com brilhos atrás | brilho |
| Recuperação | joia vermelha pisca cada vez mais rápido, oito raios crescem, brilhos chegam, cruzes verdes sobem | clarão na joia | anel de cruzes verdes (ou fagulhas escuras, se quebrado) |
| Surfar | muralha parada na borda com ondas-fantasma e setas para a frente; vão com divisas douradas | fileira de ondas que enrolam sobre a crista de espuma; divisas douradas no vão | some em pontilhado |
| Bote da Cachoeira | sombra cresce; a cachoeira desce do alto em filetes | coroa de respingo, borrifo, anel de espuma, gotas | ondas no chão |
| Hidrobomba | orbe grande na boca, cabeça do jato em fantasma, seta dourada do lado da varrida | jato grosso que varre, borrifo do lado de trás, nuvem na ponta | some em pontilhado |
| Maremoto | os dois acima; muralha com ondas mais juntas e segunda crista; redemoinho de três braços no círculo | idem | idem |

### Números (desempenho)

`--gym=cerulean_gym --bench=1`, mesma linha de comando da seção B1v, mesma GPU integrada (Mesa Intel RPL-P). Cinco
rodadas: a tabela traz as duas com a máquina quieta. Duas saíram com a máquina ocupada (quadros de 5–8 ms com os
perigos escondidos, Δ de −1,1 a +0,9 ms) e não contam; a primeira, com ruído só no Gyarados (p95 de 9 ms escondido),
deu +0,33 / +0,10 / +0,54 ms.

| Caso (Intel integrada) | Δ visíveis − escondidos (r1 / r2) | `_draw` médio | perigos máx |
|---|---|---|---|
| Misty, Psyduck | +0,11 / +0,15 ms | 35–45 µs | 5 |
| Misty, Starmie | +0,08 / +0,12 ms | 67–75 µs | 20 |
| Misty, Gyarados (Surfar, Hidrobomba e Maremoto juntos) | +0,22 / +0,26 ms | 39–48 µs | 6 |

Fica abaixo do Brock na mesma GPU (0,5–0,9 ms) e da meta de 0,6 ms. Na RTX 3050 não foi medido. O bench não lança a
investida, o salto solto nem o canal. Nós novos: nenhum. `stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes, sem refazer em série.
- Brock sem mudança: `brock.png` e `brock-animacao.png` gerados de novo diferem das folhas guardadas só em manchas de
  ~10 × 10 px (brilho de ambiente do mapa). Lorelei sem mudança: `--league=0` no código de antes (worktree do HEAD) e no
  de agora difere só no quadro de animação do jogador (~50 × 45 px por célula).
- Capturas olhadas: `docs/gym-moves/misty.png`, `misty-animacao.png` (10 golpes × 6 quadros), `misty-tela.png` (Bolhas,
  Surfar, Hidrobomba e Maremoto em tela inteira), `misty-sinais.png`, `misty-cartao.png`.

### Não verificado e pontos fracos

- Ninguém jogou. A ferramenta desenha o corpo 1,5× menor que o jogo (`Sprite2D` em escala 2; no duelo é
  `ART × scale` = 3,0 a 3,4): a posição da cabeça e da joia usa a escala real, mas só foi vista na escala da captura.
- O eco do canal quebrado (joia apagando) não foi capturado.
- Desenhos mais fracos: **Dor de Cabeça** (o "segurar a cabeça" é o próprio sprite parado do Psyduck mais o tremor; os
  raios e as espirais se amontoam em cima dele); **Hidrobomba** (é o Jato de Água mais grosso: o que a distingue é a seta
  e o borrifo de lado); **Bote** (a coroa cobre a parte de baixo do Gyarados); as **divisas do vão** giram com a
  muralha e serrilham em ângulos quebrados.

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Bolhas**: o kit não define `pull`, então vale o padrão do `drift_zones` (70 px/s puxando para a bolha). Se a bolha
  não deve puxar, falta o campo (e hoje 0 cai no padrão).
- **Estrelas**: a estrela desenhada tem 11 px de raio e o acerto, 8 (`r`). `r` 10 deixaria o que se vê igual ao que fere.

## S1v. Registro do visual do Lt. Surge (2026-12-14)

Regra **Carga**. Kits e números já estavam em `data/gyms.json` (`leaders.vermilion_gym`); esta fatia só desenha.

### O que entrou

- **Lugar do líder**: `GymMon.SURGE = 6` em `LEADER_STAGE` (skins na faixa `SK_E4_0 + 32 × 6`, 12 skins `SG_*`). O
  `LegendHazardArt` ganhou o 7º shader (`shaders/gym_hazard_surge.gdshader`), o atlas e as tabelas `SURGE_PAD` /
  `SURGE_SKY`. Eco de 0,45 s e poses como nos outros. Elite 4, Brock, Misty e os outros 5 ginásios não mudam.
- **Atlas** `assets/vfx/gym_surge_motifs.png` (`tools/make_gym_surge_motifs.py`): as 44 células do Brock na mesma ordem
  (o gerador importa o dele) e 12 novas: Voltorb de lado (2 tamanhos; o shader gira em passos de 90°), esfera elétrica
  (2 quadros), faíscas, raiozinho, cometa do Ataque Rápido, nuvem de trovoada, cauda de aço do Pikachu e a explosão
  (clarão e bola de fogo, vazados).
- **Shader** `shaders/gym_surge.gdshaderinc`, incluído depois de `elite_bruno` e `gym_brock`. Reaproveita sem cópia:
  leitura do atlas, estrela de impacto, nuvens, cratera, rastro em meia-lua, divisas e saída do anel (Bruno); grade e
  frente da pista (Brock). O raio é uma peça só (`sg_bolt`: zigue-zague com miolo, brilho e contorno), usada em linha
  (Raio), em pé (Trovão), em anel fechado (Descarga, aro da Investida) e radial (arcos no chão, raios-guia).
- **Leitura sobre o piso de Vermilion** (aço escuro, faixas amarelas; placas que acendem em amarelo e depois branco):
  o aviso é **azul-violeta** (elétrico) ou **vermelho** (o corpo do Voltorb), com contorno anil; o pisca do fim do
  aviso é lilás, não branco. O amarelo só aparece no miolo do raio, no instante do golpe.
- **Corpo**: o Voltorb gira no Rolamento (o mesmo giro do Geodude), incha e treme no canal da Autodestruição, treme e
  salta no estouro (`PO_ACHE`); o Pikachu se ergue no Trovão (`PO_LOOM`) e gira a cauda (`PO_TAIL`); o Raichu dá o
  coice do Raio (`PO_BEAM`) e encolhe antes da Descarga (`PO_BURST`).
- O Voltorb **pisca** por cima do sprite (disco pontilhado claro): o `GymMon` manda o meio e o raio da bola, na escala
  do sprite, no `reach` e no `thick` do círculo preso ao corpo (`SURGE_BALL_UP`, `SURGE_BALL_R`).
- `tools/capture_gym_moves.gd`: tempos do Surge; o nome do arquivo usa a última palavra do líder ("lt. surge" → `surge`).

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Rolamento | Voltorb-fantasma rola a pista (um quarto de volta por quadro), divisas vermelhas | o corpo gira; trilho de duas marcas, riscos e raiozinhos de estática que saltam | trilho some em pontilhado |
| Bola Elétrica | esfera-fantasma na frente do corpo, faíscas chegando, rumo tracejado | esfera azul de miolo branco com arcos que trocam de lugar; raiozinho e faíscas atrás | estoura em faíscas |
| Autodestruição | canal: o Voltorb pisca cada vez mais rápido, anéis vermelhos fecham sobre ele, raiozinhos entram; depois o círculo grande com traços de perigo | clarão em estrela, bola de fogo vazada, duas coroas de labaredas, anel de choque | marca queimada e fumaça |
| Ataque Rápido | cometa-fantasma corre a pista duas vezes por segundo | cometa branco na frente do corpo, riscos longos de velocidade, cometas residuais | riscos somem |
| Trovão | nuvem escura no alto, raio-guia violeta que desce até o chão, mira em cruz | raio grosso do céu com ramo, estrela no chão, seis arcos até a borda | marca queimada, fumaça, faíscas |
| Cauda de Ferro | cauda de aço em raio erguida na borda, brilho correndo, faísca na ponta, divisas no arco | a cauda cruza o cone com rastro prateado; estrela no fim | risco no chão, faíscas de metal |
| Raio | faíscas e raiozinhos na bochecha, raio-guia em trechos, colchetes | zigue-zague grosso que enche a faixa, outro fino cruzando, estrela na ponta | fio pontilhado |
| Descarga | raiozinhos chegam ao corpo, raios-guia até o alcance pontilhado, divisas na saída | anel de arcos (corrente de raios fechada) com faíscas nos nós | faíscas no alcance |
| Investida Trovão | raiozinhos entram, o aro de eletricidade fecha no corpo, aro-fantasma corre a pista | corpo envolto no aro; dois raios nas bordas do rastro, risco queimado, faíscas | some em pontilhado |
| Tempestade | trovões com chuva; depois a descarga | raio duplo; raios curtos caem sobre o anel | idem |

### Números (desempenho)

`--gym=vermilion_gym --bench=1`, mesma linha de comando da seção B1v, mesma GPU integrada (Mesa Intel RPL-P), 2 rodadas
(carga média da máquina perto de 2: o ruído entre rodadas é de ~0,1 ms).

| Caso (Intel integrada) | Δ visíveis − escondidos (r1 / r2) | `_draw` médio | perigos máx |
|---|---|---|---|
| Surge, Voltorb (Bola Elétrica) | +0,10 / +0,18 ms | 53–59 µs | 2 |
| Surge, Pikachu (Trovão e Cauda) | +0,20 / +0,19 ms | 45–52 µs | 4 |
| Surge, Raichu (Raio, Descarga e Tempestade juntos) | +0,51 / +0,39 ms | 47–64 µs | 7 |

O Raichu media +0,62 / +0,61 ms antes do corte por raio nos anéis (`sg_ring_idle`, a ideia do `br_quake_idle`). Fica
abaixo do Brock na mesma GPU e da meta de 0,6 ms. Na RTX 3050 não foi medido. O bench não lança investida nem canal.
Nós novos: nenhum. `stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes, sem refazer em série (o `check_gym_kits` lança 30 golpes, com o Surge).
- Capturas olhadas: `docs/gym-moves/surge.png`, `surge-animacao.png` (10 golpes × 6 quadros), `surge-tela.png`
  (Autodestruição, Trovão, Descarga e Tempestade em tela inteira), `surge-sinais.png`, `surge-cartao.png`.
- Brock, Misty e Elite 4: nenhum arquivo deles foi alterado e os ramos novos do `GymMon` só valem para `SURGE`; as
  capturas deles não foram geradas de novo.

### Não verificado e pontos fracos

- Ninguém jogou. A captura usa o piso do local sem a arena: **as placas acesas não aparecem**; a distinção do aviso
  (violeta e vermelho contra amarelo e branco) foi escolhida pela cor, não vista lado a lado.
- A ferramenta desenha o corpo 1,5× menor que o jogo: o disco que pisca e o Voltorb-fantasma usam a escala real, vista
  só na escala da captura. O eco do canal quebrado (fumaça) não foi capturado.
- Desenhos mais fracos: **Ataque Rápido** (o cometa é uma seta branca com riscos; lê velocidade, não "Pikachu");
  **Autodestruição** (as labaredas são as nuvens do Bruno em cor de fogo e a explosão desenhada chega a ~0,9 do raio
  que fere); **Tempestade** (é o Trovão com chuva mais a Descarga com raios curtos: a diferença é discreta);
  **Cauda de Ferro** (a haste que liga a cauda ao Pikachu é um fio).

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Trovão e Tempestade**: o cast `strikes` avisa por `tele` × 0,85 (`HazardCasts`): com `tele` 0,6 o aviso real é
  0,51 s, abaixo do mínimo de 0,55 s da curva. `tele` 0,65 dá 0,55 s.
- **Bola Elétrica**: as duas saem com 0,2 s de diferença e voam coladas (parecem uma só); `spread` maior separaria.

## E1v. Registro do visual da Erika (2026-12-14)

Regra **Florescer**. Kits e números já estavam em `data/gyms.json` (`leaders.celadon_gym`); esta fatia só desenha.

### O que entrou

- **Lugar da líder**: `GymMon.ERIKA = 7` em `LEADER_STAGE` (skins na faixa `SK_E4_0 + 32 × 7`, 12 skins `EK_*`). O
  `LegendHazardArt` ganhou o 8º shader (`shaders/gym_hazard_erika.gdshader`), o atlas e as tabelas `ERIKA_PAD` /
  `ERIKA_SKY`. Eco de 0,45 s e poses como nos outros. Elite 4, Brock, Misty, Surge e os outros 4 ginásios não mudam.
- **Atlas** `assets/vfx/gym_erika_motifs.png` (`tools/make_gym_erika_motifs.py`): as 42 células da **Agatha** na mesma
  ordem (o gerador importa o dela; o arquivo dela não é regravado) e 17 novas: folha-navalha (2 giros e a pequena),
  ponta do chicote em caracol, tufo de vinhas, flor e botão, pétala do Vileplume (2 quadros), brilhos, sol (2 tamanhos,
  2 quadros), a boca do Victreebel e a cruz da cura.
- **Shader** `shaders/gym_erika.gdshaderinc`, incluído depois de `elite_bruno`, `gym_brock` e `elite_agatha`.
  Reaproveita sem cópia: da Agatha, a poça (`ag_puddle`, é a poça roxa do Ácido), a sombra (`ag_shadow`) e as células
  de lodo, respingo, gota, bolhas e fumaça; do Bruno, só as peças sem atlas (divisas, saída do anel, referencial); do
  Brock, o `gb_snap`. Nenhum arquivo deles foi alterado. A vinha é uma peça só (`er_vine`: onda com luz, sombra e
  contorno), usada reta (chicote) e em anel trançado (cerca).
- **Leitura sobre Celadon** (piso verde, trepadeiras verdes e nuvens de pólen amarelas, lisas e sem contorno): todo
  desenho tem contorno ameixa; o aviso é **rosa** (roxo no veneno); as vinhas são **azuis** (a cor da Tangela); o pó é
  **laranja**, com borda em gomos; o sol e o raio são brancos e dourados com borda escura.
- **Corpo**: a Tangela ergue e desce (`PO_CHOP`), bate no chão (`PO_STOMP`) e pulsa cada vez mais rápido na
  Fotossíntese; o Victreebel dá o coice das folhas (`PO_BEAM`) e se ergue no Ácido e na Sucção (`PO_LOOM`); o Vileplume
  gira (`PO_SPIN`), treme soltando o pó (`PO_ACHE`) e dá o coice do raio (`PO_BEAM`).
- O `GymMon` manda, na escala do sprite, o meio e o raio da Tangela (canal), a altura da boca do Victreebel (a Sucção
  abre nela; o Ácido sai dela) e a da flor do Vileplume (o sol carrega nela): `reach` e `thick` de perigos que não os
  usam na conta (`ERIKA_BODY_UP`, `ERIKA_BODY_R`, `ERIKA_MOUTH_UP`, `ERIKA_FLOWER_UP`). No Ácido o quad deita do corpo
  ao alvo, como no Arremesso do Brock.
- `tools/capture_gym_moves.gd`: tempos da Erika (`ANIM_AT`, `WIDE_AT`).

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Chicote de Vinha | tufo de vinhas azuis na origem de cada linha; vinha-fantasma cresce com a ponta em caracol | chicote grosso ondulado, clarão, folhas, riscos nas bordas, estrela do estalo na ponta | a vinha recolhe em pontilhado |
| Enredar | trança-fantasma cresce do fundo até a saída; divisas na saída | duas vinhas trançadas que se mexem, folhas para dentro e para fora, caracol nas pontas | murcha em pontilhado |
| Fotossíntese | sol em cima da Tangela, três fachos de luz, aro dourado que pulsa, brilhos no corpo, cruzes verdes sobem | — | anel de cruzes verdes (ou brilhos azulados, se quebrado) |
| Folha Navalha | folha-fantasma girando no lugar, rumo pontilhado | folha que gira (8 passos), duas meias-luas de corte atrás | lascas |
| Ácido | bolhas na boca; a bola de lodo roxo sai dela em arco, pingando, sobre a sombra que cresce | clarão, respingo, gotas voando | fumaça roxa; fica a poça roxa com bolhas |
| Sucção | a boca de presas surge em cima do Victreebel; divisas correm para dentro em oito raios | boca treme, três braços de espiral, folhas puxadas em roda | a boca some em fumaça |
| Dança das Pétalas | pétalas-fantasma do corpo para a ponta; divisas mostram o lado do giro | fileiras de pétalas vermelhas de pintas brancas correndo para fora, brilhos atrás | somem em pontilhado |
| Pó Paralisante | grãos caem dentro do contorno | nuvem laranja de borda em gomos, tufos, grãos, brilhos que piscam | tufos sobem |
| Raio Solar | sol nasce na flor e cresce em três tamanhos, brilhos chegam, fio-guia e colchetes | feixe: fio branco, traços que correm, pulsos dourados em divisa, borda na largura que fere | fio pontilhado e brilhos |
| Jardim Furioso | cerca com botões; depois o sol na flor | a cerca abre em flores rosa; o raio leva pétalas nas bordas | idem |

### Números (desempenho)

`--gym=celadon_gym --bench=1`, mesma linha de comando da seção B1v, mesma GPU integrada (Mesa Intel RPL-P), 2 rodadas
(carga média da máquina perto de 1).

| Caso (Intel integrada) | Δ visíveis − escondidos (r1 / r2) | `_draw` médio | perigos máx |
|---|---|---|---|
| Erika, Tangela (Chicote e Enredar) | +0,12 / +0,13 ms | 42–43 µs | 3 |
| Erika, Victreebel (Folha, Ácido e Sucção) | +0,20 / +0,22 ms | 53–55 µs | 12 |
| Erika, Vileplume (Pétalas, Pó, Raio e Jardim juntos) | +0,29 / +0,29 ms | 51–53 µs | 9 |

Abaixo da meta de 0,6 ms e do Brock na mesma GPU. Na RTX 3050 não foi medido. O bench não lança o canal. Nós novos:
nenhum. `stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes, sem refazer em série (o `check_gym_kits` lança 40 golpes, com a Erika).
- Capturas olhadas: `docs/gym-moves/erika.png`, `erika-animacao.png` (10 golpes × 6 quadros), `erika-tela.png`
  (Enredar, Sucção, Pétalas, Pó, Raio Solar e Jardim em tela inteira), `erika-sinais.png`. Refeitos depois de olhar: o
  tufo (era um bloco azul), a boca (era um aro vazado), o corte da folha, os tufos do pó e o clarão do raio (enchiam a
  área).
- Outros líderes e Elite 4: nenhum arquivo deles foi alterado e os ramos novos do `GymMon` e do `LegendHazardArt` só
  valem para `ERIKA`; as capturas deles não foram geradas de novo.

### Não verificado e pontos fracos

- Ninguém jogou. A captura usa o piso do local (areia e grama) **sem a mecânica da arena**: as trepadeiras e as nuvens
  de pólen não aparecem; a distinção (azul, rosa, laranja e contorno ameixa contra verde e amarelo liso) foi escolhida
  pela cor, não vista lado a lado. `erika-cartao.png` foi gerado e não olhado.
- A ferramenta desenha o corpo 1,5× menor que o jogo: a boca, a flor e o aro da Tangela usam a escala real, vista só na
  escala da captura (ali a boca da Sucção tapa a cabeça do Victreebel). O eco do canal quebrado não foi capturado.
- Desenhos mais fracos: **Sucção** (os braços da espiral são finos; quem lê é a boca e as folhas); **Chicote de Vinha**
  (as vinhas saem de tufos no começo de cada linha, não da Tangela: ver propostas); **Pó Paralisante** no aviso (só o
  contorno e grãos caindo); **Jardim Furioso** (o raio difere do Raio Solar só pelas pétalas); **Fotossíntese** (o
  brilho é aro e brilhos por cima: o sprite não muda de cor).

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Chicote de Vinha**: o cast `cross` centra o X no jogador, com as linhas começando a 150 px dele. Para os chicotes
  saírem da Tangela seria preciso outro cast (duas linhas a partir do corpo) ou um campo de origem no `cross`.
- **Folha Navalha**: a folha desenhada tem 26 px de comprimento e o acerto, 22 (`r` 11). `r` 13 iguala.
- **Pó Paralisante**: sem `orbit`, vale o padrão do `drift_zones` (230 px do centro da arena): as nuvens nascem longe
  do Vileplume. Um `orbit` menor as faria sair de perto da flor.

## K1v. Registro do visual do Koga (2026-12-14)

Regra **Truque Ninja**. Kits e números já estavam em `data/gyms.json` (`leaders.fuchsia_gym`); esta fatia só desenha.

### O que entrou

- **Lugar do líder**: `GymMon.KOGA = 8` em `LEADER_STAGE` (skins na faixa `SK_E4_0 + 32 × 8`, 18 skins `KG_*`). O
  `LegendHazardArt` ganhou o 9º shader (`shaders/gym_hazard_koga.gdshader`), o atlas e as tabelas `KOGA_PAD` /
  `KOGA_SKY`. Eco de 0,45 s e poses como nos outros. Elite 4 e os outros líderes não mudam (nenhum arquivo deles foi
  alterado).
- **Atlas** `assets/vfx/gym_koga_motifs.png` (`tools/make_gym_koga_motifs.py`): as 42 células da **Agatha** na mesma
  ordem (o gerador importa o dela; o arquivo dela não é regravado) e 17 novas: caveira pequena, bola de gás em chamas
  (2 quadros), escama da asa (2 quadros), meia-lua de vento, brilhos, estrepe (makibishi), shuriken (2 giros e a
  grande), selo ninja (2 tamanhos), estrela de impacto e bola da explosão (2 quadros).
- **Shader** `shaders/gym_koga.gdshaderinc`, incluído depois de `elite_bruno`, `gym_brock` e `elite_agatha`.
  Reaproveita sem cópia: da Agatha, a poça (`ag_puddle`, aqui na rampa verde), a sombra (`ag_shadow`), os riscos
  (`ag_speed`) e as células de lodo, respingo, gota, bolhas e fumaça; do Bruno, as peças sem atlas (divisas, saída do
  anel); do Brock, o `gb_snap`.
- **Leitura no dojo** (tatame verde-oliva, gás roxo liso e sem contorno, poças roxas da arena): todo desenho tem
  contorno quase preto; o aviso é **verde-limão** (rosa no psíquico, prata no vento, laranja no fogo, vermelho na Arte
  Ninja); o gás do Koffing é **amarelo**, com caveira; a poça que fere é **verde**, com bolhas e contorno tracejado.
- **Clones da arena** (`GymMon.mimic`): `_koga_dress` põe a origem do desenho no corpo de quem lança (o verdadeiro ou
  o clone): o Lodo sai da boca do clone e o Raio Psíquico, dos olhos dele. Nenhuma skin usa a tinta do perigo (a do
  clone é outra): o golpe repetido sai idêntico, quadro a quadro.
- **Só desenho, dano 0**: a película da Armadura Ácida (`GUARD_KEY`, círculo em volta do Muk durante a guarda) e o
  Weezing que pisca (`CHARGE_KEY`, como o Voltorb do Surge).
- **Corpo**: o Koffing incha e se joga (`PO_LOOM`) e treme na explosão de gás (`PO_ACHE`); a Venomoth dá o coice do raio
  (`PO_BEAM`), treme soltando o pó e gira no vento (`PO_SPIN`); o Muk bate no chão (`PO_STOMP`), **derrete** na
  guarda e estoura; o Weezing bate no chão, incha tremendo no canal e gira no anel de shurikens.
- `tools/capture_gym_moves.gd`: tempos do Koga e `--clone=1` (com `--wide=1`: repete cada golpe de padrão por `mimic`
  de um ponto ao lado; salva `koga-clone.png`). `tools/check_gym_kits.gd` confere a skin, a origem e a altura do
  desenho do clone. `tools/check_gym_moves.gd` usava o Weezing como exemplo de ás **sem** kit; passou a usar o Rhydon.

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Lodo | bolhas na boca; a bola de lodo roxo sai dela em arco, pingando, sobre a sombra | clarão, respingo verde, gotas | fumaça; fica a poça verde |
| Poluição | caveira-fantasma, três tufos amarelos fecham | nuvem amarela de borda em gomos com a caveira, tufos girando | tufos sobem |
| Explosão de Gás | estrela de bolas-fantasma em volta do Koffing, rumo pontilhado | bolas de gás em chamas com esteira de fumaça | um tufo |
| Raio Psíquico | aros pulsando nos olhos, aros-fantasma na faixa, colchetes | clarão; aros rosa e ciano correndo, fio branco | aros pontilhados |
| Pó Venenoso | escamas das asas caem girando, grãos lilás | o pó levanta em tufos lilás, escamas saltam | tufos e brilhos verdes sobem |
| Vento Prateado | arcos finos, divisas do empurrão em três raios | fileiras de meias-luas de prata, riscos e brilhos | pontilhado |
| Onda de Lodo | ondas-fantasma até o alcance, divisas na saída | faixa de lodo de crista em gomos (luz verde), bolhas atrás | — |
| Pancada | sombra que cresce, pingos; travada: riscos da queda | estrela, coroa de lodo, anel de choque | respingo; fica a poça |
| Armadura Ácida | película verde que gira em volta do Muk, gotas escorrendo, brilho; depois doze fios de ácido | coroas de gotas de ácido, anel verde | bolhas e fumaça |
| Tóxico | três estrepes caem sobre o contorno | estrepes cravados de ponta verde, brilho, bolha | tufo |
| Golpe de Fumaça | bomba de fumaça cinza no ponto de chegada, divisas até o círculo | estrela, caveira, riscos, fumaça soprada | fumaça sobe |
| Explosão | o Weezing pisca cada vez mais rápido, anéis laranja fecham; depois doze traços | estrela, bola de fogo, coroas de labaredas, anel de choque | fumaça em duas coroas |
| Arte Ninja | estrepes com o selo 忍; shuriken grande na fumaça; selo no chão | shuriken atravessa o círculo; anel de shurikens girando | — |

### Números (desempenho)

`--gym=fuchsia_gym --bench=1`, mesma linha de comando da seção B1v, mesma GPU integrada (Mesa Intel RPL-P), 2 rodadas
(carga média da máquina perto de 1).

| Caso (Intel integrada) | Δ visíveis − escondidos (r1 / r2) | `_draw` médio | perigos máx |
|---|---|---|---|
| Koga, Koffing (Lodo, Poluição e Explosão de Gás) | +0,25 / +0,26 ms | 91–95 µs | 27 |
| Koga, Venomoth (Raio, Pó e Vento) | +0,42 / +0,44 ms | 62–65 µs | 7 |
| Koga, Muk (Onda de Lodo) | +0,35 / +0,33 ms | 52–55 µs | 1 |
| Koga, Weezing (Tóxico e Arte Ninja) | +0,44 / +0,46 ms | 69 µs | 9 |

Abaixo da meta de 0,6 ms. Na RTX 3050 não foi medido. O bench não lança salto, sumiço, guarda nem canal (um círculo
cada). Nós novos: nenhum. `stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes, sem refazer em série (o `check_gym_kits` lança 53 golpes, com o Koga e a
  repetição pelo clone).
- Capturas olhadas: `docs/gym-moves/koga.png`, `koga-animacao.png` (13 golpes × 6 quadros), `koga-tela.png` (parte) e
  `koga-clone.png` (Lodo, Raio, Vento e Onda saindo do clone, iguais aos do verdadeiro). Refeitos depois de olhar: o
  selo (parecia um rosto), o estrepe (escuro e pequeno), a película da guarda (não saía) e o selo grande (tapava o
  Weezing).

### Não verificado e pontos fracos

- Ninguém jogou. A captura usa o piso do local (tábuas marrons) **sem a mecânica da arena**: o tatame, o gás roxo e as
  poças não aparecem; a distinção foi escolhida pela cor, não vista lado a lado. O clone foi visto como ponto de
  origem (`mimic`), não com o corpo de fumaça. `koga-sinais.png` e `koga-cartao.png` foram gerados e não olhados.
- O que entrega o verdadeiro **não é desenho, é regra**: o clone só repete os golpes de padrão (Lodo, Raio Psíquico,
  Pó, Vento, Onda de Lodo, Tóxico); Poluição, Explosão de Gás, Pancada, Armadura, Golpe de Fumaça, Explosão e Arte
  Ninja só o verdadeiro faz, e o lodo do clone não deixa poça (`mimic` não passa pelo `_post`).
- Desenhos mais fracos: **Tóxico** (os estrepes leem como pirâmides de espinho e tapam o jogador parado em cima);
  **Armadura Ácida** na guarda (película pequena, do tamanho do Muk); **Onda de Lodo** (faixa fina: lê pela cor e pela
  crista); **Golpe de Fumaça** (estrela e caveira genéricas; quem lê é a fumaça); a bola de **Lodo** é grande perto do
  Koffing (célula da Agatha, sem mudança).

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Poluição**: `orbit` 150 é medido do centro da arena; as nuvens não saem do Koffing. Um cast que nasça no corpo (ou
  um campo de origem) ligaria a nuvem a ele.
- **Lodo do clone**: se o clone também deixasse a poça (com o dano × `dmg_k`), sobraria uma diferença a menos.
- **Pó Venenoso**: a chuva cai em volta do jogador (170 px), longe da Venomoth; um `ahead`/origem perto dela faria o
  pó "cair das asas" de verdade.

## Sa1v. Registro do visual da Sabrina (2026-12-14)

Regra **Visão do Futuro**. Kits e números já estavam em `data/gyms.json` (`leaders.saffron_gym`); esta fatia só desenha.

### O que entrou

- **Lugar da líder**: `GymMon.SABRINA = 9` em `LEADER_STAGE` (skins na faixa `SK_E4_0 + 32 × 9`, 20 skins `SB_*`). O
  `LegendHazardArt` ganhou o 10º shader (`shaders/gym_hazard_sabrina.gdshader`), o atlas e as tabelas `SABRINA_PAD` /
  `SABRINA_SKY`. Eco de 0,45 s e poses como nos outros. Elite 4 e os outros líderes não mudam (nenhum arquivo deles foi
  alterado; a Venomoth do Koga segue com o desenho dela).
- **Atlas** `assets/vfx/gym_sabrina_motifs.png` (`tools/make_gym_sabrina_motifs.py`): as 59 células do **Koga** na mesma
  ordem (o gerador importa o dele; o arquivo dele não é regravado) e 12 novas: colher voando, colher em pé que entorta
  (3 quadros), mão espalmada (pequena e grande), relógio, caco de vidro, Z, cruz, moldura do espelho e arco de som.
- **Shader** `shaders/gym_sabrina.gdshaderinc`, incluído depois de `elite_bruno`, `gym_brock`, `elite_agatha` e
  `gym_koga`. Reaproveita sem cópia: do Koga, o Raio Psíquico inteiro (`kg_psy`), o aviso, o contorno e a borda em gomos,
  e as células de escama, meia-lua, brilho e estrela; da Agatha, a sombra (`ag_shadow`) e a espiral; do Bruno, as
  divisas e a saída do anel. Os desenhos psíquicos da Lorelei (Slowbro, Jynx) não têm atlas e ficaram de fora.
- **Leitura em Saffron** (salão escuro, portais e linha rosa): todo desenho tem contorno quase preto; o aviso é
  **dourado** (ciano no Mr. Mime, verde na Venomoth, laranja na Profecia); o rosa só aparece dentro de desenho com
  contorno (aros do feixe, almofada da luva).
- **Imagens do Espelho** (`GymMon.mimic`): `_sabrina_dress` põe a origem do desenho em quem lança. Os golpes de padrão
  do Mr. Mime (Confusão e o tapa da Cena Muda) saem também de cada imagem: a mão e os arcos nascem nela. Foi preciso
  refazer a origem dos repetidos depois do `_post` (que apontava todos para o corpo verdadeiro).
- **Só desenho, dano 0**: o corpo que se desmancha onde estava antes do Teletransporte (`VANISH_KEY`), a moldura em
  volta de cada imagem do Espelho (`MIRROR_KEY`) e a roda do canal (`CHARGE_KEY`: Dança Trêmula; pelo id, Recuperação).
- **Corpo**: o Kadabra dá o coice do raio, ergue e desce os braços na Cinese e assoma na Previsão; o Mr. Mime empurra
  com as mãos, desce a mão na Cena Muda e gira no Espelho; a Venomoth treme (pó, zumbido) e, na Dança Trêmula, vai de
  um lado para o outro batendo as asas; o Alakazam encolhe tremendo e salta aberto na Onda Mental, arremessa a salva e
  bate no chão na Sala dos Truques.
- `tools/capture_gym_moves.gd`: tempos da Sabrina; `--clone=1` num kit com Espelho lança o Espelho de verdade antes do
  golpe (salva `sabrina-clone.png`). `tools/check_gym_kits.gd` confere a skin, a altura e a origem do golpe repetido
  pela imagem, e o dano 0 dos círculos só de desenho.

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Raio Psíquico | a colher em pé entorta dentro dos aros que pulsam; aros-fantasma na faixa, colchetes | clarão; aros rosa e ciano correndo, fio branco | aros pontilhados |
| Teletransporte | o corpo se desmancha em fios que sobem; no ponto de chegada remonta em fios, brilhos fecham; três arcos-fantasma no cone | estrela no corpo, três arcos de força | arcos pontilhados |
| Cinese | cinco colheres giram em volta do Kadabra e param, rumo pontilhado | saem rodopiando em espiral, risco dourado | brilho |
| Previsão | relógio no chão, ponteiro que dá a volta, doze traços da borda acendem | coluna de luz do alto, estrela, anel de choque | relógio pontilhado |
| Parede Invisível | mãos espalmadas batem no vidro uma a uma, divisas na saída | mãos empurram, riscos de reflexo, fio do vidro | cacos |
| Confusão | mão que empurra, arcos correndo até o alvo, espiral-fantasma | espiral girando, estrelas tontas | estrelas fecham |
| Espelho | moldura oval sobe em fantasma | moldura dourada em volta de cada imagem, reflexo que passa | cacos |
| Cena Muda | parede de mãos; a mão sai do Mr. Mime, vira a mão gigante sobre a sombra e desce | tapa espalmado, estrela, anel de choque | marca da mão vazada |
| Feixe Sinal | brilho nas antenas, ziguezague-fantasma, setas do lado da varredura | duas ondas trançadas verde e rosa, nós brancos | pontilhado |
| Pó do Sono | escamas caindo sobre o Z | nuvem azulada em gomos, Z que sobem, grãos | Z sobem |
| Zumbido | arcos de som em roda no corpo | arcos duplos que tremem, dois fios atrás | brilho |
| Dança Trêmula | escamas em roda que treme, arcos de tremor dos dois lados, brilhos rosa | — | coroa de brilhos |
| Onda Mental | as duas colheres entortam, uma para cada lado; ondas-fantasma, divisas na saída | anel de três fios que ondulam | — |
| Colheres | colheres recuam apontadas, rumo pontilhado | salva de colheres retas com risco dourado | brilho |
| Recuperação | cruzes verdes sobem, aro que fecha | — | coroa de cruzes |
| Sala dos Truques | parede final tracejada no raio onde a sala para, divisas para dentro | parede de ladrilhos dourados e violeta que trocam de cor; fora, pontilhado ralo | — |
| Profecia | marcas com o olho que abre; salto e onda em laranja | coluna, arcos, anel | — |

### Números (desempenho)

`--gym=saffron_gym --bench=1`, mesma linha de comando da seção B1v, mesma GPU integrada (Mesa Intel RPL-P). **A máquina
não estava quieta** (carga média 1,2 a 1,9): entre rodadas iguais a diferença variou até ±0,5 ms, mais que o que se mede.

| Caso (Intel integrada) | Δ visíveis − escondidos (rodadas) | `_draw` médio | perigos máx |
|---|---|---|---|
| Kadabra (Raio, Cinese, Previsão) | +0,01 / +0,29 / +0,28 / +0,60 ms | 51–58 µs | 9 |
| Mr. Mime (Parede, Confusão, Cena Muda) | +0,11 / +0,36 / +0,33 / +0,25 ms | 43–45 µs | 5 |
| Venomoth (Feixe, Pó, Zumbido) | +0,19 / +0,22 / +0,27 / +0,63 ms | 93–113 µs | 34 |
| Alakazam, antes da saída cedo dos anéis | +1,22 / +0,95 ms | 56–64 µs | 22 |
| Alakazam, depois | +0,62 / +0,04 ms | 56 µs | 22 |

O Alakazam passava da meta de 0,6 ms: a Sala dos Truques e a Onda Mental são anéis do tamanho da tela. Agora saem antes
da conta de ângulo e distância (dentro da sala, no eco e longe da faixa). Sozinha, a Sala mediu +0,72 antes e −0,02 /
+0,49 / +0,25 depois. Com este ruído **não dá para afirmar que todos ficam abaixo de 0,6 ms**; falta medir com a máquina
quieta. Na RTX 3050 não foi medido. O bench não lança sumiço, canal nem Espelho. Nós novos: nenhum.
`stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes, sem refazer em série (o `check_gym_kits` lança 70 golpes).
- Capturas olhadas: `docs/gym-moves/sabrina-animacao.png` (17 golpes × 6 quadros), `sabrina-clone.png` (Confusão e
  Cena Muda saindo das imagens), parte de `sabrina-tela.png` e de `sabrina.png`. Refeitos depois de olhar: o olho da
  Profecia (a célula da Agatha saía escura e ilegível; virou desenho próprio), a mão gigante depois do tapa (cheia,
  tapava o jogador; ficou vazada) e a origem dos golpes repetidos pelas imagens (saíam do corpo verdadeiro).

### Não verificado e pontos fracos

- Ninguém jogou. A captura usa o piso do local **sem a mecânica da arena**: os portais e a linha rosa não aparecem; a
  distinção foi escolhida pela cor, não vista lado a lado. `sabrina-sinais.png` e `sabrina-cartao.png` foram gerados e
  não olhados. As poses do corpo foram vistas só de passagem nas tiras.
- Depois da última mudança do shader (saída cedo dos anéis) as capturas foram refeitas, mas só a tira da Sala dos
  Truques foi olhada de novo; os checks não compilam shader.
- Desenhos mais fracos: **Dança Trêmula** (escamas e arcos pequenos em volta da Venomoth); **Zumbido** (arcos pequenos,
  do tamanho do acerto); **Onda Mental** (anel fino: lê pelas colheres e pela ondulação); **Sala dos Truques** (lê como
  parede em xadrez, não como "sala"); **Teletransporte**, a saída (fios claros discretos sobre piso claro); as setas da
  varredura do **Feixe Sinal** são pequenas; a colher do **Raio Psíquico** cobre a cabeça do Kadabra.
- A Confusão repetida põe três círculos no mesmo ponto (o verdadeiro e os das duas imagens): os desenhos coincidem.

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Confusão / Cena Muda com Espelho**: o `burst` mira o jogador de onde quer que saia, então a repetição cai no mesmo
  círculo (dano somado, sem área nova). Um `ahead` ou desvio por imagem daria um círculo próprio a cada uma.
- **Zumbido**: `r` 9 é pequeno para um arco de som legível; `r` 12 deixaria o desenho maior sem passar do acerto.
- **Pó do Sono**: `orbit` 140 é medido do centro da arena; as nuvens não saem da Venomoth.
- **Cinese**: as colheres nascem a 56 px do corpo e ficam paradas no aviso (o giro é só desenho); `spin` 0,8 quase não
  curva em 3 s.

## Bl1v. Registro do visual do Blaine (2026-12-14)

Regra **Chão em Brasa**. Kits e números já estavam em `data/gyms.json` (`leaders.cinnabar_gym`); esta fatia só desenha.

### O que entrou

- **Lugar do líder**: `GymMon.BLAINE = 10` em `LEADER_STAGE` (skins na faixa `SK_E4_0 + 32 × 10`, 20 skins `BL_*`). O
  `LegendHazardArt` ganhou o 11º shader (`shaders/gym_hazard_blaine.gdshader`), o atlas e as tabelas `BLAINE_PAD` /
  `BLAINE_SKY`. Eco de 0,45 s e poses como nos outros. Elite 4 e os outros líderes não mudam.
- **Atlas** `assets/vfx/gym_blaine_motifs.png` (`tools/make_gym_blaine_motifs.py`): as 35 células do **Bruno** na mesma
  ordem (o gerador importa o dele; o arquivo dele não é regravado) e 15 novas: brasa, mandíbula, labareda grande (2
  quadros), língua de fogo deitada (2), ferradura, perna com casco, chifre, o 大, Rapidash a galope (2), pegada, cone
  do vulcão e coroa.
- **Shader** `shaders/gym_blaine.gdshaderinc`, incluído depois de `elite_bruno` e `gym_brock`. Reaproveita sem cópia e
  sem alterar: a poça de fogo do Bruno (`br_pool`), a estrela, a poeira, as pedras que saltam, as rachaduras, as divisas
  e a saída do anel.
- **Leitura em Cinnabar** (lava vermelho-alaranjada, sem contorno, e aviso de lava em laranja): todo **aviso é azul de
  maçarico** (creme nos golpes de tipo Normal: Pisotão, Chifrada, Velocidade Extrema); o fogo do golpe é amarelo-claro
  com contorno quase preto; a poça que fica no chão é a do Bruno com um **fio azul tracejado** por dentro da borda.
- **Só desenho, dano 0**: as pistas das cinco investidas e o círculo do Uivo (`CHARGE_KEY`).
- **O aro que fecha o Inferno** usava a skin do Articuno (família de lendário, tingida). Com a chave nova `RING_KEY`
  (`@ring`) na tabela do líder ele ganha desenho próprio; quem não tem a chave (Lorelei) segue igual.
- **Corpo**: o Growlithe se ergue e se joga nas Brasas, gira na Roda de Fogo e estica o pescoço tremendo no Uivo; o
  Ponyta empina e bate (Pisotão, Redemoinho); o Rapidash dá o coice da Explosão de Fogo e encolhe tremendo antes da
  Onda de Calor; o Arcanine dá o coice do Lança-Chamas, bate no chão na Erupção e treme e salta aberto no Inferno.
- `tools/capture_gym_moves.gd`: tempos do Blaine (`ANIM_AT`, `WIDE_AT`).

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Brasas | chama-piloto azul na boca, rumo pontilhado de cada brasa com seta | carvão aceso com cauda de chama e faíscas | estrela de brasa |
| Presas de Fogo | mandíbula aberta em volta do pouso, em fantasma azul; travada, vira osso e pisca | fecha no meio, clarão, estrela, chamas em roda | fumaça; depois a poça |
| Roda de Fogo | três raios de línguas em fantasma azul, cubo tracejado | línguas de fogo correndo para a ponta, cubo girando | chaminhas somem |
| Uivo | arcos de som sobem da boca; 8 chamas acendem em volta, uma a uma | — | aro de choque e labaredas |
| Investida de Chamas | ferraduras-fantasma aparecem até a ponta | ferradura em brasa com chama a cada passada | marcas somem; poças |
| Pisotão | duas pernas com casco sobem dos lados, sombra, rachaduras até a borda | batem com estrela, dois aros de choque, pedras | ferraduras e poeira |
| Redemoinho de Fogo | espiral e línguas em fantasma azul girando devagar | cata-vento de línguas que escorrem para o meio, labareda no olho | fumaça |
| Chifrada | chifre-fantasma correndo, divisas | chifre piscando na frente, riscos de velocidade | estrela onde parou |
| Explosão de Fogo | 大 azul vazado no cruzamento, chaminhas-piloto pelos braços | 大 em clarão, línguas saindo pelos quatro braços | chaminhas somem |
| Onda de Calor | arcos tracejados azuis por onde passa, divisas na saída | três fios que ondulam e chamas na frente | — |
| Galope em Chamas | Rapidash-fantasma na entrada, divisas no rumo | Rapidash cruza em 3 quadros com rastro de línguas | ferraduras e chaminhas |
| Velocidade Extrema | três divisas grandes piscando, pegadas-fantasma | riscos brancos e divisas residuais | pegadas |
| Lança-Chamas | chama-piloto na boca, traços do lado para onde varre | jato de línguas com miolo claro | fagulhas |
| Erupção | cone do vulcão brota em fantasma azul (vazado) | coluna de três labaredas, bombas de lava | cone some, fumaça |
| Inferno | labaredas em fantasma azul nos três setores; depois chamas azuis na borda | campo de labaredas; aro de chamas que fecha, divisas na saída | chaminhas |
| Rei do Vulcão | os mesmos, com a coroa sobre o cone | pegadas em brasa, coluna com coroa, onda com labaredas grandes | — |

### Números (desempenho)

`--gym=cinnabar_gym --bench=1`, mesma linha de comando da seção B1v, GPU integrada (Mesa Intel RPL-P), carga média
0,9 a 1,1 (rodadas repetidas diferiram em até 0,03 ms).

| Caso (Intel integrada) | Δ visíveis − escondidos (r1 / r2) | `_draw` médio | perigos máx |
|---|---|---|---|
| Growlithe | +0,14 / +0,11 ms | 75 µs | 12 |
| Ponyta | +0,19 / +0,18 ms | 62–64 µs | 8 |
| Rapidash | +0,32 / +0,31 ms | 55–66 µs | 5 |
| Arcanine, tudo junto | +0,85 / +0,87 ms | 64–65 µs | 16 |
| Arcanine, só Inferno | +0,54 antes; +0,50 / +0,47 depois da saída cedo | 48–52 µs | 4 |
| Arcanine, só Lança-Chamas / Erupção / Rei do Vulcão | +0,17 / +0,15 / +0,21 ms | 46–61 µs | 1–10 |

O Arcanine com **todos os golpes ao mesmo tempo** passa da meta de 0,6 ms (0,86); cada golpe sozinho fica abaixo. O
kit lança um por vez, então o caso de jogo é o da linha de cada golpe. O Inferno são três setores que cobrem 3/4 da
tela: sai antes do ângulo (fora do raio, longe da cunha, eco terminado) e lê o atlas uma vez por pixel; os anéis (Onda
de Calor, aro do Inferno) saem só com o raio. Na RTX 3050 não foi medido. O bench não lança investida, salto nem canal.
Nós novos: nenhum. `stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes, sem refazer em série. O `check_gym_kits` passou a cobrir `cinnabar_gym` (87 golpes).
- Capturas olhadas: `blaine-animacao.png` (17 golpes × 6 quadros), `blaine-tela.png`, `blaine.png`, `blaine-sinais.png`.
  Refeitos depois de olhar: o Redemoinho (chaminhas soltas viraram cata-vento de línguas), os arcos do Uivo (ficavam
  atrás do corpo), o aviso das Brasas (cinco fantasmas sobrepostos viravam uma mancha), a perna do Pisotão, os fios da
  Onda de Calor (1 px), o Rapidash (girava com a faixa; agora fica de lado) e o 大 e o cone no fim do aviso (o clarão
  cheio tapava o jogador; ficaram vazados).

### Não verificado e pontos fracos

- Ninguém jogou. A captura não tem a **mecânica da arena** (a lava que sobe, os gêiseres): a distinção do fogo do golpe
  foi vista só contra o piso de Cinnabar, não ao lado da onda de lava. `blaine-cartao.png` foi gerado e não olhado.
- Desenhos mais fracos: **Pisotão** (a perna com casco lê como bloco no clarão); **Lança-Chamas** (lê como campo de
  línguas em fileiras, pouco como jato contínuo); **Roda de Fogo** (são três raios, não uma roda); **Explosão de Fogo**
  (a área é um X de quatro braços: o 大 fica só no meio); **Galope** (a entrada da faixa fica na borda da arena, e o
  Rapidash aparece em 3 posições); a poça de fogo é a do Bruno, vermelho-escura, perto das cores da lava (o fio azul
  é o que a separa).
- As chamas-fantasma azuis pequenas podem lembrar gotas num quadro parado.

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Explosão de Fogo**: um cast de cinco braços (ou um quinto braço para cima) deixaria a área igual ao 大.
- **Roda de Fogo**: `n` 4 e `len` menor leriam mais como roda.
- **Galope em Chamas**: `act` 0,26 dá só 3 quadros de travessia; 0,4 deixaria o galope visível.
- **Pisotão / Fogo Selvagem**: `r` 130–140 com `tele` 0,6 é quase um terço da arena; conferir jogando.

## G1v. Registro do visual do Giovanni (2026-12-14)

Regra **Chão Dele**. Kits e números já estavam em `data/gyms.json` (`leaders.viridian_gym`); esta fatia só desenha.

### O que entrou

- **Lugar do líder**: `GymMon.GIOVANNI = 11` em `LEADER_STAGE` (skins na faixa `SK_E4_0 + 32 × 11`, 26 skins `GV_*`). O
  `LegendHazardArt` ganhou o 12º shader (`shaders/gym_hazard_giovanni.gdshader`), o atlas e as tabelas `GIOVANNI_PAD` /
  `GIOVANNI_SKY`. Eco de 0,45 s e poses como nos outros. Elite 4 e os outros líderes não mudam (nenhum arquivo deles foi
  alterado). Com ele, os oito ginásios têm desenho próprio; o `check_gym_kits` passou a conferir isso.
- **Atlas** `assets/vfx/gym_giovanni_motifs.png` (`tools/make_gym_giovanni_motifs.py`): as 35 células do **Bruno** na
  mesma ordem (o gerador importa o dele; o arquivo dele não é regravado) e 22 novas. Reaproveitadas de outros geradores,
  sem mudança: bola de lodo, respingo (2), bolhas (3) e gota da Agatha, caveira do Koga, labareda grande do Blaine (2).
  Desenhadas aqui: chifre e pata do Rhyhorn, cabeça de toupeira e monte de terra, ferrão e espinho da Nidoqueen,
  megachifre, garra e veia de raiva do Nidoking, broca do Rhydon (2 quadros) e lâmina de pedra.
- **Shader** `shaders/gym_giovanni.gdshaderinc`, incluído depois de `elite_bruno` e `gym_brock`. Reaproveita sem cópia e
  sem alterar: pedras, lasca, cratera, estrela, poeira, pedras que saltam, rachaduras em zigue-zague, divisas e a saída
  do anel do Bruno; `gb_snap` e `gb_front` do Brock. Cinco golpes de fenda usam uma função só (`gv_fiss`), três anéis
  outra (`gv_nova`) e três saltos outra (`gv_leap`).
- **Leitura em Viridian** (granito escuro, terra solta marrom com fita amarela e preta, poeira bege, luz quente das
  lâmpadas, vermelha na fúria): o **aviso de terra e pedra é verde-água**; creme nos golpes de tipo Normal e no
  Megachifre; magenta nos de veneno. A pedra do golpe é cinza-clara, a terra revolvida é clara, a lama é argila
  cinzenta; tudo com contorno quase preto e o fio branco tracejado na borda da área. Laranja e amarelo ficam com a
  arena (aviso do tremor); só a Terra Arrasada usa brasa, no golpe.
- **Só desenho, dano 0**: as pistas das três investidas (Investida de Chifre, as duas do Estouro, Megachifre).
- **O aro que fecha o Abalo** usa a chave `RING_KEY` (como o Inferno do Blaine): pedras rolando para dentro.
- **Corpo**: o Rhyhorn empina e bate (pisada) e se joga para lançar as pedras; o Dugtrio bate no chão e salta aberto na
  Magnitude; a Nidoqueen gira soltando os ferrões e bate o pé nas fendas e na cerca; o Nidoking se joga para cuspir o
  lodo, gira no Frenesi e salta aberto na onda de lodo; o Rhydon dá o coice da Broca, bate no chão nas lâminas e treme
  no Abalo. Investida, salto e cavar têm o movimento deles.
- `tools/capture_gym_moves.gd`: tempos do Giovanni (`ANIM_AT`, `WIDE_AT`).

### Golpe a golpe

| Golpe | Aviso | Golpe | Eco |
|---|---|---|---|
| Investida de Chifre | chifre-fantasma correndo pela pista, divisas | chifre na frente do corpo, poeira, dois sulcos das patas | estrela onde parou, sulcos somem |
| Terraplenar | duas patas sobem dos lados, sombra, rachaduras até a borda | batem com estrela; roda de montes de terra empurrada para fora, aros de choque | montes na borda, poeira |
| Rajada de Pedras | pedras-fantasma tremendo na boca, rumo pontilhado com seta | pedras girando com grãos de poeira | estrela de lascas |
| Estouro | as duas investidas e a pisada acima | — | — |
| Cavar | monte de terra que anda com rachaduras; travado: três cabeças-fantasma sobem | o Dugtrio sai: pedras, montes em volta, aros | cratera e poeira |
| Bomba de Lama | bola de lama cai do alto sobre a sombra | respingo em coroa, gotas saltando | bolhas |
| Magnitude | arcos em zigue-zague de sismógrafo, divisas na saída | crista de terra dentada com pedras pulando na frente | — |
| Ataque Triplo | cabeça-fantasma de toupeira subindo em cada círculo; depois rachaduras com montes-fantasma | a cabeça salta para fora; fendas com montes em fila e a cabeça na ponta | cabeça afunda; some em pontilhado |
| Pancada | sombra que cresce, alvo tracejado que fecha; travada: riscos da queda | estrela grande, dois aros, rachaduras, pedras | cratera e poeira |
| Ferroada Venenosa | ferrões-fantasma em roda no corpo, recuando | ferrões roxos de ponta verde, fio de pingos | bolha que estoura |
| Poder da Terra | rachadura crescendo, pontas-fantasma | fenda de borda dourada; pedras e estouros de luz dourada brotam em fila | some em pontilhado |
| Cerco Tóxico | espinhos sobem do chão em fantasma magenta, divisas na saída | cerca de espinhos roxos com gota verde, tremendo; depois a Pancada | espinhos afundam |
| Megachifre | chifre-fantasma grande correndo, divisas | chifre piscando, três divisas verdes, riscos brancos | estrela |
| Bomba de Lodo | bola roxa cai sobre a sombra, caveira-fantasma no chão | respingo roxo, gotas | bolhas; fica a poça roxa de fio verde |
| Frenesi | garras-fantasma nas pontas, riscos pontilhados, veia de raiva | quatro garras girando com três riscos cada, veia de raiva pulando | garras somem |
| Tremor Venenoso | rachaduras em magenta; arcos em gomos | fendas de fio verde com bolhas e caveiras; onda de lodo em gomos | — |
| Broca | broca-fantasma girando devagar, rosca pontilhada, traços do lado da varredura | broca de aço girando, rosca correndo pela faixa, faísca na ponta | grãos |
| Demolidor | pedregulho descendo sobre a sombra | estilhaça em seis pedras que voam, estrela, aros, rachaduras | cratera e poeira |
| Lâmina de Pedra | rachaduras e pontas de lâmina em fantasma | lâminas de pedra sobem do chão em fila, uma a uma | afundam em pontilhado |
| Abalo | rachaduras em estrela por todo o setor; depois pedras-fantasma na borda | cada rachadura joga a pedra para cima; aro de pedras que fecha, divisas na saída | buracos somem |
| Terra Arrasada | os mesmos do Demolidor, das fendas e do anel | pedras em brasa, fendas com labaredas, crista em brasa com chamas | chamas e cratera |

### Números (desempenho)

`--gym=viridian_gym --bench=1`, mesma linha de comando da seção B1v, GPU integrada (Mesa Intel RPL-P), carga média
0,6 a 1,1 (rodadas repetidas diferiram em até 0,08 ms).

| Caso (Intel integrada) | Δ visíveis − escondidos (r1 / r2) | `_draw` médio | perigos máx |
|---|---|---|---|
| Rhyhorn (Terraplenar e Rajada de Pedras) | +0,24 / +0,22 ms | 55–60 µs | 12 |
| Dugtrio (Lama, Magnitude, Ataque Triplo) | +0,42 / +0,34 ms | 45–49 µs | 9 |
| Nidoqueen (Ferroada, Poder da Terra, cerca) | +0,53 / +0,52 ms | 86–90 µs | 26 |
| Nidoking (Lodo, Frenesi, Tremor Venenoso) | +0,56 / +0,56 ms | 56–57 µs | 15 |
| Rhydon, tudo junto | +1,13 / +1,10 ms | 53–56 µs | 16 |
| Rhydon, só Broca / Abalo / Terra Arrasada | +0,04 / +0,51 / +0,44 ms | 37–41 µs | 1–6 |
| Rhydon, só Lâmina de Pedra | +0,58 / +0,55 / +0,60 ms | 41–45 µs | 5 |

O Rhydon com **todos os golpes ao mesmo tempo** passa da meta de 0,6 ms; o kit lança um por vez, então o caso de jogo é
o de cada golpe. A **Lâmina de Pedra fica no limite** (0,55–0,60): são cinco faixas de 400 px com lâminas de até 90 px
de altura, e o quad precisa dessa folga dos dois lados. Já sai cedo fora da faixa e do alcance das lâminas e não sorteia
a rachadura longe do eixo; o que sobra é área de tela. Os anéis (Magnitude, onda de lodo, onda em brasa, aro do Abalo)
saem só com o raio; os setores do Abalo, fora do raio e longe da cunha, antes do ângulo. Na RTX 3050 não foi medido. O
bench não lança investida, salto nem cavar. Nós novos: nenhum. `stress_horde.tscn` não foi rodado (horda não tocada).

### Verificação

- `tools/run_checks.sh gym elite`: 28 verdes, sem refazer em série. O `check_gym_kits` cobre `viridian_gym` (108 golpes
  lançados) e confere que os oito líderes têm lugar, shader, atlas e tabela próprios.
- Capturas olhadas: `giovanni-animacao.png` (21 golpes × 6 quadros, inteira, duas vezes) e `giovanni-tela.png`
  (Magnitude, Tremor Venenoso, Lâmina de Pedra, Abalo com o aro, Terra Arrasada). Refeitos depois de olhar: o chifre, as
  patas, a cabeça de toupeira, o megachifre e a broca (saíam maiores que o Pokémon); o Poder da Terra (colunas de chama
  dourada liam como fogo: viraram pedras e estouros de luz); o aviso do Abalo (manchas pontilhadas: viraram rachaduras
  de fio inteiro, em fiadas desencontradas); a lama (marrom sobre a terra marrom: virou argila cinzenta).
- No salão de verdade (`tools/capture_gym_viridian.gd` com `--out` fora do repositório): a pista verde-água da
  Investida de Chifre lê sobre o granito e o tapete; foi lá que a lama marrom sumiu na terra solta.

### Não verificado e pontos fracos

- Ninguém jogou. A captura dos golpes usa o piso do local **sem a mecânica da arena**; no salão de verdade só foram
  vistos dois quadros (a pista do Rhyhorn e o eco da lama antiga). Golpe por golpe sobre a terra solta acesa pela
  lâmpada, ao lado da poeira do tremor e sob a luz vermelha da fúria, não foi visto. A lama cinzenta e os montes de
  terra clara foram escolhidos pela cor, não conferidos lá.
- `giovanni.png`, `giovanni-sinais.png` e `giovanni-cartao.png` foram gerados e não olhados. As poses do corpo foram
  vistas só de passagem nas tiras. Depois da última mudança do shader (lama, saída cedo da rachadura) as capturas foram
  refeitas e só as tiras do Dugtrio foram olhadas de novo.
- Desenhos mais fracos: **Terraplenar** (as patas leem como blocos ou torres, pouco como patas); **Investida de Chifre**
  (o chifre ficou pequeno: quem lê é a poeira e os sulcos); **Cavar**, o golpe (sem desenho de toupeira: é o próprio
  corpo que sai; as três cabeças só aparecem em fantasma no fim do aviso); **Ataque Triplo** (a cabeça salta em cima do
  jogador e o tapa por 0,3 s); **Pancada** (alvo e estrela genéricos: a cara é o corpo da Nidoqueen caindo);
  **Frenesi** (são quatro faixas com garra na ponta, lê mais como hélice que como fúria; a veia de raiva ajuda);
  **Tremor Venenoso**, as fendas (bolhas pequenas; as caveiras é que leem); **Poder da Terra** (estouros dourados
  lembram a estrela de impacto).
- A Terra Arrasada usa brasa laranja e vermelha, perto do aviso laranja do tremor e da luz de emergência da fúria (é
  justamente o golpe de fúria). O aviso dela segue verde-água.

### Propostas (não aplicadas: mexem em `data/gyms.json`)

- **Ataque Triplo**: os três círculos caem todos em cima do jogador. Um desvio por golpe (ou `lead` na direção do
  movimento) deixaria as três cabeças lado a lado, como o Dugtrio, e a cabeça não taparia o jogador.
- **Ferroada Venenosa**: `r` 9 é pequeno para o ferrão desenhado (40 px de comprimento); `r` 11 aproxima o acerto do
  desenho.
- **Estouro**: `stampede-quake` com `r` 160 e `tele` 0,55 logo depois de duas investidas cobre quase um terço da arena;
  conferir jogando.
- **Lâmina de Pedra**: `n` 4 no lugar de 5 baixa o custo em um quinto e abre mais os corredores entre as fileiras.
