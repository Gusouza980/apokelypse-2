extends SceneTree

## Os 2 ataques novos do Aço (plano 2026-12-07-golpes-aco, T4): Soco Bala (rajada de 3 socos; evoluído, 4 e o último atordoa) e Corpo Pesado
## (área em volta que empurra; a Defesa de Ferro soma dano e alcance; evoluído, onda de choque em anel).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_aco_t4.gd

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
	await _punch()
	await _slam()
	await _shock()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ACO_T4_OK")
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


func _mg(h: int) -> int:
	return int(_combat.call("magnet_stacks", h))


func _evo(id: String, extra := {}) -> Dictionary:
	return _move(id, true, extra)


func _buff(id: String, n: int) -> void:
	for k in n:
		(_player.get("buffs") as RefCounted).call("cast", _moves[id])


## Soco Bala: a rajada soma 3 socos (4 na evolução) e só o último da evolução atordoa.
func _punch() -> void:
	var lost := {}
	for key in ["one", "three", "evo_one", "evo_four"]:
		_reset()
		var h := _put(Vector2(50, 0), true)
		var m := _unit("bullet-punch", {"rapid": 1}) if key == "one" else (_unit("bullet-punch") if key == "three" else (_evo("bullet-punch", {"rapid": 1}) if key == "evo_one" else _evo("bullet-punch")))
		_cast(m)
		await _wait(40)
		lost[key] = _lost(h)
	_check(float(lost["one"]) > 0.0, "o soco fere (%s)" % lost["one"])
	_check(absf(float(lost["three"]) / float(lost["one"]) - 3.0) < 0.2, "a rajada soma 3 socos (%s)" % (float(lost["three"]) / float(lost["one"])))
	_check(absf(float(lost["evo_four"]) / float(lost["evo_one"]) - 4.0) < 0.25, "evoluída soma 4 socos (%s)" % (float(lost["evo_four"]) / float(lost["evo_one"])))
	for evo in [false, true]:
		_reset()
		var h2 := _put(Vector2(50, 0), false)
		_cast(_evo("bullet-punch") if evo else _unit("bullet-punch"))
		await _wait(25)
		var stunned := bool(_combat.call("is_stunned", h2))
		_check(stunned == evo, "o último soco %satordoa (evo %s)" % ["" if evo else "não ", evo])


## Corpo Pesado: empurra, e a Defesa de Ferro soma 10% de dano e 6% de alcance por acúmulo (lastro 5: ×1,50 e ×1,30).
func _slam() -> void:
	_reset()
	var near := _put(Vector2(30, 0))
	_cast(_unit("heavy-slam"))
	await _wait(5)
	var d0 := _lost(near)
	_check(d0 > 0.0 and _pos(near).x > 40.0, "fere e empurra para fora (%s, x %s)" % [d0, _pos(near).x])
	_reset()
	var edge := _put(Vector2(95, 0))
	_cast(_unit("heavy-slam"))
	await _wait(5)
	_check(_lost(edge) == 0.0, "sem lastro a borda não alcança (%s)" % _lost(edge))
	_reset()
	_buff("iron-defense", 5)
	var near5 := _put(Vector2(30, 0))
	var edge5 := _put(Vector2(95, 0))
	_cast(_unit("heavy-slam"))
	await _wait(5)
	_check(absf(_lost(near5) / d0 - 1.5) < 0.05, "lastro 5: dano ×1,50 (%s)" % (_lost(near5) / d0))
	_check(_lost(edge5) > 0.0, "lastro 5: alcança a borda (%s)" % _lost(edge5))


## Corpo Pesado evoluído: 0,25 s depois, a onda de choque fere o anel além do raio (50% do dano) e não quem está dentro de novo.
func _shock() -> void:
	_reset()
	var inner := _put(Vector2(30, 0))
	var ring := _put(Vector2(105, 0))
	_cast(_evo("heavy-slam"))
	await _wait(5)
	var inner_first := _lost(inner)
	_check(_lost(ring) == 0.0, "antes da onda o anel não é ferido (%s)" % _lost(ring))
	await _wait(30)
	_check(_lost(ring) > 0.0, "a onda fere o anel depois (%s)" % _lost(ring))
	_check(absf(_lost(ring) / inner_first - 0.5) < 0.1, "com metade do dano (%s)" % (_lost(ring) / inner_first))
	_check(_lost(inner) == inner_first, "e não fere quem está dentro de novo")
	_reset()
	var ring2 := _put(Vector2(105, 0))
	_cast(_evo("heavy-slam", {"shock": 0}))
	await _wait(35)
	_check(_lost(ring2) == 0.0, "sem a evolução não há onda (%s)" % _lost(ring2))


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
