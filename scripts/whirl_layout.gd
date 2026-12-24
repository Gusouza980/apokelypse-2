class_name WhirlLayout
extends RefCounted

## Terreno das Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14): sete grutas no fundo do mar. A do meio é a Boca do Mar
## (a chegada); em volta, em roda, as outras seis. Galerias a pé: seis raios (da Boca a cada gruta) e três ligações na roda (0-1, 2-3
## e 4-5). Cada gruta tem um redemoinho (WhirlTide). Na tempestade os raios alagam por turnos, ora os pares, ora os ímpares: sobram
## sempre três raios e as três ligações, e com eles se anda por todas as grutas (tools/check_whirl_islands.gd prova). Só o raio
## alagado vira LIQUID; a água dele corre da Boca para fora. Norte = y < 0.

const SITE := "whirl_islands"
const Gen := preload("res://scripts/world_gen.gd")
const AREA := Rect2i(-58, -50, 116, 100)
## Meio e raios de cada gruta, em tiles, na ordem do relógio a partir do noroeste; a última é a Boca do Mar.
const ROOMS: Array[Vector4] = [Vector4(-39, -26, 14, 11), Vector4(0, -34, 15, 10.5), Vector4(39, -26, 14, 11),
	Vector4(39, 26, 14, 11), Vector4(0, 34, 15, 10.5), Vector4(-39, 26, 14, 11), Vector4(0, 0, 16, 12)]
const MOUTH := 6
const NAMES: Array[String] = ["OSSÁRIO", "TEMPLO", "CASCATAS", "MEDUSAS", "ALGAS", "CONCHAS", "BOCA DO MAR"]
## Meio de cada redemoinho (px), encostado no lado de fora da gruta: quem só passa não precisa pisar nele.
const WHIRLS: Array[Vector2] = [Vector2(-1376, -928), Vector2(0, -1200), Vector2(1376, -928), Vector2(1376, 928), Vector2(0, 1200),
	Vector2(-1376, 928), Vector2(0, -192)]
const LINKS: Array[Vector2i] = [Vector2i(0, 1), Vector2i(2, 3), Vector2i(4, 5)]
const HALF := 3.4 ## meia largura da galeria, em tiles
const CHEST := Vector2(-1130, 700)
## Código de zona (canal B do chão): 0 a 6 a gruta, 7 a galeria seca, 8 a 13 o leito do raio.
const HALL := 7
const BED := 8

## Raios alagados agora, um bit por gruta.
static var flooded := 0
static var _zone := PackedByteArray() ## 255 = rocha
static var _beds: Array[PackedInt32Array] = [] ## tiles do leito de cada raio
static var _floors := PackedInt32Array()


static func begin() -> void:
	if _zone.is_empty():
		_build()
	flooded = 0


static func _build() -> void:
	var w := AREA.size.x
	var n := w * AREA.size.y
	_zone.resize(n)
	_beds.clear()
	for k in 6:
		_beds.append(PackedInt32Array())
	for i in n:
		var t := Vector2i(i % w, i / w) + AREA.position
		_zone[i] = _zone_of(t)
		if _zone[i] == 255:
			continue
		_floors.append(i)
		if _zone[i] >= BED:
			_beds[_zone[i] - BED].append(i)


static func _zone_of(t: Vector2i) -> int:
	if t.x < AREA.position.x + 2 or t.y < AREA.position.y + 3 or t.x >= AREA.end.x - 2 or t.y >= AREA.end.y - 2:
		return 255
	var c := Vector2(t) + Vector2(0.5, 0.5)
	var wob := (Gen._fbm(c.x / 5.0, c.y / 5.0, 9401) - 0.5) * 5.4
	for k in ROOMS.size():
		if far(c, ROOMS[k]) + wob < 0.0:
			return k
	var mid := ROOMS[MOUTH]
	for k in 6:
		var to := Vector2(ROOMS[k].x, ROOMS[k].y)
		if _seg(c, Vector2(mid.x, mid.y), to) + wob * 0.35 < HALF:
			return BED + k
	for l in LINKS:
		if _seg(c, Vector2(ROOMS[l.x].x, ROOMS[l.x].y), Vector2(ROOMS[l.y].x, ROOMS[l.y].y)) + wob * 0.35 < HALF:
			return HALL
	return 255


