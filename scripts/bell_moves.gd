class_name BellMoves
extends Node2D

## Desenho dos golpes do Ho-Oh (assets/arena/bell/moves.png, tools/paint_bell_arena.py) e das ondas dos sinos na luta. Este nó
## desenha o que está no chão (avisos, montes de cinza, ondas); `_over`, o que sobe. Só lê arena_bell.gd: o que aparece é o que fere.
## O que é do jogador é claro e redondo (BellMarks.wave); o que fere tem beira escura, miolo branco e espinhos ou pétalas em magenta e
## turquesa. Nada clareia a tela.

const ART := preload("res://assets/arena/bell/moves.png")
const C := 64.0
enum { R_FLAME, R_FEATHER, R_FEATHER2, R_ASH }
const SEVEN: Array[Color] = [Color("f0566e"), Color("f7924a"), Color("f9d55a"), Color("7fd06f"), Color("58c8d8"), Color("6f8cf0"), Color("b67be8")]
const INK := Color(0.085, 0.030, 0.110, 0.92)
const PAPER := Color("fffaf0")
const MAG := Color("f07fb8")
const TURQ := Color("77e0d2")
const STEPS := 14.0

var _m: Node
var _arena: GymArena
var _over: Node2D
var _clock := 0.0
var _fr := 0
var _warm_items: Array[RID] = [] ## um ponto quase invisível com cada material dos sinais do corpo (GymMon.sign_materials)
var _warm := 3 ## quadros em que o desenho sai quase invisível, para a placa preparar tudo antes da luta


func setup(mech: Node, arena: GymArena) -> void:
	_m = mech
	_arena = arena
	name = "BellMoves"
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
	# O cartão comum só aquece os sinais do corpo dos locais com estágio de golpes; sem isto, o 1º golpe trava a luta por ~1 s.
	for m in GymMon.sign_materials():
		var it := RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(it, get_canvas_item())
		RenderingServer.canvas_item_set_material(it, m.get_rid())
		RenderingServer.canvas_item_add_texture_rect_region(it, Rect2(arena.center, Vector2(2, 2)), ART.get_rid(), Rect2(0, 0, 2, 2), Color(1, 1, 1, 0.02))
		_warm_items.append(it)


func _exit_tree() -> void:
	_warm_free()


func _warm_free() -> void:
	for it in _warm_items:
		RenderingServer.free_rid(it)
	_warm_items.clear()


func _process(delta: float) -> void:
	_clock += delta
	_fr = int(_clock * STEPS)
	if _warm <= 0 and not _warm_items.is_empty():
		_warm_free()
	queue_redraw()
	_over.queue_redraw()


static func cell(on: CanvasItem, row: int, col: int, at: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(ART, Rect2(BellMarks.snap(at) - Vector2(C, C), Vector2(C, C) * 2.0), Rect2(col * C, row * C, C, C), tint)


## Chama sagrada com o pé em `at`: a lótus inteira, ou a pequena (`big` falso). O mapa usa a pequena nos sinos acesos.
static func flame(on: CanvasItem, at: Vector2, fr: int, a: float, big := false) -> void:
	cell(on, R_FLAME, posmod(fr, 4) + (0 if big else 4), at - Vector2(0, 50), Color(1, 1, 1, a))


func _edge(a: Vector2, b: Vector2, col: Color, w := 4.0) -> void:
	draw_line(a, b, INK, w + 5.0)
	draw_line(a, b, col, w)


func _draw() -> void:
	if _warm > 0:
		_warm -= 1
		draw_texture_rect_region(ART, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, C, C), Color(1, 1, 1, 0.02))
		draw_colored_polygon(PackedVector2Array([_arena.center, _arena.center + Vector2(2, 0), _arena.center + Vector2(0, 2)]), Color(0, 0, 0, 0.02))
		draw_arc(_arena.center, 2.0, 0.0, TAU, 8, Color(0, 0, 0, 0.02), 2.0)
	var chime: BellChime = _m.get("chime")
	_draw_bells(chime)
	var eye := _eye()
	for w in chime.w_at.size():
		BellMarks.wave(self, chime.w_at[w], chime.w_r[w], chime.w_max[w], chime.w_kind[w], chime.w_step[w], eye)
	_draw_lotus()
	var t: float = _m.get("t")
	var tele: float = _m.get("tele")
	match int(_m.get("what")):
		1:
			_draw_feather_warn(t, tele)
		3, 6:
			_draw_flights(t)
		4:
			_draw_toll(t, tele)
		5:
			_draw_ash(t)
		7:
			_draw_road_warn(t, tele)


