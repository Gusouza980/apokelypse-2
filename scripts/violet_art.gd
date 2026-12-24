class_name VioletArt
extends RefCounted

## Desenho do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_violet.gdshaderinc) precisa saber de cada tile além do VioletLayout.
## A cena: o alto da torre do Falkner, de manhã. Terraços de madeira clara com beiral de telha violeta, um tema por terraço: a rosa
## dos ventos (centro), o altar da ave de ouro (norte), a chegada (sul), as pipas (oeste), os poleiros (leste), o jardim de
## glicínias (noroeste), o observatório (nordeste), os sacos de semente (sudoeste) e o telhado em obra (sudeste).

const ART := preload("res://assets/maps/violet.png")
const CELL := Vector2(96, 80) ## px de arte; pé em (48, 58)
## Peças do atlas (tools/paint_violet.gd), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { SOCK, CAGE, PERCH, DOVECOTE, NEST, STATUE, KITES, VANE, SACKS, TILES, LATTICE, PINWHEELS, BONSAI, CHIMES, CAGE_LOW, TELESCOPE,
	FEATHERS, NEST_LOW, TILES_LOW, SEEDS, COIL, CUSHION, FLOWERS, KITE_LOW, PATCH, BOWLS, WINGS, CHART }
const LOW := Piece.FEATHERS
## Pé (px de mundo) e peça. Nada sólido dentro de uma corrida de vento nem de uma passarela.
const PLACED: Array[Vector3i] = [
	# Birutas: um par em cada boca das quatro corridas do centro, uma em cada boca das corridas da volta.
	Vector3i(322, -22, Piece.SOCK), Vector3i(322, 222, Piece.SOCK), Vector3i(796, -22, Piece.SOCK), Vector3i(796, 222, Piece.SOCK),
	Vector3i(-324, 24, Piece.SOCK), Vector3i(-324, -212, Piece.SOCK), Vector3i(-798, 24, Piece.SOCK), Vector3i(-798, -212, Piece.SOCK),
	Vector3i(-28, -262, Piece.SOCK), Vector3i(216, -262, Piece.SOCK), Vector3i(-28, -624, Piece.SOCK), Vector3i(208, -624, Piece.SOCK),
	Vector3i(24, 272, Piece.SOCK), Vector3i(-216, 272, Piece.SOCK), Vector3i(24, 648, Piece.SOCK), Vector3i(-208, 648, Piece.SOCK),
	Vector3i(354, -624, Piece.SOCK), Vector3i(796, -784, Piece.SOCK), Vector3i(-356, 630, Piece.SOCK), Vector3i(-798, 790, Piece.SOCK),
	Vector3i(812, 296, Piece.SOCK), Vector3i(990, 664, Piece.SOCK), Vector3i(-812, -296, Piece.SOCK), Vector3i(-990, -660, Piece.SOCK),
	# Centro: a rosa dos ventos fica livre; as peças moram nos quatro cantos.
	Vector3i(-234, -254, Piece.PERCH), Vector3i(282, -262, Piece.PINWHEELS), Vector3i(-282, 262, Piece.PINWHEELS), Vector3i(246, 270, Piece.PERCH),
	Vector3i(-246, 70, Piece.FEATHERS), Vector3i(250, -90, Piece.FEATHERS), Vector3i(100, 190, Piece.WINGS), Vector3i(-90, -210, Piece.CHART),
	Vector3i(-140, -230, Piece.CUSHION), Vector3i(90, 236, Piece.CUSHION),
	# Norte: a ave de ouro.
	Vector3i(-80, -876, Piece.STATUE), Vector3i(-190, -870, Piece.CHIMES), Vector3i(236, -890, Piece.CHIMES), Vector3i(-314, -650, Piece.PINWHEELS),
	Vector3i(326, -802, Piece.DOVECOTE), Vector3i(-80, -800, Piece.CUSHION), Vector3i(-190, -780, Piece.FEATHERS), Vector3i(90, -900, Piece.FLOWERS),
	Vector3i(-320, -920, Piece.BONSAI), Vector3i(270, -700, Piece.FEATHERS), Vector3i(-270, -690, Piece.BOWLS), Vector3i(310, -930, Piece.FLOWERS),
	# Sul: a chegada.
	Vector3i(110, 900, Piece.STATUE), Vector3i(-90, 938, Piece.LATTICE), Vector3i(290, 922, Piece.BONSAI), Vector3i(-280, 926, Piece.BONSAI),
	Vector3i(322, 650, Piece.CAGE), Vector3i(-328, 806, Piece.PERCH), Vector3i(110, 780, Piece.CHART), Vector3i(200, 830, Piece.FEATHERS),
	Vector3i(-110, 830, Piece.CUSHION), Vector3i(100, 690, Piece.WINGS), Vector3i(-280, 860, Piece.SEEDS), Vector3i(300, 790, Piece.COIL),
	# Oeste: as pipas.
	Vector3i(-1120, -240, Piece.KITES), Vector3i(-990, 40, Piece.KITES), Vector3i(-1132, 190, Piece.KITES), Vector3i(-860, 284, Piece.CHIMES),
	Vector3i(-1160, -40, Piece.VANE), Vector3i(-1080, -110, Piece.KITE_LOW), Vector3i(-900, 110, Piece.KITE_LOW), Vector3i(-1060, 110, Piece.COIL),
	Vector3i(-1010, 230, Piece.PATCH), Vector3i(-1000, -200, Piece.FEATHERS), Vector3i(-1144, 60, Piece.WINGS), Vector3i(-1060, 296, Piece.FLOWERS),
	# Leste: os poleiros.
	Vector3i(1110, -230, Piece.CAGE), Vector3i(1158, -60, Piece.PERCH), Vector3i(1000, -60, Piece.PERCH), Vector3i(1120, 90, Piece.CAGE_LOW),
	Vector3i(870, -256, Piece.DOVECOTE), Vector3i(1040, 240, Piece.PERCH), Vector3i(1154, 240, Piece.CAGE), Vector3i(1080, -140, Piece.SEEDS),
	Vector3i(960, -190, Piece.BOWLS), Vector3i(1020, 150, Piece.NEST_LOW), Vector3i(1156, 10, Piece.FEATHERS), Vector3i(860, 240, Piece.FEATHERS),
	# Noroeste: o jardim de glicínias.
	Vector3i(-1110, -900, Piece.LATTICE), Vector3i(-900, -912, Piece.LATTICE), Vector3i(-1160, -760, Piece.BONSAI), Vector3i(-1060, -780, Piece.FLOWERS),
	Vector3i(-1010, -850, Piece.FLOWERS), Vector3i(-1100, -700, Piece.CUSHION), Vector3i(-1160, -668, Piece.NEST_LOW), Vector3i(-860, -840, Piece.FEATHERS),
	# Nordeste: o observatório.
	Vector3i(1100, -870, Piece.TELESCOPE), Vector3i(960, -900, Piece.VANE), Vector3i(1144, -720, Piece.STATUE), Vector3i(980, -790, Piece.CHART),
	Vector3i(1090, -760, Piece.CUSHION), Vector3i(1000, -690, Piece.COIL), Vector3i(860, -880, Piece.FLOWERS), Vector3i(1156, -920, Piece.FEATHERS),
	# Sudoeste: as sementes.
	Vector3i(-1130, 720, Piece.SACKS), Vector3i(-990, 900, Piece.SACKS), Vector3i(-1160, 860, Piece.DOVECOTE), Vector3i(-860, 910, Piece.CAGE_LOW),
	Vector3i(-1020, 750, Piece.SEEDS), Vector3i(-1080, 810, Piece.SEEDS), Vector3i(-1070, 920, Piece.BOWLS), Vector3i(-920, 830, Piece.NEST_LOW),
	# Sudeste: o telhado em obra.
	Vector3i(1130, 900, Piece.TILES), Vector3i(1010, 920, Piece.TILES), Vector3i(1150, 760, Piece.TILES), Vector3i(860, 920, Piece.SACKS),
	Vector3i(1050, 820, Piece.TILES_LOW), Vector3i(900, 840, Piece.TILES_LOW), Vector3i(1070, 720, Piece.PATCH), Vector3i(960, 880, Piece.COIL),
	# Passarelas: só peça de chão.
	Vector3i(560, -190, Piece.PATCH), Vector3i(-560, 190, Piece.FEATHERS), Vector3i(-190, -450, Piece.FEATHERS), Vector3i(190, 450, Piece.PATCH),
	Vector3i(-580, -780, Piece.PATCH), Vector3i(580, 780, Piece.TILES_LOW), Vector3i(980, -480, Piece.FEATHERS), Vector3i(-980, 480, Piece.SEEDS)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.SOCK, 0, 14), Vector3(Piece.CAGE, -18, 16), Vector3(Piece.CAGE, 0, 18), Vector3(Piece.CAGE, 18, 16), Vector3(Piece.PERCH, -8, 13), Vector3(Piece.PERCH, 8, 13),
	Vector3(Piece.DOVECOTE, -6, 14), Vector3(Piece.DOVECOTE, 6, 14), Vector3(Piece.NEST, -40, 20), Vector3(Piece.NEST, 0, 24), Vector3(Piece.NEST, 40, 20),
	Vector3(Piece.STATUE, -20, 18), Vector3(Piece.STATUE, 0, 20), Vector3(Piece.STATUE, 20, 18),
	Vector3(Piece.KITES, -62, 13), Vector3(Piece.KITES, -36, 14), Vector3(Piece.KITES, -12, 14), Vector3(Piece.KITES, 12, 14), Vector3(Piece.KITES, 36, 14), Vector3(Piece.KITES, 62, 13),
	Vector3(Piece.VANE, -9, 16), Vector3(Piece.VANE, 9, 16), Vector3(Piece.SACKS, -28, 18), Vector3(Piece.SACKS, 0, 21), Vector3(Piece.SACKS, 32, 18),
	Vector3(Piece.TILES, -28, 17), Vector3(Piece.TILES, 0, 20), Vector3(Piece.TILES, 28, 17),
	Vector3(Piece.LATTICE, -72, 13), Vector3(Piece.LATTICE, -48, 13), Vector3(Piece.LATTICE, -24, 13), Vector3(Piece.LATTICE, 0, 13), Vector3(Piece.LATTICE, 24, 13), Vector3(Piece.LATTICE, 48, 13), Vector3(Piece.LATTICE, 72, 13),
	Vector3(Piece.PINWHEELS, -34, 15), Vector3(Piece.PINWHEELS, -12, 16), Vector3(Piece.PINWHEELS, 12, 16), Vector3(Piece.PINWHEELS, 34, 15),
	Vector3(Piece.BONSAI, -14, 18), Vector3(Piece.BONSAI, 14, 18), Vector3(Piece.CHIMES, -42, 14), Vector3(Piece.CHIMES, -14, 14), Vector3(Piece.CHIMES, 14, 14), Vector3(Piece.CHIMES, 42, 14),
	Vector3(Piece.CAGE_LOW, -22, 20), Vector3(Piece.CAGE_LOW, 8, 22), Vector3(Piece.CAGE_LOW, 36, 18), Vector3(Piece.TELESCOPE, -14, 14), Vector3(Piece.TELESCOPE, 12, 15)]
