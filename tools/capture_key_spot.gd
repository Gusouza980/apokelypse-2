extends SceneTree

## Prancha dos Dentes de Ouro (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2v): docs/map-mechanics/dentes-de-ouro.png.
## Brilho a 500 px e a 300 px, cavando em quatro momentos, o item no chão, os ícones, e o ponto da Safari no mapa de Kanto
## (sem pista, com o boato, a névoa abrindo e aberto). Só usa o save em memória. Precisa de janela. Uso:
##   godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_key_spot.gd -- [--dir=pasta]

const TEETH := "gold_teeth"
const SAFARI := "safari_zone"
const SCREEN := Vector2i(1280, 720)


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
var _sheet := Image.create(1932, 2064, false, Image.FORMAT_RGB8)
var _started := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--dir="):
			_dir = a.trim_prefix("--dir=")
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
	var save_node := root.get_node("SaveGame")
	save_node.call("use_memory_defaults")
	var save: Dictionary = save_node.call("data")
	Regions.record_win(save, "fuchsia_gym", "normal", 1000)
	(root.get_node("Journal").get("_toast_layer") as CanvasLayer).visible = false
	var cfg := root.get_node("RunConfig")
	cfg.set("site", "viridian_forest")
	cfg.set("mode", "normal")
	cfg.set("dex", 4)
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(5)
	var player := scene.get_node("Charmander") as Node2D
	var run := scene.get_node("RunDirector")
	player.set("dev_god", true)
	run.set("state", "playing")
	run.set("time", 30.0)
	(scene.get_node("Horda") as Node).process_mode = Node.PROCESS_MODE_DISABLED
	for n in scene.find_children("*", "CanvasLayer", true, false):
		(n as CanvasLayer).visible = false
	var spot := get_first_node_in_group("key_spot") as Node2D
	var goal := spot.global_position
	var mid := SCREEN / 2
	player.global_position = goal + Vector2(495, 60)
	await _frames(90)
	player.set("magnet", 0.0)
	player.get("bag").process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(40)
	await _put(Rect2i(0, 0, 1280, 720), 1, Vector2i(0, 0))
	player.global_position = goal + Vector2(130, 40)
	await _frames(60)
	await _put(Rect2i(mid.x - 290, mid.y - 180, 320, 240), 2, Vector2i(1292, 0))
	for k in 4:
		while float(spot.get("dug")) < [0.12, 0.4, 0.66, 0.92][k]:
			player.global_position = goal + Vector2(26, 6)
			await process_frame
		await _put(Rect2i(mid.x - 26 - 118, mid.y - 6 - 130, 236, 200), 2, Vector2i(k * 484, 732))
	while is_instance_valid(spot):
		player.global_position = goal + Vector2(34, 6)
		await process_frame
	player.global_position = goal + Vector2(130, 30)
	await _frames(30)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	await _frames(20)
	await _put(Rect2i(mid.x - 130 - 118, mid.y - 30 - 110, 236, 160), 2, Vector2i(0, 1144))
	scene.queue_free()
	await _frames(3)
	# Ícones: os dois itens lado a lado, na célula de 12 e na peça do chão.
	var x := 484
	for id: String in ["key_plant_card", "key_plant_card_floor", "key_gold_teeth", "key_gold_teeth_floor"]:
		var icon := (load("res://scripts/pixel_icon.gd") as GDScript).call("texture", id) as Texture2D
		var img := icon.get_image()
		img.convert(Image.FORMAT_RGBA8)
		var z := 12 if img.get_width() < 16 else 8
		img.resize(img.get_width() * z, img.get_height() * z, Image.INTERPOLATE_NEAREST)
		var back := Image.create(200, 200, false, Image.FORMAT_RGBA8)
		back.fill(Color("241a30"))
		back.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), (Vector2i(200, 200) - img.get_size()) / 2)
		back.convert(Image.FORMAT_RGB8)
		_sheet.blit_rect(back, Rect2i(0, 0, 200, 200), Vector2i(x, 1144))
		x += 212
	# Mapa de Kanto: sem pista, com o boato, névoa no meio, aberto.
	save_node.call("use_memory_defaults")
	save = save_node.call("data")
	save_node.set("sync", FakeSync.new())
	var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
	root.add_child(map)
	for id in ["viridian_forest", "pewter_gym", "cerulean_gym"]:
		Regions.record_win(save, id, "normal", 1)
	var crop := Rect2i(300, 434, 477, 270)
	map.call("open_region", "kanto")
	await _frames(20)
	await _put(crop, 1, Vector2i(484, 1356))
	Regions.record_win(save, "fuchsia_gym", "normal", 1)
	map.call("open_region", "kanto")
	await _frames(20)
	await _put(crop, 1, Vector2i(968, 1356))
	KeyItems.grant(save, TEETH, 5)
	map.call("open_region", "kanto")
	await _frames(int(float(map.get("REVEAL_S")) * 30.0))
	await _put(crop, 1, Vector2i(1452, 1356))
	await _frames(200)
	await _put(crop, 2, Vector2i(0, 1636))
	map.call("select_site", SAFARI)
	await _frames(12)
	await _put(Rect2i(340, 76, 924, 408), 1, Vector2i(966, 1640))
	var path := (ProjectSettings.globalize_path(_dir) if _dir.begins_with("res://") else _dir).path_join("dentes-de-ouro.png")
	_sheet.save_png(path)
	print("SHOT ", path)
	(save_node.get("sync") as Node).free()
	save_node.set("sync", null)
	quit(0)
