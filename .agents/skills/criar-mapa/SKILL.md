---
name: criar-mapa
description: Crie, reformule ou revise mapas, fases e arenas de Apokelypse 2 no Godot. Use ao trabalhar em roteiro de fase, pixel art ambiental, integração de cenário, profundidade, colisão, ondas, eventos locais e transições para chefes.
---

# Criar mapas de Apokelypse 2

Leia as regras do projeto em `AGENTS.md` ou `CLAUDE.md`. Caminhos abaixo partem da raiz do repositório. Respeite o recorte do pedido. Para um roteiro, entregue o desenho jogável. Para um reparo visual, preserve balanceamento e progressão. Para uma fase completa, acompanhe o jogador da seleção até a saída.

## Defina o lugar pelas decisões que ele provoca

Antes de desenhar, examine uma captura real em escala de jogo e o código da fase mais próxima. Para uma fatia jogável, registre em `docs/plans/AAAA-MM-DD-nome.md` o pedido, o resultado visível, limites, referência web com arquivos e números, desvios autorais, passos e aceite. Distinga valores existentes de propostas novas.

Escreva uma frase que ligue **lugar, sinal, decisão e consequência**. Exemplo de proposta para uma pedreira — a poeira cai das juntas antes de uma fileira de lajes afundar. O jogador pode atravessar cedo para alcançar um prêmio ou contornar a queda por um corredor sob pressão da horda.

Monte o roteiro por trecho. Preencha apenas o que pertence à fase.

| Trecho e gatilho | O que muda no ambiente | Quem aparece e como pressiona | O que o jogador percebe e decide | Como termina e o que persiste |
|---|---|---|---|---|
| Chegada | Marco, piso e rotas | Elenco inicial | Aprende a regra com espaço para errar | Primeiro sinal reconhecível |
| Pressão e evento | Alteração legível do terreno | Combinação de comportamentos | Escolhe rota, momento ou risco | Recuperação e oportunidade |
| Confronto ou saída | Transformação do marco | Chefe ou desafio final | Reutiliza o que aprendeu | Limpeza e próximo estado |

- Especifique espécies, papéis, pesos ou condições de entrada, ritmo das ondas e limites. Combine perseguidores, atacantes à distância e voadores segundo as rotas disponíveis. Confira o elenco realmente sorteado e os casos de fallback.
- Para cada evento, defina gatilho, aviso visual e sonoro, área ativa, duração, saída segura, recuperação e regra de repetição. Verifique a combinação mais apertada com a horda. Dê ao jogador uma razão para interagir com o mapa.
- Teste a identidade mentalmente. Se trocar apenas a paleta e os nomes mantém todas as decisões iguais às de outro local, reveja a mecânica central. Se ocultar a HUD, a silhueta e os materiais ainda devem identificar o lugar.

## Desenhe primeiro um trecho representativo

Componha um recorte com chão livre, borda, obstáculo alto, detalhe baixo, personagem e ataque. Examine-o na câmera real antes de espalhar peças pelo mapa. Compare com `assets/maps/cerulean.png` e `assets/maps/league_reliefs.png` em contexto. Use a escala, perspectiva e densidade como referência, criando motivos próprios.

1. **Estrutura.** Distribua caminhos, áreas de respiro, margens e marcos. Concentre detalhe onde há motivo físico, como veios nas fendas, vegetação junto à água e lascas na base de ruínas. Varie conjuntos e intervalos com seed. Evite carimbar uma peça a cada célula ou cobrir o chão de ruído uniforme.
2. **Material.** Trabalhe massas de cor, planos de luz, espessura, quinas, desgaste e pequenos agrupamentos de pixels. Faça variações de perfil e tamanho. Preserve a direção da luz ao espelhar. Use contraste seletivo para que inimigos, tiros, avisos e itens continuem legíveis na pior onda.
3. **Contato.** Faça o chão reagir à peça. Um cristal emerge de uma fenda que continua pelo piso, com facetas escuras no encaixe, sombra curta de contato, lascas parcialmente enterradas e luz refletida nas pedras vizinhas. Uma coluna desloca juntas e acumula fragmentos no pé. A sombra acompanha o relevo. Desligue brilho e partículas para conferir se o encaixe se sustenta.
4. **Movimento.** Respeite a grade de arte, filtro nearest e a escala do projeto de 2 px de mundo por pixel de arte. Anime por passos coerentes com os sprites. Alterne fases de brilho, água e detritos. Fixe a sombra de algo que levita no chão e confira a silhueta durante a oscilação. Evite halos retangulares, contornos borrados, formas vetoriais lisas e cintilação ao mover a câmera.
5. **Continuidade.** Leve um motivo do caminho ao evento, à entrada e à arena. Em Cerúlea, o veio de ametista reaparece no portão e nos pilares. Na Liga, a troca de câmara muda materiais, elenco, evento e circulação. Leia `docs/plans/2026-12-12-cerulean.md` ou `docs/plans/2026-12-11-elite-four.md` conforme o caso.

## Decida a profundidade antes de distribuir cada peça

Anote por família de peças o ponto de contato, volume visível, área sólida, regra de voo, resposta aos tiros e efeito de chão. Separe a arte que cobre o corpo da área que impede o movimento.

