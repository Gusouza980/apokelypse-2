extends Control

## Escolha de uma carta própria para mandar na conversa (plano 2026-12-13-online-chat). As cartas possuídas vêm do
## save (TcgCollection), na ordem do álbum. Uma linha de texto por carta (300 linhas não carregam 300 imagens): só a
## carta em foco é desenhada, na prévia ao lado. Busca pelo nome ou número; cima/baixo de linha em linha, Q/E ou
## LB/RB (e PageUp/PageDown) pulam JUMP linhas; Enter anexa; Esc cancela (quem fecha é chat_page.gd, em `back`).
## As trocas (plano 2026-12-13-online-trades, em trade_proposer.gd) usam `open_entries` com uma lista pronta (as
## repetidas de cada lado, com o exemplar que sai) e textos próprios.

signal picked(card_id: String)
signal canceled

const S := preload("res://scripts/online/social_style.gd")
const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")

const AREA := Rect2(24, 84, 1008, 584)
const LIST := Rect2(16, 106, 600, 412)
const PREVIEW := Rect2(632, 50, 360, 470)
const PREVIEW_CARD := Vector2(236, 330)
const ROW_H := 34.0
const JUMP := 10

var _field: LineEdit
var _count: Label
var _scroll: ScrollContainer
var _box: VBoxContainer
var _rows: Array[Button] = []
var _shown: Array[Button] = []
var _empty: Label
var _preview: TextureRect
var _preview_mat: ShaderMaterial
var _p_name: Label
var _p_set: Label
var _p_tier: Label
var _p_count: Label
var _p_serial: Label
var _p_beta: PanelContainer
var _p_new: Label
var _cancel: Button
var _head: Label
var _hint: Label
## Textos do modo atual (`open` usa os do chat; `open_entries` recebe os seus).
var _texts: Dictionary = {}


func _ready() -> void:
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := S.panel("SeletorCarta", AREA)
	add_child(panel)
	_head = UiStyle.label("COMPARTILHAR CARTA", UiStyle.bold, 16, S.GOLD)
	_head.name = "TituloSeletor"
	_head.position = Vector2(22, 16)
	_head.size = Vector2(LIST.size.x - 270, 22)
	_head.clip_text = true
	_head.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	panel.add_child(_head)
	_count = UiStyle.label("", UiStyle.bold, 12, S.INK)
	_count.name = "ContagemCartas"
	_count.position = Vector2(LIST.end.x - 260, 18)
	_count.size = Vector2(260, 20)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_count)
	_field = LineEdit.new()
	_field.name = "BuscarCarta"
	_field.placeholder_text = "Buscar pelo nome ou número"
	_field.max_length = 40
	_field.context_menu_enabled = false
	_field.position = Vector2(16, 50)
	_field.size = Vector2(LIST.size.x, 44)
	_field.add_theme_font_override("font", S.text_font())
	_field.add_theme_font_size_override("font_size", 16)
	_style_field(_field)
	_field.text_changed.connect(func(_t: String) -> void: _apply_filter())
	_field.text_submitted.connect(func(_t: String) -> void: _focus_row(0))
	_field.gui_input.connect(_on_field_input)
	panel.add_child(_field)
	_scroll = ScrollContainer.new()
	_scroll.name = "RolagemCartas"
	_scroll.position = LIST.position
	_scroll.size = LIST.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scrollbar(_scroll.get_v_scroll_bar())
	panel.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, 4)
	pad.add_theme_constant_override("margin_right", 8)
	_scroll.add_child(pad)
	_box = VBoxContainer.new()
	_box.name = "Cartas"
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 4)
	pad.add_child(_box)
	_empty = UiStyle.label("", UiStyle.regular, 13, S.INK_SOFT, true)
	_empty.name = "SemCartas"
	_empty.position = LIST.position + Vector2(12, 16)
	_empty.size = Vector2(LIST.size.x - 24, 80)
	panel.add_child(_empty)
	_build_preview(panel)
	_hint = UiStyle.label("", UiStyle.regular, 11, S.INK_SOFT, true)
	_hint.name = "DicaSeletor"
	_hint.position = Vector2(16, 528)
	_hint.size = Vector2(LIST.size.x, 40)
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_hint)
	_cancel = S.button("CancelarCarta", "Cancelar", "leather", 12)
	_cancel.position = Vector2(PREVIEW.position.x, 530)
	_cancel.size = Vector2(PREVIEW.size.x, 38)
	_cancel.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		canceled.emit())
	panel.add_child(_cancel)
	_field.focus_neighbor_top = _field.get_path()
	_field.focus_neighbor_right = _field.get_path_to(_cancel)
	_cancel.focus_neighbor_left = _cancel.get_path_to(_field)
	_cancel.focus_neighbor_right = _cancel.get_path()
	_cancel.focus_neighbor_bottom = _cancel.get_path()
	_cancel.focus_neighbor_top = _cancel.get_path_to(_field)


