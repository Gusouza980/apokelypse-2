class_name BurnedBeams
extends Node

## As vigas que se derrubam (plano docs/plans/2026-12-24-johto.md, J6), comuns ao salão (BurnedHunt) e à arena (arena_burned.gd).
## Sem botão: quem anda contra a viga de pé por `push_s` a derruba sobre o vão marcado no chão (`strip`). Ela esmaga a horda que
## estiver ali, fecha o vão por `down_s` e se desfaz em cinza; `back_s` depois outra está escorada no lugar. A corda clara com os
## papéis é o sinal de que se pode usar. Quem usa registra as vigas com `add`, chama `tick` por passo de física e ouve `fell`
## (a viga bateu no chão: fechar o vão) e `gone` (reabrir). O desenho são sprites no mundo, um por viga, e a marca é do BurnedMarks.

signal fell(i: int)
signal gone(i: int)

enum { STAND, FALL, DOWN, ASH }
const ART := preload("res://assets/maps/burned_beam.png")
const CELL := Vector2(176, 248)
const FOOT := Vector2(24, 124)
const Parts := preload("res://scripts/fx_particles.gd")
const Cam := preload("res://scripts/camera_follow.gd")
const POST_R := 18.0
const REACH := 52.0 ## px do pé em que dá para empurrar

var foot := PackedVector2Array()
var dir := PackedVector2Array()
var strip: Array[Rect2] = []
var state := PackedByteArray()
var left := PackedFloat32Array() ## s que faltam no estado de agora
var push := PackedFloat32Array() ## 0 a 1: quanto já foi empurrada
var moves_bosses := true ## tira o chefe do vão (na arena quem cuida é ela)
var rise := 0.0 ## na arena a viga sai da boca do encaixe: px acima do pé
var front := 0.0 ## e é desenhada na frente dele: px abaixo do pé na ordem de profundidade
var locked := false ## ninguém derruba (o final começou, cinemática)
## Checks.
var falls_n := 0
var crushed := 0

var _push_s := 0.5
var _fall_s := 0.42
var _down_s := 15.0
var _back_s := 14.0
var _foe_k := 1.2
var _boss_k := 0.02
var _bodies: Array[Sprite2D] = []


func setup(c: Dictionary) -> void:
	_push_s = float(c["push_s"])
	_fall_s = float(c["fall_s"])
	_down_s = float(c["down_s"])
	_back_s = float(c["back_s"])
	_foe_k = float(c["foe_k"])
	_boss_k = float(c["boss_k"])


func add(at: Vector2, d: Vector2, area: Rect2) -> void:
	foot.append(at)
	dir.append(d)
	strip.append(area)
	state.append(STAND)
	left.append(0.0)
	push.append(0.0)
	var s := Sprite2D.new()
	s.name = "BurnedBeam%d" % _bodies.size()
	s.texture = ART
	s.region_enabled = true
	s.centered = false
	s.scale = Vector2(2, 2)
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	s.flip_h = d.x < -0.5
	_bodies.append(s)
	_show(_bodies.size() - 1)


## Põe os sprites no mundo (depois de todos os `add`).
func dress(world: Node) -> void:
	for s in _bodies:
		if s.get_parent() == null:
			world.add_child(s)


func _exit_tree() -> void:
	for s in _bodies:
		if is_instance_valid(s):
			s.queue_free()


func size() -> int:
	return foot.size()


func down_n() -> int:
	return state.count(DOWN)


func tick(delta: float, player: Node2D) -> void:
	for i in foot.size():
		if state[i] == STAND:
			_push_tick(i, delta, player)
			_see_through(i, player)
			continue
		left[i] -= delta
		if state[i] == FALL:
			_show(i)
		if left[i] > 0.0:
			continue
		match state[i]:
			FALL:
				_land(i, player)
			DOWN:
				crumble(i)
			ASH:
				if player == null or player.global_position.distance_squared_to(foot[i]) > 60.0 * 60.0:
					state[i] = STAND
					push[i] = 0.0
					_show(i)
					Parts.burst(get_tree(), Parts.DUST, foot[i], 7, 90.0, -PI * 0.5, TAU, Color("acafaf"), 7.0, 0.5)


## Quem está atrás da viga de pé aparece através dela.
func _see_through(i: int, player: Node2D) -> void:
	var behind := false
	if player != null:
		var off := player.global_position - foot[i]
		behind = absf(off.x) < 34.0 and off.y < 2.0 and off.y > -170.0
	_bodies[i].self_modulate.a = 0.45 if behind else 1.0


func _push_tick(i: int, delta: float, player: Node2D) -> void:
	var on := false
	if player != null and not locked and not bool(player.get("down")):
		var to := foot[i] - player.global_position
		if to.length_squared() < REACH * REACH:
			var axis: Vector2 = player.call("_axis")
			on = axis.length_squared() > 0.04 and axis.normalized().dot(to.normalized()) > 0.55
	if on and push[i] <= 0.0:
		Sfx.at(Sfx.TEMPLE_CREAK, foot[i])
	push[i] = clampf(push[i] + (delta / _push_s if on else -delta * 1.5), 0.0, 1.0)
	if on:
		_bodies[i].rotation = sin(push[i] * 40.0) * 0.02 * push[i]
	if push[i] >= 1.0:
		drop(i)


