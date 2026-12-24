class_name RageMarks
extends Node2D

## Marcas do Lago da Fúria (dois nós para tudo): no chão, o painel de cada antena, as ondas do sinal, o vulto do Gyarados na água
## funda e as ondinhas em volta de quem está na água; por cima da horda, o mastro e a lâmpada das antenas, quanto falta para
## desligar, a veia de raiva de quem está enfurecido e o prumo das réguas. Só lê o RageTide. Cada sinal tem forma própria (arcos,
## veia, seta): a cor nunca é o único.

const INK := Color(0.03, 0.045, 0.065, 0.9)
const PAPER := Color("f0ece0")
const RED := Color("e8453c")
const DARK_RED := Color("8c1f24")
const FOAM := Color("ccdfe0")
const OFF := Color("7d8a92")
const MAST := preload("res://assets/maps/rage_mast.png")
const SHADE := preload("res://assets/maps/rage_shade.png")
const SHADE_CELL := Vector2(56, 48)
const MAST_CELL := Vector2(48, 72)
const TOP := -104.0 ## topo da peça da antena, em px de mundo acima do pé
const STEPS := 12.0
const ANGRY := 26 ## veias de raiva por quadro, no máximo
const RIPPLES := 40
## 7 × 7: a veia de raiva e o símbolo de desligar.
const VEIN: Array[String] = ["##...##", "#.#.#.#", ".#...#.", ".......", ".#...#.", "#.#.#.#", "##...##"]
const POWER: Array[String] = ["...#...", ".#.#.#.", "#..#..#", "#..#..#", "#.....#", ".#...#.", "..###.."]
const FISH_RING := Vector2(700, 610) ## por onde o vulto nada, em volta da ilha

var _w: RageTide
var _over: Node2D
var _clock := 0.0
var _beat := -1
var _pts := PackedVector2Array()


func setup(tide: RageTide) -> void:
	_w = tide
	z_as_relative = false
	z_index = -2
	_over = Node2D.new()
	_over.name = "Over"
	_over.z_as_relative = false
	_over.z_index = 3
	_over.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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


static func seen(at: Vector2, eye: Vector2, room := 0.0) -> bool:
	return absf(at.x - eye.x) < 700.0 + room and absf(at.y - eye.y) < 430.0 + room


func _eye() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position() if cam != null else Vector2.ZERO


## Desenho de letras: '#' é um quadrado de `px`.
static func glyph(on: CanvasItem, rows: Array[String], mid: Vector2, px: float, c: Color) -> void:
	var o := ((mid - Vector2(rows[0].length(), rows.size()) * px * 0.5) * 0.5).round() * 2.0
	for pass_ in 2:
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] == "#":
					var r := Rect2(o + Vector2(x, y) * px, Vector2(px, px))
					on.draw_rect(r.grow(2.0) if pass_ == 0 else r, INK if pass_ == 0 else c)


func _draw() -> void:
	if not _w.playing():
		return
	var eye := _eye()
	_draw_fish(eye)
	_draw_ripples(eye)
	for i in 3:
		if seen(RageLayout.ANTENNAS[i], eye, 300.0):
			_draw_pad(i)


## Vulto do Gyarados vermelho nadando fundo: corpo em gomos, só onde a água é funda.
func _draw_fish(eye: Vector2) -> void:
	var a := _clock * 0.16
	for k in range(17, -1, -1):
		var b := a - float(k) * 0.034
		var p := Vector2(cos(b) * FISH_RING.x, sin(b) * FISH_RING.y) * (1.0 + 0.045 * sin(b * 9.0 + _clock * 0.7))
		p.y += roundf(sin(_clock * 2.4 - float(k) * 0.7) * 6.0)
		if not seen(p, eye, 60.0) or RageLayout.depth(p) < 0.05:
			continue
		shade(self, p, 2 if k == 0 else (3 if k > 14 else (1 if k % 4 == 2 else 0)), 0.85)


