extends Control

## Aba Amigos da tela Social (plano 2026-12-13-online-friends): adicionar pelo apelido exato, pedidos recebidos, amigos
## (online primeiro, com avatar e estado), pedidos enviados e bloqueados; abrir um amigo mostra a ficha e a vitrine dele.
## Os dados vêm do autoload OnlineSocial (friends_service.gd), entregue por social_ui.gd em `set_service`.
## As linhas são reaproveitadas por apelido a cada atualização (consulta de 30 s): o foco e a rolagem não se perdem.
## "Mensagem" (na linha do amigo e no perfil) abre a conversa (plano 2026-12-13-online-chat, em chat_page.gd), com o
## autoload OnlineChat entregue em `set_chat_service`; o selo do botão conta as não lidas (silenciados não contam).
## "Trocar" (na linha) e "Propor troca" (no perfil) abrem a proposta de troca (plano 2026-12-13-online-trades, em
## trade_proposer.gd), com o autoload OnlineTrades entregue em `set_trade_service`.
## No perfil do amigo, as abas Vitrine/Procura (plano 2026-12-13-online-wishlist) trocam a vitrine pela lista de desejos
## dele, com as cartas que eu tenho repetidas (e livres) em dourado.

## Esc/B fora das sub-telas, ou "Voltar ao acampamento": a tela Social fecha.
signal close_requested
## "Ir para a aba Perfil" (sem apelido não dá para adicionar amigos).
signal profile_tab_requested
## O estado mudou (a tela Social atualiza o rodapé e o selo da aba).
signal changed

const S := preload("res://scripts/online/social_style.gd")
const ProfileCard := preload("res://scripts/online/profile_card.gd")
const FriendsService := preload("res://scripts/online/friends_service.gd")
const ChatPage := preload("res://scripts/online/chat_page.gd")
const TradeProposer := preload("res://scripts/online/trade_proposer.gd")

const BODY := Rect2(24, 84, 1008, 584)
const SIDE := Rect2(24, 84, 330, 584)
const LIST := Rect2(368, 84, 664, 584)
const SCROLL := Rect2(16, 88, 632, 482)
const ROW_H := 64.0
const AVATAR_BOX := 52.0
const FRIEND_MAX := 100
const ROW_BTN_W := 104.0
const MSG_BTN_W := 118.0
const TRADE_BTN_W := 92.0
## Botões do pé da vitrine no perfil do amigo (Propor troca e Mensagem).
const PV_BTN_W := 160.0
## Abas Vitrine/Procura no alto do painel da vitrine e a grade do que o amigo procura (até 20 cartas, 5 por linha).
const PV_TAB_W := Vector2(104, 128)
const WISH_COLS := 5
const WISH_CELL := Vector2(116, 112)
const WISH_THUMB := Vector2(62, 86)

var _svc: Node
var _profile_svc: Node
var _books: Dictionary = {}
var _type_colors: Dictionary = {}
var _built := false
## offline, loading, error, list ou profile.
var _state := ""
var _load_error := ""
## Ação em andamento: {rpc, nick, kind} (kind distingue recusar, cancelar e remover, que usam a mesma RPC).
var _doing: Dictionary = {}
var _opening := ""
var _view_nick := ""
var _view_profile: Dictionary = {}
var _confirm_kind := ""
var _confirm_nick := ""
var _confirm_from := ""
var _sending := false
var _chat_svc: Node
## Conversa aberta ("" = nenhuma); `_view_nick` continua valendo para o Esc voltar ao perfil, se veio de lá.
var _chat_nick := ""
var _chat: ChatPage
var _trade_svc: Node
var _proposer: TradeProposer
## Botão que abriu a proposta (o foco volta para ele).
var _trade_from: Control

var _message: Control
var _msg_title: Label
var _msg_body: Label
var _retry: Button
var _msg_back: Button

var _list_view: Control
var _add_box: Control
var _add_field: LineEdit
var _add_send: Button
var _add_result: Label
var _no_nick_box: Control
var _go_profile: Button
var _side_values: Dictionary = {}
var _refresh_btn: Button
var _list_count: Label
var _notice_box: PanelContainer
var _notice: Label
var _scroll: ScrollContainer
var _rows_box: VBoxContainer
## Chave ("in:Ana", "fr:Ana", "h:fr"...) -> linha. Linhas com botões guardam os botões em meta "buttons".
var _rows: Dictionary = {}
var _order: Array[String] = []

var _profile_view: Control
var _card: ProfileCard
var _pv_back: Button
var _pv_remove: Button
var _pv_block: Button
var _pv_message: Button
var _pv_pill: PanelContainer
var _pv_trade: Button
var _pv_tab_show: Button
var _pv_tab_wish: Button
var _pv_wish_pill: PanelContainer
var _wish_view: Control
var _wish_grid: GridContainer
var _wish_note: Label
## Aba do perfil do amigo: showcase ou wishes. Lista de desejos dele: de quem, estado (loading, ready ou error), cartas.
var _pv_mode := "showcase"
var _wish_nick := ""
var _wish_state := ""
var _wish_error := ""
var _wish_cards: Array = []

var _confirm: Control
var _confirm_title: Label
var _confirm_name: Label
var _confirm_body: Label
var _confirm_ok: Button
var _confirm_cancel: Button


func _ready() -> void:
	_ensure_built()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


## Sair da cena (ou da tela) com a conversa aberta: o serviço para a consulta de 3 s.
func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		leave_chat()


## A rolagem acompanha o foco com folga (o follow_focus do ScrollContainer encosta a linha na borda e corta o anel).
func _on_focus_changed(c: Control) -> void:
	if not is_visible_in_tree() or not _rows_box.is_ancestor_of(c):
		return
	var row := c
	while row.get_parent() != _rows_box:
		row = row.get_parent() as Control
	var top := row.global_position.y - _rows_box.global_position.y + 4.0
	var bottom := top + row.size.y
	var pad := 10.0
	if top - pad < _scroll.scroll_vertical:
		_scroll.scroll_vertical = int(top - pad)
	elif bottom + pad > _scroll.scroll_vertical + _scroll.size.y:
		_scroll.scroll_vertical = int(ceilf(bottom + pad - _scroll.size.y))


func set_service(service: Node) -> void:
	if _svc == service:
		return
	if _svc != null:
		_svc.disconnect("updated", _on_updated)
		_svc.disconnect("failed", _on_failed)
		_svc.disconnect("acted", _on_acted)
		_svc.disconnect("profile_ready", _on_profile_ready)
	_svc = service
	if _svc != null:
		_svc.connect("updated", _on_updated)
		_svc.connect("failed", _on_failed)
		_svc.connect("acted", _on_acted)
		_svc.connect("profile_ready", _on_profile_ready)
	if _built:
		repaint()


## Serviço do perfil próprio (sem apelido não há como adicionar amigos).
func set_profile_service(service: Node) -> void:
	_profile_svc = service


## O serviço do chat (autoload OnlineChat, ou um falso nos checks).
func set_chat_service(service: Node) -> void:
	if _chat_svc == service:
		return
	leave_chat()
	if _chat_svc != null:
		_chat_svc.disconnect("updated", _on_chat_updated)
	_chat_svc = service
	if _chat_svc != null:
		_chat_svc.connect("updated", _on_chat_updated)
	_ensure_built()
	_chat.set_service(service)
	repaint()


func chat_page() -> ChatPage:
	return _chat


## O serviço de trocas (autoload OnlineTrades, ou um falso nos checks).
func set_trade_service(service: Node) -> void:
	if _trade_svc == service:
		return
	_ensure_built()
	_proposer.close()
	if _trade_svc != null:
		_trade_svc.disconnect("friend_wishes_ready", _on_friend_wishes)
		_trade_svc.disconnect("failed", _on_trade_failed)
	_trade_svc = service
	_proposer.set_service(service)
	if _trade_svc != null:
		_trade_svc.connect("friend_wishes_ready", _on_friend_wishes)
		_trade_svc.connect("failed", _on_trade_failed)
	repaint()


func proposer() -> TradeProposer:
	return _proposer


func chatting() -> String:
	return _chat_nick


func set_assets(books: Dictionary, type_colors: Dictionary) -> void:
	_books = books
	_type_colors = type_colors
	if _card != null:
		_card.set_books(books)
	if _chat != null:
		_chat.set_type_colors(type_colors)


func service() -> Node:
	return _svc


func state() -> String:
	return _state


## Com a confirmação (ou uma janela da conversa) aberta, a tela não troca de aba.
func is_modal() -> bool:
	return (_confirm != null and _confirm.visible) or (_state == "chat" and _chat.is_modal()) \
		or (_proposer != null and _proposer.visible)


