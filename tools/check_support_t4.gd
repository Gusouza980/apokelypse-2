extends SceneTree

## Papéis do elenco e apoio (plano horda-variada, T4): estampa de papéis por tramo, peso dos apoios por modo, sorteio de
## papel por indivíduo com tetos, escudo, invocador e corredor. Números de data/enemies.json (origem: enemies.js 146-190,
## spawner.js 196-216, enemy.js 701-725 e 1078-1109).

const KIND_RUNNER := 8
const KIND_SHIELDER := 9
const KIND_SUMMONER := 10

var _fail := ""
var _frame := 0
var _scene: Node
var _horde: Node
var _player: Node2D
var _cfg: Dictionary


func _initialize() -> void:
	_cfg = (JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json")) as Dictionary)["behaviors"]
	_check_cast()
	root.get_node("Rng").set("fixed_seed", 1)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _count(cast: RunCast, ti: int, behavior: String) -> int:
	var n := 0
	for sid in cast.defs.size():
		if cast.species_tier[sid] == ti and cast.species_bag[sid] != RunCast.BAG_NEVER and cast.defs[sid]["behavior"] == behavior:
			n += 1
	return n


func _check_cast() -> void:
	for seed_value in 20:
		var normal := RunCast.roll(_rng(seed_value + 1), -1, "normal")
		var hard := RunCast.roll(_rng(seed_value + 1), -1, "hard")
		for ti in 6:
			# Um papel de apoio por tramo (dois no Difícil); o curandeiro está desligado e não nasce. Um corredor por tramo.
			var sup_n := _count(normal, ti, "shielder") + _count(normal, ti, "summoner")
			var sup_h := _count(hard, ti, "shielder") + _count(hard, ti, "summoner")
			_check(sup_n <= 1 and sup_h <= 2, "apoios por tramo %d/%d (seed %d, tramo %d)" % [sup_n, sup_h, seed_value, ti])
			_check(_count(normal, ti, "runner") <= 1, "mais de um corredor no tramo")
			_check(_count(normal, ti, "healer") == 0, "curandeiro no elenco")
	var cast := RunCast.roll(_rng(4), -1, "normal")
	var easy := RunCast.roll(_rng(4), -1, "easy")
	var hard_cast := RunCast.roll(_rng(4), -1, "hard")
	var seen := false
	# Peso 10 no tramo novo: Normal 10, Fácil 6 (0,6x), Difícil 20 (1 papel extra). Cada modo tem o seu sorteio.
	for pair: Array in [[cast, 10], [easy, 6], [hard_cast, 20]]:
		var c: RunCast = pair[0]
		for sid in c.defs.size():
			if c.species_bag[sid] == RunCast.BAG_SUPPORT:
				seen = true
				_check(int(c.call("_weight", sid, 30.0 + float(c.tier_from[c.species_tier[sid]]))) == int(pair[1]), "peso do apoio: %d" % int(c.call("_weight", sid, 30.0 + float(c.tier_from[c.species_tier[sid]]))))
	for sid in cast.defs.size():
		if cast.species_bag[sid] == RunCast.BAG_NEVER:
			_check(int(cast.call("_weight", sid, 900.0)) == 0, "cria na sacola")
			_check(cast.defs[sid]["behavior"] == "chase", "cria com personalidade")
	_check(seen, "nenhum apoio estampado na seed 4")
	# Papel por indivíduo: nada antes de 120 s; com os tetos cheios, nada daquele papel; senão, às vezes.
	var rng := _rng(9)
	var none := {"shielder": 0, "summoner": 0, "runner": 0, "bomber": 0}
	var full := {"shielder": 2, "summoner": 2, "runner": 4, "bomber": 3}
	var hits := {}
	for i in 20000:
		_check(cast.wild_role(60.0, rng, none) == "", "papel antes de 120 s")
		_check(cast.wild_role(300.0, rng, full) == "", "papel com todos os tetos cheios")
		var role := cast.wild_role(300.0, rng, none)
		hits[role] = int(hits.get(role, 0)) + 1
	for role: String in ["shielder", "summoner", "runner", "bomber"]:
		# 3% de cada lado, dividido entre os dois do lado: ≈ 1,5% de cada um (1,5% x 20000 = 300).
		_check(int(hits.get(role, 0)) > 200 and int(hits.get(role, 0)) < 420, "freq. de %s: %d" % [role, int(hits.get(role, 0))])
	var capped := {"shielder": 2, "summoner": 0, "runner": 4, "bomber": 3}
	for i in 20000:
		_check(cast.wild_role(300.0, rng, capped) in ["", "summoner"], "papel acima do teto")


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _horde == null:
		if _frame < 3:
			return false
		_horde = _scene.get_node("Horda")
		_player = _scene.get_node("Charmander")
		_scene.get_node("RunDirector").set("state", "stress")
		var phase := _scene.get_node_or_null("FaseFacil")
		if phase:
			phase.queue_free()
		_player.set("dev_god", true)
		var cast := RunCast.roll(_rng(21), -1, "normal")
		_horde.call("set_cast", cast)
		var hp: PackedFloat64Array = _horde.get("species_hp")
		for s in hp.size():
			hp[s] = 1000.0
		_horde.set("species_hp", hp)
		return false
	_check_shield()
	_check_summoner()
	_check_runner()
	if _fail != "":
		push_error(_fail)
		quit(1)
		return true
	print("SUPPORT_T4_OK")
	quit()
	return true


func _arr(name: String) -> Variant:
	return _horde.get(name)


func _idx(h: int) -> int:
	return int(_horde.call("index_of", h))


func _check_shield() -> void:
	var sd: Dictionary = _cfg["shielder"]
	var center := _player.global_position + Vector2(400, 0)
	var boss := int(_horde.call("spawn", 0, center, 1.0, 1.0, 1.0, KIND_SHIELDER))
	var near: Array[int] = []
	for n in 8:
		near.append(int(_horde.call("spawn", 0, center + Vector2(20.0 + float(n) * 10.0, 0))))
	var far := int(_horde.call("spawn", 0, center + Vector2(float(sd["radius"]) + 40.0, 0)))
	_horde.get("grid").call("rebuild", _arr("pos"), int(_horde.get("count")))
	_horde.call("_cast_shields", _idx(boss))
	var shielded := 0
	var max_hp: PackedFloat64Array = _arr("max_hp")
	for h in [boss] + near:
		var i := _idx(h)
		if float((_arr("shield") as PackedFloat64Array)[i]) > 0.0:
			shielded += 1
			_check(absf(float((_arr("shield") as PackedFloat64Array)[i]) - max_hp[i] * float(sd["frac"])) < 0.01, "escudo de 35%")
			_check(absf(float((_arr("shield_t") as PackedFloat64Array)[i]) - float(sd["dur"])) < 0.01, "escudo por 8 s")
	_check(shielded == int(sd["count"]), "escudos dados: %d" % shielded)
	_check(float((_arr("shield") as PackedFloat64Array)[_idx(far)]) == 0.0, "escudo fora do raio")
	# O escudo absorve antes da vida: dano menor que o escudo não fere; o que passa dele fere.
	var tgt := _idx(boss)
	var sh0 := float((_arr("shield") as PackedFloat64Array)[tgt])
	var hp0 := float((_arr("hp") as PackedFloat64Array)[tgt])
	_horde.call("hurt", tgt, 100.0, "teste")
	_check(float((_arr("hp") as PackedFloat64Array)[tgt]) == hp0, "escudo nao absorveu")
	_check(absf(float((_arr("shield") as PackedFloat64Array)[tgt]) - (sh0 - 100.0)) < 0.01, "escudo nao diminuiu")
	_horde.call("hurt", tgt, sh0, "teste")
	_check(float((_arr("shield") as PackedFloat64Array)[tgt]) <= 0.0 and float((_arr("hp") as PackedFloat64Array)[tgt]) < hp0, "o que passa do escudo nao feriu")
	_horde.call("clear")


func _check_summoner() -> void:
	var su: Dictionary = _cfg["summoner"]
	var s := int(_horde.call("spawn", 0, _player.global_position + Vector2(300, 0), 3.0, 1.0, 1.0, KIND_SUMMONER))
	var si := _idx(s)
	var sid := int((_arr("species") as PackedInt32Array)[si])
	for cast_n in 5:
		_horde.call("_summon", si)
	_check(int((_arr("minions") as PackedInt32Array)[si]) == int(su["max"]), "crias: %d" % int((_arr("minions") as PackedInt32Array)[si]))
	# Contagem de crias vivas com este dono e seus stats (vida 0,35x na escala do invocador).
	var owned := 0
	var hp_species := (_arr("species_hp") as PackedFloat64Array)
	var max_hp: PackedFloat64Array = _arr("max_hp")
	var species_arr: PackedInt32Array = _arr("species")
	var summoner_of: PackedInt32Array = _arr("summoner_of")
	var mi := -1
	for i in int(_horde.get("count")):
		if summoner_of[i] == (_arr("handle") as PackedInt32Array)[_idx(s)]:
			owned += 1
			mi = i
			var want := hp_species[species_arr[i]] * (max_hp[_idx(s)] / hp_species[sid]) * float(su["hp"])
			_check(absf(max_hp[i] - want) < 0.01, "vida da cria %.2f, esperado %.2f" % [max_hp[i], want])
	_check(owned == int(su["max"]), "crias com dono: %d" % owned)
	# Matar uma cria libera a vaga: outra pode ser chamada.
	_horde.call("hurt", mi, 1.0e9, "teste")
	_check(int((_arr("minions") as PackedInt32Array)[_idx(s)]) == int(su["max"]) - 1, "a vaga da cria nao liberou")
	_horde.call("clear")


func _check_runner() -> void:
	var base_hp := float((_arr("species_hp") as PackedFloat64Array)[0])
	var base_spd := float((_arr("species_spd") as PackedFloat64Array)[0])
	var r := int(_horde.call("spawn", 0, _player.global_position + Vector2(300, 0), 1.0, 1.0, 1.0, KIND_RUNNER))
	var i := _idx(r)
	var env_mul := float(root.get_node("RunConfig").call("enemy_spd_mul"))
	_check(absf(float((_arr("speed") as PackedFloat64Array)[i]) - base_spd * 1.6 * env_mul) < 0.01, "velocidade do corredor")
	_check(float((_arr("max_hp") as PackedFloat64Array)[i]) == float(roundi(base_hp * 0.7)), "vida do corredor")
	# Mira adiantada: lead = clamp(dist / max(60, spd), 0, 1,4) x velocidade do jogador.
	_horde.set("_pl_vel", Vector2(100, 0))
	var dist := 300.0
	_horde.call("_special", i, KIND_RUNNER, 1.0 / 60.0, _player.global_position, dist)
	var lead := clampf(dist / maxf(60.0, float((_arr("speed") as PackedFloat64Array)[i])), 0.0, 1.4)
	var got: Vector2 = _horde.get("_sp_lead")
	_check(got.distance_to(Vector2(100.0 * lead, 0.0)) < 0.01, "mira adiantada %s" % str(got))
	_horde.call("clear")
