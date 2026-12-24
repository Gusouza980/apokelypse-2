class_name WhirlMoves
extends Node2D

## Desenho dos golpes do Lugia (assets/arena/whirl/moves.png e shade.png, tools/paint_whirl_arena.py) e dos sinais dos redemoinhos da
## arena. Este nó desenha o que está no chão (avisos, vulto); `_over`, o que sobe. Só lê arena_whirl.gd: o que aparece é o que fere.
## Cada aviso tem forma própria e beira escura, para ler com muita coisa em cima; nada clareia a tela.

const ART := preload("res://assets/arena/whirl/moves.png")
const SHADE := preload("res://assets/arena/whirl/shade.png")
const SURGE := preload("res://assets/arena/whirl/surge.png") ## a Ressaca de lado, vista de cima (tools/paint_whirl_floor.py)
const SURGE_CELL := Vector2(64, 16)
const SURGE_FRONT := 50.0 ## x da frente do golpe na célula (px de arte), indo para a direita
const C := 64.0
enum { R_AERO, R_AERO2, R_FEATHER, R_FEATHER2, R_BITS, R_CREST, R_TALL }
const INK := Color(0.03, 0.03, 0.08, 0.88)
const PAPER := Color("fbf7e4")
const AIR := Color("a9c4f4")
const SEA := Color("5fc4d8")
const RED := Color("ff6b6b")
const CALM := Color("8ff0c4")
const STEPS := 14.0

var _m: Variant ## arena_whirl.gd
var _arena: GymArena
var _over: Node2D
var _clock := 0.0
var _fr := 0
var _warm := 3 ## quadros em que o atlas sai quase invisível, para a placa preparar tudo antes da luta


func setup(mech: Node, arena: GymArena) -> void:
	_m = mech
	_arena = arena
	name = "WhirlMoves"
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


static func turn16(a: float) -> int:
	return posmod(roundi(a / (TAU / 16.0)), 16)


func _cell(on: CanvasItem, row: int, col: int, p: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(ART, Rect2(snap(p) - Vector2(C, C), Vector2(C, C) * 2.0), Rect2(col * C, row * C, C, C), tint)


func _aimed(on: CanvasItem, row: int, a: float, p: Vector2, tint := Color.WHITE) -> void:
	var k := turn16(a)
	_cell(on, row + k / 8, k % 8, p, tint)


## Peça alta de 64 × 128 com o pé em `p`.
func _tall(on: CanvasItem, col: int, p: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(ART, Rect2(snap(p) - Vector2(C, C * 4.0 - 10.0), Vector2(C, C * 2.0) * 2.0), Rect2(col * C, R_TALL * C, C, C * 2.0), tint)


func _edge(a: Vector2, b: Vector2, col: Color, w := 4.0) -> void:
	draw_line(a, b, INK, w + 4.0)
	draw_line(a, b, col, w)


func _draw() -> void:
	if _warm > 0:
		_warm -= 1
		draw_texture_rect_region(ART, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, C, C), Color(1, 1, 1, 0.02))
		draw_texture_rect_region(SHADE, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, C, C), Color(1, 1, 1, 0.02))
	if not _m.playing():
		return
	for k in 4:
		if _m.open(k):
			WhirlMarks.pull(self, _m.at(k), 116.0, _m.angle, _m.way(), WhirlArt.HUES[_m.symbol(k)], _fr)
	match int(_m.what):
		1:
			_draw_aero_warn()
		2:
			_draw_blade_warn()
		3:
			_draw_dive()
		4:
			_draw_surge_warn()
		5:
			_draw_song_warn()
		6:
			_draw_spout_warn()
		7:
			_draw_eye()