## Ao abrir a aba: sai da confirmação e do perfil aberto, limpa avisos antigos.
func open() -> void:
	_ensure_built()
	leave_chat()
	_close_confirm()
	_proposer.close()
	_view_nick = ""
	_view_profile = {}
	_opening = ""
	_set_notice("", false)
	_add_result.text = ""
	repaint()


## Esc/B: confirmação -> perfil -> lista -> fecha a tela. Devolve true se tratou aqui.
func back() -> bool:
	if _proposer.visible:
		return _proposer.back()
	if _state == "chat":
		if not _chat.back():
			Sfx.ui(Sfx.BACK)
			_leave_chat_to("")
		return true
	if is_modal():
		if not _sending:
			Sfx.ui(Sfx.BACK)
			_close_confirm()
			focus_default()
		return true
	if _state == "profile":
		Sfx.ui(Sfx.BACK)
		_leave_profile("")
		return true
	return false


func advance(delta: float) -> void:
	if _state == "profile":
		_card.advance(delta)
	_proposer.advance(delta)


func focus_default() -> void:
	if not is_inside_tree():
		return
	var target := _default_focus()
	if target != null:
		_grab.call_deferred(target)


## Foco adiado que não reclama se o nó saiu da tela nesse meio-tempo (a lista mudou no mesmo quadro).
func _grab(c: Control) -> void:
	if is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


func hint_text() -> String:
	if _proposer.visible:
		return _proposer.hint_text()
	if _state == "chat":
		return _chat.hint_text()
	if is_modal():
		return "[Setas] Escolher   [Enter] Confirmar   [Esc] Cancelar"
	match _state:
		"profile":
			return "[Setas] Escolher   [Enter] Confirmar   [Esc] Lista de amigos   [Q/E] Abas"
		"list":
			return "[Setas] Escolher   [Enter] Abrir   [Esc] Acampamento   [Q/E · LB/RB] Abas (fora do campo de texto)"
	return "[Enter] Confirmar   [Esc] Acampamento   [Q/E · LB/RB] Abas"


func viewing() -> String:
	return _view_nick


# ---------------------------------------------------------------- estado

func _on_updated() -> void:
	if not _built:
		return
	if _state == "chat" and bool(_svc.call("is_loaded")) and _find_friend(_chat_nick).is_empty() and not bool(_svc.get("busy")):
		# A amizade acabou com a conversa aberta: volta à lista com o aviso.
		_view_nick = ""
		_view_profile = {}
		_leave_chat_to(FriendsService.MESSAGES.not_friend, true)
		return
	if _state == "profile" and _view_nick != "" and _confirm_from != "profile" and bool(_svc.call("is_loaded")) \
			and _find_friend(_view_nick).is_empty() and not bool(_svc.get("busy")):
		# A amizade acabou do outro lado (ou numa outra janela): volta à lista com o aviso.
		_leave_profile(FriendsService.MESSAGES.not_friend, true)
		return
	repaint()


func _on_failed(message: String) -> void:
	if not _built:
		return
	var rpc := str(_doing.get("rpc", ""))
	_doing = {}
	var opening := _opening
	_opening = ""
	if is_modal():
		_close_confirm()
	if not bool(_svc.call("is_loaded")):
		_load_error = message
		repaint()
		return
	if message == FriendsService.MESSAGES.not_friend and _state == "profile":
		_leave_profile(message, true)
		return
	if rpc == "friend_request":
		_add_result.text = message
		_add_result.add_theme_color_override("font_color", S.DANGER)
	elif _state == "profile":
		_card.showcase_hint.text = message
		_card.showcase_hint.add_theme_color_override("font_color", S.DANGER)
	else:
		_set_notice(message if opening == "" or message != FriendsService.NETWORK_MESSAGE
			else "Não foi possível abrir o perfil de %s. Tente de novo." % opening, true)
	repaint()


func _on_acted(rpc: String, nick: String) -> void:
	var kind := str(_doing.get("kind", "")) if str(_doing.get("rpc", "")) == rpc else ""
	_doing = {}
	var from_profile := _confirm_from == "profile"
	if is_modal():
		_close_confirm()
	match rpc:
		"friend_request":
			_field_ok(nick)
			return
		"friend_accept":
			_set_notice("Agora você e %s são amigos." % nick, false)
		"friend_remove":
			match kind:
				"decline":
					_set_notice("Pedido de %s recusado." % nick, false)
				"cancel":
					_set_notice("Pedido para %s cancelado." % nick, false)
				_:
					_set_notice("%s saiu da sua lista de amigos." % nick, false)
		"block":
			_set_notice("%s foi bloqueado. Para desfazer, use Desbloquear no fim da lista." % nick, false)
		"unblock":
			_set_notice("%s foi desbloqueado." % nick, false)
	if from_profile and _state == "profile":
		_leave_profile(_notice.text)
		return
	repaint()
	if is_visible_in_tree() and get_viewport().gui_get_focus_owner() == null:
		focus_default()


func _field_ok(nick: String) -> void:
	_add_field.text = ""
	if not _find_friend(nick).is_empty():
		_add_result.text = "%s já tinha pedido amizade a você: agora vocês são amigos." % nick
	else:
		_add_result.text = "Pedido enviado para %s. Vocês viram amigos quando aceitar." % nick
	_add_result.add_theme_color_override("font_color", S.ONLINE)
	repaint()


func _on_profile_ready(profile: Dictionary) -> void:
	if _opening == "":
		return
	_view_nick = _opening
	_opening = ""
	_view_profile = profile
	_pv_mode = "showcase"
	_request_wishes()
	_set_notice("", false)
	repaint()
	if is_visible_in_tree():
		focus_default()


func _resolve() -> String:
	if _svc == null or not bool(_svc.call("is_online")):
		return "offline"
	if not bool(_svc.call("is_loaded")):
		return "error" if _load_error != "" else "loading"
	_load_error = ""
	if _chat_nick != "":
		return "chat"
	return "profile" if _view_nick != "" else "list"


func repaint() -> void:
	if not _built:
		return
	var was := _state
	_state = _resolve()
	if _state == "offline":
		_view_nick = ""
		_opening = ""
		_close_confirm()
		leave_chat()
	if _state in ["offline", "loading", "error"]:
		_proposer.close()
	_message.visible = _state in ["offline", "loading", "error"]
	_list_view.visible = _state == "list"
	_profile_view.visible = _state == "profile"
	_chat.visible = _state == "chat"
	match _state:
		"offline":
			_show_message("Sem conta conectada", "Os amigos precisam da sua conta online. Entre com seu e-mail ao abrir o jogo.", false)
		"loading":
			_show_message("Carregando amigos", "Buscando sua lista de amigos no servidor...", false)
		"error":
			_show_message("Não foi possível carregar", _load_error, true)
		"list":
			_paint_list()
		"profile":
			_paint_profile()
		"chat":
			var f := _find_friend(_chat_nick)
			_chat.update_friend(f, _status_line(f) if not f.is_empty() else "", _status_color(f))
			_chat.paint()
	if _state != was and is_visible_in_tree():
		focus_default()
	changed.emit()


func _default_focus() -> Control:
	if _proposer.visible:
		return _proposer.default_focus()
	if is_modal():
		return _confirm_cancel
	match _state:
		"error":
			return _retry
		"offline", "loading":
			return _msg_back
		"profile":
			return _pv_back
		"chat":
			return _chat.default_focus()
		"list":
			var lead := _first_lead()
			if lead != null:
				return lead
			return _add_send if _add_box.visible else _go_profile
	return null


# ---------------------------------------------------------------- construção

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_message()
	_list_view = Control.new()
	_list_view.name = "ListaAmigos"
	_list_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_list_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list_view)
	_build_side()
	_build_list()
	_build_profile()
	_build_confirm()
	_chat = ChatPage.new()
	_chat.name = "Conversa"
	_chat.visible = false
	_chat.set_type_colors(_type_colors)
	_chat.back_requested.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		_leave_chat_to(""))
	_chat.changed.connect(func() -> void: changed.emit())
	add_child(_chat)
	_proposer = TradeProposer.new()
	add_child(_proposer)
	_proposer.build()
	_proposer.changed.connect(func() -> void: changed.emit())
	_proposer.closed.connect(_on_trade_closed)
	_proposer.sent.connect(_on_trade_sent)
	repaint()


