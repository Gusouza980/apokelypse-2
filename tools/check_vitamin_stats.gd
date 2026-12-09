extends SceneTree

## Vitaminas nos atributos do parceiro (plano 2026-12-09-naturezas-e-vitaminas).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_vitamin_stats.gd
## Confere: tabela (6 vitaminas, 3 de identidade, teto 10, valores rebalanceados > web); Mais PS +10 de vida máxima e cura
## 10; Proteína +5% no Ataque do combate (só físico), Cálcio no especial; Ferro/Zinco +10 nas defesas (guard menor);
## Carbos +4% de velocidade; tudo sobrevive ao rebuild_stats (carta, companheiro) e à evolução; teto de 10 doses;
## Baga amarga cura 25% e corta o dano 8% (acumula); troca/veto extras somam fichas; sorteio do pular determinístico (mesma
## seed, mesmo par), sem repetir e sem vitamina no teto.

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
	Vitamins.ensure()
	_check(Vitamins.list.size() == 6 and Vitamins.identity.size() == 3 and Vitamins.cap == 10 and Vitamins.pair == 2, "tabela")
	for v: Dictionary in Vitamins.list:
		_check(float(v["amount"]) > float(v["web"]), "%s não ficou maior que o web" % v["id"])
	var player: Node = _scene.get_node("Charmander")
	player.set("dev_god", true)
	var combat: Node = root.get_node("Combat")
	var run: Node = _scene.get_node("RunDirector")
	var atk0: PackedFloat32Array = (combat.get("_species_atk") as PackedFloat32Array).duplicate()
	var guard0: PackedFloat32Array = (player.get("guard") as PackedFloat32Array).duplicate()
	var max0 := float(player.get("max_hp"))
	var spd0 := float(player.get("spd_mul"))
	# Mais PS: +10 de vida máxima e cura os 10.
	player.set("hp", max0 - 30.0)
	_check(bool(player.call("take_vitamin", "hp_up")), "Mais PS")
	_check(is_equal_approx(float(player.get("max_hp")), max0 + 10.0) and is_equal_approx(float(player.get("hp")), max0 - 20.0), "Mais PS: %s / %s" % [player.get("hp"), player.get("max_hp")])
	# Proteína: +5% só no físico.
	player.call("take_vitamin", "protein")
	var atk: PackedFloat32Array = combat.get("_species_atk")
	_check(is_equal_approx(atk[0], atk0[0] * 1.05) and is_equal_approx(atk[1], atk0[1]), "Proteína: %s" % atk)
	player.call("take_vitamin", "calcium")
	player.call("take_vitamin", "calcium")
	atk = combat.get("_species_atk")
	_check(is_equal_approx(atk[1], atk0[1] * 1.10), "Cálcio ×2: %s" % atk[1])
	# Ferro e Zinco: defesa +10 → menos dano.
	var df0 := float((player.call("side_stats") as Dictionary)["df"])
	player.call("take_vitamin", "iron")
	player.call("take_vitamin", "zinc")
	var guard: PackedFloat32Array = player.get("guard")
	_check(is_equal_approx(guard[0], Stats.guard(df0 + 10.0)) and guard[0] < guard0[0] and guard[1] < guard0[1], "Ferro/Zinco: %s" % guard)
	# Carbos: +4% de velocidade.
	player.call("take_vitamin", "carbos")
	_check(is_equal_approx(float(player.get("spd_mul")), spd0 * 1.04), "Carbos: %s" % player.get("spd_mul"))
	# Sobrevive ao rebuild (carta de atributo) e à evolução.
	run.call("_give_stat", player, "atk")
	player.call("rebuild_stats")
	_check(is_equal_approx(float(player.get("max_hp")), max0 + 10.0) and is_equal_approx(float(player.get("spd_mul")) / 1.0, spd0 * 1.04), "rebuild perdeu as vitaminas: %s %s" % [player.get("max_hp"), player.get("spd_mul")])
	run.set("_evo_job", {"dex": 5, "mono": true, "at": 16, "from": 4})
	run.call("_apply_evo_job")
	atk = combat.get("_species_atk")
	# A evolução troca o ataque de base pelo da nova forma (player.js evolveTo); a Proteína segue por cima dele.
	var side5: PackedFloat32Array = player.get("_side_st")
	_check(int(player.get("species")) == 5 and side5[0] > atk0[0] and is_equal_approx(atk[0], side5[0] * 1.05), "evolução perdeu a Proteína: %s" % atk)
	var with_hp := float(player.get("max_hp"))
	var vs: PackedInt32Array = player.get("vit_stacks")
	vs[Vitamins.HP] = 0
	player.set("vit_stacks", vs)
	player.call("rebuild_stats")
	_check(is_equal_approx(with_hp - float(player.get("max_hp")), 10.0), "evolução perdeu o Mais PS: %s vs %s" % [with_hp, player.get("max_hp")])
	vs[Vitamins.HP] = 1
	player.set("vit_stacks", vs)
	player.call("rebuild_stats")
	# Teto: 10 doses.
	for k in 12:
		player.call("take_vitamin", "iron")
	var stacks: PackedInt32Array = player.get("vit_stacks")
	_check(stacks[Vitamins.DF] == 10 and not bool(player.call("take_vitamin", "iron")), "teto do Ferro: %d" % stacks[Vitamins.DF])
	# Pular não oferece o que está no teto; o par é de vitaminas diferentes.
	for k in 40:
		var offer: Array[Dictionary] = Vitamins.roll_skip(stacks, root.get_node("Rng").get("vitamin") as RandomNumberGenerator)
		_check(offer.size() == 2 and str(offer[0]["id"]) != str(offer[1]["id"]), "par: %s" % str(offer))
		for card in offer:
			_check(str(card["id"]) != "iron", "ofereceu Ferro no teto")
	# Mesmo seed, mesmo par.
	var a := RandomNumberGenerator.new()
	var b := RandomNumberGenerator.new()
	a.seed = 77
	b.seed = 77
	var empty := Vitamins.empty()
	for k in 20:
		_check(str(Vitamins.roll_skip(empty, a)) == str(Vitamins.roll_skip(empty, b)), "sorteio não determinístico")
	# Tudo no teto: só as de identidade.
	var full := Vitamins.empty()
	full.fill(10)
	var only: Array[Dictionary] = Vitamins.roll_skip(full, a)
	_check(only.size() == 2 and Vitamins.index_of(str(only[0]["id"])) < 0 and Vitamins.index_of(str(only[1]["id"])) < 0, "no teto só identidade: %s" % str(only))
	# Baga amarga: cura 25% e −8% de dano, acumulando.
	var mul0 := float(player.get("atk_mul"))
	player.set("hp", 10.0)
	player.call("take_vitamin", "bitter")
	_check(is_equal_approx(float(player.get("atk_mul")), mul0 * 0.92) and is_equal_approx(float(player.get("hp")), 10.0 + float(player.get("max_hp")) * 0.25), "Baga amarga: %s %s" % [player.get("atk_mul"), player.get("hp")])
	player.call("take_vitamin", "bitter")
	player.call("rebuild_stats")
	_check(is_equal_approx(float(player.get("atk_mul")), mul0 * 0.92 * 0.92), "2 Bagas: %s" % player.get("atk_mul"))
	# Troca e veto extras (pelo diretor).
	var rr := int(run.call("rerolls_left"))
	var bans := int(run.call("bans_left"))
	run.call("apply_vitamin", {"kind": "vitamin", "id": "rr_tok"})
	run.call("apply_vitamin", {"kind": "vitamin", "id": "ban_tok"})
	_check(int(run.call("rerolls_left")) == rr + 1 and int(run.call("bans_left")) == bans + 1, "fichas extras")
	if _fail == "":
		print("check_vitamin_stats: OK")
	else:
		push_error(_fail)
	_done = true
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
