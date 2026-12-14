extends SceneTree

## Online 09 (interface): trocas na tela Social e no álbum, com serviços falsos (sem rede). Cobre: sem sessão, propor
## (escolha das duas cartas, revisão com foco em Cancelar e aviso de raridades), recusas das opções (amizade nova, sem
## repetidas, falha), aba Trocas (aceitar com confirmação, recusar, cancelar, contadores, acompanhar só com a aba
## aberta), animação da troca concluída, selos, e no álbum o cadeado e "Cópias e trocas".

class FakeFriends extends "res://scripts/online/friends_service.gd":
	func _post(_rpc: String, _body: String) -> void:
		pass

	func _post_beat(_body: String) -> void:
		pass

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


class FakeProfile extends "res://scripts/online/profile_service.gd":
	func _post(_rpc: String, _body: String) -> void:
		pass


class FakeChat extends "res://scripts/online/chat_service.gd":
	func _post(_rpc: String, _body: String) -> void:
		pass


class FakeTrades extends "res://scripts/online/trade_service.gd":
	var requests: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


var _fails := 0
var _title: Node
var _social: Control
var _page: Control
var _tpage: Control
var _proposer: Control
var _trades: FakeTrades
var _menu: Node


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev)


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _node(parent: Node, name: String) -> Control:
	return parent.find_child(name, true, false) as Control


func _last() -> String:
	return str(_trades.requests[-1][0]) if not _trades.requests.is_empty() else ""


## Responde vazio aos pedidos da lista de desejos (etapa 10) que entram na fila ao abrir a aba, o perfil ou o álbum.
func _answer_extras() -> void:
	while _last() in ["trade_suggestions", "wish_list"] and _trades.busy():
		_trades.reply(200, {"suggestions": []} if _last() == "trade_suggestions" else {"wishes": []})


func _friend(nick: String) -> Dictionary:
	return {"nickname": nick, "online": true, "playing": false, "dex": 25, "shiny": false, "skin": "", "seen_ago": 0.0}


func _copy(card: String, serial: int, beta := false) -> Dictionary:
	return {"card_id": card, "serial_no": serial, "beta": beta}


func _trade(id: int, nick: String, sent: bool, status: String, give: Dictionary, get_copy: Dictionary) -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	return {"id": id, "nickname": nick, "sent": sent, "status": status, "expires_at": now + 5 * 3600 + 120,
		"closed_at": null if status == "open" else now - 600, "give": give, "get": get_copy}


func _doc(rows: Array, done := 1, locked: Dictionary = {}) -> Dictionary:
	return {"trades": rows, "locked": locked, "done_today": done, "daily_limit": 5, "open_limit": 5}


func _options() -> Dictionary:
	return {"mine": [{"card_id": "base1-4", "serial_no": 120, "beta": false, "copies": 3},
		{"card_id": "base1-44", "serial_no": 88, "beta": true, "copies": 2}],
		"theirs": [{"card_id": "base1-58", "serial_no": 4051, "beta": true, "copies": 2},
		{"card_id": "base1-2", "serial_no": 77, "beta": false, "copies": 4}]}


