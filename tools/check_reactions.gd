extends SceneTree

## Reações com companheiros e Barra de Sintonia (plano 2026-12-14-reacoes-implementacao).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_reactions.gd

var _fails := 0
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


func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		push_error("FALHOU: " + what)


func _frames(n: int) -> void:
	for k in n:
		await physics_frame


func _run() -> void:
	await _frames(5)
	var R: GDScript = load("res://scripts/reactions.gd")
	var combat: Node = root.get_node("Combat")

	# Tabela: 18 tipos cobertos, 15 pares de famílias com reação própria, Normal = Impacto.
	var data: Dictionary = R.call("data")
	var covered := 0
	for f: Dictionary in data["families"]:
		covered += (f["types"] as Array).size()
	_check(covered == 17, "17 tipos em famílias (mais Normal): %d" % covered)
	var ids := {}
	var families: Array = data["families"]
	for a in families.size():
		for b in range(a + 1, families.size()):
			var info: Dictionary = R.call("pair_info", families[a]["types"][0], families[b]["types"][0])
			_check(not info.is_empty(), "par sem reação: %s + %s" % [families[a]["id"], families[b]["id"]])
			ids[info.get("id", "")] = true
	_check(ids.size() == 15, "15 reações distintas: %d" % ids.size())
	_check((R.call("pair_info", "fire", "poison") as Dictionary).is_empty(), "mesma família não reage")
	_check((R.call("pair_info", "normal", "water") as Dictionary).get("id", "") == "impacto", "Normal detona")
	var shaped := 0
	for s: Dictionary in data["combo"]["shapes"]:
		shaped += (s["types"] as Array).size()
	_check(shaped == 18, "18 tipos com forma de golpe combinado: %d" % shaped)

	# Sem companheiro, o acerto não paga nada.
	_check(combat.get("reactions") == null, "sem companheiro não há sistema ligado")
	var world := get_first_node_in_group("world")
	for name_ in ["FaseFacil"]:
		var node := world.get_node_or_null(name_)
		if node:
			node.queue_free()
	var run := get_first_node_in_group("run")
	run.set("state", "stress")
	var player: Node2D = get_first_node_in_group("player")
	player.set("dev_god", true)
	var TeamScript: GDScript = load("res://scripts/ally_team.gd")
	var team: Node = TeamScript.call("of", self)
	var ivs: PackedInt32Array = load("res://scripts/ivs.gd").call("neutral")
	team.call("adopt", 7, ivs, 1)
	await _frames(2)
	var sys: Node = combat.get("reactions")
	_check(sys != null, "com companheiro o sistema liga")
	team.call("adopt", 1, ivs, 1)
	await _frames(2)

	# Os companheiros não lutam durante os testes diretos.
	var allies: Array = team.get("allies")
	for a: Node in allies:
		a.process_mode = Node.PROCESS_MODE_DISABLED
		(a.get("bag").get("moves") as Array).clear()
	(player.get_node("MoveBag").get("moves") as Array).clear()
	await _frames(60)
	var horde: Node = world.get_node("Horda")
	horde.call("clear_all") if horde.has_method("clear_all") else null

	# Os bits de vaga chegam ao kit do companheiro.
	var shift: int = combat.get("KIT_SRC_SHIFT") if combat.get("KIT_SRC_SHIFT") != null else 24
	_check((int(combat.call("kit_of", allies[0])) >> shift) & 3 == 1, "kit do companheiro 1")
	_check((int(combat.call("kit_of", allies[1])) >> shift) & 3 == 2, "kit do companheiro 2")

	var prof := {}
	for t in ["fire", "water", "grass", "normal", "poison"]:
		prof[t] = int(combat.call("profile", {"id": "teste-" + t, "name": "Teste " + t, "type": t, "kind": "shot"}))

	var target := _spawn(horde, player.global_position + Vector2(600, 0))
	await _frames(2)
	var strike := func(kind: String, src: int) -> void:
		combat.set("by_ally", src > 0)
		combat.set("ally_kit", src << shift)
		combat.call("strike", target, 1.0, "t", prof[kind])
		combat.set("by_ally", false)
		combat.set("ally_kit", 0)
	var total := func() -> int:
		var n := 0
		for v in sys.get("fired"):
			n += v
		return n

	strike.call("fire", 0)
	strike.call("water", 0)
	await _frames(2)
	_check(total.call() == 0, "a mesma fonte não reage")
	strike.call("fire", 0)
	strike.call("poison", 1)
	await _frames(2)
	_check(total.call() == 0, "mesma família não reage")
	strike.call("fire", 0)
	strike.call("water", 1)
	await _frames(2)
	_check(sys.get("fired")[1] == 1, "Fogo + Água = Vapor")
	strike.call("fire", 0)
	strike.call("water", 1)
	await _frames(2)
	_check(total.call() == 1, "o inimigo tem intervalo")
	await _frames(300) # as marcas anteriores expiram
	strike.call("fire", 0)
	strike.call("grass", 2)
	await _frames(2)
	_check(sys.get("fired")[9] == 1, "Fogo + Planta = Incêndio")
	await _frames(300) # as marcas anteriores expiram
	strike.call("water", 1)
	strike.call("grass", 2)
	await _frames(2)
	_check(sys.get("fired")[2] == 1, "Água + Planta = Brotação")
	await _frames(300) # as marcas anteriores expiram
	strike.call("water", 1)
	strike.call("normal", 0)
	await _frames(2)
	_check(sys.get("fired")[15] == 1, "Normal = Impacto")

	# Barra: enche, respeita o teto por segundo e cai à metade ao perder um companheiro.
	var meter: float = sys.get("meter")
	_check(meter > 0.0 and meter <= 7.0 * 4.0, "barra encheu: %s" % meter)
	_check(not sys.call("fire_combo"), "golpe não sai sem a barra cheia")

	# Todas as 16 resolvem sem erro, num grupo.
	var group: Array[int] = []
	for k in 12:
		group.append(_spawn(horde, player.global_position + Vector2(300 + k * 12, 40)))
	await _frames(2)
	for id in 16:
		sys.call("_resolve", id, group[id % group.size()], player.global_position + Vector2(320, 40))
		await _frames(2)
	await _frames(120)

	sys.set("meter", 100.0)
	var victim := _spawn(horde, player.global_position + Vector2(120, 0))
	await _frames(2)
	var hp0: float = combat.call("hp_ratio", victim)
	_check(sys.call("fire_combo"), "golpe sai com a barra cheia")
	_check(is_zero_approx(sys.get("meter")), "barra zera")
	await _frames(60)
	_check(not combat.call("is_alive", victim) or float(combat.call("hp_ratio", victim)) < hp0, "golpe combinado fere")

	sys.set("meter", 80.0)
	team.call("release", 1)
	_check(is_equal_approx(sys.get("meter"), 40.0), "trocar deixa metade: %s" % sys.get("meter"))
	team.call("release", 0)
	_check(combat.get("reactions") == null, "sem time o gancho desliga")

	print("REACTIONS_OK" if _fails == 0 else "REACTIONS: %d falhas" % _fails)
	quit(1 if _fails > 0 else 0)
	_done = true


func _spawn(horde: Node, at: Vector2) -> int:
	var i: int = horde.call("spawn", 0, at, 1000.0, 0.0, 0.0)
	return horde.get("handle")[i]
