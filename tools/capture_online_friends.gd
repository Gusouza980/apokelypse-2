extends SceneTree

## Capturas da aba Amigos, do perfil de amigo e do selo do botão Social (plano 2026-12-13-online-friends), com serviços
## falsos. Uso (janela, não headless): godot --path . -s res://tools/capture_online_friends.gd -- --out=/caminho/da/pasta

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


func _key(code: Key) -> void:
	for pressed: bool in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = pressed
		root.push_input(ev)


func _friend(nick: String, online: bool, playing: bool, dex: int, seen: int, shiny := false) -> Dictionary:
	return {"nickname": nick, "online": online, "playing": playing, "dex": dex, "shiny": shiny, "skin": "", "seen_ago": float(seen)}


func _full() -> Dictionary:
	return {"friends": [
		_friend("MistyDaCeleste", true, true, 7, 0),
		_friend("brock_pedra", true, false, 74, 0),
		_friend("Ash_Ketchum", true, true, 25, 0, true),
		_friend("Gary_Oak", false, false, 133, 1500),
		_friend("Erika", false, false, 45, 9000),
		_friend("LtSurge", false, false, 26, 200000),
		_friend("Sabrina", false, false, 65, 4000000),
		_friend("Koga_ninja", false, false, 110, 30000)],
		"incoming": ["Blaine", "giovanni_r", "Lorelei"], "outgoing": ["Bruno", "AgathaGhost"], "blocked": ["Spammer99"]}


func _profile() -> Dictionary:
	var shown := []
	var cards := ["base1-4", "base1-2", "sv3pt5-205", "base1-15", "base1-16", "sv3pt5-151"]
	for i in cards.size():
		shown.append({"id": "c%d" % i, "card_id": cards[i], "serial_no": float([4, 17, 2, 230, 9, 1288][i]), "beta": i == 1})
	return {"nickname": "MistyDaCeleste", "showcase": shown, "unique_cards": 188.0, "total_copies": 402.0,
		"catalog_total": 309.0, "runs": 1532.0, "online": true, "playing": true, "dex": 7.0, "shiny": true, "skin": "",
		"seen_ago": 4.0}


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var auth: Node = root.get_node("OnlineAuth")
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(6)
	var social: Control = title.get("_social")
	var page: Control = social.call("friends_page")
	var fake := FakeFriends.new()
	root.add_child(fake)
	var prof := FakeProfile.new()
	title.add_child(prof)
	social.call("set_service", prof)
	page.call("set_profile_service", prof)
	auth.user_id = "captura"
	auth.access_token = "captura"
	# Trocas (online 09) sem rede: a lista de amigos chegando pede as propostas.
	var trades_stub := FakeTrades.new()
	title.add_child(trades_stub)
	title.call("set_trade_service", trades_stub)
	title.call("set_friends_service", fake)
	prof.profile = {"nickname": "Treinador_1", "showcase": []}
	var many: Array = []
	for i in 100:
		many.append(_friend("Treinador_%03d" % i, i % 6 == 0, i % 18 == 0, 1 + (i * 7) % 151, 90 * i * i))

	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		# A tela cheia salva nos Ajustes do jogador mudaria o tamanho: janela fixa.
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		await _frames(10)
		var tag := "%dx%d" % [size.x, size.y]
		title.call("back_to_title")
		title.call("select_tab", "collection")
		fake.reply(200, _full())
		await _shot("menu_selo_%s.png" % tag)

		title.call("open_social")
		social.call("select_tab", "friends")
		fake.reply(200, _full())
		await _frames(2)
		(page.find_child("AdicionarApelido", true, false) as LineEdit).text = "Bruno"
		(page.find_child("EnviarPedido", true, false) as Button).pressed.emit()
		fake.reply(200, _full())
		await _frames(2)
		page.call("focus_default")
		await _shot("amigos_cheia_%s.png" % tag)

		(page.find_child("AdicionarApelido", true, false) as LineEdit).text = "Ninguem"
		(page.find_child("EnviarPedido", true, false) as Button).pressed.emit()
		fake.reply(200, {"error": "player_not_found"})
		await _shot("amigos_erro_adicionar_%s.png" % tag)

		fake.reply(200, {"friends": [], "incoming": [], "outgoing": [], "blocked": []})
		page.call("open")
		await _shot("amigos_vazia_%s.png" % tag)

		prof.profile = {"nickname": null, "showcase": []}
		page.call("repaint")
		await _shot("amigos_sem_apelido_%s.png" % tag)
		prof.profile = {"nickname": "Treinador_1", "showcase": []}

		fake.reply(200, {"friends": many, "incoming": [], "outgoing": [], "blocked": []})
		page.call("open")
		page.call("focus_default")
		await _frames(2)
		for i in 24:
			_key(KEY_DOWN)
			await _frames(1)
		await _shot("amigos_muitos_%s.png" % tag)

		fake.reply(200, _full())
		page.call("open")
		await _frames(1)
		(page.find_child("Amigo_MistyDaCeleste", true, false) as Button).pressed.emit()
		fake.reply(200, _profile())
		await _shot("amigo_perfil_%s.png" % tag)

		(page.find_child("BloquearAmigo", true, false) as Button).pressed.emit()
		await _shot("amigo_confirmar_bloquear_%s.png" % tag)
		page.call("back")
		(page.find_child("RemoverAmigo", true, false) as Button).pressed.emit()
		await _shot("amigo_confirmar_remover_%s.png" % tag)
		page.call("back")
		page.call("back")

		fake.list = {}
		page.call("open")
		await _shot("amigos_carregando_%s.png" % tag)
		auth.access_token = ""
		page.call("repaint")
		await _shot("amigos_desconectado_%s.png" % tag)
		auth.access_token = "captura"
		fake.reply(200, _full())
	_done = true
