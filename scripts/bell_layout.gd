class_name BellLayout
extends RefCounted

## Terreno da Torre Sino (plano docs/plans/2026-12-24-johto.md, J13). Três andares na mesma malha, um ao norte do outro, com o telhado
## do andar de baixo entre eles (parede) e uma escada larga que o atravessa: 0 o pátio dos bordos, 1 o salão das penas, 2 o mirante.
## A escada fica fechada por uma porta dourada até o Grande Sino do andar tocar (BellSong); aberta, não fecha mais. Dentro de cada
## andar nada fecha: sinos e peças têm base pequena (tools/check_bell_tower.gd prova que o andar é um lugar só).
## Os sinos: onde ficam, de que tipo são e quem a onda de cada um alcança (REACH). Coordenadas de tile, norte = y < 0.

const SITE := "bell_tower"
const Gen := preload("res://scripts/world_gen.gd")
const FLOORS: Array[Rect2i] = [Rect2i(-36, -22, 72, 44), Rect2i(-32, -68, 64, 38), Rect2i(-27, -112, 54, 36)]
const NAMES: Array[String] = ["PÁTIO DOS BORDOS", "SALÃO DAS PENAS", "MIRANTE DO ARCO-ÍRIS"]
const AREA := Rect2i(-36, -112, 72, 134)
## Escadas (uma por telhado) e a porta: as duas fileiras de baixo.
const STAIRS: Array[Rect2i] = [Rect2i(17, -30, 10, 8), Rect2i(-24, -76, 10, 8)]
const DOOR_H := 2
## Cantos cortados de cada andar, em degraus: tiles tirados por fileira.
const CUT: Array[int] = [5, 3, 2, 1]
## Sinos: x, y do pé (px) e tipo. Os três últimos são os Grandes Sinos, um por andar.
enum { GOLD, GLASS, SUZU, GREAT }
const BELLS: Array[Vector3i] = [
	Vector3i(-630, 270, GLASS), Vector3i(-300, 120, SUZU), Vector3i(-20, -130, GOLD), Vector3i(330, -250, GLASS),
	Vector3i(640, 120, GOLD), Vector3i(870, -150, SUZU), Vector3i(330, 330, GLASS),
	Vector3i(640, -1270, GOLD), Vector3i(500, -1610, GLASS), Vector3i(210, -1800, SUZU), Vector3i(-130, -1700, GOLD),
	Vector3i(-360, -1340, GLASS), Vector3i(-700, -1480, GOLD), Vector3i(-20, -1200, SUZU),
	Vector3i(-700, -2940, GOLD), Vector3i(-560, -2620, GLASS), Vector3i(-300, -2880, SUZU), Vector3i(-10, -2960, GOLD),
	Vector3i(330, -2800, GLASS), Vector3i(640, -2990, GOLD), Vector3i(560, -2650, SUZU),
	Vector3i(440, -510, GREAT), Vector3i(-330, -2010, GREAT), Vector3i(0, -3330, GREAT)]
const FIRST_GREAT := 21
const REACH := 390.0 ## px que a onda de um sino anda: é o alcance de um para o outro
const CHEST: Array[Vector2] = [Vector2(-880, -480), Vector2(720, -1960), Vector2(700, -3350)]

## Estado da run.
static var open := PackedByteArray([0, 0]) ## escadas abertas
static var floor_now := 0 ## andar do jogador: a horda nasce nele
static var _t := PackedByteArray() ## tile sem as portas: 0 parede, 1 chão, 2 + k escada k


static func begin() -> void:
	if _t.is_empty():
		_build()
	BellArt.begin()
	open.fill(0)
	floor_now = 0


static func _build() -> void:
	var w := AREA.size.x
	_t.resize(w * AREA.size.y)
	for i in _t.size():
		var t := Vector2i(i % w, i / w) + AREA.position
		_t[i] = 0
		for k in 3:
			var r := FLOORS[k]
			if not r.has_point(t):
				continue
			var row := mini(t.y - r.position.y, r.end.y - 1 - t.y)
			var col := mini(t.x - r.position.x, r.end.x - 1 - t.x)
			_t[i] = 0 if row < CUT.size() and col < CUT[row] else 1
		for k in 2:
			if STAIRS[k].has_point(t):
				_t[i] = 2 + k


static func has(tx: int, ty: int) -> bool:
	return tx >= AREA.position.x and ty >= AREA.position.y and tx < AREA.end.x and ty < AREA.end.y


static func raw(tx: int, ty: int) -> int:
	return _t[(ty - AREA.position.y) * AREA.size.x + tx - AREA.position.x] if has(tx, ty) else 0


## Fileiras da porta da escada `k`, fechada ou não.
static func door(k: int) -> Rect2i:
	var s := STAIRS[k]
	return Rect2i(s.position.x, s.end.y - DOOR_H, s.size.x, DOOR_H)


static func tile(tx: int, ty: int) -> int:
	var v := raw(tx, ty)
	if v == 0:
		return Gen.WALL
	if v >= 2 and open[v - 2] == 0:
		return Gen.WALL
	return Gen.FLOOR


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


## Andar de uma altura do mapa (a escada é do andar de baixo).
static func floor_at(y: float) -> int:
	return 0 if y >= -30.0 * 32.0 else (1 if y >= -76.0 * 32.0 else 2)


static func inside(p: Vector2) -> bool:
	var t := tile_of(p)
	return raw(t.x, t.y) == 1 and floor_at(p.y) == floor_now


static func foot(b: int) -> Vector2:
	return Vector2(BELLS[b].x, BELLS[b].y)


## Sinos do andar `f`, do primeiro ao último, sem o Grande.
static func first_of(f: int) -> int:
	return f * 7


## Nascimento quando o anel em volta de `from` só dá em parede: chão do mesmo andar o mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	var a := FLOORS[floor_now]
	for _k in 24:
		var p := (Vector2(rng.randi_range(a.position.x + 1, a.end.x - 2), rng.randi_range(a.position.y + 1, a.end.y - 2)) + Vector2(0.5, 0.5)) * 32.0
		if not inside(p):
			continue
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best
