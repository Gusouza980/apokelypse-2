# Apokelypse 2 — regras de desenvolvimento

Port do Apokelypse web (bullet heaven, JS vanilla + Canvas 2D) para Godot 4.7, renderer
**GL Compatibility**. Jogo de referência: `/home/gustavo/Work/personal/apokelypse`
(GitHub `Gusouza980/apokelypse`). O objetivo é ganhar efeitos visuais e animação, sem perder
desempenho com hordas grandes.

Para criar, reformular ou revisar mapas, fases e arenas, consulte a skill
[criar-mapa](.agents/skills/criar-mapa/SKILL.md) antes de planejar ou editar.

Estas regras valem para todo código, cena e plano deste repositório. Quando uma regra for
quebrada de propósito, registre o motivo no plano da fatia ou num comentário curto no código.

---

## 1. Desempenho: entidades em massa não são nós

Um bullet heaven vive de quantidade. Um `Node` com `Area2D`/`CharacterBody2D` por inimigo
ou projétil trava o jogo com algumas centenas deles. Por isso:

### 1.1 O que é "massa" e o que pode ser nó
- **Massa** (sistema em lote, sem nó por entidade): inimigos comuns da horda, projéteis do
  jogador e dos inimigos, gemas de XP, pickups numerosos, faíscas e números de dano.
- **Pode ser nó**: jogador, chefes e legendários, portais, altares, baús e outras peças únicas
  do mapa, VFX únicos (cinemáticas, evolução) e toda a UI.
- Na dúvida, pergunte: "pode haver mais de ~50 disso na tela ao mesmo tempo?" Se sim, é massa.

### 1.2 Como um sistema em lote é feito
- Estado em **arrays paralelos tipados** (struct-of-arrays): `PackedVector2Array` para
  posição e velocidade, `PackedFloat32Array` para vida e tempo, `PackedInt32Array` para tipo e
  flags. Nada de um `Dictionary` ou `Object` por entidade.
- **Um** `_physics_process` por sistema percorre todas as entidades. Entidades não têm
  `_process` próprio.
- Desenho em lote: `MultiMeshInstance2D` (preferido para sprites iguais) ou um único `_draw`
  por sistema. Nunca um `Sprite2D` por projétil.
- **Pool com capacidade fixa**: remover = trocar com o último ativo e decrementar o contador
  (swap-remove). Nada de `instantiate()` e `queue_free()` no meio da partida para entidades
  em massa.

### 1.3 Colisão
- Colisão de massa usa **grade espacial** própria (hash por célula), reconstruída ou
  atualizada a cada tick. Consultas só nas células vizinhas.
- Compare **distâncias ao quadrado** (`distance_squared_to`), sem `sqrt` no laço.
- Muros e terreno: consultar a grade do mapa (`walk_grid.bin`, flow field), não raycast de
  física por projétil.
- O motor de física do Godot só para os poucos nós da seção 1.1, se valer a pena.

### 1.4 Laço quente (código executado por entidade por tick)
- GDScript **sempre com tipos estáticos** (`var x: float`, `func f(a: Vector2) -> void`).
  Isso deixa o código mais rápido e pega erros cedo.
- Zero alocação: não criar `Array`, `Dictionary`, `String`, `Callable` nem lambdas dentro do
  laço. Pré-aloque buffers e reutilize.
- Sem `get_node`, `$`, `find_child`, sinais ou `call_deferred` dentro do laço. Guarde
  referências em `@onready` ou em variáveis.
- Lógica de jogo em passo fixo (`_physics_process`). O visual pode interpolar em `_process`.

### 1.5 Efeitos visuais
- Volume de partículas: `GPUParticles2D` ou shaders. Use `CPUParticles2D` só quando precisar
  de lógica por partícula.
- Shaders devem funcionar no **GL Compatibility** (sem compute shaders nem recursos
  exclusivos do Forward+/Mobile).
- Evite empilhar muitos `BackBufferCopy` e materiais de tela cheia. Cada um custa uma passada.

### 1.6 Medir, não supor
- Meta de referência: **60 FPS estáveis com ~1000 inimigos e ~2000 projéteis** na tela,
  em hardware médio. Ajuste a meta aqui quando for definida uma melhor.
