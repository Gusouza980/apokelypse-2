# Mapa dos ataques: web x Godot

- Data: 2026-12-03; atualizado em 2026-12-04, no fechamento do plano `plans/2026-12-04-ataques-erros-e-evolucao.md`; em 2026-12-05, no
  fechamento de `plans/2026-12-05-golpes-inseto.md`; em 2026-12-05, no fechamento de `plans/2026-12-05-golpes-terra.md`; em 2026-12-06, no fechamento de
  `plans/2026-12-06-golpes-lutador.md` e de `plans/2026-12-06-golpes-pedra.md`; em 2026-12-07, no fechamento de `plans/2026-12-06-golpes-dragao.md` e
  de `plans/2026-12-07-golpes-fada.md`.
  Web: `origin/main` (commit `a31cc598`). Port: este repositório.
- Como foi medido: lista do web carregada em Node e comparada com `data/moves.json`; campos de mecânica que nenhum script
  lê (busca por texto); comportamento e evolução conferidos pelos checks `tools/check_moves_*.gd`.
- Limites: a busca por texto pode deixar passar mecânica escrita com números fixos no script (acontece no Fogo) ou um nome
  de campo que aparece em outro contexto. "ok" na evolução quer dizer: alcançável, com os números do web e sem campo de
  regra sem leitor; não quer dizer testada em partida. As capturas no fim são de 2026-12-03, antes das correções.

## Resumo

| | Antes (2026-12-03) | Agora |
| --- | --- | --- |
| Golpes no web / nos dados do port | 188 (148 ataques + 40 potenciadores) | 199 no port (os 5 novos de Lutador, os 5 de Pedra e as Dracoflechas só existem no port) |
| Ataques com visual refeito no Godot | 58 | 125 |
| Ataques com visual provisório | 90 | 34 (2 já com a forma desenhada) |
| Ataques com comportamento errado (saem como um projétil comum) | 13 | 0 |

### Evolução dos ataques

| Situação | Antes | Agora |
| --- | --- | --- |
| funciona | 13 | 130 |
| só os números ou falta parte da regra própria (tipos provisórios: 10 antes, 8 agora) | 61 | 29 |
| evolui sem mudar nada | 36 | 0 |
| requisito não existe no port (nunca evolui) | 34 | 0 |
| sem evolução (como no web) | 4 | 4 |

Os 7 tipos completos (Fogo, Água, Planta, Elétrico, Normal, Psíquico, Veneno), o Voador, o Inseto, o Terra, o Lutador, a Pedra, o Dragão, a Fada, o Aço, o Sombrio, o Fantasma e o Gelo têm todas as
regras de evolução. No Lutador, as evoluções, os 5 golpes novos e os 5 pares de golpes são desenho do port (o web não tem
evolução própria nem regra de tipo para o Lutador). Na Pedra, as 10 evoluções, os 5 golpes novos e os 6 pares também são do
port; o Fragmentado segue o `shatter` do web. No Dragão, as 9 evoluções, as Dracoflechas (10º ataque) e os 6 pares (+1 com as Dracoflechas)
são do port; a Ferida e a regra do tipo seguem `type-status.js` do web. Na Fada, as 8 evoluções seguem o web; o Encanto e a Névoa Encantada
(9º e 10º ataques) e os 7 pares são do port; a Fraqueza segue `type-status.js`.

## O que ainda difere do web

- **Crítico:** o sistema existe (golpe, melhoria de acampamento, trait) e o Cortador de Ar evoluído já se divide ao
  criticar. A Garra de Dragão já critica mais contra feridos.
- **Empurrão:** os golpes de tiro, e os de Normal, não empurram (os Voadores, a Picada e o Megachifre já empurram).
- **Inseto:** (resolvido em 2026-12-08, plano `2026-12-08-multigolpe-ficha`) a ficha de nível e as páginas de golpes e de parceiros somam o Multigolpe e a Rajada extra aos golpes por uso. O Instinto múltiplo do treinador continua não honrado no port, por decisão do dono.
- **Terra:** o terreno e o Cavar dos companheiros dividem o limite de terrenos entre eles, e o companheiro não esconde o
  corpo ao cavar; a Tempestade de Areia (clima) continua fora.
