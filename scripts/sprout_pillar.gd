class_name SproutPillar
extends Node2D

## Tronco vivo no centro da Torre Sprout (peça única). O pé é a peça PILLAR_FOOT do chão, que também é a colisão; aqui mora o
## tronco, que verga com o piso (shaders/sprout_pillar.gdshader) e racha na virada. A silhueta reta entra na profundidade.

const ART := preload("res://assets/maps/sprout_pillar.png")
const FOOT := Vector2(72, 100)
const LIFT := 14.0 ## px entre o pé da peça de chão e o do tronco
const BEND := 9.0 ## px de arte no topo com o piso todo inclinado

var _mat: ShaderMaterial
var _bend := 0.0
var _crack := 0.0
var _broken := false


func setup() -> void:
	name = "SproutPillar"
	position = SproutLayout.PILLAR + Vector2(0, -LIFT)
	z_index = -3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/sprout_pillar.gdshader")
	material = _mat
	get_tree().call_group("clearing_map", "set_gate_mask", position, ART.get_image())


## k: −1 a 1, para oeste ou leste.
func lean(k: float) -> void:
	var b := roundf(k * BEND)
	if b != _bend:
		_bend = b
		_mat.set_shader_parameter("bend", b)


func crack() -> void:
	_broken = true


func _process(delta: float) -> void:
	if _broken and _crack < 1.0:
		_crack = minf(1.0, _crack + delta * 1.4)
		_mat.set_shader_parameter("crack", _crack)
		_mat.set_shader_parameter("ghost", _crack)


func _draw() -> void:
	draw_texture_rect(ART, Rect2(-FOOT * 2.0, ART.get_size() * 2.0), false)
