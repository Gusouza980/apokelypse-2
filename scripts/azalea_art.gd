class_name AzaleaArt
extends RefCounted

## Desenho do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_azalea.gdshaderinc) precisa saber de cada tile além do AzaleaLayout: canteiro ou seda, e a claridade dos
## potes de vaga-lume. As cenas: a nave com o quadro que ensina a teia; o berçário de casulos (noroeste); o viveiro de mudas
## (nordeste); o pátio do poço dos Slowpoke (sudoeste); a mata que entrou pelo vidro (sudeste). A fita roxa só aparece no que o
## jogador usa: postes de teia e casulo solto.

const ART := preload("res://assets/maps/azalea.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_azalea.py), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base. RIPE e OPEN
## são os estados do casulo (a mesma silhueta; quem troca é o AzaleaWebs). LAMP ocupa três células.
enum Piece { POST, COCOON, RIPE, OPEN, TABLE, SHELF, FERN, TRUSS, TRUNK, WELL, BARREL, TOPIARY, LAMP, LAMP_B, LAMP_C, PILE, SIGN,
	SHARDS, RUG, POTS, LEAVES, PUDDLE, HOSE, GRATE, PANE, VINE, MOSS, HUSK, RUG_B }
const LOW := Piece.SHARDS
## Pé (px de mundo) e peça. Os postes e os casulos grandes vêm do AzaleaLayout.
const PLACED: Array[Vector3i] = [
	# Nave: chegada.
	Vector3i(-210, -330, Piece.SIGN), Vector3i(200, -330, Piece.LAMP), Vector3i(-520, -60, Piece.TOPIARY), Vector3i(520, -60, Piece.TOPIARY),
	Vector3i(-150, 300, Piece.LAMP), Vector3i(170, 300, Piece.FERN), Vector3i(0, 40, Piece.GRATE), Vector3i(-110, 90, Piece.SHARDS),
	Vector3i(120, -60, Piece.PANE), Vector3i(-420, 270, Piece.MOSS), Vector3i(410, 260, Piece.PUDDLE), Vector3i(-200, 180, Piece.LEAVES),
	Vector3i(220, 200, Piece.VINE), Vector3i(-60, -110, Piece.LEAVES), Vector3i(-400, -400, Piece.RUG), Vector3i(410, -390, Piece.RUG_B),
	# Nave: abside do norte.
	Vector3i(-190, -950, Piece.TOPIARY), Vector3i(190, -950, Piece.TOPIARY), Vector3i(-440, -930, Piece.SHELF), Vector3i(440, -930, Piece.SHELF),
	Vector3i(0, -960, Piece.LAMP), Vector3i(-520, -640, Piece.PILE), Vector3i(520, -640, Piece.PILE), Vector3i(0, -620, Piece.PUDDLE),
	Vector3i(-110, -480, Piece.SHARDS), Vector3i(120, -850, Piece.HUSK), Vector3i(-150, -850, Piece.VINE), Vector3i(400, -780, Piece.LEAVES),
	Vector3i(-420, -790, Piece.MOSS), Vector3i(100, -500, Piece.POTS), Vector3i(-500, -460, Piece.LAMP), Vector3i(500, -460, Piece.LAMP),
	# Nave: sul, o telhado cedeu.
	Vector3i(-460, 940, Piece.TRUSS), Vector3i(440, 960, Piece.TRUSS), Vector3i(-120, 970, Piece.BARREL), Vector3i(170, 960, Piece.LAMP),
	Vector3i(-500, 700, Piece.FERN), Vector3i(500, 700, Piece.TRUSS), Vector3i(0, 620, Piece.PANE), Vector3i(-90, 740, Piece.SHARDS),
	Vector3i(100, 570, Piece.LEAVES), Vector3i(-400, 860, Piece.SHARDS), Vector3i(400, 850, Piece.PANE), Vector3i(130, 730, Piece.MOSS),
	# Berçário (noroeste): seda por todo lado.
	Vector3i(-1000, -940, Piece.PILE), Vector3i(-760, -950, Piece.PILE), Vector3i(-1180, -940, Piece.LAMP), Vector3i(-1330, -760, Piece.PILE),
	Vector3i(-1330, -330, Piece.SHELF), Vector3i(-1230, -90, Piece.TABLE), Vector3i(-760, -90, Piece.LAMP), Vector3i(-900, -90, Piece.PILE),
	Vector3i(-700, -340, Piece.PILE), Vector3i(-1000, -760, Piece.RUG), Vector3i(-1160, -600, Piece.RUG_B), Vector3i(-900, -540, Piece.HUSK),
	Vector3i(-1080, -300, Piece.RUG), Vector3i(-880, -300, Piece.RUG_B), Vector3i(-1240, -230, Piece.HUSK), Vector3i(-880, -850, Piece.RUG),
	Vector3i(-1240, -860, Piece.HUSK), Vector3i(-720, -800, Piece.SHARDS), Vector3i(-1040, -180, Piece.VINE), Vector3i(-1340, -600, Piece.LAMP),
	# Viveiro (nordeste): bancadas e mudas.
	Vector3i(1000, -940, Piece.SHELF), Vector3i(760, -950, Piece.TABLE), Vector3i(1180, -940, Piece.LAMP), Vector3i(1330, -760, Piece.SHELF),
	Vector3i(1330, -330, Piece.TABLE), Vector3i(1230, -90, Piece.SHELF), Vector3i(760, -90, Piece.LAMP), Vector3i(900, -90, Piece.TABLE),
	Vector3i(700, -340, Piece.FERN), Vector3i(1340, -600, Piece.LAMP), Vector3i(1000, -760, Piece.POTS), Vector3i(1160, -600, Piece.LEAVES),
	Vector3i(900, -540, Piece.HOSE), Vector3i(1120, -290, Piece.POTS), Vector3i(860, -300, Piece.MOSS), Vector3i(1240, -230, Piece.HOSE),
	Vector3i(880, -850, Piece.LEAVES), Vector3i(1240, -860, Piece.GRATE), Vector3i(720, -800, Piece.POTS), Vector3i(1040, -180, Piece.MOSS),
	# Pátio do poço (sudoeste).
	Vector3i(-1130, 830, Piece.WELL), Vector3i(-1330, 420, Piece.BARREL), Vector3i(-1330, 190, Piece.FERN), Vector3i(-700, 190, Piece.LAMP),
	Vector3i(-1180, 110, Piece.TRUSS), Vector3i(-900, 110, Piece.BARREL), Vector3i(-1330, 780, Piece.LAMP), Vector3i(-970, 960, Piece.FERN),
	Vector3i(-740, 960, Piece.BARREL), Vector3i(-700, 700, Piece.FERN), Vector3i(-1000, 860, Piece.PUDDLE), Vector3i(-1240, 730, Piece.PUDDLE),
	Vector3i(-1120, 290, Piece.PUDDLE), Vector3i(-880, 320, Piece.MOSS), Vector3i(-1200, 520, Piece.VINE), Vector3i(-860, 580, Piece.HOSE),
	Vector3i(-1040, 200, Piece.GRATE), Vector3i(-960, 700, Piece.MOSS), Vector3i(-1150, 920, Piece.MOSS), Vector3i(-820, 880, Piece.LEAVES),
	# Mata que entrou (sudeste).
	Vector3i(1130, 840, Piece.TRUNK), Vector3i(1330, 420, Piece.TRUNK), Vector3i(1330, 190, Piece.FERN), Vector3i(700, 190, Piece.LAMP),
	Vector3i(1180, 110, Piece.FERN), Vector3i(900, 110, Piece.TRUNK), Vector3i(1330, 780, Piece.LAMP), Vector3i(970, 960, Piece.TRUSS),
	Vector3i(740, 960, Piece.FERN), Vector3i(700, 700, Piece.TRUNK), Vector3i(1000, 870, Piece.LEAVES), Vector3i(1240, 730, Piece.MOSS),
	Vector3i(1120, 290, Piece.VINE), Vector3i(880, 320, Piece.LEAVES), Vector3i(1200, 520, Piece.MOSS), Vector3i(860, 580, Piece.SHARDS),
	Vector3i(1040, 200, Piece.MOSS), Vector3i(960, 700, Piece.VINE), Vector3i(1150, 930, Piece.VINE), Vector3i(820, 880, Piece.PANE)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.POST, 0, 20), Vector3(Piece.COCOON, -14, 20), Vector3(Piece.COCOON, 12, 20), Vector3(Piece.COCOON, 48, 12),
	Vector3(Piece.TABLE, -66, 13), Vector3(Piece.TABLE, -40, 16), Vector3(Piece.TABLE, -10, 16), Vector3(Piece.TABLE, 20, 16), Vector3(Piece.TABLE, 50, 16), Vector3(Piece.TABLE, 66, 13),
	Vector3(Piece.SHELF, -62, 15), Vector3(Piece.SHELF, -32, 17), Vector3(Piece.SHELF, 0, 17), Vector3(Piece.SHELF, 32, 17), Vector3(Piece.SHELF, 62, 15),
	Vector3(Piece.FERN, -30, 20), Vector3(Piece.FERN, 0, 22), Vector3(Piece.FERN, 30, 20),
	Vector3(Piece.TRUSS, -66, 14), Vector3(Piece.TRUSS, -36, 16), Vector3(Piece.TRUSS, 0, 16), Vector3(Piece.TRUSS, 36, 16), Vector3(Piece.TRUSS, 66, 14),
	Vector3(Piece.TRUNK, -62, 16), Vector3(Piece.TRUNK, -30, 20), Vector3(Piece.TRUNK, 4, 20), Vector3(Piece.TRUNK, 38, 20), Vector3(Piece.TRUNK, 64, 17),
	Vector3(Piece.WELL, -42, 19), Vector3(Piece.WELL, -14, 23), Vector3(Piece.WELL, 14, 23), Vector3(Piece.WELL, 42, 19),
	Vector3(Piece.BARREL, -28, 19), Vector3(Piece.BARREL, -4, 19), Vector3(Piece.BARREL, 40, 16),
	Vector3(Piece.TOPIARY, -22, 19), Vector3(Piece.TOPIARY, 22, 19), Vector3(Piece.LAMP, 0, 17),
	Vector3(Piece.PILE, -46, 17), Vector3(Piece.PILE, -16, 20), Vector3(Piece.PILE, 16, 20), Vector3(Piece.PILE, 46, 17),
	Vector3(Piece.SIGN, -62, 14), Vector3(Piece.SIGN, 62, 14)]