## Derruba a viga (empurrada, ou queimada pelo Entei na arena).
func drop(i: int) -> bool:
	if state[i] != STAND:
		return false
	state[i] = FALL
	_bodies[i].self_modulate.a = 1.0
	left[i] = _fall_s
	push[i] = 1.0
	_bodies[i].rotation = 0.0
	Sfx.at(Sfx.BREAK, foot[i])
	return true


func _land(i: int, player: Node2D) -> void:
	state[i] = DOWN
	left[i] = _down_s
	push[i] = 0.0
	falls_n += 1
	_show(i)
	var a := strip[i]
	Sfx.at(Sfx.LAND, a.get_center())
	Cam.kick_in(get_tree(), 6.0)
	var side := Vector2(absf(dir[i].y), absf(dir[i].x))
	for k in 6:
		var at := a.position + a.size * (Vector2(0.5, 0.5) + dir[i] * (float(k) / 5.0 - 0.5))
		for s: float in [-1.0, 1.0]:
			Parts.burst(get_tree(), Parts.DUST, at + side * s * 22.0, 3, 150.0, (side * s).angle(), 1.0, Color("acafaf"), 9.0, 0.6)
		Parts.burst(get_tree(), Parts.DEBRIS, at, 3, 210.0, -PI * 0.5, 2.6, Color("46505b"), 4.0, 0.6, at.y + 12.0)
	var horde := get_tree().get_first_node_in_group("horde") as HordeSystem
	if horde != null:
		var room := a.grow(12.0)
		for e in range(horde.count - 1, -1, -1):
			if (horde.flags[e] & HordeSystem.FLAG_DEAD) != 0 or not room.has_point(horde.pos[e]):
				continue
			crushed += 1
			horde.pos[e] = out_of(a, horde.pos[e], 14.0)
			horde.stun_for(e, 0.8)
			horde.hurt(e, horde.max_hp[e] * _foe_k, "Viga")
	for body in Combat.enemy_nodes():
		if a.grow(10.0).has_point(body.global_position):
			if _boss_k > 0.0:
				body.call("hurt", float(body.get("max_hp")) * _boss_k, "Viga")
			if moves_bosses:
				body.global_position = out_of(a, body.global_position, 20.0)
	if player != null and a.grow(12.0).has_point(player.global_position):
		player.global_position = out_of(a, player.global_position, 14.0)
		player.call("grace", 0.3)
	fell.emit(i)


## Sai do retângulo pelo lado comprido mais perto (nunca pelas pontas, que dão na parede).
static func out_of(a: Rect2, p: Vector2, room: float) -> Vector2:
	if a.size.x < a.size.y:
		p.x = a.position.x - room if p.x < a.get_center().x else a.end.x + room
	else:
		p.y = a.position.y - room if p.y < a.get_center().y else a.end.y + room
	return p


## A viga no chão vira cinza e o vão reabre.
func crumble(i: int) -> void:
	if state[i] != DOWN:
		return
	state[i] = ASH
	left[i] = _back_s
	_show(i)
	var a := strip[i]
	for k in 6:
		Parts.burst(get_tree(), Parts.DUST, a.position + a.size * (Vector2(0.5, 0.5) + dir[i] * (float(k) / 5.0 - 0.5)), 4, 110.0, -PI * 0.5, TAU, Color("848a90"), 9.0, 0.7)
	gone.emit(i)


## Todas de pé outra vez, sem esperar (fase nova da arena, checks).
func restore() -> void:
	for i in state.size():
		if state[i] == DOWN:
			crumble(i)
		state[i] = STAND
		push[i] = 0.0
		_show(i)


func _show(i: int) -> void:
	var s := _bodies[i]
	var row := 0 if absf(dir[i].x) > 0.5 else (1 if dir[i].y < 0.0 else 2)
	var n := 0
	match state[i]:
		FALL:
			n = clampi(int((1.0 - left[i] / _fall_s) * 4.0), 0, 3)
		DOWN:
			n = 4
		ASH:
			n = 5
	s.region_rect = Rect2(Vector2(n, row) * CELL, CELL)
	var at := foot[i]
	var pivot := rise + front
	at.y -= rise
	if n == 4: # deitada: o desenho cobre o vão inteiro
		var a := strip[i]
		pivot = 0.0
		match row:
			0: at = Vector2(a.position.x if dir[i].x > 0.0 else a.end.x, a.get_center().y + 16.0)
			1: at = Vector2(a.get_center().x, a.end.y)
			2: at = Vector2(a.get_center().x, a.position.y)
		if row > 0: # corre para o fundo da tela: quem anda ao lado dela fica na frente
			pivot = a.position.y - at.y
	s.offset = Vector2(-(CELL.x - FOOT.x) if s.flip_h else -FOOT.x, -FOOT.y - pivot * 0.5)
	s.position = at + Vector2(0, pivot)
