# Plano: Progresso — Melhorias

- Data: 2026-11-29
- Pedido original (dono): "Próxima fatia". Entre as opções, o dono escolheu
  **Progresso: Melhorias**: gastar as moedas, que agora são salvas, em bônus permanentes.

## Resultado visível ao jogador

- A tenda de pesquisa do acampamento abre: a aba **Progresso** deixa de dizer "Em breve".
- O painel tem duas abas internas:
  - **Pokémon:** melhorias do parceiro atual, que valem para a linha evolutiva dele (Charmander,
    Charmeleon e Charizard dividem).
  - **Treinador:** melhorias que valem em todas as runs, com qualquer parceiro.
- Cada linha mostra nome, efeito por nível, nível atual/máximo e o preço do próximo nível.
  Enter, A ou clique compra, se houver moedas. Sem moedas, a linha avisa quanto falta.
- Na aba Pokémon, um contador de pontos mostra os níveis gastos contra o teto: 60, que sobe para
  70/85/100 ao vencer o Fácil/Normal/Difícil com aquela linha.
- Na run, os bônus valem desde o primeiro segundo:
  - mais vida, dano, velocidade, recarga menor, defesa, regeneração, experiência e área;
  - mais moedas e mais tickets no fim;
  - ímã maior para orbes e tickets;
  - moedas de partida.
- A tenda ganha a aba aberta (sem a corda e sem a placa "Em breve").

## Fora de escopo

- **Melhorias que dependem de sistemas que o port ainda não tem:**
  - do Pokémon: movimentos iniciais (`moves`, `start`, `start2`), espaços (`slotsDmg`,
    `slotsBuf`, `slotsStat`), crítico, veneno e contágio (`dotdmg`, `dotcd`), infestação,
    multigolpe, alcance corpo a corpo e projéteis (`shots`);
  - do treinador: shiny, baús, cartas extras e duplas, troca e veto de cartas, mapa, olho de
    águia, ajudantes, gacha melhor, lendários, mega, raridade, bolsas, Poképuntos e itens.
  - Ficam nos dados (o formato do web é mantido), mas não aparecem no painel até o sistema
    existir.
- Redistribuir com reembolso de 50% (`refundForLevel`, `respecRefund`) e Poképuntos.
- Maestria e Pesquisa, os outros itens do pilar Progresso.
- Arte nova da tenda aberta além de tirar a corda e a placa.

Regras: `CLAUDE.md` 2.2 (números do web, anotados abaixo), 2.3 (`data/*.json` no formato do web)
e 1.4 (os bônus entram uma vez ao começar a run, nunca consultados como `Dictionary` por quadro).

## 1. Como o web faz (fonte)

**Melhorias do Pokémon** (`js/data/upgrades.js`; save `pupg[dex]`). Custo do nível `lvl`:
`round(base · grow^lvl / 10) · 10`.

| id | nome (web) | efeito por nível | máx | base | grow | no jogador (`js/entities/player.js`) |
| --- | --- | --- | --- | --- | --- | --- |
| hp | Vitalidad | +8 vida | 10 | 70 | 1,40 | `maxHp = st.hp + perks.hp` (:71) |
| atk | Fuerza | +4% dano | 10 | 100 | 1,43 | `atkMul` (:27) |
| spd | Zancada | +3% velocidade | 8 | 80 | 1,45 | `spdMul` (:28) |
| cd | Reflejos | −3% recarga | 8 | 110 | 1,47 | `cdMul` (:29) |
| def | Coraza | +2% defesa | 8 | 100 | 1,45 | `dmgReduce` (:30) |
| regen | Síntesis | +0,2 vida/s | 5 | 140 | 1,55 | `regenFlat` (:31) |
| xp | Sabiduría | +5% experiência | 8 | 120 | 1,47 | `xpMul` (:34) |
| area | Amplitud | +5% área de ataque | 8 | 110 | 1,45 | `radiusMul` (:43) |

