extends SceneTree

## Os 5 ataques novos do Sombrio (plano 2026-12-07-golpes-sombrio, T4): Rosnado, Perseguição, Derrubar, Retaliação e Ladrão.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dark_t4.gd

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
	await _snarl()
	await _pursuit()
	await _knock()
	await _payback()
	await _thief()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DARK_T4_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("hp", float(_player.get("max_hp")))
	(_player.get("buffs") as RefCounted).call("clear")


func _unit(id: String, extra := {}) -> Dictionary:
	return _move(id, false, extra)


## Dano que o golpe causa num acerto direto (a vida sai de BIG).
func _dmg_of(ref: int, id: String) -> float:
	var h := ref
	var before := _lost(h)
	var prof := _profile_of(id)
	_combat.call("strike", h, 100.0, "teste", prof)
	return _lost(h) - before


func _profile_of(id: String) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "aco-t2-" + id, "cat": ""}, true)
	return int(_combat.call("profile", m))


func _cur(h: int) -> int:
	return int(_combat.call("curse_stacks", h))


func _evo(id: String, extra := {}) -> Dictionary:
	return _move(id, true, extra)


func _gems() -> int:
	var n := 0
	var world := get_first_node_in_group("world")
	if world == null:
		return -1
	for c in world.get_children():
		var sc: Variant = c.get_script()
		if sc != null and str((sc as Script).resource_path).ends_with("xp_gem.gd"):
			n += 1
	return n


## Rosnado: o cone assusta quem está na frente; a evolução tem +3 projéteis e medo de 1,8 s.
func _snarl() -> void:
	_reset()
	var h := _put(Vector2(100, 0))
	_shots.call("fire", _unit("snarl"), Vector2.ZERO, 0.0, D, Color.WHITE)
	var n0 := int(_shots.get("count"))
	await _wait(25)
	_check(bool(_combat.call("is_afraid", h)), "o cone assusta quem está na frente")
	_check(_cur(h) >= 1, "e soma Anticura (%s)" % _cur(h))
	_reset()
	_shots.call("fire", _evo("snarl"), Vector2.ZERO, 0.0, D, Color.WHITE)
	_check(int(_shots.get("count")) == n0 + 3, "a evolução solta +3 projéteis (%s -> %s)" % [n0, _shots.get("count")])
	_check(absf(float(_evo("snarl")["fear"]) - 1.8) < 0.001, "e o medo dura 1,8 s")


## Perseguição: corre para quem foge (mesmo atrás), ×1,5 nele; sem ninguém fugindo vai na mira; a evolução repete o caminho.
func _pursuit() -> void:
	_reset()
	var scared := _put(Vector2(-100, 0))
	var calm := _put(Vector2(80, 0))
	_combat.call("fear_apply", scared, 3.0)
	_cast(_unit("pursuit"))
	await _wait(8)
	_check(_lost(scared) > 0.0 and _lost(calm) == 0.0, "vai atrás de quem foge, não do que está na mira (fuga %s, mira %s)" % [_lost(scared), _lost(calm)])
	_reset()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	_combat.call("fear_apply", b, 3.0)
	var prof := int(_combat.call("profile", _unit("pursuit")))
	var la := _lost(a)
	_combat.call("strike", a, 100.0, "teste", prof)
	var d_calm := _lost(a) - la
	var lb := _lost(b)
	_combat.call("strike", b, 100.0, "teste", prof)
	var d_scared := _lost(b) - lb
	_check(absf(d_scared / d_calm - 1.5) < 0.05, "×1,5 em quem foge (%s)" % (d_scared / d_calm))
	_reset()
	var c := _put(Vector2(60, 0))
	_cast(_unit("pursuit"))
	await _wait(8)
	_check(_lost(c) > 0.0, "sem ninguém fugindo vai na mira (%s)" % _lost(c))
	var one := _lost(c)
	_reset()
	var d := _put(Vector2(60, 0))
	_cast(_evo("pursuit", {"dmg": 1.0, "cd": 1.0}))
	await _wait(25)
	var two := _lost(d)
	_reset()
	var e := _put(Vector2(60, 0))
	_cast(_evo("pursuit", {"bash": 0}))
	await _wait(25)
	_check(two > _lost(e) * 1.5, "a evolução corre duas vezes (%s x %s)" % [two, _lost(e)])


## Derrubar: arranca o escudo; com 4 de Anticura assusta (3 não); na evolução, com 2.
func _knock() -> void:
	for evo in [false, true]:
		_reset()
		var hs := []
		for k in 4:
			hs.append(_put(Vector2(40, 0) + Vector2(0, 14 * (k - 2)), true))
		var shields: PackedFloat64Array = _horde.get("shield")
		var st: PackedFloat64Array = _horde.get("shield_t")
		for h in hs:
			shields[_i(h)] = 100.0
			st[_i(h)] = 8.0
		_horde.set("shield", shields)
		_horde.set("shield_t", st)
		_combat.call("curse_apply", hs[0], 4)
		_combat.call("curse_apply", hs[1], 3)
		_combat.call("curse_apply", hs[2], 2)
		_cast(_evo("knock-off") if evo else _unit("knock-off"))
		await _wait(3)
		shields = _horde.get("shield")
		_check(shields[_i(hs[3])] == 0.0, "arranca o escudo (%s)" % shields[_i(hs[3])])
		_check(bool(_combat.call("is_afraid", hs[0])), "com 4 de Anticura assusta (evo %s)" % evo)
		_check(not bool(_combat.call("is_afraid", hs[1])) or evo, "com 3 só assusta na evolução (evo %s)" % evo)
		_check(bool(_combat.call("is_afraid", hs[2])) == evo, "com 2 só assusta na evolução (evo %s)" % evo)


## Retaliação: devolve metade do dano sofrido nos últimos 4 s (se passar do mínimo do golpe).
func _payback() -> void:
	_reset()
	var h := _put(Vector2(40, 0))
	_cast(_unit("payback"))
	await _wait(5)
	var base := _lost(h)
	_check(base > 0.0, "sem dano sofrido dá o mínimo do golpe (%s)" % base)
	_reset()
	var g := _put(Vector2(40, 0))
	_combat.call("note_hurt", 400.0)
	_cast(_unit("payback"))
	await _wait(5)
	_check(absf(_lost(g) / base - 2.0) < 0.1, "com 400 sofridos devolve 200: ×2 do mínimo (%s)" % (_lost(g) / base))
	await _wait(260)
	_reset()
	var f := _put(Vector2(40, 0))
	_cast(_unit("payback"))
	await _wait(5)
	_check(absf(_lost(f) / base - 1.0) < 0.05, "depois de 4 s o dano sofrido sai da conta (%s)" % (_lost(f) / base))


## Ladrão: com chance 1 o acerto solta uma gema extra; com 0 não.
func _thief() -> void:
	_reset()
	var h := _put(Vector2(400, 0))
	var sure := int(_combat.call("profile", _unit("thief", {"thief": 1.0, "id": "thief-sure"})))
	var never := int(_combat.call("profile", _unit("thief", {"thief": 0.0, "id": "thief-never"})))
	var before := _gems()
	_combat.call("strike", h, 10.0, "teste", sure)
	_check(_gems() == before + 1, "chance 1 solta uma gema (%s -> %s)" % [before, _gems()])
	_combat.call("strike", h, 10.0, "teste", never)
	_check(_gems() == before + 1, "chance 0 não solta")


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
