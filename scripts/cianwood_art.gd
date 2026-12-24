class_name CianwoodArt
extends RefCounted

## Desenho do dojo de Cianwood (plano docs/plans/2026-12-24-johto.md, J8): onde ficam as peças, as bases sólidas delas e o que o piso
## (shaders/terrain_cianwood.gdshaderinc) precisa saber de cada tile: a zona e o trecho de leito.
## As zonas: varanda do gongo ao norte, tatame no meio, bambuzal a oeste, terra de treino a leste e ao sul, rochedo a nordeste, areia.

const ART := preload("res://assets/maps/cianwood.png")
const HOUSE := preload("res://assets/maps/cianwood_house.png")
const BITS := preload("res://assets/maps/cianwood_bits.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_cianwood.py, PIECES), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { LEVER_W, LEVER_W_ON, LEVER_E, LEVER_E_ON, SACK, SACKS, DUMMY, DUMMIES, GONG, BAMBOO, BAMBOO_B, ROCK, ROCK_FIST, STONE, RACK, TUB, BOAT, BANNER, PINE, MAKIWARA,
	PEBBLES, BELT, LEAVES, SHELLS, BOARDS, WEIGHTS, BUCKET, PUDDLE }
const LOW := Piece.PEBBLES
## Meia largura sólida (px de mundo) de cada peça alta.
const HALF: Array[float] = [36, 36, 36, 36, 54, 82, 28, 78, 78, 44, 44, 72, 72, 22, 64, 40, 78, 22, 58, 28]
const BASE_R := 18.0
const BASE_Y := -6.0
## Pé em tiles e peça. As alavancas vêm de CianwoodLayout.
const PLACED: Array[Vector3] = [
	Vector3(0.5, -20.5, Piece.GONG), Vector3(-3.9, -21.6, Piece.STONE), Vector3(4.9, -21.6, Piece.STONE), Vector3(-7.6, -12.4, Piece.BANNER), Vector3(8.4, -12.4, Piece.BANNER),
	Vector3(-7.4, -6.4, Piece.DUMMY), Vector3(12.6, -6.4, Piece.DUMMY), Vector3(3.0, -7.0, Piece.SACKS), Vector3(-5.6, 7.4, Piece.SACK), Vector3(12.0, 7.2, Piece.SACK),
	Vector3(-40.2, -20.6, Piece.BAMBOO), Vector3(-36.4, -22.4, Piece.BAMBOO_B), Vector3(-31, -21, Piece.BAMBOO), Vector3(-26, -22.6, Piece.BAMBOO_B), Vector3(-20.6, -20.4, Piece.BAMBOO),
	Vector3(-37.4, -16.8, Piece.BAMBOO), Vector3(-41, -13, Piece.BAMBOO_B), Vector3(-36.2, -11.8, Piece.STONE), Vector3(-41, -0.6, Piece.BAMBOO), Vector3(-36.6, -1.2, Piece.BAMBOO_B),
	Vector3(-38.6, 3.4, Piece.BAMBOO), Vector3(-35.4, 7.4, Piece.STONE), Vector3(-21, -6.2, Piece.BAMBOO), Vector3(-16, -9.4, Piece.BAMBOO_B), Vector3(-24.6, -3.2, Piece.BAMBOO_B),
	Vector3(-15.8, -3.8, Piece.TUB), Vector3(-25, 9.4, Piece.RACK), Vector3(-31.4, 13, Piece.DUMMIES), Vector3(-24.4, 17, Piece.SACKS), Vector3(-38, 13.4, Piece.ROCK),
	Vector3(-20.6, 11.8, Piece.MAKIWARA), Vector3(-35.4, 19.4, Piece.BAMBOO), Vector3(-40.4, 21.6, Piece.PINE), Vector3(-29.4, 25, Piece.BOAT), Vector3(-22, 23, Piece.TUB),
	Vector3(-3, 13, Piece.RACK), Vector3(4.6, 14.6, Piece.DUMMIES), Vector3(-5.4, 17.8, Piece.MAKIWARA), Vector3(10, 18.4, Piece.SACK), Vector3(1.4, 21, Piece.ROCK_FIST),
	Vector3(12.6, 24, Piece.RACK), Vector3(-8, 24.6, Piece.PINE), Vector3(-10.4, 17.6, Piece.BANNER), Vector3(5.4, 26.8, Piece.BOAT),
	Vector3(28.4, -21.6, Piece.ROCK), Vector3(35, -18.6, Piece.ROCK_FIST), Vector3(22.6, -20.4, Piece.PINE), Vector3(37.6, -11.6, Piece.PINE), Vector3(17.2, -18, Piece.STONE),
	Vector3(29, -13.6, Piece.ROCK), Vector3(30, -4.4, Piece.SACKS), Vector3(37, -5, Piece.DUMMY), Vector3(36.4, 1.4, Piece.MAKIWARA), Vector3(30.6, 4.6, Piece.ROCK_FIST),
	Vector3(27, 9.6, Piece.RACK), Vector3(37.4, 8.6, Piece.TUB), Vector3(16.8, -4.4, Piece.STONE), Vector3(27.2, 20.6, Piece.BANNER), Vector3(32, 14.4, Piece.PINE),
	Vector3(31, 25.4, Piece.STONE), Vector3(40.4, 18.4, Piece.ROCK),
	Vector3(-39, -24, Piece.LEAVES), Vector3(-28, -19.6, Piece.LEAVES), Vector3(-39, -10.6, Piece.LEAVES), Vector3(-22, -11.6, Piece.LEAVES), Vector3(-19, -2, Piece.LEAVES),
	Vector3(-42, 4.8, Piece.LEAVES), Vector3(-34, 9.6, Piece.PEBBLES), Vector3(-8, -1.4, Piece.BELT), Vector3(6.4, 5, Piece.BUCKET), Vector3(9.4, -2.4, Piece.PUDDLE),
	Vector3(-3.4, 4.2, Piece.PUDDLE), Vector3(-3, -3.4, Piece.BOARDS), Vector3(13.6, 2, Piece.PUDDLE), Vector3(-6, -17, Piece.BUCKET), Vector3(5, -15.6, Piece.BELT),
	Vector3(-28, 16.6, Piece.BOARDS), Vector3(-37, 9.6, Piece.WEIGHTS), Vector3(-28.4, 7.4, Piece.WEIGHTS), Vector3(-20.6, 19.4, Piece.PEBBLES), Vector3(-25.4, 26.6, Piece.SHELLS),
	Vector3(-36.6, 25, Piece.SHELLS), Vector3(-1.4, 16.8, Piece.BOARDS), Vector3(8.4, 13, Piece.BUCKET), Vector3(-4, 21.4, Piece.WEIGHTS), Vector3(0.4, 26, Piece.SHELLS),
	Vector3(-11, 27.4, Piece.PEBBLES), Vector3(15.6, 27, Piece.SHELLS), Vector3(32, -23.6, Piece.PEBBLES), Vector3(25.4, -17.6, Piece.PEBBLES), Vector3(33, -14.6, Piece.BOARDS),
	Vector3(26.4, -8, Piece.WEIGHTS), Vector3(34, -1.4, Piece.BELT), Vector3(27, 5.8, Piece.PEBBLES), Vector3(34, 7, Piece.BOARDS), Vector3(39, 12.4, Piece.WEIGHTS),
	Vector3(28.4, 27, Piece.SHELLS), Vector3(38, 24.4, Piece.SHELLS), Vector3(16.6, 21, Piece.PEBBLES), Vector3(39.6, -8.6, Piece.PEBBLES), Vector3(-41.6, 18, Piece.PEBBLES)]
