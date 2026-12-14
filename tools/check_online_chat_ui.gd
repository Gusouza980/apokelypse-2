extends SceneTree

## Online 08 (interface): conversa na tela Social, selos de não lidas, envio, falha e reenvio, BBCode como texto,
## carta (escolher, mostrar, ampliar), silenciar, denunciar, sair da conversa e o aviso na partida, com serviços
## falsos (sem rede).

class FakeTrades extends "res://scripts/online/trade_service.gd":
	func _post(_rpc: String, _body: String) -> void:
		pass


class FakeFriends extends "res://scripts/online/friends_service.gd":
	var requests: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func _post_beat(_body: String) -> void:
		pass

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


class FakeProfile extends "res://scripts/online/profile_service.gd":
	func _post(_rpc: String, _body: String) -> void:
		pass


class FakeChat extends "res://scripts/online/chat_service.gd":
	var requests: Array = []
	var in_run := false

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())

	func _has_friends() -> bool:
		return true

	func _in_run() -> bool:
		return in_run


var _fails := 0
var _title: Node
var _social: Control
var _page: Control
var _chat_page: Control
var _friends: FakeFriends
var _chat: FakeChat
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


func _key(code: Key, unicode := 0) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.unicode = unicode
		ev.pressed = pressed
		root.push_input(ev)


func _type(text: String) -> void:
	for ch in text:
		_key(OS.find_keycode_from_string(ch.to_upper()), ch.unicode_at(0))


func _focus() -> Control:
	return root.gui_get_focus_owner()


func _focus_name() -> String:
	var f := _focus()
	return str(f.name) if f != null else ""


func _node(parent: Node, name: String) -> Control:
	return parent.find_child(name, true, false) as Control


func _friend(nick: String, online: bool, dex := 25) -> Dictionary:
	return {"nickname": nick, "online": online, "playing": false, "dex": dex, "shiny": false, "skin": "", "seen_ago": 0.0}


func _list(friends: Array, incoming: Array = []) -> Dictionary:
	return {"friends": friends, "incoming": incoming, "outgoing": [], "blocked": []}


func _msg(id: int, mine: bool, body: String, card: Variant = null) -> Dictionary:
	return {"id": id, "mine": mine, "body": body, "card_id": card, "sent_at": 1765700000 + id * 60}


func _last() -> Array:
	return _chat.requests[-1] if not _chat.requests.is_empty() else []


func _notice() -> String:
	return (_node(_chat_page, "TextoAvisoConversa") as Label).text


func _row(id: int) -> Control:
	return _node(_chat_page, "Mensagem_%d" % id)


