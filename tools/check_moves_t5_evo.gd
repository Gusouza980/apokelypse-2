extends SceneTree

## Regras especiais das evoluções de Fogo, Água e Planta (plano 2026-12-04-ataques-erros-e-evolucao, T5a).
## Uso: godot --headless --path . --script res://tools/check_moves_t5_evo.gd

const BIG := 100000.0
const PH_WALK := 0
const PH_AIM := 1
const FLAG_HOP := 256

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _caster: Node
var _combat: Node
var _moves: Dictionary
var _hp := {}
var _a := -1
var _b := -1
var _d := 0.0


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
		_combat = root.get_node("Combat")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_player.global_position = Vector2.ZERO
		_combust()
		_haze()
		_lure()
		_loop()
		_charge()
		_throw()
		_giant()
		_overheat()
		_aqua()
		_unbalance()
		_shield()
	elif _tick == 10:
		_star_start()
	elif _tick == 50:
		_star_check()
		_vine_start()
	elif _tick == 120:
		_vine_check()
		_leech_start()
	elif _tick == 200:
		_leech_check()
		_hop_start()
	elif _tick == 262:
		_hop_mid()
	elif _tick == 320:
		_check(int(_shots().get("count")) == 0, "a segunda semente quicou de novo")
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("MOVES_T5_OK")
			quit()
		_done = true
		return true
	if _tick > 5:
		_player.global_position = Vector2.ZERO
		_player.set("aim", 0.0)
	return false


