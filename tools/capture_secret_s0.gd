extends SceneTree

## Capturas da fatia S0 dos mapas secretos (plano docs/plans/2026-12-22-kanto-mapas-secretos.md), em folhas compostas:
## segredo-mapa (desconhecido, boato, revelado), segredo-nevoa (a névoa abrindo, quadro a quadro), segredo-painel (os estados
## do painel e o caso de três pistas da Estrada Vitória, com itens de mentira só na memória), segredo-recruta (o tropeço em
## sequência), segredo-cartao (o Cartão no chão, sozinho e no meio da horda) e segredo-achado (aviso e fim de run).
## Só usa o save em memória. As classes que usam os autoloads entram por load(): esta ferramenta é lida antes deles.
## Precisa de janela. Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_secret_s0.gd -- [--dir=docs/map-mechanics] [--only=mapa,run]

const PLANT := "power_plant"
const CARD := "plant_card"
const SCREEN := Vector2i(1280, 720)
const BACK := Color("120c1c")


## Conta online de mentira: com ela, Regions.debug_open() não abre tudo num build de desenvolvimento com janela.
class FakeSync extends Node:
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
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--dir="):
			_dir = arg.substr(6)
		elif arg.begins_with("--only="):
			_only = arg.substr(7)
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg := root.get_node("RunConfig")
	cfg.set("site", "rocket_hideout")
	cfg.set("mode", "normal")
	cfg.set("dex", 4)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_main()
	return _done


func _main() -> void:
	root.size = SCREEN
	await _frames(3)
	root.get_node("SaveGame").call("use_memory_defaults")
	(root.get_node("Journal").get("_toast_layer") as CanvasLayer).visible = false
	if _only == "" or _only.contains("mapa"):
		await _map()
	if _only == "" or _only.contains("run"):
		await _in_run()
	_done = true


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _grab(crop := Rect2i(Vector2i.ZERO, SCREEN), zoom := 1) -> Image:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_size() != SCREEN:
		img.resize(SCREEN.x, SCREEN.y, Image.INTERPOLATE_NEAREST)
	var out := img.get_region(crop)
	if zoom > 1:
		out.resize(crop.size.x * zoom, crop.size.y * zoom, Image.INTERPOLATE_NEAREST)
	return out


func _sheet(shots: Array[Image], cols: int, file: String) -> void:
	var cell := shots[0].get_size()
	var rows := ceili(float(shots.size()) / float(cols))
	var img := Image.create((cell.x + 4) * cols + 4, (cell.y + 4) * rows + 4, false, Image.FORMAT_RGB8)
	img.fill(BACK)
	for i in shots.size():
		img.blit_rect(shots[i], Rect2i(Vector2i.ZERO, cell), Vector2i(4 + (i % cols) * (cell.x + 4), 4 + (i / cols) * (cell.y + 4)))
	var path := (ProjectSettings.globalize_path(_dir) if _dir.begins_with("res://") else _dir).path_join(file)
	img.save_png(path)
	print("capture_secret_s0: %s" % path)


# ---------------------------------------------------------------- mapa regional

func _map() -> void:
	var save: Dictionary = root.get_node("SaveGame").call("data")
	root.get_node("SaveGame").set("sync", FakeSync.new())
	var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
	root.add_child(map)
	for id in ["viridian_forest", "pewter_gym", "cerulean_gym"]:
		Regions.record_win(save, id, "normal", 1)
	map.call("open_region", "kanto")
	var maps: Array[Image] = []
	var panels: Array[Image] = []
	var panel := Rect2i(880, 76, 384, 628)
	await _frames(12)
	maps.append(await _grab(Rect2i(16, 76, 864, 628)))
	map.call("select_site", PLANT)
	await _frames(12)
	panels.append(await _grab(panel))
	Regions.record_win(save, "vermilion_gym", "normal", 1)
	map.call("open_region", "kanto")
	await _frames(12)
	maps.append(await _grab(Rect2i(16, 76, 864, 628)))
	map.call("select_site", PLANT)
	await _frames(12)
	panels.append(await _grab(panel))
	# A névoa: um quadro da tela a cada passo dela.
	KeyItems.grant(save, CARD, 5)
	map.call("open_region", "kanto")
	var fog: Array[Image] = []
	var step := roundi(float(map.get("REVEAL_S")) / float(MapArt.FOG_STEPS - 1) * 60.0)
	await _frames(2)
	for k in MapArt.FOG_STEPS:
		fog.append(await _grab(Rect2i(690, 200, 170, 170), 2))
		await _frames(step)
	_sheet(fog, 5, "segredo-nevoa.png")
	await _frames(20)
	maps.append(await _grab(Rect2i(16, 76, 864, 628)))
	map.call("select_site", PLANT)
	await _frames(12)
	panels.append(await _grab(panel))
	_sheet(maps, 2, "segredo-mapa.png")
	# Três pistas (Estrada Vitória): dois itens de mentira pendurados na Usina, um deles já achado.
	var plant := Regions.site(PLANT)
	for id: String in ["seal_a", "seal_b"]:
		var it := KeyItems.Item.new()
		it.id = id
		it.name = "Selo da Colmeia"
		it.rumor_after = ["vermilion_gym"] as Array[String]
		it.rumor = "Três guardiões, três selos: a colmeia, a lua e a saudade."
		it.rumor_clear = it.rumor
		KeyItems._by_id[id] = it
		plant.req_keys.append(id)
	map.call("select_site", PLANT)
	await _frames(12)
	panels.append(await _grab(panel))
	(save["key_items"] as Dictionary).clear()
	map.call("select_site", PLANT)
	await _frames(12)
	panels.append(await _grab(panel))
	plant.req_keys.resize(1)
	_sheet(panels, 5, "segredo-painel.png")
	map.queue_free()
	(root.get_node("SaveGame").get("sync") as Node).free()
	root.get_node("SaveGame").set("sync", null)
	root.get_node("SaveGame").call("use_memory_defaults")
	await _frames(2)


