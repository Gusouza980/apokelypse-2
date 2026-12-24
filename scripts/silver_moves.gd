class_name SilverMoves
extends AzaleaMoves

## Desenho dos golpes da equipe do Red (plano docs/plans/2026-12-24-johto.md, J15), a partir do estado de arena_silver.gd e da folha
## assets/arena/silver/moves.png (tools/paint_silver.py). O chão e o ar, como nos golpes de Azalea, de onde vêm os dentes do aviso e a
## pista em gomos. Também mostra como está o Pokémon: raízes, casco, sombra de quem voa e os pés firmes.

const A := preload("res://scripts/arena_silver.gd")
const MINT := Color("9cf0c0") ## abrigo
const GOLD := SilverTracks.GOLD
const VINE: Array[Color] = [Color("14402c"), Color("3ca04c"), Color("a8e078")]
const WATER: Array[Color] = [Color("1f58a0"), Color("3490d8"), Color("e0faff")]
const SUN: Array[Color] = [Color("d88c10"), Color("ffe060"), Color("fffbd8")]


func setup(mech: Node, a: GymArena = null) -> void:
	_m = mech
	_arena = a if a != null else mech.get("arena")
	name = "SilverMoves"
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


func _art(on: CanvasItem, col: int, row: int, p: Vector2, tint := Color.WHITE, k := 2.0) -> void:
	SilverTracks.sprite(on, col, row, p, tint, k)


## Quatro cantos que abraçam o lugar seguro.
func _haven(c: Vector2, r := 26.0) -> void:
	for q in 4:
		var v := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(q))
		AzaleaMarks.chevron(self, c + v * (r + 3.0 * float(_beat % 4)), -v, MINT, 4.0)


func _dash_line(a: Vector2, b: Vector2, c: Color, w := 4) -> void:
	var d := a.direction_to(b)
	var run := a.distance_to(b)
	var s := float(_beat % 5) * 4.0
	while s < run:
		var e := minf(run, s + 11.0)
		AzaleaMarks.strand(self, a + d * s, a + d * e, INK, w + 4)
		AzaleaMarks.strand(self, a + d * s, a + d * e, c, w)
		s += 20.0


func _body() -> Node2D:
	var b: Variant = _m.call("battle")
	return (b as Node).get("body") as Node2D if b != null else null


# ---------------------------------------------------------------- chão

func _draw() -> void:
	var body := _body()
	if body != null:
		_draw_stand(body)
	var what := int(_m.get("what"))
	if what == A.NONE:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	var go := clampf(t / tele, 0.0, 1.0)
	var wide := float(_m.get("width"))
	var size := float(_m.get("size"))
	_draw_spots(t)
	_draw_paths(t)
	_draw_lines(t)
	match what:
		A.GULP: # o ar corre para a boca, em espiral
			if body != null and t < tele + float(_m.get("act")) - 0.35:
				for k in 9:
					var a := TAU * float(k) / 9.0
					for q in 5:
						var u := fposmod(float(q) / 5.0 - _clock * (0.35 if t < tele else 0.9), 1.0)
						var v := Vector2.from_angle(a + u * 1.3)
						AzaleaMarks.chevron(self, body.global_position + v * (50.0 + (size - 50.0) * u), -v.rotated(0.5), PALE if (k + q) % 3 == 0 else HOT, 3.0 + 2.0 * u)
		A.SOLAR:
			if t < tele:
				var d: Vector2 = _m.call("beam_dir")
				_lane(at + d * 40.0, d, (size - 40.0) * smoothstep(0.1, 0.8, go), wide * 0.5, t > tele - 0.7)
		A.SPIN, A.TACKLE:
			_draw_route(t < tele, wide)
		A.SWEEP:
			var d: Vector2 = _m.call("beam_dir")
			if t < tele:
				var turn := signf(float(_m.get("_turn")))
				var end := d.rotated(turn * float(_m.get("_speed")))
				_dash_line(at + d * 40.0, at + d * size * go, HOT, 6)
				_dash_line(at + end * 40.0, at + end * size * go, PALE, 6)
				for r in 3:
					for k in 4:
						var v := d.slerp(end, (float((k + _beat / 2) % 4) + 0.5) / 4.0)
						AzaleaMarks.chevron(self, at + v * (110.0 + 110.0 * float(r)), v.rotated(PI * 0.5 * turn), HOT if (k + r) % 2 == 0 else PALE, 5.0)
		A.RING:
			if t < tele + 0.2: # a porta
				var v := Vector2.from_angle(float(_m.get("spin")))
				for k in 4:
					AzaleaMarks.chevron(self, at + v * (60.0 + 46.0 * float(k) + 3.0 * float(_beat % 5)), v, MINT, 5.0)
		A.LOOP: # o laço que ele vai correr, com o rumo
			var n := A.LOOP_N
			for k in n:
				var a: Vector2 = _m.call("loop_at", float(k) / n)
				var c: Vector2 = _m.call("loop_at", (float(k) + 0.55) / n)
				if float(k) / n < go * 1.3:
					AzaleaMarks.strand(self, a, c, INK, 10)
					AzaleaMarks.strand(self, a, c, GOLD if (k + _beat / 2) % 3 else PALE, 5)
				if k % 4 == 0:
					AzaleaMarks.chevron(self, a, (c - a).normalized(), HOT, 5.0)
			for k in 6: # saia por aqui: setas para fora
				var v := Vector2.from_angle(TAU * float(k) / 6.0)
				AzaleaMarks.chevron(self, at + v * (size * 0.55 + 4.0 * float(_beat % 6)), v, MINT, 4.0)


