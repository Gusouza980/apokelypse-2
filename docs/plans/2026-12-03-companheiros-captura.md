# Plano: captura de companheiros na run

- Data: 2026-12-03
- Estado: **concluída (T1 a T7)**; registro na seção 9. Ajuste do dono: a animação de captura e toda a parte visual saem por subagente Opus 5.5 com esforço médio (seção 4.1).
- Pedido original (dono): "A próxima mecânica é a captura de companheiros na run": Pokémon derrotados têm chance de
  ficar atordoados e o jogador tenta capturá-los; o capturado joga junto (ataques e potenciadores, sem melhorias), vem
  com traits de raridade variada e com um vínculo de raridade que define quantas traits traz; os potenciadores dele têm
  área de alcance e também buffam o jogador. Melhorias pedidas sobre o web: (1) balancear as traits (a lendária de vida
  dá pouco), (2) três modos de comportamento (Agressivo, Defensor, Suporte), (3) animação de captura em pixel art,
  bonita e com a emoção da dúvida. Regras do web que ficam: no máximo 2 companheiros (trocar ou liberar), comparação
  clara entre os que já tem e o novo numa interface bonita, companheiros evoluem como o jogador e a forma inicial dos
  capturados vai para o jogador no fim da run com IVs para manter ou não. Entram junto todas as melhorias de treinador
  do web que envolvem captura.
- Fonte dos números: `origin/main` do repositório web (`Gusouza980/apokelypse`, commit `a31cc598`): `js/systems/run-allies.js`,
  `js/entities/run-ally.js`, `js/data/ally-traits.js`, `js/data/trainer.js`, `js/systems/buffs.js`, `js/ui/run-ui.js`
  (`showAllyPreview`, `paintAllyRun`), `js/ui/hud.js` (`drawAlliesPanel`), `js/game.js`.

## 1. Resultado visível ao jogador

1. Ao derrubar um selvagem, 1% das vezes ele não some: fica **atordoado** (estrelas, seta verde e um anel com o tempo que
   resta, 55 s). Aproximando-se, aparece "Lançar a Pokébola (C)" e a captura começa.
2. Uma **cena de captura em pixel art** (bola arremessada, o Pokémon sugado num clarão, a bola cai quicando e balança até
   três vezes, com o suspense do último balanço) termina em captura ou fuga. A cor do brilho final já mostra a raridade.
3. Capturou: abre a **tela de comparação** (o novo ao lado dos seus 0, 1 ou 2 companheiros: atributos com setas de
   melhor/pior, ataques, potenciadores, traits e IVs). Vaga livre: "Ficar com ele" ou "Soltar". Vagas cheias: escolher
   quem sai, ou soltar o novo.
4. O companheiro anda com você, **ataca e lança potenciadores**; quem está dentro da aura dele (200 px) recebe os buffs.
   Ele ganha XP, sobe de nível, aprende golpes e **evolui** com a cena de evolução. As **traits** dele reforçam você
   enquanto ele estiver no time.
5. Cada companheiro tem um **modo**: Agressivo, Defensor ou Suporte, trocável na hora (tecla) e na aba Companheiros do
   menu de pausa, que sai de "em breve".
6. Na HUD, um cartão por companheiro (retrato, XP, golpes, traits, modo). No fim da run, o resumo mostra os capturados;
   a forma inicial de cada um vai para o seu time com o IV sorteado, com a opção de manter ou descartar quando já tem a
   espécie. As formas capturadas e evoluídas entram na Pokédex.
7. As melhorias de treinador de captura passam a existir no painel e a valer na run.

## 2. Fora de escopo

Cooperativo e PvP; Cebo Dorado (item ativo: o port ainda não tem itens); Emblemas de espécie (`G.Traits`, a trait de
espécie que o web também sorteia na captura: sistema separado, ainda inexistente no port); brilhante (shiny) e megaevolução;
captura de lendário na fenda e a melhoria `legcap` (ver Q7); tradução.

## 3. Contexto do jogo web (números reais)

### 3.1 Atordoamento e captura (`run-allies.js`)

- `STUN_CHANCE = 0.01` por morte elegível (×`Actives.stunMul()`, só com Cebo); `CAPTURE_CHANCE = 0.4`
  (+ `allyCapture` do treinador, teto 0,95); `STUN_TIMEOUT = 55` s; `MAX = 2` companheiros.
- Não elegível: dourado, juiz, lendário, campeão, elite, `behavior === 'thief'`, sem sprite. Ao atordoar: zera queimadura,
  veneno e estados de tipo, para o empurrão, aviso "¡Un X está aturdido!".
- Pega-se a 1 corpo de distância (`pl.r + e.r + 18`, a cena só começa até `+22`): tecla C ou toque.
- Cena (`CT`): arremesso 0,7 s, sucção até 1,55 s, queda até 2,45 s (dois quiques), balanços de 1,05 s a partir de
  2,75 s, resultado em `2,75 + n × 1,05 + 0,15`. Sucesso sempre 3 balanços; falha em 1 (34%), 2 (33%) ou 3 (33%).
  Câmera aproxima 20–30%. Sucesso: confete na cor da raridade, raios dourados se o vínculo ou uma trait é lendária.
  Falha: o Pokémon volta, quica e some do estado atordoado. A velocidade da cena sobe 20% por nível de "Captura veloz"
  (`catchAnimMul`, só nas fases antes do resultado).
- Primeira captura da espécie (`!DB.owns(root)`): vai para a coleção na hora com o IV sorteado. Repetida: vira
  `pending` (IV para "Conservar" no fim da run). O que ficou ou foi liberado só muda o rótulo do resumo.

### 3.2 O companheiro (`run-ally.js`)

