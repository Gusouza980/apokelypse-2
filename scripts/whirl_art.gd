class_name WhirlArt
extends RefCounted

## Desenho das Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14): onde ficam as peças, as bases sólidas, o emblema e a cor
## de cada gruta, e o que o chão (shaders/terrain_whirl.gdshaderinc) lê de cada tile: a zona (canal B, WhirlLayout.zone) e a luz viva
## (canal A, `glow`), calculada uma vez a partir das peças que brilham. Atlas de tools/paint_whirl.py.

const ART := preload("res://assets/maps/whirl.png")
const CELL := Vector2(96, 80) ## px de arte; pé em (48, 58)
## Peças do atlas, em 4 colunas. De LOW em diante são de chão: sem volume, sem base.
enum Piece { RIBS, SKULL, SPINE, COLUMN, STUMP, ARCH, BELL, GUARD, CLAM, CLAM_B, KELP, KELP_B, FAN, LAMP, SPONGE, STALAG, ROCKS, SPIRAL,
	BONES, GLOW, SLAB, SHELLS, ANEMONE, WEED }
const LOW := Piece.BONES
## Quem brilha: alcance da luz no chão, em tiles (0: não brilha).
const SHINE: Array[float] = [0, 0, 0, 0, 0, 0, 0, 5, 5.5, 4.5, 0, 0, 5, 8, 4, 5, 0, 0, 0, 3.5, 0, 0, 3.5, 0]
## Emblema de cada gruta: a forma que aparece na água do redemoinho que leva a ela, no painel e na tabuleta da própria gruta.
const EMBLEMS: Array[Array] = [
	["##.....##", "###...###", ".#######.", ".#######.", "###...###", "##.....##"],
	["....#....", "..#####..", ".#######.", ".#######.", ".#######.", "#########", "....#....", "...###..."],
	["....#....", "...###...", "..#####..", ".#######.", ".##.####.", ".###.###.", "..#####.."],
	["..#####..", ".#######.", "#########", "#########", ".#.#.#.#.", ".#.#.#.#.", "..#...#.."],
	["....##...", ".##.##...", "..###.##.", "...####..", ".##.##...", "..####...", "....##...", "....##..."],
	["...#.#...", ".##.#.##.", "##.#.#.##", "#.##.##.#", "##.#.#.##", ".##.#.##.", "..#####..", "...###..."],
	[".######.", "#......#", "#.####.#", "#.#..#.#", "#.#.##.#", "#.#....#", "#..####.", ".#......"]]
