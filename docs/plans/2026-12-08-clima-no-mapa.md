# Plano: clima no mapa (neve, seca, areia, chuva e névoa no cenário) e +10% de andar na Tempestade de Areia

- Data: 2026-12-08
- Estado: **concluída (2026-12-08)**; ver Registro
- Fatia anterior: `2026-12-08-clima.md` (W1 a W4 concluídas; o +10% de Terra/Pedra/Aço tinha ficado de fora)

## Pedido original (dono)

1. Buff de +10% de velocidade de movimento para Pokémon dos tipos Terra, Pedra e Aço (jogador/aliados), com os mesmos
   números e condições do web (`js/systems/weather.js`; tempestade de areia), dado em `data/` e check dedicado.
2. Efeitos de clima **no mapa** (além das poças da chuva, que já existem, no mesmo esquema de passada no chão em
   coordenadas de mundo, sob os sprites): neve acumulando nas árvores e no chão; sol forte secando a vegetação (tom
   amarelado, transição gradual); tempestade de areia sujando o mapa (véu de areia, manchas, grãos); névoa que atrapalha
   a visão (inimigos comuns longe do jogador somem ou esmaecem; chefes, elites e HUD continuam visíveis; determinístico e
   barato, em lote) e outras ideias coerentes. Transições graduais (acumula/seca ao longo de segundos) e volta ao normal
   quando o clima passa.
3. Medição com `scenes/stress_horde.tscn --fixed-fps 60`, antes e depois, duas rodadas.
4. Checks novos e `tools/run_checks.sh weather` (+ áreas tocadas), sem a suíte inteira.

## Resultado visível ao jogador

- **Nevada**: o chão vai embranquecendo em manchas ao longo de ~24 s (as bordas das manchas em pontilhado), o topo dos
  muros e das copas pega neve primeiro (chapéu de neve), o miolo das copas fica verde com flocos, o capim e as flores
  ganham ponta branca; cristais piscam na neve. Ao passar, derrete em ~14 s.
- **Sol abrasador**: grama, capim e folhas secam em manchas que se espalham (~30 s) para um tom de palha com 5 tons;
  a terra clareia e racha (rachaduras de 1 px). Volta ao verde em ~18 s.
- **Tempestade de areia**: véu ocre em faixas deitadas pelo vento, montinhos de areia com ondinhas no chão, grãos claros
  e escuros soltos; árvores e capim empoeirados (mais cinzentos). Assenta em ~18 s, some em ~12 s.
- **Chuva** (ideia nova): o chão e as folhas molhados escurecem e esfriam em manchas (~10 s), além das poças que já
  existiam; secam em ~16 s depois da chuva.
- **Névoa** (gameplay): os inimigos **comuns** (horda em lote) ficam nítidos até ~210 px do jogador e viram vulto cinza
  pontilhado até ~380 px (alfa mínimo 0,1); longe, a barra de vida e o losango de apoio deles também somem. Elites,
  chefes e legendários (nós) e a HUD não mudam. Entra em ~4 s e sai em ~3 s.
- **Tempestade de Areia (golpe)**: quem é Terra, Pedra ou Aço (jogador e companheiros) anda **+10%** enquanto dura o
  golpe (20 s no nível 1, como no web).

## Fora de escopo

- Pegadas na neve, folhas secas caindo, poças evaporando no sol, gelo na borda da água, orvalho depois da névoa, poeira
  levantada pelos passos na areia (ideias para depois; ver abaixo).
- Névoa sobre projéteis inimigos, sombras dos inimigos e números de dano (o pedido fala dos inimigos; projétil inimigo
  escondido seria injusto).
- Mudar o desenho do clima no céu (`weather_fx.gd` / `weather_fx.gdshader`): continua igual (outro agente mexe no som).
- Som.

## Contexto do jogo web

- `js/systems/combat-ground.js:177-185` (`sandstorm`): lançar **Tormenta Arena** (`sandstorm-ground`) põe o clima de
  areia (`Weather.ensure('sand', dur)`) e, **se o jogador é Terra, Pedra ou Aço**, `pl.sandT = max(pl.sandT, dur)`
  (`dur = m.dur || 20`). `:141`: `sandT -= dt` por quadro.
- `js/entities/player.js:237`: `if (this.sandT > 0) out *= 1.10;` na velocidade de andar.
- `js/systems/weather.js:67` (`speedFor`): o clima sorteado só mexe na velocidade com a neve (−10% a quem não é Gelo);
  **a areia sorteada não dá velocidade** no web. O +10% vem só do golpe.
