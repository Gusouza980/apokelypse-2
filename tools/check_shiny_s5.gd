extends SceneTree

## Jogar com o brilhante (plano 2026-12-08-shinies, S5): com `partnerShiny` ligado o jogador usa a folha brilhante e vida, ataque físico/especial e velocidade ×1,15
## (defesas iguais); desligado, tudo normal. Stats.play_stats leva o fator.
## Uso: godot --headless --path . --script res://tools/check_shiny_s5.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false
var _normal := {}


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		var save: Node = root.get_node("SaveGame")
		save.call("use_memory_defaults")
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
	var cfg: Node = root.get_node("RunConfig")
	_normal = {"hp": float(player.get("base_hp")), "spd": float(player.get("speed_base"))}
	_check(not bool(player.get_node("Sprite").get("shiny")), "sem brilhante a folha é a normal")
	# Liga o brilhante do Charmander (dex 4) e reaplica a espécie.
	save.call("grant_shiny", 4, "test")
	save.call("set_partner_shiny", true)
	_check(bool(save.call("partner_shiny")), "o parceiro está com o brilhante ligado")
	player.call("_apply_species")
	var sprite: Node = player.get_node("Sprite")
	_check(bool(sprite.get("shiny")), "a folha é a brilhante")
	_check(player.has_node("ShinySparkles") and not player.has_node("ShinyAura"), "brilhos saem do Pokémon do jogador, sem o halo do selvagem")
	var hp := float(player.get("base_hp"))
	var spd := float(player.get("speed_base"))
	_check(absf(hp / float(_normal["hp"]) - 1.15) < 0.01, "vida ×1,15 (%s → %s)" % [_normal["hp"], hp])
	_check(absf(spd / float(_normal["spd"]) - 1.15) < 0.01, "velocidade ×1,15 (%s → %s)" % [_normal["spd"], spd])
	# play_stats: pa, sa e atk ×1,15, defesas iguais.
	var mon: Dictionary = Stats.mon_of(4)
	var iv := Ivs.neutral()
	var a: Dictionary = Stats.play_stats(mon, iv)
	var b: Dictionary = Stats.play_stats(mon, iv, 1.15)
	_check(absf(float(b["pa"]) / float(a["pa"]) - 1.15) < 0.02 and absf(float(b["sa"]) / float(a["sa"]) - 1.15) < 0.02, "ataques ×1,15")
	_check(float(b["df"]) == float(a["df"]) and float(b["sd"]) == float(a["sd"]), "defesas iguais")
	# Desliga: volta ao normal.
	save.call("set_partner_shiny", false)
	player.call("_apply_species")
	_check(not bool(sprite.get("shiny")) and absf(float(player.get("base_hp")) - float(_normal["hp"])) < 0.5, "desligado volta ao normal")
	await physics_frame
	_check(not player.has_node("ShinySparkles"), "e os brilhos somem")
	# Parceiro sem o brilhante da forma não usa (mesmo com o botão ligado antes).
	save.call("set_partner_shiny", true)
	cfg.call("grant", 25)
	cfg.call("choose_partner", 25)
	_check(not bool(save.call("partner_shiny")), "parceiro sem o brilhante não usa")
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SHINY_S5_OK")
		quit()
	_done = true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