- **Teto de pontos** (`capOf`): soma dos níveis de um Pokémon ≤ 60. Passa a 70/85/100 se aquela
  linha (`rootDex`) já venceu Fácil/Normal/Difícil. As vitórias ficam em `save.pdiff[raiz]`
  (`recordWin`).
- **Dono das melhorias** (`game.js:121`): `G.DB.upgradesOf(mon.dex)`, por raiz da linha
  evolutiva.

**Melhorias do treinador** (`js/data/trainer.js`; save `tupg`), mesma fórmula de custo:

| id | nome (web) | efeito por nível | máx | base | grow | onde vale |
| --- | --- | --- | --- | --- | --- | --- |
| coins | Fortuna | +8% moedas | 8 | 1600 | 1,85 | `coinMul` no pagamento (`game.js` `applyPayout`, `snap.coinMul`) |
| ticket | Suerte de tickets | +25% tickets em combate | 5 | 1750 | 1,80 | `ticketMul` na chance de ticket (`pickup.js:94`) |
| magnet | Imán | +12% coleta de orbes e objetos | 6 | 1500 | 1,80 | `magnetMul` |
| tmag | Imán de tickets | +40% coleta de tickets | 5 | 1500 | 1,80 | `ticketMagnet` (`pickup.js:148`) |
| start | Arranque | +40 moedas ao começar | 5 | 1500 | 1,85 | `pl.coins += startCoins` (`game.js:222`): entra no pagamento |

## 2. Decisões técnicas

- **Dados.** `data/upgrades.json` e `data/trainer.json` copiam as listas do web inteiras (mesmos
  campos: `id`, `name`, `unit`, `max`, `base`, `grow`), com os nomes em português.
  - Um campo `port` lista os ids que o port já honra. O painel mostra só esses.
- **Carga.** Um autoload `Upgrades` (`scripts/upgrades.gd`):
  - lê os dois arquivos uma vez;
  - expõe `cost(kind, id, level)`, `buy(kind, id)` e `perks_for(dex)`;
  - `perks_for` devolve um objeto tipado com os bônus, montado **uma vez** ao começar a run.
- **Save.**
  - `pupg[raiz]` e `tupg` com as chaves do web, gravados pelo `SaveGame`.
  - `pdiff[raiz]` (a vitória mais difícil) entra no `record_run` quando a run termina em vitória.
  - Fácil = 0, Normal = 1, Difícil = 2.
- **Raiz da linha.** `data/evo.json` já tem `root` por dex (usado em `gacha_roll._banner`).
- **Aplicação na run.**
  - `charmander.gd` recebe os bônus ao montar a espécie e ao recalcular os stats depois de
    cartas e evolução.
  - Ordem igual à do web: base da espécie e melhorias primeiro, depois as cartas de nível por
    cima.
  - Moedas, tickets e ímã entram nos pontos já existentes: `record_run`, a chance de ticket do
    loot (`Balance.ticket_chance`) e a coleta (`magnet`).
- **UI.** A aba Progresso do `camp_menu` vira uma lista rolável, com foco por teclado e controle
  e as duas abas internas. A tenda troca a textura fechada pela aberta (`paint_camp.gd`) e perde
  a placa.

## 3. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 ✅ | Dados e autoload | `data/upgrades.json`, `data/trainer.json`, `scripts/upgrades.gd`, custo e compra com moedas, teto de pontos, save `pupg`/`tupg`/`pdiff` |
| T2 ✅ | Bônus na run | os 8 do Pokémon no `charmander.gd`; moedas, tickets e ímã do treinador; vitória grava `pdiff` |
| T3 ✅ | Tenda de pesquisa | painel Progresso com abas Pokémon e Treinador, compra por teclado, controle e mouse; tenda aberta |
| T4 ✅ | Verificação | checks (custo, teto, compra, save, bônus aplicados, números do web), medição, capturas |

## 4. Medição

- Os bônus entram uma vez por run, nada por quadro. Rodar `stress_horde` (1000 + fogo) antes e
  depois para confirmar que nada mudou no laço quente, **com a GPU fora do limite de energia**
  (ver `2026-11-29-persistencia.md`, T5).
