extends SceneTree

## Captura de lendários, L2 (plano 2026-12-09-captura-de-lendarios): o caminho na run de verdade (clareira + fenda).
## Casos: (1) vitória com Master Ball: escolha aparece, usar gasta a bola, cena roxa, captura entra na lista, a arena só
## fecha depois e a run volta; no fim, `settle` põe o Zapdos na coleção com IV e `from: "rift"`, ele vira parceiro
## possível; (2) vitória com chance 0: cena de fuga, nada capturado; (3) derrota: sem captura; (4) repetido: guardar a
## Master Ball faz a tirada normal (chance forçada a 100%), a captura pede o IV no fim e `keep_iv` troca; (5) vitória no
## final da região (Caverna Cerúlea, K7; antes, o Difícil): Mewtwo garantido na primeira vez, sorteado depois.
## A captura de lendários só vale liberada (plano kanto, K7): o save do check abre pela chave herdada (`legend_legacy`); a trava
## em si é conferida em check_cerulean_cave_data.
## Uso: godot --headless --path . --script res://tools/check_legend_capture_l2.gd

const LEGEND := 145 # Zapdos: a luta começa depois da cena de entrada (plano 2026-12-11-correcoes-2, item 4)

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 3)
	root.get_node("RunConfig").mode = "easy"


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


## Espera `cond` ficar verdadeira (até `ms`); devolve se ficou.
func _until(cond: Callable, ms := 20000) -> bool:
	var t0 := Time.get_ticks_msec()
	while not bool(cond.call()):
		if Time.get_ticks_msec() - t0 > ms:
			return false
		await process_frame
	return true


func _load() -> void:
	paused = false
	if _scene:
		_scene.free()
		await process_frame
	var cfg: Node = root.get_node("RunConfig")
	cfg.owned = [4] as Array[int]
	cfg.ivs.clear()
	cfg.seen.clear()
	cfg.dex = 4
	(root.get_node("SaveGame").call("data") as Dictionary)["legend_legacy"] = true
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(4)


## Classes com autoload (Rng, Upgrades) só carregam depois do _initialize: nada de nome de classe direto aqui.
func _lc() -> GDScript:
	return load("res://scripts/legend_capture.gd")


func _team() -> Variant:
	return load("res://scripts/ally_team.gd").call("of", self)


func _rift() -> Node:
	return _scene.get_node("RunDirector/Rift")


func _run_node() -> Node:
	return _scene.get_node("RunDirector")


func _bag() -> Node:
	return _scene.get_node("Charmander/ActiveBag")


## Abre a fenda do Zapdos, entra e derruba o lendário (ou deixa o tempo acabar com `lose`).
func _fight(lose := false) -> bool:
	var rift := _rift()
	rift.call("debug_force", LEGEND)
	if not await _until(func() -> bool: return str(rift.call("phase")) == "fight"):
		_check(false, "a luta não começou")
		return false
	var player := _scene.get_node("Charmander")
	player.set("dev_god", true)
	if lose:
		rift.set("_arena_t", 999.0)
	else:
		for body in get_nodes_in_group("legend"):
			body.set("hp", 0.0)
	return true


## Confirma a tela de resultado da cena (Enter) quando ela aceitar; acelera a parte antes do resultado.
func _finish_cine(cap: Node) -> Node:
	var cine: Node = null
	if not await _until(func() -> bool: return cap.call("cine") != null):
		_check(false, "a cena não abriu")
		return null
	cine = cap.call("cine")
	cine.set("_speed", 40.0)
	if not await _until(func() -> bool: return is_instance_valid(cine) and bool(cine.call("can_confirm"))):
		_check(false, "a cena não chegou ao resultado")
		return null
	var ev := InputEventKey.new()
	ev.keycode = KEY_ENTER
	ev.pressed = true
	root.push_input(ev)
	return cine


func _run() -> void:
	await _case_master()
	if _fail == "":
		await _case_fail()
	if _fail == "":
		await _case_loss()
	if _fail == "":
		await _case_dup()
	if _fail == "":
		await _case_final()
	if _scene:
		_scene.free()
	if _fail != "":
		quit(1)
	else:
		print("LEGEND_CAPTURE_L2_OK")
		quit()
	_done = true


