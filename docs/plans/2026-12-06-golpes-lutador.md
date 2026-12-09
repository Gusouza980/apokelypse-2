# Plano: golpes de Lutador (reforma + golpes novos + pares que combinam)

- Data: 2026-12-06
- Estado: **concluído em 2026-12-06** (T0 a T6; aprovado com as propostas Q1 a Q6).
- Pedido original (dono): "aproveitar para aumentar o número de ataques". Ajustado depois: esta sprint é **só o tipo
  Lutador** (próximo foco); ele fica com **12 golpes no total**, contando os que já existem e os novos; as **evoluções
  dos golpes que já existem são refeitas**, porque hoje são simples e pouco impactantes (devem ganhar efeitos
  adicionais, como já foi feito em Água, Fantasma e Veneno); a sinergia vale **só dentro do tipo, sem texto na carta**:
  é fazer certos ataques funcionarem bem juntos, como o Fogo Fátuo com a Brasa. Ordem e equilíbrio: decisão minha;
  o Lutador deve ficar equilibrado com os tipos já reformulados.
- Substitui o plano amplo `2026-12-06-reforma-dos-golpes-e-novos.md` (que mirava todos os tipos): as ideias gerais dele
  (auditoria e `move_bench` dos outros tipos, golpes novos de Elétrico, Água etc.) ficam guardadas para depois.
- Regras que continuam: [CLAUDE.md](../../CLAUDE.md) (massa em lote, números em `data/*.json`, RNG com seed, medir antes e
  depois) e **todo visual vai para subagente Opus 5.5 de esforço médio**, depois da lógica. Cartas só do tipo do
  Pokémon (a mistura de tipos vem do companheiro).
- Fonte do web (`origin/main`, `a31cc598`): `js/data/moves/fighting.js` (5 ataques e 2 potenciadores, **`evoMods`
  vazio**), `js/data/type-status.js` (Vulnerável, `vuln`), `js/systems/combat.js` (`dressHit`). O web **não tem
  evoluções próprias nem regra de tipo para o Lutador**: tudo o que passar disso é desenho do port, um **desvio
  intencional** (registrado em `_src` nos dados).

## 1. Resultado visível ao jogador

1. Quem joga com Lutador (Machop, Mankey, Hitmonlee, Hitmonchan, Primeape, Machamp...) tem **12 golpes** à escolha: 10
   ataques e 2 potenciadores, todos com visual próprio.
2. Cada golpe de Lutador deixa o inimigo **Vulnerável** (acumula até 8, dura 3 s): ele leva mais dano de **tudo**, inclusive
   dos companheiros. O inimigo mostra o indicador do estado.
3. Cada **evolução muda o golpe de verdade** (forma nova, segundo efeito, comportamento novo), e a carta diz em uma frase
   o que mudou.
4. Pares de golpes **se ajudam sozinhos** (seção 5): quem monta "Onda de Vácuo + Quebra-Telha", por exemplo, rende mais
   do que cada um sozinho. Nada disso aparece na carta; o jogador descobre pelo efeito na tela e pela descrição do golpe.
5. Número de dano no tom do tipo e a página de status mostra Vulnerável.

## 2. Fora de escopo

Os outros 17 tipos (a reforma dos que já estão completos fica para depois), clima, habilidades, texto de sinergia nas
cartas, mistura de tipos no sorteio, cooperativo, online. Os 8 tipos provisórios seguem o roteiro deles, cada um na sua vez.

## 3. O que existe hoje

**No Godot** (`data/moves.json`): 5 ataques + 2 potenciadores de Lutador; o visual dos 5 ataques é provisório (só o
Soco Dinâmico tem forma própria); **não existe o estado Vulnerável** (o `level_offer.gd` só o cita por id); 4 das 5
evoluções são só de número:

| Golpe | Forma | Hoje (dado do port) | Evolução hoje |
| --- | --- | --- | --- |
| Golpe de Caratê (`karate-chop`) | melee | cd 0,5 · dano 22 · raio 63 · arco 1,5 · empurra 110 | ×1,9 dano, mais alcance, 360° |
| Esfera de Aura (`aura-sphere`) | projétil teleguiado | cd 0,62 · dano 17 · vel 300 · homing 4 | ×1,8 dano, +2 projéteis, +2 perfuração |
| Chute Giratório (`rolling-kick`) | spin | cd 0,95 · dano 11 · 3 voltas · raio 60 | ×1,8 dano, +1 giro, mais raio |
| Onda de Vácuo (`vacuum-wave`) | shove | cd 1,1 · dano 17 · raio 88 · empurra 330 | ×1,8 dano, mais raio, empurra mais |
| Soco Dinâmico (`dynamic-punch`) | stun | cd 1,7 · dano 33 · raio 54 · atordoa 0,9 | ×1,8 dano, mais raio, atordoa mais |
| Fortalecer (`bulk-up`) | potenciador | +10% ataque físico, +5% defesa, 5 acúmulos, 7 s | não evolui |
| Dança da Vitória (`victory-dance`) | potenciador | +7% ataque físico, +4% defesa, +7% velocidade | não evolui |

