# Plano: golpes de Dragão (regra do tipo + Ferida + evoluções + 1 golpe novo + pares que combinam)

- Data: 2026-12-06
- Estado: **concluído em 2026-12-07** (T0 a T7 feitos).
- Pedido original (dono), repetindo o que foi feito com Lutador e Pedra: (A) refatorar os ataques que já existem (animação,
  equilíbrio e evoluções que hoje são genéricas e sem efeito marcante); (B) planejar ataques e potenciadores novos da franquia, de
  modo que o tipo fique com **12 golpes no total** (10 ataques + 2 potenciadores); e pensar em **sinergias entre os golpes do tipo**
  para o jogador montar a combinação de que mais gosta (sem texto na carta, no estilo Fogo Fátuo com Brasa). Pedido de hoje: "vamos
  seguir com os golpes do tipo Dragão".
- Regra do dono que vale aqui: todo trabalho visual vai para um subagente Opus 5.5, esforço médio (T6).
- Fonte no web (`origin/main`, commit `a31cc598`): `js/data/type-status.js` (Ferida, `dragonMul`), `js/systems/combat-dragon.js`
  (374 linhas, todo o comportamento do tipo), `js/data/moves/dragon.js`, `docs/ataques/dragao-fichas.md` (as fichas aprovadas lá).

## 1. Resultado visível ao jogador

- O Dragão passa a ser o tipo do **caçador**: quanto mais ferido o inimigo, mais forte o dano (a regra do tipo), e os golpes
  **abrem** a ferida (Sopro, Cauda, rugido do Enfado), **caçam** o mais ferido (Pulso, fragmentos do Meteoro, ramos da Fúria, bote da
  Garra) e **rematam** (Fúria em dobro, Garra com crítico).
- Os 9 ataques de hoje deixam de ser "projétil/área genérica": cada um faz o que a ficha diz, com **evolução que muda o golpe**
  (ramos de chama, cortina de brasas, bote, rugido final, fragmentos que explodem, salto do pulso, cauda de ida e volta, escamas
  que furam, fendas em cruz).
- Entra o **10º ataque** (proposta: Dracoflechas, ver 4.3) e 6 **pares** de golpes que se reforçam, sem texto na carta.
- Cada golpe tem desenho próprio violeta/lilás (hoje todos usam o desenho provisório).

## 2. Fora de escopo

- Outros tipos; o estado de Fada/Aço/Sombrio/Fantasma/Gelo. Coop, PvP, discos (MT) e Firebase (CLAUDE.md 2.4).
- Mexer nos potenciadores (Dança do Dragão e Alma Estrondosa funcionam e ficam como estão; só entram nos pares e ganham desenho).
- Clima e habilidades.

## 3. Contexto: o que já existe no port e o que falta

Os 9 ataques e os 2 potenciadores **já estão em `data/moves.json`**, com os números e os campos do web (`woundK`, `wound`, `fork`,
`curtain`, `pounce`, `roar`, `tire`, `fragBlast`, `leap`, `tailBack`, `shedPierce`, `cross`...), e o Frenesi (`syn_frenzy`) já existe
na carta de melhoria e em `combat.gd` (`frenzy_hit`). O que falta é o **comportamento**: pelo `docs/ataques-mapa.md`, nenhum desses
campos é lido por script, e o tipo não tem estado. Também não achei no código a regra do tipo (`dano × (1 + 0,75 × vida perdida)`);
o T0 confirma e, se faltar, ela entra no T1.

| Golpe (id) | Forma | Números de hoje (dados) | Evolução já nos dados (não funciona) |
| --- | --- | --- | --- |
| Fúria do Dragão (`dragon-rage`) | beam | cd 1,0 · dano 22 · alcance 230 · largura 34 · `woundK` 2 | ×1,6 dano, +10% alcance, **2 ramos** (`fork`) |
| Sopro do Dragão (`dragon-breath`) | cone | cd 0,8 · dano 6 × 5 baforadas · arco 0,9 · `wound` | ×1,4, +2 baforadas, **cortina** de brasas (`curtain` 1,2 s) |
| Garra de Dragão (`dragon-claw`) | melee | cd 0,55 · dano 19 · raio 63 · arco 2,25 · `critVsWound` 0,3 | ×1,5, **bote** (`pounce`) |
| Ultrage (`outrage`) | spin | cd 3,0 · dano 7 × 8 golpes a cada 0,25 s · `crescendo` 0,08 · `tire` 1 | ×1,5, sem cansaço e **rugido** (`roar`) |
| Meteoro do Dragão (`draco-meteor`) | meteor | cd 3,4 · dano 50 · raio 68 · 4 fragmentos · `dense` | ×1,5, +2 fragmentos que **explodem** (`fragBlast` 32) |
| Pulso do Dragão (`dragon-pulse`) | homing | cd 0,85 · dano 26 · `prey` · `leap` 1 | ×1,5, maior, **+2 saltos** e fura 1 |
| Cauda do Dragão (`dragon-tail`) | melee | cd 0,95 · dano 26 · arco 3 · empurra 240 · `rear` · `wound` | ×1,4, **volta pela frente** (`tailBack` 0,7) |
| Rajada de Escamas (`scale-shot`) | projétil | cd 0,8 · dano 7 × 2 a 5 · `shed` | ×1,4, +1 linha, **escamas furam** com a muda completa |
| Fenda Espacial (`spacial-rend`) | vortex | cd 3,0 · dano 8 · raio 70 · `rift` 150 · `closeDmg` 4 | ×1,6, **duas fendas em cruz** (`cross`) |
| Dança do Dragão (`dragon-dance`) | buff | +9% ataque físico, +7% velocidade, 5 acúmulos, 7 s | não evolui |
| Alma Estrondosa (`clangorous-soul`) | buff | +7% ataque, +7% especial, +5% defesa, +7% velocidade, custa vida | não evolui |

