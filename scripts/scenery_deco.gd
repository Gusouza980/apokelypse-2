extends MultiMeshInstance2D

## Decoração do mapa aberto em lote (plano 2026-11-29-visual-cenario, 2.3): capim, flores, juncos,
## pedrinhas, cogumelos e samambaias num único MultiMesh. Colocadas por hash por tile (determinístico);
## nada em muro, água ou tile de árvore, sem colisão. O balanço e o afastar do jogador ficam no shader
## (scenery_deco.gdshader). Mapa infinito (plano 2026-12-08-mapa-infinito): o ClearingMap monta as peças de cada
## pedaço da janela (tile() + pack()) e entrega o buffer da janela inteira (apply()).

const Gen := preload("res://scripts/world_gen.gd")
const SHADER := preload("res://shaders/scenery_deco.gdshader")
const CAVE_ART := preload("res://assets/maps/cerulean.png")
const PLANT_ART := preload("res://assets/maps/power_plant.png")
const FOAM_ART := preload("res://assets/maps/seafoam.png")
const PX := 2
const CELL := 16 ## célula do atlas, em px de arte
const SIZE := CELL * PX ## lado do quad, em px de mundo
const INSTANCE_FLOATS := 12 ## transform 2D (8) + dados customizados (4) por peça no buffer

## As quatro últimas são da mata (Floresta de Viridian, plano kanto K2): tronco caído, moita, cogumelos que brilham e
## teia de aranha. Só aparecem quando o tema do local liga as chances delas (SiteTheme.deco_*).
## BOULDER e CRACK_TUFT são do chão de pedra (Ginásio de Pewter, fatia K3): matacão rachado e matinho que sai de uma fresta
## do piso (a fresta vem desenhada na peça); ligam com SiteTheme.deco_boulder e deco_crack_tuft.
## PALM, BUOY e PUDDLE são do ginásio aquático (Cerulean, fatia K5): palmeirinha num vaso de cerâmica, boia salva-vidas
## largada no piso e uma poça rasa com brilho; ligam com SiteTheme.deco_palm, deco_buoy e deco_puddle.
## GENERATOR, POLE, CABLE e SIGN são do ginásio elétrico (Vermilion, fatia K5b): gerador com lâmpada, poste com
## transformador e lâmpada no alto, rolo de cabo com o plugue e placa de perigo; ligam com SiteTheme.deco_generator,
## deco_pole, deco_cable e deco_sign. As lâmpadas piscam no shader (BLINK_CELLS: pixel de alfa LAMP_A na peça).
## LANTERN, AZALEA, BAMBOO e IRIS são do jardim de Celadon (fatia K5c): lanterna de pedra com a luz acesa, azaleia podada em
## bola com flores, touceira de bambu e íris roxas na beira do lago (no lugar dos juncos); ligam com SiteTheme.deco_lantern,
## deco_azalea, deco_bamboo e deco_iris.
## BARREL, MOSS, BANNER e THORN são de Fuchsia (fatia K5d): barril de veneno vazando, almofada de musgo roxo (deixa lento,
## data/map_mechanics.json `moss`; trocou a poça de lodo em 2026-12-11: no shader, as hastes balançam e se afastam do jogador,
## a almofada afunda 1 px quando pisada, um brilho de vento corre pelo musgo e as cápsulas de esporo pulsam), estandarte
## ninja roxo numa vara e arbusto seco espinhoso; ligam com SiteTheme.deco_barrel, deco_moss, deco_banner e deco_thorn.
## LAMPPOST, HYDRANT, BENCH e CONE são da cidade de Saffron (fatia K5e): poste de ferro com a lanterna acesa (na calçada e
## junto dos prédios), hidrante, banco de praça (na calçada) e cone de trânsito (no asfalto); ligam com
## SiteTheme.deco_lamppost, deco_hydrant, deco_bench e deco_cone. (A lanterna não pisca: `blink_mask` só tem 32 bits.)
## FUMAROLE, MAGMA_ROCK, CHAR_STUMP e RUBBLE são da ilha vulcânica de Cinnabar (fatia K5f): fumarola de enxofre (nas rachas
## do derrame de lava), rocha de magma com as rachas acesas, toco de árvore carbonizado e entulho de tijolos da mansão; ligam
## com SiteTheme.deco_fumarole, deco_magma_rock, deco_char_stump e deco_rubble. A brasa da fumarola e as rachas da rocha
## pulsam no shader (EMBER_CELLS, `ember_mask` das células a partir da 32: pixel de alfa LAMP_A na peça).
## SPOIL, PIPES, BARRIER e RCRATE são do canteiro de obras de Viridian (fatia K5g): monte de terra escavada com a pá
## espetada, pilha de canos de aço, cavalete de obra listrado com a lâmpada de aviso (pulsa no shader, EMBER_CELLS) e
## caixote da Equipe Rocket com o R; ligam com SiteTheme.deco_spoil, deco_pipes, deco_barrier e deco_rcrate.
## Fatia K6: CRYSTAL, GLOWCAP, STALAG e MOONROCK são da caverna do Monte Lua (cristal, cogumelos azuis luminosos,
## estalagmite e pedra da lua; as três que brilham são também luzes da escuridão: LIGHT_CELLS e `lights`); CONSOLE, BEACON,
## RACK e VALVE são do Esconderijo Rocket (painel com telas, giroflex de alerta, rack de servidores e cano com a válvula); GRAVE,
## CANDLES, INCENSE e WREATH são da Torre Pokémon (lápide, velas acesas, incensário e coroa de flores). As luzes de cada uma
## pulsam no shader (EMBER_CELLS). Ligam com SiteTheme.deco_<nome>.
## Fatia K7: SPIRE, FLOATSTONE, SPRING e MONOLITH são da Caverna Cerúlea (agulha de cristal ciano com o miolo violeta, pedra
## que flutua sobre a sombra dela — balança no shader, `float_cell` —, nascente que brilha e monólito com a runa psíquica).
## MOSS_B (2026-12-11) é a segunda almofada de musgo de Fuchsia (outros tufos, sem hastes): o mesmo tipo de chão `moss` e a
## mesma pegada do MOSS, para os canteiros não repetirem a mesma peça.
enum { TUFT, TUFT_SMALL, TUFT_WARM, FLOWER_Y, FLOWER_P, FLOWER_W, REED, PEBBLE, ROCK, MUSHROOM, FERN, LOG, BUSH, GLOW, WEB, BOULDER, CRACK_TUFT, PALM, BUOY, PUDDLE, GENERATOR, POLE, CABLE, SIGN, LANTERN, AZALEA, BAMBOO, IRIS, BARREL, MOSS, BANNER, THORN, LAMPPOST, HYDRANT, BENCH, CONE, FUMAROLE, MAGMA_ROCK, CHAR_STUMP, RUBBLE, SPOIL, PIPES, BARRIER, RCRATE, CRYSTAL, GLOWCAP, STALAG, MOONROCK, CONSOLE, BEACON, RACK, VALVE, GRAVE, CANDLES, INCENSE, WREATH, SPIRE, FLOATSTONE, SPRING, MONOLITH, MOSS_B, CELLS }

## Quanto cada peça balança (0 = parada).
const SWAY: Array[float] = [1.0, 0.8, 1.0, 0.7, 0.7, 0.7, 1.2, 0.0, 0.0, 0.0, 0.6, 0.0, 0.35, 0.0, 0.25, 0.0, 0.5, 0.45, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.3, 0.7, 0.9, 0.0, 0.35, 0.6, 0.15, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.15, 0.0, 0.0, 0.0, 0.0, 0.2]
## Peças com lâmpada que pisca (bit por célula no uniform `blink_mask` do shader) e o alfa que marca o pixel da lâmpada.
const BLINK_CELLS: Array[int] = [GENERATOR, POLE]
## Peças com brasa que pulsa devagar (células a partir da 32, bit = célula − 32 no uniform `ember_mask`).
const EMBER_CELLS: Array[int] = [FUMAROLE, MAGMA_ROCK, BARRIER, CRYSTAL, GLOWCAP, MOONROCK, CONSOLE, BEACON, RACK, CANDLES, INCENSE, SPIRE, FLOATSTONE, SPRING, MONOLITH]
## Peças que iluminam a escuridão da caverna (fatia K6): raio da luz (px de mundo) e tom (0 frio dos cristais, 2 luar).
const LIGHT_CELLS: Array[int] = [CRYSTAL, GLOWCAP, MOONROCK]
const LIGHT_R: Array[float] = [64.0, 50.0, 84.0]
const LIGHT_TONE: Array[float] = [0.0, 0.0, 2.0]
## Altura do miolo da luz acima do pé da peça (px de mundo).
const LIGHT_LIFT := 12.0
const LAMP_A := 0.75

var _player: Node2D
var _mat: ShaderMaterial
## Chances do tema do local (SiteTheme.deco_*; as do mapa de sempre sem local).
var _p_grass_fbm := 0.66
var _p_grass_hash := 0.75
var _p_mushroom := 0.05
var _p_fern := 0.3
var _p_loose_tuft := 0.1
var _p_glow := 0.0
var _p_web := 0.0
var _p_log := 0.0
var _p_bush := 0.0
var _p_stones := 0.0
var _p_boulder := 0.0
var _p_crack_tuft := 0.0
var _p_flowers := 1.0
var _p_reeds := 1.0
var _p_palm := 0.0
var _p_pebbles := 1.0
var _p_buoy := 0.0
var _p_puddle := 0.0
var _p_generator := 0.0
var _p_pole := 0.0
var _p_cable := 0.0
var _p_sign := 0.0
var _p_lantern := 0.0
var _p_azalea := 0.0
var _p_bamboo := 0.0
var _p_iris := 0.0
var _p_barrel := 0.0
var _p_moss := 0.0
var _p_moss_bed := 0.0
var _p_banner := 0.0
var _p_thorn := 0.0
var _p_lamppost := 0.0
var _p_hydrant := 0.0
var _p_bench := 0.0
var _p_cone := 0.0
var _p_fumarole := 0.0
var _p_magma_rock := 0.0
var _p_char_stump := 0.0
var _p_rubble := 0.0
var _p_spoil := 0.0
var _p_pipes := 0.0
var _p_barrier := 0.0
var _p_rcrate := 0.0
var _p_crystal := 0.0
var _p_glowcap := 0.0
var _p_stalag := 0.0
var _p_moonrock := 0.0
var _p_console := 0.0
var _p_beacon := 0.0
var _p_rack := 0.0
var _p_valve := 0.0
var _p_grave := 0.0
var _p_candles := 0.0
var _p_incense := 0.0
var _p_wreath := 0.0
var _p_spire := 0.0
var _p_floatstone := 0.0
var _p_spring := 0.0
var _p_monolith := 0.0
## Luzes das peças que brilham na janela do mapa (x, y, raio, tom), para a escuridão da caverna (Atmosphere). Refeitas só
## quando a janela muda (apply), e só com o tema escuro.
var lights := PackedVector4Array()
var lights_version := 0
var _dark := false
## Usina (plano 2026-12-22-kanto-mapas-secretos, S1v): as peças vêm de PlantLayout e usam a célula grande SPIRE com o atlas
## dela; qual peça é vai no código de `pack`.
var _plant := false
var _foam := false ## Ilhas Espuma (S3v): o mesmo, com as peças de SeafoamArt
var _climb := false ## Estrada Vitória (S4v): o mesmo, com as peças de VictoryArt
var _ruins := false ## Ruínas de Alph (Johto J3): o mesmo, com as peças de AlphArt
var _mall := false ## Ginásio de Goldenrod (Johto J5): o mesmo, com as peças de GoldenrodArt
var _theater := false ## Ginásio de Ecruteak (Johto J7): o mesmo, com as peças de EcruteakArt
var _dojo := false ## Ginásio de Cianwood (Johto J8): o mesmo, com as peças de CianwoodArt
var _glasshouse := false ## Ginásio de Azalea (Johto J4): o mesmo, com as peças de AzaleaArt
var _olivine := false ## Ginásio de Olivine (Johto J9): o mesmo, com as peças de OlivineArt
var _blackthorn := false ## Ginásio de Blackthorn (Johto J12): o mesmo, com as peças de BlackthornArt
var _silver := false ## Monte Prateado (Johto J15): o mesmo, com as peças de SilverArt
var _burned := false ## Torre Queimada (Johto J6): o mesmo, com as peças de BurnedArt
var _winter := false ## Ginásio de Mahogany (Johto J11): o mesmo, com as peças de MahoganyArt
var _lake := false ## Lago da Fúria (Johto J10): o mesmo, com as peças de RageArt
var _whirl := false ## Ilhas Redemoinho (Johto J14): o mesmo, com as peças de WhirlArt
var _belfry := false ## Torre Sino (Johto J13): o mesmo, com as peças de BellArt
var _tower := false ## Torre Sprout (Johto J1): o mesmo, com as peças de SproutArt
var _aerie := false ## Ginásio de Violet (Johto J2): o mesmo, com as peças de VioletArt


func _ready() -> void:
	texture = ImageTexture.create_from_image(_paint_atlas())
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("formations", CAVE_ART)
	material = _mat
	multimesh = _new_multimesh(0)


