class_name FuchsiaLayout
extends RefCounted

## Desenho da aldeia do Koga, a horda do Ginásio de Fuchsia (plano 2026-12-28-fuchsia-visual). Só arte e a base fina dos marcos:
## o terreno e o musgo que deixa lento ficam nos mesmos tiles e pontos de antes (`moss`).
## O mapa é uma malha de nós, um a cada REGION tiles: cada nó é um terreiro de terra batida com um conjunto (SETS), e passarelas
## de tábua, sempre em ângulo reto, ligam um ao outro contornando pântano, paliçada e musgo. Fora delas: brejo com capim, junco na
## margem do pântano e a mata, que cresce dentro da paliçada (ali já era sólido) e em algumas árvores soltas.
## Tudo é função pura do lugar (WorldGen.SEED), por pedaço, num cache, e entra no ClearingMap como a Zona Safari e Celadon. Canais da
## textura de tiles, lidos por shaders/terrain_fuchsia.gdshaderinc: B = distância à beira do terreiro (128 na beira, EDGE_SCALE por
## tile), G = passarela × 64 (0 não há, 1 corre leste-oeste, 2 norte-sul, 3 esquina) + mata (0 a 63), A = musgo por perto.

const Gen := preload("res://scripts/world_gen.gd")
const ART := preload("res://assets/maps/fuchsia.png")
const DECO_SHADER := preload("res://shaders/scenery_deco_fuchsia.gdshader")
const Deco := preload("res://scripts/scenery_deco.gd")
const SITE := "fuchsia_gym"
const N := Gen.CHUNK
const STRIDE := PlotSheet.STRIDE
## Peças do atlas (tools/paint_fuchsia.gd). De HERBS em diante são de chão.
enum Piece { CYPRESS, CYPRESS_B, MANGROVE, SNAG, GATE, HOUSE, WORKSHOP, TOWER, TOAD, DUMMIES, TARGETS, LANTERN, NOBORI, BARRELS, TUBES, FENCE,
	DRYING = 40, STUMP, SHRINE, WELL, HERBS, HERBS_B, MATS, CREST, SLABS, LITTER, END }
