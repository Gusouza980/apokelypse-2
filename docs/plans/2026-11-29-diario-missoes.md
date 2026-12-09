# Plano: Diário — Missões e Conquistas

- Data: 2026-11-29
- Pedido original (dono): "Próxima fatia". Entre as opções, o dono escolheu
  **Diário: Missões**: missões diárias e semanais e conquistas do web, que dão moedas e tickets.

## Resultado visível ao jogador

- O mural de recados do acampamento abre: a aba **Diário** deixa de dizer "Em breve".
- **Missões:** 3 diárias e 2 semanais, sorteadas pela data e pelo save, como no web.
  - Cada uma mostra o texto ("Derrote 500 Pokémon"), uma barra de progresso e o prêmio.
  - Terminada, ganha o botão **Pegar prêmio**.
  - Uma vez por dia, dá para **trocar** uma diária ainda não terminada por outra.
- **Conquistas:** lista por categoria (Coleção, Sobrevivência, Combate, Fendas e Lendários,
  Missões), com medalha de bronze, prata ou ouro, progresso e prêmio. São dadas sozinhas ao
  atingir a meta.
- **Durante a run,** um aviso no alto da tela mostra "Missão concluída: …" ou "Conquista: …"
  quando acontece.
- A aba **Diário** e o mural mostram quantos prêmios esperam para ser pegos.
- O mural ganha papéis novos e um brilho quando há prêmio esperando.

## Fora de escopo

- Missões e conquistas de sistemas que o port não tem:
  - missões: baú com cadeado (`chest`) e objeto equipável (`item`);
  - conquistas: brilhantes (`shiny*`), Sentença de Arceus (`judge*`), objetos (`items*`), arenas
    por tipo (`arenas`), partidas em grupo (`group*`) e todos os movimentos evoluídos
    (`evoAll`, porque o port tem poucas evoluções de golpe).
  - Ficam nos dados, mas não são sorteadas nem mostradas.
- Conquistas por lendário (`leg_<dex>`, uma por lendário do web): entram quando o port tiver os
  lendários da fenda em número. Ficam os contadores `leg10` e `leg30`.
- Perfil e títulos. Os títulos ficam guardados no save (`ach`), mas não são exibidos.
- Ranking (`CLAUDE.md` 2.4).

Regras: `CLAUDE.md` 1.4 (contar abates no laço quente sem alocar), 2.2 (números do web), 2.3
(dados em `data/*.json`) e 3 (sorteio com seed).

## 1. Como o web faz (fonte)

| Peça | Arquivo | Como é |
| --- | --- | --- |
| Sorteio | `js/systems/progress.js` `rng`, `pickSet`, `ensure` | hash FNV-1a da semente (`id do período + save.created`) e gerador tipo mulberry32; 3 diárias de `daily` e 2 semanais de `weekly`, sem repetir; meta sorteada em `goals`; tipo sorteado entre os 18 quando `param: 'type'` |
| Períodos | `js/net/ranking.js:66` `periodIds` | dia `dAAAAMMDD` e semana ISO `wAAAA-SS`, na hora de Madri |
| Avanço | `progress.js` `advance` | por evento (`kill`, `runEnd`, `rift`, `evolve`, `missionDone`); `mode: 'max'` guarda o maior valor, senão soma; avisa uma vez ao completar |
| Prêmio | `progress.js` `claim`, `grant` | pegar à mão; soma `coins`, `t1` e `t10`; `stats.missionsDone += 1`; emite `missionDone` (conta para a semanal `wdaily`) |
| Troca | `progress.js` `reroll` | 1 diária não pega por dia, sorteando outra que não esteja na lista |
| Modelos | `js/data/missions.js` | 10 diárias e 6 semanais, com metas e prêmios (ex.: `kill` 300/500/800 → 2 tickets + 150 moedas; `wkill` 4000/6000 → 1 ticket ×10 + 800) |
| Conquistas | `js/data/achievements.js` | 44 fixas + 1 por lendário; `tier` 1–3; `value(save) ≥ goal` dá o prêmio sozinho; verificadas no máximo 1 vez por segundo durante a horda (`checkAch`) |
| Estatísticas novas | `progress.js` `event` | `bossesTotal`, `riftWins`, `evolutions`, `missionsDone`, `legends{dex}` |

