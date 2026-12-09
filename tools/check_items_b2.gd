extends SceneTree

## Objetos equipáveis: atributos via rebuild_stats, moedas e sorte (plano 2026-12-08-itens, B2).

var _scene: Node
var _frames := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	return _run()


func _run() -> bool:
	var p: Node = get_first_node_in_group("player")
	var bag: Node = p.get_node_or_null("HeldBag")
	if bag == null:
		return _fail("sem HeldBag")
	var H := load("res://scripts/held_items.gd")
	var atk0: float = p.get("atk_mul")
	var crit0: float = p.get("crit_chance")
	var cnt0: int = p.get("count_add")
	var red0: float = p.get("dmg_reduce")
	var xp0: float = p.get("xp_mul")
	bag.call("offer", H.call("index_of", "choiceband"))
	if absf(float(p.get("atk_mul")) - atk0 * 1.3) > 0.001:
		return _fail("atk %s" % p.get("atk_mul"))
	# Slot único: o segundo vira troca pendente e não muda nada.
	(bag.get("owned") as Array).clear()
	root.get_node("Upgrades").set("run_held_slots", 2)
	bag.call("offer", H.call("index_of", "choiceband"))
	bag.call("offer", H.call("index_of", "powerband"))
	if int(p.get("count_add")) != cnt0 + 1 or absf(float(p.get("atk_mul")) - atk0 * 1.3 * 0.9) > 0.001:
		return _fail("powerband")
	bag.call("offer", H.call("index_of", "scopelens"))
	if int(bag.call("pending")) != H.call("index_of", "scopelens"):
		return _fail("troca pendente")
	bag.call("swap_pick", 0) # troca a Faixa Escolha pela Lente
	if absf(float(p.get("crit_chance")) - crit0 - 0.12) > 0.001 or absf(float(p.get("atk_mul")) - atk0 * 0.9) > 0.001:
		return _fail("depois da troca")
	bag.call("swap_pick", -1)
	# Tipo, redução, xp, sorte e moedas.
	root.get_node("Upgrades").set("run_held_slots", 4)
	(bag.get("owned") as Array).clear()
	for id: String in ["assaultvest", "luckyegg", "pureincense", "amuletcoin"]:
		bag.call("offer", H.call("index_of", id))
	if absf(float(p.get("dmg_reduce")) - red0 - 0.2) > 0.001 or absf(float(p.get("xp_mul")) - xp0 * 1.25) > 0.001:
		return _fail("reduce/xp")
	if int(root.get_node("Upgrades").get("run_held_luck")) != 2 or absf(float(root.get_node("Upgrades").get("run_held_coin")) - 1.5) > 0.001:
		return _fail("luck/coin")
	(bag.get("owned") as Array).clear()
	bag.call("offer", H.call("index_of", "tb_fire"))
	if absf(float((bag.get("type_mul") as Dictionary).get("fire", 0.0)) - 1.18) > 0.001:
		return _fail("tb_fire")
	var hp: float = p.get("max_hp")
	(bag.get("owned") as Array).clear()
	bag.call("offer", H.call("index_of", "leftovers"))
	if absf(float(p.call("regen_total")) - float(p.get("regen")) - 0.012 * hp) > 0.001:
		return _fail("sobras")
	print("ITEMS_B2_OK")
	quit(0)
	return true


func _fail(msg: String) -> bool:
	print("ERROR: %s" % msg)
	quit(1)
	return true