- Mesma interface de combate do jogador, sem vida e sem morte. Atributos de `playStats(mon, iv)`; velocidade ×0,92.
- Escolhe ao nascer `maxDmg` ataques e `maxBuf` potenciadores aleatórios do `poolFor` da espécie (2 + 2, mais as vagas
  extras que as melhorias da linha dão). **Sem melhorias** (cartas de atributo): só as traits e o nível.
- Eficiência: `allyEff = 0,50 + 0,10 × nível de "Treino de ajudantes"` multiplica o dano (`atkFor`) e a potência dos
  potenciadores que ele lança (`buffs.js cast`).
- XP: recebe o XP bruto que o jogador pega × o `xpMul` do jogador (×3 se o nível dele for menor que o do jogador). Cada
  nível tem 30% de subir um golpe aleatório. Evolui pela mesma regra do jogador (`Evo.pending`, cena `Evolve.start`).
- IA (`RunAlly.AI`): correia 260 px (volta ao jogador se passar), teleporta se passar de 420 px ou ficar 0,4 s fora da
  tela; procura alvo num raio de 300 (a partir dele) sem sair de 380 do jogador; fica a `0,75 × alcance do golpe` do alvo;
  sem alvo, vaga entre 70 e 180 px do jogador. Nasce atrás do jogador e acompanha saltos (fenda, chefe, invasão).

### 3.3 Potenciadores com alcance (`buffs.js`)

- `RADIUS = 200 × radiusMul` do lançador. Um potenciador de companheiro vale para o jogador e para o outro companheiro
  se estiverem dentro desse raio; vale o melhor por canal (como no T1 dos potenciadores).

### 3.4 Vínculos / traits do companheiro (`ally-traits.js`)

- Raridade do **vínculo** (do companheiro): Comum 70%, Inusual 22%, Raro 7%, Lendário 1%, com **1, 2, 3 ou 4 traits**.
- Raridade de cada **trait**: Comum 60, Inusual 25, Rara 11, Épica 3, Lendária 1 (%). Cada trait é uma família com
  valores por raridade e uma raridade mínima; sem repetir família/tipo/golpe no mesmo companheiro:

| Família | mín. | Comum | Inusual | Rara | Épica | Lendária |
| --- | --- | --- | --- | --- | --- | --- |
| Vida | 0 | +30 | +45 | +60 | +80 | +100 |
| Dano | 0 | 8% | 14% | 21% | 28% | 35% |
| Velocidade | 0 | 3% | 4% | 6% | 9% | 14% |
| Dano de tipo | 0 | 9% | 14% | 20% | 28% | 38% |
| Defesa contra tipo | 0 | 9% | 14% | 20% | 28% | 38% |
| Recarga | 1 | — | 5% | 9% | 14% | 20% |
| Área | 1 | — | 5% | 8% | 13% | 20% |
| Experiência | 2 | — | — | 8% | 12% | 18% |
| Moedas | 2 | — | — | 8% | 12% | 18% |
| Redução de dano | 2 | — | — | 5% | 9% | 14% |
| Tutor (aprende um golpe) | 2 | — | — | 1 | 1 | 1 (peso 2) |
| Crítico | 3 | — | — | — | 4% | 7% |
| Escolha dupla | 3 | — | — | — | 4% | 8% |
| +1 vaga de ataque / potenciador / melhoria, +1 projétil, +1 orbe, shiny | 4 | — | — | — | — | 1 |

- As traits aplicam no **jogador** enquanto o companheiro está no time (e saem ao soltá-lo).
- Treinador: `allytier` e `allytrait` deslocam 3% por nível dos pesos da raridade comum para as outras (teto de 5 níveis).

### 3.5 Melhorias de treinador de captura (`trainer.js`)

| id | Nome | Efeito por nível | Máx. | Base / cresc. |
| --- | --- | --- | --- | --- |
| `ally` | Treino de ajudantes | +10% de eficiência (base 50%) | 5 | 1750 / 1,85 |
| `allycap` | Sorte de captura | +2% de chance de captura | 5 | 1750 / 1,85 |
| `catchspd` | Captura veloz | +20% de velocidade da cena | 5 | 1800 / 1,85 |
| `allytier` | Olho para ajudantes | +3% rumo à raridade maior do vínculo | 5 | 1900 / 1,85 |
| `allytrait` | Vínculos finos | +3% rumo à raridade maior das traits | 5 | 1900 / 1,85 |
| `legcap` | Caçador de fendas | +5% de captura de lendário na fenda | 4 | 2100 / 1,85 |

Já estão em `data/trainer.json` (lista completa), mas o painel só mostra os ids da chave `port`.

## 4. Desenho técnico (regras do CLAUDE.md)

- **Massa x peça única:** companheiros (máx. 2) e atordoados (poucos, 55 s) são **nós**; a horda continua em lote. O
  atordoamento nasce no `_kill` da `HordeSystem`: sorteia com o RNG da run e, se der, em vez de só sumir cria um
  `StunnedMon` (nó com o sprite da espécie, congelado, estrelas e seta) na posição do inimigo.
- **Dados:** `data/allies.json` (pesos de raridade, famílias de trait com a tabela rebalanceada e o `_src` do web, constantes
  da IA e da cena) lido uma vez; scripts não têm números soltos. Trait vira struct tipada (`AllyTrait`: família, tipo, golpe,
  raridade, valor) no sorteio, nunca `Dictionary` no laço.
- **`AllyRoll`** (RefCounted, estático): sorteio da raridade do vínculo e das traits com `RandomNumberGenerator` seedado.
- **`RunAlly`** (nó): atributos por `Stats.play_stats`, nível/XP/evolução, 2 ataques e 2 potenciadores sorteados, os 3 modos
  de IA, e uma `Buffs` própria. Invulnerável.
