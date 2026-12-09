# Plano: colisão e origem dos golpes

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T4). Aprovada com Q1, Q2 e Q3 pela proposta. Ver a seção 8.
- Pedido original (dono): "o ataque inicial de água […] não colide com pedras e árvores, como o de
  fogo faz. Isso é intencional? […] O Hydro Pump está saindo do meio do sprite do personagem, ao
  invés de sair da frente, e seu início é uma linha reta. Acredito que ataques de laser, no seu
  início, devem ter um formato mais natural como, por exemplo, iniciando com uma ponta fina que se
  expande até a largura do ataque […]. O chicote de cipó […] o primeiro cipó está saindo do meio do
  personagem e o segundo está saindo do lado."

## Resultado visível ao jogador

- **Tiros batem no cenário:** Jato d'Água e todos os projéteis do sistema em lote (Água, Planta,
  Elétrico, Psíquico, Veneno, Normal…) somem ao bater em pedra/muro ou tronco de árvore, com um
  respingo do tipo no ponto do choque, como a Brasa já faz.
- **Raios saem da boca:** Hidrobomba, Psicorraio, Raio Solar e Hiper-raio começam na frente do
  Pokémon, na direção da mira, e não no meio do sprite.
- **Raios nascem finos:** o início do raio é uma ponta fina que abre até a largura total em poucos
  pixels, com um clarão de boca. Na Hidrobomba: um cone de água que se abre, com espuma e gotas.
- **Chicote de Vinha:** os dois cipós saem do corpo do Bulbasaur, um de cada lado (dos lados do bulbo),
  na mesma altura na tela, e estalam para a frente. O cipó do lado de trás fica atrás do sprite.

## Fora de escopo

- Dano a objetos destrutíveis (`damageProp` do web): o port ainda não tem objetos que quebram.
- Golpes de chefes e inimigos (`boss_shot.gd`).
- Raios ainda sem desenho próprio no port (Ice Beam, Flash Cannon, Dragon Rage): continuam com a
  linha provisória; ganham boca e ponta quando forem desenhados.
- Mudar alcance, dano ou área de qualquer golpe.

## 1. O que existe hoje

- `scripts/shot_system.gd` não olha o mapa: o tiro só some por vida, alcance ou acerto. Por isso o Jato
  d'Água atravessa pedras e árvores.
- A Brasa (`ember_shot.gd:93`) e o `_clear_len` dos raios (`area_system.gd:1862`) usam
  `clearing_map.solid()`. Essa função custa até 9 testes de árvore por chamada: serve para um nó, mas
  não para 2000 tiros por tique.
- `solid()` trata líquido como sólido. O web não para tiros em líquido.
- `_beam` (`area_system.gd:460`) mede e desenha o raio a partir de `_player.global_position`, o
  centro do sprite. O desenho `W_BEAM` é um retângulo com começo reto.
- `_vine_whip` (`area_system.gd:432`) põe os dois cipós em ±`off` na perpendicular da mira, a partir
  do centro. Mirando para o lado, essa perpendicular é vertical na tela: um cipó sai do meio do corpo
  e o outro de baixo, e os dois são desenhados por cima do sprite.

## 2. Regras do web

- **Tiro do jogador** (`js/systems/combat.js:2363-2370`): a cada tique,
  `World.projectileBlock(x, y, r)`.
  - Se o tile é muro, ou um objeto sólido não destrutível está a menos de `r + p.r`, o tiro some com
    `FX.burst(x, y − LIFT, cor, 5, 80)`; a bolha usa `popBubble`.
  - As órbitas (`p.orb`) não são testadas.
  - `projectileBlock` está em `js/world/world.js:615`. Testa só `WALL`; líquido não bloqueia.
- **Raio** (`combat.js:620-640`):
  - corta no primeiro muro (`isWall` a cada 8 px);
  - acerta a faixa de largura `w` a partir do centro do jogador;
  - o desenho sai de `(x, y − LIFT)`, o centro.
  - **Desvio pedido:** o desenho sai da boca. O acerto continua igual (seção 3).
- **Jato** (`combat.js:1153`, `jetMouth`): já sai de uma boca à frente do jogador. É o modelo para os
  raios.
- **Chicote de Vinha** (`js/systems/combat-grass.js:57-80`):
  - `off = 6 + w × 0,3` para cada lado;
  - abertura 6 px;
  - alcance `R` e largura `w`;
  - desenho a `y − LIFT × 0,5`.
  - O web tem o mesmo problema de desenho. O acerto (dois segmentos) fica igual.

