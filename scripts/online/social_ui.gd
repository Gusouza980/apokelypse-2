extends Control

## Tela Social, com abas: Perfil (plano 2026-12-13-online-profile: apelido, avatar, números do álbum e a vitrine de até
## 6 cartas) e Amigos (plano 2026-12-13-online-friends, em friends_page.gd). As abas Chat e Trocas (planos 08 e 09)
## entram em TABS quando existirem. Q/E e LB/RB trocam de aba (Q/E não valem com um campo de texto em foco: o campo
## digita a letra). O perfil vem do profile_service.gd que a tela inicial entrega em `set_service`; os amigos, do
## autoload OnlineSocial, em `set_friends_service`. A conversa (plano 2026-12-13-online-chat) mora na aba Amigos; o
## autoload OnlineChat chega em `set_chat_service`, e o selo da aba soma pedidos e mensagens não lidas.
## Trocas (plano 2026-12-13-online-trades, em trades_page.gd): o autoload OnlineTrades chega em `set_trade_service`; o
## selo da aba conta as propostas recebidas, e uma troca concluída com a tela aberta toca a animação (trade_fx.gd).
## Lista de desejos (plano 2026-12-13-online-wishlist): a aba Trocas mostra as sugestões e o perfil do amigo, o que ele
## procura.

signal closed
## "Abrir o Álbum TCG" (a vitrine é montada lá).
signal album_requested

const S := preload("res://scripts/online/social_style.gd")
const ProfileService := preload("res://scripts/online/profile_service.gd")
const ProfileCard := preload("res://scripts/online/profile_card.gd")
const FriendsPage := preload("res://scripts/online/friends_page.gd")
const TradesPage := preload("res://scripts/online/trades_page.gd")
const TradeFx := preload("res://scripts/online/trade_fx.gd")

const STAGE_SIZE := Vector2(1056.0, 720.0)
const BODY := Rect2(24, 84, 1008, 584)
## Abas da tela Social (a conversa mora na aba Amigos).
const TABS: Array[Array] = [["profile", "Perfil"], ["friends", "Amigos"], ["trades", "Trocas"]]

var _service: Node
var _friends_service: Node
var _chat_service: Node
var _trade_service: Node
var _books: Dictionary = {}
var _type_colors: Dictionary = {}
var _built := false
var _tab := "profile"
## Estado da aba Perfil: offline, loading, error, form, confirm, claiming ou profile.
var _state := ""
var _error := ""
var _confirming := false
var _claiming := false

var _stage: Control
var _tab_bar: HBoxContainer
var _tab_buttons: Dictionary = {}
var _tab_pill: PanelContainer
var _trade_pill: PanelContainer
var _trades: TradesPage
var _fx: TradeFx
var _pages: Dictionary = {}
var _hint: Label
var _friends: FriendsPage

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
var _card: ProfileCard
var _reload: Button
var _open_album: Button


func _ready() -> void:
	_ensure_built()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_sync_watching()
	elif what == NOTIFICATION_EXIT_TREE:
		if _friends_service != null and _friends_service.is_inside_tree():
			_friends_service.call("set_watching", false)
		if _trade_service != null and is_instance_valid(_trade_service) and _trade_service.is_inside_tree():
			_trade_service.call("set_watching", false)


## O serviço de perfil compartilhado com o álbum (title_screen.gd cria um só).
func set_service(service: Node) -> void:
	if _service == service:
		return
	_service = service
	if _service != null:
		_service.connect("updated", _on_updated)
		_service.connect("failed", _on_failed)
	if _friends != null:
		_friends.set_profile_service(_service)


## O serviço de amigos (autoload OnlineSocial, ou um falso nos checks).
func set_friends_service(service: Node) -> void:
	if _friends_service == service:
		return
	if _friends_service != null:
		_friends_service.call("set_watching", false)
		_friends_service.disconnect("updated", _paint_tabs)
	_friends_service = service
	_ensure_built()
	_friends.set_service(service)
	if service != null:
		service.connect("updated", _paint_tabs)
	_paint_tabs()
	_sync_watching()


## O serviço do chat (autoload OnlineChat, ou um falso nos checks).
func set_chat_service(service: Node) -> void:
	if _chat_service == service:
		return
	if _chat_service != null:
		_chat_service.disconnect("updated", _paint_tabs)
	_chat_service = service
	_ensure_built()
	_friends.set_chat_service(service)
	if service != null:
		service.connect("updated", _paint_tabs)
	_paint_tabs()


