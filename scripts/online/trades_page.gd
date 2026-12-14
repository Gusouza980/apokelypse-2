extends Control

## Aba Trocas da tela Social (plano 2026-12-13-online-trades): propostas recebidas (aceitar, com confirmação, ou
## recusar), enviadas (cancelar, com o prazo restante) e o histórico; ao lado, o contador do dia e as regras. Os dados
## vêm do autoload OnlineTrades (trade_service.gd), entregue por social_ui.gd em `set_service`. As linhas são
## reaproveitadas por chave a cada atualização (consulta de 30 s com a aba aberta): o foco e a rolagem não se perdem.
## Sugestões (plano 2026-12-13-online-wishlist): depois das recebidas, um bloco por amigo com o que cada lado tem para
## o outro; "Propor" abre a proposta (trade_proposer.gd, por cima desta aba) já com as cartas sugeridas.

## Esc/B fora da confirmação, ou "Voltar ao acampamento": a tela Social fecha.
signal close_requested
## "Propor troca": a tela Social abre a aba Amigos.
signal friends_tab_requested
## O estado mudou (a tela Social atualiza o rodapé e o selo da aba).
signal changed

const S := preload("res://scripts/online/social_style.gd")
const Review := preload("res://scripts/online/trade_review.gd")
const ChatPage := preload("res://scripts/online/chat_page.gd")
const TradeProposer := preload("res://scripts/online/trade_proposer.gd")

const BODY := Rect2(24, 84, 1008, 584)
const SIDE := Rect2(24, 84, 330, 584)
const LIST := Rect2(368, 84, 664, 584)
const SCROLL := Rect2(16, 88, 632, 482)
const ROW_H := 80.0
const SUGGEST_H := 96.0
const THUMB := Vector2(46, 64)
const ROW_BTN_W := 98.0

var _svc: Node
var _built := false
## offline, loading ou list.
var _state := ""
## Ação em andamento: {kind: accept/decline/cancel, id, nick}.
var _doing: Dictionary = {}
var _accept_id := 0
var _sending := false
var _clock := 0.0

var _message: Control
var _msg_title: Label
var _msg_body: Label
var _retry: Button
var _msg_back: Button

var _list_view: Control
var _side_values: Dictionary = {}
var _propose: Button
var _refresh_btn: Button
var _notice: Label
var _scroll: ScrollContainer
var _rows_box: VBoxContainer
var _rows: Dictionary = {}
var _order: Array[String] = []
var _review: Review
var _proposer: TradeProposer
## Botão "Propor" que abriu a proposta (o foco volta para ele).
var _trade_from: Control


func _ready() -> void:
	_ensure_built()
	get_viewport().gui_focus_changed.connect(_on_focus_changed)


func set_service(service: Node) -> void:
	if _svc == service:
		return
	if _svc != null:
		_svc.disconnect("updated", _on_updated)
		_svc.disconnect("failed", _on_failed)
		_svc.disconnect("completed", _on_completed)
	_svc = service
	if _svc != null:
		_svc.connect("updated", _on_updated)
		_svc.connect("failed", _on_failed)
		_svc.connect("completed", _on_completed)
	if _built:
		_proposer.close()
		_proposer.set_service(service)
		repaint()


func service() -> Node:
	return _svc


func state() -> String:
	return _state


func is_modal() -> bool:
	return (_review != null and _review.visible) or (_proposer != null and _proposer.visible)


func review() -> Review:
	return _review


func proposer() -> TradeProposer:
	return _proposer


## Pede as sugestões de troca (a tela Social chama ao mostrar a aba; Atualizar também).
func request_suggestions() -> void:
	if _svc != null and bool(_svc.call("is_online")):
		_svc.call("request_suggestions")


## Ao abrir a aba: fecha a confirmação e limpa avisos antigos.
func open() -> void:
	_ensure_built()
	_close_review()
	_proposer.close()
	_set_notice("", false)
	repaint()


## Esc/B: fecha a confirmação; senão a tela Social fecha. Devolve true se tratou aqui.
func back() -> bool:
	if _proposer.visible:
		return _proposer.back()
	if is_modal():
		if not _sending:
			Sfx.ui(Sfx.BACK)
			_close_review()
			focus_default()
		return true
	return false


func advance(delta: float) -> void:
	_review.advance(delta)
	_proposer.advance(delta)
	_clock += delta
	if _clock >= 1.0:
		_clock = 0.0
		if _state == "list":
			_paint_deadlines()


func focus_default() -> void:
	if not is_inside_tree():
		return
	var target := _default_focus()
	if target != null:
		_grab.call_deferred(target)


func _grab(c: Control) -> void:
	if is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


