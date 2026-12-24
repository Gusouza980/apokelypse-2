class_name BlackthornMoves
extends AzaleaMoves

## Desenho dos golpes da equipe da Clair (plano docs/plans/2026-12-24-johto.md, J12), a partir do estado de arena_blackthorn.gd e da
## folha assets/arena/blackthorn/moves.png (tools/paint_blackthorn.py). O chão e o ar, como nos golpes de Azalea, de onde vêm os dentes
## do aviso e a pista em gomos. Também mostra o elemento do Pokémon (selo), a rachadura e o que falta para derrubar os dois dragões.

const A := preload("res://scripts/arena_blackthorn.gd")
const ART := preload("res://assets/arena/blackthorn/moves.png")
const FIRE: Array[Color] = [Color("dc382c"), Color("ff802e"), Color("ffd45c")]
const ICE := Color("9cecff") ## aviso por cima da lava
const SEA: Array[Color] = [Color("147482"), Color("30a8a6"), Color("8ae0d2")]


func setup(mech: Node, a: GymArena = null) -> void:
	_m = mech
	_arena = a if a != null else mech.get("arena")
	name = "BlackthornMoves"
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
	var s := CELL * k
	on.draw_texture_rect_region(ART, Rect2(_snap(p) - Vector2(s, s) * 0.5, Vector2(s, s)), Rect2(col * CELL, row * CELL, CELL, CELL), tint)


func _tones(el: int) -> Array[Color]:
	return FIRE if el == 0 else SEA


## Cor do aviso em `p`: o vermelho some na lava acesa, então ali ele vira gelo.
func _on(p: Vector2, c: Color) -> Color:
	if c != HOT:
		return c
	var i := int(_m.call("at_pool", p))
	return ICE if i >= 0 and int(_m.get("pools").el[i]) == 0 else c


## Dentes e pista como em Azalea, com a cor de `_on`.
func _teeth(c: Vector2, r: Vector2, k: float) -> void:
	var n := maxi(8, int((r.x + r.y) / 12.0))
	var hot := _on(c, HOT)
	for i in n:
		var a := Vector2.from_angle(TAU * (float(i) + 0.5 * float(_beat / 3 % 2)) / float(n))
		var q := c + a * r
		var next := c + Vector2.from_angle(a.angle() + TAU / float(n)) * r
		AzaleaMarks.strand(self, q, next, INK, 10)
		AzaleaMarks.strand(self, q.lerp(next, 0.3), q.lerp(next, 0.85), hot if i % 2 == 0 else PALE, 4)
		AzaleaMarks.strand(self, q, q - a * (8.0 + 8.0 * k), INK, 10)
		AzaleaMarks.strand(self, q, q - a * (8.0 + 8.0 * k), PALE if i % 2 == 0 else hot, 4)


func _lane(from: Vector2, d: Vector2, run: float, half: float, now: bool) -> void:
	var n := Vector2(-d.y, d.x)
	var k := 0.0
	while k < run - 12.0:
		var lit := int(k / 24.0 - _clock * 12.0) % 3 == 0
		for s: float in [-1.0, 1.0]:
			var a := from + d * k + n * half * s
			AzaleaMarks.strand(self, a, a + d * 12.0, INK, 10)
			AzaleaMarks.strand(self, a, a + d * 12.0, PALE if lit else _on(a, HOT), 4)
		k += 24.0
	k = 40.0
	while k < run:
		AzaleaMarks.chevron(self, from + d * k, d, PALE if now or int(k / 44.0 - _clock * 10.0) % 4 == 0 else _on(from + d * k, HOT), 4.0)
		k += 44.0


## Linha tracejada que anda, entre dois pontos.
func _trace(a: Vector2, b: Vector2, c: Color, k := 1.0) -> void:
	var d := a.direction_to(b)
	var run := a.distance_to(b) * k
	var s := float(_beat % 5) * 4.0
	while s < run:
		var e := minf(run, s + 11.0)
		AzaleaMarks.strand(self, a + d * s, a + d * e, INK, 8)
		AzaleaMarks.strand(self, a + d * s, a + d * e, _on(a + d * s, c), 4)
		s += 20.0