## Chances do mato do tema do local (chamado pelo ClearingMap antes da janela inicial).
func use_theme(theme: SiteTheme) -> void:
	_p_grass_fbm = theme.deco_grass_fbm
	_p_grass_hash = theme.deco_grass_hash
	_p_mushroom = theme.deco_mushroom
	_p_fern = theme.deco_fern
	_p_loose_tuft = theme.deco_loose_tuft
	_p_glow = theme.deco_glow
	_p_web = theme.deco_web
	_p_log = theme.deco_log
	_p_bush = theme.deco_bush
	_p_stones = theme.deco_stones
	_p_boulder = theme.deco_boulder
	_p_crack_tuft = theme.deco_crack_tuft
	_p_flowers = theme.deco_flowers
	_p_reeds = theme.deco_reeds
	_p_palm = theme.deco_palm
	_p_pebbles = theme.deco_pebbles
	_p_buoy = theme.deco_buoy
	_p_puddle = theme.deco_puddle
	_p_generator = theme.deco_generator
	_p_pole = theme.deco_pole
	_p_cable = theme.deco_cable
	_p_sign = theme.deco_sign
	_p_lantern = theme.deco_lantern
	_p_azalea = theme.deco_azalea
	_p_bamboo = theme.deco_bamboo
	_p_iris = theme.deco_iris
	_p_barrel = theme.deco_barrel
	_p_moss = theme.deco_moss
	_p_moss_bed = theme.deco_moss_bed
	_p_banner = theme.deco_banner
	_p_thorn = theme.deco_thorn
	_p_lamppost = theme.deco_lamppost
	_p_hydrant = theme.deco_hydrant
	_p_bench = theme.deco_bench
	_p_cone = theme.deco_cone
	_p_fumarole = theme.deco_fumarole
	_p_magma_rock = theme.deco_magma_rock
	_p_char_stump = theme.deco_char_stump
	_p_rubble = theme.deco_rubble
	_p_spoil = theme.deco_spoil
	_p_pipes = theme.deco_pipes
	_p_barrier = theme.deco_barrier
	_p_rcrate = theme.deco_rcrate
	_p_crystal = theme.deco_crystal
	_p_glowcap = theme.deco_glowcap
	_p_stalag = theme.deco_stalag
	_p_moonrock = theme.deco_moonrock
	_p_console = theme.deco_console
	_p_beacon = theme.deco_beacon
	_p_rack = theme.deco_rack
	_p_valve = theme.deco_valve
	_p_grave = theme.deco_grave
	_p_candles = theme.deco_candles
	_p_incense = theme.deco_incense
	_p_wreath = theme.deco_wreath
	_p_spire = theme.deco_spire
	_p_floatstone = theme.deco_floatstone
	_p_spring = theme.deco_spring
	_p_monolith = theme.deco_monolith
	_dark = theme.dark > 0.0
	_plant = theme.site == PlantLayout.SITE
	_foam = theme.site == SeafoamLayout.SITE
	_climb = theme.site == VictoryLayout.SITE
	_tower = theme.site == SproutLayout.SITE
	_aerie = theme.site == VioletLayout.SITE
	_ruins = theme.site == AlphLayout.SITE
	_mall = theme.site == GoldenrodLayout.SITE
	_theater = theme.site == EcruteakLayout.SITE
	_dojo = theme.site == CianwoodLayout.SITE
	_glasshouse = theme.site == AzaleaLayout.SITE
	_burned = theme.site == BurnedLayout.SITE
	_winter = theme.site == MahoganyLayout.SITE
	_olivine = theme.site == OlivineLayout.SITE
	_lake = theme.site == RageLayout.SITE
	_whirl = theme.site == WhirlLayout.SITE
	_blackthorn = theme.site == BlackthornLayout.SITE
	_belfry = theme.site == BellLayout.SITE
	_silver = theme.site == SilverLayout.SITE
	if not _dark:
		lights.resize(0)
	if theme.site == SafariLayout.SITE:
		# Peças de SafariLayout, com o atlas e o shader delas: nada do mato de sempre entra.
		texture = SafariLayout.ART
		_mat.shader = preload("res://shaders/scenery_deco_safari.gdshader")
		return
	if theme.site == CeladonLayout.SITE:
		texture = CeladonLayout.ART
		if _mat != null: # sem cena (checks), só os sorteios
			_mat.shader = CeladonLayout.DECO_SHADER
		return
	if theme.site == FuchsiaLayout.SITE:
		texture = FuchsiaLayout.ART
		if _mat != null:
			_mat.shader = FuchsiaLayout.DECO_SHADER
		return
	if _mat != null:
		_mat.set_shader_parameter("glow_cell", GLOW if _p_glow > 0.0 else -1)
		_mat.set_shader_parameter("float_cell", FLOATSTONE if _p_floatstone > 0.0 or _plant or _foam or _climb or _tower or _aerie or _ruins or _mall or _glasshouse or _theater or _dojo or _burned or _winter or _olivine or _lake or _whirl or _blackthorn or _belfry or _silver else -1)
		_mat.set_shader_parameter("plant", _plant or _foam or _climb or _tower or _aerie or _ruins or _mall or _glasshouse or _theater or _dojo or _burned or _winter or _olivine or _lake or _whirl or _blackthorn or _belfry or _silver)
		_mat.set_shader_parameter("foam_set", _foam or _climb or _tower or _aerie or _ruins or _mall or _glasshouse or _theater or _dojo or _burned or _winter or _olivine or _lake or _whirl or _blackthorn or _belfry or _silver)
		_mat.set_shader_parameter("fire_piece", VictoryArt.Piece.BRAZIER if _climb else AlphArt.Piece.TORCH if _ruins else GoldenrodArt.Piece.ESCALATOR if _mall else AzaleaArt.Piece.LAMP if _glasshouse else SilverArt.Piece.FIRE if _silver else -1)
		_mat.set_shader_parameter("bell_piece", SproutArt.Piece.BELL if _tower else -1)
		if _tower:
			_mat.set_shader_parameter("formations", SproutArt.ART)
		elif _aerie:
			_mat.set_shader_parameter("formations", VioletArt.ART)
		elif _ruins:
			_mat.set_shader_parameter("formations", AlphArt.ART)
		elif _mall:
			_mat.set_shader_parameter("formations", GoldenrodArt.ART)
		elif _theater:
			_mat.set_shader_parameter("formations", EcruteakArt.ART)
		elif _dojo:
			_mat.set_shader_parameter("formations", CianwoodArt.ART)
		elif _glasshouse:
			_mat.set_shader_parameter("formations", AzaleaArt.ART)
		elif _olivine:
			_mat.set_shader_parameter("formations", OlivineArt.ART)
		elif _blackthorn:
			_mat.set_shader_parameter("formations", BlackthornArt.ART)
		elif _silver:
			_mat.set_shader_parameter("formations", SilverArt.ART)
		elif _burned:
			_mat.set_shader_parameter("formations", BurnedArt.ART)
		elif _winter:
			_mat.set_shader_parameter("formations", MahoganyArt.ART)
		elif _lake:
			_mat.set_shader_parameter("formations", RageArt.ART)
		elif _whirl:
			_mat.set_shader_parameter("formations", WhirlArt.ART)
		elif _belfry:
			_mat.set_shader_parameter("formations", BellArt.ART)
		elif _plant or _foam or _climb:
			_mat.set_shader_parameter("formations", PLANT_ART if _plant else (FOAM_ART if _foam else VictoryArt.ART))
		_mat.set_shader_parameter("belfry", _belfry)
		_mat.set_shader_parameter("rage_level", RageLayout.level if _lake else -1.0)
		_mat.set_shader_parameter("moss_cell", MOSS if _p_moss > 0.0 else -1)
		_mat.set_shader_parameter("moss_cell_b", MOSS_B if _p_moss > 0.0 else -1)
		var mask := 0
		for c in BLINK_CELLS:
			mask |= 1 << c
		_mat.set_shader_parameter("blink_mask", mask)
		var embers := 0
		for c in EMBER_CELLS:
			embers |= 1 << (c - 32)
		_mat.set_shader_parameter("ember_mask", embers)
		_mat.set_shader_parameter("deco_tint", Vector3(theme.deco_tint.r, theme.deco_tint.g, theme.deco_tint.b))


