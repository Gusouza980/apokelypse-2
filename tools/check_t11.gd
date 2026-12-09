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

func get_nodes() -> int:
	return root.get_tree().get_nodes_in_group("milestone").size()

func _check() -> void:
	var run: Node = _scene.get_node("RunDirector")
	var phase: Node = _scene.get_node("FaseFacil")
	var common_before := int(phase._common_alive())
	run._cross_marks(180.0, 240.0)
	if get_nodes() != 1:
		push_error("chefe %s" % get_nodes())
		quit(1)
		return
	if int(phase._common_alive()) != common_before:
		push_error("chefe entrou no teto")
		quit(1)
		return
	if not is_equal_approx(float(phase._boss_pressure()), 0.25):
		push_error("taxa")
		quit(1)
		return
	for slot in run._MARKS:
		run._mark_done[int(slot["at"])] = true
	var before := get_nodes()
	run._cross_marks(0.0, 899.0)
	if get_nodes() != before:
		push_error("f8 soltou chefes")
		quit(1)
		return
	var shot := Node2D.new()
	shot.set_script(load("res://scripts/boss_shot.gd"))
	_scene.add_child(shot)
	shot.launch(Vector2(-640, 480), Vector2(1, 0), 34.0)
	shot._process(0.2)
	if is_instance_valid(shot) and not shot.is_queued_for_deletion():
		push_error("tiro atravessou muro")
		quit(1)
		return
	print("T11_OK")
	quit()
