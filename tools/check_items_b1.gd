extends SceneTree

## Objetos equipáveis, dados e perks (plano 2026-12-08-itens, B1). Só memória.

func _process(_delta: float) -> bool:
	var H := load("res://scripts/held_items.gd")
	H.call("ensure")
	var ids: Array = H.get("ids")
	if ids.size() != 53:
		return _fail("53 objetos, achei %d" % ids.size())
	for gone: String in [ "typegem", "expertbelt"]:
		if ids.has(gone):
			return _fail("%s não existe no port" % gone)
	var seen := {}
	for id: String in ids:
		if seen.has(id):
			return _fail("id repetido %s" % id)
		seen[id] = true
	var rar: PackedInt32Array = H.get("rarities")
	var counts := [0, 0, 0, 0]
	for r in rar:
		counts[r] += 1
	# 18 de tipo + comuns; raros 15; épicos 4; lendários 4 (sturdyfeather, crystalbell, chainlightning, goldorb).
	if counts[3] != 4 or counts[2] != 4:
		return _fail("raridades %s" % [counts])
	if not (H.get("types") as Array).has("fairy") or (H.get("types") as Array).count("") != 35:
		return _fail("18 objetos de tipo")
	# Sorteio: lendários só de chefe; nunca repete o que já leva; tipo útil pesa mais.
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var none: Array[int] = []
	for k in 2000:
		var i: int = H.call("roll", none, false, {}, rng)
		if rar[i] == 3:
			return _fail("lendário fora de chefe")
	var boss_leg := 0
	for k in 3000:
		if rar[int(H.call("roll", none, true, {}, rng))] == 3:
			boss_leg += 1
	if boss_leg < 150:
		return _fail("lendário de chefe raro demais (%d)" % boss_leg)
	var owned: Array[int] = []
	for i in ids.size() - 1:
		owned.append(i)
	for k in 50:
		if int(H.call("roll", owned, true, {}, rng)) != ids.size() - 1:
			return _fail("só sobra um")
	var fire_i: int = H.call("index_of", "tb_fire")
	var hits := [0, 0]
	for k in 20000:
		var useful := {"fire": true}
		if int(H.call("roll", none, false, useful, rng)) == fire_i:
			hits[0] += 1
		if int(H.call("roll", none, false, {}, rng)) == fire_i:
			hits[1] += 1
	if float(hits[0]) / maxf(1.0, float(hits[1])) < 3.2:
		return _fail("tipo útil deveria pesar 4× (%s)" % [hits])
	# Perk dos espaços: 1 + nível.
	var data: Dictionary = root.get_node("SaveGame").call("data")
	data["tupg"] = {"heldslots": 2}
	if int(root.get_node("Upgrades").call("perks_for", 4).get("held_slots")) != 3:
		return _fail("held_slots")
	if not (root.get_node("Upgrades").call("ids", "trainer") as Array).has("heldslots"):
		return _fail("port heldslots")
	print("ITEMS_B1_OK")
	quit(0)
	return true


func _fail(msg: String) -> bool:
	print("ERROR: %s" % msg)
	quit(1)
	return true
