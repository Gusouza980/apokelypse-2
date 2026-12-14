extends SceneTree

## Capturas da tela Social e da vitrine no álbum (plano 2026-12-13-online-profile), com serviço de perfil falso.
## Uso (janela, não headless): godot --path . -s res://tools/capture_online_social.gd -- --out=/caminho/da/pasta

class FakeProfile extends "res://scripts/online/profile_service.gd":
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


func _shot(file: String) -> void:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await create_timer(0.3).timeout # a troca de tela tem 0,15 s de fade
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	# A janela pequena estica o palco de 1280 × 720 (stretch canvas_items): a captura mostra o que o jogador vê.
	var win := DisplayServer.window_get_size()
	if win.x < img.get_width():
		img.resize(win.x, win.y, Image.INTERPOLATE_BILINEAR)
	img.save_png(_out.path_join(file))
	print("captura: ", _out.path_join(file), " ", img.get_size())


func _doc(nickname: Variant, cards: Array) -> Dictionary:
	var shown := []
	for i in cards.size():
		shown.append({"id": "id-%d" % i, "card_id": cards[i], "serial_no": [4, 17, 2, 230, 9, 1288][i % 6], "beta": i == 1 or i == 4})
	return {"nickname": nickname, "showcase": shown, "unique_cards": 42, "total_copies": 57, "catalog_total": 309,
		"runs": 128, "beta_cards": ["base1-4", "base1-2"]}


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	for cid: String in ["base1-1", "base1-2", "base1-4", "base1-15", "base1-16", "sv3pt5-205", "sv3pt5-151"]:
		TcgCollection.grant_card(data, cid, 1000)
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(6)
	var fake := FakeProfile.new()
	title.add_child(fake)
	title.set("_profile", fake)
	fake.connect("updated", Callable(title, "_refresh_social"))
	var social: Control = title.get("_social")
	var album: Control = title.get("_tcg_album")
	social.call("set_service", fake)
	album.call("set_profile_service", fake)
	root.get_node("OnlineAuth").access_token = "captura"
	var full := ["base1-4", "base1-2", "sv3pt5-205", "base1-15", "base1-16", "sv3pt5-151"]

	for size: Vector2i in [Vector2i(1280, 720), Vector2i(800, 450)]:
		# A tela cheia salva nos Ajustes do jogador mudaria o tamanho: janela fixa.
		if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_WINDOWED:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(size)
		await _frames(10)
		var tag := "%dx%d" % [size.x, size.y]
		fake.profile = {}
		title.call("select_tab", "collection")
		fake.reply(200, _doc("Treinador_1", []))
		await _shot("menu_social_%s.png" % tag)

		fake.profile = {}
		title.call("open_social")
		await _shot("social_carregando_%s.png" % tag)
		var field := social.find_child("Apelido", true, false) as LineEdit
		field.text = ""
		fake.reply(200, _doc(null, []))
		await _shot("social_sem_apelido_%s.png" % tag)
		field.text = "Treinador_1"
		field.text_changed.emit(field.text)
		(social.find_child("Continuar", true, false) as Button).pressed.emit()
		await _shot("social_confirmar_%s.png" % tag)
		(social.find_child("Confirmar", true, false) as Button).pressed.emit()
		fake.reply(400, {"message": "nickname_taken"})
		await _shot("social_apelido_ocupado_%s.png" % tag)
		fake.reply(200, _doc("Treinador_1", full))
		await _shot("social_perfil_6_%s.png" % tag)
		title.call("open_social")
		fake.reply(200, _doc("Treinador_1", []))
		await _shot("social_perfil_vazio_%s.png" % tag)
		fake.profile = {}
		title.call("open_social")
		fake.reply(500, {})
		await _shot("social_erro_%s.png" % tag)

		title.call("open_tcg", "social")
		fake.reply(200, _doc("Treinador_1", ["base1-2"]))
		album.call("open_set", "base1")
		album.call("select_slot", 3) # base1-4: Charizard, beta
		await _shot("album_vitrine_beta_%s.png" % tag)
		album.call("toggle_showcase")
		fake.reply(400, {"message": "profile_required"})
		await _shot("album_vitrine_erro_%s.png" % tag)
		album.call("select_slot", 1) # base1-2: na vitrine
		await _shot("album_tirar_vitrine_%s.png" % tag)
		title.call("back_to_title")

		root.get_node("OnlineAuth").access_token = ""
		title.call("open_social")
		await _shot("social_desconectado_%s.png" % tag)
		title.call("open_tcg")
		album.call("open_set", "base1")
		album.call("select_slot", 3)
		await _shot("album_offline_%s.png" % tag)
		title.call("back_to_title")
		root.get_node("OnlineAuth").access_token = "captura"
	_done = true