func hint_text() -> String:
	if _proposer.visible:
		return _proposer.hint_text()
	if is_modal():
		return "[Setas] Escolher   [Enter] Confirmar   [Esc] Cancelar"
	if _state == "list":
		return "[Setas] Escolher   [Enter] Confirmar   [Esc] Acampamento   [Q/E · LB/RB] Abas"
	return "[Enter] Confirmar   [Esc] Acampamento   [Q/E · LB/RB] Abas"


## A rolagem acompanha o foco com folga (o anel de foco não é cortado).
func _on_focus_changed(c: Control) -> void:
	if c == null or not is_visible_in_tree() or not _rows_box.is_ancestor_of(c):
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


# ---------------------------------------------------------------- estado

func _resolve() -> String:
	if _svc == null or not bool(_svc.call("is_online")):
		return "offline"
	if not bool(_svc.get("loaded")):
		return "loading"
	return "list"


func repaint() -> void:
	if not _built:
		return
	var was := _state
	_state = _resolve()
	if _state != "list":
		_close_review()
		_proposer.close()
	_message.visible = _state != "list"
	_list_view.visible = _state == "list"
	match _state:
		"offline":
			_show_message("Sem conta conectada", "As trocas precisam da sua conta online. Entre com seu e-mail ao abrir o jogo.", false)
		"loading":
			_show_message("Carregando trocas", "Buscando suas propostas no servidor...", true)
		"list":
			_paint_list()
	if is_modal():
		_paint_review_lock()
	if _state != was and is_visible_in_tree():
		focus_default()
	changed.emit()


func _default_focus() -> Control:
	if _proposer.visible:
		return _proposer.default_focus()
	if is_modal():
		return _review.cancel_button
	match _state:
		"offline":
			return _msg_back
		"loading":
			return _retry
		"list":
			var first := _first_lead()
			return first if first != null else _propose
	return null


func _on_updated() -> void:
	if not _built:
		return
	if not _doing.is_empty():
		var t := _find(int(_doing.id))
		if t.is_empty() or t.status != "open":
			var nick := str(_doing.nick)
			match str(_doing.kind):
				"decline":
					_set_notice("Proposta de %s recusada." % nick, false)
				"cancel":
					_set_notice("Proposta para %s cancelada. A sua carta voltou a ficar livre." % nick, false)
				"accept":
					_set_notice("Troca com %s concluída! A carta nova já está no álbum." % nick, false)
			_doing = {}
	repaint()


func _on_failed(message: String) -> void:
	if not _built:
		return
	var was_doing := not _doing.is_empty()
	_doing = {}
	if _sending:
		_sending = false
		if is_modal():
			_review.set_status(message, true)
			_paint_review_lock()
	elif was_doing:
		_set_notice(message, true)
	repaint()


func _on_completed(trade: Dictionary) -> void:
	if int(trade.get("id", 0)) == _accept_id and is_modal():
		_sending = false
		_close_review()
		focus_default()


func _find(id: int) -> Dictionary:
	if _svc == null:
		return {}
	for t: Dictionary in _svc.get("trades"):
		if int(t.id) == id:
			return t
	return {}


# ---------------------------------------------------------------- construção

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_message()
	_list_view = Control.new()
	_list_view.name = "ListaTrocas"
	_list_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_list_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_list_view)
	_build_side()
	_build_list()
	_review = Review.new()
	add_child(_review)
	_review.build("ConfirmarAceite", false)
	_review.confirmed.connect(_on_accept_confirm)
	_review.canceled.connect(func() -> void:
		_close_review()
		focus_default())
	_proposer = TradeProposer.new()
	add_child(_proposer)
	_proposer.build()
	_proposer.set_service(_svc)
	_proposer.changed.connect(func() -> void: changed.emit())
	_proposer.closed.connect(_on_proposer_closed)
	_proposer.sent.connect(_on_proposer_sent)
	repaint()


