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
	if int(run.xp_for(1)) != 62:
		push_error("curva nivel 1 = %s" % str(run.xp_for(1)))
		quit(1)
		return
	for _i in 12:
		run.add_xp(5.0)
	if int(run.level) != 1 or run.state != "playing":
		push_error("12 orbes subiram cedo")
		quit(1)
		return
	run.add_xp(5.0)
	if int(run.level) != 2 or run.state != "levelup" or not paused:
		push_error("13 orbes nao pararam o jogo")
		quit(1)
		return
	paused = false
	run.state = "playing"
	run.level = 1
	run.xp = 0.0
	run.xp_next = 62
	run.pending_levels = 0
	var player: Node = _scene.get_node("Charmander")
	player.set("down", true)
	run.add_xp(80.0)
	if run.state != "playing" or paused:
		push_error("pausou com o jogador caido")
		quit(1)
		return
	player.set("down", false)
	run.level = 1
	run.xp = 0.0
	run.xp_next = 62
	run.pending_levels = 0
	# Inimigo comum = horda em lote (plano horda-em-lote, T8). Rattata (dex 19), como antes cast[2].
	var horde: Node = _scene.get_node("Horda")
	var h: int = horde.spawn(horde.species_index(19), player.global_position)
	horde.hurt(horde.index_of(h), 999.0, "teste")
	var gem: Node = null
	for child in _scene.get_children():
		if child.get_script() == load("res://scripts/xp_gem.gd"):
			gem = child
	if gem == null:
		push_error("orbe nao nasceu")
		quit(1)
		return
	var xp_before: float = float(run.xp)
	gem._process(0.05)
	if not is_equal_approx(float(run.xp), xp_before + 5.0):
		push_error("coleta xp %s gem %s player %s" % [str(run.xp), str(gem.global_position), str(player.global_position)])
		quit(1)
		return
	print("T2_OK level %s xp %s" % [str(run.level), str(run.xp)])
	quit()