### 3.1 Regras do web a portar (de `type-status.js` e `combat-dragon.js`)

- **Regra do tipo:** golpe de Dragão causa `dano × (1 + 0,75 × k × vida perdida)`, `k` = `woundK` do golpe (padrão 1; a Fúria usa 2).
  Vida perdida = `1 − vida/vida máxima`, mais **0,25 se o alvo está Ferido** (teto 1). Vale contra chefe; o número de dano sai
  violeta acima de ×1,15. (Vida cheia ×1,0; metade ×1,375; quase morto ×1,75; Fúria: ×2,5 quase morto.)
- **Ferida (`wound`):** estado do inimigo, **cap 1, 4 s, renova** (não reaplica se ainda tem mais de 3,4 s). Só os golpes com o campo
  `wound` aplicam (Sopro, Cauda, rugido do Enfado, brasas da cortina); o tipo não ganha "aplica em todo golpe".
- **Mira `prey`:** os `n` inimigos com **menor % de vida** (Ferida conta) dentro de um raio; inimigo de vida cheia só se não houver
  ferido. Usada pelo Pulso, pelos fragmentos, pelos ramos da Fúria e pelo bote da Garra.
- **Garra:** crítico +30% contra alvo com 50% ou mais de vida perdida (Ferida conta). **Bote** (evolução): se alguém no arco
  fica com menos de 30%, salta até 110 px para o mais ferido a até 150 px, 0,2 s invulnerável, recarga 1,2 s, e rasga de novo.
- **Enfado:** `gap` 0,25 s entre golpes, cada golpe `+8%` do anterior (`crescendo`), ao fim `tire` 1 s de cansaço (−15% velocidade);
  evoluído: sem cansaço e **rugido** de raio 90, dano ×1,5, empurra 160 e aplica Ferida.
- **Meteoro:** cai no **grupo mais denso** (centro = média dos vizinhos a um raio); no impacto, `frags` fragmentos de 40% do dano
  voam para os mais feridos a até 160 px; evoluído: cada fragmento explode (raio 32, mesmo dano, sem repetir o alvo).
- **Pulso:** vai ao mais ferido a até 300 px; se rematou ou deixou com menos de 15%, **salta** para o próximo mais ferido a até 140 px
  (`leap`); evoluído, fura 1.
- **Cauda:** golpe **para trás** (oposto à mira) com empurrão forte e Ferida; evoluído, 0,15 s depois um segundo golpe pela frente
  (×0,7, empurrão menor).
- **Escamas:** cada rajada soma 1 de **Muda** (cap 3, 2,5 s): +6% velocidade e −5% defesa por acúmulo; evoluído, com 3 de Muda as
  escamas furam 1.
- **Fenda:** perpendicular à mira, 1 s, puxa para a **linha** (até 70 px) e fere a cada 0,4 s; ao fechar, corte `×closeDmg` (4);
  evoluído, duas fendas em X.
- **Frenesi:** já existe (cap 5, 3 s, +6% de dano de Dragão por acúmulo, sobe ao acertar quem tem menos de 30% de vida).

## 4. Os 12 golpes (proposta)

**Identidade do tipo:** abrir a ferida e caçar o ferido (do web). Papéis: **Abrir** (Sopro, Cauda), **Caçar** (Pulso, Meteoro, Garra
evoluída), **Remate** (Fúria, Garra), **Controlar** (Fenda), **Fúria** (Enfado), **Mobilidade** (Escamas).

### 4.1 Evoluções dos 9 ataques que existem (já definidas nos dados; passam a funcionar)

As evoluções do web já são impactantes (mudam o golpe), então ficam; o trabalho é fazê-las funcionar e **medir**. Cada uma também tem
a escada de 4 melhorias já em `moves.json`. Pontos a conferir no T0 contra o web: `evo_needs` (`atk`, `shots`, `spd`, `syn_frenzy`,
`syn_meteor`, `atk`, `def`, `syn_multi`, `syn_vortex`) e a escada `dbreath/rampage/draco/dpulse/garra`.

### 4.2 Os potenciadores (2)

Dança do Dragão e Alma Estrondosa continuam como estão (sem evolução, como no web).

### 4.3 O 10º ataque (novo) — perguntas Q2

O web descartou 8 candidatos (Dracoflechas, Carga Dragão, Golpe Bis, Ciclone, Distorção, Vasto Impacto, Dracoenergia, Núcleo Castigo).
O Dragão já tem os 9 papéis cobertos, então o 10º deve **reforçar o tema do caçador** sem repetir forma:

| Candidato | Ideia | Por que sim | Por que não |
| --- | --- | --- | --- |
| **Dracoflechas** (`dragon-darts`) *(proposta)* | duas flechas de energia que miram **dois alvos diferentes** (os mais feridos) e **voltam** para a mão (boomerang) | caça por vida em área aberta, dá o par com o Pulso; Dragapult é do tipo | repete a mira do Pulso; o vai-e-volta existe no Psicocorte |
| Carga Dragão (`dragon-rush`) | investida que atravessa e atordoa | mobilidade | seria mais um dash |
| Rugido do Tempo (`roar-of-time`) | círculo onde o tempo para 1,2 s e o dano se acumula | identidade forte | caro; parecido com atordoamento em área |

Proposta: **Dracoflechas** como forma `boomerang` já existente (Psicocorte), com `prey` de 2 alvos; evolução **"Dracoflechas Gêmeas"**
(`dart`): ×1,4 dano, +1 par de flechas e, ao voltar, cada flecha **estoura** (raio 36, 50% do dano) no ferido que ainda acompanha.
Números de partida (ajuste fino pelo bot no T7): cd 1,1 · dano 15 por flecha · velocidade 340 · 2 flechas · `prey` 2 · `wound` 0.

