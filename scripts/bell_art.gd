class_name BellArt
extends RefCounted

## Desenho da Torre Sino (plano docs/plans/2026-12-24-johto.md, J13): onde ficam as peças, as bases sólidas e o que o chão
## (shaders/terrain_bell.gdshaderinc) lê de cada tile: a matéria (canal B) e a distância à peça mais perto (canal A), de que saem os
## sulcos do cascalho e o musgo em volta. Os sinos vêm de BellLayout.BELLS, com o número deles no código da peça: o balanço é do
## shader das peças (`bell_state`). Folha, bronze e laca são foscos: vivo, claro e contornado só o que se usa ou o que fere.

const ART := preload("res://assets/maps/bell.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_bell.py), na grade de 4 colunas. Cada sino tem três quadros: parado, esquerda, direita. De LOW em diante
## são de chão: sem volume, sem base.
enum Piece { GOLD, GOLD_L, GOLD_R, GLASS, GLASS_L, GLASS_R, SUZU, SUZU_L, SUZU_R, GREAT, GREAT_L, GREAT_R,
	MAPLE, MAPLE_B, GINKGO, STATUE, PILLAR, KORO, LANTERN, ALTAR, VASE, SCREEN, FINIAL, DRUM,
	DRIFT, DRIFT_B, MAT, ROPE, FEATHER, TILES, STONES, PETALS }
const LOW := Piece.DRIFT
const CODES := 64 ## o código da peça vem com 64 × (sino + 1)
const PLACED: Array[Vector3i] = [
	# Pátio dos bordos: jardim de cascalho, caminho de pedra, bordos na beira.
	Vector3i(-1000, -560, Piece.MAPLE), Vector3i(-760, -610, Piece.MAPLE_B), Vector3i(-480, -590, Piece.GINKGO), Vector3i(-190, -610, Piece.MAPLE),
	Vector3i(90, -590, Piece.MAPLE_B), Vector3i(1010, -560, Piece.MAPLE), Vector3i(-1070, -270, Piece.GINKGO), Vector3i(-1060, 30, Piece.MAPLE_B),
	Vector3i(-1050, 330, Piece.MAPLE), Vector3i(-900, 610, Piece.MAPLE_B), Vector3i(-600, 640, Piece.MAPLE), Vector3i(-290, 620, Piece.GINKGO),
	Vector3i(20, 640, Piece.MAPLE), Vector3i(620, 630, Piece.MAPLE_B), Vector3i(900, 600, Piece.MAPLE), Vector3i(1070, 330, Piece.GINKGO),
	Vector3i(1080, 60, Piece.MAPLE), Vector3i(-620, -260, Piece.MAPLE), Vector3i(-480, 380, Piece.MAPLE_B), Vector3i(560, -90, Piece.MAPLE_B),
	Vector3i(-800, -90, Piece.LANTERN), Vector3i(-330, -330, Piece.LANTERN), Vector3i(180, 160, Piece.LANTERN), Vector3i(-170, 290, Piece.LANTERN),
	Vector3i(860, 330, Piece.LANTERN), Vector3i(940, -390, Piece.LANTERN), Vector3i(-820, 430, Piece.KORO), Vector3i(130, 420, Piece.KORO),
	Vector3i(478, -690, Piece.STATUE), Vector3i(932, -690, Piece.STATUE), Vector3i(-740, -430, Piece.STONES),
	# Salão das penas: colunas, biombos, tambores.
	Vector3i(-860, -1180, Piece.PILLAR), Vector3i(-560, -1130, Piece.PILLAR), Vector3i(-240, -1080, Piece.PILLAR), Vector3i(300, -1090, Piece.PILLAR),
	Vector3i(900, -1160, Piece.PILLAR), Vector3i(860, -1500, Piece.PILLAR), Vector3i(860, -1800, Piece.PILLAR), Vector3i(330, -1410, Piece.PILLAR),
	Vector3i(100, -1500, Piece.PILLAR), Vector3i(-880, -1790, Piece.PILLAR), Vector3i(-480, -1700, Piece.PILLAR), Vector3i(430, -2020, Piece.PILLAR),
	Vector3i(60, -2050, Piece.PILLAR), Vector3i(-880, -2060, Piece.STATUE), Vector3i(-120, -2110, Piece.STATUE), Vector3i(230, -2120, Piece.VASE),
	Vector3i(610, -2110, Piece.SCREEN), Vector3i(800, -2060, Piece.DRUM), Vector3i(-900, -1330, Piece.SCREEN), Vector3i(-620, -1900, Piece.DRUM),
	Vector3i(700, -1720, Piece.KORO), Vector3i(-160, -1430, Piece.KORO), Vector3i(120, -1040, Piece.VASE), Vector3i(-400, -1040, Piece.VASE),
	Vector3i(930, -1330, Piece.VASE), Vector3i(-920, -1620, Piece.VASE), Vector3i(478, -1040, Piece.STATUE), Vector3i(936, -1030, Piece.STATUE),
	# Mirante: o alto da torre, com o altar.
	Vector3i(0, -3510, Piece.ALTAR), Vector3i(-230, -3490, Piece.STATUE), Vector3i(230, -3490, Piece.STATUE), Vector3i(-430, -3500, Piece.VASE),
	Vector3i(430, -3500, Piece.VASE), Vector3i(-800, -3310, Piece.FINIAL), Vector3i(800, -3230, Piece.FINIAL), Vector3i(-800, -2770, Piece.FINIAL),
	Vector3i(790, -2780, Piece.FINIAL), Vector3i(-560, -3240, Piece.KORO), Vector3i(400, -3180, Piece.KORO), Vector3i(-280, -3100, Piece.LANTERN),
	Vector3i(260, -3060, Piece.LANTERN), Vector3i(130, -2640, Piece.VASE), Vector3i(-120, -2620, Piece.VASE), Vector3i(-650, -3420, Piece.SCREEN),
	Vector3i(600, -3440, Piece.DRUM), Vector3i(330, -2500, Piece.FINIAL), Vector3i(-370, -2500, Piece.FINIAL)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé. As dos sinos valem para os três quadros.
const BASES: Array[Vector3] = [
	Vector3(Piece.GOLD, -44, 14), Vector3(Piece.GOLD, -18, 13), Vector3(Piece.GOLD, 14, 13), Vector3(Piece.GOLD, 44, 14),
	Vector3(Piece.GLASS, -46, 11), Vector3(Piece.GLASS, -20, 11), Vector3(Piece.GLASS, 14, 11), Vector3(Piece.GLASS, 46, 11),
	Vector3(Piece.SUZU, -12, 16), Vector3(Piece.SUZU, 12, 16),
	Vector3(Piece.GREAT, -70, 15), Vector3(Piece.GREAT, -42, 17), Vector3(Piece.GREAT, -14, 17), Vector3(Piece.GREAT, 14, 17), Vector3(Piece.GREAT, 42, 17), Vector3(Piece.GREAT, 70, 15),
	Vector3(Piece.MAPLE, 0, 17), Vector3(Piece.MAPLE_B, 0, 17), Vector3(Piece.GINKGO, 0, 17),
	Vector3(Piece.STATUE, -30, 17), Vector3(Piece.STATUE, 0, 18), Vector3(Piece.STATUE, 30, 17), Vector3(Piece.PILLAR, -12, 18), Vector3(Piece.PILLAR, 12, 18),
	Vector3(Piece.KORO, -20, 17), Vector3(Piece.KORO, 0, 18), Vector3(Piece.KORO, 20, 17), Vector3(Piece.LANTERN, 0, 20),
	Vector3(Piece.ALTAR, -60, 16), Vector3(Piece.ALTAR, -30, 18), Vector3(Piece.ALTAR, 0, 18), Vector3(Piece.ALTAR, 30, 18), Vector3(Piece.ALTAR, 60, 16),
	Vector3(Piece.VASE, -8, 18), Vector3(Piece.VASE, 8, 18), Vector3(Piece.SCREEN, -58, 14), Vector3(Piece.SCREEN, -30, 15), Vector3(Piece.SCREEN, 0, 15), Vector3(Piece.SCREEN, 30, 15), Vector3(Piece.SCREEN, 58, 14),
	Vector3(Piece.FINIAL, -20, 17), Vector3(Piece.FINIAL, 6, 18), Vector3(Piece.FINIAL, 22, 15), Vector3(Piece.DRUM, -30, 17), Vector3(Piece.DRUM, 0, 18), Vector3(Piece.DRUM, 30, 17)]
const BASE_Y := -6.0
## O que o chão lê (canal B). De WOODS em diante, parede.
enum { M_NONE, M_GRAVEL, M_PATH, M_WOOD, M_CARPET, M_TILE, M_STAIR, M_WOODS, M_BELOW, M_SKY, M_ROOF, M_FACADE, M_DOOR }
## Meio-caminhos de pedra do pátio e tapetes do salão: segmentos (tiles) e meia largura.
const PATHS: Array[Vector4] = [Vector4(0, 21, 0, 2), Vector4(0, 2, -9, 5), Vector4(-9, 5, -20, 10), Vector4(0, 2, 10, -5), Vector4(10, -5, 21, -12),
	Vector4(21, -12, 21, -22), Vector4(10, -5, 20, 6), Vector4(20, 6, 10, 12), Vector4(20, 6, 28, -2), Vector4(0, 12, 10, 12)]
const CARPETS: Array[Rect2i] = [Rect2i(19, -34, 6, 4), Rect2i(17, -53, 7, 19), Rect2i(-22, -60, 46, 7), Rect2i(-22, -68, 6, 8)]

static var _by_tile: Dictionary = {}
static var _all: Array[Vector3i] = []
static var _matter := PackedByteArray()
static var _field := PackedByteArray()


## Matéria e distância de cada tile, uma vez só (na abertura do mapa).
static func begin() -> void:
	if not _matter.is_empty():
		return
	var a := BellLayout.AREA.grow(8)
	_matter.resize(a.size.x * a.size.y)
	_field.resize(_matter.size())
	for i in _matter.size():
		var t := Vector2i(i % a.size.x, i / a.size.x) + a.position
		_matter[i] = _matter_of(t.x, t.y)
		_field[i] = _field_of(t.x, t.y) if BellLayout.raw(t.x, t.y) == 1 else 255


static func _at(tx: int, ty: int) -> int:
	var a := BellLayout.AREA.grow(8)
	return (ty - a.position.y) * a.size.x + tx - a.position.x if a.has_point(Vector2i(tx, ty)) else -1


## Peças de chão sorteadas uma vez: folhas perto dos bordos, penas, esteiras e cacos onde há lugar.
static func _sort() -> void:
	for p in PLACED:
		_keep(p)
	for ty in range(BellLayout.AREA.position.y, BellLayout.AREA.end.y):
		for tx in range(BellLayout.AREA.position.x, BellLayout.AREA.end.x):
			if BellLayout.raw(tx, ty) != 1:
				continue
			var roll := PmdHash.unit(tx, ty, 9310)
			if roll > 0.055:
				continue
			var at := Vector2i(tx * 32 + 4 + int(PmdHash.unit(tx, ty, 9311) * 24.0), ty * 32 + 14 + int(PmdHash.unit(tx, ty, 9312) * 16.0))
			var f := BellLayout.floor_at(at.y)
			var kinds: Array = [[Piece.DRIFT, Piece.PETALS, Piece.STONES, Piece.PETALS, Piece.DRIFT_B, Piece.PETALS],
				[Piece.PETALS, Piece.MAT, Piece.FEATHER, Piece.PETALS, Piece.ROPE, Piece.FEATHER], [Piece.PETALS, Piece.TILES, Piece.FEATHER, Piece.DRIFT_B, Piece.PETALS, Piece.TILES]][f]
			if _clear(Vector2(at), 92.0):
				_keep(Vector3i(at.x, at.y, kinds[int(roll / 0.0092)]))


static func _clear(at: Vector2, room: float) -> bool:
	for p in _all:
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return false
	for b in BellLayout.BELLS:
		if at.distance_squared_to(Vector2(b.x, b.y)) < 110.0 * 110.0:
			return false
	return true


static func _keep(p: Vector3i) -> void:
	_all.append(p)
	var t := Vector2i(p.x >> 5, p.y >> 5)
	if not _by_tile.has(t):
		_by_tile[t] = []
	(_by_tile[t] as Array).append(p)


static func all() -> Array[Vector3i]:
	if _all.is_empty():
		_sort()
	return _all


## Peça do sino do tipo `kind` (parado).
static func bell_piece(kind: int) -> int:
	return kind * 3


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + código / 256. O sino leva o número dele.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _all.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))
	for i in BellLayout.BELLS.size():
		var b := BellLayout.BELLS[i]
		if b.x >> 5 == tx and b.y >> 5 == ty:
			spots.append(Vector3(b.x, b.y, first + bell_piece(b.z) / 256.0))


