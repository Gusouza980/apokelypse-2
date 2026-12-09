# Melhorias visuais da run (escudo da horda, portal da fenda, alvo, menu de pausa)

Data: 2026-12-03. Quatro melhorias de visual e UX na run, feitas nesta ordem e conferidas com captura uma a uma.

## 1. Pedido original (resumo)

1. **Bolha do escudo da horda**: a elipse azul fixa (48 × 92 px, origem fixa) fica deslocada do corpo porque o
   tamanho do sprite varia por espécie. Trocar por um contorno/aura que siga a silhueta, mais visível e bonito,
   distinguível do contorno dourado dos reforçados (que continua), sem nenhum desenho novo. Manter (ou melhorar) o
   marcador de apoio; remover o overlay se ele deixar de ser necessário.
2. **Portal da fenda**: redemoinho roxo grande, vetorial/borrado e cortado em cima e embaixo. Diminuir, corrigir o
   corte e redesenhar em pixel-art (2 × 2 px de mundo por pixel de arte, paleta limitada, contorno escuro de 1 px),
   bonito e "realista": rasgo dimensional roxo-violeta, brilho, camadas girando, partículas, pulso, sombra e luz no
   chão. Manter o comportamento (entrar encostando, contagem) e o desempenho.
3. **Remover o Alvo de testes** ("Alvo 240", `training_dummy.gd`) da cena do jogo, ajustando quem dependia dele.
4. **Menu de pausa**: Esc abre um menu com abas definidas por dados (Status, Ataques, Configurações; futuras
   "Companheiros" e "Itens"), botões Continuar e Voltar ao acampamento (com confirmação), teclado e mouse, visual com
   identidade (papel, Silkscreen, cores do UiStyle), animação de entrada e fundo escurecido; verificação
   `tools/check_pause_menu.gd` e capturas de cada aba.

## 2. Resultado visível ao jogador

1. Inimigo com escudo: aura azul-ciano de 1 a 2 px de arte colada à silhueta, pulsando, e um brilho frio que corre
   pelo corpo. Reforçado com escudo: dourado colado ao corpo e ciano por fora. Losango de apoio em pixel-art acima da
   cabeça real de cada espécie.
2. Portal: um rasgo vertical em pixel-art (≈ 80 px de mundo de altura, antes ≈ 224 px cortados), com contorno escuro,
   borda clara crepitando, miolo em espiral girando, estrelas, dois anéis de contas girando (por trás e pela frente),
   faíscas caindo em espiral, halo pontilhado, sombra e poça de luz violeta no chão. O rótulo "FENDA · N s" e a seta
   ficam acima do topo do portal. Na viagem tudo gira mais rápido, incha e clareia.
3. A clareira começa sem o boneco "Alvo 240".
4. Esc (ou P) na partida abre o menu de pausa; Esc, P ou Continuar voltam ao jogo.

## 3. Fora de escopo

Companheiros e itens (só aparecem como abas "em breve"), som/volume (o port ainda não tem sistema de som: a aba
Configurações traz os três ajustes que o `GameSettings` já sabe honrar), controle (gamepad) no menu de pausa,
balanceamento, golpes e lógica da horda.

## 4. Contexto (port e web)

- Horda: `scripts/horde_render.gd` (MultiMesh com atlas, alfa da instância < 1 = reforçado), `shaders/horde_sheet.gdshader`
  (contorno dourado: 4 leituras do atlas dentro do quadro), `shaders/horde_overlay.gdshader` (bolha + losango),
  plano `2026-12-02-horda-variada.md` (T4 e T5). O web desenha a bolha e o losango em `js/entities/enemy.js` (draw).
- Fenda: `scripts/rift_system.gd` (abre, conta 45 s, entrada a 30 px de `portal + (0, -10)`, viagem de 1,15 s),
  `scripts/rift_portal.gd` (antes: Sprite2D 8 × 8 escalado 18 × 28 = 144 × 224 px com `rift_vortex.gdshader`, cuja elipse
  passava da borda do quad em y — o corte —, mais `draw_arc`/`draw_circle` e 56 faíscas em `Dictionary` por quadro).
- Pausa no web: `js/ui/run-ui.js` (`showPause`, `renderPause`, `paintRun`): abas Jogador/Ajudante/Botín/Activos; "Stats
  base" (PS, Ataque, Defesa, At. Esp., Def. Esp., Velocidade) e "Visión general" (vida, regeneração, ataque e at. esp.
  em ×, defesas com % de dano, dano, velocidade, recarga, redução, área, projéteis, ímã, experiência...); grupos
  Ataques/Potenciadores/Melhorias com a ficha do item; `js/game.js` `quitRun` → `endRun(false)`.

