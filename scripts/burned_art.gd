class_name BurnedArt
extends RefCounted

## Desenho da Torre Queimada (plano docs/plans/2026-12-24-johto.md, J6): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_burned.gdshaderinc) precisa saber de cada tile além do BurnedLayout: a zona e o estágio do piso queimado
## (canal B) e a claridade que entra pelo teto aberto (canal A). As cenas: o miolo da chegada, a galeria das estátuas (noroeste),
## o telhado que caiu (nordeste), a escadaria (sudoeste), a sala dos biombos (sudeste) e o porão onde as bestas dormem.
## Nada aqui tem brasa acesa: só o piso prestes a ceder e o que machuca brilha. O que se usa (as vigas dos portais, do BurnedBeams)
## leva a corda clara com papéis brancos.

const ART := preload("res://assets/maps/burned.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_burned.py), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { STATUE, STATUE_B, STUMP, RAFTER, PILE, SCREEN, LANTERN, STAIR, ROOF, RAMP, BARREL, COLUMN,
	ASH, PLANKS, TILES, PUDDLE, MAT, ROPE, SOOT, NEST, MAT_B, BOOKS }
const LOW := Piece.ASH
## Pé (px de mundo) e peça. Nenhuma base chega a menos de 110 px da rota das bestas.
const PLACED: Array[Vector3i] = [
	# Miolo: a chegada, com o teto aberto.
	Vector3i(-130, -300, Piece.STATUE), Vector3i(130, -300, Piece.STATUE), Vector3i(-515, -285, Piece.ROOF), Vector3i(515, -300, Piece.PILE),
	Vector3i(-530, -60, Piece.LANTERN), Vector3i(530, -40, Piece.LANTERN), Vector3i(-515, 325, Piece.BARREL), Vector3i(515, 325, Piece.RAFTER),
	Vector3i(120, 325, Piece.PILE), Vector3i(-120, 330, Piece.STUMP), Vector3i(20, -70, Piece.PUDDLE), Vector3i(-60, 60, Piece.PLANKS),
	Vector3i(120, 110, Piece.TILES), Vector3i(-80, -180, Piece.TILES), Vector3i(260, 170, Piece.PUDDLE), Vector3i(-270, 60, Piece.ASH),
	Vector3i(470, -150, Piece.ASH), Vector3i(-440, -140, Piece.SOOT), Vector3i(240, 0, Piece.ASH), Vector3i(-300, 300, Piece.TILES),
	Vector3i(90, 230, Piece.ROPE), Vector3i(-420, 200, Piece.PUDDLE), Vector3i(70, -190, Piece.SOOT), Vector3i(430, -10, Piece.PLANKS),
	# Noroeste: a galeria das estátuas do pássaro.
	Vector3i(-1000, -880, Piece.STATUE), Vector3i(-760, -880, Piece.STATUE_B), Vector3i(-520, -880, Piece.STATUE), Vector3i(-290, -885, Piece.LANTERN),
	Vector3i(-130, -870, Piece.PILE), Vector3i(-1200, -680, Piece.STATUE_B), Vector3i(-1205, -480, Piece.LANTERN), Vector3i(-1190, -66, Piece.RAFTER),
	Vector3i(-740, -500, Piece.STUMP), Vector3i(-740, -230, Piece.STATUE), Vector3i(-730, -70, Piece.BARREL), Vector3i(-140, -500, Piece.PILE),
	Vector3i(-880, -800, Piece.MAT), Vector3i(-640, -800, Piece.MAT_B), Vector3i(-400, -690, Piece.ASH), Vector3i(-1080, -600, Piece.PUDDLE),
	Vector3i(-840, -560, Piece.TILES), Vector3i(-900, -330, Piece.SOOT), Vector3i(-200, -760, Piece.PUDDLE), Vector3i(-1120, -400, Piece.PLANKS),
	Vector3i(-660, -640, Piece.PLANKS), Vector3i(-860, -140, Piece.ASH), Vector3i(-1080, -820, Piece.SOOT), Vector3i(-280, -560, Piece.TILES),
	# Nordeste: o telhado que caiu.
	Vector3i(290, -870, Piece.ROOF), Vector3i(530, -875, Piece.RAFTER), Vector3i(780, -870, Piece.ROOF), Vector3i(980, -880, Piece.PILE),
	Vector3i(130, -870, Piece.STUMP), Vector3i(1200, -560, Piece.ROOF), Vector3i(1200, -340, Piece.PILE), Vector3i(1200, -90, Piece.ROOF),
	Vector3i(740, -500, Piece.RAFTER), Vector3i(740, -260, Piece.ROOF), Vector3i(720, -80, Piece.STUMP), Vector3i(150, -490, Piece.BARREL),
	Vector3i(400, -780, Piece.TILES), Vector3i(660, -720, Piece.TILES), Vector3i(860, -620, Piece.PUDDLE), Vector3i(1090, -480, Piece.TILES),
	Vector3i(240, -640, Piece.ASH), Vector3i(900, -400, Piece.PLANKS), Vector3i(1080, -250, Piece.PUDDLE), Vector3i(880, -200, Piece.TILES),
	Vector3i(960, -780, Piece.ASH), Vector3i(500, -640, Piece.SOOT), Vector3i(1060, -120, Piece.ASH), Vector3i(180, -760, Piece.PLANKS),
	# Sudoeste: a escadaria que não leva mais a lugar nenhum.
	Vector3i(-1040, 910, Piece.STAIR), Vector3i(-790, 915, Piece.BARREL), Vector3i(-590, 910, Piece.LANTERN), Vector3i(-138, 922, Piece.PILE),
	Vector3i(-1200, 700, Piece.RAFTER), Vector3i(-1200, 480, Piece.STUMP), Vector3i(-1195, 260, Piece.STAIR), Vector3i(-1205, 90, Piece.LANTERN),
	Vector3i(-730, 500, Piece.PILE), Vector3i(-725, 120, Piece.STUMP), Vector3i(-140, 500, Piece.STATUE_B), Vector3i(-560, 490, Piece.BARREL),
	Vector3i(-900, 800, Piece.BOOKS), Vector3i(-1070, 560, Piece.PLANKS), Vector3i(-840, 640, Piece.PUDDLE), Vector3i(-1080, 380, Piece.ASH),
	Vector3i(-880, 460, Piece.SOOT), Vector3i(-1060, 160, Piece.ROPE), Vector3i(-560, 640, Piece.TILES), Vector3i(-200, 760, Piece.PLANKS),
	Vector3i(-680, 790, Piece.ASH), Vector3i(-340, 620, Piece.PUDDLE), Vector3i(-860, 180, Piece.PLANKS), Vector3i(-1010, 780, Piece.SOOT),
	# Sudeste: a sala dos biombos.
	Vector3i(560, 910, Piece.SCREEN), Vector3i(790, 910, Piece.SCREEN), Vector3i(980, 915, Piece.LANTERN), Vector3i(130, 910, Piece.RAFTER),
	Vector3i(1195, 740, Piece.SCREEN), Vector3i(1200, 540, Piece.BARREL), Vector3i(1195, 330, Piece.SCREEN), Vector3i(1200, 110, Piece.STATUE_B),
	Vector3i(730, 500, Piece.SCREEN), Vector3i(730, 100, Piece.BARREL), Vector3i(140, 500, Piece.STUMP), Vector3i(570, 490, Piece.PILE),
	Vector3i(620, 800, Piece.MAT), Vector3i(740, 800, Piece.MAT_B), Vector3i(860, 800, Piece.MAT), Vector3i(1080, 640, Piece.MAT_B),
	Vector3i(1080, 520, Piece.MAT), Vector3i(860, 560, Piece.PUDDLE), Vector3i(1070, 260, Piece.BOOKS), Vector3i(880, 380, Piece.ASH),
	Vector3i(200, 640, Piece.TILES), Vector3i(420, 640, Piece.SOOT), Vector3i(900, 150, Piece.PLANKS), Vector3i(1060, 400, Piece.PUDDLE),
	# Porão: alicerces, o que caiu lá de cima e os três ninhos.
	Vector3i(-640, 5956, Piece.RAMP), Vector3i(640, 5956, Piece.RAMP), Vector3i(-640, 6836, Piece.RAMP), Vector3i(640, 6836, Piece.RAMP),
	Vector3i(-150, 6430, Piece.NEST), Vector3i(0, 6360, Piece.NEST), Vector3i(150, 6430, Piece.NEST), Vector3i(-330, 6210, Piece.COLUMN),
	Vector3i(330, 6210, Piece.COLUMN), Vector3i(-330, 6640, Piece.COLUMN), Vector3i(330, 6640, Piece.COLUMN), Vector3i(-770, 6400, Piece.COLUMN),
	Vector3i(770, 6400, Piece.COLUMN), Vector3i(-240, 5930, Piece.PILE), Vector3i(240, 5930, Piece.RAFTER), Vector3i(-260, 6920, Piece.PILE),
	Vector3i(260, 6920, Piece.PILE), Vector3i(-770, 6180, Piece.BARREL), Vector3i(770, 6640, Piece.BARREL), Vector3i(-500, 6400, Piece.PUDDLE),
	Vector3i(500, 6420, Piece.PUDDLE), Vector3i(0, 6160, Piece.PUDDLE), Vector3i(0, 6640, Piece.PLANKS), Vector3i(-480, 6160, Piece.TILES),
	Vector3i(480, 6680, Piece.TILES), Vector3i(-480, 6700, Piece.PLANKS), Vector3i(500, 6120, Piece.PLANKS), Vector3i(-160, 6560, Piece.ASH),
	Vector3i(180, 6240, Piece.ASH), Vector3i(-190, 6260, Piece.SOOT), Vector3i(200, 6780, Piece.PUDDLE), Vector3i(-200, 6780, Piece.ROPE)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.STATUE, -22, 20), Vector3(Piece.STATUE, 22, 20), Vector3(Piece.STATUE_B, -22, 20), Vector3(Piece.STATUE_B, 22, 20), Vector3(Piece.STATUE_B, 56, 14),
	Vector3(Piece.STUMP, 0, 24), Vector3(Piece.LANTERN, 0, 19), Vector3(Piece.COLUMN, -14, 24), Vector3(Piece.COLUMN, 14, 24),
	Vector3(Piece.RAFTER, -62, 15), Vector3(Piece.RAFTER, -32, 17), Vector3(Piece.RAFTER, 0, 17), Vector3(Piece.RAFTER, 32, 17), Vector3(Piece.RAFTER, 62, 15),
	Vector3(Piece.PILE, -50, 16), Vector3(Piece.PILE, -18, 20), Vector3(Piece.PILE, 18, 20), Vector3(Piece.PILE, 50, 16),
	Vector3(Piece.SCREEN, -62, 13), Vector3(Piece.SCREEN, -36, 14), Vector3(Piece.SCREEN, -10, 14), Vector3(Piece.SCREEN, 16, 14), Vector3(Piece.SCREEN, 42, 14), Vector3(Piece.SCREEN, 62, 13),
	Vector3(Piece.STAIR, -52, 18), Vector3(Piece.STAIR, -18, 20), Vector3(Piece.STAIR, 18, 20), Vector3(Piece.STAIR, 52, 18),
	Vector3(Piece.ROOF, -62, 15), Vector3(Piece.ROOF, -32, 19), Vector3(Piece.ROOF, 0, 20), Vector3(Piece.ROOF, 32, 19), Vector3(Piece.ROOF, 62, 15),
	Vector3(Piece.RAMP, -44, 17), Vector3(Piece.RAMP, -15, 18), Vector3(Piece.RAMP, 15, 18), Vector3(Piece.RAMP, 44, 17),
	Vector3(Piece.BARREL, -30, 18), Vector3(Piece.BARREL, 0, 19), Vector3(Piece.BARREL, 32, 18)]
