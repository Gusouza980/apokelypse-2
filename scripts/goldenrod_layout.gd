class_name GoldenrodLayout
extends RefCounted

## Terreno do Ginásio de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5): a galeria da cidade, um salão fechado com lojas em
## volta. Tudo que é parede (o salão, as divisórias FRONTS, os pilares POSTS, os quiosques KIOSKS e as vitrines CASES) é
## retângulo alinhado ao tile: a Miltank que rola ricocheteia em ângulo exato (GoldenrodPath). Uma vitrine quebrada vira piso;
## nada no mapa fecha passagem. `tile` é função pura do tile e de `broken`. Coordenadas em tiles; o norte é y negativo.

const SITE := "goldenrod_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -32, 88, 64)
## Divisórias com fachada de loja: pelúcias, leiteria, jogos e ginásio.
const FRONTS: Array[Rect2i] = [Rect2i(-44, -14, 8, 3), Rect2i(36, -14, 8, 3), Rect2i(-44, 11, 8, 3), Rect2i(36, 11, 8, 3)]
## Pilares de espelho; os quatro últimos saem da parede e separam os cantos do corredor.
const POSTS: Array[Rect2i] = [Rect2i(-14, -11, 2, 3), Rect2i(12, -11, 2, 3), Rect2i(-14, 8, 2, 3), Rect2i(12, 8, 2, 3),
	Rect2i(-18, -32, 2, 6), Rect2i(16, -32, 2, 6), Rect2i(-18, 27, 2, 5), Rect2i(16, 27, 2, 5)]
const KIOSKS: Array[Rect2i] = [Rect2i(-3, -21, 6, 3), Rect2i(-32, -2, 6, 3), Rect2i(26, -2, 6, 3), Rect2i(-3, 18, 6, 3)]
## Vitrines com o prêmio dentro.
const CASES: Array[Rect2i] = [Rect2i(-25, -20, 4, 3), Rect2i(21, -20, 4, 3), Rect2i(-25, 17, 4, 3), Rect2i(21, 17, 4, 3)]
enum { WHOLE, CRACKED, OPEN }

static var broken := PackedByteArray([0, 0, 0, 0]) ## estado de cada vitrine


## Começo de run.
static func begin() -> void:
	broken = PackedByteArray([0, 0, 0, 0])


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if not HALL.has_point(t):
		return Gen.WALL
	for group: Array[Rect2i] in [FRONTS, POSTS, KIOSKS]:
		for r in group:
			if r.has_point(t):
				return Gen.WALL
	for i in CASES.size():
		if CASES[i].has_point(t):
			return Gen.FLOOR if broken[i] == OPEN else Gen.WALL
	return Gen.FLOOR


static func case_at(t: Vector2i) -> int:
	for i in CASES.size():
		if CASES[i].has_point(t):
			return i
	return -1


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func px(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position) * 32.0, Vector2(r.size) * 32.0)


static func inside(p: Vector2) -> bool:
	var t := tile_of(p)
	return tile(t.x, t.y) == Gen.FLOOR


## Nascimento quando o anel em volta de `from` só dá em parede: chão da galeria o mais perto possível de `dist`.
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