- **Normal e Psíquico:** o Frio do Triataque só atrasa (não há o estado Frio); o Desquite só reconhece quem bate por
  contato; o Poder Armazenado atualiza os orbes a cada lançamento.
- **Veneno:** o limite de poças vale por golpe (no web, um só para todos).
- **Fogo, Água e Planta:** o Fogo-fátuo segue o inimigo mais próximo, não o centro do grupo; a cura da Bolha Saltitante e o
  escudo de folhas são só do jogador.
- **Companheiros:** não gastam Revancha, não pagam vida nem aceleram; alguns efeitos de evolução usam a área do jogador.

## Estados de tipo

Todos os estados do web existem no port: Queimadura, Veneno, Encharcado, Paralisia, Drenado, Confusão, Cegueira,
Infestação, Ancorado, Vulnerável, Anticura e Medo (Sombrio), Ferida (Dragão), Fraqueza (Fada), Armadura rota e Ímã (Aço),
e o Frio (Gelo). Esta tabela dizia que Sombrio, Dragão, Fada e Aço ainda faltavam; estava desatualizada (conferido no
código em 2026-12-08: `wild_enemy.gd`, `balance.gd`, planos de cada tipo).

## Por tipo

Visual: **feito** ou **provisório** (o visual próprio dos tipos provisórios vem na fatia de cada tipo). Mecânica: campos do
golpe que nenhum script lê (além do estado do tipo).

| Tipo | Ataques | Visual feito | Provisório |
| --- | --- | --- | --- |
| Fogo | 10 | 10 | 0 |
| Água | 8 | 8 | 0 |
| Planta | 10 | 10 | 0 |
| Elétrico | 5 | 5 | 0 |
| Psíquico | 11 | 11 | 0 |
| Veneno | 8 | 8 | 0 |
| Normal | 13 | 13 | 0 |
| Inseto | 9 | 9 | 0 |
| Sombrio | 10 | 10 | 0 |
| Dragão | 10 | 10 | 0 |
| Fada | 10 | 10 | 0 |
| Lutador | 10 | 10 | 0 |
| Voador | 8 | 8 | 0 |
| Fantasma | 10 | 10 | 0 |
| Terra | 13 | 13 | 0 |
| Gelo | 10 | 10 | 0 |
| Pedra | 10 | 10 | 0 |
| Aço | 10 | 10 | 0 |

### Fogo

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Brasa (`ember`) | projectile | feito | — | ok |
| Lança-chamas (`flamethrower`) | jet | feito | — | ok |
| Giro de Fogo (`fire-spin`) | orbit | feito | — | ok |
| Onda de Calor (`heat-wave`) | pulse | feito | — | ok |
| Fogo Fátuo (`will-o-wisp`) | turret | feito | — | ok |
| Roda de Fogo (`flame-wheel`) | trail | feito | — | ok |
| Ataque de Chamas (`flame-charge`) | dash | feito | — | ok |
| Soco de Fogo (`fire-punch`) | melee | feito | — | ok |
| Erupção (`eruption`) | meteor | feito | — | ok |
| Superaquecimento (`overheat`) | charge | feito | — | ok |

### Água

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Jato d'Água (`water-gun`) | projectile | feito | — | ok |
| Bolha (`bubble`) | nova | feito | — | ok |
| Hidrobomba (`hydro-pump`) | beam | feito | — | ok |
| Raio de Bolhas (`bubble-beam`) | jet | feito | — | ok |
| Hidrocorte (`aqua-cutter`) | melee | feito | — | ok |
| Bolha Saltitante (`bouncy-bubble`) | bounce | feito | — | ok |
| Shuriken d'Água (`water-shuriken`) | projectile | feito | — | ok |
| Redemoinho (`whirlpool`) | vortex | feito | — | ok |

