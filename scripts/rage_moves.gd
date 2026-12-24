class_name RageMoves
extends Node2D

## Desenho dos golpes do Gyarados vermelho (assets/arena/rage/moves.png, tools/paint_rage_arena.py). Este nó desenha o que está no
## chão ou na água (avisos, redemoinhos, sombra); `_over`, o que sobe. Só lê arena_rage.gd: o que aparece é o que fere. Cada aviso tem
## forma própria (dentes, setas, cristas, vulto), com beira escura, para ler sob a chuva e com a horda em cima. Nada clareia a tela.

const ART := preload("res://assets/arena/rage/moves.png")
const C := 64.0
enum { R_JET, R_HYPER, R_JAW, R_WAVE, R_DRAGON, R_DRAGON2, R_WHIRL }
const COIL := 4 ## coluna dos gomos do dragão na linha da onda
const INK := Color(0.03, 0.04, 0.06, 0.88)
const PAPER := Color("fbf7e4")
const BLOOD := Color("e2574c")
const FOAM := Color("ccf0ec")
const VIOLET := Color("b8a4ff")
const STEPS := 14.0

var _m: Node
var _arena: GymArena
var _over: Node2D
var _clock := 0.0
var _fr := 0
var _warm := 3 ## quadros em que cada desenho sai uma vez, quase invisível, para a placa preparar tudo antes da luta


func setup(mech: Node, arena: GymArena) -> void:
	_m = mech
	_arena = arena
	name = "RageMoves"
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
	_fr = int(_clock * STEPS)
	queue_redraw()
	_over.queue_redraw()


static func snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


func _cell(on: CanvasItem, row: int, col: int, at: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(ART, Rect2(snap(at) - Vector2(C, C), Vector2(C, C) * 2.0), Rect2(col * C, row * C, C, C), tint)


## Beira do aviso: traço escuro por baixo e claro por cima, em pedaços.
func _edge(a: Vector2, b: Vector2, col: Color, w := 4.0) -> void:
	draw_line(a, b, INK, w + 4.0)
	draw_line(a, b, col, w)


func _draw() -> void:
	if _warm > 0:
		_warm -= 1
		draw_texture_rect_region(ART, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, C, C), Color(1, 1, 1, 0.02))
		draw_colored_polygon(PackedVector2Array([_arena.center, _arena.center + Vector2(2, 0), _arena.center + Vector2(0, 2)]), Color(0, 0, 0, 0.02))
	var what: int = _m.get("what")
	if what == 0:
		return
	var t: float = _m.get("t")
	var tele: float = _m.get("tele")
	match what:
		1:
			var jt: float = _m.get("jet_t")
			if t < jt and int(_m.get("jet_n")) > 0:
				_draw_line_warn(float(_m.get("width")), 1.0 - clampf((jt - t) / 0.95, 0.0, 1.0), FOAM, jt - t < 0.42)
		2:
			_draw_teeth(t)
		3:
			_draw_wave_warn(t, tele)
		4:
			_draw_whirls(t, tele)
		5:
			_draw_dragon_warn(t, tele)
		6:
			_draw_leap(t, tele)
		7:
			if t < tele:
				_draw_line_warn(float(_m.get("width")), t / tele, BLOOD, true)
				_draw_sweep(t / tele)


## Jato e raio: as duas beiras de verdade, com setas marchando; travado, as beiras viram cheias.
func _draw_line_warn(width: float, k: float, col: Color, locked: bool) -> void:
	var from: Vector2 = _m.get("jet_from")
	var d := Vector2.from_angle(float(_m.get("jet_a")))
	var n := Vector2(-d.y, d.x) * width * 0.5
	var len_: float = _m.get("jet_len")
	var o := from + Vector2(0, 20) # no chão, debaixo da boca
	var q := 34.0
	while q < len_ - 8.0:
		var e := minf(q + (26.0 if locked else 14.0), len_)
		_edge(o + d * q + n, o + d * e + n, col)
		_edge(o + d * q - n, o + d * e - n, col)
		q += 28.0
	q = 60.0
	var i := 0
	while q < len_ - 20.0:
		var lit := (_fr / 2 + 99 - i) % 4 == 0
		if lit or k > float(i % 5) / 5.0:
			BurnedMarks.chevron(self, o + d * q, d, PAPER if lit else col, 11.0)
		i += 1
		q += 54.0
	_edge(o + d * len_ - n * 1.3, o + d * len_ + n * 1.3, PAPER)