func _case_master() -> void:
	await _load()
	var bag := _bag()
	var mi := int(load("res://scripts/active_items.gd").call("index_of", "masterball"))
	bag.call("grant", mi)
	_check(bool(bag.call("has_master")), "Master Ball na bolsa")
	# A tecla não gasta a Master Ball.
	_check(not bool(bag.call("use", (bag.get("slots") as Array).find(mi))) and bool(bag.call("has_master")), "tecla gastou a Master Ball")
	if not await _fight():
		return
	var rift := _rift()
	if not await _until(func() -> bool: return rift.call("capture") != null):
		_check(false, "vitória sem captura")
		return
	var cap: Node = rift.call("capture")
	if not await _until(func() -> bool: return cap.call("prompt") != null):
		_check(false, "sem a escolha da Master Ball")
		return
	_check(str(_run_node().get("state")) == "capture" and paused, "run não parou na escolha")
	var prompt: Node = cap.call("prompt")
	_check(str(prompt.call("title_text")) == "Você venceu Zapdos!", "título da escolha: %s" % str(prompt.call("title_text")))
	await _until(func() -> bool: return bool(prompt.call("ready_to_pick")))
	prompt.call("pick", true)
	var cine: Node = await _finish_cine(cap)
	if cine == null:
		return
	_check(bool(cine.get("_master")) and str(cine.get("_kind")) == "legend", "cena sem a Master Ball")
	_check(bool(cine.get("_success")), "Master Ball não capturou")
	_check(not bool(bag.call("has_master")), "Master Ball não foi gasta")
	_check(str(rift.call("phase")) == "won", "a arena fechou antes da cena")
	if not await _until(func() -> bool: return rift.call("capture") == null):
		_check(false, "a captura não terminou")
		return
	_check(str(_run_node().get("state")) == "playing" and not paused, "run não voltou")
	if not await _until(func() -> bool: return not bool(rift.call("busy"))):
		_check(false, "a fenda não fechou depois da captura")
		return
	var team: Variant = _team()
	_check(team.caught.size() == 1 and team.caught[0].legend and team.caught[0].dex == LEGEND, "captura fora da lista")
	_check(team.allies.is_empty(), "lendário virou companheiro")
	var cfg: Node = root.get_node("RunConfig")
	_check(bool(cfg.call("knows", LEGEND)), "Pokédex não viu o Zapdos")
	# Fim da run.
	var entries: Array = team.call("settle")
	_check(entries.size() == 1 and bool(entries[0]["new"]) and bool(entries[0]["legend"]), "entrada do fim da run")
	_check(bool(cfg.call("owns", LEGEND)), "Zapdos fora da coleção")
	_check(cfg.call("iv_of", LEGEND) == team.caught[0].iv, "IV da coleção diferente do sorteado")
	var owned: Dictionary = (root.get_node("SaveGame").call("data") as Dictionary)["owned"]
	_check(owned.has(str(LEGEND)) and str((owned[str(LEGEND)] as Dictionary).get("from", "")) == "rift", "save sem from rift: %s" % str(owned.get(str(LEGEND))))
	_check((owned[str(LEGEND)] as Dictionary).has("iv"), "save sem IV")
	_check(bool(cfg.call("choose_partner", LEGEND)) and int(cfg.dex) == LEGEND, "Zapdos não vira parceiro")
	cfg.dex = 4


func _case_fail() -> void:
	await _load()
	var d: Dictionary = _lc().call("data")
	var keep := [d["base"], d["cap"]]
	d["base"] = 0.0
	d["cap"] = 0.0
	if not await _fight():
		return
	var rift := _rift()
	if not await _until(func() -> bool: return rift.call("capture") != null):
		_check(false, "vitória sem captura (falha)")
		return
	var cap: Node = rift.call("capture")
	await _frames(3)
	_check(cap.call("prompt") == null, "escolha sem Master Ball")
	var cine: Node = await _finish_cine(cap)
	d["base"] = keep[0]
	d["cap"] = keep[1]
	if cine == null:
		return
	_check(not bool(cine.get("_success")) and int(cine.get("_shakes")) >= 1, "chance 0 capturou")
	_check(str(cine.get("_msg_text")) == "Você venceu, mas Zapdos escapou…", "texto da fuga: %s" % str(cine.get("_msg_text")))
	await _until(func() -> bool: return not bool(rift.call("busy")))
	_check(_team().caught.is_empty(), "fuga entrou na lista")
	_check(str(_run_node().get("state")) == "playing", "run não voltou depois da fuga")


