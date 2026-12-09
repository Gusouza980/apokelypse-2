extends Node2D

## Efeitos curtos de fogo em lote (docs/plans/2026-11-29-vfx-fogo-golpes.md): explosões, clarões,
## chão queimado, aviso de queda, chão em chamas, onda de calor, golpe em arco, rastro de investida e
## rocha de lava. Sem nó por efeito: cada camada é um MultiMeshInstance2D com um shader, estado em
## arrays paralelos e remoção por troca com o último (CLAUDE.md 1.2). Um nó por mundo, criado sob
## demanda no grupo "world".
## Também desenha os efeitos de Água (plano golpes-agua-planta, T3; desenho novo em
## visual-agua-planta-fogo, T2): duas camadas a mais, no ar e no chão, com shaders/fx_water.gdshader. A máquina em lote é a mesma; só o shader muda.
## E os de Planta (T4): mais duas camadas, com shaders/fx_grass.gdshader.
## Elétricos (plano golpes-eletrico-normal, T2): uma camada no ar com shaders/fx_electric.gdshader.
## E_WAVE segue o jogador (a Onda de Trovão sai do Pokémon e anda com ele).
## Normais (T3): uma camada no ar com shaders/fx_normal.gdshader. Casco, carga, seta e veia seguem o
## jogador.
## Luz (T3b): duas camadas somadas à cena com shaders/fx_glow.gdshader, no ar (acima de tudo) e no
## chão (abaixo dos personagens). E uma camada Normal no chão (rachadura, trilha queimada, onda de
## choque). E uma camada de marcas no chão (plano visual-agua-planta-fogo, T1): chão molhado, grama
## pisada e terra revirada, com shaders/fx_marks.gdshader.
## Psíquicos (plano golpes-psiquico-veneno, T3): uma camada no ar e uma no chão com
## shaders/fx_psychic.gdshader (névoa, sala, eco, olho, queda, psicorraio, elo, estalo, onda,
## tontura e fenda). A tontura sobre os confusos tem camada própria (pode haver centenas, e a camada
## cheia descarta o mais antigo: não pode apagar a névoa nem a sala).
## Veneno (T4): uma camada no ar e uma no chão com shaders/fx_poison.gdshader (respingo, poça,
## espinho, corte em X, onda de lama, estouro, chiado) e as bolhas sobre os envenenados numa camada
## própria, pelo mesmo motivo da tontura. (Os orbes do Poder Guardado saíram daqui: são desenhados a cada
## tique na camada viva do AreaSystem de quem lançou, um quad por orbe.)
## Estados de tipo (plano estados-de-tipo, T2): gotas do Encharcado, faíscas da Paralisia e semente
## do Drenado numa camada própria com shaders/fx_status.gdshader.
## Formas corrigidas (plano 2026-12-04-ataques-erros-e-evolucao, T3): uma camada no ar e uma no chão com
## shaders/fx_forms.gdshader (vento, palmas, agulhada, tremor, sopro, corte de ar, estalo do sinal).
## E no T4: aviso e impacto das zonas de atordoar, chão congelado, estouro e anel do boneco isca (os
## fantasmas e o boneco vivo são uma camada do próprio AreaSystem, com o mesmo shader e o mesmo quad).
## Regras especiais de evolução (visual das evoluções): três camadas com shaders/fx_evo.gdshader, no ar
## (estrela, língua, cometa, coluna, golpe interrompido), no chão (ar em chamas, aviso da rocha gigante,
## sombra) e uma só para a combustão, que pode estourar em dezenas de alvos no mesmo quadro (a camada
## cheia descarta a mais antiga sem apagar as outras; o Combat ainda limita quantas por quadro).
## Regras de Normal (visual das regras de Normal, base e evolução): três camadas com shaders/fx_normal_evo.gdshader,
## no ar, no chão e uma só para os estouros pequenos (reação em cadeia da Explosão e faíscas do Triataque, que
## podem ser dezenas no mesmo quadro; o AreaSystem também limita quantos por tique).
## Regras de Psíquico e Veneno (visual das regras de Psíquico e Veneno): três camadas com
## shaders/fx_psy_venom_evo.gdshader, no ar (ricochete, virada, implosões, laço, Desvarío, estouro do orbe, gás,
## chuva ácida), no chão (fio dos ecos, batida da sala, chão corroído, fosso de lama) e uma só para os que podem vir
## às dezenas (estalo da divisão, saída do giro, mira, nascimento do orbe, bomba de lama, ferrão que atravessa,
## estouro do Venenochoque; o ShotSystem também limita a um de cada a cada 0,04 s).
## Golpes Voadores (plano golpes-voador, T5): quatro camadas com shaders/fx_flying.gdshader, no ar (asa, cortes, rastros,
## aura e golpe final, giro, Remoinho, coluna do Furacão), no chão, uma para os sopros pequenos (tiros desfeitos, tranco,
## corte em X, lâmina partida: podem ser dezenas) e uma só para a Cegueira sobre os inimigos (pode haver centenas).
## Golpes de Inseto (plano golpes-inseto, T4): três camadas com shaders/fx_bug.gdshader, no ar (mandíbulas, chifre,
## Zumbido, Vento Prateado e Agulha Dupla, que eram F_GUST e F_STAB das formas, Ida e Volta, estouro da Teia), no chão
## (sulco do chifre, marcas da investida) e uma só para o acerto das agulhas do Míssil de Espinhos (podem ser dezenas).
## Golpes de Terra (plano golpes-terra, T5): quatro camadas com shaders/fx_earth.gdshader, no ar (estouros, respingo, Clava,
## coluna, estaca, erupção), no chão (pulso do Tremor, cratera, sulco e montinho do Cavar, mancha de lama, elo da cadeia),
## uma para os estalos pequenos (acertos dos tiros de Terra: podem ser dezenas) e uma só para o Ancorado sobre os inimigos
## (pode haver centenas).
## Golpes de Lutador (plano golpes-lutador, T5): quatro camadas com shaders/fx_fight.gdshader, no ar (cutelo, socos, chutes,
## ondas do vácuo, rastro do Soco Mach, saraivada, Último Soco, carga e explosão da Explosão Focal, pulso do Soco Crescente),
## no chão (onda de choque com poeira, cratera, fenda, aviso do Megasoco), uma para as estrelas de impacto (podem ser
## dezenas) e uma só para o Vulnerável e os Agrupados sobre os inimigos (pode haver centenas).
## Golpes de Pedra (plano golpes-pedra, T5): quatro camadas com shaders/fx_rock_type.gdshader, no ar (estouros de pedra, pilares e
## jaula da Cabeçada, lajes da Tumba, lâminas do Gume, Detonação, anel da gema, Avalanche, pedras furtivas e os pares), no chão
## (cratera, fenda do Gume, anel de poeira), uma para os estalos pequenos (estouro das Astilhas e lascas dos acertos: podem ser
## dezenas) e uma só para o Fragmentado e as pedras cravadas sobre os inimigos (pode haver centenas).
## Golpes de Dragão (plano golpes-dragao, T6): quatro camadas com shaders/fx_dragon_type.gdshader, no ar (raio da Fúria, garra,
## cauda, Enfado e rugido, impacto e fragmentos do Meteoro, ramos, bote, fenda, sopro, salto do Pulso e os pares), no chão
## (cratera, anel do rugido), uma para os acertos pequenos (podem ser dezenas) e uma só para a Ferida sobre os inimigos (pode
## haver centenas). O brilho vem das camadas de luz (LIGHT_DRAGON e LIGHT_DRAGON_CYAN).
## Golpes de Fada (plano golpes-fada, T6): quatro camadas com shaders/fx_fairy_type.gdshader (liso, alfa pré-multiplicado: brilho
## somado e pintura na mesma passada), no ar (aura do Brilho e clarão, briga, eco, impacto da lua, investida, soco, fechadura que
## salta, estouro da névoa, cura e relançamento do beijo, rebote do Encanto, selo, flor do Vento e os pares), no chão (marca da lua,
## anel que prende, puxão, onda da névoa), uma para os acertos pequenos (podem ser dezenas) e uma só para a Fraqueza sobre os
## inimigos (pode haver centenas). Luzes LIGHT_FAIRY (rosa) e LIGHT_FAIRY_SILVER.
## Golpes de Aço (plano golpes-aco, T6): quatro camadas com shaders/fx_steel_type.gdshader (liso, alfa pré-multiplicado), no ar (talhos,
## soco, feixe, clarão de lente, pouso do punho, Girobola, espinhos, cabeçada, Corpo Pesado, estouro da bomba, estilhaços, esmagar e o
## lançamento dos potenciadores), no chão (cratera, chão rachado, onda de choque e o aviso dela), uma para os acertos pequenos (podem ser
## dezenas) e uma só para o Ímã e a Armadura rota sobre os inimigos (pode haver centenas). Luzes LIGHT_STEEL (branco frio) e LIGHT_MAGNET.
## Golpes de Sombrio (plano golpes-sombrio, T6): quatro camadas com shaders/fx_dark_type.gdshader (liso, alfa pré-multiplicado), no ar
## (fauces da Mordida e a segunda mordida, onda do Pulso, fiapos da Sombra, lâmina do Talho e o corte em cruz, bafo do Rosnado, rastro da
## Perseguição, patada do Derrubar, espinhos da Retaliação, lançamento dos potenciadores e a alma roubada), no chão (poça da Sombra, chão
## rachado, sombra sob a segunda mordida), uma para os acertos pequenos (podem ser dezenas) e uma só para a Anticura e o Medo sobre os
## inimigos (pode haver centenas). Luzes LIGHT_DARK (violeta-magenta) e LIGHT_FEAR (lilás).
## Golpes de Fantasma (plano golpes-fantasma, T6): quatro camadas com shaders/fx_ghost_type.gdshader (liso, alfa pré-multiplicado,
## translúcido), no ar (língua da Lambida, estouro da Bola, fios e olho do Feitiço, estouro do Vento, corrida e salto do Ladrão, estilhaços
## do Osso, corrente do Laço, alma da névoa filha, lançamento dos potenciadores, nascimento das Últimas Honras), no chão (sombra do salto,
## anel de ectoplasma, pegada fantasma), uma para os acertos pequenos (podem ser dezenas) e uma só para a Maldição e o preso pelo Laço
## sobre os inimigos (pode haver centenas). Luzes LIGHT_GHOST (azul-fantasma) e LIGHT_GHOST_GREEN (verde-espectral).
## Golpes de Gelo (plano golpes-gelo, T6): quatro camadas com shaders/fx_ice_type.gdshader (liso, alfa pré-multiplicado), no ar (Raio de
## Gelo, Raio Aurora, Neve em Pó, estouro do Granizo, cristal da Ventisca e os estouros de gelo, Liofilização, Nevasca, Sopro Gélido,
## Avalanche, lançamento dos potenciadores, lascas do Carambano), no chão (geada, onda de frio, aviso da Liofilização), uma para os acertos
## pequenos (podem ser dezenas) e uma só para o Frio, o quebradiço e o congelado sobre os inimigos (pode haver centenas). Luzes LIGHT_ICE
## (branco-azulado glacial) e LIGHT_AURORA (verde-ciano).

