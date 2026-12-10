extends Control

## Entrada do Mewtwo, no relógio do jogo antigo.
## 0–3,5 s: vinheta, título e clarão. Depois o teleporte para o laboratório
## e a cena local de 17,7 s (lab-fx.js). A luta só começa no fim.
## Visual: docs/plans/2026-11-29-mewtwo-surgimento-epico.md. Véu, raios do título, breu com
## buracos de luz e compressão do ar ficam num shader de tela (lab_shade), atrás deste _draw.
## Na Caverna Cerúlea (plano kanto, fatia K7; SiteTheme.mewtwo_arena "cave") a arena é o santuário de cristal (lab_arena `cave`)
## e o título diz onde se está.

signal finished

const PORT := 3.5
const END := 21.2
const TITLE := Color("#f2e6ff")
const MAIN := Color("#c9a6ff")
const SHADOW := Color("#2a1848")
const SHADE_SHADER := preload("res://shaders/lab_shade.gdshader")
const CameraFollow := preload("res://scripts/camera_follow.gd")
const MAX_LIGHTS := 24

var _on := false
var _t := 0.0
var _ported := false
var _flash := 0.0
var _flash_col := Color.WHITE
var _shake := 0.0
var _cam := Vector2.ZERO
var _zoom := 1.0
var _base_zoom := Vector2.ONE
var _lab: Node2D
var _camera: Camera2D
var _skip_to := -1.0
var _shade: ColorRect
var _shade_mat: ShaderMaterial
var _light_pos := PackedVector4Array()
var _light_col := PackedVector4Array()
var _light_screen := PackedVector4Array()
## Arena da vez (SiteTheme.mewtwo_arena: "lab" ou "cave") e o subtítulo do título.
var _cave := false
var _where := "Laboratório da Ilha Nova"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	_light_pos.resize(MAX_LIGHTS)
	_light_col.resize(MAX_LIGHTS)
	_light_screen.resize(MAX_LIGHTS)
	_shade = ColorRect.new()
	_shade.name = "Shade"
	_shade.show_behind_parent = true
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shade_mat = ShaderMaterial.new()
	_shade_mat.shader = SHADE_SHADER
	_shade.material = _shade_mat
	add_child(_shade)


func play() -> void:
	if _on:
		return
	_t = 0.0
	_ported = false
	_flash = 0.0
	_shake = 0.9
	_cave = SiteTheme.current().mewtwo_arena == "cave"
	_where = "Fundo da Caverna Cerúlea" if _cave else "Laboratório da Ilha Nova"
	_skip_to = -1.0
	_on = true
	visible = true
	_fit()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	_camera = player.get_node_or_null("Camera") if player else null
	if _camera:
		_base_zoom = CameraFollow.zoom_for(get_viewport().get_visible_rect().size)
		_cam = _camera.global_position
		_zoom = 1.0
	_hide_hud(true)
	queue_redraw()


func clock() -> float:
	return _t


func skip() -> void:
	if _on:
		_skip_to = END - 0.05


func seek(t: float) -> void:
	if _on:
		_skip_to = t


func _unhandled_input(event: InputEvent) -> void:
	if not _on or not OS.is_debug_build():
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if key.keycode == KEY_SPACE or key.keycode == KEY_ESCAPE or key.keycode == KEY_ENTER:
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _on:
		return
	_fit()
	var prev := _t
	if _skip_to >= 0.0:
		_t = _skip_to
		_skip_to = -1.0
	else:
		_t += delta
	_shake = maxf(0.0, _shake - delta * 1.6)
	_flash = maxf(0.0, _flash - delta * 1.4)
	_cross(prev, _t, delta)
	if _ported and _lab:
		var local := _t - PORT
		_lab.call("set_local", local, delta)
		var shot: Dictionary = _lab.call("camera_at", local)
		var aim: Vector2 = shot["at"]
		if prev < PORT or _t - prev > 0.25:
			_cam = aim
			_zoom = float(shot["zoom"])
		else:
			var k := 1.0 - exp(-4.5 * delta)
			_cam = _cam.lerp(aim, k)
			_zoom = lerpf(_zoom, float(shot["zoom"]), k)
		_apply_camera()
	else:
		_apply_camera()
	if _t >= END:
		_finish()
		return
	_update_shade()
	queue_redraw()


