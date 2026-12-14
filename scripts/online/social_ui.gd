extends Control

## Tela Social (plano 2026-12-13-online-profile): por enquanto só a aba Perfil, com apelido, avatar, números do álbum e
## a vitrine de até 6 cartas. As abas Amigos, Chat e Trocas (planos 07 a 09) entram em TABS quando existirem; com uma
## aba só, a barra fica escondida. Os dados vêm do profile_service.gd que a tela inicial entrega em `set_service`.

signal closed
## "Abrir o Álbum TCG" (a vitrine é montada lá).
signal album_requested

const ProfileService := preload("res://scripts/online/profile_service.gd")
const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")
const ShinyFx := preload("res://scripts/shiny_fx.gd")

const STAGE_SIZE := Vector2(1056.0, 720.0)
const BODY := Rect2(24, 84, 1008, 584)
const SHEET := Rect2(24, 84, 330, 584)
const SHOWCASE := Rect2(368, 84, 664, 584)
const SLOT_SIZE := Vector2(196, 230)
const SLOT_GAP := Vector2(16, 10)
const SLOTS_TOP := 50.0
const CARD_SIZE := Vector2(132, 184)
const AVATAR := Rect2(24, 20, 282, 196)
const AVATAR_FEET := 170.0
const CARD_W := 600.0
## Abas da tela Social. As próximas etapas acrescentam ["friends", "Amigos"], ["chat", "Chat"] e ["trades", "Trocas"].
const TABS: Array[Array] = [["profile", "Perfil"]]

const BG_TOP := Color("1d1510")
const BG_BOT := Color("281d14")
const LEATHER := Color("281d14")
const LEATHER_DARK := Color("16100c")
const POCKET_EMPTY := Color("0e0a08")
const BORDER_WOOD := Color("8a6a3e")
const BORDER_MUTED := Color("4f3c24")
const GOLD := Color("ffd23f")
const INK := Color("f4ecd8")
const INK_SOFT := Color("c9bfa6")
const FOCUS_RING := Color("94f3cd")
const BETA := Color("7fd8e8")

var _service: Node
var _books: Dictionary = {}
var _type_colors: Dictionary = {}
var _built := false
var _tab := "profile"
## Estado mostrado: offline, loading, error, form, confirm, claiming ou profile.
var _state := ""
var _error := ""
var _confirming := false
var _claiming := false
var _time := 0.0

var _stage: Control
var _tab_bar: HBoxContainer
var _tab_buttons: Dictionary = {}
var _pages: Dictionary = {}
var _hint: Label

var _message: Control
var _msg_title: Label
var _msg_body: Label
var _retry: Button
var _msg_back: Button

var _form: Control
var _field: LineEdit
var _rule: Label
var _form_error: Label
var _continue: Button
var _form_back: Button

var _confirm: Control
var _confirm_name: Label
var _confirm_note: Label
var _confirm_ok: Button
var _confirm_edit: Button

var _profile_view: Control
var _avatar_frame: Panel
var _avatar_glow: ColorRect
var _avatar_holder: Node2D
var _avatar: PmdSprite
var _avatar_dex := -1
var _nick: Label
var _partner_line: Label
var _stat_values: Dictionary = {}
var _note: Label
var _reload: Button
var _open_album: Button
var _showcase_count: Label
var _showcase_hint: Label
var _slots: Array[Panel] = []
var _slot_cards: Array[TextureRect] = []
var _slot_mats: Array[ShaderMaterial] = []
var _slot_empty: Array[Control] = []
var _slot_beta: Array[Control] = []
var _slot_names: Array[Label] = []
var _slot_serials: Array[Label] = []


func _ready() -> void:
	_ensure_built()


## O serviço de perfil compartilhado com o álbum (title_screen.gd cria um só).
func set_service(service: Node) -> void:
	if _service == service:
		return
	_service = service
	if _service != null:
		_service.connect("updated", _on_updated)
		_service.connect("failed", _on_failed)


## Folhas dos Pokémon (data/sprites_meta.json), já lidas pela tela inicial.
func set_books(books: Dictionary) -> void:
	_books = books


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))
	var center := Vector2(w * 0.38, h * 0.42)
	for ring in 5:
		draw_circle(center, 140.0 + float(ring) * 90.0, Color(GOLD, 0.028 - float(ring) * 0.0045))


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _state != "profile":
		return
	_time += delta
	if _avatar != null:
		_avatar.advance(delta)
	for i in _slot_mats.size():
		var mat := _slot_mats[i]
		mat.set_shader_parameter("time_sec", _time)
		mat.set_shader_parameter("tilt", Vector2(sin(_time * 0.9 + float(i)) * 0.3, cos(_time * 0.7 + float(i)) * 0.22))


