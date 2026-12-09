# Plano: golpes de Gelo (regra do tipo + Frio e congelamento + evoluções próprias + 2 golpes novos + pares que combinam)

- Data: 2026-12-08
- Estado: **concluído em 2026-12-08** (T0 a T7 feitos; dono aprovou a proposta com "Pode seguir"). Equilíbrio dentro da faixa (−3% da mediana no bot, sem precisar do ×1,7): ver T7.
- Pedido original (dono), o mesmo das fatias de Lutador, Pedra, Dragão, Fada, Aço, Sombrio e Fantasma: (A) refatorar os ataques que já existem (animação,
  equilíbrio e evoluções que hoje são genéricas e sem efeito marcante); (B) planejar ataques e potenciadores novos da franquia, de
  modo que o tipo fique com **12 golpes no total** (10 ataques + 2 potenciadores); e pensar em **sinergias entre os golpes do tipo**
  para o jogador montar a combinação de que mais gosta (sem texto na carta). Pedido de hoje: "Sim, plano do Gelo" (o Fantasma fechou em
  2026-12-07; o **Gelo** é o último tipo da lista de `docs/ataques-sem-animacao.md`: 46 espécies, 5 ataques com o desenho provisório).
- Regra do dono que vale aqui: todo trabalho visual vai para um subagente Opus 5.5, esforço médio (T6).
- **Fonte no web (`a8ed181e`): só a regra do estado Frio e os 5 golpes + 2 buffs.** Não há `combat-ice.js`, ficha em `docs/ataques/` nem `evoMods` (o
  bloco está vazio em `js/data/moves/ice.js`): as 5 evoluções do web são as **genéricas por forma** (`js/data/moves.js:661-683`). A regra do tipo está em
  `js/data/type-status.js` (`FIELD.cold`, `applyLocal`, `slowAdd`, `damageTakenMul`). Ou seja, quase tudo do Gelo "marcante" é desenho novo do port.

## 1. Resultado visível ao jogador

- O Gelo passa a ser o tipo do **congelador**: cada golpe de Gelo põe **Frio** no inimigo (lentidão que cresce, +5% por acúmulo); com **8 acúmulos o inimigo congela** por
  um instante e fica **quebradiço**: o próximo golpe físico ou de Pedra bate ×1,25. Hoje o port só tem a lentidão simples do campo `slow` dos golpes, sem acúmulo, sem congelar.
- Os 5 ataques ganham **evoluções próprias** (hoje só "×1,8 de dano e mais área"): cristal no fim do raio, ondas de frio da neve, campo de gelo onde o granizo cai,
  estilhaços que se partem em congelados e congelados que explodem em gelo.
- Entram **2 ataques novos** (proposta Q2: Nevasca e Sopro Gélido) e **pares** de golpes que se reforçam, sem texto na carta.
- Cada golpe tem desenho próprio em branco-azulado, azul-glacial e ciano, com marca de Frio e de congelado no inimigo (hoje todos usam o desenho provisório).

## 2. Fora de escopo

- Outros tipos. Clima de neve (`wx: { snow }` dos buffs) e a Articuno (há outra sessão trabalhando em Articuno, Mew e Moltres: não mexer nelas nem em `rift_system`, `run_director`,
  `dev_panel`, `dev_move_picker` e `level_offer`). Coop, PvP, discos (MT), Firebase (CLAUDE.md 2.4).
- Mudar os potenciadores além do desenho e dos pares (Paisagem Nevada e Velo Aurora funcionam como defesa e bônus de tipo; o `wx` de neve fica ignorado).

## 3. Contexto: o que já existe no port e o que falta

Os 5 ataques e os 2 potenciadores **já estão em `data/moves.json`** (números do web, sem o ajuste ×1,7 dos outros tipos). **Não existe nenhum código de Frio** em
`scripts/` (nenhuma ocorrência de `cold`, `freeze` ou `brittle`); a lentidão vem de `slow` e `slowDur` no acerto (`combat.gd`, `Combat.slow`, tetos `Balance.slow_hit_cap` 0,8 e `slow_cap` 0,85).

