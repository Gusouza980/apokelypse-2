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

func _drop(kind: String) -> Node:
	var player: Node2D = _scene.get_node("Charmander")
	var drop := Node2D.new()
	drop.set_script(load("res://scripts/pickups.gd"))
	_scene.add_child(drop)
	drop.global_position = player.global_position
	drop.setup(kind)
	return drop

func _check() -> void:
	var player: Node = _scene.get_node("Charmander")
	player.hp = 10.0
	var heal := _drop("heal")
	heal._process(0.05)
	if not is_equal_approx(float(player.hp), minf(87.0, 10.0 + 87.0 * 0.3)):
		push_error("cura %s" % str(player.hp))
		quit(1)
		return
	player.hp = 80.0
	var again := _drop("heal")
	again._process(0.05)
	if float(player.hp) > float(player.max_hp):
		push_error("cura passou do maximo")
		quit(1)
		return
	var gem := Node2D.new()
	gem.set_script(load("res://scripts/xp_gem.gd"))
	_scene.add_child(gem)
	gem.global_position = player.global_position + Vector2(400, 0)
	gem.setup(4)
	var magnet := _drop("magnet")
	magnet._process(0.05)
	if not bool(gem.pulled):
		push_error("ima nao puxou")
		quit(1)
		return
	# A bomba fere quem está a até 560 px (um inimigo da horda a 250 px).
	var horde: Node = _scene.get_node("Horda")
	var foe: int = horde.index_of(horde.spawn(horde.species_index(19), (player as Node2D).global_position + Vector2(240, 80)))
	var hp: PackedFloat64Array = horde.hp
	hp[foe] = 100000.0
	horde.hp = hp
	horde.tick(0.0) # reconstrói a grade espacial com o recém-nascido
	var before := float(horde.hp[foe])
	var bomb := _drop("bomb")
	bomb._process(0.05)
	if float(horde.hp[foe]) >= before:
		push_error("bomba nao doeu")
		quit(1)
		return
	print("T9_OK")
	quit()
