extends SceneTree

## Regra do Fantasma (plano 2026-12-07-golpes-fantasma, T1; web: type-status.js ghostDotMul e combat.js pierceOf/hexStrike/addCurse): golpe de Fantasma é etéreo
## (atravessa todos, menos o Osso), bate ×1,22 em quem tem dano contínuo, o Feitiço ×1,7 também em quem está lento, e a Maldição arde 1 vez por segundo (teto 4).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ghost_t1.gd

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
	await _pierce()
	await _dot()
	await _hex()
	await _curse()
	await _swap()
	await _nodes()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("GHOST_T1_OK")
		quit()
	_done = true


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "ghost-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _hxc(h: int) -> int:
	return int((_horde.get("hexc") as PackedInt32Array)[_i(h)])


func _dmg(h: int, id: String, extra := {}) -> float:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"cat": ""}, true)
	m.merge(extra, true)
	var prof := int(_combat.call("profile", m))
	var before := _lost(h)
	_combat.call("strike", h, 100.0, "teste", prof)
	return _lost(h) - before


## Etéreo: o tiro de Fantasma atravessa todos (999), o Osso Sombrio e os outros tipos não.
func _pierce() -> void:
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	for case in [["shadow-ball", true], ["shadow-sneak", true], ["shadow-bone", false], ["ember", false]]:
		shots.set("count", 0)
		var m: Dictionary = (_moves[case[0]] as Dictionary).duplicate()
		m["cat"] = ""
		shots.call("fire", m, Vector2.ZERO, 0.0, D, Color.WHITE)
		var pierce := int((shots.get("pierce") as PackedInt32Array)[0])
		_check((pierce >= 999) == bool(case[1]), "%s: etéreo %s (fura %s)" % [case[0], case[1], pierce])
	shots.set("count", 0)


## ×1,22 contra Queimadura, Veneno, Dreno e Maldição; sem dano contínuo, ×1; outro tipo não lê.
func _dot() -> void:
	_clear()
	var plain := _put(Vector2(400, 0))
	var base := _dmg(plain, "shadow-ball")
	var states := {"burn_stacks": 1, "poison": 1, "leech": 1}
	for key in states:
		_clear()
		var h := _put(Vector2(400, 0))
		var arr: PackedInt32Array = _horde.get(key)
		arr[_i(h)] = 1
		_horde.set(key, arr)
		_check(absf(_dmg(h, "shadow-ball") / base - 1.22) < 0.02, "%s: ×1,22 (%s)" % [key, _dmg(h, "shadow-ball") / base])
	_clear()
	var c := _put(Vector2(400, 0))
	_combat.call("hexc_apply", c, 3.0, 10.0, 0)
	_check(absf(_dmg(c, "shadow-ball") / base - 1.22) < 0.02, "Maldição: ×1,22")
	_clear()
	var o := _put(Vector2(400, 0))
	var arr2: PackedInt32Array = _horde.get("burn_stacks")
	arr2[_i(o)] = 2
	_horde.set("burn_stacks", arr2)
	var ember := _dmg(o, "ember")
	_clear()
	var o2 := _put(Vector2(400, 0))
	_check(absf(ember / _dmg(o2, "ember") - 1.0) < 0.05, "golpe de outro tipo não lê (%s)" % (ember / _dmg(o2, "ember")))


## Feitiço: ×1,7 contra dano contínuo ou lentidão; a lentidão sozinha não dá o ×1,22.
func _hex() -> void:
	_clear()
	var plain := _put(Vector2(400, 0))
	var base := _dmg(plain, "hex")
	var slowed := _put(Vector2(450, 0))
	_combat.call("slow", slowed, 0.4, 3.0)
	_check(absf(_dmg(slowed, "hex") / base - 1.7) < 0.03, "lento: ×1,7 (%s)" % (_dmg(slowed, "hex") / base))
	var burning := _put(Vector2(500, 0))
	var arr: PackedInt32Array = _horde.get("burn_stacks")
	arr[_i(burning)] = 1
	_horde.set("burn_stacks", arr)
	_check(absf(_dmg(burning, "hex") / base - 1.7 * 1.22) < 0.05, "queimando: ×1,7 × 1,22 (%s)" % (_dmg(burning, "hex") / base))
	_check(absf(_dmg(plain, "hex") / base - 1.0) < 0.03, "sem nada: ×1")


## Maldição: até 4 acúmulos, 1 tique por segundo com o dano de cada, some depois do tempo; acerto de `curse` a deixa.
func _curse() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	for k in 6:
		_combat.call("hexc_apply", h, 3.0, 10.0, 0)
	_check(_hxc(h) == 4, "teto de 4 acúmulos (%s)" % _hxc(h))
	var before := _lost(h)
	await _wait(70)
	_check(absf((_lost(h) - before) - 40.0) < 1.5, "um tique de 1 s com 4 × 10 (%s)" % (_lost(h) - before))
	await _wait(150)
	_check(_hxc(h) == 0, "depois dos 3 s some (%s)" % _hxc(h))
	_clear()
	var g := _put(Vector2(400, 0))
	_dmg(g, "hex", {"curse": 4})
	_check(_hxc(g) == 1, "o Feitiço com `curse` deixa 1 Maldição (%s)" % _hxc(g))
	_clear()
	var n := _put(Vector2(400, 0))
	_dmg(n, "hex")
	_check(_hxc(n) == 0, "sem `curse` não deixa")


## O estado acompanha o inimigo no swap-remove; o inimigo novo nasce limpo.
func _swap() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	_combat.call("hexc_apply", b, 3.0, 10.0, 0)
	_combat.call("hexc_apply", b, 3.0, 10.0, 0)
	_horde.call("hurt", _i(a), 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_check(_i(b) >= 0 and _hxc(b) == 2, "depois do swap-remove a Maldição fica com quem a tem (%s)" % _hxc(b))
	var c := _put(Vector2(500, 0))
	_check(_hxc(c) == 0, "um inimigo novo nasce limpo")
	await _wait(1)


## Nós: o selvagem também recebe Maldição e arde.
func _nodes() -> void:
	_clear()
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info := {}
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	var n := Node2D.new()
	n.set_script(load("res://scripts/wild_enemy.gd"))
	_scene.add_child(n)
	n.call("setup", info)
	n.global_position = Vector2(400, 300)
	n.set_process(false)
	n.set_physics_process(false)
	var ref := int(_combat.call("ref_of", n))
	_check(not bool(_combat.call("has_dot", ref)), "nó: sem dano contínuo")
	_combat.call("hexc_apply", ref, 3.0, 10.0, 0)
	_combat.call("hexc_apply", ref, 3.0, 10.0, 0)
	_check(int(_combat.call("hexc_stacks", ref)) == 2 and bool(_combat.call("has_dot", ref)), "nó: 2 Maldições e conta como dano contínuo")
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
