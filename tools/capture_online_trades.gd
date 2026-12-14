extends SceneTree

## Capturas das trocas de cartas (plano 2026-12-13-online-trades), com serviços falsos (sem rede): botão Social com o
## selo, linha e perfil do amigo com Trocar, amizade nova, escolha das duas cartas, revisão com raridades diferentes,
## aba Trocas (recebidas, enviadas e histórico), confirmação do aceite, animação no meio, álbum com cadeado e o
## detalhe "Cópias e trocas".
## Uso (janela, não headless): godot --path . -s res://tools/capture_online_trades.gd -- --out=/caminho/da/pasta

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
	func _post(_rpc: String, _body: String) -> void:
		pass

	func reply(status: int, response: Variant) -> void:
		_received(HTTPRequest.RESULT_SUCCESS, status, PackedStringArray(), JSON.stringify(response).to_utf8_buffer())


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


func _shot(file: String, wait := 0.35) -> void:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	if wait > 0.0:
		await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	var win := DisplayServer.window_get_size()
	if win.x < img.get_width():
		img.resize(win.x, win.y, Image.INTERPOLATE_BILINEAR)
	img.save_png(_out.path_join(file))
	print("captura: ", _out.path_join(file), " ", img.get_size())


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev)


func _friend(nick: String, online: bool, playing: bool, dex: int, seen: int, shiny := false) -> Dictionary:
	return {"nickname": nick, "online": online, "playing": playing, "dex": dex, "shiny": shiny, "skin": "", "seen_ago": float(seen)}


func _friends_list() -> Dictionary:
	return {"friends": [
		_friend("MistyDaCeleste", true, true, 7, 0),
		_friend("brock_pedra", true, false, 74, 0),
		_friend("Ash_Ketchum", true, true, 25, 0, true),
		_friend("Gary_Oak", false, false, 133, 1500),
		_friend("Erika", false, false, 45, 9000)],
		"incoming": [], "outgoing": [], "blocked": []}


func _copy(card: String, serial: int, beta := false) -> Dictionary:
	return {"card_id": card, "serial_no": serial, "beta": beta}


func _trades_doc(now: int) -> Dictionary:
	var rows := [
		{"id": 31, "nickname": "MistyDaCeleste", "sent": false, "status": "open", "expires_at": now + 19 * 3600 + 840,
			"closed_at": null, "give": _copy("base1-44", 812), "get": _copy("base1-2", 77, true)},
		{"id": 30, "nickname": "brock_pedra", "sent": false, "status": "open", "expires_at": now + 40 * 60,
			"closed_at": null, "give": _copy("base1-46", 1204), "get": _copy("base1-58", 4051)},
		{"id": 29, "nickname": "Ash_Ketchum", "sent": true, "status": "open", "expires_at": now + 7 * 3600 + 300,
			"closed_at": null, "give": _copy("base1-4", 120), "get": _copy("sv3pt5-151", 9)},
		{"id": 25, "nickname": "Gary_Oak", "sent": true, "status": "done", "expires_at": now - 3600,
			"closed_at": now - 5400, "give": _copy("base1-1", 33), "get": _copy("base1-16", 208, true)},
		{"id": 22, "nickname": "Erika", "sent": false, "status": "declined", "expires_at": now - 86400,
			"closed_at": now - 90000, "give": _copy("base1-15", 51), "get": _copy("base1-44", 900)},
		{"id": 20, "nickname": "MistyDaCeleste", "sent": true, "status": "expired", "expires_at": now - 200000,
			"closed_at": now - 200000, "give": _copy("base1-46", 1300), "get": _copy("base1-3", 64)},
	]
	return {"trades": rows, "locked": {"base1-4": 1}, "done_today": 2, "daily_limit": 5, "open_limit": 5}


