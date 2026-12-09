extends SceneTree

## Capturas da Maestria na Pokédex (plano 2026-12-09-maestria, seção 8; plano 2026-12-09-filtros-da-pokedex), 1280×720,
## com janela, dados de exemplo só na memória (tools/mastery_fixture.gd). Grade 2 × 2 em docs/pokedex-maestria.png:
## (1) a lista com "MAESTRIA OBTIDA"/"MAESTRIA x%" e as medalhas, e a aba Maestria do Charmander (Fogo 12, 3 medalhas,
## o temático do 10 aceso); (2) o filtro "com maestria" e a aba do Bulbasaur (Grama e Veneno, medalha no secundário);
## (3) o filtro "sem maestria" e a aba do Torchic (sem medalha, barra a caminho da 1ª); (4) a aba Dados do Charmander
## com o botão da Menta.
## Uso: godot --path . -s res://tools/capture_pokedex_mastery.gd [-- --out=docs/pokedex-maestria.png --frames=pasta]

const Fixture := preload("res://tools/mastery_fixture.gd")
const CELL := Vector2i(1280, 720)

var _out := "res://docs/pokedex-maestria.png"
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


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> void:
	(root.get_node("Journal").get("_toast_layer") as CanvasLayer).visible = false
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.get_size() != CELL:
		img.resize(CELL.x, CELL.y, Image.INTERPOLATE_NEAREST)
	_shots.append(img)


func _run() -> void:
	root.size = CELL
	Fixture.fill(self)
	var data: Dictionary = root.get_node("SaveGame").call("data")
	data["bag"] = {"mint": 1}
	var scene := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await _frames(20)
	scene.call("open_dex")
	var dex: Node = scene.get("_dex")
	await _frames(10)
	dex.call("_set_tab", 4)
	dex.call("_select", 4)
	await _frames(400)
	await _shot()
	dex.set("_f_mastery", 1)
	dex.call("_apply_filters")
	dex.call("_select", 1)
	await _frames(60)
	await _shot()
	dex.set("_f_mastery", 2)
	dex.call("_apply_filters")
	dex.call("_select", 255)
	await _frames(60)
	await _shot()
	dex.call("clear_filters")
	dex.call("_select", 4)
	dex.call("_set_tab", 0)
	await _frames(30)
	await _shot()
	var sheet := Image.create(CELL.x * 2, CELL.y * 2, false, Image.FORMAT_RGB8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(CELL.x * (i % 2), CELL.y * (i / 2)))
		if _frames_dir != "":
			_shots[i].save_png("%s/quadro_%d.png" % [_frames_dir, i + 1])
	sheet.save_png(_out)
	print("capture_pokedex_mastery: %d quadros em %s" % [_shots.size(), _out])
	_done = true
	quit()
