# Plano: golpes de Inseto

- Data: 2026-12-05
- Estado: **concluído em 2026-12-05** (aprovado com as propostas Q1 a Q3; T0 a T5 feitos).
- Pedido original (dono): "Planejar Inseto", depois do fechamento dos Voadores.
- Fonte dos números: `origin/main` do web (`a31cc598`): `js/data/moves/bug.js`, `js/data/moves.js`,
  `js/entities/enemy.js` (Infestação, `hurt`, `applyInfest`), `js/systems/combat.js` (`infestN`, `hit`, `melee`,
  `megahornMelee`, `aura`, `mines`, `gust`, `sting`, `sweep`, `dash`, `fireProjectiles`), `js/data/upgrades.js`,
  `js/entities/vfx.js` (`megahornHornReach`, `hornMetrics`, `drawSwarm`). Dados do port: `data/moves.json`.

## 1. Resultado visível ao jogador

1. **Infestação:** acertar com golpe de Inseto liga o inimigo a outros próximos; o dano que um leva, os outros levam
   em parte, venha de onde vier (golpe, queimadura, veneno).
2. Três melhorias novas no acampamento: **Enxame**, **Elo** e **Multigolpe**.
3. O **Megachifre** vira uma chifrada de verdade: faixa longa à frente, em vez de um arco curto.
4. Os 9 golpes de Inseto ganham animação própria, feita para o Godot, e os inimigos infestados mostram o enxame.

Atende as 89 espécies de tipo Inseto da Pokédex do port.

## 2. Fora de escopo

Os outros 9 tipos provisórios; os potenciadores Dança Aleteo e A Defender!; vantagem de tipo; itens, habilidades e
maestria; cooperativo e rede.

## 3. O que foi confirmado

### 3.1 Infestação (`enemy.js`)

| Regra | Valor no web |
| --- | --- |
| Acúmulos por acerto (`infest` dos 9 golpes) | 3: o grupo tem até 3 inimigos, contando o atingido |
| Teto do grupo | 12 (3 + melhoria Enxame) |
| Duração | 5 s, renovada para o grupo inteiro a cada novo acerto |
| Raio para juntar | 150 do atingido; entra primeiro num grupo vizinho com vaga, senão cria um; completa com os mais próximos |
| Quando liga | antes do dano, então o primeiro acerto já se reparte |
| Dano repartido | 60% (arredondado) do que o atingido **realmente perdeu**, para cada um dos outros |
| Fontes | qualquer dano, de qualquer tipo, inclusive queimadura e veneno |
| Cópias | não se repartem de novo, não passam pelos multiplicadores de estado, não empurram; o escudo de quem recebe absorve |
| Escudo do atingido | o que o escudo absorve não se reparte |
| Morte | quem morre sai do grupo; o golpe que mata ainda se reparte |
| Quem entra | chefes entram; capturável não |

### 3.2 Melhorias de acampamento (já nos dados do port, fora da lista oferecida)

| Melhoria | Efeito | Máx. | Base / cresce |
| --- | --- | --- | --- |
| Enxame (`infestn`) | +1 inimigo no grupo | 4 | 130 / 1,48 |
| Elo (`infestpct`) | +10% de dano repartido (de 60% até 100%) | 4 | 130 / 1,48 |
| Multigolpe (`multihit`) | +1 no mínimo e no máximo de golpes | 4 | 140 / 1,5 |

Multigolpe também vale para golpes de vários acertos de outros tipos. No port, a carta "Rajada extra" já soma no
jogador (`multi_add`); a melhoria de acampamento não está ligada, e o companheiro não tem esse campo.

### 3.3 Golpes (dados do port, que já incluem os ajustes do web)

