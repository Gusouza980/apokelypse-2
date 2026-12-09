extends SceneTree

## Melhorias da Tenda do Pokémon (plano 2026-12-08-melhorias-tenda-pokemon, M1 e M2): Toxinas, Contágio, Rajada,
## Golpe inicial e Segundo golpe inicial.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_tent_m2.gd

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
	var StartPick: GDScript = load("res://scripts/start_pick.gd")
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	var save: Node = root.get_node("SaveGame")
	var up: Node = root.get_node("Upgrades")
	var pupg: Dictionary = (save.call("data") as Dictionary)["pupg"]
	var port: Array = up.call("ids", "poke")
	for id in ["dotdmg", "dotcd", "shots", "start", "start2"]:
		_check(port.has(id), "a Tenda tem %s" % id)
	# Sem melhorias: tudo neutro.
	pupg["4"] = {}
	player.call("_apply_species")
	_check(is_equal_approx(float(up.get("run_dot_dmg")), 1.0) and is_equal_approx(float(up.get("run_dot_cd")), 1.0), "sem melhorias: dot neutro")
	var c0 := int(player.get("count_add"))
	_check(bool(player.get("bag").call("has", "ember")), "sem melhorias: começa com Brasa")
	# Níveis máximos.
	pupg["4"] = {"dotdmg": 8, "dotcd": 6, "shots": 2, "start": 1, "start2": 1, "moves": 1}
	var choices: Array = StartPick.call("choices",["fire"], "ember", load_json("res://data/moves.json"))
	_check(choices.has("ember") and choices.size() > 3, "opções de golpe inicial (%d)" % choices.size())
	var pick := ""
	for id in choices:
		if id != "ember":
			pick = id
			break
	var pick2 := ""
	for id in choices:
		if id != "ember" and id != pick:
			pick2 = id
			break
	(save.call("data") as Dictionary)["pstart"] = {"4": pick}
	(save.call("data") as Dictionary)["pstart2"] = {"4": pick2}
	player.call("_apply_species")
	_check(is_equal_approx(float(up.get("run_dot_dmg")), 1.48), "Toxinas 8 = ×1,48 (%s)" % up.get("run_dot_dmg"))
	_check(is_equal_approx(float(up.get("run_dot_cd")), 0.70), "Contágio 6 = ×0,70 (%s)" % up.get("run_dot_cd"))
	_check(int(player.get("count_add")) == c0 + 2, "Rajada 2 = +2 projéteis (%d→%d)" % [c0, player.get("count_add")])
	var bag: Object = player.get("bag")
	_check(bool(bag.call("has", pick)) and not bool(bag.call("has", "ember")), "começa com o golpe escolhido %s" % pick)
	_check(bool(bag.call("has", pick2)), "segundo golpe escolhido %s" % pick2)
	# Escolha inválida volta ao de série; sem a melhoria também.
	(save.call("data") as Dictionary)["pstart"] = {"4": "nao-existe"}
	player.call("_apply_species")
	_check(bool(player.get("bag").call("has", "ember")), "escolha inválida volta ao de série")
	(save.call("data") as Dictionary)["pstart"] = {"4": pick}
	pupg["4"] = {"moves": 1}
	player.call("_apply_species")
	_check(bool(player.get("bag").call("has", "ember")), "sem Golpe inicial comprado vale o de série")
	# Segundo golpe igual ao primeiro é ignorado e exige Repertório.
	_check(StartPick.call("second",4, ["fire"], "ember", load_json("res://data/moves.json"), true, pick2) == "", "segundo igual ao primeiro sai ao acaso")
	# start2 exige Repertório.
	pupg["4"] = {}
	_check(str(up.call("block_reason", "poke", "start2", 4)) == "needs", "Segundo golpe precisa de Repertório")
	pupg["4"] = {"moves": 1}
	_check(str(up.call("block_reason", "poke", "start2", 4)) != "needs", "com Repertório libera")
	pupg["4"] = {}
	(save.call("data") as Dictionary)["pstart"] = {}
	(save.call("data") as Dictionary)["pstart2"] = {}
	player.call("_apply_species")
	_finish()


func load_json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("TENT_M2_OK")
		quit(0)
	_done = true
