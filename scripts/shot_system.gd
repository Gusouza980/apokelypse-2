class_name ShotSystem
extends Node2D

## Projéteis do jogador em lote (plano docs/plans/2026-11-30-golpes-agua-planta.md, T1): kinds
## `projectile`, `bounce`, `homing` e as bolhas da `nova`, de qualquer tipo que não seja fogo.
## Regras de js/systems/combat.js (fireProjectiles, nova, spawnPin, rebound, impactEnd) e
## js/entities/projectile.js (update). Sem nó por tiro (CLAUDE.md 1.1/1.2): arrays paralelos,
## capacidade fixa, swap-remove, um _physics_process e um MultiMeshInstance2D para desenhar.
## Um por mundo, criado sob demanda no grupo "world".

const Fx := preload("res://scripts/fire_fx.gd")
const Parts := preload("res://scripts/fx_particles.gd")
## Visual próprio (T3b): os Elétricos soltam brasas no voo, a cada 0,05 s.
const TRAIL_EVERY := 20.0 ## por segundo
const SPARK_HOT := Color(1.0, 0.82, 0.2)
## Água (T2 de visual-agua-planta-fogo): gotas, névoa, chão molhado.
const WATER := Color(0.42, 0.68, 1.0)
## Planta (T3 de visual-agua-planta-fogo).
const LEAF := Color(0.36, 0.7, 0.28)
const LIFE := Color(0.6, 1.0, 0.5)
const CLOD := Color(0.42, 0.3, 0.18)
const Cam := preload("res://scripts/camera_follow.gd")
const FightFx := preload("res://scripts/fight_fx.gd")
const RockFx := preload("res://scripts/rock_fx.gd")
const DragonFx := preload("res://scripts/dragon_fx.gd")
const FairyFx := preload("res://scripts/fairy_fx.gd")
const SteelFx := preload("res://scripts/steel_fx.gd")
const DarkFx := preload("res://scripts/dark_fx.gd")
const GhostFx := preload("res://scripts/ghost_fx.gd")
const IceFx := preload("res://scripts/ice_fx.gd")
const CAP := 2048 ## meta do CLAUDE.md 1.6: ~2000 projéteis na tela
## Acertos guardados por tiro: perfuração e quique não repetem o mesmo alvo; `tick` libera de novo.
const HIT_SLOTS := 8
const LIFT := 12.0 ## o tiro voa um pouco acima do chão (G.LIFT no web, só no desenho)
const SEEK_EVERY := 0.1 ## projectile.js: sem alvo, procura a cada 0,1 s
const SEEK_RANGE := 340.0
const BOUNCE_RANGE := 220.0 ## combat.js rebound
const BOUNCE_REWIND := 0.5 ## rebound: p.t = max(0, p.t - 0.5)
const PIN_GAP := 0.08 ## fireProjectiles com hitsMax: um disparo a cada 0,08 s
const CULL_MARGIN := 260.0 ## projectile.js: fora da vista com margem, o tiro some
const MUZZLE := 3.0 ## nasce 3 px à frente
const BLAST_HIT_MUL := 0.75 ## seedBlast: com alvo direto, a explosão dá 75% nos outros

const CHARM_BOSS := 0.35 ## o Encanto atordoa chefes 35% do tempo
const CHARM_BOUNCE_R := 110.0 ## raio do rebote do Encanto Duplo
const CHARM_BOUNCE_MUL := 0.6
enum { FLAG_POP = 1, FLAG_BLAST = 2, FLAG_ENERGY = 4, FLAG_BOOM = 8, FLAG_BACK = 16, FLAG_WEAVE = 32, FLAG_MIST = 64,
	FLAG_SPLAT = 128, FLAG_HOP = 256, FLAG_UNBALANCE = 512, FLAG_LEECH = 1024, FLAG_HOPPED = 2048,
	FLAG_TRI = 4096, FLAG_TRI_SPLIT = 8192, FLAG_CARRY = 16384, FLAG_WAVESPLIT = 1 << 17, FLAG_WAVECHILD = 1 << 18,
	FLAG_TRAIL = 1 << 19, FLAG_BOMB = 1 << 20, FLAG_THRU = 1 << 21, FLAG_ACIDRAIN = 1 << 22, FLAG_VBURST = 1 << 23,
	FLAG_ALLY = 1 << 24, ## tiro de companheiro, sem a chance de crítico do jogador
	FLAG_CRITSPLIT = 1 << 25, FLAG_CROSS = 1 << 26, ## Cortador de Ar e Corte Aéreo evoluídos
	FLAG_MUDMISS = 1 << 27, FLAG_MUDBOMB = 1 << 28, FLAG_PLANT = 1 << 29,
	FLAG_ROCKPOOL = 1 << 30 } ## estilhaço do Tremor que deixa terreno ## Terra (golpes-terra, T2)
## Triataque: o estado do triângulo (0 queima, 1 paralisa, 2 esfria) vai nos dois bits acima das marcas.
const TRI_SHIFT := 15
const TRI_COLORS: Array[Color] = [Color("ff7a3d"), Color("ffd23f"), Color("7fe6ff")]
## Quem está lançando, válido só durante o `fire` seguinte (null = o jogador).
var owner_node: Node2D
## Psíquico evoluído: segundos que faltam girando, ângulo do giro, direção de saída e em volta de quem.
var spin_t := PackedFloat32Array()
var spin_a := PackedFloat32Array()
var spin_dir := PackedFloat32Array()
var spin_owner: Array[Node2D] = []
var _spiral_of := PackedFloat32Array() ## s de giro por golpe
var _focus_of := PackedByteArray() ## sai contra o mais confuso
var _evo_r := PackedFloat32Array() ## raio do estouro da evolução (lama, ácido, veneno), já com a área
var _corrode_of := PackedFloat32Array()
## Segundo buffer de alvos: os estouros acontecem no meio da varredura de _collide, que usa _foes.
var _burst_foes := PackedInt32Array()
## Desquite: alvo escolhido por quem lança, válido só durante o `fire` seguinte.
var forced_target := Combat.NONE
## Desquite evoluído: o tiro que sai agora é um contragolpe (só o desenho; MoveCaster.counter_fire liga e desliga).
var counter_shot := false
var _tri_fx_t := -1.0
var _evo_fx_t := PackedFloat32Array() ## último desenho de cada EVO_FX_*
var _tri_next := 0
## Rapidez: quem já tem estrela, por golpe (a evoluída não persegue o mesmo).
var _taken: Dictionary = {}
var _seek_buf := PackedInt32Array()
## Desenho das evoluções: FLAG_HOPPED só marca a semente do quique (Bomba de Sementes evoluída) para o desenho
## subir em arco; nenhuma regra lê essa marca.
const HOP_ARC := 26.0 ## px no alto do quique
const LEECH_FX_GAP := 0.07 ## s entre duas levas de motas de cura (Bolha Saltitante evoluída)
## Regras de Veneno (js/systems/combat-poison.js; plano golpes-psiquico-veneno, T4):
const SPLAT_FAN := 1.22 ## Lama Tóxica: gotas em leque de ~70° para trás do alvo
const SPLAT_JIT := 0.05
const SPLAT_SPEED := 300.0
const SPLAT_LIFE := 0.2
const SPLAT_R_MUL := 0.55
const SPLAT_R_MIN := 3.0
const STING_REACH := 520.0 ## Ferrão Venenoso: mira os sem veneno a até mín(520, alcance)
const STING_POISONED := 1.0e7 ## envenenado vai para o fim da fila
const VENOM_REACH := 340.0 ## Venenochoque: caça envenenados a até 340 px
const ACID_LATER := 1.0e6 ## Spray Ácido: envenenado e ainda não corroído primeiro
## Confusão (projectile.js:108-111, 131-134): zigue-zague que inverte o giro a cada 0,35 s (o
## primeiro em 0,175 s), girando a velocidade a 2,6 rad/s. Plano golpes-psiquico-veneno, T3.
const WEAVE_EVERY := 0.35
const WEAVE_CURL := 2.6
## Bumerangue (combat.js boomerang e projectile.js:67-92; plano golpes-psiquico-veneno, T2): vai até
## `radius` (raio ÷ velocidade de ida), vira, volta 1,1× mais rápido amortecendo para o jogador
## (taxa 7) e some ao chegar a 8 px do corpo. Na volta pode acertar os mesmos de novo.
const BOOM_BACK_SPEED := 1.1
const BOOM_TURN := 7.0
const BOOM_ARRIVE := 12.0 + 8.0 ## corpo do jogador (12) + 8 px
const BOOM_PIERCE := 999
const KISS_REACH := 340.0 ## Beijo Drenante evoluído: alcance do relançamento
## Visual de cada golpe no shot_blob.gdshader (T3/T4); 0 = disco genérico na cor do tipo.
const LOOK_OF := {"water-gun": 1, "bubble": 2, "bouncy-bubble": 2, "water-shuriken": 3,
	"razor-leaf": 4, "seed-bomb": 5, "bullet-seed": 6, "energy-ball": 7, "leaf-tornado": 8,
	"thunder-shock": 9, "electro-ball": 10, "hyper-voice": 11,
	"confusion": 13, "psychic": 14, "psycho-cut": 15, "mist-ball": 16,
	"sludge": 17, "poison-sting": 18, "acid-spray": 19, "venoshock": 20,
	"dragon-breath": 21, "air-cutter": 22, "tri-attack": 23, "swift": 24, "retaliate": 25,
	"toxic-spikes#jump": 29, "cross-poison#fly": 30, "gust#fling": 31, "wing-attack#feather": 32, "air-slash": 33,
	"pin-missile": 34,
	"mud-shot": 35, "bonemerang": 37, "mud-bomb": 39, "bulldoze": 41, "magnitude": 41, "dig": 41, "bone-club": 41,
	"aura-sphere": 44, "focus-blast": 46, "karate-chop#xchop": 47, "brick-break#wave": 48, "dynamic-punch#shard": 49,
	"rock-throw": 50, "rock-blast": 52, "rollout": 53, "power-gem": 54, "ancient-power#fling": 55,
	"dragon-pulse": 56, "scale-shot": 57, "dragon-darts": 58,
	"fairy-wind": 60, "draining-kiss": 61, "charm": 62, "moonblast#shard": 63, "play-rough#roll": 64,
	"mirror-shot": 65, "magnet-bomb": 66,
	"dark-pulse": 67, "sucker-punch": 68, "snarl": 69, "thief": 70,
	"shadow-ball": 71, "shadow-sneak": 72, "shadow-bone": 73, "spirit-shackle": 74,
	"ice-shard": 75, "icicle-spear": 76, "blizzard": 77, "frost-breath": 78}
## Elétricos (plano golpes-eletrico-normal, T2): o desenho do web passa do corpo do tiro (cauda de
## 28 px, faíscas), então o quad tem tamanho fixo em vez de raio × 2,4. Índice = visual − 9.
## Hipervoz (T3): arco sonoro 11 (13 × 17 px de arte × 1,7) e nota 12 (9 × 12 × 1,2).
## Lado do quad em raios do tiro, por visual 0..8. Água (T2 de visual-agua-planta-fogo): a gota tem
## cauda de 2,4 raios atrás e gotículas; a bolha treme; o cata-vento tem névoa até 1,45 raio.
## Planta (T3): a folha precisa de 2,6 raios (×1,2 de tamanho, girando), a semente com broto de 3,
## o orbe com motas em órbita de 3,2 e o funil com folhas de 2,8.
## Psíquicos (golpes-psiquico-veneno, T3): 13–16 voltam a ser em raios (anéis até 1,55 raio; orbe com
## brilhos a 1,35; crescente de 1,3 com eco atrás; névoa com tufos até 2,4). 9–12 = 0: usam LOOK_PX.
## Veneno (T4): 17–20 (bolota com pingos até 2,7 raios atrás; ferrão com rastro de 3; gota com cauda
## de 1,6; esfera com bolhas e pingo até 2,2).
## Leque (plano 2026-12-04-ataques-erros-e-evolucao, T3): 21 baforada do Sopro do Dragão (cresce até 1,5
## raio, cauda de 2,4 × isso atrás), 22 lâmina do Cortador de Ar (crescente de 1,5 raio com rastro).
const LOOK_BREATH := 21
const LOOK_CUTTER := 22
const DRAGON_EMBER := Color(0.541, 0.482, 1.0)
const AIR_WISP := Color(0.812, 0.91, 1.0)
const DUST_FLY := Color(0.77, 0.73, 0.66)
const BREATH_PX := 96.0 ## sopro na boca: lado do quad (o leque de chamas chega a ~90 px)
const CUTTER_PX := 84.0
const LOOK_MUL: Array[float] = [2.4, 6.4, 3.0, 3.2, 2.6, 3.0, 2.4, 3.2, 2.8, 0.0, 0.0, 0.0, 0.0,
	3.4, 3.2, 4.8, 5.2, 5.0, 6.0, 4.4, 4.4, 5.6, 5.0, 4.6, 9.4, 8.4, 9.4, 10.0, 4.6, 8.4, 5.4, 6.4, 7.0, 7.4, 9.0,
	3.6, 4.0, 3.6, 9.0, 4.4, 4.8, 5.0, 3.4, 4.2,
	7.0, 6.4, 5.6, 6.6, 4.6, 5.4,
	5.0, 6.0, 7.0, 5.0, 6.0, 6.0,
	7.0, 4.4, 8.5, 4.8,
	8.6, 13.0, 9.0, 8.0, 3.8,
	7.6, 8.0,
	5.2, 7.6, 4.6, 6.6,
	6.4, 7.6, 5.4, 9.0,
	9.0, 12.0, 8.0, 7.0]
## Regras de Normal (visual das regras de Normal): 23 triângulo (1,15 raio, girando, com eco atrás), 24 estrela (1,9
## raio, cauda de 3,2), 25 punho (luva de ~1,5 raio, punho da luva e vento atrás até 3,5) e 26 o punho do contragolpe
## (o mesmo com a aura).
const LOOK_TRI := 23
const LOOK_STAR := 24
const LOOK_FIST := 25
const LOOK_FIST_COUNTER := 26
## Regras de Psíquico e Veneno (visual das regras de Psíquico e Veneno; liso, desenho do Godot): 27 orbe do Psíquico
## enquanto gira em volta de quem lançou (cauda curva no rumo do giro; até 5 raios atrás), 28 onda filha da Confusão
## (menor, ciano, com rastro), 29 espinho que salta dos Espinhos Tóxicos (estrepe de 2 raios girando, borrão até 4) e
## 30 o X que voa do Corte Venenoso (braços até 1,2 raio e ecos atrás). 27 e 28 são escolhidos só no desenho
## (_sync_draw), pelo estado do tiro.
const LOOK_SPIN := 27
const LOOK_WAVE_KID := 28
## Voadores (plano golpes-voador, T5): 31 redemoinho solto da Rajada (em pé, 4,8 raios: base no chão e riscos atrás), 32 pena
## do Ataque de Asa (2,2 raios de pena e riscos até 3), 33 lâmina do Corte Aéreo (crescente de 1,25 raio girando e anéis
## até 3,1 raios atrás).
const LOOK_FLING := 31
const LOOK_FEATHER := 32
const LOOK_AIR_SLASH := 33
## Inseto (plano golpes-inseto, T4): 34 agulha do Míssil de Espinhos (quitina clara, ponta de veneno e rastro verde; 9 raios).
const LOOK_NEEDLE := 34
## Terra (plano golpes-terra, T5; paleta de earth_common.gdshaderinc): 35 gota de lama (Tiro de Lama; cauda e pingos, 4,2
## raios) e 36 a evoluída (mais grossa e brilhante, pinga), 37 osso girando (Ossomerangue) e 38 o osso cravado no chão
## (escolhido no desenho enquanto `planted` > 0; o chão fica 12 px abaixo do centro, 8 raios), 39 bola de barro (Bomba de
## Lama) e 40 a evoluída (com pedras), 41 pedra que voa (estilhaço, lasca, rocha e pedra da Clava: os golpes não atiram,
## só soltam pedaços; cauda de poeira até 5 raios), 42 grumo de lama e 43 lasca de osso (pedaços da Bomba e do osso).
const LOOK_MUD := 35
const LOOK_MUD_EVO := 36
const LOOK_BONE := 37
const LOOK_BONE_PLANTED := 38
const LOOK_BALL := 39
const LOOK_BALL_EVO := 40
const LOOK_ROCK := 41
const LOOK_LUMP := 42
const LOOK_CHIP := 43
## Lutador (plano golpes-lutador, T5; paleta de fight_common.gdshaderinc): 44 Esfera de Aura (azul-clara com cauda de aura;
## 7 raios), 45 esfera filha (das evoluções da Esfera e da Explosão Focal; escolhida no desenho pela bandeira de filha),
## 46 bola da Explosão Focal (ki dourado com borda vermelha; cresce no desenho a cada esfera engolida, contada no alfa da
## cor), 47 onda cortante do Corte Cruzado, 48 onda da Quebra-Telha (lajes de pedra que saltam do chão) e 49 estilhaço do
## Megasoco (pedra com fenda em brasa).
const LOOK_AURA := 44
const LOOK_AURA_KID := 45
const LOOK_FOCUS := 46
const LOOK_XCHOP := 47
const LOOK_BRICK_WAVE := 48
const LOOK_SHARD := 49
## Pedra (plano golpes-pedra, T5; paleta de rock_common.gdshaderinc): 50 pedra do Arremesso (rocha facetada girando, poeira
## atrás) e 51 a lasca da Pedra Afiada (escolhida no desenho pelo raio pequeno das lascas), 52 pedrinha da Rajada de Pedras
## (gira rápido, riscos atrás), 53 matacão do Rolamento (rola pelo caminho; racha clara cresce com o dano acumulado e riscos
## de velocidade com o Polir Rocha, par P6: o desenho recebe esses dois números na cor), 54 gema do Poder (rubi facetado com
## brilho e rastro) e 55 diamante que sai da Tempestade de Diamantes.
const LOOK_STONE := 50
const LOOK_SPLINTER := 51
const LOOK_PEBBLE := 52
const LOOK_BOULDER := 53
const LOOK_GEM := 54
const LOOK_DIAMOND := 55
## Dragão (plano golpes-dragao, T6; paleta de dragon_common.gdshaderinc): 56 Pulso do Dragão (dragão de energia que serpenteia,
## cabeça com chifres e olho dourado; 7 raios), 57 escama da Rajada de Escamas (escudo azul que gira; 4,4 raios), 58
## Dracoflecha (flecha de energia com aletas e rastro; 8,5 raios) e 59 a escama com a Muda completa (borda ciano acesa, fura;
## escolhida ao disparar).
const LOOK_PULSE := 56
const LOOK_SCALE := 57
const LOOK_DART := 58
const LOOK_SCALE_SHED := 59
## Fada (plano golpes-fada, T6; liso, paleta de fairy_common.gdshaderinc): 60 pétala do Vento de Fada (rastro de purpurina que curva;
## cor: lado da curva e acesa pelo clarão, par P1; 8,6 raios), 61 beijo do Beijo Drenante (coração; na volta, fio de luz verde-rosado
## até 6 raios atrás; cor: volta, relançado e força da cura; 13 raios), 62 coração do Encanto (9 raios), 63 lasca da Explosão Lunar
## evoluída (8 raios) e 64 a nuvem de briga que rola (Brincadeira evoluída; 3,8 raios). A cor do tiro desses looks é escrita no
## desenho (_sync_draw), a partir do estado do tiro.
const LOOK_PETAL := 60
const LOOK_KISS := 61
const LOOK_CHARM := 62
const LOOK_MOON_SHARD := 63
const LOOK_ROLL_CLOUD := 64
## Aço (plano golpes-aco, T6; liso, paleta de steel_common.gdshaderinc): 65 Tiro Espelhado (espelho hexagonal cromado que vira no voo,
## ecos de luz até 3,4 raios atrás; 7,6 raios) e 66 Bomba Ímã (esfera com polos e laços de campo até 1,7 raio; faíscas frias até 4 raios atrás; 8 raios).
const LOOK_MIRROR := 65
const LOOK_MAGNET_BOMB := 66
## Sombrio (plano golpes-sombrio, T6; liso, paleta de dark_common.gdshaderinc): 67 fiapo da onda do Pulso Sombrio (crescente de sombra
## com borda magenta e fumaça atrás), 68 punho de sombra do Soco Enganador (olho aceso e rastro), 69 rosnado em zigue-zague do Rosnado,
## 70 bolinha do Ladrão (sombra com mãozinha e brilho de gema).
const LOOK_DARK_PULSE := 67
const LOOK_SUCKER := 68
const LOOK_SNARL := 69
const LOOK_THIEF := 70
## Fantasma (plano golpes-fantasma, T6; liso, translúcido, paleta de ghost_common.gdshaderinc): 71 Bola Sombria (esfera índigo que ferve,
## borda azul-fantasma e caudas de ectoplasma até 3 raios atrás), 72 Sombra Furtiva (vulto rasteiro com olhos e fumaça; evoluída, chama
## fria em cima), 73 Osso Sombrio (osso espectral girando com ecos) e 74 Laço Espiritual (algema etérea com a corrente atrás, até 4 raios).
## COLOR.r = bits de _ghost_of / 16 (o desenho da evolução).
const LOOK_GHOST_BALL := 71
const LOOK_GHOST_SNEAK := 72
const LOOK_GHOST_BONE := 73
const LOOK_GHOST_SHACKLE := 74
## Gelo (plano golpes-gelo, T6; liso, paleta de ice_common.gdshaderinc): 75 Estilhaço de Gelo (cristal facetado com reflexo que corre e
## rastro de cintilas frias até 3 raios atrás; 9 raios), 76 Lança de Gelo (pingente comprido com sulcos em espiral e base partida, neblina
## atrás; 12 raios), 77 floco-tempestade da Nevasca (bola de neve que gira com riscos de vento e flocos; 8 raios) e 78 baforada do Sopro
## Gélido (vapor frio que cresce com cristais dentro; 7 raios). COLOR.r = 1 na evoluída (_ice_evo, só o desenho).
const LOOK_ICE_SHARD := 75
const LOOK_ICE_SPEAR := 76
const LOOK_ICE_SNOW := 77
const LOOK_ICE_PUFF := 78
const PETAL_LIT_A := 0.5 ## só o desenho: alfa da cor da pétala acesa pelo clarão (P1)
const SPLINTER_MAX_R := 5.0 ## lasca (balance rock.splinter_size 4) contra a pedra do Arremesso (9 × área)
const ROLL_SPEED_PX := 480.0 ## escala da velocidade do matacão no desenho (verde da cor)
const ABSORB_SHOW := 0.125 ## alfa que a bola perde por esfera engolida (só o desenho: o shader lê quantas foram)
const MUD_BROWN := Color(0.35, 0.23, 0.12)
const ROCK_GREY := Color(0.52, 0.49, 0.44)
const BONE_IVORY := Color(0.91, 0.87, 0.77)
const SAND_DUST := Color(0.86, 0.73, 0.45)
const AIR_WISP_FX := Vector2(26, 26) ## sopro do redemoinho que se desfaz, do tranco e da pena
const XCUT_PAD := 16.0
## Desenho das evoluções de Veneno no acerto: no máximo um de cada a cada EVO_FX_GAP s (podem ser dezenas por segundo).
const EVO_FX_GAP := 0.04
enum { EVO_FX_BOMB, EVO_FX_THRU, EVO_FX_RAIN, EVO_FX_VENOM, EVO_FX_SPLIT, EVO_FX_LAUNCH, EVO_FX_FLINCH, EVO_FX_CROSS,
	EVO_FX_CSPLIT, EVO_FX_N }
