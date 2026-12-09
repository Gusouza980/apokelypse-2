extends SceneTree

## Correções do fechamento (plano 2026-12-04-ataques-erros-e-evolucao, T7): dano da Erupção pela vida, linhas
## laterais da Magnitude evoluída, a 2ª onda da Pataleta evoluída os alvos e o ritmo da Erupção.
## Uso: godot --headless --path . --script res://tools/check_moves_t7_fix.gd

const BIG := 100000.0
const K_QUAKE := 16
const K_STUNZONE := 17
const K_METEOR := 5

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
				print("MOVES_T7_OK")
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
		[[1, _erupt]],
		[[1, _targets]],
		[[1, _rhythm]],
		[[1, _quake_plain]],
		[[1, _quake_evo], [40, _quake_check]],
		[[1, _stomp], [30, _stomp_first], [66, _stomp_second]],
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


# ---------------------------------------------------------------- testes

## [rochas, dano de cada] com a vida em `frac`.
## Rochas da Erupção: entradas METEOR do AreaSystem (plano 2026-12-09-fogo-no-sistema-comum).
func _rocks(frac: float) -> Array:
	_area().set("count", 0)
	_player.set("hp", float(_player.get("max_hp")) * frac)
	_area().call("cast", _moves["eruption"], _player, 100.0, Color.WHITE)
	var power: Array = _field("power", K_METEOR)
	var out := [power.size(), float(power[0]) if power.size() > 0 else 0.0]
	_area().set("count", 0)
	_player.set("hp", float(_player.get("max_hp")))
	return out


func _erupt() -> void:
	var n := int(_moves["eruption"]["count"])
	for case: Array in [[1.0, n, 100.0], [0.5, roundi(n * 0.5), 80.0], [0.01, 1, 60.4]]:
		var got := _rocks(case[0])
		_check(got[0] == case[1] and absf(got[1] - case[2]) < 0.01, "Erupção com %.0f%% de vida: %d rochas de %.1f" % [case[0] * 100.0, got[0], got[1]])


func _field(name_: String, k: int) -> Array:
	var area := _area()
	var kinds: PackedInt32Array = area.get("kind")
	var values: Variant = area.get(name_)
	var out := []
	for i in int(area.get("count")):
		if kinds[i] == k:
			out.append(values[i])
	return out


func _quake_plain() -> void:
	var m: Dictionary = (_moves["magnitude"] as Dictionary).duplicate(true)
	_area().call("cast", m, _player, 100.0, Color.WHITE)
	_check(_kinds(K_QUAKE) == 1, "Magnitude sem evolução: %d linhas" % _kinds(K_QUAKE))


func _quake_evo() -> void:
	_a = _put(Vector2.from_angle(0.45) * 68.0)
	_area_cast("magnitude")
	var waves := _field("firing", K_QUAKE)
	var power := _field("power", K_QUAKE)
	var reach := _field("reach", K_QUAKE)
	_check(waves.size() == 3, "Magnitude evoluída: %d linhas" % waves.size())
	if waves.size() != 3:
		return
	var side := mini(5, maxi(1, roundi(float(waves[0]) * 0.6)))
	_check(waves[1] == side and waves[2] == side, "ondas laterais: %s (principal %d)" % [waves, waves[0]])
	_check(absf(power[1] / power[0] - 0.6) < 0.01 and absf(reach[2] / reach[0] - 0.8) < 0.01, "força ou raio das laterais")


func _quake_check() -> void:
	_check(_lost(_a) > 0.0, "a linha lateral não feriu")


func _stomp() -> void:
	_a = _put(Vector2(100, 0))
	_b = _put(Vector2(100, 92))
	_area_cast("stomping-tantrum")
	_check(_kinds(K_STUNZONE) == 1, "Pataleta: %d zonas no lançamento" % _kinds(K_STUNZONE))


func _stomp_first() -> void:
	_d = _lost(_a)
	_check(_d > 0.0 and _lost(_b) == 0.0, "1ª onda: no alvo %.0f, ao lado %.0f" % [_d, _lost(_b)])


func _stomp_second() -> void:
	_check(_lost(_b) > 0.0 and absf(_lost(_b) - _d) <= 1.5 and _lost(_a) > _d * 1.5, "2ª onda: no alvo %.0f, ao lado %.0f (1ª %.0f)" % [_lost(_a), _lost(_b), _d])


## Pontos onde as rochas de um lançamento vão cair.
func _spots() -> Array:
	_area().set("count", 0)
	var m: Dictionary = (_moves["eruption"] as Dictionary).duplicate(true)
	m["count"] = 40
	_area().call("cast", m, _player, 10.0, Color.WHITE)
	var out := _field("at", K_METEOR)
	_area().set("count", 0)
	return out


func _targets() -> void:
	_player.set("hp", float(_player.get("max_hp")))
	_player.set("aim", 0.0)
	# O mais distante nasce primeiro: pela ordem da lista, ele seria o primeiro alvo.
	var far := _put(Vector2(-330, 0))
	_put(Vector2(900, 0))
	var close: Array[int] = []
	for k in 6:
		close.append(_put(Vector2(0, 40 + k * 30)))
	var used := {}
	for p: Vector2 in _spots():
		var ok := false
		for h in close:
			var d := p - _at(h)
			if absf(d.x) <= 8.01 and absf(d.y) <= 6.01:
				ok = true
				used[h] = true
		_check(ok, "rocha fora dos 6 mais próximos: %s (distante em %s)" % [p, _at(far)])
	_check(used.size() >= 4, "o sorteio usou só %d alvos" % used.size())
	_player.set("aim_mouse", true)
	for p: Vector2 in _spots():
		_check(p.length() >= 135.9 and p.length() <= 196.1 and absf(p.angle()) <= 0.1801, "mira manual: rocha em %s" % p)
	_player.set("aim_mouse", false)
	_clear()
	var wide := 0.0
	for p: Vector2 in _spots():
		_check(absf(p.x) <= 140.01 and absf(p.y) <= 110.01, "sem alvo: rocha em %s" % p)
		wide = maxf(wide, p.length())
	_check(wide > 60.0, "sem alvo: rochas juntas demais")


func _rhythm() -> void:
	_area().set("count", 0)
	_player.set("hp", float(_player.get("max_hp")))
	var m := _evo("eruption")
	_area().call("cast", m, _player, 10.0, Color.WHITE)
	var n := int(m["count"])
	var fall := float(m["fall"])
	var ages := _field("age", K_METEOR)
	var lives := _field("life", K_METEOR)
	var vis := _field("_vis", K_METEOR)
	_check(ages.size() == n + 1, "ritmo: %d rochas" % ages.size())
	var times := []
	var giant := 0.0
	for r in ages.size():
		# Tempo até cair: vida − idade (a idade começa negativa na espera de cada rocha).
		if float(vis[r]) > 0.5:
			giant = float(lives[r]) - float(ages[r])
		else:
			times.append(float(lives[r]) - float(ages[r]))
	for i in times.size():
		_check(absf(float(times[i]) - fall - 0.09 * i) < 0.001, "ritmo: rocha %d cai em %.2f s" % [i, times[i]])
	_check(absf(giant - fall - 0.09 * n - 0.1) < 0.001, "ritmo: gigante cai em %.2f s" % giant)
	_area().set("count", 0)