## Foco perdido (clique fora, por exemplo): qualquer tecla de navegação devolve o foco ao botão padrão.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action: String in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_focus_next", "ui_focus_prev"]:
		if event.is_action_pressed(action):
			focus_default()
			get_viewport().set_input_as_handled()
			return


# ---------------------------------------------------------------- API pública

## Mostra o estado atual do serviço (quem abre já pediu `refresh`).
func open() -> void:
	_ensure_built()
	_confirming = false
	_claiming = false
	_state = ""
	_paint()


## Esc / B: da confirmação volta ao formulário; fora dela, fecha a tela.
func back() -> void:
	if _state == "confirm":
		_confirming = false
		Sfx.ui(Sfx.BACK)
		_paint()
		return
	Sfx.ui(Sfx.BACK)
	closed.emit()


func focus_default() -> void:
	if not is_inside_tree():
		return
	var target := _default_focus()
	if target != null:
		target.grab_focus.call_deferred()


func state() -> String:
	return _state


func current_tab() -> String:
	return _tab


# ---------------------------------------------------------------- estado

func _on_updated() -> void:
	_error = ""
	_claiming = false
	_confirming = false
	if _built:
		_paint()


func _on_failed(message: String) -> void:
	_error = message
	if _claiming:
		_claiming = false
		_confirming = false
	if _built:
		_paint()


func _resolve() -> String:
	if _service == null or not bool(_service.call("is_online")):
		return "offline"
	var busy := bool(_service.get("busy"))
	if (_service.get("profile") as Dictionary).is_empty():
		return "error" if _error != "" and not busy else "loading"
	if not bool(_service.call("has_nickname")):
		if _claiming:
			return "claiming"
		return "confirm" if _confirming else "form"
	return "profile"


func _paint() -> void:
	var was := _state
	_state = _resolve()
	_message.visible = _state in ["offline", "loading", "error"]
	_form.visible = _state == "form"
	_confirm.visible = _state in ["confirm", "claiming"]
	_profile_view.visible = _state == "profile"
	match _state:
		"offline":
			_show_message("Sem conta conectada",
				"O perfil, a vitrine e, nas próximas versões, amigos e trocas precisam da sua conta online. Entre com seu e-mail ao abrir o jogo.",
				false)
		"loading":
			_show_message("Carregando perfil", "Buscando seu perfil no servidor...", false)
		"error":
			_show_message("Não foi possível carregar", _error, true)
		"form":
			_paint_form()
		"confirm", "claiming":
			_paint_confirm()
		"profile":
			_paint_profile()
	_hint.text = _hint_text()
	if _state != was and is_visible_in_tree():
		focus_default()


func _default_focus() -> Control:
	match _state:
		"error":
			return _retry
		"offline", "loading":
			return _msg_back
		"form":
			return _field
		"confirm", "claiming":
			return _confirm_edit
		"profile":
			return _open_album
	return null


func _hint_text() -> String:
	match _state:
		"form":
			return "[Enter] Continuar   [Esc] Acampamento"
		"confirm":
			return "[Enter] Escolher   [Esc] Editar"
		"profile":
			return "[Setas] Escolher   [Enter] Confirmar   [Esc] Acampamento"
	return "[Enter] Confirmar   [Esc] Acampamento"


# ---------------------------------------------------------------- construção

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/type_color.json"))
	if parsed is Dictionary:
		_type_colors = parsed
	_stage = Control.new()
	_stage.name = "PalcoSocial"
	_stage.set_anchors_preset(Control.PRESET_CENTER)
	_stage.offset_left = -STAGE_SIZE.x * 0.5
	_stage.offset_top = -STAGE_SIZE.y * 0.5
	_stage.offset_right = STAGE_SIZE.x * 0.5
	_stage.offset_bottom = STAGE_SIZE.y * 0.5
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)
	_build_header()
	var page := Control.new()
	page.name = "Aba_profile"
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(page)
	_pages["profile"] = page
	_build_message(page)
	_build_form(page)
	_build_confirm(page)
	_build_profile(page)
	_hint = UiStyle.label("", UiStyle.bold, 12, INK_SOFT)
	_hint.position = Vector2(24, 680)
	_hint.size = Vector2(1008, 22)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(_hint)
	_paint()


