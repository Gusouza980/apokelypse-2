extends SceneTree

## Evoluções dos golpes de Aço (plano 2026-12-07-golpes-aco, T3; web: combat-steel.js): trilho do Canhão, esmagar do Meteoro, estilhaços do Espelho, última
## volta pesada da Girobola, canteiro dos Espinhos, segunda cabeçada e bomba grudada.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_aco_t3.gd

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
	await _rail()
	await _crush()
	await _shard()
	await _slam()
	await _bed()
	await _bash()
	await _stick()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ACO_T3_OK")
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


## Trilho: o feixe fica no chão 1,2 s e imanta quem o cruza depois do raio, uma vez; quem o raio já marcou não ganha outro.
func _rail() -> void:
	_reset()
	var hit := _put(Vector2(120, 0))
	_cast(_evo("flash-cannon"))
	await _wait(3)
	_check(_mg(hit) == 1, "o raio marca o primeiro (%s)" % _mg(hit))
	var late := _put(Vector2(150, 0))
	await _wait(15)
	_check(_mg(late) == 1, "quem cruza o trilho depois fica imantado (%s)" % _mg(late))
	_check(_mg(hit) == 1, "quem o raio já marcou não é marcado de novo (%s)" % _mg(hit))
	await _wait(80)
	var after := _put(Vector2(160, 0))
	await _wait(15)
	_check(_mg(after) == 0, "depois dos 1,2 s o trilho some (%s)" % _mg(after))
	_reset()
	var plain := _put(Vector2(120, 0))
	_cast(_unit("flash-cannon"))
	await _wait(3)
	var late2 := _put(Vector2(150, 0))
	await _wait(15)
	_check(_mg(plain) == 1 and _mg(late2) == 0, "sem a evolução não há trilho (%s)" % _mg(late2))


## Soco Meteoro evoluído: cai sobre o imantado, puxa os marcados a até 80 px, gasta 1 Ímã e dá uma segunda onda.
func _crush() -> void:
	_reset()
	var target := _put(Vector2(-150, 0))
	var mate := _put(Vector2(-100, 0))
	_combat.call("magnet_apply", target, 3)
	_combat.call("magnet_apply", mate, 1)
	var before := _pos(mate).distance_to(_pos(target))
	_cast(_evo("meteor-mash", {"count": 1}))
	await _wait(150)
	_check(_mg(target) == 2, "gasta 1 Ímã de quem foi atingido (%s)" % _mg(target))
	_check(_pos(mate).distance_to(_pos(target)) < before - 10.0, "puxa o outro marcado (%s -> %s)" % [before, _pos(mate).distance_to(_pos(target))])
	_reset()
	var t2 := _put(Vector2(-150, 0))
	_combat.call("magnet_apply", t2, 3)
	_cast(_unit("meteor-mash", {"count": 1}))
	await _wait(150)
	_check(_mg(t2) == 3 and _lost(t2) > 0.0, "sem a evolução cai, fere e não gasta Ímã (%s)" % _mg(t2))