## 5. Passos e critérios de aceite

| Item | Critério | Situação |
|------|----------|----------|
| 1 | Aura segue a silhueta em todas as espécies, distinta do dourado, legível com vários juntos | cumprido (captura) |
| 1 | Reforçado + escudo ao mesmo tempo | cumprido (captura) |
| 1 | Desenhos e tempo do `stress_horde` iguais (±ruído) | cumprido (números abaixo) |
| 2 | Portal menor, sem corte, em pixel-art, com camadas, partículas, pulso, sombra/luz | cumprido (capturas) |
| 2 | Entrar encostando e contagem mantidos | cumprido (`check_rift`) |
| 3 | Alvo fora da cena; nada referencia `training_dummy.gd`; checks ajustados | cumprido |
| 4 | Esc abre e pausa; Esc/Continuar retomam; não abre em levelup/evolve/over/mewtwo/loading | cumprido (`check_pause_menu`) |
| 4 | Abas por registro de dados; cada aba monta; capturas | cumprido |
| todos | Suíte completa passa e `save.json` intacto | ver registro |

## 6. Registro

### Item 1 — aura do escudo (2026-12-03)

- **Feito:** o sinal do escudo vai no alfa da instância junto com o do reforçado: `alfa = 1 − 0,25 × reforçado − 0,5 ×
  escudo` (`HordeRender.SIGN_*`), decodificado em `horde_sheet.gdshader` por degraus de 0,25 (robusto a 8 bits). No
  shader, para pixels vazios das instâncias sinalizadas, até 12 leituras do atlas (4 em cruz, 4 diagonais, 4 a 2 px) dentro
  do quadro: escudo = ciano claro a 1 px e azul a 2 px, pulsando com fase pela posição; com reforço, dourado a 1 px e
  ciano a 2 px; pixels do corpo com escudo ganham um tom frio e uma faixa de brilho diagonal. Instâncias sem sinal não
  fazem nenhuma leitura extra; as só-reforçadas continuam com 4.
- **Marcador de apoio:** o MultiMesh "Overlay" virou "Marks", só com os losangos (escudeiro azul, invocador roxo), sem
  custom data (12 floats por instância), quad de 14 px; o losango é pixel-art 7 × 7 com contorno escuro e brilho, e fica
  4 px acima do **ponto mais alto do sprite da espécie** (medido uma vez no atlas por `get_used_rect` em cada linha de
  quadros, Idle e Walk, em `_measure_tops`). A bolha foi removida.
- **Desempenho** (`stress_horde`, 1000 inimigos, `--fixed-fps 60`, `--dex=4`, `__GL_SYNC_TO_VBLANK=0 --disable-vsync`,
  duas rodadas cada; máquina com o Chrome do dono aberto):

  | caso | antes | depois |
  |------|-------|--------|
  | `--cast=1` | 11,31 e 11,43 ms; draws 198 e 197; `nodes=1161 kills=7844` | 11,23 e 11,42 ms; draws 198 e 199; `nodes=1161 kills=7844` |
  | `--cast=0` | 10,68 e 10,74 ms; draws 195 e 194; `nodes=1193 kills=8245` | 10,65 e 10,82 ms; draws 195 e 194; `nodes=1193 kills=8245` |

  Sem diferença mensurável (a variação de ±1 a 2 draws já aparece entre rodadas iguais). Determinístico (mesmos
  abates e nós).
- **Verificado:** captura `escudo-horda-aura.png` (elenco da run com espécies de tamanhos variados, em três fileiras:
  só escudo, reforçado sem e com escudo, escudeiro e invocador com o losango); `check_support_t4`, `check_tide_t5`
  e `check_horde` passam.

### Item 2 — portal da fenda (2026-12-03)

- **Feito:** `shaders/rift_portal.gdshader` (novo) desenha tudo numa grade de 48 × 64 px de arte (96 × 128 px de mundo),
  com o chão na linha 56: rasgo em lente com borda que crepita por linha e ondula de leve, contorno escuro de 1 px, halo
  pontilhado de 3 px, miolo em espiral logarítmica quantizada em 3 tons + coração claro, estrelas piscando, dois anéis de 6
  contas com rastro (metade de trás atrás do rasgo), 14 faíscas em espiral, sombra de contato e poça de luz pontilhada.
  `power` abre/fecha (o rasgo nasce como uma linha); `pull` (viagem) acelera, incha e clareia. A paleta tem 7 tons.
  `scripts/rift_portal.gd` ficou só com o quad, os parâmetros e uma `PointLight2D` menor (escala 4,2 → 2,4) que tinge o chão
  e quem passa perto. As faíscas em `Dictionary` (alocação a cada quadro) e os `draw_arc`/`draw_circle` saíram;
  `shaders/rift_vortex.gdshader` foi apagado (sem uso). `rift_system.gd`: rótulo e seta acima de `Portal.TOP` (topo
  do rasgo), no lugar dos 40 px fixos.
