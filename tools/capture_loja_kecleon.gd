extends SceneTree

## Capturas da Loja Kecleon (plano 2026-12-09-loja-kecleon), cada quadro 1280×720, empilhados: (1) a aba Mercado do
## acampamento; (2) a LOJA (Menta e as 8 MTs de 09/12/2026) logo depois de comprar a MT Garra de Dragão; (3) a MOCHILA com
## a MT escolhida e quem pode aprender; (4) a Menta: as naturezas do Charmander; (5) a Pokédex, aba Golpes, com o golpe
## aprendido por MT e os que ainda aprende por MT.
## Precisa de janela. Uso: godot --path . -s res://tools/capture_loja_kecleon.gd -- --out=docs/loja-kecleon.png [--frames=pasta]

var _out := "res://docs/loja-kecleon.png"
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
	KecleonShop.day_override = "20261209"
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7, 25, 133, 158] as Array[int]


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
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7, 25, 133, 158] as Array[int]
	var data: Dictionary = save.call("data")
	data["coins"] = 6240
	data["bag"] = {"mint": 1}
	data["tms"] = {"ice-beam": 1}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	# Espera o aviso da conquista "Primeiro parceiro" (save novo) sumir.
	await _frames(420)
	# 1: Mercado no acampamento.
	title.call("select_tab", "market")
	await _frames(40)
	await _shot()
	# 2: a Loja, depois de comprar a Garra de Dragão.
	title.call("open_shop", "shop")
	var shop: Node = title.get("_shop")
	shop.call("_end_intro") # a abertura tem as próprias capturas (capture_loja_kecleon_2.gd)
	await _frames(20)
	shop.call("buy", "tm:dragon-claw")
	await _frames(12)
	await _shot()
	# 3: Mochila com a MT escolhida.
	shop.call("set_tab", "bag")
	shop.call("pick_bag", "tm:dragon-claw")
	await _frames(20)
	await _shot()
	shop.call("use_on", 4)
	await _frames(6)
	# 4: Menta, as naturezas do Charmander.
	shop.call("pick_bag", "mint")
	shop.call("use_on", 4)
	await _frames(20)
	await _shot()
	title.call("back_to_title")
	await _frames(4)
	# 5: Pokédex, aba Golpes do Charmander.
	title.call("open_dex")
	var dex: Node = title.get("_dex")
	dex.call("_set_tab", 1)
	dex.call("_select", 4)
	await _frames(400)
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, Vector2i(1280, 720)), Vector2i(0, 720 * i))
		if _frames_dir != "":
			_shots[i].save_png("%s/quadro_%d.png" % [_frames_dir, i + 1])
	sheet.save_png(_out)
	print("capture_loja_kecleon: %d quadros em %s" % [_shots.size(), _out])
	_done = true
	quit()
