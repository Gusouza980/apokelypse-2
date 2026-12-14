extends SceneTree

## Online 06 (interface): tela Social e botão da vitrine no álbum, com um serviço de perfil falso (sem rede).

class FakeProfile extends "res://scripts/online/profile_service.gd":
	var requests: Array = []

	func _post(rpc: String, body: String) -> void:
		requests.append([rpc, JSON.parse_string(body)])

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


var _fails := 0
var _title: Node
var _social: Control
var _album: Control
var _fake: FakeProfile


func _initialize() -> void:
	_run.call_deferred()


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _doc(nickname: Variant, cards: Array) -> Dictionary:
	var shown := []
	for i in cards.size():
		shown.append({"id": "id-%d" % i, "card_id": cards[i], "serial_no": 3 + i, "beta": i == 1})
	return {"nickname": nickname, "showcase": shown, "unique_cards": 42, "total_copies": 57, "catalog_total": 309,
		"runs": 12, "beta_cards": ["base1-4"]}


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
		var code := OS.find_keycode_from_string(ch.to_upper())
		_key(code, ch.unicode_at(0))


func _focus() -> String:
	var f := root.gui_get_focus_owner()
	return str(f.name) if f != null else ""


func _node(parent: Node, name: String) -> Control:
	return parent.find_child(name, true, false) as Control


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	for cid: String in ["base1-4", "base1-2", "base1-15"]:
		TcgCollection.grant_card(data, cid, 1000)
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)
	await _frames(3)
	_social = _title.get("_social")
	_album = _title.get("_tcg_album")
	var menu: Node = _title.get("_menu")

	# Botão Social na Coleção.
	_title.call("select_tab", "collection")
	var social_btn := _node(menu.get("_panels")["collection"], "Social") as Button
	_check(social_btn != null and social_btn.is_visible_in_tree(), "botão Social na Coleção")

	# Sem sessão: a tela abre desconectada e o álbum fica como antes (sem botão nem selo).
	social_btn.pressed.emit()
	await _frames(3)
	_check(str(_title.get("_open_screen")) == "social" and _social.visible, "Social abre pelo menu")
	_check(_social.call("state") == "offline", "sem sessão: desconectado")
	_check(_focus() == "VoltarAcampamento", "foco no voltar (desconectado): " + _focus())
	_key(KEY_ESCAPE)
	await _frames(3)
	_check(str(_title.get("_open_screen")) == "" and menu.visible, "Esc fecha a Social")
	_check(_focus() == "Social", "foco volta ao botão Social: " + _focus())
	_title.call("open_tcg")
	await _frames(2)
	_album.call("open_set", "base1")
	_album.call("select_slot", 3) # base1-4, possuída
	await _frames(2)
	_check(not _node(_album, "BotaoVitrine").visible and not _node(_album, "SeloBeta").visible, "offline: álbum sem vitrine nem selo")
	_title.call("back_to_title")
	await _frames(2)

	# Serviço falso no lugar do real (nenhum pedido sai para a rede).
	var real: Node = _title.get("_profile")
	_fake = FakeProfile.new()
	_title.add_child(_fake)
	_title.set("_profile", _fake)
	_fake.connect("updated", Callable(_title, "_refresh_social"))
	_social.call("set_service", _fake)
	_album.call("set_profile_service", _fake)
	real.queue_free()
	root.get_node("OnlineAuth").access_token = "teste"

	# Carregando -> erro -> tentar de novo -> formulário.
	_title.call("open_social")
	await _frames(2)
	_check(_fake.requests.size() == 1 and _fake.requests[-1][0] == "my_profile", "abrir pede o perfil")
	_check(_social.call("state") == "loading", "carregando")
	_fake.reply(500, {})
	await _frames(2)
	_check(_social.call("state") == "error" and _focus() == "TentarDeNovo", "erro com Tentar de novo: " + _focus())
	_check((_node(_social, "Texto") as Label).text == "Não foi possível falar com o servidor. Tente de novo.", "mensagem do erro")
	(_node(_social, "TentarDeNovo") as Button).pressed.emit()
	_check(_fake.requests.size() == 2, "Tentar de novo pede outra vez")
	_fake.reply(200, _doc(null, []))
	await _frames(3)
	_check(_social.call("state") == "form", "sem apelido: formulário")
	_check(_focus() == "Apelido", "foco no campo: " + _focus())

	# Digitar no campo não aciona atalhos (Q/E trocam aba no acampamento; V/F no álbum).
	var field := _node(_social, "Apelido") as LineEdit
	var cont := _node(_social, "Continuar") as Button
	_type("qevr")
	await _frames(1)
	_check(field.text == "qevr", "texto digitado no campo: " + field.text)
	_check(str(_title.get("_open_screen")) == "social" and str(menu.get("tab")) == "collection", "atalhos não reagiram à digitação")
	field.text = "ab"
	field.text_changed.emit(field.text)
	_check(cont.disabled, "apelido curto desabilita Continuar")
	field.text = "Treinador_1"
	field.text_changed.emit(field.text)
	_check(not cont.disabled, "apelido válido libera Continuar")
	# O campo não prende o teclado/controle: seta para baixo sai dele.
	_key(KEY_DOWN)
	await _frames(1)
	_check(_focus() == "Continuar", "seta para baixo sai do campo: " + _focus())
	_key(KEY_UP)
	await _frames(1)
	_check(_focus() == "Apelido", "seta para cima volta ao campo: " + _focus())
	for pressed: bool in [true, false]:
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_DPAD_DOWN
		pad.pressed = pressed
		root.push_input(pad)
	await _frames(1)
	_check(_focus() == "Continuar", "direcional do controle sai do campo: " + _focus())
	field.grab_focus()
	await _frames(1)
	_key(KEY_ENTER)
	await _frames(2)
	_check(_social.call("state") == "confirm" and _focus() == "Editar", "Enter leva à confirmação: " + _focus())
	_check((_node(_social, "ApelidoEscolhido") as Label).text == "Treinador_1", "confirmação mostra o apelido")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(_social.call("state") == "form" and str(_title.get("_open_screen")) == "social", "Esc na confirmação volta ao formulário")
	cont.pressed.emit()
	(_node(_social, "Confirmar") as Button).pressed.emit()
	_check(_fake.requests[-1] == ["claim_nickname", {"name": "Treinador_1"}], "pede o apelido")
	_check(_social.call("state") == "claiming" and (_node(_social, "Confirmar") as Button).disabled, "registrando trava os botões")
	_fake.reply(400, {"message": "nickname_taken"})
	await _frames(2)
	var err := _node(_social, "Erro") as Label
	_check(_social.call("state") == "form" and err.visible and err.text == FakeProfile.MESSAGES.nickname_taken, "apelido ocupado aparece no formulário")
	cont.pressed.emit()
	(_node(_social, "Confirmar") as Button).pressed.emit()
	_fake.reply(200, _doc("Treinador_1", ["base1-4", "base1-2", "base1-15", "base1-1", "base1-5", "base1-6"]))
	await _frames(3)

	# Perfil preenchido com 6 cartas.
	_check(_social.call("state") == "profile", "perfil")
	_check(_focus() == "AbrirAlbum", "foco em Abrir o Álbum: " + _focus())
	_check((_node(_social, "ApelidoPerfil") as Label).text == "Treinador_1", "apelido no perfil")
	_check((_node(_social, "Valor_album") as Label).text == "42 / 309", "álbum no perfil")
	_check((_node(_social, "Valor_copies") as Label).text == "57" and (_node(_social, "Valor_runs") as Label).text == "12", "cópias e partidas")
	_check((_node(_social, "ContagemVitrine") as Label).text == "6 / 6 cartas", "contagem da vitrine")
	var slot1 := _node(_social, "Vitrine1")
	_check((slot1.get_node("Carta") as TextureRect).visible and (slot1.get_node("Beta") as Control).visible, "carta da vitrine com selo Beta")
	_check(not (_node(_social, "Vitrine0").get_node("Beta") as Control).visible, "carta sem selo Beta")
	var social_label := _node(menu.get("_panels")["collection"], "ContagemSocial") as Label
	_check(social_label.text == "Treinador_1", "apelido no botão Social")

	# Vitrine vazia.
	_title.call("open_social")
	_fake.reply(200, _doc("Treinador_1", []))
	await _frames(2)
	_check((_node(_social, "Vitrine0").get_node("Vazio") as Control).visible and not (_node(_social, "Vitrine0").get_node("Carta") as Control).visible, "espaço vazio")
	_check((_node(_social, "DicaVitrine") as Label).text.contains("Álbum TCG"), "dica de como preencher")

	# Álbum: botão da vitrine e selo Beta, a partir da Social (fechar volta para ela).
	(_node(_social, "AbrirAlbum") as Button).pressed.emit()
	await _frames(2)
	_check(str(_title.get("_open_screen")) == "tcg", "Abrir o Álbum")
	_fake.reply(200, _doc("Treinador_1", []))
	_album.call("open_set", "base1")
	_album.call("select_slot", 3)
	await _frames(2)
	var btn := _node(_album, "BotaoVitrine") as Button
	_check(btn.visible and btn.text.begins_with("Pôr na vitrine") and not btn.disabled, "botão Pôr na vitrine: " + btn.text)
	_check(_node(_album, "SeloBeta").visible, "selo Beta no álbum")
	var status_box := _node(_album, "CartaEstado").get_parent() as Control
	_check(status_box.position.y + status_box.size.y <= btn.position.y, "estado da carta não cobre o botão: %s" % status_box.size)
	_key(KEY_V)
	await _frames(1)
	_check(_fake.requests[-1] == ["my_copies", {"card": "base1-4"}] and btn.disabled, "V põe na vitrine e trava o botão")
	_fake.reply(200, [{"id": "c1", "card_id": "base1-4", "serial_no": 7, "beta": true}])
	_check(btn.disabled, "segue travado enquanto salva")
	_fake.reply(200, _doc("Treinador_1", ["base1-4"]))
	await _frames(1)
	_check(not btn.disabled and btn.text.begins_with("Tirar da vitrine"), "botão vira Tirar da vitrine: " + btn.text)
	btn.pressed.emit()
	_fake.reply(500, {})
	await _frames(1)
	var status := _node(_album, "CartaEstado") as Label
	_check(status.text == "Não foi possível falar com o servidor. Tente de novo." and status.is_visible_in_tree(), "erro visível no álbum: " + status.text)
	_album.call("select_slot", 4) # base1-5: não possuída
	await _frames(1)
	_check(not btn.visible and not _node(_album, "SeloBeta").visible, "carta não possuída: sem botão nem selo")
	_album.call("select_slot", 1) # base1-2, possuída e sem beta
	await _frames(1)
	_check(btn.visible and not _node(_album, "SeloBeta").visible and status.text.begins_with("Na coleção"), "erro some ao trocar de carta")
	_key(KEY_ESCAPE)
	await _frames(1)
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(str(_title.get("_open_screen")) == "social", "fechar o álbum volta para a Social")
	_fake.reply(200, _doc("Treinador_1", ["base1-4"]))
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(str(_title.get("_open_screen")) == "" and _focus() == "Social", "Esc volta ao acampamento: " + _focus())

	root.get_node("OnlineAuth").access_token = ""
	_title.queue_free()
	await _frames(2)
	print("check_online_social_ui: ", "OK" if _fails == 0 else "FALHOU (%d)" % _fails)
	quit(_fails)
