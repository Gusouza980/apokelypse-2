class_name RageArt
extends RefCounted

## Desenho do Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10): onde ficam as peças, as bases sólidas e o que o chão
## (shaders/terrain_rage.gdshaderinc) lê de cada tile: a altura (canal B) e o cais (canal A, RageLayout.dock). As cenas: a ilha da
## chegada com as cabanas de pesca, o cemitério de barcos (noroeste), os pinheiros afogados (nordeste), a vila alagada (sudoeste) e
## o acampamento da Equipe Rocket (sudeste). Vermelho vivo só existe no que é da Equipe Rocket. A água cobre as peças até o nível
## dela (scenery_deco.gdshader, `rage_level`).

const ART := preload("res://assets/maps/rage.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_rage.py), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { ANTENNA, CABIN, RUIN, BOAT, BOAT_B, PINE, PINE_B, CRATES, CRATE, GAUGE, NETS, TENT, ROCKS, GENERATOR, LAMP, WOOD,
	DRIFT, NET, SHELLS, CABLE, REEDS, BUOY, PLANKS, PUDDLE }
const LOW := Piece.DRIFT
const PLACED: Array[Vector3i] = [
	# A ilha da chegada: a vila de pesca que sobrou de pé.
	Vector3i(-250, -110, Piece.CABIN), Vector3i(258, -118, Piece.CABIN), Vector3i(-300, 200, Piece.NETS), Vector3i(236, 214, Piece.BOAT),
	Vector3i(-262, 26, Piece.WOOD), Vector3i(118, -178, Piece.GAUGE), Vector3i(-112, 238, Piece.GAUGE), Vector3i(338, -26, Piece.GAUGE),
	Vector3i(-338, -26, Piece.LAMP), Vector3i(338, 128, Piece.LAMP), Vector3i(92, 240, Piece.LAMP), Vector3i(-86, -196, Piece.LAMP),
	Vector3i(128, 128, Piece.PUDDLE), Vector3i(-160, 60, Piece.NET), Vector3i(-210, 130, Piece.SHELLS), Vector3i(170, -20, Piece.PLANKS),
	Vector3i(-120, -50, Piece.BUOY), Vector3i(300, 40, Piece.REEDS), Vector3i(-360, 130, Piece.REEDS), Vector3i(60, -120, Piece.SHELLS),
	# Noroeste: o cemitério de barcos.
	Vector3i(-820, -430, Piece.ANTENNA), Vector3i(-980, -500, Piece.BOAT), Vector3i(-640, -520, Piece.BOAT_B), Vector3i(-600, -350, Piece.BOAT),
	Vector3i(-990, -340, Piece.BOAT_B), Vector3i(-740, -590, Piece.CRATES), Vector3i(-700, -440, Piece.CRATE), Vector3i(-1090, -620, Piece.RUIN),
	Vector3i(-900, -400, Piece.CABLE), Vector3i(-760, -320, Piece.DRIFT), Vector3i(-540, -470, Piece.NET), Vector3i(-900, -580, Piece.PLANKS),
	Vector3i(-1070, -430, Piece.DRIFT), Vector3i(-660, -400, Piece.SHELLS),
	# Nordeste: os pinheiros afogados.
	Vector3i(800, -440, Piece.ANTENNA), Vector3i(620, -540, Piece.PINE), Vector3i(690, -330, Piece.PINE_B), Vector3i(940, -560, Piece.PINE),
	Vector3i(1000, -400, Piece.PINE), Vector3i(560, -400, Piece.PINE), Vector3i(880, -310, Piece.PINE_B), Vector3i(760, -610, Piece.PINE_B),
	Vector3i(900, -470, Piece.CRATE), Vector3i(690, -470, Piece.CRATES), Vector3i(1120, -580, Piece.PINE), Vector3i(1090, -480, Piece.PINE_B),
	Vector3i(740, -400, Piece.CABLE), Vector3i(640, -430, Piece.DRIFT), Vector3i(870, -390, Piece.SHELLS), Vector3i(980, -480, Piece.DRIFT),
	# Sudoeste: a vila que o lago engoliu.
	Vector3i(-900, 400, Piece.RUIN), Vector3i(-620, 400, Piece.RUIN), Vector3i(-980, 560, Piece.CABIN), Vector3i(-600, 590, Piece.NETS),
	Vector3i(-860, 650, Piece.BOAT), Vector3i(-1080, 660, Piece.RUIN), Vector3i(-760, 370, Piece.WOOD), Vector3i(-680, 500, Piece.PLANKS),
	Vector3i(-860, 500, Piece.NET), Vector3i(-740, 620, Piece.SHELLS), Vector3i(-560, 480, Piece.BUOY), Vector3i(-930, 470, Piece.PLANKS),
	# Sudeste: o acampamento da Equipe Rocket.
	Vector3i(820, 540, Piece.ANTENNA), Vector3i(660, 430, Piece.TENT), Vector3i(980, 440, Piece.TENT), Vector3i(620, 610, Piece.CRATES),
	Vector3i(960, 640, Piece.GENERATOR), Vector3i(1010, 560, Piece.CRATES), Vector3i(700, 680, Piece.CRATE), Vector3i(820, 400, Piece.CRATES),
	Vector3i(1090, 700, Piece.TENT), Vector3i(900, 600, Piece.CABLE), Vector3i(740, 560, Piece.CABLE), Vector3i(800, 660, Piece.PLANKS),
	Vector3i(560, 520, Piece.CRATE), Vector3i(920, 500, Piece.SHELLS),
	# Margem: cabanas, redes e réguas onde os cais chegam.
	Vector3i(170, -950, Piece.CABIN), Vector3i(340, -930, Piece.GAUGE), Vector3i(-420, -980, Piece.NETS), Vector3i(640, -1000, Piece.WOOD),
	Vector3i(-390, 970, Piece.CABIN), Vector3i(-190, 950, Piece.GAUGE), Vector3i(260, 1000, Piece.NETS), Vector3i(700, 1000, Piece.BOAT),
	Vector3i(1440, 130, Piece.CABIN), Vector3i(1400, 310, Piece.GAUGE), Vector3i(1420, -260, Piece.NETS), Vector3i(1470, 420, Piece.BOAT),
	Vector3i(-1450, -330, Piece.CABIN), Vector3i(-1410, -130, Piece.GAUGE), Vector3i(-1460, 200, Piece.WOOD), Vector3i(-1430, 380, Piece.BOAT),
	Vector3i(1130, 120, Piece.ROCKS), Vector3i(-1160, 60, Piece.ROCKS)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.ANTENNA, -22, 18), Vector3(Piece.ANTENNA, 22, 18), Vector3(Piece.ANTENNA, 0, 18),
	Vector3(Piece.CABIN, -58, 20), Vector3(Piece.CABIN, -28, 22), Vector3(Piece.CABIN, 0, 22), Vector3(Piece.CABIN, 28, 22), Vector3(Piece.CABIN, 58, 20),
	Vector3(Piece.RUIN, -52, 17), Vector3(Piece.RUIN, -20, 18), Vector3(Piece.RUIN, 14, 18), Vector3(Piece.RUIN, 46, 17),
	Vector3(Piece.BOAT, -52, 16), Vector3(Piece.BOAT, -20, 20), Vector3(Piece.BOAT, 16, 20), Vector3(Piece.BOAT, 48, 16),
	Vector3(Piece.BOAT_B, -48, 16), Vector3(Piece.BOAT_B, -18, 19), Vector3(Piece.BOAT_B, 14, 19), Vector3(Piece.BOAT_B, 46, 16),
	Vector3(Piece.PINE, 0, 16), Vector3(Piece.PINE_B, 0, 16), Vector3(Piece.CRATES, -28, 19), Vector3(Piece.CRATES, 0, 19), Vector3(Piece.CRATES, 28, 19),
	Vector3(Piece.CRATE, -16, 17), Vector3(Piece.CRATE, 16, 17), Vector3(Piece.GAUGE, 0, 13), Vector3(Piece.LAMP, 0, 11),
	Vector3(Piece.NETS, -46, 11), Vector3(Piece.NETS, -18, 11), Vector3(Piece.NETS, 14, 11), Vector3(Piece.NETS, 46, 11),
	Vector3(Piece.TENT, -48, 18), Vector3(Piece.TENT, -16, 21), Vector3(Piece.TENT, 18, 21), Vector3(Piece.TENT, 48, 18),
	Vector3(Piece.ROCKS, -30, 17), Vector3(Piece.ROCKS, 2, 21), Vector3(Piece.ROCKS, 34, 15),
	Vector3(Piece.GENERATOR, -28, 18), Vector3(Piece.GENERATOR, 2, 19), Vector3(Piece.GENERATOR, 30, 18),
	Vector3(Piece.WOOD, -26, 17), Vector3(Piece.WOOD, 4, 18), Vector3(Piece.WOOD, 30, 16)]
