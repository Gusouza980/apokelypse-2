extends SceneTree

## Capturas do tamanho da HUD (plano 2026-12-08-tamanho-da-hud) numa folha de contato: Grande, Normal e Pequena lado a lado,
## em 1280 × 720 (linha de cima) e 1920 × 1080 (linha de baixo), com a HUD cheia: chefe de marco, elite com seta de borda,
## seta de brilhante, clima, radar do Mapa do tesouro, objetos, itens ativos e aviso. Precisa de janela. Grava os ajustes
## num arquivo de teste (não mexe nos do jogador).
## Uso:
##   godot --path . -s res://tools/capture_hud_size.gd -- [--out=docs/hud-tamanhos.png] [--frames=/pasta]

const SIZES: Array[String] = ["large", "normal", "small"]
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080)]
const CELL := Vector2i(960, 540)
const TEST_FILE := "user://capture_hud_size.cfg"

var _out := "res://docs/hud-tamanhos.png"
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
	root.get_node("SaveGame").call("use_memory_defaults")
	var up: Node = root.get_node("Upgrades")
	up.set("run_held_slots", 3)
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 10:
		await physics_frame
	up.set("run_held_slots", 3)
	up.set("run_map_range", 2200.0)
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var horde := get_first_node_in_group("horde")
	if horde:
		horde.set_physics_process(false)
		horde.set_process(false)
	var H: GDScript = load("res://scripts/held_items.gd")
	var I: GDScript = load("res://scripts/active_items.gd")
	var abag: Node = player.get_node("ActiveBag")
	var bag: Node = player.get_node("HeldBag")
	for id: String in ["potion", "shield"]:
		abag.call("grant", int(I.call("index_of", id)))
	for id: String in ["focussash", "airballoon", "sturdyfeather"]:
		bag.call("offer", int(H.call("index_of", id)))
	# Chefe de marco, elite longe (seta de borda), brilhante longe (seta azul) e chuva.
	var run := scene.get_node("RunDirector")
	var marks: Array = (run.get_script() as GDScript).get_script_constant_map()["_MARKS"]
	run.call("_spawn_milestone", marks[0])
	var er := get_first_node_in_group("elite_run")
	if er != null:
		var ids: Array[String] = ["siphon", "mirror"]
		var e: Node2D = er.call("summon", 300.0, ids)
		if e != null:
			e.global_position = player.global_position + Vector2(-1400, -500)
			var cry: Node = e.get_node_or_null("Entrance")
			if cry != null:
				cry.free()
			e.set("hold_t", 1000.0)
			e.set("max_hp", 1.0e6)
			e.set("hp", 8.0e5)
	var shiny := Node2D.new()
	scene.add_child(shiny)
	shiny.add_to_group("shiny")
	shiny.global_position = player.global_position + Vector2(1600, 300)
	var wr := get_first_node_in_group("weather_run")
	if wr != null:
		wr.call("begin", "rain", 60.0)
	(scene.get_node("HUD")).call("show_banner", "Tamanho da HUD", "")
	await _frames(90)
	var hud := scene.get_node("HUD")
	print("setas: brilhante %d, elite %d; elites no grupo %d" % [int((hud.call("piece", "ShinyArrows") as Node).call("arrow_count")),
		int((hud.call("piece", "EliteArrows") as Node).call("arrow_count")), get_nodes_in_group(&"elite_mark").size()])
	var store: Node = root.get_node("GameSettings")
	for w: Vector2i in WINDOWS:
		root.size = w
		for s: String in SIZES:
			store.call("set_hud_size", s)
			await _frames(20)
			var img: Image = await _grab()
			if _frames_dir != "":
				img.save_png("%s/hud_%s_%dx%d.png" % [_frames_dir, s, w.x, w.y])
			_shots.append(img)
	store.call("set_hud_size", "large")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	_sheet()
	_done = true


func _grab() -> Image:
	var journal := root.get_node_or_null("Journal")
	var toast: CanvasLayer = journal.get("_toast_layer") if journal else null
	if toast:
		toast.visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	return img


## Folha: uma linha por janela, uma coluna por tamanho (Grande, Normal, Pequena).
func _sheet() -> void:
	var cols := SIZES.size()
	var rows := WINDOWS.size()
	var sheet := Image.create(CELL.x * cols + 4 * (cols + 1), CELL.y * rows + 4 * (rows + 1), false, Image.FORMAT_RGB8)
	sheet.fill(Color("120c1c"))
	for i in _shots.size():
		var img := _shots[i]
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_BILINEAR)
		sheet.blit_rect(img, Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % cols) * (CELL.x + 4), 4 + (i / cols) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("HUD_SIZE_CAPTURE %d quadros em %s" % [_shots.size(), path])