func _build_preview(panel: Control) -> void:
	var frame := Panel.new()
	frame.name = "Previa"
	frame.position = PREVIEW.position
	frame.size = PREVIEW.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 2, 0))
	panel.add_child(frame)
	_preview = TextureRect.new()
	_preview.name = "CartaPrevia"
	_preview.position = Vector2((PREVIEW.size.x - PREVIEW_CARD.x) * 0.5, 14)
	_preview.size = PREVIEW_CARD
	_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_mat = ShaderMaterial.new()
	_preview_mat.shader = CARD_FX
	_preview_mat.set_shader_parameter("pixel_grid", 96.0)
	_preview.material = _preview_mat
	frame.add_child(_preview)
	var y := PREVIEW_CARD.y + 22.0
	_p_name = _preview_line(frame, "NomePrevia", y, 16, UiStyle.bold, S.INK)
	_p_set = _preview_line(frame, "SetPrevia", y + 26, 12, UiStyle.regular, S.INK_SOFT)
	_p_tier = _preview_line(frame, "RaridadePrevia", y + 46, 12, UiStyle.bold, S.INK_SOFT)
	_p_count = _preview_line(frame, "CopiasPrevia", y + 66, 12, UiStyle.regular, S.INK_SOFT)
	_p_serial = _preview_line(frame, "SeriePrevia", y + 86, 12, UiStyle.bold, S.INK)
	_p_beta = S.beta_chip()
	_p_beta.position = _preview.position + Vector2(PREVIEW_CARD.x - 44, -6)
	_p_beta.visible = false
	frame.add_child(_p_beta)
	# Carta que o jogador ainda não tem (só na escolha do que receber numa troca).
	_p_new = UiStyle.label("NOVA NO SEU ÁLBUM", UiStyle.bold, 10, Color("0b1d24"))
	_p_new.name = "NovaPrevia"
	var nbox := UiStyle.box(S.ONLINE, Color("1d3a17"), 2, 0).duplicate() as StyleBoxFlat
	nbox.content_margin_left = 6
	nbox.content_margin_right = 6
	_p_new.add_theme_stylebox_override("normal", nbox)
	_p_new.position = _preview.position + Vector2(-6, -6)
	_p_new.visible = false
	frame.add_child(_p_new)


func _preview_line(frame: Control, node_name: String, y: float, font_size: int, font: Font, color: Color) -> Label:
	var l := UiStyle.label("", font, font_size, color)
	l.name = node_name
	l.position = Vector2(12, y)
	l.size = Vector2(PREVIEW.size.x - 24, 20)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	frame.add_child(l)
	return l


