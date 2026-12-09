# Plano: golpes de Terra

- Data: 2026-12-05
- Estado: **concluído em 2026-12-05** (T0 a T6; aprovado com as propostas Q1 a Q3).
- Pedido original (dono): "Planejar Terra", depois do fechamento do Inseto.
- Fonte dos números: `origin/main` do web (`a31cc598`): `js/data/moves/ground.js`, `js/systems/combat-ground.js`,
  `js/data/type-status.js` (Anclado), `js/systems/combat.js` (`dressHit`, `hit`, `mines`, `meteors`, `jetStrike`,
  `melee`, `buff`), `js/entities/enemy.js` (empurrão e lentidão), `js/entities/projectile.js` (osso cravado),
  `docs/ataques-terra-ficha.md`. Dados do port: `data/moves.json` (já batem com os valores finais do web; a ficha de
  desenho tem números antigos em alguns golpes e não vale sobre os dados).

## 1. Resultado visível ao jogador

1. **Ancorado:** acertar com golpe de Terra prende o inimigo no chão: ele anda mais devagar, leva mais dano de Terra
   e é empurrado mais longe. Golpes **sísmicos** valem o dobro nele.
2. **Terreno:** lama, areia e rocha ficam no chão e continuam prendendo quem passa.
3. Os golpes passam a fazer o que o nome promete: Cavar mergulha e sai no meio do grupo, o osso crava no chão, os
   espinhos explodem em cadeia, a broca machuca cada vez mais, as estacas caem em fileira.
4. Os potenciadores **Reforçar** e **Lama Esportiva** ganham a parte de Terra que faltava.
5. Os 13 golpes de Terra ganham animação própria, feita para o Godot, e os inimigos ancorados mostram o estado.

Atende as 70 espécies de tipo Terra da Pokédex do port.

## 2. Fora de escopo

- **Clima:** `Tempestade de Areia` (`sandstorm-ground`) continua fora das cartas; o bônus de areia da Tumba de Areia e
  do Reforçar fica sem efeito (o port não tem clima).
- Os outros 8 tipos provisórios, vantagem de tipo, itens, habilidades e maestria; cooperativo e rede.

## 3. O que foi confirmado

### 3.1 Ancorado (`type-status.js`, `combat.js`, `enemy.js`)

| Regra | Valor no web |
| --- | --- |
| Quem aplica | todo acerto de golpe de Terra (menos potenciador): `root` do golpe, padrão 1 |
| Teto e duração | 6 acúmulos; 4 s, renovados a cada aplicação |
| Imunidade | tipo Terra |
| Lentidão | +6% por acúmulo, somada à lentidão (teto total 85%) |
| Dano de golpe de Terra | × (1 + 0,05 × k × acúmulos); k = 1, ou 2 nos sísmicos (máximo ×1,30 / ×1,60); lido antes de o acerto somar o dele; número marrom acima de ×1,15 |
| Empurrão recebido | × (1 + 0,12 × acúmulos), de qualquer empurrão; chefe não é empurrado |
| Sísmicos (`seismK: 2`) | Magnitude, Cavar, Birra, Sacudida do Tremor, estalo da Clava |
| `root: 2` | Tumba de Areia, Cavar, Birra, Sacudida |

### 3.2 Terreno (primitiva `terrain`)

Círculo parado no chão que a cada 0,5 s (primeiro tique em 0,2 s) prende, e conforme o caso fere e atrasa (máximo 80%,
por 0,8 s) quem está dentro. No máximo **6 por unidade**; as estacas das Mil Flechas contam à parte, no máximo 12. O
mais velho some.

### 3.3 Golpes e evoluções

"Hoje" é o que o port já faz, pela leitura dos scripts.

