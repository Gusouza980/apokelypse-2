class_name OlivineMarks
extends Node2D

## Marcas do farol (dois nós para tudo). No chão: a graduação da rosa dos ventos com o rumo de agora e o seguinte, a seta de cada
## espelho, o caminho previsto da luz e a janela que chama. Por cima da horda: o Aço que reflete (estrela que cresce e linha do tiro),
## a guarda aberta (escudo partido) e o quanto falta para o espelho girar. Cada aviso tem forma própria: a cor não é o único sinal.
## Serve ao salão (OlivineBeacon) e à arena (arena_olivine.gd): cada parte só aparece se quem manda tiver o estado dela.

const INK := Color(0.055, 0.07, 0.15, 0.9)
const PALE := Color("eaf4f4")
const GOLD := Color("ffd35a")
const BRASS := Color("b5803a")
const DIM := Color("8494ac")
const STEPS := 12.0
const SHIELD := ["##.###", "##.###", "#..###", "##.###", ".#..#.", "..#.#.", "...#.."]

static var _shield: ImageTexture
static var _glint: Array[ImageTexture] = []

var _w: Node
var _l: OlivineLight
var _lamp: OlivineLamp
var _g: OlivineGrip
var _over: Node2D
var _clock := 0.0
var _beat := -1


func setup(owner_: Node) -> void:
	_w = owner_
	_l = owner_.get("light")
	_lamp = owner_.get("lamp")
	_g = owner_.get("grip")
	z_as_relative = false
	z_index = -2
	if _shield == null:
		_bake()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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


func _eye() -> Vector2:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	return player.global_position if player != null else Vector2.ZERO


func _seen(at: Vector2, eye: Vector2) -> bool:
	return absf(at.x - eye.x) < 700.0 and absf(at.y - eye.y) < 440.0


func _draw() -> void:
	if not bool(_w.call("playing")):
		return
	var eye := _eye()
	if _seen(_l.core, eye):
		_draw_dial()
	var near := _g.near
	for m in _l.at.size():
		if _seen(_l.at[m], eye) and not (m == near and _g.aiming()):
			arrow(self, _l.at[m] + Vector2(0, -4), OlivineLayout.heading(_l.dir[m]), GOLD if _l.level[m] >= 0 else BRASS, _l.level[m] >= 0)
	if _g.aiming():
		_draw_preview()
	if "port" in _w and bool(_w.call("alert")):
		_draw_port()


## Rosa: um dente aceso no rumo de cada facho; no aviso, os dentes correm para o rumo seguinte.
func _draw_dial() -> void:
	var r := float(_w.get("dial_r")) if "dial_r" in _w else 205.0
	if float(_w.get("dim")) > 0.5:
		return
	for s: int in [0, 4]:
		var a := float(_lamp.bearing + s) * PI / 4.0
		if _lamp.swing <= 0.0:
			_tooth(a, r, PALE, 12.0)
		if _lamp.warning():
			var next := float(_lamp.bearing + s + _lamp.step) * PI / 4.0
			_tooth(next, r, GOLD if _beat % 6 < 4 else BRASS, 12.0)
			for k in 5:
				var u := (float(k) + 1.0) / 6.0
				if (_beat / 2 + 5 - k) % 5 < 2:
					var q := lerpf(a, next, u)
					chevron(self, _l.core + Vector2.from_angle(q) * r, Vector2.from_angle(q + PI * 0.5), GOLD, 7.0)
			# A linha tracejada de onde o facho vai parar.
			var d := Vector2.from_angle(next)
			for k in 7:
				_dash(_l.core + d * (r + 24.0 + 28.0 * float(k)), d, 12.0, GOLD)


func _tooth(a: float, r: float, c: Color, s: float) -> void:
	var d := Vector2.from_angle(a)
	for pass_ in 2:
		for k in 5:
			var q := ((_l.core + d * (r - 14.0 + 7.0 * float(k))) * 0.5).round() * 2.0
			var w := s - 2.0 * float(k) + (4.0 if pass_ == 0 else 0.0)
			draw_rect(Rect2(q - Vector2(w, w) * 0.5, Vector2(w, w)), INK if pass_ == 0 else c)


