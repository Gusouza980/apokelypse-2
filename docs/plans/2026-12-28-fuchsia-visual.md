# Fuchsia: visual no padrão dos mapas recentes (2026-12-28)

## Pedido
Depois de aprovar Celadon ("Ficou excelente"): "Pode seguir pra Fuchisia agora". Mesmo pedido: analisar e aplicar melhorias para
ficar no padrão visual atual.

## Análise (`docs/fuchsia/antes-*.png`, contra Celadon novo, Safari e Azalea)
Mapa da horda (o problema principal):
1. **Terra lisa** roxo-acinzentada, com rachaduras em linha reta que parecem grade; sem massa de cor nem relevo.
2. **Tábuas em manchas orgânicas** de beira esfarelada: não leem como passarela, não têm estaca, borda nem destino.
3. **Muro = telhado visto de cima em blocos de tile**, sem beiral, parede ou volume; lê como tapete cinza.
4. **Pântano em degraus de tile** com contorno preto grosso e rabiscos verdes; sem margem.
5. **Peças miúdas soltas**: barril, estandarte e espinheiro sem base nem relação entre si. Sem árvore nem peça alta: mapa plano.
6. **Musgo em almofadas iguais** e isoladas; pouco se liga ao chão.
7. **Sem marco**: nada diz "aldeia ninja do Koga".

Arena: conceito bom (tatame, biombo, shoji, brasão). Fora do padrão: tatame verde-oliva com junta grossa e contrastada, biombos
chapados, barris pequenos, poças com cara de mancha, exterior preto.

## Direção
Uma **aldeia ninja construída sobre o pântano**, ao entardecer: passarelas de tábua sobre estacas que ligam terreiros, com conjuntos
compostos (portão com lanternas de papel, casa de telhado de telha com beiral, oficina de venenos com barris e tubos de bambu, campo de
treino com bonecos e shurikens cravadas, torre de vigia, horta de ervas venenosas, sapo de pedra, ponte de corda) e árvores de
pântano retorcidas com barba-de-velho. Não repetir Celadon (jardim), Ecruteak (teatro), Mahogany (casa ninja de gelo) nem Azalea.

## Limites
- **Regra do dono (musgo x veneno)**: só o pântano envenena. Musgo roxo deixa lento. **Nenhum enfeite pode parecer poça de veneno.**
  Os dois têm de se distinguir de relance: musgo = tufo fofo, com volume, sem brilho líquido; pântano = líquido com margem e bolhas.
  Barris do mapa não vazam poça.
- Mecânica e equilíbrio iguais: musgo (×0,7, mesmos pontos e pegada), pântano (mesmas células, veneno e freio), elenco, relógio,
  golpes, gás e clones intocados. Grade do terreno igual.
- Sólido novo só em marcos, sem fechar rota nem criar canto a salvo da horda (teto: 1% das células livres, como Celadon).
- Avisos (gás, bomba de fumaça, clones, golpes verdes) continuam legíveis. Nenhum altar ou obstáculo novo na arena.
- Outros mapas, inclusive Celadon, idênticos.

## Passos
1. Atlas e layout próprios (como `celadon_layout.gd`), chão separado por fase (só estilo 6).
2. Terreno, passarelas, construções e margem do pântano; musgo redesenhado.
3. Conjuntos, árvores e profundidade.
4. Arena: tatame, biombos, barris, poças e exterior.
5. Capturas, checks, desempenho e suíte inteira.

## Aceite
- Prancha antes/depois na escala do jogo, com horda e HUD; peças por trás, encostado e pela frente; musgo ao lado do pântano.
- Média do estresse até +1,5 ms sobre a versão anterior, medida alternada.
- Suíte inteira sem falhas.

## Registro (2026-12-28)
- Mapa: `scripts/fuchsia_layout.gd` (terreiros a cada 24 tiles com 8 conjuntos, passarelas de tábua, mata dentro da paliçada), chão em
  `shaders/terrain_fuchsia.gdshaderinc`, peças em `shaders/scenery_deco_fuchsia.gdshader` e atlas de `tools/paint_fuchsia.gd`. A parte
  comum com Celadon (lote e profundidade) foi para `scripts/plot_sheet.gd`; o layout de Celadon dá o mesmo hash de antes.
- Só o pântano parece líquido: violeta azulado com espuma verde na margem. O musgo é malva, seco e fofo. Nenhuma copa cobre
  musgo ou pântano, e ao sul do pântano só há planta rasteira.
- Arena: `shaders/gym_floor_poison.gdshader`, `assets/arena/fuchsia/block.png` (biombos e barris), telhado e copas fora do anel
  (`shaders/canopy.gdshaderinc`, comum com Celadon). O escuro da visão fechada passou a cobrir a tela toda.
- `tools/check_fuchsia_layout.gd` (192 × 192 tiles): 1403 musgos antes e agora, 182 bases sólidas, 1,12% das células livres a menos,
  nenhuma rota fechada, nenhum canto a salvo da horda. 16 checks da área, 0 falhas.
- Estresse (`fuchsia_gym`, 1000 inimigos, 3 rodadas alternadas, Intel integrada): média 12,15 → 12,92 ms (+0,77); p95 20,12 → 20,30 ms.
- Pedaço de mapa adiantado: 8,9 ms espalhados em cerca de 18 chamadas, pior chamada 4,8 ms (Celadon: 11,1 e 2,9).
- Pranchas: `docs/fuchsia/depois-*.png` e `comparacao.png`.

Suíte inteira (sessão principal): total=373 falhas=0 tempo=592s. Falta o dono jogar.

**Aprovado pelo dono em 2026-12-28.**
