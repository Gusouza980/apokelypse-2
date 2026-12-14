extends SceneTree

## Capturas do chat privado (plano 2026-12-13-online-chat), com serviços falsos (sem rede): lista com não lidas, selo do
## botão Social, conversa com mensagens e carta, conversa vazia, seletor de carta, carta ampliada, denúncia, falha de
## envio e Ajustes do acampamento com a linha "Aviso de mensagem".
## Uso (janela, não headless): godot --path . -s res://tools/capture_online_chat.gd -- --out=/caminho/da/pasta

class FakeTrades extends "res://scripts/online/trade_service.gd":
	func _post(_rpc: String, _body: String) -> void:
		pass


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

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())

	func _has_friends() -> bool:
		return true


var _out := "/tmp"
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	DirAccess.make_dir_recursive_absolute(_out)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot(file: String) -> void:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await create_timer(0.35).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var win := DisplayServer.window_get_size()
	if win.x < img.get_width():
		img.resize(win.x, win.y, Image.INTERPOLATE_BILINEAR)
	img.save_png(_out.path_join(file))
	print("captura: ", _out.path_join(file), " ", img.get_size())


func _friend(nick: String, online: bool, playing: bool, dex: int, seen: int, shiny := false) -> Dictionary:
	return {"nickname": nick, "online": online, "playing": playing, "dex": dex, "shiny": shiny, "skin": "", "seen_ago": float(seen)}


func _list() -> Dictionary:
	return {"friends": [
		_friend("MistyDaCeleste", true, true, 7, 0),
		_friend("brock_pedra", true, false, 74, 0),
		_friend("Ash_Ketchum", true, true, 25, 0, true),
		_friend("Gary_Oak", false, false, 133, 1500),
		_friend("Erika", false, false, 45, 9000),
		_friend("LtSurge", false, false, 26, 200000)],
		"incoming": ["Blaine"], "outgoing": [], "blocked": []}


func _unread() -> Dictionary:
	return {"unread": [{"nickname": "MistyDaCeleste", "count": 3, "last_id": 40, "muted": false},
		{"nickname": "Gary_Oak", "count": 12, "last_id": 33, "muted": false},
		{"nickname": "Erika", "count": 5, "last_id": 20, "muted": true}]}