func _eye() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position() if cam != null else _arena.center


## Cordões entre os sinos vizinhos, acesos na ordem em que a corrente vai correr.
func _draw_bells(ch: BellChime) -> void:
	for i in ch.size():
		for k in range(i + 1, ch.size()):
			var a := ch.foot[i]
			var b := ch.foot[k]
			if a.distance_squared_to(b) > ch.reach * ch.reach:
				continue
			var lit := ch.order[i] > 0 and ch.order[k] > 0 and absi(ch.order[i] - ch.order[k]) == 1
			var d := (b - a).normalized()
			var n := int((a.distance_to(b) - 150.0) / 22.0)
			for q in n + 1:
				var p := BellMarks.snap(a + d * (75.0 + 22.0 * float(q)))
				var on := lit and posmod((_fr / 2) * (1 if ch.order[i] < ch.order[k] else -1) - q, 4) == 0
				draw_rect(Rect2(p - Vector2(5, 3), Vector2(10, 8)), Color(INK, 0.6))
				draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 4)), PAPER if on else (Color("ffd873") if lit else Color("b39a5e")))


## Penas: as faixas de ida em pontos de cor, e, com elas cravadas, a volta até ele.
func _draw_feather_warn(t: float, tele: float) -> void:
	var o: Vector2 = _m.get("fe_o")
	var a: PackedFloat32Array = _m.get("fe_a")
	var at: PackedVector2Array = _m.get("fe_at")
	var st: PackedByteArray = _m.get("fe_st")
	var most: PackedFloat32Array = _m.get("fe_len")
	var body: Vector2 = _m.get("body_at")
	for i in a.size():
		var c := SEVEN[i % 7]
		var from := o
		var to := o + Vector2.from_angle(a[i]) * most[i]
		if t >= tele:
			if st[i] != 1:
				continue
			from = at[i]
			to = body
		var d := (to - from).normalized()
		var whole := from.distance_to(to)
		var q := 50.0
		var k := 0
		while q < whole - 10.0:
			if t >= tele or q / whole < t / tele * 1.25:
				var p := from + d * q
				var nn := Vector2(-d.y, d.x) * 8.0
				# pontas de pena no sentido do voo
				draw_colored_polygon(PackedVector2Array([p + d * 15.0, p + nn * 1.35 - d * 9.0, p - nn * 1.35 - d * 9.0]), INK)
				draw_colored_polygon(PackedVector2Array([p + d * 10.0, p + nn * 0.8 - d * 6.0, p - nn * 0.8 - d * 6.0]), PAPER if (_fr / 2 + 90 - k) % 4 == 0 else c)
			q += 38.0
			k += 1


## Lótus: o botão se abre pétala por pétala no chão; aberta, a queimadura fica do tamanho do que fere.
func _draw_lotus() -> void:
	var at: PackedVector2Array = _m.get("lo_at")
	var when: PackedFloat32Array = _m.get("lo_t")
	var r := 44.0
	for i in at.size():
		if when[i] > 1.4:
			continue
		var k := 1.0 - clampf(when[i] / 1.2, 0.0, 1.0)
		draw_circle(at[i], r, Color(0.13, 0.02, 0.17, 0.30 + 0.30 * k))
		for q in 8:
			var d := Vector2.from_angle(TAU * float(q) / 8.0 + PI / 8.0)
			var n := Vector2(-d.y, d.x) * (6.0 + 9.0 * k)
			var tip := at[i] + d * r
			var mid := at[i] + d * r * 0.55
			var c := PAPER if when[i] > 0.0 and k > float(q) / 8.0 else (MAG if q % 2 else TURQ)
			draw_polyline(PackedVector2Array([at[i] + d * 8.0, mid + n, tip, mid - n, at[i] + d * 8.0]), INK, 8.0)
			draw_polyline(PackedVector2Array([at[i] + d * 8.0, mid + n, tip, mid - n, at[i] + d * 8.0]), c, 3.0)