**Eventos que o port já tem:**
- abates: `horde_system._kill` e `wild_enemy.hurt`, com o grupo `boss`;
- fim de run: `RunDirector._show_end`, com tempo, nível e moedas;
- vitória na fenda: `rift_system._win`;
- evolução de golpe: carta `evo`, em `run_director.apply_card` → `bag.evolve`;
- tiradas de gacha e Pokémon possuídos: `SaveGame`.

## 2. Decisões técnicas

- **Dados.** `data/missions.json` e `data/achievements.json` copiam as listas do web: ids, metas,
  prêmios e medalhas, com os textos em português.
  - As funções do web (`match`, `value`) viram campos declarativos, por exemplo
    `"match": "boss"`, `"value": "minutes"`, `"mode": "max"` e `"stat": "totalKills"`.
  - Um campo `port` lista o que o port honra.
- **Autoload `Journal`** (`scripts/journal.gd`):
  - sorteio com o **mesmo gerador do web** (FNV-1a + mulberry32), para que a mesma semente dê as
    mesmas missões;
  - `ensure`, `advance`, `claim`, `reroll`, `check_achievements` e `pending`;
  - estado no save em `missions` e `ach`, com as chaves do web.
- **Data:** usa o **dia local** do computador, e não a hora de Madri. O jogo é local, sem
  ranking, então não precisa sincronizar com outros jogadores. Desvio documentado.
- **Abates no laço quente.**
  - A run conta em arrays tipados: `PackedInt32Array` com 18 posições por tipo, total e chefes.
  - Uma vez por segundo, os contadores vão para as missões e conquistas e são zerados, como o
    `checkAch` do web limita a verificação durante a horda.
  - Nada de `Dictionary` nem `String` por abate.
  - O tipo de cada espécie da horda já é conhecido na carga; vira um índice inteiro por espécie.
- **Fim de run:** um evento `runEnd` (minutos, nível, moedas, tipos do parceiro) e uma
  verificação de conquistas.
- **Avisos:** uma faixa no topo da tela, numa `CanvasLayer`, com fila; cada aviso dura 2,8 s,
  como `showNext` no web.
- **UI.** A aba Diário do `camp_menu` ganha as abas internas Missões e Conquistas, com o mesmo
  padrão do Progresso: linhas criadas uma vez e foco mantido.
  - O contador de prêmios pendentes aparece no rótulo da aba ("Diário · 2").
  - O mural ganha uma textura com papéis novos e uma luz fraca quando há prêmio pendente.

## 3. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 ✅ | Dados e autoload | `missions.json`, `achievements.json`, `journal.gd`: sorteio igual ao web, períodos, avanço, prêmio, troca, conquistas, estatísticas novas no save |
| T2 ✅ | Eventos da run | contadores tipados de abates; flush de 1 s; chefe, fenda, evolução de golpe e fim de run; avisos em jogo |
| T3 ✅ | Mural | painel Diário (Missões e Conquistas), pegar prêmio, trocar diária, pendentes na aba, mural com papéis novos e brilho |
| T4 ✅ | Verificação | checks (sorteio contra o web, avanço, prêmio, troca, conquistas, contadores), estresse antes e depois, capturas |

## 4. Medição

- O que importa é o laço da horda: rodar `stress_horde` 1000 + fogo antes e depois do T2, com a
  GPU livre.
  - Meta: diferença de média dentro do ruído entre execuções (cerca de 0,2 ms).
  - Mesmas mortes e mesmo nível: contar não pode mudar a run.
- `bench_title` com o Diário aberto: dentro da meta da tela inicial.

## 5. Critérios de aceite

1. Com a mesma data e o mesmo `created`, as missões sorteadas são iguais às do web. Um check
   confere contra valores calculados com o código do web.
2. Abates, chefes, tempo, nível, moedas, fenda e evolução de golpe avançam as missões certas, com
   `mode: max` e soma como no web. Completar avisa uma vez.
3. Pegar o prêmio soma moedas e tickets, conta `missionsDone` e avança `wdaily`. Pegar duas vezes
   não paga duas.
4. Trocar uma diária funciona uma vez por dia e não repete missão.
5. As conquistas portadas são dadas sozinhas, uma vez, com o prêmio.
6. Diário, pendentes na aba e mural funcionam por teclado, controle e mouse.
7. O estresse dá as mesmas mortes e uma média dentro do ruído. Os checks passam.

