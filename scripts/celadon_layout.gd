class_name CeladonLayout
extends RefCounted

## Desenho do jardim da Erika, a horda do Ginásio de Celadon (plano 2026-12-28-celadon-visual). Só arte e a base fina dos
## marcos: terreno, árvores, azaleias, lanternas e bambus ficam nos mesmos tiles e pontos de antes (`relic`).
## O mapa é uma malha de nós, um a cada REGION tiles: cada nó é um pátio de cascalho com um conjunto (SETS) e as alamedas
## ligam um pátio ao outro contornando lago, cerca-viva e árvore (AStarGrid2D). Fora delas: gramado, bosque de cerejeira com
## tapete de pétalas, jardim de musgo com bordos, e canteiros de flor ao longo das beiras.
## Tudo é função pura do lugar (WorldGen.SEED), calculada por pedaço e guardada num cache. O ClearingMap usa por pedaço o mesmo
## que na Zona Safari: canais B (distância à beira do cascalho), A (canteiro) e G (ambiente) da textura de tiles, lidos por
## shaders/terrain_celadon.gdshaderinc, o buffer da decoração (shaders/scenery_deco_celadon.gdshader), as bases e a profundidade.

const Gen := preload("res://scripts/world_gen.gd")
const ART := preload("res://assets/maps/celadon.png")
const DECO_SHADER := preload("res://shaders/scenery_deco_celadon.gdshader")
const SITE := "celadon_gym"
const N := Gen.CHUNK
## Peças do atlas (tools/paint_celadon.gd), 4 colunas; as da segunda folha começam em PARASOL. De BRIDGE em diante são de chão.
enum Piece { SAKURA, SAKURA_B, SAKURA_WHITE, MAPLE, MAPLE_GREEN, NIWAKI, WEEPING, BAMBOO, BAMBOO_B, TORII, PERGOLA, GLASSHOUSE,
	ROCKS, BASIN, TOPIARY, FENCE,
	PARASOL = 40, BONSAI, BIG_LANTERN, IKEBANA, BRIDGE, RINGS, STEPS, PETALS, RIVER_W, RIVER_E, END }