const RAIN_TOP := 90.0 ## px de altura de onde a chuva ácida cai
const STAR_GOLD := Color(1.0, 0.84, 0.35)
const TRI_FX_GAP := 0.03 ## s entre duas faíscas de estado do Triataque (só o desenho)
const LOOK_PX: Array[float] = [84.0, 72.0, 60.0, 32.0]
const LOOK_ARC := 11
const PSY_MOTE := Color(1.0, 0.77, 0.93)
const SLUDGE := Color(0.71, 0.36, 0.84) ## gotas do Veneno (paleta de shaders/poison_common.gdshaderinc)
const ACID := Color(0.61, 0.89, 0.23)
const LOOK_NOTE := 12
const NOTE_EVERY := 4 ## drawVoice: um tiro em cada 4 é nota


static var _inst: ShotSystem

# Tiros vivos em [0, count).
var count := 0
var pos := PackedVector2Array()
var prev := PackedVector2Array()
var vel := PackedVector2Array()
var age := PackedFloat32Array()
var life := PackedFloat32Array()
var dmg := PackedFloat32Array()
var radius := PackedFloat32Array()
var homing := PackedFloat32Array()
var seek_t := PackedFloat32Array()
var tick := PackedFloat32Array()
var blast := PackedFloat32Array()
## Ossomerangue: s que ainda fica cravado (-1 = ainda não cravou) e o rumo da ida.
var planted := PackedFloat32Array()
var plant_aim := PackedFloat32Array()
## Hipervoz (projectile.js falloff): o dano cai até −falloff no alcance `frange` a partir de `origin`.
var falloff := PackedFloat32Array()
## Bumerangue: segundos de ida.
var boom := PackedFloat32Array()
## Confusão: tempo até inverter e giro atual (rad/s).
var weave_t := PackedFloat32Array()
var curl := PackedFloat32Array()
var frange := PackedFloat32Array()
var origin := PackedVector2Array()
var pierce := PackedInt32Array()
var bounce := PackedInt32Array()
var flags := PackedInt32Array()
var _aura_pick := PackedInt32Array([0, 0, 0, 0, 0, 0]) ## alvos das filhas da Esfera de Aura evoluída
var roll_extra := PackedFloat32Array() ## Rolamento: dano a mais de pedras furtivas engolidas
var roll_n := PackedByteArray() ## Rolamento: inimigos já atingidos por este tiro
var fight := PackedByteArray() ## Lutador: 1 = esfera que racha ao acertar (Esfera de Aura evoluída)
var target := PackedInt32Array()
var move_slot := PackedInt32Array()
var kit := PackedInt32Array() ## melhorias da Infestação do companheiro que atirou (Combat.ally_kit)
var look := PackedInt32Array()
var color := PackedColorArray()
var hit_ref := PackedInt32Array() ## CAP × HIT_SLOTS
var hit_time := PackedFloat32Array()
var hit_n := PackedInt32Array()

# Rajadas de multigolpe esperando a vez (spawnPin): tempo, ângulo e o tiro modelo.
var _pin_t := PackedFloat32Array()
var _pin_aim := PackedFloat32Array()
var _pin_from := PackedVector2Array()
var _pin_proto: Array[Dictionary] = []

## Nome do golpe por slot (o número de dano mostra o nome), registrado uma vez por golpe.
var _names: Array[String] = []
var _slot_prof := PackedInt32Array() ## perfil de estados (Combat.profile) por golpe
var _speed_of := PackedFloat32Array() ## velocidade de ida por golpe (volta do bumerangue)
var _slot_back_prof := PackedInt32Array() ## perfil da volta (Corte Psíquico), -1 = sem
var _back_mul := PackedFloat32Array()
var _moves_of: Array[Dictionary] = [] ## o golpe de cada slot (névoa)
## Terra, por golpe: poça da gota que falha (s), poça da Bomba de Lama (s e × raio), grumos, lascas e tempo cravado.
var _mud_miss := PackedFloat32Array()
var _pool := PackedFloat32Array()
var _pool_k := PackedFloat32Array()
var _lumps := PackedInt32Array()
var _chips := PackedInt32Array()
var _plant_s := PackedFloat32Array()
var _stick_of := PackedInt32Array() ## Rajada de Pedras: pedras cravadas por acerto
var _roll_of := PackedFloat32Array() ## Rolamento: dano a mais por inimigo atingido
## Fogo (plano 2026-12-09-fogo-no-sistema-comum): a Brasa e a rajada do Fogo-fátuo. Por golpe: paleta (0 = não é brasa,
## 1 = fogo, 2 = fogo-fátuo), crescimento do dano com a distância, braços da estrela da evolução, raio do estouro da
## evolução sem estrela, comprimento dos braços, tamanho do desenho (size / 7) e queimaduras do acerto.
var _ember_of := PackedByteArray()
var _grow_of := PackedFloat32Array()
var _star_of := PackedInt32Array()
var _eblast_of := PackedFloat32Array()
var _earm_of := PackedFloat32Array()
var _esize_of := PackedFloat32Array()
var _burn_of := PackedInt32Array()
## Por tiro: paleta da brasa (0 = não é brasa), semente do desenho e emissor do rastro (-1 = nenhum).
var _ember := PackedByteArray()
var _eseed := PackedFloat32Array()
var _rig := PackedInt32Array()
var _ember_serial := 0
## Desenho da brasa (era um nó ember_shot por tiro): camada própria e emissores de rastro reaproveitados.
const Vfx := preload("res://scripts/fire_vfx.gd")
const EMBER_SHADER := preload("res://shaders/fire_ball.gdshader")
const EMBER_HIT_R := 10.0 ## raio de acerto da brasa (ember_shot: Combat.first_in_circle(pos, 10))
const EMBER_LIFT := 18.0 ## a bola voa 18 px acima do chão
const EMBER_GROW_DIST := 320.0 ## k = distância voada / 320 px (drawEmber do web)
const EMBER_SIZE := 7.0 ## `size` base da Brasa: o desenho escala por size / 7
const EMBER_ARM := 64.0 ## braço da estrela sem `radius`
const EMBER_QUAD := Vector2(96, 48) ## quad da bola (quad_px de fire_ball.gdshader)
const EMBER_HEAD_X := -0.2 ## o centro do quad fica 0,2 dele atrás da cabeça
const EMBER_RIGS := 24 ## emissores de rastro (faíscas e fuligem de pixel) reaproveitados
const EMBER_SMOKE_LIFE := 0.7
const EMBER_SPARK := Color(1.0, 0.55, 0.15)
const WISP_SPARK := Color(0.6, 0.5, 1.0)
const EMBER_SOOT := Color(0.24, 0.21, 0.2)
var _ember_mm: MultiMesh
var _ember_buf := PackedFloat32Array()
var _ember_n := 0
var _rig_root: Node2D
var _rig_sparks: Array[GPUParticles2D] = []
var _rig_smoke: Array[GPUParticles2D] = []
var _rig_free := PackedFloat32Array() ## quando cada emissor volta a estar livre (-1 = numa brasa)
var _spark_mat: ParticleProcessMaterial
var _smoke_mat: ParticleProcessMaterial
var _wisp_spark_mat: ParticleProcessMaterial
var _bomb_r := PackedFloat32Array() ## raio do estouro, já com a área
var _venom := PackedFloat32Array() ## ×dano contra envenenado (Venenochoque); 0 = sem
var _dart_of := PackedByteArray() ## Dracoflechas evoluídas (`dart`): a flecha estoura ao virar
var _charm_of := PackedByteArray() ## Encanto (`charm`): o tiro sai para o inimigo mais forte e o deixa fraco e atordoado
var _prey_of := PackedByteArray() ## Pulso do Dragão (`prey`): o tiro sai para o alvo de maior vida perdida
var _curtain_of := PackedFloat32Array() ## Sopro do Dragão evoluído: a baforada que chega ao fim vira brasa por tantos s
var _leap_of := PackedInt32Array() ## Pulso do Dragão (`leap`): saltos para o próximo mais ferido
var _hunt_buf := PackedInt32Array() ## candidatos da mira `prey` e do salto (buffer reutilizado)
var _flinch := PackedFloat32Array() ## chance de cancelar o golpe do inimigo (Corte Aéreo)
var _leech := PackedFloat32Array()
var _splat_n := PackedInt32Array() ## gotas do respingo (Lama Tóxica)
var _splat_k := PackedFloat32Array()
var _seek_clean := PackedByteArray() ## Ferrão Venenoso
var _ice_of := PackedInt32Array() ## Gelo: Frio mínimo do alvo para o Estilhaço evoluído (`crack`) se partir em cone; 0 = não parte
var _ice_evo := PackedByteArray() ## só o desenho (golpes-gelo, T6): 1 = golpe de Gelo evoluído
## Skin do jogador (plano 2026-12-12-skins-e-shinies-do-web, F2): os tipos que ela pinta (até 2), a paleta de cada um e, por
## slot, qual paleta o golpe usa (0 = nenhuma). Só os tiros do jogador (sem FLAG_ALLY) levam; o shader troca a cor
## (skin_tint.gdshaderinc). SKIN_LOOK é somado ao visual no buffer (o shot_blob o separa de volta).
const SKIN_LOOK := 1000.0
var _skin_types := PackedStringArray()
var _skin_pals: Array[PackedColorArray] = []
var _skin_of := PackedByteArray()
var _skin_any := false
var _ember_node: MultiMeshInstance2D
var _skin_spark_mats: Array[ParticleProcessMaterial] = [null, null]
var _ghost_of := PackedByteArray() ## Fantasma: 1 = edgeBlast (Bola), 2 = chama (Sombra Furtiva), 4 = estilhaços em cone (Osso)
var _dark_of := PackedByteArray() ## Sombrio: 1 = Soco Enganador (sai para quem está fugindo de medo)
var _steel_of := PackedByteArray() ## Aço: 1 = Tiro Espelhado (ricocheteia a quem tem menos Ímã), 2 = Bomba Ímã (mais Ímã; o dano é o estouro)
var _acid := PackedByteArray() ## Spray Ácido: o rebote prefere envenenado ainda não corroído
var _aims := PackedFloat32Array() ## mira de cada tiro do Ferrão (buffer reutilizado)
var _prey := PackedInt32Array() ## alvo de cada esfera do Venenochoque (buffer reutilizado)
var _keys := PackedFloat32Array()
var _player: Node2D
var _slot_of: Dictionary = {}
var _clock := 0.0
var _dart_refs := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0]) ## presas das últimas Dracoflechas
var _dart_n := 0
var _dart_until := -1.0
## Corte Aéreo evoluído: quando cada inimigo levou a última lâmina (só enquanto o golpe está evoluído).
## Anel de tamanho fixo: a janela é de fração de segundo, então só as últimas lâminas importam.
const CROSS_KEEP := 64
var _cross_ref := PackedInt32Array()
var _cross_time := PackedFloat64Array()
var _cross_head := 0
## Contadores e lugar do último corte em X, para o desenho e os checks.
var cross_cuts := 0
var cross_spot := Vector2.ZERO
var crit_splits := 0
var _wet_n := 0 ## impactos de água (a cada 2, ondas e mancha molhada)
var _leech_fx_t := -1.0
## Grade de bloqueio do mapa (clearing_map.shot_grid; plano colisao-e-origem-dos-golpes, T1): lida
## direto no laço, sem chamar o mapa por tiro. A fenda (veil) é lida uma vez por tique.
const SHOT_CELL := 8.0 ## clearing_map.SHOT_CELL
var _map: Node
var _grid := PackedByteArray()
var _gcols := 0
var _grid_version := -1
var _grows := 0
var _gorig := Vector2.ZERO
var _veil := Vector3.ZERO
var _voice_n := 0 ## tiros de Hipervoz lançados (a cada 4º, uma nota)
var _foes := PackedInt32Array()
var _mm: MultiMesh
var _draw_node: MultiMeshInstance2D
## Buffer do MultiMesh (8 floats de Transform2D + 4 de cor + 4 de custom por tiro), enviado
## numa chamada só por quadro (RenderingServer.multimesh_set_buffer), como a horda faz.
const FLOATS := 16
var _buffer := PackedFloat32Array()


## O sistema do mundo atual, sem criar (null se ainda não existe).
static func existing() -> ShotSystem:
	return _inst if is_instance_valid(_inst) and _inst.is_inside_tree() else null


## O sistema do mundo atual (cria na primeira vez).
static func of(tree: SceneTree) -> ShotSystem:
	if is_instance_valid(_inst) and _inst.is_inside_tree():
		return _inst
	var world := tree.get_first_node_in_group("world")
	if world == null:
		return null
	var sys := ShotSystem.new()
	sys.name = "ShotSystem"
	world.add_child(sys)
	_inst = sys
	return sys


func _init() -> void:
	_cross_ref.resize(CROSS_KEEP)
	_cross_ref.fill(Combat.NONE)
	_cross_time.resize(CROSS_KEEP)
	# Um por um: dentro de um laço, o array empacotado seria uma cópia e o resize se perderia.
	pos.resize(CAP)
	prev.resize(CAP)
	vel.resize(CAP)
	age.resize(CAP)
	life.resize(CAP)
	dmg.resize(CAP)
	radius.resize(CAP)
	homing.resize(CAP)
	seek_t.resize(CAP)
	spin_t.resize(CAP)
	spin_a.resize(CAP)
	spin_dir.resize(CAP)
	spin_owner.resize(CAP)
	_burst_foes.resize(Combat.MAX_REFS)
	boom.resize(CAP)
	weave_t.resize(CAP)
	curl.resize(CAP)
	tick.resize(CAP)
	blast.resize(CAP)
	planted.resize(CAP)
	plant_aim.resize(CAP)
	falloff.resize(CAP)
	frange.resize(CAP)
	origin.resize(CAP)
	pierce.resize(CAP)
	bounce.resize(CAP)
	flags.resize(CAP)
	fight.resize(CAP)
	roll_n.resize(CAP)
	roll_extra.resize(CAP)
	target.resize(CAP)
	move_slot.resize(CAP)
	kit.resize(CAP)
	look.resize(CAP)
	hit_n.resize(CAP)
	color.resize(CAP)
	hit_ref.resize(CAP * HIT_SLOTS)
	hit_time.resize(CAP * HIT_SLOTS)
	_foes.resize(Combat.MAX_REFS)
	_ember.resize(CAP)
	_eseed.resize(CAP)
	_rig.resize(CAP)


func _ready() -> void:
	z_index = 2
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_2D
	_mm.use_colors = true
	_mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_mm.mesh = quad
	_mm.instance_count = CAP
	_mm.visible_instance_count = 0
	# O AABB do MultiMesh não segue as instâncias quando o buffer vem por fora: cobre o mapa
	# inteiro (o mesmo achado da horda, horde_render.gd).
	_mm.custom_aabb = AABB(Vector3(-1.0e5, -1.0e5, -1.0), Vector3(2.0e5, 2.0e5, 2.0))
	_buffer.resize(CAP * FLOATS)
	_evo_fx_t.resize(EVO_FX_N)
	_evo_fx_t.fill(-1.0)
	_draw_node = MultiMeshInstance2D.new()
	_draw_node.multimesh = _mm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/shot_blob.gdshader")
	_draw_node.material = mat
	add_child(_draw_node)
	# Brasa (Fogo): rastros atrás da bola, a bola por cima.
	_rig_root = Node2D.new()
	_rig_root.name = "EmberRigs"
	add_child(_rig_root)
	_make_ember_layer()
	# A skin pode ter chegado antes do sistema existir (o jogador monta primeiro): pega a dele.
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.get("skin_tints") is Dictionary and not (player.get("skin_tints") as Dictionary).is_empty():
		set_skin_tints(player.get("skin_tints"))
	elif _skin_any:
		_push_skin_uniforms()


## Aquecimento na tela de loading (RunLoader): um tiro e uma brasa de tamanho zero, para o GL compilar o shot_blob (o maior
## shader da partida) e a bola de fogo antes de o jogo começar; no primeiro disparo isso congelava 4 s na primeira abertura
## (plano 2026-12-23-travada-primeiro-tiro). Deixa também o primeiro rastro de brasa pronto. O próximo desenho zera as contagens.
func warm() -> void:
	if count == 0:
		RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buffer)
		_mm.visible_instance_count = 1
	if _ember_n == 0:
		RenderingServer.multimesh_set_buffer(_ember_mm.get_rid(), _ember_buf)
		_ember_mm.visible_instance_count = 1
	if _rig_free.is_empty():
		_rig_free[_rig_make()] = 0.0 # já na fila de livres


# ---------------------------------------------------------------- disparo

## Dispara um golpe de `kind` projectile/bounce/homing/nova a partir de `from`, mirando `aim`.
## `power` = dano final de um tiro (golpe × multiplicadores do jogador), calculado por quem chama.
func fire(move: Dictionary, from: Vector2, aim: float, power: float, tint: Color, extra_count: int = 0) -> void:
	var proto := _proto(move, power, tint)
	if int(move.get("shedPierce", 0)) > 0:
		# Rajada de Escamas evoluída: com a Muda completa as escamas atravessam mais um (combat.js: shedN >= 3).
		var keeper: Node = owner_node if owner_node != null else _shooter()
		if keeper != null and keeper.get("shed_n") != null and int(keeper.get("shed_n")) >= int(Balance.dragon["shed_cap"]):
			proto["pierce"] = int(proto["pierce"]) + int(move.get("shedPierce", 0))
			proto["look"] = LOOK_SCALE_SHED # só o desenho: a escama acesa que fura
	if int(proto["look"]) == LOOK_ARC:
		# Hipervoz (T3b): anéis sonoros saem do Pokémon e tremem até ~55% do alcance dos tiros.
		var ring := float(move.get("speed", 260)) * float(move.get("life", 0.9)) * 0.55
		Fx.spawn(get_tree(), Fx.N_RING, from - Vector2(0, LIFT), Vector2.ONE * (ring + 6.0) * 2.0, 0.5)
	if str(move.get("kind", "")) == "boomerang":
		_fire_boomerang(move, proto, from, aim, extra_count)
		return
	if str(move.get("kind", "")) == "cone":
		_fire_cone(move, proto, from, aim, extra_count)
		return
	if str(move.get("kind", "")) == "nova":
		# combat.js nova: n tiros em volta, mínimo 3, com tremor de ±0,06 rad.
		var n := maxi(3, int(move.get("count", 3)) + extra_count)
		var curl_k := float(move.get("curl", 0.0)) if str(move.get("type", "")) == "fairy" else 0.0
		# Pulso Sombrio evoluído (`echoWave`): uma segunda onda sai do mesmo ponto `echoWave` s depois.
		var echo_wave := float(move.get("echoWave", 0.0))
		for i in n:
			var a := float(i) / float(n) * TAU + Rng.combat.randf_range(-0.06, 0.06)
			var j := _spawn(proto, from, a)
			if echo_wave > 0.0:
				_queue_pin(proto, from, a, echo_wave)
			# Vento de Fada (`curl`): a pétala curva (gira a velocidade a `curl` rad/s) e desenha a espiral; usa o laço do
			# zigue-zague com a troca de lado adiada para nunca.
			if j >= 0 and curl_k != 0.0:
				flags[j] |= FLAG_WEAVE
				weave_t[j] = 1.0e9
				curl[j] = curl_k
			if j >= 0 and _spiral_of[move_slot[j]] > 0.0:
				spin_t[j] = _spiral_of[move_slot[j]]
				spin_a[j] = a
				spin_dir[j] = a
				spin_owner[j] = owner_node
		# Vento de Fada evoluído (`twinSpiral`): segunda espiral a meio passo e girando ao contrário; as duas se cruzam como uma flor.
		if curl_k != 0.0 and int(move.get("twinSpiral", 0)) > 0:
			for i in n:
				var a2 := (float(i) + 0.5) / float(n) * TAU + Rng.combat.randf_range(-0.06, 0.06)
				var j2 := _spawn(proto, from, a2)
				if j2 >= 0:
					flags[j2] |= FLAG_WEAVE
					weave_t[j2] = 1.0e9
					curl[j2] = -curl_k
		if curl_k != 0.0:
			# Só o desenho (golpes-fada, T6): a coroa de pétalas sai do Pokémon; evoluído, a flor de duas camadas.
			FairyFx.wind(get_tree(), from, int(move.get("twinSpiral", 0)) > 0)
		if int(proto["look"]) == LOOK_ICE_SNOW:
			# Só o desenho (golpes-gelo, T6): a tempestade de neve sai do corpo e corre até o alcance dos flocos.
			IceFx.blizzard(get_tree(), from, float(move.get("speed", 250)) * float(move.get("life", 0.7)), bool(move.get("evolved", false)))
		if int(proto["look"]) == LOOK_DARK_PULSE:
			# Só o desenho (golpes-sombrio, T6): a onda de sombra sai do corpo; evoluído, a segunda onda `echoWave` s depois.
			DarkFx.pulse(get_tree(), from, false)
			if echo_wave > 0.0:
				DarkFx.pulse(get_tree(), from, true, echo_wave)
		return
	var n := maxi(1, int(move.get("count", 1)) + extra_count)
	var spread := float(move.get("spread", 0.0))
	var hits_max := int(move.get("hitsMax", 0))
	var sl := int(proto["slot"])
	var aims := _seek_clean[sl] == 1 and _sting_aims(from, n, minf(STING_REACH, float(move.get("speed", 300)) * float(move.get("life", 1.0))))
	var preys := _venom[sl] > 0.0 and _venom_targets(from, n)
	var hunts := _prey_of[sl] == 1 and _hunt_targets(from, n)
	var charms := _charm_of[sl] == 1 and _charm_targets(from, n, float(move.get("reach", 300.0)))
	var fars := _far_targets(from, n, sl) if int(move.get("seekFar", 0)) > 0 else 0
	# Bomba Ímã: sai para quem tem mais Ímã (sem ninguém imantado, o mais perto).
	# Soco Enganador (`seekFear`): sai para o assustado mais perto (quem foge), senão como sempre.
	var fear_target := Combat.afraid_pick(from, float(move.get("speed", 330)) * float(move.get("life", 1.6))) if _dark_of[sl] == 1 else Combat.NONE
	# Par Estilhaço de Gelo + Nevasca: com a Nevasca equipada, o estilhaço sai primeiro para quem já tem Frio.
	var cold_target := Combat.cold_pick(from, float(move.get("speed", 380)) * float(move.get("life", 1.5))) if str(move.get("id", "")) == "ice-shard" and Combat.owns("blizzard") else Combat.NONE
	var magnet_target := Combat.magnet_most(from, float(move.get("speed", 280)) * float(move.get("life", 1.0))) if _steel_of[sl] == 2 else Combat.NONE
	# `spreadTotal` (Brasa): o `spread` é o leque inteiro e o tiro sai sem o tremor de ±0,03.
	var whole := int(move.get("spreadTotal", 0)) > 0
	for i in n:
		var off := 0.0 if n == 1 else (float(i) / float(n - 1) - 0.5) * spread * (1.0 if whole else float(n))
		var a := (_aims[i] if aims else aim + off) + (0.0 if whole else Rng.combat.randf_range(-0.03, 0.03))
		# Rapidez (uma estrella por inimigo distante) e Desquite (quem bateu): o tiro já sai com alvo.
		var chase := _seek_buf[i] if i < fars else (forced_target if forced_target != Combat.NONE else (magnet_target if magnet_target != Combat.NONE else (fear_target if fear_target != Combat.NONE else cold_target)))
		if chase != Combat.NONE:
			var j := _spawn(proto, from, (Combat.pos(chase) - from).angle())
			if j >= 0:
				target[j] = chase
				if look[j] == LOOK_FIST:
					_grudge_fx(j, chase)
			continue
		if preys:
			var j := _spawn(proto, from, a)
			if j >= 0:
				target[j] = _prey[i]
			continue
		if charms:
			# Encanto: cada coração sai para um dos mais fortes (com menos alvos que corações, repete).
			var j := _spawn(proto, from, (Combat.pos(_prey[i]) - from).angle())
			if j >= 0:
				target[j] = _prey[i]
			continue
		if hunts:
			# Pulso do Dragão: cada pulso sai direto para um alvo diferente, o mais ferido primeiro.
			var j := _spawn(proto, from, (Combat.pos(_prey[i]) - from).angle())
			if j >= 0:
				target[j] = _prey[i]
			continue
		if hits_max > 0:
			# rollHits: entre hitsMin e hitsMax disparos, um a cada 0,08 s (spawnPin).
			var lo := maxi(1, int(move.get("hitsMin", 1)))
			var hi := maxi(lo, hits_max)
			var hits := lo + Rng.combat.randi_range(0, hi - lo)
			for h in hits:
				_queue_pin(proto, from, a, float(h) * PIN_GAP)
			# Rajada de Escamas: cada rajada solta escamas, +1 de Muda (combat-dragon.js shedBurst; aqui já ao disparar, no
			# web só ao acabar a rajada, no máximo 0,3 s depois).
			if float(move.get("shed", 0.0)) > 0.0:
				var who: Node = owner_node if owner_node != null else _shooter()
				if who != null and who.has_method("shed_add"):
					who.call("shed_add")
					if who is Node2D and who.get("shed_n") != null:
						DragonFx.shed(get_tree(), (who as Node2D).global_position, int(who.get("shed_n")))
		else:
			var j := _spawn(proto, from, a)
			if j >= 0 and (flags[j] & FLAG_TRI) != 0:
				_tri_tag(j, (_tri_next + i) % 3)
	if int(move.get("tri", 0)) > 0:
		_tri_next = (_tri_next + n) % 3