# ---------------------------------------------------------------- na run

func _in_run() -> void:
	var stress: Node = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
	stress.set("quit_when_done", false)
	stress.set("duration", 9999.0)
	stress.set("count", 0)
	stress.set("use_horde", true)
	stress.set("run_cast", true)
	stress.set("floaters", false)
	root.add_child(stress)
	await _frames(4)
	var player := stress.find_child("Charmander", true, false) as Node2D
	var run := stress.find_child("RunDirector", true, false)
	player.set("dev_god", true)
	run.set("time", 200.0)
	await _frames(30)
	player.process_mode = Node.PROCESS_MODE_DISABLED # sem golpes por cima das peças
	await _frames(60)
	var host := get_first_node_in_group("world")
	var mid := Vector2(SCREEN) * 0.5
	# O tropeço, como o Assalto o cria: o recruta reaparece a 170 px e corre até onde o Meowth caiu.
	var shots: Array[Image] = []
	for variant: String in ["m", "f"]:
		var side := 1.0 if variant == "m" else -1.0
		var at := player.global_position + Vector2(30.0 * side, -110.0)
		var grunt: Node2D = (load("res://scripts/rocket_grunt.gd") as GDScript).new()
		host.add_child(grunt)
		grunt.global_position = at - Vector2(170.0 * side, 20.0)
		grunt.call("setup", variant)
		grunt.connect("tripped", func(spot: Vector2) -> void: KeyItems.drop(self, CARD, spot))
		if variant == "m":
			(load("res://scripts/thief_meowth.gd") as GDScript).call("drop_coins", self, at, 60, 6)
		grunt.call("stumble_to", at)
		for k in 18:
			var crop := Rect2i(Vector2i(mid + Vector2(-30.0 * side - 170.0, -110.0 - 120.0)), Vector2i(340, 170))
			shots.append(await _grab(crop))
			await _frames(5 if k < 14 else 8)
		await _frames(100)
		for n in get_nodes_in_group("key_item"):
			n.queue_free()
		for n in get_nodes_in_group("pickup"):
			n.queue_free()
		await _frames(2)
	_sheet(shots, 6, "segredo-recruta.png")
	# O Cartão no chão: de perto, ao lado das outras peças, e no meio da horda.
	var cards: Array[Image] = []
	var card := KeyItems.drop(self, CARD, player.global_position + Vector2(150, -90))
	if card == null:
		push_error("o Cartão não caiu")
		return
	var kinds: Array = [["ticket", 0], ["active", 0], ["held", 0], ["coin", 5]]
	for i in kinds.size():
		var p := Node2D.new()
		p.set_script(load("res://scripts/pickups.gd"))
		host.add_child(p)
		p.set("value", int(kinds[i][1]))
		p.global_position = player.global_position + Vector2(-190.0 + 60.0 * float(i), -100.0)
		p.call("setup", str(kinds[i][0]))
	for k in 3:
		await _frames(11)
		cards.append(await _grab(Rect2i(Vector2i(mid) - Vector2i(240, 190), Vector2i(480, 270)), 2))
	stress.set("count", 150)
	await _frames(200)
	cards.append(await _grab(Rect2i(Vector2i(mid) - Vector2i(240, 190), Vector2i(480, 270)), 2))
	_sheet(cards, 2, "segredo-cartao.png")
	var found: Array[Image] = []
	found.append(await _grab())
	stress.set("count", 0)
	player.process_mode = Node.PROCESS_MODE_INHERIT
	card.global_position = player.global_position
	await _frames(40)
	found.append(await _grab())
	run.set("won", false)
	run.call("_show_end")
	await _frames(200)
	found.append(await _grab())
	_sheet(found, 1, "segredo-achado.png")
