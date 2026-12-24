class_name RageLayout
extends RefCounted

## Terreno do Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10). Cada tile tem uma ALTURA (0 a 1) e o lago tem um nível só:
## o que está mais de WADE abaixo dele é água funda (LIQUID); até ali é raso, que se atravessa a pé. Terra alta (ilha do meio,
## margem) nunca é coberta; os bancos de areia só aparecem na baixa; os quatro cais ficam sempre secos e ligam a ilha à margem.
## Assim nenhuma rota fecha em nível nenhum (tools/check_lake_of_rage.gd prova). O shader (terrain_rage.gdshaderinc) lê a mesma
## altura, interpolada do mesmo jeito que `height_at`: a beira que se vê é a beira que vale para o jogador; a horda usa o tile.
## A maré (RageTide) muda `level` por `set_level`, que vira só os tiles atravessados. Norte = y < 0.

const SITE := "lake_of_rage"
const Gen := preload("res://scripts/world_gen.gd")
const AREA := Rect2i(-56, -42, 112, 84)
const WADE := 0.07 ## profundidade que ainda dá pé
const LOW := 0.30
const HIGH := 0.60
const FLOOD := 0.72
const SLOPE := 0.085 ## altura por tile na praia
const LAKE := Vector2(41, 28) ## raios do lago, em tiles
const SHORE := 9.0 ## largura da margem até a mata
## Terra alta: meio e raios.
const ISLES: Array[Vector4] = [Vector4(0, 1, 13, 8), Vector4(-36, 3, 5, 4), Vector4(36, -4, 5, 4)]
## Bancos que a baixa descobre: meio e raios. Os quatro grandes são o cemitério de barcos (noroeste), os pinheiros afogados
## (nordeste), a vila de pesca alagada (sudoeste) e o acampamento da Equipe Rocket (sudeste).
const BANKS: Array[Vector4] = [Vector4(-24, -14, 10, 6.5), Vector4(24, -14, 10, 6.5), Vector4(-24, 15, 10, 6.5), Vector4(24, 16, 10, 6.5),
	Vector4(-13, -8, 4, 3), Vector4(13, -8, 4, 3), Vector4(-13, 9, 4, 3), Vector4(13, 10, 4, 3),
	Vector4(-34, -19, 5, 4), Vector4(35, -18, 5, 4), Vector4(-34, 20, 5, 4), Vector4(34, 21, 5, 4)]
const BANK_TOP := 0.43
## Cais: retângulos de tábua (3 tiles de largura); `z` do código: 1 deitado (leste-oeste), 2 em pé (norte-sul), 3 patamar.
const DOCKS: Array[Rect2i] = [
	Rect2i(-1, -17, 3, 12), Rect2i(-1, -20, 11, 3), Rect2i(7, -31, 3, 11), # norte
	Rect2i(-2, 7, 3, 11), Rect2i(-10, 18, 11, 3), Rect2i(-10, 21, 3, 10), # sul
	Rect2i(11, 0, 11, 3), Rect2i(22, 0, 3, 6), Rect2i(22, 6, 23, 3), # leste
	Rect2i(-22, 0, 11, 3), Rect2i(-25, -5, 3, 8), Rect2i(-44, -8, 22, 3)] # oeste
const DOCK_WAY: Array[int] = [2, 1, 2, 2, 1, 2, 1, 2, 1, 1, 2, 1]
## Pé das três antenas da Equipe Rocket e o ponto do painel de cada uma.
const ANTENNAS: Array[Vector2] = [Vector2(-820, -430), Vector2(800, -440), Vector2(820, 540)]
const CONSOLE := Vector2(0, 34)
const ANTENNA_NAMES: Array[String] = ["DOS BARCOS", "DOS PINHEIROS", "DO ACAMPAMENTO"]
const CHEST := Vector2(-760, 500)

