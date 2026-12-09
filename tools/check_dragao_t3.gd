extends SceneTree

## Evoluções dos golpes de Dragão (plano 2026-12-06-golpes-dragao, T3): ramos da Fúria, brasas do Sopro, bote da Garra, rugido do
## Enfado, fragmentos que explodem do Meteoro, saltos e perfuração do Pulso, volta da Cauda, escamas que furam com a Muda completa
## e fendas em cruz do Corte Vacío, cada uma com a forma normal ao lado.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dragao_t3.gd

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
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _fork()
	await _curtain()
	await _pounce()
	await _roar()
	await _frag_blast()
	await _leaps()
	await _tail_back()
	await _scale_pierce()
	await _cross()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DRAGAO_T3_OK")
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
	var combo: PackedInt32Array = _area.get("_combo")
	combo.fill(0)
	_area.set("_combo", combo)


func _fork() -> void:
	for evo in [false, true]:
		_reset()
		var on_line := _put(Vector2(100, 0))
		var a := _put(Vector2(100, 60)) # fora do raio, a 60 px da linha: ferido pela metade
		_set_hp(a, 0.5)
		var b := _put(Vector2(100, -60)) # 10% perdidos
		_set_hp(b, 0.9)
		var c := _put(Vector2(100, -70)) # vida cheia: o terceiro candidato, fica de fora
		var far := _put(Vector2(100, 120)) # a mais de 80 px da linha
		_set_hp(far, 0.2)
		var base_a := _hp(a)
		var base_b := _hp(b)
		var base_far := _hp(far)
		_cast(_move("dragon-rage", evo))
		await _wait(2)
		_check(_lost(on_line) >= 100.0, "o raio acerta quem está na linha (evo %s)" % evo)
		if evo:
			_check(is_equal_approx(base_a - _hp(a), 105.0), "ramo no mais ferido: 60 × 1,75 (woundK 2) = 105 (%s)" % (base_a - _hp(a)))
			_check(is_equal_approx(base_b - _hp(b), 69.0), "ramo no segundo: 60 × 1,15 = 69 (%s)" % (base_b - _hp(b)))
			_check(_lost(c) == 0.0, "só 2 ramos: o de vida cheia fica de fora (%s)" % _lost(c))
			_check(base_far == _hp(far), "a mais de 80 px da linha não recebe ramo")
		else:
			_check(base_a == _hp(a) and base_b == _hp(b), "sem a evolução não há ramos")


