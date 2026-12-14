extends Control

## "Propor troca" a um amigo (plano 2026-12-13-online-trades), por cima da aba Amigos. Pede ao autoload OnlineTrades
## (trade_service.gd) as repetidas dos dois lados; o jogador escolhe a sua (card_picker.gd), depois a do amigo, e revisa
## os dois exemplares lado a lado (trade_review.gd, foco em Cancelar) antes de enviar. Estados sem escolha: carregando,
## falha, amizade com menos de 24 h (com o horário local em que libera), limites do dia e sem repetidas de um dos lados.
## Esc/B volta um passo: revisão -> fecha; carta do amigo -> a sua; a sua -> fecha.

## A proposta foi gravada (a aba Amigos avisa).
signal sent(nick: String)
## Fechou sem enviar (a aba Amigos devolve o foco ao botão que abriu).
signal closed
## Abriu, fechou ou mudou de passo (a tela Social atualiza o rodapé).
signal changed

const S := preload("res://scripts/online/social_style.gd")
const CardPicker := preload("res://scripts/online/card_picker.gd")
const Review := preload("res://scripts/online/trade_review.gd")
const ChatPage := preload("res://scripts/online/chat_page.gd")
const TradeService := preload("res://scripts/online/trade_service.gd")

const BODY := Rect2(24, 84, 1008, 584)

var _svc: Node
var _nick := ""
## Passo da escolha: mine, theirs ou review.
var _step := "mine"
## A escolha de carta foi aberta a partir da revisão ("Escolher outra carta"): Esc volta para a revisão.
var _from_review := false
var _give := ""
var _want := ""
var _sending := false
var _load_error := ""
## Aviso guardado para a próxima revisão (ex.: "O exemplar mudou").
var _pending_status := ""
var _state := ""
var _built := false

var _message: Control
var _msg_title: Label
var _msg_body: Label
var _retry: Button
var _msg_back: Button
var _picker: CardPicker
var _review: Review


func set_service(service: Node) -> void:
	if _svc == service:
		return
	if _svc != null:
		_svc.disconnect("updated", _on_updated)
		_svc.disconnect("failed", _on_failed)
		_svc.disconnect("proposed", _on_proposed)
	_svc = service
	if _svc != null:
		_svc.connect("updated", _on_updated)
		_svc.connect("failed", _on_failed)
		_svc.connect("proposed", _on_proposed)


func service() -> Node:
	return _svc


func nickname() -> String:
	return _nick


## loading, error, blocked, limit, empty, mine, theirs, review ou "" (fechado).
func state() -> String:
	return _state if visible else ""


func picker() -> CardPicker:
	return _picker


func review() -> Review:
	return _review


func build() -> void:
	if _built:
		return
	_built = true
	name = "ProporTroca"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var col := S.card(self, "MensagemTroca", BODY)
	_message = col.get_parent().get_parent() as Control
	_msg_title = UiStyle.label("", UiStyle.bold, 18, S.GOLD)
	_msg_title.name = "TituloMensagemTroca"
	col.add_child(_msg_title)
	_msg_body = UiStyle.label("", UiStyle.regular, 13, S.INK, true)
	_msg_body.name = "TextoMensagemTroca"
	col.add_child(_msg_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)
	_retry = S.button("TentarTroca", "Tentar de novo", "gold")
	_retry.pressed.connect(_on_retry)
	row.add_child(_retry)
	_msg_back = S.button("VoltarTroca", "Voltar")
	_msg_back.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		close())
	row.add_child(_msg_back)
	_retry.focus_neighbor_right = _retry.get_path_to(_msg_back)
	_msg_back.focus_neighbor_left = _msg_back.get_path_to(_retry)
	for b: Button in [_retry, _msg_back]:
		b.focus_neighbor_top = b.get_path()
		b.focus_neighbor_bottom = b.get_path()
	_retry.focus_neighbor_left = _retry.get_path()
	_msg_back.focus_neighbor_right = _msg_back.get_path()
	_picker = CardPicker.new()
	_picker.name = "SeletorTroca"
	add_child(_picker)
	_picker.build()
	_picker.picked.connect(_on_picked)
	_picker.canceled.connect(_on_picker_canceled)
	_review = Review.new()
	add_child(_review)
	_review.build("RevisaoProposta", true)
	_review.confirmed.connect(_on_send)
	_review.canceled.connect(close)
	_review.change_requested.connect(_on_change)


