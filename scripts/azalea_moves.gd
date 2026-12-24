class_name AzaleaMoves
extends Node2D

## Desenho dos golpes da equipe do Bugsy (plano docs/plans/2026-12-24-johto.md, J4), a partir do estado de arena_azalea.gd e das
## folhas de assets/arena/azalea (tools/paint_azalea.py). Dois nós: o chão (avisos: a pegada do que vai cair, a pista em gomos)
## e o ar (o punho, a estrela, a tora, o ferrão, a pata, a lâmina). Aviso tem sempre forma e movimento, além da cor.

const M := preload("res://scripts/arena_azalea.gd")
const MOVES := preload("res://assets/arena/azalea/moves.png")
const JAW := preload("res://assets/arena/azalea/jaw.png")
const SLASH := preload("res://assets/arena/azalea/slash.png")
const ORB := preload("res://assets/arena/azalea/orb.png")
const CELL := 48.0
const STEPS := 15.0
const INK := Color(0.09, 0.03, 0.08, 0.85)
const HOT := Color("ff5a4a")
const PALE := Color("ffe2c4")
const SILK := Color("e6eef2")

var _m: Node
var _arena: GymArena
var _over: Node2D
var _clock := 0.0
var _beat := 0


func setup(mech: Node, a: GymArena) -> void:
	_m = mech
	_arena = a
	name = "AzaleaMoves"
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


func _process(delta: float) -> void:
	_clock += delta
	_beat = int(_clock * STEPS)
	queue_redraw()
	_over.queue_redraw()


static func _snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


## Quadro `col`, `row` de moves.png com o meio em `p`.
func _cell(on: CanvasItem, col: int, row: int, p: Vector2, tint := Color.WHITE, k := 2.0) -> void:
	var s := CELL * k
	on.draw_texture_rect_region(MOVES, Rect2(_snap(p) - Vector2(s, s) * 0.5, Vector2(s, s)), Rect2(col * CELL, row * CELL, CELL, CELL), tint)


static func _turn(d: Vector2) -> int:
	return posmod(roundi(d.angle() / (PI / 4.0)), 8)


## Beira do que vai ferir: dentes que apontam para dentro e correm.
func _teeth(c: Vector2, r: Vector2, k: float) -> void:
	var n := maxi(8, int((r.x + r.y) / 12.0))
	for i in n:
		var a := Vector2.from_angle(TAU * (float(i) + 0.5 * float(_beat / 3 % 2)) / float(n))
		var q := c + a * r
		var next := c + Vector2.from_angle(a.angle() + TAU / float(n)) * r # a borda, por baixo dos dentes
		AzaleaMarks.strand(self, q, next, INK, 8)
		AzaleaMarks.strand(self, q.lerp(next, 0.3), q.lerp(next, 0.85), HOT if i % 2 == 0 else PALE, 4)
		AzaleaMarks.strand(self, q, q - a * (8.0 + 8.0 * k), INK, 8)
		AzaleaMarks.strand(self, q, q - a * (8.0 + 8.0 * k), PALE if i % 2 == 0 else HOT, 4)


## Pista: duas bordas tracejadas e gomos em seta que correm no rumo do golpe.
func _lane(from: Vector2, d: Vector2, run: float, half: float, now: bool) -> void:
	var n := Vector2(-d.y, d.x)
	var k := 0.0
	while k < run - 12.0:
		var lit := int(k / 24.0 - _clock * 12.0) % 3 == 0
		for s: float in [-1.0, 1.0]:
			AzaleaMarks.strand(self, from + d * k + n * half * s, from + d * (k + 12.0) + n * half * s, INK, 8)
			AzaleaMarks.strand(self, from + d * k + n * half * s, from + d * (k + 12.0) + n * half * s, PALE if lit else HOT, 4)
		k += 24.0
	k = 40.0
	while k < run:
		AzaleaMarks.chevron(self, from + d * k, d, PALE if now or int(k / 44.0 - _clock * 10.0) % 4 == 0 else HOT, 4.0)
		k += 44.0


