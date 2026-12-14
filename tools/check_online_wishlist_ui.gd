extends SceneTree

## Online 10 (interface): lista de desejos e sugestões de troca, com serviços falsos (sem rede). Cobre: álbum sem sessão
## (nada muda), estrela e "Desejar"/"Não desejar" [H] (e X do controle) só nas cartas que faltam, contador, limite e
## recusa do servidor; a aba Procura no perfil do amigo (repetidas livres em dourado, reservada fora, vazio e falha);
## o bloco Sugestões da aba Trocas (textos no singular e com um lado vazio, carregando, vazio, proposta já preenchida e
## carta que sumiu das opções); e os dois defeitos da etapa 09 (texto das cópias encostado e aviso cortado).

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


const TradesPage := preload("res://scripts/online/trades_page.gd")

var _fails := 0
var _title: Node
var _social: Control
var _page: Control
var _tpage: Control
var _album: Control
var _trades: FakeTrades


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


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
		ev.pressed = pressed
		root.push_input(ev)


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _node(parent: Node, name: String) -> Control:
	return parent.find_child(name, true, false) as Control


func _text(parent: Node, name: String) -> String:
	return (_node(parent, name) as Label).text


func _last() -> String:
	return str(_trades.requests[-1][0]) if not _trades.requests.is_empty() else ""


func _friend(nick: String) -> Dictionary:
	return {"nickname": nick, "online": true, "playing": false, "dex": 25, "shiny": false, "skin": "", "seen_ago": 0.0}


func _doc(locked: Dictionary = {}) -> Dictionary:
	return {"trades": [], "locked": locked, "done_today": 0, "daily_limit": 5, "open_limit": 5}


func _options() -> Dictionary:
	return {"mine": [{"card_id": "base1-4", "serial_no": 120, "beta": false, "copies": 3},
		{"card_id": "base1-44", "serial_no": 88, "beta": false, "copies": 2}],
		"theirs": [{"card_id": "base1-58", "serial_no": 4051, "beta": false, "copies": 2},
		{"card_id": "base1-2", "serial_no": 77, "beta": false, "copies": 4}]}


