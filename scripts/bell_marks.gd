class_name BellMarks
extends Node2D

## Marcas da Torre Sino (dois nós para tudo). No chão: os cordões que ligam os sinos vizinhos, a base acesa do sino pronto e as ondas.
## Por cima da horda: o número de cada sino na corrente que sairia do mais perto, as contas do Grande Sino, o descanso, o fogo sagrado
## e a sombra do Ho-Oh. Só lê BellSong e BellChime. As ondas têm desenho por tipo (barras, losangos, contas): a cor nunca é o único
## sinal. `wave`, `beads` e `digit` também servem à arena (bell_moves.gd).

const INK := Color(0.045, 0.040, 0.055, 0.92)
const PAPER := Color("fff8e2")
const CORD := Color("d8c07c")
const STEPS := 14.0
const TOP: Array[float] = [122.0, 104.0, 128.0, 128.0] ## alto de cada peça, px de mundo
const BIRD := preload("res://assets/pokemon/250/Walk.png")
const DIGITS: Array[String] = ["111101101101111", "010110010010111", "111001111100111", "111001111001111", "101101111001001", "111100111001111", "111100111101111", "111001010010010", "111101111101111", "111101111001111"]

var _s: BellSong
var _over: Node2D
var _clock := 0.0
var _beat := -1


func setup(song: BellSong) -> void:
	_s = song
	z_as_relative = false
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_as_relative = false
	_over.z_index = 3
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.draw.connect(_draw_over)
	add_child(_over)


func _process(delta: float) -> void:
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat == _beat and _s.chime.w_at.is_empty(): # as ondas andam a cada quadro; o resto, em 14 passos por segundo
		return
	_beat = beat
	queue_redraw()
	_over.queue_redraw()


func _eye() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position() if cam != null else Vector2.ZERO


static func snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


## Onda de um sino: duas beiras escuras, a crista clara e, nela, o desenho do tipo. Quanto maior o passo, mais grossa.
static func wave(on: CanvasItem, at: Vector2, r: float, most: float, kind: int, step: int, eye: Vector2) -> void:
	var fade := clampf((most - r) / 90.0, 0.25, 1.0)
	var c := BellSong.KIND_COLOR[kind]
	c.a = fade
	var w := 4.0 + minf(4.0, float(step) - 1.0) * 1.5
	var arcs := 48
	var n := maxi(12, int(r * TAU / 46.0))
	on.draw_arc(at, r, 0.0, TAU, arcs, Color(INK, 0.75 * fade), w + 6.0)
	on.draw_arc(at, r, 0.0, TAU, arcs, c, w)
	for back in mini(step, 4): # um eco atrás para cada passo
		var q := r - 15.0 - 11.0 * float(back)
		if q > 10.0:
			on.draw_arc(at, q, 0.0, TAU, arcs, Color(c, 0.40 * fade), 2.0)
	for i in n:
		var d := Vector2.from_angle(TAU * float(i) / float(n))
		var p := snap(at + d * r)
		if not RageMarks.seen(p, eye, 20.0):
			continue
		match kind:
			BellLayout.GOLD, BellLayout.GREAT: # barras para fora
				on.draw_line(p, p + d * 15.0, Color(INK, fade), 9.0)
				on.draw_line(p + d, p + d * 13.0, Color(PAPER, fade), 5.0)
			BellLayout.GLASS: # losangos
				var s := Vector2(-d.y, d.x) * 7.0
				on.draw_colored_polygon(PackedVector2Array([p + d * 14.0, p + s * 1.4, p - d * 9.0, p - s * 1.4]), Color(INK, fade))
				on.draw_colored_polygon(PackedVector2Array([p + d * 10.0, p + s * 0.9, p - d * 5.0, p - s * 0.9]), Color(PAPER, fade))
			_: # guizos: contas com o talho
				on.draw_circle(p, 9.0, Color(INK, fade))
				on.draw_circle(p, 6.0, Color(PAPER, fade))
				on.draw_rect(Rect2(p - Vector2(4, 0), Vector2(8, 2)), Color(INK, fade))


static func digit(on: CanvasItem, n: int, mid: Vector2, px: float, c: Color) -> void:
	var o := snap(mid - Vector2(1.5, 2.5) * px)
	var bits := DIGITS[clampi(n, 0, 9)]
	for pass_ in 2:
		for k in 15:
			if bits[k] == "1":
				var r := Rect2(o + Vector2(k % 3, k / 3) * px, Vector2(px, px))
				on.draw_rect(r.grow(2.0) if pass_ == 0 else r, INK if pass_ == 0 else c)


## Contas do Grande Sino: `got` cheias de `most`.
static func beads(on: CanvasItem, mid: Vector2, got: int, most: int, blink: bool) -> void:
	var x := mid.x - float(most - 1) * 13.0
	on.draw_rect(Rect2(snap(Vector2(x - 18.0, mid.y - 14.0)), Vector2(float(most - 1) * 26.0 + 36.0, 28)), INK)
	for k in most:
		var p := snap(Vector2(x + 26.0 * float(k), mid.y))
		on.draw_circle(p, 9.0, Color("8a7850"))
		on.draw_circle(p, 7.0, (PAPER if blink else Color("ffd873")) if k < got else Color("2a2530"))