func _case_loss() -> void:
	await _load()
	if not await _fight(true):
		return
	var rift := _rift()
	var saw := false
	var t0 := Time.get_ticks_msec()
	while bool(rift.call("busy")) and Time.get_ticks_msec() - t0 < 15000:
		saw = saw or rift.call("capture") != null
		await process_frame
	_check(not saw, "derrota abriu captura")
	_check(not bool(rift.call("busy")), "a fenda não fechou na derrota")
	_check(_team().caught.is_empty(), "derrota capturou")


func _case_dup() -> void:
	await _load()
	var cfg: Node = root.get_node("RunConfig")
	var mine := PackedInt32Array([1, 1, 1, 1, 1, 1])
	cfg.call("grant", LEGEND, mine)
	var d: Dictionary = _lc().call("data")
	var keep := [d["base"], d["cap"]]
	d["base"] = 1.0
	d["cap"] = 1.0
	var bag := _bag()
	bag.call("grant", int(load("res://scripts/active_items.gd").call("index_of", "masterball")))
	if not await _fight():
		return
	var rift := _rift()
	await _until(func() -> bool: return rift.call("capture") != null)
	var cap: Node = rift.call("capture")
	if not await _until(func() -> bool: return cap.call("prompt") != null):
		_check(false, "sem escolha no repetido")
		return
	var prompt: Node = cap.call("prompt")
	_check(str(prompt.call("sub_text")).begins_with("Você já tem Zapdos"), "texto do repetido: %s" % str(prompt.call("sub_text")))
	await _until(func() -> bool: return bool(prompt.call("ready_to_pick")))
	# Esc = guardar: tirada normal, a bola fica.
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc)
	var cine: Node = await _finish_cine(cap)
	d["base"] = keep[0]
	d["cap"] = keep[1]
	if cine == null:
		return
	_check(not bool(cine.get("_master")), "guardar usou a Master Ball")
	_check(bool(bag.call("has_master")), "guardar gastou a Master Ball")
	_check(str(cine.get("_legend_text")).begins_with("Repetido"), "cena não avisou o repetido")
	await _until(func() -> bool: return not bool(rift.call("busy")))
	var team: Variant = _team()
	var entries: Array = team.call("settle")
	_check(entries.size() == 1 and not bool(entries[0]["new"]) and entries[0]["owned_iv"] == mine, "repetido sem IV a escolher")
	if entries.is_empty():
		return
	_check(cfg.call("iv_of", LEGEND) == mine, "repetido trocou o IV sozinho")
	team.call("keep_iv", entries[0], true)
	_check(cfg.call("iv_of", LEGEND) == team.caught[0].iv, "keep_iv não trocou")


func _case_final() -> void:
	await _load()
	var cfg: Node = root.get_node("RunConfig")
	var m: Variant = _lc().call("final_win", self)
	_check(m != null and m.dex == 150 and m.from == "cave", "final sem Mewtwo na primeira vez")
	var team: Variant = _team()
	var entries: Array = team.call("settle")
	_check(bool(cfg.call("owns", 150)), "Mewtwo fora da coleção")
	var owned: Dictionary = (root.get_node("SaveGame").call("data") as Dictionary)["owned"]
	_check(str((owned["150"] as Dictionary).get("from", "")) == "cave", "Mewtwo sem from cave")
	_check(str(entries[0].get("from", "")) == "cave", "entrada sem origem")
	var d: Dictionary = _lc().call("data")
	var keep := [d["base"], d["cap"]]
	d["base"] = 0.0
	d["cap"] = 0.0
	_check(_lc().call("final_win", self) == null, "Mewtwo repetido com chance 0 capturou")
	d["base"] = keep[0]
	d["cap"] = keep[1]
