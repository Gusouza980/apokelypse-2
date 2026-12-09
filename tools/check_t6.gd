extends SceneTree

## Desvio de equilíbrio do plano 2026-12-06-balanceamento-fogo-fantasma: a recarga base da Brasa é 0,52 × 0,7 (web 0,52).
const EMBER_CD := 0.364

var _scene: Node
var _frames: int = 0
var _shots: int = 0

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
	for _i in 4:
		if not bool(bag.call("level_up", "ember")):
			push_error("degrau recusado")
			quit(1)
			return
	var move: Dictionary = bag.call("get_move", "ember")
	if int(move.get("count", 0)) != 3:
		push_error("contagem %s" % str(move.get("count")))
		quit(1)
		return
	if not is_equal_approx(float(move.get("cd", 0.0)), EMBER_CD * 0.75):
		push_error("recarga somada %s" % str(move.get("cd")))
		quit(1)
		return
	if bool(bag.call("level_up", "ember")):
		push_error("passou do nivel 5")
		quit(1)
		return
	var offer: Script = load("res://scripts/level_offer.gd")
	var cards: Array = offer.build(bag, player.stat_stacks, player.stat_order)
	for card in cards:
		if str(card.get("kind", "")) == "up" and str(card.get("id", "")) == "ember":
			push_error("carta de ascuas ainda existe")
			quit(1)
			return
	for child in _scene.get_children():
		if str(child.name).begins_with("EmberShot"):
			child.queue_free()
	player._spawn_ember()
	_shots = 0
	_walk(_scene)
	var shots := _shots
	if shots != 3:
		push_error("disparou %s" % shots)
		quit(1)
		return
	print("T6_OK")
	quit()

func _walk(n: Node) -> void:
	if n.get_script() == load("res://scripts/ember_shot.gd") and not n.is_queued_for_deletion():
		_shots += 1
	for child in n.get_children():
		_walk(child)
