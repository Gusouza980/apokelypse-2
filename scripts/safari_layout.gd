class_name SafariLayout
extends RefCounted

## Desenho do chão da Zona Safari (plano 2026-12-22-kanto-mapas-secretos, S2v): trilhas de casco, capinzais, árvores,
## cercas, píer, esconderijo e marcos. Só arte e base das peças: áreas, raros e manada continuam em data/site_themes.json.
## Três ambientes: a savana, a beira dos lagos (barro largo, papiro, capim verde) e a mata alta (capim escuro, árvores
## fechadas, cupinzeiros). Longe das áreas, uma região a cada 22 tiles sorteia um marco ou nada (SETS).
## Tudo é função pura do lugar (terreno fixo, WorldGen.SEED), calculada por pedaço e guardada num cache.
## O ClearingMap usa por pedaço: os canais B e A da textura de tiles (trilha e capinzal, lidos por
## shaders/terrain_safari.gdshaderinc), o buffer da decoração (shaders/scenery_deco_safari.gdshader), as bases sólidas e o
## carimbo da profundidade. As árvores são as de WorldGen (mesmo tile, mesma colisão); aqui só muda o desenho.

const Gen := preload("res://scripts/world_gen.gd")
const ART := preload("res://assets/maps/safari.png")
const SITE := "safari_zone"
const N := Gen.CHUNK
## Peças do atlas (tools/paint_safari.gd), na grade de 4 colunas. De LOW em diante são de chão, sem volume.
## As da segunda folha começam em FIG; de PIER em diante também são de chão.
enum Piece { ACACIA, TWIN, YOUNG, DEAD, TERMITE, THORN, TOWER, GATE, FENCE, FENCE_BROKEN, FENCE_SIDE, FENCE_END, BONES, LOG, ROCKS, BUSH,
	FIG = 40, KAPOK, SLIM, BLIND, CATHEDRAL, FALLEN, SNAG, BOAT, TROUGH, BAOBAB, TENT, JEEP, WINDPUMP, KOPJE, SIGN, BOATHOUSE,
	PIER, PIER_END, WRECK, WRECK_SIDE, WRECK_END, CAMPFIRE, RIBS, PADS, END }
