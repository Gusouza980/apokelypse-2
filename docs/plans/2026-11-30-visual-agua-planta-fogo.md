# Plano: visual novo de Água, Planta e Fogo

- Data: 2026-11-30
- Pedido original (dono): "Próxima fatia". Entre as opções, o dono escolheu
  **Visual novo: Água, Planta e Fogo**. Isso leva aos golpes desses três tipos o estilo aprovado na
  fatia Golpes Elétrico e Normal (seção 8 de `2026-11-30-golpes-eletrico-normal.md`): "animações
  mais realistas, que condizem mais com o que é o ataque", usando o poder do Godot, sem copiar o
  desenho do web.

## Resultado visível ao jogador

- **Squirtle e Bulbasaur:** os 18 golpes de Água e Planta ganham animação própria. Água tem gotas
  de verdade, que caem, respingam e molham o chão. Planta tem folhas que voam girando, terra que
  sobe e luz verde. O Pokémon se mexe no golpe.
- **Charmander:** o fogo continua com o visual feito no Godot, que o dono já aprovou. Ele passa a
  usar as peças novas:
  - luz no chão e no ar;
  - tremor nos golpes pesados;
  - avanço e recuo do corpo;
  - faíscas e brasas no sistema de partículas novo.
- **Desempenho:** igual. Cada linha de Pokémon fica no custo da referência, medido na mesma sessão.

## Fora de escopo

- **Mecânica, dano, alcance e números:** não mudam. É só visual; os checks de mecânica continuam
  passando sem mudar nada.
- **Golpes de outros tipos.** Os 6 `normalOnly` e a Substituição ficam para a fatia de Pokémon
  Normal.
- **Evoluções com desenho próprio:** usam o visual base com os números evoluídos, como hoje.
- **O fator de área do jogador em `melee`, `beam`, `jet` e `dash`.** É um achado da fatia anterior
  e espera decisão do dono.

Regras: `CLAUDE.md` 1.2 e 1.4 (efeitos em lote, sem alocar no laço), 1.5 (GL Compatibility), 1.6
(medir antes e depois) e 2.2. O desvio do desenho do web é intencional, pedido pelo dono.

## 1. O que existe hoje

**Peças da fatia anterior, prontas para reusar:**

| peça | arquivo | o que faz |
| --- | --- | --- |
| partículas em lote | `scripts/fx_particles.gd` | faísca, detrito, poeira, brasa; CPU + MultiMesh (o GL Compatibility não emite `GPUParticles2D` à mão) |
| luz | `shaders/fx_glow.gdshader` (camadas do `FireFx`) | clarão, luz no chão, brilho que cresce, faixa; 5 cores |
| efeitos com atraso | `FireFx.spawn(..., delay)` | sequências (saltos, aterrissagem) |
| tremor | `camera_follow.gd` `kick_in` | tranco que decai |
| corpo | `charmander.gd` `pose()`, `afterimage()` | avanço, pulo, recuo, giro, cópias fantasmas |

**Água** (8 golpes), hoje desenhada como cópia do web:
- visuais de tiro 1, 2 e 3 no `shot_blob.gdshader`;
- `W_SPLASH`, `W_POP`, `W_BEAM`, `W_JET`, `W_BLADE` e `W_WHIRL` no `fx_water.gdshader`.

| golpe | kind | desenho atual |
| --- | --- | --- |
| Jato d'Água | projectile | gota + respingo |
| Bolha | nova | bolha + estouro |
| Hidrobomba | beam | coluna com espuma + respingo |
| Raio de Bolhas | jet | cone de bolhas |
| Hidrocorte | melee | lâmina em arco |
| Bolha Saltitante | bounce | bolha + estouro |
| Shuriken d'Água | projectile | estrela + respingo |
| Redemoinho | vortex | funil no chão |

**Planta** (10 golpes), também cópia do web:
- visuais 4 a 8 no `shot_blob`;
- `G_VINE`, `G_STORM`, `G_DRAIN`, `G_POLLEN`, `G_ENERGY`, `G_SUN`, `G_CHARGE`, `G_TRAIL` e `G_BURST`
  no `fx_grass.gdshader`.