func _build_header() -> void:
	var title := UiStyle.label("SOCIAL", UiStyle.bold, 22, GOLD)
	title.position = Vector2(24, 14)
	_stage.add_child(title)
	var sub := UiStyle.label("Seu perfil e a vitrine de cartas", UiStyle.regular, 11, INK_SOFT)
	sub.position = Vector2(26, 46)
	sub.size = Vector2(460, 16)
	_stage.add_child(sub)
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "Abas"
	_tab_bar.position = Vector2(380, 22)
	_tab_bar.size = Vector2(500, 34)
	_tab_bar.add_theme_constant_override("separation", 8)
	_tab_bar.visible = TABS.size() > 1
	_stage.add_child(_tab_bar)
	for pair: Array in TABS:
		var b := Button.new()
		b.name = "Aba_" + str(pair[0])
		b.text = str(pair[1])
		b.custom_minimum_size = Vector2(110, 34)
		b.focus_mode = Control.FOCUS_NONE
		_leather(b, 11)
		_tab_bar.add_child(b)
		_tab_buttons[str(pair[0])] = b
	var back_btn := Button.new()
	back_btn.name = "Voltar"
	back_btn.text = "[Esc] Voltar"
	back_btn.position = Vector2(912, 22)
	back_btn.size = Vector2(120, 34)
	back_btn.focus_mode = Control.FOCUS_NONE
	_leather(back_btn, 11)
	back_btn.pressed.connect(back)
	_stage.add_child(back_btn)


## Cartão central (mensagens, formulário e confirmação) sobre o corpo da tela.
func _card(parent: Control, node_name: String) -> VBoxContainer:
	var center := CenterContainer.new()
	center.name = node_name
	center.position = BODY.position
	center.size = BODY.size
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(CARD_W, 0)
	var box := UiStyle.box(LEATHER, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	box.border_width_top = 4
	box.set_content_margin_all(24)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 4)
	panel.add_theme_stylebox_override("panel", box)
	center.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)
	return col


