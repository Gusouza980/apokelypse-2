extends SceneTree

## Capturas dos prêmios dos mapas secretos (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S5v). Precisa de janela; o
## save fica só na memória. Uso (um caso por execução; a prancha sai de tools/secret_rewards_sheet.py):
##   XDG_DATA_HOME=/tmp/x godot --fixed-fps 60 --resolution 1280x720 --path . -s res://tools/capture_secret_rewards.gd -- --out=/pasta --dex=131
## `--dex=N`: no mapa do prêmio, original / visual / visual brilhante lado a lado, andando (N-andando) e atacando (N-atacando),
## e o jogador com o visual no meio da horda (N-luta e N-luta-s). `--ui`: a aba Visual trancada e liberada, o fim da run de
## cada local e o mapa-múndi com e sem o boato (marcador focado, e quatro passos da animação). `--dificil`: o prêmio do Difícil (Caldeira) no
## painel da Estrada Vitória e no fim da run.

const SITES := {"cobre": "power_plant", "savana": "safari_zone", "aurora": "seafoam_islands", "campeao": "victory_road",
	"sineiro": "sprout_tower", "brasa-velha": "burned_tower", "tempestade": "lake_of_rage", "vitral": "bell_tower", "abissal": "whirl_islands", "cume": "mt_silver"}

var _out := "/tmp"
var _dex := 0
var _ui := false
var _only_world := "--mundo" in OS.get_cmdline_user_args()
var _started := false
var _done := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--dex="):
			_dex = int(a.trim_prefix("--dex="))
		elif a == "--ui":
			_ui = true
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_main()
	return _done


func _main() -> void:
	await _frames(3)
	root.get_node("SaveGame").call("use_memory_defaults")
	(root.get_node("Journal").get("_toast_layer") as CanvasLayer).visible = false
	if _dex > 0:
		await _in_map()
	if "--dificil" in OS.get_cmdline_user_args():
		await _hard()
	if _ui:
		if not _only_world: await _looks()
		await _world()
		if not _only_world: await _ends()
	_done = true


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _snap(tag: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, tag])
	print("SHOT ", tag)


func _skin_of(dex: int) -> String:
	for id: String in SITES:
		if Skins.dex_has(dex, id):
			return id
	return ""


# ---------------------------------------------------------------- no mapa

func _in_map() -> void:
	var skin := _skin_of(_dex)
	var site: String = SITES[skin]
	var sv := root.get_node("SaveGame")
	var cfg := root.get_node("RunConfig")
	cfg.call("grant", _dex)
	sv.call("grant_shiny", _dex, "gacha")
	Skins.grant_line(sv.call("data"), _dex, skin, 1)
	cfg.set("site", site)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(site))
	cfg.set("dex", _dex)
	for lit: bool in [false, true]:
		sv.call("set_appearance", _dex, lit, skin)
		var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		await _frames(5)
		var run := scene.get_node("RunDirector")
		var player := scene.get_node("Charmander") as Node2D
		player.set("dev_god", true)
		scene.get_node("Horda").call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(site), SiteTheme.current()))
		run.set("state", "playing")
		run.set("xp_next", 1000000000)
		run.set("time", 100.0)
		await _frames(150)
		if not lit:
			await _line_up(scene, player, run)
		await _frames(420)
		await _snap("%d-luta%s" % [_dex, "-s" if lit else ""])
		await _frames(37)
		await _snap("%d-luta2%s" % [_dex, "-s" if lit else ""])
		scene.queue_free()
		await _frames(3)


