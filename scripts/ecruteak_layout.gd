class_name EcruteakLayout
extends RefCounted

## Terreno do Ginásio de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7): um teatro abandonado, com o palco ao norte. O chão
## falso (FALSE e os três cofres de MASK) é LIQUID: a horda a pé sempre o contorna, o que já o denuncia, e quem flutua passa por
## cima. Cada pedaço falso tem a vela que o revela. São três arrumações (`plan`): na virada, os biombos e parte do chão falso
## trocam. Em todas elas o piso firme é um só. `tile` é função pura do tile e de `plan`. Coordenadas em tiles; norte é y negativo.

const SITE := "ecruteak_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -32, 88, 64)
const PLANS := 3
## Divisórias das salas, laterais da boca de cena e colunas da plateia.
const WALLS: Array[Rect2i] = [Rect2i(-44, -12, 12, 3), Rect2i(32, -12, 12, 3), Rect2i(-44, 10, 12, 3), Rect2i(32, 10, 12, 3), Rect2i(-20, -32, 3, 8),
	Rect2i(17, -32, 3, 8), Rect2i(-13, -6, 2, 3), Rect2i(11, -6, 2, 3), Rect2i(-13, 5, 2, 3), Rect2i(11, 5, 2, 3)]
## Chão falso: retângulo, vela e as arrumações em que é falso (bits).
const FALSE: Array[Rect2i] = [Rect2i(5, -1, 5, 4), Rect2i(-9, 4, 6, 4), Rect2i(-9, -3, 5, 3), Rect2i(-5, -17, 6, 4), Rect2i(-12, -17, 5, 4), Rect2i(9, -17, 5, 5),
	Rect2i(2, -12, 5, 3), Rect2i(-5, 14, 6, 4), Rect2i(-13, 14, 5, 4), Rect2i(10, 13, 6, 5), Rect2i(2, 17, 5, 4), Rect2i(-26, -6, 5, 5),
	Rect2i(-20, -4, 5, 4), Rect2i(-19, 5, 5, 4), Rect2i(-27, 3, 5, 4), Rect2i(21, -6, 5, 5), Rect2i(15, -4, 5, 4), Rect2i(21, 4, 5, 4),
	Rect2i(14, 5, 5, 4), Rect2i(-40, -5, 4, 4), Rect2i(-40, 1, 4, 4), Rect2i(36, -5, 4, 4), Rect2i(36, 1, 4, 4), Rect2i(-29, -22, 5, 5),
	Rect2i(-36, -17, 5, 3), Rect2i(23, -22, 5, 5), Rect2i(31, -17, 5, 3), Rect2i(-29, 18, 5, 5), Rect2i(-36, 15, 5, 3), Rect2i(23, 17, 5, 5),
	Rect2i(31, 15, 5, 3), Rect2i(-7, -28, 5, 4), Rect2i(3, -28, 5, 4), Rect2i(-7, 24, 5, 4), Rect2i(3, 24, 5, 4)]
const FALSE_CANDLE: Array[int] = [0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 15, 15, 16, 16, 17, 17]
const FALSE_PLANS: Array[int] = [7, 5, 2, 1, 6, 3, 4, 3, 4, 6, 1, 5, 2, 1, 6, 3, 4, 4, 3, 3, 4, 6, 1, 6, 1, 1, 6, 3, 4, 6, 1, 5, 2, 2, 5]
## Cofre: o caminho firme (.) entre as tábuas falsas (#), a partir do canto do salão. VAULTS: espelho em x e em y e a vela.
const MASK: Array[String] = ["..######", "..#...##", "#.#.#.##", "#...#.##", "#####...", "########"]
const VAULTS: Array[Vector3i] = [Vector3i(0, 0, 18), Vector3i(1, 0, 19), Vector3i(1, 1, 20)]
## Tile de cada castiçal. O alcance da luz (CANDLE_R) cobre todo o chão falso dele.
const CANDLES: Array[Vector2i] = [Vector2i(4, -3), Vector2i(-8, 2), Vector2i(-6, -14), Vector2i(8, -14), Vector2i(-6, 13), Vector2i(8, 15), Vector2i(-21, -7), Vector2i(-20, 7),
	Vector2i(20, -7), Vector2i(20, 7), Vector2i(-35, 0), Vector2i(35, 0), Vector2i(-31, -20), Vector2i(29, -20), Vector2i(-31, 20), Vector2i(29, 20),
	Vector2i(0, -25), Vector2i(0, 25), Vector2i(-35, -30), Vector2i(34, -30), Vector2i(34, 29)]
