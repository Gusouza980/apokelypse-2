extends SceneTree

## Elenco da run (plano horda-variada, T1): sorteio com seed, tramos por bst, sacola por tempo, escala de vida/dano/
## velocidade e a horda recebendo o elenco. Os números esperados são os de data/enemies.json (origem: js/data/enemies.js).

var _fail := ""
var _cast: RunCast
var _rng_pick: RandomNumberGenerator
var _step := 0


func _initialize() -> void:
	var a := RunCast.roll(_rng(11))
	_cast = a
	var b := RunCast.roll(_rng(11))
	var c := RunCast.roll(_rng(12))
	# Até 10 por tramo; Kanto tem menos de 10 não lendários nos tramos de cima.
	var per_tier := PackedInt32Array([0, 0, 0, 0, 0, 0])
	for sid in a.species_tier.size():
		if a.species_bag[sid] != RunCast.BAG_NEVER: # a cria do invocador é espécie à parte, fora da sacola
			per_tier[a.species_tier[sid]] += 1
	var sizes_ok := a.tier_count == 6
	for n in per_tier:
		sizes_ok = sizes_ok and n >= 4 and n <= 10
	# Um apoio sorteado como curandeiro ocupa a vaga e a espécie não nasce (NO_HEAL do web): 9 ou 10 por tramo.
	_check(sizes_ok, "espécies por tramo: %s" % str(per_tier))
	_check(_dexes(a) == _dexes(b), "mesma seed, elencos diferentes")
	_check(_dexes(a) != _dexes(c), "seeds diferentes, mesmo elenco")
	var cfg: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))
	var dex_by: Dictionary = {}
	for p: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json")):
		dex_by[int(p["dex"])] = p
	var tiers: Array = cfg["tiers"]
	var seen := {}
	for sid in a.defs.size():
		var def := a.defs[sid]
		if a.species_bag[sid] == RunCast.BAG_NEVER:
			continue
		var tier: Dictionary = tiers[a.species_tier[sid]]
		var p: Dictionary = dex_by[int(def["dex"])]
		_check(int(p["gen"]) == 1 and int(p["rarity"]) < 5, "%s fora da região ou lendário" % def["name"])
		# Kanto tem de sobra em todos os tramos: nada de alargar o intervalo de bst.
		_check(float(p["bst"]) >= float(tier["bst_lo"]) and float(p["bst"]) <= float(tier["bst_hi"]), "%s com bst %s fora do tramo" % [def["name"], p["bst"]])
		# Os intervalos de bst dos tramos se sobrepõem: a mesma espécie pode estar em dois, mas não duas vezes no mesmo.
		var key := "%d/%d" % [a.species_tier[sid], def["dex"]]
		_check(not seen.has(key), "%s repetido no tramo" % def["name"])
		seen[key] = true
		if a.species_tier[sid] == 0:
			# A base do tramo 0 é simples; os papéis (apoio e corredor) são estampados depois do filtro.
			var allowed: Array = (cfg["plain_behaviors"] as Array) + ["runner", "shielder", "summoner"]
			_check(allowed.has(def["behavior"]), "tramo 0 com %s (%s)" % [def["name"], def["behavior"]])
		_check(float(def["hp"]) > 0.0 and float(def["spd"]) > 0.0 and int(def["xp"]) >= 17, "stats de %s" % def["name"])
		# Os que atacam de longe (T3): recarga e alcance por tramo, dano do disparo = fração do dano do tramo.
		var shooters: Dictionary = (cfg["behaviors"] as Dictionary)["shooters"]
		var ti: int = a.species_tier[sid]
		if shooters.has(def["behavior"]):
			var sc: Dictionary = shooters[def["behavior"]]
			_near(float(def["shot_cd"]), float(sc["cd"]) - float(ti) * float(sc["cd_step"]), "recarga de %s" % def["name"])
			_near(float(def["range"]), float(sc["range"]) + float(ti) * float(shooters["range_step"]), "alcance de %s" % def["name"])
			_near(float(def["shot_dmg"]), float(roundi(float(tier["dmg"]) * float(sc["dmg_k"]))), "dano do disparo de %s" % def["name"])
		else:
			_check(float(def["shot_cd"]) == 0.0 and float(def["range"]) == 0.0, "%s sem ataque de longe com alcance" % def["name"])
	# Sacola: antes de 70 s só o tramo 0; o peso cai de 10 para 3 passados 260 s da abertura.
	var rng := _rng(5)
	_rng_pick = rng
	for i in 400:
		_check(a.species_tier[a.pick(30.0, rng)] == 0, "tramo errado aos 30 s")
	var older := 0
	var newer := 0
	for i in 20000:
		var tier_now := a.species_tier[a.pick(300.0, rng)]
		if tier_now == 0:
			older += 1
		elif tier_now == 3:
			newer += 1
	# Aos 300 s: tramo 0 (aberto há 300 s, peso 3 × 10 espécies) e tramo 3 (aberto há 40 s, peso 10 × 10) = 30 contra 100.
	_check(float(older) / float(newer) > 0.26 and float(older) / float(newer) < 0.34, "pesos da sacola: %d contra %d" % [older, newer])
	# Escala: fórmulas do web (enemies.js scale e spawner.js hpK, dmgK, picos) × a dificuldade (roll padrão = Normal,
	# data/difficulty.json wild.hp/dmg; plano dificuldades).
	var nh := Difficulty.of("normal").wild_hp
	var nd := Difficulty.of("normal").wild_dmg
	_near(a.hp_mul(0.0), (1.0 * 2.4 * 1.0) * nh, "hp_mul(0)")
	_near(a.hp_mul(300.0), ((1.0 + 300.0 / 95.0) * (2.4 + minf(2.6, 300.0 / 140.0))) * nh, "hp_mul(300)")
	_near(a.hp_mul(540.0), ((1.0 + 540.0 / 95.0) * (2.4 + 2.6) * 2.167) * nh, "hp_mul(540)")
	_near(a.hp_mul(630.0), ((1.0 + 630.0 / 95.0) * 5.0 * (2.167 + (3.333 - 2.167) * 0.5)) * nh, "hp_mul(630) interpola o pico")
	_near(a.hp_mul(2000.0), ((1.0 + 2000.0 / 95.0) * 5.0 * 8.0) * nh, "hp_mul(2000)")
	_near(a.dmg_mul(0.0), (1.7) * nd, "dmg_mul(0)")
	_near(a.dmg_mul(420.0), (2.0 * 2.4) * nd, "dmg_mul(420)")
	_near(a.spd_mul(0.0), 1.0, "spd_mul(0)")
	# Rampa do Fácil (desvio do web, data/difficulty.json wild.ramp): sobe linearmente até 1; o Fácil não muda vida e dano
	# (wild.hp/dmg 1), o Normal e o Difícil multiplicam (plano dificuldades).
	var easy := RunCast.roll(_rng(11), -1, "easy")
	var ed := Difficulty.of("easy")
	var rs := ed.ramp_secs
	_near(easy.hp_mul(0.0), a.hp_mul(0.0) / nh * ed.ramp_hp, "hp_mul do Fácil no começo")
	_near(easy.dmg_mul(0.0), a.dmg_mul(0.0) / nd * ed.ramp_dmg, "dmg_mul do Fácil no começo")
	_near(easy.dmg_mul(rs * 0.5), a.dmg_mul(rs * 0.5) / nd * lerpf(ed.ramp_dmg, 1.0, 0.5), "dmg_mul do Fácil no meio da rampa")
	_near(easy.hp_mul(rs), a.hp_mul(rs) / nh, "hp_mul do Fácil no fim da rampa")
	_near(easy.dmg_mul(rs + 300.0), a.dmg_mul(rs + 300.0) / nd, "dmg_mul do Fácil depois da rampa")
	var hd := Difficulty.of("hard")
	_near(RunCast.roll(_rng(11), -1, "hard").dmg_mul(0.0), a.dmg_mul(0.0) / nd * hd.wild_dmg, "Difícil: × wild.dmg")
	_near(RunCast.roll(_rng(11), -1, "hard").hp_mul(300.0), a.hp_mul(300.0) / nh * hd.wild_hp, "Difícil: × wild.hp")
	_near(a.spd_mul(3000.0), 1.35, "spd_mul(3000)")
	_check(a.tier_at(69.0) == 0 and a.tier_at(70.0) == 1 and a.tier_at(500.0) == 5, "tier_at")
	# Horda: set_cast troca as espécies e o spawn aplica os fatores.
	# A horda precisa da árvore ativa (autoloads): continua em _process.


