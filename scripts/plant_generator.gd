class_name PlantGenerator
extends Node2D

## Gerador da Usina (peça única; plano 2026-12-22-kanto-mapas-secretos, 6.1). Quem decide é o PowerGrid: aqui ficam o
## estado (`charge` 0..1, `lit`), o obstáculo e o desenho (S1v). É luz da escuridão (grupo site_light) quando ligado.
## O corpo fica na altura do mato (z -4): quem passa por trás é encoberto pela máscara de profundidade do ClearingMap, como
## nas peças altas. A base no chão, os cabos e a luz do setor são do piso (shaders/terrain_plant.gdshaderinc). Os raios vão
## num nó filho, acima do escuro.

const ART := preload("res://assets/maps/power_plant.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
const COIL_TOP := 28.0 ## linhas do atlas em que a janela do enrolamento começa e acaba (enche de baixo para cima)
const COIL_END := 54.0
const LAMPS := 24
const SOCKET := Color("0b1213")
const RIM := Color("7b9f92")
const GLASS := Color("2a3b38")
const AMBER := Color("d99a1a")
const LIVE := Color("ffe04f")
const WHITE := Color("fffbd2")
const ARC_S := 0.18
const ARC_STEP := 0.06 ## s por desenho do raio: três formas por choque

var charge := 0.0
var lit := false
var filling := false
var arc_t := 0.0
var light_r := 330.0
var light_tone := 1.0

var _ring := 70.0
var _obstacle := -1
var _arcs := PackedVector2Array()
var _arc_left := 0.0
var _seen := -1.0
var _bolts: Node2D
var _beat := 0 ## quadro da animação em passos (8 por s)
var _clock := 0.0


func setup(ring: float, light: float, body_r: float) -> void:
	_ring = ring
	light_r = light
	add_to_group("power_generator")
	_obstacle = Obstacles.add(global_position, body_r)
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_bolts = Node2D.new()
	_bolts.name = "Bolts"
	_bolts.z_as_relative = false
	_bolts.z_index = 5
	_bolts.draw.connect(_draw_bolts)
	add_child(_bolts)
	_tell_floor(true)
	queue_redraw()


func turn_on() -> void:
	lit = true
	filling = false
	charge = 1.0
	add_to_group("site_light")
	_tell_floor(true)
	queue_redraw()


## O final cobriu o mapa: some e para de bloquear.
func stash() -> void:
	visible = false
	if is_in_group("site_light"):
		remove_from_group("site_light")
	_tell_floor(false)
	_drop_obstacle()


## O piso acende o setor e a máscara de profundidade ganha (ou perde) a silhueta do gerador.
func _tell_floor(stands: bool) -> void:
	get_tree().call_group("clearing_map", "set_plant_generator", global_position, stands, lit and stands)


func _drop_obstacle() -> void:
	if _obstacle >= 0:
		Obstacles.remove(_obstacle)
		_obstacle = -1


func _exit_tree() -> void:
	_drop_obstacle()


func arcs_begin() -> void:
	_arcs.clear()
	_arc_left = ARC_S
	_bolts.queue_redraw()


func arc_to(at: Vector2) -> void:
	_arcs.append(at - global_position)


func _process(delta: float) -> void:
	if _arc_left > 0.0:
		var was := int(_arc_left / ARC_STEP)
		_arc_left -= delta
		if _arc_left <= 0.0 or int(_arc_left / ARC_STEP) != was:
			_bolts.queue_redraw()
	if _seen != charge:
		_seen = charge
		queue_redraw()
	_clock += delta
	if int(_clock * 8.0) != _beat:
		_beat = int(_clock * 8.0)
		if lit or filling:
			queue_redraw()


func _draw() -> void:
	_draw_ring()
	_draw_body(0, 0.0, CELL.y)
	if lit:
		_draw_body(1 + (_beat & 1), 0.0, CELL.y)
	elif charge > 0.0:
		# O enrolamento acende de baixo para cima, em linhas de 1 px de arte.
		var top := floorf(lerpf(COIL_END, COIL_TOP, charge))
		_draw_body(1 + (_beat & 1), top, COIL_END - top)


## Linhas [top, top + rows) do quadro `frame` (0 apagado, 1 e 2 ligado), com o pé no centro do gerador + 6 px.
func _draw_body(frame: int, top: float, rows: float) -> void:
	var src := Rect2(frame * CELL.x, CELL.y + top, CELL.x, rows)
	draw_texture_rect_region(ART, Rect2((Vector2(0, top) - FOOT) * 2.0 + Vector2(0, 8), Vector2(CELL.x, rows) * 2.0), src)


## Anel de presença: lâmpadas embutidas no piso, no raio exato. Acendem no sentido do relógio; a próxima pisca enquanto
## enche. Com o gerador ligado ficam em âmbar, com um ponto claro que dá a volta.
func _draw_ring() -> void:
	for k in LAMPS:
		var p := (Vector2.from_angle(-PI * 0.5 + TAU * float(k) / LAMPS) * _ring * 0.5).round() * 2.0
		var on := lit or float(k) < charge * LAMPS - 0.001
		var next := not on and filling and float(k - 1) < charge * LAMPS and (_beat & 1) == 0
		draw_rect(Rect2(p - Vector2(6, 4), Vector2(12, 10)), SOCKET)
		draw_rect(Rect2(p - Vector2(4, 6), Vector2(8, 14)), SOCKET)
		draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 2)), RIM)
		if lit:
			var hot := posmod(k - _beat, LAMPS / 4) == 0
			draw_rect(Rect2(p - Vector2(4, 2), Vector2(8, 6)), LIVE if hot else AMBER)
			if hot:
				draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 2)), WHITE)
		elif on or next:
			draw_rect(Rect2(p - Vector2(4, 2), Vector2(8, 6)), LIVE)
			draw_rect(Rect2(p - Vector2(2, 2), Vector2(4, 4)), WHITE)
		else:
			draw_rect(Rect2(p - Vector2(4, 2), Vector2(8, 6)), GLASS)


