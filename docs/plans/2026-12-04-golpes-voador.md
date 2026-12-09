# Plano: golpes Voadores

- Data: 2026-12-04
- Estado: **aprovado em 2026-12-04, com as propostas Q1 a Q3; concluído em 2026-12-05 (T0 a T6)**.
- Pedido original (dono): depois do mapa dos ataques sem animação (`docs/ataques-sem-animacao.md`), "Planejar Voador".
- Fonte dos números: `origin/main` do web (`a31cc598`): `js/data/moves/flying.js`, `js/systems/combat-flying.js`,
  `js/systems/combat.js` (`meleeStrike`, `shove`, `orbit`, `vortex`, `isCrit`, `hit`, `cancelFoe`),
  `js/data/type-status.js` (`blind`), `js/entities/enemy.js` (`shoot`, `cancelAttack`),
  `docs/ataques/voador-fichas.md` (intenção de cada golpe).

## 1. Resultado visível ao jogador

1. Os 8 golpes Voadores se comportam como no web: o Tornado respira, o Remoinho apaga tiros, o Furacão lança os
   inimigos para o alto, o Pássaro Bravo carrega, executa e cobra vida.
2. As 8 evoluções ganham a regra própria (penas, muro de vento, segunda investida, corte em X, lâmina que se divide…).
3. **Cegueira:** inimigo atingido por golpe Voador passa a errar a pontaria.
4. **Golpe crítico** passa a existir: dano ×1,5 com número destacado, vindo de golpes, da melhoria de acampamento
   "Golpe Crítico" e da trait de companheiro "Vínculo Crítico".
5. Os 8 golpes ganham animação própria, feita para o Godot (sem copiar o desenho do web).

## 2. Fora de escopo

Os outros 10 tipos provisórios; potenciadores (Vento de Cauda e Pousar já funcionam); fontes de crítico que o port não
tem (habilidades, itens, maestria); vantagem de tipo; cooperativo e rede.

## 3. O que foi confirmado

### 3.1 Cegueira (`blind`)

- Todo golpe Voador (menos potenciador) aplica 1 acúmulo por acerto. Máximo 6, dura 4 s.
- Inimigo do tipo Voador recebe metade (arredondada para cima).
- **Só afeta tiros** (`enemy.shoot`): cada tiro desvia ± `0,15 × acúmulos` rad; com 8% de chance, mais 0,4 rad.
- No port, quem atira assim são as personalidades "atirador" e "leque" da horda (`EnemyShots`). Chefes, raios e zonas
  com aviso não mudam (igual ao web).

### 3.2 Crítico (`combat.js`)

- Chance = `critChance` do jogador + `crit` do golpe (+ `critVsPoison` se o alvo está envenenado). Dano × 1,5.
- Fontes que passam a valer no port: melhoria de acampamento "Golpe Crítico" (+3% por nível, máx. 10, base 110,
  cresce 1,45; hoje fora da lista oferecida), trait "Vínculo Crítico" (5% / 10%, hoje `ready: false`), e o campo
  `crit` / `critVsPoison` de Hidrocorte, Corte Venenoso, Cortador de Ar e Fenda Espacial, e as melhorias de nível que
  somam crítico.
- Dano contínuo (queimadura, veneno, dreno) não critica.

### 3.3 Golpes e evoluções