- **Lançador de golpes compartilhado:** hoje o jogador tem o lançamento de golpes dentro de `charmander.gd`
  (`_tick_generic`, `_spawn_generic`, `FireCast`) e `Combat.attack_mul` lê o jogador. Extrair para um componente
  `MoveCaster` que jogador e companheiro usam (origem, mira, fator de ataque, recarga e raio do lançador como parâmetros),
  em vez de duplicar. **Esta é a parte de maior risco**: medir antes e depois.
- **Potenciadores de companheiro:** `Buffs` ganha fontes de fora (`cast_from(caster, move, eff)`) com o lançador guardado; a
  cada tick só valem as que estão a `200 × radiusMul` do alvo. Reusa `BuffAura` (anel e elipse) ao redor do companheiro.
- **Modos (Q4):** Agressivo busca o alvo mais perto **dele** num raio de 300; Defensor escolhe, entre os inimigos a
  menos de 380 do jogador, os que acabaram de causar dano a ele e depois os mais perto do jogador, e não passa de ~170 px
  do jogador; Suporte fica colado ao jogador (dentro de 60% da aura) e só ataca o que entra no alcance dos golpes dele,
  priorizando manter os potenciadores ligados. Para o Defensor, a `HordeSystem` guarda o instante do último contato por
  inimigo (um `PackedFloat32Array` novo, sem custo por quadro além da escrita no toque).
- **Cena de captura:** `capture_cine.gd` (nó em `CanvasLayer`) desenhado em pixel art (grade de `HudKit.PX`, sem
  suavização): bola em 3 poses de giro, abertura com feixe de luz, sprite do Pokémon encolhendo e sendo sugado por um
  shader simples (GL Compatibility), quiques com poeira em pixels, estrelas e anéis. Suspense: o resultado é decidido na
  partida, mas a cena **não revela pelo número de balanços**: sucesso e falha em 3 balanços são iguais até o clique final;
  a última pausa tem a luz da bola pulsando no ritmo de um coração, vinheta fechando e câmera em câmera lenta; falhas
  mais cedo têm um "quase abre" falso nos sucessos. Cores: branco/vermelho padrão, dourado para raridade alta. Velocidade
  por `catchSpeed`. Sons só se o port tiver áudio (ver Q8).
- **Tela de comparação:** `ally_compare.gd` (Control), estilo `PauseTabs`/`HudKit` (papel e madeira do menu de pausa):
  colunas por companheiro (novo destacado), blocos Atributos (com setas ↑↓ e diferença em número), Ataques, Potenciadores
  (com nível e a ficha do `MoveSheet`), Traits (chip colorido por raridade, com a descrição), IVs (barras de 6 atributos).
  Navegação por setas/Enter/Esc e mouse; mesmo padrão de foco das telas atuais.
- **Fim de run:** `RunEnd` ganha a lista de capturados (retrato, raridade, traits, "novo"/"repetido") e, para repetidos, o
  `iv_card` já existente (comparação de IV do gacha) com Manter/Descartar. Pagamento e save como a run atual: o que foi
  capturado conta mesmo na derrota ou ao abandonar.
- **Pokédex:** `Journal`/`SaveGame` marcam a forma capturada e as evoluídas na run como vistas e capturadas; só a forma
  inicial entra em `owned` (com o IV escolhido).
- **Desempenho:** companheiros somam duas rotinas de IA e lançamentos: medir `stress_horde` com 2 companheiros de loadout
  cheio (`--allies=2`, a criar) com `--fixed-fps 60`; meta 60 FPS com 1000 inimigos e 2000 projéteis (CLAUDE.md 1.6).

### 4.1 Quem faz a parte visual (decisão do dono)

A **animação de captura e toda a parte visual** da mecânica ficam com um **subagente Opus 5.5 com esforço médio**
(`model: opus`, `effort: medium`), um por passo visual: cena de captura (T3), tela de comparação (T4), cartão de HUD, aba
Companheiros e marcadores em campo (T5) e resumo de fim de run (T6). Eu (sessão principal) faço a lógica, os dados e os
checks; o subagente recebe a regra de pixel art do projeto (`HudKit`, `PauseTabs`, GL Compatibility), a interface que a
lógica expõe e os critérios visuais, entrega as telas rodando e as capturas, e eu confiro contra os critérios de aceite
e rodo a suíte antes de dar o passo por concluído. Cada subagente só entra depois de a lógica do passo estar pronta, e
nunca dois mexem nos mesmos arquivos.

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T1 | Dados e sorteio | `data/allies.json` com a tabela de traits rebalanceada (Q1); `AllyRoll` (raridade do vínculo, traits, tutor, sem duplicata); `allytier`/`allytrait` no painel do treinador e na `Upgrades.perks` | check com seeds: pesos 70/22/7/1 e 60/25/11/3/1 em 20 mil sorteios, nº de traits, sem repetição, deslocamento do treinador; tabela de traits conferida contra o orçamento da Q1 |
| T2 | Companheiro em campo | `MoveCaster` compartilhado (jogador e companheiro); `RunAlly` com atributos, 2+2 golpes, IA dos 3 modos, teleporte, invulnerável; `Buffs` com fontes de fora e alcance de 200 px; traits aplicadas ao jogador; `ally` (eficiência) no treinador; botão DEV "Adotar companheiro"; `stress_horde --allies=2` | checks: modos escolhem os alvos certos, o buff vale só dentro da aura, as traits entram e saem; capturas do companheiro lutando; medição de desempenho antes/depois do `MoveCaster` |
| T3 | Atordoamento e captura | lógica: sorteio no `_kill`, estado atordoado, `allycap` e `catchspd`, resultado. **Visual (subagente Opus 5.5, esforço médio):** `StunnedMon` (marcador, estrelas, tempo), prompt "C" e **cena de captura em pixel art** | checks de estado e sorteio; capturas de cada fase da cena e de um sucesso lendário; a cena mostrada ao dono para ajustar o ritmo |
| T4 | Comparação e troca | lógica de troca e dos limites; **tela `ally_compare.gd` pelo subagente Opus 5.5 (médio)**, ligada à captura: ficar, soltar, trocar com 2 cheios; traits saem com o companheiro | check de fluxo (ficar, trocar, soltar, limite de 2); capturas da tela com 0, 1 e 2 companheiros |
| T5 | HUD, pausa, nível e evolução | lógica de XP, golpes e evolução por mim; **visual pelo subagente Opus 5.5 (médio)**: cartão de HUD por companheiro; aba **Companheiros** (ficha, modo, golpes, traits, IVs); XP compartilhado (×3 abaixo do nível), subir golpe a 30%, evolução com a cena existente; troca de modo por tecla | checks de XP/evolução; captura da HUD e da aba; `check_hud_run` e `check_pause_menu` estendidos |
| T6 | Fim de run e Pokédex | pagamento, IVs e Pokédex por mim; **resumo de capturados no `RunEnd` pelo subagente Opus 5.5 (médio)**, IVs manter/descartar com o `iv_card`, forma inicial em `owned`, formas na Pokédex | check do pagamento (vitória, derrota e abandono) e do save; `save.json` do jogador intacto nos checks |
| T7 | Fechamento | desempenho (1000 inimigos, 2000 projéteis, 2 companheiros), balanço (bot `sim_run` com e sem companheiros), suíte, critérios | números no plano |