func _cross(prev: float, now: float, _dt: float) -> void:
	if prev < 0.01 and now >= 0.01:
		_shake = 0.9
	if prev < 3.2 and now >= 3.2:
		_flash = 0.9
		_flash_col = TITLE
	if prev < PORT and now >= PORT and not _ported:
		_arrive()
	var local_prev := prev - PORT
	var local_now := now - PORT
	if not _ported:
		return
	if local_prev < 2.45 and local_now >= 2.45:
		_shake = maxf(_shake, 0.35)
	if local_prev < 5.05 and local_now >= 5.05:
		_shake = maxf(_shake, 0.4)
	if local_prev < 9.1 and local_now >= 9.1:
		_shake = maxf(_shake, 0.4)
	if local_prev < 10.0 and local_now >= 10.0:
		_shake = maxf(_shake, 0.8)
		_flash = maxf(_flash, 0.28)
		_flash_col = Color("#d8c0ff")
	if local_prev < 11.8 and local_now >= 11.8:
		_flash = maxf(_flash, 0.18)
		_flash_col = TITLE
	if local_prev < 13.8 and local_now >= 13.8:
		_shake = 1.1
		_flash = maxf(_flash, 0.3)
		_flash_col = Color("#e6d4ff")
	if local_prev < 15.6 and local_now >= 15.6:
		_shake = 1.15
		_flash = maxf(_flash, 0.22)
		_flash_col = Color("#e6d4ff")


func _arrive() -> void:
	_ported = true
	var world := get_tree().get_first_node_in_group("world")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if world == null or player == null:
		return
	_sweep()
	_lab = Node2D.new()
	_lab.name = "LabArena"
	_lab.set_script(preload("res://scripts/lab_arena.gd"))
	_lab.set("cave", _cave)
	world.add_child(_lab)
	var center := Vector2.ZERO
	_lab.call("arm", center)
	player.global_position = center + Vector2(0, 210)
	player.set("velocity", Vector2.ZERO)
	var sprite := player.get_node_or_null("Sprite")
	if sprite:
		sprite.set("facing", 4)
		if sprite.has_method("_apply_frame"):
			sprite.call("_apply_frame")
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map and map.has_method("open_disc"):
		map.call("open_disc", center, 24.0 * 32.0)
	if _camera:
		_camera.top_level = true
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS


func _finish() -> void:
	_on = false
	visible = false
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _lab and _lab.has_method("settle"):
		_lab.call("settle")
	if _camera:
		_camera.top_level = false
		_camera.position = Vector2.ZERO
		_camera.zoom = _base_zoom
		_camera.process_mode = Node.PROCESS_MODE_INHERIT
	_hide_hud(false)
	finished.emit()


func _apply_camera() -> void:
	if _camera == null:
		return
	# Tremor contínuo (soma de senos) em vez de um salto aleatório por quadro: mesma amplitude
	# (10 px × _shake) e os mesmos gatilhos, sem serrilhado.
	var kick := Vector2(
		sin(_t * 47.3) * 0.6 + sin(_t * 29.1 + 1.3) * 0.4,
		sin(_t * 41.7 + 2.1) * 0.6 + sin(_t * 23.9 + 0.4) * 0.4) * 10.0 * _shake
	if _ported:
		_camera.global_position = _cam + kick
		_camera.zoom = _base_zoom * _zoom
	else:
		_camera.position = kick


func _hide_hud(hidden: bool) -> void:
	var run := get_parent().get_parent() if get_parent() else null
	var root := run.get_parent() if run else null
	var hud := root.get_node_or_null("HUD") if root else null
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = not hidden