## 6. Perguntas abertas para o dono

- **Q1 — Data:** usar o dia local do computador, como o plano propõe, ou a hora de Madri, como o
  web? A hora de Madri só importa para quem compara missões com outros jogadores.
- **Q2 — Missão "Evolua um golpe":** o port tem poucas evoluções de golpe. Manter `evolve` e
  `wevolve` no sorteio, como no web, ou tirá-las até haver mais?

## 7. Registro

O dono aprovou o plano sem responder às perguntas. Seguem os padrões propostos: Q1 com o dia
local e Q2 mantendo `evolve` e `wevolve` no sorteio.

### T1 — dados e autoload (2026-11-29) ✅

- **`data/missions.json`** traz os 10 + 6 modelos de `js/data/missions.js`.
  - As funções do web viram campos (`match`, `value`, `mode`, `param`).
  - `types` guarda os 18 tipos na ordem de `Object.keys(G.U.TYPE_NAME)` (`util.js:149`), da qual
    o sorteio do tipo depende.
  - `port` lista os 14 que o port avança.
  - Conferido por script contra o web: os 16 `ev`, `goals` e `reward` batem.
- **`data/achievements.json`** traz as 43 conquistas fixas de `js/data/achievements.js`, com
  `value` declarativo (`owned`, `stat`, `stat_minutes`, `count`, `legends`, `shinies`). `port`
  lista as 30 que o port mede.
  - Conferido contra o web: `cat`, `tier`, `goal` e `reward` batem.
  - `ownAll` e `legAll` usam meta calculada (`dex_total`, `legends_total`), como o web faz em
    tempo de execução.
- **Autoload `Journal`** (`scripts/journal.gd`), depois do `Upgrades`.
  - `WebRng` é o gerador de `progress.js` (FNV-1a + mulberry32) em uint32 com máscara.
    `Math.imul` foi feito em partes de 16 bits, para não estourar o int64.
  - `pick_set` é o `pickSet` do web. Um modelo sem sistema no port (`chest`, `item`) é
    descartado sem sortear meta, e o laço segue no mesmo gerador. Desvio: daí em diante a lista
    difere da do web.
  - `period_ids` usa o dia local e a semana ISO.
  - `ensure`, `advance` (soma ou `max`, aviso único pelo sinal `notice`), `claim` (paga,
    `missionsDone`, avança `wdaily`, grava), `reroll` (1 por dia, sem repetir), `pending`,
    `check_achievements` (uma vez, com prêmio) e `reward_text`.
  - Os tickets dos prêmios entram no `RunConfig`, de onde o `SaveGame` copia ao gravar.
- **Vetores do web.** `tools/webref/missions_ref.js` roda no node o código de
  `js/systems/progress.js` (`rng`, `make`, `pickSet`) com os modelos e tipos do web.
  - Saída: 3 sorteios crus e as missões para 6 sementes de dia e 3 de semana.
  - O resultado está embutido no check.
- **Check novo `tools/check_journal_t1.gd`:**
  - os 18 números crus do gerador batem com o web (tolerância 1e-12);
  - as listas batem até o primeiro modelo sem sistema; as semanais, inteiras;
  - semana ISO (29/11/2026 = W48; 01/01/2027 = 2026-W53);
  - missões do save no dia fixo;
  - avanço (soma, `max` e moedas 180 + 150);
  - pendentes;
  - prêmio pago uma vez;
  - troca uma por dia, sem repetir e não na missão pega;
  - conquistas `own1` e `kills1k` dadas uma vez, `kills10k` não;
  - 30 conquistas do port.
- **Verificação:** 43 de 43 checks passam; nenhum arquivo no `user://` do jogo.

### T2 — eventos da run (2026-11-29) ✅

- **Contadores tipados no `Journal`.**
  - `note_kill(tipo_a, tipo_b, chefe, lendário)` só soma inteiros: total, um
    `PackedInt32Array` de 18 tipos e chefes. Não aloca.
  - `_process` leva tudo às missões a cada 1 s de jogo (`flush`), e também confere as
    conquistas.
  - Chefe e lendário fazem `flush` na hora, como o web.
  - `flush` trata as missões `kill`: total, `match boss` com os chefes e `match type` com a
    contagem do tipo sorteado. Também soma `stats.bossesTotal`.