| Golpe | Base | No port hoje falta | Evolução (só números, como no web) |
| --- | --- | --- | --- |
| Picada (`bug-bite`) | corpo a corpo, raio 68, arco 2, dano 13, recarga 0,42, empurra 40 | Infestação, empurrar | ×1,9 dano, +alcance, 360° |
| Teia (`string-shot`) | 2 minas, raio 56, 7 s, dano 14, lentidão 0,6 | Infestação | ×1,8 dano, +2 minas, estouro maior |
| Zumbido (`bug-buzz`) | aura, raio 66, dano 8, recarga 0,45 | Infestação | ×1,8 dano, +35% de raio |
| Míssil de Espinhos (`pin-missile`) | 2 a 5 agulhas a cada 0,08 s, dano 5, vel. 460, vida 0,55 | Infestação | não evolui |
| Megachifre (`megahorn`) | dano 29, raio 80, recarga 0,9, empurra 80 | Infestação, **a forma de chifre**, empurrar | não evolui |
| Vento Prateado (`silver-wind`) | cone, raio 120, arco 2,4, dano 14 | Infestação | não evolui |
| Agulha Dupla (`twinneedle`) | 2 picadas a 0,12 s, esquerda e direita (40 à frente, 32 ao lado, raio 28), dano 9 | Infestação | não evolui |
| Feixe Sinal (`signal-beam`) | raio 300, largura 18, 1,4 s, acerto a cada 0,12 s, gira 5,2 rad/s, dano 10 | Infestação | ×1,8 dano, mais largo e mais longo |
| Ida e Volta (`u-turn`) | investida 120, largura 34, dano 17, invulnerável 0,3 s | Infestação | ×1,9 dano, +distância, −recarga |

Nas formas já existentes do port (arco, mina, aura, agulhas, cone, picadas, feixe, investida) a leitura não achou
diferença de regra além da coluna acima; o T3 confere cada uma em check.

**Megachifre (`megahornMelee`):** a faixa começa à frente do Pokémon (raio do corpo + 10); alcance do chifre
`max(56, R × 1,05)`; comprimento `alcance × 1,75`; meia largura na base `2 × min(16, 12 + alcance/11)`, afinando 38%
até a ponta. Com R = 80: comprimento 147 e meia largura de 32 a 20. Hoje o port usa um arco de 1,15 rad e raio 80.
A forma do web **ignora o arco**: no web, o 4º nível ("acerta em 360° e +50% de dano") só dá o dano.

## 4. Desenho técnico (regras do CLAUDE.md)

- **Infestação:** um sistema próprio com grupos em arrays tipados de capacidade fixa (12 vagas por grupo), indexado
  pela referência do `Combat`, então vale para a horda em lote e para os nós (chefes). A horda guarda o grupo e o
  tempo em `PackedInt32Array`/`PackedFloat64Array`. Quem não está infestado paga só uma comparação no dano.
- **Repartição:** num ponto só, depois do dano (`HordeSystem.hurt` e `wild_enemy.hurt`), com trava contra repetição.
  Sem sorteio: os grupos saem da posição, então a execução continua determinística.
- **Chifre:** novo teste de acerto no `AreaSystem`, com os números em `data/balance.json` e `_src`.
- **Melhorias:** as três entram na lista do port; herói e companheiro leem as suas.
- **Visual (regra do dono):** todo o visual vai para **subagente Opus 5.5, esforço médio**, depois da lógica pronta.
  O enxame dos infestados precisa ser desenhado em lote: pode haver centenas ao mesmo tempo.

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; medição antes (estresse com os golpes de Inseto, 4 seeds, e referência) | números no registro |
| T1 | Infestação | grupos, repartição, danos contínuos, chefes | check com os números do 3.1; medição |
| T2 | Melhorias | Enxame, Elo e Multigolpe no acampamento, no herói e nos companheiros; **visual (subagente):** tenda com 13 fichas na aba Pokémon | check; captura |
| T3 | Golpes | chifre do Megachifre, empurrão (Q2), texto do 4º nível (Q3); conferência dos 9 golpes e 5 evoluções | check por golpe |
| T4 | Visual | **subagente:** os 9 golpes, as 5 evoluções, o enxame nos infestados e o pulso do dano repartido | folha de capturas; medição |
| T5 | Fechamento | suíte, desempenho, bot (várias seeds), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 6. Critérios de aceite

