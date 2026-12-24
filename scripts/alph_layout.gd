class_name AlphLayout
extends RefCounted

## Terreno das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3): câmaras de arenito enterradas, fechadas por parede.
## - HALL é o conjunto; no centro, a câmara das palavras; nos cantos, as câmaras do Kabuto (noroeste), do Aerodactyl (nordeste),
##   do Omanyte (sudoeste) e do Ho-Oh (sudeste), separadas por WALLS com vãos de 8 tiles ou mais;
## - cada câmara tem um DIAL: oito lajes com as letras LETTERS em volta do centro;
## - atrás da porta com mural de cada canto (DOORS) há um cofre (VAULTS), que abre quando uma palavra é escrita ali.
## As portas só abrem: nenhuma rota se fecha. `tile` é função pura do tile e de `opened`; quem abre (AlphWords) pede ao
## ClearingMap para refazer o pedaço. Coordenadas em tiles; o norte é y negativo.

const SITE := "ruins_of_alph"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-48, -36, 96, 72)
const WALLS: Array[Rect2i] = [
	# Divisórias em pé, com o vão no meio da câmara.
	Rect2i(-16, -36, 2, 8), Rect2i(-16, -20, 2, 12), Rect2i(14, -36, 2, 8), Rect2i(14, -20, 2, 12),
	Rect2i(-16, 8, 2, 12), Rect2i(-16, 28, 2, 8), Rect2i(14, 8, 2, 12), Rect2i(14, 28, 2, 8),
	# Divisórias deitadas, com dois vãos por câmara.
	Rect2i(-48, -13, 2, 2), Rect2i(-38, -13, 11, 2), Rect2i(-19, -13, 3, 2), Rect2i(46, -13, 2, 2), Rect2i(27, -13, 11, 2), Rect2i(16, -13, 3, 2),
	Rect2i(-48, 11, 2, 2), Rect2i(-38, 11, 11, 2), Rect2i(-19, 11, 3, 2), Rect2i(46, 11, 2, 2), Rect2i(27, 11, 11, 2), Rect2i(16, 11, 3, 2),
	# Bocas das galerias do norte e do sul.
	Rect2i(-14, -13, 5, 2), Rect2i(9, -13, 5, 2), Rect2i(-14, 11, 5, 2), Rect2i(9, 11, 5, 2),
	# Maciços dos cofres do sul.
	Rect2i(-37, 2, 9, 9), Rect2i(28, 2, 9, 9)]
const VAULTS: Array[Rect2i] = [Rect2i(-36, -45, 7, 6), Rect2i(29, -45, 7, 6), Rect2i(-36, 4, 7, 6), Rect2i(29, 4, 7, 6)]
const DOORS: Array[Rect2i] = [Rect2i(-35, -39, 5, 3), Rect2i(30, -39, 5, 3), Rect2i(-35, 10, 5, 3), Rect2i(30, 10, 5, 3)]
const LETTERS: Array[String] = ["L", "E", "U", "O", "Z", "P", "C", "S"]
## Dials: centro (px) e meio-eixos; o primeiro é o do centro, os outros na ordem de VAULTS.
const DIALS: Array[Vector2] = [Vector2(0, 0), Vector2(-1040, -784), Vector2(1040, -784), Vector2(-1040, 784), Vector2(1040, 784)]
const AXES: Array[Vector2] = [Vector2(340, 200), Vector2(280, 180), Vector2(280, 180), Vector2(280, 180), Vector2(280, 180)]
const SLABS := 8 ## lajes por dial

static var opened := PackedByteArray([0, 0, 0, 0]) ## 1: a porta do cofre afundou


## Começo de run.
static func begin() -> void:
	opened = PackedByteArray([0, 0, 0, 0])


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	for v in VAULTS.size():
		if VAULTS[v].has_point(t):
			return Gen.FLOOR
		if DOORS[v].has_point(t):
			return Gen.FLOOR if opened[v] == 1 else Gen.WALL
	if not HALL.has_point(t):
		return Gen.WALL
	for w in WALLS:
		if w.has_point(t):
			return Gen.WALL
	return Gen.FLOOR


## Centro da laje `k` do dial `d` (px). Cada dial começa num ângulo diferente.
static func slab(d: int, k: int) -> Vector2:
	var a := -PI * 0.5 + TAU * (float(k) + float(d * 3 % SLABS)) / float(SLABS)
	return ((DIALS[d] + Vector2(cos(a) * AXES[d].x, sin(a) * AXES[d].y)) * 0.5).round() * 2.0


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func inside(p: Vector2) -> bool:
	var t := tile_of(p)
	return HALL.has_point(t) and tile(t.x, t.y) == Gen.FLOOR and not in_vault(t)


static func in_vault(t: Vector2i) -> bool:
	for v in VAULTS:
		if v.has_point(t):
			return true
	return false


## Nascimento quando o anel em volta de `from` só dá em parede: chão das câmaras o mais perto possível de `dist`.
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