## 5. Pares que combinam (sinergia sem texto na carta)

Cada par muda o comportamento de um golpe **se o outro estiver equipado**, e cada efeito é visível. Valem também para companheiros
com o mesmo conjunto.

| Par | Quem lê quem | Efeito |
| --- | --- | --- |
| **P1 — Fúria + Sopro** | o raio lê as brasas da cortina | brasas flutuantes que o raio toca **explodem** (40 px, 40% do dano do raio) e renovam a Ferida |
| **P2 — Fenda Espacial + Meteoro** | o cometa lê a fenda | com uma fenda aberta, o meteoro cai **na linha da fenda** (centro dos puxados) com +25% de raio e +30% de dano |
| **P3 — Cauda + Enfado** | o Enfado lê a Ferida da Cauda | cada inimigo Ferido dentro da fúria soma **+1 ao crescendo** (golpe seguinte +8% a mais), até +4 |
| **P4 — Pulso + Escamas** | o pulso lê a Muda | com 3 de Muda, o pulso ganha **+1 salto**; cada salto renova 1 s da Muda |
| **P5 — Dança do Dragão + Garra** | o bote lê a dança | cada acúmulo de Dança encurta **0,1 s** a recarga do bote da Garra (de 1,2 s para até 0,7 s) |
| **P6 — Alma Estrondosa + Enfado** | o cansaço lê a alma | cada acúmulo da Alma encurta **0,2 s** o cansaço (com 5, o Enfado não cansa) |

Se o 10º ataque entrar, ele ganha o P7 (opcional, fora dos 6): **Dracoflechas + Meteoro** — os fragmentos e as flechas não escolhem o
mesmo alvo no mesmo tick (os dois caçam, mas se dividem).

## 6. Equilíbrio

- **Medir:** bot em modo fácil, 900 s, 4 sementes, com Dratini (147), Bagon (371), Axew (610) e Goomy (704) (Dragão puro, primeiro
  estágio), e um Dragão duplo (Charizard ou Dragonite, se existir como inicial do bot), comparando com os controles nas **mesmas
  sementes**.
- **Meta:** soma de abates dentro de **±20% da mediana** dos tipos já reformulados (≈ 1004 hoje; Fogo e Fantasma estão sendo
  balanceados por outro subagente, então reler a mediana no T7). Ajuste por `dmg` e `cd`, não por código.
- **Cuidados:** a regra do Dragão dobra o dano em quem está ferido (a Fúria até ×2,5): o tipo deve ficar **abaixo** dos outros no
  começo da luta e **acima** no fim. O Meteoro e a Fenda não têm estimativa confiável (o harness do web não mede); o bot decide.
  O Frenesi (+6%/acúmulo, 5) e a Ferida (+25% de vida perdida) somam: vigiar a soma no T7.
- **Desempenho:** 60 FPS com os 10 ataques lançando; abates iguais entre as duas rodadas; sem alocar no laço (ramos, fragmentos,
  brasas e flechas em arrays de capacidade fixa).

## 7. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T0 | Base | cópia do projeto; medição antes (bot com os 9 ataques de hoje, estresse); conferir os números dos dados contra o web e anotar; confirmar se a regra do tipo existe | números no registro |
| T1 | Ferida e regra do tipo | estado Ferida (cap 1, 4 s) na horda e nos nós (arrays tipados); `dragon_mul` com `woundK` e a Ferida; `prey_pick`; gancho no `strike` | check com a tabela 3.1 |
| T2 | Mecânica base dos 9 | `rear` e `wound` da Cauda; `gap`/`crescendo`/`tire` do Enfado; `dense` e `frags` do Meteoro; `prey`/`leap` do Pulso; `shed` das Escamas; `critVsWound` da Garra; `woundK` da Fúria | check por golpe |
| T3 | Evoluções | `fork`, `curtain` (brasas), `pounce`, `roar`, `fragBlast`, `leap` extra e fura, `tailBack`, `shedPierce`, `cross` | check por golpe e evolução |
| T4 | 10º ataque | Dracoflechas com escada de 4 melhorias e evolução | check do golpe |
| T5 | Pares | P1 a P6 (e P7), lidos se o outro golpe está equipado | check par a par; medição |
| T6 | Visual | **subagente Opus 5.5 médio:** 10 golpes, evoluções, Ferida (marca no inimigo), número violeta, pares | folha de capturas; medição |
| T7 | Fechamento | suíte, desempenho, bot (equilíbrio da seção 6), `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` | números no plano; `save.json` igual |

## 8. Perguntas abertas (com a minha proposta)

- **Q1 — "12 no total":** 10 ataques + 2 potenciadores (como Lutador e Pedra); o Dragão tem 9 ataques, então entra **1 novo**.
  *Proposta: assim.*
- **Q2 — O 10º ataque:** Dracoflechas, Carga Dragão ou Rugido do Tempo (4.3)? *Proposta: Dracoflechas.*
- **Q3 — Ferida e regra do tipo como no web** (cap 1, 4 s, +25%, `woundK`)? *Proposta: sim, sem mudar os números.*
- **Q4 — Evoluções do web mantidas** (as 9 de 4.1, já impactantes), em vez de redesenhar. *Proposta: manter; só trocar se a medição
  mostrar golpe fraco ou forte demais.*
- **Q5 — Enfado com cansaço** (−15% velocidade por 1 s a cada fúria): aceitar, encurtar ou sem cansaço? *Proposta: aceitar, com o P6
  para quem investe na Alma Estrondosa.*
