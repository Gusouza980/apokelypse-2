# Pular a entrada dos chefes

## Pedido original
"Adicionar a opção de pular a animação de entrada dos boss."

## Resultado visível
- As entradas de Mewtwo, Mew, Moltres, Zapdos e Articuno aceitam Espaço, Enter, Esc ou A/B do controle depois de 0,8 s,
  com o aviso "Espaço pula a entrada" no canto. Antes só a versão de desenvolvimento pulava.
- O cartão dos líderes de ginásio e da Elite 4 já pulava; ganhou o mesmo aviso.

## Fora de escopo
- Ajuste para pular sempre, sem apertar nada.

## Desenho
`cine_kit.gd`: `wants_skip(event, clock)` e `SKIP_HINT`, usados pelas seis cenas. O pulo cai no estado final de cada
cena (já era assim no debug).

## Critérios de aceite
- `check_mew_intro` (Enter) e `check_mewtwo_intro` (botão A) pulam pelo caminho do jogador; suíte sem falha.
- Não visto: uma build exportada com a entrada pulada pela mão.
