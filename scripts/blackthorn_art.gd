class_name BlackthornArt
extends RefCounted

## Desenho do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_blackthorn.gdshaderinc) precisa saber de cada tile: a sala e a claridade das lanternas. As salas: santuário
## (meio), assento do clã (norte), berçário dos ovos (oeste), salão das capas (leste), portão (sul) e a toca de rocha bruta nas beiras.
## Nada de fogo, brasa ou poça na decoração: vermelho aceso e azul que corre são só das bacias.

const ART := preload("res://assets/maps/blackthorn.png")
const HOUSE := preload("res://assets/maps/blackthorn_house.png")
const LIQUID := preload("res://assets/maps/blackthorn_liquid.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_blackthorn.py), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { SHRINE, STATUE_S, STATUE_N, STATUE_E, STATUE_W, NEST, PILLAR, LANTERN, CAPES, SHELF, SKULL, BANNER, TABLE, FANG, STELE, ROCKS,
	URNS, THRONE, SCALES, SHELLS, RUG, RUG_BLUE, OFFERING, BONES, CLAWS, CRACK, MAT }
const LOW := Piece.SCALES
## Meia largura sólida de cada peça alta, em px de mundo, na ordem do enum.
const HALF: Array[float] = [70, 50, 50, 50, 50, 66, 40, 18, 68, 74, 56, 26, 68, 46, 58, 66, 52, 50]
const PLACED: Array[Vector3i] = [
	Vector3i(0, 14, Piece.SHRINE),
	# Santuário: quatro colunas de serpente entre os caminhos.
	Vector3i(-178, -112, Piece.PILLAR), Vector3i(178, -112, Piece.PILLAR), Vector3i(-178, 142, Piece.PILLAR), Vector3i(178, 142, Piece.PILLAR),
	Vector3i(-60, 170, Piece.OFFERING), Vector3i(84, -150, Piece.SCALES),
	# Norte: o assento da matriarca.
	Vector3i(0, -946, Piece.THRONE), Vector3i(-152, -950, Piece.BANNER), Vector3i(152, -950, Piece.BANNER), Vector3i(-268, -936, Piece.LANTERN),
	Vector3i(268, -936, Piece.LANTERN), Vector3i(-300, -770, Piece.SKULL), Vector3i(300, -770, Piece.FANG), Vector3i(0, -640, Piece.RUG),
	Vector3i(-190, -690, Piece.CLAWS), Vector3i(210, -650, Piece.SCALES), Vector3i(-150, -790, Piece.OFFERING),
	Vector3i(-236, -560, Piece.LANTERN), Vector3i(236, -560, Piece.LANTERN), Vector3i(-560, -520, Piece.STELE), Vector3i(560, -520, Piece.STELE),
	Vector3i(-730, -930, Piece.ROCKS), Vector3i(-480, -800, Piece.BANNER), Vector3i(480, -800, Piece.BANNER),
	Vector3i(430, -640, Piece.CRACK), Vector3i(-450, -650, Piece.BONES),
	# Oeste: berçário dos ovos.
	Vector3i(-1130, -210, Piece.SHELF), Vector3i(-1130, 232, Piece.SHELF), Vector3i(-1310, -60, Piece.NEST), Vector3i(-1330, 120, Piece.URNS),
	Vector3i(-1000, -210, Piece.LANTERN), Vector3i(-990, 220, Piece.LANTERN), Vector3i(-1160, 20, Piece.SHELLS), Vector3i(-1010, -90, Piece.MAT),
	Vector3i(-1240, 60, Piece.SCALES), Vector3i(-1010, 90, Piece.SHELLS), Vector3i(-700, -210, Piece.TABLE), Vector3i(-700, 240, Piece.FANG),
	Vector3i(-600, 60, Piece.CLAWS), Vector3i(-660, -80, Piece.OFFERING),
	# Leste: salão das capas e do treino.
	Vector3i(1130, -210, Piece.CAPES), Vector3i(1130, 232, Piece.CAPES), Vector3i(1320, -60, Piece.CAPES), Vector3i(1310, 120, Piece.TABLE),
	Vector3i(1000, -210, Piece.LANTERN), Vector3i(990, 220, Piece.LANTERN), Vector3i(1120, 40, Piece.RUG_BLUE), Vector3i(1000, -90, Piece.MAT),
	Vector3i(700, -210, Piece.URNS), Vector3i(700, 240, Piece.TABLE), Vector3i(600, 60, Piece.CRACK), Vector3i(660, -80, Piece.SCALES),
	# Sul: o portão das presas.
	Vector3i(-120, 960, Piece.FANG), Vector3i(120, 960, Piece.FANG), Vector3i(-290, 900, Piece.BANNER), Vector3i(290, 900, Piece.BANNER),
	Vector3i(-236, 580, Piece.LANTERN), Vector3i(236, 580, Piece.LANTERN), Vector3i(-560, 560, Piece.SKULL), Vector3i(560, 560, Piece.STELE),
	Vector3i(300, 730, Piece.URNS), Vector3i(-300, 730, Piece.TABLE), Vector3i(150, 690, Piece.SCALES), Vector3i(-170, 680, Piece.BONES),
	Vector3i(440, 640, Piece.CLAWS), Vector3i(-440, 690, Piece.CRACK), Vector3i(0, 920, Piece.RUG_BLUE),
	Vector3i(-480, 820, Piece.LANTERN), Vector3i(480, 820, Piece.LANTERN), Vector3i(-700, 930, Piece.ROCKS), Vector3i(700, 930, Piece.ROCKS),
	# As beiras: rocha da toca.
	Vector3i(-960, -930, Piece.ROCKS), Vector3i(960, -930, Piece.ROCKS), Vector3i(-1190, -930, Piece.SKULL), Vector3i(1190, -930, Piece.FANG),
	Vector3i(730, -930, Piece.ROCKS), Vector3i(-960, 940, Piece.FANG), Vector3i(960, 940, Piece.SKULL), Vector3i(-1200, 930, Piece.ROCKS), Vector3i(1200, 930, Piece.ROCKS),
	Vector3i(-1340, -800, Piece.LANTERN), Vector3i(1340, -800, Piece.LANTERN), Vector3i(-1340, 790, Piece.LANTERN), Vector3i(1340, 790, Piece.LANTERN),
	Vector3i(-640, -640, Piece.LANTERN), Vector3i(640, -640, Piece.LANTERN), Vector3i(-640, 700, Piece.LANTERN), Vector3i(640, 700, Piece.LANTERN),
	Vector3i(-820, -880, Piece.BONES), Vector3i(1080, -880, Piece.SCALES), Vector3i(-1080, 890, Piece.BONES), Vector3i(830, 890, Piece.CLAWS),
	Vector3i(-760, -350, Piece.CRACK), Vector3i(860, -340, Piece.CLAWS), Vector3i(-860, 350, Piece.SCALES), Vector3i(780, 360, Piece.BONES)]