| Família | Desenho e contato |
|---|---|
| Piso, reflexo, musgo, cascalho | Ficam abaixo dos pés. Deixe a passagem livre salvo efeito de terreno sinalizado. |
| Cristal, árvore, lápide, coluna | Ancore no pé. Atrás, recorte só os pixels cobertos pela silhueta. À frente, mostre o corpo inteiro. Bloqueie a base real e permita deslizar pelas laterais. |
| Arco, ponte, peça suspensa | Separe suportes, vão livre e cobertura. Defina quem passa sob ou sobre a peça. Confira sombra, altura e movimento. |
| Rio, lava, abismo, barreira temporária | Faça a borda visível coincidir com a grade ativa. Defina exceções de voo, dano, empurrão e momento em que o caminho reabre. |

- Compartilhe posição, variante, espelhamento e âncora entre desenho, máscara e colisão. Exclua brilho, sombra e transparência do volume. Use várias bases quando houver pés separados. Evite colisão pelo retângulo inteiro da imagem.
- Verifique jogador, aliados, horda, inimigos individuais, voadores, sombras e projéteis. Preserve a leitura do protagonista encoberto com a silhueta discreta já usada no jogo. Mantenha avisos perigosos visíveis.
- Confira geração de inimigos, baús, portais, caminho da horda e acesso a recompensas. Ao mudar de câmara, abrir um duelo ou restaurar o mapa, sincronize desenho, efeito de piso, máscara, colisão e grade de tiros. Teste as emendas da janela móvel e o retorno a uma região visitada.
- Consulte `docs/plans/2026-12-12-profundidade.md`. A implementação de `scripts/relief_field.gd` reutiliza a textura das copas em dois temas **sem árvores**. Em mapas mistos, preserve a profundidade das árvores e resolva a sobreposição. Um novo tema precisa de integração explícita em `scripts/clearing_map.gd`.

## Implemente nos sistemas existentes

| Decisão | Comece por |
|---|---|
| Tema, elenco, relógio, evento e encerramento | `data/site_themes.json`, `scripts/site_theme.gd`, `scripts/run_cast.gd`, `scripts/site_event.gd`, `scripts/run_director.gd` |
| Terreno e decoração | `scripts/world_gen.gd`, `scripts/scenery_deco.gd`, `shaders/terrain.gdshader`, `shaders/scenery_deco.gdshader` |
| Atlas reproduzível | `tools/pixel_painter.gd`, `tools/paint_cerulean.gd`, `tools/paint_league.gd`. Regenere só os alvos alterados e confira a importação. |
| Movimento, tiros e profundidade | `scripts/obstacles.gd`, `scripts/flow_field.gd`, `scripts/pmd_sprite.gd`, `scripts/horde_render.gd`, `shaders/relief_depth.gdshaderinc` |
| Interação com o piso | `data/map_mechanics.json`, `scripts/map_fx.gd`, `scripts/map_mechanics.gd` |
| Fase com vários ambientes | `data/league_halls.json`, `scripts/arena_league.gd`, `shaders/league_hall.gdshaderinc` |

Mantenha balanceamento em JSON, estado tipado e simulação em passo fixo. Preserve os lotes, pools e grades espaciais. Evite nós por peça repetida ou projétil, sorteios independentes no shader e alocações por entidade. Confira GL Compatibility.

## Encene o confronto quando houver

- Use o próprio ambiente para anunciar a chegada. Coordene movimento, câmera, música, som de aviso e transformação do piso. Garanta a leitura dos sinais também sem áudio. Teste a entrada completa e o salto da cena.
- Devolva câmera e controle antes do primeiro perigo. Diferencie preparação, trava da mira, impacto e recuperação. Faça a dificuldade evoluir por padrões que o jogador consegue aprender, com espaços de esquiva compatíveis com velocidade e tamanho do corpo. Aplique exigências específicas de barras, golpes e dano conforme o pedido e os dados do chefe.
- Verifique vitória, derrota, reinício e mudanças de etapa. Remova riscos residuais, restaure música, HUD e colisões, e preserve o progresso previsto. Confira que o relógio de uma nova onda começa no momento correto.

## Valide na partida e mostre evidência

1. Capture no Godot com janela, na escala de jogo. Examine chegada, trecho denso com HUD e tiros, aviso e impacto, transição e arena aplicáveis. Percorra uma peça por trás, encoste, contorne e passe pela frente. Compare as sombras e observe em movimento. Uma folha de sprites isolada não comprova integração.
2. Adapte os testes à fase nova. `tools/check_relief_depth.gd` cobre Cerúlea e a Liga. `tools/capture_cerulean_cave.gd` exemplifica capturas por momento. Esses scripts só verificam os locais que instanciam. Inclua casos de piso livre, base sólida, voo, mudança de janela e limpeza conforme a alteração.
3. Rode `tools/run_checks.sh` com filtros da área durante o trabalho e sem filtros ao fechar a fatia. Use bot determinístico ao mudar equilíbrio. Para sistemas de massa ou VFX pesado, meça antes e depois, duas vezes por caso, com a mesma seed e cenário. Exemplo para Bash com o executável do projeto e o identificador do local definidos em GODOT e SITE.

   ```bash
   __GL_SYNC_TO_VBLANK=0 "$GODOT" --disable-vsync --fixed-fps 60 scenes/stress_horde.tscn -- --site="$SITE" --seed=1 --count=1000 --horde=1 --fire=1 --duration=10
   ```

   Confirme que o cenário realmente ativa a mecânica em questão. Registre média, p95, nós, inimigos, derrotas e nível. Se a geometria mudar os spawns, separe o impacto na simulação do custo de renderização antes de concluir.
4. Revise as capturas, corrija falhas visíveis e repita os casos afetados. Registre no plano o que foi conferido e o que ficou pendente. Entregue uma comparação visual ou vídeo curto quando houver alteração visual. Identifique trajetos guiados, estados forçados e limitações de teste.
