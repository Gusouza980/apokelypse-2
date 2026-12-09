extends SceneTree

## Itens ativos, lógica (plano 2026-12-08-itens, A2): bolsa, efeitos, Doce Raro, Isca. Só memória.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_actives_a2.gd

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


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node2D = _scene.get_node("Charmander")
	var bag: Node = player.get_node("ActiveBag")
	var up: Node = root.get_node("Upgrades")
	var I := ActiveItems
	# Bolsa: 3 espaços, espaços fixos, cheia pede a troca.
	_check(bag.call("capacity") == 3 and (bag.get("slots") as Array).size() == 3, "3 espaços (%d)" % bag.call("capacity"))
	var potion := I.index_of("potion")
	var shield := I.index_of("shield")
	var flash := I.index_of("flash")
	var vac := I.index_of("vacuum")
	_check(bag.call("grant", potion) and bag.call("grant", shield) and bag.call("grant", flash), "guarda 3")
	_check(bag.call("is_full") and not bag.call("grant", vac), "cheia não guarda")
	var asked := [-9]
	bag.connect("swap_requested", func(it: int) -> void: asked[0] = it)
	_check(not bag.call("offer", vac) and asked[0] == vac, "cheia pede a troca")
	bag.call("swap_pick", 1)
	_check((bag.get("slots") as Array)[1] == vac and (bag.get("slots") as Array)[0] == potion, "troca no espaço 1, os outros ficam")
	(bag.get("slots") as Array)[1] = shield
	# Poção: sem efeito com a vida cheia (não gasta); com dano, cura 50%.
	var max_hp := float(player.get("max_hp"))
	player.set("hp", max_hp)
	_check(not bag.call("use", 0) and (bag.get("slots") as Array)[0] == potion, "poção com vida cheia não gasta")
	player.set("hp", max_hp * 0.2)
	_check(bag.call("use", 0) and (bag.get("slots") as Array)[0] == I.NONE, "poção usada")
	_check(absf(float(player.get("hp")) - max_hp * 0.7) < 0.5, "poção cura 50%% (%.1f)" % float(player.get("hp")))
	# Escudo: invulnerável por 5 s e o hurt não tira vida.
	_check(bag.call("use", 1) and absf(float(player.get("shield_t")) - 5.0) < 0.05, "escudo 5 s")
	var hp_before := float(player.get("hp"))
	player.call("hurt", 50.0, "teste")
	_check(float(player.get("hp")) == hp_before, "escudo bloqueia o golpe")
	for k in 330:
		await physics_frame
	_check(float(player.get("shield_t")) == 0.0, "o escudo acabou")
	# X Velocidade: recarga ×0,6 por 10 s, volta ao normal.
	var cd0 := float(player.get("cd_mul"))
	(bag.get("slots") as Array)[0] = I.index_of("xspeed")
	_check(bag.call("use", 0), "usa X Velocidade")
	_check(absf(float(player.get("cd_mul")) - cd0 * 0.6) < 1e-4, "recarga ×0,6 (%.3f de %.3f)" % [float(player.get("cd_mul")), cd0])
	player.call("rebuild_stats")
	_check(absf(float(player.get("cd_mul")) - cd0 * 0.6) < 1e-4, "sobrevive a rebuild_stats")
	for k in 620:
		await physics_frame
	_check(absf(float(player.get("cd_mul")) - cd0) < 1e-4, "recarga volta (%.3f)" % float(player.get("cd_mul")))
	# Superímã: sem pickup não gasta; com um, marca puxado.
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	await physics_frame
	(bag.get("slots") as Array)[0] = vac
	_check(not bag.call("use", 0), "ímã sem nada no mapa não gasta")
	var WE: GDScript = load("res://scripts/wild_enemy.gd")
	WE.call("drop_coin", _scene, player.global_position + Vector2(900, 0), 3)
	await physics_frame
	_check(bag.call("use", 0), "ímã usa com pickup")
	var coin: Node = get_nodes_in_group("pickup")[0]
	_check(bool(coin.get("pulled")), "o pickup foi puxado")
	# Bomba de Clarão: atordoa a horda visível, não o que está longe.
	var horde: Node = root.get_node("Combat").call("horde")
	var near_h: int = horde.call("spawn", 0, player.global_position + Vector2(200, 0))
	var far_h: int = horde.call("spawn", 0, player.global_position + Vector2(3000, 0))
	await physics_frame
	(bag.get("slots") as Array)[0] = flash
	_check(bag.call("use", 0), "usa o clarão")
	var ni: int = horde.call("index_of", near_h)
	var fi: int = horde.call("index_of", far_h)
	_check(float((horde.get("stun") as PackedFloat64Array)[ni]) >= 3.9, "o próximo ficou atordoado")
	_check(float((horde.get("stun") as PackedFloat64Array)[fi]) == 0.0, "o distante não")
	# Isca: ×4 no atordoamento, +20% de captura, por 60 s.
	(bag.get("slots") as Array)[0] = I.index_of("lure")
	_check(bag.call("use", 0) and bag.call("stun_mul") == 4.0 and absf(bag.call("capture_bonus") - 0.2) < 1e-6, "isca liga")
	# Doce Raro: sobe a raridade do golpe, mantém nível e evolução; o item só gasta ao escolher.
	var mbag: Node = player.get_node("MoveBag")
	mbag.call("level_up", "ember")
	var ember_before: Dictionary = mbag.call("get_move", "ember")
	var dmg0 := float(ember_before["dmg"])
	var lvl0 := int(ember_before["lvl"])
	(bag.get("slots") as Array)[0] = I.index_of("rarecandy")
	var got := [[] as Array[String]]
	bag.connect("candy_requested", func(_s: int, ids: Array[String]) -> void: got[0] = ids)
	_check(bag.call("use", 0) and (bag.get("slots") as Array)[0] == I.index_of("rarecandy"), "o Doce Raro pede o golpe e ainda não gasta")
	_check((got[0] as Array).has("ember"), "ember é elegível")
	_check(bag.call("candy_pick", 0, "ember") and (bag.get("slots") as Array)[0] == I.NONE, "escolha gasta o item")
	var ember: Dictionary = mbag.call("get_move", "ember")
	_check(int(ember["tier"]) == int(ember_before.get("tier", 0)) + 1 and int(ember["lvl"]) == lvl0, "raridade +1, nível igual")
	_check(float(ember["dmg"]) > dmg0, "dano maior (%.1f > %.1f)" % [float(ember["dmg"]), dmg0])
	# Teto: no tier máximo não é elegível.
	for k in 6:
		mbag.call("rank_up", "ember")
	_check(int((mbag.call("get_move", "ember") as Dictionary)["tier"]) == 4, "teto de raridade")
	_check(not mbag.call("rank_up", "ember"), "no teto não sobe")
	_check(not bag.call("rankable_ids").has("ember"), "no teto não é elegível")
	# Bolsa grande: 3 + nível.
	up.set("run_bag_slots", 5)
	_check(bag.call("capacity") == 5 and bag.call("grant", vac) and (bag.get("slots") as Array).size() == 5, "bolsa de 5")
	up.set("run_bag_slots", 3)
	_done = true
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("ACTIVES_A2_OK")
		quit(0)