func _build_message() -> void:
	var col := S.card(self, "MensagemTrocas", BODY)
	_message = col.get_parent().get_parent() as Control
	_msg_title = UiStyle.label("", UiStyle.bold, 18, S.GOLD)
	col.add_child(_msg_title)
	_msg_body = UiStyle.label("", UiStyle.regular, 13, S.INK, true)
	_msg_body.name = "TextoTrocas"
	col.add_child(_msg_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_retry = S.button("TentarTrocas", "Tentar de novo", "gold")
	_retry.pressed.connect(_on_refresh)
	row.add_child(_retry)
	_msg_back = S.button("VoltarTrocas", "Voltar ao acampamento")
	_msg_back.pressed.connect(func() -> void: close_requested.emit())
	row.add_child(_msg_back)


func _build_side() -> void:
	var side := S.panel("ResumoTrocas", SIDE)
	_list_view.add_child(side)
	var w := SIDE.size.x - 32.0
	var head := UiStyle.label("TROCAS", UiStyle.bold, 16, S.GOLD)
	head.position = Vector2(16, 16)
	side.add_child(head)
	var y := 48.0
	for row: Array in [["today", "Trocas hoje", "zera à 0 h (Brasília)"],
			["sent", "Enviadas", "propostas abertas suas"], ["incoming", "Recebidas", "esperando sua resposta"]]:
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
		s.size = Vector2(w - 110, 16)
		s.clip_text = true
		s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		cell.add_child(s)
		var v := UiStyle.label("", UiStyle.bold, 16, S.GOLD)
		v.name = "Resumo_" + str(row[0])
		v.position = Vector2(w - 92, 13)
		v.size = Vector2(80, 24)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		cell.add_child(v)
		_side_values[str(row[0])] = v
		y += 58.0
	var rules := UiStyle.label("Uma carta por outra, só entre cópias repetidas: a última cópia de cada carta fica com o dono. "
		+ "Vale entre amigos há 24 h ou mais. A proposta expira em 24 h e, até lá, a carta oferecida fica reservada. "
		+ "Com esta aba aberta, a lista se atualiza a cada 30 s.",
		UiStyle.regular, 11, S.INK_SOFT, true)
	rules.name = "Regras"
	rules.position = Vector2(16, y + 4)
	rules.size = Vector2(w, 110)
	side.add_child(rules)
	_propose = S.button("ProporTroca", "Propor troca a um amigo", "gold", 12)
	_propose.position = Vector2(16, 478)
	_propose.size = Vector2(w, 40)
	_propose.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		friends_tab_requested.emit())
	side.add_child(_propose)
	_refresh_btn = S.button("AtualizarTrocas", "Atualizar")
	_refresh_btn.position = Vector2(16, 526)
	_refresh_btn.size = Vector2(w, 38)
	_refresh_btn.pressed.connect(_on_refresh)
	side.add_child(_refresh_btn)
	_propose.focus_neighbor_top = _propose.get_path()
	_propose.focus_neighbor_bottom = _propose.get_path_to(_refresh_btn)
	_refresh_btn.focus_neighbor_top = _refresh_btn.get_path_to(_propose)
	_refresh_btn.focus_neighbor_bottom = _refresh_btn.get_path()
	for c: Control in [_propose, _refresh_btn]:
		c.focus_neighbor_left = c.get_path()


func _build_list() -> void:
	var panel := S.panel("Propostas", LIST)
	_list_view.add_child(panel)
	var head := UiStyle.label("PROPOSTAS", UiStyle.bold, 16, S.GOLD)
	head.position = Vector2(22, 16)
	panel.add_child(head)
	var nbox_panel := PanelContainer.new()
	nbox_panel.name = "AvisoTrocas"
	nbox_panel.position = Vector2(16, 44)
	nbox_panel.size = Vector2(LIST.size.x - 32, 36)
	nbox_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nbox := UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	nbox.content_margin_left = 12
	nbox.content_margin_right = 12
	nbox_panel.add_theme_stylebox_override("panel", nbox)
	panel.add_child(nbox_panel)
	# Duas linhas de 11 px cabem na caixa: o aviso quebra a linha em vez de ser cortado com "...".
	_notice = UiStyle.label("", UiStyle.bold, 11, S.INK_SOFT, true)
	_notice.name = "TextoAvisoTrocas"
	_notice.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_notice.max_lines_visible = 2
	nbox_panel.add_child(_notice)
	_scroll = ScrollContainer.new()
	_scroll.name = "RolagemTrocas"
	_scroll.position = SCROLL.position
	_scroll.size = SCROLL.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var track := UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	track.content_margin_left = 6
	track.content_margin_right = 6
	var bar := _scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("scroll_focus", track)
	bar.add_theme_stylebox_override("grabber", UiStyle.box(S.BORDER_WOOD, S.BORDER_WOOD, 0, 0))
	bar.add_theme_stylebox_override("grabber_highlight", UiStyle.box(S.GOLD, S.GOLD, 0, 0))
	bar.add_theme_stylebox_override("grabber_pressed", UiStyle.box(S.GOLD, S.GOLD, 0, 0))
	panel.add_child(_scroll)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_top", "margin_bottom"]:
		pad.add_theme_constant_override(side, 4)
	pad.add_theme_constant_override("margin_right", 8)
	_scroll.add_child(pad)
	_rows_box = VBoxContainer.new()
	_rows_box.name = "LinhasTrocas"
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 6)
	pad.add_child(_rows_box)


# ---------------------------------------------------------------- linhas