# ---------------------------------------------------------------- uso

## Abre para `nick` e pede as repetidas dos dois lados. `give` e `want` (sugestões de troca, plano
## 2026-12-13-online-wishlist) já vêm escolhidas: com as duas, abre na revisão; com uma, o jogador escolhe a outra. Uma
## carta que não estiver mais nas opções quando elas chegarem fica de fora.
func open(nick: String, give := "", want := "") -> void:
	build()
	_nick = nick
	_give = give
	_want = want
	_step = "review" if give != "" and want != "" else ("theirs" if give != "" else "mine")
	_from_review = false
	_sending = false
	_load_error = ""
	_pending_status = ""
	_state = ""
	visible = true
	_picker.visible = false
	_review.visible = false
	if _svc != null:
		_svc.call("request_options", nick)
	_paint()
	changed.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	_picker.visible = false
	_review.visible = false
	_state = ""
	_sending = false
	changed.emit()
	closed.emit()


## Esc/B: um passo para trás. Devolve true (com a janela aberta, sempre trata).
func back() -> bool:
	if not visible:
		return false
	if _sending:
		return true
	Sfx.ui(Sfx.BACK)
	if _picker.visible:
		_on_picker_canceled()
	else:
		close()
	return true


func default_focus() -> Control:
	if _picker.visible:
		return _picker.default_focus()
	if _review.visible:
		return _review.cancel_button
	return _retry if _retry.visible else _msg_back


func focus_default() -> void:
	if is_inside_tree() and visible:
		_grab.call_deferred(default_focus())


func _grab(c: Control) -> void:
	if is_instance_valid(c) and c.is_visible_in_tree():
		c.grab_focus()


func hint_text() -> String:
	if _picker.visible:
		return "[Setas] Escolher   [Q/E · LB/RB] Pular %d   [Enter] Escolher   [Esc] Voltar" % CardPicker.JUMP
	if _review.visible:
		return "[Setas] Escolher   [Enter] Confirmar   [Esc] Cancelar"
	return "[Enter] Confirmar   [Esc] Voltar"


func advance(delta: float) -> void:
	if visible:
		_review.advance(delta)


# ---------------------------------------------------------------- estado

func _options() -> Dictionary:
	return _svc.get("options") as Dictionary if _svc != null else {}


func _resolve() -> String:
	if _svc == null or not bool(_svc.call("is_online")):
		return "error"
	if str(_svc.get("option_peer")) != _nick:
		return "loading"
	if str(_svc.get("option_error")) != "":
		return "blocked"
	var opts := _options()
	if opts.is_empty():
		return "error" if _load_error != "" else "loading"
	if bool(_svc.get("loaded")):
		if int(_svc.get("done_today")) >= int(_svc.get("daily_limit")):
			return "limit"
		if _open_sent() >= int(_svc.get("open_limit")):
			return "limit"
	if (opts.get("mine", []) as Array).is_empty() or (opts.get("theirs", []) as Array).is_empty():
		return "empty"
	return _step


func _open_sent() -> int:
	var n := 0
	for t: Dictionary in _svc.get("trades"):
		if t.status == "open" and bool(t.sent):
			n += 1
	return n