## O serviço de trocas (autoload OnlineTrades, ou um falso nos checks).
func set_trade_service(service: Node) -> void:
	if _trade_service == service:
		return
	if _trade_service != null:
		if _trade_service.is_inside_tree():
			_trade_service.call("set_watching", false)
		_trade_service.disconnect("updated", _paint_tabs)
		_trade_service.disconnect("completed", _on_trade_completed)
	_trade_service = service
	_ensure_built()
	_trades.set_service(service)
	_friends.set_trade_service(service)
	if service != null:
		service.connect("updated", _paint_tabs)
		service.connect("completed", _on_trade_completed)
	_paint_tabs()
	_sync_watching()


func trades_page() -> TradesPage:
	return _trades


func trade_fx() -> TradeFx:
	return _fx


## Folhas dos Pokémon (data/sprites_meta.json), já lidas pela tela inicial.
func set_books(books: Dictionary) -> void:
	_books = books
	if _built:
		_card.set_books(books)
		_friends.set_assets(books, _type_colors)


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([S.BG_TOP, S.BG_TOP, S.BG_BOT, S.BG_BOT]))
	var center := Vector2(w * 0.38, h * 0.42)
	for ring in 5:
		draw_circle(center, 140.0 + float(ring) * 90.0, Color(S.GOLD, 0.028 - float(ring) * 0.0045))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if _tab == "profile" and _state == "profile":
		_card.advance(delta)
	elif _tab == "friends":
		_friends.advance(delta)
	elif _tab == "trades":
		_trades.advance(delta)


## Q/E e LB/RB trocam de aba. Foco perdido (clique fora, por exemplo): qualquer tecla de navegação devolve o foco.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _fx.visible:
		return
	var prev := event.is_action_pressed("ui_tab_prev") if InputMap.has_action("ui_tab_prev") else false
	var next := event.is_action_pressed("ui_tab_next") if InputMap.has_action("ui_tab_next") else false
	if prev or next:
		# Com um campo de texto em foco, Q e E são letras (o LineEdit já as consome; aqui só por garantia).
		var typing := event is InputEventKey and get_viewport().gui_get_focus_owner() is LineEdit
		if not typing:
			step_tab(-1 if prev else 1)
			get_viewport().set_input_as_handled()
		return
	if get_viewport().gui_get_focus_owner() != null:
		return
	for action: String in ["ui_up", "ui_down", "ui_left", "ui_right", "ui_accept", "ui_focus_next", "ui_focus_prev"]:
		if event.is_action_pressed(action):
			focus_default()
			get_viewport().set_input_as_handled()
			return


# ---------------------------------------------------------------- API pública

## Mostra o estado atual dos serviços (quem abre já pediu `refresh` do perfil; a aba Amigos pede a lista ao aparecer).
func open() -> void:
	_ensure_built()
	_confirming = false
	_claiming = false
	_state = ""
	_paint()
	_friends.open()
	_trades.open()
	_paint_tabs()
	_sync_watching()


## Esc / B: da confirmação volta ao formulário; na aba Amigos, fecha a confirmação ou o perfil aberto; senão, fecha a
## tela.
func back() -> void:
	if _fx.visible:
		_fx.skip()
		return
	if _tab == "friends" and _friends.back():
		_hint.text = _hint_text()
		return
	if _tab == "trades" and _trades.back():
		_hint.text = _hint_text()
		return
	if _tab == "profile" and _state == "confirm":
		_confirming = false
		Sfx.ui(Sfx.BACK)
		_paint()
		return
	Sfx.ui(Sfx.BACK)
	closed.emit()


func focus_default() -> void:
	if not is_inside_tree():
		return
	if _tab == "friends":
		_friends.focus_default()
		return
	if _tab == "trades":
		_trades.focus_default()
		return
	var target := _default_focus()
	if target != null:
		target.grab_focus.call_deferred()


## Estado da aba Perfil.
func state() -> String:
	return _state


func current_tab() -> String:
	return _tab


func friends_page() -> FriendsPage:
	return _friends


func select_tab(id: String) -> void:
	_ensure_built()
	if not _pages.has(id) or (_tab == "friends" and _friends.is_modal()) or (_tab == "trades" and _trades.is_modal()):
		return
	if id != _tab:
		Sfx.ui(Sfx.SELECT)
	_tab = id
	for key: String in _pages.keys():
		(_pages[key] as Control).visible = key == _tab
	if _tab == "friends":
		_friends.open()
	elif _tab == "trades":
		_trades.open()
	else:
		_paint()
	_paint_tabs()
	_sync_watching()
	if is_visible_in_tree():
		focus_default()