const LOW := Piece.BONES
## Células de capim, depois das peças: 5 altas, 2 de beira, 1 tufo médio, 2 baixos, 2 juncos; na segunda linha, as da mata (4
## altas, 2 de beira, samambaia, folhagem) e as do lago (2 papiros, capim verde, tufo verde).
const TALL := 16
const TALL_N := 5
const EDGE := 21
const TUFT := 23
const SMALL := 24
const REED := 26
const WILD := 28
const WILD_N := 4
const WILD_EDGE := 32
const FERN := 34
const PAPYRUS := 36
const LUSH := 38
const LUSH_TUFT := 39
const BLADES := 24 ## células de capim, 12 por linha
const SIZE := Vector2i(96, 80)
const FOOT := Vector2i(48, 58)
const BLADE := Vector2i(32, 32)
const BLADE_FOOT := Vector2i(16, 32)
const STRIDE := 12
## Peças de lugar fixo do trecho (px de mundo a partir do centro da primeira área) e peça. A cerca fecha o norte entre a
## porteira e a rocha e desce a oeste; ao sul está velha, com vãos. Todo lado tem passagem (tools/check_safari_layout.gd).
const FIXED: Array[Vector3i] = [
	Vector3i(-272, -216, Piece.FENCE), Vector3i(-96, -216, Piece.GATE), Vector3i(80, -216, Piece.FENCE),
	Vector3i(-424, -184, Piece.FENCE_SIDE), Vector3i(-472, -144, Piece.FENCE_SIDE), Vector3i(-520, -104, Piece.FENCE_SIDE),
	Vector3i(36, 264, Piece.FENCE), Vector3i(228, 264, Piece.FENCE_BROKEN), Vector3i(420, 264, Piece.FENCE),
	Vector3i(-226, -66, Piece.TOWER),
	Vector3i(-150, 176, Piece.LOG), Vector3i(64, 118, Piece.BONES), Vector3i(-300, 20, Piece.ROCKS),
]
## Peças de lugar fixo das outras duas áreas, em px de mundo. As de WATER pisam na água.
const PLACED: Array[Vector3i] = [
	# Beira do lago: píer quebrado, bote, casa de barcos, bebedouro e a cerca do sul.
	Vector3i(130, -716, Piece.PIER_END), Vector3i(96, -640, Piece.BOAT), Vector3i(322, -664, Piece.BOATHOUSE),
	Vector3i(-36, -806, Piece.SNAG), Vector3i(-60, -690, Piece.SNAG), Vector3i(70, -800, Piece.PADS), Vector3i(150, -880, Piece.PADS), Vector3i(-20, -752, Piece.PADS),
	Vector3i(470, -452, Piece.TROUGH), Vector3i(176, -392, Piece.SIGN), Vector3i(-52, -486, Piece.LOG),
	Vector3i(470, -330, Piece.FENCE), Vector3i(662, -330, Piece.FENCE_BROKEN), Vector3i(676, -540, Piece.FENCE_SIDE), Vector3i(724, -580, Piece.FENCE_END),
	# Mata alta: esconderijo, tronco gigante, catedrais de cupim e a placa da trilha.
	Vector3i(-1112, 562, Piece.BLIND), Vector3i(-1190, 990, Piece.FALLEN), Vector3i(-740, 596, Piece.CATHEDRAL), Vector3i(-1330, 800, Piece.CATHEDRAL),
	Vector3i(-1420, 700, Piece.CATHEDRAL), Vector3i(-730, 430, Piece.SIGN),
]
const WATER: Array[int] = [Piece.PIER, Piece.PIER_END, Piece.BOAT, Piece.SNAG, Piece.PADS]
## Marcos do resto do mapa: por região de REGION tiles, um conjunto (px a partir do centro sorteado) ou nada. Peça sem chão
## livre em volta não entra.
const REGION := 22
const SETS: Array[Array] = [
	[Vector3i(0, 0, Piece.BAOBAB), Vector3i(150, 76, Piece.BONES), Vector3i(-140, 60, Piece.ROCKS)],
	[Vector3i(-96, -130, Piece.FENCE), Vector3i(96, -130, Piece.FENCE), Vector3i(-96, 130, Piece.FENCE_BROKEN), Vector3i(112, 130, Piece.FENCE), Vector3i(-20, 10, Piece.TROUGH)],
	[Vector3i(0, 0, Piece.TENT), Vector3i(130, 56, Piece.CAMPFIRE), Vector3i(150, 130, Piece.LOG), Vector3i(-140, 40, Piece.SIGN)],
	[Vector3i(0, 0, Piece.JEEP), Vector3i(-170, 70, Piece.ROCKS), Vector3i(170, -40, Piece.FENCE_BROKEN)],
	[Vector3i(0, 0, Piece.WINDPUMP), Vector3i(128, 40, Piece.TROUGH), Vector3i(0, 150, Piece.FENCE), Vector3i(192, 150, Piece.FENCE_BROKEN)],
	[Vector3i(0, 0, Piece.KOPJE), Vector3i(170, 80, Piece.ROCKS), Vector3i(-150, 90, Piece.BONES)],
	[Vector3i(0, 0, Piece.RIBS), Vector3i(-190, 70, Piece.BONES), Vector3i(160, 110, Piece.RIBS)],
	[Vector3i(0, 0, Piece.CATHEDRAL), Vector3i(-150, 90, Piece.CATHEDRAL), Vector3i(130, 100, Piece.ROCKS)],
]
const SET_P := 0.70 ## regiões com marco; o resto é respiro
const LAKE_AT := Vector2(5, -20) ## tiles: o meio da beira do lago, entre a água e o centro da área
const LAKE_R := 19.0
const WOODS_R := 23.0
const DYED := 100 ## somado à célula: capim da savana tingido de verde
## Bases sólidas: peça, x e y relativos ao pé, raio. As árvores usam a base de sempre (ClearingMap.TREE_R).
const BASES: Array[Vector4] = [
	Vector4(6, -36, 0, 10), Vector4(6, 36, 0, 10), Vector4(6, -26, -18, 8), Vector4(6, 26, -18, 8),
	Vector4(7, -62, 0, 11), Vector4(7, 62, 0, 11),
	Vector4(8, -84, 0, 10), Vector4(8, -60, 0, 10), Vector4(8, -36, 0, 10), Vector4(8, -12, 0, 10),
	Vector4(8, 12, 0, 10), Vector4(8, 36, 0, 10), Vector4(8, 60, 0, 10), Vector4(8, 84, 0, 10),
	Vector4(9, -84, 0, 10), Vector4(9, -64, 0, 10), Vector4(9, 64, 0, 10), Vector4(9, 84, 0, 10),
	Vector4(10, 0, 0, 10), Vector4(10, 24, -20, 10), Vector4(10, 44, -34, 10),
	Vector4(11, 0, 0, 9),
	Vector4(Piece.FIG, 0, 0, 13), Vector4(Piece.KAPOK, 0, 0, 13), Vector4(Piece.SLIM, 0, 0, 13),
	Vector4(Piece.BLIND, -40, -4, 15), Vector4(Piece.BLIND, -14, -4, 15), Vector4(Piece.BLIND, 14, -4, 15), Vector4(Piece.BLIND, 40, -4, 15),
	Vector4(Piece.CATHEDRAL, -26, -2, 15), Vector4(Piece.CATHEDRAL, 0, -2, 16), Vector4(Piece.CATHEDRAL, 28, -2, 15),
	Vector4(Piece.FALLEN, -66, 0, 14), Vector4(Piece.FALLEN, -40, 0, 14), Vector4(Piece.FALLEN, -14, 0, 14), Vector4(Piece.FALLEN, 12, 0, 14), Vector4(Piece.FALLEN, 38, 0, 14), Vector4(Piece.FALLEN, 64, 0, 14),
	Vector4(Piece.SNAG, 0, 0, 9), Vector4(Piece.BOAT, -34, 0, 13), Vector4(Piece.BOAT, 0, 0, 14), Vector4(Piece.BOAT, 34, 0, 13),
	Vector4(Piece.TROUGH, -38, 0, 12), Vector4(Piece.TROUGH, -14, 0, 12), Vector4(Piece.TROUGH, 10, 0, 12), Vector4(Piece.TROUGH, 40, 0, 11),
	Vector4(Piece.BAOBAB, -20, 0, 16), Vector4(Piece.BAOBAB, 0, 2, 18), Vector4(Piece.BAOBAB, 20, 0, 16),
	Vector4(Piece.TENT, -34, -4, 15), Vector4(Piece.TENT, -10, -4, 16), Vector4(Piece.TENT, 14, -4, 16), Vector4(Piece.TENT, 36, -4, 13),
	Vector4(Piece.JEEP, -54, 0, 14), Vector4(Piece.JEEP, -28, 0, 14), Vector4(Piece.JEEP, 0, 0, 14), Vector4(Piece.JEEP, 28, 0, 14), Vector4(Piece.JEEP, 54, 0, 14),
	Vector4(Piece.WINDPUMP, -24, 0, 10), Vector4(Piece.WINDPUMP, 0, 0, 10), Vector4(Piece.WINDPUMP, 24, 0, 10),
	Vector4(Piece.KOPJE, -48, -2, 18), Vector4(Piece.KOPJE, -18, 2, 18), Vector4(Piece.KOPJE, 14, 0, 18), Vector4(Piece.KOPJE, 46, -2, 18),
	Vector4(Piece.SIGN, 0, 0, 8),
	Vector4(Piece.BOATHOUSE, -52, 0, 14), Vector4(Piece.BOATHOUSE, -26, 0, 14), Vector4(Piece.BOATHOUSE, 0, 0, 14), Vector4(Piece.BOATHOUSE, 26, 0, 14), Vector4(Piece.BOATHOUSE, 52, 0, 14),
]
## Trilhas traçadas (tiles): da chegada à abertura da cerca, à porteira, ao bebedouro e ao sul.
const PATHS: Array[Vector4] = [
	Vector4(0, 0, 14, 8), Vector4(14, 8, 26, 12), Vector4(26, 12, 37, 10), Vector4(37, 10, 35.5, 4), Vector4(35.5, 4, 37, -9),
	Vector4(37, 10, 47, 12), Vector4(47, 12, 60, 14), Vector4(47, 12, 45.5, 24),
]
## Capinzais garantidos no trecho: centro (px a partir da área) e meios eixos.
const MEADOWS: Array[Vector4] = [Vector4(178, -28, 150, 66), Vector4(-130, 112, 150, 58), Vector4(330, 176, 130, 56)]
const CACHE_MAX := 192
const WARM_ROWS := 3
const STAMP_ROWS := 4


