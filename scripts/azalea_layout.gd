class_name AzaleaLayout
extends RefCounted

## Terreno do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4): a estufa abandonada, um salão de vidro fechado.
## - HALL é o conjunto, com os cantos cortados (WALLS); divisórias de vidro separam a nave central das duas alas, com vãos de
##   8 tiles ou mais;
## - WEBS são as teias de verdade, cada uma esticada entre dois postes (AzaleaArt põe os postes). Elas não são terreno: quem
##   anda passa por fora dos postes, e sempre há chão livre dos dois lados;
## - COCOONS são os casulos grandes (os que eclodem depois da virada) e LOOSE, os casulos soltos que rolam.
## `tile` é função pura. Coordenadas de tile; o norte é y negativo.

const SITE := "azalea_gym"
const Gen := preload("res://scripts/world_gen.gd")
const HALL := Rect2i(-44, -32, 88, 64)
const WALLS: Array[Rect2i] = [
	# Cantos cortados.
	Rect2i(-44, -32, 6, 3), Rect2i(-44, -29, 3, 3), Rect2i(38, -32, 6, 3), Rect2i(41, -29, 3, 3),
	Rect2i(-44, 29, 6, 3), Rect2i(-44, 26, 3, 3), Rect2i(38, 29, 6, 3), Rect2i(41, 26, 3, 3),
	# Divisórias entre a nave e as alas.
	Rect2i(-20, -32, 2, 6), Rect2i(-20, -16, 2, 11), Rect2i(-20, 5, 2, 11), Rect2i(-20, 26, 2, 6),
	Rect2i(18, -32, 2, 6), Rect2i(18, -16, 2, 11), Rect2i(18, 5, 2, 11), Rect2i(18, 26, 2, 6),
	# Divisórias no meio das alas.
	Rect2i(-44, -1, 5, 2), Rect2i(-31, -1, 6, 2), Rect2i(39, -1, 5, 2), Rect2i(25, -1, 6, 2)]
## Teias: meio (px), meia distância entre os postes e inclinação em graus.
const WEBS: Array[Vector4] = [
	# Nave.
	Vector4(0, -190, 118, 0), Vector4(-330, 110, 114, 32), Vector4(330, 110, 114, -32), Vector4(0, 420, 118, 0),
	Vector4(-300, -570, 114, 28), Vector4(300, -570, 114, -28), Vector4(-270, 740, 114, 24), Vector4(270, 740, 114, -24),
	# Alas: berçário (noroeste), viveiro (nordeste), pátio do poço (sudoeste), mata que entrou (sudeste).
	Vector4(-1010, -430, 118, 0), Vector4(-1160, -750, 112, 34), Vector4(1010, -430, 118, 0), Vector4(1160, -750, 112, -34),
	Vector4(-1010, 420, 118, 0), Vector4(-850, 760, 112, -34), Vector4(1010, 420, 118, 0), Vector4(850, 760, 112, 34)]
## Pé dos casulos grandes.
const COCOONS: Array[Vector2] = [
	Vector2(-470, -250), Vector2(470, -250), Vector2(-450, 470), Vector2(450, 470), Vector2(0, -760), Vector2(0, 850),
	Vector2(-1260, -500), Vector2(-790, -640), Vector2(1260, -500), Vector2(790, -640),
	Vector2(-1250, 640), Vector2(-740, 480), Vector2(1250, 640), Vector2(740, 480)]
## Onde cada casulo solto descansa.
const LOOSE: Array[Vector2] = [
	Vector2(20, -350), Vector2(-240, -20), Vector2(240, -20), Vector2(-30, 260), Vector2(-250, -720), Vector2(260, -430),
	Vector2(-220, 600), Vector2(230, 880), Vector2(-1000, -580), Vector2(1020, -270), Vector2(-1020, 580), Vector2(1000, 260)]


static func tile(tx: int, ty: int) -> int:
	var t := Vector2i(tx, ty)
	if not HALL.has_point(t):
		return Gen.WALL
	for w in WALLS:
		if w.has_point(t):
			return Gen.WALL
	return Gen.FLOOR


## Meio vetor de um poste ao meio da teia `w`.
static func arm(w: int) -> Vector2:
	return (Vector2.from_angle(deg_to_rad(WEBS[w].w)) * WEBS[w].z * 0.5).round() * 2.0


## Pé do poste `side` (0 esquerdo, 1 direito) da teia `w`.
static func post(w: int, side: int) -> Vector2:
	return Vector2(WEBS[w].x, WEBS[w].y) + arm(w) * (1.0 if side == 1 else -1.0)


static func tile_of(p: Vector2) -> Vector2i:
	return Vector2i((p / 32.0).floor())


static func inside(p: Vector2) -> bool:
	var t := tile_of(p)
	return tile(t.x, t.y) == Gen.FLOOR


## Nascimento quando o anel em volta de `from` só dá em parede: chão da estufa o mais perto possível de `dist`.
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