## Raio em degraus na grade de 2 px, dos bornes até cada inimigo atingido, e a estrela do choque no alvo.
func _draw_bolts() -> void:
	if _arc_left <= 0.0:
		return
	var shape := int(_arc_left / ARC_STEP)
	for i in _arcs.size():
		var to := (_arcs[i] / 2.0).round() * 2.0
		var from := Vector2(-12.0 if to.x < 0.0 else 12.0, -92.0)
		for pass_ in 2: # contorno e miolo
			var prev := from
			var n := maxi(3, int(from.distance_to(to) / 26.0))
			var side := (to - from).normalized().orthogonal()
			for s in range(1, n + 1):
				var q := to
				if s < n:
					q = from.lerp(to, float(s) / n) + side * (PmdHash.unit(s + i * 17, shape, 1470) - 0.5) * 34.0
				_stairs(_bolts, prev, q, pass_ == 0)
				prev = q
		var r := 8.0 + 4.0 * float(shape & 1)
		for d: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_bolts.draw_rect(Rect2(to + d * r - Vector2(2, 2), Vector2(4, 4)), LIVE)
		_bolts.draw_rect(Rect2(to - Vector2(4, 4), Vector2(8, 8)), WHITE)


## Segmento em corridas retas de pixels de arte.
func _stairs(on: Node2D, a: Vector2, b: Vector2, edge: bool) -> void:
	var u := (a / 2.0).round()
	var v := (b / 2.0).round()
	var d := v - u
	var flat := absf(d.x) >= absf(d.y)
	var steps := int(maxf(1.0, minf(absf(d.x), absf(d.y))))
	for k in steps:
		var p := (u + d * float(k) / steps).round()
		var q := (u + d * float(k + 1) / steps).round()
		var box := Rect2(p, Vector2(q.x - p.x, 0) if flat else Vector2(0, q.y - p.y)).abs()
		box = Rect2(box.position * 2.0, box.size * 2.0 + Vector2(2, 2))
		on.draw_rect(box.grow(2.0) if edge else box, AMBER if edge else (WHITE if k % 3 != 2 else LIVE))