## Caminho que a luz faria com o espelho no rumo do jogador: tracejado que anda, com uma seta em cada espelho e o alvo no fim.
func _draw_preview() -> void:
	var path := _g.preview
	var hot := _g.push > 0.0
	var c := PALE if hot else GOLD
	for k in path.size() - 1:
		var a := path[k]
		var d := a.direction_to(path[k + 1])
		var len_ := a.distance_to(path[k + 1])
		var s := 44.0 + float(_beat % 6) * 5.0
		while s < len_ - 34.0:
			_dash(a + d * s, d, 16.0, c)
			s += 30.0
		arrow(self, a + Vector2(0, -4), d, c, true)
	var end := path[path.size() - 1]
	for q in 4:
		var v := Vector2.from_angle(TAU * float(q) / 4.0 + PI / 4.0)
		_dash(end + v * 10.0, v, 14.0, c)


## A janela do barco: soleira de setas no rumo dela e o tracejado da linha da malha que chega nela.
func _draw_port() -> void:
	var at: Vector2 = _w.call("port_at")
	var d := OlivineLayout.heading(int(OlivineLayout.PORTS[int(_w.get("port"))].z))
	var n := Vector2(-d.y, d.x)
	var lit := bool(_w.call("port_lit"))
	for s: float in [-1.0, 1.0]:
		for k in 5:
			_dash(at - d * (10.0 + 26.0 * float(k)) + n * s * 58.0, -d, 14.0, PALE if lit else GOLD)
	for k in 4:
		var on := lit or (_beat / 2 + k) % 4 == 0
		chevron(self, at - d * (126.0 - 30.0 * float(k)), d, (PALE if lit else GOLD) if on else BRASS, 11.0)


func _draw_over() -> void:
	if not bool(_w.call("playing")):
		return
	var eye := _eye()
	if "steel_own" in _w:
		_draw_steel(eye)
	if _g.near >= 0 and _g.push > 0.0: # quatro dentes ao lado do espelho
		for k in 4:
			var c := (_l.at[_g.near] + Vector2(44, -34 - k * 11)).round()
			_over.draw_rect(Rect2(c - Vector2(2, 2), Vector2(18, 11)), INK)
			_over.draw_rect(Rect2(c, Vector2(14, 7)), PALE if _g.push * 4.0 > float(k) else DIM)