| Golpe | Regra do web | Hoje no port falta | Evolução (exige) |
| --- | --- | --- | --- |
| Tiro de Lama (`mud-shot`) | 6 gotas em círculo, dano 10, lentidão 40% | Ancorado | ×1,5, +2 gotas; gota que não acerta deixa poça (raio 22, 2,5 s, 25% do dano) (`shots`) |
| Tremor (`bulldoze`) | pulsos de raio 80, dano 8, 0,75 s; **cada 3º é a Sacudida**: raio ×1,5, dano ×2, sísmico, Ancorado 2, empurra 90 | a Sacudida | ×1,5; a Sacudida lança 6 estilhaços (40%, vel. 280, 0,5 s); 2 deles deixam terreno (raio 28, 2,5 s, 20%) (`syn_aura`) |
| Ossomerangue (`bonemerang`) | bumerangue dano 18, alcance 230, empurra 40; **crava 0,8 s** no ponto mais longe como terreno (raio 26, 35%) e volta | o cravar, empurrar | +1 osso, ×1,6; ao arrancar, 3 lascas em leque de 0,9 rad (50%, vel. 320, 0,4 s) (`atk`) |
| Espinhos (`spikes`) | 2 minas dano 20, raio 56, 8 s, **à frente** (110 a 150, em leque); ao explodir deixam terreno (raio 40, 2 s) | à frente, terreno | ×1,8, +2, +20% de raio; **cadeia**: as minas a até 160 explodem 0,12 s depois (+0,04 por elo), máximo 6, com Ancorado 2 (`syn_mine`) |
| Tumba de Areia (`sand-tomb`) | poço raio 70, 2,6 s, puxa 100, dano 9, Ancorado 2; **desaba no fim** (×2,5 de um tique) | o desabamento | ×1,4, +15% de raio; 2º poço 0,8 s depois; o desabamento deixa terreno 3 s (raio ×0,8, 30%) (`syn_vortex`) |
| Magnitude (`magnitude`) | sorteio 4 a 10, linha de estouros, dano 22, sísmico | Ancorado; **lascas** | ×1,5, +2 ondas, linhas laterais (já feitas); onda que atinge ancorado solta lasca (35%, vel. 300), até 6 por linha (`atk`) |
| Cavar (`dig`) | **mergulha** (invulnerável 0,5 s, some 0,32 s) e **sai em 0,3 s no grupo mais denso** (até alcance + 20): área 60, dano 62, sísmico, Ancorado 2; sem grupo, avança na mira até 160 | tudo: hoje é uma investida reta | ×1,6; estoura também na entrada (60%) e solta 6 rochas (35%, vel. 240, 0,4 s) (`syn_dash`) |
| Bomba de Lama (`mud-bomb`) | estoura no acerto ou no fim (raio 48; quem foi atingido não leva de novo e os outros levam 75%, ou 100% sem acerto) e deixa **poça** (raio ×0,85, 2,5 s, 20%, lentidão 35%) | estouro e poça | ×1,6; poça ×1,28 por 4 s; 4 grumos (35%, vel. 240, 0,3 s) (`atk`) |
| Campo de Areia (`sand-field`) | **zona** raio 96 no grupo mais denso (até 300), 5 s, dano 6 a cada 0,4 s, lentidão 25%, sem puxar | a zona (hoje é um redemoinho que puxa) | ×1,5; 2ª zona (raio ×0,8) que segue o jogador; ao expirar desabam (×2) (`area`) |
| Clava de Osso (`bone-club`) | corpo a corpo raio 78, arco 1,5, dano 36, empurra 280; **estalo na ponta** (raio 36, 60%, sísmico, empurra 60%) | o estalo, empurrar | ×1,7; golpe duplo (0,2 s) e, no 2º, 3 pedras (40%, vel. 300, 0,35 s) (`atk`) |
| Birra (`stomping-tantrum`) | zona com aviso, dano 38, raio 70, atordoa 0,5 s, 3ª pisada ×1,6 (já feito) | Ancorado 2 e sísmico | ×1,5, 2ª onda maior (já feita), atordoa mais (`syn_grit`) |
| Mil Flechas (`thousand-arrows`) | 5 estacas **em fila** na mira (60 a 260), a cada 0,07 s, queda 0,6 s, dano 38, raio 26, atordoa 0,4 s (chefe 35%) | a fila (hoje caem como meteoros) | ×1,5; 2 fileiras (±26, 0,18 s depois); as estacas ficam 1,5 s prendendo (`syn_meteor`) |
| Corrida Perfurante (`drill-run`) | jato 0,9 s, raio 110, largura 22, dano 3; **só o 1º da linha**; o dano no mesmo alvo sobe 12% por tique (até ×2,2) | a regra do alvo e a subida | ×1,5; atravessa 2; no fim, estouro em cada um (raio 40, ×2,5, Ancorado 3) (`atk`) |