## Plantas baixas de 32 × 32, 12 por linha a partir de y = 320; as que têm par vêm em duas variantes seguidas (azaleia: três).
const AZALEA := 16
const LANTERN := 19
const GRASS := 20
const TUFT := 22
const DAISY := 24
const IRIS := 26
const HYDRANGEA := 28
const SAGE := 30
const HOSTA := 32
const SHORE := 34
const MOUND := 35
const COBBLES := 36
const LUSH := 37
const PLUME := 38
const SHRUB := 39
## Canteiro e azaleia velam só as pernas; lanterna e arbusto encobrem como peça.
const SOFT: Array[int] = [AZALEA, AZALEA + 1, AZALEA + 2, GRASS, GRASS + 1, IRIS, IRIS + 1, HYDRANGEA, HYDRANGEA + 1, SAGE, SAGE + 1, PLUME, SHORE]
const STRIDE := PlotSheet.STRIDE
const REGION := 24
const PLAZA_R := 4.6
const PATH_R := 1.55
## Pontos por tile do canal B: 128 é a beira do cascalho, para dentro cresce.
const EDGE_SCALE := 25.0
## Conjuntos de um pátio (px a partir do meio do nó). O caminho entra pelos quatro lados e passa sob o torii e o caramanchão.
const SETS: Array[Array] = [
	[Vector3i(0, -30, Piece.PERGOLA), Vector3i(-124, 64, Piece.BIG_LANTERN), Vector3i(124, 64, Piece.BIG_LANTERN), Vector3i(150, -58, Piece.BONSAI), Vector3i(-150, -50, Piece.IKEBANA)],
	[Vector3i(0, 96, Piece.TORII), Vector3i(-116, 116, Piece.BIG_LANTERN), Vector3i(116, 116, Piece.BIG_LANTERN), Vector3i(-112, -36, Piece.ROCKS), Vector3i(-112, -30, Piece.RINGS), Vector3i(126, -40, Piece.PARASOL)],
	[Vector3i(0, -56, Piece.GLASSHOUSE), Vector3i(-192, -56, Piece.FENCE), Vector3i(192, -56, Piece.FENCE), Vector3i(-132, 60, Piece.TOPIARY), Vector3i(132, 60, Piece.TOPIARY)],
	[Vector3i(0, -20, Piece.ROCKS), Vector3i(0, -14, Piece.RINGS), Vector3i(-96, -134, Piece.FENCE), Vector3i(96, -134, Piece.FENCE), Vector3i(-140, 60, Piece.BIG_LANTERN), Vector3i(142, 34, Piece.PARASOL)],
	[Vector3i(0, 0, Piece.WEEPING), Vector3i(-20, 44, Piece.PETALS), Vector3i(110, 20, Piece.PETALS), Vector3i(-110, 6, Piece.PETALS), Vector3i(150, 66, Piece.PARASOL), Vector3i(-150, 74, Piece.STEPS)],
	[Vector3i(0, 214, Piece.BRIDGE), Vector3i(-192, 214, Piece.RIVER_W), Vector3i(192, 214, Piece.RIVER_E), Vector3i(-104, -40, Piece.ROCKS), Vector3i(-104, -34, Piece.RINGS), Vector3i(112, -50, Piece.IKEBANA), Vector3i(84, 120, Piece.BIG_LANTERN), Vector3i(-84, 120, Piece.BIG_LANTERN)],
	[Vector3i(0, -30, Piece.BASIN), Vector3i(-96, -88, Piece.FENCE), Vector3i(96, -88, Piece.FENCE), Vector3i(138, 34, Piece.IKEBANA), Vector3i(-130, 60, Piece.BIG_LANTERN), Vector3i(0, 60, Piece.STEPS)],
	[Vector3i(-104, -26, Piece.TOPIARY), Vector3i(104, -26, Piece.TOPIARY), Vector3i(0, -104, Piece.PERGOLA), Vector3i(-128, 82, Piece.BONSAI), Vector3i(130, 84, Piece.IKEBANA)],
]
## A chegada, em volta de (0, 0): o meio fica livre.
const START: Array[Vector3i] = [
	Vector3i(0, -206, Piece.TORII), Vector3i(-118, -190, Piece.BIG_LANTERN), Vector3i(118, -190, Piece.BIG_LANTERN),
	Vector3i(-176, -84, Piece.ROCKS), Vector3i(-176, -78, Piece.RINGS), Vector3i(262, -110, Piece.WEEPING), Vector3i(240, -80, Piece.PETALS),
	Vector3i(-170, 134, Piece.PARASOL), Vector3i(172, 140, Piece.BONSAI),
]
## Bases sólidas: peça, x e y relativos ao pé, raio. Só o que tem pé de verdade; lanterna, cerca e vaso não seguram ninguém
## para as rotas ficarem como eram.
const BASES: Array[Vector4] = [
	Vector4(Piece.TORII, -64, -2, 9), Vector4(Piece.TORII, 60, -2, 9),
	Vector4(Piece.PERGOLA, -74, 0, 8), Vector4(Piece.PERGOLA, 74, 0, 8),
	Vector4(Piece.GLASSHOUSE, -72, -8, 16), Vector4(Piece.GLASSHOUSE, -44, -8, 16), Vector4(Piece.GLASSHOUSE, -16, -8, 16), Vector4(Piece.GLASSHOUSE, 14, -8, 16),
	Vector4(Piece.GLASSHOUSE, 44, -8, 16), Vector4(Piece.GLASSHOUSE, 72, -8, 16),
	Vector4(Piece.ROCKS, -36, 2, 14), Vector4(Piece.ROCKS, -8, -4, 16), Vector4(Piece.ROCKS, 28, 0, 16),
	Vector4(Piece.BASIN, -10, -2, 16), Vector4(Piece.BASIN, 14, -2, 16),
	Vector4(Piece.TOPIARY, -12, -2, 14), Vector4(Piece.TOPIARY, 12, -2, 14),
	Vector4(Piece.WEEPING, 0, 0, 13),
]
const NEAR: Array[Vector2i] = [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1)]
const CACHE_MAX := 192
const WARM_ROWS := 3


