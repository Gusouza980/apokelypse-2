extends SceneTree

## Capturas da Maestria (plano 2026-12-09-maestria), em 1280×720 e com janela (não headless). Dados de exemplo só na
## memória (tools/mastery_fixture.gd: SaveGame.use_memory_defaults). Montagem 2×2 em docs/maestria.png:
## aba Progresso com a opção; Maestria no Fogo (nível 12, temático do 10 ganho); no Veneno (muitos Pokémon e híbridos);
## fim da run com a seção de Maestria (subiu de nível e medalha nova).
## Uso: godot --path . -s res://tools/capture_mastery.gd [-- --out=docs/maestria.png]

const Fixture := preload("res://tools/mastery_fixture.gd")
const CELL := Vector2i(1280, 720)

var _out := "res://docs/maestria.png"
var _scene: Node
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _shot() -> void:
	# O aviso de conquista do Diário (os dados de exemplo destravam algumas) cobriria a tela.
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
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(20)
	_scene.call("select_tab", "progress")
	await _frames(30)
	await _shot()
	_scene.call("open_mastery")
	await _frames(20)
	await _shot()
	var ui: Control = _scene.get("_mastery")
	ui.call("select_type", "poison")
	await _frames(10)
	# Rola até os híbridos (Veneno como tipo secundário).
	(ui.get("_mons_scroll") as ScrollContainer).scroll_vertical = 240
	await _frames(4)
	await _shot()
	_scene.call("back_to_title")
	(_scene.get_node("UI") as CanvasLayer).visible = false
	await _frames(5)
	var end: CanvasLayer = (load("res://scripts/run_end_ui.gd") as GDScript).new()
	root.add_child(end)
	await _frames(2)
	end.call("show_result", true, "15:00", 12, 1340, {"coins": 140, "total_coins": 1900, "parts": {"time": 80, "kills": 60},
		"record": true, "ticket": 1,
		"mastery": {"dex": 1, "name": "Bulbasaur", "kills": 1340, "total": 4100,
			"medals": [{"type": "grass", "sec": false, "idx": 1, "need": 3000}],
			"rows": [{"type": "grass", "sec": false, "count": 2, "have": 4100, "need": 6000, "lv_from": 1, "lv_to": 2},
				{"type": "poison", "sec": true, "count": 1, "have": 4100, "need": 6000, "lv_from": 3, "lv_to": 3}]}})
	await _frames(150)
	await _shot()
	var sheet := Image.create(CELL.x * 2 + 12, CELL.y * 2 + 12, false, Image.FORMAT_RGB8)
	sheet.fill(Color("202020"))
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(Vector2i.ZERO, CELL), Vector2i(4 + (i % 2) * (CELL.x + 4), 4 + (i / 2) * (CELL.y + 4)))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("salvo ", path)
	quit()
	_done = true
