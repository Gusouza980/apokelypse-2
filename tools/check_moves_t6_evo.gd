extends SceneTree

## Regras de evolução de Psíquico e Veneno (plano 2026-12-04-ataques-erros-e-evolucao, T6).
## Uso: godot --headless --path . --script res://tools/check_moves_t6_evo.gd

const BIG := 100000.0
const K_PATCH := 7
const K_ORBIT := 8
const K_ECHO := 10
const K_SPIKE := 13
const K_CUT := 21
const FLAG_WAVECHILD := 1 << 18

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
var _n := 0
var _steps: Array = [] ## [tique relativo, Callable]
var _queue: Array = []
var _start := 0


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
	if _tick < 5:
		return false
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
		_plan()
	_player.global_position = Vector2.ZERO
	_player.set("aim", 0.0)
	if _steps.is_empty():
		if _queue.is_empty() or _fail != "":
			if _fail != "":
				push_error(_fail)
				quit(1)
			else:
				print("MOVES_T6_OK")
				quit()
			_done = true
			return true
		_clear()
		_start = _tick
		_steps = (_queue.pop_front() as Array).duplicate()
	while not _steps.is_empty() and _tick - _start >= int(_steps[0][0]):
		(_steps.pop_front()[1] as Callable).call()
	return false


func _plan() -> void:
	_queue = [
		[[1, _wave], [30, _wave_check]],
		[[1, _spiral], [12, _spiral_mid], [120, _spiral_check]],
		[[1, _beam_bounce]],
		[[1, _chain_loop]],
		[[1, _pull], [45, _pull_check]],
		[[1, _twin]],
		[[1, _zone], [85, _zone_before], [100, _zone_after]],
		[[1, _mist], [160, _mist_before], [200, _mist_after]],
		[[1, _trail], [60, _trail_check]],
		[[1, _trail_hit], [20, _trail_hit_check]],
		[[1, _sludge], [30, _sludge_check]],
		[[1, _sting], [30, _sting_check]],
		[[1, _gas], [190, _gas_before], [240, _gas_after]],
		[[1, _spikes], [30, _spikes_age], [70, _spikes_check]],
		[[1, _acid], [40, _acid_check]],
		[[1, _venom], [30, _venom_check]],
		[[1, _moat], [55, _moat_check]],
		[[1, _cross], [60, _cross_check]],
		[[1, _stored], [40, _stored_check]],
	]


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


func _conf(h: int) -> int:
	return int(_combat.call("conf_stacks", h))


func _poison(h: int) -> int:
	return int(_combat.call("poison_stacks", h))


func _desv(h: int) -> bool:
	return bool(_combat.call("in_desv", h))


func _cast(id: String) -> Dictionary:
	var m := _evo(id)
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", m)
	return m


func _area_cast(id: String) -> Dictionary:
	var m := _evo(id)
	_player.set("aim", 0.0)
	_area().call("cast", m, _player, float(m["dmg"]), Color.WHITE)
	return m


func _kinds(k: int) -> int:
	var area := _area()
	var kinds: PackedInt32Array = area.get("kind")
	var n := 0
	for i in int(area.get("count")):
		if kinds[i] == k:
			n += 1
	return n


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


# ---------------------------------------------------------------- Psíquico

func _wave() -> void:
	_a = _put(Vector2(60, 0))
	_combat.call("confuse", _a, 3, 0.0)
	_cast("confusion")
	_n = 0


func _wave_check() -> void:
	var shots := _shots()
	var flags: PackedInt32Array = shots.get("flags")
	var kids := 0
	for i in int(shots.get("count")):
		if (flags[i] & FLAG_WAVECHILD) != 0:
			kids += 1
	_check(kids >= 2 and kids <= 8, "Confusão: %d ondas filhas" % kids)


func _spiral() -> void:
	_a = _put(Vector2(190, 0))
	_b = _put(Vector2(-190, 0))
	_combat.call("confuse", _a, 3, 0.0)
	_cast("psychic")


func _spiral_mid() -> void:
	var shots := _shots()
	var pos: PackedVector2Array = shots.get("pos")
	var n := int(shots.get("count"))
	var far := 0.0
	for i in n:
		far = maxf(far, pos[i].length())
	_check(n >= 8 and far < 45.0, "Psíquico: %d tiros, o mais longe a %.0f px durante o giro" % [n, far])


func _spiral_check() -> void:
	_check(_lost(_a) > _lost(_b) * 2.0 and _lost(_a) > 0.0, "Psíquico: no confuso %.0f, no outro %.0f" % [_lost(_a), _lost(_b)])


