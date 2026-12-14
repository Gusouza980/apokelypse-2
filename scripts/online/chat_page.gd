extends Control

## Conversa com um amigo, dentro da aba Amigos da tela Social (plano 2026-12-13-online-chat). Os dados vêm do autoload
## OnlineChat (chat_service.gd), entregue por friends_page.gd em `set_service`; quem abre e fecha a conversa no serviço
## é friends_page.gd.
## - Histórico: as linhas são criadas uma vez por mensagem (o serviço só acrescenta), então a consulta de 3 s não tira
##   o foco, a rolagem nem o texto do campo. A rolagem acompanha o fim só se já estava no fim.
## - Todo texto que vem do servidor vai em Label (nunca BBCode).
## - Campo: Enter envia; o texto só some no sinal `sent`. Com envio pendente o campo fica só para leitura.
## - Carta anexada (card_picker.gd), carta ampliada, silenciar e denunciar (com confirmação, foco em Cancelar).

signal back_requested
## Abriu ou fechou uma janela por cima (a tela Social atualiza o rodapé).
signal changed

const S := preload("res://scripts/online/social_style.gd")
const CardPicker := preload("res://scripts/online/card_picker.gd")
const ChatService := preload("res://scripts/online/chat_service.gd")
const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")

const BODY := Rect2(24, 84, 1008, 584)
const SIDE := Rect2(24, 84, 330, 584)
const MAIN := Rect2(368, 84, 664, 584)
const HISTORY := Rect2(16, 86, 632, 386)
const BUBBLE_MIN := 170.0
const BUBBLE_MAX := 440.0
const BUBBLE_PAD := 12
const BODY_SIZE := 15
const THUMB := Vector2(56, 78)
const PORTRAIT := 64.0
const ZOOM_CARD := Vector2(300, 418)
const MODERATION := "As conversas ficam guardadas no servidor para moderação. Não mande senhas nem dados pessoais."
## Perto do fim (px): a rolagem continua acompanhando as mensagens novas.
const FOLLOW_SLACK := 24.0
const MINE_BG := Color("33270f")
const MINE_BORDER := Color("a8862e")
const THEIRS_BG := Color("16100c")
const THEIRS_BORDER := Color("5f4a2e")
const THEIRS_NAME := Color("9fd0e0")

var _svc: Node
var _nick := ""
var _type_colors: Dictionary = {}
var _built := false
## A rolagem está no fim: mensagens novas descem junto.
var _follow := true
var _rows: Dictionary = {} ## id -> linha
var _row_ids: Array[int] = []
var _card := ""
var _notice_set := false
var _muting := false
var _report_id := 0
var _report_sending := false
var _zoom_from: Control

var _portrait: Panel
var _portrait_pic: TextureRect
var _side_nick: Label
var _side_status: Label
var _share: Button
var _mute: Button
var _mute_note: Label
var _back: Button

var _head_count: Label
var _notice: Label
var _scroll: ScrollContainer
var _list: VBoxContainer
var _empty: Label
var _pending_row: Control
var _pending_text: Label
var _pending_status: Label
var _pending_retry: Button
var _pending_discard: Button
var _attach: PanelContainer
var _attach_label: Label
var _attach_remove: Button
var _counter: Label
var _field: LineEdit
var _send: Button

var _picker: CardPicker
var _zoom: Control
var _zoom_card: TextureRect
var _zoom_mat: ShaderMaterial
var _zoom_name: Label
var _zoom_info: Label
var _zoom_close: Button
var _report: Control
var _report_quote: Label
var _report_body: Label
var _report_reason: LineEdit
var _report_ok: Button
var _report_cancel: Button


func _ready() -> void:
	_ensure_built()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func set_service(service: Node) -> void:
	if _svc == service:
		return
	if _svc != null:
		_svc.disconnect("updated", _on_updated)
		_svc.disconnect("failed", _on_failed)
		_svc.disconnect("sent", _on_sent)
		_svc.disconnect("reported", _on_reported)
	_svc = service
	if _svc != null:
		_svc.connect("updated", _on_updated)
		_svc.connect("failed", _on_failed)
		_svc.connect("sent", _on_sent)
		_svc.connect("reported", _on_reported)


func set_type_colors(colors: Dictionary) -> void:
	_type_colors = colors


func nickname() -> String:
	return _nick


## Prepara a tela para `nick` (o serviço já recebeu `open`): limpa o histórico, o campo e as janelas.
func open(nick: String, friend: Dictionary, status: String, status_color: Color) -> void:
	_ensure_built()
	var same := nick == _nick
	_nick = nick
	if not same:
		_field.text = ""
		_card = ""
	_clear_rows()
	_follow = true
	_muting = false
	_close_modals()
	_set_notice("", false)
	update_friend(friend, status, status_color)
	paint()


## Saiu da conversa: nada da anterior fica à vista.
func reset() -> void:
	_close_modals()
	_nick = ""
	_card = ""
	if _built:
		_field.text = ""
		_clear_rows()


## Avatar e presença do amigo no painel da esquerda (`status` e a cor vêm da lista de amigos).
func update_friend(f: Dictionary, status: String, color: Color) -> void:
	_side_nick.text = _nick
	_side_status.text = status
	_side_status.add_theme_color_override("font_color", color if color != S.INK_FAINT else S.INK_SOFT)
	if f.is_empty():
		_portrait_pic.visible = false
		return
	var dex := int(f.get("dex", 4))
	var tex := HudKit.idle_portrait(dex, bool(f.get("shiny", false)), str(f.get("skin", "")) if f.get("skin") is String else "")
	_portrait_pic.visible = tex != null
	if tex != null:
		_portrait_pic.texture = tex
		var used := tex.get_size()
		var room := PORTRAIT - 8.0
		var k := clampf(floorf(minf(room / used.x, room / used.y) * 2.0) * 0.5, 0.5, 3.0)
		_portrait_pic.size = (used * k).round()
		_portrait_pic.position = Vector2((PORTRAIT - _portrait_pic.size.x) * 0.5, PORTRAIT - 4.0 - _portrait_pic.size.y).round()
	var types: Array = Stats.mon_of(dex).get("types", [])
	var tint := Color(str(_type_colors.get(str(types[0]), "#8a6a3e"))) if not types.is_empty() else S.BORDER_MUTED
	(_portrait.get_theme_stylebox("panel") as StyleBoxFlat).border_color = tint.darkened(0.3)


