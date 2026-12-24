class_name SproutBridge
extends Node2D

## Passarela de tábuas de um rombo da Torre Sprout: corre de debaixo do assoalho até a ilha quando o piso pende para lá e volta
## depois. Só desenho e relógio; o terreno é do SproutLayout (quem troca é o SproutSway).

const OUT_S := 0.45
const PLANK: Array[Color] = [Color("1c100c"), Color("5c3520"), Color("7f4d2c"), Color("a56c3e"), Color("cd955a")]
const ROPE: Array[Color] = [Color("5a3a1c"), Color("c89a52"), Color("ecca84")]

var gap := 0
var down := false ## no lugar
var _k := 0.0
var _left := 0.0
var _box := Rect2()
var _dir := Vector2.RIGHT


func setup(g: int) -> void:
	gap = g
	_box = SproutLayout.px(SproutLayout.BRIDGES[g])
	_dir = SproutLayout.DIRS[g]
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


## `want`: tem que estar no lugar. true no passo em que o terreno muda.
func step(delta: float, want: bool, back_s: float) -> bool:
	if want:
		_left = back_s
	else:
		_left -= delta
	var goal := 1.0 if _left > 0.0 else 0.0
	var was := _k
	_k = move_toward(_k, goal, delta / OUT_S)
	if _k != was:
		queue_redraw()
	if down != (_k >= 1.0):
		down = _k >= 1.0
		return true
	return false


## Tábuas atravessadas com corda dos dois lados; recolhida, só a ponta aparece na beira.
func _draw() -> void:
	var along := absf(_dir.x) > 0.5
	var size := _box.size
	var full := size.x if along else size.y
	var n := maxf(10.0, roundf(full * _k / 2.0) * 2.0)
	var w := (size.y if along else size.x) - 8.0
	var start := _box.position + Vector2(0, 4) if along else _box.position + Vector2(4, 0)
	if _dir.x + _dir.y < 0.0:
		start += Vector2(full - n, 0) if along else Vector2(0, full - n)
	_bar(start, along, 0.0, n, 6.0, w, Color(PLANK[0], 0.55)) # sombra no andar de baixo
	var at := 0.0
	var i := 0
	var tip := _dir.x + _dir.y > 0.0
	while at < n:
		var plank := minf(12.0, n - at)
		var o := n - at - plank if tip else at # as tábuas viajam com a ponta
		var tone := 2 + (i * 7 + gap) % 3 / 2
		var trim := float((i * 5 + gap * 3) % 3) * 2.0
		_bar(start, along, o, plank, trim, w - trim * 2.0, PLANK[0])
		_bar(start, along, o + 2.0, maxf(0.0, plank - 4.0), trim + 2.0, w - trim * 2.0 - 4.0, PLANK[tone])
		_bar(start, along, o + 2.0, 2.0, trim + 2.0, w - trim * 2.0 - 4.0, PLANK[tone + 1])
		for e in [8.0, w - 14.0]:
			_bar(start, along, o, plank, e, 6.0, ROPE[0])
			_bar(start, along, o + 2.0, maxf(0.0, plank - 6.0), e + 2.0, 2.0, ROPE[2 if i % 2 == 0 else 1])
		at += plank
		i += 1


## Retângulo com `o` e `n` ao longo da ponte e `a` e `w` de través.
func _bar(start: Vector2, along: bool, o: float, n: float, a: float, w: float, color: Color) -> void:
	if n <= 0.0 or w <= 0.0:
		return
	draw_rect(Rect2(start + (Vector2(o, a) if along else Vector2(a, o)), Vector2(n, w) if along else Vector2(w, n)), color)
