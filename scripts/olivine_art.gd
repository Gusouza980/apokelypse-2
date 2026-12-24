class_name OlivineArt
extends RefCounted

## Desenho do Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_olivine.gdshaderinc) precisa saber de cada tile: a sala e a claridade dos lampiões. As salas: rosa dos ventos
## com a lanterna (meio), bandeiras e luneta (norte), oficina de lentes (noroeste), máquinas do giro (nordeste), quarto do faroleiro
## (ponta noroeste), sala das cartas (ponta nordeste), rouparia de bordo (oeste), ninho do Ampharos (leste), caldeira (sudeste) e o
## convés da escada (sul). A luz passa por cima dos móveis baixos: só parede e espelho a param.

const ART := preload("res://assets/maps/olivine.png")
const HOUSE := preload("res://assets/maps/olivine_house.png")
const ROSE := preload("res://assets/maps/olivine_rose.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_olivine.py), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { MIRROR, LANTERN, LENS, GEARS, CLOCK, BUOY, DESK, BUNK, STOVE, SHELF, BARREL, ANCHOR, SCOPE, BELL, NEST, FLAGS, LAMP, BENCH,
	SHIP, WHEEL, ROPE, CHART, COGS, SHELLS, PUDDLE, RUG, TOOLS, HATCH, NET, PRISM }