## Voo: as duas beiras em penas de asa e as setas do rumo; no céu, cada faixa mostra a sua ordem.
func _draw_flights(t: float) -> void:
	var a: PackedVector2Array = _m.get("ln_a")
	var b: PackedVector2Array = _m.get("ln_b")
	var when: PackedFloat32Array = _m.get("ln_t")
	var half := float(_m.get("width")) * 0.5
	var speed: float = _m.get("speed")
	for i in a.size():
		var gone := maxf(0.0, (t - when[i]) * speed)
		var whole := a[i].distance_to(b[i])
		if gone > whole:
			continue
		var d := (b[i] - a[i]).normalized()
		var n := Vector2(-d.y, d.x)
		var near := when[i] - t < 0.45
		var q := gone + 10.0
		var k := int(q / 34.0)
		while q < whole:
			for s: float in [-1.0, 1.0]: # penas de asa viradas para fora: a ponta é o limite
				var p := a[i] + d * q + n * s * half
				_edge(p, p - n * s * 15.0 - d * 17.0, PAPER if near else (MAG if s > 0.0 else TURQ), 5.0 if near else 3.0)
			if k % 2 == 0:
				BurnedMarks.chevron(self, a[i] + d * q, d, PAPER if (_fr / 2 + 90 - k) % 4 == 0 else SEVEN[k / 2 % 7], 13.0)
			q += 34.0
			k += 1
		if a.size() > 1 and gone <= 0.0:
			var at := a[i].lerp(b[i], 0.5) + n * (half + 26.0)
			BellMarks.digit(self, i + 1, at, 7.0, PAPER)


## Carrilhão: cada sino descansado se enche de espinhos; a badalada anda para fora até o traço.
func _draw_toll(t: float, tele: float) -> void:
	var at: PackedVector2Array = _m.get("to_at")
	var most: float = _m.get("reach")
	var r: float = _m.get("to_r")
	for c in at:
		var n := 40
		for q in n: # até onde vai
			var d := Vector2.from_angle(TAU * float(q) / float(n))
			if q % 2 == 0:
				_edge(c + d * (most - 12.0), c + d * most, MAG if t < tele else PAPER, 5.0)
		if t < tele:
			var k := t / tele
			for ring in 3:
				if k > float(ring) * 0.3:
					_thorns(c, 60.0 + 34.0 * float(ring) + 8.0 * fposmod(_clock * 2.0, 1.0), 18, 0.7)
		else:
			_thorns(c, r, maxi(18, int(r / 8.0)), 1.0)


## Coroa de espinhos: a badalada que fere.
func _thorns(c: Vector2, r: float, n: int, a: float) -> void:
	draw_arc(c, r, 0.0, TAU, 44, Color(INK, a), 22.0)
	draw_arc(c, r, 0.0, TAU, 44, Color(MAG, a), 8.0)
	for q in n:
		var d := Vector2.from_angle(TAU * (float(q) + 0.5) / float(n))
		var s := Vector2(-d.y, d.x)
		draw_colored_polygon(PackedVector2Array([c + d * (r - 8.0) + s * 9.0, c + d * (r + 21.0), c + d * (r - 8.0) - s * 9.0]), Color(INK, a))
		draw_colored_polygon(PackedVector2Array([c + d * (r - 4.0) + s * 5.0, c + d * (r + 14.0), c + d * (r - 4.0) - s * 5.0]), Color(PAPER, a))


