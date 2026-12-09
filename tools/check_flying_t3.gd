extends SceneTree

## Os 8 golpes Voadores, regras base (plano 2026-12-04-golpes-voador, T3; web: combat-flying.js e combat.js).
## Uso: godot --headless --path . --script res://tools/check_flying_t3.gd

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
				print("FLYING_T3_OK")
				quit()
			_done = true
			return true
		_clear()
		_start = _tick
		_steps = (_queue.pop_front() as Array).duplicate()
	while not _steps.is_empty() and _tick - _start >= int(_steps[0][0]):
		(_steps.pop_front()[1] as Callable).call()
	return false


func _plan() -> void:
	_queue = [
		[[1, _breathe]],
		[[1, _wing], [4, _wing_first], [16, _wing_second]],
		[[1, _aerial]],
		[[1, _brave], [10, _brave_wait], [30, _brave_after]],
		[[1, _brave_low], [30, _brave_low_after]],
		[[1, _whirl]],
		[[1, _flinch_off], [30, _flinch_off_after]],
		[[1, _flinch_on], [30, _flinch_on_after]],
		[[1, _hurricane], [160, _hurricane_before], [172, _hurricane_after]],
		[[1, _cutter]],
	]


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _area() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _shots() -> Node:
	return (load("res://scripts/shot_system.gd") as GDScript).call("of", self)


func _cast(id: String, dmg: float, extra: Dictionary = {}) -> void:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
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


func _breathe() -> void:
	_cast("gust", 5.0)
	var a := _area()
	var kinds: PackedByteArray = PackedByteArray(Array(a.get("kind")))
	var i := -1
	for k in int(a.get("count")):
		i = k
		break
	_check(i >= 0, "a Rajada não abriu a órbita")
	var ages: PackedFloat32Array = a.get("age")
	var base := (a.get("reach") as PackedFloat32Array)[i]
	var got: Array[float] = []
	for t in [0.0, 0.3, 0.6, 0.9, 1.2]:
		ages[i] = t
		a.set("age", ages)
		got.append(float(a.call("orbit_radius", i)) / base)
	_check(absf(got[0] - 1.0) < 0.01 and absf(got[1] - 1.35) < 0.01 and absf(got[2] - 1.0) < 0.01 and absf(got[3] - 0.65) < 0.01 and absf(got[4] - 1.0) < 0.01,
		"a Rajada não respira ±35%% em 1,2 s: %s" % str(got))


func _wing() -> void:
	_a = _put(Vector2(45, 0))
	_cast("wing-attack", 20.0, {"knock": 0})


func _wing_first() -> void:
	_d = _lost(_a)
	_check(_d > 0.0, "a primeira batida de asa não saiu na hora")


func _wing_second() -> void:
	_check(absf(_lost(_a) - 2.0 * _d) <= 1.0, "a segunda batida (0,12 s) não saiu: %.0f depois de %.0f" % [_lost(_a), _d])


func _aerial() -> void:
	_a = _put(Vector2(40, 0))
	_b = _put(Vector2(75, 0))
	_c = _put(Vector2(105, 0))
	_player.set("_hurt_cd", 0.0)
	_cast("aerial-ace", 100.0, {"knock": 0})
	var first := _lost(_a)
	var other := _lost(_b)
	_check(other > 0.0 and absf(first - other * 1.5) <= 1.5 and absf(_lost(_c) - other) <= 1.0,
		"só o primeiro cruzado leva crítico: %.0f, %.0f, %.0f" % [first, other, _lost(_c)])
	_check(_player.global_position.x > 100.0, "o Ás dos Ares não avançou: %s" % _player.global_position)
	_check(float(_player.get("_hurt_cd")) >= 0.29, "sem invulnerabilidade na investida")


func _brave() -> void:
	_a = _put(Vector2(60, 0))
	_b = _put(Vector2(120, 0))
	_set_hp(_a, BIG * 0.15)
	_player.set("max_hp", 200.0)
	_player.set("hp", 200.0)
	_cast("brave-bird", 100.0, {"knock": 0})
	_check(float(_player.get("brace_t")) >= 0.34 and _player.global_position.length() < 1.0, "o Pássaro Bravo não se prepara parado")


