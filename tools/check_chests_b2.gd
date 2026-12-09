extends SceneTree

## Baús do mapa (plano 2026-12-08-baus-e-mapa-do-tesouro, B2–B4): o baú pequeno quebra com golpes e solta o loot, o baú com
## cadeado abre ao ficar perto, a mira ignora os baús e as moedas entram no pagamento.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_chests_b2.gd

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
	var combat: Node = root.get_node("Combat")
	var player: Node2D = _scene.get_node("Charmander")
	var run: Node = get_first_node_in_group("run")
	var chests := get_nodes_in_group("chest")
	_check(chests.size() >= 3, "o mapa tem baús (%d)" % chests.size())
	var small: Node2D = null
	var big: Node2D = null
	for c: Node2D in chests:
		if int(c.get("kind")) == 0 and small == null:
			small = c
		if int(c.get("kind")) == 1 and big == null:
			big = c
	_check(small != null and big != null, "os dois tipos existem")
	# A mira e as contagens não veem o baú pequeno; os golpes o acertam.
	var far := Vector2(40000, 40000)
	player.global_position = small.global_position + Vector2(300, 0)
	_check(int(combat.call("nearest_ref", small.global_position, 20.0)) == -1, "a mira ignora o baú")
	var buf := PackedInt32Array()
	buf.resize(64)
	_check(int(combat.call("each_in_circle", small.global_position, 30.0, buf)) >= 1, "a consulta de golpe acerta o baú")
	_check(int(combat.call("each_in_circle", small.global_position, 30.0, buf, false)) == 0, "a consulta de alvo não o vê")
	# Golpe: dois golpes de 12 quebram (vida 22), e o loot cai.
	var items0 := get_nodes_in_group("world")[0].get_child_count()
	var ref := int(combat.call("ref_of", small))
	_check(ref != -1, "o baú está registrado")
	combat.call("hurt", ref, 12.0, "teste")
	_check(is_instance_valid(small) and not small.is_queued_for_deletion(), "o primeiro golpe não quebra")
	combat.call("hurt", ref, 12.0, "teste")
	await physics_frame
	await physics_frame
	_check(not is_instance_valid(small) or small.is_queued_for_deletion(), "o baú quebrou")
	var host: Node = get_nodes_in_group("world")[0]
	var coins := 0
	var gems := 0
	for n in host.get_children():
		if _k(n) == "coin":
			coins += 1
		if n.get_script() != null and str(n.get_script().resource_path).ends_with("xp_gem.gd"):
			gems += 1
	_check(coins >= 4 and coins <= 7, "4 a 7 moedas (%d)" % coins)
	_check(gems >= 1, "soltou XP")
	# Moedas: pegar soma na run e no pagamento.
	var c0 := int(run.get("pickup_coins"))
	run.call("add_coins", 3)
	_check(int(run.get("pickup_coins")) == c0 + 3, "moeda soma na run")
	var save: Node = root.get_node("SaveGame")
	var pay0: Dictionary = save.call("record_run", 10.0, 1, 0, 0, 0)
	var pay1: Dictionary = save.call("record_run", 10.0, 1, 0, 0, 30)
	_check(int(pay1["coins"]) > int(pay0["coins"]), "as moedas da run entram no pagamento (%s > %s)" % [pay1["coins"], pay0["coins"]])
	# Baú com cadeado: ficar perto 3,5 s abre; sair faz a barra voltar.
	var big_pos := big.global_position
	player.global_position = big_pos + Vector2(0, 20)
	for k in 60:
		await physics_frame
	_check(float(big.get("open_t")) > 0.8 and not bool(big.get("opened")), "a barra enche (%s)" % big.get("open_t"))
	player.global_position = big_pos + Vector2(900, 0)
	for k in 90:
		await physics_frame
	_check(float(big.get("open_t")) == 0.0, "sair zera a barra")
	player.global_position = big_pos + Vector2(0, 20)
	for k in 240:
		await physics_frame
	_check(not is_instance_valid(big) or big.is_queued_for_deletion() or bool(big.get("opened")), "o baú com cadeado abriu")
	var tickets := 0
	for n in host.get_children():
		if _k(n) == "ticket" or _k(n) == "ticket10":
			tickets += 1
	_check(tickets >= 1, "soltou tickets (%d)" % tickets)
	_finish()


func _k(n: Node) -> String:
	var v: Variant = n.get("kind")
	return v if typeof(v) == TYPE_STRING else ""


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> void:
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("CHESTS_B2_OK")
		quit(0)
	_done = true
