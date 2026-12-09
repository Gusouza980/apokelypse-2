extends SceneTree

## Golpes de Terra de chão e linha (plano 2026-12-05-golpes-terra, T3; web: combat-ground.js bulldoze, spikeAhead,
## minePop, tickMagnitude, drillStrike, drillEnd): Tremor, Espinhos, Magnitude e Corrida Perfurante, com as evoluções.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_root_t3.gd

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
	_terrain = _combat.get("terrain")
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _bulldoze()
	await _spikes()
	await _magnitude()
	await _drill()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ROOT_T3_OK")
		quit()
	_done = true


func _bulldoze() -> void:
	for evo in [false, true]:
		_clear()
		_shots.set("count", 0)
		(_area.get("_beats") as Dictionary).clear()
		var m := _move("bulldoze", evo, {"id": "bulldoze"})
		var k := float(_combat.call("area_of", _player, m))
		var near := _put(Vector2(60, 0))
		var out := _put(Vector2(80.0 * k + 30.0, 0))
		_cast(m)
		_check(_lost(near) == D and _lost(out) == 0.0, "pulso comum: %s, %s" % [_lost(near), _lost(out)])
		_cast(m)
		_check(_lost(near) == D * 2.0 + 5.0 and _pos(near).x == 60.0, "segundo pulso sem empurrar: %s" % _lost(near))
		var before := _lost(near)
		var from := _pos(out).x
		_cast(m)
		_check(_lost(near) - before == 240.0, "Sacudida sísmica ×2 em quem tem 2: %s" % (_lost(near) - before))
		_check(_lost(out) == 200.0 and _root_of(out) == 2, "Sacudida maior alcança mais e ancora 2: %s, %d" % [_lost(out), _root_of(out)])
		_check(absf(_pos(out).x - from - 13.84) < 0.1, "empurra 90: %s" % (_pos(out).x - from))
		_check(int(_shots.get("count")) == (6 if evo else 0), "estilhaços (%s): %d" % [evo, int(_shots.get("count"))])
		_clear()
		await _wait(40)
		var n := int(_terrain.get("count"))
		_check(n == (2 if evo else 0), "dois estilhaços deixam terreno (%s): %d" % [evo, n])
		if evo and n == 2:
			var r: PackedFloat32Array = _terrain.get("radius")
			var dmg: PackedFloat32Array = _terrain.get("dmg")
			_check(r[0] == 28.0 and is_equal_approx(dmg[0], 20.0), "terreno do estilhaço: %s %s" % [r[0], dmg[0]])


func _mine_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var kinds: PackedInt32Array = _area.get("kind")
	var at: PackedVector2Array = _area.get("at")
	for i in int(_area.get("count")):
		if kinds[i] == 6:
			out.append(at[i])
	return out


func _spikes() -> void:
	_clear()
	await _wait(2)
	_area.set("count", 0)
	var m := _move("spikes", false, {"id": "spikes"})
	_cast(m)
	var spots := _mine_spots()
	_check(spots.size() == 2, "2 espinhos: %d" % spots.size())
	for p in spots:
		_check(p.length() >= 109.9 and p.length() <= 150.1 and absf(absf(p.angle()) - 0.35) < 0.07, "à frente, em leque: %s %s" % [p.length(), p.angle()])
	var step := _put(spots[0])
	await _wait(26)
	_check(_lost(step) == D and _mine_spots().size() == 1, "estoura ao ser pisado: %s, %d" % [_lost(step), _mine_spots().size()])
	var r: PackedFloat32Array = _terrain.get("radius")
	var life: PackedFloat32Array = _terrain.get("life")
	var dmg: PackedFloat32Array = _terrain.get("dmg")
	_check(int(_terrain.get("count")) == 1 and r[0] == 40.0 and life[0] == 2.0 and dmg[0] == 0.0, "chão rachado")
	# Evoluído: a cadeia acende os outros, com Ancorado 2; no máximo 6.
	for count_ in [4, 9]:
		_clear()
		_area.set("count", 0)
		_cast(_move("spikes", true, {"id": "spikes", "count": count_}))
		spots = _mine_spots()
		var first := _put(spots[0])
		var last := _put(spots[1])
		await _wait(22)
		_check(_lost(first) >= D, "a primeira estourou")
		await _wait(30)
		var left := _mine_spots().size()
		_check(left == (0 if count_ == 4 else 3), "cadeia (%d): sobraram %d" % [count_, left])
		_check(_lost(last) > 0.0 and _root_of(last) >= 2, "elo da cadeia ancora 2: %s, %d" % [_lost(last), _root_of(last)])
	_area.set("count", 0)
	_terrain.call("reset")


func _magnitude() -> void:
	var took: Array[float] = []
	for evo in [false, true]:
		_clear()
		_shots.set("count", 0)
		_area.set("count", 0)
		var m := _move("magnitude", false, {"id": "magnitude", "magnitude": 0, "count": 1})
		if evo:
			m["lasca"] = 1
		var h := _put(Vector2(34, 0))
		_combat.call("anchor", h, 1)
		_cast(m)
		await _wait(30)
		took.append(_lost(h))
	_check(took[0] == 110.0, "onda sísmica em quem tem 1: %s" % took[0])
	_check(took[1] >= took[0] + 35.0, "a lasca soma dano: %s contra %s" % [took[1], took[0]])
	# Sem Ancorado antes, a onda não solta lasca.
	_clear()
	_area.set("count", 0)
	var fresh := _put(Vector2(34, 0))
	_cast(_move("magnitude", false, {"id": "magnitude", "magnitude": 0, "count": 1, "lasca": 1}))
	await _wait(30)
	_check(_lost(fresh) == 100.0, "sem Ancorado não há lasca: %s" % _lost(fresh))


## Dano esperado de `ticks` tiques da broca no mesmo alvo.
func _ramp(ticks: int) -> float:
	var total := 0.0
	for n in ticks:
		total += float(int(D * minf(2.2, 1.0 + 0.12 * n) * (1.0 + 0.05 * mini(6, n)) + 0.0001))
	return total


func _drill() -> void:
	var plain := 0.0
	for evo in [false, true]:
		_clear()
		_area.set("count", 0)
		var a := _put(Vector2(45, 0))
		var b := _put(Vector2(70, 0))
		var c := _put(Vector2(130, 0))
		_cast(_move("drill-run", evo, {"id": "drill-run", "radius": 110, "dur": 0.9}))
		for k in 75:
			_player.set("aim", 0.0)
			await _wait(1)
		if not evo:
			plain = _lost(a)
			var fits := false
			for ticks in range(9, 14):
				fits = fits or absf(plain - _ramp(ticks)) <= float(ticks)
			_check(fits, "a broca sobe o dano no mesmo alvo: %s (%s)" % [plain, _ramp(11)])
			_check(_lost(b) == 0.0 and _lost(c) == 0.0, "só o primeiro da linha: %s, %s" % [_lost(b), _lost(c)])
		else:
			_check(_lost(a) >= plain + 400.0, "estouro final nos dois: %s contra %s" % [_lost(a), plain])
			_check(_lost(b) >= plain + 400.0 and _root_of(b) == 6, "atravessa o segundo: %s, %d" % [_lost(b), _root_of(b)])
			_check(_lost(c) == 0.0, "o terceiro fica fora: %s" % _lost(c))


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)


func _pos(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]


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