| golpe | kind | desenho atual |
| --- | --- | --- |
| Chicote de Vinha | melee | dois cipós que estalam |
| Folha Navalha | projectile | folha |
| Tempestade de Folhas | aura | anel de folhas |
| Gigadreno | aura | anel que puxa |
| Bomba de Sementes | projectile (blast) | semente + nuvem de pólen |
| Bola de Energia | homing | orbe + clarão |
| Raio Solar | charge | halo de carga + raio dourado |
| Tornado de Folhas | projectile | redemoinho de folhas |
| Semente Metralhadora | projectile | semente pequena |
| Abrir Caminho | dash | grama pisada + estouro |

**Fogo** (10 golpes): visual próprio do Godot, das fatias `2026-11-29-vfx-fogo.md` e
`2026-11-29-vfx-fogo-golpes.md`.
- O estilo é fogo procedural suave, não pixel art, por pedido do dono naquelas fatias.
- Brasa, Lança-chamas e Giro de Fogo têm nós próprios. Os outros 7 golpes usam o `FireFx`.
- `pixel_sparks.gd` ainda solta as faíscas da Brasa com um `Dictionary` por partícula, limitado a
  80. Isso quebra a `CLAUDE.md` 1.2.

## 2. Decisões técnicas

- **Partículas novas** no `fx_particles.gd`, sem nó por efeito:
  - **gota:** azul, cai e respinga em gotinhas menores ao bater no chão;
  - **folha:** gira e balança enquanto cai devagar, em dois tons de verde;
  - **partícula de vida:** verde clara, vai até um ponto (Gigadreno puxando para o Pokémon).
- **Marcas no chão** numa camada do `FireFx` abaixo dos personagens, que somem devagar:
  - chão molhado: mancha escura que seca da borda para o centro;
  - grama pisada: lâminas deitadas na direção do avanço;
  - terra revirada: Bomba de Sementes.
- **Água sem brilho aditivo:** água não emite luz. O brilho vem de reflexo (pontos brancos, borda
  clara) e de transparência. A luz aditiva fica para Planta (sol, energia) e Fogo.
- **Pixel art animado** em Água e Planta, como Elétrico e Normal: células de 2 px nos shaders,
  partículas em blocos.
- **Os desenhos copiados do web** (`fx_water` e `fx_grass`, visuais de tiro 1–8) são substituídos
  ou refeitos. O que não for mais usado sai, como no T3b anterior.

## 3. Golpe a golpe (proposta)

### Água

| golpe | animação |
| --- | --- |
| Jato d'Água | Gota alongada que voa tremendo, soltando borrifo fino. No impacto: coroa de gotas que sobe e cai respingando, e mancha molhada no chão. |
| Bolha | Bolhas que tremem e se deformam no voo, com reflexo que corre na borda. Ao estourar: película que se rasga e gotículas. |
| Hidrobomba | O Pokémon recua. Torrente grossa que escorre da boca até a ponta, com espuma nas bordas e névoa. Na ponta, um leque de borrifo. Rastro molhado no chão e tremor. |
| Raio de Bolhas | Fluxo de bolhas de tamanhos variados que sobem um pouco e estouram no fim do jato. |
| Hidrocorte | O Pokémon avança. Lâmina de água varre o arco e solta gotas pela tangente. |
| Bolha Saltitante | Bolha que achata ao quicar e solta gotas a cada quique. |
| Shuriken d'Água | Estrela que gira deixando névoa e se desfaz em gotas no impacto. |
| Redemoinho | Redemoinho no chão com espuma girando e escurecendo o centro. Borrifo nos inimigos puxados. Chão molhado ao sumir. |

### Planta

| golpe | animação |
| --- | --- |
| Chicote de Vinha | O cipó sai ondulando, estala na ponta (estalo com folhas soltas) e recolhe. |
| Folha Navalha | Folhas que giram no voo com rastro de folhinhas; no acerto, a folha corta e cai rodopiando. |
| Tempestade de Folhas | Espiral de folhas saindo do Pokémon e voando para fora, com vento. |
| Gigadreno | Partículas de vida saem dos atingidos e voam até o Pokémon, que brilha verde ao recebê-las. |
| Bomba de Sementes | Semente que gira no voo. Na explosão: nuvem de pólen, terra revirada no chão e torrões que caem. |
| Bola de Energia | Orbe verde com luz própria e motas girando em volta. Estouro com clarão e motas que se espalham. |
| Raio Solar | Carga: luz do sol desce sobre o Pokémon e motas douradas se juntam. Disparo: raio dourado com luz, partículas de luz e tremor. |
| Tornado de Folhas | Ciclone de folhas que gira e arrasta folhas pelo caminho. |
| Semente Metralhadora | Sementes rápidas, com um pouco de poeira em cada acerto. |
| Abrir Caminho | O Pokémon avança deixando grama pisada e folhas no ar. No fim, um tufo de grama explode. |

