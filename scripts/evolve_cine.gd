extends Control

## Cinemática de evolução, no tempo do jogo antigo (evolve.js): 5,4 s.
## A energia converge, a silhueta fica branca, pulsa entre as duas formas,
## o clarão troca o sprite e o nome novo entra letra a letra.

signal finished

const CHARGE := 1.0
const PULSE := 3.0
const NAME_AT := 3.5
const END := 5.4
const FOOT := 70.0
const SPR := 3.0

var _on := false
var _t := 0.0
var _hit := 0.0
var _shake := 0.0
var _burst := false
var _from := 0
var _to := 0
var _from_name := ""
var _to_name := ""
var _col := Color("ffd23f")
var _phase := 0.0
var _rings := 0
var _bits: Array[Dictionary] = []
var _meta: Dictionary = {}
var _sheets: Dictionary = {}
var _whites: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if parsed is Dictionary:
		_meta = parsed


func play(from_dex: int, to_dex: int, from_name: String, to_name: String, color: Color) -> void:
	Sfx.ui(Sfx.EVOLVE)
	_from = from_dex
	_to = to_dex
	_from_name = from_name
	_to_name = to_name
	_col = color
	_t = 0.0
	_hit = 0.0
	_shake = 0.0
	_burst = false
	_phase = 0.0
	_rings = 0
	_bits.clear()
	_on = true
	visible = true
	mouse_filter = Control.MOUSE_FILTER_STOP
	queue_redraw()


func _process(delta: float) -> void:
	if not _on:
		return
	if _hit > 0.0:
		_hit -= delta
		queue_redraw()
		return
	_t += delta
	_shake = maxf(0.0, _shake - delta * 2.2)
	var foot := _center()
	if _t < PULSE:
		var rate := 70.0 if _t < CHARGE else 110.0
		var n := int(rate * delta)
		for _i in n:
			var ang := randf() * TAU
			var dist := 180.0 + randf() * 160.0
			_bits.append({
				"p": foot + Vector2.from_angle(ang) * dist,
				"v": Vector2.ZERO,
				"pull": 520.0 + randf() * 300.0,
				"c": _col if randf() < 0.55 else Color.WHITE,
				"s": 3.0 + randf() * 3.0,
				"life": 1.4,
				"age": 0.0,
			})
	if _t > CHARGE and _t < PULSE:
		var prog := (_t - CHARGE) / (PULSE - CHARGE)
		_phase += delta * (6.0 + prog * 34.0)
		var peak := int(_phase / TAU)
		if peak > _rings:
			_rings = peak
			_bits.append({"p": foot, "v": Vector2.ZERO, "pull": 0.0, "c": Color.WHITE, "s": 8.0, "life": 0.7, "age": 0.0, "ring": true})
	if not _burst and _t >= PULSE:
		_burst = true
		_hit = 0.09
		_shake = 1.0
		var boom := _center()
		for _i in 90:
			var ang := randf() * TAU
			var sp := 140.0 + randf() * 420.0
			_bits.append({
				"p": boom,
				"v": Vector2.from_angle(ang) * sp,
				"pull": 0.0,
				"c": _col if randf() < 0.5 else (Color.WHITE if randf() < 0.5 else Color("ffe9a0")),
				"s": 3.0 + randf() * 4.0,
				"life": 0.9 + randf() * 0.9,
				"age": 0.0,
			})
	_step_bits(delta, foot)
	if _t >= END:
		_on = false
		visible = false
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		finished.emit()
		return
	queue_redraw()


