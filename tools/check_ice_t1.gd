extends SceneTree

## Frio, congelar e quebradiço do Gelo (plano 2026-12-08-golpes-gelo, T1; web: type-status.js FIELD cold, applyLocal, slowAdd, damageTakenMul): todo golpe de Gelo que não é
## buff soma 1 de Frio (teto 8, 3 s, Gelo recebe metade, +5% de lentidão por acúmulo); ao chegar a 8 congela 0,45 s (chefe × 0,35) e deixa quebradiço: o próximo golpe físico
## ou de Pedra bate ×1,25 e gasta o estado.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ice_t1.gd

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
	await _freeze()
	await _slow()
	await _brittle()
	await _swap()
	await _nodes()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ICE_T1_OK")
		quit()
	_done = true


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "ice-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _cold(h: int) -> int:
	return int((_horde.get("cold") as PackedInt32Array)[_i(h)])


func _cleft(h: int) -> float:
	return float((_horde.get("cold_left") as PackedFloat64Array)[_i(h)])


func _brit(h: int) -> int:
	return int((_horde.get("brittle") as PackedInt32Array)[_i(h)])


func _stun(h: int) -> float:
	return float((_horde.get("stun") as PackedFloat64Array)[_i(h)])


## Só golpe de Gelo que não é buff aplica Frio, 1 por acerto (campo `cold`).
func _apply() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	var ember := _profile("ember", {})
	var buff := _profile("snowscape", {})
	var beam := _profile("ice-beam", {})
	var shard := _profile("ice-shard", {})
	_combat.call("strike", h, 1.0, "teste", ember)
	_combat.call("strike", h, 1.0, "teste", buff)
	_check(_cold(h) == 0, "golpe de outro tipo e buff de Gelo não aplicam (%s)" % _cold(h))
	_combat.call("strike", h, 1.0, "teste", beam)
	_check(_cold(h) == 1, "um golpe de Gelo soma 1 (%s)" % _cold(h))
	_combat.call("strike", h, 1.0, "teste", shard)
	_check(_cold(h) == 2, "o Estilhaço (físico) também soma 1 (%s)" % _cold(h))
	var two := _profile("ice-beam", {"cold": 2})
	_combat.call("strike", h, 1.0, "teste", two)
	_check(_cold(h) == 4, "`cold` 2 soma 2 (%s)" % _cold(h))
	_check(absf(_cleft(h) - 3.0) < 0.01, "dura 3 s (%s)" % _cleft(h))
	_check(_cold(h) == int(_combat.call("cold_stacks", h)), "cold_stacks lê o mesmo valor")
	await _wait(1)


## Teto 8; renova e some em 3 s.
func _cap_time() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("cold", h, 3)
	await _wait(60)
	_check(_cold(h) == 3 and _cleft(h) < 2.1 and _cleft(h) > 1.9, "1 s depois ainda tem (%s, %s s)" % [_cold(h), _cleft(h)])
	_combat.call("cold", h, 1)
	_check(absf(_cleft(h) - 3.0) < 0.01, "um acerto novo renova para 3 s (%s)" % _cleft(h))
	await _wait(190)
	_check(_cold(h) == 0, "depois de 3 s some (%s)" % _cold(h))
	_clear()
	var c := _put(Vector2(400, 0))
	_combat.call("cold", c, 20)
	_check(_cold(c) == 8, "teto de 8 acúmulos (%s)" % _cold(c))


## Gelo recebe metade (ceil): 3 viram 2; 1 continua 1.
func _half() -> void:
	_clear()
	var ice := _put(Vector2(400, 0))
	var flags: PackedInt32Array = _horde.get("flags")
	flags[_i(ice)] |= int(_horde.FLAG_ICE)
	_horde.set("flags", flags)
	_combat.call("cold", ice, 3)
	_check(_cold(ice) == 2, "Gelo recebe metade de 3 = 2 (%s)" % _cold(ice))
	_combat.call("cold", ice, 1)
	_check(_cold(ice) == 3, "com 1 continua 1 (%s)" % _cold(ice))
	var other := _put(Vector2(450, 0))
	_combat.call("cold", other, 3)
	_check(_cold(other) == 3, "outro tipo recebe os 3 (%s)" % _cold(other))


## Ao chegar a 8 congela 0,45 s e deixa quebradiço; quem já estava no teto não congela de novo.
func _freeze() -> void:
	_clear()
	var h := _put(Vector2(400, 0), false)
	_combat.call("cold", h, 7)
	_check(_stun(h) <= 0.0 and _brit(h) == 0, "com 7 acúmulos ainda não congela (%s, %s)" % [_stun(h), _brit(h)])
	_combat.call("cold", h, 1)
	_check(absf(_stun(h) - 0.45) < 0.01, "com 8 congela por 0,45 s (%s)" % _stun(h))
	_check(_brit(h) == 1, "e fica quebradiço (%s)" % _brit(h))
	_horde.call("brittle_take", _i(h))
	_horde.get("stun")[_i(h)] = 0.0
	_combat.call("cold", h, 1)
	_check(_stun(h) <= 0.0 and _brit(h) == 0, "já no teto não congela de novo (%s, %s)" % [_stun(h), _brit(h)])