func _messages() -> Dictionary:
	var now := int(Time.get_unix_time_from_system())
	var rows := [
		[false, "Oi! Vi que você abriu um baú ontem. Saiu alguma carta boa?", null, now - 90000],
		[true, "Saiu sim, olha essa:", "base1-4", now - 89000],
		[false, "QUE ISSO. Charizard holo?! Quanto tempo de jogo pra isso", null, now - 88500],
		[true, "Umas 40 partidas no Normal. A Floresta de Viridian dá mais baú.", null, now - 3000],
		[false, "[b]vou tentar hoje[/b] e te conto. Se sair um Blastoise eu te mostro.", null, now - 600],
		[false, "Ah, e o Ginásio da Cerulean ficou muito mais difícil depois da atualização, você já passou?", null, now - 300],
		[true, "Passei com o Pikachu brilhante. Esquiva para a esquerda quando ela invoca as ondas.", null, now - 120],
		[false, "Valeu!! Olha a minha nova:", "sv3pt5-151", now - 60],
	]
	var out := []
	for i in rows.size():
		var r: Array = rows[i]
		out.append({"id": i + 1, "mine": r[0], "body": r[1], "card_id": r[2], "sent_at": r[3]})
	return {"muted": false, "messages": out}


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	var n := 0
	for s: Variant in TcgCollection.sets():
		for c: Variant in (s as Dictionary).cards:
			if n % 3 != 1:
				TcgCollection.grant_card(data, str((c as Dictionary).id))
				if n % 7 == 0:
					TcgCollection.grant_card(data, str((c as Dictionary).id))
			n += 1
	var settings: Node = root.get_node("GameSettings")
	settings.set("path", "user://capture_online_chat_settings.cfg")
	var auth: Node = root.get_node("OnlineAuth")
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(6)
	var social: Control = title.get("_social")
	var page: Control = social.call("friends_page")
	var chat_page: Control = page.call("chat_page")
	var friends := FakeFriends.new()
	root.add_child(friends)
	var chat := FakeChat.new()
	root.add_child(chat)
	var prof := FakeProfile.new()
	title.add_child(prof)
	social.call("set_service", prof)
	page.call("set_profile_service", prof)
	auth.user_id = "captura"
	auth.access_token = "captura"
	prof.profile = {"nickname": "Treinador_1", "showcase": []}
	title.call("set_chat_service", chat)
	# Trocas (online 09) sem rede: a lista de amigos chegando pede as propostas.
	var trades_stub := FakeTrades.new()
	title.add_child(trades_stub)
	title.call("set_trade_service", trades_stub)
	title.call("set_friends_service", friends)

	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		await _frames(10)
		var tag := "%dx%d" % [size.x, size.y]
		title.call("back_to_title")
		title.call("select_tab", "collection")
		friends.reply(200, _list())
		chat.refresh_unread()
		chat.reply(200, _unread())
		await _shot("menu_selo_%s.png" % tag)

		title.call("select_tab", "settings")
		await _shot("ajustes_%s.png" % tag)

		title.call("open_social")
		social.call("select_tab", "friends")
		friends.reply(200, _list())
		await _frames(2)
		page.call("focus_default")
		await _frames(1)
		var gary := page.find_child("Amigo_Gary_Oak", true, false) as Control
		((gary.get_meta("buttons") as Array)[1] as Control).grab_focus()
		await _shot("lista_nao_lidas_%s.png" % tag)

		page.call("open_chat", "brock_pedra")
		chat.reply(200, {"muted": false, "messages": []})
		await _shot("conversa_vazia_%s.png" % tag)
		page.call("back")
		await _frames(1)

		page.call("open_chat", "MistyDaCeleste")
		chat.reply(200, _messages())
		chat.reply(200, {"ok": true})
		var field := chat_page.find_child("CampoMensagem", true, false) as LineEdit
		field.text = "Bora fazer a Torre Pokémon juntos amanhã?"
		field.text_changed.emit(field.text)
		field.caret_column = field.text.length()
		await _frames(3)
		await _shot("conversa_%s.png" % tag)

		(chat_page.find_child("CompartilharCarta", true, false) as Button).pressed.emit()
		await _frames(2)
		for i in 7:
			var ev := InputEventKey.new()
			ev.keycode = KEY_DOWN
			ev.pressed = true
			root.push_input(ev)
			ev = ev.duplicate()
			ev.pressed = false
			root.push_input(ev)
			await _frames(1)
		await _shot("seletor_carta_%s.png" % tag)
		var picker := chat_page.find_child("SeletorDeCarta", true, false) as Control
		var search := picker.find_child("BuscarCarta", true, false) as LineEdit
		search.text = "mew"
		search.text_changed.emit(search.text)
		search.grab_focus()
		await _shot("seletor_busca_%s.png" % tag)
		var first := picker.call("default_focus") as Button
		first.pressed.emit()
		await _frames(2)
		await _shot("conversa_anexo_%s.png" % tag)

		var thumb := chat_page.find_child("Mensagem_2", true, false).find_child("Carta", true, false) as Button
		thumb.pressed.emit()
		await _shot("carta_ampliada_%s.png" % tag)
		page.call("back")
		await _frames(1)

		(chat_page.find_child("Mensagem_5", true, false).find_child("Denunciar", true, false) as Button).pressed.emit()
		await _frames(2)
		await _shot("denuncia_%s.png" % tag)
		page.call("back")
		await _frames(1)

		(chat_page.find_child("TirarCarta", true, false) as Button).pressed.emit()
		field.text = "Bora fazer a Torre Pokémon juntos amanhã?"
		(chat_page.find_child("EnviarMensagem", true, false) as Button).pressed.emit()
		await _frames(1)
		await _shot("enviando_%s.png" % tag)
		chat.reply(500, {})
		await _frames(2)
		await _shot("falha_envio_%s.png" % tag)
		chat.discard()
		field.text = ""

		(chat_page.find_child("SilenciarConversa", true, false) as Button).pressed.emit()
		chat.reply(200, {"muted": true})
		await _shot("silenciada_%s.png" % tag)
		(chat_page.find_child("SilenciarConversa", true, false) as Button).pressed.emit()
		chat.reply(200, {"muted": false})
		page.call("back")
		await _frames(1)

		(page.find_child("Amigo_MistyDaCeleste", true, false) as Button).pressed.emit()
		friends.reply(200, {"nickname": "MistyDaCeleste", "showcase": [], "unique_cards": 188.0, "total_copies": 402.0,
			"catalog_total": 309.0, "runs": 1532.0, "online": true, "playing": true, "dex": 7.0, "shiny": true, "skin": "",
			"seen_ago": 4.0})
		await _frames(2)
		await _shot("perfil_mensagem_%s.png" % tag)
		page.call("back")
		await _frames(1)
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_online_chat_settings.cfg"))
	_done = true
