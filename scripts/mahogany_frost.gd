class_name MahoganyFrost
extends Node2D

## Desenho do frio de Mahogany (J11), na casa e na arena, em três nós: o chão (anel do estouro, com pontas; poça que vira gelo; rumo da
## rajada), o ar (a casca no corpo do jogador, os quatro cristais que a contam, os blocos de gelo da horda, os
## riscos da rajada). O fogo dos fogareiros é do MahoganyFire. Só lê a MahoganyShell e o que MahoganyCold ou arena_mahogany.gd põem aqui. Nada depende só de cor: o gelo sobe
## pelo corpo, os cristais se enchem um a um, a palavra MEXA-SE aparece e o bloco treme.

const SHELL := preload("res://assets/maps/mahogany_shell.png")
const C := 32.0
const STEPS := 12.0
const INK := Color(0.06, 0.07, 0.16, 0.9)
const PALE := Color("f0ffff")
const ICE := Color("5aaaca")
const DEEP := Color("1a3a64")
const BLAST_S := 0.42
const ICED := 200 ## teto de blocos da horda
const STREAKS := 34

var shell: MahoganyShell
var on := true
var fires: Array[MahoganyFire] = [] ## um por fogareiro, no mundo
var burst_r := PackedFloat32Array([0, 0, 90, 150]) ## alcance do estouro por estágio
## Horda em blocos: onde (o dono atualiza), s que faltam.
var iced_at := PackedVector2Array()
var iced_t := PackedFloat32Array()
var iced := 0
## Rajada: rumo e força (0 nada; até 1 aviso e depois vento).
var wind := Vector2.ZERO
var wind_k := 0.0
var _clock := 0.0
var _beat := 0
var _over: Node2D
var _font: Font
var _blast_at := PackedVector2Array()
var _blast_r := PackedFloat32Array()
var _blast_t := PackedFloat32Array()
var _seed := PackedVector2Array()
var _player: Node2D
var _half := 22.0 ## meia largura do corpo do jogador, em px
var _tall := 48.0


## `hearths`: pés dos fogareiros; `wick`: px do pé ao bico do fogo; `world`: nó em que a profundidade é ordenada.
func setup(s: MahoganyShell, hearths: PackedVector2Array, wick: float, world: Node) -> void:
	shell = s
	for foot in hearths:
		var f := MahoganyFire.new()
		world.add_child(f)
		f.setup(foot, wick)
		fires.append(f)
	iced_at.resize(ICED)
	iced_t.resize(ICED)
	for k in STREAKS:
		_seed.append(Vector2(fposmod(float(k) * 0.618034, 1.0), fposmod(float(k) * 0.381966 * 7.0, 1.0)))
	_font = ThemeDB.fallback_font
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


func _exit_tree() -> void:
	for f in fires:
		if is_instance_valid(f):
			f.queue_free()


func burst(at: Vector2, r: float) -> void:
	_blast_at.append(at)
	_blast_r.append(r)
	_blast_t.append(BLAST_S)


func _process(delta: float) -> void:
	_clock += delta
	_beat = int(_clock * STEPS)
	for i in range(_blast_t.size() - 1, -1, -1):
		_blast_t[i] -= delta
		if _blast_t[i] <= 0.0:
			_blast_t.remove_at(i)
			_blast_at.remove_at(i)
			_blast_r.remove_at(i)
	queue_redraw()
	_over.queue_redraw()


static func _snap(p: Vector2) -> Vector2:
	return (p * 0.5).round() * 2.0


func _cell(col: int, row: int, foot: Vector2, up := 58.0, tint := Color.WHITE) -> void:
	_over.draw_texture_rect_region(SHELL, Rect2(_snap(foot) - Vector2(C, up), Vector2(64, 64)), Rect2(col * C, row * C, C, C), tint)


