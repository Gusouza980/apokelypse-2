class_name MahoganyLayout
extends RefCounted

## Terreno do Ginásio de Mahogany (plano docs/plans/2026-12-24-johto.md, J11): a casa de inverno do Pryce. No meio, o pátio de ardósia;
## em volta, um corredor de tábuas que liga tudo; nos cantos, a loja de lembranças falsa (noroeste), a casa de banho (nordeste), o jardim
## ninja (sudoeste) e o salão do mestre (sudeste); ao norte, a câmara fria que a Equipe Rocket escondia, com os geradores. Dez
## fogareiros (HEARTHS) e cinco blocos de gelo com carga (LOOT). `tile` é função pura; `opened` e `burst` só mudam as peças.
## Coordenadas em tiles; norte é y negativo.

const SITE := "mahogany_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -32, 88, 64)
## Divisórias: a face tem 2 tiles e o telhado, 1.
const WALLS: Array[Rect2i] = [Rect2i(-44, -14, 11, 3), Rect2i(-26, -14, 8, 3), Rect2i(33, -14, 11, 3), Rect2i(18, -14, 8, 3),
	Rect2i(-44, 12, 11, 3), Rect2i(-26, 12, 8, 3), Rect2i(33, 12, 11, 3), Rect2i(18, 12, 8, 3),
	Rect2i(-18, -32, 2, 9), Rect2i(16, -32, 2, 9), Rect2i(-18, 23, 2, 9), Rect2i(16, 23, 2, 9)]
## Tile do pé de cada fogareiro.
const HEARTHS: Array[Vector2i] = [Vector2i(4, -4), Vector2i(-31, -21), Vector2i(0, -21), Vector2i(30, -21), Vector2i(-34, 0), Vector2i(34, 0),
	Vector2i(-31, 22), Vector2i(30, 22), Vector2i(0, 21), Vector2i(-12, 6)]
const WARM_R := 100.0 ## px do calor e da poça
## Blocos de gelo: tile do pé e o que há dentro.
enum { CHEST, FRUIT, GEMS }
const LOOT: Array[Vector3i] = [Vector3i(-40, -24, CHEST), Vector3i(11, -27, GEMS), Vector3i(40, -24, FRUIT), Vector3i(-40, 27, CHEST), Vector3i(40, 27, GEMS)]
const GENERATORS: Array[Vector2i] = [Vector2i(-7, -30), Vector2i(6, -30)]

static var opened := 0 ## bits: blocos já partidos
static var burst := false ## virada: os geradores estouraram


## Começo de run.
static func begin() -> void:
	opened = 0
	burst = false


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if not HALL.has_point(t):
		return Gen.WALL
	for r in WALLS:
		if r.has_point(t):
			return Gen.WALL
	return Gen.FLOOR


static func px(t: Vector2i) -> Vector2:
	return Vector2(t) * 32.0 + Vector2(16, 24)


static func hearth_px(i: int) -> Vector2:
	return px(HEARTHS[i])


static func loot_px(i: int) -> Vector2:
	return px(Vector2i(LOOT[i].x, LOOT[i].y))


static func inside(p: Vector2) -> bool:
	return tile(floori(p.x / 32.0), floori(p.y / 32.0)) == Gen.FLOOR


## Nascimento quando o anel em volta de `from` só dá em parede: piso da casa o mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	for _k in 24:
		var p := (Vector2(rng.randi_range(HALL.position.x + 1, HALL.end.x - 2), rng.randi_range(HALL.position.y + 1, HALL.end.y - 2)) + Vector2(0.5, 0.5)) * 32.0
		if not inside(p):
			continue
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best
