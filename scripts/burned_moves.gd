class_name BurnedMoves
extends Node2D

## Desenho dos golpes de Raikou, Entei e Suicune na arena da Torre Queimada (assets/arena/burned/moves.png, tools/paint_burned.py).
## Este nó desenha o que está no chão (avisos, rastros, anéis longe da câmera); `_over`, o que sobe dele. Só lê arena_burned.gd: o
## que aparece é exatamente o que fere. Nada clareia a tela: o raio é um desenho, não um clarão.

const ART := preload("res://assets/arena/burned/moves.png")
const CELL := Vector2(64, 128)
const FOOT := Vector2(32, 118)
enum { R_BOLT, R_PILLAR, R_SPIKE, R_GUST, R_ORB, R_CREST, R_FLAME, R_SPARK, R_WARN }
const FRAMES: Array[int] = [3, 4, 3, 4, 2, 4, 3, 3]
const INK := Color(0.03, 0.035, 0.06, 0.85)
const STEPS := 14.0

var _m: Node
var _arena: GymArena
var _over: Node2D
var _clock := 0.0
var _fr := 0


func setup(mech: Node, arena: GymArena) -> void:
	_m = mech
	_arena = arena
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


func _art(on: CanvasItem, row: int, f: int, at: Vector2, tint := Color.WHITE, h := 1.0) -> void:
	at = (at * 0.5).round() * 2.0
	var tall := roundf(FOOT.y * h)
	on.draw_texture_rect_region(ART, Rect2(at - Vector2(FOOT.x, tall) * 2.0, Vector2(CELL.x, tall + CELL.y - FOOT.y) * 2.0),
		Rect2(Vector2(f * CELL.x, row * CELL.y + FOOT.y - tall), Vector2(CELL.x, tall + CELL.y - FOOT.y)), tint)


func _warn(at: Vector2, k: float) -> void:
	var f := 0 if k < 0.4 else (1 if k < 0.8 else 2)
	at = (at * 0.5).round() * 2.0
	draw_texture_rect_region(ART, Rect2(at - Vector2(64, 64), Vector2(128, 128)), Rect2(Vector2(f * 64, (R_WARN + int(_m.get("kind"))) * CELL.y + 60), Vector2(64, 64)))


func _draw() -> void:
	var m := _m
	var kind: int = m.get("kind")
	var trail: PackedVector2Array = m.get("trail")
	var trail_t: PackedFloat32Array = m.get("trail_t")
	for i in trail.size():
		BurnedMarks.trail(self, trail[i], int(m.get("trail_kind")), trail_t[i] / float(m.get("trail_life")), _fr + i)
	var what: int = m.get("what")
	if what == 0:
		return
	var t: float = m.get("t")
	var tele: float = m.get("tele")
	var spot: PackedVector2Array = m.get("spot")
	var spot_t: PackedFloat32Array = m.get("spot_t")
	for i in spot.size():
		if t < spot_t[i]:
			var lead := minf(tele, 0.95)
			if t > spot_t[i] - lead:
				_warn(spot[i], 1.0 - (spot_t[i] - t) / lead)
		elif t < spot_t[i] + 0.6:
			_scar(spot[i], kind)
	match IDS_NAMES[what]:
		"dash":
			_draw_lane(kind)
		"ring":
			for w in int(m.get("ring_n")): # o próximo que ainda não saiu, com as brechas dele
				if float(m.call("ring_r", w)) < 60.0:
					_draw_ring_warn(kind, w, clampf(t / tele, 0.0, 1.0))
					break
		"chain":
			_draw_chain_warn(t, tele)
		"topple":
			_draw_topple(t, tele)
		"bands":
			_draw_bands(t, tele)
		"crest":
			_draw_crest_warn(t, tele)
		"wheel":
			if t < tele:
				_draw_wheel(t / tele)


## Forma de cada golpe, na ordem do enum de arena_burned.gd.
const IDS_NAMES: Array[String] = ["", "dash", "", "", "chain", "ring", "dash", "dash", "", "", "ring", "topple", "bands", "crest", "", "dash", "", "", "wheel"]


