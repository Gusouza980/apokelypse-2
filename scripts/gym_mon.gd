class_name GymMon
extends Node

## Cérebro de um Pokémon do líder do ginásio (planos 2026-12-09-kanto, K3, e 2026-12-10-ataques-dos-lideres). Filho "Gym" do
## corpo (WildEnemy, peça única: nó permitido, CLAUDE.md 1.1). Ao entrar, sorteia `slots` golpes entre os dos TIPOS do Pokémon
## (data/gym_moves.json; Normal só para quem tem o tipo Normal) e, a cada lançamento, o nível do golpe (1 a 5). Um golpe por vez,
## sem repetir o último, com pausa `every` entre eles. TODO golpe avisa antes: o padrão vira perigos do LegendHazards (linha,
## cone, círculo, anel...) que só ferem depois do aviso, ou a investida `dash` (o corpo para e marca a pista no chão).
## O ás (último da equipe) entra em fúria abaixo de Gyms.rage_at da vida: pausa × rage_cd_k, +rage_extra na quantidade, libera
## o golpe `rage_only`, o corpo brilha em vermelho e a arena acelera (sinal `enraged`).
## O sinal `attacked` avisa cada golpe lançado (a arena de Veneno faz os clones repetirem: `mimic`); `ring_at` solta um anel
## de outro ponto (o Dugtrio saindo do buraco) e `dashing` diz se a investida corre.
## Liga com `kit` (plano 2026-12-12-elite-quatro-ataques, fatia E0): sem sorteio de repertório. O golpe sai por fase (barras
## perdidas + 1), peso e fúria; os casts comuns vêm de HazardCasts; operações de corpo (salto, mergulho, cavar, sumir, guarda,
## canal, Exposto, espelho) e combos (linha do tempo tipada) ficam aqui. Sem `kit`, tudo segue como antes.

signal enraged
signal attacked(mv: Gyms.Move)

const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const PLAYER_R := 12.0
const RAGE_TINT := Color(1.0, 0.55, 0.5)
const RETRY := 0.4 ## s até tentar de novo um golpe que estava fora de alcance
const RANGE_PX := 540.0 ## golpes que saem do corpo só quando o jogador está a este alcance
const MUZZLE := 14.0 ## de onde saem os golpes (acima dos pés)
const ACT := 0.25 ## duração do golpe de área
const DASH_SPEED := 420.0
const DASH_TIME := 0.5
## Kit (Liga)
const LABEL_S := 1.2 ## s do nome do golpe sob a barra do chefe (P4)
const BLINK_S := 0.25 ## s sumido no `blink`
const DROWSY_DELAY := 1.5 ## s até a lentidão do Bocejo
const MIRROR_K := 0.5 ## dano das imagens do espelho
const LAND_R := 14.0 ## folga do pouso contra a ArenaGrid
## Bruno (fatia E2): tempos de um combo com pontos de ritmo, rastro do Cavar (pontos guardados a cada DIG_EVERY s) e a
## duração do soco que fecha uma investida (`r` > 0 na investida do kit: Sequência Mach).
const BEAT_MAX := 8
const DIG_TRAIL := 16
const DIG_EVERY := 0.1
const DASH_END_ACT := 0.15
const MINE_TAG := 1 << 20 ## marca das minas de um golpe `reopen` (+ índice no kit): o lançamento seguinte troca as antigas
enum { OP_IDLE, OP_AIR, OP_BLINK, OP_GUARD, OP_CHANNEL, OP_RECOVER }
## Passos próprios na linha do tempo (HazardCasts.OP_OWN, i0): segunda parede do Surfar e inversão do giro.
const OWN_WALL := 1
const OWN_FLIP := 2
const OWN_RUSH := 3 ## Velocidade Extrema: a travessia seguinte (golpe x, rumo fa)
## Lance (fatia E4): a Mordida corre até BITE_GAP px antes do jogador (nunca menos de BITE_MIN px) e fecha a boca ali.
const BITE_GAP := 36.0
const BITE_MIN := 40.0
## Skins da Liga (fatia E1v): id do golpe -> n da faixa SK_E4_0 + E4_PER_STAGE × estágio (ordem L_* em
## shaders/elite_<integrante>.gdshaderinc). LEAVE_ICE_KEY: a placa de gelo que fica no chão. Golpe fora da tabela: a skin
## de ginásio do tipo, ou a do lendário reaproveitado (tingida pela cor do integrante).
const E4_SKINS: Array[Dictionary] = [
	{"aurora-beam": 0, "@ice_patch": 1, "hail": 2, "icy-wave": 3, "spike-cannon": 4, "icicle-spear": 5, "ice-spikes": 6,
		"future-sight": 7, "yawn": 8, "hydro-pump": 9, "sweet-kiss": 10, "ice-punch-jab": 11, "ice-punch-last": 11,
		"frost-spin": 12, "surf": 13, "body-slam": 14, "sheer-cold": 15, "confuse-ray": 16},
	{"rock-tomb-cage": 0, "rock-tomb-rain": 1, "dig": 2, "fault-line-dig": 2, "iron-tail": 3, "earthquake-a": 4,
		"earthquake-b": 4, "mach-jab": 5, "mach-last": 5, "elemental-punch": 6, "@punch-ice": 7, "@punch-thunder": 8,
		"@fire_pool": 9, "counter-blow": 10, "dynamic-punch": 11, "hi-jump-kick": 12, "rolling-kick-front": 13, "rolling-kick-back": 13,
		"stretch-kick-l": 14, "stretch-kick-r": 14, "stretch-kick-c": 14, "low-kick-sweep": 15, "stealth-rock": 16,
		"bind": 17, "rock-slide": 18, "fault-line-cracks": 19, "cross-chop": 20, "four-arms-jab": 21, "four-arms-grab": 22,
		"seismic-toss-pull": 23, "seismic-toss-slam": 24, "thousand-fists-spin": 25, "thousand-fists-marks": 26},
	{"shadow-punch": 0, "confuse-ray": 1, "toxic": 2, "double-team": 3, "supersonic": 4, "@poison_pool": 5, "poison-fang": 6,
		"zubat-swarm": 7, "night-shade-hit": 8, "lick": 9, "hypnosis": 10, "mean-look": 11, "glare": 12, "wrap": 13,
		"gunk-shot": 14, "shed-skin-burst": 15, "shadow-ball": 16, "sludge-bomb": 17, "dream-eater-bite": 18,
		"phantom-parade": 19},
	{"hyper-beam": 0, "hyper-beam-sweep": 1, "hyper-beam-twin-1": 2, "hyper-beam-twin-2": 2, "sky-beam": 3,
		"hyper-beam-triple": 4, "dragon-rage": 5, "twister": 6, "bite": 7, "hurricane": 8, "thunder-wave": 9, "tail-slam": 10,
		"aqua-tail-leap": 11, "aqua-tail-splash": 12, "outrage-4": 13, "sky-dive": 14, "ancient-power": 15, "rock-slide": 16,
		"thunder": 17, "draco-meteor": 18, "extreme-speed": 19},
	# Brock (BROCK; plano 2026-12-14-lideres-padrao-elite, fatia B1v): ordem GB_* de shaders/gym_brock.gdshaderinc.
	# As investidas (Rolamento, Jato d'Água) ganham a pista desenhada (linha de dano 0) e o canal da Paciência, as
	# pedras que sobem (CHARGE_KEY: círculo de dano 0).
	{"rock-throw": 0, "magnitude": 1, "rock-tomb-cage": 2, "rock-tomb-rain": 3, "bind": 4, "bide-burst": 5, "x-scissor": 6,
		"blade-cross": 6, "rock-slide": 7, "blade-spin": 8, "rollout-1": 9, "rollout-2": 9, "aqua-jet": 10, "blade-jet": 10,
		"@charge": 11},
	# Misty (MISTY; fatia M1v): ordem GM_* de shaders/gym_misty.gdshaderinc. O Giro Rápido ganha a pista desenhada e a
	# Recuperação, o núcleo que brilha (CHARGE_KEY). O Maremoto tem a muralha e o bote dele (maiores, com redemoinho).
	{"water-gun": 0, "headache": 1, "bubbles": 2, "rapid-spin": 3, "swift": 4, "@charge": 5, "surf": 6, "crunch-leap": 7,
		"hydro-pump": 8, "maelstrom-surf": 9, "maelstrom-leap": 10},
	# Lt. Surge (SURGE; fatia S1v): ordem SG_* de shaders/gym_surge.gdshaderinc. As três investidas ganham a pista
	# desenhada e a Autodestruição, o Voltorb que pisca no canal (CHARGE_KEY). A Tempestade tem o trovão e a descarga dela.
	{"rollout": 0, "electro-ball": 1, "@charge": 2, "self-destruct-boom": 3, "quick-attack": 4, "thunder": 5, "iron-tail": 6,
		"thunderbolt": 7, "discharge": 8, "volt-tackle": 9, "storm-strikes": 10, "storm-discharge": 11},
	# Erika (ERIKA; fatia E1v): ordem EK_* de shaders/gym_erika.gdshaderinc. A Fotossíntese ganha o sol e o aro em volta da
	# Tangela (CHARGE_KEY) e o Ácido deixa a poça roxa (LEAVE_POISON_KEY). O Jardim Furioso tem a cerca florida e o raio dele.
	{"vine-whip": 0, "entangle": 1, "@charge": 2, "razor-leaf": 3, "acid": 4, "@poison_pool": 5, "swallow": 6,
		"petal-dance": 7, "stun-spore": 8, "solar-beam": 9, "garden-cage": 10, "garden-beam": 11},
	# Koga (KOGA; fatia K1v): ordem KG_* de shaders/gym_koga.gdshaderinc. O Lodo e a Pancada deixam a poça verde
	# (LEAVE_POISON_KEY); a Armadura Ácida ganha a película em volta do Muk (GUARD_KEY) e a Explosão, o Weezing que pisca
	# (CHARGE_KEY). A Arte Ninja tem os estrepes com o selo, a shuriken da fumaça e o anel de shurikens.
	{"sludge": 0, "@poison_pool": 1, "smog": 2, "gas-burst": 3, "psybeam": 4, "poison-powder": 5, "silver-wind": 6,
		"sludge-wave": 7, "body-slam": 8, "@guard": 9, "armor-burst": 10, "toxic-mines": 11, "smoke-strike": 12,
		"@charge": 13, "explosion-boom": 14, "ninja-mines": 15, "ninja-strike": 16, "ninja-nova": 17},
	# Sabrina (SABRINA; fatia Sa1v): ordem SB_* de shaders/gym_sabrina.gdshaderinc. O Teletransporte deixa o corpo que se
	# desmancha onde estava (VANISH_KEY), o Espelho ganha a moldura em volta de cada imagem (MIRROR_KEY) e o canal é a
	# Dança Trêmula da Venomoth (CHARGE_KEY) ou, pelo id do golpe, a Recuperação do Alakazam. A parede da Cena Muda usa o
	# desenho da Parede Invisível; a Profecia tem as marcas com o olho, o salto e a onda dela.
	{"psybeam": 0, "teleport": 1, "@vanish": 2, "kinesis": 3, "future-sight": 4, "barrier": 5, "mime-wall": 5,
		"confusion": 6, "@mirror": 7, "mime-hit": 8, "signal-beam": 9, "sleep-powder": 10, "bug-buzz": 11, "@charge": 12,
		"psychic": 13, "spoon-volley": 14, "recover": 15, "trick-room": 16, "prophecy-marks": 17, "prophecy-blink": 18,
		"prophecy-wave": 19},
	# Blaine (BLAINE; fatia Bl1v): ordem BL_* de shaders/gym_blaine.gdshaderinc. As investidas ganham a pista desenhada
	# (ferraduras, chifre, pegadas), o Uivo, os arcos de som e as chamas em volta do Growlithe (CHARGE_KEY), o fogo que
	# fica no chão é a poça do Bruno com o fio azul (LEAVE_FIRE_KEY) e o aro que fecha o Inferno tem o desenho dele
	# (RING_KEY). O Fogo Selvagem repete a investida e o pisotão; o Rei do Vulcão tem a corrida, a erupção e a onda dele.
	{"ember": 0, "fire-fang": 1, "@fire_pool": 2, "flame-wheel": 3, "@charge": 4, "flame-charge": 5, "wildfire-dash": 5,
		"stomp": 6, "wildfire-stomp": 6, "fire-spin": 7, "megahorn": 8, "fire-blast": 9, "heat-wave": 10, "gallop": 11,
		"extreme-speed": 12, "flamethrower": 13, "eruption": 14, "inferno": 15, "@ring": 16, "king-dash": 17,
		"king-strikes": 18, "king-nova": 19},
	# Giovanni (GIOVANNI; fatia G1v): ordem GV_* de shaders/gym_giovanni.gdshaderinc. As três investidas ganham a pista
	# desenhada (o chifre na frente), a Bomba de Lodo deixa a poça roxa (LEAVE_POISON_KEY) e o aro que fecha o Abalo tem
	# o desenho dele (RING_KEY). O Estouro repete a investida e a pisada; a Pancada do Cerco Tóxico, a da Nidoqueen; a
	# Terra Arrasada tem o salto, as fendas e a onda dela, em brasa.
	{"horn-charge": 0, "stampede-1": 0, "stampede-2": 0, "bulldoze": 1, "stampede-quake": 1, "rock-blast": 2, "dig": 3,
		"mud-bomb": 4, "magnitude": 5, "triple-strikes": 6, "triple-cracks": 7, "body-slam": 8, "cage-slam": 8,
		"poison-sting": 9, "earth-power": 10, "cage-wall": 11, "megahorn": 12, "sludge-bomb": 13, "@poison_pool": 14,
		"thrash": 15, "quake-cracks": 16, "quake-ring": 17, "horn-drill": 18, "rock-wrecker": 19, "stone-edge": 20,
		"fissure-arena": 21, "@ring": 22, "end-leap": 23, "end-cracks": 24, "end-ring": 25},
	# Chefe da Usina (PLANT; plano 2026-12-22-kanto-mapas-secretos, S1g): ordem ZP_* de shaders/gym_plant.gdshaderinc. O
	# Bico Broca ganha a pista desenhada. Os golpes da rede (`cast: "arena"`) são do PlantMovesArt.
	{"thunder-dive": 0, "drill-peck": 1, "thunderbolt": 2, "discharge": 3, "thunder": 4},
	# Zona Safari (SAFARI; mesmo plano, S2v): os cinco raros dividem um lugar, na ordem SF_* de
	# shaders/gym_safari.gdshaderinc. As investidas ganham a pista desenhada e o Ovo Macio, o ovo que cresce (CHARGE_KEY).
	{"tauros-charge": 0, "tauros-stomp": 1, "tauros-quake": 2, "tauros-stampede": 3, "kanga-punches": 4, "kanga-charge": 5,
		"kanga-slam": 6, "kanga-fury": 7, "chansey-eggs": 8, "chansey-bash": 9, "@charge": 10, "chansey-roll": 11,
		"scyther-slash": 12, "scyther-dash": 13, "scyther-wing": 14, "scyther-dance": 15, "pinsir-vise": 16,
		"pinsir-charge": 17, "pinsir-bind": 18, "pinsir-throw": 19},
	# Articuno das Ilhas Espuma (FROST; mesmo plano, S3g): ordem ZF_* de shaders/gym_frost.gdshaderinc. A Investida Glacial
	# ganha a pista desenhada. Os golpes da arena (`cast: "arena"`) são do FrostMovesArt.
	{"ice-spears": 0, "glide": 1, "snow-dive": 2, "freeze-dry": 3, "hail": 4},
	# Moltres da Estrada Vitória (PYRE; mesmo plano, S4g): ordem ZM_* de shaders/gym_pyre.gdshaderinc. O Voo Rasante ganha a
	# pista desenhada. Os golpes da arena (`cast: "arena"`), as asas apagadas e o fogo do renascido são do PyreMovesArt.
	{"low-pass": 0, "air-slash": 1, "meteor-dive": 2, "heat-wave": 3, "fire-rain": 4},
	# Ancião Li da Torre Sprout (SPROUT; plano 2026-12-24-johto, J1): os da Erika (a vinha em verde) e, depois, a ordem SO_K_*
	# de shaders/gym_sprout.gdshaderinc. O Rasante ganha a pista desenhada. A Torre Curvada (`cast: "arena"`) é da ArenaSprout.
	{"vine-whip": 0, "entangle": 1, "razor-leaf": 3, "acid": 4, "@poison_pool": 5, "swallow": 6, "root-stomp": 7,
		"seed-rain": 8, "night-swoop": 9, "owl-hypnosis": 10, "feather-volley": 11, "feather-rain": 12},
	# Falkner do Ginásio de Violet (VIOLET; mesmo plano, J2): ordem VF_K_* de shaders/gym_violet.gdshaderinc. O Bico Broca e a
	# Ave Brava ganham a pista desenhada. O Voo Alto (`cast: "arena"`) é da ArenaViolet, que usa as skins dele por estas chaves.
	{"echoed-voice": 0, "owl-hypnosis": 1, "talon-pounce": 2, "drill-beak": 3, "peck-fury": 4, "razor-wind": 5, "steel-wing": 6,
		"spikes": 7, "steel-plumes": 8, "gust": 9, "hurricane": 10, "brave-bird": 11, "feather-dance": 12, "@plume": 13, "@dive": 14},
	# 18: reservado ao Ginásio de Azalea.
	{},
	# Whitney do Ginásio de Goldenrod (GOLDENROD; mesmo plano, J5): ordem GF_K_* de shaders/gym_goldenrod.gdshaderinc. A Cabeçada
	# ganha a pista desenhada. O Rolamento (`cast: "arena"`) é da arena_goldenrod.gd; o canal (CHARGE_KEY) é a garrafa de leite.
	{"sing": 0, "moonblast": 1, "meteor-mash": 2, "crunch": 3, "play-rough": 4, "headbutt": 5, "psybeam": 6, "stomp": 7,
		"tail-heads": 8, "body-slam": 9, "@charge": 10, "attract": 11},
	# 20: reservado à Torre Queimada.
	{},
	# Morty do Ginásio de Ecruteak (ECRUTEAK; mesmo plano, J7): ordem EK_K_* de shaders/gym_ecruteak.gdshaderinc. A Investida
	# Sombria ganha a pista desenhada. O Mergulho na Sombra (`cast: "arena"`) é da arena_ecruteak.gd, que usa "@reach" e "@bite".
	{"perish-wail": 0, "pearls": 1, "will-o-wisp": 2, "dark-hands": 3, "phantom-curtain": 4, "shadow-rush": 5, "power-gem": 6,
		"shadow-claw": 7, "ambush": 8, "shadow-ball": 9, "grin": 10, "@reach": 11, "@bite": 12, "shadow-play": 13},
	# Chuck do Ginásio de Cianwood (CIANWOOD; mesmo plano, J8): ordem CN_K_* de shaders/gym_cianwood.gdshaderinc. A Investida
	# Giratória e o Megachifre ganham a pista desenhada. O Mergulho na Cachoeira (`cast: "arena"`) é da arena_cianwood.gd, que usa
	# "@geyser" e "@splash".
	{"karate-chop": 0, "rock-tomb": 1, "cross-chop": 2, "spinning-tops": 3, "rolling-kick": 4, "sand-cyclone": 5, "pin-missile": 6,
		"megahorn": 7, "ground-horns": 8, "dynamic-punch": 9, "bubble-spiral": 10, "belly-drum": 11, "@geyser": 12, "@splash": 13},
]
## Líderes de ginásio com os golpes desenhados (plano 2026-12-14): o lugar deles nas tabelas da Liga (skins, shader e
## atlas em LegendHazardArt.ELITE_SHADERS / ELITE_ATLAS), depois dos quatro integrantes.
const BROCK := 4
const MISTY := 5
const SURGE := 6
const ERIKA := 7
const KOGA := 8
const SABRINA := 9
const BLAINE := 10
const GIOVANNI := 11
const PLANT := 12
const SAFARI := 13
const FROST := 14
const PYRE := 15
const SPROUT := 16
const VIOLET := 17
const GOLDENROD := 19
const ECRUTEAK := 21
const CIANWOOD := 22
const PASS_DIP := 30.0 ## Voo Rasante: px que o corpo desce para voar rente ao chão
const SWOOP_DIP := 34.0 ## Rasante do Noctowl e investidas da equipe do Falkner: o mesmo
const GLIDE_DIP := 26.0 ## Investida Glacial: px que o corpo desce para rasgar o chão no meio da pista
const SAFARI_DIP := 32.0 ## investidas dos raros da Safari: o mesmo, para o corpo correr dentro da pista
const DRILL_DIP := 36.0 ## Bico Broca: px que o desenho do corpo desce para o bico encontrar a broca
const LEADER_STAGE := {"pewter_gym": BROCK, "cerulean_gym": MISTY, "vermilion_gym": SURGE, "celadon_gym": ERIKA,
	"fuchsia_gym": KOGA, "saffron_gym": SABRINA, "cinnabar_gym": BLAINE, "viridian_gym": GIOVANNI,
	"power_plant": PLANT, "safari_zone": SAFARI, "seafoam_islands": FROST,
	"victory_road": PYRE, "sprout_tower": SPROUT, "violet_gym": VIOLET, "goldenrod_gym": GOLDENROD,
	"ecruteak_gym": ECRUTEAK, "cianwood_gym": CIANWOOD}
const CHARGE_KEY := "@charge"
const GUARD_KEY := "@guard" ## película da guarda em volta do corpo (Armadura Ácida do Muk): círculo de dano 0, só desenho
const VANISH_KEY := "@vanish" ## o corpo que se desmancha onde estava antes do Teletransporte: círculo de dano 0, só desenho
const MIRROR_KEY := "@mirror" ## moldura em volta de cada imagem do Espelho: círculo de dano 0, só desenho
const RING_KEY := "@ring" ## o aro que fecha depois dos setores (Inferno do Arcanine); sem ela, o do Articuno, tingido
const CHARGE_R := 84.0 ## raio (px) do círculo das pedras do canal: só desenho
## Misty: altura, em pixels de arte do sprite parado (Idle), do ponto de apoio (data/sprites_meta.json: ay) até o meio da
## cabeça do Psyduck (a Dor de Cabeça nasce ali) e até a joia do Starmie (que acende na Recuperação).
const MISTY_HEAD_UP := 14.5
const MISTY_GEM_UP := 6.5
## Lt. Surge: o Voltorb pisca antes da Autodestruição. Altura do meio da bola e raio dela, em pixels de arte do sprite
## parado (a bola ocupa 16 × 16 px, com o meio 6,5 px acima do ponto de apoio).
const SURGE_BALL_UP := 6.5
const SURGE_BALL_R := 8.0
## Erika: alturas, em pixels de arte do sprite parado, do ponto de apoio até o meio do corpo da Tangela (a Fotossíntese
## brilha em volta dele; ERIKA_BODY_R é o raio do corpo), até a boca do Victreebel (de onde sai o Ácido e onde abre a boca
## da Sucção) e até o miolo da flor do Vileplume (onde o Raio Solar carrega).
const ERIKA_BODY_UP := 9.0
const ERIKA_BODY_R := 10.0
const ERIKA_MOUTH_UP := 14.5
const ERIKA_FLOWER_UP := 12.0
## Koga: alturas, em pixels de arte do sprite parado, do ponto de apoio até a boca do Koffing (de onde sai o Lodo), os
## olhos da Venomoth (de onde sai o Raio Psíquico), o meio do Muk (a película da Armadura Ácida; KOGA_MUK_R é o raio do
## corpo) e o meio do Weezing (que pisca antes da Explosão; KOGA_WEEZ_R é o raio da cabeça grande).
const KOGA_MOUTH_UP := 9.5
const KOGA_EYES_UP := 12.0
const KOGA_MUK_UP := 8.0
const KOGA_MUK_R := 12.0
const KOGA_WEEZ_UP := 11.5
const KOGA_WEEZ_R := 12.0
## Sabrina: alturas, em pixels de arte do sprite parado, do ponto de apoio até de onde sai o golpe de cada Pokémon (dex:
## a colher do Kadabra, as mãos do Mr. Mime, as antenas da Venomoth, o meio do Alakazam), o meio do corpo e o raio dele
## (o corpo que se desmancha e remonta no Teletransporte, a roda da Dança Trêmula e da Recuperação). As colheres do
## Alakazam ficam a 13 px do meio e 8 px de altura (gym_sabrina.gdshaderinc: sb_wave).
const SABRINA_SRC_UP := {64: 14.0, 122: 12.0, 49: 11.0, 65: 12.0}
const SABRINA_MID_UP := 11.0
const SABRINA_BODY_R := 12.0
const SABRINA_FX_S := 0.5 ## s que o corpo leva para se desmanchar (só desenho)
const SABRINA_FRAME_R := 30.0 ## raio (px) do círculo da moldura do Espelho: só desenho
## Blaine: altura, em pixels de arte do sprite parado, do ponto de apoio até a boca erguida do Growlithe (os arcos do
## Uivo sobem dela) e o raio do corpo (as chamas acendem em volta dele).
const BLAINE_HOWL_UP := 22.0
const BLAINE_BODY_R := 11.0
## Integrantes com os golpes desenhados (fatia §17 do plano 2026-12-12: cada golpe tem um desenho reconhecível): os
## perigos ganham o eco de E4_ECHO s (poeira, cratera; LegendHazards.echo), os círculos levam de onde vem o golpe
## (`_face`) e o corpo faz a pose do golpe (`_pose_*`).
const E4_DRAWN: Array[bool] = [false, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true, true]
const E4_ECHO := 0.45
## Pose do corpo por golpe (§17), feita por transformação do sprite (avanço, achatamento, inclinação) e cópias
## residuais: soco (recua o punho e avança), chute (inclina para trás e estica), cauda (ergue e gira), pisão (sobe e
## bate no chão), cutelo (braços ao alto e desce) e giro (o corpo estreita e alarga).
enum { PO_NONE, PO_PUNCH, PO_KICK, PO_TAIL, PO_STOMP, PO_CHOP, PO_SPIN, PO_LOOM, PO_BEAM, PO_BURST, PO_ACHE }
## Brock: o Geodude rola na investida (o sprite gira em volta do meio do corpo, em passos de 45°): rad/s no começo e no
## fim do aviso, e na corrida.
const ROLL_SLOW := 5.0
const ROLL_FAST := 14.0
const ROLL_RUN := 20.0
const POSE_CAP := 6 ## golpes com pose na fila (um combo tem até 4 passos)
const POSE_HIT := 0.16 ## s do golpe (o avanço)
const POSE_BACK := 0.2 ## s para voltar ao normal
const GHOSTS := 4 ## cópias residuais do corpo (investida e avanço do golpe)
const GHOST_S := 0.24 ## s que cada uma dura
const LEAVE_ICE_KEY := "@ice_patch"
const LEAVE_FIRE_KEY := "@fire_pool" ## poça de fogo do Soco de Fogo (Bruno)
const LEAVE_POISON_KEY := "@poison_pool" ## poça de veneno (Agatha: Rasante, Lixo Tóxico, Bomba de Lodo)
## Agatha (fatia E3, regra Engano): cópias do corpo que o visual desenha (DECOY_MAX lugares pré-alocados). DC_FAKE: cópia-isca
## (pontilhada, sem sombra, não fere); DC_SHED: a pele da Troca de Pele (verdadeira: tem sombra e explode); DC_CLONE: clone
## numerado do Desfile Fantasma (verdadeiro, `decoy_ord` = ordem em que cruza).
const DECOY_MAX := 8
enum { DC_NONE, DC_FAKE, DC_SHED, DC_CLONE }
## Socos Elementais: o fogo usa a skin do golpe; gelo e trovão, estas (o elemento seguinte se lê pelo desenho).
## Agatha (fatia E3v, plano 2026-12-12 §19): sinais do corpo em cor de verdade (assets/vfx/elite_agatha_signs.png,
## tools/make_elite_agatha_motifs.py; células de 32 pixels de arte, 8 por linha) e a escuridão do Pesadelo.
const AGATHA := 2
const AG_SIGNS := preload("res://assets/vfx/elite_agatha_signs.png")
const AG_DARK_SHADER := preload("res://shaders/elite_dark.gdshader")
enum { AG_SMOKE, AG_DIGIT = 4, AG_EYES = 9, AG_JAW = 11 }
const AG_SHADOW_RX: PackedFloat32Array = [28.0, 36.0, 44.0, 54.0] ## meio-eixo (px) das sombras da 3ª linha da folha
const AG_CELL := 32.0
const AG_DARK_FAR := 760.0 ## raio de onde a escuridão chega e para onde volta (px; maior que a meia diagonal da tela)
const AG_DARK_OPEN := 0.4 ## s do fim em que ela abre
const AG_SHED_TINT := Color(0.88, 0.84, 0.94, 0.72) ## pele trocada: o sprite puxado para o lilás claro
const AG_CLONE_TINT := Color(0.62, 0.42, 0.9, 0.28) ## clone do Desfile: o sprite levemente roxo
const AG_TRAIL_TINT := Color(0.56, 0.38, 0.86, 0.85) ## rastro da investida: silhueta roxa (não pontilhada: pontilhado é isca)
## Lance (fatia E4v, plano 2026-12-12 §21): sinais do corpo em cor de verdade (assets/vfx/elite_lance_signs.png,
## tools/make_elite_lance_motifs.py; células de 32 pixels de arte, 8 por linha): fumaça da Recarga, espiral do cambaleio,
## chama da Dança do Dragão, asas do Ataque de Asa, garras do Ultraje e a sombra de quem está no ar.
const LANCE := 3
const LA_SIGNS := preload("res://assets/vfx/elite_lance_signs.png")
enum { LA_SMOKE, LA_DIZZY = 4, LA_AURA = 6, LA_WING = 8, LA_CLAW = 10 }
const LA_SHADOW_RX: PackedFloat32Array = [28.0, 36.0, 44.0, 54.0] ## meio-eixo (px) das sombras da 3ª linha da folha
const LA_HOVER := 12.0 ## px que o corpo sobe quando voa (Ataque de Asa, Hiper-raio Aéreo): a sombra fica no chão
const LA_GUST_S := 0.25 ## s da nuvem de vento onde o corpo sumiu ou reapareceu
const LA_GUST_TINT := Color(0.78, 0.9, 1.0) ## a fumaça da folha puxada para o azul do céu
const LA_SWAY: PackedInt32Array = [0, 1, 2, 1, 0, -1, -2, -1] ## balanço em degraus (cambaleio e dança)
const LA_RAGE_TINT := Color(1.0, 0.5, 0.24) ## rastro do Ultraje
const PUNCH_ICE_KEY := "@punch-ice"
const PUNCH_THUNDER_KEY := "@punch-thunder"
const MIRROR_TINT := Color(0.57, 0.96, 1.0, 0.85) ## imagens do Espelho Gélido (pontilhadas, elite_body_sign modo 2)
## Sinais no corpo (E1v, desenhados pelo RenderingServer, sem nó novo). Quadros por segundo da animação dos sinais.
const SIGN_FPS := 12.0
const SIGN_SHADER := preload("res://shaders/elite_body_sign.gdshader")
const LEAP_H := 46.0 ## altura do arco do salto (px)
const STAR_COL := Color(1.0, 0.95, 0.62) ## estrelas do Exposto
const STAR_INK := Color(0.16, 0.12, 0.05)
## Divisa "^" de 5×3 pixels de arte por acúmulo do Fortalecer (x, y).
const BUFF_PX: Array[Vector2i] = [Vector2i(-2, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0), Vector2i(2, 1)]
## Trinca da concha do Cloyster (Quebra-Concha), em fração do retângulo do sprite: dois traços.
const CRACK_A: Array[Vector2] = [Vector2(0.5, 0.22), Vector2(0.44, 0.34), Vector2(0.54, 0.45), Vector2(0.46, 0.58), Vector2(0.55, 0.7)]
const CRACK_B: Array[Vector2] = [Vector2(0.54, 0.45), Vector2(0.66, 0.5), Vector2(0.72, 0.6)]
## Floco hexagonal 5×5 (o mesmo de shaders/elite_lorelei.gdshaderinc): (x, y, nível 1 braço / 2 claro).
const FLAKE_PX: Array[Vector3i] = [Vector3i(0, 0, 2), Vector3i(-1, 0, 1), Vector3i(1, 0, 1), Vector3i(0, -1, 1),
	Vector3i(0, 1, 1), Vector3i(-2, 0, 2), Vector3i(2, 0, 2), Vector3i(-1, -2, 2), Vector3i(1, -2, 2), Vector3i(-1, 2, 2),
	Vector3i(1, 2, 2)]

