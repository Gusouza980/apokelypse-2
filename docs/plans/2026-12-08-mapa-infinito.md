# Plano: mapa infinito

- Data: 2026-12-08 (executada em 2026-12-09)
- Estado: **concluída (2026-12-09)**, com as ressalvas do Registro
- Fatia anterior: `2026-12-08-clima-no-mapa.md`

## Pedido original (dono)

O web tem mapa "infinito" (o jogador anda para qualquer lado sem o mapa acabar) e o port não: hoje é um retângulo fixo de
128 × 96 tiles com muro na borda. Implementar o mapa infinito: terreno determinístico gerado por pedaço sob demanda,
texturas do shader em janela em volta do jogador, grade de tiro, decoração, baús/altares/fontes/armadilhas e atmosfera
por pedaço, radar e câmera sem limites, e tudo o que supunha "dentro do mapa" continuando válido. Dentro do retângulo
antigo, o mapa tem de ser idêntico ao atual. Sem regressão de desempenho; geração sem picos; memória com teto. Fenda/arena
fora de escopo.

## Resultado visível ao jogador

- O jogador anda para qualquer lado e o bosque continua (chão, muros, lagos, árvores, decoração, vaga-lumes, folhas,
  névoa dos lagos, baús, altares, fontes e armadilhas), sem muro de borda; a câmera não para mais na borda.
- O começo da run é o mesmo mapa de antes (mesma semente, mesmos tiles).
- Voltar a um lugar mostra o mesmo terreno; baú aberto e armadilha disparada não voltam; altar usado continua apagado.
- O radar do Mapa do tesouro funciona em qualquer lugar.
- Quem fica para trás da horda (a mais de 1400 px, ou 2,5 s fora da vista ficando para trás enquanto o jogador corre)
  volta a nascer à frente do jogador, como no web; sem isso a horda inteira ficaria para trás num mapa sem fim.

## Fora de escopo

- Fenda/arena (`rift_*`, `lab_arena`, jardim, estádios): continuam em coordenadas fixas perto da origem. A ida e a volta
  são teleportes, que agora refazem a janela do mapa de uma vez (pico de ~180 ms no quadro do teleporte, ver Registro).
- Biomas e troca de bioma do web (`setBiome`), pedras quebráveis e capim cortável do web.
- Acampamento (`camp_scene.gd`): mapa próprio, fechado, sem mudança (o shader de terreno ganhou o modo `wrap` e o
  acampamento continua no modo antigo).

## Contexto do jogo web (`/home/gustavo/Work/personal/apokelypse/js/world/world.js`)

- Pedaço de `N = 16` tiles (`world.js:31`), `CW = 512` px (`:33`); `MAX_IMAGES = 48`, `MAX_DATA = 400` (`:44`): cache de
  dados e de imagens com descarte do mais antigo (`chunkData` `:342-359`, `chunkImage` `:703-852`). Pinta até 2 pedaços
  por quadro (1 se o anterior passou de 12 ms) (`:46-47`, `noteFrame`).
- Terreno: função pura de `(tx, ty, seed)` (`terrainRaw`, `:318-325`): claro de 9 tiles; rampa `(d − 9)/8`; lago
  `fbm(tx/13, ty/13, seed+101) < 0,04 + 0,23·rampa`; muro `fbm(tx/8, ty/8, seed+202) > 1 − 0,27·rampa`. Sem borda.
- Peças por hash de tile (`placeProps`, `:369-438`): árvore `H(seed+404) < 0,07` no bosque (`fbm(/10, seed+505) > 0,6`)
  ou `0,006`, com os 8 vizinhos de chão e fora de 7 tiles; especiais por `H(seed+909)` < `trapHi` (altar < 0,0004,
  fonte < 0,0008, cadeado < 0,0011, armadilha) a mais de 12 tiles; baú `H(seed+404)` em (0,985; 0,992] e
  `H(seed+606) < 0,07·chestMul`. Peças quebradas guardadas em `broken` por tile (`:44`).
- Rezagados (`js/entities/enemy.js:1528-1541`, `LAG_T = 2.5` `:1456`): fora da vista (`d² > R²` com
  `R = outerRadius + 40` e fora da câmera + 60) e atrás do movimento (`dot(e − p, v) < −0,2·d·|v|`, `|v| > 40`) acumula
  tempo; com `> LAG_T` ou `d > 1400` volta à frente (`systems/spawner.js ahead:303-312`, ângulo da velocidade ± 0,9).