## Distância aproximada, em tiles, de `c` à beira da elipse (negativa dentro).
static func far(c: Vector2, e: Vector4) -> float:
	var q := Vector2((c.x - e.x) / e.z, (c.y - e.y) / e.w)
	var l := q.length()
	if l < 0.001:
		return -minf(e.z, e.w)
	return (l - 1.0) * l / Vector2(q.x / e.z, q.y / e.w).length()


static func _seg(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	return p.distance_to(a + ab * clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0))


static func has(tx: int, ty: int) -> bool:
	return tx >= AREA.position.x and ty >= AREA.position.y and tx < AREA.end.x and ty < AREA.end.y


static func zone(tx: int, ty: int) -> int:
	return _zone[(ty - AREA.position.y) * AREA.size.x + tx - AREA.position.x] if has(tx, ty) else 255


static func tile(tx: int, ty: int) -> int:
	var z := zone(tx, ty)
	if z == 255:
		return Gen.WALL
	return Gen.LIQUID if z >= BED and (flooded >> (z - BED)) & 1 == 1 else Gen.FLOOR


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


## Não é rocha.
static func inside(p: Vector2) -> bool:
	return zone(floori(p.x / 32.0), floori(p.y / 32.0)) != 255


## Raio cujo leito passa em `p` (−1: nenhum).
static func bed_at(p: Vector2) -> int:
	var z := zone(floori(p.x / 32.0), floori(p.y / 32.0))
	return z - BED if z >= BED and z != 255 else -1


static func is_flooded(p: Vector2) -> bool:
	var k := bed_at(p)
	return k >= 0 and (flooded >> k) & 1 == 1


## Alaga os raios de `mask` e seca os outros: vira só os tiles que mudam.
static func set_flooded(mask: int) -> void:
	var w := AREA.size.x
	for k in 6:
		var now := (mask >> k) & 1
		if now == (flooded >> k) & 1:
			continue
		for i in _beds[k]:
			Gen.poke(i % w + AREA.position.x, i / w + AREA.position.y, Gen.LIQUID if now == 1 else Gen.FLOOR)
	flooded = mask


## Gruta em que `p` está (na galeria, a mais perto).
static func room(p: Vector2) -> int:
	var z := zone(floori(p.x / 32.0), floori(p.y / 32.0))
	if z <= MOUTH:
		return z
	var best := MOUTH
	var best_d := INF
	for k in ROOMS.size():
		var d := p.distance_squared_to(middle(k))
		if d < best_d:
			best_d = d
			best = k
	return best


static func middle(k: int) -> Vector2:
	return Vector2(ROOMS[k].x, ROOMS[k].y) * 32.0


## Onde o redemoinho `k` larga quem chega: do lado de dentro da gruta, fora do alcance do puxão.
static func exit_of(k: int) -> Vector2:
	var to := (middle(k) - WHIRLS[k]).normalized()
	return free_near(WHIRLS[k] + to * 188.0)


## Fim do raio `k` na gruta de fora.
static func bed_end(k: int) -> Vector2:
	var m := middle(k)
	var q := m * 0.4
	while bed_at(q) < 0 and q.length() < m.length():
		q += m.normalized() * 16.0
	while bed_at(q) >= 0:
		q += m.normalized() * 16.0
	return free_near(q + m.normalized() * 48.0)


## Chão livre de peça mais perto de `from`, que nunca alaga.
static func free_near(from: Vector2) -> Vector2:
	for ring in 16:
		for k in 12:
			var q := from + Vector2.from_angle(TAU * k / 12.0) * 20.0 * ring
			if inside(q) and bed_at(q) < 0 and not Obstacles.blocks(q, 16.0) and _open(q, 20.0):
				return q
	return from


static func _open(p: Vector2, r: float) -> bool:
	return inside(p + Vector2(r, 0)) and inside(p - Vector2(r, 0)) and inside(p + Vector2(0, r)) and inside(p - Vector2(0, r))


## Nascimento quando o anel em volta de `from` só dá em rocha: o chão das grutas mais perto de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	for _k in 28:
		var i := _floors[rng.randi_range(0, _floors.size() - 1)]
		var t := Vector2i(i % AREA.size.x, i / AREA.size.x) + AREA.position
		if tile(t.x, t.y) != Gen.FLOOR:
			continue
		var p := (Vector2(t) + Vector2(0.5, 0.5)) * 32.0
		var d := p.distance_to(from)
		if d >= dist and d < dist + 420.0:
			return p
		var score := d if d < dist else dist * 2.0 - d
		if score > best_d:
			best_d = score
			best = p
	return best