## Plantas baixas; o musgo tem quatro desenhos, as outras com par vêm em duas variantes seguidas.
const MOSS := 16
const REED := 20
const SEDGE := 22
const FERN := 24
const CATTAIL := 26
const THORN := 28
const COBBLES := 30
const LOG := 31
const TOADSTOOL := 32
const SPRIG := 34
const HEMLOCK := 35
const LUSH := 36
const THROWN := 37
const STAKE := 38
const SHRUB := 39
const SOFT: Array[int] = [MOSS, MOSS + 1, MOSS + 2, MOSS + 3, REED, REED + 1, SEDGE, SEDGE + 1, FERN + 1, CATTAIL, CATTAIL + 1, HEMLOCK, LUSH]
const HARD: Array[int] = [STAKE, SHRUB]
const REGION := 24
const YARD := Vector2(6.4, 4.7) ## meio terreiro, em tiles
const START_R := 8.4
const EDGE_SCALE := 25.0
const FAR := 9 ## tiles que a passarela pode se afastar da linha entre os dois terreiros
## Conjuntos de um terreiro (px a partir do meio do nó). As passarelas chegam pelo meio dos quatro lados: a cruz fica livre.
const SETS: Array[Array] = [
	[Vector3i(-134, -58, Piece.HOUSE), Vector3i(132, -66, Piece.WELL), Vector3i(74, 60, Piece.LANTERN), Vector3i(158, 106, Piece.DRYING), Vector3i(-128, 104, Piece.SLABS)],
	[Vector3i(0, 122, Piece.GATE), Vector3i(0, -26, Piece.CREST), Vector3i(-146, 104, Piece.NOBORI), Vector3i(146, 104, Piece.NOBORI), Vector3i(-130, -76, Piece.SHRINE), Vector3i(122, -84, Piece.LANTERN)],
	[Vector3i(136, -58, Piece.WORKSHOP), Vector3i(-126, -62, Piece.BARRELS), Vector3i(-140, 98, Piece.TUBES), Vector3i(92, 90, Piece.LANTERN)],
	[Vector3i(-134, -60, Piece.DUMMIES), Vector3i(138, -64, Piece.TARGETS), Vector3i(0, 8, Piece.MATS), Vector3i(140, 96, Piece.STUMP), Vector3i(-92, 96, Piece.LANTERN)],
	[Vector3i(-124, -52, Piece.TOWER), Vector3i(136, -60, Piece.HOUSE), Vector3i(-136, 110, Piece.BARRELS), Vector3i(90, 92, Piece.LANTERN)],
	[Vector3i(-124, -62, Piece.HERBS), Vector3i(126, -62, Piece.HERBS_B), Vector3i(126, 92, Piece.HERBS), Vector3i(-126, 98, Piece.DRYING), Vector3i(74, 40, Piece.LANTERN)],
	[Vector3i(0, 2, Piece.TOAD), Vector3i(-122, 34, Piece.LANTERN), Vector3i(120, 34, Piece.LANTERN), Vector3i(-140, -78, Piece.NOBORI), Vector3i(140, -78, Piece.NOBORI), Vector3i(0, 66, Piece.SLABS)],
	[Vector3i(-136, -58, Piece.WORKSHOP), Vector3i(134, -64, Piece.TUBES), Vector3i(136, 96, Piece.SHRINE), Vector3i(-86, 92, Piece.LANTERN)],
]
## A chegada, em volta de (0, 0): o meio fica livre.
const START: Array[Vector3i] = [
	Vector3i(0, -212, Piece.GATE), Vector3i(-136, -204, Piece.NOBORI), Vector3i(136, -204, Piece.NOBORI), Vector3i(-214, -86, Piece.HOUSE),
	Vector3i(212, -88, Piece.TOWER), Vector3i(-176, 116, Piece.DUMMIES), Vector3i(186, 112, Piece.BARRELS), Vector3i(-104, -112, Piece.LANTERN), Vector3i(100, 190, Piece.LANTERN),
]
## Bases sólidas: peça, x e y relativos ao pé, raio. Só os marcos e o tronco das árvores soltas; barril, lanterna, estandarte, alvo,
## varal, boneco e toco não seguram ninguém, como antes.
const BASES: Array[Vector4] = [
	Vector4(Piece.GATE, -64, -2, 9), Vector4(Piece.GATE, 64, -2, 9),
	Vector4(Piece.HOUSE, -66, -10, 11), Vector4(Piece.HOUSE, -33, -10, 11), Vector4(Piece.HOUSE, 0, -10, 11), Vector4(Piece.HOUSE, 33, -10, 11), Vector4(Piece.HOUSE, 66, -10, 11),
	Vector4(Piece.WORKSHOP, -66, -8, 11), Vector4(Piece.WORKSHOP, -33, -8, 11), Vector4(Piece.WORKSHOP, 0, -8, 11), Vector4(Piece.WORKSHOP, 33, -8, 11), Vector4(Piece.WORKSHOP, 66, -8, 11),
	Vector4(Piece.TOWER, -38, 0, 9), Vector4(Piece.TOWER, 0, -4, 9), Vector4(Piece.TOWER, 38, 0, 9),
	Vector4(Piece.TOAD, -40, -4, 15), Vector4(Piece.TOAD, 0, -6, 15), Vector4(Piece.TOAD, 40, -4, 15),
	Vector4(Piece.WELL, -12, -4, 14), Vector4(Piece.WELL, 12, -4, 14),
	Vector4(Piece.SHRINE, 0, -2, 13),
	Vector4(Piece.CYPRESS, 0, 0, 10), Vector4(Piece.CYPRESS_B, 0, 0, 10), Vector4(Piece.MANGROVE, 0, 0, 12), Vector4(Piece.SNAG, 0, 0, 9),
]
const CACHE_MAX := 192
const WARM_ROWS := 3


class Plot:
	extends SafariLayout.Chunk
	var moss: Array[Vector3i] = [] ## x, y do pé e o tile (tx + ty * N): quem deixa lento (o ClearingMap carimba no MapFx)
	var nodes: Array[Vector3i] = [] ## terreiros perto, em tiles


