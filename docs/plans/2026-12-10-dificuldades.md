# Dificuldades: Fácil, Normal e Difícil com diferença clara

## Pedido original

O dono jogou os primeiros mapas nas 3 dificuldades e quase não sentiu diferença. Objetivo: diferença clara entre
elas; a Difícil deve ser realmente desafiadora, mas dar mais recompensas. A Fácil pode ficar como está hoje (serve de
base), mas deve dar MENOS recompensas: menos tickets e moedas, e NÃO deve dar as recompensas da fase (MT etc.). Na tela
de seleção de fase deve ficar claro tudo o que a dificuldade muda (buffs, debuffs, prêmios).

## Resultado visível ao jogador

- No painel do local (mapa regional), ao escolher Fácil, Normal ou Difícil, aparece um resumo do que a dificuldade
  muda: o que o jogador ganha ou perde, como ficam os selvagens e os chefes, e os prêmios (moedas, tickets, ticket ×10 e
  se a 1ª vitória dá ou não o prêmio do local).
- Fácil: jogo igual ao de hoje; menos moedas e tickets; vencer não entrega o prêmio do local (MT, moedas, tickets ×10),
  que continua disponível para a 1ª vitória no Normal ou no Difícil. A vitória ainda conta (abre os próximos locais e
  dá a insígnia).
- Normal: selvagens com mais vida, mais dano e mais numerosos; prêmios cheios.
- Difícil: selvagens bem mais fortes, mais rápidos e numerosos, chefes e líderes muito mais duros; +60% de tickets,
  +50% de moedas, 2 tickets por sobreviver e um ticket ×10 por vitória.
- No fim de run, a linha do prêmio do local avisa quando a vitória no Fácil não entregou o prêmio, e mostra o ticket
  ×10 do Difícil.

## Fora de escopo

- Endless, Hyper/Ultra e affixes do web (tiers.js HEAT).
- Mudar a insígnia, o teto de melhorias por dificuldade (`data/upgrades.json` cap) ou o baú do TCG por dificuldade
  (`data/tcg_config.json` victory_chest, que já varia).
- Rebalancear golpes do jogador.

## Contexto (antes desta fatia)

Port (o que existia, espalhado em scripts):

| Onde | Fácil | Normal | Difícil |
|---|---|---|---|
| `run_config.gd` spd/atk/xp do jogador | 1,20 / 1,15 / 1,25 | 1 | 1 |
| `balance.json` horde.easy_speed_mul (velocidade dos selvagens) | 0,85 | 1 | 1 |
| `enemies.json` easy_ramp (vida/dano nascem × 0,5/0,25 e sobem até 1 em 600 s) | sim | não | não |
| `enemies.json` roles support_mul_easy / support_extra_hard | ×0,6 apoios | — | +1 papel de apoio |
| `horde_system.gd` _fan_cap (leque de tiros) | sempre 1 | 1→2→espécie | idem |
| `run_config.gd` chefes vida/dano/vel./recarga | 0,75 / 0,80 / 0,88 / 1,20 | 1 | 1,45 / 1,15 / 1,08 / 0,88 |
| `tcg_config.json` baú de vitória | menor | médio | maior |
| Moedas, tickets, prêmio do local | iguais nas três | | |

Ou seja, a horda do Normal e do Difícil era idêntica; só os chefes mudavam. As recompensas (moedas, tickets, prêmio da
1ª vitória) não dependiam da dificuldade.

Jogo web (`/home/gustavo/Work/personal/apokelypse`):

- `js/data/tiers.js` LIST: Fácil spdMul 1,20, atkMul 1,15, xpMul 1,25, **ticketMul 0,70**; Normal tudo 1;
  Difícil **ticketMul 1,60** ("+60% tickets e um ticket ×10"), supportExtra 1, chefe final na pior forma.
- `js/data/tiers.js` enemySpdMul: 0,85 no Fácil; supportMul 0,6 no Fácil.
- `js/systems/spawner.js:21` CAP_BY_DIFF {0: 64, 1: 96, 2: 128} (teto de vivos).
- `js/entities/pickup.js:94` a chance de ticket por abate é × ticketMul; `pickup.js:88` o ticket ×10 de chefe também.
- `js/game.js:470` coinMul × goldMul (só o Endless mexe nas moedas no web).