Correção do mapa de ataques: Espinhos e Corrida Perfurante constavam com a evolução "ok", mas a cadeia, a
perfuração e o estouro final não funcionam no port (a busca por texto se enganou). São **12 evoluções incompletas**,
não 10; a Birra é a única quase pronta.

### 3.4 Potenciadores (`combat-ground.js`)

| Potenciador | Parte de Terra que falta |
| --- | --- |
| Reforçar (`shore-up`) | regeneração +4% por inimigo ancorado a até 140, máximo 6, lido a cada 1 s |
| Lama Esportiva (`mud-sport`) | +0,25 de Ancorado por acúmulo em cada acerto de Terra (as frações se somam) |

## 4. Desenho técnico (regras do CLAUDE.md)

- **Ancorado:** mais um estado de tipo, no mesmo molde do Encharcado: arrays tipados na horda, o mesmo nos nós, perfil
  do golpe no `Combat`, dano sísmico aplicado em `Combat.strike`.
- **Terreno:** um tipo novo no `AreaSystem`, em arrays de capacidade fixa, com o limite de 6 e de 12 por unidade.
- **Formas:** extensões do que existe (`ShotSystem` para gota que falha, estouro, osso cravado e estilhaços;
  `AreaSystem` para Sacudida, cadeia, desabamento, zona, Cavar, fileira e broca). A memória de alvos da broca usa
  vetor fixo. Sorteios saem do `Rng` com seed.
- **Números:** em `data/balance.json`, com `_src`.
- **Código:** o `area_system.gd` já passa de 4800 linhas; a lógica nova de Terra vai para um arquivo próprio quando
  não precisar dos arrays internos dele.
- **Visual (regra do dono):** tudo para **subagente Opus 5.5, esforço médio**, depois da lógica pronta. Terreno e
  indicador de Ancorado desenhados em lote.

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; medição antes (estresse com os golpes de Terra, 4 seeds, e referência) | números no registro |
| T1 | Ancorado | estado, lentidão, dano sísmico, empurrão, imunidade, nós e chefes; Birra; Reforçar e Lama Esportiva | check com os números de 3.1 e 3.4; medição |
| T2 | Terreno e projéteis | primitiva de terreno; Tiro de Lama, Bomba de Lama, Ossomerangue, Clava de Osso | check por golpe e evolução |
| T3 | Chão e linha | Sacudida do Tremor, Espinhos com cadeia, lascas da Magnitude, Corrida Perfurante | check por golpe e evolução |
| T4 | Areia, mergulho e estacas | Tumba de Areia, Campo de Areia, Cavar, Mil Flechas | check por golpe e evolução; medição |
| T5 | Visual | **subagente:** 13 golpes, evoluções, terrenos e Ancorado | folha de capturas; medição |
| T6 | Fechamento | suíte, desempenho, bot (várias seeds), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 6. Critérios de aceite

1. O Ancorado bate com a tabela 3.1, conferido em check.
2. O terreno bate com 3.2, e os 13 golpes e evoluções com 3.3, conferidos em check.
3. Reforçar e Lama Esportiva têm o efeito de 3.4 no jogador e nos companheiros que os usam.
4. Os 13 golpes, os terrenos e o Ancorado têm visual próprio, em capturas.
5. Estado novo em arrays tipados, sem alocar no laço; mortes iguais entre execuções.
6. Sem regressão: sem golpe de Terra, mesmas mortes no estresse e custo equivalente; 60 FPS de média, também com os 13
   golpes lançando.