func is_modal() -> bool:
	return _built and (_picker.visible or _zoom.visible or _report.visible)


## Esc/B: fecha a janela por cima, se houver. Devolve true se tratou aqui.
func back() -> bool:
	if _zoom.visible:
		_close_zoom()
		return true
	if _picker.visible:
		Sfx.ui(Sfx.BACK)
		_close_picker()
		return true
	if _report.visible:
		if not _report_sending:
			Sfx.ui(Sfx.BACK)
			_close_report()
		return true
	return false


## Foco adiado que não reclama se o nó saiu da tela nesse meio-tempo.
func _grab(c: Control) -> void:
	if is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


func default_focus() -> Control:
	if _zoom.visible:
		return _zoom_close
	if _picker.visible:
		return _picker.default_focus()
	if _report.visible:
		return _report_cancel
	if _pending_retry.is_visible_in_tree():
		return _pending_retry
	return _field


func focus_default() -> void:
	if is_inside_tree():
		_grab.call_deferred(default_focus())


func hint_text() -> String:
	if _zoom.visible:
		return "[Enter] Fechar   [Esc] Fechar"
	if _picker.visible:
		return "[Setas] Escolher   [Q/E · LB/RB] Pular %d   [Enter] Anexar   [Esc] Cancelar" % CardPicker.JUMP
	if _report.visible:
		return "[Setas] Escolher   [Enter] Confirmar   [Esc] Cancelar"
	return "[Enter] Enviar   [Cima] Mensagens   [Esc] Lista de amigos   [Q/E · LB/RB] Abas (fora do campo)"


## Texto do campo e carta anexada (checks).
func draft() -> String:
	return _field.text


func attached_card() -> String:
	return _card


# ---------------------------------------------------------------- construção

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_side()
	_build_main()
	_picker = CardPicker.new()
	_picker.name = "SeletorDeCarta"
	add_child(_picker)
	_picker.build()
	_picker.picked.connect(_on_picked)
	_picker.canceled.connect(_close_picker)
	_build_zoom()
	_build_report()


func _build_side() -> void:
	var side := S.panel("Conversa_Lado", SIDE)
	add_child(side)
	var w := SIDE.size.x - 32.0
	_portrait = Panel.new()
	_portrait.name = "RetratoConversa"
	_portrait.position = Vector2(16, 16)
	_portrait.size = Vector2(PORTRAIT, PORTRAIT)
	_portrait.clip_contents = true
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.add_theme_stylebox_override("panel", UiStyle.box(Color("120c09"), S.BORDER_MUTED, 2, 0).duplicate())
	side.add_child(_portrait)
	_portrait_pic = TextureRect.new()
	_portrait_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_portrait_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait_pic.stretch_mode = TextureRect.STRETCH_SCALE
	_portrait_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.add_child(_portrait_pic)
	_side_nick = UiStyle.label("", S.name_font(), 20, S.GOLD)
	_side_nick.name = "ApelidoConversa"
	_side_nick.position = Vector2(92, 20)
	_side_nick.size = Vector2(w - 76, 28)
	_side_nick.clip_text = true
	_side_nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	side.add_child(_side_nick)
	_side_status = UiStyle.label("", UiStyle.bold, 11, S.INK_SOFT)
	_side_status.name = "EstadoConversa"
	_side_status.position = Vector2(92, 52)
	_side_status.size = Vector2(w - 76, 18)
	_side_status.clip_text = true
	_side_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	side.add_child(_side_status)
	_share = S.button("CompartilharCarta", "Compartilhar carta", "gold")
	_share.position = Vector2(16, 104)
	_share.size = Vector2(w, 40)
	_share.pressed.connect(_open_picker)
	side.add_child(_share)
	var share_note := UiStyle.label("Escolha uma carta sua: ela vai junto com a próxima mensagem.", UiStyle.regular, 11, S.INK_SOFT, true)
	share_note.position = Vector2(16, 150)
	share_note.size = Vector2(w, 32)
	side.add_child(share_note)
	_mute = S.button("SilenciarConversa", "Silenciar conversa")
	_mute.position = Vector2(16, 200)
	_mute.size = Vector2(w, 40)
	_mute.pressed.connect(_on_mute)
	side.add_child(_mute)
	_mute_note = UiStyle.label("", UiStyle.regular, 11, S.INK_SOFT, true)
	_mute_note.name = "NotaSilencio"
	_mute_note.position = Vector2(16, 246)
	_mute_note.size = Vector2(w, 48)
	side.add_child(_mute_note)
	# Aviso de registro: fixo e discreto, sempre à vista com a conversa aberta.
	var reg := PanelContainer.new()
	reg.name = "AvisoRegistro"
	reg.position = Vector2(16, 316)
	reg.size = Vector2(w, 0)
	reg.custom_minimum_size = Vector2(w, 0)
	reg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rbox := UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	rbox.set_content_margin_all(10)
	reg.add_theme_stylebox_override("panel", rbox)
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 4)
	rcol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reg.add_child(rcol)
	rcol.add_child(UiStyle.label("CONVERSA REGISTRADA", UiStyle.bold, 11, S.INK_SOFT))
	var reg_text := UiStyle.label(MODERATION, UiStyle.regular, 11, S.INK_SOFT, true)
	reg_text.name = "TextoRegistro"
	rcol.add_child(reg_text)
	side.add_child(reg)
	var auto := UiStyle.label("Mensagens novas aparecem sozinhas a cada 3 s.", UiStyle.regular, 11, S.INK_SOFT, true)
	auto.position = Vector2(16, 486)
	auto.size = Vector2(w, 32)
	auto.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	side.add_child(auto)
	_back = S.button("VoltarConversa", "Voltar à lista")
	_back.position = Vector2(16, 526)
	_back.size = Vector2(w, 38)
	_back.pressed.connect(func() -> void: back_requested.emit())
	side.add_child(_back)
	_share.focus_neighbor_top = _share.get_path()
	_share.focus_neighbor_bottom = _share.get_path_to(_mute)
	_mute.focus_neighbor_top = _mute.get_path_to(_share)
	_mute.focus_neighbor_bottom = _mute.get_path_to(_back)
	_back.focus_neighbor_top = _back.get_path_to(_mute)
	_back.focus_neighbor_bottom = _back.get_path()
	for b: Button in [_share, _mute, _back]:
		b.focus_neighbor_left = b.get_path()