func _build_message() -> void:
	var col := S.card(self, "MensagemAmigos", BODY)
	_message = col.get_parent().get_parent() as Control
	_msg_title = UiStyle.label("", UiStyle.bold, 18, S.GOLD)
	col.add_child(_msg_title)
	_msg_body = UiStyle.label("", UiStyle.regular, 13, S.INK, true)
	_msg_body.name = "TextoAmigos"
	col.add_child(_msg_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_retry = S.button("TentarAmigos", "Tentar de novo", "gold")
	_retry.pressed.connect(_on_retry)
	row.add_child(_retry)
	_msg_back = S.button("VoltarAmigos", "Voltar ao acampamento")
	_msg_back.pressed.connect(func() -> void: close_requested.emit())
	row.add_child(_msg_back)


func _build_side() -> void:
	var side := S.panel("Adicionar", SIDE)
	_list_view.add_child(side)
	var w := SIDE.size.x - 32.0
	var head := UiStyle.label("ADICIONAR AMIGO", UiStyle.bold, 16, S.GOLD)
	head.position = Vector2(16, 16)
	side.add_child(head)
	_add_box = Control.new()
	_add_box.name = "CaixaAdicionar"
	_add_box.position = Vector2(16, 44)
	_add_box.size = Vector2(w, 200)
	_add_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_add_box)
	var help := UiStyle.label("Digite o apelido completo de quem você quer adicionar. Maiúsculas não importam.",
		UiStyle.regular, 11, S.INK_SOFT, true)
	help.size = Vector2(w, 40)
	_add_box.add_child(help)
	_add_field = S.name_field("AdicionarApelido", "Apelido do amigo", 18)
	_add_field.position = Vector2(0, 46)
	_add_field.size = Vector2(w, 44)
	_add_field.text_changed.connect(func(_t: String) -> void: _add_result.text = "")
	_add_field.text_submitted.connect(func(_t: String) -> void: _on_send())
	_add_field.gui_input.connect(_on_field_input)
	_add_box.add_child(_add_field)
	_add_send = S.button("EnviarPedido", "Enviar pedido", "gold")
	_add_send.position = Vector2(0, 98)
	_add_send.size = Vector2(w, 40)
	_add_send.pressed.connect(_on_send)
	_add_box.add_child(_add_send)
	_add_result = UiStyle.label("", UiStyle.bold, 11, S.INK, true)
	_add_result.name = "RetornoAdicionar"
	_add_result.position = Vector2(0, 144)
	_add_result.size = Vector2(w, 56)
	_add_box.add_child(_add_result)
	_no_nick_box = Control.new()
	_no_nick_box.name = "SemApelido"
	_no_nick_box.position = Vector2(16, 44)
	_no_nick_box.size = Vector2(w, 200)
	_no_nick_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.add_child(_no_nick_box)
	var warn := PanelContainer.new()
	warn.size = Vector2(w, 0)
	var wbox := UiStyle.box(Color("2c1f11"), S.BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	wbox.set_content_margin_all(10)
	warn.add_theme_stylebox_override("panel", wbox)
	warn.add_child(UiStyle.label("Para adicionar amigos e aparecer para eles, escolha antes o seu apelido na aba Perfil.",
		UiStyle.bold, 12, S.INK, true))
	warn.custom_minimum_size = Vector2(w, 0)
	_no_nick_box.add_child(warn)
	_go_profile = S.button("IrPerfil", "Ir para a aba Perfil", "gold")
	_go_profile.position = Vector2(0, 98)
	_go_profile.size = Vector2(w, 40)
	_go_profile.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		profile_tab_requested.emit())
	_no_nick_box.add_child(_go_profile)
	var y := 258.0
	for row: Array in [["friends", "Amigos", "de %d possíveis" % FRIEND_MAX], ["online", "No jogo agora", "online ou em partida"],
			["incoming", "Pedidos", "esperando sua resposta"]]:
		var cell := Panel.new()
		cell.position = Vector2(16, y)
		cell.size = Vector2(w, 50)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_theme_stylebox_override("panel", UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 1, 0))
		side.add_child(cell)
		var t := UiStyle.label(str(row[1]), UiStyle.bold, 12, S.INK)
		t.position = Vector2(12, 7)
		cell.add_child(t)
		var s := UiStyle.label(str(row[2]), UiStyle.regular, 11, S.INK_SOFT)
		s.position = Vector2(12, 27)
		cell.add_child(s)
		var v := UiStyle.label("", UiStyle.bold, 16, S.GOLD)
		v.name = "Resumo_" + str(row[0])
		v.position = Vector2(160, 13)
		v.size = Vector2(w - 172, 24)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(v)
		_side_values[str(row[0])] = v
		y += 58.0
	var auto := UiStyle.label("A lista se atualiza sozinha a cada 30 s com esta aba aberta.", UiStyle.regular, 11, S.INK_SOFT, true)
	auto.position = Vector2(16, 440)
	auto.size = Vector2(w, 70)
	auto.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	side.add_child(auto)
	_refresh_btn = S.button("AtualizarAmigos", "Atualizar")
	_refresh_btn.position = Vector2(16, 526)
	_refresh_btn.size = Vector2(w, 38)
	_refresh_btn.pressed.connect(_on_retry)
	side.add_child(_refresh_btn)
	# Coluna da esquerda: cima/baixo entre campo, enviar e atualizar.
	_add_field.focus_neighbor_top = _add_field.get_path()
	_add_field.focus_neighbor_bottom = _add_field.get_path_to(_add_send)
	_add_field.focus_next = _add_field.get_path_to(_add_send)
	_add_send.focus_neighbor_top = _add_send.get_path_to(_add_field)
	_add_send.focus_neighbor_bottom = _add_send.get_path_to(_refresh_btn)
	_go_profile.focus_neighbor_top = _go_profile.get_path()
	_go_profile.focus_neighbor_bottom = _go_profile.get_path_to(_refresh_btn)
	_refresh_btn.focus_neighbor_bottom = _refresh_btn.get_path()
	for c: Control in [_add_field, _add_send, _go_profile, _refresh_btn]:
		c.focus_neighbor_left = c.get_path()


func _build_list() -> void:
	var panel := S.panel("Amigos", LIST)
	_list_view.add_child(panel)
	var head := UiStyle.label("AMIGOS", UiStyle.bold, 16, S.GOLD)
	head.position = Vector2(22, 16)
	panel.add_child(head)
	_list_count = UiStyle.label("", UiStyle.bold, 12, S.INK)
	_list_count.name = "ContagemAmigos"
	_list_count.position = Vector2(LIST.size.x - 322, 18)
	_list_count.size = Vector2(300, 20)
	_list_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_list_count)
	_notice_box = PanelContainer.new()
	_notice_box.name = "Aviso"
	_notice_box.position = Vector2(16, 44)
	_notice_box.size = Vector2(LIST.size.x - 32, 36)
	_notice_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nbox := UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	nbox.content_margin_left = 12
	nbox.content_margin_right = 12
	_notice_box.add_theme_stylebox_override("panel", nbox)
	panel.add_child(_notice_box)
	_notice = UiStyle.label("", UiStyle.bold, 12, S.INK_SOFT)
	_notice.name = "TextoAviso"
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice.clip_text = true
	_notice.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_notice_box.add_child(_notice)
	_scroll = ScrollContainer.new()
	_scroll.name = "Rolagem"
	_scroll.position = SCROLL.position
	_scroll.size = SCROLL.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_style_scrollbar(_scroll.get_v_scroll_bar())
	panel.add_child(_scroll)
	# Folga em volta das linhas: o anel de foco (3 px para fora) não é cortado nas pontas da rolagem.
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, 4)
	pad.add_theme_constant_override("margin_right", 8)
	_scroll.add_child(pad)
	_rows_box = VBoxContainer.new()
	_rows_box.name = "Linhas"
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	pad.add_child(_rows_box)


func _style_scrollbar(bar: VScrollBar) -> void:
	var track := UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	track.content_margin_left = 6
	track.content_margin_right = 6
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", UiStyle.box(S.BORDER_WOOD, S.BORDER_WOOD, 0, 0))
	bar.add_theme_stylebox_override("grabber_highlight", UiStyle.box(S.GOLD, S.GOLD, 0, 0))
	bar.add_theme_stylebox_override("grabber_pressed", UiStyle.box(S.GOLD, S.GOLD, 0, 0))


