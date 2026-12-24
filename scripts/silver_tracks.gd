class_name SilverTracks
extends Node2D

## Desenho das pegadas e da placa que se solta (SilverField), na subida e na arena do Red. No chão, cada pegada é um buraco com a beira
## acesa; por cima da horda, só um pontilhado de ouro, a pegada que falta alcançar (quatro cantos que fecham) e as setas até ela. A
## placa racha em estilhas do meio para a beira e desce para o sul em pedaços.

const MOVES := preload("res://assets/arena/silver/moves.png")
const CELL := 48.0
const STEPS := 15.0
const INK := Color(0.10, 0.08, 0.20, 0.9)
const HOLE := Color(0.17, 0.15, 0.36)
const RIM := Color(1.0, 1.0, 1.0)
const GOLD := Color("ffd040")
const SLIDE_S := 0.75

var _f: SilverField
var _over: Node2D
var _clock := 0.0
var _beat := -1


func setup(field: SilverField) -> void:
	_f = field
	name = "SilverTracks"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -2
	_over = Node2D.new()
	_over.name = "Over"
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.z_as_relative = false
	_over.z_index = 3
	_over.draw.connect(_draw_over)
	add_child(_over)


static func sprite(on: CanvasItem, col: int, row: int, p: Vector2, tint := Color.WHITE, k := 2.0) -> void:
	var s := CELL * k
	on.draw_texture_rect_region(MOVES, Rect2((p * 0.5).round() * 2.0 - Vector2(s, s) * 0.5, Vector2(s, s)), Rect2(col * CELL, row * CELL, CELL, CELL), tint)


func _process(delta: float) -> void:
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	queue_redraw()
	_over.queue_redraw()


func _draw() -> void:
	var n := _f.pts.size()
	for i in n:
		var a := _f.pts[i]
		var d := (_f.pts[i + 1] - a if i < n - 1 else a - _f.pts[i - 1] if i > 0 else Vector2.DOWN).normalized()
		var left := 1.0 - (_f.now - _f.born[i]) / _f.life
		var fade := minf(1.0, left * 3.0)
		var q := ((a + Vector2(-d.y, d.x) * (6.0 if i % 2 == 0 else -6.0)) * 0.5).round() * 2.0
		draw_rect(Rect2(q - Vector2(4, 4), Vector2(8, 8)), Color(HOLE, 0.85 * fade))
		draw_rect(Rect2(q + Vector2(-4, 4), Vector2(8, 2)), Color(RIM, 0.9 * fade))
		draw_rect(Rect2(q - Vector2(6, 2), Vector2(2, 4)), Color(HOLE, 0.5 * fade))
	if _f.slab_t > 0.0:
		_draw_cracks(1.0 - _f.slab_t / _f.crack_s)
	elif _f.slab_t > -SLIDE_S:
		_draw_slide(-_f.slab_t / SLIDE_S)


## Estilhas do meio até a beira, e a beira inteira aberta.
func _draw_cracks(k: float) -> void:
	var mid := _f.slab_mid()
	var n := _f.slab.size()
	for i in n:
		var a := _f.slab[i]
		var b := _f.slab[(i + 1) % n]
		AzaleaMarks.strand(self, a, b, INK, 8)
		AzaleaMarks.strand(self, a, b, GOLD if (i + _beat) % 3 == 0 else RIM, 4)
		if i % maxi(1, n / 9) == 0:
			var was := mid
			for s in range(1, 6):
				var u := float(s) / 5.0
				if u > k * 1.2:
					break
				var q := mid.lerp(a, u) + (a - mid).normalized().orthogonal() * (9.0 if s % 2 == 0 else -9.0) * (1.0 - u)
				AzaleaMarks.strand(self, was, q, INK, 4)
				was = q


## Os pedaços da placa correm para o sul e se desfazem.
func _draw_slide(u: float) -> void:
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for q in _f.slab:
		lo = lo.min(q)
		hi = hi.max(q)
	var step := maxf(34.0, (hi - lo).length() / 13.0)
	var y := lo.y + step * 0.5
	var row := 0
	while y < hi.y:
		var x := lo.x + step * (0.5 if row % 2 == 0 else 1.0)
		while x < hi.x:
			var p := Vector2(x, y)
			if _f.in_slab(p):
				var seed_ := PmdHash.unit(int(x), int(y), 15)
				var at := p + Vector2((seed_ - 0.5) * 30.0 * u, (40.0 + 70.0 * seed_) * u * u + 14.0 * u)
				sprite(self, 0 if seed_ > 0.6 else 1 if seed_ > 0.25 else 2, 0, at, Color(1, 1, 1, clampf((1.0 - u) * 1.8, 0.0, 1.0)), 2.0)
			x += step
		y += step * 0.8
		row += 1


func _draw_over() -> void:
	var n := _f.pts.size()
	for i in range(n % 2, n, 2):
		var left := 1.0 - (_f.now - _f.born[i]) / _f.life
		var q := (_f.pts[i] * 0.5).round() * 2.0
		if left < 0.25 and _beat % 4 < 2:
			continue
		_over.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), Color(INK, 0.55))
		_over.draw_rect(Rect2(q - Vector2(1, 1), Vector2(2, 2)), Color(GOLD, 0.9))
	if _f.goal >= 0 and _f.goal < n:
		var at := _f.pts[_f.goal]
		var from := _f.pts[-1]
		var d := from.direction_to(at)
		var run := from.distance_to(at)
		var k := 30.0 + float(_beat % 5) * 4.0
		while k < run - 20.0:
			AzaleaMarks.chevron(_over, from + d * k, d, GOLD, 2.0)
			k += 26.0
		for q in 4:
			var v := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(q))
			AzaleaMarks.chevron(_over, at + v * (18.0 + 2.0 * float(_beat % 4)), -v, GOLD, 2.0)
