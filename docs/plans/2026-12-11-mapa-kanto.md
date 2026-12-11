# Mapa regional de Kanto: arte refeita e tela reorganizada (2026-12-11)

## Pedido original

Depois do mapa-múndi refeito ("Ficou incrível!"), o dono pediu o mesmo cuidado para o mapa de Kanto e
para a tela onde ele aparece:

1. As mesmas melhorias visuais do mapa-múndi, estudando o mapa oficial da região.
2. Estruturar melhor a tela: hoje não dá para perceber que um local é **opcional**, e os efeitos das
   dificuldades aparecem todos juntos, difíceis de separar.
3. Estradas mais agradáveis, bonitas e coesas, inspiradas no mapa oficial.
4. As linhas pontilhadas entre os locais passam a sensação de informação duplicada com as estradas:
   pensar em algo melhor.

## Resultado visível ao jogador

- **Mapa**: Kanto deixa de ser uma ilha quadrada. A terra segue para fora do quadro a oeste (serra da
  divisa com Johto) e ao norte; mar a nordeste, leste e sul. Serras com face clara e face de sombra,
  Monte Lua como o maior maciço, Floresta de Viridian em copas, praias, falésias, riachos, lavouras.
- **Estradas**: trilhas de terra finas (2 px) em curva, de um tom só, que abrem clareira na mata, somem
  dentro da montanha (bocas de túnel no Monte Lua, Túnel de Pedra e Estrada Vitória) e viram pinguela ao
  cruzar um riacho. Passarela de madeira na Ponte Pepita e na Rota 12, ponte clara em arco na Rota de
  Bicicleta, rotas de mar em tracinhos claros.
- **Cidades e marcos**: cada cidade tem telhados da sua cor e um marco próprio (museu de Pewter, torre da
  Silph, loja de Celadon, cassino, Torre Pokémon, porto e navio de Vermilion, cerca da Zona do Safári,
  vulcão de Cinnabar, Liga no Planalto Índigo, Usina, chalé do cabo, Ilhas Espuma geladas).
- **Sem pontilhado**: ao escolher um local, a **própria estrada** acende do local exigido até ele, com
  setas no sentido do avanço: dourada se o exigido já foi vencido, vermelha se é ele que trava. O local
  que trava ganha o selo "VENÇA ANTES". Uma seta marca o próximo passo sugerido.
- **Opcional evidente**: selo azinhavre "OPCIONAL" na plaquinha do mapa, no cabeçalho do painel
  (ao lado de "OBRIGATÓRIO" / "FINAL" nos outros) e na legenda, mais a linha "Opcional: nenhum outro
  local depende deste." no painel.
- **Painel em blocos**: o que é o local → estado e dependências → ficha (rolagem) → dificuldade em
  tabela → prêmios → poder → Iniciar.

## Fora de escopo

Gameplay, balanceamento, mapa-múndi (`world_map.png` sai idêntico), shader `pixel_map.gdshader`, outras
telas. Nenhum `pos`, `requires`, `order` ou número de jogo mudou em `data/regions.json` (só o `_doc`).

## Contexto

- `tools/paint_maps.py` → `assets/maps/kanto_map.png`, 400×280 px de arte, exibida a 2× (800×560,
  `map_size`) por `scripts/region_map_ui.gd`, dentro de `MAP_BOX` 848×612. Painel `PANEL_BOX` 368×612.
- `shaders/pixel_map.gdshader`: ondas onde `b > r + 0.10 && b > 0.35`; lava onde
  `r > 0.72 && 0.20 < g < 0.75 && b < 0.28`. No mapa antigo caíam na regra de lava as pontes
  (`BRIDGE_WOOD`), os telhados (`TOWN_RED`) e a rosa dos ventos (`GOLD_MID`); na de água, os telhados
  azuis e roxos, a Torre Pokémon e a sombra de neve das Ilhas Espuma.