## Decisões e desvios (registrados)

1. **Cache de terreno com mapeamento direto, não LRU.** `WorldGen` guarda 32 × 32 vagas de pedaço endereçadas por
   `(cx mod 32, cy mod 32)` (`PackedByteArray`, 512 KB fixos), sem `Dictionary`. Dois pedaços só disputam vaga a
   16 384 px um do outro; o de fora é recalculado (mesmo resultado). Mais simples e mais rápido que LRU na consulta do
   laço quente (`terrain()` = 2 deslocamentos, 2 comparações e uma leitura).
2. **Hash rápido.** `PmdHash.unit` foi reescrito em aritmética de 64 bits com um só corte (16× mais rápido, ~0,14 µs),
   com os mesmos números (check compara com a versão antiga `unit_ref` em 20 000 amostras). Sem isso, gerar um pedaço
   custava ~15 ms.
3. **Janela única do mapa** (`clearing_map.gd`): 8 × 5 pedaços (4096 × 2560 px, a mesma área do mapa antigo, então a
   densidade de folhas/névoa/vaga-lumes não muda) centrada na câmera. Texturas de terreno e profundidade toroidais (o
   shader lê `tile mod tamanho`); a grade de tiro é re-ancorada (os dados deslizam ao andar um pedaço), para os leitores
   em lote (`ShotSystem`) seguirem com `shot_origin` + índice. Fora da janela a grade é **livre** (antes: muro de borda).
4. **Profundidade das árvores com linha codificada**: `ty mod 254 + 1`; o shader da horda recupera o `ty` absoluto pelo
   valor mais perto da linha do próprio pixel.
5. **Decoração por pedaço em jogo** (sem `data/baked_deco.bin`, que foi apagado; `WorldBake`, `bake_world` e
   `check_world_bake` só cuidam das árvores). Ordem de desenho: por linha de pedaços e por y dentro do pedaço (antes, y
   global); a diferença só aparece entre peças de pedaços vizinhos na horizontal que se encostam (capim de 32 px).
6. **Fluxo com orçamento** (`STREAM_USEC = 1500` µs por quadro): cada vaga é carimbada em 7 etapas (terreno+tiro+pontos
   da atmosfera, decoração em 4 partes, profundidade, árvores), cada uma ≤ ~0,75 ms; o orçamento é conferido entre
   etapas. Quando a fila esvazia, pré-gera o terreno da janela de onde a câmera estará em 1,5 s (+1 pedaço de folga).
   Teleporte (salto > 1 pedaço) refaz tudo no mesmo quadro.
7. **Árvores** continuam `Sprite2D` (y-sort com o jogador), agora num depósito: vaga que sai devolve as suas, vaga que
   entra reaproveita. A fenda esconde/mostra pela regra do véu (antes guardava a visibilidade de cada nó).
8. **Peças únicas** (`prop_stream.gd`): nós criados na entrada do pedaço e liberados na saída, em raio de 4 pedaços
   (ou o alcance do radar + 1), descarregando a +2; o que mudou (aberto/disparado, altar usado, carga da fonte) fica
   num `Dictionary` por tile durante a run. `ChestField`/`SpecialField` só ligam o tipo.
9. **Grade espacial da horda** com o tamanho antigo (4096 × 3072), re-centrada no jogador a cada tique.
   **Retângulo de culling** da horda: ±4·10⁷ px. **Obstacles**: máscara por hash de tile 256 × 256.
10. **Radar**: janela toroidal própria de `ceil(2·alcance/512) + 2` pedaços, pintada por pedaço com orçamento.
11. **Rezagados** portados para a horda em lote (`horde_system._stragglers`), usando o anel do `EasyPhase`
    (`EasyPhase.ring_point`, agora estático e compartilhado). Sem isso a horda não acompanharia o jogador.
12. Precisão: tudo em coordenadas de mundo até ~5·10⁵ px é seguro em float32 (o hash do shader é inteiro); a meta de
    aceite é 20 000+ px, testada até ~55 000 px.

## Passos

