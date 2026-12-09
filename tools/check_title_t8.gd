extends SceneTree

var _scene: Node
var _wait: int = 0
var _phase: int = 0

func _initialize() -> void:
	root.get_node("RunConfig").dex = 1
	root.get_node("RunConfig").mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _has(script_path: String) -> bool:
	return _find(_scene, load(script_path))

func _find(n: Node, script: Script) -> bool:
	if n.get_script() == script:
		return true
	for child in n.get_children():
		if _find(child, script):
			return true
	return false

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var player: Node = _scene.get_node("Charmander")
	if _phase == 0:
		player._physics_process(0.7)
		# Chicote de Vinha é melee: sai pelo AreaSystem (plano golpes-agua-planta, T2), que registra o
		# golpe ao lançar (o desenho vai para o FireFx, T4).
		var area := _scene.find_child("AreaSystem", true, false)
		if area == null or not (area.get("_slot_of") as Dictionary).has("vine-whip"):
			push_error("chicote nao saiu")
			quit(1)
			return true
		if _has("res://scripts/ember_shot.gd"):
			push_error("bulbasaur soltou ascuas")
			quit(1)
			return true
		_scene.free()
		root.get_node("RunConfig").dex = 4
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		_phase = 1
		_wait = 0
		return false
	player = _scene.get_node("Charmander")
	player._physics_process(0.2)
	if not _has("res://scripts/ember_shot.gd"):
		push_error("ascuas sumiram")
		quit(1)
		return true
	print("T8_OK")
	quit()
	return true
