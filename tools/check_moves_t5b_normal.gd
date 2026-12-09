extends SceneTree

## Regras de Normal, base e evolução (plano 2026-12-04-ataques-erros-e-evolucao, T5b).
## Uso: godot --headless --path . --script res://tools/check_moves_t5b_normal.gd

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
var _fire: Node
var _combat: Node
var _moves: Dictionary
var _hp := {}
var _a := -1
var _b := -1
var _d := 0.0
var _c := -1
var _walk := 0.0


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
		_fire = _player.get_node("FireCast")
		_combat = root.get_node("Combat")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_player.global_position = Vector2.ZERO
		_fang()
		_giga()
		_extreme()
		_uproar()
		_pair()
		_ambush()
		_grudge()
		_tackle_start()
	elif _tick == 20:
		_tackle_check()
		_bite_start()
	elif _tick == 45:
		_bite_check()
		_boom_start()
	elif _tick == 52:
		_check(_lost(_a) == 0.0, "a Explosão feriu antes do aviso")
	elif _tick == 120:
		_boom_check()
		_prism_start()
	elif _tick == 200:
		_prism_check()
		_roll_start()
	elif _tick > 200 and _tick <= 215:
		_walk += 20.0
	elif _tick == 280:
		_roll_check()
		_tri_start()
	elif _tick == 310:
		_tri_check()
		_far_start()
	elif _tick == 312:
		_far_mid()
	elif _tick == 420:
		_far_check()
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("MOVES_T5B_OK")
			quit()
		_done = true
		return true
	if _tick > 5:
		_player.global_position = Vector2(_walk, 0) if _tick > 200 and _tick < 280 else Vector2.ZERO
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


func _cast(id: String, evolved := true) -> Dictionary:
	var m := _evo(id) if evolved else (_moves[id] as Dictionary).duplicate(true)
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", m)
	return m


func _life(h: int, value: float) -> void:
	var hps: PackedFloat64Array = _horde.get("hp")
	hps[_i(h)] = value
	_horde.set("hp", hps)
	_hp[h] = value


func _fang() -> void:
	_clear()
	_a = _put(Vector2(30, 0))
	_b = _put(Vector2(40, 8))
	_life(_a, 1000.0)
	_life(_b, 50.0)
	var m := _cast("super-fang", false)
	var base := float(m["dmg"])
	var want := base + minf(0.2 * 1000.0, base * 3.0)
	_check(_lost(_b) == 0.0, "o Superdente mordeu mais de um")
	_check(_lost(_a) > want * 0.5 and _lost(_a) > base * 2.0, "mordida: %.1f (esperado perto de %.1f)" % [_lost(_a), want])


func _giga() -> void:
	_clear()
	_a = _put(Vector2(-70, 0))
	_player.set("grit", 4)
	_cast("body-slam")
	_check(_lost(_a) == 0.0 and int(_player.get("grit")) == 4, "Gigaimpacto saiu sem Revancha cheia")
	_player.set("grit", 5)
	_cast("body-slam")
	_check(_lost(_a) > 0.0 and int(_player.get("grit")) == 0, "Gigaimpacto: %.1f, Revancha %d" % [_lost(_a), int(_player.get("grit"))])


func _extreme() -> void:
	_clear()
	_player.set("extreme_t", 0.0)
	var slow_ := float(_player.call("speed_now"))
	_cast("quick-attack")
	_check(absf(float(_player.call("speed_now")) / slow_ - 1.25) < 0.01, "Ataque Rápido não acelerou")
	_player.set("extreme_t", 0.0)
	_player.global_position = Vector2.ZERO


func _uproar() -> void:
	_clear()
	var m := _evo("hyper-voice")
	_check(float(_caster.call("_uproar", m)) == 1.0, "Hipervoz sem inimigos mudou a recarga")
	for k in 5:
		_put(Vector2(60 + k * 8, 20))
	_check(absf(float(_caster.call("_uproar", m)) - 0.7) < 0.001, "Hipervoz com 5: %.2f" % float(_caster.call("_uproar", m)))
	for k in 10:
		_put(Vector2(60 + k * 6, -20))
	_check(float(_caster.call("_uproar", m)) == 0.5, "Hipervoz passou do piso")


func _pair() -> void:
	_clear()
	_cast("substitute")
	var area := _area()
	_check(int(area.get("count")) == 2, "Substituto evoluído: %d bonecos" % int(area.get("count")))
	_a = _put(Vector2(0, 40))
	for i in int(area.get("count")):
		area.call("_pop_decoy", i)
	var stun: PackedFloat64Array = _horde.get("stun")
	_check(_lost(_a) > 0.0, "o boneco não estourou")
	_check(stun[_i(_a)] > 0.0, "sem atordoar")
	area.set("count", 0)


func _ambush() -> void:
	_clear()
	_a = _put(Vector2(0, 50))
	_put(Vector2(12, 55))
	_hp_full()
	var m := _evo("fake-out")
	(_caster.get("_ambush_wait") as Dictionary).clear()
	_caster.call("_ambush", "fake-out", m, 0.3)
	_check(_lost(_a) == 0.0, "Emboscada com dois inimigos")
	_put(Vector2(-12, 55))
	_hp_full()
	(_caster.get("_ambush_wait") as Dictionary).clear()
	_caster.call("_ambush", "fake-out", m, 0.3)
	_check(_lost(_a) > 0.0, "a Emboscada não saiu")
	_check(float(_player.get("aim")) == 0.0, "a Emboscada não devolveu a mira")


