extends SceneTree

## Pares do Dragão (plano 2026-12-06-golpes-dragao, T5): Fúria+Sopro, Fenda+Meteoro, Cauda+Enfado, Pulso+Escamas, Dança+Garra,
## Alma+Enfado e Dracoflechas+Meteoro, cada um com e sem o outro golpe.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dragao_t5.gd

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
	await _p1()
	await _p2()
	await _p3()
	await _p4()
	await _p5()
	await _p6()
	await _p7()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DRAGAO_T5_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("tire_t", 0.0)
	_player.set("shed_n", 0)
	_player.set("shed_t", 0.0)
	(_player.get("buffs") as RefCounted).call("clear")
	_area.set("_pounce_ready", 0.0)
	(_player.get_node("MoveBag").get("moves") as Array).clear()


func _equip(id: String) -> void:
	(_player.get_node("MoveBag").get("moves") as Array).append(_move(id))


## Só "equipa" (para `has`), sem entrar na fila de golpes que disparam sozinhos.
func _equip_quiet(id: String) -> void:
	(_player.get_node("MoveBag").get("buffs") as Array).append({"id": id, "kind": "buff", "stats": {}, "cd": 9999.0})


func _stack(id: String, n: int) -> void:
	for k in n:
		(_player.get("buffs") as RefCounted).call("cast", _move(id))


## P1: o raio da Fúria detona as brasas do Sopro que toca, perto dele mas fora da faixa do raio.
func _p1() -> void:
	for with in [false, true]:
		_reset()
		var near := _put(Vector2(100, 40))
		if with:
			_area.call("ember", _move("dragon-breath", true), Vector2(100, 40), 10.0)
		var before := _lost(near)
		_cast(_move("dragon-rage"))
		await _wait(2)
		if with:
			_check(_lost(near) - before > 0.0, "P1: a brasa tocada pelo raio explode e fere (%s)" % (_lost(near) - before))
			_check(bool(_combat.call("is_wounded", near)), "P1: e renova a Ferida")
		else:
			_check(_lost(near) == 0.0, "P1: sem brasa o vizinho fora da faixa não é ferido (%s)" % _lost(near))


## P2: com a fenda aberta, o meteoro do Dragão cai nela, maior e mais forte.
func _p2() -> void:
	var seen := []
	for with in [false, true]:
		_reset()
		_put(Vector2(150, 0))
		_put(Vector2(150, 30))
		if with:
			_cast(_move("spacial-rend"))
		var rift := _area.call("_open_rift_index") as int
		_check((rift >= 0) == with, "P2: fenda aberta só no caso com (%s)" % rift)
		var before := int(_area.get("count"))
		_cast(_move("draco-meteor"))
		var kinds: PackedInt32Array = _area.get("kind")
		var reach: PackedFloat32Array = _area.get("reach")
		var power: PackedFloat32Array = _area.get("power")
		var found := -1
		for j in int(_area.get("count")):
			if kinds[j] == int(_area.METEOR):
				found = j
		_check(found >= before, "P2: o meteoro existe")
		seen.append([reach[found], power[found]])
		if with:
			var at: PackedVector2Array = _area.get("at")
			var line := at[rift]
			_check(at[found].distance_to(line) <= 60.0, "P2: cai na linha da fenda (%s)" % at[found].distance_to(line))
	_check(is_equal_approx(seen[1][0] / seen[0][0], 1.25), "P2: +25%% de raio (%s)" % (seen[1][0] / seen[0][0]))
	_check(is_equal_approx(seen[1][1] / seen[0][1], 1.3), "P2: +30%% de dano (%s)" % (seen[1][1] / seen[0][1]))


func _spin_aim() -> float:
	var kinds: PackedInt32Array = _area.get("kind")
	var aims: PackedFloat32Array = _area.get("fix_aim")
	for j in int(_area.get("count")):
		if kinds[j] == int(_area.SPIN):
			return aims[j]
	return -1.0


## P3: com a Cauda equipada, cada Ferido dentro da fúria soma ao crescendo do Enfado.
func _p3() -> void:
	var got := []
	for with in [false, true]:
		_reset()
		if with:
			_equip("dragon-tail")
		for k in 4:
			var h := _put(Vector2(20 + k * 6, 10))
			_combat.call("wound_apply", h)
		_cast(_move("outrage"))
		await _wait(60)
		got.append(_spin_aim())
	_check(got[1] >= got[0] + 4.0, "P3: Feridos somam ao crescendo (sem %s, com %s)" % [got[0], got[1]])
	# Cauda equipada mas ninguém Ferido: nada muda.
	_reset()
	_equip("dragon-tail")
	_put(Vector2(20, 10))
	_cast(_move("outrage"))
	await _wait(60)
	_check(_spin_aim() <= got[0] + 0.001, "P3: sem Ferido não soma (%s)" % _spin_aim())


