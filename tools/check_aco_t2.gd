extends SceneTree

## Mecânica base dos 8 golpes de Aço (plano 2026-12-07-golpes-aco, T2; web: combat-steel.js): bônus de Ímã do Canhão e do Meteoro, marca, Soco Meteoro
## que cai em quem tem mais Ímã, Tiro Espelhado que ricocheteia a quem tem menos, Bomba Ímã que voa ao mais imantado, puxa e estoura, e lastro/marcha na
## Girobola, nos Espinhos e na Cabeçada.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_aco_t2.gd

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
	await _bonus()
	await _mark()
	await _meteor()
	await _mirror()
	await _bomb()
	await _gyro()
	await _spikes()
	await _head()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ACO_T2_OK")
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


func _buff(id: String, n: int) -> void:
	for k in n:
		(_player.get("buffs") as RefCounted).call("cast", _moves[id])


## Canhão: +10% por Ímã que o alvo já tinha (teto +30%); Meteoro: +8% por Ímã (teto +32%). O acerto marca depois de medir.
func _bonus() -> void:
	_reset()
	var h := _put(Vector2(400, 0))
	var base := _dmg_of(h, "flash-cannon")
	_check(int(_combat.call("magnet_stacks", h)) == 1, "o Canhão marca 1 de Ímã (%s)" % _combat.call("magnet_stacks", h))
	var one := _dmg_of(h, "flash-cannon")
	_check(absf(one / base - 1.1) < 0.03, "com 1 Ímã o Canhão dói ×1,10 (%s)" % (one / base))
	_combat.call("magnet_apply", h, 9)
	var cap := _dmg_of(h, "flash-cannon")
	_check(absf(cap / base - 1.3) < 0.03, "com 4 Ímãs o bônus para em ×1,30 (%s)" % (cap / base))
	var h2 := _put(Vector2(450, 0))
	var m0 := _dmg_of(h2, "meteor-mash")
	_check(int(_combat.call("magnet_stacks", h2)) == 0, "o Meteoro não marca")
	_combat.call("magnet_apply", h2, 3)
	var m3 := _dmg_of(h2, "meteor-mash")
	_check(absf(m3 / m0 - 1.24) < 0.03, "com 3 Ímãs o Meteoro dói ×1,24 (%s)" % (m3 / m0))
	var h3 := _put(Vector2(500, 0))
	var other := _dmg_of(h3, "metal-claw")
	_combat.call("magnet_apply", h3, 4)
	_check(absf(_dmg_of(h3, "metal-claw") / other - 1.0) < 0.03, "a Garra não lê Ímã")


## O raio do Canhão marca quem atravessa e só quem atravessa.
func _mark() -> void:
	_reset()
	var on := _put(Vector2(120, 0))
	var off := _put(Vector2(120, 200))
	_cast(_unit("flash-cannon"))
	await _wait(4)
	_check(int(_combat.call("magnet_stacks", on)) == 1, "quem está no raio fica imantado (%s)" % _combat.call("magnet_stacks", on))
	_check(int(_combat.call("magnet_stacks", off)) == 0, "quem está fora não")


## Soco Meteoro: cai primeiro em quem tem mais Ímã, mesmo mais longe.
func _meteor() -> void:
	_reset()
	var near := _put(Vector2(60, 0))
	var far := _put(Vector2(-150, 0))
	_combat.call("magnet_apply", far, 3)
	_cast(_unit("meteor-mash", {"count": 1}))
	await _wait(150)
	_check(_lost(far) > 0.0 and _lost(near) == 0.0, "o punho cai em quem tem mais Ímã (longe %s, perto %s)" % [_lost(far), _lost(near)])
	_reset()
	var a := _put(Vector2(60, 0))
	var b := _put(Vector2(-150, 0))
	_cast(_unit("meteor-mash", {"count": 1}))
	await _wait(150)
	_check(_lost(a) > 0.0 and _lost(b) == 0.0, "sem Ímã cai no mais perto (perto %s, longe %s)" % [_lost(a), _lost(b)])