const QUAD_PX := 64.0 ## igual a FireVfx.QUAD_PX: quad de ±32 px (ver o achado do snap no plano)
const CAP := 192
const FLOATS := 12

enum { FLARE, BLAST, SCORCH, MARK, PATCH, WAVE, SLASH, STREAK,
	ROCK, W_RIPPLE, W_POP, W_BEAM, W_JET, W_BLADE, W_WHIRL, G_VINE,
	G_STORM, G_DRAIN, G_POLLEN, G_ENERGY, G_SUN, G_CHARGE, G_BURST, E_SPARK,
	N_SHELL, N_CHARGE, N_ARROW, N_BEAM, N_STREAK, N_SLASH, N_VEIN, L_FLASH,
	L_HOLD, L_STREAK, L_GROUND, E_STRIKE, E_WAVE, N_CRACK, N_SCORCH, N_RING,
	N_SHOCK, M_WET, M_GRASS, M_DIRT, P_MIST, P_ZONE, P_ECHO, P_EYE,
	P_FALL, P_BEAM, P_LINK, P_SNAP, P_WAVE, P_DAZE, P_BLINK, V_SPLAT,
	V_PUDDLE, V_SPIKE_AIR, V_SPIKE, V_X, V_WAVE, V_BURST, V_SIZZLE, V_BUBBLE,
	S_DRIP, S_SPARK, S_SEED, G_VINE_BACK, W_WHIRL_TOP,
	F_GUST, F_CLAP, F_STAB, F_QUAKE, F_BREATH, F_SWOOSH, F_SIGNAL,
	F_ZONE_WARN, F_ZONE_HIT, F_FROST, F_DOLL_POP, F_LURE,
	E_STAR, E_TONGUE, E_COMET, E_PILLAR, E_COMBUST, E_CUT, E_HAZE, E_GIANT, E_SHADOW,
	NE_WAVE, NE_PUNCH, NE_IMPACT, NE_RAGE, NE_FANG, NE_CHUNK, NE_BOOM, NE_SCAR, NE_POP, NE_PRISM, NE_SPLIT,
	NE_STAR, NE_RETICLE, NE_EXCLAIM, NE_FOCUS, NE_UPROAR, NE_STUN, NE_SPEED, NE_PRIORITY, NE_LAP, NE_TRIHIT,
	PE_SPLIT, PE_LAUNCH, PE_RICO, PE_TURN, PE_IMPLODE, PE_MIST, PE_LOOP, PE_DESV, PE_TWIN, PE_BEAT,
	PE_ORB_POP, PE_ORB_BORN, PE_LOCK, VE_SLUDGE, VE_THRU, VE_GAS, VE_RAIN, VE_ACID, VE_VENOM, VE_MOAT,
	FL_WING, FL_ACE, FL_DASH, FL_BRAVE, FL_AURA, FL_FINISH, FL_SPIN, FL_WHIRL, FL_PUFF, FL_XCUT, FL_SPLIT, FL_TOSS,
	FL_RESET, FL_BLIND, FL_G_WHIRL, FL_G_DASH, FL_G_TOSS,
	BG_BITE, BG_HORN, BG_BUZZ, BG_UTURN, BG_WEB_POP, BG_NEEDLE, BG_G_HORN, BG_G_UTURN,
	GR_PULSE, GR_CRATER, GR_FURROW, GR_MOUND, GR_STAIN, GR_LINK, GR_BURST, GR_SPLASH, GR_CLUB, GR_COLUMN, GR_STAKE,
	GR_ERUPT, GR_POP, GR_ROOT,
	FT_CHOP, FT_PUNCH, FT_BRICK, FT_KICK, FT_AXE, FT_PRESS, FT_SUCK, FT_BURST, FT_DASH, FT_FISTS, FT_LAST, FT_CHARGE,
	FT_BOOM, FT_FEED, FT_CROSS, FT_SIPHON, FT_STAR, FT_SHOCK, FT_CRACK, FT_RIFT, FT_TWIN_WARN, FT_VULN, FT_GROUP,
	RK_BURST, RK_PILLAR, RK_PILLAR_POP, RK_TOMB, RK_EDGE, RK_WRECK, RK_GEM_RING, RK_ROLL_BOOM, RK_SPLIT, RK_EAT, RK_STICK_POP,
	RK_RIP, RK_DETONATE, RK_TOUCH, RK_CRUMBLE, RK_RUBBLE, RK_CRATER, RK_FISSURE, RK_RING, RK_SHATTER, RK_CHIP, RK_SHAT,
	DR_BEAM, DR_CLAW, DR_TAIL, DR_RAGE, DR_ROAR, DR_IMPACT, DR_SHARD, DR_FORK, DR_POUNCE, DR_RIFT, DR_DART_POP, DR_BREATH,
	DR_LEAP, DR_CRESC, DR_SOUL, DR_EMBER_POP, DR_HIT, DR_FRAG, DR_DODGE, DR_EMBER_BORN, DR_CRATER, DR_ROAR_RING, DR_WOUND,
	FY_GLEAM, FY_BRAWL, FY_ECHO, FY_MOON, FY_SPIRIT, FY_BOWL, FY_LOCK_SNAP, FY_MIST_BURST, FY_HEAL, FY_RELAUNCH, FY_CHARM_HOP,
	FY_LOCK_CROSS, FY_GLINT, FY_BLOOM, FY_SEAL, FY_HIT, FY_CRATER, FY_LOCK_HOLD, FY_LOCK_PULL, FY_MIST_GLOW, FY_WEAK,
	ST_CLAW, ST_PUNCH, ST_BEAM, ST_FLARE, ST_METEOR, ST_GYRO, ST_SPIKES, ST_DASH, ST_SLAM, ST_BOMB, ST_SHARDS, ST_CRUSH, ST_CAST,
	ST_HIT, ST_CRATER, ST_CRACK, ST_SHOCK, ST_SHOCK_WARN, ST_MARK,
	DK_BITE, DK_LEAP, DK_PULSE, DK_SHADE, DK_SLASH, DK_XSLASH, DK_SNARL, DK_DASH, DK_KNOCK, DK_PAYBACK, DK_CAST, DK_SOUL,
	DK_HIT, DK_POOL, DK_CRACK, DK_SHADOW, DK_CURSE, DK_FEAR,
	GH_LICK, GH_BALL_POP, GH_HEX, GH_HEX_EYE, GH_WIND_END, GH_THIEF, GH_THIEF_POP, GH_BONE_CONE, GH_LINK, GH_BIRTH, GH_CAST, GH_SUMMON,
	GH_HIT, GH_POOL, GH_RING, GH_STEP, GH_CURSE, GH_BIND,
	IC_BEAM, IC_AURORA, IC_SNOW, IC_HAIL_POP, IC_CRYSTAL, IC_SHATTER, IC_DRY, IC_BLIZZ, IC_BREATH, IC_AVALANCHE, IC_CAST, IC_CONE,
	IC_HIT, IC_FROST, IC_WAVE, IC_DRY_WARN, IC_COLD, IC_FROZEN }

