# Plano: persistência do progresso

- Data: 2026-11-29
- Pedido original (dono): "Próxima fatia". Entre as opções, o dono escolheu **Persistência**,
  porque hoje nada é salvo em disco e Melhorias, Loja e Missões dependem de progresso salvo.

## Resultado visível ao jogador

- Fechar e reabrir o jogo mantém o parceiro, os Pokémon ganhos no gacha, os tickets e as moedas.
- Ao fim de cada run, o painel de resultado mostra as moedas ganhas e avisa quando há recorde de
  tempo.
- A aba **Jogar** do acampamento mostra o painel de recordes do web:
  - runs;
  - melhor tempo;
  - melhor nível;
  - derrotados.
- O rodapé do acampamento mostra as moedas ao lado dos tickets.
- Um save ilegível não apaga nada: o arquivo vai para `save.bad.json` e o jogo começa limpo, com
  aviso.

## Fora de escopo

- Contas, nuvem, Firebase, modo convidado e vários perfis (`CLAUDE.md` 2.4). Há um save só, local.
- Checkpoint no meio da run. O web grava a cada 20 s (`game.js` `noteCheckpoint`) e resgata a
  run interrompida; aqui, fechar no meio da run perde só o pagamento do fim.
- Gastar moedas (Loja, Melhorias). Esta fatia só ganha e guarda.
- Campos do web que o port ainda não usa: shiny, skins, IVs, melhorias, MT, mochila, missões,
  maestria e outros. Ficam **preservados** se já existirem no arquivo, mas não são criados nem
  lidos.
- Ajustes do dispositivo: já ficam em `user://settings.cfg` (`GameSettings`, fatia do
  acampamento, T6).

Regras: `CLAUDE.md` 2.2 (fidelidade: nomes e fórmulas do web), 2.3 (formato compatível com o web)
e 3 (verificar). Não toca em laço quente: grava só em eventos (fim de run, gacha, troca de
parceiro, ticket).

## 1. Como o web salva (fonte)

| Peça | Arquivo | Como é |
| --- | --- | --- |
| Formato | `js/core/db.js:99` `newSave` | objeto JSON com `v: 4`, `coins: 500` (`START_COINS`), `owned: {dex: {at, from, iv}}`, `partner`, `tickets: {t1, t10}`, `stats: {runs, bestTime, bestLevel, totalKills, pulls, coinsEarned, …}` e mais ~50 campos |
| Migração | `db.js` `migrate` | preenche o que faltar a partir de `newSave`, sem apagar nada |
| Escrita | `db.js:58-95` | `localStorage`; antes de gravar, copia o anterior para `<chave>.bak` (no máximo a cada 10 min); registro ilegível vai para `<chave>.bad` antes de ser sobrescrito |
| Fim da run | `js/game.js` `applyPayout` | `ranked = time` (s); moedas = `floor(ranked/5) + floor(kills·0,25) + bosses·80 + moedas do chão`, vezes o multiplicador; `+1` ticket ×1 se a run passou de 60 s; `runs += 1`, `totalKills += kills`, `bestTime = max`, `bestLevel = max`, `coinsEarned += moedas`; recorde se `ranked > bestTime` antigo |
| Gacha | `js/systems/gacha.js:200` | `stats.pulls += n` |
| Painel de recordes | `js/ui/menu.js:107-110` | "Runs · Melhor tempo / Melhor nível · Derrotados" |

O que o port tem hoje:
- `RunConfig` (autoload) guarda `mode`, `dex`, `owned: Array[int]`, `tickets` e `tickets_ten`, só
  na memória;
- os tickets entram na hora em que são pegos (`pickups.gd:47`);
- não há moedas nem contagem de chefes.

## 2. Decisões técnicas

- **Autoload novo `SaveGame`** (`scripts/save_game.gd`). Um arquivo JSON em `user://save.json`,
  com as **mesmas chaves do web** onde o port já tem o dado:
  - `v`, `coins`, `owned` (dex → `{at, from}`), `partner`, `tickets.t1`, `tickets.t10`;
  - `stats.runs`, `stats.bestTime`, `stats.bestLevel`, `stats.totalKills`, `stats.pulls`,
    `stats.coinsEarned`.
  - Chaves desconhecidas são lidas e regravadas como vieram, para um save do web (ou de uma
    versão futura) não perder nada.
- **`RunConfig` continua sendo quem o jogo consulta.** `SaveGame` carrega o arquivo para o
  `RunConfig` na abertura e grava quando algo muda. Os scripts que já leem `RunConfig` não mudam.
