class_name PlantLayout
extends RefCounted

## Desenho do chão da Usina (plano 2026-12-22-kanto-mapas-secretos, S1v): por quais tiles passam os cabos que ligam o
## ponto de chegada aos geradores e onde ficam as peças altas do cenário. Só arte e base das peças: os geradores continuam
## nos tiles de data/site_themes.json. O terreno é fixo (WorldGen.SEED), então as rotas são as mesmas em toda run.
## Cada gerador é um setor com máquinas próprias (SECTORS): 0 casa de máquinas, 1 caldeiras, 2 comando e linhas de saída,
## 3 bombas e resfriamento. No resto do mapa, que é infinito, cada região de CELL tiles sorteia por hash um conjunto (GROUPS),
## só vestígios de chão ou nada (respiro); peça que cairia perto de parede, cabo, altar ou baú não entra.

const Gen := preload("res://scripts/world_gen.gd")
const SITE := "power_plant"
const HALF := 48 ## as rotas cabem em [-HALF, HALF) tiles
const SPAN := HALF * 2
const N := 1
const E := 2
const S := 4
const W := 8
## Peças do atlas (tools/paint_power_plant.gd): a posição na grade de 4 colunas. De LOW em diante são de chão, sem volume.
enum Piece { TRANSFORMER, PANEL, TURBINE, SPOOL, BOILER = 12, COAL, MANIFOLD, TOWER, BATTERY, SWITCHGEAR, PUMP, TANK, COILS,
	BARRELS, CRATES, TUBES, FORKLIFT, COLUMN, TOOLS, GLASS, PLATES, HOSE, COUNT }
