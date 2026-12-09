extends SceneTree

## Evoluções dos golpes de Fada (plano 2026-12-07-golpes-fada, T3).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_fada_t3.gd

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
	await _twin()
	await _dazzle()
	await _roll()
	await _charm()
	await _shards()
	await _pull()
	await _hitrun()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("FADA_T3_OK")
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


## Vento evoluído: o dobro de pétalas (a segunda espiral).
func _twin() -> void:
	_reset()
	_shots.call("fire", _move("fairy-wind", false), Vector2.ZERO, 0.0, D, Color.WHITE)
	var base := int(_shots.get("count"))
	_reset()
	_shots.call("fire", _move("fairy-wind", true), Vector2.ZERO, 0.0, D, Color.WHITE)
	var evo := int(_shots.get("count"))
	_check(evo == base * 2, "espiral dupla: %d contra %d" % [evo, base])


## Brilho evoluído: o clarão prende (0,5 s) quem já está com Fraqueza no teto.
func _dazzle() -> void:
	_reset()
	_area.set("_beats", {})
	var h := _put(Vector2(40, 0), false)
	_combat.call("weak_apply", h, 6)
	var seen := 0.0
	for k in 4:
		_cast(_move("dazzling-gleam", true))
		seen = maxf(seen, float((_horde.get("stun") as PackedFloat64Array)[_i(h)]))
	_check(seen > 0.3 and seen <= 0.55, "o clarão atordoa 0,5 s (%s)" % seen)


## Brincadeira evoluída: a nuvem sai rolando e fere mais longe.
func _roll() -> void:
	_reset()
	var h := _put(Vector2(140, 0))
	_cast(_move("play-rough", true))
	await _wait(40)
	_check(_lost(h) > 0.0, "a nuvem rolante alcança 140 px (%s)" % _lost(h))


## Voz evoluída: 4 anéis; quem leva 3 fica com a Fraqueza no teto.
func _charm() -> void:
	_reset()
	var h := _put(Vector2(30, 0))
	_cast(_move("disarming-voice", true))
	await _wait(60)
	var st := int(_combat.call("weak_stacks", h))
	_check(st >= 6, "Fraqueza no teto (%d)" % st)


## Lua evoluída: lascas saem da explosão.
func _shards() -> void:
	_reset()
	var h := _put(Vector2(0, 150))
	_cast(_move("moonblast", true))
	await _wait(2)
	var peak := 0
	for k in 70:
		await _wait(1)
		peak = maxi(peak, int(_shots.get("count")))
	_check(peak >= 4, "4 lascas (%d)" % peak)
	_check(_lost(h) > 0.0, "a lua fere")


## Fechadura evoluída: puxa quem está um pouco além do anel.
func _pull() -> void:
	_reset()
	var trig := _put(Vector2(60, 0), false)
	var far := _put(Vector2(0, 105)) # fora do anel (74), dentro do puxão (119)
	var x0 := _pos(far)
	_cast(_move("fairy-lock", true))
	for k in 80:
		await _wait(1)
	_check(_pos(far).distance_to(Vector2.ZERO) < x0.distance_to(Vector2.ZERO) - 20.0, "o de fora foi puxado (%s -> %s)" % [x0, _pos(far)])
	_check(_i(trig) < 0 or _lost(trig) > 0.0, "o estouro fere")


## Quebra evoluída: o jogador volta ao ponto de partida.
func _hitrun() -> void:
	_reset()
	_put(Vector2(50, 0))
	_cast(_move("spirit-break", true))
	_check(_player.global_position.x > 50.0, "avançou (%s)" % _player.global_position.x)
	for k in 30:
		await physics_frame
	_check(_player.global_position.length() < 5.0, "voltou (%s)" % _player.global_position)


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