static func _style_field(f: LineEdit) -> void:
	f.add_theme_color_override("font_color", S.INK)
	f.add_theme_color_override("font_placeholder_color", S.INK_FAINT)
	f.add_theme_color_override("caret_color", S.GOLD)
	f.add_theme_color_override("font_uneditable_color", S.INK_SOFT)
	var fbox := UiStyle.box(S.LEATHER_DARK, S.BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	fbox.content_margin_left = 12
	fbox.content_margin_right = 12
	f.add_theme_stylebox_override("normal", fbox)
	f.add_theme_stylebox_override("read_only", fbox)
	var ffocus := fbox.duplicate() as StyleBoxFlat
	ffocus.border_color = S.FOCUS_RING
	ffocus.set_border_width_all(3)
	ffocus.draw_center = false
	f.add_theme_stylebox_override("focus", ffocus)


static func _style_scrollbar(bar: VScrollBar) -> void:
	var track := UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	track.content_margin_left = 6
	track.content_margin_right = 6
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", UiStyle.box(S.BORDER_WOOD, S.BORDER_WOOD, 0, 0))
	bar.add_theme_stylebox_override("grabber_highlight", UiStyle.box(S.GOLD, S.GOLD, 0, 0))
	bar.add_theme_stylebox_override("grabber_pressed", UiStyle.box(S.GOLD, S.GOLD, 0, 0))


# ---------------------------------------------------------------- uso

## Mostra as cartas possuídas (do save) e põe o foco na primeira (ou na busca, sem cartas).
func open(save: Dictionary) -> void:
	var entries: Array = []
	for s: Variant in TcgCollection.sets():
		var cards: Variant = (s as Dictionary).get("cards", [])
		if not cards is Array:
			continue
		for c: Variant in cards:
			var id := str((c as Dictionary).get("id", ""))
			var n := TcgCollection.card_count(save, id)
			if n > 0:
				entries.append({"card_id": id, "copies": n})
	open_entries(entries, {})


## Lista pronta: [{card_id, copies, serial_no?, beta?}], na ordem do álbum. `texts` (tudo opcional): title, hint,
## count ("%d cartas suas"), filtered ("%d de %d cartas"), owner ("Você tem"), empty (sem cartas), no_match (busca
## sem resultado, com %s), cancel (texto do botão), selected (card_id que recebe o foco), mark_new (marca as cartas
## que o jogador não tem, por `save`).
func open_entries(entries: Array, texts: Dictionary, save: Dictionary = {}) -> void:
	_texts = texts
	for row: Button in _rows:
		_box.remove_child(row)
		row.queue_free()
	_rows.clear()
	_field.text = ""
	_head.text = str(texts.get("title", "COMPARTILHAR CARTA"))
	_hint.text = str(texts.get("hint", "A carta vai junto com a próxima mensagem. Ela continua sua: compartilhar só mostra."))
	_cancel.text = str(texts.get("cancel", "Cancelar"))
	var mark_new := bool(texts.get("mark_new", false))
	var ordered := entries.duplicate()
	ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return _album_order(a) < _album_order(b))
	for e: Dictionary in ordered:
		var cd := TcgCollection.card_by_id(str(e.get("card_id", "")))
		if cd.is_empty():
			continue
		var fresh := mark_new and TcgCollection.card_count(save, str(e.card_id)) <= 0
		_rows.append(_make_row(cd, int(e.get("copies", 1)), int(e.get("serial_no", 0)), bool(e.get("beta", false)), fresh))
	for row: Button in _rows:
		_box.add_child(row)
	visible = true
	_scroll.scroll_vertical = 0
	_apply_filter()
	var target := default_focus()
	var chosen := str(texts.get("selected", ""))
	for row: Button in _shown:
		if str(row.get_meta("card_id")) == chosen:
			target = row
	_grab.call_deferred(target)
	if target is Button:
		_paint_preview(target as Button)


## Posição da carta no álbum (sets na ordem do catálogo, cartas na ordem do set).
static var _order_cache: Dictionary = {}


static func _album_order(e: Dictionary) -> int:
	if _order_cache.is_empty():
		var i := 0
		for s: Variant in TcgCollection.sets():
			var cards: Variant = (s as Dictionary).get("cards", [])
			if cards is Array:
				for c: Variant in cards:
					_order_cache[str((c as Dictionary).get("id", ""))] = i
					i += 1
	return int(_order_cache.get(str(e.get("card_id", "")), 1 << 30))


## Foco adiado que não reclama se o nó saiu da tela nesse meio-tempo.
func _grab(c: Control) -> void:
	if is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


func default_focus() -> Control:
	return _shown[0] if not _shown.is_empty() else _field


func card_count() -> int:
	return _rows.size()


func shown_count() -> int:
	return _shown.size()


