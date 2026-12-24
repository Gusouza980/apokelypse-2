class_name WhirlMarks
extends Node2D

## Marcas das Ilhas Redemoinho (dois nós para tudo): no chão, o emblema da gruta de destino que gira no olho de cada redemoinho, as
## setas que mostram para onde ele puxa e o anel de contagem da troca; por cima da horda, a placa do destino, a pena que gira nele, a
## onda da chegada e as medusas que passam. Só lê o WhirlTide. Cada sinal tem forma própria: a cor nunca é o único.

const INK := Color(0.03, 0.03, 0.08, 0.9)
const PAPER := Color("f1ecdf")
const FOAM := Color("dceaf4")
const WARN := Color("ffd35a")
const JELLY := preload("res://assets/maps/whirl_jelly.png") ## 3 quadros de 20 × 28
const STEPS := 12.0
const JELLIES := 26

var _w: WhirlTide
var _over: Node2D
var _clock := 0.0
var _beat := -1
var _wave_at := Vector2.ZERO
var _wave_t := 9.0
var _burst_k := 0
var _burst_at := Vector2.ZERO
var _burst_t := 9.0
var _home := PackedVector2Array()


func setup(tide: WhirlTide) -> void:
	_w = tide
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
	var rng := RandomNumberGenerator.new()
	rng.seed = 1409
	for i in JELLIES: # mais delas na gruta das medusas
		var r := WhirlLayout.ROOMS[3 if i % 3 == 0 else i % 7]
		_home.append(Vector2(r.x + (rng.randf() - 0.5) * r.z * 1.7, r.y + (rng.randf() - 0.5) * r.w * 1.5) * 32.0)


func wave(at: Vector2) -> void:
	_wave_at = at
	_wave_t = 0.0


func burst(k: int, at: Vector2) -> void:
	_burst_k = k
	_burst_at = at
	_burst_t = 0.0


func _process(delta: float) -> void:
	_clock += delta
	_wave_t += delta
	_burst_t += delta
	var beat := int(_clock * STEPS)
	if beat == _beat:
		return
	_beat = beat
	queue_redraw()
	_over.queue_redraw()


static func snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


func _eye() -> Vector2:
	var cam := get_viewport().get_camera_2d()
	return cam.get_screen_center_position() if cam != null else Vector2.ZERO


func _draw() -> void:
	if not _w.playing():
		return
	var eye := _eye()
	for k in 7:
		var c := WhirlLayout.WHIRLS[k]
		if not RageMarks.seen(c, eye, 160.0):
			continue
		var on := _w.live()
		var hue: Color = WhirlArt.HUES[_w.to[k]]
		if on: # para onde puxa: setas curvas que descem para o olho, no sentido do giro
			pull(self, c, 116.0, _w.angle, _w.way(), hue, _beat)
		var until := _w.until_swap()
		if until < float(_w._w["fade_s"]) + float(_w._w["still_s"]): # contagem: o anel de pedras que se apaga
			var n := ceili(until / (float(_w._w["fade_s"]) + float(_w._w["still_s"])) * 16.0)
			for q in 16:
				var a := -PI * 0.5 + TAU * float(q) / 16.0
				var p := snap(c + Vector2.from_angle(a) * 130.0)
				draw_rect(Rect2(p - Vector2(6, 6), Vector2(12, 12)), INK)
				if q < n:
					draw_rect(Rect2(p - Vector2(4, 4), Vector2(8, 8)), WARN if _beat % 4 < 3 else PAPER)
	if _wave_t < 0.6: # a onda da chegada: anel de cristas que abre
		crest_ring(self, _wave_at, 30.0 + _wave_t / 0.6 * float(_w._w["out_r"]), FOAM, 1.0 - _wave_t)


## Setas em espiral em volta de `c`: mostram o sentido do giro e que ele puxa para dentro.
static func pull(on: CanvasItem, c: Vector2, r: float, turn: float, way: float, hue: Color, beat: int) -> void:
	for arm in 3:
		for q in 3:
			var u := float(q) / 3.0
			var a := turn * 0.5 + TAU * float(arm) / 3.0 + way * u * 0.75
			var p := c + Vector2.from_angle(a) * (r - 22.0 * u)
			var d := Vector2.from_angle(a + way * (PI * 0.5 + 0.45))
			BurnedMarks.chevron(on, snap(p), d, PAPER if (beat / 2 + 30 - q) % 4 == 0 else hue, 9.0)