const LOW := Piece.TOOLS
## Setores: gerador, pé relativo a ele (px de mundo) e peça.
const SECTORS: Array[Vector4i] = [
	Vector4i(0, 170, -94, Piece.TRANSFORMER), Vector4i(0, -152, -120, Piece.PANEL), Vector4i(0, -196, 118, Piece.TURBINE),
	Vector4i(0, 118, 134, Piece.SPOOL),
	Vector4i(1, 70, -176, Piece.BOILER), Vector4i(1, -154, -104, Piece.MANIFOLD), Vector4i(1, 216, -92, Piece.COAL),
	Vector4i(1, -214, 198, Piece.BARRELS), Vector4i(1, 226, 70, Piece.COLUMN), Vector4i(1, 40, 104, Piece.PLATES),
	Vector4i(2, 8, -130, Piece.SWITCHGEAR), Vector4i(2, -176, -110, Piece.TOWER), Vector4i(2, 196, -128, Piece.TOWER),
	Vector4i(2, -190, 106, Piece.BATTERY), Vector4i(2, 170, 84, Piece.CRATES), Vector4i(2, 96, -70, Piece.GLASS),
	Vector4i(3, 122, -118, Piece.PUMP), Vector4i(3, 236, -20, Piece.TANK), Vector4i(3, -206, 122, Piece.COILS),
	Vector4i(3, -64, 216, Piece.TANK), Vector4i(3, -92, 92, Piece.HOSE),
]
## Ramais de cabo: gerador e a peça que ele alimenta.
const SPURS: Array[Vector2i] = [
	Vector2i(0, Piece.TRANSFORMER), Vector2i(0, Piece.PANEL), Vector2i(0, Piece.TURBINE),
	Vector2i(1, Piece.BOILER), Vector2i(1, Piece.MANIFOLD),
	Vector2i(2, Piece.SWITCHGEAR), Vector2i(2, Piece.BATTERY), Vector2i(2, Piece.TOWER),
	Vector2i(3, Piece.PUMP), Vector2i(3, Piece.TANK), Vector2i(3, Piece.COILS),
]
## Conjuntos do resto do mapa: número, pé relativo ao centro e peça. Os dois últimos são só vestígios.
const GROUPS: Array[Vector4i] = [
	# 0 depósito
	Vector4i(0, -96, -36, Piece.CRATES), Vector4i(0, 88, -52, Piece.TUBES), Vector4i(0, 24, 74, Piece.FORKLIFT), Vector4i(0, -84, 66, Piece.TOOLS),
	# 1 pátio de cabos
	Vector4i(1, -104, 24, Piece.SPOOL), Vector4i(1, -20, -76, Piece.SPOOL), Vector4i(1, 112, -20, Piece.BARRELS), Vector4i(1, 24, 84, Piece.PLATES),
	# 2 linha de saída
	Vector4i(2, -132, -60, Piece.TOWER), Vector4i(2, 124, 64, Piece.TOWER), Vector4i(2, 20, -46, Piece.TRANSFORMER), Vector4i(2, -60, 72, Piece.GLASS),
	# 3 casa de bombas
	Vector4i(3, -96, -64, Piece.PUMP), Vector4i(3, 100, -34, Piece.TANK), Vector4i(3, -70, 98, Piece.MANIFOLD), Vector4i(3, 76, 84, Piece.HOSE),
	# 4 caldeira morta
	Vector4i(4, 4, -74, Piece.BOILER), Vector4i(4, -132, 48, Piece.COAL), Vector4i(4, 126, 40, Piece.BARRELS), Vector4i(4, 4, 72, Piece.TOOLS),
	# 5 máquinas paradas
	Vector4i(5, -104, -44, Piece.TURBINE), Vector4i(5, 108, 30, Piece.COILS), Vector4i(5, -48, 78, Piece.PLATES),
	# 6 sala de comando abandonada
	Vector4i(6, -104, -44, Piece.PANEL), Vector4i(6, 74, -60, Piece.SWITCHGEAR), Vector4i(6, -88, 92, Piece.BATTERY), Vector4i(6, 60, 48, Piece.GLASS),
	# 7 nave de colunas
	Vector4i(7, -138, -78, Piece.COLUMN), Vector4i(7, 138, -78, Piece.COLUMN), Vector4i(7, -138, 88, Piece.COLUMN), Vector4i(7, 138, 88, Piece.COLUMN),
	Vector4i(7, 10, 12, Piece.PLATES),
	# 8 e 9 vestígios
	Vector4i(8, -30, 0, Piece.TOOLS), Vector4i(8, 70, 40, Piece.PLATES), Vector4i(9, 0, -30, Piece.HOSE), Vector4i(9, -60, 40, Piece.GLASS),
]
const GROUPS_FULL := 8
const GROUPS_N := 10
const CELL := 22 ## tiles por região
const TRIES := 6
const NEAR_START := 330.0 ## px livres em volta da chegada
const NEAR_GEN := 470.0 ## px de um gerador em que só valem as peças do setor
## Bases sólidas: peça, x relativo ao pé e raio. O y é BASE_Y acima do pé (o meio do bloco de concreto).
const BASES: Array[Vector3] = [
	Vector3(0, -54, 14), Vector3(0, -27, 15), Vector3(0, 0, 15), Vector3(0, 27, 15), Vector3(0, 54, 14),
	Vector3(1, -30, 13), Vector3(1, -8, 14), Vector3(1, 14, 14), Vector3(1, 36, 12),
	Vector3(2, -66, 15), Vector3(2, -40, 16), Vector3(2, -13, 16), Vector3(2, 14, 16), Vector3(2, 41, 16), Vector3(2, 66, 14),
	Vector3(3, -14, 13), Vector3(3, 12, 14),
	Vector3(12, -52, 15), Vector3(12, -26, 15), Vector3(12, 0, 15), Vector3(12, 26, 15), Vector3(12, 52, 15),
	Vector3(13, -42, 15), Vector3(13, -16, 16), Vector3(13, 12, 16), Vector3(13, 34, 14),
	Vector3(14, -58, 13), Vector3(14, -29, 14), Vector3(14, 0, 14), Vector3(14, 29, 14), Vector3(14, 58, 13),
	Vector3(15, -32, 10), Vector3(15, 34, 10), # a torre tem duas sapatas; dá para passar no meio
	Vector3(16, -58, 13), Vector3(16, -29, 14), Vector3(16, 0, 14), Vector3(16, 29, 14), Vector3(16, 56, 13),
	Vector3(17, -58, 13), Vector3(17, -29, 14), Vector3(17, 0, 14), Vector3(17, 29, 14), Vector3(17, 58, 13),
	Vector3(18, -56, 14), Vector3(18, -28, 15), Vector3(18, 0, 15), Vector3(18, 28, 15), Vector3(18, 56, 14),
	Vector3(19, -20, 20), Vector3(19, 0, 21), Vector3(19, 20, 20),
	Vector3(20, -52, 14), Vector3(20, -26, 14), Vector3(20, 0, 14), Vector3(20, 26, 14), Vector3(20, 52, 14),
	Vector3(21, -46, 15), Vector3(21, -16, 16), Vector3(21, 12, 16), Vector3(21, 36, 14), Vector3(21, 58, 13),
	Vector3(22, -50, 14), Vector3(22, -24, 14), Vector3(22, 4, 14), Vector3(22, 32, 15),
	Vector3(23, -62, 13), Vector3(23, -32, 14), Vector3(23, -2, 14), Vector3(23, 28, 14), Vector3(23, 54, 13),
	Vector3(24, -20, 15), Vector3(24, 8, 16), Vector3(24, 38, 15),
	Vector3(25, -8, 17), Vector3(25, 8, 17),
]
const BASE_Y := -4.0

