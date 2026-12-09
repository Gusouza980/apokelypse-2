# Plano: melhorias que faltam na Tenda do Pokémon (Toxinas, Contágio, Rajada, Golpe inicial)

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono aprovou: "Pode seguir")
- Pedido original (dono): "Vamos agora para as melhorias na tenda do pokemon".

## 1. Resultado visível ao jogador

- A Tenda do Pokémon ganha 5 melhorias: **Toxinas** (`dotdmg`), **Contágio** (`dotcd`), **Rajada** (`shots`), **Golpe inicial** (`start`) e **Segundo golpe inicial** (`start2`).
- Toxinas e Contágio deixam queimadura e veneno mais fortes e mais rápidos.
- Rajada dá +1 projétil por nível (máx. 2).
- Golpe inicial e Segundo golpe inicial abrem um seletor com os ataques que o Pokémon pode usar; a escolha vale por Pokémon e se troca de graça.

## 2. Fora de escopo

- Evento semanal (`WeekEvent`), que no web ignora a escolha: o port não tem esse evento.
- Qualquer outra melhoria do Treinador (fatias à parte).

## 3. Contexto: web (fonte) e port

| Regra | Número real | Arquivo web |
| --- | --- | --- |
| Toxinas | +6% de dano de queimadura e veneno por nível; máx. 8; custo 110 × 1,45^n | `data/upgrades.js` (`dotDmgMul`), `entities/enemy.js` 614–630 |
| Contágio | −5% do intervalo entre tiques por nível (`dotCdMul` = 1 − 0,05·n); máx. 6; 120 × 1,47^n; piso 0,2 s (web: 0,5 s queimadura, 0,6 s veneno × mul) | `upgrades.js`, `enemy.js` |
| Rajada | +1 projétil por nível; máx. 2; 3000 × 2,1^n | `upgrades.js` |
| Golpe inicial | máx. 1, 400; escolhe entre `startChoices` (ataques do tipo, sem potenciador, mais o de série); vale só se a melhoria estiver comprada | `data/starters.js` 63–75, `ui/menu.js` 1271+ |
| Segundo golpe | máx. 1, 400, exige Repertório (`moves`); precisa ser diferente do primeiro; senão sorteia ao acaso | `starters.js`, `game.js` 187–190 |

Port:
- Dano de queimadura: `horde_system.gd:1228` (`burn_stacks × Balance.burn_damage_per_stack`, tique `Balance.burn_tick` 0,55) e `wild_enemy.gd:905`; veneno: `_poison_hit` (`horde_system.gd:1105`), `wild_enemy.gd:_tick_status`, tique `Balance.poison_every` 0,6.
- Projéteis extras: `charmander.gd:372` (`count_add += bonus.shots`).
- Golpe inicial: `charmander.gd:_start_move` e `_add_second_start` (Repertório), `data/starters.json`.
- Níveis: `Upgrades.perks_for` / `Perks`; save por Pokémon em `pupg`.
- Desvio documentado: o port usa o cálculo próprio de queimadura (pilhas × 3, tique 0,55 s), então Toxinas multiplica esse dano em vez da fórmula do web.

## 4. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| M1 | Dados e perks: `port` ganha os 5 ids; `Perks.dot_dmg` (1+0,06n), `dot_cd` (1−0,05n), `shots` (n), `start_pick`/`start2_pick` flags | `check_tent_m1` |
| M2 | Lógica: multiplicadores no tique de queimadura e veneno (massa e nó), com piso de 0,2 s; `count_add += perks.shots`; golpe inicial lido do save (`pstart`/`pstart2` por dex) com validação contra as opções | `check_tent_m2` |
| M3 | Visual (subagente): ícones, textos e seletor de ataque na Tenda (botão na carta de Golpe inicial/Segundo, lista de ataques, "Ao acaso" no segundo) | capturas + `check_tent_ui_m3` |
| M4 | Suíte, estresse, bot, registro | suíte sem falhas |

## 5. Equilíbrio e riscos