7. Suíte passando e `save.json` intacto.

## 7. Perguntas abertas (com a minha proposta)

- **Q1 — Empurrão em Terra?** Proposta: sim, como no web (Ossomerangue 40, Clava 280, Sacudida 90, mais os +12% por
  acúmulo de Ancorado em qualquer empurrão). Risco: a Clava joga os inimigos bem mais longe que a Picada, e nos
  Voadores o empurrão reduziu os abates do estresse em parte das seeds.
- **Q2 — Reforçar e Lama Esportiva nesta fatia?** Proposta: sim, são pequenos e dependem só do Ancorado. A Tempestade
  de Areia continua fora até existir clima.
- **Q3 — Uma fatia só?** É maior que a do Inseto (13 golpes e 12 evoluções incompletas). Proposta: uma fatia só, em
  sete passos; cada passo já deixa golpes jogáveis. A alternativa é fechar T0 a T3 como primeira fatia, com visual
  próprio, e o resto depois.

## 8. Riscos

1. **Força:** lentidão até 36% a mais e dano até ×1,60 em quase todo golpe; o bot mede o efeito.
2. **Desempenho:** terrenos e estilhaços criam mais acertos; os limites de 3.2 e dos projéteis seguram, medir no T4.
3. **Cavar move o Pokémon sozinho** para o meio do grupo. É o desenho do web, mas muda a sensação de controle; vale
   você jogar antes do fechamento.
4. **Companheiros** usam Cavar e potenciadores por caminhos próprios no port; conferir em check.
5. **Outra sessão** trabalha em arquivos próprios (lendários); as medições de antes e depois precisam isolar os dela.

## 9. Registro

- **Plano (2026-12-05):** leitura do web e do port. Nada implementado.
- **T0 — Base (2026-12-05):** dono aprovou ("Aprovar e começar"). Cópia do projeto de antes da fatia no scratchpad
  (`base_terra`). Suíte de 126 checks sem falhas; `save.json` igual. Medição base (`stress_horde`, 1000 inimigos,
  `--aim=auto`, `--fixed-fps 60`, sem vsync, 2 rodadas, zero `SCRIPT ERROR`, abates iguais entre rodadas; Terra =
  `--dex=105` (Marowak) com os 13 golpes):

| Caso | Média (ms) | p99 (ms) | Nós | Abates | Nível |
| --- | --- | --- | --- | --- | --- |
| referência | 10,52 / 10,21 | 19,73 / 19,36 | 1344 | 8245 | 29 |
| referência, `--cast=1` | 10,83 / 10,90 | 23,81 / 23,53 | 1312 | 7844 | 103 |
| Terra, seed 1 | 11,01 / 11,05 | 19,94 / 19,87 | 1404 | 5657 | 25 |
| Terra, seed 2 | 10,80 / 11,03 | 20,71 / 20,72 | 1441 | 6822 | 27 |
| Terra, seed 3 | 10,74 / 10,89 | 20,53 / 20,73 | 1410 | 6240 | 25 |
| Terra, seed 4 | 11,28 / 11,97 | 20,97 / 22,62 | 1519 | 7570 | 28 |
| Terra, `--evo=1` | 10,53 / 10,41 | 18,91 / 18,51 | 1835 | 3441 | 9 |
| Terra, `--cast=1` | 13,86 / 13,10 | 26,19 / 25,87 | 1701 | 9922 | 114 |

  Nenhuma regra mudou no T0.