static var _cache: Dictionary = {}
static var _nodes: Dictionary = {} ## região -> Vector3i(tile x, tile y, conjunto; -1 só encruzilhada, -2 não há)
static var _ways: Dictionary = {} ## (região x, região y, 0 leste ou 1 sul) -> Array[Vector4i]: retângulos de tiles x, y, w, h
static var _weeds: Dictionary = {} ## pedaço -> PackedByteArray (moss)
static var _theme: SiteTheme
static var _sheet: PlotSheet


static func begin() -> void:
	if _sheet == null:
		_sheet = PlotSheet.new(ART, Piece.HERBS, Piece.END, SOFT, HARD)
		_theme = SiteTheme.of(SITE)
	_sheet.reset()
	Specials.ensure()


static func chunk(cx: int, cy: int) -> Plot:
	var c := _entry(cx, cy)
	while c.done < N * 2:
		_advance(c, cx * N, cy * N)
	return c


## Adianta o pedaço; true quando está pronto (como CeladonLayout.warm).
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
		_weeds.clear()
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


# ---------------------------------------------------------------- o musgo que já era do mapa

## Quantos tufos de musgo o tile tem (0 a 2), pelas regras de SceneryDeco.tile e _moss. tools/check_fuchsia_layout.gd confere.
static func moss(tx: int, ty: int) -> int:
	var h := PmdHash.unit(tx, ty, 1010)
	if h >= Deco.MOSS_BED_P or Vector2(tx, ty).length() < 8.5 or Gen.terrain(tx, ty) != Gen.FLOOR:
		return 0
	var lone := h < _theme.deco_moss * 3.0 and h < _theme.deco_moss * (3.0 if by_swamp(tx, ty) != Vector2i.ZERO else 1.0)
	if not lone and Gen._fbm(tx / Deco.MOSS_BED_SCALE, ty / Deco.MOSS_BED_SCALE, Gen.SEED + 1013) <= _theme.deco_moss_bed:
		return 0
	if PmdHash.unit(tx, ty, 1009) < _theme.deco_barrel or Gen.terrain(tx, ty - 1) == Gen.WALL:
		return 0
	if Gen._fbm(float(tx * 16 + 8) / 96.0, float(ty * 16 + 8) / 96.0, Gen.SEED + 303) > 0.64:
		return 0
	return 1 if lone or PmdHash.unit(tx, ty, 1014) >= Deco.MOSS_BED_TWIN else 2


## `moss` guardado por pedaço: passarelas, terreiros e copas perguntam pelo mesmo tile muitas vezes.
static func weed(tx: int, ty: int) -> int:
	var key := Vector2i(tx >> 4, ty >> 4)
	if not _weeds.has(key):
		_weeds[key] = _weed_chunk(key)
	return (_weeds[key] as PackedByteArray)[(ty & 15) * N + (tx & 15)]


static func _weed_chunk(at: Vector2i) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(N * N)
	for k in N * N:
		out[k] = moss(at.x * N + k % N, at.y * N + k / N)
	return out


## Pé do tufo `k` do tile (SceneryDeco._add com os sais 26 e 37).
static func moss_foot(tx: int, ty: int, k: int) -> Vector2i:
	var salt := 26 if k == 0 else 37
	return Vector2i(tx * 32 + (6 + int(PmdHash.unit(tx, ty, 970 + salt) * 20.0) & ~1), ty * 32 + (10 + int(PmdHash.unit(tx, ty, 980 + salt) * 20.0) & ~1))


## Lado do pântano vizinho ao tile, ou zero.
static func by_swamp(tx: int, ty: int) -> Vector2i:
	for b: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if Gen.terrain(tx + b.x, ty + b.y) == Gen.LIQUID:
			return b
	return Vector2i.ZERO


# ---------------------------------------------------------------- terreiros e passarelas

static func _region(t: int) -> int:
	return floori((t + REGION / 2) / float(REGION))