func _build_message(page: Control) -> void:
	var col := _card(page, "Mensagem")
	_message = col.get_parent().get_parent() as Control
	_msg_title = UiStyle.label("", UiStyle.bold, 18, GOLD)
	col.add_child(_msg_title)
	_msg_body = UiStyle.label("", UiStyle.regular, 13, INK, true)
	_msg_body.name = "Texto"
	col.add_child(_msg_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_retry = _button("TentarDeNovo", "Tentar de novo", true)
	_retry.pressed.connect(_on_retry)
	row.add_child(_retry)
	_msg_back = _button("VoltarAcampamento", "Voltar ao acampamento", false)
	_msg_back.pressed.connect(back)
	row.add_child(_msg_back)


func _build_form(page: Control) -> void:
	var col := _card(page, "Formulario")
	_form = col.get_parent().get_parent() as Control
	col.add_child(UiStyle.label("Escolha seu apelido", UiStyle.bold, 18, GOLD))
	col.add_child(UiStyle.label("É o nome que os outros jogadores vão ver no seu perfil e, nas próximas versões, na lista de amigos e nas trocas.",
		UiStyle.regular, 12, INK, true))
	var warn := PanelContainer.new()
	var wbox := UiStyle.box(Color("2c1611"), UiStyle.RED.darkened(0.2), 2, 0).duplicate() as StyleBoxFlat
	wbox.set_content_margin_all(10)
	warn.add_theme_stylebox_override("panel", wbox)
	warn.add_child(UiStyle.label("Atenção: depois de confirmado, o apelido NÃO pode ser trocado.", UiStyle.bold, 12, Color("ffb3a8"), true))
	col.add_child(warn)
	_field = LineEdit.new()
	_field.name = "Apelido"
	_field.max_length = 16
	_field.placeholder_text = "Seu apelido"
	_field.custom_minimum_size = Vector2(0, 44)
	_field.context_menu_enabled = false
	_field.virtual_keyboard_enabled = true
	_field.add_theme_font_override("font", _name_font())
	_field.add_theme_font_size_override("font_size", 20)
	_field.add_theme_color_override("font_color", INK)
	_field.add_theme_color_override("font_placeholder_color", Color("6e5a44"))
	_field.add_theme_color_override("caret_color", GOLD)
	var fbox := UiStyle.box(LEATHER_DARK, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	fbox.content_margin_left = 12
	fbox.content_margin_right = 12
	_field.add_theme_stylebox_override("normal", fbox)
	var ffocus := fbox.duplicate() as StyleBoxFlat
	ffocus.border_color = FOCUS_RING
	ffocus.draw_center = false
	_field.add_theme_stylebox_override("focus", ffocus)
	_field.text_changed.connect(func(_t: String) -> void:
		_error = ""
		_paint_form())
	_field.text_submitted.connect(func(_t: String) -> void: _on_continue())
	_field.gui_input.connect(_on_field_input)
	col.add_child(_field)
	_rule = UiStyle.label("", UiStyle.regular, 12, INK_SOFT, true)
	_rule.name = "Regra"
	col.add_child(_rule)
	_form_error = UiStyle.label("", UiStyle.bold, 12, UiStyle.RED, true)
	_form_error.name = "Erro"
	col.add_child(_form_error)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_continue = _button("Continuar", "Continuar", true)
	_continue.pressed.connect(_on_continue)
	row.add_child(_continue)
	_form_back = _button("VoltarFormulario", "Voltar", false)
	_form_back.pressed.connect(back)
	row.add_child(_form_back)
	# Teclado e controle saem do campo para baixo/para cima; o campo não prende o foco.
	_field.focus_neighbor_bottom = _field.get_path_to(_continue)
	_field.focus_neighbor_top = _field.get_path_to(_form_back)
	_field.focus_next = _field.get_path_to(_continue)
	_continue.focus_neighbor_top = _continue.get_path_to(_field)
	_form_back.focus_neighbor_top = _form_back.get_path_to(_field)
	_continue.focus_neighbor_bottom = _continue.get_path_to(_field)
	_form_back.focus_neighbor_bottom = _form_back.get_path_to(_field)


func _build_confirm(page: Control) -> void:
	var col := _card(page, "Confirmacao")
	_confirm = col.get_parent().get_parent() as Control
	col.add_child(UiStyle.label("Confirmar apelido", UiStyle.bold, 18, GOLD))
	_confirm_name = UiStyle.label("", _name_font(), 30, INK)
	_confirm_name.name = "ApelidoEscolhido"
	_confirm_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := PanelContainer.new()
	var pbox := UiStyle.box(LEATHER_DARK, GOLD, 2, 0).duplicate() as StyleBoxFlat
	pbox.set_content_margin_all(12)
	plate.add_theme_stylebox_override("panel", pbox)
	plate.add_child(_confirm_name)
	col.add_child(plate)
	_confirm_note = UiStyle.label("", UiStyle.regular, 12, INK, true)
	col.add_child(_confirm_note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_confirm_ok = _button("Confirmar", "Confirmar apelido", true)
	_confirm_ok.pressed.connect(_on_confirm)
	row.add_child(_confirm_ok)
	_confirm_edit = _button("Editar", "Editar", false)
	_confirm_edit.pressed.connect(func() -> void:
		_confirming = false
		Sfx.ui(Sfx.BACK)
		_paint())
	row.add_child(_confirm_edit)


func _build_profile(page: Control) -> void:
	_profile_view = Control.new()
	_profile_view.name = "Perfil"
	_profile_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	page.add_child(_profile_view)
	_build_sheet()
	_build_showcase()
	_reload.focus_neighbor_right = _reload.get_path_to(_open_album)
	_open_album.focus_neighbor_left = _open_album.get_path_to(_reload)
	for b: Button in [_reload, _open_album]:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()


func _panel(node_name: String, r: Rect2) -> Panel:
	var p := Panel.new()
	p.name = node_name
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(LEATHER, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	box.border_width_top = 4
	p.add_theme_stylebox_override("panel", box)
	return p


func _build_sheet() -> void:
	var sheet := _panel("Ficha", SHEET)
	_profile_view.add_child(sheet)
	_avatar_frame = Panel.new()
	_avatar_frame.name = "Avatar"
	_avatar_frame.position = AVATAR.position
	_avatar_frame.size = AVATAR.size
	_avatar_frame.clip_contents = true
	_avatar_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_frame.add_theme_stylebox_override("panel", UiStyle.box(Color("120c09"), BORDER_MUTED, 2, 0).duplicate())
	sheet.add_child(_avatar_frame)
	_avatar_glow = ColorRect.new()
	_avatar_glow.position = Vector2(2, AVATAR.size.y * 0.45)
	_avatar_glow.size = Vector2(AVATAR.size.x - 4, AVATAR.size.y * 0.55 - 2)
	_avatar_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_frame.add_child(_avatar_glow)
	var ground := ColorRect.new()
	ground.color = Color(0, 0, 0, 0.4)
	ground.position = Vector2(AVATAR.size.x * 0.5 - 34, AVATAR_FEET - 4)
	ground.size = Vector2(68, 8)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_frame.add_child(ground)
	_avatar_holder = Node2D.new()
	_avatar_holder.position = Vector2(AVATAR.size.x * 0.5, AVATAR_FEET)
	_avatar_frame.add_child(_avatar_holder)
	_avatar = PmdSprite.new()
	_avatar_holder.add_child(_avatar)
	var w := SHEET.size.x - 32.0
	_nick = UiStyle.label("", _name_font(), 24, GOLD)
	_nick.name = "ApelidoPerfil"
	_nick.position = Vector2(16, 228)
	_nick.size = Vector2(w, 28)
	_nick.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_nick.clip_text = true
	_nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	sheet.add_child(_nick)
	_partner_line = UiStyle.label("", UiStyle.regular, 12, INK_SOFT)
	_partner_line.name = "Parceiro"
	_partner_line.position = Vector2(16, 263)
	_partner_line.size = Vector2(w, 16)
	_partner_line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_partner_line.clip_text = true
	_partner_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	sheet.add_child(_partner_line)
	var y := 290.0
	for row: Array in [["album", "Álbum", "cartas diferentes"], ["copies", "Cópias", "cartas no total"], ["runs", "Partidas", "jogadas nesta conta"]]:
		var cell := Panel.new()
		cell.position = Vector2(16, y)
		cell.size = Vector2(w, 50)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override("panel", UiStyle.box(LEATHER_DARK, BORDER_MUTED, 1, 0))
		sheet.add_child(cell)
		var t := UiStyle.label(str(row[1]), UiStyle.bold, 12, INK)
		t.position = Vector2(12, 7)
		cell.add_child(t)
		var s := UiStyle.label(str(row[2]), UiStyle.regular, 11, INK_SOFT)
		s.position = Vector2(12, 27)
		cell.add_child(s)
		var v := UiStyle.label("", UiStyle.bold, 16, GOLD)
		v.name = "Valor_" + str(row[0])
		v.position = Vector2(120, 13)
		v.size = Vector2(w - 132, 24)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(v)
		_stat_values[str(row[0])] = v
		y += 58.0
	_note = UiStyle.label("", UiStyle.bold, 12, INK_SOFT, true)
	_note.name = "Aviso"
	_note.position = Vector2(16, 466)
	_note.size = Vector2(w, 52)
	_note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	sheet.add_child(_note)
	_reload = _button("Atualizar", "Atualizar", false)
	_reload.position = Vector2(16, 526)
	_reload.size = Vector2(w, 38)
	_reload.pressed.connect(_on_retry)
	sheet.add_child(_reload)


func _build_showcase() -> void:
	var panel := _panel("Vitrine", SHOWCASE)
	_profile_view.add_child(panel)
	var head := UiStyle.label("VITRINE", UiStyle.bold, 16, GOLD)
	head.position = Vector2(22, 16)
	panel.add_child(head)
	_showcase_count = UiStyle.label("", UiStyle.bold, 12, INK)
	_showcase_count.name = "ContagemVitrine"
	_showcase_count.position = Vector2(SHOWCASE.size.x - 222, 18)
	_showcase_count.size = Vector2(200, 20)
	_showcase_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_showcase_count)
	var grid_w := SLOT_SIZE.x * 3.0 + SLOT_GAP.x * 2.0
	var left := (SHOWCASE.size.x - grid_w) * 0.5
	for i in ProfileService.SHOWCASE_MAX:
		var at := Vector2(left + float(i % 3) * (SLOT_SIZE.x + SLOT_GAP.x), SLOTS_TOP + float(i / 3) * (SLOT_SIZE.y + SLOT_GAP.y))
		_build_slot(panel, i, at)
	var bottom := SLOTS_TOP + SLOT_SIZE.y * 2.0 + SLOT_GAP.y + 8.0
	_showcase_hint = UiStyle.label("", UiStyle.regular, 12, INK_SOFT, true)
	_showcase_hint.name = "DicaVitrine"
	_showcase_hint.position = Vector2(left, bottom)
	_showcase_hint.size = Vector2(grid_w - 232, 44)
	_showcase_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_showcase_hint)
	_open_album = _button("AbrirAlbum", "Abrir o Álbum TCG", true)
	_open_album.position = Vector2(left + grid_w - 218, bottom + 3)
	_open_album.size = Vector2(218, 38)
	_open_album.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		album_requested.emit())
	panel.add_child(_open_album)


func _build_slot(panel: Panel, i: int, at: Vector2) -> void:
	var slot := Panel.new()
	slot.name = "Vitrine%d" % i
	slot.position = at
	slot.size = SLOT_SIZE
	slot.mouse_filter = Control.MOUSE_FILTER_PASS
	slot.add_theme_stylebox_override("panel", UiStyle.box(POCKET_EMPTY, BORDER_MUTED, 2, 0).duplicate())
	panel.add_child(slot)
	_slots.append(slot)
	var card_at := Vector2((SLOT_SIZE.x - CARD_SIZE.x) * 0.5, 8)
	var card := TextureRect.new()
	card.name = "Carta"
	card.position = card_at
	card.size = CARD_SIZE
	card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CARD_FX
	mat.set_shader_parameter("pixel_grid", 56.0)
	card.material = mat
	slot.add_child(card)
	_slot_cards.append(card)
	_slot_mats.append(mat)
	var empty := Control.new()
	empty.name = "Vazio"
	empty.position = card_at
	empty.size = CARD_SIZE
	empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.add_child(empty)
	_slot_empty.append(empty)
	var back_art := TextureRect.new()
	back_art.texture = TcgArt.card_back()
	back_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back_art.size = CARD_SIZE
	back_art.modulate = Color(0.5, 0.42, 0.32, 0.1)
	back_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	empty.add_child(back_art)
	var free_lbl := UiStyle.label("Espaço livre", UiStyle.bold, 11, INK_SOFT)
	free_lbl.position = Vector2(0, CARD_SIZE.y * 0.5 + 14)
	free_lbl.size = Vector2(CARD_SIZE.x, 18)
	free_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.add_child(free_lbl)
	var num := UiStyle.label(str(i + 1), UiStyle.bold, 32, Color("6e5a44"))
	num.position = Vector2(0, CARD_SIZE.y * 0.5 - 30)
	num.size = Vector2(CARD_SIZE.x, 40)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty.add_child(num)
	var beta := _beta_chip()
	beta.position = card_at + Vector2(CARD_SIZE.x - 40, -4)
	slot.add_child(beta)
	_slot_beta.append(beta)
	var name_lbl := UiStyle.label("", UiStyle.bold, 11, INK)
	name_lbl.position = Vector2(8, card_at.y + CARD_SIZE.y + 3)
	name_lbl.size = Vector2(SLOT_SIZE.x - 16, 16)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	slot.add_child(name_lbl)
	_slot_names.append(name_lbl)
	var serial := UiStyle.label("", UiStyle.regular, 11, INK_SOFT)
	serial.position = Vector2(8, card_at.y + CARD_SIZE.y + 19)
	serial.size = Vector2(SLOT_SIZE.x - 16, 16)
	serial.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	serial.clip_text = true
	slot.add_child(serial)
	_slot_serials.append(serial)


## O apelido aparece numa fonte com minúsculas de verdade: a Silkscreen desenha tudo em caixa alta, e quem escolhe um
## apelido para sempre precisa ver "Ana" e "ANA" diferentes.
static func _name_font() -> Font:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.6
	return f


## Selo das cartas vindas do vínculo beta (decisão D9): só visual.
static func _beta_chip() -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = "Beta"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(BETA, Color("12303a"), 2, 0).duplicate() as StyleBoxFlat
	box.content_margin_left = 5
	box.content_margin_right = 5
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", box)
	chip.add_child(UiStyle.label("BETA", UiStyle.bold, 9, Color("0b1d24")))
	return chip


func _button(node_name: String, text: String, primary: bool) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if primary:
		_gold(b, 13)
	else:
		_leather(b, 12)
	return b


func _leather(b: Button, font_size: int) -> void:
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", UiStyle.box(Color("3a2a16"), BORDER_WOOD, 2, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color("2a1e10"), GOLD, 2, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("523a1e"), GOLD, 2, 0))
	b.add_theme_stylebox_override("focus", _ring())
	b.add_theme_stylebox_override("disabled", UiStyle.box(Color("221810"), BORDER_MUTED, 2, 0))
	for fc: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, INK)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_disabled_color", Color("6e5a44"))


