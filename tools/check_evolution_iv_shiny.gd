extends SceneTree

## Evolução na run mantém o IV e o brilhante (plano 2026-12-09-correcoes-evolucao-fortuna; web player.js evolveTo:
## playStats(next, shinyWanted) com o IV da linha, ivs.js of → rootDex). Charmander com IV 31 em tudo e brilhante
## evolui para Charmeleon: vida, velocidade, ataques e defesas da nova forma saem com o mesmo IV, ×1,15 do brilhante e a
## natureza da linha; folha e brilhos seguem brilhantes; a fração de vida se mantém.
## Uso: godot --headless --path . --script res://tools/check_evolution_iv_shiny.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		root.get_node("RunConfig").set("dex", 4)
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
	var run: Node = _scene.get_node("RunDirector")
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	var iv := Ivs.neutral()
	for i in iv.size():
		iv[i] = Ivs.max_value()
	cfg.call("set_iv", 4, iv)
	save.call("grant_shiny", 4, "test")
	save.call("set_partner_shiny", true)
	player.call("_apply_species")
	_check(bool(player.get_node("Sprite").get("shiny")), "começou com a folha brilhante")
	player.set("hp", float(player.get("max_hp")) * 0.5)
	run.set("_evo_job", {"dex": 5, "mono": true, "at": 16, "from": 4})
	run.call("_apply_evo_job")
	await physics_frame
	var shiny_mul := float(root.get_node("Balance").get("shiny")["stat_mul"])
	var want := Mastery.add_base(Stats.play_stats(Natures.apply(Stats.mon_of(5), Natures.of_dex(4)), iv, shiny_mul))
	var plain := Mastery.add_base(Stats.play_stats(Natures.apply(Stats.mon_of(5), Natures.of_dex(4)), Ivs.neutral(), 1.0))
	var spd_mul := float(cfg.call("spd_mul"))
	_check(int(player.get("species")) == 5, "evoluiu para Charmeleon")
	_check(is_equal_approx(float(player.get("base_hp")), float(want["hp"])) and float(want["hp"]) > float(plain["hp"]),
		"vida com IV e brilhante: %s (esperado %s, sem eles %s)" % [player.get("base_hp"), want["hp"], plain["hp"]])
	_check(is_equal_approx(float(player.get("speed_base")), float(want["spd"]) * spd_mul),
		"velocidade com IV e brilhante: %s (esperado %s)" % [player.get("speed_base"), float(want["spd"]) * spd_mul])
	var side: PackedFloat32Array = player.get("_side_st")
	_check(is_equal_approx(side[0], float(want["pa"])) and is_equal_approx(side[1], float(want["sa"]))
		and is_equal_approx(side[2], float(want["df"])) and is_equal_approx(side[3], float(want["sd"])),
		"ataques e defesas da nova forma: %s (esperado %s)" % [side, want])
	var atk: PackedFloat32Array = root.get_node("Combat").get("_species_atk")
	_check(is_equal_approx(atk[0], float(want["pa"])), "combate com o ataque da nova forma: %s" % atk)
	_check(absf(float(player.get("hp")) / float(player.get("max_hp")) - 0.5) < 0.01, "fração de vida mantida")
	_check(bool(player.get_node("Sprite").get("shiny")) and player.has_node("ShinySparkles"), "folha e brilhos seguem brilhantes")
	# Sem brilhante e com IV neutro, a mesma evolução dá os números da forma comum.
	save.call("set_partner_shiny", false)
	cfg.call("set_iv", 4, Ivs.neutral())
	player.call("_apply_species")
	run.set("_evo_job", {"dex": 5, "mono": true, "at": 16, "from": 4})
	run.call("_apply_evo_job")
	_check(is_equal_approx(float(player.get("base_hp")), float(plain["hp"])), "forma comum: %s (esperado %s)" % [player.get("base_hp"), plain["hp"]])
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("EVOLUTION_IV_SHINY_OK")
		quit()
	_done = true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