## Raízes, sombra de quem voa e os pés firmes.
func _draw_stand(body: Node2D) -> void:
	var c := body.global_position
	var lift := float(_m.get("lift"))
	if lift > 4.0:
		SilverMarks.cast_shadow(self, c + Vector2(0, 4), Vector2(44, 20) * clampf(1.1 - lift / 900.0, 0.4, 1.0), 0.45)
	if int(_m.get("roots")) > 0 and int(_m.get("what")) != A.STORM:
		for k in 10:
			var v := Vector2.from_angle(TAU * float(k) / 10.0 + 0.2) * Vector2(1.0, 0.7)
			var was := c + v * 18.0
			for q in range(1, 6):
				var next := c + v * (18.0 + 11.0 * float(q)) + v.orthogonal() * (7.0 if (q + k) % 2 == 0 else -7.0)
				AzaleaMarks.strand(self, was, next, INK, 12 - q)
				AzaleaMarks.strand(self, was, next, VINE[1] if q < 4 else VINE[2], 7 - q)
				was = next
	if float(_m.get("firm")) > 0.0 and lift <= 4.0: # firme: neve calcada em volta dos pés
		for k in 14:
			var v := Vector2.from_angle(TAU * float(k) / 14.0) * Vector2(52, 34)
			draw_rect(Rect2(_snap(c + v) - Vector2(8, 6), Vector2(16, 12)), INK)
			draw_rect(Rect2(_snap(c + v) - Vector2(6, 4), Vector2(12, 8)), Color("fff1cc") if k % 2 else Color("bd8ea2"))


