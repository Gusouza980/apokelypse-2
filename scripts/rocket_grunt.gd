class_name RocketGrunt
extends Node2D

## Recruta da Equipe Rocket (plano docs/plans/2026-12-09-kanto.md, fatia K6): peça única do Esconderijo Rocket (emboscada e
## assalto). Só visual e de cena: não entra no Combat (os golpes não o acertam; quem luta são os Pokémon que ele solta). Arte
## própria (assets/trainers/rocket_grunt_m e _f, tools/gen_grunt_sprites.py), desenhada pelo PmdSprite como as folhas dos
## Pokémon. Chega num estalo de fumaça, fica de frente para o jogador (recua se ele chega perto), joga as pokébolas
## (`throw_to`: a bola voa em arco e estoura no ponto) e foge correndo (`leave`) até sumir. Enquanto está no mapa, o
## esconderijo fica em alerta (grupo rocket_alert: o pulso vermelho das luzes de alerta, Atmosphere).

const ROOT := "res://assets/trainers/rocket_grunt_%s/"
const Parts := preload("res://scripts/fx_particles.gd")
const Wild := preload("res://scripts/wild_enemy.gd")
const SMOKE := Color(0.62, 0.6, 0.66)
const BALL_TIME := 0.42
const KEEP_AWAY := 130.0 ## px: o jogador perto assim e ele recua
const WALK_SPD := 70.0
const RUN_SPD := 210.0
const LEAVE_S := 1.6

## Quantas bolas jogou (checks).
var thrown := 0
var leaving := false

var _sprite: PmdSprite
var _player: Node2D
var _alert_t := 1.6 ## o "!" vermelho em cima da cabeça na chegada
var _leave_t := 0.0
var _dir := Vector2.RIGHT
## Bolas no ar: de onde, para onde e quanto falta (até 8 de uma vez).
var _ball_from := PackedVector2Array()
var _ball_to := PackedVector2Array()
var _ball_t := PackedFloat32Array()

static var _book: Dictionary = {}
static var _half := PackedVector2Array() ## meia bola (a metade vermelha), raio 4


## `variant` "m" (recruta) ou "f" (recruta mulher).
func setup(variant: String) -> void:
	add_to_group("rocket_grunt")
	add_to_group("rocket_alert")
	y_sort_enabled = true
	if _book.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ROOT % "m" + "meta.json"))
		_book = parsed if parsed is Dictionary else {}
	# Poça de luz vermelha no chão: o recruta de preto não some no piso escuro do esconderijo.
	var glow := Polygon2D.new()
	glow.color = Color(1.0, 0.25, 0.2, 0.16)
	var pts := PackedVector2Array()
	for k in 16:
		var a := float(k) / 16.0 * TAU
		pts.append(Vector2(cos(a) * 30.0, sin(a) * 13.0))
	glow.polygon = pts
	glow.z_index = -2
	add_child(glow)
	var shadow := Polygon2D.new()
	shadow.color = Color(0, 0, 0, 0.32)
	shadow.polygon = PackedVector2Array([Vector2(-12, 0), Vector2(-8, -3), Vector2(0, -4), Vector2(8, -3), Vector2(12, 0), Vector2(8, 3), Vector2(0, 4), Vector2(-8, 3)])
	shadow.z_index = -1
	add_child(shadow)
	_sprite = PmdSprite.new()
	_sprite.name = "Sprite"
	add_child(_sprite)
	var path := ROOT % variant
	_sprite.use_sheets(_book, {"Idle": path + "Idle.png", "Walk": path + "Walk.png"})
	Parts.burst(get_tree(), Parts.DUST, global_position - Vector2(0, 14), 14, 120.0, -PI * 0.5, TAU, SMOKE, 9.0, 0.6)
	if _half.is_empty():
		for k in 9:
			var a := PI + float(k) / 8.0 * PI
			_half.append(Vector2(cos(a), sin(a)) * 4.0)


## A pokébola sai da mão dele e estoura em `to` (só o desenho: quem cria os Pokémon é a emboscada).
func throw_to(to: Vector2) -> void:
	if _ball_t.size() >= 8:
		return
	_ball_from.append(global_position - Vector2(0, 26))
	_ball_to.append(to)
	_ball_t.append(BALL_TIME)
	thrown += 1


