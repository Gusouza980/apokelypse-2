extends SceneTree

var _scene: Node
var _wait: int = 0
var _started := false

func _initialize() -> void:
	root.get_node("RunConfig").dex = 4
	root.get_node("RunConfig").mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var run: Node = _scene.get_node("RunDirector")
	var player: Node = _scene.get_node("Charmander")
	if not _started:
		if int(player.species) != 4:
			push_error("nao comecou charmander")
			quit(1)
			return true
		if not bool(run.call("debug_evolve")):
			push_error("nao evoluiu")
			quit(1)
			return true
		if int(player.species) != 4:
			push_error("status mudou antes da cine")
			quit(1)
			return true
		_started = true
		return false
	if str(run.state) == "evolve" and _wait < 2000:
		return false
	if int(player.species) != 5:
		push_error("especie %s" % str(player.species))
		quit(1)
		return true
	print("EVO_OK")
	quit()
	return true