- **Decisões:** a "porcentagem" do rótulo é, no código, a contagem em segundos ("FENDA · 44 s"), mantida; a luz
  suave (`PointLight2D`) ficou porque é iluminação, não arte, e dá o toque "realista" no chão e no jogador; `z_index` 2
  mantido (como antes), para o rasgo não sumir atrás da horda.
- **Verificado:** capturas `fenda-portal-perto.png` (jogador ao lado, nada cortado), `fenda-portal-zoom.png` (detalhe dos
  pixels) e `fenda-portal-viagem.png` (engolindo o jogador); `check_rift` passa (abre, entra encostando, arena,
  volta). A margem da grade cobre o pior caso (viagem: rasgo 1,25× mais alto e 1,6× mais largo).

### Item 3 — Alvo de testes removido (2026-12-03)

- **Feito:** nó `Alvo` e o recurso saíram de `scenes/slice_clearing.tscn`; `scripts/training_dummy.gd` (e `.uid`) apagados.
  O boneco era o único "alvo que não é inimigo" do `Combat`: o parâmetro `is_enemy` de `Combat.register` e o array
  `_enemy` ficaram sem uso e foram removidos (`nearest_ref`, `common_alive`, `boss_alive`, `enemy_nodes`). `mewtwo_intro.gd`
  não esconde mais o Alvo.
- **Checks ajustados:** `check_t2` e `check_t10` perderam os testes "alvo não solta orbe" e "alvo não conta abate" (o
  conceito não existe mais); `check_t9` testa a bomba num inimigo da horda a 250 px (antes, no boneco); `check_horde`
  conta 406 alvos (sem o boneco) e perdeu o teste "nearest_ref não mira o boneco". Os scripts que removiam o "Alvo" da
  cena (`["FaseFacil", "Alvo"]`, 15 ferramentas e o `stress_horde.gd`) ficaram só com "FaseFacil".
- **Verificado:** captura `run-sem-alvo.png` (início da run); `check_t2`, `check_t9`, `check_t10`, `check_horde`,
  `check_mewtwo_intro`, `check_collision` passam. O `stress_horde` tem 2 nós a menos a partir daqui (boneco e rótulo).

### Item 4 — menu de pausa (2026-12-03)

- **Novos:** `scripts/pause_menu.gd` (CanvasLayer 55, `PROCESS_MODE_ALWAYS`, filho do `RunDirector` como "PauseMenu"),
  `scripts/pause_tabs.gd` (`PauseTabs`: registro `LIST` com `id`, `title`, `icon` e `page` ou `soon`, o contrato das
  páginas e os construtores de tinta-sobre-papel), `scripts/pause_page_status.gd`, `scripts/pause_page_moves.gd`,
  `scripts/pause_page_settings.gd`, `tools/check_pause_menu.gd`.
- **Abrir/fechar:** `RunDirector.set_paused(true)` só abre com `state == "playing"` e a árvore solta (nunca sobre
  cartas, evolução, fim, cinemáticas do Mewtwo, loading nem a viagem da fenda, que pausa a árvore sozinha);
  `set_paused(false)` só sai de "paused". Enquanto aberto, o menu trata o teclado em `_input` e consome todas as teclas
  (nada vaza, nem os atalhos de depuração F6/F8/F9). Teclas: Q/E, A/D, ←/→ abas (pulando as "em breve"); ↑/↓, W/S itens
  da página e botões; Enter/Espaço aperta; Esc/P continua (ou fecha a confirmação). Mouse: clique, e passar por cima move
  o foco.
- **Visual:** jogo congelado escurecido; quadro de madeira em pixel (3 px) com rebites dourados e miolo do bosque;
  cabeçalho com retrato animado (PmdSprite Idle), nome, chips de tipo, Nº e IV %, e quatro chips (tempo, nível, abates,
  modo); abas com ícone (a aberta vira papel colado à página); página em PaperCard (sem a fita); rodapé com dicas e os
  botões. Entrada: 0,18 s (fundo e quadro aparecem, o quadro desce 14 px); saída 0,12 s, já com o jogo andando.
