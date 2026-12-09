extends SceneTree

## Evoluções próprias dos 5 golpes de Gelo (plano 2026-12-08-golpes-gelo, T3): cristal do Raio (Nevasca), onda do Vento Gelado, campo do Alude,
## cone do Carambano contra quem tem Frio e estilhaços do Frio Polar. Cada uma contra o controle sem a regra.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ice_t3.gd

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
	await _crystal()
	await _wave()
	await _field()
	await _crack()
	await _polar()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ICE_T3_OK")
		quit()
	_done = true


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


## Nevasca: o cristal no fim do raio estoura 1,5 s depois e soma 3 de Frio (1 do golpe + 2 do cristal) em quem está perto dele, fora da linha do raio.
func _crystal() -> void:
	for evo in [false, true]:
		_reset()
		var near := _put(Vector2(250, 40))
		_cast(_unit("ice-beam", evo))
		await _wait(30)
		_check(_cold(near) == 0 and _lost(near) == 0.0, "o cristal ainda não estourou aos 0,5 s (%s, evo %s)" % [_cold(near), evo])
		await _wait(80)
		if evo:
			_check(_lost(near) > 0.0 and _cold(near) >= 3, "Nevasca: o cristal estourou e deixou 3 de Frio (%s)" % _cold(near))
		else:
			_check(_lost(near) == 0.0 and _cold(near) == 0, "sem evolução não há cristal (%s)" % _cold(near))


## Vento Gelado: a 3ª pulsação manda uma onda além do raio da aura (+2 de Frio); as duas primeiras, não.
func _wave() -> void:
	for evo in [false, true]:
		_reset()
		_area.get("_beats").clear()
		var inner := _put(Vector2(30, 0))
		var outer := _put(Vector2(135, 0))
		for k in 2:
			_cast(_unit("powder-snow", evo))
		_check(_cold(outer) == 0 and _lost(outer) == 0.0, "as duas primeiras pulsações não alcançam o de fora (%s, evo %s)" % [_cold(outer), evo])
		_cast(_unit("powder-snow", evo))
		if evo:
			_check(_lost(outer) > 0.0 and _cold(outer) >= 3, "Vento Gelado: a 3ª pulsação manda a onda (+1 +2 de Frio) (%s)" % _cold(outer))
			_check(_cold(inner) >= 5, "e o de dentro leva 3 pulsos + 2 da onda (%s)" % _cold(inner))
		else:
			_check(_cold(outer) == 0, "sem evolução não há onda (%s)" % _cold(outer))


## Alude: onde a bola cai fica um campo de gelo (poça) por uns 2 s; sem evolução não fica nada.
func _field() -> void:
	for evo in [false, true]:
		_reset()
		var hs := []
		for k in 4:
			hs.append(_put(Vector2(60 + 25 * k, -30 + 20 * k)))
		_cast(_unit("hail", evo))
		var peak := 0
		for k in 150:
			await physics_frame
			_player.global_position = Vector2.ZERO
			peak = maxi(peak, _kind_count(_area.PATCH))
		if evo:
			_check(peak >= 1, "Alude: a bola deixa campo de gelo (%s)" % peak)
			await _wait(150)
			_check(_kind_count(_area.PATCH) == 0, "e o campo some depois de uns 2 s (%s)" % _kind_count(_area.PATCH))
		else:
			_check(peak == 0, "sem evolução não há campo (%s)" % peak)


## Carambano: o estilhaço que acerta quem tem 4 de Frio ou mais se parte em cone e fere o de trás; com menos Frio, não.
func _crack() -> void:
	for cold in [0, 3]:
		_reset()
		var front := _put(Vector2(120, 0))
		var back := _put(Vector2(190, 0))
		if cold > 0:
			_combat.call("cold", front, cold)
		_shots.call("fire", _unit("ice-shard", true, {"count": 1, "crack": 4}), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(40)
		if cold == 3:
			_check(_lost(back) > 0.0, "Carambano: com 4 de Frio depois do acerto o estilhaço se parte e fere o de trás (%s)" % _lost(back))
		else:
			_check(_lost(back) == 0.0, "com pouco Frio o estilhaço não se parte (%s)" % _lost(back))


## Frio Polar: quem a Liofilização congela explode quando o congelamento acaba; sem evolução não há explosão.
func _polar() -> void:
	for evo in [false, true]:
		_reset()
		var h := _put(Vector2(100, 0))
		_cast(_unit("freeze-dry", evo))
		await _wait(60)
		var early := _lost(h)
		await _wait(150)
		var late := _lost(h)
		_check(early > 0.0, "a Liofilização feriu na hora (%s)" % early)
		if evo:
			_check(late > early * 1.15, "Frio Polar: a explosão veio depois do congelamento (%s -> %s)" % [early, late])
		else:
			_check(absf(late - early) < 0.5, "sem evolução não há explosão (%s -> %s)" % [early, late])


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