**No web** (`type-status.js`): `vuln` = cap **8**, duração **3 s**, o dano que o inimigo recebe vale
`× (1 + 0,04 × acúmulos)` (até ×1,32), de qualquer fonte; Lutador sofre a metade dos acúmulos; o golpe de Lutador aplica
1 acúmulo por acerto. Não há dano maior em golpes de Lutador além disso.

**Base reaproveitável (do Ancorado de Terra):** `Combat.strike` já aplica estados por perfil de golpe; a horda e os nós têm
campos paralelos por estado; `Combat.read_anchor`/`Buffs` já lidam com potenciadores que dependem de estado;
`MoveBag.evolve`/`evo_mods` aceitam campos próprios lidos pelo script do golpe; `FireCast`/`AreaSystem`/`ShotSystem`
têm as primitivas de investida, jato, projétil e explosão.

## 4. Os 12 golpes (proposta; números finais saem na T0, a partir da escala dos golpes de Fogo, Água e Terra)

**Identidade do tipo:** golpe corpo a corpo, curto e **pesado**, que acumula **Vulnerável** e depois cobra: o Lutador
rende mais quanto mais o inimigo apanha. Dois golpes (Quebra-Telha e Combate Corpo a Corpo) **consomem** Vulnerável
para um estouro.

### 4.1 Os 5 que já existem (evolução refeita)

| Golpe | Na forma normal | **Evolução nova** (o que passa a acontecer) |
| --- | --- | --- |
| Golpe de Caratê | golpe seco em arco, empurra, +1 Vulnerável | **Corte Cruzado:** a cada 3º golpe sai um "X": duas ondas cortantes que atravessam a horda e dão +2 Vulnerável; o golpe normal vira duplo (ida e volta) |
| Esfera de Aura | esfera que nunca erra (teleguiada) | **Onda Certera:** ao acertar, racha em 3 esferas pequenas que caçam outros inimigos; esfera que acerta alvo com 4+ Vulnerável **sempre crita** |
| Chute Giratório | giro em volta com 3 voltas | **Patada Salto Alta:** cada volta solta um anel de choque que empurra; a última volta é um **chute descendente** que atordoa (0,5 s) quem estiver no centro |
| Onda de Vácuo | soco no ar que afasta | **Vácuo e Estouro:** em dois tempos: primeiro **puxa** todos para o centro (0,35 s), depois **estoura**, empurrando longe, +3 Vulnerável e os inimigos puxados ficam "Agrupados" (ver par P1) |
| Soco Dinâmico | soco que atordoa onde o chão avisa | **Megasoco:** deixa uma **cratera** que atordoa de novo 0,6 s depois (segundo impacto em anel maior) e solta estilhaços de chão em leque |

### 4.2 Os 5 novos (da franquia; todos de contato ou de aura, no estilo do tipo)

| Golpe | Forma | Ideia | Evolução proposta |
| --- | --- | --- | --- |
| **Soco Mach** (`mach-punch`) | investida curta | arranque rápido com soco; cd baixo; invulnerável no arranque | **Rajada Mach:** o arranque vira 3 socos em linha, cada um deixa uma onda; o último atordoa |
| **Combate Corpo a Corpo** (`close-combat`) | rajada de socos à frente por ~1,2 s | muito dano seguido; **você perde defesa** enquanto dura | **Último Soco:** termina com um soco que **consome Vulnerável** do alvo e dos próximos e estoura proporcional |
| **Explosão Focal** (`focus-blast`) | bola carregada (segura e solta) | bola lenta e grande, estoura em área | **Fragmentos de Aura:** estoura em 4 estilhaços que viram Esferas de Aura em leque (par P4) |
| **Quebra-Telha** (`brick-break`) | pancada pesada para baixo | dano alto, cd longo; **consome Vulnerável** e ganha ×(1 + 0,12 × acúmulos) | **Onda Quebradora:** a pancada vira uma onda em linha que parte o chão; alvo atordoado leva crítico (par P2) |
| **Soco Crescente** (`power-up-punch`) | soco simples e rápido | cada acerto dá **+1 acúmulo** de Fortalecer/Dança da Vitória (par P3), mesmo sem dano alto | **Punho Vitorioso:** a cada 5 acertos solta um **soco poderoso** (×3) em cone e renova a duração do potenciador |

Os 2 **potenciadores** continuam (Fortalecer e Dança da Vitória), mas o web diz que não evoluem; só os
**lê** o Soco Crescente e o Combate Corpo a Corpo (pares P3, P5).

### 4.3 Estado Vulnerável (T1)

Cap 8, 3 s, `× (1 + 0,04 × acúmulos)` em **todo** dano que o inimigo recebe (do jogador e de companheiros), Lutador sofre
a metade, golpe de Lutador dá `vuln` (padrão 1) por acerto. Indicador no inimigo (prioridade 50 do web). Arrays tipados na
horda e nos nós, como o Ancorado.

