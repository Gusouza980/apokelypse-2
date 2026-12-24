class_name BurnedLayout
extends RefCounted

## Terreno da Torre Queimada (plano docs/plans/2026-12-24-johto.md, J6). Dois andares na mesma malha de tiles:
## - HALL, o térreo: um miolo com oito portas e, em volta, o corredor dos quatro cantos, partido por quatro paredes. Cada uma tem
##   um portal (GATES) por onde passa a rota das bestas; a viga encostada no portal cai e o fecha por alguns segundos;
## - BASE, o porão, longe ao sul: quem cai num buraco chega embaixo, e quatro rampas (RAMPS) devolvem ao térreo.
## O piso queimado (WEAK) cede por mancha: `stage` 0 inteiro, 1 rachado, 2 afundando, 3 buraco (LIQUID: a horda contorna).
## Mesmo com as quatro vigas caídas e todos os buracos abertos, tudo segue ligado (tools/check_burned_tower.gd prova).
## `tile` depende só do estado abaixo; quem o muda (BurnedHunt) manda o mapa carimbar de novo. Coordenadas de tile, norte = y < 0.

const SITE := "burned_tower"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-40, -30, 80, 60)
const BASE := Rect2i(-26, 182, 52, 36)
const BASE_MID := Vector2(0, 6400)
const WALLS: Array[Rect2i] = [
	# Cantos cortados do térreo.
	Rect2i(-40, -30, 4, 2), Rect2i(-40, -28, 2, 2), Rect2i(36, -30, 4, 2), Rect2i(38, -28, 2, 2),
	Rect2i(-40, 28, 4, 2), Rect2i(-40, 26, 2, 2), Rect2i(36, 28, 4, 2), Rect2i(38, 26, 2, 2),
	# Miolo: norte, sul, oeste e leste, com duas portas por lado.
	Rect2i(-20, -13, 7, 2), Rect2i(-7, -13, 14, 2), Rect2i(13, -13, 7, 2),
	Rect2i(-20, 11, 7, 2), Rect2i(-7, 11, 14, 2), Rect2i(13, 11, 7, 2),
	Rect2i(-20, -13, 2, 4), Rect2i(-20, -3, 2, 6), Rect2i(-20, 9, 2, 4),
	Rect2i(18, -13, 2, 4), Rect2i(18, -3, 2, 6), Rect2i(18, 9, 2, 4),
	# Paredes dos portais.
	Rect2i(-1, -30, 2, 5), Rect2i(-1, -18, 2, 5), Rect2i(-1, 13, 2, 5), Rect2i(-1, 25, 2, 5),
	Rect2i(20, -1, 6, 2), Rect2i(34, -1, 6, 2), Rect2i(-26, -1, 6, 2), Rect2i(-40, -1, 6, 2),
	# Porão: cantos e dois alicerces.
	Rect2i(-26, 182, 5, 3), Rect2i(21, 182, 5, 3), Rect2i(-26, 215, 5, 3), Rect2i(21, 215, 5, 3),
	Rect2i(-3, 187, 6, 2), Rect2i(-3, 211, 6, 2)]
## Portais: norte, leste, sul, oeste. O vão que a viga fecha.
const GATES: Array[Rect2i] = [Rect2i(-1, -25, 2, 7), Rect2i(26, -1, 8, 2), Rect2i(-1, 18, 2, 7), Rect2i(-34, -1, 8, 2)]
const GATE_NAMES: Array[String] = ["NORTE", "LESTE", "SUL", "OESTE"]
const GATE_DIR: Array[Vector2] = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT] ## para onde a viga cai
## Rota das bestas: retângulo de cantos redondos pelo meio dos portais.
const RING := Rect2(-960, -688, 1920, 1376)
const RING_R := 170.0
## Manchas de piso queimado.
const WEAK: Array[Rect2i] = [
	Rect2i(-10, -8, 6, 4), Rect2i(5, -7, 6, 5), Rect2i(-6, 4, 7, 4), Rect2i(-16, 0, 5, 4), Rect2i(11, 2, 5, 5),
	Rect2i(-18, -18, 5, 4), Rect2i(-36, -10, 4, 5), Rect2i(13, -18, 5, 4), Rect2i(33, -25, 4, 5),
	Rect2i(-26, 7, 5, 4), Rect2i(-14, 25, 6, 4), Rect2i(21, 5, 4, 5), Rect2i(8, 24, 6, 4)]
## Pé das rampas do porão e onde cada uma chega no térreo.
const RAMPS: Array[Vector2] = [Vector2(-640, 5980), Vector2(640, 5980), Vector2(-640, 6860), Vector2(640, 6860)]
const RAMP_UP: Array[Vector2] = [Vector2(-400, -260), Vector2(400, -280), Vector2(-420, 270), Vector2(300, 280)]
const RAMP_R := 58.0
## Onde as bestas dormem.
const BEDS: Array[Vector2] = [Vector2(-150, 6420), Vector2(0, 6350), Vector2(150, 6420)]

## Estado da run.
static var stage := PackedByteArray([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])
static var shut := PackedByteArray([0, 0, 0, 0])
static var below := false ## o jogador está no porão: a horda nasce lá