## Hiper Raio: para que lado ele gira, em setas num arco.
func _draw_sweep(k: float) -> void:
	var from: Vector2 = _m.get("jet_from")
	var a: float = _m.get("jet_a")
	var s: float = _m.get("spin")
	for i in 7:
		var b := a + s * (0.14 + 0.24 * float(i))
		if k > float(i) / 8.0:
			var p := from + Vector2(0, 20) + Vector2.from_angle(b) * 210.0
			BurnedMarks.chevron(self, p, Vector2.from_angle(b + s * PI * 0.5), PAPER if (_fr / 2 + 70 - i) % 4 == 0 else BLOOD, 13.0)


## Mandíbulas: roda de dentes virados para dentro que se fecha.
func _draw_teeth(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var r: float = _m.get("width")
	for i in spot.size():
		var left := when[i] - t
		if left < 0.0 or left > 1.0:
			continue
		var c := snap(spot[i])
		var k := 1.0 - left
		draw_circle(c, r, Color(0.20, 0.03, 0.06, 0.38))
		draw_arc(c, r, 0.0, TAU, 24, INK, 8.0)
		draw_arc(c, r, 0.0, TAU, 24, BLOOD, 4.0)
		for q in 12:
			var d := Vector2.from_angle(TAU * float(q) / 12.0)
			var n := Vector2(-d.y, d.x)
			var tip := r - 12.0 - 26.0 * k
			draw_colored_polygon(PackedVector2Array([c + d * (r - 2.0) + n * 11.0, c + d * (r - 2.0) - n * 11.0, c + d * (tip - 4.0)]), INK)
			draw_colored_polygon(PackedVector2Array([c + d * (r - 4.0) + n * 7.0, c + d * (r - 4.0) - n * 7.0, c + d * tip]), PAPER)


## Cauda: cada onda mostra o corredor dela com meias-luas que saem; o vão fica limpo.
func _draw_wave_warn(t: float, tele: float) -> void:
	var o: PackedVector2Array = _m.get("wave_o")
	var a: PackedFloat32Array = _m.get("wave_a")
	var w: PackedFloat32Array = _m.get("wave_t")
	for i in o.size():
		var left := w[i] - t
		if left <= 0.0 or left > tele:
			continue
		var k := 1.0 - left / tele
		for q in 6:
			var r := 90.0 + 74.0 * float(q)
			if k < float(q) / 7.0:
				break
			var half := minf(0.5, float(_m.get("width")) / r + 0.10)
			var lit := (_fr / 2 + 60 - q) % 4 == 0
			draw_arc(o[i], r, a[i] - half, a[i] + half, 10, INK, 9.0)
			draw_arc(o[i], r, a[i] - half, a[i] + half, 10, PAPER if lit else Color("5fa9b0"), 4.0)
			for s: float in [-1.0, 0.0, 1.0]: # dentes de crista
				var d := Vector2.from_angle(a[i] + half * 0.66 * s)
				var c := o[i] + d * r
				var n := Vector2(-d.y, d.x)
				draw_colored_polygon(PackedVector2Array([c + n * 8.0, c - n * 8.0, c + d * 15.0]), INK)
				draw_colored_polygon(PackedVector2Array([c + n * 4.0, c - n * 4.0, c + d * 10.0]), PAPER if lit else FOAM)


func _draw_whirls(t: float, tele: float) -> void:
	var at: PackedVector2Array = _m.get("whirl")
	var left: PackedFloat32Array = _m.get("whirl_left")
	var s: float = _m.get("spin")
	for i in at.size():
		var c := snap(at[i])
		var f := posmod(_fr / 2 * int(s), 4)
		var src := Rect2(f * 128, R_WHIRL * C, 128, 96)
		if t < tele: # nasce em três tamanhos inteiros de alfa, com o rumo marcado
			draw_texture_rect_region(ART, Rect2(c - Vector2(128, 96), Vector2(256, 192)), src, Color(1, 1, 1, 0.35 if t < tele * 0.6 else 0.6))
			var off := (at[i] - _arena.center).angle()
			for q in 3:
				var b := off + s * (0.30 + 0.13 * float(q))
				BurnedMarks.chevron(self, _arena.center + Vector2.from_angle(b) * 395.0, Vector2.from_angle(b + s * PI * 0.5), PAPER if (_fr / 2 + 30 - q) % 3 == 0 else FOAM, 12.0)
		else:
			draw_texture_rect_region(ART, Rect2(c - Vector2(128, 96), Vector2(256, 192)), src, Color(1, 1, 1, 1.0 if left[i] > 0.6 else 0.5))


func _draw_dragon_warn(t: float, tele: float) -> void:
	if t >= tele:
		return
	var at: PackedVector2Array = _m.get("head")
	var a: PackedFloat32Array = _m.get("head_a")
	for i in at.size():
		var d := Vector2.from_angle(a[i])
		var n := Vector2(-d.y, d.x)
		var prev := at[i]
		for q in 11: # o caminho ondulado que a cabeça começa a fazer
			var p := at[i] + d * (20.0 + 17.0 * float(q)) + n * sin(float(q) * 0.8 + float(i) * 2.0) * 13.0
			if q % 3 != 2:
				_edge(prev, p, PAPER if (_fr / 2 + 44 - q) % 5 == 0 else VIOLET, 6.0)
			prev = p


## Salto: o vulto do corpo na água ou na areia; parado, a mandíbula de dentes mostra onde ele cai.
func _draw_leap(t: float, tele: float) -> void:
	var at: Vector2 = _m.get("shade")
	if t < tele:
		var r := 36.0 + 60.0 * t / tele
		for q in 10:
			var d := Vector2.from_angle(TAU * float(q) / 10.0 + _clock)
			_edge(at + d * r, at + d * (r + 16.0), FOAM)
		return
	if not bool(_m.get("under")):
		return
	var left := float(_m.get("land_t")) - t
	for k in range(8, -1, -1): # serpente vista de cima, enrolada
		var b := _clock * 2.6 - float(k) * 0.42
		var p := snap(at + Vector2(cos(b) * 46.0, sin(b) * 30.0))
		RageMarks.shade(self, p, 2 if k == 0 else (3 if k > 6 else (1 if k % 3 == 1 else 0)), 0.95)
	var r2: float = _m.get("width")
	var locked := left < float(_m.get("lock_s"))
	draw_arc(at, r2, 0.0, TAU, 36, INK, 9.0)
	for q in 16:
		var a0 := TAU * float(q) / 16.0 + (0.0 if locked else _clock * 0.8)
		draw_arc(at, r2, a0, a0 + (0.36 if locked else 0.2), 5, PAPER if locked else BLOOD, 5.0)
	for q in 4: # setas que apertam para o meio
		var d := Vector2.from_angle(TAU * float(q) / 4.0 + PI * 0.25)
		BurnedMarks.chevron(self, at + d * (r2 + 26.0 - 20.0 * fposmod(_clock * 2.0, 1.0)), -d, PAPER if locked else BLOOD, 14.0)


# ---------------------------------------------------------------- o que sobe

func _draw_over() -> void:
	var what: int = _m.get("what")
	if _warm > 0:
		_over.draw_texture_rect_region(ART, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, C, C), Color(1, 1, 1, 0.02))
	var t: float = _m.get("t")
	match what:
		1:
			if bool(_m.call("jet_live")):
				_draw_jet(R_JET, 18.0)
		2:
			_draw_jaws(t)
		3:
			_draw_waves(t)
		5:
			_draw_dragons(t)
		7:
			if t >= float(_m.get("tele")):
				_draw_jet(R_HYPER, 22.0)
	if float(_m.get("beached")) > 0.0:
		_draw_beached()


