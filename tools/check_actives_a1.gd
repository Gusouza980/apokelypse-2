extends SceneTree

## Itens ativos, dados e perks (plano 2026-12-08-itens, A1). Só memória.

func _process(_delta: float) -> bool:
	var up: Node = root.get_node("Upgrades")
	var A := load("res://scripts/active_items.gd")
	A.call("ensure")
	var ids: Array = A.get("ids")
	if ids != ["rarecandy", "lure", "shield", "xspeed", "flash", "potion", "vacuum", "masterball", "rock_sun", "rock_rain", "rock_sand", "rock_snow"]:
		return _fail("ids %s" % [ids])
	if int(A.get("base_slots")) != 3 or int(A.get("max_slots")) != 6:
		return _fail("bolsa")
	if int(A.call("index_of", "potion")) != 5 or int(A.call("index_of", "rock_sun")) != 8 or int(A.call("index_of", "masterball")) != 7:
		return _fail("index_of")
	var rar: PackedInt32Array = A.get("rarities")
	if rar[0] != 2 or rar[1] != 0 or rar[2] != 1:
		return _fail("raridades %s" % [rar])
	# Pesos: legend 35/40/25, boss 40/40/20; 8 comuns (4 pedras do clima), 2 raros, 1 épico.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var seen := PackedInt32Array([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]) # 12 itens com a Master Ball (peso 0)
	var n := 20000
	for k in n:
		seen[int(A.call("pick", "legend", rng))] += 1
	var epic := float(seen[0]) / n
	var want_epic := 25.0 / (35.0 * 8 + 40.0 * 2 + 25.0)
	if absf(epic - want_epic) > 0.012:
		return _fail("peso épico %.3f != %.3f" % [epic, want_epic])
	# Quantidade: chance 0,70 e extra 0,25; com Faro 1,75 o teto é 0,95.
	var c0 := 0
	var c2 := 0
	for k in n:
		var q: int = A.call("roll_count", "legend", 1.0, rng)
		if q == 0: c0 += 1
		if q == 2: c2 += 1
	if absf(float(n - c0) / n - 0.70) > 0.015 or absf(float(c2) / (n - c0) - 0.25) > 0.02:
		return _fail("quantidade %d %d" % [c0, c2])
	var hi := 0
	for k in n:
		if int(A.call("roll_count", "legend", 1.6, rng)) > 0: hi += 1
	if absf(float(hi) / n - 0.95) > 0.01:
		return _fail("teto 0,95: %.3f" % (float(hi) / n))
	# Perks: Bolsa grande e Faro de tesouro (níveis do save).
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	data["tupg"] = {"slots": 2, "itemluck": 4}
	var p: RefCounted = up.call("perks_for", 4)
	if int(p.get("bag_slots")) != 5 or absf(float(p.get("item_luck")) - 1.6) > 1e-6:
		return _fail("perks %s %s" % [p.get("bag_slots"), p.get("item_luck")])
	data["tupg"] = {"slots": 3}
	if int(up.call("perks_for", 4).get("bag_slots")) != 6:
		return _fail("teto da bolsa")
	var port: Array = up.call("ids", "trainer")
	if not port.has("slots") or not port.has("itemluck"):
		return _fail("port do treinador")
	print("ACTIVES_A1_OK")
	quit(0)
	return true


func _fail(msg: String) -> bool:
	print("ERROR: %s" % msg)
	quit(1)
	return true