| Golpe (id) | Forma | Números de hoje (dados) | Evolução de hoje (genérica do web) |
| --- | --- | --- | --- |
| Raio de Gelo (`ice-beam`) | beam | cd 1,1 · dano 20 · alcance 220 · largura 30 · lento 0,7 | ×1,8 dano, raio 50% mais grosso e longo, recarga ×0,85 |
| Neve em Pó (`powder-snow`) | aura | cd 0,55 · dano 8 · raio 76 · lento 0,45 | ×1,8 dano e 35% mais raio |
| Granizo (`hail`) | meteor | cd 1,2 · dano 18 · 4 bolas · raio 40 · lento 0,4 | ×1,7 dano, +2 bolas, 20% mais raio |
| Estilhaço de Gelo (`ice-shard`) | homing | cd 0,32 · dano 9 · vel 380 · vida 1,5 s · tamanho 6 · `homing` 7 · **físico** | ×1,8 dano, +2 estilhaços, maiores |
| Liofilização (`freeze-dry`) | stun | cd 1,6 · dano 24 · raio 60 · atordoa 1 s | ×1,8 dano, mais raio, atordoa mais |
| Paisagem Nevada (`snowscape`) | buff | +4% defesa e +8% dano de Gelo, 7 s, 5 acúmulos | não evolui |
| Velo Aurora (`aurora-veil`) | buff | +10% defesa, 7 s, 5 acúmulos | não evolui |

Evoluções: Raio → Ventisca, Neve → Vento Gelado, Granizo → Alude, Estilhaço → Carambano, Liofilização → Frio Polar (nomes do web, requisitos `atk`, `spd`, `cd`, `cd`, `atk`).

### 3.1 Regra do tipo (do web, `type-status.js`; Q1)

- **Frio** (`cold`): cada acerto de golpe **de Gelo** soma acúmulos (1 por golpe; **metade** em inimigo de tipo Gelo); **teto 8**, dura **3 s** e renova a cada acerto.
- **Lentidão:** +5% por acúmulo (`slowAdd`), somada à do golpe, respeitando os tetos do port.
- **Congelar:** ao **chegar** a 8 acúmulos o inimigo fica **parado por 0,45 s** (chefes e legendários ×0,35 = 0,16 s) e **quebradiço** (`brittle`).
- **Quebradiço:** o próximo golpe **físico ou de tipo Pedra** que o atingir bate **×1,25** e gasta o estado. O Estilhaço de Gelo é físico: abre o próprio caminho.
- No web é só isso. **Desvio proposto (Q1):** o Frio e o congelar valem para **todo golpe de Gelo** e não só para os cinco de hoje (os 2 novos entram na regra).

## 4. Os 12 golpes (proposta)

**Identidade do tipo:** esfriar o inimigo até congelar e **quebrar** o congelado. Papéis: **Esfriar em área** (Neve em Pó, Granizo, Nevasca), **Esfriar em linha/alvo** (Raio, Estilhaço),
**Congelar e quebrar** (Liofilização, Sopro Gélido), **Buffs** (Paisagem Nevada, Velo Aurora).

### 4.1 Os 5 de hoje, com evolução própria (desenho do port; Q3)

| Golpe | Evolução proposta (T3) |
| --- | --- |
| Raio de Gelo → Ventisca | o raio deixa **um cristal** onde termina: explode em 1,5 s dando **+3 Frio** em área de 50 px |
| Neve em Pó → Vento Gelado | **a cada 3º pulso** sai uma **onda de frio** (anel que cresce até 1,6× o raio) que dá **+2 Frio**; mais 35% de raio |
| Granizo → Alude | cada bola deixa um **campo de gelo** por 2 s (poça de 40 px, lentidão 0,4) onde cai; +2 bolas |
| Estilhaço de Gelo → Carambano | o estilhaço que acerta quem **tem 4 ou mais Frio** se **parte em 3** (cone curto, 50% do dano); +2 estilhaços |
| Liofilização → Frio Polar | os que ela congela **explodem em estilhaços** (pequena nova de 60 px, 40% do dano) quando o congelamento acaba; mais raio e atordoa mais |

Os números da evolução genérica (×1,8 etc.) ficam, as regras acima **somam** a eles.

