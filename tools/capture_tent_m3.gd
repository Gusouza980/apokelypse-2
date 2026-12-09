extends SceneTree

## Capturas da Tenda do Pokémon (plano 2026-12-08-melhorias-tenda-pokemon, M3): a aba Pokémon rolada até as fichas
## novas, o seletor do Golpe inicial e o do Segundo golpe inicial, empilhados numa imagem (cada quadro 1280×720).
## Também confere o Esc de verdade (pelo Input): fecha só o seletor. Precisa de janela.
## Uso: godot --path . -s res://tools/capture_tent_m3.gd -- --out=docs/tenda-pokemon-capturas.png

var _scene: Node
var _ui: Control
var _out := "res://docs/tenda-pokemon-capturas.png"
var _shots: Array[Image] = []
var _started := false
var _done := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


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
	if img.get_size() != Vector2i(1280, 720):
		img.resize(1280, 720, Image.INTERPOLATE_NEAREST)
	img.convert(Image.FORMAT_RGBA8)
	_shots.append(img)


func _run() -> void:
	await _frames(3)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	data["coins"] = 4200
	data["pupg"] = {"4": {"hp": 3, "atk": 4, "crit": 2, "moves": 1, "dotdmg": 5, "dotcd": 3, "shots": 1, "start": 1, "start2": 1}}
	data["pstart"] = {"4": "flame-wheel"}
	data["pdiff"] = {"4": 1}
	_scene.call("open_upgrades")
	await _frames(4)
	_ui = _scene.get("_upgrades")
	var cards: Array = (_ui.get("_cards") as Dictionary)["poke"]
	((cards[cards.size() - 1] as Control).get_meta("button") as Button).grab_focus()
	await _frames(30)
	await _shot()
	_ui.call("open_picker", "start")
	await _frames(6)
	await _shot()
	# Esc de verdade: fecha só o seletor (a Tenda segue aberta).
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await _frames(3)
	print("ESC_REAL picker=%s tenda=%s" % [_ui.call("picker_open"), _ui.is_visible_in_tree()])
	_ui.call("open_picker", "start2")
	await _frames(6)
	# Desce o foco duas linhas, para mostrar o realce do foco num botão que não é o escolhido.
	for k in 2:
		var down := InputEventAction.new()
		down.action = "ui_down"
		down.pressed = true
		Input.parse_input_event(down)
		await _frames(2)
	await _frames(4)
	await _shot()
	var sheet := Image.create(1280, 720 * _shots.size(), false, Image.FORMAT_RGBA8)
	for i in _shots.size():
		sheet.blit_rect(_shots[i], Rect2i(0, 0, 1280, 720), Vector2i(0, 720 * i))
	var path := ProjectSettings.globalize_path(_out) if _out.begins_with("res://") else _out
	sheet.save_png(path)
	print("CAPTURA %s" % path)
	_done = true
	quit()
