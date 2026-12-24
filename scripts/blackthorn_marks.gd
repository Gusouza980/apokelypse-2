class_name BlackthornMarks
extends Node2D

## Marcas da toca (dois nós para tudo). No chão: os selos do meio-fio (triângulo de chama, disco de gota), a laje de cada estátua e o
## jato. Por cima da horda: no aviso da troca, o selo do elemento que vem salta em volta da bacia; a crista de cada dragão banhado e a
## linha do tiro dele; o rolo de brasa ou de espuma no pé de quem está dentro de uma bacia. Serve ao salão (BlackthornTide) e à arena
## (arena_blackthorn.gd): cada parte só aparece se quem manda tiver o estado dela.

const INK := Color(0.11, 0.071, 0.149, 0.92)
const PALE := Color("fff6d8")
const GLYPHS := preload("res://assets/maps/blackthorn_glyphs.png")
const JETS := preload("res://assets/maps/blackthorn_jets.png")
const Pools := preload("res://scripts/blackthorn_pools.gd")
const HOT: Array[Color] = [Color("ff802e"), Color("8ae0d2")]
const STEPS := 12.0
const FEET := 24 ## rolos no pé por quadro

var _w: Node
var _p: BlackthornPools
var _s: BlackthornStatues
var _rims: Array[PackedVector2Array]
var _over: Node2D
var _clock := 0.0
var _beat := -1


func setup(owner_: Node) -> void:
	_w = owner_
	_p = owner_.get("pools")
	_s = owner_.get("statues")
	_rims = owner_.get("rims")
	name = "BlackthornMarks"
	z_as_relative = false
	z_index = -2
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over = Node2D.new()
	_over.name = "Over"
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_over.z_as_relative = false
	_over.z_index = 3
	_over.draw.connect(_draw_over)
	add_child(_over)


func _process(delta: float) -> void:
	_clock += delta
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	queue_redraw()
	_over.queue_redraw()


func _eye() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player.global_position if player != null else Vector2.ZERO


static func _seen(at: Vector2, eye: Vector2) -> bool:
	return absf(at.x - eye.x) < 700.0 and absf(at.y - eye.y) < 440.0


static func _snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


## Selo do elemento com o meio em `at`: aceso ou de pedra.
static func seal(on: CanvasItem, el: int, at: Vector2, lit: bool, k := 2.0) -> void:
	on.draw_texture_rect_region(GLYPHS, Rect2(_snap(at) - Vector2(12, 12) * k, Vector2(24, 24) * k), Rect2(el * 24 + (0 if lit else 48), 0, 24, 24))


func _draw() -> void:
	if not bool(_w.call("playing")):
		return
	var eye := _eye()
	for i in _rims.size():
		for q in _rims[i]:
			if _seen(q, eye):
				seal(self, int(_p.el[i]) if _p.phase[i] != Pools.FLIP else 1 - int(_p.el[i]), q, _p.phase[i] == Pools.HOLD or (_p.phase[i] == Pools.WARN and _beat % 4 < 2), 1.5)
	for s in _s.at.size():
		if not _seen(_s.plate[s], eye):
			continue
		var ready := _s.ready(s)
		var st := 2 if _s.on == s else 1 if ready else 0
		draw_texture_rect_region(GLYPHS, Rect2(_snap(_s.plate[s]) - Vector2(40, 28), Vector2(80, 56)), Rect2(st * 40, 24, 40, 28))
		if ready and bool(_wants(s)): # três setas apontam a laje que resolve
			for k in 3:
				OlivineMarks.chevron(self, _s.plate[s] + Vector2(0, -34.0 - 18.0 * float(k)), Vector2.DOWN, PALE if (_beat / 2 + k) % 3 == 0 else HOT[_p.el[_s.pool[s]]], 12.0)
	for s in _s.at.size():
		if _s.t[s] >= 0.0:
			_draw_jet(s)


## A estátua `s` é a que resolve agora? (o ninho da vez; na arena, o elemento certo)
func _wants(s: int) -> bool:
	return _w.has_method("wants") and bool(_w.call("wants", s))


## O jato no chão: gomos animados, com a cabeça na ponta que avança.
func _draw_jet(s: int) -> void:
	var d := _s.dir[s]
	var from := _s.at[s] + d * _s.mouth
	var el := int(_s.jet[s])
	var span := _s.span(s)
	if span.x >= span.y:
		return
	draw_set_transform(from, d.angle())
	var x := maxf(span.x, 70.0) if d.y < -0.5 else span.x # de costas, o jato sai de trás da cabeça
	if x >= span.y:
		draw_set_transform(Vector2.ZERO)
		return
	var head := minf(100.0, span.y - x)
	while x < span.y - head - 1.0:
		var w := minf(128.0, span.y - head - x)
		draw_texture_rect_region(JETS, Rect2(x, -48, w, 96), Rect2((3 - _beat % 4) * 64, el * 48, w * 0.5, 48))
		x += 128.0
	draw_texture_rect_region(JETS, Rect2(span.y - head, -48, 128, 96), Rect2(256 + (_beat % 4) * 64, el * 48, 64, 48))
	draw_set_transform(Vector2.ZERO)


func _draw_over() -> void:
	if not bool(_w.call("playing")):
		return
	var eye := _eye()
	for s in _s.at.size():
		if _s.t[s] >= 0.0 and _seen(_s.at[s], eye):
			_draw_mouth(s)
	for i in _rims.size():
		if _p.phase[i] != Pools.WARN:
			continue
		var next := 1 - int(_p.el[i])
		var u := 1.0 - _p.left[i] / _p.warn
		for k in range(0, _rims[i].size(), 2): # o selo do que vem, a cada duas pedras, saltando
			var q := _rims[i][k]
			if _seen(q, eye):
				seal(_over, next, q + Vector2(0, -22.0 - 8.0 * float((_beat / 2 + k) % 2)), (_beat / 2) % 2 == 0 or u > 0.66, 1.5)
	_draw_feet(eye)
	if "charge_h" in _w:
		_draw_charges()