func _make_row(cd: Dictionary, count: int, serial := 0, beta := false, fresh := false) -> Button:
	var id := str(cd.get("id", ""))
	var b := Button.new()
	b.name = "Carta_" + id
	b.custom_minimum_size = Vector2(0, ROW_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_stylebox_override("normal", UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 1, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("2e2116"), S.GOLD, 1, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color("2a1e10"), S.GOLD, 1, 0))
	b.add_theme_stylebox_override("focus", S.ring())
	b.set_meta("card_id", id)
	b.set_meta("count", count)
	b.set_meta("serial", serial)
	b.set_meta("beta", beta)
	b.set_meta("fresh", fresh)
	var tier := str(cd.get("tier", "common"))
	var tcol := Color(str(TcgCollection.tier_info(tier).get("color", "#b4b8c4")))
	var stripe := ColorRect.new()
	stripe.color = tcol
	stripe.position = Vector2(4, 6)
	stripe.size = Vector2(4, ROW_H - 12)
	stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(stripe)
	var name := str(cd.get("name", id))
	var nl := UiStyle.label(name, UiStyle.bold, 13, S.GOLD if tier in ["holo", "ultra", "secret"] else S.INK)
	nl.position = Vector2(16, 0)
	nl.size = Vector2(300, ROW_H)
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(nl)
	var info_text := "%s · %s/%d · ×%d" % [_set_short(cd), str(cd.get("number", "?")), int(cd.get("set_total", 0)), count]
	if serial > 0:
		info_text += " · nº %s" % UiStyle.thousands(serial)
	var info := UiStyle.label(info_text, UiStyle.regular, 11, S.INK_SOFT)
	info.anchor_left = 1.0
	info.anchor_right = 1.0
	info.offset_left = -270
	info.offset_right = -12
	info.offset_bottom = ROW_H
	info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	b.add_child(info)
	if fresh:
		# Selo verde logo depois do nome: carta que ainda falta no álbum do jogador.
		var name_w := minf(UiStyle.bold.get_string_size(name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, 230.0)
		nl.size.x = name_w + 4.0
		var tag := UiStyle.label("NOVA", UiStyle.bold, 9, Color("0b1d0a"))
		tag.name = "Nova"
		var tbox := UiStyle.box(S.ONLINE, Color("1d3a17"), 1, 0).duplicate() as StyleBoxFlat
		tbox.content_margin_left = 5
		tbox.content_margin_right = 5
		tag.add_theme_stylebox_override("normal", tbox)
		tag.position = Vector2(16 + name_w + 12, 9)
		b.add_child(tag)
	b.set_meta("search", (name + " " + str(cd.get("number", "")) + " " + id).to_lower())
	b.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		picked.emit(id))
	b.focus_entered.connect(_paint_preview.bind(b))
	b.gui_input.connect(_on_row_input.bind(b))
	return b


static func _set_short(cd: Dictionary) -> String:
	var s := TcgCollection.set_by_id(str(cd.get("set_id", "")))
	var code := str(s.get("ptcgo_code", ""))
	return code if code != "" else str(cd.get("set_name", ""))


func _apply_filter() -> void:
	var q := _field.text.strip_edges().to_lower()
	_shown.clear()
	for row: Button in _rows:
		row.visible = q.is_empty() or str(row.get_meta("search")).contains(q)
		if row.visible:
			_shown.append(row)
	_count.text = str(_texts.get("count", "%d cartas suas")) % _rows.size() if q.is_empty() \
		else str(_texts.get("filtered", "%d de %d cartas")) % [_shown.size(), _rows.size()]
	_empty.visible = _shown.is_empty()
	if _rows.is_empty():
		_empty.text = str(_texts.get("empty", "Você ainda não tem cartas. Elas saem do Baú de Vitória, ao vencer uma partida."))
	else:
		_empty.text = str(_texts.get("no_match", "Nenhuma carta sua com \"%s\".")) % _field.text.strip_edges()
	for i in _shown.size():
		var b := _shown[i]
		b.focus_neighbor_top = b.get_path_to(_shown[i - 1] if i > 0 else _field)
		b.focus_neighbor_bottom = b.get_path_to(_shown[i + 1] if i + 1 < _shown.size() else b)
		b.focus_neighbor_left = b.get_path()
		b.focus_neighbor_right = b.get_path_to(_cancel)
		b.focus_next = b.focus_neighbor_bottom
		b.focus_previous = b.focus_neighbor_top
	_field.focus_neighbor_bottom = _field.get_path_to(_shown[0] if not _shown.is_empty() else _cancel)
	_field.focus_next = _field.focus_neighbor_bottom
	if _shown.is_empty():
		_paint_preview(null)
	else:
		var focus := (get_viewport().gui_get_focus_owner() if is_inside_tree() else null) as Button
		_paint_preview(focus if focus != null and _shown.has(focus) else _shown[0])


