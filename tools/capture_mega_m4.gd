extends SceneTree

## Capturas das telas da megaevolução (plano 2026-12-08-megaevolucao, M4), empilhadas numa imagem (quadros 1280×720):
## (1) Pokédex, aba Mega do Charmander (Rara equipada, vínculo 60%, sem a Megapulseira); (2) recorte 2× da tela de
## dados do mesmo; (3) aba Mega do Ralts (duas formas, vínculo cheio, pulseira comprada); (4) o aviso da megapedra
## achada na run; (5) o fim de run com a seção Megaevolução; (6) a Tenda do Treinador com a Megapulseira em foco.
## Precisa de janela.
## Uso: godot --path . -s res://tools/capture_mega_m4.gd -- [--out=docs/mega-ui-capturas.png] [--frames=pasta]

var _out := "res://docs/mega-ui-capturas.png"
var _frames_dir := ""
var _shots: Array[Image] = []
var _started := false
var _done := false
var M: GDScript


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--frames="):
			_frames_dir = arg.substr(9)
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _grab(keep_toast := false) -> Image:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast and not keep_toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	return img


func _shot(keep_toast := false) -> void:
	_shots.append(await _grab(keep_toast))


func _zoom(rect: Rect2i) -> void:
	var img: Image = await _grab()
	var part := img.get_region(rect)
	part.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	_shots.append(part)


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	M = load("res://scripts/mega_evo.gd")
	M.call("ensure")
	var data: Dictionary = save.call("data")
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 6
	cfg.owned = [4, 5, 6, 280, 281, 282, 475] as Array[int]
	data["pbond"]["4"] = 9000.0
	data["pbond"]["280"] = 15000.0
	M.call("add", 6, "c", 12)
	M.call("add", 6, "u", 3)
	M.call("add", 6, "r", 2)
	M.call("add", 6, "l", 1)
	M.call("equip", 4, 6, "r")
	M.call("add", 282, "e", 1)
	M.call("add", 282, "c", 4)
	M.call("add", 475, "u", 10)
	M.call("equip", 280, 282, "e")
	# 1 e 2: aba Mega do Charmander.
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(4)
	title.call("open_dex")
	await _frames(4)
	var dex: Node = title.get("_dex")
	dex.call("_select", 6)
	dex.call("_set_tab", 3)
	dex.call("_mega_choose", 6, "c")
	await _frames(40)
	await _shot()
	var screen := (dex.get("_body") as Control).get_parent().get_parent() as Control
	var r := screen.get_global_rect()
	var c := Vector2i(r.get_center())
	var half := Vector2i(320, 180)
	await _zoom(Rect2i((c - half).clamp(Vector2i.ZERO, Vector2i(1280, 720) - half * 2), half * 2))
	# 3: Ralts, duas formas, pulseira comprada.
	data["tupg"] = {"megabracelet": 1, "megaluck": 2}
	dex.call("_select", 282)
	dex.call("_mega_choose", 475, "u")
	await _frames(40)
	await _shot()
	title.queue_free()
	await _frames(4)
	# 4 e 5: run com Charizard, aviso da pedra e o fim de run.
	cfg.dex = 6
	cfg.mode = "easy"
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 20:
		await physics_frame
	var player := get_first_node_in_group("player") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var mr: Node = player.get_node("MegaRun")
	var journal: Node = root.get_node("Journal")
	(journal.get("_toast_queue") as Array).clear()
	journal.call("_next_toast")
	M.call("add", 6, "e", 1)
	M.call("log_loot", 6, "e")
	mr.emit_signal("stone_found", 6, "e")
	await _frames(30)
	await _shot(true)
	(journal.get("_toast_queue") as Array).clear()
	journal.call("_next_toast")
	mr.call("become_mega")
	for k in 57:
		mr.call("on_kill", 0, false)
	for row: Array in [[6, "c"], [6, "c"], [142, "u"], [65, "r"]]:
		M.call("log_loot", int(row[0]), str(row[1]))
	var end: Node = scene.get_node("RunEnd")
	end.call("show_result", true, "12:34", 18, 1234, {"coins": 420, "total_coins": 9000, "parts": {"time": 300, "kills": 120}})
	await _frames(70)
	var panel := end.find_child("Mega", true, false) as Control
	var scroll := end.get("_scroll") as ScrollContainer
	if panel and scroll:
		scroll.scroll_vertical = int(maxf(0.0, panel.position.y + (panel.get_parent() as Control).position.y - 200.0))
	await _frames(10)
	await _shot()
	scene.queue_free()
	await _frames(4)
	# 6: Tenda, aba Treinador, Megapulseira em foco.
	data["coins"] = 24000
	var title2 := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title2)
	await _frames(4)
	title2.call("open_upgrades")
	await _frames(4)
	var tent: Node = title2.get("_upgrades")
	tent.call("show_kind", "trainer")
	await _frames(4)
	var nodes: Dictionary = tent.get("_nodes")
	((nodes["trainer/megabracelet"] as Dictionary)["button"] as Button).grab_focus()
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