## Anel de meias-luas de espuma viradas para fora.
static func crest_ring(on: CanvasItem, c: Vector2, r: float, col: Color, a: float) -> void:
	var n := maxi(8, int(r * TAU / 46.0))
	for q in n:
		var b := TAU * float(q) / float(n)
		var mid := c + Vector2.from_angle(b) * r
		on.draw_arc(mid - Vector2.from_angle(b) * 14.0, 18.0, b - 1.0, b + 1.0, 6, Color(INK, a), 9.0)
		on.draw_arc(mid - Vector2.from_angle(b) * 14.0, 18.0, b - 1.0, b + 1.0, 6, Color(col, a), 5.0)


## A pena explode na chegada: raio, floco ou chama, em oito braços.
func _draw_burst() -> void:
	var u := _burst_t / 0.9
	var r := 60.0 + u * float(_w._f["r"]) * 0.8
	for q in 8:
		var d := Vector2.from_angle(TAU * float(q) / 8.0 + 0.2)
		sign_of(_over, _burst_k, _burst_at + d * r, 4.0, Color(WhirlTide.FEATHER_HUES[_burst_k], 1.0 if u < 0.7 else 0.5))


## Sinal da ave em 7 × 7: raio, floco, chama.
static func sign_of(on: CanvasItem, k: int, at: Vector2, px: float, c: Color) -> void:
	const BOLT: Array[String] = ["...##..", "..##...", ".##....", ".#####.", "...##..", "..##...", ".##...."]
	const FLAKE: Array[String] = ["#..#..#", ".#.#.#.", "..###..", "#######", "..###..", ".#.#.#.", "#..#..#"]
	const FLAME: Array[String] = ["...#...", "..##...", "..###..", ".##.##.", ".#...##", "##..##.", ".#####."]
	RageMarks.glyph(on, [BOLT, FLAKE, FLAME][k], at, px, c)


func _draw_over() -> void:
	if not _w.playing():
		return
	var eye := _eye()
	if _burst_t < 0.9:
		_draw_burst()
	for i in _home.size(): # medusas que passam: só paisagem, translúcidas e sem beira de aviso
		var p := _home[i] + Vector2(sin(_clock * 0.21 + i * 1.7) * 90.0, cos(_clock * 0.16 + i * 2.3) * 60.0 - 50.0)
		if RageMarks.seen(p, eye):
			var f := (_beat / 4 + i) % 4
			_over.draw_texture_rect_region(JELLY, Rect2(snap(p) - Vector2(20, 28), Vector2(40, 56)), Rect2((f if f < 3 else 1) * 20, 0, 20, 28), Color(1, 1, 1, 0.55))
	for k in 7:
		var c := WhirlLayout.WHIRLS[k]
		if not RageMarks.seen(c, eye, 160.0):
			continue
		var on := _w.live()
		var j := _w.to[k]
		var bob := float(_beat / 5 % 2) * 2.0
		# O destino, por cima da horda: emblema grande no olho. Enquanto gira, é aonde leva agora (no aviso, pisca); parado, o próximo.
		if not on:
			j = _w.next_of(k)
		var dim := not on or (_w.part == WhirlTide.FADE and _beat % 6 >= 4)
		WhirlArt.emblem(_over, j, c + Vector2(0, -6 - bob), 6.0, Color("8d87a8") if dim else WhirlArt.HUES[j])
		if _w.feather >= 0 and _w.feather_at == k:
			var a := _w.angle * 0.6
			var at := snap(c + Vector2(cos(a) * 74.0, sin(a) * 52.0 - 34.0))
			_over.draw_circle(Vector2(at.x, at.y + 44), 12.0, Color(0, 0, 0, 0.35))
			_over.draw_texture_rect_region(WhirlMoves.ART, Rect2(at - Vector2(64, 64), Vector2(128, 128)), Rect2((4 + _w.feather) * 64, 320, 64, 64))
	if _w.riding < 0 and _w.feather >= 0: # de longe: a seta que diz a direção da gruta da pena, junto do jogador
		var player := get_tree().get_first_node_in_group("player") as Node2D
		if player != null:
			var way := WhirlLayout.WHIRLS[_w.feather_at] - player.global_position
			if way.length() > 460.0:
				var d := way.normalized()
				var at := player.global_position + Vector2(0, -20) + d * 92.0
				BurnedMarks.chevron(_over, snap(at + d * float(_beat % 4) * 2.0), d, WhirlTide.FEATHER_HUES[_w.feather], 13.0)