## Camada e modo de cada tipo (modo vai em INSTANCE_CUSTOM.w).
const LAYER_OF: Array[int] = [1, 1, 0, 0, 0, 2, 2, 2, 3, 5, 4, 4, 4, 4, 5, 6, 6, 6, 6, 6, 6, 6, 6, 8,
	9, 9, 9, 9, 9, 9, 9, 10, 10, 10, 11, 8, 8, 12, 12, 9, 12, 13, 13, 13, 14, 15, 14, 14,
	14, 14, 14, 14, 15, 16, 14, 17, 18, 17, 18, 17, 18, 17, 17, 19, 20, 20, 20, 21, 4, 37, 22, 37,
	23, 22, 22, 22, 23, 22, 23, 22, 23, 24, 24, 24, 24, 26, 24, 25, 25, 25, 28, 27, 27, 27, 27, 27,
	27, 28, 29, 27, 27, 27, 27, 27, 27, 27, 27, 27, 27, 28, 29, 32, 32, 30, 30, 30, 30, 30, 30, 31,
	31, 30, 32, 32, 32, 32, 30, 30, 31, 32, 31, 33, 33, 33, 33, 33, 33, 33, 33, 35, 35, 35, 33, 33,
	36, 34, 34, 34, 37, 37, 37, 37, 37, 39, 38, 38,
	41, 41, 41, 41, 41, 41, 40, 40, 40, 40, 40, 40, 42, 43,
	44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 44, 46, 45, 45, 45, 45, 47, 47,
	48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 48, 49, 49, 49, 50, 50, 51,
	52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 52, 54, 54, 54, 54, 53, 53, 55,
	56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 56, 58, 57, 57, 57, 57, 59,
	60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 60, 62, 61, 61, 61, 61, 63,
	64, 64, 64, 64, 64, 64, 64, 64, 64, 64, 64, 64, 66, 65, 65, 65, 67, 67,
	68, 68, 68, 68, 68, 68, 68, 68, 68, 68, 68, 68, 70, 69, 69, 69, 71, 71,
	72, 72, 72, 72, 72, 72, 72, 72, 72, 72, 72, 72, 74, 73, 73, 73, 75, 75]
