# Plano: golpes de Pedra (reforma + golpes novos + pares que combinam)

- Data: 2026-12-06
- Estado: **concluído em 2026-12-06** (T0 a T6 feitos; propostas Q1 a Q6 aprovadas).
- Pedido original (dono), repetindo o que foi feito com o Lutador: (A) refatorar os ataques que já existem (animação,
  equilíbrio e evoluções que hoje são genéricas e sem efeito marcante); (B) planejar ataques e potenciadores novos da
  franquia, de modo que o tipo fique com **12 golpes no total**; e pensar em **sinergias entre os golpes do tipo** para o
  jogador montar a combinação de que mais gosta (sem texto na carta, no estilo Fogo Fátuo com Brasa).
- Método e regras: os mesmos do plano `2026-12-06-golpes-lutador.md` (T0 a T6, lógica antes do visual, **visual por subagente
  Opus 5.5 de esforço médio**, medir antes e depois, bot no fim, cartas só do tipo do Pokémon, mistura de tipos só pelo
  companheiro). [CLAUDE.md](../../CLAUDE.md) vale inteiro.
- Fonte do web (`origin/main`, `a31cc598`): `js/data/moves/rock.js` (5 ataques e 2 potenciadores, **`evoMods` vazio**),
  `js/data/type-status.js` (`shatter`, `tryShatter`, `noteDamage`), `js/entities/enemy.js` (`hurt`, onde o estado lê o dano
  recebido). O web **não tem evolução própria nem golpes novos de Pedra**: tudo isso é desenho do port, um **desvio
  intencional**, registrado em `_src` nos dados.

## 1. Resultado visível ao jogador

1. Quem joga com Pedra (Geodude, Graveler, Golem, Onix, Rhyhorn, Rhydon, Omanyte, Kabuto, Aerodactyl, Sudowoodo, Larvitar,
   Tyranitar...) tem **12 golpes** à escolha: 10 ataques e 2 potenciadores, todos com visual próprio.
2. Cada golpe de Pedra deixa o inimigo **Fragmentado** (Astillas no web; acumula até 6 e dura 5 s). Enquanto está assim,
   **parte do dano que ele apanha vira estilhaços** que, ao encher, estouram nos inimigos em volta. Pedra vira o tipo
   da **horda**: o dano passa de um inimigo para os vizinhos.
3. Cada **evolução muda o golpe de verdade** (forma nova, efeito novo), e a carta diz em uma frase o que mudou.
4. Pares de golpes **se ajudam sozinhos** (seção 5), sem texto na carta.
5. Indicador do Fragmentado no inimigo e número de dano no tom do tipo.

## 2. Fora de escopo

Os outros 16 tipos, **clima** (a Tempestade de Areia do web depende de clima; o port só usa a parte de tipo e defesa dela,
como já acontece com a Terra), habilidades, texto de sinergia nas cartas, o estado Frio (Gelo) e o `brittle` que ele
liga ao Pedra (fica para a fatia do Gelo), cooperativo e online.

## 3. O que existe hoje

**No Godot** (`data/moves.json`): 5 ataques + 2 potenciadores de Pedra; visual dos 5 ataques provisório; **não existe o
estado Fragmentado** (o `level_offer.gd` só o cita por id). As 5 evoluções só mexem em número:

| Golpe | Forma | Hoje (dado do port) | Evolução hoje |
| --- | --- | --- | --- |
| Arremesso de Pedra (`rock-throw`) | projétil | cd 0,7 · dano 24 · vel 260 · empurra 90 | ×1,8 dano, +2 projéteis, +2 perfuração |
| Deslize de Pedras (`rock-slide`) | meteoro | cd 1,3 · dano 21 × 3 · raio 46 | ×1,7 dano, +2 meteoros, mais raio |
| Tumba de Rochas (`rock-tomb`) | stun | cd 1,7 · dano 31 · raio 56 · atordoa 0,9 | ×1,8 dano, mais raio e atordoamento |
| Poder Ancestral (`ancient-power`) | orbe | cd 0,28 · dano 13 × 3 · raio 70 | +2 orbes, ×1,7 dano, mais raio |
| Gema do Poder (`power-gem`) | ricochete | cd 0,66 · dano 11 · 3 ricochetes | ×1,8 dano, +2 ricochetes, +1 projétil |
| Polir Rocha (`rock-polish`) | potenciador | +12% velocidade, 5 acúmulos, 7 s | não evolui |
| Tempestade de Areia (`sandstorm`) | potenciador | +8% dano de Pedra, +4% defesa, 5 acúmulos | não evolui |

