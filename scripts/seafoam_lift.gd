class_name SeafoamLift
extends Node2D

## Subida da galeria (S3v): a chaminé por onde a maré respira. Uma bacia redonda de cabeças de basalto, do tamanho exato do anel
## da regra (`exit_r`), com a luz da superfície caindo por uma fenda do teto. Enquanto o jogador espera, as pedras da borda
## acendem uma a uma no sentido do relógio e a água ferve do centro para fora: borda cheia, a água sobe com ele.
## Quem decide é o SeafoamTide; aqui só `progress` (0..1). É luz da escuridão (grupo site_light).

const SHADER := preload("res://shaders/seafoam_lift.gdshader")
const UP := 210.0 ## px do facho acima da bacia

var progress := 0.0
var light_r := 210.0
var light_tone := 2.0
var _mat := ShaderMaterial.new()
var _half := Vector2.ZERO


func setup(ring: float) -> void:
	z_as_relative = false
	z_index = -4
	_half = Vector2.ONE * (ring + 18.0)
	_mat.shader = SHADER
	_mat.set_shader_parameter("ring", ring * 0.5)
	material = _mat
	add_to_group("site_light")
	queue_redraw()


func show_progress(k: float) -> void:
	if k == progress:
		return
	progress = k
	_mat.set_shader_parameter("progress", k)


func _draw() -> void:
	draw_rect(Rect2(-_half.x, -_half.y - UP, _half.x * 2.0, _half.y * 2.0 + UP), Color.WHITE)
