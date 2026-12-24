class_name BurnedMarks
extends Node2D

## Marcas da Torre Queimada (dois nós para tudo): no chão, a faixa em que cada viga vai cair, a rota da besta à frente dela e o
## rastro que ela deixa; por cima da horda, o quanto falta para derrubar a viga, o símbolo da besta e a subida da rampa. Cada besta
## tem símbolo próprio (raio, chama, cristal): a cor nunca é o único sinal. Só lê o estado de quem o criou: BurnedHunt no salão e
## arena_burned.gd na arena (que só tem `beams`).

const INK := Color(0.03, 0.035, 0.06, 0.9)
const PAPER := Color("f2efe6")
const DIM := Color("9aa1a8")
const STEPS := 12.0
## 9 × 9: '#' corpo, '+' miolo claro.
const ICONS: Array = [
	["....###..", "...###...", "..###....", ".#######.", "...####..", "...###...", "..###....", "..##.....", ".#......."],
	["....#....", "...##....", "..###..#.", ".####.##.", ".##+####.", "##+++###.", "##+++####", ".##++###.", "..#####.."],
	["....#....", "...##....", "...#+#...", "#..#+#..#", "##.#+#.##", "#+##+##+#", "#+##+##+#", ".#######.", "..#####.."]]

var _w: Node
var _b: BurnedBeams
var _over: Node2D
var _clock := 0.0
var _beat := -1


func setup(owner_: Node) -> void:
	_w = owner_
	_b = owner_.get("beams")
	z_as_relative = false
	z_index = -2
	_over = Node2D.new()
	_over.name = "Over"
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


func _seen(at: Vector2, eye: Vector2, room := 0.0) -> bool:
	return absf(at.x - eye.x) < 700.0 + room and absf(at.y - eye.y) < 430.0 + room


func _eye() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player.global_position if player != null else Vector2.ZERO


func _draw() -> void:
	if not bool(_w.call("playing")):
		return
	var eye := _eye()
	for i in _b.size():
		if _seen(_b.strip[i].get_center(), eye, 160.0):
			_draw_strip(i, eye)
	var beast := _beast()
	if beast != null:
		_draw_route(beast, eye)
		var life := float(_w.call("trail_life"))
		for i in BurnedBeast.TRAIL:
			if beast.trail_t[i] > 0.0 and _seen(beast.trail[i], eye):
				trail(self, beast.trail[i], beast.kind, beast.trail_t[i] / life, _beat + i)


func _beast() -> BurnedBeast:
	if not "beast" in _w:
		return null
	var b: Variant = _w.get("beast")
	return b as BurnedBeast if is_instance_valid(b) else null


## Faixa da viga: beiras tracejadas e setas no rumo da queda. Longe, só os cantos; perto, inteira; empurrando, as setas acendem.
func _draw_strip(i: int, eye: Vector2) -> void:
	if _b.state[i] > BurnedBeams.FALL:
		return
	var a := _b.strip[i]
	var d := _b.dir[i]
	var side := Vector2(absf(d.y), absf(d.x))
	var long_ := absf(a.size.dot(d))
	var half := a.size.dot(side) * 0.5
	var from := a.get_center() - d * long_ * 0.5
	var near := _b.foot[i].distance_squared_to(eye) < 190.0 * 190.0 or _b.state[i] == BurnedBeams.FALL
	var wanted := bool(_w.call("wanted", i)) if _w.has_method("wanted") else false
	var hot := _b.push[i] > 0.0 or _b.state[i] == BurnedBeams.FALL
	if not near and not wanted:
		for s: float in [-1.0, 1.0]:
			_dash(from + d * long_ + side * half * s, -d, 22.0, DIM)
			_dash(from + d * long_ + side * half * s, side * -s, 14.0, DIM)
		return
	var col := PAPER if hot or not wanted else Color("ffd35a")
	var k := 0.0
	while k < long_ - 4.0:
		for s: float in [-1.0, 1.0]:
			_dash(from + d * k + side * half * s, d, minf(16.0, long_ - k), col)
		k += 26.0
	_dash(from + d * long_ - side * half, side, half * 2.0, col)
	var n := int(long_ / 38.0)
	for q in n:
		var lit := (hot and float(q) / float(n) <= _b.push[i]) or (wanted and (_beat / 2 + n * 99 - q) % 5 == 0)
		chevron(self, from + d * (24.0 + 38.0 * q), d, col if lit else Color(DIM, 0.75), 12.0 if lit else 9.0)


func _dash(at: Vector2, d: Vector2, n: float, c: Color) -> void:
	var r := Rect2(at, Vector2.ZERO).expand(at + d * n).grow(2.0)
	draw_rect(r.grow(2.0), INK)
	draw_rect(r, c)


## Rota: símbolo da besta e setas, correndo à frente dela.
func _draw_route(b: BurnedBeast, eye: Vector2) -> void:
	if not b.busy():
		return
	var col := BurnedBeast.TINT[b.kind]
	var way := -b.way if b.state == BurnedBeast.SKID else b.way
	var far := BurnedLayout.ring_len() if b.state == BurnedBeast.CALL else 1500.0
	var step := 64.0
	var first := int(ceil(b.s * way / step)) + 1
	for k in int(far / step):
		var at_s := float(first + k) * step * way
		var at := BurnedLayout.ring_at(at_s)
		if not _seen(at, eye):
			continue
		var t := BurnedLayout.tile_of(at)
		if BurnedLayout.tile(t.x, t.y) == BurnedLayout.Gen.WALL:
			break # a viga caída corta a rota: as setas param nela
		var lit := (_beat + 9999 - k) % 6 < 2
		if posmod(first + k, 3) == 0:
			icon(self, b.kind, at, 4.0, col if lit else col.lerp(BurnedBeast.DARK[b.kind], 0.45))
		else:
			chevron(self, at, BurnedLayout.ring_dir(at_s) * way, Color.WHITE if lit else col, 11.0 if lit else 8.0)