func _build_main() -> void:
	var panel := S.panel("Conversa", MAIN)
	add_child(panel)
	var head := UiStyle.label("CONVERSA", UiStyle.bold, 16, S.GOLD)
	head.position = Vector2(22, 16)
	panel.add_child(head)
	_head_count = UiStyle.label("", UiStyle.bold, 12, S.INK)
	_head_count.name = "ContagemConversa"
	_head_count.position = Vector2(MAIN.size.x - 322, 18)
	_head_count.size = Vector2(300, 20)
	_head_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_head_count)
	var nbox_c := PanelContainer.new()
	nbox_c.name = "AvisoConversa"
	nbox_c.position = Vector2(16, 44)
	nbox_c.size = Vector2(MAIN.size.x - 32, 34)
	nbox_c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nbox := UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	nbox.content_margin_left = 12
	nbox.content_margin_right = 12
	nbox_c.add_theme_stylebox_override("panel", nbox)
	panel.add_child(nbox_c)
	_notice = UiStyle.label("", UiStyle.bold, 12, S.INK_SOFT)
	_notice.name = "TextoAvisoConversa"
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice.clip_text = true
	_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nbox_c.add_child(_notice)
	var well := Panel.new()
	well.position = HISTORY.position - Vector2(2, 2)
	well.size = HISTORY.size + Vector2(4, 4)
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_theme_stylebox_override("panel", UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 1, 0))
	panel.add_child(well)
	_scroll = ScrollContainer.new()
	_scroll.name = "Historico"
	_scroll.position = HISTORY.position
	_scroll.size = HISTORY.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	CardPicker._style_scrollbar(_scroll.get_v_scroll_bar())
	panel.add_child(_scroll)
	var bar := _scroll.get_v_scroll_bar()
	bar.changed.connect(_on_bar_changed)
	bar.value_changed.connect(_on_bar_moved)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, 8)
	pad.add_theme_constant_override("margin_right", 14)
	_scroll.add_child(pad)
	_list = VBoxContainer.new()
	_list.name = "Mensagens"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	pad.add_child(_list)
	_build_pending()
	_empty = UiStyle.label("", UiStyle.regular, 13, S.INK_SOFT, true)
	_empty.name = "ConversaVazia"
	_empty.position = HISTORY.position + Vector2(40, 120)
	_empty.size = Vector2(HISTORY.size.x - 80, 120)
	_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_empty)
	# Carta anexada e contador, entre o histórico e o campo.
	_attach = PanelContainer.new()
	_attach.name = "CartaAnexada"
	_attach.position = Vector2(16, 480)
	_attach.size = Vector2(470, 32)
	var abox := UiStyle.box(Color("2a2010"), S.GOLD.darkened(0.35), 1, 0).duplicate() as StyleBoxFlat
	abox.content_margin_left = 10
	abox.content_margin_right = 4
	abox.content_margin_top = 2
	abox.content_margin_bottom = 2
	_attach.add_theme_stylebox_override("panel", abox)
	panel.add_child(_attach)
	var arow := HBoxContainer.new()
	arow.add_theme_constant_override("separation", 8)
	_attach.add_child(arow)
	_attach_label = UiStyle.label("", UiStyle.bold, 12, S.GOLD)
	_attach_label.name = "TextoAnexo"
	_attach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_attach_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_attach_label.clip_text = true
	_attach_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	arow.add_child(_attach_label)
	_attach_remove = S.button("TirarCarta", "Tirar", "leather", 11)
	_attach_remove.size_flags_horizontal = Control.SIZE_SHRINK_END
	_attach_remove.custom_minimum_size = Vector2(64, 26)
	_attach_remove.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		_card = ""
		_field.grab_focus()
		paint())
	arow.add_child(_attach_remove)
	_counter = UiStyle.label("", UiStyle.bold, 11, S.INK_SOFT)
	_counter.name = "Contador"
	_counter.position = Vector2(MAIN.size.x - 176, 486)
	_counter.size = Vector2(160, 20)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_counter)
	_field = LineEdit.new()
	_field.name = "CampoMensagem"
	_field.max_length = ChatService.MAX_LENGTH
	_field.placeholder_text = "Escreva uma mensagem"
	_field.context_menu_enabled = false
	_field.virtual_keyboard_enabled = true
	_field.position = Vector2(16, 520)
	_field.size = Vector2(MAIN.size.x - 32 - 140, 48)
	_field.add_theme_font_override("font", S.text_font())
	_field.add_theme_font_size_override("font_size", 16)
	CardPicker._style_field(_field)
	_field.text_changed.connect(func(_t: String) -> void: _paint_counter())
	_field.text_submitted.connect(func(_t: String) -> void: _on_send())
	_field.gui_input.connect(_on_field_input)
	panel.add_child(_field)
	_send = S.button("EnviarMensagem", "Enviar", "gold")
	_send.position = Vector2(MAIN.size.x - 16 - 130, 520)
	_send.size = Vector2(130, 48)
	_send.pressed.connect(_on_send)
	panel.add_child(_send)
	_field.focus_neighbor_bottom = _field.get_path_to(_send)
	_field.focus_next = _field.get_path_to(_send)
	_send.focus_neighbor_left = _send.get_path_to(_field)
	_send.focus_neighbor_top = _send.get_path_to(_field)
	_send.focus_neighbor_right = _send.get_path()
	_send.focus_neighbor_bottom = _send.get_path()
	_send.focus_previous = _send.get_path_to(_field)
	_attach_remove.focus_neighbor_bottom = _attach_remove.get_path_to(_field)
	_attach_remove.focus_neighbor_left = _attach_remove.get_path_to(_share)
	_attach_remove.focus_neighbor_right = _attach_remove.get_path()
	for b: Button in [_share, _mute, _back]:
		b.focus_neighbor_right = b.get_path_to(_field)


