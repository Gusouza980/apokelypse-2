extends SceneTree

## Captura do painel de buffs ativos (plano 2026-12-11-correcoes-2, item 3) em 1280 × 720, HUD Grande, com vários buffs
## ao mesmo tempo (altar, bênção de local, potenciador ×3, X Velocidade, Escudo, Frenesi e Sol a favor do Fogo: a ficha
## "+n" aparece), os objetos, os itens ativos e o clima à mostra. Precisa de janela; grava os ajustes num arquivo de teste.
## Uso:
##   godot --path . -s res://tools/capture_hud_buffs.gd -- [--out=docs/painel-buffs.png]

const TEST_FILE := "user://capture_hud_buffs.cfg"
const VIEW := Vector2i(1280, 720)

var _out := "res://docs/painel-buffs.png"
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.get_node("Rng").set("fixed_seed", 1)
	var store: Node = root.get_node("GameSettings")
	store.set("path", TEST_FILE)
	store.call("load_file")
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


func _run() -> void:
	await _frames(2)
	root.size = VIEW
	root.get_node("SaveGame").call("use_memory_defaults")
	root.get_node("GameSettings").call("set_hud_size", "large")
	var up: Node = root.get_node("Upgrades")
	up.set("run_held_slots", 3)
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	up.set("run_held_slots", 3)
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var H: GDScript = load("res://scripts/held_items.gd")
	var I: GDScript = load("res://scripts/active_items.gd")
	var abag: Node = player.get_node("ActiveBag")
	for id: String in ["potion", "flash"]:
		abag.call("grant", int(I.call("index_of", id)))
	var held: Node = player.get_node("HeldBag")
	for id: String in ["focussash", "airballoon"]:
		held.call("offer", int(H.call("index_of", id)))
	var wr := get_first_node_in_group("weather_run")
	if wr != null:
		wr.call("begin", "sun", 60.0)
	# Os buffs.
	player.call("add_power", 0)
	SiteBoon.grant("fairy", 0.3, 0.1, 30.0, "Dança da Lua")
	var bag: Node = player.get_node("MoveBag")
	bag.call("try_add_buff", "quiver-dance")
	for k in 3:
		(player.get("buffs") as Buffs).cast(bag.call("get_move", "quiver-dance"))
	player.call("add_xspeed", 20.0)
	player.call("add_shield", 2.5)
	player.call("frenzy_hit")
	player.call("frenzy_hit")
	await _frames(60)
	# Frenesi dura 3 s: renova para aparecer na captura.
	player.call("frenzy_hit")
	player.call("add_shield", 2.5)
	await _frames(20)
	var panel: Node = (scene.get_node("HUD")).call("piece", "Buffs")
	print("fichas: ", panel.call("chip_texts"))
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	print("janela real: ", img.get_size())
	if img.get_size() != VIEW:
		img.resize(VIEW.x, VIEW.y, Image.INTERPOLATE_NEAREST)
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	img.save_png(path)
	print("HUD_BUFFS_CAPTURE ", path)
	SiteBoon.reset()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	_done = true