const BASE_Y := -6.0
## Topo do mastro da biruta, em px acima do pé: onde o pano prende.
const SOCK_TOP := 98.0
## Piso de cada terraço, na ordem de VioletLayout.TERRACES: 1 rosa dos ventos, 2 tabuado em pé, 3 espinha de peixe, 4 tabuado deitado,
## 5 lajota vidrada.
const FLOORS: Array[int] = [1, 5, 4, 2, 3, 5, 4, 2, 3]
enum { F_WALK_H = 6, F_WALK_V = 7, F_ISLAND = 8 }

static var _by_tile: Dictionary = {}


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		for p in PLACED:
			var t := Vector2i(p.x >> 5, p.y >> 5)
			if not _by_tile.has(t):
				_by_tile[t] = []
			(_by_tile[t] as Array).append(p)
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex: 1 corrida deitada, 2 corrida em pé (no piso e no céu).
static func zone(tx: int, ty: int) -> int:
	var l := VioletLayout.lane(tx, ty)
	return 0 if l < 0 else 1 + VioletLayout.AXIS[l]


## Canal A de map_tex: o piso do tile (FLOORS, ou passarela, ou ninho); 0 no céu.
static func ground(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	for i in VioletLayout.TERRACES.size():
		if VioletLayout.TERRACES[i].has_point(t):
			return FLOORS[i]
	if VioletLayout.island_at(t) >= 0:
		return F_ISLAND
	for w in VioletLayout.WALKS:
		if w.has_point(t):
			return F_WALK_H if w.size.x > w.size.y else F_WALK_V
	return 0


## Tile sem lugar para baú ou altar sorteado: fora dos terraços, na beira, numa corrida ou perto de peça.
static func taken(tx: int, ty: int) -> bool:
	var home := false
	for t in VioletLayout.TERRACES:
		home = home or t.grow(-1).has_point(Vector2i(tx, ty))
	if not home or VioletLayout.lane(tx, ty) >= 0:
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for p in PLACED:
		var room := 72.0 if p.z >= LOW or p.z == Piece.SOCK else 110.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