class Chunk:
	extends RefCounted
	var land := PackedByteArray() ## ambiente por tile: 128 savana, 0 beira do lago, 255 mata alta
	var pieces: Array[Vector3i] = [] ## peças de lugar fixo e marcos do pedaço e de 3 tiles em volta
	var fences := PackedInt32Array() ## começo, em `buf`, de cada cerca de pé
	var trail := PackedByteArray() ## 0..255 por tile: o eixo da trilha é 255
	var tall := PackedByteArray() ## 0..255 por tile: há capinzal acima de 127
	var buf := PackedFloat32Array() ## instâncias da decoração, de cima para baixo
	var rows := PackedInt32Array() ## começo de cada fila de tiles em `buf` (N + 1 entradas)
	var bases := PackedVector3Array() ## x, y, raio
	var owner := PackedInt32Array() ## por base: posição em `fences`, ou -1
	var done := 0 ## filas prontas: N de campos e N de peças


static var _origin := Vector2.ZERO
static var _fixed: Array[Vector3i] = []
static var _cache: Dictionary = {}
static var _blade_code: Image
static var _masks: Array[Image] = []
static var _piece_code: Image
static var _tmp: Image
static var _tmp_of := Vector2i(1 << 30, 0) ## pedaço que stamp_step está carimbando em _tmp
static var _tmp_row := 0
static var _down: Dictionary = {} ## pé das cercas que a manada derrubou nesta run
static var _woods := Vector2.ZERO
static var _quiet := PackedVector2Array() ## tiles: chegada e centros das áreas, onde marco sorteado não entra


## Começo de run: as cercas voltam.
static func begin() -> void:
	if not _down.is_empty():
		_down.clear()
		_cache.clear()
	_tmp_of = Vector2i(1 << 30, 0)
	ensure()


static func ensure() -> void:
	if not _fixed.is_empty():
		return
	_quiet.append(Vector2.ZERO)
	for a: Dictionary in SiteTheme.of(SITE).event_cfg["areas"]:
		_quiet.append(Vector2(float(a["tile"][0]), float(a["tile"][1])))
	_woods = _quiet[3]
	var tile: Array = (SiteTheme.of(SITE).event_cfg["areas"] as Array)[0]["tile"]
	_origin = (Vector2(float(tile[0]), float(tile[1])) + Vector2(0.5, 0.5)) * float(Gen.TILE)
	for p in FIXED:
		_fixed.append(Vector3i(int(_origin.x) + p.x, int(_origin.y) + p.y, p.z))
	_fixed.append_array(PLACED)


