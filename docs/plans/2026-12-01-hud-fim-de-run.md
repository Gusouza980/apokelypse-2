# Plano: HUD de fim de run (vitória e derrota)

- Data: 2026-12-01
- Estado: **concluída** em 2026-12-01 (T4). Aprovada com Q1 e Q2 pela proposta. Ver a seção 8.
- Pedido original (dono): "Agora preciso que você crie a HUD de encerramento da Run (ao perder e ao
  ganhar)". Segue as HUDs com placeholder, depois da subida de nível
  (`2026-12-01-hud-subida-de-nivel.md`).

## Resultado visível ao jogador

Quando a run acaba, o jogo pausa (como hoje, 1,05 s depois da vitória ou 1,3 s depois da queda) e
abre uma tela própria, no mesmo estilo da subida de nível (Silkscreen, painéis de borda reta, cores
do bosque):

- **Cabeçalho:**
  - linha pequena com a dificuldade e o tempo;
  - título grande: **"Vitória!"** (dourado, faixa dourada) ou **"Você caiu…"** (vermelho, faixa
    vermelha, fundo mais frio e escuro).
- **Quatro números grandes:** Tempo, Nível, Derrotados e Chefes, em quadros lado a lado.
- **Dano por golpe:** uma barra por golpe usado na run (emblema, nome, nível, total e % do dano),
  ordenada do maior para o menor, mais os danos ao longo do tempo (queimadura, veneno…) numa linha
  própria. É o resumo que mais ajuda a entender a build (padrão do gênero).
- **Recompensas:**
  - "+N moedas" com o total;
  - as parcelas em texto menor (tempo, derrotados, chefes, arranque);
  - selos dourados para "Novo recorde", "+1 ticket" e "Teto de melhorias N" (vitória);
  - os números das moedas sobem contando (≤ 0,8 s).
- **Dois botões:**
  - **[Enter] Jogar de novo** (vitória) / **Tentar de novo** (derrota): reinicia com o mesmo
    Pokémon e a mesma dificuldade, direto na clareira;
  - **[Esc] Acampamento:** volta ao título, como o "De novo" de hoje (que leva ao título, apesar do
    nome).
  - Mouse e controle (`ui_accept`/`ui_cancel`, setas entre os botões).
- **Proteção de 0,8 s** contra escolha acidental: a tela abre no meio do combate, com teclas
  apertadas (mesma ideia da subida de nível).
- **Animação:**
  - o fundo escurece, o título cai e assenta, os quadros aparecem um a um e as moedas sobem;
  - na vitória, algumas faíscas douradas; na derrota, a tela perde um pouco de cor.

## Fora de escopo

- Do web: shinies, ajudantes capturados, saque da run, calabaças, Arceus e lendários
  desbloqueados, "chefe final" e "juiz" (o port ainda não tem esses sistemas) e o pedido de apoio.
- O cálculo do pagamento (`SaveGame.record_run`) e o teto (`Upgrades.record_win`) não mudam: a tela
  só mostra.
- Outras HUDs (pausa, barra de golpes): próximas fatias.

## 1. O que existe hoje

- **`scripts/run_end_ui.gd`:** um `CanvasLayer` (camada 30) com um `ColorRect`, quatro `Label`
  soltos à esquerda e o botão "De novo".
  - "De novo" chama `RunDirector.play_again()`, que despausa e vai para `res://scenes/title.tscn`.
  - O nó `Pagamento` é lido por `check_upgrades_t2.gd` e `check_save_t3.gd`.
- **`RunDirector`:**
  - `player_fell()` e `win()` pausam e marcam `state = "over"`;
  - `_show_end()` paga (`SaveGame.record_run`), sobe o teto na vitória e avisa o Diário;
  - depois chama `show_result(won, clock, level, kills, payout)`.
  - O payout tem `coins`, `parts` (tempo, kills, bosses, start), `record`, `ticket`, `total_coins`
    e `cap`.
  - Os chefes estão em `RunDirector.bosses`, os golpes em `MoveBag.moves` e a dificuldade em
    `RunConfig.mode`.
