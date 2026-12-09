extends SceneTree

## Golpe crítico (plano 2026-12-04-golpes-voador, T1; web: combat.js isCrit, CRIT_MUL 1,5): melhoria de acampamento,
## trait de companheiro, crítico do golpe e contra envenenados, companheiro, nós do Fogo e dano contínuo.
## Uso: godot --headless --path . --script res://tools/check_crit_t1.gd

const BIG := 100000.0
const FLAG_ALLY := 1 << 24

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _rng: Node
var _moves: Dictionary
var _a := -1
var _b := -1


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
	if _scene == null or _done:
		return false
	_tick += 1
	if _tick < 5:
		return false
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_rng = root.get_node("Rng")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_clear()
		_perks()
		_traits()
		_strikes()
		_poisoned()
		_ally()
		_shot_flags()
		# Dano contínuo: dois envenenados iguais, um com chance 0 e outro com chance 1.
		_clear()
		_chance(0.0)
		_a = _put(Vector2(400, 0))
		_combat.call("poison", _a, 4)
		return false
	_player.global_position = Vector2.ZERO
	if _tick == 125:
		var plain := _lost(_a)
		_clear()
		_chance(1.0)
		_b = _put(Vector2(400, 0))
		_combat.call("poison", _b, 4)
		_a = int(plain)
	if _tick == 245:
		_check(_a > 0 and int(_lost(_b)) == _a, "veneno não critica: %d com chance 0, %d com chance 1" % [_a, int(_lost(_b))])
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("CRIT_T1_OK")
			quit()
		_done = true
		return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _chance(p: float) -> void:
	_player.set("crit_chance", p)


func _prof(extra: Dictionary) -> int:
	var m := {"id": "crit-test-%d" % extra.hash(), "type": "flying", "kind": "projectile"}
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _hit(h: int, prof: int, dmg := 100.0) -> Array:
	var before := _lost(h)
	var crit := bool(_combat.call("strike", h, dmg, "teste", prof))
	return [crit, _lost(h) - before]


func _perks() -> void:
	var up := root.get_node("Upgrades")
	_check((up.call("ids", "poke") as Array).has("crit"), "o acampamento não oferece Golpe Crítico")
	_check(int(up.call("max_level", "poke", "crit")) == 10 and int(up.call("cost", "poke", "crit", 0)) == 110, "teto ou preço do Golpe Crítico")
	var data: Dictionary = root.get_node("SaveGame").call("data")
	data["pupg"][str(up.call("root_of", 4))] = {"crit": 3}
	var p: RefCounted = up.call("perks_for", 4)
	_check(is_equal_approx(float(p.get("crit")), 0.09), "3 níveis deveriam dar 9%%: %s" % p.get("crit"))
	var old: RefCounted = _player.get("perks")
	_player.set("perks", p)
	_player.call("rebuild_stats")
	_check(is_equal_approx(float(_player.get("crit_chance")), 0.09), "o jogador não leu a melhoria: %s" % _player.get("crit_chance"))
	var bonus: RefCounted = (load("res://scripts/ally_bonus.gd") as GDScript).new()
	bonus.set("crit", 0.10)
	_player.call("set_bonus", bonus)
	_check(is_equal_approx(float(_player.get("crit_chance")), 0.19), "melhoria + trait: %s" % _player.get("crit_chance"))
	_player.call("set_bonus", (load("res://scripts/ally_bonus.gd") as GDScript).new())
	_player.set("perks", old)
	_player.call("rebuild_stats")
	_check(is_equal_approx(float(_player.get("crit_chance")), 0.0), "sem melhoria nem trait a chance é 0")
	data["pupg"].erase(str(up.call("root_of", 4)))


func _traits() -> void:
	var rolls: GDScript = load("res://scripts/ally_roll.gd")
	var found := false
	for fam: Dictionary in rolls.call("families"):
		found = found or str(fam["id"]) == "crit"
	_check(found, "a trait Vínculo Crítico continua fora do sorteio")


func _strikes() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	var plain := _prof({})
	var combat_rng: RandomNumberGenerator = _rng.get("combat")
	_chance(0.0)
	var state := combat_rng.state
	var r := _hit(h, plain)
	var base := float(r[1])
	_check(not bool(r[0]) and base > 0.0, "sem chance não critica")
	_check(combat_rng.state == state, "sem chance não pode sortear no Rng")
	_chance(1.0)
	r = _hit(h, plain)
	_check(bool(r[0]) and absf(float(r[1]) - base * 1.5) <= 1.0, "crítico ×1,5: %s contra %s" % [r[1], base])
	var before := _lost(h)
	_check(bool(_combat.call("crit_hurt", h, 100.0, "teste")) and absf(_lost(h) - before - base * 1.5) <= 1.0, "crit_hurt (nós do Fogo) ×1,5")
	_check(not bool(_combat.get("crit_now")), "a marca de crítico ficou ligada")
	_chance(0.0)
	r = _hit(h, _prof({"crit": 1.0}))
	_check(bool(r[0]), "o crítico do golpe vale sem chance do jogador")
	_chance(0.3)
	var hits := 0
	for k in 4000:
		if bool(_combat.call("strike", h, 1.0, "teste", plain)):
			hits += 1
	_check(absf(float(hits) / 4000.0 - 0.3) < 0.03, "frequência de 30%%: %d em 4000" % hits)
	_chance(0.0)
	var cutter := int(_combat.call("profile", _moves["air-cutter"]))
	hits = 0
	for k in 4000:
		if bool(_combat.call("strike", h, 1.0, "teste", cutter)):
			hits += 1
	_check(absf(float(hits) / 4000.0 - 0.15) < 0.025, "Cortador de Ar 15%%: %d em 4000" % hits)


func _poisoned() -> void:
	_clear()
	_chance(0.0)
	var h := _put(Vector2(400, 0))
	var k := _prof({"type": "poison", "poison": 1, "critVsPoison": 1.0})
	_check(not bool(_combat.call("strike", h, 10.0, "teste", k)), "sem veneno antes, não critica")
	_check(bool(_combat.call("strike", h, 10.0, "teste", k)), "contra envenenado a chance extra vale")


func _ally() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_chance(1.0)
	_combat.set("by_ally", true)
	_check(not bool(_combat.call("strike", h, 10.0, "teste", _prof({}))), "a chance do jogador não vale para companheiro")
	_check(bool(_combat.call("strike", h, 10.0, "teste", _prof({"crit": 1.0}))), "o crítico do golpe vale para companheiro")
	_combat.set("by_ally", false)
	_chance(0.0)


func _shot_flags() -> void:
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	var move: Dictionary = _moves["razor-leaf"]
	for ally in [false, true]:
		shots.set("count", 0)
		_combat.set("by_ally", ally)
		shots.call("fire", move, Vector2(0, -300), 0.0, 5.0, Color.WHITE, 0)
		_combat.set("by_ally", false)
		var n := int(shots.get("count"))
		var flags: PackedInt32Array = shots.get("flags")
		_check(n > 0 and ((flags[0] & FLAG_ALLY) != 0) == ally, "marca de tiro de companheiro (%s)" % ally)
	shots.set("count", 0)


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")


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


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