func _paint() -> void:
	if not visible:
		return
	var was := _state
	_state = _resolve()
	var choosing := _state in ["mine", "theirs", "review"]
	_message.visible = not choosing
	if not choosing:
		_picker.visible = false
		_review.visible = false
	match _state:
		"loading":
			_show("Buscando as cartas", "Conferindo as repetidas de vocês dois no servidor...", false)
		"error":
			var text := _load_error if _load_error != "" else "As trocas precisam da sua conta online."
			_show("Não foi possível carregar", text, _svc != null and bool(_svc.call("is_online")))
		"blocked":
			_paint_blocked()
		"limit":
			if int(_svc.get("done_today")) >= int(_svc.get("daily_limit")):
				_show("Trocas de hoje encerradas", "Você já concluiu %d de %d trocas hoje. O contador volta a zero à meia-noite (horário de Brasília)."
					% [int(_svc.get("done_today")), int(_svc.get("daily_limit"))], false)
			else:
				_show("Limite de propostas abertas", "Você já tem %d propostas esperando resposta. Cancele uma na aba Trocas ou espere a resposta para propor outra."
					% _open_sent(), false)
		"empty":
			_paint_empty()
		"mine", "theirs":
			if was != _state or not _picker.visible:
				_open_picker(_state)
		"review":
			_paint_review(was != "review")
	if _state != was:
		if not choosing or _state == "review":
			focus_default()
		changed.emit()


func _show(title: String, body: String, can_retry: bool) -> void:
	_msg_title.text = title
	_msg_body.text = body
	_retry.visible = can_retry


func _paint_blocked() -> void:
	var code := str(_svc.get("option_error"))
	if code == "friendship_new":
		var at := int(_svc.get("option_ready_at"))
		var when := ChatPage.time_text(at) if at > 0 else ""
		if when != "" and not when.contains("/") and not when.begins_with("ontem"):
			when = "hoje às " + when
		elif when != "":
			when = when.replace(" ", " às ")
		_show("Amizade muito nova", ("Vocês poderão trocar a partir de %s (horário deste computador)." % when if when != "" else "Vocês poderão trocar quando a amizade completar 24 horas.")
			+ " A espera de 24 h protege as cartas de contas criadas só para trocar.", false)
		return
	_show("Não dá para trocar agora", str(TradeService.MESSAGES.get(code, TradeService.NETWORK_MESSAGE)), false)


func _paint_empty() -> void:
	var opts := _options()
	var none_mine := (opts.get("mine", []) as Array).is_empty()
	var none_theirs := (opts.get("theirs", []) as Array).is_empty()
	if none_mine and none_theirs:
		_show("Nenhuma repetida", "Nenhum de vocês tem cartas repetidas. Só cópias extras podem ser trocadas: a última cópia de cada carta fica com o dono.", false)
	elif none_mine:
		_show("Você não tem repetidas", "Só cópias extras podem ser trocadas: a última cópia de cada carta fica com você. Abra mais Baús de Vitória e volte depois.", false)
	else:
		_show("Seu amigo não tem repetidas", "Ele ainda não tem cópias extras para trocar: a última cópia de cada carta fica com o dono. Tente de novo mais tarde.", false)


func _open_picker(side: String) -> void:
	_review.visible = false
	var opts := _options()
	var save := get_node_or_null("/root/SaveGame")
	var data: Variant = save.call("data") if save != null else {}
	if side == "mine":
		_picker.open_entries(opts.get("mine", []), {"title": "VOCÊ DÁ · 1 DE 2",
			"hint": "Esta é a carta que você dá. Só aparecem cópias extras: a última de cada carta fica com você.",
			"count": "%d repetidas suas", "owner": "Você tem", "cancel": "Voltar" if _from_review else "Cancelar",
			"no_match": "Nenhuma repetida sua com \"%s\".", "selected": _give})
	else:
		_picker.open_entries(opts.get("theirs", []), {"title": "VOCÊ RECEBE · 2 DE 2",
			"hint": "Esta é a carta que você recebe. \"Nova\" marca as que ainda faltam no seu álbum.",
			"count": "%d repetidas do amigo", "owner": "Seu amigo tem", "cancel": "Voltar",
			"no_match": "Nenhuma repetida do amigo com \"%s\".", "selected": _want, "mark_new": true},
			data if data is Dictionary else {})
	changed.emit()


