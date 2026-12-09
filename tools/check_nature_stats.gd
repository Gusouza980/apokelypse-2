extends SceneTree

## Natureza nos atributos do parceiro e no save (plano 2026-12-09-naturezas-e-vitaminas).
## Uso: godot --headless --path . --script res://tools/check_nature_stats.gd
## Confere: save só na memória (created 0) = neutra e os atributos de antes; com uma conta (created) a natureza do
## Charmander (Cuidadosa: +Def. Esp. −At. Esp.) entra no ataque especial do combate e na defesa especial, antes do IV, igual a
## Stats.play_stats(Natures.apply(...)); a velocidade (Tímida) entra no speed_base; migração: save antigo sem `created` ganha
## um, e a natureza sai igual depois de gravar e ler o JSON (persistência); save do web com `pnat` (Menta) é respeitado.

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
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	var player: Node = _scene.get_node("Charmander")
	var combat: Node = root.get_node("Combat")
	_check(int(data.get("created", -1)) == 0 and Natures.of_dex(4) == "hardy", "save na memória devia ser neutro")
	var plain := Stats.play_stats(Stats.mon_of(4), Ivs.neutral())
	var atk: PackedFloat32Array = combat.get("_species_atk")
	_check(is_equal_approx(atk[1], float(plain["sa"])), "neutra mudou o At. Esp.: %s" % atk[1])
	# Conta com created: Charmander Cuidadosa (+sd −sa).
	data["created"] = 1700000000000
	_check(Natures.of_dex(4) == "careful", "natureza: %s" % Natures.of_dex(4))
	player.call("_apply_species")
	var want := Stats.play_stats(Natures.apply(Stats.mon_of(4), "careful"), Ivs.neutral())
	atk = combat.get("_species_atk")
	_check(is_equal_approx(atk[1], float(want["sa"])) and atk[1] < float(plain["sa"]), "At. Esp. com Cuidadosa: %s (esperado %s)" % [atk[1], want["sa"]])
	_check(is_equal_approx(atk[0], float(want["pa"])), "Ataque não devia mudar")
	var guard: PackedFloat32Array = player.get("guard")
	_check(is_equal_approx(guard[1], Stats.guard(float(want["sd"]))) and guard[1] < Stats.guard(float(plain["sd"])), "Def. Esp. com Cuidadosa: %s" % guard[1])
	# Velocidade: Menta para Tímida (+spd) no save (formato do web).
	data["pnat"] = {"4": ["timid", 1]}
	var spd0 := float(plain["spd"]) * float(root.get_node("RunConfig").call("spd_mul"))
	player.call("_apply_species")
	var timid := Stats.play_stats(Natures.apply(Stats.mon_of(4), "timid"), Ivs.neutral())
	_check(is_equal_approx(float(player.get("speed_base")), float(timid["spd"]) * float(root.get_node("RunConfig").call("spd_mul"))) and float(player.get("speed_base")) > spd0, "velocidade Tímida: %s" % player.get("speed_base"))
	data.erase("pnat")
	# Migração: save antigo sem `created` ganha um (> 0) e a natureza não muda depois de gravar/ler.
	var old := {"v": 3, "coins": 10, "owned": {"4": {"at": 1}, "7": {"at": 2}}, "partner": 4}
	var migrated: Dictionary = save.call("migrate", old)
	_check(int(migrated.get("created", 0)) > 0, "migração devia criar `created`")
	var first := Natures.of_save(migrated, 7)
	var again: Dictionary = save.call("migrate", save.call("_normalize", JSON.parse_string(JSON.stringify(migrated))))
	_check(Natures.of_save(again, 7) == first and int(again["created"]) == int(migrated["created"]), "natureza mudou depois de gravar: %s → %s" % [first, Natures.of_save(again, 7)])
	# Save do web com created e Menta: lido como está.
	var web := {"v": 4, "created": 1700000000000, "owned": {"1": {"at": 1}}, "partner": 1, "pnat": {"1": ["bold", 5]}}
	var web_m: Dictionary = save.call("migrate", web)
	_check(Natures.of_save(web_m, 2) == "bold" and int(web_m["created"]) == 1700000000000, "save do web: %s" % Natures.of_save(web_m, 2))
	data["created"] = 0
	player.call("_apply_species")
	if _fail == "":
		print("check_nature_stats: OK")
	else:
		push_error(_fail)
	_done = true
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
