# Ataques sorteados dos Pokémon dos líderes de ginásio

## Pedido original
Os Pokémon dos líderes usam quase só tiros. Querem golpes sorteados entre os dos tipos do Pokémon (dois tipos sorteiam dos
dois; golpes Normal só em quem tem o tipo Normal), com o nível sorteado também. **Todo ataque tem aviso antes** (ex.: Hidro
Bomba marca a área que vai acertar), breve, para o jogador desviar por reflexo.

## Resultado visível ao jogador
- Cada Pokémon do líder entra com 3 golpes sorteados (o ás, 4: o último só em fúria) dos tipos dele.
- Cada lançamento tem um nível de 1 a 5 (mais forte e maior no nível alto; o ás sorteia mais alto que o primeiro da equipe).
- Todo golpe marca no chão o que vai acertar (linha, cone, círculo, anel, nuvem de círculos) por ~0,5–0,9 s; só fere depois.
- O jogador sempre pode escapar: o aviso não fere e a área é visível.

## Fora de escopo
Golpes de apoio (`buff`), clima/terreno do golpe, mudar a arena, vida/velocidade/toque dos Pokémon, lendários.

## Contexto
- Antes: `data/gyms.json` listava por Pokémon ataques `fan`/`ring`/`dash` (tiros em lote, `GymMon`); só a investida avisava.
- Reaproveita `LegendHazards` (perigos com aviso: linha, círculo, cone, anel, bola; plano dos lendários) e o aviso da
  investida do corpo (`dash`). Não é massa (≤ ~30 perigos ao mesmo tempo).
- Tipos do Pokémon: `data/pokedex.json` (`types`). Golpes e nomes: `data/moves.json`.

## Desenho
- `data/gym_moves.json`: `levels` (dano, +quantidade, tamanho e aviso por nível 1–5), `member_levels` (faixa de nível por posição
  na equipe) e `types.<tipo>` = lista de golpes `{id, pattern, tele, k, ...}`. O `id` é o do `moves.json` (nome em português).
- Padrões (mesmas primitivas dos lendários): `fan` (linhas mirando), `beam` (linha larga que acompanha a mira), `cone`,
  `burst` (círculos onde o jogador está), `rain` (círculos espalhados em volta do jogador), `nova` (anel com abertura),
  `pulse` (círculo no corpo), `mines` (zonas que ficam), `vortex` (zona que puxa), `quake` (fila de círculos do corpo ao
  jogador), `spin` (linhas girando), `homing` (bolas que seguem), `dash` (investida do corpo, aviso na pista).
- `gyms.json`: cada Pokémon troca `attacks` por `moves: {slots, every, dmg}` (cadência e dano-base antigos).
- `GymMon` sorteia o repertório ao entrar (RNG `Rng.elite`, sem repetir golpe) e o nível a cada lançamento; um golpe por vez,
  sem repetir o último; fúria: recarga × `rage_cd_k`, +`rage_extra` na quantidade, libera o golpe `rage_only`.
- Poison (clones): `mimic` repete o golpe do ponto do clone (todos os padrões que saem de um ponto).

## Passos
1. Dados (`gym_moves.json`, migração do `gyms.json`) e `Gyms` (carrega uma vez, sorteio tipado).
2. `LegendHazards`: origem/tipo do dano configuráveis. `GymMon`: lançar padrões, investida, mimic.
3. Adaptar as arenas e os checks de ginásio; check novo `check_gym_moves`.
4. Visual (subagente): estilo por tipo dos perigos de ginásio, em partículas de pixel (sem áreas cheias sobre os sprites).
5. Medir desempenho e rodar a suíte.

## Critérios de aceite
- Normal só em quem tem Normal; golpes só dos tipos do Pokémon; repertório e nível variam com a seed e repetem com a mesma.
- Todo perigo tem aviso ≥ 0,3 s (`tele`) antes de ferir; nenhum acerta no aviso.
- Checks de ginásio (K3, K5, K5b–g) seguem verdes; suíte completa verde.
- Custo do sistema dentro da meta (registrar abaixo).

## Visual e desempenho
- Cada perigo de ginásio leva a skin `LegendHazards.SK_GYM0 + tipo` (índice em `Journal.types`), posta por `GymMon._mark(i, ty)`
  com o tipo do golpe (o anel do Dugtrio, `ring_at`, usa o tipo do Pokémon). `LegendHazardArt` manda essas skins para a família
  nova `shaders/gym_hazard.gdshader` (6º canvas item; o aquecimento reconhece o nó `GymHazards*`); os lendários seguem nas
  famílias deles, sem mudança de desenho.
- Uma família só para os 18 tipos: cor base de `data/type_color.json` (uniforme `type_col`, convertida por nome de `Journal.types`
  para a ordem `GYM_STYLES`) + um acento fixo por tipo; motivo de pixel por tipo (brasa, gota/bolha, faísca em zigue-zague, folha,
  cristal, estrela de impacto, bolha roxa, torrão, fragmento, risco de vento, losango, inseto, fiapo, escama, fumaça com brilho
  vermelho, brilho de metal, brilho de fada, bolinha neutra) e assinatura do golpe (raios, ondas, correntes, rachaduras, fiapos,
  riscos, onda de choque).
- Aviso: contorno escuro com falhas + fio do tipo tracejado correndo, frente fina que mostra o tempo, pontilhado muito ralo que
  pulsa e poucos motivos à deriva; anel mostra o raio final, um fio que corre até ele e a abertura segura (verde); bola mostra o
  rumo. Golpe: grãos de 1 pixel de arte e motivos densos (nunca área cheia), contorno tracejado claro, assinatura do tipo.
- Capturas: `tools/capture_gym_moves.gd` (janela) → `docs/gym-moves/<tipo>.png` (12 padrões; aviso em cima, golpe embaixo).
- Medição (`--bench=1`, `--fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, 1280×720, RTX 3050 Laptop; pior caso =
  rain + mines + nova + spin + homing + quake no nível 5, 28–29 perigos ao mesmo tempo; 2 rodadas por caso):

| tipo | quadro visíveis (média / p95) | quadro escondidos (média / p95) | Δ médio | `_draw` médio / máx |
|---|---|---|---|---|
| fogo | 1,87 / 2,36 ms | 1,81 / 2,29 ms | +0,06 ms | 39 / 78 µs |
| elétrico | 1,88 / 2,44 ms | 1,83 / 3,74 ms | +0,05 ms | 39 / 127 µs |
| terra (rachaduras) | 1,90 / 2,37 ms | 1,83 / 2,55 ms | +0,07 ms | 40 / 101 µs |
| água | 1,88 / 2,40 ms | 1,81 / 2,25 ms | +0,07 ms | 39 / 222 µs |
| psíquico | 1,89 / 2,41 ms | 1,82 / 2,34 ms | +0,07 ms | 39 / 105 µs |
| inseto | 1,90 / 2,48 ms | 1,82 / 2,32 ms | +0,07 ms | 39 / 78 µs |

  Custo do desenho no pior caso ≈ 0,07 ms (meta < 0,6 ms). Picos de `max` (5–11 ms) aparecem com e sem os perigos (ruído da cena).