## Foge correndo para longe do jogador e some.
func leave() -> void:
	if leaving:
		return
	leaving = true
	_leave_t = LEAVE_S
	remove_from_group("rocket_alert")
	if _player != null and is_instance_valid(_player):
		var off := global_position - _player.global_position
		_dir = off.normalized() if off.length_squared() > 1.0 else Vector2.RIGHT


func _process(delta: float) -> void:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _alert_t > 0.0:
		_alert_t -= delta
		queue_redraw()
	_tick_balls(delta)
	if leaving:
		_leave_t -= delta
		global_position += _dir * RUN_SPD * delta
		_sprite.facing = PmdSprite.dir_from_angle(_dir.angle())
		_sprite.loop("Walk", 2.0)
		_sprite.advance(delta)
		modulate.a = clampf(_leave_t / (LEAVE_S * 0.5), 0.0, 1.0)
		if _leave_t <= 0.0:
			Parts.burst(get_tree(), Parts.DUST, global_position - Vector2(0, 14), 10, 100.0, -PI * 0.5, TAU, SMOKE, 8.0, 0.5)
			queue_free()
		return
	if _player == null:
		return
	var off := global_position - _player.global_position
	var moving := false
	if off.length_squared() < KEEP_AWAY * KEEP_AWAY:
		# Recua (sem atravessar muro: o mesmo passo livre da horda).
		var step := Wild.free_step(global_position, off.normalized(), WALK_SPD, false, delta)
		if step != Vector2.ZERO:
			global_position += step
			moving = true
	_sprite.facing = PmdSprite.dir_from_angle((-off).angle())
	_sprite.loop("Walk" if moving else "Idle", 1.0)
	_sprite.advance(delta)


func _tick_balls(delta: float) -> void:
	if _ball_t.is_empty():
		return
	for i in range(_ball_t.size() - 1, -1, -1):
		_ball_t[i] -= delta
		if _ball_t[i] <= 0.0:
			Parts.burst(get_tree(), Parts.SPARK, _ball_to[i] - Vector2(0, 8), 10, 160.0, -PI * 0.5, TAU, Color(1.0, 0.95, 0.85), 2.0, 0.35)
			Parts.burst(get_tree(), Parts.DUST, _ball_to[i] - Vector2(0, 6), 5, 70.0, -PI * 0.5, TAU, Color(1.0, 1.0, 1.0, 0.8), 8.0, 0.4)
			_ball_from.remove_at(i)
			_ball_to.remove_at(i)
			_ball_t.remove_at(i)
	queue_redraw()


## A pokébola em arco: vermelha em cima, branca embaixo, a faixa preta. Na chegada, o "!" vermelho acima da cabeça.
func _draw() -> void:
	if _alert_t > 0.0 and not leaving:
		var hop := -absf(sin(_alert_t * 9.0)) * 3.0
		var at := Vector2(0, -78 + hop)
		draw_rect(Rect2(at - Vector2(7, 9), Vector2(14, 18)), Color(0.06, 0.06, 0.08))
		draw_rect(Rect2(at - Vector2(5, 7), Vector2(10, 14)), Color(0.86, 0.12, 0.14))
		draw_rect(Rect2(at - Vector2(1, 5), Vector2(2, 7)), Color(1, 1, 1))
		draw_rect(Rect2(at + Vector2(-1, 3), Vector2(2, 2)), Color(1, 1, 1))
	for i in _ball_t.size():
		var k := 1.0 - _ball_t[i] / BALL_TIME
		var at := _ball_from[i].lerp(_ball_to[i], k) - Vector2(0, sin(k * PI) * 46.0) - global_position
		draw_circle(at, 5.0, Color(0.06, 0.06, 0.08))
		draw_circle(at, 4.0, Color(0.95, 0.95, 0.95))
		draw_set_transform(at)
		draw_colored_polygon(_half, Color(0.85, 0.12, 0.14))
		draw_set_transform(Vector2.ZERO)
		draw_line(at - Vector2(4, 0), at + Vector2(4, 0), Color(0.06, 0.06, 0.08), 1.0)
		draw_circle(at, 1.4, Color(1, 1, 1))
