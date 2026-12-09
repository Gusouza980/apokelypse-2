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

func _has_evo(cards: Array) -> bool:
	for card in cards:
		if str(card.get("kind", "")) == "evo" and str(card.get("id", "")) == "ember":
			return true
	return false

func _check() -> void:
	var player: Node = _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	var offer: Script = load("res://scripts/level_offer.gd")
	for _i in 4:
		bag.call("level_up", "ember")
	var before: Array = offer.build(bag, player.stat_stacks, player.stat_order)
	if _has_evo(before):
		push_error("evoluiu sem potencia")
		quit(1)
		return
	player.stat_stacks["atk"] = 1
	var after: Array = offer.build(bag, player.stat_stacks, player.stat_order)
	if after.is_empty() or str(after[0].get("kind", "")) != "evo":
		push_error("carta dourada nao liderou")
		quit(1)
		return
	var move: Dictionary = bag.call("get_move", "ember")
	var dmg_before := float(move.get("dmg", 0.0))
	if not bool(bag.call("evolve", "ember")):
		push_error("evolucao recusada")
		quit(1)
		return
	move = bag.call("get_move", "ember")
	if not is_equal_approx(float(move.get("dmg", 0.0)), dmg_before * 1.4):
		push_error("dano %s" % str(move.get("dmg")))
		quit(1)
		return
	if bool(bag.call("evolve", "ember")):
		push_error("evoluiu duas vezes")
		quit(1)
		return
	var again: Array = offer.build(bag, player.stat_stacks, player.stat_order)
	if _has_evo(again):
		push_error("carta dourada repetiu")
		quit(1)
		return
	print("T7_OK")
	quit()