func _build_profile() -> void:
	_profile_view = Control.new()
	_profile_view.name = "PerfilAmigo"
	_profile_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_profile_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_profile_view)
	_card = ProfileCard.new()
	_card.name = "FichaAmigo"
	_profile_view.add_child(_card)
	_card.build(_books, _type_colors)
	var sheet := _card.sheet
	var w := _card.inner_w
	_card.note.visible = false
	var half := (w - 8.0) * 0.5
	_pv_remove = S.button("RemoverAmigo", "Remover amigo", "danger", 11)
	_pv_remove.position = Vector2(16, 480)
	_pv_remove.size = Vector2(half, 38)
	_pv_remove.pressed.connect(func() -> void: _ask("remove", _view_nick, "profile"))
	sheet.add_child(_pv_remove)
	_pv_block = S.button("BloquearAmigo", "Bloquear", "danger", 11)
	_pv_block.position = Vector2(16 + half + 8, 480)
	_pv_block.size = Vector2(half, 38)
	_pv_block.pressed.connect(func() -> void: _ask("block", _view_nick, "profile"))
	sheet.add_child(_pv_block)
	_pv_back = S.button("VoltarLista", "Voltar à lista", "gold")
	_pv_back.position = Vector2(16, 526)
	_pv_back.size = Vector2(w, 38)
	_pv_back.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		_leave_profile(""))
	sheet.add_child(_pv_back)
	_pv_remove.focus_neighbor_right = _pv_remove.get_path_to(_pv_block)
	_pv_block.focus_neighbor_left = _pv_block.get_path_to(_pv_remove)
	_pv_remove.focus_neighbor_left = _pv_remove.get_path()
	_pv_block.focus_neighbor_right = _pv_block.get_path()
	for b: Button in [_pv_remove, _pv_block]:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path_to(_pv_back)
	_pv_back.focus_neighbor_top = _pv_back.get_path_to(_pv_remove)
	_pv_back.focus_neighbor_bottom = _pv_back.get_path()
	_pv_back.focus_neighbor_left = _pv_back.get_path()
	# Mensagem (plano 2026-12-13-online-chat) no pé da vitrine, onde a aba Perfil põe "Abrir o Álbum TCG".
	# Propor troca (plano 2026-12-13-online-trades) ao lado, à esquerda de Mensagem.
	_card.showcase_hint.size = Vector2(_card.grid_w - PV_BTN_W * 2.0 - 24.0, 44)
	_pv_message = S.button("MensagemPerfil", "Mensagem", "gold")
	_pv_message.position = Vector2(_card.grid_left + _card.grid_w - PV_BTN_W, _card.grid_bottom + 3)
	_pv_message.size = Vector2(PV_BTN_W, 38)
	_pv_message.pressed.connect(func() -> void: open_chat(_view_nick))
	_card.showcase_panel.add_child(_pv_message)
	_pv_pill = S.count_pill("SeloMensagensPerfil")
	_pv_pill.position = Vector2(PV_BTN_W - 20, -9)
	_pv_message.add_child(_pv_pill)
	_pv_trade = S.button("TrocaPerfil", "Propor troca", "gold")
	_pv_trade.position = Vector2(_card.grid_left + _card.grid_w - PV_BTN_W * 2.0 - 8.0, _card.grid_bottom + 3)
	_pv_trade.size = Vector2(PV_BTN_W, 38)
	_pv_trade.pressed.connect(func() -> void: open_trade(_view_nick, _pv_trade))
	_card.showcase_panel.add_child(_pv_trade)
	_pv_back.focus_neighbor_right = _pv_back.get_path_to(_pv_trade)
	_pv_block.focus_neighbor_right = _pv_block.get_path_to(_pv_trade)
	_pv_trade.focus_neighbor_left = _pv_trade.get_path_to(_pv_back)
	_pv_trade.focus_neighbor_right = _pv_trade.get_path_to(_pv_message)
	_pv_message.focus_neighbor_left = _pv_message.get_path_to(_pv_trade)
	_pv_message.focus_neighbor_right = _pv_message.get_path()
	for b: Button in [_pv_trade, _pv_message]:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()
	_build_wish_view()


## Abas Vitrine/Procura (só com o serviço de trocas e sessão) e a grade do que o amigo procura.
func _build_wish_view() -> void:
	var panel := _card.showcase_panel
	var right := ProfileCard.SHOWCASE.size.x - 16.0
	_pv_tab_wish = S.button("AbaProcura", "Procura", "leather", 11)
	_pv_tab_wish.position = Vector2(right - PV_TAB_W.y, 10)
	_pv_tab_wish.size = Vector2(PV_TAB_W.y, 30)
	_pv_tab_wish.custom_minimum_size = Vector2(0, 30)
	_pv_tab_wish.tooltip_text = "Cartas que o amigo marcou como desejadas"
	_pv_tab_wish.pressed.connect(set_profile_mode.bind("wishes"))
	panel.add_child(_pv_tab_wish)
	_pv_wish_pill = S.count_pill("SeloProcura")
	_pv_wish_pill.position = Vector2(PV_TAB_W.y - 20, -9)
	_pv_tab_wish.add_child(_pv_wish_pill)
	_pv_tab_show = S.button("AbaVitrine", "Vitrine", "leather", 11)
	_pv_tab_show.position = Vector2(right - PV_TAB_W.y - 8.0 - PV_TAB_W.x, 10)
	_pv_tab_show.size = Vector2(PV_TAB_W.x, 30)
	_pv_tab_show.custom_minimum_size = Vector2(0, 30)
	_pv_tab_show.pressed.connect(set_profile_mode.bind("showcase"))
	panel.add_child(_pv_tab_show)
	_wish_view = Control.new()
	_wish_view.name = "Procura"
	_wish_view.position = Vector2(_card.grid_left, ProfileCard.SLOTS_TOP)
	_wish_view.size = Vector2(_card.grid_w, _card.grid_bottom - ProfileCard.SLOTS_TOP - 6.0)
	_wish_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wish_view.visible = false
	panel.add_child(_wish_view)
	_wish_grid = GridContainer.new()
	_wish_grid.name = "GradeProcura"
	_wish_grid.columns = WISH_COLS
	_wish_grid.add_theme_constant_override("h_separation", int((_card.grid_w - WISH_CELL.x * WISH_COLS) / (WISH_COLS - 1)))
	_wish_grid.add_theme_constant_override("v_separation", 8)
	_wish_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_wish_view.add_child(_wish_grid)
	_wish_note = UiStyle.label("", UiStyle.regular, 12, S.INK_SOFT, true)
	_wish_note.name = "AvisoProcura"
	_wish_note.position = Vector2(40, 150)
	_wish_note.size = Vector2(_card.grid_w - 80.0, 90)
	_wish_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wish_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wish_view.add_child(_wish_note)
	# Foco: as abas ficam acima dos botões do pé (Propor troca sob Vitrine, Mensagem sob Procura).
	_pv_tab_show.focus_neighbor_left = _pv_tab_show.get_path_to(_pv_block)
	_pv_tab_show.focus_neighbor_right = _pv_tab_show.get_path_to(_pv_tab_wish)
	_pv_tab_wish.focus_neighbor_left = _pv_tab_wish.get_path_to(_pv_tab_show)
	_pv_tab_wish.focus_neighbor_right = _pv_tab_wish.get_path()
	_pv_tab_show.focus_neighbor_bottom = _pv_tab_show.get_path_to(_pv_trade)
	_pv_tab_wish.focus_neighbor_bottom = _pv_tab_wish.get_path_to(_pv_message)
	for b: Button in [_pv_tab_show, _pv_tab_wish]:
		b.focus_neighbor_top = b.get_path()


