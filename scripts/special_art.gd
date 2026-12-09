class_name SpecialArt
extends RefCounted

## Arte dos altares, fontes e armadilhas (plano 2026-12-08-altares-fontes-armadilhas, P3), no traço dos baús
## (chest_art.gd): linhas de caracteres → Image, feitas uma vez e guardadas; 1 px de arte = PX px de mundo.
## - Altar (16 × 18): pedestal de pedra velha (capitel com a cuba do orbe, coluna com a runa do poder entalhada,
##   dois degraus de base), musgo e uma rachadura. A runa muda com o poder (chama, raio, ímã, ampulheta). O orbe é
##   um cristal (7 × 9) em tons de cinza, tingido com a cor do poder no desenho.
## - Fonte (28 × 16): bacia rasa de pedras em elipse, feita por fórmula (anel de pedras com juntas, luz do alto à
##   esquerda, musgo); a água é o shader spring_water.gdshader.
## - Armadilha (12 × 7/8): placa discreta por tipo: esporos roxos, gosma verde, mina de espinhos com runa laranja.
##   O "glifo" (as partes que brilham) é uma textura à parte, desenhada com luz somada que respira.
## Materiais compartilhados (um por modo do shader), criados uma vez: special_glow (luz somada), spring_water e
## special_burst (estouros).
## Também: on_screen(), a checagem barata de "está perto da tela" que as peças usam antes de animar.

const PX := 2.0
const ALTAR_ROWS := [
	".kkkkkkkkkkkkkk.", "kwlllxxxxxxllldk", "kmmmmmmmmmmmmmdk", ".kddddddddddddk.", "...kkmmmmmmkk...",
	"....klmmmmdk....", "....klRRRRdk....", "....klRRRRdk....", "....klRRRRdk....", "....klRRRRdk....",
	"....klRRRRdk....", "....klmgmmdk....", "..kllllllllllk..", "..kmmcmmmmmmdk..", ".kllllllllllllk.",
	"kmmmgmmmmmmmmmdk", "kssssssssssssssk", ".kkkkkkkkkkkkkk."]
const ALTAR_PAL := {"k": Color("1c1a22"), "w": Color("d8d4c6"), "l": Color("a9a493"), "m": Color("7d796b"),
	"d": Color("57544a"), "s": Color("3a382f"), "x": Color("24222b"), "g": Color("4f7a3a"), "c": Color("3d3a32")}
const RUNE_AT := Vector2i(6, 6)
## Runas 4 × 5, uma por poder: Fúria (chama), Raio, Ímã e Pressa (ampulheta).
const RUNES := [
	["..#.", ".##.", "####", "####", ".##."],
	["..##", ".##.", "####", ".##.", "##.."],
	[".##.", "#..#", "#..#", "#..#", "#..#"],
	["####", "#..#", ".##.", "####", "####"],
]
const ORB_ROWS := ["...k...", "..kwk..", ".kwllk.", "kwlllmk", "klllmmk", "kllmmdk", ".kmmdk.", "..kdk..", "...k..."]
const ORB_PAL := {"k": Color(0.22, 0.22, 0.25), "w": Color(1, 1, 1), "l": Color(0.86, 0.86, 0.88),
	"m": Color(0.62, 0.62, 0.66), "d": Color(0.42, 0.42, 0.46)}