func _wishes(n: int) -> Array:
	var out: Array = []
	for i in n:
		out.append("base1-%d" % (60 + i))
	return out


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	for id: String in ["base1-4", "base1-4", "base1-4", "base1-44", "base1-44", "base1-1"]:
		TcgCollection.grant_card(data, id)
	var settings: Node = root.get_node("GameSettings")
	settings.set("path", "user://check_online_wishlist_ui_settings.cfg")
	var auth: Node = root.get_node("OnlineAuth")
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)
	await _frames(3)
	_social = _title.get("_social")
	_page = _social.call("friends_page")
	_tpage = _social.call("trades_page")
	_album = _title.get("_tcg_album")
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

	# Sem sessão: a carta que falta fica como antes e H não faz nada.
	_title.call("open_tcg")
	await _frames(1)
	_album.call("open_set", "base1")
	_album.call("select_slot", 2)
	await _frames(1)
	var wish_btn := _node(_album, "BotaoDesejo") as Button
	_check(_album.call("selected_card_id") == "base1-3" and not wish_btn.visible and _trades.requests.is_empty(), "sem sessão: sem Desejar nem pedido")
	_check(_text(_album, "CartaEstado") == "Slot vazio · Vença runs para ganhar no Baú!", "estado como antes")
	_key(KEY_H)
	await _frames(1)
	_check(_trades.requests.is_empty(), "H sem sessão não pede nada")
	_title.call("back_to_title")
	await _frames(1)

	# Com sessão: abrir o álbum pede a lista; até chegar, o botão espera.
	auth.user_id = "eu"
	auth.access_token = "teste"
	prof.profile = {"nickname": "Treinador_1", "showcase": []}
	_title.call("open_tcg")
	await _frames(1)
	_check(_trades.requests.size() == 1 and _trades.requests[0] == ["wish_list", {"nickname": null}], "abrir o álbum pede os desejos")
	_album.call("open_set", "base1")
	_album.call("select_slot", 2)
	await _frames(1)
	_check(wish_btn.visible and wish_btn.disabled and wish_btn.text.begins_with("Carregando"), "antes da lista: esperando")
	# base1-1 é minha: mesmo se o servidor ainda a listasse, não ganha estrela.
	_trades.reply(200, {"wishes": ["base1-3", "base1-1"]})
	await _frames(1)
	var star2 := _node(_node(_album, "Slot_2"), "Desejo")
	var star0 := _node(_node(_album, "Slot_0"), "Desejo")
	var star4 := _node(_node(_album, "Slot_4"), "Desejo")
	_check(star2.visible and not star0.visible and not star4.visible, "estrela só na carta desejada que falta")
	_check(wish_btn.text == "Não desejar   [H]" and not wish_btn.disabled, "botão Não desejar: " + wish_btn.text)
	var status := _text(_album, "CartaEstado")
	_check(status.contains("Desejos 2/20") and status.begins_with("Desejada"), "contador: " + status)
	_check(_text(_album, "SeloCartaVazia") == "DESEJADA" and _node(_album, "DesejoGrande").visible, "estrela na carta grande")
	_album.call("select_slot", 0)
	await _frames(1)
	_check(not wish_btn.visible and _node(_album, "BotaoHistorico").visible, "carta obtida: Cópias, não Desejar")
	_album.call("select_slot", 4)
	await _frames(1)
	_check(wish_btn.text == "Desejar   [H]" and _text(_album, "SeloCartaVazia") == "NÃO OBTIDA", "carta não desejada")
	_key(KEY_H)
	await _frames(1)
	_check(_trades.requests[-1] == ["wish_set", {"card": "base1-5", "wanted": true}], "H deseja")
	_check(wish_btn.disabled and wish_btn.text == "Salvando...", "salvando")
	_trades.reply(200, {"wishes": ["base1-3", "base1-5"]})
	await _frames(1)
	_check(star4.visible and wish_btn.text == "Não desejar   [H]" and _text(_album, "CartaEstado").contains("Desejos 2/20"), "desejada")
	_pad(JOY_BUTTON_X)
	await _frames(1)
	_check(_trades.requests[-1] == ["wish_set", {"card": "base1-5", "wanted": false}], "X do controle tira")
	_trades.reply(200, {"wishes": ["base1-3"]})
	await _frames(1)
	_check(not star4.visible and _text(_album, "CartaEstado").contains("Desejos 1/20"), "saiu da lista")
	# Lista cheia: avisa sem pedir.
	var n := _trades.requests.size()
	_trades.request_wishes()
	_trades.reply(200, {"wishes": _wishes(20)})
	await _frames(1)
	_check(_text(_album, "CartaEstado").begins_with("Lista cheia") and _text(_album, "CartaEstado").contains("20/20"), "lista cheia")
	_key(KEY_H)
	await _frames(1)
	_check(_trades.requests.size() == n + 1 and _text(_album, "CartaEstado") == FakeTrades.MESSAGES.wish_limit, "acima do limite só avisa")
	# Recusa do servidor (a carta chegou por troca nesse meio-tempo).
	_trades.request_wishes()
	_trades.reply(200, {"wishes": []})
	await _frames(1)
	_key(KEY_H)
	await _frames(1)
	_trades.reply(200, {"error": "already_owned"})
	await _frames(1)
	_check(_text(_album, "CartaEstado") == FakeTrades.MESSAGES.already_owned and not wish_btn.disabled, "recusa aparece no estado")
	_check(_last() == "trades_list", "recusa recarrega as trocas")
	_trades.reply(200, _doc({"base1-44": 1}))
	await _frames(1)
	# "Cópias e trocas": o texto explicativo não encosta no primeiro cartão.
	_album.call("select_slot", 3)
	_album.call("open_history")
	_trades.reply(200, {"copies": [{"serial_no": 120, "beta": false, "issued_at": 1765000000, "trades": 0, "locked": false}]})
	await _frames(2)
	var about := _node(_album, "HistoricoExplica") as Label
	var first := _node(_album, "Copia_120")
	var gap := first.global_position.y - (about.global_position.y + float(about.get_line_count() * about.get_line_height()))
	_check(gap >= 8.0, "folga entre o texto e a primeira cópia: %.0f" % gap)
	_album.call("close_history")
	_title.call("back_to_title")
	await _frames(1)

	# Perfil do amigo: aba Procura com as repetidas livres em dourado.
	_trades.requests.clear()
	friends.refresh()
	friends.reply(200, {"friends": [_friend("Ana"), _friend("Bia")], "incoming": [], "outgoing": [], "blocked": []})
	if _last() == "trades_list":
		_trades.reply(200, _doc({"base1-44": 1}))
	_title.call("open_social")
	_social.call("select_tab", "friends")
	await _frames(2)
	while _trades.busy():
		_trades.reply(200, _doc({"base1-44": 1}) if _last() == "trades_list" else {"suggestions": []})
	(_node(_page, "Amigo_Ana") as Button).pressed.emit()
	friends.reply(200, {"nickname": "Ana", "showcase": [], "unique_cards": 3.0, "total_copies": 5.0, "catalog_total": 309.0,
		"runs": 2.0, "online": true, "playing": false, "dex": 25.0, "shiny": false, "skin": "", "seen_ago": 0.0})
	await _frames(2)
	_check(_trades.requests[-1] == ["wish_list", {"nickname": "Ana"}], "perfil pede o que a amiga procura")
	var tab_wish := _node(_page, "AbaProcura") as Button
	var tab_show := _node(_page, "AbaVitrine") as Button
	_check(tab_wish.is_visible_in_tree() and tab_show.is_visible_in_tree() and _page.call("profile_mode") == "showcase", "abas no perfil")
	# base1-4: 3 cópias (livre); base1-44: 2 com 1 reservada (fora); base1-1: 1 cópia (fora); base1-3: não tenho.
	_trades.reply(200, {"wishes": ["base1-3", "base1-44", "base1-4", "base1-1"]})
	await _frames(1)
	_check(tab_wish.text == "Procura · 4" and _node(tab_wish, "SeloProcura").visible
		and (_node(tab_wish, "SeloProcura").get_node("Numero") as Label).text == "1", "aba com o total e o selo: " + tab_wish.text)
	var pv_trade := _node(_page, "TrocaPerfil") as Button
	pv_trade.grab_focus()
	_key(KEY_UP)
	await _frames(1)
	_check(_focus() == tab_show, "de Propor troca, cima vai à aba Vitrine")
	_key(KEY_RIGHT)
	await _frames(1)
	_check(_focus() == tab_wish, "direita vai a Procura")
	_key(KEY_ENTER)
	await _frames(2)
	var grid := _node(_page, "GradeProcura")
	_check(_page.call("profile_mode") == "wishes" and grid.is_visible_in_tree() and grid.get_child_count() == 4, "grade com as 4")
	_check(not _node(_page, "Vitrine0").visible and _text(_page, "TituloVitrine") == "PROCURA", "vitrine escondida")
	var cell := grid.get_child(0) as Control
	_check(cell.name == "Procura_base1-4" and _node(cell, "Repetida") != null, "repetida livre primeiro, com selo")
	_check(_node(_node(_page, "Procura_base1-44"), "Repetida") == null and _node(_node(_page, "Procura_base1-1"), "Repetida") == null,
		"reservada e cópia única sem destaque")
	_check(_text(_page, "DicaVitrine").begins_with("Em dourado: 1 que você tem repetida"), "dica: " + _text(_page, "DicaVitrine"))
	_key(KEY_DOWN)
	await _frames(1)
	_check(_focus() == _node(_page, "MensagemPerfil"), "baixo da Procura vai a Mensagem")
	tab_show.pressed.emit()
	await _frames(1)
	_check(_node(_page, "Vitrine0").visible and not grid.is_visible_in_tree(), "volta à vitrine")
	_social.call("back")
	await _frames(1)
	# Bia: lista vazia; depois falha.
	(_node(_page, "Amigo_Bia") as Button).pressed.emit()
	friends.reply(200, {"nickname": "Bia", "showcase": [], "unique_cards": 1.0, "total_copies": 1.0, "catalog_total": 309.0,
		"runs": 0.0, "online": true, "playing": false, "dex": 4.0, "shiny": false, "skin": "", "seen_ago": 0.0})
	await _frames(1)
	_page.call("set_profile_mode", "wishes")
	await _frames(1)
	_check(_text(_page, "AvisoProcura").begins_with("Buscando o que Bia procura"), "carregando")
	_trades.reply(200, {"wishes": []})
	await _frames(1)
	_check(_text(_page, "AvisoProcura") == "Bia ainda não marcou cartas como desejadas." and grid.get_child_count() == 0, "vazio")
	_social.call("back")
	await _frames(1)
	(_node(_page, "Amigo_Bia") as Button).pressed.emit()
	friends.reply(200, {"nickname": "Bia", "showcase": [], "unique_cards": 1.0, "total_copies": 1.0, "catalog_total": 309.0,
		"runs": 0.0, "online": true, "playing": false, "dex": 4.0, "shiny": false, "skin": "", "seen_ago": 0.0})
	await _frames(1)
	_trades.reply(500, {})
	await _frames(1)
	_page.call("set_profile_mode", "wishes")
	await _frames(1)
	_check(_last() == "wish_list" and _text(_page, "AvisoProcura").begins_with("Buscando"), "Procura depois da falha pede de novo")
	_trades.reply(200, {"error": "not_friend"})
	await _frames(1)
	_check(_text(_page, "AvisoProcura").begins_with(FakeTrades.MESSAGES.not_friend), "falha aparece: " + _text(_page, "AvisoProcura"))
	while _trades.busy():
		_trades.reply(200, _doc({"base1-44": 1}))
	_social.call("back")
	await _frames(1)

	# Textos das sugestões: plural, singular e um lado vazio.
	var two := {"nickname": "Ana", "get": ["a", "b", "c", "d"], "give": [{"card_id": "x", "wished": true},
		{"card_id": "y", "wished": false}, {"card_id": "z", "wished": true}, {"card_id": "w", "wished": false},
		{"card_id": "v", "wished": false}, {"card_id": "u", "wished": false}, {"card_id": "t", "wished": false}]}
	_check(TradesPage.suggestion_text(two) == "Ana tem 4 cartas que você deseja; você tem 7 repetidas que faltam para ele.",
		"plural: " + TradesPage.suggestion_text(two))
	_check(TradesPage.wished_text(two) == "2 delas estão na lista de desejos dele.", "desejadas: " + TradesPage.wished_text(two))
	var one := {"nickname": "Bia", "get": ["a"], "give": [{"card_id": "x", "wished": true}]}
	_check(TradesPage.suggestion_text(one) == "Bia tem 1 carta que você deseja; você tem 1 repetida que falta para ele."
		and TradesPage.wished_text(one) == "Uma delas está na lista de desejos dele.", "singular: " + TradesPage.suggestion_text(one))
	var only_get := {"nickname": "Cris", "get": ["a", "b"], "give": []}
	_check(TradesPage.suggestion_text(only_get) == "Cris tem 2 cartas que você deseja; você não tem repetidas que faltam para ele."
		and TradesPage.wished_text(only_get) == "", "sem o meu lado: " + TradesPage.suggestion_text(only_get))
	var only_give := {"nickname": "Duda", "get": [], "give": [{"card_id": "x", "wished": true}, {"card_id": "y", "wished": false}]}
	_check(TradesPage.suggestion_text(only_give) == "Duda não tem repetidas que você deseja; você tem 2 repetidas que faltam para ele.",
		"sem o lado dele: " + TradesPage.suggestion_text(only_give))

	# Aba Trocas: pede a lista e depois as sugestões; carregando e vazio.
	_trades.requests.clear()
	_social.call("select_tab", "trades")
	await _frames(1)
	_check(_trades.requests.size() == 1 and _last() == "trades_list" and _trades.busy(), "aba pede a lista primeiro")
	_trades.reply(200, _doc({"base1-44": 1}))
	await _frames(1)
	_check(_last() == "trade_suggestions", "depois as sugestões")
	var note := _node(_tpage, "SemSugestoes")
	_check(note != null and (note.get_meta("label") as Label).text.begins_with("Buscando trocas"), "carregando sugestões")
	_trades.reply(200, {"suggestions": []})
	await _frames(1)
	_check((note.get_meta("label") as Label).text.contains("Desejar [H]"), "vazio explica como desejar")
	# Atualizar pede as duas de novo.
	(_node(_tpage, "AtualizarTrocas") as Button).pressed.emit()
	_check(_last() == "trades_list", "Atualizar pede a lista")
	_trades.reply(200, _doc({"base1-44": 1}))
	_check(_last() == "trade_suggestions", "Atualizar pede as sugestões")
	_trades.reply(200, {"suggestions": [
		{"nickname": "Ana", "get": ["base1-58", "base1-2"], "give": [{"card_id": "base1-4", "wished": true}]},
		{"nickname": "Bia", "get": [], "give": [{"card_id": "base1-4", "wished": true}]},
		{"nickname": "Cris", "get": ["base1-99"], "give": []}]})
	await _frames(2)
	var ana := _node(_tpage, "Sugestao_Ana")
	_check(ana != null and _node(_tpage, "Sugestao_Bia") != null and _node(_tpage, "Sugestao_Cris") != null, "uma linha por amigo")
	_check(_text(ana, "Resumo") == "Ana tem 2 cartas que você deseja; você tem 1 repetida que falta para ele."
		and _text(ana, "Desejadas") == "Uma delas está na lista de desejos dele.", "texto da linha")
	var go := _node(ana, "Propor") as Button
	_tpage.call("focus_default")
	await _frames(1)
	_check(_focus() == go, "sem recebidas, o foco começa em Propor da primeira sugestão")
	_key(KEY_DOWN)
	await _frames(1)
	_check(_focus() == _node(_node(_tpage, "Sugestao_Bia"), "Propor"), "baixo vai à próxima sugestão")
	_key(KEY_UP)
	await _frames(1)

	# Propor com as duas cartas: abre direto na revisão.
	_key(KEY_ENTER)
	await _frames(1)
	var proposer: Control = _tpage.call("proposer")
	_check(proposer.visible and _last() == "trade_options" and _tpage.call("is_modal"), "Propor abre a proposta por cima da aba")
	_key(KEY_E)
	await _frames(1)
	_check(_social.call("current_tab") == "trades", "com a proposta aberta, E não troca de aba")
	_trades.reply(200, _options())
	await _frames(2)
	var review: Control = proposer.call("review")
	_check(proposer.call("state") == "review" and _focus() == review.get("cancel_button"), "sugestão completa: revisão, foco em Cancelar")
	_check((_node(review.get("mine"), "SerieCarta") as Label).text == "Cópia nº 120"
		and (_node(review.get("theirs"), "SerieCarta") as Label).text == "Cópia nº 4.051", "as cartas sugeridas")
	(review.get("ok_button") as Button).pressed.emit()
	await _frames(1)
	_check(_last() == "trade_propose" and str(_trades.requests[-1][1].give_card) == "base1-4"
		and str(_trades.requests[-1][1].want_card) == "base1-58", "envia a sugestão")
	var now := int(Time.get_unix_time_from_system())
	_trades.reply(200, {"trades": [{"id": 40, "nickname": "Ana", "sent": true, "status": "open", "expires_at": now + 86000,
		"closed_at": null, "give": {"card_id": "base1-4", "serial_no": 120, "beta": false},
		"get": {"card_id": "base1-58", "serial_no": 4051, "beta": false}}], "locked": {"base1-4": 1, "base1-44": 1},
		"done_today": 0, "daily_limit": 5, "open_limit": 5})
	await _frames(2)
	_check(not proposer.visible and _text(_tpage, "TextoAvisoTrocas").begins_with("Proposta enviada para Ana"), "enviada: fecha e avisa")
	_check(_last() == "trade_suggestions" and _node(_tpage, "Enviada_40") != null, "pede sugestões de novo; proposta em Enviadas")
	_trades.reply(200, {"suggestions": [
		{"nickname": "Ana", "get": ["base1-58"], "give": [{"card_id": "base1-44", "wished": false}]},
		{"nickname": "Bia", "get": [], "give": [{"card_id": "base1-4", "wished": true}]},
		{"nickname": "Cris", "get": ["base1-99"], "give": []}]})
	await _frames(2)

	# Sem a carta dele: escolhe a dele (a minha já vem).
	var bia_go := _node(_node(_tpage, "Sugestao_Bia"), "Propor") as Button
	bia_go.pressed.emit()
	_trades.reply(200, _options())
	await _frames(2)
	_check(proposer.call("state") == "theirs", "lado dele vazio: escolhe a carta dele")
	_social.call("back")
	await _frames(1)
	_check(proposer.call("state") == "mine", "Esc volta para a minha (já escolhida)")
	_social.call("back")
	await _frames(2)
	_check(not proposer.visible and _focus() == bia_go, "fecha e o foco volta ao Propor")
	# A carta dele sumiu das opções e eu não tenho sugestão: começa pela minha.
	var cris_go := _node(_node(_tpage, "Sugestao_Cris"), "Propor") as Button
	cris_go.pressed.emit()
	_trades.reply(200, _options())
	await _frames(2)
	_check(proposer.call("state") == "mine", "carta sugerida indisponível: abre sem ela")
	var picker: Control = proposer.call("picker")
	(_node(picker, "Carta_base1-4") as Button).pressed.emit()
	await _frames(2)
	_check(proposer.call("state") == "theirs", "depois da minha, escolhe a dele")
	proposer.call("close")
	await _frames(1)
	# A minha sugerida sumiu, a dele continua: começa pela minha e depois vai direto à revisão.
	(_node(_node(_tpage, "Sugestao_Ana"), "Propor") as Button).pressed.emit()
	var opts := _options()
	opts.mine = [opts.mine[0]]
	_trades.reply(200, opts)
	await _frames(2)
	_check(proposer.call("state") == "mine", "minha sugerida indisponível: escolhe a minha")
	(_node(picker, "Carta_base1-4") as Button).pressed.emit()
	await _frames(2)
	_check(proposer.call("state") == "review", "a dele sugerida continua: revisão")
	proposer.call("close")
	await _frames(1)

	# Aviso de troca concluída: quebra a linha em vez de cortar.
	_tpage.call("_set_notice", "Troca com Treinador_Longo1 concluída! A carta nova já está no álbum.", false)
	_tpage.call("repaint")
	await _frames(2)
	var notice := _node(_tpage, "TextoAvisoTrocas") as Label
	_check(notice.text_overrun_behavior == TextServer.OVERRUN_NO_TRIMMING and notice.autowrap_mode != TextServer.AUTOWRAP_OFF
		and notice.get_line_count() <= 2, "aviso inteiro em até 2 linhas (%d)" % notice.get_line_count())
	var box := _node(_tpage, "AvisoTrocas")
	_check(box.size.y <= 40.0 and box.position.y + box.size.y <= _node(_tpage, "RolagemTrocas").position.y, "aviso não invade a lista")

	# Sem sessão: nada de sugestões nem de desejos.
	auth.user_id = ""
	auth.access_token = ""
	_social.call("select_tab", "profile")
	_title.call("back_to_title")
	_title.call("open_tcg")
	await _frames(1)
	_album.call("open_set", "base1")
	_album.call("select_slot", 2)
	await _frames(1)
	_check(not wish_btn.visible and not star2.visible, "sem sessão de novo: álbum como antes")

	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://check_online_wishlist_ui_settings.cfg"))
	_title.queue_free()
	friends.queue_free()
	chat.queue_free()
	_trades.queue_free()
	await _frames(2)
	print("check_online_wishlist_ui: ", "OK" if _fails == 0 else "FALHOU (%d)" % _fails)
	quit(_fails)