class Plot:
	extends SafariLayout.Chunk
	var azaleas: Array[Vector3i] = [] ## x, y do pé e o tile (tx + ty * N): quem cura (ClearingMap carimba no MapFx)
	var ways: Array[PackedVector2Array] = [] ## alamedas que passam perto, em tiles
	var nodes: Array[Vector2i] = [] ## pátios perto, em tiles


static var _cache: Dictionary = {}
static var _nodes: Dictionary = {} ## região -> Vector3i(tile x, tile y, conjunto ou -1)
static var _ways: Dictionary = {} ## (região x, região y, 0 leste ou 1 sul) -> PackedVector2Array
static var _theme: SiteTheme
static var _sheet: PlotSheet


static func begin() -> void:
	if _sheet == null:
		_sheet = PlotSheet.new(ART, Piece.BRIDGE, Piece.END, SOFT, [LANTERN, SHRUB])
	_sheet.reset()
	if _theme == null:
		_theme = SiteTheme.of(SITE)
	Specials.ensure()


static func chunk(cx: int, cy: int) -> Plot:
	var c := _entry(cx, cy)
	while c.done < N * 2:
		_advance(c, cx * N, cy * N)
	return c


## Adianta o pedaço; true quando está pronto. O ClearingMap chama por etapa para não estourar o quadro: primeiro o terreno, os
## nós e as alamedas que chegam até aqui, um por vez, depois WARM_ROWS filas.
static func warm(cx: int, cy: int) -> bool:
	var c := _entry(cx, cy)
	if c.done == 0 and not _net_step(cx * N, cy * N):
		return false
	for i in WARM_ROWS:
		if c.done < N * 2:
			_advance(c, cx * N, cy * N)
	return c.done == N * 2


static func _entry(cx: int, cy: int) -> Plot:
	var key := Vector2i(cx, cy)
	var got: Plot = _cache.get(key)
	if got != null:
		return got
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	if _ways.size() > 600:
		_ways.clear()
		_nodes.clear()
	var c := Plot.new()
	c.trail.resize(N * N)
	c.land.resize(N * N)
	c.tall.resize(N * N)
	c.rows.resize(N + 1)
	_cache[key] = c
	return c


static func _advance(c: Plot, tx0: int, ty0: int) -> void:
	if c.done == 0:
		_gather(c, tx0, ty0)
	if c.done < N:
		_fields(c, tx0, ty0, c.done)
	else:
		_fill(c, tx0, ty0, c.done - N)
	c.done += 1


# ---------------------------------------------------------------- o que já era do mapa

## Azaleia, lanterna ou bambu do tile, no ponto de sempre (as regras e os sorteios de SceneryDeco.tile): x, y do pé e a célula de
## SceneryDeco; z = -1 quando não há. tools/check_celadon_layout.gd confere contra SceneryDeco.
static func relic(tx: int, ty: int) -> Vector3i:
	const NONE := Vector3i(0, 0, -1)
	var cell := -1
	var salt := 0
	if PmdHash.unit(tx, ty, 1006) < _theme.deco_lantern:
		cell = SceneryCells.LANTERN
		salt = 22
	elif PmdHash.unit(tx, ty, 1007) < _theme.deco_azalea:
		cell = SceneryCells.AZALEA
		salt = 23
	elif PmdHash.unit(tx, ty, 1008) < _theme.deco_bamboo:
		cell = SceneryCells.BAMBOO
		salt = 24
	if cell < 0 or Vector2(tx, ty).length() < 8.5:
		return NONE
	if Gen.terrain(tx, ty) != Gen.FLOOR or Gen.is_tree(tx, ty) or Gen.terrain(tx, ty - 1) == Gen.WALL:
		return NONE
	if PmdHash.unit(tx, ty, 1005) < _theme.deco_iris and by_water(tx, ty) != Vector2i.ZERO:
		return NONE
	if Gen._fbm(float(tx * 16 + 8) / 96.0, float(ty * 16 + 8) / 96.0, Gen.SEED + 303) > 0.64:
		return NONE
	var ox := 6 + int(PmdHash.unit(tx, ty, 970 + salt) * 20.0)
	var oy := 10 + int(PmdHash.unit(tx, ty, 980 + salt) * 20.0)
	return Vector3i(tx * Gen.TILE + (ox & ~1), ty * Gen.TILE + (oy & ~1), cell)