func _section(title: String) -> Label:
	var l := UiStyle.label(title, UiStyle.bold, 12, S.GOLD)
	l.custom_minimum_size = Vector2(0, 26)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


func _empty_note(text: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(S.POCKET_EMPTY, S.BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(12)
	p.add_theme_stylebox_override("panel", box)
	var l := UiStyle.label(text, UiStyle.regular, 12, S.INK_SOFT, true)
	l.custom_minimum_size = Vector2(560, 0)
	p.add_child(l)
	p.set_meta("label", l)
	return p


func _thumb(card_id: String) -> TextureRect:
	var cd := TcgCollection.card_by_id(card_id)
	var pic := TextureRect.new()
	pic.custom_minimum_size = THUMB
	pic.size = THUMB
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := TcgArt.load_card_texture(str(cd.get("image", ""))) if not cd.is_empty() else null
	pic.texture = tex if tex != null else TcgArt.card_back()
	return pic


static func _copy_line(prefix: String, copy: Dictionary) -> String:
	var cd := TcgCollection.card_by_id(str(copy.get("card_id", "")))
	var text := "%s %s · nº %s" % [prefix, str(cd.get("name", copy.get("card_id", ""))), UiStyle.thousands(int(copy.get("serial_no", 0)))]
	if bool(copy.get("beta", false)):
		text += " · Beta"
	return text


## Linha de uma proposta. `kind`: rc (recebida), sn (enviada) ou hi (histórico, só a linha recebe foco).
func _trade_row(key: String, t: Dictionary, kind: String) -> Control:
	var row: Control
	if kind == "hi":
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.add_theme_stylebox_override("normal", UiStyle.box(S.LEATHER_DARK, S.BORDER_MUTED, 2, 0))
		b.add_theme_stylebox_override("hover", UiStyle.box(Color("2e2116"), S.BORDER_WOOD, 2, 0))
		b.add_theme_stylebox_override("pressed", UiStyle.box(Color("2e2116"), S.BORDER_WOOD, 2, 0))
		b.add_theme_stylebox_override("focus", S.ring())
		row = b
	else:
		var p := Panel.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_theme_stylebox_override("panel", UiStyle.box(Color("1f160f") if kind == "rc" else S.LEATHER_DARK,
			S.GOLD.darkened(0.45) if kind == "rc" else S.BORDER_MUTED, 2, 0))
		row = p
	row.name = {"rc": "Recebida_", "sn": "Enviada_", "hi": "Historico_"}[kind] + str(int(t.id))
	row.custom_minimum_size = Vector2(0, ROW_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.set_meta("key", key)
	row.set_meta("id", int(t.id))
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(side, 7)
	row.add_child(m)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 10)
	m.add_child(h)
	var pair := HBoxContainer.new()
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_theme_constant_override("separation", 2)
	pair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pair)
	pair.add_child(_thumb(str(t["give"].card_id)))
	var arrow := Review.Arrows.new()
	arrow.custom_minimum_size = Vector2(22, THUMB.y)
	pair.add_child(arrow)
	pair.add_child(_thumb(str(t["get"].card_id)))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 1)
	h.add_child(texts)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	texts.add_child(top)
	# Apelido do servidor: Label comum, nunca BBCode.
	var nick := UiStyle.label(str(t.nickname), S.name_font(), 15, S.INK)
	nick.name = "Apelido"
	nick.clip_text = true
	nick.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nick.custom_minimum_size = Vector2(60, 0)
	nick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(nick)
	# Prazo (ou como terminou) logo abaixo das cartas, para o apelido ter a linha inteira.
	var when := UiStyle.label("", UiStyle.bold, 10, S.PLAYING)
	when.name = "Prazo"
	when.clip_text = true
	when.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	when.custom_minimum_size = Vector2(60, 0)
	row.set_meta("when", when)
	for pair_line: Array in [["Da", "Dá:", t["give"]], ["Recebe", "Recebe:", t["get"]]]:
		var l := UiStyle.label(_copy_line(str(pair_line[1]), pair_line[2] as Dictionary), UiStyle.regular, 11,
			S.INK if pair_line[0] == "Recebe" else S.INK_SOFT)
		l.name = "Linha" + str(pair_line[0])
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.custom_minimum_size = Vector2(60, 0)
		texts.add_child(l)
	texts.add_child(when)
	var buttons: Array = []
	var id := int(t.id)
	var who := str(t.nickname)
	match kind:
		"rc":
			var ok := S.button("Aceitar", "Aceitar", "gold", 11)
			ok.pressed.connect(func() -> void: _ask_accept(id))
			var no := S.button("Recusar", "Recusar", "danger", 11)
			no.pressed.connect(func() -> void: _act("decline", id, who))
			buttons = [ok, no]
		"sn":
			var cancel := S.button("Cancelar", "Cancelar", "leather", 11)
			cancel.pressed.connect(func() -> void: _act("cancel", id, who))
			buttons = [cancel]
		"hi":
			buttons = [row]
	for b: Variant in buttons:
		if b == row:
			continue
		var btn := b as Button
		btn.size_flags_horizontal = Control.SIZE_SHRINK_END
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.custom_minimum_size = Vector2(ROW_BTN_W, 36)
		h.add_child(btn)
	row.set_meta("buttons", buttons)
	row.set_meta("trade", t)
	return row


