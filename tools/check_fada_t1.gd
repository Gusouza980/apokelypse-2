extends SceneTree

## Fraqueza de Fada (plano 2026-12-07-golpes-fada, T1; web: type-status.js FIELD weak e outgoingMul): cada acerto de golpe de Fada soma 1
## acúmulo (teto 6, 4 s, renova), Fada recebe metade, golpes de outro tipo não aplicam, o inimigo causa max(0,55; 1 − 0,08 × acúmulos)
## do dano (contato da horda e dos nós), e o estado passa pelo swap-remove da horda.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_fada_t1.gd

const BIG := 100000.0
const D := 100.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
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
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	_player.set("crit_chance", 0.0)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	await _apply()
	await _cap_time()
	await _half()
	await _mul()
	await _swap()
	await _nodes()
	await _contact()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("FADA_T1_OK")
		quit()
	_done = true


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "fad-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _weak(h: int) -> int:
	return int((_horde.get("weak") as PackedInt32Array)[_i(h)])


func _left(h: int) -> float:
	return float((_horde.get("weak_left") as PackedFloat64Array)[_i(h)])


func _mulh(h: int) -> float:
	return float(_horde.call("weak_mul", _i(h)))


## Só golpes de Fada aplicam, 1 acúmulo por acerto (campo `weak` muda).
func _apply() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	var wind := _profile("fairy-wind", {})
	var ember := _profile("ember", {})
	var bite := _profile("bug-bite", {"infest": 0})
	_combat.call("strike", h, 1.0, "teste", ember)
	_combat.call("strike", h, 1.0, "teste", bite)
	_check(_weak(h) == 0, "golpes de outro tipo não aplicam Fraqueza")
	_combat.call("strike", h, 1.0, "teste", wind)
	_check(_weak(h) == 1, "um golpe de Fada soma 1 acúmulo (%s)" % _weak(h))
	_combat.call("strike", h, 1.0, "teste", wind)
	_check(_weak(h) == 2, "o segundo soma mais 1 (%s)" % _weak(h))
	var two := _profile("fairy-wind", {"weak": 2})
	_combat.call("strike", h, 1.0, "teste", two)
	_check(_weak(h) == 4, "`weak` 2 soma 2 (%s)" % _weak(h))
	_check(absf(_left(h) - 4.0) < 0.01, "dura 4 s (%s)" % _left(h))
	await _wait(1)


## Teto 6; renova a cada acerto; some depois de 4 s.
func _cap_time() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("weak_apply", h, 20)
	_check(_weak(h) == 6, "teto de 6 acúmulos (%s)" % _weak(h))
	await _wait(120) # 2 s
	_check(_weak(h) == 6 and _left(h) < 2.2 and _left(h) > 1.8, "2 s depois ainda tem (%s s)" % _left(h))
	_combat.call("weak_apply", h, 1)
	_check(absf(_left(h) - 4.0) < 0.01, "um acerto novo renova para 4 s (%s)" % _left(h))
	await _wait(250) # 4,17 s
	_check(_weak(h) == 0, "depois de 4 s some (%s)" % _weak(h))


## Fada recebe metade (ceil): 3 viram 2; 1 continua 1.
func _half() -> void:
	_clear()
	var fairy := _put(Vector2(400, 0))
	var flags: PackedInt32Array = _horde.get("flags")
	flags[_i(fairy)] |= int(_horde.FLAG_FAIRY) # o elenco do teste não tem Fada: marca o tipo à mão
	_horde.set("flags", flags)
	_combat.call("weak_apply", fairy, 3)
	_check(_weak(fairy) == 2, "Fada recebe metade de 3 = 2 (%s)" % _weak(fairy))
	_combat.call("weak_apply", fairy, 1)
	_check(_weak(fairy) == 3, "com 1 continua 1 (%s)" % _weak(fairy))
	var other := _put(Vector2(450, 0))
	_combat.call("weak_apply", other, 3)
	_check(_weak(other) == 3, "outro tipo recebe os 3 (%s)" % _weak(other))


## Multiplicador do dano causado: 1 − 0,08 × n, piso 0,55.
func _mul() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_check(_mulh(h) == 1.0, "sem Fraqueza causa 100%")
	_combat.call("weak_apply", h, 3)
	_check(absf(_mulh(h) - 0.76) < 0.0001, "3 acúmulos: 76%% (%s)" % _mulh(h))
	_combat.call("weak_apply", h, 3)
	_check(absf(_mulh(h) - 0.55) < 0.0001, "6 acúmulos: piso de 55%% (%s)" % _mulh(h))
	await _wait(1)


## O estado acompanha o inimigo que muda de posição no swap-remove.
func _swap() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	_combat.call("weak_apply", b, 4)
	_horde.call("hurt", _i(a), 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_check(_i(b) >= 0 and _weak(b) == 4 and _left(b) > 3.0, "depois do swap-remove o estado fica com quem o tem (%s)" % _weak(b))
	var c := _put(Vector2(500, 0))
	_check(_weak(c) == 0, "um inimigo novo nasce sem Fraqueza (%s)" % _weak(c))
	await _wait(1)


## Nós (selvagens, chefes).
func _nodes() -> void:
	_clear()
	var boss := Node2D.new()
	boss.set_script(load("res://scripts/wild_enemy.gd"))
	_scene.add_child(boss)
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info := {}
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	boss.call("setup", info)
	boss.global_position = Vector2(400, 300)
	boss.set_process(false)
	boss.set_physics_process(false)
	var ref := int(_combat.call("ref_of", boss))
	_check(int(_combat.call("weak_stacks", ref)) == 0 and absf(float(boss.call("weak_mul")) - 1.0) < 0.0001, "nó: sem Fraqueza")
	_combat.call("weak_apply", ref, 4)
	_check(int(_combat.call("weak_stacks", ref)) == 4, "nó: 4 acúmulos")
	_check(absf(float(boss.call("weak_mul")) - 0.68) < 0.0001, "nó: 68%% (%s)" % boss.call("weak_mul"))
	_combat.call("weak_apply", ref, 10)
	_check(int(_combat.call("weak_stacks", ref)) == 6, "nó: teto 6")
	boss.free()
	_clear()
	await _wait(1)


## Contato real: o jogador perde menos vida com o inimigo fraco (6 acúmulos = 55%).
func _contact() -> void:
	_player.set("dev_god", false)
	var lost := []
	for weak in [0, 6]:
		_clear()
		_player.global_position = Vector2.ZERO
		_player.set("hp", float(_player.get("max_hp")))
		var h := _put(Vector2(0, 0), false)
		if weak > 0:
			_combat.call("weak_apply", h, weak)
		var before := float(_player.get("hp"))
		for k in 150:
			await physics_frame
			_player.global_position = Vector2.ZERO
			if _i(h) >= 0:
				var pos: PackedVector2Array = _horde.get("pos")
				pos[_i(h)] = Vector2.ZERO
				_horde.set("pos", pos)
				if weak > 0:
					_combat.call("weak_apply", h, weak)
			if float(_player.get("hp")) < before:
				break
		lost.append(before - float(_player.get("hp")))
	_player.set("dev_god", true)
	_check(float(lost[0]) > 0.0, "o contato machuca o jogador (%s)" % lost[0])
	_check(float(lost[1]) > 0.0 and absf(float(lost[1]) / float(lost[0]) - 0.55) < 0.12, "com 6 acúmulos o contato causa ~55%% (%s / %s)" % [lost[1], lost[0]])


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


func _put(at: Vector2, still := true, dex := 19) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", dex)), at))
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