func _build_pending() -> void:
	_pending_row = HBoxContainer.new()
	_pending_row.name = "Pendente"
	_pending_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pending_row.add_child(spacer)
	var bubble := _bubble_shell(true)
	bubble.custom_minimum_size = Vector2(BUBBLE_MAX - 60, 0)
	bubble.modulate = Color(1, 1, 1, 0.92)
	_pending_row.add_child(bubble)
	var col := bubble.get_child(0) as VBoxContainer
	_pending_status = UiStyle.label("", UiStyle.bold, 11, S.INK_SOFT)
	_pending_status.name = "EstadoEnvio"
	col.add_child(_pending_status)
	_pending_text = UiStyle.label("", S.text_font(), BODY_SIZE, S.INK_SOFT, true)
	_pending_text.name = "TextoPendente"
	col.add_child(_pending_text)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	_pending_retry = S.button("TentarEnvio", "Tentar de novo", "gold", 11)
	_pending_retry.custom_minimum_size = Vector2(0, 32)
	_pending_retry.pressed.connect(_on_retry)
	row.add_child(_pending_retry)
	_pending_discard = S.button("DescartarEnvio", "Descartar", "leather", 11)
	_pending_discard.custom_minimum_size = Vector2(0, 32)
	_pending_discard.pressed.connect(_on_discard)
	row.add_child(_pending_discard)
	_pending_row.visible = false
	_list.add_child(_pending_row)


func _build_zoom() -> void:
	_zoom = Control.new()
	_zoom.name = "CartaAmpliada"
	_zoom.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_zoom.mouse_filter = Control.MOUSE_FILTER_STOP
	_zoom.visible = false
	_zoom.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).pressed:
			_close_zoom())
	add_child(_zoom)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.82)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom.add_child(dim)
	var w := 380.0
	var box := S.panel("MolduraAmpliada", Rect2(BODY.get_center().x - w * 0.5, BODY.position.y, w, BODY.size.y))
	_zoom.add_child(box)
	_zoom_card = TextureRect.new()
	_zoom_card.name = "Imagem"
	_zoom_card.position = Vector2((w - ZOOM_CARD.x) * 0.5, 18)
	_zoom_card.size = ZOOM_CARD
	_zoom_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_zoom_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_zoom_card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_zoom_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom_mat = ShaderMaterial.new()
	_zoom_mat.shader = CARD_FX
	_zoom_mat.set_shader_parameter("pixel_grid", 112.0)
	_zoom_card.material = _zoom_mat
	box.add_child(_zoom_card)
	_zoom_name = UiStyle.label("", UiStyle.bold, 16, S.INK)
	_zoom_name.name = "NomeAmpliada"
	_zoom_name.position = Vector2(12, 446)
	_zoom_name.size = Vector2(w - 24, 22)
	_zoom_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_zoom_name)
	_zoom_info = UiStyle.label("", UiStyle.regular, 12, S.INK_SOFT)
	_zoom_info.name = "InfoAmpliada"
	_zoom_info.position = Vector2(12, 472)
	_zoom_info.size = Vector2(w - 24, 40)
	_zoom_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_zoom_info)
	_zoom_close = S.button("FecharCarta", "Fechar", "gold")
	_zoom_close.position = Vector2(16, 526)
	_zoom_close.size = Vector2(w - 32, 40)
	_zoom_close.pressed.connect(_close_zoom)
	box.add_child(_zoom_close)
	for side: String in ["focus_neighbor_top", "focus_neighbor_bottom", "focus_neighbor_left", "focus_neighbor_right",
			"focus_next", "focus_previous"]:
		_zoom_close.set(side, NodePath("."))


