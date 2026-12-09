# Plano: cartas de nível do Treinador (oferta extra, escolha dupla, troca e veto)

- Data: 2026-12-08
- Estado: **concluído (2026-12-08)** (dono aprovou: "Perfeito. Pode seguir"; decisão: deixar a Sorte de raridade de fora).
- Pedido original (dono): depois da conferência do que falta portar, seguir com as cartas de nível do Treinador.

## 1. Resultado visível ao jogador

- Na Tenda do Treinador aparecem 4 melhorias novas: **Oferta extra** (`cards4`), **Escolha dupla** (`double`), **Troca de cartas** (`reroll`) e **Veto** (`ban`).
- Ao subir de nível, o jogador tem **1 troca grátis por run** (mais as da Tenda e as fichas de chefe) e, se tiver Veto, o botão de vetar.
- Há chance de **4 cartas** (Oferta extra) e de **escolher duas cartas** seguidas (Escolha dupla, e o trait `double` dos companheiros).
- Chefes e lendários soltam **fichas de troca (verde) e de veto (vermelha)**.

## 2. Fora de escopo

- **Sorte de raridade** (`luck`) e a raridade das cartas (Comum a Lendário, ×1,0 a ×1,4): o port não tem raridade nas cartas de nível; vira fatia própria (decisão do dono).
- "Pular melhoria" com vitaminas: no port o botão segue só no debug; o sistema de vitaminas do web não entra.
- Cooperativo e o "Emblema do Sorteio" (`traitTokens`): fora (não há Emblemas no port).

## 3. Contexto: web (fonte) e port

Web (`/home/gustavo/Work/personal/apokelypse/js`):

| Regra | Número real | Arquivo |
| --- | --- | --- |
| 4 cartas | chance `cards4` = nível × 0,14 (máx. 5 níveis, 70%); senão 3 | `data/trainer.js` (`perks`, `cardCount`) |
| Escolha dupla | chance = nível × 0,08 (máx. 5, 40%) + trait `double` do companheiro; sorteada a cada oferta; só com 2+ cartas e fora da 2ª escolha | `trainer.js`, `ui/run-ui.js` (`rollDouble`), `data/ally-traits.js:259` |
| 2ª escolha | ao escolher a 1ª carta aplica-se na hora e sai uma **nova oferta** (de `cardCount`) | `run-ui.js` `pick` |
| Trocas | `1 + nível da Tenda + fichas − usadas`; refaz as cartas, sorteia a escolha dupla de novo | `run-ui.js` `rerollsLeft`, `reroll` |
| Vetos | `nível da Tenda + fichas − usados` (sem veto grátis); veta uma carta, tira ela da oferta e o golpe/potenciador vetado não volta na run | `run-ui.js` `bansLeft`, `banCard`; `levelup.js` (`banned`) |
| Fichas de chefe | 1/6 por chefe, 1/4 por lendário; metade troca, metade veto; atraídas pelo ímã de tickets | `entities/pickup.js:90` |
| Custos | `cards4` 2250×1,85^n; `double` 2500×1,9^n; `reroll` 2000×2^n; `ban` 2200×1,95^n | `data/trainer.js` |

Port: `scripts/level_offer.gd` monta as cartas (sempre 3, `Rng.offer`); `run_director.gd` (`request_level_up`, `apply_card`, `finish_card`); `level_ui.gd` mostra, troca "vagas cheias" e debug "Pular". `upgrades.gd` guarda os níveis; `data/trainer.json` já tem as 4 entradas (falta só o id em `port`).

## 4. Passos

| Passo | O quê | Verificação |
| --- | --- | --- |
| C1 | Dados e perks: `port` ganha `cards4/double/reroll/ban`; `Upgrades.perks` lê os níveis; trait `double` do companheiro (`ally_bonus.gd`) | `check_cards_c1` |
| C2 | Lógica da oferta: `Offer.build(..., count, banned)`; chance de 4 cartas; veto (conjunto `banned` por run); troca (contador); escolha dupla (nova oferta após a 1ª) | `check_cards_c2` |
| C3 | Fichas de troca e veto: itens no mundo (`pickups.gd`), drop de chefe e lendário (`wild_enemy.gd`), ímã de tickets | `check_cards_c3` |
| C4 | Visual (subagente): botões Trocar (n) e Vetar (n), modo veto, faixa "Segunda escolha", ícones das 4 fichas da Tenda e das 2 fichas do mapa; nova oferta de 4 cartas cabe | capturas + `check_cards_ui_c4` |
| C5 | Suíte, estresse, plano, `ataques-mapa`/docs | suíte sem falhas |

## 5. Equilíbrio e riscos

- Troca e veto mudam o que o jogador vê, não o poder dos golpes; o bot não os usa (não mede).
- As fichas só caem de chefes: poucas por run, sem custo no laço quente.
- 4 cartas: a largura da tela de nível já suporta até 7 cartas da troca; conferir a ficha de 4.
- `Rng.offer` continua sendo o fluxo do sorteio; o sorteio da escolha dupla usa o mesmo stream para ficar determinístico.

