class_name OlivineMoves
extends AzaleaMoves

## Desenho dos golpes da equipe da Jasmine (plano docs/plans/2026-12-24-johto.md, J9), a partir do estado de arena_olivine.gd e da folha
## assets/arena/olivine/moves.png (tools/paint_olivine.py). O chão e o ar, como nos golpes de Azalea, de onde vêm os dentes do aviso e a
## pista em gomos. Também mostra a armadura do Pokémon: o calor em gomos, o brilho de quem está polido e os três encaixes do Enrolar.

const A := preload("res://scripts/arena_olivine.gd")
const ART := preload("res://assets/arena/olivine/moves.png")
const BOLT_C := Color("fce878")
const COOL := Color("8494ac")


func setup(mech: Node, a: GymArena = null) -> void:
	_m = mech
	_arena = a if a != null else mech.get("arena")
	name = "OlivineMoves"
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


## Quadro `col`, `row` da folha com o meio em `p`.
func _art(on: CanvasItem, col: int, row: int, p: Vector2, tint := Color.WHITE, k := 2.0) -> void:
	var s := CELL * k
	on.draw_texture_rect_region(ART, Rect2(_snap(p) - Vector2(s, s) * 0.5, Vector2(s, s)), Rect2(col * CELL, row * CELL, CELL, CELL), tint)


func _draw() -> void:
	var thorn: PackedVector2Array = _m.get("thorn")
	var left: PackedFloat32Array = _m.get("thorn_t")
	var life := float(_m.get("thorn_len"))
	for i in thorn.size():
		if left[i] > life:
			_teeth(thorn[i], Vector2(20, 15), 0.3)
		elif left[i] > 1.2 or _beat % 4 < 2:
			_art(self, 1 if _beat % 10 < 2 else 0, 2, thorn[i] + Vector2(0, -8))
	var what := int(_m.get("what"))
	if what == A.NONE:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	var go := clampf(t / tele, 0.0, 1.0)
	_draw_spots(t)
	_draw_lanes(t)
	match what:
		A.TRI:
			for k in 3:
				var a: Vector2 = _m.call("corner", k)
				var b: Vector2 = _m.call("corner", (k + 1) % 3)
				_teeth(a, Vector2(24, 18), go)
				if t < tele: # os três fios se fecham de cada ponta para o meio
					var d := a.direction_to(b)
					var run := a.distance_to(b)
					for q in int(run / 22.0):
						if float(q) * 22.0 < run * go:
							AzaleaMarks.strand(self, a + d * (22.0 * q), a + d * (22.0 * q + 10.0), INK, 10)
							AzaleaMarks.strand(self, a + d * (22.0 * q), a + d * (22.0 * q + 10.0), BOLT_C if (q + _beat / 2) % 2 == 0 else HOT, 4)
		A.WING, A.SPIN:
			if int(_m.get("dash_left")) > 0:
				_lane(_m.get("dash_from"), _m.get("dash_dir"), float(_m.get("dash_free")) + 14.0, float(_m.get("width")) * 0.5, t >= float(_m.get("dash_t")))
		A.TAIL:
			var k: int = _m.call("tail_at")
			var u := t - tele - float(_m.get("beat")) * float(k)
			var d: Vector2 = _m.get("dash_dir")
			if k < int(_m.get("dash_left")) and (t < tele or u > 0.3 or u < 0.14):
				_lane(at + d * 40.0, d, float(_m.get("dash_len")) - 40.0, float(_m.get("width")) * 0.5, u >= 0.0 and u < 0.14)
			if t >= tele and u < 0.5:
				for q in 5:
					_art(self, 5 + q % 2, 4, at + d * (90.0 + 84.0 * float(q)), Color(1, 1, 1, 0.9 if u < 0.35 else 0.5))
		A.DIG:
			if t > 0.35 and t < tele:
				_art(self, 2 + _beat / 2 % 3, 2, at + Vector2(0, -6))
		A.BIND:
			var gap := float(_m.get("gap"))
			var spin := float(_m.get("spin"))
			var size := float(_m.get("size"))
			if t < tele: # o anel inteiro e, tracejado, até onde ele fecha; a saída tem setas
				_teeth(at, Vector2(size, size), go)
			_door(at, spin, size, gap)
		A.COIL:
			if t < tele:
				_teeth(_arena.center, Vector2(136, 112), go)


