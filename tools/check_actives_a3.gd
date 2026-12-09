extends SceneTree

## Itens ativos, drops e coleta (plano 2026-12-08-itens, A3). Só memória.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_actives_a3.gd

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


func _actives() -> Array[Node]:
	var out: Array[Node] = []
	for n in get_nodes_in_group("pickup"):
		if str(n.get("kind")) == "active" and not n.is_queued_for_deletion():
			out.append(n)
	return out


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node2D = _scene.get_node("Charmander")
	var bag: Node = player.get_node("ActiveBag")
	var up: Node = root.get_node("Upgrades")
	var WE: GDScript = load("res://scripts/wild_enemy.gd")
	# Quantidade: legendário 70% (25% de dois), sem melhoria; mesma seed, mesma sequência.
	var far := Vector2(6000, 6000)
	var total := 0
	var zero := 0
	var rounds := 400
	for k in rounds:
		var n: int = WE.call("drop_actives", _scene, "legend", far)
		total += n
		if n == 0:
			zero += 1
	var frac := float(rounds - zero) / rounds
	_check(absf(frac - 0.70) < 0.07, "legend dá item em %.2f das mortes (esperado 0,70)" % frac)
	_check(_actives().size() == total, "um pickup por item (%d de %d)" % [_actives().size(), total])
	# Todos são itens do port, e a raridade segue os pesos (épico = Doce Raro, 25 de 330 de peso com as 4 pedras do clima).
	var epic := 0
	for p in _actives():
		var v := int(p.get("value"))
		_check(v >= 0 and v < ActiveItems.ids.size(), "item válido")
		if ActiveItems.ids[v] == "rarecandy":
			epic += 1
	var frac_epic := float(epic) / maxf(1.0, float(total))
	_check(absf(frac_epic - 25.0 / 330.0) < 0.06, "épico em %.2f dos itens" % frac_epic)
	for p in _actives():
		p.queue_free()
	await physics_frame
	# Faro de tesouro: com 1,6 a chance de chefe (0,55) sobe a 0,88.
	up.set("run_item_luck", 1.6)
	var got := 0
	for k in rounds:
		if int(WE.call("drop_actives", _scene, "boss", far)) > 0:
			got += 1
	_check(absf(float(got) / rounds - 0.88) < 0.07, "chefe com Faro: %.2f (esperado 0,88)" % (float(got) / rounds))
	up.set("run_item_luck", 1.0)
	for p in _actives():
		p.queue_free()
	await physics_frame
	# Coleta: o pickup perto do jogador entra no primeiro espaço livre.
	var potion := ActiveItems.index_of("potion")
	WE.call("drop_active", _scene, potion, player.global_position + Vector2(4, 0))
	for k in 6:
		await physics_frame
	_check((bag.get("slots") as Array)[0] == potion, "o item entrou na bolsa")
	_check(_actives().is_empty(), "o pickup sumiu")
	# Bolsa cheia: o terceiro pickup fica pendente e pede a troca; o pickup some.
	bag.call("grant", ActiveItems.index_of("flash"))
	bag.call("grant", ActiveItems.index_of("shield"))
	var asked := [-9]
	bag.connect("swap_requested", func(it: int) -> void: asked[0] = it)
	WE.call("drop_active", _scene, ActiveItems.index_of("vacuum"), player.global_position + Vector2(4, 0))
	for k in 6:
		await physics_frame
	_check(asked[0] == ActiveItems.index_of("vacuum"), "bolsa cheia pede a troca")
	_check(not bool(bag.call("has_item", ActiveItems.index_of("vacuum"))), "ainda não entrou")
	bag.call("swap_pick", 2)
	_check((bag.get("slots") as Array)[2] == ActiveItems.index_of("vacuum"), "a troca coloca o novo no espaço escolhido")
	# Dois itens no mesmo quadro com a bolsa cheia: o segundo espera o primeiro (fila), nenhum some.
	var order: Array[int] = []
	bag.connect("swap_requested", func(it: int) -> void: order.append(it))
	bag.call("offer", ActiveItems.index_of("lure"))
	bag.call("offer", ActiveItems.index_of("xspeed"))
	_check(order == [ActiveItems.index_of("lure")], "só o primeiro pede a troca")
	bag.call("swap_pick", -1)
	_check(order == [ActiveItems.index_of("lure"), ActiveItems.index_of("xspeed")], "o segundo pede depois do primeiro")
	bag.call("swap_pick", 0)
	_check((bag.get("slots") as Array)[0] == ActiveItems.index_of("xspeed"), "o segundo entra onde escolhi")
	_done = true
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("ACTIVES_A3_OK")
		quit(0)