func _scar(at: Vector2, kind: int) -> void:
	for k in 7:
		var d := Vector2.from_angle(TAU * k / 7.0 + at.x)
		draw_line(at + d * 8.0, at + d * (22.0 + float((k * 5) % 3) * 8.0), Color("0d0f14"), 4.0)


## Investida: a faixa do corpo, com setas e o símbolo na ponta; as beiras são dentes, presas do que vem.
func _draw_lane(kind: int) -> void:
	var t: float = _m.get("t")
	var when: float = _m.get("dash_t")
	if int(_m.get("dash_left")) <= 0 or t >= when:
		return
	var from: Vector2 = _m.get("dash_from")
	var d: Vector2 = _m.get("dash_dir")
	var n := Vector2(-d.y, d.x)
	var len_: float = _m.get("dash_free")
	var half := float(_m.get("width")) * 0.5
	var col := BurnedBeast.TINT[kind]
	var k := 0.0
	while k < len_ - 10.0:
		for s: float in [-1.0, 1.0]:
			var a := from + d * k + n * half * s
			var tooth := PackedVector2Array([a, a + d * 22.0, a + d * 11.0 - n * s * (7.0 if kind != 1 else 11.0)])
			draw_colored_polygon(PackedVector2Array([a - d * 3.0 + n * s * 3.0, a + d * 25.0 + n * s * 3.0, a + d * 11.0 - n * s * 14.0]), INK)
			draw_colored_polygon(tooth, col)
		k += 30.0
	var q := 0
	k = 44.0
	while k < len_ - 30.0:
		BurnedMarks.chevron(self, from + d * k, d, Color.WHITE if (_fr / 2 + 99 - q) % 4 == 0 else BurnedBeast.TINT[kind].lerp(BurnedBeast.DARK[kind], 0.4), 12.0)
		q += 1
		k += 52.0
	BurnedMarks.icon(self, kind, from + d * len_, 4.0, Color.WHITE if when - t < 0.2 else col)


## Antes do anel: as brechas aparecem como corredores abertos até a beira.
func _draw_ring_warn(kind: int, w: int, k: float) -> void:
	var at: Vector2 = _m.get("at")
	var gaps: int = _m.get("gaps")
	var half: float = _m.get("gap_half")
	var a0: float = (_m.get("ring_gap") as PackedFloat32Array)[w]
	var r := 60.0 + 34.0 * (1.0 - k)
	for i in 28:
		var a := TAU * i / 28.0 + _fr * 0.02
		if not bool(_m.call("in_gap", w, a)):
			var d := Vector2.from_angle(a)
			draw_line(at + d * r, at + d * (r + 18.0), INK, 9.0)
			draw_line(at + d * r, at + d * (r + 18.0), BurnedBeast.TINT[kind], 5.0)
	for g in gaps:
		var a := a0 + TAU * g / float(gaps)
		var d := Vector2.from_angle(a)
		for q in 7:
			var at_r := 110.0 + 76.0 * q
			BurnedMarks.chevron(self, at + d * at_r, d, Color.WHITE if (_fr / 2 + 99 - q) % 4 == 0 else Color("9aa1a8"), 13.0)
		for s: float in [-1.0, 1.0]:
			for q in 9:
				var e := Vector2.from_angle(a + half * s)
				draw_line(at + e * (90.0 + 60.0 * q), at + e * (116.0 + 60.0 * q), BurnedBeast.TINT[kind], 4.0)


func _draw_chain_warn(t: float, tele: float) -> void:
	var links: PackedInt32Array = _m.get("links")
	var live := t >= tele and bool(_m.call("chain_live"))
	if live:
		return
	var half := float(_m.get("width")) * 0.5
	for i in links.size() / 2:
		if not bool(_m.call("_linked", i)):
			continue
		var a: Vector2 = _m.call("top", links[i * 2])
		var b: Vector2 = _m.call("top", links[i * 2 + 1])
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var len_ := a.distance_to(b)
		var k := 26.0
		var q := 0
		while k < len_ - 20.0: # zigue-zague tracejado dentro da faixa
			var s := half * (0.7 if q % 2 == 0 else -0.7)
			draw_line(a + d * k + n * s, a + d * (k + 14.0) - n * s, INK, 8.0)
			draw_line(a + d * k + n * s, a + d * (k + 14.0) - n * s, Color("fff6b8") if (q + _fr / 2) % 5 == 0 else Color("e0a820"), 4.0)
			k += 24.0
			q += 1