| Golpe | Base (web) | No port hoje falta | Evolução (regra própria) |
| --- | --- | --- | --- |
| Rajada (`gust`, órbita) | 3 redemoinhos, raio 72, vel. 2,8, dano 16, recarga 0,26; raio pulsa ±35% em ciclo de 1,2 s; empurra 40 | pulsar, empurrar | `fling`: a cada 1,5 s um redemoinho sai teleguiado (vel. 320, vida 1 s, alvo até 300) e o lugar se refaz 1,5 s depois |
| Ataque de Asa (`wing-attack`) | 2 batidas a 0,12 s, desvio ±0,45 rad, raio 73, arco 2,38, dano 8, empurra 70 | empurrar | `feathers` 3 por batida: leque 0,5 rad, vel. 300, vida 0,45 s, 40% do dano, atravessam 1 |
| Ás dos Ares (`aerial-ace`) | investida 120, largura 40, dano 20; 1º inimigo cruzado leva crítico; invulnerável 0,3 s | crítico certo, invulnerabilidade, empurrar (60) | `redash`: 0,12 s depois, nova investida no mais próximo (se houver no alcance) |
| Remoinho (`whirlwind`) | empurrão 360 em raio 96, dano 17; apaga tiros inimigos comuns no raio | apagar tiros | `windWall` 2,5 s: anel (raio máx(48; 0,55 R), faixa 14) segue o jogador, apaga tiros e afasta a 300 px/s (chefe 25%); um por jogador |
| Corte Aéreo (`air-slash`) | 2 lâminas teleguiadas, dano 9; 15% de cancelar o golpe do inimigo (não chefe) | cancelar | `crossCut`: 2 lâminas no mesmo alvo em < 0,3 s → corte em X, raio 44, 60% do dano nos outros |
| Furacão (`hurricane`) | vórtice raio 80, 2,8 s, puxa 160, dano 10; no fim atordoa 0,5 s os de dentro (não chefe) | lançar no fim | `drift` 70 px/s atrás do inimigo mais próximo (até 260), sem atravessar parede |
| Cortador de Ar (`air-cutter`) | leque de 4 lâminas, arco 0,8, vel. 380, vida 0,45, atravessa 1, 15% de crítico | crítico | `critSplit`: lâmina que critica se parte em 2 (±0,3 rad), uma geração só |
| Pássaro Bravo (`brave-bird`) | parado 0,35 s, investida 230 × 48, dano 65, empurra 120; executa comum com ≤ 20% da vida; recuo de 3% da vida máx. (nunca abaixo de 1) | preparo, execução, recuo, empurrar | `killReset`: se matar alguém, a recarga restante cai pela metade |

Execução e cancelamento nunca valem para chefe, lendário, elite, campeão ou capturável.

## 4. Desenho técnico (regras do CLAUDE.md)

- **Crítico:** num ponto só, em `Combat.strike` (perfil do golpe guarda `crit` e `critVsPoison`). Sorteio com
  `Rng.combat`, e **só quando a chance é maior que zero**, para não mudar as sequências de quem não tem crítico. Os
  acertos de golpe que hoje chamam `Combat.hurt` direto (nós do Fogo) passam pelo mesmo ponto. `strike` informa se
  criticou (necessário para o Cortador de Ar e o Ás dos Ares).
- **Cegueira:** `blind` e `blind_left` em arrays tipados na `HordeSystem`, marca de tipo Voador nos flags; o desvio é
  calculado só no instante do tiro. Entra no indicador de estado único, com a prioridade do web.
- **Empurrão:** mesmo deslocamento instantâneo já usado no Remoinho/`shove`, só nos golpes Voadores (Q2).
- **Muro de vento e apagar tiros:** `EnemyShots` ganha uma remoção por círculo (swap-remove, sem alocar); o muro é uma
  entrada do `AreaSystem`.
