extends SceneTree

var _modes: Array[String] = ["easy", "normal", "hard"]
var _index: int = 0
var _scene: Node
var _wait: int = 0

func _initialize() -> void:
	_next()

func _next() -> void:
	if _scene:
		_scene.free()
		_scene = null
	var cfg: Node = root.get_node("RunConfig")
	cfg.mode = _modes[_index]
	var packed: PackedScene = load("res://scenes/slice_clearing.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)
	_wait = 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var player: Node = _scene.get_node("Charmander")
	var run: Node = _scene.get_node("RunDirector")
	var speed := float(player.speed_base)
	var hp := int(run._finale_hp())
	var mode := _modes[_index]
	if mode == "easy" and (not is_equal_approx(speed, 124.8) or hp != 23625):
		push_error("facil %s %s" % [speed, hp])
		quit(1)
		return true
	if mode == "normal" and (not is_equal_approx(speed, 104.0) or hp != 81900): # 35 × 900 × 2,6
		push_error("normal %s %s" % [speed, hp])
		quit(1)
		return true
	if mode == "hard" and hp != int(35.0 * 900.0 * Difficulty.of("hard").boss_hp): # 35 × 900 × vida de chefe do Difícil (data/difficulty.json)
		push_error("dificil %s" % hp)
		quit(1)
		return true
	_index += 1
	if _index >= _modes.size():
		print("T3_OK")
		quit()
		return true
	_next()
	return false
