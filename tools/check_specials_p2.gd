extends SceneTree

## Altares, fontes e armadilhas (plano 2026-12-08-altares-fontes-armadilhas, P2): poder, cura, estouro e bloqueio.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_specials_p2.gd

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


func _first(group: String, test := "") -> Node2D:
	for n: Node2D in get_nodes_in_group(group):
		if test == "" or n.get(test) == false:
			return n
	return null


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node2D = _scene.get_node("Charmander")
	var obstacles: GDScript = load("res://scripts/obstacles.gd")
	var map: Node = get_first_node_in_group("clearing_map")
	var altars := get_nodes_in_group("altar")
	var springs := get_nodes_in_group("spring")
	var traps := get_nodes_in_group("trap")
	print("peças: %d altares, %d fontes, %d armadilhas; obstáculos %d" % [altars.size(), springs.size(), traps.size(), obstacles.get("count")])
	_check(altars.size() >= 1 and springs.size() >= 1 and traps.size() >= 3, "o mapa tem as três peças")
	# Mapa infinito: as peças carregadas são as dos pedaços em volta do jogador, então o número de baús com cadeado varia.
	var locked := 0
	for c: Node2D in get_nodes_in_group("chest"):
		if int(c.get("kind")) == 1 and not bool(c.get("opened")):
			locked += 1
	_check(int(obstacles.get("count")) == altars.size() + locked, "altares e os %d baús com cadeado são obstáculos (%d)" % [locked, obstacles.get("count")])
	# Sólido: o corpo sai do círculo, o tiro para e o horde/campo contornam.
	var altar: Node2D = altars[0]
	_check(bool(obstacles.call("blocks", altar.global_position, 0.0)), "o altar bloqueia no pé")
	_check(bool(map.call("solid", altar.global_position)), "ClearingMap.solid vê o altar")
	await physics_frame
	_check(int(map.call("shot_block", altar.global_position)) != 0, "o tiro bate no altar")
	var pushed: Vector2 = map.call("push_out", altar.global_position + Vector2(3, 0), 14.0)
	_check(pushed.distance_to(altar.global_position) >= 14.0 + 9.0 - 0.5, "o corpo sai do altar (%.1f)" % pushed.distance_to(altar.global_position))
	# Poder: Fúria dobra o dano, sobrevive a rebuild_stats e acaba.
	var atk0 := float(player.get("atk_mul"))
	var color := int(altar.get("variant"))
	player.global_position = altar.global_position + Vector2(0, 30)
	for k in 4:
		await physics_frame
	_check(bool(altar.get("used")), "tocar acende o poder")
	_check(int(player.get("power")) == color, "o poder é o da cor do altar")
	var sp: GDScript = load("res://scripts/specials.gd")
	var want := atk0 * (sp.get("power_atk") as PackedFloat32Array)[color]
	_check(is_equal_approx(float(player.get("atk_mul")), want), "o multiplicador do poder entra no dano")
	player.call("rebuild_stats")
	_check(is_equal_approx(float(player.get("atk_mul")), want), "subir de nível não apaga o poder")
	_check(absf(float(player.get("power_t")) - float(sp.get("power_time"))) < 0.5, "dura 25 s")
	player.set("power_t", 0.01)
	for k in 3:
		await physics_frame
	_check(int(player.get("power")) == -1 and is_equal_approx(float(player.get("atk_mul")), atk0), "o poder acaba e desfaz")
	# Fonte: cura abaixo da vida máxima e esgota.
	var spring: Node2D = springs[0]
	player.set("hp", float(player.get("max_hp")) * 0.5)
	var hp0 := float(player.get("hp"))
	player.global_position = spring.global_position - Vector2(0, 8)
	for k in 60:
		await physics_frame
	_check(float(player.get("hp")) > hp0 + 1.0, "a fonte cura (%.1f → %.1f)" % [hp0, player.get("hp")])
	_check(float(spring.get("charge")) < 1.0, "a fonte gasta carga")
	# Armadilha: pisar estoura uma vez e machuca o jogador (veneno 10% da vida máxima).
	var trap: Node2D = null
	for t: Node2D in traps:
		if int(t.get("variant")) == 0:
			trap = t
	if trap == null:
		trap = traps[0]
	var kind := int(trap.get("variant"))
	player.set("hp", float(player.get("max_hp")))
	player.set("_hurt_cd", 0.0)
	player.global_position = trap.global_position - Vector2(0, 8)
	for k in 3:
		await physics_frame
	_check(not is_instance_valid(trap) or trap.is_queued_for_deletion(), "a armadilha estourou e saiu")
	if kind == 1:
		_check(float(player.get("slow_t")) > 0.0, "a pegajosa deixa lento")
	else:
		var frac := 0.1 if kind == 0 else 0.2
		_check(float(player.get("hp")) <= float(player.get("max_hp")) * (1.0 - frac) + 0.01, "a armadilha tira %d%% da vida (%.1f)" % [int(frac * 100.0), player.get("hp")])
	# Armadilha disparada por inimigo da horda: veneno nos de perto, uma vez só.
	var trap2: Node2D = null
	for t: Node2D in get_nodes_in_group("trap"):
		if is_instance_valid(t) and not t.is_queued_for_deletion() and int(t.get("variant")) == 0:
			trap2 = t
	if trap2 != null:
		var horde: Node = root.get_node("Combat").call("horde")
		player.global_position = trap2.global_position + Vector2(300, 0)
		var at := trap2.global_position - Vector2(0, 8)
		var hit: int = horde.call("spawn", 0, at)
		var near_ref: int = horde.call("spawn", 0, at + Vector2(40, 0))
		for k in 4:
			await physics_frame
		_check(not is_instance_valid(trap2) or trap2.is_queued_for_deletion(), "um inimigo estoura a armadilha")
		_check(int(root.get_node("Combat").call("poison_stacks", near_ref)) > 0 or not bool(root.get_node("Combat").call("is_alive", near_ref)), "o veneno pega o vizinho")
		_check(hit != -1, "o inimigo existe")
	# Baú com cadeado: fechado bloqueia, aberto libera (tiro, corpo, contador).
	var big: Node2D = null
	for c: Node2D in get_nodes_in_group("chest"):
		if int(c.get("kind")) == 1:
			big = c
	var before := int(obstacles.get("count"))
	var big_at := big.global_position
	_check(bool(obstacles.call("blocks", big_at, 0.0)), "o baú fechado bloqueia")
	big.call("_open")
	for k in 3:
		await physics_frame
	# Com o mapa infinito o jogador anda e os pedaços em volta carregam peças, então a conta total pode mudar no meio:
	# vale que o baú aberto saiu dos obstáculos.
	_check(not bool(obstacles.call("blocks", big_at, 0.0)) and before > 0, "o baú aberto sai da lista")
	_check(not bool(obstacles.call("blocks", big_at, 0.0)), "o baú aberto libera o passo")
	_check(int(map.call("shot_block", big_at)) == 0, "o baú aberto libera o tiro")
	_done = true
	_finish()


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("SPECIALS_P2_OK")
		quit(0)