func _process(_delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player == null:
			return
	_mat.set_shader_parameter("push", _player.global_position)


## Troca as peças desenhadas pelo buffer `buf` (12 floats por peça) que cobre `area` do mundo.
func apply(buf: PackedFloat32Array, area: Rect2) -> void:
	var mm := multimesh
	mm.instance_count = buf.size() / INSTANCE_FLOATS
	if not buf.is_empty():
		mm.buffer = buf
	mm.custom_aabb = AABB(Vector3(area.position.x, area.position.y, -1.0), Vector3(area.size.x, area.size.y, 2.0))
	if _dark:
		_collect_lights(buf)


## Luzes das peças que brilham no buffer da janela (fatia K6): uma passada pelo buffer, só quando a janela muda.
func _collect_lights(buf: PackedFloat32Array) -> void:
	lights.resize(0)
	var n := buf.size() / INSTANCE_FLOATS
	for i in n:
		var o := i * INSTANCE_FLOATS
		if _climb:
			if int(buf[o + 9]) == VictoryArt.Piece.BRAZIER:
				lights.append(Vector4(buf[o + 10], buf[o + 11] - VictoryArt.LIGHT_LIFT, 190.0, 1.0))
			continue
		if _tower:
			if int(buf[o + 9]) == SproutArt.Piece.ANDON:
				lights.append(Vector4(buf[o + 10], buf[o + 11] - SproutArt.LIGHT_LIFT, 170.0, 1.0))
			continue
		if _ruins:
			if int(buf[o + 9]) == AlphArt.Piece.TORCH:
				lights.append(Vector4(buf[o + 10], buf[o + 11] - AlphArt.LIGHT_LIFT, 200.0, 1.0))
			continue
		if _glasshouse:
			if int(buf[o + 9]) == AzaleaArt.Piece.LAMP:
				lights.append(Vector4(buf[o + 10], buf[o + 11] - AzaleaArt.LIGHT_LIFT, 180.0, 1.0))
			continue
		if _burned or _winter or _olivine or _lake or _whirl or _blackthorn or _belfry or _silver:
			continue
		var k := LIGHT_CELLS.find(int(buf[o + 8]))
		if k >= 0:
			lights.append(Vector4(buf[o + 10], buf[o + 11] - LIGHT_LIFT, LIGHT_R[k], LIGHT_TONE[k]))
	lights_version += 1


## Peças de um grupo de tiles (de tile()) no buffer do MultiMesh, de cima para baixo: quem está mais embaixo desenha
## por cima.
func pack(spots: Array[Vector3]) -> PackedFloat32Array:
	spots.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	# Layout do buffer de um MultiMesh 2D: x.x, y.x, 0, origem.x, x.y, y.y, 0, origem.y e os 4 dados
	# customizados. Montado à mão porque o renderizador "headless" não devolve MultiMesh.buffer.
	var buf := PackedFloat32Array()
	buf.resize(spots.size() * INSTANCE_FLOATS)
	for i in spots.size():
		var s: Vector3 = spots[i]
		var cell := int(s.z)
		var o := i * INSTANCE_FLOATS
		buf[o] = SIZE
		buf[o + 3] = s.x - SIZE * 0.5
		buf[o + 5] = SIZE
		buf[o + 7] = s.y - SIZE
		if cell >= SPIRE and cell <= MONOLITH:
			# O contato com o chão fica em (48,58) na célula de 96 × 80.
			buf[o] = 96 * PX
			buf[o + 3] = s.x - 48 * PX
			buf[o + 5] = 80 * PX
			buf[o + 7] = s.y - 58 * PX
		buf[o + 8] = float(cell)
		buf[o + 9] = SWAY[cell]
		if cell >= SPIRE and cell <= MONOLITH:
			var phase := PmdHash.unit(int(s.x), int(s.y), 61) * 6.2832
			buf[o + 9] = (floori(phase * 1.27) % 2) + (2 if phase > PI else 0)
			if _plant or _foam or _climb or _tower or _aerie or _ruins or _mall or _glasshouse or _theater or _dojo or _burned or _winter or _olivine or _lake or _whirl or _blackthorn or _belfry or _silver:
				buf[o + 9] = roundf((s.z - float(cell)) * 256.0) # peça + 32 × setor; sem espelho, a luz vem de cima-esquerda
			if _lake: # mais 32 × a altura do chão no pé: a água cobre a peça até o nível dela
				buf[o + 9] += 32.0 * roundf(minf(1.0, RageArt.foot_height(Vector2(s.x, s.y))) * 63.0)
			elif _belfry: # mais 64 × o número do sino, para o shader saber qual balança
				buf[o + 9] += 64.0 * BellArt.bell_no(Vector2(s.x, s.y))
		buf[o + 10] = s.x
		buf[o + 11] = s.y
	return buf


func _new_multimesh(count: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_custom_data = true
	mm.mesh = _unit_quad()
	mm.instance_count = count
	return mm


## Peças de um tile de chão. As regras seguem o web quando há (capim: world.js placeProps).
func tile(tx: int, ty: int, spots: Array[Vector3]) -> void:
	if _lake:
		RageArt.pieces(tx, ty, SPIRE, spots)
		return
	if _whirl:
		WhirlArt.pieces(tx, ty, SPIRE, spots)
		return
	if _belfry:
		BellArt.pieces(tx, ty, SPIRE, spots)
		return
	if Gen.terrain(tx, ty) != Gen.FLOOR or Gen.is_tree(tx, ty):
		return
	if _plant:
		PlantLayout.pieces(tx, ty, SPIRE, spots)
	if _foam:
		SeafoamArt.pieces(tx, ty, SPIRE, spots)
		return
	if _climb:
		VictoryArt.pieces(tx, ty, SPIRE, spots)
		return
	if _tower:
		SproutArt.pieces(tx, ty, SPIRE, spots)
		return
	if _aerie:
		VioletArt.pieces(tx, ty, SPIRE, spots)
		return
	if _ruins:
		AlphArt.pieces(tx, ty, SPIRE, spots)
		return
	if _mall:
		GoldenrodArt.pieces(tx, ty, SPIRE, spots)
		return
	if _theater:
		EcruteakArt.pieces(tx, ty, SPIRE, spots)
		return
	if _dojo:
		CianwoodArt.pieces(tx, ty, SPIRE, spots)
		return
	if _glasshouse:
		AzaleaArt.pieces(tx, ty, SPIRE, spots)
		return
	if _olivine:
		OlivineArt.pieces(tx, ty, SPIRE, spots)
		return
	if _blackthorn:
		BlackthornArt.pieces(tx, ty, SPIRE, spots)
		return
	if _silver:
		SilverArt.pieces(tx, ty, SPIRE, spots)
		return
	if _burned:
		BurnedArt.pieces(tx, ty, SPIRE, spots)
		return
	if _winter:
		MahoganyArt.pieces(tx, ty, SPIRE, spots)
		return
	var h := PmdHash.unit(tx, ty, 950)
	var clearing := Vector2(tx, ty).length() < 8.5
	var near_water := false
	var near_tree := false
	for b in range(-1, 2):
		for a in range(-1, 2):
			if a == 0 and b == 0:
				continue
			if Gen.terrain(tx + a, ty + b) == Gen.LIQUID and (a == 0 or b == 0):
				near_water = true
			if Gen.is_tree(tx + a, ty + b):
				near_tree = true
	var wall_north := Gen.terrain(tx, ty - 1) == Gen.WALL
	# Terra: o mesmo campo do terrain.gdshader (centro do tile, em px de arte).
	var dirt := Gen._fbm(float(tx * CELL + 8) / 96.0, float(ty * CELL + 8) / 96.0, Gen.SEED + 303) > 0.64
	if clearing:
		if h < 0.03 * _p_pebbles:
			_add(tx, ty, 0, PEBBLE, spots)
		return
	# Jardim (Celadon): íris roxas na beira do lago, no lugar dos juncos.
	if near_water and _p_iris > 0.0 and PmdHash.unit(tx, ty, 1005) < _p_iris:
		_add(tx, ty, 21, IRIS, spots)
		return
	if near_water and _p_reeds > 0.0 and PmdHash.unit(tx, ty, 951) < 0.6:
		_add(tx, ty, 0, REED, spots)
		if PmdHash.unit(tx, ty, 952) < 0.5:
			_add(tx, ty, 1, REED, spots)
		return
	if near_tree:
		var k := PmdHash.unit(tx, ty, 953)
		if k < _p_mushroom:
			_add(tx, ty, 0, MUSHROOM, spots)
		elif k < _p_fern:
			_add(tx, ty, 0, FERN, spots)
		# Mata: cogumelos que brilham e teias entre as árvores (sorteios próprios; 0 fora da mata).
		if _p_glow > 0.0 and PmdHash.unit(tx, ty, 990) < _p_glow:
			_add(tx, ty, 7, GLOW, spots)
		if _p_web > 0.0 and PmdHash.unit(tx, ty, 991) < _p_web:
			_add(tx, ty, 8, WEB, spots)
	# Saffron: na calçada (o campo de terra do estilo 7) e junto dos prédios, poste, hidrante e banco (0 fora dela).
	if (dirt or wall_north) and (_p_lamppost > 0.0 or _p_hydrant > 0.0 or _p_bench > 0.0):
		if _p_lamppost > 0.0 and PmdHash.unit(tx, ty, 1013) < _p_lamppost * (3.0 if wall_north else 1.0):
			_add(tx, ty, 29, LAMPPOST, spots)
			return
		if _p_hydrant > 0.0 and PmdHash.unit(tx, ty, 1014) < _p_hydrant:
			_add(tx, ty, 30, HYDRANT, spots)
			return
		if _p_bench > 0.0 and PmdHash.unit(tx, ty, 1015) < _p_bench:
			_add(tx, ty, 31, BENCH, spots)
			return
	# Cinnabar: fumarola nas rachas do derrame de lava (o campo de terra do estilo 8).
	if dirt and _p_fumarole > 0.0 and PmdHash.unit(tx, ty, 1017) < _p_fumarole:
		_add(tx, ty, 33, FUMAROLE, spots)
		return
	# Monte Lua (fatia K6): cristal e estalagmite (mais junto da parede), cogumelos luminosos e a pedra da lua (0 fora dele).
	if _p_crystal > 0.0 and PmdHash.unit(tx, ty, 1025) < _p_crystal * (2.5 if wall_north else 1.0):
		_add(tx, ty, 41, CRYSTAL, spots)
		return
	if _p_stalag > 0.0 and PmdHash.unit(tx, ty, 1027) < _p_stalag * (2.0 if wall_north else 1.0):
		_add(tx, ty, 43, STALAG, spots)
		return
	if _p_glowcap > 0.0 and PmdHash.unit(tx, ty, 1026) < _p_glowcap:
		_add(tx, ty, 42, GLOWCAP, spots)
		return
	if _p_moonrock > 0.0 and PmdHash.unit(tx, ty, 1028) < _p_moonrock:
		_add(tx, ty, 44, MOONROCK, spots)
		return
	# Esconderijo Rocket (fatia K6): painel e rack junto da parede (×3), giroflex e válvula soltos (0 fora dele).
	if _p_console > 0.0 and PmdHash.unit(tx, ty, 1029) < _p_console * (3.0 if wall_north else 1.0):
		_add(tx, ty, 45, CONSOLE, spots)
		return
	if _p_rack > 0.0 and PmdHash.unit(tx, ty, 1031) < _p_rack * (3.0 if wall_north else 1.0):
		_add(tx, ty, 47, RACK, spots)
		return
	if _p_beacon > 0.0 and PmdHash.unit(tx, ty, 1030) < _p_beacon:
		_add(tx, ty, 46, BEACON, spots)
		return
	if _p_valve > 0.0 and PmdHash.unit(tx, ty, 1032) < _p_valve:
		_add(tx, ty, 48, VALVE, spots)
		return
	# Torre Pokémon (fatia K6): lápides e coroas fora do caminho de lajotas; velas e incensário em qualquer chão (0 fora dela).
	if _p_grave > 0.0 and not dirt and PmdHash.unit(tx, ty, 1033) < _p_grave:
		_add(tx, ty, 49, GRAVE, spots)
		if _p_candles > 0.0 and PmdHash.unit(tx, ty, 1037) < 0.3:
			_add(tx, ty, 53, CANDLES, spots)
		return
	if _p_candles > 0.0 and PmdHash.unit(tx, ty, 1034) < _p_candles:
		_add(tx, ty, 50, CANDLES, spots)
		return
	if _p_incense > 0.0 and PmdHash.unit(tx, ty, 1035) < _p_incense:
		_add(tx, ty, 51, INCENSE, spots)
		return
	if _p_wreath > 0.0 and not dirt and PmdHash.unit(tx, ty, 1036) < _p_wreath:
		_add(tx, ty, 52, WREATH, spots)
		return
	# Caverna Cerúlea (fatia K7): agulha de cristal (mais junto da parede), nascente (mais na beira do rio), pedra que flutua e
	# monólito com a runa (0 fora dela).
	if _p_spire > 0.0 and PmdHash.unit(tx, ty, 1038) < _p_spire * (2.5 if wall_north else 1.0):
		_add(tx, ty, 54, SPIRE, spots)
		return
	if _p_spring > 0.0 and PmdHash.unit(tx, ty, 1039) < _p_spring * (3.0 if near_water else 1.0):
		_add(tx, ty, 55, SPRING, spots)
		return
	if _p_floatstone > 0.0 and not wall_north and PmdHash.unit(tx, ty, 1040) < _p_floatstone:
		_add(tx, ty, 56, FLOATSTONE, spots)
		return
	if _p_monolith > 0.0 and not dirt and PmdHash.unit(tx, ty, 1041) < _p_monolith:
		_add(tx, ty, 57, MONOLITH, spots)
		return
	if dirt or wall_north:
		if h < 0.07 * _p_pebbles:
			_add(tx, ty, 1, PEBBLE if h < 0.045 else ROCK, spots)
		return
	# Mata: tronco caído e moita no chão aberto (antes do capim).
	if _p_log > 0.0 and PmdHash.unit(tx, ty, 992) < _p_log:
		_add(tx, ty, 9, LOG, spots)
		return
	if _p_bush > 0.0 and PmdHash.unit(tx, ty, 993) < _p_bush:
		_add(tx, ty, 10, BUSH, spots)
	# Pedra (Pewter): matacão e pedras soltas no chão aberto (sorteios próprios; 0 fora do chão de pedra).
	if _p_boulder > 0.0 and PmdHash.unit(tx, ty, 994) < _p_boulder:
		_add(tx, ty, 11, BOULDER, spots)
		return
	if _p_stones > 0.0 and PmdHash.unit(tx, ty, 995) < _p_stones:
		_add(tx, ty, 12, ROCK if PmdHash.unit(tx, ty, 996) < 0.4 else PEBBLE, spots)
	if _p_crack_tuft > 0.0 and PmdHash.unit(tx, ty, 997) < _p_crack_tuft:
		_add(tx, ty, 13, CRACK_TUFT, spots)
	# Ginásio aquático (Cerulean): palmeirinha no vaso (mais na beira da piscina), boia e poça rasa (0 fora dele).
	if _p_palm > 0.0 and PmdHash.unit(tx, ty, 998) < _p_palm * (3.0 if near_water else 1.0):
		_add(tx, ty, 14, PALM, spots)
		return
	if _p_buoy > 0.0 and PmdHash.unit(tx, ty, 999) < _p_buoy:
		_add(tx, ty, 15, BUOY, spots)
		return
	if _p_puddle > 0.0 and PmdHash.unit(tx, ty, 1000) < _p_puddle:
		_add(tx, ty, 16, PUDDLE, spots)
	# Ginásio elétrico (Vermilion): gerador, poste com transformador (mais perto do muro), rolo de cabo e placa de perigo.
	if _p_generator > 0.0 and PmdHash.unit(tx, ty, 1001) < _p_generator:
		_add(tx, ty, 17, GENERATOR, spots)
		return
	if _p_pole > 0.0 and PmdHash.unit(tx, ty, 1002) < _p_pole * (3.0 if wall_north else 1.0):
		_add(tx, ty, 18, POLE, spots)
		return
	if _p_cable > 0.0 and PmdHash.unit(tx, ty, 1003) < _p_cable:
		_add(tx, ty, 19, CABLE, spots)
		return
	if _p_sign > 0.0 and PmdHash.unit(tx, ty, 1004) < _p_sign:
		_add(tx, ty, 20, SIGN, spots)
		return
	# Jardim (Celadon): lanterna de pedra, azaleia podada e touceira de bambu no chão aberto (0 fora dele).
	if _p_lantern > 0.0 and PmdHash.unit(tx, ty, 1006) < _p_lantern:
		_add(tx, ty, 22, LANTERN, spots)
		return
	if _p_azalea > 0.0 and PmdHash.unit(tx, ty, 1007) < _p_azalea:
		_add(tx, ty, 23, AZALEA, spots)
		return
	if _p_bamboo > 0.0 and PmdHash.unit(tx, ty, 1008) < _p_bamboo:
		_add(tx, ty, 24, BAMBOO, spots)
		return
	# Fuchsia: barril de veneno, musgo roxo (mais na beira do pântano e em canteiros), estandarte ninja e arbusto seco (0 fora
	# dele).
	if _p_barrel > 0.0 and PmdHash.unit(tx, ty, 1009) < _p_barrel:
		_add(tx, ty, 25, BARREL, spots)
		return
	if _p_moss > 0.0 and not dirt and _moss(tx, ty, near_water, spots):
		return
	if _p_banner > 0.0 and PmdHash.unit(tx, ty, 1011) < _p_banner:
		_add(tx, ty, 27, BANNER, spots)
		return
	if _p_thorn > 0.0 and PmdHash.unit(tx, ty, 1012) < _p_thorn:
		_add(tx, ty, 28, THORN, spots)
		return
	# Saffron: cone de trânsito no asfalto.
	if _p_cone > 0.0 and PmdHash.unit(tx, ty, 1016) < _p_cone:
		_add(tx, ty, 32, CONE, spots)
		return
	# Cinnabar: rocha de magma, toco carbonizado e entulho da mansão no chão de cinza.
	if _p_magma_rock > 0.0 and PmdHash.unit(tx, ty, 1018) < _p_magma_rock:
		_add(tx, ty, 34, MAGMA_ROCK, spots)
		return
	if _p_char_stump > 0.0 and PmdHash.unit(tx, ty, 1019) < _p_char_stump:
		_add(tx, ty, 35, CHAR_STUMP, spots)
		return
	if _p_rubble > 0.0 and PmdHash.unit(tx, ty, 1020) < _p_rubble:
		_add(tx, ty, 36, RUBBLE, spots)
		return
	# Viridian: monte de terra, canos, cavalete de obra e caixote Rocket no canteiro.
	if _p_spoil > 0.0 and PmdHash.unit(tx, ty, 1021) < _p_spoil:
		_add(tx, ty, 37, SPOIL, spots)
		return
	if _p_pipes > 0.0 and PmdHash.unit(tx, ty, 1022) < _p_pipes:
		_add(tx, ty, 38, PIPES, spots)
		return
	if _p_barrier > 0.0 and PmdHash.unit(tx, ty, 1023) < _p_barrier:
		_add(tx, ty, 39, BARRIER, spots)
		return
	if _p_rcrate > 0.0 and PmdHash.unit(tx, ty, 1024) < _p_rcrate:
		_add(tx, ty, 40, RCRATE, spots)
		return
	# Capim do web: fbm(tx/5, ty/5, seed+707) > 0,66 e H(.., seed+808) < 0,75 (o tema pode adensar).
	if Gen._fbm(float(tx) / 5.0, float(ty) / 5.0, Gen.SEED + 707) > _p_grass_fbm and PmdHash.unit(tx, ty, Gen.SEED + 808) < _p_grass_hash:
		for n in 3:
			var c := TUFT if PmdHash.unit(tx, ty, 960 + n) < 0.55 else (TUFT_SMALL if n != 1 else TUFT_WARM)
			_add(tx, ty, 2 + n, c, spots)
		if h < 0.25:
			_add(tx, ty, 6, FLOWER_Y + int(PmdHash.unit(tx, ty, 954) * 3.0) % 3, spots)
		return
	if h < _p_loose_tuft:
		_add(tx, ty, 2, TUFT_SMALL if h < 0.06 else TUFT_WARM, spots)
	elif h < 0.145 and _p_flowers > 0.0:
		_add(tx, ty, 2, FLOWER_Y + int(PmdHash.unit(tx, ty, 954) * 3.0) % 3, spots)
	elif h < 0.16 and _p_pebbles > 0.0:
		_add(tx, ty, 2, PEBBLE, spots)


## Pé da peça num ponto do tile escolhido por hash, alinhado à grade de pixel de arte.
func _add(tx: int, ty: int, salt: int, cell: int, spots: Array[Vector3]) -> void:
	var ox := 6 + int(PmdHash.unit(tx, ty, 970 + salt) * 20.0)
	var oy := 10 + int(PmdHash.unit(tx, ty, 980 + salt) * 20.0)
	var x := tx * Gen.TILE + (ox & ~1)
	var y := ty * Gen.TILE + (oy & ~1)
	spots.append(Vector3(x, y, cell))


## Quad de (0, 0) a (1, 1) com UV igual à posição (como em horde_render.gd).
func _unit_quad() -> ArrayMesh:
	var verts := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = verts
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, Mesh.ARRAY_FLAG_USE_2D_VERTICES)
	return mesh


# ---------------- atlas (pixel art pintada em código) ----------------

const GRASS: Array[Color] = [Color("#2f6b2c"), Color("#4c9a3f"), Color("#7cc45a")] ## capim do web
const GRASS_WARM: Array[Color] = [Color("#4a6e2a"), Color("#74a03c"), Color("#b3cf62")]
const STONE: Array[Color] = [Color("#5e6670"), Color("#7f8893"), Color("#a1aab4")] ## rocha do web
const STONE_EDGE := Color("#22262b")
const CRACK := Color("#2a241d")
const CRACK_LIP := Color("#b4a88e")
const STONE_WARM: Array[Color] = [Color("#5b5244"), Color("#7b7060"), Color("#9c917c"), Color("#c2b79e")] ## pedra de Pewter
const ROCK_MOSS := Color("#5f9d50")
const STEM := Color("#2f6b2c")
const REED_C: Array[Color] = [Color("#3d6e33"), Color("#6a9a48"), Color("#5a3a22"), Color("#7a5130")]
const CAP: Array[Color] = [Color("#b8302a"), Color("#e24a3a"), Color("#f4efe0")]
const FERN_C: Array[Color] = [Color("#24612d"), Color("#3f8a3a"), Color("#6cb24f")]

var _atlas: Image
var _cell := 0


func _paint_atlas() -> Image:
	_atlas = Image.create(CELL * CELLS, CELL, false, Image.FORMAT_RGBA8)
	for c in CELLS:
		_cell = c
		match c:
			TUFT:
				_tuft(11, 6, 5, GRASS, 52)
			TUFT_SMALL:
				_tuft(7, 4, 4, GRASS, 62)
			TUFT_WARM:
				_tuft(9, 5, 5, GRASS_WARM, 72)
			FLOWER_Y:
				_flowers(Color("#f4d65c"), Color("#c99a2e"), 81)
			FLOWER_P:
				_flowers(Color("#f39ac0"), Color("#c0608a"), 82)
			FLOWER_W:
				_flowers(Color("#eef2ff"), Color("#9fb4e0"), 83)
			REED:
				_reeds()
			PEBBLE:
				_stone(5, 13, 3, 2, 91)
				_stone(10, 14, 2, 1, 92)
			ROCK:
				_stone(8, 12, 5, 3, 93)
				for x in range(5, 10):
					if PmdHash.unit(x, 0, 94) < 0.7:
						_dot(x, 9, ROCK_MOSS)
			MUSHROOM:
				_mushroom(6, 15, 2)
				_mushroom(10, 15, 1)
			FERN:
				_fern()
			LOG:
				_log_piece()
			BUSH:
				_bush_piece()
			GLOW:
				_glow_shrooms()
			WEB:
				_web_piece()
			BOULDER:
				_boulder()
			CRACK_TUFT:
				_crack_tuft()
			PALM:
				_palm()
			BUOY:
				_buoy()
			PUDDLE:
				_puddle()
			GENERATOR:
				_generator()
			POLE:
				_pole()
			CABLE:
				_cable()
			SIGN:
				_sign()
			LANTERN:
				_lantern()
			AZALEA:
				_azalea()
			BAMBOO:
				_bamboo()
			IRIS:
				_iris()
			BARREL:
				_poison_barrel()
			MOSS:
				_paint_moss(MOSS_LUMPS, MOSS_STALKS)
			MOSS_B:
				_paint_moss(MOSS_B_LUMPS, [])
			BANNER:
				_banner()
			THORN:
				_thorn()
			LAMPPOST:
				_lamppost()
			HYDRANT:
				_hydrant()
			BENCH:
				_bench()
			CONE:
				_cone()
			FUMAROLE:
				_fumarole()
			MAGMA_ROCK:
				_magma_rock()
			CHAR_STUMP:
				_char_stump()
			RUBBLE:
				_rubble()
			SPOIL:
				_spoil()
			PIPES:
				_pipes()
			BARRIER:
				_barrier()
			RCRATE:
				_rcrate()
			CRYSTAL:
				_crystal()
			GLOWCAP:
				_glowcap()
			STALAG:
				_stalag()
			MOONROCK:
				_moonrock()
			CONSOLE:
				_console()
			BEACON:
				_beacon()
			RACK:
				_rack()
			VALVE:
				_valve()
			GRAVE:
				_grave()
			CANDLES:
				_candles()
			INCENSE:
				_incense()
			WREATH:
				_wreath()
	return _atlas


func _dot(x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= CELL or y >= CELL:
		return
	_atlas.set_pixel(_cell * CELL + x, y, c)


func _get_a(x: int, y: int) -> float:
	if x < 0 or y < 0 or x >= CELL or y >= CELL:
		return 0.0
	return _atlas.get_pixel(_cell * CELL + x, y).a


## Matojo em leque como o capim do web (tiles.js, grass): folhas que se inclinam para fora,
## base escura e ponta clara; as de trás mais escuras.
func _tuft(blades: int, min_h: int, extra_h: int, pal: Array[Color], seed: int) -> void:
	for pass_ in 2:
		var b := pass_
		while b < blades:
			var t := float(b) / float(maxi(blades - 1, 1))
			var x0 := 8.0 - float(blades) * 0.55 + t * float(blades) * 1.1 + (PmdHash.unit(b, 7, seed) - 0.5) * 2.0
			var hgt := min_h + int(PmdHash.unit(b, 3, seed + 1) * float(extra_h)) + (3 if absf(t - 0.5) < 0.25 else 0)
			var lean := (t - 0.5) * 6.0
			for i in hgt + 1:
				var k := float(i) / float(hgt)
				var x := int(round(x0 + lean * k * k))
				var c: Color = pal[2] if k > 0.78 else (pal[1] if k > 0.25 else pal[0])
				if pass_ == 0 and k <= 0.78:
					c = pal[0]
				_dot(x, 15 - i, c)
			b += 2


func _flowers(petal: Color, shade: Color, seed: int) -> void:
	_tuft(5, 3, 2, GRASS, seed)
	var heads: Array[Vector2i] = [Vector2i(5, 7), Vector2i(10, 8), Vector2i(8, 4)]
	for i in heads.size():
		var hd := heads[i]
		if i == 2 and PmdHash.unit(seed, 0, 5) < 0.4:
			continue
		for y in range(hd.y + 1, 16):
			if _get_a(hd.x, y) < 0.5:
				_dot(hd.x, y, STEM)
		_dot(hd.x, hd.y - 1, petal)
		_dot(hd.x - 1, hd.y, petal)
		_dot(hd.x + 1, hd.y, shade)
		_dot(hd.x, hd.y + 1, shade)
		_dot(hd.x, hd.y, Color("#f8e8a0"))


func _reeds() -> void:
	var stems: Array[Vector3i] = [Vector3i(5, 12, 1), Vector3i(8, 14, 1), Vector3i(11, 10, 0), Vector3i(7, 8, 0), Vector3i(10, 6, 0)]
	for s in stems:
		var lean := 1 if s.x > 8 else (-1 if s.x < 7 else 0)
		for i in s.y:
			var x := s.x + (lean if i > s.y * 2 / 3 else 0)
			_dot(x, 15 - i, REED_C[1] if i > s.y / 2 else REED_C[0])
		if s.z == 1:
			var tx := s.x + lean
			for j in 3:
				_dot(tx, 15 - s.y + 1 + j, REED_C[3] if j == 0 else REED_C[2])
			_dot(tx, 15 - s.y, REED_C[1])


func _stone(cx: int, cy: int, rx: int, ry: int, seed: int) -> void:
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			var nx := float(x - cx) / float(maxi(rx, 1))
			var ny := float(y - cy) / float(maxi(ry, 1))
			if nx * nx + ny * ny + (PmdHash.unit(x, y, seed) - 0.5) * 0.15 > 1.1:
				continue
			var lit := -nx * 0.55 - ny * 0.85
			var c: Color = STONE[2] if lit > 0.4 else (STONE[1] if lit > -0.2 else STONE[0])
			if y == cy + ry:
				c = STONE[0]
			_dot(x, y, c)
	_edge(STONE_EDGE)


## Matacão do chão de pedra (Pewter): bloco largo e facetado, topo claro, racha escura e lasca solta ao lado.
func _boulder() -> void:
	var cx := 8
	var cy := 11
	for y in range(5, 16):
		for x in range(1, 15):
			var nx := float(x - cx) / 6.5
			var ny := float(y - cy) / 4.8
			if nx * nx + ny * ny + (PmdHash.unit(x, y, 97) - 0.5) * 0.22 > 1.0 or y > 15:
				continue
			var lit := -nx * 0.5 - ny * 0.9
			var c: Color = STONE_WARM[3] if lit > 0.65 else (STONE_WARM[2] if lit > 0.1 else (STONE_WARM[1] if lit > -0.45 else STONE_WARM[0]))
			# Faceta: um corte diagonal que escurece a metade direita de baixo.
			if x - cx > (cy - y) + 2:
				c = c.darkened(0.12)
			_dot(x, y, c)
	for k in 5:
		_dot(7 + (k & 1), 8 + k, STONE_WARM[0].darkened(0.3)) # racha
	_dot(9, 9, STONE_WARM[0].darkened(0.3))
	_dot(13, 15, STONE_WARM[1])
	_dot(14, 15, STONE_WARM[0])
	_edge(STONE_EDGE)


## Matinho de fresta (chão de pedra): uma fresta escura e torta no piso, com a borda clara da laje em cima, e 3 folhinhas
## curtas saindo dela. Pequeno de propósito (só os 5 px de baixo da célula têm a fresta).
func _crack_tuft() -> void:
	var y := 14
	for x in range(2, 14):
		if x == 5 or x == 10:
			y += -1 if x == 5 else 1
		_dot(x, y, CRACK)
		_dot(x, y + 1, CRACK.darkened(0.3))
		_dot(x, y - 1, CRACK_LIP)
	_tuft(4, 2, 2, GRASS, 141)
	_dot(4, 13, GRASS[0])
	_dot(11, 14, GRASS[1])


func _mushroom(cx: int, base: int, r: int) -> void:
	for y in range(base - r, base + 1):
		_dot(cx, y, CAP[2])
	var top := base - r - 1
	for x in range(cx - r, cx + r + 1):
		_dot(x, top, CAP[0] if x == cx + r else CAP[1])
		if absi(x - cx) < r:
			_dot(x, top - 1, CAP[1])
	_dot(cx - 1, top - 1, CAP[2])
	if r > 2:
		_dot(cx + 1, top, CAP[2])
	_edge(Color("#3a1a14"))


func _fern() -> void:
	var fronds: Array[Vector3] = [Vector3(-1.0, 11, 0), Vector3(1.0, 11, 0), Vector3(-0.5, 13, 1), Vector3(0.5, 12, 1), Vector3(0.0, 9, 2)]
	for f in fronds:
		var dir := f.x
		var length := int(f.y)
		for i in length:
			var k := float(i) / float(length)
			var x := 8 + int(round(dir * 6.0 * k))
			var y := 15 - int(round(sin(k * 2.6) * float(length) * 0.6))
			_dot(x, y, FERN_C[int(f.z) % 3])
			if i % 2 == 1 and i < length - 1:
				_dot(x, y - 1, FERN_C[2])


## Contorno escuro de 1 px em volta da célula atual.
func _edge(col: Color) -> void:
	var marks: Array[Vector2i] = []
	for y in CELL:
		for x in CELL:
			if _get_a(x, y) > 0.5:
				continue
			if _get_a(x + 1, y) > 0.5 or _get_a(x - 1, y) > 0.5 or _get_a(x, y + 1) > 0.5 or _get_a(x, y - 1) > 0.5:
				marks.append(Vector2i(x, y))
	for m in marks:
		_dot(m.x, m.y, col)


# ---------------- peças da mata (Floresta de Viridian, plano kanto K2)

const LOG_C: Array[Color] = [Color("#2a1b12"), Color("#4a3322"), Color("#6b4a30"), Color("#8c6a45")]
const LOG_END: Array[Color] = [Color("#9c7a50"), Color("#c4a273"), Color("#6b4a30")]
const LOG_MOSS: Array[Color] = [Color("#2f5a2a"), Color("#4c7d3a"), Color("#77a552")]
const BUSH_C: Array[Color] = [Color("#12301c"), Color("#1d4626"), Color("#2b5e30"), Color("#3f7a3a"), Color("#69a052")]
const GLOW_C: Array[Color] = [Color("#3f6f78"), Color("#8fe3d8"), Color("#e6fff6")]
const WEB_C := Color(0.92, 0.95, 1.0, 0.62)


## Tronco caído com musgo em cima e o anel do corte à direita.
func _log_piece() -> void:
	for y in range(9, 15):
		for x in range(1, 13):
			var k := y - 9
			var c: Color = LOG_C[3] if k == 0 else (LOG_C[2] if k < 3 else (LOG_C[1] if k < 5 else LOG_C[0]))
			if (x * 3 + y) % 7 == 0 and k > 0 and k < 5:
				c = LOG_C[maxi(0, (2 if k < 3 else 1) - 1)]
			_dot(x, y, c)
	for y in range(9, 15):
		var r := absf(float(y) - 11.5)
		_dot(13, y, LOG_END[2] if r > 2.2 else LOG_END[0])
		_dot(14, y, LOG_END[2] if r > 2.0 else (LOG_END[1] if r < 1.0 else LOG_END[0]))
	for x in range(1, 12):
		if PmdHash.unit(x, 0, 994) < 0.7:
			_dot(x, 8, LOG_MOSS[1])
			_dot(x, 9, LOG_MOSS[0] if PmdHash.unit(x, 1, 994) < 0.5 else LOG_MOSS[1])
		if PmdHash.unit(x, 2, 994) < 0.3:
			_dot(x, 7, LOG_MOSS[2])
	_edge(Color("#140c08"))


## Moita da mata: um monte de folhas largas com luz de cima-esquerda.
func _bush_piece() -> void:
	for y in range(3, 16):
		for x in range(0, 16):
			var nx := (float(x) - 7.5) / 7.5
			var ny := (float(y) - 10.5) / 6.0
			var d := nx * nx + ny * ny + (PmdHash.unit(x / 2, y / 2, 995) - 0.5) * 0.35
			if d > 1.0:
				continue
			var lit := -nx * 0.5 - ny * 0.8 + (PmdHash.unit(x, y, 996) - 0.5) * 0.5
			var i := clampi(int(floor((lit + 0.9) * 2.4)), 0, 4)
			if y >= 14:
				i = 0
			_dot(x, y, BUSH_C[i])
	_edge(Color("#081a10"))


## Cogumelos que brilham (o shader pulsa a luz deles, glow_cell): 3 chapéus claros em talos finos.
func _glow_shrooms() -> void:
	var caps: Array[Vector3i] = [Vector3i(5, 15, 3), Vector3i(9, 15, 4), Vector3i(12, 15, 2)]
	for c in caps:
		for y in range(c.y - c.z, c.y + 1):
			_dot(c.x, y, GLOW_C[0])
		var top := c.y - c.z - 1
		_dot(c.x - 1, top, GLOW_C[1])
		_dot(c.x, top, GLOW_C[2])
		_dot(c.x + 1, top, GLOW_C[1])
		_dot(c.x, top - 1, GLOW_C[1])
	_edge(Color("#10262a"))


## Teia de aranha: raios do centro e fios em volta, translúcida (presa entre os troncos).
func _web_piece() -> void:
	var center := Vector2(8.0, 6.0)
	for k in 8:
		var a := TAU * float(k) / 8.0 + 0.2
		for i in range(1, 8):
			var p := center + Vector2(cos(a), sin(a) * 0.8) * float(i)
			_dot(int(round(p.x)), int(round(p.y)), WEB_C)
	for ring: float in [2.5, 4.5, 6.5]:
		for k in 24:
			var a := TAU * float(k) / 24.0
			var p := center + Vector2(cos(a), sin(a) * 0.8) * ring
			_dot(int(round(p.x)), int(round(p.y)), WEB_C)


# ---------------- peças do ginásio aquático (Ginásio de Cerulean, plano kanto K5)

const POT_C: Array[Color] = [Color("#7f9fb4"), Color("#c9dce6"), Color("#f1f7fa"), Color("#2a6c9e")]
const PALM_C: Array[Color] = [Color("#1f5a34"), Color("#2f8045"), Color("#59b25a"), Color("#9bd877")]
const TRUNK_C: Array[Color] = [Color("#5a3c22"), Color("#8a6238")]
const BUOY_C: Array[Color] = [Color("#b8262b"), Color("#ee4b45"), Color("#f4f1ea"), Color("#c9c2b6")]
const PUD_C: Array[Color] = [Color(0.34, 0.6, 0.8, 0.55), Color(0.55, 0.8, 0.94, 0.6), Color(0.93, 0.98, 1.0, 0.85)]


## Palmeirinha num vaso de cerâmica branca com faixa azul: tronco curto e 5 folhas que se abrem em arco.
func _palm() -> void:
	# Vaso (linhas 11 a 15): boca larga, corpo que afina, faixa azul, luz à esquerda.
	for y in range(11, 16):
		var half := 4 if y < 13 else 3
		for x in range(8 - half, 8 + half):
			var c: Color = POT_C[2] if x < 8 - half + 2 else POT_C[1]
			if y == 12:
				c = POT_C[3]
			if x == 8 + half - 1:
				c = POT_C[0]
			_dot(x, y, c)
	for x in range(3, 13):
		_dot(x, 10, POT_C[0] if x == 3 or x == 12 else Color("#3b2a1c"))
	# Tronco.
	for y in range(5, 10):
		_dot(7 + (1 if y < 7 else 0), y, TRUNK_C[(y & 1)])
	# Folhas: arcos de 5 a 7 px saindo do topo do tronco, escuras embaixo e claras na ponta.
	var top := Vector2(8, 4)
	var leaves: Array[Vector3] = [Vector3(-1.0, -0.2, 7), Vector3(1.0, -0.2, 7), Vector3(-0.7, -0.9, 6), Vector3(0.7, -0.9, 6), Vector3(0.0, -1.0, 4)]
	for lf in leaves:
		var dir := Vector2(lf.x, lf.y).normalized()
		var n := int(lf.z)
		for i in n:
			var k := float(i) / float(n)
			var p := top + dir * float(i) + Vector2(0, k * k * 4.0)
			var c: Color = PALM_C[3] if k > 0.75 else (PALM_C[2] if k > 0.35 else PALM_C[1])
			_dot(int(round(p.x)), int(round(p.y)), c)
			if i > 0 and i < n - 1:
				_dot(int(round(p.x)), int(round(p.y)) + 1, PALM_C[0])
	_edge(Color("#0f2233"))


## Boia salva-vidas deitada no piso: anel achatado em gomos vermelhos e brancos, buraco no meio.
func _buoy() -> void:
	var c0 := Vector2(8.0, 12.0)
	for y in range(7, 16):
		for x in range(1, 15):
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - c0) / Vector2(6.5, 3.6)
			var r := d.length()
			if r > 1.0 or r < 0.48:
				continue
			var ang := atan2(d.y, d.x)
			var seg := int(floor((ang + PI) / (TAU / 8.0))) & 1
			var lit := -d.y > 0.2
			var c: Color = (BUOY_C[2] if lit else BUOY_C[3]) if seg == 0 else (BUOY_C[1] if lit else BUOY_C[0])
			_dot(x, y, c)
	_edge(Color("#2a1414"))


## Poça rasa no piso: elipse translúcida com um brilho claro (sem contorno: é água no chão).
func _puddle() -> void:
	var c0 := Vector2(8.0, 13.0)
	for y in range(9, 16):
		for x in range(0, 16):
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - c0) / Vector2(7.0, 2.6)
			var r := d.length() + (PmdHash.unit(x, y, 151) - 0.5) * 0.25
			if r > 1.0:
				continue
			_dot(x, y, PUD_C[1] if r < 0.55 else PUD_C[0])
	for x in range(5, 9):
		_dot(x, 12, PUD_C[2])
	_dot(10, 14, PUD_C[2])