func _draw_spots(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var r: PackedFloat32Array = _m.get("spot_r")
	var kind: PackedByteArray = _m.get("spot_kind")
	var done: PackedByteArray = _m.get("spot_done")
	for i in spot.size():
		var left := when[i] - t
		if done[i] > 0:
			if left > -0.8 and kind[i] in [A.BELLY, A.CRASH, A.STEEL]:
				_art(self, 5, 0, spot[i], Color(1, 1, 1, 0.9), r[i] / 20.0)
			if done[i] == 2 and left > -0.35: # aterrado: faísca que corre pela pedra
				_crackle(spot[i], 40.0)
			continue
		if kind[i] == A.STRIKE:
			continue
		var span := 0.75 if kind[i] in [A.SHARD, A.FLAME] else 1.15
		if left > span:
			continue
		var k := clampf(1.0 - left / span, 0.0, 1.0)
		if kind[i] == A.BOLT and bool(_m.get("field").snow.bare(spot[i])): # sobre a rocha não fere: sem alvo vermelho, só a faísca
			_crackle(spot[i], 18.0)
			continue
		match kind[i]:
			A.SHARD: # rachadura que anda
				var a := spot[i] + Vector2(-18, 6)
				AzaleaMarks.strand(self, a, spot[i] + Vector2(0, -6), INK, 9)
				AzaleaMarks.strand(self, spot[i] + Vector2(0, -6), spot[i] + Vector2(18, 6), INK, 9)
				AzaleaMarks.strand(self, a, spot[i] + Vector2(0, -6), HOT if _beat % 4 < 2 else PALE, 4)
				AzaleaMarks.strand(self, spot[i] + Vector2(0, -6), spot[i] + Vector2(18, 6), PALE if _beat % 4 < 2 else HOT, 4)
			A.FLAME, A.SEED, A.BOLT, A.GEYSER: # alvo pequeno: quatro cantos que fecham
				SilverMarks.cast_shadow(self, spot[i], Vector2(r[i], r[i] * 0.75), 0.18 + 0.25 * k)
				for q in 4:
					var v := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(q))
					AzaleaMarks.chevron(self, spot[i] + v * (r[i] * 0.9 + 10.0 * (1.0 - k)) * Vector2(1.0, 0.8), -v, PALE if (i + _beat / 2) % 3 == 0 else HOT, 4.0)
			_:
				SilverMarks.cast_shadow(self, spot[i], Vector2(r[i], r[i] * 0.8) * (0.4 + 0.6 * k), 0.30 + 0.25 * k)
				_teeth(spot[i], Vector2(r[i], r[i] * 0.82), k)


## Raio que corre pela pedra e se perde.
func _crackle(p: Vector2, r: float) -> void:
	for k in 5:
		var v := Vector2.from_angle(TAU * float(k) / 5.0 + float(_beat % 7))
		var mid := p + v * r * 0.55 + v.orthogonal() * r * 0.22
		for pass_ in 2:
			AzaleaMarks.strand(self, p + v * 4.0, mid, INK if pass_ == 0 else SUN[1], 7 if pass_ == 0 else 3)
			AzaleaMarks.strand(self, mid, p + v * r, INK if pass_ == 0 else SUN[2], 6 if pass_ == 0 else 2)


func _draw_paths(t: float) -> void:
	var what := int(_m.get("what"))
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var kind: PackedByteArray = _m.get("shot_kind")
	for i in shot.size():
		var left := when[i] - t
		if left <= 0.0 or left > 1.0:
			continue
		var d := v[i].normalized()
		if what == A.SURF: # cada crista tem a pista dela; o vão fica limpo e com cantos de abrigo
			var run := float((_m.get("shot_run") as PackedFloat32Array)[i])
			var k := float(_beat % 6) * 11.0
			while k < run:
				var q := shot[i] + d * k
				if q.distance_to(_arena.center) < _arena.radius - 40.0:
					AzaleaMarks.chevron(self, q, d, HOT if int(k / 66.0) % 2 == 0 else PALE, 5.0)
				k += 66.0
			continue
		if kind[i] == A.NOTE and left > 0.7:
			continue
		for k in 2:
			AzaleaMarks.chevron(self, shot[i] + d * (26.0 + 26.0 * float(k) + 2.0 * float(_beat % 5)), d, PALE if k == 0 else HOT, 4.0)


func _draw_lines(t: float) -> void:
	var a: PackedVector2Array = _m.get("line_a")
	var b: PackedVector2Array = _m.get("line_b")
	var when: PackedFloat32Array = _m.get("line_t")
	var half := float(_m.get("width")) * 0.5
	var what := int(_m.get("what"))
	for i in a.size():
		var left := when[i] - t
		if left <= 0.0 or left > 1.1:
			continue
		var d := a[i].direction_to(b[i])
		if what == A.TAIL: # rachadura em zigue-zague
			var was := a[i]
			var run := a[i].distance_to(b[i])
			for k in range(1, 9):
				var q := a[i] + d * run * float(k) / 8.0 + d.orthogonal() * (12.0 if k % 2 == 0 else -12.0)
				AzaleaMarks.strand(self, was, q, INK, 12)
				AzaleaMarks.strand(self, was, q, HOT if (k + _beat / 2) % 2 == 0 else PALE, 5)
				was = q
		else:
			_lane(a[i], d, a[i].distance_to(b[i]), half, left < 0.2)