- **Horda.** `horde_system` guarda o tipo de cada espécie como índice
  (`species_type_a`/`species_type_b`, na carga, por `Journal.dex_types`) e o nó do `Journal`
  (`_journal`). `_kill` chama `note_kill` com dois inteiros.
- **Inimigos-nó.** `wild_enemy` chama `note_kill` ao morrer, com o chefe (grupo `boss`) e o
  lendário (grupo `legend`), que grava `legends[dex]`.
- **Outros eventos.**
  - Fenda: `rift_system._win` → `note_rift` (`stats.riftWins`, missão `rift`).
  - Evolução de golpe: carta `evo` → `note_evolve` (`stats.evolutions`, `evoMoves`, missão
    `evolve`).
  - Fim de run: `RunDirector._show_end`, depois do pagamento, chama `run_end` com minutos, nível,
    moedas ganhas e tipos do parceiro, e grava.
  - `RunDirector._ready` zera os contadores (`begin_run`).
- **Avisos.** Uma `CanvasLayer` 95 do `Journal` mostra no topo "Missão concluída: …" ou
  "Conquista: …", com fila de 2,8 s cada (`showNext` do web). Aparece na run e no acampamento.
- **`check_save_t3`** passou a marcar como ganhas as conquistas que a run dele alcança (`own1`,
  `boss1`). Senão, o pagamento delas (100 moedas) se somava ao da run que o check mede.
- **Check novo `tools/check_journal_t2.gd`:**
  - 40 Rattata da horda mortos no mesmo quadro não vão às missões antes de 1 s de jogo (soma
    dos `delta`; no headless o relógio corre diferente);
  - depois do flush, `kill` vale 40 e `killType` (normal) vale 40, sem limitar à meta, como o web;
  - chefe de marco completa a missão na hora, soma `bossesTotal`, dá `boss1` e mostra o aviso;
  - carta `evo` da Brasa avança `wevolve` e `evolutions`;
  - fim de run de 13 min dá `wsurvive` = 13;
  - 3 pendentes.
- **Medição** (na tomada, perfil `performance`, GPU livre):

| Caso | antes do T2 | depois do T2 |
| --- | --- | --- |
| `stress_horde` 1000 + fogo, inimigos-nó | 14,63–14,71 ms, 8386 mortes | 14,69–14,76 ms, 8386 mortes |
| `stress_horde` 1000 + fogo, `--horde=1` (A/B desligando só a chamada ao `Journal` em `_kill`) | 9,14–9,16 ms, 7647 mortes | 9,16–9,17 ms, 7647 mortes |

  - Diferença dentro do ruído e as mesmas mortes: contar não muda a run.
  - Nós: 3008, contra 3002 (+6 do `Journal` e do aviso). Um draw a mais (1183) quando o aviso
    aparece: a run de estresse ganha conquistas na memória.
- **Verificação:** 44 de 44 checks passam; nenhum arquivo no `user://` do jogo.

### T3 — mural (2026-11-29) ✅

- **Painel Diário** (`camp_menu._build_journal`):
  - abas internas Missões e Conquistas, com lista rolável;
  - Missões: seções "Diárias" e "Semanais". Cada linha é um `Button` com título (com reticências
    se não couber), barra de progresso, "N / meta", prêmio e estado ("Pegar prêmio" dourado,
    "Prêmio pego").
  - As diárias têm o botão "Trocar" ao lado, que some depois da troca do dia.
  - Conquistas: por categoria, com medalha na cor do `tier`, nome, descrição, prêmio e
    "Conquistada" ou "N / meta".
  - As linhas são criadas uma vez e só trocam de texto, então o foco fica.
  - Os rótulos da direita ficam presos à borda da linha, porque a largura muda com o "Trocar" e
    a rolagem.
- **Título.**
  - `claim_mission` e `reroll_mission` repintam e depois escrevem o aviso: "Prêmio pego: …",
    "Ainda falta: …" ou "A troca de hoje já foi usada."
  - `_refresh_journal` confere as conquistas ao abrir, como `menu.js open → checkAch`, monta as
    linhas e atualiza os pendentes.