func _draw() -> void:
	var what := int(_m.get("what"))
	if what == A.NONE:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	var go := clampf(t / tele, 0.0, 1.0)
	var wide := float(_m.get("width"))
	_draw_spots(t)
	_draw_paths(t)
	_draw_cuts(t)
	match what:
		A.FLARE:
			if int(_m.get("dash_left")) > 0:
				_lane(_m.get("dash_from"), _m.get("dash_dir"), float(_m.get("dash_free")) + 14.0, wide * 0.5, t >= float(_m.get("dash_t")))
		A.WRAP: # o rastro do oito se desenha antes; os dois laços por dentro ficam livres
			var n := A.WRAP_N
			for k in n:
				if t < tele and float(k) / float(n) < go and (k + _beat / 2) % 3 != 0:
					AzaleaMarks.strand(self, _m.call("wrap_at", float(k) / n), _m.call("wrap_at", float(k + 1) / n), INK, 14)
					AzaleaMarks.strand(self, _m.call("wrap_at", float(k) / n), _m.call("wrap_at", float(k + 1) / n), _on(_m.call("wrap_at", float(k) / n), PALE if k % 3 == 0 else HOT), 6)
			if t < tele:
				for s: float in [-1.0, 1.0]: # abrigo: quatro cantos no miolo de cada laço
					var c := at + Vector2(s * A.WRAP_A * 0.62, 0).rotated(float(_m.get("spin")))
					for q in 4:
						var v := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(q))
						AzaleaMarks.chevron(self, c + v * (22.0 + 3.0 * float(_beat % 4)), -v, Color("c8eecc"), 4.0)
		A.CANNON:
			var d: Vector2 = _m.call("beam_dir")
			if t < tele: # o leque que o feixe vai varrer: começo e fim, com setas no rumo do giro
				var end := d.rotated(signf(float(_m.get("_turn"))) * float(_m.get("size")) * 1.1)
				_trace(at + d * 40.0, at + d * float(_m.get("dash_len")), HOT, go)
				_trace(at + end * 40.0, at + end * float(_m.get("dash_len")), PALE, go)
				for k in 5:
					var v := d.slerp(end, (float((k + _beat / 2) % 5) + 0.5) / 5.0)
					AzaleaMarks.chevron(self, at + v * 200.0, v.rotated(PI * 0.5 * signf(float(_m.get("_turn")))), _on(at + v * 200.0, HOT), 5.0)
		A.TWINS:
			var c: Dictionary = (_m.get("_c") as Dictionary)["twins"]
			if t < tele:
				_teeth(_arena.center, Vector2(60, 46), go)
				for s in 2:
					var v := Vector2.from_angle(float(_m.get("spin")) + PI * float(s))
					_lane(_arena.center + v * float(c["r0"]), v, float(c["r1"]) - float(c["r0"]), wide * 0.5, false)