### Fogo: integração

| golpe | o que entra |
| --- | --- |
| Brasa | Faíscas no sistema novo (sai o `pixel_sparks.gd`), luz no chão no impacto. |
| Lança-chamas | Luz no chão ao longo do jato, brasas no sistema novo. |
| Giro de Fogo | Luz no chão em volta. |
| Onda de Calor | Luz no chão no anel. |
| Ataque de Chamas | Cópias fantasmas do Pokémon e poeira na saída. |
| Soco de Fogo | Avanço do corpo, clarão e faíscas no punho. |
| Erupção | Tremor na queda de cada rocha, detritos e luz no chão da explosão. |
| Superaquecimento | Recuo do corpo, tremor e luz forte. |
| Fogo-fátuo, Roda de Fogo | Luz azul ou laranja no chão. |

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 ✅ | Base | partículas gota, folha e vida; marcas no chão (molhado, grama pisada, terra); `pixel_sparks.gd` para o sistema novo; medição "antes" |
| T2 ✅ | Água | os 8 golpes, capturas, medição com o Squirtle |
| T3 ✅ | Planta | os 10 golpes, capturas, medição com o Bulbasaur |
| T4 ✅ | Fogo | integração dos 10 golpes, medição com o Charmander |
| T5 ✅ | Verificação | checks, estresse das três linhas, capturas, critérios, limpeza do que ficou sem uso |

## 5. Medição