## Terreiro da região: de catorze lugares sorteados, o de menos musgo onde a cruz do meio é chão e a peça principal cabe.
static func node(rx: int, ry: int) -> Vector3i:
	var key := Vector2i(rx, ry)
	if _nodes.has(key):
		return _nodes[key]
	var out := Vector3i(rx * REGION, ry * REGION, -2)
	if key == Vector2i.ZERO:
		out = Vector3i(0, 0, -1)
	else:
		var kind := posmod(rx * 3 + ry * 2 + int(PmdHash.unit(ry, 7, 7101) * 2.0), SETS.size())
		var least := 99
		for k in 14:
			var at := Vector2i(rx * REGION - 5 + int(PmdHash.unit(rx, ry, 7110 + k) * 10.0), ry * REGION - 5 + int(PmdHash.unit(rx, ry, 7140 + k) * 10.0))
			if not _open_cross(at):
				continue
			var fit := _fits(_px(at, SETS[kind][0]), (SETS[kind][0] as Vector3i).z)
			var weeds := 0 if fit else 40
			for y in range(at.y - 4, at.y + 5):
				if weeds >= least:
					break
				for x in range(at.x - 6, at.x + 7):
					weeds += weed(x, y) + (2 if Gen.terrain(x, y) != Gen.FLOOR else 0)
			if weeds < least:
				least = weeds
				out = Vector3i(at.x, at.y, kind if fit else -1)
			if least == 0:
				break
	_nodes[key] = out
	return out


static func _px(at: Vector2i, p: Vector3i) -> Vector2i:
	return Vector2i(at.x * 32 + 16 + p.x, at.y * 32 + 16 + p.y)


static func _open_cross(at: Vector2i) -> bool:
	for d in range(-5, 6):
		if Gen.terrain(at.x + d, at.y) != Gen.FLOOR or Gen.terrain(at.x, at.y + d) != Gen.FLOOR:
			return false
	return true


## A peça só entra em chão aberto, sem altar, baú nem musgo no pé.
static func _fits(at: Vector2i, id: int) -> bool:
	var tx := at.x >> 5
	var ty := (at.y - 4) >> 5
	var wide := 1 if id in [Piece.LANTERN, Piece.SHRINE, Piece.STUMP, Piece.WELL, Piece.SNAG] else 2
	for y in range(ty - 1, ty + 2):
		for x in range(tx - wide, tx + wide + 1):
			if Gen.terrain(x, y) != Gen.FLOOR or Gen.special_at(x, y) >= 0 or Gen.chest_at(x, y, 4.0) >= 0 or weed(x, y) > 0:
				return false
	if wide == 2 and id < Piece.HERBS: # musgo escondido atrás do telhado
		for x in range(tx - 1, tx + 2):
			if weed(x, ty - 2) > 0:
				return false
	return true


## Passarela da região para a do leste (`side` 0) ou a do sul (1): retângulos de 3 tiles de largura; vazia quando não há.
static func way(rx: int, ry: int, side: int) -> Array[Vector4i]:
	var key := Vector3i(rx, ry, side)
	if _ways.has(key):
		return _ways[key]
	var out: Array[Vector4i] = []
	var a := node(rx, ry)
	var b := node(rx + 1 - side, ry + side)
	if a.z > -2 and b.z > -2:
		out = _solve(Vector2i(a.x, a.y), Vector2i(b.x, b.y), side == 1, key.x == 0 and key.y == 0, rx + 1 - side == 0 and ry + side == 0)
	_ways[key] = out
	return out


static func _span(rx: int, ry: int, side: int) -> Rect2i:
	var a := node(rx, ry)
	var b := node(rx + 1 - side, ry + side)
	return Rect2i(mini(a.x, b.x), mini(a.y, b.y), absi(a.x - b.x) + 1, absi(a.y - b.y) + 1).grow(FAR + 2)