### 4.4 Números fixados na T0 (escala: mediana de dano por segundo dos golpes do port de mesma forma)

Medianas lidas de `data/moves.json`: melee 31, dash 26, projétil 23, giro 21, charge 19, stun 17, shove 14 (dano × quantidade ÷ recarga).
O Caratê de hoje (44) já está bem acima da mediana de corpo a corpo; **não mexo nos 5 antigos antes de medir** (T6).

| Golpe novo | cd | Dano | Alcance / forma | Extras (base) | Dano/s base |
| --- | --- | --- | --- | --- | --- |
| Soco Mach | 1,15 | 30 | investida 140 px, raio 52 | invulnerável 0,25 s no arranque; `vuln` 1 | 26 |
| Combate Corpo a Corpo | 3,6 | 10 × 8 socos (um a cada 0,15 s) | cone curto de 90 px à frente, 1,2 s | −30% de defesa durante e 1,5 s depois; `vuln` 1 por soco | 22 |
| Explosão Focal | 2,6 | 52 | segura 0,7 s e solta; bola de vel 200, explosão raio 72 | `vuln` 3 na explosão | 20 |
| Quebra-Telha | 2,0 | 40 | pancada raio 70, arco 1,2 | consome `vuln`: ×(1 + 0,12 × acúmulos) (até ×1,96); `vuln` 0 | 20 (até 39) |
| Soco Crescente | 0,4 | 11 | arco 0,9, raio 44 | a cada 3 acertos +1 acúmulo no potenciador equipado | 28 |

Escada de 4 melhorias de cada um: `+40% dano`, `+25% alcance`, `−25% recarga` e a de forma (por exemplo "+2 socos" no Combate,
"+1 estilhaço" na Explosão). A evolução fica em ×1,3 a ×1,5 de dano (não ×1,8) para a carga ficar no efeito novo; números
das evoluções refeitas (cada golpe): Caratê "X" com 60% do dano do golpe e `vuln` 2; Esfera: 3 esferas pequenas com 50% do dano;
Chute: anel de choque com 40% do dano por volta e chute final ×1,5 com atordoamento 0,5 s; Vácuo: puxa 0,35 s, estoura ×1,5,
`vuln` 3; Soco Dinâmico: segundo impacto 0,6 s depois com 70% do dano em raio ×1,4 e 6 estilhaços com 30% do dano.

## 5. Pares que combinam (sinergia sem texto na carta)

Como o Fogo Fátuo, que atira brasas **usando a Brasa** se ela estiver equipada, cada par abaixo muda o comportamento de
um golpe **se o outro estiver equipado**. Cada par tem um efeito que dá para ver na tela.

| Par | Quem lê quem | Efeito |
| --- | --- | --- |
| **P1 — Onda de Vácuo + golpes de área** (Chute Giratório, Quebra-Telha, Explosão Focal) | área lê Vácuo | inimigos puxados ficam **Agrupados** 1,5 s e levam ×1,3 dano dos golpes de área |
| **P2 — Soco Dinâmico + Quebra-Telha** | Quebra-Telha lê Soco Dinâmico | alvo **atordoado** leva a Quebra-Telha com crítico garantido, e o atordoamento acaba (o soco precisa voltar a pegar) |
| **P3 — Soco Crescente + Fortalecer / Dança da Vitória** | Soco Crescente lê o potenciador | cada 3 acertos do Soco soma 1 acúmulo ao potenciador equipado e renova 1 s da duração |
| **P4 — Esfera de Aura + Explosão Focal** | Explosão Focal lê Esfera | esferas de Aura em voo perto da bola são **absorvidas** (+20% de dano da bola cada) |
| **P5 — Combate Corpo a Corpo + potenciadores** | Combate lê potenciador | cada acúmulo de potenciador **reduz** a perda de defesa do Combate (−15% da perda por acúmulo, até zerar) |

Cada par vai com um **check** (golpe sozinho X golpe com o par), medido no `stress_horde`. Os pares valem para companheiros
com o mesmo conjunto de golpes (como no Fogo).

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com Machop (66), Mankey (56), Hitmonlee (106) e Hitmonchan (107);
  comparar com o Charmander (controle idêntico) e com Pokémon dos tipos já reformulados nas **mesmas sementes**:
  Caterpie (Inseto), Marowak (Terra), um Fantasma e um Veneno.
- **Meta:** o abate médio do Lutador fica dentro de **±20% da média dos tipos reformulados**, e nenhum golpe do tipo fica
  muito acima ou abaixo no estresse com cada golpe sozinho (mesma faixa).
- **Ajuste:** dano, recarga e acúmulos de Vulnerável nos `data/moves.json`/`balance.json`. Nada de código novo só para
  equilíbrio.
