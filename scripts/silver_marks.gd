class_name SilverMarks
extends Node2D

## Avisos da subida do Monte Prateado (dois nós para tudo): no chão, a sombra do que cai e as faixas da avalanche; por cima da horda,
## o que está caindo, a frente da avalanche e as ofertas do acampamento. Só lê o estado do SilverClimb. Aviso tem sempre forma e
## movimento: a neve do pinheiro é um disco com cantos que fecham, a estalactite é um losango que se aperta, a avalanche são gomos em
## seta descendo entre duas beiras.

const INK := SilverTracks.INK
const HOT := Color("ff5a4a")
const PALE := Color("fff2d8")
const GOLD := SilverTracks.GOLD
const STEPS := 15.0

var _w: SilverClimb
var _over: Node2D
var _font: Font
var _clock := 0.0
var _beat := -1


func setup(climb: SilverClimb) -> void:
	_w = climb
	name = "SilverMarks"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = -2
	_font = ThemeDB.fallback_font
	_over = Node2D.new()
	_over.name = "Over"
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.z_as_relative = false
	_over.z_index = 3
	_over.draw.connect(_draw_over)
	add_child(_over)
	var tracks := SilverTracks.new()
	add_child(tracks)
	tracks.setup(climb.field)


func _process(delta: float) -> void:
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat == _beat and _w.lane_y == INF and _w.drop_at.is_empty():
		return
	_beat = beat
	queue_redraw()
	_over.queue_redraw()


static func cast_shadow(on: CanvasItem, at: Vector2, r: Vector2, a: float) -> void:
	var y := -r.y
	while y < r.y:
		var w := r.x * sqrt(maxf(0.0, 1.0 - pow((y + 1.0) / r.y, 2.0)))
		w = roundf(w * 0.5) * 2.0
		on.draw_rect(Rect2(roundf(at.x * 0.5) * 2.0 - w, roundf((at.y + y) * 0.5) * 2.0, w * 2.0, 2), Color(0.09, 0.07, 0.22, a))
		y += 2.0


func _draw() -> void:
	for i in _w.drop_at.size():
		var at := _w.drop_at[i]
		var r := _w.drop_r[i]
		var k := 1.0 - clampf(_w.drop_t[i] / _w.drop_len[i], 0.0, 1.0)
		var mine := _w.drop_harm[i] == 1
		cast_shadow(self, at, Vector2(r, r * 0.78) * (0.45 + 0.55 * k), 0.30 + 0.30 * k)
		if not mine:
			continue
		if _w.drop_kind[i] == SilverClimb.SNOW:
			_ring(at, r, k)
		else:
			_diamond(at, r, k)
	if _w.lane_warn > 0.0:
		for x in _w.lane_x:
			_draw_lane(x, 1.0 - _w.lane_warn / float(_w._c["avalanche"]["warn"]))


## Beira do disco em tracinhos e quatro cantos que fecham.
func _ring(at: Vector2, r: float, k: float) -> void:
	var n := maxi(10, int(r / 4.0))
	for i in n:
		var a := at + Vector2.from_angle(TAU * float(i) / n) * Vector2(r, r * 0.78)
		var b := at + Vector2.from_angle(TAU * (float(i) + 0.62) / n) * Vector2(r, r * 0.78)
		AzaleaMarks.strand(self, a, b, INK, 8)
		AzaleaMarks.strand(self, a, b, HOT if (i + _beat / 2) % 2 == 0 else PALE, 4)
	for q in 4:
		var v := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(q))
		AzaleaMarks.chevron(self, at + v * (r * 0.95 - r * 0.55 * k), -v, PALE if _beat % 4 < 2 else HOT, 4.0)


## Losango que se aperta sobre o ponto da queda.
func _diamond(at: Vector2, r: float, k: float) -> void:
	for pass_ in 2:
		var s := r * 1.15 if pass_ == 0 else r * (1.5 - 1.1 * k)
		for q in 4:
			var a := at + Vector2.from_angle(PI * 0.5 * float(q)) * Vector2(s, s * 0.8)
			var b := at + Vector2.from_angle(PI * 0.5 * float(q + 1)) * Vector2(s, s * 0.8)
			AzaleaMarks.strand(self, a, b, INK, 8)
			AzaleaMarks.strand(self, a, b, HOT if pass_ == 0 else PALE, 4)