## A mesma ordem no shader (WL_HUE).
const HUES: Array[Color] = [Color("f6e7bd"), Color("ffb14e"), Color("86c8ff"), Color("ff93d2"), Color("93ef7c"), Color("cda6ff"), Color("eef6ff")]
## Cena de cada gruta: o que é grande, em volta do meio dela (px).
const PLACED: Array[Vector3i] = [
	# Ossário: o esqueleto de um bicho maior que a gruta.
	Vector3i(-1500, -640, Piece.SKULL), Vector3i(-1310, -640, Piece.SPINE), Vector3i(-1130, -650, Piece.RIBS), Vector3i(-960, -690, Piece.RIBS),
	Vector3i(-1590, -830, Piece.STALAG), Vector3i(-1100, -1010, Piece.SPINE), Vector3i(-1620, -1000, Piece.LAMP), Vector3i(-960, -930, Piece.FAN),
	Vector3i(-1190, -780, Piece.BONES), Vector3i(-1440, -760, Piece.BONES), Vector3i(-1030, -800, Piece.GLOW),
	# Templo: o que sobrou da casa do guardião.
	Vector3i(-330, -1180, Piece.COLUMN), Vector3i(330, -1180, Piece.COLUMN), Vector3i(-330, -1000, Piece.STUMP), Vector3i(330, -1000, Piece.COLUMN),
	Vector3i(-190, -1330, Piece.GUARD), Vector3i(190, -1330, Piece.GUARD), Vector3i(-270, -870, Piece.BELL), Vector3i(250, -860, Piece.ARCH),
	Vector3i(-120, -960, Piece.SLAB), Vector3i(120, -1000, Piece.SLAB), Vector3i(-400, -1080, Piece.LAMP), Vector3i(410, -1090, Piece.LAMP),
	# Cascatas.
	Vector3i(1140, -1050, Piece.STALAG), Vector3i(1610, -1010, Piece.STALAG), Vector3i(1530, -650, Piece.STALAG), Vector3i(1080, -690, Piece.SPONGE),
	Vector3i(1000, -900, Piece.FAN), Vector3i(1350, -620, Piece.ROCKS), Vector3i(1640, -800, Piece.LAMP), Vector3i(1210, -760, Piece.GLOW),
	Vector3i(930, -760, Piece.STALAG), Vector3i(1420, -740, Piece.WEED),
	# Medusas: os corais-lanterna.
	Vector3i(1560, 1010, Piece.LAMP), Vector3i(1130, 1040, Piece.LAMP), Vector3i(1600, 760, Piece.LAMP), Vector3i(1080, 690, Piece.LAMP),
	Vector3i(1340, 640, Piece.FAN), Vector3i(980, 880, Piece.SPONGE), Vector3i(1500, 640, Piece.SPONGE), Vector3i(1240, 760, Piece.ANEMONE),
	Vector3i(1430, 770, Piece.ANEMONE), Vector3i(1210, 1130, Piece.FAN),
	# Algas: a mata do fundo.
	Vector3i(-330, 1140, Piece.KELP), Vector3i(330, 1150, Piece.KELP_B), Vector3i(-240, 1300, Piece.KELP_B), Vector3i(240, 1310, Piece.KELP),
	Vector3i(-370, 960, Piece.KELP), Vector3i(380, 960, Piece.KELP), Vector3i(-210, 880, Piece.KELP_B), Vector3i(230, 880, Piece.KELP_B),
	Vector3i(-420, 1060, Piece.LAMP), Vector3i(130, 940, Piece.WEED), Vector3i(-130, 990, Piece.WEED), Vector3i(430, 1090, Piece.SPONGE),
	# Conchas.
	Vector3i(-1590, 990, Piece.CLAM), Vector3i(-1160, 1050, Piece.CLAM), Vector3i(-1500, 660, Piece.CLAM_B), Vector3i(-1250, 640, Piece.CLAM),
	Vector3i(-1000, 860, Piece.CLAM_B), Vector3i(-1640, 780, Piece.SPIRAL), Vector3i(-1010, 720, Piece.SPIRAL), Vector3i(-1380, 740, Piece.SHELLS),
	Vector3i(-1210, 800, Piece.SHELLS), Vector3i(-1280, 1120, Piece.LAMP),
	# Boca do Mar: a chegada, com o que o mar trouxe.
	Vector3i(-400, -160, Piece.ARCH), Vector3i(400, -170, Piece.COLUMN), Vector3i(-360, 190, Piece.STUMP), Vector3i(370, 210, Piece.CLAM),
	Vector3i(-190, -300, Piece.FAN), Vector3i(236, -262, Piece.LAMP), Vector3i(-420, 60, Piece.LAMP), Vector3i(160, 290, Piece.SPINE),
	Vector3i(-150, 260, Piece.GLOW), Vector3i(150, 90, Piece.SLAB), Vector3i(-190, 60, Piece.SHELLS), Vector3i(300, 30, Piece.ANEMONE)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.RIBS, -52, 18), Vector3(Piece.RIBS, -20, 18), Vector3(Piece.RIBS, 14, 18), Vector3(Piece.RIBS, 48, 18),
	Vector3(Piece.SKULL, -48, 20), Vector3(Piece.SKULL, -14, 23), Vector3(Piece.SKULL, 20, 23), Vector3(Piece.SKULL, 52, 18),
	Vector3(Piece.SPINE, -50, 15), Vector3(Piece.SPINE, -18, 16), Vector3(Piece.SPINE, 16, 16), Vector3(Piece.SPINE, 48, 15),
	Vector3(Piece.COLUMN, 0, 24), Vector3(Piece.STUMP, 0, 24), Vector3(Piece.ARCH, -48, 20), Vector3(Piece.ARCH, 48, 20),
	Vector3(Piece.BELL, -20, 21), Vector3(Piece.BELL, 18, 21), Vector3(Piece.GUARD, -14, 21), Vector3(Piece.GUARD, 14, 21),
	Vector3(Piece.CLAM, -30, 19), Vector3(Piece.CLAM, 0, 21), Vector3(Piece.CLAM, 30, 19), Vector3(Piece.CLAM_B, -18, 18), Vector3(Piece.CLAM_B, 14, 18),
	Vector3(Piece.KELP, 0, 17), Vector3(Piece.KELP_B, 0, 17), Vector3(Piece.FAN, 0, 15), Vector3(Piece.LAMP, 0, 14),
	Vector3(Piece.SPONGE, -18, 17), Vector3(Piece.SPONGE, 16, 17), Vector3(Piece.STALAG, -16, 18), Vector3(Piece.STALAG, 16, 17),
	Vector3(Piece.ROCKS, -30, 17), Vector3(Piece.ROCKS, 2, 20), Vector3(Piece.ROCKS, 34, 15), Vector3(Piece.SPIRAL, -20, 18), Vector3(Piece.SPIRAL, 18, 19)]