## 3. Decisões técnicas

- **Grade de bloqueio de tiro** (`CLAUDE.md` 1.3):
  - `clearing_map` monta uma vez um `PackedByteArray` em células de 8 px, marcando as células de muro
    e as que caem dentro do círculo do tronco (`TREE_R`);
  - `shot_blocked(p)` faz uma conta de índice e uma leitura;
  - `ShotSystem` testa a posição de cada tiro no seu `_physics_process`, sem `sqrt` e sem chamar
    função por árvore;
  - órbitas e o bumerangue na volta seguem o web.
  - A Brasa e o `_clear_len` passam a usar a mesma grade, e líquido deixa de bloquear tiro, como no
    web.
- **Respingo do choque:**
  - uma fileira de partículas do tipo do tiro, com a cor do tiro;
  - os tiros com fim próprio (bolha, ácido, semente) usam o `_end_fx` que já têm.
- **Boca:**
  - `mouth(aim)` = `pos + dir × raio do corpo − (0, LIFT)`, com o raio do corpo vindo do tamanho do
    sprite do Pokémon (o Charmander usa 26 px);
  - os raios desenham da boca até o fim do alcance;
  - o acerto continua do centro, como no web: o fim do raio fica no mesmo lugar e só o começo do
    desenho anda.
- **Ponta fina:**
  - nos shaders dos raios, a largura é multiplicada por uma curva de abertura nos primeiros ~24 px
    (de ~15% a 100%, com `smoothstep`), mais um clarão na boca;
  - Hidrobomba: cone de água que abre, espuma na borda e gotas que espirram da boca.
  - Vale para Hidrobomba, Psicorraio, Raio Solar e Hiper-raio.
- **Cipós:**
  - os dois saem do corpo a ±(raio do corpo × 0,6) na perpendicular da mira, os dois a
    `y − LIFT × 0,5`;
  - o cipó cuja origem fica atrás do Pokémon (y menor que o do pé) é desenhado atrás do sprite.
  - O desenho do cipó ganha curva de chicote: sai ondulando, estala reto na ponta e recolhe.
- **Desempenho:** o teste de grade é uma leitura por tiro por tique, que deve custar menos de 0,3 ms
  com 2000 tiros.

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Colisão | grade de bloqueio; tiros, Brasa e raios a usam; respingo; check; medição |
| T2 | Raios | boca; ponta fina nos 4 raios desenhados; Hidrobomba nova; capturas; medição |
| T3 | Cipós | origem dos dois lados; ordem atrás/na frente; chicote com curva; capturas |
| T4 | Verificação | checks, estresse, capturas, critérios |

## 5. Medição