- **Escrita segura:**
  1. grava em `save.tmp.json`;
  2. copia o save anterior para `save.bak.json` (no máximo a cada 10 min, como no web);
  3. renomeia o `.tmp` por cima.
  - Na leitura, um arquivo ilegível vai para `save.bad.json`, e o jogo tenta o `.bak` antes de
    começar limpo.
- **Quando grava:** troca de parceiro, `grant` (gacha), tirada de gacha, ticket pego e fim de run.
  São eventos raros, e o arquivo tem poucos KB. Nada roda por quadro.
- **Testes** usam `SaveGame.path` apontando para um arquivo próprio e o apagam no fim (o mesmo
  padrão do `GameSettings`).
- **Moedas** entram agora com a fórmula do web:
  - `floor(tempo/5) + floor(abates·0,25) + chefes·80`;
  - multiplicador 1 e sem moedas do chão, porque o port ainda não tem nenhum dos dois;
  - a contagem de chefes vem do `RunDirector`: os do marco (`milestone_boss.gd`) e o Mewtwo. A
    implementação confere no web o que conta como `bosses`.
- **Tickets:** o web soma os tickets pegos só no fim (ou no checkpoint); o port soma na hora.
  - O port **mantém a soma imediata e grava na hora**, para não perder tickets ao fechar no meio
    da run, já que não há checkpoint.
  - O `+1` ticket por run com mais de 60 s entra no fim, como no web.
  - Desvio documentado.

## 3. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 ✅ | `SaveGame` | autoload, formato, migração (preenche o que falta, preserva o resto), escrita segura, `.bak`/`.bad`, carga para o `RunConfig` |
| T2 ✅ | Gravar nos eventos | parceiro, `grant`, `pulls`, ticket pego |
| T3 ✅ | Pagamento do fim da run | estatísticas, moedas, ticket de 60 s, recorde; painel de resultado mostra moedas e "Recorde!" |
| T4 ✅ | Acampamento | painel de recordes na aba Jogar; moedas no rodapé |
| T5 ✅ | Verificação | checks novos (save, migração, corrupção, pagamento), todos os checks, medição do custo de gravar |

## 4. Medição

- A run não muda: gravar só acontece no fim. Mesmo assim, rodar `stress_horde` antes e depois,
  porque o ticket pego grava na hora.
- Medir o tempo de `SaveGame.save()` com um save cheio (969 Pokémon possuídos). Meta: menos de
  5 ms, para não engasgar quando um ticket é pego no meio da horda.

## 5. Critérios de aceite

1. Ganhar um Pokémon, trocar de parceiro e pegar tickets, fechar e reabrir: tudo volta igual.
2. Fim de run: `runs`, `totalKills`, `bestTime`, `bestLevel`, moedas e o ticket de 60 s batem
   com as fórmulas do web (seção 1). O painel mostra as moedas e o recorde.
3. A aba Jogar mostra runs, melhor tempo, melhor nível e derrotados. O rodapé mostra as moedas.
4. Um save com chaves desconhecidas é regravado sem perdê-las. Um save sem chaves novas é
   completado com os padrões.
5. Um save corrompido vai para `save.bad.json`. O jogo usa o `.bak`, se houver, ou começa limpo,
   sem travar.
6. Nenhum teste deixa arquivo no `user://` do jogo, e os checks passam.
7. A medição da seção 4 está registrada, dentro da meta.

## 6. Perguntas abertas para o dono

- **Q1 — Moedas agora?** O plano faz o jogo ganhar e guardar moedas já nesta fatia, com a
  fórmula do web, mesmo sem onde gastar ainda. A alternativa é deixar as moedas para a fatia da
  Loja ou das Melhorias.
- **Q2 — Tickets:** manter a soma na hora em que o ticket é pego, como o port já faz e o plano
  propõe, ou somar só no fim da run, como o web? A segunda opção perde os tickets se o jogo
  fechar no meio da run, porque não há checkpoint.
- **Q3 — Começo:** o web começa com 500 moedas (`START_COINS`). O plano segue isso.

## 7. Registro

O dono aprovou o plano sem responder às perguntas. Seguem os padrões propostos: Q1 moedas já
nesta fatia, Q2 tickets somados na hora e Q3 começo com 500 moedas.

### T1 — `SaveGame` (2026-11-29) ✅