const MODE_OF: Array[float] = [0.0, 0.0, 0.0, 1.0, 2.0, 0.0, 1.0, 2.0, 0.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 2.0,
	4.0, 5.0, 6.0, 7.0, 9.0, 10.0, 11.0, 0.0, 2.0, 3.0, 1.0, 3.0, 4.0, 12.0, 13.0, 14.0, 15.0, 0.0, 1.0, 2.0, 0.0, 1.0, 2.0, 3.0,
	4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 0.0, 1.0, 2.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 0.0, 1.0, 2.0, 0.0, 6.0, 3.0, 1.0, 4.0,
	3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 13.0, 14.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 8.0, 9.0, 10.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0,
	6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 18.0, 19.0, 20.0, 0.0, 1.0, 2.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0,
	11.0, 13.0, 14.0, 22.0, 15.0, 16.0, 17.0, 18.0, 19.0, 20.0, 21.0, 0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0,
	13.0, 20.0, 21.0, 22.0, 0.0, 1.0, 2.0, 5.0, 6.0, 7.0, 20.0, 21.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 20.0, 30.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 14.0, 15.0, 16.0, 20.0, 30.0, 31.0, 32.0, 33.0, 40.0, 41.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 15.0, 30.0, 31.0, 32.0, 40.0, 41.0, 50.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 9.0, 10.0, 12.0, 13.0, 14.0, 15.0, 16.0, 17.0, 30.0, 31.0, 32.0, 33.0, 40.0, 41.0, 50.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 13.0, 14.0, 30.0, 40.0, 41.0, 42.0, 43.0, 50.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 12.0, 30.0, 40.0, 41.0, 42.0, 43.0, 50.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 30.0, 40.0, 41.0, 42.0, 50.0, 51.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 30.0, 40.0, 41.0, 42.0, 50.0, 51.0,
	0.0, 1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0, 9.0, 10.0, 11.0, 30.0, 40.0, 41.0, 42.0, 50.0, 51.0]