**No web** (`type-status.js`): `shatter` = cap **6**, **5 s**, sem resistência por tipo. Enquanto o alvo tem Astillas, cada
dano que ele **recebe** soma `12%` ao "poço" (metade, 6%, se o alvo for do tipo Pedra). Quando o estado chega a 6 acúmulos
**ou** o poço passa de **8% da vida máxima**, ele **estoura**: fere os outros inimigos num raio de 55 px com
`mín(15% da vida máxima, poço)`, zera acúmulos e poço, espera 0,3 s e não encadeia mais que 2 níveis. O golpe de Pedra
deixa 1 acúmulo por acerto. Não há aumento de dano no próprio alvo.

**Cuidado de nome:** o golpe evoluído de Lutador (Esfera de Aura, Explosão Focal) usa hoje a chave `shatter` para a quantidade
de esferas que racham. Isso colide com o estado de Pedra, então a **T0 renomeia** essa chave para `splitN` nos dados e em
`shot_system.gd` (mudança pequena, com os checks `check_lutador_t2/t3` para provar que nada mudou).

## 4. Os 12 golpes (proposta; números finais saem na T0)

**Identidade do tipo:** golpes **pesados e em área**, que **fragmentam**: o que a Pedra acerta racha e o dano vaza para o
resto da horda. Dois golpes (Detonação Rochosa e Gume de Pedra) **leem** o estado (detonar e aproveitar).

### 4.1 Os 5 que já existem (evolução refeita)

| Golpe | Na forma normal | **Evolução nova** |
| --- | --- | --- |
| Arremesso de Pedra | pedregulho pesado que empurra, +1 Astilha | **Pedra Afiada:** ao acertar, a pedra **racha em 3 lascas** em leque para trás do alvo; cada lasca dá +1 Astilha e fura uma vez |
| Deslize de Pedras | meteoros que caem na horda | **Armadilha de Pedras:** as rochas **ficam no chão** por 3 s como obstáculos que atrasam em 40% e, ao fim, **racham** (50% do dano e +2 Astilhas em volta) |
| Tumba de Rochas | rochas onde o chão avisa, atordoam | **Cabeçada:** além da rocha central, **3 pilares** formam uma jaula em volta do alvo por 1,2 s; ao fim os pilares **estouram para fora** (60% do dano) |
| Poder Ancestral | rochas que giram em volta | **Tempestade de Diamantes:** as rochas viram diamantes; a cada 2 s cada orbe é **disparado** para o inimigo mais perto e volta depois de 1 s (perfura), deixando 1 Astilha |
| Gema do Poder | gema que ricocheteia | **Raio Meteórico:** a cada ricochete a gema deixa uma **gema-estilhaço** presa no alvo; no último ricochete ela **estoura num anel** (80 px) que dá 2 Astilhas em todos |

### 4.2 Os 5 novos (da franquia; o tipo fica com 12)

| Golpe | Forma | Ideia | Papel | Evolução proposta |
| --- | --- | --- | --- | --- |
| **Pedras Furtivas** (`stealth-rock`) | mina | espalha pedras flutuantes à frente; quem pisa leva dano e +2 Astilhas | Aplicar | **Campo Rochoso:** o campo cresce e cada pedra, ao ser pisada, **se parte em duas** menores (duas vezes o alcance) |
| **Rajada de Pedras** (`rock-blast`) | projétil multi-golpe | 2 a 4 pedrinhas rápidas; cada uma que acerta **fica cravada** (até 4 por alvo) | Aplicar | **Rajada Dupla:** +2 pedrinhas e as cravadas **soltam um estilhaço** ao serem arrancadas |
| **Gume de Pedra** (`stone-edge`) | linha de erupções | lâminas de rocha sobem do chão em linha; **crítico garantido** em quem tem 3 ou mais Astilhas | Aproveitar | **Muralha de Gumes:** duas linhas laterais em V, mais curtas, e o último gume empurra para cima (atordoa 0,4 s) |
| **Rolamento** (`rollout`) | projétil que rola | um matacão que atravessa tudo em linha, **ganha dano a cada inimigo** que atinge (até ×2) | Aplicar/Aproveitar | **Avalanche:** ao fim da corrida **estoura** com o dano acumulado em área e deixa 3 Astilhas |
| **Detonação Rochosa** (`rock-wrecker`) | carga e estouro | segura 0,8 s e **estoura** em área grande; **consome as Astilhas** de todos no alcance e **detona o poço** de cada um | Detonar | **Detonação Dupla:** o estouro se repete 0,5 s depois, menor, nos que ainda têm Astilhas |

Os 2 **potenciadores** continuam (Polir Rocha e Tempestade de Areia) e, como no web, **não evoluem**; entram só nos pares.

### 4.2b Números fixados na T0 (escala: mediana de dano por segundo dos golpes de mesma forma)

Medianas lidas de `data/moves.json` (dano × quantidade ÷ recarga): mina 25, projétil 23, carga 22, ricochete 16, stun 17,
dash 26. Os números abaixo são o ponto de partida; o ajuste fino vem do bot no T6 (o Lutador precisou de ×1,3).

