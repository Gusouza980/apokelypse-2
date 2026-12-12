# Elite 4 de Kanto

## Pedido e resultado jogável

Uma fase única da Liga, com alguns minutos de horda antes de enfrentar cada integrante. O jogador entra uma vez, monta a equipe ao longo da travessia e enfrenta Lorelei, Bruno, Agatha e Lance nessa ordem. Cada vitória transforma a arena e inaugura a próxima horda. A derrota do último Pokémon de Lance encerra a fase. Rival, quinta luta e uma campanha separada ficam fora da fatia.

## Roteiro

Cada câmara tem **180 segundos de horda**. São 12 minutos de sobrevivência, além do tempo efetivo dos quatro duelos. O cronômetro da câmara seguinte começa quando o jogador volta a controlá-la. Esta é a direção para a arte e para as situações de jogo de cada trecho:

| Câmara | Leitura do mapa em pixel art | Experiência durante a horda | Fecho do duelo |
| --- | --- | --- | --- |
| Lorelei, galeria glacial | Azul profundo nos canais, bordas claras nas placas de gelo e cristais nos pilares. | Selvagens de Água e Gelo ocupam as margens. Uma maré obriga a escolher quando cruzar o canal. | Lapras fecha a luta. A água recua e o piso de pedra anuncia Bruno. |
| Bruno, dojo da pedreira | Patamares de rocha, juntas entre lajes e poeira cor de ocre sobre o ringue. | Pokémon de Pedra e Lutador fecham distância. O chão dá um aviso antes do desabamento e oferece passagem entre os impactos. | Machamp encerra o combate. As luzes baixam e os marcos da pedreira dão lugar às lápides. |
| Agatha, cripta | Túmulos e pavimento escuro em violeta, luz fria junto às passagens e espaço aberto entre os túmulos. | Fantasmas e Venenosos pressionam a travessia. A assombração altera a área segura e convida a circular pelo piso limpo. | Gengar é o último oponente. A névoa abre e surgem as ameias do terraço. |
| Lance, terraço da tempestade | Terraço elevado com pedra lavrada, motivos de escamas e nuvens além das ameias. | Dragões e Voadores atravessam a arena. As rajadas exigem corrigir a trajetória enquanto a horda se aproxima. | Dragonite defende a última barra. A vitória leva ao resultado da fase. |

Ao fim de cada horda, apresentar o nome do integrante, suspender a geração comum e trocar a música de exploração pelo tema de combate. Cada integrante chama **cinco Pokémon**, um por vez. O ás entra por último. O HUD deve permitir distinguir a posição na equipe e o próximo limiar de vida. O jogador conserva a vida atual, a experiência e os golpes adquiridos entre as câmaras.

## Origem e números

- No web, `js/systems/spawner.js` inicia o contador da primeira maré em 50 s e sorteia as seguintes entre 38 e 56 s. Os tetos de horda por dificuldade são 64, 96 e 128. A Liga aproveita a alternância entre pressão contínua e eventos curtos. As quatro câmaras de 180 s e os confrontos da Liga são decisões do port.
- O web desenha 1 px de arte em 2 px de mundo em `js/core/sprites.js` (`PX = 2`). No Godot, o tile das arenas de ginásio mede 32 px de mundo. Posicionamento, avisos no chão e colisão precisam compartilhar essa unidade.
- A comparação local é o ginásio de Kanto. Em `data/regions.json`, a horda de ginásio dura 480 s. Em `data/gyms.json`, a abertura dura 3,8 s, o intervalo entre Pokémon dura 2,2 s e o ás entra em fúria abaixo de 50% de vida. A Liga distribui sua pressão entre quatro câmaras mais curtas e dá progressão de ataque a toda a equipe do líder.
- O teto existente é o **nível 5** de `data/gym_moves.json`: dano ×1,6, duas unidades adicionais no padrão, tamanho ×1,3 e aviso ×0,9 com piso de 0,35 s. Todos os adversários da Liga começam nesse nível. O repertório disponível inclui Blizzard, Close Combat, Shadow Ball e Draco Meteor. As folhas dos quatro ases já existem em `assets/pokemon/{131,68,94,149}/`.
- Cada Pokémon tem três segmentos de vida. Ao esgotar um segmento, o restante da equipe ganha 8% de dano e 8% de frequência sobre a base. Com duas barras perdidas isso dá ×1,16 no dano e um intervalo de ataque dividido por 1,16. A contagem acompanha as trocas e volta a zero a cada novo integrante. São valores próprios desta fase, a calibrar em partida.
- As trilhas locais de referência são `assets/audio/music/run_music.wav` e `run_boss.wav`. A entrada do líder precisa ser reconhecível de ouvido. A retomada da exploração após a vitória prepara a próxima entrada.

