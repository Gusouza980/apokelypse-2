class_name AlphSwarm
extends Node2D

## Desenho da arena do Enxame (Ruínas de Alph, J3): as 26 letras e o núcleo, num `_draw` só, e os avisos no chão, noutro. As
## letras não são nós nem têm lógica: arrays de posição, altura e destino, com o destino tirado do golpe em curso (arena_alph.gd,
## de quem só lê o estado). Tudo em blocos de 2 px.

const N := 26
const CORE := preload("res://assets/arena/alph/core.png")
const GAZE := preload("res://assets/arena/alph/gaze.png") ## OLHO: o olho grande e os pequenos, projetados no chão
const EYE := Vector2(128, 80)
const WINK := Vector2(28, 20)
const SCATTER := 44.0 ## Exposto: px entre as voltas da espiral em que as letras caem
const LIFT := 26.0 ## px entre o chão e o núcleo
const CLEAR: Array[Color] = [Color("0f1f46"), Color("8fdcff"), Color("eafcff")] ## passagem livre
const HOT: Array[Color] = [Color("1c1030"), Color("7c46c0"), Color("ff8ad8"), Color("ffe8ff")] ## perigo

var _m: Node
var _arena: GymArena
var _floor: Node2D
var _at := PackedVector2Array()
var _z := PackedFloat32Array()
var _goal := PackedVector2Array()
var _goal_z := PackedFloat32Array()
var _snap := PackedByteArray() ## 1: a letra é o perigo; fica exatamente no destino
var _core := Vector2.ZERO
var _clock := 0.0
var _beat := 0
var _hp := 0.0
var _flash := 0.0
var _here := false
var _down := false


func setup(mechanic: Node, a: GymArena) -> void:
	_m = mechanic
	_arena = a
	name = "AlphSwarm"
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	z_as_relative = false
	z_index = 3
	a.floor_material().set_shader_parameter("art", preload("res://assets/arena/alph/crest.png"))
	_at.resize(N)
	_z.resize(N)
	_goal.resize(N)
	_goal_z.resize(N)
	_snap.resize(N)
	_at.fill(a.center + Vector2(0, -160))
	_floor = Node2D.new()
	_floor.name = "AlphFloor"
	_floor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_floor.z_as_relative = false
	_floor.z_index = -2
	_floor.draw.connect(_draw_floor)
	add_child(_floor)


func _physics_process(delta: float) -> void:
	_clock += delta
	_beat = int(_clock * 12.0)
	var b: Node = _m.call("battle")
	_here = b != null
	if b != null:
		var body := b.get("body") as Node2D
		_core = body.global_position
		var hp := float(body.get("hp"))
		_flash = 0.07 if hp < _hp else maxf(0.0, _flash - delta)
		_hp = hp
		_down = bool((b.get("brain") as Node).call("exposed"))
	_goals()
	var k := 1.0 - exp(-delta * (5.0 if _down else 9.0))
	for i in N:
		if _snap[i] == 1:
			_at[i] = _goal[i]
			_z[i] = _goal_z[i]
		else:
			_at[i] = _at[i].lerp(_goal[i], k)
			_z[i] = lerpf(_z[i], _goal_z[i], k)
	queue_redraw()
	_floor.queue_redraw()


# ---------------------------------------------------------------- formações