## 6. Critérios de aceite

1. Com todos os níveis, a chance de 4 cartas é 70% e a de escolha dupla 40%, medidas em muitos sorteios com a seed.
2. A 1ª troca é grátis; cada troca refaz as cartas e consome 1; sem trocas o botão some.
3. Veto remove a carta e o golpe/potenciador vetado não é mais oferecido na run; sem vetos o botão some.
4. Escolha dupla aplica a 1ª carta e abre uma segunda oferta; não encadeia terceira.
5. Chefe pode soltar ficha; pegar soma 1 à troca ou ao veto.
6. Tenda mostra as 4 melhorias com ícone; compra e efeito conferidos.
7. Suíte inteira sem falhas e estresse sem mudança de ms.

## 7. Decisões do dono (já dadas)

- Seguir com as cartas de nível do Treinador; a Sorte de raridade fica fora (fatia própria).

## 8. Registro

- **C1–C3 (2026-12-08) — dados e lógica:** `trainer.json` `port` ganhou `cards4/double/reroll/ban`; `Perks` lê `cards4` (14% por nível), `double_pick` (8%), `rerolls`, `bans`; o trait `double` do aliado (`ally_bonus.gd`, marcado `ready`) soma à chance. `run_director.gd`: `_roll_cards` (3 ou 4 cartas; escolha dupla sorteada), `double_chance`, `rerolls_left` (1 grátis + Tenda + fichas − usadas), `bans_left`, `reroll_cards`, `ban_card`, `needs_second`/`begin_second` (a 2ª oferta não sorteia outra), `add_token`. `level_offer.gd` (arquivo da outra sessão, edição mínima): `build(..., count, banned)`. Só consome `Rng.offer` quando a chance é maior que zero, então sem melhorias o sorteio é o de antes. Fichas: `wild_enemy.gd` `_drop_token` (1/6 chefe e finale, 1/4 lendário; metade troca, metade veto, `Rng.loot`); `pickups.gd` as atrai com o ímã de tickets e chama `add_token`. Check: `tools/check_cards_c1.gd` (70% de 4 cartas e 40% de escolha dupla medidos, trocas, veto sem volta, 2ª oferta sem encadear, fichas).
- **C5 (2026-12-08) — fechamento:** suíte completa (189 checks) sem falhas, save igual. Estresse `ref` com `--fixed-fps 60`: 11,3–11,5 ms médio, 0 erros, mesmas mortes (5852) e nível 27 de antes (11,3 ms). Os nós foram de 1211 para 1349: o sorteio de ficha passa a consumir `Rng.loot` nos chefes e muda os drops seguintes; não é custo do laço. O bot não usa troca nem veto. **Não verificado:** controle físico, janela estreita real, som e uma partida longa com os 4 níveis máximos da Tenda.
- **C4 (visual)**: `level_ui.gd` ganhou no rodapé "Trocar (n) [R]" e "Vetar (n) [V]" (somem com n = 0 e durante a troca
  "vagas cheias"; Vetar some com 1 carta; controle: X troca, Y veta, B sai do veto). Trocar e vetar só redistribuem as
  cartas (`_present` + `_deal_in`, sem apagar o fundo). Modo veto: bordas vermelhas, dica vermelha no rodapé, botão
  aceso "Cancelar veto"; desliga sozinho ao vetar ou sem vetos; o veto vale mesmo na proteção de abertura (como o web).
  Escolha dupla: a faixa avisa ("Subiu de nível! · Escolha dupla"); depois da 1ª carta (ou da troca vagas cheias) a tela
  fica aberta com o selo dourado "Segunda escolha" e "A 1ª carta já valeu"; `finish_card` só no fim. Desvio: a 2ª oferta
  tem a proteção de GUARD s (o web não tem) contra clique duplo. 4 cartas: até `OFFER_MAX` = 4 a fila mantém o espaço
  largo (1032 px de 1280). Tenda: ícones `cards`, `pair`, `reroll`, `ban` (12×12, todos diferentes), cor e nome curto no
  Seu bônus; o efeito da ficha baixa encolhe a letra até caber ("+14% de chance de 4 cartas..."). A aba Treinador (15
  fichas, 8 linhas) passou a rolar como a do Pokémon. Fichas do mapa redesenhadas (moeda com ⇄ / proibido), com halo que
  respira, anel e leve balanço; ao pegar, "+1 troca"/"+1 veto" por `DamageNumbers` (o ticket não mostra nada).
  Capturas: `docs/cartas-capturas.png`. Check: `tools/check_cards_ui_c4.gd` (CARDS_UI_C4_OK); contagens 11 → 15 em
  `check_upgrades_t1`, `check_upgrades_ui_t2`; `check_upgrade_text_t1` cobre os `unit` novos e os 4 ícones.
  **Não verificado**: controle físico (só eventos simulados de teclado/ação), janela estreita real (só 1280×720 lógico,
  capturado em 1920×1080), som, e o texto de "+1 troca" e "+1 veto" pegos no mesmo quadro (se sobrepõem; raro, pois
  um chefe solta no máximo uma ficha).