| Golpe novo | cd | Dano | Forma e extras (base) | Dano/s base |
| --- | --- | --- | --- | --- |
| Pedras Furtivas | 1,4 | 22 × 3 pedras | mina, raio 54, dura 8 s, à frente em leque; `shard` 2 por pisada | 25 (só quando pisam) |
| Rajada de Pedras | 0,9 | 9 por pedrinha, 2 a 4 (`hitsMin/Max`) | projétil rápido (vel 380, vida 0,9); cada acerto crava (`stick` 4 por alvo) | 30 |
| Gume de Pedra | 1,6 | 22 × 4 erupções | linha de erupções (`quake`), raio 30; crítico garantido contra `edge` 3 ou mais Astilhas | 55 (todas só se o alvo está na linha) |
| Rolamento | 1,5 | 20, +15% por inimigo atingido (até ×2) | matacão que atravessa (pierce alto), vel 240, tamanho 14, vida 1,6 | 30 |
| Detonação Rochosa | 3,0 | 60 | carga 0,8 s e estouro raio 90; detona o poço e consome Astilhas | 20 |

Escada de 4 melhorias de cada um: `+40% dano`, `+25% alcance/raio`, `−25% recarga` e a de forma (por exemplo "+1 pedra" nas Furtivas,
"+1 pedrinha" na Rajada). A evolução fica em ×1,3 a ×1,5 de dano. Números das evoluções refeitas: Pedra Afiada com 3 lascas a 40% do
dano; Armadilha de Pedras com 3 s de duração, −40% de velocidade e rachadura a 50% e +2 Astilhas; Cabeçada com 3 pilares a 60% e 1,2 s
de jaula; Tempestade de Diamantes com disparo a cada 2 s e volta em 1 s; Raio Meteórico com anel de 80 px e 2 Astilhas.

### 4.3 Estado Fragmentado (T1)

Cap 6, 5 s, +1 por golpe de Pedra (`shard` do golpe muda o padrão). Poço = `12%` do dano recebido (`6%` se o alvo é Pedra), só
enquanto Fragmentado. Estoura com 6 acúmulos ou poço ≥ 8% da vida máxima: dano `mín(15% da vida máx., poço)` a quem está
a 55 px, cooldown 0,3 s, no máximo 2 níveis de cadeia. Arrays tipados na horda e nos nós; o gancho de dano recebido é o mesmo
do Vulnerável (`hurt`), com um `if` barato; nada de `Dictionary`. Os golpes novos leem e escrevem o estado por
`Combat.shatter_stacks/shatter_apply/shatter_burst`.

## 5. Pares que combinam (sinergia sem texto na carta)

Cada par muda o comportamento de um golpe **se o outro estiver equipado**, e cada efeito é visível.

| Par | Quem lê quem | Efeito |
| --- | --- | --- |
| **P1 — Deslize de Pedras + Pedras Furtivas** | meteoro lê as pedras | um meteoro que cai numa pedra furtiva a **detona**: a pedra estoura em área (50% do dano do meteoro) e dá +1 Astilha |
| **P2 — Rolamento + Pedras Furtivas** | Rolamento lê as pedras | o matacão **engole** as pedras furtivas que atravessa: +25% de dano acumulado cada |
| **P3 — Rajada de Pedras + Detonação Rochosa** | Detonação lê as cravadas | cada pedrinha cravada nos alvos estoura junto com a Detonação (+25% do dano da Detonação por cravada, até 4) |
| **P4 — Poder Ancestral + Gema do Poder** | Gema lê as rochas em órbita | a gema **ricocheteia nas rochas orbitais** perto dela (+1 ricochete cada, até 2) |
| **P5 — Tempestade de Areia + estilhaços** | estouro lê o potenciador | cada acúmulo da Tempestade de Areia soma +10% ao dano do estouro de Astilhas |
| **P6 — Polir Rocha + Rolamento** | Rolamento lê a velocidade | cada acúmulo de Polir Rocha dá +10% de velocidade e um ponto de largada de dano ao Rolamento |

Cada par vai com um **check** (golpe sozinho X com o par) no estresse. Valem para companheiros com o mesmo conjunto.

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com Geodude (74), Onix (95), Rhyhorn (111) e Sudowoodo (185) (e um
  Pedra com segundo tipo Água, Omanyte 138, para o caso de companheiro); comparar com Charmander, Squirtle, Caterpie, Marowak,
  Gastly, Koffing, Bulbasaur e o Lutador nas **mesmas sementes**.
- **Meta:** a soma de abates do Pedra dentro de **±20% da mediana** dos tipos já reformulados (hoje ≈ 1004; Planta e Veneno
  estão sendo reduzidos por outro subagente, então a mediana deve ser relida no T6). Ajuste por `dmg` e `cd` dos golpes, não
  por código.