Cada passo termina jogável (T2 já deixa ver o companheiro lutando pelo painel DEV; T3 é quando o dono vê a captura de verdade).

## 6. Critérios de aceite

1. 1% das mortes elegíveis atordoa; o atordoado dura 55 s; não atordoam chefe, lendário, elite nem ladrão.
2. A captura tem 40% de chance + 2% por nível de "Sorte de captura" (teto 95%), por sorteio com seed.
3. A cena de captura é pixel art, dura o que o web dura (acelera com "Captura veloz") e não entrega o resultado antes do
   último momento; o dono aprova o ritmo e o visual em capturas e em jogo.
4. O companheiro sorteia raridade do vínculo e traits pelos pesos do web (checados), com a tabela de valores rebalanceada
   (Q1) e as melhorias de treinador deslocando os pesos.
5. No máximo 2 companheiros; trocar e soltar funcionam; as traits saem junto.
6. Os três modos se comportam como descritos e a troca de modo vale na hora.
7. Potenciadores do companheiro valem para quem está a 200 px (×área) e só enquanto isso; potência × eficiência.
8. A tela de comparação mostra, lado a lado, atributos (com diferença), ataques, potenciadores, traits e IVs.
9. Companheiros sobem de nível, evoluem e registram a captura e as evoluções na Pokédex; no fim, a forma inicial vai para
   o time com IV e opção de manter/descartar.
10. As 5 melhorias de treinador (`ally`, `allycap`, `catchspd`, `allytier`, `allytrait`) aparecem e valem.
11. 60 FPS na meta do CLAUDE.md com os dois companheiros e o `stress_horde` sem regressão; suíte e `save.json` intactos.

## 7. Perguntas abertas (com a minha proposta)

- **Q1 — Balanço das traits.** Li `+100` de vida na trait lendária no `origin/main` (`ally-traits.js`), e `+36` nos
  Emblemas de espécie (`traits.js`); se o dono viu "uns 40", pode estar vendo o Emblema ou uma versão antiga do web.
  Em qualquer caso o princípio é que o valor seja **fixo e pequeno demais** para o que a raridade promete. Proposta:
  medir cada trait em **cartas de nível equivalentes** (Vigor +20 vida, Potência +10% dano, Corrida +7%, Reflexos −8%,
  Couraça +6%, Síntese, Ímã, Aprendizado +12%): Comum ≈ 1 carta, Inusual 1,5, Rara 2,5, Épica 4, **Lendária 7** (a de
  1% de chance de cada trait e vínculo lendário 1% precisa ser um evento). Vida lendária vira `+140` (hoje 100), e a
  vida passa a ser **% da vida base** (+5%, +8%, +13%, +20%, +35%) para não perder valor quando o Pokémon tem mais
  vida; dano lendário `+50%` (7 cartas de 10% somam mais de +70%, mas nas cartas ele multiplica por cada uma, então
  aqui seria ~`+60%`: a tabela final sai da medição do T1 com o bot). A tabela completa vai no T1 e o dono aprova antes
  de seguir. Aceita assim, ou prefere outra régua?
- **Q2 — Chance de atordoar.** Mantenho 1% por morte elegível (web). Com ~150 mortes por run isso dá 1 a 2 atordoados. Se
  parecer pouco, a melhoria de treinador futura pode subir; não mexo sem pedido.
- **Q3 — Captura.** Mantenho 40% base, +2% por nível (teto 95%). A cena sorteia 1/2/3 balanços de falha como no web (34/33/33).
- **Q4 — Modos.** Proposta: **R** alterna o modo do companheiro 1, **T** o do 2 (também no mouse pela HUD e pela aba da
  pausa). Agressivo é o padrão (é o comportamento do web). O Defensor segue os inimigos que causaram dano no jogador nos
  últimos 3 s e, sem eles, os mais perto do jogador. Combina?
- **Q5 — O que conta como capturado.** No web, a captura vale para a coleção mesmo se você soltar o companheiro na hora.
  Proposta: manter (capturar = tentar valer a pena), e a tela de comparação avisa "mesmo soltando, ele vai para a sua coleção
  no fim da run". Se preferir que só quem ficou no time conte, é uma linha a mudar.
- **Q6 — Emblemas de espécie.** O web sorteia também uma trait **permanente de espécie** na captura. Fica fora (sistema
  separado, o port não tem equipar traits). Confirma?
- **Q7 — `legcap` (Caçador de fendas).** Depende de capturar lendário na fenda, que o port não tem. Proposta: fica fora desta
  fatia e entra com a captura de lendário (reusa a cena do T3). Confirma?