func _tri_tag(i: int, state: int) -> void:
	flags[i] = (flags[i] & ~(3 << TRI_SHIFT)) | (state << TRI_SHIFT)
	color[i] = TRI_COLORS[state]


## Os `n` inimigos mais distantes dentro do alcance (combat-normal.js swiftTargets), em `_seek_buf`. Devolve quantos.
func _far_targets(from: Vector2, n: int, sl: int) -> int:
	if _seek_buf.size() < n:
		_seek_buf.resize(maxi(n, 16))
	var taken := {}
	_taken[sl] = taken
	var total := Combat.each_in_circle(from, float(Balance.evo["far_reach"]), _foes)
	var found := 0
	for q in mini(n, total):
		var ref := _farthest(from, total, taken)
		if ref == Combat.NONE:
			break
		taken[ref] = true
		_seek_buf[found] = ref
		found += 1
	return found


func _farthest(from: Vector2, total: int, taken: Dictionary) -> int:
	var best := Combat.NONE
	var best_d := -1.0
	for k in total:
		var ref := _foes[k]
		var d := from.distance_squared_to(Combat.pos(ref))
		if d > best_d and not taken.has(ref):
			best = ref
			best_d = d
	return best


## Rapidez evoluída: a estrela que derrota o seu alvo segue para o próximo mais distante sem estrela. Uma vez.
func _carry(i: int, fell: Vector2) -> void:
	var taken: Dictionary = _taken.get(move_slot[i], {})
	var total := Combat.each_in_circle(fell, float(Balance.evo["far_reach"]), _foes)
	# "Mais distante" de quem atirou (jogador ou companheiro): o ponto de onde a estrela saiu.
	var next := _farthest(origin[i], total, taken)
	flags[i] &= ~FLAG_CARRY
	if next == Combat.NONE:
		return
	taken[next] = true
	target[i] = next
	# Desenho: a estrela cintila onde derrubou o alvo e segue.
	var at_ := pos[i] - Vector2(0, LIFT)
	Fx.spawn(get_tree(), Fx.NE_STAR, at_, Vector2(60, 60), 0.4)
	Fx.spawn(get_tree(), Fx.L_FLASH, at_, Vector2(56, 56), 0.2, Fx.LIGHT_WHITE)
	Parts.burst(get_tree(), Parts.SPARK, at_, 5, 120.0, 0.0, TAU, STAR_GOLD, 2.0, 0.35)
	pierce[i] = maxi(pierce[i], 1)
	life[i] = maxf(life[i], age[i] + float(Balance.evo["carry_life"]))
	vel[i] = (Combat.pos(next) - pos[i]).normalized() * vel[i].length()


## Triataque: o estado do triângulo no acerto. O Frio do web (esfria e, cheio, congela) ainda não existe no port: aqui
## só atrasa.
func _tri_hit(ref: int, state: int) -> void:
	if not Combat.is_alive(ref):
		return
	match state:
		0:
			Combat.ignite(ref, 1)
		1:
			Combat.para(ref, 1)
		_:
			Combat.slow(ref, float(Balance.evo["cold_slow"]), float(Balance.evo["cold_dur"]))


## Triataque evoluído: o triângulo se parte em três menores em leque, um de cada estado.
func _tri_split(i: int, hit: int) -> void:
	var e: Dictionary = Balance.evo
	var base := vel[i].angle()
	var proto := {
		"slot": move_slot[i], "speed": float(e["split_speed"]), "life": float(e["split_life"]), "dmg": dmg[i] * float(e["split_dmg"]),
		"r": maxf(float(e["split_min"]), radius[i] * float(e["split_size"])), "pierce": 0, "bounce": 0, "homing": 0.0, "tick": 0.0,
		"blast": 0.0, "flags": FLAG_TRI, "color": color[i], "look": look[i], "falloff": 0.0, "frange": 1.0,
	}
	var at := pos[i]
	# Desenho: o triângulo se parte em três cacos coloridos com um clarão.
	Fx.spawn(get_tree(), Fx.NE_SPLIT, at - Vector2(0, LIFT), Vector2(60, 60), 0.35, 1.0)
	for k in 3:
		var a := base + float(k - 1) * float(e["split_angle"])
		var j := _spawn(proto, at - Vector2.from_angle(a) * MUZZLE, a)
		if j >= 0:
			_tri_tag(j, k)
			_mark_hit(j, hit)


## combat.js cone: muitos disparos curtos num leque `arc`, cada um com a velocidade e a vida um pouco diferentes.
func _fire_cone(move: Dictionary, proto: Dictionary, from: Vector2, aim: float, extra_count: int) -> void:
	var n := maxi(int(Balance.shapes["cone_min"]), int(move.get("count", 2)) + extra_count)
	var arc := float(move.get("arc", 0.9))
	var jitter := float(Balance.shapes["cone_jitter"])
	var fast: Array = Balance.shapes["cone_speed"]
	var last: Array = Balance.shapes["cone_life"]
	# Na boca: o sopro de chamas ou os crescentes de vento abrem no leque (só o desenho).
	var dir := Vector2.from_angle(aim)
	match int(proto["look"]):
		LOOK_BREATH:
			# Sopro do Dragão (golpes-dragao, T6): o leque de chama de dragão abre na boca.
			DragonFx.breath_mouth(get_tree(), from + dir * (MUZZLE + 6.0 + BREATH_PX * 0.5) - Vector2(0, LIFT), BREATH_PX, arc, aim)
		LOOK_CUTTER:
			Fx.spawn(get_tree(), Fx.F_SWOOSH, from + dir * (MUZZLE + 6.0 + CUTTER_PX * 0.5) - Vector2(0, LIFT), Vector2(CUTTER_PX, CUTTER_PX), 0.22, arc, aim)
		LOOK_SNARL:
			# Rosnado (golpes-sombrio, T6): o bafo de sombra abre em leque na boca; evoluído (medo mais longo), rosnados lilás.
			DarkFx.snarl(get_tree(), from, aim, float(move.get("speed", 280)) * float(move.get("life", 0.4)), arc, float(move.get("fear", 0.0)) > 1.5)
		LOOK_ICE_PUFF:
			# Sopro Gélido (golpes-gelo, T6): o cone de vapor frio abre na boca, com cristais que se formam nas bordas.
			IceFx.breath(get_tree(), from + dir * MUZZLE, aim, float(move.get("speed", 280)) * float(move.get("life", 0.45)), arc, bool(move.get("evolved", false)))
	for i in n:
		var a := aim + (float(i) / float(n - 1) - 0.5) * arc + Rng.combat.randf_range(-jitter, jitter)
		var j := _spawn(proto, from, a)
		if j < 0:
			return
		vel[j] *= Rng.combat.randf_range(float(fast[0]), float(fast[1]))
		life[j] *= Rng.combat.randf_range(float(last[0]), float(last[1]))


## Ferrão Venenoso (stingAims): um ângulo por ferrão, primeiro os sem veneno (por distância), depois
## os outros; com menos alvos que ferrões, repete. Mira manual: respeita a do jogador.
func _sting_aims(from: Vector2, n: int, reach_: float) -> bool:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player and bool(_player.get("aim_mouse")):
		return false
	var m := Combat.each_in_circle(from, reach_, _foes)
	if m == 0:
		return false
	_keys.resize(m)
	for k in m:
		var ref := _foes[k]
		_keys[k] = (STING_POISONED if Combat.poison_stacks(ref) > 0 else 0.0) + from.distance_squared_to(Combat.pos(ref))
	_aims.resize(n)
	_rank_first(m, n)
	for k in n:
		_aims[k] = (Combat.pos(_prey[k % mini(m, n)]) - from).angle()
	return true


## Venenochoque (venomTargets): uma esfera por envenenado a até 340 px, os mais perto primeiro;
## com menos envenenados que esferas, repete. Sem envenenado, voa como teleguiado comum.
func _venom_targets(from: Vector2, n: int) -> bool:
	var m := Combat.each_in_circle(from, VENOM_REACH, _foes)
	var live := 0
	for k in m:
		var ref := _foes[k]
		if Combat.poison_stacks(ref) > 0 and from.distance_squared_to(Combat.pos(ref)) <= VENOM_REACH * VENOM_REACH:
			_foes[live] = ref
			live += 1
	if live == 0:
		return false
	_keys.resize(live)
	for k in live:
		_keys[k] = from.distance_squared_to(Combat.pos(_foes[k]))
	_rank_first(live, n)
	var got := mini(live, n)
	for k in range(got, n):
		_prey[k] = _prey[k % got]
	return true


## Mira `prey` (combat-dragon.js preyPick): os `n` alvos de maior vida perdida a até `prey_reach`, um por tiro (repete se
## houver menos alvos que tiros). Sem alvo, o tiro voa como teleguiado comum.
func _hunt_targets(from: Vector2, n: int) -> bool:
	if _hunt_buf.size() < Combat.PREY_MAX:
		_hunt_buf.resize(Combat.PREY_MAX)
	var got := Combat.prey_pick(from, float(Balance.dragon["prey_reach"]), n, _hunt_buf)
	if got == 0:
		return false
	_prey.resize(maxi(n, 1))
	for k in n:
		_prey[k] = _hunt_buf[k % got]
	return true


## Mira do Encanto: os `n` inimigos de maior vida a até `reach`, um por coração. Sem alvo, o coração voa como teleguiado comum.
func _charm_targets(from: Vector2, n: int, reach: float) -> bool:
	if _hunt_buf.size() < Combat.PREY_MAX:
		_hunt_buf.resize(Combat.PREY_MAX)
	var got := Combat.strongest_pick(from, reach, n, _hunt_buf)
	if got == 0:
		return false
	_prey.resize(maxi(n, 1))
	for k in n:
		_prey[k] = _hunt_buf[k % got]
	return true


## Encanto ao acertar: Fraqueza no máximo e atordoado `stun` s (chefes ×0,35). Evoluído (`charm2`): se o alvo já estava no máximo,
## o coração rebate em até 2 vizinhos (instantâneo, 60% do dano; desvio do voo do web).
func _charm_hit(i: int, ref: int) -> void:
	var sl := move_slot[i]
	var mv: Dictionary = _moves_of[sl]
	var was_max := Combat.weak_stacks(ref) >= Balance.weak_cap
	_charm_apply(ref, mv)
	if int(mv.get("charm2", 0)) > 0 and was_max:
		var got := Combat.strongest_pick(Combat.pos(ref), CHARM_BOUNCE_R, 3, _hunt_buf, ref)
		for k in mini(got, 2):
			var o := _hunt_buf[k]
			FairyFx.charm_hop(get_tree(), Combat.pos(ref), Combat.pos(o)) # só o desenho (T6)
			Combat.strike(o, dmg[i] * CHARM_BOUNCE_MUL, _names[sl], _slot_prof[sl])
			_charm_apply(o, mv)


func _charm_apply(ref: int, mv: Dictionary) -> void:
	if not Combat.is_alive(ref):
		return
	var cap := Balance.weak_cap
	var need := cap - Combat.weak_stacks(ref)
	if need > 0:
		Combat.weak_apply(ref, need)
	# P6 Geocontrol + Encanto: cada 2 acúmulos do Geocontrol prolongam o atordoamento em 0,15 s (a Fraqueza já está no teto).
	var fb: Dictionary = Balance.fairy
	var extra := float(_owner_stacks(&"geomancy") / int(fb["geo_charm_step"])) * float(fb["geo_charm_stun"])
	var secs := (float(mv.get("stun", 0.6)) + extra) * (CHARM_BOSS if Combat.is_heavy(ref) else 1.0)
	Combat.stun(ref, secs)
	FairyFx.charm_seal(get_tree(), Combat.pos(ref), secs, extra > 0.0) # só o desenho (T6): selo; maior com o Geocontrol (P6)


## Par Pulso do Dragão + Rajada de Escamas: com a Muda completa o pulso ganha +1 salto, e cada salto renova `pair_leap_renew` s dela.
func _muda_leaps() -> int:
	var who: Node = owner_node if owner_node != null else _shooter()
	if who == null or who.get("shed_n") == null:
		return 0
	return 1 if int(who.get("shed_n")) >= int(Balance.dragon["shed_cap"]) else 0


func _muda_renew() -> void:
	var who: Node = owner_node if owner_node != null else _shooter()
	if who == null or who.get("shed_t") == null or int(who.get("shed_n")) < int(Balance.dragon["shed_cap"]):
		return
	who.set("shed_t", minf(float(Balance.dragon["shed_dur"]), float(who.get("shed_t")) + float(Balance.dragon["pair_leap_renew"])))


## Salto do Pulso do Dragão (combat-dragon.js dragonLeap): se o golpe rematou o alvo ou o deixou abaixo de `leap_below` da vida,
## o mesmo pulso segue para o próximo mais ferido a até `leap_reach` que ele ainda não acertou, ganhando `leap_life` s de vida.
func _leap(i: int, ref: int) -> bool:
	var d: Dictionary = Balance.dragon
	if Combat.is_alive(ref) and Combat.hp_ratio(ref) >= float(d["leap_below"]):
		return false
	if _hunt_buf.size() < Combat.PREY_MAX:
		_hunt_buf.resize(Combat.PREY_MAX)
	var from := pos[i]
	var m := Combat.prey_pick(from, float(d["leap_reach"]), 4, _hunt_buf)
	var next := Combat.NONE
	for k in m:
		var cand := _hunt_buf[k]
		if cand != ref and not _already_hit(i, cand):
			next = cand
			break
	if next == Combat.NONE:
		return false
	roll_n[i] += 1
	_muda_renew()
	DragonFx.leap(get_tree(), from, Combat.pos(next), roll_n[i] > _leap_of[move_slot[i]])
	var sp := vel[i].length()
	if sp <= 0.0:
		sp = 280.0
	vel[i] = (Combat.pos(next) - from).normalized() * sp
	prev[i] = from
	target[i] = next
	age[i] = maxf(0.0, age[i] - float(d["leap_life"]))
	return true


## Presas das Dracoflechas em voo (par Dracoflechas + Meteoro). Devolve quantas couberam em `out`.
func dart_targets(out: PackedInt32Array) -> int:
	if _clock > _dart_until:
		return 0
	var n := 0
	for k in mini(_dart_n, out.size()):
		if Combat.is_alive(_dart_refs[k]):
			out[n] = _dart_refs[k]
			n += 1
	return n


## Os `n` menores de `_keys[0..m)` (em ordem) vão para `_prey`, os refs vindos de `_foes`.
## Seleção simples: m e n são pequenos e isto roda no lançamento, não por tiro.
func _rank_first(m: int, n: int) -> void:
	_prey.resize(maxi(n, 1))
	var got := mini(m, n)
	for k in got:
		var best := -1
		for q in m:
			if _keys[q] >= INF:
				continue
			if best < 0 or _keys[q] < _keys[best]:
				best = q
		_prey[k] = _foes[best]
		_keys[best] = INF


## combat.js boomerang: n lâminas abertas em `spread` × min(n, 3), perfuração sem limite, vida
## ida × 4 + 1,5 s (para não sumir antes de voltar).
func _fire_boomerang(move: Dictionary, proto: Dictionary, from: Vector2, aim: float, extra_count: int) -> void:
	var n := maxi(1, int(move.get("count", 1)) + extra_count)
	var spread := float(move.get("spread", 0.5))
	var sp := float(move.get("speed", 300))
	var out := float(move.get("radius", 200)) * Combat.reach_of(_shooter(), move) / maxf(sp, 1.0)
	# Dracoflechas (`prey`): cada flecha sai para um dos mais feridos; com menos alvos que flechas, as sobras abrem em leque.
	var hunts := _prey_of[int(proto["slot"])] == 1 and _hunt_targets(from, n)
	if hunts:
		# Par Dracoflechas + Meteoro: guarda as presas enquanto as flechas voam (ida e volta).
		_dart_n = mini(n, _dart_refs.size())
		for k in _dart_n:
			_dart_refs[k] = _prey[k]
		_dart_until = _clock + out * 2.0
	for k in n:
		var a := aim + (0.0 if n == 1 else (float(k) / float(n - 1) - 0.5) * spread * float(mini(n, 3)))
		if hunts:
			a = (Combat.pos(_prey[k]) - from).angle()
			if k > 0 and _prey[k] == _prey[k - 1]:
				a += 0.15 if k % 2 == 0 else -0.15 # mesmo alvo que a flecha anterior: abre um pouco
		var i := _spawn(proto, from, a)
		if i < 0:
			continue
		flags[i] |= FLAG_BOOM
		boom[i] = out
		life[i] = out * 4.0 + 1.5
		pierce[i] = BOOM_PIERCE


## Quantos o tiro atravessa. Golpe de Fantasma é etéreo (combat.js pierceOf): atravessa todos (`Balance.ghost.pierce`), menos o Osso Sombrio, que se parte no primeiro acerto.
func _pierce_of(move: Dictionary) -> int:
	var base := int(move.get("pierce", 0))
	if str(move.get("type", "")) == "ghost" and str(move.get("id", "")) != "shadow-bone":
		return maxi(base, int(Balance.ghost["pierce"]))
	return base


## Curva do tiro: a do golpe ou, com o Emblema Teleguiado do parceiro, a maior das duas (combat.js shotHome; só os tiros
## retos, ricochetes e as bolhas da nova do jogador, como no web; bumerangue e leque seguem o próprio caminho).
func _homing_of(move: Dictionary) -> float:
	var h := float(move.get("homing", 0))
	if Traits.homing > 0.0 and not Combat.by_ally and HOMING_KINDS.has(str(move.get("kind", ""))):
		return maxf(h, Traits.homing)
	return h


const HOMING_KINDS: Array[String] = ["projectile", "bounce", "homing", "nova"]


