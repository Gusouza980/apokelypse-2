extends SceneTree

## Os pares de Pedra (plano 2026-12-06-golpes-pedra, T4): P1 Deslize de Pedras estoura as Pedras Furtivas, P2 Rolamento engole as
## Pedras Furtivas, P3 Detonação estoura as pedras cravadas da Rajada, P4 Gema do Poder ricocheteia nas rochas orbitais, P5 Tempestade
## de Areia soma ao estouro das Astilhas e P6 Polir Rocha acelera o Rolamento. Cada um com e sem o par.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_pedra_t4.gd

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
	await _boom()
	await _eat()
	await _stones()
	await _gem_orb()
	await _sand()
	await _polish()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("PEDRA_T4_OK")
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


func _buffs() -> RefCounted:
	return _player.get("buffs")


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


func _boom() -> void:
	for pair in [true, false]:
		_reset()
		_cast(_move("stealth-rock", false, {"count": 1}))
		var spots := _mine_spots()
		_check(spots.size() == 1, "uma pedra furtiva")
		var spot := spots[0]
		# Um inimigo a 30 px da pedra (fora do gatilho de 14) e o meteoro cai nele.
		var f := _put(spot + Vector2(30, 0))
		_cast(_move("rock-slide", false, {"count": 1, "stoneBoom": 1 if pair else 0}))
		await _wait_free(80)
		var left := _mine_spots().size()
		if pair:
			_check(left == 0, "com o par: a pedra estoura junto com o meteoro: %d" % left)
			_check(_lost(f) > D, "e o inimigo leva o meteoro e a pedra: %s" % _lost(f))
		else:
			_check(left == 1, "sem o par: a pedra segue lá: %d" % left)


func _eat() -> void:
	var gain := {}
	for pair in [false, true]:
		_reset()
		_cast(_move("stealth-rock", false, {"count": 3}))
		var before := _mine_spots().size()
		var far := _put(Vector2(330, 0))
		_shots.call("fire", _move("rollout", false, {"eatStones": 1 if pair else 0}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
		await _wait_free(90)
		gain[pair] = {"lost": _lost(far), "mines": _mine_spots().size()}
		_check(before == 3, "3 pedras no começo")
	_check(int(gain[true]["mines"]) < int(gain[false]["mines"]), "com o par o matacão engole pedras: %d contra %d" % [gain[true]["mines"], gain[false]["mines"]])
	_check(float(gain[true]["lost"]) >= float(gain[false]["lost"]) * 1.2, "e bate mais forte: %s contra %s" % [gain[true]["lost"], gain[false]["lost"]])


func _stones() -> void:
	_reset()
	var t := _put(Vector2(70, 0))
	var u := _put(Vector2(70, 10))
	_combat.call("stick_add", t, 4, 4)
	_cast(_move("rock-wrecker", false))
	await _wait_free(70)
	_check(absf(_lost(t) - 200.0) <= 1.5, "4 pedras cravadas: +25%% cada = ×2: %s" % _lost(t))
	_check(absf(_lost(u) - D) <= 1.5, "sem pedras cravadas: dano comum: %s" % _lost(u))
	_check(int((_horde.get("stuck"))[_i(t)]) == 0, "e as pedras saem")


func _gem_orb() -> void:
	for pair in [false, true]:
		_reset()
		_cast(_move("ancient-power", false))
		await _wait_free(2)
		_shots.call("fire", _move("power-gem", false, {"orbBounce": 2 if pair else 0, "count": 1, "spread": 0.0}), Vector2(0, -200), 0.0, D, Color.WHITE, 0)
		await _wait_free(1)
		var gem := int(_shots.get("count")) - 1
		var bounces: PackedInt32Array = _shots.get("bounce")
		var base := bounces[gem]
		# Põe a gema em cima de uma rocha orbital.
		var at := _orb_spot()
		var pos_: PackedVector2Array = _shots.get("pos")
		var prev: PackedVector2Array = _shots.get("prev")
		pos_[gem] = at
		prev[gem] = at
		_shots.set("pos", pos_)
		_shots.set("prev", prev)
		await _wait_free(2)
		bounces = _shots.get("bounce")
		if pair:
			_check(bounces[gem] == base + 1, "com o par: +1 ricochete: %d contra %d" % [bounces[gem], base])
		else:
			_check(bounces[gem] == base, "sem o par: nada: %d contra %d" % [bounces[gem], base])


## Onde está uma rocha orbital agora.
func _orb_spot() -> Vector2:
	var kinds: PackedInt32Array = _area.get("kind")
	for i in int(_area.get("count")):
		if kinds[i] == 8:
			var age: PackedFloat32Array = _area.get("age")
			var pull: PackedFloat32Array = _area.get("pull")
			var base := age[i] * pull[i]
			return _player.global_position + Vector2.from_angle(base + 0.0) * float(_area.call("orbit_radius", i))
	return Vector2.ZERO


func _sand() -> void:
	var results := []
	for stacks in [0, 3]:
		_reset()
		for k in stacks:
			_buffs().call("cast", _moves["sandstorm"])
		var t := _put(Vector2(200, 0))
		var n := _put(Vector2(240, 0))
		_prep(t, 1000.0)
		_combat.call("shatter_apply", t, 1)
		for k in 7:
			_horde.call("hurt", _i(t), 100.0, "teste")
		results.append(_lost(n))
	_check(results[0] == 84.0, "sem a Tempestade de Areia: 84: %s" % results[0])
	_check(absf(float(results[1]) - 84.0 * 1.3) <= 1.5, "com 3 acúmulos: +30%% no estouro: %s" % results[1])


func _polish() -> void:
	_reset()
	_shots.call("fire", _move("rollout", false), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	var vels: PackedVector2Array = _shots.get("vel")
	var dmgs: PackedFloat32Array = _shots.get("dmg")
	var base_speed := vels[0].length()
	var base_dmg := dmgs[0]
	_reset()
	for k in 3:
		_buffs().call("cast", _moves["rock-polish"])
	_shots.call("fire", _move("rollout", false), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	vels = _shots.get("vel")
	dmgs = _shots.get("dmg")
	_check(absf(vels[0].length() / base_speed - 1.3) < 0.01, "3 acúmulos de Polir Rocha: +30%% de velocidade: %s contra %s" % [vels[0].length(), base_speed])
	_check(absf(dmgs[0] / base_dmg - 1.15) < 0.01, "e +15%% de dano de saída: %s contra %s" % [dmgs[0], base_dmg])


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