- **Pendentes.**
  - O rótulo da aba vira "Diário · N".
  - O mural troca para `notice_board_new.png` (pintado em `paint_camp.gd`: um recado a mais e
    uma estrela dourada) e acende uma `PointLight2D` fraca.
  - A placa "Em breve" saiu, e o Diário entrou em `OPEN_PLACES`.
- **Aviso na tela:** a fila do `Journal` agora aparece abaixo da barra de abas, à esquerda do
  painel, em (170, 72), e não cobre mais as abas nem o título do painel.
- **Checks ajustados:**
  - `check_camp_t6`: só a placa do Mercado resta.
  - `check_upgrades_t3`: `own1` já ganha, porque o título agora paga a conquista ao abrir.
- **Check novo `tools/check_journal_t3.gd`:**
  - "Diário · 2" e mural brilhando;
  - foco na primeira missão;
  - prêmio pago pela linha, com o foco ficando;
  - "Diário · 1";
  - aviso de missão não terminada;
  - troca uma vez (o botão some, a segunda é recusada);
  - semanal paga zera os pendentes e apaga o brilho;
  - 30 conquistas, `own1` conquistada;
  - o aviso das missões não aparece nas conquistas.
- **Verificação:**
  - 45 de 45 checks passam; capturas conferidas.
  - `bench_title` com a GPU livre: parado, 1,07–1,08 ms; trocando abas, 1,04–1,05 ms (p99
    1,63–2,04). Igual a antes (1,04–1,07), dentro da meta.
  - Nós: 4881, contra 4633, pelas linhas do Diário.

### T4 — verificação (2026-11-29) ✅

**Medições** (na tomada, perfil `performance`, GPU livre com motivo `0x1`, ociosa), 2 execuções:

| Caso | média | p99 | mortes | nós |
| --- | --- | --- | --- | --- |
| `stress_horde` 1000 + fogo, inimigos-nó | 14,59–14,70 ms | 26,4–27,0 | 8386 | 3008 |
| `stress_horde` 1000 + fogo, `--horde=1` | 9,18–9,31 ms | 17,4–17,7 | 7647 | 924 |
| `bench_title --tabs` | 1,04–1,05 ms | 1,96–1,99 | — | 4881 |

- Antes da fatia, hoje: 14,63–14,71 ms (nós) e 9,14–9,16 ms (horda, A/B do T2). A diferença fica
  no ruído.
- Mortes e nós iguais entre as execuções.
- Os draws variam em 1 (1183/1184; 153/154): é o aviso na tela, visível num quadro a mais ou a
  menos. Não muda a run.
- `tools/webref/missions_ref.js` rodado de novo: a saída é idêntica à embutida em
  `check_journal_t1`.

**Critérios de aceite:**

| # | Critério | Situação | Como foi conferido |
| --- | --- | --- | --- |
| 1 | Mesma data e `created` sorteiam as mesmas missões do web | ✅ com o desvio do plano | `check_journal_t1`: 18 números crus e 9 sorteios contra o código do web rodando no node. Iguais até o primeiro modelo sem sistema no port (`chest`, `item`) |
| 2 | Abates, chefes, tempo, nível, moedas, fenda e evolução avançam as missões certas | ✅ | `check_journal_t1` (soma, `max`, moedas), `check_journal_t2` (horda por tipo, chefe na hora, carta `evo`, fim de run) |
| 3 | Prêmio soma moedas e tickets, conta `missionsDone` e avança `wdaily`; uma vez só | ✅ | `check_journal_t1`, `check_journal_t3` |
| 4 | Troca uma vez por dia, sem repetir | ✅ | `check_journal_t1`, `check_journal_t3` |
| 5 | Conquistas portadas dadas sozinhas, uma vez, com prêmio | ✅ | `check_journal_t1`, `check_journal_t2` (`boss1`), `check_journal_t3` (`own1` ao abrir) |
| 6 | Diário, pendentes e mural por teclado, controle e mouse | ✅ com ressalva | `check_journal_t3` (foco, `pressed`, troca, pendentes, brilho). **Controle físico não testado** |
| 7 | Estresse com as mesmas mortes e média no ruído; checks passam | ✅ | tabela acima; 45 de 45 checks |

**Fenda:** `check_journal_t2` passou a chamar o próprio `rift_system._win`. Confere a missão
`wrift`, `stats.riftWins` e a conquista `rift1`. A luta inteira na fenda (portal, arena,
lendário) não é jogada pelo check.