### Planta

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Chicote de Vinha (`vine-whip`) | melee | feito | — | ok |
| Folha Navalha (`razor-leaf`) | projectile | feito | — | ok |
| Tempestade de Folhas (`leaf-storm`) | aura | feito | — | ok |
| Gigadreno (`giga-drain`) | aura | feito | — | ok |
| Bomba de Sementes (`seed-bomb`) | projectile | feito | — | ok |
| Bola de Energia (`energy-ball`) | homing | feito | — | ok |
| Raio Solar (`solar-beam`) | charge | feito | — | ok |
| Tornado de Folhas (`leaf-tornado`) | projectile | feito | — | ok |
| Semente Metralhadora (`bullet-seed`) | projectile | feito | — | ok |
| Abrir Caminho (`trailblaze`) | dash | feito | — | ok |

### Elétrico

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Choque do Trovão (`thunder-shock`) | projectile | feito | — | ok |
| Descarga (`discharge`) | aura | feito | — | ok |
| Relâmpago (`thunderbolt`) | chain | feito | — | ok |
| Onda de Trovão (`thunder-wave`) | stun | feito | — | ok |
| Bola Elétrica (`electro-ball`) | bounce | feito | — | ok |

### Psíquico

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Confusão (`confusion`) | projectile | feito | — | ok |
| Psicorraio (`psybeam`) | beam | feito | — | ok |
| Psíquico (`psychic`) | nova | feito | — | ok |
| Corte Psíquico (`psycho-cut`) | boomerang | feito | — | ok |
| Extrassensorial (`extrasensory`) | shove | feito | — | ok |
| Bola de Névoa (`mist-ball`) | homing | feito | — | ok |
| Psicocolisão (`psyshock`) | chain | feito | — | ok |
| Visão do Futuro (`future-sight`) | meteor | feito | — | ok |
| Teletransporte (`teleport`) | dash | feito | — | ok |
| Sala Invertida (`trick-room`) | vortex | feito | — | ok |
| Poder Armazenado (`stored-power`) | orbit | feito | — | ok |

### Veneno

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Lama Tóxica (`sludge`) | projectile | feito | — | ok |
| Ferrão Venenoso (`poison-sting`) | projectile | feito | — | ok |
| Tóxico (`toxic`) | trail | feito | — | ok |
| Espinhos Tóxicos (`toxic-spikes`) | mine | feito | — | ok |
| Spray Ácido (`acid-spray`) | bounce | feito | — | ok |
| Venenochoque (`venoshock`) | homing | feito | — | ok |
| Onda de Lama (`sludge-wave`) | pulse | feito | — | ok |
| Corte Venenoso (`cross-poison`) | melee | feito | — | ok |

### Normal

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Investida (`tackle`) | melee | feito | — | ok |
| Ataque Rápido (`quick-attack`) | dash | feito | — | ok |
| Pancada (`body-slam`) | melee | feito | — | ok |
| Hipervoz (`hyper-voice`) | nova | feito | — | ok |
| Substituição (`substitute`) | turret | feito | — | ok |
| Hiper-raio (`hyper-beam`) | charge | feito | — | ok |
| Giro Rápido (`rapid-spin`) | spin | feito | — | ok |
| Superpresa (`super-fang`) | melee | feito | — | ok |
| Rapidez (`swift`) | homing | feito | — | ok |
| Triataque (`tri-attack`) | projectile | feito | — | ok |
| Explosão (`explosion`) | pulse | feito | — | ok |
| Falso Golpe (`fake-out`) | gust | feito | — | ok |
| Retaliação (`retaliate`) | homing | feito | — | ok |