## Três colunas (original, visual, brilhante) e oito direções, com a mesma escala e luz do jogador.
func _line_up(scene: Node, player: Node2D, run: Node) -> void:
	var horde := scene.get_node("Horda") as CanvasItem
	horde.visible = false
	horde.process_mode = Node.PROCESS_MODE_DISABLED
	run.set("state", "still")
	player.visible = false
	var hidden: Array[CanvasLayer] = []
	for n in scene.find_children("*", "CanvasLayer", true, false):
		if (n as CanvasLayer).visible:
			hidden.append(n as CanvasLayer)
			(n as CanvasLayer).visible = false
	var books: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	var cast: Array[PmdSprite] = []
	for row in 3:
		for dir in 8:
			var s := PmdSprite.new()
			var spot := Node2D.new() # o PmdSprite mexe na própria posição (âncora da folha): quem fica no lugar é o pai
			spot.z_index = 50
			player.get_parent().add_child(spot)
			spot.add_child(s)
			s.use_line(_dex, books[str(_dex)])
			if row > 0:
				s.shiny = row == 2
				s.skin = _skin_of(_dex)
			s.facing = dir
			spot.global_position = player.global_position + Vector2(float(dir) * 74.0 - 259.0, float(row) * 92.0 - 76.0)
			cast.append(s)
	for anim: String in ["Walk", "Shoot"]:
		for s in cast:
			if anim == "Walk":
				s.loop("Walk")
			else:
				s.hold_frame("Shoot", 4)
		for k in 14:
			if anim == "Walk":
				for s in cast:
					s.advance(1.0 / 60.0)
			await process_frame
		await _snap("%d-%s" % [_dex, "andando" if anim == "Walk" else "atacando"])
	for s in cast:
		s.get_parent().queue_free()
	for n in hidden:
		n.visible = true
	player.visible = true
	horde.visible = true
	horde.process_mode = Node.PROCESS_MODE_INHERIT
	run.set("state", "playing")


# ---------------------------------------------------------------- telas

func _looks() -> void:
	var sv := root.get_node("SaveGame")
	var cfg := root.get_node("RunConfig")
	for d in [81, 115, 131, 66]:
		cfg.call("grant", d)
	cfg.set("dex", 131)
	var title: Node = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(30)
	title.call("back_to_title")
	title.call("open_looks")
	var dex: Node = title.get("_dex")
	await _frames(50)
	for d in [131, 81]:
		dex.call("_select", d)
		await _frames(30)
		dex.call("look_key", KEY_D)
		dex.call("look_key", KEY_D)
		await _frames(50)
		await _snap("dex-%d-trancado" % d)
	for id: String in SITES:
		var first := int(Skins.by_id(id).dex[0])
		Skins.grant_line(sv.call("data"), first, id, 1)
		sv.call("grant_shiny", first, "gacha")
		sv.call("set_appearance", first, false, id)
	for d in [131, 81, 115, 66]:
		dex.call("_select", 4)
		await _frames(5)
		dex.call("_select", d)
		await _frames(60)
		await _snap("dex-%d-liberado" % d)
	title.queue_free()
	await _frames(3)


func _world() -> void:
	var sv := root.get_node("SaveGame")
	sv.call("use_memory_defaults")
	var save: Dictionary = sv.call("data")
	for with_hint: bool in [false, true]:
		if with_hint:
			for id: String in ["power_plant", "seafoam_islands", "victory_road"]:
				Regions.record_win(save, id, "normal", 1000)
		var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
		root.add_child(map)
		map.call("open", "normal")
		await _frames(20)
		await _snap("mundo-%s" % ("kanto" if with_hint else "antes"))
		map.call("_focus_world_region", "johto")
		await _frames(2)
		await _snap("mundo-%s" % ("johto" if with_hint else "antes-johto"))
		if with_hint:
			for k in 6:
				await _frames(17)
				await _snap("mundo-passo%d" % k)
		map.queue_free()
		await _frames(3)


func _ends() -> void:
	var sv := root.get_node("SaveGame")
	var cfg := root.get_node("RunConfig")
	for id: String in SITES:
		sv.call("use_memory_defaults")
		cfg.set("site", SITES[id])
		cfg.set("mode", "normal")
		cfg.set("dex", 4)
		var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(scene)
		await _frames(40)
		var run := scene.get_node("RunDirector")
		run.set("won", true)
		run.call("_show_end")
		await _frames(200)
		await _snap("fim-%s" % id)
		paused = false
		scene.queue_free()
		await _frames(3)


func _hard() -> void:
	var cfg := root.get_node("RunConfig")
	var map: Control = (load("res://scripts/region_map_ui.gd") as GDScript).new()
	root.add_child(map)
	map.call("open", "hard")
	map.call("open_region", "kanto")
	await _frames(60)
	map.call("select_site", "victory_road")
	await _frames(120)
	await _snap("dificil-painel")
	map.free()
	cfg.set("site", "victory_road")
	cfg.set("mode", "hard")
	cfg.set("dex", 4)
	var scene: Node = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(40)
	var run := scene.get_node("RunDirector")
	run.set("won", true)
	run.call("_show_end")
	await _frames(200)
	await _snap("dificil-fim")
	paused = false
	scene.queue_free()
	await _frames(3)