- **Autoload `SaveGame`** (`scripts/save_game.gd`), registrado depois do `GameSettings`.
  - `new_save()` e `migrate()` seguem `db.js`, com `v: 4`, 500 moedas, Charmander como
    `starter` e `stats` com as 6 chaves que o port usa.
  - `migrate` só completa o que falta. As chaves desconhecidas ficam como vieram.
- **Ida e volta.**
  - `apply_to_config()` passa do arquivo para o `RunConfig`: `owned`, `dex` e tickets.
  - `pull_from_config()` faz o caminho inverso. Pokémon novo ganha `at` em ms e `from`; os
    antigos não mudam.
- **Escrita.**
  - Grava em `.tmp`, copia o anterior para `.bak` (no máximo a cada 10 min) e renomeia o `.tmp`
    por cima.
  - O JSON sai com `full_precision`, e `_normalize` devolve os inteiros que o Godot lê como
    float. Assim `"coins": 1234` e as datas em ms não viram `1234.0` nem notação científica.
- **Leitura.**
  - Arquivo ilegível: o texto vai para `.bad`, depois vale o `.bak`, depois um save novo. Fica
    marcado em `last_load`, com aviso.
  - O parser não imprime erro, porque o arquivo ruim é esperado.
- **Proteção do save real.**
  - Em scripts `-s`, `enabled = false`: tudo só na memória.
  - `stress_horde.gd` chama `use_memory_defaults()` no `_enter_tree`, antes de o jogador ler o
    parceiro no `_ready`. A medição não depende do progresso de quem joga.
- **Check novo `tools/check_save_t1.gd`:**
  - save novo;
  - ida e volta (Bulbasaur, parceiro, tickets);
  - save do web com `shiny`, `pupg` e `iv` preservados, `pulls` completado e inteiros
    preservados;
  - `.bak` usado com `.bad` guardado;
  - começo limpo sem `.bak`.
  - Usa `user://save_check*.json` e apaga no fim.
- **Verificação:**
  - 36 de 36 checks passam;
  - nenhum `save*.json` nem `settings*.cfg` sobrou no `user://` do jogo;
  - `stress_horde` 1000 + fogo, duas vezes: as mesmas 8386 mortes, nível 29 e 3000 nós.

### T2 — gravar nos eventos (2026-11-29) ✅

- **`RunConfig.changed(reason, amount)`** é emitido em `grant` ("grant"), `choose_partner`
  ("partner"), `add_ticket` ("ticket") e `note_pulls` ("pulls").
  - `gacha_roll.pull()` chama `note_pulls(count)` depois de descontar os tickets e conceder os
    Pokémon, como `js/systems/gacha.js:200` (`stats.pulls += n`).
- **`SaveGame._on_changed`** soma os `pulls` no save e agenda **uma** gravação adiada
  (`call_deferred`).
  - Uma tirada de 10 (10 `grant` + `pulls`) grava uma vez.
  - Trocar de parceiro e pegar um ticket no mesmo quadro também grava uma vez.
  - Os Pokémon novos entram com `from: "gacha"`, a única fonte hoje.
- **Check novo `tools/check_save_t2.gd`:**
  - tirada de 10 com 1 gravação, `pulls` 10, tickets descontados e Pokémon novos com
    `from: "gacha"`;
  - parceiro e ticket ×10 gravados;
  - disco desligado não grava.
- **Medição de gravação** (`tools/bench_save.gd`): save cheio com os 969 Pokémon (57 KB),
  30 gravações, 2 execuções.
  - Média de 1,25–1,29 ms, mediana de 1,15–1,18 ms e pior caso de 3,8–4,05 ms.
  - Dentro da meta de 5 ms. Um ticket pego no meio da horda custa no máximo um quadro um pouco
    mais longo.
- **Verificação:**
  - 37 checks;
  - `check_title_t9` falhou uma vez ("sem golpe novo") e passou nas 10 repetições seguintes.
  - Não é desta fatia. O teste abre a run sem `Rng.fixed_seed`, então `Rng.offer` nasce com
    `randomize()` e às vezes as três cartas não trazem golpe novo. É a mesma intermitência
    registrada em `2026-11-29-visual-cenario.md`. A correção seria fixar a seed no próprio
    check.
- **Achado fora desta fatia:** `gacha_roll.gd` sorteia com `randi()` e `randf()` globais, sem
  seed (`CLAUDE.md` 3).
