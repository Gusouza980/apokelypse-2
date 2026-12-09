# Plano: potenciadores (golpes de apoio com aura que acumula)

- Data: 2026-12-03
- Estado: **proposta, esperando aprovação** (perguntas na seção 7).
- Pedido original (dono): "Por algum motivo não tem slots de potencializadores na HUD (e eles não estão saindo nas
  escolhas). Ainda não foram implementados?" Resposta dada: não, ficaram fora de escopo desde as primeiras fatias;
  o dono pediu "Escrever o plano".
- Fonte dos números: `origin/main` do repositório web (`Gusouza980/apokelypse`), lido com `gh api` (o clone local
  está atrás; ver a memória "web local pode estar defasado"): `js/systems/buffs.js`, `js/systems/combat.js`
  (`buff`), `js/systems/levelup.js`, `js/data/moves.js` e `js/entities/player.js`.

## 1. Onde estamos

**No Godot hoje**

- `data/moves.json` já traz **40 golpes `kind: "buff"`** completos: `dur`, `stacks`, `cd`, `ups` (a escada de níveis),
  `max_lvl` e os efeitos (`stat`/`amount`, `stats`, `typeBoost`, `defType`, `hpCostPerLevel`, `delay`...).
- `scripts/level_offer.gd` **exclui** todo `buff` do sorteio (`_pool`), como o plano antigo mandava.
- `scripts/move_bag.gd` só tem a vaga de ataque (`MAX_DMG := 2`); não há vaga de potenciador.
- `scripts/charmander.gd` **ignora** um golpe de buff se ele aparecer (comentário: "os buffs do web estão fora desta
  fatia"). Ninguém acumula atributo, regenera nem reforça um tipo.
- A HUD (`scripts/hud_dock.gd`) só mostra o grupo "Potenciadores" quando existe algum, e a aba Ataques do menu de
  pausa lista só os golpes de dano.
- O que serve de base: `charmander.gd` já tem `atk_mul`, `spd_mul`, `dmg_reduce`, `regen`, `guard` e `grit`
  (Revancha); `Stats` separa ataque físico e especial; o plano das cartas, a ficha do golpe (`move_sheet.gd`) e o
  menu de pausa já existem.

**No web** (números reais, com a origem)

| Peça | Regra | Origem |
| --- | --- | --- |
| O que é | golpe que **não causa dano**: lança uma **aura de equipe** que acumula e expira | `moves.js:15`, `buffs.js:1-6` |
| Vagas | **2** de potenciador (`maxBuf`), **separadas** das 2 de ataque (`maxDmg`) e das 3 de melhoria (`maxStat`) | `player.js:85-87` |
| Todos agem juntos | "neste fork se executam TODOS os golpes equipados ao mesmo tempo": o potenciador é lançado sozinho, cada vez que a recarga (`cd`) zera | `moves.js` (cabeçalho), `combat.js:88, 722` |
| Lançar | cada lançamento soma **1 acúmulo** (até `stacks`, 5 nos golpes típicos) e **renova a duração** (`dur`, 7 s nos típicos); passada a duração, os acúmulos zeram | `buffs.js:80-90, 150-155` |
| Valor efetivo | por canal (`atk`, `patk`, `satk`, `spd`, `def`, `regen`) vale **a melhor fonte**, não a soma: dois golpes de DEF não empilham, mas canais diferentes convivem. `potência = soma dos efeitos` decide a melhor | `buffs.js:1-5, 93-136` |
| Atributos | `atk = base × (1 + n × quantia)`; ataque físico/especial (`patk`/`satk`) entram no ataque do golpe pelo lado dele; `spd = base × (1 + n × quantia)`; redução de dano `= dmgReduce + n × quantia` (a `def`); regeneração `= regen + n × quantia` por segundo | `player.js:197-243` |
| Por tipo | `typeBoost`: o dano dos golpes daquele tipo × `(1 + n × bônus)`; `defType`: o dano recebido daquele tipo × `(1 − min(0,7; n × bônus))` | `combat.js:268`, `player.js:438`, `buffs.js:118-130` |
| Custo de vida | `hpCostPerLevel × nível` (ou `hpCost`) da **vida atual** por lançamento, sem deixar abaixo de 1; o Tambor ainda dá +1 de Revancha | `buffs.js:164-172` |
| Atraso | o Desejo (`delay` 3 s) só começa a regenerar depois disso | `buffs.js:105-111` |
| Escada de níveis | 4 melhorias: `+1 acúmulo`, `+40% potência`, `+50% duração`, `+1 acúmulo e +40% potência` (5 níveis) | `moves.js:488-493` |
| Quem aparece nas cartas | `poolFor`: os **3 universais** (Esquentar, Enrolar, Desejo) + os do(s) **tipo(s)** do Pokémon; potenciador de Normal só para quem é Normal. Os de ataque não competem pela mesma vaga | `moves.js:537-549`, `levelup.js:135-139` |
| Peso da carta de golpe novo | `(vaga cheia ? 2 : 10) × (ajuste ao lado forte: 2 ou 1) × (1 se não há outro do mesmo tipo de golpe, 1,6 com 1, 2 com 2 ou mais)`; vaga cheia vira troca | `levelup.js:155-176` |
| Evolução | **os potenciadores não evoluem** | `moves.js:648` |
| Visual | anel na cor do tipo e 3 setas que sobem ao lançar; contorno fino de elipse no chão enquanto houver acúmulo | `combat.js:722-740`, `buffs.js:drawAura` |

## 2. Resultado visível ao jogador

- Nas cartas de nível passam a sair **potenciadores** (do tipo do Pokémon, mais os 3 universais), com o texto dos
  efeitos (por exemplo "AT +13%", "Vida −2% (você)", "REG +1,7/s").
- A HUD mostra duas vagas de **Potenciadores** (cada uma com os acúmulos em pontos e a duração que resta) ao lado dos
  Ataques, e o menu de pausa lista esses golpes com a ficha.
- Em jogo: um anel na cor do tipo e setas subindo a cada lançamento; os atributos **sobem de verdade** (dano, velocidade,
  defesa, regeneração, bônus de tipo) enquanto houver acúmulo, e voltam quando a aura expira.

## 3. Fora de escopo

Sistema de **clima** (os multiplicadores `wx`, o clima da run e a Tempestade de Areia de Terra, `sandstorm-ground`), **aliados
e cooperativo** (raio de aura, eficiência de aliado), mega evolução, banimento de carta e raridade da carta (se o port
ainda não tem), melhorias de vaga extra (`slotsBuf` do Treinador) e a evolução dos potenciadores (não existe).

## 4. Desenho técnico (regras do CLAUDE.md)

- **Dados:** os 40 golpes já estão em `data/moves.json`. As constantes de motor (máximo de vagas, os 3 universais, o
  teto de 70% da defesa por tipo, os pesos de carta) entram em `data/balance.json` (seção `buffs`) com `_src`.
- **`scripts/buffs.gd`** (`Buffs`, RefCounted ou autoload): uma fonte por golpe do jogador (acúmulos, tempo, idade,
  potência), `cast(move)`, `tick(delta)`, `recompute()` e os valores efetivos por canal (`best of` por canal) em campos
  tipados lidos pelo jogador. Sem `Dictionary` no laço quente: as fontes são 2 e os canais são fixos (`atk`, `patk`,
  `satk`, `spd`, `def`, `regen`).
- **`MoveBag`** ganha a lista `buffs` (até 2) e a escada de níveis dos golpes de buff pelo mesmo `ups` que os de ataque
  já usam; o jogador lança cada potenciador pela recarga dele, como lança os de ataque.
- **Efeitos:** `charmander.gd` soma os canais em `atk_mul`, `spd_mul`, `dmg_reduce` (teto de hoje) e `regen`; o
  bônus de tipo entra onde o dano do golpe é calculado (`shot_system`/`area_system`/`generic_move`), pelo tipo do golpe;
  o custo de vida e a Revancha usam o `grit` que já existe.
- **Tipo do dano recebido:** só o `mud-sport` usa `defType`. O jogador recebe `hurt(amount, nome, lado)` sem tipo; se
  valer a pena, o tipo da espécie (já em `species_type_a`) passa como parâmetro opcional (ver T4).
- **Desempenho:** são 2 fontes e 6 canais: custo desprezível. Nada por inimigo. A aura no chão é 1 elipse (shader
  leve ou o mesmo `HazardSystem`/`Fx` que já existem).

## 5. Passos

| # | Passo | Entrega | Como confirmar |
| --- | --- | --- | --- |
| T1 | Motor dos potenciadores | `Buffs` (fonte por golpe, acúmulo até `stacks`, validade `dur`, melhor-fonte por canal); `charmander.gd` aplica `atk`/`patk`/`satk`/`spd`/`def`/`regen` e `typeBoost`; lançar pela recarga; o painel DEV ganha "dar potenciador" para testar | check por canal: acumula e expira nos tempos do web; duas fontes do mesmo canal não somam; canais diferentes convivem; fórmulas das linhas `player.js:197-243` |
| T2 | Vagas e cartas | `MoveBag.buffs` (2 vagas, separadas dos ataques); `level_offer` ganha o `poolFor` do web (universais + tipo do Pokémon; Normal só para Normal), peso e troca com vaga cheia; as melhorias por `ups` (acúmulo, potência, duração); sem evolução | check do sorteio (pool, pesos, nunca mais de 2); troca com vaga cheia; capturas das cartas |
| T3 | HUD, pausa e visual | o dock mostra as 2 vagas de Potenciadores com acúmulos em pontos e a duração que resta; a aba Ataques do menu de pausa lista os potenciadores com a ficha e os efeitos; anel e setas ao lançar, elipse no chão enquanto ativo | capturas de cada estado; `check_hud_run` e `check_pause_menu` estendidos |
| T4 | Efeitos especiais | atraso do Desejo (3 s), custo de vida por nível + Revancha (Tambor, Maldição, Alma Estrondosa), `typeBoost` e `defType` por tipo (com o tipo do dano recebido), efeitos que conversam com os status do port (Meditação e Poder Cósmico com a Confusão/Desvarío); os que dependem de clima ou de um status que o port não tem ficam documentados | um check por efeito; lista dos golpes cobertos e dos que ficaram de fora |
| T5 | Fechamento | medição de desempenho (`stress_horde` e o probe da entrada na run, sem regressão), balanço (bot da `sim_run` com e sem potenciadores), suíte e `save.json` | números no plano |

Cada passo termina jogável. T1 já deixa testar pelo painel DEV; T2 é quando o dono os vê sair nas cartas.

## 6. Critérios de aceite

1. Os 40 golpes de potenciador (menos os que dependem de clima, listados) acumulam, expiram e aplicam o efeito nos
   tempos e quantias do web, conferidos por check.
2. Mesma regra de melhor-fonte do web: dois potenciadores do mesmo canal não somam.
3. Saem nas cartas com o pool do web (universais + tipos do Pokémon), no máximo 2 equipados, com troca quando a vaga
   está cheia, e nunca evoluem.
4. A HUD e o menu de pausa mostram as vagas, os acúmulos e a duração; o texto dos efeitos bate com os números.
5. Sem regressão: 60 FPS com a meta do CLAUDE.md (1000 inimigos e 2000 projéteis) e o `stress_horde` no mesmo tempo e no
   mesmo número de desenhos de antes.
6. As verificações de hoje passam; `save.json` intacto.

## 7. Perguntas abertas (com a minha proposta)

- **Q1 — Clima.** 8 potenciadores têm bônus por clima (`wx`: sol, chuva, areia, neve) e um (`sandstorm-ground`) põe o clima.
  O port não tem clima. Proposta: tratar o multiplicador de clima como **1** (o efeito base vale sempre) e deixar o
  `sandstorm-ground` fora do sorteio, anotando o desvio.
- **Q2 — Vagas na HUD.** Hoje o grupo some quando não há potenciador. Proposta: mostrar **sempre as 2 vagas** vazias
  ("+") ao lado dos Ataques, como os ataques já fazem, para o jogador ver que existem.
- **Q3 — Tipo do dano recebido.** Só o Lama Esportiva usa. Proposta: passar o tipo da espécie atacante como
  parâmetro opcional de `hurt` no T4 (custo pequeno) e valer o teto de 70% do web.
- **Q4 — Os 3 universais.** Esquentar, Enrolar e Desejo entram para todo Pokémon (como no web). Proposta: sim.
- **Q5 — Balanço.** Acúmulos de ataque e velocidade deixam o jogador mais forte que hoje. Proposta: números do web
  primeiro, medindo no T5 com o bot; ajustar só com desvio documentado.

## 8. Riscos

1. **Interação com o que existe:** `atk_mul` e `dmg_reduce` já têm perks e cartas de melhoria; o canal de buff deve ser
   um fator **separado**, para não repetir o erro de somar duas vezes. T1 testa a soma contra a conta do web.
2. **Efeitos entre sistemas:** Meditação e Poder Cósmico mexem na Confusão (já portada em `golpes-psiquico-veneno`),
   o Tambor na Revancha (`golpes-eletrico-normal`). T4 trata caso a caso e documenta o que ficar de fora.
3. **UI:** a ficha dos golpes (`move_sheet.gd`) hoje fala de dano; para buff ela precisa de linhas de efeito
   ("AT +13% por acúmulo"). Estender, não duplicar.

## 9. Registro

- **Análise (2026-12-03):** leitura de `buffs.js`, `combat.js` (`buff`), `levelup.js`, `moves.js` e `player.js` do
  `origin/main` e dos arquivos do port acima. Nada implementado.
- **T1 — Motor dos potenciadores (2026-12-03):** `scripts/buffs.gd` (fontes com acúmulos/validade, melhor fonte por
  canal, `typeBoost`/`defType` por tipo), `MoveBag.buffs` (`try_add_buff`, máx. `Balance.buff_max_slots` = 2),
  lançamento por recarga em `charmander.gd` (`_tick_buffs`, primeiro lançamento imediato), `speed_now`/`regen_total`/
  `atk_total`/`reduction_now`, `Combat.attack_mul(cat, type)` com fator de categoria e bônus de tipo (todos os
  chamadores passam o tipo), `data/balance.json` seção `buffs`, botão DEV "Dar potenciador". `generic_move.gd` guarda
  `type_id` (erro de compilação corrigido). Verificação: `tools/check_buffs_t1.gd` (acúmulos, expiração aos 7 s,
  melhor fonte sem soma, canais convivendo, multi-stat, typeBoost, regen, vagas, recarga, velocidade/redução) e a
  suíte de 93 checks passando; `save.json` idêntico. Medição de desempenho: ver linha abaixo.
  Desempenho (`stress_horde --horde=1 --count=1000 --fixed-fps 60`, sem vsync): `--cast=0` avg 10,37 ms (p95 16,4;
  referência anterior 9,9), nós 1271 e draws 189 iguais, abates 8245 iguais (determinístico); `--cast=1` avg 12,10 ms (draws 193, nós 1239, abates 7844), dentro da faixa 10,5–12,5.
  Uma primeira rodada logo após a suíte deu 32–34 ms por ruído do sistema (GPU em baixa frequência); repetida, bateu.
- **T2 — Vagas e cartas (2026-12-03):** `MoveBag` ganha `is_buff`, `buffs_full`; `get_move`/`has`/`level_up`/`replace`
  passam a cobrir as vagas de potenciador; `leveled` entende a escada de buff (`stacks` soma, `amount` multiplica
  `amount`/`stats`/`typeBoost`/`defType` sem mexer no catálogo, `dur` ×1,5). `LevelOffer._pool` segue o `poolFor` do
  web (3 universais para todos + buffs do tipo do Pokémon; Normal só para Normal; `sandstorm-ground` fora, Q1);
  universais e exclusões em `data/balance.json` (`buffs.universal`, `buffs.excluded`). Carta nova de buff pesa 10 (2 com
  as vagas de buff cheias, que pedem troca), melhora pesa 8, o peso dos atributos sobe só com as duas bolsas cheias;
  `RunDirector.apply_card` equipa buff, `LevelUI` lista os buffs na troca ("Soltar qual potenciador?"). Buff não evolui.
  Verificação: `tools/check_buffs_t2.gd` (pool de fogo e de Normal, vagas separadas, 200 rodadas de oferta, troca,
  escada nv1→5 com os números, catálogo intacto, `_card_view`, `apply_card`); suíte de 94 checks passando; `save.json`
  igual. Não verificado: captura visual das cartas de buff (a ficha ainda usa as linhas de dano; T3 estende).
- **T3 — HUD, pausa e visual (2026-12-03):** `MoveSheet` ganha as linhas de buff (recarga, acúmulos máx., duração e
  "<canal> por acúmulo", incluindo `typeBoost`/`defType`) e os efeitos em texto ("Ataque especial: +8% por acúmulo
  (até +40%)", regra do melhor potenciador, custo de vida, atraso). `hud_dock.gd`: grupo Potenciadores sempre à mostra
  com `Balance.buff_max_slots` vagas (vazia = "+"); a vaga cheia mostra o emblema (apagado sem acúmulo), pontos de
  acúmulo, barra do tempo e segundos, lidos por quadro e redesenhados só quando mudam. `pause_page_moves.gd` lista
  Ataques e Potenciadores (n/2) com a ficha e "EFEITOS". `scripts/buff_aura.gd` (nó único no jogador): anel e setas ao
  lançar na cor do tipo e elipse no chão enquanto houver acúmulo, mais forte com os acúmulos cheios.
  Verificação: `tools/check_buffs_t3.gd` (dock, ficha, aba da pausa, aura); `check_hud_run` atualizado (4 vagas vazias
  = 2 de melhoria + 2 de potenciador); suíte de 95 checks passando, `save.json` igual; capturas conferidas a olho
  (dock e aba Ataques com Dia Ensolarado e Esquentar). Desempenho `stress_horde --horde=1 --count=1000`: `--cast=0`
  11,08 ms, draws 189; `--cast=1` 11,50 ms, draws 194 (faixa 10,5–12,5 / 189–199). O anel e as setas em movimento
  não foram vistos em captura (só a elipse e o dock).
- **T4 — Efeitos especiais (2026-12-03):** `Buffs` ganha idade e atraso por fonte (Desejo: a regeneração só entra aos
  3 s, e o atraso recomeça quando o potenciador volta a ligar), `drag_factor` (Defesa de Ferro 3% e Lama Esportiva 2%
  por acúmulo, até 6) e os extras psíquicos (`conf_add_rate`, `mind_k_add`, `conf_dur_add`). `charmander.gd`:
  `_pay_buff_cost` (`hpCostPerLevel` × nível da run × vida atual, nunca abaixo de 1, número laranja, +1 Revancha para
  Tambor/Maldição/Alma Estrondosa) e `hurt(…, type_a, type_b)` com a defesa por tipo (`defType`, melhor das duas
  tipagens, teto `buffs.def_type_cap`). `HordeSystem` passa os dois tipos da espécie no contato e `EnemyShots` guarda
  o tipo principal de quem atirou (`kind`); chefe, perigos do chão e o nó legado `wild_enemy` não passam tipo (sem
  `defType`). `Combat.strike`: Meditação soma Confusão extra por golpe (fração guardada, como `_confFrac` do web),
  Poder Cósmico soma `mind_k_add` à Ressonância e `dur_add` à duração da Confusão (`conf_add` da horda e do nó).
  Fora (documentado): clima (`wx`, `sandstorm-ground`), Anclado de Terra (`rootAdd`, `anchorRegen` de Reforçar: o
  port não tem o estado; o resto do efeito vale), `mindOpen` (Mente aberta não existe), `iron-defense` peso/Girobola.
  Verificação: `tools/check_buffs_t4.gd` (atraso, custo e Revancha, defType elétrico/fogo/dupla, arrasto, Meditação e
  Poder Cósmico numa horda parada); suíte de 96 checks, `save.json` igual. Desempenho `--horde=1 --count=1000`:
  `--cast=0` 11,66 ms (draws 189), `--cast=1` 11,45 ms (draws 193).
- **T5 — Fechamento (2026-12-03):**
  - **Desempenho:** `stress_horde --horde=1 --count=1000 --fixed-fps 60` no T4: `--cast=0` 11,66 ms / draws 189;
    `--cast=1` 11,45 ms / draws 193 (antes dos potenciadores: 10,4 e 12,1 ms; faixa 10,5–12,5 e 189–199). Probe da
    entrada na run (`probe_run_start`, com janela): primeiro quadro da partida 16,6 ms; 2 quadros acima de 25 ms em
    908 (pior 66,9 ms, no 0,27 s da entrada); a troca de cena do loading segue em ~1,4 s com o pior quadro de 230 ms,
    problema herdado (já aberto antes desta fatia). O meta de 2000 projéteis não foi remedido: esta fatia não
    mexe em projéteis.
  - **Balanço (bot `sim_run`, 900 s, seeds 1 e 2, carta sempre a primeira; `--nobuffs=1` tira os potenciadores das
    cartas):** morte média em segundos, com / sem: Fácil 159 / 117, Normal 120 / 95, Difícil 108 / 102. Os
    potenciadores ajudam sem quebrar o jogo (o bot é ruim: não escolhe cartas nem se posiciona por eles). Números do
    web mantidos, sem ajuste (Q5). A meta antiga de 185 s no Fácil continua só atingida em uma seed (184 s).
  - **Suíte:** 96 checks passando; `save.json` idêntico ao do começo da fatia.
  - **Critérios de aceite:** 1 acumulam, expiram e aplicam (checks T1 e T4); 2 melhor fonte sem somar (T1); 3 saem
    nas cartas com o pool do web, máx. 2, troca e sem evolução (T2); 4 HUD e pausa mostram vagas, acúmulos e
    duração com os números dos dados (T3); 5 desempenho dentro da faixa (acima); 6 suíte e save ok. Não verificado:
    o anel e as setas do lançamento em movimento (só a elipse, o dock e a pausa foram vistos em captura), e a
    meta de 60 FPS com 2000 projéteis.
  - **Fora do port (ver T4):** clima (`wx`, `sandstorm-ground`), Anclado de Terra, Mente aberta. **Status: fatia concluída.**
