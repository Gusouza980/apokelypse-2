class_name CianwoodLayout
extends RefCounted

## Terreno do Ginásio de Cianwood (plano docs/plans/2026-12-24-johto.md, J8): um dojo aberto na rocha, com a cachoeira ao norte e o
## mar ao sul. A represa solta a água por dois leitos secos, que são piso comum: a horda e o jogador andam neles, e cheios eles só
## empurram. O do Bambuzal (oeste) é longo e faz quatro curvas; o do Rochedo (leste) é curto e quase reto. As pontes passam por cima.
## Cada leito é uma fila de trechos (`segs`): retas e quartos de volta. `course` diz a distância já corrida pela água e o rumo dela, e
## é a mesma conta do piso (terrain_cianwood.gdshaderinc). Coordenadas em tiles; norte é y negativo. Funções puras do tile.

const SITE := "cianwood_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -32, 88, 64)
const BASIN := Rect2i(-16, -28, 32, 2)
const BED := 5 ## largura do leito
const TURN := BED * PI * 0.25 ## tiles que o meio da água anda num quarto de volta
## Paredes: a represa e os costões que entram no salão.
const WALLS: Array[Rect2i] = [Rect2i(-20, -26, 40, 2), Rect2i(-20, -32, 40, 4), Rect2i(-20, -32, 4, 6), Rect2i(16, -32, 4, 6), Rect2i(-44, -32, 5, 7), Rect2i(-44, -25, 2, 9),
	Rect2i(38, -32, 6, 5), Rect2i(41, -27, 3, 12), Rect2i(-44, 6, 3, 9), Rect2i(41, 4, 3, 10), Rect2i(28, -32, 5, 3), Rect2i(-31, -32, 6, 3)]
## Trechos: rumo da reta, ou de que rumo para que rumo a água vira.
enum { SOUTH, WEST, EAST, S_W, W_S, S_E, E_S }
const RUNS: Array[Array] = [
	[[Rect2i(-14, -24, 5, 6), SOUTH], [Rect2i(-14, -18, 5, 5), S_W], [Rect2i(-28, -18, 14, 5), WEST], [Rect2i(-33, -18, 5, 5), W_S],
		[Rect2i(-33, -13, 5, 13), SOUTH], [Rect2i(-33, 0, 5, 5), S_E], [Rect2i(-28, 0, 10, 5), EAST], [Rect2i(-18, 0, 5, 5), E_S], [Rect2i(-18, 5, 5, 27), SOUTH]],
	[[Rect2i(10, -24, 5, 10), SOUTH], [Rect2i(10, -14, 5, 5), S_E], [Rect2i(15, -14, 4, 5), EAST], [Rect2i(19, -14, 5, 5), E_S], [Rect2i(19, -9, 5, 41), SOUTH]]]
## Quina de dentro de cada volta, em fração do quadrado dela, por tipo de trecho.
const PIVOT: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2(0, 0), Vector2(1, 1), Vector2(1, 0), Vector2(0, 1)]
## Pontes: atravessam o leito inteiro. Quem está nelas fica a salvo; quem a água já traz passa por baixo.
const BRIDGES: Array[Rect2i] = [Rect2i(-23, -18, 3, 5), Rect2i(-33, -8, 5, 3), Rect2i(-18, 13, 5, 3), Rect2i(19, -3, 5, 3), Rect2i(19, 18, 5, 3)]
## Lagos rasos do jardim: só enfeite, fundos e parados.
const PONDS: Array[Rect2i] = [Rect2i(-40, -9, 4, 5), Rect2i(33, 18, 5, 4)]
## Alavancas: tile do pé e leito. Três por leito, na margem.
const LEVERS: Array[Vector3i] = [Vector3i(-8, -21, 0), Vector3i(-25, -10, 0), Vector3i(-11, 7, 0), Vector3i(8, -21, 1), Vector3i(16, 2, 1), Vector3i(26, 15, 1)]
## Onde a água larga a carga de cada leito: a margem de dentro.
const LANDING: Array[Vector2i] = [Vector2i(-10, 11), Vector2i(16, 11)]
const COAST_STEP := 2
## Primeira linha de mar, a cada COAST_STEP colunas a partir de HALL.position.x. Na boca dos leitos a rocha vai até o fim.
const COAST: Array[int] = [28, 28, 29, 29, 28, 29, 30, 30, 31, 31, 30, 31, 32, 32, 32, 31, 30, 30, 29, 29, 30, 29,
	29, 30, 30, 31, 30, 29, 30, 31, 32, 32, 32, 32, 31, 30, 29, 29, 28, 29, 28, 28, 29, 28]

## Trechos em ordem (o canal A do mapa guarda o índice + 1): origem ou quina de dentro, distância no começo e tipo.
static var segs := PackedVector4Array()
static var rects: Array[Rect2i] = []
static var bed_of := PackedInt32Array()
static var total := PackedFloat32Array() ## comprimento de cada leito
## Estado da run que o desenho das peças lê: alavancas puxadas e represa quebrada.
static var pulled := PackedByteArray([0, 0])


