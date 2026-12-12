# Profundidade em Cerúlea e na Liga

Pedido — impedir que o Pokémon caminhe desenhado sobre cristais e revisar o mesmo defeito nas quatro câmaras. O pé da peça define quando ela passa à frente. A parte alta esconde só os pixels sobrepostos do corpo. Bases altas são sólidas e detritos baixos continuam transitáveis.

Referência em js/world/world.js, collide, duas passadas de resolução, soma dos raios no contato circular, tile de 32 px e 2 px de mundo por pixel de arte. O port usa raio 13 para árvore. As dimensões novas acompanham os desenhos próprios. Fora de escopo mudar golpes, duração ou recompensas.

1. Usar a textura de profundidade que fica livre nestes mapas sem árvores para guardar a distância até o pé de cada relevo. Conferir o recorte no protagonista e na horda.
2. Registrar as bases em grade espacial, levar em conta movimento, caminho e tiros. Trocar junto com as câmaras e suspender sob os discos de duelo. Os estandartes do duelo estão fora do anel jogável. Os pilares de Mewtwo ficam dentro dele.
3. Testar atrás, à frente, contato, piso baixo, mudança de janela e arena. Rodar checks e comparar duas rodadas de estresse por mapa.

## Resultado e verificação

Máscara por pixel do atlas e comparação com os pés do ator. O jogador conserva 40% de opacidade no trecho encoberto para orientar a esquiva. A sombra fica atrás. Voadores passam por cima. As bases usam raios de 18 e 15 px na caverna, 22 e 15 na Liga, 13 nos postes laterais e 24 no santuário. Nascente e pedra suspensa deixam o chão livre. A máscara da pedra suspensa usa a posição de repouso durante a pequena oscilação. No mapa aberto a base barra tiros. No santuário preservei a passagem dos padrões de ataque pelos pilares.

Godot 4.7.2 GL Compatibility. Captura guiada com Bulbasaur nas cinco áreas, atrás, em contato e à frente. Os testes cobrem também movimento terrestre e aéreo, troca de janela, suspensão no duelo e os 16 pilares de Mewtwo. Dos 309 checks, 306 passaram na primeira execução e os três pendentes passaram em série após a interrupção da suíte. Restringi o sinal de voo às duas áreas para conservar o formato dos fantasmas da Torre. Repeti os cinco checks de profundidade, caverna, Liga, Torre e IV com sucesso e novamente o de profundidade após incluir o piso baixo.

## Estresse determinístico

RTX 3050 Laptop, 1280 × 720, jogador parado, seed 1, duas execuções por caso, 600 quadros medidos. Comando com __GL_SYNC_TO_VBLANK=0 e Godot --disable-vsync --fixed-fps 60 scenes/stress_horde.tscn -- --count=1000 --horde=1 --fire=1 --duration=10 --site=cerulean_cave ou elite_four.

| Área | Média ms | p95 ms | Nós | Derrotas | Nível |
|---|---|---|---|---|---|
| Caverna antes | 10,54 / 10,65 | 18,59 / 18,45 | 1477 | 3599 | 16 |
| Caverna depois | 11,44 / 10,53 | 22,04 / 18,96 | 1377 | 1056 | 7 |
| Liga antes | 10,81 / 10,41 | 18,21 / 18,08 | 1478 | 3599 | 16 |
| Liga depois | 10,93 / 10,98 | 17,11 / 17,72 | 1436 | 3489 | 18 |

Nós e derrotas coincidiram em cada par, com 1000 vivos. O p95 ainda supera 16,67 ms. O custo isolado do desenho não pode ser inferido dessas médias porque a simulação mudou. No controle headless da caverna, ignorar as bases só na escolha dos pontos de nascimento, mantendo movimento e tiros intactos, levou de 1056 a 3531 derrotas. A rejeição de pontos altera a sequência de sorteios da cena de estresse. Mantida a rejeição para evitar inimigos dentro dos cristais.