## O sino com o pé em `at`, contado de 1; 0 se a peça não é sino (SceneryDeco.pack).
static func bell_no(at: Vector2) -> int:
	for i in BellLayout.BELLS.size():
		if BellLayout.BELLS[i].x == int(at.x) and BellLayout.BELLS[i].y == int(at.y):
			return i + 1
	return 0


## Canal B de map_tex: 16 × matéria.
static func zone(tx: int, ty: int) -> int:
	return matter(tx, ty) * 16


static func matter(tx: int, ty: int) -> int:
	var i := _at(tx, ty)
	if i < 0:
		return [M_WOODS, M_BELOW, M_SKY][BellLayout.floor_at(ty * 32.0)]
	var v := BellLayout.raw(tx, ty)
	return _matter[i] if v < 2 else _matter_of(tx, ty)


static func _matter_of(tx: int, ty: int) -> int:
	var v := BellLayout.raw(tx, ty)
	if v >= 2:
		return M_DOOR if BellLayout.open[v - 2] == 0 and BellLayout.door(v - 2).has_point(Vector2i(tx, ty)) else M_STAIR
	var t := Vector2i(tx, ty)
	if v == 0:
		for k in 2: # o telhado entre dois andares, com a fachada de portas embaixo
			var low := BellLayout.FLOORS[k]
			var top := BellLayout.FLOORS[k + 1]
			if ty < low.position.y and ty >= top.end.y and tx >= low.position.x + 1 and tx < low.end.x - 1:
				return M_FACADE if ty >= low.position.y - 2 and tx >= top.position.x and tx < top.end.x else M_ROOF
		return [M_WOODS, M_BELOW, M_SKY][BellLayout.floor_at(ty * 32.0)] if ty >= -112 else M_SKY
	match BellLayout.floor_at(ty * 32.0):
		0:
			var c := Vector2(tx + 0.5, ty + 0.5)
			for s in PATHS:
				var a := Vector2(s.x, s.y)
				if Geometry2D.get_closest_point_to_segment(c, a, Vector2(s.z, s.w)).distance_to(c) < 1.7:
					return M_PATH
			return M_GRAVEL
		1:
			for r in CARPETS:
				if r.has_point(t):
					return M_CARPET
			return M_WOOD
	return M_TILE