- **Desempenho:** 60 FPS com os 10 ataques lançando, medido antes e depois (`--fixed-fps 60`, 2 rodadas, abates iguais).

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; medição antes (estresse com os 5 golpes de hoje, 4 sementes); números finais de dano/recarga dos 5 novos e das evoluções, fixados aqui | números no registro |
| T1 | Vulnerável | estado nos nós e na horda, multiplicador de dano recebido, metade em tipo Lutador, indicador (sem desenho final) | check com a tabela 4.3 |
| T2 | Os 5 antigos | evoluções novas de Caratê, Esfera, Chute, Onda de Vácuo e Soco Dinâmico | check por golpe e evolução |
| T3 | Os 5 novos | Soco Mach, Combate Corpo a Corpo, Explosão Focal, Quebra-Telha, Soco Crescente, cada um com a escada de 4 níveis e a evolução | check por golpe e evolução |
| T4 | Pares | P1 a P5, lidos por golpe se o outro estiver equipado | check par a par; medição |
| T5 | Visual | **subagente:** 10 golpes, evoluções, Vulnerável e os efeitos dos pares | folha de capturas; medição |
| T6 | Fechamento | suíte, desempenho, bot (equilíbrio da seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — "12 no total":** contei os 2 potenciadores no total, como no Fogo (10 ataques + 2). Isso dá **5 ataques novos**.
  Se for 12 **ataques** (mais os 2 potenciadores), são 7 novos. *Proposta: 10 ataques + 2 potenciadores.*
- **Q2 — Os 5 novos:** Soco Mach, Combate Corpo a Corpo, Explosão Focal, Quebra-Telha e Soco Crescente. Quer trocar algum
  (por exemplo Soco Dreno, que cura, Contra-ataque, Superforça, Gancho Ascendente)? *Proposta: esta lista.*
- **Q3 — Vulnerável também aumenta o dano dos companheiros e de qualquer tipo**, como no web. *Proposta: sim.*
- **Q4 — Combate Corpo a Corpo cobra defesa** (você perde proteção enquanto ele dura). *Proposta: sim, é a identidade do
  golpe da franquia, e vira o par P5 com os potenciadores.*
- **Q5 — Quebra-Telha e Combate "consomem" Vulnerável.** *Proposta: sim; no resto do tipo, Vulnerável só acumula.*
- **Q6 — Os potenciadores não evoluem** (como no web). *Proposta: assim; eles entram só como parte dos pares.*

## 9. Critérios de aceite

1. Vulnerável bate com a seção 4.3, conferido em check (acúmulo, duração, multiplicador, metade em tipo Lutador).
2. Os 10 ataques existem, saem nas cartas do tipo Lutador e as 10 evoluções fazem o que a seção 4 diz, em check por golpe.
3. Cada par P1 a P5 muda o resultado de forma medida (com o par X sem o par).
4. Os 10 golpes, as evoluções e o Vulnerável têm visual próprio, em capturas.
5. Estado novo e golpes em arrays tipados, sem alocar no laço; abates iguais entre execuções.
6. Sem regressão: sem golpe de Lutador, mesmas mortes e custo; 60 FPS de média também com os 10 ataques lançando.
7. Equilíbrio dentro da meta da seção 6 (ou desvio justificado no plano).
8. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- A reforma de evolução mexe no balanço: por isso o bot e o estresse rodam a cada passo.
- Vulnerável se aplica a todo dano recebido, inclusive dos outros golpes do próprio Pokémon (por exemplo um Machamp com
  um companheiro de Fogo): é a regra do web e vale o teste de teto (×1,32).
- O visual dos pares pode pesar (efeito de absorção, cratera, ondas): medir e usar o que já existe (`FireFx`, MultiMesh).

## 11. Registro

- **T0 (2026-12-06):** cópia do projeto antes de mexer em `base_lutador` (no scratchpad). Medição antes, estresse
  `--fixed-fps 60 --disable-vsync`, 1000 inimigos, Machop (66) com os 5 golpes de hoje, 2 rodadas (média ms / abates):
  `ref` 10,5–10,9 / 8245; `ref_cast` 11,3 / 7844; `lut_s1..s4` 10,6–10,8 / 8518, 8658, 2126, 9458 (seed 3 morre cedo, nível 7);
  `lut_evo` 9,3–9,5 / 1829 (nível 3); `lut_cast` 12,7–12,8 / 9580. Sem erros. Abates iguais nas duas rodadas.
  Bot "antes" (4 sementes, modo fácil) de Machop, Mankey, Hitmonlee, Hitmonchan e dos controles Charmander, Squirtle,
  Bulbasaur, Caterpie, Marowak, Gastly e Koffing rodado na cópia `base_lutador` (resultado na T6). Números dos 5 novos
  fixados na 4.4.
- **T1 (2026-12-06) — Vulnerável:**
  - Dados: `balance.json` `status.vuln_cap` 8, `vuln_dur` 3,0, `vuln_dmg_per` 0,04 (`_src`: `type-status.js` FIELD vuln e
    `damageTakenMul`, `enemy.js` hurt) e `Balance.vuln_*`.
  - Horda (`horde_system.gd`): arrays `vuln` e `vuln_left`, `FLAG_FIGHT` (1024; tipo Lutador recebe metade, `ceil(n/2)`),
    `vuln_add`, tempo corrido junto dos outros estados, troca com o último ao remover, e no `hurt` o dano recebido vale
    `× (1 + 0,04 × acúmulos)` (a cópia da Infestação, `echo`, não multiplica).
  - Nós (`wild_enemy.gd`): `vuln`, `_vuln_left`, `_fighter`, `vuln_add`, mesmo multiplicador no `hurt`.
  - `combat.gd`: perfil `_p_vuln` (golpe de tipo Lutador, `vuln` do golpe, padrão 1; 0 desliga), aplicado **depois** do dano
    no `strike` (o acerto usa o Vulnerável de antes, como o web), `vuln_apply` e `vuln_stacks` (horda e nós).
  - Check `tools/check_lutador_t1.gd` (`LUTADOR_T1_OK`): 1 acúmulo por acerto, teto 8, soma, `vuln` 0/3 do golpe, outro tipo
    não aplica, Lutador recebe metade (3 vira 2), ×1,04 com 1 e ×1,32 com 8 vindo de qualquer tipo e de dano direto, cópia da
    Infestação sem multiplicar, golpe de companheiro, nó comum e nó Lutador, duração de 3 s.
  - Nesta etapa o Vulnerável **ainda não aparece na tela** (indicador e capturas ficam no T5).
  - Suíte: 132 checks, 0 falhas; `save.json` igual.
  - Desempenho (estresse, 2 rodadas; antes → agora em ms de média / abates): `ref` 10,5–10,9 → 11,0–11,5 / 8245 igual;
    `ref_cast` 11,3 → 11,7 / 7844 igual; `lut_cast` 12,7–12,8 / 9580 → 13,6–13,7 / 11505. Os casos com Lutador mudam de abates
    porque os 5 golpes passam a deixar Vulnerável (mais dano), e a trajetória do estresse com poucos golpes varia muito
    (`lut_s1` 8518 → 9526, `lut_s2` 8658 → 3379, `lut_s3` 2126 → 4236, `lut_s4` 9458 → 9386; `lut_evo` 1829 → 8309); só a
    contagem de nós e os abates iguais entre as duas rodadas valem como confirmação. Máquina um pouco mais lenta no
    momento (a referência também subiu ~0,5 ms), então o custo do estado fica dentro do ruído.
- **T2 (2026-12-06) — evoluções dos 5 golpes antigos** (só lógica; o desenho próprio vem no T5, hoje usam marcas simples):
  - Dados: `balance.json` `fight` (números das evoluções, `_src` = desenho do port) e `Balance.fight`; `moves.json`
    (formato compacto original mantido; só os 5 golpes mudam) com os `evo_mods` e `evo_text` novos. A evolução deixa de ser
    "×1,8 e mais alcance"; o dano passa a ×1,3 a ×1,4 e o resto vem do efeito.
  - **Golpe de Caratê:** sai duplo (`rapid` 2, 0,16 s, lados alternados) e a cada 3º golpe solta o Corte Cruzado: duas ondas
    (60% do dano, atravessam, 2 de Vulnerável cada) que partem de 22 px dos lados e se cruzam à frente (`_karate_cross`).
  - **Esfera de Aura:** ao acertar, racha em 3 esferas pequenas (50% do dano, teleguiadas) já viradas para os 3 inimigos mais
    perto, menos o acertado (`_aura_split`, limite de 9 filhas); contra quem tem 4 ou mais de Vulnerável o acerto é crítico
    garantido (`seekCrit`). Estado novo por tiro: `ShotSystem.fight` (byte, sem mexer nas bandeiras cheias).
  - **Chute Giratório:** +1 volta; cada volta solta um anel (raio ×1,6, 40% do dano) que fere e empurra quem está fora do
    giro, e a última volta é um chute descendente (raio ×0,8, ×1,5 do dano, atordoa 0,5 s; chefe não) (`_spin_ring`, `_spin_kick`).
  - **Onda de Vácuo:** entidade nova `VACUUM`: por 0,35 s puxa quem está a até 1,25× o raio para perto do centro (260 px/s,
    para a 18 px; chefe não) e só então estoura com 120% do dano, empurra e deixa 3 de Vulnerável (`_vacuum*`).
  - **Soco Dinâmico:** além do impacto, a cratera atinge de novo 0,6 s depois (70% do dano, raio ×1,4; `PEND_TWIN`) e o
    primeiro impacto solta 6 estilhaços em roda (30% do dano) (`_dynamic_twin`, `_shards`).
  - Check `tools/check_lutador_t2.gd` (`LUTADOR_T2_OK`, `--fixed-fps 60`), cada golpe com a forma normal ao lado. Ajuste em
    `check_moves_t1_levels.gd`: a evolução desses 5 não é mais comparada com o web (o web não tem evolução de Lutador);
    os níveis 1 a 5 continuam comparados.
  - Suíte: 133 checks, 0 falhas (depois do ajuste acima); `save.json` igual.
  - Desempenho (2 rodadas, ms de média / abates; T1 → T2): `ref` 10,7–11,1 / 8245 igual; `ref_cast` 11,2–11,7 / 7844 igual;
    `lut_s1..s4` 9,0–11,6 (abates iguais aos do T1: 9526, 3379, 4236, 9386, porque os golpes sem evoluir não mudaram);
    `lut_evo` 10,8–10,9 / 6325 (T1: 8309; as evoluções agora têm efeitos novos); `lut_cast` 13,9–14,1 / 11505 igual (T1 13,6–13,7).
  - Limites: sem desenho próprio (o anel, o chute, o puxão e a cratera usam as marcas genéricas); o puxão da Onda de Vácuo e
    as esferas do Corte Cruzado ainda não foram vistos em captura; o par P1 (Agrupados) e os potenciadores ficam para o T4.
- **T3 (2026-12-06) — os 5 golpes novos** (lógica; desenho no T5):
  - Dados: 5 entradas novas em `data/moves.json` (escada de 4 melhorias, `evo_needs`, `evo_mods`, `evo_text`), números da 4.4:
    Soco Mach (`dash`, cd 1,15, dano 30, alcance 140, largura 52, invulnerável 0,25 s), Combate Corpo a Corpo (`jet`, cd 3,6,
    10 × ~8 socos a cada 0,15 s por 1,2 s, defesa −0,3 por 1,2 s + 1,5 s), Explosão Focal (`charge` 0,7 s e bola `blast` raio
    72, `vuln` 3), Quebra-Telha (`melee`, cd 2,0, dano 40, `eat` 0,12 e `vuln` 0) e Soco Crescente (`melee`, cd 0,4, dano 11).
    `balance.json` `fight`: onda da Quebra-Telha, cone do Soco Poderoso e piso da redução de dano (−0,5).
  - Motor: `Combat` ganhou o perfil `eat` (consome todo o Vulnerável do alvo e soma `eat` por acúmulo; `vuln_clear`);
    `Charmander.rush(cut, secs)` e `reduction_now()` com o corte; `AreaSystem` ganhou `_mach`/`_mach_leg` (`PEND_MACH`),
    `_last_punch` (fim do jato), `_focus_ball`, `_brick_wave`, `_surge`; `ShotSystem`: o rachar da Esfera de Aura vale também
    para a Explosão Focal evoluída (4 esferas) e o crítico por Vulnerável só vale com `seekCrit` no golpe.
  - Evoluções: **Rajada Mach** (3 socos seguidos a cada 0,1 s, o último atordoa 0,5 s), **Último Soco** (×3, consome o
    Vulnerável com +15% por acúmulo, chave `lastEat` para não consumir nos socos comuns), **Fragmentos de Aura** (4 esferas
    teleguiadas a 40%), **Onda Quebradora** (onda atravessante a 80%, que também consome) e **Punho Vitorioso** (a cada 5
    socos, ×3 em cone de arco ×2 e raio ×1,3).
  - Checks: `tools/check_lutador_t3.gd` (`LUTADOR_T3_OK`, `--fixed-fps 60`); `check_moves_t1_levels.gd` e
    `check_moves_t2_syn.gd` passam a ignorar os 5 golpes que só existem no port (sem referência do web), com contagem própria.
  - Suíte: 134 checks, 0 falhas (depois desses dois ajustes); `save.json` igual.
  - Desempenho (2 rodadas; ms de média / abates): `ref` 10,9–11,1 / 8245 e `ref_cast` 11,6 / 7844 iguais; os casos antigos de
    Lutador iguais ao T2 (`lut_s1..s4`, `lut_evo`, `lut_cast` 14,0–14,6); golpes novos sozinhos `lutn_s1..s3` 11,2–12,3 / 8389,
    6774, 7138; `lutn_cast` 13,2–13,3; os 10 golpes lançando sem parar `lutall_cast` 13,1–13,4 / 7266 e evoluídos
    `lutall_evo_cast` 13,3–14,5 / 5816. Nenhum erro de script. Observação: com os 5 novos evoluídos juntos, o estresse
    (`lutn_evo`) só faz 1096 abates (nível 12), enquanto cada um sozinho e em dupla faz 5000 a 9500; três deles juntos
    (Mach, Combate e Focal) dão 1189 e a quarta (Quebra-Telha) volta aos 4805. Com 4 golpes de ataque num mesmo Pokémon
    (o jogo só deixa 2 por vez) é uma trajetória do estresse, não um erro, mas vale olhar na partida.
  - Limites: sem desenho próprio; o Soco Crescente ainda **não alimenta** os potenciadores e o Combate ainda não reduz a perda
    de defesa com eles (pares P3 e P5, T4); o crítico do Quebra-Telha em alvo atordoado (P2) também fica para o T4.
- **T4 (2026-12-06) — os 5 pares** (lógica; sem texto na carta; cada par com e sem o outro no check):
  - **P1 Agrupados:** a Onda de Vácuo evoluída marca por 1,5 s quem puxa (`Combat.group_mark`; `group_t` na horda e nos nós);
    Chute Giratório, Quebra-Telha e Explosão Focal (`grouped` 1,3 nos dados) batem ×1,3 em quem está agrupado. A Onda de Vácuo
    normal não marca.
  - **P2 Quebra-Telha em atordoado:** `stunCrit` no golpe (e na onda dele): quem está atordoado leva crítico garantido e acorda
    (`Combat.is_stunned`/`unstun`); outros golpes não acordam ninguém.
  - **P3 Soco Crescente alimenta os potenciadores:** a cada 3 socos que acertam algo, as fontes de Lutador ativas (Fortalecer,
    Dança da Vitória) ganham +1 acúmulo (até o teto delas) e +1 s (`Buffs.boost_type`, `stacks_of_type`; `_cap` por fonte).
    Soco no ar não alimenta; sem potenciador, ou de outro tipo, nada acontece. Vale também para companheiros.
  - **P4 Explosão Focal engole Esferas de Aura:** a bola absorve as esferas de aura do mesmo lado que passam a menos de 34 px
    dela e cresce ×1,2 por esfera (`ShotSystem.fight` bit 2); as esferas somem.
  - **P5 Combate Corpo a Corpo:** cada acúmulo de potenciador de Lutador tira 15% da perda de defesa (0,3 → 0,21 com 2, 0,12 com
    4, 0 com 7).
  - Números novos em `balance.json` `fight` (`rush_per`, `grouped_secs`, `feed_*`, `absorb_*`). Check
    `tools/check_lutador_t4.gd` (`LUTADOR_T4_OK`, `--fixed-fps 60`); o `check_lutador_t3.gd` agora liga `stunCrit` 0 nas provas
    da Quebra-Telha, para o dano comum continuar medido.
  - Suíte: 135 checks, 1 falha em `check_gacha_t5` (conhecida como instável; passa 2 em 2 na repetição); `save.json` igual.
  - Desempenho (2 rodadas; ms de média / abates): `ref` 10,4–10,5 / 8245 e `ref_cast` 11,0–11,2 / 7844 iguais; `lut_s1..s4`
    iguais aos do T3 (9526, 3379, 4236, 9386); `lut_evo` 10,5 / 5724; `lut_cast` 13,2–13,5 / 11505; golpes novos `lutn_*`
    iguais ao T3; `lutall_cast` 12,5–12,6 / 7266 e `lutall_evo_cast` 12,95–13,1 / 7847 (T3: 13,3–14,5 / 5816; a máquina estava
    mais rápida, e os abates mudam porque os pares agora valem). Sem erros de script.
  - Limites: sem desenho dos efeitos dos pares (anel de absorção, marca de Agrupados, pulso de alimentação usam marcas genéricas);
    o jogador não vê que o par existe fora o efeito, como combinado.
- **T5 (2026-12-06) — visual, por subagente Opus 5.5 (esforço médio):** os 10 golpes, as evoluções, o Vulnerável, o Agrupados e o
  sinal de defesa baixa têm desenho próprio. Folha de contato com 40 quadros em `docs/plans/golpes-lutador-capturas.png`
  (script `cap_fight.gd` no scratchpad). Estilo pixel em células de 2 px: punho de energia na cor do tipo, riscos de
  velocidade, onda de choque com poeira em torrões, estrela de impacto e fenda no chão; aura azul-clara e ki dourado, sem fogo.
  - Arquivos novos: `scripts/fight_fx.gd` (só desenho; nó único `RushAura` que lê `rush_t`), `shaders/fx_fight.gdshader`,
    `shaders/fight_common.gdshaderinc`, `tools/check_lutador_t5.gd` (`LUTADOR_T5_OK`).
  - Modificados só com ganchos de desenho: `fire_fx.gd` (23 tipos `FT_*` e 4 camadas), `area_system.gd` (as marcas
    provisórias viraram `FightFx.*`; `_eat_fx` só lê `vuln_stacks` e `is_stunned`; `_zone_look` devolve 7 para o 2º impacto do
    Megasoco), `shot_system.gd` (looks 44 a 49; o alfa de `color[i]` cai ao engolir esfera, só para o desenho),
    `shot_blob.gdshader`, `horde_system.gd` e `wild_enemy.gd` (indicador do Vulnerável: escudo com grade de 8 casas, uma por
    acúmulo, acima da Cegueira; Agrupados: anel no pé). Conferi por `cmp`: `combat.gd`, `balance.gd`, `charmander.gd`,
    `buffs.gd`, `move_bag.gd`, `data/moves.json` e `data/balance.json` iguais aos de antes do T5; nas diferenças de
    `area_system.gd` e `shot_system.gd` só saem linhas de desenho.
  - Suíte: 136 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas; ms de média / abates): `ref` 10,5–10,7 / 8245 e
    `ref_cast` 10,8 / 7844 iguais; `lut_s1..s4` 8,8–10,9 com os abates do T4 (9526, 3379, 4236, 9386); `lut_cast` 13,1 / 11505;
    `lutn_*` iguais ao T4; os 10 `lutall_cast` 12,5 / 7266 e evoluídos 12,9–13,0 / 7847. A medição do subagente, intercalada com
    a cópia de antes, deu no máximo +0,4 ms em média (ruído). Abates idênticos em todos os casos. Os nós sobem +4 a +6 (as camadas novas
    do `FireFx`, como em Terra, e o `RushAura` do Combate).
  - Pontos fracos (do subagente): a mão do Quebra-Telha é pequena e quadrada; os punhos do Combate somem no meio da horda; os
    anéis do Agrupados não seguem o inimigo e se amontoam por ~0,6 s depois do estouro do Vácuo; o puxão do Vácuo não
    distorce a tela (são linhas de vento, sem `BackBufferCopy`); anéis de choque parecidos entre golpes; estilhaços do Megasoco
    e lajes da Onda Quebradora pequenos; o dourado e o vermelho da Explosão Focal lembram fogo.
  - Não verificado: shaders no GL Compatibility além das capturas em janela (o `--headless` não compila shader); Vulnerável e
    Agrupados em nó (chefe) só no check, sem captura; companheiros; partida jogada.