- **T1 — Ancorado (2026-12-05):** dono pediu ("Seguir com T1"). Novo estado na horda e nos nós (`rooted`), imunidade
  do tipo Terra, lentidão, dano de Terra e sísmico em `Combat.strike`, empurrão em Terra (Q1) e ×(1 + 0,12 × acúmulos)
  em qualquer empurrão (com o valor de antes do acerto, como no web), números em `data/balance.json` (`status.root_*`).
  Lama Esportiva e Reforçar ligados (`Buffs` guarda; quem conta os ancorados é `Combat.read_anchor`). A Birra já sai
  com Ancorado 2 e sísmico pelos dados.
  - Desvio: as frações da Lama Esportiva dos companheiros somam num acumulador comum aos dois (no web é por jogador).
  - Fica para o T5 (visual): indicador do Ancorado no inimigo e número de dano marrom acima de ×1,15.
  - Check novo `tools/check_root_t1.gd`. A primeira suíte pegou um erro meu (o `Buffs` passou a citar autoloads e 4
    checks antigos não compilavam); corrigido. Suíte final de 127 checks sem falhas; `save.json` igual.
  - Medição (mesmos casos do T0, 2 rodadas, zero `SCRIPT ERROR`, abates iguais entre rodadas):

| Caso | Média (ms) | p99 (ms) | Nós | Abates (T0 → T1) |
| --- | --- | --- | --- | --- |
| referência | 10,34 / 10,36 | 19,07 / 19,11 | 1344 | 8245 → 8245 |
| referência, `--cast=1` | 11,02 / 11,01 | 23,86 / 23,83 | 1312 | 7844 → 7844 |
| Terra, seed 1 | 10,72 / 10,61 | 20,01 / 19,80 | 1271 | 5657 → 5008 |
| Terra, seed 2 | 10,76 / 10,50 | 20,62 / 19,85 | 1395 | 6822 → 6654 |
| Terra, seed 3 | 10,94 / 10,84 | 21,16 / 20,82 | 1968 | 6240 → 6230 |
| Terra, seed 4 | 11,47 / 11,54 | 19,69 / 19,36 | 1772 | 7570 → 9970 |
| Terra, `--evo=1` | 10,96 / 10,72 | 19,09 / 18,82 | 1897 | 3441 → 3057 |
| Terra, `--cast=1` | 12,77 / 12,43 | 24,36 / 24,79 | 1693 | 9922 → 8967 |

    Sem Terra, mortes iguais. O custo não subiu. Com Terra os abates variam para os dois lados; no estresse o jogador
    fica parado, então inimigos mais lentos também chegam menos. O bot do T6 mede o equilíbrio.
- **T2 — Terreno e projéteis (2026-12-05):** dono pediu ("Seguir com T2"). Novo `scripts/ground_terrain.gd`
  (`Combat.terrain`, arrays fixos, 6 terrenos e 12 estacas por lado, o mais velho sai); `Combat.strike` ganhou o
  Ancorado próprio do terreno. No `ShotSystem`: poça da gota que erra (Tiro de Lama evoluído), estouro, poça e grumos
  (Bomba de Lama), osso cravado e lascas (Ossomerangue). No `AreaSystem`: estalo sísmico na ponta e pedras (Clava de
  Osso). Números em `data/balance.json` `ground`.
  - Desvios: os dois companheiros dividem o limite de terrenos (no web, um por unidade); a Bomba de Lama que bate em
    parede some sem estourar, como a Bomba de Sementes do port.
  - O terreno ainda não tem desenho (T5).
  - Check novo `tools/check_root_t2.gd`. Suíte de 128 checks sem falhas; `save.json` igual.
  - Medição (mesmos casos, 2 rodadas, zero `SCRIPT ERROR`, abates iguais entre rodadas):