func _draw_lane(x: float, k: float) -> void:
	var half := _w.lane_w * 0.5
	var y := _w.lane_y0
	while y < _w.lane_y1:
		var lit := int(y / 32.0 - _clock * 11.0) % 4 == 0
		if absf(y - _w.lane_y0) / (_w.lane_y1 - _w.lane_y0) < k * 1.5:
			for s: float in [-1.0, 1.0]:
				var a := Vector2(x + half * s, y)
				AzaleaMarks.strand(self, a, a + Vector2(0, 18), INK, 10)
				AzaleaMarks.strand(self, a, a + Vector2(0, 18), PALE if lit else HOT, 6)
			if int(y / 32.0) % 3 == 0:
				for s: float in [-0.5, 0.5]:
					AzaleaMarks.chevron(self, Vector2(x + half * s, y + float(_beat % 6) * 4.0), Vector2.DOWN, PALE if lit else HOT, 5.0)
		y += 32.0


func _draw_over() -> void:
	for i in _w.drop_at.size():
		if _w.drop_t[i] < 0.34:
			var at := _w.drop_at[i] - Vector2(0, 26.0 + _w.drop_t[i] * 900.0)
			var kind := int(_w.drop_kind[i])
			SilverTracks.sprite(_over, 3 + kind, 0, at, Color.WHITE, clampf(_w.drop_r[i] / 26.0, 1.6, 3.2) if kind == SilverClimb.SNOW else 2.0)
	if _w.lane_y != INF:
		_draw_avalanche()
	if _w.camp == SilverClimb.INSIDE:
		_draw_offers()


## A frente da avalanche: três fileiras de blocos que rolam, com a poeira atrás. Onde há rocha à mostra ela não passa.
func _draw_avalanche() -> void:
	for x in _w.lane_x:
		for row in 5:
			var n := 7
			for k in n:
				var seed_ := PmdHash.unit(k, row, 77)
				var at := Vector2(x + (float(k) - 3.0 + 0.4 * (seed_ - 0.5)) * _w.lane_w / 7.4, _w.lane_y - float(row) * 34.0 + 12.0 * seed_)
				if _w.sheltered(at):
					continue
				var roll := absf(sin(_clock * 14.0 + seed_ * 9.0)) * 13.0
				if row < 3:
					cast_shadow(_over, at + Vector2(0, 8), Vector2(22, 9), 0.35)
				SilverTracks.sprite(_over, (k + _beat / 2) % 2 if row < 3 else 2, 0, at - Vector2(0, roll), Color(1, 1, 1, 1.0 - 0.16 * float(row)), 2.6 - 0.25 * float(row))


## As três ofertas: um pano no chão com a coisa desenhada, e o nome e o que faz por cima.
func _draw_offers() -> void:
	for k in _w.offer_at.size():
		var c := (_w.offer_at[k] * 0.5).round() * 2.0
		var on := k == _w.pick
		var o := _w.offers[k]
		cast_shadow(_over, c + Vector2(4, 14), Vector2(50, 25), 0.35)
		for y in 11: # pano tecido, em losango
			var w := 44.0 - absf(float(y) - 5.0) * 4.0
			_over.draw_rect(Rect2(c.x - w - 2.0, c.y - 14.0 + y * 4.0, w * 2.0 + 4.0, 4), INK)
			_over.draw_rect(Rect2(c.x - w, c.y - 14.0 + y * 4.0, w * 2.0, 4), Color("8c3040") if y % 4 < 2 else Color("c8a05c"))
		var up := 12.0 + (4.0 if on and _beat % 6 < 3 else 0.0)
		SilverTracks.sprite(_over, int(o["icon"]), 5, c - Vector2(0, up), Color.WHITE, 1.5 if not on else 2.0)
		_text(str(o["name"]), c + Vector2(0, -76), 13, GOLD if on else Color.WHITE)
		_text(str(o["text"]).get_slice(", ", 0), c + Vector2(0, -60), 12, Color("dfe8f6"))
		if str(o["text"]).contains(", "):
			_text(str(o["text"]).get_slice(", ", 1), c + Vector2(0, -46), 12, Color("ffb0a0"))
		if on: # enchendo
			var u := clampf(_w.pick_t / float(_w._c["camp"]["pick_s"]), 0.0, 1.0)
			_over.draw_rect(Rect2(c + Vector2(-42, 36), Vector2(84, 12)), INK)
			for q in 8:
				if u * 8.0 > float(q):
					_over.draw_rect(Rect2(c + Vector2(-38 + q * 10, 39), Vector2(7, 6)), GOLD)


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_over.draw_string_outline(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("1a1428"))
	_over.draw_string(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
