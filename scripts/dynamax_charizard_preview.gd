extends Node2D

## Tela interativa de preview da spritesheet Idle do Dynamax/Gigantamax Charizard
## (tools/dynamax_charizard/Idle.png, formato SpriteCollab PMD: 96x104, 4 quadros x 8 direções,
## ax = 47.5, ay = 55.5, d = [14, 11, 14, 11] em 1/60 s).
## Renderiza no cenário real da clareira (ClearingMap) na escala exata do jogo (ART = 2.0),
## ao lado de Charmander (#4), Charizard (#6), Moltres (#146) e Eternatus (#890) para validar
## proporção, leitura de silhueta, paleta PMD e ritmo do ciclo Idle.
##
## Controles:
## - Setas ou Q/E ou botões na tela: escolhem entre as 8 direções (0..7)
## - A: liga/desliga rotação automática (turntable pelas 8 direções)
## - R: foca na direção 7 (SW) / 1 (SE) — ângulo icônico da arte oficial de referência
## - Espaço: pausa/continua a animação; < e > (ou , e .) avançam quadro a quadro
## - [ e ]: diminuem/aumentam a velocidade; 1..4 selecionam zoom da câmera
## - C: mostra/esconde Pokémon de comparação (#4, #6, #146, #890)
## - G: mostra/esconde grade da célula (96x104) e cruz da âncora dos pés (ax, ay)
## - B: alterna iluminação entre Clareira (dia) e Raid Dynamax (noite vulcânica)

const PmdSprite := preload("res://scripts/pmd_sprite.gd")
const ClearingMap := preload("res://scripts/clearing_map.gd")

const SHEET_PATH := "res://tools/dynamax_charizard/Idle.png"
const SPRITES_META_PATH := "res://data/sprites_meta.json"
const ART := 2.0
const CELL_W := 96
const CELL_H := 104
const N_FRAMES := 4
const N_ROWS := 8
const AX := 47.5
const AY := 55.5
const DURS: Array[int] = [14, 11, 14, 11]
const GAME_VIEW_W := 1130.0
const CENTER_AT := Vector2(0.0, -48.0)
const TURNTABLE_CYCLES := 2

const DIR_LABELS: Array[String] = [
	"0: Sul (Frente)",
	"1: Sudeste (3/4 Frente-Dir)",
	"2: Leste (Perfil Dir)",
	"3: Nordeste (3/4 Costas-Dir)",
	"4: Norte (Costas)",
	"5: Noroeste (3/4 Costas-Esq)",
	"6: Oeste (Perfil Esq)",
	"7: Sudoeste (3/4 Ref Oficial)",
]
const DIR_SHORT: Array[String] = ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]

var _sheet_tex: Texture2D
var _grade: CanvasModulate
var _dmax_root: Node2D
var _dmax_shadow: Node2D
var _dmax_sprite: Sprite2D
var _overlay: Node2D
var _comp_root: Node2D
var _comp_sprites: Array[PmdSprite] = []
var _cam: Camera2D
var _base_zoom := 1.0
var _zoom_mult := 1.35

var _facing := 7 # Começa no ângulo SW (idêntico à arte de referência enviada!)
var _frame := 0
var _tick_acc := 0.0
var _speed := 1.0
var _paused := false
var _turntable := false
var _completed_loops := 0
var _show_comparisons := true
var _show_guides := false
var _night_raid := false

var _status_label: Label
var _dir_buttons: Array[Button] = []
var _pause_btn: Button
var _turn_btn: Button
var _comp_btn: Button
var _guide_btn: Button
var _mood_btn: Button


class ShadowDisc extends Node2D:
	var rx := 42.0
	var ry := 13.0
	var col := Color(0.0, 0.0, 0.0, 0.34)

	func _draw() -> void:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, ry / maxf(1.0, rx)))
		draw_circle(Vector2.ZERO, rx, col)


class GuideOverlay extends Node2D:
	var show_guides := false

	func _draw() -> void:
		if not show_guides:
			return
		var top_left := -Vector2(AX, AY) * ART
		var sz := Vector2(float(CELL_W), float(CELL_H)) * ART
		draw_rect(Rect2(top_left, sz), Color(0.36, 0.78, 1.0, 0.85), false, 1.0)
		# Cruz da âncora dos pés (0, 0 no espaço do ator = pixel (ax, ay))
		draw_line(Vector2(-16.0, 0.0), Vector2(16.0, 0.0), Color(1.0, 0.3, 0.45, 0.95), 1.5)
		draw_line(Vector2(0.0, -16.0), Vector2(0.0, 16.0), Color(1.0, 0.3, 0.45, 0.95), 1.5)
		draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.92, 0.2, 1.0))