func _build_report() -> void:
	_report = Control.new()
	_report.name = "Denuncia"
	_report.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_report.mouse_filter = Control.MOUSE_FILTER_STOP
	_report.visible = false
	add_child(_report)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_report.add_child(dim)
	var col := S.card(_report, "CartaoDenuncia", BODY)
	col.add_child(UiStyle.label("Denunciar esta mensagem?", UiStyle.bold, 18, S.GOLD))
	var plate := PanelContainer.new()
	var pbox := UiStyle.box(S.LEATHER_DARK, S.BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	pbox.set_content_margin_all(10)
	plate.add_theme_stylebox_override("panel", pbox)
	_report_quote = UiStyle.label("", S.text_font(), BODY_SIZE, S.INK, true)
	_report_quote.name = "MensagemDenunciada"
	_report_quote.max_lines_visible = 4
	_report_quote.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	plate.add_child(_report_quote)
	col.add_child(plate)
	_report_body = UiStyle.label("", UiStyle.regular, 12, S.INK, true)
	_report_body.name = "TextoDenuncia"
	col.add_child(_report_body)
	_report_reason = LineEdit.new()
	_report_reason.name = "MotivoDenuncia"
	_report_reason.placeholder_text = "Motivo (opcional)"
	_report_reason.max_length = 200
	_report_reason.context_menu_enabled = false
	_report_reason.custom_minimum_size = Vector2(0, 40)
	_report_reason.add_theme_font_override("font", S.text_font())
	_report_reason.add_theme_font_size_override("font_size", BODY_SIZE)
	CardPicker._style_field(_report_reason)
	_report_reason.text_submitted.connect(func(_t: String) -> void: _report_cancel.grab_focus())
	_report_reason.gui_input.connect(_on_reason_input)
	col.add_child(_report_reason)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_report_ok = S.button("ConfirmarDenuncia", "Denunciar", "danger", 13)
	_report_ok.pressed.connect(_on_report_confirm)
	row.add_child(_report_ok)
	_report_cancel = S.button("CancelarDenuncia", "Cancelar", "leather", 13)
	_report_cancel.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		_close_report())
	row.add_child(_report_cancel)
	_report_reason.focus_neighbor_top = _report_reason.get_path()
	_report_reason.focus_neighbor_bottom = _report_reason.get_path_to(_report_cancel)
	_report_reason.focus_next = _report_reason.get_path_to(_report_ok)
	for b: Button in [_report_ok, _report_cancel]:
		b.focus_neighbor_top = b.get_path_to(_report_reason)
		b.focus_neighbor_bottom = b.get_path()
	_report_ok.focus_neighbor_left = _report_ok.get_path()
	_report_ok.focus_neighbor_right = _report_ok.get_path_to(_report_cancel)
	_report_ok.focus_next = _report_ok.get_path_to(_report_cancel)
	_report_ok.focus_previous = _report_ok.get_path_to(_report_reason)
	_report_cancel.focus_neighbor_left = _report_cancel.get_path_to(_report_ok)
	_report_cancel.focus_neighbor_right = _report_cancel.get_path()
	_report_cancel.focus_next = _report_cancel.get_path_to(_report_reason)
	_report_cancel.focus_previous = _report_cancel.get_path_to(_report_ok)


# ---------------------------------------------------------------- linhas

func _bubble_shell(mine: bool) -> PanelContainer:
	var bubble := PanelContainer.new()
	bubble.name = "Balao"
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.size_flags_horizontal = Control.SIZE_SHRINK_END if mine else Control.SIZE_SHRINK_BEGIN
	var box := UiStyle.box(MINE_BG if mine else THEIRS_BG, MINE_BORDER if mine else THEIRS_BORDER, 2, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(BUBBLE_PAD)
	box.content_margin_top = 8
	box.content_margin_bottom = 10
	# A ponta do balão: borda mais grossa do lado de quem falou.
	if mine:
		box.border_width_right = 5
	else:
		box.border_width_left = 5
	bubble.add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bubble.add_child(col)
	return bubble


## Uma mensagem: balão à direita (minha) ou à esquerda (dele), com quem falou e o horário local. Botões da linha
## (carta, denunciar) ficam em meta "buttons", na ordem da esquerda para a direita.
func _make_row(m: Dictionary) -> Control:
	var mine := bool(m.get("mine", false))
	var id := int(m.get("id", 0))
	var body := str(m.get("body", ""))
	var card_id := str(m.get("card_id", ""))
	var row := HBoxContainer.new()
	row.name = "Mensagem_%d" % id
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 8)
	row.set_meta("id", id)
	var bubble := _bubble_shell(mine)
	var col := bubble.get_child(0) as VBoxContainer
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(head)
	var who := UiStyle.label("Você" if mine else _nick, S.name_font(), 13, S.GOLD if mine else THEIRS_NAME)
	who.name = "Quem"
	head.add_child(who)
	var when := UiStyle.label(time_text(int(m.get("sent_at", 0))), UiStyle.regular, 11, S.INK_FAINT.lightened(0.25))
	when.name = "Hora"
	when.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	when.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	when.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	head.add_child(when)
	var width := BUBBLE_MIN
	if body != "":
		var text := UiStyle.label(body, S.text_font(), BODY_SIZE, S.INK, true)
		text.name = "Texto"
		col.add_child(text)
		width = maxf(width, S.text_font().get_string_size(body, HORIZONTAL_ALIGNMENT_LEFT, -1, BODY_SIZE).x + BUBBLE_PAD * 2 + 10)
	var buttons: Array = []
	if card_id != "":
		var thumb := _card_button(card_id)
		col.add_child(thumb)
		buttons.append(thumb)
		width = maxf(width, 300.0)
	bubble.custom_minimum_size = Vector2(minf(width, BUBBLE_MAX), 0)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if mine:
		row.add_child(spacer)
		row.add_child(bubble)
	else:
		row.add_child(bubble)
		var report := Button.new()
		report.name = "Denunciar"
		report.text = "Denunciar"
		report.tooltip_text = "Denunciar esta mensagem para a moderação"
		report.focus_mode = Control.FOCUS_ALL
		report.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		report.size_flags_vertical = Control.SIZE_SHRINK_END
		report.custom_minimum_size = Vector2(0, 28)
		report.add_theme_font_override("font", UiStyle.bold)
		report.add_theme_font_size_override("font_size", 10)
		var flat := UiStyle.box(Color(0, 0, 0, 0), S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
		flat.content_margin_left = 8
		flat.content_margin_right = 8
		report.add_theme_stylebox_override("normal", flat)
		report.add_theme_stylebox_override("hover", UiStyle.box(Color("3a1d16"), Color("9a4a3a"), 1, 0))
		report.add_theme_stylebox_override("pressed", UiStyle.box(Color("2a130e"), S.DANGER, 1, 0))
		report.add_theme_stylebox_override("focus", S.ring())
		report.add_theme_color_override("font_color", S.INK_FAINT.lightened(0.3))
		report.add_theme_color_override("font_focus_color", S.DANGER_SOFT)
		report.add_theme_color_override("font_hover_color", S.DANGER_SOFT)
		report.pressed.connect(_ask_report.bind(id, body, card_id))
		row.add_child(report)
		buttons.append(report)
		row.add_child(spacer)
	row.set_meta("buttons", buttons)
	return row


## Miniatura da carta na mensagem, desenhada com os assets locais; clique abre a carta ampliada.
func _card_button(card_id: String) -> Button:
	var cd := TcgCollection.card_by_id(card_id)
	var b := Button.new()
	b.name = "Carta"
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = Vector2(0, THUMB.y + 10)
	b.tooltip_text = "Ver a carta ampliada"
	b.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0.25), S.BORDER_MUTED, 1, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color(0, 0, 0, 0.35), S.GOLD, 1, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color(0, 0, 0, 0.45), S.GOLD, 1, 0))
	b.add_theme_stylebox_override("focus", S.ring())
	b.set_meta("card_id", card_id)
	var pic := TextureRect.new()
	pic.position = Vector2(5, 5)
	pic.size = THUMB
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := TcgArt.load_card_texture(str(cd.get("image", ""))) if not cd.is_empty() else null
	pic.texture = tex if tex != null else TcgArt.card_back()
	b.add_child(pic)
	var tier := str(cd.get("tier", "common"))
	var name := UiStyle.label(str(cd.get("name", "Carta desconhecida")), UiStyle.bold, 13,
		S.GOLD if tier in ["holo", "ultra", "secret"] else S.INK)
	name.position = Vector2(THUMB.x + 16, 12)
	name.size = Vector2(220, 20)
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_child(name)
	var info := UiStyle.label(_card_info(cd) if not cd.is_empty() else "Esta versão do jogo não tem essa carta.",
		UiStyle.regular, 11, S.INK_SOFT, true)
	info.position = Vector2(THUMB.x + 16, 34)
	info.size = Vector2(220, 30)
	b.add_child(info)
	var go := UiStyle.label("Ver carta", UiStyle.bold, 11, S.GOLD.darkened(0.15))
	go.position = Vector2(THUMB.x + 16, THUMB.y - 12)
	b.add_child(go)
	b.pressed.connect(_open_zoom.bind(card_id, b))
	return b


