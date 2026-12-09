extends SceneTree

## Capturas dos objetos equipáveis (plano 2026-12-08-itens, B5), empilhadas numa imagem (cada quadro 1280×720):
## (1) HUD com 3 objetos equipados (Faixa Focus em recarga, um épico, um raro e um lendário) abaixo da bolsa de itens
## ativos; (2) o mesmo numa janela 960×540 (ampliado para o quadro); (3) a tela "manter ou trocar";
## (4) os pickups no chão, um de cada raridade e um item ativo para comparar (recorte ampliado 3×);
## (5) a aba Itens da pausa; (6) a Tenda do Treinador com os Bolsos de objeto (foco na ficha).
## Precisa de janela.
## Uso: godot --path . -s res://tools/capture_items_b5.gd -- --out=docs/itens-equipaveis-capturas.png [--frames=pasta]

var _out := "res://docs/itens-equipaveis-capturas.png"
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
	root.get_node("Upgrades").set("run_held_slots", 3)
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	root.get_node("Upgrades").set("run_held_slots", 3)
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var bag: Node = player.get_node("HeldBag")
	var abag: Node = player.get_node("ActiveBag")
	var H: GDScript = load("res://scripts/held_items.gd")
	var I: GDScript = load("res://scripts/active_items.gd")
	var hx := func(id: String) -> int: return int(H.call("index_of", id))
	var ax := func(id: String) -> int: return int(I.call("index_of", id))
	# 1: três objetos e a bolsa de itens ativos com dois itens.
	for id: String in ["potion", "shield"]:
		abag.call("grant", ax.call(id))
	for id: String in ["focussash", "airballoon", "sturdyfeather"]:
		bag.call("offer", hx.call(id))
	await _frames(4)
	bag.set("_sash_cd", 24.0)
	await _frames(60)
	await _shot()
	# 2: janela 960×540.
	var was := root.size
	root.size = Vector2i(960, 540)
	await _frames(20)
	await _shot()
	root.size = was
	await _frames(20)
	# 3: tela de troca.
	bag.call("offer", hx.call("lifeorb"))
	await _frames(20)
	await _shot()
	var hud := scene.get_node("HUD")
	var ui: Node = (hud.call("piece", "Actives") as Node).call("pick_ui")
	await _wait_ms(400)
	ui.call("cancel")
	await _frames(4)
	# 4: pickups no chão (comum, raro, épico, lendário e um item ativo), recorte 3×.
	var WE: GDScript = load("res://scripts/wild_enemy.gd")
	var me := player.global_position
	player.set("magnet", 0.0)
	var spots := [Vector2(-120, -40), Vector2(-60, -60), Vector2(0, -40), Vector2(60, -60), Vector2(120, -40)]
	var kinds := ["tb_water", "leftovers", "choiceband", "chainlightning"]
	for k in kinds.size():
		var drop := Node2D.new()
		drop.set_script(load("res://scripts/pickups.gd"))
		scene.add_child(drop)
		drop.global_position = me + (spots[k] as Vector2)
		drop.call("setup", "held")
		drop.set("value", hx.call(kinds[k]))
	WE.call("drop_active", scene, ax.call("rarecandy"), me + (spots[4] as Vector2))
	await _frames(30)
	var c := Vector2i(640, 320)
	await _zoom(Rect2i(c - Vector2i(213, 120), Vector2i(427, 240)))
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	await _frames(2)
	# 5: pausa, aba Itens.
	var run := scene.get_node("RunDirector")
	run.call("set_paused", true)
	var menu: Node = run.get_node("PauseMenu")
	menu.call("select_tab", "items")
	await _frames(20)
	await _shot()
	run.call("set_paused", false)
	await _frames(4)
	scene.queue_free()
	await _frames(4)
	# 6: Tenda, aba Treinador, com os Bolsos de objeto comprados (foco na ficha).
	var data: Dictionary = save.call("data")
	data["coins"] = 24000
	data["tupg"] = {"slots": 1, "heldslots": 2, "chest": 1}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(4)
	title.call("open_upgrades")
	await _frames(4)
	var tent: Node = title.get("_upgrades")
	tent.call("show_kind", "trainer")
	await _frames(4)
	var nodes: Dictionary = tent.get("_nodes")
	((nodes["trainer/heldslots"] as Dictionary)["button"] as Button).grab_focus()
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
