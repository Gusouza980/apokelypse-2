extends SceneTree

## Capturas dos itens ativos (plano 2026-12-08-itens, A4), empilhadas numa imagem (cada quadro 1280×720):
## (1) HUD com a bolsa de 3 espaços cheia e as três fichas de efeito (Escudo, X Velocidade, Isca) e a bolha do Escudo;
## (2) bolsa de 6 espaços (Bolsa grande) com um vazio; (3) o mesmo numa janela 960×540 (ampliado para o quadro);
## (4) os pickups no chão, um de cada raridade (recorte ampliado 3×); (5) tela de troca com a bolsa cheia;
## (6) seletor do Doce Raro; (7) o clarão da Bomba de Clarão logo depois do uso e (8) a onda no meio;
## (9) Tenda do Treinador com a Bolsa grande e o Faro de tesouro (foco na última ficha).
## Precisa de janela.
## Uso: godot --path . -s res://tools/capture_actives_a4.gd -- --out=docs/itens-ativos-capturas.png [--frames=pasta]

var _out := "res://docs/itens-ativos-capturas.png"
var _frames_dir := ""
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _grab() -> Image:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	return img


func _shot() -> void:
	var img: Image = await _grab()
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	_shots.append(img)


## Recorte de `rect` (px da tela lógica de 1280×720) ampliado para 1280×720 sem borrar.
func _zoom(rect: Rect2i) -> void:
	var img: Image = await _grab()
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	var part := img.get_region(rect)
	part.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	_shots.append(part)


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var bag: Node = player.get_node("ActiveBag")
	var I: GDScript = load("res://scripts/active_items.gd")
	var ix := func(id: String) -> int: return int(I.call("index_of", id))
	# 1: bolsa de 3 cheia, fichas ativas e a bolha.
	for id: String in ["shield", "xspeed", "lure"]:
		bag.call("grant", ix.call(id))
	for k in 3:
		bag.call("use", k)
	for id: String in ["potion", "rarecandy", "flash"]:
		bag.call("grant", ix.call(id))
	await _frames(40)
	await _shot()
	# 2: Bolsa grande (6), com um espaço vazio.
	root.get_node("Upgrades").set("run_bag_slots", 6)
	bag.call("grant", ix.call("vacuum"))
	bag.call("grant", ix.call("lure"))
	await _frames(40)
	await _shot()
	# 3: janela 960×540.
	var was := root.size
	root.size = Vector2i(960, 540)
	await _frames(20)
	await _shot()
	root.size = was
	await _frames(20)
	# 4: pickups no chão, um de cada raridade, perto do jogador (recorte 3×).
	var WE: GDScript = load("res://scripts/wild_enemy.gd")
	var me := player.global_position
	player.set("magnet", 0.0)
	WE.call("drop_active", scene, ix.call("potion"), me + Vector2(-70, -40))
	WE.call("drop_active", scene, ix.call("shield"), me + Vector2(0, -50))
	WE.call("drop_active", scene, ix.call("rarecandy"), me + Vector2(70, -40))
	await _frames(30)
	var c := Vector2i(640, 330)
	await _zoom(Rect2i(c - Vector2i(213, 120), Vector2i(427, 240)))
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	await _frames(2)
	# 5: tela de troca (bolsa cheia de novo, em 3 espaços).
	root.get_node("Upgrades").set("run_bag_slots", 3)
	(bag.get("slots") as Array).resize(3)
	(bag.get("slots") as Array).assign([ix.call("potion"), ix.call("shield"), ix.call("xspeed")])
	bag.emit_signal("changed")
	bag.call("offer", ix.call("flash"))
	await _frames(20)
	await _shot()
	var hud := scene.get_node("HUD")
	var ui: Node = (hud.call("piece", "Actives") as Node).call("pick_ui")
	ui.call("cancel")
	await _wait_ms(400)
	ui.call("cancel")
	await _frames(4)
	# 6: seletor do Doce Raro (com um potenciador e um segundo golpe).
	var mbag: Node = player.get_node("MoveBag")
	mbag.call("try_add", "flamethrower", 1)
	mbag.call("try_add_buff", "sunny-day", 2)
	mbag.call("level_up", "ember")
	(bag.get("slots") as Array)[0] = ix.call("rarecandy")
	bag.emit_signal("changed")
	bag.call("use", 0)
	await _frames(20)
	await _shot()
	ui.call("cancel")
	await _frames(4)
	# 7 e 8: Bomba de Clarão.
	(bag.get("slots") as Array)[2] = ix.call("flash")
	bag.emit_signal("changed")
	await _frames(2)
	bag.call("use", 2)
	await _frames(3)
	await _shot()
	await _frames(12)
	await _shot()
	scene.queue_free()
	await _frames(4)
	# 9: Tenda, aba Treinador, com as duas melhorias novas compradas.
	var data: Dictionary = save.call("data")
	data["coins"] = 9400
	data["tupg"] = {"slots": 2, "itemluck": 3, "chest": 1}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(4)
	title.call("open_upgrades")
	await _frames(4)
	var tent: Node = title.get("_upgrades")
	tent.call("show_kind", "trainer")
	await _frames(4)
	var cards: Array = (tent.get("_cards") as Dictionary)["trainer"]
	((cards[cards.size() - 1] as Control).get_meta("button") as Button).grab_focus()
	await _frames(30)
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
		if _frames_dir != "":
			_shots[i].save_png("%s/frame_%d.png" % [_frames_dir, i + 1])
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAPTURA %s" % path)
	_done = true
	quit()