func _option(side: String, card_id: String) -> Dictionary:
	for item: Dictionary in _options().get(side, []):
		if item.card_id == card_id:
			return item
	return {}


func _paint_review(fresh: bool) -> void:
	_picker.visible = false
	var give := _option("mine", _give)
	var want := _option("theirs", _want)
	if fresh or not _review.visible:
		var save := get_node_or_null("/root/SaveGame")
		var data: Variant = save.call("data") if save != null else {}
		var is_new := data is Dictionary and TcgCollection.card_count(data, _want) <= 0
		var counter := ""
		if bool(_svc.get("loaded")):
			counter = "Trocas hoje: %d de %d" % [int(_svc.get("done_today")), int(_svc.get("daily_limit"))]
		_review.present("PROPOR TROCA A", _nick, give, want, "Enviar proposta",
			"A proposta vale por 24 h. Até lá, a sua cópia fica reservada (com cadeado no álbum).", counter,
			"Nova no seu álbum" if is_new else "")
		if _pending_status != "":
			_review.set_status(_pending_status, true)
			_pending_status = ""
	var busy := bool(_svc.call("busy"))
	_review.set_locked(busy, _sending)
	if _sending:
		_review.set_status("Enviando a proposta...", false)


# ---------------------------------------------------------------- sinais

func _on_updated() -> void:
	if not visible:
		return
	# Opções novas depois de "O exemplar mudou" (ou chegando para uma sugestão): a escolha volta ao passo em que a
	# carta ainda existe.
	if _state in ["mine", "theirs", "review", "loading"] and not _options().is_empty():
		var give_gone := _give != "" and _option("mine", _give).is_empty()
		var want_gone := _want != "" and _option("theirs", _want).is_empty()
		if give_gone:
			_give = ""
			_step = "mine"
		if want_gone:
			_want = ""
			if not give_gone:
				_step = "theirs" if _give != "" else "mine"
	_paint()


func _on_failed(message: String) -> void:
	if not visible:
		return
	if _sending:
		_sending = false
		_review.set_status(message, true)
		if message in [TradeService.MESSAGES.card_changed, TradeService.MESSAGES.card_unavailable]:
			# O serviço vai buscar os exemplares de novo: o aviso volta na próxima revisão.
			_pending_status = message
	elif _state == "loading":
		_load_error = message
	_paint()


func _on_proposed() -> void:
	if not visible or not _sending:
		return
	_sending = false
	var nick := _nick
	visible = false
	_picker.visible = false
	_review.visible = false
	_state = ""
	changed.emit()
	sent.emit(nick)


func _on_retry() -> void:
	if _svc == null or bool(_svc.call("busy")):
		return
	Sfx.ui(Sfx.CONFIRM)
	_load_error = ""
	_svc.call("request_options", _nick)
	_paint()


func _on_picked(card_id: String) -> void:
	_pending_status = ""
	if _state == "mine":
		_give = card_id
		_step = "review" if _want != "" else "theirs"
	elif _state == "theirs":
		_want = card_id
		_step = "review"
	_from_review = false
	_paint()


func _on_picker_canceled() -> void:
	if _from_review:
		_from_review = false
		_step = "review"
	elif _state == "theirs":
		_step = "mine"
	else:
		close()
		return
	_paint()


func _on_change(side: String) -> void:
	if _sending or bool(_svc.call("busy")):
		return
	Sfx.ui(Sfx.SELECT)
	_from_review = true
	_step = side
	_paint()


func _on_send() -> void:
	if _sending or _svc == null or bool(_svc.call("busy")):
		return
	if not bool(_svc.call("propose", _give, _want)):
		return
	Sfx.ui(Sfx.CONFIRM)
	_sending = true
	_paint()