const BASE_Y := -6.0

static var _by_tile: Dictionary = {}
static var _all: Array[Vector3i] = []


## As peças fixas e as sorteadas: pinheiros mortos na água funda, junco na linha da água e o que a maré larga na areia.
static func _sort() -> void:
	RageLayout.begin()
	for p in PLACED:
		_keep(p)
	var a := RageLayout.AREA
	for ty in range(a.position.y, a.end.y):
		for tx in range(a.position.x, a.end.x):
			if RageLayout.is_wall(tx, ty) or RageLayout.dock(tx, ty) > 0:
				continue
			var roll := PmdHash.unit(tx, ty, 9120)
			var h := RageLayout.height(tx, ty)
			var at := Vector2i(tx * 32 + 6 + int(PmdHash.unit(tx, ty, 9121) * 20.0), ty * 32 + 12 + int(PmdHash.unit(tx, ty, 9122) * 18.0))
			var what := -1
			var room := 74.0
			if h < 0.17 and roll < 0.045:
				what = Piece.PINE if roll < 0.024 else (Piece.PINE_B if roll < 0.038 else Piece.ROCKS)
				room = 120.0
			elif h > 0.56 and h < 0.76 and roll < 0.13:
				what = Piece.REEDS
			elif h > 0.27 and roll < 0.045:
				what = [Piece.DRIFT, Piece.SHELLS, Piece.SHELLS, Piece.DRIFT, Piece.PLANKS][int(roll / 0.009)]
				if h > 0.8:
					what = Piece.PUDDLE if roll < 0.010 else (Piece.REEDS if roll < 0.04 else Piece.ROCKS)
			if what >= 0 and _clear(Vector2(at), room, what < LOW):
				_keep(Vector3i(at.x, at.y, what))