static var _sign_mats: Array[ShaderMaterial] = []

var body: Node2D
var member: Gyms.Member
var angry := false
## Golpes lançados e investidas feitas (checks).
var shots := 0
var dashes := 0
## Vezes que cada golpe do repertório saiu, na ordem do repertório (checks).
var fired := PackedInt32Array()
## Golpes repetidos por `mimic` (checks).
var mimic_shots := 0
## Repertório sorteado ao entrar e nível do último lançamento (checks).
var moves: Array[Gyms.Move] = []
var last_level := 0
var hazards: LegendHazards

## Kit (Liga): fase atual, operação de corpo em curso, Frio acumulado, nome do último golpe (HUD), estado do canal (checks).
var kit := false
var phase := 1
var op := OP_IDLE
var frost := 0
var move_label := ""
var move_label_t := 0.0
var channels_done := 0
var channels_broken := 0
var buff_stacks := 0
var substeps := 0 ## passos de combo disparados (checks)
## Ritmo (regra de Bruno, fatia E2). PONTO DE LEITURA do visual (E2v): enquanto `beat_n` > 0, o combo em curso tem
## `beat_n` tempos; o tempo k bate `beat_at[k]` s depois do início do combo (`beat_t` é o relógio do combo); `beat_lit`
## tempos já bateram (pontos acesos) e `beat_big` é o finalizador (o último, desenhado maior). O centro dos pontos é o
## corpo. Os tempos ficam até o fim do Exposto que segue o finalizador.
var beat_n := 0
var beat_at := PackedFloat32Array()
var beat_lit := 0
var beat_t := 0.0
var beat_big := -1
## Queda do Chute Alto (Hitmonlee): `fallen` enquanto ele está caído (Exposto da queda); `falls` conta (checks).
var fallen := false
var falls := 0
## Rachadura do Cavar (E2v): pontos por onde a frente passou debaixo da terra, do mais antigo ao mais novo
## (`dig_trail[0 .. dig_n − 1]`); a frente atual é a posição do círculo de saída. Vale enquanto `op` = OP_AIR e o corpo some.
var dig_trail := PackedVector2Array()
var dig_n := 0
## Engano (regra da Agatha, fatia E3). PONTOS DE LEITURA do visual (E3v):
## - cópias do corpo: para k em 0..DECOY_MAX−1 com `decoy_t[k]` > 0, uma cópia do tipo `decoy_kind[k]` (DC_*) em
##   `decoy_at[k]` (mundo), que some em `decoy_t[k]` s (de `decoy_life[k]`); `decoy_ord[k]` é a ordem do clone do Desfile.
##   O corpo verdadeiro é sempre o próprio sprite (sombra elíptica e olhos vermelhos); DC_FAKE nunca fere.
## - sumiço (`blink`, Duplicata): enquanto `op` = OP_BLINK o corpo está invisível e reaparece em `blink_to`.
## - escuridão do Pesadelo: `dark_wait` s de aviso (a escuridão chegando) e depois `dark_t` s de escuro (de `dark_len`),
##   com visão de raio `dark_r` px em volta do jogador.
## - perigos: LegendHazards.F_SHADOW (o verdadeiro de um golpe com cópias) e F_FAKE (a isca).
var decoy_at := PackedVector2Array()
var decoy_t := PackedFloat32Array()
var decoy_life := PackedFloat32Array()
var decoy_kind := PackedInt32Array()
var decoy_ord := PackedInt32Array()
var blink_to := Vector2.ZERO
var dark_wait := 0.0
var dark_t := 0.0
var dark_len := 0.0
var dark_r := 190.0
## Comedor de Sonhos (checks): passos condicionais que não saíram (jogador não confuso) e curas por acerto.
var cond_skips := 0
var heals := 0
## Céu (regra do Lance, fatia E4). PONTOS DE LEITURA do visual (E4v): `recharging()` = Exposto depois de um Hiper-raio
## (Recarga: fumaça); `dazed()` = Exposto do fim do Ultraje (cambaleia confuso); a Velocidade Extrema esconde o corpo
## (`op` = OP_BLINK) por todas as travessias e ele reaparece em `blink_to` (o fim da última); `rush_lines` conta as
## travessias já lançadas no golpe em curso (checks).
var rush_lines := 0

## Usina: batidas em pilar carregado (checks) e o Exposto que a última rende.
var knocks := 0
var _knock_s := 0.0
var knocked := false ## Exposto por ter batido no pilar: só o desenho lê (corpo caído, curto e fumaça)

var _dmg_k := 1.0
var _cd_k := 1.0
var _cd_base := 1.0 ## recarga da dificuldade, sem barras (kit: a cadência usa o teto bar_cd_cap)
var _fixed_k := 1.0 ## boss_dmg_mul da dificuldade (dano fixo)
var bars_lost := 0
var bar_factor := 1.0
var _color := Color.WHITE
var _puff := Color(0.8, 0.74, 0.6) ## poeira da investida: a cor do tiro puxada para o claro
var _type := -1
var _rest := 1.0
var _last := -1
var _fury_next := false ## o primeiro golpe depois de enfurecer é o `rage_only`
var _player: Node2D
var _base_speed := 0.0
# Investida: 0 parado, 1 aviso, 2 correndo.
var _dash_phase := 0
var _dash_left := 0.0
var _dash_dir := Vector2.ZERO
var _dash_hit := false
var _dash_mv: Gyms.Move
var _dash_dmg := 0.0
var _dash_true := 0.0
var _dash_time := DASH_TIME
var _dash_speed := DASH_SPEED
var _dash_windup := 0.6
var _dash_w := 0.0 ## meia largura da faixa da investida (asas abertas: Ataque de Asa); 0 = o raio do corpo
var _dash_tmax := DASH_TIME ## Mordida: tempo máximo da corrida (a distância se ajusta ao jogador)
var _spd_buff := 1.0 ## velocidade do corpo × isto (Dança do Dragão)
var _lane: Node2D
var _pulse := 0.0
# Kit
var _arena: GymArena
var _ctx := HazardCasts.CastCtx.new()
var _ev_t := 0.0
var _busy_t := 0.0 ## s até o golpe em curso acabar (depois: Exposto e pausa)
var _cur := -1 ## golpe do kit em curso (índice)
var _op_t := 0.0
var _op_mv: Gyms.Move
var _op_at := Vector2.ZERO
var _op_tag := 0
var _op_hp := 0.0
var _op_dmg := 0.0
var _op_sk := 0
var _op_hidden := false
var _op_dust := 0.0
var _tag_seq := 0
var _frost_t := 0.0
var _drowsy_wait := 0.0
var _drowsy_len := 0.0
var _mirror_left := 0
var _mirror_t := 0.0
var _mirror_a := Vector2.ZERO
var _mirror_b := Vector2.ZERO
var _mirror_on := false ## o golpe de topo em curso (e os passos dele) se repete nas imagens
var _taken_base := 1.0 ## dano recebido fora do Exposto e da guarda (Quebra-Concha sobe)
var _op_from := Vector2.ZERO
var _op_land := Vector2.ZERO
var _op_fly := false
var _dash_drop_t := 0.0
var _dash_drops := 0
var _dash_sk := 0 ## skin das poças da investida (lida uma vez por investida)
var _sprite: Sprite2D
var _elem := 0
var _buff_dmg := 1.0
var _buff_cd := 1.0
var _prev_p := Vector2.ZERO
var _stage := -1 ## integrante da Liga (Gyms.league), -1 fora dela
# Bruno (E2)
var _op_hide := 0.0 ## cavar/mergulho: o corpo some quando `_op_t` chega aqui (depois da entrada `sink`)
var _dig_t := 0.0
var _fall_mv: Gyms.Move ## salto com queda que pousou neste golpe (a decisão sai no fim dele)
var _fall_tag := 0
var _combo_sign := 1.0 ## lado sorteado por golpe para os desvios `offset` (aberturas e tesoura)
var _cage_at := Vector2.ZERO
var _cage_r := 0.0
var _opened := PackedInt32Array() ## golpe `reopen`: última fase em que já saiu como abertura
var _dash_end := 0 ## marca do soco no fim da investida (0 = sem soco)
var _dash_lane := 0 ## marca da pista desenhada da investida (Brock; 0 = a pista de pixels de _draw_lane)
var _chan_tag := 0 ## marca do círculo das pedras do canal (Brock)
var _roll := false ## a investida em curso é um rolamento (o sprite gira)
var _roll_a := 0.0
var _dash_reach := 0.0
var _beat_sfx := -1
## Só visual, do PyreMovesArt: px que o corpo sobe (Incêndio, Sol) e se a fúria ainda tinge o corpo (o renascido tem cor própria).
var art_lift := 0.0
var rage_tint := true
var _drawn := false ## integrante com os golpes desenhados (E4_DRAWN)
var _heal_tag := 0 ## marca do golpe que cura quando acerta (Comedor de Sonhos); 0 = nenhum
var _heal_k := 0.0
# Poses na fila (pré-alocadas): tipo, instante do golpe no relógio `_pose_clock`, aviso e direção.
var _pose_kind := PackedInt32Array()
var _pose_at := PackedFloat32Array()
var _pose_tele := PackedFloat32Array()
var _pose_hit := PackedFloat32Array() ## s que o golpe dura (o avanço; no giro, o giro todo)
var _pose_dir := PackedVector2Array()
var _pose_clock := 0.0
var _pose_on := false ## há pose na fila (ou acabou de sair: o sprite ainda precisa voltar)
var _tilt_now := 0.0
var _ghost_at := PackedVector2Array()
var _ghost_t := PackedFloat32Array()
var _ghost_next := 0
var _ghost_wait := 0.0
var _sprite_scale := Vector2.ONE
var _sprite_pos := Vector2.ZERO
# Sinais no corpo (RenderingServer): sob o sprite, dessaturado por cima, enfeites por cima, sobre o jogador e o espelho.
var _rid_under := RID()
var _rid_desat := RID()
var _rid_over := RID()
var _rid_top := RID()
var _rid_mirror := RID()
var _rid_ground := RID()
## Agatha: itens filhos do nó dos perigos (continuam visíveis com o corpo sumido): sombras no chão, cópias-isca
## (pontilhadas), cópias cheias (pele, clones, rastro) e a escuridão do Pesadelo.
var _rid_ag_floor := RID()
var _rid_ag_fake := RID()
var _rid_ag_solid := RID()
var _rid_dark := RID()
var _dark_mat: ShaderMaterial
var _blink_from := Vector2.ZERO ## de onde o corpo sumiu (fumaça)
# Lance: instante (no relógio das poses) em que o corpo sumiu e em que reapareceu, e onde (rajadas de vento).
var _la_hidden := false
var _la_hide_at := -9.0
var _la_show_at := -9.0
var _la_hide_pos := Vector2.ZERO
var _signs_on := false
var _tinted := false
var _posed := false
var _pivoted := false ## sprite simples (sem set_tilt) girado em volta de um pivô: precisa voltar ao lugar
var _fell := false ## sprite deitado (Queda) já posto
var _sprite_y := 0.0


## `dmg_k`: dificuldade × ameaça; `cd_k`: recarga da dificuldade. `color`/`type_ix`: cor dos golpes e tipo (defesa).
## `arena`: só na Liga (os perigos saem cortados no disco e o evento da câmara adia os golpes grandes).
func setup(m: Gyms.Member, dmg_k: float, cd_k: float, color: Color, type_ix: int, arena: GymArena = null) -> void:
	body = get_parent() as Node2D
	member = m
	_dmg_k = dmg_k
	_cd_k = cd_k
	_cd_base = cd_k
	_color = color
	_puff = color.lerp(Color(0.92, 0.9, 0.84), 0.55)
	_type = type_ix
	_base_speed = float(body.get("speed"))
	var cfg := get_node_or_null("/root/RunConfig")
	_fixed_k = float(cfg.call("boss_dmg_mul")) if cfg != null and cfg.has_method("boss_dmg_mul") else 1.0
	kit = not m.kit.is_empty()
	if kit:
		moves = m.kit # só leitura: os golpes do kit são da ficha
	else:
		_roll_moves()
	fired.resize(moves.size())
	_opened.resize(moves.size())
	_opened.fill(1) # a fase 1 não força nada
	beat_at.resize(BEAT_MAX)
	dig_trail.resize(DIG_TRAIL)
	_pose_kind.resize(POSE_CAP)
	_pose_at.resize(POSE_CAP)
	_pose_tele.resize(POSE_CAP)
	_pose_hit.resize(POSE_CAP)
	_pose_dir.resize(POSE_CAP)
	_ghost_at.resize(GHOSTS)
	_ghost_t.resize(GHOSTS)
	_ghost_t.fill(-1.0)
	decoy_at.resize(DECOY_MAX)
	decoy_t.resize(DECOY_MAX)
	decoy_life.resize(DECOY_MAX)
	decoy_kind.resize(DECOY_MAX)
	decoy_ord.resize(DECOY_MAX)
	_beat_sfx = Sfx.shot_id("melee", "fighting")
	_rest = m.every * cd_k * 0.8 # primeiro golpe logo depois de entrar
	if m.bars > 1:
		_update_bars()
	_lane = Node2D.new()
	_lane.name = "DashLane"
	_lane.z_as_relative = false
	_lane.z_index = -2
	_lane.draw.connect(_draw_lane)
	body.add_child(_lane)
	_sprite = body.get_node_or_null("Sprite") as Sprite2D
	hazards = LegendHazards.new()
	hazards.name = "GymHazards"
	hazards.src = m.name
	hazards.type_a = type_ix
	hazards.grab_to = body
	var host: Node = body.get_parent()
	if host != null:
		host.add_child(hazards)
	_arena = arena
	if kit: # só a Liga tem kit: o integrante decide as skins (E4_SKINS) e as de lendário saem tingidas
		for s in Gyms.league.size():
			if Gyms.league[s].team.has(m):
				_stage = s
		if _stage < 0:
			_stage = leader_stage(m)
		hazards.league = true
		hazards.elite_stage = maxi(0, _stage)
		hazards.warm_families = kit_families(m, _stage)
		_drawn = _stage >= 0 and _stage < E4_DRAWN.size() and E4_DRAWN[_stage]
		hazards.echo = E4_ECHO if _drawn else 0.0
		if _stage == PLANT or _stage == FROST:
			hazards.z_index = 5 # por cima da escuridão do Apagão (z 4): o aviso se lê no breu
	_ctx.hazards = hazards
	_ctx.rng = Rng.elite
	_ctx.body = body
	_ctx.tint = color
	if arena != null:
		_ctx.center = arena.center
		_ctx.arena_r = arena.radius - ArenaGrid.RING
		hazards.set_arena(arena.center, arena.radius - ArenaGrid.RING, PackedVector3Array())
	else:
		_ctx.center = body.global_position
		_ctx.arena_r = 352.0


func _exit_tree() -> void:
	if hazards != null and is_instance_valid(hazards):
		hazards.queue_free()
	for rid in [_rid_under, _rid_desat, _rid_over, _rid_top, _rid_mirror, _rid_ground, _rid_ag_floor, _rid_ag_fake, _rid_ag_solid, _rid_dark]:
		if rid.is_valid():
			RenderingServer.free_rid(rid)
	_rid_under = RID()
	_rid_desat = RID()
	_rid_over = RID()
	_rid_top = RID()
	_rid_mirror = RID()
	_rid_ground = RID()
	_rid_ag_floor = RID()
	_rid_ag_fake = RID()
	_rid_ag_solid = RID()
	_rid_dark = RID()


## Sorteia o repertório entre os golpes dos tipos do Pokémon, sem repetir golpe. Com 4 ou mais, o último do ás é `rage_only`.
func _roll_moves() -> void:
	var pool := Gyms.pool_of(member)
	var n := mini(member.slots, pool.size())
	for j in n:
		var k := Rng.elite.randi_range(j, pool.size() - 1)
		var tmp := pool[j]
		pool[j] = pool[k]
		pool[k] = tmp
		var mv := Gyms.Move.new()
		mv.copy_from(pool[j])
		moves.append(mv)
	if member.ace and moves.size() >= 4:
		moves[moves.size() - 1].rage_only = true


func _physics_process(delta: float) -> void:
	if body == null or float(body.get("hp")) <= 0.0:
		if dark_t > 0.0 or dark_wait > 0.0: # caiu: a escuridão e as cópias acabam com ele
			dark_t = 0.0
			dark_wait = 0.0
			decoy_t.fill(0.0)
		_clear_deceit()
		return
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player != null:
			_prev_p = _player.global_position
	if _player == null:
		return
	if member.bars > 1:
		_update_bars()
	elif member.phases > 1:
		_update_phase()
	if member.ace and not angry and float(body.get("hp")) < float(body.get("max_hp")) * (member.rage_at if member.rage_at > 0.0 else Gyms.rage_at):
		_enrage()
	if angry:
		_pulse += delta
		var sprite := body.get_node_or_null("Sprite") as CanvasItem
		if sprite != null:
			sprite.self_modulate = Color.WHITE.lerp(RAGE_TINT, 0.5 + 0.5 * sin(_pulse * 7.0)) if rage_tint else Color.WHITE
	if kit:
		_kit_tick(delta)
		_draw_signs()
	if _dash_phase != 0:
		_dash_tick(delta)
		return
	if kit and (op != OP_IDLE or _busy_t > 0.0):
		return
	_rest -= delta
	if _rest > 0.0 or moves.is_empty():
		return
	if kit:
		_kit_next()
		return
	var i := _pick()
	if i < 0:
		_rest = RETRY
		return
	var mv := moves[i]
	var lvl := _roll_level()
	if _cast(mv, lvl):
		_last = i
		fired[i] += 1
		attacked.emit(mv)
		_rest += member.every * _cd_k * (Gyms.rage_cd_k if angry else 1.0)
	else:
		_rest = RETRY


## Próximo golpe: sorteio sem repetir o último (e sem o `rage_only` antes da fúria).
func _pick() -> int:
	if _fury_next:
		_fury_next = false
		for i in moves.size():
			if moves[i].rage_only:
				return i
	var ok := 0
	for i in moves.size():
		if _usable(i):
			ok += 1
	if ok == 0:
		return -1
	var skip := _last if ok > 1 else -1
	var r := Rng.elite.randi_range(0, ok - (2 if skip >= 0 and _usable(skip) else 1))
	for i in moves.size():
		if not _usable(i) or i == skip:
			continue
		if r == 0:
			return i
		r -= 1
	return -1


func _usable(i: int) -> bool:
	return angry or not moves[i].rage_only


## A cada barra perdida (inclusive dos Pokémon anteriores), cresce a frequência dos golpes.
## A recarga em andamento preserva a fração já cumprida. O tempo de aviso continua intacto.
## Kit: a cadência para em Gyms.bar_cd_cap (o dano segue acumulando) e a fase do Pokémon sobe a cada barra dele.
func _update_bars() -> void:
	var left := ceili(float(body.get("hp")) * float(member.bars) / float(body.get("max_hp")))
	var lost := member.bars_before + member.bars - left
	if lost <= bars_lost:
		return
	bars_lost = lost
	var factor := 1.0 + float(lost) * member.bar_bonus
	var ratio := factor / bar_factor
	_dmg_k *= ratio
	_cd_k /= ratio
	if kit:
		_rest /= minf(factor, Gyms.bar_cd_cap) / minf(bar_factor, Gyms.bar_cd_cap)
		phase = clampi(lost - member.bars_before + 1, 1, 3)
	else:
		_rest /= ratio
	bar_factor = factor


## Multiplicador do nível no dano: o do nível sorteado; num kit de ginásio, o da ficha (`kit_k`).
func _level_k(mv: Gyms.Move, lvl: int) -> float:
	return member.kit_k if mv.kit and member.kit_k > 0.0 else Gyms.lvl_dmg[lvl - 1]


## Ginásio com kit: a fase sobe conforme a vida cai (2 fases: abaixo da metade) e nunca volta.
func _update_phase() -> void:
	var lost := 1.0 - float(body.get("hp")) / float(body.get("max_hp"))
	phase = maxi(phase, clampi(1 + int(lost * float(member.phases)), 1, member.phases))


func _roll_level() -> int:
	if member.bars > 1:
		return Gyms.lvl_dmg.size()
	var r := Gyms.lvl_ace if member.ace else Gyms.lvl_first
	return Rng.elite.randi_range(r.x, r.y)