## Espelho evoluído: no último salto estoura em estilhaços que ferem e imantam quem está em volta.
func _shard() -> void:
	_reset()
	var first := _put(Vector2(120, 0))
	var near := _put(Vector2(128, 23))
	var far := _put(Vector2(300, 100))
	_shots.call("fire", _evo("mirror-shot", {"bounce": 0}), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(60)
	_check(_lost(first) > 0.0, "o tiro acerta o primeiro")
	_check(_lost(near) > 0.0 and _mg(near) >= 1, "o estilhaço fere e imanta quem está a 36 px (%s, Ímã %s)" % [_lost(near), _mg(near)])
	_check(_lost(far) == 0.0, "quem está longe não")
	_reset()
	var f2 := _put(Vector2(120, 0))
	var n2 := _put(Vector2(128, 23))
	_shots.call("fire", _unit("mirror-shot", {"bounce": 0}), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(60)
	_check(_lost(n2) == 0.0, "sem a evolução não estoura (%s)" % _lost(n2))


## Girobola evoluída: a última volta tem raio ×1,2, dano ×1,45 e empurra 160; as outras voltas não alcançam quem está além.
func _slam() -> void:
	_reset()
	var rim := _put(Vector2(90, 0))
	_cast(_evo("gyro-ball"))
	await _wait(80)
	var with_slam := _lost(rim)
	var x_after := _pos(rim).x
	_reset()
	var rim2 := _put(Vector2(90, 0))
	_cast(_evo("gyro-ball", {"slam": 0}))
	await _wait(80)
	_check(with_slam > 0.0 and _lost(rim2) == 0.0, "só a última volta alcança quem está na borda (com %s, sem %s)" % [with_slam, _lost(rim2)])
	_check(x_after > 100.0, "e empurra para fora (x %s)" % x_after)
	_reset()
	var mid := _put(Vector2(30, 0))
	_cast(_evo("gyro-ball"))
	await _wait(80)
	var total_slam := _lost(mid)
	_reset()
	var mid2 := _put(Vector2(30, 0))
	_cast(_evo("gyro-ball", {"slam": 0}))
	await _wait(80)
	_check(absf(total_slam / _lost(mid2) - 1.15) < 0.06, "no centro o total sobe ~15%% (%s)" % (total_slam / _lost(mid2)))


## Espinhos evoluídos: o estouro deixa um canteiro que segue ferindo por 2 s.
func _bed() -> void:
	_reset()
	var h := _put(Vector2(10, 0))
	_cast(_evo("steel-spikes", {"count": 1}))
	await _wait(60)
	var at_pop := _lost(h)
	_check(at_pop > 0.0, "a mina estoura (%s)" % at_pop)
	await _wait(90)
	var later := _lost(h)
	_check(later > at_pop, "o canteiro segue ferindo (%s -> %s)" % [at_pop, later])
	_reset()
	var h2 := _put(Vector2(10, 0))
	_cast(_unit("steel-spikes", {"count": 1}))
	await _wait(60)
	var base_pop := _lost(h2)
	await _wait(90)
	_check(_lost(h2) == base_pop, "sem a evolução não há canteiro")


## Cabeçada evoluída: o segundo cabeçada dá 70% a mais pelo mesmo traço.
func _bash() -> void:
	_reset()
	var h := _put(Vector2(60, 0))
	_cast(_evo("iron-head", {"bash": 0}))
	await _wait(25)
	var one := _lost(h)
	_reset()
	var h2 := _put(Vector2(60, 0))
	_cast(_evo("iron-head"))
	await _wait(25)
	_check(one > 0.0 and absf(_lost(h2) / one - 1.7) < 0.08, "o segundo cabeçada soma 70%% (%s)" % (_lost(h2) / one))
	_check(_player.global_position.distance_to(Vector2.ZERO) < 1.0, "o jogador fica onde estava")


## Bomba grudada: a bomba evoluída gruda, puxa os marcados até o centro, estoura maior e imanta quem estava limpo.
func _stick() -> void:
	_reset()
	var target := _put(Vector2(-200, 0))
	var side := _put(Vector2(-165, 45))
	var clean := _put(Vector2(-225, 30))
	_combat.call("magnet_apply", target, 3)
	_combat.call("magnet_apply", side, 2)
	var before := _pos(side).distance_to(_pos(target))
	_shots.call("fire", _evo("magnet-bomb"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(150)
	_check(_lost(target) > 0.0, "o estouro fere o alvo")
	_check(_pos(side).distance_to(_pos(target)) < before - 20.0, "a bomba grudada puxa mais que um impulso (%s -> %s)" % [before, _pos(side).distance_to(_pos(target))])
	_check(_mg(clean) >= 1, "e imanta quem estava limpo (%s)" % _mg(clean))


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
