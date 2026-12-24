class_name SeafoamSplash
extends Node2D

## Água que salta (pedra que cai no canal, jogador que atravessa o gelo, subida pela chaminé): quatro quadros do atlas das
## Ilhas Espuma, e some.

const FRAME_S := 0.09

var _t := 0.0


static func at(tree: SceneTree, point: Vector2, over := true) -> void:
	var host := tree.get_first_node_in_group("world")
	if host == null:
		return
	var s := SeafoamSplash.new()
	s.z_as_relative = false
	s.z_index = 3 if over else -3
	s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	host.add_child(s)
	s.global_position = point


func _process(delta: float) -> void:
	var was := int(_t / FRAME_S)
	_t += delta
	if _t >= FRAME_S * 4.0:
		queue_free()
	elif int(_t / FRAME_S) != was:
		queue_redraw()


func _draw() -> void:
	draw_texture_rect_region(SeafoamArt.ART, Rect2(-SeafoamArt.FOOT * 2.0, SeafoamArt.CELL * 2.0), SeafoamArt.region(SeafoamArt.Piece.SPLASH + int(_t / FRAME_S)))