1. `WorldGen` por pedaço + hash rápido + check contra `walk_grid.bin`.
2. Janela do `ClearingMap` (texturas, chão que anda, profundidade, grade de tiro, árvores, decoração, atmosfera) com
   orçamento; shaders `terrain` (modo `wrap`) e `horde_sheet` (toroidal).
3. `PropStream` (baús, altares, fontes, armadilhas) com memória por tile.
4. Radar, câmera (sem limites no `.tscn`), grade e culling da horda, `Obstacles`, `ShotSystem` (fora = livre).
5. Rezagados da horda.
6. Checks (`check_infinite_map`) e ajustes dos que supunham o retângulo; capturas; medições.

## Critérios de aceite

- Jogador a 20 000+ px em cada direção sem muro de borda, sem erro, sem travar; terreno determinístico; flow field,
  baús/altares/armadilhas, radar e câmera funcionando longe.
- Dentro do retângulo antigo, mapa idêntico a `walk_grid.bin` (menos a borda de muro e o anel colado nela).
- Estresse sem regressão além do ruído; pior quadro da geração andando longe reportado.
- Memória estável (cache com teto, nós limitados).
- Capturas longe da origem em várias direções (`docs/mapa-infinito.png`), com clima.

## Registro

- **2026-12-09 — implementação.**
  - Arquivos: `scripts/world_gen.gd` (cache por pedaço, `chest_at`/`special_at`, `REF_HALF_*`), `scripts/pmd_hash.gd`
    (hash rápido + `unit_ref`), `scripts/clearing_map.gd` (janela), `scripts/scenery_deco.gd` (`tile`/`pack`/`apply`),
    `scripts/prop_stream.gd` (novo), `scripts/chest_field.gd`, `scripts/special_field.gd`, `scripts/atmosphere.gd`,
    `scripts/hud_radar.gd`, `shaders/radar_map.gdshader`, `shaders/terrain.gdshader` (`wrap`),
    `shaders/horde_sheet.gdshader`, `scripts/horde_system.gd` (grade re-centrada, rezagados), `scripts/horde_render.gd`,
    `scripts/spatial_grid.gd` (`recenter`), `scripts/obstacles.gd`, `scripts/shot_system.gd` (fora da grade = livre),
    `scripts/easy_phase.gd` (`class_name EasyPhase`, `ring_point` estático), `scripts/camera_follow.gd` e
    `scenes/slice_clearing.tscn` (sem limites de câmera), `scripts/world_bake.gd`, `tools/bake_world.gd`,
    `tools/check_world_bake.gd` (sem decoração assada; `data/baked_deco.bin` apagado), `scripts/stress_horde.gd`
    (`--walk=VX,VY`, `--at=X,Y`; a linha STRESS ganhou `stream_max`, `chunks` e `at`).
    `data/walk_grid.bin` ficou só como referência do check.
  - Custos medidos (headless/janela, RTX 3050 Laptop): gerar um pedaço de terreno 1,1–1,3 ms; carimbar uma vaga
    ~2,7 ms no total, em 7 etapas de no máximo ~0,75 ms (terreno 0,3; decoração 4 × 0,5; profundidade 0,15–0,2;
    árvores 0,1); subir a textura de profundidade (2048 × 1280 R8) 0,4 ms; deslizar a grade de tiro 0,26 ms; montar o
    buffer da decoração 0,35 ms. Teleporte (janela inteira de uma vez): ~180–190 ms no quadro.
  - **Estresse parado** (`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, `--count=1000
    --horde=1 --aim=auto`, 1280 × 720; "antes" = cópia do projeto de antes da fatia, intercalado). A máquina estava
    carregada (editor aberto e outro agente rodando checks): o primeiro par variou 16,1/18,8 (antes) contra
    20,7/12,7 ms (depois), ruído puro. Segundo par, mais calmo: antes 14,67 / 11,97 ms, depois 11,53 / 11,45 ms (p99
    20,3–20,7 contra 21,0–32,3). Mortes iguais em todas (8591, nível 30): a simulação não mudou. Nós 1871 → 2093
    (+222: árvores da janela inteira, antes só as a 980 px da câmera, e peças num raio maior). Draws iguais (240).
    Sem regressão mensurável.
  - **Estresse andando** (`--walk`, 60 s, 2 rodadas cada, determinístico: mesmas mortes e nós nas duas): leste
    350 px/s até x = 27 544: média 10,86 / 10,67 ms, p99 18,2 / 17,4, pior quadro 24,1 / 24,8 ms, **pior quadro do
    fluxo do mapa 4,1 / 3,7 ms**, 561 pedaços gerados, nós 1434 estáveis; noroeste 250 + 250 px/s até
    (−19 137, −19 137): 10,58 / 10,48 ms, p99 17,0 / 17,2, pior quadro 23,3 / 24,1, fluxo 3,5 / 3,8 ms, 744 pedaços,
    nós 1359. O pior quadro geral andando é o mesmo de parado (~24–28 ms, os picos da horda).
  - **Memória**: cache do terreno fixo (512 KB, conferido no check depois de milhares de pedaços), texturas da janela
    fixas, árvores num depósito (até 228 Sprite2D vivos no check, nós estáveis nas medições de 27 000 px), peças por
    raio (até 87 vivas no check). Cresce só o `Dictionary` de estado do `PropStream` (uma entrada por peça usada).
  - **Checks**: novo `tools/check_infinite_map.gd` (hash = `unit_ref` em 20 000 amostras; 0 tipos e 0 árvores
    diferentes de `walk_grid.bin`; terreno igual em outra ordem e depois de expulso do cache; cache fixo; terreno longe
    com chão, muro e água; em 5 pontos de 22 000 a 55 000 px da origem: câmera no jogador, janela pronta em volta, grade
    de tiro = muros, chão livre, flow field alcançando 2170–2834 tiles, radar pintando o tile do jogador, 4–18 baús e
    31–42 peças em 2600 px; baú aberto não volta; nós limitados). Ajustados: `check_collision` (profundidade
    toroidal), `check_horde` (retângulo de culling), `check_shot_block_t1` (procura dentro da janela),
    `check_specials_p2` (contagem de baús com cadeado variável; baú aberto sai do lugar), `check_chests_ui_b5` (horda
    parada: o inimigo a 2600 px seria trazido de volta como rezagado), `check_world_bake` (só árvores).
  - **Capturas**: `docs/mapa-infinito.png` (`tools/capture_infinite_map.gd`, janela 1280 × 720): origem, leste 24 000,
    oeste 26 000, norte 22 000, sudoeste (−18 000, 21 000) e sudeste (30 000, 30 000) com neve no mapa. Conferidas:
    terreno, muros, lagos, árvores, decoração, baú, altar e horda longe da origem; neve em chão, muros, copas e capim.
  - **Suíte inteira** (`tools/run_checks.sh`, 230 checks): 7 falhas, nenhuma desta fatia. `check_cards_ui_c4`,
    `check_chests_ui_b5` e `check_rarity_ui_r4` esperam 23 fichas na aba Treinador e acham 26 (`upgrades.gd`, mudado
    por outra sessão durante esta); `check_articuno_intro`, `check_mew_intro` e `check_moltres_intro` ("arena ficou")
    vêm da captura de lendários em andamento noutra sessão (`rift_system.gd` agora espera a `LegendCapture` antes de
    fechar a arena); `check_actives_a1` falhou só em paralelo e passa sozinho. Os checks das áreas tocadas (mapa,
    horda, colisão, tiro, baús, especiais, clima, radar, bake) passam.
  - **Não verificado**: jogo de verdade com teclado/controle andando longe (só `--walk` e teleportes); a fenda e o
    laboratório do Mewtwo partindo de longe da origem (são teleportes: o quadro da ida e o da volta custam ~180 ms de
    janela refeita, e a arena fica perto da origem); oclusão da horda pelas copas longe da origem só pelo check (a
    captura não deixa conclusivo); janelas muito largas (a margem horizontal da janela é 1792 px, a vertical 1024 px);
    custo das +222 árvores/peças no y-sort isolado (o par calmo do estresse não mostrou diferença).
  - **Riscos**: (1) rezagados é mecânica nova no port (do web): checks que põem inimigos da horda a mais de 1400 px do
    jogador com a horda rodando vão vê-los voltar (o `check_chests_ui_b5` precisou parar a horda); (2) fora da janela
    a grade de tiro é livre: tiro que vai além de ~1800/1000 px da câmera atravessa muros; (3) o teleporte longe custa
    um quadro de ~180 ms; (4) `PropStream` liga as peças com `refresh_now`, que recria tudo (chamado só no começo da
    run).
