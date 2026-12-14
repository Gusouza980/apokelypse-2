extends SceneTree

var _scene: Node
var _wait: int = 0
var _ported := false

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
	var player: Node2D = _scene.get_node("Charmander")
	if _wait == 3:
		if root.get_tree().get_nodes_in_group("finale").size() != 0:
			push_error("mewtwo antes da hora")
			quit(1)
			return true
		run.call("debug_to_boss")
		if str(run.state) != "mewtwo":
			push_error("nao entrou na cine %s" % str(run.state))
			quit(1)
			return true
		if root.get_tree().get_nodes_in_group("finale").size() != 0:
			push_error("nasceu antes da cine")
			quit(1)
			return true
		return false
	var intro: Node = run.get_node("MewtwoCine/MewtwoIntro")
	var clock := float(intro.call("clock"))
	if not _ported:
		if clock < 4.0 and _wait < 2500:
			return false
		if absf(player.global_position.y - 210.0) > 6.0 or absf(player.global_position.x) > 6.0:
			push_error("teleporte %s" % str(player.global_position))
			quit(1)
			return true
		if root.get_tree().get_nodes_in_group("finale").size() != 0:
			push_error("chefe durante a cine")
			quit(1)
			return true
		if _scene.get_node_or_null("LabArena") == null:
			push_error("sem laboratorio")
			quit(1)
			return true
		_ported = true
		# Pelo controle (A), o caminho do jogador.
		var pad := InputEventJoypadButton.new()
		pad.button_index = JOY_BUTTON_A
		pad.pressed = true
		root.push_input(pad)
		if float(intro.get("_skip_to")) < 0.0:
			push_error("o controle nao pulou a entrada")
			quit(1)
			return true
		return false
	if str(run.state) == "mewtwo" and _wait < 4000:
		return false
	var bosses := root.get_tree().get_nodes_in_group("finale")
	if bosses.size() != 1:
		push_error("quantidade %s" % bosses.size())
		quit(1)
		return true
	var boss := bosses[0] as Node2D
	if int(boss.get("hp")) != 23625:
		push_error("hp %s" % str(boss.get("hp")))
		quit(1)
		return true
	if boss.global_position.length() > 8.0:
		push_error("arena %s" % str(boss.global_position))
		quit(1)
		return true
	if str(run.state) != "playing":
		push_error("estado %s" % str(run.state))
		quit(1)
		return true
	print("MEWTWO_OK")
	quit()
	return true
