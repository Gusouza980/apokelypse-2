extends SceneTree

## Raridade das cartas (plano 2026-12-08-raridade-das-cartas, R1 a R3): chances com e sem Sorte, golpes com raridade
## (base × T, recarga ÷ T, passo com 1+(f−1)·T), melhorias de atributo por empilhada e as cartas da oferta.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_rarity_r1.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	var bag: Node = player.get_node("MoveBag")
	var run: Node = get_first_node_in_group("run")
	var save: Node = root.get_node("SaveGame")
	var rarity := load("res://scripts/card_rarity.gd") as GDScript
	# R1: chances do web sem Sorte e com Sorte 5.
	var o0: PackedFloat64Array = rarity.call("odds", 0)
	var want0 := [0.70, 0.20, 0.07, 0.025, 0.005]
	for i in 5:
		_check(absf(o0[i] - want0[i]) < 1e-9, "sem Sorte a raridade %d = %.3f (esperado %.3f)" % [i, o0[i], want0[i]])
	var o5: PackedFloat64Array = rarity.call("odds", 5)
	var k := pow(1.15, 5.0)
	var w := [70.0, 20.0 * k, 7.0 * k * k, 2.5 * k * k * k, 0.5 * k * k * k * k]
	var total := 0.0
	for x in w:
		total += x
	for i in 5:
		_check(absf(o5[i] - w[i] / total) < 1e-9, "Sorte 5: raridade %d" % i)
	_check(absf(float(rarity.call("mult", 4)) - 1.4) < 1e-9 and absf(float(rarity.call("mult", 0)) - 1.0) < 1e-9, "multiplicadores 1,0 a 1,4")
	var counts := [0, 0, 0, 0, 0]
	var n := 20000
	for i in n:
		counts[int(rarity.call("roll", 0))] += 1
	_check(absf(float(counts[0]) / n - 0.70) < 0.02 and absf(float(counts[1]) / n - 0.20) < 0.02, "sorteio sem Sorte ~70/20%% (%s)" % [counts])
	var luck_counts := [0, 0, 0, 0, 0]
	for i in n:
		luck_counts[int(rarity.call("roll", 5))] += 1
	_check(luck_counts[4] > counts[4] * 4, "a Sorte 5 traz bem mais Lendários (%d x %d)" % [luck_counts[4], counts[4]])
	_check((root.get_node("Upgrades").call("ids", "trainer") as Array).has("luck"), "a Sorte está na Tenda")
	# R2: golpe Lendário (×1,4): base ×1,4, recarga ÷1,4, contagem igual; passo 1+(f-1)×1,4.
	var defs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	((save.call("data") as Dictionary)["pupg"] as Dictionary)["4"] = {"slotsDmg": 3}
	player.call("_apply_species")
	_check(bool(bag.call("try_add", "tackle", 4)), "o golpe com raridade entra")
	var tk: Dictionary = bag.call("get_move", "tackle")
	var base: Dictionary = defs["tackle"]
	_check(int(tk["tier"]) == 4, "o golpe guarda a raridade")
	_check(is_equal_approx(float(tk["dmg"]), float(base["dmg"]) * 1.4) and is_equal_approx(float(tk["radius"]), float(base["radius"]) * 1.4), "dano e área ×1,4")
	_check(is_equal_approx(float(tk["cd"]), float(base["cd"]) / 1.4), "recarga ÷1,4")
	_check(int(tk["combo"]) == int(base["combo"]) and is_equal_approx(float(tk["arc"]), float(base["arc"]) * 1.4), "contagens iguais, arco ×1,4")
	var f := 1.0 + (float(base["ups"][0]["dmg"]) - 1.0) * 1.4
	bag.call("level_up", "tackle")
	tk = bag.call("get_move", "tackle")
	_check(is_equal_approx(float(tk["dmg"]), float(base["dmg"]) * 1.4 * f), "o passo +40%% vira +%.0f%% (%s)" % [(f - 1.0) * 100.0, tk["dmg"]])
	_check(bool(bag.call("try_add", "gust", 0)) and is_equal_approx(float((bag.call("get_move", "gust") as Dictionary)["dmg"]), float(defs["gust"]["dmg"])), "raridade 0 não muda o golpe")
	_check(bool(bag.call("try_add_buff", "work-up", 4)), "potenciador com raridade entra")
	var wu: Dictionary = bag.call("get_move", "work-up")
	_check(is_equal_approx(float(wu["stats"]["patk"]), 0.08 * 1.4) and is_equal_approx(float(wu["cd"]), 0.85 / 1.4), "potenciador: stats ×1,4, recarga ÷1,4")
	_check(int(wu["stacks"]) == 5, "acúmulos não mudam")
	bag.call("level_up", "work-up")
	_check(int((bag.call("get_move", "work-up") as Dictionary)["stacks"]) == 6, "passo de contagem não muda")
	# R3: melhoria de atributo Lendária vale +14% em vez de +10%, guarda o tier e sobrevive ao rebuild.
	var atk0 := float(player.get("atk_mul"))
	_check(bool(run.call("_give_stat", player, "atk", 4)), "melhoria com raridade entra")
	_check(is_equal_approx(float(player.get("atk_mul")), atk0 * 1.14), "dano +14%% (%s → %s)" % [atk0, player.get("atk_mul")])
	var after := float(player.get("atk_mul"))
	player.call("rebuild_stats")
	_check(is_equal_approx(float(player.get("atk_mul")), after), "o rebuild reaplica o tier (%s x %s)" % [after, player.get("atk_mul")])
	var hp0 := float(player.get("max_hp"))
	run.call("_give_stat", player, "hp", 2)
	_check(is_equal_approx(float(player.get("max_hp")), hp0 + 24.0), "vida +20×1,2 = +24")
	player.call("rebuild_stats")
	_check(is_equal_approx(float(player.get("max_hp")), hp0 + 24.0), "o rebuild mantém a vida com raridade")
	run.call("_give_stat", player, "atk", 0)
	var atk1 := float(player.get("atk_mul"))
	player.call("rebuild_stats")
	_check(is_equal_approx(float(player.get("atk_mul")), atk1), "duas empilhadas com raridades diferentes")
	# Trocar a melhoria tira os tiers dela.
	run.call("replace_with", {"kind": "stat", "id": "spd", "tier": 3}, "atk")
	_check(not (player.get("stat_tiers") as Dictionary).has("atk") and (player.get("stat_tiers") as Dictionary)["spd"] == [3], "a troca limpa e guarda os tiers")
	# Cartas da oferta: tier por tipo de carta; melhoria de golpe herda; sem raridade onde o web não tem.
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var seen_tier := {}
	var up_ok := true
	var notier_ok := true
	var show_ok := true
	for i in 120:
		for c: Dictionary in offer.call("build", bag, player.get("stat_stacks"), player.get("stat_order"), 4, {}, 5):
			var kind := str(c["kind"])
			seen_tier[int(c["tier"])] = true
			if kind == "up" and str(c["id"]) == "tackle" and int(c["tier"]) != 4:
				up_ok = false
			if kind == "stat" and (offer.get("NO_TIER") as Array).has(str(c["id"])) and (int(c["tier"]) != 0 or bool(c["show_tier"])):
				notier_ok = false
			if (kind == "new" or kind == "up") and not bool(c["show_tier"]):
				show_ok = false
	_check(up_ok, "a carta de melhoria do golpe herda a raridade (4)")
	_check(notier_ok, "melhorias sem raridade ficam sem selo")
	_check(show_ok, "cartas de golpe mostram o selo")
	_check(seen_tier.size() >= 4, "com Sorte 5 saem várias raridades (%s)" % [seen_tier.keys()])
	paused = false
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("RARITY_R1_OK")
		quit(0)
	_done = true