func step_tab(dir: int) -> void:
	var ids: Array[String] = []
	for pair: Array in TABS:
		ids.append(str(pair[0]))
	select_tab(ids[posmod(ids.find(_tab) + dir, ids.size())])


# ---------------------------------------------------------------- estado

## A lista de amigos é consultada a cada 30 s só com a aba Amigos à vista, e a de trocas só com a aba Trocas; a conversa
## fecha (no serviço) quando a aba ou a tela sai de vista.
func _sync_watching() -> void:
	var shown := is_inside_tree() and is_visible_in_tree() and _tab == "friends"
	if _friends_service != null and is_inside_tree():
		_friends_service.call("set_watching", shown)
	if _trade_service != null and is_inside_tree():
		var trades_shown := is_visible_in_tree() and _tab == "trades"
		if bool(_trade_service.get("_watching")) != trades_shown:
			_trade_service.call("set_watching", trades_shown)
			# Sugestões de troca (plano 2026-12-13-online-wishlist): pedidas ao mostrar a aba, depois da lista.
			if trades_shown:
				_trades.request_suggestions()
	if not shown and _friends != null:
		_friends.leave_chat()


func _on_updated() -> void:
	_error = ""
	_claiming = false
	_confirming = false
	if _built:
		_paint()
		if _tab == "friends":
			_friends.repaint()


## Troca concluída com a tela aberta (minha aceitação ou a do amigo, na consulta): as cartas trocam de lado.
func _on_trade_completed(trade: Dictionary) -> void:
	if _built and is_visible_in_tree():
		_fx.play(trade)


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
				"O perfil, a vitrine, os amigos e as trocas precisam da sua conta online. Entre com seu e-mail ao abrir o jogo.",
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
	if _state != was and is_visible_in_tree() and _tab == "profile":
		focus_default()


## Aba ativa em dourado; selo da aba Amigos: pedidos de amizade pendentes mais mensagens não lidas (silenciados não
## contam).
func _paint_tabs() -> void:
	if not _built:
		return
	for id: String in _tab_buttons.keys():
		var b := _tab_buttons[id] as Button
		if id == _tab:
			S.gold(b, 12)
		else:
			S.leather(b, 12)
	var n := 0
	if _friends_service != null and bool(_friends_service.call("is_loaded")):
		n = int(_friends_service.call("pending_count"))
	if _chat_service != null:
		n += int(_chat_service.call("total_unread"))
	S.set_pill(_tab_pill, n)
	var incoming := 0
	if _trade_service != null and bool(_trade_service.get("loaded")):
		incoming = int(_trade_service.call("incoming_count"))
	S.set_pill(_trade_pill, incoming)
	if _hint != null:
		_hint.text = _hint_text()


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
	if _tab == "friends":
		return _friends.hint_text()
	if _tab == "trades":
		return _trades.hint_text()
	match _state:
		"form":
			return "[Enter] Continuar   [Esc] Acampamento   [LB/RB] Abas"
		"confirm":
			return "[Enter] Escolher   [Esc] Editar"
		"profile":
			return "[Setas] Escolher   [Enter] Confirmar   [Esc] Acampamento   [Q/E · LB/RB] Abas"
	return "[Enter] Confirmar   [Esc] Acampamento   [Q/E · LB/RB] Abas"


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
	var page := _page("profile")
	_build_message(page)
	_build_form(page)
	_build_confirm(page)
	_build_profile(page)
	var fpage := _page("friends")
	_friends = FriendsPage.new()
	_friends.name = "Amigos"
	_friends.set_assets(_books, _type_colors)
	_friends.set_profile_service(_service)
	_friends.close_requested.connect(back)
	_friends.profile_tab_requested.connect(select_tab.bind("profile"))
	fpage.add_child(_friends)
	var tpage := _page("trades")
	_trades = TradesPage.new()
	_trades.name = "Trocas"
	_trades.close_requested.connect(back)
	_trades.friends_tab_requested.connect(select_tab.bind("friends"))
	_trades.changed.connect(_paint_tabs)
	tpage.add_child(_trades)
	for key: String in _pages.keys():
		(_pages[key] as Control).visible = key == _tab
	_hint = UiStyle.label("", UiStyle.bold, 12, S.INK_SOFT)
	_hint.position = Vector2(24, 680)
	_hint.size = Vector2(1008, 22)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stage.add_child(_hint)
	_friends.changed.connect(_paint_tabs)
	# Animação da troca concluída, por cima de tudo (inclusive do rodapé).
	_fx = TradeFx.new()
	add_child(_fx)
	_paint()
	_paint_tabs()