- **Q6 — Bote da Garra move o jogador sozinho** (110 px, 0,2 s invulnerável, recarga 1,2 s). *Proposta: sim, como no web.*
- **Q7 — Rajada de Escamas com −5% de defesa por Muda** (fiel ao web) ou só velocidade. *Proposta: fiel, com ×3 de Muda no máximo.*
- **Q8 — Pares:** os 6 de 5 (e o P7). Quer trocar algum? *Proposta: esta lista.*
- **Q9 — Subagente do visual:** Opus 5.5, esforço médio, como no Lutador e na Pedra. *Proposta: sim (regra permanente).*

## 9. Critérios de aceite

1. A regra do tipo e a Ferida batem com a seção 3.1, conferidas em check (multiplicador por vida perdida, `woundK`, Ferida +25%, 4 s,
   renovação, cap 1).
2. Os 10 ataques existem, saem nas cartas do tipo Dragão e as 10 evoluções fazem o que a seção 3 diz, em check por golpe.
3. Cada par P1 a P6 muda o resultado de forma medida (com o par × sem o par).
4. Os 10 golpes, as evoluções e a Ferida têm visual próprio, em capturas.
5. Estado novo e golpes em arrays tipados, sem alocar no laço; abates iguais entre execuções.
6. Sem regressão: sem golpe de Dragão, mesmas mortes e custo; 60 FPS de média também com os 10 ataques lançando.
7. Equilíbrio dentro da meta da seção 6 (ou desvio justificado no plano).
8. Suíte inteira passa e `save.json` fica igual.

## 10. Riscos

- A regra do Dragão é um multiplicador por golpe, lido do `hp_ratio` do alvo: precisa ser uma conta barata no `strike`
  (já há `_p_dragon` por perfil), sem alocar.
- O bote e a Cauda movem/empurram o jogador e os inimigos: respeitar colisão do mapa (`walk_grid`), como o `dash` existente.
- O Meteoro no "grupo mais denso" é O(n²) em n ≤ ~60 inimigos no alcance, uma vez a cada 3,4 s: usar a grade espacial da horda, não
  laço duplo cru.
- Os ramos, fragmentos, brasas e flechas são muitas entidades pequenas: arrays de capacidade fixa (como o terreno de Terra e as
  pedras de Pedra), nunca um nó por entidade.
- Dois subagentes mexendo em `data/moves.json` e `data/balance.json` ao mesmo tempo (o de Fogo e Fantasma está ajustando números de
  Fogo e Fantasma): este plano **só lê** esses arquivos até o T1; as escritas de Dragão esperam o outro terminar.

## 11. Registro

- **T0 (2026-12-06) — base:** cópia do projeto de antes em `base_dragao` (scratchpad; com `assets` por link e o cache `.godot`, senão não roda).
  - **Números conferidos contra o web** (`js/data/moves/dragon.js`): os 9 ataques e os 2 potenciadores batem. Os golpes de corpo a corpo estão nos
    dados **já com o bônus de corpo a corpo** do web: Garra 16 → 19 de dano, raio 50 → 63, arco 1,8 → 2,25 (a ficha: "19 com o bônus"); Cauda 22 → 26, raio
    52 → 65, arco 2,6 → 3,0 (o teto). Os demais (Fúria 22, Sopro 6 × 5, Enfado 7 × 8 a cada 0,25 s, Meteoro 50, Pulso 26, Escamas 7 × 2 a 5, Fenda 8) são iguais.
    Os `evo_mods` já trazem `fork`, `curtain`, `pounce`, `roar`, `fragBlast`, `leap`, `tailBack`, `shedPierce` e `cross` com os números da ficha.
  - **A regra do tipo não existe no port:** não há `dragon_mul`, vida perdida nem Ferida em `combat.gd`, `horde_system.gd` ou `wild_enemy.gd`; só o Frenesi
    (`frenzy_*`) e o perfil `_p_dragon`. Entra no T1.
  - **Bot antes** (modo fácil, 900 s, sementes 1 a 4, soma de abates; morre aos 110–235 s): Dratini (147) 503, Bagon (371) 453, Axew (610) 556, Goomy (704) 506;
    **média 505**, ou seja, o Dragão hoje está na mesma faixa baixa de Fogo e Fantasma (~500), longe da mediana ≈ 1004 (meta de ±20%: 800 a 1200).
  - **Estresse antes** (`--fixed-fps 60 --disable-vsync`, 1000 inimigos, Dratini, 2 rodadas; abates iguais entre as rodadas; sem erro de script): `ref` 8245 e
    `ref_cast` 7844 (iguais aos de sempre); um golpe só: Fúria 8400, Sopro 8339, Garra 8974, Enfado 5913, Meteoro 5953, Pulso 8603, Cauda 8916, Escamas 8628, Fenda 8898;
    os 9 juntos `dra_all` 9536; evoluídos `dra_evo` 5543; `dra_cast` 10964; `dra_evo_cast` 12352. **As médias de ms (10 a 44) estão contaminadas** pelo subagente
    de Fogo e Fantasma que roda bots ao mesmo tempo; só abates e contagem de nós valem como comparação (as médias serão remedidas no T7).
  - Scripts de medição no scratchpad: `meas_dragao.sh <dir>`, `dra_t0.sh`; os resultados em `dra_t0.txt` e `dra_bot_antes.txt`.