func _beam_bounce() -> void:
	_a = _put(Vector2(80, 0))
	_b = _put(Vector2(90, 100))
	_combat.call("force_desv", _a, 10.0)
	_check(_desv(_a), "force_desv não ligou o Desvarío")
	var m := _area_cast("psybeam")
	_check(_lost(_b) > float(m["dmg"]) * 0.4, "Psicorraio não saltou: %.1f" % _lost(_b))


func _chain_loop() -> void:
	_a = _put(Vector2(60, 0))
	_b = _put(Vector2(110, 0))
	var m := _area_cast("psyshock")
	_check(_lost(_a) > float(m["dmg"]) * 1.4, "Psicocolisão sem laço: %.1f" % _lost(_a))
	_check(_desv(_b), "Psicocolisão: o último não entrou em Desvarío")


func _pull() -> void:
	_a = _put(Vector2(55, 0))
	_area_cast("extrasensory")
	_d = _lost(_a)


func _pull_check() -> void:
	_check(_at(_a).length() < 45.0 and _lost(_a) > _d * 1.5, "Extrassensorial: a %.0f px, dano %.0f -> %.0f" % [_at(_a).length(), _d, _lost(_a)])


func _twin() -> void:
	_area_cast("teleport")
	_check(_kinds(K_ECHO) == 2, "Teletransporte: %d ecos" % _kinds(K_ECHO))
	_player.global_position = Vector2.ZERO


func _zone() -> void:
	_a = _put(Vector2(100, 0))
	_b = _put(Vector2(170, 0))
	_area_cast("trick-room")


func _zone_before() -> void:
	_n = _conf(_a)
	_d = _lost(_a)
	_check(_at(_a).distance_to(_at(_b)) < 45.0, "Sala Invertida não puxou: %.0f px" % _at(_a).distance_to(_at(_b)))


func _zone_after() -> void:
	_check(_n >= 1 and _conf(_a) < _n, "Sala Invertida: batida não gastou a confusão (%d -> %d)" % [_n, _conf(_a)])
	_check(_lost(_a) > _d, "Sala Invertida: batida sem dano")


func _mist() -> void:
	_a = _put(Vector2(150, 0))
	_area().call("mist", Vector2(100, 0), 100.0, _evo("mist-ball"))


func _mist_before() -> void:
	_d = _lost(_a)


func _mist_after() -> void:
	# A névoa (raio 40) não alcança o alvo a 50 px; só o colapso (×1,15) chega, e puxa.
	_check(_lost(_a) - _d > 100.0 and _at(_a).x < 120.0, "colapso da névoa: dano %.0f -> %.0f, x %.0f" % [_d, _lost(_a), _at(_a).x])


func _trail() -> void:
	_cast("psycho-cut")


func _trail_check() -> void:
	_check(_kinds(K_CUT) >= 3, "Corte Psíquico: %d cortes residuais" % _kinds(K_CUT))


func _trail_hit() -> void:
	_a = _put(Vector2(100, 0))
	_area().call("cut_trail", Vector2(100, 0), _evo("psycho-cut"))


func _trail_hit_check() -> void:
	_check(_conf(_a) >= 1 and _lost(_a) == 0.0, "corte residual: confusão %d, dano %.0f" % [_conf(_a), _lost(_a)])


# ---------------------------------------------------------------- Veneno

func _sludge() -> void:
	_a = _put(Vector2(60, 0))
	_b = _put(Vector2(60, 34))
	_cast("sludge")


func _sludge_check() -> void:
	_check(_kinds(K_PATCH) >= 1, "Lama Tóxica sem poça")
	_check(_poison(_b) >= 2 and _poison(_a) >= 2 and _lost(_b) > 0.0, "Lama Tóxica: veneno %d e %d, dano ao lado %.0f" % [_poison(_a), _poison(_b), _lost(_b)])


func _sting() -> void:
	_a = _put(Vector2(40, 0))
	_b = _put(Vector2(80, 0))
	_combat.call("poison", _a, 1)
	_combat.call("poison", _b, 1)
	var m := _evo("poison-sting")
	m["count"] = 1
	_shots().call("fire", m, Vector2.ZERO, 0.0, 10.0, Color.WHITE)


func _sting_check() -> void:
	_check(_lost(_a) > 0.0 and _lost(_b) > 0.0, "Ferrão não atravessou o envenenado: %.0f e %.0f" % [_lost(_a), _lost(_b)])


func _gas() -> void:
	_a = _put(Vector2(55, 0))
	_area_cast("toxic")


func _gas_before() -> void:
	_check(_lost(_a) == 0.0, "a poça alcançou o alvo do teste do gás: %.0f" % _lost(_a))


