# Zapdos, o coração da rede: roteiro da entrada e desenho da arena (S1f)

Fatia S1f de `docs/plans/2026-12-22-kanto-mapas-secretos.md` (seções 5.6, 5.7, 6.1 e 6.5). A lógica da luta é da S1 e não
muda; o desenho dos golpes é da S1g.

## 1. Pedido

> Crie o roteiro, o desenho da arena e a animação de entrada do Zapdos como chefe final do mapa Usina. Pixel art do jogo em
> tudo; muita identidade; objetos inseridos no chão com naturalidade; e o lendário como chefe final não usa a arena nem a
> animação de entrada da fenda: a arena é maior, e entrada e arena são criação sua.

## 2. Resultado visível ao jogador

- Aos 10:00 as luzes caem. A câmera sobe pelo piso até o ninho, no centro da usina. Um a um, os quatro alimentadores
  respondem: os dos geradores religados trazem a corrente até o ninho, os outros dão um estalo seco e ficam apagados.
- O Zapdos acorda no escuro (primeiro os olhos), abre as asas e mostra a regra uma vez, sem ferir: um cabo acende, dá o
  choque e carrega o pilar do fim.
- A luta acontece dentro de um dínamo gigante: borda de bobinas de cobre, piso de chapa da Usina, quatro baias com o piso de
  cada setor do mapa e o ninho de fios roubados no meio.

## 3. Fora de escopo

Números, tempos, raio, posições de pilares e cabos, colisões, save e servidor. O desenho dos golpes (S1g). A fenda
(`zapdos_intro.gd`, `zapdos_stadium.gd`, `zapdos_actor.gd`) não é tocada. Não há música nova nem som novo.

## 4. Frase e motivo

**Lugar, sinal, decisão, consequência:** dentro do dínamo, o cabo do chão acende antes de dar choque; o jogador sai do cabo
e leva o Zapdos até o pilar que a corrente carregou; o pilar o derruba e queima, e sobra um abrigo a menos para a Descarga
Total.

**Motivo que vem do mapa:** o feixe de três fios (preto, vinho e ocre) com braçadeira e sinaleira que o jogador seguiu até
cada gerador. Na arena, quatro feixes entram pelos terminais da borda, cruzam o piso na diagonal e chegam ao pilar de
dentro; dali, fios arrancados pelo Zapdos seguem soltos até o ninho. Feixe fino nunca fere, como no mapa. O que fere é a
**canaleta**: larga (44 px, a largura do choque), com grade e barra de cobre.

| Gerador (tile) | Setor do mapa | Diagonal da arena | Pilar de dentro | Piso da baia |
|---|---|---|---|---|
| 0 (19, 29) | Casa de máquinas | Sudeste | 2 | Chapa xadrez de aço |
| 1 (−30, 18) | Caldeiras | Sudoeste | 3 | Tijolo com fuligem |
| 2 (−22, −27) | Comando | Noroeste | 0 | Ladrilho creme e verde |
| 3 (32, −13) | Bombas | Nordeste | 1 | Ripas de ferro sobre a água |

A diagonal de cada gerador é a direção em que ele fica no mapa, vista da chegada.

## 5. Diferente da fenda

| Ponto | Fenda ("A Carga do Raio") | Final da Usina ("O coração da rede") |
|---|---|---|
| Lugar | Ilha no céu, laje ao ar livre, mar de nuvens, chuva | Dentro de um dínamo: fechado, sem céu, sem chuva |
| Tamanho | Raio de 352 px | Raio de 832 px |
| Borda | Beira da laje e 4 para-raios finos | Estator: bobinas de cobre e polos de aço em anel |
| Peças | Altar e esfera no centro | 10 isoladores de porcelana, 18 canaletas, ninho de fios |
| De onde vem a energia | Do céu: raios caem | Do mapa: os geradores que o jogador religou |
| Chegada do Zapdos | Raio gigante, rasante e ricochete | Dormia no ninho; olhos no escuro, depois as asas |
| Luz | Tempestade, clarões | Apagão que acende por partes |
| O que a cena ensina | Nada (é só espetáculo) | A contagem de geradores e a regra do cabo e do pilar |
| Nome | Letras 5 × 7 soltas no céu | Placa de aviso aparafusada, com faixa de perigo |

## 6. Roteiro em batidas

Câmera sempre no zoom da partida, só panorâmica, em px inteiros. O jogo fica parado (como no cartão dos líderes); a cena
pode ser pulada depois de 0,8 s (Espaço, Enter, Esc, A ou B) e cai no estado final. Sons: só arquivos que já existem
(`assets/audio/zapdos/*.wav` e `Sfx`).