## A peça encobre quem passa por trás e tem base.
static func tall_piece(id: int) -> bool:
	return id < LOW or (id >= Piece.FIG and id < Piece.PIER)


static func fixed() -> Array[Vector3i]:
	return _fixed


static func chunk(cx: int, cy: int) -> Chunk:
	var c := _entry(cx, cy)
	while c.done < N * 2:
		_advance(c, cx * N, cy * N)
	return c


## Adianta WARM_ROWS filas do pedaço; true quando está pronto. O ClearingMap chama por etapa para não estourar o quadro.
static func warm(cx: int, cy: int) -> bool:
	var c := _entry(cx, cy)
	for i in WARM_ROWS:
		if c.done < N * 2:
			_advance(c, cx * N, cy * N)
	return c.done == N * 2


static func _entry(cx: int, cy: int) -> Chunk:
	var key := Vector2i(cx, cy)
	var got: Chunk = _cache.get(key)
	if got != null:
		return got
	if _cache.size() >= CACHE_MAX:
		_cache.clear()
	var c := Chunk.new()
	c.trail.resize(N * N)
	c.land.resize(N * N)
	c.tall.resize(N * N)
	c.rows.resize(N + 1)
	_cache[key] = c
	return c


static func _advance(c: Chunk, tx0: int, ty0: int) -> void:
	if c.done == 0:
		_gather(c, tx0, ty0)
	if c.done < N:
		_fields(c, tx0, ty0, c.done)
	else:
		_fill(c, tx0, ty0, c.done - N)
	c.done += 1


## Peças fixas e marcos que tocam o pedaço, com 3 tiles de folga (o capim alto abre em volta delas).
static func _gather(c: Chunk, tx0: int, ty0: int) -> void:
	var room := Rect2i(tx0 * 32 - 96, ty0 * 32 - 96, N * 32 + 192, N * 32 + 192)
	for p in _fixed:
		if room.has_point(Vector2i(p.x, p.y)):
			c.pieces.append(p)
	for ry in range(floori((ty0 - 12) / float(REGION)), floori((ty0 + N + 12) / float(REGION)) + 1):
		for rx in range(floori((tx0 - 12) / float(REGION)), floori((tx0 + N + 12) / float(REGION)) + 1):
			var roll := PmdHash.unit(rx, ry, 5501) / SET_P
			if roll >= 1.0:
				continue
			var mid := Vector2i(rx * REGION + 8 + int(PmdHash.unit(rx, ry, 5502) * 7.0), ry * REGION + 8 + int(PmdHash.unit(rx, ry, 5503) * 7.0))
			var free := true
			for k in _quiet.size():
				free = free and _quiet[k].distance_squared_to(Vector2(mid)) > (14.0 * 14.0 if k == 0 else 27.0 * 27.0)
			if not free:
				continue
			for p: Vector3i in SETS[int(roll * SETS.size())]:
				var at := Vector2i(mid.x * 32 + 16 + p.x, mid.y * 32 + 24 + p.y)
				if room.has_point(at) and _fits(at, p.z):
					c.pieces.append(Vector3i(at.x, at.y, p.z))


## Um marco só entra em chão aberto: sem parede, água, árvore, altar nem baú em volta, e fora do eixo das trilhas.
static func _fits(at: Vector2i, id: int) -> bool:
	var tx := at.x >> 5
	var ty := at.y >> 5
	var wide := 3 if tall_piece(id) or id == Piece.RIBS else 1
	for y in range(ty - 2, ty + 2):
		for x in range(tx - wide, tx + wide + 1):
			if Gen.terrain(x, y) != Gen.FLOOR or Gen.is_tree(x, y) or Gen.special_at(x, y) >= 0 or Gen.chest_at(x, y, 4.0) >= 0:
				return false
	return trail_at(tx, ty) < 0.55


## Ambiente do tile: -1 beira do lago, 0 savana, 1 mata alta. `wet`: campo da água no tile (WorldGen._raw_terrain).
static func land_at(tx: int, ty: int, wet: float) -> float:
	var at := Vector2(tx, ty)
	var w := WOODS_R + 4.0 - at.distance_to(_woods)
	if w > 0.0:
		return clampf((w + (Gen._noise(tx / 6.0, ty / 6.0, 5401) - 0.5) * 9.0 - 4.0) / 3.0, 0.0, 1.0)
	var l := LAKE_R + 4.0 - at.distance_to(LAKE_AT)
	var v := clampf((l + (Gen._noise(tx / 6.0, ty / 6.0, 5401) - 0.5) * 8.0 - 4.0) / 3.0, 0.0, 1.0) if l > 0.0 else 0.0
	# Todo lago tem a sua beira verde, mais estreita.
	return -maxf(v, clampf((0.372 - wet) * 14.0, 0.0, 0.8))