## Armadilhas: placa (desenho normal) e os caracteres que também vão para o glifo (luz somada).
const TRAP_ROWS := [
	["...kkk......", "..kpwpk.kkk.", "..kpppk.kwpk", "..kdpdk.kdk.", ".bbkdkbbbkbb", "bbgbbbbgbbbb",
		".bbbbgbbbbb.", "...bbbbbb..."],
	["...kkkkk....", ".kkgwggggkk.", "kggwggoggggk", "kgggogggggdk", ".kdggggggdk.", "..kkdddddkk.",
		"....kkkkk..."],
	["...k.kk.k...", "..kkmmmmkk..", ".kmllrrllmk.", "kkmlrrrrlmkk", ".kmllrrllmk.", "..kkmmmmkk..",
		"...k.kk.k..."],
]
const TRAP_PAL := [
	{"k": Color("1b1325"), "p": Color("7a4590"), "w": Color("c99ad8"), "d": Color("4a2858"), "b": Color(0.17, 0.2, 0.13, 0.85),
		"g": Color(0.25, 0.33, 0.18, 0.85)},
	{"k": Color("1a2610"), "g": Color("4f7a2a"), "w": Color("a8d27a"), "o": Color("78b844"), "d": Color("34521c")},
	{"k": Color("1a1614"), "l": Color("5e554c"), "m": Color("3f3832"), "r": Color("5a2410")},
]
const TRAP_GLOW := ["pw", "wo", "r"]
const SPRING_W := 28
const SPRING_H := 16
const SPRING_INNER := Vector2(10.5, 5.6) ## semieixos da bacia (px de arte); a água cobre isso
const STONES := 11

static var _altar: Array[Texture2D] = []
static var _rune: Array[Texture2D] = []
static var _trap: Array[Texture2D] = []
static var _trap_glyph: Array[Texture2D] = []
static var _orb: Texture2D
static var _glow: Texture2D
static var _spring: Texture2D
static var _white: Texture2D
static var _glow_mat: Array[ShaderMaterial] = []
static var _burst_mat: Array[ShaderMaterial] = []
static var _water_mat: ShaderMaterial


static func altar(variant: int) -> Texture2D:
	_ensure()
	return _altar[variant]


static func rune(variant: int) -> Texture2D:
	_ensure()
	return _rune[variant]


static func orb() -> Texture2D:
	_ensure()
	return _orb


## Brilho redondo em degraus (32 × 32, branco com alfa), esticado para halo, luz no chão e reflexo.
static func glow() -> Texture2D:
	_ensure()
	return _glow


static func trap(variant: int) -> Texture2D:
	_ensure()
	return _trap[variant]


static func trap_glyph(variant: int) -> Texture2D:
	_ensure()
	return _trap_glyph[variant]


static func spring() -> Texture2D:
	_ensure()
	return _spring


## Textura 1 × 1 branca: dá UV 0..1 no retângulo para os shaders procedurais.
static func white() -> Texture2D:
	_ensure()
	return _white


## Tamanho em px de mundo.
static func size_of(t: Texture2D) -> Vector2:
	return Vector2(float(t.get_width()), float(t.get_height())) * PX


## Material de luz somada (special_glow.gdshader) no modo 1..4.
static func glow_mat(mode: int) -> ShaderMaterial:
	if _glow_mat.is_empty():
		var sh := load("res://shaders/special_glow.gdshader") as Shader
		for m in 5:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("mode", m)
			_glow_mat.append(mat)
	return _glow_mat[mode]


## Material do estouro (special_burst.gdshader) da camada `kind`, para um retângulo de `size` px de mundo.
static func burst_mat(kind: int, size: Vector2) -> ShaderMaterial:
	if _burst_mat.is_empty():
		var sh := load("res://shaders/special_burst.gdshader") as Shader
		for k in 4:
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("kind", k)
			_burst_mat.append(mat)
	_burst_mat[kind].set_shader_parameter("size_px", size)
	return _burst_mat[kind]


static func water_mat() -> ShaderMaterial:
	if _water_mat == null:
		_water_mat = ShaderMaterial.new()
		_water_mat.shader = load("res://shaders/spring_water.gdshader") as Shader
		_water_mat.set_shader_parameter("size_px", water_rect().size)
	return _water_mat


## Retângulo da água da fonte, relativo ao pé (o meio da bacia fica 8 px acima do pé, como o alcance da cura).
static func water_rect() -> Rect2:
	var s := SPRING_INNER * PX * 2.0
	return Rect2(Vector2(-s.x * 0.5, -8.0 - s.y * 0.5), s)


## O item está a menos de `margin` px de tela da área visível (checagem barata, uma soma e uma comparação).
static func on_screen(ci: CanvasItem, margin: float) -> bool:
	var at := ci.get_global_transform_with_canvas().origin
	return ci.get_viewport_rect().grow(margin).has_point(at)