const BASE_Y := -6.0
## Aberturas do teto: meio e raios da mancha de luz, em px.
const OPEN: Array[Vector4] = [Vector4(20, -40, 330, 230), Vector4(-960, -690, 300, 190), Vector4(-300, -730, 200, 140), Vector4(640, -700, 460, 200),
	Vector4(1060, -330, 210, 230), Vector4(-1000, 560, 250, 260), Vector4(-300, 700, 220, 150), Vector4(900, 660, 300, 200), Vector4(330, 700, 170, 130),
	Vector4(-930, -200, 140, 130), Vector4(1010, 180, 170, 150),
	Vector4(0, 6400, 340, 230), Vector4(-620, 6000, 170, 130), Vector4(620, 6000, 170, 130), Vector4(-620, 6850, 170, 130), Vector4(620, 6850, 170, 130)]

static var _by_tile: Dictionary = {}


static func _sort() -> void:
	for p in PLACED:
		var t := Vector2i(p.x >> 5, p.y >> 5)
		if not _by_tile.has(t):
			_by_tile[t] = []
		(_by_tile[t] as Array).append(p)


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex: 1 no porão, 2 no vão de portal; piso queimado, 16 × (estágio + 1).
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	var k := BurnedLayout.weak_at(t)
	if k >= 0:
		return 16 * (BurnedLayout.stage[k] + 1)
	for g in BurnedLayout.GATES:
		if g.has_point(t):
			return 2
	return 1 if ty > 125 else 0