func _draw_ash(t: float) -> void:
	var at: PackedVector2Array = _m.get("as_at")
	var st: PackedByteArray = _m.get("as_st")
	var up := float(_m.get("tele")) + float(_m.get("beat"))
	for i in at.size():
		if st[i] != 0:
			cell(self, R_ASH, 3 + i, at[i] - Vector2(0, 44), Color(1, 1, 1, 0.85))
			continue
		var k := clampf(t / up, 0.0, 1.0)
		var r := 58.0
		for q in 12: # o relógio que se enche em volta do monte
			var a0 := -PI * 0.5 + TAU * float(q) / 12.0
			draw_arc(at[i], r, a0, a0 + 0.34, 4, INK, 9.0)
			draw_arc(at[i], r, a0, a0 + 0.34, 4, PAPER if float(q) / 12.0 < k else Color("6c6874"), 4.0)
	var be: PackedVector2Array = _m.get("be_at")
	var ba: PackedFloat32Array = _m.get("be_a")
	var bt: PackedFloat32Array = _m.get("be_t")
	var half := float(_m.get("width")) * 0.5
	var far: float = _m.get("reach")
	for i in be.size():
		if st[i] != 2 or bt[i] >= 0.0:
			continue
		var d := Vector2.from_angle(ba[i])
		var n := Vector2(-d.y, d.x) * half
		var c: Color = BurnedBeast.TINT[[0, 2, 1][i]]
		var q := 40.0
		var k := 0
		while q < far:
			var p := be[i] + d * q
			if p.distance_to(_arena.center) > _arena.radius - 40.0:
				break
			_edge(p + n, p + n + d * 14.0, c)
			_edge(p - n, p - n + d * 14.0, c)
			if k % 2 == 0: # pegadas
				for s: float in [-0.4, 0.4]:
					draw_circle(p + n * s + d * 6.0 * signf(s), 8.0, INK)
					draw_circle(p + n * s + d * 6.0 * signf(s), 5.0, PAPER if (_fr / 2 + 60 - k) % 4 == 0 else c)
			q += 30.0
			k += 1


## Caminho do arco-íris: o piso é do bell_floor.gdshader; aqui, as duas beiras e para que lado ele gira.
func _draw_road_warn(t: float, tele: float) -> void:
	var a: float = _m.get("road_a")
	var half: float = _m.get("width")
	var s: float = _m.get("spin")
	var sun: float = 130.0
	var far := _arena.radius - 34.0
	for side: float in [0.0, PI]:
		var d := Vector2.from_angle(a + side)
		var n := Vector2(-d.y, d.x) * half
		for e: float in [-1.0, 1.0]:
			_edge(_arena.center + d * sun + n * e, _arena.center + d * far + n * e, PAPER, 5.0)
		for q in 5: # setas na faixa, no sentido do giro
			var r := 180.0 + 110.0 * float(q)
			var nudge := fposmod(_clock * 1.6, 1.0) * 26.0 - 13.0
			BurnedMarks.chevron(self, _arena.center + d * r + n.normalized() * s * nudge, n.normalized() * s, PAPER, 17.0)
	for q in 16: # o sol no meio, com raios
		var d := Vector2.from_angle(TAU * float(q) / 16.0 + _clock * 0.3)
		var out := sun * (0.55 + 0.45 * clampf(t / tele, 0.0, 1.0))
		_edge(_arena.center + d * (out - 26.0), _arena.center + d * out, MAG if q % 2 else TURQ, 5.0)


# ---------------------------------------------------------------- o que sobe

func _draw_over() -> void:
	if _warm > 0:
		_over.draw_texture_rect_region(ART, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, C, C), Color(1, 1, 1, 0.02))
	var t: float = _m.get("t")
	var at: PackedVector2Array = _m.get("lo_at")
	var when: PackedFloat32Array = _m.get("lo_t")
	var left: PackedFloat32Array = _m.get("lo_left")
	for i in at.size():
		if when[i] <= 0.0:
			var early := when[i] > -0.12
			flame(_over, at[i] + Vector2(0, 14), _fr / 2 + i, 1.0 if left[i] > 0.5 else 0.6, not early)
			if not early:
				for s: float in [-26.0, 26.0]:
					flame(_over, at[i] + Vector2(s, 16), _fr / 2 + i + int(s), 1.0 if left[i] > 0.5 else 0.6)
	match int(_m.get("what")):
		1:
			var fa: PackedFloat32Array = _m.get("fe_a")
			var fp: PackedVector2Array = _m.get("fe_at")
			var fs: PackedByteArray = _m.get("fe_st")
			for i in fa.size():
				if fs[i] == 3 or t < float(_m.get("tele")) * 0.5:
					continue
				var k := posmod(roundi(fa[i] / (TAU / 16.0)), 16)
				var p := fp[i]
				if fs[i] == 1: # cravada, treme
					p += Vector2(float(_fr % 2) * 2.0, 0)
				cell(_over, R_FEATHER + k / 8, k % 8, p, SEVEN[i % 7])
		3, 6:
			_draw_streamers(t)
		5:
			var as_at: PackedVector2Array = _m.get("as_at")
			var st: PackedByteArray = _m.get("as_st")
			for i in as_at.size():
				if st[i] == 0:
					cell(_over, R_ASH, i, as_at[i] - Vector2(0, 44))
					if t > float(_m.get("tele")) + float(_m.get("beat")) - 1.2:
						cell(_over, R_ASH, 6 + (_fr / 3) % 2, as_at[i] - Vector2(0, 104))
	if float(_m.get("dazed")) > 0.0:
		_draw_dazed()
	_draw_numbers(_m.get("chime"))


