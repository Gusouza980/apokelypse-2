extends SceneTree

## Melhorias do Treinador (plano 2026-12-08-melhorias-treinador, T1): Mão do gacha e Olho de águia.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_trainer_t1.gd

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
	var save: Node = root.get_node("SaveGame")
	var up: Node = root.get_node("Upgrades")
	var tupg: Dictionary = (save.call("data") as Dictionary)["tupg"]
	var ids: Array = up.call("ids", "trainer")
	for id in ["gachaball", "eye"]:
		_check(ids.has(id), "a Tenda do Treinador tem %s" % id)
	tupg.clear()
	player.call("_apply_species")
	tupg["gachaball"] = 5
	tupg["eye"] = 5
	player.call("_apply_species")
	_check(int(up.get("run_eye")) == 5, "Olho de águia 5 chega à run")
	var roll: GDScript = load("res://scripts/gacha_roll.gd")
	var w: PackedFloat32Array = roll.call("ball_weights", self)
	_check(is_equal_approx(w[0], 35.0) and is_equal_approx(w[1], 35.0) and absf(w[2] - 23.0) < 0.01 and absf(w[3] - 7.0) < 0.01, "pesos com nível 5: %s" % w)
	tupg["gachaball"] = 0
	w = roll.call("ball_weights", self)
	_check(is_equal_approx(w[0], 50.0) and is_equal_approx(w[3], 2.0), "sem nível: pesos de série %s" % w)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	tupg["gachaball"] = 5
	w = roll.call("ball_weights", self)
	var hits := [0, 0, 0, 0]
	for i in 20000:
		hits[roll.call("_roll_ball", w, rng)] += 1
	_check(absf(float(hits[0]) / 20000.0 - 0.35) < 0.02, "Poké sai ~35%% (%d)" % hits[0])
	tupg.clear()
	player.call("_apply_species")
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("TRAINER_T1_OK")
		quit(0)
	_done = true