# ---------------- peças do ginásio elétrico (Ginásio de Vermilion, plano kanto K5b)

const METAL_C: Array[Color] = [Color("#2b3036"), Color("#4a525c"), Color("#6f7984"), Color("#a3adb7")]
const SAFETY_C: Array[Color] = [Color("#b98a12"), Color("#f2c230"), Color("#ffe27a")]
const CABLE_C: Array[Color] = [Color("#141518"), Color("#2c2e33"), Color("#4a4d55")]
const LAMP_RED := Color(1.0, 0.28, 0.2, LAMP_A)
const INK_STEEL := Color("#0e1013")


## Gerador: caixa de aço com o topo claro, faixa amarela de perigo, grade de ventilação, raio pintado, escapamento e a
## lâmpada vermelha que pisca.
func _generator() -> void:
	for y in range(6, 16):
		for x in range(2, 14):
			var c: Color = METAL_C[2]
			if y <= 7:
				c = METAL_C[3] if x < 12 else METAL_C[2]
			elif x == 13:
				c = METAL_C[1]
			elif y == 9 or y == 10:
				c = SAFETY_C[1] if ((x + y) / 2) % 2 == 0 else METAL_C[0]
			elif y >= 12 and y <= 14 and x >= 3 and x <= 7 and (y & 1) == 0:
				c = METAL_C[0]
			if y == 15:
				c = METAL_C[0]
			_dot(x, y, c)
	# Raio amarelo na frente.
	for v: Vector2i in [Vector2i(10, 11), Vector2i(9, 12), Vector2i(10, 12), Vector2i(11, 12), Vector2i(10, 13), Vector2i(9, 14)]:
		_dot(v.x, v.y, SAFETY_C[2])
	# Escapamento e a lâmpada.
	for y in range(3, 6):
		_dot(4, y, METAL_C[1])
		_dot(5, y, METAL_C[0])
	_dot(10, 5, LAMP_RED)
	_dot(11, 5, LAMP_RED)
	_dot(10, 4, LAMP_RED)
	_dot(11, 4, LAMP_RED)
	_edge(INK_STEEL)


