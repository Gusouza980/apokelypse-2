class_name SilverLayout
extends RefCounted

## Terreno do Monte Prateado (plano docs/plans/2026-12-24-johto.md, J15). Quatro trechos, um ao norte do outro (STAGES): a mata
## nevada no pé, a gruta de prata, a encosta aberta e o cume. Entre um e o seguinte, um acampamento (CAMPS) com a passagem do sul e a
## do norte. A subida não tem volta: o que ficou para trás é neve (`buried`). Na encosta e no cume a borda não é muro, é o vazio
## sobre as nuvens (SilverArt.zone diz ao chão qual desenhar); para o corpo, é igual: não se passa.
## `tile` é função pura do tile e do estado da run; quem muda o estado (SilverClimb) pede ao ClearingMap para refazer os pedaços.
## Coordenadas em tiles; o norte é y negativo.

const SITE := "mt_silver"
const Gen := preload("res://scripts/world_gen.gd")
enum { FOREST, CAVE, SLOPE, SUMMIT, CAMP }
const STAGES: Array[Rect2i] = [Rect2i(-42, -26, 84, 54), Rect2i(-40, -100, 80, 52), Rect2i(-48, -182, 96, 60), Rect2i(-26, -240, 52, 36)]
const CAMPS := 3
const BAND := 22 ## tiles de rocha entre dois trechos
const CAMP_DY := -11 ## centro do acampamento a partir da borda norte do trecho
const CAMP_HALF := Vector2i(9, 5)
const PASS := 2 ## meia largura da passagem
const SOUTH_DOOR := Vector2i(-3, -2) ## linhas de cada porta, a partir da borda norte
const NORTH_DOOR := Vector2i(-20, -19)
const NEVER := 1 << 20

static var south := PackedByteArray([0, 0, 0]) ## 1: passagem aberta
static var north := PackedByteArray([0, 0, 0])
static var buried := NEVER
static var stage := 0 ## trecho em que o jogador está (onde a horda pode nascer)


static func begin() -> void:
	south = PackedByteArray([0, 0, 0])
	north = PackedByteArray([0, 0, 0])
	buried = NEVER
	stage = 0


static func top(s: int) -> int:
	return STAGES[s].position.y


static func tile(tx: int, ty: int) -> int:
	if ty >= buried:
		return Gen.WALL
	var t := Vector2i(tx, ty)
	for s in STAGES.size():
		if STAGES[s].has_point(t):
			return _stage_tile(s, tx, ty)
	return Gen.FLOOR if _in_camp(tx, ty) else Gen.WALL


## Borda torta de cada trecho; o miolo é todo chão, e as peças sólidas são as de SilverArt.
static func _stage_tile(s: int, tx: int, ty: int) -> int:
	if near_gate(tx, ty):
		return Gen.FLOOR
	var b := STAGES[s]
	var edge := mini(mini(tx - b.position.x, b.end.x - 1 - tx), mini(ty - b.position.y, b.end.y - 1 - ty))
	return Gen.WALL if edge < 1 or float(edge) < 1.0 + 5.0 * Gen.fbm(float(tx) / 7.0, float(ty) / 7.0, 1520) else Gen.FLOOR


## Chão garantido na boca de cada passagem.
static func near_gate(tx: int, ty: int) -> bool:
	if absi(tx) > PASS + 6:
		return false
	for c in CAMPS:
		var g := top(c)
		if (ty >= g and ty < g + 8) or (ty < g - BAND and ty >= g - BAND - 8):
			return true
	return false


static func center(c: int) -> Vector2i:
	return Vector2i(0, top(c) + CAMP_DY)


static func _in_camp(tx: int, ty: int) -> bool:
	for c in CAMPS:
		var g := top(c)
		if ty >= g or ty < g - BAND:
			continue
		var m := center(c)
		var dx := absi(tx - m.x)
		var dy := ty - m.y
		if dx <= CAMP_HALF.x - maxi(0, absi(dy) - 3) and absi(dy) <= CAMP_HALF.y:
			return true
		if tx < -PASS or tx >= PASS:
			return false
		var row := ty - g
		if dy > 0:
			return south[c] == 1 or row < SOUTH_DOOR.x or row > SOUTH_DOOR.y
		return north[c] == 1 or row < NORTH_DOOR.x or row > NORTH_DOOR.y
	return false


static func door_rect(c: int, is_north: bool) -> Rect2i:
	var rows := NORTH_DOOR if is_north else SOUTH_DOOR
	return Rect2i(-PASS, top(c) + rows.x, PASS * 2, rows.y - rows.x + 1)


static func door_px(c: int, is_north: bool) -> Vector2:
	var d := door_rect(c, is_north)
	return (Vector2(d.position) + Vector2(d.size) * 0.5) * 32.0


static func camp_px(c: int) -> Vector2:
	return (Vector2(center(c)) + Vector2(0.0, 0.5)) * 32.0


## Acampamento em que o ponto está, passada a porta do sul (−1: nenhum).
static func camp_at(p: Vector2) -> int:
	var t := Vector2i((p / 32.0).floor())
	for c in CAMPS:
		var m := center(c)
		if absi(t.x - m.x) <= CAMP_HALF.x and absi(t.y - m.y) <= CAMP_HALF.y:
			return c
	return -1


static func stage_at(p: Vector2) -> int:
	var t := Vector2i((p / 32.0).floor())
	for s in STAGES.size():
		if STAGES[s].has_point(t):
			return s
	return -1


static func same_stage(p: Vector2) -> bool:
	return stage_at(p) == stage and p.y < float(buried) * 32.0


static func inside(p: Vector2) -> bool:
	return tile(floori(p.x / 32.0), floori(p.y / 32.0)) == Gen.FLOOR


## Nascimento quando o anel em volta de `from` só dá em rocha ou vazio: chão do trecho o mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var b := STAGES[stage]
	var best := from
	var best_d := -INF
	for _k in 24:
		var t := Vector2i(rng.randi_range(b.position.x, b.end.x - 1), rng.randi_range(b.position.y, b.end.y - 1))
		if tile(t.x, t.y) != Gen.FLOOR:
			continue
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best


## A linha de tiles cai na faixa de um acampamento?
static func in_band(ty: int) -> bool:
	for c in CAMPS:
		if ty < top(c) and ty >= top(c) - BAND:
			return true
	return false