## Canal A de map_tex: distância (px) do centro do tile à peça sólida mais perto, até 255.
static func field(tx: int, ty: int) -> int:
	var i := _at(tx, ty)
	return _field[i] if i >= 0 else 255


static func _field_of(tx: int, ty: int) -> int:
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 22)
	var best := 255.0 * 255.0
	for p in PLACED:
		best = minf(best, at.distance_squared_to(Vector2(p.x, p.y)) * (1.0 if p.z <= Piece.GINKGO else 1.5))
	for b in BellLayout.BELLS:
		best = minf(best, at.distance_squared_to(Vector2(b.x, b.y)) * 1.2)
	return int(sqrt(best))


## Tile sem lugar para baú ou altar sorteado: na chegada, perto de peça, de sino ou de escada.
static func taken(tx: int, ty: int) -> bool:
	if BellLayout.raw(tx, ty) != 1:
		return true
	var t := Vector2i(tx, ty)
	for s in BellLayout.STAIRS:
		if s.grow(4).has_point(t):
			return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	if at.length_squared() < 230.0 * 230.0: # a chegada fica limpa
		return true
	for b in BellLayout.BELLS:
		if at.distance_squared_to(Vector2(b.x, b.y)) < 170.0 * 170.0:
			return true
	for p in all():
		var room := 60.0 if p.z >= LOW else 120.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