## Tipos que andam com o jogador: a posição é guardada relativa a ele.
const FOLLOWS: Array[int] = [N_SHELL, N_CHARGE, N_ARROW, N_VEIN, L_HOLD, E_WAVE, N_RING, V_WAVE, FT_CHARGE, FT_FEED, ST_GYRO,
	DK_SHADE, DK_POOL, DK_SLASH]
## Luz (T3b): cor em `extra` (ver shaders/fx_glow.gdshader).
enum { LIGHT_ELECTRIC, LIGHT_WHITE, LIGHT_HYPER, LIGHT_WARM, LIGHT_PARALYSIS, LIGHT_LIFE, LIGHT_SUN,
	LIGHT_PSYCHIC, LIGHT_DRAGON, LIGHT_DRAGON_CYAN, LIGHT_FAIRY, LIGHT_FAIRY_SILVER, LIGHT_STEEL, LIGHT_MAGNET,
	LIGHT_DARK, LIGHT_FEAR, LIGHT_GHOST, LIGHT_GHOST_GREEN, LIGHT_ICE, LIGHT_AURORA }
const SHADERS: Array[String] = [
	"res://shaders/fx_ground.gdshader",
	"res://shaders/fx_blast.gdshader",
	"res://shaders/fx_shape.gdshader",
	"res://shaders/fx_rock.gdshader",
	"res://shaders/fx_water.gdshader",
	"res://shaders/fx_water.gdshader",
	"res://shaders/fx_grass.gdshader",
	"res://shaders/fx_grass.gdshader",
	"res://shaders/fx_electric.gdshader",
	"res://shaders/fx_normal.gdshader",
	"res://shaders/fx_glow.gdshader",
	"res://shaders/fx_glow.gdshader",
	"res://shaders/fx_normal.gdshader",
	"res://shaders/fx_marks.gdshader",
	"res://shaders/fx_psychic.gdshader",
	"res://shaders/fx_psychic.gdshader",
	"res://shaders/fx_psychic.gdshader",
	"res://shaders/fx_poison.gdshader",
	"res://shaders/fx_poison.gdshader",
	"res://shaders/fx_poison.gdshader",
	"res://shaders/fx_status.gdshader",
	"res://shaders/fx_grass.gdshader",
	"res://shaders/fx_forms.gdshader",
	"res://shaders/fx_forms.gdshader",
	"res://shaders/fx_evo.gdshader",
	"res://shaders/fx_evo.gdshader",
	"res://shaders/fx_evo.gdshader",
	"res://shaders/fx_normal_evo.gdshader",
	"res://shaders/fx_normal_evo.gdshader",
	"res://shaders/fx_normal_evo.gdshader",
	"res://shaders/fx_psy_venom_evo.gdshader",
	"res://shaders/fx_psy_venom_evo.gdshader",
	"res://shaders/fx_psy_venom_evo.gdshader",
	"res://shaders/fx_flying.gdshader",
	"res://shaders/fx_flying.gdshader",
	"res://shaders/fx_flying.gdshader",
	"res://shaders/fx_flying.gdshader",
	"res://shaders/fx_bug.gdshader",
	"res://shaders/fx_bug.gdshader",
	"res://shaders/fx_bug.gdshader",
	"res://shaders/fx_earth.gdshader",
	"res://shaders/fx_earth.gdshader",
	"res://shaders/fx_earth.gdshader",
	"res://shaders/fx_earth.gdshader",
	"res://shaders/fx_fight.gdshader",
	"res://shaders/fx_fight.gdshader",
	"res://shaders/fx_fight.gdshader",
	"res://shaders/fx_fight.gdshader",
	"res://shaders/fx_rock_type.gdshader",
	"res://shaders/fx_rock_type.gdshader",
	"res://shaders/fx_rock_type.gdshader",
	"res://shaders/fx_rock_type.gdshader",
	"res://shaders/fx_dragon_type.gdshader",
	"res://shaders/fx_dragon_type.gdshader",
	"res://shaders/fx_dragon_type.gdshader",
	"res://shaders/fx_dragon_type.gdshader",
	"res://shaders/fx_fairy_type.gdshader",
	"res://shaders/fx_fairy_type.gdshader",
	"res://shaders/fx_fairy_type.gdshader",
	"res://shaders/fx_fairy_type.gdshader",
	"res://shaders/fx_steel_type.gdshader",
	"res://shaders/fx_steel_type.gdshader",
	"res://shaders/fx_steel_type.gdshader",
	"res://shaders/fx_steel_type.gdshader",
	"res://shaders/fx_dark_type.gdshader",
	"res://shaders/fx_dark_type.gdshader",
	"res://shaders/fx_dark_type.gdshader",
	"res://shaders/fx_dark_type.gdshader",
	"res://shaders/fx_ghost_type.gdshader",
	"res://shaders/fx_ghost_type.gdshader",
	"res://shaders/fx_ghost_type.gdshader",
	"res://shaders/fx_ghost_type.gdshader",
	"res://shaders/fx_ice_type.gdshader",
	"res://shaders/fx_ice_type.gdshader",
	"res://shaders/fx_ice_type.gdshader",
	"res://shaders/fx_ice_type.gdshader",
]
## z de cada camada: chão abaixo dos personagens; o resto por cima. A 21 (cipó de trás do Chicote de
## Vinha, plano colisao-e-origem-dos-golpes, T3) fica em −1: acima do chão, atrás do Pokémon.
const LAYER_Z: Array[int] = [-2, 3, 3, 4, 3, -2, 3, -2, 3, 3, 5, -1, -2, -2, 3, -2, 4, 3, -2, 4, 4, -1, 4, -2,
	3, -2, 4, 4, -2, 4, 4, -2, 4, 4, -2, 4, 4, 4, -2, 4, 4, -2, 4, 3, 4, -2, 4, 3, 4, -2, 4, 4, 4, -2, 4, 4,
	4, -2, 4, 4, 4, -2, 4, 4, 4, -2, 4, 4, 4, -2, 4, 4, 4, -2, 4, 4]

