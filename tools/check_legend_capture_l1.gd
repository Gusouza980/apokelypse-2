extends SceneTree

## Captura de lendários, L1 (plano 2026-12-09-captura-de-lendarios): fórmula da chance (base, Caçador de fendas, teto,
## Isca Dourada), distribuição da rolagem com seed (acerto, balanços da falha 34/33/33, sucesso sempre 3), Master Ball
## garantida sem gastar o RNG, determinismo, o que a captura rende (raiz, IV, lendário) e a Master Ball como item (queda
## com as chances do web, nunca pelo sorteio comum, tecla não gasta).
## Uso: godot --headless --path . --script res://tools/check_legend_capture_l1.gd

var _fail := ""


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _process(_delta: float) -> bool:
	_run()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("LEGEND_CAPTURE_L1_OK")
		quit()
	return true


func _run() -> void:
	root.get_node("SaveGame").call("use_memory_defaults")
	var LC: GDScript = load("res://scripts/legend_capture.gd")
	var d: Dictionary = LC.call("data")
	_check(is_equal_approx(float(d["base"]), 0.10) and is_equal_approx(float(d["cap"]), 0.30), "dados base/teto")
	# Fórmula (rift.js captureRate).
	_check(is_equal_approx(float(LC.call("chance", 0.0, 0.0)), 0.10), "chance base")
	_check(is_equal_approx(float(LC.call("chance", 0.05, 0.0)), 0.15), "Caçador 1")
	_check(is_equal_approx(float(LC.call("chance", 0.20, 0.0)), 0.30), "Caçador 4")
	_check(is_equal_approx(float(LC.call("chance", 0.40, 0.0)), 0.30), "teto antes da isca")
	_check(is_equal_approx(float(LC.call("chance", 0.20, 0.10)), 0.40), "isca por fora do teto")
	# Caçador de fendas no treinador: 0,05 por nível.
	var save: Node = root.get_node("SaveGame")
	(save.call("data") as Dictionary)["tupg"] = {"legcap": 3}
	var perks = root.get_node("Upgrades").call("perks_for", 4)
	_check(is_equal_approx(float(perks.legend_capture), 0.15), "perk legcap 3 = %.3f" % float(perks.legend_capture))
	_check((root.get_node("Upgrades").call("ids", "trainer") as Array).has("legcap"), "legcap na Tenda")
	(save.call("data") as Dictionary)["tupg"] = {}
	# Distribuição com seed.
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var n := 60000
	var hits := 0
	var fails := PackedInt32Array([0, 0, 0])
	for i in n:
		var out: Dictionary = LC.call("roll", rng, 0.15, false)
		if bool(out["success"]):
			hits += 1
			_check(int(out["shakes"]) == 3, "sucesso com %d balanços" % int(out["shakes"]))
		else:
			fails[int(out["shakes"]) - 1] += 1
	var rate := float(hits) / float(n)
	_check(absf(rate - 0.15) < 0.006, "taxa de acerto %.4f (esperado 0,15)" % rate)
	var nf := float(n - hits)
	for k in 3:
		var share := float(fails[k]) / nf * 100.0
		var want := [34.0, 33.0, 33.0][k] as float
		_check(absf(share - want) < 1.0, "falha em %d balanço(s): %.2f%% (esperado %.0f%%)" % [k + 1, share, want])
	# Master Ball: garantida, sem gastar o RNG.
	var before := rng.state
	var g: Dictionary = LC.call("roll", rng, 0.0, true)
	_check(bool(g["success"]) and int(g["shakes"]) == 3 and rng.state == before, "Master Ball garantida sem RNG")
	# Chance 0: nunca acerta.
	for i in 2000:
		_check(not bool((LC.call("roll", rng, 0.0, false) as Dictionary)["success"]), "chance 0 acertou")
	# Determinismo.
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 77
	b.seed = 77
	for i in 500:
		var ra: Dictionary = LC.call("roll", a, 0.3, false)
		var rb: Dictionary = LC.call("roll", b, 0.3, false)
		_check(ra == rb, "mesma seed, rolagens diferentes")
	# O que a captura rende.
	var m = LC.call("make_meta", 145, a, "rift")
	_check(m.legend and m.dex == 145 and m.from == "rift" and m.bond == -1 and m.traits.is_empty(), "meta do lendário")
	_check(m.iv.size() == 6, "IV com 6 atributos")
	for v in m.iv:
		_check(v >= 0 and v <= Ivs.max_value(), "IV fora da faixa")
	# Rng.legend existe e é ressemeado por run.
	var R: Node = root.get_node("Rng")
	R.call("begin_run", 5)
	var s1: int = (R.get("legend") as RandomNumberGenerator).randi()
	R.call("begin_run", 5)
	_check((R.get("legend") as RandomNumberGenerator).randi() == s1, "Rng.legend determinístico")
	# Master Ball como item.
	var I: GDScript = load("res://scripts/active_items.gd")
	var mi := int(I.call("index_of", "masterball"))
	_check(mi >= 0, "Master Ball no port")
	if mi < 0:
		return
	_check(str((I.get("kinds") as Array)[mi]) == "special", "Master Ball especial")
	_check(is_equal_approx(float(I.get("lure_legend")), 0.10), "isca +0,10")
	var drops := RandomNumberGenerator.new()
	drops.seed = 9
	var got := 0
	var tries := 50000
	for i in tries:
		if int(I.call("roll_master", "legend", false, drops)) == mi:
			got += 1
	var lr := float(got) / float(tries)
	_check(absf(lr - 0.04) < 0.004, "Master Ball do lendário %.4f (esperado 0,04)" % lr)
	got = 0
	for i in tries:
		if int(I.call("roll_master", "boss", false, drops)) == mi:
			got += 1
	var br := float(got) / float(tries)
	_check(absf(br - 0.015) < 0.003, "Master Ball do chefe %.4f (esperado 0,015)" % br)
	var st := drops.state
	_check(int(I.call("roll_master", "elite", false, drops)) == -1 and drops.state == st, "elite sem Master Ball nem RNG")
	_check(int(I.call("roll_master", "legend", true, drops)) == -1 and drops.state == st, "já leva uma: sem RNG")
	for i in 20000:
		_check(int(I.call("pick", "legend", drops)) != mi and int(I.call("pick", "boss", drops)) != mi, "sorteio comum deu Master Ball")