## Poste com cruzeta, isoladores brancos, o tambor do transformador pendurado e a lâmpada vermelha no alto.
func _pole() -> void:
	for y in range(2, 16):
		_dot(7, y, METAL_C[2])
		_dot(8, y, METAL_C[1])
	for x in range(3, 13):
		_dot(x, 4, METAL_C[1])
	for x: int in [3, 12]:
		_dot(x, 3, Color("#e8ecef"))
	# Transformador: cilindro cinza com aros escuros e a faixa amarela.
	for y in range(6, 12):
		for x in range(9, 13):
			var c: Color = METAL_C[3] if x == 9 else (METAL_C[1] if x == 12 else METAL_C[2])
			if y == 6 or y == 11:
				c = METAL_C[0]
			elif y == 9:
				c = SAFETY_C[1]
			_dot(x, y, c)
	# Fio do transformador até a cruzeta.
	_dot(11, 5, CABLE_C[1])
	# Lâmpada no alto.
	_dot(7, 1, LAMP_RED)
	_dot(8, 1, LAMP_RED)
	_dot(7, 0, LAMP_RED)
	_dot(8, 0, LAMP_RED)
	_edge(INK_STEEL)


## Rolo de cabo preto deitado, com a ponta solta e o plugue amarelo.
func _cable() -> void:
	var c0 := Vector2(7.0, 12.5)
	for y in range(8, 16):
		for x in range(0, 15):
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - c0) / Vector2(6.0, 3.0)
			var r := d.length()
			if r > 1.0 or r < 0.35:
				continue
			var ring := int(r * 4.0) % 2
			_dot(x, y, CABLE_C[2] if (ring == 0 and d.y < 0.0) else (CABLE_C[1] if ring == 0 else CABLE_C[0]))
	for x in range(10, 14):
		_dot(x, 14, CABLE_C[1])
	_dot(14, 13, SAFETY_C[1])
	_dot(15, 13, SAFETY_C[0])
	_dot(14, 14, SAFETY_C[0])
	_edge(INK_STEEL)


## Placa de perigo: triângulo amarelo com borda preta e o raio no meio, num poste curto.
func _sign() -> void:
	for y in range(10, 16):
		_dot(8, y, METAL_C[2])
	for y in range(1, 11):
		var half := (y - 1) * 6 / 9
		for x in range(8 - half - 1, 8 + half + 1):
			var edge := x == 8 - half - 1 or x == 8 + half or y == 10
			_dot(x, y, INK_STEEL if edge else SAFETY_C[1])
	for v: Vector2i in [Vector2i(8, 4), Vector2i(7, 5), Vector2i(8, 5), Vector2i(8, 6), Vector2i(9, 6), Vector2i(8, 7)]:
		_dot(v.x, v.y, INK_STEEL)
	_edge(INK_STEEL)


# ---------------- jardim de Celadon (fatia K5c) ----------------

const LANTERN_C: Array[Color] = [Color("#4f4c45"), Color("#77736a"), Color("#a19c90"), Color("#c9c4b6")]
const LANTERN_LIGHT: Array[Color] = [Color("#ffb347"), Color("#ffe39a")]
const AZALEA_LEAF: Array[Color] = [Color("#1f4d22"), Color("#2f6b2c"), Color("#4c9a3f")]
const AZALEA_FLOWER: Array[Color] = [Color("#c23a6e"), Color("#f06aa0"), Color("#ffc2da")]
const BAMBOO_C: Array[Color] = [Color("#3e6a1e"), Color("#6f9e2e"), Color("#a9cf55"), Color("#d8e88a")]
const IRIS_C: Array[Color] = [Color("#3b2a7a"), Color("#6a4fc4"), Color("#b9a6ff"), Color("#ffd34e")]
const INK_GARDEN := Color("#14200f")


## Lanterna de pedra (tōrō): base larga, coluna, a caixa da luz com a janela acesa, o telhado de cantos virados e a ponta.
func _lantern() -> void:
	for x in range(4, 12):
		_dot(x, 15, LANTERN_C[0])
		_dot(x, 14, LANTERN_C[1] if x > 4 else LANTERN_C[2])
	for y in range(10, 14):
		_dot(7, y, LANTERN_C[2])
		_dot(8, y, LANTERN_C[1])
	for x in range(5, 11):
		_dot(x, 9, LANTERN_C[1])
	for y in range(5, 9):
		for x in range(5, 11):
			var c: Color = LANTERN_C[2] if x < 7 else LANTERN_C[1]
			if x >= 6 and x <= 9 and y >= 6 and y <= 7:
				c = LANTERN_LIGHT[1] if y == 6 else LANTERN_LIGHT[0]
			_dot(x, y, c)
	for x in range(3, 13):
		_dot(x, 4, LANTERN_C[3] if x < 8 else LANTERN_C[2])
	_dot(2, 3, LANTERN_C[2])
	_dot(13, 3, LANTERN_C[1])
	for x in range(5, 11):
		_dot(x, 3, LANTERN_C[2])
	_dot(7, 2, LANTERN_C[3])
	_dot(8, 2, LANTERN_C[2])
	_dot(7, 1, LANTERN_C[2])
	_edge(INK_GARDEN)