func _goals() -> void:
	_snap.fill(0)
	var spin := _clock * (0.5 if float(_m.get("slowed")) > 0.0 else 1.3)
	for i in N: # enxame solto: duas rodas em sentidos opostos em volta do núcleo
		var inner := i % 3 == 0
		var a := spin * (1.0 if inner else -0.62) + TAU * float(i) / float(N) * (3.0 if inner else 1.5)
		var r := (50.0 if inner else 84.0) + sin(_clock * 2.0 + i * 1.7) * 6.0
		_goal[i] = _core + Vector2(cos(a) * r, sin(a) * r * 0.72)
		_goal_z[i] = LIFT + sin(_clock * 3.1 + i) * 5.0
	if _down: # espalhadas e tontas: espiral do girassol em volta do núcleo, que nunca amontoa; fora do piso, pula o lugar
		var n := 6
		var lim := _arena.radius - ArenaGrid.RING - 40.0
		for i in N:
			var at := _core
			while n < 160:
				at = _core + Vector2.from_angle(float(n) * 2.39996) * SCATTER * sqrt(float(n) + 0.5)
				n += 1
				if at.distance_squared_to(_arena.center) < lim * lim:
					break
			_goal[i] = at
			_goal_z[i] = 4.0 + 3.0 * sin(_clock * 9.0 + i * 2.0)
		return
	var word := int(_m.get("word"))
	if word == 0:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var spot: PackedVector2Array = _m.get("spot")
	var from: Vector2 = _m.get("from")
	var dir: Vector2 = _m.get("dir")
	match word:
		1: # RAIO: duas colunas de letras na boca de cada faixa
			var to: PackedVector2Array = _m.get("spot_to")
			for i in N:
				var lane := i % spot.size()
				var d := (to[lane] - spot[lane]).normalized()
				var n := Vector2(-d.y, d.x) * (float(_m.get("size")) * 0.5 + 16.0)
				var row := i / spot.size()
				_goal[i] = spot[lane] + d * (float(row / 2) * 38.0 - 10.0) + n * (1.0 if row % 2 == 0 else -1.0)
				_goal_z[i] = 10.0
		2: # ANEL: a roda é feita das letras, menos na abertura
			var gap := float(_m.get("gap"))
			var mid := float(_m.call("gap_now"))
			var r := maxf(20.0, float(_m.call("ring_r")))
			for i in N:
				var a := mid + gap + (TAU - gap * 2.0) * float(i) / float(N - 1)
				_goal[i] = from + Vector2.from_angle(a) * r
				_goal_z[i] = 6.0
				_snap[i] = 1 if t >= tele else 0
		3: # CHUVA: cada letra paira sobre a sombra dela e despenca
			var hit: PackedFloat32Array = _m.get("hit_t")
			for i in mini(N, spot.size()):
				_goal[i] = spot[i]
				var wait := hit[i] - t
				_goal_z[i] = 150.0 if wait > 0.16 else maxf(0.0, wait / 0.16 * 150.0)
				_snap[i] = 1 if wait < 0.16 else 0
		4: # ONDA: as letras vão na crista do primeiro círculo
			if t < tele:
				for i in N:
					var a := TAU * float(i) / float(N)
					_goal[i] = from + Vector2.from_angle(a) * (40.0 + 10.0 * sin(_clock * 14.0))
			else:
				var n := int(_m.get("count"))
				for i in N:
					var w := i % n
					var r := float(_m.call("wave_r", w))
					if r < 0.0 or r > _arena.radius * 1.2:
						continue
					var j := i / n
					var gap := float(_m.get("gap"))
					var per := ceili(float(N) / float(n))
					var u := (float(j) + 0.5) / float(per) * 3.0
					_goal[i] = from + Vector2.from_angle(float(_m.call("wave_gap", w, int(u))) + gap + (TAU / 3.0 - gap * 2.0) * fposmod(u, 1.0)) * r
					_goal_z[i] = 10.0
					_snap[i] = 1 if r > 90.0 else 0
		5: # MURO
			var n := Vector2(-dir.y, dir.x)
			var hole := float(_m.get("gap"))
			var mid := float(_m.get("gap_at"))
			var line := from + dir * float(_m.call("wall_run"))
			var reach := _arena.radius - 30.0
			var span := reach * 2.0 - hole
			for i in N:
				var u := -reach + span * (float(i) + 0.5) / float(N)
				if u > mid - hole * 0.5:
					u += hole
				_goal[i] = line + n * u
				_goal_z[i] = 6.0
				_snap[i] = 1 if t >= tele else 0
		6: # OLHO: 16 letras são as pálpebras do núcleo, que se abrem no aviso; as outras, os cílios
			var open := 0.25 + 0.75 * clampf(t / tele * 1.6, 0.0, 1.0)
			if bool(_m.call("locked")):
				open = 0.8
			for i in N:
				var lash := i >= 16
				var a := TAU * (float(i - 16) + 0.5) / 10.0 if lash else TAU * float(i) / 16.0
				_goal[i] = from + (Vector2(cos(a) * 214.0, sin(a) * 138.0 * open) if lash else Vector2(cos(a) * 150.0, sin(a) * 92.0 * open))
				_goal_z[i] = LIFT
		7: # FIM: três letras escrevem, as outras giram no alto
			var on := int(_m.get("curse")) >= 0
			for i in N:
				var a := _clock * 2.2 + TAU * float(i) / float(N)
				_goal[i] = _core + Vector2(cos(a) * 130.0, sin(a) * 90.0)
				_goal_z[i] = 70.0
			if on:
				for k in 3:
					var i := AlphGlyphs.index_of("FIM"[k])
					_goal[i] = spot[k]
					_goal_z[i] = 74.0