- **T6 (2026-12-06) — fechamento e equilíbrio:**
  - Bot (modo fácil, 900 s, sementes 1 a 4, `base_lutador` contra o projeto): os controles (Charmander, Squirtle, Bulbasaur,
    Caterpie, Marowak, Gastly, Koffing) saíram **idênticos** em todas as sementes, então a diferença vem só do Lutador.
    Soma de abates das 4 sementes: Charmander 561, Squirtle 1004, Bulbasaur 1733, Caterpie 1064, Marowak 870, Gastly 515,
    Koffing 1506 (mediana dos sete: 1004; média: 1036).
  - Lutador **antes** (golpes de hoje, sem Vulnerável): Machop 639, Mankey 566, Hitmonlee 499, Hitmonchan 605 (média 577).
    **Com tudo do plano e dano igual ao do web:** 553, 512, 660, 489 (média 554), ou seja, no fim da tabela junto com Fogo
    (Charmander) e Fantasma (Gastly). Experimento: tirar a perda de defesa do Combate Corpo a Corpo não muda nada (o bot quase não
    pega esse golpe); dano ×1,3 em todos os ataques de Lutador deu média 789 e ×1,6 deu 625 (a trajetória do bot varia muito
    com a semente, então não adianta subir sem parar).
  - **Ajuste adotado (desvio do web, de propósito):** o dano base dos 10 ataques de Lutador ×1,3 (Caratê 22→28,6, Esfera
    17→22,1, Chute 11→14,3, Onda de Vácuo 17→22,1, Soco Dinâmico 33→42,9; novos: Mach 30→39, Combate 10→13, Focal 52→67,6,
    Quebra-Telha 40→52, Soco Crescente 11→14,3). `check_moves_t1_levels.gd` passa a esperar ×1,3 (`FIGHT_DMG`) no dano dos 5 antigos
    ao comparar os níveis com o web.
  - **Resultado final** (mesmo bot): Machop 834, Mankey 811, Hitmonlee 750, Hitmonchan 759, **média 789**. Contra a mediana dos tipos
    reformulados (1004) fica −21%, contra Marowak (Terra) −9%, e ficam acima de Fogo (561) e Fantasma (515). A meta de ±20% da
    média (1036) não foi cumprida à risca (−24%); a média dos tipos é puxada por Planta (1733) e Veneno (1506). Cada
    semente isolada varia de 73 a 434 abates, então a conclusão vale para o grupo de 16 partidas, não para uma partida.
  - Suíte: 136 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas; ms de média / abates): `ref` 10,0–10,4 / 8245 e
    `ref_cast` 10,8–11,2 / 7844 iguais; Lutador antigo `lut_s1..s4` 10,1–11,0 (abates mudam com o dano: 9578, 7522, 8799,
    7641), `lut_cast` 11,4–11,5; golpes novos `lutn_cast` 12,2–12,3; os 10 lançando sem parar `lutall_cast` 12,8 / 8912 e
    evoluídos `lutall_evo_cast` 12,1–12,8 / 7476; sem erro de script. Nenhuma média passa de 13,0 ms.
  - Documentos: `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` atualizados (Lutador: 10 ataques, todos com visual e
    evolução; totais: 193 golpes no port, 105 ataques com visual próprio, 48 provisórios, 120 evoluções funcionando).
  - Limites que ficam: nenhuma partida jogada à mão; Vulnerável em chefe e visual em companheiro só por check; os pares não
    aparecem em texto (decisão do dono); o bot de teste é um jogador simples que pega as cartas ao acaso, então não mede o valor
    de um conjunto bem montado (Vácuo evoluído + área, Soco Crescente + Fortalecer); pontos fracos de visual do T5.
