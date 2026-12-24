class_name EcruteakArt
extends RefCounted

## Desenho do teatro de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_ecruteak.gdshaderinc) precisa saber de cada tile: a sala e a vela que o ilumina.
## As salas: camarins das máscaras a noroeste, tambores a nordeste, casa de chá a oeste, bonecos a leste, lanternas a sudoeste,
## figurinos a sudeste; ao norte, o palco; ao sul, o saguão; no meio, a plateia.

const ART := preload("res://assets/maps/ecruteak.png")
const HOUSE := preload("res://assets/maps/ecruteak_house.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_ecruteak.py, NAMES), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { CANDLE, SCREEN_A, SCREEN_B, SCREEN_C, TAIKO, DRUMS, MASKS, MIRROR, KIMONO, KIMONO_B, PUPPETS, LANTERN, BIWA, TREE, WAVE, MOON, CUSHIONS, FAN, SCRIPT, ROPE, MASK, PETALS, GETA, CLOTH }
const LOW := Piece.CUSHIONS
## Meia largura sólida (px de mundo) de cada peça alta.
const HALF: Array[float] = [14, 94, 94, 94, 50, 60, 66, 48, 58, 58, 62, 38, 52, 54, 70, 54]
const BASE_R := 18.0
const BASE_Y := -6.0
## Bicos das três velas do castiçal, em px de mundo a partir do pé.
const WICKS: Array[Vector2] = [Vector2(0, -92), Vector2(-20, -76), Vector2(20, -76)]
## Pé (px de mundo) e peça. Os castiçais e os biombos vêm de EcruteakLayout.
const PLACED: Array[Vector3i] = [
	Vector3i(-1070, -986, Piece.MASKS), Vector3i(-930, -986, Piece.MIRROR), Vector3i(-790, -986, Piece.MASKS), Vector3i(-1352, -420, Piece.MIRROR), Vector3i(-440, -986, Piece.TREE),
	Vector3i(-160, -986, Piece.MOON), Vector3i(150, -986, Piece.WAVE), Vector3i(430, -986, Piece.TREE), Vector3i(-300, -986, Piece.WAVE), Vector3i(290, -986, Piece.DRUMS),
	Vector3i(720, -986, Piece.TAIKO), Vector3i(860, -986, Piece.DRUMS), Vector3i(1000, -986, Piece.TAIKO), Vector3i(1350, -420, Piece.DRUMS), Vector3i(-1346, -254, Piece.BIWA),
	Vector3i(-1220, -254, Piece.LANTERN), Vector3i(-1336, 304, Piece.DRUMS), Vector3i(1336, -254, Piece.PUPPETS), Vector3i(1190, -254, Piece.PUPPETS), Vector3i(1336, 304, Piece.PUPPETS),
	Vector3i(-1350, 446, Piece.LANTERN), Vector3i(-1240, 446, Piece.LANTERN), Vector3i(-1340, 1006, Piece.LANTERN), Vector3i(-1210, 1006, Piece.WAVE), Vector3i(-1070, 1006, Piece.LANTERN),
	Vector3i(-820, 1006, Piece.MOON), Vector3i(1340, 446, Piece.KIMONO), Vector3i(1200, 446, Piece.KIMONO_B), Vector3i(960, 1006, Piece.KIMONO), Vector3i(810, 1006, Piece.KIMONO_B),
	Vector3i(1340, 700, Piece.KIMONO_B), Vector3i(-420, 1006, Piece.MASKS), Vector3i(-270, 1006, Piece.LANTERN), Vector3i(270, 1006, Piece.LANTERN), Vector3i(420, 1006, Piece.TREE),
	Vector3i(-10, -330, Piece.CUSHIONS), Vector3i(330, 350, Piece.FAN), Vector3i(40, -690, Piece.PETALS), Vector3i(-350, -760, Piece.PETALS), Vector3i(330, -740, Piece.PETALS),
	Vector3i(-620, -560, Piece.CLOTH), Vector3i(560, -640, Piece.CLOTH), Vector3i(-1230, -620, Piece.MASK), Vector3i(600, -440, Piece.ROPE), Vector3i(870, -440, Piece.SCRIPT),
	Vector3i(-1040, 160, Piece.CUSHIONS), Vector3i(1050, 170, Piece.SCRIPT), Vector3i(1060, -90, Piece.ROPE), Vector3i(900, 250, Piece.MASK), Vector3i(-1040, 830, Piece.PETALS),
	Vector3i(-700, 460, Piece.CLOTH), Vector3i(-780, 900, Piece.ROPE), Vector3i(1000, 850, Piece.CLOTH), Vector3i(660, 430, Piece.FAN), Vector3i(1120, 620, Piece.GETA),
	Vector3i(-60, 720, Piece.GETA), Vector3i(620, 100, Piece.CUSHIONS), Vector3i(-100, -130, Piece.CUSHIONS), Vector3i(60, 200, Piece.CUSHIONS), Vector3i(640, 650, Piece.SCRIPT),
	Vector3i(-560, -250, Piece.MASK)]
## Pisos por sala, na ordem da folha: 1 palco, 2 camarins, 3 tambores, 4 casa de chá, 5 bonecos, 6 lanternas, 7 figurinos, 8 saguão.
const FLOORS: Array[Rect2i] = [Rect2i(-17, -32, 34, 10), Rect2i(-44, -32, 24, 20), Rect2i(20, -32, 24, 20), Rect2i(-44, -9, 12, 19),
	Rect2i(32, -9, 12, 19), Rect2i(-44, 13, 24, 19), Rect2i(20, 13, 24, 19), Rect2i(-8, 23, 16, 9)]

static var _by_tile: Dictionary = {}
static var _bases: Array[Vector3] = []


static func _sort() -> void:
	for p in PLACED:
		_put(p)
	for i in EcruteakLayout.CANDLES.size():
		var at := EcruteakLayout.candle_px(i)
		_put(Vector3i(int(at.x), int(at.y), Piece.CANDLE))


static func _put(p: Vector3i) -> void:
	var t := Vector2i(p.x >> 5, p.y >> 5)
	if not _by_tile.has(t):
		_by_tile[t] = []
	(_by_tile[t] as Array).append(p)


## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
static func bases() -> Array[Vector3]:
	if _bases.is_empty():
		for piece in HALF.size():
			var r := minf(BASE_R, HALF[piece])
			if piece in [Piece.SCREEN_A, Piece.SCREEN_B, Piece.SCREEN_C]:
				r = 13.0 # o biombo é fino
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
	var now: Array = EcruteakLayout.SCREENS[EcruteakLayout.plan]
	for i in now.size():
		if now[i] == t:
			var at := EcruteakLayout.screen_px(EcruteakLayout.plan, i)
			spots.append(Vector3(at.x, at.y, first + (Piece.SCREEN_A + i % 3) / 256.0))


## Canal B de map_tex: a sala (0 plateia, 1 a 8 na ordem de FLOORS). Na parede, a face: 0 a 8 a da sala, 9 coluna, 10 boca de cena.
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	for i in EcruteakLayout.WALLS.size():
		if EcruteakLayout.WALLS[i].has_point(t):
			return ([2, 3, 4, 5, 10, 10, 9, 9, 9, 9] as Array[int])[i]
	var x := clampi(tx, EcruteakLayout.HALL.position.x, EcruteakLayout.HALL.end.x - 1)
	var y := clampi(ty, EcruteakLayout.HALL.position.y, EcruteakLayout.HALL.end.y - 1)
	for i in FLOORS.size():
		if FLOORS[i].has_point(Vector2i(x, y)):
			return i + 1
	return 0


## Canal A de map_tex: a vela que ilumina o tile, + 1 (0: nenhuma alcança). No chão falso é sempre a vela dele.
static func lamp(tx: int, ty: int) -> int:
	var own := EcruteakLayout.false_candle(EcruteakLayout.plan, Vector2i(tx, ty))
	if own >= 0:
		return own + 1
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	var best := 0
	var best_k := 1.15
	for i in EcruteakLayout.CANDLES.size():
		var k := EcruteakLayout.candle_px(i).distance_to(at) / EcruteakLayout.light_r(i)
		if k < best_k:
			best_k = k
			best = i + 1
	return best


## Tile sem lugar para baú ou altar sorteado: perto de peça, de chão falso ou biombo de qualquer arrumação, ou fora do teatro.
static func taken(tx: int, ty: int) -> bool:
	var t := Vector2i(tx, ty)
	if not EcruteakLayout.HALL.grow(-2).has_point(t):
		return true
	for p in EcruteakLayout.PLANS:
		for d: Vector2i in [Vector2i.ZERO, Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
			if EcruteakLayout.false_candle(p, t + d) >= 0:
				return true
		for s: Vector2i in EcruteakLayout.SCREENS[p]:
			if absi(s.x - tx) < 6 and absi(s.y - ty) < 3:
				return true
	for c in EcruteakLayout.CANDLES + EcruteakLayout.HANDS:
		if (c - t).length_squared() < 9:
			return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for p in PLACED:
		var room := 80.0 if p.z >= LOW else HALF[p.z] + 56.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