# ---------------------------------------------------------------- corpo do enxame

func _draw() -> void:
	if not _here:
		return
	for i in N:
		AlphGlyphs.letter(self, i, AlphGlyphs.SHADOW, (_at[i] * 0.5).round() * 2.0 + Vector2(4, 8), 1.0 if _z[i] > 60.0 else 1.5, Color(1, 1, 1, 0.38))
	var word := int(_m.get("word"))
	var frame := 0
	if _down:
		frame = 2
	elif word == 6 and bool(_m.call("locked")):
		frame = 1
	elif _beat % 40 < 2:
		frame = 3
	var c := (_core * 0.5).round() * 2.0
	for y in range(-5, 6): # sombra do núcleo
		var w := roundf(sqrt(1.0 - (y / 5.5) ** 2) * 17.0) * 2.0
		draw_rect(Rect2(c + Vector2(-w, 10 + y * 2), Vector2(w * 2.0, 2)), Color(0.05, 0.02, 0.06, 0.5))
	var lift := 8.0 if _down else LIFT + roundf(sin(_clock * 2.4) * 2.0) * 2.0
	var tint := Color(3, 3, 3) if _flash > 0.0 else Color.WHITE
	draw_texture_rect_region(CORE, Rect2(c + Vector2(-64, -64 - lift), Vector2(128, 128)), Rect2(frame * 64, 0, 64, 64), tint)
	if _down: # setas para o núcleo: bata agora
		for k in 4:
			var d := Vector2.from_angle(PI * 0.25 + k * PI * 0.5)
			var tip := c + Vector2(0, -lift) + d * (62.0 + float(_beat % 4) * 4.0)
			_chevron(self, tip, -d, Color("2a1a18"), Color("ffd68c"))
	var hot := word != 0 and float(_m.get("t")) >= float(_m.get("tele"))
	for i in N:
		var row := AlphGlyphs.ALIVE
		if _down or (_beat + i * 11) % 47 < 2:
			row = AlphGlyphs.BLINK
		elif word in [2, 5] and _snap[i] == 1:
			row = AlphGlyphs.EMBER
		elif word == 3 and _z[i] < 100.0 or word == 4 and hot and _snap[i] == 1:
			row = AlphGlyphs.EMBER
		AlphGlyphs.letter(self, i, row, ((_at[i] - Vector2(0, _z[i])) * 0.5).round() * 2.0, 2.0)
	if word == 7 and int(_m.get("curse")) < 0:
		var spot: PackedVector2Array = _m.get("spot")
		var hit: PackedFloat32Array = _m.get("hit_t")
		for k in spot.size():
			var wait := hit[k] - float(_m.get("t"))
			if wait > 0.0 and wait < 0.4:
				AlphMarks.block(self, spot[k] - Vector2(0, roundf(wait / 0.4 * 130.0) * 4.0))
	var next := int(_m.call("next_slab"))
	if next >= 0:
		AlphGlyphs.beacon(self, _m.call("slab", next), AlphGlyphs.index_of(AlphLayout.LETTERS[next]), AlphGlyphs.LIT, AlphGlyphs.INK, AlphGlyphs.BLUE[2], _clock)


# ---------------------------------------------------------------- chão