## Canal A de map_tex: claridade do céu no centro do tile.
static func light(tx: int, ty: int) -> int:
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	var sum := 0.0
	for o in OPEN:
		var d := Vector2((at.x - o.x) / o.z, (at.y - o.y) / o.w).length()
		sum = maxf(sum, clampf((1.12 - d) * 2.6, 0.0, 1.0))
	return int(sum * 255.0)


## Tile sem lugar para baú ou altar sorteado: na chegada, perto de peça, no piso queimado, num portal ou numa rampa.
static func taken(tx: int, ty: int) -> bool:
	var t := Vector2i(tx, ty)
	if ty < 125 and not BurnedLayout.HALL.grow(-2).has_point(t):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	if at.length_squared() < 230.0 * 230.0: # a chegada fica limpa
		return true
	for k in BurnedLayout.WEAK.size():
		if BurnedLayout.WEAK[k].grow(2).has_point(t):
			return true
	for g in 4:
		if BurnedLayout.GATES[g].grow(3).has_point(t):
			return true
	for r in BurnedLayout.RAMPS:
		if at.distance_squared_to(r) < 90.0 * 90.0:
			return true
	for p in PLACED:
		var room := 80.0 if p.z == Piece.LANTERN or p.z == Piece.STUMP or p.z >= LOW else 124.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