### 4.2 Os 5 ataques novos (propostas, ver Q2)
O web fechou o Gelo em 5 ataques + 2 buffs (7). O tipo precisa de **10 ataques + 2 buffs**, então faltam **5 ataques**. *Este é o tipo com mais golpes por criar.*

| Golpe | Forma | Ideia (golpe da franquia) | Papel |
| --- | --- | --- | --- |
| **Nevasca** (`blizzard`) | nova | anel grande que se expande a partir do jogador (raio 180), dá **2 Frio** e dano médio; recarga longa | Esfriar em área |
| **Sopro Gélido** (`frost-breath`) | cone | cone curto e largo, **sempre crítico** em quem tem Frio; dano alto | Quebrar |
| **Lança de Gelo** (`icicle-spear`) | projectile | 3 lanças em linha reta que furam 2; cada uma dá 1 Frio; físico | Esfriar em linha |
| **Avalanche** (`avalanche`) | shove | empurrão pesado à frente (Pedra-gelo): bate ×2 em **quem está congelado** e o arremessa | Quebrar |
| **Aurora** (`aurora-beam`) | beam | feixe colorido e curto que dá **2 Frio** e **reduz 15% do dano do inimigo** por 3 s (sem texto: marca de enfraquecer) | Controle |

Números iniciais para o T4 (a ajustar com o bot no T7): Nevasca cd 3,2, dano 14, raio 180, Frio 2; Sopro cd 0,9, dano 26, arco 1,2 rad, alcance 140; Lança cd 0,7, dano 10, vel 340, fura 2;
Avalanche cd 2,4, dano 22, empurra 120 px; Aurora cd 1,4, dano 12, comprimento 160, largura 20. (Os 5 novos podem ser reduzidos a 3 se o dono preferir um tipo mais enxuto: ver Q2.)

## 5. Pares que combinam (sinergia sem texto na carta; propostas)

| # | Par | O que muda |
| --- | --- | --- |
| P1 | Neve em Pó + Granizo | as bolas do Granizo que caem dentro do raio da Neve dão **+2 Frio** |
| P2 | Liofilização + Raio de Gelo | o Raio em quem está **quebradiço** bate ×1,25 também (vale para o especial) |
| P3 | Estilhaço de Gelo + Nevasca | o Estilhaço procura **primeiro** quem tem Frio (mira com preferência) |
| P4 | Nevasca + Neve em Pó | com a Nevasca equipada, a Neve em Pó dá **2 Frio por pulso** em vez de 1 |
| P5 | Sopro Gélido + Avalanche | o Sopro em congelado **dispara** um golpe de Avalanche menor (50% do dano) |
| P6 | Paisagem Nevada (buff) + Neve em Pó | cada acúmulo do buff soma **+6% de raio** à Neve |
| P7 | Velo Aurora (buff) + Liofilização | cada acúmulo do buff soma **+0,1 s** ao congelamento |

Os números dos pares ficam em `data/balance.json` (seção `ice`), para o dono ajustar sem mexer em código. Pares entre tipos (Água + Gelo, Terra + Gelo) saem da regra do tipo e não precisam de código.

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com 4 espécies de Gelo puro no primeiro estágio: **Snorunt (361), Vanillite (582), Cubchoo (613) e Bergmite (712)**, comparando com os controles nas **mesmas sementes**.
- **Meta:** soma de abates dentro de **±20% da mediana** (≈ 1004). Aprendizado de Fada, Aço, Sombrio e Fantasma: o bot trava num platô (Aço 633, Sombrio 691) e não mede combinações nem buffs. Faço **uma** tentativa
  de dano ×1,7 (os dados do Gelo ainda não têm esse ajuste), registro e **peço a decisão do dono** se a média ficar fora da faixa.
- **Cuidados:** o Gelo é controle: o dano base é baixo e o ganho está na lentidão e no congelamento, que o bot **subestima** (a hordas lentas rendem mais abates para os outros golpes, não para o Gelo sozinho).
  Vigiar o congelar (0,45 s) em hordas densas: não pode virar paralisia permanente (teto de 8 acúmulos e 3 s ajuda; chefes ×0,35).