func _draw_floor() -> void:
	var next := int(_m.call("next_slab"))
	var dim := Color(0.70, 0.66, 0.70) if bool(_m.call("asleep")) else Color(1.02, 1.02, 1.08)
	for k in AlphLayout.SLABS:
		var at: Vector2 = _m.call("slab", k)
		var n := AlphGlyphs.index_of(AlphLayout.LETTERS[k])
		if bool(_m.call("is_lit", k)) or k == next:
			AlphGlyphs.slab(_floor, AlphGlyphs.STONE_LIT, 0, at)
			AlphGlyphs.letter(_floor, n, AlphGlyphs.CARVED if k == next and (_beat / 3) % 2 == 0 else AlphGlyphs.LIT, at)
		else:
			AlphGlyphs.slab(_floor, k % 3, 1, at, dim)
			AlphGlyphs.letter(_floor, n, AlphGlyphs.CARVED, at, 2.0, dim)
		if k == next:
			AlphGlyphs.frame(_floor, at, 58.0, AlphGlyphs.INK, AlphGlyphs.BLUE[2], _beat / 2)
	var word := int(_m.get("word"))
	if word == 0 or not _here:
		return
	var t := float(_m.get("t"))
	var tele := float(_m.get("tele"))
	var warn := clampf(t / tele, 0.0, 1.0)
	var spot: PackedVector2Array = _m.get("spot")
	var hit: PackedFloat32Array = _m.get("hit_t")
	var from: Vector2 = _m.get("from")
	var dir: Vector2 = _m.get("dir")
	var size := float(_m.get("size"))
	match word:
		1:
			var to: PackedVector2Array = _m.get("spot_to")
			var secs := float((_m.get("_c") as Dictionary)["raio_s"])
			for k in spot.size():
				if t < hit[k] + secs:
					_lane(spot[k], to[k], size, t - hit[k], secs, k)
		2:
			_ring_marks(from, warn)
		3:
			for k in spot.size():
				if t < hit[k]:
					AlphMarks.shadow(_floor, spot[k], size, clampf(1.0 - (hit[k] - t) / tele, 0.0, 1.0), _beat)
				else: # a marca carimbada fica, apagada: não fere
					AlphGlyphs.letter(_floor, k % N, AlphGlyphs.SHADOW, spot[k], 2.0, Color(1, 1, 1, clampf(1.0 - (t - hit[k]) / 1.2, 0.0, 0.6)))
		4:
			_waves(from, size, warn, t >= tele)
		5:
			_wall_marks(from, dir)
		6:
			_cone(from, dir, t, tele)
		7:
			if int(_m.get("curse")) >= 0:
				for k in 3:
					var done := k < int(_m.get("curse_n"))
					if done:
						AlphGlyphs.slab(_floor, AlphGlyphs.STONE_EMBER, 0, spot[k])
					AlphGlyphs.letter(_floor, AlphGlyphs.index_of("FIM"[k]), AlphGlyphs.EMBER if done else AlphGlyphs.SHADOW, spot[k], 2.0, Color.WHITE if done else Color(1, 1, 1, 0.5))
					AlphGlyphs.frame(_floor, spot[k], 58.0 if done else 46.0, AlphGlyphs.INK, AlphGlyphs.EMBERS[3 if done else 1], _beat / 2)
			else:
				for k in spot.size():
					if t < hit[k]:
						AlphMarks.shadow(_floor, spot[k], size, clampf(1.0 - (hit[k] - t) / 1.2, 0.0, 1.0), _beat)


## Bloco alinhado à malha de 2 px.
func _px(at: Vector2, s: float, c: Color) -> void:
	_floor.draw_rect(Rect2(((at - Vector2(s, s) * 0.5) * 0.5).round() * 2.0, Vector2(s, s)), c)


func _chevron(on: CanvasItem, at: Vector2, d: Vector2, ink: Color, light: Color) -> void:
	var n := Vector2(-d.y, d.x)
	for e in range(-4, 5):
		on.draw_rect(Rect2(((at + n * e * 4.0 - d * absf(e) * 4.0) * 0.5).round() * 2.0 - Vector2(4, 4), Vector2(10, 10)), ink)
	for e in range(-4, 5):
		on.draw_rect(Rect2(((at + n * e * 4.0 - d * absf(e) * 4.0) * 0.5).round() * 2.0 - Vector2(2, 2), Vector2(6, 6)), light)