| Caso | Média (ms) | p99 (ms) | Nós | Abates (T1 → T2) |
| --- | --- | --- | --- | --- |
| referência | 10,20 / 10,29 | 18,41 / 19,26 | 1344 | 8245 → 8245 |
| referência, `--cast=1` | 11,05 / 10,95 | 24,05 / 23,49 | 1312 | 7844 → 7844 |
| Terra, seed 1 | 10,83 / 10,99 | 19,83 / 21,19 | 1397 | 5008 → 5567 |
| Terra, seed 2 | 11,30 / 11,21 | 21,04 / 21,11 | 1682 | 6654 → 8439 |
| Terra, seed 3 | 11,09 / 11,02 | 20,74 / 20,00 | 1546 | 6230 → 7555 |
| Terra, seed 4 | 10,79 / 10,81 | 20,45 / 20,90 | 1327 | 9970 → 5505 |
| Terra, `--evo=1` | 10,79 / 10,88 | 20,11 / 20,24 | 1637 | 3057 → 4088 |
| Terra, `--cast=1` | 13,22 / 13,21 | 26,31 / 26,51 | 1836 | 8967 → 10870 |

    Sem Terra, mortes iguais. Com Terra o custo subiu menos de 1 ms de média no pior caso (`--cast=1`); os abates
    sobem na maioria dos casos e a seed 4 cai (mesma variação grande entre seeds das fatias anteriores).
- **T3 — Chão e linha (2026-12-05):** dono pediu ("Seguir com T3"). Sacudida do Tremor (e estilhaços que deixam
  terreno), Espinhos à frente com chão rachado e cadeia, lascas da Magnitude, Corrida Perfurante (só o primeiro da
  linha, dano crescente, atravessa 2 e estoura no fim). Números em `data/balance.json` `ground`.
  - Desvio: a broca lembra no máximo 8 alvos por unidade (no web não há limite).
  - Check novo `tools/check_root_t3.gd`. Suíte de 129 checks sem falhas; `save.json` igual.
  - Medição (mesmos casos, 2 rodadas, zero `SCRIPT ERROR`, abates iguais entre rodadas):

| Caso | Média (ms) | p99 (ms) | Nós | Abates (T2 → T3) |
| --- | --- | --- | --- | --- |
| referência | 10,68 / 11,31 | 21,92 / 22,77 | 1344 | 8245 → 8245 |
| referência, `--cast=1` | 12,43 / 11,73 | 25,80 / 25,31 | 1312 | 7844 → 7844 |
| Terra, seed 1 | 11,52 / 11,93 | 21,25 / 21,61 | 1505 | 5567 → 7516 |
| Terra, seed 2 | 11,60 / 11,85 | 20,93 / 22,30 | 1528 | 8439 → 5187 |
| Terra, seed 3 | 10,89 / 11,09 | 20,45 / 21,08 | 1223 | 7555 → 3768 |
| Terra, seed 4 | 11,13 / 11,07 | 21,06 / 22,23 | 1584 | 5505 → 6375 |
| Terra, `--evo=1` | 12,11 / 11,76 | 20,59 / 19,72 | 1419 | 4088 → 5754 |
| Terra, `--cast=1` | 13,21 / 13,54 | 22,04 / 22,45 | 1574 | 10870 → 5433 |

    - As médias da referência saíram mais altas que no T2; repetidas lado a lado com a cópia de antes da fatia, ficam
      iguais (referência 10,81 e 11,39 antes, 11,68 e 11,27 agora; `--cast=1` 11,62 e 11,67 antes, 11,68 e 11,74
      agora): era a máquina.
    - Com todos os golpes lançando, os abates caíram pela metade. Desligando uma regra nova por vez numa cópia: sem a
      regra da broca 7084, sem os Espinhos à frente 7342, sem a Sacudida 7993 (com as três, 5433). São as três regras
      do web: a broca deixa de acertar a linha inteira, os Espinhos saem do pé do Pokémon e a Sacudida afasta os
      inimigos de quem está parado. O T2 tinha as três na forma simples do port, mais forte. O bot do T6 mede o
      equilíbrio.
