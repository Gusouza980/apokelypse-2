class_name TcgVictoryChest
extends PanelContainer

## Baú de Vitória TCG exibido na tela de fim de run (run_end_ui.gd) em vitórias.
## Estado fechado com botão [F] Abrir Baú de Vitória; ao abrir, treme, salta a tampa com
## partículas douradas e vira sequencialmente moedas e cartas TCG com shader de raridade.

signal chest_opened

const SHAKE_TIME := 0.28
const REVEAL_STAGGER := 0.22
const FLIP_HALF := 0.11
const FLASH_FADE := 0.45
const REWARD_W := 144.0
const REWARD_H := 218.0
const CARD_ART_SIZE := Vector2(104.0, 144.0)
const CHEST_STAGE_SIZE := Vector2(180.0, 88.0)
const CHEST_CLOSED_POS := Vector2(54.0, 22.0)
const CHEST_CLOSED_SIZE := Vector2(72.0, 54.0)
const CHEST_LID_POS := Vector2(54.0, 22.0)
const CHEST_LID_SIZE := Vector2(72.0, 24.0)
const CHEST_BODY_POS := Vector2(54.0, 46.0)
const CHEST_BODY_SIZE := Vector2(72.0, 30.0)

const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")

var _built := false
var _opened := false
var _shaking := false
var _shake_t := 0.0
var _time := 0.0

var _chest_data: Dictionary = {}
var _items: Array = []

var _header_lbl: Label
var _sub_lbl: Label
var _chest_stage: Control
var _closed_rect: TextureRect
var _body_rect: TextureRect
var _lid_rect: TextureRect
var _sparks: CPUParticles2D
var _open_btn: Button
var _rewards_row: HFlowContainer

var _seq: Tween
var _sub_tweens: Array[Tween] = []
var _card_rects: Array[TextureRect] = []
var _card_mats: Array[ShaderMaterial] = []
var _card_hovered: PackedByteArray = PackedByteArray()
var _card_tilts: PackedVector2Array = PackedVector2Array()


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_PASS
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _ready() -> void:
	_ensure_built()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_time += delta
	if _shaking:
		_shake_t += delta
		var u := clampf(_shake_t / SHAKE_TIME, 0.0, 1.0)
		var dx := roundf(sin(u * TAU * 5.0) * 5.0 * (1.0 - u * 0.35))
		_closed_rect.position = CHEST_CLOSED_POS + Vector2(dx, 0.0)
	elif not _opened and _closed_rect.visible:
		var bob := roundf(sin(_time * 3.0) * 2.0)
		_closed_rect.position = CHEST_CLOSED_POS + Vector2(0.0, bob)
		var pulse := 1.0 + 0.025 * sin(_time * 2.6)
		_closed_rect.scale = Vector2(pulse, pulse)

	var idle_tilt := Vector2(sin(_time * 1.15) * 0.40, cos(_time * 0.85) * 0.28)
	var lerp_w := minf(1.0, delta * 10.0)
	for i in _card_mats.size():
		var mat := _card_mats[i]
		mat.set_shader_parameter("time_sec", _time)
		var target := idle_tilt
		var rect := _card_rects[i]
		if _card_hovered[i] != 0 and rect.visible:
			var local := rect.get_local_mouse_position()
			var sz := rect.size
			if sz.x > 1.0 and sz.y > 1.0:
				target = Vector2(
					clampf((local.x / sz.x - 0.5) * 2.0, -1.0, 1.0),
					clampf((local.y / sz.y - 0.5) * 2.0, -1.0, 1.0)
				)
		var next_tilt := _card_tilts[i].lerp(target, lerp_w)
		_card_tilts[i] = next_tilt
		mat.set_shader_parameter("tilt", next_tilt)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not is_pending_open():
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var kc: Key = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
		if kc == KEY_F:
			open_chest()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- API pública

