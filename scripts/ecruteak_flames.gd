class_name EcruteakFlames
extends Node2D

## As chamas dos castiçais de Ecruteak (J7), no mapa e na arena, num nó só, por cima da horda: três por castiçal, que são também o
## fôlego dele; deitadas quando um fantasma sopra; fumaça ao apagar. E a vela que o jogador leva, que encolhe até acabar. Só lê.

const BITS := preload("res://assets/maps/ecruteak_bits.png")
const STEPS := 10.0

var feet := PackedVector2Array() ## pé de cada castiçal
var wicks: Array[Vector2] = []
var lives := PackedInt32Array() ## chamas acesas, 0 a 3
var windy := PackedByteArray()
var smoke := PackedFloat32Array() ## s de fumaça que faltam
var smoke_s := 1.6
var hand := 0.0 ## 0 a 1, o que resta da vela na mão
var _clock := 0.0
var _beat := -1


func _init() -> void:
	z_as_relative = false
	z_index = 3
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func begin(at: PackedVector2Array, tips: Array[Vector2]) -> void:
	feet = at
	wicks = tips
	lives.resize(at.size())
	windy.resize(at.size())
	smoke.resize(at.size())


func _process(delta: float) -> void:
	_clock += delta
	for i in smoke.size():
		smoke[i] = maxf(0.0, smoke[i] - delta)
	var b := int(_clock * STEPS)
	if b != _beat or hand > 0.0: # a da mão acompanha o corpo a cada quadro
		_beat = b
		queue_redraw()


func _draw() -> void:
	var cam := get_viewport().get_camera_2d()
	var mid := cam.get_screen_center_position() if cam != null else Vector2.ZERO
	for i in feet.size():
		var foot := feet[i]
		if absf(foot.x - mid.x) > 760.0 or absf(foot.y - mid.y) > 520.0:
			continue
		for k in wicks.size():
			var at := foot + wicks[k]
			if k < lives[i]:
				var f := (_beat + i + k * 2) % 4 + (4 if windy[i] == 1 else 0)
				draw_texture_rect_region(BITS, Rect2(at - Vector2(16, 34), Vector2(32, 40)), Rect2(f * 16, 0, 16, 20))
			elif smoke[i] > 0.0:
				var f := clampi(int((1.0 - smoke[i] / smoke_s) * 4.0), 0, 3)
				draw_texture_rect_region(BITS, Rect2(at - Vector2(16, 38), Vector2(32, 40)), Rect2(f * 16, 20, 16, 20))
	if hand <= 0.0 or (hand < 0.18 and _beat % 4 == 0):
		return
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or not player.visible:
		return
	# A vela na pata, do lado: a cera encolhe com o tempo.
	var at := ((player.global_position + Vector2(24, 2)) * 0.5).round() * 2.0
	var tall := 2 + int(ceilf(hand * 7.0))
	draw_texture_rect_region(BITS, Rect2(at + Vector2(-14, -10), Vector2(36, 12)), Rect2(41, 60, 18, 6))
	draw_texture_rect_region(BITS, Rect2(at + Vector2(-8, -10 - tall * 2), Vector2(16, tall * 2)), Rect2(44, 53, 8, tall))
	draw_texture_rect_region(BITS, Rect2(at + Vector2(-16, -42 - tall * 2), Vector2(32, 40)), Rect2(_beat % 4 * 16, 0, 16, 20))
