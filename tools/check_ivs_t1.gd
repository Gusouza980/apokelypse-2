extends SceneTree

## IVs (plano ivs-e-bolas-do-gacha, T1): números do balance.json, nota e multiplicador, migração de
## saves antigos, sorteio uniforme do Pokémon novo, sorteio do gacha por bola (pior/igual/melhor da
## tabela do web, bordas 0 e 186, 40 % do Master), determinismo por seed, e o IV no save e no
## RunConfig (neutro para quem não tem). Dados novos do pokedex.json (df, sd, bst, leg).
## (Com -s o SaveGame fica desligado: nada é gravado.)

var _wait := 0


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var ivs := load("res://scripts/ivs.gd") as GDScript
	var bal: Node = root.get_node("Balance")
	var rng := RandomNumberGenerator.new()
	# --- números do balance.json
	if int(bal.get("iv_max")) != 31 or int(bal.get("iv_neutral")) != 14 or not is_equal_approx(float(bal.get("iv_min_mul")), 0.70) \
			or not is_equal_approx(float(bal.get("iv_max_mul")), 1.35) or not is_equal_approx(float(bal.get("iv_master_perfect")), 0.4):
		return _fail("balance ivs")
	if Array(bal.get("iv_outcome")) != [60, 20, 20, 45, 15, 40, 30, 10, 60, 10, 5, 85] or Array(bal.get("iv_ball_weights")) != [50, 30, 18, 2]:
		return _fail("tabela de bolas: %s %s" % [str(bal.get("iv_outcome")), str(bal.get("iv_ball_weights"))])
	# --- nota e multiplicador
	var neutral: PackedInt32Array = ivs.call("neutral")
	if Array(neutral) != [14, 14, 14, 14, 14, 14] or int(ivs.call("total", neutral)) != 84 or int(ivs.call("pct", neutral)) != 45:
		return _fail("neutro %s" % str(neutral))
	if not is_equal_approx(float(ivs.call("mul", 0)), 0.70) or not is_equal_approx(float(ivs.call("mul", 31)), 1.35) \
			or absf(float(ivs.call("mul", 14)) - 0.9935) > 0.001:
		return _fail("multiplicador")
	# --- migração de saves antigos (só hp/atk/spd) e sem IV
	var old: PackedInt32Array = ivs.call("from_dict", {"hp": 5, "atk": 10, "spd": 7})
	if Array(old) != [5, 10, 10, 14, 14, 7]:
		return _fail("save antigo: %s" % str(old))
	if not (ivs.call("from_dict", null) as PackedInt32Array).is_empty() or not (ivs.call("from_dict", "x") as PackedInt32Array).is_empty():
		return _fail("sem IV devia dar vazio")
	if Array(ivs.call("from_dict", {"hp": 99, "atk": -4, "spa": 3, "def": 40, "sdf": 0, "spd": 31})) != [31, 0, 3, 31, 0, 31]:
		return _fail("limites 0 a 31")
	var round_trip: PackedInt32Array = ivs.call("from_dict", ivs.call("to_dict", PackedInt32Array([1, 2, 3, 4, 5, 6])))
	if Array(round_trip) != [1, 2, 3, 4, 5, 6]:
		return _fail("to_dict e from_dict")
	# --- Pokémon novo: uniforme de 0 a 31 em cada atributo
	rng.seed = 11
	var sums := [0, 0, 0, 0, 0, 0]
	var draws := 12000
	for _i in draws:
		var iv: PackedInt32Array = ivs.call("roll", rng)
		for k in 6:
			if iv[k] < 0 or iv[k] > 31:
				return _fail("IV fora de 0 a 31")
			sums[k] += iv[k]
	for k in 6:
		var mean := float(sums[k]) / float(draws)
		if absf(mean - 15.5) > 0.35:
			return _fail("média do atributo %d: %.2f (esperado 15,5)" % [k, mean])
	# --- repetido: pior, igual, melhor por bola contra uma cópia de soma 90
	var ref := PackedInt32Array([15, 15, 15, 15, 15, 15])
	var table := [[60, 20, 20], [45, 15, 40], [30, 10, 60], [10, 5, 85]]
	var n := 20000
	for ball in 4:
		rng.seed = 100 + ball
		var seen := [0, 0, 0]
		for _i in n:
			var got: PackedInt32Array = ivs.call("roll_gacha", ball, ref, rng)
			var diff := int(ivs.call("total", got)) - 90
			seen[0 if diff < 0 else (1 if diff == 0 else 2)] += 1
		for k in 3:
			var frac := float(seen[k]) / float(n) * 100.0
			if absf(frac - float(table[ball][k])) > 2.0:
				return _fail("bola %d, resultado %d: %.1f%% (esperado %d%%)" % [ball, k, frac, table[ball][k]])
	# --- bordas: soma 0 nunca piora, soma 186 nunca melhora
	rng.seed = 5
	var zero := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var full := PackedInt32Array([31, 31, 31, 31, 31, 31])
	for _i in 2000:
		var up: PackedInt32Array = ivs.call("roll_gacha", 0, zero, rng)
		var down: PackedInt32Array = ivs.call("roll_gacha", 3, full, rng)
		if int(ivs.call("total", up)) < 0 or int(ivs.call("total", up)) > 186 or int(ivs.call("total", down)) > 186 or int(ivs.call("total", down)) < 0:
			return _fail("soma fora de 0 a 186")
		if int(ivs.call("total", up)) < int(ivs.call("total", zero)) or int(ivs.call("total", down)) > int(ivs.call("total", full)):
			return _fail("nas bordas: melhor que 186 ou pior que 0")
	# --- Master com resultado melhor: ~40 % trazem os seis acima da cópia atual (cópia 10 em tudo)
	rng.seed = 321
	var low := PackedInt32Array([10, 10, 10, 10, 10, 10])
	var all_up := 0
	var better := 0
	for _i in n:
		var got: PackedInt32Array = ivs.call("roll_gacha", 3, low, rng)
		if int(ivs.call("total", got)) > 60:
			better += 1
		var every := true
		for k in 6:
			if got[k] <= low[k]:
				every = false
		if every:
			all_up += 1
	var all_frac := float(all_up) / float(n)
	if all_frac < 0.34 or all_frac > 0.43:
		return _fail("Master com todos acima: %.3f (esperado ~0,39)" % all_frac)
	# --- mesma seed, mesma sequência
	rng.seed = 9
	var first: Array = []
	for _i in 20:
		first.append(Array(ivs.call("roll_gacha", 2, ref, rng)))
	rng.seed = 9
	for i in 20:
		if Array(ivs.call("roll_gacha", 2, ref, rng)) != first[i]:
			return _fail("a seed não repetiu o sorteio")
	# --- save e RunConfig
	var cfg: Node = root.get_node("RunConfig")
	var save: Node = root.get_node("SaveGame")
	var entries: Dictionary = (save.call("data") as Dictionary)["owned"]
	entries["7"] = {"at": 1, "from": "gacha", "iv": {"hp": 5, "atk": 10, "spd": 7}}
	entries["1"] = {"at": 2, "from": "gacha"}
	save.call("apply_to_config")
	if Array(cfg.call("iv_of", 4)) != [14, 14, 14, 14, 14, 14] or Array(cfg.call("iv_of", 1)) != [14, 14, 14, 14, 14, 14]:
		return _fail("sem IV no save devia ser neutro")
	if Array(cfg.call("iv_of", 7)) != [5, 10, 10, 14, 14, 7]:
		return _fail("IV antigo do save: %s" % str(cfg.call("iv_of", 7)))
	if Array(cfg.call("iv_of", 999)) != [14, 14, 14, 14, 14, 14]:
		return _fail("quem não tem entrada vale neutro")
	cfg.call("set_iv", 7, PackedInt32Array([31, 30, 29, 28, 27, 26]))
	cfg.call("grant", 150, PackedInt32Array([1, 2, 3, 4, 5, 6]))
	save.call("pull_from_config", "gacha")
	var out: Dictionary = (save.call("data") as Dictionary)["owned"]
	if (out["7"] as Dictionary)["iv"] != {"hp": 31, "atk": 30, "spa": 29, "def": 28, "sdf": 27, "spd": 26} \
			or (out["150"] as Dictionary)["iv"] != {"hp": 1, "atk": 2, "spa": 3, "def": 4, "sdf": 5, "spd": 6} \
			or (out["4"] as Dictionary)["iv"] != {"hp": 14, "atk": 14, "spa": 14, "def": 14, "sdf": 14, "spd": 14}:
		return _fail("IV no save: %s" % str(out))
	# --- dados novos do pokedex.json
	var dex: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	var legs := 0
	for mon: Dictionary in dex:
		if not mon.has("df") or not mon.has("sd") or not mon.has("bst"):
			return _fail("falta df, sd ou bst em %s" % mon.get("name"))
		legs += 1 if bool(mon.get("leg", false)) else 0
	var char: Dictionary = dex[3]
	if int(char["df"]) != 43 or int(char["sd"]) != 50 or int(char["bst"]) != 309 or legs != 87:
		return _fail("Charmander %s, lendários %d" % [str(char), legs])
	print("IVS_T1_OK")
	quit()
	return true