func _draw() -> void:
	if not _s.playing():
		return
	var eye := _eye()
	var ch := _s.chime
	for i in ch.size():
		for k in range(i + 1, ch.size()):
			var a := ch.foot[i]
			var b := ch.foot[k]
			if a.distance_squared_to(b) <= ch.reach * ch.reach and RageMarks.seen((a + b) * 0.5, eye, 200.0) and (ch.need[i] == 0 or ch.need[k] == 0):
				_cord(a, b, ch.order[i] > 0 and ch.order[k] > 0 and absi(ch.order[i] - ch.order[k]) == 1, ch.order[i] < ch.order[k])
	for i in ch.size():
		if RageMarks.seen(ch.foot[i], eye, 80.0) and ch.can(i):
			_base(ch.foot[i], ch.need[i] > 0, i == ch.near)
	for w in ch.w_at.size():
		wave(self, ch.w_at[w], ch.w_r[w], ch.w_max[w], ch.w_kind[w], ch.w_step[w], eye)


## Cordão embutido no chão; aceso, corre no sentido da corrente que vai sair.
func _cord(a: Vector2, b: Vector2, lit: bool, fwd: bool) -> void:
	var d := (b - a).normalized()
	var whole := a.distance_to(b)
	var q := 74.0
	var i := 0
	while q < whole - 66.0:
		var p := snap(a + d * q)
		draw_rect(Rect2(p - Vector2(5, 3), Vector2(10, 8)), Color(INK, 0.62))
		var on := lit and posmod((_beat / 2) * (1 if fwd else -1) - i, 4) == 0
		draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 4)), PAPER if on else (Color("ffd873") if lit else CORD))
		q += 22.0
		i += 1


## Quatro cantoneiras na base do sino pronto: é o que se pode tocar.
func _base(at: Vector2, big: bool, hot: bool) -> void:
	var half := Vector2(96 if big else 62, 22)
	var grow := float(_beat / 3 % 2) * 4.0 if hot else 0.0
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := snap(at + Vector2(0, -2) + s * (half + Vector2(grow, grow * 0.5)))
		for w in 2:
			var c := INK if w == 0 else (PAPER if hot else CORD)
			var g := 2.0 if w == 0 else 0.0
			draw_rect(Rect2(p + Vector2(minf(0.0, -s.x * 16.0), -2), Vector2(16, 4)).grow(g), c)
			draw_rect(Rect2(p + Vector2(-2, minf(0.0, -s.y * 10.0)), Vector2(4, 10)).grow(g), c)


func _draw_over() -> void:
	if not _s.playing():
		return
	var eye := _eye()
	var ch := _s.chime
	for i in ch.size():
		var at := ch.foot[i]
		if not RageMarks.seen(at, eye, 130.0):
			continue
		var top := at - Vector2(0, TOP[ch.kind[i]] + 16.0)
		if ch.need[i] > 0:
			if ch.can(i):
				beads(_over, top + Vector2(0, -2), _coming(i), ch.need[i], _beat % 4 < 2)
			else:
				_rest(top, i)
			continue
		match ch.state[i]:
			BellChime.FIRE:
				BellMoves.flame(_over, at + Vector2(0, -4), _beat / 2, 1.0)
				BellMoves.flame(_over, at + Vector2(-34, -8), _beat / 2 + 1, 1.0)
				BellMoves.flame(_over, at + Vector2(34, -8), _beat / 2 + 2, 1.0)
			BellChime.REST:
				_rest(top, i)
		if ch.order[i] > 0 and ch.can(i):
			digit(_over, ch.order[i], top + Vector2(0, -float(_beat / 3 % 2) * 2.0 if i == ch.near else 0.0), 6.0 if i == ch.near else 5.0, PAPER if i == ch.near else Color("ffd873"))
		if ch.push[i] > 0.0:
			_over.draw_rect(Rect2(snap(at + Vector2(-34, 14)), Vector2(68, 10)), INK)
			_over.draw_rect(Rect2(snap(at + Vector2(-32, 16)), Vector2(roundf(32.0 * ch.push[i]) * 2.0, 6)), PAPER)
	if _s.shade_t >= 0.0:
		_draw_shade()


## Com que força a corrente da prévia chega ao Grande Sino `g`.
func _coming(g: int) -> int:
	var ch := _s.chime
	var got := 0
	for k in ch.size():
		if ch.need[k] == 0 and ch.order[k] > got and ch.foot[k].distance_squared_to(ch.foot[g]) <= ch.reach * ch.reach:
			got = ch.order[k]
	return mini(got, ch.need[g])


## Sino que descansa: ampulheta de quatro gomos que se enchem.
func _rest(top: Vector2, i: int) -> void:
	var ch := _s.chime
	if ch.state[i] != BellChime.REST:
		return
	var whole := (ch.great_rest_s if ch.need[i] > 0 else ch.rest_s) * ch.rest_k
	var n := 4 - ceili(clampf(ch.left[i] / whole, 0.0, 1.0) * 4.0)
	_over.draw_rect(Rect2(snap(top - Vector2(18, 6)), Vector2(38, 12)), Color(INK, 0.8))
	for k in 4:
		_over.draw_rect(Rect2(snap(top - Vector2(16, 4)) + Vector2(k * 9, 0), Vector2(7, 8)), Color("b9b4a4") if k < n else Color("4b4852"))


## A sombra: o Ho-Oh voando por cima da torre, de oeste a leste, passa pelo sino no meio do caminho.
func _draw_shade() -> void:
	var at := _s.chime.foot[_s.shade_bell] + Vector2((_s.shade_t - 0.5) * 1700.0, -10.0 - sin(_s.shade_t * PI) * 24.0)
	var f := (_beat / 3) % 4
	_over.draw_texture_rect_region(BIRD, Rect2(snap(at) - Vector2(144, 224), Vector2(288, 448)), Rect2(f * 72, 2 * 112, 72, 112), Color(0.06, 0.03, 0.10, 0.46))
