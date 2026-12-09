extends SceneTree

## Efeitos das traits na run (plano 2026-12-09-traits; web traits.js apply, combat.js typeK/shotHome/bounce,
## player.js:438, enemy.js:1005, pickup.js:151). Uso: godot --headless --path . --script res://tools/check_trait_stats.gd
## Confere, com o Charmander na clareira: sem trait nada muda (números neutros); a trait equipada no save entra em
## `_apply_species` (Traits.begin_run) e cada família mexe no número certo: vida +36, dano ×1,20, velocidade ×1,15,
## recarga ×0,86, área ×1,22, experiência ×1,22, redução +10%, crítico +8%, +1 projétil, +1 vaga de ataque/potenciador/
## melhoria, dano de Fogo ×1,32 no Combat.attack_mul (e só no Fogo), dano recebido de Água ×0,68, tiros inimigos ×0,82,
## ticket ×1,20, ficha +12%, escolha dupla +10%, brilhante +0,2/4096, moedas ×1,22, teleguiado nos tiros retos do jogador
## (não no bumerangue) e o Espelho devolve 8% do toque; a vida e o dano sobrevivem ao rebuild_stats (carta, evolução);
## 3 vagas forçadas somam as três.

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


func _equip(ids: Array[String]) -> void:
	var data: Dictionary = root.get_node("SaveGame").call("data")
	data["ptraitOwn"] = {}
	data["ptraitSel"] = {}
	Traits.slots_override = maxi(1, ids.size())
	for i in ids.size():
		Traits.grant(data, 4, ids[i])
		Traits.equip(data, 4, i, ids[i])
	var player: Node = _scene.get_node("Charmander")
	player.call("_apply_species")


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	var combat: Node = root.get_node("Combat")
	# Sem trait: neutro.
	_equip([])
	_check(Traits.ids_run.is_empty() and Traits.atk == 1.0 and Traits.hp == 0.0 and not Traits.has_type_atk, "sem trait devia ser neutro")
	var hp0 := float(player.get("max_hp"))
	var atk0 := float(player.get("atk_mul"))
	var spd0 := float(player.get("spd_mul"))
	var cd0 := float(player.get("cd_mul"))
	var area0 := float(player.get("radius_mul"))
	var xp0 := float(player.get("xp_mul"))
	var dr0 := float(player.get("dmg_reduce"))
	var crit0 := float(player.get("crit_chance"))
	var count0 := int(player.get("count_add"))
	var dmg0 := int(player.get("max_dmg"))
	var buf0 := int(player.get("max_buf"))
	var stat0 := int(player.get("max_stat"))
	var fire0 := float(combat.call("attack_mul", Stats.SPECIAL, "fire"))
	var water0 := float(combat.call("attack_mul", Stats.SPECIAL, "water"))
	var taken0 := _hurt(player, 2) # 2 = Água em Mastery.TYPES
	var director: Node = _scene.get_node("RunDirector")
	var double0 := float(director.call("double_chance"))
	# Uma por uma (cada família no número certo).
	_equip(["hp:4"])
	_check(is_equal_approx(float(player.get("max_hp")), hp0 + 36.0) and is_equal_approx(float(player.get("hp")), hp0 + 36.0), "vida: %s (antes %s)" % [player.get("max_hp"), hp0])
	_equip(["atk:4"])
	_check(is_equal_approx(float(player.get("atk_mul")), atk0 * 1.20), "dano: %s" % player.get("atk_mul"))
	_equip(["spd:4"])
	_check(is_equal_approx(float(player.get("spd_mul")), spd0 * 1.15), "velocidade: %s" % player.get("spd_mul"))
	_equip(["cdr:4"])
	_check(is_equal_approx(float(player.get("cd_mul")), cd0 * 0.86), "recarga: %s" % player.get("cd_mul"))
	_equip(["area:4"])
	_check(is_equal_approx(float(player.get("radius_mul")), area0 * 1.22), "área: %s" % player.get("radius_mul"))
	_equip(["xp:4"])
	_check(is_equal_approx(float(player.get("xp_mul")), xp0 * 1.22), "xp: %s" % player.get("xp_mul"))
	_equip(["dr:4"])
	_check(is_equal_approx(float(player.get("dmg_reduce")), dr0 + 0.10), "redução: %s" % player.get("dmg_reduce"))
	_equip(["crit:4"])
	_check(is_equal_approx(float(player.get("crit_chance")), crit0 + 0.08), "crítico: %s" % player.get("crit_chance"))
	_equip(["shots:4"])
	_check(int(player.get("count_add")) == count0 + 1, "projéteis: %s" % player.get("count_add"))
	_equip(["slotDmg:4"])
	_check(int(player.get("max_dmg")) == dmg0 + 1, "vaga de ataque: %s" % player.get("max_dmg"))
	_equip(["slotBuf:4"])
	_check(int(player.get("max_buf")) == buf0 + 1, "vaga de potenciador: %s" % player.get("max_buf"))
	_equip(["slotStat:4"])
	_check(int(player.get("max_stat")) == stat0 + 1, "vaga de melhoria: %s" % player.get("max_stat"))
	_equip(["typeAtk:fire:4"])
	combat.set("_mul_frame", -1)
	_check(is_equal_approx(float(combat.call("attack_mul", Stats.SPECIAL, "fire")), fire0 * 1.32), "dano de Fogo: %s (antes %s)" % [combat.call("attack_mul", Stats.SPECIAL, "fire"), fire0])
	_check(is_equal_approx(float(combat.call("attack_mul", Stats.SPECIAL, "water")), water0), "dano de Água não devia mudar")
	_equip(["typeDef:water:4"])
	var taken := _hurt(player, 2)
	_check(absf(taken - taken0 * 0.68) < 1.01, "dano recebido de Água: %s (antes %s)" % [taken, taken0])
	_check(absf(_hurt(player, 1) - taken0) < 1.01, "dano de Fogo recebido não devia mudar")
	_equip(["shotSlow:4"])
	_check(is_equal_approx(Traits.shot_mul, 0.82), "tiros inimigos: %s" % Traits.shot_mul)
	var shots: Node = (load("res://scripts/enemy_shots.gd") as Script).new()
	root.add_child(shots)
	shots.call("add", Vector2.ZERO, Vector2.RIGHT, 1.0, Color.WHITE, Stats.NONE)
	_check(is_equal_approx((shots.get("vel") as PackedVector2Array)[0].x, float(shots.get("shot_speed")) * 0.82), "tiro inimigo mais lento")
	shots.queue_free()
	_equip(["tickets:4"])
	_check(is_equal_approx(Traits.ticket_mul, 1.20), "ticket: %s" % Traits.ticket_mul)
	_equip(["tokens:4"])
	_check(is_equal_approx(Traits.tokens, 0.12), "fichas: %s" % Traits.tokens)
	_equip(["double:4"])
	_check(is_equal_approx(float(director.call("double_chance")), minf(1.0, double0 + 0.10)), "escolha dupla: %s" % director.call("double_chance"))
	_equip(["shiny:4"])
	_check(is_equal_approx(Traits.shiny, 0.2 / 4096.0), "brilhante: %s" % Traits.shiny)
	_equip(["coins:4"])
	_check(is_equal_approx(Traits.coin, 1.22), "moedas: %s" % Traits.coin)
	var c1: Dictionary = root.get_node("SaveGame").call("record_run", 600.0, 10, 100, 1, 0)
	Traits.apply_ids([])
	var c0: Dictionary = root.get_node("SaveGame").call("record_run", 600.0, 10, 100, 1, 0)
	_check(int(c1["coins"]) == int(round(float(c0["coins"]) * 1.22)) or absi(int(c1["coins"]) - int(round(float(c0["coins"]) * 1.22))) <= 1, "pagamento com Fortuna: %s vs %s" % [c1["coins"], c0["coins"]])
	# Teleguiado: tiros retos do jogador; bumerangue não.
	_equip(["homing:4"])
	var ss: Node = (load("res://scripts/shot_system.gd") as Script).new()
	_check(is_equal_approx(float(ss.call("_homing_of", {"kind": "projectile"})), 2.2), "teleguiado no tiro reto")
	_check(is_equal_approx(float(ss.call("_homing_of", {"kind": "boomerang"})), 0.0), "bumerangue não devia curvar")
	_check(is_equal_approx(float(ss.call("_homing_of", {"kind": "projectile", "homing": 5.0})), 5.0), "curva própria maior vale")
	ss.free()
	# Espelho: o toque de um inimigo da horda que entra devolve 8%.
	_equip(["reflect:4"])
	_check(is_equal_approx(Traits.reflect, 0.08), "espelho: %s" % Traits.reflect)
	player.set("_hurt_cd", 0.0)
	player.call("hurt", 50.0, "x")
	_check(int(player.get("hit_frame")) == Engine.get_physics_frames(), "hit_frame devia marcar o golpe que entrou")
	# Vida e dano sobrevivem ao rebuild (carta de nível, evolução).
	_equip(["hp:4"])
	player.call("rebuild_stats")
	_check(is_equal_approx(float(player.get("max_hp")), hp0 + 36.0), "vida depois do rebuild: %s" % player.get("max_hp"))
	# Três vagas somam.
	_equip(["atk:4", "atk:3", "hp:2"])
	_check(is_equal_approx(float(player.get("atk_mul")), atk0 * 1.33) and is_equal_approx(float(player.get("max_hp")), hp0 + 16.0), "3 vagas: atk %s vida %s" % [player.get("atk_mul"), player.get("max_hp")])
	Traits.slots_override = 0
	_equip([])
	if _fail == "":
		print("check_trait_stats: OK")
	else:
		push_error(_fail)
	_done = true
	quit(0 if _fail == "" else 1)


## Dano que o Charmander leva de um golpe de 40 de um atacante do tipo `type_a` (índice em Mastery.TYPES).
func _hurt(player: Node, type_a: int) -> float:
	player.set("hp", float(player.get("max_hp")))
	player.set("_hurt_cd", 0.0)
	player.set("down", false)
	var before := float(player.get("hp"))
	player.call("hurt", 40.0, "teste", Stats.NONE, type_a, -1)
	return before - float(player.get("hp"))


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
