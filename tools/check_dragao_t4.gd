extends SceneTree

## Dracoflechas, 10º ataque de Dragão (plano 2026-12-06-golpes-dragao, T4): duas flechas que caçam os dois mais feridos, vão e
## voltam; a evolução ganha uma flecha e estoura ao virar.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dragao_t4.gd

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
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _targets()
	await _burst()
	await _count_and_back()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DRAGAO_T4_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO


## Cada flecha sai para um alvo diferente, os mais feridos primeiro; o menos ferido fica de fora.
func _targets() -> void:
	_reset()
	var a := _put(Vector2(150, 0))
	_set_hp(a, 0.5)
	var b := _put(Vector2(0, 150))
	_set_hp(b, 0.7)
	var c := _put(Vector2(-150, 0))
	_set_hp(c, 0.95)
	var base_c := _hp(c)
	_shots.call("fire", _move("dragon-darts"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(35)
	_check(_lost(a) > BIG * 0.5, "a flecha vai ao mais ferido (%s)" % _lost(a))
	_check(_lost(b) > BIG * 0.3, "a outra vai ao segundo mais ferido, fora da mira (%s)" % _lost(b))
	_check(_hp(c) == base_c, "o menos ferido não é atingido")
	# Um alvo só: as duas flechas vão nele (leque curto).
	_reset()
	var solo := _put(Vector2(150, 0))
	_set_hp(solo, 0.5)
	var before := _hp(solo)
	_shots.call("fire", _move("dragon-darts"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(35)
	_check(before - _hp(solo) > 0.0, "com um alvo só ele é atingido")


## Evoluída: ao virar, a flecha estoura em 36 px com metade do dano; a normal não.
func _burst() -> void:
	for evo in [false, true]:
		_reset()
		var prey := _put(Vector2(240, 0))
		_set_hp(prey, 0.5)
		var near := _put(Vector2(240, 34))
		var before := _hp(near)
		_shots.call("fire", _move("dragon-darts", evo, {"count": 1}), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(45)
		if evo:
			_check(_hp(near) < before, "evoluída: estoura ao virar e fere o vizinho (%s)" % (before - _hp(near)))
		else:
			_check(_hp(near) == before, "forma normal: sem estouro (%s)" % (before - _hp(near)))


func _count_and_back() -> void:
	for evo in [false, true]:
		_reset()
		_put(Vector2(150, 0))
		_shots.call("fire", _move("dragon-darts", evo), Vector2.ZERO, 0.0, D, Color.WHITE)
		var want := 3 if evo else 2
		_check(int(_shots.get("count")) == want, "flechas (evo %s): %d (%s)" % [evo, want, _shots.get("count")])
	# Volta: depois de ida e volta as flechas somem ao chegar.
	_reset()
	_put(Vector2(150, 0))
	_shots.call("fire", _move("dragon-darts"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(240)
	_check(int(_shots.get("count")) == 0, "as flechas voltam e somem (%s)" % _shots.get("count"))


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


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


## Fração da vida cheia (BIG) que sobra.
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