func _notice(page: Control, name: String) -> String:
	return (_node(page, name) as Label).text


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	for id: String in ["base1-4", "base1-4", "base1-44", "base1-44", "base1-1"]:
		TcgCollection.grant_card(data, id)
	var settings: Node = root.get_node("GameSettings")
	settings.set("path", "user://check_online_trades_ui_settings.cfg")
	var auth: Node = root.get_node("OnlineAuth")
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)
	await _frames(3)
	_social = _title.get("_social")
	_menu = _title.get("_menu")
	_page = _social.call("friends_page")
	_tpage = _social.call("trades_page")
	_proposer = _page.call("proposer")
	var album: Control = _title.get("_tcg_album")
	var friends := FakeFriends.new()
	root.add_child(friends)
	var chat := FakeChat.new()
	root.add_child(chat)
	_trades = FakeTrades.new()
	root.add_child(_trades)
	var prof := FakeProfile.new()
	_title.add_child(prof)
	_social.call("set_service", prof)
	_page.call("set_profile_service", prof)
	_title.call("set_chat_service", chat)
	_title.call("set_trade_service", _trades)
	_title.call("set_friends_service", friends)
	_check(_tpage.call("service") == _trades and _proposer.call("service") == _trades and album.get("_trades") == _trades,
		"o serviço chega à aba, à proposta e ao álbum")

	# Sem sessão: a aba explica, nada é pedido e o álbum fica como antes.
	_title.call("open_social")
	_social.call("select_tab", "trades")
	await _frames(2)
	_check(_tpage.call("state") == "offline" and _trades.requests.is_empty(), "sem sessão: aba offline, sem pedidos")
	_check(_node(_social, "BotaoAba_trades") != null and _social.call("current_tab") == "trades", "aba Trocas existe")
	_page.call("open_trade", "Ana")
	_check(not _proposer.visible, "sem sessão a proposta não abre")
	_title.call("back_to_title")
	_title.call("open_tcg")
	await _frames(1)
	album.call("open_set", "base1")
	album.call("select_slot", 3)
	await _frames(1)
	var lock3 := _node(_node(album, "Slot_3"), "Cadeado")
	_check(album.call("selected_card_id") == "base1-4" and not lock3.visible and not _node(album, "BotaoHistorico").visible,
		"álbum sem sessão: sem cadeado nem histórico")
	_check((_node(album, "CartaEstado") as Label).text == "Na coleção · x2", "estado da carta como antes: " + (_node(album, "CartaEstado") as Label).text)
	_key(KEY_H)
	await _frames(1)
	_check(not album.call("history_open") and _trades.requests.is_empty(), "H sem sessão não faz nada")
	_title.call("back_to_title")
	await _frames(1)

	# Com sessão: a lista de amigos chega e a tela pede as trocas; o selo soma a proposta recebida.
	auth.user_id = "eu"
	auth.access_token = "teste"
	prof.profile = {"nickname": "Treinador_1", "showcase": []}
	friends.refresh()
	friends.reply(200, {"friends": [_friend("Ana"), _friend("Bia")], "incoming": [], "outgoing": [], "blocked": []})
	_check(_last() == "trades_list", "lista de amigos chegou: pede as trocas")
	var a := _copy("base1-4", 120)
	var b := _copy("base1-58", 4051, true)
	_trades.reply(200, _doc([_trade(11, "Ana", false, "open", _copy("base1-44", 88, true), _copy("base1-2", 77)),
		_trade(12, "Bia", true, "open", a, b), _trade(9, "Bia", true, "done", _copy("base1-1", 5), b),
		_trade(8, "Ana", false, "declined", a, b)], 1, {"base1-4": 1}))
	await _frames(1)
	var social_btn := _node(_menu.get("_panels")["collection"], "Social")
	var pill := social_btn.get_node("SeloSocial") as Control
	var sub := (social_btn.get_node("Sub") as Label).text
	_check(pill.visible and (pill.get_node("Numero") as Label).text == "1" and sub == "1 proposta de troca.", "selo Social: " + sub)
	(_menu as Object).call("set_social_pending", 1, 2, 1)
	sub = (social_btn.get_node("Sub") as Label).text
	_check(sub == "1 pedido, 2 mensagens e 1 proposta de troca.", "texto do selo com as três partes: " + sub)
	(_menu as Object).call("set_social_pending", 1, 2, 0)
	_check((social_btn.get_node("Sub") as Label).text == "1 pedido de amizade e 2 mensagens novas.", "texto antigo sem trocas")

	# Propor: amizade nova (com o horário local de quando libera). A Social reabre na aba Trocas, que pede a lista.
	_title.call("open_social")
	_check(_last() == "trades_list" and bool(_trades.get("_watching")), "reabre na aba Trocas e pede a lista")
	_trades.reply(200, _doc(_trades.trades, 1, {"base1-4": 1}))
	_answer_extras()
	_social.call("select_tab", "friends")
	await _frames(2)
	_check(not bool(_trades.get("_watching")) and not _trades.busy(), "aba Amigos: trocas sem acompanhar")
	var ana := _node(_page, "Amigo_Ana")
	var trade_btn := ana.get_meta("trade") as Button
	_check((ana.get_meta("buttons") as Array)[2] == trade_btn and not trade_btn.disabled, "botão Trocar na linha (terceiro no foco)")
	trade_btn.grab_focus()
	trade_btn.pressed.emit()
	await _frames(1)
	_check(_proposer.visible and _proposer.call("state") == "loading" and _last() == "trade_options", "Trocar abre carregando e pede as opções")
	var ready := int(Time.get_unix_time_from_system()) + 3 * 3600
	_trades.reply(200, {"error": "friendship_new", "ready_at": ready})
	await _frames(1)
	var body := _notice(_proposer, "TextoMensagemTroca")
	_check(_proposer.call("state") == "blocked" and body.contains("a partir de") and body.contains(
		"%02d:" % int(Time.get_datetime_dict_from_unix_time(ready + int(Time.get_time_zone_from_system().bias) * 60).hour)),
		"amizade nova mostra quando libera: " + body)
	_key(KEY_E)
	await _frames(1)
	_check(_social.call("current_tab") == "friends", "com a proposta aberta, E não troca de aba")
	_social.call("back")
	await _frames(2)
	_check(not _proposer.visible and _focus() == trade_btn, "Esc fecha e o foco volta ao Trocar")

	# Sem repetidas de cada lado e falha de rede (com Tentar de novo).
	_page.call("open_trade", "Ana", trade_btn)
	_trades.reply(200, {"mine": [], "theirs": _options().theirs})
	await _frames(1)
	_check(_proposer.call("state") == "empty" and _notice(_proposer, "TituloMensagemTroca") == "Você não tem repetidas", "eu sem repetidas")
	_proposer.call("close")
	_page.call("open_trade", "Ana", trade_btn)
	_trades.reply(200, {"mine": _options().mine, "theirs": []})
	await _frames(1)
	_check(_notice(_proposer, "TituloMensagemTroca") == "Seu amigo não tem repetidas", "amigo sem repetidas")
	_proposer.call("close")
	_page.call("open_trade", "Ana", trade_btn)
	_trades.reply(500, {})
	await _frames(2)
	var retry := _node(_proposer, "TentarTroca") as Button
	_check(_proposer.call("state") == "error" and retry.visible and _focus() == retry, "falha ao carregar, foco em Tentar de novo")
	retry.pressed.emit()
	_check(_proposer.call("state") == "loading" and _last() == "trade_options", "Tentar de novo pede outra vez")

	# Escolha das duas cartas e revisão lado a lado.
	_trades.reply(200, _options())
	await _frames(2)
	var picker: Control = _proposer.call("picker")
	_check(_proposer.call("state") == "mine" and picker.visible and picker.call("card_count") == 2, "passo 1: minhas repetidas")
	_check(_focus() != null and _focus().name == "Carta_base1-4", "foco na primeira carta (ordem do álbum)")
	_check((_node(picker, "SeriePrevia") as Label).text == "Sai a cópia nº 120", "prévia mostra o exemplar que sai")
	_key(KEY_DOWN)
	await _frames(1)
	_check(_focus().name == "Carta_base1-44" and _node(picker, "Beta").visible, "baixo vai à segunda, com selo Beta")
	_key(KEY_UP)
	await _frames(1)
	_key(KEY_ENTER)
	await _frames(2)
	_check(_proposer.call("state") == "theirs" and picker.visible and _node(picker, "Carta_base1-58").find_child("Nova", true, false) != null,
		"passo 2: repetidas do amigo, com a marca de nova")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(_proposer.call("state") == "mine" and _focus().name == "Carta_base1-4", "Esc no passo 2 volta ao 1 com a escolha")
	_key(KEY_ENTER)
	await _frames(2)
	(_node(picker, "Carta_base1-58") as Button).pressed.emit()
	await _frames(2)
	var review: Control = _proposer.call("review")
	_check(_proposer.call("state") == "review" and review.visible and _focus() == review.get("cancel_button"),
		"revisão com foco em Cancelar")
	_check(str(review.call("warning_text")).contains("raridades diferentes"), "aviso de raridades: " + str(review.call("warning_text")))
	var mine_view: Control = review.get("mine")
	var their_view: Control = review.get("theirs")
	_check((_node(mine_view, "SerieCarta") as Label).text == "Cópia nº 120" and (_node(their_view, "SerieCarta") as Label).text == "Cópia nº 4.051"
		and _node(their_view, "Beta").visible and not _node(mine_view, "Beta").visible, "séries e selo Beta lado a lado")
	_check((_node(their_view, "ExtraCarta") as Label).text == "Nova no seu álbum", "carta nova marcada")
	_check((_node(review, "ApelidoTroca") as Label).text == "Ana" and (_node(review, "ContadorTroca") as Label).text == "Trocas hoje: 1 de 5", "apelido e contador")
	# Escolher outra carta dele: Esc volta à revisão.
	(review.get("change_theirs") as Button).pressed.emit()
	await _frames(2)
	_check(_proposer.call("state") == "theirs" and _focus().name == "Carta_base1-58", "trocar a carta dele começa na escolhida")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(_proposer.call("state") == "review" and _focus() == review.get("cancel_button"), "Esc volta à revisão")
	# Pedido em andamento desliga o enviar.
	_trades.refresh()
	await _frames(1)
	_check((review.get("ok_button") as Button).disabled and not (review.get("cancel_button") as Button).disabled, "busy desliga Enviar")
	_trades.reply(200, _doc(_trades.trades, 1, {"base1-4": 1}))
	await _frames(1)
	_check(not (review.get("ok_button") as Button).disabled, "livre de novo")
	# Enviar: recusa de exemplar mudado, recarrega, e a revisão volta com o aviso.
	(review.get("ok_button") as Button).pressed.emit()
	await _frames(1)
	_check(_last() == "trade_propose" and str(review.call("status_text")).begins_with("Enviando")
		and (review.get("cancel_button") as Button).disabled, "enviando: tudo desligado")
	_trades.reply(200, {"error": "card_changed"})
	await _frames(1)
	_check(_proposer.call("state") == "loading", "exemplar mudou: busca de novo")
	_trades.reply(200, _doc(_trades.trades, 1, {"base1-4": 1}))
	var opts := _options()
	opts.theirs[0].serial_no = 4052
	_trades.reply(200, opts)
	await _frames(2)
	_check(_proposer.call("state") == "review" and str(review.call("status_text")).contains("O exemplar mudou")
		and (_node(their_view, "SerieCarta") as Label).text == "Cópia nº 4.052", "revisão de novo com o aviso e o exemplar novo")
	(review.get("ok_button") as Button).pressed.emit()
	await _frames(1)
	_check(_last() == "trade_propose" and int(_trades.requests[-1][1].want_serial) == 4052, "proposta com o exemplar novo")
	var sent_row := _trade(14, "Ana", true, "open", a, _copy("base1-58", 4052, true))
	_trades.reply(200, _doc([_trades.trades[0], _trades.trades[1], sent_row, _trades.trades[2], _trades.trades[3]], 1, {"base1-4": 2}))
	await _frames(2)
	_check(not _proposer.visible and _notice(_page, "TextoAviso").begins_with("Proposta enviada para Ana"), "enviada: fecha e avisa")
	_check(_focus() == trade_btn, "foco volta ao Trocar")

	# Perfil do amigo: "Propor troca" ao lado de Mensagem.
	ana.call("emit_signal", "pressed")
	friends.reply(200, {"nickname": "Ana", "showcase": [], "unique_cards": 3.0, "total_copies": 5.0, "catalog_total": 309.0,
		"runs": 2.0, "online": true, "playing": false, "dex": 25.0, "shiny": false, "skin": "", "seen_ago": 0.0})
	await _frames(2)
	_answer_extras()
	var pv_trade := _node(_page, "TrocaPerfil") as Button
	_check(_page.call("state") == "profile" and pv_trade.is_visible_in_tree() and not pv_trade.disabled, "Propor troca no perfil")
	_check(pv_trade.focus_neighbor_right == pv_trade.get_path_to(_node(_page, "MensagemPerfil")), "do Propor troca, direita vai a Mensagem")
	pv_trade.pressed.emit()
	await _frames(1)
	_check(_proposer.visible and str(_trades.option_peer) == "Ana", "abre do perfil")
	_trades.reply(200, _options())
	await _frames(2)
	_social.call("back")
	await _frames(2)
	_check(not _proposer.visible and _focus() == pv_trade, "fecha e volta ao botão do perfil")
	_social.call("back")
	await _frames(1)

	# Aba Trocas: acompanha só com a aba aberta, contadores e linhas.
	_trades.requests.clear()
	_social.call("select_tab", "trades")
	await _frames(2)
	_check(bool(_trades.get("_watching")) and _last() == "trades_list", "aba Trocas acompanha e pede a lista")
	_trades.reply(200, _doc(_trades.trades, 1, {"base1-4": 2}))
	_answer_extras()
	await _frames(2)
	_check(_tpage.call("state") == "list", "lista de trocas")
	_check((_node(_tpage, "Resumo_today") as Label).text == "1 / 5" and (_node(_tpage, "Resumo_sent") as Label).text == "2 / 5"
		and (_node(_tpage, "Resumo_incoming") as Label).text == "1", "contadores do lado")
	var tab_pill := _node(_social, "SeloTrocas")
	_check(tab_pill.visible and (tab_pill.get_node("Numero") as Label).text == "1", "selo da aba Trocas")
	var inc := _node(_tpage, "Recebida_11")
	_check(inc != null and _node(_tpage, "Enviada_12") != null and _node(_tpage, "Enviada_14") != null
		and _node(_tpage, "Historico_9") != null and _node(_tpage, "Historico_8") != null, "recebidas, enviadas e histórico")
	_check((_node(inc, "Prazo") as Label).text.begins_with("Expira em 5 h"), "prazo restante: " + (_node(inc, "Prazo") as Label).text)
	_check((_node(_node(_tpage, "Historico_9"), "Prazo") as Label).text.begins_with("Concluída"), "histórico concluído")
	_check((_node(inc, "Apelido") as Label).text == "Ana", "apelido em Label")
	_check(_focus() == _node(inc, "Aceitar"), "foco inicial em Aceitar da primeira recebida")
	_key(KEY_DOWN)
	await _frames(1)
	_check(_focus() == _node(_node(_tpage, "Enviada_12"), "Cancelar"), "baixo vai à enviada")

	# Aceitar pede confirmação (foco em Cancelar); Cancelar fecha sem pedir nada.
	(_node(inc, "Aceitar") as Button).pressed.emit()
	await _frames(2)
	var accept: Control = _tpage.call("review")
	_check(accept.visible and _focus() == accept.get("cancel_button") and _last() == "trade_suggestions", "aceite pede confirmação, foco em Cancelar")
	_check(str(accept.call("warning_text")).contains("raridades diferentes"), "aviso de raridade no aceite")
	_key(KEY_Q)
	await _frames(1)
	_check(_social.call("current_tab") == "trades", "com a confirmação aberta, Q não troca de aba")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not accept.visible and _trades.requests[-1][0] == "trade_suggestions", "Esc cancela o aceite")
	(_node(inc, "Aceitar") as Button).pressed.emit()
	await _frames(1)
	(accept.get("ok_button") as Button).pressed.emit()
	await _frames(1)
	_check(_last() == "trade_accept" and int(_trades.requests[-1][1].trade) == 11, "aceitar envia")
	_check((_node(inc, "Recusar") as Button).disabled, "busy desliga as ações das linhas")
	var fx: Control = _social.call("trade_fx")
	var rows: Array = _trades.trades.duplicate(true)
	rows[0].status = "done"
	rows[0].closed_at = int(Time.get_unix_time_from_system())
	_trades.reply(200, _doc(rows, 2, {"base1-4": 2}))
	await _frames(2)
	_check(not accept.visible and fx.visible, "concluída: fecha a confirmação e anima")
	_check(_notice(_tpage, "TextoAvisoTrocas").begins_with("Troca com Ana concluída!"), "aviso de concluída")
	await create_timer(0.75).timeout
	var mid := float(fx.call("progress"))
	_check(mid > 0.05 and mid < 0.95, "animação no meio: %.2f" % mid)
	var card0 := _node(fx, "CartaAnimada0")
	_check(card0.position.y < 300.0, "a carta dada passa por cima: %.0f" % card0.position.y)
	_key(KEY_SPACE)
	await _frames(2)
	_check(not fx.visible and _social.call("current_tab") == "trades", "qualquer tecla pula")
	_check((_node(_tpage, "Resumo_today") as Label).text == "2 / 5" and not tab_pill.visible, "contador do dia e selo atualizados")

	# Recusar (sem confirmação) e cancelar.
	rows = _trades.trades.duplicate(true)
	rows.push_front(_trade(15, "Bia", false, "open", _copy("base1-44", 90), _copy("base1-2", 78)))
	_trades.refresh()
	_trades.reply(200, _doc(rows, 2))
	await _frames(2)
	_check(tab_pill.visible, "nova recebida acende o selo")
	(_node(_node(_tpage, "Recebida_15"), "Recusar") as Button).pressed.emit()
	await _frames(1)
	_check(_last() == "trade_decline" and int(_trades.requests[-1][1].trade) == 15, "recusar envia direto")
	rows[0].status = "declined"
	rows[0].closed_at = int(Time.get_unix_time_from_system())
	_trades.reply(200, _doc(rows, 2))
	await _frames(2)
	_check(_notice(_tpage, "TextoAvisoTrocas") == "Proposta de Bia recusada." and _node(_tpage, "Historico_15") != null, "recusada vai ao histórico")
	(_node(_node(_tpage, "Enviada_12"), "Cancelar") as Button).pressed.emit()
	await _frames(1)
	_check(_last() == "trade_cancel" and int(_trades.requests[-1][1].trade) == 12, "cancelar envia")
	_trades.reply(200, {"error": "trade_closed"})
	await _frames(1)
	_check(_notice(_tpage, "TextoAvisoTrocas") == FakeTrades.MESSAGES.trade_closed and _last() == "trades_list", "recusa do servidor avisa e recarrega")
	_trades.reply(200, _doc(rows, 2))
	await _frames(1)

	# Troca concluída pelo amigo na consulta, com a tela aberta: anima também.
	rows = _trades.trades.duplicate(true)
	for r: Dictionary in rows:
		if int(r.id) == 14:
			r.status = "done"
			r.closed_at = int(Time.get_unix_time_from_system())
	_trades.refresh()
	_trades.reply(200, _doc(rows, 3))
	await _frames(1)
	_check(fx.visible, "a aceitação do amigo também anima")
	fx.call("skip")

	# Sair da aba para de acompanhar.
	_social.call("select_tab", "profile")
	await _frames(1)
	_check(not bool(_trades.get("_watching")), "fora da aba Trocas para de acompanhar")
	_title.call("back_to_title")
	await _frames(1)

	# Álbum online: cadeado, estado e "Cópias e trocas".
	_trades.refresh()
	_trades.reply(200, _doc(_trades.trades, 3, {"base1-4": 1}))
	_title.call("open_tcg")
	_answer_extras()
	await _frames(1)
	album.call("open_set", "base1")
	album.call("select_slot", 3)
	await _frames(2)
	_check(lock3.visible and not _node(_node(album, "Slot_0"), "Cadeado").visible, "cadeado só na carta reservada")
	var status := (_node(album, "CartaEstado") as Label).text
	_check(status.contains("1 reservada em troca"), "estado diz a reserva: " + status)
	var hbtn := _node(album, "BotaoHistorico") as Button
	_check(hbtn.visible and _node(album, "BotaoVitrine").visible and hbtn.position.x > _node(album, "BotaoVitrine").position.x,
		"Cópias ao lado da vitrine")
	_key(KEY_H)
	await _frames(2)
	_check(album.call("history_open") and _last() == "card_history" and str(_trades.requests[-1][1].card) == "base1-4", "H abre e pede as cópias")
	_check(_focus() == _node(album, "FecharHistorico"), "foco em Fechar")
	_trades.reply(200, {"copies": [{"serial_no": 120, "beta": false, "issued_at": 1765000000, "trades": 2, "locked": true},
		{"serial_no": 7, "beta": true, "issued_at": 1700000000, "trades": 0, "locked": false}]})
	await _frames(1)
	var c120 := _node(album, "Copia_120")
	var c7 := _node(album, "Copia_7")
	_check(c120 != null and c7 != null and (_node(c120, "Trocas") as Label).text == "Trocada 2 vezes" and _node(c120, "Cadeado") != null
		and (_node(c7, "Trocas") as Label).text == "Nunca trocada" and _node(c7, "Beta") != null, "cópias com série, trocas, cadeado e Beta")
	_check((_node(c120, "Desde") as Label).text.begins_with("Criada em ") and (_node(c120, "Desde") as Label).text.ends_with("/2025"), "data da cópia")
	_key(KEY_RIGHT)
	await _frames(1)
	_check(album.call("selected_card_id") == "base1-4", "setas não mexem no fichário com o histórico aberto")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not album.call("history_open") and album.call("current_set_id") == "base1" and not album.call("is_set_picker_open"), "Esc fecha só o histórico")
	# Falha ao buscar as cópias.
	album.call("open_history")
	_trades.reply(500, {})
	await _frames(1)
	_check((_node(album, "HistoricoAviso") as Label).text == FakeTrades.NETWORK_MESSAGE, "falha no histórico avisa")
	album.call("close_history")

	# Sem sessão de novo: o álbum volta a ser o de antes.
	auth.user_id = ""
	auth.access_token = ""
	album.call("refresh")
	await _frames(1)
	_check(not lock3.visible and not hbtn.visible and (_node(album, "CartaEstado") as Label).text == "Na coleção · x2", "álbum offline como antes")

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://check_online_trades_ui_settings.cfg"))
	_title.queue_free()
	friends.queue_free()
	chat.queue_free()
	_trades.queue_free()
	await _frames(2)
	print("check_online_trades_ui: ", "OK" if _fails == 0 else "FALHOU (%d)" % _fails)
	quit(_fails)
