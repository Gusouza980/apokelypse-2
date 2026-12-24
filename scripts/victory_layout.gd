class_name VictoryLayout
extends RefCounted

## Terreno da Estrada Vitória (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, 6.4). O mapa inteiro é rocha, menos:
## - três salões fechados, um ao norte do outro (HALLS); os muros soltos de dentro são os do sorteio do WorldGen, e os lagos
##   do sorteio viram chão no primeiro salão e lava nos outros dois;
## - entre um salão e o seguinte, a sala de cada porta (ROOMS), com a passagem do sul e a do norte; a sala secreta fica entre
##   as duas portas do primeiro portão e não tem saída;
## - uma crista de rocha no segundo salão: fenda estreita no meio ou volta larga pelo leste (CRESTS).
## `tile` é função pura do tile e do estado da run (portas e desabamento). Quem muda o estado (VictoryClimb) pede ao
## ClearingMap para refazer os pedaços. Coordenadas em tiles; o norte é y negativo.

const SITE := "victory_road"
const Gen := preload("res://scripts/world_gen.gd")
const HALLS: Array[Rect2i] = [Rect2i(-44, -30, 88, 60), Rect2i(-44, -116, 88, 64), Rect2i(-44, -202, 88, 64)]
## Borda norte do salão de cada portão; a faixa de rocha com as salas tem BAND tiles.
const GATE_Y: PackedInt32Array = [-30, -116]
const BAND := 22
## Salas: portão (y sai de GATE_Y) e x do centro. A última é a secreta.
enum { LEFT_1, RIGHT_1, LEFT_2, RIGHT_2, SECRET }
const ROOM_GATE: PackedInt32Array = [0, 0, 1, 1, 0]
const ROOM_X: PackedInt32Array = [-20, 20, -20, 20, 0]
const ROOM_HALF := Vector2i(8, 5)
const SECRET_HALF := Vector2i(6, 4)
const ROOM_DY := -11 ## centro da sala a partir de GATE_Y
const PASS := 2 ## meia largura da passagem
const SOUTH_DOOR := Vector2i(-3, -2) ## linhas da porta do sul e da do norte, a partir de GATE_Y
const NORTH_DOOR := Vector2i(-20, -19)
const CREST := Rect2i(-44, -95, 88, 5)
const CREST_GAPS: Array[Vector2i] = [Vector2i(-1, 2), Vector2i(25, 39)] ## x inicial e final (fora): fenda e volta larga
const NEVER := 1 << 20

static var south := PackedByteArray([0, 0, 0, 0, 0]) ## 1: porta aberta
static var north := PackedByteArray([0, 0, 0, 0, 0])
static var buried := NEVER ## daqui para o sul, tudo é entulho
static var hall := 0 ## salão em que o jogador está (onde a horda pode nascer)


## Começo de run.
static func begin() -> void:
	south = PackedByteArray([0, 0, 0, 0, 0])
	north = PackedByteArray([0, 0, 0, 0, 0])
	buried = NEVER
	hall = 0


static func tile(tx: int, ty: int) -> int:
	if ty >= buried:
		return Gen.WALL
	for h in HALLS.size():
		if HALLS[h].has_point(Vector2i(tx, ty)):
			return _hall_tile(h, tx, ty)
	for r in ROOM_X.size():
		if _in_room(r, tx, ty):
			return Gen.FLOOR
	return Gen.WALL


static func _hall_tile(h: int, tx: int, ty: int) -> int:
	if near_gate(tx, ty):
		return Gen.FLOOR
	var b := HALLS[h]
	var edge := mini(mini(tx - b.position.x, b.end.x - 1 - tx), mini(ty - b.position.y, b.end.y - 1 - ty))
	if edge < 1 or float(edge) < 1.0 + 5.0 * Gen.fbm(float(tx) / 6.0, float(ty) / 6.0, Gen.SEED + 909):
		return Gen.WALL
	if h == 1:
		var gap := crest_gap(tx)
		if CREST.has_point(Vector2i(tx, ty)):
			return Gen.FLOOR if gap else Gen.WALL
		if gap and CREST.grow(3).has_point(Vector2i(tx, ty)):
			return Gen.FLOOR
	var base := Gen.base_terrain(tx, ty)
	return Gen.FLOOR if base == Gen.LIQUID and h == 0 else base


