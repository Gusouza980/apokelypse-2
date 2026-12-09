extends SceneTree

## Terreno e golpes de Terra de projétil e corpo a corpo (plano 2026-12-05-golpes-terra, T2; web: combat-ground.js
## terrain, mudMiss, mudBomb, bonePlant, boneTip): primitiva, limites, Tiro de Lama, Bomba de Lama, Ossomerangue e
## Clava de Osso, com as evoluções.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_root_t2.gd

const BIG := 100000.0
const D := 100.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _terrain: RefCounted
var _shots: Node
var _moves: Dictionary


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
	_terrain = _combat.get("terrain")
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	await _primitive()
	_caps()
	await _mud_shot()
	await _mud_bomb()
	await _bonemerang()
	await _bone_club()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ROOT_T2_OK")
		quit()
	_done = true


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
		var mods: Dictionary = m["evo_mods"]
		for key: String in mods:
			if key == "dmg":
				continue
			m[key] = int(m.get(key, 0)) + int(mods[key]) if key == "count" else mods[key]
	m["cat"] = ""
	m.merge(extra, true)
	return m


func _primitive() -> void:
	_clear()
	var prof := int(_combat.call("profile", _move("mud-shot", false, {"id": "terrain-test", "slow": 0.0})))
	var hurt := _put(Vector2(400, 0))
	var held := _put(Vector2(400, 300))
	_terrain.call("add", Vector2(400, 0), 30.0, 1.3, 1, 0.35, 10.0, prof, "teste")
	_terrain.call("add", Vector2(400, 300), 30.0, 1.3, 2, 0.0, 0.0, prof, "teste")
	await _wait(8)
	_check(_lost(hurt) == 0.0, "o primeiro tique é em 0,2 s")
	await _wait(8)
	_check(_lost(hurt) == 10.0 and _root_of(hurt) == 1, "primeiro tique fere e prende: %s, %d" % [_lost(hurt), _root_of(hurt)])
	_check(_lost(held) == 0.0 and _root_of(held) == 2, "terreno sem dano só prende: %d" % _root_of(held))
	var slows: PackedFloat64Array = _horde.get("slow")
	_check(is_equal_approx(slows[_i(hurt)], 0.35), "o terreno atrasa: %s" % slows[_i(hurt)])
	await _wait(80)
	# Tiques em 0,2, 0,7 e 1,2: com o Ancorado crescendo, 10 + 10,5 + 11 (arredondados no dano).
	_check(_lost(hurt) >= 30.0 and _lost(hurt) <= 33.0 and _root_of(hurt) == 3, "3 tiques em 1,3 s: %s, %d" % [_lost(hurt), _root_of(hurt)])
	_check(int(_terrain.get("count")) == 0, "o terreno acaba: %d" % int(_terrain.get("count")))


func _caps() -> void:
	_terrain.call("reset")
	for k in 8:
		_terrain.call("add", Vector2(k, 0), 10.0, 5.0, 1, 0.0, 0.0, -1, "teste")
	_check(int(_terrain.get("count")) == 6, "6 por lado: %d" % int(_terrain.get("count")))
	var lowest := 1.0e9
	var at: PackedVector2Array = _terrain.get("pos")
	for k in 6:
		lowest = minf(lowest, at[k].x)
	_check(lowest == 2.0, "o mais velho sai primeiro: %s" % lowest)
	for k in 14:
		_terrain.call("add", Vector2(k, 50), 10.0, 5.0, 1, 0.0, 0.0, -1, "teste", 1, -1.0, 1)
	_check(int(_terrain.get("count")) == 18, "estacas à parte, 12: %d" % int(_terrain.get("count")))
	_combat.set("by_ally", true)
	_terrain.call("add", Vector2(0, 90), 10.0, 5.0, 1, 0.0, 0.0, -1, "teste")
	_combat.set("by_ally", false)
	_check(int(_terrain.get("count")) == 19, "o companheiro não tira vaga do jogador")
	_terrain.call("reset")


func _mud_shot() -> void:
	_clear()
	_shots.call("fire", _move("mud-shot"), Vector2(0, -200), 0.0, D, Color.WHITE, 0)
	await _wait(75)
	_check(int(_terrain.get("count")) == 0, "sem evolução a gota não deixa poça")
	_shots.call("fire", _move("mud-shot", true), Vector2(0, -200), 0.0, D, Color.WHITE, 0)
	await _wait(64)
	var n := int(_terrain.get("count"))
	var r: PackedFloat32Array = _terrain.get("radius")
	var dmg: PackedFloat32Array = _terrain.get("dmg")
	var life: PackedFloat32Array = _terrain.get("life")
	_check(n >= 4 and n <= 6, "gotas que erram viram poça (teto 6): %d" % n)
	_check(n > 0 and r[0] == 22.0 and dmg[0] == 25.0 and life[0] == 2.5, "poça de lama: %s %s %s" % [r[0], dmg[0], life[0]])
	_terrain.call("reset")