- `bench_title` com a aba Progresso aberta: a lista não pode pesar no quadro (meta da tela inicial:
  menos de 4 ms de média).

## 5. Critérios de aceite

1. A aba Progresso abre a tenda com as abas Pokémon e Treinador. Os 8 + 5 itens mostram nome,
   efeito, nível e preço, com a fórmula do web.
2. Comprar desconta as moedas e sobe o nível. Sem moedas, ou no máximo, ou no teto de pontos, não
   compra e diz por quê. Tudo grava em disco.
3. As melhorias do Pokémon são da linha evolutiva: o Charmeleon vê as do Charmander.
4. Na run, cada bônus vale com o número do web. Os checks conferem: vida, dano, velocidade,
   recarga, defesa, regeneração, experiência, área, moedas, tickets e ímã.
5. Vencer um modo grava `pdiff` e sobe o teto da linha.
6. Teclado, controle e mouse compram. O foco volta para a linha depois de comprar.
7. Os checks passam, e a medição está registrada.

## 6. Perguntas abertas para o dono

- **Q1 — Escopo do treinador:** só as 5 que o port já sabe honrar (moedas, tickets, ímã, ímã de
  tickets e moedas de partida), como o plano propõe? Ou deixar o treinador para depois e fazer só
  as melhorias do Pokémon?
- **Q2 — Moedas de partida (`start`):** no web elas entram como moedas pegas durante a run e
  somam no fim. O plano as soma no pagamento do fim, mesmo se a run for curta. Combina?

## 7. Registro

O dono aprovou o plano sem responder às perguntas. Seguem os padrões propostos: Q1 com as 5 do
treinador e Q2 com as moedas de partida somadas no pagamento.

### T1 — dados e autoload (2026-11-29) ✅

- **`data/upgrades.json` e `data/trainer.json`** trazem as listas inteiras do web (22 + 27 itens),
  com os mesmos campos e nomes em português. Foram gerados por script e conferidos item a item
  contra `js/data/upgrades.js` e `js/data/trainer.js`: os 49 `id`, `max`, `base` e `grow` batem.
  - `port` lista os 8 + 5 ids que o port honra.
  - `cap` traz o teto de pontos (60/70/85/100), com `_src`.
- **Autoload `Upgrades`** (`scripts/upgrades.gd`), registrado depois do `SaveGame`.
  - Lê os dois arquivos e as raízes de `data/evo.json` uma vez, no `_init`.
  - `cost` é `round(base · grow^lvl / 10) · 10`.
  - `level` recorta ao máximo, como `L()` do web.
  - `spent` soma todos os itens da lista; `cap_of` e `beaten_of` vêm do `pdiff`.
  - `block_reason` devolve `max`, `cap` ou `coins`.
  - `buy` desconta, sobe e grava.
  - `record_win` grava a dificuldade mais alta da linha (`recordWin`) e diz se o teto subiu.
- **`SaveGame`.**
  - `new_save` ganhou `pupg`, `tupg` e `pdiff` (chaves do web); `migrate` completa saves antigos.
  - `spend_coins` desconta sem gravar: quem compra grava depois de anotar o nível.
- **Check novo `tools/check_upgrades_t1.gd`:**
  - 7 custos conferidos à mão com a fórmula;
  - 8 + 5 ids;
  - raízes: Charizard → Charmander, Pikachu → Pichu (172), como no web;
  - compra no Charmeleon vale para a linha e grava;
  - bloqueios `coins`, `max` e `cap` (60);
  - Fácil sobe para 70, a vitória repetida não sobe, Difícil vai a 100;
  - compra do treinador;
  - nível editado acima do máximo é recortado.
- **Verificação:** 40 de 40 checks passam; nenhum arquivo no `user://` do jogo.

### T2 — bônus na run (2026-11-29) ✅

