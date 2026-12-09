extends SceneTree

## Capturas dos ajustes pós-aprovação da Loja Kecleon (plano 2026-12-09-loja-kecleon), cada quadro 1280×720, em grade
## 2 × 4 (docs/loja-kecleon-2.png): (1–4) a abertura em 0,1 s, 0,35 s, 0,6 s e 0,85 s; (5) a LOJA depois de comprar a
## Garra de Dragão e tentar de novo (selo COMPRADA, "COMPRADAS HOJE: 1 DE 8", o Kecleon diz por quê); (6) a Pokédex,
## aba Golpes do Charmander, com o seletor "Ensinar MT"; (7) a aba Dados com o quadro de naturezas da Menta; (8) a aba
## Golpes depois de ensinar (o resultado e a MT aprendida).
## Precisa de janela. Uso: godot --path . -s res://tools/capture_loja_kecleon_2.gd -- --out=docs/loja-kecleon-2.png [--frames=pasta]

const CELL := Vector2i(1280, 720)
const COLS := 2

var _out := "res://docs/loja-kecleon-2.png"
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


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> void:
	var journal := root.get_node_or_null("Journal")
	if journal and journal.get("_toast_layer") is CanvasLayer:
		(journal.get("_toast_layer") as CanvasLayer).visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_size() != CELL:
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
	_shots.append(img)


func _run() -> void:
	root.size = CELL
	await _frames(2)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7, 25, 133, 158] as Array[int]
	var data: Dictionary = save.call("data")
	data["coins"] = 6240
	data["bag"] = {"mint": 2}
	data["tms"] = {"ice-beam": 1, "thunderbolt": 1}
	data["tmbuy"] = {}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(30)
	# 1–4: a abertura, quadro a quadro (o tempo é posto à mão para os quadros saírem iguais).
	title.call("open_shop", "shop")
	var shop: Node = title.get("_shop")
	await _frames(20)
	for t in [0.1, 0.35, 0.6, 0.85]:
		shop.call("seek_intro", t)
		await _frames(1)
		shop.call("seek_intro", t)
		await _shot()
	shop.call("_end_intro")
	await _frames(4)
	# 5: comprou a Garra de Dragão e tentou de novo.
	shop.call("buy", "tm:dragon-claw")
	await _frames(30)
	shop.call("buy", "tm:dragon-claw")
	await _frames(30)
	await _shot()
	title.call("back_to_title")
	await _frames(4)
	# 6: Pokédex, aba Golpes do Charmander, seletor "Ensinar MT".
	title.call("open_dex")
	var dex: Node = title.get("_dex")
	dex.call("_select", 4)
	dex.call("_set_tab", 1)
	await _frames(30)
	dex.call("open_use_pop")
	await _frames(400)
	await _shot()
	# 7: aba Dados, quadro de naturezas da Menta.
	dex.call("_close_use_pop")
	dex.call("_set_tab", 0)
	await _frames(4)
	dex.call("open_use_pop")
	await _frames(20)
	var keys: Dictionary = dex.get("use_keys")
	if keys.has("nat:adamant"):
		(keys["nat:adamant"] as Button).grab_focus()
	await _frames(10)
	await _shot()
	# 8: aba Golpes depois de ensinar a Garra de Dragão.
	dex.call("_close_use_pop")
	dex.call("_set_tab", 1)
	await _frames(4)
	dex.call("_use_tm", "dragon-claw")
	await _frames(20)
	await _shot()
	var rows := ceili(float(_shots.size()) / float(COLS))
	var sheet := Image.create(CELL.x * COLS, CELL.y * rows, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * (i % COLS), CELL.y * (i / COLS)))
		if _frames_dir != "":
			_shots[i].save_png("%s/quadro_%d.png" % [_frames_dir, i + 1])
	sheet.save_png(_out)
	print("capture_loja_kecleon_2: %d quadros em %s" % [_shots.size(), _out])
	KecleonShop.day_override = ""
	_done = true
	quit()
