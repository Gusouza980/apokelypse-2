class_name SproutLayout
extends RefCounted

## Terreno da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1): um andar inteiro da torre, fechado por parede.
## - HALL é o salão; WALLS são as divisórias de papel que separam as quatro salas dos cantos (vãos de 7 tiles ou mais);
## - GAPS são os rombos do assoalho (WorldGen.LIQUID): quem cai neles leva dano e volta, a horda morre;
## - no meio de cada rombo há uma ilha com prêmio, e a ponte dela (BRIDGES) só corre para o lugar quando o piso pende para o
##   lado do rombo.
## `tile` é função pura do tile e de `bridges`. Quem muda as pontes (SproutSway) pede ao ClearingMap para refazer o pedaço.
## Coordenadas em tiles; o norte é y negativo.

const SITE := "sprout_tower"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-40, -37, 80, 60)
## Pé do pilar central, em px.
const PILLAR := Vector2(0, -224)
const WALLS: Array[Rect2i] = [
	Rect2i(-40, -20, 9, 2), Rect2i(-24, -20, 8, 2), Rect2i(-18, -37, 2, 9),
	Rect2i(31, -20, 9, 2), Rect2i(16, -20, 8, 2), Rect2i(16, -37, 2, 9),
	Rect2i(-40, 6, 9, 2), Rect2i(-24, 6, 8, 2), Rect2i(-18, 14, 2, 9),
	Rect2i(31, 6, 9, 2), Rect2i(16, 6, 8, 2), Rect2i(16, 14, 2, 9)]
enum { EAST, WEST, NORTH, SOUTH }
const DIRS: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]
const GAPS: Array[Rect2i] = [Rect2i(22, -12, 12, 11), Rect2i(-34, -12, 12, 11), Rect2i(-6, -33, 12, 10), Rect2i(-6, 9, 12, 10)]
const ISLANDS: Array[Rect2i] = [Rect2i(27, -9, 5, 5), Rect2i(-32, -9, 5, 5), Rect2i(-2, -31, 5, 4), Rect2i(-2, 13, 5, 4)]
const BRIDGES: Array[Rect2i] = [Rect2i(22, -8, 5, 3), Rect2i(-27, -8, 5, 3), Rect2i(-1, -27, 3, 4), Rect2i(-1, 9, 3, 4)]

static var bridges := PackedByteArray([0, 0, 0, 0]) ## 1: a ponte está no lugar


## Começo de run.
static func begin() -> void:
	bridges = PackedByteArray([0, 0, 0, 0])


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if not HALL.has_point(t):
		return Gen.WALL
	for w in WALLS:
		if w.has_point(t):
			return Gen.WALL
	var g := gap_at(t)
	if g < 0 or ISLANDS[g].has_point(t) or (bridges[g] == 1 and BRIDGES[g].has_point(t)):
		return Gen.FLOOR
	return Gen.LIQUID


static func gap_at(t: Vector2i) -> int:
	for g in GAPS.size():
		if GAPS[g].has_point(t):
			return g
	return -1


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func px(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position) * 32.0, Vector2(r.size) * 32.0)


## O ponto está sobre a ponte `g` ou na ilha dela?
static func beyond(g: int, p: Vector2) -> bool:
	var t := tile_of(p)
	return ISLANDS[g].has_point(t) or BRIDGES[g].has_point(t)


static func inside(p: Vector2) -> bool:
	return HALL.has_point(tile_of(p))


## Nascimento quando o anel em volta de `from` só dá em parede: chão do salão o mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	for _k in 24:
		var t := Vector2i(rng.randi_range(HALL.position.x + 1, HALL.end.x - 2), rng.randi_range(HALL.position.y + 1, HALL.end.y - 2))
		if tile(t.x, t.y) != Gen.FLOOR or gap_at(t) >= 0:
			continue
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best
