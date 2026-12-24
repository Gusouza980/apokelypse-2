class_name AzaleaWebView
extends Node2D

## Desenho de uma teia do AzaleaSling: um quadro com o shader azalea_web, na ordem de profundidade de quem anda (o pé é a linha da
## teia; esticada, o pé do jogador). Peça única: 16 na estufa, 4 na arena.

const WEB := preload("res://shaders/azalea_web.gdshader")
const ROOM := 118.0 ## folga em volta, em px de mundo: o quanto a teia estica

var _s: AzaleaSling
var _w := 0
var _mat := ShaderMaterial.new()
var _half := Vector2.ZERO
var _anchor := Vector2.ZERO


func setup(sling: AzaleaSling, w: int) -> void:
	_s = sling
	_w = w
	name = "AzaleaWeb%d" % w
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_anchor = (sling.mid[w] * 0.5).round() * 2.0
	var arm := (sling.along[w] * sling.half[w] * 0.5).round()
	_half = Vector2(absf(arm.x) * 2.0 + ROOM, absf(arm.y) * 2.0 + ROOM)
	_half = (_half * 0.5).round() * 2.0
	_mat.shader = WEB
	_mat.set_shader_parameter("a", -arm)
	_mat.set_shader_parameter("b", arm)
	_mat.set_shader_parameter("size", _half * 0.5)
	material = _mat
	position = _anchor


func _process(_delta: float) -> void:
	var at := _anchor
	var pulled := _s.held == _w
	if pulled:
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			at = player.global_position + AzaleaSling.LIFT
	var foot := maxf(_anchor.y, at.y) - 1.0
	if position.y != foot:
		position.y = foot
		queue_redraw()
	_mat.set_shader_parameter("m", ((at - _anchor) * 0.5).round())
	_mat.set_shader_parameter("tense", _s.stretch if pulled else 0.0)
	_mat.set_shader_parameter("slack", clampf(_s.rest[_w] * 1.5, 0.0, 1.0) * (1.0 - _s.shake[_w]))
	_mat.set_shader_parameter("shake", _s.shake[_w])
	_mat.set_shader_parameter("cut", _s.cut[_w] == 1)


func _draw() -> void:
	draw_rect(Rect2(_anchor - position - _half, _half * 2.0), Color.WHITE)