## Zonas, na ordem da folha de pisos; vale o primeiro retângulo que contém o tile. O resto é pátio de laje (0).
const FLOORS: Array[Rect2i] = [Rect2i(-9, -24, 19, 12), Rect2i(-10, -9, 26, 18), Rect2i(-44, 21, 88, 30), Rect2i(-44, -32, 30, 37), Rect2i(16, -32, 28, 21), Rect2i(24, -11, 20, 32), Rect2i(-12, 10, 31, 11), Rect2i(-44, 5, 26, 16)]
const FLOOR_ID: Array[int] = [2, 1, 4, 3, 6, 5, 5, 5]

static var _by_tile: Dictionary = {}
static var _bases: Array[Vector3] = []


static func _sort() -> void:
	for p in PLACED:
		var at := Vector3i(int(p.x * 32.0), int(p.y * 32.0), int(p.z))
		var t := Vector2i(at.x >> 5, at.y >> 5)
		if not _by_tile.has(t):
			_by_tile[t] = []
		(_by_tile[t] as Array).append(at)


## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
static func bases() -> Array[Vector3]:
	if _bases.is_empty():
		for piece in HALF.size():
			var r := minf(BASE_R, HALF[piece])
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
	for v in CianwoodLayout.LEVERS:
		if v.x == tx and v.y == ty:
			spots.append(Vector3(tx * 32 + 16, ty * 32 + 24, first + (Piece.LEVER_W + v.z * 2 + CianwoodLayout.pulled[v.z]) / 256.0))


## Canal B de map_tex: a zona do chão (0 a 6, na ordem da folha) ou 7 na ponte. Na parede: 0 costão, 1 represa.
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if CianwoodLayout.WALLS[0].has_point(t):
		return 1
	if CianwoodLayout.tile(tx, ty) == CianwoodLayout.Gen.WALL:
		return 0
	if CianwoodLayout.bridge(t):
		return 7
	for i in FLOORS.size():
		if FLOORS[i].has_point(t):
			return FLOOR_ID[i]
	return 0


## Tile sem lugar para baú ou altar sorteado: leito, perto de peça ou alavanca, ou fora do dojo.
static func taken(tx: int, ty: int) -> bool:
	var t := Vector2i(tx, ty)
	if not CianwoodLayout.HALL.grow(-2).has_point(t) or not CianwoodLayout.inside(Vector2(t) * 32.0 + Vector2(16, 16)):
		return true
	for r in CianwoodLayout.rects:
		if r.grow(2).has_point(t):
			return true
	for v in CianwoodLayout.LEVERS:
		if (Vector2i(v.x, v.y) - t).length_squared() < 9:
			return true
	for l in CianwoodLayout.LANDING:
		if (l - t).length_squared() < 9:
			return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for p in PLACED:
		var room := 72.0 if p.z >= LOW else HALF[int(p.z)] + 52.0
		if at.distance_squared_to(Vector2(p.x, p.y) * 32.0) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