const BASE_Y := -6.0
const LIGHT_LIFT := 72.0 ## px do pé ao pote
const LIGHT_R := 250.0 ## alcance do pote no piso, em px
## Canteiros de terra (1) e tapetes de seda (2), em tiles.
const SOIL: Array[Rect2i] = [Rect2i(-17, -13, 4, 9), Rect2i(13, -13, 4, 9), Rect2i(-6, 6, 12, 3), Rect2i(21, -30, 14, 4), Rect2i(36, -26, 5, 17),
	Rect2i(-43, 3, 6, 7), Rect2i(21, 2, 7, 5), Rect2i(30, 19, 11, 9), Rect2i(-17, 17, 5, 9), Rect2i(21, 25, 7, 6), Rect2i(-32, 27, 10, 4)]
const WOVEN: Array[Rect2i] = [Rect2i(-41, -29, 21, 9), Rect2i(-43, -20, 8, 14), Rect2i(-29, -9, 9, 8), Rect2i(-18, -23, 5, 6), Rect2i(13, -23, 5, 6)]

static var _by_tile: Dictionary = {}
static var _lamps := PackedVector2Array()
static var _all: Array[Vector3i] = []


## Todas as peças: as de PLACED, os postes das teias e os casulos grandes.
static func all() -> Array[Vector3i]:
	if _all.is_empty():
		_all.append_array(PLACED)
		for w in AzaleaLayout.WEBS.size():
			for side in 2:
				var p := AzaleaLayout.post(w, side)
				_all.append(Vector3i(int(p.x), int(p.y), Piece.POST))
		for c in AzaleaLayout.COCOONS:
			_all.append(Vector3i(int(c.x), int(c.y), Piece.COCOON))
	return _all