## A melhor linha quebrada: sai reto do terreiro, dobra em `m1`, corre na pista `lane`, dobra em `m2` e chega reto. O custo de cada
## trecho sai de uma tabela de somas (chão fechado, altar e baú proíbem; musgo pesa).
static func _solve(a: Vector2i, b: Vector2i, down: bool, from_start: bool, to_start: bool) -> Array[Vector4i]:
	var area := Rect2i(mini(a.x, b.x), mini(a.y, b.y), absi(a.x - b.x) + 1, absi(a.y - b.y) + 1).grow(FAR + 2)
	var w := area.size.x + 1
	var sums := PackedInt32Array()
	sums.resize(w * (area.size.y + 1))
	for y in area.size.y:
		var run := 0
		for x in area.size.x:
			var tx := area.position.x + x
			var ty := area.position.y + y
			run += 1000 if Gen.terrain(tx, ty) != Gen.FLOOR else 30 * weed(tx, ty)
			sums[(y + 1) * w + x + 1] = sums[y * w + x + 1] + run
	var best := 999
	var pick := PackedInt32Array()
	# Em coordenadas de "ao longo" e "de través": u anda de a para b, v é o outro eixo.
	var ua := a.y if down else a.x
	var ub := b.y if down else b.x
	var va := a.x if down else a.y
	var vb := b.x if down else b.y
	var gap := (int(YARD.y) if down else int(YARD.x)) + 2
	var out_a := 11 if from_start else gap # a chegada é redonda e maior
	var out_b := 11 if to_start else gap
	var from := mini(va, vb) - FAR
	for i in range(-2, absi(va - vb) + FAR * 2 + 1): # primeiro as pistas dos dois terreiros: o melhor custo cedo poda o resto
		var lane := va if i == -2 else (vb if i == -1 else from + i)
		var side_a := absi(lane - va)
		var side_b := absi(lane - vb)
		if side_a == 1 or side_a == 2 or side_b == 1 or side_b == 2: # degrau menor que a largura fica torto
			continue
		var base := (side_a + side_b) * 2 + (6 if side_a > 0 else 0) + (6 if side_b > 0 else 0)
		if base >= best:
			continue
		for m1 in range(ua + out_a, ub - out_b, 1 if side_a > 0 else 99):
			var head := base + _cost(sums, w, area, ua, m1, va, va, down) + _cost(sums, w, area, m1, m1, va, lane, down)
			if head >= best:
				continue
			for m2 in range(ub - out_b, m1 + (3 if side_a > 0 and side_b > 0 else -1), -1 if side_b > 0 else -99):
				var cost := head + _cost(sums, w, area, m1, m2, lane, lane, down)
				if cost < best:
					cost += _cost(sums, w, area, m2, m2, lane, vb, down) + _cost(sums, w, area, m2, ub, vb, vb, down)
				if cost < best:
					best = cost
					pick = PackedInt32Array([m1, m2, lane])
				if cost == base:
					break
			if best == base:
				break
	var out: Array[Vector4i] = []
	if pick.is_empty():
		return out
	for leg: Array in [[ua, pick[0], va, va], [pick[0], pick[0], va, pick[2]], [pick[0], pick[1], pick[2], pick[2]], [pick[1], pick[1], pick[2], vb], [pick[1], ub, vb, vb]]:
		if leg[0] == leg[1] and leg[2] == leg[3]:
			continue
		var r := _leg(leg[0], leg[1], leg[2], leg[3], down)
		out.append(Vector4i(r.position.x, r.position.y, r.size.x, r.size.y))
	return out


static func _leg(u0: int, u1: int, v0: int, v1: int, down: bool) -> Rect2i:
	var p := Vector2i(mini(u0, u1), mini(v0, v1))
	var s := Vector2i(absi(u1 - u0) + 1, absi(v1 - v0) + 1)
	return Rect2i(Vector2i(p.y, p.x), Vector2i(s.y, s.x)).grow(1) if down else Rect2i(p, s).grow(1)


static func _cost(sums: PackedInt32Array, w: int, area: Rect2i, u0: int, u1: int, v0: int, v1: int, down: bool) -> int:
	if u0 == u1 and v0 == v1:
		return 0
	var r := _leg(u0, u1, v0, v1, down)
	r.position -= area.position
	return sums[r.end.y * w + r.end.x] - sums[r.position.y * w + r.end.x] - sums[r.end.y * w + r.position.x] + sums[r.position.y * w + r.position.x]


## Um passo do que as passarelas em volta do pedaço precisam; true quando está tudo no cache.
static func _net_step(tx0: int, ty0: int) -> bool:
	for ry in range(_region(ty0) - 1, _region(ty0 + N - 1) + 2):
		for rx in range(_region(tx0) - 1, _region(tx0 + N - 1) + 2):
			if not _nodes.has(Vector2i(rx, ry)):
				if _grow(Rect2i(rx * REGION - 14, ry * REGION - 12, 28, 24)):
					node(rx, ry)
				return false
			for side in 2:
				if _ways.has(Vector3i(rx, ry, side)):
					continue
				var r := Vector2i(rx + 1 - side, ry + side)
				if not _nodes.has(r):
					if _grow(Rect2i(r.x * REGION - 14, r.y * REGION - 12, 28, 24)):
						node(r.x, r.y)
				elif _grow(_span(rx, ry, side)):
					way(rx, ry, side)
				return false
	return true