## Passos e critérios de aceite

1. Disponibilizar a Liga no fluxo de Kanto e iniciar uma run pelo caminho normal. Conferir abertura, retorno após derrota, reentrada e compatibilidade com o progresso regional existente.
2. Percorrer as quatro hordas com a mesma seed e medir os 180 s de cada uma. Conferir em cada transição o piso, a decoração, o efeito mecânico, o evento e a lista de selvagens. O aviso de perigo deve deixar uma rota de fuga legível; nenhum efeito da câmara anterior deve continuar causando dano.
3. Derrotar os cinco membros de cada equipe. Conferir nível 5 desde o primeiro ataque, dano crescente e intervalo decrescente ao atravessar um limiar e ao trocar de Pokémon. Conferir a reinicialização do bônus com o líder seguinte.
4. Ouvir a troca de música nas quatro entradas e saídas, inclusive em derrota e reentrada. Conferir se nomes, sprites, barras e telegráficos ficam legíveis sobre os quatro pisos no GL Compatibility.
5. Completar uma run e conferir o resultado exatamente uma vez após Dragonite. Repetir a entrada com vitória já registrada e verificar a preservação das recompensas e da progressão já obtidas.
6. Rodar os checks da área e a suíte final pelo `tools/run_checks.sh`. Para alterações de massa ou VFX pesado, comparar duas execuções por versão de `scenes/stress_horde.tscn` com mesma seed, `--fixed-fps 60 --disable-vsync` e `__GL_SYNC_TO_VBLANK=0`. Registrar tempos e contagens comparáveis. Usar o bot para verificar a calibragem de combate.

## Decisões de jogo e verificação