## O jato é uma corrente de bolhas em rotação, da boca até onde ele bate; no fim, a coroa da batida.
func _draw_jet(row: int, step: float) -> void:
	var from: Vector2 = _m.get("jet_from")
	var d := Vector2.from_angle(float(_m.get("jet_a")))
	var len_: float = _m.get("jet_len")
	var n := int((len_ - 34.0) / step)
	var run := fposmod(_clock * 620.0, step)
	var mouth := from + Vector2(d.x * 78.0, d.y * 30.0 - 118.0) # sai da boca e desce até a linha do chão
	for i in range(n, -1, -1):
		var q := 34.0 + run + float(i) * step
		var p := from + d * q
		if q < 150.0:
			p = mouth.lerp(from + d * 150.0, (q - 34.0) / 116.0)
		_cell(_over, row, posmod(i - _fr, 4), p)
	_cell(_over, row, 4 + _fr % 3, from + d * len_)
	_cell(_over, row, 4 + (_fr + 1) % 2, mouth)


func _draw_jaws(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	for i in spot.size():
		var since := t - when[i]
		if since < -0.22 or since > 0.34:
			continue
		# Abertas, descem e sobem em três passos; fecham no instante do dano.
		var open := roundf(clampf(-since / 0.22, 0.0, 1.0) * 3.0) / 3.0 * 34.0
		if since > 0.2:
			open = 8.0
		var tint := Color(1, 1, 1, 1.0 if since < 0.24 else 0.55)
		_cell(_over, R_JAW, 1, spot[i] + Vector2(0, 14.0 + open * 0.5), tint)
		_cell(_over, R_JAW, 0, spot[i] + Vector2(0, -14.0 - open), tint)


func _draw_waves(t: float) -> void:
	var o: PackedVector2Array = _m.get("wave_o")
	var a: PackedFloat32Array = _m.get("wave_a")
	var w: PackedFloat32Array = _m.get("wave_t")
	var far: float = _m.get("reach")
	for i in o.size():
		if t < w[i]:
			continue
		var r: float = _m.call("wave_r", i)
		if r > far:
			continue
		var half: float = _m.call("wave_half", i)
		var span := maxf(0.0, half * r - 34.0)
		var n := maxi(1, int(ceilf(span * 2.0 / 32.0)))
		var side := 1.0 if cos(a[i]) >= 0.0 else -1.0 # de trás (norte) para a frente
		for q in n + 1:
			var b := a[i] + side * (span / r) * (2.0 * float(q) / float(n) - 1.0)
			_cell(_over, R_WAVE, (_fr / 2 + q) % 4, o[i] + Vector2.from_angle(b) * r - Vector2(0, 40), Color(1, 1, 1, 1.0 if r < far - 60.0 else 0.6))


func _draw_dragons(t: float) -> void:
	if t < float(_m.get("tele")):
		return
	var head: PackedVector2Array = _m.get("head")
	var a: PackedFloat32Array = _m.get("head_a")
	var trail: PackedVector2Array = _m.get("trail")
	var segs := trail.size() / maxi(1, head.size())
	for i in head.size():
		for s in range(segs - 1, -1, -1):
			_cell(_over, R_WAVE, COIL + (3 if s >= segs - 1 else (_fr / 2 + s) % 3), trail[i * segs + s] - Vector2(0, 8))
		var k := posmod(roundi(a[i] / (TAU / 16.0)), 16)
		_cell(_over, R_DRAGON + k / 8, k % 8, head[i] - Vector2(0, 8))


## Encalhado: respingos de quem se debate e a seta de "agora".
func _draw_beached() -> void:
	var at: Vector2 = snap(_m.get("body_at") as Vector2)
	for q in 8:
		var a := TAU * float(q) / 8.0
		var k := fposmod(_clock * 1.6 + float(q) * 0.37, 1.0)
		var p := snap(at + Vector2(cos(a) * (50.0 + 40.0 * k), sin(a) * 26.0 - 46.0 * sin(k * PI)))
		_over.draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), INK)
		_over.draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), Color("988768") if q % 2 else FOAM)