func _brave_wait() -> void:
	_check(_player.global_position.length() < 1.0 and _lost(_b) == 0.0, "a investida saiu antes de 0,35 s")


func _brave_after() -> void:
	_check(_player.global_position.x > 150.0, "o Pássaro Bravo não avançou: %s" % _player.global_position)
	_check(_i(_a) < 0, "o comum com 15%% da vida não foi rematado")
	_check(_i(_b) >= 0 and _lost(_b) > 0.0, "o saudável não devia ser rematado")
	var hp := float(_player.get("hp"))
	_check(hp >= 193.9 and hp <= 195.0, "recuo de 3%% da vida máxima (6 de 200): vida %.1f" % hp)
	_check(not bool(_combat.call("execute", -2, "teste")), "nó (chefe) não pode ser rematado")


func _brave_low() -> void:
	_player.set("hp", 1.5)
	_cast("brave-bird", 10.0)


func _brave_low_after() -> void:
	var hp := float(_player.get("hp"))
	_check(hp >= 1.0 and hp < 1.5 + 0.5, "o recuo não pode derrubar: %.2f" % hp)
	_player.set("hp", 200.0)


func _whirl() -> void:
	var shots: Node = _horde.get("shots")
	shots.call("add", Vector2(50, 0), Vector2.RIGHT, 1.0, Color.WHITE, -1)
	shots.call("add", Vector2(0, 90), Vector2.RIGHT, 1.0, Color.WHITE, -1)
	shots.call("add", Vector2(300, 0), Vector2.RIGHT, 1.0, Color.WHITE, -1)
	_cast("whirlwind", 5.0)
	_check(int(shots.get("count")) == 1 and (shots.get("pos") as PackedVector2Array)[0].x > 200.0, "o Remoinho deve apagar só os tiros no raio: sobraram %d" % int(shots.get("count")))
	_check(int(shots.get("cleared_n")) == 2, "o desenho precisa saber onde apagou: %d" % int(shots.get("cleared_n")))


func _shoot_flinch(chance: float) -> void:
	_a = _put(Vector2(60, 0))
	var phase: PackedInt32Array = PackedInt32Array(Array(_horde.get("phase")))
	phase[_i(_a)] = 1
	_horde.set("phase", phase)
	var timers: Variant = _horde.get("phase_t")
	timers[_i(_a)] = 600.0
	_horde.set("phase_t", timers)
	var m: Dictionary = (_moves["air-slash"] as Dictionary).duplicate(true)
	m["id"] = "air-slash-%d" % int(chance * 10.0)
	m["flinch"] = chance
	_shots().call("fire", m, Vector2.ZERO, 0.0, 5.0, Color.WHITE, 0)


func _phase() -> int:
	return int(_horde.get("phase")[_i(_a)])


func _flinch_off() -> void:
	_shoot_flinch(0.0)


func _flinch_off_after() -> void:
	_check(_lost(_a) > 0.0 and _phase() == 1, "sem chance o golpe do inimigo continua (dano %.0f, fase %d)" % [_lost(_a), _phase()])


func _flinch_on() -> void:
	_shoot_flinch(1.0)


func _flinch_on_after() -> void:
	_check(_lost(_a) > 0.0 and _phase() == 0, "o Corte Aéreo não cancelou o golpe (dano %.0f, fase %d)" % [_lost(_a), _phase()])


func _hurricane() -> void:
	_a = _put(Vector2(120, 0), false)
	_cast("hurricane", 1.0)


func _hurricane_before() -> void:
	_check(float(_horde.get("stun")[_i(_a)]) <= 0.0, "o Furacão atordoou antes do fim")


func _hurricane_after() -> void:
	var s := float(_horde.get("stun")[_i(_a)])
	_check(s > 0.2 and s <= 0.5, "no fim o Furacão deve lançar (0,5 s): %.2f" % s)


func _cutter() -> void:
	_shots().call("fire", _moves["air-cutter"], Vector2.ZERO, 0.0, 5.0, Color.WHITE, 0)
	var n := int(_shots().get("count"))
	_check(n == 4 and (_shots().get("pierce") as PackedInt32Array)[0] == 1, "Cortador de Ar: 4 lâminas que atravessam 1 (%d)" % n)