func _sweep() -> void:
	for node in Combat.enemy_nodes():
		node.queue_free()
	var horde := Combat.horde()
	if horde:
		horde.clear()
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	for child in world.get_children():
		var scr := child.get_script() as Script
		if scr == null:
			continue
		var path := scr.resource_path
		if path.ends_with("xp_gem.gd") or path.ends_with("pickups.gd") or path.ends_with("boss_shot.gd") or path.ends_with("bomb_flash.gd"):
			child.queue_free()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = view
	# A janela pode mudar de tamanho no meio da entrada: o zoom de repouso é o da vista de agora.
	if _camera:
		_base_zoom = CameraFollow.zoom_for(view)


func _update_shade() -> void:
	var box := size
	var m := _shade_mat
	m.set_shader_parameter("view", box)
	m.set_shader_parameter("clock", _t)
	var veil := clampf(_t / 1.0, 0.0, 1.0) * 0.86 if _t < PORT + 0.1 else 0.0
	m.set_shader_parameter("veil", veil)
	m.set_shader_parameter("title_a", _title_alpha())
	m.set_shader_parameter("rot", _t * 0.22)
	m.set_shader_parameter("title_at", _title_at())
	var dark := 0.0
	var n := 0
	var surge := 0.0
	if _ported and _lab:
		var L := _t - PORT
		dark = float(_lab.call("darkness", L))
		n = int(_lab.call("lights", L, _light_pos, _light_col))
		var zoom := _camera.zoom.x if _camera else 1.0
		for i in n:
			var w := _light_pos[i]
			var at := _screen(Vector2(w.x, w.y))
			_light_screen[i] = Vector4(at.x, at.y, w.z * zoom, w.w)
		surge = float(_lab.call("surge", L))
		m.set_shader_parameter("focus", _screen((_lab as Node2D).global_position + Vector2(0, -40)))
	m.set_shader_parameter("dark", dark)
	m.set_shader_parameter("light_n", n)
	m.set_shader_parameter("lights", _light_screen)
	m.set_shader_parameter("light_cols", _light_col)
	m.set_shader_parameter("surge", surge)


func _title_alpha() -> float:
	return clampf((_t - 0.55) / 0.45, 0.0, 1.0) * clampf((3.35 - _t) / 0.35, 0.0, 1.0)


func _title_at() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.36)


func _draw() -> void:
	if not _on:
		return
	var box := size
	var a := _title_alpha()
	if a > 0.0:
		var center := _title_at()
		# o título entra com um leve zoom e brilha em volta (camadas de texto deslocadas)
		var grow := 1.0 + 0.08 * (1.0 - _ease_out(clampf((_t - 0.55) / 0.6, 0.0, 1.0)))
		var big := int(36.0 * _ui() * grow)
		var small := int(16.0 * _ui())
		for k in 8:
			var off := Vector2.from_angle(TAU * float(k) / 8.0) * 3.0 * _ui()
			_text("MEWTWO", center + off, big, MAIN, a * 0.22)
		_text("MEWTWO", center + Vector2(0, 3), big, SHADOW, a * 0.9)
		_text("MEWTWO", center, big, TITLE, a)
		_text(_where, center + Vector2(0, 35.0 * _ui()), small, SHADOW, a * 0.9)
		_text(_where, center + Vector2(0, 34.0 * _ui()), small, MAIN, a)
		var line := 150.0 * _ui() * _ease_out(clampf((_t - 0.7) / 0.6, 0.0, 1.0))
		var ly := center.y + 12.0 * _ui()
		_hgrad(Rect2(center.x - line, ly, line, 2), Color(MAIN.r, MAIN.g, MAIN.b, 0.0), Color(TITLE.r, TITLE.g, TITLE.b, a))
		_hgrad(Rect2(center.x, ly, line, 2), Color(TITLE.r, TITLE.g, TITLE.b, a), Color(MAIN.r, MAIN.g, MAIN.b, 0.0))
	if _ported and _lab:
		var bars := float(_lab.call("bars", _t - PORT))
		if bars > 0.01:
			var bh := box.y * 0.11 * bars
			draw_rect(Rect2(0, 0, box.x, bh), Color(0, 0, 0, bars))
			draw_rect(Rect2(0, box.y - bh, box.x, bh), Color(0, 0, 0, bars))
			_hgrad(Rect2(0, bh, box.x * 0.5, 1), Color(MAIN.r, MAIN.g, MAIN.b, 0.0), Color(MAIN.r, MAIN.g, MAIN.b, 0.35 * bars))
			_hgrad(Rect2(box.x * 0.5, bh, box.x * 0.5, 1), Color(MAIN.r, MAIN.g, MAIN.b, 0.35 * bars), Color(MAIN.r, MAIN.g, MAIN.b, 0.0))
			_hgrad(Rect2(0, box.y - bh - 1.0, box.x * 0.5, 1), Color(MAIN.r, MAIN.g, MAIN.b, 0.0), Color(MAIN.r, MAIN.g, MAIN.b, 0.35 * bars))
			_hgrad(Rect2(box.x * 0.5, box.y - bh - 1.0, box.x * 0.5, 1), Color(MAIN.r, MAIN.g, MAIN.b, 0.35 * bars), Color(MAIN.r, MAIN.g, MAIN.b, 0.0))
		var eye: Dictionary = _lab.call("eyes")
		if float(eye.get("k", 0.0)) > 0.02:
			_draw_eyes(eye)
	if _flash > 0.0:
		draw_rect(Rect2(Vector2.ZERO, box), Color(_flash_col.r, _flash_col.g, _flash_col.b, _flash))
	if OS.is_debug_build() and _t > 1.2 and _t < END - 1.0:
		_text("Espaço pula a entrada", Vector2(box.x - 150.0, box.y - 28.0), 14, Color(0.85, 0.78, 0.94, 0.7), 1.0)


