extends Node2D

## Estouro da bomba: o ícone da bomba e um anel laranja.

const Icon := preload("res://scripts/pixel_icon.gd")

var _age := 0.0


func _ready() -> void:
	z_index = 6
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(delta: float) -> void:
	_age += delta
	queue_redraw()
	if _age >= 0.45:
		queue_free()


func _draw() -> void:
	var k := clampf(_age / 0.45, 0.0, 1.0)
	draw_arc(Vector2.ZERO, 18.0 + k * 70.0, 0.0, TAU, 28, Color(1.0, 0.45, 0.16, 1.0 - k), 3.0, true)
	var size := 28.0 + k * 10.0
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * (1.0 - k * 0.3))
	draw_texture_rect(Icon.texture("bomb"), Rect2(-size * 0.5, -size * 0.5, size, size), false)