const BASE_Y := -6.0
## O que cada gruta espalha junto da rocha (alto) e pelo chão (baixo).
const TALL_OF: Array[Array] = [[Piece.STALAG, Piece.ROCKS, Piece.SPINE], [Piece.STUMP, Piece.COLUMN, Piece.ROCKS], [Piece.STALAG, Piece.SPONGE, Piece.ROCKS],
	[Piece.FAN, Piece.SPONGE, Piece.LAMP], [Piece.KELP, Piece.KELP_B, Piece.KELP], [Piece.CLAM_B, Piece.SPIRAL, Piece.ROCKS], [Piece.ROCKS, Piece.FAN, Piece.STUMP],
	[Piece.STALAG, Piece.ROCKS, Piece.FAN]]
const LOW_OF: Array[Array] = [[Piece.BONES, Piece.BONES, Piece.GLOW], [Piece.GLOW, Piece.WEED, Piece.SLAB, Piece.GLOW, Piece.WEED], [Piece.GLOW, Piece.WEED, Piece.SHELLS],
	[Piece.ANEMONE, Piece.GLOW, Piece.ANEMONE], [Piece.WEED, Piece.WEED, Piece.GLOW], [Piece.SHELLS, Piece.SHELLS, Piece.ANEMONE], [Piece.SHELLS, Piece.WEED, Piece.GLOW],
	[Piece.GLOW, Piece.WEED, Piece.SHELLS]]

static var _by_tile: Dictionary = {}
static var _all: Array[Vector3i] = []
static var _glow := PackedByteArray()


static func _sort() -> void:
	WhirlLayout.begin()
	for p in PLACED:
		_keep(p)
	var a := WhirlLayout.AREA
	for ty in range(a.position.y, a.end.y):
		for tx in range(a.position.x, a.end.x):
			var z := WhirlLayout.zone(tx, ty)
			if z == 255:
				continue
			var hall := z >= WhirlLayout.HALL
			var kind := WhirlLayout.HALL if hall else z
			var roll := PmdHash.unit(tx, ty, 9420)
			var at := Vector2i(tx * 32 + 6 + int(PmdHash.unit(tx, ty, 9421) * 20.0), ty * 32 + 12 + int(PmdHash.unit(tx, ty, 9422) * 18.0))
			var pick := int(PmdHash.unit(tx, ty, 9423) * 2.99)
			var rim := _by_rock(tx, ty)
			if z < WhirlLayout.HALL and rim and roll < 0.17:
				if _clear(Vector2(at), 116.0, true):
					_keep(Vector3i(at.x, at.y, TALL_OF[kind][pick]))
			elif z <= WhirlLayout.HALL and roll > 0.94 and _clear(Vector2(at), 84.0, false):
				_keep(Vector3i(at.x, at.y, LOW_OF[kind][pick]))
	_light()