## Azaleia podada em bola: folhagem densa com luz em cima-esquerda e flores rosa salpicadas.
func _azalea() -> void:
	var c0 := Vector2(8.0, 10.5)
	for y in range(4, 16):
		for x in range(1, 15):
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - c0) / Vector2(6.6, 5.2)
			var r := d.length() + (PmdHash.unit(x, y, 1101) - 0.5) * 0.12
			if r > 1.0:
				continue
			var lit := -d.x * 0.5 - d.y * 0.85
			var c: Color = AZALEA_LEAF[2] if lit > 0.35 else (AZALEA_LEAF[1] if lit > -0.3 else AZALEA_LEAF[0])
			if PmdHash.unit(x / 2, y / 2, 1102) < 0.38 and PmdHash.unit(x, y, 1103) < 0.6:
				c = AZALEA_FLOWER[2] if lit > 0.3 else (AZALEA_FLOWER[1] if lit > -0.3 else AZALEA_FLOWER[0])
			_dot(x, y, c)
	_edge(INK_GARDEN)


## Touceira de bambu: quatro varas com nós, alturas diferentes, folhas finas no alto.
func _bamboo() -> void:
	var stalks: Array[Vector2i] = [Vector2i(4, 15), Vector2i(7, 13), Vector2i(10, 15), Vector2i(12, 11)]
	for s in stalks:
		for i in s.y:
			var y := 15 - i
			var node := i % 4 == 3
			_dot(s.x, y, BAMBOO_C[3] if node else BAMBOO_C[2])
			_dot(s.x + 1, y, BAMBOO_C[0] if node else BAMBOO_C[1])
		var top := 15 - s.y
		for l: Vector2i in [Vector2i(-2, 1), Vector2i(-1, 0), Vector2i(2, 0), Vector2i(3, 1), Vector2i(-2, 3), Vector2i(3, 3)]:
			_dot(s.x + l.x, top + l.y + 1, BAMBOO_C[1] if l.y > 0 else BAMBOO_C[2])
	_edge(INK_GARDEN)


## Íris na beira do lago: folhas em espada e três flores roxas com a mancha amarela.
func _iris() -> void:
	for b: Vector3i in [Vector3i(5, 10, -1), Vector3i(7, 12, 0), Vector3i(9, 11, 1), Vector3i(11, 8, 1)]:
		for i in b.y:
			var x := b.x + (b.z if i > b.y / 2 else 0)
			_dot(x, 15 - i, BAMBOO_C[1] if i > b.y / 2 else BAMBOO_C[0])
	for f: Vector2i in [Vector2i(6, 4), Vector2i(10, 5), Vector2i(8, 2)]:
		_dot(f.x, f.y - 1, IRIS_C[2])
		_dot(f.x - 1, f.y, IRIS_C[1])
		_dot(f.x + 1, f.y, IRIS_C[1])
		_dot(f.x, f.y, IRIS_C[3])
		_dot(f.x, f.y + 1, IRIS_C[0])
		_dot(f.x - 1, f.y + 1, IRIS_C[0])
		_dot(f.x + 1, f.y + 1, IRIS_C[0])
	_edge(INK_GARDEN)


# ---------------- Fuchsia (fatia K5d) ----------------

const BARREL_C: Array[Color] = [Color("#2e1d14"), Color("#4f3322"), Color("#73502f"), Color("#98703f")]
const HOOP_C: Array[Color] = [Color("#3c3a42"), Color("#6d6b76"), Color("#a3a1ad")]
const OOZE_C: Array[Color] = [Color("#1d0b28"), Color("#3f1556"), Color("#6c2190"), Color("#a446d0"), Color("#e2a2ff")]
const SLIME := Color("#b4e65a")
const BANNER_C: Array[Color] = [Color("#2d1440"), Color("#4f2470"), Color("#7a3fa6"), Color("#efe4ff")]
const POLE_C: Array[Color] = [Color("#1e1712"), Color("#3e2f22")]
const THORN_C: Array[Color] = [Color("#2a2230"), Color("#4a3d4f"), Color("#6f6274"), Color("#9a8c9c")]
const INK_NINJA := Color("#0d0811")


## Barril de veneno: aduelas de madeira com aros de ferro, tampa aberta com a gosma roxa transbordando e escorrendo pela
## frente, e o símbolo branco (gota) pintado.
func _poison_barrel() -> void:
	var cx := 8.0
	for y in range(4, 16):
		var half := 5.0 + (1.0 if y > 6 and y < 14 else 0.0)
		for x in range(int(cx - half), int(cx + half)):
			var u := (float(x) + 0.5 - cx) / half
			var c: Color = BARREL_C[3] if u < -0.45 else (BARREL_C[2] if u < 0.35 else BARREL_C[1])
			if x % 3 == 0:
				c = BARREL_C[0] if u > 0.0 else BARREL_C[1]
			if y == 6 or y == 7 or y == 12 or y == 13:
				c = HOOP_C[2] if u < -0.3 else (HOOP_C[1] if u < 0.4 else HOOP_C[0])
			if y == 15:
				c = BARREL_C[0]
			_dot(x, y, c)
	# Tampa: elipse com a gosma por cima, transbordando.
	for x in range(3, 13):
		_dot(x, 4, BARREL_C[3] if x < 6 else BARREL_C[2])
		_dot(x, 3, OOZE_C[2] if x > 4 and x < 11 else BARREL_C[3])
	for x in range(5, 11):
		_dot(x, 2, OOZE_C[3] if x < 9 else OOZE_C[2])
	_dot(7, 1, OOZE_C[4])
	_dot(9, 2, SLIME)
	# Escorridos pela frente.
	for v: Vector2i in [Vector2i(4, 5), Vector2i(4, 6), Vector2i(4, 7), Vector2i(4, 8), Vector2i(10, 5), Vector2i(10, 6), Vector2i(11, 7)]:
		_dot(v.x, v.y, OOZE_C[3] if v.y < 7 else OOZE_C[2])
	# Gota branca pintada no meio.
	for v: Vector2i in [Vector2i(7, 8), Vector2i(7, 9), Vector2i(6, 10), Vector2i(7, 10), Vector2i(8, 10), Vector2i(7, 11)]:
		_dot(v.x, v.y, Color("#ece4f4"))
	_edge(INK_NINJA)


## Musgo roxo (2026-12-11): do escuro (beira de baixo) ao claro (pontas iluminadas); haste avermelhada e cápsula de esporo.
const MOSS_C: Array[Color] = [Color("#1d1026"), Color("#3a1a4c"), Color("#5a2a73"), Color("#7a3c94"), Color("#9a55b4"), Color("#bb7bd0"), Color("#e2b2f0")]
const MOSS_SETA: Array[Color] = [Color("#8a3a6a"), Color("#c8689a")]
const MOSS_CAP: Array[Color] = [Color("#a04a90"), Color("#ffd2f2")]
## Tufos do tapete (centro x, centro y, raio x, raio y em px de arte), de trás para a frente: cada um cobre o de trás, e o
## conjunto vira um tapete baixo e irregular de ~15 × 9 px de arte (as almofadas vizinhas de um canteiro se encostam). A
## pegada `moss` (map_mechanics.json `foot`: centro 8, 11,2, raios 7,4 × 4,4) cobre essa mancha no chão, nas duas peças.
const MOSS_LUMPS: Array[Vector4] = [Vector4(8.0, 9.0, 5.0, 2.6), Vector4(4.2, 11.6, 3.8, 3.0), Vector4(11.8, 11.0, 3.9, 3.2), Vector4(8.0, 13.0, 6.6, 2.6)]
const MOSS_B_LUMPS: Array[Vector4] = [Vector4(6.0, 9.2, 4.4, 2.6), Vector4(11.0, 9.8, 4.4, 2.8), Vector4(3.9, 12.4, 3.6, 2.8), Vector4(10.4, 12.9, 5.2, 2.7)]
## Hastes com a cápsula de esporo (x, y do pé, altura, inclinação da ponta em px de arte).
const MOSS_STALKS: Array[Vector4i] = [Vector4i(6, 9, 3, -1), Vector4i(11, 10, 2, 1)]
## Canteiros de musgo: ruído de baixa frequência por tile (escala em tiles) junta almofadas num tapete onde passa do limiar
## do tema (SiteTheme.deco_moss_bed); dentro do canteiro, chance de almofada por tile e de uma segunda no mesmo tile.
const MOSS_BED_SCALE := 5.0
const MOSS_BED_P := 0.7
const MOSS_BED_TWIN := 0.45


## Tapete de musgo: tufos baixos com luz de cima à esquerda, textura de pontinhos (as folhinhas, sem contorno duro), fiapos
## soltos na beira, a beira de baixo escura e a sombra no chão; por cima, hastes finas com a cápsula de esporo (pixel de alfa
## LAMP_A: pulsa no shader, `moss_cell`).
func _paint_moss(lumps: Array[Vector4], stalks: Array) -> void:
	# Sombra no chão (alfa < 0,5: o shader não trata como corpo).
	for y in range(12, 16):
		for x in range(0, 16):
			var d := (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(8.2, 14.4)) / Vector2(7.8, 1.7)
			if d.length() <= 1.0:
				_dot(x, y, Color(MOSS_C[0], 0.4))
	for lump: Vector4 in lumps:
		for y in range(0, 16):
			for x in range(0, 16):
				var d := (Vector2(x, y) + Vector2(0.5, 0.5) - Vector2(lump.x, lump.y)) / Vector2(lump.z, lump.w)
				var r := d.length() + (PmdHash.unit(x, y, 1301) - 0.5) * 0.34
				if r > 1.0:
					# Fiapo solto na beira de cima e dos lados (sem contorno: o musgo é felpudo).
					if r < 1.2 and d.y < 0.4 and PmdHash.unit(x, y, 1304) > 0.62 and _get_a(x, y) < 0.5:
						_dot(x, y, MOSS_C[3] if d.y < -0.3 else MOSS_C[2])
					continue
				var lit := -d.x * 0.5 - d.y * 0.85
				# Folhinhas em tufos de 2 px (hash por bloco) e um pouco de grão por pixel.
				var grain := (PmdHash.unit(x >> 1, y >> 1, 1302) - 0.5) * 1.1 + (PmdHash.unit(x, y, 1305) - 0.5) * 0.5
				var tone := 3.1 + lit * 1.3 - r * 0.8 + grain
				var c: Color = MOSS_C[clampi(int(round(tone)), 1, 5)]
				if r > 0.72 and d.y > 0.35:
					c = MOSS_C[1] if r < 0.9 else MOSS_C[0] # beira de baixo, na sombra
				elif lit > 0.35 and r < 0.8 and PmdHash.unit(x, y, 1303) > 0.88:
					c = MOSS_C[6] # ponta de folhinha pegando luz
				_dot(x, y, c)
	for st: Vector4i in stalks:
		for k in st.z:
			var x := st.x + (st.w if k >= st.z - 1 else 0)
			_dot(x, st.y - k, MOSS_SETA[1] if k >= st.z - 2 else MOSS_SETA[0])
		var top := Vector2i(st.x + st.w, st.y - st.z)
		_dot(top.x, top.y, Color(MOSS_CAP[1], LAMP_A))
		_dot(top.x + (1 if st.w >= 0 else -1), top.y, MOSS_CAP[0])


## Musgo roxo no tile (fora das passarelas de tábua, o campo de terra): avulso (chance `_p_moss`, ×3 na beira do pântano) ou
## em canteiro (MOSS_BED_*). Devolve true se pôs.
func _moss(tx: int, ty: int, near_water: bool, spots: Array[Vector3]) -> bool:
	var h := PmdHash.unit(tx, ty, 1010)
	if h < _p_moss * (3.0 if near_water else 1.0):
		_add(tx, ty, 26, MOSS, spots)
		return true
	if _p_moss_bed <= 0.0 or h >= MOSS_BED_P:
		return false
	if Gen._fbm(float(tx) / MOSS_BED_SCALE, float(ty) / MOSS_BED_SCALE, Gen.SEED + 1013) <= _p_moss_bed:
		return false
	_add(tx, ty, 26, MOSS if PmdHash.unit(tx, ty, 1015) < 0.4 else MOSS_B, spots)
	if PmdHash.unit(tx, ty, 1014) < MOSS_BED_TWIN:
		_add(tx, ty, 37, MOSS_B, spots)
	return true


## Estandarte ninja: vara escura com a trave no alto e o pano roxo pendurado, com a borda clara e o símbolo branco (losango
## com o ponto: o brasão do dojo); a ponta de baixo em duas línguas.
func _banner() -> void:
	for y in range(1, 16):
		_dot(3, y, POLE_C[1])
		_dot(4, y, POLE_C[0])
	for x in range(3, 14):
		_dot(x, 1, POLE_C[1])
	_dot(13, 0, POLE_C[1])
	for y in range(2, 13):
		for x in range(6, 13):
			if y >= 11 and (x == 9):
				continue
			var c: Color = BANNER_C[2] if x < 8 else BANNER_C[1]
			if x == 12:
				c = BANNER_C[0]
			if y == 2:
				c = BANNER_C[3]
			_dot(x, y, c)
	for v: Vector2i in [Vector2i(9, 5), Vector2i(8, 6), Vector2i(10, 6), Vector2i(9, 7), Vector2i(9, 6)]:
		_dot(v.x, v.y, BANNER_C[3] if v != Vector2i(9, 6) else BANNER_C[1])
	_edge(INK_NINJA)


## Arbusto seco espinhoso: galhos retorcidos cinza-arroxeados sem folhas, com espinhos claros e um fruto roxo.
func _thorn() -> void:
	var tips: Array[Vector2i] = [Vector2i(2, 5), Vector2i(5, 2), Vector2i(9, 3), Vector2i(13, 6), Vector2i(12, 9), Vector2i(3, 9)]
	var root := Vector2(8.0, 15.0)
	for k in tips.size():
		var tip := Vector2(tips[k])
		for i in 14:
			var u := float(i) / 13.0
			var p := root.lerp(tip, u) + Vector2(sin(u * 5.0 + float(k)) * 1.2, 0.0)
			var c: Color = THORN_C[1] if u < 0.5 else THORN_C[2]
			_dot(int(p.x), int(p.y), c)
			if i % 4 == 2:
				_dot(int(p.x) + (1 if k % 2 == 0 else -1), int(p.y) - 1, THORN_C[3])
	for x in range(5, 12):
		_dot(x, 15, THORN_C[0])
	_dot(10, 6, OOZE_C[3])
	_dot(11, 6, OOZE_C[2])
	_dot(4, 8, OOZE_C[3])
	_edge(INK_NINJA)