1. A Infestação bate com a tabela 3.1, conferida em check (grupo, duração, 60%, danos contínuos, sem repetição).
2. As três melhorias aparecem no acampamento e têm efeito no herói e no companheiro.
3. Os 9 golpes e as 5 evoluções batem com 3.3, conferidos em check.
4. Os 9 golpes e o enxame têm visual próprio, em capturas.
5. Estado novo em arrays tipados, sem alocar no laço; mortes iguais entre execuções.
6. Sem regressão: quem não tem golpe de Inseto mantém as mesmas mortes no estresse e custo equivalente; 60 FPS de
   média na meta do CLAUDE.md, também com a tela cheia de infestados.
7. Suíte passando e `save.json` intacto.

## 7. Perguntas abertas (com a minha proposta)

- **Q1 — As três melhorias de acampamento?** Proposta: sim. Enxame e Elo são o crescimento da Infestação; Multigolpe
  já está pronto no herói para a carta e completa o Míssil e a Agulha Dupla. A tenda passa de 10 para 13 fichas.
- **Q2 — Empurrão na Picada (40) e no Megachifre (80)?** Proposta: sim, como no web, estendendo a regra dos
  Voadores a esses dois. Risco: no estresse dos Voadores o empurrão reduziu os abates em 3 de 4 seeds.
- **Q3 — 4º nível do Megachifre.** Proposta: seguir o web, em que ele só aumenta o dano, e corrigir o texto da carta
  para "+50% de dano". A alternativa é manter o "360°" como regra própria do port, com chifradas em volta.

## 8. Riscos

1. **Infestação é um grande multiplicador:** num grupo de 3, um acerto pode causar até 2,2 vezes o dano; com as
   melhorias no máximo (7 no grupo, 100%), até 7 vezes. É o desenho do web; o bot mede o efeito.
2. **Custo por acerto:** auras e danos contínuos sobre muitos infestados multiplicam as aplicações de dano e os
   números na tela. Medir no T1, antes do visual.
3. **Golpes de Inseto não têm regra de evolução própria:** o ganho visível da fatia está na Infestação e no visual.
4. **Outra sessão está trabalhando no Articuno:** as medições de antes e depois precisam isolar os arquivos dela.

## 9. Registro

- **Plano (2026-12-05):** leitura do web e do port. Nada implementado.
- **T0 — Base (2026-12-05):** dono aprovou ("Aprovar e começar"). Cópia do projeto de antes da fatia no scratchpad
  (`base_inseto`). Suíte de 122 checks: `check_dev_move_picker` falhou uma vez e passou 2 vezes seguidas na repetição
  (causa não investigada; `dev_panel`, `dev_move_picker` e `level_offer` tinham mudado pouco antes, fora desta fatia);
  `save.json` igual. Medição base (`stress_horde`, 1000 inimigos, `--aim=auto`, `--fixed-fps 60`, sem vsync, 2 rodadas,
  zero `SCRIPT ERROR`, abates iguais entre rodadas, editor do Godot aberto; Inseto = `--dex=15` com os 9 golpes):

