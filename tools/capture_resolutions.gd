extends SceneTree

## Capturas das telas num tamanho de janela (plano 2026-12-03-resolucoes). Precisa de janela (não roda em headless).
## Uso: godot --path . --fixed-fps 60 --script res://tools/capture_resolutions.gd -- --win=1280x960 --out=/pasta
## --only=a,b escolhe cenas. Usa o save em memória; não grava ajustes.

const SCENES: Array[String] = ["camp", "loading", "hud", "levelup", "pause", "compare", "end", "rift", "mewtwo", "evolve", "capture"]
const CAMP_SHOTS: Array[String] = ["play", "settings", "collection", "progress", "journal", "dex", "gacha", "upgrades"]

var _win := Vector2i(1280, 720)
var _out := "user://"
var _only: Array[String] = []
var _frame := 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--win="):
			var wh := arg.substr(6).split("x")
			_win = Vector2i(int(wh[0]), int(wh[1]))
		elif arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--only="):
			_only.assign(Array(arg.substr(7).split(",")))
	seed(1)
	root.get_node("Rng").set("fixed_seed", 1)
	_run.call_deferred()


func _run() -> void:
	# Do tamanho do monitor só em tela cheia (a barra do sistema cortaria a janela).
	if _win == DisplayServer.screen_get_size():
		root.mode = Window.MODE_FULLSCREEN
	else:
		root.size = _win
	await _wait(10)
	for id: String in (_only if not _only.is_empty() else SCENES):
		paused = false
		root.get_node("SaveGame").call("use_memory_defaults")
		var scene := await _open(id)
		for child in root.get_children():
			if child == scene:
				child.queue_free()
		await _wait(3)
	print("CAPTURE_OK window=%s view=%s" % [str(root.size), str(root.get_visible_rect().size)])
	quit()


func _open(id: String) -> Node:
	if id == "loading":
		var loading: Control = (load("res://scripts/loading_scene.gd") as GDScript).new()
		root.add_child(loading)
		loading.call("set_progress", 0.6, "Sorteando a horda")
		await _wait(60)
		_shot(id)
		return loading
	var path := "res://scenes/title.tscn" if id == "camp" else "res://scenes/slice_clearing.tscn"
	if id == "evolve":
		root.get_node("RunConfig").set("dex", 4)
	var scene := (load(path) as PackedScene).instantiate()
	root.add_child(scene)
	await _wait(60)
	if id == "camp":
		for tab: String in CAMP_SHOTS:
			if tab in ["dex", "gacha", "upgrades"]:
				scene.call("open_" + tab)
			else:
				scene.call("select_tab", tab)
			await _wait(60)
			_shot("camp_" + tab)
		return scene
	var run := scene.get_node("RunDirector")
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var capture: Node = (load("res://scripts/ally_capture.gd") as GDScript).call("of", self)
	match id:
		"hud":
			run.call("announce", "Maré de Pokémon!", 6.0, "tide")
			await _wait(240)
		"levelup":
			run.call("add_xp", 1000.0)
			await _wait(90)
		"pause":
			run.call("set_paused", true)
			await _wait(20)
			run.get_node("PauseMenu").call("select_tab", "settings")
			await _wait(30)
			_shot("pause_settings")
			run.get_node("PauseMenu").call("select_tab", "status")
			await _wait(30)
		"compare":
			capture.call("debug_offer", 25)
			await _wait(90)
		"end":
			await _wait(200)
			run.call("set_paused", true)
			run.call("abandon")
			await _wait(420)
		"rift":
			run.call("debug_open_rift")
			await _wait(30)
			_shot("rift_hint")
			var portal := scene.get_node("RiftPortal") as Node2D
			for i in 600:
				if is_instance_valid(portal):
					player.global_position = portal.global_position
				await _wait(1)
				if not get_nodes_in_group("legend").is_empty():
					break
			await _wait(90)
		"mewtwo":
			run.call("_begin_mewtwo")
			await _wait(110)
			_shot("mewtwo_title")
			await _wait(560)
		"evolve":
			run.call("debug_evolve")
			await _wait(100)
		"capture":
			capture.set("force", 1)
			capture.call("try_stun", 25, "Pikachu", player.global_position + Vector2(30, 0))
			capture.call("_physics_process", 0.0)
			capture.call("start_capture", capture.get("near"))
			await _wait(150)
	_shot(id)
	return scene


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _shot(name_: String) -> void:
	_frame += 1
	root.get_texture().get_image().save_png("%s/%dx%d_%s.png" % [_out, _win.x, _win.y, name_])