## O golpe já evoluído (os mesmos modificadores do MoveBag.evolve).
func _evo(id: String) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	m["lvl"] = 5
	m["evolved"] = true
	(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
	return m


func _area() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _shots() -> Node:
	return (load("res://scripts/shot_system.gd") as GDScript).call("of", self)


func _clear() -> void:
	_area().set("count", 0)
	_shots().set("count", 0)
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_hp.clear()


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
	_hp[h] = BIG
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return float(_hp[h]) - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else float(_hp[h])


func _at(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]


func _burn(h: int) -> int:
	return int(_combat.call("burn_stacks", h))


func _combust() -> void:
	_clear()
	_a = _put(Vector2(100, 0))
	_combat.call("set_burn_stacks", _a, 5)
	var level := maxi(1, int(_scene.get_node("RunDirector").get("level")))
	_combat.call("combust", _a, 1.0)
	var want := 5.0 * 1.6 * (1.0 + level * 0.06) * 6.0
	_check(absf(_lost(_a) - want) < 1.0, "combustão: perdeu %.1f, esperado %.1f" % [_lost(_a), want])
	_check(_burn(_a) == 0, "combustão não consumiu as queimaduras")
	_check(float(_combat.call("combust", _a, 1.0)) == 0.0, "combustão sem queimadura feriu")


## Golpes de Fogo no AreaSystem (plano 2026-12-09-fogo-no-sistema-comum): o slot do golpe, o índice das entradas de um
## tipo e um passo de uma entrada.
func _slot_of(m: Dictionary) -> int:
	_area().set("_player", _player)
	return int(_area().call("_slot", m))


func _entries(kind_name: String) -> Array[int]:
	var k := int((load("res://scripts/area_system.gd") as GDScript).get_script_constant_map()[kind_name])
	var kinds: PackedInt32Array = _area().get("kind")
	var out: Array[int] = []
	for i in int(_area().get("count")):
		if kinds[i] == k:
			out.append(i)
	return out


func _cast_area(m: Dictionary) -> void:
	_area().call("cast", m, _player, float(m["dmg"]), Color.WHITE)


func _haze() -> void:
	_clear()
	_a = _put(Vector2(60, 0))
	var m := _evo("heat-wave")
	_cast_area(m)
	_cast_area(m)
	_check(_entries("HAZE").size() == 1, "ar em chamas: empilhou no mesmo lugar")
	var before := _burn(_a)
	_area().call("_step", _entries("HAZE")[0], 1.13)
	_check(_burn(_a) == before + 1, "ar em chamas: queimadura %d -> %d" % [before, _burn(_a)])
	_check(bool(_area().call("_step", _entries("HAZE")[0], 5.0)), "ar em chamas não acabou")


func _lure() -> void:
	_clear()
	_a = _put(Vector2(60, 0))
	_cast_area(_evo("will-o-wisp"))
	var wisps := _entries("WISP")
	_check(wisps.size() == 1, "fogo-fátuo: %d fantasmas" % wisps.size())
	if wisps.is_empty():
		return
	var at_arr: PackedVector2Array = _area().get("at")
	at_arr[wisps[0]] = Vector2.ZERO
	_area().set("at", at_arr)
	_area().call("_wisp_pull", wisps[0], 1.0)
	_check(absf(_at(_a).x - 30.0) < 0.5, "fogo-fátuo não puxou 30 px: %s" % str(_at(_a)))
	_area().set("count", 0)


func _loop() -> void:
	_clear()
	_a = _put(Vector2(500, 500))
	_b = _put(Vector2(700, 500))
	var s := _slot_of(_evo("flame-wheel"))
	_area().set("_loop_p", PackedVector2Array())
	_area().set("_loop_t", PackedFloat32Array())
	_area().set("_loop_wait", 0.0)
	var clock := 0.0
	for p: Vector2 in [Vector2(450, 450), Vector2(550, 450), Vector2(550, 550), Vector2(450, 550), Vector2(455, 455)]:
		clock += 0.4
		_area().set("_clock_fx", clock)
		_area().call("_fire_loop", s, p, 40.0)
	_check(_lost(_a) > 0.0 and _burn(_a) >= 3, "laço da Roda de Fogo: perdeu %.1f, queimaduras %d" % [_lost(_a), _burn(_a)])
	_check(_lost(_b) == 0.0, "laço feriu quem estava fora")


func _charge() -> void:
	_clear()
	_a = _put(Vector2(60, 0))
	_combat.call("set_burn_stacks", _a, 8)
	_area().set("_player", _player)
	_area().call("_set_nitro", 0)
	var m := _evo("flame-charge")
	_player.set("aim", 0.0)
	_cast_area(m)
	_check(_burn(_a) == 0 and _lost(_a) > 8.0 * 1.6 * 6.0, "investida não estourou a queimadura")
	_check(int(_player.get("nitro_n")) == 1, "Nitro não subiu")
	var fast := float(_player.call("speed_now"))
	_area().set("_nitro_t", 0.0)
	_area().call("_physics_process", 0.01)
	_check(int(_player.get("nitro_n")) == 0 and fast > float(_player.call("speed_now")), "Nitro não acelerou ou não acabou")
	_player.global_position = Vector2.ZERO


func _throw() -> void:
	_clear()
	_a = _put(Vector2(40, 0))
	_b = _put(Vector2(160, 0))
	_put(Vector2(170, 10))
	_put(Vector2(170, -10))
	_area().call("_throw", _slot_of(_evo("fire-punch")), _a, 25.0)
	var flying := _entries("THROW")
	_check(flying.size() == 1, "tocha não saiu")
	if not flying.is_empty():
		_area().call("_step", flying[0], 0.4)
	_check(_at(_a).distance_to(Vector2(166.6, 0)) < 3.0, "tocha não voou para o grupo: %s" % str(_at(_a)))
	_check(_lost(_b) > 0.0, "tocha não explodiu ao cair")


func _giant() -> void:
	_clear()
	_put(Vector2(150, 0))
	_player.set("hp", float(_player.get("max_hp")))
	var m := _evo("eruption")
	_cast_area(m)
	var reach: PackedFloat32Array = _area().get("reach")
	var rocks := _entries("METEOR")
	var widest := 0.0
	for r in rocks:
		widest = maxf(widest, reach[r])
	_check(rocks.size() == int(m["count"]) + 1 and widest > float(m["radius"]) * 1.9, "sem rocha gigante")
	_area().set("count", 0)
	_player.set("hp", float(_player.get("max_hp")) * 0.5)
	_cast_area(m)
	reach = _area().get("reach")
	for r in _entries("METEOR"):
		_check(reach[r] < float(m["radius"]) * 1.5, "rocha gigante com meia vida")
	_area().set("count", 0)
	_player.set("hp", float(_player.get("max_hp")))


func _overheat() -> void:
	_clear()
	_a = _put(Vector2(-150, 0))
	_combat.call("set_burn_stacks", _a, 4)
	_area().call("_combust_all", Vector2.ZERO, 220.0, 1.5)
	_check(_burn(_a) == 0 and _lost(_a) > 0.0, "Superaquecimento não estourou em volta")


func _aqua() -> void:
	_clear()
	_a = _put(Vector2(-45, 0))
	_b = _put(Vector2(45, 0))
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _evo("aqua-cutter"))
	_check(_lost(_a) > 0.0 and _lost(_b) > 0.0, "Hidrocorte evoluído: trás %.1f, frente %.1f" % [_lost(_a), _lost(_b)])


