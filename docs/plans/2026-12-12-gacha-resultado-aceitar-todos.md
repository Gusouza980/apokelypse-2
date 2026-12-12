# Resultado do gacha ×10: fundo opaco, diferença de IV e "aceitar IVs melhores"

## Pedido original
Ajustar a tela de resultado do gacha (principalmente a tiragem de 10):
1. Fundo da tela de resultado sólido (hoje o resto do gacha aparece por trás e polui os textos de baixo).
2. Cartão: tirar o nome da bola do canto superior esquerdo (fica só o ícone), pôr a % de IV que saiu ao lado da bola
   e, no canto direito, quanto de IV ganha ou perde contra o IV atual do jogador (verde ganha, vermelho perde, cinza igual).
3. Botão "aceitar todos os IVs melhores", com a mesma regra da escolha individual, atualizando cartões e contador,
   com tecla própria mostrada na linha de dicas; só aparece com algum IV melhor pendente. CONTINUAR fica como está.
4. Tirar a linha de totais acima do CONTINUAR (novos, traits, moedas).

## Resultado visível ao jogador
- Ao fim das revelações o véu da cena vai a opaco (0,3 s); o resultado fica sobre fundo escuro sólido.
- Cada casa: ícone da bola + "73%" (IV que saiu) à esquerda; à direita "+12%" verde, "-6%" vermelho ou "=" cinza.
- Embaixo do painel de detalhe: "N COM IV MELHOR: ESCOLHA PARA COMPARAR" (ou "NENHUM REPETIDO TRAZ IV MELHOR"),
  depois ACEITAR IVS MELHORES (verde) ao lado de CONTINUAR; sem pendentes, só CONTINUAR, centralizado.
- Tecla [T] (Y no controle) aceita todos; a linha de teclas mostra "[T] ACEITAR IVS MELHORES" só quando há pendentes.

## Decisões
- Diferença em pontos de % (`Ivs.pct(novo) - Ivs.pct(atual)`), comparada pela soma (`Ivs.total`), como a regra de "IV
  melhor". Se a soma muda mas o % arredondado não, mostra "+<1%"/"-<1%" para não exibir "+0%" verde. Igual (mesma soma)
  ou já o IV atual: "=" cinza (mais legível que "0%").
- Pokémon novo na coleção: sem diferença (canto direito vazio); a casa já diz NOVO! e IV ATUAL.
- O selo "IV MELHOR!" saiu (a diferença verde diz o mesmo); "IV ATUAL" fica, e marca a casa aceita.
- Saíram a linha de totais e a linha "MELHOR DA TIRAGEM" (só repetia o que as casas mostram). Ficou só a linha do contador
  de IVs melhores, que é o status do botão novo. As moedas continuam voando para o contador do topo (agora a partir da
  linha do contador).
- Regra única: `_is_better()` (repetido, não atual, soma maior) conta pendentes, escolhe o foco inicial e decide o que o
  botão aceita; `_keep_iv()` (marca `kept` e chama `RunConfig.set_iv`) serve à escolha no cartão e ao aceitar todos.
  Com duas cópias da mesma espécie, aceitar todos percorre as casas em ordem refazendo a comparação: fica a maior.
- [T] não faz nada com o cartão de comparação aberto. CONTINUAR segue igual (sai sem perguntar; pendentes ficam como estão).
- O opaco vale só para o resultado do ×10; no ×1 o véu segue como antes (fora do pedido).

## Fora de escopo
- Tela do ×1, cartão de comparação (`iv_card.gd`), animação das revelações, regras de IV/moedas.
- As faixas laterais fora da área do gacha (são da moldura da tela de título, já escuras).

## Arquivos
- `scripts/gacha_ui.gd`: véu opaco no resultado, casa nova (`chip` à esquerda, `delta` à direita, sem rótulo da bola),
  `_result_button`, `_accept`, `_is_better`, `_better_count`, `_update_pending`, `_keep_iv`, `_accept_better`, tecla T/Y.
- `tools/check_gacha_accept_all.gd` (novo), `tools/check_gacha_iv_t5.gd`, `tools/check_gacha_t4.gd`,
  `tools/check_shiny_s7.gd`, `tools/check_trait_ui.gd` (tiradas as asserções da linha de totais).
- `tools/capture_gacha_result.gd` (nova captura determinística: seed 5, IVs atuais variados, antes e depois de [T]).

## Critérios de aceite
- [x] Fundo do resultado opaco (véu alfa 1; conferido na captura e nos checks t4 e accept_all).
- [x] Casa sem nome da bola; IV ao lado do ícone; diferença verde/vermelha/cinza; nada no novo (check t5 e captura).
- [x] ACEITAR IVS MELHORES só com pendente; aceita todos pela mesma regra; contador, casas e linha de teclas se atualizam;
      foco não fica em botão escondido; [T] funciona e é ignorado com o cartão aberto (check accept_all).
- [x] Linha de totais removida.
- [x] `tools/run_checks.sh gacha shiny trait title pokedex`: 42 checks, 0 falhas (`check_gacha_iv_t9` falhou uma vez
      em paralelo e passou no refazer em série).
- [ ] Y do controle não testado com controle físico (só o caminho da tecla T está no check).