## O caminho da investida, com os cotovelos marcados.
func _draw_route(warn: bool, wide: float) -> void:
	var path: PackedVector2Array = _m.get("path")
	var from := int(_m.get("path_i"))
	for i in range(from, path.size() - 1):
		var d := path[i].direction_to(path[i + 1])
		_lane(path[i], d, path[i].distance_to(path[i + 1]), wide * 0.5, not warn and i == from)
		if i > from:
			_teeth(path[i], Vector2(wide * 0.5, wide * 0.4), 0.0)


# ---------------------------------------------------------------- ar

func _draw_over() -> void:
	var body := _body()
	var what := int(_m.get("what"))
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	var size := float(_m.get("size"))
	if what != A.NONE:
		_draw_falling(t)
		_draw_flying(t)
		_draw_struck(t, what)
	if body == null:
		return
	var bud: PackedVector2Array = _m.get("bud")
	var bud_t: PackedFloat32Array = _m.get("bud_t")
	for i in bud.size():
		_art(_over, (_beat / 3 + i) % 3, 3, bud[i] + Vector2(0, -24), Color(1, 1, 1, minf(1.0, bud_t[i] * 2.0)), 1.6)
	var o := body.global_position
	match what:
		A.REST:
			if t >= tele:
				for k in 3:
					var u := fposmod(_clock * 0.5 + float(k) / 3.0, 1.0)
					_art(_over, 3, 1, o + Vector2(30.0 + 26.0 * u, -60.0 - 60.0 * u), Color(1, 1, 1, 1.0 - u), 0.8 + 0.9 * u)
		A.SOLAR:
			var d: Vector2 = _m.call("beam_dir")
			if t < tele:
				var go := t / tele
				_art(_over, 3 + mini(2, int(go * 3.0)), 3, o + Vector2(0, -66), Color.WHITE, 1.4 + go * 1.2)
				for k in 10: # a luz junta
					var u := fposmod(1.0 - _clock * 0.8 + float(k) * 0.37, 1.0)
					var q := o + Vector2(0, -66) + Vector2.from_angle(float(k) * 2.4) * (26.0 + 80.0 * u)
					_over.draw_rect(Rect2(_snap(q) - Vector2(5, 5), Vector2(10, 10)), INK)
					_over.draw_rect(Rect2(_snap(q) - Vector2(3, 3), Vector2(6, 6)), SUN[1])
			else:
				_ray(at + d * 40.0, at + d * size, float(_m.get("width")), SUN, 1)
				for k in 5: # folhas no feixe
					var u := fposmod(_clock * 1.8 + float(k) / 5.0, 1.0)
					_over.draw_set_transform(_snap(at + d * (60.0 + (size - 100.0) * u) + d.orthogonal() * 12.0 * sin(u * 20.0 + float(k))), d.angle())
					_over.draw_texture_rect_region(SilverTracks.MOVES, Rect2(-28, -28, 56, 56), Rect2(6 * CELL, 2 * CELL, CELL, CELL))
					_over.draw_set_transform(Vector2.ZERO)
		A.SPIN:
			if t >= tele: # casco girando no jato
				for k in 8:
					var v := Vector2.from_angle(float(_beat) * 0.9 + TAU * float(k) / 8.0)
					var q := o + Vector2(0, -14) + v * Vector2(54, 38)
					AzaleaMarks.strand(_over, q, q - v.rotated(1.2) * 24.0, INK, 12)
					AzaleaMarks.strand(_over, q, q - v.rotated(1.2) * 24.0, WATER[k % 2 + 1], 7)
		A.TACKLE:
			if t >= tele:
				_art(_over, 5 + _beat % 2, 4, o + Vector2(0, -18), Color(1, 1, 1, 0.85), 2.6)
				_draw_wake(o)
		A.SWEEP:
			if t >= tele:
				_draw_fire(at, _m.call("beam_dir"), size, float(_m.get("width")))
		A.LOOP:
			if t >= tele:
				_draw_spark_loop(t, tele)
		A.TAIL:
			if t > tele - 0.4 and t < tele + 0.25:
				_art(_over, 7, 4, o + Vector2(0, -40.0 - float(_m.get("lift"))), Color.WHITE, 2.6)
		A.STORM:
			for k in 3:
				_art(_over, 5 + (_beat + k) % 2, 4, o + Vector2(0, -20) + Vector2.from_angle(float(_beat) * 0.35 + TAU * float(k) / 3.0) * Vector2(52, 34), Color.WHITE, 0.9)
			for k in int((_m.get("_c") as Dictionary)["storm_need"]): # placas que faltam
				var q := _snap(o + Vector2(-22 + 44 * k, -112))
				_over.draw_rect(Rect2(q - Vector2(16, 16), Vector2(32, 32)), INK)
				_over.draw_rect(Rect2(q - Vector2(12, 12), Vector2(24, 24)), Color("524664") if k < int(_m.get("need")) else GOLD)
	if int(_m.get("member")) == A.BLASTOISE and what != A.SPIN and float((body as Node).get("taken_k")) < 0.9:
		_draw_shell(o)