- **T1 (2026-12-06) — Ferida e regra do tipo** (só lógica; o desenho vem no T6):
  - Dados: `balance.json` `status.wound_dur` 4,0, `wound_refresh` 3,4, `dragon_lost_k` 0,75, `wound_lost` 0,25 (`_src`: `type-status.js` FIELD wound, `dragonLost`,
    `dragonMul`; `combat-dragon.js` wound) e `Balance.wound_*`/`dragon_lost_k`.
  - Estado: `HordeSystem.wound_left` (`PackedFloat32Array`, descontado no tique de estados, swap-remove e reset no spawn) e `WildEnemy.wound_left` para os nós;
    `wound_add` renova para 4 s só se sobram ≤ 3,4 s e não acumula (cap 1 = só o tempo).
  - `Combat`: perfil ganhou `_p_wound` (campo `wound` do golpe de Dragão) e `_p_woundk` (`woundK`, padrão 1); `strike` multiplica golpes de Dragão por
    `dragon_mul(ref, k)` = 1 + 0,75 × k × vida perdida (a Ferida soma 0,25, teto 1; vale também em chefe) e, depois do dano, `wound_apply`;
    `is_wounded`, `dragon_lost`, `dragon_mul` e a mira **`prey_pick`** (até 8 alvos de maior vida perdida a um raio, desempate pelo mais perto, com lista
    de excluídos; buffers próprios, sem alocar), pronta para o Pulso, o Meteoro, a Fúria e o bote.
  - Check `tools/check_dragao_t1.gd` (`DRAGAO_T1_OK`, `--fixed-fps 60`): vida cheia ×1,0, metade ×1,375 (137), 10% ×1,675 (167); Fúria (k 2) metade ×1,75 e 10% ×2,35;
    outro tipo não lê a regra; Ferido com vida cheia ×1,1875, com metade ×1,5625, com 10% teto ×1,75; só o Sopro fere (a Garra e outro tipo não); dura 4 s (3,9 s
    ainda, 4,1 s sumiu); com 3,0 s sobrando renova, com 3,8 s não; ordem do `prey_pick` (C, B, D), raio, excluído, sem inimigos e o nó (chefe) com Ferida e na mira.
  - Ajuste de check consequente: `check_moves_t2_syn.gd` (dano do Frenesi) agora conta a regra do tipo: 100 × 1,06 × 1,612 = 170 (antes 106).
  - Suíte: 142 checks, **3 falhas que não são daqui**: `check_t5`, `check_t6` e `check_wisp` (números de Fogo), que passam na cópia de antes (`base_dragao`); vêm dos
    dados de Fogo e Fantasma que o subagente de balanceamento está mudando (`data/moves.json`, ele mexeu em 10 golpes de Fogo e 8 de Fantasma; nenhum de Dragão
    mudou, conferido). `save.json` igual. Os checks de Dragão e Frenesi passam.
  - Estresse (2 rodadas, abates iguais, 0 erros; ms 10,0–11,6 sem os bots de antes): com o Dratini, um golpe só: Fúria 8716 (antes 8400), Sopro 8534 (8339), Garra 8149
    (8974), Enfado 5770 (5913), Meteoro 8250 (5953), Pulso 8947 (8603), Cauda 9477 (8916), Escamas 8349 (8628), Fenda 9421 (8898); os 9 juntos 10007 (9536),
    evoluídos 7648 (5543), `dra_cast` 12409 (10964), `dra_evo_cast` 11853 (12352). Os abates mudam porque a regra do tipo agora vale. **`ref` e `ref_cast`
    não são comparáveis com o T0** (5852 e 10271 contra 8245 e 7844): o elenco de referência usa golpes de Fogo e o outro subagente os alterou.
  - Limites: sem desenho da Ferida nem do número de dano violeta (T6); `critVsWound` da Garra e o resto das mecânicas base ficam para o T2.
