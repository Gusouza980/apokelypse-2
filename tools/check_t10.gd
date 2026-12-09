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
	var player: Node = _scene.get_node("Charmander")
	var end: Node = _scene.get_node("RunEnd")
	var spot: Vector2 = (player as Node2D).global_position
	# Inimigo comum = horda em lote (plano horda-em-lote, T8). Rattata (dex 19), como antes cast[2].
	var horde: Node = _scene.get_node("Horda")
	var h: int = horde.spawn(horde.species_index(19), spot + Vector2(30, 0))
	horde.hurt(horde.index_of(h), 999.0, "teste")
	if int(run.kills) != 1:
		push_error("abate %s" % str(run.kills))
		quit(1)
		return
	player._hurt_cd = 0.0
	player.hurt(500.0, "teste")
	if (player as Node2D).global_position != spot:
		push_error("teleportou")
		quit(1)
		return
	run._process(1.3)
	if str(end._title.text) != "Você caiu":
		push_error("painel %s" % str(end._title.text))
		quit(1)
		return
	run.win()
	if str(end._title.text) != "Você caiu":
		push_error("vitoria por cima da derrota")
		quit(1)
		return
	run.state = "playing"
	run._end_shown = false
	run.win()
	run._process(1.05)
	if str(end._title.text) != "Vitória!":
		push_error("vitoria %s" % str(end._title.text))
		quit(1)
		return
	run.play_again()
	if paused:
		push_error("cena nova nasceu pausada")
		quit(1)
		return
	print("T10_OK")
	quit()
