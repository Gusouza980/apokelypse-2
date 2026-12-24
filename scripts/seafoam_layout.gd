class_name SeafoamLayout
extends RefCounted

## Terreno das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.3), por cima do sorteio do WorldGen:
## - três canais de lugar fixo em volta da chegada, cada um com a sua correnteza e o ponto em que uma pedra o represa;
## - os lagos do sorteio viram gelo fino, que racha e abre (HOLES); um buraco já nasce aberto;
## - a galeria de baixo: uma gruta fechada longe do mapa (GALLERY), com outra corrente.
## `tile` e `ground` são funções puras do tile e do estado da run (`dams`, `holes`). Quem muda o estado (SeafoamTide) pede ao
## ClearingMap para refazer os pedaços (retile). Coordenadas em tiles.

const SITE := "seafoam_islands"
const Gen := preload("res://scripts/world_gen.gd")
## Efeito de chão do tile (nomes em MapFx.TILE_NAMES, na mesma ordem).
enum { G_NONE, G_ICE, G_THIN, G_EAST, G_SOUTH, G_DEEP, G_HOLE }

## Canal: retângulo, sentido da água, e a coordenada (no sentido dela) a partir da qual ele seca quando represado.
const CANALS: Array[Rect2i] = [Rect2i(-20, -15, 42, 4), Rect2i(22, -15, 4, 37), Rect2i(-24, -15, 4, 37)]
const FLOWS: PackedInt32Array = [G_EAST, G_SOUTH, G_SOUTH]
const DAM_AT: PackedInt32Array = [-8, -5, -5]
## Pedra de cada canal: de onde sai e onde para, em px de mundo (o trilho é reto, da margem de fora para o canal).
const ROCK_FROM: PackedVector2Array = [Vector2(-256, -608), Vector2(960, -160), Vector2(-928, -160)]
const ROCK_TO: PackedVector2Array = [Vector2(-256, -416), Vector2(768, -160), Vector2(-704, -160)]
const RAIL_PAD := 2 ## tiles de chão livre em volta do trilho

const GALLERY := Vector2i(0, 1000)
const _G_HALF := Vector2(27.0, 19.0)
const _G_REACH := 96 ## até aqui, em volta da galeria, tudo é dela
const STREAM_Y := Vector2i(-3, 2) ## linhas da corrente de baixo, relativas a GALLERY
const LANDING := Vector2i(-13, -10)
const EXIT := Vector2i(17, 10)
const PRIZE := Vector2i(-16, 10)
const _CLEAR := 9 ## raio² (tiles) de chão garantido em volta de cada ponto da galeria
const HOLE0 := Rect2i(0, -26, 2, 2) ## buraco aberto desde o começo, no lago do norte

static var dams := PackedByteArray([0, 0, 0])
static var holes: Dictionary = {}


## Começo de run.
static func begin() -> void:
	dams = PackedByteArray([0, 0, 0])
	holes.clear()
	SeafoamArt.begin()


static func dam_count() -> int:
	return dams[0] + dams[1] + dams[2]


static func in_gallery(tx: int, ty: int) -> bool:
	return absi(tx - GALLERY.x) <= _G_REACH and absi(ty - GALLERY.y) <= _G_REACH


## Canal do tile (−1: nenhum). `pad`: folga em volta.
static func canal_of(tx: int, ty: int, pad := 0) -> int:
	for i in CANALS.size():
		if CANALS[i].grow(pad).has_point(Vector2i(tx, ty)):
			return i
	return -1


static func dried(i: int, tx: int, ty: int) -> bool:
	return dams[i] == 1 and (tx if FLOWS[i] == G_EAST else ty) >= DAM_AT[i]


static func is_hole(tx: int, ty: int) -> bool:
	return HOLE0.has_point(Vector2i(tx, ty)) or holes.has(Vector2i(tx, ty))


## Tipo do tile (WorldGen.FLOOR/WALL/LIQUID); `base` é o sorteio de sempre.
static func tile(tx: int, ty: int, base: int) -> int:
	if in_gallery(tx, ty):
		return _gallery(tx - GALLERY.x, ty - GALLERY.y)
	var c := canal_of(tx, ty)
	if c >= 0:
		return Gen.FLOOR if dried(c, tx, ty) else Gen.LIQUID
	if is_hole(tx, ty):
		return Gen.LIQUID
	if base == Gen.LIQUID or canal_of(tx, ty, 1) >= 0 or _on_rail(tx, ty):
		return Gen.FLOOR
	return base


static func ground(tx: int, ty: int) -> int:
	if in_gallery(tx, ty):
		if ty - GALLERY.y >= STREAM_Y.x and ty - GALLERY.y <= STREAM_Y.y:
			return G_DEEP
		return G_ICE if _slick(tx, ty) else G_NONE
	var c := canal_of(tx, ty)
	if c >= 0:
		return G_ICE if dried(c, tx, ty) else FLOWS[c]
	if is_hole(tx, ty):
		return G_HOLE
	if thin(tx, ty):
		return G_THIN
	return G_ICE if tx * tx + ty * ty > 30 and _slick(tx, ty) else G_NONE


## Gelo fino: lago do sorteio, longe dos canais e dos trilhos.
static func thin(tx: int, ty: int) -> bool:
	return not in_gallery(tx, ty) and Gen.base_terrain(tx, ty) == Gen.LIQUID and canal_of(tx, ty, 1) < 0 and not _on_rail(tx, ty)


static func _slick(tx: int, ty: int) -> bool:
	return Gen.fbm(float(tx) / 9.0, float(ty) / 9.0, Gen.SEED + 707) > 0.56


static func _on_rail(tx: int, ty: int) -> bool:
	for i in ROCK_FROM.size():
		var a := Vector2i((ROCK_FROM[i] / 32.0).floor())
		var b := Vector2i((ROCK_TO[i] / 32.0).floor())
		var lo := Vector2i(mini(a.x, b.x), mini(a.y, b.y)) - Vector2i.ONE * (RAIL_PAD + 1)
		var hi := Vector2i(maxi(a.x, b.x), maxi(a.y, b.y)) + Vector2i.ONE * RAIL_PAD
		if tx >= lo.x and tx <= hi.x and ty >= lo.y and ty <= hi.y:
			return true
	return false


static func _gallery(dx: int, dy: int) -> int:
	var p := Vector2(dx, dy) / _G_HALF
	var edge := p.length_squared() + (Gen.fbm(float(dx) / 6.0 + 40.0, float(dy) / 6.0, Gen.SEED + 808) - 0.5) * 0.5
	if dy >= STREAM_Y.x and dy <= STREAM_Y.y:
		return Gen.LIQUID if edge < 1.15 else Gen.WALL
	if edge < 1.0:
		return Gen.FLOOR
	for spot: Vector2i in [LANDING, EXIT, PRIZE]:
		if (Vector2i(dx, dy) - spot).length_squared() <= _CLEAR:
			return Gen.FLOOR
	return Gen.WALL


## Centro (px de mundo) de um tile da galeria, relativo a GALLERY.
static func gallery_px(t: Vector2i) -> Vector2:
	return (Vector2(GALLERY + t) + Vector2(0.5, 0.5)) * 32.0