## Tile de gruta encostado na rocha de cima ou dos lados (não na de baixo: ali a peça tapa o chão que se pisa).
static func _by_rock(tx: int, ty: int) -> bool:
	for d: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-1, -1), Vector2i(1, -1)]:
		if WhirlLayout.zone(tx + d.x, ty + d.y) == 255:
			return WhirlLayout.zone(tx, ty + 1) != 255
	return false


static func _clear(at: Vector2, room: float, solid: bool) -> bool:
	if at.length_squared() < 170.0 * 170.0:
		return false
	for k in WhirlLayout.WHIRLS.size():
		if at.distance_squared_to(WhirlLayout.WHIRLS[k]) < (230.0 * 230.0 if solid else 150.0 * 150.0):
			return false
	for p in _all:
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return false
	if solid: # fora das bocas das galerias
		var t := WhirlLayout.tile_of(at)
		for dy in range(-4, 5):
			for dx in range(-4, 5):
				var z := WhirlLayout.zone(t.x + dx, t.y + dy)
				if z >= WhirlLayout.HALL and z != 255:
					return false
	return true


static func _keep(p: Vector3i) -> void:
	_all.append(p)
	var t := Vector2i(p.x >> 5, p.y >> 5)
	if not _by_tile.has(t):
		_by_tile[t] = []
	(_by_tile[t] as Array).append(p)


## A luz das peças que brilham, assentada no chão uma vez: não custa nada por quadro.
static func _light() -> void:
	var a := WhirlLayout.AREA
	var sum := PackedFloat32Array()
	sum.resize(a.size.x * a.size.y)
	for p in _all:
		var r := SHINE[p.z]
		if r <= 0.0:
			continue
		var c := Vector2(p.x, p.y) / 32.0 - Vector2(0.5, 0.5)
		for ty in range(int(c.y - r), int(c.y + r) + 1):
			for tx in range(int(c.x - r), int(c.x + r) + 1):
				if WhirlLayout.has(tx, ty):
					var k := maxf(0.0, 1.0 - Vector2(tx, ty).distance_to(c) / r)
					sum[(ty - a.position.y) * a.size.x + tx - a.position.x] += k * k * 1.1
	_glow.resize(sum.size())
	for i in sum.size():
		_glow[i] = int(clampf(sum[i], 0.0, 1.0) * 255.0)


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


## Canal A de map_tex: a luz viva do tile.
static func glow(tx: int, ty: int) -> int:
	if _all.is_empty():
		_sort()
	var a := WhirlLayout.AREA
	return _glow[(ty - a.position.y) * a.size.x + tx - a.position.x] if WhirlLayout.has(tx, ty) else 0


## Tile sem lugar para baú ou altar sorteado: só gruta, longe da chegada, dos redemoinhos e das peças.
static func taken(tx: int, ty: int) -> bool:
	if WhirlLayout.zone(tx, ty) >= WhirlLayout.HALL:
		return true
	for d: Vector2i in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 2), Vector2i(0, -2)]:
		if WhirlLayout.zone(tx + d.x, ty + d.y) >= WhirlLayout.HALL:
			return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	if at.length_squared() < 230.0 * 230.0:
		return true
	for w in WhirlLayout.WHIRLS:
		if at.distance_squared_to(w) < 260.0 * 260.0:
			return true
	for p in all():
		var room := 60.0 if p.z >= LOW else 124.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)


## Emblema da gruta `k` em quadrados de `px`, com beira escura.
static func emblem(on: CanvasItem, k: int, mid: Vector2, px: float, c: Color) -> void:
	var rows: Array = EMBLEMS[k]
	var o := ((mid - Vector2(str(rows[0]).length(), rows.size()) * px * 0.5) * 0.5).round() * 2.0
	for pass_ in 2:
		for y in rows.size():
			var row: String = rows[y]
			var x := 0
			while x < row.length():
				var n := 0
				while x + n < row.length() and row[x + n] == "#":
					n += 1
				if n > 0:
					var r := Rect2(o + Vector2(x, y) * px, Vector2(n * px, px))
					on.draw_rect(r.grow(px * 0.6) if pass_ == 0 else r, Color(0.03, 0.03, 0.07, 0.92) if pass_ == 0 else c)
				x += maxi(1, n)