- **T2 (2026-12-06) — mecânica base dos 9 golpes** (só lógica; o desenho vem no T6; as evoluções ficam para o T3):
  - Dados: `balance.json` ganhou a seção `dragon` (`tire_slow` 0,15, `shed_cap` 3, `shed_dur` 2,5, `shed_spd` 0,06, `shed_def` 0,05, `crit_wound_below` 0,5,
    `frag_dmg` 0,4, `frag_reach` 160, tempo de voo do fragmento 0,14 a 0,34 s a 520 px/s, `leap_below` 0,15, `leap_reach` 140, `leap_life` 0,6, `prey_reach` 300) e
    `Balance.dragon`/`dragon_crit_below`. Os números de cada golpe já estavam nos dados.
  - **Garra** (`critVsWound`): `Combat` ganhou `_p_crit_wound`; `crit_chance` soma +30% se a vida perdida (com a Ferida) é ≥ 50%.
  - **Cauda** (`rear`): o arco sai para trás (`area_system.gd`, ramo `melee`); a Ferida e o empurrão já vinham do `strike`.
  - **Enfado** (`gap`, `crescendo`, `tire`): o `gap` já era lido; cada golpe bate `1 + 0,08 × golpes dados` (`fix_aim` guarda o contador, 8 golpes de 100 = 1024); ao fim da
    fúria o jogador fica cansado `tire` s (`Charmander.tire_t`, −15% de velocidade); o evoluído (tire 0) não cansa.
  - **Meteoro** (`dense`, `frags`): cai nos grupos mais densos (`_dense_pick`: até 256 candidatos, centro dos vizinhos a um raio, os seguintes a mais de 1,2 raio; buffers
    fixos) e, ao cair, `frags` fragmentos de 40% voam para os mais feridos a até 160 px (`PEND_SHARD`, `Combat.prey_pick`, 0,14 a 0,34 s).
  - **Pulso** (`prey`, `leap`): cada pulso sai direto para um alvo diferente de maior vida perdida (`ShotSystem._hunt_targets`) e, se rematou o alvo ou o deixou com menos de
    15%, segue para o próximo mais ferido a até 140 px que ainda não acertou (`_leap`, ganha 0,6 s de vida; `roll_n` conta os saltos, até `leap`).
  - **Escamas** (`shed`): cada rajada soma 1 de Muda (cap 3, 2,5 s: +6% de velocidade e +5% de dano recebido por acúmulo, `Charmander.shed_add`); aqui já ao disparar, no web só
    ao acabar a rajada (≤ 0,3 s depois). Só vale para quem tem `shed_add` (o jogador).
  - **Fenda** (`rift`, `closeDmg`): era um vórtice comum; agora a fenda de `rift` px, perpendicular ao jogador→alvo, puxa para a LINHA, fere a 0,7 do raio a cada 0,4 s e ao fechar
    corta ×`closeDmg` (4) quem está a 30 px da linha; evoluída (`cross`), duas fendas em X (±0,7 rad). `fix_aim`/`width` do vórtice guardam o ângulo e o meio comprimento.
  - Check `tools/check_dragao_t2.gd` (`DRAGAO_T2_OK`, `--fixed-fps 60`): crítico da Garra (0 com 40% perdidos, +30% com 50%, e com 25% + Ferida), Cauda atrás sim e à frente não e
    ferindo, Garra à frente, Enfado 1024 e cansaço (−15% e passa em 1 s, evoluído sem), Meteoro no grupo e não no sozinho mais perto, fragmento de 55 no mais ferido e nenhum com `frags` 0, Pulso
    no mais ferido (137) e não no da frente, salto e sem salto com `leap` 0, Muda 1 a 3 (+6% a +18% de velocidade, +15% de dano recebido, passa em 2,5 s), fenda que puxa, corta (≥ 700) e em X.
  - Suíte: 143 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas, abates iguais, 0 erros, 10,1–10,8 ms de média; Dratini, um golpe só): Fúria 8716, Sopro 8534, Garra 8149,
    Enfado 8805 (antes 5770), Meteoro 9043 (8250), Pulso 8656 (8947), Cauda 7824 (9477), Escamas 8349, Fenda 8367 (9421); os 9 juntos 5950, evoluídos 7323, `dra_cast` 12543, `dra_evo_cast` 12072.
    Os abates mudam porque os golpes agora fazem o que a ficha diz; o equilíbrio é do T7.
  - Limites: sem desenho próprio (a fenda e os fragmentos usam marcas genéricas ou nenhuma); a Muda não vale para companheiros; os campos das evoluções (`fork`, `curtain`, `pounce`, `roar`, `fragBlast`,
    `tailBack`, `shedPierce`, `leap` extra e `cross`) seguem sem leitor até o T3 (o `cross` e o `leap` já funcionam por serem lidos junto do golpe base).
- **T3 (2026-12-07) — evoluções** (só lógica; o desenho vem no T6; cada evolução com a forma normal ao lado no check):
  - **Fúria, "a chama serpenteia" (`fork` 2):** do fim do raio saem chamas para os 2 mais feridos a até 80 px da linha, cada uma com 60% do dano do raio e a regra do tipo (`_fork`;
    o raio de ×1,6 de dano e +10% de alcance já vinham dos dados).
  - **Sopro, "as brasas ficam" (`curtain` 1,2 s):** a baforada que chega ao fim do alcance vira uma brasa (novo tipo `EMBER`, até 24 por golpe), que fere 40% do dano da baforada a
    cada 0,3 s em 24 px e deixa Ferida (`AreaSystem.ember`, chamado por `ShotSystem._expire`).
  - **Garra, bote (`pounce`):** se alguém no arco ficou com menos de 30%, o jogador salta até 110 px sobre o mais ferido a até 150 px (`Combat.prey_pick`, sem atravessar parede, com a
    janela sem dano do `_move_player`) e rasga de novo; recarga de 1,2 s (`_pounce_ready`).
  - **Enfado, rugido (`roar` 1,5):** ao fim da fúria, onda de 90 px com 150% do dano de um golpe que empurra 160 px e deixa Ferida (`_roar`); sem cansaço (já do T2).
  - **Meteoro, fragmentos que explodem (`fragBlast` 32, +2 fragmentos):** cada fragmento, ao chegar, estoura em 32 px com o mesmo dano, sem repetir o alvo (`_frag_blast`).
  - **Pulso, +2 saltos e fura 1:** os saltos e a perfuração vêm de `leap` e `pierce` somados pelos dados; o check prova 1 salto na forma normal e 3 na evoluída.
  - **Cauda, ida e volta (`tailBack` 0,7):** 0,15 s depois um segundo golpe pela frente com 70% do dano e 60% do empurrão (`PEND_TAIL`, `_tail_back`, perfil `#back` trocado só durante o golpe).
  - **Escamas, muda completa (`shedPierce`):** com a Muda no teto (3) as escamas atravessam mais um inimigo (somado ao `pierce` do tiro ao disparar).
  - **Fenda, em cruz (`cross`):** já funcionava (T2); o check confere 1 fenda na forma normal e 2 na evoluída.
  - **Correção de um erro do T1:** `Combat.prey_pick` guardava a vida perdida em 32 bits e comparava com o valor em 64 bits, então empates (por exemplo dois alvos com 10% de vida)
    saíam fora de ordem; agora os buffers são de 64 bits. O check do T1 ganhou o caso de empate (o mais perto vence).
  - Check `tools/check_dragao_t3.gd` (`DRAGAO_T3_OK`, `--fixed-fps 60`): ramos (105 e 69 de dano nos dois mais feridos com `woundK` 2, o de vida cheia e o a mais de 80 px de fora), brasas
    (nascem, ferem, ferem com Ferida e somem em 1,2 s; nenhuma sem a evolução), bote (salta e rasga; recarga; normal não salta), rugido (150, Ferida, empurra; normal não), fragmento que
    explode (40 no vizinho; normal não), saltos (normal 1, evoluído 3), volta da cauda (≥ 70 à frente; normal 0), escamas (perfura com Muda 3 só na evoluída), fendas.
  - Suíte: 144 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas, abates iguais, 0 erros, 10,1–14,2 ms de média; Dratini): um golpe só como no T2 (o Meteoro 8411 e os demais iguais);
    os 9 juntos 5918; evoluídos `dra_evo` **2633** (era 7323; as evoluções agora fazem o que a ficha diz, ver T7), `dra_cast` 12543 e `dra_evo_cast` 12587. Nós no `dra_evo` 1981 (antes 1614): a partida
    mudou (menos abates, mais inimigos vivos); nenhum nó novo por entidade.
  - Limites: sem desenho próprio dos ramos, das brasas, do bote, do rugido e dos fragmentos que explodem (T6); o bote ignora o buraco no mapa só pelo `solid` (como o `blink`); as brasas e o
    rugido do companheiro usam o jogador dele (não testado); a Muda não conta para companheiros.
