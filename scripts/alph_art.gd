class_name AlphArt
extends RefCounted

## Desenho das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_alph.gdshaderinc) precisa saber de cada tile além do AlphLayout: a zona de areia e a claridade das tochas.
## As cenas: no centro, a câmara das palavras com o mural que as ensina; a noroeste, o fundo do mar do Kabuto; a nordeste, a
## escavação do Aerodactyl; a sudoeste, a câmara do Omanyte, que a areia engoliu; a sudeste, o santuário do Ho-Oh. Entre elas, as
## galerias. Só arte e base das peças.

const ART := preload("res://assets/maps/alph.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_alph.py), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base. TORCH ocupa
## três células (o fogo azul em três quadros).
enum Piece { COLUMN, STUMP, OBELISK, TORCH, TORCH_B, TORCH_C, STELE, KABUTO, AERO, OMANYTE, HOOH, IDOL, ALTAR, URNS, RUBBLE, CAMP,
	SHARDS, AMMONITE, KABUTO_LOW, WING, DUNE, TOOLS, PEBBLES, GRID, MEDAL, RIPPLE, TABLETS, DRUM }
const LOW := Piece.SHARDS
## Pé (px de mundo) e peça.
const PLACED: Array[Vector3i] = [
	# Câmara das palavras.
	Vector3i(0, -372, Piece.STELE), Vector3i(-184, -356, Piece.TORCH), Vector3i(184, -356, Piece.TORCH),
	Vector3i(-420, -236, Piece.COLUMN), Vector3i(420, -236, Piece.COLUMN), Vector3i(-420, 262, Piece.STUMP), Vector3i(420, 262, Piece.COLUMN),
	Vector3i(-540, 10, Piece.OBELISK), Vector3i(540, 10, Piece.OBELISK), Vector3i(-196, 344, Piece.TORCH), Vector3i(196, 344, Piece.TORCH),
	Vector3i(0, -46, Piece.MEDAL), Vector3i(-186, 60, Piece.AMMONITE), Vector3i(206, -52, Piece.TABLETS), Vector3i(130, 128, Piece.PEBBLES),
	Vector3i(-130, -120, Piece.RIPPLE), Vector3i(-60, 176, Piece.SHARDS), Vector3i(-350, 340, Piece.DUNE), Vector3i(330, -330, Piece.RIPPLE),
	# Galeria do norte: colunata até o ídolo.
	Vector3i(-230, -560, Piece.COLUMN), Vector3i(230, -560, Piece.COLUMN), Vector3i(-230, -770, Piece.COLUMN), Vector3i(230, -770, Piece.STUMP),
	Vector3i(-230, -980, Piece.COLUMN), Vector3i(230, -980, Piece.COLUMN), Vector3i(-390, -470, Piece.TORCH), Vector3i(390, -470, Piece.TORCH),
	Vector3i(-400, -1096, Piece.HOOH), Vector3i(400, -1096, Piece.KABUTO), Vector3i(0, -1090, Piece.IDOL), Vector3i(-116, -1064, Piece.TORCH),
	Vector3i(116, -1064, Piece.TORCH), Vector3i(10, -940, Piece.MEDAL), Vector3i(-40, -650, Piece.DRUM), Vector3i(60, -790, Piece.RIPPLE),
	Vector3i(-370, -740, Piece.SHARDS), Vector3i(360, -640, Piece.WING), Vector3i(-360, -920, Piece.DUNE), Vector3i(110, -520, Piece.PEBBLES),
	Vector3i(380, -860, Piece.TABLETS),
	# Galeria do sul: o teto cedeu.
	Vector3i(-230, 520, Piece.STUMP), Vector3i(230, 520, Piece.COLUMN), Vector3i(-250, 960, Piece.COLUMN), Vector3i(250, 960, Piece.STUMP),
	Vector3i(-60, 1090, Piece.RUBBLE), Vector3i(330, 740, Piece.RUBBLE), Vector3i(-340, 700, Piece.RUBBLE), Vector3i(-390, 470, Piece.TORCH),
	Vector3i(390, 470, Piece.TORCH), Vector3i(-396, 1110, Piece.TORCH), Vector3i(396, 1110, Piece.TORCH), Vector3i(20, 640, Piece.DUNE),
	Vector3i(-60, 820, Piece.DRUM), Vector3i(110, 900, Piece.RIPPLE), Vector3i(-130, 580, Piece.PEBBLES), Vector3i(150, 1060, Piece.SHARDS),
	Vector3i(60, 740, Piece.AMMONITE), Vector3i(-380, 860, Piece.DUNE),
	# Câmara do Kabuto (noroeste): fundo de mar.
	Vector3i(-1300, -1096, Piece.KABUTO), Vector3i(-780, -1096, Piece.KABUTO), Vector3i(-1176, -1104, Piece.TORCH), Vector3i(-904, -1104, Piece.TORCH),
	Vector3i(-1440, -1070, Piece.URNS), Vector3i(-630, -1070, Piece.URNS), Vector3i(-1430, -700, Piece.OBELISK), Vector3i(-1456, -500, Piece.TORCH),
	Vector3i(-1060, -432, Piece.STELE), Vector3i(-640, -480, Piece.TORCH), Vector3i(-1040, -790, Piece.AMMONITE), Vector3i(-1130, -700, Piece.KABUTO_LOW),
	Vector3i(-930, -870, Piece.KABUTO_LOW), Vector3i(-950, -690, Piece.PEBBLES), Vector3i(-1420, -900, Piece.RIPPLE), Vector3i(-620, -930, Piece.AMMONITE),
	Vector3i(-1150, -880, Piece.SHARDS), Vector3i(-840, -480, Piece.RIPPLE), Vector3i(-1300, -480, Piece.AMMONITE),
	# Escavação do Aerodactyl (nordeste).
	Vector3i(780, -1096, Piece.AERO), Vector3i(1300, -1096, Piece.AERO), Vector3i(904, -1104, Piece.TORCH), Vector3i(1176, -1104, Piece.TORCH),
	Vector3i(620, -1070, Piece.CAMP), Vector3i(1430, -980, Piece.RUBBLE), Vector3i(1440, -720, Piece.CAMP), Vector3i(1456, -500, Piece.TORCH),
	Vector3i(1060, -432, Piece.STELE), Vector3i(640, -480, Piece.TORCH), Vector3i(1040, -770, Piece.GRID), Vector3i(1050, -790, Piece.WING),
	Vector3i(900, -870, Piece.TOOLS), Vector3i(1160, -690, Piece.TOOLS), Vector3i(1180, -880, Piece.TABLETS), Vector3i(920, -690, Piece.WING),
	Vector3i(1420, -900, Piece.GRID), Vector3i(620, -900, Piece.DRUM), Vector3i(840, -480, Piece.TOOLS), Vector3i(1300, -480, Piece.PEBBLES),
	# Câmara do Omanyte (sudoeste): areia.
	Vector3i(-1300, 472, Piece.OMANYTE), Vector3i(-780, 472, Piece.OMANYTE), Vector3i(-1176, 464, Piece.TORCH), Vector3i(-904, 464, Piece.TORCH),
	Vector3i(-1450, 760, Piece.STUMP), Vector3i(-1420, 1100, Piece.RUBBLE), Vector3i(-1060, 1136, Piece.STELE), Vector3i(-640, 1090, Piece.STUMP),
	Vector3i(-1250, 1106, Piece.TORCH), Vector3i(-860, 1106, Piece.TORCH), Vector3i(-1040, 790, Piece.DUNE), Vector3i(-1130, 690, Piece.AMMONITE), Vector3i(-920, 870, Piece.DUNE),
	Vector3i(-920, 700, Piece.RIPPLE), Vector3i(-1160, 890, Piece.RIPPLE), Vector3i(-1420, 900, Piece.DUNE), Vector3i(-1450, 620, Piece.DUNE),
	Vector3i(-630, 640, Piece.DUNE), Vector3i(-620, 900, Piece.DRUM),
	# Santuário do Ho-Oh (sudeste).
	Vector3i(780, 472, Piece.HOOH), Vector3i(1300, 472, Piece.HOOH), Vector3i(904, 464, Piece.TORCH), Vector3i(1176, 464, Piece.TORCH),
	Vector3i(1450, 720, Piece.IDOL), Vector3i(1440, 1096, Piece.ALTAR), Vector3i(640, 1096, Piece.ALTAR), Vector3i(1060, 1136, Piece.STELE),
	Vector3i(1250, 1106, Piece.TORCH), Vector3i(860, 1106, Piece.TORCH), Vector3i(1040, 740, Piece.MEDAL), Vector3i(900, 690, Piece.SHARDS), Vector3i(1180, 880, Piece.TABLETS),
	Vector3i(930, 890, Piece.RIPPLE), Vector3i(1170, 690, Piece.PEBBLES), Vector3i(620, 640, Piece.WING), Vector3i(1420, 900, Piece.RIPPLE),
	# Corredores de oeste e leste.
	Vector3i(-1056, -300, Piece.AERO), Vector3i(-1236, -296, Piece.TORCH), Vector3i(-876, -296, Piece.TORCH), Vector3i(-1440, -40, Piece.IDOL),
	Vector3i(-1440, 250, Piece.TORCH), Vector3i(-690, 250, Piece.TORCH), Vector3i(-760, -40, Piece.STUMP), Vector3i(-1300, 200, Piece.URNS),
	Vector3i(-1040, -120, Piece.MEDAL), Vector3i(-860, -180, Piece.SHARDS), Vector3i(-1240, -130, Piece.DUNE), Vector3i(-1330, 40, Piece.RIPPLE), Vector3i(-800, 130, Piece.PEBBLES),
	Vector3i(1056, -300, Piece.OMANYTE), Vector3i(1236, -296, Piece.TORCH), Vector3i(876, -296, Piece.TORCH), Vector3i(1440, -40, Piece.OBELISK),
	Vector3i(1440, 250, Piece.TORCH), Vector3i(690, 250, Piece.TORCH), Vector3i(760, -40, Piece.COLUMN), Vector3i(1300, 200, Piece.CAMP),
	Vector3i(1040, -120, Piece.AMMONITE), Vector3i(860, -180, Piece.DRUM), Vector3i(1240, -130, Piece.TABLETS), Vector3i(1330, 60, Piece.TOOLS), Vector3i(800, 130, Piece.DUNE)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.COLUMN, -12, 20), Vector3(Piece.COLUMN, 12, 20), Vector3(Piece.STUMP, -12, 20), Vector3(Piece.STUMP, 12, 20),
	Vector3(Piece.OBELISK, -9, 20), Vector3(Piece.OBELISK, 9, 20), Vector3(Piece.TORCH, 0, 20),
	Vector3(Piece.STELE, -60, 16), Vector3(Piece.STELE, -30, 18), Vector3(Piece.STELE, 0, 18), Vector3(Piece.STELE, 30, 18), Vector3(Piece.STELE, 60, 16),
	Vector3(Piece.KABUTO, -68, 16), Vector3(Piece.KABUTO, -36, 18), Vector3(Piece.KABUTO, 0, 18), Vector3(Piece.KABUTO, 36, 18), Vector3(Piece.KABUTO, 68, 16),
	Vector3(Piece.AERO, -68, 16), Vector3(Piece.AERO, -36, 18), Vector3(Piece.AERO, 0, 18), Vector3(Piece.AERO, 36, 18), Vector3(Piece.AERO, 68, 16),
	Vector3(Piece.OMANYTE, -68, 16), Vector3(Piece.OMANYTE, -36, 18), Vector3(Piece.OMANYTE, 0, 18), Vector3(Piece.OMANYTE, 36, 18), Vector3(Piece.OMANYTE, 68, 16),
	Vector3(Piece.HOOH, -68, 16), Vector3(Piece.HOOH, -36, 18), Vector3(Piece.HOOH, 0, 18), Vector3(Piece.HOOH, 36, 18), Vector3(Piece.HOOH, 68, 16),
	Vector3(Piece.IDOL, -24, 20), Vector3(Piece.IDOL, 0, 21), Vector3(Piece.IDOL, 24, 20),
	Vector3(Piece.ALTAR, -50, 17), Vector3(Piece.ALTAR, -17, 19), Vector3(Piece.ALTAR, 17, 19), Vector3(Piece.ALTAR, 50, 17),
	Vector3(Piece.URNS, -32, 17), Vector3(Piece.URNS, 0, 16), Vector3(Piece.URNS, 28, 16),
	Vector3(Piece.RUBBLE, -48, 18), Vector3(Piece.RUBBLE, -14, 19), Vector3(Piece.RUBBLE, 20, 19), Vector3(Piece.RUBBLE, 50, 17),
	Vector3(Piece.CAMP, -52, 17), Vector3(Piece.CAMP, -26, 17), Vector3(Piece.CAMP, 6, 16), Vector3(Piece.CAMP, 26, 14), Vector3(Piece.CAMP, 58, 12)]
