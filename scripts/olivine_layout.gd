class_name OlivineLayout
extends RefCounted

## Terreno do Ginásio de Olivine (plano docs/plans/2026-12-24-johto.md, J9): a sala da lanterna de um farol, sobre o mar de noite.
## - HALL é o salão; BLOCKS, os maciços de pedra que o dividem em salas abertas (alcovas) nas quatro beiras;
## - a lanterna fica no meio e os 14 MIRRORS numa malha de GRID px. Todo raio de luz corre em passos de 45 graus, então vai sempre de
##   um ponto da malha a outro ou à parede; nenhum maciço fica no caminho (tools/check_olivine_gym.gd mede);
## - PORTS são as janelas onde os barcos chamam, no fim de uma linha da malha.
## `tile` é função pura. Coordenadas de tile; o norte é y negativo.

const SITE := "olivine_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -32, 88, 64)
const GRID := 448.0
const BLOCKS: Array[Rect2i] = [
	Rect2i(-24, -32, 6, 6), Rect2i(-10, -32, 6, 6), Rect2i(4, -32, 6, 6), Rect2i(18, -32, 6, 6), Rect2i(-38, -32, 5, 6), Rect2i(33, -32, 5, 6),
	Rect2i(-24, 26, 6, 6), Rect2i(-10, 26, 6, 6), Rect2i(4, 26, 6, 6), Rect2i(18, 26, 6, 6), Rect2i(-38, 26, 5, 6), Rect2i(33, 26, 5, 6),
	Rect2i(-44, -10, 4, 6), Rect2i(-44, 4, 4, 6), Rect2i(40, -10, 4, 6), Rect2i(40, 4, 4, 6)]
const MIRRORS: Array[Vector2] = [
	Vector2(448, 0), Vector2(448, 448), Vector2(0, 448), Vector2(-448, 448), Vector2(-448, 0), Vector2(-448, -448), Vector2(0, -448), Vector2(448, -448),
	Vector2(896, 0), Vector2(896, 448), Vector2(-896, 448), Vector2(-896, 0), Vector2(-896, -448), Vector2(896, -448)]
## Rumo inicial de cada espelho (0 leste, 2 sul, 4 oeste, 6 norte): só as duplas leste e oeste já se conversam.
const FACING: Array[int] = [0, 0, 1, 4, 4, 4, 5, 0, 6, 7, 3, 2, 6, 2]
## Janela (px) e rumo da luz que a atravessa.
const PORTS: Array[Vector3] = [
	Vector3(0, -1024, 6), Vector3(-448, -1024, 6), Vector3(448, -1024, 6), Vector3(0, 1024, 2), Vector3(-448, 1024, 2), Vector3(448, 1024, 2),
	Vector3(1408, 0, 0), Vector3(-1408, 0, 4), Vector3(1408, 448, 0), Vector3(-1408, -448, 4)]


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


static func heading(d: int) -> Vector2:
	return Vector2.from_angle(float(d) * PI / 4.0)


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
