extends SceneTree

## As 8 evoluções Voadoras (plano 2026-12-04-golpes-voador, T4; web: combat-flying.js).
## Uso: godot --headless --path . --script res://tools/check_flying_t4.gd

const BIG := 100000.0
const K_ORBIT := 8

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _caster: Node
var _combat: Node
var _moves: Dictionary
var _hp := {}
var _a := -1
var _b := -1
var _c := -1
var _d := 0.0
var _e := 0.0
var _steps: Array = [] ## [tique relativo, Callable]
var _queue: Array = []
var _start := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	return _done


func _physics_process(_delta: float) -> bool:
	if _scene == null:
		return false
	_tick += 1
	if _tick < 5:
		return false
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_caster = _player.get("caster")
		_combat = root.get_node("Combat")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_plan()
	_player.set("aim", 0.0)
	if _steps.is_empty():
		if _queue.is_empty() or _fail != "":
			if _fail != "":
				push_error(_fail)
				quit(1)
			else:
				print("FLYING_T4_OK")
				quit()
			_done = true
			return true
		_clear()
		_start = _tick
		_steps = (_queue.pop_front() as Array).duplicate()
	while not _steps.is_empty() and _tick - _start >= int(_steps[0][0]):
		(_steps.pop_front()[1] as Callable).call()
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _area() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _shots() -> Node:
	return (load("res://scripts/shot_system.gd") as GDScript).call("of", self)