func _draw() -> void:
	var what := int(_m.get("what"))
	if what == M.NONE:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	var go := clampf(t / tele, 0.0, 1.0)
	_draw_spots(t)
	_draw_lanes(t)
	match what:
		M.SWOOP, M.CHARGE, M.PUNCH:
			if int(_m.get("dash_left")) > 0:
				_lane(_m.get("dash_from"), _m.get("dash_dir"), float(_m.get("dash_free")) + 14.0, float(_m.get("width")) * 0.5, t >= float(_m.get("dash_t")))
		M.JAW:
			if t < tele:
				_teeth(at, M.JAW_HALF, go)
				for s: float in [-1.0, 1.0]: # riscos por onde os chifres vêm
					for k in 3:
						AzaleaMarks.chevron(self, at + Vector2(s * (150.0 - 22.0 * k - 8.0 * float(_beat % 3)), 0), Vector2(-s, 0), PALE if k == _beat % 3 else HOT, 4.0)
		M.ORB:
			var lit := t >= tele
			draw_texture_rect_region(ORB, Rect2(_snap(at) - Vector2(224, 224), Vector2(448, 448)), Rect2(224 if lit else 0, 0, 224, 224), Color.WHITE if lit or _beat % 4 < 2 + int(go * 2.0) else Color(1, 1, 1, 0.65))
		M.CROSS:
			var k: int = _m.call("cross_at")
			var u := t - tele - float(_m.get("beat")) * k
			if k < int(_m.get("dash_left")) and (t < tele or u > 0.35): # o próximo X: tracejado nas duas diagonais
				for s: float in [-1.0, 1.0]:
					var d := Vector2(1, s).normalized()
					_lane(at - d * 268.0, d, 536.0, 13.0, false)
		M.CUT:
			if t < tele:
				var w := int(_m.get("_cut_web"))
				if w >= 0:
					var sl: AzaleaSling = _m.get("sling")
					_lane(sl.mid[w] - sl.along[w] * sl.half[w], sl.along[w], sl.half[w] * 2.0, 12.0, true)