- `data/moves.json` (port) `sandstorm-ground`: `dur` 20, `cd` 40, melhorias `+25% de duração` ×2.
- Visual do web: só tinte e vinheta (`game.js:1537-1554`; névoa = vinheta clara de `min(w,h)·0,32` a `max(w,h)·0,62`
  com alfa 0,45). Não há marca no chão nem esmaecimento de inimigo: o visual do mapa e a névoa por distância são
  **desvio intencional** (decisão 3 do dono na fatia do clima: visual mais forte que o web).

## Desvios documentados

1. **Companheiros**: o web só tem o jogador (`pl.sandT`). No port o lançamento liga um relógio do time
   (`Weather.sand_boost_t`) e cada membro (jogador e companheiros) confere os próprios tipos. Lançado por um
   companheiro (os potenciadores dele lançam no próprio `Buffs`), vale igual.
2. O relógio do bônus não zera quando o clima acaba (como `sandT` no web); zera no começo da run.
3. Névoa como mecânica de visão (o web só fecha a vinheta).

## Passos

| Etapa | O que entrega |
|---|---|
| 1 dados | `data/weather.json`: `sand_speed` 0,1, `sand_speed_types` [ground, rock, steel] e o bloco `map` (tempos de entrada/saída de cada marca, raios e alfa mínimo da névoa) |
| 2 velocidade | `Weather.boost_sand`, `Weather.sand_speed_of(a, b)`, `sand_boost_t` contado pelo `WeatherRun`; `Buffs.cast` liga no lançamento; `Charmander.speed_now` e `RunAlly.speed_now` multiplicam |
| 3 marcas | `scripts/weather_map.gd` (`WeatherMap`, filho do `ClearingMap`): 4 marcas (neve, seca, areia, molhado) que andam para `Weather.lvl` do clima delas em `*_in`/`*_out` s; uniforme `wx_look` só quando muda (≥ 1/512). `sc_weather()` em `scenery_common.gdshaderinc`, chamada por `terrain.gdshader` (chão e muro, água fora), `tree_sway.gdshader` (topo exposto pelo alfa 1–2 px acima) e `scenery_deco.gdshader` (capim e flores) |
| 4 névoa | `horde_sheet.gdshader`: `wx_fog` (centro, força) e `wx_fog_r` (perto, longe, alfa mínimo): cor puxada para cinza e alfa em 4 degraus pontilhados (Bayer na grade de 2 px). `HordeRender` pula barra de vida e losango de quem está além do raio longe (`WeatherMap.fogged`) |
| 5 medição e checks | `check_weather_map`, capturas, estresse (`--wxmap=0` para comparar) |

## Critérios de aceite

1. O +10% vem só do lançamento da Tempestade de Areia, dura `dur` s do golpe, vale a Terra, Pedra ou Aço (primeiro ou
   segundo tipo) do jogador e dos companheiros, não vale a outros tipos e não acaba junto com o clima.
2. Cada marca cresce no ritmo do data (1 s de neve = 1/24), assenta em 100% com o clima cheio, segue a intensidade
   (entrada e saída de 3 s) e volta a 0 no ritmo de saída quando o clima passa; só a marca do clima atual cresce.
3. Chão, árvores e decoração recebem a mesma marca; sem clima nenhum uniforme é mandado (o `WeatherMap` dorme).
4. Névoa: só a horda em lote esmaece longe do jogador; elites/chefes (nós) e HUD intactos; barras e losangos dos
   escondidos somem; volta ao normal quando a névoa passa.
5. Nada de nó por entidade, sem alocação nos laços da horda, shaders só com aritmética e `texture` (GL Compatibility),
   sem `BackBufferCopy` nem passada de tela cheia nova.
6. Estresse medido (duas rodadas) e registrado; `run_checks.sh weather` e áreas tocadas sem falhas.

## Outras ideias por clima (para fatias futuras)

- Neve: pegadas do jogador que somem com a neve nova; gelo fino na borda da água; respiração (vapor) dos Pokémon.
- Sol: folhas secas caindo das copas (GPUParticles2D no mundo); poças da chuva anterior evaporando; miragem no
  horizonte (já há `heat_haze.gdshader`).
