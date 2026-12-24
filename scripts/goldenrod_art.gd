class_name GoldenrodArt
extends RefCounted

## Desenho da galeria de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5): onde ficam as peças, as bases sólidas delas e o que
## o piso (shaders/terrain_goldenrod.gdshaderinc) precisa saber de cada tile: o piso ou a fachada e a claridade do néon.
## As lojas: discos a noroeste, butique a nordeste, pelúcias a oeste, leiteria a leste, jogos a sudoeste e o ginásio cor-de-rosa
## a sudeste; ao norte, o palco das escadas rolantes; ao sul, a entrada; no meio, o átrio da estrela.

const ART := preload("res://assets/maps/goldenrod.png")
const SHOP := preload("res://assets/maps/goldenrod_shop.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_goldenrod.py, NAMES), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base.
## ESCALATOR ocupa três células (os degraus em três quadros).
enum Piece { PLUSH, TEDDY, GUMBALL, CLAW, ESCALATOR, ESCALATOR_B, ESCALATOR_C, BLOCKS, SLOTS, MANNEQUIN, PERFUME, CANS, RECORDS, JUKEBOX,
	GIFTS, WEIGHTS, SIGN_STAR, SIGN_HEART, SIGN_COW, MILKBAR, CAROUSEL,
	CONFETTI, TICKETS, COINS, MEDAL, TRACK, BAGS, DICE, BOTTLES, RUG, MAT }
const LOW := Piece.CONFETTI
## Meia largura sólida (px de mundo) de cada peça alta.
const HALF: Array[float] = [54, 74, 32, 42, 54, 54, 54, 62, 66, 60, 68, 66, 66, 38, 62, 72, 20, 20, 20, 72, 42]
const BASE_R := 18.0
const BASE_Y := -6.0
## Pé (px de mundo) e peça.
const PLACED: Array[Vector3i] = [
	# Palco das escadas rolantes (norte).
	Vector3i(-200, -984, Piece.ESCALATOR), Vector3i(200, -984, Piece.ESCALATOR), Vector3i(0, -976, Piece.SIGN_STAR),
	Vector3i(-400, -976, Piece.PLUSH), Vector3i(390, -976, Piece.TEDDY), Vector3i(-300, -760, Piece.CONFETTI), Vector3i(280, -720, Piece.CONFETTI),
	Vector3i(-20, -790, Piece.MEDAL), Vector3i(330, -540, Piece.TICKETS),
	# Discos e rádio (noroeste).
	Vector3i(-1342, -984, Piece.RECORDS), Vector3i(-1210, -984, Piece.RECORDS), Vector3i(-1024, -984, Piece.JUKEBOX), Vector3i(-880, -984, Piece.RECORDS),
	Vector3i(-660, -976, Piece.SIGN_HEART), Vector3i(-1356, -700, Piece.JUKEBOX), Vector3i(-1000, -700, Piece.CONFETTI), Vector3i(-1180, -820, Piece.TICKETS),
	Vector3i(-1000, -470, Piece.RECORDS), Vector3i(-640, -790, Piece.TICKETS),
	# Butique (nordeste).
	Vector3i(700, -984, Piece.MANNEQUIN), Vector3i(870, -984, Piece.PERFUME), Vector3i(998, -984, Piece.MANNEQUIN), Vector3i(1210, -984, Piece.PERFUME),
	Vector3i(1350, -976, Piece.SIGN_HEART), Vector3i(1346, -660, Piece.MANNEQUIN), Vector3i(1000, -470, Piece.PERFUME), Vector3i(1130, -780, Piece.BAGS),
	Vector3i(900, -640, Piece.BAGS), Vector3i(600, -520, Piece.CONFETTI),
	# Pelúcias e brinquedos (oeste).
	Vector3i(-1340, -314, Piece.CLAW), Vector3i(-1220, -312, Piece.PLUSH), Vector3i(-1356, -30, Piece.CAROUSEL), Vector3i(-1326, 318, Piece.TEDDY),
	Vector3i(-1186, 318, Piece.BLOCKS), Vector3i(-1100, 110, Piece.TRACK), Vector3i(-1080, -190, Piece.DICE), Vector3i(-700, 160, Piece.DICE),
	Vector3i(-690, -200, Piece.CONFETTI),
	# Leiteria Moomoo (leste).
	Vector3i(1326, -312, Piece.MILKBAR), Vector3i(1186, -312, Piece.CANS), Vector3i(1336, -20, Piece.CANS), Vector3i(1326, 318, Piece.MILKBAR),
	Vector3i(1194, 318, Piece.SIGN_COW), Vector3i(1090, 120, Piece.BOTTLES), Vector3i(1090, -170, Piece.BOTTLES), Vector3i(700, 180, Piece.BOTTLES),
	# Jogos (sudoeste).
	Vector3i(-1330, 488, Piece.SLOTS), Vector3i(-1190, 488, Piece.CLAW), Vector3i(-1330, 984, Piece.SLOTS), Vector3i(-1170, 984, Piece.SLOTS),
	Vector3i(-1030, 984, Piece.CLAW), Vector3i(-920, 984, Piece.CLAW), Vector3i(-660, 976, Piece.SIGN_STAR), Vector3i(-1350, 740, Piece.GUMBALL),
	Vector3i(-1060, 700, Piece.COINS), Vector3i(-900, 820, Piece.TICKETS), Vector3i(-1000, 470, Piece.COINS), Vector3i(-620, 780, Piece.COINS),
	# Ginásio cor-de-rosa (sudeste).
	Vector3i(1320, 488, Piece.WEIGHTS), Vector3i(1160, 488, Piece.GIFTS), Vector3i(1330, 984, Piece.PLUSH), Vector3i(1180, 984, Piece.WEIGHTS),
	Vector3i(1020, 984, Piece.WEIGHTS), Vector3i(660, 976, Piece.SIGN_HEART), Vector3i(1040, 720, Piece.MEDAL), Vector3i(1200, 700, Piece.MAT),
	Vector3i(880, 800, Piece.MAT), Vector3i(860, 480, Piece.MAT),
	# Entrada (sul).
	Vector3i(0, 900, Piece.RUG), Vector3i(-400, 976, Piece.GIFTS), Vector3i(-260, 976, Piece.GUMBALL), Vector3i(390, 976, Piece.CAROUSEL),
	Vector3i(270, 976, Piece.GUMBALL), Vector3i(-280, 720, Piece.BAGS), Vector3i(290, 740, Piece.CONFETTI), Vector3i(200, 480, Piece.TICKETS),
	# Átrio.
	Vector3i(-620, 440, Piece.CONFETTI), Vector3i(560, 340, Piece.BAGS), Vector3i(-560, -420, Piece.BAGS), Vector3i(520, -260, Piece.CONFETTI)]
## Retângulos de piso, na ordem dos pisos da folha: 1 brinquedos, 2 leiteria, 3 jogos, 4 butique, 5 discos, 6 ginásio, 7 palco.
const FLOORS: Array[Rect2i] = [Rect2i(-44, -11, 24, 22), Rect2i(20, -11, 24, 22), Rect2i(-44, 11, 26, 21), Rect2i(18, -32, 26, 21),
	Rect2i(-44, -32, 26, 21), Rect2i(18, 11, 26, 21), Rect2i(-16, -32, 32, 9)]
## Néon: peça (ou −1 para um ponto solto) que clareia o piso.
const GLOW: Array[int] = [Piece.SIGN_STAR, Piece.SIGN_HEART, Piece.SIGN_COW, Piece.JUKEBOX, Piece.CLAW, Piece.SLOTS, Piece.ESCALATOR]
const LIGHT_R := 230.0

static var _by_tile: Dictionary = {}
static var _lamps := PackedVector2Array()
static var _bases: Array[Vector3] = []


static func _sort() -> void:
	for p in PLACED:
		var t := Vector2i(p.x >> 5, p.y >> 5)
		if not _by_tile.has(t):
			_by_tile[t] = []
		(_by_tile[t] as Array).append(p)
		if p.z in GLOW:
			_lamps.append(Vector2(p.x, p.y))
	for r in GoldenrodLayout.POSTS:
		_lamps.append(Vector2(r.position.x + 1, r.end.y) * 32.0)
	for r in GoldenrodLayout.KIOSKS + GoldenrodLayout.CASES:
		_lamps.append(Vector2(r.position.x + r.size.x * 0.5, r.end.y) * 32.0)
	for x in range(GoldenrodLayout.HALL.position.x + 4, GoldenrodLayout.HALL.end.x, 8): # as fachadas do norte
		_lamps.append(Vector2(x, GoldenrodLayout.HALL.position.y) * 32.0)
	for r in GoldenrodLayout.FRONTS:
		_lamps.append(Vector2(r.position.x + 4, r.end.y) * 32.0)


## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
static func bases() -> Array[Vector3]:
	if _bases.is_empty():
		for piece in HALF.size():
			var reach := maxf(0.0, HALF[piece] - BASE_R)
			var n := int(ceilf(reach * 2.0 / 30.0)) + 1
			for k in n:
				_bases.append(Vector3(piece, lerpf(-reach, reach, float(k) / float(n - 1)) if n > 1 else 0.0, BASE_R))
	return _bases


## O retângulo sólido de cada peça alta, para o ricochete.
static func solids() -> Array[Rect2]:
	var out: Array[Rect2] = []
	for p in PLACED:
		if p.z < LOW:
			out.append(Rect2(p.x - HALF[p.z], p.y + BASE_Y - BASE_R, HALF[p.z] * 2.0, BASE_R * 2.0))
	return out


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex. No piso: 0 galeria, 1 a 7 na ordem de FLOORS, 8 o fundo da vitrine quebrada. Na parede: a fachada (0 a 7,
## na ordem da folha), 8 pilar, 9 quiosque, 10 vitrine, 11 vitrine trincada.
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	var c := GoldenrodLayout.case_at(t)
	if c >= 0:
		return [10, 11, 8][GoldenrodLayout.broken[c]]
	for r in GoldenrodLayout.POSTS:
		if r.has_point(t):
			return 8
	for r in GoldenrodLayout.KIOSKS:
		if r.has_point(t):
			return 9
	for i in GoldenrodLayout.FRONTS.size():
		if GoldenrodLayout.FRONTS[i].has_point(t):
			return [0, 1, 2, 5][i]
	if not GoldenrodLayout.HALL.has_point(t): # fachadas do norte, em blocos de 4 tiles
		var x := tx + 44
		return (4 if x < 28 else (6 if x < 60 else 3)) if x >= 0 and x < 88 else 6
	for i in FLOORS.size():
		if FLOORS[i].has_point(t):
			return i + 1
	return 0


## Canal A de map_tex: claridade do néon no centro do tile.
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


## Tile sem lugar para baú ou altar sorteado: perto de peça, da estrela do átrio ou fora do salão.
static func taken(tx: int, ty: int) -> bool:
	if not GoldenrodLayout.HALL.grow(-2).has_point(Vector2i(tx, ty)):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	if at.length_squared() < 200.0 * 200.0:
		return true
	for p in PLACED:
		var room := 80.0 if p.z >= LOW else HALF[p.z] + 56.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