## +5% de lentidão por acúmulo: com 4 acúmulos anda 80% do que anda sem Frio.
func _slow() -> void:
	var moved := []
	for stacks in [0, 4]:
		_clear()
		_player.global_position = Vector2.ZERO
		var h := _put(Vector2(500, 0), false)
		var start := _pos(h)
		if stacks > 0:
			_combat.call("cold", h, stacks)
		for k in 30:
			await physics_frame
			_player.global_position = Vector2.ZERO
			if stacks > 0:
				_combat.call("cold", h, 0)
		moved.append(start.distance_to(_pos(h)))
	_check(float(moved[0]) > 10.0, "sem Frio o inimigo anda (%s)" % moved[0])
	var ratio := float(moved[1]) / float(moved[0])
	_check(ratio > 0.74 and ratio < 0.86, "com 4 acúmulos anda ~80%% (%s)" % ratio)


## Quebradiço: só golpe físico ou de Pedra gasta o estado e bate ×1,25; o especial passa por cima sem gastar.
func _brittle() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	var special := _profile("ember", {})
	var shard := _profile("ice-shard", {})
	var rock := _profile("rock-throw", {})
	var base := 5000.0
	_combat.call("strike", h, base, "teste", shard)
	var plain := _lost(h)
	_combat.call("cold", h, 8)
	var before := _lost(h)
	_combat.call("strike", h, base, "teste", special)
	var sp := _lost(h) - before
	_check(_brit(h) == 1, "o golpe especial não gasta o quebradiço (%s)" % _brit(h))
	before = _lost(h)
	_combat.call("strike", h, base, "teste", rock)
	var rk := _lost(h) - before
	_check(_brit(h) == 0, "o golpe de Pedra gasta o quebradiço (%s)" % _brit(h))
	_check(rk > sp * 1.1 and rk > 0.0, "e bate mais forte que o especial (%s x %s)" % [rk, sp])
	before = _lost(h)
	_combat.call("strike", h, base, "teste", rock)
	var rk2 := _lost(h) - before
	_check(absf(rk2 * 1.25 - rk) < rk * 0.03, "o segundo golpe já sem o bônus: %s x %s (razão 1,25)" % [rk, rk2])
	_check(plain > 0.0, "controle: um golpe físico sem quebradiço fere (%s)" % plain)
	await _wait(1)


## O estado acompanha o inimigo que muda de posição no swap-remove.
func _swap() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	_combat.call("cold", b, 8)
	_horde.call("hurt", _i(a), 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_check(_i(b) >= 0 and _cold(b) == 8 and _brit(b) == 1 and _cleft(b) > 2.5, "depois do swap-remove o estado fica com quem o tem (%s, %s)" % [_cold(b), _brit(b)])
	var c := _put(Vector2(500, 0))
	_check(_cold(c) == 0 and _brit(c) == 0 and _cleft(c) == 0.0, "um inimigo novo nasce limpo")
	await _wait(1)


## Nós: o selvagem congela 0,45 s; o chefe 0,16 s; o de Gelo leva metade; o quebradiço funciona.
func _nodes() -> void:
	_clear()
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info := {}
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	for mode in ["common", "boss", "ice"]:
		var n := Node2D.new()
		n.set_script(load("res://scripts/wild_enemy.gd"))
		_scene.add_child(n)
		if mode == "boss":
			n.add_to_group("boss")
		n.call("setup", info)
		if mode == "ice":
			n.set("_ice", true)
		n.global_position = Vector2(400, 300)
		n.set_process(false)
		n.set_physics_process(false)
		var ref := int(_combat.call("ref_of", n))
		_combat.call("cold", ref, 4)
		_check(int(_combat.call("cold_stacks", ref)) == (2 if mode == "ice" else 4), "nó %s: 4 acúmulos (%s)" % [mode, _combat.call("cold_stacks", ref)])
		_combat.call("cold", ref, 8)
		var st := float(n.get("stun_t"))
		match mode:
			"common":
				_check(absf(st - 0.45) < 0.01 and bool(n.get("brittle")), "nó comum: congela 0,45 s e fica quebradiço (%s)" % st)
				_check(bool(_combat.call("brittle_take", ref)) and not bool(_combat.call("brittle_take", ref)), "nó: o quebradiço gasta uma vez")
			"boss":
				_check(absf(st - 0.1575) < 0.01, "chefe: congela 0,45 × 0,35 s (%s)" % st)
			"ice":
				_check(int(_combat.call("cold_stacks", ref)) == 6 and st <= 0.0, "nó de Gelo: 2 + 4 = 6, não congela (%s, %s)" % [_combat.call("cold_stacks", ref), st])
		n.free()
	_clear()
	await _wait(1)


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
