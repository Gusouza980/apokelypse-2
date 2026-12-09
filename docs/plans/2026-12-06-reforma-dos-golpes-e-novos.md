# Plano: reforma dos golpes existentes e golpes novos com sinergia

- Data: 2026-12-06
- Estado: **substituído** por `2026-12-06-golpes-lutador.md` (o dono limitou esta sprint ao tipo Lutador, com 12 golpes
  no tipo e sinergia só entre golpes do tipo, sem texto na carta). Este plano fica só como referência de ideias
  para os outros tipos (auditoria, `move_bench`, golpes novos de Elétrico, Água etc.).
- Pedido original (dono): "aproveitar para aumentar o número de ataques", em duas frentes: (A) refatorar os ataques que já
  existem (animação, balanceamento, e evoluções que hoje são genéricas e não mudam o golpe de forma marcante) e
  (B) planejar ataques e potenciadores novos, da franquia, que combinem com o jogo (cerca de 10 a 12 no total).
  Condição: pensar nas **sinergias** entre os golpes, para o jogador montar a combinação de que mais gosta e que
  funciona no estilo dele.
- Regras que continuam: [CLAUDE.md](../../CLAUDE.md) (massa em lote, números em `data/*.json`, medir antes e depois,
  RNG com seed); todo visual vai para subagente Opus 5.5 de esforço médio (feito depois da lógica); as cartas só
  oferecem golpes do tipo do Pokémon, e a mistura de tipos vem do parceiro/companheiro (memória do dono).
- Desvio intencional do web: os golpes novos **não existem no web** e as evoluções refeitas **mudam** as do web. Os números
  novos ficam em `data/moves.json` com `_src` dizendo "desenho do port, plano 2026-12-06". O resto do jogo web segue
  como referência.

## 1. Resultado visível ao jogador

1. Cada evolução de golpe **muda como o golpe funciona**, não só o número: forma nova, comportamento novo e uma ligação
   com um estado (Queimado, Encharcado, Ancorado...). A carta de evolução explica em uma frase o que mudou.
2. A carta de nível mostra uma etiqueta **"Combina com"** (por exemplo "prepara Encharcado" / "aproveita Queimado"), e a
   página de status mostra as **sinergias ativas** do conjunto que o jogador montou.
3. Uns 12 golpes novos (8 ataques + 4 potenciadores) aparecem nas cartas dos tipos certos.
4. Animação e equilíbrio dos golpes passam por uma revisão: cada golpe mantém uma função clara (ver seção 4).

## 2. Fora de escopo

Mexer nas regras de tipos ainda provisórios (Lutador, Pedra, Dragão, Fada, Aço, Sombrio, Fantasma, Gelo) além do que
a seção 7 disser; clima; habilidades; misturar tipos no sorteio de cartas; cooperativo; novos estados de tipo
(só reaproveitamos os 9 que existem).

## 3. Onde estamos (medido nos dados, 2026-12-06)

- `data/moves.json`: 188 golpes = 148 ataques + 40 potenciadores. O jogador tem **2 vagas de ataque e 2 de
  potenciador** (`MoveBag.MAX_DMG`), mais até 2 companheiros. Isso decide tudo sobre sinergia: um "conjunto" é
  **2 ataques + 2 potenciadores** (e o que os companheiros trazem).
- Estados que já existem e podem ser "ganchos" de sinergia: Queimadura, Veneno, Encharcado, Paralisia, Drenado,
  Confusão, Cegueira, Infestação, Ancorado. (Gelo, Lutador, Pedra, Aço, Fada, Sombrio e Dragão ainda não têm estado.)
- **Evoluções só de número:** 40 dos 148 ataques têm `evo_mods` que só mexem em dano, quantidade, perfuração, tamanho,
  área ou recarga. Por tipo (genéricas / total): Inseto 9/9, Sombrio 5/5, Elétrico 4/5, Lutador 4/5, Pedra 4/5,
  Gelo 4/5, Planta 4/10, Água 3/8, Terra 1/13, Normal 1/13, Psíquico 1/11. Fogo, Veneno, Voador, Dragão, Fada, Aço e
  Fantasma já têm regra própria em todos. **Entre os tipos que já têm mecânica completa, os mais pobres são Inseto,
  Elétrico, Planta e Água.** (Lista dos 40 no Registro, T0.)