- **Redemoinhos soltos, penas e lâminas partidas:** tiros do `ShotSystem`, sem nó por entidade.
- **Números** em `data/balance.json`, com `_src`.
- **Visual (regra do dono):** todo o visual vai para **subagente Opus 5.5, esforço médio**, depois da lógica pronta.

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | medição antes (estresse com golpes Voadores e referência); **visual (subagente):** tirar o círculo provisório da carga do Hiper-raio (Q3) | números no registro; captura |
| T1 | Golpe crítico | sistema, melhoria de acampamento e trait ligadas; **visual (subagente):** número de crítico | check: chance e ×1,5, melhoria e trait somando, `critVsPoison`, sem crítico em dano contínuo |
| T2 | Cegueira e empurrão | estado na horda, desvio dos tiros, metade em Voadores; empurrão dos golpes Voadores | check com os números do 3.1; medição |
| T3 | Os 8 golpes | regras base da tabela 3.3 | check por golpe |
| T4 | As 8 evoluções | regras próprias da tabela 3.3 | check por golpe evoluído; medição |
| T5 | Visual | **subagente:** os 8 golpes, as 8 evoluções e o indicador de Cegueira, com cara de vento (distorção, penas, fiapos, funil, aura azul no Pássaro Bravo) | folha de capturas; medição |
| T6 | Fechamento | suíte, desempenho, bot, `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 6. Critérios de aceite

1. Os 8 golpes e as 8 evoluções batem com a tabela 3.3, conferidos em check.
2. Cegueira e crítico batem com 3.1 e 3.2; a melhoria "Golpe Crítico" aparece no acampamento e tem efeito.
3. Os 8 golpes têm visual próprio, em capturas.
4. Estado novo em arrays tipados, sem alocar no laço; toda aleatoriedade com seed; mortes iguais entre execuções.
5. Sem regressão: quem não tem golpe Voador nem crítico mantém as mesmas mortes no estresse e custo equivalente;
   60 FPS de média na meta do CLAUDE.md.
6. Suíte passando e `save.json` intacto.

## 7. Perguntas abertas (com a minha proposta)

- **Q1 — Crítico completo?** Proposta: sim, com a melhoria de acampamento e a trait. Três golpes Voadores dependem
  dele e fecha a maior falta apontada no mapa. Muda o balanço: surge uma melhoria comprável e a trait passa a sair.
- **Q2 — Empurrão só nos Voadores?** Proposta: sim. É parte da identidade do tipo; os golpes de tiro e de Normal de
  outros tipos continuam sem empurrar até uma fatia própria.
- **Q3 — Sobra do Hiper-raio** (círculo provisório na carga, visto no código): incluir no T0? Proposta: sim.

## 8. Riscos

1. **Cegueira só ajuda contra quem atira:** pouco visível no começo da run. É fiel ao web.
2. **Crítico mexe em todos os golpes** (um sorteio a mais no acerto quando há chance): medir no T1.
3. **Investidas movem o jogador** duas vezes (Ás dos Ares evoluído) e o Pássaro Bravo custa vida: é o desenho do web.
4. **p99 do estresse já passa de 16,7 ms** antes desta fatia; a comparação será relativa à base do T0.

## 9. Registro

- **Plano (2026-12-04):** leitura do web e do port. Nada implementado.
- **T0 — Base (2026-12-04):** dono aprovou ("Aprovar e começar"). Cópia do projeto de antes da fatia no scratchpad
  (`base_voador`), para comparar. Visual pelo subagente Opus 5.5 (médio): o círculo provisório saiu da carga do
  Hiper-raio (`area_system.gd`, condição do `CHARGE`); folha antes/depois conferida. Suíte de 116 checks sem falhas;
  `save.json` igual. Medição base (`stress_horde`, 1000 inimigos, `--aim=auto`, `--fixed-fps 60`, sem vsync, 2 rodadas,
  zero `SCRIPT ERROR`, abates iguais entre rodadas; Voadores = `--dex=6` com os 8 golpes):

| Caso | Média (ms) | p99 (ms) | Nós | Abates | Nível |
| --- | --- | --- | --- | --- | --- |
| referência | 10,91 / 11,29 | 21,11 / 21,81 | 1332 | 8245 | 29 |
| referência, `--cast=1` | 11,92 / 11,19 | 26,50 / 24,39 | 1300 | 7844 | 103 |
| Voadores | 10,55 / 11,05 | 17,75 / 19,95 | 1453 | 5346 | 23 |
| Voadores, `--evo=1` | 10,20 / 10,24 | 16,36 / 15,23 | 863 | 1124 | 12 |
| Voadores, `--cast=1` | 12,44 / 12,35 | 22,60 / 22,84 | 1291 | 4453 | 84 |

  Hoje os Voadores evoluídos matam bem menos que os não evoluídos (1124 contra 5346); a causa não foi investigada, e o
  número serve de comparação para o T4. **Não verificado:** o Hiper-raio numa partida normal. O caminho do Godot em
  `/tmp` sumiu com o reinício da máquina e foi recriado.
- **T1 — Golpe crítico (2026-12-04):** `Combat.strike` sorteia o crítico (`crit` do golpe, `critVsPoison` contra
  envenenados, mais `crit_chance` do jogador) e devolve se criticou; `Combat.crit_hurt` faz o mesmo nos nós do Fogo;
  só sorteia com chance > 0; ×1,5 em `balance.json` `crit`. `crit_chance` = melhoria "Golpe Crítico" (agora na lista
  do acampamento) + trait "Vínculo Crítico" (`ready: true`). Golpe de companheiro não usa a chance do jogador
  (`Combat.by_ally` nas áreas próprias e no bit `FLAG_ALLY` dos tiros), como no web. O Veneno X que voa leva o crítico
  do golpe. Visual pelo subagente Opus 5.5 (médio): número laranja maior com pop e estrela, tenda de pesquisa com 10
  fichas (aba Pokémon em 2 × 5), ícone próprio, linha "Crítico" na aba Status e na comparação de companheiros; quatro
  checks de melhorias atualizados para 10 fichas. Folha de capturas conferida.
  **Limites:** os efeitos de companheiro que o sistema do mundo guarda (névoa) usam a chance do jogador; golpe igual
  no jogador e no companheiro divide o perfil (vale o do último lançamento).
  Verificação: `tools/check_crit_t1.gd` (CRIT_T1_OK); suíte de 117 checks sem falhas; `save.json` igual.
  Medição (mesmos casos do T0, 2 rodadas, zero `SCRIPT ERROR`; `--crit=` novo no `stress_horde`):

| Caso | Média (ms) | p99 (ms) | Abates (T0 → T1) |
| --- | --- | --- | --- |
| referência | 10,13 / 10,15 | 19,12 / 18,88 | 8245 → 8245 |
| referência, `--cast=1` | 10,47 / 10,49 | 22,37 / 22,89 | 7844 → 7844 |
| referência, `--crit=0.3` | 10,26 / 10,25 | 18,29 / 18,17 | 8631 (novo) |
| Voadores | 10,19 / 10,20 | 16,93 / 16,99 | 5346 → 4911 |
| Voadores, `--evo=1` | 9,62 / 9,98 | 15,36 / 16,22 | 1124 → 3360 |
| Voadores, `--cast=1` | 11,88 / 11,98 | 21,33 / 21,42 | 4453 → 4725 |

  Sem crítico, os abates da referência são idênticos aos do T0. Nos casos Voadores os abates mudam porque o Cortador
  de Ar passou a sortear crítico; a variação grande no caso evoluído não mede poder. **Não verificado:** crítico numa
  partida normal; rajada de críticos com o pool de números cheio; tenda em 1280×800 e 1720×720.
- **T2 — Cegueira e empurrão (2026-12-04):** `blind`/`blind_left` em arrays na `HordeSystem` (cap 6, 4 s, Voador
  metade pela marca `FLAG_FLYING`); o desvio só é sorteado (`Rng.horde`) no tiro de quem está cego (`shot_angle`).
  Nós (`wild_enemy`) guardam o estado, mas não atiram como a horda. Empurrão (`Combat.push_hit`) nos golpes Voadores
  de corpo a corpo, investida, órbita e tiro, com o deslocamento total do web (`knock` ÷ 6,5; chefe não). O indicador
  visual da Cegueira fica para o T5. Verificação: `tools/check_flying_t2.gd` (FLYING_T2_OK); suíte de 119 checks (dois
  são de outra sessão ou novos) sem falhas; `save.json` igual. Medição (zero `SCRIPT ERROR`, abates iguais entre as 2
  rodadas de cada caso):

| Caso | Média (ms) | p99 (ms) | Abates (T1 → T2) |
| --- | --- | --- | --- |
| referência | 10,59 / 10,70 | 19,99 / 20,22 | 8245 → 8245 |
| referência, `--cast=1` | 11,12 / 11,26 | 24,32 / 24,24 | 7844 → 7844 |
| Voadores | 9,93 / 10,45 | 15,97 / 16,56 | 4911 → 1379 |
| Voadores, `--evo=1` | 10,95 / 11,06 | 17,21 / 19,57 | 3360 → 3603 |
| Voadores, `--cast=1` | 12,31 / 12,50 | 23,29 / 23,91 | 4725 → 5905 |

  **Efeito do empurrão no estresse** (Voadores, mesma cópia com e sem empurrão, 4 seeds):

| Seed | Com empurrão (abates / nível) | Sem empurrão (abates / nível) |
| --- | --- | --- |
| 1 | 1379 / 13 | 4911 / 23 |
| 2 | 1961 / 11 | 3559 / 18 |
| 3 | 2848 / 12 | 6473 / 25 |
| 4 | 5848 / 26 | 2256 / 18 |

  Em 3 das 4 seeds o empurrão reduz os abates; na quarta, aumenta. A hipótese é que, com o jogador parado, os
  inimigos morrem mais longe e menos XP é recolhido (o nível acompanha), mas isso **não foi confirmado**. Sem empurrão,
  a seed 1 repete o número do T1, então a Cegueira não altera esse caso. O valor e o sentido do empurrão são os do web.
  **Não verificado:** efeito numa partida normal, com o jogador se movendo.
- **T3 — Os 8 golpes, regras base (2026-12-04/05):** Rajada respira ±35% em 1,2 s (`orbit_radius`,
  `shapes.breathe_period`); Ás dos Ares fere na ordem em que cruza e dá crítico no primeiro (`strike(..., sure_crit)`);
  Pássaro Bravo para 0,35 s (`brace_t`, jogador e companheiro), investe na mira da hora, cobra 3% da vida máxima (nunca
  abaixo de 1) e remata comum com ≤ 20% (`Combat.execute`; nós nunca); Remoinho apaga os tiros comuns no raio
  (`EnemyShots.clear_circle`, que guarda onde apagou para o desenho); Corte Aéreo cancela o golpe com 15%; Furacão
  atordoa 0,5 s no fim (não chefe). Ataque de Asa e Cortador de Ar já saíam certos (conferidos). Os desenhos disso
  tudo ficam para o T5: até lá o preparo do Pássaro Bravo não tem aviso na tela.
  Verificação: `tools/check_flying_t3.gd` (FLYING_T3_OK); suíte de 120 checks: `moves_t5_evo` e `moves_t6_evo`
  falharam enquanto outra sessão salvava `scripts/articuno_pass.gd` e passaram 2 vezes depois; os outros 118 passaram;
  `save.json` igual. Medição (zero `SCRIPT ERROR`, abates iguais entre as 2 rodadas):

| Caso | Média (ms) | p99 (ms) | Abates (T2 → T3) |
| --- | --- | --- | --- |
| referência | 10,33 / 9,89 | 20,47 / 18,71 | 8245 → 8245 |
| referência, `--cast=1` | 10,43 / 10,53 | 22,24 / 22,62 | 7844 → 7844 |
| Voadores | 9,92 / 9,99 | 17,15 / 17,26 | 1379 → 5223 |
| Voadores, `--evo=1` | 9,40 / 9,38 | 16,04 / 16,22 | 3603 → 2615 |
| Voadores, `--cast=1` | 11,22 / 11,26 | 20,47 / 21,03 | 5905 → 3814 |

  Os abates dos Voadores oscilam muito de uma mudança para outra (seed 1: 4911, 1379, 5223); um número só não mede
  poder. **Não verificado:** os golpes numa partida normal e nos companheiros.
- **T4 — As 8 evoluções (2026-12-05):** números em `data/balance.json` `evo` (`_src_flying`). Rajada solta um
  redemoinho teleguiado a cada 1,5 s e o lugar se refaz; cada batida de asa solta 3 penas; o Ás dos Ares investe de
  novo no mais próximo 0,12 s depois; o Remoinho deixa o muro de vento (um por quem lança); duas lâminas do Corte Aéreo
  no mesmo alvo em < 0,3 s estouram o corte em X (`FLAG_CROSS`); o Furacão persegue a 70 px/s sem entrar em parede; a
  lâmina que critica se parte em duas (`FLAG_CRITSPLIT`, uma geração); o Pássaro Bravo que mata corta pela metade a
  recarga que falta (`MoveCaster.scale_cd`). Muro e redemoinhos soltos têm só marca provisória até o T5.
  Verificação: `tools/check_flying_t4.gd` (FLYING_T4_OK); suíte de 121 checks sem falhas; `save.json` igual. Medição
  (zero `SCRIPT ERROR`, abates iguais entre as 2 rodadas):

| Caso | Média (ms) | p99 (ms) | Abates (T3 → T4) |
| --- | --- | --- | --- |
| referência | 10,79 / 10,75 | 20,87 / 19,23 | 8245 → 8245 |
| referência, `--cast=1` | 11,26 / 11,31 | 25,04 / 24,65 | 7844 → 7844 |
| Voadores | 10,71 / 10,67 | 18,27 / 18,12 | 5223 → 5223 |
| Voadores, `--evo=1` | 11,02 / 10,91 | 18,00 / 18,15 | 2615 → 2798 |
| Voadores, `--cast=1` | 11,85 / 12,03 | 21,71 / 22,57 | 3814 → 3814 |
| Voadores, `--evo=2` (só números) | 9,88 / 9,48 | 17,34 / 15,95 | 2615 (igual ao T3) |
| Voadores, `--evo=1 --cast=1` | 10,56 / 10,42 | 18,25 / 18,41 | 480 (novo) |

  **O caso de 480 abates** foi investigado: com o Ás dos Ares evoluído e o Pássaro Bravo na mira automática, o jogador
  da cena de estresse é carregado para longe do bando (até x ≈ −1900, às vezes sem nenhum inimigo a 250 px), enquanto
  com `--evo=2` ele fica perto do centro. Com as mesmas regras, as seeds 2 e 3 deram 3694 e 5106 (só números: 6309 e
  4263), e tirar qualquer um de quatro golpes na seed 1 devolve de 4110 a 5712. É um efeito do cenário (jogador sem
  controle), não uma falha encontrada. **Não verificado:** como as investidas em sequência se sentem jogando; evoluções
  em companheiros.
- **T5 — Visual (2026-12-05):** subagente Opus 5.5 (médio). Arquivos novos: `shaders/fx_flying.gdshader`,
  `shaders/fx_wind_haze.gdshader`, `scripts/wind_haze.gd` (ar que treme no funil e no muro: um nó e uma cópia de tela
  por mundo, só enquanto existem). Os 8 golpes e as 8 evoluções deixaram as marcas provisórias; Cegueira entrou no
  indicador único (abaixo do veneno, acima do Encharcado; aparece na vez das animações longas); preparo do Pássaro
  Bravo agora tem aviso; no fim do Furacão a horda sobe e desce só no desenho (`lift`). Sem mudança de regra: abates
  iguais ao T4. Folha: `golpes-voador-capturas.png` (conferida). Suíte de 121 checks sem falhas; `save.json` igual.
  Medição na sessão principal (zero `SCRIPT ERROR`, 2 rodadas):

| Caso | Média T4 → T5 (ms) | p99 T5 (ms) | Abates |
| --- | --- | --- | --- |
| referência | 10,77 → 10,30 | 18,78 / 19,07 | 8245 |
| referência, `--cast=1` | 11,29 → 11,01 | 23,51 / 24,07 | 7844 |
| Voadores | 10,69 → 10,61 | 18,89 / 18,28 | 5223 |
| Voadores, `--evo=1` | 10,97 → 10,86 | 17,19 / 17,60 | 2798 |
| Voadores, `--cast=1` | 11,94 → 11,88 | 22,22 / 21,69 | 3814 |

  O subagente comparou antes e depois na mesma sessão, com o mesmo resultado (+15 nós fixos, 2 a 4 chamadas de desenho
  a mais). **Pontos fracos vistos:** o funil do Furacão ainda é grande e geométrico; o corte crítico do Ás dos Ares
  compete com o rastro; a aura azul cobre o Pokémon por cerca de 0,35 s no fim da investida. **Não verificado:** numa
  partida normal; companheiros lançando Voadores; a execução do Pássaro Bravo em jogo (capturada chamando o efeito); o
  custo isolado da cópia de tela.
- **T6 — Fechamento (2026-12-05):** suíte de 121 checks sem falhas e `save.json` igual. Uma correção: o registro de
  "quando cada inimigo levou a última lâmina" do corte em X era um `Dictionary` (fora do critério 4); virou um anel de
  64 posições em arrays tipados (`shot_system.gd`). Check do T4 e abates do caso evoluído iguais (2798, 11,17 / 10,79 ms);
  a suíte rodou depois dessa mudança. Documentos de ataques conferidos; saiu do mapa a falta, já resolvida, da divisão
  do Cortador de Ar.

  **Desempenho, antes da fatia (`base_voador`) × depois**, medidos na mesma sessão antes da correção acima (zero
  `SCRIPT ERROR`, 2 rodadas, abates iguais entre elas; o editor do Godot estava aberto nas duas medições):

| Caso | Média (ms) antes → depois | p99 (ms) antes → depois | Nós | Abates |
| --- | --- | --- | --- | --- |
| referência | 10,38 / 10,16 → 10,44 / 10,37 | 19,19 / 18,78 → 19,37 / 19,22 | 1332 → 1338 | 8245 → 8245 |
| referência, `--cast=1` | 10,88 / 11,14 → 10,96 / 11,20 | 23,81 / 24,05 → 23,98 / 24,37 | 1300 → 1306 | 7844 → 7844 |
| Voadores | 10,84 / 10,66 → 10,30 / 10,52 | 18,73 / 17,95 → 17,38 / 18,31 | 1453 → 1504 | 5346 → 5223 |
| Voadores, `--evo=1` | 9,86 / 9,76 → 11,02 / 10,83 | 14,74 / 14,70 → 17,81 / 17,89 | 863 → 1338 | 1124 → 2798 |
| Voadores, `--cast=1` | 12,17 / 11,99 → 11,92 / 11,93 | 21,46 / 21,19 → 22,01 / 21,98 | 1291 → 1321 | 4453 → 3814 |

  Sem Voador nem crítico, os abates são idênticos e o custo é equivalente. A média fica abaixo de 16,7 ms em todos os
  casos; o p99 passa disso na maioria, como já passava antes. O caso evoluído ficou cerca de 1 ms mais caro, mas
  agora mata 2,5 vezes mais, então não é a mesma carga. A cena de estresse não chega aos 2000 projéteis da meta.

  **Bot (`sim_run`, fácil, 900 s, 8 seeds, antes × depois).** Para isolar a fatia, o "depois" é uma cópia com
  `rift_system.gd` e `run_director.gd` de antes: com os arquivos atuais, em que outra sessão está pondo o Articuno, a
  seed 3 do Charmander morre em 192 s em vez de 216 s (mesmos abates e nível); com os dois de volta, fica igual.

| Pokémon | Seeds iguais | Mediana de tempo vivo (s) | Mediana de nível | Mediana de abates |
| --- | --- | --- | --- | --- |
| Charmander (controle) | 8 de 8 | 170 → 170 | 10 → 10 | 164 → 164 |
| Pidgey | 2 de 8 | 166 → 166,5 | 10 → 11 | 111 → 122,5 |
| Charizard | 3 de 8 | 252,5 → 215,5 | 13 → 13,5 | 239 → 215,5 |

  O controle é idêntico. No Pidgey as medianas quase não mudam (a média de abates cai de 137 para 120). No Charizard
  a mediana de tempo e de abates cai, com seeds para os dois lados; 8 partidas de um bot fraco, que morre em todas, não
  bastam para dizer que o golpe Voador enfraqueceu (a suspeita é o empurrão, visto no T2, **não confirmada**). O bot
  não compra melhorias de acampamento, então o efeito de "Golpe Crítico" no balanço não foi medido.

  **Critérios de aceite:** 1 e 2, cobertos pelos checks `crit_t1` e `flying_t2` a `t4`; 3, folha
  `golpes-voador-capturas.png`; 4, estado novo em arrays tipados depois da correção, sorteios só em `Rng.combat` e
  `Rng.horde`, abates iguais entre execuções (as investidas ainda criam listas curtas a cada lançamento, não por tique);
  5, atendido pela média (tabelas acima), com a ressalva do p99; 6, atendido.
  **Continua não verificado:** partida normal jogada por uma pessoa; companheiros com golpes Voadores; execução do
  Pássaro Bravo em jogo real; custo isolado da cópia de tela do ar que treme.