const SceneryCells := preload("res://scripts/scenery_deco.gd")


## Lado da água vizinha ao tile, ou zero.
static func by_water(tx: int, ty: int) -> Vector2i:
	for b: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if Gen.terrain(tx + b.x, ty + b.y) == Gen.LIQUID:
			return b
	return Vector2i.ZERO


# ---------------------------------------------------------------- pátios e alamedas

static func _region(t: int) -> int:
	return floori((t + REGION / 2) / float(REGION))


## Pátio da região: o primeiro de catorze lugares sorteados onde o conjunto dela cabe (nos dez
## primeiros, também sem árvore nem bambu no cascalho); sem lugar, o último serve só de encruzilhada.
static func node(rx: int, ry: int) -> Vector3i:
	var key := Vector2i(rx, ry)
	if _nodes.has(key):
		return _nodes[key]
	var out := Vector3i(0, 0, -1)
	if key != Vector2i.ZERO:
		# Vizinhos nunca repetem o conjunto: a tabela anda 3 por coluna e 2 por fila, com um deslocamento por faixa.
		var kind := posmod(rx * 3 + ry * 2 + int(PmdHash.unit(ry, 7, 6101) * 2.0), SETS.size())
		var found := false
		for k in 14:
			var at := Vector2i(rx * REGION - 6 + int(PmdHash.unit(rx, ry, 6110 + k) * 12.0), ry * REGION - 5 + int(PmdHash.unit(rx, ry, 6140 + k) * 10.0))
			if Gen.terrain(at.x, at.y) == Gen.FLOOR:
				out = Vector3i(at.x, at.y, -1)
			if _open_cross(at) and (k > 9 or _bare(at)) and _fits(_px(at, SETS[kind][0]), (SETS[kind][0] as Vector3i).z):
				out = Vector3i(at.x, at.y, kind)
				found = true
				break
		if not found and out == Vector3i(0, 0, -1):
			out = Vector3i(rx * REGION, ry * REGION, -2) # nem chão: a malha pula
	_nodes[key] = out
	return out


static func _bare(at: Vector2i) -> bool:
	for y in range(at.y - 4, at.y + 6): # a copa de quem está logo ao sul também cobre o pátio
		for x in range(at.x - 4, at.x + 5):
			if Vector2i(x, y).distance_squared_to(at) < 26 and (Gen.is_tree(x, y) or relic(x, y).z == SceneryCells.BAMBOO):
				return false
	return true


static func _px(at: Vector2i, p: Vector3i) -> Vector2i:
	return Vector2i(at.x * 32 + 16 + p.x, at.y * 32 + 16 + p.y)


static func _open_cross(at: Vector2i) -> bool:
	for d in range(-4, 5):
		if Gen.terrain(at.x + d, at.y) != Gen.FLOOR or Gen.terrain(at.x, at.y + d) != Gen.FLOOR or Gen.is_tree(at.x + d, at.y) or Gen.is_tree(at.x, at.y + d):
			return false
	return true


## A peça só entra em chão aberto, sem árvore, altar, baú, azaleia, lanterna nem bambu no pé.
static func _fits(at: Vector2i, id: int) -> bool:
	var tx := at.x >> 5
	var ty := (at.y - 4) >> 5
	var wide := 1 if id in [Piece.BIG_LANTERN, Piece.IKEBANA, Piece.BONSAI, Piece.PARASOL] else 2
	for y in range(ty - 1, ty + 2):
		for x in range(tx - wide, tx + wide + 1):
			if Gen.terrain(x, y) != Gen.FLOOR or Gen.is_tree(x, y) or Gen.special_at(x, y) >= 0 or Gen.chest_at(x, y, 4.0) >= 0 or relic(x, y).z >= 0:
				return false
	return true


