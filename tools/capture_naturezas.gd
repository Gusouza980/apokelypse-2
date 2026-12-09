extends SceneTree

## Capturas das naturezas e vitaminas (plano 2026-12-09-naturezas-e-vitaminas), cada quadro 1280×720, empilhados:
## (1) a escolha de vitamina depois de pular a carta de nível (com doses já tomadas); (2) uma vez de identidade (troca, veto
## ou baga); (3) a Pokédex, aba Dados, com a natureza do Charmander; (4) a pausa, aba Status, com natureza e vitaminas.
## Precisa de janela. Uso: godot --path . -s res://tools/capture_naturezas.gd -- --out=docs/naturezas-vitaminas.png [--frames=pasta]

const CREATED := 1700000000000 ## conta de exemplo: Charmander Cuidadosa (+Def. Esp. −At. Esp.)

var _out := "res://docs/naturezas-vitaminas.png"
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
	cfg.owned = [4, 1, 7] as Array[int]
	cfg.seen = [2] as Array[int]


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
	(save.call("data") as Dictionary)["created"] = CREATED
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(10)
	var player: Node = scene.get_node("Charmander")
	player.set("dev_god", true)
	for id in ["protein", "protein", "iron", "hp_up", "carbos"]:
		player.call("take_vitamin", id)
	var run: Node = scene.get_node("RunDirector")
	var ui: Node = scene.get_node("LevelUI")
	# 1: pulou a carta, escolha de vitamina (foco na Proteína, se saiu).
	run.set("pending_levels", 1)
	run.call("request_level_up")
	await _frames(30)
	ui.call("skip_card")
	await _frames(40)
	await _shot()
	# 2: as de identidade (o sorteio de 8%: aqui forçado para mostrar).
	ui.set("_opened_ms", 0)
	ui.call("_present", [{"kind": "vitamin", "id": "rr_tok"}, {"kind": "vitamin", "id": "bitter"}])
	ui.call("_paint_banner")
	await _frames(30)
	await _shot()
	ui.call("_choose", 0)
	await _frames(20)
	player.call("take_vitamin", "bitter")
	# 4 (guardado para depois): pausa, aba Status.
	run.call("set_paused", true)
	var menu: Node = run.get_node("PauseMenu")
	menu.call("select_tab", "status")
	await _frames(20)
	var pause_shot: Image
	await RenderingServer.frame_post_draw
	pause_shot = root.get_texture().get_image()
	pause_shot.convert(Image.FORMAT_RGBA8)
	if pause_shot.get_size() != Vector2i(1280, 720):
		pause_shot.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	run.call("set_paused", false)
	await _frames(4)
	scene.queue_free()
	await _frames(4)
	# 3: Pokédex, aba Dados.
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(4)
	title.call("open_dex")
	var dex: Node = title.get("_dex")
	dex.call("_set_tab", 0)
	dex.call("_select", 4)
	await _frames(400)
	await _shot()
	_shots.append(pause_shot)
	var w := 1280
	var h := 720 * _shots.size()
	var sheet := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, Vector2i(1280, 720)), Vector2i(0, 720 * i))
		if _frames_dir != "":
			_shots[i].save_png("%s/quadro_%d.png" % [_frames_dir, i + 1])
	sheet.save_png(_out)
	print("capture_naturezas: %d quadros em %s" % [_shots.size(), _out])
	_done = true
	quit()