## Prepara o baú com os prêmios sorteados da vitória (ou esconde se vazio).
func setup(chest_data: Dictionary) -> void:
	_ensure_built()
	_kill_seq()
	_clear_rewards()
	_opened = false
	_shaking = false
	_shake_t = 0.0
	_chest_data = chest_data
	_items.clear()

	var raw_items: Variant = chest_data.get("items", [])
	if chest_data.is_empty() or not (raw_items is Array) or (raw_items as Array).is_empty():
		visible = false
		return

	for entry: Variant in (raw_items as Array):
		if entry is Dictionary:
			_items.append(entry)
	if _items.is_empty():
		visible = false
		return

	visible = true
	_closed_rect.visible = true
	_closed_rect.position = CHEST_CLOSED_POS
	_closed_rect.scale = Vector2.ONE
	_body_rect.visible = false
	_lid_rect.visible = false
	_lid_rect.position = CHEST_LID_POS
	_lid_rect.rotation = 0.0
	_lid_rect.modulate.a = 1.0
	_sparks.emitting = false

	var n := _items.size()
	_sub_lbl.text = "Baú de Vitória · %d prêmio%s (Moedas e Cartas TCG)" % [n, "" if n == 1 else "s"]
	_sub_lbl.add_theme_color_override("font_color", UiStyle.TEXT)
	_open_btn.visible = true
	_open_btn.disabled = false
	_rewards_row.visible = false


## Abre o baú (idempotente), toca som/partículas e revela os prêmios em sequência.
func open_chest() -> void:
	_ensure_built()
	if _opened or _items.is_empty():
		return
	_opened = true
	_open_btn.visible = false
	_open_btn.disabled = true
	_shaking = true
	_shake_t = 0.0
	_closed_rect.scale = Vector2.ONE
	Sfx.ui(Sfx.CHEST)

	var total_coins := int(_chest_data.get("total_bonus_coins", 0))
	var new_cards := int(_chest_data.get("new_cards", 0))
	if total_coins <= 0 and new_cards <= 0:
		for entry: Variant in _items:
			var d := entry as Dictionary
			if str(d.get("kind", "")) == "coins":
				total_coins += int(d.get("amount", 0))
			elif str(d.get("kind", "")) == "card":
				total_coins += int(d.get("refund_coins", 0))
				if bool(d.get("is_new", false)):
					new_cards += 1
	var parts: Array[String] = []
	if total_coins > 0:
		parts.append("+%s moedas" % UiStyle.thousands(total_coins))
	if new_cards > 0:
		parts.append("%d nova%s no álbum" % [new_cards, "" if new_cards == 1 else "s"])
	_sub_lbl.text = " · ".join(parts) if not parts.is_empty() else "%d prêmios revelados!" % _items.size()
	_sub_lbl.add_theme_color_override("font_color", UiStyle.GOLD)

	_rewards_row.visible = true
	_kill_seq()
	if is_inside_tree():
		_seq = create_tween()
		_seq.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_seq.tween_interval(SHAKE_TIME)
		_seq.tween_callback(_pop_chest_open)
	else:
		_pop_chest_open()

	for i in _items.size():
		var item := _items[i] as Dictionary
		var delay := SHAKE_TIME + 0.08 + float(i) * REVEAL_STAGGER
		if str(item.get("kind", "")) == "coins":
			_add_coins_reward(item, delay)
		else:
			_add_card_reward(item, delay)

	chest_opened.emit()


func is_opened() -> bool:
	return _opened


func is_pending_open() -> bool:
	return visible and not _opened and not _items.is_empty()


func reward_count() -> int:
	return _items.size()


# ---------------------------------------------------------------- construção