func _draw() -> void:
	# O estouro: coroa de pontas de gelo que corre para fora até o alcance exato.
	for i in _blast_t.size():
		var u := 1.0 - _blast_t[i] / BLAST_S
		var r := _blast_r[i] * minf(1.0, u * 2.2)
		var n := int(_blast_r[i] / 7.0)
		for k in n:
			var d := Vector2.from_angle(TAU * float(k) / float(n) + float(k % 3) * 0.05)
			var from := r * (0.30 + 0.55 * u) if k % 2 == 0 else r * 0.75
			AzaleaMarks.strand(self, _blast_at[i] + d * from, _blast_at[i] + d * r, INK, 8)
			AzaleaMarks.strand(self, _blast_at[i] + d * from, _blast_at[i] + d * r, PALE if k % 2 == 0 else ICE, 4)
	if shell == null or not on or shell.stage < 2 or shell.stage > 3 or _hero() == null:
		return
	# Alcance do estouro que a casca já rende: tracejado no chão.
	var at := _player.global_position
	var reach := radius_of(shell.stage)
	var dash := 28
	for k in dash:
		if k % 2 == (_beat / 4) % 2:
			var a := Vector2.from_angle(TAU * k / dash) * reach
			var b := Vector2.from_angle(TAU * (k + 0.8) / dash) * reach
			AzaleaMarks.strand(self, at + a, at + b, INK, 6)
			AzaleaMarks.strand(self, at + a, at + b, PALE, 2)


func radius_of(stage: int) -> float:
	return burst_r[clampi(stage, 0, 3)]


func _hero() -> Node2D:
	if _player == null or not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player") as Node2D
		if _player != null:
			_measure()
	return _player


## Meia largura e altura do corpo na folha, uma vez: a casca veste qualquer Pokémon.
func _measure() -> void:
	var spr := _player.get("body_sprite") as Sprite2D
	if spr == null or spr.texture == null:
		return
	var img := spr.texture.get_image()
	var size := Vector2i(img.get_width() / maxi(1, spr.hframes), img.get_height() / maxi(1, spr.vframes))
	var used := img.get_region(Rect2i(Vector2i.ZERO, size)).get_used_rect()
	if used.size.x > 0:
		_half = clampf(used.size.x * 0.5 * absf(spr.global_scale.x), 18.0, 60.0)
		_tall = clampf(used.size.y * absf(spr.global_scale.y), 36.0, 120.0)


func _draw_over() -> void:
	var cam := get_viewport().get_camera_2d()
	var mid := cam.get_screen_center_position() if cam != null else Vector2.ZERO
	for k in iced:
		if absf(iced_at[k].x - mid.x) > 760.0 or absf(iced_at[k].y - mid.y) > 480.0:
			continue
		var late := iced_t[k] < 0.5
		_cell(k % 3, 2, iced_at[k] + Vector2(2.0 * float(_beat % 2) if late else 0.0, 6))
	for i in _blast_t.size(): # lascas no ar
		var u := 1.0 - _blast_t[i] / BLAST_S
		for k in 12:
			var d := Vector2.from_angle(TAU * float(k) / 12.0 + 0.2)
			_cell(3 + (k + _beat) % 4, 2, _blast_at[i] + d * _blast_r[i] * minf(1.0, u * 1.8) - Vector2(0, sin(u * PI) * 26.0), 32.0)
	if wind_k > 0.0:
		_draw_wind(mid)
	if on and shell != null and _hero() != null and _player.visible:
		_draw_shell()


