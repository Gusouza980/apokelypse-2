# Pico de ~80–90 ms após subida de nível (investigação)

## Pedido original

Investigar e, se der, eliminar o pico de 80–90 ms num quadro, 4 quadros depois de o jogo pausar
numa subida de nível. Ele apareceu na verificação da fatia da HUD de subida de nível
(`2026-12-01-hud-subida-de-nivel.md`, T5): quadros 244, 484 e 534.

## Resultado

- **O pico de 80–90 ms não é do jogo. É da própria sonda de medição.** A sonda da T5 tirava uma
  captura de tela (`play_0..2.png`) 4 quadros depois de cada tela aberta. Isso explica os três
  picos.
- **Achado real, menor:** quando um golpe novo aparece pela primeira vez, o GL compila o shader da
  camada dele no FireFx. Com cache frio, isso dá um tranco de até ~174 ms no meio da partida.
  **Corrigido:** o FireFx agora aquece as camadas no carregamento.

## Fora de escopo

- Aquecer os shaders de outros sistemas (tiros, áreas, partículas). Nesta reprodução, só a camada
  do FireFx compilou no meio da partida.
- Esconder o custo do primeiro carregamento com cache frio atrás de uma tela de "carregando".

## Reprodução

Sonda temporária (`tools/probe_spike.gd`, já apagada), mesma da T5:
- `slice_clearing.tscn` com `RunConfig.dex = 1`, `Rng.fixed_seed = 7` e `dev_god`;
- `add_xp(xp_for(level) * 2.2)` a cada 240 quadros;
- escolhas pelas teclas 1, 2, 3, 50 quadros depois de a tela abrir;
- janela, `--fixed-fps 60`, com vsync;
- tempo entre chamadas de `_process`, medido com `Time.get_ticks_usec()`.

Sem captura de tela, nenhum quadro passa de 25 ms (duas rodadas). As cartas são as mesmas:
`toxic`, `toxic-spikes`, `poison-sting` e depois `def`, `rgn`, `xp`.

**Cuidado:** `Performance.TIME_PROCESS` só é atualizado uma vez por segundo. Lido a cada quadro,
ele repete o mesmo número (110,1 ms por dezenas de quadros, por exemplo). Não serve para achar
pico de um quadro. Meça o tempo entre quadros com relógio próprio.

## Causa 1: captura de tela da sonda (o pico relatado)

Mesma sonda, agora com captura 4 quadros depois de abrir (o que a T5 fazia):

| quadro | `get_image()` | `save_png()` | quadro seguinte |
|---|---|---|---|
| 244 | 20,0 / 20,5 ms | 66,7 / 66,9 ms | 87,9 / 88,4 ms |
| 484 | 19,1 / 19,1 ms | 66,1 / 66,1 ms | 86,1 / 86,1 ms |

- Os números são de duas rodadas.
- Bate com os 80–90 ms e com os quadros 244 e 484. O 534 é a terceira captura, depois da escolha.
- `get_image()` espera a GPU. `save_png()` comprime e grava em disco.
- **Nada a corrigir no jogo.** Em sondas de quadro, não capture tela nos quadros medidos.

## Causa 2: shader compilado no primeiro uso de um golpe (corrigido)

- O FireFx (`scripts/fire_fx.gd`) tem 22 camadas `MultiMeshInstance2D`, cada uma com um shader.
- Até agora, uma camada ficava invisível até o primeiro efeito dela. No GL Compatibility, o
  programa só é compilado no primeiro desenho.
- O primeiro Tóxico, escolhido no quadro 290, compilava o shader de veneno no quadro 292.
- O `shader_cache` do Godot registrou um único `CanvasShaderGLES3` novo nesse momento.

Para simular cache frio:
- cache do Godot vazio: `XDG_DATA_HOME` numa pasta temporária, sem tocar no `save.json` nem no
  `settings.cfg` do usuário;
- cache do driver NVIDIA desligado: `__GL_SHADER_DISK_CACHE=0`.

**Correção:**
- No `_ready`, toda camada nasce visível, com 1 instância zerada (quad de tamanho zero, nada
  aparece).
- Depois de 2 quadros, o `_process` esconde as camadas.
- O FireFx nasce no quadro 1 da partida, então a compilação cai no carregamento.

**Medido** com a sonda sem captura, com vsync, em uma RTX 3050 Laptop no Linux (tempo do quadro em ms):

| caso | antes: quadro 2 | antes: quadro 292 | depois: quadro 2 | depois: quadro 292 |
|---|---|---|---|---|
| caches frios (Godot + driver) | 3978 | **174** | 5012 | 16,7 (normal) |
| só o cache do driver frio | — | 44–45 | — | 16,7 (normal) |
| caches quentes (×2) | 115 / 108 | 16,7 | 136 / 136 | 16,7 |

Rodadas a mais, sem tabela: com caches frios, antes houve 178 e 173 ms no quadro 292; depois, nenhum
quadro passou de 25 ms após o quadro 4 (duas rodadas).

**Troca, intencional:**
- No meio da partida, o tranco de até ~174 ms por shader some. Isso vale para a primeira partida
  depois de instalar, atualizar o driver ou o Godot, ou editar um shader.
- Em troca, o carregamento fica ~1 s mais lento com cache frio e ~25 ms mais lento com cache
  quente.
- No carregamento ninguém está jogando. No meio da horda, um tranco pode custar a run.

**Estresse** (`stress_horde.tscn`, `--fixed-fps 60`, sem vsync, 2 rodadas):

| | média | p95 | p99 | nós | kills |
|---|---|---|---|---|---|
| antes | 5,12 / 5,17 ms | 8,93 / 8,61 | 10,91 / 11,20 | 1015 | 675 |
| depois | 5,08 / 5,26 ms | 8,53 / 9,15 | 10,68 / 11,25 | 1015 | 675 |

A simulação é idêntica (mesmos nós, kills e nível), e o custo no regime não muda: a camada vazia
continua saindo cedo do `_tick`.

## Critérios de aceite

- [x] Causa do pico relatado identificada, com números: captura de tela da sonda.
- [x] Pico real do primeiro uso de golpe eliminado no meio da partida, medido antes e depois.
- [x] Cena de estresse sem mudança de simulação nem de custo.
- [x] Checks `tools/check_*.gd` passando (ver abaixo).
- [x] Sonda temporária apagada.

## Não verificado

- Outros golpes e tipos além do Tóxico. O aquecimento cobre as 22 camadas do FireFx, mas
  outros sistemas com shader próprio (`shot_system`, `area_system`, `fx_particles`, `horde_render`)
  podem ter o mesmo tranco no primeiro uso. Medir antes de aquecer também esses.
- GPUs fora da NVIDIA (Mesa e Intel têm cache próprio, e o tempo de compilação muda).
