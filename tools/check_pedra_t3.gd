extends SceneTree

## Os 5 golpes novos de Pedra (plano 2026-12-06-golpes-pedra, T3): Pedras Furtivas, Rajada de Pedras, Gume de Pedra, Rolamento e
## Detonação Rochosa, cada um com a evolução e sempre com a forma normal ao lado.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_pedra_t3.gd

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
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _stealth()
	await _blast()
	await _edge()
	await _rollout()
	await _wrecker()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("PEDRA_T3_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	(_combat.get("terrain") as RefCounted).call("reset")
	_player.global_position = Vector2.ZERO
	(_player.get("buffs") as RefCounted).call("clear")
	var combo: PackedInt32Array = _area.get("_combo")
	combo.fill(0)
	_area.set("_combo", combo)


func _stuck_of(h: int) -> int:
	return int((_horde.get("stuck"))[_i(h)])


func _stun_set(h: int, v: float) -> void:
	var st = _horde.get("stun")
	st[_i(h)] = v
	_horde.set("stun", st)


func _stun_of(h: int) -> float:
	return float((_horde.get("stun"))[_i(h)])


func _prep(h: int, max_hp: float, pool := 0.0) -> void:
	var i := _i(h)
	var maxes = _horde.get("max_hp")
	maxes[i] = max_hp
	_horde.set("max_hp", maxes)
	var pools = _horde.get("shat_pool")
	pools[i] = pool
	_horde.set("shat_pool", pools)


func _mine_spots() -> Array[Vector2]:
	var out: Array[Vector2] = []
	var kinds: PackedInt32Array = _area.get("kind")
	var at: PackedVector2Array = _area.get("at")
	for i in int(_area.get("count")):
		if kinds[i] == 6:
			out.append(at[i])
	return out


func _kind_n(kind: int) -> int:
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for i in int(_area.get("count")):
		if kinds[i] == kind:
			n += 1
	return n


func _stealth() -> void:
	_reset()
	_cast(_move("stealth-rock", false))
	var spots := _mine_spots()
	_check(spots.size() == 3, "normal: 3 pedras: %d" % spots.size())
	for p in spots:
		_check(p.x > 60.0 and absf(p.angle()) < 0.9, "à frente, em leque: %s" % p)
	var a := _put(spots[0])
	await _wait_free(30)
	_check(_lost(a) == D and _shat_of(a) == 2, "pisada: dano e 2 Astilhas: %s, %d" % [_lost(a), _shat_of(a)])
	_check(_mine_spots().size() == 2, "e a pedra some: %d" % _mine_spots().size())
	_reset()
	_cast(_move("stealth-rock", true))
	spots = _mine_spots()
	_check(spots.size() == 4, "evoluído: 4 pedras: %d" % spots.size())
	var b := _put(spots[0])
	await _wait_free(30)
	_check(_mine_spots().size() == 5, "pisada: some 1 e nascem 2 menores: %d" % _mine_spots().size())
	var kids := _mine_spots()
	var c := _put(kids[kids.size() - 1])
	await _wait_free(30)
	_check(_mine_spots().size() == 4 and _lost(c) > 0.0, "a menor não se parte de novo: %d, %s" % [_mine_spots().size(), _lost(c)])
	_check(_lost(b) >= D, "a primeira apanhou o impacto cheio: %s" % _lost(b))


func _blast() -> void:
	_reset()
	var a := _put(Vector2(80, 0))
	var b := _put(Vector2(80, 25))
	_shots.call("fire", _move("rock-blast", false, {"hitsMin": 5, "hitsMax": 5, "spread": 0.0}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(60)
	_check(_stuck_of(a) == 4, "normal: as pedrinhas ficam cravadas, no máximo 4: %d" % _stuck_of(a))
	_check(_lost(b) == 0.0 and _lost(a) >= 400.0, "e só o alvo apanha: %s e %s" % [_lost(a), _lost(b)])
	_check(_shat_of(a) >= 5 or _shat_of(a) == 0, "cada pedrinha deixa Astilhas (ou o poço estourou)")
	_reset()
	a = _put(Vector2(80, 0))
	b = _put(Vector2(80, 25))
	_shots.call("fire", _move("rock-blast", true, {"hitsMin": 5, "hitsMax": 5, "spread": 0.0}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(60)
	_check(_stuck_of(a) <= 1, "evoluído: a 4ª pedra estoura as 4: %d" % _stuck_of(a))
	_check(_lost(b) > 0.0, "e o estouro alcança quem está em volta: %s" % _lost(b))


func _edge() -> void:
	_reset()
	var hot := _put(Vector2(34, 8))
	var warm := _put(Vector2(34, -8))
	_combat.call("shatter_apply", hot, 3)
	_combat.call("shatter_apply", warm, 2)
	_cast(_move("stone-edge", false, {"count": 1}))
	await _wait_free(20)
	var crit_mul := float(root.get_node("Balance").get("crit_mul"))
	_check(absf(_lost(hot) - D * crit_mul) <= 1.5, "3 Astilhas: crítico garantido (×%s): %s" % [crit_mul, _lost(hot)])
	_check(absf(_lost(warm) - D) <= 1.5, "2 Astilhas: dano comum: %s" % _lost(warm))
	_reset()
	var tip := _put(Vector2(170, 0))
	_stun_set(tip, 0.05)
	_cast(_move("stone-edge", true))
	_check(_kind_n(16) == 3, "evoluído: linha central e 2 laterais: %d" % _kind_n(16))
	await _wait_free(24)
	_check(_stun_of(tip) >= 0.2, "o último gume atordoa: %s" % _stun_of(tip))
	_reset()
	tip = _put(Vector2(136, 0))
	_stun_set(tip, 0.05)
	_cast(_move("stone-edge", false))
	await _wait_free(24)
	_check(_stun_of(tip) < 0.1, "normal: não atordoa: %s" % _stun_of(tip))


func _rollout() -> void:
	_reset()
	var line: Array[int] = []
	for x in [60, 100, 140, 180]:
		line.append(_put(Vector2(x, 0)))
	var far := _put(Vector2(385, 62))
	_shots.call("fire", _move("rollout", false), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(110)
	var want := [100.0, 115.0, 130.0, 145.0]
	for k in 4:
		_check(absf(_lost(line[k]) - float(want[k])) <= 2.0, "normal: o %dº leva %s: %s" % [k + 1, want[k], _lost(line[k])])
	_check(_lost(far) == 0.0, "normal: nada longe: %s" % _lost(far))
	_reset()
	for x in [60, 100, 140, 180]:
		line.append(_put(Vector2(x, 0)))
	far = _put(Vector2(385, 62))
	_shots.call("fire", _move("rollout", true), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(120)
	_check(_lost(far) >= 150.0 and _shat_of(far) >= 3, "evoluído: ao fim estoura com o dano acumulado e 3 Astilhas: %s, %d" % [_lost(far), _shat_of(far)])


func _wrecker() -> void:
	_reset()
	var t := _put(Vector2(70, 0))
	var n := _put(Vector2(70, 40))
	var far := _put(Vector2(70, -85))
	_prep(t, 1000.0, 50.0)
	_combat.call("shatter_apply", t, 3)
	_cast(_move("rock-wrecker", false))
	_check(_lost(t) == 0.0, "carrega antes de estourar")
	await _wait_free(70)
	_check(absf(_lost(t) - 130.0) <= 1.5, "bate 10%% a mais por Astilha gasta (3): %s" % _lost(t))
	_check(_shat_of(t) == 1, "e a Astilha do golpe volta: %d" % _shat_of(t))
	_check(_lost(n) >= 145.0, "o poço (50) detonado fere o vizinho junto do golpe: %s" % _lost(n))
	_check(_lost(far) == 100.0, "quem está longe do alvo só leva o golpe: %s" % _lost(far))
	var first := _lost(t)
	await _wait_free(60)
	_check(_lost(t) == first, "normal: não repete: %s" % _lost(t))
	_reset()
	t = _put(Vector2(70, 0))
	_prep(t, 1000.0, 0.0)
	_combat.call("shatter_apply", t, 3)
	_cast(_move("rock-wrecker", true))
	await _wait_free(70)
	var one := _lost(t)
	await _wait_free(45)
	_check(_lost(t) - one >= 60.0, "evoluído: o estouro se repete (60%%) em quem ainda tem Astilhas: %s" % (_lost(t) - one))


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


## Espera sem recolocar o jogador (os golpes que andam).
func _wait_free(ticks: int) -> void:
	for k in ticks:
		await physics_frame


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


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _shat_of(h: int) -> int:
	return int(_combat.call("shatter_stacks", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)