- **Dano:** não há contagem de dano por golpe no port.
  - Todo acerto passa por `Combat.strike`/`Combat.hurt` com o nome do golpe.
  - Os danos ao longo do tempo passam por `HordeSystem.hurt`/`_hurt_dot` e `WildEnemy.hurt` com o
    nome do estado ("Queimadura", "Veneno", "Drenado"…).
- **Começar uma run:** `title_screen.confirm_mode()` grava `RunConfig.mode` e troca para
  `res://scenes/slice_clearing.tscn`.

## 2. Regras do web

- **`js/ui/run-ui.js:799` (`showOver`):**
  - título "¡Has ganado!", "Has caído…" ou "Run terminada";
  - grade com Dificuldade, Tempo, Nível, Derrotados e Chefes;
  - Pokémonedas ganhas com a decomposição (`breakdown`) e os tickets;
  - Movimentos (emblema, nome, Nv);
  - linha dourada da vitória (teto de melhorias, desbloqueios) e "¡Nuevo récord de tiempo!";
  - um botão "Volver al menú".
- **`index.html:928`:** caixa central de até 480 px.
- **Dano por golpe:** o web tem um medidor (`js/systems/dmg-meter.js`), mas não o mostra no fim de
  run. Mostrar aqui é uma adição do port (Q2).

## 3. Decisões técnicas

- **Tela em código,** como a de subida de nível (`level_ui.gd`): nós criados uma vez e só
  preenchidos ao abrir. Reaproveita `UiIcons` (emblemas) e `MoveText` (nomes de tipo).
  - A paleta e os helpers de rótulo e caixa saem de `level_ui.gd` para um script comum
    (`scripts/ui_style.gd`), usado pelas duas telas, sem duplicar.
- **Contagem de dano** (`scripts/damage_meter.gd`, autoload ou parte de `Combat`):
  - um `PackedFloat64Array` por nome, com o índice vindo de um `Dictionary` nome → índice montado
    quando o nome aparece pela primeira vez;
  - soma `minf(amount, hp restante)` (dano real, sem o excesso que mata);
  - zera a cada run.
  - **Atenção ao laço quente:** a soma entra em `HordeSystem.hurt` e `_hurt_dot`, que rodam por
    acerto e por tique de DoT. É uma busca em dicionário por chamada, que precisa de medição antes
    e depois (`stress_horde`, Squirtle e Charmander). Se custar mais de +0,3 ms, os sistemas passam
    a guardar o índice do nome (os perfis do `Combat` já têm um índice por golpe).
- **Jogar de novo:** `RunDirector.play_again(same := true)` despausa e recarrega
  `slice_clearing.tscn` com o mesmo `RunConfig`. "Acampamento" mantém o caminho atual, para o
  título.
- **Contagem das moedas e animação:** `Tween` com o `CanvasLayer` em `PROCESS_MODE_ALWAYS` (a árvore
  está pausada), como na subida de nível.
- **Faíscas da vitória:** algumas partículas na própria camada da UI (`CPUParticles2D`, menos de 40;
  é UI, não massa).

## 4. Passos

| # | Passo | Entrega |
| --- | --- | --- |
| T1 | Tela | estilo comum; cabeçalho de vitória/derrota; quatro números; recompensas com parcelas e selos; dois botões (Enter/Esc/mouse/controle); proteção 0,8 s; Jogar de novo direto; checks ajustados (`Pagamento`) e check novo |
| T2 | Dano por golpe | contagem por nome (golpes e DoTs) zerada por run; barras com emblema, nome, nível, total e %; check com dano conhecido; medição antes/depois |
| T3 | Acabamento | animações (título, quadros, moedas contando, faíscas na vitória, menos cor na derrota); capturas de vitória e derrota |
| T4 | Verificação | checks, partida curta até cair e uma vitória forçada, critérios |

## 5. Medição

- O T2 mexe no laço da horda (soma de dano por acerto e por tique de DoT).
  - Medir antes e depois: `stress_horde` 1000 + fogo, `--fixed-fps 60`, `--disable-vsync`,
    `__GL_SYNC_TO_VBLANK=0`, na tomada.
  - Casos: referência (Charmander) e Squirtle com os 8 de Água, alternando com uma cópia do projeto,
    3 rodadas.
  - Meta: até +0,3 ms; mortes iguais.