func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.name = "ConfirmarAmigo"
	_confirm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm.visible = false
	add_child(_confirm)
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.add_child(dim)
	var col := S.card(_confirm, "Cartao", BODY)
	_confirm_title = UiStyle.label("", UiStyle.bold, 18, S.GOLD)
	_confirm_title.name = "TituloConfirmar"
	col.add_child(_confirm_title)
	# O apelido na fonte com minúsculas (a Silkscreen poria tudo em caixa alta).
	_confirm_name = UiStyle.label("", S.name_font(), 24, S.INK)
	_confirm_name.name = "ApelidoConfirmar"
	_confirm_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var plate := PanelContainer.new()
	var pbox := UiStyle.box(S.LEATHER_DARK, S.BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	pbox.set_content_margin_all(10)
	plate.add_theme_stylebox_override("panel", pbox)
	plate.add_child(_confirm_name)
	col.add_child(plate)
	_confirm_body = UiStyle.label("", UiStyle.regular, 13, S.INK, true)
	_confirm_body.name = "TextoConfirmar"
	col.add_child(_confirm_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_confirm_ok = S.button("ConfirmarAcao", "", "danger", 13)
	_confirm_ok.pressed.connect(_on_confirm)
	row.add_child(_confirm_ok)
	_confirm_cancel = S.button("CancelarAcao", "Cancelar", "leather", 13)
	_confirm_cancel.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		_close_confirm()
		focus_default())
	row.add_child(_confirm_cancel)
	for b: Button in [_confirm_ok, _confirm_cancel]:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()
	_confirm_ok.focus_neighbor_left = _confirm_ok.get_path()
	_confirm_ok.focus_neighbor_right = _confirm_ok.get_path_to(_confirm_cancel)
	_confirm_ok.focus_next = _confirm_ok.get_path_to(_confirm_cancel)
	_confirm_ok.focus_previous = _confirm_ok.get_path_to(_confirm_cancel)
	_confirm_cancel.focus_neighbor_left = _confirm_cancel.get_path_to(_confirm_ok)
	_confirm_cancel.focus_neighbor_right = _confirm_cancel.get_path()
	_confirm_cancel.focus_next = _confirm_cancel.get_path_to(_confirm_ok)
	_confirm_cancel.focus_previous = _confirm_cancel.get_path_to(_confirm_ok)


# ---------------------------------------------------------------- linhas

func _section(key: String, title: String) -> Label:
	var l := UiStyle.label(title, UiStyle.bold, 12, S.GOLD)
	l.name = "Secao_" + key.substr(2)
	l.custom_minimum_size = Vector2(0, 26)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


func _empty_note() -> PanelContainer:
	var p := PanelContainer.new()
	p.name = "SemAmigos"
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(14)
	p.add_theme_stylebox_override("panel", box)
	var l := UiStyle.label("Nenhum amigo ainda. Peça amizade pelo apelido no painel ao lado: quem aceitar aparece aqui, com o Pokémon e se está jogando.",
		UiStyle.regular, 12, S.INK_SOFT, true)
	l.custom_minimum_size = Vector2(560, 0)
	p.add_child(l)
	return p


## Retrato da linha: o Pokémon do amigo, ou a inicial do apelido (pedidos e bloqueados).
func _avatar_box(row: Control) -> Panel:
	var box := Panel.new()
	box.name = "Retrato"
	box.custom_minimum_size = Vector2(AVATAR_BOX, AVATAR_BOX)
	box.clip_contents = true
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel", UiStyle.box(Color("120c09"), S.BORDER_MUTED, 2, 0).duplicate())
	row.set_meta("portrait", box)
	return box


func _row_base(key: String, button_row: bool) -> Control:
	var row: Control
	if button_row:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.add_theme_stylebox_override("normal", UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 2, 0))
		b.add_theme_stylebox_override("hover", UiStyle.box(Color("2e2116"), S.GOLD, 2, 0))
		b.add_theme_stylebox_override("pressed", UiStyle.box(Color("2a1e10"), S.GOLD, 2, 0))
		b.add_theme_stylebox_override("focus", S.ring())
		row = b
	else:
		var p := Panel.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 2, 0))
		row = p
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.set_meta("key", key)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right"]:
		m.add_theme_constant_override(side, 6)
	m.add_theme_constant_override("margin_top", 6)
	m.add_theme_constant_override("margin_bottom", 6)
	row.add_child(m)
	var h := HBoxContainer.new()
	h.name = "Conteudo"
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 12)
	m.add_child(h)
	h.add_child(_avatar_box(row))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 4)
	h.add_child(texts)
	var nick := UiStyle.label("", S.name_font(), 17, S.INK)
	nick.name = "Apelido"
	nick.clip_text = true
	nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	texts.add_child(nick)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 6)
	texts.add_child(line)
	var dot_box := CenterContainer.new()
	dot_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(dot_box)
	var dot := ColorRect.new()
	dot.name = "Ponto"
	dot.custom_minimum_size = Vector2(8, 8)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot_box.add_child(dot)
	var status := UiStyle.label("", UiStyle.bold, 11, S.INK_SOFT)
	status.name = "Estado"
	status.clip_text = true
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	line.add_child(status)
	row.set_meta("nick", nick)
	row.set_meta("dot", dot)
	row.set_meta("status", status)
	row.set_meta("actions", h)
	return row


func _friend_row(key: String, nick: String) -> Control:
	var row := _row_base(key, true)
	row.name = "Amigo_" + nick
	var go := UiStyle.label("Ver perfil", UiStyle.bold, 11, S.INK_SOFT)
	go.name = "VerPerfil"
	go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	(row.get_meta("actions") as HBoxContainer).add_child(go)
	var pic := TextureRect.new()
	pic.name = "Pokemon"
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	(row.get_meta("portrait") as Panel).add_child(pic)
	row.set_meta("sprite", pic)
	var msg := S.button("Mensagem", "Mensagem", "leather", 11)
	msg.size_flags_horizontal = Control.SIZE_SHRINK_END
	msg.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	msg.custom_minimum_size = Vector2(MSG_BTN_W, 36)
	msg.tooltip_text = "Conversar com " + nick
	msg.pressed.connect(func() -> void: open_chat(nick))
	var pill := S.count_pill("SeloMensagens")
	pill.position = Vector2(MSG_BTN_W - 20, -9)
	msg.add_child(pill)
	(row.get_meta("actions") as HBoxContainer).add_child(msg)
	var trade := S.button("Trocar", "Trocar", "leather", 11)
	trade.size_flags_horizontal = Control.SIZE_SHRINK_END
	trade.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	trade.custom_minimum_size = Vector2(TRADE_BTN_W, 36)
	trade.tooltip_text = "Propor uma troca de cartas a " + nick
	trade.pressed.connect(func() -> void: open_trade(nick, trade))
	(row.get_meta("actions") as HBoxContainer).add_child(trade)
	row.set_meta("pill", pill)
	row.set_meta("trade", trade)
	# Ordem do foco: linha (perfil), Mensagem (índice 1, usado pela volta da conversa) e Trocar.
	row.set_meta("buttons", [row, msg, trade])
	(row as Button).pressed.connect(func() -> void: _open_friend(nick))
	return row


func _initial(row: Control, nick: String) -> void:
	var portrait := row.get_meta("portrait") as Panel
	var l := UiStyle.label(nick.substr(0, 1).to_upper(), S.name_font(), 22, S.GOLD)
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	portrait.add_child(l)


## Pedido recebido, enviado ou bloqueado: retrato com a inicial, texto fixo e botões de ação.
func _action_row(key: String, nick: String, section: String) -> Control:
	var row := _row_base(key, false)
	row.name = {"in": "Pedido_", "out": "Enviado_", "bl": "Bloqueado_"}[section] + nick
	_initial(row, nick)
	var buttons: Array = []
	var specs: Array = []
	match section:
		"in":
			specs = [["Aceitar", "Aceitar", "gold", func() -> void: _do("friend_accept", nick, "accept")],
				["Recusar", "Recusar", "leather", func() -> void: _do("friend_remove", nick, "decline")],
				["Bloquear", "Bloquear", "danger", func() -> void: _ask("block", nick, "list")]]
		"out":
			specs = [["Cancelar", "Cancelar pedido", "leather", func() -> void: _do("friend_remove", nick, "cancel")]]
		"bl":
			specs = [["Desbloquear", "Desbloquear", "leather", func() -> void: _do("unblock", nick, "unblock")]]
	var h := row.get_meta("actions") as HBoxContainer
	h.add_theme_constant_override("separation", 8)
	for spec: Array in specs:
		var b := S.button(str(spec[0]), str(spec[1]), str(spec[2]), 11)
		b.size_flags_horizontal = Control.SIZE_SHRINK_END
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.custom_minimum_size = Vector2(ROW_BTN_W if specs.size() > 1 else 150.0, 36)
		b.pressed.connect(spec[3] as Callable)
		h.add_child(b)
		buttons.append(b)
	row.set_meta("buttons", buttons)
	var status := row.get_meta("status") as Label
	var dot := row.get_meta("dot") as ColorRect
	match section:
		"in":
			status.text = "quer ser seu amigo"
			dot.color = S.GOLD
		"out":
			status.text = "aguardando resposta"
			dot.color = S.INK_FAINT
		"bl":
			status.text = "bloqueado: não pede amizade nem vê seu perfil"
			dot.color = S.DANGER
	(row.get_meta("nick") as Label).text = nick
	return row


func _fill_friend(row: Control, f: Dictionary) -> void:
	var nick := str(f.get("nickname", ""))
	(row.get_meta("nick") as Label).text = nick
	S.set_pill(row.get_meta("pill") as Control, _unread(nick))
	(row.get_meta("trade") as Button).disabled = _trade_svc == null
	var status := row.get_meta("status") as Label
	status.text = _status_line(f)
	var color := _status_color(f)
	status.add_theme_color_override("font_color", color if color != S.INK_FAINT else S.INK_SOFT)
	(row.get_meta("dot") as ColorRect).color = color
	var dex := int(f.get("dex", 4))
	var shiny := bool(f.get("shiny", false))
	var skin := str(f.get("skin", "")) if f.get("skin") is String else ""
	var key := "%d|%s|%s" % [dex, shiny, skin]
	if str(row.get_meta("mon", "")) == key:
		return
	row.set_meta("mon", key)
	# Retrato parado (o quadro de frente recortado, como nos cartões do HUD): 100 linhas sem 100 animações.
	var pic := row.get_meta("sprite") as TextureRect
	var tex := HudKit.idle_portrait(dex, shiny, skin)
	pic.visible = tex != null
	if tex != null:
		pic.texture = tex
		# Escala em meios passos (até 2,5×): em 1× os Pokémon pequenos somem no retrato de 52 px.
		var used := tex.get_size()
		var room := AVATAR_BOX - 8.0
		var k := clampf(floorf(minf(room / used.x, room / used.y) * 2.0) * 0.5, 0.5, 2.5)
		pic.size = (used * k).round()
		pic.position = Vector2((AVATAR_BOX - pic.size.x) * 0.5, AVATAR_BOX - 4.0 - pic.size.y).round()
	var tint := _type_tint(dex)
	(((row.get_meta("portrait") as Panel).get_theme_stylebox("panel")) as StyleBoxFlat).border_color = tint.darkened(0.3)


