class_name VictoryDust
extends Node2D

## Poeira do desabamento da Estrada Vitória (S4v; shaders/victory_dust.gdshader). `front`: a nuvem que sobe do sul, com a crista na
## linha exata em que fere (global_position.y). `fall`: os fios de pó que caem do teto no aviso e durante a corrida.

const FRONT_UP := 48.0 ## px de pó solto à frente da crista (só aviso, não fere)
const FRONT_SIZE := Vector2(2200, 1100)
const FALL_SIZE := Vector2(1500, 900)
const FADE_S := 0.7

var front: ColorRect
var fall: ColorRect
var falling := false ## o teto está cedendo
var _fall_k := 0.0
var _front_k := 0.0
var on := false ## a frente fere
var _player: Node2D


func _ready() -> void:
	z_as_relative = false
	z_index = 6
	var shader: Shader = load("res://shaders/victory_dust.gdshader")
	fall = _quad(shader, FALL_SIZE, false)
	front = _quad(shader, FRONT_SIZE, true)
	front.position = Vector2(-FRONT_SIZE.x * 0.5, -FRONT_UP)
	visible = false


func _quad(shader: Shader, size: Vector2, is_front: bool) -> ColorRect:
	var q := ColorRect.new()
	q.size = size
	q.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("front", is_front)
	q.material = mat
	add_child(q)
	return q


## Fim do desabamento: a nuvem se desfaz em pontilhado, sem ferir.
func settle() -> void:
	on = false
	falling = false


func _process(delta: float) -> void:
	_front_k = move_toward(_front_k, 1.0 if on else 0.0, delta / (0.25 if on else FADE_S))
	_fall_k = move_toward(_fall_k, 1.0 if falling else 0.0, delta / FADE_S)
	visible = _front_k > 0.0 or _fall_k > 0.0
	if not visible:
		return
	front.visible = _front_k > 0.0
	fall.visible = _fall_k > 0.0
	(front.material as ShaderMaterial).set_shader_parameter("amount", _front_k)
	(front.material as ShaderMaterial).set_shader_parameter("line_y", global_position.y)
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
	if _player != null:
		(front.material as ShaderMaterial).set_shader_parameter("body", _player.global_position)
	(fall.material as ShaderMaterial).set_shader_parameter("amount", _fall_k)
	var cam := get_viewport().get_camera_2d()
	if cam != null:
		fall.global_position = cam.get_screen_center_position() - FALL_SIZE * 0.5
