# Plano: missão "Abra baús com cadeado" no Diário

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono aprovou: "Aprovo")
- Pedido original (dono): "Pode seguir com ela" (a missão `chest` do diário, proposta depois da fatia de altares, fontes e armadilhas).

## 1. Resultado visível ao jogador

- A missão diária **"Abra um baú com cadeado" / "Abra 2 baús com cadeado"** (recompensa: 2 fichas de nível 1 e 200 moedas) passa a poder ser sorteada no Diário e avança a cada baú com cadeado aberto numa run.
- Como o sorteio é o do web (mesma data e conta, mesmas missões), os dias em que o web sorteia a missão do baú agora também a mostram aqui, no lugar de uma missão trocada.

## 2. Fora de escopo

- A missão `item` (objeto equipável): o port não tem objetos.
- Conquistas ligadas a baús (o web não tem nenhuma).
- Contar o baú pequeno: o web só conta o **baú com cadeado** (`bigchest`, `world.js:695`).
- Nenhum visual novo: o texto e a recompensa saem do `missions.json` que já existe e o Diário já mostra qualquer missão.

## 3. Contexto: web e port

| Regra | Número real | Arquivo |
| --- | --- | --- |
| Evento | `G.Progress.event('chest')` ao abrir o baú com cadeado; sem estatística própria, só avança missões | `world/world.js:695`, `systems/progress.js:5, 132–170` |
| Missão | `id: 'chest'`, `ev: 'chest'`, metas `[1, 2]`, prêmio `{ t1: 2, coins: 200 }` | `data/missions.js:27` |

Port: `data/missions.json` já traz a missão (linhas 120–133) mas o campo `port` não lista `chest`, então o sorteio a descarta (`Journal.pick_set`). `Journal.advance(kind, data)` já soma nas missões do mesmo `ev`. O baú com cadeado abre em `chest.gd._open()`.

## 4. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| D1 | `chest` entra em `port` de `data/missions.json`; `Journal.note_chest()` chama `advance("chest", {})`; `chest.gd._open()` chama quando o baú com cadeado abre; `check_journal_t1` deixa de tratar `chest` como sem sistema (sobra só `item`) e passa a conferir o sorteio inteiro do web nas semeadas que sorteiam o baú | `check_journal_t1`, novo `check_journal_chest` |
| D2 | Fechamento: filtro `tools/run_checks.sh journal chests` e, no fim, a suíte inteira | suíte sem falhas |

## 5. Equilíbrio e riscos

- **Muda o sorteio de quem já tem missões salvas?** Não: as missões do dia já sorteadas ficam no save. Só os dias novos podem trazer a missão do baú.
- **Alcance:** o mapa tem 2 baús com cadeado (13 no total só com Cazatesoros no máximo, mas o cadeado fica em 2), e a meta máxima é 2: dá para cumprir numa run, perto do que o web espera.
- Sem custo em laço quente: um evento por baú aberto.

## 6. Critérios de aceite

1. A missão `chest` aparece no sorteio exatamente como no web (`check_journal_t1`: iguais para todas as semeadas, só `item` fica de fora).
2. Abrir um baú com cadeado numa run soma 1 à missão `chest` ativa; abrir o baú pequeno não soma.
3. Meta 1 ou 2 conclui a missão, mostra o aviso "Missão concluída" e o prêmio pode ser recolhido no Diário.
4. Suíte inteira sem falhas.

## 7. Decisões do dono (já dadas)

- Seguir com a missão `chest` do diário.

## Registro

- **D1–D2 (2026-12-08):** `chest` entrou em `port` de `data/missions.json`; `Journal.note_chest()` chama `advance("chest", {})`; `chest.gd._open()` chama só para o baú com cadeado (o pequeno não conta, abrir duas vezes não repete). `check_journal_t1` agora só trata `item` como sem sistema (os sorteios com `chest` batem com o web). Novo `tools/check_journal_chest.gd` (JOURNAL_CHEST_OK). Suíte completa: 202 checks, 0 falhas, save igual. Sem estresse (não mexe em sistema de massa). **Não verificado:** a missão numa run jogada à mão.