- **Q8 — Áudio.** Se o port já toca sons (não confirmei), a cena usa; senão fica o espaço marcado para quando houver.
- **Q9 — Invulnerável.** Mantenho como no web (o companheiro não morre nem tem barra de vida na HUD).

## 8. Riscos

1. **Extrair o `MoveCaster`** mexe no que dispara os golpes do jogador (já cheio de casos: fogo, buffs, perfis de estados).
   Mitigação: extrair sem mudar comportamento, rodar a suíte inteira e o `stress_horde` antes e depois; o jogador continua
   o primeiro cliente.
2. **`Combat.attack_mul` global** assume o jogador: companheiro precisa de fator próprio (`allyEff × atk da espécie`);
   passar o lançador como parâmetro, sem alocar.
3. **Cena de captura** é subjetiva e feita pelo subagente: o dono revê no T3 antes de seguir; guardar os tempos em `data/allies.json` para ajustar
   sem mexer em código.
4. **Balanço:** companheiros somam dano e buff; medir com o bot (T7) e ajustar só com desvio documentado.
5. **Save:** capturas mudam `owned` e IVs do jogador; nos checks, usar o save em memória e conferir `save.json` igual.

## 9. Registro

- **Análise (2026-12-03):** leitura de `run-allies.js`, `run-ally.js`, `ally-traits.js`, `traits.js`, `trainer.js`, `buffs.js`,
  `run-ui.js`, `hud.js` e `game.js` do `origin/main` e do que o port já tem (`Stats`, `Ivs`, `iv_card`, `HordeSystem._kill`,
  `charmander.gd`, `PauseTabs`, `trainer.json`). Nada implementado.
- **T1 — Dados e sorteio (2026-12-03):** `data/allies.json` (pesos do vínculo 70/22/7/1 e das traits 60/25/11/3/1,
  deslocamento do treinador, captura, eficiência, aura, IA e a tabela de traits com `web` e `vals`); `AllyTrait`
  (RefCounted tipado, id "família:extra:raridade" do web); `AllyRoll` (vínculo, traits sem repetir, raridade mínima,
  Tutor); `LevelOffer.pool_for(types, book)` extraído do `_pool` (o Tutor e as cartas usam o mesmo `poolFor` do web);
  stream `Rng.ally`; perks de treinador em `Upgrades.Perks` (`ally_eff`, `ally_capture`, `catch_speed`, `ally_tier`,
  `ally_trait`); linha `catchspd` que faltava em `data/trainer.json`. **Desvios:** (1) as famílias `crit`, `double` e
  `shiny` ficam `ready: false` (o port não tem crítico, escolha dupla nem brilhante): não saem no sorteio até existirem;
  (2) as 5 melhorias de treinador só entram na chave `port` do painel no passo em que valem (`allytier`/`allytrait`/
  `allycap`/`catchspd` no T3, `ally` no T2), para o jogador não comprar o que ainda não faz nada; (3) a vida deixou de ser
  % da vida base (como a Q1 propunha): a Vigor soma +20 fixo e cresce com a run, então a trait fica em valor fixo
  maior (lendária 160).
  Tabela rebalanceada (web → port), por raridade Comum/Inusual/Rara/Épica/Lendária: ver `data/allies.json`; a Q1
  aguarda aprovação do dono. Verificação: `tools/check_allies_t1.gd` (20 mil vínculos e 30 mil companheiros com seed,
  pesos dentro de 1 ponto, nº de traits, sem repetição, mínimos, Tutor sem buff e sem golpe que o jogador já aprende,
  determinismo, textos, perks); suíte de 97 checks passando. `save.json`: mudou durante a sessão por uma partida jogada
  no editor (runs 4→7, às 17:38, antes desta suíte); os checks usam o save em memória e não escrevem nele.
- **T2 — Companheiro em campo (2026-12-03):** `MoveCaster` extraído do `charmander.gd` (lançamento de golpes comuns e de
  potenciadores, `tick`, `spawn_generic`, `fire_now`), usado pelo jogador e pelo companheiro; `Combat.attack_mul_of(host)`
  (o companheiro tem o `attack_factor` dele) e `generic_move.launch(..., mul)`. `AreaSystem.for_owner`: os efeitos que
  duram (órbitas, minas, redemoinhos) seguem quem lançou (o sistema do mundo guarda um `_player` só). `Buffs`: `cast(move,
  potency)` (eficiência 0,5 + 0,1/nível), `set_links` (potenciadores de outras unidades valem dentro de `200 × radius_mul`
  do lançador, o melhor por canal, só o arrasto/Confusão ficam com quem lançou). `RunAlly` (nó): atributos por
  `Stats.play_stats` com IV, 2 ataques + 2 potenciadores sorteados do `poolFor`, melhorias permanentes da linha,
  invulnerável, IA com Agressivo / Defensor / Suporte (`threat_ref` na `HordeSystem`, guarda o quadro do último toque no
  jogador), correia, teleporte, separação entre os dois. `AllyTeam` (máx. 2; adoção com sorteio, troca, liberação, rede
  de potenciadores e traits no jogador). `AllyBonus` (soma das traits: vida, dano, velocidade, recarga, área,
  experiência, moedas, redução, projétil, orbe, dano e defesa por tipo, Tutor nas cartas); `charmander.set_bonus` e o
  `rebuild_stats` aplicam. Painel DEV: "Adotar companheiro" e "Modo dos companheiros". `stress_horde --allies=N`.
  **Desvios:** (1) as famílias de vaga extra (`slotDmg`, `slotBuf`, `slotStat`) saem do sorteio até as vagas extras
  existirem na bolsa, na HUD e nas cartas; (2) a melhoria `ally` só entra no painel junto com as outras no T3
  (precisa de ícone e cor no painel); o efeito já vale (`Upgrades.Perks.ally_eff`); (3) o bônus de mesmo tipo ×1,2 sai
  no `MoveCaster` e não no `attack_factor`, então os golpes de fogo do `FireCast` de um companheiro de fogo não o levam;
  (4) trait de moedas: o jogador não tem campo de moedas por run no port, entra no T6 (pagamento).
  Verificação: `tools/check_allies_t2.gd` (time de 2, traits entram e saem, vida e dano, troca, buff dentro e fora da aura,
  melhor por canal, fator de dano, os 3 modos de alvo e o companheiro causando dano de verdade); os checks de
  potenciadores e golpes passam com o refator; suíte de 98 checks, `save.json` igual. Captura da clareira: Pikachu e
  Squirtle lutando ao lado do jogador. **Desempenho** (`stress_horde --horde=1 --count=1000 --cast=1`): 0 companheiros
  12,06 ms (193 draws, 1243 nós), 1 companheiro 12,30 ms (193 draws), **2 companheiros 15,33 ms (286 draws, 1678 nós)**:
  o segundo (Squirtle, golpes de área com efeitos) acrescenta ~93 desenhos e ~435 nós de efeitos; abaixo de 16,7 ms mas
  acima da faixa de 12,5 ms. Fica anotado para o T7 (reduzir os efeitos por companheiro ou agrupar).
