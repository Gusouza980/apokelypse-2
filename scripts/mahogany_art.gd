class_name MahoganyArt
extends RefCounted

## Desenho da casa do Pryce (plano docs/plans/2026-12-24-johto.md, J11): onde ficam as peças, as bases sólidas delas e o que o piso
## (shaders/terrain_mahogany.gdshaderinc) precisa saber de cada tile: a sala e o fogareiro mais perto.

const ART := preload("res://assets/maps/mahogany.png")
const HOUSE := preload("res://assets/maps/mahogany_house.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_mahogany.py, PIECES), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { HEARTH, LOOT_CHEST, LOOT_FRUIT, LOOT_GEMS, GENERATOR, GENERATOR_BURST, CRATES, CANDY, SHELF, COUNTER, NOREN, WASH, BASKETS, LANTERN, PINE,
	DUMMY, TARGET, SNOWNINJA, KOTATSU, SCROLL, SCREEN, PIPES, HATCH, SHURIKENS, SNOWPILE, WRAPPERS, GETA, CUSHIONS, BUCKET }
const LOW := Piece.HATCH
## Meia largura sólida (px de mundo) de cada peça alta.
const HALF: Array[float] = [48, 46, 46, 46, 78, 78, 66, 58, 74, 80, 0, 74, 64, 30, 22, 16, 32, 38, 78, 74, 84, 70]
const BASE_R := 18.0
const BASE_Y := -6.0
const NOREN_POST := 72.0 ## os dois postes do portal; por baixo da cortina se passa
## Pé (px de mundo) e peça. Fogareiros, blocos de gelo e geradores vêm de MahoganyLayout.
const PLACED: Array[Vector3i] = [
	# loja falsa
	Vector3i(-1310, -958, Piece.SHELF), Vector3i(-1140, -958, Piece.SHELF), Vector3i(-740, -958, Piece.CANDY), Vector3i(-1260, -560, Piece.CANDY), Vector3i(-730, -640, Piece.COUNTER),
	Vector3i(-930, -900, Piece.HATCH), Vector3i(-1120, -740, Piece.WRAPPERS), Vector3i(-820, -780, Piece.WRAPPERS), Vector3i(-900, -500, Piece.WRAPPERS),
	# câmara fria
	Vector3i(-420, -930, Piece.CRATES), Vector3i(420, -958, Piece.PIPES), Vector3i(-420, -700, Piece.PIPES), Vector3i(400, -640, Piece.CRATES), Vector3i(-190, -780, Piece.SNOWPILE), Vector3i(230, -740, Piece.SNOWPILE),
	Vector3i(-60, -470, Piece.SHURIKENS),
	# casa de banho
	Vector3i(700, -958, Piece.WASH), Vector3i(880, -958, Piece.WASH), Vector3i(1080, -958, Piece.BASKETS), Vector3i(944, -380, Piece.NOREN), Vector3i(1310, -560, Piece.BASKETS), Vector3i(690, -640, Piece.SCREEN),
	Vector3i(1130, -740, Piece.BUCKET), Vector3i(820, -770, Piece.BUCKET), Vector3i(1090, -510, Piece.BUCKET),
	# jardim ninja
	Vector3i(-1300, 640, Piece.PINE), Vector3i(-700, 600, Piece.TARGET), Vector3i(-840, 940, Piece.DUMMY), Vector3i(-700, 850, Piece.DUMMY), Vector3i(-1110, 950, Piece.SNOWNINJA), Vector3i(-1140, 600, Piece.LANTERN),
	Vector3i(-820, 740, Piece.SHURIKENS), Vector3i(-1180, 790, Piece.SNOWPILE), Vector3i(-930, 560, Piece.GETA),
	# salão do mestre
	Vector3i(700, 1000, Piece.SCREEN), Vector3i(1040, 940, Piece.KOTATSU), Vector3i(1300, 610, Piece.SCROLL), Vector3i(700, 600, Piece.SCREEN), Vector3i(860, 940, Piece.CUSHIONS), Vector3i(1210, 850, Piece.CUSHIONS),
	# corredores
	Vector3i(-1330, -250, Piece.CRATES), Vector3i(-1330, 300, Piece.LANTERN), Vector3i(1330, -240, Piece.SCROLL), Vector3i(1330, 300, Piece.CANDY), Vector3i(-740, 130, Piece.GETA), Vector3i(790, -160, Piece.WRAPPERS),
	Vector3i(-380, 960, Piece.LANTERN), Vector3i(390, 960, Piece.LANTERN), Vector3i(-280, 610, Piece.GETA), Vector3i(250, 570, Piece.SNOWPILE), Vector3i(-750, -190, Piece.SHURIKENS),
	# pátio
	Vector3i(-470, -270, Piece.PINE), Vector3i(470, 290, Piece.PINE), Vector3i(470, -300, Piece.LANTERN), Vector3i(-480, 330, Piece.SNOWNINJA), Vector3i(60, 300, Piece.SNOWPILE), Vector3i(-250, -120, Piece.SNOWPILE), Vector3i(330, 60, Piece.SHURIKENS)]