## Um gomo do vulto (assets/maps/rage_shade.png): 0 corpo, 1 com barbatana, 2 cabeça, 3 cauda. O Salto do Lago também usa.
static func shade(on: CanvasItem, at: Vector2, k: int, a: float) -> void:
	on.draw_texture_rect_region(SHADE, Rect2((at * 0.5).round() * 2.0 - SHADE_CELL, SHADE_CELL * 2.0), Rect2(Vector2(k * SHADE_CELL.x, 0), SHADE_CELL), Color(1, 1, 1, a))


## Ondinhas de quem está com o pé na água (jogador e horda perto).
func _draw_ripples(eye: Vector2) -> void:
	_pts.clear()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		_ripple(player.global_position, 0)
	var horde := get_tree().get_first_node_in_group("horde") as HordeSystem
	if horde != null:
		var n := 0
		for i in horde.count:
			if n >= RIPPLES:
				break
			var p := horde.pos[i]
			if (horde.flags[i] & (HordeSystem.FLAG_DEAD | HordeSystem.FLAG_AIRBORNE)) == 0 and seen(p, eye):
				if _ripple(p, i):
					n += 1
	if _pts.size() > 0:
		draw_multiline(_pts, FOAM, 2.0)


func _ripple(p: Vector2, key: int) -> bool:
	if RageLayout.on_dock(p) or RageLayout.height_at(p) >= RageLayout.level:
		return false
	var u := float((_beat + key * 3) % 8)
	var r := 10.0 + u * 2.0
	var at := (p * 0.5).round() * 2.0 + Vector2(0, 4)
	for s: float in [-1.0, 1.0]:
		_pts.append(at + Vector2(s * r, -4))
		_pts.append(at + Vector2(s * r, 2))
		_pts.append(at + Vector2(s * r, 4))
		_pts.append(at + Vector2(s * (r - 6.0), 6))
	return true


## Painel no chão: placa listrada com o símbolo de desligar; debaixo d'água, só a boia dele. As ondas do sinal abrem da antena.
func _draw_pad(i: int) -> void:
	var off := RageTide.antennas_off.has(i)
	var at := _w.console(i)
	var foot := RageLayout.ANTENNAS[i]
	var open := _w.reachable(i)
	if not off and _w.signal_on: # três frentes de onda quebradas em arcos
		for k in 3:
			var u := fposmod(_clock * 0.45 + float(k) / 3.0, 1.0)
			var r := 60.0 + 250.0 * u
			for q in 14:
				if (q + k) % 2 == 0:
					continue
				var a := TAU * float(q) / 14.0
				_arc(foot + Vector2(0, -10), r, a, a + TAU / 17.0, RED if u < 0.6 else DARK_RED, 6.0 if u < 0.6 else 4.0)
	if off or not open:
		return
	var box := Rect2(at - Vector2(34, 18), Vector2(68, 36))
	draw_rect(box.grow(4.0), INK)
	draw_rect(box, Color("343c46"))
	for q in 8: # faixa de perigo na beira
		var c := PAPER if (q + _beat / 3) % 2 == 0 else RED
		draw_rect(Rect2(box.position + Vector2(q * 8.5, 0), Vector2(8, 4)), c)
		draw_rect(Rect2(box.position + Vector2(q * 8.5, 32), Vector2(8, 4)), c)
	glyph(self, POWER, at, 4.0, PAPER if _beat % 8 < 6 else RED)


func _arc(mid: Vector2, r: float, a0: float, a1: float, c: Color, w: float) -> void:
	var p := PackedVector2Array()
	for k in 5:
		var a := lerpf(a0, a1, float(k) / 4.0)
		p.append(((mid + Vector2(cos(a), sin(a) * 0.62) * r) * 0.5).round() * 2.0)
	draw_polyline(p, INK, w + 4.0)
	draw_polyline(p, c, w)