## Lança `mv` no nível `lvl`. False: fora de alcance (tenta de novo logo).
func _cast(mv: Gyms.Move, lvl: int) -> bool:
	var from := body.global_position - Vector2(0.0, MUZZLE)
	var aim := _player.global_position - from
	if mv.pattern != "dash" and mv.pattern != "burst" and mv.pattern != "rain" and mv.pattern != "mines" and mv.pattern != "vortex" and mv.pattern != "homing" and aim.length_squared() > RANGE_PX * RANGE_PX:
		return false
	if aim.length_squared() < 1.0:
		return false
	last_level = lvl
	if mv.pattern == "dash":
		if body.has_method("play_attack"):
			body.call("play_attack", "Charge", 1.15)
		_dash_mv = mv
		_dash_phase = 1
		_dash_windup = _tele_of(mv, lvl)
		_dash_left = _dash_windup
		_dash_time = _g(mv.act, DASH_TIME * Gyms.lvl_size[lvl - 1], mv.kit)
		_dash_speed = _g(mv.speed, DASH_SPEED, mv.kit)
		_dash_dmg = member.dmg * mv.k * _level_k(mv, lvl) * _dmg_k * _buff_dmg
		_dash_true = Balance.boss_true_frac
		if mv.fixed > 0.0:
			_dash_dmg = mv.fixed * _fixed_k
			_dash_true = 1.0
		_dash_dir = -aim.normalized() if mv.flee else aim.normalized() # `flee`: foge do jogador (Troca de Pele)
		_dash_hit = false
		_dash_drops = 0
		_dash_sk = _skin_of(mv) if mv.kit and mv.leave != Gyms.LEAVE_NONE else 0
		_dash_end = 0
		_dash_w = mv.width * 0.5 if mv.kit else 0.0
		_dash_tmax = _dash_time
		if mv.kit and mv.half > 0.0:
			# Mordida (Gyarados): corre até a boca chegar perto do jogador e a mandíbula (cone curto à frente) fecha na
			# chegada. A distância acompanha o jogador enquanto a mira acompanha; o contato da corrida não fere.
			_bite_aim(aim.length())
			hazards.type_a = _type_index(mv.type)
			var zb := hazards.add_cone(_clamp_arena(body.global_position + _dash_dir * _dash_reach), _dash_dir, mv.half, _g(mv.len, 120.0, true), 0.0, _dash_windup + _dash_time, DASH_END_ACT, _dash_dmg, _color)
			if zb >= 0:
				_tag_seq += 1
				_dash_end = _tag_seq
				hazards.tag[zb] = _dash_end
				hazards.skin[zb] = _skin_of(mv)
			_dash_dmg = 0.0
		elif mv.kit and mv.r > 0.0:
			# Soco no fim da corrida (Sequência Mach): o dano sai do círculo avisado na ponta da pista, que acompanha a mira
			# enquanto ela acompanha; o contato da corrida não fere.
			_dash_reach = _dash_speed * _dash_time * (Gyms.rage_spd_k if angry else 1.0)
			hazards.type_a = _type_index(mv.type)
			var z := hazards.add_circle(_clamp_arena(body.global_position + _dash_dir * _dash_reach), mv.r, 0.0, _dash_windup + _dash_time, DASH_END_ACT, _dash_dmg, _color)
			if z >= 0:
				_tag_seq += 1
				_dash_end = _tag_seq
				hazards.tag[z] = _dash_end
				_face(z)
				hazards.skin[z] = _skin_of(mv)
				if mv.fixed > 0.0:
					hazards.true_k[z] = 1.0
			_dash_dmg = 0.0
		_dash_lane = 0
		# O corpo gira na investida: o Geodude e o Voltorb rolam (Rolamento) e o Starmie vira estrela ninja (Giro Rápido).
		_roll = mv.kit and ((_stage == BROCK and mv.type == "rock") or (_stage == MISTY and mv.type == "normal")
				or (_stage == SURGE and mv.id == "rollout"))
		_roll_a = 0.0
		if _stage >= BROCK and mv.kit and _e4_skin(mv.id) >= 0:
			# Pista desenhada (Rolamento, Jato d'Água, Giro Rápido, as três do Surge): uma linha de dano 0 na faixa por onde o corpo corre; quem fere é o
			# corpo. O desenho do aviso, da corrida e do eco fica com o shader do líder, no lote dos perigos.
			var zl := hazards.add_line(body.global_position, _dash_dir, _dash_speed * _dash_time * (Gyms.rage_spd_k if angry else 1.0),
					float(body.get("radius")) * 2.0, 0.0, _dash_windup, _dash_time, 0.0, _color)
			if zl >= 0:
				_tag_seq += 1
				_dash_lane = _tag_seq
				hazards.tag[zl] = _dash_lane
				hazards.skin[zl] = _e4_skin(mv.id)
				_lane_stop(zl)
		body.set("hold_t", _dash_windup + maxf(_dash_time, _dash_tmax) + 0.1)
		_lane.queue_redraw()
		dashes += 1
		shots += 1
		return true
	if body.has_method("play_attack"):
		body.call("play_attack", "Shoot", 1.3)
	var tele := _tele_of(mv, lvl)
	body.set("hold_t", tele + 0.35) # parado enquanto avisa: o aviso é a deixa do jogador
	_spawn(mv, lvl, from, _buff_dmg, _color)
	shots += 1
	return true


## Aviso do golpe: nos ginásios, o do nível; no kit, o próprio (já no nível 5), com o mínimo da Liga.
func _tele_of(mv: Gyms.Move, lvl: int) -> float:
	if mv.kit:
		return maxf(Gyms.league_tele_min, mv.tele)
	return maxf(Gyms.tele_min, mv.tele * Gyms.lvl_tele[lvl - 1])


## Valor do kit `v` quando o golpe é de kit e o define; senão o padrão `def` do cast (ginásios: sempre o padrão).
static func _g(v: float, def: float, from_kit: bool) -> float:
	return v if from_kit and v > 0.0 else def


## Perigos do padrão de `mv` saindo de `from` e mirados no jogador. `k`: dano × k (clones); `color`: a cor do golpe.
## Kit: a geometria do kit vale sem × tamanho e sem + quantidade do nível (o kit já traz os números finais).
func _spawn(mv: Gyms.Move, lvl: int, from: Vector2, k: float, color: Color) -> void:
	var h := hazards
	h.type_a = _type_index(mv.type) # a defesa por tipo e o visual seguem o tipo do golpe, não o do líder
	var p := _player.global_position
	var aim := p - from
	var d := aim.normalized() if aim.length_squared() > 1.0 else Vector2.RIGHT
	var ang := d.angle()
	var tele := _tele_of(mv, lvl)
	var sz := Gyms.lvl_size[lvl - 1]
	var gs := 1.0 if mv.kit else sz ## escala dos campos de tamanho que vêm do golpe
	var kt := mv.kit
	var n := (mv.n_phase3 if phase >= 3 and mv.n_phase3 > 0 else mv.n) if kt else mv.n + Gyms.lvl_n_add[lvl - 1] + (Gyms.rage_extra if angry else 0) # kit: Meteoro do Dragão na fase 3
	var dmg := member.dmg * mv.k * _level_k(mv, lvl) * _dmg_k * k
	var first := h.count
	match mv.pattern:
		"fan":
			for j in n:
				var off := (float(j) - float(n - 1) * 0.5) * mv.spread
				_mark(h.add_line(from, Vector2.from_angle(ang + off), mv.len, _g(mv.width, mv.w * gs, kt), float(j) * mv.stagger if kt else 0.0, tele, _g(mv.act, ACT, kt), dmg, color), h.type_a)
		"beam":
			var off := mv.offset * _combo_sign if kt else 0.0 # kit: a mira fica `offset` rad ao lado do jogador (tesoura)
			var i := h.add_line(from, d.rotated(off), _g(mv.len, 560.0, kt), _g(mv.width, 34.0 * sz, kt), 0.0, tele, _g(mv.act, 0.35, kt), dmg, color, LegendHazards.F_AIM)
			if i >= 0:
				h.ring0[i] = _g(mv.lock, 0.3, kt) # a mira trava 0,3 s antes
				h.gap_a[i] = off
			_mark(i, h.type_a)
		"cone":
			var off := mv.offset if kt else 0.0 # kit: o cone mira `offset` rad ao lado do jogador (π = para trás: o calcanhar de volta do Chute Giratório)
			var i := h.add_cone(from, d.rotated(off), _g(mv.half, 0.4 * sz, kt), _g(mv.len, 300.0 * sz, kt), 0.0, tele, _g(mv.act, 0.3, kt), dmg, color, LegendHazards.F_AIM)
			if i >= 0:
				h.ring0[i] = _g(mv.lock, 0.25, kt)
				h.gap_a[i] = off
			_mark(i, h.type_a)
		"burst":
			for j in n:
				var at := p if j == 0 else p + Vector2.from_angle(Rng.elite.randf() * TAU) * Rng.elite.randf_range(70.0, 120.0)
				if kt and j == 0 and mv.ahead > 0.0:
					at = from + Vector2(0.0, MUZZLE) + d * mv.ahead # à frente de quem golpeia (Soco de Gelo)
				_mark(h.add_circle(at, mv.r * gs, float(j) * _g(mv.stagger, 0.14, kt), tele, _g(mv.act, ACT, kt), dmg, color), h.type_a)
		"rain":
			var rc := p
			var spread := 170.0
			if kt and mv.in_cage and _cage_r > 0.0:
				rc = _cage_at # dentro da última cela (Tumba de Rochas)
				spread = maxf(0.0, _cage_r - _g(mv.r, 44.0 * sz, kt))
			for j in n:
				var at := rc + Vector2.from_angle(Rng.elite.randf() * TAU) * sqrt(Rng.elite.randf()) * spread
				_mark(h.add_circle(at, _g(mv.r, 44.0 * sz, kt), float(j) * _g(mv.stagger, 0.09, kt), tele, _g(mv.act, ACT, kt), dmg, color), h.type_a)
		"nova":
			# Kit com `offset`: a abertura fica a `offset` rad do eixo do jogador, no lado do golpe (Terremoto, Rasteira).
			var gc := ang + mv.offset * _combo_sign if kt and mv.offset != 0.0 else Rng.elite.randf() * TAU
			_mark(h.add_ring(from, _g(mv.r0, 24.0, kt), _g(mv.r1, 300.0, kt), _g(mv.thick, 28.0 * sz, kt), gc, _g(mv.gap, 0.5, kt), 0.0, tele, _g(mv.act, 0.55, kt), dmg, color), h.type_a)
		"pulse":
			_mark(h.add_circle(from + Vector2(0.0, MUZZLE), mv.r * gs, 0.0, tele, _g(mv.act, 0.3, kt), dmg, color), h.type_a)
		"mines":
			for j in n:
				var at := p + Vector2.from_angle(Rng.elite.randf() * TAU) * sqrt(Rng.elite.randf()) * 130.0
				_mark(h.add_circle(at, mv.r * gs, float(j) * 0.08, tele, mv.life, dmg * 0.5, color, LegendHazards.F_ZONE), h.type_a)
		"vortex":
			var vc := from + Vector2(0.0, MUZZLE) if kt and mv.on_body else p
			var i := h.add_circle(vc, _g(mv.r, 70.0 * sz, kt), 0.0, tele, _g(mv.act, 1.8, kt), dmg * 0.4, color, LegendHazards.F_ZONE | LegendHazards.F_PULL)
			if i >= 0:
				h.thick[i] = _g(mv.pull, 110.0, kt)
			_mark(i, h.type_a)
		"quake":
			var dist := aim.length()
			for j in n:
				var at := from + d * minf(62.0 * float(j + 1), maxf(dist, 62.0))
				_mark(h.add_circle(at, _g(mv.r, 34.0 * sz, kt), float(j) * 0.1, tele, 0.2, dmg, color), h.type_a)
		"spin":
			var turn := 1.5
			if kt and mv.spin != 0.0:
				turn = mv.spin * (1.0 if Rng.elite.randf() < 0.5 else -1.0) # o kit sorteia o sentido
			for j in n:
				var i := h.add_line(from, Vector2.from_angle(ang + TAU * float(j) / float(n)), _g(mv.len, 210.0, kt), _g(mv.width, 24.0 * sz, kt), 0.0, tele, _g(mv.act, 1.5, kt), dmg * 0.6, color, LegendHazards.F_ZONE)
				if i >= 0:
					h.spin[i] = turn
				_mark(i, h.type_a)
		"homing":
			for j in n:
				var off := (float(j) - float(n - 1) * 0.5) * _g(mv.spread, 0.5, kt)
				_mark(h.add_bolt(from, Vector2.from_angle(ang + off) * _g(mv.speed, 140.0, kt), _g(mv.r, 12.0 * sz, kt), float(j) * 0.2, tele, _g(mv.life, 2.6, kt), dmg, color, LegendHazards.F_HOME), h.type_a)
	var e4 := _e4_skin(mv.id) if kt else -1
	if e4 >= 0:
		for j in range(first, h.count):
			h.skin[j] = e4 # a skin do integrante (também nas imagens do Espelho)


## Índice do tipo `t` em Journal.types (o mesmo que o GymBattle usa para o tipo do líder); `_type` se o diário não existir.
func _type_index(t: String) -> int:
	var journal := get_node_or_null("/root/Journal")
	if journal == null:
		return _type
	return (journal.get("types") as Array).find(t)


## Marca o visual do perigo `i`: o estilo do tipo `ty` (índice em Journal.types; -1 = o tipo do Pokémon) em
## shaders/gym_hazard.gdshader. Sem tipo conhecido, o básico.
func _mark(i: int, ty := -1) -> void:
	if i < 0:
		return
	var t := ty if ty >= 0 else _type
	hazards.skin[i] = LegendHazards.SK_GYM0 + t if t >= 0 and t < LegendHazards.GYM_TYPES else LegendHazards.SK_BASIC


## Repete o golpe `mv` (no nível do último lançamento) saindo de `from`, com o dano × `k` e a cor `color` (os clones de
## fumaça da arena de Veneno). A investida não se repete.
func mimic(from: Vector2, mv: Gyms.Move, k: float, color: Color) -> void:
	if mv.pattern == "dash" or _player == null or hazards == null or last_level < 1:
		return
	var first := hazards.count
	_spawn(mv, last_level, from, k, color)
	if mv.kit: # o clone usa o mesmo desenho do golpe verdadeiro
		for h in range(first, hazards.count):
			hazards.skin[h] = _skin_of(mv)
		if _stage == KOGA:
			_koga_dress(first, mv, from + Vector2(0.0, MUZZLE)) # o desenho nasce no clone, como nasce no verdadeiro
		elif _stage == SABRINA:
			_sabrina_dress(first, mv, from) # o desenho nasce na imagem do Espelho (`from` é o pé dela)
	mimic_shots += 1


## Anel avisado de `n` ... saindo de `from`, com o dano `dmg` dos dados × `_dmg_k` (o Dugtrio saindo do buraco). Conta em `shots`.
func ring_at(from: Vector2, _n: int, dmg: float) -> void:
	if hazards == null:
		return
	_mark(hazards.add_ring(from, 24.0, 300.0, 30.0, Rng.elite.randf() * TAU, 0.5, 0.0, 0.5, 0.55, dmg * _dmg_k, _color))
	shots += 1


## Em investida agora (o aviso ou a corrida)? A arena não interrompe (o Dugtrio só cava parado).
func dashing() -> bool:
	return _dash_phase != 0


func _dash_tick(delta: float) -> void:
	_dash_left -= delta
	if _dash_phase == 1:
		# Aviso: a linha no chão acompanha o jogador até o último terço.
		if _dash_left > _dash_windup * 0.35:
			var aim := _player.global_position - body.global_position
			if aim.length_squared() > 1.0:
				_dash_dir = -aim.normalized() if _dash_mv.flee else aim.normalized()
				if _dash_end != 0 and _dash_mv.half > 0.0:
					_bite_aim(aim.length())
					var at := _clamp_arena(body.global_position + _dash_dir * _dash_reach)
					for h in hazards.count: # a mandíbula vai com a mira e a corrida
						if hazards.tag[h] == _dash_end:
							hazards.pos[h] = at
							hazards.dir[h] = _dash_dir
							hazards.tele[h] = _dash_windup + _dash_time
				elif _dash_end != 0:
					_move_tagged(_dash_end, _clamp_arena(body.global_position + _dash_dir * _dash_reach))
				if _dash_lane != 0:
					for h in hazards.count: # a pista desenhada vai com a mira
						if hazards.tag[h] == _dash_lane:
							hazards.dir[h] = _dash_dir
							_lane_stop(h)
		_lane.queue_redraw()
		if _dash_left <= 0.0:
			_dash_phase = 2
			_dash_left = _dash_time
			Parts.burst(get_tree(), Parts.DUST, body.global_position, 3, 90.0, _dash_dir.angle() + PI, 1.2, Color(0.8, 0.74, 0.6), 12.0, 0.45)
		return
	var spd := _dash_speed * (Gyms.rage_spd_k if angry else 1.0)
	var step := Wild.free_step(body.global_position, _dash_dir, spd, false, delta) # respeita a arena (ArenaGrid)
	if step == Vector2.ZERO:
		_dash_left = 0.0
	body.global_position += step
	if _hits_pillar(false):
		_dash_left = 0.0
	if _dash_end != 0 and _drawn:
		for h in hazards.count: # o soco na ponta sabe a que distância o corpo vem (a luva vem na mão)
			if hazards.tag[h] == _dash_end:
				_face(h)
	if _dash_mv.kit and _dash_mv.leave != Gyms.LEAVE_NONE and _dash_drops < _dash_mv.leave_n:
		# Rastro (Deslize Glacial): uma poça a cada fatia da corrida, no meio dela.
		var every := _dash_time / float(_dash_mv.leave_n)
		if _dash_time - _dash_left >= every * (float(_dash_drops) + 0.5):
			_dash_drops += 1
			_leave_at(body.global_position, _dash_mv.leave, _dash_mv.leave_r, 0.0, _dash_mv.leave_life, _dash_dmg * _dash_mv.leave_k, _dash_sk)
	if _dash_dmg > 0.0 and not _dash_hit and not bool(_player.get("down")):
		var reach := maxf(float(body.get("radius")), _dash_w) + PLAYER_R # asas abertas: a faixa toda fere
		if body.global_position.distance_squared_to(_player.global_position) < reach * reach:
			_dash_hit = true
			_player.call("hurt", _dash_dmg, member.name, int(body.get("side")), _type, -1, _dash_true)
			Cam.kick_in(get_tree(), 1.2)
	if _dash_left <= 0.0:
		_dash_phase = 0
		body.set("hold_t", 0.0)
		_lane.queue_redraw()


## Mordida: a corrida para BITE_GAP px antes do jogador a `dist` px (entre BITE_MIN e o máximo do golpe).
func _bite_aim(dist: float) -> void:
	var spd := _dash_speed * (Gyms.rage_spd_k if angry else 1.0)
	_dash_reach = clampf(dist - BITE_GAP, BITE_MIN, spd * _dash_tmax)
	_dash_time = _dash_reach / maxf(spd, 1.0)


## Ilhas Espuma: a pista desenhada para na muralha de pé (`thick` da linha; 0 = livre). Só o desenho lê.
func _lane_stop(h: int) -> void:
	if _stage == FROST and _arena != null and _arena.mechanic != null:
		hazards.thick[h] = float(_arena.mechanic.call("lane_stop", hazards.pos[h], hazards.dir[h], hazards.reach[h], float(body.get("radius"))))


## Investida ou pouso (`landed`) na arena da Usina: a mecânica diz se o corpo bateu num pilar carregado. Se bateu, o golpe
## acaba ali e ele fica Exposto por esse tempo.
func _hits_pillar(landed: bool) -> bool:
	if _arena == null or _arena.mechanic == null or not _arena.mechanic.has_method("strike_pillar"):
		return false
	var secs := float(_arena.mechanic.call("strike_pillar", body.global_position, float(body.get("radius")), landed))
	if secs <= 0.0:
		return false
	knocks += 1
	_knock_s = secs
	_busy_t = 0.01
	if _stage == FROST and _dash_lane != 0:
		for h in hazards.count: # a pista acaba onde ele bateu: o resto dela não acontece
			if hazards.tag[h] == _dash_lane:
				hazards.thick[h] = maxf(8.0, hazards.pos[h].distance_to(body.global_position))
		_expire_tag(_dash_lane)
	Cam.kick_in(get_tree(), 2.0)
	return true


func _enrage() -> void:
	angry = true
	_fury_next = true
	body.set("speed", _base_speed * Gyms.rage_spd_k * _spd_buff)
	Parts.burst(get_tree(), Parts.EMBER, body.global_position - Vector2(0, 20), 16, 140.0, -PI * 0.5, TAU, Color(1.0, 0.45, 0.25), 3.0, 0.8)
	Cam.kick_in(get_tree(), 1.6)
	enraged.emit()


## Pista da investida (aviso) em pixel art: dois trilhos tracejados que correm para a frente na grade de arte (PX = 2), a
## frente do tempo no eixo e a ponta em seta. Kit: as cores do integrante; ginásios: o vermelho de antes.
func _draw_lane() -> void:
	if _dash_phase != 1 or _dash_mv == null:
		return
	if _dash_mv.flee and _dash_dmg <= 0.0:
		return # fuga que não fere (Troca de Pele): sem pista, o que se vê é o que fere
	if _dash_lane != 0:
		return # a pista é desenhada pelo shader do líder (linha de dano 0 nos perigos)
	var len := _dash_speed * _dash_time * (Gyms.rage_spd_k if angry else 1.0)
	var u := clampf(1.0 - _dash_left / maxf(0.01, _dash_windup), 0.0, 1.0)
	var hw := maxf(float(body.get("radius")), _dash_w) # Ataque de Asa: os trilhos na ponta das asas
	var ink := _sign_ink() if kit else Color(0.24, 0.05, 0.04)
	var mid := _color if kit else Color(1.0, 0.4, 0.3)
	var light := _sign_light() if kit else Color(1.0, 0.82, 0.72)
	var fr := _sign_frame()
	var side := _dash_dir.orthogonal() * hw
	var steps := int(len / 2.0)
	for i in steps:
		var at := _dash_dir * (float(i) * 2.0)
		if posmod(i - fr, 6) < 4:
			var c := ink if posmod(i - fr, 6) < 1 else mid
			_lane_px(at + side, c)
			_lane_px(at - side, c)
		if float(i) <= float(steps) * u and i % 3 != 2:
			_lane_px(at, light)
	for j in range(-4, 5):
		_lane_px(_dash_dir * (len - absf(float(j)) * 2.0) + _dash_dir.orthogonal() * float(j) * 2.0, light if u > 0.72 and fr % 2 == 0 else mid)
	if _stage == AGATHA and _dash_mv.type == "poison":
		# Bote (Arbok): a boca da cobra na ponta da pista, aberta; fecha piscando quando vai sair.
		var shut := u > 0.72 and fr % 2 == 0
		var tip := ((body.global_position + _dash_dir * (len + 14.0)) / 2.0).floor() * 2.0 - body.global_position
		_lane.draw_set_transform(tip, _dash_dir.angle(), Vector2(1.0, -1.0 if _dash_dir.x < 0.0 else 1.0))
		_lane.draw_texture_rect_region(AG_SIGNS, Rect2(-AG_CELL, -AG_CELL, AG_CELL * 2.0, AG_CELL * 2.0),
				Rect2(float(AG_JAW + (1 if shut else 0)) * AG_CELL - 8.0 * AG_CELL, AG_CELL, AG_CELL, AG_CELL))
		_lane.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _stage == LANCE and _dash_mv.type == "dragon":
		# Ultraje: as garras na ponta da pista, finas; engrossam piscando quando vai sair.
		var hot := u > 0.6 and fr % 2 == 0
		var tip := ((body.global_position + _dash_dir * (len - 18.0)) / 2.0).floor() * 2.0 - body.global_position
		_lane.draw_set_transform(tip, _dash_dir.angle(), Vector2.ONE)
		_lane.draw_texture_rect_region(LA_SIGNS, Rect2(-32.0, -32.0, 64.0, 64.0),
				Rect2(float((LA_CLAW + (1 if hot else 0)) % 8) * 32.0, float((LA_CLAW + (1 if hot else 0)) / 8) * 32.0, 32.0, 32.0))
		_lane.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if kit and member.rule != null and member.rule.beat_pips:
		# Ritmo (Bruno): linhas de velocidade de 1 pixel de arte entre os trilhos, traços de 4 que correm 2 por quadro.
		var lanes := int(hw / 2.0) - 2
		for l in range(-lanes, lanes + 1, 3):
			if l == 0:
				continue
			var ph := posmod(l * 7, 11)
			var o := _dash_dir.orthogonal() * float(l) * 2.0
			for i in steps:
				if posmod(i - fr * 2 + ph, 11) < 4:
					_lane_px(_dash_dir * (float(i) * 2.0) + o, light if posmod(i - fr * 2 + ph, 11) == 3 else mid)


## Um pixel de arte da pista no ponto `local` do corpo, preso à grade do mundo.
func _lane_px(local: Vector2, c: Color) -> void:
	var g := ((body.global_position + local) / 2.0).floor() * 2.0
	_lane.draw_rect(Rect2(g - body.global_position, Vector2(2.0, 2.0)), c)


# --- Sinais no corpo (fatia E1v): RenderingServer, sem nó novo; só desenham com algo a mostrar ---

## Materiais de shaders/elite_body_sign.gdshader: 0 silhueta (guarda), 1 dessaturado (Exposto), 2 pontilhado (Espelho),
## 3 cópia-isca (pontilhado na densidade do alfa, sem tinta) e 4 cópia cheia tingida (pele, clone, rastro; Agatha).
## Compartilhados; GymBattle aquece no cartão de apresentação.
static func sign_materials() -> Array[ShaderMaterial]:
	if _sign_mats.is_empty():
		for mode in 5:
			var m := ShaderMaterial.new()
			m.shader = SIGN_SHADER
			m.set_shader_parameter("mode", mode)
			_sign_mats.append(m)
		# 5: a escuridão do Pesadelo (outro shader; entra aqui para aquecer junto no cartão)
		var dark := ShaderMaterial.new()
		dark.shader = AG_DARK_SHADER
		_sign_mats.append(dark)
	return _sign_mats


func _sign_frame() -> int:
	return int(float(Engine.get_physics_frames()) / float(Engine.physics_ticks_per_second) * SIGN_FPS)


## Contorno do integrante (a cor do golpe bem escura e fria) e o brilho (a cor puxada para o branco).
func _sign_ink() -> Color:
	return Color(_color.r * 0.08 + 0.02, _color.g * 0.08 + 0.05, _color.b * 0.14 + 0.06)


func _sign_light() -> Color:
	return _color.lerp(Color.WHITE, 0.75)


func _sign_item(parent: RID, z: int, mat: Material) -> RID:
	var it := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(it, parent)
	RenderingServer.canvas_item_set_z_index(it, z)
	if mat != null:
		RenderingServer.canvas_item_set_material(it, mat.get_rid())
	return it