### Inseto

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Picada (`bug-bite`) | melee | feito | — | ok |
| Teia (`string-shot`) | mine | feito | — | ok |
| Zumbido (`bug-buzz`) | aura | feito | — | ok |
| Míssil de Espinhos (`pin-missile`) | projectile | feito | — | sem evolução (como no web) |
| Megachifre (`megahorn`) | melee | feito | — | sem evolução (como no web) |
| Vento Prateado (`silver-wind`) | gust | feito | — | sem evolução (como no web) |
| Agulha Dupla (`twinneedle`) | sting | feito | — | sem evolução (como no web) |
| Feixe Sinal (`signal-beam`) | sweep | feito | — | ok |
| Ida e Volta (`u-turn`) | dash | feito | — | ok |

### Sombrio

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Mordida (`bite`) | melee | feito | — | ok (segunda mordida em quem fugiu) |
| Pulso Sombrio (`dark-pulse`) | nova | feito | — | ok (segunda onda) |
| Sombra Noturna (`night-shade`) | aura | feito | — | ok (rouba Trama de quem morre dentro) |
| Soco Enganador (`sucker-punch`) | homing | feito | — | ok (assusta com 2 de Anticura) |
| Talho Noturno (`night-slash`) | spin | feito | — | ok (corte em cruz) |
| Rosnado (`snarl`), novo | cone | feito | — | ok (+3 projéteis, medo de 1,8 s) |
| Perseguição (`pursuit`), novo | dash | feito | — | ok (segunda corrida) |
| Derrubar (`knock-off`), novo | melee | feito | — | ok (medo com 2 de Anticura) |
| Retaliação (`payback`), novo | shove | feito | — | ok (devolve 90%) |
| Ladrão (`thief`), novo | homing | feito | — | ok (35% de chance, +1 projétil) |

### Dragão

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Fúria do Dragão (`dragon-rage`) | beam | feito | — | ok (ramos até os mais feridos) |
| Sopro do Dragão (`dragon-breath`) | cone | feito | — | ok (cortina de brasas) |
| Garra de Dragão (`dragon-claw`) | melee | feito | — | ok (bote) |
| Ultrage (`outrage`) | spin | feito | — | ok (rugido final, sem cansaço) |
| Meteoro do Dragão (`draco-meteor`) | meteor | feito | — | ok (fragmentos que explodem) |
| Pulso do Dragão (`dragon-pulse`) | homing | feito | — | ok (3 saltos, atravessa) |
| Cauda do Dragão (`dragon-tail`) | melee | feito | — | ok (volta pela frente) |
| Rajada de Escamas (`scale-shot`) | projectile | feito | — | ok (furam com Muda 3) |
| Fenda Espacial (`spacial-rend`) | vortex | feito | — | ok (fendas em X) |
| Dracoflechas (`dragon-darts`), novo | boomerang | feito | — | ok (Dracoflechas Gêmeas: estouro ao virar) |

### Fada

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Vento de Fada (`fairy-wind`) | nova | feito | — | ok (segunda espiral ao contrário) |
| Brilho Deslumbrante (`dazzling-gleam`) | aura | feito | — | ok (o clarão atordoa) |
| Beijo Drenante (`draining-kiss`) | homing | feito | — | ok (relança) |
| Brincadeira Brutal (`play-rough`) | melee | feito | — | ok (nuvem rolando) |
| Voz Desarmante (`disarming-voice`) | shove | feito | — | ok (Fraqueza no teto) |
| Explosão Lunar (`moonblast`) | meteor | feito | — | ok (lascas) |
| Fechadura de Fada (`fairy-lock`) | mine | feito | — | ok (puxa para dentro) |
| Quebra Espiritual (`spirit-break`) | dash | feito | — | ok (volta ao ponto de partida) |
| Encanto (`charm`), novo | homing | feito | — | ok (Encanto Duplo: segundo coração e rebote) |
| Névoa Encantada (`misty-terrain`), novo | vortex | feito | — | ok (Névoa Densa: estouro ao fim) |

