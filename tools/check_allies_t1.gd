extends SceneTree

## Dados e sorteio dos companheiros (plano 2026-12-03-companheiros-captura, T1): pesos do vínculo e das traits,
## deslocamento do treinador, regras das traits (raridade mínima, sem repetir, só famílias prontas, Tutor), tabela
## rebalanceada e os perks de treinador.
## Uso: godot --headless --path . --script res://tools/check_allies_t1.gd

const N := 20000

var _fail := ""
var _frame := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame < 2:
		return false
	root.get_node("SaveGame").call("use_memory_defaults")
	_run()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ALLIES_T1_OK")
		quit()
	return true


func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


func _run() -> void:
	var d := AllyRoll.data()
	# Tabela: 5 valores por família, crescente, rebalanceada nunca abaixo do web.
	for fam: Dictionary in d["families"]:
		var vals: Array = fam["vals"]
		var web: Array = fam["web"]
		_check(vals.size() == 5 and web.size() == 5, "%s: tabela com tamanho errado" % fam["id"])
		var prev := -1.0
		for r in 5:
			if vals[r] == null:
				_check(web[r] == null, "%s r%d: porto tem valor onde o web não tem" % [fam["id"], r])
				continue
			_check(float(vals[r]) >= float(web[r]), "%s r%d: abaixo do web" % [fam["id"], r])
			_check(float(vals[r]) >= prev, "%s r%d: não cresce com a raridade" % [fam["id"], r])
			prev = float(vals[r])
	# A lendária de vida deixou de ser a pouca coisa do web.
	_check(float(AllyRoll.fam_of("hp")["vals"][4]) >= 140.0, "vida lendária ainda baixa")
	# Pesos do vínculo (70/22/7/1) e das traits (60/25/11/3/1).
	var rng := _rng(11)
	var bonds := [0, 0, 0, 0]
	for i in N:
		bonds[AllyRoll.roll_bond(rng)] += 1
	var want := [70.0, 22.0, 7.0, 1.0]
	for r in 4:
		_check(absf(float(bonds[r]) / N * 100.0 - want[r]) < 1.0, "vínculo r%d: %.2f%%" % [r, float(bonds[r]) / N * 100.0])
	# Deslocamento do treinador: 5 níveis tiram 15 pontos do Comum e dividem entre as outras.
	var w5 := AllyRoll.shifted(d["bond_rarity"]["weights"], 5)
	_check(is_equal_approx(w5[0], 55.0) and is_equal_approx(w5[3], 1.0 + 5.0), "deslocamento 5: %s" % str(w5))
	var w9 := AllyRoll.shifted(d["bond_rarity"]["weights"], 99)
	_check(is_equal_approx(w9[0], 55.0), "deslocamento passa de 5 níveis")
	var wt := AllyRoll.shifted([6.0, 3.0], 5)
	_check(is_equal_approx(wt[0], 5.0), "o Comum caiu abaixo do piso: %s" % str(wt))
	var shifted_bonds := [0, 0, 0, 0]
	rng = _rng(12)
	for i in N:
		shifted_bonds[AllyRoll.roll_bond(rng, 5)] += 1
	_check(shifted_bonds[0] < bonds[0] - 1000, "treinador não deslocou o vínculo")
	# Nº de traits = raridade + 1; sem repetir; raridade mínima; só famílias prontas; valor da tabela.
	var rarity_hits := [0, 0, 0, 0, 0]
	var total := 0
	var seen_fams := {}
	rng = _rng(13)
	for i in 30000:
		var bond := AllyRoll.roll_bond(rng)
		var n := AllyRoll.trait_count(bond)
		var traits := AllyRoll.roll_traits(rng, n, ["water"], ["fire"])
		_check(traits.size() == n, "esperava %d traits, veio %d" % [n, traits.size()])
		var keys := {}
		for t in traits:
			_check(not keys.has(t.dup_key()), "trait repetida %s" % t.id())
			keys[t.dup_key()] = true
			var fam := AllyRoll.fam_of(t.fam)
			_check(bool(fam["ready"]), "família não pronta sorteada: %s" % t.fam)
			_check(int(fam["min"]) <= t.rarity, "%s abaixo da raridade mínima" % t.id())
			_check(is_equal_approx(t.value, float((fam["vals"] as Array)[t.rarity])), "valor fora da tabela %s" % t.id())
			rarity_hits[t.rarity] += 1
			total += 1
			seen_fams[t.fam] = true
			if t.fam == "typeAtk" or t.fam == "typeDef":
				_check(MoveText.TYPE_NAME.has(t.type_id), "tipo inválido %s" % t.id())
			if t.fam == "learn":
				_check(t.move_id != "", "Tutor sem golpe")
	var trait_want := [60.0, 25.0, 11.0, 3.0, 1.0]
	for r in 5:
		var got := float(rarity_hits[r]) / float(total) * 100.0
		_check(absf(got - trait_want[r]) < 1.2, "raridade de trait r%d: %.2f%%" % [r, got])
	for fam: Dictionary in d["families"]:
		if bool(fam["ready"]):
			_check(seen_fams.has(fam["id"]), "família %s nunca saiu em 30000 companheiros" % fam["id"])
		else:
			_check(not seen_fams.has(fam["id"]), "família não pronta %s saiu" % fam["id"])
	# Tutor: golpes de água que o jogador de fogo não aprende; sem buffs; sem o que já foi escolhido.
	var pool := AllyRoll.tutor_pool(["water"], ["fire"], {})
	_check(not pool.is_empty(), "Tutor sem golpes")
	var offer := load("res://scripts/level_offer.gd") as GDScript
	var book: Dictionary = offer.call("_moves_book")
	for id in pool:
		_check(str(book[id].get("kind", "")) != "buff", "Tutor ofereceu potenciador %s" % id)
		_check(str(book[id].get("type", "")) == "water" or str(book[id].get("type", "")) == "normal", "Tutor fora do tipo: %s" % id)
	var fire_pool: Array[String] = offer.call("pool_for", ["fire"], book)
	for id in pool:
		_check(not fire_pool.has(id), "Tutor ensinou o que o jogador já aprende: %s" % id)
	var without := AllyRoll.tutor_pool(["water"], ["fire"], {"learn:" + pool[0]: true})
	_check(not without.has(pool[0]), "Tutor repetiu golpe escolhido")
	# Determinismo: mesma seed, mesmas traits.
	var a := _ids(AllyRoll.roll_traits(_rng(99), 4, ["water"], ["fire"]))
	var b := _ids(AllyRoll.roll_traits(_rng(99), 4, ["water"], ["fire"]))
	var c := _ids(AllyRoll.roll_traits(_rng(100), 4, ["water"], ["fire"]))
	_check(a == b, "mesma seed, traits diferentes")
	_check(a != c, "seeds diferentes, mesmas traits")
	# Textos.
	var t := AllyTrait.new()
	t.fam = "hp"
	t.rarity = 4
	t.value = 160.0
	t.kind = "flat"
	_check(t.id() == "hp:4" and AllyRoll.trait_name(t) == "Vínculo Vital Lendária" and AllyRoll.trait_desc(t) == "+160 de vida.", "texto da vida: %s / %s" % [AllyRoll.trait_name(t), AllyRoll.trait_desc(t)])
	var ty := AllyTrait.new()
	ty.fam = "typeAtk"
	ty.type_id = "fire"
	ty.rarity = 3
	ty.value = 34.0
	ty.kind = "pct"
	_check(ty.id() == "typeAtk:fire:3" and "Fogo" in AllyRoll.trait_name(ty) and "34% de dano de tipo Fogo" in AllyRoll.trait_desc(ty), "texto de tipo: %s / %s" % [AllyRoll.trait_name(ty), AllyRoll.trait_desc(ty)])
	_check(is_equal_approx(ty.amount(), 0.34), "amount em %")
	# Perks de treinador: base e com níveis.
	var up := root.get_node("Upgrades")
	var base: Object = up.call("perks_for", 4)
	_check(is_equal_approx(float(base.get("ally_eff")), 0.5) and float(base.get("ally_capture")) == 0.0 and float(base.get("catch_speed")) == 1.0, "perks base dos companheiros")
	var tupg: Dictionary = root.get_node("SaveGame").call("data")["tupg"]
	tupg["ally"] = 3
	tupg["allycap"] = 5
	tupg["catchspd"] = 5
	tupg["allytier"] = 2
	tupg["allytrait"] = 9
	var lv: Object = up.call("perks_for", 4)
	_check(is_equal_approx(float(lv.get("ally_eff")), 0.8), "eficiência %f" % float(lv.get("ally_eff")))
	_check(is_equal_approx(float(lv.get("ally_capture")), 0.10), "captura")
	_check(is_equal_approx(float(lv.get("catch_speed")), 2.0), "velocidade da cena")
	_check(int(lv.get("ally_tier")) == 2 and int(lv.get("ally_trait")) == 5, "níveis de raridade (teto 5)")


func _ids(list: Array[AllyTrait]) -> PackedStringArray:
	var out := PackedStringArray()
	for t in list:
		out.append(t.id())
	return out


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
