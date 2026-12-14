extends SceneTree

## Online 07 (interface): aba Amigos da tela Social, perfil do amigo, confirmações e selo do botão Social, com
## serviços falsos (sem rede).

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


## O chat (etapa 08) também fica sem rede aqui.
class FakeChat extends "res://scripts/online/chat_service.gd":
	func _post(_rpc: String, _body: String) -> void:
		pass


var _fails := 0
var _title: Node
var _social: Control
var _page: Control
var _fake: FakeFriends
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


func _pad(button: JoyButton) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventJoypadButton.new()
		ev.button_index = button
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


func _friend(nick: String, online: bool, playing := false, dex := 25, seen := 0) -> Dictionary:
	return {"nickname": nick, "online": online, "playing": playing, "dex": dex, "shiny": false, "skin": "",
		"seen_ago": float(seen)}


func _list(friends: Array, incoming: Array = [], outgoing: Array = [], blocked: Array = []) -> Dictionary:
	return {"friends": friends, "incoming": incoming, "outgoing": outgoing, "blocked": blocked}


func _profile(nick: String) -> Dictionary:
	return {"nickname": nick, "showcase": [{"card_id": "base1-4", "serial_no": 12.0, "beta": true, "id": "x1"}],
		"unique_cards": 33.0, "total_copies": 41.0, "catalog_total": 309.0, "runs": 77.0, "online": true,
		"playing": false, "dex": 7.0, "shiny": true, "skin": "", "seen_ago": 3.0}


func _last() -> Array:
	return _fake.requests[-1] if not _fake.requests.is_empty() else []


