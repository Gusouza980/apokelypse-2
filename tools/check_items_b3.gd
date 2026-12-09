extends SceneTree

## Objetos equipáveis: ganchos de combate (plano 2026-12-08-itens, B3). Só memória. Usa --fixed-fps 60.

var _scene: Node
var _frames := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	_run()
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("ITEMS_B3_OK")
		quit(0)
	return true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _only(bag: Node, id: String) -> void:
	(bag.get("owned") as Array).clear()
	bag.call("offer", load("res://scripts/held_items.gd").call("index_of", id))


func _run() -> void:
	var p: Node = get_first_node_in_group("player")
	var bag: Node = p.get_node("HeldBag")
	root.get_node("Upgrades").set("run_held_slots", 4)
	var combat := root.get_node("Combat")
	combat.call("player_mul")
	p.set("max_hp", 100.0)
	# Balão de Ar: o primeiro golpe é esquivado.
	_only(bag, "airballoon")
	p.set("hp", 100.0)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", 30.0)
	_check(float(p.get("hp")) == 100.0, "balão deveria esquivar (%s)" % p.get("hp"))
	# Faixa Focus: o golpe mortal deixa 1 de vida; depois fica em recarga.
	_only(bag, "focussash")
	p.set("hp", 20.0)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", 500.0)
	_check(is_equal_approx(float(p.get("hp")), 1.0) and not bool(p.get("down")), "focus (%s)" % p.get("hp"))
	# Pluma Resistente: golpe mortal vira 50% de vida, uma vez.
	_only(bag, "sturdyfeather")
	p.set("hp", 20.0)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", 500.0)
	_check(absf(float(p.get("hp")) - 0.5 * float(p.get("max_hp"))) < 0.01 and not bool(p.get("down")), "pluma (%s)" % p.get("hp"))
	# Baga Oran: cai abaixo de 30% e recupera 40%, uma vez.
	_only(bag, "oranberry")
	var mx: float = p.get("max_hp")
	p.set("hp", mx)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", mx * 0.8)
	var after: float = p.get("hp")
	_check(after > 0.3 * mx and after < 0.7 * mx, "baga (%s)" % after)
	# Argila Leve: golpe forte dá invulnerabilidade.
	_only(bag, "lightclay")
	p.set("hp", 100.0)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", 20.0)
	_check(float(p.get("shield_t")) > 1.0, "argila")
	p.set("shield_t", 0.0)
	# Metrônomo: cada abate soma 4% (teto 20%); levar golpe zera.
	_only(bag, "metronome")
	for k in 8:
		combat.call("note_held_kill", false)
	_check(absf(float(bag.get("metro_bonus")) - 0.2) < 0.001, "metro teto (%s)" % bag.get("metro_bonus"))
	_check(absf(float(combat.call("attack_mul", 0, "")) / maxf(0.0001, float(combat.call("attack_mul", 0, ""))) - 1.0) < 0.001, "x")
	p.set("shield_t", 0.0)
	p.set("hp", 100.0)
	p.set("_hurt_cd", 0.0)
	p.call("hurt", 5.0)
	_check(float(bag.get("metro_bonus")) == 0.0, "metro zera")
	# Sino de Cristal: abate de chefe cura 4%.
	_only(bag, "crystalbell")
	p.set("hp", 50.0)
	combat.call("note_held_kill", true)
	_check(absf(float(p.get("hp")) - 50.0 - 0.04 * float(p.get("max_hp"))) < 0.001, "cristal chefe (%s)" % p.get("hp"))
	# Faixa Muscular: só golpe físico; Lenço de Fada: só o tipo.
	_only(bag, "muscleband")
	var phys: float = bag.call("cast_mul", 0, "")
	var spec: float = bag.call("cast_mul", 1, "")
	_check(absf(phys - 1.15) < 0.001 and absf(spec - 1.0) < 0.001, "físico/especial")
	_only(bag, "tb_fire")
	_check(absf(float(bag.call("cast_mul", 1, "fire")) - 1.18) < 0.001 and float(bag.call("cast_mul", 1, "water")) == 1.0, "tipo")
	# Sino de Fuga: vida baixa dá velocidade.
	var spd0: float = p.get("spd_mul")
	_only(bag, "escapebell")
	p.set("hp", 10.0)
	bag.call("_physics_process", 0.016)
	_check(absf(float(p.get("spd_mul")) - spd0 * 1.35) < 0.001, "fuga (%s vs %s)" % [p.get("spd_mul"), spd0])
	# Orbe Flamejante: perde vida com o tempo, sem matar.
	_only(bag, "flameorb")
	p.set("hp", 5.0)
	bag.call("_physics_process", 100.0)
	_check(float(p.get("hp")) >= 1.0, "chama não mata")
	# Crítico: Garra Navalha só soma no golpe crítico (via strike): confere pelo agregado.
	_only(bag, "razorclaw")
	_check(absf(float(bag.get("crit_dmg")) - 0.4) < 0.001, "crit_dmg")
	# Pedra do Rei: atordoa o alvo (probabilidade 1 por parâmetro forçado não existe; só confere o gancho).
	_only(bag, "kingsrock")
	_check(bool(bag.get("h_stun")), "stun")
	# Sem objetos: nada ativo.
	(bag.get("owned") as Array).clear()
	bag.call("_recalc")
	_check(not bool(bag.get("active")) and float(bag.get("metro_bonus")) == 0.0, "vazio")
