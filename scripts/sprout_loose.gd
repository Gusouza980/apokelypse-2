class_name SproutLoose
extends Node2D

## Peça pesada solta da Torre Sprout (poucas, por isso é nó; quem manda é o SproutSway): sino caído, barril de incenso ou coruja
## entalhada. Parada, é obstáculo e entra na profundidade do mapa; com o piso inclinado, desliza até bater em parede, viga,
## beira de rombo ou outra peça.

const NAMES: Array[String] = ["Sino caído", "Barril de incenso", "Coruja entalhada"]
const R := 24.0
const BODY := 22.0
const PUSH := 0.96

var kind := 0
var vel := Vector2.ZERO
var resting := true
var hurt_cd := 0.0
var _obstacle := 0
var _shake := 0


func setup(piece: int, at: Vector2) -> void:
	kind = piece
	name = "SproutLoose"
	position = (at * 0.5).round() * 2.0
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	add_to_group("sprout_loose")
	var field := get_tree().get_first_node_in_group("clearing_map").call("relief_texture") as Texture2D
	if field != null:
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/relief_actor.gdshader")
		mat.set_shader_parameter("field", field)
		material = mat
	_obstacle = Obstacles.add(position, R)


func _exit_tree() -> void:
	if _obstacle != 0:
		Obstacles.remove(_obstacle)
		_obstacle = 0


## Aviso: treme no lugar.
func rattle(tick: int) -> void:
	var s := (tick / 4) % 2
	if s != _shake:
		_shake = s
		queue_redraw()


func release() -> void:
	resting = false
	_shake = 0
	vel = Vector2.ZERO
	if _obstacle != 0:
		Obstacles.remove(_obstacle)
		_obstacle = 0
	queue_redraw()


func settle() -> void:
	vel = Vector2.ZERO
	resting = true
	z_index = -3
	position = (position * 0.5).round() * 2.0
	if _obstacle == 0:
		_obstacle = Obstacles.add(position, R)


## Um passo. Devolve a velocidade do baque (0: não bateu).
func slide(dir: Vector2, accel: float, top: float, drag: float, delta: float, sway: SproutSway) -> float:
	hurt_cd = maxf(0.0, hurt_cd - delta)
	vel = (vel + dir * accel * delta).limit_length(top)
	var side := vel - dir * vel.dot(dir)
	vel -= side.limit_length(drag * 0.6 * delta) # com o piso girando, a peça faz a curva
	if vel.length_squared() < 4.0:
		return 0.0
	var to := position + vel * delta
	if _free(to, sway):
		position = to
		return 0.0
	var v := vel.length()
	for axis: Vector2 in [Vector2(vel.x, 0), Vector2(0, vel.y)]: # raspa ao longo da parede
		if absf(axis.x + axis.y) > v * 0.3 and _free(position + axis * delta, sway):
			position += axis * delta
			vel = axis * PUSH
			return 0.0
	vel = Vector2.ZERO
	return v


func _free(at: Vector2, sway: SproutSway) -> bool:
	for d: Vector2 in [Vector2(BODY, 0), Vector2(-BODY, 0), Vector2(0, BODY * 0.7), Vector2(0, -BODY)]:
		if sway.cell(at + d) != 1:
			return false
	if Obstacles.blocks(at, 14.0) or Obstacles.blocks(at + vel.normalized() * 10.0, 14.0):
		return false
	for other in sway.loose:
		if other != self and other.position.distance_squared_to(at) < 46.0 * 46.0 and other.position.distance_squared_to(at) < other.position.distance_squared_to(position):
			return false
	return true


func _draw() -> void:
	draw_texture_rect_region(SproutArt.ART, Rect2(-SproutArt.FOOT * 2.0 + Vector2(_shake * 2, 0), SproutArt.CELL * 2.0), SproutArt.region(SproutArt.Piece.BELL_LOOSE + kind))