- **Cuidado com o estouro de Astilhas:** é dano de área em cadeia (até 2 níveis, 15% da vida máxima dos vizinhos). Medir com
  a horda cheia e, se for forte demais, baixar o `15%` ou a cadeia em `balance.json`, não o dano dos golpes.
- **Desempenho:** 60 FPS com os 10 ataques lançando; abates iguais entre as duas rodadas.

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; medição antes (5 golpes de hoje, 4 sementes); renomear a chave `shatter` do Lutador para `splitN`; números finais dos 5 novos e das evoluções fixados no plano | checks do Lutador iguais; números no registro |
| T1 | Fragmentado | estado nos nós e na horda, poço, estouro com cadeia limitada, gancho no `hurt`, indicador simples | check com a tabela 4.3 |
| T2 | Os 5 antigos | evoluções novas de Arremesso, Deslize, Tumba, Poder Ancestral e Gema | check por golpe e evolução |
| T3 | Os 5 novos | Pedras Furtivas, Rajada de Pedras, Gume de Pedra, Rolamento, Detonação Rochosa, com escada e evolução | check por golpe e evolução |
| T4 | Pares | P1 a P6, lidos por golpe se o outro estiver equipado | check par a par; medição |
| T5 | Visual | **subagente:** 10 golpes, evoluções, Fragmentado e efeitos dos pares | folha de capturas; medição |
| T6 | Fechamento | suíte, desempenho, bot (equilíbrio da seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — "12 no total":** 10 ataques + 2 potenciadores, como no Lutador (5 ataques novos). *Proposta: assim.*
- **Q2 — Os 5 novos:** Pedras Furtivas, Rajada de Pedras, Gume de Pedra, Rolamento e Detonação Rochosa. Quer trocar algum (por
  exemplo Cabeçada Fatal, com dano de recuo; Pedra Acelerada; Escalada; Derrubar)? *Proposta: esta lista.*
- **Q3 — Fragmentado do jeito do web:** o dano vaza para os vizinhos (poço de 12%, estouro em 55 px), sem aumentar o dano no
  próprio alvo. É o que dá identidade de horda ao tipo. *Proposta: sim, com o limite de cadeia de 2 níveis.*
- **Q4 — Clima:** a Tempestade de Areia segue só com o bônus de Pedra e a defesa, sem o clima de areia. *Proposta: assim.*
- **Q5 — Os potenciadores não evoluem** (como no web) e só entram nos pares P5 e P6. *Proposta: assim.*
- **Q6 — Renomear a chave `shatter` do Lutador** para `splitN` já na T0, para não colidir. *Proposta: sim.*

## 9. Critérios de aceite

1. O Fragmentado bate com a seção 4.3, conferido em check (acúmulo, duração, poço, estouro, cadeia, metade em tipo Pedra).
2. Os 10 ataques existem, saem nas cartas do tipo Pedra e as 10 evoluções fazem o que a seção 4 diz, em check por golpe.
3. Cada par P1 a P6 muda o resultado de forma medida (com o par X sem o par).
4. Os 10 golpes, as evoluções e o Fragmentado têm visual próprio, em capturas.
5. Estado novo e golpes em arrays tipados, sem alocar no laço; abates iguais entre execuções.
6. Sem regressão: sem golpe de Pedra, mesmas mortes e custo; 60 FPS de média também com os 10 ataques lançando.
7. Equilíbrio dentro da meta da seção 6 (ou desvio justificado no plano).
8. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- O estouro de Astilhas é dano em cadeia: pode ficar forte demais numa horda cheia. Por isso o equilíbrio vem com bot e estresse e
  o `balance.json` guarda o `15%`, o `12%` e a cadeia.
- O gancho de dano recebido roda por golpe: precisa ser um `if` com array tipado, sem alocar.
- Rocha **cravada** (Rajada de Pedras) e **pedras no chão** (Pedras Furtivas, Armadilha de Pedras) são muitas entidades pequenas:
  entram em arrays de capacidade fixa (como o terreno de Terra), nunca um nó por pedra.

## 11. Registro

- **T0 (2026-12-06):** cópia do projeto de antes em `base_pedra` (scratchpad). Números dos 5 novos fixados na 4.2b.
  Medição antes (estresse `--fixed-fps 60 --disable-vsync`, 1000 inimigos, Geodude (74) com os 5 golpes de hoje, 2 rodadas;
  abates iguais nas duas rodadas, sem erro): `ref` 8245 e `ref_cast` 7844; `ped_s1..s4` 9617, 4158, 4126, 9847; `ped_evo` 8667;
  `ped_cast` 10877. **As médias de ms (11,5 a 21,4) estão altas e ruidosas porque o subagente de Veneno e Planta rodava o
  bot ao mesmo tempo na mesma máquina**; só os abates e a contagem de nós valem como comparação, e as médias serão
  remedidas com a máquina livre no T6.
  Bot "antes" (modo fácil, 4 sementes, soma de abates): Geodude 672, Onix 553, Rhyhorn 445, Sudowoodo 646, Omanyte 692
  (média 602). Os controles do Lutador e dos outros tipos são os de antes, mas Planta e Veneno estão mudando por conta do
  outro subagente, então a comparação com a mediana entra só no T6.
  **Pendente da T0:** renomear a chave `shatter` do Lutador para `splitN` em `data/moves.json` e `shot_system.gd`. Ficou para
  o começo do T1, depois que o subagente de Veneno e Planta terminar, porque os dois mexem em `data/moves.json` e uma escrita
  poderia apagar a outra.
- **T1 (2026-12-06) — Fragmentado:**
  - Dados: `balance.json` `status.shat_cap` 6, `shat_dur` 5,0, `shat_share` 0,12, `shat_share_rock` 0,06, `shat_pool_hp` 0,08, `shat_cap_hp` 0,15,
    `shat_radius` 55, `shat_cd` 0,3, `shat_depth` 2 (`_src`: `type-status.js` shatter, `noteDamage`, `tryShatter`) e `Balance.shat_*`.
  - Horda (`horde_system.gd`): arrays `shat`, `shat_left`, `shat_pool`, `shat_cd`, `FLAG_ROCK` (2048), `shat_add` (soma até 6,
    renova 5 s; no teto estoura se há poço), `_shat_note` (poço = dano recebido × 12%, ou 6% se o alvo é Pedra) chamado no
    `hurt` quando há Fragmentado (a cópia da Infestação não conta), `_shat_try` (estoura com 6 acúmulos ou poço ≥ 8% da vida
    máxima; dano `mín(15% da vida máxima, poço)`; zera estado e poço; espera 0,3 s). Nós (`wild_enemy.gd`): o mesmo.
  - `combat.gd`: `shatter_burst` (fere todos a 55 px menos o alvo; um buffer por nível da cadeia; `shat_depth` até 2), perfil
    `_p_shard` (golpe de tipo Pedra, `shard` do golpe, padrão 1; 0 desliga) aplicado depois do dano no `strike`, `shatter_apply` e
    `shatter_stacks` (horda e nós).
  - Check `tools/check_pedra_t1.gd` (`PEDRA_T1_OK`): 1 acúmulo por acerto, teto 6, `shard` 0/2, outro tipo não aplica, poço e
    estouro com o número do web (7 golpes de 100 em vida máxima 1000: 84 no vizinho; o alvo não apanha), sem poço sem Fragmentado, teto de
    15% da vida máxima, 6º acúmulo estoura com poço, 6 sem poço não, espera de 0,3 s, tipo Pedra com metade (14 golpes), cadeia de 2
    níveis (o terceiro não estoura) e nó comum e nó Pedra.
  - Suíte: 137 checks, **1 falha que não é daqui**: `check_status_t1` ("veneno 3 por 1,3 s: esperado 43, veio 32"), efeito do
    subagente de balanceamento de Veneno e Planta, que ainda está mexendo em `poison_*`; cabe a ele reajustar o check. `save.json` igual.
  - Estresse (2 rodadas; só os abates e os nós valem, as médias de ms estão contaminadas pelos bots do outro subagente): `ref` 8245 e
    `ref_cast` 7844 iguais; `ped_s1..s4` 9309, 9533, 6080, 2778 (T0: 9617, 4158, 4126, 9847), `ped_evo` 2454 (T0: 8667) e `ped_cast` 12196
    (T0: 10877). Os golpes de Pedra agora deixam Astilhas e o dano vaza para os vizinhos, então os abates mudam; a trajetória do
    estresse com poucos golpes varia muito (o mesmo que vimos no Lutador). Sem erro de script.
  - Nesta etapa o Fragmentado **não aparece na tela** (indicador no T5). Pendente da T0: renomear a chave `shatter` do Lutador
    (fica para o T2, depois que o subagente de Veneno e Planta largar o `data/moves.json`).
- **Fechamento do T0 e do balanceamento de Veneno e Planta (2026-12-06):** o subagente Sonnet 5.5 terminou o ajuste de Planta e Veneno
  (registro dele em `2026-12-06-balanceamento-veneno-planta.md`: dano ×0,9 nos 18 ataques dos dois tipos, `leech_heal` 0,5 → 0,2,
  `poison_hp_pct` 0,004 → 0,003, `poison_stack_flat` 0,8 → 0,6; média de Planta 1560 → 1040 e de Veneno 1270 → 1107 abates). Conferi no
  `data/moves.json` que só o `dmg` desses 18 golpes mudou e que as chaves de Pedra continuam lá. A renomeação pendente do T0 foi feita:
  `shatter`/`shatterDmg` dos golpes de Lutador viraram `splitN`/`splitDmg` (`data/moves.json` e `shot_system.gd`), e os checks
  `check_lutador_t2/t3/t4` e `check_pedra_t1` passam. Suíte depois disso: 137 checks, 0 falhas, `save.json` igual; `ref` 8245 e
  `ref_cast` 7844 iguais, com a máquina livre (`ref` 10,5–10,7 ms).
- **T2 (2026-12-06) — evoluções dos 5 golpes antigos** (só lógica; o desenho vem no T5):
  - Dados: `balance.json` `rock` (lascas, entulho, jaula, anel da gema) e `Balance.rock`; `moves.json` com os `evo_mods` e `evo_text` novos.
    O dano da evolução cai de ×1,7/1,8 para ×1,3/1,4; o resto vem do efeito.
  - **Arremesso de Pedra, Pedra Afiada:** ao acertar, racha em 3 lascas em leque (±0,5 rad) para onde seguia, com 40% do dano, cada uma
    fura 1 e não repete o alvo (`ShotSystem.fight` bit 4, `_rock_splinters`).
  - **Deslize de Pedras, Armadilha de Pedras:** cada rocha que cai deixa um terreno (o de Terra, `Combat.terrain`, sem dano) de 3 s
    que atrasa 40%, e no fim racha em área com 50% do dano e 2 Astilhas (`_rubble`, `PEND_CRACK`, `_crack`).
  - **Tumba de Rochas, Cabeçada:** além do impacto, 3 pilares em volta (a 30°, 150° e 270°, à distância do raio da zona); 1,2 s depois
    estouram para fora com 60% do dano e empurram (`_cage`, `PEND_CAGE`, `_cage_burst`); o centro não apanha.
  - **Poder Ancestral, Tempestade de Diamantes:** reaproveita o disparo de orbes do Voador (`fling`): de tempos em tempos um orbe sai
    para o inimigo mais perto, agora do tipo do golpe (deixa Astilhas) e furando 2 (`flingPierce`), e volta depois.
  - **Gema do Poder, Raio Meteórico:** +2 ricochetes; cada ricochete deixa 1 Astilha a mais no alvo que a gema deixa, e o último
    acerto estoura num anel de 80 px com 50% do dano e 2 Astilhas em todos (`fight` bit 8, `_gem_ring`).
  - Check `tools/check_pedra_t2.gd` (`PEDRA_T2_OK`, `--fixed-fps 60`), cada golpe com a forma normal ao lado. Ajuste em
    `check_moves_t1_levels.gd` (`ROCK_EVO`): a evolução desses 5 não é mais comparada com o web; os níveis continuam.
  - Suíte: 138 checks, 1 falha só nessa comparação, corrigida depois (`MOVES_T1_OK`); `save.json` igual. Estresse (2 rodadas; ms / abates):
    `ref` 10,2–10,5 / 8245 e `ref_cast` 10,8–11,0 / 7844 iguais; `ped_s1..s4` 9,4–11,3 / 9309, 9533, 6080, 2778 (os mesmos do T1);
    `ped_evo` 11,1–11,2 / 8436; `ped_cast` 13,7 / 12196. Sem erro de script.
  - Limites: sem desenho próprio; a jaula não segura os inimigos fisicamente (só atordoa mais e estoura); os diamantes saem a cada
    1,5 s (número do disparo do Voador) em vez dos 2 s do plano.
- **T3 (2026-12-06) — os 5 golpes novos** (lógica; desenho no T5):
  - Dados: 5 entradas novas em `data/moves.json` (escada de 4 melhorias, `evo_needs`, `evo_mods`, `evo_text`), números da 4.2b:
    Pedras Furtivas (`mine`, cd 1,4, 22 × 3, raio 54, 8 s, em leque à frente; `shard` 2), Rajada de Pedras (projétil, cd 0,9,
    9 por pedrinha, 2 a 4 pedrinhas, `stick` 1), Gume de Pedra (`quake`, cd 1,6, 22 × 4, `edge` 3), Rolamento (projétil, cd 1,5,
    20, vel 240, `pierce` 99, `roll` 0,15) e Detonação Rochosa (`charge` 0,8 s, cd 3,0, dano 60, raio 90). `balance.json` `rock`:
    teto de 4 pedras cravadas, raio do estouro das pedras (40), teto do Rolamento (×2), raio do estouro final (80), distância e passo
    da Detonação, e os números das pedras filhas.
  - Motor: `Combat` ganhou `_p_edge` (crítico garantido contra quem tem as Astilhas pedidas), `shatter_detonate` (estoura o poço agora e
    devolve os acúmulos gastos; `shat_force` na horda e nos nós), `stick_add`/`stick_take` (pedras cravadas, `stuck` na horda e nos
    nós); `AreaSystem` ganhou `scatter` nas minas, `_field_split`, `_wreck`/`_wreck_blast` (`PEND_WRECK`) e o atordoamento do último gume
    (`edgeStun`); `ShotSystem` ganhou `_stick`, o momento do Rolamento (`roll_n` por tiro, `_roll_of` por golpe) e `_roll_burst`
    (bit 16 de `fight`).
  - Evoluções: **Campo Rochoso** (cada pedra pisada se parte em 2 menores, 60% do dano, 4 s, que não se partem de novo), **Rajada
    Dupla** (+1 a +2 pedrinhas; ao cravar a 4ª, as 4 estouram em área com ×3 do dano da pedrinha), **Muralha de Gumes** (+1 gume, duas
    linhas laterais em V e o último gume atordoa 0,4 s), **Avalanche** (ao fim da corrida o matacão estoura com o dano acumulado e deixa
    3 Astilhas) e **Detonação Dupla** (0,5 s depois repete o estouro, 60% do dano e raio ×0,8, só em quem ainda tem Astilhas).
  - Checks: `tools/check_pedra_t3.gd` (`PEDRA_T3_OK`, `--fixed-fps 60`); `check_moves_t1_levels.gd` ganhou os 5 ids em `NEW_MOVES`.
  - Suíte: 139 checks, 0 falhas; `save.json` igual.
  - Desempenho (2 rodadas; ms de média / abates): `ref` 10,1–10,5 / 8245 e `ref_cast` 10,9–11,0 / 7844 iguais; os 5 antigos
    (`ped_s1..s4`, `ped_evo`, `ped_cast`) iguais aos do T2; golpes novos sozinhos `pedn_s1..s3` 9,5–10,0 / 4283, 4532, 5227,
    `pedn_evo` 10,6–10,8 / 6326, `pedn_cast` 11,8–11,9 / 6389; os 10 lançando sem parar `pedall_cast` 13,1–13,4 / 10169 e evoluídos
    `pedall_evo_cast` 14,1–14,4 / 13088. Sem erro de script. Os golpes novos sozinhos fazem menos abates que os antigos
    (4300 a 5200 contra 9300 de `ped_s1`): vira ajuste de dano no T6.
  - Limites: sem desenho; os pares (Deslize e Rolamento com as Pedras Furtivas, Detonação com as pedras cravadas) ficam para o T4;
    o Rolamento só estoura se acertou alguém; o Gume e a Rajada usam as formas já existentes (linha de tremores e projétil).
- **T4 (2026-12-06) — os 6 pares** (lógica; sem texto na carta; cada par com e sem o outro no check):
  - **P1 Deslize de Pedras + Pedras Furtivas:** o meteoro do Deslize (`stoneBoom` no golpe) que cai sobre pedras furtivas as faz estourar
    na hora (elas "acabam": 50% do dano delas e as Astilhas). `_pop_stones`.
  - **P2 Rolamento + Pedras Furtivas:** o matacão (`eatStones`) engole as pedras furtivas que atravessa (`eat_stones`, raio da pedra + 30 px)
    e soma 25% ao multiplicador de dano acumulado por pedra (`roll_extra` por tiro, dentro do teto ×2).
  - **P3 Rajada de Pedras + Detonação Rochosa:** a Detonação arranca as pedrinhas cravadas de cada alvo e bate +25% por pedra (até ×2 com 4).
  - **P4 Poder Ancestral + Gema do Poder:** a gema (`orbBounce`) que toca uma rocha orbital ganha +1 ricochete, cada rocha uma vez por gema, até 2
    (`orbit_touch`, máscara em `roll_n`).
  - **P5 Tempestade de Areia + estilhaços:** cada acúmulo do potenciador soma 10% ao dano do estouro das Astilhas (`Combat.shatter_burst`).
  - **P6 Polir Rocha + Rolamento:** cada acúmulo de Polir Rocha dá +10% de velocidade e +5% de dano de saída ao matacão.
  - Números novos em `balance.json` `rock`. Check `tools/check_pedra_t4.gd` (`PEDRA_T4_OK`, `--fixed-fps 60`).
  - Suíte: 140 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas; ms / abates): `ref` 10,4–10,5 / 8245 e `ref_cast` 11,1–11,2 / 7844
    iguais; os 5 antigos `ped_s1..s4` 9,7–11,6 / 9570, 3173, 2685, 6400 (mudam porque os pares agora valem: meteoros e gemas
    reagem a rochas e pedras), `ped_evo` 1922, `ped_cast` 13,7–13,9 / 12196; os novos `pedn_*` 9,2–11,2 e os 10 juntos
    `pedall_cast` 13,4 / 11268 e evoluídos 13,2–13,4 / 9065. Sem erro de script.
  - Limites: sem desenho dos efeitos dos pares (anel de engolir, estouro das pedras, toque da gema); P4 vale para qualquer gema, evoluída ou não;
    P5 só lê a Tempestade de Areia do jogador, não a do companheiro.