## Alameda da região para a do leste (`side` 0) ou a do sul (1), em tiles; vazia quando não há.
static func way(rx: int, ry: int, side: int) -> PackedVector2Array:
	var key := Vector3i(rx, ry, side)
	if _ways.has(key):
		return _ways[key]
	var out := PackedVector2Array()
	var a := node(rx, ry)
	var b := node(rx + 1 - side, ry + side)
	if a.z > -2 and b.z > -2 and (PmdHash.unit(rx, ry, 6130 + side) < 0.86 or a == Vector3i(0, 0, -1) or b == Vector3i(0, 0, -1)):
		out = _solve(Vector2i(a.x, a.y), Vector2i(b.x, b.y), side == 1)
	_ways[key] = out
	return out


static func _span(rx: int, ry: int, side: int) -> Rect2i:
	var a := node(rx, ry)
	var b := node(rx + 1 - side, ry + side)
	return Rect2i(mini(a.x, b.x), mini(a.y, b.y), absi(a.x - b.x) + 1, absi(a.y - b.y) + 1).grow(6)


static func _solve(a: Vector2i, b: Vector2i, down: bool) -> PackedVector2Array:
	var area := Rect2i(mini(a.x, b.x), mini(a.y, b.y), absi(a.x - b.x) + 1, absi(a.y - b.y) + 1).grow(6)
	var grid := AStarGrid2D.new()
	grid.region = area
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if Gen.terrain(x, y) != Gen.FLOOR:
				# Um tile de folga: a beira do cascalho não encosta na cerca-viva nem no lago quando há por onde desviar.
				grid.set_point_solid(Vector2i(x, y))
				for q: Vector2i in [Vector2i(x - 1, y), Vector2i(x + 1, y), Vector2i(x, y - 1), Vector2i(x, y + 1)]:
					if area.has_point(q):
						grid.set_point_weight_scale(q, 7.0)
			elif Gen.is_tree(x, y):
				grid.set_point_solid(Vector2i(x, y))
			elif relic(x, y).z == SceneryCells.BAMBOO or Gen.is_tree(x - 1, y) or Gen.is_tree(x + 1, y) or Gen.is_tree(x, y + 1):
				grid.set_point_weight_scale(Vector2i(x, y), 9.0)
			elif grid.get_point_weight_scale(Vector2i(x, y)) < 2.0:
				grid.set_point_weight_scale(Vector2i(x, y), 1.0 + 1.6 * Gen._noise(x / 5.0, y / 5.0, 6140))
	# Sai e chega em linha reta pelo lado do vizinho, para passar no meio do torii e do caramanchão.
	var step := Vector2i(0, 5) if down else Vector2i(5, 0)
	var from := a + step if _clear(grid, a, step) else a
	var to := b - step if _clear(grid, b, -step) else b
	var raw := grid.get_point_path(from, to)
	if raw.is_empty():
		return raw
	var line := PackedVector2Array([Vector2(a)])
	line.append_array(raw)
	line.append(Vector2(b))
	var out := PackedVector2Array()
	for i in line.size() - 1:
		var d := line[i].distance_to(line[i + 1])
		for k in maxi(1, roundi(d * 2.0)):
			out.append(line[i].lerp(line[i + 1], float(k) / maxi(1, roundi(d * 2.0))))
	out.append(Vector2(b))
	# Média móvel: os degraus da grade viram curva.
	for turn in 3:
		var was := out.duplicate()
		for i in range(2, out.size() - 2):
			out[i] = (was[i - 2] + was[i - 1] + was[i] + was[i + 1] + was[i + 2]) * 0.2
	return out


static func _clear(grid: AStarGrid2D, from: Vector2i, step: Vector2i) -> bool:
	for k in range(0, 6):
		var q := from + step * k / 5
		if not grid.is_in_boundsv(q) or grid.is_point_solid(q):
			return false
	return true


