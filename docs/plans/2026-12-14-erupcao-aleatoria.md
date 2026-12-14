# Erupção sem mira

## Pedido original
"Erupção hoje está sendo uma skill muito acima da média em força. Quero que o target dela seja totalmente aleatório: as
pedras não vão mais cair mirando em um inimigo. O lugar que cada uma vai cair será totalmente aleatório, dentro de uma
range ao redor do jogador."

## Resultado visível
Cada rocha da Erupção, inclusive a gigante da evolução, cai num ponto sorteado até 200 px do jogador. Vale na mira
automática e na manual.

## Antes (desvio do web a partir daqui)
Automática: cada rocha num dos 6 inimigos mais próximos até 340 px (±8×6 px). Manual: à frente, na mira. Gigante: no
centro do grupo mais denso.

## Desenho
- `erupt_range` (200 px) em `data/balance.json`; sorteio uniforme pela área, com `Rng.combat`.
- Saíram as chaves e o código de mira (`erupt_reach`, `erupt_near`, `erupt_jitter`, `erupt_spread`, `erupt_manual_*`,
  `giant_sight`, `giant_ahead`).
- Dano, quantidade, raio e recarga não mudam. A Erupção dos líderes de ginásio (`data/gym_moves.json`) não muda.

## Critérios de aceite
- `check_moves_t7_fix` cobre o sorteio; suíte sem falha. A força em jogo não foi medida.