## Quão perto do eixo de uma trilha está o tile (0..1): curvas de nível de um ruído largo, que serpenteiam pelo mapa todo, e
## as rotas traçadas do trecho.
static func trail_at(tx: int, ty: int) -> float:
	var v := 1.0 - absf(Gen._noise(tx / 19.0, ty / 19.0, 5101) - 0.5) / 0.085
	if tx > -4 and tx < 66 and ty > -14 and ty < 30:
		var p := Vector2(tx + (Gen._noise(tx / 6.0, ty / 6.0, 5102) - 0.5) * 3.4, ty + (Gen._noise(tx / 6.0, ty / 6.0, 5103) - 0.5) * 3.4)
		for s in PATHS:
			var a := Vector2(s.x, s.y)
			var near := Geometry2D.get_closest_point_to_segment(p, a, Vector2(s.z, s.w))
			v = maxf(v, 1.0 - p.distance_to(near) / 2.6)
	return clampf(v, 0.0, 1.0)


static func _fields(c: Chunk, tx0: int, ty0: int, j: int) -> void:
	for i in N:
		var tx := tx0 + i
		var ty := ty0 + j
		var k := j * N + i
		var trail := trail_at(tx, ty)
		c.trail[k] = int(trail * 255.0)
		var wet := Gen._fbm(tx / 13.0, ty / 13.0, Gen.SEED + 101)
		var land := land_at(tx, ty, wet)
		c.land[k] = 128 + int(land * 127.0)
		var v := (Gen._fbm(tx / 8.0, ty / 6.0, 5201) - 0.635) * 3.2 + 0.5
		if land > 0.0:
			v += land * 0.62 # na mata o capim fecha quase tudo; sobram as trilhas e umas clareiras
		elif land < 0.0:
			v += land * 0.16
		var at := (Vector2(tx, ty) + Vector2(0.5, 0.5)) * float(Gen.TILE) - _origin
		if absf(at.x) < 560.0 and absf(at.y) < 320.0:
			for m in MEADOWS:
				var d := Vector2((at.x - m.x) / m.z, (at.y - m.y) / m.w).length_squared()
				v = maxf(v, 1.12 - d * 0.58)
		v -= maxf(0.0, trail - 0.3) * 1.5
		var start := Vector2(tx, ty).length()
		v = minf(v, (start - 8.0) * 0.25)
		if v > 0.0 and wet < 0.335 - land * 0.012:
			v = 0.0 # a beira da água é barro
		c.tall[k] = int(clampf(v, 0.0, 1.0) * 255.0)
	if j < N - 1:
		return
	for p in c.pieces:
		if p.z >= LOW or p.z == Piece.TOWER or p.z == Piece.GATE:
			var room := 64 if tall_piece(p.z) else 32
			for y in range(floori((p.y - room) / 32.0), floori((p.y + 16) / 32.0) + 1):
				for x in range(floori((p.x - room) / 32.0), floori((p.x + room) / 32.0) + 1):
					if x >= tx0 and y >= ty0 and x < tx0 + N and y < ty0 + N:
						c.tall[(y - ty0) * N + x - tx0] = 0


static func _fill(c: Chunk, tx0: int, ty0: int, j: int) -> void:
	var row: Array[Vector3] = []
	c.rows[j] = c.buf.size()
	for i in N:
		var tx := tx0 + i
		var ty := ty0 + j
		var k := j * N + i
		var was := row.size()
		_tile(tx, ty, c.trail[k], c.tall[k], c.land[k], row)
		if row.size() > was and Gen.terrain(tx, ty) == Gen.LIQUID and _busy(tx, ty, c):
			row.resize(was)
		if c.land[k] > 200 and _wood(tx, ty, c):
			# A árvore da mata toma o tile: o capim dele sai.
			row.resize(was)
			var kind := wood_kind(tx, ty)
			row.append(Vector3(tx * 32 + 16, ty * 32 + 28, kind))
			c.bases.append(Vector3(tx * 32 + 16, ty * 32 + 28, 13))
			c.owner.append(-1)
	for p in c.pieces:
		if p.x >> 5 >= tx0 and p.x >> 5 < tx0 + N and p.y >> 5 == ty0 + j:
			var fence := p.z >= Piece.FENCE and p.z <= Piece.FENCE_END
			if fence and _down.has(Vector2i(p.x, p.y)):
				row.append(Vector3(p.x, p.y, wreck_of(p.z)))
				continue
			row.append(Vector3(p.x, p.y, p.z))
			for b in BASES:
				if int(b.x) == p.z:
					c.bases.append(Vector3(p.x + b.y, p.y + b.z, b.w))
					c.owner.append(c.fences.size() if fence else -1)
			if fence:
				c.fences.append(-1) # a posição em `buf` só existe depois da ordem por y
	# Peça de água e de chão antes do capim da mesma fila; o resto, de cima para baixo.
	row.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	var fence_i := c.fences.find(-1)
	var o := c.buf.size()
	c.buf.resize(o + row.size() * STRIDE)
	var first := fence_i
	for s in row:
		if s.z >= Piece.FENCE and s.z <= Piece.FENCE_END:
			c.fences[fence_i] = o
			fence_i += 1
		var big := s.z < TALL or (s.z >= Piece.FIG and s.z < Piece.END)
		var size := (SIZE if big else BLADE) * 2
		var foot := (FOOT if big else BLADE_FOOT) * 2
		c.buf[o] = size.x
		c.buf[o + 3] = s.x - foot.x
		c.buf[o + 5] = size.y
		c.buf[o + 7] = s.y - foot.y
		c.buf[o + 8] = s.z
		c.buf[o + 9] = PmdHash.unit(int(s.x), int(s.y), 61)
		c.buf[o + 10] = s.x
		c.buf[o + 11] = s.y
		o += STRIDE
	if first >= 0 and fence_i - first > 1:
		_match_fences(c, first)
	c.rows[N] = c.buf.size()