static var _inst: Node2D

var _layers: Array[FxLayer] = []
var _serial := 0
var _player: Node2D
## Quadros em que todas as camadas ficam à vista com um quad de tamanho zero, para o GL compilar
## cada shader no carregamento, e não no primeiro uso de um golpe no meio da partida (plano
## pico-subida-de-nivel). 2 quadros: o nó pode nascer depois do desenho do quadro em que entrou.
var _warm_frames := 2


class FxLayer:
	var node: MultiMeshInstance2D
	var mm: MultiMesh
	var count := 0
	var from := PackedVector2Array()
	var to := PackedVector2Array()
	var size := PackedVector2Array()
	var age := PackedFloat32Array()
	var life := PackedFloat32Array()
	var angle := PackedFloat32Array()
	var arc := PackedFloat32Array()
	var seed := PackedFloat32Array()
	var extra := PackedFloat32Array()
	var mode := PackedFloat32Array()
	var follow := PackedByteArray() ## 1 = from/to são relativos ao jogador
	## Buffer do MultiMesh: Transform2D (8) + custom (4) por instância, enviado de uma vez por quadro
	## (visual-agua-planta-fogo, T2: duas chamadas ao servidor por instância pesavam com as marcas
	## no chão, que vivem segundos).
	var buffer := PackedFloat32Array()

	func _init(cap: int) -> void:
		buffer.resize(cap * FLOATS)
		follow.resize(cap)
		from.resize(cap)
		to.resize(cap)
		size.resize(cap)
		age.resize(cap)
		life.resize(cap)
		angle.resize(cap)
		arc.resize(cap)
		seed.resize(cap)
		extra.resize(cap)
		mode.resize(cap)

	func remove_at(i: int) -> void:
		var last := count - 1
		from[i] = from[last]
		to[i] = to[last]
		size[i] = size[last]
		age[i] = age[last]
		life[i] = life[last]
		angle[i] = angle[last]
		arc[i] = arc[last]
		seed[i] = seed[last]
		extra[i] = extra[last]
		mode[i] = mode[last]
		follow[i] = follow[last]
		count = last