func _gas_after() -> void:
	_check(_lost(_a) > 0.0 and _poison(_a) >= 1, "Tóxico sem nuvem de gás: %.0f" % _lost(_a))


func _spikes() -> void:
	_a = _put(Vector2(100, 105))
	_area_cast("toxic-spikes")


func _spikes_age() -> void:
	_d = _lost(_a)
	var area := _area()
	var kinds: PackedInt32Array = area.get("kind")
	var ages: PackedFloat32Array = area.get("age")
	var lives: PackedFloat32Array = area.get("life")
	for i in int(area.get("count")):
		if kinds[i] == K_SPIKE:
			ages[i] = lives[i] - 0.05
	area.set("age", ages)


func _spikes_check() -> void:
	_check(_d == 0.0 and _lost(_a) > 0.0 and _poison(_a) >= 1, "Espinhos não saltaram: %.0f -> %.0f" % [_d, _lost(_a)])


func _acid() -> void:
	_a = _put(Vector2(40, 0))
	_b = _put(Vector2(40, 55))
	var m := _evo("acid-spray")
	m["count"] = 1
	_d = 20.0
	_shots().call("fire", m, Vector2.ZERO, 0.0, _d, Color.WHITE)


func _acid_check() -> void:
	_check(_lost(_a) >= _d * 1.4, "chuva ácida: o primeiro levou %.0f" % _lost(_a))
	_check(bool(_combat.call("is_corroded", _a)) and bool(_combat.call("is_corroded", _b)), "chuva ácida sem corrosão")


func _venom() -> void:
	_a = _put(Vector2(40, 0))
	_b = _put(Vector2(40, 40))
	_combat.call("poison", _a, 1)
	var m := _evo("venoshock")
	m["count"] = 1
	_shots().call("fire", m, Vector2.ZERO, 0.0, 20.0, Color.WHITE)


func _venom_check() -> void:
	_check(_lost(_b) > 0.0 and _poison(_b) >= 2, "Venenochoque sem estouro: %.0f, veneno %d" % [_lost(_b), _poison(_b)])


func _moat() -> void:
	_area_cast("sludge-wave")


func _moat_check() -> void:
	_check(_kinds(K_PATCH) == 6, "fosso da Onda de Lama: %d poças" % _kinds(K_PATCH))


func _cross() -> void:
	_a = _put(Vector2(140, 0))
	var m := _evo("cross-poison")
	_player.set("aim", 0.0)
	_caster.call("spawn_generic", m)
	_check(_lost(_a) == 0.0, "o corte alcançou o alvo distante")


func _cross_check() -> void:
	_check(_lost(_a) > 0.0 and _poison(_a) >= 1, "o X não saiu voando: %.0f" % _lost(_a))


# ---------------------------------------------------------------- Poder Armazenado

func _stored() -> void:
	var buffs: RefCounted = _player.get("buffs")
	buffs.call("clear")
	var plain := _evo("stored-power")
	_area_cast("stored-power")
	var n0 := _orbs()
	_d = _orb_power()
	for k in 5:
		buffs.call("cast", _moves["calm-mind"])
	_area_cast("stored-power")
	_check(int(buffs.call("total_stacks")) == 5, "acúmulos: %d" % int(buffs.call("total_stacks")))
	_check(_orbs() == n0 + 1 and n0 == int(plain["count"]), "orbes: %d -> %d" % [n0, _orbs()])
	_check(absf(_orb_power() / _d - 1.2) < 0.01, "dano com 5 acúmulos: ×%.2f" % (_orb_power() / _d))
	_a = _put(Vector2(float(plain["radius"]), 0))
	_combat.call("force_desv", _a, 1.0)
	_n = 0


func _stored_check() -> void:
	var area := _area()
	var kinds: PackedInt32Array = area.get("kind")
	var slots: PackedInt32Array = area.get("slot")
	var gone := 0
	for i in int(area.get("count")):
		if kinds[i] == K_ORBIT:
			for o in 16:
				if bool(area.call("orb_gone", slots[i], o)):
					gone += 1
	_check(gone >= 1, "nenhum orbe estourou no alvo em Desvarío")


func _orbs() -> int:
	return _orb_field("firing")


func _orb_power() -> float:
	var area := _area()
	var kinds: PackedInt32Array = area.get("kind")
	for i in int(area.get("count")):
		if kinds[i] == K_ORBIT:
			return float((area.get("power") as PackedFloat32Array)[i])
	return 0.0


func _orb_field(name_: String) -> int:
	var area := _area()
	var kinds: PackedInt32Array = area.get("kind")
	for i in int(area.get("count")):
		if kinds[i] == K_ORBIT:
			return int((area.get(name_) as PackedInt32Array)[i])
	return 0