## Decisões (números em `data/difficulty.json`)

Tudo que a dificuldade muda passa a morar em `data/difficulty.json`, lido uma vez por `scripts/difficulty.gd`
(class `Difficulty`) e exposto por `RunConfig` (que guarda o bloco do modo atual quando `mode` muda). Os números que
estavam em `run_config.gd`, `balance.json` (easy_speed_mul) e `enemies.json` (easy_ramp, support_mul_easy,
support_extra_hard) foram movidos para lá.

| Campo | Fácil | Normal | Difícil | Origem |
|---|---|---|---|---|
| player.spd / atk / xp | 1,20 / 1,15 / 1,25 | 1 | 1 | tiers.js (igual) |
| wild.hp | 1 | **1,25** | **1,70** | desvio do port |
| wild.dmg | 1 | **1,20** | **1,50** | desvio do port |
| wild.spd | 0,85 | 1 | **1,10** | tiers.js (Fácil); Difícil é desvio |
| wild.spawn (goteio e marés) | 1 | **1,15** | **1,35** | desvio do port |
| wild.alive_cap | 96 | **110** | **128** | spawner.js CAP_BY_DIFF (Difícil); Normal é desvio |
| wild.ramp hp/dmg/secs | 0,5 / 0,25 / 600 | — | — | igual ao de hoje |
| wild.fan_one (1 tiro só) | sim | não | não | igual |
| wild.support_mul / support_extra | 0,6 / 0 | 1 / 0 | 1 / 1 | igual |
| boss.hp / dmg / spd / cd | 0,75 / 0,80 / 0,88 / 1,20 | 1 | **1,80 / 1,40 / 1,10 / 0,82** | Difícil é desvio (era 1,45 / 1,15 / 1,08 / 0,88) |
| reward.coins | **0,6** | 1 | **1,5** | desvio |
| reward.tickets (chance por abate) | **0,5** | 1 | **1,6** | tiers.js ticketMul (Fácil 0,7 → 0,5 a pedido) |
| reward.run_tickets (por sobreviver 60 s) | **0** | 1 | **2** | desvio |
| reward.win_ticket10 (por vitória) | 0 | 0 | **1** | tiers.js blurb do Difícil |
| reward.site_gift (prêmio da 1ª vitória do local) | **não** | sim | sim | pedido do dono |

- Os multiplicadores `wild.hp/dmg` entram em `RunCast.hp_mul/dmg_mul/scale_dmg` junto com a ameaça do local, então
  valem para a horda, as marés e os brilhantes. `boss.*` vale para chefes de marco, o final e o líder do ginásio
  (`gym_battle.gd` já usa `RunConfig.boss_*`).
- No Fácil a vitória ainda grava o local, abre os próximos e dá a insígnia (progressão); só o `first_reward` fica
  guardado (o `gift` do registro não é marcado), e a 1ª vitória no Normal ou Difícil o entrega.
- `regions.json` power.mode_mul (termômetro de poder, só informativo) acompanha: Fácil 0,85, Normal 1,15, Difícil 1,6.
- Moedas: o multiplicador entra em `SaveGame.record_run` como argumento (como o dos companheiros), aplicado ao total.
- A cena de estresse roda com o modo padrão (Fácil), que não mudou: nenhum sistema de massa ficou mais caro no Fácil.
  No Difícil o teto de vivos sobe de 96 para 128, muito abaixo da meta de ~1000 inimigos.

## Passos

1. `data/difficulty.json` + `scripts/difficulty.gd` (carrega uma vez, blocos tipados por modo).
2. `RunConfig`: setter de `mode` guarda o bloco; funções passam a ler dele; novas: `wild_hp_mul`, `wild_dmg_mul`,
   `spawn_mul`, `alive_cap`, `fan_one`, `ticket_mul`, `coin_mul`, `run_tickets`, `win_ticket10`, `site_gift`.
3. Aplicação: `RunCast._read_mode` (rampa, apoios, vida/dano), `HordeSystem._fan_cap`, `EasyPhase` (ritmo e teto),
   `WildEnemy` (chance de ticket), `RunDirector` (moedas, tickets por sobreviver, ticket ×10), `Regions.record_win`
   (prêmio do local).