# ---------------- Saffron (fatia K5e) ----------------

const IRON_C: Array[Color] = [Color("#1f2130"), Color("#3a3d52"), Color("#6a6f8c")]
const LAMP_GLASS := Color("#fff1c4")
const LAMP_HALO := Color("#ffc6ea")
const HYDRANT_C: Array[Color] = [Color("#6e1420"), Color("#b0252f"), Color("#e0505a"), Color("#f59aa0")]
const BENCH_C: Array[Color] = [Color("#5a3420"), Color("#8a5530"), Color("#b97c48")]
const CONE_C: Array[Color] = [Color("#9a330a"), Color("#e8640f"), Color("#ffa65c"), Color("#f4f1ea")]
const INK_CITY := Color("#0e0d14")


## Poste de ferro: pé largo com o anel, haste fina com o brilho à esquerda, a lanterna de quatro vidros acesa com o
## chapéu, e um halo rosado translúcido em volta da luz (pintado depois do contorno).
func _lamppost() -> void:
	for y in range(4, 16):
		_dot(7, y, IRON_C[2] if y % 4 != 0 else IRON_C[1])
		_dot(8, y, IRON_C[1])
	for x in range(5, 11):
		_dot(x, 15, IRON_C[0])
		_dot(x, 14, IRON_C[1] if x > 5 and x < 10 else IRON_C[0])
	_dot(6, 13, IRON_C[1])
	_dot(9, 13, IRON_C[0])
	_dot(6, 10, IRON_C[2])
	_dot(9, 10, IRON_C[0])
	for x in range(6, 10):
		_dot(x, 0, IRON_C[1])
		_dot(x, 4, IRON_C[0])
	for y in range(1, 4):
		_dot(5 if y == 1 else 6, y, IRON_C[1])
		_dot(10 if y == 1 else 9, y, IRON_C[0])
		_dot(7, y, LAMP_GLASS)
		_dot(8, y, LAMP_GLASS if y > 1 else Color("#ffd98a"))
	_edge(INK_CITY)
	for v: Vector2i in [Vector2i(4, 2), Vector2i(11, 2), Vector2i(5, 4), Vector2i(10, 4), Vector2i(6, 5), Vector2i(9, 5), Vector2i(4, 1), Vector2i(11, 1)]:
		if _get_a(v.x, v.y) < 0.5:
			_dot(v.x, v.y, Color(LAMP_HALO, 0.35))


## Hidrante vermelho: domo com a tampa, corpo com a luz à esquerda, as duas bocas de lado com as porcas e o pé escuro.
func _hydrant() -> void:
	for y in range(6, 16):
		for x in range(5, 11):
			var c: Color = HYDRANT_C[2] if x == 5 else (HYDRANT_C[1] if x < 9 else HYDRANT_C[0])
			if y == 7:
				c = HYDRANT_C[3] if x < 8 else HYDRANT_C[1]
			if y >= 14:
				c = HYDRANT_C[0]
			_dot(x, y, c)
	for x in range(6, 10):
		_dot(x, 5, HYDRANT_C[2] if x < 8 else HYDRANT_C[1])
	for x in range(7, 9):
		_dot(x, 4, HYDRANT_C[3] if x == 7 else HYDRANT_C[2])
		_dot(x, 3, IRON_C[2])
	for y in range(9, 11):
		_dot(3, y, HYDRANT_C[2])
		_dot(4, y, HYDRANT_C[1])
		_dot(11, y, HYDRANT_C[1])
		_dot(12, y, HYDRANT_C[0])
	_dot(3, 9, IRON_C[2])
	_dot(12, 9, IRON_C[1])
	_dot(7, 11, HYDRANT_C[3])
	_edge(INK_CITY)


## Banco de praça: encosto de duas ripas, assento de ripas com a luz de cima, braços e pés de ferro.
func _bench() -> void:
	for x in range(2, 14):
		_dot(x, 5, BENCH_C[2])
		_dot(x, 6, BENCH_C[1])
		_dot(x, 8, BENCH_C[2] if x % 5 != 0 else BENCH_C[1])
		_dot(x, 9, BENCH_C[1])
		_dot(x, 10, BENCH_C[2])
		_dot(x, 11, BENCH_C[0])
	for y in range(4, 16):
		if y == 7 or y >= 12 or y == 4:
			_dot(2, y, IRON_C[1])
			_dot(13, y, IRON_C[0])
	for y in range(12, 16):
		_dot(4, y, IRON_C[1])
		_dot(11, y, IRON_C[0])
	_edge(INK_CITY)


## Cone de trânsito: corpo laranja que alarga para baixo, duas faixas refletivas brancas e a base quadrada escura.
func _cone() -> void:
	for y in range(3, 14):
		var half := 0.8 + float(y - 3) * 0.42
		for x in range(0, 16):
			var dx := float(x) + 0.5 - 8.0
			if absf(dx) > half:
				continue
			var c: Color = CONE_C[2] if dx < -half * 0.3 else (CONE_C[1] if dx < half * 0.5 else CONE_C[0])
			if y == 7 or y == 8 or y == 11:
				c = CONE_C[3] if dx < half * 0.5 else CONE_C[3].darkened(0.25)
			_dot(x, y, c)
	for x in range(2, 14):
		_dot(x, 14, CONE_C[0])
		_dot(x, 15, CONE_C[0].darkened(0.3))
	_edge(INK_CITY)


# ---------------- Cinnabar (fatia K5f) ----------------

const BASALT_C: Array[Color] = [Color("#211b20"), Color("#3a3034"), Color("#544649"), Color("#766564")]
const SULFUR_C: Array[Color] = [Color("#8a6a18"), Color("#d8b438"), Color("#f4e27a")]
const EMBER_C: Array[Color] = [Color(0.85, 0.22, 0.05, LAMP_A), Color(1.0, 0.62, 0.18, LAMP_A), Color(1.0, 0.9, 0.55, LAMP_A)]
const CHAR_C: Array[Color] = [Color("#0e0b0b"), Color("#221a17"), Color("#3a2e28")]
const BRICK_C: Array[Color] = [Color("#3a1f18"), Color("#5e3326"), Color("#84503a"), Color("#cfc6b8")]
const INK_VOLCANO := Color("#08060a")


## Fumarola: monte baixo de crosta de enxofre (amarelo e ocre) com a boca escura e a brasa lá dentro (pulsa no shader).
func _fumarole() -> void:
	for y in range(10, 16):
		var half := 2.0 + float(y - 10) * 1.1
		for x in range(0, 16):
			var dx := float(x) + 0.5 - 8.0
			if absf(dx) > half:
				continue
			var c: Color = SULFUR_C[1] if dx < -half * 0.3 else (SULFUR_C[0] if dx > half * 0.4 else BASALT_C[2])
			if y == 15:
				c = BASALT_C[1]
			elif PmdHash.unit(x, y, 1101) < 0.25:
				c = SULFUR_C[2]
			_dot(x, y, c)
	for x in range(6, 10):
		_dot(x, 10, BASALT_C[0])
		_dot(x, 11, EMBER_C[1] if x == 7 or x == 8 else BASALT_C[0])
	_dot(7, 10, EMBER_C[0])
	_edge(INK_VOLCANO)


## Rocha de magma: bloco de basalto anguloso com a luz em cima e as rachas acesas por dentro (pulsam no shader).
func _magma_rock() -> void:
	for y in range(6, 16):
		var w := 5.0 + 2.2 * sin(clampf(float(y - 5) / 10.0, 0.0, 1.0) * PI * 0.9)
		for x in range(0, 16):
			var dx := float(x) + 0.5 - 8.0
			if absf(dx) > w or (y == 6 and absf(dx) > 2.5) or (y == 7 and absf(dx) > 4.0):
				continue
			var c: Color = BASALT_C[3] if dx < -w * 0.4 and y < 11 else (BASALT_C[2] if dx < w * 0.3 else BASALT_C[1])
			if y == 15:
				c = BASALT_C[0]
			_dot(x, y, c)
	for v: Vector2i in [Vector2i(6, 9), Vector2i(7, 10), Vector2i(7, 11), Vector2i(8, 12), Vector2i(9, 12), Vector2i(10, 13), Vector2i(5, 13), Vector2i(6, 12)]:
		_dot(v.x, v.y, EMBER_C[1])
	_dot(7, 11, EMBER_C[2])
	_dot(9, 12, EMBER_C[0])
	_edge(INK_VOLCANO)


## Toco carbonizado: tronco curto e rachado em escamas de carvão, com dois galhos quebrados e uma brasa morta no corte.
func _char_stump() -> void:
	for y in range(5, 16):
		for x in range(5, 11):
			var c: Color = CHAR_C[2] if x == 5 else (CHAR_C[1] if x < 9 else CHAR_C[0])
			if (x + y * 2) % 5 == 0:
				c = CHAR_C[0]
			_dot(x, y, c)
	for x in range(3, 13):
		_dot(x, 15, CHAR_C[0])
	_dot(4, 14, CHAR_C[1])
	_dot(11, 14, CHAR_C[0])
	for k in 3:
		_dot(4 - k, 7 - k, CHAR_C[1])
		_dot(11 + k, 9 - k, CHAR_C[1])
	for x in range(6, 10):
		_dot(x, 4, Color("#4a3a30"))
	_dot(7, 4, Color("#6a3020"))
	_edge(INK_VOLCANO)


## Entulho da mansão: três tijolos chamuscados empilhados e um caco de mármore do friso.
func _rubble() -> void:
	for r: Array in [[2, 12, 6, 0], [7, 13, 6, 1], [4, 9, 6, 2]]:
		var x0 := int(r[0])
		var y0 := int(r[1])
		var w := int(r[2])
		var tone := int(r[3])
		for y in range(y0, y0 + 3):
			for x in range(x0, x0 + w):
				var c: Color = BRICK_C[2] if y == y0 else (BRICK_C[1] if tone != 1 else BRICK_C[0])
				if PmdHash.unit(x, y, 1102 + tone) < 0.2:
					c = CHAR_C[1]
				_dot(x, y, c)
	for x in range(10, 14):
		_dot(x, 11, BRICK_C[3])
		_dot(x, 12, BRICK_C[3].darkened(0.3))
	_edge(INK_VOLCANO)


# ---------------- Viridian (fatia K5g) ----------------

const SPOIL_C: Array[Color] = [Color("#1e1610"), Color("#33261a"), Color("#4a3826"), Color("#66503a")]
const PIPE_C: Array[Color] = [Color("#2c3036"), Color("#56606b"), Color("#9aa4b0"), Color("#0e0f12")]
const WORK_C: Array[Color] = [Color("#e8682a"), Color("#f2efe6"), Color("#3a2617"), Color("#c8202b")]
const AMBER_C := Color(1.0, 0.68, 0.16, LAMP_A)
const INK_QUARRY := Color("#07070a")


## Monte de terra escavada: o monte com a luz em cima à esquerda, torrões soltos e a pá espetada (cabo de madeira).
func _spoil() -> void:
	for y in range(7, 16):
		var half := 1.5 + float(y - 7) * 0.85
		for x in range(0, 16):
			var dx := float(x) + 0.5 - 8.0
			if absf(dx) > half:
				continue
			var c: Color = SPOIL_C[3] if dx < -half * 0.35 and y < 12 else (SPOIL_C[2] if dx < half * 0.3 else SPOIL_C[1])
			if y == 15:
				c = SPOIL_C[0]
			elif PmdHash.unit(x, y, 1201) < 0.18:
				c = SPOIL_C[0]
			_dot(x, y, c)
	for y in range(1, 9):
		_dot(10, y, WORK_C[2])
	_dot(9, 1, WORK_C[2])
	_dot(11, 1, WORK_C[2])
	for y in range(8, 11):
		for x in range(9, 12):
			_dot(x, y, PIPE_C[2] if x == 9 else PIPE_C[1])
	_edge(INK_QUARRY)


## Pilha de canos de aço: três canos deitados (dois embaixo, um em cima) vistos pela ponta, com a boca escura.
func _pipes() -> void:
	for p: Vector2i in [Vector2i(5, 12), Vector2i(11, 12), Vector2i(8, 8)]:
		for y in range(p.y - 3, p.y + 4):
			for x in range(p.x - 3, p.x + 4):
				var d := Vector2(float(x) - float(p.x), float(y) - float(p.y)).length()
				if d > 3.2:
					continue
				var c: Color = PIPE_C[3] if d < 1.4 else (PIPE_C[2] if (x - p.x) + (y - p.y) < -1 else PIPE_C[1])
				if d > 2.6:
					c = PIPE_C[0]
				_dot(x, y, c)
	for x in range(2, 15):
		_dot(x, 15, PIPE_C[0])
	_edge(INK_QUARRY)


## Cavalete de obra: tábua listrada de laranja e branco sobre dois pés, com a lâmpada âmbar de aviso no alto (pulsa).
func _barrier() -> void:
	for y in range(6, 10):
		for x in range(1, 15):
			var c: Color = WORK_C[0] if ((x + y) / 3) % 2 == 0 else WORK_C[1]
			if y == 9:
				c = c.darkened(0.3)
			_dot(x, y, c)
	for y in range(10, 16):
		_dot(3, y, WORK_C[2])
		_dot(12, y, WORK_C[2])
		_dot(2 + (y - 10) / 3, y, WORK_C[2])
		_dot(13 - (y - 10) / 3, y, WORK_C[2])
	for x in range(6, 10):
		_dot(x, 5, Color("#2a2a2e"))
	for x in range(6, 10):
		for y in range(2, 5):
			_dot(x, y, AMBER_C)
	_edge(INK_QUARRY)