func _status_text(t: Dictionary, now: int) -> Array:
	match str(t.status):
		"open":
			var left := int(t.expires_at) - now
			if left <= 0:
				return ["Expirando...", S.DANGER_SOFT]
			var hours := left / 3600
			var mins := (left % 3600) / 60
			var text := "Expira em %d h %02d min" % [hours, mins] if hours > 0 else "Expira em %d min" % maxi(1, mins)
			return [text, S.DANGER_SOFT if left < 3600 else S.PLAYING]
		"done":
			return ["Concluída " + ChatPage.time_text(int(t.closed_at), now), S.ONLINE]
		"declined":
			return [("Recusada " if bool(t.sent) else "Você recusou ") + ChatPage.time_text(int(t.closed_at), now), S.INK_SOFT]
		"cancelled":
			return [("Você cancelou " if bool(t.sent) else "Cancelada ") + ChatPage.time_text(int(t.closed_at), now), S.INK_SOFT]
		"expired":
			return ["Expirou " + ChatPage.time_text(int(t.closed_at), now), S.INK_SOFT]
	return [str(t.status), S.INK_SOFT]


func _paint_deadlines() -> void:
	var now := int(Time.get_unix_time_from_system())
	for k: String in _rows.keys():
		var row := _rows[k] as Control
		if not row.has_meta("when"):
			continue
		var t: Dictionary = row.get_meta("trade")
		var st := _status_text(t, now)
		var when := row.get_meta("when") as Label
		when.text = str(st[0])
		when.add_theme_color_override("font_color", st[1] as Color)
		if k.begins_with("rc:"):
			((row.get_meta("buttons") as Array)[0] as Button).disabled = _locked() or int(t.expires_at) <= now


# ---------------------------------------------------------------- sugestões

func _suggestions() -> Array:
	if _svc == null or not bool(_svc.get("suggestions_loaded")):
		return []
	return (_svc.get("suggestions") as Array).filter(func(sg: Variant) -> bool: return sg is Dictionary)


## Carregando, sem sugestões (explica como marcar desejos) ou sem resposta do servidor.
func _suggestion_note() -> String:
	if _svc != null and not bool(_svc.get("suggestions_loaded")):
		if bool(_svc.call("busy")):
			return "Buscando trocas possíveis com seus amigos..."
		return "Não foi possível buscar as sugestões agora. Use Atualizar para tentar de novo."
	return "Nenhuma troca sugerida agora. No Álbum TCG, escolha uma carta que você não tem e use Desejar [H]: quando um " \
		+ "amigo tiver uma repetida dela, ou quiser uma das suas, a troca aparece aqui."


## "Ana tem 4 cartas que você deseja; você tem 7 repetidas que faltam para ele." (com singular e lados vazios).
static func suggestion_text(sg: Dictionary) -> String:
	var nick := str(sg.get("nickname", ""))
	var n_get := (sg.get("get", []) as Array).size()
	var n_give := (sg.get("give", []) as Array).size()
	var first := "%s não tem repetidas que você deseja" % nick
	if n_get == 1:
		first = "%s tem 1 carta que você deseja" % nick
	elif n_get > 1:
		first = "%s tem %d cartas que você deseja" % [nick, n_get]
	var second := "você não tem repetidas que faltam para ele"
	if n_give == 1:
		second = "você tem 1 repetida que falta para ele"
	elif n_give > 1:
		second = "você tem %d repetidas que faltam para ele" % n_give
	return "%s; %s." % [first, second]


## Quantas das minhas repetidas estão na lista de desejos do amigo.
static func wished_text(sg: Dictionary) -> String:
	var n := 0
	for g: Variant in sg.get("give", []):
		if g is Dictionary and bool(g.get("wished", false)):
			n += 1
	if n == 0:
		return ""
	return "Uma delas está na lista de desejos dele." if n == 1 else "%d delas estão na lista de desejos dele." % n


static func _first_give(sg: Dictionary) -> String:
	var give: Array = sg.get("give", [])
	return str((give[0] as Dictionary).get("card_id", "")) if not give.is_empty() and give[0] is Dictionary else ""


static func _first_get(sg: Dictionary) -> String:
	var got: Array = sg.get("get", [])
	return str(got[0]) if not got.is_empty() else ""


