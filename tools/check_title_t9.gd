extends SceneTree

var _scene: Node
var _book: Dictionary = {}
var _wait: int = 0
var _phase: int = 0

func _initialize() -> void:
	# Seed fixa: sem ela, às vezes as três cartas não trazem golpe novo. A seed 1 traz.
	root.get_node("Rng").set("fixed_seed", 1)
	_book = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	root.get_node("RunConfig").dex = 1
	root.get_node("RunConfig").mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var player: Node = _scene.get_node("Charmander")
	var offer: Script = load("res://scripts/level_offer.gd")
	if _phase == 0:
		# Várias tiragens: a seed fixa não garante golpe novo em toda tiragem (e o filtro normalOnly
		# do plano golpes-eletrico-normal mudou o sorteio). Toda carta nova é conferida.
		var cards: Array = []
		for _draw in 12:
			cards.append_array(offer.build(player.bag, player.stat_stacks, player.stat_order))
		var saw_new := false
		for card in cards:
			if str(card.get("kind", "")) != "new":
				continue
			saw_new = true
			var id := str(card.get("id", ""))
			if id == "ember":
				push_error("bulbasaur ofereceu ascuas")
				quit(1)
				return true
			var typ := str((_book[id] as Dictionary).get("type", ""))
			if int((_book[id] as Dictionary).get("normalOnly", 0)) > 0:
				push_error("bulbasaur ofereceu golpe normalOnly %s" % id)
				quit(1)
				return true
			if typ != "grass" and typ != "poison" and typ != "normal":
				push_error("tipo fora do pool %s %s" % [id, typ])
				quit(1)
				return true
		if not saw_new:
			push_error("sem golpe novo")
			quit(1)
			return true
		_scene.free()
		root.get_node("RunConfig").dex = 4
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		_phase = 1
		_wait = 0
		return false
	for _i in 4:
		if not bool(player.bag.call("level_up", "ember")):
			push_error("degrau da ascuas falhou")
			quit(1)
			return true
	print("T9_OK")
	quit()
	return true