func _notice() -> String:
	return (_node(_page, "TextoAviso") as Label).text


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var auth: Node = root.get_node("OnlineAuth")
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)
	await _frames(3)
	_social = _title.get("_social")
	_menu = _title.get("_menu")
	_page = _social.call("friends_page")

	# Serviços falsos no lugar dos reais (nenhum pedido sai para a rede).
	_fake = FakeFriends.new()
	root.add_child(_fake)
	var prof := FakeProfile.new()
	_title.add_child(prof)
	_social.call("set_service", prof)
	var chat := FakeChat.new()
	_title.add_child(chat)
	_title.call("set_chat_service", chat)
	# Trocas (online 09) sem rede: a lista de amigos chegando pede as propostas.
	var trades_stub := FakeTrades.new()
	_title.add_child(trades_stub)
	_title.call("set_trade_service", trades_stub)
	_title.call("set_friends_service", _fake)
	_page.call("set_profile_service", prof)
	_check(_fake.requests.is_empty(), "sem sessão, abrir o acampamento não envia nada")

	# Desconectado: a aba Amigos existe, mostra o aviso e não envia nada.
	_title.call("open_social")
	await _frames(2)
	var tabs := _node(_social, "Abas")
	_check(tabs.visible and _node(tabs, "BotaoAba_friends") != null, "barra de abas visível com Amigos")
	_key(KEY_E)
	await _frames(2)
	_check(_social.call("current_tab") == "friends", "E troca para Amigos")
	_check(_page.call("state") == "offline" and _focus_name() == "VoltarAmigos", "desconectado: " + _focus_name())
	_check(_fake.requests.is_empty(), "desconectado não envia nada")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(str(_title.get("_open_screen")) == "", "Esc fecha a Social")
	_check(not bool(_fake.get("_watching")), "fechar para de acompanhar")

	# Com sessão: abrir o acampamento pede a lista (selo), abrir a aba pede de novo e acompanha.
	auth.user_id = "eu"
	auth.access_token = "teste"
	prof.profile = {"nickname": "Treinador_1", "showcase": []}
	_title.call("set_friends_service", _fake)
	_check(_last() == ["friends_list", {}], "o acampamento pede a lista")
	var ana_bia := _list([_friend("Duda", false, false, 1, 7200), _friend("Bia", true), _friend("Caio", true, true, 25)],
		["Ana"], ["Eva"], ["Fabi"])
	_fake.reply(200, ana_bia)
	await _frames(1)
	var social_btn := _node(_menu.get("_panels")["collection"], "Social")
	var pill := social_btn.get_node("SeloSocial") as Control
	_check(pill.visible and (pill.get_node("Numero") as Label).text == "1", "selo com 1 pedido no botão Social")
	_check((social_btn.get_node("Sub") as Label).text.contains("1 pedido"), "linha do botão diz o pedido")
	_title.call("open_social")
	await _frames(2)
	_check(_social.call("current_tab") == "friends", "a Social reabre na última aba")
	_check(bool(_fake.get("_watching")), "aba Amigos à vista: acompanha")
	_check(_last() == ["friends_list", {}], "abrir a aba pede a lista")
	_fake.reply(200, ana_bia)
	await _frames(2)
	_check(_page.call("state") == "list", "lista")
	_check(_node(_social, "SeloAmigos").visible, "selo na aba Amigos")
	var rows := _node(_page, "Linhas")
	var names: Array[String] = []
	for c: Node in rows.get_children():
		names.append(str(c.name))
	_check(names.find("Pedido_Ana") < names.find("Amigo_Bia") and names.find("Amigo_Bia") < names.find("Amigo_Caio")
		and names.find("Amigo_Caio") < names.find("Amigo_Duda") and names.find("Amigo_Duda") < names.find("Enviado_Eva")
		and names.find("Enviado_Eva") < names.find("Bloqueado_Fabi"), "ordem: pedidos, amigos online primeiro, enviados, bloqueados: %s" % [names])
	var caio := _node(rows, "Amigo_Caio")
	_check((caio.get_meta("status") as Label).text == "em partida · Pikachu", "em partida com o Pokémon: " + (caio.get_meta("status") as Label).text)
	_check((_node(rows, "Amigo_Duda").get_meta("status") as Label).text == "visto há 2 h", "visto há")
	_check((_node(rows, "Amigo_Bia").get_meta("sprite") as TextureRect).visible, "avatar do amigo")
	_check(_focus_name() == "Aceitar" and _node(rows, "Pedido_Ana").is_ancestor_of(_focus()), "foco no Aceitar do pedido: " + _focus_name())
	_check((_node(_page, "ContagemAmigos") as Label).text == "3 / 100 · 2 no jogo", "contagem: " + (_node(_page, "ContagemAmigos") as Label).text)

	# Navegação: baixo vai para Bia; a consulta periódica não tira o foco nem a linha.
	_key(KEY_DOWN)
	await _frames(1)
	var bia := _node(rows, "Amigo_Bia")
	_check(_focus() == bia, "baixo leva ao amigo: " + _focus_name())
	var refreshed := ana_bia.duplicate(true)
	refreshed.friends[0].seen_ago = 7300.0
	_fake.refresh()
	_fake.reply(200, refreshed)
	await _frames(1)
	_check(_focus() == bia and is_instance_valid(bia) and _node(rows, "Amigo_Bia") == bia, "atualização mantém a linha e o foco")

	# Aceitar: a linha some e o foco fica na lista.
	(_node(_node(rows, "Pedido_Ana"), "Aceitar") as Button).pressed.emit()
	_check(_last() == ["friend_accept", {"nickname": "Ana"}], "aceitar envia")
	_fake.reply(200, _list([_friend("Ana", true, false, 4), _friend("Bia", true), _friend("Caio", true, true, 25),
		_friend("Duda", false, false, 1, 7200)], [], ["Eva"], ["Fabi"]))
	await _frames(2)
	_check(_notice() == "Agora você e Ana são amigos.", "aviso do aceite: " + _notice())
	_check(not pill.visible and not _node(_social, "SeloAmigos").visible, "sem pedidos, sem selo")
	_check(_node(rows, "Pedido_Ana") == null and _node(rows, "Amigo_Ana") != null, "Ana virou amiga")

	# Campo de adicionar: Q/E digitam; erro e sucesso aparecem.
	var field := _node(_page, "AdicionarApelido") as LineEdit
	field.grab_focus()
	await _frames(1)
	_type("qe")
	await _frames(1)
	_check(field.text == "qe" and _social.call("current_tab") == "friends", "Q/E digitam no campo sem trocar de aba")
	_pad(JOY_BUTTON_LEFT_SHOULDER)
	await _frames(2)
	_check(_social.call("current_tab") == "profile", "LB troca de aba mesmo no campo")
	_check(not bool(_fake.get("_watching")), "aba Perfil: para de acompanhar")
	_pad(JOY_BUTTON_RIGHT_SHOULDER)
	await _frames(2)
	_check(_social.call("current_tab") == "friends" and bool(_fake.get("_watching")), "RB volta para Amigos")
	_fake.reply(200, _list([_friend("Ana", true, false, 4), _friend("Bia", true)], [], ["Eva"], ["Fabi"]))
	await _frames(1)
	field.text = "  Gil "
	(_node(_page, "EnviarPedido") as Button).pressed.emit()
	_check(_last() == ["friend_request", {"nickname": "Gil"}], "pedido pelo apelido")
	_fake.reply(200, {"error": "player_not_found"})
	await _frames(1)
	var result := _node(_page, "RetornoAdicionar") as Label
	_check(result.text == FakeFriends.MESSAGES.player_not_found and result.is_visible_in_tree(), "erro visível: " + result.text)
	field.text = "Gil"
	(_node(_page, "EnviarPedido") as Button).pressed.emit()
	_fake.reply(200, _list([_friend("Ana", true, false, 4), _friend("Bia", true)], [], ["Eva", "Gil"], ["Fabi"]))
	await _frames(1)
	_check(result.text.begins_with("Pedido enviado para Gil") and field.text == "", "sucesso visível: " + result.text)
	field.text = ""
	var sent := _fake.requests.size()
	(_node(_page, "EnviarPedido") as Button).pressed.emit()
	_check(_fake.requests.size() == sent and result.text.begins_with("Digite"), "campo vazio não envia")

	# Cancelar e desbloquear.
	(_node(_node(rows, "Enviado_Eva"), "Cancelar") as Button).pressed.emit()
	_check(_last() == ["friend_remove", {"nickname": "Eva"}], "cancelar pedido")
	_fake.reply(200, _list([_friend("Ana", true, false, 4), _friend("Bia", true)], [], ["Gil"], ["Fabi"]))
	await _frames(1)
	_check(_notice() == "Pedido para Eva cancelado.", "aviso do cancelamento: " + _notice())
	(_node(_node(rows, "Bloqueado_Fabi"), "Desbloquear") as Button).pressed.emit()
	_check(_last() == ["unblock", {"nickname": "Fabi"}], "desbloquear")
	_fake.reply(200, _list([_friend("Ana", true, false, 4), _friend("Bia", true)], [], ["Gil"], []))
	await _frames(1)
	_check(_node(rows, "Secao_bl") == null and _notice() == "Fabi foi desbloqueado.", "sem bloqueados, sem seção")

	# Perfil do amigo.
	(_node(rows, "Amigo_Bia") as Button).grab_focus()
	await _frames(1)
	_key(KEY_ENTER)
	await _frames(1)
	_check(_last() == ["friend_profile", {"nickname": "Bia"}], "abrir amigo pede o perfil")
	_check(_notice().contains("Abrindo o perfil de Bia"), "abrindo: " + _notice())
	_fake.reply(200, _profile("Bia"))
	await _frames(2)
	var view := _node(_page, "PerfilAmigo")
	_check(_page.call("state") == "profile" and view.visible and _focus_name() == "VoltarLista", "perfil do amigo: " + _focus_name())
	_check((_node(view, "ApelidoPerfil") as Label).text == "Bia" and (_node(view, "Valor_album") as Label).text == "33 / 309", "ficha do amigo")
	_check((_node(view, "Valor_runs") as Label).text == "77" and (_node(view, "Parceiro") as Label).text.contains("Brilhante"), "partidas e Pokémon")
	_check((_node(view, "Vitrine0").get_node("Carta") as Control).visible and (_node(view, "Vitrine0").get_node("Beta") as Control).visible, "vitrine do amigo")
	_check(_node(view, "AbrirAlbum") == null and _node(view, "Atualizar") == null, "sem botões de edição do álbum")
	var hint := _node(_social, "PalcoSocial").get_child(-1) as Label
	_check(hint.text.contains("Lista de amigos"), "rodapé do perfil do amigo: " + hint.text)
	_check((_node(view, "Presenca") as Control).visible and (_node(_node(view, "Presenca"), "Estado") as Label).text == "no jogo", "presença no perfil")

	# Bloquear: confirmação com foco em Cancelar; Esc cancela.
	_key(KEY_UP)
	await _frames(1)
	_check(_focus_name() == "RemoverAmigo", "cima leva a Remover: " + _focus_name())
	_key(KEY_RIGHT)
	await _frames(1)
	_key(KEY_ENTER)
	await _frames(2)
	_check(bool(_page.call("is_modal")) and _focus_name() == "CancelarAcao", "confirmação de bloquear, foco em Cancelar: " + _focus_name())
	_check((_node(_page, "TituloConfirmar") as Label).text == "Bloquear este jogador?" and (_node(_page, "ApelidoConfirmar") as Label).text == "Bia", "título da confirmação")
	_key(KEY_E)
	await _frames(1)
	_check(_social.call("current_tab") == "friends", "com a confirmação aberta, E não troca de aba")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not bool(_page.call("is_modal")) and _page.call("state") == "profile" and str(_title.get("_open_screen")) == "social", "Esc fecha só a confirmação")
	_check(_focus() != null, "foco recuperado após cancelar: " + _focus_name())

	# Remover: confirma, volta à lista com o aviso.
	(_node(view, "RemoverAmigo") as Button).pressed.emit()
	await _frames(1)
	_check((_node(_page, "TituloConfirmar") as Label).text == "Remover dos amigos?" and _focus_name() == "CancelarAcao", "confirmação de remover")
	(_node(_page, "ConfirmarAcao") as Button).pressed.emit()
	_check(_last() == ["friend_remove", {"nickname": "Bia"}], "remover envia")
	_fake.reply(200, _list([_friend("Ana", true, false, 4)], [], ["Gil"], []))
	await _frames(2)
	_check(_page.call("state") == "list" and _notice() == "Bia saiu da sua lista de amigos.", "de volta à lista: " + _notice())
	_check(_focus() != null and _page.is_ancestor_of(_focus()), "foco na lista: " + _focus_name())

	# O amigo desfez a amizade (not_friend) com o perfil aberto: volta à lista com a mensagem.
	(_node(rows, "Amigo_Ana") as Button).pressed.emit()
	_fake.reply(200, _profile("Ana"))
	await _frames(1)
	(_node(view, "BloquearAmigo") as Button).pressed.emit()
	await _frames(1)
	(_node(_page, "ConfirmarAcao") as Button).pressed.emit()
	_check(_last() == ["block", {"nickname": "Ana"}] and (_node(_page, "ConfirmarAcao") as Button).disabled, "bloquear envia e trava")
	_fake.reply(200, {"error": "not_friend"})
	await _frames(2)
	_check(_page.call("state") == "list" and _notice() == FakeFriends.MESSAGES.not_friend and not bool(_page.call("is_modal")),
		"not_friend volta à lista: " + _notice())
	_check(_last() == ["friends_list", {}], "e recarrega a lista")
	_fake.reply(200, _list([_friend("Ana", true, false, 4)], [], ["Gil"], []))
	await _frames(1)
	(_node(rows, "Amigo_Ana") as Button).pressed.emit()
	_fake.reply(200, _profile("Ana"))
	await _frames(1)
	_fake.refresh()
	_fake.reply(200, _list([], [], ["Gil"], []))
	await _frames(2)
	_check(_page.call("state") == "list" and _notice() == FakeFriends.MESSAGES.not_friend, "sumiu da lista periódica: volta com a mensagem")
	_check(_node(_page, "SemAmigos") != null and _node(_page, "SemAmigos").visible, "lista vazia explica o que fazer")

	# Bloquear a partir de um pedido recebido.
	_fake.refresh()
	_fake.reply(200, _list([], ["Hugo"], [], []))
	await _frames(1)
	(_node(_node(rows, "Pedido_Hugo"), "Bloquear") as Button).pressed.emit()
	await _frames(1)
	_check(bool(_page.call("is_modal")) and _focus_name() == "CancelarAcao", "bloquear pedido pede confirmação")
	(_node(_page, "ConfirmarAcao") as Button).pressed.emit()
	_check(_last() == ["block", {"nickname": "Hugo"}], "bloqueia o pedido")
	_fake.reply(200, _list([], [], [], ["Hugo"]))
	await _frames(1)
	_check(_notice().begins_with("Hugo foi bloqueado") and _node(rows, "Bloqueado_Hugo") != null, "bloqueado na lista")

	# 100 amigos: a lista rola com o foco e a consulta periódica não mexe na rolagem.
	var many: Array = []
	for i in 100:
		many.append(_friend("Amigo%03d" % i, i % 7 == 0, i % 21 == 0, 1 + i % 150, 60 * i))
	_fake.refresh()
	_fake.reply(200, _list(many))
	await _frames(2)
	var scroll := _node(_page, "Rolagem") as ScrollContainer
	_page.call("focus_default")
	await _frames(1)
	for i in 30:
		_key(KEY_DOWN)
		await _frames(1)
	await _frames(2)
	var focused := _focus()
	var at := scroll.scroll_vertical
	_check(focused != null and rows.is_ancestor_of(focused) and at > 0, "rolagem acompanha o foco: %d" % at)
	var fr := focused.get_global_rect()
	var sr := scroll.get_global_rect()
	_check(fr.position.y >= sr.position.y - 1.0 and fr.end.y <= sr.end.y + 1.0, "linha focada à vista")
	var again := _list(many).duplicate(true)
	for f: Dictionary in again.friends:
		f.seen_ago = float(f.seen_ago) + 30.0
	_fake.refresh()
	_fake.reply(200, again)
	await _frames(2)
	_check(_focus() == focused and scroll.scroll_vertical == at, "atualização mantém foco e rolagem")

	# Sem apelido: orienta a escolher na aba Perfil.
	prof.profile = {"nickname": null, "showcase": []}
	_page.call("repaint")
	await _frames(1)
	_check(_node(_page, "SemApelido").visible and not _node(_page, "CaixaAdicionar").visible, "sem apelido: aviso no lugar do campo")
	(_node(_page, "IrPerfil") as Button).pressed.emit()
	await _frames(2)
	_check(_social.call("current_tab") == "profile" and _social.call("state") == "form", "Ir para a aba Perfil")
	prof.profile = {"nickname": "Treinador_1", "showcase": []}

	# Erro ao carregar e "Tentar de novo".
	auth.user_id = "outra"
	_social.call("select_tab", "friends")
	await _frames(1)
	_check(_page.call("state") == "loading", "outra conta: carregando")
	_fake.reply(500, {})
	await _frames(2)
	_check(_page.call("state") == "error" and _focus_name() == "TentarAmigos", "erro com Tentar de novo: " + _focus_name())
	(_node(_page, "TentarAmigos") as Button).pressed.emit()
	_check(_last() == ["friends_list", {}], "Tentar de novo pede a lista")
	_fake.reply(200, _list([]))
	await _frames(1)
	_check(_page.call("state") == "list", "lista vazia carregada")

	_key(KEY_ESCAPE)
	await _frames(2)
	_check(str(_title.get("_open_screen")) == "" and not bool(_fake.get("_watching")), "Esc fecha e para de acompanhar")
	_check(_focus_name() == "Social", "foco volta ao botão Social: " + _focus_name())

	# Sessão encerrada: a lista e os selos somem, nada é enviado.
	_fake.refresh()
	_fake.reply(200, _list([], ["Ivo"]))
	await _frames(1)
	_check(pill.visible, "pedido novo: selo no botão Social")
	var before := _fake.requests.size()
	auth.access_token = ""
	_title.call("open_social")
	await _frames(2)
	_check(_page.call("state") == "offline" and not _node(_social, "SeloAmigos").visible, "sem sessão: desconectado e sem selo")
	_check(_fake.requests.size() == before, "sem sessão não envia nada")
	_title.call("back_to_title")
	await _frames(1)
	_check(not pill.visible, "sem sessão, sem selo no botão Social")
	auth.user_id = ""
	_title.queue_free()
	_fake.queue_free()
	await _frames(2)
	print("check_online_friends_ui: ", "OK" if _fails == 0 else "FALHOU (%d)" % _fails)
	quit(_fails)
