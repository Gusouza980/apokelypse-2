extends SceneTree

## Evoluções dos golpes de Sombrio (plano 2026-12-07-golpes-sombrio, T3): segunda mordida em quem fugiu, segunda onda do Pulso, Sombra que rouba Trama,
## Soco que assusta quem já tem 2 de Anticura e Talho em cruz.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dark_t3.gd

const BIG := 100000.0
const D := 100.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _shots: Node
var _moves: Dictionary
var _area: Node


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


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
	await _wait(5)
	_player = _scene.get_node("Charmander")
	_horde = _scene.get_node("Horda")
	_combat = root.get_node("Combat")
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	_player.set("crit_chance", 0.0)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	(_player.get_node("MoveBag").get("buffs") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _leap()
	await _echo()
	await _steal()
	await _fearat()
	await _xslash()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DARK_T3_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("hp", float(_player.get("max_hp")))
	(_player.get("buffs") as RefCounted).call("clear")


func _unit(id: String, extra := {}) -> Dictionary:
	return _move(id, false, extra)


## Dano que o golpe causa num acerto direto (a vida sai de BIG).
func _dmg_of(ref: int, id: String) -> float:
	var h := ref
	var before := _lost(h)
	var prof := _profile_of(id)
	_combat.call("strike", h, 100.0, "teste", prof)
	return _lost(h) - before


func _profile_of(id: String) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "aco-t2-" + id, "cat": ""}, true)
	return int(_combat.call("profile", m))


func _cur(h: int) -> int:
	return int(_combat.call("curse_stacks", h))


func _evo(id: String, extra := {}) -> Dictionary:
	return _move(id, true, extra)


## Mordida evoluída: 0,2 s depois uma segunda mordida cai em quem fugiu de medo fora do alcance da primeira (até 110 px além).
func _leap() -> void:
	_reset()
	var far := _put(Vector2(150, 0))
	_combat.call("fear_apply", far, 3.0)
	_cast(_evo("bite"))
	await _wait(6)
	_check(_lost(far) == 0.0, "a primeira mordida não alcança (%s)" % _lost(far))
	await _wait(20)
	_check(_lost(far) > 0.0, "a segunda mordida salta em quem fugiu (%s)" % _lost(far))
	_reset()
	var far2 := _put(Vector2(150, 0))
	_combat.call("fear_apply", far2, 3.0)
	_cast(_evo("bite", {"leapBite": 0}))
	await _wait(30)
	_check(_lost(far2) == 0.0, "sem a evolução não salta (%s)" % _lost(far2))
	_reset()
	var calm := _put(Vector2(150, 0))
	_cast(_evo("bite"))
	await _wait(30)
	_check(_lost(calm) == 0.0, "e só salta em quem está fugindo (%s)" % _lost(calm))


## Pulso evoluído: uma segunda onda do mesmo tamanho sai 0,3 s depois.
func _echo() -> void:
	_reset()
	_shots.call("fire", _evo("dark-pulse"), Vector2.ZERO, 0.0, D, Color.WHITE)
	var first := int(_shots.get("count"))
	await _wait(8)
	_check(int(_shots.get("count")) == first, "a segunda onda ainda não saiu (%s)" % _shots.get("count"))
	await _wait(14)
	_check(int(_shots.get("count")) >= first + first - 2, "0,3 s depois sai a segunda onda (%s -> %s)" % [first, _shots.get("count")])
	_reset()
	_shots.call("fire", _evo("dark-pulse", {"echoWave": 0}), Vector2.ZERO, 0.0, D, Color.WHITE)
	var base := int(_shots.get("count"))
	await _wait(22)
	_check(int(_shots.get("count")) <= base, "sem a evolução não há segunda onda (%s -> %s)" % [base, _shots.get("count")])


## Sombra evoluída: quem morre dentro dá 1 acúmulo de Trama Maldosa; sem a evolução não.
func _steal() -> void:
	var held := _player.get("buffs") as RefCounted
	for evo in [true, false]:
		_reset()
		var h := _put(Vector2(30, 0))
		var hps: PackedFloat64Array = _horde.get("hp")
		hps[_i(h)] = 1.0
		_horde.set("hp", hps)
		var m := _move("night-shade", evo)
		if not evo:
			m.erase("steal")
		_cast(m)
		await _wait(3)
		var got := int(held.call("stacks_of", &"nasty-plot"))
		_check(got == (1 if evo else 0), "Trama %s (%s)" % ["ganha 1 ao matar" if evo else "não muda sem a evolução", got])


## Soco evoluído: quem já tinha 2 de Anticura fica com medo ao ser acertado; com 1 não.
func _fearat() -> void:
	_reset()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	_combat.call("curse_apply", a, 2)
	_combat.call("curse_apply", b, 1)
	var prof := int(_combat.call("profile", _evo("sucker-punch")))
	_combat.call("strike", a, 10.0, "teste", prof)
	_combat.call("strike", b, 10.0, "teste", prof)
	_check(bool(_combat.call("is_afraid", a)), "com 2 de Anticura o acerto assusta")
	_check(not bool(_combat.call("is_afraid", b)), "com 1 não assusta")


## Talho evoluído: a última volta tem um corte em cruz (+50%, raio ×1,25) e quem foge de medo leva ×1,5.
func _xslash() -> void:
	_reset()
	var rim := _put(Vector2(90, 0))
	_cast(_evo("night-slash"))
	await _wait(60)
	var with_x := _lost(rim)
	_reset()
	var rim2 := _put(Vector2(90, 0))
	_cast(_evo("night-slash", {"xslash": 0}))
	await _wait(60)
	_check(with_x > 0.0 and _lost(rim2) == 0.0, "só o corte em cruz alcança a borda (com %s, sem %s)" % [with_x, _lost(rim2)])
	_reset()
	var mid := _put(Vector2(30, 0))
	_cast(_evo("night-slash"))
	await _wait(60)
	var total := _lost(mid)
	_reset()
	var mid2 := _put(Vector2(30, 0))
	_cast(_evo("night-slash", {"xslash": 0}))
	await _wait(60)
	var plain := _lost(mid2)
	_check(absf(total / plain - 1.1667) < 0.05, "no centro o total sobe ~17%% (%s)" % (total / plain))
	_reset()
	var scared := _put(Vector2(30, 0))
	_combat.call("fear_apply", scared, 5.0)
	_cast(_evo("night-slash", {"xslash": 0}))
	await _wait(60)
	_check(absf(_lost(scared) / plain - 1.5) < 0.08, "quem foge leva ×1,5 do Talho (%s)" % (_lost(scared) / plain))


func _set_hp(h: int, frac: float) -> void:
	var hps: PackedFloat64Array = _horde.get("hp")
	hps[_i(h)] = BIG * frac
	_horde.set("hp", hps)


func _hp(h: int) -> float:
	var i := _i(h)
	return float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else 0.0


func _pos(h: int) -> Vector2:
	var i := _i(h)
	return (_horde.get("pos") as PackedVector2Array)[i] if i >= 0 else Vector2.ZERO


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _wait(ticks: int) -> void:
	for k in ticks:
		await physics_frame
		if _player:
			_player.global_position = Vector2.ZERO


func _move(id: String, evo := false, extra := {}) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	if evo:
		(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
	m["cat"] = ""
	m.merge(extra, true)
	return m


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.call("tick", 0.0)


func _put(at: Vector2, still := true) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	if still:
		_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


## Fração da vida cheia (BIG) que sobra.