func _ready() -> void:
	y_sort_enabled = true
	_sheet_tex = _load_sheet_texture()

	_grade = CanvasModulate.new()
	_grade.color = Color(0.98, 0.94, 0.88)
	add_child(_grade)

	var map := Node2D.new()
	map.z_index = -2
	map.set_script(ClearingMap)
	add_child(map)

	_build_comparisons()
	_build_dynamax_actor()
	_build_camera()
	_build_hud()
	_apply_frame()


func _load_sheet_texture() -> Texture2D:
	if ResourceLoader.exists(SHEET_PATH):
		var loaded := load(SHEET_PATH) as Texture2D
		if loaded != null:
			return loaded
	var img := Image.load_from_file(ProjectSettings.globalize_path(SHEET_PATH))
	if img != null and not img.is_empty():
		return ImageTexture.create_from_image(img)
	push_error("Não foi possível carregar %s" % SHEET_PATH)
	return null


func _build_dynamax_actor() -> void:
	_dmax_root = Node2D.new()
	_dmax_root.position = CENTER_AT
	add_child(_dmax_root)

	var sh := ShadowDisc.new()
	sh.rx = 46.0
	sh.ry = 14.0
	sh.position = Vector2(0.0, 10.0)
	sh.z_index = -1
	_dmax_shadow = sh
	_dmax_root.add_child(sh)

	_dmax_sprite = Sprite2D.new()
	_dmax_sprite.texture = _sheet_tex
	_dmax_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_dmax_sprite.centered = false
	_dmax_sprite.region_enabled = true
	_dmax_sprite.scale = Vector2(ART, ART)
	_dmax_sprite.position = -Vector2(AX, AY) * ART
	_dmax_root.add_child(_dmax_sprite)

	var ov := GuideOverlay.new()
	ov.z_index = 5
	_overlay = ov
	_dmax_root.add_child(ov)


func _build_comparisons() -> void:
	_comp_root = Node2D.new()
	add_child(_comp_root)

	var raw := FileAccess.get_file_as_string(SPRITES_META_PATH)
	var all_meta: Dictionary = JSON.parse_string(raw) if not raw.is_empty() else {}
	var lineup: Array[Dictionary] = [
		{"dex": 4, "pos": CENTER_AT + Vector2(-185.0, 4.0), "shadow": 14.0},
		{"dex": 6, "pos": CENTER_AT + Vector2(-118.0, 4.0), "shadow": 20.0},
		{"dex": 146, "pos": CENTER_AT + Vector2(142.0, 4.0), "shadow": 30.0},
		{"dex": 890, "pos": CENTER_AT + Vector2(268.0, 4.0), "shadow": 42.0},
	]
	for item in lineup:
		var dex := int(item["dex"])
		var holder := Node2D.new()
		holder.position = item["pos"] as Vector2
		_comp_root.add_child(holder)

		var sh := ShadowDisc.new()
		sh.rx = float(item["shadow"])
		sh.ry = sh.rx * 0.32
		sh.position = Vector2(0.0, 8.0)
		sh.z_index = -1
		holder.add_child(sh)

		var spr := PmdSprite.new()
		holder.add_child(spr)
		if dex != 4 and all_meta.has(str(dex)):
			var entry: Dictionary = all_meta[str(dex)]
			var idle_d: Dictionary = entry.get("Idle", {})
			var walk_d: Dictionary = entry.get("Walk", idle_d)
			spr.use_mon(dex, idle_d, walk_d)
		spr.facing = _facing
		_comp_sprites.append(spr)