static func _ensure() -> void:
	if _white != null:
		return
	var one := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	one.fill(Color.WHITE)
	_white = ImageTexture.create_from_image(one)
	for v in RUNES.size():
		var base := ChestArt.rows_image(ALTAR_ROWS, ALTAR_PAL)
		var glyph := Image.create(base.get_width(), base.get_height(), false, Image.FORMAT_RGBA8)
		glyph.fill(Color(0, 0, 0, 0))
		var rows: Array = RUNES[v]
		for y in rows.size():
			for x in (rows[y] as String).length():
				var at := RUNE_AT + Vector2i(x, y)
				if (rows[y] as String)[x] == "#":
					base.set_pixelv(at, ALTAR_PAL["x"])
					glyph.set_pixelv(at, Color.WHITE)
				else:
					base.set_pixelv(at, ALTAR_PAL["m"])
		_altar.append(ImageTexture.create_from_image(base))
		_rune.append(ImageTexture.create_from_image(glyph))
	_orb = ImageTexture.create_from_image(ChestArt.rows_image(ORB_ROWS, ORB_PAL))
	_glow = ImageTexture.create_from_image(_glow_image(32))
	for k in TRAP_ROWS.size():
		var rows: Array = TRAP_ROWS[k]
		var pal: Dictionary = TRAP_PAL[k]
		_trap.append(ImageTexture.create_from_image(ChestArt.rows_image(rows, pal)))
		var lit := {}
		for ch in (TRAP_GLOW[k] as String):
			lit[ch] = Color.WHITE
		_trap_glyph.append(ImageTexture.create_from_image(ChestArt.rows_image(rows, lit)))
	_spring = ImageTexture.create_from_image(_spring_image())


## Brilho redondo: alfa em 4 degraus com pontilhado nas bordas dos degraus (pixel art, sem gradiente liso).
static func _glow_image(n: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var dither := [0.0, 0.5, 0.75, 0.25]
	for y in n:
		for x in n:
			var r := Vector2(float(x) + 0.5 - n * 0.5, float(y) + 0.5 - n * 0.5).length() / (n * 0.5)
			var v := pow(maxf(1.0 - r, 0.0), 1.4)
			var lv := floorf(v * 4.0 + float(dither[(x + y * 2) % 4]) * 0.9) / 4.0
			img.set_pixel(x, y, Color(1, 1, 1, clampf(lv, 0.0, 1.0)))
	return img


## Bacia da fonte: anel de pedras em elipse (STONES pedras com juntas escuras), topo claro e frente escura, musgo
## salpicado; o fundo (onde a água fica) é pedra molhada escura.
static func _spring_image() -> Image:
	var img := Image.create(SPRING_W, SPRING_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var c := Vector2(SPRING_W * 0.5, SPRING_H * 0.5)
	var outer := Vector2(SPRING_W * 0.5, SPRING_H * 0.5)
	var stone := [Color("9a9584"), Color("8a8576"), Color("a7a290")]
	for y in SPRING_H:
		for x in SPRING_W:
			var p := Vector2(float(x) + 0.5, float(y) + 0.5) - c
			var e := (p / outer).length()
			if e > 1.0:
				continue
			var ei := (p / SPRING_INNER).length()
			var h := ((x * 73856093) ^ (y * 19349663)) & 1023
			if ei <= 1.0:
				img.set_pixel(x, y, Color("1f2a2e") if p.y > 0.0 else Color("17201f"))
				continue
			var ang := atan2(p.y / outer.y, p.x / outer.x)
			var s := (ang + PI) / TAU * float(STONES)
			var frac := s - floorf(s)
			var col: Color = stone[int(floorf(s)) % 3]
			if p.y < -1.0:
				col = col.lightened(0.12)
			elif p.y > 1.5:
				col = col.darkened(0.18)
			if frac < 0.1 or e > 0.93:
				col = Color("2a2830")
			elif ei < 1.18:
				col = col.darkened(0.35) if p.y < 0.0 else col.darkened(0.12)
			elif h % 11 == 0:
				col = Color("4f7a3a")
			img.set_pixel(x, y, col)
	return img