func _gold(b: Button, font_size: int) -> void:
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", font_size)
	var box := UiStyle.box(Color("f0a31e"), Color("c47a27"), 2, 0).duplicate() as StyleBoxFlat
	box.border_width_bottom = 4
	var hot := UiStyle.box(Color("ffe37a"), Color("c47a27"), 2, 0).duplicate() as StyleBoxFlat
	hot.border_width_bottom = 4
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color("d4890f"), Color("c47a27"), 2, 0))
	b.add_theme_stylebox_override("focus", _ring())
	b.add_theme_stylebox_override("disabled", UiStyle.box(Color("5a4426"), Color("4f3c24"), 2, 0))
	for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, Color("3a2300"))
	b.add_theme_color_override("font_disabled_color", Color("9a8462"))


## Anel de foco por cima do estilo do botão (o foco fica visível em qualquer estado).
static func _ring() -> StyleBoxFlat:
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = FOCUS_RING
	ring.set_border_width_all(3)
	ring.expand_margin_left = 3
	ring.expand_margin_right = 3
	ring.expand_margin_top = 3
	ring.expand_margin_bottom = 3
	return ring


# ---------------------------------------------------------------- pintura

func _show_message(title: String, body: String, can_retry: bool) -> void:
	_msg_title.text = title
	_msg_body.text = body
	_retry.visible = can_retry
	_msg_back.text = "Voltar ao acampamento"