4. UI: resumo por dificuldade no painel do mapa regional (`region_map_ui.gd`, texto gerado de `Difficulty`) e aviso no
   fim de run (subagente Opus para o visual).
5. Check `tools/check_difficulty.gd`; ajustar os checks antigos que esperavam a MT na vitória do Fácil.
6. Bot (`tools/sim_run.gd`, seeds 1 e 2, 900 s, Charmander) antes e depois nos três modos.

## Critérios de aceite

- [x] Nenhum número de dificuldade em script: `run_config.gd` sem 1,20/1,45 etc.; `difficulty.json` tem tudo.
- [x] Fácil joga igual a antes (bot no Fácil com o mesmo resultado de antes, mesma seed).
- [~] Normal e Difícil com horda diferente: os números diferem (check_difficulty), mas o bot não separa os dois no tempo de vida (ver Medições). Falta o dono sentir jogando.
- [x] Vitória no Fácil não entrega MT/moedas/ticket ×10 do local; a 1ª no Normal ou Difícil entrega.
- [x] Moedas × 0,6 / 1 / 1,5; ticket por sobreviver 0 / 1 / 2; ticket ×10 por vitória no Difícil.
- [x] Painel do mapa mostra, por dificuldade, buffs/debuffs, prêmios e se dá o prêmio do local.
- [x] `tools/check_difficulty.gd` passa; checks da área (regions, gym, cerulean, run_cast, save, ally_coins, title,
  badges, upgrades) passam; suíte completa no fim.

## Execução

- UI (subagente Opus): no painel do mapa, os detalhes do local ficaram numa rolagem (o painel já estourava no Ginásio de
  Saffron antes da fatia), e embaixo dos botões de modo há "Efeitos" (Você, Selvagens, Chefes e líderes, em verde/vermelho)
  e "Prêmios". No Fácil, a linha da 1ª vitória diz "(só no Normal ou Difícil)". No fim de run aparecem os selos "+N ticket ×10
  do Difícil" e "Prêmio do local guardado: vença no Normal ou Difícil", e o ticket por sobreviver mostra a quantidade.
- Checks ajustados de propósito: os que esperavam o prêmio do local na vitória do Fácil (gym_k3/k5*, cerulean_cave,
  viridian_k2, site_k6), os números antigos do chefe do Difícil (title_t2/t3), o termômetro (regions_k0, regions_map_k1:
  jogador novo no Difícil da Floresta agora é "Arriscado"), run_cast_t1 (× vida/dano do Normal), save_t3 (roda no Normal),
  horde/tide_t5 (teto de vivos saiu do balance.json).
- Suíte completa: 300 checks, 0 falhas.

## Medições

Bot (`tools/sim_run.gd --fixed-fps 60 --secs=900 --dex=4`, Charmander sem melhorias, sempre a 1ª carta). Tempo até
morrer (s):

| Modo | Antes (seeds 1, 2) | Depois (seeds 1, 2) | Depois (seeds 3–6) |
|---|---|---|---|
| Fácil | 234, 126 | 234, 126 (idêntico) | — |
| Normal | 173, 109 | 105, 92 | 96, 108, 101, 188 |
| Difícil | 157, 101 | 117, 88 | 85, 106, 115, 89 |

A tempo fixo (`--secs=80`, seeds 1–4, ninguém morre), abates: Fácil 57–59, Normal 59–62, Difícil 62–94 (o Difícil
solta mais selvagens, então o bot mata e sobe de nível mais).

Leitura: o Fácil ficou exatamente igual (critério cumprido). O Normal ficou bem mais duro que antes (~100 s contra
~140 s). Já entre Normal e Difícil o bot quase não separa: ele morre num pico de dano entre 60 e 110 s com vida cheia
antes, e a horda maior do Difícil também lhe dá mais XP. Como já registrado (bot não mede bem o equilíbrio), a
diferença real precisa ser sentida jogando; os números estão todos em `data/difficulty.json` para ajuste fino.

Estresse: não medido. O modo padrão da cena de estresse é o Fácil, que não mudou; o teto de vivos do Difícil (128) fica
muito abaixo da meta da seção 1.6.
