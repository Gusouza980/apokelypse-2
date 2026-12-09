extends SceneTree

## Inimigo brilhante na run (plano 2026-12-08-shinies, S3): a chance é 1 em 4096 com stream semeado (reproduzível), o brilhante nasce como nó com a folha brilhante,
## vida ×2 e XP ×5, e ao morrer entra na coleção (com a versão normal); repetido dá 300 moedas. Espécie sem folha brilhante ou legendária nunca sai brilhante.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_shiny_s3.gd

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _sw: GDScript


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
	_sw = load("res://scripts/shiny_wild.gd") as GDScript
	for k in 5:
		await physics_frame
	var rng: Node = root.get_node("Rng")
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	_scene.get_node("RunDirector").set("state", "stress")
	var horde: Node = _scene.get_node("Horda")
	var phase: Node = _scene.get_node("FaseFacil")
	# Chance: 40000 sorteios de uma espécie comum dão uns 10 (1/4096), e repetem com a mesma semente.
	var runs: Array[int] = []
	for pass_i in 2:
		rng.call("begin_run", 7)
		var n := 0
		for k in 40000:
			if _roll(25):
				n += 1
		runs.append(n)
	_check(runs[0] == runs[1], "mesma semente, mesmo número de brilhantes (%s, %s)" % [runs[0], runs[1]])
	_check(runs[0] >= 3 and runs[0] <= 22, "1 em 4096: ~10 em 40000 (%s)" % runs[0])
	_check(not _roll(144) and not _roll(502), "legendário e espécie sem folha brilhante nunca saem brilhantes")
	# Nasce como nó, com vida ×2 e XP ×5.
	rng.call("begin_run", 7)
	for n in root.get_tree().get_nodes_in_group("shiny"):
		n.free()
	_sw.set("force_next", 1)

	var tries := 0
	while root.get_tree().get_nodes_in_group("shiny").is_empty() and tries < 200:
		phase.call("_spawn_one")
		tries += 1
	var foes := root.get_tree().get_nodes_in_group("shiny")
	_check(foes.size() == 1, "um brilhante nasceu como nó (%d, %d tentativas)" % [foes.size(), tries])
	if foes.size() != 1:
		_finish()
		return
	var e: Node = foes[0]
	var dex := int(e.get("dex"))
	var def: Dictionary = _sw.call("def_of", null, dex, -1)
	_check(bool(e.get("shiny")) and PokemonSprites.has_shiny(dex), "o nó é brilhante e a espécie tem folha")
	_check(e.get_node("Sprite").get("shiny"), "a folha é a brilhante")
	var ratio_hp := float(e.get("max_hp")) / float(def["hp"])
	_check(ratio_hp > 1.99, "vida ao menos ×2 (×%s com a escala do tempo)" % ratio_hp)
	_check(int(e.get("xp_value")) == roundi(float(def["xp"]) * 5.0), "XP ×5 (%s de %s)" % [e.get("xp_value"), def["xp"]])
	# Morte: entra na coleção com a versão normal; o segundo repetido paga 300.
	var coins0 := int(save.call("coins"))
	var new_before := bool(save.call("owns_shiny", dex))
	_check(not new_before, "ainda não tinha o brilhante")
	e.call("hurt", 1.0e9, "teste")
	await physics_frame
	_check(bool(save.call("owns_shiny", dex)) and bool(cfg.call("owns", dex)), "ao morrer o brilhante e a versão normal entram")
	_check(int(save.call("coins")) == coins0, "novo não paga moedas")
	_check(int((save.call("data") as Dictionary)["stats"]["shinies"]) == 1, "conta no stats.shinies")
	_sw.set("force_next", 1)
	tries = 0
	while root.get_tree().get_nodes_in_group("shiny").is_empty() and tries < 200:
		phase.call("_spawn_one")
		tries += 1
	var again: Array = root.get_tree().get_nodes_in_group("shiny")
	if again.size() == 1:
		again[0].set("dex", dex)
		again[0].call("hurt", 1.0e9, "teste")
		await physics_frame
		_check(int(save.call("coins")) == coins0 + 300, "repetido paga 300 moedas (%s)" % (int(save.call("coins")) - coins0))
	else:
		_check(false, "segundo brilhante não nasceu")
	_finish()


func _roll(dex: int) -> bool:
	return bool(_sw.call("roll", dex))


func _finish() -> void:
	_sw.set("force_next", 0)
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SHINY_S3_OK")
		quit()
	_done = true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