## Começo de run.
static func begin() -> void:
	pulled = PackedByteArray([0, 0])
	if not segs.is_empty():
		return
	for b in RUNS.size():
		var s := 0.0
		for run: Array in RUNS[b]:
			var r: Rect2i = run[0]
			var kind: int = run[1]
			var o := Vector2(r.position)
			if kind == WEST:
				o.x += r.size.x
			elif kind >= S_W:
				o += PIVOT[kind] * BED
			segs.append(Vector4(o.x, o.y, s, kind))
			rects.append(r)
			bed_of.append(b)
			s += TURN if kind >= S_W else float(r.size.x if kind != SOUTH else r.size.y)
		total.append(s)


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if ty >= HALL.position.y and ty >= coast(tx):
		return Gen.LIQUID
	if not HALL.has_point(t):
		return Gen.WALL
	if BASIN.has_point(t):
		return Gen.LIQUID
	for r in WALLS:
		if r.has_point(t):
			return Gen.WALL
	for r in PONDS:
		if r.has_point(t):
			return Gen.LIQUID
	return Gen.FLOOR


static func coast(tx: int) -> int:
	if tx < HALL.position.x or tx >= HALL.end.x:
		return HALL.end.y - 2 if tx < HALL.end.x + 30 and tx > HALL.position.x - 30 else HALL.end.y
	return COAST[(tx - HALL.position.x) / COAST_STEP]


## Trecho do tile (−1: fora dos leitos).
static func seg(t: Vector2i) -> int:
	for i in rects.size():
		if rects[i].has_point(t):
			return i
	return -1


static func bed(t: Vector2i) -> int:
	var i := seg(t)
	return bed_of[i] if i >= 0 else -1


static func bridge(t: Vector2i) -> bool:
	for r in BRIDGES:
		if r.has_point(t):
			return true
	return false


## Num ponto do trecho `i`, em tiles: distância corrida pela água e rumo (z e y do vetor são o rumo).
static func course(i: int, p: Vector2) -> Vector3:
	var g := segs[i]
	var d := p - Vector2(g.x, g.y)
	match int(g.w):
		SOUTH:
			return Vector3(g.z + d.y, 0, 1)
		WEST:
			return Vector3(g.z - d.x, -1, 0)
		EAST:
			return Vector3(g.z + d.x, 1, 0)
		S_W:
			return _turn(g.z, d.y, d.x, Vector2(-d.y, d.x))
		W_S:
			return _turn(g.z, -d.x, -d.y, Vector2(d.y, -d.x))
		S_E:
			return _turn(g.z, d.y, -d.x, Vector2(d.y, -d.x))
	return _turn(g.z, d.x, -d.y, Vector2(-d.y, d.x))


static func _turn(s: float, across: float, along: float, dir: Vector2) -> Vector3:
	var n := dir.normalized()
	return Vector3(s + TURN * atan2(across, along) / (PI * 0.5), n.x, n.y)


## O meio do leito `b` a `s` tiles da represa, em px, e o rumo da água ali.
static func at(b: int, s: float) -> Vector4:
	for i in range(segs.size() - 1, -1, -1):
		if bed_of[i] != b or (s < segs[i].z and i > 0 and bed_of[i - 1] == b):
			continue
		var g := segs[i]
		var u := s - g.z
		var half := BED * 0.5
		var kind := int(g.w)
		var o := Vector2(g.x, g.y)
		if kind == SOUTH:
			return _spot(o + Vector2(half, u), Vector2.DOWN)
		if kind == WEST:
			return _spot(o + Vector2(-u, half), Vector2.LEFT)
		if kind == EAST:
			return _spot(o + Vector2(u, half), Vector2.RIGHT)
		var a := clampf(u / TURN, 0.0, 1.0) * PI * 0.5
		match kind:
			S_W:
				return _spot(o + Vector2(cos(a), sin(a)) * half, Vector2(-sin(a), cos(a)))
			W_S:
				return _spot(o + Vector2(-sin(a), -cos(a)) * half, Vector2(-cos(a), sin(a)))
			S_E:
				return _spot(o + Vector2(-cos(a), sin(a)) * half, Vector2(sin(a), cos(a)))
		return _spot(o + Vector2(sin(a), -cos(a)) * half, Vector2(cos(a), sin(a)))
	return Vector4.ZERO


static func _spot(p: Vector2, dir: Vector2) -> Vector4:
	return Vector4(p.x * 32.0, p.y * 32.0, dir.x, dir.y)


static func lever_px(i: int) -> Vector2:
	return Vector2(LEVERS[i].x, LEVERS[i].y) * 32.0 + Vector2(16, 24)


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func inside(p: Vector2) -> bool:
	var t := tile_of(p)
	return tile(t.x, t.y) == Gen.FLOOR


## Nascimento quando o anel em volta de `from` só dá em parede ou mar: piso do dojo o mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	for _k in 24:
		var t := Vector2i(rng.randi_range(HALL.position.x + 1, HALL.end.x - 2), rng.randi_range(HALL.position.y + 1, HALL.end.y - 2))
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
		if not inside(p):
			continue
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best