- **T5 (2026-12-06) — visual, por subagente Opus 5.5 (esforço médio):** os 10 golpes, as evoluções, o Fragmentado (6 cristais sobre a cabeça,
  um por acúmulo; pedras cravadas como pedrinhas no corpo), o estouro das Astilhas e os efeitos dos 6 pares têm desenho próprio. Folha de
  contato com 42 quadros em `docs/plans/golpes-pedra-capturas.png` (script `cap_rock.gd` no scratchpad). Estilo pixel em células de 2 px,
  cinza-areia, rubi na Gema, branco-lilás nos diamantes; sem fogo.
  - Arquivos novos: `scripts/rock_fx.gd` (só desenho), `shaders/fx_rock_type.gdshader` (o nome `fx_rock.gdshader` já é a rocha de lava do Fogo,
    intacta), `shaders/rock_common.gdshaderinc`, `tools/check_pedra_t5.gd` (`PEDRA_T5_OK`). Modificados só com ganchos de desenho: `fire_fx.gd`
    (22 tipos `RK_*`, 4 camadas), `area_system.gd`, `shot_system.gd` (looks 50 a 55), `shot_blob.gdshader`, `horde_system.gd`, `wild_enemy.gd`;
    `check_lutador_t5.gd` aceita agora o FireFx terminando em outro tipo (uma linha).
  - Conferi por `cmp` contra a cópia de antes: `combat.gd`, `balance.gd`, `charmander.gd`, `buffs.gd`, `move_bag.gd`, `data/moves.json`,
    `data/balance.json` e `fx_rock.gdshader` iguais.
  - Suíte (rodada por mim): 141 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas; ms / abates, iguais entre rodadas): `ref` e `ref_cast` 10,8 /
    7844 (abates iguais aos de sempre); `ped_s1..s4` 9,5–11,4 / 9570, 3173, 2685, 6400; `ped_evo` 10,7 / 1922; `ped_cast` 13,9 / 12196; `pedn_cast`
    11,5 / 3240; os 10 juntos `pedall_cast` 13,3–13,6 / 11268 e evoluídos 13,5–13,8 / 9065. Abates idênticos aos do T4; ms dentro do ruído (≤ +0,3).
    Nós: +4 a +7, e ~+56 só nos `pedn_*` porque o FireFx compartilhado agora é criado (nenhum nó por entidade).
  - Pontos fracos (do subagente): Fragmentado discreto na horda (~24×14 px); estilhaços pequenos e poeira alta no Campo Rochoso e na Detonação;
    lâminas do Gume passam na frente dos inimigos; rochas do Poder Ancestral pequenas; P2 e P4 sutis; pilares da Cabeçada sem ordem por altura.
  - Não verificado: shaders no GL Compatibility além das capturas em janela; Fragmentado em chefe só no check; companheiros; partida jogada.