## Duas ou mais cercas na mesma fila de tiles: refaz o dono de cada base pela ordem em que ficaram no buffer.
static func _match_fences(c: Chunk, first: int) -> void:
	for b in c.bases.size():
		if c.owner[b] < first:
			continue
		var best := INF
		for f in range(first, c.fences.size()):
			var o := c.fences[f]
			for q in BASES:
				if int(q.x) == int(c.buf[o + 8]):
					var d := Vector2(c.buf[o + 10] + q.y, c.buf[o + 11] + q.z).distance_squared_to(Vector2(c.bases[b].x, c.bases[b].y))
					if d < best:
						best = d
						c.owner[b] = f


static func wreck_of(fence: int) -> int:
	return Piece.WRECK if fence <= Piece.FENCE_BROKEN else (Piece.WRECK_SIDE if fence == Piece.FENCE_SIDE else Piece.WRECK_END)


## A manada passou em `at` (casco, raio `r`): cada cerca tocada cai até o fim da run. Muda o desenho e tira as bases do pedaço;
## `out` recebe o meio de cada cerca caída. O ClearingMap refaz a janela depois (safari_fell).
static func fell(at: Vector2, r: float, out: PackedVector2Array) -> void:
	var x0 := floori((at.x - 100.0) / Gen.CHUNK_PX)
	var x1 := floori((at.x + 100.0) / Gen.CHUNK_PX)
	var y0 := floori((at.y - 30.0) / Gen.CHUNK_PX)
	var y1 := floori((at.y + 70.0) / Gen.CHUNK_PX)
	for cy in range(y0, y1 + 1):
		for cx in range(x0, x1 + 1):
			var c := chunk(cx, cy)
			for f in c.fences.size():
				var o := c.fences[f]
				if o < 0:
					continue
				var foot := Vector2(c.buf[o + 10], c.buf[o + 11])
				var kind := int(c.buf[o + 8])
				var a := foot
				var b := foot
				if kind <= Piece.FENCE_BROKEN:
					a.x -= 96.0
					b.x += 96.0
				elif kind == Piece.FENCE_SIDE:
					b += Vector2(48, -40)
				if Geometry2D.get_closest_point_to_segment(at, a, b).distance_squared_to(at) > r * r:
					continue
				_down[Vector2i(foot)] = true
				_tmp_of = Vector2i(1 << 30, 0) # carimbo pela metade recomeça
				c.buf[o + 8] = wreck_of(kind)
				c.fences[f] = -2
				for k in range(c.bases.size() - 1, -1, -1):
					if c.owner[k] == f:
						c.bases.remove_at(k)
						c.owner.remove_at(k)
				out.append((a + b) * 0.5)


## Árvore a mais da mata: um sorteio por bloco de 3 × 3 tiles, com chão aberto e longe de árvore, altar, baú, trilha e peça.
static func _wood(tx: int, ty: int, c: Chunk) -> bool:
	var bx := floori(tx / 3.0)
	var by := floori(ty / 3.0)
	if tx - bx * 3 != int(PmdHash.unit(bx, by, 5601) * 2.0) or ty - by * 3 != int(PmdHash.unit(bx, by, 5602) * 2.0) or PmdHash.unit(bx, by, 5603) > 0.62:
		return false
	if Vector2(tx, ty).distance_squared_to(_woods) < 12.0 or trail_at(tx, ty) > 0.2:
		return false
	for y in range(ty - 2, ty + 3):
		for x in range(tx - 2, tx + 3):
			var near := absi(x - tx) < 2 and absi(y - ty) < 2
			if (near and Gen.terrain(x, y) != Gen.FLOOR) or Gen.is_tree(x, y) or Gen.special_at(x, y) >= 0 or Gen.chest_at(x, y, 4.0) >= 0:
				return false
	for p in c.pieces:
		if absi(p.x - tx * 32 - 16) < 144 and absi(p.y - ty * 32 - 28) < 80:
			return false
	return true


## Há píer, bote ou árvore afogada por perto: a planta d'água não nasce por cima.
static func _busy(tx: int, ty: int, c: Chunk) -> bool:
	for p in c.pieces:
		if absi(p.x - tx * 32 - 16) < 112 and absi(p.y - ty * 32 - 16) < 52:
			return true
	return false


static func wood_kind(tx: int, ty: int) -> int:
	var k := PmdHash.unit(tx, ty, 5604)
	return Piece.FIG if k < 0.36 else (Piece.KAPOK if k < 0.66 else Piece.SLIM)