- **Abas:** *Status* — vida e XP com barras, tempo/abates/chefes/modo, melhorias da run (ícone, descrição, ×n/máx);
  atributos base da espécie com o IV de cada um (barra, cor pelo IV) e IV total; "Em combate" com ataque físico e
  especial (`Combat.attack_mul`), dano físico/especial recebido (`guard × (1 − dmg_reduce)`, a conta de `charmander.hurt`),
  velocidade, recarga, regeneração, área, projéteis, ímã e experiência. *Ataques* — golpes em Ataques/Potenciadores
  (emblema, nome, tipo · forma, nível com pontos); a ficha com descrição, números de agora (`MoveSheet.rows`), efeitos
  (`MoveSheet.effects`), próxima melhoria e evolução (`MoveSheet.evo_line`). *Configurações* — os ajustes de
  `GameSettings.ROWS` (mesmos do acampamento, gravam na hora) e a lista de controles. *Companheiros* e *Itens* aparecem
  apagadas com "em breve".
- **Sem duplicar:** as linhas de ajustes saíram de `camp_menu.gd` para `GameSettings.ROWS`; o "Rótulo: resto" em BBCode
  virou `UiStyle.lead` (usado por `level_ui.gd` e pelas páginas); a linha de evolução virou `MoveSheet.evo_line` (usada por
  `level_ui.gd` e pela aba Ataques); `PaperCard` ganhou `tape`; `UiIcons` ganhou os ícones `gear`, `ball` e `bag`.
- **Decisões tomadas sem poder perguntar:**
  1. "Voltar ao acampamento" segue o pedido: `RunDirector.play_again(false)`, **sem pagamento** (a confirmação avisa:
     sem moedas, missões nem recordes). O web paga ao abandonar (`quitRun` → `endRun(false)`, como uma derrota). Se o dono
     preferir o comportamento do web, basta trocar `leave_run` por um caminho que passe por `_show_end`.
  2. Abas futuras visíveis como "em breve" (apagadas, sem abrir, puladas por Q/E).
  3. Camada 55: acima do botão DEV (50, só na build de depuração); o menu não convive com as telas das camadas 20 a 45.
  4. IV mostrado é o do Pokémon escolhido (`RunConfig.iv_of(dex)`); depois de evoluir, os atributos base são os da
     espécie nova com esse IV (a mesma conta de `Stats.play_stats`).
- **Verificado:** `check_pause_menu` (Esc pausa e abre; árvore pausada e jogador parado; cada aba do registro monta; as
  "em breve" não abrem; Q/E/A/D com volta; ↑/↓/S nos golpes até Continuar; Enter alterna "Números de dano" e volta, com o
  arquivo de ajustes trocado por um de teste; F9 não vaza; Esc, Continuar, Enter em Continuar e P retomam; a confirmação
  abre e Esc fecha sem soltar o jogo; não abre em levelup, evolve, over, mewtwo, loading nem com a árvore já pausada;
  "Voltar" leva ao `title.tscn` com a árvore solta). Uma mutação (guarda de estado afrouxada) fez o check falhar, como
  esperado. Capturas: `pausa-status.png`, `pausa-ataques.png` (Bulbasaur, dois tipos, segundo golpe em foco),
  `pausa-configuracoes.png`, `pausa-confirmar.png`. `check_t1`, `check_t14`, `check_camp_t4`, `check_level_ui_t2` e `_t4`
  passam.
- **Não verificado:** o menu com controle (gamepad não implementado no menu); o passar do mouse só foi exercitado por
  código, não com o mouse real; tela cheia em outra resolução (o layout é por âncoras sobre a base 1280 × 720, que o
  `stretch` mantém).

### Fechamento

- Suíte completa (2026-12-03, depois dos quatro itens): **90 de 90 verificações passam** (as 89 de antes + `check_pause_menu`),
  código 0 e sem "SCRIPT ERROR". `save.json` do dono idêntico (cmp) antes e depois; `settings.cfg` não foi tocado.
- Ferramentas temporárias de captura (`tools/_tmp_*.gd`) apagadas.

- **Decisão do dono (2026-12-03): "Voltar ao acampamento" paga como o web.** O botão do menu de pausa agora chama
  `RunDirector.abandon()` (novo): conta como derrota (`quitRun` -> `endRun(false)` no web), então a run é paga
  (`record_run`: moedas, recordes), as missões e conquistas do fim da run são registradas e o jogador vê o resumo
  "Você caiu", de onde volta ao acampamento ou tenta de novo. A confirmação diz isso ("você leva as moedas, as
  missões e os recordes de até agora"). `tools/check_pause_menu.gd` confere: estado `over`, run paga (`_paid`,
  `_payout` com moedas), resumo visível e árvore ainda pausada atrás dele. Captura conferida (`abandon.png` só no
  scratchpad). O resumo diz "Você caiu" também ao abandonar, como no web.