static var gens := PackedVector2Array() ## centros, px de mundo
static var _fixed := PackedVector4Array() ## peças dos setores: pé, peça, setor (gerador + 1)
static var _from := PackedInt32Array()
static var _reach := PackedVector2Array() ## x do começo e do fim da base de cada peça
static var _cells: Dictionary = {} ## região -> peças sorteadas (PackedVector4Array); esvaziado ao passar de CELLS_MAX
const CELLS_MAX := 256
static var _seen := PackedByteArray()
static var _seen_at := Vector2i.ZERO
const SEEN := CELL + 16
static var _code := PackedByteArray() ## bits N E S W | gerador << 4
static var _step := PackedByteArray() ## tiles até o gerador (mod 256): a corrente anda por aqui


static func ensure() -> void:
	if not _code.is_empty():
		return
	_code.resize(SPAN * SPAN)
	_step.resize(SPAN * SPAN)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(-HALF, -HALF, SPAN, SPAN)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.default_compute_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.default_estimate_heuristic = AStarGrid2D.HEURISTIC_MANHATTAN
	grid.update()
	for ty in range(-HALF, HALF):
		for tx in range(-HALF, HALF):
			var at := Vector2i(tx, ty)
			if Gen.terrain(tx, ty) != Gen.FLOOR:
				grid.set_point_solid(at)
			else:
				# Peso em manchas de 3 tiles: o cabo contorna de leve, sem virar uma escada nem uma régua.
				grid.set_point_weight_scale(at, 1.0 + 2.2 * PmdHash.unit(floori(tx / 3.0), floori(ty / 3.0), 1490))
	_index_bases()
	var cfg: Dictionary = SiteTheme.of(SITE).event_cfg
	var tiles: Array = cfg["tiles"]
	for i in tiles.size():
		gens.append((Vector2(float(tiles[i][0]), float(tiles[i][1])) + Vector2(0.5, 0.5)) * float(Gen.TILE))
	# As máquinas dos setores ficam fora das rotas (no setor 0 o cabo passa por trás do painel, como no recorte aprovado).
	for p in SECTORS:
		var foot := gens[p.x] + Vector2(p.y, p.z)
		_fixed.append(Vector4(foot.x, foot.y, p.w, p.x + 1))
		if p.x > 0 and p.w < LOW:
			for tx in range(floori((foot.x + _reach[p.w].x) / Gen.TILE), floori((foot.x + _reach[p.w].y) / Gen.TILE) + 1):
				for ty: int in [floori((foot.y - 12.0) / Gen.TILE), floori(foot.y / Gen.TILE)]:
					grid.set_point_solid(Vector2i(tx, ty))
	for i in tiles.size():
		_lay(grid.get_id_path(Vector2i((gens[i] / Gen.TILE).floor()), Vector2i.ZERO), i)
	for spur in SPURS:
		for p in SECTORS:
			if p.x == spur.x and p.w == spur.y:
				var to := Vector2i(((gens[p.x] + Vector2(p.y, p.z - 8)) / Gen.TILE).floor())
				var shut := grid.is_point_solid(to)
				# Chega por uma ponta livre do bloco: abre a coluna do meio só para este ramal.
				for dy in [-1, 0, 1]:
					grid.set_point_solid(to + Vector2i(0, dy), Gen.terrain(to.x, to.y + dy) != Gen.FLOOR)
				_lay(grid.get_id_path(Vector2i((gens[p.x] / Gen.TILE).floor()), to), p.x)
				if shut:
					for dy in [-1, 0, 1]:
						grid.set_point_solid(to + Vector2i(0, dy))
				break