## Desenho da árvore de WorldGen no tile; `land` como em Chunk.land.
static func tree_kind(tx: int, ty: int, land := 128) -> int:
	var k := PmdHash.unit(tx, ty, 5301)
	if land > 190:
		return wood_kind(tx, ty) if k < 0.86 else Piece.TERMITE
	return Piece.ACACIA if k < 0.24 else (Piece.TWIN if k < 0.40 else (Piece.YOUNG if k < 0.63 else (Piece.TERMITE if k < 0.77 else (Piece.THORN if k < 0.90 else Piece.DEAD))))


## Peças de um tile de chão, pé em px de mundo na grade de 2 px.
static func _tile(tx: int, ty: int, trail: int, tall: int, land: int, out: Array[Vector3]) -> void:
	var x := tx * Gen.TILE
	var y := ty * Gen.TILE
	var roll := PmdHash.unit(tx, ty, 5302)
	var kind := Gen.terrain(tx, ty)
	if kind == Gen.LIQUID:
		_shallows(tx, ty, roll, out)
		return
	if kind != Gen.FLOOR:
		return
	if Gen.is_tree(tx, ty):
		out.append(Vector3(x + 16, y + 28, tree_kind(tx, ty, land)))
		return
	# Na fronteira dos ambientes cada tile sorteia o seu: as plantas se misturam em vez de trocar numa linha.
	var pick := PmdHash.unit(tx, ty, 5303)
	var wild := land > 128 and float(land - 128) / 127.0 > pick
	var lush := land < 128 and float(128 - land) / 127.0 > pick
	if tall > 84:
		# Duas fiadas por tile, cada touceira com dois tiles de largura: as vizinhas se cruzam e o capinzal fecha.
		for n in 2:
			# A beira do capinzal é sorteada por touceira: rareia em vez de cortar no quadrado do tile.
			if tall < 168 and tall < 84 + int(PmdHash.unit(tx, ty, 5360 + n) * 84.0):
				continue
			var ox := int(PmdHash.unit(tx, ty, 5310 + n) * 17.0) * 2 - 2
			var oy := n * 16 + 4 + int(PmdHash.unit(tx, ty, 5320 + n) * 9.0) * 2
			var deep := tall > 176 or (tall > 130 and PmdHash.unit(tx, ty, 5330 + n) < 0.6)
			var cell := TALL + int(PmdHash.unit(tx, ty, 5340 + n) * TALL_N) if deep else EDGE + int(roll * 2.0)
			if wild:
				cell = WILD + int(PmdHash.unit(tx, ty, 5340 + n) * WILD_N) if deep else WILD_EDGE + int(roll * 2.0)
			elif lush:
				cell = LUSH if deep and PmdHash.unit(tx, ty, 5370 + n) < 0.6 else cell + DYED
			out.append(Vector3(x + ox, y + oy, cell))
		return
	if Vector2(tx, ty).length() < 7.0:
		if roll < 0.05:
			out.append(Vector3(x + 16, y + 20, SMALL))
		return
	for b: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if Gen.terrain(tx + b.x, ty + b.y) == Gen.LIQUID:
			# Juncos e papiros em moitas: trechos cheios e trechos em que o barro chega à água.
			if roll < (Gen._noise(tx / 3.0, ty / 3.0, 5380) - 0.28) * 1.5:
				var papyrus := PmdHash.unit(tx >> 2, ty >> 2, 5381) < 0.5
				out.append(Vector3(x + 16 + b.x * 10, y + 18 + b.y * 8, (PAPYRUS if papyrus else REED) + int(pick * 2.0)))
			return
	var ox := 6 + int(PmdHash.unit(tx, ty, 5350) * 10.0) * 2
	var oy := 8 + int(PmdHash.unit(tx, ty, 5351) * 11.0) * 2
	if trail > 120:
		if roll < 0.05:
			out.append(Vector3(x + ox, y + oy, (SMALL + int(roll * 40.0)) if not wild else FERN))
		return
	if wild:
		if roll < 0.42:
			out.append(Vector3(x + ox, y + oy, FERN + int(roll * 50.0) % 2 if roll < 0.24 else WILD_EDGE + int(roll * 50.0) % 2))
		return
	if lush:
		if roll < 0.24:
			out.append(Vector3(x + ox, y + oy, LUSH_TUFT if roll < 0.15 else TUFT + DYED))
		return
	if roll < 0.007 and _open(tx, ty):
		out.append(Vector3(x + ox, y + oy, LOW + int(roll * 571.0)))
	elif roll < 0.02 and _open(tx, ty):
		out.append(Vector3(x + ox, y + oy, Piece.BUSH))
	elif tall > 40 and roll < 0.5:
		out.append(Vector3(x + ox, y + oy, EDGE + int(roll * 10.0) % 2))
	elif roll < 0.17:
		out.append(Vector3(x + ox, y + oy, TUFT if roll < 0.07 else SMALL + int(roll * 100.0) % 2))