func _draw_topple(t: float, tele: float) -> void:
	var picked: PackedInt32Array = _m.get("picked")
	var beams: BurnedBeams = _m.get("beams")
	for i in picked.size():
		if beams.state[picked[i]] > BurnedBeams.FALL:
			continue
		var a := beams.strip[picked[i]]
		var d := beams.dir[picked[i]]
		for q in 4: # fendas acesas na faixa: esta cai sozinha
			_warn(a.get_center() + d * (float(q) - 1.5) * 62.0, clampf(t / (tele + 0.5 * i), 0.0, 1.0))
		for q in 3:
			_art(self, R_FLAME, (_fr / 2 + q) % 3, beams.foot[picked[i]] + Vector2(float(q - 1) * 16.0, 8.0))


## Bandas do cataclismo: a que vai explodir enche de fendas; a seguinte já se anuncia, apagada.
func _draw_bands(t: float, tele: float) -> void:
	var beat: float = _m.get("beat")
	var at: Vector2 = _m.get("at")
	var w := int(floorf((t - tele) / beat)) + 1 if t >= tele else 0
	for step in 2:
		var ww := w + step
		if ww >= int(_m.get("ring_n")):
			continue
		var b: int = _m.call("band_hot", ww)
		var bw: float = _m.call("band_w")
		var k := clampf((t - (tele + beat * float(ww) - (beat if ww > 0 else tele))) / (beat if ww > 0 else tele), 0.0, 1.0)
		for edge in 2:
			var r := bw * float(b + edge) - (8.0 if edge == 1 else -4.0)
			if r < 10.0:
				continue
			var n := int(r * TAU / 34.0)
			for i in n:
				var a := TAU * i / float(n)
				var p := at + Vector2.from_angle(a) * r
				var g := Vector2.from_angle(a + PI * 0.5 + (0.5 if i % 2 else -0.5))
				draw_line(p - g * 11.0, p + g * 11.0, INK, 9.0)
				draw_line(p - g * 11.0, p + g * 11.0, Color("ff7a34") if step == 0 else Color("7a1c10"), 5.0)
		if step == 0:
			_band_spots(at, b, bw, false, k)


## Uma coluna por célula de 92 px da banda; `up`: explodindo.
func _band_spots(at: Vector2, b: int, bw: float, up: bool, k: float) -> void:
	for ring in 3:
		var r := bw * (float(b) + (float(ring) + 0.5) / 3.0)
		var n := maxi(1, int(r * TAU / 96.0))
		for i in n:
			var p := at + Vector2.from_angle(TAU * (float(i) + 0.5 * (ring % 2)) / float(n)) * r
			if p.distance_to(_arena.center) > _arena.radius - 50.0:
				continue
			if up:
				_art(_over, R_PILLAR, clampi(int(k * 4.0) + (i + ring) % 2, 0, 3), p)
			else:
				_warn(p, k)