| Caso | Média (ms) | p99 (ms) | Nós | Abates | Nível |
| --- | --- | --- | --- | --- | --- |
| referência | 10,58 / 10,43 | 19,79 / 19,33 | 1341 | 8245 | 29 |
| referência, `--cast=1` | 10,82 / 10,88 | 23,11 / 24,08 | 1309 | 7844 | 103 |
| Inseto, seed 1 | 10,61 / 10,52 | 19,55 / 18,86 | 1495 | 5808 | 26 |
| Inseto, seed 2 | 10,57 / 10,49 | 20,18 / 19,61 | 1539 | 7249 | 27 |
| Inseto, seed 3 | 10,79 / 10,82 | 20,28 / 20,74 | 2011 | 4820 | 22 |
| Inseto, seed 4 | 9,43 / 9,42 | 19,79 / 20,28 | 896 | 1684 | 15 |
| Inseto, `--evo=1` | 9,80 / 9,79 | 17,49 / 16,66 | 1263 | 2538 | 15 |
| Inseto, `--cast=1` | 12,21 / 12,26 | 23,36 / 23,24 | 1416 | 6530 | 100 |

  Os abates variam muito entre seeds (1684 a 7249): comparar sempre seed a seed. Nenhuma regra mudou no T0.
- **T1 — Infestação (2026-12-05):** novo `scripts/infestation.gd` (grupos em arrays tipados, 12 vagas, em
  `Combat.infest`), seção `infest` em `data/balance.json`, perfil do golpe com `infest` aplicado em `Combat.strike`
  antes do dano, repartição ao fim de `HordeSystem.hurt` e `wild_enemy.hurt` (cópias com número verde e a fonte
  "Infestação" no resumo de dano). O tempo ficou no grupo, não no inimigo (todos os membros são renovados juntos);
  a horda guarda só o número do grupo. A cópia não passa pela Defesa da espécie. O visual do enxame é do T4.
  - Check novo `tools/check_infest_t1.gd`: grupo de 3 e raio de 150, grupo vizinho com vaga, 60%, escudo, golpe que
    mata, swap-remove, dano sem golpe, chefe, queimadura, veneno e duração de 5 s. Passa.
  - `tools/check_moves_t3_shapes.gd`: os testes de forma passaram a tirar `infest` dos golpes (no Vento Prateado e na
    Agulha Dupla, o dano repartido atingia quem estava fora da forma: 14 = 60% de 24).
  - Medição (mesmos casos e condições do T0, 2 rodadas, zero `SCRIPT ERROR`, abates iguais entre rodadas):

| Caso | Média (ms) | p99 (ms) | Nós | Abates (T0 → T1) |
| --- | --- | --- | --- | --- |
| referência | 10,52 / 10,70 | 18,99 / 20,02 | 1341 | 8245 → 8245 |
| referência, `--cast=1` | 11,31 / 10,93 | 24,68 / 22,85 | 1309 | 7844 → 7844 |
| Inseto, seed 1 | 10,88 / 11,05 | 19,05 / 19,35 | 1396 | 5808 → 5419 |
| Inseto, seed 2 | 10,69 / 10,76 | 17,62 / 17,59 | 1481 | 7249 → 6678 |
| Inseto, seed 3 | 10,90 / 10,63 | 19,91 / 19,58 | 1478 | 4820 → 6609 |
| Inseto, seed 4 | 11,31 / 11,31 | 19,24 / 19,88 | 1614 | 1684 → 7638 |
| Inseto, `--evo=1` | 10,25 / 10,37 | 17,94 / 18,04 | 1426 | 2538 → 3633 |
| Inseto, `--cast=1` | 13,20 / 13,07 | 24,64 / 24,96 | 1977 | 6530 → 7895 |

    Sem Inseto, mortes iguais. Com todos os golpes de Inseto lançando (`--cast=1`) o custo subiu cerca de 0,9 ms de
    média, ainda dentro dos 60 FPS. Os abates sobem muito nas seeds fracas; nas seeds 1 e 2 caíram 7% e 8% (causa não
    investigada). Os p99 já passavam de 16,7 ms antes da fatia.
  - Suíte de 123 checks: só os dois casos acima apareceram. O `check_dev_move_picker` passa 3 vezes seguidas e termina
    com "OK seletor de ataques", texto que o filtro da suíte usado aqui não reconhecia; provavelmente foi isso, e não
    instabilidade, no registro do T0. `save.json` igual.
