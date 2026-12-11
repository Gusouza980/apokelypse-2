extends SceneTree

var _scene: Node
var _wait: int = 0
var _step: int = 0
var _spot := Vector2.ZERO

func _initialize() -> void:
	root.get_node("RunConfig").mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var run: Node = _scene.get_node("RunDirector")
	var player: Node2D = _scene.get_node("Charmander")
	if _step == 0:
		if _scene.get_node_or_null("RiftPortal") != null:
			push_error("portal no inicio")
			quit(1)
			return true
		run.call("debug_open_rift")
		var portal := _scene.get_node_or_null("RiftPortal") as Node2D
		if portal == null:
			push_error("nao abriu")
			quit(1)
			return true
		if root.get_tree().get_nodes_in_group("legend").size() != 0:
			push_error("lendario antes de entrar")
			quit(1)
			return true
		_spot = portal.global_position
		_step = 1
		return false
	if _step == 1:
		var portal := _scene.get_node_or_null("RiftPortal") as Node2D
		if portal:
			player.global_position = portal.global_position
		if root.get_tree().get_nodes_in_group("legend").is_empty() and _wait < 2500:
			return false
		var bosses := root.get_tree().get_nodes_in_group("legend")
		if bosses.is_empty():
			push_error("sem lendario")
			quit(1)
			return true
		var arena := player.global_position - Vector2(1280, 640)
		# dentro do limite de movimento da arena (rift_system._keep): as entradas deixam o parceiro onde a
		# cena o parou (a do Articuno, no lago, a 120 px do centro)
		if arena.length() > (11.0 - 1.4) * 32.0:
			push_error("arena %s" % str(player.global_position))
			quit(1)
			return true
		var body: Node = bosses[0]
		var before := float(body.get("hp"))
		body.hurt(999999.0, "teste")
		var after := float(body.get("hp"))
		if before - after > before * 0.02:
			push_error("cap %s -> %s" % [str(before), str(after)])
			quit(1)
			return true
		body.set("legend_phase", 3)
		body.set("legend_lock", 0.0)
		body.set("hp", 8.0)
		body.hurt(999999.0, "teste")
		_step = 2
		_wait = 0
		return false
	# Vitória: a Pokébola do lendário (plano 2026-12-09-captura-de-lendarios) abre antes da volta.
	var cap: Node = run.get_node("Rift").call("capture")
	if cap != null and _wait < 2500:
		var cine: Node = cap.call("cine")
		if cine != null:
			cine.set("_speed", 40.0)
			if bool(cine.call("can_confirm")):
				var ev := InputEventKey.new()
				ev.keycode = KEY_ENTER
				ev.pressed = true
				root.push_input(ev)
		return false
	# O cristal do lendário pode subir o nível enquanto o jogador volta (a cena da captura dá tempo a ele): escolhe Vigor.
	if str(run.state) == "levelup" and _wait < 2500:
		run.call("apply_card", {"kind": "stat", "id": "hp", "replace": false})
		run.call("finish_card")
		var lui := _scene.get_node_or_null("LevelUI")
		if lui and lui.has_method("close_cards"):
			lui.call("close_cards", true)
		return false
	if str(run.state) != "playing":
		push_error("estado %s" % str(run.state))
		quit(1)
		return true
	if player.global_position.distance_to(_spot) > 40.0 and _wait < 2500:
		return false
	if player.global_position.distance_to(_spot) > 40.0:
		push_error("volta %s" % str(player.global_position))
		quit(1)
		return true
	if root.get_tree().get_nodes_in_group("legend").size() != 0:
		push_error("lendario ficou")
		quit(1)
		return true
	print("RIFT_OK")
	quit()
	return true