## Aeroblasto: as duas beiras de verdade, com lâminas de ar pequenas marchando; se um redemoinho o engole, o trecho de volta aparece
## também, tracejado, da saída até o Lugia.
func _draw_aero_warn() -> void:
	if _m.t >= _m.tele:
		return
	var locked: bool = _m.t >= _m.tele - _m.lock_s
	for i in _m.from.size():
		var a: Vector2 = _m.from[i]
		var off: Vector2 = _m.goal[i] - a
		var len_ := off.length()
		var d := off / maxf(1.0, len_)
		var n := Vector2(-d.y, d.x) * float(_m.width) * 0.5
		var col := AIR if i == 0 else CALM
		var q := 40.0
		while q < len_ - 6.0:
			var e := minf(q + (24.0 if locked else 13.0), len_)
			_edge(a + d * q + n, a + d * e + n, col)
			_edge(a + d * q - n, a + d * e - n, col)
			q += 28.0
		q = 62.0
		var j := 0
		while q < len_ - 14.0:
			_crescent(a + d * q, d.angle(), PAPER if (_fr / 2 + 99 - j) % 4 == 0 else col)
			j += 1
			q += 46.0


## Lâmina de ar: dois arcos encaixados.
func _crescent(p: Vector2, a: float, col: Color) -> void:
	var o := p - Vector2.from_angle(a) * 12.0
	draw_arc(o, 17.0, a - 0.95, a + 0.95, 7, INK, 9.0)
	draw_arc(o, 17.0, a - 0.95, a + 0.95, 7, col, 4.0)


## Penas: o rumo de cada uma, com o traço que afina e a pena deitada no fim.
func _draw_blade_warn() -> void:
	for i in _m.blade_a.size():
		var left: float = _m.blade_t[i] - _m.t
		if left <= 0.0 or left > _m.tele:
			continue
		var d := Vector2.from_angle(_m.blade_a[i])
		var k := 1.0 - left / float(_m.tele)
		for q in 7:
			if float(q) / 7.0 > k:
				break
			var a: Vector2 = _m.blade_o + d * (74.0 + 62.0 * q)
			_edge(a, a + d * (34.0 - 3.0 * q), PAPER if (_fr / 2 + 70 - q) % 4 == 0 else AIR, 5.0 if q < 4 else 3.0)


## Mergulho: a água abre onde ele entra; o vulto persegue; parado, a coroa de setas aperta. Num redemoinho, o vulto gira nele.
func _draw_dive() -> void:
	var p: Vector2 = _m.shade
	if _m.t < _m.tele:
		var r := 34.0 + 54.0 * float(_m.t / _m.tele)
		for q in 9:
			var b := TAU * float(q) / 9.0 + _clock
			draw_arc(p + Vector2.from_angle(b) * r, 13.0, b - 1.2, b + 1.2, 6, INK, 8.0)
			draw_arc(p + Vector2.from_angle(b) * r, 13.0, b - 1.2, b + 1.2, 6, SEA, 4.0)
		return
	if not _m.under:
		return
	var k := turn16(_m.shade_a) + (16 if _fr / 4 % 2 == 1 else 0)
	draw_texture_rect_region(SHADE, Rect2(snap(p) - Vector2(96, 96), Vector2(192, 192)), Rect2(k % 8 * 96, k / 8 * 96, 96, 96))
	if _m.caught >= 0:
		WhirlMarks.crest_ring(self, p, 92.0, CALM, 1.0)
		return
	var locked: bool = _m.land_t - _m.t < float(_m._c["dive_lock_s"])
	var r2: float = _m.width
	draw_arc(p, r2, 0.0, TAU, 36, INK, 9.0)
	for q in 16:
		var a0 := TAU * float(q) / 16.0 + (0.0 if locked else _clock * 0.8)
		draw_arc(p, r2, a0, a0 + (0.36 if locked else 0.2), 5, PAPER if locked else RED, 5.0)
	for q in 4:
		var d := Vector2.from_angle(TAU * float(q) / 4.0 + PI * 0.25)
		BurnedMarks.chevron(self, p + d * (r2 + 26.0 - 20.0 * fposmod(_clock * 2.0, 1.0)), -d, PAPER if locked else RED, 14.0)