func _proto(move: Dictionary, power: float, tint: Color) -> Dictionary:
	var id := str(move.get("id", ""))
	if not _slot_of.has(id):
		_slot_of[id] = _names.size()
		_names.append(str(move.get("name", id)))
		_slot_prof.append(-1)
		_speed_of.append(0.0)
		_slot_back_prof.append(-1)
		_back_mul.append(1.0)
		_moves_of.append({})
		_venom.append(0.0)
		_prey_of.append(0)
		_charm_of.append(0)
		_dart_of.append(0)
		_leap_of.append(0)
		_curtain_of.append(0.0)
		_flinch.append(0.0)
		_leech.append(0.0)
		_splat_n.append(0)
		_splat_k.append(0.0)
		_seek_clean.append(0)
		_steel_of.append(0)
		_dark_of.append(0)
		_ghost_of.append(0)
		_ice_of.append(0)
		_ice_evo.append(0)
		_acid.append(0)
		_spiral_of.append(0.0)
		_focus_of.append(0)
		_evo_r.append(0.0)
		_corrode_of.append(0.0)
		_mud_miss.append(0.0)
		_pool.append(0.0)
		_pool_k.append(0.0)
		_lumps.append(0)
		_chips.append(0)
		_plant_s.append(0.0)
		_bomb_r.append(0.0)
		_stick_of.append(0)
		_roll_of.append(0.0)
		_ember_of.append(0)
		_skin_of.append(0)
		_grow_of.append(0.0)
		_star_of.append(0)
		_eblast_of.append(0.0)
		_earm_of.append(0.0)
		_esize_of.append(1.0)
		_burn_of.append(0)
	# Perfil de estados do golpe (veneno, confusão...; plano golpes-psiquico-veneno, T1), atualizado a
	# cada lançamento porque o golpe pode subir de nível.
	_slot_prof[int(_slot_of[id])] = Combat.profile(move)
	var sl: int = int(_slot_of[id])
	_speed_of[sl] = float(move.get("speed", 300))
	_moves_of[sl] = move
	_venom[sl] = float(move.get("venom", 0.0))
	_prey_of[sl] = 1 if float(move.get("prey", 0.0)) > 0.0 else 0
	_charm_of[sl] = 1 if float(move.get("charm", 0.0)) > 0.0 else 0
	_dart_of[sl] = 1 if int(move.get("dart", 0)) > 0 else 0
	_leap_of[sl] = int(move.get("leap", 0))
	_curtain_of[sl] = float(move.get("curtain", 0.0))
	_flinch[sl] = float(move.get("flinch", 0.0))
	# Guardado só quando há: o tiro de quem não tem (companheiro) não zera o do jogador; a marca vai por tiro.
	if float(move.get("leech", 0.0)) > 0.0:
		_leech[sl] = float(move["leech"])
	_splat_n[sl] = int(move.get("splat", 0))
	_splat_k[sl] = float(move.get("splatK", 0.35))
	_seek_clean[sl] = 1 if float(move.get("seekClean", 0.0)) > 0.0 else 0
	_ghost_of[sl] = (1 if float(move.get("edgeBlast", 0.0)) > 0.0 else 0) | (2 if float(move.get("flame", 0.0)) > 0.0 else 0) | (8 if float(move.get("link", 0.0)) > 0.0 else 0) | (4 if str(move.get("id", "")) == "shadow-bone" and int(move.get("splinter", 0)) > 0 else 0)
	_ice_of[sl] = int(move.get("crack", 0)) if str(move.get("type", "")) == "ice" else 0
	_ice_evo[sl] = 1 if bool(move.get("evolved", false)) else 0
	_dark_of[sl] = 1 if float(move.get("seekFear", 0.0)) > 0.0 else 0
	_steel_of[sl] = 1 if float(move.get("seekFew", 0.0)) > 0.0 else (2 if float(move.get("seekMost", 0.0)) > 0.0 else 0)
	_acid[sl] = 1 if float(move.get("corrode", 0.0)) > 0.0 and int(move.get("bounce", 0)) > 0 else 0
	_spiral_of[sl] = float(move.get("spiral", 0.0))
	_focus_of[sl] = 1 if float(move.get("focus", 0.0)) > 0.0 else 0
	_corrode_of[sl] = float(move.get("corrode", 0.0))
	_evo_r[sl] = float(move.get("radius", 0.0)) * Combat.reach_of(_shooter(), move)
	if int(move.get("reapBack", 0)) > 0:
		_slot_back_prof[sl] = Combat.profile({"id": id + "#back", "type": move.get("type", ""), "conf": 0,
			"reap": int(move.get("reapBack", 0)), "mindK": move.get("mindK", 1.0)})
		_back_mul[sl] = float(move.get("backMul", 1.0))
	_mud_miss[sl] = float(move.get("mudPool", 0.0))
	_pool[sl] = float(move.get("pool", 0.0))
	_pool_k[sl] = float(move.get("poolK", 0.0))
	_lumps[sl] = int(move.get("lumps", 0))
	_chips[sl] = int(move.get("lascas", 0))
	_plant_s[sl] = float(move.get("plant", 0.0))
	_stick_of[sl] = int(move.get("stick", 0))
	_roll_of[sl] = float(move.get("roll", 0.0))
	_bomb_r[sl] = float(move.get("radius", 0.0)) * Combat.area_of(_shooter(), move)
	# Brasa (Fogo): bola de fogo que cresce com a distância e, evoluída, estoura em estrela.
	var ember := str(move.get("type", "")) == "fire" and str(move.get("kind", "")) == "projectile"
	_ember_of[sl] = (2 if str(move.get("palette", "")) == "wisp" else 1) if ember else 0
	_skin_of[sl] = _skin_types.find(str(move.get("type", ""))) + 1
	if ember:
		var evolved := bool(move.get("evolved", false))
		_grow_of[sl] = float(move.get("grow", 0.5))
		_star_of[sl] = int(move.get("star", 0)) if evolved else 0
		var blast_r := float(move.get("radius", 0.0)) if evolved else 0.0
		_eblast_of[sl] = blast_r
		_earm_of[sl] = blast_r if blast_r > 0.0 else EMBER_ARM
		_esize_of[sl] = float(move.get("size", EMBER_SIZE)) / EMBER_SIZE
		_burn_of[sl] = int(move.get("burn", 1))
	# Par Polir Rocha + Rolamento: cada acúmulo do potenciador soma velocidade e dano de saída ao matacão.
	var polish := 1.0
	var power_mul := 1.0
	if float(move.get("roll", 0.0)) > 0.0:
		var held: Variant = _shooter().get("buffs") if _shooter() != null else null
		if held != null:
			var st := float(held.call("stacks_of", &"rock-polish"))
			polish += float(Balance.rock["polish_speed"]) * st
			power_mul += float(Balance.rock["polish_dmg"]) * st
	var f := 0
	if int(move.get("mudMiss", 0)) > 0:
		f |= FLAG_MUDMISS
	if int(move.get("mudBomb", 0)) > 0:
		f |= FLAG_MUDBOMB
	if _plant_s[sl] > 0.0:
		f |= FLAG_PLANT
	if id == "bouncy-bubble":
		f |= FLAG_POP
	if bool(move.get("blast", false)) or int(move.get("blast", 0)) > 0:
		f |= FLAG_BLAST
	if id == "energy-ball":
		f |= FLAG_ENERGY
	if float(move.get("weave", 0.0)) > 0.0:
		f |= FLAG_WEAVE
	if float(move.get("mist", 0.0)) > 0.0:
		f |= FLAG_MIST
	if int(move.get("splat", 0)) > 0:
		f |= FLAG_SPLAT
	if int(move.get("hop", 0)) > 0:
		f |= FLAG_HOP
	if int(move.get("unbalance", 0)) > 0:
		f |= FLAG_UNBALANCE
	if float(move.get("leech", 0.0)) > 0.0:
		f |= FLAG_LEECH
	if int(move.get("tri", 0)) > 0:
		f |= FLAG_TRI
		if int(move.get("triSplit", 0)) > 0:
			f |= FLAG_TRI_SPLIT
	if int(move.get("seekFar", 0)) > 0 and int(move.get("carry", 0)) > 0:
		f |= FLAG_CARRY
	# Regras de evolução de Psíquico e Veneno (plano 2026-12-04-ataques-erros-e-evolucao, T6).
	if int(move.get("split", 0)) > 0:
		f |= FLAG_WAVESPLIT
	if float(move.get("backTrail", 0.0)) > 0.0:
		f |= FLAG_TRAIL
	if float(move.get("sludgeBomb", 0.0)) > 0.0:
		f |= FLAG_BOMB
	if float(move.get("venomPierce", 0.0)) > 0.0:
		f |= FLAG_THRU
	if float(move.get("acidBurst", 0.0)) > 0.0:
		f |= FLAG_ACIDRAIN
	if float(move.get("venomBurst", 0.0)) > 0.0:
		f |= FLAG_VBURST
	if float(move.get("critSplit", 0.0)) > 0.0:
		f |= FLAG_CRITSPLIT
	if float(move.get("crossCut", 0.0)) > 0.0:
		f |= FLAG_CROSS
	# Tamanho do tiro e raio da explosão com o fator de área (combat.js `sz`/`rad`; plano fator-de-area).
	var k := Combat.area_of(_shooter(), move)
	# Terra (T5): a gota e a bola evoluídas têm desenho próprio.
	var lk := int(LOOK_OF.get(id, 0))
	if lk == LOOK_MUD and _mud_miss[sl] > 0.0:
		lk = LOOK_MUD_EVO
	elif lk == LOOK_BALL and _lumps[sl] > 0:
		lk = LOOK_BALL_EVO
	return {
		"slot": int(_slot_of[id]), "speed": float(move.get("speed", 300)) * polish, "life": float(move.get("life", 1.0)),
		"dmg": power * power_mul, "r": EMBER_HIT_R if ember else float(move.get("size", 6)) * k, "pierce": _pierce_of(move),
		"bounce": int(move.get("bounce", 0)), "homing": _homing_of(move),
		"tick": float(move.get("tick", 0)), "blast": float(move.get("radius", 0)) * k if (f & FLAG_BLAST) != 0 else 0.0,
		"flags": f | (FLAG_ALLY if Combat.by_ally else 0), "color": tint, "look": lk,
		"kit": Combat.ally_kit,
		"fight": (1 if int(move.get("splitN", 0)) > 0 else 0) | (2 if id == "focus-blast" else 0) \
			| (32 if float(move.get("orbBounce", 0.0)) > 0.0 else 0) | (64 if float(move.get("eatStones", 0.0)) > 0.0 else 0) \
			| (16 if float(move.get("rollBurst", 0.0)) > 0.0 else 0) | (4 if int(move.get("splinter", 0)) > 0 and str(move.get("type", "")) == "rock" else 0) | (8 if float(move.get("gemRing", 0.0)) > 0.0 else 0) | (128 if int(move.get("kissBack", 0)) > 0 else 0),
		"falloff": float(move.get("falloff", 0.0)),
		"frange": float(move.get("speed", 300)) * float(move.get("life", 1.0)),
	}


func _queue_pin(proto: Dictionary, from: Vector2, aim: float, delay: float) -> void:
	if delay <= 0.0:
		_spawn(proto, from, aim)
		return
	_pin_t.append(delay)
	_pin_aim.append(aim)
	_pin_from.append(from)
	_pin_proto.append(proto)


func _spawn(proto: Dictionary, from: Vector2, aim: float) -> int:
	if count >= CAP:
		return -1
	var i := count
	count += 1
	var dir := Vector2.from_angle(aim)
	pos[i] = from + dir * MUZZLE
	prev[i] = pos[i]
	vel[i] = dir * float(proto["speed"])
	age[i] = 0.0
	life[i] = float(proto["life"])
	dmg[i] = float(proto["dmg"])
	radius[i] = float(proto["r"])
	homing[i] = float(proto["homing"])
	seek_t[i] = 0.0
	spin_t[i] = 0.0
	boom[i] = 0.0
	planted[i] = -1.0
	weave_t[i] = WEAVE_EVERY * 0.5
	curl[i] = 0.0
	tick[i] = float(proto["tick"])
	blast[i] = float(proto["blast"])
	falloff[i] = float(proto["falloff"])
	frange[i] = maxf(1.0, float(proto["frange"]))
	origin[i] = pos[i]
	pierce[i] = int(proto["pierce"])
	bounce[i] = int(proto["bounce"])
	flags[i] = int(proto["flags"]) | (FLAG_ALLY if Combat.by_ally else 0)
	fight[i] = int(proto.get("fight", 0))
	roll_n[i] = 0
	roll_extra[i] = 0.0
	target[i] = Combat.NONE
	move_slot[i] = int(proto["slot"])
	kit[i] = int(proto["kit"]) if proto.has("kit") else Combat.ally_kit
	look[i] = int(proto["look"])
	if look[i] == LOOK_ARC:
		if _voice_n % NOTE_EVERY == 0:
			look[i] = LOOK_NOTE
		_voice_n += 1
	color[i] = proto["color"]
	hit_n[i] = 0
	_ember[i] = _ember_of[move_slot[i]]
	_rig[i] = -1
	if _ember[i] > 0:
		_ember_serial += 1
		_eseed[i] = fmod(float(_ember_serial) * 0.618034, 1.0)
		var sk := _skin_of[move_slot[i]] if (flags[i] & FLAG_ALLY) == 0 else 0
		_rig[i] = _rig_take(_ember[i] == 2, dir.angle(), sk)
	return i


# ---------------------------------------------------------------- passo

func _physics_process(delta: float) -> void:
	_clock += delta
	_tick_pins(delta)
	_bind_map()
	var view := _view_rect()
	var i := count - 1
	while i >= 0:
		Combat.by_ally = (flags[i] & FLAG_ALLY) != 0
		Combat.ally_kit = kit[i]
		if _step(i, delta, view):
			_remove_at(i)
		i -= 1
	Combat.by_ally = false
	_sync_draw()


## Troca de arena. Cancela também as rajadas pendentes e devolve os rastros de brasa ao pool.
func clear() -> void:
	_pin_t.clear()
	_pin_aim.clear()
	_pin_from.clear()
	_pin_proto.clear()
	while count > 0:
		_remove_at(count - 1)
	_sync_draw()


func _tick_pins(delta: float) -> void:
	var k := _pin_t.size() - 1
	while k >= 0:
		_pin_t[k] -= delta
		if _pin_t[k] <= 0.0:
			# A rajada sai de onde o jogador está agora, na mira guardada.
			var player := get_tree().get_first_node_in_group("player") as Node2D
			var from := player.global_position if player else _pin_from[k]
			_spawn(_pin_proto[k], from, _pin_aim[k])
			var last := _pin_t.size() - 1
			_pin_t[k] = _pin_t[last]
			_pin_aim[k] = _pin_aim[last]
			_pin_from[k] = _pin_from[last]
			_pin_proto[k] = _pin_proto[last]
			_pin_t.resize(last)
			_pin_aim.resize(last)
			_pin_from.resize(last)
			_pin_proto.resize(last)
		k -= 1


## Avança um tiro; devolve true se ele acabou.
func _step(i: int, delta: float, view: Rect2) -> bool:
	age[i] += delta
	if age[i] >= life[i]:
		_expire(i)
		return true
	if spin_t[i] > 0.0:
		_spiral(i, delta)
		if _blocked(pos[i]):
			_block_fx(i)
			return true
		return _collide(i)
	if homing[i] > 0.0:
		_home(i, delta)
	if (fight[i] & 2) != 0:
		_absorb_spheres(i)
	if (fight[i] & 32) != 0:
		_gem_orbit(i)
	if (fight[i] & 64) != 0:
		_roll_eat(i)
	if (flags[i] & FLAG_BOOM) != 0 and _boomerang(i, delta):
		return true
	if (flags[i] & FLAG_WEAVE) != 0:
		weave_t[i] -= delta
		if weave_t[i] <= 0.0:
			weave_t[i] = WEAVE_EVERY
			curl[i] = -WEAVE_CURL if curl[i] > 0.0 else WEAVE_CURL
		vel[i] = vel[i].rotated(curl[i] * delta)
	prev[i] = pos[i]
	pos[i] += vel[i] * delta
	# Psicocorte evoluído: na volta, deixa um corte no chão a cada tanto.
	if (flags[i] & (FLAG_TRAIL | FLAG_BACK)) == (FLAG_TRAIL | FLAG_BACK):
		var every := float(Balance.evo["trail_every"])
		if floorf(age[i] / every) != floorf((age[i] - delta) / every):
			var area := AreaSystem.of(get_tree())
			if area:
				area.cut_trail(pos[i], _moves_of[move_slot[i]], vel[i])
	if look[i] == 9 or look[i] == 10:
		if floorf(age[i] * TRAIL_EVERY) != floorf((age[i] - delta) * TRAIL_EVERY):
			_trail(i)
	if not view.has_point(pos[i]):
		return true
	# js/systems/combat.js:2363: muro ou tronco tira o tiro antes de olhar os inimigos.
	if _blocked(pos[i]):
		_block_fx(i)
		return true
	return _collide(i)


## Psíquico evoluído (projectile.js `spiral`): o tiro gira em volta de quem lançou, abrindo, e depois sai; com `focus`,
## contra o inimigo mais confuso a até `spiral_reach`. A vida não corre enquanto gira.
func _spiral(i: int, delta: float) -> void:
	var e: Dictionary = Balance.evo
	var sl := move_slot[i]
	spin_t[i] -= delta
	life[i] += delta
	spin_a[i] += float(e["spiral_turn"]) * delta
	var rr := float(e["spiral_r0"]) + float(e["spiral_r1"]) * (1.0 - maxf(0.0, spin_t[i]) / maxf(_spiral_of[sl], 0.001))
	var home := spin_owner[i]
	if home == null or not is_instance_valid(home):
		home = _shooter() as Node2D
	prev[i] = pos[i]
	if home:
		pos[i] = home.global_position + Vector2(cos(spin_a[i]) * rr, sin(spin_a[i]) * rr * float(e["spiral_y"]))
	if spin_t[i] > 0.0:
		return
	spin_t[i] = 0.0
	var dir := spin_dir[i]
	origin[i] = pos[i]
	if _focus_of[sl] == 1:
		var best := Combat.most_confused(pos[i], float(e["spiral_reach"]), _burst_foes)
		if best != Combat.NONE:
			target[i] = best
			dir = (Combat.pos(best) - pos[i]).angle()
	vel[i] = Vector2.from_angle(dir) * vel[i].length()
	# Desenho: clarão no rumo da saída e mira no alvo. Os tiros de um lançamento saem no mesmo tique: um clarão a cada
	# EVO_FX_GAP s, no primeiro que sai.
	if _evo_fx_due(EVO_FX_LAUNCH):
		Fx.spawn(get_tree(), Fx.PE_LAUNCH, pos[i] - Vector2(0, LIFT) + Vector2.from_angle(dir) * 10.0, Vector2(68, 40), 0.28, 0.0, dir)
		if target[i] != Combat.NONE:
			Fx.spawn(get_tree(), Fx.PE_LOCK, Combat.pos(target[i]) - Vector2(0, LIFT + 4.0), Vector2(44, 44), 0.45)


## Tiro filho de uma evolução (golpe derivado já pronto), com raio próprio.
func dart(move: Dictionary, from: Vector2, aim: float, power: float, r: float, tint: Color) -> int:
	var proto := _proto(move, power, tint)
	proto["r"] = r
	return _spawn(proto, from, aim)


## Par Poder Ancestral + Gema do Poder: a gema que passa por uma rocha orbital ganha +1 ricochete (cada rocha conta uma vez por
## gema, até `orb_bounce_cap`). `roll_n` guarda as rochas já usadas (uma máscara de 8 bits).
func _gem_orbit(i: int) -> void:
	var area := AreaSystem.of(get_tree())
	if area == null:
		return
	var o := area.orbit_touch(pos[i], radius[i])
	if o < 0:
		return
	var bit := 1 << (o & 7)
	var used := roll_n[i]
	if (used & bit) != 0:
		return
	var taken := 0
	for q in 8:
		taken += (used >> q) & 1
	if taken >= int(Balance.rock["orb_bounce_cap"]):
		return
	roll_n[i] = used | bit
	bounce[i] += 1
	RockFx.gem_touch(get_tree(), pos[i])


## Par Rolamento + Pedras Furtivas: o matacão engole as pedras furtivas que atravessa e ganha `stone_eat` de dano por pedra.
func _roll_eat(i: int) -> void:
	var area := AreaSystem.of(get_tree())
	if area == null:
		return
	var eaten := area.eat_stones(pos[i], radius[i] + float(Balance.rock["eat_r"]))
	if eaten > 0:
		roll_extra[i] += float(Balance.rock["stone_eat"]) * float(eaten)


## Rajada de Pedras: a pedrinha fica cravada (até `stick_cap`); evoluída (`stickPop`), ao cravar a última as pedras estouram em
## área com `stickPop` do dano da pedrinha, no alvo e em volta.
func _stick(i: int, ref: int, sl: int, power: float) -> void:
	var cap := int(Balance.rock["stick_cap"])
	var c := Combat.stick_add(ref, _stick_of[sl], cap)
	var pop := float(_moves_of[sl].get("stickPop", 0.0))
	if pop > 0.0 and c >= cap:
		Combat.stick_take(ref)
		RockFx.stick_pop(get_tree(), Combat.pos(ref), float(Balance.rock["stick_pop_r"]))
		_burst(Combat.pos(ref), float(Balance.rock["stick_pop_r"]), power * pop, sl, Combat.NONE, 0, 0.0)


