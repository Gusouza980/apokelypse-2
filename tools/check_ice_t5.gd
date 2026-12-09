extends SceneTree

## Os 7 pares do Gelo (plano 2026-12-08-golpes-gelo, T5), cada um com o par × sem o par: P1 Neve+Granizo, P2 Liofilização+Raio, P3 Estilhaço+Nevasca,
## P4 Nevasca+Neve, P5 Sopro+Avalanche, P6 Paisagem Nevada+Neve, P7 Velo Aurora+Liofilização.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ice_t5.gd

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
		print("ICE_T5_OK")
		quit()
	_done = true


func _equip(ids: Array) -> void:
	var bag := _player.get_node("MoveBag")
	(bag.get("moves") as Array).clear()
	(bag.get("buffs") as Array).clear()
	for id in ids:
		var m := _move(id, false)
		m["cd"] = 1.0e9 # equipado só para o par: não lança sozinho no teste
		if str(m.get("kind", "")) == "buff":
			(bag.get("buffs") as Array).append(m)
		else:
			(bag.get("moves") as Array).append(m)


func _buff(id: String, n: int) -> void:
	for k in n:
		(_player.get("buffs") as RefCounted).call("cast", _moves[id])


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("hp", float(_player.get("max_hp")))
	(_player.get("buffs") as RefCounted).call("clear")


func _unit(id: String, evo := false, extra := {}) -> Dictionary:
	return _move(id, evo, extra)


func _cold(h: int) -> int:
	return int(_combat.call("cold_stacks", h))


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _kind_count(k: int) -> int:
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for i in int(_area.get("count")):
		if kinds[i] == k:
			n += 1
	return n


## P1 Neve em Pó + Granizo: a bola que cai dentro do raio da Neve soma +2 de Frio.
func _p1() -> void:
	var got := []
	for with in [false, true]:
		_reset()
		_equip(["powder-snow"] if with else [])
		var hs := []
		for k in 5:
			hs.append(_put(Vector2(40 + 8 * k, -10 + 5 * k)))
		_cast(_unit("hail"))
		await _wait(120)
		var total := 0
		for h: int in hs:
			total += _cold(h)
		got.append(total)
	_check(int(got[1]) > int(got[0]), "P1: com a Neve equipada o Granizo põe mais Frio (%s x %s)" % [got[1], got[0]])


## P2 Liofilização + Raio de Gelo: com a Liofilização equipada o Raio (especial) também gasta o quebradiço e bate ×1,25.
func _p2() -> void:
	var r := []
	for with in [false, true]:
		_reset()
		_equip(["freeze-dry"] if with else [])
		var h := _put(Vector2(400, 0))
		_combat.call("cold", h, 8)
		var prof := _profile_of("ice-beam")
		var before := _lost(h)
		_combat.call("strike", h, 1000.0, "teste", prof)
		r.append(_lost(h) - before)
	_check(absf(float(r[1]) / float(r[0]) - 1.25) < 0.05, "P2: o Raio bate ×1,25 com a Liofilização (×%s)" % (float(r[1]) / float(r[0])))


## P3 Estilhaço de Gelo + Nevasca: com a Nevasca equipada o estilhaço vai primeiro a quem tem Frio, mesmo mais longe.
func _p3() -> void:
	var r := []
	for with in [false, true]:
		_reset()
		_equip(["blizzard"] if with else [])
		var near := _put(Vector2(100, 0))
		var cold := _put(Vector2(-250, 0))
		_combat.call("cold", cold, 2)
		_shots.call("fire", _unit("ice-shard", false, {"count": 1}), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(70)
		r.append(_lost(cold) > _lost(near))
	_check(not bool(r[0]) and bool(r[1]), "P3: o estilhaço vai ao que tem Frio só com a Nevasca (%s)" % [r])


## P4 Nevasca + Neve em Pó: com a Nevasca equipada cada pulso da Neve soma 2 de Frio em vez de 1.
func _p4() -> void:
	var r := []
	for with in [false, true]:
		_reset()
		_equip(["blizzard"] if with else [])
		var h := _put(Vector2(40, 0))
		_cast(_unit("powder-snow"))
		r.append(_cold(h))
	_check(int(r[0]) == 1 and int(r[1]) == 2, "P4: a Neve soma %s de Frio com a Nevasca e %s sem (esperado 2 e 1)" % [r[1], r[0]])


## P5 Sopro Gélido + Avalanche: o Sopro em quem está congelado solta uma avalanche menor: fere os vizinhos.
func _p5() -> void:
	var r := []
	for with in [false, true]:
		_reset()
		_equip(["avalanche"] if with else [])
		var frozen := _put(Vector2(400, 0))
		var next := _put(Vector2(440, 0))
		_combat.call("cold", frozen, 8)
		var prof := _profile_of("frost-breath")
		_combat.call("strike", frozen, 1000.0, "teste", prof)
		await _wait(5)
		r.append(_lost(next))
	_check(float(r[0]) == 0.0 and float(r[1]) > 0.0, "P5: a avalanche menor fere o vizinho só com a Avalanche equipada (%s)" % [r])


## P6 Paisagem Nevada + Neve em Pó: cada acúmulo do potenciador soma 6% ao raio da Neve (a Neve base: 76 px).
func _p6() -> void:
	var r := []
	for stacks in [0, 4]:
		_reset()
		_equip([])
		(_player.get("buffs") as RefCounted).call("clear")
		_buff("snowscape", stacks)
		var h := _put(Vector2(104, 0))
		_cast(_unit("powder-snow"))
		r.append(_cold(h))
	_check(int(r[0]) == 0 and int(r[1]) >= 1, "P6: com 4 acúmulos o raio chega mais longe (%s x %s)" % [r[1], r[0]])


## P7 Velo Aurora + Liofilização: cada acúmulo soma 0,1 s ao congelamento.
func _p7() -> void:
	var r := []
	for stacks in [0, 3]:
		_reset()
		_equip([])
		_buff("aurora-veil", stacks)
		var h := _put(Vector2(100, 0), false)
		_cast(_unit("freeze-dry"))
		await _wait(40)
		var left := float((_horde.get("stun") as PackedFloat64Array)[_i(h)])
		r.append(left)
	_check(float(r[1]) - float(r[0]) > 0.2, "P7: 3 acúmulos somam ~0,3 s (%s x %s)" % [r[1], r[0]])


func _profile_of(id: String) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": id}, true)
	return int(_combat.call("profile", m))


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
