extends SceneTree

## Mecânica base dos 8 golpes de Fantasma (plano 2026-12-07-golpes-fantasma, T2): a Bola atravessa uma fileira e o Osso não, o Feitiço ×1,7 em quem está lento
## e o Ladrão Espectral que corre até o inimigo, fere em volta e soma +15% por uso.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ghost_t2.gd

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
	await _line()
	await _hex_chain()
	await _thief()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("GHOST_T2_OK")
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


func _hp_lost(h: int) -> float:
	return _lost(h)


## Etéreo: a Bola Sombria atravessa uma fileira de 3 inimigos e fere os 3.
func _line() -> void:
	_reset()
	var hs := [_put(Vector2(100, 0)), _put(Vector2(160, 0)), _put(Vector2(220, 0))]
	_shots.call("fire", _unit("shadow-ball"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(60)
	_check(_lost(hs[0]) > 0.0 and _lost(hs[1]) > 0.0 and _lost(hs[2]) > 0.0, "a Bola fere os 3 da fileira (%s, %s, %s)" % [_lost(hs[0]), _lost(hs[1]), _lost(hs[2])])
	_reset()
	var bs := [_put(Vector2(100, 0)), _put(Vector2(160, 0))]
	_shots.call("fire", _unit("shadow-bone"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(40)
	_check(_lost(bs[0]) > 0.0 and _lost(bs[1]) == 0.0, "o Osso para no primeiro (%s, %s)" % [_lost(bs[0]), _lost(bs[1])])


## Feitiço: o golpe de corrente bate ×1,7 em quem está lento e ×1 em quem não está.
func _hex_chain() -> void:
	_reset()
	var plain := _put(Vector2(80, 0))
	_cast(_unit("hex", {"count": 1}))
	await _wait(10)
	var base := _lost(plain)
	_reset()
	var slow := _put(Vector2(80, 0))
	_combat.call("slow", slow, 0.4, 3.0)
	_cast(_unit("hex", {"count": 1}))
	await _wait(10)
	_check(base > 0.0 and absf(_lost(slow) / base - 1.7) < 0.1, "Feitiço ×1,7 em quem está lento (%s)" % (_lost(slow) / base))


## Ladrão Espectral: corre até o inimigo e fere em volta dele; cada uso soma +15% ao próximo (até 5, por 3 s).
func _thief() -> void:
	var out := []
	for k in 3:
		_reset_keep_thief(k)
		var h := _put(Vector2(120, 0))
		_cast(_unit("spectral-thief"))
		await _wait(4)
		out.append(_lost(h))
	_check(out[0] > 0.0, "o Ladrão fere em baixo do inimigo (%s)" % out[0])
	_check(absf(out[1] / out[0] - 1.15) < 0.04, "o 2º uso soma +15%% (%s)" % (out[1] / out[0]))
	_check(absf(out[2] / out[0] - 1.30) < 0.04, "o 3º soma +30%% (%s)" % (out[2] / out[0]))
	await _wait(200)
	_reset()
	var h2 := _put(Vector2(120, 0))
	_cast(_unit("spectral-thief"))
	await _wait(4)
	_check(absf(_lost(h2) / out[0] - 1.0) < 0.04, "depois de 3 s sem usar os acúmulos acabam (%s)" % (_lost(h2) / out[0]))


func _reset_keep_thief(k: int) -> void:
	var st := int(_area.get("_thief_stk")) if k > 0 else 0
	var tt := float(_area.get("_thief_t")) if k > 0 else 0.0
	_reset()
	_area.set("_thief_stk", st)
	_area.set("_thief_t", tt)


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