func _draw_crest_warn(t: float, tele: float) -> void:
	var d: Vector2 = _m.get("crest_dir")
	var side := Vector2(absf(d.y), absf(d.x))
	var gap: PackedFloat32Array = _m.get("crest_gap")
	var half: float = _m.get("gap_half")
	var beat: float = _m.get("beat")
	for w in gap.size():
		if float(_m.call("crest_s", w)) > 60.0 or (w > 0 and t < tele + beat * float(w) - 1.4):
			continue
		var mid := _arena.center + side * gap[w]
		for q in 9: # a passagem: corredor de setas entre duas fileiras de cristais
			var p := mid + d * (float(q) - 4.0) * 120.0
			if p.distance_to(_arena.center) > _arena.radius - 40.0:
				continue
			BurnedMarks.chevron(self, p, -d, Color.WHITE if (_fr / 2 + q) % 4 == 0 else Color("c4c9cd"), 16.0)
			for s: float in [-1.0, 1.0]:
				for e in 2:
					var a := p + side * half * s + d * (float(e) * 60.0 - 40.0)
					draw_line(a - d * 2.0, a + d * 32.0, INK, 10.0)
					draw_line(a, a + d * 30.0, Color("e8ecee"), 5.0)
		var n := 13
		for i in n: # de onde vem a onda
			var x := (float(i) - 6.0) * 104.0
			var y := sqrt(maxf(0.0, pow(_arena.radius - 46.0, 2.0) - x * x))
			if absf(x - gap[w]) > half and y > 60.0:
				for row in 4: # a onda vem por aqui: setas azuis em marcha, em todo o resto do chão
					var yy := y * (1.0 - float(row) * 0.5) - float(_fr % 12) * 5.0
					BurnedMarks.chevron(self, _arena.center + side * x - d * yy, d, BurnedBeast.TINT[2], 15.0)


func _draw_wheel(k: float) -> void:
	var at: Vector2 = _m.get("at")
	var n: int = _m.get("spokes")
	var a0: float = _m.get("wheel_a")
	for s in n:
		var d := Vector2.from_angle(a0 + TAU * s / float(n))
		for q in 6:
			var p := at + d * (92.0 + 62.0 * q)
			if p.distance_to(_arena.center) < _arena.radius - 40.0:
				BurnedMarks.icon(self, 2, p, 5.0, Color.WHITE if (_fr / 2 + 99 - q) % 5 == 0 else BurnedBeast.TINT[2])
	for q in 10: # para que lado gira
		var a := a0 + float(_m.get("spin")) * (0.2 + 0.12 * q)
		if q % 3 == 1:
			BurnedMarks.chevron(self, at + Vector2.from_angle(a) * 200.0, Vector2.from_angle(a + PI * 0.5 * float(_m.get("spin"))), Color.WHITE, 14.0)


func _draw_over() -> void:
	var m := _m
	var what: int = m.get("what")
	if what == 0:
		return
	var kind: int = m.get("kind")
	var t: float = m.get("t")
	var tele: float = m.get("tele")
	var spot: PackedVector2Array = m.get("spot")
	var spot_t: PackedFloat32Array = m.get("spot_t")
	for i in spot.size():
		var u := (t - spot_t[i]) / 0.38
		if u >= 0.0 and u < 1.0:
			_art(_over, kind, mini(FRAMES[kind] - 1, int(u * FRAMES[kind])), spot[i] + Vector2(0, 8))
	var shot: PackedVector2Array = m.get("shot")
	var shot_t: PackedFloat32Array = m.get("shot_t")
	var left: PackedFloat32Array = m.get("shot_left")
	var sk: PackedByteArray = m.get("shot_kind")
	for i in shot.size():
		if left[i] < 0.6 and _fr % 2 == 0:
			continue
		var row := R_ORB if sk[i] == 0 else R_GUST
		_art(_over, row, (_fr / 2 + i) % FRAMES[row], shot[i] + Vector2(0, 26 if row == R_ORB else 16), Color.WHITE if t >= shot_t[i] else Color(1, 1, 1, 0.55))
	match IDS_NAMES[what]:
		"ring":
			for w in int(m.get("ring_n")):
				var r: float = m.call("ring_r", w)
				if t < tele or r < 30.0 or r > _arena.radius * 2.0:
					continue
				var n := int(r * TAU / 34.0)
				for i in n:
					var a := TAU * (float(i) + 0.5) / float(n)
					var p: Vector2 = (m.get("at") as Vector2) + Vector2.from_angle(a) * r
					if p.distance_to(_arena.center) < _arena.radius - 26.0 and not bool(m.call("in_gap", w, a)) and not bool(m.call("_sheltered", p)):
						_art(_over, R_SPARK if kind == 0 else R_FLAME, (_fr / 2 + i) % 3, p + Vector2(0, 14))
		"chain":
			if t >= tele and bool(m.call("chain_live")):
				_draw_chain()
		"bands":
			var w := int(floorf((t - tele) / float(m.get("beat")))) if t >= tele else -1
			if w >= 0 and w < int(m.get("ring_n")):
				var u := (t - tele - float(m.get("beat")) * w) / 0.42
				if u < 1.0:
					_band_spots(m.get("at"), int(m.call("band_hot", w)), float(m.call("band_w")), true, u)
		"crest":
			_draw_crest(t, tele)
		"wheel":
			if t >= tele:
				_draw_spokes()