static func _card_info(cd: Dictionary) -> String:
	var tier := str(cd.get("tier", "common"))
	return "%s · %s/%d · %s" % [str(cd.get("set_name", "")), str(cd.get("number", "?")), int(cd.get("set_total", 0)),
		str(TcgCollection.tier_info(tier).get("label", tier))]


## Horário local: "14:32" hoje, "ontem 14:32" ou "13/12 14:32".
static func time_text(unix: int, now: int = -1) -> String:
	if unix <= 0:
		return ""
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := Time.get_datetime_dict_from_unix_time(unix + bias)
	var today := Time.get_datetime_dict_from_unix_time((int(Time.get_unix_time_from_system()) if now < 0 else now) + bias)
	var clock := "%02d:%02d" % [int(at.hour), int(at.minute)]
	var day := int((unix + bias) / 86400)
	var now_day := int(((int(Time.get_unix_time_from_system()) if now < 0 else now) + bias) / 86400)
	if day == now_day:
		return clock
	if day == now_day - 1:
		return "ontem " + clock
	if int(at.year) != int(today.year):
		return "%02d/%02d/%d %s" % [int(at.day), int(at.month), int(at.year), clock]
	return "%02d/%02d %s" % [int(at.day), int(at.month), clock]


func _clear_rows() -> void:
	for id: int in _row_ids:
		var row := _rows[id] as Control
		_list.remove_child(row)
		row.queue_free()
	_rows.clear()
	_row_ids.clear()


# ---------------------------------------------------------------- pintura

func paint() -> void:
	if not _built or _svc == null or _nick == "":
		return
	var msgs: Array = _svc.get("messages")
	var loaded := bool(_svc.get("loaded"))
	var pending: Dictionary = _svc.get("pending")
	var muted := bool(_svc.get("muted"))
	# O serviço só acrescenta; se a lista recomeçou (outra conversa, outra conta), refaz.
	if msgs.size() < _row_ids.size() or (not _row_ids.is_empty() and int((msgs[0] as Dictionary).get("id", 0)) != _row_ids[0]):
		_clear_rows()
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	for i in range(_row_ids.size(), msgs.size()):
		var m := msgs[i] as Dictionary
		var row := _make_row(m)
		_rows[int(m.id)] = row
		_row_ids.append(int(m.id))
		_list.add_child(row)
	_list.move_child(_pending_row, -1)
	var mine_pending := not pending.is_empty() and str(pending.get("nickname", "")) == _nick
	_pending_row.visible = mine_pending
	if mine_pending:
		var failed := bool(pending.get("failed", false))
		var parts: Array[String] = []
		if str(pending.get("body", "")) != "":
			parts.append(str(pending.body))
		if str(pending.get("card", "")) != "":
			parts.append("Carta: " + str(TcgCollection.card_by_id(str(pending.card)).get("name", pending.card)))
		_pending_text.text = "\n".join(parts)
		_pending_status.text = "Não enviada. Confira a conexão." if failed else "Enviando..."
		_pending_status.add_theme_color_override("font_color", S.DANGER if failed else S.INK_SOFT)
		(_pending_row.get_child(1).get_theme_stylebox("panel") as StyleBoxFlat).border_color = S.DANGER if failed else MINE_BORDER
		_pending_retry.get_parent().visible = failed
	_empty.visible = not loaded or (msgs.is_empty() and not mine_pending)
	_empty.text = "Carregando a conversa..." if not loaded \
		else "Nenhuma mensagem ainda.\nMande um oi para %s ou compartilhe uma carta." % _nick
	_head_count.text = "" if not loaded else ("1 mensagem" if msgs.size() == 1 else "%d mensagens" % msgs.size())
	# Painel da esquerda: silenciar.
	_mute.text = "Reativar avisos" if muted else "Silenciar conversa"
	_mute.disabled = _muting
	_mute_note.text = ("Silenciada: as mensagens de %s chegam, mas sem aviso nem contador." % _nick) if muted \
		else "Sem aviso nem contador, mas as mensagens continuam chegando."
	_mute_note.add_theme_color_override("font_color", S.PLAYING if muted else S.INK_SOFT)
	# Campo: só para leitura com envio pendente (o texto só some quando o servidor grava).
	var busy := not pending.is_empty()
	_field.editable = not busy
	_send.disabled = busy or not loaded
	_share.disabled = busy
	_attach.visible = _card != ""
	if _card != "":
		var cd := TcgCollection.card_by_id(_card)
		_attach_label.text = "Carta anexada: %s (%s)" % [str(cd.get("name", _card)), _card_info(cd)]
	_attach_remove.disabled = busy
	_paint_counter()
	if not _notice_set:
		_notice.text = "Mensagens de %s ficam à esquerda; as suas, à direita." % _nick if not msgs.is_empty() \
			else "As mensagens aparecem aqui assim que chegam."
		_notice.add_theme_color_override("font_color", S.INK_SOFT)
	_link_focus()
	# O foco estava num botão que sumiu (pendente resolvido): volta para o campo.
	if focus != null and not is_instance_valid(focus):
		focus = null
	if focus != null and is_ancestor_of(focus) and not focus.is_visible_in_tree() and is_visible_in_tree():
		_field.grab_focus()