## Linha de uma sugestão: a carta que sai (a minha) e a que chega, o texto e "Propor".
func _suggestion_row(key: String) -> Control:
	var nick := key.substr(3)
	var row := Panel.new()
	row.name = "Sugestao_" + nick
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_stylebox_override("panel", UiStyle.box(Color("1c1710"), S.BORDER_WOOD, 2, 0))
	row.custom_minimum_size = Vector2(0, SUGGEST_H)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.set_meta("key", key)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		m.add_theme_constant_override(side, 8)
	row.add_child(m)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 12)
	m.add_child(h)
	var pair := HBoxContainer.new()
	pair.name = "Par"
	pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pair.add_theme_constant_override("separation", 2)
	pair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pair)
	row.set_meta("pair", pair)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_theme_constant_override("separation", 3)
	h.add_child(texts)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	texts.add_child(top)
	# Apelido do servidor: Label comum, nunca BBCode.
	var name_lbl := UiStyle.label(nick, S.name_font(), 15, S.INK)
	name_lbl.name = "Apelido"
	name_lbl.clip_text = true
	name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_lbl.custom_minimum_size = Vector2(60, 0)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name_lbl)
	var go := S.button("Propor", "Propor", "gold", 11)
	go.size_flags_horizontal = Control.SIZE_SHRINK_END
	go.custom_minimum_size = Vector2(ROW_BTN_W, 30)
	go.tooltip_text = "Abrir a proposta para " + nick + " já com as cartas sugeridas"
	go.pressed.connect(func() -> void: _open_suggestion(nick, go))
	top.add_child(go)
	var body := UiStyle.label("", UiStyle.regular, 10, S.INK, true)
	body.name = "Resumo"
	body.custom_minimum_size = Vector2(120, 0)
	texts.add_child(body)
	var extra := UiStyle.label("", UiStyle.bold, 10, S.GOLD)
	extra.name = "Desejadas"
	extra.clip_text = true
	extra.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	extra.custom_minimum_size = Vector2(60, 0)
	texts.add_child(extra)
	row.set_meta("body", body)
	row.set_meta("extra", extra)
	row.set_meta("buttons", [go])
	return row


func _fill_suggestion(row: Control, sg: Dictionary) -> void:
	row.set_meta("suggestion", sg)
	(row.get_meta("body") as Label).text = suggestion_text(sg)
	var extra := row.get_meta("extra") as Label
	extra.text = wished_text(sg)
	extra.visible = extra.text != ""
	var cards := "%s>%s" % [_first_give(sg), _first_get(sg)]
	if str(row.get_meta("cards", "")) == cards:
		return
	row.set_meta("cards", cards)
	var pair := row.get_meta("pair") as HBoxContainer
	for c: Node in pair.get_children():
		pair.remove_child(c)
		c.queue_free()
	pair.add_child(_thumb(_first_give(sg)))
	var arrow := Review.Arrows.new()
	arrow.custom_minimum_size = Vector2(22, THUMB.y)
	pair.add_child(arrow)
	pair.add_child(_thumb(_first_get(sg)))


func _find_suggestion(nick: String) -> Dictionary:
	for sg: Dictionary in _suggestions():
		if str(sg.nickname) == nick:
			return sg
	return {}


## Abre a proposta já com a primeira carta de cada lado (o lado sem sugestão fica para o jogador escolher).
func _open_suggestion(nick: String, from: Control) -> void:
	var sg := _find_suggestion(nick)
	if sg.is_empty() or _svc == null or not bool(_svc.call("is_online")) or is_modal():
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_trade_from = from
	_proposer.open(nick, _first_give(sg), _first_get(sg))
	changed.emit()


func _on_proposer_closed() -> void:
	_return_from_trade()


func _on_proposer_sent(nick: String) -> void:
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("Proposta enviada para %s. Ela vale 24 h e aparece em Enviadas." % nick, false)
	# A carta oferecida ficou reservada: as sugestões mudam.
	request_suggestions()
	_return_from_trade()


func _return_from_trade() -> void:
	var target := _trade_from
	_trade_from = null
	repaint()
	changed.emit()
	if not is_visible_in_tree():
		return
	if is_instance_valid(target) and target.is_visible_in_tree():
		_grab.call_deferred(target)
	else:
		focus_default()


# ---------------------------------------------------------------- pintura

func _show_message(title: String, body: String, can_retry: bool) -> void:
	_msg_title.text = title
	_msg_body.text = body
	_retry.visible = can_retry
	_retry.disabled = _svc != null and bool(_svc.call("busy"))