func _curtain() -> void:
	_reset()
	_shots.call("fire", _move("dragon-breath"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(60)
	_check(_embers() == 0, "sem a evolução, nenhuma brasa (%s)" % _embers())
	_reset()
	_shots.call("fire", _move("dragon-breath", true), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(45)
	var n := _embers()
	_check(n > 0 and n <= 24, "as baforadas que chegam ao fim viram brasas (%s)" % n)
	var spot := Vector2.ZERO
	var kinds: PackedInt32Array = _area.get("kind")
	var ats: PackedVector2Array = _area.get("at")
	for k in int(_area.get("count")):
		if kinds[k] == int(_area.EMBER):
			spot = ats[k]
			break
	var h := _put(spot + Vector2(6, 0))
	await _wait(40)
	_check(_lost(h) > 0.0, "a brasa fere quem a toca (%s)" % _lost(h))
	_check(bool(_combat.call("is_wounded", h)), "e deixa Ferida")
	await _wait(100)
	_check(_embers() == 0, "a brasa some em 1,2 s (%s)" % _embers())


func _pounce() -> void:
	for evo in [false, true]:
		_reset()
		var weak := _put(Vector2(40, 0)) # no arco, com menos de 30%
		_set_hp(weak, 0.2)
		var prey := _put(Vector2(-100, 0)) # o mais ferido de todos, atrás
		_set_hp(prey, 0.05)
		var before := _hp(prey)
		_cast(_move("dragon-claw", evo))
		if evo:
			_check(_player.global_position.x < -40.0, "a Garra evoluída salta para o mais ferido (x %s)" % _player.global_position.x)
			_check(_hp(prey) < before, "e rasga outra vez lá")
			var x1 := _player.global_position.x
			_set_hp(weak, 0.2)
			_player.global_position = Vector2.ZERO
			_cast(_move("dragon-claw", true))
			_check(_player.global_position.x == 0.0 or _player.global_position.x > -20.0 or is_equal_approx(_player.global_position.x, 0.0), "recarga de 1,2 s: não salta de novo (x %s, antes %s)" % [_player.global_position.x, x1])
		else:
			_check(_player.global_position.x == 0.0, "sem a evolução não salta (x %s)" % _player.global_position.x)
		await _wait(1)


func _roar() -> void:
	for evo in [false, true]:
		_reset()
		var h := _put(Vector2(85, 0)) # fora do giro, dentro do rugido (90)
		_cast(_move("outrage", evo))
		await _wait(130)
		if evo:
			_check(_lost(h) >= 150.0, "o rugido fere 150 (%s)" % _lost(h))
			_check(bool(_combat.call("is_wounded", h)), "e deixa Ferida")
			_check(_pos(h).x > 90.0, "e empurra para fora (x %s)" % _pos(h).x)
		else:
			_check(_lost(h) == 0.0, "sem a evolução não há rugido (%s)" % _lost(h))


func _frag_blast() -> void:
	for evo in [false, true]:
		_reset()
		for off: Vector2 in [Vector2(250, 0), Vector2(270, 10), Vector2(235, -12), Vector2(255, 25), Vector2(245, -28)]:
			_put(off)
		var far := _put(Vector2(380, 0))
		_set_hp(far, 0.5)
		var next_to := _put(Vector2(398, 0)) # vizinho do ferido, de vida cheia
		_cast(_move("draco-meteor", evo))
		await _wait(130)
		if evo:
			_check(is_equal_approx(_lost(next_to), 40.0), "o fragmento explode no vizinho: 40 (%s)" % _lost(next_to))
		else:
			_check(_lost(next_to) == 0.0, "sem a evolução o fragmento não explode (%s)" % _lost(next_to))


func _leaps() -> void:
	for evo in [false, true]:
		_reset()
		var w1 := _put(Vector2(150, 0))
		_set_hp(w1, 0.1)
		var w2 := _put(Vector2(150, 100))
		_set_hp(w2, 0.1)
		var w3 := _put(Vector2(250, 100))
		_set_hp(w3, 0.1)
		var b3 := _hp(w3)
		_shots.call("fire", _move("dragon-pulse", evo), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(150)
		if evo:
			_check(_hp(w3) < b3, "evoluído: mais saltos, chega ao terceiro")
		else:
			_check(_hp(w3) == b3, "forma normal: um salto só, o terceiro fica")


func _tail_back() -> void:
	for evo in [false, true]:
		_reset()
		var front := _put(Vector2(40, 0))
		var behind := _put(Vector2(-40, 0))
		_cast(_move("dragon-tail", evo))
		await _wait(30)
		_check(_lost(behind) > 0.0, "a cauda acerta atrás (evo %s)" % evo)
		if evo:
			_check(_lost(front) >= 70.0 and _lost(front) < 100.0, "a volta acerta à frente com 70%% (%s)" % _lost(front))
		else:
			_check(_lost(front) == 0.0, "sem a evolução não há volta (%s)" % _lost(front))


func _scale_pierce() -> void:
	for evo in [false, true]:
		for shed in [0, 3]:
			_reset()
			_shots.set("owner_node", _player)
			_player.set("shed_n", shed)
			_player.set("shed_t", 2.5)
			_shots.call("fire", _move("scale-shot", evo), Vector2.ZERO, 0.0, D, Color.WHITE)
			var pierce: PackedInt32Array = _shots.get("pierce")
			var want := 1 if (evo and shed == 3) else 0
			_check(int(_shots.get("count")) > 0 and pierce[0] == want, "escamas (evo %s, Muda %d): perfura %d (%s)" % [evo, shed, want, pierce[0]])
			_shots.set("owner_node", null)
			await _wait(1)


func _cross() -> void:
	_reset()
	_put(Vector2(150, 0))
	_cast(_move("spacial-rend"))
	_check(int(_area.get("count")) == 1, "forma normal: uma fenda")
	_reset()
	_put(Vector2(150, 0))
	_cast(_move("spacial-rend", true))
	_check(int(_area.get("count")) == 2, "evoluída: duas fendas em X")


func _embers() -> int:
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for k in int(_area.get("count")):
		if kinds[k] == int(_area.EMBER):
			n += 1
	return n


func _crit_at(h: int, prof: int) -> float:
	return float(_combat.call("crit_chance", h, prof))


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "dra2-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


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
