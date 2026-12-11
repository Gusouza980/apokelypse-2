# Mapa-múndi: pixel art refeita (2026-12-11)

## Pedido original

O mapa-múndi da tela de seleção de região foi feito por outra IA e não ficou bom. O dono apontou:

1. Paldea é só um deserto, mas é uma região de vários biomas.
2. As estradas estão horríveis: tirar as estradas do mapa-múndi.
3. As montanhas são feias: espinhos iguais jogados pelo mapa.
4. Em Sinnoh e em Kalos há trechos de gelo extremamente retos.

Ele quer uma pixel art muito mais bonita, charmosa e detalhada ("pixel art não é sinônimo de
simplicidade"), na identidade do jogo (Pokémon GBA/DS, pixels nítidos), e pediu que cada região
nomeada fosse pesquisada para decidir que biomas e marcos aparecem.

## Resultado visível ao jogador

- Nenhuma estrada, rota marítima tracejada ou ponto genérico de cidade. No lugar, marcos: Torre
  Prisma, Grande Cratera, Monte Coronet, Torre do Sino, Castelia, faróis, Paraíso Aether etc.
- Cordilheiras com forma: cada pico tem altura, largura e crista próprias, face oeste clara, face
  leste em sombra, sombra projetada no chão e base que se desfaz no terreno. Neve só no alto dos
  picos altos ou nas regiões frias. Vulcões com cratera, fio de lava e fumaça. Mesas de arenito nos
  desertos de rocha.
- Neve e gelo com borda de ruído e franja de tundra em dithering; nenhuma faixa reta.
- Biomas legíveis: mata de copas em textura (temperada, selva, taiga, outono, mata sombria),
  deserto com dunas, badlands em estratos, pântano, lavouras, campos floridos, praias e falésias.
- Paldea com cratera, Glaseado nevado, Casseroya, Deserto de Asado, Tagtree, girassóis e planalto.
- Cada pino continua sobre a sua região.

## Fora de escopo

- Mapa regional de Kanto (`kanto_map.png` sai byte a byte igual), gameplay, balanceamento, outras
  telas, a tela `region_map_ui.gd` (não foi tocada) e o shader `pixel_map.gdshader` (não foi tocado).

## Contexto

- `tools/paint_maps.py`, `build_world_map()` → `assets/maps/world_map.png`, 616×256 px de arte,
  exibida a 2× (1232×512, filtro nearest) por `scripts/region_map_ui.gd` (`_build_world`,
  `WORLD_FRAME`). O mesmo script gera `kanto_map.png` (400×280).
- `shaders/pixel_map.gdshader` decide efeitos pela cor: ondas onde `b > r + 0.10 && b > 0.35`;
  pulso de lava onde `r > 0.72 && 0.20 < g < 0.75 && b < 0.28`. No mapa antigo a sombra de neve
  (`SNOW_SHADE #b8d6eb`) caía na regra de água, e o telhado vermelho das cidades (`TOWN_RED`) e o
  ouro da rosa dos ventos (`GOLD_MID`) caíam na regra de lava.
- Pino: caixa 40×44 px de tela centrada em `world_pos`; a plaquinha tem 108×25 px e fica logo
  abaixo (acima só em Hoenn). Em arte: o pino cobre ±7×±10 px e a placa uma faixa de 54×13 px.

## Como foi feito

- Cores novas no **fim** da paleta (os índices do mapa de Kanto não mudam). Neve do mapa-múndi usa
  `SNOW_SOFT`/`SNOW_BLUE` (fora da regra de água); deserto e cânion usam `DUNE_SHADE`/`CANYON_*`
  (fora da regra de lava); a rosa dos ventos usa `GOLD_SAFE`.
- `WorldPainter.audit_shader_rules()` roda em toda geração e falha se algum pixel de terra cair na
  regra de água sem ser lago, rio, pântano ou cristal da cratera, ou na de lava sem ser lava.
- `WorldPainter.zone()`: bioma por elipse/cápsula com borda deslocada por ruído fbm e franja Bayer.
  `snow()` pinta um anel de tundra e depois a neve. Matas espontâneas por ruído em toda terra.
- `peak()` / `sierra()` / `volcano()` / `mesa()` / `crater()`: relevo procedural com seed, desenhado
  de norte a sul. Relevo suave do chão por mapa de altura (luz de noroeste).
- Praias por zona; o resto das costas voltadas para o sul ganha 1 px de falésia.
- Sprites que só o mapa-múndi antigo usava (cidades, árvores e vulcão pequenos, um pico) saíram.

### Pinos movidos (`data/regions.json`, espaço 1232×512)

A disposição geral é a mesma. Os pinos abaixo mudaram para a placa não tapar o marco da região:

| Região | Antes | Depois | Motivo |
|---|---|---|---|
| Kanto | 890, 372 | 924, 356 | a placa tapava Cinnabar e as Ilhas Espuma |
| Hoenn | 545, 368 | 544, 340 | placa fica acima: pino foi para o norte, placa cai no estreito |
| Sinnoh | 965, 198 | 936, 228 | o pino tapava o meio do Monte Coronet |
| Unova | 345, 316 | 344, 304 | a placa tapava Castelia e as baías |
| Kalos | 330, 178 | 330, 200 | o pino tapava Lumiose e a Torre Prisma |
| Paldea | 145, 298 | 144, 344 | o pino tapava a Grande Cratera; agora fica em Mesagoza |
| Galar | 155, 118 | 156, 118 | só arredondamento para px de arte |

Johto (720, 378) e Alola (470, 452) não mudaram. Alola fica sobre o Paraíso Aether.

## Pesquisa por região

A Bulbapedia (páginas e versão móvel) e a wiki Fandom recusaram o acesso automático (HTTP 403 e
402), então **as imagens dos mapas oficiais não foram abertas**. O que foi lido: resultados de
busca com trechos da Bulbapedia, a Infipedia (Paldea), o Wikibooks "A Traveler's Guide to the World
of Pokémon" (Johto) e a Serebii (Kalos, Paldea). O resto do desenho vem do conhecimento dos mapas
dos jogos. Onde a fonte não confirmou a posição, está marcado "(memória)".

- **Kanto.** Visto: Monte Lua, Floresta de Viridian, Ilhas Espuma e Cinnabar como marcos; Planalto
  Índigo e Monte Prateado na divisa com Johto. Representado: a silhueta do próprio mapa regional
  do jogo, reduzida; serra do Monte Lua ao norte, Estrada Vitória e Planalto Índigo a oeste, Túnel
  de Pedra a leste, Floresta de Viridian, rio de Cerulean, Saffron com a Silph, Torre Pokémon,
  baía de Vermilion, Cinnabar com vulcão e as Ilhas Espuma geladas (posições: memória).
- **Johto.** Visto: fica a oeste de Kanto; uma serra cobre o leste e separa as regiões, com o Monte
  Prateado; Lago da Fúria a nordeste; Ecruteak ao norte; Olivine no noroeste; Ilhas Redemoinho a
  oeste; Bosque de Ilex ao sul, entre Azalea e Goldenrod; Ruínas de Alph ao sul de Violet.
  Representado: Monte Prateado nevado na divisa, serra ao norte, Monte Mortar, Lago da Fúria com
  rio até o mar, Torre do Sino entre árvores de outono, farol de Olivine, Bosque de Ilex, Ruínas
  de Alph, Ilhas Redemoinho com redemoinhos.
- **Hoenn.** Visto: Monte Chaminé no noroeste soltando cinzas; deserto perto do centro (Rota 111);
  chuva e floresta tropical no nordeste; Sootopolis numa cratera do lado oposto ao Chaminé;
  Mossdeep ilha a nordeste; Pacifidlog flutuante a leste; Dewford ilha ao sul. Representado: tudo
  isso, mais a serra da Cachoeira do Meteoro, o rio da Rota 119, o Monte Pyre, Ever Grande e o
  Pilar Celeste (memória).
- **Sinnoh.** Visto: o Coronet no centro, do norte selvagem até a ponta sul, dividindo a região;
  norte frio com Snowpoint; três lagos; Grande Pântano em Pastoria; Ilha de Ferro e ilhas a
  noroeste; Monte Stark. Representado: Coronet como a maior serra do mapa, norte nevado com tundra,
  Lago Acuity congelado, Verity a oeste e Valor a leste (memória), Floresta de Eterna, Grande
  Pântano, lavouras de Solaceon, Farol Vista, Liga, Ilha de Ferro e a Zona de Batalha com o Stark.
- **Unova.** Visto: rios correm para o sul e separam uma península central, uma do leste e a terra
  do oeste; Castelia na ponta sul do trecho central, com deserto logo ao norte; Ponte Skyarrow;
  Montanha Twist ao norte de Driftveil; Montanha Reversa a leste. Abismo Gigante e Entralink não
  foram confirmados pela busca. Representado: os dois rios, as duas baías, Castelia e a Skyarrow,
  Resort do Deserto, Montanha Twist com neve no alto, Torre Dragonspiral e charneca, Abismo Gigante
  a nordeste (memória), Montanha Reversa, Floresta Branca e Pinwheel.
- **Kalos.** Visto: estrela de cinco pontas com Lumiose no centro-norte; três áreas (Central,
  Costa, Montanha); Torre da Maestria perto de Shalour; Floresta de Santalune no sul; Caverna
  Gelada perto de Dendemille. Badlands e Baía Azure não foram confirmados. Representado: a estrela,
  Lumiose com a Torre Prisma, Torre da Maestria na ponta norte, neve em Dendemille (nordeste) e em
  Snowbelle (sudeste) com bordas de ruído, Badlands com mesas, serra do leste, falésias do oeste,
  pedras de Geosenge, Santalune, rio e recifes da Baía Azure (posições: memória).
- **Alola.** Visto: Melemele a noroeste, Akala a nordeste, Ula'ula a sudeste, Poni a sudoeste,
  Paraíso Aether artificial no centro. Representado: as quatro ilhas nessa disposição, Vulcão Wela
  e selva em Akala, Monte Lanakila nevado, Hokulani e Deserto Haina em Ula'ula, cânion em Poni,
  plataforma branca do Aether (marcos por ilha: memória).
- **Galar.** Visto: Wild Area no centro, de sul a norte; Isle of Armor a leste, sem neve; Crown
  Tundra nevada no extremo sul. Circhester e Wyndon não foram confirmados. Representado: forma
  comprida, norte nevado com serra (memória), Wyndon na ponta norte, Hammerlocke, lagos e campos
  secos da Wild Area, Glimwood, Stow-on-Side, lavouras do sul, Slumbering Weald, Isle of Armor com
  selva e praia, Crown Tundra com serra, taiga, lago congelado e a Árvore Dyna.
- **Paldea.** Visto: Grande Cratera no centro, cercada de montanhas e pelas quatro províncias;
  Monte Glaseado nevado ao norte; Deserto de Asado a oeste; Lago Casseroya na Província Norte, do
  lado oeste; Tagtree Thicket (mata densa); costa e praias a leste; Artazon dos girassóis;
  Mesagoza a maior cidade. Representado: cratera com mar de nuvens e cristais, Glaseado, Casseroya
  a noroeste, Asado com dunas, Trilha Socarrat rochosa, Tagtree e bambuzal a nordeste, girassóis,
  olivais e planalto de Alfornada a sudoeste, campos do sul, farol do Caminho Poco.

Terras sem pino (Ransei, Orre, Holon, continente frio do nordeste, Oblivia, Ilhas Laranja, Sevii,
Decolore) continuam, menores ou com menos marcos.

## Critérios de aceite

| Critério | Situação |
|---|---|
| Nenhuma estrada, rota tracejada ou ponto genérico de cidade | Conferido nas capturas |
| Montanhas em cordilheiras, com silhuetas variadas e luz de um lado | Conferido com zoom em todas as regiões |
| Neve de Sinnoh e Kalos sem trecho reto | Conferido com zoom |
| Paldea com vários biomas | Conferido com zoom |
| Cada pino sobre a sua região | Conferido em `docs/world-map/tela-jogo.png`; o script falha se um pino cair na água |
| Neve não cai na regra de água; só lava na regra de lava | Auditoria automática por cor a cada geração. **Não** conferido com o jogo em movimento |
| `kanto_map.png` inalterado | Comparado byte a byte (md5 `033e42a2…`) |
| Geração determinística | Duas execuções, mesmo md5 de `world_map.png` |
| Checks da área | `tools/run_checks.sh regions world map`: 5 checks, 0 falhas |

## Capturas

- `docs/world-map/antes-2x.png` e `docs/world-map/depois-2x.png`: a textura a 2×.
- `docs/world-map/tela-jogo-antes.png` e `docs/world-map/tela-jogo.png`: tela real, com shader,
  moldura e pinos (`tools/capture_world_map.gd`).

## Ficou aquém

- As placas dos pinos ainda cobrem uma faixa de cada região (sul de Galar e de Kalos, centro de
  Unova). Resolver de vez pede mexer na tela, que ficou fora do escopo.
- Marcos de 3 a 9 px (Castelia, Wyndon, Hammerlocke, Silph) são pouco legíveis a 2×.
- Hoenn e as ilhas de Alola são pequenas; cabem só os marcos principais.
- Sem medição de desempenho: é uma textura estática do mesmo tamanho, o shader não mudou.
