extends SceneTree

## Golpes de Terra de areia, mergulho e estacas (plano 2026-12-05-golpes-terra, T4; web: combat-ground.js sandTomb,
## sandCollapse, sandField, dig, digEmerge, arrowRain, arrowLand): Tumba de Areia, Campo de Areia, Cavar e Mil Flechas.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_root_t4.gd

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
var _recenter := true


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
	await _tomb()
	await _field()
	await _dig()
	await _arrows()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ROOT_T4_OK")
		quit()
	_done = true


func _count(k: int) -> int:
	var kinds: PackedInt32Array = _area.get("kind")
	var n := 0
	for i in int(_area.get("count")):
		if kinds[i] == k:
			n += 1
	return n


func _tomb() -> void:
	for evo in [false, true]:
		_clear()
		_area.set("count", 0)
		var a := _put(Vector2(150, 0))
		var extra := {"id": "sand-tomb"}
		if evo:
			extra.merge({"twin": 0.8, "collapseTerrain": 3.0}, true)
		_cast(_move("sand-tomb", false, extra))
		await _wait(5)
		_check(_count(2) == 1, "um poço (kind VORTEX = 2): %d" % _count(2))
		if evo:
			await _wait(52)
			_check(_count(2) == 2, "o segundo poço abre 0,8 s depois: %d" % _count(2))
		await _wait(141 if evo else 140)
		var before := _lost(a)
		_check(_root_of(a) >= 4, "ancora 2 por tique: %d" % _root_of(a))
		await _wait(12 if evo else 20)
		var jump := _lost(a) - before
		_check(jump >= 250.0 and _count(2) == 0, "desaba ao fechar (×2,5 ou mais): %s, poços %d" % [jump, _count(2)])
		_check(int(_terrain.get("count")) == (2 if evo else 0), "terreno do desabamento (%s): %d" % [evo, int(_terrain.get("count"))])
		if evo and int(_terrain.get("count")) > 0:
			var life: PackedFloat32Array = _terrain.get("life")
			var dmg: PackedFloat32Array = _terrain.get("dmg")
			_check(life[0] == 3.0 and is_equal_approx(dmg[0], 30.0), "terreno de 3 s a 30%%: %s %s" % [life[0], dmg[0]])
		_terrain.call("reset")


func _field() -> void:
	for evo in [false, true]:
		_clear()
		_area.set("count", 0)
		var near: Array[int] = [_put(Vector2(200, 0)), _put(Vector2(215, 10)), _put(Vector2(230, -10))]
		var loner := _put(Vector2(-250, 0))
		var m := _move("sand-field", false, {"id": "sand-field"})
		if evo:
			m.merge({"twin": 1, "collapse": 2}, true)
		_cast(m)
		_check(int(_terrain.get("count")) == (2 if evo else 1), "zona (%s): %d" % [evo, int(_terrain.get("count"))])
		var pos: PackedVector2Array = _terrain.get("pos")
		_check(pos[0].distance_to(Vector2(215, 0)) < 5.0, "no centro do grupo: %s" % pos[0])
		var r: PackedFloat32Array = _terrain.get("radius")
		_check(r[0] == 96.0, "raio 96: %s" % r[0])
		await _wait(16)
		_check(_lost(near[0]) == D and _root_of(near[0]) == 1 and _lost(loner) == 0.0, "primeiro tique: %s, %d, %s" % [_lost(near[0]), _root_of(near[0]), _lost(loner)])
		if not evo:
			continue
		pos = _terrain.get("pos")
		_check(pos[1].distance_to(_player.global_position) < 1.0, "a segunda zona segue o jogador")
		_check(is_equal_approx((_terrain.get("radius") as PackedFloat32Array)[1], 96.0 * 0.8), "segunda zona 80%%")
		await _wait(270)
		var before := _lost(near[0])
		await _wait(40)
		_check(int(_terrain.get("count")) == 0 and _lost(near[0]) - before >= 200.0, "ao expirar desaba ×2: %s" % (_lost(near[0]) - before))