## Ressaca: cristas pequenas marcham no rumo da parede; a abertura e as faixas calmas ficam limpas, entre dois traços verdes.
func _draw_surge_warn() -> void:
	for i in _m.wall_a.size():
		var left: float = _m.wall_t[i] - _m.t
		if left > float(_m.tele) or _m.wall_front(i) > float(_arena.radius):
			continue
		var d := Vector2.from_angle(_m.wall_a[i])
		var n := Vector2(-d.y, d.x)
		var front := maxf(-_arena.radius, _m.wall_front(i))
		var g: float = _m.wall_g[i]
		for side: float in [-1.0, 1.0]: # as duas beiras da abertura, até onde a parede ainda vai passar
			var s := g + side * float(_m.width) * 0.5
			var half := sqrt(maxf(0.0, pow(_arena.radius - 30.0, 2.0) - s * s))
			var q := maxf(-half, front)
			while q < half:
				_edge(_arena.center + d * q + n * s, _arena.center + d * minf(q + 26.0, half) + n * s, CALM, 4.0)
				q += 44.0
		for q in range(0, 5): # setas na abertura
			var along := front + 90.0 + 150.0 * float(q) + fposmod(_clock * 60.0, 150.0)
			var p := _arena.center + d * along + n * g
			if p.distance_to(_arena.center) < _arena.radius - 60.0:
				BurnedMarks.chevron(self, p, d, CALM, 13.0)
		for k in 4: # a faixa calma atrás de cada redemoinho
			var c: Vector2 = _m.at(k)
			if (c - _arena.center).dot(d) < front:
				continue
			for q in 3:
				var p := c + d * (150.0 + 74.0 * float(q))
				if p.distance_to(_arena.center) < _arena.radius - 50.0:
					BurnedMarks.chevron(self, p, d, PAPER if (_fr / 2 + 30 - q) % 4 == 0 else CALM, 11.0)
		if left > 0.0:
			var s := -_arena.radius + 40.0
			while s < _arena.radius - 30.0:
				if absf(s - g) > float(_m.width) * 0.5 + 16.0:
					var half := sqrt(maxf(0.0, pow(_arena.radius - 40.0, 2.0) - s * s))
					var p := _arena.center + n * s + d * (-half + 30.0 + 120.0 * (1.0 - left / float(_m.tele)))
					_crescent(p, d.angle(), PAPER if (_fr / 2 + int(s)) % 4 == 0 else SEA)
				s += 62.0


## Canto: cinco corredores saem dele, por onde a voz não passa; o corredor da onda seguinte aparece mais fino.
func _draw_song_warn() -> void:
	var shown := 0
	for i in _m.ring_t.size():
		if _m.t > _m.ring_t[i] + 0.5 or _m.ring_t[i] - _m.t > float(_m.tele) or shown >= 2:
			continue
		for g in 5:
			var a: float = _m.ring_a[i] + TAU * float(g) / 5.0
			if shown == 0: # as beiras do corredor, abrindo
				for side: float in [-1.0, 1.0]:
					var e := Vector2.from_angle(a + side * float(_m.width))
					for q in 11:
						var r := 80.0 + 48.0 * float(q)
						if (_m.song_o + e * (r + 22.0)).distance_to(_arena.center) < _arena.radius - 40.0:
							_edge(_m.song_o + e * r, _m.song_o + e * (r + 22.0), CALM, 3.0)
			for q in 6:
				var p: Vector2 = _m.song_o + Vector2.from_angle(a) * (110.0 + 84.0 * float(q))
				if p.distance_to(_arena.center) < _arena.radius - 50.0:
					if shown == 0:
						BurnedMarks.chevron(self, p, Vector2.from_angle(a), PAPER if (_fr / 2 + 60 - q) % 4 == 0 else CALM, 12.0)
					else:
						draw_rect(Rect2(snap(p) - Vector2(5, 5), Vector2(10, 10)), INK)
						draw_rect(Rect2(snap(p) - Vector2(3, 3), Vector2(6, 6)), CALM)
		shown += 1