## Faixa do RAIO: no aviso, bordas tracejadas que se fecham e setas correndo; no golpe, o feixe com o miolo branco e as beiras
## serrilhadas. `s`: s desde o golpe (negativo no aviso).
func _lane(a: Vector2, b: Vector2, wide: float, s: float, secs: float, k: int) -> void:
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	var far := a.distance_to(b)
	if s < 0.0:
		_floor.draw_colored_polygon(PackedVector2Array([a + n * wide * 0.5, b + n * wide * 0.5, b - n * wide * 0.5, a - n * wide * 0.5]), Color(HOT[0], 0.42))
		var q := 0.0
		while q < far:
			if posmod(int(q / 14.0) - _beat, 4) != 0:
				for side in [-0.5, 0.5]:
					_px(a + d * q + n * wide * side, 8.0, HOT[0])
					_px(a + d * q + n * wide * side, 4.0, HOT[2])
			q += 14.0
		q = 60.0 + fposmod(_clock * 150.0, 90.0)
		while q < far - 20.0:
			_chevron(_floor, a + d * q, d, HOT[0], HOT[3 if s > -0.25 else 2])
			q += 90.0
		return
	var fade := 1.0 - s / secs
	var q := 0.0
	while q < far:
		var jag := 6.0 * float((int(q / 10.0) + _beat + k) % 3)
		var w := (wide + jag) * (0.55 + 0.45 * fade)
		_slice(a + d * q, d, n, w, HOT[1])
		_slice(a + d * q, d, n, w * 0.68, HOT[2])
		_slice(a + d * q, d, n, w * 0.34, HOT[3])
		q += 10.0


func _slice(at: Vector2, d: Vector2, n: Vector2, w: float, c: Color) -> void:
	_floor.draw_colored_polygon(PackedVector2Array([at + n * w * 0.5, at + d * 11.0 + n * w * 0.5, at + d * 11.0 - n * w * 0.5, at - n * w * 0.5]), c)


## ANEL: por onde a roda passa (círculos finos), e a saída em azul, com setas para fora.
func _ring_marks(c: Vector2, warn: float) -> void:
	var r := maxf(24.0, float(_m.call("ring_r")))
	var gap := float(_m.get("gap"))
	var mid := float(_m.call("gap_now"))
	var steps := int(TAU * r / 14.0)
	for i in steps:
		var a := TAU * float(i) / float(steps)
		if absf(angle_difference(a, mid)) < gap:
			continue
		var at := c + Vector2.from_angle(a) * r
		_px(at, 16.0, Color(HOT[0], 0.7))
		if (i + _beat) % 3 != 0 or warn >= 1.0:
			_px(at, 8.0, HOT[2])
	if warn < 1.0 or r > 90.0:
		for k in 3:
			for side in [-0.5, 0.0, 0.5]:
				_chevron(_floor, c + Vector2.from_angle(mid + gap * side) * (r - 34.0 + float(k) * 26.0 + float(_beat % 3) * 4.0), Vector2.from_angle(mid), CLEAR[0], CLEAR[1 + (k + _beat) % 2])
	for k in 8: # rumo do fechamento
		var a := TAU * float(k) / 8.0
		if absf(angle_difference(a, mid)) > gap + 0.2 and r > 80.0:
			_chevron(_floor, c + Vector2.from_angle(a) * (r - 40.0), -Vector2.from_angle(a), HOT[0], HOT[2])


## ONDA: no aviso, os arcos piscam em volta do núcleo já com as aberturas; no golpe, cada círculo partido com crista clara.
func _waves(c: Vector2, wide: float, warn: float, out: bool) -> void:
	var gap := float(_m.get("gap"))
	for w in int(_m.get("count")):
		var r := float(_m.call("wave_r", w)) if out else 90.0 + w * 34.0
		if r < 0.0 or r > _arena.radius * 1.25:
			continue
		if not out and warn < float(w) * 0.25:
			continue
		var steps := int(TAU * r / 12.0)
		for i in steps:
			var a := TAU * float(i) / float(steps)
			var open := false
			for j in 3:
				open = open or absf(angle_difference(a, float(_m.call("wave_gap", w, j)))) < gap
			var at := c + Vector2.from_angle(a) * r
			if open or at.distance_to(_arena.center) > _arena.radius - 26.0:
				continue
			if out:
				_px(at, wide, HOT[1])
				_px(at + Vector2.from_angle(a) * wide * 0.2, wide * 0.55, HOT[2])
				_px(at + Vector2.from_angle(a) * wide * 0.36, 6.0, HOT[3])
			elif (i + _beat) % 3 != 0:
				_px(at, 12.0, Color(HOT[0], 0.8))
				_px(at, 6.0, HOT[2])
		for j in 3:
			var a := float(_m.call("wave_gap", w, j))
			if (c + Vector2.from_angle(a) * r).distance_to(_arena.center) < _arena.radius - 40.0:
				_chevron(_floor, c + Vector2.from_angle(a) * r, -Vector2.from_angle(a), CLEAR[0], CLEAR[1 + _beat % 2])