## P4: com a Muda completa o pulso ganha +1 salto e cada salto renova a Muda.
func _p4() -> void:
	for muda in [false, true]:
		_reset()
		_shots.set("owner_node", _player)
		if muda:
			_player.set("shed_n", 3)
			_player.set("shed_t", 0.5)
		var w1 := _put(Vector2(150, 0))
		_set_hp(w1, 0.1)
		var w2 := _put(Vector2(150, 100))
		_set_hp(w2, 0.1)
		var w3 := _put(Vector2(250, 100))
		_set_hp(w3, 0.1)
		var b3 := _hp(w3)
		_shots.call("fire", _move("dragon-pulse"), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(150)
		if muda:
			_check(_hp(w3) < b3, "P4: com a Muda completa o pulso salta mais uma vez")
		else:
			_check(_hp(w3) == b3, "P4: sem a Muda um salto só")
		_shots.set("owner_node", null)
	# A Muda (0,8 s) é renovada pelo salto: passa de 0,9 s.
	_reset()
	_shots.set("owner_node", _player)
	_player.set("shed_n", 3)
	_player.set("shed_t", 0.8)
	var a := _put(Vector2(150, 0))
	_set_hp(a, 0.1)
	var b := _put(Vector2(150, 100))
	_set_hp(b, 0.1)
	_shots.call("fire", _move("dragon-pulse"), Vector2.ZERO, 0.0, D, Color.WHITE)
	var top := 0.0
	for k in 120:
		await _wait(1)
		top = maxf(top, float(_player.get("shed_t")))
	_check(top > 0.9, "P4: o salto renova a Muda (máx %s)" % top)
	_shots.set("owner_node", null)


## P5: cada acúmulo da Dança encurta a recarga do bote da Garra.
func _p5() -> void:
	var cd := []
	for stacks in [0, 4]:
		_reset()
		_stack("dragon-dance", stacks)
		var weak := _put(Vector2(40, 0))
		_set_hp(weak, 0.2)
		var prey := _put(Vector2(-100, 0))
		_set_hp(prey, 0.05)
		_cast(_move("dragon-claw", true))
		cd.append(float(_area.get("_pounce_ready")) - float(_area.get("_clock_fx")))
	_check(is_equal_approx(cd[0], 1.2), "P5: sem a Dança a recarga é 1,2 s (%s)" % cd[0])
	_check(is_equal_approx(cd[1], 0.8), "P5: 4 acúmulos: 0,8 s (%s)" % cd[1])
	await _wait(1)


## P6: cada acúmulo da Alma encurta o cansaço do Enfado.
func _p6() -> void:
	for stacks in [0, 3, 5]:
		_reset()
		_stack("clangorous-soul", stacks)
		_check(int((_player.get("buffs") as RefCounted).call("stacks_of", &"clangorous-soul")) == stacks, "P6: %d acúmulos da Alma" % stacks)
		_put(Vector2(30, 0))
		_cast(_move("outrage"))
		await _wait(125)
		var t := float(_player.get("tire_t"))
		if stacks == 0:
			_check(t > 0.5, "P6: sem a Alma o cansaço é cheio (%s)" % t)
		elif stacks == 3:
			_check(t > 0.0 and t < 0.5, "P6: 3 acúmulos: cansaço de ~0,4 s (%s)" % t)
		else:
			_check(t == 0.0, "P6: 5 acúmulos: sem cansaço (%s)" % t)


## P7: com as Dracoflechas equipadas e em voo, os fragmentos do Meteoro não escolhem a mesma presa.
func _p7() -> void:
	for with in [false, true]:
		_reset()
		if with:
			_equip_quiet("dragon-darts")
		var a := _put(Vector2(100, 0))
		_set_hp(a, 0.3)
		var b := _put(Vector2(110, 20))
		_set_hp(b, 0.6)
		_shots.call("fire", _move("dragon-darts", false, {"count": 1}), Vector2.ZERO, 0.0, D, Color.WHITE)
		_cast(_move("draco-meteor", true))
		await _wait(100)
		var first: Vector2 = _combat.call("pos", int((_area.get("_prey_out") as PackedInt32Array)[0]))
		if with:
			_check(first.distance_to(_pos(b)) < 1.0, "P7: o fragmento vai ao outro ferido (%s)" % first)
		else:
			_check(first.distance_to(_pos(a)) < 1.0, "P7: sem as Dracoflechas o fragmento vai ao mais ferido (%s)" % first)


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