- **T2 — Melhorias (2026-12-05):** `infestn`, `infestpct` e `multihit` entraram na lista do port; herói e companheiro
  leem as da própria linha (Multigolpe soma por baixo da carta Rajada extra). As do companheiro viajam com o golpe
  dele (`Combat.ally_kit`; o `ShotSystem` guarda por projétil); queimadura, veneno e outros danos sem dono usam o Elo
  do jogador. 10% por nível do Elo em `data/balance.json` (`infest.spread_per`).
  - Visual (subagente Opus 5.5, esforço médio): aba Pokémon com 13 fichas mais baixas em 2 colunas × 7 linhas (a aba
    Treinador não mudou), ícones novos de Enxame e Elo, "Seu bônus" com 13 linhas. Captura conferida:
    `final_poke.png` no scratchpad. Multigolpe reaproveita o ícone "shots". Controle físico não testado.
  - Checks: novo `tools/check_infest_t2.gd` (preços, herói, carta por cima, companheiro no golpe e no tiro, dano sem
    dono); `check_upgrades_t1` e os de tela atualizados para 13. Suíte de 124 checks sem falhas; `save.json` igual.
  - Medição (mesmos casos, 2 rodadas, zero `SCRIPT ERROR`): abates idênticos aos do T1 em todos os casos e médias de
    10,2 a 12,8 ms. Com as três melhorias no máximo forçadas numa cópia (Inseto): seeds 1 a 4 de 9,8 a 10,8 ms
    (abates 4968, 7546, 3314, 7756) e `--cast=1` 12,4 ms (7143).
  - Fora deste passo: a comparação de nível (`move_sheet`) mostra os golpes por uso sem somar Multigolpe nem Rajada
    extra, diferente da ficha do web.
- **T3 — Golpes (2026-12-05):** Megachifre como no web (`AreaSystem._horn`, números em `data/balance.json` `shapes.horn_*`):
  faixa que começa 22 à frente, comprimento 147 e meia largura de 32 a 19,8 com raio 80. Picada (40) e Megachifre (80)
  empurram, pela mesma regra dos Voadores. O 4º nível do Megachifre passou a dizer "+50% de dano"; os dados mantêm o
  `arc` do web (a chifrada o ignora) e a ficha de nível não anuncia ângulo para ele. O desenho do chifre é provisório
  (marca estreita) até o T4.
  - Check novo `tools/check_infest_t3.gd`: os 9 golpes (formas, danos, tempos), as 5 evoluções, os empurrões e a
    ligação nos golpes de acerto na hora. Nos demais 8 golpes não precisei mudar regra. Nota: a Ida e Volta evoluída
    avança 144 (150 em passos de 8, como no web).
  - Suíte de 125 checks: a única falha foi a comparação de níveis com o web (eu tinha tirado o `arc` do 4º nível);
    com o dado restaurado ela passa, junto com os checks de Inseto, HUD e subida de nível. `save.json` igual.
  - Medição (2 rodadas, zero `SCRIPT ERROR`, abates iguais entre rodadas): sem Inseto, 8245 e 7844 abates como antes.
    Inseto: médias de 9,1 a 11,3 ms; `--cast=1` 13,7 ms (T2: 12,8), com mais abates (7895 → 9756) e nível 114.
  - A seed 3 caiu de 6609 para 1472 abates. Comparei 8 seeds com uma cópia sem o empurrão de Inseto:

| Seed | 1 | 2 | 3 | 4 | 5 | 6 | 7 | 8 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| com empurrão | 5973 | 6847 | 1472 | 7890 | 5679 | 5220 | 5063 | 7798 |
| sem empurrão | 5598 | 2569 | 7129 | 8211 | 6692 | 4994 | 5368 | 6494 |

    Há quedas grandes dos dois lados (seed 3 com, seed 2 sem) e as medianas ficam perto (cerca de 5800 e 6000): o
    estresse não mostra efeito claro do empurrão. O bot do T5 mede o equilíbrio.