func _type_tint(dex: int) -> Color:
	var types: Array = Stats.mon_of(dex).get("types", [])
	return Color(str(_type_colors.get(str(types[0]), "#8a6a3e"))) if not types.is_empty() else S.BORDER_MUTED


## "em partida · Pikachu", "no jogo" ou "visto há 3 h".
static func _status_line(f: Dictionary) -> String:
	var text := FriendsService.status_text(f)
	if bool(f.get("playing", false)):
		text += " · " + str(Stats.mon_of(int(f.get("dex", 4))).get("name", "#%d" % int(f.get("dex", 4))))
	return text


static func _status_color(f: Dictionary) -> Color:
	if bool(f.get("playing", false)):
		return S.PLAYING
	if bool(f.get("online", false)):
		return S.ONLINE
	return S.INK_FAINT


static func _is_on(f: Dictionary) -> bool:
	return bool(f.get("online", false)) or bool(f.get("playing", false))


## Online (ou em partida) primeiro; dentro de cada grupo, por apelido, para a lista não pular a cada consulta.
static func _sorted_friends(list: Array) -> Array:
	var out := list.filter(func(f: Variant) -> bool: return f is Dictionary)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if _is_on(a) != _is_on(b):
			return _is_on(a)
		return str(a.get("nickname", "")).to_lower() < str(b.get("nickname", "")).to_lower())
	return out


func _find_friend(nick: String) -> Dictionary:
	if _svc == null:
		return {}
	var low := nick.to_lower()
	for f: Variant in _svc.call("friends"):
		if f is Dictionary and str(f.get("nickname", "")).to_lower() == low:
			return f
	return {}


# ---------------------------------------------------------------- pintura

func _show_message(title: String, body: String, can_retry: bool) -> void:
	_msg_title.text = title
	_msg_body.text = body
	_retry.visible = can_retry


func _has_nickname() -> bool:
	if _profile_svc == null or (_profile_svc.get("profile") as Dictionary).is_empty():
		return true
	return bool(_profile_svc.call("has_nickname"))


func _set_notice(text: String, error: bool) -> void:
	if _notice == null:
		return
	_notice.text = text
	_notice.set_meta("error", error)
	_notice.set_meta("set", text != "")


func _paint_list() -> void:
	var friends := _sorted_friends(_svc.call("friends"))
	var incoming: Array = _svc.call("incoming")
	var outgoing: Array = _svc.call("outgoing")
	var blocked: Array = _svc.call("blocked")
	var online := friends.filter(func(f: Dictionary) -> bool: return _is_on(f)).size()
	_list_count.text = "%d / %d · %d no jogo" % [friends.size(), FRIEND_MAX, online]
	(_side_values["friends"] as Label).text = "%d / %d" % [friends.size(), FRIEND_MAX]
	(_side_values["online"] as Label).text = str(online)
	(_side_values["incoming"] as Label).text = str(incoming.size())
	var nick_ok := _has_nickname()
	_add_box.visible = nick_ok
	_no_nick_box.visible = not nick_ok
	var busy := bool(_svc.get("busy"))
	_refresh_btn.disabled = busy
	# Aviso: "enviando", o retorno da última ação (verde/vermelho) ou uma dica.
	if busy:
		_notice.set_meta("set", false)
		_notice.text = "Abrindo o perfil de %s..." % _opening if _opening != "" else "Enviando..."
		_notice.add_theme_color_override("font_color", S.INK_SOFT)
	elif bool(_notice.get_meta("set", false)):
		_notice.add_theme_color_override("font_color", S.DANGER if bool(_notice.get_meta("error", false)) else S.ONLINE)
	else:
		_notice.text = "Dica: peça ao seu amigo o apelido que aparece no perfil dele." if friends.is_empty() and incoming.is_empty() \
			else "Escolha um amigo para ver o perfil e a vitrine dele."
		_notice.add_theme_color_override("font_color", S.INK_SOFT)
	_sync_rows(friends, incoming, outgoing, blocked)


## Monta a ordem desejada, reaproveita as linhas que já existem e só cria/remove o que mudou.
func _sync_rows(friends: Array, incoming: Array, outgoing: Array, blocked: Array) -> void:
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_key := ""
	var focus_col := 0
	if focus != null and _rows_box.is_ancestor_of(focus):
		var row := focus
		while row.get_parent() != _rows_box:
			row = row.get_parent() as Control
		focus_key = str(row.get_meta("key", ""))
		focus_col = maxi(0, (row.get_meta("buttons", []) as Array).find(focus))
	var focus_at := _order.find(focus_key)
	var order: Array[String] = []
	var by_friend: Dictionary = {}
	if not incoming.is_empty():
		order.append("h:in")
		for n: Variant in incoming:
			order.append("in:" + str(n))
	order.append("h:fr")
	if friends.is_empty():
		order.append("e:fr")
	for f: Dictionary in friends:
		var k := "fr:" + str(f.get("nickname", ""))
		order.append(k)
		by_friend[k] = f
	if not outgoing.is_empty():
		order.append("h:out")
		for n: Variant in outgoing:
			order.append("out:" + str(n))
	if not blocked.is_empty():
		order.append("h:bl")
		for n: Variant in blocked:
			order.append("bl:" + str(n))
	# Sai o que não está mais na lista (antes de mexer no foco).
	for k: String in _rows.keys():
		if not order.has(k):
			var gone := _rows[k] as Control
			_rows.erase(k)
			_rows_box.remove_child(gone)
			gone.queue_free()
	for i in order.size():
		var k := order[i]
		var row := _rows.get(k) as Control
		if row == null:
			row = _make_row(k)
			_rows[k] = row
			_rows_box.add_child(row)
		_rows_box.move_child(row, i)
		if k.begins_with("fr:"):
			_fill_friend(row, by_friend[k])
		elif k.begins_with("h:"):
			(row as Label).text = _section_title(k, friends.size(), incoming.size(), outgoing.size(), blocked.size())
	_order = order
	_link_focus()
	# A linha focada sumiu (pedido aceito, amigo removido): o foco vai para a linha que ficou no lugar dela.
	if focus_key != "" and not _rows.has(focus_key) and is_visible_in_tree():
		var leads := _lead_rows()
		var target: Control = null
		for row: Control in leads:
			if _order.find(str(row.get_meta("key"))) >= focus_at:
				target = row
				break
		if target == null and not leads.is_empty():
			target = leads[-1]
		if target != null:
			var btns: Array = target.get_meta("buttons")
			(btns[mini(focus_col, btns.size() - 1)] as Control).grab_focus()
		else:
			var fallback := _default_focus()
			if fallback != null:
				fallback.grab_focus()


func _section_title(k: String, nf: int, ni: int, no: int, nb: int) -> String:
	match k:
		"h:in":
			return "PEDIDOS RECEBIDOS · %d" % ni
		"h:fr":
			return "AMIGOS · %d" % nf
		"h:out":
			return "PEDIDOS ENVIADOS · %d" % no
		"h:bl":
			return "BLOQUEADOS · %d" % nb
	return ""


func _make_row(k: String) -> Control:
	var at := k.find(":")
	var kind := k.substr(0, at)
	var nick := k.substr(at + 1)
	match kind:
		"h":
			return _section(k, "")
		"e":
			return _empty_note()
		"fr":
			return _friend_row(k, nick)
	return _action_row(k, nick, kind)


## Linhas com botões, na ordem da tela.
func _lead_rows() -> Array[Control]:
	var out: Array[Control] = []
	for k: String in _order:
		var row := _rows.get(k) as Control
		if row != null and row.has_meta("buttons"):
			out.append(row)
	return out


func _first_lead() -> Control:
	var rows := _lead_rows()
	return null if rows.is_empty() else (rows[0].get_meta("buttons") as Array)[0] as Control