- Pino de local: 38×38 px de tela (16×16 de arte), centrado em `pos`.
- Dificuldades: `data/difficulty.json` via `scripts/difficulty.gd`.
- Checks que leem a tela: `_p_info`, `_p_reward`, `_p_state` e `_start` (por `get`), `Local_*`, `Modo_*`,
  `Iniciar`, `Regiao_*`. Todos mantidos, com o mesmo texto.

## Pesquisa do mapa oficial

A Bulbapedia e a wiki do Pokémon 3D recusaram o acesso automático (HTTP 403). **Nenhuma imagem do mapa
oficial foi aberta.** O que foi lido: a lista de locais de Kanto da PokémonDB e as páginas de rota da
Serebii (Pokéarth). O resto vem do conhecimento dos mapas de FireRed/LeafGreen e Let's Go e está marcado
"(memória)".

Confirmado nas fontes:

- Rota 12: costa leste, Lavender ao norte, Rota 13 ao sul, Rota 11 a oeste; quase toda água, com pontes.
- Rota 17: norte–sul, Rota 16 ao norte, Rota 18 ao sul.
- Rota 23 liga o portão da Liga (sul) ao Planalto Índigo (norte); a Estrada Vitória é um túnel nela.
- Rota 24 fica entre Cerulean e a Rota 25. A Usina fica na Rota 10.
- Existem como locais: Monte Lua, Túnel de Pedra, Caverna Diglett, Zona do Safári, Ilhas Espuma, Mansão
  de Cinnabar, Silph, S.S. Anne, Torre Pokémon, Caverna Cerúlea.

Representado (memória, salvo o que está acima):

- Coluna oeste Pallet → Viridian → Floresta → Pewter; Rota 22 a oeste de Viridian, Rota 23 subindo até a
  Estrada Vitória e a Liga no noroeste, encostada na serra.
- Rota 3 de Pewter até a boca oeste do Monte Lua; Rota 4 da boca leste até Cerulean.
- Ponte Pepita ao norte de Cerulean, sobre um braço de mar; Rota 25 até o chalé do cabo. A Caverna
  Cerúlea fica do outro lado da água, sem estrada: chega-se por uma travessia pontilhada.
- Saffron no centro, com Cerulean ao norte, Vermilion ao sul, Celadon a oeste e Lavender a leste.
- Rota 9 até o Túnel de Pedra, Rota 10 descendo até Lavender; Usina na costa leste, na foz de um rio.
- Celadon → cassino (Esconderijo Rocket) → portão da Rota de Bicicleta, que desce em arco sobre o mar
  até a Rota 18 e Fuchsia. Zona do Safári cercada ao norte de Fuchsia.
- Rota 11 a leste de Vermilion (com uma boca da Caverna Diglett; a outra fica ao sul de Pewter),
  Rota 12 em passarela sobre uma lagoa, Rotas 13 a 15 pela península até Fuchsia.
- Rotas 19 e 20 por mar, de Fuchsia às Ilhas Espuma e a Cinnabar; Rota 21 por mar até Pallet.
- Cores de telhado por cidade: Pallet vermelho, Viridian verde, Pewter cinza, Cerulean azul-ardósia,
  Vermilion laranja, Lavender lilás, Celadon verde-claro, Fuchsia rosa, Saffron amarelo.

Desvios conscientes: a península de Fuchsia se liga ao continente por um istmo a leste (no jogo a
ligação é só por pontes), para a Baía de Vermilion ter forma de baía; o Esconderijo Rocket fica no
cassino, um pouco ao sul de Celadon, porque o `pos` dele não mudou.

## Como foi feito

### Arte (`tools/paint_maps.py`)

