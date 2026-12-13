# HUD do acampamento

Pedido original — dar identidade à tela inicial e exibir mais informação em menos espaço.
Resultado — navegação com a arte das estações, painel verde com acabamento de latão,
rota e diárias junto de Partir. O Diário mantém espaço para a lista rolável.
Fora de escopo — cenário, regras, save, balanceamento e telas abertas pelas opções.

O web (js/ui/shell.js, NAV e NAV_SUB) associa ícone e resumo a cada destino.
Mantemos as 5 abas do Godot. Em 1280 × 720, Jogar ocupava 432 × 560,
as opções tinham 76 px e a barra 64 px. Não há mecânica nova.

Passos e aceite
- Compactar barra e opções, conferir as cinco abas em 1280 × 720.
- Dimensionar Jogar pelo conteúdo e mostrar progresso real da região e das diárias.
- Validar foco, partida, troca de abas e Diário com os checks do projeto.

Verificação no Godot 4.7.2 GL Compatibility, 1280 × 720, com save isolado.
Jogar ficou em 374 × 390 (40% menos área), Coleção em 374 × 308, Pesquisa em
374 × 213 e Mercado em 374 × 186. Diário e Ajustes ficaram em 432 × 592.
As cinco missões da captura couberam sem rolar. O check journal_t3 valida o
resumo 1 / 3, a abertura pelo atalho, o foco e o resgate. A suíte fechou com
315 checks e zero falhas após repetir gacha_iv_t9 em série.