func _ensure_sign_items() -> void:
	if _rid_under.is_valid():
		return
	var mats := sign_materials()
	var bi := body.get_canvas_item()
	# Silhueta e dessaturado são filhos do próprio sprite (coordenadas dele): a silhueta atrás dele, o cinza na frente.
	var si := _sprite.get_canvas_item() if _sprite != null else bi
	_rid_under = _sign_item(si, 0, mats[0])
	RenderingServer.canvas_item_set_draw_behind_parent(_rid_under, true)
	_rid_desat = _sign_item(si, 0, mats[1])
	_rid_over = _sign_item(bi, 1, null)
	_rid_ground = _sign_item(_lane.get_canvas_item(), 0, null)
	_rid_top = _sign_item(hazards.get_canvas_item(), 1, null)
	_rid_mirror = _sign_item(_lane.get_canvas_item(), 0, mats[2])
	if _stage == AGATHA:
		var hi := hazards.get_canvas_item()
		_rid_ag_floor = _sign_item(hi, -5, null)
		_rid_ag_solid = _sign_item(hi, -5, mats[4])
		_rid_ag_fake = _sign_item(hi, -5, mats[3])
		_dark_mat = mats[5]
		_rid_dark = _sign_item(hi, -1, _dark_mat)
		for rid in [_rid_ag_floor, _rid_top]:
			RenderingServer.canvas_item_set_default_texture_filter(rid, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	if _stage == LANCE:
		for rid in [_rid_over, _rid_ground, _rid_top]:
			RenderingServer.canvas_item_set_default_texture_filter(rid, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_NEAREST)
	if _sprite != null:
		_sprite_y = _sprite.position.y
		_sprite_scale = _sprite.scale
		_sprite_pos = _sprite.position


## Quadro de rect do sprite: região (PmdSprite) ou quadro da folha (Sprite2D com hframes).
func _sprite_src() -> Rect2:
	if _sprite.region_enabled:
		return _sprite.region_rect
	var fs := _sprite.texture.get_size() / Vector2(_sprite.hframes, _sprite.vframes)
	return Rect2(Vector2(_sprite.frame_coords) * fs, fs)


## Um pixel de arte (PX = 2) no ponto `local` do corpo, preso à grade do mundo.
func _sign_px(rid: RID, local: Vector2, c: Color) -> void:
	var g := ((body.global_position + local) / 2.0).floor() * 2.0
	RenderingServer.canvas_item_add_rect(rid, Rect2(g - body.global_position, Vector2(2.0, 2.0)), c)


## Sinais do kit por quadro: guarda (borda clara), canal (tinta e anel de partículas), Exposto (estrelas e dessaturado),
## concha rachada, arco do salto com sombra, imagens do Espelho e flocos de Frio sobre o jogador. Limpa e redesenha só
## enquanto algo aparece.
func _draw_signs() -> void:
	var flying := op == OP_AIR and _op_fly
	var digging := op == OP_AIR and _op_mv != null and _op_mv.cast == Gyms.C_BURROW
	var want := frost > 0 or op == OP_GUARD or op == OP_RECOVER or op == OP_CHANNEL or flying or _mirror_t > 0.0 \
			or _taken_base > 1.0 or beat_n > 0 or fallen or digging or buff_stacks > 0 or (_drawn and (_pose_on or _dash_phase != 0)) \
			or _stage == AGATHA or (_stage == LANCE and (op != OP_IDLE or _cur >= 0 or _pose_clock - _la_show_at < LA_GUST_S))
	if not want and not _signs_on and not _tinted and not _posed and not _fell and _tilt_now == 0.0:
		return
	_ensure_sign_items()
	RenderingServer.canvas_item_clear(_rid_under)
	RenderingServer.canvas_item_clear(_rid_desat)
	RenderingServer.canvas_item_clear(_rid_over)
	RenderingServer.canvas_item_clear(_rid_top)
	RenderingServer.canvas_item_clear(_rid_mirror)
	RenderingServer.canvas_item_clear(_rid_ground)
	if _stage == AGATHA:
		_draw_deceit(_sign_frame())
	_signs_on = want
	var fr := _sign_frame()
	var has_spr := _sprite != null and _sprite.texture != null
	# Canal: a tinta pulsa em degraus (a fúria, que também tinge, tem prioridade).
	if op == OP_CHANNEL and has_spr and not angry:
		var tri := absf(float(fr % 8) - 4.0) / 4.0
		_sprite.self_modulate = Color.WHITE.lerp(_color, 0.2 + 0.45 * tri)
		_tinted = true
	elif _tinted:
		_tinted = false
		if has_spr and not angry:
			_sprite.self_modulate = Color.WHITE
	# Salto: o sprite sobe num arco (degraus de 2 px) e a sombra fica no chão.
	var hgt := 0.0
	if flying:
		var lock := _g(_op_mv.lock, 0.35, true)
		var k := clampf(1.0 - _op_t / maxf(lock, 0.01), 0.0, 1.0)
		hgt = floorf(sin(PI * k) * LEAP_H / 2.0) * 2.0
	# Cavar (entrada `sink`, corpo ainda visível): afunda em degraus, achatado e mais largo.
	var sink := 0.0
	if digging and body.visible and _op_mv.sink > 0.0:
		sink = floorf(clampf(1.0 - (_op_t - _op_hide) / _op_mv.sink, 0.0, 1.0) * 6.0) / 6.0
	var p_off := Vector2.ZERO
	var p_sq := Vector2.ONE
	var p_tilt := 0.0
	var p_pivot := Vector2.ZERO
	if flying:
		p_off = Vector2(0.0, -hgt)
		if _drawn: # voadora: o corpo deita para o lado do pouso
			p_tilt = 0.55 * signf(_op_land.x - _op_from.x)
	elif sink > 0.0:
		p_off = Vector2(0.0, floorf(sink * 4.0) * 2.0)
		p_sq = Vector2(1.0 + 0.2 * sink, 1.0 - 0.45 * sink)
	elif _drawn:
		_pose_now(fr)
		p_off = _po_off
		p_sq = _po_sq
		p_tilt = _po_tilt
		p_pivot = _po_pivot
	var hover := 0.0
	if _stage == LANCE:
		hover = _la_hover(fr)
		p_off.y -= hover
		if op == OP_RECOVER and _op_mv != null and (_op_mv.recharge or _op_mv.dazed):
			if _op_mv.recharge:
				# Recarga: curvado para a frente, ofegando (a janela de punição)
				p_sq = Vector2(1.06, 0.9) if fr % 8 < 4 else Vector2(1.04, 0.93)
				p_tilt = 0.2 * _la_face
				p_off = Vector2(0.0, 2.0)
			else:
				# Cambaleio do Ultraje: balança de um lado para o outro, tonto
				var sway := float(LA_SWAY[(fr / 2) % 8])
				p_off = Vector2(sway * 2.0, 0.0)
				p_tilt = sway * 0.09
		elif op == OP_CHANNEL:
			# Dança do Dragão: passo para um lado e para o outro, o corpo ondulando
			var step := float(LA_SWAY[(fr / 2) % 8])
			p_off = Vector2(step * 4.0, -2.0 if fr % 4 < 2 else 0.0)
			p_tilt = step * 0.07
			p_sq = Vector2(1.0 - 0.03 * absf(step), 1.0 + 0.04 * absf(step))
	if fallen:
		# Queda do Chute Alto: deitado de lado (giro de 90° nos pés) até levantar.
		p_tilt = PI * 0.5
		p_off = Vector2.ZERO
		p_sq = Vector2.ONE
	var posing := p_off != Vector2.ZERO or p_sq != Vector2.ONE
	if has_spr and (posing or _posed):
		if _sprite.has_method("set_pose"):
			_sprite.call("set_pose", p_off, p_sq)
		else:
			_sprite.position = _sprite_pos + p_off
			_sprite.scale = _sprite_scale * p_sq
		_posed = posing
	if has_spr and p_tilt != _tilt_now:
		_tilt_now = p_tilt
		_fell = fallen
		if _sprite.has_method("set_tilt"):
			_sprite.call("set_tilt", p_tilt, p_pivot)
		else:
			_sprite.rotation = p_tilt
			if p_pivot != Vector2.ZERO or _pivoted:
				# gira em volta de `p_pivot` (rolamento); ao voltar, o sprite retoma o lugar
				_pivoted = p_pivot != Vector2.ZERO
				_sprite.position = p_pivot + (_sprite_pos + p_off - p_pivot).rotated(p_tilt)
	if not want:
		return
	var ink := _sign_ink()
	var light := _sign_light()
	var rad := float(body.get("radius")) if body.get("radius") != null else 20.0
	if beat_n > 0:
		_draw_beats(rad, fr, ink, light)
	if digging:
		_draw_dig(rad, sink, fr, ink, light)
	if flying:
		var rx := rad * (1.0 - 0.35 * hgt / LEAP_H)
		var ry := rx * 0.36
		var iy := -int(ry / 2.0)
		while float(iy) * 2.0 <= ry:
			var y := float(iy) * 2.0
			var w := rx * sqrt(maxf(0.0, 1.0 - y * y / (ry * ry)))
			var ix := -int(w / 2.0)
			while float(ix) * 2.0 <= w:
				if posmod(ix + iy * 3, 4) == 0 or absf(absf(float(ix) * 2.0) - w) < 2.0:
					_sign_px(_rid_ground, Vector2(float(ix) * 2.0, y), Color(ink, 0.7))
				ix += 1
			iy += 1
	if _stage == LANCE:
		_draw_sky(fr, rad, hover)
	if not has_spr:
		_draw_frost(fr)
		return
	var t := _sprite.transform
	var rect := _sprite.get_rect()
	var src := _sprite_src()
	var tex := _sprite.texture.get_rid()
	# Guarda: borda clara de 1 pixel de arte (a silhueta deslocada para os 4 lados, uma falha que corre).
	if op == OP_GUARD:
		for k in 4:
			if (fr + k) % 4 == 0:
				continue
			var off := Vector2(2.0, 0.0).rotated(PI * 0.5 * float(k)) / _sprite.scale # 1 pixel de arte do mundo
			RenderingServer.canvas_item_add_texture_rect_region(_rid_under, Rect2(rect.position + off, rect.size), tex, src, light)
	var top := (t * rect.position).y
	var cx := (t * rect.get_center()).x
	# Exposto: o sprite levemente dessaturado e 3 estrelas de 3×3 orbitando a cabeça.
	if op == OP_RECOVER:
		if _stage != PYRE: # as asas apagadas já trocam a cor do corpo inteiro
			RenderingServer.canvas_item_add_texture_rect_region(_rid_desat, rect, tex, src, Color(1.0, 1.0, 1.0, 0.6))
		var orb := maxf(14.0, absf(rect.size.x * t.get_scale().x) * 0.3)
		var stars := 3
		var head := Vector2(cx, top + 2.0)
		if fallen:
			# Caído: a cabeça fica de lado (topo do sprite girado), 4 estrelas numa órbita mais larga e mais rápida.
			head = t * Vector2(rect.get_center().x, rect.position.y) + Vector2(0.0, -4.0)
			orb *= 1.4
			stars = 4
		if _stage == LANCE and _op_mv != null and _op_mv.dazed:
			# Cambaleio (fim do Ultraje): duas espirais tontas girando em volta da cabeça, no lugar das estrelas
			stars = 0
			for k in 2:
				var an := TAU * (float(fr % 16) / 16.0 + float(k) * 0.5)
				_la_sign(_rid_over, body.global_position, body.global_position + head + Vector2(cos(an) * orb * 1.3, sin(an) * orb * 0.4 - 6.0), LA_DIZZY + ((fr / 2 + k) % 2))
		elif _stage == LANCE and _op_mv != null and _op_mv.recharge:
			# Recarga (depois de um Hiper-raio): fumaça de pixel subindo da boca, três nuvens em fila
			for k in 3:
				var ph := (fr + k * 4) % 12
				var at := head + Vector2((float(k) - 1.0) * 14.0 + _la_face * 6.0, 2.0 - float(ph) * 4.0)
				_la_sign(_rid_over, body.global_position, body.global_position + at, LA_SMOKE + ph / 3)
		for k in stars:
			var an := TAU * (float(fr % 12) / 12.0 * (1.5 if fallen else 1.0) + float(k) / float(stars))
			var c := head + Vector2(cos(an) * orb, sin(an) * orb * 0.3)
			var col := STAR_COL if sin(an) > -0.3 else STAR_COL.darkened(0.35)
			_sign_px(_rid_over, c + Vector2(2.0, 2.0), STAR_INK)
			_sign_px(_rid_over, c, Color.WHITE)
			_sign_px(_rid_over, c + Vector2(-2.0, 0.0), col)
			_sign_px(_rid_over, c + Vector2(2.0, 0.0), col)
			_sign_px(_rid_over, c + Vector2(0.0, -2.0), col)
			_sign_px(_rid_over, c + Vector2(0.0, 2.0), col)
	# Canal: anel de partículas de pixel que fecha nos pés, metade subindo.
	if op == OP_CHANNEL:
		var secs := maxf(_g(_op_mv.channel_secs, _op_mv.tele, true), 0.01)
		var prog := clampf(1.0 - _op_t / secs, 0.0, 1.0)
		var rx := maxf(rad * 1.6, 34.0) * (1.0 - 0.4 * prog)
		for k in 16:
			var an := TAU * (float(k) / 16.0 + float(fr) / 36.0)
			var p := Vector2(cos(an) * rx, sin(an) * rx * 0.38 - 2.0)
			if k % 2 == 1:
				p.y -= float((fr + k) % 6) * 2.0
			_sign_px(_rid_over, p + Vector2(0.0, 2.0), ink)
			_sign_px(_rid_over, p, light if k % 3 == 0 else _color)
			if k % 4 == 0:
				_sign_px(_rid_over, p + Vector2(2.0, 0.0), light)
	if _stage == LANCE:
		# Dança do Dragão: quatro chamas azuis de dragão sobem girando em volta do corpo durante o canal, e cada acúmulo
		# vira uma chama acesa sobre a cabeça.
		if op == OP_CHANNEL:
			for k in 4:
				var an := TAU * (float(k) / 4.0 + float(fr) / 24.0)
				_la_sign(_rid_over, body.global_position, body.global_position + Vector2(cos(an) * maxf(rad * 1.6, 38.0), sin(an) * maxf(rad * 0.6, 14.0) - 12.0 - float((fr + k * 3) % 6) * 2.0), LA_AURA + (fr / 2 + k) % 2)
		for k in buff_stacks:
			_la_sign(_rid_over, body.global_position, body.global_position + Vector2(cx + (float(k) - float(buff_stacks - 1) * 0.5) * 16.0, top - 14.0 - (2.0 if (fr / 3 + k) % 2 == 0 else 0.0)), LA_AURA + (fr / 3 + k) % 2)
	# Fortalecer: uma divisa "^" por acúmulo sobre a cabeça, enquanto durar.
	if buff_stacks > 0 and _stage != LANCE:
		for k in buff_stacks:
			var c := Vector2(cx + (float(k) - float(buff_stacks - 1) * 0.5) * 10.0, top - 8.0)
			for q in BUFF_PX:
				_sign_px(_rid_over, c + Vector2(q.x * 2.0, q.y * 2.0 + 2.0), ink)
			for q in BUFF_PX:
				_sign_px(_rid_over, c + Vector2(q.x, q.y) * 2.0, light if q.y < 0 else _color)
	# Concha rachada (Quebra-Concha): trinca escura com borda clara sobre o sprite até ele cair.
	if _taken_base > 1.0:
		_crack(CRACK_A, t, rect, ink, light)
		_crack(CRACK_B, t, rect, ink, light)
	# Espelho: as duas imagens com o quadro atual do sprite, pontilhadas e tingidas.
	if _mirror_t > 0.0:
		for k in 2:
			var xf := Transform2D(t.x, t.y, _lane.to_local(_mirror_a if k == 0 else _mirror_b) + t.origin)
			RenderingServer.canvas_item_add_set_transform(_rid_mirror, xf)
			RenderingServer.canvas_item_add_texture_rect_region(_rid_mirror, rect, tex, src, MIRROR_TINT)
	# Cópias residuais (§17): o quadro atual do sprite onde o corpo esteve há pouco, pontilhado e tingido.
	if _drawn:
		# Agatha: silhueta roxa cheia (pontilhado ali quer dizer isca), no item das cópias cheias.
		var trail := _rid_ag_solid if _stage == AGATHA else _rid_mirror
		var base := hazards.to_local(Vector2.ZERO) if _stage == AGATHA else _lane.to_local(Vector2.ZERO)
		for k in GHOSTS:
			if _ghost_t[k] < 0.0:
				continue
			var age := _pose_clock - _ghost_t[k]
			if age > GHOST_S:
				_ghost_t[k] = -1.0
				continue
			var xf := Transform2D(t.x, t.y, base + _ghost_at[k] + t.origin)
			RenderingServer.canvas_item_add_set_transform(trail, xf)
			var ghost_col := AG_TRAIL_TINT if _stage == AGATHA else Color(light, 1.0 - age / GHOST_S)
			if _stage == LANCE and _dash_mv != null and _dash_mv.type == "dragon":
				ghost_col = Color(LA_RAGE_TINT, 1.0 - age / GHOST_S) # Ultraje: o rastro em brasa
			RenderingServer.canvas_item_add_texture_rect_region(trail, rect, tex, src, ghost_col)
		RenderingServer.canvas_item_add_set_transform(trail, Transform2D.IDENTITY)
		if _po_glow > 0.0:
			_draw_glow(_po_glow_at, _po_glow, fr, ink, light)
	_draw_frost(fr)


# --- Lance (fatia E4v): sinais do céu no corpo ---

var _la_face := 1.0 ## lado (±1) para onde o último golpe apontou (a Recarga curva o corpo para lá)

## Um sinal (célula `cell` de LA_SIGNS, 64 px de mundo) centrado em `at` (mundo), preso à grade de arte, num item cuja
## origem está em `origin` (mundo): o corpo ou o nó dos perigos.
func _la_sign(rid: RID, origin: Vector2, at: Vector2, cell: int, tint := Color.WHITE) -> void:
	var g := (at / 2.0).floor() * 2.0 - origin - Vector2(32.0, 32.0)
	RenderingServer.canvas_item_add_texture_rect_region(rid, Rect2(g, Vector2(64.0, 64.0)), LA_SIGNS.get_rid(),
			Rect2(float(cell % 8) * 32.0, float(cell / 8) * 32.0, 32.0, 32.0), tint)


## Voando agora (Ataque de Asa: aviso e corrida; Hiper-raio Aéreo: da chegada à borda até o fim do feixe)? Quanto o corpo
## sobe (px, em degraus, com um balanço de 2 px).
func _la_hover(fr: int) -> float:
	var up := false
	if _dash_phase != 0 and _dash_w > 0.0:
		up = true
	elif _cur >= 0 and moves[_cur].cast == Gyms.C_BLINK and op != OP_BLINK and op != OP_RECOVER and body.visible:
		up = true
	if not up:
		return 0.0
	return LA_HOVER + (2.0 if fr % 6 < 3 else 0.0)


## Sinais do Lance por quadro: a sombra no chão de quem voa, as asas enormes do Ataque de Asa (recolhidas no aviso,
## abertas na corrida, do tamanho da faixa que fere), as garras à frente do corpo no Ultraje e as nuvens de vento onde o
## corpo sumiu (Mergulho, Hiper-raio Aéreo, Velocidade Extrema) e onde reaparece.
func _draw_sky(fr: int, rad: float, hover: float) -> void:
	var at := body.global_position
	var lane_o := at # o item do chão é filho da pista, que fica na origem do corpo
	var hidden := not body.visible
	if hidden != _la_hidden:
		_la_hidden = hidden
		if hidden:
			_la_hide_at = _pose_clock
			_la_hide_pos = _blink_from if op == OP_BLINK else at
		else:
			_la_show_at = _pose_clock
	var mid := Vector2(0.0, -rad * 0.9)
	var gone := _pose_clock - _la_hide_at
	if hidden and gone < LA_GUST_S:
		_la_sign(_rid_top, hazards.global_position, _la_hide_pos + mid, LA_SMOKE + 1 + clampi(int(gone / LA_GUST_S * 3.0), 0, 2), LA_GUST_TINT)
	if hidden and op == OP_BLINK and _op_mv != null and _op_mv.cast == Gyms.C_BLINK:
		# Hiper-raio Aéreo: a rajada e a sombra já estão na borda onde ele vai aparecer
		_la_sign(_rid_top, hazards.global_position, blink_to + mid - Vector2(0.0, LA_HOVER), LA_SMOKE + 3 - clampi(int(gone / BLINK_S * 3.0), 0, 2), LA_GUST_TINT)
	var back := _pose_clock - _la_show_at
	if not hidden and back < LA_GUST_S and back >= 0.0:
		_la_sign(_rid_top, hazards.global_position, at + mid, LA_SMOKE + 1 + clampi(int(back / LA_GUST_S * 3.0), 0, 2), LA_GUST_TINT)
	if hidden:
		return
	if hover > 0.0:
		# a sombra elíptica fica no chão enquanto o corpo sobe
		var k := 1 if rad < 30.0 else 2
		var g := ((at + Vector2(0.0, 4.0)) / 2.0).floor() * 2.0 - lane_o - Vector2(64.0, 32.0)
		RenderingServer.canvas_item_add_texture_rect_region(_rid_ground, Rect2(g, Vector2(128.0, 64.0)), LA_SIGNS.get_rid(),
				Rect2(float(k) * 64.0, 64.0, 64.0, 32.0))
	if _dash_phase != 0 and _dash_w > 0.0:
		# Ataque de Asa: as duas asas enormes, uma de cada lado até a borda da faixa que fere, com o bordo de ataque
		# virado para o rumo. No aviso ficam recolhidas atrás do corpo e abrem piscando; na corrida vão abertas à frente
		# dele (é com elas que ele bate), com riscos de vento nas pontas.
		var open := _dash_phase == 2 or (_dash_left < _dash_windup * 0.35 and fr % 2 == 0)
		var cell := LA_WING + (0 if open else 1)
		var lead := 22.0 if _dash_phase == 2 else -6.0
		var c := ((Vector2(0.0, -hover) + _dash_dir * lead) / 2.0).floor() * 2.0
		var ortho := _dash_dir.orthogonal()
		var beat := 2.0 if _dash_phase == 2 and fr % 4 < 2 else 0.0
		var rid := _rid_over if _dash_phase == 2 else _rid_ground
		for side in 2:
			var sgn := float(side * 2 - 1)
			RenderingServer.canvas_item_add_set_transform(rid, Transform2D(ortho * sgn, -_dash_dir, c - _dash_dir * beat))
			RenderingServer.canvas_item_add_texture_rect_region(rid, Rect2(0.0, -32.0, 64.0, 64.0), LA_SIGNS.get_rid(),
					Rect2(float(cell % 8) * 32.0, float(cell / 8) * 32.0, 32.0, 32.0))
		RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)
		if _dash_phase == 2:
			var sky := Color(0.933, 0.965, 0.98)
			for side in 2:
				var tip := c + ortho * float(side * 2 - 1) * (_dash_w - 2.0)
				for k in 9:
					if (k + fr) % 3 != 2:
						_sign_px(_rid_ground, tip - _dash_dir * (8.0 + 4.0 * float(k)), sky)
						if k < 5:
							_sign_px(_rid_ground, tip - ortho * float(side * 2 - 1) * 6.0 - _dash_dir * (14.0 + 4.0 * float(k)), sky)
	elif _dash_phase == 2 and _dash_mv != null and _dash_mv.type == "dragon":
		# Ultraje: as garras rasgam à frente do corpo, alternando o lado a cada 2 quadros
		var flip := -1.0 if fr % 4 < 2 else 1.0
		var c := ((Vector2(0.0, -rad * 0.8) + _dash_dir * (rad + 18.0)) / 2.0).floor() * 2.0
		RenderingServer.canvas_item_add_set_transform(_rid_over, Transform2D(_dash_dir, _dash_dir.orthogonal() * flip, c))
		RenderingServer.canvas_item_add_texture_rect_region(_rid_over, Rect2(-32.0, -32.0, 64.0, 64.0), LA_SIGNS.get_rid(),
				Rect2(float((LA_CLAW + 1) % 8) * 32.0, float((LA_CLAW + 1) / 8) * 32.0, 32.0, 32.0))
		RenderingServer.canvas_item_add_set_transform(_rid_over, Transform2D.IDENTITY)


# --- Agatha (fatia E3v): Engano no corpo e a escuridão do Pesadelo ---

## Um sinal (célula `cell` de AG_SIGNS, 64 px de mundo) centrado em `at` (mundo), preso à grade de arte.
func _ag_sign(rid: RID, at: Vector2, cell: int) -> void:
	var g := (at / 2.0).floor() * 2.0 + hazards.to_local(Vector2.ZERO) - Vector2(AG_CELL, AG_CELL)
	RenderingServer.canvas_item_add_texture_rect_region(rid, Rect2(g, Vector2(AG_CELL, AG_CELL) * 2.0), AG_SIGNS.get_rid(),
			Rect2(float(cell % 8) * AG_CELL, float(cell / 8) * AG_CELL, AG_CELL, AG_CELL))


## Sombra elíptica no chão em `at` (os pés): SÓ o verdadeiro tem (o corpo, a pele trocada, os clones do Desfile). Mais
## larga que o sprite (`half`: meia largura dele em px), para aparecer dos dois lados; a menor da folha que cobre.
func _ag_shadow(at: Vector2, half: float) -> void:
	var k := AG_SHADOW_RX.size() - 1
	for j in AG_SHADOW_RX.size():
		if AG_SHADOW_RX[j] >= half:
			k = j
			break
	var g := ((at + Vector2(0.0, 4.0)) / 2.0).floor() * 2.0 + hazards.to_local(Vector2.ZERO) - Vector2(AG_CELL * 2.0, AG_CELL)
	RenderingServer.canvas_item_add_texture_rect_region(_rid_ag_floor, Rect2(g, Vector2(AG_CELL * 4.0, AG_CELL * 2.0)), AG_SIGNS.get_rid(),
			Rect2(float(k) * AG_CELL * 2.0, AG_CELL * 2.0, AG_CELL * 2.0, AG_CELL))


## Cópia do quadro atual do sprite com os pés em `at` (mundo), ampliada `k` a partir dos pés.
func _ag_copy(rid: RID, at: Vector2, k: float, tint: Color) -> void:
	var t := _sprite.transform
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D(t.x * k, t.y * k, hazards.to_local(at) + t.origin * k))
	RenderingServer.canvas_item_add_texture_rect_region(rid, _sprite.get_rect(), _sprite.texture.get_rid(), _sprite_src(), tint)
	RenderingServer.canvas_item_add_set_transform(rid, Transform2D.IDENTITY)


## Limpa os itens da Agatha (o Pokémon caiu ou saiu).
func _clear_deceit() -> void:
	if not _rid_ag_floor.is_valid():
		return
	RenderingServer.canvas_item_clear(_rid_ag_floor)
	RenderingServer.canvas_item_clear(_rid_ag_fake)
	RenderingServer.canvas_item_clear(_rid_ag_solid)
	RenderingServer.canvas_item_clear(_rid_dark)
	RenderingServer.canvas_item_clear(_rid_top)


## Engano (regra da Agatha) no corpo, por quadro. O verdadeiro (o corpo; a pele trocada; os clones do Desfile, que
## ferem) SEMPRE tem a sombra elíptica no chão; a cópia-isca (DC_FAKE) é o mesmo sprite em pontilhado que tremula
## (densidade Rule.fake_alpha), sem sombra, e nada mais os separa: os dois surgem na mesma fumaça roxa, no mesmo
## instante. Sumiço: fumaça onde ele estava e, com a sombra, onde vai aparecer (`blink_to`). Também a escuridão do
## Pesadelo e os olhos do Gengar nela.
func _draw_deceit(fr: int) -> void:
	RenderingServer.canvas_item_clear(_rid_ag_floor)
	RenderingServer.canvas_item_clear(_rid_ag_fake)
	RenderingServer.canvas_item_clear(_rid_ag_solid)
	_draw_dark(fr)
	if _sprite == null or _sprite.texture == null:
		return
	var rad := float(body.get("radius")) if body.get("radius") != null else 20.0
	var mid := Vector2(0.0, -rad * 0.9)
	var eyes_at := body.global_position
	var half := _sprite.get_rect().size.x * absf(_sprite_scale.x) * 0.55 # meia largura da sombra: passa do sprite
	if op == OP_BLINK:
		# some numa nuvem; a sombra e a nuvem que junta já estão no ponto de chegada
		var k := clampi(int((1.0 - _op_t / BLINK_S) * 3.0), 0, 2)
		_ag_sign(_rid_top, _blink_from + mid, AG_SMOKE + 1 + k)
		_ag_sign(_rid_top, blink_to + mid, AG_SMOKE + 3 - k)
		_ag_shadow(blink_to, half)
		eyes_at = blink_to
	elif body.visible and not (op == OP_AIR and _op_hidden):
		_ag_shadow(body.global_position, half)
	for k in DECOY_MAX:
		if decoy_t[k] <= 0.0:
			continue
		var at := decoy_at[k]
		var age := decoy_life[k] - decoy_t[k]
		var kind := decoy_kind[k]
		if kind != DC_FAKE:
			_ag_shadow(at, half) # a pele e os clones são verdadeiros
		if kind != DC_SHED and age < BLINK_S:
			_ag_sign(_rid_top, at + mid, AG_SMOKE + 3 - clampi(int(age / BLINK_S * 3.0), 0, 2))
			continue
		match kind:
			DC_FAKE:
				if decoy_t[k] < 0.12:
					_ag_sign(_rid_top, at + mid, AG_SMOKE + 1 + (0 if decoy_t[k] > 0.06 else 1))
				else:
					_ag_copy(_rid_ag_fake, at, 1.0, Color(1.0, 1.0, 1.0, _fake_alpha()))
			DC_SHED:
				# a pele incha em degraus e pisca no fim; o estouro é do perigo (shader)
				var left := decoy_t[k] - ACT
				if left > 0.0:
					var grow := floorf(clampf(age / maxf(decoy_life[k] - ACT, 0.01), 0.0, 1.0) * 5.0) / 5.0
					var hot := left < 0.3 and fr % 2 == 0
					_ag_copy(_rid_ag_solid, at, 1.0 + 0.3 * grow, Color(1.0, 1.0, 1.0, 1.0) if hot else AG_SHED_TINT)
			DC_CLONE:
				if decoy_t[k] > 0.24: # no golpe o clone corre pela linha (shader)
					_ag_copy(_rid_ag_solid, at, 1.0, AG_CLONE_TINT)
					var hop := 2.0 if (fr + k) % 6 < 3 else 0.0
					_ag_sign(_rid_top, at + Vector2(0.0, -rad * 2.4 - 18.0 - hop), AG_DIGIT + clampi(decoy_ord[k], 0, 4))
	if dark_t > 0.0 and (body.visible or op == OP_BLINK):
		# no escuro, os olhos e o sorriso do Gengar aparecem por cima (piscam de vez em quando)
		_ag_sign(_rid_top, eyes_at + Vector2(0.0, -rad * 1.1), AG_EYES + (1 if fr % 24 == 0 else 0))