- `build_kanto_map()` reaproveita o `WorldPainter` do mapa-múndi (zonas de bioma com borda de ruído,
  `sierra`/`peak`, `volcano`, `lake`, `river`, `beach`, `paint_terrain`, `audit_shader_rules`). Nada foi
  duplicado. Mudanças nas partes comuns, todas com o comportamento antigo como padrão:
  `paint_ocean_and_coast(edge_outline=True)` (Kanto usa `False`: a terra que sai do quadro não ganha
  contorno) e o bioma novo `WB_PAVED` (calçamento).
- `KantoRoads`: nós (`KT_NODES` + os locais) e trechos (`KT_EDGES`) com tipo `dirt`, `plank`, `cycle`,
  `sea` ou `tunnel`. Cada trecho é uma curva Catmull-Rom; o pincel é 2×2. A mesma malha abre a mata,
  desenha as estradas e, por menor caminho, gera `data/map_trails.json`.
- Os pontos e os requisitos dos locais são lidos de `data/regions.json` (antes havia uma cópia das
  coordenadas no script).
- Cores novas no fim da paleta (`PATH_*`, `PLANK_*`, `PAVE_*`, `ROOF_*`), todas fora das regras do
  shader. A auditoria roda em toda geração: hoje só água doce, lava do vulcão e os cristais da Caverna
  Cerúlea caem nas regras.
- Saiu o código que só o mapa antigo usava: `draw_road`, `draw_sea_route`, `draw_bridge`, `draw_river`
  e os sprites `MTN_*`, `VOLCANO_LG`, `TREE_*`.

### Decisões de UX (`scripts/region_map_ui.gd`)

**Pontilhado → estrada acesa.** As ligações de `links` deixaram de ser desenhadas. Motivo: elas
repetiam a estrada em linha reta e, ligadas o tempo todo, não diziam qual dependência importava. No
lugar:

- a estrada do local escolhido acende do exigido até ele (`_draw_trails`), dourada ou vermelha;
- o local que trava o escolhido ganha o selo "VENÇA ANTES";
- o painel diz o motivo ("Bloqueado: Antes, vença: Ginásio de Fuchsia." / "Exige 7 insígnias (você
  tem 4).") e o que vencer ali libera ("Libera: Ginásio de Saffron");
- anel e seta sobre o próximo passo sugerido (primeiro local aberto e não vencido, na ordem).

`links` continua em `regions.json` porque `check_regions_k0` confere a vizinhança; o `_doc` avisa que a
tela não o desenha.

**Opcional.** Derivado dos dados em `Regions.ensure()`: `Site.optional` = não é o `final_site`, nenhum
local o lista em `requires.sites` e não é ginásio numa região que cobra insígnias. `Site.unlocks` guarda
quem exige o local. Em Kanto dá Monte Lua, Esconderijo Rocket e Torre Pokémon. Sem campo novo no JSON.

**Plaquinhas.** Uma linha só, com a largura do nome; o ginásio mostra só a cidade (o escudo do pino já
diz que é ginásio). Estado e ameaça saíram da plaquinha (o pino mostra o estado; a ameaça está na
ficha). Área tapada pelas plaquinhas: de 13 × 148×28 px para cerca de um terço disso.

**Legenda.** Os próprios ícones dos pinos com o nome ao lado, o selo "OPCIONAL — não trava o avanço" e
o quadradinho da ordem sugerida.

**Painel**, de cima para baixo:

1. `Nº 9 · GINÁSIO` e o selo OBRIGATÓRIO / OPCIONAL / FINAL; nome; tipos.
2. Cartão de estado na cor do estado (verde aberto, dourado vencido, vermelho bloqueado com o motivo) e
   a linha do que o local libera.
3. Ficha numa rolagem, em pares chave/valor, do mais útil ao mais longo (Duração, Dica, Tipo do líder,
   Equipe, insígnia, Arena, Ameaça). Os textos longos ficam aqui e não empurram o resto.