- **`Upgrades.perks_for(dex)`** devolve um `Perks` tipado (`RefCounted`) com os 8 bônus do Pokémon
  e os 5 do treinador, com os números de `upgrades.js` e `trainer.js` (`perks`).
  - `begin_run(dex)` também guarda `run_ticket_mul`, o único valor lido fora do jogador (no loot).
- **Jogador (`charmander.gd`).**
  - `_apply_species` monta os bônus uma vez e chama `rebuild_stats`.
  - `rebuild_stats` parte das melhorias e empilha as cartas por cima (`player.js:27-43`).
  - Vida = `base_hp` (da espécie) + melhorias + 20 por carta de vida. Ímã = 78 × Ímã. Novo
    `ticket_magnet`.
- **Correção de um bug antigo.** `rebuild_stats` recalculava a vida a partir da constante do
  Charmander (`MAX_HP` 88), e não da espécie.
  - Com outro parceiro ou depois de evoluir, uma carta de troca derrubava a vida máxima.
  - Agora usa `base_hp`, que a evolução (`run_director._apply_evo_job`) atualiza antes de
    recalcular.
  - Para o Charmander sem melhorias o número é o mesmo: os checks antigos seguem iguais
    (`check_t4` 108, `check_t15` 96).
- **Treinador.**
  - "Sorte de tickets" multiplica `Balance.ticket_chance` em `wild_enemy.drop_ticket_roll`, que
    a horda também usa.
  - "Ímã de tickets" multiplica o ímã dos tickets em `pickups.gd`.
  - "Arranque" entra como parcela do pagamento, e "Fortuna" multiplica o total arredondado em
    `SaveGame.record_run`, como `applyPayout`.
- **Vitória.** `RunDirector._show_end` chama `Upgrades.record_win(dex, modo)` antes de pagar. O
  painel mostra "Teto de melhorias da linha: N pontos" quando o teto sobe.
- **Check novo `tools/check_upgrades_t2.gd`:**
  - os 11 valores do jogador e a chance de ticket conferidos com o web (vida 112, dano 1,20,
    velocidade 1,12, recarga 0,94, defesa 0,06, regeneração 0,4, experiência 1,20, área 1,30,
    ímã 78 × 1,36, ímã de tickets 1,8, tickets × 2);
  - cartas por cima (dano × 1,10, +20 de vida);
  - evolução para Charmeleon (96 + 24 + 20 = 140);
  - pagamento (25 + 83 + 80 + 120) × 1,16 = 357;
  - vitória no Fácil grava `pdiff` 0, o teto vai a 70 e o painel mostra.
- **Verificação:**
  - 41 de 41 checks passam.
  - `stress_horde` 1000 + fogo, duas vezes, sem melhorias: as mesmas 8386 mortes e nível 29 de
    antes, então os bônus zerados não mudam a run.
  - Nós: 3002, um a mais pelo autoload `Upgrades`.
  - Tempos sem valor: a GPU segue presa em P8, 210 MHz.

### T3 — tenda de pesquisa (2026-11-29) ✅

- **Painel Progresso** (`camp_menu._build_progress`):
  - abas internas Pokémon e Treinador;
  - linha de saldo: "Charmander · 5 / 60 pontos", só na aba Pokémon, e as moedas;
  - lista rolável com `follow_focus`;
  - aviso embaixo.
  - Cada linha é um `Button` com nome, efeito, "Nv. N/M" e preço: dourado se dá para comprar,
    vermelho se não, "Máximo" no topo.
  - As linhas são criadas uma vez e só trocam de texto (`set_upgrades`), então o foco de quem
    comprou não se perde.
- **Compra.** `title_screen.buy_upgrade(kind, id)` usa o parceiro atual.
  - Quando não compra, o aviso diz por quê: "Faltam N moedas.", "Esta melhoria já está no
    máximo." ou "A linha usou os 60 pontos do teto. Vença o Fácil com esta linha para subir o
    teto."
  - `_refresh_partner` repinta tudo: moedas, recordes e melhorias. Trocar de parceiro mostra a
    linha dele.