func _draw_spots(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var r: PackedFloat32Array = _m.get("spot_r")
	var kind: PackedByteArray = _m.get("spot_kind")
	var done: PackedByteArray = _m.get("spot_done")
	for i in spot.size():
		var left := when[i] - t
		if done[i] == 1:
			if left > -0.6 and kind[i] != A.PEARL:
				_art(self, 3 if kind[i] == A.JAW else 6, 0, spot[i], Color(1, 1, 1, 0.9 if left > -0.4 else 0.5)) if kind[i] in [A.JAW, A.METEOR] else _art(self, 3, 2, spot[i], Color(1, 1, 1, 0.8))
			continue
		if left > 1.2:
			continue
		var k := clampf(1.0 - left / 1.2, 0.0, 1.0)
		if kind[i] == A.PEARL: # alvo pequeno: quatro cantos que fecham
			for q in 4:
				var v := Vector2.from_angle(PI * 0.25 + PI * 0.5 * float(q))
				AzaleaMarks.chevron(self, spot[i] + v * (r[i] + 10.0 * (1.0 - k)) * Vector2(1.0, 0.8), -v, _on(spot[i], PALE if (i + _beat / 2) % 3 == 0 else HOT), 4.0)
		else:
			_teeth(spot[i], Vector2(r[i], r[i] * 0.82), k)
			if kind[i] == A.CORE: # labareda que cresce no miolo
				_art(self, _beat / 2 % 3, 2, spot[i] + Vector2(0, -10), Color(1, 1, 1, 0.35 + 0.4 * k), 1.0 + k)


## Aviso do que voa.
func _draw_paths(t: float) -> void:
	var what := int(_m.get("what"))
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	for i in shot.size():
		var left := when[i] - t
		if left <= 0.0 or left > (1.0 if what in [A.TWISTER, A.FINS] else 0.55): # leque denso: só o que está para sair
			continue
		if what == A.TWISTER: # a espiral inteira de cada tufão
			for k in 16:
				if (k + _beat / 2) % 3 != 0:
					var a: Vector2 = _m.call("cyclone", i, 0.12 * float(k))
					var b: Vector2 = _m.call("cyclone", i, 0.12 * float(k) + 0.09)
					AzaleaMarks.strand(self, a, b, INK, 10)
					AzaleaMarks.strand(self, a, b, _on(a, PALE if k % 3 == 0 else HOT), 4)
			continue
		var d := v[i].normalized()
		if what == A.FINS: # a pista de cada barbatana, com a espuma que já corre
			var run := float((_m.get("shot_run") as PackedFloat32Array)[i])
			var k := float(_beat % 6) * 10.0
			while k < run:
				var q := shot[i] + d * k
				if q.distance_to(_arena.center) < _arena.radius - 44.0:
					AzaleaMarks.chevron(self, q, d, _on(q, HOT if int(k / 60.0) % 2 == 0 else PALE), 5.0)
				k += 60.0
			continue
		for k in 3:
			var q := shot[i] + A.foot_of(int((_m.get("shot_kind") as PackedByteArray)[i])) + d * (44.0 + 30.0 * float(k))
			AzaleaMarks.chevron(self, q, d, _on(q, PALE if (_beat / 2 + 4 - k) % 4 == 0 else HOT), 4.0)


func _draw_cuts(t: float) -> void:
	var cut: PackedVector2Array = _m.get("cut")
	var d: PackedVector2Array = _m.get("cut_d")
	var when: PackedFloat32Array = _m.get("cut_t")
	var half := float(_m.get("cut_len")) * 0.5
	for i in cut.size():
		var left := when[i] - t
		if left > 0.0 and left < 0.95: # risco que se abre do meio para as pontas
			var k := 1.0 - left / 0.95
			var a := cut[i] - d[i] * half * k
			var b := cut[i] + d[i] * half * k
			AzaleaMarks.strand(self, a, b, INK, 14)
			for e in 12: # aos pedaços: o risco cruza lava, água e laje
				var q := a.lerp(b, float(e) / 12.0)
				AzaleaMarks.strand(self, q, a.lerp(b, float(e + 1) / 12.0), _on(q, PALE if _beat % 4 == 0 else HOT), 6)
			AzaleaMarks.strand(self, a, b, INK, 2)
		elif left <= 0.0 and left > -0.6: # sulco na laje
			AzaleaMarks.strand(self, cut[i] - d[i] * half, cut[i] + d[i] * half, INK, 10)
			AzaleaMarks.strand(self, cut[i] - d[i] * half * 0.9, cut[i] + d[i] * half * 0.9, FIRE[0], 4)


func _draw_over() -> void:
	var b: Variant = _m.call("battle")
	var body := (b as Node).get("body") as Node2D if b != null else null
	var what := int(_m.get("what"))
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var at: Vector2 = _m.get("at")
	if what != A.NONE:
		_draw_falling(t)
		_draw_flying(t)
	match what:
		A.FLARE:
			if body != null and int(_m.get("dash_left")) > 0 and t >= float(_m.get("dash_t")):
				_wings(body.global_position + Vector2(0, -16), _m.get("dash_dir"), float(_m.get("width")) * 0.5)
		A.CLAWS:
			_draw_slashes(t)
		A.WRAP:
			if t >= tele:
				_draw_serpent(t - tele)
		A.CANNON:
			_draw_cannon(t, tele, at)
		A.TWINS:
			if t >= tele:
				_draw_twins()
	if body != null and body.visible:
		_draw_aura(body)


func _draw_falling(t: float) -> void:
	var spot: PackedVector2Array = _m.get("spot")
	var when: PackedFloat32Array = _m.get("spot_t")
	var kind: PackedByteArray = _m.get("spot_kind")
	var a: PackedFloat32Array = _m.get("spot_a")
	var r: PackedFloat32Array = _m.get("spot_r")
	for i in spot.size():
		var left := when[i] - t
		match kind[i]:
			A.JAW: # a bocarra abre em volta do lugar e fecha na hora do golpe
				if left < 0.55 and left > -0.3:
					var k := r[i] / 24.0
					_art(_over, 0 if left > 0.1 else 1 if left > 0.0 else 2, 0, spot[i] + Vector2(0, -8), Color(1, 1, 1, 0.75) if left > 0.1 else Color.WHITE, k)
			A.PILLAR:
				if left <= 0.0 and left > -0.55:
					_art(_over, (_beat + i) % 3, 2, spot[i] + Vector2(0, -26))
			A.CORE:
				if left <= 0.0 and left > -0.4:
					for q in 5:
						_art(_over, (_beat + q) % 3, 2, spot[i] + Vector2.from_angle(TAU * float(q) / 5.0) * r[i] * 0.55 + Vector2(0, -30), Color.WHITE, 2.4)
			A.PEARL: # quica do alvo anterior até este
				var beat := float(_m.get("beat"))
				if left <= beat and left > 0.0 and t > float(_m.get("tele")) - beat:
					var u := 1.0 - left / beat
					var from := spot[i] - Vector2.from_angle(a[i]) * float(_m.get("size"))
					_art(_over, 3 + _beat % 3, 3, from.lerp(spot[i], u) + Vector2(0, -10.0 - 58.0 * sin(u * PI)))
			A.METEOR:
				if left < 0.36 and left > 0.0:
					_art(_over, 6, 3, spot[i] + Vector2(120.0 * left, -18.0 - 900.0 * left), Color.WHITE, 2.4)
			A.GEYSER:
				if left <= 0.0 and left > -0.5:
					_art(_over, 2 + int(a[i]) * 2 + _beat % 2, 5, spot[i] + Vector2(0, -40), Color.WHITE, 3.0)


func _draw_flying(t: float) -> void:
	var shot: PackedVector2Array = _m.get("shot")
	var v: PackedVector2Array = _m.get("shot_v")
	var when: PackedFloat32Array = _m.get("shot_t")
	var kind: PackedByteArray = _m.get("shot_kind")
	for i in shot.size():
		var q := shot[i]
		if t < when[i]:
			if kind[i] == A.SCALE: # as escamas giram em volta dele e se alinham no rumo
				var k := clampf((when[i] - t) / 0.8, 0.0, 1.0)
				var c: Vector2 = _m.get("at")
				var off := (q - c).rotated(k * 2.4)
				_art(_over, _turn(off), 4, c + off + Vector2(0, -8), Color.WHITE, 1.5)
			continue
		match kind[i]:
			A.FIN:
				if q.distance_to(_arena.center) > _arena.radius - 40.0:
					continue
				var face := -1.0 if v[i].x < 0.0 else 1.0
				_over.draw_set_transform(_snap(q) + Vector2(0, -20), 0.0, Vector2(face, 1.0))
				_over.draw_texture_rect_region(ART, Rect2(-48, -48, 96, 96), Rect2((4 + _beat / 2 % 2) * CELL, 0, CELL, CELL))
				_over.draw_set_transform(Vector2.ZERO)
			A.HEAD:
				_head(0, q, v[i].angle(), 1.6)
			A.CYCLONE:
				_art(_over, 4 + _beat / 2 % 3, 2, q + Vector2(0, -34))
			A.SCALE:
				_art(_over, _turn(v[i]), 4, q + Vector2(0, -8), Color.WHITE, 1.5)


## Asas de fogo do Charizard no rasante: um leque de labaredas de cada lado, varrido para trás.
func _wings(c: Vector2, d: Vector2, half: float) -> void:
	var n := Vector2(-d.y, d.x)
	for pass_ in 3: # contorno, corpo, miolo: cada camada inteira antes da outra
		for s: float in [-1.0, 1.0]:
			for k in 6:
				var root := c + d * (20.0 - 5.0 * float(k)) + n * s * (6.0 + 3.0 * float(k))
				var tip := c + n * s * half * (0.35 + 0.15 * float(k)) - d * (22.0 + 15.0 * float(5 - k) + 5.0 * float((_beat + k) % 3))
				if pass_ == 0:
					AzaleaMarks.strand(_over, root, tip, INK, 16)
				elif pass_ == 1:
					AzaleaMarks.strand(_over, root, tip, FIRE[0] if k % 2 == 0 else FIRE[1], 10)
				else:
					AzaleaMarks.strand(_over, root, root.lerp(tip, 0.6), FIRE[2], 4)
	for k in 3:
		_art(_over, (_beat + k) % 3, 2, c - d * (74.0 + 40.0 * float(k)) + Vector2(0, -8), Color(1, 1, 1, 0.9 - 0.2 * float(k)), 1.6 - 0.3 * float(k))


## Garras: três lâminas curvas que passam de ponta a ponta em 0,14 s.
func _draw_slashes(t: float) -> void:
	var cut: PackedVector2Array = _m.get("cut")
	var d: PackedVector2Array = _m.get("cut_d")
	var when: PackedFloat32Array = _m.get("cut_t")
	var half := float(_m.get("cut_len")) * 0.5
	for i in cut.size():
		var u := (t - when[i] + 0.06) / 0.2
		if u < 0.0 or u > 1.3:
			continue
		var n := Vector2(-d[i].y, d[i].x)
		for pass_ in 3:
			var was := cut[i] - d[i] * half
			for k in range(1, 13):
				var s := float(k) / 12.0
				if s > u * 1.2:
					break
				var q := cut[i] + d[i] * half * (s * 2.0 - 1.0) + n * sin(s * PI) * 8.0
				var w := 4 + int(12.0 * sin(s * PI))
				AzaleaMarks.strand(_over, was, q, INK if pass_ == 0 else FIRE[1] if pass_ == 1 else Color("fff8bc"), w + 6 if pass_ == 0 else w if pass_ == 1 else maxi(2, w / 2 - 2))
				was = q


## Cabeça de dragão de perfil no rumo `a`: espelhada quando olha para oeste, para nunca ficar de ponta-cabeça.
func _head(col: int, p: Vector2, a: float, k := 2.0) -> void:
	var s := CELL * k
	_over.draw_set_transform(_snap(p), a, Vector2(1.0, -1.0 if absf(angle_difference(a, 0.0)) > PI * 0.5 else 1.0))
	_over.draw_texture_rect_region(ART, Rect2(-s * 0.5, -s * 0.5, s, s), Rect2(col * CELL, CELL, CELL, CELL))
	_over.draw_set_transform(Vector2.ZERO)


## O Dragonair de luz corre pelo oito: gomos escamados, com a cabeça na frente.
func _draw_serpent(u: float) -> void:
	var n := 46
	var lead := u * 0.9
	for k in range(n - 1, 0, -1):
		var q: Vector2 = _m.call("wrap_at", lead - float(k) / float(n + 2))
		_art(_over, 0, 3, q + Vector2(0, -8.0 + 2.0 * sin(float(k) * 0.7 + float(_beat))), Color.WHITE, 1.1 + 0.5 * minf(1.0, float(n - k) / 14.0))
	var head: Vector2 = _m.call("wrap_at", lead)
	_head(1, head + Vector2(0, -12), ((_m.call("wrap_at", lead + 0.03) as Vector2) - head).angle())


## O canhão: carrega na boca e sai em coluna, com o desenho do jato do elemento dele.
func _draw_cannon(t: float, tele: float, at: Vector2) -> void:
	var d: Vector2 = _m.call("beam_dir")
	var el := int(_m.get("aura"))
	var c := at + d * 30.0
	if t < tele:
		var k := t / tele
		for q in 6:
			var v := Vector2.from_angle(TAU * float(q) / 6.0 + float(_beat) * 0.3)
			AzaleaMarks.strand(_over, c + v * (64.0 - 44.0 * k), c + v * (76.0 - 44.0 * k), INK, 8)
			AzaleaMarks.strand(_over, c + v * (64.0 - 44.0 * k), c + v * (76.0 - 44.0 * k), _tones(el)[2], 4)
		_head(2 + el, c, d.angle(), 1.0 + k)
		return
	var run := float(_m.get("dash_len"))
	var tall := float(_m.get("width")) + 8.0
	_over.draw_set_transform(at, d.angle())
	var x := 40.0
	while x < run - 60.0:
		_over.draw_texture_rect_region(BlackthornMarks.JETS, Rect2(x, -tall * 0.5, 96, tall), Rect2((3 - _beat % 4) * 64, el * 48, 64, 48))
		x += 96.0
	_over.draw_texture_rect_region(BlackthornMarks.JETS, Rect2(x, -tall * 0.5, 96, tall), Rect2(256 + (_beat % 4) * 64, el * 48, 64, 48))
	_over.draw_set_transform(Vector2.ZERO)


## Dois dragões de lava e de água que saem do meio: gomos que ondulam sobre a linha que fere, e a cabeça na ponta.
func _draw_twins() -> void:
	var c: Dictionary = (_m.get("_c") as Dictionary)["twins"]
	var r0 := float(c["r0"])
	var r1 := float(c["r1"])
	for s in 2:
		var a := float(_m.get("spin")) + PI * float(s)
		var d := Vector2.from_angle(a)
		var n := Vector2(-d.y, d.x)
		for k in 19:
			var u := float(k) / 19.0
			var q := _arena.center + d * lerpf(r0, r1 - 40.0, u) + n * sin(u * 9.0 - float(_beat) * 0.6) * 6.0
			_art(_over, 1 + s, 3, q + Vector2(0, -6), Color.WHITE, 1.75 - 0.3 * u)
		_head(2 + s, _arena.center + d * (r1 - 26.0) + Vector2(0, -10), a, 2.4)
	for k in int(c["need"]): # três encaixes: o que falta para derrubar
		var q := _snap(_arena.center + Vector2(-40 + 40 * k, -132))
		var on := k < int(c["need"]) - int(_m.get("need"))
		_over.draw_rect(Rect2(q - Vector2(16, 16), Vector2(32, 32)), INK)
		_over.draw_rect(Rect2(q - Vector2(12, 12), Vector2(24, 24)), Color("ffd45c") if on else Color("524664"))
		_over.draw_rect(Rect2(q - Vector2(6, 6), Vector2(12, 12)), Color.WHITE if on else INK)


## Selo do elemento acima do Pokémon; pisca com o outro quando vai trocar. Rachadura e película de quem bebeu ao lado.
func _draw_aura(body: Node2D) -> void:
	var el := int(_m.get("aura"))
	var show := 1 - el if bool(_m.call("shifting")) and _beat % 4 < 2 else el
	var c := body.global_position + Vector2(0, -float(body.get("radius")) * 2.2 - 84.0)
	BlackthornMarks.seal(_over, show, c, true, 2.0)
	if float(_m.get("drunk")) > 0.0: # três aros em volta: mais duro
		for k in 12:
			if (k + _beat / 2) % 3 != 0:
				var v := Vector2.from_angle(TAU * float(k) / 12.0)
				var q := body.global_position + Vector2(0, -20) + v * Vector2(48, 40)
				AzaleaMarks.strand(_over, q - v.orthogonal() * 9.0, q + v.orthogonal() * 9.0, INK, 8)
				AzaleaMarks.strand(_over, q - v.orthogonal() * 9.0, q + v.orthogonal() * 9.0, _tones(el)[2], 4)
	if int(_m.get("cracks")) > 0:
		var q := c + Vector2(36, 0)
		for k in 3:
			var a := q + Vector2(-8 + 8 * (k % 2), -18 + 12 * k)
			AzaleaMarks.strand(_over, a, a + Vector2(8 - 16 * (k % 2), 12), INK, 10)
		for k in 3:
			var a := q + Vector2(-8 + 8 * (k % 2), -18 + 12 * k)
			AzaleaMarks.strand(_over, a, a + Vector2(8 - 16 * (k % 2), 12), Color.WHITE, 4)