func _ensure_built() -> void:
	if _built:
		return
	_built = true

	var frame_box := UiStyle.box(UiStyle.PANEL.lerp(Color("261e0c"), 0.35), UiStyle.GOLD.darkened(0.1), 2, 0).duplicate() as StyleBoxFlat
	frame_box.content_margin_left = 12
	frame_box.content_margin_right = 12
	frame_box.content_margin_top = 10
	frame_box.content_margin_bottom = 10
	add_theme_stylebox_override("panel", frame_box)

	var col := VBoxContainer.new()
	col.name = "ConteudoBau"
	col.add_theme_constant_override("separation", 8)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(col)

	_header_lbl = UiStyle.label("BAÚ DE VITÓRIA", UiStyle.bold, 14, UiStyle.GOLD)
	_header_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_header_lbl)

	var stage_wrap := CenterContainer.new()
	stage_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(stage_wrap)

	_chest_stage = Control.new()
	_chest_stage.name = "PalcoBau"
	_chest_stage.custom_minimum_size = CHEST_STAGE_SIZE
	_chest_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_wrap.add_child(_chest_stage)

	_closed_rect = TextureRect.new()
	_closed_rect.name = "BauFechado"
	_closed_rect.texture = TcgArt.victory_chest_closed()
	_closed_rect.position = CHEST_CLOSED_POS
	_closed_rect.size = CHEST_CLOSED_SIZE
	_closed_rect.pivot_offset = CHEST_CLOSED_SIZE * 0.5
	_closed_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_closed_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_closed_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_chest_stage.add_child(_closed_rect)

	_body_rect = TextureRect.new()
	_body_rect.name = "BauCorpo"
	_body_rect.texture = TcgArt.victory_chest_body()
	_body_rect.position = CHEST_BODY_POS
	_body_rect.size = CHEST_BODY_SIZE
	_body_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_body_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_body_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body_rect.visible = false
	_chest_stage.add_child(_body_rect)

	_lid_rect = TextureRect.new()
	_lid_rect.name = "BauTampa"
	_lid_rect.texture = TcgArt.victory_chest_lid()
	_lid_rect.position = CHEST_LID_POS
	_lid_rect.size = CHEST_LID_SIZE
	_lid_rect.pivot_offset = CHEST_LID_SIZE * 0.5
	_lid_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_lid_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_lid_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_lid_rect.visible = false
	_chest_stage.add_child(_lid_rect)

	_sparks = _make_sparks()
	_sparks.position = Vector2(CHEST_STAGE_SIZE.x * 0.5, CHEST_BODY_POS.y + 4.0)
	_chest_stage.add_child(_sparks)

	_sub_lbl = UiStyle.label("", UiStyle.regular, 11, UiStyle.TEXT, true)
	_sub_lbl.name = "SubtituloBau"
	_sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_sub_lbl)

	var btn_center := CenterContainer.new()
	btn_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(btn_center)

	_open_btn = Button.new()
	_open_btn.name = "AbrirBau"
	_open_btn.text = "[F] Abrir Baú de Vitória"
	_open_btn.custom_minimum_size = Vector2(268, 36)
	_open_btn.focus_mode = Control.FOCUS_NONE
	_open_btn.add_theme_font_override("font", UiStyle.bold)
	_open_btn.add_theme_font_size_override("font_size", 12)
	for st: String in ["normal", "pressed", "focus"]:
		_open_btn.add_theme_stylebox_override(st, UiStyle.box(Color("3d300f"), UiStyle.GOLD, 2, 0))
	_open_btn.add_theme_stylebox_override("hover", UiStyle.box(Color("594616"), UiStyle.GOLD, 2, 0))
	for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_open_btn.add_theme_color_override(fc, UiStyle.GOLD)
	_open_btn.pressed.connect(open_chest)
	btn_center.add_child(_open_btn)

	_rewards_row = HFlowContainer.new()
	_rewards_row.name = "PremiosBau"
	_rewards_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_rewards_row.add_theme_constant_override("h_separation", 10)
	_rewards_row.add_theme_constant_override("v_separation", 10)
	_rewards_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rewards_row.visible = false
	col.add_child(_rewards_row)


func _make_sparks() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.process_mode = Node.PROCESS_MODE_ALWAYS
	p.emitting = false
	p.one_shot = true
	p.amount = 34
	p.lifetime = 1.1
	p.explosiveness = 0.9
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(24, 6)
	p.direction = Vector2(0, -1)
	p.spread = 65.0
	p.initial_velocity_min = 75.0
	p.initial_velocity_max = 175.0
	p.gravity = Vector2(0, 180)
	p.scale_amount_min = 2.0
	p.scale_amount_max = 4.0
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color("fff6b0"), UiStyle.GOLD, Color(UiStyle.GOLD, 0.0)])
	p.color_ramp = ramp
	return p


# ---------------------------------------------------------------- abertura & prêmios