func _draw_spots(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var r: PackedFloat32Array = _m.get("spot_r")
	var kind: PackedByteArray = _m.get("spot_kind")
	var a: PackedFloat32Array = _m.get("spot_a")
	for i in spot.size():
		var left := when[i] - t
		if left <= 0.0:
			if left > -0.5: # cratera: ladrilho partido em estrela
				for k in 6:
					var d := Vector2.from_angle(TAU * k / 6.0 + float(i))
					AzaleaMarks.strand(self, spot[i] + d * 8.0, spot[i] + d * r[i] * (0.9 if k % 2 == 0 else 0.6), INK, 4)
			continue
		if left > 1.4:
			continue
		var k := clampf(1.0 - left / 1.0, 0.0, 1.0)
		match kind[i]:
			M.FIST:
				_teeth(spot[i], Vector2(r[i], r[i] * 0.86), k)
				var big := 1.0 + roundf(k * 2.0) * 0.5
				for d: Vector2 in [Vector2(4, 0), Vector2(-4, 0), Vector2(0, 4), Vector2(0, -4)]: # a marca do punho, com filete claro
					_cell(self, 2, 0, spot[i] + d, Color(4.0, 3.6, 3.2, 0.55), big)
				_cell(self, 2, 0, spot[i], Color(0.10, 0.03, 0.10, 0.92), big)
			M.STINGER:
				# Ladrilho que estufa: losango rachado
				var s := roundf(r[i] * (0.5 + 0.5 * k) * 0.5) * 2.0
				for d: Vector2 in [Vector2(1, 0), Vector2(0, 0.7), Vector2(-1, 0), Vector2(0, -0.7)]:
					var e := Vector2(-d.y / 0.7, d.x * 0.7) if absf(d.x) > 0.5 else Vector2(-d.y / 0.7, 0)
					AzaleaMarks.strand(self, spot[i] + d * s, spot[i] + e * s, INK, 8)
					AzaleaMarks.strand(self, spot[i] + d * s, spot[i] + e * s, PALE if (_beat / 2 + i) % 3 == 0 else HOT, 4)
			M.LEG:
				if a[i] < -0.5:
					_teeth(spot[i], Vector2(r[i], r[i] * 0.86), k)
				else: # a sombra comprida da pata, do corpo até onde ela crava
					var c: Vector2 = _m.get("at")
					AzaleaMarks.strand(self, c.lerp(spot[i], 0.4), spot[i], Color(INK, 0.5), 6)
					for q in 4:
						var d := Vector2.from_angle(TAU * q / 4.0 + PI * 0.25)
						AzaleaMarks.strand(self, spot[i] + d * r[i], spot[i] + d * r[i] * (0.75 - 0.4 * k), INK, 8)
						AzaleaMarks.strand(self, spot[i] + d * r[i], spot[i] + d * r[i] * (0.75 - 0.4 * k), PALE if _beat % 4 < 2 else HOT, 4)


## Toras e lâminas ainda paradas: a pista delas.
func _draw_lanes(t: float) -> void:
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var kind: PackedByteArray = _m.get("shot_kind")
	var run: PackedFloat32Array = _m.get("shot_run")
	for i in shot.size():
		if t >= when[i] + 0.15:
			if kind[i] == M.LOG: # sombra da tora
				draw_rect(Rect2(_snap(shot[i]) + Vector2(-44, 8), Vector2(88, 14)), Color(0.05, 0.05, 0.08, 0.45))
			continue
		var d := v[i].normalized()
		if kind[i] == M.LOG:
			var far := 0.0
			while far < run[i] and not ArenaGrid.blocks(shot[i] + d * far, 10.0):
				far += 16.0
			_lane(shot[i], d, far, 46.0, false)
		else:
			var star := kind[i] == M.STAR
			for k in 3: # leque: a forma do que vai sair e três gomos no rumo dela
				AzaleaMarks.chevron(self, shot[i] + d * ((104.0 if star else 44.0) + (44.0 if star else 30.0) * k), d, PALE if k == _beat % 3 else HOT, 4.0)
			if star:
				_cell(self, (_beat / 2) % 4, 1, shot[i] + d * 66.0, Color(1, 1, 1, 0.75), 1.0)


func _draw_over() -> void:
	var b: Node = _m.call("battle")
	if b == null:
		return
	var body := b.get("body") as Node2D
	var t := float(_m.get("t"))
	var what := int(_m.get("what"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	_over_spots(t)
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var kind: PackedByteArray = _m.get("shot_kind")
	for i in shot.size():
		if t < when[i] and kind[i] != M.LOG:
			continue
		match kind[i]:
			M.STAR:
				var back := -v[i].normalized()
				AzaleaMarks.strand(_over, shot[i] + back * 14.0, shot[i] + back * 40.0, Color("ffd24a"), 4)
				_cell(_over, (_beat + i) % 4, 1, shot[i])
			M.LOG:
				_cell(_over, (_beat / 2) % 4 if t >= when[i] else 0, 3, shot[i] + Vector2(0, -6))
			M.BLADE:
				_cell(_over, _turn(v[i]), 2, shot[i])
	match what:
		M.PUNCH:
			var d: Vector2 = _m.get("dash_dir")
			var ran := t >= float(_m.get("dash_t"))
			var c := body.global_position + Vector2(0, -16) + d * (46.0 if ran else 14.0 - 6.0 * float(_beat % 2))
			_cell(_over, _turn(d), 0, c, Color(1.0, 0.50, 0.42))
			if ran:
				for k in 3:
					_cell(_over, _turn(d), 0, c - d * (28.0 + 26.0 * k), Color(1.0, 0.55, 0.5, 0.45 - 0.12 * k))
		M.CHARGE:
			var d: Vector2 = _m.get("dash_dir")
			_cell(_over, _turn(d), 4, body.global_position + Vector2(0, -18) + d * (38.0 + 4.0 * float(_beat % 2)))
		M.SWOOP:
			if t >= float(_m.get("dash_t")):
				var d: Vector2 = _m.get("dash_dir")
				for k in 4:
					_cell(_over, (_beat + k) % 4, 1, body.global_position + Vector2(0, -14) - d * (34.0 + 34.0 * k), Color(1, 1, 1, 0.9 - 0.18 * k))
		M.JAW:
			var gap := 0.0
			if t < tele:
				gap = 118.0 - 30.0 * clampf(t / tele, 0.0, 1.0) + 2.0 * float(_beat % 2)
			else:
				gap = maxf(0.0, 88.0 - (t - tele) * 1400.0)
			var ink := Color.WHITE if t >= tele - 0.3 else Color(1, 1, 1, 0.8)
			var c := _snap(at + Vector2(0, -88 - 4))
			_over.draw_texture_rect(JAW, Rect2(c + Vector2(-112.0 - gap + 8.0, 0), Vector2(112, 176)), false, ink)
			_over.draw_texture_rect(JAW, Rect2(c + Vector2(gap - 8.0, 0), Vector2(-112, 176)), false, ink)
		M.CROSS:
			var k: int = _m.call("cross_at")
			var u := t - tele - float(_m.get("beat")) * k
			if t >= tele and k < int(_m.get("dash_left")) and u < 0.32:
				var f := 0 if u < 0.16 else 1
				var box := Rect2(_snap(at) - Vector2(200, 200), Vector2(400, 400))
				_over.draw_texture_rect_region(SLASH, box, Rect2(f * 200, 0, 200, 200))
				_over.draw_set_transform(_snap(at), 0.0, Vector2(-1, 1))
				_over.draw_texture_rect_region(SLASH, Rect2(-200, -200, 400, 400), Rect2(f * 200, 0, 200, 200))
				_over.draw_set_transform(Vector2.ZERO)
		M.DANCE:
			for k in int(_m.get("blades")):
				var q: Vector2 = _m.call("blade_at", k)
				var d := (q - at).normalized()
				var side := Vector2(-d.y, d.x) * float(_m.get("_spin"))
				if t >= tele:
					for e in 3:
						AzaleaMarks.strand(_over, q - side * (16.0 + 14.0 * e), q - side * (24.0 + 14.0 * e) - d * 3.0 * e, SILK if e == 0 else HOT, 4)
				_cell(_over, _turn(side), 2, q, Color.WHITE if t >= tele or _beat % 4 < 2 else Color(1.0, 0.7, 0.65))
	_draw_wrap(body)
	if str(_m.call("tip")) != "": # o alvo no tronco
		var trunk: ArenaBlock = _m.get("trunk")
		var top := trunk.position + Vector2(0, -170.0 + (6.0 if _beat % 8 < 4 else 0.0))
		AzaleaMarks.chevron(_over, top, Vector2.DOWN, Color.WHITE, 8.0)
		AzaleaMarks.chevron(_over, top - Vector2(0, 26), Vector2.DOWN, Color("c987ff"), 8.0)


func _over_spots(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var kind: PackedByteArray = _m.get("spot_kind")
	var a: PackedFloat32Array = _m.get("spot_a")
	for i in spot.size():
		var left := when[i] - t
		match kind[i]:
			M.FIST:
				if left < 0.35 and left > -0.28:
					var up := maxf(0.0, left) / 0.35 * 360.0
					for k in 2 if up > 0.0 else 0:
						_cell(_over, 2, 0, spot[i] - Vector2(0, up + 30.0 + 46.0 * (k + 1)), Color(1.0, 0.8, 0.5, 0.4 - 0.15 * k))
					_cell(_over, 2, 0, spot[i] - Vector2(0, up + 26.0))
			M.STINGER:
				if left < 0.0 and left > -0.42:
					var f := 0 if left > -0.05 else 1 if left > -0.10 or left < -0.34 else 2
					_cell(_over, 4 + f, 1, spot[i] - Vector2(0, 20))
			M.LEG:
				if a[i] >= 0.0 and left < 0.28 and left > -0.4:
					var f := 0 if left > 0.12 else 1 if left > 0.0 else 2
					_cell(_over, 4 + f, 3, spot[i] - Vector2(0, 30))


## Corpo Exposto pela teia: voltas de seda e o fio que ainda o segura.
func _draw_wrap(body: Node2D) -> void:
	if float(_m.get("wrapped")) <= 0.0:
		return
	var c := _snap(body.global_position)
	var w := roundf(float(body.get("radius")) * 0.5) * 2.0 + 10.0
	for k in 4:
		var y := c.y - 4.0 - 12.0 * k
		var x := 4.0 * float((k + _beat / 3) % 2)
		AzaleaMarks.strand(_over, Vector2(c.x - w - x, y - 4.0), Vector2(c.x + w - x, y + 4.0), Color("596682"), 6)
		AzaleaMarks.strand(_over, Vector2(c.x - w - x, y - 6.0), Vector2(c.x + w - x, y + 2.0), Color.WHITE if k % 2 == 0 else Color("b8c6d6"), 4)