## Gera um pedaço de terreno ou de musgo que falte na área; true quando não falta nenhum.
static func _grow(area: Rect2i) -> bool:
	for cy in range(area.position.y >> 4, ((area.end.y - 1) >> 4) + 1):
		for cx in range(area.position.x >> 4, ((area.end.x - 1) >> 4) + 1):
			if not Gen.has_chunk(cx, cy):
				Gen.ensure_chunk(cx, cy)
				return false
			if not _weeds.has(Vector2i(cx, cy)):
				weed(cx * N, cy * N)
				return false
	return true


# ---------------------------------------------------------------- pedaço

static func _gather(c: Plot, tx0: int, ty0: int) -> void:
	var room := Rect2i(tx0 * 32 - 128, ty0 * 32 - 128, N * 32 + 256, N * 32 + 256)
	var here := Rect2i(tx0, ty0, N, N)
	for ry in range(_region(ty0) - 1, _region(ty0 + N - 1) + 2):
		for rx in range(_region(tx0) - 1, _region(tx0 + N - 1) + 2):
			var n := node(rx, ry)
			if n.z >= -1:
				c.nodes.append(n)
			var first := rx == 0 and ry == 0
			var kit: Array = START if first else (SETS[n.z] if n.z >= 0 else [])
			for i in kit.size():
				var p: Vector3i = kit[i]
				var at := Vector2i(p.x, p.y) if first else _px(Vector2i(n.x, n.y), p)
				if room.has_point(at) and ((i == 0 and not first) or _fits(at, p.z)):
					c.pieces.append(Vector3i(at.x, at.y, p.z))
			for side in 2:
				for r in way(rx, ry, side):
					var run := Rect2i(r.x, r.y, r.z, r.w)
					var part := run.intersection(here)
					var code := 1 if r.z >= r.w else 2
					for y in range(part.position.y, part.end.y):
						for x in range(part.position.x, part.end.x):
							var k := (y - ty0) * N + x - tx0
							var was := c.land[k] >> 6
							c.land[k] = (code if was == 0 or was == code else 3) << 6


## 0 brejo aberto, 1 mata fechada (folha caída, samambaia, árvore solta).
static func wood_at(tx: int, ty: int) -> float:
	return clampf((Gen._fbm(tx / 11.0, ty / 11.0, 7201) - 0.50) / 0.12, 0.0, 1.0)


static func _edge(c: Plot, tx: int, ty: int) -> float:
	var edge := START_R - Vector2(tx, ty).length()
	for n in c.nodes:
		if n.x == 0 and n.y == 0:
			continue
		var q := Vector2(absi(n.x - tx), absi(n.y - ty)) - (YARD if n.z >= 0 else Vector2(3.4, 3.0)) + Vector2(2.0, 2.0)
		edge = maxf(edge, 2.0 - Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() - minf(maxf(q.x, q.y), 0.0))
	return edge


static func _fields(c: Plot, tx0: int, ty0: int, j: int) -> void:
	var ty := ty0 + j
	for i in N:
		var tx := tx0 + i
		var k := j * N + i
		var edge := _edge(c, tx, ty)
		c.trail[k] = clampi(int(128.5 + edge * EDGE_SCALE), 0, 255)
		var deck := c.land[k] & 192
		if deck > 0 and edge > 0.3: # a passarela acaba onde o terreiro começa
			deck = 0
		c.land[k] = deck | int(wood_at(tx, ty) * 63.0)
		c.tall[k] = 255 if weed(tx, ty) > 0 else 0


static func _fill(c: Plot, tx0: int, ty0: int, j: int) -> void:
	var row: Array[Vector3] = []
	for i in N:
		_tile(tx0 + i, ty0 + j, c, j * N + i, row)
	for p in c.pieces:
		# Peça de chão sai três filas antes: nada em volta dela fica por baixo.
		var line := (p.y >> 5) - (3 if p.z >= Piece.HERBS else 0)
		if p.x >> 5 >= tx0 and p.x >> 5 < tx0 + N and line == ty0 + j:
			row.append(Vector3(p.x, p.y, p.z))
			_base(c, p.z, p.x, p.y)
	_sheet.pack(c, j, row)