## Trombas: onde nascem e o caminho dos próximos 1,3 s, em setas.
func _draw_spout_warn() -> void:
	var now := maxf(float(_m.t), float(_m.tele))
	for i in _m.spout_a.size():
		for q in range(1, 6):
			var when := now + 0.26 * float(q)
			if when > float(_m.tele) + float(_m.life):
				break
			var a: Vector2 = _m.spout_at(i, when)
			var b: Vector2 = _m.spout_at(i, when + 0.1)
			BurnedMarks.chevron(self, a, (b - a).normalized(), PAPER if (_fr / 2 + 40 - q) % 4 == 0 else SEA, 12.0)
		var p: Vector2 = _m.spout_at(i, now)
		var r := float(_m.width) * 0.5
		draw_arc(p, r, 0.0, TAU, 20, INK, 9.0)
		for q in 5:
			var a0 := _clock * 5.0 * float(_m.spin) + TAU * float(q) / 5.0
			draw_arc(p, r, a0, a0 + 0.8, 5, PAPER, 5.0)


## Olho da Tempestade: riscos de vento giram no disco todo; só os olhos ficam limpos, com setas que chamam para dentro.
func _draw_eye() -> void:
	var k: float = clampf(_m.t / _m.tele, 0.0, 1.0)
	var c := _arena.center
	for ring in 9:
		var r := 90.0 + 84.0 * float(ring)
		var n := 4 + ring * 2
		for q in n:
			var a := TAU * float(q) / float(n) + _clock * (0.5 + 1.5 * k) * (1.0 if ring % 2 == 0 else 0.86) + float(ring) * 0.7
			var span := (0.16 + 0.40 * k) * 6.0 / float(n)
			var p := c + Vector2.from_angle(a + span * 0.5) * r
			var near := false
			for e: Vector2 in _m.eye:
				near = near or p.distance_to(e) < float(_m.width) + r * span * 0.5 + 8.0
			if near:
				continue
			draw_arc(c, r, a, a + span, 8, INK, 10.0)
			draw_arc(c, r, a, a + span, 8, RED if (ring + q + _fr / 3) % 3 == 0 and k > 0.4 else AIR, 5.0)
	for e: Vector2 in _m.eye:
		draw_circle(e, float(_m.width), Color(0.05, 0.20, 0.24, 0.6))
		draw_arc(e, float(_m.width), 0.0, TAU, 40, INK, 11.0)
		draw_arc(e, float(_m.width), 0.0, TAU, 40, CALM, 5.0)
		WhirlArt.emblem(self, 6, e, 6.0, PAPER)
		for q in 6:
			var d := Vector2.from_angle(TAU * float(q) / 6.0)
			BurnedMarks.chevron(self, e + d * (float(_m.width) + 40.0 - 22.0 * fposmod(_clock * 1.7, 1.0)), -d, CALM, 14.0)


# ---------------------------------------------------------------- o que sobe

func _draw_over() -> void:
	if _warm > 0:
		_over.draw_texture_rect_region(ART, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, C, C), Color(1, 1, 1, 0.02))
		_over.draw_texture_rect_region(SURGE, Rect2(_arena.center, Vector2(2, 2)), Rect2(0, 0, 16, 16), Color(1, 1, 1, 0.02))
	if not _m.playing():
		return
	for k in 4:
		var s: int = _m.symbol(k)
		var next := s
		var c: Vector2 = _m.at(k)
		WhirlArt.emblem(_over, next, c + Vector2(0, -6 - (2 if _fr % 10 < 5 else 0)), 6.0, WhirlArt.HUES[s] if _m.open(k) else Color("8d87a8"))
		if _m.feather >= 0 and _m.feather_at == k:
			var a: float = _m.angle * 0.6
			_cell(_over, R_CREST, 4 + int(_m.feather), c + Vector2(cos(a) * 74.0, sin(a) * 52.0 - 40.0))
	var t: float = _m.t
	match int(_m.what):
		1:
			if t >= _m.tele:
				_draw_aero()
		2:
			for i in _m.blade_a.size():
				var run: float = (t - _m.blade_t[i]) * _m.speed
				if run >= 0.0 and run < _m.reach:
					var p: Vector2 = _m.blade_at(i)
					_over.draw_circle(p + Vector2(0, 14), 9.0, Color(0, 0, 0, 0.3))
					_aimed(_over, R_FEATHER, _m.blade_a[i], p)
		3:
			var since := t - float(_m.land_t)
			if since >= 0.0 and _m.caught < 0:
				_tall(_over, 4 + clampi(int(since / 0.11), 0, 3), _m.shade)
		4:
			_draw_walls()
		5:
			_draw_song()
		6:
			if t >= _m.tele and t < _m.tele + _m.life:
				for i in _m.spout_a.size():
					_tall(_over, posmod(_fr / 2 * int(_m.spin), 4), _m.spout_at(i, t) + Vector2(0, 14))
		7:
			if t >= _m.tele:
				_draw_gale()
	if _m.riding >= 0: # o vulto de quem viaja por baixo d'água
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			WhirlMarks.crest_ring(_over, player.global_position, 26.0, PAPER, 1.0)
	if _m.fx_t < 0.9:
		_draw_release()
	if _m.dizzy > 0.0:
		_draw_dizzy()