func _paint_counter() -> void:
	var n := _field.text.length()
	_counter.text = "%d / %d" % [n, ChatService.MAX_LENGTH]
	_counter.add_theme_color_override("font_color", S.DANGER_SOFT if n >= ChatService.MAX_LENGTH
		else (S.PLAYING if n >= ChatService.MAX_LENGTH - 30 else S.INK_SOFT))


func _set_notice(text: String, error: bool, ok := false) -> void:
	_notice_set = text != ""
	_notice.text = text
	_notice.add_theme_color_override("font_color", S.DANGER if error else (S.ONLINE if ok else S.INK_SOFT))


## Botões do histórico na ordem da tela.
func _history_buttons() -> Array[Control]:
	var out: Array[Control] = []
	for id: int in _row_ids:
		for b: Variant in (_rows[id] as Control).get_meta("buttons", []):
			out.append(b as Control)
	if _pending_row.visible and _pending_retry.is_visible_in_tree():
		out.append(_pending_retry)
		out.append(_pending_discard)
	return out


## Cima/baixo percorrem os botões do histórico (cartas e "Denunciar"); de baixo do último, o campo; do campo para
## cima, o último botão. Esquerda vai para o painel da esquerda.
func _link_focus() -> void:
	var list := _history_buttons()
	for i in list.size():
		var b := list[i]
		b.focus_neighbor_top = b.get_path_to(list[i - 1] if i > 0 else b)
		b.focus_neighbor_bottom = b.get_path_to(list[i + 1] if i + 1 < list.size() else _field)
		b.focus_neighbor_left = b.get_path_to(list[i - 1] if i > 0 and b == _pending_discard else _share)
		b.focus_neighbor_right = b.get_path_to(_pending_discard if b == _pending_retry else b)
		b.focus_next = b.focus_neighbor_bottom
		b.focus_previous = b.focus_neighbor_top
	var last: Control = list[-1] if not list.is_empty() else null
	var above: Control = _attach_remove if _attach.visible else last
	_field.focus_neighbor_top = _field.get_path_to(above if above != null else _share)
	_field.focus_previous = _field.focus_neighbor_top
	_attach_remove.focus_neighbor_top = _attach_remove.get_path_to(last if last != null else _attach_remove)


# ---------------------------------------------------------------- rolagem

## O conteúdo cresceu: se estava no fim, desce junto.
func _on_bar_changed() -> void:
	if _follow:
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


## O jogador rolou: só segue o fim se parou perto dele.
func _on_bar_moved(value: float) -> void:
	var bar := _scroll.get_v_scroll_bar()
	_follow = value >= bar.max_value - bar.page - FOLLOW_SLACK


func is_following() -> bool:
	return _follow


func scroll() -> ScrollContainer:
	return _scroll


func _on_focus_changed(c: Control) -> void:
	if c == null or not is_visible_in_tree() or not _list.is_ancestor_of(c):
		return
	var top := c.global_position.y - _list.global_position.y
	var bottom := top + c.size.y
	var pad := 10.0
	if top - pad < _scroll.scroll_vertical:
		_scroll.scroll_vertical = int(top - pad)
	elif bottom + pad > _scroll.scroll_vertical + _scroll.size.y:
		_scroll.scroll_vertical = int(ceilf(bottom + pad - _scroll.size.y))


# ---------------------------------------------------------------- ações

func _on_updated() -> void:
	if not _built or _nick == "" or _svc == null or str(_svc.get("peer")) != _nick:
		return
	if _muting:
		_muting = false
		var muted := bool(_svc.get("muted"))
		_set_notice(("Conversa silenciada: %s não gera aviso nem contador." % _nick) if muted
			else ("Avisos de %s reativados." % _nick), false, true)
	paint()


func _on_failed(message: String) -> void:
	if not _built or _nick == "":
		return
	_muting = false
	if _report.visible:
		_close_report()
	_set_notice(message, true)
	paint()
	# Falha de envio com o foco no campo: o foco vai para "Tentar de novo".
	var focus := get_viewport().gui_get_focus_owner()
	if _pending_retry.is_visible_in_tree() and (focus == _field or focus == _send or focus == null):
		_pending_retry.grab_focus()


func _on_sent() -> void:
	if not _built or _nick == "":
		return
	var focus := get_viewport().gui_get_focus_owner()
	_field.text = ""
	_card = ""
	_field.editable = true
	_follow = true
	_set_notice("", false)
	paint()
	if focus == null or focus == _field or focus == _send or not focus.is_visible_in_tree():
		_field.grab_focus()


func _on_reported() -> void:
	if not _built or _nick == "":
		return
	var id := _report_id
	_close_report()
	_set_notice("Denúncia enviada. Obrigado: a moderação vai ler a mensagem.", false, true)
	var row := _rows.get(id) as Control
	if row != null and is_visible_in_tree():
		var btns: Array = row.get_meta("buttons", [])
		if not btns.is_empty():
			(btns[-1] as Control).grab_focus()