## Puxando o ar: riscos que entram na boca. Cuspindo: a bica que desce da boca até o chão.
func _draw_mouth(s: int) -> void:
	var d := _s.dir[s]
	if d.y < -0.5: # de costas: a cabeça tapa
		return
	var high := Vector2(40.0 * d.x, -58.0) if absf(d.x) > 0.5 else Vector2(0, -34)
	if "mouth_at" in _w:
		high = _w.call("mouth_at", s)
	var c := _s.at[s] + high
	var el := int(_s.jet[s])
	if _s.t[s] < _s.inhale:
		for k in 6:
			var v := Vector2.from_angle(d.angle() + (float(k) - 2.5) * 0.32)
			var r := 26.0 + 46.0 * (1.0 - _s.t[s] / _s.inhale) + 6.0 * float((k + _beat) % 3)
			AzaleaMarks.strand(_over, c + v * r, c + v * (r + 14.0), INK, 8)
			AzaleaMarks.strand(_over, c + v * r, c + v * (r + 14.0), HOT[el], 4)
		return
	if _s.t[s] > _s.inhale + _s.blow:
		return
	# A bica: três gomos do próprio jato, que engrossam da boca até o chão.
	var end := _s.at[s] + d * (_s.mouth + 30.0)
	var was := c
	for k in range(1, 4):
		var u := float(k) / 3.0
		var q := c.lerp(end, u) + Vector2(0, -14.0 * sin(u * PI))
		var w := 34.0 + 20.0 * float(k)
		_over.draw_set_transform(was, was.angle_to_point(q))
		_over.draw_texture_rect_region(JETS, Rect2(-6, -w * 0.5, was.distance_to(q) + 12.0, w), Rect2((3 - (_beat + k) % 4) * 64, el * 48, 32, 48))
		was = q
	_over.draw_set_transform(Vector2.ZERO)


## Brasa ou espuma no pé: jogador, chefes e a horda que a última fatia achou dentro de uma bacia.
func _draw_feet(eye: Vector2) -> void:
	_foot(eye)
	for body in Combat.enemy_nodes():
		if body.visible:
			_foot(body.global_position)
	if not "wet" in _w:
		return
	var horde := get_tree().get_first_node_in_group("horde") as HordeSystem
	if horde == null:
		return
	var own: PackedInt32Array = _w.get("own")
	var wet: PackedByteArray = _w.get("wet")
	var bath: PackedFloat32Array = _w.get("bath_t")
	var bath_el: PackedByteArray = _w.get("bath_el")
	var now := float(_w.get("now"))
	var drawn := 0
	for i in horde.count:
		var slot := horde.handle[i] & HordeSystem.SLOT_MASK
		if own[slot] != horde.handle[i] or not _seen(horde.pos[i], eye):
			continue
		if wet[slot] > 0 and drawn < FEET and _p.live(wet[slot] - 1):
			drawn += 1
			_roll(horde.pos[i], int(_p.el[wet[slot] - 1]), i)
		if bath[slot] > now:
			seal(_over, int(bath_el[slot]), horde.pos[i] + Vector2(0, -50.0), true, 1.0)


func _foot(p: Vector2) -> void:
	var i := int(_w.call("at_pool", p))
	if i >= 0 and _p.live(i):
		_roll(p, int(_p.el[i]), 0)


func _roll(p: Vector2, el: int, seed_: int) -> void:
	_over.draw_texture_rect_region(GLYPHS, Rect2(_snap(p) - Vector2(24, 8), Vector2(48, 24)), Rect2(el * 72 + (_beat / 2 + seed_) % 3 * 24, 60, 24, 12))


## Tiro de dragão: linha tracejada que trava no rumo, e o elemento crescendo na boca.
func _draw_charges() -> void:
	var horde := get_tree().get_first_node_in_group("horde") as HordeSystem
	var h: PackedInt32Array = _w.get("charge_h")
	var t: PackedFloat32Array = _w.get("charge_t")
	var d: PackedVector2Array = _w.get("charge_d")
	var e: PackedByteArray = _w.get("charge_e")
	var full := float(_w.get("charge_len"))
	for k in h.size():
		var i := horde.index_of(h[k]) if horde != null else -1
		if i < 0:
			continue
		var at := horde.pos[i] + Vector2(0, -12)
		var locked := t[k] <= full * 0.45
		for ray in (1 if e[k] == 0 else 3):
			var v := d[k].rotated((float(ray) - 1.0) * 0.30 if e[k] == 1 else 0.0)
			for q in 8:
				if locked or (q + _beat) % 3 != 0:
					var c := _snap(at + v * (30.0 + 26.0 * float(q)))
					_over.draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), INK)
					_over.draw_rect(Rect2(c - Vector2(2, 2), Vector2(4, 4)), PALE if locked else HOT[e[k]])
		var r := roundf(5.0 + 9.0 * (1.0 - t[k] / full))
		_over.draw_rect(Rect2(_snap(at + d[k] * 16.0) - Vector2(r + 2, r + 2), Vector2(r + 2, r + 2) * 2.0), INK)
		_over.draw_rect(Rect2(_snap(at + d[k] * 16.0) - Vector2(r, r), Vector2(r, r) * 2.0), HOT[e[k]])
		_over.draw_rect(Rect2(_snap(at + d[k] * 16.0) - Vector2(r, r) * 0.5, Vector2(r, r)), PALE)
