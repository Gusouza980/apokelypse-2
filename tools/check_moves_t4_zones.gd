extends SceneTree

## Zonas de atordoar, fantasmas e boneco isca (plano 2026-12-04-ataques-erros-e-evolucao, T4).
## Uso: godot --headless --path . --script res://tools/check_moves_t4_zones.gd

const BIG := 100000.0
const K_GHOST := 18
const K_DECOY := 19

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _caster: Node
var _moves: Dictionary
var _hp := {}
var _a := -1
var _b := -1
var _enemy := -1
var _enemy_start := Vector2.ZERO


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	return _done


func _physics_process(_delta: float) -> bool:
	if _scene == null:
		return false
	_tick += 1
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_caster = _player.get("caster")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_stun_start()
	elif _tick == 12:
		_check(_lost(_a) == 0.0, "a zona feriu antes do aviso acabar")
	elif _tick == 45:
		_stun_check()
		_stomp()
	elif _tick == 130:
		_ghost_start()
	elif _tick == 330:
		_ghost_check()
	elif _tick == 600:
		_ghost_end()
		_decoy_start()
	elif _tick == 700:
		_decoy_mid()
	elif _tick == 840:
		_decoy_end()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("MOVES_T4_OK")
			quit()
		_done = true
		return true
	if _tick > 5 and _tick < 600:
		_player.global_position = Vector2.ZERO
	return false


func _move(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["lvl"] = 1
	return m


func _area() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _clear() -> void:
	_area().set("count", 0)
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_hp.clear()


func _put(at: Vector2, stunned := true) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := int(_horde.call("index_of", h))
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	if stunned:
		_horde.call("stun_for", i, 600.0)
	_hp[h] = BIG
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _lost(h: int) -> float:
	var i := int(_horde.call("index_of", h))
	return float(_hp[h]) - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else float(_hp[h])


func _stun_start() -> void:
	_clear()
	_a = _put(Vector2(150, 0), false)
	var i := int(_horde.call("index_of", _a))
	_horde.call("stun_for", i, 0.0)
	_caster.call("spawn_generic", _move("rock-tomb"))


func _stun_check() -> void:
	_check(_lost(_a) > 0.0, "a zona de atordoar não feriu")
	var stun: PackedFloat64Array = _horde.get("stun")
	_check(stun[int(_horde.call("index_of", _a))] > 0.0, "não atordoou")


## Pataleta: a 3ª pisada bate ×1,6.
func _stomp() -> void:
	var area := _area()
	var powers: Array[float] = []
	for k in 3:
		_clear()
		_put(Vector2(120, 0))
		area.call("cast", _move("stomping-tantrum"), _player, 100.0, Color.WHITE)
		powers.append(float((area.get("power") as PackedFloat32Array)[0]))
	_check(is_equal_approx(powers[0], 100.0) and is_equal_approx(powers[1], 100.0) and is_equal_approx(powers[2], 160.0), "Pataleta: %s" % str(powers))


func _ghost_start() -> void:
	_clear()
	_a = _put(Vector2(150, 40))
	_caster.call("spawn_generic", _move("last-respects"))
	_check(_count(K_GHOST) == 2, "fantasmas: %d" % _count(K_GHOST))
	var stacks: Dictionary = _player.get("stat_stacks")
	stacks["syn_turret"] = 1
	(_player.get("stat_order") as Array).append("syn_turret")
	_player.call("rebuild_stats")
	_caster.call("spawn_generic", _move("last-respects"))
	_check(_count(K_GHOST) == 5, "com Torreta extra: %d fantasmas" % _count(K_GHOST))


func _ghost_check() -> void:
	_check(_lost(_a) > float(_moves["last-respects"]["dmg"]) * 3.0, "os fantasmas não bateram: %f" % _lost(_a))


func _ghost_end() -> void:
	_check(_count(K_GHOST) == 0, "fantasmas vivos depois da duração: %d" % _count(K_GHOST))
	var area := _area()
	for k in 20:
		area.call("cast", _move("last-respects"), _player, 1.0, Color.WHITE)
	_check(_count(K_GHOST) == 24, "teto de fantasmas: %d" % _count(K_GHOST))
	area.set("count", 0)
	(_player.get("stat_stacks") as Dictionary).clear()
	(_player.get("stat_order") as Array).clear()
	_player.call("rebuild_stats")


## Boneco: puxa quem está no alcance (não ferem o jogador), estoura no fim e solta a isca.
func _decoy_start() -> void:
	_clear()
	_player.global_position = Vector2.ZERO
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _move("substitute"))
	_check(_count(K_DECOY) == 1 and int(_horde.get("_lure_n")) == 1, "sem boneco ou isca")
	_enemy = _put(Vector2(-110, 70), false)
	_enemy_start = _pos(_enemy)
	_caster.call("spawn_generic", _move("substitute"))
	_check(_count(K_DECOY) >= 1, "")


func _decoy_mid() -> void:
	var area := _area()
	var spot := Vector2.INF
	for i in int(area.get("count")):
		if int((area.get("kind") as PackedInt32Array)[i]) == K_DECOY:
			spot = (area.get("at") as PackedVector2Array)[i]
	_check(spot != Vector2.INF, "o boneco sumiu cedo")
	_check(_count(K_DECOY) == 1, "mais de um boneco: %d" % _count(K_DECOY))
	if spot != Vector2.INF and int(_horde.call("index_of", _enemy)) >= 0:
		_check(_pos(_enemy).distance_to(spot) < _enemy_start.distance_to(spot) - 20.0, "o inimigo não foi ao boneco")


func _decoy_end() -> void:
	_check(_count(K_DECOY) == 0, "o boneco não estourou")
	_check(int(_horde.get("_lure_n")) == 0, "a isca ficou: %d" % int(_horde.get("_lure_n")))
	_check(_lost(_enemy) > 0.0, "o estouro não feriu quem estava no boneco")


func _pos(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[int(_horde.call("index_of", h))]


func _count(k: int) -> int:
	var area := _area()
	var n := 0
	for i in int(area.get("count")):
		if int((area.get("kind") as PackedInt32Array)[i]) == k:
			n += 1
	return n


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