- As evoluções com regra própria também podem ser fracas ("+1 estrela de fogo", "+2 gotas"). A auditoria da T0 dá uma
  nota a cada uma (seção 4.2), em vez de eu supor.
- Equilíbrio: o bot mostra que um Pokémon de Terra rende igual ou menos que antes de portar as regras do web (T6 de
  Terra), e que o resultado varia muito por semente. Não há hoje uma tabela de "quanto cada golpe rende sozinho".

## 4. Frente A: refatorar os golpes existentes

### 4.1 Regra de uma evolução boa (o que a T0 vai cobrar de cada golpe)

Toda evolução precisa de **os três**:
1. **Muda a forma ou o comportamento** de forma visível (um golpe novo dentro do golpe), não só `×dano`.
2. **Tem uma ligação com um estado ou com outro golpe** (aplica, aproveita ou detona).
3. **Escolhe um papel** de sinergia (seção 5): Aplicar, Aproveitar, Detonar ou Amplificar.

Exemplos do que muda, para calibrar (a proposta fica no plano de cada tipo, com aprovação do dono):
- Bolha (Água): hoje evolui só com mais área. Passa a deixar bolhas **paradas** que estouram quando um inimigo
  Encharcado encosta (Aproveita Encharcado).
- Choque do Trovão (Elétrico): hoje `×1,8 dano, +2 projéteis`. Passa a **saltar** de inimigo Paralisado para
  Paralisado (Detona Paralisia).
- Picada (Inseto): hoje `×1,9 dano, 360°`. Passa a **marcar** o inimigo e, ao morrer marcado, soltar um enxame que
  infesta os vizinhos (Aplica Infestação).

### 4.2 Auditoria e balanceamento (T0)

- Tabela dos 148 ataques com: papel hoje, estados que aplica/lê, nota da evolução (0 a 3 pelos três critérios da 4.1),
  nota visual (feito, forma desenhada, provisório) e **rendimento sozinho**.
- Ferramenta nova `tools/move_bench.gd`: roda cada golpe sozinho em `stress_horde` determinístico (mesma seed, nível 1,
  nível máximo e evoluído) e imprime dano por segundo e abates. Meta de faixa: dentro de **±30% da mediana do mesmo
  papel** (golpe de área, de alvo, de controle...). Fora da faixa entra na lista de ajuste. (Proposta; o dono pode
  mudar a faixa.)
- Balanceamento é feito **depois** da evolução nova, porque a evolução muda o rendimento.

### 4.3 Animação

Cada golpe cujo comportamento mudar na evolução ganha o visual novo por subagente (Opus 5.5, esforço médio), com folha
de capturas. Golpes cuja forma não muda só passam por polimento se a nota visual for baixa (a T0 diz quais).

## 5. Sinergias

A ideia central: **cada golpe declara o que faz com os estados**, e o jogo usa isso para sugerir e mostrar.

### 5.1 Quatro papéis

| Papel | O que faz | Exemplo |
| --- | --- | --- |
| **Aplicar** | cria ou espalha um estado em muitos inimigos | Semente Sanguessuga: Drenado em área |
| **Aproveitar** | rende mais quando o alvo tem o estado | Encharcado ×1,48 em dano Elétrico (já existe) |
| **Detonar** | **consome** o estado e dá um estouro maior | Chamas Intensas: consome Queimadura e explode |
| **Amplificar** | potenciador que torna o papel acima mais forte | Dilúvio Iônico: Paralisia acumula mais rápido |

Um bom conjunto de 2 ataques + 2 potenciadores fecha um **ciclo**: aplica, aproveita ou detona, e amplifica. Por
isso, cada tipo com estado ganha pelo menos **um golpe de cada papel** (os golpes novos fecham as lacunas).

### 5.2 Onde a sinergia acontece, já que as cartas são só do tipo do Pokémon

1. **Dentro do tipo:** os papéis acima (principal).
2. **Pokémon de dois tipos:** o segundo tipo oferece cartas do outro lado do ciclo.
3. **Companheiros (parceiro):** o golpe do companheiro **aplica** o estado e o do jogador **aproveita**. É o único
   lugar onde os tipos se misturam (decisão do dono), então os golpes novos de Água/Elétrico servem de ponte.