func _draw_aero() -> void:
	var run := fposmod(_clock * 900.0, 34.0)
	for i in range(_m.from.size() - 1, -1, -1):
		var a: Vector2 = _m.from[i]
		var off: Vector2 = _m.goal[i] - a
		var len_ := off.length()
		var d := off / maxf(1.0, len_)
		var n := int((len_ - 40.0) / 34.0)
		for q in n + 1:
			var along := 40.0 + run + 34.0 * float(q)
			if along < len_:
				_aimed(_over, R_AERO, d.angle(), a + d * along - Vector2(0, 10))
		if i == 0 and _m.gulp >= 0:
			WhirlMarks.crest_ring(_over, _m.goal[0], 60.0 - fposmod(_clock * 90.0, 40.0), PAPER, 1.0) # engolido
		else:
			_cell(_over, R_BITS, _fr % 4, _m.goal[i] - Vector2(0, 10))


## A parede. Para o norte ou para o sul: cristas lado a lado, abertas onde ela não passa. De lado: a onda vista de cima, com a espuma
## da crista na frente, as faixas da água atrás e a esteira que some; cada trecho de 32 px só existe onde ela fere, e as pontas afinam.
func _draw_walls() -> void:
	for i in _m.wall_a.size():
		if _m.t < _m.wall_t[i]:
			continue
		var front: float = _m.wall_front(i)
		if front > _arena.radius:
			continue
		var d := Vector2.from_angle(_m.wall_a[i])
		var n := Vector2(-d.y, d.x)
		if n.y < 0.0 or (n.y == 0.0 and n.x < 0.0):
			n = -n # de trás (norte) para a frente
		var flip := 1.0 if n.is_equal_approx(Vector2(-d.y, d.x)) else -1.0
		if absf(d.x) > 0.5:
			_draw_side_wave(i, front, d, n, flip)
			continue
		var step := 52.0
		var s := -_arena.radius
		while s <= _arena.radius:
			var p := _arena.center + d * front + n * s
			if p.distance_to(_arena.center) < _arena.radius - 26.0 and _m.wall_solid(i, (s + step * 0.4) * flip, front) and _m.wall_solid(i, (s - step * 0.4) * flip, front):
				_cell(_over, R_CREST, (_fr / 2 + int(s / step) + 40) % 4, p - Vector2(0, 34))
			s += step


func _side_solid(i: int, s: float, front: float, d: Vector2, n: Vector2, flip: float) -> bool:
	return (_arena.center + d * front + n * s).distance_to(_arena.center) < _arena.radius - 26.0 and _m.wall_solid(i, (s + 12.0) * flip, front) and _m.wall_solid(i, (s - 12.0) * flip, front)