- **T3 — Atordoamento e captura (2026-12-03):** lógica minha: `AllyCapture` (sorteio de 1% na morte da horda com a run em
  "playing", alcance de 52 px, tecla C ou clique, `roll_outcome`: 40% + Sorte de captura, teto 95%, falha em 1/2/3
  balanços 34/33/33, sucesso em 3 com o `AllyMeta` já sorteado), `StunnedMon` (55 s, se recupera), `AllyMeta`,
  `AllyTeam.roll_meta/offer/adopt_meta` (sem ouvinte, entra se há vaga e senão troca o mais antigo; o T4 liga a tela de
  comparação ao sinal `offered`), `RunDirector.begin_capture/end_capture` (estado "capture", sem menu de pausa),
  `HordeSystem._kill` chama `try_stun` (cria de invocador não atordoa), botão DEV "Atordoar o mais perto",
  `check_pause_menu` com o estado "capture". Visual pelo subagente Opus 5.5 (esforço médio): `capture_cine.gd` (cena em
  pixel art com arremesso, sucção, quiques, balanços, pausa do coração, "quase" nas falhas em 1 e 2, sucesso na cor da
  raridade com raios se lendário, falha com rachadura e fuga; resultado só revelado no fim, sucesso e falha em 3 balanços
  idênticos até lá; `speed` do "Captura veloz"), `stunned_mon_view.gd` (estrelas, seta, anel do tempo, aviso "Pokébola
  (C)", sprite avermelhado), as 5 melhorias de treinador no painel (ícones, 10 fichas deitadas em 2 colunas, `port`
  de `data/trainer.json`) e a seção `cine` de `data/allies.json`. Checks: `tools/check_allies_t3.gd` (chance de atordoar,
  alcance, tempo, sorteio da Pokébola, estado da run durante a cena, que o menu de pausa não abre, entrega ao time),
  `check_upgrades_*` atualizados (10 cartões); suíte de 99 checks passando (o `check_gacha_t3` falhou uma vez e passou
  em duas repetições: a intermitência já conhecida); `save.json` igual. Capturas conferidas por mim: cena (arremesso,
  sucção, queda, balanços) e a Tenda de Pesquisa. **Não verificado:** a cena jogada de ponta a ponta numa run real com o
  mouse, outras resoluções, e o desempenho da cena (peça única com a árvore pausada). Pendências visuais pequenas na
  Tenda: o texto "+20% de velocidade da animação de captura" quebra em duas linhas e encosta na barra de nível; a
  coluna de rótulos do "Seu bônus" foi alargada depois da captura e não foi recapturada.
- **T4 — Comparação e troca (2026-12-03):** lógica minha: o `AllyMeta` traz os golpes sorteados (ataques e potenciadores,
  `AllyRoll.roll_loadout`, o companheiro entra com exatamente esses), `AllySheet.of(x)` (mesma ficha para quem está no
  time e para a captura), `AllyTeam.resolve(meta, "keep"|"replace"|"release", index)` com o registro em `caught`
  (inclui os soltos, para o T6), `preview_bonus` (o que o jogador ganha ou perde em cada troca), `AllyCapture.present`
  (abre a tela com a run parada em "capture" e aplica a escolha), "Oferecer um companheiro" no painel DEV. O sinal
  `offered` saiu (a tela substitui). Visual pelo subagente Opus 5.5 (esforço médio): `ally_compare.gd` (placa de
  madeira, 3 colunas de papel com o novo em destaque e moldura na cor do vínculo, atributos com IV e setas de
  melhor/pior contra cada companheiro, golpes com ficha ao foco, traits por raridade, "Bônus no jogador agora > depois"
  por ação em foco, botões ficar / trocar X / soltar, teclado e mouse, trava de 0,35 s contra tecla da partida); seções
  `_compare`/`compare` em `data/allies.json`. Verificação: `tools/check_allies_t4.gd` (golpes da prévia = golpes do
  companheiro, ficha igual dentro e fora do time, prévia de bônus, ficar, trocar, soltar, registro das 4 capturas, ficar
  sem vaga não entra, run volta); suíte de 100 checks; `save.json` igual. Capturas conferidas por mim (troca com o time
  cheio, vínculo lendário com 4 traits). **Não verificado:** teclado e mouse reais, resolução 1024x576, a tela depois de
  uma captura jogada de ponta a ponta; a ficha do golpe mostra o dano sem o fator de ataque do companheiro.