## Escuridão do Pesadelo: UM retângulo do tamanho da tela no mundo (embaixo dos perigos, em cima do chão e dos sprites;
## a HUD é outra camada), um material, sem cópia da tela. O shader descarta o disco de visão em volta do jogador e pinta
## o resto em pontilhado (3 faixas na borda). No aviso ela fecha de fora para dentro; nos últimos AG_DARK_OPEN s, abre.
func _draw_dark(fr: int) -> void:
	RenderingServer.canvas_item_clear(_rid_dark)
	if (dark_wait <= 0.0 and dark_t <= 0.0) or _player == null:
		return
	var r := dark_r
	if dark_wait > 0.0:
		var tele := maxf(dark_wait, 0.01)
		for mv in moves:
			if mv.cast == Gyms.C_DARK:
				tele = maxf(mv.tele, 0.01)
		r = lerpf(dark_r, AG_DARK_FAR, floorf(clampf(dark_wait / tele, 0.0, 1.0) * 8.0) / 8.0)
	elif dark_t < AG_DARK_OPEN:
		r = lerpf(AG_DARK_FAR, dark_r, floorf(dark_t / AG_DARK_OPEN * 5.0) / 5.0)
	_dark_mat.set_shader_parameter("center", _player.global_position)
	_dark_mat.set_shader_parameter("radius", r)
	_dark_mat.set_shader_parameter("frame", float(fr))
	var view := hazards.get_canvas_transform().affine_inverse() * hazards.get_viewport_rect()
	view = view.grow(160.0) # a câmera anda entre dois passos de física
	RenderingServer.canvas_item_add_rect(_rid_dark, Rect2(hazards.to_local(view.position), view.size), Color.WHITE)


## Pose de agora (§17): escolhe, na fila, o golpe que está batendo (o mais recente) ou, senão, o próximo a bater, e
## calcula o avanço (`_po_off`), o achatamento (`_po_sq`), a inclinação (`_po_tilt`) e o brilho do preparo (`_po_glow`
## 0..1 em `_po_glow_at`). A investida tem a sua: recua no aviso, estica na corrida. Tudo em degraus (12 quadros/s).
var _po_off := Vector2.ZERO
var _po_sq := Vector2.ONE
var _po_tilt := 0.0
var _po_glow := 0.0
var _po_pivot := Vector2.ZERO ## em volta de onde o corpo inclina (px a partir dos pés; o rolamento gira no meio do corpo)
var _po_glow_at := Vector2.ZERO

func _pose_now(fr: int) -> void:
	_po_off = Vector2.ZERO
	_po_sq = Vector2.ONE
	_po_tilt = 0.0
	_po_glow = 0.0
	_po_pivot = Vector2.ZERO
	var rad := float(body.get("radius")) if body.get("radius") != null else 20.0
	if _dash_phase != 0 and _roll:
		# Rolamento: o corpo vira a pedra que rola (gira em volta do meio, em passos de 45°), encolhido
		_po_pivot = Vector2(0.0, -rad)
		_po_tilt = (-1.0 if _dash_dir.x < -0.01 else 1.0) * floorf(_roll_a / (PI * 0.25)) * PI * 0.25
		_po_sq = Vector2(0.94, 0.94)
		if _dash_phase == 1:
			var wr := floorf(clampf(1.0 - _dash_left / maxf(_dash_windup, 0.01), 0.0, 1.0) * 4.0) / 4.0
			_po_off = (-_dash_dir * 6.0 * wr).snapped(Vector2(2.0, 2.0))
		return
	if _dash_phase == 1:
		var w := floorf(clampf(1.0 - _dash_left / maxf(_dash_windup, 0.01), 0.0, 1.0) * 4.0) / 4.0
		_po_off = (-_dash_dir * 8.0 * w).snapped(Vector2(2.0, 2.0))
		_po_sq = Vector2(1.0 + 0.08 * w, 1.0 - 0.08 * w)
		_po_tilt = -0.16 * w * signf(_dash_dir.x)
		_po_glow = w
		_po_glow_at = Vector2(0.0, -rad * 0.8) + _dash_dir * rad * 0.9
		if _stage == PLANT:
			_po_off.y += snappedf(DRILL_DIP * w, 2.0) # o bico desce até a broca desenhada na pista
		elif _stage == SAFARI:
			_po_off.y += snappedf(SAFARI_DIP * w, 2.0)
		elif _stage == FROST:
			_po_off.y += snappedf(GLIDE_DIP * w, 2.0)
		elif _stage == PYRE:
			_po_off.y += snappedf(PASS_DIP * w * 0.6, 2.0)
		elif _stage == SPROUT or _stage == VIOLET or _stage == GOLDENROD or _stage == ECRUTEAK or _stage == CIANWOOD:
			_po_off.y += snappedf(SWOOP_DIP * w, 2.0)
		return
	if _dash_phase == 2:
		_po_sq = Vector2(1.1, 0.92)
		_po_tilt = 0.3 * signf(_dash_dir.x)
		if _stage == PLANT:
			_po_off.y = DRILL_DIP
		elif _stage == SAFARI:
			_po_off.y = SAFARI_DIP
		elif _stage == FROST:
			_po_off.y = GLIDE_DIP
		elif _stage == PYRE:
			_po_off.y = PASS_DIP
			_po_sq = Vector2(1.14, 0.82)
		elif _stage == SPROUT or _stage == VIOLET or _stage == GOLDENROD or _stage == ECRUTEAK or _stage == CIANWOOD:
			_po_off.y = SWOOP_DIP
		return
	if _stage == PYRE and op == OP_RECOVER:
		# Asas apagadas: pousado, ofegante; o Sol o joga para trás
		_po_off = Vector2(0.0, 14.0)
		_po_sq = Vector2(1.05, 0.88) if fr % 10 < 5 else Vector2(1.02, 0.92)
		if _op_mv != null and _op_mv.big:
			_po_tilt = -0.22 * _la_face
		return
	if op == OP_RECOVER and knocked:
		# Derrubado pelo pilar carregado: tombado de lado, com espasmos do curto
		_po_tilt = 1.1 * _la_face
		_po_sq = Vector2(1.06, 0.92) if fr % 9 < 2 else Vector2(1.0, 0.96)
		_po_off = Vector2(2.0 if fr % 9 < 2 and fr % 2 == 0 else 0.0, 0.0)
		return
	if op == OP_CHANNEL and _stage == BROCK:
		# Paciência: o Onix encolhe aos poucos, juntando força, e treme no fim
		var secs := maxf(_g(_op_mv.channel_secs, _op_mv.tele, true), 0.01)
		var curl := floorf(clampf(1.0 - _op_t / secs, 0.0, 1.0) * 6.0) / 6.0
		_po_sq = Vector2(1.0 + 0.16 * curl, 1.0 - 0.3 * curl)
		if curl > 0.5 and fr % 2 == 0:
			_po_off = Vector2(2.0, 0.0)
		return
	if op == OP_CHANNEL and (_stage == SURGE or _stage == KOGA):
		# Autodestruição e Explosão: o Voltorb (o Weezing) incha aos poucos e treme cada vez mais (o piscar é do desenho,
		# por cima do corpo)
		var secs_s := maxf(_g(_op_mv.channel_secs, _op_mv.tele, true), 0.01)
		var swell := floorf(clampf(1.0 - _op_t / secs_s, 0.0, 1.0) * 6.0) / 6.0
		_po_sq = Vector2(1.0 + 0.14 * swell, 1.0 + 0.14 * swell)
		if fr % 2 == 0:
			_po_off = Vector2(2.0 * ceilf(swell * 2.0), 0.0)
		return
	if op == OP_CHANNEL and _stage == ERIKA:
		# Fotossíntese: a Tangela se abre para o sol, inchando e voltando em batidas cada vez mais rápidas
		var secs_e := maxf(_g(_op_mv.channel_secs, _op_mv.tele, true), 0.01)
		var sun := clampf(1.0 - _op_t / secs_e, 0.0, 1.0)
		var beat := 6 if sun < 0.5 else (4 if sun < 0.8 else 2)
		_po_sq = Vector2(1.1, 1.06) if fr % beat < beat / 2 else Vector2.ONE
		return
	if op == OP_CHANNEL and _stage == SABRINA and _op_mv.channel_done != Gyms.DONE_HEAL:
		# Dança Trêmula: a Venomoth treme de um lado para o outro e bate as asas (alarga e estreita)
		_po_off = Vector2(4.0 if (fr / 2) % 2 == 0 else -4.0, 0.0)
		_po_sq = Vector2(1.12, 0.94) if fr % 2 == 0 else Vector2(0.9, 1.04)
		return
	if op == OP_CHANNEL and _stage == BLAINE:
		# Uivo: o Growlithe senta, estica o pescoço para o alto e treme a cada uivo
		_po_sq = Vector2(0.92, 1.14) if fr % 9 < 6 else Vector2(0.98, 1.06)
		_po_tilt = -0.2 * _la_face
		_po_off = Vector2(0.0, -2.0 if fr % 9 < 6 else 0.0)
		return
	if op == OP_CHANNEL:
		_po_sq = Vector2(1.08, 0.96) if fr % 6 < 3 else Vector2(0.97, 1.05) # flexiona
		return
	if op == OP_GUARD and _stage == KOGA:
		# Armadura Ácida: o Muk derrete e se espalha no chão, pulsando devagar
		_po_sq = Vector2(1.18, 0.8) if fr % 8 < 4 else Vector2(1.12, 0.86)
		return
	if op == OP_GUARD:
		_po_sq = Vector2(1.05, 0.94) # encolhido atrás da guarda
		return
	if not _pose_on:
		return
	# O golpe que está batendo (o mais recente); senão o próximo a bater; senão o que acabou de bater (voltando).
	var hit_k := -1
	var next_k := -1
	var back_k := -1
	for k in POSE_CAP:
		if _pose_kind[k] == PO_NONE:
			continue
		var age := _pose_clock - _pose_at[k]
		if age > _pose_hit[k] + POSE_BACK:
			_pose_kind[k] = PO_NONE
		elif age < 0.0:
			if next_k < 0 or _pose_at[k] < _pose_at[next_k]:
				next_k = k
		elif age < _pose_hit[k]:
			if hit_k < 0 or _pose_at[k] > _pose_at[hit_k]:
				hit_k = k
		elif back_k < 0 or _pose_at[k] > _pose_at[back_k]:
			back_k = k
	var pick := hit_k if hit_k >= 0 else (next_k if next_k >= 0 else back_k)
	_pose_on = pick >= 0
	if pick < 0:
		return
	var d := _pose_dir[pick]
	var sx := signf(d.x) if absf(d.x) > 0.01 else 1.0
	var s := _pose_clock - _pose_at[pick]
	var w := floorf(clampf(1.0 + s / maxf(_pose_tele[pick], 0.01), 0.0, 1.0) * 4.0) / 4.0 # preparo 0..1
	var back := 0.0 if s < _pose_hit[pick] else clampf((s - _pose_hit[pick]) / POSE_BACK, 0.0, 1.0)
	var k_hit := 1.0 - floorf(back * 3.0) / 3.0
	var kind := _pose_kind[pick]
	if s < 0.0:
		match kind:
			PO_PUNCH:
				_po_off = -d * 6.0 * w
				_po_sq = Vector2(1.0 + 0.07 * w, 1.0 - 0.07 * w)
				_po_tilt = -0.14 * w * sx
				_po_glow_at = Vector2(0.0, -rad * 0.8) + d * rad * 0.9
			PO_KICK:
				_po_off = -d * 5.0 * w + Vector2(0.0, 2.0 * w)
				_po_sq = Vector2(1.0 + 0.1 * w, 1.0 - 0.12 * w)
				_po_tilt = -0.32 * w * sx
				_po_glow_at = Vector2(0.0, -4.0) + d * rad
			PO_TAIL:
				_po_off = Vector2(0.0, -6.0 * w)
				_po_sq = Vector2(1.0 - 0.06 * w, 1.0 + 0.1 * w)
				_po_tilt = -0.22 * w * sx
				_po_glow_at = Vector2(0.0, -rad * 1.6) - d * rad * 0.4
			PO_STOMP:
				_po_off = Vector2(0.0, -10.0 * w)
				_po_sq = Vector2(1.0 - 0.08 * w, 1.0 + 0.1 * w)
			PO_CHOP:
				_po_off = Vector2(0.0, -4.0 * w)
				_po_sq = Vector2(1.0 - 0.08 * w, 1.0 + 0.12 * w)
				_po_glow_at = Vector2(0.0, -rad * 1.8)
			PO_SPIN:
				_po_sq = Vector2(1.0 + 0.1 * w, 1.0 - 0.1 * w)
			PO_LOOM:
				_po_off = Vector2(0.0, -6.0 * w)
				_po_sq = Vector2(1.0 + 0.12 * w, 1.0 + 0.12 * w)
			PO_BURST:
				# o estouro da Paciência: segue encolhido, tremendo
				_po_sq = Vector2(1.16, 0.7)
				_po_off = Vector2(2.0 if fr % 2 == 0 else -2.0, 0.0)
			PO_ACHE:
				# Dor de Cabeça: o Psyduck encolhe e treme cada vez mais forte
				_po_sq = Vector2(1.0 + 0.08 * w, 1.0 - 0.1 * w)
				_po_off = Vector2((2.0 + 2.0 * floorf(w * 2.0)) * (1.0 if fr % 2 == 0 else -1.0), 0.0)
			PO_BEAM:
				# Hiper-raio: ergue-se e incha (as asas abrem) enquanto a boca carrega
				_po_off = -d * 4.0 * w + Vector2(0.0, -4.0 * w)
				_po_sq = Vector2(1.0 + 0.12 * w, 1.0 + 0.08 * w)
				_po_tilt = -0.1 * w * sx
		_po_glow = w if kind != PO_STOMP and kind != PO_SPIN and kind != PO_LOOM and kind != PO_BEAM and kind != PO_BURST and kind != PO_ACHE else 0.0
	else:
		match kind:
			PO_PUNCH:
				_po_off = d * 14.0 * k_hit
				_po_sq = Vector2(1.0 + 0.1 * k_hit, 1.0 - 0.06 * k_hit)
				_po_tilt = 0.22 * k_hit * sx
			PO_KICK:
				_po_off = (d * 10.0 + Vector2(0.0, -4.0)) * k_hit
				_po_sq = Vector2(1.0 - 0.06 * k_hit, 1.0 + 0.08 * k_hit)
				_po_tilt = 0.5 * k_hit * sx
			PO_TAIL:
				_po_off = d * 6.0 * k_hit
				_po_tilt = 0.5 * k_hit * sx
			PO_STOMP:
				_po_off = Vector2(0.0, 2.0 * k_hit)
				_po_sq = Vector2(1.0 + 0.2 * k_hit, 1.0 - 0.22 * k_hit)
			PO_CHOP:
				_po_off = d * 6.0 * k_hit
				_po_sq = Vector2(1.0 + 0.14 * k_hit, 1.0 - 0.1 * k_hit)
			PO_LOOM:
				_po_off = d * 8.0 * k_hit
				_po_sq = Vector2(1.0 + 0.16 * k_hit, 1.0 - 0.12 * k_hit)
			PO_BURST, PO_ACHE:
				# estoura: o corpo salta aberto e volta
				_po_off = Vector2(0.0, -6.0 * k_hit)
				_po_sq = Vector2(1.0 + 0.24 * k_hit, 1.0 + 0.2 * k_hit)
			PO_BEAM:
				# o coice do disparo: recua e treme enquanto o feixe sai
				_po_off = -d * 8.0 * k_hit + (d.orthogonal() * 2.0 if fr % 2 == 0 and back <= 0.0 else Vector2.ZERO)
				_po_sq = Vector2(1.0 - 0.05 * k_hit, 1.0 + 0.05 * k_hit)
				_po_tilt = -0.16 * k_hit * sx
			PO_SPIN:
				var turn := absf(cos(float(fr) * 0.9))
				_po_sq = Vector2(0.45 + 0.6 * turn, 1.0) if back <= 0.0 else Vector2.ONE
	_po_off = _po_off.snapped(Vector2(2.0, 2.0))
	_po_off.y -= art_lift


## Brilho do preparo no ponto `at` do corpo: uma estrela de 4 pontas que cresce com `w` e pisca.
func _draw_glow(at: Vector2, w: float, fr: int, ink: Color, light: Color) -> void:
	var n := 2 + int(w * 3.0)
	if fr % 2 == 0 and w < 1.0:
		n -= 1
	for k in range(1, n + 1):
		var c := Color.WHITE if k == 1 else (light if k < n else _color)
		for q in 4:
			_sign_px(_rid_over, at + Vector2(2.0 * float(k), 0.0).rotated(PI * 0.5 * float(q)), c)
	_sign_px(_rid_over, at + Vector2(2.0, 2.0), ink)
	_sign_px(_rid_over, at + Vector2(-2.0, 2.0), ink)
	_sign_px(_rid_over, at, Color.WHITE)


## Pose do golpe `mv` (por padrão e tipo; PO_NONE = o corpo não se mexe).
func _pose_of(mv: Gyms.Move) -> int:
	if _stage == LANCE:
		# Dragões: o Hiper-raio (todas as formas) ergue o corpo e dá o coice; a cauda gira o corpo; o resto é um rugido
		# (assoma e se joga para a frente). Investida, salto, mergulho, sumiço e canal têm o seu próprio movimento.
		if mv.recharge or mv.id.begins_with("hyper-beam"):
			return PO_NONE if mv.cast == Gyms.C_COMBO else PO_BEAM
		if mv.cast == Gyms.C_CONE:
			return PO_TAIL
		return PO_NONE if mv.cast in [Gyms.C_DASH, Gyms.C_LEAP, Gyms.C_DIVE, Gyms.C_RUSH, Gyms.C_CHANNEL, Gyms.C_COMBO] else PO_LOOM
	if _stage == BROCK:
		# Geodude arremessa (recua e avança) e bate os punhos no chão; o Onix gira o corpo na Constrição e estoura na
		# Paciência; o Kabutops ergue as foices e gira na Dança.
		match mv.cast:
			Gyms.C_BURST:
				return PO_PUNCH
			Gyms.C_COIL, Gyms.C_PULSE:
				return PO_SPIN
			Gyms.C_NOVA:
				return PO_BURST if mv.sub else PO_STOMP
			Gyms.C_CROSS:
				return PO_CHOP
			Gyms.C_RAIN, Gyms.C_CAGE:
				return PO_STOMP
		return PO_NONE
	if _stage == MISTY:
		# O Psyduck recua e dá o coice do jato, treme com a dor e assopra as bolhas; o Starmie gira soltando as estrelas;
		# o Gyarados se ergue antes da onda e dá o coice da Hidrobomba. Investida, salto e canal têm o seu movimento.
		match mv.cast:
			Gyms.C_BEAM, Gyms.C_BEAM_SWEEP:
				return PO_BEAM
			Gyms.C_PULSE:
				return PO_ACHE
			Gyms.C_RADIAL_WAVES:
				return PO_SPIN
			Gyms.C_DRIFT_ZONES, Gyms.C_WAVE_WALL:
				return PO_LOOM
		return PO_NONE
	if _stage == PLANT or _stage == FROST:
		# Chefe da Usina: coice do Raio, encolhe e abre na Descarga, assoma ao chamar o trovão e os golpes da rede.
		# Articuno: coice das lanças, encolhe e abre na Onda Gélida, assoma no granizo e nos golpes da arena.
		# Investida e mergulho têm o seu movimento.
		match mv.cast:
			Gyms.C_BEAM, Gyms.C_FAN:
				return PO_BEAM
			Gyms.C_NOVA:
				return PO_BURST
			Gyms.C_DASH, Gyms.C_DIVE:
				return PO_NONE
		return PO_LOOM
	if _stage == PYRE:
		# Moltres: joga a cabeça e o peito nas trilhas e nas lâminas, encolhe e abre na onda, bate no chão no Incêndio,
		# bombeia as asas para chamar as colunas, o vento, a chuva e o Sol. Investida e mergulho têm o seu movimento.
		match mv.cast:
			Gyms.C_FAN:
				return PO_CHOP
			Gyms.C_NOVA:
				return PO_BURST
			Gyms.C_DASH, Gyms.C_DIVE:
				return PO_NONE
		return PO_BEAM if mv.id == "wildfire" else (PO_STOMP if mv.id == "inferno" else PO_LOOM)
	if _stage == SAFARI:
		# Tauros empina e bate os cascos (Pisão, Terremoto); a Kangaskhan arma e solta cada soco; a Chansey assoma ao
		# chamar os ovos e gira soltando os que rolam; o Scyther ergue as foices e desce, abre as asas a cada salva e gira na
		# dança; o Pinsir abre e fecha o corpo com a pinça e se dobra para arremessar. Investida, salto, manada e canal têm o
		# seu movimento.
		match mv.cast:
			Gyms.C_PULSE, Gyms.C_FISSURES:
				return PO_STOMP
			Gyms.C_STRIKES:
				return PO_PUNCH
			Gyms.C_MARKS:
				return PO_CHOP if mv.id == "pinsir-throw" else PO_PUNCH
			Gyms.C_CROSS:
				return PO_CHOP
			Gyms.C_RAIN, Gyms.C_VOLLEY, Gyms.C_COIL:
				return PO_LOOM
			Gyms.C_RADIAL_WAVES, Gyms.C_SPIN:
				return PO_SPIN
			Gyms.C_CONE:
				return PO_KICK
		return PO_NONE
	if _stage == CIANWOOD:
		# O Primeape desce o cutelo e atira a pedra girando; o Hitmontop gira em tudo; o Heracross sacode as agulhas e crava o
		# chifre no chão; o Poliwrath avança no soco e bate na barriga. Salto, investida e mergulho têm o seu.
		match mv.cast:
			Gyms.C_CROSS:
				return PO_CHOP
			Gyms.C_CONE:
				return PO_PUNCH
			Gyms.C_MARKS:
				return PO_STOMP
			Gyms.C_MIND_WAVE:
				return PO_ACHE
			Gyms.C_VORTEX, Gyms.C_ORBIT_LAUNCH:
				return PO_SPIN
			Gyms.C_VOLLEY:
				return PO_CHOP if mv.id == "rock-tomb" else PO_LOOM
		return PO_NONE
	if _stage == ECRUTEAK:
		# A Misdreavus incha para chorar e gira o colar; o Haunter bate as mãos e assoma para puxar a cortina; o Sableye gira as gemas
		# e rasga; o Gengar assoma antes do sorriso e do teatro. Salto, investida e mergulho têm o seu.
		match mv.cast:
			Gyms.C_MIND_WAVE:
				return PO_BURST
			Gyms.C_MARKS:
				return PO_STOMP
			Gyms.C_CONE:
				return PO_PUNCH if mv.id == "shadow-claw" else PO_LOOM
			Gyms.C_WAVE_WALL, Gyms.C_EDGE_LINES:
				return PO_LOOM
			Gyms.C_VOLLEY, Gyms.C_ORBIT_LAUNCH:
				return PO_SPIN
		return PO_NONE
	if _stage == GOLDENROD:
		# A Clefable incha para cantar e chama a lua; o Granbull avança mordendo e pula na briga; o Girafarig empina, joga o
		# pescoço no raio e gira soltando a cauda; a Miltank rebola soltando corações. Salto, investida e canal têm o seu.
		match mv.cast:
			Gyms.C_MIND_WAVE:
				return PO_BURST
			Gyms.C_MARKS:
				return PO_LOOM if mv.id == "moonblast" else PO_STOMP
			Gyms.C_CONE:
				return PO_PUNCH
			Gyms.C_BEAM:
				return PO_BEAM
			Gyms.C_PULSE:
				return PO_STOMP
			Gyms.C_VOLLEY, Gyms.C_ORBIT_LAUNCH:
				return PO_SPIN
		return PO_NONE
	if _stage == VIOLET:
		# O Noctowl incha para piar e assoma para hipnotizar; o Fearow bica e gira a asa; o Skarmory corta de cima e sacode os
		# estrepes; o Pidgeot se ergue batendo as asas. Salto, investida e Voo Alto têm o seu movimento.
		match mv.cast:
			Gyms.C_MIND_WAVE:
				return PO_BURST
			Gyms.C_CONE, Gyms.C_VORTEX:
				return PO_LOOM
			Gyms.C_MARKS, Gyms.C_MINES:
				return PO_STOMP
			Gyms.C_CROSS:
				return PO_CHOP
			Gyms.C_VOLLEY, Gyms.C_RADIAL_WAVES, Gyms.C_ORBIT_LAUNCH:
				return PO_SPIN
		return PO_NONE
	if _stage == SPROUT:
		# O Bellsprout pula e crava as raízes, desce o chicote e sacode a cabeça largando sementes; o Noctowl assoma para
		# hipnotizar e gira largando penas; o Victreebel dá o coice das folhas, se joga para cuspir e incha abrindo a boca.
		match mv.cast:
			Gyms.C_PULSE, Gyms.C_CAGE:
				return PO_STOMP
			Gyms.C_CROSS, Gyms.C_BURST:
				return PO_CHOP
			Gyms.C_RAIN, Gyms.C_CONE, Gyms.C_VORTEX, Gyms.C_ARENA:
				return PO_LOOM
			Gyms.C_VOLLEY:
				return PO_BEAM if member.dex == 71 else PO_SPIN
		return PO_NONE
	if _stage == SURGE:
		# O Voltorb incha e se joga para soltar a esfera, e treme e salta aberto na explosão; o Pikachu se ergue chamando o
		# trovão e gira a cauda; o Raichu dá o coice do raio e encolhe antes de descarregar. Investida e canal têm o seu.
		match mv.cast:
			Gyms.C_HOMING, Gyms.C_STRIKES:
				return PO_LOOM
			Gyms.C_PULSE:
				return PO_ACHE
			Gyms.C_NOVA:
				return PO_BURST
			Gyms.C_CONE:
				return PO_TAIL
			Gyms.C_BEAM:
				return PO_BEAM
		return PO_NONE
	if _stage == ERIKA:
		# A Tangela ergue as vinhas e desce o chicote, e bate no chão para a cerca brotar; o Victreebel dá o coice das
		# folhas, se ergue e se joga para cuspir o ácido e incha abrindo a boca; o Vileplume gira com as pétalas, treme
		# soltando o pó e dá o coice do Raio Solar. O canal tem o seu movimento.
		match mv.cast:
			Gyms.C_CROSS:
				return PO_CHOP
			Gyms.C_CAGE:
				return PO_STOMP
			Gyms.C_VOLLEY, Gyms.C_BEAM:
				return PO_BEAM
			Gyms.C_BURST, Gyms.C_VORTEX:
				return PO_LOOM
			Gyms.C_SPIN:
				return PO_SPIN
			Gyms.C_DRIFT_ZONES:
				return PO_ACHE
		return PO_NONE
	if _stage == KOGA:
		# O Koffing incha e se joga para cuspir o lodo e soltar a nuvem, e treme e salta aberto na explosão de gás; a
		# Venomoth dá o coice do raio, treme soltando o pó e gira as asas no vento; o Muk bate no chão para a onda e
		# estoura a armadura; o Weezing bate no chão para os estrepes e gira com o anel de shurikens. Salto, sumiço,
		# guarda e canal têm o seu movimento.
		match mv.cast:
			Gyms.C_BURST, Gyms.C_DRIFT_ZONES:
				return PO_LOOM
			Gyms.C_RADIAL_WAVES, Gyms.C_PULSE:
				return PO_ACHE
			Gyms.C_BEAM:
				return PO_BEAM
			Gyms.C_RAIN:
				return PO_ACHE
			Gyms.C_CONE:
				return PO_SPIN
			Gyms.C_NOVA:
				return PO_SPIN if mv.sub else PO_STOMP
			Gyms.C_MINES:
				return PO_STOMP
		return PO_NONE
	if _stage == SABRINA:
		# O Kadabra dá o coice do raio, ergue os braços e desce para soltar as colheres e assoma na Previsão; o Mr. Mime
		# empurra com as mãos (a parede, a Confusão), desce a mão da Cena Muda e gira no Espelho; a Venomoth dá o coice do
		# feixe e treme soltando o pó e o zumbido; o Alakazam encolhe tremendo e salta aberto na Onda Mental, arremessa a
		# salva e bate no chão para fechar a sala. Sumiço e canal têm o seu movimento.
		match mv.cast:
			Gyms.C_BEAM, Gyms.C_BEAM_SWEEP:
				return PO_BEAM
			Gyms.C_ORBIT_LAUNCH:
				return PO_CHOP
			Gyms.C_MARKS:
				return PO_LOOM
			Gyms.C_CAGE, Gyms.C_VOLLEY:
				return PO_PUNCH
			Gyms.C_BURST:
				return PO_CHOP if mv.sub else PO_PUNCH
			Gyms.C_MIRROR:
				return PO_SPIN
			Gyms.C_DRIFT_ZONES, Gyms.C_RADIAL_WAVES, Gyms.C_MIND_WAVE:
				return PO_ACHE
			Gyms.C_SHRINK:
				return PO_STOMP
		return PO_NONE
	if _stage == BLAINE:
		# O Growlithe se ergue e se joga para cuspir as brasas e gira na Roda de Fogo; o Ponyta empina e bate os cascos
		# (o pisotão, o redemoinho); o Rapidash dá o coice da Explosão de Fogo e encolhe tremendo antes de soltar a Onda
		# de Calor; o Arcanine ergue a cabeça e dá o coice do Lança-Chamas enquanto varre, bate no chão para a Erupção e
		# treme e salta aberto no Inferno. Investida, salto, galope e canal têm o seu movimento.
		match mv.cast:
			Gyms.C_VOLLEY:
				return PO_LOOM
			Gyms.C_SPIN:
				return PO_SPIN
			Gyms.C_PULSE, Gyms.C_VORTEX, Gyms.C_STRIKES:
				return PO_STOMP
			Gyms.C_CROSS, Gyms.C_ROT_CONE:
				return PO_BEAM
			Gyms.C_NOVA:
				return PO_BURST
			Gyms.C_SECTORS_CLOSE:
				return PO_ACHE
		return PO_NONE
	if _stage == GIOVANNI:
		# O Rhyhorn empina e bate as patas (a pisada) e se ergue e se joga para lançar as pedras; o Dugtrio bate no chão
		# (lama, cabeças, fendas) e salta aberto na Magnitude; a Nidoqueen gira soltando os ferrões e bate o pé para rachar a
		# terra e erguer a cerca; o Nidoking se joga para cuspir o lodo, gira no Frenesi e salta aberto na onda de lodo; o
		# Rhydon dá o coice da Broca enquanto varre, bate no chão nas lâminas e treme no Abalo. Investida, salto e cavar
		# têm o seu movimento.
		match mv.cast:
			Gyms.C_VOLLEY, Gyms.C_BURST:
				return PO_LOOM
			Gyms.C_PULSE, Gyms.C_RAIN, Gyms.C_STRIKES, Gyms.C_FISSURES, Gyms.C_CAGE:
				return PO_STOMP
			Gyms.C_NOVA:
				return PO_BURST
			Gyms.C_RADIAL_WAVES, Gyms.C_SPIN:
				return PO_SPIN
			Gyms.C_BEAM_SWEEP:
				return PO_BEAM
			Gyms.C_SECTORS_CLOSE:
				return PO_ACHE
		return PO_NONE
	if _stage == AGATHA:
		# Fantasmas e cobras não socam: o corpo sobe e incha no aviso (assoma) e se joga para a frente no golpe.
		return PO_NONE if mv.cast in [Gyms.C_DASH, Gyms.C_BLINK, Gyms.C_BLINK_BEHIND, Gyms.C_DECOYS, Gyms.C_DARK, Gyms.C_COMBO] else PO_LOOM
	match mv.cast:
		Gyms.C_CONE:
			return PO_TAIL if mv.type == "steel" else PO_KICK
		Gyms.C_BEAM:
			return PO_KICK
		Gyms.C_NOVA:
			return PO_KICK if mv.type == "fighting" else PO_STOMP
		Gyms.C_BURST, Gyms.C_ELEMENTAL, Gyms.C_PULSE, Gyms.C_MARKS, Gyms.C_VORTEX:
			return PO_PUNCH if mv.type == "fighting" else PO_STOMP
		Gyms.C_RAIN, Gyms.C_MINES, Gyms.C_FISSURES, Gyms.C_CAGE, Gyms.C_COIL:
			return PO_STOMP
		Gyms.C_CROSS:
			return PO_CHOP
		Gyms.C_SPIN:
			return PO_SPIN
	return PO_NONE