## Um ponto do rastro, do tamanho exato do que fere (26 px) ou atrasa.
static func trail(on: CanvasItem, at: Vector2, kind: int, life: float, beat: int) -> void:
	at = (at * 0.5).round() * 2.0
	if kind < 2: # faíscas e chamas do atlas dos golpes, em pé, com o chão queimado embaixo
		on.draw_rect(Rect2(at + Vector2(-22, -4), Vector2(44, 12)), Color(0.03, 0.035, 0.05, 0.55))
		on.draw_rect(Rect2(at + Vector2(-14, -8), Vector2(28, 20)), Color(0.03, 0.035, 0.05, 0.55))
		var h := 44.0 if life > 0.3 else 24.0
		on.draw_texture_rect_region(BurnedMoves.ART, Rect2(at + Vector2(-32, 10.0 - h * 1.5), Vector2(64, h * 1.5)),
			Rect2(Vector2(float((beat / 2) % 3) * 64.0 + 10.0, float(BurnedMoves.R_SPARK if kind == 0 else BurnedMoves.R_FLAME) * 128.0 + 120.0 - h), Vector2(44, h)))
		return
	var r := 26.0 if life > 0.3 else 18.0
	match kind:
		2: # placa de gelo com cristais
			for y in range(-5, 6):
				var w := r * sqrt(maxf(0.0, 1.0 - pow(float(y) / 5.5, 2.0)))
				on.draw_rect(Rect2(roundf((at.x - w) * 0.5) * 2.0, at.y + y * 4.0, roundf(w) * 2.0, 4), Color("9ad8e8") if (y + 5) % 4 else Color("d8f6fb"))
			for k in 3:
				var c := at + Vector2(float(k - 1) * 14.0, float((k * 7) % 5) - 6.0)
				on.draw_colored_polygon([c + Vector2(-5, 4), c + Vector2(0, -12), c + Vector2(5, 4)], Color.WHITE)
				on.draw_colored_polygon([c + Vector2(0, 4), c + Vector2(0, -12), c + Vector2(5, 4)], Color("4aa0c4"))


static func chevron(on: CanvasItem, at: Vector2, d: Vector2, c: Color, r: float) -> void:
	var n := Vector2(-d.y, d.x)
	var pts := PackedVector2Array([at - d * r * 0.6 + n * r, at + d * r * 0.5, at - d * r * 0.6 - n * r])
	on.draw_polyline(pts, INK, 9.0)
	on.draw_polyline(pts, c, 5.0)


## O símbolo 9 × 9 da besta `kind`, com `px` px de tela por ponto e contorno escuro.
static func icon(on: CanvasItem, kind: int, mid: Vector2, px: float, c: Color) -> void:
	var rows: Array = ICONS[kind]
	var o := ((mid - Vector2(4.5, 4.5) * px) * 0.5).round() * 2.0
	for pass_ in 2:
		for y in 9:
			var row: String = rows[y]
			for x in 9:
				if row[x] == ".":
					continue
				var r := Rect2(o + Vector2(x, y) * px, Vector2(px, px))
				if pass_ == 0:
					on.draw_rect(r.grow(2.0), INK)
				else:
					on.draw_rect(r, Color.WHITE if row[x] == "+" and c.get_luminance() > 0.35 else c)


func _draw_over() -> void:
	if not bool(_w.call("playing")):
		return
	var eye := _eye()
	for i in _b.size():
		if _b.state[i] == BurnedBeams.STAND and _b.push[i] > 0.0:
			_bar(_b.foot[i] + Vector2(0, -186), _b.push[i], PAPER)
	var beast := _beast()
	if beast != null and beast.busy() and _seen(beast.position, eye):
		var up := beast.position + Vector2(0, -92.0 - (4.0 if _beat % 6 < 3 else 0.0))
		icon(_over, beast.kind, up, 4.0, BurnedBeast.TINT[beast.kind])
	if _w.has_method("ramp_k"):
		var k := float(_w.call("ramp_k"))
		for r in BurnedLayout.RAMPS:
			if _seen(r, eye):
				for q in 3:
					chevron(_over, r + Vector2(0, -20.0 - 20.0 * q), Vector2.UP, Color.WHITE if (_beat / 2 + q * 2) % 3 == 0 else Color("7fb4c8"), 10.0)
				if k > 0.0 and r.distance_squared_to(eye) < 80.0 * 80.0:
					_bar(r + Vector2(0, -130), k, PAPER)


func _bar(at: Vector2, k: float, c: Color) -> void:
	at = at.round()
	_over.draw_rect(Rect2(at - Vector2(32, 7), Vector2(64, 14)), INK)
	_over.draw_rect(Rect2(at - Vector2(29, 4), Vector2(58, 8)), Color("2d333d"))
	_over.draw_rect(Rect2(at - Vector2(29, 4), Vector2(roundf(29.0 * clampf(k, 0.0, 1.0)) * 2.0, 8)), c)