func _paint_form() -> void:
	var name := _field.text.strip_edges()
	var ok := ProfileService.valid_nickname(name)
	if name.is_empty():
		_rule.text = "De 3 a 16 caracteres: letras, números ou _ (sem espaços)."
		_rule.add_theme_color_override("font_color", INK_SOFT)
	elif ok:
		_rule.text = "Formato válido. O servidor confere se ninguém já usa."
		_rule.add_theme_color_override("font_color", UiStyle.GREEN)
	else:
		_rule.text = "Use de 3 a 16 letras, números ou _ (sem espaços nem símbolos)."
		_rule.add_theme_color_override("font_color", Color("ffb3a8"))
	_form_error.text = _error
	_form_error.visible = _error != ""
	_continue.disabled = not ok


func _paint_confirm() -> void:
	var claiming := _state == "claiming"
	_confirm_name.text = _field.text.strip_edges()
	_confirm_note.text = "Registrando o apelido..." if claiming \
		else "Este será o seu nome nesta conta para sempre. Confira cada letra: não dá para trocar depois."
	_confirm_ok.disabled = claiming
	_confirm_edit.disabled = claiming


func _paint_profile() -> void:
	var p: Dictionary = _service.get("profile")
	_nick.text = str(p.get("nickname", ""))
	(_stat_values["album"] as Label).text = "%d / %d" % [int(p.get("unique_cards", 0)), int(p.get("catalog_total", TcgCollection.total_cards()))]
	(_stat_values["copies"] as Label).text = UiStyle.thousands(int(p.get("total_copies", 0)))
	(_stat_values["runs"] as Label).text = UiStyle.thousands(int(p.get("runs", 0)))
	_paint_avatar()
	var shown: Array = _service.call("showcase")
	_showcase_count.text = "%d / %d cartas" % [shown.size(), ProfileService.SHOWCASE_MAX]
	for i in _slots.size():
		_paint_slot(i, shown[i] as Dictionary if i < shown.size() else {})
	if shown.size() >= ProfileService.SHOWCASE_MAX:
		_showcase_hint.text = "Vitrine cheia. Para trocar, tire uma carta no Álbum TCG."
	else:
		_showcase_hint.text = "Para preencher: no Álbum TCG, escolha uma carta sua e use \"Pôr na vitrine\"."
	var busy := bool(_service.get("busy"))
	_reload.disabled = busy
	if _error != "":
		_note.text = _error
		_note.add_theme_color_override("font_color", UiStyle.RED)
	elif busy:
		_note.text = "Atualizando..."
		_note.add_theme_color_override("font_color", INK_SOFT)
	else:
		_note.text = ""