## Corrente: três fios quebrados que trocam de forma, do tamanho da faixa que fere.
func _draw_chain() -> void:
	var links: PackedInt32Array = _m.get("links")
	var half := float(_m.get("width")) * 0.5
	for i in links.size() / 2:
		if not bool(_m.call("_linked", i)):
			continue
		var a: Vector2 = _m.call("top", links[i * 2])
		var b: Vector2 = _m.call("top", links[i * 2 + 1])
		var d := (b - a).normalized()
		var n := Vector2(-d.y, d.x)
		var steps := maxi(3, int(a.distance_to(b) / 26.0))
		for wire in 2:
			var pts := PackedVector2Array()
			for q in steps + 1:
				var off := 0.0 if q == 0 or q == steps else (PmdHash.unit(q + wire * 40, _fr / 2 + i * 7, 611) - 0.5) * 2.0 * half
				pts.append(((a + d * a.distance_to(b) * q / float(steps) + n * off + Vector2(0, -10)) * 0.5).round() * 2.0)
			_over.draw_polyline(pts, INK, 11.0)
			_over.draw_polyline(pts, Color("e0a820"), 7.0)
			_over.draw_polyline(pts, Color("fff6b8"), 3.0)


func _draw_crest(t: float, tele: float) -> void:
	var d: Vector2 = _m.get("crest_dir")
	var side := Vector2(absf(d.y), absf(d.x))
	var gap: PackedFloat32Array = _m.get("crest_gap")
	var half: float = _m.get("gap_half")
	for w in gap.size():
		var s: float = _m.call("crest_s", w)
		if t < tele + float(_m.get("beat")) * w or s > _arena.radius:
			continue
		var reach := sqrt(maxf(0.0, pow(_arena.radius - 30.0, 2.0) - s * s))
		var step := 64.0 if side.x > 0.5 else 44.0
		var x := -reach
		while x < reach:
			var x1 := minf(x + step, reach)
			var c := (x + x1) * 0.5
			if absf(c - gap[w]) > half:
				var p := _arena.center + d * s + side * c
				if side.x > 0.5: # onda que corre para cima ou para baixo: parede vista de frente
					_over.draw_texture_rect_region(ART, Rect2((p + Vector2(-(x1 - x) * 0.5, -78)).round(), Vector2(x1 - x, 104)), Rect2(Vector2(((_fr / 2) % 4) * 64, R_CREST * CELL.y + 68), Vector2((x1 - x) * 0.5, 52)))
				else: # onda que corre de lado: gomos em escada
					_over.draw_texture_rect_region(ART, Rect2((p + Vector2(-32, -62)).round(), Vector2(64, 88)), Rect2(Vector2(((_fr / 2 + int(c / 44.0)) % 4) * 64 + 8, R_CREST * CELL.y + 68), Vector2(32, 44)))
			x += step


func _draw_spokes() -> void:
	var at: Vector2 = _m.get("at")
	var n: int = _m.get("spokes")
	var a0: float = _m.get("wheel_a")
	for s in n:
		var d := Vector2.from_angle(a0 + TAU * s / float(n))
		for q in 9:
			var p := at + d * (84.0 + 42.0 * q)
			if p.distance_to(_arena.center) < _arena.radius - 34.0:
				_art(_over, R_SPIKE, 1 if (q + _fr / 3) % 3 else 2, p + Vector2(0, 12), Color.WHITE, 0.62)
