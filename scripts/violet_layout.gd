class_name VioletLayout
extends RefCounted

## Terreno do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2): terraços no alto da torre, com o céu entre eles.
## - TERRACES são os nove terraços e WALKS as passarelas fixas: por elas dá para chegar a qualquer terraço a pé;
## - ISLANDS são os quatro ninhos no meio dos vãos do centro: só a corrente de ar leva até eles (e tira de lá);
## - LANES são as corridas de vento, em tiles, com a boca nos dois terraços que ligam; AXIS diz se correm deitadas ou em pé;
## - o resto do salão é céu (WorldGen.LIQUID: quem anda cai) e, fora dele, um banco de nuvens fechado (WALL), o fim do voo.
## Coordenadas em tiles; o norte é y negativo.

const SITE := "violet_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -36, 88, 72)
const TERRACES: Array[Rect2i] = [
	Rect2i(-11, -9, 22, 18), Rect2i(-12, -30, 24, 11), Rect2i(-12, 19, 24, 11), Rect2i(-38, -10, 14, 20), Rect2i(24, -10, 14, 20),
	Rect2i(-38, -30, 14, 10), Rect2i(24, -30, 14, 10), Rect2i(-38, 20, 14, 10), Rect2i(24, 20, 14, 10)]
## As quatro primeiras saem do centro, em cata-vento; as outras fecham a volta. A mais larga que alta
## corre deitada.
const WALKS: Array[Rect2i] = [
	Rect2i(11, -8, 13, 4), Rect2i(-24, 4, 13, 4), Rect2i(-8, -19, 4, 10), Rect2i(4, 9, 4, 10),
	Rect2i(-24, -27, 12, 5), Rect2i(12, -29, 12, 4), Rect2i(-24, 25, 12, 4), Rect2i(12, 22, 12, 5),
	Rect2i(-37, -20, 4, 10), Rect2i(28, -20, 5, 10), Rect2i(-33, 10, 5, 10), Rect2i(33, 10, 4, 10)]
const ISLANDS: Array[Rect2i] = [Rect2i(15, 1, 5, 4), Rect2i(-20, -5, 5, 4), Rect2i(1, -16, 4, 4), Rect2i(-5, 12, 4, 4)]
const LANES: Array[Rect2i] = [
	Rect2i(6, 0, 23, 6), Rect2i(-29, -6, 23, 6), Rect2i(7, -24, 22, 4), Rect2i(-29, 20, 22, 4),
	Rect2i(0, -24, 6, 20), Rect2i(-6, 4, 6, 20), Rect2i(26, 7, 4, 18), Rect2i(-30, -25, 4, 17)]
enum { H, V }
const AXIS: Array[int] = [H, H, H, H, V, V, V, V]

static var _kind := PackedByteArray()
static var _lane := PackedByteArray() ## corrida do tile + 1


static func _build() -> void:
	_kind.resize(HALL.size.x * HALL.size.y)
	_kind.fill(Gen.LIQUID)
	_lane.resize(_kind.size())
	_lane.fill(0)
	for group: Array[Rect2i] in [TERRACES, WALKS, ISLANDS]:
		for r in group:
			for y in range(r.position.y, r.end.y):
				for x in range(r.position.x, r.end.x):
					_kind[_at(x, y)] = Gen.FLOOR
	for l in LANES.size():
		for y in range(LANES[l].position.y, LANES[l].end.y):
			for x in range(LANES[l].position.x, LANES[l].end.x):
				_lane[_at(x, y)] = l + 1


static func _at(tx: int, ty: int) -> int:
	return (ty - HALL.position.y) * HALL.size.x + tx - HALL.position.x


static func _in(tx: int, ty: int) -> bool:
	return tx >= HALL.position.x and ty >= HALL.position.y and tx < HALL.end.x and ty < HALL.end.y


static func tile(tx: int, ty: int) -> int:
	if _kind.is_empty():
		_build()
	return _kind[_at(tx, ty)] if _in(tx, ty) else Gen.WALL


## Corrida de vento do tile, ou -1.
static func lane(tx: int, ty: int) -> int:
	if _kind.is_empty():
		_build()
	return _lane[_at(tx, ty)] - 1 if _in(tx, ty) else -1


static func island_at(t: Vector2i) -> int:
	for i in ISLANDS.size():
		if ISLANDS[i].has_point(t):
			return i
	return -1


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func px(r: Rect2i) -> Rect2:
	return Rect2(Vector2(r.position) * 32.0, Vector2(r.size) * 32.0)


## O ponto serve para nascer? Quem voa nasce em qualquer céu do salão; os outros, no chão e fora dos ninhos.
static func fits(p: Vector2, flies: bool) -> bool:
	var t := tile_of(p)
	return _in(t.x, t.y) and (flies or (tile(t.x, t.y) == Gen.FLOOR and island_at(t) < 0))


## Nascimento quando o anel em volta de `from` não deu lugar: o chão mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	for _k in 24:
		var r := TERRACES[rng.randi() % TERRACES.size()].grow(-1)
		var p := (Vector2(rng.randi_range(r.position.x, r.end.x - 1), rng.randi_range(r.position.y, r.end.y - 1)) + Vector2(0.5, 0.5)) * 32.0
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best