static func begin() -> void:
	stage.fill(0)
	shut.fill(0)
	below = false


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if not HALL.has_point(t) and not BASE.has_point(t):
		return Gen.WALL
	for w in WALLS:
		if w.has_point(t):
			return Gen.WALL
	for g in 4:
		if shut[g] == 1 and GATES[g].has_point(t):
			return Gen.WALL
	var k := weak_at(t)
	return Gen.LIQUID if k >= 0 and stage[k] == 3 else Gen.FLOOR


## Mancha de piso queimado do tile, ou -1. As quinas ficam de fora: a mancha não é um retângulo.
static func weak_at(t: Vector2i) -> int:
	for k in WEAK.size():
		var r := WEAK[k]
		if not r.has_point(t):
			continue
		var d := Vector2i(mini(t.x - r.position.x, r.end.x - 1 - t.x), mini(t.y - r.position.y, r.end.y - 1 - t.y))
		return -1 if d == Vector2i.ZERO else k
	return -1


static func weak_mid(k: int) -> Vector2:
	return (Vector2(WEAK[k].position) + Vector2(WEAK[k].size) * 0.5) * 32.0


## Pé do poste da viga do portal `g`: na ponta de dentro do vão.
static func post(g: int) -> Vector2:
	match g:
		0: return Vector2(0, -582)
		1: return Vector2(850, 8)
		2: return Vector2(0, 602)
	return Vector2(-850, 8)


## Vão do portal em px de mundo.
static func strip(g: int) -> Rect2:
	return Rect2(Vector2(GATES[g].position) * 32.0, Vector2(GATES[g].size) * 32.0)


static func ring_len() -> float:
	return 2.0 * (RING.size.x + RING.size.y) - (8.0 - TAU) * RING_R


## Ponto da rota a `s` px do começo (canto de cima à esquerda, depois da curva), no sentido do relógio.
static func ring_at(s: float) -> Vector2:
	s = fposmod(s, ring_len())
	var w := RING.size.x - RING_R * 2.0
	var h := RING.size.y - RING_R * 2.0
	var q := PI * 0.5 * RING_R
	for side in 4:
		var run := w if side % 2 == 0 else h
		var turn := float(side) * PI * 0.5
		var d := Vector2.from_angle(turn)
		var from: Vector2 = [Vector2(RING.position.x + RING_R, RING.position.y), Vector2(RING.end.x, RING.position.y + RING_R),
			Vector2(RING.end.x - RING_R, RING.end.y), Vector2(RING.position.x, RING.end.y - RING_R)][side]
		if s < run:
			return from + d * s
		s -= run
		if s < q:
			return from + d * run + d.orthogonal() * -RING_R + Vector2.from_angle(turn - PI * 0.5 + s / RING_R) * RING_R
		s -= q
	return RING.position


static func ring_dir(s: float) -> Vector2:
	return (ring_at(s + 2.0) - ring_at(s - 2.0)).normalized()


## Px da rota em que fica o meio do portal `g`.
static func gate_s(g: int) -> float:
	var w := RING.size.x - RING_R * 2.0
	var h := RING.size.y - RING_R * 2.0
	var q := PI * 0.5 * RING_R
	match g:
		0: return w * 0.5
		1: return w + q + h * 0.5
		2: return w * 1.5 + h + q * 2.0
	return w * 2.0 + h * 1.5 + q * 3.0


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func inside(p: Vector2) -> bool:
	var t := tile_of(p)
	return tile(t.x, t.y) == Gen.FLOOR and (p.y > 4000.0) == below


## Sala do térreo (0 noroeste, 1 nordeste, 2 sudoeste, 3 sudeste, 4 miolo).
static func room(p: Vector2) -> int:
	if absf(p.x) < 640.0 and absf(p.y) < 416.0:
		return 4
	return (1 if p.x > 0.0 else 0) + (2 if p.y > 0.0 else 0)


## Onde cai no porão quem passou pelo buraco em `p`.
static func land(p: Vector2) -> Vector2:
	var q := BASE_MID + (p * Vector2(0.52, 0.46)).clamp(Vector2(-660, -400), Vector2(660, 400))
	for ring in 12:
		for k in 8:
			var at := q + Vector2.from_angle(TAU * k / 8.0) * 32.0 * ring
			var t := tile_of(at)
			if tile(t.x, t.y) == Gen.FLOOR and not BurnedArt.taken(t.x, t.y):
				return at
	return BASE_MID + Vector2(0, 120)


## Nascimento quando o anel em volta de `from` só dá em parede: chão do mesmo andar o mais perto possível de `dist`.
static func spawn_point(from: Vector2, dist: float, rng: RandomNumberGenerator) -> Vector2:
	var best := from
	var best_d := -INF
	var area := BASE if below else HALL
	for _k in 24:
		var p := (Vector2(rng.randi_range(area.position.x + 1, area.end.x - 2), rng.randi_range(area.position.y + 1, area.end.y - 2)) + Vector2(0.5, 0.5)) * 32.0
		if not inside(p):
			continue
		var d := p.distance_to(from)
		if d >= dist:
			return p
		if d > best_d:
			best_d = d
			best = p
	return best