## Cria um efeito. `size` em px (largura × altura do quad). Com `to` diferente de `at`, o efeito
## viaja de `at` até `to` durante a vida, subindo `arc` px no meio (rocha da Erupção).
static func spawn(tree: SceneTree, kind: int, at: Vector2, size: Vector2, life: float,
		extra: float = 0.0, angle: float = 0.0, to: Variant = null, arc: float = 0.0, delay: float = 0.0) -> void:
	var fx := _layer_host(tree)
	if fx:
		fx._add(kind, at, size, life, extra, angle, at if to == null else to as Vector2, arc)
		if delay > 0.0:
			# Começa invisível e só conta a vida depois do atraso (saltos do Relâmpago, T3b).
			var layer: FxLayer = fx._layers[LAYER_OF[kind]]
			layer.age[layer.count - 1] = -delay


static func _layer_host(tree: SceneTree) -> Node2D:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	if tree == null:
		return null
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var fx := Node2D.new()
	fx.name = "FireFx"
	fx.set_script(load("res://scripts/fire_fx.gd"))
	world.add_child(fx)
	_inst = fx
	return fx


func _ready() -> void:
	var mesh := quad_mesh()
	for i in SHADERS.size():
		var layer := FxLayer.new(CAP)
		layer.mm = MultiMesh.new()
		layer.mm.transform_format = MultiMesh.TRANSFORM_2D
		layer.mm.use_custom_data = true
		layer.mm.mesh = mesh
		layer.mm.instance_count = CAP
		layer.mm.visible_instance_count = 0
		# Com o buffer enviado por fora, o AABB não segue as instâncias (mesmo achado da horda).
		layer.mm.custom_aabb = AABB(Vector3(-100000, -100000, -1), Vector3(200000, 200000, 2))
		layer.node = MultiMeshInstance2D.new()
		layer.node.multimesh = layer.mm
		var material := ShaderMaterial.new()
		material.shader = load(SHADERS[i]) as Shader
		layer.node.material = material
		layer.node.z_index = LAYER_Z[i]
		layer.node.z_as_relative = false
		# Aquecimento: 1 instância zerada (quad de tamanho zero, nada aparece); _process desliga.
		RenderingServer.multimesh_set_buffer(layer.mm.get_rid(), layer.buffer)
		layer.mm.visible_instance_count = 1
		layer.node.visible = true
		add_child(layer.node)
		_layers.append(layer)