## Estado da run.
static var level := LOW
static var _h := PackedFloat32Array()
static var _dock := PackedByteArray()
static var _wall := PackedByteArray()
static var _order := PackedInt32Array() ## tiles que a maré alcança, do mais baixo ao mais alto
static var _cut := 0 ## os `_cut` primeiros de _order estão debaixo d'água


static func begin() -> void:
	if _h.is_empty():
		_build()
	level = LOW
	_cut = _cut_of(LOW - WADE)


static func _build() -> void:
	var w := AREA.size.x
	var n := w * AREA.size.y
	_h.resize(n)
	_dock.resize(n)
	_wall.resize(n)
	var keys: Array[Vector2] = []
	for i in n:
		var t := Vector2i(i % w, i / w) + AREA.position
		_dock[i] = _dock_code(t)
		var c := Vector2(t) + Vector2(0.5, 0.5)
		var wob := (Gen._fbm(c.x / 7.0, c.y / 7.0, 9101) - 0.5) * 5.0
		var h := 0.03 + 0.05 * Gen._fbm(c.x / 4.0, c.y / 4.0, 9102)
		var out := _far(c, Vector4(0, 0, LAKE.x, LAKE.y)) + wob # tiles para fora da linha da margem
		h = maxf(h, 0.68 + out * SLOPE)
		for e in ISLES:
			h = maxf(h, 0.68 - (_far(c, e) + wob * 0.6) * SLOPE)
		for e in BANKS:
			h = maxf(h, minf(BANK_TOP, BANK_TOP - (_far(c, e) + wob * 0.6) * SLOPE) - 0.03 * absf(wob) * 0.4)
		_h[i] = clampf(h, 0.0, 1.0)
		_wall[i] = 1 if out > SHORE + (Gen._fbm(c.x / 5.0, c.y / 5.0, 9103) - 0.5) * 4.0 or t.x <= AREA.position.x + 1 or t.y <= AREA.position.y + 1 \
				or t.x >= AREA.end.x - 2 or t.y >= AREA.end.y - 2 else 0
		if _dock[i] > 0:
			_wall[i] = 0
		elif _wall[i] == 0 and _h[i] < FLOOD:
			keys.append(Vector2(_h[i], i))
	keys.sort()
	for k in keys:
		_order.append(int(k.y))


## Distância aproximada, em tiles, de `c` à beira da elipse (negativa dentro).
static func _far(c: Vector2, e: Vector4) -> float:
	var q := Vector2((c.x - e.x) / e.z, (c.y - e.y) / e.w)
	var l := q.length()
	if l < 0.001:
		return -minf(e.z, e.w)
	return (l - 1.0) * l / Vector2(q.x / e.z, q.y / e.w).length()


static func _dock_code(t: Vector2i) -> int:
	var hit := 0
	for k in DOCKS.size():
		if DOCKS[k].has_point(t):
			hit = DOCK_WAY[k] if hit == 0 else 3
	return hit


static func _cut_of(h: float) -> int:
	var lo := 0
	var hi := _order.size()
	while lo < hi:
		var m := (lo + hi) >> 1
		if _h[_order[m]] < h:
			lo = m + 1
		else:
			hi = m
	return lo


## Muda o nível e vira só os tiles atravessados. Devolve quantos mudaram.
static func set_level(to: float) -> int:
	level = to
	var cut := _cut_of(to - WADE)
	var w := AREA.size.x
	var n := absi(cut - _cut)
	while _cut < cut:
		Gen.poke(_order[_cut] % w + AREA.position.x, _order[_cut] / w + AREA.position.y, Gen.LIQUID)
		_cut += 1
	while _cut > cut:
		_cut -= 1
		Gen.poke(_order[_cut] % w + AREA.position.x, _order[_cut] / w + AREA.position.y, Gen.FLOOR)
	return n


static func _ix(tx: int, ty: int) -> int:
	return (ty - AREA.position.y) * AREA.size.x + tx - AREA.position.x