## MURO: a linha da parede, setas no rumo dela e o corredor livre em azul, de ponta a ponta.
func _wall_marks(from: Vector2, dir: Vector2) -> void:
	var n := Vector2(-dir.y, dir.x)
	var hole := float(_m.get("gap"))
	var mid := float(_m.get("gap_at"))
	var run := float(_m.call("wall_run"))
	var reach := _arena.radius - 30.0
	var full := reach * 2.0
	var u := -reach
	while u < reach: # a faixa que fere, sob as letras
		if absf(u - mid) > hole * 0.5:
			var at := from + dir * run + n * u
			if at.distance_to(_arena.center) < _arena.radius + 10.0:
				_px(at, float(_m.get("size")), Color(HOT[1], 0.75))
				_px(at - dir * 14.0, 10.0, HOT[2])
				if int(u / 16.0) % 5 == 0:
					_chevron(_floor, at + dir * (46.0 + float(_beat % 4) * 5.0), dir, HOT[0], HOT[2])
		u += 16.0
	if float(_m.get("t")) < float(_m.get("tele")): # aviso: setas correm por todo o chão que a parede vai varrer
		for i in range(-4, 5):
			for j in range(-4, 5):
				var at := _arena.center + n * float(i) * 104.0 + dir * (float(j) * 104.0 + fposmod(_clock * 120.0, 104.0))
				if absf((at - _arena.center).dot(n) - mid) > hole * 0.5 + 24.0 and at.distance_to(_arena.center) < _arena.radius - 40.0:
					_chevron(_floor, at, dir, HOT[0], HOT[2])
	var q := run + 20.0
	while q < full: # corredor
		var at := from + dir * q + n * mid
		if at.distance_to(_arena.center) < _arena.radius - 30.0:
			for side in [-0.5, 0.5]:
				_px(at + n * hole * side, 12.0, CLEAR[0])
				_px(at + n * hole * side, 6.0, CLEAR[1])
			if posmod(int(q / 28.0) + _beat / 2, 3) == 0:
				_chevron(_floor, at, -dir, CLEAR[0], CLEAR[2])
		q += 28.0


