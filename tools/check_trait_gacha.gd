extends SceneTree

## O gacha entrega traits (plano 2026-12-09-traits; web gacha.js:196-207). Uso:
## godot --headless --path . --script res://tools/check_trait_gacha.gd
## Confere: 400 tiradas trazem trait em ~30% (±6 pontos), cada uma vai para a linha do sorteado no save (raiz), a
## repetida vem com trait_new = false e não muda a coleção; as espécies, bolas e IVs saem IGUAIS aos de uma tirada com
## a mesma seed sem traits (stream próprio, Rng.traits); a mesma seed dá as mesmas traits; Traits.force_next força a
## próxima; a 1ª trait de uma linha vai sozinha para a vaga vazia.

var _fail := ""


func _pull_all(seed_value: int, n: int, traits_on: bool) -> Array:
	var cfg: Node = root.get_node("RunConfig")
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	cfg.tickets = n
	var rng: Node = root.get_node("Rng")
	rng.gacha.seed = seed_value
	rng.traits.seed = seed_value * 7 + 1
	Traits.chance = 0.30 if traits_on else 0.0
	var out: Array = []
	var gacha: Script = load("res://scripts/gacha_roll.gd")
	for i in n:
		out.append_array(gacha.call("pull", 1, 1 + i % 9))
	Traits.chance = 0.30
	return out


var _ran := false


func _process(_delta: float) -> bool:
	if not _ran:
		_ran = true
		_run()
	return true


func _run() -> void:
	Traits.ensure()
	var n := 400
	var with := _pull_all(5, n, true)
	var data: Dictionary = root.get_node("SaveGame").call("data")
	var got := 0
	var dups := 0
	for item: Dictionary in with:
		var id := str(item.get("trait", ""))
		if id == "":
			_check(not bool(item.get("trait_new", true)), "sem trait não pode ser nova")
			continue
		got += 1
		_check(Traits.is_valid(id), "trait inválida %s" % id)
		_check(Traits.owns(data, int(item["dex"]), id), "trait %s não foi para a linha de %d" % [id, item["dex"]])
		_check(((data["ptraitOwn"] as Dictionary).has(str(Mastery.root_of(int(item["dex"]))))), "devia guardar na raiz")
		if not bool(item["trait_new"]):
			dups += 1
	var frac := float(got) / float(n)
	_check(absf(frac - 0.30) < 0.06, "traits em %.3f das tiradas" % frac)
	_check(Traits.owned_total(data) == got - dups, "coleção %d, esperado %d (repetidas %d)" % [Traits.owned_total(data), got - dups, dups])
	# Espécies, bolas e IVs não mudam com as traits.
	var without := _pull_all(5, n, false)
	var same := with.size() == without.size()
	for i in mini(with.size(), without.size()):
		var a: Dictionary = with[i]
		var b: Dictionary = without[i]
		if int(a["dex"]) != int(b["dex"]) or int(a["ball"]) != int(b["ball"]) or Array(a["iv"]) != Array(b["iv"]) or bool(a["shiny"]) != bool(b["shiny"]):
			same = false
	_check(same, "as traits mudaram as espécies/bolas/IVs da tirada")
	for item: Dictionary in without:
		_check(str(item.get("trait", "")) == "", "chance 0 não devia dar trait")
	# Mesma seed, mesmas traits.
	var again := _pull_all(5, n, true)
	var same_traits := true
	for i in with.size():
		if str((with[i] as Dictionary)["trait"]) != str((again[i] as Dictionary)["trait"]):
			same_traits = false
	_check(same_traits, "mesma seed deu traits diferentes")
	# Repetida: forçar a mesma trait duas vezes na mesma linha.
	root.get_node("SaveGame").call("use_memory_defaults")
	var cfg: Node = root.get_node("RunConfig")
	cfg.tickets = 2
	var gacha: Script = load("res://scripts/gacha_roll.gd")
	Traits.force_next = "atk:3"
	var first: Dictionary = (gacha.call("pull", 1, 1) as Array)[0]
	var dex := int(first["dex"])
	data = root.get_node("SaveGame").call("data")
	_check(str(first["trait"]) == "atk:3" and bool(first["trait_new"]), "trait forçada: %s" % first)
	_check(Traits.equipped(data, dex) == ["atk:3"], "1ª trait devia ir para a vaga vazia: %s" % [Traits.equipped(data, dex)])
	var owned_before := Traits.owned(data, dex).size()
	Traits.grant(data, dex, "atk:3")
	_check(Traits.owned(data, dex).size() == owned_before, "repetida mudou a coleção")
	print("check_trait_gacha: %d tiradas, %d com trait (%.1f%%), %d repetidas" % [n, got, frac * 100.0, dups])
	if _fail == "":
		print("check_trait_gacha: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