func _build_camera() -> void:
	_cam = Camera2D.new()
	_cam.position = CENTER_AT + Vector2(18.0, -24.0)
	_base_zoom = get_viewport().get_visible_rect().size.x / GAME_VIEW_W
	_cam.zoom = Vector2.ONE * (_base_zoom * _zoom_mult)
	add_child(_cam)
	_cam.make_current()


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)

	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(14.0, 12.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.14, 0.88)
	style.border_color = Color(0.90, 0.25, 0.38, 0.85)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 14.0
	style.content_margin_right = 14.0
	style.content_margin_top = 10.0
	style.content_margin_bottom = 10.0
	top_panel.add_theme_stylebox_override("panel", style)
	layer.add_child(top_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	top_panel.add_child(vbox)

	var title := Label.new()
	title.text = "DYNAMAX CHARIZARD — PREVIEW IDLE PMD (96x104 | 8 Direções x 4 Quadros | 14 Cores)"
	title.add_theme_color_override("font_color", Color(1.0, 0.86, 0.38))
	title.add_theme_font_size_override("font_size", 15)
	vbox.add_child(title)

	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color(0.92, 0.95, 1.0))
	_status_label.add_theme_font_size_override("font_size", 13)
	vbox.add_child(_status_label)

	var dir_row := HBoxContainer.new()
	dir_row.add_theme_constant_override("separation", 4)
	vbox.add_child(dir_row)

	var dir_lbl := Label.new()
	dir_lbl.text = "Direção:"
	dir_lbl.add_theme_color_override("font_color", Color(0.70, 0.78, 0.92))
	dir_row.add_child(dir_lbl)

	for i in N_ROWS:
		var b := Button.new()
		b.text = "%d:%s" % [i, DIR_SHORT[i]]
		b.focus_mode = Control.FOCUS_NONE
		var idx := i
		b.pressed.connect(func() -> void:
			_turntable = false
			_set_facing(idx)
		)
		dir_row.add_child(b)
		_dir_buttons.append(b)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 6)
	vbox.add_child(ctrl_row)

	_pause_btn = _make_btn(ctrl_row, "Pausar [Espaço]", _toggle_pause)
	_make_btn(ctrl_row, "< Quadro [,]", func() -> void: _step_frame(-1))
	_make_btn(ctrl_row, "Quadro > [.]", func() -> void: _step_frame(1))
	_turn_btn = _make_btn(ctrl_row, "Giro 360° [A]: OFF", _toggle_turntable)
	_comp_btn = _make_btn(ctrl_row, "Comparação [C]: ON", _toggle_comparisons)
	_guide_btn = _make_btn(ctrl_row, "Âncora/Célula [G]: OFF", _toggle_guides)
	_mood_btn = _make_btn(ctrl_row, "Luz Raid [B]: Clareira", _toggle_mood)

	var hint := Label.new()
	hint.text = "Atalhos: [Q/E ou Setas] Direção  |  [R] Pose Oficial SW  |  [[ / ]] Velocidade  |  [1..4 ou +/-] Zoom"
	hint.add_theme_color_override("font_color", Color(0.64, 0.72, 0.86))
	hint.add_theme_font_size_override("font_size", 12)
	vbox.add_child(hint)


