class_name MahoganyMoves
extends Node2D

## Desenho dos golpes da equipe do Pryce (plano docs/plans/2026-12-24-johto.md, J11), a partir do estado de arena_mahogany.gd e das
## folhas de assets/arena/mahogany (tools/paint_mahogany.py). Dois nós: o chão (avisos: a pegada do que vai cair, a pista em gomos, os
## cascos da investida, o tracejado do floco) e o ar (estalactite, beijo, leque, bola de neve, presas, avalanche, bloco). Aviso tem
## sempre forma e movimento, além da cor.

const M := preload("res://scripts/arena_mahogany.gd")
const MOVES := preload("res://assets/arena/mahogany/moves.png")
const BIG := preload("res://assets/arena/mahogany/big.png")
const FLAKE := preload("res://assets/arena/mahogany/flake.png")
const SHELL := preload("res://assets/maps/mahogany_shell.png")
const CELL := 48.0
const BIG_CELL := 64.0
const STEPS := 15.0
const AROUND: Array[int] = [MahoganyArt.Piece.LANTERN, MahoganyArt.Piece.PINE, MahoganyArt.Piece.TARGET, MahoganyArt.Piece.SNOWNINJA, MahoganyArt.Piece.PINE,
	MahoganyArt.Piece.NOREN, MahoganyArt.Piece.PINE, MahoganyArt.Piece.DUMMY, MahoganyArt.Piece.TARGET, MahoganyArt.Piece.PINE, MahoganyArt.Piece.LANTERN]
const INK := Color(0.09, 0.03, 0.08, 0.88)
const HOT := Color("ff5a4a")
const PALE := Color("ffe2c4")

var _m: Node
var _arena: GymArena
var _over: Node2D
var _clock := 0.0
var _beat := 0


func setup(mech: Node, a: GymArena) -> void:
	_m = mech
	_arena = a
	name = "MahoganyMoves"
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
	for k in AROUND.size(): # o jardim em volta: só cenário, fora do deque
		var s := Sprite2D.new()
		s.texture = MahoganyArt.ART
		s.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		s.region_enabled = true
		s.region_rect = MahoganyArt.region(AROUND[k])
		s.centered = false
		s.offset = -MahoganyArt.FOOT
		s.scale = Vector2(2, 2)
		s.position = _snap(a.center + Vector2.from_angle(PI + (k + 0.5) * PI / AROUND.size()) * (a.radius + 84.0))
		add_child(s)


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