## Põe a pose do golpe `mv` na fila: bate daqui a `tele` s, virada para `d` (o giro dura o golpe todo).
func _pose_push(mv: Gyms.Move, d: Vector2, tele: float) -> void:
	var kind := _pose_of(mv)
	if kind == PO_NONE:
		return
	var slot := 0
	for k in POSE_CAP:
		if _pose_kind[k] == PO_NONE:
			slot = k
			break
		if _pose_at[k] < _pose_at[slot]:
			slot = k # cheia: troca a mais antiga
	_pose_kind[slot] = kind
	_pose_at[slot] = _pose_clock + tele
	_pose_tele[slot] = tele
	_pose_hit[slot] = _g(mv.act, 1.5, true) if kind == PO_SPIN else (_g(mv.act, 0.5, true) if kind == PO_BEAM else POSE_HIT)
	if kind == PO_SPIN and mv.cast == Gyms.C_PULSE:
		_pose_hit[slot] = _g(mv.act, 0.3, true) # o giro das foices dura o golpe (o padrão do `pulse`)
	elif kind == PO_SPIN and mv.cast == Gyms.C_RADIAL_WAVES:
		_pose_hit[slot] = _g(mv.beat, 0.55, true) * float(maxi(1, mv.waves) - 1) + 0.3 # o Starmie gira enquanto as ondas saem
	if absf(d.x) > 0.01:
		_la_face = signf(d.x)
	_pose_dir[slot] = d
	_pose_on = true


## Cópia residual do corpo em `at` (mundo), a cada 0,04 s no máximo.
func _ghost_push(at: Vector2) -> void:
	if _ghost_wait > 0.0:
		return
	_ghost_wait = 0.04
	_ghost_at[_ghost_next] = at
	_ghost_t[_ghost_next] = _pose_clock
	_ghost_next = (_ghost_next + 1) % GHOSTS


## Pontos de batida do Ritmo (Bruno): `beat_n` bolinhas de 2×2 pixels de arte no arco da frente de uma elipse nos pés,
## acesas em sequência (`beat_lit`); a do finalizador (`beat_big`) é 3×3. A que acabou de acender pisca no claro; a próxima
## pisca na cor do golpe nos 0,2 s antes de bater. Ficam até o fim do Exposto.
func _draw_beats(rad: float, fr: int, ink: Color, light: Color) -> void:
	var rx := maxf(rad * 1.5, 26.0)
	var ry := rx * 0.4
	for k in 24: # elipse pontilhada de apoio
		if k % 2 == 0:
			var an := TAU * float(k) / 24.0
			_sign_px(_rid_ground, Vector2(cos(an) * rx, sin(an) * ry), Color(ink, 0.45))
	for k in beat_n:
		var an := PI * 0.5 + (float(beat_n - 1) * 0.5 - float(k)) * 0.5
		var c := Vector2(cos(an) * rx, sin(an) * ry)
		var big := k == beat_big
		var n := 3 if big else 2
		var lit := k < beat_lit
		var since := beat_t - beat_at[k]
		var col := _color.darkened(0.55) # ainda vai bater
		if lit:
			col = Color.WHITE if since < 0.17 else (light if big else _color.lerp(light, 0.4))
		elif -since < 0.2 and fr % 2 == 0:
			col = _color
		for iy in n:
			for ix in n:
				var p := c + Vector2(float(ix) - float(n - 1) * 0.5, float(iy) - float(n - 1) * 0.5) * 2.0
				if lit:
					_sign_px(_rid_over, p + Vector2(2.0, 2.0), ink)
				_sign_px(_rid_over, p, col)
		if not lit and big:
			_sign_px(_rid_over, c, ink) # o finalizador apagado: anel com miolo escuro


## Cavar: na entrada, poeira afundando em volta dos pés; debaixo da terra (corpo invisível, desenho no item sobre os
## perigos), a rachadura em zigue-zague do rastro `dig_trail` até a frente, que cresce com ela, com poeira pulando na frente.
func _draw_dig(rad: float, sink: float, fr: int, ink: Color, light: Color) -> void:
	if body.visible:
		if sink <= 0.0:
			return
		var rx := maxf(rad * 1.3, 22.0) * (1.0 - 0.35 * sink)
		for k in 14:
			var an := TAU * float(k) / 14.0 + float(fr % 4) * 0.12
			var p := Vector2(cos(an) * rx, sin(an) * rx * 0.38 + float((fr + k) % 3) * 2.0)
			_sign_px(_rid_over, p + Vector2(0.0, 2.0), ink)
			_sign_px(_rid_over, p, light if k % 3 == 0 else _puff)
		return
	var front := _op_at
	var prev := dig_trail[0] if dig_n > 0 else front
	for i in dig_n + 1:
		var b := front if i == dig_n else dig_trail[i]
		var seg := b - prev
		var steps := int(seg.length() / 2.0)
		if steps > 0:
			var nrm := seg.normalized().orthogonal()
			var old := i < dig_n - 9 # o começo do rastro já fecha: pontilhado
			for s in steps:
				var p := prev + seg * (float(s) / float(steps))
				var ix := int(floorf(p.x / 6.0))
				var iy := int(floorf(p.y / 6.0))
				var j := float(posmod((ix * 73856093) ^ (iy * 19349663), 5) - 2) # −2..2 pixels de arte
				if old and s % 2 == 1:
					continue
				var at := hazards.to_local(p + nrm * j * 2.0)
				_top_px(at, ink)
				if not old:
					_top_px(at + nrm * 2.0, light)
		prev = b
	var f := hazards.to_local(front)
	for k in 5: # poeira pulando na frente
		var an := TAU * float(k) / 5.0 + float(fr) * 0.7
		var hop := float((fr + k * 2) % 4)
		var p := f + Vector2(cos(an) * 8.0, sin(an) * 4.0 - hop * 2.0)
		_top_px(p + Vector2(0.0, 2.0), ink)
		_top_px(p, _puff)


## Um pixel de arte no item sobre os perigos (coordenadas do LegendHazards), preso à grade do mundo.
func _top_px(local: Vector2, c: Color) -> void:
	RenderingServer.canvas_item_add_rect(_rid_top, Rect2((local / 2.0).floor() * 2.0, Vector2(2.0, 2.0)), c)


## Traço da trinca `pts` (fração do retângulo do sprite) em pixels de arte: escuro, com 1 pixel claro ao lado.
func _crack(pts: Array[Vector2], t: Transform2D, rect: Rect2, ink: Color, light: Color) -> void:
	for i in pts.size() - 1:
		var a := t * (rect.position + rect.size * pts[i])
		var b := t * (rect.position + rect.size * pts[i + 1])
		var n := maxi(1, int(a.distance_to(b) / 2.0))
		for k in n + 1:
			var p := a.lerp(b, float(k) / float(n))
			_sign_px(_rid_over, p + Vector2(2.0, 0.0), light)
			_sign_px(_rid_over, p, ink)


## Flocos de Frio sobre o jogador (regra Geada): um floco hexagonal 5×5 por acerto acumulado e um ponto apagado por
## acerto que falta; balançam em degraus.
func _draw_frost(fr: int) -> void:
	if frost <= 0 or _player == null:
		return
	var cap := member.rule.frost_max if member.rule != null else 3
	var base := hazards.to_local(_player.global_position) + Vector2(0.0, -58.0)
	var ink := _sign_ink()
	var light := _sign_light()
	for k in cap:
		var c := base + Vector2((float(k) - float(cap - 1) * 0.5) * 14.0, -2.0 if (fr + k * 3) % 8 < 4 else 0.0)
		c = (c / 2.0).floor() * 2.0
		if k >= frost:
			RenderingServer.canvas_item_add_rect(_rid_top, Rect2(c, Vector2(2.0, 2.0)), Color(_color, 0.6))
			continue
		for q in FLAKE_PX:
			RenderingServer.canvas_item_add_rect(_rid_top, Rect2(c + Vector2(q.x + 1, q.y + 1) * 2.0, Vector2(2.0, 2.0)), ink)
		for q in FLAKE_PX:
			RenderingServer.canvas_item_add_rect(_rid_top, Rect2(c + Vector2(q.x, q.y) * 2.0, Vector2(2.0, 2.0)), light if q.z == 2 else _color)


# --- Kit da Liga (plano 2026-12-12-elite-quatro-ataques, E0 e E1) ---

## Por quadro: movimento do jogador, Frio, Bocejo, espelho, rótulo e a linha do tempo dos combos.
func _kit_tick(delta: float) -> void:
	var p := _player.global_position
	_ctx.motion = _ctx.motion.lerp((p - _prev_p) / maxf(delta, 0.0001), 0.25)
	_prev_p = p
	_ctx.player = _player
	if move_label_t > 0.0:
		move_label_t = maxf(0.0, move_label_t - delta)
	if _mirror_t > 0.0:
		_mirror_t -= delta
		if _mirror_t <= 0.0:
			_mirror_left = 0
	# Frio (regra de Lorelei): cada acerto soma; no máximo, lentidão e zera. Some FROST_DECAY s depois do último.
	if hazards.frost_hits > 0:
		frost += hazards.frost_hits
		hazards.frost_hits = 0
		_frost_t = member.rule.frost_decay_s if member.rule != null else 4.0
		var cap := member.rule.frost_max if member.rule != null else 3
		if frost >= cap:
			frost = 0
			_player.set("slow_t", maxf(float(_player.get("slow_t")), member.rule.frost_slow_s if member.rule != null else 1.4))
	elif frost > 0:
		_frost_t -= delta
		if _frost_t <= 0.0:
			frost = 0
	if hazards.drowsy_s > 0.0:
		_drowsy_len = hazards.drowsy_s
		_drowsy_wait = DROWSY_DELAY
		hazards.drowsy_s = 0.0
	if _drowsy_len > 0.0:
		_drowsy_wait -= delta
		if _drowsy_wait <= 0.0:
			_player.set("slow_t", maxf(float(_player.get("slow_t")), _drowsy_len))
			_drowsy_len = 0.0
	if dark_wait > 0.0:
		dark_wait -= delta
		if dark_wait <= 0.0:
			dark_wait = 0.0
			dark_t = dark_len # a escuridão do Pesadelo chegou
	elif dark_t > 0.0:
		dark_t = maxf(0.0, dark_t - delta)
	for k in DECOY_MAX:
		if decoy_t[k] > 0.0:
			decoy_t[k] -= delta
	if _heal_tag != 0 and hazards.hit_tag == _heal_tag:
		# Comedor de Sonhos acertou: cura `heal_hit` da vida máxima, uma vez.
		_heal_tag = 0
		heals += 1
		var mx := float(body.get("max_hp"))
		body.set("hp", minf(mx, float(body.get("hp")) + mx * _heal_k))
	if _drawn:
		_pose_clock += delta
		_ghost_wait -= delta
		if _roll and _dash_phase != 0:
			_roll_a += delta * (ROLL_RUN if _dash_phase == 2 else lerpf(ROLL_SLOW, ROLL_FAST, clampf(1.0 - _dash_left / maxf(_dash_windup, 0.01), 0.0, 1.0)))
		if _dash_phase == 2 and body.visible and not _dash_mv.flee: # a fuga da Troca de Pele não tapa a pele com o rastro
			_ghost_push(body.global_position)
	if _ctx.tl.left > 0:
		_ev_t += delta
		_run_timeline()
	if beat_n > 0:
		# Ritmo: acende o ponto de cada tempo quando ele bate (o som de batida marca; o finalizador soa mais forte).
		beat_t += delta
		while beat_lit < beat_n and beat_t >= beat_at[beat_lit] - 0.0001:
			beat_lit += 1
			Sfx.at(Sfx.LAND if beat_lit == beat_n else _beat_sfx, body.global_position)
	if op != OP_IDLE:
		_op_tick(delta)
	if _busy_t > 0.0:
		_busy_t -= delta
		if _busy_t <= 0.0:
			_kit_end()


## Passos com tempo (combos e marcas): os genéricos em HazardCasts.do_event; OP_SUB lança o golpe `sub` do kit.
func _run_timeline() -> void:
	var tl := _ctx.tl
	var i := tl.n - 1
	while i >= 0:
		if tl.op[i] != HazardCasts.OP_NONE and _ev_t >= tl.at[i]:
			var o := tl.op[i]
			var src := tl.src[i]
			var arg := tl.i0[i]
			if o == HazardCasts.OP_SUB and arg >= 0 and arg < moves.size() and moves[arg].cast == Gyms.C_DASH and _dash_phase != 0:
				i -= 1
				continue # a investida anterior ainda corre: a próxima espera (Chifre de Gelo)
			var arg1 := tl.i1[i]
			var fa := tl.a[i]
			var fb := tl.b[i]
			tl.done(i)
			var first := hazards.count
			if src >= 0:
				_ctx.tk = _tele_of(moves[src], Gyms.lvl_dmg.size()) # aviso das marcas e raios deste golpe
			if HazardCasts.do_event(_ctx, i, o):
				if src >= 0:
					_post(first, moves[src])
			elif o == HazardCasts.OP_SUB and arg >= 0 and arg < moves.size():
				if moves[arg].if_confused and not _confused():
					cond_skips += 1 # Comedor de Sonhos: só pune quem ficou confuso
				else:
					substeps += 1
					_kit_cast(arg)
			elif o == HazardCasts.OP_OWN:
				_own_event(arg, arg1, fa, fb)
		i -= 1


## Passo próprio da linha do tempo: a parede seguinte do Surfar (golpe `x`, lado `fa`, rumo `fb`) ou a inversão do giro dos
## perigos marcados com `x`.
func _own_event(kind: int, x: int, fa: float, fb: float) -> void:
	match kind:
		OWN_WALL:
			if x < 0 or x >= moves.size():
				return
			var mv := moves[x]
			var first := hazards.count
			HazardCasts.wave_wall(_ctx, Vector2.from_angle(fb), _g(mv.width, 70.0, true), _g(mv.speed, 240.0, true), _g(mv.gap, 90.0, true), mv.gap_min, 0.0, _tele_of(mv, Gyms.lvl_dmg.size()), _kit_dmg(mv), _skin_of(mv), int(fa), mv.push)
			_post(first, mv)
		OWN_FLIP:
			for h in hazards.count:
				if hazards.tag[h] == x:
					hazards.spin[h] = -hazards.spin[h]
		OWN_RUSH:
			if x < 0 or x >= moves.size():
				return
			_rush_line(moves[x], fa)


## Fim do golpe em curso: Exposto (`recover`) e a pausa até o próximo.
func _kit_end() -> void:
	if _cur < 0:
		return
	var mv := moves[_cur]
	_rest = _rest_of(mv)
	if op == OP_BLINK:
		# Sumiço que acaba junto com o golpe (Velocidade Extrema): reaparece antes do Exposto, nunca fica escondido.
		body.global_position = _op_at
		_hide(false)
		op = OP_IDLE
	var rec := mv.recover
	if _fall_mv != null:
		# Chute Alto (sozinho ou no fim da Rasteira): pouso que acertou = o Exposto curto dele; errou = Queda.
		var missed := hazards.hit_tag != _fall_tag
		rec = maxf(rec, _fall_mv.fall if missed else _fall_mv.recover)
		if missed:
			_fall(_fall_mv)
		_fall_mv = null
	knocked = _knock_s > 0.0
	rec = maxf(rec, _knock_s) # bateu num pilar carregado (Usina)
	_knock_s = 0.0
	if rec > 0.0 and op != OP_CHANNEL and op != OP_GUARD: # o Exposto nunca atropela canal nem guarda
		_begin_op(OP_RECOVER, mv, rec)
		body.set("taken_k", Gyms.exposed_k * _taken_base)
		body.set("hold_t", maxf(float(body.get("hold_t")), rec))
	else:
		beat_n = 0
		fallen = false
	_cur = -1


## Peça da arena que acerta o corpo fora da investida (sinos do Ancião Li): larga o golpe e fica Exposto `secs` s. Já no
## chão, não vale de novo.
func stagger(secs: float) -> bool:
	if op == OP_RECOVER or secs <= 0.0:
		return false
	var mv := moves[_cur] if _cur >= 0 else moves[0]
	var hidden := op == OP_BLINK
	halt()
	if hidden:
		_hide(false)
	knocks += 1
	knocked = true
	_rest = _rest_of(mv)
	_begin_op(OP_RECOVER, mv, secs)
	body.set("taken_k", Gyms.exposed_k * _taken_base)
	body.set("hold_t", maxf(float(body.get("hold_t")), secs))
	return true


## Interrompe o golpe em curso (o Moltres vira brasa): corpo à vista, sem perigo pendente e pronto para outro golpe.
func halt() -> void:
	hazards.clear()
	_ctx.tl.clear()
	_dash_phase = 0
	_busy_t = 0.0
	_cur = -1
	_fall_mv = null
	_op_fly = false
	op = OP_IDLE
	_hide(false)
	_lane.queue_redraw()


## Volta a agir já com o golpe de fúria.
func fury_now() -> void:
	if not angry:
		_enrage()
	_fury_next = true
	_rest = 0.8


## Queda do Chute Alto: caído (Exposto mais longo, `fallen` para o visual) e perde `fall_pct` da vida máxima (nunca morre
## disso).
func _fall(mv: Gyms.Move) -> void:
	falls += 1
	fallen = true
	var hp := float(body.get("hp"))
	body.set("hp", maxf(1.0, hp - float(body.get("max_hp")) * mv.fall_pct))
	Parts.burst(get_tree(), Parts.DUST, body.global_position, 6, 110.0, -PI * 0.5, TAU, _puff, 14.0, 0.6)
	Cam.kick_in(get_tree(), 1.0)


## Pausa depois do golpe: `rest` (ou `moves.every`) × dificuldade ÷ min(fator de barras, bar_cd_cap), fúria e Dança.
func _rest_of(mv: Gyms.Move) -> float:
	var base := mv.rest if mv.rest > 0.0 else member.every
	return base * _cd_base / minf(bar_factor, Gyms.bar_cd_cap) * (Gyms.rage_cd_k if angry else 1.0) * _buff_cd


## Escolhe e lança o próximo golpe do kit.
func _kit_next() -> void:
	var i := _pick_kit()
	if i < 0:
		_rest = RETRY
		return
	if not _kit_start(i):
		_rest = RETRY


## Próximo golpe do kit: o de fúria logo ao enfurecer; senão sorteio por peso entre os da fase, sem repetir o último e sem
## os grandes enquanto o evento da câmara avisa ou fere. O recém-liberado pela fase aparece mais (× 1,6, como os lendários).
func _pick_kit() -> int:
	if _fury_next:
		_fury_next = false
		for i in moves.size():
			if moves[i].rage and not moves[i].sub:
				return i
	var busy := _league_busy()
	for i in moves.size():
		var mo := moves[i]
		if mo.reopen and not mo.sub and mo.phase <= phase and _opened[i] < phase and not (busy and mo.big):
			_opened[i] = phase
			return i # sai de novo a cada fase nova (Pedras Furtivas recolocadas)
		if mo.opener and fired[i] == 0 and mo.phase <= phase and not mo.sub and not (busy and mo.big):
			return i # o golpe de abertura da fase sai uma vez, assim que ela chega (Quebra-Concha)
	var ok := 0
	for i in moves.size():
		if _kit_ok(i, busy):
			ok += 1
	if ok == 0:
		return -1
	var skip := _last if ok > 1 else -1
	var total := 0.0
	for i in moves.size():
		if i != skip and _kit_ok(i, busy):
			total += _kit_w(i)
	var roll := Rng.elite.randf() * total
	var pick := -1
	for i in moves.size():
		if i == skip or not _kit_ok(i, busy):
			continue
		pick = i
		roll -= _kit_w(i)
		if roll <= 0.0:
			return i
	return pick


func _kit_ok(i: int, busy: bool) -> bool:
	var mv := moves[i]
	if mv.sub or mv.opener or mv.phase > phase or (mv.rage and not angry):
		return false
	if _confused() and _confuses(mv):
		return false # nada de confusão em cima de confusão (risco 4): sai outro golpe do kit
	return not (busy and mv.big)


## O golpe confunde (ele ou o primeiro passo do combo: a Hipnose do Comedor de Sonhos)?
func _confuses(mv: Gyms.Move) -> bool:
	if mv.onhit == LegendHazards.ON_CONFUSE:
		return true
	return not mv.steps_use.is_empty() and moves[mv.steps_use[0]].onhit == LegendHazards.ON_CONFUSE


## O jogador está confuso agora?
func _confused() -> bool:
	if _player == null:
		return false
	var c: Variant = _player.get("conf_t")
	return c != null and float(c) > 0.0


func _kit_w(i: int) -> float:
	var mv := moves[i]
	return mv.weight * (1.6 if phase > 1 and mv.phase == phase else 1.0)


## O evento da câmara (arena_league) está avisando ou ferindo?
func _league_busy() -> bool:
	if _arena == null or not is_instance_valid(_arena) or _arena.mechanic == null:
		return false
	return _arena.mechanic.has_method("busy") and bool(_arena.mechanic.call("busy"))


## Lança o golpe de topo `i` (com rótulo, contagem e sinal). false: fora de alcance (tenta logo de novo).
func _kit_start(i: int) -> bool:
	var mv := moves[i]
	_ev_t = 0.0
	_ctx.tl.clear()
	_fall_mv = null
	fallen = false
	beat_n = 0
	beat_lit = 0
	beat_t = 0.0
	beat_big = -1
	if _wants_side(mv):
		_combo_sign = 1.0 if Rng.elite.randf() < 0.5 else -1.0
	if mv.cast == Gyms.C_COMBO and member.rule != null and member.rule.beat_pips and mv.steps_use.size() >= 2:
		_set_beats(mv)
	# Espelho: os 2 golpes de topo seguintes (e os passos deles) se repetem nas imagens.
	_mirror_on = _mirror_left > 0 and _mirror_t > 0.0 and mv.cast != Gyms.C_MIRROR
	if _mirror_on:
		_mirror_left -= 1
	var dur := _kit_cast(i)
	if dur < 0.0:
		if _mirror_on:
			_mirror_left += 1
		return false
	_last = i
	_cur = i
	fired[i] += 1
	_busy_t = maxf(dur, 0.01)
	move_label = mv.name
	move_label_t = LABEL_S
	attacked.emit(mv)
	_rest = 1.0e9 # a pausa começa quando o golpe acaba (_kit_end)
	_run_timeline() # passos no instante 0 saem já neste quadro
	return true


