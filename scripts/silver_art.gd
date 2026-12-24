class_name SilverArt
extends RefCounted

## Desenho do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15): onde ficam as peças de cada trecho, as bases sólidas delas e o
## que o piso (shaders/terrain_silver.gdshaderinc) precisa saber de cada tile: o trecho, se a parede é rocha ou vazio, e a claridade.
## As peças saem de uma malha torta com seed fixa (MIX por trecho), mais os marcos postos à mão (PLACED). Nenhuma delas tem cor de
## perigo: o que cai avisa com sombra no chão (SilverMarks).

const ART := preload("res://assets/maps/silver.png")
const HOUSE := preload("res://assets/maps/silver_house.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_silver.py), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { PINE, TWIN, SNAG, LOG, BOULDER, STONE, SIGN, CAIRN, ORE, STALAG, SPIKE, COLUMN, TENT, PACK, FLAG, SPIRE, SPIRE_W, SHELF, BENT,
	BOULDER_S, STONE_C, SPIRE_T, STONE_T, FIRE, FIRE_2, FIRE_3, DRIFT, TWIGS, PEBBLES, CHIPS, FROST, TRACKS, BALD, PAWS }
const LOW := Piece.DRIFT
## Meia largura sólida de cada peça alta, em px de mundo, na ordem do enum.
const HALF: Array[float] = [22, 72, 20, 62, 72, 36, 18, 32, 40, 58, 52, 38, 72, 52, 18, 46, 46, 50, 22, 72, 46, 46, 62, 46, 46, 46]
const BASE_Y := -6.0
const BASE_R := 17.0
## O que cresce em cada trecho: peças altas e de chão, repetidas conforme o peso.
const MIX: Array[Array] = [
	[Piece.PINE, Piece.TWIN, Piece.PINE, Piece.SNAG, Piece.PINE, Piece.LOG, Piece.TWIN, Piece.BOULDER, Piece.PINE, Piece.STONE],
	[Piece.ORE, Piece.STALAG, Piece.SPIKE, Piece.COLUMN, Piece.STONE_C, Piece.ORE, Piece.SPIKE, Piece.STALAG],
	[Piece.SPIRE, Piece.BOULDER_S, Piece.BENT, Piece.SHELF, Piece.SPIRE_W, Piece.BENT, Piece.BOULDER_S, Piece.CAIRN],
	[]]
const MIX_LOW: Array[Array] = [
	[Piece.DRIFT, Piece.TWIGS, Piece.PAWS, Piece.DRIFT, Piece.TWIGS], [Piece.CHIPS, Piece.FROST, Piece.CHIPS, Piece.FROST],
	[Piece.BALD, Piece.PEBBLES, Piece.BALD, Piece.PEBBLES], []]
const GRID: Array[Vector2] = [Vector2(300, 268), Vector2(360, 312), Vector2(360, 312)] ## a mata é mais fechada
const GRID_LOW := Vector2(300, 260)
const PLACED: Array[Vector3i] = [
	# Pé da montanha: a placa e quem passou antes.
	Vector3i(150, 60, Piece.SIGN), Vector3i(-190, 150, Piece.LOG), Vector3i(40, 170, Piece.PAWS), Vector3i(-140, -40, Piece.TWIGS),
	Vector3i(-190, -720, Piece.SIGN), Vector3i(200, -740, Piece.PACK),
	# Boca da gruta e da encosta.
	Vector3i(-190, -1740, Piece.CAIRN), Vector3i(210, -1700, Piece.STONE_C), Vector3i(-200, -3080, Piece.COLUMN), Vector3i(200, -3080, Piece.COLUMN),
	Vector3i(210, -4060, Piece.CAIRN), Vector3i(-210, -4060, Piece.FLAG), Vector3i(-190, -5700, Piece.CAIRN), Vector3i(200, -5690, Piece.FLAG),
	# Cume: quase nada. Duas agulhas de cada lado e as pegadas dele até a beira norte.
	Vector3i(-560, -6760, Piece.SPIRE_T), Vector3i(590, -6900, Piece.SPIRE_T), Vector3i(-600, -7300, Piece.STONE_T), Vector3i(610, -7400, Piece.STONE_T),
	Vector3i(-250, -6640, Piece.CAIRN), Vector3i(0, -6600, Piece.TRACKS), Vector3i(0, -6680, Piece.TRACKS), Vector3i(0, -6760, Piece.TRACKS),
	Vector3i(0, -6840, Piece.TRACKS), Vector3i(0, -6920, Piece.TRACKS), Vector3i(0, -7000, Piece.TRACKS), Vector3i(0, -7080, Piece.TRACKS),
	Vector3i(0, -7160, Piece.TRACKS), Vector3i(0, -7240, Piece.TRACKS), Vector3i(0, -7320, Piece.TRACKS), Vector3i(0, -7400, Piece.TRACKS)]
