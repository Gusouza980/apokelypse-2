extends SceneTree

var _scene: Node
var _wait: int = 0
var _phase: int = 0

func _initialize() -> void:
	root.get_node("RunConfig").dex = 4
	root.get_node("RunConfig").mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	if _phase == 0:
		paused = true
		_scene.get_node("RunDirector").call("play_again")
		if paused:
			push_error("de novo deixou a arvore pausada")
			quit(1)
			return true
		_phase = 1
		return false
	var current := current_scene
	if current == null or not str(current.scene_file_path).ends_with("title.tscn"):
		push_error("de novo nao voltou ao titulo")
		quit(1)
		return true
	print("T11_OK")
	quit()
	return true