- **T4 — Areia, mergulho e estacas (2026-12-05):** dono pediu ("Seguir com T4"). Tumba de Areia (desabamento, 2º poço,
  terreno do desabamento), Campo de Areia (zona no grupo mais denso, 2ª zona que segue o jogador, desabamento),
  Cavar (mergulho invulnerável, saída no grupo mais denso ou à frente, estalo de entrada e rochas), Mil Flechas (fila
  na mira, 2 filas, estacas cravadas). O terreno ganhou `collapse` e seguir um nó. O jogador ganhou `hide_t` (tempo
  sob a terra) para o desenho do T5 esconder o corpo.
  - Desvio: o Cavar usa só um ponto livre do mapa para sair (o web testa também o raio do corpo).
  - Check novo `tools/check_root_t4.gd`. Suíte de 130 checks sem falhas; `save.json` igual.
  - Medição (mesmos casos, 2 rodadas, zero `SCRIPT ERROR`, abates iguais entre rodadas). A máquina estava mais lenta:
    a referência, que não usa nada disto, subiu de 10,2 para 11,3 a 11,5 ms.

| Caso | Média (ms) | p99 (ms) | Nós | Abates (T3 → T4) |
| --- | --- | --- | --- | --- |
| referência | 11,52 / 11,28 | 22,80 / 21,00 | 1344 | 8245 → 8245 |
| referência, `--cast=1` | 11,99 / 11,99 | 26,55 / 26,68 | 1312 | 7844 → 7844 |
| Terra, seed 1 | 11,98 / 11,83 | 20,62 / 20,65 | 1385 | 7516 → 5350 |
| Terra, seed 2 | 11,83 / 11,76 | 21,60 / 21,90 | 1411 | 5187 → 5905 |
| Terra, seed 3 | 11,60 / 11,87 | 22,92 / 24,16 | 2042 | 3768 → 3303 |
| Terra, seed 4 | 12,00 / 11,57 | 23,48 / 21,83 | 1404 | 6375 → 6676 |
| Terra, `--evo=1` | 12,43 / 12,36 | 21,71 / 21,97 | 1476 | 5754 → 5818 |
| Terra, `--cast=1` | 14,02 / 14,03 | 29,31 / 27,25 | 1413 | 5433 → 6811 |

    Sem Terra, mortes iguais. Com todos os golpes lançando, a média fica 2 ms acima da referência na mesma rodada
    (T0: 3 ms), abaixo dos 16,7 ms de 60 FPS.
- **T5 — Visual (2026-12-05, subagente Opus 5.5, esforço médio):** novos `shaders/fx_earth.gdshader`,
  `shaders/earth_common.gdshaderinc` e `scripts/terrain_fx.gd` (todos os terrenos num único MultiMesh: lama, rocha,
  areia e estacas, com o desabamento); 14 efeitos novos e 4 camadas no `fire_fx.gd`; looks 35 a 43 no
  `shot_blob.gdshader` e no `shot_system.gd`; o `area_system.gd` desenha as formas de Terra nas medidas do acerto
  (a Birra manteve o desenho que tinha e ganhou poeira); indicador do Ancorado na horda e nos nós (entre Cegueira e
  Encharcado, com raízes a partir de 3 acúmulos); número de dano marrom acima de ×1,15 (`Combat.root_hit_now`);
  corpo e sombra do jogador somem enquanto `hide_t` > 0 (Cavar); pedrinhas e respingo de lama nos potenciadores.
  Capturas: [golpes-terra-capturas.png](golpes-terra-capturas.png).
  - Conferência minha: diff contra a cópia de antes do visual (arquivos de lógica só com ganchos de desenho; a conta do
    dano em `Combat.strike` é a mesma), suíte de 131 checks sem falhas (rodada depois da entrega), `save.json` igual.
  - Medição (mesmos casos, 2 rodadas, zero `SCRIPT ERROR`): abates idênticos aos do T4 em todos os casos.

