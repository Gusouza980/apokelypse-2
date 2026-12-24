extends SceneTree

## Captura da skin Caldeira do Moltres (plano 2026-12-23-skin-caldeira-moltres.md): ficha da Pokédex e partida com o Moltres de
## verdade (posse e escolha só na memória), andando e atirando nas 8 direções, e a versão brilhante pelo atalho do dev_panel.
## Uso: XDG_DATA_HOME=/tmp/x godot --path . --fixed-fps 60 --resolution 1280x720 -s res://tools/capture_skin_caldeira.gd -- --out=/pasta

const STEPS: Array[Array] = [[KEY_S], [KEY_S, KEY_D], [KEY_D], [KEY_D, KEY_W], [KEY_W], [KEY_A], [KEY_S], [KEY_D, KEY_W]]

var _out := "user://"
var _frame := 0
var _title: Node
var _run: Node
var _held: Array = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
	root.size = Vector2i(1280, 720)
	root.get_node("Rng").set("fixed_seed", 7)
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)


func _shot(tag: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, tag])


func _hold(keys: Array) -> void:
	for pressed: bool in [false, true]:
		for key: Key in (keys if pressed else _held):
			var ev := InputEventKey.new()
			ev.physical_keycode = key
			ev.keycode = key
			ev.pressed = pressed
			Input.parse_input_event(ev)
	_held = keys


func _process(_delta: float) -> bool:
	_frame += 1
	var cfg: Node = root.get_node("RunConfig")
	var save: Node = root.get_node("SaveGame")
	if _frame == 2:
		save.call("use_memory_defaults")
		cfg.call("grant", 146)
		cfg.set("dex", 146)
		Skins.grant_line(save.call("data"), 146, "caldeira", 1)
		print("escolheu: ", save.call("set_appearance", 146, false, "caldeira"))
	elif _frame == 300:
		_title.call("back_to_title")
	elif _frame == 340:
		_shot("caldeira_acampamento")
		_title.call("open_looks")
	elif _frame == 420:
		_shot("caldeira_ficha")
		_title.queue_free()
		_run = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_run)
	elif _frame > 600 and _frame <= 600 + 8 * 45:
		var k := (_frame - 601) / 45
		if (_frame - 601) % 45 == 0:
			if k == 5:
				_run.get_node("Charmander").call("debug_wear", 146, "caldeira", true)
			_hold(STEPS[k])
			# A mira segue o mouse: uma direção por passo, da frente em volta.
			root.warp_mouse(Vector2(640, 360) + Vector2.DOWN.rotated(-TAU * k / 8.0) * 300.0)
		elif (_frame - 601) % 45 == 40:
			_shot("caldeira_run_%d" % k)
	elif _frame > 1000:
		var body := _run.get_node("Charmander/Sprite") as Sprite2D
		print("folha: ", body.texture.resource_path)
		quit()
		return true
	return false