| # | Tempo (s) | O que se vê | Câmera | Som |
|---|---|---|---|---|
| 1 | 0,0–0,7 | Faixas de cinema fecham em degraus. As luzes caem: só a chama do jogador. | No jogador | `power_down` |
| 2 | 0,7–1,8 | O piso passa: canaleta, fios soltos, penas. O ninho surge no escuro, com um vulto dormindo. | Sobe 258 px até o ninho | `hum` baixo, em laço |
| 3 | 1,9–3,5 | Quatro vezes, em volta (NO, NE, SE, SO): gerador ligado = o pulso corre pelo feixe, o pilar pisca, o fio solto acende e um quarto do coletor do ninho liga. Desligado = estalo, lâmpada vermelha, nada chega. No rodapé, quatro lâmpadas contam. | Parada no ninho | `lamp_on` e `charge_run` (tom sobe a cada um); `alarm_buzz` curto no desligado |
| 4 | 3,6–4,1 | O rodapé fecha a conta: "GERADORES 2/4 · ZAPDOS −12% DE VIDA" (ou "NENHUM GERADOR · ZAPDOS INTEIRO"). | Parada | `emblem` |
| 5 | 4,1–4,8 | Dois olhos abrem no vulto. Faíscas sobem pelas penas. | Parada | `static` |
| 6 | 4,8–6,3 | Asas abertas: dois quadros de clarão, o corpo ganha cor em degraus e sobe do ninho. A placa **ZAPDOS · O CORAÇÃO DA REDE** bate na tela. | Tranco de 4 px | `wing_snap`, `zapdos_cry` |
| 7 | 6,3–7,7 | A regra: a canaleta de baixo acende (aviso), depois dá o choque. Rodapé: "O CABO ACENDE ANTES DO CHOQUE". O jogador aparece no quadro, ao lado dela, e nada o fere. | Parada | `thread`, depois `arc_snap` |
| 8 | 7,7–8,5 | O pilar do fim da canaleta fica carregado. Rodapé: "PILAR CARREGADO DERRUBA O ZAPDOS". | Parada | `lamp_on` |
| 9 | 8,3–9,4 | O Zapdos voa para o poleiro dele, ao norte (fora do quadro). Aos 8,5 s as luzes voltam ao nível da luta, o pilar descarrega e as faixas abrem. | Desce até o jogador | `flyby` |
| — | 9,4 | Câmera, HUD e controle devolvidos. O Zapdos de verdade entra 0,6 s depois (pausa que já existia); o primeiro golpe do kit tem pelo menos 0,75 s de aviso. | Do jogo | — |

Sem geradores a cena é a mesma, com quatro estalos secos: o ninho acende sozinho quando os olhos abrem.

## 7. Arena

Raio de 832 px. Tudo em 1 px de arte = 2 px de mundo, pintado por `tools/paint_plant_arena.gd` (reproduzível).

- **Piso:** chapa de aço esverdeado da Usina, em fiadas, com ferrugem nas juntas e óleo. No meio, o convés do rotor: chapas
  em anel até 340 px, com faixa de perigo na beira.
- **Ninho (centro):** o coletor do dínamo (disco de cobre em gomos, um quarto por gerador) coberto de fios arrancados e
  penas. Chato: anda-se por cima.
- **Canaletas (os 18 cabos de jogo):** 44 px de largura, moldura de aço, grade e barra de cobre com isoladores.
- **Pilares:** isolador de porcelana sobre bloco de concreto, com colar de aço no piso.
  - *Livre:* porcelana fria, lâmpada-piloto verde.
  - *Carregado:* as saias acendem de dentro em dois quadros, arcos na ponta, o colar do piso pisca.
  - *Queimado:* porcelana rachada e preta, ponta derretida, fumaça em dois quadros, lâmpada apagada.
- **Baias (referência por região):** quatro cunhas até a borda, cada uma com o piso do setor do mapa, o número do gerador
  pintado no chão e o terminal na borda (aceso se o gerador foi religado).
- **Eixos:** ao norte, o quadro de disjuntores e o avental de perigo (o lado do Zapdos); ao sul, a porta de serviço por onde
  o jogador entrou; a leste e a oeste, os exaustores.
- **Borda:** o estator. Bobinas de cobre entre polos de aço; na fúria, o cobre pulsa.
- **No escuro (fase 3):** ficam por cima da escuridão só as lâmpadas-piloto dos pilares, a brasa do ninho e tachas de cobre
  ao longo das canaletas. O aviso do golpe continua muito mais forte que elas.

## 8. Passos

1. Roteiro (este arquivo).
2. `tools/paint_plant_arena.gd` → `assets/arena/plant/floor.png` e `pylon.png`.
3. `shaders/plant_arena_floor.gdshader`, `scripts/plant_arena_art.gd`, estilo `pylon` em `arena_block.gd`.
4. `scripts/intro_plant.gd` e a troca do cartão em `gym_battle.gd` para finais `legend`.
5. Check, capturas, medição.

## 9. Critérios de aceite

- [ ] A entrada começa, pode ser pulada depois de 0,8 s, termina sozinha e devolve câmera, HUD e controle.
- [ ] Nada fere durante a entrada; nenhum estado da demonstração sobra (cabos, pilares, escuridão).
- [ ] A contagem de geradores da cena é a da run (0 a 4).
- [ ] Os três estados do pilar se distinguem na luz e no escuro.
- [ ] De qualquer ponto da arena há uma referência de região na tela.
- [ ] Os golpes provisórios da S1 seguem funcionando.
- [ ] Tempo de quadro da luta não piora.
- [ ] Checks da área sem falhas.

O resultado e as medições ficam na seção 13 do plano principal ("Arena e entrada (S1f)").
