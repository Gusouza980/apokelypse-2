extends SceneTree

## Megaevolução, lógica (plano 2026-12-08-megaevolucao, M1): catálogo, bônus, queda, save, vínculo, disparo e forma. Só memória.

var _scene: Node
var _frames := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _process(_delta: float) -> bool:
	var M := load("res://scripts/mega_evo.gd")
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		M.call("ensure")
		_static_checks(M)
		# Pedra equipada antes da cena: a MegaRun lê no _ready (linha do Charmander, raiz 4).
		var m: Variant = M
		m.call("add", 6, "c", 1)
		_check(bool(m.call("equip", 4, 6, "c")), "equipar")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	_run(M)
	print("ERROR: %s" % _fail if _fail != "" else "MEGA_M1_OK")
	quit(1 if _fail != "" else 0)
	return true


func _static_checks(M: Variant) -> void:
	_check((M.get("dexes") as PackedInt32Array).size() == 47, "47 espécies")
	_check(M.call("form_name", 6) == "Mega Charizard X", "nome %s" % M.call("form_name", 6))
	_check(absf(float(M.call("bonus", 0.49, "l"))) < 1e-6, "sem bônus abaixo de 50%")
	_check(absf(float(M.call("bonus", 0.5, "c")) - 0.10) < 1e-6, "c 50%")
	_check(absf(float(M.call("bonus", 1.0, "c")) - 0.15) < 1e-6 and absf(float(M.call("bonus", 1.0, "l")) - 0.35) < 1e-6, "tetos")
	_check(absf(float(M.call("drop_chance", 0, false, 4)) - 0.002) < 1e-9, "queda base")
	_check(absf(float(M.call("drop_chance", 5, false, 4)) - 0.01) < 1e-9, "queda com sorte")
	_check(absf(float(M.call("drop_chance", 5, true, 6)) - 0.30) < 1e-9 and float(M.call("drop_chance", 0, true, 25)) < 0.01, "chefe")
	_check(M.call("stone_species_for_victim", 4) == [6] and M.call("stone_species_for_victim", 92) == [94], "linhas")
	_check((M.call("stone_species_for_victim", 25) as Array).is_empty(), "Pikachu sem mega")
	_check((M.call("types_for", 6) as Array) == ["fire", "dragon"] and (M.call("types_for", 334) as Array) == ["dragon", "fairy"], "tipos")
	# Pedras: guardar, fundir, equipar, sanear.
	M.call("add", 94, "u", 10)
	_check(bool(M.call("fuse", 94, "u")) and int(M.call("count", 94, "u")) == 0 and int(M.call("count", 94, "r")) == 1, "fundir")
	_check(not bool(M.call("fuse", 94, "r")), "faltam pedras")
	M.call("add", 94, "l", 1)
	_check(not bool(M.call("fuse", 94, "l")), "lendária não funde")
	_check(not bool(M.call("equip", 4, 94, "r")), "outra linha não equipa")
	_check(bool(M.call("equip", 92, 94, "r")) and not bool(M.call("equip", 92, 94, "l")), "uma pedra por linha")
	_check(bool(M.call("unequip", 92)) and int(M.call("count", 94, "r")) == 1, "desequipar devolve")
	var junk := {"pbond": {"4": 99999.0, "9": -3.0}, "mstones": {"25": {"c": 2}, "94": {"c": 5000, "zz": 1}}, "mseq": {"92": {"dex": 6, "tier": "c"}}}
	M.call("sanitize", junk)
	_check(float(junk["pbond"]["4"]) == 15000.0 and not junk["pbond"].has("9"), "vínculo saneado")
	_check(not junk["mstones"].has("25") and int(junk["mstones"]["94"]["c"]) == 999 and not junk["mstones"]["94"].has("zz"), "pedras saneadas")
	_check((junk["mseq"] as Dictionary).is_empty(), "pedra de outra linha sai")


func _run(M: Variant) -> void:
	var p: Node = get_first_node_in_group("player")
	var mr: Node = p.get_node("MegaRun")
	_check(not (mr.get("stone") as Dictionary).is_empty(), "MegaRun leu a pedra")
	# Queda de pedra por abate (seed fixa): ~0,2% e, com sorte 5, ~1%.
	var n0: int = 0
	for k in 20000:
		mr.call("on_kill", 4, false)
	for t: String in M.get("tiers"):
		n0 += int(M.call("count", 6, t))
	_check(n0 >= 20 and n0 <= 70, "queda %d de 20000 (~40)" % n0)
	# Ainda é Charmander: a mega não conta abates nem arma.
	_check(int(mr.get("kills")) == 0 and not bool(mr.call("is_ready")), "só a forma final conta")
	var perks: Variant = p.get("perks")
	perks.set("mega_bracelet", true)
	p.set("species", 6)
	for k in 100:
		mr.call("on_kill", 0, false)
	_check(int(mr.get("kills")) == 100, "100 abates")
	_check(not bool(mr.call("is_ready")), "sem vínculo não está pronto")
	var bonds: Dictionary = root.get_node("SaveGame").call("data")["pbond"]
	bonds["4"] = 15000.0
	_check(bool(mr.call("is_ready")), "pronto com vínculo cheio")
	mr.call("_refresh_armed")
	_check(bool(mr.get("armed")), "armado")
	var atk0: float = p.get("atk_mul")
	var spd0: float = p.get("spd_mul")
	var hp0: float = p.get("max_hp")
	_check(bool(mr.call("trigger")), "disparou")
	# Desde a M3 o disparo abre a cinemática (mega_cinematic.gd); pular troca a forma na hora.
	var cine: Node = get_first_node_in_group("mega_cine")
	if cine and bool(cine.call("running")):
		cine.call("skip")
	_check(bool(mr.get("is_mega")) and absf(float(mr.get("mul")) - 1.15) < 1e-6, "mul 1,15 (%s)" % mr.get("mul"))
	_check(absf(float(p.get("atk_mul")) - atk0 * 1.15) < 1e-4 and absf(float(p.get("spd_mul")) - spd0 * 1.15) < 1e-4, "ataque e velocidade ×1,15")
	_check(absf(float(p.get("max_hp")) - hp0 * 1.15) < 0.01, "vida ×1,15")
	_check(not bool(mr.call("trigger")), "uma vez só")
	var types: Array = p.call("_mon", 6).get("types", [])
	_check(types == ["fire", "dragon"], "tipos da mega %s" % [types])
	# Orbe Dourado: +25% de dano só na forma mega.
	var bag := p.get_node("HeldBag")
	var atk1 := float(p.get("atk_mul"))
	bag.call("offer", load("res://scripts/held_items.gd").call("index_of", "goldorb"))
	_check(absf(float(p.get("atk_mul")) - atk1 * 1.25) < 1e-4, "Orbe Dourado ×1,25 na mega (%s -> %s)" % [atk1, p.get("atk_mul")])
