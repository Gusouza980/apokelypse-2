extends SceneTree

var _dexes: Array[int] = [4, 1]
var _index: int = 0
var _scene: Node
var _wait: int = 0

func _initialize() -> void:
	_next()

func _next() -> void:
	if _scene:
		_scene.free()
		_scene = null
	root.get_node("RunConfig").dex = _dexes[_index]
	root.get_node("RunConfig").mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_wait = 0

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var player: Node = _scene.get_node("Charmander")
	var dex := _dexes[_index]
	if dex == 4:
		if int(player.species) != 4 or not is_equal_approx(float(player.max_hp), 87.0) or not is_equal_approx(float(player.speed_base), 124.8):
			push_error("charm %s %s %s" % [player.species, player.max_hp, player.speed_base])
			quit(1)
			return true
		if not bool(player.bag.call("has", "ember")):
			push_error("sem ascuas")
			quit(1)
			return true
	else:
		if int(player.species) != 1 or not is_equal_approx(float(player.max_hp), 89.0) or not is_equal_approx(float(player.speed_base), 96.0 * 1.20):
			push_error("bulb %s %s %s" % [player.species, player.max_hp, player.speed_base])
			quit(1)
			return true
		if int(player.get_node("Sprite").dex) == 4:
			push_error("folha ainda e charmander")
			quit(1)
			return true
	_index += 1
	if _index >= _dexes.size():
		print("T6_OK")
		quit()
		return true
	_next()
	return false