## Cauda de sete fitas atrás dele em voo.
func _draw_streamers(t: float) -> void:
	var a: PackedVector2Array = _m.get("ln_a")
	var b: PackedVector2Array = _m.get("ln_b")
	var when: PackedFloat32Array = _m.get("ln_t")
	var speed: float = _m.get("speed")
	for i in a.size():
		var q := (t - when[i]) * speed
		var whole := a[i].distance_to(b[i])
		if q <= 0.0 or q > whole + 160.0:
			continue
		var d := (b[i] - a[i]).normalized()
		var n := Vector2(-d.y, d.x)
		for pass_ in 2:
			for c in 7:
				var pts := PackedVector2Array()
				for k in 7:
					var back := clampf(q - 30.0 - 26.0 * float(k), 0.0, whole)
					var wide := 5.0 + float(k) * 0.9
					pts.append(BellMarks.snap(a[i] + d * back + n * ((float(c) - 3.0) * wide + sin(_clock * 9.0 - float(k) * 0.9) * float(k)) - Vector2(0, 34)))
				_over.draw_polyline(pts, INK if pass_ == 0 else SEVEN[c], 10.0 if pass_ == 0 else 5.0)


## Tonto no chão: penas que rodam em volta e a seta de "agora".
func _draw_dazed() -> void:
	var at: Vector2 = _m.get("body_at")
	for q in 5:
		var a := TAU * float(q) / 5.0 + _clock * 1.8
		cell(_over, R_FEATHER + (q * 3 + _fr / 3) % 16 / 8, (q * 3 + _fr / 3) % 8, at + Vector2(cos(a) * 70.0, sin(a) * 24.0 - 96.0), Color(SEVEN[q], 0.9))
	BurnedMarks.chevron(_over, at + Vector2(0, -170.0 + float(_fr % 6) * 2.0), Vector2.DOWN, PAPER, 18.0)


## O número de cada sino na corrente, e o descanso dos que calaram.
func _draw_numbers(ch: BellChime) -> void:
	for i in ch.size():
		var top := ch.foot[i] - Vector2(0, BellMarks.TOP[ch.kind[i]] + 14.0)
		if ch.order[i] > 0 and ch.can(i):
			BellMarks.digit(_over, ch.order[i], top, 6.0, PAPER if ch.order[i] >= 3 or i == ch.near else Color("ffd873"))
		elif ch.state[i] == BellChime.REST:
			var n := 4 - ceili(clampf(ch.left[i] / (ch.rest_s * ch.rest_k), 0.0, 1.0) * 4.0)
			_over.draw_rect(Rect2(BellMarks.snap(top - Vector2(18, 6)), Vector2(38, 12)), Color(INK, 0.8))
			for k in 4:
				_over.draw_rect(Rect2(BellMarks.snap(top - Vector2(16, 4)) + Vector2(k * 9, 0), Vector2(7, 8)), Color("b9b4a4") if k < n else Color("4b4852"))
		if ch.push[i] > 0.0:
			_over.draw_rect(Rect2(BellMarks.snap(ch.foot[i] + Vector2(-34, 40)), Vector2(68, 10)), INK)
			_over.draw_rect(Rect2(BellMarks.snap(ch.foot[i] + Vector2(-32, 42)), Vector2(roundf(32.0 * ch.push[i]) * 2.0, 6)), PAPER)