func _pop_chest_open() -> void:
	_shaking = false
	_closed_rect.visible = false
	_body_rect.visible = true
	if not is_inside_tree():
		_lid_rect.visible = false
		return
	_lid_rect.visible = true
	_lid_rect.position = CHEST_LID_POS
	_lid_rect.rotation = 0.0
	_lid_rect.modulate.a = 1.0
	_sparks.restart()
	_sparks.emitting = true

	var lid_tw := create_tween().set_parallel(true)
	lid_tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	lid_tw.tween_property(_lid_rect, "position", CHEST_LID_POS + Vector2(-8.0, -38.0), 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lid_tw.tween_property(_lid_rect, "rotation", -0.32, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lid_tw.tween_property(_lid_rect, "modulate:a", 0.0, 0.24).set_delay(0.16)
	_sub_tweens.append(lid_tw)


func _add_coins_reward(item: Dictionary, delay: float) -> void:
	var amount := int(item.get("amount", 0))
	var box := _reward_slot_panel(UiStyle.GOLD)
	box.name = "PremioMoedas_%d" % _rewards_row.get_child_count()
	box.modulate.a = 0.0
	_rewards_row.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 5)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)

	var art_panel := Panel.new()
	art_panel.custom_minimum_size = CARD_ART_SIZE
	art_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	art_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_theme_stylebox_override("panel", UiStyle.box(Color("161c10"), UiStyle.GOLD.darkened(0.25), 1, 0))
	v.add_child(art_panel)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art_panel.add_child(center)

	var coin_rect := TextureRect.new()
	coin_rect.texture = TcgArt.coin_pile()
	coin_rect.custom_minimum_size = Vector2(54, 48)
	coin_rect.pivot_offset = Vector2(27, 24)
	coin_rect.scale = Vector2(0.5, 0.5)
	coin_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_rect.stretch_mode = TextureRect.STRETCH_SCALE
	coin_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(coin_rect)

	var val_lbl := UiStyle.label("+%s moedas" % UiStyle.thousands(amount), UiStyle.bold, 12, UiStyle.GOLD)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	val_lbl.clip_text = true
	v.add_child(val_lbl)

	var sub_lbl := UiStyle.label("Moedas do Baú", UiStyle.regular, 10, UiStyle.MUTED)
	sub_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_lbl.clip_text = true
	v.add_child(sub_lbl)

	if is_inside_tree():
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(delay)
		tw.tween_callback(func() -> void: Sfx.ui(Sfx.COIN))
		tw.tween_property(box, "modulate:a", 1.0, 0.16)
		tw.parallel().tween_property(coin_rect, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_sub_tweens.append(tw)
	else:
		box.modulate.a = 1.0
		coin_rect.scale = Vector2.ONE


func _add_card_reward(item: Dictionary, delay: float) -> void:
	var raw_card: Variant = item.get("card", {})
	var card: Dictionary = raw_card as Dictionary if raw_card is Dictionary else {}
	var tier := str(item.get("tier", card.get("tier", "common")))
	var tinfo := TcgCollection.tier_info(tier)
	var tcol := Color(str(tinfo.get("color", "#b4b8c4")))
	var tlabel := str(tinfo.get("label", "Comum"))
	var is_new := bool(item.get("is_new", true))
	var refund := int(item.get("refund_coins", 0))

	var box := _reward_slot_panel(tcol)
	box.name = "PremioCarta_%s" % str(card.get("id", str(_rewards_row.get_child_count())))
	box.modulate.a = 0.0
	_rewards_row.add_child(box)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)

	var art_center := CenterContainer.new()
	art_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(art_center)

	var card_rect := TextureRect.new()
	card_rect.texture = TcgArt.card_back()
	card_rect.custom_minimum_size = CARD_ART_SIZE
	card_rect.pivot_offset = CARD_ART_SIZE * 0.5
	card_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card_rect.mouse_filter = Control.MOUSE_FILTER_PASS
	art_center.add_child(card_rect)

	var mat := ShaderMaterial.new()
	mat.shader = CARD_FX
	mat.set_shader_parameter("tier", TcgCollection.tier_index(tier))
	mat.set_shader_parameter("pixel_grid", 48.0)
	mat.set_shader_parameter("reveal", 1.0)

	var real_tex := TcgArt.load_card_texture(str(card.get("image", "")))
	var card_idx := _card_mats.size()
	_card_rects.append(card_rect)
	_card_mats.append(mat)
	_card_hovered.append(0)
	_card_tilts.append(Vector2.ZERO)

	card_rect.mouse_entered.connect(func() -> void:
		if card_idx < _card_hovered.size():
			_card_hovered[card_idx] = 1)
	card_rect.mouse_exited.connect(func() -> void:
		if card_idx < _card_hovered.size():
			_card_hovered[card_idx] = 0)

	var name_lbl := UiStyle.label(str(card.get("name", "Carta TCG")), UiStyle.bold, 9, UiStyle.TEXT)
	name_lbl.custom_minimum_size = Vector2(REWARD_W - 18.0, 0)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	v.add_child(name_lbl)

	var rar_row := HBoxContainer.new()
	rar_row.alignment = BoxContainer.ALIGNMENT_CENTER
	rar_row.add_theme_constant_override("separation", 4)
	rar_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(rar_row)

	var r_icon := TextureRect.new()
	r_icon.texture = TcgArt.rarity_icon(tier)
	r_icon.custom_minimum_size = Vector2(14, 14)
	r_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rar_row.add_child(r_icon)

	var rar_lbl := UiStyle.label(tlabel, UiStyle.bold, 9, tcol)
	rar_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rar_row.add_child(rar_lbl)

	var badge := PanelContainer.new()
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_col := UiStyle.GREEN if is_new else UiStyle.GOLD
	var badge_fill := Color("142b18") if is_new else Color("2a210d")
	var b_style := UiStyle.box(badge_fill, badge_col.darkened(0.25), 1, 0).duplicate() as StyleBoxFlat
	b_style.content_margin_left = 4
	b_style.content_margin_right = 4
	b_style.content_margin_top = 2
	b_style.content_margin_bottom = 2
	badge.add_theme_stylebox_override("panel", b_style)
	v.add_child(badge)

	var st_text := "NOVA NO ÁLBUM!" if is_new else "REPETIDA · +%d moedas" % refund
	var st_lbl := UiStyle.label(st_text, UiStyle.bold, 8, badge_col if is_new else UiStyle.GOLD)
	st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	st_lbl.clip_text = true
	st_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	badge.add_child(st_lbl)

	if is_inside_tree():
		var tw := create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_interval(delay)
		tw.tween_property(box, "modulate:a", 1.0, 0.10)
		tw.parallel().tween_property(card_rect, "scale:x", 0.0, FLIP_HALF).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.tween_callback(func() -> void:
			card_rect.texture = real_tex if real_tex != null else TcgArt.card_back()
			card_rect.material = mat
			var sfx_id := Sfx.SHINY_GET if tier in ["holo", "ultra", "secret"] else Sfx.CONFIRM
			Sfx.ui(sfx_id))
		tw.tween_property(card_rect, "scale:x", 1.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_method(func(val: float) -> void: mat.set_shader_parameter("reveal", val), 1.0, 0.0, FLASH_FADE).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_sub_tweens.append(tw)
	else:
		box.modulate.a = 1.0
		card_rect.texture = real_tex if real_tex != null else TcgArt.card_back()
		card_rect.material = mat
		mat.set_shader_parameter("reveal", 0.0)


func _reward_slot_panel(border_col: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(REWARD_W, REWARD_H)
	p.mouse_filter = Control.MOUSE_FILTER_PASS
	var style := UiStyle.box(UiStyle.PANEL.lerp(border_col, 0.08), border_col, 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	p.add_theme_stylebox_override("panel", style)
	return p


func _clear_rewards() -> void:
	for child in _rewards_row.get_children():
		_rewards_row.remove_child(child)
		child.queue_free()
	_card_rects.clear()
	_card_mats.clear()
	_card_hovered.clear()
	_card_tilts.clear()


func _kill_seq() -> void:
	if _seq and _seq.is_valid():
		_seq.kill()
	_seq = null
	for tw in _sub_tweens:
		if tw and tw.is_valid():
			tw.kill()
	_sub_tweens.clear()