static func _index_bases() -> void:
	_from.resize(Piece.COUNT + 1)
	_reach.resize(Piece.COUNT)
	var k := 0
	for piece in Piece.COUNT:
		_from[piece] = k
		var span := Vector2(-40, 40)
		while k < BASES.size() and int(BASES[k].x) == piece:
			span = Vector2(BASES[k].y - BASES[k].z, maxf(BASES[k].y + BASES[k].z, 0.0)) if k == _from[piece] else Vector2(span.x, BASES[k].y + BASES[k].z)
			k += 1
		_reach[piece] = span
	_from[Piece.COUNT] = k


## Faixa [x, y) de BASES da peça.
static func bases_of(piece: int) -> Vector2i:
	return Vector2i(_from[piece], _from[piece + 1])


static func _lay(path: Array[Vector2i], gen: int) -> void:
	for i in path.size():
		var bits := 0
		for j: int in [i - 1, i + 1]:
			if j < 0 or j >= path.size():
				continue
			var d := path[j] - path[i]
			bits |= N if d.y < 0 else (S if d.y > 0 else (E if d.x > 0 else W))
		var o := _at(path[i].x, path[i].y)
		_code[o] = (_code[o] & 15) | bits | (gen << 4)
		_step[o] = i & 255


static func _at(tx: int, ty: int) -> int:
	return (ty + HALF) * SPAN + tx + HALF


static func inside(tx: int, ty: int) -> bool:
	return tx >= -HALF and ty >= -HALF and tx < HALF and ty < HALF


static func cable(tx: int, ty: int) -> int:
	return _code[_at(tx, ty)] if inside(tx, ty) else 0


static func cable_step(tx: int, ty: int) -> int:
	return _step[_at(tx, ty)] if inside(tx, ty) else 0


## Peças com o pé neste tile, no formato de SceneryDeco.tile. `z` = a célula grande `first` + código / 256, com o código
## = peça + 32 × setor (0 = fora de setor).
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	for p in _fixed:
		if floori(p.x / Gen.TILE) == tx and floori(p.y / Gen.TILE) == ty:
			spots.append(Vector3(p.x, p.y, first + (p.z + 32.0 * p.w) / 256.0))
	for p in region(floori(float(tx) / CELL), floori(float(ty) / CELL)):
		if floori(p.x / Gen.TILE) == tx and floori(p.y / Gen.TILE) == ty:
			spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Conjunto da região (função pura do lugar). Cabe inteiro nela, então o tile só consulta a sua.