- A tela em si abre com o jogo pausado: meta de < 5 ms para abrir.

## 6. Critérios de aceite

1. Vitória e derrota abrem telas diferentes (título, cor, selos), com tempo, nível, derrotados,
   chefes, moedas com parcelas, recorde, ticket e teto, conferidos em check contra o payout.
2. "Jogar de novo" reinicia a run com o mesmo Pokémon e a mesma dificuldade. "Acampamento" volta ao
   título. Teclado, mouse e controle funcionam, com a proteção de 0,8 s.
3. O dano por golpe soma o dano real de cada golpe e DoT da run e zera na run seguinte (check), sem
   passar de +0,3 ms no estresse.
4. Capturas de vitória e derrota; checks passam.

## 7. Perguntas abertas para o dono

- **Q1 — Botões:** "Jogar de novo" (mesmo Pokémon e dificuldade, direto) e "Acampamento"
  (proposta), ou só "Voltar ao acampamento", como o web?
- **Q2 — Dano por golpe:** incluir a contagem e as barras (proposta; é uma adição em relação ao
  web e toca no laço da horda, com medição)? Ou mostrar só a lista de golpes com nível, como o web?

## 8. Registro

### T1 — tela (2026-12-01) ✅

**Estilo comum** (`scripts/ui_style.gd`, `UiStyle`, novo):
- paleta do bosque, fontes Silkscreen e os construtores de rótulo, caixa (com cache) e
  `RichTextLabel`;
- mais `esc` (para BBCode) e `thousands` (ponto de milhar).
- `level_ui.gd` passou a usar os mesmos (as constantes de cor viraram apelidos de `UiStyle`), sem
  duplicar. Os checks da subida de nível continuam passando.

**Tela** (`scripts/run_end_ui.gd`, reescrito em código; nós criados uma vez):
- **Cabeçalho:**
  - dificuldade · tempo ("Normal · 15:00"; na derrota, "· caiu aos 6:42");
  - título "Vitória!" (dourado) ou "Você caiu" (vermelho);
  - faixa na mesma cor.
  - Sem "…": na Silkscreen a reticência sai como um traço embaixo, visto na captura.
- **Tema por resultado:** a vitória usa o fundo e os painéis do bosque; a derrota, fundo mais frio
  e roxo-escuro, bordas e textos apagados próprios.
- **Quatro números:** Tempo, Nível, Derrotados (com ponto de milhar) e Chefes
  (`RunDirector.bosses`).
- **Golpes:** emblema, nome e "Nv a/b" (o T2 troca por dano por golpe).
- **Recompensas:**
  - "+N moedas" com o total à direita;
  - as parcelas do payout (tempo, derrotados, chefes, arranque; o zero some, menos o tempo);
  - selos dourados "Novo recorde de tempo", "+1 ticket" e "Teto de melhorias da linha: N".
  - `reward_text()` dá esse texto aos checks.
- **Botões:**
  - "[Enter] Jogar de novo" (derrota: "Tentar de novo") e "[Esc] Acampamento";
  - setas trocam o foco, mouse por cima foca, clique escolhe;
  - `ui_accept`/`ui_cancel` também valem no controle.
- **Proteção `GUARD` = 0,8 s** contra escolha acidental.

**Jogar de novo:** `RunDirector.play_again(same := false)`. Com `same`, recarrega
`slice_clearing.tscn` com o mesmo `RunConfig` (Pokémon e dificuldade); sem, vai ao título, como
antes.

**Checks:**
- `check_t10` passa a esperar "Você caiu" e "Vitória!".
- `check_upgrades_t2` e `check_save_t3` passam a ler `reward_text()` no lugar do antigo rótulo
  `Pagamento`.
- `tools/check_run_end_t1.gd` (novo):
  - cabeçalho, números, recompensas e parcelas contra um payout conhecido;
  - a proteção;
  - setas;
  - Enter escolhe "jogar de novo" e Esc "acampamento" (com um diretor de mentira no grupo `run`);
  - tema e textos da derrota;
  - `play_again(true)` de verdade: a clareira volta, sem pausa e com o mesmo `RunConfig`.
  - Com `GUARD` zerado, falha ("escolheu dentro da proteção").
