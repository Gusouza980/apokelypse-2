class_name BlackthornPearl
extends Sprite2D

## A pérola do santuário, entre os dois dragões: metade fogo, metade água. Gira devagar e dispara no aviso da troca; é o relógio da toca.

const TEX := preload("res://assets/maps/blackthorn_eggs.png")

var _p: BlackthornPools
var _turn := 0.0


func setup(owner_: Node, foot: Vector2) -> void:
	_p = owner_.get("pools")
	texture = TEX
	region_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scale = Vector2(2, 2)
	position = foot + Vector2(0, 0.5)


func _process(delta: float) -> void:
	_turn += delta * (13.0 if _p.warning() else 2.0)
	region_rect = Rect2(int(_turn) % 8 * 40, 48, 40, 40)
	offset = Vector2(0, -39.0 - roundf(sin(_turn * 0.5) * 1.4))