func _draw() -> void:
	if not _on:
		return
	var box := size
	var dark := clampf(_t * 1.2, 0.0, 0.9) if _t < PULSE else 0.9 * clampf(1.0 - (_t - 3.6) / 1.4, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, box), Color(6.0 / 255.0, 5.0 / 255.0, 16.0 / 255.0, dark))
	var k := maxf(0.55, minf(box.x / 640.0, box.y / 400.0))
	var z := _zoom()
	var shake := Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * 6.0 * _shake * k
	draw_set_transform(box * 0.5 + shake, 0.0, Vector2(k * z, k * z))
	var foot := _center()
	draw_colored_polygon(_ellipse(Vector2(0, FOOT + 2), 54, 11), Color(0, 0, 0, 0.35))
	if _t < CHARGE:
		var u := _t / CHARGE
		var jx := sin(_t * 60.0) * 2.5 * u
		_paint(_from, Vector2(jx, FOOT), Vector2(SPR, SPR), 1.0, u * u * 0.8)
	elif _t < PULSE:
		var prog := (_t - CHARGE) / (PULSE - CHARGE)
		var mix := clampf(_ease(prog) + 0.5 * sin(_phase) * (1.0 - prog), 0.0, 1.0)
		var sq := sin(_phase * 0.5)
		var grow := 1.0 + 0.18 * _ease(prog)
		var kx := grow * (1.0 + 0.07 * sq * (1.0 - prog * 0.4)) * SPR
		var ky := grow * (1.0 - 0.07 * sq * (1.0 - prog * 0.4)) * SPR
		_paint(_from, Vector2(0, FOOT), Vector2(kx, ky), 1.0 - mix, 1.0)
		_paint(_to, Vector2(0, FOOT), Vector2(kx, ky), mix, 1.0)
		_rays(foot, 14, 50.0, 50.0 + 150.0 * prog, _t * 0.8, Color(1, 1, 1, 0.18 + prog * 0.5))
	else:
		var u := _t - PULSE
		var bounce := 1.0 + 0.38 * exp(-5.5 * u) * cos(15.0 * u)
		var jump := maxf(0.0, exp(-6.0 * u) * sin(u * 22.0)) * 24.0
		var white := clampf(1.0 - u / 0.9, 0.0, 1.0)
		_paint(_to, Vector2(0, FOOT - jump), Vector2(SPR / sqrt(bounce), bounce * SPR), 1.0, white)
		_rays(foot, 18, 40.0 + u * 120.0, 80.0 + u * 380.0, 0.2, Color(1, 1, 1, 0.7 * white))
		_rays(foot, 10, 30.0 + u * 90.0, 60.0 + u * 280.0, 0.5, Color(_col.r, _col.g, _col.b, 0.8 * clampf(1.0 - u / 1.1, 0.0, 1.0)))
		draw_arc(foot, 20.0 + u * 520.0, 0.0, TAU, 48, Color(1, 1, 1, clampf(1.0 - u / 1.2, 0.0, 1.0)), 4.0, true)
		draw_arc(foot, 10.0 + u * 360.0, 0.0, TAU, 40, Color(_col.r, _col.g, _col.b, clampf(1.0 - u, 0.0, 1.0)), 6.0, true)
	for bit in _bits:
		var info: Dictionary = bit
		var life := float(info["life"])
		var age := float(info["age"])
		if life <= 0.0:
			continue
		var a := clampf(1.0 - age / life, 0.0, 1.0)
		var c: Color = info["c"]
		c.a *= a
		if bool(info.get("ring", false)):
			draw_arc(info["p"], age / life * 190.0, 0.0, TAU, 32, c, 3.0, true)
		else:
			var s := float(info["s"]) * a
			draw_rect(Rect2(info["p"] - Vector2(s, s) * 0.5, Vector2(s, s)), c)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if _t >= PULSE:
		var flash := clampf(1.0 - (_t - PULSE) / 0.7, 0.0, 1.0)
		if flash > 0.0:
			draw_rect(Rect2(Vector2.ZERO, box), Color(1, 1, 1, flash))
	var font := ThemeDB.fallback_font
	var tk := maxf(0.7, minf(1.3, k))
	var ty := maxf(40.0, box.y * 0.12)
	if _t > 0.2 and _t < PULSE:
		var fade := clampf((_t - 0.2) * 3.0, 0.0, 1.0)
		if _t > PULSE - 0.3:
			fade *= (PULSE - _t) / 0.3
		_text(font, "Evolução!", Vector2(box.x * 0.5, ty), int(26.0 * tk), Color(1, 0.88, 0.3, fade))
	if _t > NAME_AT:
		var n := int(clampf(floor((_t - NAME_AT) / 0.07), 0.0, float(_to_name.length())))
		var shown := _to_name.substr(0, n)
		_text(font, _from_name + "  →", Vector2(box.x * 0.5, ty - 6.0), int(15.0 * tk), Color("cfd8f0"))
		_text(font, shown, Vector2(box.x * 0.5, ty + 30.0 * tk), int(34.0 * tk), _col)