func _set_notice(text: String, error: bool) -> void:
	if _notice == null:
		return
	_notice.text = text
	_notice.set_meta("msg", text)
	_notice.set_meta("error", error)
	_notice.set_meta("set", text != "")


## Ações desligadas com pedido em andamento.
func _locked() -> bool:
	return _svc == null or bool(_svc.call("busy"))


func _paint_list() -> void:
	var trades: Array = _svc.get("trades")
	var incoming: Array = []
	var outgoing: Array = []
	var history: Array = []
	for t: Dictionary in trades:
		if t.status == "open":
			(outgoing if bool(t.sent) else incoming).append(t)
		else:
			history.append(t)
	(_side_values["today"] as Label).text = "%d / %d" % [int(_svc.get("done_today")), int(_svc.get("daily_limit"))]
	(_side_values["sent"] as Label).text = "%d / %d" % [outgoing.size(), int(_svc.get("open_limit"))]
	(_side_values["incoming"] as Label).text = str(incoming.size())
	var busy := _locked()
	_refresh_btn.disabled = busy
	# Aviso: a ação em andamento, o retorno da última ação (verde/vermelho), "Atualizando..." ou uma dica.
	if busy and not _doing.is_empty():
		_notice.text = {"accept": "Concluindo a troca...", "decline": "Recusando...", "cancel": "Cancelando..."}.get(str(_doing.kind), "Enviando...")
		_notice.add_theme_color_override("font_color", S.INK_SOFT)
	elif bool(_notice.get_meta("set", false)):
		_notice.text = str(_notice.get_meta("msg", ""))
		_notice.add_theme_color_override("font_color", S.DANGER if bool(_notice.get_meta("error", false)) else S.ONLINE)
	elif busy:
		_notice.text = "Atualizando..."
		_notice.add_theme_color_override("font_color", S.INK_SOFT)
	else:
		_notice.text = "Ao aceitar, as cartas trocam de dono na hora."
		_notice.add_theme_color_override("font_color", S.INK_SOFT)
	_sync_rows(incoming, outgoing, history)
	_paint_deadlines()
	for k: String in _rows.keys():
		var row := _rows[k] as Control
		if k.begins_with("sn:"):
			((row.get_meta("buttons") as Array)[0] as Button).disabled = busy
		elif k.begins_with("rc:"):
			((row.get_meta("buttons") as Array)[1] as Button).disabled = busy


func _sync_rows(incoming: Array, outgoing: Array, history: Array) -> void:
	var focus := get_viewport().gui_get_focus_owner() if is_inside_tree() else null
	var focus_key := ""
	var focus_col := 0
	if focus != null and _rows_box.is_ancestor_of(focus):
		var r := focus
		while r.get_parent() != _rows_box:
			r = r.get_parent() as Control
		focus_key = str(r.get_meta("key", ""))
		focus_col = maxi(0, (r.get_meta("buttons", []) as Array).find(focus))
	var focus_at := _order.find(focus_key)
	var order: Array[String] = []
	var by_key: Dictionary = {}
	order.append("h:rc")
	if incoming.is_empty():
		order.append("e:rc")
	for t: Dictionary in incoming:
		order.append("rc:%d" % int(t.id))
		by_key[order[-1]] = t
	# Sugestões depois das recebidas: o que pede resposta vem primeiro.
	order.append("h:sg")
	var suggestions := _suggestions()
	if suggestions.is_empty():
		order.append("e:sg")
	for sg: Dictionary in suggestions:
		order.append("sg:" + str(sg.nickname))
		by_key[order[-1]] = sg
	order.append("h:sn")
	if outgoing.is_empty():
		order.append("e:sn")
	for t: Dictionary in outgoing:
		order.append("sn:%d" % int(t.id))
		by_key[order[-1]] = t
	order.append("h:hi")
	if history.is_empty():
		order.append("e:hi")
	for t: Dictionary in history:
		order.append("hi:%d" % int(t.id))
		by_key[order[-1]] = t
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
			row = _make_row(k, by_key.get(k, {}))
			_rows[k] = row
			_rows_box.add_child(row)
		_rows_box.move_child(row, i)
		if k.begins_with("sg:"):
			_fill_suggestion(row, by_key[k])
		elif by_key.has(k):
			row.set_meta("trade", by_key[k])
		elif k == "e:sg":
			(row.get_meta("label") as Label).text = _suggestion_note()
		elif k.begins_with("h:"):
			(row as Label).text = {"h:rc": "RECEBIDAS · %d" % incoming.size(), "h:sn": "ENVIADAS · %d" % outgoing.size(),
				"h:hi": "HISTÓRICO · %d" % history.size(), "h:sg": "SUGESTÕES · %d" % suggestions.size()}[k]
	_order = order
	_link_focus()
	if focus_key != "" and not _rows.has(focus_key) and is_visible_in_tree():
		var leads := _lead_rows()
		var target: Control = null
		for r: Control in leads:
			if _order.find(str(r.get_meta("key"))) >= focus_at:
				target = r
				break
		if target == null and not leads.is_empty():
			target = leads[-1]
		if target != null:
			var btns: Array = target.get_meta("buttons")
			(btns[mini(focus_col, btns.size() - 1)] as Control).grab_focus()
		else:
			_propose.grab_focus()