## Olhos acesos: fenda branca com halo roxo e um reflexo horizontal (lab-fx.js drawLight).
func _draw_eyes(eye: Dictionary) -> void:
	var k := float(eye["k"]) * (0.85 + 0.15 * sin(_t * 9.0))
	var zoom := _camera.zoom.x if _camera else 1.0
	var mid := (_screen(eye["a"]) + _screen(eye["b"])) * 0.5
	var flare := 110.0 * zoom
	var hot := Color(0.92, 0.84, 1.0, 0.7 * k)
	var cold := Color(0.67, 0.43, 1.0, 0.0)
	_hgrad(Rect2(mid.x - flare, mid.y - 1.0, flare, 3), cold, hot)
	_hgrad(Rect2(mid.x, mid.y - 1.0, flare, 3), hot, cold)
	for key in ["a", "b"]:
		var at := _screen(eye[key])
		draw_rect(Rect2(at + Vector2(-16, -5), Vector2(32, 10)), Color(0.6, 0.35, 1.0, 0.18 * k))
		draw_rect(Rect2(at + Vector2(-12, -3), Vector2(24, 6)), Color(0.75, 0.47, 1.0, 0.5 * k))
		draw_rect(Rect2(at + Vector2(-10, -2), Vector2(20, 4)), Color(0.75, 0.47, 1.0, 0.85 * k))
		draw_rect(Rect2(at + Vector2(-4, -2), Vector2(8, 4)), Color(1, 1, 1, k))


## Retângulo com degradê horizontal.
func _hgrad(r: Rect2, left: Color, right: Color) -> void:
	draw_polygon(
		PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]),
		PackedColorArray([left, right, right, left]))


func _ease_out(u: float) -> float:
	return 1.0 - pow(1.0 - clampf(u, 0.0, 1.0), 3.0)


func _screen(world: Vector2) -> Vector2:
	if _camera == null:
		return world
	return (world - _camera.global_position) * _camera.zoom + size * 0.5


func _ui() -> float:
	return clampf(minf(size.x / 1280.0, size.y / 720.0), 0.75, 1.4)


func _text(text: String, at: Vector2, font_size: int, color: Color, alpha: float) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	var ink := color
	ink.a *= alpha
	font.draw_string(get_canvas_item(), Vector2(at.x - width * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, ink)