- **61 de 61.**

**Captura:** `hud-fim-de-run-t1.png` mostra vitória e derrota.

**Não verificado:** controle de verdade; a tela ao fim de uma partida real (fica para o T4).

### T2 — dano por golpe (2026-12-01) ✅

**Contagem** (`scripts/damage_meter.gd`, `DamageMeter`, estático):
- `names` e `totals` em arrays empacotados, com o índice num `Dictionary` nome → índice (aloca só
  na primeira vez que um nome aparece).
- **Alimentada nos dois pontos por onde todo dano passa:**
  - `HordeSystem.hurt`, que inclui os DoTs via `_hurt_dot`;
  - `WildEnemy.hurt` (selvagens e chefes).
- O boneco de treino fica de fora.
- Soma o **dano real**, `minf(dano, vida que restava)`, sem o excesso que mata.
- **Zerada** pelo `RunDirector._ready` (toda run nova, inclusive "Jogar de novo").

**Tela:**
- "Dano por golpe": uma linha por nome, do maior para o menor (até 6; o resto vira "Outros").
- Cada linha tem:
  - emblema e "Nv n" quando o nome é de um golpe da bolsa;
  - barra na cor do tipo, proporcional ao maior. Os DoTs usam a cor do tipo de origem:
    Queimadura = fogo, Veneno, Drenado = planta, Bomba = normal;
  - total com ponto de milhar e % do dano da run.
- Golpes da bolsa sem dano aparecem no fim com zero.
- `damage_rows()` dá as linhas aos checks.