const LOW := Piece.ROPE
## Meia largura sólida de cada peça alta, em px de mundo, na ordem do enum.
const HALF: Array[float] = [22, 60, 58, 70, 26, 38, 70, 72, 40, 70, 60, 58, 38, 54, 76, 18, 16, 72, 52, 26]
const PLACED: Array[Vector3i] = [
	Vector3i(0, 0, Piece.LANTERN),
	# Em volta da rosa dos ventos.
	Vector3i(-224, -84, Piece.LAMP), Vector3i(224, -84, Piece.LAMP), Vector3i(-224, 96, Piece.LAMP), Vector3i(224, 96, Piece.LAMP),
	Vector3i(-224, -330, Piece.SCOPE), Vector3i(224, -330, Piece.CLOCK), Vector3i(-224, 362, Piece.WHEEL), Vector3i(224, 362, Piece.LENS),
	Vector3i(-672, -100, Piece.BARREL), Vector3i(672, -100, Piece.SHIP), Vector3i(-672, 112, Piece.FLAGS), Vector3i(672, 112, Piece.GEARS),
	Vector3i(-672, -340, Piece.BENCH), Vector3i(672, -340, Piece.DESK), Vector3i(-672, 362, Piece.BUOY), Vector3i(672, 362, Piece.STOVE),
	Vector3i(-330, 224, Piece.ROPE), Vector3i(330, -224, Piece.CHART), Vector3i(-560, -224, Piece.PRISM), Vector3i(560, 224, Piece.COGS),
	Vector3i(-790, 224, Piece.SHELLS), Vector3i(790, -224, Piece.CHART), Vector3i(-110, 330, Piece.TOOLS), Vector3i(120, -330, Piece.SHELLS),
	# Norte: bandeiras e luneta.
	Vector3i(-92, -960, Piece.FLAGS), Vector3i(88, -960, Piece.SCOPE), Vector3i(-224, -786, Piece.WHEEL), Vector3i(224, -786, Piece.BELL),
	Vector3i(-224, -556, Piece.LAMP), Vector3i(224, -556, Piece.LAMP), Vector3i(0, -790, Piece.RUG), Vector3i(-100, -650, Piece.ROPE),
	# Noroeste: oficina de lentes.
	Vector3i(-530, -960, Piece.LAMP), Vector3i(-352, -960, Piece.LAMP), Vector3i(-672, -786, Piece.LENS), Vector3i(-672, -556, Piece.BENCH),
	Vector3i(-448, -790, Piece.PRISM), Vector3i(-380, -640, Piece.TOOLS), Vector3i(-540, -700, Piece.CHART),
	# Nordeste: máquinas do giro.
	Vector3i(362, -960, Piece.LAMP), Vector3i(534, -960, Piece.CLOCK), Vector3i(672, -786, Piece.GEARS), Vector3i(672, -556, Piece.GEARS),
	Vector3i(448, -790, Piece.COGS), Vector3i(540, -650, Piece.TOOLS), Vector3i(340, -680, Piece.COGS),
	# Ponta noroeste: quarto do faroleiro.
	Vector3i(-986, -960, Piece.CLOCK), Vector3i(-806, -960, Piece.LAMP), Vector3i(-1120, -786, Piece.BUNK), Vector3i(-1290, -960, Piece.STOVE),
	Vector3i(-1290, -760, Piece.LAMP), Vector3i(-1120, -556, Piece.DESK), Vector3i(-1296, -556, Piece.BARREL), Vector3i(-896, -760, Piece.RUG),
	Vector3i(-1000, -650, Piece.SHELLS), Vector3i(-1230, -650, Piece.RUG),
	# Ponta nordeste: sala das cartas.
	Vector3i(986, -960, Piece.LAMP), Vector3i(806, -960, Piece.SCOPE), Vector3i(1120, -786, Piece.SHELF), Vector3i(1290, -960, Piece.SHIP),
	Vector3i(1290, -760, Piece.LAMP), Vector3i(1120, -556, Piece.DESK), Vector3i(1300, -556, Piece.WHEEL), Vector3i(896, -760, Piece.CHART),
	Vector3i(1000, -650, Piece.CHART), Vector3i(1240, -650, Piece.RUG),
	# Oeste: rouparia de bordo.
	Vector3i(-1120, -112, Piece.ANCHOR), Vector3i(-1330, -64, Piece.LAMP), Vector3i(-1120, 116, Piece.BUOY), Vector3i(-1330, 88, Piece.BARREL),
	Vector3i(-1230, -10, Piece.NET), Vector3i(-1010, 200, Piece.ROPE), Vector3i(-1150, -300, Piece.ROPE),
	# Leste: ninho do Ampharos.
	Vector3i(1130, -110, Piece.NEST), Vector3i(1330, -64, Piece.LAMP), Vector3i(1120, 116, Piece.BARREL), Vector3i(1330, 88, Piece.LAMP),
	Vector3i(1240, 10, Piece.RUG), Vector3i(1010, 200, Piece.SHELLS), Vector3i(1140, -300, Piece.PRISM),
	# Sudoeste: rouparia e barcos.
	Vector3i(-1310, 420, Piece.LAMP), Vector3i(-1120, 370, Piece.BARREL), Vector3i(-1120, 570, Piece.ANCHOR), Vector3i(-1310, 640, Piece.BUOY),
	Vector3i(-1290, 940, Piece.LAMP), Vector3i(-672, 570, Piece.SHELF), Vector3i(-986, 940, Piece.BUOY), Vector3i(-806, 940, Piece.LAMP),
	Vector3i(-1000, 690, Piece.NET), Vector3i(-1220, 520, Piece.NET), Vector3i(-896, 830, Piece.PUDDLE), Vector3i(-1290, 800, Piece.ROPE),
	# Sul: convés da escada.
	Vector3i(-224, 570, Piece.LAMP), Vector3i(224, 570, Piece.LAMP), Vector3i(-92, 950, Piece.BELL), Vector3i(92, 950, Piece.LAMP),
	Vector3i(0, 740, Piece.HATCH), Vector3i(-534, 940, Piece.ANCHOR), Vector3i(-362, 940, Piece.LAMP), Vector3i(362, 940, Piece.LAMP),
	Vector3i(534, 940, Piece.WHEEL), Vector3i(-448, 760, Piece.PUDDLE), Vector3i(-330, 640, Piece.SHELLS), Vector3i(448, 760, Piece.ROPE),
	Vector3i(130, 650, Piece.PUDDLE), Vector3i(-120, 850, Piece.ROPE),
	# Sudeste: caldeira e óleo.
	Vector3i(672, 570, Piece.SHELF), Vector3i(1120, 370, Piece.STOVE), Vector3i(1310, 420, Piece.LAMP), Vector3i(1120, 570, Piece.SHELF),
	Vector3i(1310, 640, Piece.STOVE), Vector3i(986, 940, Piece.BARREL), Vector3i(806, 940, Piece.LAMP), Vector3i(1290, 940, Piece.GEARS),
	Vector3i(1000, 690, Piece.TOOLS), Vector3i(1220, 520, Piece.COGS), Vector3i(896, 830, Piece.PUDDLE), Vector3i(1220, 800, Piece.TOOLS)]