func _draw_side_wave(i: int, front: float, d: Vector2, n: Vector2, flip: float) -> void:
	var right := d.x > 0.0
	var base := 0.0 if right else 96.0
	var f := float(_fr / 2 % 4) * SURGE_CELL.x
	var s := -_arena.radius
	var k := 0
	while s <= _arena.radius:
		if _side_solid(i, s, front, d, n, flip):
			var row := (k * 7 + k / 3) % 4
			if not _side_solid(i, s - 32.0, front, d, n, flip):
				row = 4
			elif not _side_solid(i, s + 32.0, front, d, n, flip):
				row = 5
			var p := snap(_arena.center + d * front + n * s)
			var x0 := p.x - SURGE_FRONT * 2.0 if right else p.x - (SURGE_CELL.x - SURGE_FRONT) * 2.0
			_over.draw_texture_rect_region(SURGE, Rect2(x0, p.y - 16.0, SURGE_CELL.x * 2.0, SURGE_CELL.y * 2.0), Rect2(f, base + float(row) * SURGE_CELL.y, SURGE_CELL.x, SURGE_CELL.y))
		s += 32.0
		k += 1


## A voz: anel de meias-luas dobradas, com notas; nas aberturas, nada.
func _draw_song() -> void:
	for i in _m.ring_t.size():
		if _m.t < _m.ring_t[i]:
			continue
		var r: float = _m.ring_r(i)
		if r > _m.reach:
			continue
		var n := maxi(20, int(TAU * r / 40.0))
		for q in n:
			var a := TAU * float(q) / float(n)
			if _m.ring_gap(i, a) < float(_m.width) + 12.0 / r:
				continue
			var d := Vector2.from_angle(a)
			var p: Vector2 = _m.song_o + d * r
			if p.distance_to(_arena.center) > _arena.radius - 20.0:
				continue
			if q % 6 == 3:
				_cell(_over, R_BITS, 4 + (q / 6 + i) % 2, p - Vector2(0, 8))
				continue
			for w in 2:
				var o := p - d * (14.0 + 9.0 * float(w))
				_over.draw_arc(o, 18.0, a - 1.05, a + 1.05, 6, INK, 11.0)
				_over.draw_arc(o, 18.0, a - 1.05, a + 1.05, 6, PAPER if w == 0 else AIR, 6.0)


## A tempestade passa: lâminas de ar em roda por todo o disco, menos nos olhos.
func _draw_gale() -> void:
	var since: float = _m.t - _m.tele
	var c := _arena.center
	for ring in 8:
		var r := 110.0 + 92.0 * float(ring)
		var n := 5 + ring * 4
		for q in n:
			var a := TAU * float(q) / float(n) + since * 5.0 + float(ring)
			var p := c + Vector2.from_angle(a) * r
			var near := false
			for e: Vector2 in _m.eye:
				near = near or p.distance_to(e) < float(_m.width) + 34.0
			if not near:
				_aimed(_over, R_AERO, a + PI * 0.5, p, Color(1, 1, 1, 1.0 if since < 0.35 else 0.5))


## A pena solta: o sinal dela cai sobre o Lugia, em três traços.
func _draw_release() -> void:
	var u: float = _m.fx_t / 0.9
	var p: Vector2 = _m.body_at
	var k: int = _m.fx_k
	for q in 6:
		var d := Vector2.from_angle(TAU * float(q) / 6.0 + float(k))
		WhirlMarks.sign_of(_over, k, p + d * lerpf(150.0, 52.0, minf(1.0, u * 2.0)) - Vector2(0, 30), 4.0, Color(WhirlTide.FEATHER_HUES[k], 1.0 - maxf(0.0, u - 0.6) * 2.0))
	WhirlMarks.sign_of(_over, k, p - Vector2(0, 150.0 - 90.0 * minf(1.0, u * 2.5)), 8.0, WhirlTide.FEATHER_HUES[k])


## Tonto: gotas que giram em volta dele.
func _draw_dizzy() -> void:
	for q in 8:
		var a := TAU * float(q) / 8.0 + _clock * 3.0
		var p := snap(_m.body_at + Vector2(cos(a) * 66.0, sin(a) * 26.0 - 20.0))
		_over.draw_rect(Rect2(p - Vector2(5, 5), Vector2(10, 10)), INK)
		_over.draw_rect(Rect2(p - Vector2(3, 3), Vector2(6, 6)), PAPER if q % 2 else SEA)