func _page(id: String) -> Control:
	var page := Control.new()
	page.name = "Aba_" + id
	page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(page)
	_pages[id] = page
	return page


func _build_header() -> void:
	var title := UiStyle.label("SOCIAL", UiStyle.bold, 22, S.GOLD)
	title.position = Vector2(24, 14)
	_stage.add_child(title)
	var sub := UiStyle.label("Seu perfil, os amigos e as trocas", UiStyle.regular, 11, S.INK_SOFT)
	sub.position = Vector2(26, 46)
	sub.size = Vector2(340, 16)
	_stage.add_child(sub)
	# Abas no centro, com as teclas nas pontas (Q à esquerda, E à direita), como no acampamento.
	_tab_bar = HBoxContainer.new()
	_tab_bar.name = "Abas"
	_tab_bar.position = Vector2(372, 22)
	_tab_bar.size = Vector2(530, 34)
	_tab_bar.add_theme_constant_override("separation", 8)
	_tab_bar.visible = TABS.size() > 1
	_stage.add_child(_tab_bar)
	_tab_bar.add_child(_key_hint("Q"))
	for pair: Array in TABS:
		var id := str(pair[0])
		var b := Button.new()
		b.name = "BotaoAba_" + id
		b.text = str(pair[1])
		b.custom_minimum_size = Vector2(118, 34)
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		S.leather(b, 12)
		b.pressed.connect(select_tab.bind(id))
		_tab_bar.add_child(b)
		_tab_buttons[id] = b
	_tab_bar.add_child(_key_hint("E"))
	_tab_pill = S.count_pill("SeloAmigos")
	var friends_btn := _tab_buttons["friends"] as Button
	_tab_pill.position = Vector2(friends_btn.custom_minimum_size.x - 22, -9)
	friends_btn.add_child(_tab_pill)
	_trade_pill = S.count_pill("SeloTrocas")
	var trades_btn := _tab_buttons["trades"] as Button
	_trade_pill.position = Vector2(trades_btn.custom_minimum_size.x - 22, -9)
	trades_btn.add_child(_trade_pill)
	var back_btn := Button.new()
	back_btn.name = "Voltar"
	back_btn.text = "[Esc] Voltar"
	back_btn.position = Vector2(912, 22)
	back_btn.size = Vector2(120, 34)
	back_btn.focus_mode = Control.FOCUS_NONE
	S.leather(back_btn, 11)
	back_btn.pressed.connect(back)
	_stage.add_child(back_btn)


## Tecla de atalho ao lado das abas ("Q"/"E"); no controle, LB/RB (dito no rodapé).
func _key_hint(key: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var box := UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 2, 0).duplicate() as StyleBoxFlat
	box.content_margin_left = 7
	box.content_margin_right = 7
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	p.add_theme_stylebox_override("panel", box)
	p.add_child(UiStyle.label(key, UiStyle.bold, 12, S.INK_SOFT))
	return p