func _paint_slot(i: int, entry: Dictionary) -> void:
	var box := _slots[i].get_theme_stylebox("panel") as StyleBoxFlat
	var card := _slot_cards[i]
	if entry.is_empty():
		card.visible = false
		card.texture = null
		_slot_empty[i].visible = true
		_slot_beta[i].visible = false
		_slot_names[i].text = ""
		_slot_serials[i].text = ""
		box.border_color = BORDER_MUTED
		box.bg_color = POCKET_EMPTY
		return
	var cd := TcgCollection.card_by_id(str(entry.get("card_id", "")))
	var tier := str(cd.get("tier", "common"))
	var tcol := Color(str(TcgCollection.tier_info(tier).get("color", "#b4b8c4")))
	var tex := TcgArt.load_card_texture(str(cd.get("image", "")))
	card.texture = tex if tex != null else TcgArt.card_back()
	card.visible = true
	_slot_mats[i].set_shader_parameter("tier", TcgCollection.tier_index(tier))
	_slot_mats[i].set_shader_parameter("reveal", 0.0)
	_slot_empty[i].visible = false
	_slot_beta[i].visible = bool(entry.get("beta", false))
	_slot_names[i].text = str(cd.get("name", entry.get("card_id", "")))
	_slot_names[i].add_theme_color_override("font_color", GOLD if tier in ["holo", "ultra", "secret"] else INK)
	_slot_serials[i].text = "Cópia nº %s" % UiStyle.thousands(int(entry.get("serial_no", 0)))
	box.border_color = tcol.darkened(0.15)
	box.bg_color = Color("211710")