- **Correção dos dois achados:** `gacha_roll.gd` passou a sortear com o stream `Rng.gacha` (novo em `rng.gd`, mesmas chances, shiny 1/100) e `check_title_t9` fixa `Rng.fixed_seed = 1`, que traz golpe novo (passou 20/20).

### T3 — pagamento do fim da run (2026-11-29) ✅

- **Números em `data/balance.json`**, seção `payout`, com `_src` para o web (`CLAUDE.md` 2.3),
  lidos pelo `Balance`:
  - `start_coins` 500;
  - `seconds_per_coin` 5;
  - `coins_per_kill` 0,25;
  - `coins_per_boss` 80;
  - `ticket_after_seconds` 60.
  - `SaveGame.new_save` usa `Balance.start_coins`, e a constante local saiu.
- **Chefes.** `wild_enemy.gd`, ao morrer no grupo `boss`, chama `run.note_boss()`. Contam o chefe
  de marco, o Mewtwo e o lendário da fenda, como `pl.bosses` no web
  (`js/entities/enemy.js:1491`: `e.boss`, sem julgamento nem invasão, que o port não tem).
- **`SaveGame.record_run(seconds, level, kills, bosses)`** segue `applyPayout`:
  - moedas = `floor(tempo/5) + floor(abates·0,25) + chefes·80`, sem multiplicador nem moedas do
    chão (o port não tem nenhum dos dois);
  - `runs`, `totalKills`, `bestTime` (máximo), `bestLevel` (máximo) e `coinsEarned`;
  - `+1` ticket ×1 acima de 60 s;
  - recorde se o tempo passa o `bestTime` antigo;
  - grava uma vez e devolve o resumo.
- **`RunDirector._show_end`** paga uma vez só por run (`_paid`) e passa o resumo ao painel.
- **`run_end_ui.show_result`** ganhou o parâmetro `payout`: "+N moedas (total M)", "+1 ticket por
  passar de 1:00" e "Recorde de tempo!". Captura conferida: 7:11, 1204 abates e 2 chefes dão
  86 + 301 + 160 = 547.
- **Check novo `tools/check_save_t3.gd`:**
  - um chefe de marco real derrotado conta 1;
  - 125 s, 333 abates e 1 chefe dão 188 moedas, mais o ticket e o recorde, no disco e no painel;
  - mostrar o painel de novo não paga de novo;
  - uma run curta não dá recorde nem ticket e não baixa os melhores.
- **`check_save_t2`** troca o `preload` do `gacha_roll` por `load()`. A sessão paralela passou o
  gacha a usar o autoload `Rng`, e um script `-s` não enxerga autoloads ao compilar.
  - Uma falha intermediária do T2 veio das duas sessões rodando o mesmo check, nos mesmos
    arquivos, ao mesmo tempo. Sozinho, passa 3 de 3.
- **Verificação:**
  - 38 de 38 checks passam;
  - nenhum save no `user://` do jogo;
  - `stress_horde` 1000 + fogo, duas vezes: as mesmas 8386 mortes, nível 29 e 3001 nós.
  - O nó a mais em relação ao T1 (3000) é o mesmo nas duas execuções. A causa não foi
    isolada; não vem deste passo, que não cria nós.

### T4 — acampamento (2026-11-29) ✅

- **Painel de recordes** na aba Jogar, logo abaixo da linha do modo, como `js/ui/menu.js:107-110`:
  quatro células com runs, melhor tempo (m:ss), melhor nível e derrotados (com ponto de
  milhar). `camp_menu.set_records()` é chamado por `title_screen._refresh_partner()`, a partir do
  `SaveGame`.
- **Rodapé:** "Moedas: N · Tickets: N · ×10: N" (`camp_menu.set_coins`).
- **Check novo `tools/check_save_t4.gd`:**
  - recordes 7, 8:32, 23 e 12.345;
  - moedas 1.234 no rodapé;
  - só memória.
- **Verificação:**
  - 39 de 39 checks passam;
  - captura da aba Jogar conferida;
  - nenhum arquivo no `user://` do jogo.
- **Medição inválida nesta hora.** `bench_title` deu 17,9–20 ms, contra 1,05 ms no fim da fatia
  do acampamento. Mas o `stress_horde` 1000 + fogo, **sem nenhuma mudança na run**, também
  piorou: de 15,1 para 27,2 ms.
  - A máquina estava mais lenta: na tomada, perfil `balanced` e turbo ligado, como antes, mas com
    o editor do Godot e o navegador abertos.
  - O painel novo são 8 `Label`; não explica 17 ms.
  - Refazer no T5, com a máquina livre.