## Vida cheia = hp igual ao máximo (o _put já põe BIG nos dois).
func _hp_full() -> void:
	pass


func _grudge() -> void:
	_clear()
	_a = _put(Vector2(40, 0))
	_b = _put(Vector2(0, 200))
	_player.call("note_foe", _b)
	_check(int(_player.call("grudge_target")) == _b, "Desquite não mira em quem bateu")
	_player.set("_foe_age", 9.0)
	_check(int(_player.call("grudge_target")) == _a, "Desquite não esqueceu")
	var m := _evo("retaliate")
	_shots().set("count", 0)
	_caster.call("counter_fire", m)
	_check(int(_shots().get("count")) == 0, "contragolpe sem ter lançado")
	(_caster.get("_cast_at") as Dictionary)["retaliate"] = _caster.get("_clock")
	(_caster.get("_countered") as Dictionary)["retaliate"] = 0
	for k in 6:
		_caster.call("counter_fire", m)
	_check(int(_shots().get("count")) == 3, "contragolpes: %d" % int(_shots().get("count")))
	_shots().set("count", 0)


## Dois toques e o terceiro (evoluído: o segundo) é o Derribo com a onda.
func _tackle_start() -> void:
	_clear()
	_a = _put(Vector2(100, 0))
	_cast("tackle")
	_cast("tackle")


func _tackle_check() -> void:
	_check(_lost(_a) > 0.0, "sem onda de choque do Derribo")


func _bite_start() -> void:
	_clear()
	_a = _put(Vector2(30, 0))
	_life(_a, 1000.0)
	_cast("super-fang")
	_d = _lost(_a)


func _bite_check() -> void:
	_check(_lost(_a) > _d * 1.4, "sem segunda mordida: %.1f depois %.1f" % [_d, _lost(_a)])


func _boom_start() -> void:
	_clear()
	_a = _put(Vector2(60, 0))
	_b = _put(Vector2(140, 0))
	_c = _put(Vector2(172, 0))
	_life(_b, 1.0)
	_player.set("hp", 100.0)
	_player.set("regen", 0.0)
	_player.set("grit", 0)
	_cast("explosion")


func _boom_check() -> void:
	_check(_lost(_a) > 0.0, "a Explosão não feriu")
	_check(absf(float(_player.get("hp")) - 94.0) < 0.1, "custo de vida: %.1f" % float(_player.get("hp")))
	_check(_i(_b) < 0, "o de 1 de vida não caiu")
	_check(_lost(_c) > 0.0, "sem reação em cadeia")
	_player.set("hp", float(_player.get("max_hp")))


func _prism_start() -> void:
	_clear()
	var m := _evo("hyper-beam")
	var r := float(m["radius"])
	# Fora da faixa do raio, no caminho do raio de +25°.
	_a = _put(Vector2(r, 0) + Vector2.from_angle(0.436) * 100.0)
	_b = _put(Vector2(80, 0))
	_cast("hyper-beam")


func _prism_check() -> void:
	_check(_lost(_b) > 0.0, "o Hiper-raio não saiu")
	_check(_lost(_a) > 0.0 and _lost(_a) < _lost(_b) * 0.8, "prisma: %.1f (raio %.1f)" % [_lost(_a), _lost(_b)])


func _roll_start() -> void:
	_clear()
	_walk = 0.0
	_area().set("count", 0)
	_cast("rapid-spin")
	_d = float(int(_evo("rapid-spin")["count"]))


## Andou 300 px com os giros no ar: ganhou as 4 voltas extras.
func _roll_check() -> void:
	_check(int(_area().get("count")) == 0, "os giros não acabaram")
	_check(int((_area().get("reach") as PackedFloat32Array)[0]) == 4, "voltas extras: %s" % str((_area().get("reach") as PackedFloat32Array)[0]))


func _tri_start() -> void:
	_clear()
	_player.global_position = Vector2.ZERO
	_a = _put(Vector2(80, 0))
	_cast("tri-attack")
	_check(int(_shots().get("count")) == 1, "Triataque: tiros %d" % int(_shots().get("count")))


func _tri_check() -> void:
	_check(_lost(_a) > 0.0, "o Triataque não acertou")
	var n := int(_shots().get("count"))
	_check(n == 3, "o triângulo não se partiu em três: %d" % n)


func _far_start() -> void:
	_clear()
	_a = _put(Vector2(40, 0))
	_b = _put(Vector2(0, 250))
	_life(_b, 1.0)
	_c = _put(Vector2(-200, 0))
	var m := (_moves["swift"] as Dictionary).duplicate(true)
	m["count"] = 1
	m["carry"] = 1
	_player.set("count_add", 0)
	_caster.call("spawn_generic", m)


func _far_mid() -> void:
	var targets: PackedInt32Array = _shots().get("target")
	_check(int(_shots().get("count")) == 1 and targets[0] == _b, "Rapidez não mirou no mais distante")


func _far_check() -> void:
	_check(_i(_b) < 0, "a estrela não derrubou o alvo")
	_check(_lost(_c) > 0.0, "a estrela não seguiu para o próximo: perto %.1f, longe %.1f" % [_lost(_a), _lost(_c)])


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