### 5.3 O que o jogador vê

- **Etiqueta nas cartas:** "Aplica Encharcado", "Aproveita Queimado", "Detona Veneno", "Amplifica Paralisia". Quando
  o conjunto atual já tem um par, a carta mostra "Combina com [golpe]" em destaque.
- **Página de status:** bloco "Sinergias ativas" com os pares formados e o ganho.
- **Dados:** cada golpe ganha `tags: { applies: [...], reads: [...], detonates: [...], amp: [...] }` em `data/moves.json`,
  lidas uma vez no carregamento. O peso da carta pode subir um pouco quando fecha uma sinergia (Q3, proposta: ×1,5).

### 5.4 Arquétipos que o conjunto de golpes deve permitir (um por tipo com estado)

| Tipo | Arquétipo A | Arquétipo B |
| --- | --- | --- |
| Fogo | Queimadura espalhada (Incêndio) | Estouro: acumular e detonar |
| Água | Encharcar tudo e apoiar parceiro Elétrico | Controle: empurrar e arrastar |
| Elétrico | Paralisia em cadeia | Raios pesados sobre alvos marcados |
| Planta | Dreno e cura constante | Semeadura e área |
| Veneno | Veneno espalhado | Acumular e detonar |
| Psíquico | Confusão em massa | Alvo único que "come" a confusão |
| Inseto | Enxame (Infestação) | Marca e investida |
| Voador | Cegar e aproveitar crítico | Empurrar e controlar espaço |
| Terra | Prender (Ancorado) e esmagar | Terreno que domina o chão |

## 6. Frente B: golpes novos (cerca de 12)

Proposta inicial (8 ataques + 4 potenciadores). Todos usam estados que já existem; o desenho final de cada um é
aprovado na fatia do tipo.

### Ataques

| Golpe (franquia) | Tipo | Papel | Ideia |
| --- | --- | --- | --- |
| Trovão (`thunder`) | Elétrico | Aproveitar/Detonar | Raio marcado no chão que cai após ~0,6 s; **dobra** em Paralisado e ×(Encharcado) |
| Surfe (`surf`) | Água | Aplicar | Onda larga que varre em linha, molha e empurra; ponte para parceiro Elétrico |
| Chama Intensa (`fire-blast`) | Fogo | Detonar | Bola grande que consome as Queimaduras do alvo e vizinhos e explode proporcional a elas |
| Lixo Tóxico (`gunk-shot`) | Veneno | Detonar | Projétil pesado que consome o Veneno acumulado e estoura em poças |
| Semente Sanguessuga (`leech-seed`) | Planta | Aplicar | Planta Drenado em vários inimigos de uma vez; cura o jogador |
| Comer Sonhos (`dream-eater`) | Psíquico | Detonar | Golpe de alvo que rende muito em Confuso e cura o jogador |
| Vampirismo (`leech-life`) | Inseto | Aplicar/Aproveitar | Mordida que passa Infestação adiante e cura; rende mais em infestados |
| Bico Broca (`drill-peck`) | Voador | Aproveitar | Investida em linha que rende mais em Cego e dá crítico garantido neles |

### Potenciadores

| Golpe | Tipo | Papel | Ideia |
| --- | --- | --- | --- |
| Concentração (`focus-energy`) | Normal | Amplificar | Aura de equipe: +chance e +dano de crítico (liga com Bico Broca e Cegueira) |
| Encharcar (`soak`) | Água | Amplificar | Aura: **todos os seus golpes**, de qualquer tipo, molham (liga com companheiro Elétrico) |
| Gás Venenoso (`poison-gas`) | Veneno | Amplificar | Aura que envenena quem chega perto, abastecendo os detonadores |
| Dilúvio Iônico (`ion-deluge`) | Elétrico | Amplificar | Aura: Paralisia acumula mais rápido e dura mais |

Números: desenho do port. Cada golpe entra com a escada de 4 melhorias + evolução com identidade (regra da 4.1).

## 7. Passos (cada fatia: plano na pasta, aprovação, "Seguir com Tn", registro, suíte e save intacto)