### T5 — verificação (2026-11-29) ✅, com a medição de quadro pendente

**Medições:**

| Medição | Resultado | Situação |
| --- | --- | --- |
| Gravar o save cheio (969 Pokémon, 57 KB), `tools/bench_save.gd`, 2×30 gravações | média 1,14–1,42 ms, mediana 1,13 ms, pior 1,23 e 8,70 ms (um pico isolado) | ✅ média e mediana dentro de 5 ms; o pico de 8,7 ms apareceu uma vez, com a GPU limitada (abaixo) |
| `bench_title`, parado e trocando abas | 20,4–20,6 e 18,0–18,2 ms | ⚠️ inválida |
| `stress_horde` 1000 + fogo | 32,9 ms (15,1 ms no T3, sem mudança na run) | ⚠️ inválida |

- **Por que inválidas:** durante as medições, a GPU (RTX 3050 Laptop) ficou presa em **P8,
  210 MHz** (máximo 2100) mesmo com 95% de uso. `nvidia-smi` aponta como motivo `0x24`:
  limite de energia por software e desaceleração térmica por software.
- O editor do Godot estava aberto, mas parado (0% de CPU). Na tomada, perfil `balanced`, turbo
  ligado.
- É uma condição da máquina, não do código: a run não mudou entre o T3 (15,1 ms) e agora
  (32,9 ms).
- **Refazer** `bench_title` e `stress_horde` quando a GPU voltar a subir de clock. Para
  conferir: `nvidia-smi --query-gpu=pstate,clocks.gr --format=csv` durante a medição deve mostrar
  P0 ou P2.

**Critérios de aceite:**

| # | Critério | Situação | Como foi conferido |
| --- | --- | --- | --- |
| 1 | Pokémon, parceiro e tickets voltam depois de fechar e abrir | ✅ com ressalva | `check_save_t1` (grava, zera o `RunConfig` e relê do disco) e `check_save_t2` (eventos gravam). **Não testado** fechando e abrindo o jogo de verdade, porque os testes rodam em scripts `-s`, com o disco desligado de propósito |
| 2 | Fim de run soma estatísticas, moedas, ticket de 60 s e recorde; painel mostra | ✅ | `check_save_t3` e captura do painel (547 moedas = 86 + 301 + 160) |
| 3 | Aba Jogar mostra os recordes; rodapé mostra as moedas | ✅ | `check_save_t4` e captura |
| 4 | Chaves desconhecidas preservadas; faltantes completadas | ✅ | `check_save_t1` (`shiny`, `pupg` e `iv` preservados; `pulls` completado; inteiros preservados) |
| 5 | Save corrompido vai para `.bad`; usa o `.bak` ou começa limpo | ✅ | `check_save_t1` |
| 6 | Testes não deixam arquivo no `user://`; checks passam | ✅ | 39 de 39; nenhum `save*.json` nem `settings*.cfg` no `user://` do jogo |
| 7 | Medição registrada, dentro da meta | ⚠️ parcial | gravação dentro da meta; título e estresse pendentes da GPU |

### Remedição com a GPU livre

Depois de reiniciar o notebook (2026-11-29), a GPU saiu da trava. O motivo passou de `0x24`
(limite de energia e temperatura por software) a `0x1` (ociosa). Na tomada, perfil `performance`
(as medições antigas foram em `balanced`), 2 execuções por caso:

| Medição | média | p95 | p99 | nós | draws |
| --- | --- | --- | --- | --- | --- |
| `bench_title`, parado (aba Jogar) | 1,04–1,07 | 1,43–1,55 | 1,59–2,15 | 4633 | 201 |
| `bench_title`, trocando abas | 1,01–1,02 | 1,45 | 1,82–1,86 | 4633 | 114 |
| `stress_horde` 1000 + fogo | 14,63–14,71 | 21,98–22,05 | 26,60–26,70 | 3002 | 1182 |
| `bench_save`, save cheio (969, 57 KB) | 1,13–1,14 | — | pior 1,20–1,35 | — | — |

- O título está igual ao fim da fatia do acampamento (1,05 ms) e dentro da meta (menos de 4 ms de
  média e de 8 ms de p99).
- O estresse ficou em 14,7 ms, contra 15,1 ms no T3 da persistência, e o resultado é igual nas
  duas execuções (8386 mortes, nível 29).
- A gravação ficou dentro da meta de 5 ms.
- Critério 7 passa a ✅.