- Toxinas ×1,48 e Contágio ×1,43 de ritmo no máximo: afetam só builds de queimadura/veneno; medir no bot (ruído alto).
- Rajada máx. +2 projéteis: soma com a Rajada dos companheiros; conferir tetos de `count`.
- Golpe inicial muda só o 1º golpe; seed e Rng.offer não mudam sem Repertório.
- Laço quente: só uma multiplicação por tique; estresse deve manter o ms.

## 6. Critérios de aceite

1. Toxinas nível 8 multiplica o dano de queimadura e veneno por 1,48 (massa e nó).
2. Contágio nível 6 reduz os intervalos em 30%, nunca abaixo de 0,2 s.
3. Rajada soma +1 por nível aos projéteis dos golpes.
4. Golpe inicial escolhido é o que a run começa; sem a melhoria, vale o de série; escolha inválida volta ao de série.
5. Segundo golpe só vale com Repertório e é diferente do primeiro; "Ao acaso" mantém o sorteio.
6. Tenda mostra as 5 melhorias com ícone, compra e efeito conferidos; seletor funciona e persiste no save.
7. Suíte sem falhas e estresse sem mudança de ms.

## 7. Decisões do dono (já dadas)

- Seguir com as melhorias da Tenda do Pokémon.

## 8. Registro do M3 (visual)

- Ícones 12×12 novos em `ui_icons.gd`: `flask` (Toxinas), `hourglass` (Contágio), `volley` (Rajada; o `shots` já era do Multigolpe), `flag1` (Golpe inicial) e `flag2` (Segundo). O id `start` existe nas duas abas (Treinador: Arranque), então o do Pokémon sai de `POKE_ICON` / `POKE_ACCENT` / `POKE_SHORT` (`upgrade_icon(id, kind)`).
- Fichas compradas de Golpe inicial e Segundo: o efeito vira "Começa com Brasa (de série)" / "2º ataque: ao acaso", o selo vira TROCAR ATAQUE e Enter/clique abre o seletor (grade 3 colunas, rolagem, setas presas na grade, Esc ou clique fora fecha). Ordem: o de série (ou "Ao acaso") primeiro, o resto por nome. Escolher o de série ou "Ao acaso" apaga a escolha do save.
- Segundo sem Repertório: selo "PRECISA DE REPERTÓRIO" (caso `needs`).
- Desvio: o golpe de série saiu de `Charmander._start_move` para `StartPick.base_of` (a Tenda usa o mesmo critério; `_start_move` só chama).
- "Seu bônus" com 22 melhorias: 11 linhas de 11 px; o ícone desce para 10 px e a letra 1 ponto para não se sobrepor.
- Verificação: `tools/check_tent_ui_m3.gd` (TENT_UI_M3_OK); captura `docs/tenda-pokemon-capturas.png` (`tools/capture_tent_m3.gd`: aba rolada, seletor do Golpe inicial e do Segundo).
- **M1–M2 (2026-12-08) — lógica:** `upgrades.json` `port` ganhou os 5 ids; `Perks.dot_dmg` (1+0,06n), `dot_cd` (1−0,05n), `shots`, `start_pick`, `start2_pick`; `Upgrades.run_dot_dmg/run_dot_cd` lidos nos tiques de queimadura e veneno (`horde_system.gd`, `wild_enemy.gd`, piso `Balance.dot_floor` 0,2 s; teto de veneno de chefe depois do bônus); Rajada soma em `count_add`; `start_pick.gd` valida a escolha (`pstart`/`pstart2` por dex no save); `block_reason` devolve "needs" para o Segundo golpe sem Repertório. Check: `tools/check_tent_m2.gd` (TENT_M2_OK).
- **M4 (2026-12-08) — fechamento:** suíte completa (193 checks) sem falhas, save igual. Estresse `ref` com `--fixed-fps 60`, duas execuções: 10,61 e 10,63 ms médio, p99 19,9 ms, 0 erros, mesmas mortes (5852), nível 27 e 1402 nós (antes 11,3 ms; sem custo no laço). Bot (4 espécies): média 927, igual à de antes (ruído alto; o bot não compra nem mede estas melhorias). **Não verificado:** dano real de Toxinas/Contágio em combate longo, controle físico, outras resoluções, run longa com Rajada máxima e golpes escolhidos.
