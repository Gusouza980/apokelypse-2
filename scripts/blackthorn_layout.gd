class_name BlackthornLayout
extends RefCounted

## Terreno do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12): a Toca dos Dragões. O templo do clã é um salão só, de
## rocha firme, com oito bacias rasas abertas no piso: quatro em anel em volta do santuário e quatro lagoas nos cantos, cada uma com um
## ninho numa ponta de pedra. A bacia é chão comum (ninguém fica preso nela): o que muda é o que ela tem dentro (BlackthornPools).
## As mesmas contas de `pool` e `depth` estão em shaders/terrain_blackthorn.gdshaderinc: o que se vê é o que machuca.
## Funções puras. Coordenadas de mundo em px; o norte é y negativo.

const SITE := "blackthorn_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -32, 88, 64)
const BLOCKS: Array[Rect2i] = [
	Rect2i(-20, -32, 8, 6), Rect2i(12, -32, 8, 6), Rect2i(-20, 27, 8, 5), Rect2i(12, 27, 8, 5), Rect2i(-44, -32, 4, 5), Rect2i(40, -32, 4, 5),
	Rect2i(-44, 28, 4, 4), Rect2i(40, 28, 4, 4), Rect2i(-44, -13, 6, 4), Rect2i(-44, 9, 6, 4), Rect2i(38, -13, 6, 4), Rect2i(38, 9, 6, 4)]
## Anel: entre RING_IN e RING_OUT (elipse achatada em SQUASH), cortado pelos quatro caminhos de meia largura PATH.
const RING_IN := 288.0
const RING_OUT := 512.0
const SQUASH := 1.15
const PATH := 80.0
## Lagoas: retângulo arredondado em torno de ±LAGOON, menos a ilha do ninho e a ponta que a liga ao lado de dentro.
const LAGOON := Vector2(960, 620)
const LAGOON_HALF := Vector2(260, 200)
const LAGOON_ROUND := 90.0
const ISLE := 92.0
const SPIT := 42.0
const POOLS := 8
## O que cada bacia tem no começo (0 lava, 1 água). Vizinhas nunca começam iguais. 0 a 3: anel SE, SO, NE, NO; 4 a 7: lagoas idem.
const START: Array[int] = [0, 1, 1, 0, 1, 0, 0, 1]
## Volta da virada: em que ordem a troca corre.
const ROUND: Array[int] = [2, 6, 0, 4, 1, 5, 3, 7]
## Estátuas: pé, rumo do jato, bacia de que bebe, alcance, lado da laje (px).
const STATUES: Array[Dictionary] = [
	{"at": Vector2(0, -800), "dir": Vector2.DOWN, "pool": 2, "len": 560.0, "plate": Vector2(92, -4)},
	{"at": Vector2(0, 812), "dir": Vector2.UP, "pool": 1, "len": 560.0, "plate": Vector2(-92, -4)},
	{"at": Vector2(860, 0), "dir": Vector2.LEFT, "pool": 0, "len": 600.0, "plate": Vector2(0, 92)},
	{"at": Vector2(-860, 0), "dir": Vector2.RIGHT, "pool": 3, "len": 600.0, "plate": Vector2(0, 92)},
	{"at": Vector2(1290, 620), "dir": Vector2.LEFT, "pool": 4, "len": 620.0, "plate": Vector2(0, 92)},
	{"at": Vector2(-1290, 620), "dir": Vector2.RIGHT, "pool": 5, "len": 620.0, "plate": Vector2(0, 92)},
	{"at": Vector2(1290, -620), "dir": Vector2.LEFT, "pool": 6, "len": 620.0, "plate": Vector2(0, 92)},
	{"at": Vector2(-1290, -620), "dir": Vector2.RIGHT, "pool": 7, "len": 620.0, "plate": Vector2(0, 92)}]
## Ninhos, na ordem das lagoas (4 a 7): a estátua 4 + i cospe em cheio neles.
const NESTS: Array[Vector2] = [Vector2(960, 626), Vector2(-960, 626), Vector2(960, -614), Vector2(-960, -614)]


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if not HALL.has_point(t):
		return Gen.WALL
	for w in BLOCKS:
		if w.has_point(t):
			return Gen.WALL
	return Gen.FLOOR


static func inside(p: Vector2) -> bool:
	return tile(floori(p.x / 32.0), floori(p.y / 32.0)) == Gen.FLOOR


## Bacia em `p`, ou −1 em rocha firme.
static func pool(p: Vector2) -> int:
	var q := p.abs()
	var quad := (1 if p.x < 0.0 else 0) + (2 if p.y < 0.0 else 0)
	if q.x > PATH and q.y > PATH:
		var r2 := q.x * q.x + q.y * q.y * SQUASH * SQUASH
		if r2 > RING_IN * RING_IN and r2 < RING_OUT * RING_OUT:
			return quad
	if q.x > LAGOON.x - LAGOON_HALF.x and q.y > LAGOON.y - LAGOON_HALF.y and depth(p) > 0.0:
		return 4 + quad
	return -1


## Px para dentro da beira da bacia mais perto (negativo: rocha firme).
static func depth(p: Vector2) -> float:
	var q := p.abs()
	var r := Vector2(q.x, q.y * SQUASH).length()
	var ring := minf(minf(RING_OUT - r, r - RING_IN), minf(q.x, q.y) - PATH)
	var d := q - LAGOON
	var k := d.abs() - LAGOON_HALF + Vector2(LAGOON_ROUND, LAGOON_ROUND)
	var box := LAGOON_ROUND - Vector2(maxf(k.x, 0.0), maxf(k.y, 0.0)).length() - minf(maxf(k.x, k.y), 0.0)
	var isle := d.length() - ISLE
	var spit := absf(d.y) - SPIT if d.x < 0.0 else 1.0e6
	return maxf(ring, minf(box, minf(isle, spit)))


## Nascimento quando o anel em volta de `from` só dá em parede: chão do salão o mais perto possível de `dist`.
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


## Pedras com selo no meio-fio: pontos de rocha firme colados na beira de cada bacia, a cada `step` px. Uma lista por bacia.
static func rim(count: int, find: Callable, area: Rect2, step := 132.0) -> Array[PackedVector2Array]:
	var out: Array[PackedVector2Array] = []
	for _i in count:
		out.append(PackedVector2Array())
	var y := area.position.y
	while y < area.end.y:
		var x := area.position.x
		while x < area.end.x:
			var p := Vector2(x, y)
			x += 8.0
			if int(find.call(p)) >= 0:
				continue
			for d: Vector2 in [Vector2(16, 0), Vector2(-16, 0), Vector2(0, 16), Vector2(0, -16)]:
				var i := int(find.call(p + d))
				if i < 0 or int(find.call(p + d * 0.4)) >= 0:
					continue
				var far := true
				for q in out[i]:
					far = far and q.distance_squared_to(p) > step * step
				if far:
					out[i].append(p)
				break
		y += 8.0
	return out
