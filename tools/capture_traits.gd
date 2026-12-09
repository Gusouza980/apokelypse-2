extends SceneTree

## Capturas das traits (plano 2026-12-09-traits), cada quadro 1280×720, empilhados:
## (1) tela de Traits pela Coleção (1 vaga, coleção com várias raridades, foco num cartão: comparação);
## (2) a mesma tela com 3 vagas forçadas (como a maestria abrirá); (3) Pokédex, aba Dados, com o bloco Trait;
## (4) gacha ×1 com trait Lendária nova; (5) gacha ×10 com selos de trait (foco numa casa com trait);
## (6) pausa, aba Status, com a trait da run.
## Precisa de janela. Uso: godot --path . -s res://tools/capture_traits.gd -- --out=docs/traits.png [--frames=pasta]

var _out := "res://docs/traits.png"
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
	cfg.owned = [4, 1, 7, 25, 133] as Array[int]
	cfg.tickets = 30


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> void:
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGBA8)
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	_shots.append(img)


func _run() -> void:
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	var cfg: Node = root.get_node("RunConfig")
	cfg.owned = [4, 1, 7, 25, 133] as Array[int]
	cfg.dex = 4
	cfg.tickets = 30
	for id in ["typeAtk:fire:4", "atk:2", "cdr:3", "hp:0", "typeDef:water:1", "dr:2", "spd:1"]:
		Traits.grant(data, 4, id)
	Traits.equip(data, 4, 0, "typeAtk:fire:4")
	Traits.grant(data, 1, "xp:3")
	Traits.grant(data, 7, "crit:4")
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(6)
	# 1: Traits pela Coleção, foco no Emblema do Punho (comparação com a equipada).
	title.call("open_traits")
	var ui: Node = title.get("_traits")
	await _frames(20)
	(ui.call("card_button", "atk:2") as Button).grab_focus()
	await _frames(20)
	await _shot()
	# 2: 3 vagas forçadas.
	Traits.slots_override = 3
	Traits.equip(data, 4, 1, "cdr:3")
	ui.call("open", 4)
	ui.call("set_slot", 2)
	await _frames(6)
	(ui.call("card_button", "dr:2") as Button).grab_focus()
	await _frames(20)
	await _shot()
	Traits.slots_override = 0
	# 3: Pokédex, aba Dados (bloco Trait).
	title.call("_close_traits")
	title.call("open_dex")
	var dex: Node = title.get("_dex")
	dex.call("_set_tab", 0)
	dex.call("_select", 4)
	await _frames(300)
	# A tela de dados rola até o bloco Trait (abaixo da natureza).
	((dex.get("_body") as Control).get_parent() as ScrollContainer).scroll_vertical = 9999
	await _frames(4)
	await _shot()
	title.call("back_to_title")
	# 4: gacha ×1 com uma Lendária nova.
	title.call("open_gacha")
	var gacha: Node = title.get("_gacha")
	await _frames(30)
	Traits.force_next = "slotDmg:4"
	var got: Array = (load("res://scripts/gacha_roll.gd") as Script).call("pull", 1, 1)
	gacha.set("_busy", true)
	gacha.call("_play_single", got[0])
	await _frames(20)
	gacha.call("_advance")
	await _frames(60)
	await _shot()
	gacha.call("_end_scene")
	await _frames(10)
	# 5: ×10 com traits (forçadas para mostrar todas as raridades num quadro).
	Rng_seed(7)
	var ten: Array = (load("res://scripts/gacha_roll.gd") as Script).call("pull", 10, 2)
	var demo := ["hp:0", "", "typeAtk:water:1", "", "shotSlow:2", "atk:2", "", "crit:3", "", "homing:4"]
	for i in ten.size():
		(ten[i] as Dictionary)["trait"] = demo[i]
		(ten[i] as Dictionary)["trait_new"] = demo[i] != "" and i != 5
	gacha.set("_busy", true)
	gacha.call("_play_ten", ten)
	await _frames(20)
	gacha.call("_advance")
	await _frames(60)
	var slots: Array = gacha.get("_slots")
	((slots[9] as Dictionary)["btn"] as Button).grab_focus()
	await _frames(10)
	await _shot()
	gacha.call("_end_scene")
	title.queue_free()
	await _frames(6)
	# 6: pausa, aba Status, com a trait.
	Traits.equip(data, 4, 0, "typeAtk:fire:4")
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(12)
	scene.get_node("Charmander").set("dev_god", true)
	var run: Node = scene.get_node("RunDirector")
	run.call("set_paused", true)
	var menu: Node = run.get_node("PauseMenu")
	menu.call("select_tab", "status")
	await _frames(20)
	await _shot()
	var w := 1280
	var h := 720 * _shots.size()
	var sheet := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, Vector2i(1280, 720)), Vector2i(0, 720 * i))
		if _frames_dir != "":
			_shots[i].save_png("%s/quadro_%d.png" % [_frames_dir, i + 1])
	sheet.save_png(_out)
	print("capture_traits: %d quadros em %s" % [_shots.size(), _out])
	_done = true
	quit()


func Rng_seed(v: int) -> void:
	root.get_node("Rng").gacha.seed = v