func _mud_bomb() -> void:
	for evo in [false, true]:
		_clear()
		var a := _put(Vector2(400, -100))
		var b := _put(Vector2(412, -70))
		var far := _put(Vector2(500, -100))
		_shots.set("count", 0)
		_shots.call("fire", _move("mud-bomb", evo, {"count": 1, "spread": 0.0}), Vector2(340, -100), 0.0, D, Color.WHITE, 0)
		var waited := 0
		while int(_terrain.get("count")) == 0 and waited < 60:
			await _wait(1)
			waited += 1
		_check(_lost(a) == D, "o atingido leva só o tiro: %s" % _lost(a))
		_check(_lost(b) == 75.0 and _lost(far) == 0.0, "em volta 75%%, longe nada: %s, %s" % [_lost(b), _lost(far)])
		var r: PackedFloat32Array = _terrain.get("radius")
		var life: PackedFloat32Array = _terrain.get("life")
		var dmg: PackedFloat32Array = _terrain.get("dmg")
		var slow: PackedFloat32Array = _terrain.get("slow")
		var area := float(_combat.call("area_of", _player, _moves["mud-bomb"]))
		var want_r := 48.0 * area * (1.28 if evo else 0.85)
		_check(int(_terrain.get("count")) == 1 and absf(r[0] - want_r) < 0.1 and life[0] == (4.0 if evo else 2.5), "poça (%s): %s %s" % [evo, r[0], life[0]])
		_check(dmg[0] == 20.0 and is_equal_approx(slow[0], 0.35), "poça fere 20% e atrasa 35%")
		_check(int(_shots.get("count")) == (4 if evo else 0), "grumos (%s): %d" % [evo, int(_shots.get("count"))])
		await _wait(40)
		_check(int(_shots.get("count")) == 0 and int(_terrain.get("count")) == 1, "os grumos não estouram: %d" % int(_terrain.get("count")))
		_terrain.call("reset")
	# Sem acerto, estoura no fim com o dano inteiro.
	_clear()
	_shots.call("fire", _move("mud-bomb", false, {"count": 1, "spread": 0.0}), Vector2(0, -250), 0.0, D, Color.WHITE, 0)
	await _wait(66)
	_check(int(_terrain.get("count")) == 1, "a bomba que não acerta deixa a poça")
	_terrain.call("reset")


func _bonemerang() -> void:
	for evo in [false, true]:
		_clear()
		_shots.set("count", 0)
		_shots.call("fire", _move("bonemerang", evo, {"count": 1}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
		await _wait(54)
		var vel: PackedVector2Array = _shots.get("vel")
		var pos: PackedVector2Array = _shots.get("pos")
		var spot := pos[0]
		_check(vel[0] == Vector2.ZERO and spot.x > 150.0, "o osso não cravou: %s em %s" % [vel[0], spot])
		var r: PackedFloat32Array = _terrain.get("radius")
		var life: PackedFloat32Array = _terrain.get("life")
		var dmg: PackedFloat32Array = _terrain.get("dmg")
		_check(int(_terrain.get("count")) == 1 and r[0] == 26.0 and is_equal_approx(life[0], 0.8) and dmg[0] == 35.0, "chão do osso cravado")
		await _wait(24)
		pos = _shots.get("pos")
		_check(pos[0] == spot and int(_shots.get("count")) == 1, "fica parado 0,8 s")
		await _wait(30)
		var n := int(_shots.get("count"))
		_check(n == (4 if evo else 1), "ao arrancar (%s): %d tiros" % [evo, n])
		pos = _shots.get("pos")
		_check(pos[0].distance_to(spot) > 20.0, "o osso volta")
		await _wait(120)
		_check(int(_shots.get("count")) == 0, "o osso chega e some: %d" % int(_shots.get("count")))
		_terrain.call("reset")


func _bone_club() -> void:
	var area: Node = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	for evo in [false, true]:
		_clear()
		_shots.set("count", 0)
		var m := _move("bone-club", evo, {"id": "bone-club"})
		var reach := 78.0 * float(_combat.call("area_of", _player, m))
		var near := _put(Vector2(reach * 0.8, 0))
		var tip := _put(Vector2(reach * 0.8 + 43.0, 0))
		_player.set("aim", 0.0)
		area.call("cast", m, _player, D, Color.WHITE)
		_check(_lost(near) == D + 66.0, "golpe + estalo sísmico: %s" % _lost(near))
		_check(_lost(tip) == 60.0, "só o estalo alcança a ponta: %s" % _lost(tip))
		var pos: PackedVector2Array = _horde.get("pos")
		_check(pos[_i(tip)].x - (reach * 0.8 + 43.0) > 20.0, "o estalo empurra: %s" % pos[_i(tip)])
		_check(int(_shots.get("count")) == 0, "as pedras só saem no segundo golpe")
		var before := _lost(near) + _lost(tip)
		_put(Vector2(reach * 0.8, 0))
		await _wait(13)
		_check(int(_shots.get("count")) == (3 if evo else 0), "pedras (%s): %d" % [evo, int(_shots.get("count"))])
		if not evo:
			_check(_lost(near) + _lost(tip) == before, "sem evolução não há segundo golpe")
		await _wait(40)


func _clear() -> void:
	_terrain.call("reset")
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


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _root_of(h: int) -> int:
	return int(_combat.call("root_stacks", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