func _make_btn(parent: Container, txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _process(delta: float) -> void:
	for spr in _comp_sprites:
		spr.facing = _facing
		if not _paused:
			spr.advance(delta * _speed)

	if _paused:
		return

	_tick_acc += delta * 60.0 * _speed
	var cur_dur := float(DURS[_frame])
	while _tick_acc >= cur_dur:
		_tick_acc -= cur_dur
		_frame += 1
		if _frame >= N_FRAMES:
			_frame = 0
			if _turntable:
				_completed_loops += 1
				if _completed_loops >= TURNTABLE_CYCLES:
					_completed_loops = 0
					_facing = (_facing + 1) % N_ROWS
		cur_dur = float(DURS[_frame])
		_apply_frame()


func _apply_frame() -> void:
	if _dmax_sprite != null:
		_dmax_sprite.region_rect = Rect2(
			float(_frame * CELL_W),
			float(_facing * CELL_H),
			float(CELL_W),
			float(CELL_H)
		)
	for i in _dir_buttons.size():
		_dir_buttons[i].modulate = Color(1.0, 0.85, 0.45) if i == _facing else Color(1.0, 1.0, 1.0)
	if _pause_btn != null:
		_pause_btn.text = "Continuar [Espaço]" if _paused else "Pausar [Espaço]"
	if _turn_btn != null:
		_turn_btn.text = "Giro 360° [A]: %s" % ("ON" if _turntable else "OFF")
	if _comp_btn != null:
		_comp_btn.text = "Comparação [C]: %s" % ("ON" if _show_comparisons else "OFF")
	if _guide_btn != null:
		_guide_btn.text = "Âncora/Célula [G]: %s" % ("ON" if _show_guides else "OFF")
	if _mood_btn != null:
		_mood_btn.text = "Luz Raid [B]: %s" % ("Noite Raid" if _night_raid else "Clareira")
	if _status_label != null:
		_status_label.text = "%s   |   Quadro %d/%d (d=%d/60s)   |   Velocidade %.2fx   |   Zoom %.2fx   %s" % [
			DIR_LABELS[_facing],
			_frame + 1,
			N_FRAMES,
			DURS[_frame],
			_speed,
			_zoom_mult,
			"[PAUSADO]" if _paused else ""
		]


func _set_facing(dir: int) -> void:
	_facing = posmod(dir, N_ROWS)
	for spr in _comp_sprites:
		spr.facing = _facing
	_apply_frame()


func _toggle_pause() -> void:
	_paused = not _paused
	_apply_frame()


func _step_frame(step: int) -> void:
	_paused = true
	_tick_acc = 0.0
	_frame = posmod(_frame + step, N_FRAMES)
	_apply_frame()


func _toggle_turntable() -> void:
	_turntable = not _turntable
	_completed_loops = 0
	_apply_frame()


func _toggle_comparisons() -> void:
	_show_comparisons = not _show_comparisons
	if _comp_root != null:
		_comp_root.visible = _show_comparisons
	_cam.position = (CENTER_AT + Vector2(18.0, -24.0)) if _show_comparisons else (CENTER_AT + Vector2(0.0, -34.0))
	_apply_frame()


func _toggle_guides() -> void:
	_show_guides = not _show_guides
	if _overlay != null:
		(_overlay as GuideOverlay).show_guides = _show_guides
		_overlay.queue_redraw()
	_apply_frame()


func _toggle_mood() -> void:
	_night_raid = not _night_raid
	if _grade != null:
		# No modo Raid, escurece o ambiente mantendo o sprite do Dynamax vibrante (self_modulate compensado)
		_grade.color = Color(0.46, 0.36, 0.48) if _night_raid else Color(0.98, 0.94, 0.88)
	if _dmax_sprite != null:
		_dmax_sprite.self_modulate = Color(2.05, 2.0, 1.95) if _night_raid else Color.WHITE
	_apply_frame()


func _set_zoom_mult(mult: float) -> void:
	_zoom_mult = clampf(mult, 0.65, 5.0)
	if _cam != null:
		_cam.zoom = Vector2.ONE * (_base_zoom * _zoom_mult)
	_apply_frame()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_set_zoom_mult(_zoom_mult * 1.15)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_set_zoom_mult(_zoom_mult / 1.15)
		return

	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return

	match key.keycode:
		KEY_SPACE:
			_toggle_pause()
		KEY_COMMA, KEY_LESS:
			_step_frame(-1)
		KEY_PERIOD, KEY_GREATER:
			_step_frame(1)
		KEY_Q, KEY_LEFT:
			_turntable = false
			_set_facing(_facing - 1)
		KEY_E, KEY_RIGHT:
			_turntable = false
			_set_facing(_facing + 1)
		KEY_DOWN:
			_turntable = false
			_set_facing(0)
		KEY_UP:
			_turntable = false
			_set_facing(4)
		KEY_R:
			_turntable = false
			_set_facing(7 if _facing != 7 else 1)
		KEY_A:
			_toggle_turntable()
		KEY_C:
			_toggle_comparisons()
		KEY_G:
			_toggle_guides()
		KEY_B:
			_toggle_mood()
		KEY_BRACKETLEFT:
			_speed = maxf(0.25, _speed - 0.25)
			_apply_frame()
		KEY_BRACKETRIGHT:
			_speed = minf(3.0, _speed + 0.25)
			_apply_frame()
		KEY_1:
			_set_zoom_mult(1.0)
		KEY_2:
			_set_zoom_mult(1.5)
		KEY_3:
			_set_zoom_mult(2.25)
		KEY_4:
			_set_zoom_mult(3.25)
		KEY_EQUAL, KEY_KP_ADD:
			_set_zoom_mult(_zoom_mult * 1.2)
		KEY_MINUS, KEY_KP_SUBTRACT:
			_set_zoom_mult(_zoom_mult / 1.2)