const LIGHT_R := 270.0
const VAULT_LIGHT_R := 340.0
## Centro de cada biombo (6 tiles de largura) por arrumação.
const SCREENS: Array[Array] = [
	[Vector2i(-26, 1), Vector2i(-6, -9), Vector2i(12, -10), Vector2i(27, 2), Vector2i(-20, 16), Vector2i(4, 11), Vector2i(18, 26), Vector2i(-24, -27)],
	[Vector2i(-15, -12), Vector2i(1, -9), Vector2i(27, -11), Vector2i(-28, 10), Vector2i(-12, 19), Vector2i(18, 10), Vector2i(4, 22), Vector2i(26, -27)],
	[Vector2i(-22, -13), Vector2i(-2, -20), Vector2i(18, -18), Vector2i(-34, -4), Vector2i(28, 9), Vector2i(-4, 10), Vector2i(-22, 24), Vector2i(20, 22)]]
## Suportes da vela de mão.
const HANDS: Array[Vector2i] = [Vector2i(1, 8), Vector2i(-24, -9), Vector2i(28, -7), Vector2i(-1, 20)]

static var plan := 0


## Começo de run.
static func begin() -> void:
	plan = 0


static func tile(tx: int, ty: int) -> int:
	return tile_in(plan, tx, ty)


static func tile_in(p: int, tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if not HALL.has_point(t):
		return Gen.WALL
	for r in WALLS:
		if r.has_point(t):
			return Gen.WALL
	return Gen.LIQUID if false_candle(p, t) >= 0 else Gen.FLOOR


## A vela que revela o chão falso deste tile; −1: piso firme.
static func false_candle(p: int, t: Vector2i) -> int:
	for i in FALSE.size():
		if (FALSE_PLANS[i] >> p) & 1 == 1 and FALSE[i].has_point(t):
			return FALSE_CANDLE[i]
	for v in VAULTS:
		var q := local(v, t)
		if q.y >= 0 and q.y < MASK.size() and q.x >= 0 and q.x < MASK[0].length():
			return v.z if MASK[q.y][q.x] == "#" else -1
	return -1


## Tile do salão no desenho de MASK do cofre `v`.
static func local(v: Vector3i, t: Vector2i) -> Vector2i:
	return Vector2i(HALL.end.x - 1 - t.x if v.x == 1 else t.x - HALL.position.x, HALL.end.y - 1 - t.y if v.y == 1 else t.y - HALL.position.y)


## O inverso de `local`.
static func world(v: Vector3i, q: Vector2i) -> Vector2i:
	return Vector2i(HALL.end.x - 1 - q.x if v.x == 1 else q.x + HALL.position.x, HALL.end.y - 1 - q.y if v.y == 1 else q.y + HALL.position.y)


static func light_r(candle: int) -> float:
	return VAULT_LIGHT_R if candle >= VAULTS[0].z else LIGHT_R


## Pé do castiçal, em px.
static func candle_px(i: int) -> Vector2:
	return Vector2(CANDLES[i]) * 32.0 + Vector2(16, 24)


static func screen_px(p: int, i: int) -> Vector2:
	return Vector2(SCREENS[p][i] as Vector2i) * 32.0 + Vector2(0, 24)


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func inside(p: Vector2) -> bool:
	var t := tile_of(p)
	return tile(t.x, t.y) == Gen.FLOOR


## Nascimento quando o anel em volta de `from` só dá em parede: piso firme do teatro o mais perto possível de `dist`.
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