## Vizinhos explícitos: cima/baixo de linha em linha (mesma coluna), esquerda/direita dentro da linha e, da primeira
## coluna, para o painel de adicionar.
func _link_focus() -> void:
	var rows := _lead_rows()
	var side: Control = _add_send if _add_box.visible else _go_profile
	for i in rows.size():
		var btns: Array = rows[i].get_meta("buttons")
		var above: Array = rows[i - 1].get_meta("buttons") if i > 0 else btns
		var below: Array = rows[i + 1].get_meta("buttons") if i + 1 < rows.size() else btns
		for j in btns.size():
			var b := btns[j] as Control
			b.focus_neighbor_top = b.get_path_to(above[mini(j, above.size() - 1)] as Control)
			b.focus_neighbor_bottom = b.get_path_to(below[mini(j, below.size() - 1)] as Control)
			b.focus_neighbor_left = b.get_path_to(btns[j - 1] as Control) if j > 0 else b.get_path_to(side)
			b.focus_neighbor_right = b.get_path_to(btns[j + 1] as Control) if j + 1 < btns.size() else b.get_path()
			b.focus_next = b.focus_neighbor_bottom
			b.focus_previous = b.focus_neighbor_top
	var first := _first_lead()
	for c: Control in [_add_field, _add_send, _go_profile, _refresh_btn]:
		c.focus_neighbor_right = c.get_path_to(first) if first != null else c.get_path()


func _paint_profile() -> void:
	var p := _view_profile
	var live := _find_friend(_view_nick)
	var presence: Dictionary = live if not live.is_empty() else p
	var nick := str(p.get("nickname", _view_nick))
	_card.paint(p, p.get("showcase", []) if p.get("showcase") is Array else [], int(p.get("dex", 4)),
		bool(p.get("shiny", false)), str(p.get("skin", "")) if p.get("skin") is String else "")
	_card.set_status(_status_line(presence), _status_color(presence) if _is_on(presence) else S.INK_SOFT)
	var hint := _card.showcase_hint
	var shown: Array = p.get("showcase", []) if p.get("showcase") is Array else []
	hint.add_theme_color_override("font_color", S.INK_SOFT)
	hint.text = "%s ainda não pôs cartas na vitrine." % nick if shown.is_empty() \
		else "Cartas que %s escolheu mostrar. O Pokémon é o parceiro atual." % nick
	_pv_remove.disabled = false
	_pv_block.disabled = false
	_pv_message.disabled = _chat_svc == null
	_pv_trade.disabled = _trade_svc == null
	S.set_pill(_pv_pill, _unread(_view_nick))
	_paint_wishes()


# ---------------------------------------------------------------- o que o amigo procura

func profile_mode() -> String:
	return _pv_mode


func _wishes_available() -> bool:
	return _trade_svc != null and bool(_trade_svc.call("is_online"))


## Pede a lista de desejos do amigo aberto (de novo a cada abertura do perfil, ou ao tentar de novo).
func _request_wishes() -> void:
	_wish_cards = []
	_wish_error = ""
	if not _wishes_available() or _view_nick == "":
		_wish_nick = ""
		_wish_state = ""
		return
	_wish_nick = _view_nick
	_wish_state = "loading"
	_trade_svc.call("request_friend_wishes", _view_nick)


## Vitrine ou Procura (pela aba, pelo teclado ou pelo controle). Procura com falha pede a lista de novo.
func set_profile_mode(mode: String) -> void:
	if _state != "profile" or (mode == "wishes" and not _wishes_available()):
		return
	if mode != _pv_mode:
		Sfx.ui(Sfx.SELECT)
	_pv_mode = mode
	if mode == "wishes" and (_wish_state == "error" or _wish_nick != _view_nick):
		_request_wishes()
	_paint_profile()


func _on_friend_wishes(nick: String, cards: Array) -> void:
	if nick != _wish_nick:
		return
	_wish_state = "ready"
	_wish_cards = cards.filter(func(c: Variant) -> bool: return c is String)
	if _state == "profile":
		_paint_profile()


func _on_trade_failed(message: String) -> void:
	if _wish_state != "loading" or _proposer.visible:
		return
	_wish_state = "error"
	_wish_error = message
	if _state == "profile":
		_paint_profile()


## Cópias que posso dar de uma carta: tenho 2 ou mais e não estão reservadas numa proposta aberta.
func _spare_copies(card_id: String) -> int:
	var save := get_node_or_null("/root/SaveGame")
	var data: Variant = save.call("data") if save != null else {}
	if not data is Dictionary:
		return 0
	var count := TcgCollection.card_count(data, card_id)
	var locked := int(_trade_svc.call("locked_count", card_id)) if _trade_svc != null else 0
	return count if count - locked >= 2 else 0


func _paint_wishes() -> void:
	var on := _wishes_available()
	_pv_tab_show.visible = on
	_pv_tab_wish.visible = on
	_card.showcase_count.visible = not on
	_pv_trade.focus_neighbor_top = _pv_trade.get_path_to(_pv_tab_show) if on else _pv_trade.get_path()
	_pv_message.focus_neighbor_top = _pv_message.get_path_to(_pv_tab_wish) if on else _pv_message.get_path()
	if not on:
		_pv_mode = "showcase"
	var wishes := _pv_mode == "wishes"
	_card.set_slots_visible(not wishes)
	_wish_view.visible = wishes
	_card.showcase_head.text = "PROCURA" if wishes else "VITRINE"
	if wishes:
		S.gold(_pv_tab_wish, 11)
		S.leather(_pv_tab_show, 11)
	else:
		S.gold(_pv_tab_show, 11)
		S.leather(_pv_tab_wish, 11)
	var spares: Array = []
	var others: Array = []
	for cid: String in _wish_cards:
		(spares if _spare_copies(cid) > 0 else others).append(cid)
	var ready := _wish_state == "ready" and _wish_nick == _view_nick
	_pv_tab_wish.text = "Procura · %d" % _wish_cards.size() if ready else "Procura"
	S.set_pill(_pv_wish_pill, spares.size() if ready else 0)
	if not wishes:
		return
	var nick := str(_view_profile.get("nickname", _view_nick))
	var key := "%s|%s|%s" % [_wish_state, ",".join(spares), ",".join(others)]
	if str(_wish_grid.get_meta("key", "")) != key:
		_wish_grid.set_meta("key", key)
		for c: Node in _wish_grid.get_children():
			_wish_grid.remove_child(c)
			c.queue_free()
		if ready:
			for cid: String in spares + others:
				_wish_grid.add_child(_wish_cell(cid))
	var hint := _card.showcase_hint
	match _wish_state:
		"loading":
			_wish_note.text = "Buscando o que %s procura..." % nick
		"error":
			_wish_note.text = "%s\nEscolha Procura de novo para tentar outra vez." % _wish_error
		_:
			_wish_note.text = "%s ainda não marcou cartas como desejadas." % nick if _wish_cards.is_empty() else ""
	_wish_note.visible = _wish_note.text != ""
	_wish_note.add_theme_color_override("font_color", S.DANGER if _wish_state == "error" else S.INK_SOFT)
	hint.add_theme_color_override("font_color", S.INK_SOFT)
	if not ready or _wish_cards.is_empty():
		hint.text = "Cartas que %s marcou como desejadas." % nick
	elif spares.size() == 1:
		hint.text = "Em dourado: 1 que você tem repetida para trocar."
		hint.add_theme_color_override("font_color", S.GOLD)
	elif spares.size() > 1:
		hint.text = "Em dourado: %d que você tem repetidas para trocar." % spares.size()
		hint.add_theme_color_override("font_color", S.GOLD)
	else:
		hint.text = "Nenhuma delas está repetida e livre no seu álbum."


## Uma carta procurada: miniatura e nome; em dourado, com "xN", se eu tenho repetidas livres dela.
func _wish_cell(card_id: String) -> Control:
	var cd := TcgCollection.card_by_id(card_id)
	var spare := _spare_copies(card_id)
	var cell := Panel.new()
	cell.name = "Procura_" + card_id
	cell.custom_minimum_size = WISH_CELL
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	cell.tooltip_text = str(cd.get("name", card_id)) + (" · você tem %d" % spare if spare > 0 else "")
	cell.add_theme_stylebox_override("panel", UiStyle.box(Color("2a1f0f") if spare > 0 else S.POCKET_EMPTY,
		S.GOLD if spare > 0 else S.BORDER_MUTED, 2, 0))
	var pic := TextureRect.new()
	pic.position = Vector2((WISH_CELL.x - WISH_THUMB.x) * 0.5, 5)
	pic.size = WISH_THUMB
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := TcgArt.load_card_texture(str(cd.get("image", ""))) if not cd.is_empty() else null
	pic.texture = tex if tex != null else TcgArt.card_back()
	cell.add_child(pic)
	var name_lbl := UiStyle.label(str(cd.get("name", card_id)), UiStyle.bold, 9, S.GOLD if spare > 0 else S.INK_SOFT)
	name_lbl.name = "Nome"
	name_lbl.position = Vector2(4, WISH_THUMB.y + 8)
	name_lbl.size = Vector2(WISH_CELL.x - 8, 14)
	name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cell.add_child(name_lbl)
	if spare > 0:
		var badge := PanelContainer.new()
		badge.name = "Repetida"
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := UiStyle.box(S.LEATHER_DARK, S.GOLD, 1, 0).duplicate() as StyleBoxFlat
		box.content_margin_left = 4
		box.content_margin_right = 4
		box.content_margin_top = 1
		box.content_margin_bottom = 1
		badge.add_theme_stylebox_override("panel", box)
		badge.add_child(UiStyle.label("x%d" % spare, UiStyle.bold, 9, S.GOLD))
		badge.position = Vector2(WISH_CELL.x - 30, 4)
		cell.add_child(badge)
	return cell