## Acampamento, a partir do centro dele: a fogueira no meio do sul, a barraca e as coisas de quem subiu.
const CAMP: Array[Vector3i] = [Vector3i(-206, -90, Piece.TENT), Vector3i(212, -96, Piece.PACK), Vector3i(-228, 60, Piece.FLAG), Vector3i(150, 96, Piece.FIRE), Vector3i(-130, 118, Piece.LOG)]
const FIRE_R := 420.0

static var _by_tile: Dictionary = {}
static var _all: Array[Vector3i] = []
static var _bases: Array[Vector3] = []
static var _pines := PackedVector2Array()


static func all() -> Array[Vector3i]:
	if not _all.is_empty():
		return _all
	_all.append_array(PLACED)
	for c in SilverLayout.CAMPS:
		var m := SilverLayout.camp_px(c)
		for p in CAMP:
			_all.append(Vector3i(int(m.x) + p.x, int(m.y) + p.y, p.z))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1515
	for s in 3:
		_scatter(rng, s, GRID[s], MIX[s], 74.0)
	for s in 3:
		_scatter(rng, s, GRID_LOW, MIX_LOW[s], 40.0)
	for p in _all:
		if p.z in [Piece.PINE, Piece.TWIN]:
			_pines.append(Vector2(p.x, p.y))
	return _all


## Uma peça por casa da malha, torta, longe das bocas, da largada e das vizinhas.
static func _scatter(rng: RandomNumberGenerator, s: int, grid: Vector2, mix: Array, room: float) -> void:
	var b := SilverLayout.STAGES[s]
	var from := Vector2(b.position) * 32.0
	var n := Vector2i((Vector2(b.size) * 32.0 / grid).floor())
	for y in n.y:
		for x in n.x:
			var at := from + (Vector2(x + (0.5 if y % 2 == 1 else 0.0), y) + Vector2(rng.randf_range(0.2, 0.75), rng.randf_range(0.25, 0.75))) * grid
			var piece: int = mix[(x + y * 3 + rng.randi() % 2) % mix.size()]
			var half := HALF[piece] if piece < LOW else 30.0
			if absf(at.x) < 230.0 and (at.y < from.y + 420.0 or at.y > float(b.end.y) * 32.0 - 420.0 or absf(at.y) < 170.0):
				continue
			var free := true
			for k in 8:
				var d := Vector2.from_angle(TAU * k / 8.0) * (half + 64.0)
				free = free and SilverLayout.inside(at + d)
			for q in _all:
				var gap := half + (HALF[q.z] if q.z < LOW else 40.0) + room
				free = free and Vector2(q.x, q.y).distance_squared_to(at) > gap * gap
			if free:
				_all.append(Vector3i(int(at.x) & ~1, int(at.y) & ~1, piece))


static func pines() -> PackedVector2Array:
	all()
	return _pines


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
		for p in all():
			var t := Vector2i(p.x >> 5, p.y >> 5)
			if not _by_tile.has(t):
				_by_tile[t] = []
			(_by_tile[t] as Array).append(p)
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex: trecho (coluna de silver_house.png) + 8 se a parede é o vazio sobre as nuvens.
static func zone(tx: int, ty: int) -> int:
	if SilverLayout.in_band(ty):
		var wall := SilverLayout.tile(tx, ty) == SilverLayout.Gen.WALL
		var c := 0
		while c < 2 and ty < SilverLayout.top(c) - SilverLayout.BAND:
			c += 1
		if wall and absi(tx) > 20 and c == 2:
			return SilverLayout.SLOPE + 8
		return SilverLayout.CAMP if not wall or ty < SilverLayout.top(c) - 3 else c
	var s := SilverLayout.FOREST if ty >= SilverLayout.top(0) else SilverLayout.CAVE if ty >= SilverLayout.top(1) else SilverLayout.SLOPE if ty >= SilverLayout.top(2) else SilverLayout.SUMMIT
	if s >= SilverLayout.SLOPE and SilverLayout.tile(tx, ty) == SilverLayout.Gen.WALL:
		var b := SilverLayout.STAGES[s]
		# A encosta tem rocha só ao norte e na boca do sul; o cume é vazio em volta.
		if s == SilverLayout.SUMMIT or (ty > b.position.y + 7 and (absi(tx) > 9 or ty < b.end.y - 8)):
			return s + 8
	return s


## Canal A de map_tex: claridade das fogueiras; no cume, o sol vem do nordeste.
static func light(tx: int, ty: int) -> int:
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	for c in SilverLayout.CAMPS:
		var d := (SilverLayout.camp_px(c) + Vector2(150, 96)).distance_to(at)
		if d < FIRE_R:
			return int((1.0 - d / FIRE_R) * 255.0)
	return 0


## Tile sem lugar para baú ou altar sorteado: passagem, acampamento, cume, borda ou perto de peça.
static func taken(tx: int, ty: int) -> bool:
	if ty < SilverLayout.top(2) + 6 or SilverLayout.in_band(ty) or SilverLayout.near_gate(tx, ty):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for k in 8:
		if not SilverLayout.inside(at + Vector2.from_angle(TAU * k / 8.0) * 76.0):
			return true
	for p in all():
		var room := 70.0 if p.z >= LOW else HALF[p.z] + 56.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