const BASE_Y := -6.0
const BASE_R := 17.0
const LAMP_R := 300.0 ## alcance do lampião no piso, em px
## Salas (tiles), na ordem das colunas de olivine_house.png a partir da 1; a última que contém o tile vale. 0 é a galeria.
const ROOMS: Array[Vector4i] = [
	Vector4i(-21, -32, 14, 13), Vector4i(7, -32, 14, 13), Vector4i(-44, -32, 23, 15), Vector4i(21, -32, 23, 15), Vector4i(-44, -13, 10, 26),
	Vector4i(33, -9, 11, 18), Vector4i(21, 11, 23, 21), Vector4i(-7, -32, 14, 13), Vector4i(-44, 13, 65, 19)]
const ROOM_ID: Array[int] = [2, 3, 4, 5, 6, 7, 8, 9, 10]
const ROSE_R := 224.0

static var _by_tile: Dictionary = {}
static var _lamps := PackedVector2Array()
static var _all: Array[Vector3i] = []
static var _bases: Array[Vector3] = []


## Todas as peças: as de PLACED e os espelhos da planta.
static func all() -> Array[Vector3i]:
	if _all.is_empty():
		_all.append_array(PLACED)
		for m in OlivineLayout.MIRRORS:
			_all.append(Vector3i(int(m.x), int(m.y), Piece.MIRROR))
	return _all


## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
static func bases() -> Array[Vector3]:
	if _bases.is_empty():
		for piece in HALF.size():
			var r := 30.0 if piece == Piece.LANTERN else 20.0 if piece == Piece.MIRROR else minf(BASE_R, HALF[piece])
			var reach := HALF[piece] - r
			var n := int(ceilf(reach * 2.0 / 27.0)) + 1
			for k in n:
				_bases.append(Vector3(piece, lerpf(-reach, reach, float(k) / float(n - 1)) if n > 1 else 0.0, r))
	return _bases


static func _sort() -> void:
	for p in all():
		var t := Vector2i(p.x >> 5, p.y >> 5)
		if not _by_tile.has(t):
			_by_tile[t] = []
		(_by_tile[t] as Array).append(p)
		if p.z == Piece.LAMP:
			_lamps.append(Vector2(p.x, p.y))


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex. No chão, a sala (coluna do piso); na parede, a coluna da face: 11 janela, 12 maciço.
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	var wall := OlivineLayout.tile(tx, ty) == OlivineLayout.Gen.WALL
	if wall and ty < -32:
		return 11 if posmod(tx + 2, 14) < 4 and absi(tx) < 32 else _room(clampi(tx, -44, 43), -32)
	if wall and OlivineLayout.HALL.has_point(t):
		return 12 if posmod(tx - 5, 14) < 4 else _room(tx, ty + 3)
	return _room(clampi(tx, -44, 43), clampi(ty, -32, 31))


static func _room(tx: int, ty: int) -> int:
	var best := 0
	for i in ROOMS.size():
		var r := ROOMS[i]
		if tx >= r.x and ty >= r.y and tx < r.x + r.z and ty < r.y + r.w:
			best = ROOM_ID[i]
	return best


## Canal A de map_tex: claridade dos lampiões e da lanterna no centro do tile.
static func light(tx: int, ty: int) -> int:
	if _by_tile.is_empty():
		_sort()
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	var sum := maxf(0.0, 1.0 - at.length() / 420.0) * 0.8
	for l in _lamps:
		var d := l.distance_to(at)
		if d < LAMP_R:
			sum += 1.0 - d / LAMP_R
	return int(minf(1.0, sum) * 255.0)


## Tile sem lugar para baú ou altar sorteado: perto de peça ou de espelho, ou fora do salão.
static func taken(tx: int, ty: int) -> bool:
	if not OlivineLayout.HALL.grow(-2).has_point(Vector2i(tx, ty)):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for p in all():
		var room := 80.0 if p.z >= LOW else 150.0 if p.z == Piece.MIRROR else HALF[p.z] + 56.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