static func has(tx: int, ty: int) -> bool:
	return tx >= AREA.position.x and ty >= AREA.position.y and tx < AREA.end.x and ty < AREA.end.y


static func tile(tx: int, ty: int) -> int:
	return tile_at_level(tx, ty, level)


## Água funda agora, por tile (laço da horda).
static func wet(p: Vector2) -> bool:
	var x := floori(p.x / 32.0) - AREA.position.x
	var y := floori(p.y / 32.0) - AREA.position.y
	if x < 0 or y < 0 or x >= AREA.size.x or y >= AREA.size.y:
		return false
	var i := y * AREA.size.x + x
	return _wall[i] == 0 and _dock[i] == 0 and _h[i] < level - WADE


static func tile_at_level(tx: int, ty: int, lv: float) -> int:
	if not has(tx, ty):
		return Gen.WALL
	var i := _ix(tx, ty)
	if _wall[i] == 1:
		return Gen.WALL
	return Gen.LIQUID if _dock[i] == 0 and _h[i] < lv - WADE else Gen.FLOOR


static func height(tx: int, ty: int) -> float:
	return _h[_ix(tx, ty)] if has(tx, ty) else 1.0


static func dock(tx: int, ty: int) -> int:
	return _dock[_ix(tx, ty)] if has(tx, ty) else 0


static func is_wall(tx: int, ty: int) -> bool:
	return not has(tx, ty) or _wall[_ix(tx, ty)] == 1


## Altura no ponto, interpolada entre os centros dos tiles, em passos de 1/255 (a mesma conta do shader).
static func height_at(p: Vector2) -> float:
	var q := p / 32.0 - Vector2(0.5, 0.5)
	var ix := floori(q.x)
	var iy := floori(q.y)
	var fx := q.x - ix
	var fy := q.y - iy
	return lerpf(lerpf(height(ix, iy), height(ix + 1, iy), fx), lerpf(height(ix, iy + 1), height(ix + 1, iy + 1), fx), fy)


static func on_dock(p: Vector2) -> bool:
	return dock(floori(p.x / 32.0), floori(p.y / 32.0)) > 0


## Quanto a água passa do que dá pé no ponto (maior que zero: funda).
static func depth(p: Vector2, lv := level) -> float:
	return -1.0 if on_dock(p) else lv - WADE - height_at(p)


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


## Dentro do lago ou da margem (não é mata).
static func inside(p: Vector2) -> bool:
	return not is_wall(floori(p.x / 32.0), floori(p.y / 32.0))


## Terra firme mais perto de `from` para o nível `lv`, com folga de um tile e sem peça em cima.
static func dry_near(from: Vector2, lv: float) -> Vector2:
	var t0 := tile_of(from)
	var best := Vector2(0, 40)
	var best_d := INF
	for r in range(0, 40):
		if float(r - 1) * 32.0 > best_d:
			break
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var at := (Vector2(t0 + Vector2i(dx, dy)) + Vector2(0.5, 0.5)) * 32.0
				var d := at.distance_to(from)
				if d < best_d and inside(at) and depth(at, lv) < -0.03 and not Obstacles.blocks(at, 14.0):
					best_d = d
					best = at
	return best


## Nascimento quando o anel em volta de `from` só dá em mata: o chão (ou, para quem nada, a água) mais perto de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	for _k in 24:
		var tx := rng.randi_range(AREA.position.x + 2, AREA.end.x - 3)
		var ty := rng.randi_range(AREA.position.y + 2, AREA.end.y - 3)
		if tile(tx, ty) != Gen.FLOOR:
			continue
		var p := (Vector2(tx, ty) + Vector2(0.5, 0.5)) * 32.0
		var d := p.distance_to(from)
		if d >= dist and d < dist + 500.0:
			return p
		var score := d if d < dist else dist * 2.0 - d
		if score > best_d:
			best_d = score
			best = p
	return best