const BASE_Y := -6.0
const LIGHT_LIFT := 70.0 ## px do pé ao fogo
const LIGHT_R := 250.0 ## alcance da tocha no piso, em px
## Areia funda (tiles): a câmara do Omanyte, o fundo do mar, a escavação e o teto caído do sul.
const SANDS: Array[Rect2i] = [Rect2i(-48, 13, 32, 23), Rect2i(-48, -36, 9, 23), Rect2i(-9, 21, 18, 15), Rect2i(27, -29, 10, 9), Rect2i(41, -36, 7, 9), Rect2i(-48, -11, 7, 20)]

static var _by_tile: Dictionary = {}
static var _lamps := PackedVector2Array()


static func _sort() -> void:
	for p in PLACED:
		var t := Vector2i(p.x >> 5, p.y >> 5)
		if not _by_tile.has(t):
			_by_tile[t] = []
		(_by_tile[t] as Array).append(p)
		if p.z == Piece.TORCH:
			_lamps.append(Vector2(p.x, p.y))


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex: 1 na areia funda, 2 no cofre (piso dourado).
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	for v in AlphLayout.VAULTS.size():
		if AlphLayout.VAULTS[v].has_point(t) or AlphLayout.DOORS[v].has_point(t):
			return 2
	for m in SANDS:
		if m.has_point(t):
			return 1
	return 0


## Canal A de map_tex: claridade das tochas no centro do tile.
static func light(tx: int, ty: int) -> int:
	if _by_tile.is_empty():
		_sort()
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	var sum := 0.0
	for l in _lamps:
		var d := l.distance_to(at)
		if d < LIGHT_R:
			sum += 1.0 - d / LIGHT_R
	return int(minf(1.0, sum) * 255.0)


## Tile sem lugar para baú ou altar sorteado: perto de peça, de laje ou fora das câmaras.
static func taken(tx: int, ty: int) -> bool:
	if not AlphLayout.HALL.grow(-2).has_point(Vector2i(tx, ty)):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for d in AlphLayout.DIALS.size():
		for k in AlphLayout.SLABS:
			if at.distance_squared_to(AlphLayout.slab(d, k)) < 104.0 * 104.0:
				return true
	for p in PLACED:
		var room := 80.0 if p.z <= Piece.TORCH or p.z >= LOW else 124.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