## Quad de ±32 px com UV 0..1 (0,0 no canto de cima à esquerda da tela).
static func quad_mesh() -> ArrayMesh:
	var h := QUAD_PX * 0.5
	var verts := PackedVector3Array([
		Vector3(-h, -h, 0), Vector3(h, -h, 0), Vector3(h, h, 0),
		Vector3(-h, -h, 0), Vector3(h, h, 0), Vector3(-h, h, 0),
	])
	var uvs := PackedVector2Array([
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1),
		Vector2(0, 0), Vector2(1, 1), Vector2(0, 1),
	])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _add(kind: int, at: Vector2, size: Vector2, life: float, extra: float, angle: float, to: Vector2, arc: float) -> void:
	var layer := _layers[LAYER_OF[kind]]
	if layer.count >= CAP:
		layer.remove_at(0)
	var i := layer.count
	layer.count += 1
	_serial += 1
	layer.from[i] = at
	layer.to[i] = to
	layer.size[i] = size
	layer.age[i] = 0.0
	layer.life[i] = maxf(life, 0.01)
	layer.angle[i] = angle
	layer.arc[i] = arc
	layer.seed[i] = fmod(float(_serial) * 0.618034, 1.0)
	layer.extra[i] = extra
	layer.mode[i] = MODE_OF[kind]
	layer.follow[i] = 0
	if FOLLOWS.has(kind):
		_find_player()
		if _player:
			layer.follow[i] = 1
			layer.from[i] = at - _player.global_position
			layer.to[i] = to - _player.global_position


func _find_player() -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D


func _process(delta: float) -> void:
	if _warm_frames > 0:
		_warm_frames -= 1
		if _warm_frames > 0:
			return
		for layer in _layers:
			layer.mm.visible_instance_count = 0
			layer.node.visible = false
	for layer in _layers:
		_tick(layer, delta)


func _tick(layer: FxLayer, delta: float) -> void:
	var i := 0
	while i < layer.count:
		layer.age[i] += delta
		if layer.age[i] >= layer.life[i]:
			layer.remove_at(i)
		else:
			i += 1
	var mm := layer.mm
	if layer.count == 0 and mm.visible_instance_count == 0:
		return
	for k in layer.count:
		var o := k * FLOATS
		if layer.age[k] < 0.0:
			# Ainda no atraso: quad de tamanho zero.
			for z in FLOATS:
				layer.buffer[o + z] = 0.0
			continue
		var u := layer.age[k] / layer.life[k]
		var a := layer.from[k]
		var b := layer.to[k]
		var pos := a.lerp(b, u)
		if layer.follow[k] == 1 and _player and is_instance_valid(_player):
			pos += _player.global_position
		var rot := layer.angle[k]
		var arc := layer.arc[k]
		if arc != 0.0:
			# Arco de queda: sobe 4·arc·u·(1−u); a rocha aponta para a tangente.
			pos.y -= 4.0 * arc * u * (1.0 - u)
			var tangent := (b - a) + Vector2(0.0, -4.0 * arc * (1.0 - 2.0 * u))
			rot = tangent.angle()
		var scale := layer.size[k] / QUAD_PX
		var c := cos(rot)
		var s := sin(rot)
		# Transform2D em linhas (x.x, y.x, 0, origem.x, x.y, y.y, 0, origem.y), formato do buffer 2D.
		layer.buffer[o] = c * scale.x
		layer.buffer[o + 1] = -s * scale.y
		layer.buffer[o + 2] = 0.0
		layer.buffer[o + 3] = pos.x
		layer.buffer[o + 4] = s * scale.x
		layer.buffer[o + 5] = c * scale.y
		layer.buffer[o + 6] = 0.0
		layer.buffer[o + 7] = pos.y
		layer.buffer[o + 8] = u
		layer.buffer[o + 9] = layer.seed[k]
		layer.buffer[o + 10] = layer.extra[k]
		layer.buffer[o + 11] = layer.mode[k]
	RenderingServer.multimesh_set_buffer(mm.get_rid(), layer.buffer)
	mm.visible_instance_count = layer.count
	layer.node.visible = layer.count > 0