## Escudo do casco: gomos escuros em volta do corpo, enquanto ele não está virado.
func _draw_shell(o: Vector2) -> void:
	for k in 3:
		var q := _snap(o + Vector2(-22 + 22 * k, -92))
		_over.draw_rect(Rect2(q - Vector2(9, 9), Vector2(18, 18)), INK)
		_over.draw_rect(Rect2(q - Vector2(7, 7), Vector2(14, 14)), Color("a96e50"))
		_over.draw_rect(Rect2(q - Vector2(7, 7), Vector2(14, 4)), Color("f0c870"))


func _draw_falling(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var kind: PackedByteArray = _m.get("spot_kind")
	var done: PackedByteArray = _m.get("spot_done")
	var stay: PackedFloat32Array = _m.get("spot_stay")
	var r: PackedFloat32Array = _m.get("spot_r")
	var body := _body()
	for i in spot.size():
		var left := when[i] - t
		match kind[i]:
			A.JAW:
				if left < 0.7 and left > -0.3:
					_art(_over, 0 if left > 0.1 else 1 if left > 0.0 else 2, 1, spot[i] + Vector2(0, -8), Color(1, 1, 1, 0.7) if left > 0.1 else Color.WHITE, r[i] / 21.0)
			A.BELLY, A.CRASH, A.STEEL:
				if left <= 0.0 and left > -0.22: # o baque: estilhas de neve em roda, sem clarão
					for k in 10:
						var v := Vector2.from_angle(TAU * float(k) / 10.0) * Vector2(1.0, 0.8)
						_art(_over, 2 if k % 2 == 0 else 7, 0 if k % 2 == 0 else 1, spot[i] + v * r[i] * (0.7 - left * 1.6), Color.WHITE, 1.3 if k % 2 == 0 else 0.9)
			A.SHARD:
				if left <= 0.0 and stay[i] > 0.0:
					_art(_over, mini(4, 2 + int(-left * 18.0)), 2, spot[i] + Vector2(0, -20), Color(1, 1, 1, minf(1.0, stay[i] * 6.0)), 1.9)
			A.SEED:
				if left > 0.0 and left < 0.75 and body != null:
					var u := 1.0 - left / 0.75
					_art(_over, 5, 2, body.global_position.lerp(spot[i], u) + Vector2(0, -30.0 - 110.0 * sin(u * PI)), Color.WHITE, 1.3)
			A.GEYSER:
				if left <= 0.0 and left > -0.4:
					_art(_over, 6 + _beat % 2, 3, spot[i] + Vector2(0, -34), Color.WHITE, 2.1)
			A.FLAME:
				if left <= 0.0 and stay[i] > 0.0:
					_art(_over, (_beat / 2 + i) % 3, 4, spot[i] + Vector2(0, -22), Color.WHITE, 1.6)
			A.BOLT:
				if left <= 0.05 and left > -0.2 and done[i] != 2:
					_bolt(spot[i], i)


## Raio: dois quadros empilhados até sair da tela, e a estrela no pé.
func _bolt(p: Vector2, i: int) -> void:
	for k in range(6, -1, -1):
		_art(_over, 3 + (k + _beat + i) % 2, 4, p + Vector2((8.0 if (k + i) % 2 == 0 else -8.0) * float(mini(k, 1)), -44.0 - 86.0 * float(k)))
	_art(_over, 7, 1, p, Color.WHITE, 1.2)


func _draw_flying(t: float) -> void:
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var kind: PackedByteArray = _m.get("shot_kind")
	for i in shot.size():
		if t < when[i] and kind[i] != A.CLOD: # o bloco já está ali antes de rolar
			continue
		var q := shot[i]
		match kind[i]:
			A.CLOD:
				SilverMarks.cast_shadow(_over, q + Vector2(0, 8), Vector2(18, 8), 0.35)
				_art(_over, i % 2, 0, q - Vector2(0, 5.0 + absf(sin(_clock * 13.0 + float(i))) * 12.0))
			A.ZED:
				_art(_over, 3, 1, q + Vector2(0, -6.0 + 5.0 * sin(_clock * 6.0 + float(i))), Color.WHITE, 1.5)
			A.NOTE:
				_art(_over, 4 + i % 3, 1, q + Vector2(0, -8.0 + 6.0 * sin(_clock * 9.0 + float(i))), Color.WHITE, 1.2)
			A.CREST:
				if q.distance_to(_arena.center) > _arena.radius - 36.0:
					continue
				var face := -1.0 if v[i].x < 0.0 else 1.0
				_over.draw_set_transform(_snap(q) + Vector2(0, -24), 0.0, Vector2(face, 1.0))
				_over.draw_texture_rect_region(SilverTracks.MOVES, Rect2(-48, -48, 96, 96), Rect2(((_beat / 2 + i) % 2) * CELL, 2 * CELL, CELL, CELL))
				_over.draw_set_transform(Vector2.ZERO)


## Chicotes, jatos e rachaduras no instante em que ferem.
func _draw_struck(t: float, what: int) -> void:
	var a: PackedVector2Array = _m.get("line_a")
	var b: PackedVector2Array = _m.get("line_b")
	var when: PackedFloat32Array = _m.get("line_t")
	var secs: PackedFloat32Array = _m.get("line_s")
	for i in a.size():
		var u := (t - when[i]) / secs[i]
		if u < 0.0 or u > (2.0 if what == A.VINES else 1.0):
			continue
		match what:
			A.VINES:
				_vine(a[i], b[i], minf(1.0, u * 2.2) if u < 1.0 else 2.0 - u, i)
			A.JETS:
				_ray(a[i], b[i], float(_m.get("width")), WATER, 0)
				_art(_over, 6 + _beat % 2, 3, b[i] + Vector2(0, -20), Color.WHITE, 1.6)
			A.TAIL:
				var d := a[i].direction_to(b[i])
				for k in 5:
					_art(_over, 7, 1, a[i] + d * a[i].distance_to(b[i]) * (float(k) + 0.5) / 5.0, Color.WHITE, 0.9 + 0.2 * float(k % 2))


## Cipó: um corpo que ondula, com folhas e a ponta em chicote.
func _vine(a: Vector2, b: Vector2, k: float, i: int) -> void:
	var n := a.direction_to(b).orthogonal()
	var steps := 16
	for pass_ in 3:
		var was := a
		for q in range(1, int(float(steps) * k) + 1):
			var u := float(q) / float(steps)
			var p := a.lerp(b, u) + n * sin(u * 9.0 + float(_beat) * 0.8 + float(i)) * 9.0 * (1.0 - u * 0.5)
			var w := 14.0 - 7.0 * u
			AzaleaMarks.strand(_over, was, p, INK if pass_ == 0 else VINE[1] if pass_ == 1 else VINE[2], int(w + 6.0 if pass_ == 0 else w if pass_ == 1 else w * 0.3))
			if pass_ == 1 and q % 3 == 0:
				_over.draw_set_transform(_snap(p + n * (12.0 if q % 2 == 0 else -12.0)), (b - a).angle() + (0.8 if q % 2 == 0 else -0.8))
				_over.draw_texture_rect_region(SilverTracks.MOVES, Rect2(-18, -18, 36, 36), Rect2(6 * CELL, 2 * CELL, CELL, CELL))
				_over.draw_set_transform(Vector2.ZERO)
			was = p


## Coluna de água (0) ou de sol (1): corpo em tons, beira ondulada e listras que correm.
func _ray(a: Vector2, b: Vector2, wide: float, pal: Array[Color], kind: int) -> void:
	var d := a.direction_to(b)
	var n := d.orthogonal()
	var run := a.distance_to(b)
	for pass_ in 3:
		var x := 0.0
		while x < run:
			var wave := 3.0 * float((int(x / 14.0) + _beat) % 3) - 3.0
			var half := wide * 0.5 + wave + (4.0 if pass_ == 0 else 0.0 if pass_ == 1 else -wide * 0.27)
			var q := a + d * x
			AzaleaMarks.strand(_over, q - n * (half - 7.0), q + n * (half - 7.0), INK if pass_ == 0 else pal[1] if pass_ == 1 else pal[2], 14)
			x += 12.0
	for k in 9:
		var u := fposmod(_clock * 2.6 + float(k) * 0.618, 1.0)
		var q := a + d * run * u + n * (wide * 0.32) * sin(float(k) * 2.4)
		AzaleaMarks.strand(_over, q, q + d * 26.0, pal[0] if kind == 0 else Color.WHITE, 4)


## Lança-chamas: labaredas que crescem para a ponta.
func _draw_fire(at: Vector2, d: Vector2, run: float, wide: float) -> void:
	var x := 50.0
	var k := 0
	while x < run:
		var s := wide / 42.0 * (0.7 + 0.55 * x / run)
		var off := d.orthogonal() * sin(float(k) * 1.9 + _clock * 14.0) * 7.0
		_art(_over, (_beat / 2 + k) % 3, 4, at + d * x + off + Vector2(0, -14), Color.WHITE, s)
		x += 27.0
		k += 1


## Rastro do Volt Tackle.
func _draw_wake(o: Vector2) -> void:
	var path: PackedVector2Array = _m.get("path")
	var i := int(_m.get("path_i"))
	for k in range(maxi(0, i - 1), mini(i + 1, path.size() - 1)):
		var to := path[k + 1] if k < i else o
		var was := path[k]
		var n := path[k].direction_to(to).orthogonal()
		for pass_ in 2:
			was = path[k]
			for q in range(1, 9):
				var p := path[k].lerp(to, float(q) / 8.0) + n * (12.0 if (q + _beat) % 2 == 0 else -12.0)
				AzaleaMarks.strand(_over, was, p, INK if pass_ == 0 else SUN[1], 12 if pass_ == 0 else 6)
				was = p


## O laço do Pikachu fechando, em raio; fechado, o raio cai dentro.
func _draw_spark_loop(t: float, tele: float) -> void:
	var u := clampf((t - tele) / (float(_m.get("act")) - 0.35), 0.0, 1.0)
	var n := A.LOOP_N * 2
	var at: Vector2 = _m.get("at")
	for pass_ in 2:
		var was: Vector2 = _m.call("loop_at", 0.0)
		for k in range(1, int(float(n) * u) + 1):
			var q: Vector2 = _m.call("loop_at", float(k) / n)
			q += (q - at).normalized() * (8.0 if (k + _beat) % 2 == 0 else -8.0)
			AzaleaMarks.strand(_over, was, q, INK if pass_ == 0 else SUN[1], 12 if pass_ == 0 else 6)
			was = q
	if u >= 1.0:
		var r := float(_m.get("size"))
		for k in 7:
			_bolt(at + (Vector2.from_angle(TAU * float(k) / 6.0) * r * 0.62 if k < 6 else Vector2.ZERO), k)