func _draw_steel(eye: Vector2) -> void:
	var horde := get_tree().get_first_node_in_group("horde") as HordeSystem
	if horde == null:
		return
	var own: PackedInt32Array = _w.get("steel_own")
	var open: PackedFloat32Array = _w.get("steel_open")
	var lit: PackedFloat32Array = _w.get("steel_lit")
	var now := float(_w.get("now"))
	var drawn := 0
	for i in horde.count:
		if (horde.flags[i] & HordeSystem.FLAG_STEEL) == 0 or (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		var slot := horde.handle[i] & HordeSystem.SLOT_MASK
		if own[slot] != horde.handle[i] or open[slot] <= now or not _seen(horde.pos[i], eye) or drawn > 40:
			continue
		drawn += 1
		var top := (horde.pos[i] * 0.5).round() * 2.0 + Vector2(0, -46)
		if now - lit[slot] < 0.35:
			_over.draw_texture_rect(_glint[(_beat / 2 + i) % 3], Rect2(top + Vector2(-12, 0), Vector2(24, 24)), false)
		else:
			_over.draw_texture_rect(_shield, Rect2(top - Vector2(8, 2), Vector2(16, 18)), false)
	var h: PackedInt32Array = _w.get("charge_h")
	var t: PackedFloat32Array = _w.get("charge_t")
	var d: PackedVector2Array = _w.get("charge_d")
	var full := float(_w.get("charge_len"))
	for k in h.size():
		var i := horde.index_of(h[k])
		if i < 0:
			continue
		var u := 1.0 - t[k] / full
		var at := horde.pos[i] + Vector2(0, -12)
		var locked := t[k] <= full * 0.45
		for q in 9:
			if locked or (q + _beat) % 3 != 0:
				var c := at + d[k] * (30.0 + 24.0 * float(q))
				_over.draw_rect(Rect2((c * 0.5).round() * 2.0 - Vector2(4, 4), Vector2(8, 8)), INK)
				_over.draw_rect(Rect2((c * 0.5).round() * 2.0 - Vector2(2, 2), Vector2(4, 4)), PALE if locked else GOLD)
		_star(at, roundf(8.0 + 18.0 * u), PALE if locked else GOLD)


## Estrela de quatro pontas: o brilho do Aço no facho.
func _star(at: Vector2, r: float, c: Color) -> void:
	var q := (at * 0.5).round() * 2.0
	for pass_ in 2:
		var g := 2.0 if pass_ == 0 else 0.0
		var col := INK if pass_ == 0 else c
		_over.draw_rect(Rect2(q.x - r - g, q.y - 1.0 - g, r * 2.0 + g * 2.0, 2.0 + g * 2.0), col)
		_over.draw_rect(Rect2(q.x - 1.0 - g, q.y - r - g, 2.0 + g * 2.0, r * 2.0 + g * 2.0), col)
		var s := roundf(r * 0.35)
		_over.draw_rect(Rect2(q.x - s - g, q.y - s - g, s * 2.0 + g * 2.0, s * 2.0 + g * 2.0), col)


## Escudo partido e os três tamanhos do brilho, como texturas: dezenas de Aços na tela custam um desenho cada, não vinte.
static func _bake() -> void:
	var im := Image.create(8, 9, false, Image.FORMAT_RGBA8)
	im.fill(INK)
	for y in SHIELD.size():
		var row: String = SHIELD[y]
		for x in row.length():
			if row[x] == "#":
				im.set_pixel(x + 1, y + 1, GOLD)
	_shield = ImageTexture.create_from_image(im)
	for k in 3:
		var star := Image.create(12, 12, false, Image.FORMAT_RGBA8)
		var r := 2 + k
		for pass_ in 2:
			var g := 1 - pass_
			var c := INK if pass_ == 0 else PALE
			star.fill_rect(Rect2i(6 - r - g, 5 - g, r * 2 + g * 2, 1 + g * 2), c)
			star.fill_rect(Rect2i(5 - g, 6 - r - g, 1 + g * 2, r * 2 + g * 2), c)
			star.fill_rect(Rect2i(4 - g, 4 - g, 3 + g * 2, 3 + g * 2), c)
		_glint.append(ImageTexture.create_from_image(star))


func _dash(at: Vector2, d: Vector2, n: float, c: Color) -> void:
	for pass_ in 2:
		var s := 8.0 if pass_ == 0 else 4.0
		var k := 0.0
		while k <= n:
			var q := ((at + d * k) * 0.5).round() * 2.0
			draw_rect(Rect2(q - Vector2(s, s) * 0.5, Vector2(s, s)), INK if pass_ == 0 else c)
			k += 4.0


## Seta de um espelho, no chão, em volta da base: haste e ponta.
static func arrow(on: CanvasItem, at: Vector2, d: Vector2, c: Color, strong: bool) -> void:
	var n := Vector2(-d.y, d.x)
	for pass_ in 2:
		var g := 4.0 if pass_ == 0 else 0.0
		var col := INK if pass_ == 0 else c
		for k in 4:
			var q := ((at + d * (34.0 + 6.0 * float(k))) * 0.5).round() * 2.0
			var s := (8.0 if strong else 6.0) + g
			on.draw_rect(Rect2(q - Vector2(s, s) * 0.5, Vector2(s, s)), col)
		if absf(d.x) > 0.1 and absf(d.y) > 0.1: # na diagonal, ponta em esquadro: degraus limpos
			var tip := ((at + d * 80.0) * 0.5).round() * 2.0
			for k in 14:
				var w := 28.0 - 2.0 * float(k)
				var x0 := tip.x - (w if d.x > 0.0 else 0.0)
				on.draw_rect(Rect2(Vector2(x0, tip.y - signf(d.y) * 2.0 * float(k)), Vector2(w, 2)).grow(g * 0.5), col)
			continue
		for k in 6:
			var w := 16.0 - 3.0 * float(k)
			var e := -w
			while e <= w:
				var q := ((at + d * (56.0 + 4.0 * float(k)) + n * e) * 0.5).round() * 2.0
				on.draw_rect(Rect2(q - Vector2(4.0 + g, 4.0 + g) * 0.5, Vector2(4.0 + g, 4.0 + g)), col)
				e += 3.0


## Gomo em seta, com contorno escuro.
static func chevron(on: CanvasItem, at: Vector2, d: Vector2, c: Color, half: float) -> void:
	var n := Vector2(-d.y, d.x)
	var m := int(half / 3.0)
	for pass_ in 2:
		for e in range(-m, m + 1):
			var q := ((at - d * absf(e) * 2.6 + n * float(e) * 3.0) * 0.5).round() * 2.0
			var s := 8.0 if pass_ == 0 else 4.0
			on.draw_rect(Rect2(q - Vector2(s, s) * 0.5, Vector2(s, s)), INK if pass_ == 0 else c)