- **Foco.** Abrir o Progresso foca a primeira linha. Depois de comprar, o foco fica na linha.
  - A rolagem é zerada dois quadros depois. Quando o painel acaba de aparecer, a rolagem tem
    altura 0, e "deixar a linha visível" rolava uma linha inteira para fora: medido 58 px antes
    da correção e 0 depois.
- **Cenário.**
  - `paint_camp.gd` pinta `tent_research_open.png`: abas da lona enroladas, interior escuro, mesa
    com livro e frascos, lampião aceso.
  - A placa "Em breve" do Progresso saiu.
  - Uma `PointLight2D` quente no lampião, sem sombra, como o brilho do gacha.
  - `check_camp_t6` passou a esperar 2 placas (Mercado e Diário).
- **Check novo `tools/check_upgrades_t3.gd`:**
  - foco inicial em Vitalidade e contador "0 / 60";
  - compra pelo `pressed` da linha: 430 moedas, "Nv. 1/10", "100 moedas", saldo;
  - o foco fica na linha;
  - avisos de moedas e de teto;
  - aba Treinador e compra nela;
  - troca para Bulbasaur mostra "0 / 60" da outra linha;
  - tenda aberta no cenário.
- **Verificação:**
  - 42 de 42 checks passam;
  - capturas do painel e da tenda conferidas;
  - nenhum arquivo no `user://` do jogo.
  - `bench_title --tabs` deu 19,2 ms, **sem valor**: a GPU segue em P8, 210 MHz
    (`0x24`, limite de energia e temperatura por software).
  - Nós: 4633, contra 4553 no T4 da persistência (+80 das linhas e rótulos do painel). Draws:
    114, como antes.

### T4 — verificação (2026-11-29) ✅, com a medição de quadro pendente

**Medições:**

| Medição | Resultado | Situação |
| --- | --- | --- |
| `stress_horde` 1000 + fogo, sem melhorias | 8386 mortes, nível 29, 3002 nós, iguais aos da persistência | ✅ a run sem melhorias é idêntica; os bônus só entram no começo |
| Tempos do `stress_horde` (27,4 ms) e do `bench_title` (19,2 ms) | GPU em P8, 210 MHz, com 67% de uso, mesmo no perfil `performance` | ⚠️ inválidos, como na persistência (T5) |

- A trava (`0x24`, limite de energia e temperatura por software) não muda com o perfil de
  energia. Provavelmente precisa reiniciar o driver ou o notebook.
- Refazer os dois tempos quando `nvidia-smi` mostrar P0 ou P2 durante a medição.

**Critérios de aceite:**

| # | Critério | Situação | Como foi conferido |
| --- | --- | --- | --- |
| 1 | Aba Progresso com Pokémon e Treinador; 8 + 5 itens com nome, efeito, nível e preço do web | ✅ | `check_upgrades_t1` (custos e ids), `check_upgrades_t3`, captura |
| 2 | Comprar desconta e sobe; bloqueios dizem por quê; grava | ✅ | `check_upgrades_t1` (disco), `check_upgrades_t3` (avisos) |
| 3 | Melhorias da linha evolutiva | ✅ | `check_upgrades_t1` (compra no Charmeleon vale no Charmander), `check_upgrades_t2` (evolução mantém) |
| 4 | Cada bônus com o número do web na run | ✅ | `check_upgrades_t2`: 11 valores do jogador, chance de ticket e pagamento |
| 5 | Vitória grava `pdiff` e sobe o teto | ✅ | `check_upgrades_t1`, `check_upgrades_t2` (o painel do fim mostra o teto novo) |
| 6 | Teclado, controle e mouse; foco fica na linha | ✅ com ressalva | `check_upgrades_t3` (foco inicial, compra pelo `pressed`, foco mantido). **Controle físico não testado**, como na fatia do acampamento |
| 7 | Checks passam; medição registrada | ⚠️ parcial | 42 de 42; os tempos esperam a GPU |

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
- Critério 7 passa a ✅. A aba Progresso aberta não pesa no quadro: as linhas só existem como nós, sem custo por quadro.