- `stress_horde` 1000 + fogo, `--fixed-fps 60`, `--disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, na
  tomada.
- Casos: referência (Charmander) e Squirtle com os 8 de Água, alternando antes e depois com uma
  cópia do projeto, 3 rodadas.
- **Atenção:** a colisão muda a partida (tiros que antes atravessavam árvores agora param), então as
  mortes **vão** mudar no T1. Elas precisam ser iguais entre rodadas do mesmo código, não entre antes
  e depois.

## 6. Critérios de aceite

1. Um Jato d'Água disparado contra uma árvore ou pedra some no tronco ou no muro, com respingo; sobre
   líquido, passa. Conferido em check para tiros de três tipos.
2. Teste de bloqueio sem alocação e sem função por árvore no laço; Squirtle e referência a até
   +0,3 ms do antes.
3. Os 4 raios desenhados saem da boca e começam com ponta fina; o alcance e o acerto não mudam
   (checks de área passam sem mudar números). Capturas nas 4 direções.
4. Os cipós saem dos dois lados do corpo, na mesma altura, com o de trás atrás do sprite; o acerto não
   muda. Capturas nas 4 direções.

## 7. Perguntas abertas para o dono

- **Q1 — Quais tiros colidem:** todos os projéteis do sistema em lote, como no web (proposta), ou só
  os de Água?
- **Q2 — Acerto dos raios:** manter o acerto do web, saindo do centro, e mover só o desenho
  (proposta, não muda o balanceamento)? Ou fazer o acerto também começar na boca, o que encurta o
  alcance real em ~20 px?
- **Q3 — Líquido:** deixar tiros passarem sobre líquido, como no web (proposta)? Hoje a Brasa para
  nele.

## 8. Registro

### T1 — colisão (2026-12-01) ✅

**Grade de bloqueio** (`scripts/clearing_map.gd`):
- `shot_grid`, um `PackedByteArray` de 512 × 384 células de 8 px: 1 = muro, 2 = tronco (centro da
  célula a menos de `TREE_R` = 13 px do pé), 0 = livre. Líquido fica livre.
- Montada uma vez no `_ready`: 7,3 ms, medido duas vezes.
- `shot_block(p)` serve para consultas soltas; `veil()` dá a fenda.
- A fenda manda por cima, como em `solid()`: dentro do disco é livre e no anel da borda é muro.

**Quem usa:**
- **`shot_system.gd`:**
  - guarda a grade, as dimensões e a origem do mapa uma vez e lê a fenda uma vez por tique;
  - por tiro, `_blocked` faz uma conta de índice e uma leitura, sem chamar o mapa e sem alocar;
  - o teste vem antes dos inimigos, como no web (`combat.js:2363`).
- **Choque:** `_block_fx` usa o fim próprio do tiro quando ele tem um. A gota faz `_water_hit`, a
  bolha estoura, e Elétrico, Psíquico, Veneno, folha e semente têm o seu. Os outros soltam 5 faíscas
  da cor do tiro (o `FX.burst(…, 5, 80)` do web). A Bomba de Sementes não explode no muro, como no
  web.
- **Brasa** (`ember_shot.gd`) e raios (`_clear_len` do `area_system.gd`) passam a usar a mesma grade.
  Líquido deixa de parar os dois (Q3).

**Desvios documentados:**
- O web testa o tronco com o raio do tiro somado (`r + p.r`). O port testa o centro do tiro contra o
  círculo de 13 px. O tiro encosta um pouco mais antes de sumir.
- No web, o raio só para no muro. No port, ele continua parando no tronco, como já parava: um raio
  atravessando um tronco parece errado.

**Check novo** `tools/check_shot_block_t1.gd`:
- acha no mapa um tronco, um muro e um líquido com caminho livre;
- põe o jogador a 80 px de cada um;
- dispara Jato d'Água, Choque do Trovão e Ferrão Venenoso;
- no tronco e no muro, nenhum tiro passa mais de 12 px do ponto de choque e todos somem; sobre o
  líquido, o tiro cruza.
- **Prova de que o check pega erro:** com a colisão desligada numa cópia, ele falha ("water-gun em
  tronco: passou 98.0 px além").

**Checks:** 56 de 56.

**Medição** (antes = cópia do projeto tirada antes do T1; alternando na mesma sessão; na tomada):

| caso | r1 | r2 | r3 | média |
| --- | --- | --- | --- | --- |
| referência antes | 9,96 | 9,97 | 9,77 | 9,90 |
| referência depois | 9,79 | 9,91 | 10,14 | 9,95 |
| Squirtle, Água, antes | 10,79 | 10,76 | 10,51 | 10,69 |
| Squirtle, Água, depois | 10,79 | 10,52 | 10,49 | 10,60 |

- **Tempo de quadro:** a referência ficou em +0,05 ms e o Squirtle em −0,09 ms, dentro do ruído e
  da meta de +0,3 ms. Todo tiro passa pelo teste da grade em todo tique.
- **Mortes:** ao contrário do previsto na seção 5, ficaram iguais antes e depois (7351 e 8716).
  Também foram iguais entre rodadas. Na arena de estresse, os tiros não chegam a troncos nem muros
  antes de acertar a horda ou sair da tela. Ou seja, a medição mede o custo do teste, não o de
  tiros parando.

**Não verificado:**
- O respingo do choque na tela: não fiz captura do tiro batendo na árvore.
- A Brasa e os raios sobre líquido numa partida.

### T2 — raios (2026-12-01) ✅

**Boca** (`area_system.gd`):
- `_mouth(dir, lead)` = posição + (dir.x, dir.y × 0,85) × (`BODY_R` + `lead`), no chão. Quem
  desenha sobe `LIFT`.
- O jato usa `JET_LEAD` (14, do web). Os raios usam `BEAM_LEAD` = 4 px.
  - Com 14 sobrava um vão de ~15 px na frente do focinho do Squirtle; com 8 ainda sobrava.
- Hidrobomba, Psicorraio, Raio Solar e Hiper-raio desenham da boca até o fim do alcance. O clarão de
  boca de cada um também saiu do centro e foi para a boca.
- O acerto não mudou: segue a faixa a partir do centro, como no web (Q2). Os checks de área passam
  com os mesmos números.

**Ponta fina:**
- `flare(x)` = 0,12 + 0,88 × `smoothstep(0, 30, x)`, com `x` em px desde a boca, multiplica a
  largura em:
  - `fx_water` (torrente): troca a "boca mais larga" antiga;
  - `fx_grass` (raio de sol);
  - `fx_psychic` (Psicorraio): fitas e anéis; a bola de boca ficou pequena;
  - `fx_normal` (Hiper-raio): troca a boca larga antiga.
- **Ajuste da curva:** a primeira versão (`1 − (1 − k)^2,2` em 26 px) abria rápido demais, com
  metade da largura em 6 px, e a Hidrobomba parecia rombuda na captura. A curva suave em 30 px dá o
  bico.
- **Halo de luz** (`fx_glow`, faixa): também nasce estreito (20%) e abre em 40 px. Antes era um
  retângulo reto na boca, visível em volta do Raio Solar e do Hiper-raio.

**Hidrobomba nova:**
- a água sai branca e espumando nos primeiros 8 px e ganha cor ao abrir;
- espuma solta nas bordas até 18 px;
- leque curto de 7 gotas e um pouco de névoa saindo da boca, caindo logo à frente.

**Capturas:** `capture_fire_vfx.gd` ganhou `--dir=G` (o leque de inimigos vai na direção G).
`colisao-e-origem-raios.png` mostra os 4 raios × 4 direções (0°, 90°, 180°, 270°), recortados em
volta do Pokémon, no quadro mais forte de cada um.

**Checks:** 56 de 56.

**Medição** (antes = cópia de antes do T1; o T1 não mudou o tempo; alternando na mesma sessão; na
tomada):

| caso | r1 | r2 | r3 | média |
| --- | --- | --- | --- | --- |
| referência antes | 10,00 | 9,81 | 9,80 | 9,87 |
| referência depois | 9,83 | 9,85 | 9,77 | 9,82 |
| Squirtle, Água, antes | 10,56 | 10,58 | 10,48 | 10,54 |
| Squirtle, Água, depois | 10,75 | 10,52 | 10,75 | 10,67 |

- **Tempo de quadro:** a referência ficou em −0,05 ms e o Squirtle em +0,13 ms, dentro da meta de
  +0,3 ms. O Squirtle paga as gotas e a névoa da boca a cada Hidrobomba e o `flare` nos shaders.
- **Mortes e nós:** iguais antes e depois e entre rodadas.

**Não verificado:**
- Mirando para cima, o raio começa no alto da cabeça e é desenhado por cima do sprite. Não testei
  pôr o começo atrás do Pokémon.
- A boca é a mesma para todos os Pokémon (`BODY_R` + 4). Nos sprites com focinho mais longo, o raio
  pode começar um pouco dentro da cabeça.
- Ice Beam, Flash Cannon e Dragon Rage seguem com a linha provisória, que agora também começa na
  boca.

### T3 — cipós (2026-12-01) ✅

**Origem** (`area_system.gd`, `_vine_whip`):
- O desenho de cada cipó sai de `VINE_FRONT` = 6 px à frente do centro e `VINE_SIDE` = 9 px para o
  seu lado.
- A componente de profundidade (y da perpendicular) é achatada pela metade, como o chão visto de
  cima.
- A ponta usa o mesmo achatamento.
  - Primeira tentativa: só a origem achatada. Mirando para o lado, a ponta seguia a separação do
    acerto (~33 px na vertical), e os cipós abriam em V na tela, um alto e outro baixo.
  - Agora correm quase paralelos, um um pouco atrás do outro.
- **Acerto:** não mudou. Os dois segmentos `a → b` do web (`off = 6 + w × 0,3`, abertura 6 px)
  continuam, e os checks de área passam sem mudar números.

**Atrás do sprite:**
- Camada nova do FireFx: `G_VINE_BACK`, a 21, com o shader `fx_grass` e z −1, acima do chão e
  abaixo do Pokémon.
- O cipó cuja saída fica atrás do pé (y menor) vai nela.
- Mirando para cima ou para baixo, as saídas ficam lado a lado e os dois vão na camada da frente.

**Chicote** (`fx_grass`, modo 0):
- O cipó sai arqueado para fora. `extra` = lado ±1, e os dois se espelham.
- Uma onda corre da base à ponta.
- No estalo (35–50% da vida), o cipó fica quase reto. Depois recolhe da ponta para a base com um
  arco leve.
- As folhinhas e o estalo em estrela na ponta continuam.

**Capturas:** `colisao-e-origem-cipos.png` mostra o Bulbasaur mirando a 0°, 90°, 180° e 270°, com 5
quadros seguidos (a cada 2) de uma lançada.
- **Na ferramenta:** a primeira lançada sai antes de os inimigos aparecerem, com a mira padrão. O
  quadro usa a lançada seguinte.

**Checks:** 56 de 56.

**Medição** (antes = cópia de antes do T1; Bulbasaur com os 10 de Planta no lugar do Squirtle, porque
é ele quem usa o Chicote de Vinha; na tomada):

| caso | r1 | r2 | r3 | média |
| --- | --- | --- | --- | --- |
| referência antes | 9,78 | 9,66 | 9,90 | 9,78 |
| referência depois | 9,82 | 9,94 | 9,93 | 9,90 |
| Bulbasaur, Planta, antes | 10,43 | 10,38 | 10,17 | 10,33 |
| Bulbasaur, Planta, depois | 10,35 | 10,27 | 10,37 | 10,33 |

- **Tempo de quadro:** a referência ficou em +0,12 ms e o Bulbasaur em +0,00 ms, dentro da meta.
- **Nós:** +1 em todos os casos (o nó da camada nova).
- **Mortes:** iguais antes e depois e entre rodadas.

**Não verificado:**
- A profundidade com o Bulbasaur andando: as capturas são com ele parado.
- Inimigos no caminho do cipó de trás: a camada −1 fica atrás de todos os personagens, não só do
  Pokémon. Um inimigo que o cipó de trás atravessa é desenhado por cima dele, mesmo estando mais
  perto da câmera que o cipó.

### T4 — verificação (2026-12-01) ✅

**Captura do choque:**
- Um script temporário (já apagado) pôs o Squirtle a 90 px de um tronco e de um muro e disparou Jato
  d'Água: `colisao-e-origem-choque.png`.
- No tronco, o tiro some no pé da árvore e as gotas espirram ali. No muro, igual.
- O tiro voa por cima da copa de outra árvore no caminho: só o tronco bloqueia, como no web.

**Achado e correção:**
- Na primeira tentativa da captura, o script não achou um tronco livre e pôs o jogador em posição
  infinita. O `_blocked` da `shot_system` leu fora do array: `int(INF)` vira índice negativo, e a
  guarda só olhava o ponto antes da origem.
- Agora `c < 0` e `r < 0` também contam como muro. No jogo não há posição infinita, mas a guarda
  custa duas comparações.
- Foi a única mudança de código do jogo depois das medições do T1–T3.

**Checks:** 56 de 56, em duas rodadas seguidas da suíte.

**Critérios de aceite:**
1. ✅ **Tiros no cenário:** `check_shot_block_t1.gd` confere três tipos de tiro: param no tronco e
   no muro e passam sobre líquido. A captura mostra o respingo.
2. ✅ **Sem custo no laço:** o teste por tiro é uma leitura na grade, sem alocação e sem função por
   árvore.
   - Referência e Squirtle a até +0,3 ms do antes: T1 +0,05 e −0,09; com os raios do T2, −0,05 e
     +0,13.
   - Bulbasaur, no T3, +0,00.
3. ✅ **Raios:** os 4 raios desenhados saem da boca e nascem finos. Os checks de área passam com os
   mesmos números de alcance e acerto. Capturas nas 4 direções: `colisao-e-origem-raios.png`.
4. ✅ **Cipós:** saem dos dois lados do corpo, e o de trás fica atrás do sprite. O acerto não mudou.
   Capturas nas 4 direções: `colisao-e-origem-cipos.png`.

**Não verificado** (repete o que ficou aberto nos passos):
- Partida manual com os três pontos em movimento.
- Raio mirando para cima: começa no alto da cabeça, desenhado por cima do sprite.
- Boca única para todos os Pokémon (`BODY_R` + 4).
- Cipó de trás atrás de inimigos que ele atravessa.
- Brasa e raios sobre líquido numa partida.