static func region(cx: int, cy: int) -> PackedVector4Array:
	var key := Vector2i(cx, cy)
	if _cells.has(key):
		return _cells[key]
	if _cells.size() >= CELLS_MAX:
		_cells.clear()
	var out := PackedVector4Array()
	var roll := PmdHash.unit(cx, cy, 1491)
	if roll > 0.14:
		# Vizinhos em diagonal não repetem: o número anda com a posição e o hash só desloca.
		var set_n := posmod(cx * 3 + cy * 5 + int(PmdHash.unit(cx, cy, 1492) * 3.0), GROUPS_FULL) if roll > 0.34 else GROUPS_FULL + int(roll * 100.0) % 2
		# De alguns lugares sorteados na região, fica o que acomoda mais peças do conjunto.
		_seen.resize(SEEN * SEEN)
		_seen.fill(0)
		_seen_at = Vector2i(cx * CELL - 8, cy * CELL - 8)
		var full := 0
		for g in GROUPS:
			full += int(g.x == set_n)
		for turn in TRIES:
			if out.size() == full:
				break
			var mid := (Vector2(cx, cy) + Vector2(0.5, 0.5)) * float(CELL * Gen.TILE)
			mid += Vector2(PmdHash.unit(cx, cy, 1493 + turn * 2) - 0.5, PmdHash.unit(cx, cy, 1494 + turn * 2) - 0.5) * 10.0 * Gen.TILE
			mid = (mid / 2.0).round() * 2.0
			var got := PackedVector4Array()
			for g in GROUPS:
				if g.x == set_n and _fits(mid + Vector2(g.y, g.z), g.w):
					got.append(Vector4(mid.x + g.y, mid.y + g.z, g.w, 0.0))
			if got.size() > out.size():
				out = got
	_cells[key] = out
	return out


## Chão livre com folga: dois tiles até a parede ou o líquido, um até o cabo, dois até altar e baú.
static func _fits(foot: Vector2, piece: int) -> bool:
	if foot.length_squared() < NEAR_START * NEAR_START:
		return false
	for g in gens:
		if foot.distance_squared_to(g) < NEAR_GEN * NEAR_GEN:
			return false
	# O altar atrás da peça ficaria coberto pelo desenho dela: nada até o alto.
	if piece < LOW:
		for ty in range(floori((foot.y - 124.0) / Gen.TILE), floori(foot.y / Gen.TILE)):
			for tx in range(floori((foot.x - 80.0) / Gen.TILE), floori((foot.x + 80.0) / Gen.TILE) + 1):
				if Gen.terrain(tx, ty) == Gen.FLOOR and not _free(tx, ty):
					return false
	var pad := 1 if piece >= LOW else 2
	var x0 := floori((foot.x + _reach[piece].x) / Gen.TILE)
	var x1 := floori((foot.x + _reach[piece].y) / Gen.TILE)
	var y0 := floori((foot.y - 20.0) / Gen.TILE)
	var y1 := floori((foot.y + 8.0) / Gen.TILE)
	for ty in range(y0 - pad, y1 + pad + 1):
		for tx in range(x0 - pad, x1 + pad + 1):
			if not _free(tx, ty):
				return false
			if tx >= x0 - 1 and tx <= x1 + 1 and ty >= y0 - 1 and ty <= y1 + 1 and cable(tx, ty) != 0:
				return false
	return true


## Chão sem altar nem baú, lembrado durante o sorteio da região (as tentativas olham os mesmos tiles).
static func _free(tx: int, ty: int) -> bool:
	var i := (ty - _seen_at.y) * SEEN + tx - _seen_at.x
	if _seen[i] == 0:
		_seen[i] = 2 if Gen.terrain(tx, ty) != Gen.FLOOR or Gen.special_at(tx, ty) >= 0 or Gen.chest_at(tx, ty, 4.0) >= 0 else 1
	return _seen[i] == 1
