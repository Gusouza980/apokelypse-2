extends SceneTree

## Os 2 ataques novos do Fantasma (plano 2026-12-07-golpes-fantasma, T4): Laço Espiritual e Rancor.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ghost_t4.gd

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
	await _shackle()
	await _grudge()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("GHOST_T4_OK")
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


func _evo(id: String, extra := {}) -> Dictionary:
	return _move(id, true, extra)


func _hxc(h: int) -> int:
	return int(_combat.call("hexc_stacks", h))


func _slow_left(h: int) -> float:
	return float((_horde.get("slow_left") as PackedFloat64Array)[_i(h)])


func _slow(h: int) -> float:
	return float((_horde.get("slow") as PackedFloat64Array)[_i(h)])


func _kinds(k: int) -> int:
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for q in int(_area.get("count")):
		if kinds[q] == k:
			n += 1
	return n


## Laço Espiritual: prende o alvo (60% mais lento por 2 s) e o Feitiço bate ×1,7 nele; a evolução prende também o vizinho (até 110 px).
func _shackle() -> void:
	_reset()
	var h := _put(Vector2(100, 0))
	_shots.call("fire", _unit("spirit-shackle"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(25)
	_check(_lost(h) > 0.0 and absf(_slow(h) - 0.6) < 0.01, "o Laço prende a 60%% (%s)" % _slow(h))
	_check(_slow_left(h) > 1.3, "por cerca de 2 s (%s)" % _slow_left(h))
	var m: Dictionary = (_moves["hex"] as Dictionary).duplicate()
	var prof := int(_combat.call("profile", m))
	var before := _lost(h)
	_combat.call("strike", h, 100.0, "teste", prof)
	var slowed_hit := _lost(h) - before
	_clear()
	var plain := _put(Vector2(400, 0))
	var b0 := _lost(plain)
	_combat.call("strike", plain, 100.0, "teste", prof)
	_check(absf(slowed_hit / (_lost(plain) - b0) - 1.7) < 0.05, "o Feitiço bate ×1,7 no preso (%s)" % (slowed_hit / (_lost(plain) - b0)))
	for evo in [false, true]:
		_reset()
		var a := _put(Vector2(100, 0))
		var nb := _put(Vector2(170, 25))
		var far := _put(Vector2(100, 230))
		var mm := _evo("spirit-shackle", {"count": 1})
		if not evo:
			mm.erase("link")
		_shots.call("fire", mm, Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(30)
		_check(bool(_combat.call("is_slowed", nb)) == evo, "o vizinho %sfica preso (evo %s)" % ["" if evo else "não ", evo])
		_check(not bool(_combat.call("is_slowed", far)), "quem está longe não")


## Rancor: a névoa põe Maldição em quem pisa (até 4); a evolução deixa uma névoa filha onde alguém morre.
func _grudge() -> void:
	_reset()
	var h := _put(Vector2(20, 0))
	_cast(_unit("grudge"))
	await _wait(140)
	_check(_hxc(h) >= 3, "quem pisa na névoa fica com 3 ou mais Maldições (%s)" % _hxc(h))
	_check(_hxc(h) <= 4, "e no máximo 4 (%s)" % _hxc(h))
	for evo in [false, true]:
		_reset()
		var d := _put(Vector2(20, 0))
		var hps: PackedFloat64Array = _horde.get("hp")
		hps[_i(d)] = 1.0
		_horde.set("hp", hps)
		var m := _evo("grudge")
		if not evo:
			m.erase("spawnOnKill")
		_cast(m)
		await _wait(4)
		_check(_kinds(7) == (2 if evo else 1), "névoas vivas: %s (evo %s, vivas %s)" % [2 if evo else 1, evo, _kinds(7)])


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
