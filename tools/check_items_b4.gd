extends SceneTree

## Objetos equipáveis: drops (baús e chefe), equipar pelo pickup e missão "item" do diário (plano 2026-12-08-itens, B4).

var _scene: Node
var _wait := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		root.get_node("SaveGame").call("data")["ach"] = {"own1": 1}
		var mm: Dictionary = root.get_node("Journal").call("ensure")
		mm["daily"] = [
			{"id": "item", "goal": 1, "param": null, "prog": 0, "claimed": false, "told": false},
			{"id": "kill", "goal": 300, "param": null, "prog": 0, "claimed": false, "told": false},
			{"id": "boss", "goal": 1, "param": null, "prog": 0, "claimed": false, "told": false},
		]
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_wait += 1
	if _wait < 5:
		return false
	_run()
	print("ERROR: %s" % _fail if _fail != "" else "ITEMS_B4_OK")
	quit(1 if _fail != "" else 0)
	return true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _held_pickups() -> Array[Node]:
	var out: Array[Node] = []
	for n in get_nodes_in_group("pickup"):
		if str(n.get("kind")) == "held":
			out.append(n)
	return out


func _run() -> void:
	var p: Node2D = get_first_node_in_group("player")
	var bag: Node = p.get_node("HeldBag")
	var host: Node = get_first_node_in_group("world")
	var W := load("res://scripts/wild_enemy.gd")
	var H := load("res://scripts/held_items.gd")
	root.get_node("Upgrades").set("run_held_slots", 1)
	# Baú grande: 50% (medido com a seed) solta um objeto; pequeno, 8%.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var big := 0
	var small := 0
	for k in 4000:
		if rng.randf() < float(H.get("drop_big")):
			big += 1
		if rng.randf() < float(H.get("drop_small")):
			small += 1
	_check(absf(float(big) / 4000.0 - 0.5) < 0.03 and absf(float(small) / 4000.0 - 0.08) < 0.02, "taxas %d %d" % [big, small])
	# Chefe: sempre solta um, e lendário só nele.
	_check(bool(W.call("drop_held", host, true, p.global_position + Vector2(300, 0))), "drop de chefe")
	var picks := _held_pickups()
	_check(picks.size() == 1, "um pickup (%d)" % picks.size())
	# Pegar equipa (1 espaço livre), avança a missão e não sorteia o mesmo de novo.
	var item: int = int(picks[0].get("value"))
	picks[0].call("_collect_held", p)
	_check((bag.get("owned") as Array) == [item], "equipou")
	var mm: Dictionary = root.get_node("Journal").call("ensure")
	_check(int(mm["daily"][0]["prog"]) == 1, "missão item prog %s" % mm["daily"][0]["prog"])
	for k in 60:
		W.call("drop_held", host, true, p.global_position)
	for n in _held_pickups():
		if int(n.get("value")) == item and n != picks[0]:
			_fail = "sorteou um objeto que já leva"
	# Bolsa cheia: o próximo abre a troca em vez de equipar.
	var got: Array = []
	bag.connect("swap_requested", func(i: int) -> void: got.append(i))
	var other := item + 1 if item + 1 < (H.get("ids") as Array).size() else item - 1
	bag.call("offer", other)
	_check(got == [other] and (bag.get("owned") as Array) == [item], "troca pendente")
	bag.call("swap_pick", 0)
	_check((bag.get("owned") as Array) == [other], "troca feita")
