extends SceneTree

var _scene: Node
var _frames: int = 0

func _initialize() -> void:
	var packed: PackedScene = load("res://scenes/slice_clearing.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_check()
	return true

func _check() -> void:
	var run: Node = _scene.get_node("RunDirector")
	var ui: Node = _scene.get_node("LevelUI")
	var player: Node = _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	bag.call("try_add", "flamethrower")
	run.state = "levelup"
	run._offering = true
	run.pending_levels = 0
	ui.open_cards(2, [{"kind": "new", "id": "fire-spin", "title": "Giro de Fogo", "desc": "Aprende este golpe.", "replace": true}])
	ui._choose(0)
	if str(ui._title.text) != "Soltar qual golpe?":
		push_error("troca de golpe: %s" % str(ui._title.text))
		quit(1)
		return
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	ui._unhandled_input(esc)
	if str(ui._title.text).find("Nível") < 0 or run.state != "levelup":
		push_error("escape nao voltou as cartas")
		quit(1)
		return
	ui._choose(0)
	ui._choose(0)
	if bool(bag.call("has", "ember")) or not bool(bag.call("has", "fire-spin")):
		push_error("golpe antigo ainda bate")
		quit(1)
		return
	player.stat_stacks = {"hp": 1, "atk": 1, "spd": 1}
	var order: Array[String] = ["hp", "atk", "spd"]
	player.stat_order = order
	player.rebuild_stats()
	if not is_equal_approx(float(player.max_hp), 107.0):
		push_error("vida antes %s" % str(player.max_hp))
		quit(1)
		return
	if not bool(run.replace_with({"kind": "stat", "id": "def"}, "hp")):
		push_error("troca de status falhou")
		quit(1)
		return
	if not is_equal_approx(float(player.max_hp), 87.0):
		push_error("vigor ficou %s" % str(player.max_hp))
		quit(1)
		return
	if float(player.hp) > float(player.max_hp):
		push_error("vida passou do maximo")
		quit(1)
		return
	if not is_equal_approx(float(player.dmg_reduce), 0.06) or not is_equal_approx(float(player.atk_mul), 1.10):
		push_error("status %s %s" % [str(player.dmg_reduce), str(player.atk_mul)])
		quit(1)
		return
	print("T8_OK")
	quit()