- `stress_horde` 1000 + fogo, `--fixed-fps 60`, `--disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, na
  tomada, GPU livre, 3 execuções por caso.
- Casos:
  - Charmander de referência;
  - Squirtle (`--dex=7`) com os 8 de Água;
  - Bulbasaur (`--dex=1`) com os 10 de Planta;
  - Charmander com os golpes de Fogo.
- A referência é medida **na mesma sessão** de cada caso: a máquina muda alguns décimos ao longo do
  dia (fatia anterior, T4).

## 6. Critérios de aceite

1. Os 18 golpes de Água e Planta têm animação própria, sem o desenho copiado do web, em capturas.
2. Os golpes de Fogo usam luz, tremor e corpo onde a seção 3 diz, em capturas.
3. As partículas e marcas novas são em lote, sem nó por efeito, e não alocam no laço.
   `pixel_sparks.gd` sai.
4. Os checks de mecânica passam sem mudança (o visual não muda o jogo).
5. Squirtle, Bulbasaur e Charmander (com os golpes de Fogo) ficam no custo da sua própria base,
   medida no T1, com as mesmas mortes entre execuções. O critério foi ajustado no T1: com todos os
   golpes da lista, cada linha tem outro custo, e comparar com a referência do Charmander não faz
   sentido.

## 7. Perguntas abertas para o dono

- **Q1 — Estilo do Fogo:** manter o fogo suave que você aprovou e só integrar as peças novas, como
  o plano propõe? Ou converter também para pixel art animado, para o jogo ficar com um estilo só?
- **Q2 — Ordem:** começar pela Água (Squirtle) e depois Planta, como o plano propõe?

Respostas assumidas (o dono aprovou sem responder): **Q1** — o fogo fica suave e só ganha as peças
novas. **Q2** — Água primeiro, depois Planta.

## 8. Registro

### T1 — base (2026-11-30) ✅

**Partículas novas no `fx_particles.gd`:**
- **gota** (`DROP`): cai a 620 px/s² e estica na direção da queda. Ao bater no chão, some e
  respinga 3 gotinhas de 1,5 px; só gotas de 3 px ou mais respingam.
  - Os respingos de um quadro vão para um buffer fixo de 64 e saem depois do laço, porque o laço
    remove por troca com o último.
- **folha** (`LEAF`): cai a 50 px/s², balança de lado (140 px/s² em seno), gira e vira (o quad
  achata de 0,25 a 0,55).
- **partícula de vida** (`MOTE`): aditiva. Curva até o meio do corpo do jogador a 260 px/s, com
  giro 6/s, e some a 8 px dele.
- Desenho no `fx_particle_common.gdshaderinc`:
  - gota: disco de blocos com reflexo branco;
  - folha: oval pontuda com nervura e metade de baixo mais escura;
  - partícula de vida: cruz que pulsa.

**Marcas no chão** (`shaders/fx_marks.gdshader`, camada nova do `FireFx` em z −2):
- `M_WET`: mancha escura com borda de ruído, que seca de fora para dentro, com pontos de reflexo
  no começo;
- `M_GRASS`: lâminas deitadas no sentido do eixo do quad;
- `M_DIRT`: disco de terra com torrões e farelo em volta.

**`pixel_sparks.gd` saiu:**
- A faísca da boca na Brasa agora é uma brasa do `fx_particles.gd`.
- O nó `Sparks` saiu de `slice_clearing.tscn` (com `load_steps` acertado), e o arquivo foi
  apagado.

**Captura de teste** (cena vazia, zoom 2×): as 3 partículas e as 3 marcas aparecem como planejado.
O script temporário foi apagado.

**Achado: as medições com `--moves` não cobriam todos os golpes.**
- Na 1ª tentativa da medição "antes", o Squirtle com os 8 golpes de Água fez 27 mortes em 20 s,
  contra 8305 com 2 golpes na fatia Água e Planta.
- Causa: `stress_horde.gd` usava `MoveBag.try_add`, que para no limite de 2 golpes de dano. Só o
  1º golpe da lista entrava ao lado do inicial.
- Correção: a lista agora entra inteira, além do limite, como na ferramenta de captura. É o pior
  caso.
- A referência também muda: o Giro de Fogo, que ficava de fora, agora entra. As mortes da
  referência passam de 7647 para 7351.
- A fatia anterior recebeu uma nota de correção (o Pikachu e os Normais não tinham sido medidos com
  todos os golpes). Os números com todos os golpes estão na tabela abaixo.

**Outro cuidado de método:**
- Uma medição em segundo plano começou antes de eu terminar de editar o T1. As execuções que
  começaram depois carregaram código mudado: as contagens de nós variaram entre execuções do mesmo
  caso.
- Joguei essa medição fora e medi de novo com o T1 pronto, sem mexer em arquivos durante a medição.
- O T1 não muda o visual de Água, Planta nem Fogo (as peças novas só entram no T2–T4, e a faísca da
  Brasa é uma só por tiro). Então esta é a base de comparação dos próximos passos.

**Medição base** (na tomada, `performance`, GPU `0x1`, `stress_horde` 1000 + fogo, 20 s, 3
execuções, todos os golpes da lista):

| Caso | média | p95 | nós | mortes |
| --- | --- | --- | --- | --- |
| Charmander de referência (Brasa, Lança-chamas, Giro de Fogo) | 9,43 / 9,43 / 9,26 ms | 14,6–15,1 | 958 | 7351 |
| Squirtle com os 8 de Água | 9,97 / 9,86 / 10,04 ms | 15,3–15,7 | 1103 | 9006 |
| Bulbasaur com os 10 de Planta | 9,85 / 9,91 / 9,99 ms | 14,7–15,2 | 1350 | 7632 |
| Charmander com os 7 golpes de Fogo a mais | 10,16 / 10,15 / 9,92 ms | 15,0–15,7 | 1080 | 6345 |
| Pikachu com os 5 Elétricos | 9,53 / 9,59 / 9,51 ms | 14,5–14,7 | 1038 | 8588 |
| Charmander com os 6 Normais | 9,48 / 9,60 / 9,34 ms | 13,7–14,1 | 994 | 2568 |

- Nós e mortes são idênticos nas 3 execuções de cada caso.
- Com todos os golpes ao mesmo tempo (pior caso, além do limite real de 2 da bolsa), as linhas
  custam de 0,1 a 0,7 ms acima da referência só com os golpes de fogo do Charmander.
- **Critério 5 a partir daqui:** cada linha não pode ficar mais cara que a sua própria base acima.
  Comparar com a referência do Charmander não faz mais sentido, porque o caso tem outros golpes.

**Checks:** 48 passam.

### T2 — Água (2026-11-30) ✅

**`shaders/fx_water.gdshader` reescrito.** Desenho próprio em células de 2 px, 5 tons de azul,
sem luz aditiva:
- **modo 0 — ondas** (`W_RIPPLE`, que era `W_SPLASH`, agora na camada do chão): 3 anéis achatados
  que abrem com atraso e se quebram;
- **modo 1 — bolha que se rasga** (`W_POP`): a película vira 7 arcos que se afastam e encolhem;
- **modo 2 — torrente da Hidrobomba** (`W_BEAM`):
  - riscos claros correm da boca à ponta;
  - a largura pulsa e treme;
  - espuma ferve nas bordas;
  - a boca é mais larga e há borrifo na ponta;
- **modo 3 — fluxo de bolhas do Raio de Bolhas** (`W_JET`): bolhas de tamanhos sorteados que tremem
  e estouram perto do fim;
- **modo 4 — lâmina do Hidrocorte** (`W_BLADE`): crescente que varre o arco, com rastro que afina e
  vira espuma;
- **modo 5 — Redemoinho** (`W_WHIRL`): braços em espiral, centro fundo e espuma correndo na borda.

**Visuais de tiro no `shot_blob.gdshader`:**
- 1, Jato d'Água: gota com cabeça cheia e cauda que ondula, com gotículas atrás;
- 2, Bolha e Bolha Saltitante: película que treme, interior quase transparente, reflexo que gira;
- 3, Shuriken d'Água: cata-vento de 4 lâminas curvas e névoa.
- O quad passou a ter tamanho por visual (`LOOK_MUL`), para caber a cauda e a névoa.

**Ligação dos golpes:**

| golpe | efeito |
| --- | --- |
| Jato d'Água e Shuriken d'Água | coroa de 4 gotas que sobe e respinga no impacto; ondas e chão molhado a cada 2 impactos |
| Bolha e Bolha Saltitante | película que se rasga e 5 gotículas no fim e em cada quique |
| Hidrobomba | torrente de 0,4 s, recuo de 7 px, tremor de 3 px, leque de 12 gotas e névoa na ponta, ondas, e um rastro molhado único do pé à ponta (3 s) |
| Raio de Bolhas | fluxo de bolhas |
| Hidrocorte | avanço de 8 px; 10 gotas lançadas pela tangente do arco |
| Redemoinho | espiral; borrifo de 2 × 2 gotas na borda a cada tique; chão molhado (3,5 s) ao sumir |

**Mudanças em sistemas comuns, por causa da medição:**
- **`FireFx`:** o buffer de cada camada agora é enviado de uma vez por quadro
  (`RenderingServer.multimesh_set_buffer`), com `custom_aabb`. Antes eram duas chamadas ao
  servidor por instância, e as marcas no chão vivem segundos.
- **`fx_particles.gd`:** uma passada só (simula e escreve), e os campos fixos (cor, chão, tamanho,
  vida) são escritos só na emissão. A troca com o último leva o buffer junto.
- **Ruído:** nos shaders de água e de marcas, o ruído suave (4 hashes por pixel) virou ruído em
  blocos (1 hash).

**Medição:**
- Reduzi o volume do que não aparece no meio da horda:
  - saíram as gotas e a névoa no voo e as gotas do Raio de Bolhas;
  - o respingo caiu para 1 gotinha;
  - o impacto do Jato d'Água ficou com 4 gotas;
  - ondas e manchas só a cada 2 impactos;
  - a Hidrobomba ficou com 12 gotas;
  - a gota tem capacidade 256.
- Com o ruído das sessões, a comparação vale alternando referência e caso na mesma sessão. Pela
  diferença (Squirtle menos referência):

| versão | referência | Squirtle | diferença |
| --- | --- | --- | --- |
| base (T1, outra sessão) | 9,26–9,43 | 9,86–10,04 | 0,59 |
| 1ª versão do T2 | 9,25–9,26 | 10,26–10,28 | ~1,0 |
| sem gotas, névoa, marcas e ondas (teste) | 9,25–9,37 | 9,93–9,94 (uma de 10,26) | ~0,65 |
| **final** | 9,34 / 9,39 / 9,59 | **10,11 / 10,08 / 10,10** | **0,51–0,76** |

- Teste de partes, ligando e desligando uma por vez, na mesma sessão:
  - sem gotas e névoa: −0,25 ms;
  - sem marcas e ondas: −0,15 ms;
  - sem torrente, fluxo de bolhas e redemoinho: −0,15 ms;
  - o ruído entre duas execuções iguais foi de 0,14 ms.
- **Resultado:** a versão final fica na diferença da base, dentro do ruído, e o critério 5 vale
  para a Água. Os shaders novos custam o mesmo que os antigos (o teste "sem extras" bate com a
  base).
- Nós e mortes são idênticos em todas as execuções: 1111 e 9006.

**Achado: check intermitente.**
- `check_shots_t1` falhou uma vez no caso do Shuriken ("acertou 0 vezes") e passou nas 5 seguintes.
- Causa: o check posicionava o alvo e disparava no mesmo quadro, e a grade da horda só é refeita no
  tique.
- Correção: o disparo agora sai 3 quadros depois. São 3 porque a guarda do topo do check pula os
  quadros 1 e 2; com 2, o disparo nunca saía.
- Depois da correção, passou 5 de 5 vezes.

**Erro meu no caminho:** a primeira versão do Shuriken tinha só 2 lâminas, porque `cos(2θ)` dá
dois lóbulos na volta. Corrigido para `cos(4θ)`.

**Capturas:** `docs/plans/visual-agua-capturas.png`:
- torrente da Hidrobomba;
- rastro molhado;
- Hidrocorte;
- Shuriken d'Água e Jato d'Água;
- Bolhas e Raio de Bolhas;
- Redemoinho e o chão molhado que ele deixa;
- Jato d'Água no impacto.

**Checks:** 48 passam.

### T3 — Planta (2026-11-30) ✅

**`shaders/fx_grass.gdshader` reescrito.** Desenho próprio em células de 2 px, verdes, pólen e sol
dourado:
- **modo 0 — cipó** (`G_VINE`):
  - sai ondulando em 35% da vida, com folhinhas alternadas ao longo e borda escura;
  - estala na ponta (estrela de 6 raios) e recolhe da ponta para a base;
- **modo 1 — Tempestade de Folhas** (`G_STORM`): folhas de ~8 × 4 px em 3 braços de espiral que
  giram e se afastam, com riscos de vento;
- **modo 2 — Gigadreno** (`G_DRAIN`): anel de vida que se fecha no Pokémon, brilhos correndo para
  dentro em 8 raios e núcleo que acende no fim;
- **modo 3 — pólen** (`G_POLLEN`): 6 bolhas que incham e se desfazem em pontos;
- **modo 4 — estouro de energia** (`G_ENERGY`): anel que abre, núcleo que apaga e motas em 10 raios;
- **modo 5 — raio de sol** (`G_SUN`): núcleo branco-dourado, borda que brilha e motas correndo;
- **modo 6 — coluna de sol** (`G_CHARGE`): luz que desce do alto sobre o Pokémon durante a carga,
  abre e treme, com motas descendo e mancha clara na base;
- **modo 8 — tufo de grama** (`G_BURST`): 12 lâminas saltam, sobem e caem.
- O modo 7 (grama pisada) saiu: `G_TRAIL` deu lugar à marca `M_GRASS` do T1.

**Visuais de tiro no `shot_blob.gdshader`:**
- 4, Folha Navalha: folha que gira e vira;
- 5, Bomba de Sementes: semente que gira devagar, com broto que balança;
- 6, Semente Metralhadora: semente alongada com brilho;
- 7, Bola de Energia: orbe que pulsa, com redemoinho interno e 3 motas em órbita;
- 8, Tornado de Folhas: funil de vento e 5 folhas em órbita.
- O tamanho do quad acompanha cada visual (`LOOK_MUL`).

**Luz:** 2 cores novas no `fx_glow` — verde da vida (`LIGHT_LIFE`) e dourado do sol (`LIGHT_SUN`).

**Ligação dos golpes:**

| golpe | efeito |
| --- | --- |
| Chicote de Vinha | os dois cipós; 2 folhas soltas no estalo de cada um |
| Folha Navalha | no acerto, 2 metades de folha caem rodopiando |
| Tempestade de Folhas | espiral e 6 folhas lançadas |
| Gigadreno | anel; 2 partículas de vida de cada atingido (até 4) voam até o Pokémon; clarão verde 0,3 s depois |
| Bomba de Sementes | pólen, terra revirada no chão (3 s), 7 torrões que quicam, 2 folhas, tremor de 2 px |
| Bola de Energia | estouro, clarão verde e 5 motas |
| Raio Solar | carga: coluna de sol e brilho dourado; disparo: raio, halo dourado, clarão na boca, recuo de 6 px e tremor de 3 px |
| Tornado de Folhas | funil com folhas |
| Semente Metralhadora | 2 farelos no acerto |
| Abrir Caminho | 3 cópias fantasmas, grama pisada no chão (2,5 s), tufo e 5 folhas |

**Medição** (na tomada, `performance`, GPU `0x1`, alternando referência e caso na mesma sessão;
o T2 mostrou que o ruído entre sessões é grande):

| versão | referência | Bulbasaur | diferença |
| --- | --- | --- | --- |
| base (T1) | 9,26–9,43 | 9,85–9,99 | 0,55 |
| **T3** | 9,23 / 9,25 / 9,30 | **9,89 / 9,86 / 9,96** | **0,64** |

- A diferença sobe ~0,09 ms, dentro do ruído entre execuções iguais (0,1–0,15 ms). O critério 5
  vale para a Planta.
- Nós e mortes são idênticos: 1364 e 7632. O T3 já nasceu com as lições do T2:
  - nada de partícula a cada quadro em voo;
  - partículas poucas e só em momentos visíveis;
  - marcas no chão só em golpes de cadência baixa (Bomba de Sementes, Abrir Caminho).

**Capturas:** `docs/plans/visual-planta-capturas.png`:
- Chicote de Vinha estalando, com Folha Navalha;
- Tempestade de Folhas e Gigadreno;
- Gigadreno com o clarão verde;
- Bomba de Sementes (pólen);
- Bola de Energia e Tornado de Folhas;
- Bola de Energia no voo;
- coluna de sol;
- Raio Solar;
- Abrir Caminho com as cópias e a grama pisada.

**Checks:** 48 passam.

### T4 — Fogo (2026-11-30) ✅

O fogo suave das fatias anteriores fica (Q1). Ele ganhou as peças da fatia:

| golpe | o que entrou |
| --- | --- |
| Brasa | impacto em lote (abaixo), com luz laranja no chão |
| Lança-chamas | luz laranja ao longo do jato (0,5 s) e no chão da ponta, a cada disparo |
| Onda de Calor | luz no chão sob o anel |
| Roda de Fogo | luz no chão sob cada poça, pelo tempo da poça |
| Ataque de Chamas | 3 cópias fantasmas no caminho, poeira na largada, tremor de 2 px |
| Soco de Fogo | o corpo vai no soco (10 px), 8 faíscas e clarão no punho |
| Erupção | na queda de cada rocha: luz no chão, 8 detritos que quicam, 6 brasas e tremor de 3 px |
| Superaquecimento | recuo de 8 px, tremor de 5 px, clarão branco-quente na boca |
| Giro de Fogo e Fogo-fátuo | já tinham luz própria (`PointLight2D`); não mudaram |

**Impacto da Brasa em lote:**
- Antes, cada impacto criava **3 nós**: um clarão com tween e dois `GPUParticles2D` de uma vez só,
  com timers para apagar. Isso ia contra a `CLAUDE.md` 1.2.
- Agora:
  - o clarão é o `FLARE` do `FireFx`;
  - faíscas e fumaça vêm do `fx_particles`;
  - entrou luz no chão;
  - o Fogo-fátuo tem faíscas e luz frias, sem fumaça.
- Saíram os materiais que só esse impacto usava: `_burst_mat`, `_puff_mat` e `_wisp_burst_mat`.

**Medição** (alternando referência e caso na mesma sessão):

| versão | referência | Charmander com os 7 de Fogo | diferença |
| --- | --- | --- | --- |
| base (T1) | 9,26–9,43 | 9,92–10,16 | 0,71 |
| **T4** | 9,35 / 9,32 / 9,44 | **10,16 / 10,07 / 10,09** | **0,74** |

- Fica dentro do ruído: o critério 5 vale para o Fogo.
- Nós e mortes são idênticos entre execuções: 1083 e 6345. Os nós da referência passaram de 958
  para 970 (estáveis entre execuções).

**Achado fora do escopo:** `fire_cast.gd` `_erupt` sorteia o lugar das rochas sem alvo com
`randf()` e `randf_range()` globais, sem seed. Isso quebra a `CLAUDE.md` 3 (aleatoriedade de
gameplay com seed). Na medição não muda nada, porque a horda cheia dá alvo a todas as rochas, mas
numa partida com poucos inimigos a Erupção não é reproduzível. Vem de antes desta fatia; fica para
uma correção rápida, com decisão do dono.

**Capturas:** `docs/plans/visual-fogo-capturas.png`:
- Onda de Calor com luz no chão;
- Lança-chamas com luz;
- Ataque de Chamas;
- Soco de Fogo;
- aviso da Erupção;
- queda das rochas;
- Fogo-fátuo e Roda de Fogo;
- poças da Roda com luz;
- Erupção esfriando.

**Checks:** 48 passam.

### T5 — verificação (2026-11-30) ✅

**Código sem uso:**
- Procurei constantes, variáveis, funções e tipos do `FireFx` nos arquivos mexidos. Tudo o que esta
  fatia criou ou mudou está em uso.
- `charmander.gd` tem `SPIN_CD` e `_down_t` sem uso. São de fatias anteriores, então registro e não
  mexo.

**Checks:** **48 de 48**.

**Medição final e varredura de erros:**
- condições: na tomada, `performance`, GPU `0x1` antes e depois, `stress_horde` 1000 + fogo, 20 s,
  todos os golpes da lista;
- 3 rodadas, cada uma com os 6 casos em sequência, começando pela referência;
- `ERROR`/`WARNING` contados em cada execução.

| Caso | média (3 execuções) | nós / mortes | erros / avisos |
| --- | --- | --- | --- |
| Charmander de referência | 9,95 / 9,62 / 9,74 ms | 970 / 7351 | 0 / 0 |
| Squirtle, 8 de Água | 10,61 / 10,39 / 10,51 ms | 1111 / 9006 | 0 / 0 |
| Bulbasaur, 10 de Planta | 10,33 / 10,38 / 10,32 ms | 1364 / 7632 | 0 / 0 |
| Charmander, 7 de Fogo | 10,47 / 10,48 / 10,60 ms | 1083 / 6345 | 0 / 0 |
| Pikachu, 5 Elétricos | 9,92 / 10,05 / 9,91 ms | 1038 / 8588 | 0 / 0 |
| Charmander, 6 Normais | 10,02 / 9,97 / 9,92 ms | 991 / 2568 | 0 / 0 |

- Esta sessão foi mais lenta e mais ruidosa que as outras: a referência variou 0,33 ms entre as
  rodadas. Por isso comparo a diferença de cada caso para a média da referência (9,77) com a mesma
  diferença na base do T1.

| Caso | diferença na base (T1) | diferença agora |
| --- | --- | --- |
| Água | 0,59 | 0,73 |
| Planta | 0,55 | 0,57 |
| Fogo | 0,71 | 0,75 |
| Elétrico (fatia anterior) | 0,17 | 0,19 |
| Normal (fatia anterior) | 0,10 | 0,20 |

- Todas as diferenças ficam dentro do ruído da sessão. A da Água ficou entre 0,51 e 0,76 nas
  medições do T2.
- Nós e mortes são idênticos nas 3 execuções de cada caso. Nenhum erro ou aviso.

**Critérios de aceite:**

| # | critério | situação |
| --- | --- | --- |
| 1 | Os 18 golpes de Água e Planta têm animação própria, sem o desenho do web | ✅ `fx_water` e `fx_grass` reescritos e visuais de tiro 1–8 novos, em `visual-agua-capturas.png` e `visual-planta-capturas.png` |
| 2 | O Fogo usa luz, tremor e corpo onde a seção 3 diz | ✅ `visual-fogo-capturas.png`. Giro de Fogo e Fogo-fátuo já tinham luz própria. |
| 3 | Partículas e marcas em lote, sem nó por efeito, sem alocar no laço; `pixel_sparks.gd` sai | ✅ `fx_particles` e marcas no `FireFx` com arrays e buffer. `pixel_sparks.gd` apagado. O impacto da Brasa deixou de criar 3 nós. A alocação foi conferida lendo o código, sem monitor de memória. |
| 4 | Os checks de mecânica passam sem mudança | ✅ 48 de 48. Uma mudança em check: a correção de tempo do caso Shuriken em `check_shots_t1` (T2), que era intermitente e não tem relação com o visual. |
| 5 | Cada linha no custo da sua base, com as mesmas mortes | ✅ Tabela acima: diferenças dentro do ruído, mortes idênticas. |

**Não verificado:**
- Partida longa jogada à mão com Squirtle, Bulbasaur e Charmander.
- O visual das evoluções desses golpes: usam o desenho base, sem captura própria.

**Fatia fechada.**

**Pendências para as próximas fatias (decisão do dono):**
- `_erupt` sem seed (T4).
- `SPIN_CD` e `_down_t` sem uso no `charmander.gd`.
- Fator de área do jogador em `melee`, `beam`, `jet` e `dash` (fatia Golpes Elétrico e Normal).
- Pokémon Normal: os 6 golpes `normalOnly` e a Substituição.