- **T0 — Auditoria e ferramenta:** lista dos 40 evoluções só de número; nota de cada evolução e do visual;
  `tools/move_bench.gd` com a tabela de rendimento sozinho; metas de faixa. Entrega: `docs/ataques-auditoria.md`.
- **T1 — Base de sinergia:** `tags` nos 188 golpes (dados), etiqueta nas cartas, bloco "Sinergias ativas", peso da carta.
  Sem golpe novo ainda. Check que lê as tags e confere que cada tipo com estado tem os papéis cobertos.
- **T2 — Piloto: Elétrico** (4 de 5 evoluções genéricas, Paralisia pronta): refazer evoluções, Trovão, Dilúvio Iônico,
  equilíbrio e visual. Vale como modelo para os demais.
- **T3 — Água** (com Surfe e Encharcar; ponte com Elétrico).
- **T4 — Inseto** (9/9 genéricas; Vampirismo).
- **T5 — Planta** (Semente Sanguessuga) e **T6 — Fogo** (Chama Intensa).
- **T7 — Veneno** (Lixo Tóxico, Gás Venenoso), **T8 — Psíquico** (Comer Sonhos), **T9 — Voador** (Bico Broca),
  **T10 — Normal** (Concentração e 1 evolução) e **T11 — Terra** (revisão com o bot).
- **T12 — Fechamento:** equilíbrio final com a ferramenta, bot de várias sementes e conjuntos de teste (um por
  arquétipo da 5.4), docs `ataques-mapa.md` e `ataques-sem-animacao.md`.

Cada fatia de tipo faz, na ordem: lógica (evoluções e golpes novos) → check → desempenho → visual por subagente →
equilíbrio medido → registro. Os tipos provisórios (Lutador, Pedra, Dragão...) seguem o roteiro antigo, mas já com a
regra da 4.1 e os papéis da 5.1 quando chegar a vez deles.

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — "10~12 no total":** entendi 10 a 12 golpes **novos no jogo todo** (8 ataques + 4 potenciadores aqui).
  Se for 10 a 12 **por tipo**, o plano cresce para 100+ golpes e vira várias fases. *Proposta: o total do jogo.*
- **Q2 — Alcance da refatoração:** só os 10 tipos que já têm mecânica completa (Fogo, Água, Planta, Elétrico, Normal,
  Psíquico, Veneno, Voador, Inseto, Terra), ficando os 8 provisórios para a vez deles. *Proposta: assim.*
- **Q3 — Sinergia:** a carta que fecha um par com o conjunto atual aparece mais (×1,5)? *Proposta: sim, leve.*
- **Q4 — Faixa de equilíbrio:** ±30% da mediana do papel. *Proposta: assim; ajusto depois de ver a tabela da T0.*
- **Q5 — Ordem:** começar por Elétrico (piloto) e depois Água, Inseto. *Proposta: assim.*
- **Q6 — Evoluções já com regra própria** (por exemplo as de Fogo): a T0 só as marca; mexo nelas só se a nota for
  baixa e **com a sua aprovação por tipo**. *Proposta: assim.*

## 9. Critérios de aceite

1. Todo ataque dos tipos do escopo tem evolução com os três critérios da 4.1, conferida por um check de dados e por
   um check de comportamento por golpe.
2. As 4 etiquetas de papel aparecem nas cartas e a página de status lista as sinergias ativas.
3. Cada tipo com estado tem ao menos um golpe de cada papel; os 12 golpes novos funcionam e saem nas cartas certas.
4. `tools/move_bench.gd` mostra todos os golpes do escopo dentro da faixa, ou a exceção está justificada no plano.
5. Massa em lote e sem alocação no laço quente; **60 FPS** com o conjunto mais pesado, medido antes e depois.
6. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- Aumentar o número de estados lidos por golpe pode pesar no laço quente: as tags viram `PackedInt32Array` de máscaras
  lidas no acerto, sem `Dictionary`.
- Mexer na evolução muda o equilíbrio de saves e do bot: por isso o `move_bench` vem na T0.
- O tamanho: são ~12 fatias. Cada uma entrega jogável, e dá para parar depois do piloto.

## 11. Registro

(vazio; começa na T0)