func _make_row(k: String, t: Dictionary) -> Control:
	var kind := k.substr(0, k.find(":"))
	match kind:
		"h":
			return _section("")
		"sg":
			return _suggestion_row(k)
		"e":
			match k:
				"e:sg":
					var note := _empty_note("")
					note.name = "SemSugestoes"
					return note
				"e:rc":
					return _empty_note("Nenhuma proposta esperando você.")
				"e:sn":
					return _empty_note("Nenhuma proposta sua aberta. Para propor, abra a aba Amigos e escolha Trocar no amigo.")
			return _empty_note("Nenhuma troca encerrada ainda.")
	return _trade_row(k, t, kind)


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


func _link_focus() -> void:
	var rows := _lead_rows()
	for i in rows.size():
		var btns: Array = rows[i].get_meta("buttons")
		var above: Array = rows[i - 1].get_meta("buttons") if i > 0 else btns
		var below: Array = rows[i + 1].get_meta("buttons") if i + 1 < rows.size() else btns
		for j in btns.size():
			var b := btns[j] as Control
			b.focus_neighbor_top = b.get_path_to(above[mini(j, above.size() - 1)] as Control)
			b.focus_neighbor_bottom = b.get_path_to(below[mini(j, below.size() - 1)] as Control)
			b.focus_neighbor_left = b.get_path_to(btns[j - 1] as Control) if j > 0 else b.get_path_to(_propose)
			b.focus_neighbor_right = b.get_path_to(btns[j + 1] as Control) if j + 1 < btns.size() else b.get_path()
			b.focus_next = b.focus_neighbor_bottom
			b.focus_previous = b.focus_neighbor_top
	var first := _first_lead()
	for c: Control in [_propose, _refresh_btn]:
		c.focus_neighbor_right = c.get_path_to(first) if first != null else c.get_path()


# ---------------------------------------------------------------- ações

func _on_refresh() -> void:
	if _svc == null or _locked():
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_svc.call("refresh")
	request_suggestions()
	repaint()


func _act(kind: String, id: int, nick: String) -> void:
	if _locked():
		return
	Sfx.ui(Sfx.CONFIRM)
	_set_notice("", false)
	_doing = {"kind": kind, "id": id, "nick": nick}
	_svc.call("decline" if kind == "decline" else "cancel", id)
	repaint()


## Aceitar pede confirmação, com os dois exemplares lado a lado e o foco em Cancelar.
func _ask_accept(id: int) -> void:
	var t := _find(id)
	if t.is_empty() or _locked():
		return
	Sfx.ui(Sfx.SELECT)
	_accept_id = id
	_sending = false
	var save := get_node_or_null("/root/SaveGame")
	var data: Variant = save.call("data") if save != null else {}
	var is_new := data is Dictionary and TcgCollection.card_count(data, str(t["get"].card_id)) <= 0
	_review.present("ACEITAR A TROCA DE", str(t.nickname), t["give"], t["get"], "Aceitar troca",
		"As duas cartas mudam de dono na hora e a troca não pode ser desfeita.",
		"Trocas hoje: %d de %d" % [int(_svc.get("done_today")), int(_svc.get("daily_limit"))],
		"Nova no seu álbum" if is_new else "")
	_paint_review_lock()
	_review.cancel_button.grab_focus.call_deferred()
	changed.emit()


func _paint_review_lock() -> void:
	var t := _find(_accept_id)
	var gone: bool = t.is_empty() or t.status != "open"
	if gone and not _sending and _review.status_text() == "":
		_review.set_status("Esta proposta não está mais aberta.", true)
	_review.set_locked(_locked() or gone, _sending)


func _on_accept_confirm() -> void:
	if _sending or _locked() or not is_modal():
		return
	var t := _find(_accept_id)
	if t.is_empty() or t.status != "open":
		return
	Sfx.ui(Sfx.CONFIRM)
	_sending = true
	_doing = {"kind": "accept", "id": _accept_id, "nick": str(t.nickname)}
	_review.set_status("Concluindo a troca...", false)
	_review.set_locked(true, true)
	_svc.call("accept", _accept_id)


func _close_review() -> void:
	if _review == null:
		return
	var was := _review.visible
	_review.visible = false
	_sending = false
	if was:
		changed.emit()