## O golpe (ou um passo dele) usa desvio `offset` num padrão de ginásio (abertura do anel, tesoura de linhas)? Então o
## lado sai sorteado uma vez por golpe.
func _wants_side(mv: Gyms.Move) -> bool:
	if mv.offset != 0.0 and mv.cast < Gyms.GYM_PATTERNS:
		return true
	for s in mv.steps_use.size():
		var sub := moves[mv.steps_use[s]]
		if sub.offset != 0.0 and sub.cast < Gyms.GYM_PATTERNS:
			return true
	return false


## Ritmo: um tempo por passo do combo, no instante em que o passo começa a ferir (fim do aviso; na investida com soco,
## a chegada). O último é o finalizador.
func _set_beats(mv: Gyms.Move) -> void:
	var lvl := Gyms.lvl_dmg.size()
	var n := mini(mv.steps_use.size(), BEAT_MAX)
	for s in n:
		var sub := moves[mv.steps_use[s]]
		var t := mv.steps_at[s] + _tele_of(sub, lvl)
		if sub.cast == Gyms.C_DASH and sub.r > 0.0:
			t += _g(sub.act, DASH_TIME, true)
		beat_at[s] = t
	beat_n = n
	beat_big = n - 1


## Dano de um golpe do kit: dmg × k × nível 5 × (dificuldade × ameaça × barras) × buff.
func _kit_dmg(mv: Gyms.Move) -> float:
	return member.dmg * mv.k * _level_k(mv, Gyms.lvl_dmg.size()) * _dmg_k * _buff_dmg


## Lança o golpe `i` do kit (de topo ou passo de combo). Devolve quanto tempo ele ocupa o corpo (−1: fora de alcance).
func _kit_cast(i: int) -> float:
	var mv := moves[i]
	var lvl := Gyms.lvl_dmg.size()
	var from := body.global_position - Vector2(0.0, MUZZLE)
	var p := _player.global_position
	var aim := p - from
	var d := aim.normalized() if aim.length_squared() > 1.0 else Vector2.RIGHT
	var tele := _tele_of(mv, lvl)
	var dmg := _kit_dmg(mv)
	var act := _g(mv.act, ACT, true)
	var sk := _skin_of(mv)
	var first := hazards.count
	var dur := tele + act
	var mim_a := -1 ## 1º perigo repetido pela 1ª imagem do Espelho (e pela 2ª, `mim_b`); -1 sem repetição
	var mim_b := -1
	_ctx.tk = tele
	_ctx.t0 = _ev_t
	_ctx.tl.src_now = i
	_ctx.player = _player
	last_level = lvl
	shots += 1
	match mv.cast:
		Gyms.C_DASH:
			shots -= 1 # _cast conta
			if not _cast(mv, lvl):
				return -1.0
			dur = _dash_windup + _dash_time
		Gyms.C_ROT_CONE:
			HazardCasts.rot_cone(_ctx, from, aim, _g(mv.half, 0.44, true), _g(mv.len, 430.0, true), _g(mv.spin, 1.9, true), _g(mv.lock, 0.3, true), tele, _g(mv.act, 2.0, true), dmg, _skin_or(mv, LegendHazards.SK_BLIZZARD))
			dur = tele + _g(mv.act, 2.0, true)
		Gyms.C_RADIAL_WAVES:
			var waves := maxi(1, mv.waves)
			HazardCasts.radial_waves(_ctx, from, waves, maxi(1, mv.n), _g(mv.spin, 0.31, true), _g(mv.speed, 150.0, true), _g(mv.r, 7.0, true), _g(mv.beat, 0.55, true), tele, _g(mv.life, 3.2, true), dmg, _skin_or(mv, LegendHazards.SK_SHARD))
			dur = tele + _g(mv.beat, 0.55, true) * float(waves - 1) + 0.3
		Gyms.C_DRIFT_ZONES:
			HazardCasts.drift_zones(_ctx, maxi(1, mv.n), _g(mv.orbit, 230.0, true), _g(mv.r, 44.0, true), _g(mv.speed, 46.0, true), 0.7, _g(mv.pull, 70.0, true), tele, _g(mv.life, 5.0, true), dmg, _skin_or(mv, LegendHazards.SK_TWISTER))
		Gyms.C_SECTORS_CLOSE:
			var ring_sk := _e4_skin(RING_KEY) # Blaine: o aro de chamas; os outros, o do Articuno (tingido)
			HazardCasts.sectors_close(_ctx, tele, dmg, true, _skin_or(mv, LegendHazards.SK_SPIKE), ring_sk if ring_sk >= 0 else LegendHazards.SK_FREEZE)
			dur = tele * 2.0 + 0.5 + 1.7
			if mv.leave != Gyms.LEAVE_NONE:
				# Placas nos setores que feriram (Zero Absoluto): `leave_n` por setor, ao longo do meio dele.
				var per := maxi(1, mv.leave_n)
				for sct in 4:
					if sct == _ctx.safe:
						continue
					var ray := Vector2.from_angle(-PI + (PI / 2.0) * (float(sct) + 0.5))
					for q in per:
						var at := _ctx.center + ray * _ctx.arena_r * (float(q) + 1.0) / (float(per) + 1.0)
						_leave_at(at, mv.leave, mv.leave_r, tele + 0.4, mv.leave_life, 0.0, sk)
		Gyms.C_STRIKES:
			var beat := _g(mv.beat, 0.5, true)
			HazardCasts.strikes(_ctx, maxi(1, mv.n), beat, _g(mv.r, 52.0, true), tele, dmg, _skin_or(mv, LegendHazards.SK_THUNDER))
			dur = beat * float(maxi(1, mv.n)) + tele
		Gyms.C_VOLLEY:
			var beat := _g(mv.beat, 0.3, true)
			var volleys := mv.n_phase3 if phase >= 3 and mv.n_phase3 > 0 else maxi(1, mv.waves) # Bola Sombria: 3 salvas na fase 3
			HazardCasts.volley(_ctx, from, (p + _ctx.motion * _g(mv.lock, 0.0, true) - from).angle(), volleys, maxi(1, mv.n), _g(mv.spread, deg_to_rad(14.0), true), _g(mv.speed, 330.0, true), _g(mv.r, 14.0, true), _g(mv.len, 520.0, true), beat, tele, dmg, _skin_or(mv, LegendHazards.SK_SHADOW_BALL))
			dur = tele + beat * float(volleys - 1)
		Gyms.C_MARKS:
			var beat := _g(mv.beat, 0.5, true)
			_ctx.lead = 0.5
			HazardCasts.marks(_ctx, maxi(1, mv.n), beat, _g(mv.r, 56.0, true), 1.0, tele, dmg, false, _skin_or(mv, LegendHazards.SK_PSYCHIC))
			dur = beat * float(maxi(1, mv.n) - 1) + tele + 0.22
		Gyms.C_EDGE_LINES:
			var beat := _g(mv.beat, 0.45, true)
			HazardCasts.edge_lines(_ctx, p, maxi(1, mv.n), _g(mv.r, 220.0, true), _g(mv.len, 520.0, true), _g(mv.width, 34.0, true), beat, tele, dmg, _skin_or(mv, LegendHazards.SK_CLONE), not mv.clones)
			dur = tele + beat * float(maxi(1, mv.n) - 1) + 0.24
			if mv.clones:
				# Desfile Fantasma: cada linha sai de um clone numerado (verdadeiro: tem sombra), na ordem em que cruza.
				for j in range(first, hazards.count):
					hazards.flags[j] |= LegendHazards.F_SHADOW
					_decoy_push(hazards.pos[j], DC_CLONE, tele + beat * float(j - first) + 0.24, j - first)
		Gyms.C_FISSURES:
			var beat := _g(mv.beat, 0.3, true)
			HazardCasts.fissures(_ctx, body.global_position, maxi(1, mv.n), _g(mv.len, 380.0, true), _g(mv.width, 44.0, true), beat, tele, _g(mv.act, 0.6, true), dmg, sk)
			dur = tele + beat * float(maxi(1, mv.n) - 1) + _g(mv.act, 0.6, true)
		Gyms.C_BEAM_SWEEP:
			var turn := _g(absf(mv.spin), 1.0, true) * (1.0 if Rng.elite.randf() < 0.5 else -1.0)
			HazardCasts.beam_sweep(_ctx, from, aim, _g(mv.len, 520.0, true), _g(mv.width, 30.0, true), turn, _g(mv.lock, 0.3, true), tele, _g(mv.act, 0.9, true), dmg, sk)
			dur = tele + _g(mv.act, 0.9, true)
		Gyms.C_WAVE_WALL:
			var walls := mv.n_phase3 if phase >= 3 and mv.n_phase3 > 0 else maxi(1, mv.n)
			var sgn := HazardCasts.wave_wall(_ctx, aim, _g(mv.width, 70.0, true), _g(mv.speed, 240.0, true), _g(mv.gap, 90.0, true), mv.gap_min, 0.0, tele, dmg, sk, 0, mv.push)
			dur = tele + 0.6 # o corpo volta a agir enquanto a onda anda (Raio Confuso junto com ela)
			if walls >= 2:
				# Segunda parede `beat` s depois, com o vão do outro lado do jogador (medido quando ela nasce).
				var beat := _g(mv.beat, 0.9, true)
				_ctx.tl.add(_ev_t + beat, HazardCasts.OP_OWN, OWN_WALL, i, float(-sgn), aim.angle())
				dur += beat
		Gyms.C_MIND_WAVE:
			var speed := _g(mv.speed, 445.0, true)
			var reach := _g(mv.r1, 420.0, true)
			var waves := maxi(1, mv.n)
			var beat := _g(mv.beat, 0.72, true)
			HazardCasts.mind_wave(_ctx, from, reach, _g(mv.width, 24.0, true), _g(mv.gap, 0.42, true), _g(mv.offset, 0.68, true), speed, beat, waves, tele, dmg, _skin_or(mv, LegendHazards.SK_MIND_WAVE))
			dur = tele + reach / speed + (beat if waves > 1 else 0.0)
		Gyms.C_CAGE:
			var gap_mid := (p - body.global_position).angle() # o vão fica do lado oposto ao corpo
			_cage_at = p
			_cage_r = _g(mv.r, 120.0, true)
			HazardCasts.cage(_ctx, p, _cage_r, _g(mv.thick, 34.0, true), gap_mid, _g(mv.gap, 0.5, true), tele, _g(mv.act, 2.6, true), dmg, sk)
			dur = tele + _g(mv.act, 2.6, true)
		Gyms.C_COIL:
			# Em volta do corpo: o anel fecha sobre ele e a saída é seguir a abertura que gira (ou sair do alcance).
			HazardCasts.coil(_ctx, body.global_position, _g(mv.r0, 260.0, true), _g(mv.r1, 90.0, true), _g(mv.thick, 40.0, true), Rng.elite.randf() * TAU, _g(mv.gap, 0.45, true), mv.gap_spin, tele, _g(mv.act, 2.4, true), dmg, sk)
			dur = tele + _g(mv.act, 2.4, true)
		Gyms.C_CROSS:
			HazardCasts.cross(_ctx, p, aim.angle(), _g(mv.len, 320.0, true), _g(mv.width, 40.0, true), tele, act, dmg, sk)
		Gyms.C_ELEMENTAL:
			_cast_elemental(mv, p, tele, act, dmg, sk)
			dur = tele + act + (0.25 if _elem == 0 else 0.0)
		Gyms.C_ORBIT_LAUNCH:
			HazardCasts.orbit_launch(_ctx, body.global_position, maxi(1, mv.n), _g(mv.orbit, 60.0, true), _g(mv.speed, 220.0, true), mv.spin, _g(mv.r, 12.0, true), tele, _g(mv.life, 3.0, true), dmg, sk)
		Gyms.C_EDGE_CONVERGE:
			var stag := _g(mv.stagger, 0.12, true)
			HazardCasts.edge_converge(_ctx, maxi(1, mv.n), stag, _g(mv.speed, 300.0, true), _g(mv.r, 12.0, true), tele, dmg, sk)
			dur = tele + stag * float(maxi(1, mv.n) - 1) + 0.3
			if mv.fakes > 0:
				# Revoada com iscas: as bolas verdadeiras têm sombra; mais `fakes` que vêm da borda e não ferem.
				var reals := hazards.count
				for j in range(first, reals):
					hazards.flags[j] |= LegendHazards.F_SHADOW
				HazardCasts.edge_converge(_ctx, mv.fakes, stag, _g(mv.speed, 300.0, true), _g(mv.r, 12.0, true), tele, 0.0, sk)
				for j in range(reals, hazards.count):
					hazards.make_fake(j, _fake_alpha())
		Gyms.C_DECOYS:
			dur = _cast_decoys(mv, p, tele, dmg, sk)
		Gyms.C_DARK:
			# Pesadelo: a escuridão chega em `tele` s e dura `life` s, com visão de raio `r` em volta do jogador.
			dark_wait = tele
			dark_len = _g(mv.life, 5.0, true)
			dark_r = _g(mv.r, 190.0, true)
			dark_t = 0.0
			HazardCasts.hold(_ctx, tele)
			dur = tele
		Gyms.C_SHRINK:
			var close := _g(mv.act, 1.0, true)
			HazardCasts.shrink(_ctx, _g(mv.r, 200.0, true), close, _g(mv.life, 5.0, true), tele, dmg, sk)
			if body.has_method("play_attack"):
				body.call("play_attack", "Shoot", 1.3)
			HazardCasts.hold(_ctx, tele + 0.35)
			dur = tele + close # o corpo volta a agir enquanto a arena fica pequena
		Gyms.C_RUSH:
			dur = _begin_rush(i, mv, tele)
		Gyms.C_ARENA:
			# O golpe é da arena (Usina: cabos, piso e pilares); ela devolve quanto ele ocupa o corpo.
			if _arena == null or _arena.mechanic == null:
				return -1.0
			if body.has_method("play_attack"):
				body.call("play_attack", "Shoot", 1.3)
			dur = float(_arena.mechanic.call("cast_move", mv, body, tele, dmg, _type_index(mv.type)))
			HazardCasts.hold(_ctx, dur)
		Gyms.C_COMBO:
			dur = _schedule_steps(mv, 0.0)
		Gyms.C_LEAP, Gyms.C_DIVE, Gyms.C_BURROW:
			_begin_air(mv, p, tele, dmg, sk)
		Gyms.C_BLINK, Gyms.C_BLINK_BEHIND:
			dur = _begin_blink(mv, p, tele, dmg, sk)
		Gyms.C_GUARD:
			_begin_op(OP_GUARD, mv, tele)
			body.set("taken_k", mv.guard_k * _taken_base)
			if _e4_skin(GUARD_KEY) >= 0:
				# Película da guarda em volta do corpo (Armadura Ácida): círculo de dano 0, só desenho.
				var zg := hazards.add_circle(body.global_position, CHARGE_R, 0.0, tele, 0.05, 0.0, _color)
				if zg >= 0:
					hazards.skin[zg] = _e4_skin(GUARD_KEY)
			HazardCasts.hold(_ctx, tele)
			dur = maxf(tele, _schedule_steps(mv, 0.0))
		Gyms.C_CHANNEL:
			var secs := _g(mv.channel_secs, tele, true)
			_begin_op(OP_CHANNEL, mv, secs)
			_op_hp = float(body.get("hp"))
			_chan_tag = 0
			if _e4_skin(CHARGE_KEY) >= 0:
				# Pedras que sobem em volta do corpo durante o canal: círculo de dano 0, só desenho (some se o canal quebra).
				var zc := hazards.add_circle(body.global_position, CHARGE_R, 0.0, secs, 0.05, 0.0, _color)
				if zc >= 0:
					_tag_seq += 1
					_chan_tag = _tag_seq
					hazards.tag[zc] = _chan_tag
					hazards.skin[zc] = _e4_skin(CHARGE_KEY)
			HazardCasts.hold(_ctx, secs)
			dur = secs
		Gyms.C_MIRROR:
			var side := d.orthogonal() * _g(mv.len, 150.0, true)
			_mirror_a = _clamp_arena(p + side)
			_mirror_b = _clamp_arena(p - side)
			_mirror_left = 2
			_mirror_t = _g(mv.life, 6.0, true)
			HazardCasts.hold(_ctx, tele)
			dur = tele
		_:
			if mv.cast >= 0 and mv.cast < Gyms.GYM_PATTERNS:
				shots -= 1 # _cast conta
				if mv.reopen:
					_expire_tag(MINE_TAG + i) # as minas novas trocam as antigas
				if not _cast(mv, lvl):
					return -1.0
				dur = tele + act
				if mv.reopen:
					for h in range(first, hazards.count):
						hazards.tag[h] = MINE_TAG + i
				if mv.chase > 0.0:
					# Furacão: a zona segue o jogador a `chase` px/s depois do aviso (LegendHazards: círculo com F_HOME).
					for h in range(first, hazards.count):
						if hazards.kind[h] == LegendHazards.CIRCLE:
							hazards.flags[h] |= LegendHazards.F_HOME
							hazards.vel[h] = Vector2.RIGHT * mv.chase
				if _mirror_on and _mirror_t > 0.0 and mv.cast != Gyms.C_DASH:
					mim_a = hazards.count
					mimic(_mirror_a, mv, MIRROR_K, _color)
					mim_b = hazards.count
					mimic(_mirror_b, mv, MIRROR_K, _color)
				if mv.flip_at > 0.0 and phase >= mv.flip_phase:
					# Dança Gélida na fase 3: o giro (do corpo e das imagens) inverte `flip_at` s depois do golpe.
					_tag_seq += 1
					for h in range(first, hazards.count):
						hazards.tag[h] = _tag_seq
					_ctx.tl.add(_ev_t + tele + mv.flip_at, HazardCasts.OP_OWN, OWN_FLIP, _tag_seq)
	if mv.cast >= Gyms.C_ROT_CONE and mv.cast < Gyms.C_COMBO and body.has_method("play_attack"):
		body.call("play_attack", "Shoot", 1.3)
		HazardCasts.hold(_ctx, tele + 0.35)
	_post(first, mv)
	if _stage == MISTY and (mv.cast == Gyms.C_PULSE or mv.cast == Gyms.C_CHANNEL):
		# O desenho nasce na cabeça do Psyduck e na joia do Starmie: a altura (px) vai no `reach` do círculo preso ao corpo
		# (a conta do círculo não usa `reach`; `_face` deixou 0, a distância até o corpo).
		var up := (MISTY_HEAD_UP if mv.cast == Gyms.C_PULSE else MISTY_GEM_UP) * _art_px()
		for j in range(first, hazards.count):
			if hazards.kind[j] == LegendHazards.CIRCLE:
				hazards.reach[j] = up
	elif _stage == SURGE and (mv.cast == Gyms.C_PULSE or mv.cast == Gyms.C_CHANNEL):
		# O Voltorb pisca: o desenho precisa do meio e do raio da bola, na escala do sprite (`reach` e `thick` do círculo
		# preso ao corpo, que a conta dele não usa).
		for j in range(first, hazards.count):
			if hazards.kind[j] == LegendHazards.CIRCLE:
				hazards.reach[j] = SURGE_BALL_UP * _art_px()
				hazards.thick[j] = SURGE_BALL_R * _art_px()
	elif (_stage == ERIKA or _stage == SPROUT) and (mv.cast == Gyms.C_CHANNEL or mv.cast == Gyms.C_VORTEX or mv.cast == Gyms.C_BURST or mv.cast == Gyms.C_BEAM):
		# O desenho nasce no corpo: o meio e o raio da Tangela (canal), a boca do Victreebel (a Sucção abre nela; o Ácido
		# sai dela) e a flor do Vileplume (o Raio Solar carrega nela). Vão em campos que a conta do perigo não usa: `reach`
		# do círculo preso ao corpo, `thick` do círculo sem puxão e da linha sem empurrão.
		var own := _e4_skin(CHARGE_KEY if mv.cast == Gyms.C_CHANNEL else mv.id)
		for j in range(first, hazards.count):
			if hazards.skin[j] != own: # a poça que o Ácido deixa não é dele
				continue
			match mv.cast:
				Gyms.C_CHANNEL:
					hazards.reach[j] = ERIKA_BODY_UP * _art_px()
					hazards.thick[j] = ERIKA_BODY_R * _art_px()
				Gyms.C_VORTEX:
					hazards.reach[j] = ERIKA_MOUTH_UP * _art_px()
				Gyms.C_BURST:
					hazards.thick[j] = ERIKA_MOUTH_UP * _art_px()
				Gyms.C_BEAM:
					hazards.thick[j] = ERIKA_FLOWER_UP * _art_px()
	elif _stage == KOGA:
		_koga_dress(first, mv, body.global_position)
	elif _stage == BLAINE and mv.cast == Gyms.C_CHANNEL:
		# Uivo: os arcos sobem da boca e as chamas acendem em volta do corpo (`reach` e `thick` do círculo preso a ele,
		# que a conta dele não usa).
		for j in range(first, hazards.count):
			if hazards.kind[j] == LegendHazards.CIRCLE:
				hazards.reach[j] = BLAINE_HOWL_UP * _art_px()
				hazards.thick[j] = BLAINE_BODY_R * _art_px()
	elif _stage == SABRINA:
		_sabrina_dress(first, mv, body.global_position)
		if mim_a >= 0:
			# Os repetidos pelas imagens do Espelho nascem nelas (o `_post` acima apontou todos para o corpo verdadeiro).
			_sabrina_dress(mim_a, mv, _mirror_a, mim_b)
			_sabrina_dress(mim_b, mv, _mirror_b)
		if mv.cast == Gyms.C_BLINK:
			# O corpo se desmancha onde estava: círculo de dano 0, só desenho.
			var zv := hazards.add_circle(body.global_position, SABRINA_FRAME_R, 0.0, SABRINA_FX_S, 0.05, 0.0, _color)
			if zv >= 0:
				hazards.skin[zv] = _e4_skin(VANISH_KEY)
				hazards.thick[zv] = SABRINA_MID_UP * _art_px()
		elif mv.cast == Gyms.C_MIRROR:
			# A moldura em volta de cada imagem, enquanto ela dura: círculo de dano 0, só desenho.
			for k in 2:
				var zm := hazards.add_circle(_mirror_a if k == 0 else _mirror_b, SABRINA_FRAME_R, 0.0, tele, maxf(_mirror_t - tele, 0.1), 0.0, _color)
				if zm >= 0:
					hazards.skin[zm] = _e4_skin(MIRROR_KEY)
	if mv.fakes > 0 and mv.cast < Gyms.GYM_PATTERNS:
		_deceive(first, mv, p)
	if mv.shed:
		# Troca de Pele: a pele fica onde ele estava; é a cópia verdadeira (com sombra) e explode.
		for j in range(first, hazards.count):
			if hazards.kind[j] == LegendHazards.CIRCLE and (hazards.flags[j] & LegendHazards.F_FAKE) == 0:
				hazards.flags[j] |= LegendHazards.F_SHADOW
				_decoy_push(hazards.pos[j], DC_SHED, hazards.tele[j] + hazards.act[j], 0)
	if mv.heal_hit > 0.0 and hazards.count > first:
		_tag_seq += 1
		_heal_tag = _tag_seq
		_heal_k = mv.heal_hit
		for j in range(first, hazards.count):
			hazards.tag[j] = _heal_tag
	if _drawn:
		_pose_push(mv, d, tele)
	return dur


## Koga: o desenho dos perigos novos do golpe `mv` (índices `first`..) nasce no corpo de quem lança, em `at` (o
## verdadeiro ou um clone de fumaça da arena: os dois saem iguais). Vai em campos que a conta do perigo não usa: no Lodo,
## de onde ele vem (`dir`, `reach`) e a altura da boca (`thick` do círculo sem puxão); no Raio Psíquico, a altura dos
## olhos (`thick` da linha sem empurrão); na Armadura Ácida e na Explosão, o meio e o raio do corpo (`reach` e `thick`
## do círculo preso a ele).
func _koga_dress(first: int, mv: Gyms.Move, at: Vector2) -> void:
	var px := _art_px()
	var lob := _e4_skin("sludge")
	var body_fx := mv.cast == Gyms.C_GUARD or mv.cast == Gyms.C_CHANNEL or mv.cast == Gyms.C_PULSE
	var muk := mv.cast == Gyms.C_GUARD or mv.id == "armor-burst"
	for j in range(first, hazards.count):
		if hazards.kind[j] == LegendHazards.LINE:
			hazards.thick[j] = KOGA_EYES_UP * px
		elif hazards.kind[j] != LegendHazards.CIRCLE:
			continue
		elif hazards.skin[j] == lob:
			var to := hazards.pos[j] - at
			var dist := to.length()
			if dist > 1.0:
				hazards.dir[j] = to / dist
			hazards.reach[j] = dist
			hazards.thick[j] = KOGA_MOUTH_UP * px
		elif body_fx:
			hazards.reach[j] = (KOGA_MUK_UP if muk else KOGA_WEEZ_UP) * px
			hazards.thick[j] = (KOGA_MUK_R if muk else KOGA_WEEZ_R) * px


## Sabrina: o desenho dos perigos novos do golpe `mv` (índices `first`..) nasce no corpo de quem lança, com o pé em `at`
## (o verdadeiro ou uma imagem do Espelho: os dois saem iguais). Vai em campos que a conta do perigo não usa: na linha, a
## altura de onde sai o feixe (`thick`, sem empurrão); no cone do Teletransporte, a do meio do corpo (`thick`); no anel, os
## px de mundo por pixel de arte (`rad`: as colheres do Alakazam); na bola da Cinese, o raio da roda (`reach`); na
## Confusão e na Cena Muda, de onde vem (`dir`, `reach`) e a altura da mão (`thick` do círculo sem puxão); no canal, o
## desenho do golpe (Recuperação), o meio e o raio do corpo (`reach` e `thick` do círculo preso a ele). `last`: só até
## este índice (os repetidos por uma imagem).
func _sabrina_dress(first: int, mv: Gyms.Move, at: Vector2, last := -1) -> void:
	var px := _art_px()
	var src_up := float(SABRINA_SRC_UP.get(member.dex, SABRINA_MID_UP)) * px
	var conf := _e4_skin("confusion")
	var slap := _e4_skin("mime-hit")
	for j in range(first, hazards.count if last < 0 else last):
		match hazards.kind[j]:
			LegendHazards.LINE:
				hazards.thick[j] = src_up
			LegendHazards.CONE:
				hazards.thick[j] = SABRINA_MID_UP * px
			LegendHazards.RING:
				hazards.rad[j] = px
			LegendHazards.BOLT:
				if mv.cast == Gyms.C_ORBIT_LAUNCH:
					hazards.reach[j] = _g(mv.orbit, 60.0, true)
			LegendHazards.CIRCLE:
				if hazards.skin[j] == conf or hazards.skin[j] == slap:
					var to := hazards.pos[j] - at
					var dist := to.length()
					if dist > 1.0:
						hazards.dir[j] = to / dist
					hazards.reach[j] = dist
					hazards.thick[j] = src_up
				elif mv.cast == Gyms.C_CHANNEL:
					var own := _e4_skin(mv.id)
					if own >= 0:
						hazards.skin[j] = own
					hazards.reach[j] = SABRINA_MID_UP * px
					hazards.thick[j] = SABRINA_BODY_R * px


## Px de mundo por pixel de arte do sprite do corpo (sem a pose do golpe).
func _art_px() -> float:
	if _sprite == null:
		return PmdSprite.ART
	var mul: Variant = _sprite.get("art_mul")
	return PmdSprite.ART * float(mul) if mul != null else absf(_sprite.scale.y)