## Tiro Espelhado: depois do primeiro, ricocheteia a quem tem menos Ímã (não ao mais perto) e marca.
func _mirror() -> void:
	_reset()
	var first := _put(Vector2(120, 0))
	var closer := _put(Vector2(170, -60))
	var cleaner := _put(Vector2(170, 70))
	_combat.call("magnet_apply", closer, 3)
	_shots.call("fire", _unit("mirror-shot", {"bounce": 1}), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(90)
	_check(_lost(first) > 0.0, "o tiro acerta o primeiro")
	_check(_lost(cleaner) > 0.0 and _lost(closer) == 0.0, "ricocheteia a quem tem menos Ímã (limpo %s, imantado %s)" % [_lost(cleaner), _lost(closer)])
	_check(int(_combat.call("magnet_stacks", cleaner)) >= 1, "o espelho marca quem acerta")


## Bomba Ímã: voa ao mais imantado, puxa os marcados em volta e o dano é o estouro.
func _bomb() -> void:
	_reset()
	var plain := _put(Vector2(100, 0))
	var target := _put(Vector2(-200, 0))
	var side := _put(Vector2(-170, 40))
	_combat.call("magnet_apply", target, 3)
	_combat.call("magnet_apply", side, 2)
	var before := _pos(side).distance_to(_pos(target))
	_shots.call("fire", _unit("magnet-bomb"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(120)
	_check(_lost(plain) == 0.0, "a bomba ignora o limpo e vai ao imantado (%s)" % _lost(plain))
	_check(_lost(target) > 0.0, "o estouro fere o alvo (%s)" % _lost(target))
	_check(_pos(side).distance_to(_pos(target)) < before - 5.0, "o outro marcado foi puxado (%s -> %s)" % [before, _pos(side).distance_to(_pos(target))])
	_reset()
	var lone := _put(Vector2(100, 0))
	_shots.call("fire", _unit("magnet-bomb"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(120)
	_check(_lost(lone) > 0.0, "sem Ímã na tela a bomba vai ao mais perto")


## Girobola: dano × giroMul. Lastro 5 = ×1,50; marcha 5 = ×0,60.
func _gyro() -> void:
	var lost := []
	for setup in [[0, 0], [5, 0], [0, 5]]:
		_reset()
		var h := _put(Vector2(30, 0))
		_buff("iron-defense", setup[0])
		_buff("shift-gear", setup[1])
		_cast(_unit("gyro-ball"))
		await _wait(80)
		lost.append(_lost(h))
	_check(float(lost[0]) > 0.0, "a Girobola fere (%s)" % lost[0])
	_check(absf(float(lost[1]) / float(lost[0]) - 1.5) < 0.1, "lastro 5: ×1,50 (%s)" % (float(lost[1]) / float(lost[0])))
	_check(absf(float(lost[2]) / float(lost[0]) - 0.6) < 0.1, "marcha 5: ×0,60 (%s)" % (float(lost[2]) / float(lost[0])))


## Espinhos: o raio da mina cresce 6% por lastro (lastro 5 = ×1,30).
func _spikes() -> void:
	_reset()
	_cast(_unit("steel-spikes", {"count": 1}))
	var r0 := float((_area.get("reach") as PackedFloat32Array)[0])
	_reset()
	_buff("iron-defense", 5)
	_cast(_unit("steel-spikes", {"count": 1}))
	var r5 := float((_area.get("reach") as PackedFloat32Array)[0])
	_check(r0 > 0.0 and absf(r5 / r0 - 1.3) < 0.01, "lastro 5: minas ×1,30 (%s -> %s)" % [r0, r5])


## Cabeçada: dano × headMul. Marcha 5 = ×1,40; lastro 5 = ×0,75.
func _head() -> void:
	var lost := []
	for setup in [[0, 0], [0, 5], [5, 0]]:
		_reset()
		var h := _put(Vector2(60, 0))
		_buff("iron-defense", setup[0])
		_buff("shift-gear", setup[1])
		_cast(_unit("iron-head"))
		await _wait(10)
		lost.append(_lost(h))
	_check(float(lost[0]) > 0.0, "a Cabeçada fere (%s)" % lost[0])
	_check(absf(float(lost[1]) / float(lost[0]) - 1.4) < 0.12, "marcha 5: ×1,40 (%s)" % (float(lost[1]) / float(lost[0])))
	_check(absf(float(lost[2]) / float(lost[0]) - 0.75) < 0.08, "lastro 5: ×0,75 (%s)" % (float(lost[2]) / float(lost[0])))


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