## Água rasa: junco e papiro com o pé dentro d'água, perto da margem, e folhas boiando.
static func _shallows(tx: int, ty: int, roll: float, out: Array[Vector3]) -> void:
	if roll > 0.34:
		return
	var land := Vector2i.ZERO
	for b: Vector2i in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
		if Gen.terrain(tx + b.x, ty + b.y) == Gen.FLOOR:
			land = b
	var x := tx * Gen.TILE + 16
	var y := ty * Gen.TILE + 20
	if land != Vector2i.ZERO:
		if roll < (Gen._noise(tx / 3.0, ty / 3.0, 5380) - 0.36) * 1.2:
			out.append(Vector3(x + land.x * 6, y + land.y * 4, (PAPYRUS if roll < 0.12 else REED) + int(roll * 90.0) % 2))
	elif roll < 0.03:
		out.append(Vector3(x, y, Piece.PADS))


static func _open(tx: int, ty: int) -> bool:
	return Gen.special_at(tx, ty) < 0 and Gen.chest_at(tx, ty, 4.0) < 0


# ---------------------------------------------------------------- profundidade

static func _load_masks() -> void:
	var atlas := ART.get_image()
	_piece_code = _codes(SIZE, FOOT.y, 0.0)
	_blade_code = _codes(BLADE, BLADE_FOOT.y - 1, 1.0)
	for i: int in Piece.END:
		if i >= TALL and i < Piece.FIG:
			var k := i - TALL
			_masks.append(_mask(atlas, Rect2i(Vector2i(k % 12 * BLADE.x, 4 * SIZE.y + k / 12 * BLADE.y), BLADE), BLADE.y) if _veils(i) else null)
		elif tall_piece(i):
			var at := Vector2i(i % 4, i / 4) * SIZE if i < TALL else Vector2i((i - Piece.FIG) % 4 * SIZE.x, 384 + (i - Piece.FIG) / 4 * SIZE.y)
			_masks.append(_mask(atlas, Rect2i(at, SIZE), FOOT.y))
		else:
			_masks.append(null)
	_tmp = Image.create(N * 16, N * 16, false, Image.FORMAT_RG8)


## Capim que vela o corpo: o alto e a beira, da savana, da mata e do lago.
static func _veils(cell: int) -> bool:
	return (cell >= TALL and cell < TUFT) or (cell >= WILD and cell < FERN) or cell == LUSH


## R: altura do pixel acima do pé + 1 (relief_depth.gdshaderinc). G: 1 = capim, que encobre sem contorno.
static func _codes(size: Vector2i, foot: int, soft: float) -> Image:
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RG8)
	for y in foot + 1:
		img.fill_rect(Rect2i(0, y, size.x, 1), Color(float(foot + 1 - y) / 255.0, soft, 0.0))
	return img


static func _mask(atlas: Image, at: Rect2i, foot: int) -> Image:
	var mask := atlas.get_region(at)
	for y in at.size.y:
		for x in at.size.x:
			if y > foot or mask.get_pixel(x, y).a < 0.78:
				mask.set_pixel(x, y, Color.TRANSPARENT)
	return mask


## Silhuetas do pedaço, na ordem em que a decoração desenha. As peças dos vizinhos de baixo e dos lados entram pela borda.
static func stamp_depth(cx: int, cy: int, depth: Image) -> void:
	while not stamp_step(cx, cy, depth):
		pass


## Uma etapa de stamp_depth: STAMP_ROWS filas de tiles por vez; true quando o pedaço foi para `depth`.
static func stamp_step(cx: int, cy: int, depth: Image) -> bool:
	if _masks.is_empty():
		_load_masks()
	if _tmp_of != Vector2i(cx, cy):
		_tmp_of = Vector2i(cx, cy)
		_tmp_row = 0
		_tmp.fill(Color.BLACK)
	var ax := cx * N * 16
	var ay := cy * N * 16
	for step in STAMP_ROWS:
		var dy := _tmp_row / N
		var j := _tmp_row % N
		_tmp_row += 1
		for dx in range(-1, 2):
			var c := chunk(cx + dx, cy + dy)
			for o in range(c.rows[j], c.rows[j + 1], STRIDE):
				var id := int(c.buf[o + 8]) % DYED
				if _masks[id] == null:
					continue
				var x := int(c.buf[o + 10]) / 2 - ax
				var y := int(c.buf[o + 11]) / 2 - ay
				if x < -48 or x > N * 16 + 48:
					continue
				if id >= TALL and id < Piece.FIG:
					_tmp.blit_rect_mask(_blade_code, _masks[id], Rect2i(Vector2i.ZERO, BLADE), Vector2i(x, y) - BLADE_FOOT)
				else:
					_tmp.blit_rect_mask(_piece_code, _masks[id], Rect2i(Vector2i.ZERO, SIZE), Vector2i(x, y) - FOOT)
	if _tmp_row < N + 4: # a peça mais alta tem 58 px de arte, menos de 4 tiles
		return false
	_tmp_of = Vector2i(1 << 30, 0)
	depth.blit_rect(_tmp, Rect2i(Vector2i.ZERO, _tmp.get_size()), Vector2i(posmod(ax, depth.get_width()), posmod(ay, depth.get_height())))
	return true