- **Desempenho:** 60 FPS com os 10 ataques lançando; só o tempo por quadro conta (o número de abates do estresse varia com qualquer mudança no código). Frio, congelamento e quebradiço em arrays tipados da horda; sem alocar no laço.

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; bot e estresse antes; conferir os números dos dados contra o web; achar a lentidão da horda e dos nós | números no registro |
| T1 | Regra do tipo e Frio | estado Frio (acúmulos, 3 s, metade em tipo Gelo), +5% de lentidão por acúmulo, congelar com 8 (chefe ×0,35), quebradiço ×1,25 em físico ou Pedra, arrays tipados na horda e nos nós | check com a seção 3.1 |
| T2 | Mecânica base dos 5 | todo golpe de Gelo soma Frio; o Estilhaço usa o ×1,25; o que faltar dos 5 | check por golpe |
| T3 | Evoluções próprias | as 5 evoluções da seção 4.1 | check por golpe e evolução |
| T4 | Golpes novos | os que o dono escolher na Q2 (proposta: Nevasca, Sopro Gélido, Lança, Avalanche e Aurora) com escada de 4 melhorias e evolução | check por golpe |
| T5 | Pares | P1 a P7, lidos se o outro golpe/buff está equipado | check par a par |
| T6 | Visual | **subagente Opus 5.5 médio:** 10 golpes, evoluções, marca de Frio e de congelado no inimigo, buffs, pares | folha de capturas; medição |
| T7 | Fechamento | suíte, desempenho, bot (seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — Regra do tipo:** (A) a do web (**Frio até 8, congela 0,45 s, quebradiço ×1,25**) valendo para todo golpe de Gelo; (B) só a lentidão por acúmulo, sem congelar; (C) outra. *Proposta: A, porque é a regra do web e o congelar é o que faz o tipo parecer gelo.*
- **Q2 — Os ataques novos:** são **5** (o Gelo só tem 5 de 10). Proposta: **Nevasca, Sopro Gélido, Lança de Gelo, Avalanche e Aurora**. Prefere outros (Caco de Gelo, Pontada de Gelo, Soco de Gelo, Dente de Gelo) ou só 3 novos e o tipo com 10 golpes? *Proposta: os 5, para fechar nos 12 como os outros tipos.*
- **Q3 — Evoluções próprias** (seção 4.1) em vez das genéricas do web. *Proposta: sim, como pediu na refatoração (A).*
- **Q4 — Congelar:** 0,45 s e ×0,35 em chefe como no web, ou mais curto para não travar a horda? *Proposta: o do web; ajusto no T7 se a medição pedir.*
- **Q5 — Quebradiço vale para especiais?** No web só físico e Pedra. *Proposta: assim, e o P2 abre a exceção para o Raio.*
- **Q6 — Pares:** os 7 da seção 5. Quer trocar algum? *Proposta: esta lista.*
- **Q7 — Subagente do visual:** Opus 5.5, esforço médio (regra permanente). *Proposta: sim.*

## 9. Critérios de aceite

1. O Frio, o congelar e o quebradiço batem com a seção 3.1, conferidos em check (teto 8, 3 s, +5%, metade em Gelo, congela só ao chegar a 8, ×0,35 em chefe, ×1,25 uma vez).
2. Os 10 ataques existem, saem nas cartas do tipo Gelo e as 10 evoluções fazem o que a seção 4 diz, em check por golpe.
3. Cada par P1 a P7 muda o resultado de forma medida (com o par × sem o par).
4. Os 10 golpes, as evoluções e as marcas de Frio e de congelado têm visual próprio, em capturas.
5. Estado novo e golpes em arrays tipados, sem alocar no laço.
6. Sem regressão: sem golpe de Gelo, mesmo custo por quadro; 60 FPS de média também com os 10 ataques lançando.
7. Equilíbrio medido e registrado (dentro da faixa de ±20% ou desvio aceito pelo dono).
8. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- O congelar pode travar hordas densas e tirar a graça: teto de 8 acúmulos, 3 s, 0,45 s e chefes ×0,35; medir no T1 antes de ligar nos 10 golpes.
- O bot subestima o Gelo (é controle, não dano); o resultado fora da faixa deve ir ao dono com essa ressalva, como no Aço e no Sombrio.
- O Frio é um contador e um tempo por inimigo em array tipado (tique de expiração único por sistema, nada de `Timer` por inimigo).
- Há 5 golpes novos a desenhar (mais que os 2 do Fantasma): o T4 e o T6 são os mais longos; a Q2 pode reduzir.
- Articuno (Gelo/Voador) é de outra sessão: usa a regra do Gelo só se já passar pelo `combat.gd`; não alterar o chefe.

## 11. Registro

- **T0 (2026-12-08) — base:** cópia do projeto de antes em `base_gelo` (scratchpad).
  - **Números conferidos contra o web** (`js/data/moves/ice.js`): os 5 ataques e os 2 buffs batem com os dados do port, sem ajuste de equilíbrio (nenhum ×1,7 ainda).
  - **Bot antes** (modo fácil, 900 s, sementes 1 a 4, soma de abates): Snorunt 741, Vanillite 709, Cubchoo 720, Bergmite 712; **média 720** (mediana alvo ≈ 1004; faixa 800–1200). **O Gelo já começa 28% abaixo**, fora da faixa (como Aço e Sombrio antes do ×1,7).
  - **Estresse antes** (Snorunt, `--fixed-fps 60`, 0 erros; ms avg / p99, abates): `ref` 11,3 / 20,9 / 5852, `ref_cast` 14,0–14,2 / 28–29 / 10271; sozinhos: Raio 10,1–10,9, Neve 10,8–10,9, Granizo 10,9, Estilhaço 9,5–9,8, Liofilização 10,9–11,0; `ice_all` 11,2–11,4 / 21,0–21,4; `ice_evo` 10,7–11,1; `ice_cast` 13,2–13,6 / 25,5–26,7; `ice_evo_cast` 13,3 / 26,7–27,9.
  - **Lentidão hoje:** `slow`/`slow_left` na horda e nos nós (`slow_add`); a Paralisia (`para`) é o molde do Frio (teto 8, lentidão por acúmulo, atordoa ao chegar no teto).
- **T1 (2026-12-08) — regra do tipo e Frio:** `balance.json` (`status`: `cold_cap` 8, `cold_dur` 3, `cold_slow_per` 0,05, `cold_freeze` 0,45, `cold_freeze_heavy` 0,35, `brittle_mul` 1,25; origem `type-status.js`),
  `balance.gd`, `horde_system.gd` (`FLAG_ICE`, arrays `cold`, `cold_left`, `brittle`: nascer limpo, swap-remove, resize, tique de 3 s, lentidão +5% por acúmulo no passo normal e no do medo; `cold_add`, `brittle_take`),
  `wild_enemy.gd` (`cold`, `brittle`, `_ice`, `cold_add`, `brittle_take`, lentidão em `_free_step`), `combat.gd` (perfis `_p_cold`, `_p_brit`; todo ataque de Gelo soma `cold` acúmulos, padrão 1; golpe físico ou de Pedra num quebradiço bate ×1,25 e gasta o estado; `cold`, `cold_stacks`, `brittle_take`).
  `tools/check_ice_t1.gd` confere: só golpe de Gelo (não buff) soma, teto 8, 3 s e renova, Gelo recebe metade, congela só ao chegar a 8 (0,45 s) e fica quebradiço, +5% de lentidão (4 acúmulos = 80% do passo),
  quebradiço ×1,25 só em físico/Pedra e gasto uma vez, swap-remove e nó (comum 0,45 s, chefe 0,16 s, tipo Gelo metade). `check_ghost_t1`, `check_dark_t1`, `check_aco_t1` seguem OK.
- **T2 (2026-12-08) — mecânica base dos 5:** nenhuma mudança de código além do T1 (o `strike` já aplica o Frio dos 5); `tools/check_ice_t2.gd` confere com golpes de verdade: Raio, Neve, Granizo, Estilhaço e Liofilização deixam Frio só em quem acertam, a lentidão do golpe continua, e o Estilhaço (físico) bate ×1,25 num quebradiço enquanto o Raio (especial) não gasta o estado.
- **T3 (2026-12-08) — evoluções próprias:** dados (`moves.json`: `crystal` 2, `wave` 2, `field` 1, `crack` 4, `polar` 1 e novo `evo_text`) e `balance.json` seção `ice` (`crystal_*`, `wave_*`, `field_*`, `crack_*`, `polar_*`).
  Ventisca (Raio): cristal no fim do raio que estoura 1,5 s depois (50 px, 50% do dano) e soma +2 de Frio (`_ice_later`, `_cold_ring` sobre o `LEAP`). Vento Gelado (Neve): a cada 3 pulsos uma onda até 1,6× o raio (50% do dano fora da aura, +2 de Frio em todos) (`_frost_wave`).
  Alude (Granizo): cada bola deixa um campo de gelo de 40 px por 2 s (`_ice_field`, `PATCH` com 15% do dano e a lentidão do golpe). Carambano (Estilhaço): quem fica com 4 ou mais de Frio parte o estilhaço em cone de 110 px, 50% do dano (`_shard_cone`, `_ice_of`).
  Frio Polar (Liofilização): quem ela congela explode (60 px, 40% do dano) quando o atordoamento acaba, no máximo 4 por golpe (`polar_max`). `tools/check_ice_t3.gd` confere cada uma contra o controle sem a regra.
- **T4 (2026-12-08) — 5 ataques novos** (dados em `moves.json`, sem código novo de forma): **Nevasca** (`blizzard`, nova, 16 ondas, 2 de Frio por acerto; evo +8, ×1,5, 3 de Frio), **Sopro Gélido** (`frost-breath`, cone, crítico garantido em quem já tem Frio: `_p_coldcrit`; evo ×1,5, +3, cone mais aberto),
  **Lança de Gelo** (`icicle-spear`, 3 lanças que furam 2, físico; evo ×1,5, +2, +1 perfuração), **Avalanche** (`avalanche`, shove físico, ×2 em quem está congelado: `_p_chill`; evo ×3) e **Raio Aurora** (`aurora-beam`, beam curto, 2 de Frio e 2 de Fraqueza: `_p_weak` agora vale para o Gelo; evo 4 de Fraqueza).
  Todos com 4 melhorias e evolução; o desenho é o provisório até o T6. `check_moves_t1_levels` (NEW_MOVES) e `tools/check_ice_t4.gd` passam.
- **T5 (2026-12-08) — pares** (`_p_pair` por id em `combat.gd`; números em `balance.json` `ice.pair_*`): P1 Granizo cai dentro da Neve → +2 de Frio; P2 Liofilização equipada → o Raio gasta o quebradiço (×1,25); P3 Nevasca equipada → o Estilhaço sai primeiro para quem tem Frio (`Combat.cold_pick`);
  P4 Nevasca equipada → a Neve soma +1 de Frio por pulso; P5 Sopro em congelado + Avalanche → avalanche menor (50%, 60 px) ali; P6 cada acúmulo de Paisagem Nevada soma 6% ao raio da Neve; P7 cada acúmulo de Velo Aurora soma 0,1 s ao congelamento. `tools/check_ice_t5.gd` confere cada par × sem o par.
- **T6 (2026-12-08) — visual (subagente).** Desenho próprio do Godot (não o do web): liso, branco-azulado, azul-glacial e ciano; cristais facetados
  (face clara em cima, azul embaixo, aresta branca e reflexo que corre), geada em samambaias que se espalha, neve em pó, neblina fria, vapor e
  estilhaços; o Raio Aurora e o Velo Aurora em cortinas de aurora (verde-ciano a violeta, borda rosada na evoluída). **Só desenho**: `combat.gd`,
  `balance.gd`, `buffs.gd`, `move_bag.gd`, `data/moves.json` e `data/balance.json` iguais à cópia `base_t6gelo` (por `cmp`); abates do estresse idênticos
  antes e depois em todos os casos. Folha: `docs/golpes-gelo-capturas.png`.
  - Arquivos novos: `scripts/ice_fx.gd` (efeitos e o nó `IceAura` dos potenciadores), `shaders/fx_ice_type.gdshader` (modos 0–11, 30, 40–42, 50–51,
    60–62, 70–71; `blend_premul_alpha`), `shaders/ice_common.gdshaderinc` (paleta, `ic_shard`, `ic_flake`, `ic_fern`, `ic_powder`, `ic_specks`, `au_col`;
    usa `dark_common.gdshaderinc`), `tools/check_ice_t6.gd` (`ICE_T6_OK`, `--fixed-fps 60`). FireFx: 4 camadas de Gelo (ar, chão, acertos, Frio/congelado;
    `IC_*`) e as luzes `LIGHT_ICE` (18) e `LIGHT_AURORA` (19) em `fx_glow.gdshader`. ShotSystem: looks 75 (Estilhaço: cristal com rastro de cintilas),
    76 (Lança: pingente com sulcos e base partida), 77 (Nevasca: bola de neve que gira com riscos de vento) e 78 (Sopro: baforada de vapor) no
    `shot_blob.gdshader`; `_ice_evo` (só desenho) leva a evolução em `COLOR.r`. AreaSystem: camada viva de Gelo (`_draw_ice`: alvo e pedra do Granizo
    caindo, campo de gelo do Alude); o Granizo e o campo saíram das marcas provisórias do `_draw`.
  - Ganchos (só chamadas de desenho): `area_system.gd` `_beam` (Raio de Gelo, Raio Aurora e o cristal da Ventisca), `_aura` (Neve em Pó), `_frost_wave`
    (onda do Vento Gelado), aterrissagem do `METEOR` (estouro do Granizo), `LEAP` de Gelo (estouro do cristal, do Frio Polar ou da avalanche menor do P5,
    escolhido pelo id), `_stun_zone_fx`/`_stun_burst_fx` (Liofilização: o chão cristaliza, espinhos rompem e o vapor sobe; saiu o `F_FROST`/aviso das
    formas), `_stun_zone_burst` (bloco de gelo nos atingidos pela Liofilização), `_shove` (Avalanche); `shot_system.gd` nova (tempestade da Nevasca),
    `_fire_cone` (cone de vapor do Sopro), `_collide` (flor de geada no crítico do Sopro), `_shard_cone` (lascas do Carambano), `_end_fx`/`_expire`
    (acertos e pó do floco que acaba); `horde_system.gd` e `wild_enemy.gd`: `cold_add` (bloco de gelo ao congelar), `brittle_take` (estalo ao gastar o
    quebradiço) e a marca de Frio/quebradiço na batida lenta, fora da fila (geada que sobe dos pés com os acúmulos, cristais com 4+, pingentes e neblina
    com 6+; rachaduras claras no quebradiço); `move_caster.gd`: lançamento (floco-selo / cortinas) e o nó único `IceAura` (flocos e anel de geada da
    Paisagem Nevada, floco-selo com 4+; cortina de aurora atrás e véu na frente do Velo Aurora).
  - Tetos por tique: acertos pequenos 8; estalos do quebradiço e lascas do Carambano 4; blocos de gelo 6. As marcas usam a camada própria (192, descarta a mais velha).
  - Estresse (Snorunt, `meas_ice.sh` e `meas_ice10.sh`, 2 rodadas cada, 0 erros, abates iguais antes e depois; antes = `base_t6gelo` → depois, ms avg /
    p99): `ref` 11,0–11,7 / 21,5–23,9 → 10,9–11,2 / 21,1–21,3; `ref_cast` 13,3–13,9 / 26–29 → 12,9–13,7 / 25,5–27,8; Raio 10,5–10,6 → 10,1–10,2; Neve
    10,7–10,9 → 10,6–10,9; Granizo 11,3 → 10,5–10,7; Estilhaço 10,7–10,9 → 10,9; Liofilização 11,1–11,3 → 10,7–10,9; `ice_all` 11,6 / 20,4–21,6 → 11,2 /
    19,9–20,1; `ice_evo` 11,2 → 11,2; `ice_cast` 14,3 / 27,1 → 13,9–14,2 / 26,4–27,0; `ice_evo_cast` 15,0–15,1 / 27,8–28,0 → 14,7–14,9 / 27,2–27,3;
    novos: Nevasca 10,4–10,6 → 10,5–10,6; Sopro 9,9–10,4 → 10,0–10,2; Lança 10,3–10,5 → 10,4–10,5; Avalanche 10,6–10,8 → 10,5–10,9; Aurora 10,7–11,3 →
    10,2–10,3; `ice10_all` 11,9–12,3 → 11,5–11,6; `ice10_cast` 12,6–12,7 / 24,2 → 12,8–12,9 / 24,3–24,5; `ice10_evo_cast` 13,0–13,1 / 20,9–21,3 →
    13,3 / 21,6–21,8. Custo −0,5 a +0,3 ms (dentro do ruído). Nós: +4 fixos sem golpe de Gelo (as 4 camadas novas do FireFx) e +5 a +87 fixos nos casos
    de Gelo (FireFx, partículas e camadas vivas passam a nascer); nenhum por golpe ou inimigo (o `check_ice_t6` lança os 10 ataques e as evoluções duas
    vezes e confere a contagem de nós). Duas rodadas de antes (`ice_hail r1`, `ice_cast r2`) não imprimiram números; ficou a outra rodada.
  - Verificado: `check_ice_t1` a `t6`, `check_moves_t1_levels`, `check_ghost_t6`, `check_dark_t6`, `check_aco_t6`, `check_fada_t6`, `check_dragao_t6`
    passam, 0 `SCRIPT ERROR`; capturas em janela (GL Compatibility) dos 10 ataques, das 5 evoluções, das marcas e dos 2 potenciadores, sem erro de
    shader (`cap_ice.gd`/`caps_ic.sh` no scratchpad).
  - Limites: os pares (P1–P7) não têm brilho próprio; o Frio com 1 acúmulo é discreto (só a base do corpo); a evoluída do Raio é muito clara no
    primeiro instante; o bloco de gelo da Liofilização fica no ponto do acerto (o alvo está atordoado) e pode somar com o do congelamento do Frio no
    mesmo inimigo; a pedra de granizo é desenhada como esfera de gelo; não foi visto em partida real com hordas (só estresse e clareira). Achado de
    lógica, não mexido: `blast_later` (par P5) não zera `width[i]`, então o `LEAP` de Gelo da avalanche menor usa um `width` que sobrou no índice para
    o Frio a mais em `_cold_ring`.
- **T7 (2026-12-08) — equilíbrio e fechamento.**
  - **Correção de lógica achada no T6:** `blast_later` não zerava `width`, e o `LEAP` de Gelo lê `width` como Frio extra; agora zera (a avalanche menor do P5 não herda Frio de outra entrada). Checks `ice_t1` a `ice_t6` seguem OK.
  - **Bot depois** (modo fácil, 900 s, sementes 1 a 4, soma de abates): Cubchoo 1078, Snorunt 947, Vanillite 944, Bergmite 911; **média 970** contra 720 antes (+35%; mediana alvo ≈ 1004, faixa 800–1200). **Dentro da faixa**: o dano ×1,7 não foi necessário (o Frio e o congelar já levaram o tipo para a faixa). O bot usa só o golpe inicial e não equipa potenciadores, então não mede os pares.
  - **Suíte completa** (`--fixed-fps 60`, agora com os checks de Fantasma e Gelo): 177 testes, 0 falhas, `save.json` igual ao de antes (`SAVE_IGUAL`).
  - **Estresse** (Snorunt, 2 rodadas, 0 erros, abates iguais entre rodadas; ms avg / p99): `ref` 10,9 / 19,7–20,7; `ref_cast` 13,2–13,5 / 25,6–27,9; os 5 antigos sozinhos 10,4–10,8 / 19,0–20,5; os 5 novos sozinhos 10,0–10,7 / 18,2–20,7; `ice_all` 11,4–12,1; `ice_evo` 11,0–11,3; `ice_cast` 13,9 / 26,2–27,2; `ice_evo_cast` 14,6–14,7 / 26,2–26,9; com os 10 ataques: `ice10_all` 11,6–11,8 / 20,5–21,0, `ice10_cast` 12,7–12,9 / 24,1–24,3, `ice10_evo_cast` 13,6–13,8 / 24,7–25,6.
    Todos abaixo de 16,7 ms de média; sem diferença do T6 (ruído de até 0,3 ms) e do antes do T0 (`ref` 11,3, `ice_cast` 13,2–13,6, `ice_evo_cast` 13,3).
  - **Não verificado:** os 12 golpes na tela de cartas (UI) e uma partida real com hordas, a olho; o bot não cobre buffs nem pares.