static func _sort() -> void:
	for p in all():
		var t := Vector2i(p.x >> 5, p.y >> 5)
		if not _by_tile.has(t):
			_by_tile[t] = []
		(_by_tile[t] as Array).append(p)
		if p.z == Piece.LAMP:
			_lamps.append(Vector2(p.x + 36, p.y))


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex: 1 no canteiro, 2 na seda.
static func zone(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	for m in SOIL:
		if m.has_point(t):
			return 1
	for m in WOVEN:
		if m.has_point(t):
			return 2
	return 0


## Canal A de map_tex: claridade dos potes no centro do tile.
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


## Tile sem lugar para baú ou altar sorteado: perto de peça, de teia ou de casulo solto, ou fora da estufa.
static func taken(tx: int, ty: int) -> bool:
	if not AzaleaLayout.HALL.grow(-2).has_point(Vector2i(tx, ty)):
		return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for w in AzaleaLayout.WEBS:
		if at.distance_squared_to(Vector2(w.x, w.y)) < 190.0 * 190.0:
			return true
	for l in AzaleaLayout.LOOSE:
		if at.distance_squared_to(l) < 80.0 * 80.0:
			return true
	for p in all():
		var room := 80.0 if p.z == Piece.LAMP or p.z == Piece.POST or p.z >= LOW else 124.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