- **T5 — HUD, pausa, nível e evolução (2026-12-03):** lógica minha: `RunAlly.gain_xp` (curva do jogador, 30% de subir um
  golpe por nível, "↑" dourado), `evolution_ready/evolve_to` (linha de `data/evo.json`, mesma cena `evolve_cine` do
  jogador via `RunDirector._begin_ally_evolution`, também ao fechar as cartas), `AllyTeam.share_xp` (XP do jogador
  repartido, ×3 abaixo do nível dele), `cycle_mode` e as teclas R / T, `data/allies.json` seção `level`. Visual pelo
  subagente Opus 5.5 (esforço médio): `hud_allies.gd` (um cartão por companheiro com retrato, NV, selo do vínculo, traits
  por raridade, XP, golpes e o modo com a tecla), `pause_page_partners.gd` (aba Companheiros ativa: seletor dos 3 modos,
  atributos e IV, traits, golpes com o dano já com o fator do companheiro; mensagem sem time), `run_ally_view.gd` (anel,
  seta e plaquinha do modo ao trocar), `HudKit.idle_portrait/portrait_rect` (extraídos do cartão do parceiro). Verificação:
  `tools/check_allies_t5.gd` (XP ×3, curva, subir vários níveis, golpes sobem sem passar do máximo, evolução Bulbasaur →
  Ivysaur no 15 com a run parando e voltando, modos), `check_hud_run` e `check_pause_menu` estendidos; suíte de 101 checks
  passando; `save.json` igual. Capturas conferidas por mim (HUD com 2 companheiros, aba com foco no Defensor).
  **Desempenho** (`stress_horde --horde=1 --count=1000 --cast=1`, medido pelo subagente): 0 companheiros 11,9 / 11,6 ms
  (193 draws); 2 companheiros 14,4 / 14,1 ms (275 draws), dos quais ~+0,5 ms e +22 draws são do visual novo. **Não
  verificado:** teclado e mouse reais, outras resoluções, clicar no cartão da HUD para trocar o modo (não implementado: a
  peça ignora o mouse), o aviso de conquista cobre por alguns segundos o 1º cartão, e a cena de evolução desenha no
  centro da tela e não onde está o companheiro.
- **T6 — Fim de run e Pokédex (2026-12-03):** lógica minha: `RunConfig.seen/knows/note_seen` e a chave `seen` do
  `SaveGame` (migrate, apply/pull); `AllyTeam.resolve` registra a forma capturada e a inicial como vistas (também as
  soltas), `RunAlly.evolve_to` registra a forma nova; `AllyTeam.settle()` (chamado em `RunDirector._show_end`, uma vez, em
  vitória, derrota e abandono): a forma INICIAL da linha vai para a coleção com o IV sorteado, espécie nova entra na
  hora e a repetida fica pendente com o `owned_iv`; `keep_iv(entry, keep_new)` troca ou descarta (uma decisão só),
  `payout["allies"]` com {dex, captured_dex, name, bond, traits, iv, new, owned_iv, in_team, final_dex, decision}.
  `AllyMeta.ally` liga a captura ao companheiro (a forma final lê dele; o subagente apontou que a busca por linha dava a
  forma final de outra captura da mesma linha ao Bulbasaur solto, corrigido e coberto no check). Visual pelo
  subagente Opus 5.5 (esforço médio): painel "Companheiros capturados" no `run_end_ui.gd` (cartão por captura, estados
  NOVO / REPETIDO / NO TIME / SOLTO, "capturado como" e "evoluiu até", `IvCard` para os repetidos com "Manter o novo IV"
  / "Manter o meu", navegação por teclado e mouse, rolagem até 6), `iv_card.gd` com `restyle` e `set_choice_visible`
  (o gacha não muda), Pokédex com formas "VISTO" coloridas e contador "possui / total · N vistos" (`pokedex_ui.gd`),
  seções `_end`/`end` em `data/allies.json`. Verificação: `tools/check_allies_t6.gd`, `check_pokedex_seen.gd`,
  `check_run_end_allies.gd`; suíte de 104 checks passando; `save.json` igual. Capturas conferidas por mim (derrota com 3
  capturas, repetido com veredito de IV). **Não verificado:** teclado e mouse reais, tooltips das traits, outras
  resoluções; o aviso de conquista cobre por alguns segundos o canto do título com 6 capturas. Nota para checks:
  `run._show_end()` direto com `state = "over"` faz o RunDirector reabrir o resumo depois do atraso de fim.
  - **Ajuste do dono depois do T6 (2026-12-03):** (1) "Companheiros capturados" saiu da coluna à direita: o resumo volta a
    ser UMA coluna de 660 px e a seção entra dentro dela, entre o card de moedas/recorde e os botões. O resumo inteiro
    (do título aos botões) fica numa `ScrollContainer` só, da largura da coluna mais a barra (barra no estilo das caixas,
    pegador na cor do resultado; vaga reservada, então a coluna fica no centro com ou sem barra). Roda do mouse em
    qualquer ponto da tela, arrastar a barra, ↑↓ (seguem o foco; sem linha de cartão para onde ir, rolam) e PgUp/PgDn;
    no pé da tela, enquanto há resumo abaixo, uma sombra e o aviso "↓ role para ver os capturados ↓" / "↓ role até os
    botões ↓". As capturas novas ficam duas por linha; cada repetido ocupa a linha inteira com o `IvCard` DENTRO do
    cartão (à direita, sempre visível, barras enchendo ao abrir e de novo ao focar; a borda acende no repetido em foco)
    e os botões Manter o novo IV / Manter o meu um embaixo do outro (lado a lado não cabem ao lado do cartão de IV).
    Desvio do pedido literal: o cartão de IV fica ao lado da ficha, dentro do cartão, e não embaixo dela (a coluna tem
    largura para isso e o repetido fica ~320 px em vez de ~430). Sem capturas nada muda (sem rolagem). Foco inicial
    segue em Jogar de novo; o mouse não rola a tela ao passar nos botões, o teclado sim. `data/allies.json` "end":
    saiu `list_max_h`, entraram `scroll_step`, `scroll_edge` e `hint_bob`. (2) Ao abrir o resumo, `RunEnd.show_result`
    chama `RunDirector.hide_for_end()`: somem as peças da HUD (`SliceHud.hide_for_end`, param de atualizar; a vinheta,
    efeito do mundo, fica), a HUD da fenda, o painel DEV, o aviso do diário (`Journal.hold_toasts`: a fila e o tempo
    param e o aviso aparece depois, no acampamento ou na run nova), o contador de FPS (`GameSettings.hold_fps`, sem
    mudar o ajuste), os marcadores em campo dos companheiros e do atordoado (grupo `field_marker`, `hide_for_end` nas
    views) e os números de dano (`DamageNumbers.hide_all`). O resumo só fecha trocando de cena; o "jogar de novo"
    recarrega a clareira (HUD nova, visível) e os autoloads voltam em `RunDirector._exit_tree`. O único caminho até o
    `RunEnd` é `RunDirector._show_end` (vitória, derrota, abandono pela pausa; a fenda não tem resumo próprio).
    Verificação: `check_run_end_allies.gd` reescrito (sem capturas: sem seção, coluna de 660 no centro, sem rolagem;
    com 3 capturas: uma `ScrollContainer` só contendo título, recompensas, seção e botões, ordem recompensas → seção →
    botões no índice e na altura, abre no topo com os botões abaixo e o aviso aceso, `IvCard` só no repetido e dentro
    do cartão dele, ↑ leva a rolagem até o cartão, ↓ até os botões, roda sobe ao topo e desce aos botões, ↑ sem linha
    rola, proteção, `keep_iv`; HUD, DEV, aviso do diário, FPS e marcadores escondidos). Capturas com janela (vitória e
    derrota com 0, 1, 3 e 6 capturas, topo, seção, fim, foco nos botões e nos cartões, partida com HUD antes).
    (3) Terceiro pedido: novos e repetidos separados. Na seção, primeiro todas as capturas NOVAS ("NOVOS NA COLEÇÃO ·
    N"), dois por linha, todas da mesma altura (a do cartão mais alto) e com a mesma largura (a última de um número
    ímpar fica sozinha, sem esticar); depois os REPETIDOS ("REPETIDOS: ESCOLHA O IV · N"), um por linha. Cada grupo na
    ordem de `payout["allies"]`; grupo vazio não aparece; a entrada dos cartões segue a ordem da tela. O check cobre a
    ordem na tela (novos antes, repetido numa linha só dele), alturas iguais e o ímpar sem esticar nem grupo vazio;
    capturas de só novos (par e ímpar), só repetidos e mistura, em vitória e derrota.
    **Não verificado:** roda e arrasto com mouse e teclado reais (a roda foi simulada chamando `_input`), outras
    resoluções, controle (gamepad).