func _big(on: CanvasItem, col: int, row: int, p: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(BIG, Rect2(_snap(p) - Vector2(64, 64), Vector2(128, 128)), Rect2(col * BIG_CELL, row * BIG_CELL, BIG_CELL, BIG_CELL), tint)


static func _turn(d: Vector2) -> int:
	return posmod(roundi(d.angle() / (PI / 4.0)), 8)


## Beira do que vai ferir: dentes que apontam para dentro e correm.
func _teeth(c: Vector2, r: float, k: float) -> void:
	var n := maxi(8, int(r / 6.0))
	for i in n:
		var a := Vector2.from_angle(TAU * (float(i) + 0.5 * float(_beat / 3 % 2)) / float(n))
		var q := c + a * r
		var next := c + Vector2.from_angle(a.angle() + TAU / float(n)) * r
		AzaleaMarks.strand(self, q, next, INK, 8)
		AzaleaMarks.strand(self, q.lerp(next, 0.3), q.lerp(next, 0.85), HOT if i % 2 == 0 else PALE, 4)
		AzaleaMarks.strand(self, q, q - a * (8.0 + 8.0 * k), INK, 8)
		AzaleaMarks.strand(self, q, q - a * (8.0 + 8.0 * k), PALE if i % 2 == 0 else HOT, 4)


## Pista: duas bordas tracejadas, que podem se abrir de `half` a `far`, e gomos em seta que correm no rumo do golpe.
func _lane(from: Vector2, d: Vector2, run: float, half: float, now: bool, far := -1.0, arrows := true) -> void:
	var n := Vector2(-d.y, d.x)
	if far < 0.0:
		far = half
	var k := 0.0
	while k < run - 12.0:
		var lit := int(k / 24.0 - _clock * 12.0) % 3 == 0
		var w0 := lerpf(half, far, k / run)
		var w1 := lerpf(half, far, (k + 12.0) / run)
		for s: float in [-1.0, 1.0]:
			AzaleaMarks.strand(self, from + d * k + n * w0 * s, from + d * (k + 12.0) + n * w1 * s, INK, 8)
			AzaleaMarks.strand(self, from + d * k + n * w0 * s, from + d * (k + 12.0) + n * w1 * s, PALE if lit else HOT, 4)
		k += 24.0
	k = 40.0
	while arrows and k < run:
		AzaleaMarks.chevron(self, from + d * k, d, PALE if now or int(k / 44.0 - _clock * 10.0) % 4 == 0 else HOT, 4.0)
		k += 44.0


func _draw() -> void:
	var what := int(_m.get("what"))
	_draw_hole()
	if what == M.NONE:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	_draw_spots(t)
	_draw_lanes(t)
	match what:
		M.HORN, M.CHARGE, M.MAMMOTH:
			if int(_m.get("dash_left")) > 0:
				var from: Vector2 = _m.get("dash_from")
				var d: Vector2 = _m.get("dash_dir")
				var run := float(_m.get("dash_free")) + 14.0
				var now := t >= float(_m.get("dash_t"))
				_lane(from, d, run, float(_m.get("width")) * 0.5, now, -1.0, what == M.HORN)
				if what != M.HORN: # os cascos dele correm pela pista
					var k := 48.0
					var side := 1.0
					while k < run:
						var lit := int(k / 46.0 - _clock * 11.0) % 4 == 0
						_cell(self, 6, 0, from + d * k + Vector2(-d.y, d.x) * 13.0 * side, Color(4.5, 5.5, 6.5) if lit else Color(1.0, 0.75, 0.9), 1.0)
						k += 46.0
						side = -side
		M.FLAKE:
			var k: int = _m.call("flake_at")
			var at: Vector2 = _m.get("at")
			if t < tele or not bool(_m.call("flake_on")):
				var next := k if t < tele else k + 1
				if next < int(_m.get("_count")):
					_flake(next % 2 * 2, at, Color.WHITE if _beat % 4 < 3 else Color(1, 1, 1, 0.6))
					_teeth(at, 36.0, 0.5)


func _flake(col: int, at: Vector2, tint := Color.WHITE) -> void:
	draw_texture_rect_region(FLAKE, Rect2(_snap(at) - Vector2(200, 200), Vector2(400, 400)), Rect2(col * 200, 0, 200, 200), tint)


## O buraco no gelo fino, sob o corpo.
func _draw_hole() -> void:
	var left := float(_m.get("sunk"))
	if left <= 0.0:
		return
	var at: Vector2 = _m.get("sunk_at")
	draw_texture_rect_region(BIG, Rect2(_snap(at) - Vector2(96, 84), Vector2(192, 192)), Rect2((5 + 2) * BIG_CELL, BIG_CELL, BIG_CELL, BIG_CELL))


func _draw_spots(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var r: PackedFloat32Array = _m.get("spot_r")
	var kind: PackedByteArray = _m.get("spot_kind")
	for i in spot.size():
		var left := when[i] - t
		if left <= 0.0 or left > 1.6:
			continue
		var k := clampf(1.0 - left / 1.0, 0.0, 1.0)
		match kind[i]:
			M.ICICLE, M.BLOCK:
				_teeth(spot[i], r[i], k)
				var s := roundf(r[i] * (0.25 + 0.5 * k) * 0.5) * 2.0 # sombra do que cai, em losango
				for y in range(-int(s), int(s), 4):
					var w := roundf((s - absf(y)) * 0.5) * 2.0
					draw_rect(Rect2(spot[i] + Vector2(-w, y * 0.6), Vector2(w * 2.0, 4)), Color(0.05, 0.04, 0.12, 0.75))
			M.TUSK, M.SPIKE:
				# Piso que estufa: losango rachado
				var s := roundf(r[i] * (0.5 + 0.5 * k) * 0.5) * 2.0
				for q in 4:
					var a := Vector2.from_angle(TAU * q / 4.0) * Vector2(s, s * 0.7)
					var e := Vector2.from_angle(TAU * (q + 1) / 4.0) * Vector2(s, s * 0.7)
					AzaleaMarks.strand(self, spot[i] + a, spot[i] + e, INK, 8)
					AzaleaMarks.strand(self, spot[i] + a, spot[i] + e, PALE if (_beat / 2 + i) % 3 == 0 else HOT, 4)
				AzaleaMarks.strand(self, spot[i] + Vector2(-s * 0.4, 0), spot[i] + Vector2(s * 0.3, -s * 0.2), INK, 4)


## O que ainda não saiu: a pista de cada um.
func _draw_lanes(t: float) -> void:
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var kind: PackedByteArray = _m.get("shot_kind")
	var run: PackedFloat32Array = _m.get("shot_run")
	var grow: Vector2 = _m.get("ball_r")
	for i in shot.size():
		if t >= when[i] + 0.12:
			if kind[i] in [M.KISS, M.FAN, M.CLUMP, M.SHARD]: # sombra de quem voa
				draw_rect(Rect2(_snap(shot[i]) + Vector2(-14, 22), Vector2(28, 8)), Color(0.05, 0.04, 0.10, 0.45))
			continue
		var d := v[i].normalized()
		match kind[i]:
			M.BALL:
				_lane(shot[i], d, run[i], grow.x + 6.0, false, grow.y)
			M.MOUND:
				var far := 0.0
				while far < run[i] and not ArenaGrid.blocks(shot[i] + d * far, 10.0):
					far += 16.0
				_lane(shot[i], d, far, M.MOUND_HALF.x, false)
			M.FAN:
				_lane(shot[i], d, run[i] * 0.5, 30.0, false)
				AzaleaMarks.chevron(self, shot[i] + d * (run[i] * 0.5 - 20.0), -d, PALE, 6.0) # e volta
			M.SHARD:
				for k in 2:
					AzaleaMarks.chevron(self, shot[i] + d * (74.0 + 26.0 * k), d, PALE if k == _beat % 2 else HOT, 4.0)
			_: # beijo e torrão: a forma do que vai sair e três gomos no rumo dela
				for k in 3:
					AzaleaMarks.chevron(self, shot[i] + d * (104.0 + 44.0 * k), d, PALE if k == _beat % 3 else HOT, 4.0)
				_cell(self, 2 if kind[i] == M.KISS else 4, 0, shot[i] + d * 66.0, Color(1, 1, 1, 0.8), 1.0)


func _draw_over() -> void:
	var b: Node = _m.call("battle")
	if b == null:
		return
	var body := b.get("body") as Node2D
	var t := float(_m.get("t"))
	var what := int(_m.get("what"))
	_over_spots(t)
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var kind: PackedByteArray = _m.get("shot_kind")
	var r: PackedFloat32Array = _m.get("shot_r")
	for i in shot.size():
		if t < when[i]:
			if kind[i] == M.BALL: # a bola já está na frente dela
				_big(_over, 0, 0, shot[i] + v[i].normalized() * 40.0)
			continue
		match kind[i]:
			M.BALL:
				_big(_over, clampi(roundi((r[i] - 20.0) / 12.0), 0, 3) * 2 + (_beat / 2) % 2, 0, shot[i])
			M.KISS:
				_cell(_over, 2 + (_beat / 3 + i) % 2, 0, shot[i], Color.WHITE, 1.0)
				AzaleaMarks.strand(_over, shot[i] - v[i].normalized() * 26.0, shot[i] - v[i].normalized() * 40.0, Color("ff94ac"), 4)
			M.FAN:
				_cell(_over, _beat % 8, 1, shot[i])
			M.CLUMP:
				_cell(_over, 4 + (_beat / 2 + i) % 2, 0, shot[i], Color.WHITE, 1.5)
			M.SHARD:
				_cell(_over, _turn(v[i]), 2, shot[i])
			M.MOUND:
				_big(_over, 2 + (_beat / 2 + i) % 3, 1, shot[i] - Vector2(0, 12))
	match what:
		M.HORN, M.CHARGE, M.MAMMOTH:
			var d: Vector2 = _m.get("dash_dir")
			var ran := t >= float(_m.get("dash_t"))
			var reach := 40.0 if what == M.HORN else 52.0 if what == M.MAMMOTH else 42.0
			var c := body.global_position + Vector2(0, -18) + d * (reach if ran else reach - 14.0 + 6.0 * float(_beat % 2))
			var row := 4 if what == M.HORN else 5
			if ran:
				for k in range(3, 0, -1):
					_cell(_over, _turn(d), row, c - d * (30.0 * k), Color(0.75, 0.92, 1.0, 0.5 - 0.12 * k), 3.0 if what == M.MAMMOTH else 2.0)
			_cell(_over, _turn(d), row, c, Color.WHITE, 3.0 if what == M.MAMMOTH else 2.0)
		M.FLAKE:
			if bool(_m.call("flake_on")):
				var at: Vector2 = _m.get("at")
				_over.draw_texture_rect_region(FLAKE, Rect2(_snap(at) - Vector2(200, 200), Vector2(400, 400)), Rect2((int(_m.call("flake_at")) % 2 * 2 + 1) * 200, 0, 200, 200))
	_draw_iced(body)


func _over_spots(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var kind: PackedByteArray = _m.get("spot_kind")
	for i in spot.size():
		var left := when[i] - t
		match kind[i]:
			M.ICICLE:
				if left < 0.35 and left > 0.0:
					_cell(_over, 0, 0, spot[i] - Vector2(0, left / 0.35 * 380.0 + 40.0))
				elif left <= 0.0 and left > -0.45:
					_cell(_over, 1, 0, spot[i] - Vector2(0, 28))
			M.BLOCK:
				if left < 0.45 and left > 0.0:
					_big(_over, 0, 1, spot[i] - Vector2(0, left / 0.45 * 420.0 + 40.0))
				elif left <= 0.0 and left > -0.12:
					_big(_over, 1, 1, spot[i] - Vector2(0, 40))
				elif left <= 0.0 and left > -0.4:
					_cell(_over, 6 + (1 if left < -0.25 else 0), 3, spot[i] - Vector2(0, 20), Color.WHITE, 3.0)
			M.TUSK, M.SPIKE:
				if left < 0.0 and left > -0.55:
					var f := 0 if left > -0.05 else 1 if left > -0.10 or left < -0.46 else 2
					_cell(_over, f + (0 if kind[i] == M.TUSK else 3), 3, spot[i] - Vector2(0, 38))


## Corpo Exposto pelo gelo: o bloco em volta dele, que racha quando falta pouco. Afundado, só a beira do buraco.
func _draw_iced(body: Node2D) -> void:
	var left := float(_m.get("iced"))
	var sunk := float(_m.get("sunk"))
	var c := _snap(body.global_position)
	if left > 0.0:
		var w := maxf(96.0, roundf((float(body.get("radius")) * 2.0 + 60.0) / 48.0) * 48.0)
		var shake := 2.0 * float(_beat % 2) if left < 0.6 else 0.0
		_over.draw_texture_rect_region(SHELL, Rect2(c + Vector2(-w * 0.5 + shake, -w * 1.0), Vector2(w, w * 1.25)), Rect2(48 if left < 0.6 else 0, 96, 48, 60))
	elif sunk > 0.0: # borda da frente do buraco por cima das patas, e lascas boiando
		for k in 5:
			var q := c + Vector2((float(k) - 2.0) * 30.0, 26.0 + 6.0 * sin(_clock * 4.0 + k) - 8.0 * absf(float(k) - 2.0))
			_cell(_over, 6 + k % 2, 3, q, Color.WHITE, 1.0)