### Lutador

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Golpe de Caratê (`karate-chop`) | melee | feito | — | ok (Corte Cruzado) |
| Esfera de Aura (`aura-sphere`) | projectile | feito | — | ok (racha em 3) |
| Chute Giratório (`rolling-kick`) | spin | feito | — | ok (anel e chute final) |
| Onda de Vácuo (`vacuum-wave`) | shove | feito | — | ok (puxa e estoura) |
| Soco Dinâmico (`dynamic-punch`) | stun | feito | — | ok (cratera dupla e estilhaços) |
| Soco Mach (`mach-punch`), novo | dash | feito | — | ok (3 socos) |
| Combate Corpo a Corpo (`close-combat`), novo | jet | feito | — | ok (Último Soco) |
| Explosão Focal (`focus-blast`), novo | charge | feito | — | ok (4 esferas) |
| Quebra-Telha (`brick-break`), novo | melee | feito | — | ok (onda quebradora) |
| Soco Crescente (`power-up-punch`), novo | melee | feito | — | ok (Soco Poderoso) |

Pares (sem texto na carta): Onda de Vácuo agrupa e os golpes de área batem ×1,3; Quebra-Telha em atordoado dá crítico;
Soco Crescente alimenta Fortalecer e Dança da Vitória; Explosão Focal engole Esferas de Aura; Combate Corpo a Corpo
perde menos defesa com os potenciadores.

### Voador

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Rajada (`gust`) | orbit | feito | — | ok |
| Ataque de Asa (`wing-attack`) | melee | feito | — | ok |
| Ás dos Ares (`aerial-ace`) | dash | feito | — | ok |
| Remoinho (`whirlwind`) | shove | feito | — | ok |
| Corte Aéreo (`air-slash`) | homing | feito | — | ok |
| Furacão (`hurricane`) | vortex | feito | — | ok |
| Cortador de Ar (`air-cutter`) | cone | feito | — | ok |
| Pássaro Bravo (`brave-bird`) | dash | feito | — | ok |

### Fantasma

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Lambida (`lick`) | melee | feito | — | ok |
| Bola Sombria (`shadow-ball`) | projectile | feito | — | ok (edgeBlast) |
| Feitiço (`hex`) | chain | feito | — | ok (curse; ×1,7 contra dano contínuo ou lento) |
| Sombra Furtiva (`shadow-sneak`) | homing | feito | — | ok (flame) |
| Vento Sinistro (`ominous-wind`) | vortex | feito | — | ok (endBlast) |
| Últimas Honras (`last-respects`) | turret | feito | — | ok |
| Osso Sombrio (`shadow-bone`) | projectile | feito | — | ok (splinter) |
| Ladrão Espectral (`spectral-thief`) | dash | feito | — | ok (twin) |
| Laço Espiritual (`spirit-shackle`), novo | nova | feito | — | ok |
| Rancor (`grudge`), novo | nova | feito | — | ok |

### Terra

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Tiro de Lama (`mud-shot`) | nova | feito | — | ok |
| Tremor (`bulldoze`) | aura | feito | — | ok |
| Ossomerangue (`bonemerang`) | boomerang | feito | — | ok |
| Espinhos (`spikes`) | mine | feito | — | ok |
| Tumba de Areia (`sand-tomb`) | vortex | feito | — | ok |
| Magnitude (`magnitude`) | quake | feito | — | ok |
| Cavar (`dig`) | dash | feito | — | ok |
| Bomba de Lama (`mud-bomb`) | projectile | feito | — | ok |
| Campo de Areia (`sand-field`) | vortex | feito | — | ok |
| Clava de Osso (`bone-club`) | melee | feito | — | ok |
| Birra (`stomping-tantrum`) | stun | feito | — | ok |
| Mil Flechas (`thousand-arrows`) | meteor | feito | — | ok |
| Corrida Perfurante (`drill-run`) | jet | feito | — | ok |

