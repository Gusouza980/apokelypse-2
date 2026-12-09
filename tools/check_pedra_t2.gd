extends SceneTree

## As evoluções dos 5 golpes antigos de Pedra (plano 2026-12-06-golpes-pedra, T2): Arremesso de Pedra (lascas), Deslize de
## Pedras (rochas que ficam e racham), Tumba de Rochas (jaula de pilares), Poder Ancestral (diamantes disparados) e Gema do
## Poder (estilhaço por ricochete e anel final). Sempre com a forma normal ao lado.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_pedra_t2.gd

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
	await _throw()
	await _slide()
	await _tomb()
	await _ancient()
	await _gem()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("PEDRA_T2_OK")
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


func _terrain_n() -> int:
	return int((_combat.get("terrain") as RefCounted).get("count"))


func _throw() -> void:
	_reset()
	var a := _put(Vector2(80, 0))
	var b := _put(Vector2(140, 8))
	_shots.call("fire", _move("rock-throw", false, {"count": 1, "spread": 0.0}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(40)
	_check(_lost(a) >= D and _lost(b) == 0.0, "normal: só o da frente apanha: %s e %s" % [_lost(a), _lost(b)])
	_reset()
	a = _put(Vector2(80, 0))
	b = _put(Vector2(140, 8))
	_shots.call("fire", _move("rock-throw", true, {"count": 1, "spread": 0.0}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(48)
	_check(_lost(a) >= D and _lost(b) >= 35.0, "as lascas (40%%) pegam o que está atrás: %s e %s" % [_lost(a), _lost(b)])
	_check(_shat_of(b) >= 1, "e deixam Astilhas: %d" % _shat_of(b))


func _slide() -> void:
	_reset()
	var a := _put(Vector2(60, 0))
	_cast(_move("rock-slide", false, {"count": 1}))
	await _wait_free(70)
	_check(_lost(a) >= D and _terrain_n() == 0, "normal: só o impacto e nenhum terreno: %s, %d" % [_lost(a), _terrain_n()])
	_reset()
	a = _put(Vector2(60, 0))
	_cast(_move("rock-slide", true, {"count": 1}))
	await _wait_free(70)
	_check(_terrain_n() >= 1, "evoluído: a rocha fica no chão (terreno): %d" % _terrain_n())
	var after_hit := _lost(a)
	_check(after_hit >= D and after_hit < D * 1.4, "ainda só o impacto: %s" % after_hit)
	await _wait_free(200)
	_check(_lost(a) - after_hit >= 49.0, "3 s depois racha com 50%% do dano: %s" % (_lost(a) - after_hit))
	_check(_shat_of(a) >= 3, "e deixa 2 Astilhas além da do impacto: %d" % _shat_of(a))
	_check(_terrain_n() == 0, "e o terreno acaba")


func _tomb() -> void:
	# O alvo fica no centro; um segundo inimigo, à beira da zona, fica ao pé de um pilar (30 graus).
	_reset()
	var c := _put(Vector2(100, 0))
	var m := _move("rock-tomb", false)
	_cast(m)
	await _wait_free(40)
	var first := _lost(c)
	_check(first >= D, "normal: o impacto acontece: %s" % first)
	await _wait_free(90)
	_check(_lost(c) == first, "e nada mais depois: %s" % _lost(c))
	_reset()
	c = _put(Vector2(100, 0))
	var side := _put(Vector2(100.0 + 57.0, 33.0))
	m = _move("rock-tomb", true)
	_cast(m)
	await _wait_free(40)
	var after := _lost(side)
	var center_after := _lost(c)
	_check(center_after >= D, "evoluído: o impacto também acontece: %s" % center_after)
	await _wait_free(90)
	_check(_lost(side) - after >= 55.0, "os pilares estouram 1,2 s depois (60%%): %s" % (_lost(side) - after))
	_check(_lost(c) == center_after, "e o centro da jaula não apanha: %s" % _lost(c))


func _ancient() -> void:
	var m_normal := _move("ancient-power", false)
	_reset()
	var far := _put(Vector2(200, 0))
	for k in 9:
		_cast(m_normal)
		await _wait_free(16)
	_check(_lost(far) == 0.0, "normal: as rochas giram perto e não alcançam: %s" % _lost(far))
	_reset()
	far = _put(Vector2(200, 0))
	var m := _move("ancient-power", true)
	for k in 12:
		_cast(m)
		await _wait_free(16)
	_check(_lost(far) > 0.0, "evoluído: um diamante é disparado e alcança o longe: %s" % _lost(far))
	_check(_shat_of(far) >= 1, "e deixa Astilhas (é um golpe de Pedra): %d" % _shat_of(far))


func _gem() -> void:
	_reset()
	var foes: Array[int] = []
	for p in [Vector2(80, 0), Vector2(130, 10), Vector2(170, 0), Vector2(130, 70), Vector2(210, 30)]:
		foes.append(_put(p))
	_shots.call("fire", _move("power-gem", false, {"count": 1, "spread": 0.0}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(120)
	var base_shat := 0
	var base_lost := 0.0
	for f in foes:
		base_shat += _shat_of(f)
		base_lost += _lost(f)
	_reset()
	foes.clear()
	for p in [Vector2(80, 0), Vector2(130, 10), Vector2(170, 0), Vector2(130, 70), Vector2(210, 30)]:
		foes.append(_put(p))
	_shots.call("fire", _move("power-gem", true, {"count": 1, "spread": 0.0}), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait_free(120)
	var shat := 0
	var lost := 0.0
	for f in foes:
		shat += _shat_of(f)
		lost += _lost(f)
	_check(shat >= base_shat + 3, "evoluído: mais Astilhas (ricochetes e anel final): %d contra %d" % [shat, base_shat])
	_check(lost > base_lost, "e mais dano: %s contra %s" % [lost, base_lost])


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