| Caso | Média (ms) | p99 (ms) | Nós | Abates (T4 = T5) |
| --- | --- | --- | --- | --- |
| referência | 10,68 / 10,78 | 19,12 / 19,65 | 1348 | 8245 |
| referência, `--cast=1` | 11,27 / 11,13 | 24,45 / 24,16 | 1316 | 7844 |
| Terra, seed 1 | 11,07 / 11,00 | 19,70 / 19,57 | 1393 | 5350 |
| Terra, seed 2 | 10,60 / 10,67 | 19,64 / 20,68 | 1419 | 5905 |
| Terra, seed 3 | 10,49 / 10,52 | 20,79 / 21,03 | 2050 | 3303 |
| Terra, seed 4 | 11,09 / 11,74 | 20,71 / 21,39 | 1412 | 6676 |
| Terra, `--evo=1` | 11,36 / 10,95 | 20,58 / 19,60 | 1484 | 5818 |
| Terra, `--cast=1` | 13,15 / 12,54 | 24,72 / 24,03 | 1421 | 6811 |

    Contra a cópia de antes, o subagente mediu no máximo +0,5 ms de média (nós +4 a +8 pelas camadas novas).
  - Pontos fracos (do subagente e meus): a broca e as gotas do Tiro de Lama ficam pequenas; a nuvem do desabamento
    parece algodão; o rastro da Clava é pontilhado; o montinho do Cavar é simples. Não verificado em captura:
    halos de Reforçar e Lama Esportiva, Ancorado em chefe (nó) e Cavar de companheiro (que não tem `hide_t`).
    Não visto numa partida jogada.

- **T6 (fechamento, 2026-12-05):**
  - Suíte: 131 checks, 0 falhas; `save.json` igual ao de antes.
  - Desempenho (estresse determinístico, 2 rodadas, `--fixed-fps 60 --disable-vsync`; antes = cópia `base_terra`, do T0):
    sem golpes de Terra (`ref`) 10,3–11,4 ms antes e 10,9–11,0 agora; com `--cast=1` (`ref_cast`) 11,2–11,3 e 11,4–11,6;
    13 golpes de Terra (`terra_s1..s4`, `terra_evo`) 10,7–11,7 ms agora, contra 11,2–12,2 no antes (que tinha a versão
    simples dos golpes); 13 golpes lançando sem parar (`terra_cast`) 12,8–13,2 contra 13,8–13,9. Nenhuma média passa de
    13,2 ms nem fica pior que antes fora do ruído; abates de `ref` e `ref_cast` idênticos (8245 e 7844).
    Os abates de Terra mudaram (por exemplo `terra_s1` 5657 → 5350) porque agora valem as regras do web (Ancorado,
    terreno, queda de dano), não porque algo foi perdido.
  - Bot (modo fácil, 900 s, sementes 1 a 4, antes = `base_terra`): controle Charmander **idêntico** nas 4 sementes
    (182, 92, 168, 119 abates), então a diferença vem só dos golpes de Terra. Soma de abates antes → depois: Marowak
    (105) 935 → 870; Sandslash (28) 859 → 870; Sandshrew (27) 840 → 682; Diglett (50) 420 → 355. Todos morrem entre 1 e
    10 minutos nos dois casos; a variação entre sementes é maior que a média (Sandshrew semente 3: 513 → 76). Sem erros
    de script. Conclusão: o Terra não ficou mais forte; ficou igual ou um pouco mais fraco com a versão fiel ao web. Não
    mexi no equilíbrio, porque os números são os do web; se o dono quiser, é decisão de outra fatia.
  - Documentos: `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` atualizados (Terra 13 de 13 com visual e evolução;
    totais: 95 com visual próprio, 53 provisórios, 115 evoluções funcionando, 29 incompletas). O mapa antigo dava as
    evoluções de Espinhos e Corrida Perfurante como "ok" sem ler o campo; agora as 13 estão implementadas.
  - Limites que ficam: terreno e Cavar de companheiros dividem o limite entre eles; companheiro não esconde o corpo ao
    cavar; Tempestade de Areia (clima) fora; pontos fracos visuais do T5; não visto numa partida jogada.