func _on_send() -> void:
	if _svc == null or _nick == "" or not (_svc.get("pending") as Dictionary).is_empty():
		return
	var text := _field.text
	if text.strip_edges().is_empty() and _card == "":
		_set_notice("Escreva uma mensagem ou escolha uma carta para mandar.", true)
		_field.grab_focus()
		return
	if not bool(_svc.call("is_online")):
		_set_notice("Sem conta conectada: não dá para enviar.", true)
		return
	Sfx.ui(Sfx.CONFIRM)
	if bool(_svc.call("send", text, _card)):
		_set_notice("", false)
		_follow = true
		paint()
		_scroll.scroll_vertical = int(_scroll.get_v_scroll_bar().max_value)


func _on_retry() -> void:
	if _svc == null:
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_svc.call("retry")
	_field.grab_focus()


## Descarta o envio que falhou: o texto continua no campo para editar ou mandar de novo.
func _on_discard() -> void:
	if _svc == null:
		return
	Sfx.ui(Sfx.BACK)
	_svc.call("discard")
	_set_notice("Envio descartado. O texto continua no campo.", false)
	_field.editable = true
	_field.grab_focus()


func _on_mute() -> void:
	if _svc == null or _muting:
		return
	if not bool(_svc.call("is_online")):
		_set_notice("Sem conta conectada.", true)
		return
	Sfx.ui(Sfx.SELECT)
	_muting = true
	_svc.call("set_muted", not bool(_svc.get("muted")))
	paint()


## O LineEdit usaria Esc para parar de editar e cima para nada: Esc volta à lista e cima sobe para o histórico, para
## teclado e controle nunca ficarem presos no campo.
func _on_field_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_up"):
		var target := _field.get_node_or_null(_field.focus_neighbor_top) as Control
		if target != null and target != _field:
			target.grab_focus()
	elif event.is_action_pressed("ui_cancel"):
		back_requested.emit()
	else:
		return
	_field.accept_event()


func _open_picker() -> void:
	if _svc == null or not (_svc.get("pending") as Dictionary).is_empty():
		return
	Sfx.ui(Sfx.SELECT)
	var save := get_node_or_null("/root/SaveGame")
	var data: Variant = save.call("data") if save != null and save.has_method("data") else {}
	_picker.open(data if data is Dictionary else {})
	changed.emit()


func _close_picker() -> void:
	_picker.visible = false
	changed.emit()
	_grab.call_deferred(_share)


func _on_picked(card_id: String) -> void:
	_card = card_id
	_picker.visible = false
	changed.emit()
	paint()
	_grab.call_deferred(_field)


func _open_zoom(card_id: String, from: Control) -> void:
	var cd := TcgCollection.card_by_id(card_id)
	Sfx.ui(Sfx.SELECT)
	_zoom_from = from
	var tex := TcgArt.load_card_texture(str(cd.get("image", ""))) if not cd.is_empty() else null
	_zoom_card.texture = tex if tex != null else TcgArt.card_back()
	var tier := str(cd.get("tier", "common"))
	_zoom_mat.set_shader_parameter("tier", TcgCollection.tier_index(tier))
	_zoom_name.text = str(cd.get("name", "Carta desconhecida"))
	_zoom_name.add_theme_color_override("font_color", S.GOLD if tier in ["holo", "ultra", "secret"] else S.INK)
	_zoom_info.text = _card_info(cd) if not cd.is_empty() else "Esta versão do jogo não tem essa carta (%s)." % card_id
	_zoom.visible = true
	changed.emit()
	_grab.call_deferred(_zoom_close)


func _close_zoom() -> void:
	if not _zoom.visible:
		return
	Sfx.ui(Sfx.BACK)
	_zoom.visible = false
	changed.emit()
	if _zoom_from != null and is_instance_valid(_zoom_from) and _zoom_from.is_visible_in_tree():
		_grab.call_deferred(_zoom_from)
	else:
		focus_default()


func _ask_report(id: int, body: String, card_id: String) -> void:
	if _svc == null:
		return
	Sfx.ui(Sfx.SELECT)
	_report_id = id
	_report_sending = false
	var what := body if body != "" else "(carta: %s)" % str(TcgCollection.card_by_id(card_id).get("name", card_id))
	_report_quote.text = "%s: %s" % [_nick, what]
	_report_body.text = "A mensagem vai para a moderação junto com as anteriores desta conversa. %s não fica sabendo. Para não falar mais com essa pessoa, use Bloquear no perfil dela." % _nick
	_report_reason.text = ""
	_report_reason.editable = true
	_report_ok.disabled = false
	_report_cancel.disabled = false
	_report.visible = true
	changed.emit()
	_grab.call_deferred(_report_cancel)


func _on_report_confirm() -> void:
	if _report_sending or _svc == null:
		return
	if not bool(_svc.call("is_online")):
		_close_report()
		_set_notice("Sem conta conectada: não dá para denunciar.", true)
		return
	Sfx.ui(Sfx.CONFIRM)
	_report_sending = true
	_report_ok.disabled = true
	_report_cancel.disabled = true
	_report_reason.editable = false
	_report_body.text = "Enviando a denúncia..."
	_svc.call("report", _report_id, _report_reason.text.strip_edges())


func _close_report() -> void:
	var was := _report.visible
	_report.visible = false
	_report_sending = false
	if was:
		changed.emit()
		var row := _rows.get(_report_id) as Control
		var btns: Array = row.get_meta("buttons", []) if row != null else []
		if not btns.is_empty() and is_visible_in_tree():
			_grab.call_deferred(btns[-1] as Control)
		else:
			focus_default()


func _on_reason_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_down"):
		_report_cancel.grab_focus()
	elif event.is_action_pressed("ui_cancel"):
		if not _report_sending:
			Sfx.ui(Sfx.BACK)
			_close_report()
	else:
		return
	_report_reason.accept_event()


func _close_modals() -> void:
	if not _built:
		return
	_picker.visible = false
	_zoom.visible = false
	_report.visible = false
	_report_sending = false