## Alfa das cópias-isca (Rule.fake_alpha da Agatha).
func _fake_alpha() -> float:
	return member.rule.fake_alpha if member.rule != null else 0.5


## Cópia do corpo para o visual (DC_*), no lugar livre ou no que acaba primeiro.
func _decoy_push(at: Vector2, kind: int, secs: float, ord: int) -> void:
	var slot := -1
	for k in DECOY_MAX:
		if decoy_t[k] <= 0.0:
			slot = k
			break
		if slot < 0 or decoy_t[k] < decoy_t[slot]:
			slot = k
	decoy_at[slot] = at
	decoy_t[slot] = secs
	decoy_life[slot] = secs
	decoy_kind[slot] = kind
	decoy_ord[slot] = ord


## Engano nos padrões de ginásio (Sombra Noturna): o verdadeiro ganha F_SHADOW e `fakes` iscas. No círculo, o par fica em
## volta do ponto em que o golpe nasceu, a `fake_d`/2 de cada lado num rumo sorteado: os dois cobrem o jogador e só um fere.
func _deceive(first: int, mv: Gyms.Move, p: Vector2) -> void:
	var last := hazards.count
	for j in range(first, last):
		if hazards.dmg[j] <= 0.0 or (hazards.flags[j] & LegendHazards.F_FAKE) != 0:
			continue
		hazards.flags[j] |= LegendHazards.F_SHADOW
		var c := hazards.pos[j]
		var u := Vector2.from_angle(Rng.elite.randf() * TAU)
		var half := mv.fake_d * 0.5
		if hazards.kind[j] == LegendHazards.CIRCLE:
			hazards.pos[j] = c + u * half
			_face(j)
		for f in mv.fakes:
			var z := hazards.copy_fake(j, _fake_alpha())
			if z >= 0 and hazards.kind[z] == LegendHazards.CIRCLE:
				hazards.pos[z] = c + u.rotated(TAU * float(f + 1) / float(mv.fakes + 1)) * half


## Duplicata: `n` corpos a `dist` px do jogador, cada um mirando uma linha nele; só o verdadeiro (o próprio corpo, que
## some e reaparece lá) tem sombra e fere. As cópias (DC_FAKE) e as linhas delas são iscas.
func _cast_decoys(mv: Gyms.Move, p: Vector2, tele: float, dmg: float, sk: int) -> float:
	var n := maxi(2, mv.n)
	var a := Rng.elite.randf() * TAU
	var real := Rng.elite.randi() % n
	var dist := _g(mv.dist, 170.0, true)
	var act := _g(mv.act, 0.35, true)
	var real_at := body.global_position
	for k in n:
		var at := _clamp_arena(p + Vector2.from_angle(a + TAU * float(k) / float(n)) * dist)
		var z := hazards.add_line(at, p - at, _g(mv.len, 420.0, true), _g(mv.width, 40.0, true), 0.0, tele, act, dmg, _color, LegendHazards.F_AIM)
		if z >= 0:
			hazards.skin[z] = sk
			hazards.ring0[z] = _g(mv.lock, 0.25, true)
			if k == real:
				hazards.flags[z] |= LegendHazards.F_SHADOW
			else:
				hazards.make_fake(z, _fake_alpha())
		if k == real:
			real_at = at
		else:
			_decoy_push(at, DC_FAKE, tele + act, k)
	_op_at = real_at
	blink_to = real_at
	_blink_from = body.global_position
	_begin_op(OP_BLINK, mv, BLINK_S)
	_hide(true)
	body.set("hold_t", maxf(tele, BLINK_S) + 0.2)
	return maxf(tele, BLINK_S) + act


## Skin dos casts do kit: a do integrante (E4_SKINS, família elite); fora da tabela, a do tipo do golpe (ginásio).
func _skin_of(mv: Gyms.Move) -> int:
	var e4 := _e4_skin(mv.id)
	if e4 >= 0:
		return e4
	var t := _type_index(mv.type)
	return LegendHazards.SK_GYM0 + t if t >= 0 and t < LegendHazards.GYM_TYPES else LegendHazards.SK_BASIC


## Skin dos casts reaproveitados de lendário: a do integrante, se houver; senão a do lendário `legend` (sai tingida).
func _skin_or(mv: Gyms.Move, legend: int) -> int:
	var e4 := _e4_skin(mv.id)
	return e4 if e4 >= 0 else legend


## Skin da Liga para a chave `id` (golpe, LEAVE_ICE_KEY, LEAVE_FIRE_KEY ou elemento do soco) no integrante deste Pokémon; -1 sem desenho próprio.
func _e4_skin(id: String) -> int:
	if _stage < 0 or _stage >= E4_SKINS.size():
		return -1
	var n: Variant = E4_SKINS[_stage].get(id)
	return -1 if n == null else LegendHazards.SK_E4_0 + LegendHazards.E4_PER_STAGE * _stage + int(n)


## Lugar do líder de ginásio de `m` nas tabelas dos golpes desenhados (LEADER_STAGE); -1: ginásio com o visual por tipo.
static func leader_stage(m: Gyms.Member) -> int:
	for site: String in LEADER_STAGE:
		var g := Gyms.fight_of(site)
		if g != null and g.team.has(m):
			return int(LEADER_STAGE[site])
	return -1


## O mesmo para um ginásio ou câmara da Liga inteiros (aquecimento dos shaders no cartão de apresentação).
static func skin_stage(g: Gyms.Gym) -> int:
	return g.league_stage if g.league_stage >= 0 else int(LEADER_STAGE.get(g.site, -1))


## Famílias de shader que o kit de `m` (integrante `stage`) usa: ginásio, elite e as de lendário reaproveitadas. Para o
## aquecimento na entrada (LegendHazardArt._warm_up) e no cartão de apresentação (GymBattle, com o jogo parado).
static func kit_families(m: Gyms.Member, stage: int) -> PackedInt32Array:
	var out := PackedInt32Array([LegendHazardArt.GYM_FAMILY, LegendHazardArt.ELITE_FAMILY])
	var table: Dictionary = E4_SKINS[stage] if stage >= 0 and stage < E4_SKINS.size() else {}
	for mv in m.kit:
		var legend := -1
		match mv.cast:
			Gyms.C_ROT_CONE:
				legend = LegendHazards.SK_BLIZZARD
			Gyms.C_RADIAL_WAVES:
				legend = LegendHazards.SK_SHARD
			Gyms.C_DRIFT_ZONES:
				legend = LegendHazards.SK_TWISTER
			Gyms.C_SECTORS_CLOSE:
				legend = LegendHazards.SK_FREEZE # o anel fica com a skin do Articuno
			Gyms.C_STRIKES:
				legend = LegendHazards.SK_THUNDER
			Gyms.C_VOLLEY:
				legend = LegendHazards.SK_SHADOW_BALL
			Gyms.C_MARKS:
				legend = LegendHazards.SK_PSYCHIC
			Gyms.C_EDGE_LINES:
				legend = LegendHazards.SK_CLONE
			Gyms.C_MIND_WAVE:
				legend = LegendHazards.SK_MIND_WAVE
		if legend < 0 or (table.has(mv.id) and mv.cast != Gyms.C_SECTORS_CLOSE):
			continue
		var f := LegendHazardArt.family_of(legend)
		if not out.has(f):
			out.append(f)
	return out


## Combo: grava os passos `steps` (golpes `sub`) na linha do tempo a partir de `t0`. Devolve até quando o combo ocupa.
func _schedule_steps(mv: Gyms.Move, t0: float) -> float:
	var end := t0
	for s in mv.steps_use.size():
		var at := t0 + mv.steps_at[s]
		var sub := moves[mv.steps_use[s]]
		_ctx.tl.add(_ev_t + at, HazardCasts.OP_SUB, mv.steps_use[s])
		end = maxf(end, at + _tele_of(sub, Gyms.lvl_dmg.size()) + _g(sub.act, ACT, true))
	return end


## Socos Elementais: ciclo fixo fogo → gelo → trovão. Fogo deixa poça, gelo deixa lento, trovão solta mais 2 círculos.
func _cast_elemental(mv: Gyms.Move, p: Vector2, tele: float, act: float, dmg: float, sk: int) -> void:
	var own := _e4_skin(PUNCH_ICE_KEY if _elem == 1 else PUNCH_THUNDER_KEY) if _elem > 0 else -1
	if own >= 0:
		sk = own # o desenho do elemento (só a skin muda)
	var i := HazardCasts.elemental(_ctx, p, _g(mv.r, 62.0, true), tele, act, dmg, sk)
	match _elem:
		0:
			if i >= 0:
				_leave_at(hazards.pos[i], Gyms.LEAVE_FIRE, mv.leave_r, tele + act, _g(mv.leave_life, 2.5, true), dmg * mv.leave_k, sk)
		1:
			if i >= 0:
				hazards.onhit[i] = LegendHazards.ON_SLOW
				hazards.onhit_s[i] = _g(mv.onhit_s, 1.2, true)
		2:
			for s in 2:
				var at := p + Vector2.from_angle(Rng.elite.randf() * TAU) * 90.0
				_skin_at(hazards.add_circle(at, 40.0, 0.25, tele, act, dmg, _color), sk)
	_elem = (_elem + 1) % 3


## Perigos com a marca `tg` passam para `at` (o soco no fim da investida segue a pista).
func _move_tagged(tg: int, at: Vector2) -> void:
	for h in hazards.count:
		if hazards.tag[h] == tg:
			hazards.pos[h] = at
			_face(h)


## Círculo `i` de um integrante desenhado: de onde vem o golpe (o desenho aponta do corpo para o alvo, em `dir`) e a que
## distância está o corpo (`reach`, que o círculo não usa na conta).
func _face(i: int) -> void:
	if not _drawn or i < 0 or hazards.kind[i] != LegendHazards.CIRCLE:
		return
	if op == OP_BLINK:
		return # sumido: o golpe sai do ponto de chegada (o `_begin_blink` já apontou o desenho)
	var to := hazards.pos[i] - body.global_position
	var dist := to.length()
	if dist > 1.0:
		hazards.dir[i] = to / dist
	hazards.reach[i] = dist


## Perigos com a marca `tg` acabam no próximo passo do LegendHazards.
func _expire_tag(tg: int) -> void:
	for h in hazards.count:
		if hazards.tag[h] == tg:
			hazards.t[h] = hazards.tele[h] + hazards.act[h]


func _skin_at(i: int, sk: int) -> void:
	if i >= 0:
		hazards.skin[i] = sk


## Poça que fica no chão depois do golpe (`leave`): gelo (sem dano, lentidão), veneno ou fogo (dano por tique).
func _leave_at(at: Vector2, kind: int, r: float, delay: float, life: float, dmg: float, sk: int) -> void:
	var z := hazards.add_circle(at, r, delay, 0.05, life, 0.0 if kind == Gyms.LEAVE_ICE else dmg, _color, LegendHazards.F_ZONE)
	if z < 0:
		return
	var own := -1 # placa de gelo da Lorelei, poça de fogo do Bruno, poça de veneno da Agatha
	if kind == Gyms.LEAVE_ICE:
		own = _e4_skin(LEAVE_ICE_KEY)
	elif kind == Gyms.LEAVE_FIRE:
		own = _e4_skin(LEAVE_FIRE_KEY)
	elif kind == Gyms.LEAVE_POISON:
		own = _e4_skin(LEAVE_POISON_KEY)
	hazards.skin[z] = own if own >= 0 else sk
	if kind == Gyms.LEAVE_ICE:
		hazards.onhit[z] = LegendHazards.ON_SLOW
		hazards.onhit_s[z] = 0.6


## Perigos novos do golpe (índices `first`..): efeito de acerto, dano fixo (100% real) e poças.
func _post(first: int, mv: Gyms.Move) -> void:
	var last := hazards.count
	for j in range(first, last):
		_face(j)
		if (hazards.flags[j] & LegendHazards.F_FAKE) != 0:
			continue # a isca não ganha dano, efeito, empurrão nem poça
		if mv.onhit != LegendHazards.ON_NONE and hazards.onhit[j] == LegendHazards.ON_NONE:
			hazards.onhit[j] = mv.onhit
			hazards.onhit_s[j] = mv.onhit_s
		if mv.fixed > 0.0:
			hazards.dmg[j] = mv.fixed * _fixed_k
			hazards.true_k[j] = 1.0
		if mv.push > 0.0 and (hazards.flags[j] & LegendHazards.F_PULL) == 0 and hazards.kind[j] != LegendHazards.RING:
			# Empurrão: F_PULL com força negativa afasta do centro; na linha que anda, arrasta no sentido dela.
			hazards.flags[j] |= LegendHazards.F_PULL
			hazards.thick[j] = mv.push if hazards.kind[j] == LegendHazards.LINE else -mv.push
		if mv.leave != Gyms.LEAVE_NONE and hazards.kind[j] == LegendHazards.CIRCLE and hazards.dmg[j] > 0.0 and mv.cast != Gyms.C_ELEMENTAL:
			_leave_at(hazards.pos[j], mv.leave, mv.leave_r, hazards.tele[j] + hazards.act[j] - hazards.t[j], mv.leave_life, hazards.dmg[j] * mv.leave_k, hazards.skin[j])


func _begin_op(o: int, mv: Gyms.Move, secs: float) -> void:
	op = o
	_op_mv = mv
	_op_t = secs


## Salto, mergulho ou cavar: a sombra (círculo avisado) segue o jogador até `lock` s antes e o corpo cai nela.
## Mergulho e cavar somem com o corpo; cavar segue a `speed` px/s (rachaduras) em vez de colar no jogador.
func _begin_air(mv: Gyms.Move, p: Vector2, tele: float, dmg: float, sk: int) -> void:
	_tag_seq += 1
	_op_tag = _tag_seq
	_op_at = p if mv.cast != Gyms.C_BURROW else body.global_position
	_op_dmg = dmg
	_op_sk = sk
	_op_hidden = mv.cast != Gyms.C_LEAP
	_op_hide = tele - mv.sink
	_op_dust = 0.0
	_op_fly = false
	dig_n = 0
	_dig_t = 0.0
	var i := hazards.add_circle(_op_at, _g(mv.r, 72.0, true), 0.0, tele, _g(mv.act, ACT, true), dmg, _color)
	if i >= 0:
		hazards.skin[i] = sk
		hazards.tag[i] = _op_tag
		hazards.ring0[i] = _g(mv.lock, 0.35, true) # só o desenho (`lock_t`): a mira travada aparece junto com a sombra parada
		_face(i)
	_begin_op(OP_AIR, mv, tele)
	body.set("hold_t", tele + 0.3)
	if body.has_method("play_attack"):
		body.call("play_attack", "Charge", 1.15)
	if _op_hidden and mv.sink <= 0.0:
		_hide(true)


## Corpo debaixo da terra ou no céu: invisível (o Combat ignora nó invisível, então os tiros não o miram) e sem receber
## dano (o que já estava a caminho, queimadura e veneno incluídos). Na volta, o dano recebido de antes.
func _hide(on: bool) -> void:
	body.visible = not on
	body.set("taken_k", 0.0 if on else _taken_base)


## Some BLINK_S s (invisível e sem receber dano, como no Cavar) e reaparece: atrás do jogador pela direção do movimento
## (`blink_behind`) ou a `dist` px dele, do lado do corpo (`blink`). Com `r`, um círculo avisado a `ahead` px do ponto de
## chegada, rumo ao jogador (Soco Sombrio); com `half`, um cone saindo do ponto de chegada para o jogador (Lambida). Com
## `fakes` (Engano): o golpe verdadeiro tem sombra e as iscas (perigo e cópia do corpo) surgem do lado oposto do jogador.
func _begin_blink(mv: Gyms.Move, p: Vector2, tele: float, dmg: float, sk: int) -> float:
	var dist := _g(mv.dist, 90.0, true)
	var back := -_ctx.motion.normalized() if _ctx.motion.length_squared() > 100.0 else (body.global_position - p).normalized()
	if mv.cast == Gyms.C_BLINK:
		back = (body.global_position - p).normalized()
	if back == Vector2.ZERO:
		back = Vector2.UP
	_op_at = _clamp_arena(p + back * dist)
	blink_to = _op_at
	var act := _g(mv.act, ACT, true)
	var z := -1
	if mv.half > 0.0:
		z = hazards.add_cone(_op_at, p - _op_at, mv.half, _g(mv.len, 140.0, true), 0.0, tele, act, dmg, _color, LegendHazards.F_AIM)
		if z >= 0:
			hazards.ring0[z] = _g(mv.lock, 0.2, true)
	elif mv.width > 0.0:
		# Hiper-raio Aéreo (Aerodactyl): da borda onde ele reaparece, um feixe de borda a borda que mira o jogador até
		# `lock` s antes.
		z = hazards.add_line(_op_at, p - _op_at, _g(mv.len, 2.0 * _ctx.arena_r, true), mv.width, 0.0, tele, act, dmg, _color, LegendHazards.F_AIM)
		if z >= 0:
			hazards.ring0[z] = _g(mv.lock, 0.3, true)
	elif mv.r > 0.0:
		var hc := _op_at
		if mv.ahead > 0.0:
			hc = _op_at + (p - _op_at).normalized() * mv.ahead # o soco sai da sombra rumo ao jogador
		z = hazards.add_circle(hc, mv.r, 0.0, tele, act, dmg, _color)
		if z >= 0 and _drawn and hc != _op_at: # só desenho: o punho vem de onde o corpo reaparece
			hazards.dir[z] = (hc - _op_at).normalized()
			hazards.reach[z] = hc.distance_to(_op_at)
	_skin_at(z, sk)
	if z >= 0 and mv.fakes > 0:
		hazards.flags[z] |= LegendHazards.F_SHADOW
		for f in mv.fakes:
			# A isca: o mesmo golpe e uma cópia do corpo do outro lado do jogador (na frente de quem foge).
			var turn := TAU * float(f + 1) / float(mv.fakes + 1)
			var y := hazards.copy_fake(z, _fake_alpha())
			if y >= 0:
				hazards.pos[y] = p + (hazards.pos[z] - p).rotated(turn)
				hazards.dir[y] = hazards.dir[z].rotated(turn)
				hazards.reach[y] = hazards.reach[z]
			_decoy_push(_clamp_arena(p + (_op_at - p).rotated(turn)), DC_FAKE, maxf(tele, BLINK_S) + act, f)
	_blink_from = body.global_position
	_begin_op(OP_BLINK, mv, BLINK_S)
	_hide(true)
	body.set("hold_t", maxf(tele, BLINK_S) + 0.2)
	if body.has_method("play_attack"):
		body.call("play_attack", "Charge", 1.15)
	return maxf(tele, BLINK_S) + act


## Ponto `at` dentro da arena e fora dos blocos (pouso e chegada).
func _clamp_arena(at: Vector2) -> Vector2:
	var r := float(body.get("radius")) if body.get("radius") != null else 20.0
	var out := at
	if _arena != null or kit: # kit = Liga: o disco do `_ctx` (nos checks e na captura ele é posto à mão)
		out = _ctx.center + (out - _ctx.center).limit_length(maxf(0.0, _ctx.arena_r - r))
	if ArenaGrid.active and ArenaGrid.blocks(out, LAND_R):
		out = ArenaGrid.nearest_free(out, LAND_R)
	return out


## Operação de corpo em curso (o cérebro não escolhe golpe enquanto isto roda).
func _op_tick(delta: float) -> void:
	_op_t -= delta
	match op:
		OP_AIR:
			var mv := _op_mv
			var lock := _g(mv.lock, 0.35, true)
			if mv.cast == Gyms.C_LEAP and _op_t <= lock:
				# Salto: a sombra travou; o corpo voa até ela nos últimos `lock` s (o arco no ar é do passo visual).
				if not _op_fly:
					_op_fly = true
					_op_from = body.global_position
					_op_land = _clamp_arena(_op_at)
				body.global_position = _op_from.lerp(_op_land, clampf(1.0 - _op_t / maxf(lock, 0.01), 0.0, 1.0))
			if _op_hidden and body.visible and _op_t > 0.0 and _op_t <= _op_hide:
				_hide(true) # fim da entrada (`sink`): agora some
			if _op_hidden and not body.visible and mv.cast == Gyms.C_BURROW and _op_t > 0.0:
				_dig_t -= delta
				if _dig_t <= 0.0:
					_dig_t = DIG_EVERY
					_trail_push(_op_at)
			if _op_t > lock:
				var p := _player.global_position
				if mv.cast == Gyms.C_BURROW:
					_op_at = _op_at.move_toward(p, _g(mv.speed, 170.0, true) * delta)
					_op_dust -= delta
					if _op_dust <= 0.0:
						_op_dust = 0.12
						Parts.burst(get_tree(), Parts.DEBRIS, _op_at, 2, 60.0, -PI * 0.5, 1.6, Color(0.42, 0.33, 0.24), 3.0, 0.4, _op_at.y + 4.0)
				else:
					_op_at = p
				for h in hazards.count:
					if hazards.tag[h] == _op_tag:
						hazards.pos[h] = _op_at
						_face(h)
			if _op_t <= 0.0:
				body.global_position = _op_land if _op_fly else _clamp_arena(_op_at)
				_op_fly = false
				if _op_hidden:
					_hide(false)
				if mv.fall > 0.0:
					_fall_mv = mv # acertou ou não: decide no fim do golpe, depois do impacto
					_fall_tag = _op_tag
				Parts.burst(get_tree(), Parts.DUST, body.global_position, 4, 90.0, -PI * 0.5, TAU, _puff, 14.0, 0.5)
				Cam.kick_in(get_tree(), 1.2)
				op = OP_IDLE
				_hits_pillar(true)
		OP_BLINK:
			if _op_t <= 0.0:
				body.global_position = _op_at
				_hide(false)
				op = OP_IDLE
		OP_GUARD:
			if _op_t <= 0.0:
				body.set("taken_k", _taken_base)
				op = OP_IDLE
		OP_CHANNEL:
			var mx := float(body.get("max_hp"))
			if _op_mv.channel_break > 0.0 and _op_hp - float(body.get("hp")) >= _op_mv.channel_break * mx:
				channels_broken += 1
				if _chan_tag != 0:
					for h in hazards.count: # canal quebrado: o desenho sabe pela trava (`lock_t`), que o círculo não usa
						if hazards.tag[h] == _chan_tag:
							hazards.ring0[h] = 1.0
					_expire_tag(_chan_tag)
				body.set("hold_t", 0.0)
				Parts.burst(get_tree(), Parts.SPARK, body.global_position - Vector2(0, 20), 8, 160.0, -PI * 0.5, TAU, Color(1, 1, 1), 2.0, 0.35)
				op = OP_IDLE
				_busy_t = minf(_busy_t, 0.01)
			elif _op_t <= 0.0:
				_channel_done(_op_mv)
				op = OP_IDLE
		OP_RECOVER:
			body.set("hold_t", maxf(float(body.get("hold_t")), _op_t)) # parado até o fim (a investida que acaba não solta)
			if _op_t <= 0.0:
				body.set("taken_k", _taken_base)
				op = OP_IDLE
				beat_n = 0
				fallen = false
				knocked = false


## Ponto novo da rachadura do Cavar (cheio: descarta o mais antigo).
func _trail_push(at: Vector2) -> void:
	if dig_n >= DIG_TRAIL:
		for k in DIG_TRAIL - 1:
			dig_trail[k] = dig_trail[k + 1]
		dig_n = DIG_TRAIL - 1
	dig_trail[dig_n] = at
	dig_n += 1


## Canal que ninguém interrompeu: cura, mais dano ou mais ritmo (até `channel_max` vezes).
func _channel_done(mv: Gyms.Move) -> void:
	channels_done += 1
	if not mv.steps_use.is_empty(): # Paciência (Brock): o canal que ninguém interrompeu solta o golpe `sub`
		var dur := _kit_cast(mv.steps_use[0])
		_busy_t = maxf(_busy_t, dur)
	match mv.channel_done:
		Gyms.DONE_HEAL:
			var mx := float(body.get("max_hp"))
			body.set("hp", minf(mx, float(body.get("hp")) + mx * mv.channel_val))
		Gyms.DONE_BUFF_DMG:
			if buff_stacks < mv.channel_max:
				buff_stacks += 1
				_buff_dmg = 1.0 + mv.channel_val * float(buff_stacks)
		Gyms.DONE_BUFF_CD:
			# Dança do Dragão: pausa × `value` e velocidade × `spd` por acúmulo, até `max`.
			if buff_stacks < mv.channel_max:
				buff_stacks += 1
				_buff_cd = pow(mv.channel_val, float(buff_stacks))
				_spd_buff = pow(mv.channel_spd, float(buff_stacks))
				body.set("speed", _base_speed * _spd_buff * (Gyms.rage_spd_k if angry else 1.0))
		Gyms.DONE_SMASH:
			# Quebra-Concha: mais rápido e mais frágil até cair.
			_buff_cd *= mv.channel_val
			_taken_base = mv.channel_taken
			body.set("taken_k", _taken_base)


## Exposto (janela de punição) ou Guarda agora? (HUD e checks)
func exposed() -> bool:
	return op == OP_RECOVER


## Recarga do Hiper-raio agora (Exposto depois de um golpe `recharge`)? Visual E4v: fumaça.
func recharging() -> bool:
	return op == OP_RECOVER and _op_mv != null and _op_mv.recharge


## Cambaleando no fim do Ultraje (Exposto depois de um golpe `dazed`)? Visual E4v.
func dazed() -> bool:
	return op == OP_RECOVER and _op_mv != null and _op_mv.dazed


## Velocidade Extrema: o corpo some (como no `blink`, invisível e sem receber dano) durante as `n` travessias, uma a cada
## `beat` s, e reaparece no fim da última. Devolve quanto o golpe ocupa.
func _begin_rush(i: int, mv: Gyms.Move, tele: float) -> float:
	var n := maxi(1, mv.n)
	var beat := _g(mv.beat, 0.55, true)
	var a0 := Rng.elite.randf() * TAU
	var turn := PI - PI / float(n) # cada travessia volta quase pelo lado de onde a anterior saiu
	rush_lines = 0
	for k in n:
		_ctx.tl.add(_ev_t + beat * float(k), HazardCasts.OP_OWN, OWN_RUSH, i, a0 + turn * float(k))
	var dur := tele + beat * float(n - 1) + _g(mv.act, 0.24, true)
	_op_at = body.global_position
	blink_to = _op_at
	_blink_from = body.global_position
	_begin_op(OP_BLINK, mv, dur)
	_hide(true)
	body.set("hold_t", dur + 0.2)
	if body.has_method("play_attack"):
		body.call("play_attack", "Charge", 1.15)
	return dur


## Uma travessia da Velocidade Extrema: linha de borda a borda pela posição prevista do jogador (`lead` s à frente), no
## rumo `ang`. O corpo vai reaparecer no fim dela.
func _rush_line(mv: Gyms.Move, ang: float) -> void:
	var q := _player.global_position + _ctx.motion * mv.lead
	q = _ctx.center + (q - _ctx.center).limit_length(maxf(0.0, _ctx.arena_r - 24.0))
	var d := Vector2.from_angle(ang)
	var first := hazards.count
	hazards.type_a = _type_index(mv.type)
	var z := HazardCasts.chord(_ctx, q, d, _g(mv.width, 56.0, true), 0.0, _tele_of(mv, Gyms.lvl_dmg.size()), _g(mv.act, 0.24, true), _kit_dmg(mv), _skin_of(mv))
	if z >= 0:
		rush_lines += 1
		_op_at = _clamp_arena(hazards.pos[z] + hazards.dir[z] * hazards.reach[z])
		blink_to = _op_at
	_post(first, mv)