4. Botões de dificuldade e o quadro dela, sempre na mesma forma para comparar ao trocar:
   tabela Você / Selvagens / Chefes × Vida / Dano / Veloc. / Outro (uma célula por efeito, fundo verde ou
   vermelho, "—" quando é igual ao Normal), regras da horda uma por linha e prêmios em pares.
5. Prêmio da 1ª vitória do local (dourado; apagado quando a dificuldade não entrega ou já foi recebido).
6. Termômetro de poder e Iniciar.

`Difficulty` ganhou `table()`, `rules()` e `rewards(with_gift)`; `summary()` e `rewards()` devolvem o
mesmo de antes.

**Desempenho.** A tela regional não redesenha mais por quadro (antes o pontilhado animado chamava
`queue_redraw` todo quadro). A trilha é redesenhada só quando a escolha muda; a mira e a seta pulsam por
`Tween`. As trilhas viram `PackedVector2Array` uma vez, ao abrir a tela.

## Critérios de aceite

| Critério | Situação |
|---|---|
| Estradas coesas, de largura e tom constantes, integradas ao terreno | Conferido com zoom em `depois-2x.png` |
| Cidades e marcos desenhados, sem casinhas genéricas iguais | Conferido com zoom |
| Rotas de mar legíveis e diferentes das de terra | Conferido |
| Nenhuma ligação pontilhada duplicando a estrada | Conferido nas capturas |
| O motivo do bloqueio continua visível | `tela-bloqueado-local.png` e `tela-bloqueado-insignias.png` |
| Opcional evidente no mapa, no painel e na legenda | `tela-opcional.png` |
| Dificuldades separadas e legíveis, nada cortado | `tela-dificuldade-{easy,normal,hard}.png` |
| Só água e lava caem nas regras do shader | Auditoria automática a cada geração. **Não** conferido com o jogo em movimento |
| `world_map.png` idêntico | `cmp` com a cópia de antes: igual |
| Geração determinística | Duas execuções: mesmo md5 de `kanto_map.png` (`7e400a99…`) e de `map_trails.json` |
| Checks da área | `tools/run_checks.sh regions kanto difficulty title map world`: 16 checks, 0 falhas. `tools/run_checks.sh _data badges` (os que leem o painel): 13 checks, 0 falhas |
| Teclado e controle | Enter no local → dificuldade e Esc de volta: cobertos por `check_regions_map_k1`. Setas entre os locais: vizinhança de foco não foi tocada, **não testada à mão** |

## Capturas (`docs/kanto-map/`)

- `antes-2x.png`, `depois-2x.png`: a textura a 2×.
- `tela-antes.png`: a tela antiga (5 quadros empilhados).
- `tela-depois.png`: a tela nova (9 quadros empilhados). Cada quadro também em arquivo próprio:
  `tela-save-novo.png`, `tela-bloqueado-insignias.png`, `tela-bloqueado-local.png`,
  `tela-opcional.png`, `tela-dificuldade-easy.png`, `tela-dificuldade-normal.png`,
  `tela-dificuldade-hard.png`.
- Geradas por `tools/capture_kanto_map.gd` (`--out=` e `--dir=`).

## Ficou aquém

- O pino (16×16 px de arte) tapa o miolo de cada cidade; os marcos ficam ao lado, mas a Silph e a boca
  do Monte Lua ficam parcialmente atrás dele.
- A trilha segue o menor caminho pela malha, que nem sempre é o do jogo: Fuchsia → Saffron acende pela
  Rota de Bicicleta e Celadon, não pelas Rotas 13 a 15.
- A Caverna Diglett aparece só como duas bocas; não entra na malha.
- No Normal e no Difícil sobra um vão no quadro da dificuldade, porque os três quadros têm a altura do
  maior (o Fácil) para os botões não pularem.
- A ficha mostra cerca de 5 linhas sem rolar; a Arena dos ginásios pede rolagem.
- Sem medição de desempenho: é UI e uma textura estática do mesmo tamanho, e a tela passou a redesenhar
  menos.
