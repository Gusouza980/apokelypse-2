extends SceneTree

## Ataques dos lendários na luta de verdade (plano 2026-12-10-ataques-dos-lendarios): abre a fenda do lendário, espera a
## luta e confere que o cérebro novo está ligado, que só saem ataques da fase atual e que, liberando as fases, saem os
## outros. O jogador fica invulnerável (dev_god) para o check não depender de esquiva.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_legend_fight.gd [-- dex]

var _fail := ""
var _scene: Node
var _started := false
var _done := false
var _dex := 144


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 3)
	root.get_node("RunConfig").mode = "easy"
	for a in OS.get_cmdline_user_args():
		if a.is_valid_int():
			_dex = int(a)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _until(cond: Callable, ms := 30000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > ms:
			return false
		await process_frame
	return true


func _run() -> void:
	var cfg := root.get_node("RunConfig")
	cfg.owned = [4] as Array[int]
	cfg.dex = 4
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(4)
	var rift := _scene.get_node("RunDirector/Rift")
	rift.call("debug_force", _dex)
	# As cenas de entrada (Zapdos, Moltres, Mew, Articuno) correm sozinhas: o check as encerra pelo sinal `finished`.
	await _until(func() -> bool: return str(rift.call("phase")) != "" and rift.get("_intro") != null or str(rift.call("phase")) == "fight", 8000)
	if str(rift.call("phase")) == "intro" and rift.get("_intro") != null:
		rift.call("_on_mew_intro", (rift.get("_intro") as Node).get("_end_at") if false else Vector2.INF)
	if not await _until(func() -> bool: return str(rift.call("phase")) == "fight"):
		_check(false, "a luta não começou")
		return _end()
	_scene.get_node("Charmander").set("dev_god", true)
	await _frames(3)
	var body: Node = null
	for b in get_nodes_in_group("legend"):
		body = b
	_check(body != null, "sem lendário")
	if body == null:
		return _end()
	var brain: Node = body.get_node_or_null("Brain")
	_check(brain != null and brain.get_script().resource_path.ends_with("legend_brain.gd"), "o cérebro novo não está ligado")
	if brain == null:
		return _end()
	body.set("max_hp", 1.0e9)
	body.set("hp", 1.0e9) # o jogador (dev_god) também ataca: o lendário não pode morrer no meio do check
	var seen := {}
	# Fase 1: só os 2 primeiros ataques.
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 25000 and (brain.get("fired") as Dictionary).size() < 2:
		rift.set("_arena_t", 0.0) # a simulação rápida gastaria o tempo da arena
		await process_frame
	var fired1: Dictionary = (brain.get("fired") as Dictionary).duplicate()
	var allowed1: Array = []
	for a in brain.call("available"):
		allowed1.append(str(a["id"]))
	_check(allowed1.size() == 2, "fase 1 liberou %d" % allowed1.size())
	for id in fired1:
		_check(allowed1.has(id), "ataque fora da fase 1: %s" % id)
		seen[id] = true
	# Fase 3: liberou tudo.
	body.set("legend_phase", 3)
	body.set("legend_lock", 0.0)
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 40000 and (brain.get("fired") as Dictionary).size() < 6:
		rift.set("_arena_t", 0.0)
		await process_frame
	var fired3: Dictionary = brain.get("fired")
	_check(fired3.size() >= 5, "poucos ataques na fase 3: %s" % str(fired3.keys()))
	var hz: Node = brain.get("hazards")
	for q in int(hz.get("count")):
		print("  perigo k=", hz.get("kind")[q], " t=", hz.get("t")[q], " tele=", hz.get("tele")[q], " act=", hz.get("act")[q], " pos=", hz.get("pos")[q], " proc=", hz.is_processing(), hz.is_physics_processing(), hz.can_process())
	print("ATAQUES ", fired3, " busy=", brain.get("_busy"), " perigos=", (brain.get("hazards") as Node).get("count"), " eventos=", int((brain.get("_ctx") as RefCounted).get("tl").get("left")), " rest=", brain.get("_rest"), " fase=", body.get("legend_phase"), " lock=", body.get("legend_lock"))
	_end()


func _end() -> void:
	print("LEGEND_FIGHT_OK" if _fail == "" else "LEGEND_FIGHT_FALHOU " + _fail)
	_done = true
	quit(0 if _fail == "" else 1)