## Rolamento evoluído (Avalanche): ao fim da corrida o matacão estoura em área com o dano acumulado e deixa 3 Astilhas (a do
## golpe e mais 2).
func _roll_burst(i: int) -> void:
	var sl := move_slot[i]
	if roll_n[i] == 0:
		return
	var r := float(Balance.rock["roll_burst_r"])
	var power := dmg[i] * minf(float(Balance.rock["roll_cap"]), 1.0 + _roll_of[sl] * float(roll_n[i]) + roll_extra[i])
	RockFx.roll_burst(get_tree(), pos[i], r)
	var n := Combat.each_in_circle(pos[i], r, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if pos[i].distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		Combat.strike(ref, power, _names[sl], _slot_prof[sl])
		Combat.shatter_apply(ref, 2)


## Arremesso de Pedra evoluído (Pedra Afiada): ao acertar, racha em `splinter` lascas em leque, na direção em que seguia (atrás do
## alvo), com `splinterDmg` do dano; as lascas não acertam o alvo de novo e deixam Astilhas como qualquer golpe de Pedra.
func _rock_splinters(i: int, hit: int) -> void:
	var b: Dictionary = Balance.rock
	var sl := move_slot[i]
	fight[i] &= ~4
	var n := int(_moves_of[sl].get("splinter", 3))
	var ang := vel[i].angle()
	var proto := {
		"slot": sl, "speed": float(b["splinter_speed"]), "life": float(b["splinter_life"]),
		"dmg": dmg[i] * float(_moves_of[sl].get("splinterDmg", 0.4)), "r": float(b["splinter_size"]), "pierce": 1, "bounce": 0,
		"homing": 0.0, "tick": 0.0, "blast": 0.0, "flags": 0, "color": color[i], "look": look[i], "falloff": 0.0, "frange": 1.0,
	}
	for k in n:
		var j := _spawn(proto, pos[i], ang + (float(k) - float(n - 1) * 0.5) * float(b["splinter_angle"]))
		if j < 0:
			break
		_mark_hit(j, hit)


## Gema do Poder evoluída (Raio Meteórico): no último acerto estoura num anel de `gemRing` px, com `gemDmg` do dano e 2 Astilhas
## (a do acerto comum e mais 1) em todos.
func _gem_ring(i: int, hit: int) -> void:
	var sl := move_slot[i]
	var r := float(_moves_of[sl].get("gemRing", 80.0))
	var at := pos[i]
	RockFx.gem_ring(get_tree(), at, r)
	var n := Combat.each_in_circle(at, r, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if at.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		if ref != hit:
			Combat.strike(ref, dmg[i] * float(_moves_of[sl].get("gemDmg", 0.5)), _names[sl], _slot_prof[sl])
		Combat.shatter_apply(ref, 1)


## Par P4 (Esfera de Aura + Explosão Focal): a bola da Explosão Focal engole as Esferas de Aura que passam por ela e cresce
## `absorb_mul` por esfera.
func _absorb_spheres(i: int) -> void:
	var sl := int(_slot_of.get("aura-sphere", -1))
	if sl < 0:
		return
	var f: Dictionary = Balance.fight
	var reach := radius[i] + float(f["absorb_r"])
	var side := flags[i] & FLAG_ALLY
	for j in count:
		if j == i or move_slot[j] != sl or (flags[j] & FLAG_ALLY) != side or age[j] >= life[j]:
			continue
		if pos[j].distance_squared_to(pos[i]) <= reach * reach:
			dmg[i] *= float(f["absorb_mul"])
			age[j] = life[j]
			# Só o desenho: a esfera escorre para dentro e a bola cresce (contada no alfa da cor).
			FightFx.siphon(get_tree(), pos[j], pos[i])
			var c := color[i]
			c.a = maxf(0.0, c.a - ABSORB_SHOW)
			color[i] = c


## Esfera de Aura evoluída (Onda Certera): ao acertar, racha em `splitN` esferas pequenas que caçam outros inimigos; no
## máximo `aura_cap` filhas vivas (as da Confusão contam junto).
func _aura_split(i: int, hit: int) -> void:
	var f: Dictionary = Balance.fight
	var sl := move_slot[i]
	fight[i] &= ~1
	var live := 0
	for j in count:
		if (flags[j] & FLAG_WAVECHILD) != 0:
			live += 1
	var n := int(_moves_of[sl].get("splitN", 3))
	var ang := vel[i].angle()
	var proto := {
		"slot": sl, "speed": vel[i].length() * float(f["aura_speed"]), "life": float(f["aura_life"]),
		"dmg": dmg[i] * float(_moves_of[sl].get("splitDmg", 0.5)),
		"r": maxf(float(f["aura_r_min"]), radius[i] * float(f["aura_r"])), "pierce": 0, "bounce": 0,
		"homing": float(f["aura_homing"]), "tick": 0.0, "blast": 0.0, "flags": FLAG_WAVECHILD, "color": color[i],
		"look": look[i], "falloff": 0.0, "frange": 1.0,
	}
	var at := pos[i]
	# Cada filha ganha um alvo próprio: os mais perto, menos quem acabou de ser acertado.
	n = mini(n, _aura_pick.size())
	var near := Combat.each_in_circle(at, SEEK_RANGE, _burst_foes)
	for q in n:
		var best := Combat.NONE
		var best_d := INF
		for t in near:
			var ref := _burst_foes[t]
			if ref == hit:
				continue
			var taken := false
			for u in q:
				if _aura_pick[u] == ref:
					taken = true
					break
			if taken:
				continue
			var d := at.distance_squared_to(Combat.pos(ref))
			if d < best_d:
				best_d = d
				best = ref
		_aura_pick[q] = best
	var k := 0
	while k < n and live < int(f["aura_cap"]):
		# Sai já virada para o alvo (uma esfera que volta por trás quase para) e, sem alvo, em leque.
		var fan := (float(k) - float(n - 1) * 0.5) * float(f["aura_angle"])
		var aim := ang + fan
		if _aura_pick[k] != Combat.NONE:
			aim = (Combat.pos(_aura_pick[k]) - at).angle()
		var j := _spawn(proto, at, aim)
		if j < 0:
			break
		_mark_hit(j, hit)
		if _aura_pick[k] != Combat.NONE:
			target[j] = _aura_pick[k]
		k += 1
		live += 1


## Confusão evoluída (psyProjHit): ao tocar quem tem 3 ou mais de Confusão, saem duas ondas pequenas para os lados, que
## perseguem; no máximo `wave_cap` filhas vivas.
func _split_wave(i: int, hit: int) -> void:
	var e: Dictionary = Balance.evo
	flags[i] &= ~FLAG_WAVESPLIT
	var live := 0
	for j in count:
		if (flags[j] & FLAG_WAVECHILD) != 0:
			live += 1
	var ang := vel[i].angle()
	var sp := vel[i].length() * float(e["wave_speed"])
	var proto := {
		"slot": move_slot[i], "speed": sp, "life": float(e["wave_life"]), "dmg": dmg[i] * float(e["wave_dmg"]),
		"r": maxf(float(e["wave_r_min"]), radius[i] * float(e["wave_r"])), "pierce": 0, "bounce": 0,
		"homing": float(e["wave_homing"]), "tick": 0.0, "blast": 0.0, "flags": FLAG_WAVECHILD, "color": color[i],
		"look": look[i], "falloff": 0.0, "frange": 1.0,
	}
	var at := pos[i]
	var k := 0
	while k < 2 and live < int(e["wave_cap"]):
		var j := _spawn(proto, at, ang + float(e["wave_angle"]) * (-1.0 if k == 0 else 1.0))
		if j < 0:
			break
		_mark_hit(j, hit)
		k += 1
		live += 1
	# Desenho: estalo da divisão, com as duas lascas no ângulo das filhas.
	if k > 0 and _evo_fx_due(EVO_FX_SPLIT):
		Fx.spawn(get_tree(), Fx.PE_SPLIT, at - Vector2(0, LIFT), Vector2.ONE * (radius[i] * 7.0 + 40.0), 0.32, 0.0, ang)


## Lama Tóxica evoluída (bomb): explosão (parte do dano) que envenena duas vezes e deixa uma poça.
func _sludge_bomb(i: int, hit: int) -> void:
	var e: Dictionary = Balance.evo
	var sl := move_slot[i]
	if Combat.is_alive(hit):
		Combat.poison(hit, 1)
	_burst(pos[i], _evo_r[sl], dmg[i] * float(e["bomb_dmg"]), sl, hit, 1, 0.0)
	if _evo_fx_due(EVO_FX_BOMB):
		# Desenho: a bolota explode numa coroa de lodo do tamanho do estouro, com pingos que caem.
		var r := _evo_r[sl]
		Fx.spawn(get_tree(), Fx.VE_SLUDGE, pos[i] - Vector2(0, LIFT * 0.5), Vector2(r * 2.2, r * 2.0), 0.5)
		Parts.burst(get_tree(), Parts.DROP, pos[i] - Vector2(0, LIFT), 4, 150.0, -PI * 0.5, TAU, SLUDGE, 3.0, 0.6, pos[i].y + 4.0)
	var area := AreaSystem.of(get_tree())
	if area:
		area.puddle(pos[i], _moves_of[sl], float(e["puddle_r"]), float(e["puddle_dur"]), dmg[i] * float(e["puddle_dmg"]))


## Estouro de evolução em volta de `at`: fere todos menos `skip` com o perfil do golpe e soma `poison_` de veneno;
## `corrode_s` > 0 corrói (inclusive o `skip`).
func _burst(at: Vector2, r: float, power: float, sl: int, skip: int, poison_: int, corrode_s: float) -> void:
	var n := Combat.each_in_circle(at, r, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if at.distance_squared_to(Combat.pos(ref)) > rr * rr:
			continue
		if ref != skip:
			Combat.strike(ref, power, _names[sl], _slot_prof[sl])
			if poison_ > 0 and Combat.is_alive(ref):
				Combat.poison(ref, poison_)
		if corrode_s > 0.0 and Combat.is_alive(ref):
			Combat.corrode(ref, corrode_s)


## Cortador de Ar evoluído (splitBlade): a lâmina que critica solta duas metades a ±`split_angle`, com o mesmo dano, que
## não se partem de novo e não repetem em quem a mãe já cortou.
func _split_blade(i: int) -> void:
	var e: Dictionary = Balance.evo
	var ang := vel[i].angle()
	var proto := {
		"slot": move_slot[i], "speed": vel[i].length(), "life": maxf(float(e["split_min_life"]), life[i] - age[i]),
		"dmg": dmg[i], "r": radius[i], "pierce": 0, "bounce": 0, "homing": 0.0, "tick": 0.0, "blast": 0.0,
		"flags": flags[i] & ~FLAG_CRITSPLIT, "color": color[i], "look": look[i], "falloff": 0.0, "frange": 1.0,
	}
	var from := pos[i]
	for side in 2:
		var j := _spawn(proto, from, ang + float(e["split_angle"]) * (-1.0 if side == 0 else 1.0))
		if j < 0:
			return
		for h in mini(hit_n[i], HIT_SLOTS):
			_mark_hit(j, hit_ref[i * HIT_SLOTS + h])
	crit_splits += 1
	# Desenho: a lâmina estala em V no ponto do crítico.
	if _evo_fx_due(EVO_FX_CSPLIT):
		Fx.spawn(get_tree(), Fx.FL_SPLIT, from - Vector2(0, LIFT), Vector2(40, 40), 0.22, 0.0, ang)
		Parts.burst(get_tree(), Parts.SPARK, from - Vector2(0, LIFT), 3, 150.0, ang, 1.4, AIR_WISP, 2.0, 0.22)


## Corte Aéreo evoluído (flyHit crossCut): duas lâminas no mesmo inimigo em menos de `xcut_gap` s estouram num corte em
## X que fere os outros em volta.
func _cross_hit(i: int, ref: int, spot: Vector2, power: float) -> void:
	var e: Dictionary = Balance.evo
	var k := _cross_ref.find(ref)
	if k < 0 or _clock - _cross_time[k] >= float(e["xcut_gap"]):
		if k < 0:
			k = _cross_head
			_cross_head = (_cross_head + 1) % CROSS_KEEP
		_cross_ref[k] = ref
		_cross_time[k] = _clock
		return
	_cross_ref[k] = Combat.NONE
	cross_cuts += 1
	cross_spot = spot
	var r := float(e["xcut_r"]) * Combat.area_mul(_shooter())
	_burst(spot, r, power * float(e["xcut_dmg"]), move_slot[i], ref, 0, 0.0)
	# Desenho: as duas lâminas se cruzam em X e o ar estoura até o raio do corte.
	if _evo_fx_due(EVO_FX_CROSS):
		var at_ := spot - Vector2(0, LIFT)
		Fx.spawn(get_tree(), Fx.FL_XCUT, at_, Vector2.ONE * (r * 2.0 + XCUT_PAD), 0.4, 0.0, vel[i].angle())
		Fx.spawn(get_tree(), Fx.L_FLASH, at_, Vector2.ONE * r * 1.6, 0.18, Fx.LIGHT_WHITE)
		Parts.burst(get_tree(), Parts.SPARK, at_, 4, 170.0, 0.0, TAU, AIR_WISP, 2.0, 0.25)


func _bind_map() -> void:
	if _map != null and is_instance_valid(_map) and int(_map.get("shot_version")) != _grid_version:
		_map = null # os obstáculos mudaram (baú aberto, altar novo): relê a grade
	if _map == null or not is_instance_valid(_map):
		_map = get_tree().get_first_node_in_group("clearing_map")
		_grid = PackedByteArray()
		if _map == null:
			return
		_grid = _map.get("shot_grid")
		_grid_version = int(_map.get("shot_version"))
		_gcols = int(_map.get("shot_cols"))
		_grows = int(_map.get("shot_rows"))
		_gorig = _map.get("shot_origin")
	_veil = _map.call("veil")


## Mesma regra de clearing_map.shot_block, com os dados já guardados (sem chamada ao mapa).
func _blocked(at_: Vector2) -> bool:
	if _grid.is_empty():
		return false
	if _veil.z > 0.0:
		var gap := at_.distance_squared_to(Vector2(_veil.x, _veil.y))
		var open := _veil.z - 28.0
		if gap < open * open:
			return ArenaGrid.active and ArenaGrid.shot_solid_at(at_) # arena do ginásio (plano kanto K3; peça baixa: K5c)
		if gap < _veil.z * _veil.z:
			return true
	var c := int((at_.x - _gorig.x) / SHOT_CELL)
	var r := int((at_.y - _gorig.y) / SHOT_CELL)
	# Fora da grade (longe da câmera, no mapa infinito; ou posição inválida): livre, como clearing_map.shot_block.
	if at_.x < _gorig.x or at_.y < _gorig.y or c < 0 or r < 0 or c >= _gcols or r >= _grows:
		return false
	return _grid[r * _gcols + c] != 0


## Choque no cenário (combat.js:2366: popBubble ou FX.burst(x, y − LIFT, cor, 5, 80)): o fim próprio
## de cada tiro quando ele tem um; senão, 5 faíscas da cor do tiro. A semente não explode no muro.
func _block_fx(i: int) -> void:
	if _ember[i] > 0:
		_ember_burst(i)
		return
	match look[i]:
		1, 2, 3, 4, 6, 7, 9, 10, 13, 14, 15, 18, 19, 35, 36, 37, 39, 40, 41, 42, 43, 44, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 57, 58, 59, 65:
			_end_fx(i)
		LOOK_FOCUS:
			# Bola da Explosão Focal que bate no muro (não explode): estalo dourado; a filha estala em azul.
			if (flags[i] & FLAG_WAVECHILD) != 0:
				_end_fx(i)
			else:
				FightFx.star(get_tree(), pos[i], FightFx.STAR_STUN_CRIT, 50.0)
		_:
			Parts.burst(get_tree(), Parts.SPARK, pos[i] - Vector2(0, LIFT), 5, 80.0, -PI * 0.5, PI, color[i], 2.0, 0.3, pos[i].y)


## Bumerangue: vira no fim da ida (zera os acertos: pode acertar os mesmos na volta) e volta para o
## jogador. Devolve true quando chegou (some sem efeito de impacto).
func _boomerang(i: int, delta: float) -> bool:
	if (flags[i] & FLAG_BACK) == 0:
		if age[i] < boom[i]:
			return false
		# Ossomerangue (projectile.js `plant`): crava no ponto mais longe antes de voltar.
		if (flags[i] & FLAG_PLANT) != 0:
			if planted[i] < 0.0:
				_plant(i)
			planted[i] = maxf(0.0, planted[i] - delta)
			if planted[i] > 0.0:
				return false
			_uproot(i)
		flags[i] |= FLAG_BACK
		hit_n[i] = 0
		if _dart_of[move_slot[i]] == 1:
			var dr: Dictionary = Balance.dragon
			_burst(pos[i], float(dr["dart_r"]), dmg[i] * float(dr["dart_burst"]), move_slot[i], Combat.NONE, 0, 0.0)
			DragonFx.dart_burst(get_tree(), pos[i], float(dr["dart_r"]))
		if (flags[i] & FLAG_TRAIL) != 0:
			# Corte Psíquico evoluído: a lâmina acende onde vira (dali para trás fica o corte residual).
			Fx.spawn(get_tree(), Fx.PE_TURN, pos[i] - Vector2(0, LIFT), Vector2(64, 64), 0.32, 0.0, (-vel[i]).angle())
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return false
	var to := _player.global_position - pos[i]
	var d := to.length()
	if d < BOOM_ARRIVE:
		if (fight[i] & 128) != 0:
			_kiss_home(i)
		return true
	var want := to / d * float(_boom_speed(i))
	vel[i] = want + (vel[i] - want) * exp(-BOOM_TURN * delta)
	return false


## Beijo Drenante (combat-fairy.js kissHit): o beijo que acertou dá a volta para o jogador atravessando todos com 50% do dano, e a
## cura chega com ele: `drain` × (1 + 0,1 por acúmulo de Fraqueza do alvo), até ×1,6.
func _kiss_turn(i: int, ref: int) -> void:
	roll_n[i] = mini(6, Combat.weak_stacks(ref)) # o Beijo não salta: `roll_n` guarda a Fraqueza que o alvo tinha
	FairyFx.kiss_mark(get_tree(), pos[i]) # só o desenho (T6)
	flags[i] |= FLAG_BOOM | FLAG_BACK
	homing[i] = 0.0
	target[i] = Combat.NONE
	pierce[i] = BOOM_PIERCE
	dmg[i] *= 0.5
	life[i] = age[i] + 3.0
	boom[i] = 0.0


func _slot_of_id(id: String) -> int:
	return _slot_of.get(id, -1)


## P1 Vento de Fada + Brilho Deslumbrante: as pétalas dentro do raio do clarão ficam brilhantes (+dano e +perfuração).
func brighten_petals(center: Vector2, r: float, mul: float, extra_pierce: int) -> int:
	var sl: int = _slot_of.get("fairy-wind", -1)
	if sl < 0:
		return 0
	var n := 0
	var r2 := r * r
	for j in count:
		if move_slot[j] == sl and pos[j].distance_squared_to(center) <= r2:
			dmg[j] *= mul
			pierce[j] += extra_pierce
			color[j].a = PETAL_LIT_A # só o desenho (T6): a pétala acesa brilha
			n += 1
	return n


## Acúmulos do potenciador `id` de quem atira (0 sem ele).
func _owner_stacks(id: StringName) -> int:
	var p := _shooter()
	var b: Variant = p.get("buffs") if p != null else null
	return int(b.call("stacks_of", id)) if b != null else 0


## Cura do beijo: `drain` × (1 + 0,1 por acúmulo de Fraqueza do alvo, até ×1,6) e, P2 Beijo + Luar, × (1 + 0,1 por acúmulo do Luar, até +40%).
func kiss_heal(sl: int, weak_stacks: int) -> float:
	var fb: Dictionary = Balance.fairy
	var moon := minf(float(fb["moon_kiss_max"]), float(_owner_stacks(&"moonlight")))
	return float(_moves_of[sl].get("drain", 1.0)) * minf(1.6, 1.0 + 0.1 * float(weak_stacks)) * (1.0 + float(fb["moon_kiss_k"]) * moon)


func _kiss_home(i: int) -> void:
	var stacks := int(roll_n[i])
	var sl := move_slot[i]
	var heal := kiss_heal(sl, stacks)
	# Beijo Drenante evoluído (`relaunch`): com a vida cheia o beijo não se gasta; sai de novo contra outro inimigo (até `relaunch`
	# vezes) e a cura que sobraria vira dano (combat-fairy.js kissHome). `weave_t` guarda quantas vezes já saiu.
	var p := _shooter()
	var again := int(_moves_of[sl].get("relaunch", 0))
	if again > 0 and p != null and int(weave_t[i]) < again and float(p.get("hp")) >= float(p.get("max_hp")) - 0.01:
		var from: Vector2 = (p as Node2D).global_position
		var tg := Combat.nearest_ref(from, KISS_REACH)
		if tg != Combat.NONE:
			var proto := _proto(_moves_of[sl], dmg[i] * 2.0 + heal, color[i])
			var j := _spawn(proto, from, (Combat.pos(tg) - from).angle())
			if j >= 0:
				target[j] = tg
				weave_t[j] = float(int(weave_t[i]) + 1)
				FairyFx.relaunch(get_tree(), from, Combat.pos(tg)) # só o desenho (T6)
				return
	_heal_player(heal)
	# Só o desenho (T6): a cura chega com o beijo; maior com mais cura, e a lua do par com o Luar (P2).
	if p != null:
		var base_heal := maxf(float(_moves_of[sl].get("drain", 1.0)), 0.01)
		FairyFx.heal(get_tree(), (p as Node2D).global_position, clampf((heal / base_heal - 1.0) / 1.2, 0.0, 1.0), _owner_stacks(&"moonlight") > 0)


func _boom_speed(i: int) -> float:
	return _speed_of[move_slot[i]] * BOOM_BACK_SPEED


## projectile.js: sem alvo vivo, procura o mais perto a cada 0,1 s; com alvo, vira para ele
## mantendo a velocidade (damp com taxa `homing`).
func _home(i: int, delta: float) -> void:
	if not Combat.is_alive(target[i]):
		target[i] = Combat.NONE
		seek_t[i] -= delta
		if seek_t[i] <= 0.0:
			seek_t[i] = SEEK_EVERY
			target[i] = Combat.nearest_ref(pos[i], SEEK_RANGE)
	if target[i] == Combat.NONE:
		return
	var to := Combat.pos(target[i]) - pos[i]
	var d := to.length()
	if d < 0.001:
		return
	var sp := vel[i].length()
	var want := to / d * sp
	var k := exp(-homing[i] * delta)
	vel[i] = want + (vel[i] - want) * k


## Colisão varrida do último passo (combat.js): segmento de prev a pos contra o corpo do alvo.
func _collide(i: int) -> bool:
	var a := prev[i]
	var b := pos[i]
	var mid := (a + b) * 0.5
	var half := a.distance_to(b) * 0.5
	var n := Combat.each_in_circle(mid, half + radius[i], _foes)
	for k in n:
		var ref := _foes[k]
		var reach := radius[i] + Combat.radius(ref)
		if _seg_dist2(a, b, Combat.pos(ref)) > reach * reach:
			continue
		if not _mark_hit(i, ref):
			continue
		var power := dmg[i]
		if falloff[i] > 0.0:
			power *= 1.0 - falloff[i] * minf(1.0, pos[i].distance_to(origin[i]) / frange[i])
		var sl := move_slot[i]
		# Brasa: cresce com a distância voada, até ×(1 + grow) a 320 px (ember_shot do port; drawEmber do web).
		if _ember[i] > 0:
			power *= 1.0 + _grow_of[sl] * minf(1.0, pos[i].distance_to(origin[i]) / EMBER_GROW_DIST)
		# Rolamento: o matacão ganha `roll` de dano por inimigo já atingido, até `roll_cap` vezes o dano de saída.
		if _roll_of[sl] > 0.0:
			power *= minf(float(Balance.rock["roll_cap"]), 1.0 + _roll_of[sl] * float(roll_n[i]) + roll_extra[i])
			roll_n[i] = mini(255, roll_n[i] + 1)
		# Venenochoque: ×venom contra quem já estava envenenado (lido antes do veneno deste tiro).
		var was_poisoned := (_venom[sl] > 0.0 or (flags[i] & FLAG_THRU) != 0) and Combat.poison_stacks(ref) > 0
		if was_poisoned and _venom[sl] > 0.0:
			power *= _venom[sl]
		if _steel_of[sl] == 2:
			pass # Bomba Ímã: o dano é o estouro (_impact), não o voo
		elif (flags[i] & FLAG_BACK) != 0 and _slot_back_prof[sl] >= 0:
			# Corte Psíquico na volta: ×backMul, Colheita reapBack e não põe confusão (T3).
			Combat.strike(ref, power * _back_mul[sl], _names[sl], _slot_back_prof[sl])
		else:
			var fell := Combat.pos(ref)
			# Esfera de Aura evoluída: contra quem já tem `seekCrit` de Vulnerável o acerto é sempre crítico.
			var seek := int(_moves_of[sl].get("seekCrit", 0))
			var sure := (fight[i] & 1) != 0 and seek > 0 and Combat.vuln_stacks(ref) >= seek
			# Só o desenho: a Onda Quebradora mostra a quebra do Vulnerável e o crítico em atordoado, lidos antes do golpe.
			if look[i] == LOOK_BRICK_WAVE:
				_brick_snap(ref, fell)
			var crit := Combat.strike(ref, power, _names[sl], _slot_prof[sl], sure)
			if _ember[i] > 0:
				_ember_hit(i, ref, power)
			if sure:
				FightFx.star(get_tree(), fell, FightFx.STAR_AURA_CRIT, 48.0)
			Combat.push_hit(ref, vel[i], _slot_prof[sl])
			if _stick_of[sl] > 0 and Combat.is_alive(ref):
				_stick(i, ref, sl, power)
			if (_ghost_of[sl] & 2) != 0 and Combat.is_alive(ref):
				# Sombra Furtiva evoluída: a chama fantasma bate de novo (60%) em quem a sombra acerta.
				GhostFx.hit(get_tree(), fell, GhostFx.HIT_FLAME, 0.45) # só o desenho (golpes-fantasma, T6)
				Combat.strike(ref, power * 0.6, _names[sl], _slot_prof[sl])
			if look[i] == LOOK_GHOST_SHACKLE and Combat.is_alive(ref):
				GhostFx.bind(get_tree(), fell, float(_moves_of[sl].get("slowDur", 2.0))) # só o desenho (golpes-fantasma, T6): a algema
			if (_ghost_of[sl] & 4) != 0:
				_bone_cone(i, ref, power)
			if (_ghost_of[sl] & 8) != 0:
				_shackle_link(i, ref, power)
			if _ice_of[sl] > 0 and Combat.is_alive(ref) and Combat.cold_stacks(ref) >= _ice_of[sl]:
				_shard_cone(i, ref, power)
			if crit and look[i] == LOOK_ICE_PUFF:
				IceFx.hit(get_tree(), fell, IceFx.HIT_BLOOM, 0.4) # só o desenho (golpes-gelo, T6): a flor de geada do crítico
			if crit and (flags[i] & FLAG_CRITSPLIT) != 0:
				_split_blade(i)
			if (flags[i] & FLAG_CROSS) != 0:
				_cross_hit(i, ref, fell, power)
			if (flags[i] & FLAG_CARRY) != 0 and not Combat.is_alive(ref):
				# A busca reaproveita o buffer dos alvos: este acerto encerra a varredura do passo.
				_carry(i, fell)
				if (flags[i] & FLAG_CARRY) == 0 and pierce[i] > 0:
					pierce[i] -= 1
					return false
		if (flags[i] & FLAG_TRI) != 0:
			_tri_hit(ref, (flags[i] >> TRI_SHIFT) & 3)
			_tri_fx(i, (flags[i] >> TRI_SHIFT) & 3)
			if (flags[i] & FLAG_TRI_SPLIT) != 0:
				_tri_split(i, ref)
		if (fight[i] & 128) != 0 and (flags[i] & FLAG_BACK) == 0:
			_kiss_turn(i, ref)
		if _charm_of[sl] == 1:
			_charm_hit(i, ref)
		if (flags[i] & FLAG_MIST) != 0:
			# Bola de Névoa: a névoa cai no primeiro acerto (combat-psychic.js mistDrop).
			flags[i] &= ~FLAG_MIST
			var area := AreaSystem.of(get_tree())
			if area:
				area.call("mist", pos[i], dmg[i], _moves_of[sl])
		# Bolha Saltitante evoluída: cura parte do dano do tiro.
		if (flags[i] & FLAG_LEECH) != 0:
			_heal_player(power * _leech[sl])
			# Desenho: motas de vida que voam do alvo ao jogador, uma leva a cada LEECH_FX_GAP s no máximo.
			if _clock - _leech_fx_t >= LEECH_FX_GAP:
				_leech_fx_t = _clock
				Parts.burst(get_tree(), Parts.MOTE, pos[i] - Vector2(0, LIFT), 2, 70.0, -PI * 0.5, PI, LIFE, 2.0, 2.5)
		# Corte Aéreo: às vezes o inimigo retrocede e perde o golpe que preparava (chefe não).
		if _flinch[sl] > 0.0 and Combat.is_alive(ref) and Rng.combat.randf() < _flinch[sl]:
			Combat.cancel_foe(ref)
			# Desenho: tranco de vento que empurra o golpe para fora do inimigo.
			if _evo_fx_due(EVO_FX_FLINCH):
				Fx.spawn(get_tree(), Fx.FL_PUFF, Combat.pos(ref) - Vector2(0, LIFT), AIR_WISP_FX * 1.4, 0.3, 1.0, vel[i].angle())
		# Tornado de Folhas evoluído: desequilibra e cancela o golpe preparado.
		if (flags[i] & FLAG_UNBALANCE) != 0 and Combat.is_alive(ref):
			Combat.cancel_foe(ref)
		if (flags[i] & FLAG_SPLAT) != 0:
			_splat(i, ref)
		if (flags[i] & FLAG_BOMB) != 0:
			_sludge_bomb(i, ref)
		if _venom[sl] > 0.0:
			_venom_fx(i, was_poisoned)
		if (flags[i] & FLAG_VBURST) != 0 and was_poisoned:
			_burst(pos[i], _evo_r[sl], dmg[i] * float(Balance.evo["venom_dmg"]), sl, ref, 1, 0.0)
			if _evo_fx_due(EVO_FX_VENOM):
				Fx.spawn(get_tree(), Fx.VE_VENOM, pos[i] - Vector2(0, LIFT), Vector2.ONE * _evo_r[sl] * 2.2, 0.45)
		if (flags[i] & FLAG_WAVESPLIT) != 0 and Combat.is_alive(ref) and Combat.conf_stacks(ref) >= int(Balance.evo["wave_min_conf"]):
			_split_wave(i, ref)
		if (fight[i] & 1) != 0:
			_aura_split(i, ref)
		if (fight[i] & 4) != 0:
			_rock_splinters(i, ref)
		if _leap_of[sl] > 0 and roll_n[i] < _leap_of[sl] + _muda_leaps() and _leap(i, ref):
			return false
		if bounce[i] > 0 and _rebound(i, ref):
			if (fight[i] & 8) != 0:
				# Gema do Poder evoluída: cada ricochete deixa um estilhaço a mais no alvo que a gema acabou de deixar.
				Combat.shatter_apply(ref, int(Balance.rock["gem_shard_extra"]) * maxi(1, int(_moves_of[sl].get("gemShard", 1))))
			_end_fx(i)
			return false
		# Ferrão Venenoso evoluído: quem já estava envenenado não gasta perfuração.
		if (flags[i] & FLAG_THRU) != 0 and was_poisoned:
			if _evo_fx_due(EVO_FX_THRU):
				# Desenho: o ferrão fura o envenenado e segue, sem gastar perfuração.
				Fx.spawn(get_tree(), Fx.VE_THRU, Combat.pos(ref) - Vector2(0, LIFT), Vector2(36, 28), 0.26, 0.0, vel[i].angle())
			continue
		if pierce[i] > 0:
			pierce[i] -= 1
			if look[i] == 15 or look[i] == LOOK_NEEDLE or look[i] == LOOK_XCHOP or look[i] >= LOOK_STONE:
				_end_fx(i) # Psicocorte (T3), agulha (Inseto, T4), Corte Cruzado (Lutador, T5) e Pedra (T5) atravessam: estalo em cada corte
			continue
		if (fight[i] & 8) != 0:
			_gem_ring(i, ref)
		_impact(i, ref)
		return true
	return false


## Já acertou este alvo? Com `tick`, libera de novo depois do intervalo (Tornado de Folhas).
func _mark_hit(i: int, ref: int) -> bool:
	var base := i * HIT_SLOTS
	var used := mini(hit_n[i], HIT_SLOTS)
	for s in used:
		if hit_ref[base + s] == ref:
			if tick[i] > 0.0 and _clock - hit_time[base + s] >= tick[i]:
				hit_time[base + s] = _clock
				return true
			return false
	var slot := hit_n[i] % HIT_SLOTS
	hit_ref[base + slot] = ref
	hit_time[base + slot] = _clock
	hit_n[i] += 1
	return true


## combat.js rebound: o mais perto a até 220 px que ainda não levou este tiro.
func _rebound(i: int, from_ref: int) -> bool:
	var from := Combat.pos(from_ref)
	var n := Combat.each_in_circle(from, BOUNCE_RANGE, _foes)
	var best := Combat.NONE
	var best_d := INF
	var acid := _acid[move_slot[i]] == 1
	var few := _steel_of[move_slot[i]] == 1
	for k in n:
		var ref := _foes[k]
		if _already_hit(i, ref):
			continue
		var d := from.distance_squared_to(Combat.pos(ref))
		if d > BOUNCE_RANGE * BOUNCE_RANGE:
			continue
		# Spray Ácido (acidPick): envenenado e ainda não corroído primeiro; depois o mais perto.
		if acid and not (Combat.poison_stacks(ref) > 0 and not Combat.is_corroded(ref)):
			d += ACID_LATER
		# Tiro Espelhado (seekFew): quem tem menos Ímã primeiro; empate, o mais perto (a distância² cabe abaixo de 1e6).
		if few:
			d += float(Combat.magnet_stacks(ref)) * 1.0e6
		if d < best_d:
			best_d = d
			best = ref
	if best == Combat.NONE:
		return false
	bounce[i] -= 1
	var sp := vel[i].length()
	if sp <= 0.0:
		sp = 300.0
	vel[i] = (Combat.pos(best) - from).normalized() * sp
	pos[i] = from
	prev[i] = from
	target[i] = best
	age[i] = maxf(0.0, age[i] - BOUNCE_REWIND)
	return true


## Lama Tóxica (splat): `splat` gotas saem em leque para trás do alvo, com `splatK` do dano e o
## veneno do golpe; não acertam o alvo de novo e não respingam.
func _splat(i: int, ref: int) -> void:
	var sl := move_slot[i]
	var n := maxi(1, _splat_n[sl])
	var ang := vel[i].angle()
	for k in n:
		if count >= CAP:
			return
		var a := ang + (0.0 if n == 1 else (float(k) / float(n - 1) - 0.5) * SPLAT_FAN) + Rng.combat.randf_range(-SPLAT_JIT, SPLAT_JIT)
		var j := count
		count += 1
		pos[j] = pos[i]
		prev[j] = pos[i]
		vel[j] = Vector2.from_angle(a) * SPLAT_SPEED
		age[j] = 0.0
		life[j] = SPLAT_LIFE
		dmg[j] = dmg[i] * _splat_k[sl]
		radius[j] = maxf(SPLAT_R_MIN, radius[i] * SPLAT_R_MUL)
		homing[j] = 0.0
		seek_t[j] = 0.0
		spin_t[j] = 0.0
		boom[j] = 0.0
		planted[j] = -1.0
		weave_t[j] = 0.0
		curl[j] = 0.0
		tick[j] = 0.0
		blast[j] = 0.0
		falloff[j] = 0.0
		frange[j] = 1.0
		origin[j] = pos[i]
		pierce[j] = 0
		bounce[j] = 0
		flags[j] = FLAG_ALLY if Combat.by_ally else 0
		target[j] = Combat.NONE
		move_slot[j] = sl
		kit[j] = Combat.ally_kit
		look[j] = look[i]
		color[j] = color[i]
		hit_n[j] = 0
		_ember[j] = 0
		_rig[j] = -1
		_mark_hit(j, ref)
	_poison_splash(i, ang, n)


## Lama Tóxica (T4): a bolota se esborracha em bolotas que voam em leque e respingam no chão.
func _poison_splash(i: int, ang: float, n: int) -> void:
	var at_ := pos[i] - Vector2(0, LIFT)
	Fx.spawn(get_tree(), Fx.V_SPLAT, at_, Vector2(56, 56), 0.4, 0.0, ang)
	Parts.burst(get_tree(), Parts.DROP, at_, mini(n, 3), 110.0, ang, 1.2, SLUDGE, 2.0, 0.5, pos[i].y)


## Spray Ácido evoluído: gotas que caem do alto em todo o raio e, no chão, respingos que chiam.
func _acid_rain_fx(at_: Vector2, r: float) -> void:
	var ground := Vector2(r * 2.0, r * 1.2)
	var air := Vector2(ground.x, ground.y + RAIN_TOP)
	Fx.spawn(get_tree(), Fx.VE_RAIN, at_ - Vector2(0, RAIN_TOP * 0.5), air, 0.6, ground.y / air.y)
	Fx.spawn(get_tree(), Fx.VE_ACID, at_, ground, 0.9, 0.0, 0.0, null, 0.0, 0.12)


## Desenho de evolução do tipo `k` liberado agora? (no máximo um a cada EVO_FX_GAP s)
func _evo_fx_due(k: int) -> bool:
	if _clock - _evo_fx_t[k] < EVO_FX_GAP:
		return false
	_evo_fx_t[k] = _clock
	return true


## Venenochoque (T4): estouro de bolhas; contra quem já estava envenenado, maior e com ácido.
func _venom_fx(i: int, was_poisoned: bool) -> void:
	var sz := 60.0 if was_poisoned else 36.0
	Fx.spawn(get_tree(), Fx.V_BURST, pos[i] - Vector2(0, LIFT), Vector2(sz, sz), 0.35, 1.0 if was_poisoned else 0.0)


func _already_hit(i: int, ref: int) -> bool:
	var base := i * HIT_SLOTS
	for s in mini(hit_n[i], HIT_SLOTS):
		if hit_ref[base + s] == ref:
			return true
	return false


## Bomba de Lama (combat-ground.js mudBomb): estoura em volta (com alvo direto, os outros levam 75%), deixa a poça e,
## evoluída, solta grumos que não estouram.
func _mud_bomb(i: int, hit: int) -> void:
	var b: Dictionary = Balance.ground
	var sl := move_slot[i]
	var at := pos[i]
	var r := _bomb_r[sl]
	flags[i] &= ~FLAG_MUDBOMB
	var power := dmg[i] * (float(b["bomb_hit_mul"]) if hit != Combat.NONE else 1.0)
	var n := Combat.each_in_circle(at, r, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		var rr := r + Combat.radius(ref)
		if ref != hit and at.distance_squared_to(Combat.pos(ref)) <= rr * rr:
			Combat.strike(ref, power, _names[sl], _slot_prof[sl])
	Combat.terrain.add(at, r * _pool_k[sl], _pool[sl], 1, float(b["bomb_pool_slow"]), dmg[i] * float(b["bomb_pool_dmg"]), _slot_prof[sl], _names[sl])
	_mud_bomb_fx(at, r, _lumps[sl] > 0)
	var lumps := _lumps[sl]
	for k in lumps:
		var jitter := float(b["lump_jitter"])
		var a := float(k) / float(lumps) * TAU + Rng.combat.randf_range(-jitter, jitter)
		_child(i, at, a, "lump")


## Ossomerangue crava: para no lugar e o chão em volta prende.
func _plant(i: int) -> void:
	var b: Dictionary = Balance.ground
	var sl := move_slot[i]
	planted[i] = _plant_s[sl]
	plant_aim[i] = vel[i].angle()
	vel[i] = Vector2.ZERO
	_plant_fx(pos[i], plant_aim[i])
	Combat.terrain.add(pos[i], float(b["bone_r"]), _plant_s[sl], 1, 0.0, dmg[i] * float(b["bone_dmg"]), _slot_prof[sl], _names[sl],
		Combat.GroundTerrain.ROCK, float(b["bone_first"]))


## Ossomerangue evoluído: ao ser arrancado, solta lascas em leque no rumo da ida.
func _uproot(i: int) -> void:
	var n := _chips[move_slot[i]]
	_uproot_fx(pos[i], plant_aim[i], n > 0)
	var fan := float(Balance.ground["chip_fan"])
	for k in n:
		var a := plant_aim[i] + (0.0 if n == 1 else (float(k) / float(n - 1) - 0.5) * fan)
		_child(i, pos[i], a, "chip")


## Pedaço solto por um tiro de Terra (grumo ou lasca): parte do dano, golpe igual, sem as marcas da mãe.
## `part` é o prefixo dos números em balance.json "ground".
func _child(i: int, from: Vector2, aim: float, part: String) -> void:
	var b: Dictionary = Balance.ground
	var proto := {
		"slot": move_slot[i], "speed": float(b[part + "_speed"]), "life": float(b[part + "_life"]), "dmg": dmg[i] * float(b[part + "_dmg"]),
		"r": float(b[part + "_r"]), "pierce": 0, "bounce": 0, "homing": 0.0, "tick": 0.0, "blast": 0.0, "flags": 0,
		"color": color[i], "look": LOOK_CHIP if part == "chip" else LOOK_LUMP, "falloff": 0.0, "frange": 1.0,
	}
	_spawn(proto, from, aim)


## Fim por impacto (combat-grass.js impactEnd): Bomba de Sementes explode; o resto só some.
func _impact(i: int, hit: int) -> void:
	_end_fx(i)
	if _ember[i] > 0:
		_ember_burst(i)
	if _steel_of[move_slot[i]] == 2:
		_magnet_boom(i)
	elif _steel_of[move_slot[i]] == 1 and float(_moves_of[move_slot[i]].get("shard", 0.0)) > 0.0:
		# Tiro Espelhado evoluído: no último salto o clarão estoura em estilhaços (50%) que imantam os que estão em volta.
		_burst(pos[i], float(_moves_of[move_slot[i]]["shard"]), dmg[i] * 0.5, move_slot[i], hit, 0, 0.0)
		SteelFx.shards(get_tree(), pos[i], float(_moves_of[move_slot[i]]["shard"])) # só o desenho (golpes-aco, T6)
	if (flags[i] & FLAG_BLAST) != 0:
		_seed_blast(i, hit)
	if (flags[i] & FLAG_MUDBOMB) != 0:
		_mud_bomb(i, hit)
	# Spray Ácido evoluído: o último rebote estoura numa chuva ácida que corrói todos em volta.
	if (flags[i] & FLAG_ACIDRAIN) != 0:
		var sl := move_slot[i]
		_burst(pos[i], _evo_r[sl], dmg[i] * float(Balance.evo["acid_dmg"]), sl, hit, 0, _corrode_of[sl])
		if _evo_fx_due(EVO_FX_RAIN):
			_acid_rain_fx(pos[i], _evo_r[sl])


## Bola Sombria evoluída (combat.js edgeBlast): no fim do alcance, 3 explosões pequenas (raio 34, 55% do dano, a 14–30 px uma da outra, 0,13 s entre elas).
func _edge_blast(i: int) -> void:
	var sl := move_slot[i]
	var area := AreaSystem.of(get_tree())
	if area == null:
		return
	var r := 34.0 * Combat.area_of(_shooter(), _moves_of[sl])
	for k in 3:
		var off := Vector2.ZERO
		if k > 0:
			off = Vector2.from_angle(Rng.combat.randf() * TAU) * Rng.combat.randf_range(14.0, 30.0)
			off.y *= 0.7
		area.call("blast_later", _moves_of[sl], pos[i] + off, r * (0.85 if k > 0 else 1.0), dmg[i] * 0.55, float(k) * 0.13)


## Laço Espiritual evoluído (`link`): a corrente liga o alvo ao vizinho mais perto (até `link` px), que fica preso igual e leva 50%.
func _shackle_link(i: int, hit: int, power: float) -> void:
	var sl := move_slot[i]
	var reach_ := float(_moves_of[sl].get("link", 110.0))
	var from := Combat.pos(hit)
	var n := Combat.each_in_circle(from, reach_, _burst_foes)
	var best := Combat.NONE
	var best_d := INF
	for k in n:
		var ref := _burst_foes[k]
		if ref == hit:
			continue
		var d2 := from.distance_squared_to(Combat.pos(ref))
		if d2 < best_d and d2 <= reach_ * reach_:
			best_d = d2
			best = ref
	if best == Combat.NONE:
		return
	var m: Dictionary = _moves_of[sl]
	GhostFx.shackle_link(get_tree(), from, Combat.pos(best)) # só o desenho (golpes-fantasma, T6): a corrente liga os dois
	GhostFx.bind(get_tree(), Combat.pos(best), float(m.get("slowDur", 2.0)))
	Combat.slow(best, minf(Balance.slow_hit_cap, float(m.get("slow", 0.6))), float(m.get("slowDur", 2.0)))
	Combat.strike(best, power * 0.5, _names[sl], _slot_prof[sl])


## Carambano (Estilhaço de Gelo evoluído): quem tem Frio suficiente parte o estilhaço em cone curto atrás do alvo, com `crack_dmg` do dano (cada um leva +1 de Frio do golpe).
func _shard_cone(i: int, hit: int, power: float) -> void:
	var sl := move_slot[i]
	var e: Dictionary = Balance.ice
	var from := Combat.pos(hit)
	var ang := vel[i].angle()
	IceFx.shard_cone(get_tree(), from, ang) # só o desenho (golpes-gelo, T6): as lascas do Carambano
	var reach := float(e["crack_reach"])
	var n := Combat.each_in_circle(from, reach + 14.0, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		if ref == hit:
			continue
		var to := Combat.pos(ref) - from
		var d := to.length()
		var rr := Combat.radius(ref)
		if d < 4.0 or d > reach + rr:
			continue
		if absf(angle_difference(ang, to.angle())) > float(e["crack_angle"]) + atan2(rr, d):
			continue
		Combat.strike(ref, power * float(e["crack_dmg"]), _names[sl], _slot_prof[sl])


## Osso Sombrio evoluído (combat.js splinterHit): os de trás do alvo, num cone de ±0,6 rad até 125 px, levam 60% do dano.
func _bone_cone(i: int, hit: int, power: float) -> void:
	var sl := move_slot[i]
	var from := Combat.pos(hit)
	var ang := vel[i].angle()
	GhostFx.bone_cone(get_tree(), from, ang) # só o desenho (golpes-fantasma, T6): as lascas em cone
	var n := Combat.each_in_circle(from, 139.0, _burst_foes)
	for k in n:
		var ref := _burst_foes[k]
		if ref == hit:
			continue
		var to := Combat.pos(ref) - from
		var d := to.length()
		var rr := Combat.radius(ref)
		if d < 4.0 or d > 125.0 + rr:
			continue
		if absf(angle_difference(ang, to.angle())) > 0.6 + atan2(rr, d):
			continue
		Combat.strike(ref, power * 0.6, _names[sl], _slot_prof[sl])
		# Par Osso Sombrio + Rancor: com o Rancor equipado, os estilhaços deixam Maldição em quem acertam.
		if Combat.owns("grudge"):
			Combat.hexc_apply(ref, float(Balance.ghost["pair_bone_grudge_secs"]), power * 0.6, _slot_prof[sl])


## Bomba Ímã (combat-steel.js boomNow): puxa até 40 px quem já tem Ímã (`pull` px em volta, chefes 25%) e estoura com o dano do golpe;
## o `magnet` da evolução marca quem está dentro.
func _magnet_boom(i: int) -> void:
	var sl := move_slot[i]
	if float(_moves_of[sl].get("stick", 0.0)) > 0.0:
		# Evoluída: a bomba gruda `stick` s puxando os marcados e só então estoura (a área cuida do tempo).
		var area := AreaSystem.of(get_tree())
		if area:
			area.call("stick_bomb", _moves_of[sl], pos[i], dmg[i], _bomb_r[sl])
		return
	Combat.magnet_pull(pos[i], float(_moves_of[sl].get("pull", 64.0)), 40.0)
	_burst(pos[i], _bomb_r[sl], dmg[i], sl, Combat.NONE, 0, 0.0)
	SteelFx.bomb_boom(get_tree(), pos[i], _bomb_r[sl], false) # só o desenho (golpes-aco, T6)


## Fim por tempo (projectile.js: onExpire): a semente que não acertou explode inteira.
func _expire(i: int) -> void:
	if (_ghost_of[move_slot[i]] & 1) != 0:
		_edge_blast(i)
	if _curtain_of[move_slot[i]] > 0.0:
		var area := AreaSystem.of(get_tree())
		if area:
			area.call("ember", _moves_of[move_slot[i]], pos[i], dmg[i])
	if (fight[i] & 16) != 0:
		_roll_burst(i)
	# Bolha que acaba estoura (projectile.js: p.pop → bubblePop); o redemoinho solto se desfaz; os outros somem sem efeito.
	if look[i] == 2 or look[i] == LOOK_FLING or look[i] == LOOK_ICE_SNOW:
		_end_fx(i) # o floco da Nevasca que chega ao fim se desfaz em pó (golpes-gelo, T6; teto por tique)
	if (flags[i] & FLAG_BLAST) != 0:
		_seed_blast(i, Combat.NONE)
	if (flags[i] & FLAG_MUDBOMB) != 0:
		_mud_bomb(i, Combat.NONE)
	# Estilhaço da Sacudida que chega ao fim do voo: o chão racha ali.
	if (flags[i] & FLAG_ROCKPOOL) != 0:
		var g: Dictionary = Balance.ground
		var move_ := move_slot[i]
		Combat.terrain.add(pos[i], float(g["shard_pool_r"]), float(g["shard_pool_life"]), 1, 0.0,
			dmg[i] * float(g["shard_pool_dmg"]) / float(g["shard_dmg"]), _slot_prof[move_], _names[move_], Combat.GroundTerrain.ROCK)
	_earth_expire_fx(i)
	if look[i] == LOOK_BOULDER or (look[i] == LOOK_STONE and radius[i] > SPLINTER_MAX_R):
		# Pedra (T5): o matacão e a pedra que chegam ao fim do voo caem e se desfazem.
		RockFx.impact(get_tree(), pos[i], radius[i], 0.2)
	# Tiro de Lama evoluído: a gota que não acertou ninguém vira poça.
	if (flags[i] & FLAG_MUDMISS) != 0 and _mud_miss[move_slot[i]] > 0.0:
		var b: Dictionary = Balance.ground
		var sl := move_slot[i]
		Combat.terrain.add(pos[i], float(b["mud_pool_r"]), _mud_miss[sl], 1, 0.0, dmg[i] * float(b["mud_pool_dmg"]), _slot_prof[sl], _names[sl])


## Respingo da gota e da estrela; estouro da bolha (FireFx, camadas de água); folhas, clarão da
## Bola de Energia (FireFx, camadas de planta). O pólen da Bomba de Sementes sai na explosão.
func _end_fx(i: int) -> void:
	match look[i]:
		LOOK_AURA:
			FightFx.star(get_tree(), pos[i], FightFx.STAR_AURA_POP, 34.0 if (flags[i] & FLAG_WAVECHILD) == 0 else 26.0)
		LOOK_FOCUS when (flags[i] & FLAG_WAVECHILD) != 0:
			FightFx.star(get_tree(), pos[i], FightFx.STAR_AURA_POP, 26.0)
		LOOK_XCHOP:
			FightFx.star(get_tree(), pos[i], FightFx.STAR_HIT, 30.0)
		LOOK_BRICK_WAVE, LOOK_SHARD:
			FightFx.star(get_tree(), pos[i], FightFx.STAR_ROCK, 30.0)
		LOOK_STONE:
			if radius[i] <= SPLINTER_MAX_R:
				RockFx.chip(get_tree(), pos[i], RockFx.CHIP_ROCK)
			else:
				RockFx.impact(get_tree(), pos[i], radius[i], 0.5)
		LOOK_PEBBLE:
			RockFx.chip(get_tree(), pos[i], RockFx.CHIP_PEBBLE)
		LOOK_BOULDER:
			RockFx.chip(get_tree(), pos[i], RockFx.CHIP_ROCK)
		LOOK_GEM:
			RockFx.chip(get_tree(), pos[i], RockFx.CHIP_GEM)
		LOOK_DIAMOND:
			RockFx.chip(get_tree(), pos[i], RockFx.CHIP_DIAMOND)
		4:
			# Folha Navalha: a folha cortada cai rodopiando (T3 de visual-agua-planta-fogo).
			Parts.burst(get_tree(), Parts.LEAF, pos[i] - Vector2(0, LIFT), 2, 50.0, -PI * 0.5, 2.4, LEAF, 6.0, 0.9)
		6:
			# Semente Metralhadora: dois farelos (acerta muito; fica pouco).
			Parts.burst(get_tree(), Parts.DEBRIS, pos[i] - Vector2(0, LIFT), 2, 80.0, -PI * 0.5, 2.4, CLOD, 2.0, 0.4, pos[i].y)
		7:
			# Bola de Energia: estouro, luz verde e motas.
			Fx.spawn(get_tree(), Fx.G_ENERGY, pos[i] - Vector2(0, LIFT), Vector2(56, 56), 0.42)
			Fx.spawn(get_tree(), Fx.L_FLASH, pos[i] - Vector2(0, LIFT), Vector2(64, 64), 0.25, Fx.LIGHT_LIFE)
			Parts.burst(get_tree(), Parts.EMBER, pos[i] - Vector2(0, LIFT), 5, 80.0, 0.0, TAU, LIFE, 2.0, 0.5)
		9, 10:
			# Clarão, luz no chão e faíscas que quicam (T3b); a Bola Elétrica é maior.
			var big := look[i] == 10
			var at_ := pos[i] - Vector2(0, LIFT)
			Fx.spawn(get_tree(), Fx.E_SPARK, at_, Vector2(52, 52) if big else Vector2(36, 36), 0.28 if big else 0.22)
			Fx.spawn(get_tree(), Fx.L_FLASH, at_, Vector2(72, 72) if big else Vector2(48, 48), 0.2, Fx.LIGHT_ELECTRIC)
			Fx.spawn(get_tree(), Fx.L_GROUND, pos[i], Vector2(56, 24), 0.3, Fx.LIGHT_ELECTRIC)
			Parts.burst(get_tree(), Parts.SPARK, at_, 12 if big else 7, 160.0, -PI * 0.5, 3.0, SPARK_HOT, 2.0, 0.4, pos[i].y)
		1, 3:
			_water_hit(pos[i] - Vector2(0, LIFT), pos[i], 1.0)
		LOOK_STAR:
			# Rapidez: a estrela se desfaz em faíscas douradas.
			Parts.burst(get_tree(), Parts.SPARK, pos[i] - Vector2(0, LIFT), 3, 100.0, -PI * 0.5, TAU, STAR_GOLD, 2.0, 0.3)
		LOOK_FIST, LOOK_FIST_COUNTER:
			# Desquite: estrela de impacto do soco; o contragolpe arde em vermelho.
			var hard := look[i] == LOOK_FIST_COUNTER
			var at_ := pos[i] - Vector2(0, LIFT)
			Fx.spawn(get_tree(), Fx.NE_POP, at_, Vector2.ONE * (56.0 if hard else 44.0), 0.26, 2.0 if hard else 1.0)
			Fx.spawn(get_tree(), Fx.L_FLASH, at_, Vector2.ONE * (60.0 if hard else 40.0), 0.16, Fx.LIGHT_HYPER if hard else Fx.LIGHT_WARM)
		LOOK_BREATH:
			# Sopro do Dragão: a baforada se desfaz num fumo violeta e duas chispas.
			DragonFx.hit(get_tree(), pos[i], DragonFx.HIT_PUFF)
			Parts.burst(get_tree(), Parts.EMBER, pos[i] - Vector2(0, LIFT), 2, 60.0, -PI * 0.5, 2.4, DRAGON_EMBER, 2.0, 0.35)
		LOOK_PULSE:
			DragonFx.hit(get_tree(), pos[i], DragonFx.HIT_PULSE)
		LOOK_PETAL:
			FairyFx.hit(get_tree(), pos[i], FairyFx.HIT_PETAL)
		LOOK_MIRROR:
			SteelFx.hit(get_tree(), pos[i], SteelFx.HIT_GLINT) # Tiro Espelhado (golpes-aco, T6): reflexo em cada salto
		LOOK_DARK_PULSE, LOOK_SNARL, LOOK_THIEF:
			DarkFx.hit(get_tree(), pos[i], DarkFx.HIT_SHADOW) # Sombrio (golpes-sombrio, T6)
		LOOK_SUCKER:
			DarkFx.hit(get_tree(), pos[i], DarkFx.HIT_SHADOW, 0.34)
		LOOK_GHOST_BALL, LOOK_GHOST_SNEAK, LOOK_GHOST_SHACKLE:
			GhostFx.hit(get_tree(), pos[i], GhostFx.HIT_PASS) # Fantasma (golpes-fantasma, T6): o tiro etéreo atravessa
		LOOK_GHOST_BONE:
			GhostFx.hit(get_tree(), pos[i], GhostFx.HIT_BONE, 0.34)
		LOOK_ICE_SHARD:
			IceFx.hit(get_tree(), pos[i], IceFx.HIT_SHARD) # Gelo (golpes-gelo, T6): o cristal se parte
		LOOK_ICE_SPEAR:
			IceFx.hit(get_tree(), pos[i], IceFx.HIT_SPEAR, 0.34)
		LOOK_ICE_SNOW, LOOK_ICE_PUFF:
			IceFx.hit(get_tree(), pos[i], IceFx.HIT_SNOW, 0.4)
		LOOK_MOON_SHARD:
			FairyFx.hit(get_tree(), pos[i], FairyFx.HIT_MOON)
		LOOK_ROLL_CLOUD:
			FairyFx.hit(get_tree(), pos[i], FairyFx.HIT_CLOUD)
		LOOK_SCALE, LOOK_SCALE_SHED:
			DragonFx.hit(get_tree(), pos[i], DragonFx.HIT_SCALE)
		LOOK_DART:
			DragonFx.hit(get_tree(), pos[i], DragonFx.HIT_DART)
		LOOK_CUTTER:
			# Cortador de Ar: dois fiapos de vento.
			Parts.burst(get_tree(), Parts.SPARK, pos[i] - Vector2(0, LIFT), 2, 120.0, vel[i].angle(), 1.2, AIR_WISP, 2.0, 0.2)
		LOOK_FLING:
			# Redemoinho solto: desfaz-se num sopro, com poeira no chão.
			Fx.spawn(get_tree(), Fx.FL_PUFF, pos[i] - Vector2(0, LIFT), AIR_WISP_FX * 1.3, 0.32, 2.0)
			Parts.burst(get_tree(), Parts.DUST, pos[i], 2, 50.0, -PI * 0.5, 2.4, DUST_FLY, 8.0, 0.4)
		LOOK_FEATHER:
			# Pena: crava e solta uma pena que cai, e dois fiapos.
			Parts.burst(get_tree(), Parts.FEATHER, pos[i] - Vector2(0, LIFT), 1, 50.0, -PI * 0.5, 2.0, AIR_WISP, 6.0, 0.7)
			Parts.burst(get_tree(), Parts.SPARK, pos[i] - Vector2(0, LIFT), 2, 110.0, vel[i].angle(), 1.2, AIR_WISP, 2.0, 0.18)
		LOOK_MUD, LOOK_MUD_EVO, LOOK_LUMP:
			# Lama: a gota se esborracha em pingos escuros.
			Fx.spawn(get_tree(), Fx.GR_POP, pos[i] - Vector2(0, LIFT), Vector2(28, 28), 0.3, 0.0)
		LOOK_ROCK:
			Fx.spawn(get_tree(), Fx.GR_POP, pos[i] - Vector2(0, LIFT), Vector2(28, 28), 0.3, 1.0)
		LOOK_BONE, LOOK_CHIP:
			Fx.spawn(get_tree(), Fx.GR_POP, pos[i] - Vector2(0, LIFT), Vector2(28, 28), 0.3, 2.0)
		LOOK_BALL, LOOK_BALL_EVO:
			# Bomba de Lama que bate no muro: some num respingo (o estouro de verdade é o _mud_bomb).
			Fx.spawn(get_tree(), Fx.GR_POP, pos[i] - Vector2(0, LIFT), Vector2(36, 36), 0.35, 0.0)
		LOOK_NEEDLE:
			# Agulha que crava: estrela verde e lascas (camada própria: as agulhas acertam dezenas de vezes por segundo).
			Fx.spawn(get_tree(), Fx.BG_NEEDLE, pos[i] - Vector2(0, LIFT), Vector2(30, 30), 0.2, 0.0, vel[i].angle())
		LOOK_AIR_SLASH:
			# Corte Aéreo: risco de vento no alvo e fiapos.
			Fx.spawn(get_tree(), Fx.FL_ACE, pos[i] - Vector2(0, LIFT), Vector2(44, 44), 0.24, 0.0, vel[i].angle() + 0.9)
			Parts.burst(get_tree(), Parts.SPARK, pos[i] - Vector2(0, LIFT), 3, 130.0, vel[i].angle(), 1.4, AIR_WISP, 2.0, 0.2)
		18:
			# Ferrão Venenoso: duas gotinhas roxas.
			Parts.burst(get_tree(), Parts.DROP, pos[i] - Vector2(0, LIFT), 2, 70.0, -PI * 0.5, 2.0, SLUDGE, 2.0, 0.35, pos[i].y)
		19:
			# Spray Ácido: chia onde acerta (em cada rebote).
			Fx.spawn(get_tree(), Fx.V_SIZZLE, pos[i] - Vector2(0, LIFT), Vector2(24, 32), 0.5)
			Parts.burst(get_tree(), Parts.DROP, pos[i] - Vector2(0, LIFT), 2, 80.0, -PI * 0.5, 2.0, ACID, 2.0, 0.4, pos[i].y)
		13, 14, 15:
			# Psíquicos (T3): estalo em estrela e duas motas que sobem.
			var at_ := pos[i] - Vector2(0, LIFT)
			var sz := radius[i] * 4.0 + 12.0
			Fx.spawn(get_tree(), Fx.P_SNAP, at_, Vector2(sz, sz), 0.28)
			Parts.burst(get_tree(), Parts.MOTE, at_, 2, 50.0, -PI * 0.5, 2.0, PSY_MOTE, 2.0, 0.5)
		2:
			# Bolha: a película se rasga e solta gotículas (no quique e no fim).
			var s := radius[i] * 3.6
			Fx.spawn(get_tree(), Fx.W_POP, pos[i] - Vector2(0, LIFT), Vector2(s, s), 0.3)
			Parts.burst(get_tree(), Parts.DROP, pos[i] - Vector2(0, LIFT), 5, 90.0, -PI * 0.5, 2.6, WATER, 2.0, 0.45, pos[i].y)


## Onda Quebradora (só o desenho): estalo de telha em quem perde o Vulnerável, brilho dourado no crítico em atordoado.
func _brick_snap(ref: int, at: Vector2) -> void:
	var had := Combat.vuln_stacks(ref)
	if had > 0:
		FightFx.star(get_tree(), at, FightFx.STAR_BREAK, 34.0 + 2.0 * float(had))
	elif Combat.is_stunned(ref):
		FightFx.star(get_tree(), at, FightFx.STAR_STUN_CRIT, 50.0)


## Desquite: a mira fecha sobre quem bateu (vermelha e com espinhos no contragolpe).
func _grudge_fx(i: int, chase: int) -> void:
	if counter_shot:
		look[i] = LOOK_FIST_COUNTER
	var at_ := Combat.pos(chase) - Vector2(0, LIFT)
	Fx.spawn(get_tree(), Fx.NE_RETICLE, at_, Vector2.ONE * (52.0 if counter_shot else 44.0), 0.6, 1.0 if counter_shot else 0.0)


## Triataque: faísca do estado no acerto (fogo, raio ou gelo), no máximo uma a cada TRI_FX_GAP s.
func _tri_fx(i: int, state: int) -> void:
	if _clock - _tri_fx_t < TRI_FX_GAP:
		return
	_tri_fx_t = _clock
	var at_ := pos[i] - Vector2(0, LIFT)
	Fx.spawn(get_tree(), Fx.NE_TRIHIT, at_, Vector2(44, 44), 0.32, float(state))
	Parts.burst(get_tree(), Parts.EMBER if state == 0 else Parts.SPARK, at_, 3, 90.0, 0.0, TAU, TRI_COLORS[state], 2.0, 0.3)


## Rastro em voo dos Elétricos, 20 brasas por segundo. (A Água teve gotas e névoa no voo no T2 de
## visual-agua-planta-fogo; saíram pela medição: no meio da horda não apareciam e custavam.)
func _trail(i: int) -> void:
	Parts.burst(get_tree(), Parts.EMBER, pos[i] - Vector2(0, LIFT), 1, 30.0, 0.0, TAU, SPARK_HOT, 2.0, 0.25)


## Impacto de água: coroa de gotas que sobe e respinga; ondas e chão molhado em um impacto a cada 2
## (o Jato d'Água acerta quase todo tiro, e as manchas vivem segundos; medido no T2).
func _water_hit(at_: Vector2, ground: Vector2, big: float) -> void:
	Parts.burst(get_tree(), Parts.DROP, at_, int(4.0 * big), 150.0, -PI * 0.5, 2.2, WATER, 3.0, 0.7, ground.y)
	_wet_n += 1
	if _wet_n % 2 == 0:
		Fx.spawn(get_tree(), Fx.W_RIPPLE, ground, Vector2.ONE * 56.0 * big, 0.5)
		Fx.spawn(get_tree(), Fx.M_WET, ground, Vector2(44.0, 20.0) * big, 2.2)


## combat-grass.js seedBlast: área de `radius` (já com o fator de área, no `_proto`); com alvo direto,
## 75% nos outros.
func _seed_blast(i: int, skip: int) -> void:
	var r := blast[i]
	if look[i] == LOOK_FOCUS:
		# Explosão Focal (Lutador, T5): casca de ki, onda de choque e poeira.
		FightFx.focus_boom(get_tree(), pos[i], r)
	else:
		# vfx-grass.js pollenBurst: nuvem de pólen do tamanho da explosão.
		Fx.spawn(get_tree(), Fx.G_POLLEN, pos[i] - Vector2(0, LIFT * 0.5), Vector2(r, r * 0.85) * 2.2, 0.8)
		# Visual próprio (T3): terra revirada que fica, torrões que caem, folhas e um tranco leve.
		Fx.spawn(get_tree(), Fx.M_DIRT, pos[i], Vector2(r * 1.4, r * 0.8), 3.0)
		Parts.burst(get_tree(), Parts.DEBRIS, pos[i] - Vector2(0, 4), 7, 170.0, -PI * 0.5, 2.2, CLOD, 3.0, 0.7, pos[i].y + 4.0)
		Parts.burst(get_tree(), Parts.LEAF, pos[i] - Vector2(0, LIFT), 2, 90.0, -PI * 0.5, 2.0, LEAF, 6.0, 1.0)
		Cam.kick_in(get_tree(), 2.0)
	var power := dmg[i] * (BLAST_HIT_MUL if skip != Combat.NONE else 1.0)
	var at := pos[i]
	var n := Combat.each_in_circle(at, r, _foes)
	for k in n:
		var ref := _foes[k]
		if ref == skip:
			continue
		var reach := r + Combat.radius(ref)
		if at.distance_squared_to(Combat.pos(ref)) <= reach * reach:
			Combat.strike(ref, power, _names[move_slot[i]], _slot_prof[move_slot[i]])
	if (flags[i] & FLAG_HOP) != 0:
		_seed_hop(i)


## Bomba de Sementes evoluída (combat-grass.js seedBlast, `hop`): quica uma vez para a frente e explode de novo ao
## cair (ou no primeiro acerto). A segunda semente não quica.
func _seed_hop(i: int) -> void:
	var e: Dictionary = Balance.evo
	var dir := vel[i].normalized() if vel[i].length_squared() > 0.01 else Vector2.RIGHT
	var proto := {
		"slot": move_slot[i], "speed": float(e["hop_speed"]), "life": float(e["hop_life"]), "dmg": dmg[i] * float(e["hop_dmg"]),
		"r": radius[i], "pierce": 0, "bounce": 0, "homing": 0.0, "tick": 0.0, "blast": blast[i],
		"flags": (flags[i] & ~FLAG_HOP) | FLAG_HOPPED, "color": color[i], "look": look[i], "falloff": 0.0, "frange": 1.0,
	}
	_spawn(proto, pos[i] - dir * MUZZLE, dir.angle())
	# Desenho: sombra que corre no chão até onde a semente cai, e um tufo de terra no quique.
	var land := pos[i] + dir * float(e["hop_speed"]) * float(e["hop_life"])
	Fx.spawn(get_tree(), Fx.E_SHADOW, pos[i], Vector2(22, 9), float(e["hop_life"]), 0.0, 0.0, land)
	Parts.burst(get_tree(), Parts.DEBRIS, pos[i] - Vector2(0, 2), 3, 90.0, -PI * 0.5, 1.6, CLOD, 2.0, 0.4, pos[i].y + 3.0)


func _heal_player(amount: float) -> void:
	var p := _shooter()
	if p == null or bool(p.get("down")):
		return
	p.set("hp", minf(float(p.get("max_hp")), float(p.get("hp")) + amount))


func _shooter() -> Node:
	return get_tree().get_first_node_in_group("player")


static func _seg_dist2(a: Vector2, b: Vector2, p: Vector2) -> float:
	var ab := b - a
	var len2 := ab.length_squared()
	if len2 < 0.0001:
		return a.distance_squared_to(p)
	var t := clampf((p - a).dot(ab) / len2, 0.0, 1.0)
	return (a + ab * t).distance_squared_to(p)


func _view_rect() -> Rect2:
	var cam := get_viewport().get_camera_2d()
	var size := get_viewport_rect().size
	var center := cam.get_screen_center_position() if cam else size * 0.5
	var zoom := cam.zoom if cam else Vector2.ONE
	var half := size / zoom * 0.5
	return Rect2(center - half, half * 2.0).grow(CULL_MARGIN)


func _remove_at(i: int) -> void:
	var last := count - 1
	if i == last and _rig[i] >= 0:
		_rig_drop(_rig[i])
	if i != last:
		pos[i] = pos[last]
		prev[i] = prev[last]
		vel[i] = vel[last]
		age[i] = age[last]
		life[i] = life[last]
		dmg[i] = dmg[last]
		radius[i] = radius[last]
		homing[i] = homing[last]
		seek_t[i] = seek_t[last]
		spin_t[i] = spin_t[last]
		spin_a[i] = spin_a[last]
		spin_dir[i] = spin_dir[last]
		spin_owner[i] = spin_owner[last]
		boom[i] = boom[last]
		planted[i] = planted[last]
		plant_aim[i] = plant_aim[last]
		weave_t[i] = weave_t[last]
		curl[i] = curl[last]
		tick[i] = tick[last]
		blast[i] = blast[last]
		falloff[i] = falloff[last]
		frange[i] = frange[last]
		origin[i] = origin[last]
		pierce[i] = pierce[last]
		bounce[i] = bounce[last]
		flags[i] = flags[last]
		fight[i] = fight[last]
		roll_n[i] = roll_n[last]
		roll_extra[i] = roll_extra[last]
		target[i] = target[last]
		move_slot[i] = move_slot[last]
		kit[i] = kit[last]
		look[i] = look[last]
		color[i] = color[last]
		hit_n[i] = hit_n[last]
		if _rig[i] >= 0:
			_rig_drop(_rig[i])
		_ember[i] = _ember[last]
		_eseed[i] = _eseed[last]
		_rig[i] = _rig[last]
		var dst := i * HIT_SLOTS
		var src := last * HIT_SLOTS
		for s in HIT_SLOTS:
			hit_ref[dst + s] = hit_ref[src + s]
			hit_time[dst + s] = hit_time[src + s]
	count = last


# ---------------------------------------------------------------- visual de Terra (plano golpes-terra, T5)

## Fim por tempo dos tiros de Terra: a gota que erra se esborracha numa mancha (a evoluída ainda vira poça, que o
## terreno desenha); os pedaços que voam caem no chão.
func _earth_expire_fx(i: int) -> void:
	var lk := look[i]
	if lk < LOOK_MUD or lk > LOOK_CHIP:
		return
	var tree := get_tree()
	var at := pos[i]
	match lk:
		LOOK_MUD, LOOK_MUD_EVO:
			var s := 36.0 if lk == LOOK_MUD_EVO else 28.0
			Fx.spawn(tree, Fx.GR_STAIN, at, Vector2(s, s * 0.8), 1.6)
			Fx.spawn(tree, Fx.GR_POP, at - Vector2(0, 6), Vector2(28, 28), 0.3, 0.0)
		LOOK_ROCK:
			if (flags[i] & FLAG_ROCKPOOL) != 0:
				Parts.burst(tree, Parts.DUST, at, 2, 40.0, -PI * 0.5, 2.0, SAND_DUST, 9.0, 0.45)
			Fx.spawn(tree, Fx.GR_POP, at - Vector2(0, 6), Vector2(28, 28), 0.3, 1.0)
		LOOK_LUMP:
			Fx.spawn(tree, Fx.GR_STAIN, at, Vector2(20, 16), 1.0)
		LOOK_CHIP:
			Fx.spawn(tree, Fx.GR_POP, at - Vector2(0, 6), Vector2(28, 28), 0.3, 2.0)


## Bomba de Lama: coroa e gotas grossas no raio do estouro, mancha no chão (a poça é o terreno) e um tranco leve.
func _mud_bomb_fx(at: Vector2, r: float, evo: bool) -> void:
	var tree := get_tree()
	Fx.spawn(tree, Fx.GR_SPLASH, at - Vector2(0, LIFT * 0.5), Vector2.ONE * (r + 12.0) * 2.0, 0.55, 1.0 if evo else 0.0)
	Fx.spawn(tree, Fx.GR_CRATER, at, Vector2(r + 8.0, (r + 8.0) * 0.8) * 2.0, 0.5, 20.4)
	Parts.burst(tree, Parts.DROP, at - Vector2(0, LIFT), 8 if evo else 5, 170.0, -PI * 0.5, 2.6, MUD_BROWN, 3.0, 0.6, at.y + 4.0)
	Cam.kick_in(tree, 1.6 if evo else 1.0)


## Ossomerangue crava: poeira e lascas de chão no pé do osso (o chão rachado é o terreno de rocha).
func _plant_fx(at: Vector2, aim: float) -> void:
	var tree := get_tree()
	Parts.burst(tree, Parts.DUST, at, 3, 60.0, aim + PI, 2.0, SAND_DUST, 10.0, 0.5)
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 2), 4, 110.0, -PI * 0.5, 2.0, ROCK_GREY, 2.0, 0.45, at.y + 3.0)
	Cam.kick_in(tree, 0.8)


## Osso arrancado: o chão espirra; evoluído, um estalo de osso no rumo das lascas.
func _uproot_fx(at: Vector2, aim: float, evo: bool) -> void:
	var tree := get_tree()
	Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, 4), 4, 140.0, -PI * 0.5, 2.2, ROCK_GREY, 2.0, 0.5, at.y + 3.0)
	if evo:
		Fx.spawn(tree, Fx.GR_POP, at - Vector2(0, LIFT), Vector2(34, 34), 0.3, 2.0)
		Parts.burst(tree, Parts.DEBRIS, at - Vector2(0, LIFT), 3, 160.0, aim, 0.9, BONE_IVORY, 2.0, 0.4, at.y + 3.0)


# ---------------------------------------------------------------- desenho

## Um quad por tiro: tamanho = diâmetro, girado na direção do voo; custom = (idade, vida, raio, flags).
func _sync_draw() -> void:
	if _mm == null:
		return
	# Escreve direto no membro: um apelido local copiaria o array inteiro na primeira escrita.
	_ember_n = 0
	for i in count:
		if _ember[i] > 0:
			# A brasa vai na camada de fogo; aqui o quad fica sem área.
			_put_ember(i)
			for f in FLOATS:
				_buffer[i * FLOATS + f] = 0.0
			continue
		var lk := look[i]
		var v := vel[i]
		if spin_t[i] > 0.0:
			# Psíquico evoluído girando: orbe com cauda curva, virado no rumo do giro (a velocidade só vale na saída).
			lk = LOOK_SPIN
			v = pos[i] - prev[i]
		elif (flags[i] & FLAG_WAVECHILD) != 0:
			lk = LOOK_AURA_KID if lk == LOOK_AURA or lk == LOOK_FOCUS else LOOK_WAVE_KID
		elif lk == LOOK_BONE and planted[i] > 0.0:
			lk = LOOK_BONE_PLANTED
		elif lk == LOOK_STONE and radius[i] <= SPLINTER_MAX_R:
			lk = LOOK_SPLINTER
		var lm := LOOK_MUL[lk]
		var d := radius[i] * lm if lm > 0.0 else LOOK_PX[lk - 9]
		var sp := v.length()
		var c := 1.0
		var s := 0.0
		if sp > 0.0001:
			c = v.x / sp
			s = v.y / sp
		var o := i * FLOATS
		var at := pos[i]
		# Transform2D em linhas (x.x, y.x, 0, origem.x, x.y, y.y, 0, origem.y), formato do buffer 2D.
		_buffer[o] = c * d
		_buffer[o + 1] = -s * d
		_buffer[o + 2] = 0.0
		_buffer[o + 3] = at.x
		_buffer[o + 4] = s * d
		_buffer[o + 5] = c * d
		_buffer[o + 6] = 0.0
		_buffer[o + 7] = at.y - LIFT
		if (flags[i] & FLAG_HOPPED) != 0:
			_buffer[o + 7] -= sin(PI * clampf(age[i] / life[i], 0.0, 1.0)) * HOP_ARC
		var col := color[i]
		if lk == LOOK_BOULDER:
			# Só o desenho: vermelho = dano acumulado (0..1 de bônus), verde = velocidade.
			col = Color(minf(1.0, _roll_of[move_slot[i]] * float(roll_n[i]) + roll_extra[i]), sp / ROLL_SPEED_PX, 0.0, 1.0)
		elif lk == LOOK_PETAL:
			# Fada (T6): vermelho = lado da curva da espiral; alfa < 0,9 = acesa pelo clarão (P1).
			col = Color(1.0 if curl[i] > 0.0 else 0.0, 0.0, 0.0, col.a)
		elif lk >= LOOK_GHOST_BALL and lk <= LOOK_GHOST_SHACKLE:
			# Fantasma (T6): vermelho = bits da evolução (_ghost_of) / 16.
			col = Color(float(_ghost_of[move_slot[i]]) / 16.0, 0.0, 0.0, col.a)
		elif lk >= LOOK_ICE_SHARD and lk <= LOOK_ICE_PUFF:
			# Gelo (T6): vermelho = evoluído.
			col = Color(float(_ice_evo[move_slot[i]]), 0.0, 0.0, col.a)
		elif lk == LOOK_KISS:
			# Fada (T6): vermelho = voltando com a cura, verde = relançado, azul = Fraqueza que o alvo tinha (força da cura).
			col = Color(1.0 if (flags[i] & FLAG_BACK) != 0 else 0.0, minf(1.0, float(int(weave_t[i])) * 0.5), float(roll_n[i]) / 6.0, 1.0)
		_buffer[o + 8] = col.r
		_buffer[o + 9] = col.g
		_buffer[o + 10] = col.b
		_buffer[o + 11] = col.a
		_buffer[o + 12] = age[i]
		_buffer[o + 13] = life[i]
		_buffer[o + 14] = radius[i]
		var lkf := float(lk)
		if _skin_any and (flags[i] & FLAG_ALLY) == 0:
			lkf += SKIN_LOOK * float(_skin_of[move_slot[i]])
		_buffer[o + 15] = lkf
	RenderingServer.multimesh_set_buffer(_mm.get_rid(), _buffer)
	_mm.visible_instance_count = count
	if _ember_n > 0 or _ember_mm.visible_instance_count > 0:
		RenderingServer.multimesh_set_buffer(_ember_mm.get_rid(), _ember_buf)
		_ember_mm.visible_instance_count = _ember_n


# ---------------------------------------------------------------- Brasa (Fogo)

## Acerto da brasa (era o ember_shot.gd): queima e, evoluída, estoura na estrela de fogo (ou, sem estrela, numa explosão
## redonda de `radius` que fere os outros com o mesmo dano).
func _ember_hit(i: int, hit: int, damage: float) -> void:
	var sl := move_slot[i]
	Combat.ignite(hit, _burn_of[sl])
	if _star_of[sl] > 0:
		_fire_star(i, hit, damage)
		return
	var r := _eblast_of[sl]
	if r <= 0.0:
		return
	var n := Combat.each_in_circle(pos[i], r, _burst_foes)
	for k in n:
		var other := _burst_foes[k]
		if other != hit and pos[i].distance_squared_to(Combat.pos(other)) <= r * r:
			Combat.strike(other, damage, _names[sl], _slot_prof[sl])


## Estrela de fogo (combat-fire.js fireStar): braços nos ângulos do kanji 大; cada outro inimigo que um deles pega leva
## `star_dmg` do dano e queima, uma vez só.
func _fire_star(i: int, hit: int, damage: float) -> void:
	var sl := move_slot[i]
	var angles: Array = Balance.evo["star_arms"]
	var arms := mini(_star_of[sl], angles.size())
	var length := _earm_of[sl]
	var half := float(Balance.evo["star_width"]) * 0.5
	var at := pos[i]
	_star_fx(at, angles, arms, length, half * 2.0)
	var n := Combat.each_in_circle(at, length + 24.0, _burst_foes)
	for k in n:
		var other := _burst_foes[k]
		if other == hit:
			continue
		var p := Combat.pos(other)
		var reach := half + Combat.radius(other)
		for a in arms:
			var tip := at + Vector2.from_angle(float(angles[a])) * length
			if _seg_dist2(at, tip, p) <= reach * reach:
				Combat.strike(other, damage * float(Balance.evo["star_dmg"]), _names[sl], _slot_prof[sl])
				Combat.ignite(other, 1)
				break


## Desenho da estrela: um braço de fogo por ângulo, no chão onde o acerto vale, com clarão e luz no centro.
func _star_fx(at: Vector2, angles: Array, arms: int, length: float, width: float) -> void:
	var tree := get_tree()
	for a in arms:
		var ang := float(angles[a])
		Fx.spawn(tree, Fx.E_STAR, at + Vector2.from_angle(ang) * (length * 0.5), Vector2(length + 6.0, width * 1.7), 0.42, 0.0, ang)
	Fx.spawn(tree, Fx.FLARE, at - Vector2(0, 4), Vector2.ONE * 46.0, 0.25)
	Fx.spawn(tree, Fx.L_GROUND, at, Vector2(length * 2.4, length * 1.3), 0.4, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.SPARK, at - Vector2(0, 6), 6, 170.0, 0.0, TAU, EMBER_SPARK, 2.0, 0.3, at.y + 2.0)


## Impacto da brasa (no alvo ou no muro): clarão, luz no chão, faíscas e fuligem; o Fogo-fátuo tem faíscas e luz frias e
## não solta fuligem.
func _ember_burst(i: int) -> void:
	var tree := get_tree()
	var ground := pos[i]
	var at := ground - Vector2(0, EMBER_LIFT)
	var big := maxf(1.0, _esize_of[move_slot[i]])
	if _ember[i] == 2:
		Fx.spawn(tree, Fx.L_FLASH, at, Vector2(64, 64) * big, 0.22, Fx.LIGHT_PARALYSIS)
		Fx.spawn(tree, Fx.L_GROUND, ground, Vector2(60, 26) * big, 0.3, Fx.LIGHT_PARALYSIS)
		Parts.burst(tree, Parts.SPARK, at, 12, 150.0, -PI * 0.5, 3.0, WISP_SPARK, 2.0, 0.45, ground.y)
		return
	Fx.spawn(tree, Fx.FLARE, at, Vector2(64, 64) * big, 0.25)
	Fx.spawn(tree, Fx.L_GROUND, ground, Vector2(64, 28) * big, 0.35, Fx.LIGHT_HYPER)
	Parts.burst(tree, Parts.SPARK, at, 12, 150.0, -PI * 0.5, 3.0, EMBER_SPARK, 2.0, 0.45, ground.y)
	Parts.burst(tree, Parts.DUST, at, 4, 25.0, -PI * 0.5, TAU, EMBER_SOOT, 10.0, 0.8)


## Bola da brasa na camada de fogo (fire_ball.gdshader): quad de 96 × 48 px × (1 + 0,6 k) × tamanho, girado no rumo do
## voo, com a cabeça 0,2 do quad à frente do centro e 18 px acima do chão; cor = (k, semente, 0, fade), paleta no custom.
## O emissor do rastro (se tem) segue a cabeça.
func _put_ember(i: int) -> void:
	var k := minf(1.0, pos[i].distance_to(origin[i]) / EMBER_GROW_DIST)
	var g := (1.0 + 0.6 * k) * _esize_of[move_slot[i]]
	var fade := minf(1.0, (life[i] - age[i]) * 4.0)
	var v := vel[i]
	var sp := v.length()
	var c := 1.0
	var s := 0.0
	if sp > 0.0001:
		c = v.x / sp
		s = v.y / sp
	var w := EMBER_QUAD.x * g
	var h := EMBER_QUAD.y * g
	var head := pos[i] - Vector2(0, EMBER_LIFT)
	var org := head + Vector2(c, s) * (EMBER_HEAD_X * w)
	var o := _ember_n * FLOATS
	_ember_n += 1
	_ember_buf[o] = c * w
	_ember_buf[o + 1] = -s * h
	_ember_buf[o + 2] = 0.0
	_ember_buf[o + 3] = org.x
	_ember_buf[o + 4] = s * w
	_ember_buf[o + 5] = c * h
	_ember_buf[o + 6] = 0.0
	_ember_buf[o + 7] = org.y
	_ember_buf[o + 8] = k
	_ember_buf[o + 9] = _eseed[i]
	_ember_buf[o + 10] = 0.0
	_ember_buf[o + 11] = fade
	_ember_buf[o + 12] = 1.0 if _ember[i] == 2 else 0.0
	_ember_buf[o + 13] = float(_skin_of[move_slot[i]]) if _skin_any and (flags[i] & FLAG_ALLY) == 0 else 0.0
	_ember_buf[o + 14] = 0.0
	_ember_buf[o + 15] = 0.0
	var r := _rig[i]
	if r < 0:
		return
	var sparks := _rig_sparks[r]
	sparks.position = head
	sparks.rotation = atan2(s, c)
	var smoke := _rig_smoke[r]
	smoke.position = head
	smoke.rotation = sparks.rotation


## Pega um emissor de rastro livre (faíscas e fuligem da brasa; ember_shot._build). São no máximo EMBER_RIGS,
## criados na primeira vez que faltam e reaproveitados (sem nó por brasa): a brasa além disso voa sem rastro.
## Pixel art (plano 2026-12-10-fogo-pixel-art): pixels de arte em degraus (FireVfx.px_*) e sem luz (o halo é a camada
## fire_ball em grãos).
func _rig_take(wisp: bool, angle: float, skin := 0) -> int:
	var r := -1
	for q in _rig_free.size():
		if _rig_free[q] >= 0.0 and _rig_free[q] <= _clock:
			r = q
			break
	if r < 0:
		if _rig_free.size() >= EMBER_RIGS:
			return -1
		r = _rig_make()
	_rig_free[r] = -1.0
	var sparks := _rig_sparks[r]
	var smoke := _rig_smoke[r]
	var tinted := _skin_sparks(skin)
	sparks.process_material = tinted if tinted != null else (_wisp_spark_mat if wisp else _spark_mat)
	sparks.rotation = angle
	smoke.rotation = angle
	sparks.restart()
	sparks.emitting = true
	smoke.visible = not wisp
	if not wisp:
		smoke.restart()
		smoke.emitting = true
	return r


## A brasa acabou: o rastro para de sair e se apaga sozinho; o emissor volta à fila depois da vida da fumaça.
func _rig_drop(r: int) -> void:
	_rig_sparks[r].emitting = false
	_rig_smoke[r].emitting = false
	_rig_free[r] = _clock + EMBER_SMOKE_LIFE + 0.1


func _rig_make() -> int:
	if _spark_mat == null:
		_spark_mat = Vfx.px_spark_material()
		_spark_mat.direction = Vector3(-1, 0, 0)
		_spark_mat.spread = 28.0
		_spark_mat.initial_velocity_min = 20.0
		_spark_mat.initial_velocity_max = 70.0
		_spark_mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
		_spark_mat.emission_sphere_radius = 4.0
		_smoke_mat = Vfx.px_soot_material()
		_smoke_mat.direction = Vector3(-1, 0, 0)
		_smoke_mat.spread = 30.0
		_smoke_mat.initial_velocity_min = 5.0
		_smoke_mat.initial_velocity_max = 20.0
		_wisp_spark_mat = _spark_mat.duplicate() as ParticleProcessMaterial
		_wisp_spark_mat.color_ramp = Vfx.px_wisp_spark_ramp()
	var smoke := Vfx.px_particles(_smoke_mat, 10, EMBER_SMOKE_LIFE)
	smoke.emitting = false
	_rig_root.add_child(smoke)
	var sparks := Vfx.px_particles(_spark_mat, 18, 0.4)
	sparks.emitting = false
	_rig_root.add_child(sparks)
	_rig_sparks.append(sparks)
	_rig_smoke.append(smoke)
	_rig_free.append(-1.0)
	return _rig_free.size() - 1


## Camada da bola de fogo: um MultiMesh com fire_ball.gdshader (16 floats por brasa, como o dos tiros).
func _make_ember_layer() -> void:
	_ember_mm = MultiMesh.new()
	_ember_mm.transform_format = MultiMesh.TRANSFORM_2D
	_ember_mm.use_colors = true
	_ember_mm.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	_ember_mm.mesh = quad
	_ember_mm.instance_count = CAP
	_ember_mm.visible_instance_count = 0
	_ember_mm.custom_aabb = AABB(Vector3(-1.0e5, -1.0e5, -1.0), Vector3(2.0e5, 2.0e5, 2.0))
	_ember_buf.resize(CAP * FLOATS)
	var node := MultiMeshInstance2D.new()
	_ember_node = node
	node.multimesh = _ember_mm
	node.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	node.light_mask = Vfx.LIGHT_MASK_ADDITIVE
	node.material = Vfx.shader_material(EMBER_SHADER)
	add_child(node)


## Cores dos ataques com a skin do jogador (Charmander.apply_skin): tipo -> 5 cores. Vazio = sem skin. Chamado ao começar a
## run, evoluir e megaevoluir (fora do laço quente): refaz a paleta por slot e os uniformes dos dois shaders.
func set_skin_tints(tints: Dictionary) -> void:
	_skin_types.clear()
	_skin_pals.clear()
	var keys: Array = tints.keys()
	keys.sort()
	for typ: Variant in keys:
		if _skin_types.size() >= 2:
			break
		var pal: Variant = tints[typ]
		if pal is PackedColorArray and (pal as PackedColorArray).size() == 5:
			_skin_types.append(str(typ))
			_skin_pals.append(pal)
	_skin_any = not _skin_types.is_empty()
	for sl in _skin_of.size():
		_skin_of[sl] = _skin_types.find(str(_moves_of[sl].get("type", ""))) + 1
	_skin_spark_mats.fill(null) # refeitos sob demanda em _skin_sparks (o material base nasce com o primeiro rastro)
	_push_skin_uniforms()


## Faíscas do rastro da brasa na paleta da skin `k` (1 ou 2): cópia do material comum com a rampa da skin, feita uma vez.
func _skin_sparks(k: int) -> ParticleProcessMaterial:
	if k <= 0 or k > _skin_pals.size() or _spark_mat == null:
		return null
	if _skin_spark_mats[k - 1] == null:
		var pal := _skin_pals[k - 1]
		var m := _spark_mat.duplicate() as ParticleProcessMaterial
		m.color_ramp = Vfx.px_ramp(PackedColorArray([pal[4], pal[3], pal[2], pal[1], Color(pal[1], 0.0)]), PackedFloat32Array([0.0, 0.2, 0.45, 0.75, 0.92]))
		_skin_spark_mats[k - 1] = m
	return _skin_spark_mats[k - 1]


func _push_skin_uniforms() -> void:
	var a := _skin_pals[0] if _skin_pals.size() > 0 else PackedColorArray([Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK, Color.BLACK])
	var b := _skin_pals[1] if _skin_pals.size() > 1 else a
	for node: CanvasItem in [_draw_node, _ember_node]:
		if node == null or not (node.material is ShaderMaterial):
			continue
		(node.material as ShaderMaterial).set_shader_parameter("skin_a", a)
		(node.material as ShaderMaterial).set_shader_parameter("skin_b", b)


## Paleta da skin para o tipo (0 = nenhuma): testes.
func skin_slot_of_type(type: String) -> int:
	return _skin_types.find(type) + 1


## Tiros vivos (testes).
func alive() -> int:
	return count