## Um passo do que as alamedas em volta do pedaço precisam; true quando está tudo no cache.
static func _net_step(tx0: int, ty0: int) -> bool:
	for ry in range(_region(ty0) - 1, _region(ty0 + N - 1) + 2):
		for rx in range(_region(tx0) - 1, _region(tx0 + N - 1) + 2):
			if not _nodes.has(Vector2i(rx, ry)):
				if _grow(Rect2i(rx * REGION - 12, ry * REGION - 11, 24, 22)):
					node(rx, ry)
				return false
			for side in 2:
				if _ways.has(Vector3i(rx, ry, side)):
					continue
				if not _nodes.has(Vector2i(rx + 1 - side, ry + side)):
					var r := Vector2i(rx + 1 - side, ry + side)
					if _grow(Rect2i(r.x * REGION - 12, r.y * REGION - 11, 24, 22)):
						node(r.x, r.y)
				elif _grow(_span(rx, ry, side)):
					way(rx, ry, side)
				return false
	return true


## Gera um pedaço de terreno que falte na área; true quando não falta nenhum.
static func _grow(area: Rect2i) -> bool:
	for cy in range(area.position.y >> 4, ((area.end.y - 1) >> 4) + 1):
		for cx in range(area.position.x >> 4, ((area.end.x - 1) >> 4) + 1):
			if not Gen.has_chunk(cx, cy):
				Gen.ensure_chunk(cx, cy)
				return false
	return true


# ---------------------------------------------------------------- pedaço

static func _gather(c: Plot, tx0: int, ty0: int) -> void:
	var room := Rect2i(tx0 * 32 - 128, ty0 * 32 - 128, N * 32 + 256, N * 32 + 256)
	var near := Rect2(tx0 - 5, ty0 - 5, N + 10, N + 10)
	for ry in range(_region(ty0) - 1, _region(ty0 + N - 1) + 2):
		for rx in range(_region(tx0) - 1, _region(tx0 + N - 1) + 2):
			var n := node(rx, ry)
			if n.z >= 0:
				c.nodes.append(Vector2i(n.x, n.y))
			var kit: Array = START if rx == 0 and ry == 0 else (SETS[n.z] if n.z >= 0 else [])
			for i in kit.size():
				var p: Vector3i = kit[i]
				var at := _px(Vector2i(n.x, n.y), p) if n.z >= 0 else Vector2i(p.x, p.y)
				if room.has_point(at) and ((i == 0 and n.z >= 0) or _fits(at, p.z)):
					c.pieces.append(Vector3i(at.x, at.y, p.z))
			for side in 2:
				var line := way(rx, ry, side)
				var part := PackedVector2Array()
				for q in line:
					if near.has_point(q):
						part.append(q)
				if not part.is_empty():
					c.ways.append(part)


## Ambiente do tile: -1 jardim de musgo com bordos, 0 gramado, 1 bosque de cerejeira. Segue o campo dos bosques de WorldGen.
static func land_at(tx: int, ty: int) -> float:
	var grove := clampf((Gen._fbm(tx / 10.0, ty / 10.0, Gen.SEED + 505) - 0.53) / 0.10, 0.0, 1.0)
	return grove if Gen._noise(tx / 27.0, ty / 27.0, 6201) > 0.46 else -grove


