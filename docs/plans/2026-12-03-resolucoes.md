# Plano: opções de resolução, preenchendo a tela

- Data: 2026-12-03
- Estado: implementado e verificado (ver "Resultado" no fim); falta o teste do dono no jogo.

## Contexto

Pedido do dono: "adicionar ao jogo a opção de outras resoluções; hoje temos apenas uma; gostaria das mais comuns".
Decisão do dono: em telas que não são 16:9, **preencher a tela** (sem barras pretas).

Hoje (`project.godot`): base 1280 × 720, `stretch/mode="canvas_items"`, `scale_mode="integer"`. Com escala
inteira, a tela cheia em 1920 × 1080 mostra o jogo em 1280 × 720 com borda preta em volta (escala 1,5 vira 1).

Jogo web (`js/core/camera.js`, `_applyScale`): `escala = min(larguraCss / 1130, alturaCss / 618)`. Mundo visível
mínimo de 1130 × 618 px; o que sobra na outra direção mostra mais mapa. Portamos a mesma regra.

## Resultado visível ao jogador

- Em **Ajustes** (acampamento) e **Configurações** (menu de pausa) há a linha **Resolução**. Vale na hora e fica
  salva em `user://settings.cfg`.
- Lista: 1280×720, 1366×768, 1600×900, 1920×1080, 2560×1440, 3840×2160 (16:9); 1280×800, 1920×1200 (16:10);
  2560×1080, 3440×1440 (ultrawide). Só aparecem as que cabem no monitor.
- A resolução é o tamanho da janela. Em **tela cheia** o jogo usa a resolução nativa do monitor, e a linha fica
  desativada mostrando esse valor.
- O jogo preenche a janela de 4:3 a 21:9: HUD nas bordas, menus centralizados, mais mapa visível no eixo que sobra.

## Fora de escopo

Escala de renderização (renderizar menor e ampliar), V-Sync e limite de FPS, escolha de monitor, tamanho da HUD,
redesenho das telas para aproveitar o espaço extra, proporções além de 21:9 (32:9) ou abaixo de 4:3.

## O que o dono aceita com isso

- Em 1600×900 ou 1920×1080 a escala é fracionária (1,25 / 1,5): alguns pixels de arte da UI saem com largura
  desigual. Em 2560×1440 (2×) e 3840×2160 (3×) saem exatos. Na partida a câmera já usa zoom não inteiro (1,13).
- Em ultrawide vê-se mais mapa para os lados e, em 16:10 / 4:3, mais para cima e baixo. O anel de spawn acompanha
  a vista (como no web), então os inimigos nascem um pouco mais longe.

## Passos

**T0. Plano no repositório:** gravar este plano em `docs/plans/2026-12-03-resolucoes.md`.
Extrair o Godot 4.7.2 de `~/Downloads` para o scratchpad e rodar os `tools/check_*.gd` para ter a linha de base.
Medir `stress_horde` (1000 inimigos, `--fixed-fps 60`, duas vezes) **antes** de mudar o stretch.

**T1. Stretch e câmeras**
- `project.godot`: `window/stretch/aspect="expand"`, remover `scale_mode="integer"`.
- `scripts/camera_follow.gd`: `zoom = min(view.x / VIEW_W, view.y / MIN_VIEW_H)` com `MIN_VIEW_H = 618`;
  recalcular em `get_viewport().size_changed` (a resolução muda no menu de pausa).
- `scripts/atmosphere.gd`: a caixa do pólen (hoje 640×380 fixa) e o `visibility_rect` acompanham a vista.
- `scripts/camp_scene.gd`: trocar `VIEW_HALF` e `PANEL_LEFT` fixos por valores da vista (`_free_view`);
  refazer `focus(_focus, true)` no `size_changed`.
- Conferir sem alterar, salvo se a captura mostrar problema: `easy_phase._outer_radius` e `shot_system._view_rect`
  (já usam a vista), `rift_arena` (fundo de 2800×2800, suficiente), mapa do acampamento (2048×1280).

**T2. Telas com posições fixas**
- `scripts/camp_menu.gd`: barra e rodapé com largura total (rodapé preso embaixo), abas no centro, botão
  Ajustes e painéis (`PANEL_RECT`) presos à direita; painéis altos esticam com a altura.
- `scripts/title_screen.gd`: a `Moldura` (Pokédex, gacha, tenda) centralizada por âncoras, como o `_stage` de
  `scripts/loading_scene.gd`.
- `scripts/pause_menu.gd` e `scripts/ally_compare.gd`: o `_stage` passa de tela cheia a palco de 1280×720
  centralizado (o escurecimento continua na tela toda), para o quadro não deformar.
- `scripts/mewtwo_intro.gd`: `_ui()` usa `min(size.x / 1280, size.y / 720)`.
- Já se adaptam (só conferir nas capturas): peças da HUD (`hud_*.gd`, ancoradas), `level_ui`, `run_end_ui`,
  `loading_scene`, `capture_cine`, `evolve_cine`, `rift_hud`.

**T3. Ajuste de resolução**
- `scripts/game_settings.gd` (hoje só booleanos): lista `RESOLUTIONS: Array[Vector2i]`, valor `resolution`
  salvo como `Vector2i`, `get_resolution()`, `set_resolution()`, `available_resolutions()` (filtra por
  `DisplayServer.screen_get_size`). Aplicar = `window_set_size` e centralizar no monitor atual; se for igual ao
  tamanho do monitor, janela sem borda. Nada em headless. **Sem valor salvo, não mexe na janela** (preserva
  `--resolution` das ferramentas). Valor salvo que não cabe no monitor atual cai para o maior que cabe.
  Voltar da tela cheia reaplica a resolução.