- **T4 — Visual (2026-12-05, subagente Opus 5.5, esforço médio):** shader novo `shaders/fx_bug.gdshader` e
  `scripts/bug_fx.gd` (enxame num único MultiMesh, um quad por infestado, animado no shader; fios do dano repartido,
  no máximo 12 novos por tique e 96 vivos). Os 9 golpes e as 5 evoluções ganharam desenho próprio nas medidas do
  acerto; o desenho provisório do chifre saiu. Em `infestation.gd`, `horde_system.gd` e `wild_enemy.gd` só entrou o
  necessário para desenhar (leitura dos grupos e posição do atingido); sem RNG de jogo.
  - Check novo `tools/check_infest_t4.gd`. Suíte de 126 checks sem falhas (repetida depois da entrega); `save.json`
    igual. Folha de capturas: `inseto_t4_folha.png` no scratchpad.
  - Medição contra uma cópia de antes do visual (2 rodadas, zero `SCRIPT ERROR`, abates idênticos):

| Caso | Média antes (ms) | Média depois (ms) | p99 depois (ms) | Abates |
| --- | --- | --- | --- | --- |
| referência | 11,01 / 11,00 | 11,39 / 11,55 | 21,1 / 22,2 | 8245 |
| referência, `--cast=1` | 11,75 / 11,79 | 11,78 / 11,74 | 26,2 / 25,4 | 7844 |
| Inseto, seed 1 | 11,48 / 11,40 | 11,76 / 11,44 | 20,4 / 19,7 | 5973 |
| Inseto, seed 2 | 11,54 / 11,67 | 11,69 / 12,03 | 21,7 / 22,3 | 6847 |
| Inseto, seed 3 | 10,81 / 10,44 | 11,03 / 11,03 | 20,3 / 18,8 | 1472 |
| Inseto, seed 4 | 11,13 / 11,48 | 12,16 / 11,35 | 22,1 / 20,1 | 7890 |
| Inseto, `--evo=1` | 9,56 / 9,47 | 9,52 / 9,46 | 17,7 / 17,3 | 2068 |
| Inseto, `--cast=1` | 13,93 / 13,66 | 13,48 / 13,35 | 25,7 / 25,0 | 9756 |

  - Pontos fracos: o Megachifre ainda lembra uma lança; as mandíbulas da Picada em 360° lembram um brasão; os insetos
    do enxame são manchas pequenas na multidão; o Zumbido é desenhado 4 px acima do centro do acerto. Não verificado:
    partida jogada com câmera em movimento, companheiros lançando golpes de Inseto, custo isolado do enxame.
- **T5 — Fechamento (2026-12-05):** dono pediu ("Seguir com T5"). Suíte de 126 checks sem falhas; `save.json` igual
  (conferido depois da suíte e de novo depois do bot). `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md`
  atualizados: 82 ataques com visual próprio, 66 provisórios em 9 tipos (7 com a forma desenhada), Infestação entre os
  estados que já existem.
  - Desempenho final, antes da fatia (`base_inseto`) → depois, mesma sessão, 2 rodadas, zero `SCRIPT ERROR`, abates
    iguais entre rodadas. "No máximo" = Enxame, Elo e Multigolpe em 4 numa cópia.