static func _base(c: Plot, id: int, x: int, y: int) -> void:
	for b in BASES:
		if int(b.x) == id:
			c.bases.append(Vector3(x + b.y, y + b.z, b.w))


## Árvore dentro da paliçada: o pé fica a um tile ou mais da beira de baixo, onde já era sólido. Uma a cada três ou quatro tiles.
static func walled_tree(tx: int, ty: int, c: Plot) -> int:
	if Gen.terrain(tx, ty) != Gen.WALL or Gen.terrain(tx, ty + 1) != Gen.WALL:
		return -1
	var h := PmdHash.unit(tx, ty, 7301)
	if h > 0.42:
		return -1
	for y in range(-1, 2):
		for x in range(-2, 3):
			if (x != 0 or y != 0) and Gen.terrain(tx + x, ty + y) == Gen.WALL and Gen.terrain(tx + x, ty + y + 1) == Gen.WALL and PmdHash.unit(tx + x, ty + y, 7301) < h:
				return -1
	if _veils(tx, ty) or _edge(c, tx, ty - 2) > 0.0: # nem o terreiro
		return -1
	return [Piece.CYPRESS, Piece.MANGROVE, Piece.CYPRESS_B, Piece.CYPRESS, Piece.MANGROVE, Piece.SNAG][int(PmdHash.unit(tx, ty, 7302) * 6.0)]


## A copa taparia musgo ou pântano: o que faz mal ao jogador fica sempre à vista.
static func _veils(tx: int, ty: int) -> bool:
	for y in range(ty - 3, ty + 1):
		for x in range(tx - 2, tx + 3):
			if weed(x, y) > 0 or Gen.terrain(x, y) == Gen.LIQUID:
				return true
	return false


## Árvore solta no brejo, rara: a mais da beira do pântano e da mata.
static func lone_tree(tx: int, ty: int, c: Plot, k: int) -> int:
	var h := PmdHash.unit(tx, ty, 7303)
	if h > 0.0035 or c.trail[k] > 70 or c.land[k] >= 64:
		return -1
	for y in range(ty - 2, ty + 3):
		for x in range(tx - 2, tx + 3):
			if Gen.terrain(x, y) == Gen.WALL:
				return -1
	if not _fits(Vector2i(tx * 32 + 16, ty * 32 + 28), Piece.CYPRESS):
		return -1
	if _veils(tx, ty):
		return -1
	for x in [-1, 1]:
		if (tx + x) >> 4 == tx >> 4 and c.land[k + x] >= 64:
			return -1
	return [Piece.CYPRESS, Piece.MANGROVE, Piece.CYPRESS_B, Piece.SNAG][int(PmdHash.unit(tx, ty, 7304) * 4.0)]


static func _put(out: Array[Vector3], tx: int, ty: int, salt: int, cell: int) -> void:
	out.append(Vector3(tx * 32 + 4 + int(PmdHash.unit(tx, ty, salt) * 13.0) * 2, ty * 32 + 8 + int(PmdHash.unit(tx, ty, salt + 1) * 12.0) * 2, cell))