- Linha seletora `‹ 1600 × 900 ›` (clique/Enter avança e dá a volta) em `camp_menu._build_settings` e em
  `pause_page_settings.build`, nos estilos de `_toggle` / `PauseTabs.row_button`; incluída em `items()` para o
  teclado/controle; escuta `changed` para refletir a tela cheia.
- `scripts/stress_horde.gd`: ignorar os ajustes de janela de quem joga (forçar janela) e aceitar `--size=LxA`,
  para a medição continuar reproduzível.

**T4. Verificação** (abaixo) e registro dos números no plano.

## Verificação

- `tools/check_resolution.gd` (novo, headless): lista filtrada, gravação e leitura do arquivo de ajustes de
  teste (padrão de `check_camp_t6.gd`), zoom da câmera em 1280×720, 1280×800, 1280×960 e 1720×720 (mundo visível
  nunca menor que 1130×618), linha presente nos dois menus.
- Todos os `tools/check_*.gd` comparados com a linha de base.
- `tools/capture_resolutions.gd` (novo): capturas em 1280×720, 1280×800, 1280×960, 1720×720 e 1920×1080 de
  acampamento (cada aba), Pokédex, gacha, tenda, loading, partida com HUD, subida de nível, pausa, comparação de
  companheiro, fim de run, fenda, entrada do Mewtwo, evolução e captura. Olhar cada uma.
- Teste manual no jogo exportado/rodando: trocar resolução e tela cheia no acampamento e na pausa, reabrir o
  jogo e conferir que ficou salvo.
- Desempenho: `stress_horde` antes/depois em 1280×720 e 1920×1080, `--fixed-fps 60`, `--disable-vsync`,
  `__GL_SYNC_TO_VBLANK=0`, duas vezes cada.

**Limite:** o monitor local é 1920×1080; 2560×1440, 3440×1440 e 4K não dá para ver nem medir aqui. A proporção
deles é coberta pelas capturas menores; o custo em FPS fica sem verificação.

## Critérios de aceite

1. Tela cheia em 1920×1080 preenche o monitor, sem borda.
2. A linha Resolução aparece nos dois menus, muda a janela na hora e persiste entre execuções.
3. Em 16:10, 4:3 e 21:9 não há barra preta, peça cortada, sobreposta ou fora da tela.
4. Em 16:9 o enquadramento é o mesmo de hoje.
5. Scripts carregam sem erro no Godot 4.7 e os checks que passavam continuam passando.
6. Números de desempenho registrados; 60 FPS mantidos em 1920×1080 na cena de estresse (se não, reportar).

## Resultado

### Desvios do plano
- **Resolução igual ao monitor** vai em tela cheia (não em janela sem borda): no X11 daqui, uma janela de 1920×1080
  é cortada para 1040 de altura pela barra do sistema. A linha segue ativa para trocar, com o texto
  "Do monitor: ocupa a tela toda."
- A janela é ajustada pela `Window` (não pelo `DisplayServer`), para a vista acompanhar o novo tamanho.
- Em headless a janela nasce com 64×64; com a proporção livre a vista ficava quadrada e quebrava três checks.
  `GameSettings` fixa 1280×720 em headless.
- `camera_follow.gd` ganhou `zoom_for(view)`, usado também por `atmosphere.gd` e `mewtwo_intro.gd`.
- `camp_scene.gd` não precisou refazer o foco no `size_changed`: posição e zoom não dependem da vista.
- `camp_menu.gd` e `loading_scene.gd` usavam `set_anchors_preset` no próprio `_ready` (ficavam com tamanho 0).
- `UiStyle.stage()` é o palco de 1280×720 usado pelo título, pausa e comparação.

### Verificação
- Todos os `tools/check_*.gd` passam (inclui o novo `check_resolution.gd`).
- Capturas (`tools/capture_resolutions.gd`) em 1280×720, 1280×800, 1280×960, 1720×720 e 1920×1080, olhadas em
  1280×960 e 1720×720 (todas) e em amostras das demais. Sem barra preta nem peça cortada por causa da mudança.
  As faixas pretas da entrada do Mewtwo são o enquadramento de cinema que já existia. A dica "Z C POKÉMON" da Tenda
  passa da borda do quadro também em 1280×720 (já era assim pelo layout; não mexido).
- Janela real (X11): troca entre resoluções, tela cheia liga/desliga voltando ao tamanho escolhido, e leitura do
  ajuste salvo ao abrir.

### Desempenho (`stress_horde`, 1000 inimigos, `--fixed-fps 60`, RTX 3050 Laptop; ms por quadro)

| Janela | antes: média / p95 | depois: média / p95 |
| --- | --- | --- |
| 1280×720 | 10,38–10,53 / 16,3–16,5 | 10,08–11,45 / 15,6–17,9 (5 execuções) |
| Tela cheia 1920×1080 | 10,28–10,30 / 16,1–16,3 (com borda) | 10,18–10,80 / 15,7–16,8 (5 execuções) |
| 1720×720 | — | 11,35–11,43 / 17,7–18,2 |
| 1280×960 | — | 10,52–10,62 / 16,4–16,8 |

Mortes iguais (8245) em todos os casos. 60 FPS na média; o p95 passa um pouco de 16,7 ms em parte das execuções,
como já acontecia perto do limite antes.

### Não verificado
- 2560×1440, 3440×1440 e 4K (o monitor local é 1920×1080).
- Clique à mão nos menus do jogo rodando e o build exportado em `Releases/` (não foi regerado).
- Windows.