static func _fields(c: Plot, tx0: int, ty0: int, j: int) -> void:
	for i in N:
		var tx := tx0 + i
		var ty := ty0 + j
		var k := j * N + i
		var at := Vector2(tx, ty)
		var edge := 8.4 - at.length()
		for n in c.nodes:
			edge = maxf(edge, PLAZA_R - Vector2(n).distance_to(at) * (1.0 if absi(n.x - tx) > absi(n.y - ty) else 1.08))
		var best := 64.0
		for w in c.ways:
			for q in w:
				best = minf(best, q.distance_squared_to(at))
		edge = maxf(edge, PATH_R - sqrt(best))
		c.trail[k] = clampi(int(128.5 + edge * EDGE_SCALE), 0, 255)
		var land := land_at(tx, ty)
		c.land[k] = 128 + int(land * 127.0)
		# Canteiros: manchas largas no gramado e uma faixa que acompanha trechos da beira do cascalho.
		var v := (Gen._fbm(tx / 7.0, ty / 6.0, 6202) - 0.672) * 5.0 + 0.5
		v -= absf(land) * 0.35
		if edge > -1.75 and edge < -0.35 and Gen._noise(tx / 4.0, ty / 4.0, 6203) > 0.55:
			v = maxf(v, 0.8)
		if edge > -0.35:
			v = 0.0
		c.tall[k] = int(clampf(v, 0.0, 1.0) * 255.0)
	if j < N - 1:
		return
	for p in c.pieces: # nada de canteiro em cima do pé dos marcos
		for y in range(floori((p.y - 40) / 32.0), floori((p.y + 24) / 32.0) + 1):
			for x in range(floori((p.x - 88) / 32.0), floori((p.x + 88) / 32.0) + 1):
				if x >= tx0 and y >= ty0 and x < tx0 + N and y < ty0 + N:
					c.tall[(y - ty0) * N + x - tx0] = 0


static func _fill(c: Plot, tx0: int, ty0: int, j: int) -> void:
	var row: Array[Vector3] = []
	for i in N:
		var tx := tx0 + i
		var ty := ty0 + j
		var k := j * N + i
		_tile(tx, ty, c, k, row)
	for p in c.pieces:
		# Peça de chão sai três filas antes: nada em volta dela fica por baixo.
		var line := (p.y >> 5) - (3 if p.z >= Piece.BRIDGE else 0)
		if p.x >> 5 >= tx0 and p.x >> 5 < tx0 + N and line == ty0 + j:
			row.append(Vector3(p.x, p.y, p.z))
			for b in BASES:
				if int(b.x) == p.z:
					c.bases.append(Vector3(p.x + b.y, p.y + b.z, b.w))
	_sheet.pack(c, j, row)


## Desenho da árvore de WorldGen no tile; `land` como em Chunk.land.
static func tree_kind(tx: int, ty: int, land: int) -> int:
	var k := PmdHash.unit(tx, ty, 6301)
	if land > 168:
		return Piece.SAKURA if k < 0.46 else (Piece.SAKURA_B if k < 0.76 else Piece.SAKURA_WHITE)
	if land < 88:
		return Piece.MAPLE_GREEN if k < 0.42 else (Piece.MAPLE if k < 0.72 else Piece.NIWAKI)
	return Piece.NIWAKI if k < 0.34 else (Piece.MAPLE_GREEN if k < 0.56 else (Piece.SAKURA_WHITE if k < 0.74 else (Piece.SAKURA if k < 0.88 else Piece.WEEPING)))


static func _put(out: Array[Vector3], tx: int, ty: int, salt: int, cell: int) -> void:
	out.append(Vector3(tx * 32 + 4 + int(PmdHash.unit(tx, ty, salt) * 13.0) * 2, ty * 32 + 8 + int(PmdHash.unit(tx, ty, salt + 1) * 12.0) * 2, cell))