- **T6 (2026-12-06) — fechamento e equilíbrio:**
  - Suíte e desempenho: os do T5 (141 checks, 0 falhas, `save.json` igual; estresse com abates iguais entre rodadas; os 10 golpes juntos
    13,3–13,6 ms); desde então só mudaram os documentos.
  - Bot (modo fácil, 900 s, sementes 1 a 4, projeto atual; soma de abates, antes do plano → agora): Geodude 672 → 839, Onix 553 → 654,
    Rhyhorn 445 → 1198, Sudowoodo 646 → 945, Omanyte 692 → 558; média 602 → **839**. Mediana dos tipos reformulados ≈ 1004 (Planta 1040 e Veneno
    1107 depois do ajuste): a Pedra fica 16% abaixo, dentro da meta de ±20%. Sem erro de script.
  - Sem ajuste de dano: a média está na meta. Os dois mais fracos (Onix 654 e Omanyte 558) dependem do próprio Pokémon (velocidade e vida
    baixas ou defesa) mais que dos golpes; o Rhyhorn, o mais forte, fica ~19% acima da mediana. Desvio aceito e documentado.
  - Documentos: `docs/ataques-mapa.md` (Pedra com 10 ataques de visual feito e evolução ok, Fragmentado e pares; totais 198 golpes, 115 visuais,
    43 provisórios, 130 evoluções funcionando) e `docs/ataques-sem-animacao.md` (Pedra sai da lista; 43 provisórios).
  - Limites que ficam: nenhuma partida jogada à mão; shaders vistos só em janela; companheiros e chefes só em check; os pontos fracos do visual do T5.
  - **Fatia concluída:** critérios 1 a 8 conferidos (o 7 com a média em −16%).