func _paint_avatar() -> void:
	var save := get_node_or_null("/root/SaveGame")
	var dex := int(save.call("partner_dex")) if save != null else 4
	if _books.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
		_books = parsed if parsed is Dictionary else {"_": {}}
	var book: Dictionary = _books.get(str(dex), {})
	var mon := Stats.mon_of(dex)
	var types: Array = mon.get("types", [])
	var tint := Color(str(_type_colors.get(str(types[0]), "#ff7b3d"))) if not types.is_empty() else GOLD
	_avatar_glow.color = Color(tint, 0.18)
	(_avatar_frame.get_theme_stylebox("panel") as StyleBoxFlat).border_color = tint.darkened(0.3)
	var shiny := save != null and bool(save.call("partner_shiny"))
	var skin := str(save.call("partner_skin")) if save != null else ""
	var parts: Array[String] = [str(mon.get("name", "#%d" % dex))]
	if shiny:
		parts.append("Brilhante")
	if skin != "":
		var sk := Skins.by_id(skin)
		parts.append(sk.name if sk != null and sk.name != "" else skin)
	_partner_line.text = "Parceiro: " + " · ".join(parts)
	var can_draw := (not book.is_empty() or dex == 4) and ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % dex)
	_avatar.visible = can_draw
	if not can_draw:
		return
	_avatar.facing = 0
	_avatar.shiny = shiny
	_avatar.skin = skin
	if _avatar_dex != dex:
		_avatar_dex = dex
		_avatar.use_line(dex, book)
	var frame_h := float((book.get("Idle", PmdSprite.SHEETS.get("Idle", {})) as Dictionary).get("h", 40))
	var k := clampf(floorf(AVATAR_FEET * 1.35 / frame_h), 2.0, 5.0)
	_avatar_holder.scale = Vector2.ONE * k / PmdSprite.ART
	ShinyFx.dress_player(_avatar_holder, shiny, Vector2(0, -22))


# ---------------------------------------------------------------- ações

func _on_retry() -> void:
	if _service == null:
		return
	Sfx.ui(Sfx.CONFIRM)
	_error = ""
	_service.call("refresh")
	_paint()


## O LineEdit usaria cima/baixo para o cursor e Esc para parar de editar: aqui baixo sai para os botões e Esc/B fecha
## a tela como em qualquer outro ponto, para o teclado e o controle nunca ficarem presos no campo.
func _on_field_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_down"):
		_continue.grab_focus()
	elif event.is_action_pressed("ui_cancel"):
		back()
	else:
		return
	_field.accept_event()


func _on_continue() -> void:
	if _state != "form" or not ProfileService.valid_nickname(_field.text.strip_edges()):
		return
	Sfx.ui(Sfx.CONFIRM)
	_error = ""
	_confirming = true
	_paint()


func _on_confirm() -> void:
	if _state != "confirm" or _service == null:
		return
	Sfx.ui(Sfx.CONFIRM)
	_error = ""
	_claiming = true
	_service.call("claim", _field.text.strip_edges())
	if _claiming:
		_paint()