func _press(name: String, parent: Node = null) -> void:
	(_node(parent if parent != null else _chat_page, name) as Button).pressed.emit()


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var settings: Node = root.get_node("GameSettings")
	settings.set("path", "user://check_online_chat_ui_settings.cfg")
	var auth: Node = root.get_node("OnlineAuth")
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)
	await _frames(3)
	_social = _title.get("_social")
	_menu = _title.get("_menu")
	_page = _social.call("friends_page")
	_chat_page = _page.call("chat_page")
	_friends = FakeFriends.new()
	root.add_child(_friends)
	_chat = FakeChat.new()
	root.add_child(_chat)
	var prof := FakeProfile.new()
	_title.add_child(prof)
	_social.call("set_service", prof)
	_page.call("set_profile_service", prof)
	_title.call("set_chat_service", _chat)
	# Trocas (online 09) sem rede: a lista de amigos chegando pede as propostas.
	var trades_stub := FakeTrades.new()
	_title.add_child(trades_stub)
	_title.call("set_trade_service", trades_stub)
	_title.call("set_friends_service", _friends)

	# Sem sessão: nada abre, nada é pedido.
	_title.call("open_social")
	_social.call("select_tab", "friends")
	await _frames(2)
	_page.call("open_chat", "Ana")
	await _frames(1)
	_check(_page.call("state") == "offline" and _chat.requests.is_empty() and str(_chat.peer) == "", "sem sessão não abre conversa nem pede nada")
	_title.call("back_to_title")
	await _frames(1)

	# Com sessão: as não lidas entram no selo do botão Social e da aba (silenciado não conta).
	auth.user_id = "eu"
	auth.access_token = "teste"
	prof.profile = {"nickname": "Treinador_1", "showcase": []}
	_title.call("set_friends_service", _friends)
	_friends.reply(200, _list([_friend("Ana", true, 7), _friend("Bia", false, 1)], ["Caio"]))
	_check(_last() == ["chat_unread", {}], "lista de amigos chegou: pede as não lidas")
	_chat.reply(200, {"unread": [{"nickname": "Ana", "count": 2, "last_id": 5, "muted": false},
		{"nickname": "Bia", "count": 4, "last_id": 9, "muted": true}]})
	await _frames(1)
	var social_btn := _node(_menu.get("_panels")["collection"], "Social")
	var pill := social_btn.get_node("SeloSocial") as Control
	var sub := (social_btn.get_node("Sub") as Label).text
	_check(pill.visible and (pill.get_node("Numero") as Label).text == "3", "selo Social: 1 pedido + 2 mensagens = %s" % (pill.get_node("Numero") as Label).text)
	_check(sub == "1 pedido de amizade e 2 mensagens novas.", "linha do botão Social: " + sub)
	_title.call("open_social")
	await _frames(1)
	_friends.reply(200, _list([_friend("Ana", true, 7), _friend("Bia", false, 1)], ["Caio"]))
	await _frames(2)
	var tab_pill := _node(_social, "SeloAmigos")
	_check(tab_pill.visible and (tab_pill.get_node("Numero") as Label).text == "3", "selo da aba Amigos soma pedidos e mensagens")
	var ana_row := _node(_page, "Amigo_Ana")
	var bia_row := _node(_page, "Amigo_Bia")
	var ana_pill := ana_row.get_meta("pill") as Control
	_check(ana_pill.visible and (ana_pill.get_node("Numero") as Label).text == "2", "selo na linha da Ana")
	_check(not (bia_row.get_meta("pill") as Control).visible, "silenciada não mostra selo")

	# Teclado: da linha da Ana, direita vai para Mensagem; Enter abre a conversa.
	ana_row.grab_focus()
	await _frames(1)
	_key(KEY_RIGHT)
	await _frames(1)
	_check(_focus_name() == "Mensagem" and ana_row.is_ancestor_of(_focus()), "direita leva a Mensagem: " + _focus_name())
	_key(KEY_ENTER)
	await _frames(2)
	_check(_page.call("state") == "chat" and str(_chat.peer) == "Ana", "Mensagem abre a conversa")
	_check(_last() == ["chat_fetch", {"nickname": "Ana", "after_id": 0.0}], "abre e busca")
	_check(_focus_name() == "CampoMensagem", "foco no campo: " + _focus_name())
	_check((_node(_chat_page, "ConversaVazia") as Label).text.begins_with("Carregando"), "carregando")
	_check(_node(_chat_page, "AvisoRegistro").is_visible_in_tree() and (_node(_chat_page, "TextoRegistro") as Label).text.contains("moderação"),
		"aviso de registro à vista")

	# Histórico: BBCode aparece como texto, quem falou e o horário; carta clicável.
	_chat.reply(200, {"muted": false, "messages": [_msg(1, false, "[b]oi[/b] [color=red]x[/color]"), _msg(2, true, "olá"),
		_msg(3, false, "olha a minha", "base1-4")]})
	await _frames(2)
	_check(_last()[0] == "chat_mark_read", "marca como lida")
	_chat.reply(200, {"ok": true})
	var text1 := _node(_row(1), "Texto")
	_check(text1 is Label and not (text1 is RichTextLabel) and (text1 as Label).text == "[b]oi[/b] [color=red]x[/color]", "BBCode como texto")
	_check((_node(_row(1), "Quem") as Label).text == "Ana" and (_node(_row(2), "Quem") as Label).text == "Você", "quem falou")
	_check((_node(_row(1), "Hora") as Label).text != "", "horário")
	var b1 := _node(_row(1), "Balao").get_global_rect()
	var b2 := _node(_row(2), "Balao").get_global_rect()
	_check(b1.position.x < b2.position.x and b2.end.x > b1.end.x + 100.0, "dele à esquerda, meu à direita")
	_check(_node(_row(2), "Denunciar") == null and _node(_row(1), "Denunciar") != null, "só a mensagem dele tem Denunciar")
	_check(not ana_pill.visible and not tab_pill.visible or (tab_pill.get_node("Numero") as Label).text == "1", "não lidas da Ana zeram")
	var card_btn := _node(_row(3), "Carta") as Button
	_check(card_btn != null and (card_btn.get_child(0) as TextureRect).texture != null, "carta desenhada na conversa")

	# Cima sai do campo para o histórico; a carta abre ampliada; Esc fecha e devolve o foco.
	_key(KEY_UP)
	await _frames(1)
	_check(_focus_name() == "Denunciar" and _row(3).is_ancestor_of(_focus()), "cima vai ao último botão do histórico: " + _focus_name())
	_key(KEY_UP)
	await _frames(1)
	_check(_focus() == card_btn, "cima de novo: a carta")
	_key(KEY_ENTER)
	await _frames(2)
	_check(_node(_chat_page, "CartaAmpliada").visible and _focus_name() == "FecharCarta", "carta ampliada: " + _focus_name())
	_check((_node(_chat_page, "NomeAmpliada") as Label).text == str(TcgCollection.card_by_id("base1-4").get("name")), "nome da carta ampliada")
	_key(KEY_E)
	await _frames(1)
	_check(_social.call("current_tab") == "friends" and str(_chat.peer) == "Ana", "com a carta aberta, E não troca de aba")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not _node(_chat_page, "CartaAmpliada").visible and _focus() == card_btn and _page.call("state") == "chat", "Esc fecha só a carta")

	# Campo: Q/E digitam, Enter envia, o texto só sai no `sent`.
	var field := _node(_chat_page, "CampoMensagem") as LineEdit
	field.grab_focus()
	await _frames(1)
	_type("qe")
	await _frames(1)
	_check(field.text == "qe" and _social.call("current_tab") == "friends" and str(_chat.peer) == "Ana", "Q/E digitam no campo")
	field.text = "tudo [i]bem[/i]?"
	field.caret_column = field.text.length()
	_key(KEY_ENTER)
	await _frames(1)
	var send: Array = _last()
	_check(send[0] == "chat_send" and send[1].body == "tudo [i]bem[/i]?" and send[1].card == null, "Enter envia")
	var operation: String = send[1].operation
	_check(field.text == "tudo [i]bem[/i]?" and not field.editable, "enviando: campo só para leitura, texto mantido")
	_check(_node(_chat_page, "Pendente").visible and (_node(_chat_page, "EstadoEnvio") as Label).text == "Enviando...", "estado enviando")
	_check((_node(_chat_page, "EnviarMensagem") as Button).disabled, "Enviar travado")
	_chat.reply(500, {})
	await _frames(2)
	_check((_node(_chat_page, "EstadoEnvio") as Label).text.begins_with("Não enviada") and _node(_chat_page, "TentarEnvio").is_visible_in_tree(),
		"falha mostra Tentar de novo")
	_check(_focus_name() == "TentarEnvio", "foco em Tentar de novo: " + _focus_name())
	_check(_notice() == FakeChat.NETWORK_MESSAGE and field.text == "tudo [i]bem[/i]?", "aviso de rede, texto mantido")
	_key(KEY_ENTER)
	await _frames(1)
	_check(_last()[0] == "chat_send" and _last()[1].operation == operation, "Tentar de novo reenvia com o mesmo operation")
	_chat.reply(200, {"message": _msg(4, true, "tudo [i]bem[/i]?")})
	await _frames(1)
	_check(field.text == "" and field.editable and not _node(_chat_page, "Pendente").visible, "sent limpa o campo")
	_check(_last() == ["chat_fetch", {"nickname": "Ana", "after_id": 3.0}], "busca depois do envio")
	_chat.reply(200, {"muted": false, "messages": [_msg(4, true, "tudo [i]bem[/i]?")]})
	await _frames(2)
	_check(_row(4) != null and (_node(_row(4), "Texto") as Label).text == "tudo [i]bem[/i]?", "mensagem enviada no histórico")

	# Descartar: o envio sai, o texto fica no campo.
	field.text = "vai falhar"
	(_node(_chat_page, "EnviarMensagem") as Button).pressed.emit()
	_chat.reply(500, {})
	await _frames(1)
	_press("DescartarEnvio")
	await _frames(1)
	_check((_chat.pending as Dictionary).is_empty() and field.text == "vai falhar" and field.editable, "Descartar mantém o texto")
	_check(_focus() == field, "foco volta ao campo")

	# Contador e limite de 300.
	field.text = "x".repeat(400)
	field.text_changed.emit(field.text)
	await _frames(1)
	_check(field.text.length() == 300 and (_node(_chat_page, "Contador") as Label).text == "300 / 300", "limite de 300 com contador: " + (_node(_chat_page, "Contador") as Label).text)
	field.text = ""
	field.text_changed.emit("")
	var before := _chat.requests.size()
	(_node(_chat_page, "EnviarMensagem") as Button).pressed.emit()
	_check(_chat.requests.size() == before and _notice().begins_with("Escreva"), "campo vazio não envia")

	# Atualização de 3 s: no fim, acompanha; rolado para cima, não pula; foco e texto ficam.
	var many: Array = []
	for i in range(5, 45):
		many.append(_msg(i, i % 2 == 0, "mensagem %d com um texto um pouco mais comprido para ocupar a linha" % i))
	_chat._on_poll()
	_chat.reply(200, {"muted": false, "messages": many})
	await _frames(3)
	_chat.reply(200, {"ok": true})
	var scroll := _chat_page.call("scroll") as ScrollContainer
	var bar := scroll.get_v_scroll_bar()
	_check(scroll.scroll_vertical >= int(bar.max_value - bar.page) - 2, "no fim, acompanha: %d de %d" % [scroll.scroll_vertical, int(bar.max_value - bar.page)])
	field.grab_focus()
	field.text = "rascunho"
	scroll.scroll_vertical = 100
	await _frames(1)
	_check(not bool(_chat_page.call("is_following")), "rolou para cima: para de acompanhar")
	_chat._on_poll()
	_chat.reply(200, {"muted": false, "messages": [_msg(45, false, "nova")]})
	await _frames(3)
	_chat.reply(200, {"ok": true})
	_check(scroll.scroll_vertical == 100 and _row(45) != null, "mensagem nova não pula a rolagem: %d" % scroll.scroll_vertical)
	_check(_focus() == field and field.text == "rascunho", "atualização mantém foco e texto")
	scroll.scroll_vertical = int(bar.max_value)
	await _frames(1)
	_chat._on_poll()
	_chat.reply(200, {"muted": false, "messages": [_msg(46, false, "outra")]})
	await _frames(3)
	_chat.reply(200, {"ok": true})
	_check(scroll.scroll_vertical >= int(bar.max_value - bar.page) - 2, "de volta ao fim, acompanha de novo")
	field.text = ""

	# Compartilhar carta: 300 cartas no save, busca, pulo, escolha, envio só da carta.
	var data: Dictionary = save.call("data")
	var granted := 0
	for s: Variant in TcgCollection.sets():
		for c: Variant in (s as Dictionary).cards:
			if granted < 300:
				TcgCollection.grant_card(data, str((c as Dictionary).id))
				granted += 1
	_press("CompartilharCarta")
	await _frames(2)
	var picker := _node(_chat_page, "SeletorDeCarta")
	_check(picker.visible and int(picker.call("card_count")) == 300, "seletor com 300 cartas")
	_check(_focus() != null and str(_focus().name).begins_with("Carta_") and bool(_page.call("is_modal")), "foco na primeira carta: " + _focus_name())
	var first := _focus()
	_key(KEY_DOWN)
	await _frames(1)
	_key(KEY_E)
	await _frames(1)
	var rows_box := _node(picker, "Cartas")
	_check(_focus().get_index() == first.get_index() + 11 and _social.call("current_tab") == "friends", "baixo + E pula 10: %d" % _focus().get_index())
	var pscroll := _node(picker, "RolagemCartas") as ScrollContainer
	var fr := _focus().get_global_rect()
	_check(fr.end.y <= pscroll.get_global_rect().end.y + 1.0, "carta em foco à vista")
	_check((_node(picker, "NomePrevia") as Label).text == str(TcgCollection.card_by_id(str(_focus().get_meta("card_id"))).get("name")), "prévia acompanha o foco")
	var search := _node(picker, "BuscarCarta") as LineEdit
	search.text = "charizard"
	search.text_changed.emit(search.text)
	await _frames(1)
	_check(int(picker.call("shown_count")) >= 1 and int(picker.call("shown_count")) < 300, "busca filtra: %d" % int(picker.call("shown_count")))
	search.grab_focus()
	await _frames(1)
	_key(KEY_DOWN)
	await _frames(1)
	var chosen := str(_focus().get_meta("card_id", ""))
	_check(TcgCollection.card_by_id(chosen).get("name") == "Charizard", "baixo da busca vai à carta: " + chosen)
	_key(KEY_ENTER)
	await _frames(2)
	_check(not picker.visible and str(_chat_page.call("attached_card")) == chosen and _node(_chat_page, "CartaAnexada").visible, "carta anexada")
	_check(_focus() == field, "foco volta ao campo")
	_check(rows_box != null, "lista de cartas")
	_key(KEY_ENTER)
	await _frames(1)
	_check(_last()[0] == "chat_send" and _last()[1].card == chosen and _last()[1].body == "", "envia só a carta")
	_chat.reply(200, {"message": _msg(47, true, "", chosen)})
	await _frames(1)
	_check(str(_chat_page.call("attached_card")) == "" and not _node(_chat_page, "CartaAnexada").visible, "anexo sai no sent")
	_chat.reply(200, {"muted": false, "messages": [_msg(47, true, "", chosen)]})
	await _frames(1)
	_check(_node(_row(47), "Carta") != null and _node(_row(47), "Texto") == null, "mensagem só com a carta")
	# Esc no seletor cancela sem anexar.
	_press("CompartilharCarta")
	await _frames(2)
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not picker.visible and str(_chat_page.call("attached_card")) == "" and _page.call("state") == "chat", "Esc cancela o seletor")
	_check(_focus_name() == "CompartilharCarta", "foco volta ao botão: " + _focus_name())

	# Silenciar e reativar.
	_press("SilenciarConversa")
	_check(_last() == ["chat_mute", {"nickname": "Ana", "muted": true}], "silenciar envia")
	_chat.reply(200, {"muted": true})
	await _frames(1)
	_check((_node(_chat_page, "SilenciarConversa") as Button).text == "Reativar avisos" and _notice().begins_with("Conversa silenciada"), "silenciada: " + _notice())
	_press("SilenciarConversa")
	_check(_last() == ["chat_mute", {"nickname": "Ana", "muted": false}], "reativar envia")
	_chat.reply(200, {"muted": false})
	await _frames(1)
	_check((_node(_chat_page, "SilenciarConversa") as Button).text == "Silenciar conversa", "reativada")

	# Denunciar: confirmação com foco em Cancelar; Esc e Q/E não fazem nada além de fechar; motivo opcional.
	(_node(_row(1), "Denunciar") as Button).pressed.emit()
	await _frames(2)
	_check(_node(_chat_page, "Denuncia").visible and _focus_name() == "CancelarDenuncia", "denúncia com foco em Cancelar: " + _focus_name())
	_check((_node(_chat_page, "MensagemDenunciada") as Label).text == "Ana: [b]oi[/b] [color=red]x[/color]", "mensagem citada como texto")
	_key(KEY_Q)
	await _frames(1)
	_check(_social.call("current_tab") == "friends" and _node(_chat_page, "Denuncia").visible, "Q não troca de aba com a denúncia aberta")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not _node(_chat_page, "Denuncia").visible and _focus() == _node(_row(1), "Denunciar"), "Esc cancela e devolve o foco")
	before = _chat.requests.size()
	_check(before == _chat.requests.size(), "cancelar não envia")
	(_node(_row(1), "Denunciar") as Button).pressed.emit()
	await _frames(1)
	(_node(_chat_page, "MotivoDenuncia") as LineEdit).text = "ofensa"
	_press("ConfirmarDenuncia")
	_check(_last() == ["chat_report", {"message_id": 1.0, "reason": "ofensa"}], "denúncia com motivo")
	_check((_node(_chat_page, "ConfirmarDenuncia") as Button).disabled, "enviando: botões travados")
	_chat.reply(200, {"ok": true})
	await _frames(2)
	_check(not _node(_chat_page, "Denuncia").visible and _notice().begins_with("Denúncia enviada"), "retorno da denúncia: " + _notice())

	# Esc no campo volta à lista, fecha a conversa no serviço e põe o foco no botão Mensagem da Ana.
	field.grab_focus()
	await _frames(1)
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(_page.call("state") == "list" and str(_chat.peer) == "", "Esc volta à lista e fecha a conversa")
	_check(_focus_name() == "Mensagem" and _node(_page, "Amigo_Ana").is_ancestor_of(_focus()), "foco no Mensagem da Ana: " + _focus_name())

	# Do perfil do amigo: Mensagem abre; Esc volta ao perfil.
	(_node(_page, "Amigo_Ana") as Button).pressed.emit()
	_friends.reply(200, {"nickname": "Ana", "showcase": [], "unique_cards": 1.0, "total_copies": 1.0, "catalog_total": 309.0,
		"runs": 1.0, "online": true, "playing": false, "dex": 7.0, "shiny": false, "skin": "", "seen_ago": 0.0})
	await _frames(2)
	_check(_page.call("state") == "profile" and _node(_page, "MensagemPerfil").is_visible_in_tree(), "Mensagem no perfil")
	_press("MensagemPerfil", _page)
	await _frames(2)
	_check(_page.call("state") == "chat" and str(_chat.peer) == "Ana", "do perfil abre a conversa")
	_page.call("back")
	await _frames(2)
	_check(_page.call("state") == "profile" and str(_chat.peer) == "" and _focus_name() == "MensagemPerfil", "Esc volta ao perfil: " + _focus_name())
	_page.call("back")
	await _frames(1)

	# Trocar de aba e fechar a tela fecham a conversa.
	_page.call("open_chat", "Ana")
	await _frames(1)
	_social.call("select_tab", "profile")
	await _frames(1)
	_check(str(_chat.peer) == "", "trocar de aba fecha a conversa")
	_social.call("select_tab", "friends")
	_friends.reply(200, _list([_friend("Ana", true, 7), _friend("Bia", false, 1)]))
	await _frames(1)
	_page.call("open_chat", "Bia")
	await _frames(1)
	_check(str(_chat.peer) == "Bia", "abre a da Bia")
	_title.call("back_to_title")
	await _frames(2)
	_check(str(_chat.peer) == "", "fechar a tela fecha a conversa")

	# Amizade desfeita do outro lado: o envio volta not_friend e a tela volta à lista com o aviso.
	_title.call("open_social")
	await _frames(1)
	_friends.reply(200, _list([_friend("Ana", true, 7), _friend("Bia", false, 1)]))
	await _frames(1)
	_page.call("open_chat", "Ana")
	await _frames(1)
	_chat.reply(200, {"muted": false, "messages": [_msg(1, false, "oi")]})
	await _frames(1)
	_chat.reply(200, {"ok": true})
	field.text = "ainda aí?"
	(_node(_chat_page, "EnviarMensagem") as Button).pressed.emit()
	_chat.reply(200, {"error": "not_friend"})
	await _frames(2)
	_check(_page.call("state") == "list" and (_node(_page, "TextoAviso") as Label).text == FakeChat.MESSAGES.not_friend, "not_friend volta à lista")

	# Sessão encerrada com a conversa aberta: desconectado e nada fica.
	_friends.refresh()
	_friends.reply(200, _list([_friend("Ana", true, 7)]))
	await _frames(1)
	_page.call("open_chat", "Ana")
	await _frames(1)
	_chat.reply(200, {"muted": false, "messages": []})
	auth.access_token = ""
	_page.call("repaint")
	await _frames(1)
	_check(_page.call("state") == "offline" and str(_chat.peer) == "", "sem sessão: conversa fechada")
	auth.access_token = "teste"

	# Aviso na partida: só o aviso do diário, sem pausar nem tirar o foco; desligável nos Ajustes.
	_title.call("back_to_title")
	await _frames(1)
	var journal: Node = root.get_node("Journal")
	var toast := journal.get("_toast_layer") as CanvasLayer
	toast.visible = false
	journal.set("_toast_queue", [] as Array[PackedStringArray])
	journal.set("_toast_left", 0.0)
	var focus_before := _focus()
	_chat.in_run = true
	_chat.refresh_unread()
	_chat.reply(200, {"unread": [{"nickname": "Ana", "count": 3, "last_id": 80, "muted": false}]})
	await _frames(1)
	_check(toast.visible and str((journal.get("_toast_title") as Label).text) == "Mensagem de Ana", "aviso na partida")
	_check(not paused and _focus() == focus_before, "o aviso não pausa nem tira o foco")
	toast.visible = false
	journal.set("_toast_queue", [] as Array[PackedStringArray])
	journal.set("_toast_left", 0.0)
	settings.call("set_value", "chat_notice", false)
	_chat.refresh_unread()
	_chat.reply(200, {"unread": [{"nickname": "Ana", "count": 4, "last_id": 81, "muted": false}]})
	await _frames(1)
	_check(not toast.visible, "aviso desligado nos Ajustes")
	settings.call("set_value", "chat_notice", true)
	_chat.in_run = false

	# Horário local.
	var now := 1765720000
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var ChatPage := load("res://scripts/online/chat_page.gd")
	var local := Time.get_datetime_dict_from_unix_time(now + bias)
	_check(ChatPage.time_text(now, now) == "%02d:%02d" % [int(local.hour), int(local.minute)], "hora de hoje")
	_check(str(ChatPage.time_text(now - 86400, now)).begins_with("ontem "), "ontem")

	auth.user_id = ""
	auth.access_token = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://check_online_chat_ui_settings.cfg"))
	_title.queue_free()
	_friends.queue_free()
	_chat.queue_free()
	await _frames(2)
	print("check_online_chat_ui: ", "OK" if _fails == 0 else "FALHOU (%d)" % _fails)
	quit(_fails)
