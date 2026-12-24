class_name BlackthornEgg
extends Node2D

## O ovo de um ninho da toca: dorme em pedra, acorda balançando, mostra a chama e a gota que já recebeu, racha e choca. Desenho só.

const TEX := preload("res://assets/maps/blackthorn_eggs.png")
const BABY := preload("res://assets/pokemon/147/Idle.png")
const BABY_CELL := Vector2(32, 40)

var _w: Node
var _k := 0
var _beat := -1


func setup(owner_: Node, k: int) -> void:
	_w = owner_
	_k = k
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	position = BlackthornLayout.NESTS[k] + Vector2(0, 0.5)


func _process(_delta: float) -> void:
	var beat := int(Time.get_ticks_msec() / 110)
	if beat != _beat:
		_beat = beat
		queue_redraw()


func _draw() -> void:
	var mine := int(_w.get("nest")) == _k
	var st := int(_w.get("nest_state")) if mine else 0
	var got: Array = _w.get("got")
	var f := 0
	if st == BlackthornTide.AWAKE:
		f = 3 if bool(got[0]) else 4 if bool(got[1]) else (1 + _beat % 2 if _beat % 12 < 4 else 1)
	elif st == BlackthornTide.HATCHED:
		f = 5 + _beat % 2 if float(_w.get("nest_t")) > 4.4 else 7
	# No fundo da bacia do ninho; o pé da peça fica 22 px abaixo.
	draw_texture_rect_region(TEX, Rect2(-40, -122, 80, 96), Rect2(f * 40, 0, 40, 48))
	if st == BlackthornTide.HATCHED and f == 7:
		var up := 10.0 * absf(sin(float(_beat) * 0.5))
		draw_texture_rect_region(BABY, Rect2(-32, -128.0 - up, 64, 80), Rect2(BABY_CELL.x * float(_beat / 2 % 4), 0, BABY_CELL.x, BABY_CELL.y))
	if st != BlackthornTide.AWAKE:
		return
	# Os dois pedidos acima do ovo, apagados até chegarem.
	draw_rect(Rect2(-52, -186, 104, 52), BlackthornMarks.INK)
	for el in 2:
		BlackthornMarks.seal(self, el, Vector2(-25 + 50 * el, -160), bool(got[el]) or _beat % 8 < 2, 2.0)