func _dig() -> void:
	_recenter = false
	for evo in [false, true]:
		_clear()
		_shots.set("count", 0)
		_player.global_position = Vector2.ZERO
		var group: Array[int] = [_put(Vector2(150, 40)), _put(Vector2(160, 50)), _put(Vector2(170, 30))]
		var close := _put(Vector2(30, 0))
		var m := _move("dig", false, {"id": "dig"})
		if evo:
			m.merge({"entry": 1, "rocks": 6}, true)
		_cast(m)
		_check(float(_player.get("_hurt_cd")) >= 0.45, "invulnerável: %s" % _player.get("_hurt_cd"))
		_check(float(_player.get("hide_t")) > 0.2, "some sob a terra")
		_check(_lost(close) == (60.0 if evo else 0.0), "estalo de entrada só evoluído: %s" % _lost(close))
		await _wait(1)
		_check(_player.global_position.distance_to(Vector2.ZERO) < 1.0, "ainda não saiu")
		await _wait(20)
		var spot := _player.global_position
		_check(spot.distance_to(Vector2(160, 40)) < 12.0, "sai no centro do grupo: %s" % spot)
		_check((_lost(group[0]) == D or evo and _lost(group[0]) > D) and _lost(group[2]) >= D and _root_of(group[0]) >= 2, "área sísmica com Ancorado 2: %s, %d" % [_lost(group[0]), _root_of(group[0])])
		_check(float(_player.get("hide_t")) == 0.0, "reaparece")
		_check((_lost(group[0]) > D) == evo, "as rochas saem só evoluído (%s): %s" % [evo, _lost(group[0])])
	# Sem grupo: avança na mira.
	_clear()
	_player.global_position = Vector2.ZERO
	_cast(_move("dig", false, {"id": "dig"}))
	await _wait(22)
	_check(_player.global_position.x > 100.0 and absf(_player.global_position.y) < 5.0, "sem grupo, avança na mira: %s" % _player.global_position)
	_player.global_position = Vector2.ZERO
	_recenter = true


func _arrows() -> void:
	for evo in [false, true]:
		_clear()
		_area.set("count", 0)
		_terrain.call("reset")
		_player.global_position = Vector2.ZERO
		var a := _put(Vector2(160, 0))
		var m := _move("thousand-arrows", false, {"id": "thousand-arrows"})
		if evo:
			m.merge({"rows": 2, "linger": 1.5}, true)
		_cast(m)
		var kinds: PackedInt32Array = _area.get("kind")
		var at: PackedVector2Array = _area.get("at")
		var xs: Array[float] = []
		for i in int(_area.get("count")):
			if kinds[i] == 5 and absf(at[i].y) < 1.0:
				xs.append(at[i].x)
		xs.sort()
		_check(not evo and xs.size() == 5 and absf(xs[0] - 60.0) < 0.1 and absf(xs[4] - 260.0) < 0.1 or evo, "5 estacas de 60 a 260: %s" % [xs])
		_check(_count(5) == (10 if evo else 5), "filas (%s): %d" % [evo, _count(5)])
		if evo:
			var offs := 0
			for i in int(_area.get("count")):
				if kinds[i] == 5 and absf(absf(at[i].y) - 26.0) < 0.1:
					offs += 1
			_check(offs == 10, "duas filas a ±26: %d" % offs)
		await _wait(50)
		_check(_lost(a) >= D and _root_of(a) >= 1, "a estaca fere e ancora: %s, %d" % [_lost(a), _root_of(a)])
		await _wait(8)
		if evo:
			_check(int(_terrain.get("count")) >= 8, "estacas cravadas (%s): %d" % [evo, int(_terrain.get("count"))])
			var life: PackedFloat32Array = _terrain.get("life")
			var grp: PackedByteArray = _terrain.get("group")
			_check(life[0] == 1.5 and grp[0] == 1, "ficam 1,5 s no grupo das estacas")
		else:
			_check(int(_terrain.get("count")) == 0, "sem evolução não fica")


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _wait(ticks: int) -> void:
	for k in ticks:
		await physics_frame
		if _player and _recenter:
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