- **T4 — 10º ataque (feito em 2026-12-07).** Dracoflechas (`dragon-darts`), forma `boomerang` com `prey`: cd 1,1 · dano 15 · velocidade 340 · 2 flechas · alcance 240.
  Escada de 4 melhorias (+1 flecha, +45% dano, +30% alcance, +1 flecha e +40% dano) e evolução "Dracoflechas Gêmeas" (×1,4 dano, +1 flecha, estouro ao virar).
  - Dados: `data/moves.json`; `balance.json` seção `dragon`: `dart_r 36`, `dart_burst 0.5`. Código: `_fire_boomerang` (mira por presa) e `_boomerang` (estouro) em `shot_system.gd`; `dragon-darts` em `NEW_MOVES` de `check_moves_t1_levels.gd`.
  - **Desvio:** o estouro acontece onde a flecha vira (não no ferido que ela acompanha na volta); fere quem estiver a até 36 px do ponto de virada.
  - Check: `tools/check_dragao_t4.gd` (`DRAGAO_T4_OK`): alvos diferentes, o menos ferido fica de fora, estouro só na evoluída, 2/3 flechas, volta e some. Suíte: 145 checks, 0 falhas; `save.json` igual.
  - Estresse (2 rodadas, abates iguais, 0 erros; Dratini): Dracoflechas só 8574 abates (11,5 ms), evoluída 9353 (11,2–11,5 ms); os 10 juntos 9048 (11,6 ms); 10 evoluídos com `--cast` 12283 (14,8–15,2 ms, p99 ≈ 30 ms; nós 1874). Sem nó novo por entidade.
  - Limites: sem desenho próprio (T6); números finos pelo bot no T7; P7 (Dracoflechas + Meteoro) entra no T5.
- **T5 — os pares (feito em 2026-12-07).** Lógica sem texto na carta; cada par lido só se o outro golpe/efeito existe. `has_move` em `area_system.gd` usa `MoveBag.has`.
  - **P1 Fúria + Sopro:** o raio (`_pop_embers`) detona as brasas que toca: 40 px, 40% do dano do raio, Ferida renovada pelo perfil do Sopro.
  - **P2 Fenda + Meteoro:** com fenda aberta (`_open_rift_index`) o meteoro do Dragão cai na linha dela, +25% de raio e +30% de dano.
  - **P3 Cauda + Enfado:** com a Cauda equipada, cada Ferido dentro da fúria soma ao contador do crescendo (até +4 por golpe do giro).
  - **P4 Pulso + Escamas:** com Muda 3, +1 salto; cada salto renova 1 s da Muda (`_muda_leaps`, `_muda_renew`).
  - **P5 Dança + Garra:** recarga do bote 1,2 s − 0,1 s por acúmulo da Dança (mínimo 0,7 s).
  - **P6 Alma + Enfado:** cansaço − 0,2 s por acúmulo da Alma (5 acúmulos: sem cansaço).
  - **P7 Dracoflechas + Meteoro:** os fragmentos não escolhem as presas das flechas em voo (`ShotSystem.dart_targets`). Desvio: só nesta direção (o plano pedia divisão mútua no mesmo tick).
  - Números em `balance.json` `dragon` (`pair_*`). Check `tools/check_dragao_t5.gd` (`DRAGAO_T5_OK`, com e sem cada par).
  - Suíte: 146 checks, 0 falhas; `save.json` igual. Estresse (2 rodadas, abates iguais, 0 erros): Dracoflechas sozinhas 8574 (11,5–11,7 ms), evoluídas 9353; os 10 juntos `all10` **2828** (era 9048 no T4; 12,1 ms), 10 evoluídos com `--cast` 12907 (15,3 ms, nós 1994).
  - **Atenção para o T7:** a queda do `all10` vem dos pares (provável: o meteoro cai só na linha da fenda em vez de nos grupos densos, e o crescendo do Enfado muda o ritmo); medir par a par e ajustar `pair_*`/dano.
  - Limites: sem desenho dos pares (T6); P3 soma por golpe do giro (mais forte que o +4 total do plano); companheiros não leem pares.