func _build_message(page: Control) -> void:
	var col := S.card(page, "Mensagem", BODY)
	_message = col.get_parent().get_parent() as Control
	_msg_title = UiStyle.label("", UiStyle.bold, 18, S.GOLD)
	col.add_child(_msg_title)
	_msg_body = UiStyle.label("", UiStyle.regular, 13, S.INK, true)
	_msg_body.name = "Texto"
	col.add_child(_msg_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_retry = S.button("TentarDeNovo", "Tentar de novo", "gold")
	_retry.pressed.connect(_on_retry)
	row.add_child(_retry)
	_msg_back = S.button("VoltarAcampamento", "Voltar ao acampamento")
	_msg_back.pressed.connect(back)
	row.add_child(_msg_back)


func _build_form(page: Control) -> void:
	var col := S.card(page, "Formulario", BODY)
	_form = col.get_parent().get_parent() as Control
	col.add_child(UiStyle.label("Escolha seu apelido", UiStyle.bold, 18, S.GOLD))
	col.add_child(UiStyle.label("É o nome que os outros jogadores vão ver no seu perfil, na lista de amigos e nas trocas.",
		UiStyle.regular, 12, S.INK, true))
	var warn := PanelContainer.new()
	var wbox := UiStyle.box(Color("2c1611"), UiStyle.RED.darkened(0.2), 2, 0).duplicate() as StyleBoxFlat
	wbox.set_content_margin_all(10)
	warn.add_theme_stylebox_override("panel", wbox)
	warn.add_child(UiStyle.label("Atenção: depois de confirmado, o apelido NÃO pode ser trocado.", UiStyle.bold, 12, S.DANGER_SOFT, true))
	col.add_child(warn)
	_field = S.name_field("Apelido", "Seu apelido")
	_field.text_changed.connect(func(_t: String) -> void:
		_error = ""
		_paint_form())
	_field.text_submitted.connect(func(_t: String) -> void: _on_continue())
	_field.gui_input.connect(_on_field_input)
	col.add_child(_field)
	_rule = UiStyle.label("", UiStyle.regular, 12, S.INK_SOFT, true)
	_rule.name = "Regra"
	col.add_child(_rule)
	_form_error = UiStyle.label("", UiStyle.bold, 12, UiStyle.RED, true)
	_form_error.name = "Erro"
	col.add_child(_form_error)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_continue = S.button("Continuar", "Continuar", "gold")
	_continue.pressed.connect(_on_continue)
	row.add_child(_continue)
	_form_back = S.button("VoltarFormulario", "Voltar")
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
	var col := S.card(page, "Confirmacao", BODY)
	_confirm = col.get_parent().get_parent() as Control
	col.add_child(UiStyle.label("Confirmar apelido", UiStyle.bold, 18, S.GOLD))
	_confirm_name = UiStyle.label("", S.name_font(), 30, S.INK)
	_confirm_name.name = "ApelidoEscolhido"
	_confirm_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := PanelContainer.new()
	var pbox := UiStyle.box(S.LEATHER_DARK, S.GOLD, 2, 0).duplicate() as StyleBoxFlat
	pbox.set_content_margin_all(12)
	plate.add_theme_stylebox_override("panel", pbox)
	plate.add_child(_confirm_name)
	col.add_child(plate)
	_confirm_note = UiStyle.label("", UiStyle.regular, 12, S.INK, true)
	col.add_child(_confirm_note)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_confirm_ok = S.button("Confirmar", "Confirmar apelido", "gold")
	_confirm_ok.pressed.connect(_on_confirm)
	row.add_child(_confirm_ok)
	_confirm_edit = S.button("Editar", "Editar")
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
	_card = ProfileCard.new()
	_card.name = "FichaPropria"
	_profile_view.add_child(_card)
	_card.build(_books, _type_colors)
	_reload = S.button("Atualizar", "Atualizar")
	_reload.position = Vector2(16, 526)
	_reload.size = Vector2(_card.inner_w, 38)
	_reload.pressed.connect(_on_retry)
	_card.sheet.add_child(_reload)
	_card.showcase_hint.size = Vector2(_card.grid_w - 232, 44)
	_open_album = S.button("AbrirAlbum", "Abrir o Álbum TCG", "gold")
	_open_album.position = Vector2(_card.grid_left + _card.grid_w - 218, _card.grid_bottom + 3)
	_open_album.size = Vector2(218, 38)
	_open_album.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		album_requested.emit())
	_card.showcase_panel.add_child(_open_album)
	_reload.focus_neighbor_right = _reload.get_path_to(_open_album)
	_open_album.focus_neighbor_left = _open_album.get_path_to(_reload)
	for b: Button in [_reload, _open_album]:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()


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
		_rule.add_theme_color_override("font_color", S.INK_SOFT)
	elif ok:
		_rule.text = "Formato válido. O servidor confere se ninguém já usa."
		_rule.add_theme_color_override("font_color", UiStyle.GREEN)
	else:
		_rule.text = "Use de 3 a 16 letras, números ou _ (sem espaços nem símbolos)."
		_rule.add_theme_color_override("font_color", S.DANGER_SOFT)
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
	var save := get_node_or_null("/root/SaveGame")
	var dex := int(save.call("partner_dex")) if save != null else 4
	var shiny := save != null and bool(save.call("partner_shiny"))
	var skin := str(save.call("partner_skin")) if save != null else ""
	var shown: Array = _service.call("showcase")
	_card.paint(_service.get("profile"), shown, dex, shiny, skin)
	if shown.size() >= ProfileService.SHOWCASE_MAX:
		_card.showcase_hint.text = "Vitrine cheia. Para trocar, tire uma carta no Álbum TCG."
	else:
		_card.showcase_hint.text = "Para preencher: no Álbum TCG, escolha uma carta sua e use \"Pôr na vitrine\"."
	var busy := bool(_service.get("busy"))
	_reload.disabled = busy
	if _error != "":
		_card.set_note(_error, UiStyle.RED)
	elif busy:
		_card.set_note("Atualizando...", S.INK_SOFT)
	else:
		_card.set_note("", S.INK_SOFT)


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