### Gelo

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Raio de Gelo (`ice-beam`) | beam | feito | — | ok (Ventisca: cristal no fim do raio) |
| Neve em Pó (`powder-snow`) | aura | feito | — | ok (Vento Gelado: onda de frio a cada 3 pulsos) |
| Granizo (`hail`) | meteor | feito | — | ok (Alude: campo de gelo) |
| Estilhaço de Gelo (`ice-shard`) | homing | feito | — | ok (Carambano: parte em cone com 4 de Frio) |
| Liofilização (`freeze-dry`) | stun | feito | — | ok (Frio Polar: congelados explodem) |
| Nevasca (`blizzard`), novo | nova | feito | — | ok (+8 ondas, 3 de Frio) |
| Sopro Gélido (`frost-breath`), novo | cone | feito | — | ok (+3 projéteis, cone mais aberto) |
| Lança de Gelo (`icicle-spear`), novo | projectile | feito | — | ok (+2 lanças, +1 perfuração) |
| Avalanche (`avalanche`), novo | shove | feito | — | ok (×3 em congelado) |
| Raio Aurora (`aurora-beam`), novo | beam | feito | — | ok (4 de Fraqueza) |

### Pedra

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Arremesso de Pedra (`rock-throw`) | projectile | feito | — | ok (Pedra Afiada: 3 lascas) |
| Deslize de Pedras (`rock-slide`) | meteor | feito | — | ok (Armadilha de Pedras: entulho que racha) |
| Tumba de Rochas (`rock-tomb`) | stun | feito | — | ok (Cabeçada: 3 pilares) |
| Poder Ancestral (`ancient-power`) | orbit | feito | — | ok (Tempestade de Diamantes) |
| Gema do Poder (`power-gem`) | bounce | feito | — | ok (Raio Meteórico: anel) |
| Pedras Furtivas (`stealth-rock`), novo | mine | feito | — | ok (Campo Rochoso) |
| Rajada de Pedras (`rock-blast`), novo | projectile | feito | — | ok (Rajada Dupla) |
| Gume de Pedra (`stone-edge`), novo | quake | feito | — | ok (Muralha de Gumes) |
| Rolamento (`rollout`), novo | projectile | feito | — | ok (Avalanche) |
| Detonação Rochosa (`rock-wrecker`), novo | charge | feito | — | ok (Detonação Dupla) |

Estado Fragmentado (do `shatter` do web): cada golpe de Pedra deixa Astilhas e o dano recebido vaza para os vizinhos num estouro.
Pares (sem texto na carta): o Deslize estoura as Pedras Furtivas; o Rolamento engole as Pedras Furtivas; a Detonação arranca as
pedrinhas cravadas da Rajada; a Gema ricocheteia nas rochas orbitais; Tempestade de Areia reforça o estouro; Polir Rocha acelera o Rolamento.

### Aço

| Golpe | Forma | Visual | Mecânica não lida | Evolução |
| --- | --- | --- | --- | --- |
| Garra de Metal (`metal-claw`) | melee | feito | — | ok (segundo talho do outro lado) |
| Canhão de Clarão (`flash-cannon`) | beam | feito | — | ok (trilho no chão que imanta) |
| Soco Meteoro (`meteor-mash`) | meteor | feito | — | ok (esmaga: puxa os marcados e gasta Ímã) |
| Tiro Espelhado (`mirror-shot`) | bounce | feito | — | ok (estilhaços no último salto) |
| Girobola (`gyro-ball`) | spin | feito | — | ok (última volta pesada) |
| Espinhos de Aço (`steel-spikes`) | mine | feito | — | ok (canteiro) |
| Cabeçada de Ferro (`iron-head`) | dash | feito | — | ok (segunda cabeçada) |
| Bomba Ímã (`magnet-bomb`) | homing | feito | — | ok (gruda, puxa e imanta no estouro) |
| Soco Bala (`bullet-punch`), novo | melee | feito | — | ok (quarto soco que atordoa) |
| Corpo Pesado (`heavy-slam`), novo | shove | feito | — | ok (onda de choque em anel) |

## Capturas

![visual feito](ataques-visual-feito.png)

![provisório 1](ataques-visual-provisorio-1.png)

![provisório 2](ataques-visual-provisorio-2.png)
