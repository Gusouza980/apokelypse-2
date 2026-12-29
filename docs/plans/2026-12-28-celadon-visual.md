# Celadon: visual no padrão dos mapas recentes (2026-12-28)

## Pedido
> Estou testando o mapa de celadon e to sentindo ele um pouco fora dos padrões visuais que estamos utilizando agora. Quero que
> dê uma analisada nele e siga e aplique melhorias para ficar mais dentro do padrão

## Análise (capturas `docs/celadon/antes-*.png`, comparadas com Safari e Azalea)
Mapa da horda (o problema principal):
1. **Gramado liso**: verde saturado e uniforme, só listras e ruído por pixel. Falta massa de cor, tufo e planos de luz.
2. **Cascalho em manchas aleatórias**: beira esfarelada em ruído, não parece caminho nem jardim desenhado; o ondulado vira listra de TV.
3. **Cerca-viva em blocos retangulares** com degraus de tile, sem volume nem contorno; lê como erro de desenho.
4. **Peças soltas e miúdas** (lanterna, azaleia, bambu, pedra) espalhadas por sorteio, sem base, sombra de contato nem reação do
   chão: os "pngs colados". Bambu parece grade cortada.
5. **Árvores pequenas** para a escala atual, com copa simples e tronco sem raiz.
6. **Lago** em degraus de tile, escuro e sem margem.
7. **Sem marco**: nada diz "jardim da Erika". Faltam conjuntos (torii, caramanchão de glicínia, ponte, estufa, canteiros).
8. Pétalas em pixels soltos parecem ruído.

Arena da Erika: composição boa (lago, ponte, canteiros, cerca de bambu). Fora do padrão: flores gigantes chapadas e coladas no
chão, musgo em ruído pontilhado, exterior quase preto.

## Resultado visível
Um jardim japonês cultivado: caminhos de cascalho com beira de pedra que levam a algum lugar, cercas-vivas com volume, lagos com
margem, conjuntos compostos (não peças avulsas) e marcos da Erika. Na arena, as flores e o musgo se integram ao chão.

## Limites
- **Mecânica e equilíbrio iguais**: azaleia cura, lanterna protege, bambu esconde, lago freia, com as mesmas áreas, números e
  frequência; elenco, relógio, golpes e regras da Erika intocados. Grade de colisão do terreno igual.
- Peça sólida nova só se a distribuição não mudar rotas de modo relevante; na dúvida, é decoração baixa sem colisão.
- Avisos de pólen e trepadeira continuam legíveis. Outros mapas não mudam.
- Sem altares ou obstáculos novos na arena.

## Passos
1. Atlas próprio reproduzível (`tools/paint_celadon.*`) e integração pelo caminho da Safari (mapa infinito com peças e relevo).
2. Chão, beiras, cerca-viva e lago no shader (só estilo 5).
3. Conjuntos e marcos; árvores do jardim maiores; base e sombra de contato.
4. Arena: flores, musgo e exterior.
5. Capturas, profundidade, checks, desempenho, suíte inteira.

## Aceite
- Prancha antes/depois na escala do jogo, com horda e HUD; peças por trás, encostado e pela frente.
- Jogador visível na horda; mecânicas de chão reconhecíveis.
- Média do estresse até +1,5 ms sobre a medição abaixo.
- Suíte inteira sem falhas; outros mapas idênticos.

## Medição antes (Intel integrada, 1000 inimigos, seed 1, `--fixed-fps 60`, 10 s)
avg 16,49 / 17,06 ms; p95 25,90 / 27,40; nós 1681; mortes 3597 (iguais nas duas). Máquina possivelmente com outra carga: a
comparação final deve alternar antes/depois na mesma hora.

## Registro (28/12/2026)
**O que mudou**
- `scripts/celadon_layout.gd`: malha de pátios (um a cada 24 tiles, 8 conjuntos compostos) ligados por alamedas (AStarGrid2D, contornando
  muro, lago e árvore), bosque com tapete de pétalas, jardim de musgo e canteiros. Entra no ClearingMap pelo mesmo caminho da Safari
  (`_plots`). Atlas em `assets/maps/celadon.png` (`tools/paint_celadon.gd`).
- Chão, cerca-viva e lago em `shaders/terrain_celadon.gdshaderinc` (só estilo 5); decoração em `shaders/scenery_deco_celadon.gdshader`.
- Arena: flor gigante (dois quadros) e canteiro repintados (`tools/paint_celadon_arena.gd`), cascalho, musgo e lago no desenho do mapa,
  fiada de pedra ao pé da cerca e copas do jardim por fora.
- Contorno do jogador (BodyHalo e fio) ligado no mapa, amarelo-claro.

**Decisões**
- Azaleia, lanterna e bambu ficam nos pontos exatos do sorteio antigo. No código só a azaleia (cura) e a água (freia) têm efeito;
  lanterna e bambu já eram só desenho e continuam assim.
- Bases sólidas novas só nos marcos (postes do torii e do caramanchão, estufa, pedras, bica, topiaria, chorona do pátio): 141 em
  192 × 192 tiles, 0,88% das células livres, nenhuma passagem fechada, nenhum canto a salvo da horda.
- Sem névoa sobre o lago, para a água e as carpas aparecerem.

**Medição** (alternada com uma cópia do commit anterior, mesma hora, seed 1, 1000 inimigos, 10 s)
- Antes 12,86 / 12,65 / 12,54 ms; depois 12,89 / 13,38 / 13,09 ms: média +0,44 ms. p95 19,8 para 20,4. Nós 1681 para 1639.
- Mortes 3597 para 3756: as bases novas mudam o caminho da horda, então as duas simulações não são idênticas.
- Andando 220 px/s, 300 inimigos: 6,66 ms, fluxo máximo 4,11 ms (Safari na mesma hora: 6,52 e 3,96).

**Pontos fracos**
- Alguns pátios ainda têm bambu, árvore ou azaleia por cima do conjunto, porque esses pontos não podiam mudar.
- Com a horda cheia a tela fica carregada; na arena, a flor maior encobre mais do chão atrás dela.
- As células e árvores antigas de Celadon (SceneryDeco, conjunto "garden" do TreePainter) ficaram no código: os checks da K5c as usam.

Suíte inteira (2026-12-28): 372 checks, 0 falhas, 557 s. Falta o dono jogar.