func _paint(dex: int, feet: Vector2, scale: Vector2, alpha: float, white: float) -> void:
	var spec := _spec(dex)
	var w := int(spec.get("w", 32))
	var h := int(spec.get("h", 32))
	var frames := maxi(1, int(spec.get("n", 1)))
	var frame := int(_t * 8.0) % frames
	var tex := _sheet(dex)
	if tex == null:
		return
	var src := Rect2(frame * w, 0, w, h)
	var dest := Rect2(feet.x - float(spec.get("ax", 16)) * scale.x, feet.y - float(spec.get("ay", 24)) * scale.y, float(w) * scale.x, float(h) * scale.y)
	draw_texture_rect_region(tex, dest, src, Color(1, 1, 1, alpha))
	if white > 0.02:
		var mask := _white(dex, frame, src)
		if mask:
			draw_texture_rect(mask, dest, false, Color(1, 1, 1, alpha * white))


func _step_bits(delta: float, foot: Vector2) -> void:
	var kept: Array[Dictionary] = []
	for bit in _bits:
		bit["age"] = float(bit["age"]) + delta
		if float(bit["age"]) >= float(bit["life"]):
			continue
		if not bool(bit.get("ring", false)):
			var pull := float(bit["pull"])
			var pos: Vector2 = bit["p"]
			var vel: Vector2 = bit["v"]
			if pull > 0.0:
				var aim := foot - pos
				if aim.length() > 1.0:
					vel += aim.normalized() * pull * delta
			vel.y += 80.0 * delta if _burst else 0.0
			pos += vel * delta
			bit["p"] = pos
			bit["v"] = vel
		kept.append(bit)
	_bits = kept


func _center() -> Vector2:
	var spec := _spec(_to if _burst else _from)
	return Vector2(0, FOOT - float(spec.get("h", 40)) * SPR * 0.45)


func _zoom() -> float:
	if _t < PULSE:
		return 1.0 + 0.3 * _ease(clampf(_t / PULSE, 0.0, 1.0))
	return 1.3 - 0.3 * _ease(clampf((_t - PULSE) / 1.6, 0.0, 1.0))


func _ease(u: float) -> float:
	return u * u * (3.0 - 2.0 * u)


func _spec(dex: int) -> Dictionary:
	var row: Variant = _meta.get(str(dex), {})
	if row is Dictionary and (row as Dictionary).has("Idle"):
		return (row as Dictionary)["Idle"]
	return {"w": 32, "h": 40, "n": 4, "ax": 16.0, "ay": 24.0}


func _sheet(dex: int) -> Texture2D:
	if _sheets.has(dex):
		return _sheets[dex]
	var path := "res://assets/pokemon/%d/Idle.png" % dex
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_sheets[dex] = tex
	return tex


func _white(dex: int, frame: int, src: Rect2) -> Texture2D:
	var key := "%d:%d" % [dex, frame]
	if _whites.has(key):
		return _whites[key]
	var sheet := _sheet(dex)
	if sheet == null:
		return null
	var image := sheet.get_image()
	if image == null:
		return null
	var cut := image.get_region(Rect2i(src))
	for y in cut.get_height():
		for x in cut.get_width():
			var px := cut.get_pixel(x, y)
			if px.a > 0.15:
				cut.set_pixel(x, y, Color(1, 1, 1, px.a))
	var tex := ImageTexture.create_from_image(cut)
	_whites[key] = tex
	return tex


func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 16:
		var a := TAU * float(i) / 16.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _rays(at: Vector2, count: int, inner: float, outer: float, spin: float, color: Color) -> void:
	for i in count:
		var a := spin + TAU * float(i) / float(count)
		draw_line(at + Vector2.from_angle(a) * inner, at + Vector2.from_angle(a) * outer, color, 2.0)


func _text(font: Font, text: String, at: Vector2, size: int, color: Color) -> void:
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	font.draw_string(get_canvas_item(), Vector2(at.x - width * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