- Areia: poeira levantada pelos passos e pelos golpes de chão; montinhos que crescem a favor do vento atrás das árvores.
- Chuva: lama nas trilhas de terra que respinga ao andar; gotas pingando das copas depois que a chuva passa.
- Névoa: orvalho brilhando no capim quando a névoa passa; a luz dos golpes de Fogo/Elétrico abrindo a névoa por um
  instante em volta do impacto.

## Registro

- 2026-12-08 **Feita**. Arquivos: `data/weather.json` (`sand_speed`, `sand_speed_types`, bloco `map`),
  `scripts/weather.gd` (`sand_boost_t`, `boost_sand`, `sand_speed_of`), `scripts/weather_run.gd` (conta o relógio; zera
  no começo da run), `scripts/buffs.gd` (lançamento da Tempestade liga o bônus), `scripts/charmander.gd` e
  `scripts/run_ally.gd` (`speed_now`), `scripts/weather_map.gd` (novo, `WeatherMap`), `scripts/clearing_map.gd` (cria o
  `WeatherMap`, liga chão/árvores/decoração, `use_weather_fog`), `scripts/horde_render.gd` (liga a névoa; barra e
  losango de quem está no escuro somem), `shaders/scenery_common.gdshaderinc` (`wx_look`, `sc_weather`),
  `shaders/terrain.gdshader`, `shaders/tree_sway.gdshader`, `shaders/scenery_deco.gdshader`,
  `shaders/horde_sheet.gdshader` (névoa), `scripts/stress_horde.gd` (`--weather` assenta as marcas na hora;
  `--wxmap=0` tira o `WeatherMap` para medir), `tools/check_weather_map.gd`, `tools/capture_weather_map.gd`.
  `weather_fx.gd` e `weather_fx.gdshader` não foram tocados.
- Checks: `check_weather_map` OK (conferido que falha com `snow_out` errado). `run_checks.sh weather buffs allies horde
  world` 17/17; `dark_t6 moves_t2_syn pedra_t4 dragao_t2 shot_block moves_t5b moves_t5_evo specials_p2 elite_ui hud_run`
  10/10. Suíte inteira não rodada (pedido).
- Capturas: `docs/clima-no-mapa.png` (sem clima; neve, sol, areia e chuva no meio e assentados; névoa cheia), conferidas
  quadro a quadro em 1920×1080: neve com chapéu nas copas e miolo verde, palha com 5 tons e terra rachada, montinhos de
  areia com ondinhas e grãos, chão molhado escuro sob as poças, horda longe virando vulto na névoa com o centro nítido.
- Estresse (`stress_horde.tscn --fixed-fps 60 --disable-vsync`, `__GL_SYNC_TO_VBLANK=0`, 1000 inimigos, `--horde=1
  --cast=1`, 1280×720, RTX 3050 Laptop, intercalado, 2 rodadas; "antes" = `--wxmap=0`, mesma build sem as marcas, com
  `--weather` no máximo). Mortes iguais nos pares (determinístico); nós +1 (o `WeatherMap`). avg ms antes → depois:

  | Clima | Rodada 1 | Rodada 2 |
  |---|---|---|
  | neve | 14,51 → 16,09 | 14,28 → 14,32 |
  | sol | 15,53 → 15,56 | 15,06 → 15,26 |
  | areia | 14,02 → 14,16 | 13,67 → 13,98 |
  | chuva | 10,28 → 10,00 | 10,30 → 10,26 |
  | névoa | 13,76 → 13,95 | 14,35 → 13,95 |
  | sem clima (só depois) | 15,49 | 13,98 |

  Diferenças dentro do ruído entre rodadas (~1,5 ms; o 16,09 da neve na rodada 1 não se repetiu: 14,32). Custo do clima
  no mapa ≤ ~0,3 ms. Os números absolutos estão ~2 ms acima da W4 (12,1–12,75) também sem clima: a máquina estava
  dividida com outros agentes nesta medição; comparar só dentro desta tabela. Chuva mata muito menos (1419), daí o tempo
  menor (efeito do Fogo ×0,5, já da fatia anterior). Nós variam +22 entre rodadas nos dois modos igualmente.
- Não verificado: a névoa e as marcas numa run real de ponta a ponta (só cena de estresse e checks); o bônus de
  andar lançado por um companheiro em jogo (o check cobre o `speed_now` do companheiro e o `Buffs.cast`); camp e outras
  cenas sem `ClearingMap` ficam sem marca (uniforme padrão 0).