func _unbalance() -> void:
	_clear()
	_a = _put(Vector2(200, 0))
	var phase: PackedInt32Array = _horde.get("phase")
	phase[_i(_a)] = PH_AIM
	_horde.set("phase", phase)
	var haz: Node = _horde.get("hazards")
	haz.call("clear")
	haz.call("add_zone", Vector2(200, 0), 30.0, 5.0, 1.0, Color.WHITE, 0, _a)
	haz.call("add_zone", Vector2(300, 0), 30.0, 5.0, 1.0, Color.WHITE, 0)
	_combat.call("cancel_foe", _a)
	_check((_horde.get("phase") as PackedInt32Array)[_i(_a)] == PH_WALK, "golpe preparado não foi cancelado")
	_check(int(haz.get("count")) == 1, "aviso do inimigo ficou no chão")
	haz.call("clear")


func _shield() -> void:
	_clear()
	_a = _put(Vector2(80, 0))
	_b = _put(Vector2(95, 12))
	_player.set("leaf_shield", 0)
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _evo("trailblaze"))
	_check(int(_player.get("leaf_shield")) == 2, "escudo de folhas: %d acúmulos" % int(_player.get("leaf_shield")))
	_player.call("add_leaf_shield", 20)
	_check(int(_player.get("leaf_shield")) == 6, "escudo passou do teto")
	_player.global_position = Vector2.ZERO
	_player.set("dev_god", false)
	var taken: Array[float] = []
	for n in [0, 6]:
		_player.set("leaf_shield", n)
		_player.set("_hurt_cd", 0.0)
		_player.set("hp", 100.0)
		_player.call("hurt", 60.0)
		taken.append(100.0 - float(_player.get("hp")))
	_check(absf(taken[0] - taken[1] - 18.0) < 0.01, "escudo tirou %.1f" % (taken[0] - taken[1]))
	_player.set("dev_god", true)
	_player.set("hp", float(_player.get("max_hp")))
	_player.set("leaf_shield", 0)


## Estrela: o braço de cima pega quem está acima do alvo; a diagonal sem braço, não.
func _star_start() -> void:
	_clear()
	_a = _put(Vector2(120, 0))
	_b = _put(Vector2(106, -55))
	var d := _put(Vector2(150, -48))
	_d = float(d)
	# A Brasa é um tiro do ShotSystem (plano 2026-12-09-fogo-no-sistema-comum).
	var m := _evo("ember")
	(load("res://scripts/shot_system.gd") as Script).call("of", self).call("fire", m, Vector2.ZERO, 0.0, float(m["dmg"]), Color.WHITE)


func _star_check() -> void:
	_check(_lost(_a) > 0.0, "a Brasa não acertou")
	_check(_lost(_b) > 0.0 and _lost(_b) < _lost(_a), "braço de cima da estrela: %.1f (alvo %.1f)" % [_lost(_b), _lost(_a)])
	_check(_lost(int(_d)) == 0.0, "a estrela feriu fora dos braços")


func _vine_start() -> void:
	_clear()
	_a = _put(Vector2.from_angle(0.9) * 80.0)
	_player.set("aim", 0.0)
	_d = _at(_a).distance_to(Vector2(float(_evo("vine-whip")["radius"]) * 0.62, 0))
	_caster.call("spawn_generic", _evo("vine-whip"))


func _vine_check() -> void:
	var m := _evo("vine-whip")
	var focus := Vector2(float(m["radius"]) * 0.62, 0)
	_check(_lost(_a) > float(m["dmg"]) * 1.5, "açoite e choque: perdeu %.1f (dano %.1f)" % [_lost(_a), float(m["dmg"])])
	_check(_at(_a).distance_to(focus) < _d * 0.5, "o cipó não arrastou: %s" % str(_at(_a)))


func _leech_start() -> void:
	_clear()
	_a = _put(Vector2(90, 0))
	_player.set("hp", 40.0)
	_player.set("regen", 0.0)
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", _evo("bouncy-bubble"))


func _leech_check() -> void:
	_check(_lost(_a) > 0.0, "a bolha não acertou")
	_check(float(_player.get("hp")) > 40.0, "a bolha não curou")
	_player.set("hp", float(_player.get("max_hp")))


func _hop_start() -> void:
	_clear()
	_player.set("aim", -PI * 0.5)
	_caster.call("spawn_generic", _evo("seed-bomb"))
	_check(int(_shots().get("count")) == 1, "semente não saiu")


## Passado o tempo de voo (0,95 s) a semente já explodiu e a segunda está no ar, sem a marca de quicar.
func _hop_mid() -> void:
	var s := _shots()
	_check(int(s.get("count")) == 1, "sem segunda semente: %d tiros" % int(s.get("count")))
	if int(s.get("count")) == 1:
		_check(((s.get("flags") as PackedInt32Array)[0] & FLAG_HOP) == 0, "a segunda semente ainda quica")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
