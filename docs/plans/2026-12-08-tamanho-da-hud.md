# Tamanho da HUD (3 opções)

**Estado:** concluída (2026-12-08)

## Pedido original
"Estamos adicionando muita coisa, principalmente a tela. Com isso, a área visível está ficando cada vez mais prejudicada. Quero dar a opção do jogador de escolher entre 3 tamanhos de hud. A grande (que está hoje), a normal (um tamanho reduzido a de hoje) e a pequena (um tamanho mais reduzido ainda)."

## Resultado visível
- Nos ajustes (pausa e acampamento) uma linha "Tamanho da HUD" alterna Grande / Normal / Pequena; vale na hora e é lembrada (`user://settings.cfg`).
- Grande = como hoje (escala 1,0). **Normal = 0,8** e **Pequena = 0,64** (escolha minha; ajustável em `data/` ou constante única).
- Encolhe todas as peças da HUD da run (cartão, radar, aliados, relógio, chefes, elites, dock, ativos, itens, mega, clima, setas, aviso), sempre ancoradas ao canto/borda de origem, sem sobrepor umas às outras.

## Fora de escopo
Menus de tela cheia (pausa, acampamento, subida de nível, fim de run), números de dano, cinemáticas, efeitos de mundo (clima, vinheta do elite).

## Abordagem
Uma raiz `Control` em tela cheia dentro do SliceHud, com `scale = k` e `size = viewport / k`; as peças viram filhas dela, então âncoras e offsets seguem valendo sem mexer nas peças. Peças que leem `get_viewport_rect().size` (dock, radar, aliados, setas) passam a ler o tamanho virtual da raiz.

## Critérios de aceite
1. Três tamanhos selecionáveis e persistidos; Grande idêntico ao atual.
2. Em 1280×720 e 1920×1080, nos três tamanhos, nenhuma peça se sobrepõe nem sai da tela (captura dos três).
3. Setas de brilhante/elite apontam para a borda correta nos três tamanhos.
4. Check novo + `tools/run_checks.sh hud ui_ pause camp elite weather` sem falhas.

## Registro
**Feito (2026-12-08)**
- `scripts/game_settings.gd`: opção `hud_size` ("large"/"normal"/"small") gravada em `user://settings.cfg` (seção `ajustes`), com
  `HUD_SCALES = [1.0, 0.8, 0.64]` como fonte única; `get_hud_size`, `set_hud_size`, `next_hud_size`, `hud_scale`, `hud_size_text` e o
  sinal `hud_size_changed(scale)`. As opções bool (`DEFAULTS`, `ROWS`, `changed`) ficaram intactas.
- `scripts/slice_hud.gd`: raiz `Control` "Scaled" (escala k, tamanho vista / k, refeita quando a vista muda e quando o ajuste muda,
  na hora). WeatherFx, EliteScreenFx e o clarão dos ativos (ItemFlash) seguem fora da raiz, em tela cheia. `piece(nome)` procura na
  raiz; `view_size()` e `screen_to_view()` para as peças.
- `HudPiece.view_size()`; dock, radar e aliados leem o tamanho virtual; as setas (brilhante e elite) levam a posição do alvo pela
  inversa da raiz, então margens e folgas encolhem junto e a seta fica na borda certa.
- Menus: pausa ("Configurações", coluna da direita, seção "HUD da run": na esquerda não cabia mais uma linha) e acampamento
  ("Ajustes", última linha). **Desvio:** para caber sem empurrar "Sair do jogo" para baixo do rodapé, as linhas de Ajustes do
  acampamento ficaram mais baixas (`SETTING_ROW_H` 56, margem de baixo dos interruptores 22) e o texto de abertura encurtou para
  "Ficam neste computador e valem na hora."
- Checks que pegavam peças por caminho (`HUD/ShinyArrows`, `HUD/Radar`...) passaram a usar `hud.piece()`;
  `check_run_end_allies` percorre `HUD/Scaled`.

**Verificado**
- `tools/check_hud_size.gd` (novo): persistência e volta do arquivo, padrão Grande, ciclo, escalas 1,0/0,8/0,64; raiz com escala k e
  tamanho vista / k (também depois de a janela ir para 1280 × 800); Grande = raiz na origem, sem escala, do tamanho da vista, dock
  centrado embaixo; a seta do brilhante dentro da tela e a `MARGIN·k` da borda direita nos três tamanhos, e no canto de cima à
  esquerda para um alvo nessa direção; linhas na pausa e no acampamento avançam no clique e repintam.
- `tools/run_checks.sh hud ui_ pause camp elite weather settings resolution shiny trainer t13 t14 run_end chests mega title`: 62/62.
  Suíte inteira: 222/222 (1 falhou só em paralelo, `check_shiny_s7`, e passou em série).
- Capturas `docs/hud-tamanhos.png` (`tools/capture_hud_size.gd`): Grande/Normal/Pequena × 1280 × 720 e 1920 × 1080, com chefe de
  marco, elite (barra e seta), seta de brilhante, chuva, radar, objetos, itens ativos e aviso. Nenhuma peça sai da tela nem se
  sobrepõe a outra nos seis quadros. Com `canvas_items`/`expand`, 1920 × 1080 tem a mesma vista lógica de 1280 × 720 (mesmo
  arranjo, só mais nítido). Menus conferidos por captura (pausa e acampamento em 1280 × 720).

**Não verificado / observações**
- Desempenho não medido: a mudança não mexe em sistema de massa (uma raiz `Control` a mais e uma comparação de Vector2 por quadro).
- Em Pequena (0,64) os rótulos menores (ex.: "DERROTADOS", tipo no cartão) ficam pouco legíveis em 1280 × 720; em 1920 × 1080 leem.
- A seta do elite perto do topo à esquerda encosta no canto do cartão do parceiro nos três tamanhos (já era assim antes; a ordem
  das peças a põe por cima de propósito).
- Proporções largas (21:9) e telas menores que 1280 × 720 não foram capturadas; o check cobre 1280 × 800.