| Caso | Média antes (ms) | Média depois (ms) | Média no máximo (ms) | p99 depois (ms) | Abates antes → depois / máximo |
| --- | --- | --- | --- | --- | --- |
| referência | 11,32 / 10,90 | 10,73 / 10,72 | 9,84 / 10,79 | 19,7 / 19,8 | 8245 → 8245 / 8245 |
| referência, `--cast=1` | 11,28 / 11,38 | 11,37 / 11,11 | 11,49 / 11,54 | 24,7 / 23,5 | 7844 → 7844 / 7844 |
| Inseto, seed 1 | 11,20 / 11,12 | 11,38 / 11,04 | 10,53 / 10,04 | 19,7 / 18,8 | 5808 → 5973 / 3676 |
| Inseto, seed 2 | 11,20 / 11,31 | 11,39 / 11,40 | 10,29 / 10,44 | 20,7 / 21,0 | 7249 → 6847 / 5669 |
| Inseto, seed 3 | 11,28 / 11,47 | 10,90 / 10,75 | 10,87 / 10,85 | 20,9 / 19,1 | 4820 → 1472 / 7372 |
| Inseto, seed 4 | 9,81 / 9,92 | 11,45 / 11,63 | 10,80 / 10,78 | 20,3 / 20,5 | 1684 → 7890 / 7933 |
| Inseto, `--evo=1` | 10,13 / 10,38 | 9,09 / 8,88 | 10,64 / 10,70 | 16,6 / 16,0 | 2538 → 2068 / 3424 |
| Inseto, `--cast=1` | 13,05 / 12,98 | 13,72 / 13,93 | 12,45 / 12,47 | 25,6 / 25,7 | 6530 → 9756 / 5781 |

    Todas as médias abaixo de 16,7 ms; os p99 já passavam disso antes da fatia. Como os abates mudam entre as colunas,
    o custo de cada linha de Inseto não compara a mesma quantidade de trabalho. O estresse (jogador parado no meio de
    1000 inimigos) varia demais entre seeds para medir equilíbrio.
  - Bot (`tools/sim_run.gd`, modo fácil, até 900 s, sem companheiros, seeds 1 a 8, 88 partidas, zero `SCRIPT ERROR`).
    Ninguém chega ao fim; os números são do começo da partida (cerca de 2 a 6 minutos).

| Pokémon | Quando | Tempo vivo, mediana (s) | Nível, mediana | Abates, mediana | Abates, soma |
| --- | --- | --- | --- | --- | --- |
| Charmander (controle) | antes | 170 | 10 | 164 | 1218 |
| Charmander (controle) | depois | 170 | 10 | 164 | 1218 |
| Caterpie | antes | 138 | 8 | 118,5 | 1194 |
| Caterpie | depois | 178 | 10,5 | 172,5 | 1706 (+43%) |
| Caterpie | no máximo | 215 | 14,5 | 284 | 2315 (+94%) |
| Pinsir | antes | 172 | 12 | 180,5 | 1557 |
| Pinsir | depois | 227 | 14 | 241 | 2151 (+38%) |
| Pinsir | no máximo | 212,5 | 14 | 295,5 | 2672 (+72%) |
| Scyther | antes | 171 | 10,5 | 152 | 1081 |
| Scyther | depois | 188 | 10,5 | 193,5 | 1455 (+35%) |
| Scyther | no máximo | 179,5 | 9,5 | 186,5 | 1355 (+25%) |

    O controle é idêntico partida a partida. Os três de Inseto ficaram mais fortes com a fatia (Infestação, chifre e
    empurrão juntos), o que é o esperado do desenho do web; o Scyther com as melhorias no máximo não passa do sem
    melhorias, dentro da variação de 8 partidas. Nenhum número de balanceamento foi mudado.
  - Critérios de aceite: 1 a 3 pelos checks `check_infest_t1` a `t3` e os de acampamento; 4 pelas capturas do T4 e
    `check_infest_t4`; 5 e 6 pelas medições (sem Inseto, mesmos abates e custo equivalente; médias abaixo de 16,7 ms
    também com todos os golpes de Inseto lançando); 7 pela suíte e pelo `save.json`.
  - Não verificado: partida jogada por uma pessoa, companheiros lançando golpes de Inseto em partida, controle físico,
    comparação lado a lado de equilíbrio com o web. Ficam os pontos fracos visuais anotados no T4 e a ficha de nível sem
    Multigolpe.
