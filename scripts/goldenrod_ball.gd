class_name GoldenrodBall
extends Node2D

## O que rola e ricocheteia em Goldenrod (J5): a Miltank enrolada (COW) ou a bola de corda da arena (TOY). Peça única, então é nó.
## Guarda o próprio caminho (GoldenrodPath) e anda por ele; quem manda, dá dano e decide é o dono (GoldenrodRoll no mapa,
## arena_goldenrod.gd no final). `position` é o centro da colisão, no chão.

enum { COW, TOY }
enum { REST, AIM, ROLL }
const R := 30.0
const SHOW := 3 ## trechos desenhados na mira
const CELL := 44.0
const SHEETS: Array[Texture2D] = [preload("res://assets/maps/goldenrod_ball.png"), preload("res://assets/maps/goldenrod_toy.png")]
const BITS := preload("res://assets/maps/goldenrod_bits.png")
const IDLE := preload("res://assets/pokemon/241/Idle.png")
const WALK := preload("res://assets/pokemon/241/Walk.png")
const SPIN_PX := 76.0 ## px de chão por volta
const STEPS := 12.0

var kind := COW
var state := REST
var path := GoldenrodPath.new()
var dir := Vector2.RIGHT
var level := 0 ## batidas neste rolamento
var speed := 0.0
var speeds := PackedFloat32Array() ## px/s por nível
var locked := false
var t := 0.0
var dizzy := 0.0 ## s de tontura que faltam
var hurt_cd := 0.0
var last_hit := GoldenrodPath.NONE ## peça da última batida
var gone := false ## não desenha (a bola de corda fora de campo)
var walking := false
var _roll := 0.0
var _was := Vector2.ZERO
var _beat := -1
var _clock := 0.0


func setup(what: int, at: Vector2, speeds_: PackedFloat32Array) -> void:
	kind = what
	name = "GoldenrodBall"
	position = at
	speeds = speeds_
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	path.ball = R
	var map := get_tree().get_first_node_in_group("clearing_map")
	var field := map.call("relief_texture") as Texture2D if map != null else null
	if field != null:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/relief_actor.gdshader")
		mat.set_shader_parameter("field", field)
		material = mat


## Mira em `target`: o caminho é o que ela vai fazer.
func aim(target: Vector2) -> void:
	state = AIM
	walking = false
	var d := target - position
	if d.length_squared() > 16.0:
		dir = d.normalized()
	path.solve(position, dir, SHOW)


func launch() -> void:
	state = ROLL
	level = 0
	locked = true
	speed = speeds[0]
	last_hit = GoldenrodPath.NONE


## Para: tonta por `secs`, e `wait` s até a próxima mira.
func rest(secs: float, wait: float) -> void:
	state = REST
	locked = false
	dizzy = secs
	t = wait
	walking = false
	path.points.clear()
	path.hits.clear()
	queue_redraw()


## Um passo do rolamento. true se bateu (a peça em `last_hit`).
func step(delta: float) -> bool:
	hurt_cd = maxf(0.0, hurt_cd - delta)
	_was = position
	var left := speed * delta
	_roll += left
	var to := path.points[1]
	var d := position.distance_to(to)
	if left < d:
		position += dir * left
		return false
	position = to
	last_hit = path.hits[0]
	dir = path.dirs[0]
	level += 1
	speed = speeds[mini(level, speeds.size() - 1)]
	path.solve(position, dir, SHOW)
	return true


## `p` entrou na bola neste passo (e não estava nela no anterior).
func struck(p: Vector2, r2: float) -> bool:
	return position.distance_squared_to(p) < r2 and _was.distance_squared_to(p) >= r2


## Anda até `target` sem atravessar nada (a Miltank que ficou longe).
func trot(target: Vector2, v: float, delta: float) -> void:
	var d := (target - position).normalized() * v * delta
	walking = true
	dir = d.normalized()
	if path.fits(position + d):
		position += d
	elif path.fits(position + Vector2(d.x, 0)):
		position.x += d.x
	elif path.fits(position + Vector2(0, d.y)):
		position.y += d.y
	else:
		walking = false


func _process(delta: float) -> void:
	_clock += delta
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		z_index = 1 if position.y > player.global_position.y else -3
	var beat := int(_clock * STEPS)
	if beat != _beat or state == ROLL:
		_beat = beat
		queue_redraw()


static func facing(d: Vector2) -> int:
	return posmod(int(roundf(d.angle() / (TAU / 8.0))), 8)


func _draw() -> void:
	if gone:
		return
	var off := (position * 0.5).round() * 2.0 - position # o desenho na grade de arte
	if kind == COW and state == REST:
		_draw_cow(off)
		return
	# Sombra de contato: três fiadas, mais larga no meio.
	for k in 3:
		var w: float = [44.0, 60.0, 44.0][k]
		draw_rect(Rect2(off + Vector2(-w * 0.5 + 6, 18 + k * 4), Vector2(w, 4)), Color(0.10, 0.04, 0.12, 0.42))
	var hop := 0.0
	var spin := int(_roll / SPIN_PX * 8.0) % 8
	var shake := Vector2.ZERO
	if state == AIM: # patina no lugar: gira cada vez mais depressa e treme
		spin = int(_clock * (26.0 if locked else 14.0)) % 8
		shake = Vector2(2.0 if _beat % 2 == 0 else 0.0, 0)
	else:
		hop = absf(sin(_roll / SPIN_PX * TAU)) * 4.0
	var at := off + shake - Vector2(CELL, CELL + 12.0 + snappedf(hop, 2.0))
	draw_texture_rect_region(SHEETS[kind], Rect2(at, Vector2(CELL, CELL) * 2.0), Rect2(spin * CELL, facing(dir) * CELL, CELL, CELL))


func _draw_cow(off: Vector2) -> void:
	var row: int = [2, 1, 0, 7, 6, 5, 4, 3][facing(dir)] if walking else 0 # linhas das folhas: sul, sudeste, leste...
	var sheet := WALK if walking else IDLE
	var size := Vector2(32, 40) if walking else Vector2(32, 48)
	var foot := Vector2(16, 24) if walking else Vector2(16, 28)
	var frame := int(_clock * 7.0) % 4 if walking else (0 if dizzy <= 0.0 else int(_clock * 3.0) % 2)
	for k in 3:
		var w: float = [30.0, 46.0, 30.0][k]
		draw_rect(Rect2(off + Vector2(-w * 0.5 + 4, 8 + k * 4), Vector2(w, 4)), Color(0.10, 0.04, 0.12, 0.42))
	var sway := Vector2(roundf(sin(_clock * 5.0)) * 3.0, 0) if dizzy > 0.0 else Vector2.ZERO
	draw_texture_rect_region(sheet, Rect2(off + sway - foot * 3.0 + Vector2(0, 12), size * 3.0), Rect2(Vector2(frame, row) * size, size))
	if dizzy > 0.0:
		for k in 3:
			var a := _clock * 4.0 + k * TAU / 3.0
			var at := off + Vector2(cos(a) * 34.0, -66.0 + sin(a) * 10.0)
			draw_texture_rect_region(BITS, Rect2((at * 0.5).round() * 2.0 - Vector2(32, 32), Vector2(64, 64)), Rect2((10 + (_beat + k) % 4) * 32, 0, 32, 32))
