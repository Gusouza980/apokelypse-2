extends SceneTree

## Prancha do redemoinho de Cerulean (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3v):
## docs/map-mechanics/espuma-redemoinho.png. Tela cheia com HUD e horda, a seta, abrir e fechar, o puxão, a carta subindo, os
## ícones, o fim de run, o mapa de Kanto e o painel. Só usa o save em memória. Precisa de janela. Uso:
##   godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_tide_whirl.gd -- [--dir=pasta] [--only=run|mapa]

const ITEM := "tide_chart"
const ISLES := "seafoam_islands"
const SCREEN := Vector2i(1280, 720)
const GAP := 6


class FakeSync extends Node: ## conta de mentira: sem ela o build de desenvolvimento abre o mapa inteiro
	func enqueue(_event: Dictionary) -> void:
		pass
	func mark_dirty() -> void:
		pass
	func stop() -> void:
		pass
	func request_quit() -> void:
		pass


var _dir := "res://docs/map-mechanics"
var _only := ""
var _sheet := Image.create(1932, 3546, false, Image.FORMAT_RGB8)
var _started := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			_dir = a.trim_prefix("--dir=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")
	_sheet.fill(Color("120c1c"))


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_main()
	return false


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _put(crop: Rect2i, zoom: int, at: Vector2i) -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	img = img.get_region(crop)
	img.resize(crop.size.x * zoom, crop.size.y * zoom, Image.INTERPOLATE_NEAREST)
	_sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), at)


func _main() -> void:
	root.size = SCREEN
	root.get_node("SaveGame").call("use_memory_defaults")
	(root.get_node("Journal").get("_toast_layer") as CanvasLayer).visible = false
	if _only != "mapa":
		await _in_run()
	if _only != "run":
		await _map()
	var path := (ProjectSettings.globalize_path(_dir) if _dir.begins_with("res://") else _dir).path_join("espuma-redemoinho.png")
	_sheet.save_png(path)
	print("capture_tide_whirl: %s" % path)
	quit()


func _in_run() -> void:
	var save: Dictionary = root.get_node("SaveGame").call("data")
	Regions.record_win(save, "cinnabar_gym", "normal", 1000)
	Regions.record_win(save, "cerulean_gym", "normal", 1000)
	var cfg := root.get_node("RunConfig")
	cfg.set("site", "cerulean_gym")
	cfg.set("mode", "normal")
	cfg.set("dex", 4)
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await _frames(5)
	var player := scene.get_node("Charmander") as Node2D
	var run := scene.get_node("RunDirector")
	player.set("dev_god", true)
	run.set("state", "playing")
	run.set("xp_next", 1000000000)
	run.set("time", 149.5)
	for other in ["Elite", "Rift"]:
		var n := run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var whirl := get_first_node_in_group("tide_whirl") as Node2D
	while not bool(whirl.get("open")):
		await process_frame
	var shore: Vector2 = whirl.get("shore")
	var pool: Vector2 = whirl.get("pool")
	var out := (shore - pool).normalized()
	# Seta: o jogador ainda longe, com a horda em volta.
	await _frames(150)
	await _put(Rect2i(320, 180, 640, 360), 1, Vector2i(1286, 0))
	player.global_position = shore + out * 120.0
	await _frames(150)
	await _put(Rect2i(Vector2i.ZERO, SCREEN), 1, Vector2i.ZERO)
	var horde := scene.get_node("Horda") as Node
	horde.process_mode = Node.PROCESS_MODE_DISABLED
	run.set("time", 176.0)
	# Abrir (relógio do nó), girar e fechar, sempre no mesmo recorte.
	var mid := (shore + pool) * 0.5 - player.global_position + Vector2(SCREEN) * 0.5
	var crop := Rect2i(Vector2i(mid) - Vector2i(119, 104), Vector2i(238, 180))
	var k := 0
	for lasts: float in [24.8, 24.45, 12.0, 11.8, 0.45, 0.15]:
		whirl.set("left", lasts)
		await _frames(2)
		await _put(crop, 2, Vector2i((k % 4) * 482, 726 + (k / 4) * 366))
		k += 1
	whirl.set("left", 10.0)
	player.global_position = shore + out * 38.0
	await _frames(3)
	mid = (shore + pool) * 0.5 - player.global_position + Vector2(SCREEN) * 0.5
	crop = Rect2i(Vector2i(mid) - Vector2i(119, 104), Vector2i(238, 180))
	for m in 2:
		await _frames(7)
		await _put(crop, 2, Vector2i((k % 4) * 482, 726 + (k / 4) * 366))
		k += 1
	while (run.get("found_keys") as Array).is_empty():
		await process_frame
	await _frames(80)
	await _put(Rect2i(320, 60, 640, 360), 1, Vector2i(1286, 366))
	run.set("won", false)
	run.call("_show_end")
	await _frames(200)
	await _put(Rect2i(Vector2i.ZERO, SCREEN), 1, Vector2i(0, 2820))
	scene.queue_free()
	paused = false
	await _frames(3)


func _map() -> void:
	var x := 0
	for id: String in ["key_plant_card", "key_gold_teeth", "key_tide_chart", "key_tide_chart_floor"]:
		var icon := (load("res://scripts/pixel_icon.gd") as GDScript).call("texture", id) as Texture2D
		var img := icon.get_image()
		img.convert(Image.FORMAT_RGBA8)
		var z := 12 if img.get_width() < 16 else 8
		img.resize(img.get_width() * z, img.get_height() * z, Image.INTERPOLATE_NEAREST)
		var back := Image.create(200, 200, false, Image.FORMAT_RGBA8)
		back.fill(Color("241a30"))
		back.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (Vector2i(200, 200) - img.get_size()) / 2)
		back.convert(Image.FORMAT_RGB8)
		_sheet.blit_rect(back, Rect2i(0, 0, 200, 200), Vector2i(1286 + (x % 3) * 212, 1458 + (x / 3) * 212))
		x += 1
	var save_node := root.get_node("SaveGame")
	save_node.call("use_memory_defaults")
	var save: Dictionary = save_node.call("data")
	save_node.set("sync", FakeSync.new())
	var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
	root.add_child(map)
	for id in ["viridian_forest", "pewter_gym", "cerulean_gym", "cinnabar_gym"]:
		Regions.record_win(save, id, "normal", 1)
	map.call("open_region", "kanto")
	await _frames(20)
	map.call("select_site", ISLES)
	await _frames(20)
	await _put(Rect2i(880, 76, 384, 628), 1, Vector2i(1286, 2184))
	KeyItems.grant(save, ITEM, 5)
	map.call("open_region", "kanto")
	await _frames(260)
	await _put(Rect2i(Vector2i.ZERO, SCREEN), 1, Vector2i(0, 1458))
	await _put(Rect2i(220, 494, 420, 210), 3, Vector2i(0, 2184))
	map.call("select_site", ISLES)
	await _frames(20)
	await _put(Rect2i(880, 76, 384, 628), 1, Vector2i(1286, 2820))
	map.queue_free()