func _options(data: Dictionary) -> Dictionary:
	var mine: Array = []
	var theirs: Array = []
	var n := 0
	for s: Variant in TcgCollection.sets():
		for c: Variant in (s as Dictionary).cards:
			var id := str((c as Dictionary).id)
			var count := TcgCollection.card_count(data, id)
			if count >= 2:
				mine.append({"card_id": id, "serial_no": 100 + n * 37, "beta": n % 5 == 0, "copies": count})
			if n % 4 == 2 or n % 9 == 0:
				theirs.append({"card_id": id, "serial_no": 2000 + n * 13, "beta": n % 6 == 0, "copies": 2 + n % 3})
			n += 1
	return {"mine": mine, "theirs": theirs}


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
	for id: String in ["base1-4", "base1-4", "base1-44", "base1-46", "base1-1", "base1-15"]:
		TcgCollection.grant_card(data, id)
	var settings: Node = root.get_node("GameSettings")
	settings.set("path", "user://capture_online_trades_settings.cfg")
	var auth: Node = root.get_node("OnlineAuth")
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(6)
	var social: Control = title.get("_social")
	var page: Control = social.call("friends_page")
	var tpage: Control = social.call("trades_page")
	var proposer: Control = page.call("proposer")
	var album: Control = title.get("_tcg_album")
	var friends := FakeFriends.new()
	root.add_child(friends)
	var chat := FakeChat.new()
	root.add_child(chat)
	var trades := FakeTrades.new()
	root.add_child(trades)
	var prof := FakeProfile.new()
	title.add_child(prof)
	social.call("set_service", prof)
	page.call("set_profile_service", prof)
	auth.user_id = "captura"
	auth.access_token = "captura"
	prof.profile = {"nickname": "Treinador_1", "showcase": []}
	title.call("set_chat_service", chat)
	title.call("set_trade_service", trades)
	title.call("set_friends_service", friends)
	var opts := _options(data)
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		await _frames(10)
		var tag := "%dx%d" % [size.x, size.y]
		var now := int(Time.get_unix_time_from_system())
		title.call("back_to_title")
		title.call("select_tab", "collection")
		friends.reply(200, _friends_list())
		trades.refresh()
		trades.reply(200, _trades_doc(now))
		await _shot("menu_selo_%s.png" % tag)
		(title.get("_menu") as Object).call("set_social_pending", 1, 3, 2)
		await _shot("menu_selo_tudo_%s.png" % tag)

		title.call("open_social")
		social.call("select_tab", "friends")
		trades.reply(200, _trades_doc(now))
		await _frames(2)
		var misty := page.find_child("Amigo_MistyDaCeleste", true, false) as Control
		((misty.get_meta("buttons") as Array)[2] as Control).grab_focus()
		await _shot("amigos_trocar_%s.png" % tag)

		page.call("open_trade", "Erika", misty)
		trades.reply(200, {"error": "friendship_new", "ready_at": now + 26 * 3600 + 1200})
		await _shot("amizade_nova_%s.png" % tag)
		page.call("back")
		await _frames(1)

		page.call("open_trade", "MistyDaCeleste", misty)
		await _shot("carregando_%s.png" % tag)
		trades.reply(200, opts)
		await _frames(2)
		for i in 4:
			_key(KEY_DOWN)
			await _frames(1)
		await _shot("escolha_minha_%s.png" % tag)
		_key(KEY_ENTER)
		await _frames(2)
		for i in 2:
			_key(KEY_DOWN)
			await _frames(1)
		await _shot("escolha_dele_%s.png" % tag)
		_key(KEY_ENTER)
		await _frames(2)
		await _shot("revisao_raridades_%s.png" % tag)
		page.call("back")
		await _frames(1)

		page.call("open_trade", "brock_pedra", misty)
		trades.reply(200, {"mine": opts.mine, "theirs": []})
		await _shot("amigo_sem_repetidas_%s.png" % tag)
		page.call("back")
		await _frames(1)

		(misty as Button).pressed.emit()
		friends.reply(200, {"nickname": "MistyDaCeleste", "showcase": [], "unique_cards": 188.0, "total_copies": 402.0,
			"catalog_total": 309.0, "runs": 1532.0, "online": true, "playing": true, "dex": 7.0, "shiny": true, "skin": "",
			"seen_ago": 4.0})
		await _frames(2)
		(page.find_child("TrocaPerfil", true, false) as Control).grab_focus()
		await _shot("perfil_propor_%s.png" % tag)
		page.call("back")
		await _frames(1)

		social.call("select_tab", "trades")
		trades.reply(200, _trades_doc(now))
		await _frames(3)
		await _shot("aba_trocas_%s.png" % tag)
		var row := tpage.find_child("Recebida_31", true, false) as Control
		(row.find_child("Aceitar", true, false) as Button).pressed.emit()
		await _frames(2)
		await _shot("aceite_%s.png" % tag)
		var accept: Control = tpage.call("review")
		(accept.get("ok_button") as Button).pressed.emit()
		var doc := _trades_doc(now)
		doc.trades[0].status = "done"
		doc.trades[0].closed_at = now
		doc.done_today = 3
		doc.trades.push_back(doc.trades.pop_front())
		trades.reply(200, doc)
		await _shot("animacao_meio_%s.png" % tag, 0.62)
		await create_timer(2.6).timeout
		await _shot("aba_trocas_depois_%s.png" % tag)

		social.call("back")
		await _frames(1)
		trades.reply(200, _trades_doc(now))
		title.call("open_tcg")
		prof.set("busy", false)
		prof.profile = {"nickname": "Treinador_1", "showcase": []}
		await _frames(2)
		album.call("open_set", "base1")
		album.call("select_slot", 3)
		await _frames(2)
		await _shot("album_cadeado_%s.png" % tag)
		album.call("open_history")
		trades.reply(200, {"copies": [
			{"serial_no": 120, "beta": false, "issued_at": now - 86400 * 3, "trades": 2, "locked": true},
			{"serial_no": 57, "beta": false, "issued_at": now - 86400 * 40, "trades": 1, "locked": false},
			{"serial_no": 7, "beta": true, "issued_at": now - 86400 * 400, "trades": 0, "locked": false}]})
		await _frames(2)
		await _shot("album_historico_%s.png" % tag)
		album.call("close_history")
		album.call("back")
		album.call("back")
		await _frames(1)
	auth.user_id = ""
	auth.access_token = ""
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://capture_online_trades_settings.cfg"))
	_done = true