const YARD := Rect2i(-18, -11, 36, 22)
const COLD := Rect2i(-16, -32, 32, 18)
## Pisos na ordem da folha: 2 loja, 3 câmara fria, 4 banho, 5 jardim, 6 tatame. Fora deles, 0 corredor e 1 pátio.
const FLOORS: Array[Rect2i] = [Rect2i(-44, -32, 28, 21), COLD, Rect2i(16, -32, 28, 21), Rect2i(-44, 12, 28, 20), Rect2i(16, 12, 28, 20)]

static var _by_tile: Dictionary = {}
static var _bases: Array[Vector3] = []


static func _put(p: Vector3i) -> void:
	var t := Vector2i(p.x >> 5, p.y >> 5)
	if not _by_tile.has(t):
		_by_tile[t] = []
	(_by_tile[t] as Array).append(p)


static func _sort() -> void:
	for p in PLACED:
		_put(p)
	for i in MahoganyLayout.HEARTHS.size():
		var at := MahoganyLayout.hearth_px(i)
		_put(Vector3i(int(at.x), int(at.y), Piece.HEARTH))


## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
static func bases() -> Array[Vector3]:
	if _bases.is_empty():
		for piece in HALF.size():
			if piece == Piece.NOREN:
				_bases.append(Vector3(piece, -NOREN_POST, 12))
				_bases.append(Vector3(piece, NOREN_POST, 12))
				continue
			var r := minf(13.0 if piece == Piece.SCREEN else BASE_R, HALF[piece])
			var reach := HALF[piece] - r
			var n := int(ceilf(reach * 2.0 / 27.0)) + 1
			for k in n:
				_bases.append(Vector3(piece, lerpf(-reach, reach, float(k) / float(n - 1)) if n > 1 else 0.0, r))
	return _bases


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	var t := Vector2i(tx, ty)
	for p: Vector3i in _by_tile.get(t, []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))
	for i in MahoganyLayout.LOOT.size():
		var l := MahoganyLayout.LOOT[i]
		if l.x == tx and l.y == ty and (MahoganyLayout.opened >> i) & 1 == 0:
			var at := MahoganyLayout.loot_px(i)
			spots.append(Vector3(at.x, at.y, first + (Piece.LOOT_CHEST + l.z) / 256.0))
	for g in MahoganyLayout.GENERATORS:
		if g == t:
			var at := MahoganyLayout.px(g)
			spots.append(Vector3(at.x, at.y, first + (Piece.GENERATOR_BURST if MahoganyLayout.burst else Piece.GENERATOR) / 256.0))


## Canal B de map_tex: a sala. Na parede, a sala cuja face ela mostra (a de baixo).
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(clampi(tx, MahoganyLayout.HALL.position.x, MahoganyLayout.HALL.end.x - 1), clampi(ty, MahoganyLayout.HALL.position.y, MahoganyLayout.HALL.end.y - 1))
	if YARD.has_point(t):
		return 1
	for i in FLOORS.size():
		if FLOORS[i].has_point(t):
			return i + 2
	return 0


## Canal A de map_tex: o fogareiro cuja poça chega neste tile, + 1.
static func hearth(tx: int, ty: int) -> int:
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	for i in MahoganyLayout.HEARTHS.size():
		if at.distance_squared_to(MahoganyLayout.hearth_px(i)) < 150.0 * 150.0:
			return i + 1
	return 0


## Tile sem lugar para baú ou altar sorteado: perto de peça ou de fogareiro, ou fora da casa.
static func taken(tx: int, ty: int) -> bool:
	if not MahoganyLayout.HALL.grow(-2).has_point(Vector2i(tx, ty)):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for i in MahoganyLayout.HEARTHS.size():
		if at.distance_squared_to(MahoganyLayout.hearth_px(i)) < 150.0 * 150.0:
			return true
	for i in MahoganyLayout.LOOT.size():
		if at.distance_squared_to(MahoganyLayout.loot_px(i)) < 130.0 * 130.0:
			return true
	for g in MahoganyLayout.GENERATORS:
		if at.distance_squared_to(MahoganyLayout.px(g)) < 150.0 * 150.0:
			return true
	for p in PLACED:
		var room := 80.0 if p.z >= LOW else HALF[p.z] + 60.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