func _evo(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["lvl"] = 5
	m["evolved"] = true
	(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
	return m


func _cast(id: String, dmg: float, extra: Dictionary = {}) -> void:
	var m := _evo(id)
	m.merge(extra, true)
	_area().call("cast", m, _player, dmg, Color.WHITE)


func _clear() -> void:
	_player.global_position = Vector2.ZERO
	_player.set("crit_chance", 0.0)
	_area().set("count", 0)
	_area().set("_pend_n", 0)
	_shots().set("count", 0)
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.get("shots").call("clear")
	_hp.clear()


func _put(at: Vector2, stunned := true) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	if stunned:
		_horde.call("stun_for", i, 600.0)
	_hp[h] = BIG
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _set_hp(h: int, v: float) -> void:
	var hps: PackedFloat64Array = _horde.get("hp")
	hps[_i(h)] = v
	_horde.set("hp", hps)


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return float(_hp[h]) - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else float(_hp[h])


func _plan() -> void:
	_queue = [
		_fling_steps(),
		[[1, _feathers], [10, _feathers_after]],
		[[1, _redash], [12, _redash_after]],
		[[1, _wall], [2, _wall_check], [60, _wall_follow], [200, _wall_gone]],
		[[1, _cross], [40, _cross_after]],
		[[1, _drift], [60, _drift_after]],
		[[1, _split], [20, _split_after]],
		[[1, _reset_kill], [30, _reset_kill_after]],
		[[1, _reset_none], [30, _reset_none_after]],
	]


## A órbita dura pouco: é relançada como numa partida (a cada 20 tiques).
func _fling_steps() -> Array:
	var steps: Array = [[1, _fling]]
	for t in range(20, 200, 20):
		steps.append([t, _keep])
		if t == 80:
			steps.append([85, _fling_before])
		if t == 80:
			steps.append([96, _fling_after])
	steps.append([200, _fling_back])
	steps.sort_custom(func(x: Array, y: Array) -> bool: return int(x[0]) < int(y[0]))
	return steps


func _keep() -> void:
	_cast("gust", 5.0)


## Rajada: nada antes de 1,5 s; depois um orbe sai e o lugar fica vazio por 1,5 s.
func _fling() -> void:
	_a = _put(Vector2(220, 0))
	_cast("gust", 5.0)


func _fling_before() -> void:
	_check(int(_shots().get("count")) == 0, "o redemoinho saiu antes de 1,5 s")


func _fling_after() -> void:
	_check(int(_shots().get("count")) >= 1 or _lost(_a) > 0.0, "nenhum redemoinho saiu aos 1,5 s")
	var gone := 0
	for o in 4:
		if bool(_area().call("orb_gone", 0, o)):
			gone += 1
	_check(gone == 1, "um lugar da órbita devia estar vazio: %d" % gone)


func _fling_back() -> void:
	_check(_lost(_a) > 0.0, "o redemoinho solto não acertou o alvo a 220 px")


## Asa: cada batida solta 3 penas que atravessam 1.
func _feathers() -> void:
	_cast("wing-attack", 50.0)
	var n := int(_shots().get("count"))
	var pierce: PackedInt32Array = _shots().get("pierce")
	var dmg: PackedFloat32Array = _shots().get("dmg")
	_check(n == 3 and pierce[0] == 1 and absf(dmg[0] - 20.0) < 0.01, "3 penas com 40%% do dano e perfuração 1: %d, %s" % [n, dmg[0] if n > 0 else 0.0])


func _feathers_after() -> void:
	_check(int(_shots().get("count")) == 6, "a segunda batida solta mais 3: %d" % int(_shots().get("count")))


## Ás dos Ares: segunda investida no mais próximo.
func _redash() -> void:
	_b = _put(Vector2(120, 80))
	_cast("aerial-ace", 50.0, {"knock": 0})
	_d = _lost(_b)


func _redash_after() -> void:
	_check(_d == 0.0, "a primeira investida é na mira")
	_check(_lost(_b) > 0.0, "a segunda investida não feriu o alvo")
	_check(_player.global_position.y > 20.0, "não investiu de novo no mais próximo: %s" % _player.global_position)


## Remoinho: muro por 2,5 s, apaga tiros, afasta quem encosta e segue o dono.
func _wall() -> void:
	_a = _put(Vector2(30, 0))
	_cast("whirlwind", 1.0, {"knock": 0, "deflect": 0})
	_horde.get("shots").call("add", Vector2(0, 55), Vector2.RIGHT, 1.0, Color.WHITE, -1)


func _wall_check() -> void:
	_check(int(_horde.get("shots").get("count")) == 0, "o muro de vento não apagou o tiro")


func _wall_follow() -> void:
	var r := float(_moves["whirlwind"]["radius"]) * 1.25
	var edge := maxf(48.0, r * 0.55) + 14.0
	var d := _at(_a).distance_to(_player.global_position)
	_check(d >= edge, "o muro não afastou quem encostou: %.1f < %.1f" % [d, edge])
	_player.global_position = Vector2(0, 300)
	_horde.get("shots").call("add", Vector2(0, 350), Vector2.RIGHT, 1.0, Color.WHITE, -1)


func _wall_gone() -> void:
	_check(int(_area().get("count")) == 0, "o muro devia acabar em 2,5 s")


func _at(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]


## Corte Aéreo: duas lâminas no mesmo alvo estouram um X que fere o vizinho.
func _cross() -> void:
	_shots().set("cross_cuts", 0)
	_a = _put(Vector2(80, 0))
	_b = _put(Vector2(80, 38))
	var m := _evo("air-slash")
	m["count"] = 2
	m["spread"] = 0.0
	m["homing"] = 0.0
	m["flinch"] = 0.0
	_shots().call("fire", m, Vector2.ZERO, 0.0, 100.0, Color.WHITE, 0)


func _cross_after() -> void:
	_check(int(_shots().get("cross_cuts")) == 1, "o corte em X devia estourar uma vez: %d" % int(_shots().get("cross_cuts")))
	var main := _lost(_a)
	var side := _lost(_b)
	_check(side > 0.0 and absf(side - main * 0.5 * 0.6) <= 2.0, "o vizinho leva 60%% de uma lâmina: %.0f contra %.0f no alvo" % [side, main])


## Furacão: o olho anda atrás do inimigo.
func _drift() -> void:
	_a = _put(Vector2(120, 0))
	_cast("hurricane", 1.0, {"pull": 0})
	_player.global_position = Vector2.ZERO
	var at: PackedVector2Array = _area().get("at")
	at[0] = Vector2(0, 0)
	_area().set("at", at)


func _drift_after() -> void:
	var x := (_area().get("at") as PackedVector2Array)[0].x
	_check(x > 55.0 and x < 75.0, "o furacão devia andar 70 px/s: %.1f em 59 tiques" % x)


## Cortador de Ar: a lâmina que critica vira três (ela e duas), uma geração só.
func _split() -> void:
	_shots().set("crit_splits", 0)
	_a = _put(Vector2(70, 0))
	var m := _evo("air-cutter")
	m["count"] = 1
	m["arc"] = 0.0
	m["crit"] = 1.0
	m["speed"] = 380.0
	_shots().call("fire", m, Vector2.ZERO, 0.0, 10.0, Color.WHITE, 0)
	_b = _put(Vector2(120, 30))


func _split_after() -> void:
	var n := int(_shots().get("crit_splits"))
	_check(n >= 1 and n <= 2, "só a lâmina original se parte (uma por acerto crítico dela): %d" % n)


## Pássaro Bravo: matou, a recarga que falta cai pela metade.
func _reset_kill() -> void:
	_a = _put(Vector2(80, 0))
	_set_hp(_a, 5.0)
	_player.set("hp", 200.0)
	_player.get("caster").get("generic_cd")["brave-bird"] = 100.0
	_cast("brave-bird", 100.0, {"recoil": 0})


func _reset_kill_after() -> void:
	var left := float(_player.get("caster").get("generic_cd").get("brave-bird", -1.0))
	_check(left > 45.0 and left <= 50.0, "com morte a recarga cai pela metade: %.1f" % left)


func _reset_none() -> void:
	_player.get("caster").get("generic_cd")["brave-bird"] = 100.0
	_cast("brave-bird", 100.0, {"recoil": 0})


func _reset_none_after() -> void:
	var left := float(_player.get("caster").get("generic_cd").get("brave-bird", -1.0))
	_check(left > 95.0, "sem morte a recarga não muda: %.1f" % left)