## Peças de um tile, pé em px de mundo na grade de 2 px.
static func _tile(tx: int, ty: int, c: Plot, k: int, out: Array[Vector3]) -> void:
	var kind := Gen.terrain(tx, ty)
	var roll := PmdHash.unit(tx, ty, 7310)
	var x := tx * 32
	var y := ty * 32
	if kind == Gen.LIQUID:
		# Junco com o pé no pântano, só na margem do norte de poça larga: nas outras ele taparia o veneno.
		if Gen.terrain(tx, ty - 1) == Gen.FLOOR and Gen.terrain(tx, ty + 1) == Gen.LIQUID and roll < (Gen._noise(tx / 3.0, ty / 3.0, 7311) - 0.35) * 1.5:
			out.append(Vector3(x + 16, y + 10, (REED if roll < 0.3 else CATTAIL) + int(roll * 90.0) % 2))
		return
	if kind == Gen.WALL:
		var tree := walled_tree(tx, ty, c)
		if tree >= 0:
			out.append(Vector3(x + 16, y + 28, tree))
		return
	for n in weed(tx, ty):
		var at := moss_foot(tx, ty, n)
		c.moss.append(Vector3i(at.x, at.y, k))
		out.append(Vector3(at.x, at.y, MOSS + int(PmdHash.unit(at.x, at.y, 7312) * 4.0)))
	if c.tall[k] > 0:
		return
	if c.land[k] >= 64:
		return
	var edge := (int(c.trail[k]) - 128) / EDGE_SCALE
	if edge > -0.3:
		return
	var tree := lone_tree(tx, ty, c, k)
	if tree >= 0:
		out.append(Vector3(x + 16, y + 28, tree))
		_base(c, tree, x + 16, y + 28)
		return
	# Nada de planta alta encostada no musgo: ele se lê sozinho.
	for b: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if weed(tx + b.x, ty + b.y) > 0:
			if roll < 0.10:
				_put(out, tx, ty, 7320, SPRIG)
			return
	var bank := by_swamp(tx, ty)
	if bank == Vector2i(0, -1): # ao sul do pântano só planta rasteira
		if roll < 0.30:
			out.append(Vector3(x + 16, y + 30, SPRIG if roll < 0.2 else COBBLES))
		return
	if bank != Vector2i.ZERO:
		if roll < 0.52:
			out.append(Vector3(x + 16 - bank.x * 6, y + 26 - bank.y * 6, REED + int(roll * 70.0) % 2 if roll < 0.22 else (CATTAIL + int(roll * 70.0) % 2 if roll < 0.36 else (SEDGE if roll < 0.45 else COBBLES))))
		return
	var wood := (c.land[k] & 63) / 63.0
	if Gen.terrain(tx, ty - 1) == Gen.WALL:
		if roll < 0.34:
			_put(out, tx, ty, 7320, FERN + int(roll * 50.0) % 2 if roll < 0.22 else (TOADSTOOL if roll < 0.28 else LOG))
		return
	# Moitas de capim alto: manchas largas, com a espécie mudando devagar.
	var bed := Gen._fbm(tx / 6.0, ty / 5.0, 7330)
	if bed > 0.665 and edge < -1.0:
		var pick := Gen._noise(tx / 8.0, ty / 7.0, 7331)
		for n in 2:
			var r := PmdHash.unit(tx, ty, 7340 + n)
			var cell := SEDGE if pick < 0.36 else (REED if pick < 0.56 else (LUSH if pick < 0.70 else HEMLOCK))
			if r > 0.78:
				cell = LUSH if cell != LUSH else SEDGE
			elif cell == SEDGE or cell == REED:
				cell += int(r * 50.0) % 2
			out.append(Vector3(x + int(PmdHash.unit(tx, ty, 7350 + n) * 15.0) * 2, y + n * 16 + 6 + int(PmdHash.unit(tx, ty, 7360 + n) * 7.0) * 2, cell))
		return
	if c.land[maxi(k - N, 0)] >= 64: # debaixo da beira da passarela, só capim
		return
	if roll < 0.13:
		_put(out, tx, ty, 7320, SEDGE + int(roll * 100.0) % 2)
	elif wood > 0.6 and roll < 0.13 + (Gen._noise(tx / 4.0, ty / 4.0, 7332) - 0.5) * 1.1:
		_put(out, tx, ty, 7320, FERN + int(roll * 100.0) % 2)
	elif roll > 0.985:
		_put(out, tx, ty, 7320, LOG if wood > 0.4 else COBBLES)
	elif roll > 0.97:
		_put(out, tx, ty, 7320, THORN + int(roll * 1000.0) % 2)
	elif roll > 0.955 and wood > 0.3:
		_put(out, tx, ty, 7320, TOADSTOOL + int(roll * 1000.0) % 2)
	elif roll > 0.948:
		_put(out, tx, ty, 7320, SHRUB)
	elif roll > 0.944:
		_put(out, tx, ty, 7320, STAKE if roll > 0.946 else THROWN)


# ---------------------------------------------------------------- profundidade

static func stamp_depth(cx: int, cy: int, depth: Image) -> void:
	while not stamp_step(cx, cy, depth):
		pass


static func stamp_step(cx: int, cy: int, depth: Image) -> bool:
	return _sheet.stamp_step(chunk, cx, cy, depth)
