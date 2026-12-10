extends SceneTree

## Captura da barra de golpes com potenciadores (plano 2026-12-11-correcoes-2, item 2): dois potenciadores, um deles ativo
## com 3 acúmulos, e golpes para comparar os pontos de nível. Precisa de janela.
## Uso: godot --path . -s res://tools/capture_dock_buffs.gd -- [--out=docs/dock-potenciadores.png]

var _out := "res://docs/dock-potenciadores.png"
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _run() -> void:
	for k in 2:
		await process_frame
	root.get_node("SaveGame").call("use_memory_defaults")
	root.size = Vector2i(1280, 720)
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
	var bag: Node = player.get("bag")
	bag.call("try_add_buff", "quiver-dance")
	bag.call("try_add_buff", "defend-order")
	var live: Object = player.get("buffs")
	var move: Dictionary = bag.call("get_move", "quiver-dance")
	for k in 3:
		live.call("cast", move)
	for k in 30:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var crop := img
	
	crop.save_png(ProjectSettings.globalize_path(_out))
	_done = true