## A saída do Abraço de Ferro: três setas que apontam para fora, no vão.
func _door(at: Vector2, a: float, r: float, _gap: float) -> void:
	var d := Vector2.from_angle(a)
	for k in 3:
		OlivineMarks.chevron(self, at + d * (r - 26.0 + 26.0 * float(k)), d, Color("eaf4f4") if (_beat / 2 + 3 - k) % 3 == 0 else Color("9fe0c8"), 15.0)


func _draw_spots(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var r: PackedFloat32Array = _m.get("spot_r")
	var kind: PackedByteArray = _m.get("spot_kind")
	var done: PackedByteArray = _m.get("spot_done")
	for i in spot.size():
		var left := when[i] - t
		if done[i] == 1:
			if kind[i] == A.SLAM or kind[i] == A.ROCK or kind[i] == A.HORSESHOE:
				_art(self, 5 + i % 2, 4, spot[i], Color(1, 1, 1, 0.8))
			continue
		if left > 1.15:
			continue
		var k := clampf(1.0 - left / 1.15, 0.0, 1.0)
		match kind[i]:
			A.BLADE, A.PLATE: # risco curto que abre: muitos juntos, sem dentes para não poluir
				var c := spot[i]
				var w := 8.0 + 14.0 * k
				AzaleaMarks.strand(self, c - Vector2(w, 0), c + Vector2(w, 0), INK, 10)
				AzaleaMarks.strand(self, c - Vector2(0, w * 0.7), c + Vector2(0, w * 0.7), INK, 10)
				AzaleaMarks.strand(self, c - Vector2(w, 0), c + Vector2(w, 0), PALE if (i + _beat / 2) % 3 == 0 else HOT, 4)
				AzaleaMarks.strand(self, c - Vector2(0, w * 0.7), c + Vector2(0, w * 0.7), PALE if (i + _beat / 2) % 3 == 0 else HOT, 4)
			_:
				_teeth(spot[i], Vector2(r[i], r[i] * 0.8), k)
				_art(self, 3 if r[i] > 40.0 else 4, 4, spot[i], Color(1, 1, 1, 0.4 + 0.6 * k))


## Aviso do que voa: gomos no rumo de cada tiro, a partir do corpo.
func _draw_lanes(t: float) -> void:
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	for i in shot.size():
		var left := when[i] - t
		if left <= 0.0 or left > 0.8:
			continue
		var d := v[i].normalized()
		for k in 4:
			AzaleaMarks.chevron(self, shot[i] + Vector2(0, 14) + d * (52.0 + 30.0 * float(k)), d, PALE if (_beat / 2 + 4 - k) % 4 == 0 else HOT, 4.0)


func _draw_over() -> void:
	var b: Variant = _m.call("battle")
	if b != null:
		_draw_armor((b as Node).get("body") as Node2D)
	var what := int(_m.get("what"))
	if what == A.NONE:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	_draw_falling(t)
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var sk: PackedByteArray = _m.get("shot_kind")
	for i in shot.size():
		if t < when[i]:
			continue
		if sk[i] == A.BOLT:
			_art(_over, 2 + (_beat + i) % 3, 0, shot[i])
		else: # a pena gira o rumo quando volta
			var u := (t - when[i]) / maxf(0.01, float(_m.get("act")))
			_art(_over, (_turn(v[i]) + (4 if u > 0.5 else 0)) % 8, 1, shot[i])
	match what:
		A.TRI:
			for k in 3:
				var a: Vector2 = _m.call("corner", k)
				_art(_over, 5 + (_beat + k) % 3, 0, a + Vector2(0, -10))
				if t >= tele:
					_arc(a + Vector2(0, -10), (_m.call("corner", (k + 1) % 3) as Vector2) + Vector2(0, -10), k)
		A.WING:
			var body := (b as Node).get("body") as Node2D if b != null else null
			if body != null and t >= float(_m.get("dash_t")) and int(_m.get("dash_left")) > 0:
				_blades(body.global_position + Vector2(0, -18), _m.get("dash_dir"), float(_m.get("width")) * 0.5)
		A.SPIN:
			var body := (b as Node).get("body") as Node2D if b != null else null
			if body != null and int(_m.get("dash_left")) > 0:
				_whirl(body.global_position + Vector2(0, -20), float(_m.get("width")) * 0.5, t >= float(_m.get("dash_t")))
		A.TAIL:
			_draw_tail(t, tele, at)
		A.BIND:
			var n := int(_m.get("dash_left"))
			var gap := float(_m.get("gap"))
			var size := float(_m.get("size"))
			var up := 70.0 * (1.0 - clampf(t / tele, 0.0, 1.0)) # os gomos descem durante o aviso
			for k in n:
				var a := float(_m.get("spin")) + gap * 0.5 + (TAU - gap) * (float(k) + 0.5) / float(n)
				_art(_over, 0, 4, at + Vector2.from_angle(a) * size + Vector2(0, -8.0 - up), Color.WHITE if t >= tele else Color(0.8, 0.85, 1.0, 0.75), 2.0 if size > 150.0 else 1.5)
		A.COIL:
			if t >= tele:
				_draw_coil()


func _draw_falling(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var kind: PackedByteArray = _m.get("spot_kind")
	var a: PackedFloat32Array = _m.get("spot_a")
	for i in spot.size():
		var left := when[i] - t
		if left > 0.32 or left < -0.34:
			continue
		var high := maxf(0.0, left) / 0.32
		match kind[i]:
			A.HORSESHOE:
				_art(_over, 0 if left > 0.0 else 1, 0, spot[i] + Vector2(0, -20.0 - 330.0 * high))
			A.BLADE:
				_art(_over, 2, 1, spot[i] + Vector2(0, -22.0 - 330.0 * high))
			A.PLATE: # brota do chão
				if left < 0.0:
					_art(_over, _turn(Vector2.from_angle(a[i])), 3, spot[i] + Vector2(0, -20.0))
			A.ROCK:
				_art(_over, 5 + i % 2, 2, spot[i] + Vector2(0, -22.0 - 330.0 * high))
			A.SLAM: # a ponta da cauda desce de pé
				if int(_m.get("what")) == A.COIL:
					for k in 4:
						_art(_over, 0, 4, spot[i] + Vector2(0, -64.0 - 330.0 * high - 34.0 * float(k)), Color.WHITE, 1.5)
					_art(_over, 2, 4, spot[i] + Vector2(0, -22.0 - 330.0 * high))


## A cauda: gomos em fila no ar durante o aviso, no chão na pancada.
func _draw_tail(t: float, tele: float, at: Vector2) -> void:
	var k: int = _m.call("tail_at")
	if k >= int(_m.get("dash_left")):
		return
	var beat := float(_m.get("beat"))
	var u := t - tele - beat * float(k)
	var up := 1.0
	if t < tele:
		up = clampf((tele - t) / 0.16, 0.0, 1.0)
	elif u < 0.3:
		up = 0.0
	else:
		up = clampf(minf((u - 0.3) / 0.16, (beat - u) / 0.16), 0.0, 1.0)
	var d: Vector2 = _m.get("dash_dir")
	var run := float(_m.get("dash_len"))
	for q in 9:
		var along := 46.0 + (run - 60.0) * float(q) / 8.0
		var arch := sin(PI * minf(1.0, 0.25 + float(q) / 8.0)) * 46.0 + 80.0 * float(q) / 8.0
		_art(_over, 2 if q == 8 else 0, 4, at + d * along * (1.0 - 0.35 * up) + Vector2(0, -12.0 - arch * up), Color.WHITE, 2.0 if q < 4 else 1.75)


## Raio entre duas pontas: quebrado, refeito a cada batida, sempre em cima da linha que fere.
func _arc(a: Vector2, b: Vector2, seed_: int) -> void:
	var n := Vector2(-(b - a).y, (b - a).x).normalized()
	var was := a
	for k in 9:
		var q := a.lerp(b, float(k + 1) / 9.0)
		if k < 8:
			q += n * (float((k * 7 + seed_ * 5 + _beat * 3) % 5) - 2.0) * 5.0
		AzaleaMarks.strand(_over, was, q, INK, 12)
		AzaleaMarks.strand(_over, was, q, BOLT_C, 6)
		AzaleaMarks.strand(_over, was, q, Color.WHITE, 2)
		was = q


## As asas de aço no rasante: duas lâminas para trás e riscos de vento.
func _blades(c: Vector2, d: Vector2, half: float) -> void:
	var n := Vector2(-d.y, d.x)
	for s: float in [-1.0, 1.0]:
		for k in 5:
			var root := c + n * s * (10.0 + float(k) * half * 0.2)
			AzaleaMarks.strand(_over, root + d * (18.0 - 5.0 * k), root - d * (26.0 + 6.0 * k), INK, 10)
			AzaleaMarks.strand(_over, root + d * (18.0 - 5.0 * k), root - d * (26.0 + 6.0 * k), Color("e4eef2") if k % 2 == 0 else Color("7288a2"), 6)
		for k in 3:
			var q := c + n * s * (half * (0.3 + 0.3 * k)) - d * (46.0 + 22.0 * float((k + _beat) % 3))
			AzaleaMarks.strand(_over, q, q - d * 26.0, Color("eaf4f4"), 2)


## O Giro Rápido: a casca vira um pião, com três voltas de vento e as lascas para fora.
func _whirl(c: Vector2, r: float, fast: bool) -> void:
	for ring in 3:
		var y := -14.0 + 14.0 * float(ring)
		var w := r * ([0.75, 1.0, 0.65] as Array[float])[ring]
		for k in 10:
			if (k + _beat * (2 if fast else 1) + ring) % 5 < 3:
				var a0 := TAU * float(k) / 10.0
				var a1 := TAU * float(k + 1) / 10.0
				AzaleaMarks.strand(_over, c + Vector2(cos(a0) * w, y + sin(a0) * w * 0.35), c + Vector2(cos(a1) * w, y + sin(a1) * w * 0.35), INK, 8)
				AzaleaMarks.strand(_over, c + Vector2(cos(a0) * w, y + sin(a0) * w * 0.35), c + Vector2(cos(a1) * w, y + sin(a1) * w * 0.35), Color("eaf4f4") if ring != 1 else Color("ba8096"), 4)


## O Steelix enrolado: gomos em volta da lanterna, quentes conforme os espelhos acertam; três encaixes dizem quantos faltam.
func _draw_coil() -> void:
	var melt := float(_m.get("melt"))
	var aimed := int(_m.get("aimed"))
	for back: bool in [true, false]:
		for k in A.COIL_N:
			var q: Vector2 = _m.call("coil_seg", k)
			if (q.y < _arena.center.y) == back:
				_art(_over, 1 if float(k) < maxf(melt, float(mini(aimed, 3)) * 0.25) * A.COIL_N else 0, 4, q + Vector2(0, -16), Color(1.0, 1.0 - melt * 0.35, 1.0 - melt * 0.6))
	for k in 3:
		var c := _snap(_arena.center + Vector2(-44 + 44 * k, -178))
		var on := aimed > k
		_over.draw_rect(Rect2(c - Vector2(18, 18), Vector2(36, 36)), INK)
		_over.draw_rect(Rect2(c - Vector2(14, 14), Vector2(28, 28)), Color("ffd35a") if on else COOL.darkened(0.45))
		_over.draw_rect(Rect2(c - Vector2(8, 8), Vector2(16, 16)), Color.WHITE if on else INK)


## Armadura: polido (escudo com o brilho que corre) e o calor em cinco gomos, que piscam devagar quando falta um.
func _draw_armor(body: Node2D) -> void:
	if body == null or not body.visible or bool(_m.call("coiled")):
		return
	var heat := float(_m.get("heat"))
	var lv := int(_m.get("on_lv"))
	var c := _snap(body.global_position + Vector2(-32, -float(body.get("radius")) * 2.2 - 42.0))
	if lv == 0:
		for k in 3: # três riscos de brilho no corpo
			var q := body.global_position + Vector2(-20.0 + 14.0 * k + float(_beat % 12) * 2.0, -46.0)
			AzaleaMarks.strand(_over, q, q + Vector2(-12, 24), Color("ffffff"), 4)
		_over.draw_rect(Rect2(c + Vector2(20, -20), Vector2(24, 26)), INK)
		_over.draw_rect(Rect2(c + Vector2(24, -16), Vector2(16, 12)), Color("c6f0e8"))
		_over.draw_rect(Rect2(c + Vector2(28, -4), Vector2(8, 6)), Color("c6f0e8"))
	if heat <= 0.02:
		return
	_over.draw_rect(Rect2(c - Vector2(4, 4), Vector2(74, 16)), INK)
	for k in 5:
		var on := heat * 5.0 > float(k)
		_over.draw_rect(Rect2(c + Vector2(14.0 * k, 0), Vector2(10, 8)), (Color("fff0b0") if lv > 0 and (_beat / 2 + k) % 5 == 0 else Color("ff9a3c")) if on else COOL.darkened(0.5))