func _process(_delta: float) -> bool:
	_step += 1
	if _step < 2:
		return false
	var a := _cast
	var rng := _rng_pick
	# Os autoloads só existem em tempo de execução: a horda é criada e lida por chamadas dinâmicas.
	var horde: Node2D = (load("res://scripts/horde_system.gd") as GDScript).new()
	horde.set("render", false)
	root.add_child(horde)
	horde.call("set_cast", a)
	_check(int(horde.call("species_count")) == a.defs.size() and horde.get("run_cast") == a, "set_cast")
	var sid := a.pick(300.0, rng)
	var h := int(horde.call("spawn", sid, Vector2(100, 100), 4.0, 2.0, 1.5))
	var i := int(horde.call("index_of", h))
	var hp_species := float((horde.get("species_hp") as PackedFloat64Array)[sid])
	var dmg_species := float((horde.get("species_dmg") as PackedFloat64Array)[sid])
	_check(i >= 0 and is_equal_approx(float((horde.get("max_hp") as PackedFloat64Array)[i]), hp_species * 4.0), "vida no nascimento")
	_check(is_equal_approx(float((horde.get("touch") as PackedFloat64Array)[i]), dmg_species * 2.0), "dano no nascimento")
	if _fail != "":
		push_error(_fail)
		quit(1)
		return true
	print("RUN_CAST_T1_OK ", a.defs.size(), " espécies, por tramo ", _per_tier(a), "; tramo 0: ", _names(a, 0))
	quit()
	return true


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _dexes(cast: RunCast) -> Array:
	var out: Array = []
	for def in cast.defs:
		out.append(def["dex"])
	return out


func _per_tier(cast: RunCast) -> String:
	var counts := {}
	for ti in cast.species_tier:
		counts[ti] = int(counts.get(ti, 0)) + 1
	return str(counts)


func _names(cast: RunCast, tier: int) -> String:
	var out: Array = []
	for sid in cast.defs.size():
		if cast.species_tier[sid] == tier:
			out.append(cast.defs[sid]["name"])
	return ", ".join(out)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(got: float, want: float, msg: String) -> void:
	_check(absf(got - want) < 0.001 * maxf(1.0, absf(want)), "%s: %s, esperado %s" % [msg, got, want])