static func _clear(at: Vector2, room: float, solid: bool) -> bool:
	if at.length_squared() < 190.0 * 190.0:
		return false
	for p in _all:
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return false
	if solid: # fora do caminho dos cais
		var t := RageLayout.tile_of(at)
		for d in RageLayout.DOCKS:
			if d.grow(1).has_point(t):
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


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _all.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Altura do chão no pé da peça (no cais, o pé fica sempre seco).
static func foot_height(at: Vector2) -> float:
	return 1.0 if RageLayout.on_dock(at) else RageLayout.height_at(at)


## Canal B de map_tex: a altura do tile.
static func zone(tx: int, ty: int) -> int:
	return roundi(RageLayout.height(tx, ty) * 255.0)


## Tile sem lugar para baú ou altar sorteado: só terra que nunca alaga, fora da chegada, dos cais e das peças.
static func taken(tx: int, ty: int) -> bool:
	if RageLayout.is_wall(tx, ty) or RageLayout.dock(tx, ty) > 0 or RageLayout.height(tx, ty) < RageLayout.FLOOD + 0.02:
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	if at.length_squared() < 230.0 * 230.0:
		return true
	for d in RageLayout.DOCKS:
		if d.grow(2).has_point(Vector2i(tx, ty)):
			return true
	for p in all():
		var room := 60.0 if p.z >= LOW else 124.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