static func crest_gap(tx: int) -> bool:
	for g in CREST_GAPS:
		if tx >= g.x and tx < g.y:
			return true
	return false


## Chão garantido na frente de cada porta, dos dois lados do portão.
static func near_gate(tx: int, ty: int) -> bool:
	for r in ROOM_X.size():
		if absi(tx - ROOM_X[r]) > PASS + 2:
			continue
		var g := GATE_Y[ROOM_GATE[r]]
		if (ty >= g and ty < g + 8) or (r != SECRET and ty < g - BAND and ty >= g - BAND - 8):
			return true
	return false


static func center(r: int) -> Vector2i:
	return Vector2i(ROOM_X[r], GATE_Y[ROOM_GATE[r]] + ROOM_DY)


static func half(r: int) -> Vector2i:
	return SECRET_HALF if r == SECRET else ROOM_HALF


static func _in_room(r: int, tx: int, ty: int) -> bool:
	var c := center(r)
	var hf := half(r)
	var dx := tx - c.x
	if absi(dx) <= hf.x and absi(ty - c.y) <= hf.y:
		return true
	if dx < -PASS or dx >= PASS:
		return false
	var dy := ty - GATE_Y[ROOM_GATE[r]]
	if ty > c.y and dy < 0:
		return south[r] == 1 or dy < SOUTH_DOOR.x or dy > SOUTH_DOOR.y
	if r != SECRET and ty < c.y and dy >= -BAND:
		return north[r] == 1 or dy < NORTH_DOOR.x or dy > NORTH_DOOR.y
	return false


## Tiles de uma porta (para refazer o terreno e para o desenho).
static func door_rect(r: int, is_north: bool) -> Rect2i:
	var rows := NORTH_DOOR if is_north else SOUTH_DOOR
	return Rect2i(ROOM_X[r] - PASS, GATE_Y[ROOM_GATE[r]] + rows.x, PASS * 2, rows.y - rows.x + 1)


static func door_px(r: int, is_north: bool) -> Vector2:
	var d := door_rect(r, is_north)
	return (Vector2(d.position) + Vector2(d.size) * 0.5) * 32.0


## Sala em que o ponto está, passada a porta do sul (−1: nenhuma).
static func room_at(p: Vector2) -> int:
	var t := Vector2i((p / 32.0).floor())
	for r in ROOM_X.size():
		var c := center(r)
		var hf := half(r)
		if absi(t.x - c.x) <= hf.x and absi(t.y - c.y) <= hf.y:
			return r
	return -1


static func room_px(r: int) -> Vector2:
	return (Vector2(center(r)) + Vector2(0.5, 0.5)) * 32.0


static func hall_at(p: Vector2) -> int:
	var t := Vector2i((p / 32.0).floor())
	for h in HALLS.size():
		if HALLS[h].has_point(t):
			return h
	return -1


static func same_hall(p: Vector2) -> bool:
	return hall_at(p) == hall and p.y < float(buried) * 32.0


## Nascimento quando o anel em volta de `from` só dá em rocha: o chão do salão, num sorteio, o mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var b := HALLS[hall]
	var bottom := mini(b.end.y, buried)
	var best := from
	var best_d := -INF
	for _k in 24:
		var t := Vector2i(rng.randi_range(b.position.x, b.end.x - 1), rng.randi_range(b.position.y, bottom - 1))
		if Gen.terrain(t.x, t.y) != Gen.FLOOR:
			continue
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best


## A linha de tiles `ty` cai na faixa de rocha de um portão (onde ficam as salas)?
static func in_gate(ty: int) -> bool:
	for g in GATE_Y:
		if ty <= g and ty >= g - BAND:
			return true
	return false