const BASE_Y := -6.0
const BASE_R := 17.0
const LAMP_R := 330.0 ## alcance da lanterna no piso, em px

static var _by_tile: Dictionary = {}
static var _lamps := PackedVector2Array()
static var _all: Array[Vector3i] = []
static var _bases: Array[Vector3] = []


static func facing(d: Vector2) -> int:
	return Piece.STATUE_S if d.y > 0.5 else Piece.STATUE_N if d.y < -0.5 else Piece.STATUE_E if d.x > 0.0 else Piece.STATUE_W


## Todas as peças: as de PLACED, as estátuas e os ninhos da planta.
static func all() -> Array[Vector3i]:
	if _all.is_empty():
		_all.append_array(PLACED)
		for s in BlackthornLayout.STATUES:
			var at: Vector2 = s["at"]
			_all.append(Vector3i(int(at.x), int(at.y), facing(s["dir"])))
		for n in BlackthornLayout.NESTS:
			_all.append(Vector3i(int(n.x), int(n.y), Piece.NEST))
	return _all


## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
static func bases() -> Array[Vector3]:
	if _bases.is_empty():
		for piece in HALF.size():
			var r := 26.0 if piece == Piece.SHRINE else 22.0 if piece in [Piece.STATUE_S, Piece.STATUE_N, Piece.STATUE_E, Piece.STATUE_W, Piece.NEST] else minf(BASE_R, HALF[piece])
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
		if p.z == Piece.LANTERN:
			_lamps.append(Vector2(p.x + 36, p.y))


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex. No chão, a sala (coluna do piso); na parede, a coluna da face: 7 pilastra, 8 rocha bruta.
static func zone(tx: int, ty: int) -> int:
	if BlackthornLayout.tile(tx, ty) == BlackthornLayout.Gen.WALL and absi(tx) < 44 and ty < -26:
		return 7 if (absi(2 * tx + 1) in [29, 31, 33, 35]) else _room(clampi(tx, -44, 43), -31)
	return _room(clampi(tx, -44, 43), clampi(ty, -32, 31))


static func _room(tx: int, ty: int) -> int:
	var x := absi(2 * tx + 1) # simétrico
	if x < 25 and ty < -26:
		return 4
	if absi(2 * ty + 1) < 18 and x > 56:
		return 2 if tx < 0 else 3
	if x > 77 or (absi(2 * ty + 1) > 51 and x > 24):
		return 5
	return 0


## Canal A de map_tex: claridade das lanternas e do santuário no centro do tile.
static func light(tx: int, ty: int) -> int:
	if _by_tile.is_empty():
		_sort()
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	var sum := maxf(0.0, 1.0 - at.length() / 460.0) * 0.8
	for l in _lamps:
		var d := l.distance_to(at)
		if d < LAMP_R:
			sum += 1.0 - d / LAMP_R
	return int(minf(1.0, sum) * 255.0)


## Tile sem lugar para baú ou altar sorteado: bacia, laje, linha de estátua, perto de peça ou fora do salão.
static func taken(tx: int, ty: int) -> bool:
	if not BlackthornLayout.HALL.grow(-2).has_point(Vector2i(tx, ty)):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	if BlackthornLayout.depth(at) > -46.0:
		return true
	for s in BlackthornLayout.STATUES:
		if at.distance_to((s["at"] as Vector2) + (s["plate"] as Vector2)) < 110.0:
			return true
	for p in all():
		var room := 80.0 if p.z >= LOW else HALF[p.z] + 56.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