# ---------------------------------------------------------------- ações

func _on_retry() -> void:
	if _svc == null:
		return
	Sfx.ui(Sfx.CONFIRM)
	_load_error = ""
	_svc.call("refresh")
	repaint()


func _on_send() -> void:
	if _svc == null or _state != "list":
		return
	var nick := _add_field.text.strip_edges()
	if nick.is_empty():
		_add_result.text = "Digite o apelido de quem você quer adicionar."
		_add_result.add_theme_color_override("font_color", S.DANGER_SOFT)
		_add_field.grab_focus()
		return
	if bool(_svc.get("busy")):
		return
	Sfx.ui(Sfx.CONFIRM)
	_add_result.text = "Enviando pedido para %s..." % nick
	_add_result.add_theme_color_override("font_color", S.INK_SOFT)
	_doing = {"rpc": "friend_request", "nick": nick, "kind": "request"}
	_svc.call("request", nick)


func _do(rpc: String, nick: String, kind: String) -> void:
	if _svc == null or bool(_svc.get("busy")):
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_doing = {"rpc": rpc, "nick": nick, "kind": kind}
	match rpc:
		"friend_accept":
			_svc.call("accept", nick)
		"friend_remove":
			_svc.call("remove", nick)
		"block":
			_svc.call("block", nick)
		"unblock":
			_svc.call("unblock", nick)


func _open_friend(nick: String) -> void:
	if _svc == null or bool(_svc.get("busy")):
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_opening = nick
	_svc.call("open_profile", nick)
	if _opening != "":
		repaint()


## Abre a proposta de troca com um amigo (da linha ou do perfil); `from` recebe o foco ao fechar.
func open_trade(nick: String, from: Control = null) -> void:
	if _trade_svc == null or nick == "" or not bool(_trade_svc.call("is_online")) or is_modal():
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_trade_from = from
	_proposer.open(nick)
	changed.emit()


func _on_trade_closed() -> void:
	_return_from_trade()


func _on_trade_sent(nick: String) -> void:
	Sfx.ui(Sfx.CONFIRM)
	var text := "Proposta enviada para %s. Ela vale 24 h; acompanhe na aba Trocas." % nick
	if _state != "profile":
		_set_notice(text, false)
	repaint()
	if _state == "profile":
		_card.showcase_hint.text = text
		_card.showcase_hint.add_theme_color_override("font_color", S.ONLINE)
	_return_from_trade()


func _return_from_trade() -> void:
	var target := _trade_from
	_trade_from = null
	repaint()
	if not is_visible_in_tree():
		return
	if is_instance_valid(target) and target.is_visible_in_tree():
		_grab.call_deferred(target)
	else:
		focus_default()


## Abre a conversa com um amigo (da linha ou do perfil). Sem o serviço do chat ou sem sessão, não faz nada.
func open_chat(nick: String) -> void:
	if _chat_svc == null or nick == "" or not bool(_chat_svc.call("is_online")) or is_modal():
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_chat_nick = nick
	_chat_svc.call("open", nick)
	var f := _find_friend(nick)
	_chat.open(nick, f, _status_line(f) if not f.is_empty() else "", _status_color(f))
	repaint()


## Fecha a conversa no serviço (a consulta de 3 s para) ao sair dela, trocar de aba, fechar a tela ou sair da cena.
func leave_chat() -> void:
	if _chat_nick == "":
		return
	_chat_nick = ""
	if _chat_svc != null and is_instance_valid(_chat_svc):
		# Um envio que falhou e ficou para trás não trava a próxima conversa.
		if bool((_chat_svc.get("pending") as Dictionary).get("failed", false)):
			_chat_svc.call("discard")
		_chat_svc.call("close")
	if _chat != null:
		_chat.reset()


## Volta da conversa para onde veio (perfil do amigo ou lista), com o foco no botão Mensagem.
func _leave_chat_to(message: String, error := false) -> void:
	var nick := _chat_nick
	leave_chat()
	_set_notice(message, error)
	repaint()
	if not is_visible_in_tree():
		return
	if _state == "profile":
		_grab.call_deferred(_pv_message)
		return
	var row := _rows.get("fr:" + nick) as Control
	if row != null and _state == "list":
		_grab.call_deferred((row.get_meta("buttons") as Array)[1] as Control)
	else:
		focus_default()


## Não lidas de um amigo para o selo do botão Mensagem; silenciado não conta.
func _unread(nick: String) -> int:
	if _chat_svc == null or nick == "" or bool(_chat_svc.call("is_muted", nick)):
		return 0
	return int(_chat_svc.call("unread_count", nick))


func _on_chat_updated() -> void:
	if not _built:
		return
	if _state == "chat" and str(_chat_svc.get("peer")) != _chat_nick:
		# O serviço fechou a conversa (a amizade acabou): volta à lista com o aviso.
		var lost := bool(_chat_svc.call("is_online"))
		_view_nick = ""
		_view_profile = {}
		_leave_chat_to(FriendsService.MESSAGES.not_friend if lost else "", lost)
		return
	if _state == "list":
		for k: String in _rows.keys():
			if k.begins_with("fr:"):
				S.set_pill((_rows[k] as Control).get_meta("pill") as Control, _unread(k.substr(3)))
	elif _state == "profile":
		S.set_pill(_pv_pill, _unread(_view_nick))
	changed.emit()


func _leave_profile(message: String, error := false) -> void:
	var nick := _view_nick
	_view_nick = ""
	_view_profile = {}
	_pv_mode = "showcase"
	_wish_nick = ""
	_wish_state = ""
	_set_notice(message, error)
	repaint()
	# O foco volta para a linha do amigo, se ela ainda existe.
	var row := _rows.get("fr:" + nick) as Control
	if row != null and is_visible_in_tree():
		row.grab_focus.call_deferred()
	else:
		focus_default()


## Confirmação de remover/bloquear: foco inicial em Cancelar.
func _ask(kind: String, nick: String, from: String) -> void:
	if nick == "" or _svc == null or bool(_svc.get("busy")):
		return
	Sfx.ui(Sfx.SELECT)
	_confirm_kind = kind
	_confirm_nick = nick
	_confirm_from = from
	_sending = false
	if kind == "remove":
		_confirm_title.text = "Remover dos amigos?"
		_confirm_body.text = "Vocês deixam de ver o perfil, a vitrine e a presença um do outro. Para voltar, um dos dois precisa pedir amizade de novo."
		_confirm_ok.text = "Remover"
	else:
		_confirm_title.text = "Bloquear este jogador?"
		_confirm_body.text = "Ele sai da sua lista (amigo ou pedido) e não consegue mais pedir amizade nem ver o seu perfil. Para desfazer, use Desbloquear no fim da lista de amigos."
		_confirm_ok.text = "Bloquear"
	_confirm_name.text = nick
	_confirm_ok.disabled = false
	_confirm_cancel.disabled = false
	_confirm.visible = true
	_confirm_cancel.grab_focus.call_deferred()
	changed.emit()


func _close_confirm() -> void:
	if _confirm == null:
		return
	var was := _confirm.visible
	_confirm.visible = false
	_confirm_kind = ""
	_confirm_nick = ""
	_confirm_from = ""
	_sending = false
	if was:
		changed.emit()


func _on_confirm() -> void:
	if not is_modal() or _sending or _svc == null or bool(_svc.get("busy")):
		return
	Sfx.ui(Sfx.CONFIRM)
	_sending = true
	_confirm_ok.disabled = true
	_confirm_cancel.disabled = true
	_confirm_body.text = "Enviando..."
	var nick := _confirm_nick
	var kind := _confirm_kind
	_doing = {"rpc": "friend_remove" if kind == "remove" else "block", "nick": nick, "kind": kind}
	if kind == "remove":
		_svc.call("remove", nick)
	else:
		_svc.call("block", nick)


## O LineEdit usaria cima/baixo para o cursor e Esc para parar de editar: baixo sai para Enviar, e Esc/B fecha a tela
## como em qualquer outro ponto, para o teclado e o controle nunca ficarem presos no campo.
func _on_field_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_down"):
		_add_send.grab_focus()
	elif event.is_action_pressed("ui_cancel"):
		close_requested.emit()
	else:
		return
	_add_field.accept_event()