func _paint_preview(row: Button) -> void:
	if row == null:
		_preview.texture = TcgArt.card_back()
		_preview_mat.set_shader_parameter("tier", 0)
		for l: Label in [_p_name, _p_set, _p_tier, _p_count, _p_serial]:
			l.text = ""
		_p_beta.visible = false
		_p_new.visible = false
		return
	var cd := TcgCollection.card_by_id(str(row.get_meta("card_id")))
	var tier := str(cd.get("tier", "common"))
	var tex := TcgArt.load_card_texture(str(cd.get("image", "")))
	_preview.texture = tex if tex != null else TcgArt.card_back()
	_preview_mat.set_shader_parameter("tier", TcgCollection.tier_index(tier))
	_p_name.text = str(cd.get("name", ""))
	_p_set.text = "%s · %s/%d" % [str(cd.get("set_name", "")), str(cd.get("number", "?")), int(cd.get("set_total", 0))]
	_p_tier.text = str(TcgCollection.tier_info(tier).get("label", tier))
	_p_tier.add_theme_color_override("font_color", Color(str(TcgCollection.tier_info(tier).get("color", "#b4b8c4"))))
	var n := int(row.get_meta("count"))
	var owner := str(_texts.get("owner", "Você tem"))
	_p_count.text = "%s 1 cópia" % owner if n == 1 else "%s %d cópias" % [owner, n]
	var serial := int(row.get_meta("serial", 0))
	_p_serial.text = "Sai a cópia nº %s" % UiStyle.thousands(serial) if serial > 0 else ""
	_p_beta.visible = bool(row.get_meta("beta", false))
	_p_new.visible = bool(row.get_meta("fresh", false))


func _focus_row(i: int) -> void:
	if _shown.is_empty():
		return
	_shown[clampi(i, 0, _shown.size() - 1)].grab_focus()


func _on_row_input(event: InputEvent, row: Button) -> void:
	var step := 0
	if event.is_action_pressed("ui_tab_prev") or (event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_PAGEUP):
		step = -JUMP
	elif event.is_action_pressed("ui_tab_next") or (event is InputEventKey and event.pressed and (event as InputEventKey).keycode == KEY_PAGEDOWN):
		step = JUMP
	if step == 0:
		return
	_focus_row(_shown.find(row) + step)
	row.accept_event()


## Na busca: baixo vai à lista; Esc cancela (o LineEdit só pararia de editar).
func _on_field_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_down"):
		if _shown.is_empty():
			_cancel.grab_focus()
		else:
			_focus_row(0)
	elif event.is_action_pressed("ui_cancel"):
		Sfx.ui(Sfx.BACK)
		canceled.emit()
	else:
		return
	_field.accept_event()


## A rolagem acompanha o foco com folga (o anel de foco não é cortado).
func _on_focus_changed(c: Control) -> void:
	if not is_visible_in_tree() or c == null or c.get_parent() != _box:
		return
	var top := c.position.y + 4.0
	var bottom := top + c.size.y
	var pad := 8.0
	if top - pad < _scroll.scroll_vertical:
		_scroll.scroll_vertical = int(top - pad)
	elif bottom + pad > _scroll.scroll_vertical + _scroll.size.y:
		_scroll.scroll_vertical = int(ceilf(bottom + pad - _scroll.size.y))
