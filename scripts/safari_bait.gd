class_name SafariBait
extends Node2D

## Isca da Zona Safari no chão (uma por vez): puxa a horda perto dela (HordeSystem.lure_add), o raro mais perto vem comer e
## a manada de Tauros vira para ela. Dura `life` s. O monte de frutas fica ao lado do raro, perde uma fruta
## a cada mordida (só enquanto ele come) e o cheiro sobe em fiapos.

const ART := preload("res://assets/maps/safari_hunt.png")
const PX := 2.0
const STEP := 0.12 ## s entre passos da animação
const BITES := 6 ## frutas no monte
const SIDE := Vector2(38, 12) ## do pé do raro ao monte: o corpo dele fica à vista
const SMELL := Color("ffe2a0")

var left := 6.0
var eater: SafariRare ## quem come; null: isca jogada no vazio
var eat_s := 6.0
var _eaten := 0.0
var _life := 6.0
var _slot := -1
var _horde: HordeSystem
var _t := 0.0
var _drawn := -1


func start(secs: float, horde: HordeSystem, horde_r: float) -> void:
	left = secs
	_life = secs
	_horde = horde
	if horde != null:
		_slot = horde.lure_add(global_position, horde_r)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _physics_process(delta: float) -> void:
	left -= delta
	_t += delta
	if is_instance_valid(eater) and eater.mode == SafariRare.EATING:
		_eaten += delta
	var now := int(_t / STEP)
	if now != _drawn:
		_drawn = now
		queue_redraw()
	if left <= 0.0:
		queue_free()


func _exit_tree() -> void:
	if is_instance_valid(_horde) and _slot >= 0:
		_horde.lure_remove(_slot)
	_slot = -1


func _draw() -> void:
	if eater != null:
		draw_set_transform(SIDE)
	# Cai do alto nos primeiros passos e levanta poeira ao bater.
	var drop := maxf(0.0, 3.0 - _drawn) * 10.0
	if _drawn >= 3 and _drawn < 9:
		for side: float in [-1.0, 1.0]:
			draw_texture_rect_region(ART, Rect2(side * 20.0 - 32.0, -34, 64, 64), Rect2((_drawn - 3) * 32, 72, 32, 32))
	var k := clampi(int(_eaten / eat_s * (BITES + 0.6)), 0, BITES)
	draw_texture_rect_region(ART, Rect2(-32, -54 - drop, 64, 64), Rect2(k * 32, 0, 32, 32) if k < 4 else Rect2(192 + (k - 4) * 32, 72, 32, 32))
	if _drawn < 4:
		return
	# Cheiro: três fiapos de 1 px de arte que sobem em ziguezague.
	for i in 3:
		var u := fmod(_t * 0.7 + i * 0.33, 1.0)
		for j in 5:
			var y := -30.0 - u * 34.0 - j * PX
			var x := (i - 1) * 14.0 + roundf(sin((y + i * 9.0) * 0.16)) * PX
			if (j + _drawn) % 4 != 0:
				draw_rect(Rect2(roundf(x / PX) * PX, roundf(y / PX) * PX, PX, PX), Color(SMELL, 0.85 if u < 0.6 else 0.45))
