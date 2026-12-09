extends SceneTree

## Cartas de nível do Treinador (plano 2026-12-08-cartas-de-nivel, C1 a C3): Oferta extra (4 cartas), Escolha dupla (+ Vínculo Duplo),
## Troca (1 grátis + Tenda + fichas), Veto (golpe vetado não volta) e as fichas de chefe.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_cards_c1.gd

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
	var run: Node = get_first_node_in_group("run")
	# Os 4 ids da Tenda do Treinador existem e custam o do web (trainer.js cost).
	var tids: Array = up.call("ids", "trainer")
	for id in ["cards4", "double", "reroll", "ban"]:
		_check(tids.has(id), "a Tenda do Treinador tem %s" % id)
	# Sem melhorias: 3 cartas, sem escolha dupla, 1 troca grátis, 0 vetos.
	_check(int(run.call("rerolls_left")) == 1 and int(run.call("bans_left")) == 0, "sem melhorias: 1 troca, 0 vetos")
	var n4 := 0
	var nd := 0
	for k in 100:
		var c: Array = run.call("_roll_cards", true)
		if c.size() == 4:
			n4 += 1
		if bool(run.get("_second_due")):
			nd += 1
	_check(n4 == 0 and nd == 0, "sem melhorias: nunca 4 cartas nem escolha dupla (%d, %d)" % [n4, nd])
	# Tudo no máximo: 70% de 4 cartas, 40% de escolha dupla, 1+5 trocas, 3 vetos.
	((save.call("data") as Dictionary)["tupg"] as Dictionary).merge({"cards4": 5, "double": 5, "reroll": 5, "ban": 3}, true)
	player.call("_apply_species")
	_check(is_equal_approx(float((player.get("perks") as RefCounted).get("cards4")), 0.70), "Oferta extra 5 = 70%")
	_check(is_equal_approx(run.call("double_chance"), 0.40), "Escolha dupla 5 = 40%% (%s)" % run.call("double_chance"))
	n4 = 0
	nd = 0
	var total := 600
	for k in total:
		var c: Array = run.call("_roll_cards", true)
		if c.size() == 4:
			n4 += 1
		if bool(run.get("_second_due")):
			nd += 1
	_check(absf(float(n4) / total - 0.70) < 0.07, "4 cartas em ~70%% (%d de %d)" % [n4, total])
	_check(absf(float(nd) / total - 0.40) < 0.07, "escolha dupla em ~40%% (%d de %d)" % [nd, total])
	# Vínculo Duplo dos companheiros soma à chance.
	(player.get("bonus") as RefCounted).set("double_pick", 0.10)
	_check(is_equal_approx(run.call("double_chance"), 0.50), "Vínculo Duplo soma (%s)" % run.call("double_chance"))
	(player.get("bonus") as RefCounted).set("double_pick", 0.0)
	_check(int(run.call("rerolls_left")) == 6 and int(run.call("bans_left")) == 3, "trocas 6 e vetos 3 (%d, %d)" % [run.call("rerolls_left"), run.call("bans_left")])
	# Subir de nível abre a oferta; trocar gasta uma troca; a escolha dupla é sorteada de novo.
	run.set("pending_levels", 1)
	run.call("request_level_up")
	_check(bool(run.get("_offering")), "a oferta abriu")
	var cards: Array = run.call("_roll_cards", true)
	var again: Array = run.call("reroll_cards")
	_check(again.size() >= 3 and int(run.call("rerolls_left")) == 5, "trocar refaz as cartas e gasta 1 (%d, %d)" % [again.size(), run.call("rerolls_left")])
	# Veto: tira a carta e o golpe vetado não volta mais na run.
	var target := -1
	for i in cards.size():
		if str((cards[i] as Dictionary).get("kind", "")) in ["new", "up"]:
			target = i
	if target < 0:
		for k in 40:
			cards = run.call("_roll_cards", true)
			for i in cards.size():
				if str((cards[i] as Dictionary).get("kind", "")) in ["new", "up"]:
					target = i
			if target >= 0:
				break
	_check(target >= 0, "há carta de golpe para vetar")
	if target >= 0:
		var vid := str((cards[target] as Dictionary)["id"])
		var left: Array = run.call("ban_card", cards, target)
		_check(left.size() == cards.size() - 1 and int(run.call("bans_left")) == 2, "veto tira a carta e gasta 1")
		_check((run.get("banned") as Dictionary).has(vid), "o id vetado fica registrado")
		var back := 0
		for k in 150:
			for c: Dictionary in run.call("_roll_cards", true):
				if str(c.get("id", "")) == vid and str(c.get("kind", "")) in ["new", "up", "evo"]:
					back += 1
		_check(back == 0, "o golpe vetado não volta (%d vezes)" % back)
	# Sem carta sobrando, o veto não faz nada.
	var one: Array = [cards[0]]
	_check((run.call("ban_card", one, 0) as Array).size() == 1 and int(run.call("bans_left")) == 2, "com 1 carta o veto não age")
	# Escolha dupla: a 2ª oferta vem nova, não sorteia outra escolha dupla e não encadeia.
	run.set("_second_due", true)
	_check(bool(run.call("needs_second")), "escolha dupla pendente")
	var second: Array = run.call("begin_second")
	_check(second.size() >= 3 and not bool(run.call("needs_second")) and bool(run.get("_second_pick")), "2ª oferta vem, sem outra escolha dupla")
	_check((run.call("begin_second") as Array).is_empty(), "não encadeia a terceira")
	# Fichas de chefe: verde = +1 troca, vermelha = +1 veto; a ficha no mundo é pega pelo jogador.
	paused = false # a oferta de nível pausou o jogo; a ficha só é pega com ele correndo
	var r0 := int(run.call("rerolls_left"))
	var b0 := int(run.call("bans_left"))
	var host: Node = get_first_node_in_group("world")
	var wild := load("res://scripts/wild_enemy.gd") as GDScript
	wild.call("drop_item", host, "rrTok", (player as Node2D).global_position)
	wild.call("drop_item", host, "banTok", (player as Node2D).global_position)
	for k in 6:
		await physics_frame
	await process_frame
	_check(int(run.call("rerolls_left")) == r0 + 1 and int(run.call("bans_left")) == b0 + 1, "as fichas somam 1 troca e 1 veto (%d→%d, %d→%d)" % [r0, run.call("rerolls_left"), b0, run.call("bans_left")])
	run.call("finish_card")
	paused = false
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("CARDS_C1_OK")
		quit(0)
	_done = true