## Caixote da Equipe Rocket: tábuas com as cantoneiras e o R vermelho pintado.
func _rcrate() -> void:
	for y in range(5, 16):
		for x in range(2, 14):
			var c: Color = Color("#6b4a2c") if (y / 3) % 2 == 0 else Color("#5a3d24")
			if y < 8:
				c = Color("#9c7448") if x % 4 != 1 else Color("#6b4a2c")
			if x < 4 or x > 11:
				c = PIPE_C[1] if (y < 7 or y > 13) else c
			if y == 15:
				c = Color("#3a2617")
			_dot(x, y, c)
	var glyph: Array[String] = ["##.", "#.#", "##.", "#.#", "#.#"]
	for gy in 5:
		for gx in 3:
			if glyph[gy][gx] == "#":
				_dot(7 + gx, 9 + gy, WORK_C[3])
	_edge(INK_QUARRY)


# ---------------- Monte Lua, Esconderijo Rocket e Torre Pokémon (plano kanto, K6)

const CRYSTAL_C: Array[Color] = [Color("#1b3a5c"), Color("#3c7fc0"), Color("#8fd6ff"), Color("#e8fbff")]
const CRYSTAL_GLOW := Color(0.62, 0.9, 1.0, LAMP_A)
const CAVE_ROCK: Array[Color] = [Color("#141824"), Color("#232a3a"), Color("#343d52"), Color("#4b5670")]
const SHROOM_C: Array[Color] = [Color("#1d2c48"), Color("#2f6fb4"), Color("#62c4ff"), Color("#d4f4ff")]
const MOON_C: Array[Color] = [Color("#5f5a7a"), Color("#a59fc4"), Color("#e6e0ff")]
const INK_CAVE := Color("#04050a")
const ROCKET_STEEL: Array[Color] = [Color("#121419"), Color("#262b35"), Color("#3c4352"), Color("#5f6a7e")]
const SCREEN_C: Array[Color] = [Color(0.25, 1.0, 0.6, LAMP_A), Color(1.0, 0.25, 0.22, LAMP_A)]
const BEACON_RED := Color(1.0, 0.18, 0.12, LAMP_A)
const R_RED := Color("#c8202b")
const INK_ROCKET := Color("#050608")
const GRAVE_C: Array[Color] = [Color("#2f2a38"), Color("#4c4558"), Color("#6f6880"), Color("#9a92aa")]
const WAX_C: Array[Color] = [Color("#b9ad9a"), Color("#e8dfcc"), Color("#fff6e0")]
const FLAME_C := Color(1.0, 0.72, 0.3, LAMP_A)
const BRONZE_C: Array[Color] = [Color("#3a2a1c"), Color("#6a4c2a"), Color("#a07840")]
const WREATH_C: Array[Color] = [Color("#1c2a1c"), Color("#34503a"), Color("#7a4fb8"), Color("#c9a6ff")]
const INK_TOWER := Color("#08060c")


## Cristal da caverna: três prismas de pontas de alturas diferentes, a face clara à esquerda e o miolo que brilha (pulsa
## no shader, EMBER_CELLS); a base de rocha escura.
func _crystal() -> void:
	for spec: Vector3i in [Vector3i(5, 15, 9), Vector3i(9, 15, 12), Vector3i(12, 15, 6)]:
		var cx := spec.x
		var h := spec.z
		for y in range(spec.y - h, spec.y + 1):
			var k := y - (spec.y - h)
			var half := 0 if k < 2 else (1 if k < h - 1 else 2)
			for x in range(cx - half, cx + half + 1):
				var c: Color = CRYSTAL_C[2] if x < cx else (CRYSTAL_C[1] if x == cx else CRYSTAL_C[0])
				if k == 0:
					c = CRYSTAL_C[3]
				_dot(x, y, c)
		_dot(cx, spec.y - h + 3, CRYSTAL_GLOW)
		_dot(cx, spec.y - h + 4, CRYSTAL_GLOW)
	for x in range(2, 15):
		_dot(x, 15, CAVE_ROCK[1] if x % 3 != 0 else CAVE_ROCK[2])
	_edge(INK_CAVE)


## Cogumelos luminosos azuis: quatro chapéus redondos em talos de alturas diferentes, as pintas claras acesas (pulsam).
func _glowcap() -> void:
	for spec: Vector3i in [Vector3i(4, 15, 4), Vector3i(8, 15, 7), Vector3i(12, 15, 3), Vector3i(10, 15, 2)]:
		var cx := spec.x
		var top := spec.y - spec.z
		for y in range(top, spec.y + 1):
			_dot(cx, y, SHROOM_C[0])
		var r := 2 if spec.z > 3 else 1
		for x in range(cx - r, cx + r + 1):
			_dot(x, top - 1, SHROOM_C[1])
			if absi(x - cx) < r:
				_dot(x, top - 2, SHROOM_C[2])
		_dot(cx, top - 2, Color(SHROOM_C[3], LAMP_A))
		if r > 1:
			_dot(cx - 1, top - 1, Color(SHROOM_C[2], LAMP_A))
	_edge(INK_CAVE)


## Estalagmite: uma ponta de rocha que sobe do chão, com os anéis de escorrimento e a gota brilhando na ponta.
func _stalag() -> void:
	for y in range(2, 16):
		var half := float(y - 2) * 0.36 + 0.4
		for x in 16:
			var dx := float(x) + 0.5 - 8.0
			if absf(dx) > half:
				continue
			var c: Color = CAVE_ROCK[3] if dx < -half * 0.4 else (CAVE_ROCK[2] if dx < half * 0.3 else CAVE_ROCK[1])
			if y % 4 == 1 and absf(dx) < half - 0.5:
				c = CAVE_ROCK[0] # anel de escorrimento
			_dot(x, y, c)
	_dot(8, 2, CRYSTAL_C[3])
	_edge(INK_CAVE)


## Pedra da lua: uma rocha lilás clara com a lua crescente gravada que cintila (pulsa) e o pó brilhando em volta.
func _moonrock() -> void:
	for y in range(6, 16):
		for x in range(2, 14):
			var nx := (float(x) - 7.5) / 5.8
			var ny := (float(y) - 11.0) / 4.8
			if nx * nx + ny * ny > 1.0:
				continue
			var lit := -nx * 0.6 - ny * 0.8
			var c: Color = MOON_C[2] if lit > 0.55 else (MOON_C[1] if lit > -0.3 else MOON_C[0])
			_dot(x, y, c)
	for p: Vector2i in [Vector2i(6, 9), Vector2i(6, 10), Vector2i(6, 11), Vector2i(7, 12), Vector2i(8, 12), Vector2i(7, 8), Vector2i(8, 8)]:
		_dot(p.x, p.y, Color(1.0, 0.98, 0.8, LAMP_A))
	_dot(2, 4, MOON_C[2])
	_dot(13, 3, MOON_C[1])
	_dot(11, 5, MOON_C[2])
	_edge(INK_CAVE)


## Painel da Equipe Rocket: um console de aço com o teclado inclinado e duas telas (verde e vermelha) que piscam.
func _console() -> void:
	for y in range(3, 16):
		for x in range(2, 14):
			var c: Color = ROCKET_STEEL[2] if x < 4 else ROCKET_STEEL[1]
			if y == 15:
				c = ROCKET_STEEL[0]
			_dot(x, y, c)
	for y in range(4, 8):
		for x in range(4, 8):
			_dot(x, y, SCREEN_C[0] if (y + x) % 3 != 0 else Color("#0d2a1c"))
		for x in range(9, 13):
			_dot(x, y, SCREEN_C[1] if y != 6 else Color("#2a0d0d"))
	for x in range(3, 13):
		_dot(x, 10, ROCKET_STEEL[3])
		if x % 2 == 0:
			_dot(x, 11, ROCKET_STEEL[0])
	_dot(7, 13, R_RED)
	_dot(8, 13, R_RED)
	_edge(INK_ROCKET)


## Giroflex de alerta num poste: a cúpula vermelha (pulsa como luz que gira) com a grade e a base de aço.
func _beacon() -> void:
	for y in range(6, 15):
		_dot(7, y, ROCKET_STEEL[2])
		_dot(8, y, ROCKET_STEEL[1])
	for x in range(5, 11):
		_dot(x, 15, ROCKET_STEEL[1])
		_dot(x, 14, ROCKET_STEEL[2] if x < 7 else ROCKET_STEEL[1])
	for y in range(1, 6):
		for x in range(5, 11):
			if y == 1 and (x == 5 or x == 10):
				continue
			_dot(x, y, BEACON_RED if x % 2 == 1 or y == 2 else Color("#7a1010"))
	for x in range(5, 11):
		_dot(x, 6, ROCKET_STEEL[3])
	_edge(INK_ROCKET)


## Rack de servidores: o gabinete alto com as gavetas e as fileiras de LEDs verdes e âmbar (piscam).
func _rack() -> void:
	for y in range(0, 16):
		for x in range(3, 13):
			var c: Color = ROCKET_STEEL[1] if x > 3 else ROCKET_STEEL[2]
			if y % 3 == 2:
				c = ROCKET_STEEL[0]
			if y == 15:
				c = ROCKET_STEEL[0]
			_dot(x, y, c)
		if y % 3 == 0 and y < 15:
			_dot(5, y, Color(0.3, 1.0, 0.45, LAMP_A))
			_dot(7, y, Color(1.0, 0.7, 0.2, LAMP_A) if y % 2 == 0 else ROCKET_STEEL[3])
			_dot(11, y, ROCKET_STEEL[3])
	_edge(INK_ROCKET)


## Cano com válvula: o cano que sai do chão e faz a curva, o volante vermelho de raios e a placa de pressão.
func _valve() -> void:
	for y in range(8, 16):
		_dot(4, y, ROCKET_STEEL[3])
		_dot(5, y, ROCKET_STEEL[2])
		_dot(6, y, ROCKET_STEEL[1])
	for x in range(4, 14):
		_dot(x, 6, ROCKET_STEEL[3])
		_dot(x, 7, ROCKET_STEEL[2])
		_dot(x, 8, ROCKET_STEEL[1])
	for a in 12:
		var ang := float(a) / 12.0 * TAU
		_dot(9 + roundi(cos(ang) * 3.2), 3 + roundi(sin(ang) * 2.4), R_RED)
	_dot(9, 3, ROCKET_STEEL[3])
	_dot(9, 4, ROCKET_STEEL[2])
	_dot(9, 5, ROCKET_STEEL[2])
	for y in range(10, 14):
		for x in range(9, 13):
			_dot(x, y, Color("#e8e2d0") if y > 10 else Color("#b4ad9a"))
	_dot(10, 12, R_RED)
	_edge(INK_ROCKET)


## Lápide: pedra de topo arredondado, gasta, com a cruz gravada, o musgo roxo no pé e a rachadura.
func _grave() -> void:
	for y in range(2, 15):
		for x in range(3, 13):
			if y < 5:
				var dx := float(x) + 0.5 - 8.0
				if dx * dx + float(5 - y) * float(5 - y) * 2.2 > 22.0:
					continue
			var c: Color = GRAVE_C[3] if x < 5 else (GRAVE_C[2] if x < 11 else GRAVE_C[1])
			_dot(x, y, c)
	for y in range(5, 11):
		_dot(8, y, GRAVE_C[0])
	for x in range(6, 11):
		_dot(x, 7, GRAVE_C[0])
	_dot(10, 11, GRAVE_C[0])
	_dot(11, 12, GRAVE_C[0])
	for x in range(2, 14):
		_dot(x, 15, Color("#3a2e48") if x % 3 else Color("#5a4878"))
		_dot(x, 14, GRAVE_C[1] if x > 3 and x < 12 else Color("#3a2e48"))
	_edge(INK_TOWER)


## Velas acesas: três velas de alturas diferentes com a cera escorrida e a chama (tremula no shader).
func _candles() -> void:
	for spec: Vector2i in [Vector2i(5, 6), Vector2i(8, 9), Vector2i(11, 4)]:
		var x := spec.x
		var top := 15 - spec.y
		for y in range(top, 16):
			_dot(x, y, WAX_C[1])
			_dot(x + 1, y, WAX_C[0])
		_dot(x, top, WAX_C[2])
		_dot(x + 1, top + 2, WAX_C[2]) # cera escorrida
		_dot(x, top - 1, Color("#222018"))
		_dot(x, top - 2, FLAME_C)
		_dot(x, top - 3, Color(1.0, 0.95, 0.7, LAMP_A))
	for x in range(3, 14):
		_dot(x, 15, WAX_C[0])
	_edge(INK_TOWER)


## Incensário de bronze: o pote com as alças e a brasa acesa no alto (pulsa), e o fio de fumaça que sobe.
func _incense() -> void:
	for y in range(8, 15):
		var half := 4 if y < 13 else 3
		for x in range(8 - half, 8 + half):
			var c: Color = BRONZE_C[2] if x < 7 else (BRONZE_C[1] if x < 10 else BRONZE_C[0])
			_dot(x, y, c)
	for x in range(5, 11):
		_dot(x, 15, BRONZE_C[0])
	_dot(3, 9, BRONZE_C[1])
	_dot(12, 9, BRONZE_C[0])
	for x in range(5, 11):
		_dot(x, 7, Color(1.0, 0.45, 0.2, LAMP_A) if x % 2 == 0 else Color("#3a1a10"))
	for y in range(1, 7):
		_dot(8 + (1 if (y / 2) % 2 == 0 else 0), y, Color(0.85, 0.82, 0.92, 0.45))
	_edge(INK_TOWER)


## Coroa de flores: a guirlanda de folhas escuras num tripé, com as flores roxas e o laço.
func _wreath() -> void:
	for a in 20:
		var ang := float(a) / 20.0 * TAU
		var x := 8 + roundi(cos(ang) * 5.0)
		var y := 7 + roundi(sin(ang) * 5.0)
		_dot(x, y, WREATH_C[1])
		_dot(x, y + 1, WREATH_C[0])
		if a % 3 == 0:
			_dot(x, y, WREATH_C[3])
			_dot(x + 1, y, WREATH_C[2])
	for y in range(12, 16):
		_dot(5 + (y - 12) / 2, y, BRONZE_C[0])
		_dot(11 - (y - 12) / 2, y, BRONZE_C[0])
	_dot(7, 12, WREATH_C[2])
	_dot(9, 12, WREATH_C[2])
	_dot(8, 11, WREATH_C[3])
	_edge(INK_TOWER)