- Toda mudança que mexe em sistema de massa ou adiciona VFX pesado deve ser medida antes e
  depois (profiler e monitores do Godot, ou o `dev_panel`) com a cena de estresse/arena de
  teste. Registre os números no plano da fatia.
- Otimização sem número é palpite. Não complique código sem medição que justifique.
- Medição só vale se for **determinística**: rodar `scenes/stress_horde.tscn` com
  `--fixed-fps 60` (simulação em passo fixo, mesma seed). Sem isso, mortes, bombas e gemas
  variam entre execuções, e diferenças de 5–7 ms aparecem só por acaso. Confira se a contagem
  de nós bate entre execuções repetidas e rode cada caso pelo menos duas vezes. Na NVIDIA/Linux,
  use também `__GL_SYNC_TO_VBLANK=0` e `--disable-vsync`.

---

## 2. Port: fatias jogáveis, não tradução 1:1

### 2.1 Fatias
- Cada passo é uma **fatia vertical jogável** com plano em `docs/plans/AAAA-MM-DD-nome.md`,
  contendo: pedido original, resultado visível ao jogador, fora de escopo, contexto do jogo web
  (com arquivos e números), passos e critérios de aceite.
- Uma fatia só começa depois que a anterior cumpre seus critérios de aceite.
- Não portar arquivo por arquivo do JS. Porta-se a **mecânica**, reescrita do jeito do Godot
  e dentro das regras da seção 1.

### 2.2 Fidelidade ao jogo web
- Antes de portar uma mecânica, **ler o código original** no repositório de referência e
  anotar no plano os números reais (cooldown, velocidade, raio, vida, fórmulas) com o arquivo
  de origem. Não chutar valores.
- O comportamento deve bater com o web, salvo desvio **intencional e documentado** no plano
  (por exemplo, para aproveitar shader ou animação do Godot).
- Conversão de unidades: no web, `PX = 2` (1 px de arte = 2 px de mundo) e `d` das folhas
  está em 1/60 s. Mantenha essas conversões explícitas, sem números mágicos.

### 2.3 Dados como fonte de verdade
- Números de balanceamento (Pokémon, golpes, habilidades, evoluções, spawn, XP) ficam em
  `data/*.json`, **não** espalhados em scripts. Scripts leem os dados.
- O formato dos JSON segue o do jogo web sempre que possível, para que balanceamento e
  ferramentas sigam compartilháveis entre as duas versões.
- Dados são carregados e convertidos para estruturas tipadas **uma vez** (no carregamento),
  nunca consultados como `Dictionary` dentro do laço quente.

### 2.4 Fora de escopo até decisão explícita do dono
- Firebase, contas, ranking online, cooperativo, PWA, i18n do site, changelog e integrações
  externas. Não comece nada disso sem pedido.

---

## 3. Qualidade e assertividade

- **Determinismo**: aleatoriedade de gameplay usa RNG com seed (`RandomNumberGenerator` ou o
  hash portado em `pmd_hash.gd`). Assim, bugs e testes de desempenho podem ser reproduzidos.
- **Um sistema, uma responsabilidade**: spawn, movimento, colisão, dano e desenho podem
  compartilhar arrays, mas a lógica de cada um fica legível e separada.
- **Sem código morto nem duplicado**: antes de criar um script, veja se já existe um sistema
  que resolve (ex.: `generic_move.gd`, `move_bag.gd`, `flow_field.gd`).
- **Verificar antes de dizer que terminou**: os scripts precisam carregar sem erros no Godot
  4.7, e cada critério de aceite do plano precisa ser conferido. O que não pôde ser verificado
  deve ser dito explicitamente.
- **Rodar os checks (`tools/run_checks.sh`)**: em paralelo e com save isolado (a suíte inteira, ~200 checks, leva ~2 min).
  No dia a dia rode só os checks da área que mudou (`tools/run_checks.sh chests specials`); a suíte inteira, sem
  filtro, fica para fechar a fatia. Estresse (`--fixed-fps 60`) só quando mexe em sistema de massa ou VFX pesado;
  bot só quando mexe em equilíbrio. O que falha em paralelo é refeito em série pelo próprio script.
- Nomes de arquivos e funções em inglês `snake_case` (padrão GDScript). Planos e documentação
  em português.