## Peças de um tile, pé em px de mundo na grade de 2 px.
static func _tile(tx: int, ty: int, c: Plot, k: int, out: Array[Vector3]) -> void:
	var kind := Gen.terrain(tx, ty)
	var roll := PmdHash.unit(tx, ty, 6302)
	var x := tx * 32
	var y := ty * 32
	if kind == Gen.LIQUID:
		# Íris com o pé na água, em moitas ao longo da margem.
		for b: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0)]:
			if Gen.terrain(tx + b.x, ty + b.y) == Gen.FLOOR and roll < (Gen._noise(tx / 3.0, ty / 3.0, 6303) - 0.36) * 1.5:
				out.append(Vector3(x + 16 + b.x * 6, y + 20 + b.y * 6, SHORE if roll < 0.2 else LUSH))
				return
		return
	if kind != Gen.FLOOR:
		return
	var land := int(c.land[k])
	if Gen.is_tree(tx, ty):
		out.append(Vector3(x + 16, y + 28, tree_kind(tx, ty, land)))
		return
	var old := relic(tx, ty)
	if old.z >= 0:
		if old.z == SceneryCells.AZALEA:
			c.azaleas.append(Vector3i(old.x, old.y, k))
			out.append(Vector3(old.x, old.y, AZALEA + int(roll * 3.0)))
		elif old.z == SceneryCells.LANTERN:
			out.append(Vector3(old.x, old.y, LANTERN))
		else:
			out.append(Vector3(old.x, old.y, Piece.BAMBOO if roll < 0.5 else Piece.BAMBOO_B))
		return
	var bank := by_water(tx, ty)
	if bank != Vector2i.ZERO:
		if roll < _theme.deco_iris:
			out.append(Vector3(x + 16 + bank.x * 4, y + 22 + bank.y * 4, IRIS + int(roll * 40.0) % 2 if roll < 0.24 else (HOSTA if roll < 0.40 else COBBLES)))
		return
	var edge := (int(c.trail[k]) - 128) / EDGE_SCALE
	if edge > -0.3:
		return
	# Uma azaleia tem espaço em volta: nenhuma planta alta encosta nela.
	for b: Vector2i in NEAR:
		if relic(tx + b.x, ty + b.y).z == SceneryCells.AZALEA:
			return
	var tall := int(c.tall[k])
	if tall > 90:
		_bed(tx, ty, tall, edge > -1.8, out)
		return
	if Gen.terrain(tx, ty - 1) == Gen.WALL:
		if roll < 0.35:
			_put(out, tx, ty, 6310, HOSTA + int(roll * 20.0) % 2)
		return
	if land < 88: # jardim de musgo: samambaia, pedra com musgo e brotos
		if roll < 0.30:
			_put(out, tx, ty, 6310, HOSTA + int(roll * 60.0) % 2 if roll < 0.12 else (MOUND if roll < 0.20 else TUFT))
		return
	if roll < 0.16:
		_put(out, tx, ty, 6310, TUFT + int(roll * 100.0) % 2)
	elif roll < 0.21:
		_put(out, tx, ty, 6310, GRASS + int(roll * 100.0) % 2)
	elif roll < 0.235 and land < 168:
		_put(out, tx, ty, 6310, DAISY + int(roll * 400.0) % 2)
	elif roll < 0.243:
		_put(out, tx, ty, 6310, COBBLES)
	elif roll < 0.252:
		_put(out, tx, ty, 6310, SHRUB)


## Canteiro: a espécie muda em manchas largas; cada touceira tem dois tiles de largura e as fiadas se cruzam.
static func _bed(tx: int, ty: int, tall: int, border: bool, out: Array[Vector3]) -> void:
	var pick := Gen._noise(tx / 9.0, ty / 8.0, 6320)
	for n in 2:
		if tall < 170 and tall < 90 + int(PmdHash.unit(tx, ty, 6330 + n) * 80.0):
			continue
		var r := PmdHash.unit(tx, ty, 6340 + n)
		var cell := GRASS
		if border:
			cell = HYDRANGEA if pick < 0.36 else (DAISY if pick < 0.52 else (SHRUB if pick < 0.62 else IRIS))
		else:
			cell = GRASS if pick < 0.34 else (SAGE if pick < 0.47 else (PLUME if pick < 0.56 else (HYDRANGEA if pick < 0.68 else IRIS)))
		if r > 0.80 and cell != SHRUB:
			cell = LUSH
		elif cell != PLUME and cell != SHRUB:
			cell += int(r * 40.0) % 2
		if cell == SHRUB and n == 1:
			return
		var ox := int(PmdHash.unit(tx, ty, 6350 + n) * 15.0) * 2
		var oy := n * 16 + 6 + int(PmdHash.unit(tx, ty, 6360 + n) * 7.0) * 2
		out.append(Vector3(tx * 32 + ox, ty * 32 + oy, cell))


# ---------------------------------------------------------------- profundidade

static func stamp_depth(cx: int, cy: int, depth: Image) -> void:
	while not stamp_step(cx, cy, depth):
		pass


static func stamp_step(cx: int, cy: int, depth: Image) -> bool:
	return _sheet.stamp_step(chunk, cx, cy, depth)