- **T7 — Fechamento (2026-12-03):**
  - **Desempenho** (`stress_horde --horde=1 --count=1000 --cast=1 --fixed-fps 60`, sem vsync, 2 rodadas, abates e nós
    iguais entre rodadas): 0 companheiros 11,62 / 11,85 ms (p95 ~19,9; 194 draws; 1264 nós); 1 companheiro 12,83 / 12,77 ms
    (228 draws); 2 companheiros 14,36 / 13,74 ms (p95 ~22; 274 draws; 1533 nós). Média dentro dos 60 FPS (16,7 ms). O custo
    extra são os efeitos e golpes dos companheiros (+~2,3 ms e +80 draws com dois); não foi feita otimização. Entrada na
    run (`probe_run_start`, janela): primeiro quadro 16,4 ms, 0 quadros acima de 25 ms em 901 (pior 18,9); o pior quadro do
    loading segue em ~250 ms (herdado). **Não medido:** a meta de 2000 projéteis ao mesmo tempo.
  - **Balanço** (bot `sim_run`, 900 s, seeds 1 e 2, companheiros desde o início, `--allies=N`), morte média em segundos com
    0 / 1 / 2 companheiros: Fácil 159 / 187 / 237; Normal 120 / 136 / 166; Difícil 109 / 117 / 171. No Fácil com 2, por modo:
    Agressivo 237, Defensor 256, Suporte 251. Os companheiros ajudam muito (até +57%), mas o cenário é otimista (os dois
    desde o começo; na run real vêm de capturas a 1% × 40%). Nenhum ajuste feito: fica para o dono decidir após jogar.
    O `sim_run` imprime um erro de `get_node` do `SaveGame.use_memory_defaults` no `_initialize` (anterior a esta fatia).
  - **Suíte:** 104 checks passando; `save.json` intacto na suíte e no probe.
  - **Critérios de aceite:** 1 (1%, 55 s; o port não tem lendário, elite nem ladrão na horda, e cria de invocador não
    atordoa), 2, 4, 5, 6, 7, 8, 9 e 10 conferidos pelos checks T1 a T6; 3 (cena de captura): conferida em capturas, com o
    ritmo **ainda sem aprovação explícita do dono**; 11: 60 FPS com 1000 inimigos e 2 companheiros, sem a medição de 2000
    projéteis. O dono jogou uma run com captura às 20:03 (o save registrou um Pokémon com `from: "ally"`).
  - **Fora do port / pendências:** `legcap` e captura de lendário na fenda, Emblemas de espécie, Cebo Dorado, vagas extras
    de trait (`slotDmg/slotBuf/slotStat`), famílias crítico / escolha dupla / brilhante, trait de moedas no pagamento,
    teclado/mouse reais não testados pelos subagentes, outras resoluções, áudio.
  - **Status: fatia concluída.**