**Check novo** `tools/check_run_end_t2.gd`:
- 30 + 200 num alvo de 100 contam 100;
- Queimadura conta à parte;
- 15 num nó de chefe somam ao mesmo golpe (Jato d'Água = 115);
- a tela mostra "Jato d'Água Nv 1 | 115 · 85%" antes de "Queimadura | 20 · 15%";
- uma clareira nova zera a contagem.
- Contando o excesso numa mudança temporária, falha ("Jato 245 (115)").
- **Achado de ferramenta:** um erro de script num check `-s` faz o check esperar até o `timeout`
  em vez de falhar. Foi o que aconteceu com uma variável sem tipo na primeira versão; a suíte usa
  `timeout 120`.

**Checks:** 62 de 62.

**Medição** (antes = cópia tirada antes do T2; alternando na mesma sessão; na tomada):

| caso | r1 | r2 | r3 | média |
| --- | --- | --- | --- | --- |
| referência antes | 10,24 | 10,12 | 10,05 | 10,14 |
| referência depois | 9,97 | 10,23 | 10,05 | 10,08 |
| Squirtle, Água, antes | 11,22 | 11,08 | 10,92 | 11,07 |
| Squirtle, Água, depois | 11,01 | 10,90 | 10,87 | 10,93 |

- **Tempo de quadro:** referência −0,06 ms e Squirtle −0,14 ms, dentro do ruído. A busca no
  dicionário por acerto não aparece no estresse.
- **Mortes e nós:** iguais antes e depois.

**Captura:** `hud-fim-de-run-t2.png` mostra a tela depois de 30 s reais de partida com o Squirtle
(Bolha 738, 97%; Jato d'Água 26, 3%).

**Não verificado:** uma run longa com muitos golpes e DoTs, para ver a linha "Outros" ao vivo (o
caminho está no código e no check de linhas, não em captura).

### T3 — acabamento (2026-12-01) ✅

**Entrada animada** (`Tween` do `CanvasLayer`, que roda com o jogo pausado):
- o fundo acende em 0,25 s e a coluna desce 14 px (suporte livre `_slider`, como na subida de nível);
- o título cai de 140% e assenta (`TRANS_BACK`, 0,35 s);
- os quatro quadros de número acendem um a um (0,06 s entre eles);
- as moedas sobem contando de 0 ao valor em 0,8 s (`tween_method`);
- os selos (recorde, ticket, teto) acendem no fim da contagem.

**Vitória:** 36 faíscas douradas (`CPUParticles2D`, `one_shot`, na própria camada da UI) saem de trás
do título e caem com gravidade, apagando.

**Derrota:** a cena atrás perde 65% da cor e esfria (`shaders/ui_desaturate.gdshader`).
- É um `ColorRect` de tela cheia com `hint_screen_texture`, uma passada só (GL Compatibility).
- Só existe na derrota e só enquanto a tela está aberta.

**A proteção de 0,8 s** cobre a entrada; os checks de texto continuam valendo (`reward_text` não
depende da contagem).

**Check novo** `tools/check_run_end_t3.gd`:
- a entrada começa transparente e com o título grande;
- termina opaca, com título em escala 1, quadros acesos, "+412 moedas" e selos acesos;
- a vitória solta faíscas e não tira a cor;
- a derrota tira a cor até 0,65, com as moedas no valor final.

**Checks:** 63 de 63.

**Capturas:** `hud-fim-de-run-t3.png` mostra o meio da entrada da vitória (faíscas, moedas em +0,
quadros ainda apagados), o fim da vitória e o fim da derrota (cena cinza e fria).

**Não verificado:** o movimento ao vivo (as capturas são quadros parados).

### T4 — verificação (2026-12-01) ✅

**Partida real** (script temporário, já apagado; save só em memória com
`SaveGame.use_memory_defaults()` antes de a cena entrar):
1. **Derrota:** Squirtle com Bolha, a horda de verdade e vida 1 depois de 15 s. Caiu aos 68 s.
   - A tela abriu pelo caminho real (`player_fell` → `_show_end` → `record_run` em memória).
   - "Você caiu", +20 moedas, novo recorde, +1 ticket.
   - Dano: Bolha 2.580 (93%), Jato d'Água 204 (7%).
2. **[Enter], por `Input.parse_input_event`:** a clareira voltou com dex 7 e modo Fácil, sem pausa e
   com a contagem de dano zerada.
3. **Vitória forçada** (`RunDirector.win()`): "Vitória!", +0 moedas (run de 0 s), "Teto de melhorias
   da linha: 70".
4. **[Esc]:** foi ao título, sem pausa.

**Save do usuário:** `user://save.json` ficou intacto antes e depois da partida e das duas rodadas
da suíte (mesmo horário de modificação e mesmo hash).

**Achado e correção:**
- Ao escolher por tecla, `_unhandled_input` pedia `get_viewport()` depois de `play_again` começar a
  troca de cena, e o viewport já era nulo ("Cannot call method 'set_input_as_handled' on a null
  value", duas vezes).
- Agora a tecla é marcada como tratada antes de escolher. A partida foi repetida sem erro.

**Checks:** 63 de 63, em duas rodadas seguidas da suíte.

**Critérios de aceite:**
1. ✅ **Vitória e derrota:** telas diferentes (título, cor, tema, faíscas ou cena sem cor, selos),
   com tempo, nível, derrotados, chefes, moedas com parcelas, recorde, ticket e teto, conferidos
   contra o payout (`check_run_end_t1`) e na partida real.
2. ✅ **Botões:** "Jogar de novo" reinicia com o mesmo Pokémon e dificuldade e "Acampamento" volta
   ao título (check e partida, por tecla real). Mouse e controle pelas ações `ui_*`. Proteção de
   0,8 s (`check_run_end_t1`, que falha sem ela).
3. ✅ **Dano por golpe:** soma o dano real por golpe e DoT, zera na run nova (`check_run_end_t2` e a
   partida) e ficou dentro do ruído no estresse (referência −0,06 ms, Squirtle −0,14 ms).
4. ✅ **Capturas:** vitória e derrota (T1, T3 e `hud-fim-de-run-partida.png` da partida). Checks
   passam.

**Não verificado:**
- controle de verdade ligado;
- outras resoluções além de 1280 × 720;
- uma run longa com muitos golpes (linha "Outros");
- a vitória ao fim dos 15 minutos de verdade (foi forçada com `win()`).
