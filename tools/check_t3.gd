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
	var player: Node = _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	if not bool(bag.call("has", "ember")) or bool(bag.call("has", "flamethrower")) or bool(bag.call("has", "fire-spin")):
		push_error("bolsa inicial errada")
		quit(1)
		return
	var spin: Node = player.get_node("FireSpin")
	var jet: Node = player.get_node("FlameJet")
	if bool(spin.visible) or bool(jet.visible):
		push_error("golpe extra visivel no inicio")
		quit(1)
		return
	player._physics_process(0.2)
	var ember := false
	for child in _scene.get_children():
		if str(child.name).begins_with("EmberShot"):
			ember = true
	if not ember:
		push_error("ascuas nao disparou")
		quit(1)
		return
	if bool(jet.visible) or bool(jet.get("active")):
		push_error("lanca-chamas disparou sem estar equipado")
		quit(1)
		return
	if bool(spin.visible):
		push_error("giro visivel")
		quit(1)
		return
	if not bool(bag.call("try_add", "flamethrower")):
		push_error("nao equipou o segundo golpe")
		quit(1)
		return
	if bool(bag.call("try_add", "fire-spin")):
		push_error("terceiro golpe entrou")
		quit(1)
		return
	if not bool(bag.call("replace", "ember", "fire-spin")):
		push_error("troca falhou")
		quit(1)
		return
	if bool(bag.call("has", "ember")) or not bool(bag.call("has", "fire-spin")):
		push_error("bolsa depois da troca")
		quit(1)
		return
	var src := FileAccess.get_file_as_string("res://scripts/charmander.gd")
	if src.find("ember_on") >= 0 or src.find("KEY_1") >= 0:
		push_error("tecla 1 ainda liga golpe")
		quit(1)
		return
	var help: String = player.hud_line()
	if help.find("sobe de nível para aprender golpes") < 0 or help.find("Q mira: mouse") < 0:
		push_error("ajuda: %s" % help)
		quit(1)
		return
	print("T3_OK")
	quit()