- A Liga é o 14º local de Kanto, opcional e aberto após as oito insígnias e a vitória na Caverna Cerúlea. O web em `js/data/regions.js` identifica Mewtwo (#150) como chefe de Kanto. Mantivemos a conclusão regional e o desbloqueio de lendários na Caverna para preservar os saves. A ameaça da Liga é ×1,40. A primeira vitória elegível dá 2.500 moedas e dois tickets ×10, seguindo a regra de dificuldade dos outros locais.
- Cada câmara troca a seleção de selvagens aos 60 e 120 segundos. As doze listas e os atributos dos vinte adversários estão em `data/elite_four.json`. Cada lista usa uma das seis faixas de atributos vindas de `js/data/enemies.js`, que no web começam em 0, 70, 160, 260, 380 e 500 segundos. A Liga carrega um único atlas e escolhe a lista pela onda em curso. Os quatro duelos substituem os chefes de minuto. O relógio da horda para durante o duelo e a fenda.
- Nas apresentações, os sprites dos ases ocupam o lugar dos retratos de treinadores, ausentes nos recursos locais. A entrada na arena limpa os disparos e os perigos da horda. As três primeiras vitórias restauram o terreno e a posição de entrada. A última concede a vitória normal da partida.
- `tools/run_checks.sh elite_four regions gym_k3_run gym_k5g_run` passou nos cinco checks. O check da Liga avança o relógio em passos de 1/60 s nos doze minutos, simula o dano e verifica as ondas, os eventos ativos, os vinte adversários, os bônus nas três barras, a vitória e o prêmio único.

## Simulação de equilíbrio

Godot 4.7.2 com `--headless --fixed-fps 60 --path . --script res://tools/sim_run.gd -- --site=elite_four --secs=260 --seed=1 --dex=4 --allies=2 --every=30` e a dificuldade indicada. O bot jogou com Charmander, dois aliados e as oito insígnias em memória, sem progressão de melhorias permanentes. Ele foge da horda, mira no inimigo mais próximo e escolhe a primeira carta.

| Modo | Resultado | Nível | Abates |
| --- | --- | --- | --- |
| `--mode=easy` | Derrota aos 246 s durante a luta de Lorelei | 15 | 222 |
| `--mode=normal` | Derrota aos 126 s na terceira onda de Lorelei | 7 | 124 |

A amostra mostra pressão alta já na primeira câmara. A simulação não valida o equilíbrio das outras três nem o desempenho de uma equipe com melhorias de fim de campanha. Ao encerrar, o bot registrou cinco objetos e um recurso ainda em uso no Godot, sem erro de script.


## Elenco em ordem de entrada

| Câmara | 0–60 s | 60–120 s | 120–180 s | Equipe do duelo |
| --- | --- | --- | --- | --- |
| Lorelei | Seel, Shellder, Poliwag, Horsea | Seel, Slowpoke, Staryu, Poliwhirl | Dewgong, Cloyster, Seadra, Jynx | Dewgong, Cloyster, Slowbro, Jynx, Lapras |
| Bruno | Geodude, Machop, Mankey, Onix | Graveler, Machoke, Primeape, Rhyhorn | Golem, Hitmonlee, Hitmonchan, Poliwrath | Onix, Hitmonchan, Hitmonlee, Onix, Machamp |
| Agatha | Gastly, Zubat, Ekans, Koffing | Haunter, Golbat, Arbok, Grimer | Gengar, Haunter, Weezing, Muk | Gengar, Golbat, Haunter, Arbok, Gengar |
| Lance | Dratini, Dragonair, Pidgeot, Fearow | Dragonair, Aerodactyl, Gyarados, Dodrio | Dragonite, Dragonair, Charizard, Aerodactyl | Gyarados, Dragonair, Dragonair, Aerodactyl, Dragonite |

## Direção de arte, som e perigos

A transição preserva a topologia do mapa infinito para manter as colisões, os baús e a posição do jogador. Uma onda de luz revela a nova paleta, os objetos e o sinete gravado no piso. Na arena, a câmera enquadra todo o disco. As bandeiras repetem o sinete de cada sala e acendem uma pedra por etapa. Neve, brasas, luzes da cripta e faíscas usam um emissor GPU. O selo e o movimento da luz são calculados na passada do terreno com 2 px de mundo por pixel de arte.

Os valores de `data/league_halls.json` são próprios da Liga. O evento avisa com som e hachura, gira 45° no ciclo seguinte e causa dano uma única vez por ativação, multiplicado por ameaça e dificuldade. Os intervalos caem a 65% nos duelos e a 78% desse valor na fúria. A primeira ativação espera 55% do intervalo. Durante uma fenda o evento é suspenso.

| Evento | Intervalo | Aviso | Efeito |
| --- | --- | --- | --- |
| Maré Polar | 22 s | 1,7 s | Três faixas de 92 px com centros a 160 px congelam por 2,5 s. Causam 14 de dano e 1,2 s de lentidão. |
| Punho Sísmico | 19 s | 1,4 s | Três impactos de raio 65 px deixam duas passagens. O abalo dura 0,45 s e causa 20 de dano. |
| Cortejo das Almas | 21 s | 2 s | Um anel de raio inicial 190 px e espessura 64 px se fecha em 2,6 s. Quem atravessa depois do aviso recebe 17 de dano. |
| Ira dos Céus | 17 s | 1,6 s | Uma rajada de 105 px/s empurra por 1,4 s. Cada braço da cruz de raios mede 72 px de largura e o acerto causa 19 de dano. |

O tema original **Quatro selos** usa ré menor a 176 bpm, com 32 compassos em loop de 43,64 s. A entrada dos metais reforça a melodia de onda quadrada sobre cordas, baixo e bateria. O gerador fica em `tools/audio/gen_league.py`. O AudioDirector cruza as músicas em 0,65 s e atenua o tema em 4 dB para compensar a diferença de 5,6 dB entre os arquivos.

## Verificação no Godot 4.7.2

- No GL Compatibility, com save isolado em memória, abri Kanto, selecionei a Liga, entrei pelo carregamento normal e conferi os 48 registros do elenco. Na derrota simulada, não houve vitória nem prêmio e o volume da música da Liga chegou a zero. Jogar de novo devolveu o controle na primeira onda de Lorelei, com a arena fechada.
- Nas capturas com avanço de tempo e dano de teste, conferi as quatro paletas, os cartões, os avisos, as arenas e o indicador de bônus. O volume do tocador de batalha foi de 0 a 1 nas quatro entradas e voltou a 0 nas três retomadas de horda. A mixagem foi medida nos arquivos e no tocador, sem audição em alto-falantes. Não houve uma vitória manual contínua.
- Estresse na RTX 3050 Laptop a 1280 × 720. Comando `__GL_SYNC_TO_VBLANK=0 godot --disable-vsync --fixed-fps 60 scenes/stress_horde.tscn -- --count=1000 --horde=1 --fire=1 --duration=10 --site=ID`. Seed 1, 600 quadros, 1.000 vivos e 3.599 abates nas seis execuções. A Caverna é o controle antes e depois. A Liga mede a primeira câmara e não chega ao primeiro evento nesses 10 s.

| Cenário | Média (ms) | p95 (ms) | Física (ms) | Nós | Desenhos |
| --- | --- | --- | --- | --- | --- |
| cerulean_cave antes | 9,77 / 10,18 | 17,24 / 17,15 | 18,57 / 18,85 | 1476 / 1476 | 102 |
| cerulean_cave depois | 10,25 / 10,45 | 17,89 / 18,72 | 18,67 / 20,20 | 1477 / 1477 | 102 |
| elite_four | 10,24 / 10,21 | 17,70 / 18,00 | 18,46 / 18,67 | 1478 / 1478 | 112 |

O tocador adicional explica um nó a mais no controle. O p95 da Liga excedeu os 16,67 ms de um quadro a 60 FPS. Esses números não demonstram 60 FPS estáveis com 2.000 projéteis simultâneos.

## Revisão de pixel art

Após o pedido de integrar as peças ao chão, substituí a decoração genérica por 16 conjuntos de 96 × 80 pixels de arte. O gerador em GDScript fica em `tools/paint_league.gd`. Ele grava `assets/maps/league_reliefs.png`. O shader `league_hall.gdshaderinc` amostra as peças na mesma passagem do piso, testa a fundação na grade e combina sombra de contato, luz local e reflexo. Há uma composição maior nas laterais da passagem, com peças menores e desgastadas ao redor. A posição dos relevos é visual e não altera a colisão.

- Lorelei ganhou cristais facetados com neve nos pés, veios sob o gelo e reflexos animados.
- Bruno ganhou piso de madeira, postes de treino com cordas, pedras e braseiros. O piso de madeira substitui as lajes da proposta inicial para distinguir o dojo da pedreira de Pewter.
- Agatha ganhou nichos com velas, fogo verde e alvenaria úmida. Lance ganhou cantaria com escamas, colunas fraturadas e asas douradas.
- Na arena de duelo, as correntes dos estandartes prendem-se a arcos de pedra com bases em degraus. As luminárias externas foram encaixadas na arquibancada. Conferi as quatro câmaras e os quatro duelos no renderizador GL Compatibility.

Repeti o estresse com a mesma configuração. A primeira execução da Liga coincidiu no início com o encerramento de uma prévia gráfica. Todos os casos repetiram 3.599 abates e 1.000 vivos.

| Cenário após a revisão | Média (ms) | p95 (ms) | Física (ms) | Nós | Desenhos |
| --- | --- | --- | --- | --- | --- |
| cerulean_cave | 11,07 / 10,51 | 19,59 / 18,70 | 20,58 / 19,66 | 1477 / 1477 | 102 |
| elite_four | 11,40 / 10,74 | 19,52 / 18,71 | 22,12 / 20,35 | 1478 / 1478 | 111 |

A suíte de 307 checks passou em lotes com save isolado. Após interrupções de processos com código 143, conferi a cobertura pelos nomes dos arquivos e executei os restantes pelo mesmo script. O Godot avisou sobre 125 instâncias RefCounted ao encerrar a prévia com reentrada. Uma prévia de controle fora da Liga também emitiu o aviso com 126 instâncias. A causa não foi isolada.

Depois da revisão visual, os 13 checks de Liga, mapa, áudio, clima, ginásios e estilo passaram de novo. Para a comparação sem a prévia em execução, repeti a Liga mais uma vez. Foram 10,63 ms de média, 18,94 ms de p95 e 20,52 ms de física, com os mesmos 1.478 nós, 111 desenhos, 1.000 vivos e 3.599 abates. As duas medições sem prévia ficaram em 10,74 e 10,63 ms de média.