- **T6 — visual (feito em 2026-12-07, subagente).** Desenho próprio do Godot (não o do web): energia de dragão em índigo, violeta, cobalto e
  ciano-elétrico, escamas, raios que serpenteiam, cristais e toques dourados; sem laranja de fogo. Só desenho: nenhum número, dado ou lógica mudou
  (`combat.gd`, `balance.gd`, `charmander.gd`, `buffs.gd`, `move_bag.gd`, `data/moves.json` e `data/balance.json` iguais à cópia de antes, por `cmp`).
  - Arquivos novos: `scripts/dragon_fx.gd` (efeitos), `shaders/fx_dragon_type.gdshader` (modos 0–66), `shaders/dragon_common.gdshaderinc` (paleta e peças),
    `tools/check_dragao_t6.gd` (`DRAGAO_T6_OK`, `--fixed-fps 60`). FireFx ganhou 4 camadas de Dragão (ar, chão, acertos, Ferida) e as luzes
    `LIGHT_DRAGON`/`LIGHT_DRAGON_CYAN` (`fx_glow.gdshader`); o ShotSystem ganhou os looks 56 (Pulso), 57 (escama), 58 (Dracoflecha) e 59 (escama com a Muda
    completa) e a baforada 21 passou para a paleta nova; o AreaSystem ganhou 2 camadas vivas (brasas, meteoro caindo e alvo, fenda aberta, aura do Enfado,
    Muda e cansaço do jogador).
  - Ganchos (só chamadas de desenho): `area_system.gd` `_melee` (Garra, Cauda), `_beam` (Fúria), `_fork`, `_pop_embers` (P1), `ember`, `_meteors` (P2:
    `_vis` e a linha dourada), `_pounce` (P5), `_roar`, `_comet_shards` (fragmentos e P7), `PEND_SHARD`, pouso do `METEOR`, `_spin_hit` (Enfado e P3),
    `_spin_end` (P6), `_open_rift`, `_rift_close`, `_draw` (sem as marcas provisórias de meteoro e fenda de Dragão), `_draw_live` → `_draw_dragon`;
    `shot_system.gd` `fire` (look 59 e escamas da Muda), `_fire_cone` (sopro na boca), `_leap` (P4), `_boomerang` (estouro da flecha), `_block_fx`, `_end_fx`;
    `horde_system.gd` e `wild_enemy.gd`: marca da Ferida (fora da fila de indicadores, na batida lenta) e número violeta (golpe de Dragão com a regra acima
    de ×1,15, conta refeita só para a cor a partir da vida de antes do acerto). `check_pedra_t5.gd` passou a aceitar camadas depois das de Pedra.
  - Tetos por tique: acertos e brasas nascendo 8, ramos/brasas detonadas/fragmentos que explodem/flechas que estouram 4 de cada.
  - Estresse (2 rodadas, abates e nós iguais entre rodadas, 0 erros; Dratini): Dracoflechas 8574 abates (11,1 ms; antes 11,5–11,7), evoluídas 9353 (10,9–11,2);
    `all10` 2828 (10,2 ms; antes 12,1), 10 evoluídos com `--cast` 12907 (14,6 ms; antes 15,3; nós 2000, antes 1994: as 4 camadas do FireFx e as 2 vivas).
    Abates idênticos ao T5. Capturas em `docs/plans/golpes-dragao-capturas.png`.
  - **Conferência do dono da sessão (2026-12-07):** `cmp` contra `base_t5drag`: `combat.gd`, `balance.gd`, `charmander.gd`, `buffs.gd`, `move_bag.gd`, `data/moves.json` e `data/balance.json` iguais. Suíte própria: 147 checks, 0 falhas, `save.json` igual. Estresse próprio (2 rodadas, 0 erros, abates e nós iguais entre rodadas): Dracoflechas 10,8 ms / 8574; evoluídas 11,2–11,3 / 9353; os 10 `all10` 9,9–10,1 / 2828; os 10 evoluídos `--cast` 14,4 / 12907 (T5: 15,3). Abates idênticos aos do T5: o visual não mudou a lógica. Folha de capturas vista: `docs/plans/golpes-dragao-capturas.png`.
- **T7 — equilíbrio e fechamento (2026-12-07).**
  - **Bot** (modo fácil, 900 s, sementes 1 a 4, soma de abates; morre aos 130–245 s): com os 10 ataques, pares e visual, sem ajuste: Dratini 674, Bagon 762, Axew 723, Goomy 815, média **744** (antes do tipo: 505). Isso é −26% da mediana ≈ 1004.
    Ajuste: dano ×1,25 nos 9 ataques que vêm do web (`DRAGON_DMG` em `check_moves_t1_levels.gd`) e Dracoflechas 15→19. Resultado: Dratini 663, Bagon 880, Axew 909, Goomy 787, média **810** (−19% da mediana; Pedra ficou em 839, Fogo e Fantasma ≈ 930/910). Aceito: o tipo fica na faixa de ±20% e abaixo dos outros no início da luta.
  - **Pares:** no estresse o `all10` oscila muito (9048 no T4, 2828 no T5, 5938 após o ajuste de dano) porque o nível da horda depende do XP ganho; é o harness que varia, não um par quebrado (pares de dois golpes: 5800 a 9700 abates, sem erro). A decisão de equilíbrio ficou com o bot.
  - **Suíte:** 147 checks, 0 falhas; `save.json` igual. Estresse final (2 rodadas, abates iguais, 0 erros): Dracoflechas 11,9 ms / 9412, evoluídas 11,5 / 8730, os 10 `all10` 11,1–11,5 / 5938, os 10 evoluídos `--cast` 15,4 / 11423 (nós 1807). Meta de 60 FPS cumprida (≤ 16,7 ms de média).
  - **Docs:** `docs/ataques-mapa.md` e `docs/ataques-sem-animacao.md` atualizados (Dragão sai da lista de provisórios: 199 golpes no port, 125 ataques com visual, 34 provisórios).
  - **Não verificado:** partida jogada à mão; o Dragão duplo no bot (só os 4 de Dragão puro); companheiros com pares; Ferida em centenas de inimigos ao mesmo tempo.