## O corpo do jogador: sopro, gelo nos pés, gelo até o peito, bloco.
func _draw_shell() -> void:
	var s := shell.stage
	if s <= 0 and shell.cold < 0.35:
		return
	var p := _snap(_player.global_position)
	var foot := p + Vector2(0, 14)
	if s >= 4:
		var shake := 2.0 * float(_beat % 2) - 1.0
		var w := maxf(96.0, roundf((_half * 2.0 + 26.0) / 48.0) * 48.0)
		_over.draw_texture_rect_region(SHELL, Rect2(foot + Vector2(-w * 0.5 + shake * 2.0, -w * 1.25 + 8.0), Vector2(w, w * 1.25)), Rect2(48 if shell.frozen < 0.6 else 0, 96, 48, 60))
		return
	if s <= 1: # sopro que sai da boca e sobe
		var f := (_beat / 3) % 5
		if f < 4:
			_cell((6 + f) % 8, (6 + f) / 8, p + Vector2(18, -_tall * 0.45 - 5.0 * f), 40.0)
	else:
		# Cristais em volta do corpo: os de trás primeiro, os da frente por cima.
		var ring := 6 if s == 2 else 9
		var size := 0 if s == 2 else 1
		var tremble := 2.0 * float(_beat % 2) if shell.urgency() > 0.35 else 0.0
		for k in ring:
			var a := PI * (0.02 + 0.96 * float(k) / float(ring - 1)) # arco da frente
			var q := foot + Vector2(cos(a) * (_half + 2.0), sin(a) * 9.0 - 4.0)
			var tall := size + (1 if s == 3 and k % 2 == 0 else 0)
			_cell(tall * 2 + (1 if q.x > p.x else 0), 0, q + Vector2(tremble if k % 2 == 0 else -tremble, 0), 58.0)
		if s == 3: # e um cinturão mais alto
			for k in 5:
				var a := PI * (0.10 + 0.8 * float(k) / 4.0)
				_cell((k % 2), 0, foot + Vector2(cos(a) * _half, sin(a) * 7.0 - 24.0 - tremble), 58.0)
	_draw_meter(p - Vector2(0, _tall * 0.75 + 30.0), s)


## Quatro cristais sobre a cabeça, que se enchem um a um; no terceiro, a palavra.
func _draw_meter(at: Vector2, s: int) -> void:
	for k in 4:
		var c := _snap(at + Vector2((float(k) - 1.5) * 18.0, 0))
		var full := clampf(shell.cold - float(k), 0.0, 1.0)
		var big := k == 3
		var h := 9.0 if big else 7.0
		_gem(c, h + 3.0, INK)
		_gem(c, h, Color("3b4a72"))
		if full > 0.0:
			_gem(c, maxf(2.0, roundf(h * full)), PALE if s < 3 or _beat % 4 < 2 else Color("ff8a5c"))
	if s == 3:
		var hop := 4.0 if _beat % 6 < 3 else 0.0
		var text := "MEXA-SE!"
		var w := _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		var q := (at + Vector2(-w * 0.5, -16.0 - hop)).round()
		_over.draw_string_outline(_font, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 7, Color("10142c"))
		_over.draw_string(_font, q, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)


func _gem(c: Vector2, h: float, color: Color) -> void:
	var y := -h
	while y <= h:
		var w := h - absf(y) * 0.9 + 1.0
		_over.draw_rect(Rect2((c.x - w * 0.7) , c.y + y, w * 1.4, 2.0), color)
		y += 2.0


## Rajada: no aviso, setas paradas que piscam na beira de onde ela vem; no vento, riscos compridos e esparsos.
func _draw_wind(mid: Vector2) -> void:
	var n := Vector2(-wind.y, wind.x)
	if wind_k < 1.0:
		for k in 5:
			var at := mid - wind * (300.0 - 40.0 * float(_beat % 4)) * Vector2(1.5, 1.0) + n * (float(k) - 2.0) * 110.0
			AzaleaMarks.chevron(_over, at, wind, PALE if (_beat / 2 + k) % 2 == 0 else ICE, 8.0)
			AzaleaMarks.chevron(_over, at - wind * 26.0, wind, ICE, 6.0)
		return
	for k in STREAKS:
		var run := fposmod(_seed[k].x + _clock * (0.62 + 0.3 * _seed[k].y), 1.0)
		var at := mid + wind * (run * 1500.0 - 750.0) + n * ((_seed[k].y - 0.5) * 1300.0 + 14.0 * sin(run * 9.0 + k))
		var long := 40.0 + 50.0 * _seed[k].x
		AzaleaMarks.strand(_over, at, at - wind * long, Color(0.72, 0.86, 0.96, 0.55), 2)
		_over.draw_rect(Rect2(_snap(at), Vector2(4, 4)), Color(1, 1, 1, 0.85))