func _draw_over() -> void:
	if not _w.playing():
		return
	var eye := _eye()
	for i in 3:
		var foot := RageLayout.ANTENNAS[i]
		if not seen(foot, eye, 160.0):
			continue
		var off := RageTide.antennas_off.has(i)
		var f := 2 if off else _beat / 4 % 2
		var top := foot + Vector2(0, TOP + minf(0.0, 0.0))
		_over.draw_texture_rect_region(MAST, Rect2(top - Vector2(48, 142), MAST_CELL * 2.0), Rect2(Vector2(f * MAST_CELL.x, 0), MAST_CELL))
		if off:
			continue
		var at := _w.console(i)
		if _w.hold[i] > 0.0: # quanto falta: barra em cima do painel
			var u := clampf(_w.hold[i] / float(_w._a["hold_s"]), 0.0, 1.0)
			var bar := Rect2((at + Vector2(-40, -92)).round(), Vector2(80, 14))
			_over.draw_rect(bar.grow(4.0), INK)
			_over.draw_rect(Rect2(bar.position, Vector2(roundf(40.0 * u) * 2.0, 14)), PAPER)
			for q in range(1, 5):
				_over.draw_rect(Rect2(bar.position + Vector2(q * 16.0 - 1.0, 0), Vector2(2, 14)), INK)
		elif _w.reachable(i): # chama de longe: seta que desce no painel
			var y := float(_beat % 6) * 2.0
			_chevron(_over, at + Vector2(0, -70 + y), Vector2.DOWN, PAPER, 14.0)
	_draw_anger(eye)
	_draw_gauges(eye)


static func _chevron(on: CanvasItem, at: Vector2, d: Vector2, c: Color, r: float) -> void:
	BurnedMarks.chevron(on, at, d, c, r)


## Veia de raiva sobre parte da horda enquanto há sinal: some quando a última antena cai.
func _draw_anger(eye: Vector2) -> void:
	var left := _w.antennas_left()
	if not _w.signal_on or left == 0:
		return
	var horde := get_tree().get_first_node_in_group("horde") as HordeSystem
	if horde == null:
		return
	var n := 0
	var most := ANGRY * left / 3
	for i in horde.count:
		if n >= most:
			return
		if i % 3 != 0 or (horde.flags[i] & HordeSystem.FLAG_DEAD) != 0:
			continue
		var p := horde.pos[i]
		if not seen(p, eye, -30.0):
			continue
		n += 1
		var at := ((p + Vector2(18, -46 - float((_beat / 3 + i) % 2) * 2.0)) * 0.5).round() * 2.0
		_over.draw_rect(Rect2(at - Vector2(8, 8), Vector2(18, 18)), INK)
		for s: Vector2 in [Vector2(-6, -6), Vector2(2, -6), Vector2(-6, 2), Vector2(2, 2)]:
			_over.draw_rect(Rect2(at + s, Vector2(6, 2)), RED)
			_over.draw_rect(Rect2(at + s + Vector2(0 if s.x < 0 else 4, 0), Vector2(2, 6)), RED)


## Réguas: ponteiro no nível de agora e, no aviso, o traço de até onde vai.
func _draw_gauges(eye: Vector2) -> void:
	for p in RageArt.PLACED:
		if p.z != RageArt.Piece.GAUGE:
			continue
		var foot := Vector2(p.x, p.y)
		if not seen(foot, eye):
			continue
		var y := gauge_y(RageLayout.level)
		_over.draw_rect(Rect2(foot + Vector2(12, y - 5), Vector2(16, 10)), INK)
		_over.draw_rect(Rect2(foot + Vector2(14, y - 3), Vector2(12, 6)), FOAM)
		if _w.tell() > 0.0 and _beat % 4 < 3:
			var g := gauge_y(_w.next_level)
			_over.draw_rect(Rect2(foot + Vector2(-26, g - 4), Vector2(52, 8)), INK)
			_over.draw_rect(Rect2(foot + Vector2(-24, g - 2), Vector2(48, 4)), PAPER)


## Altura do nível `lv` na régua (px acima do pé).
static func gauge_y(lv: float) -> float:
	return -14.0 - roundf(remap(lv, 0.24, 0.78, 0.0, 44.0)) * 2.0