## OLHO: o olhar do núcleo projetado no chão, recortado pelos obeliscos. No aviso, o olho grande abre a pálpebra e os pequenos
## acordam em onda, do núcleo para fora; travado, a borda clareia; no golpe, a pupila vira fenda e o olhar corre em listras.
func _cone(from: Vector2, dir: Vector2, t: float, tele: float) -> void:
	var ray: PackedFloat32Array = _m.get("ray")
	var half := float(_m.get("half"))
	var fire := t >= tele
	var lock := bool(_m.call("locked"))
	var warn := clampf(t / (tele * 0.75), 0.0, 1.0)
	var last := ray.size() - 1
	var pts := PackedVector2Array([from])
	for i in ray.size():
		pts.append(from + dir.rotated(float(_m.call("ray_angle", i))) * ray[i])
	_floor.draw_colored_polygon(pts, Color(HOT[0], 0.34)) # só penumbra: quem desenha o olhar são as peças abaixo
	if fire:
		for i in range(2, last, 4):
			_gaze_strip(from, dir.rotated(float(_m.call("ray_angle", i))), ray[i], i)
	# Olhos pequenos, em filas alternadas.
	var big := from + dir * 372.0
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var row := 0
	var q := 118.0
	while q < 600.0:
		var n := maxi(1, floori(q * half * 2.0 / 82.0))
		for k in n:
			var a := half * 2.0 * ((float(k) + (0.5 if row % 2 == 0 else 0.32)) / float(n) - 0.5)
			var at := from + dir.rotated(a) * q
			if absf(at.x - big.x) < 146.0 and absf(at.y - big.y) < 88.0 or not _seen(at, from, dir, half, ray, 34.0):
				continue
			var wake := clampf((warn * 1.5 - q / 900.0) * 3.0, 0.0, 1.0)
			var frame := 3 if fire else int(wake * 2.0)
			if not fire and (_beat + row * 7 + k * 13) % 31 < 2:
				frame = 0
			var c := (at * 0.5).round() * 2.0
			_floor.draw_texture_rect_region(GAZE, Rect2(c - WINK, WINK * 2.0), Rect2(Vector2(frame * WINK.x, EYE.y), WINK))
			if frame > 0: # a pupila segue o jogador
				var look := (player.global_position - at).limit_length(4.0) if player != null else Vector2.ZERO
				_px(c + look, 6.0, HOT[0])
		q += 64.0
		row += 1
	_big_eye(big, 4 if fire else mini(3, int(warn * 4.0)), from, dir, half, ray)
	# Borda: é ela que diz até onde fere.
	for i in ray.size():
		var d := dir.rotated(float(_m.call("ray_angle", i)))
		if i == 0 or i == last:
			var u := 30.0
			while u < ray[i]:
				_px(from + d * u, 10.0, HOT[0])
				_px(from + d * u, 6.0, HOT[3 if lock else 2])
				u += 16.0
		if i < last: # o fim de cada raio ligado ao seguinte, também na quina do abrigo
			var a := from + d * ray[i]
			var b := from + dir.rotated(float(_m.call("ray_angle", i + 1))) * ray[i + 1]
			var steps := maxi(1, int(a.distance_to(b) / 16.0))
			for s in steps:
				_px(a.lerp(b, float(s) / float(steps)), 10.0, HOT[0])
				_px(a.lerp(b, float(s) / float(steps)), 6.0, HOT[3 if lock else 2])


## `at`, com folga `room`, está dentro do cone e deste lado dos obeliscos.
func _seen(at: Vector2, from: Vector2, dir: Vector2, half: float, ray: PackedFloat32Array, room: float) -> bool:
	var off := at - from
	var r := off.length()
	var a := dir.angle_to(off)
	var spare := room / maxf(r, 1.0)
	if absf(a) + spare > half:
		return false
	for side in [-spare, 0.0, spare]:
		var i := clampi(roundi(((a + side) / half + 1.0) * 0.5 * float(ray.size() - 1)), 0, ray.size() - 1)
		if r + room > ray[i]:
			return false
	return true


## Uma listra do olhar: traços que correm para fora, com vão entre eles, afinados na cauda e mais largos longe do núcleo. Uma
## camada por vez (contorno, corpo, miolo), para os blocos de um traço se fundirem.
func _gaze_strip(from: Vector2, d: Vector2, far: float, k: int) -> void:
	for layer in 3:
		var q := 84.0
		while q < far - 8.0:
			var phase := posmod(int(q / 6.0) - _beat * 3 + k * 5, 16) # 0 na cauda, 10 na ponta
			if phase < 11:
				var w := roundf((3.0 + q * 0.016) * minf(1.0, 0.35 + phase * 0.13)) * 2.0
				match layer:
					0:
						_px(from + d * q, w + 4.0, HOT[0])
					1:
						_px(from + d * q, w, HOT[1])
					2:
						if phase > 3 and phase < 10:
							_px(from + d * q, maxf(2.0, roundf(w * 0.25) * 2.0), HOT[3 if phase > 7 else 2])
			q += 6.0


## O olho grande, em pedaços de 8 px: os que passam da borda ou caem no abrigo de um obelisco não saem.
func _big_eye(at: Vector2, frame: int, from: Vector2, dir: Vector2, half: float, ray: PackedFloat32Array) -> void:
	var top := ((at - EYE) * 0.5).round() * 2.0
	for y in int(EYE.y / 4.0):
		for x in int(EYE.x / 4.0):
			var p := top + Vector2(x * 8, y * 8)
			if _seen(p + Vector2(4, 4), from, dir, half, ray, 6.0):
				_floor.draw_texture_rect_region(GAZE, Rect2(p, Vector2(8, 8)), Rect2(frame * EYE.x + x * 4, y * 4, 4, 4))
