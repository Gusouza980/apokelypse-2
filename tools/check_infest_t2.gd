extends SceneTree

## Melhorias da Infestação (plano 2026-12-05-golpes-inseto, T2; web: upgrades.js infestn, infestpct, multihit):
## acampamento, herói, carta por cima, companheiro (acerto, tiro) e dano contínuo.
## Uso: godot --headless --path . --script res://tools/check_infest_t2.gd

const BIG := 100000.0

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _infest: RefCounted
var _moves: Dictionary
var _bite := -1
var _ally: Node2D
var _h: Array[int] = []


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
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_infest = _combat.get("infest")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		var bite: Dictionary = (_moves["bug-bite"] as Dictionary).duplicate()
		bite.merge({"id": "infest-test-bite", "cat": ""}, true)
		_bite = int(_combat.call("profile", bite))
		_camp()
		_hero()
		_companion()
		_companion_shot()
	elif _tick > 5:
		_player.global_position = Vector2.ZERO
		if _ally != null:
			_ally.set_physics_process(false)
		if _tick == 90:
			_shot_landed()
			if _fail != "":
				push_error(_fail)
				quit(1)
			else:
				print("INFEST_T2_OK")
				quit()
			_done = true
			return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _camp() -> void:
	var up := root.get_node("Upgrades")
	var ids: Array = up.call("ids", "poke")
	_check(ids.has("infestn") and ids.has("infestpct") and ids.has("multihit"), "o acampamento não oferece as três")
	_check(int(up.call("max_level", "poke", "infestn")) == 4 and int(up.call("max_level", "poke", "infestpct")) == 4 and int(up.call("max_level", "poke", "multihit")) == 4, "teto 4")
	_check(int(up.call("cost", "poke", "infestn", 0)) == 130 and int(up.call("cost", "poke", "infestn", 1)) == 190 and int(up.call("cost", "poke", "multihit", 1)) == 210, "preços")


func _perks(dex: int, levels: Dictionary) -> RefCounted:
	var up := root.get_node("Upgrades")
	var data: Dictionary = root.get_node("SaveGame").call("data")
	data["pupg"][str(up.call("root_of", dex))] = levels
	return up.call("perks_for", dex)


func _hero() -> void:
	_check(int(_player.get("infest_add")) == 0 and int(_player.get("multi_add")) == 0, "sem melhoria, zero")
	_check(is_equal_approx(float(_combat.call("infest_spread")), 0.6), "base de 60%")
	var old: RefCounted = _player.get("perks")
	_player.set("perks", _perks(10, {"infestn": 2, "infestpct": 2, "multihit": 3}))
	_player.call("rebuild_stats")
	_check(int(_player.get("infest_add")) == 2 and int(_player.get("infest_link")) == 2 and int(_player.get("multi_add")) == 3, "o jogador não leu as melhorias")
	_check(is_equal_approx(float(_combat.call("infest_spread")), 0.8), "Elo 2 = 80%%: %s" % _combat.call("infest_spread"))
	var stacks: Dictionary = _player.get("stat_stacks")
	stacks["syn_multi"] = 1
	_player.call("rebuild_stats")
	_check(int(_player.get("multi_add")) == 4, "Multigolpe + Rajada extra: %s" % _player.get("multi_add"))
	stacks.erase("syn_multi")
	_player.call("rebuild_stats")
	_check(int(_player.get("multi_add")) == 3, "reconstruir não pode acumular")
	var pins: Dictionary = (_player.get("caster") as Node).call("_adjusted", (_moves["pin-missile"] as Dictionary).duplicate(true))
	_check(int(pins["hitsMin"]) == 5 and int(pins["hitsMax"]) == 8, "Míssil de Espinhos com +3: %s a %s" % [pins["hitsMin"], pins["hitsMax"]])
	# Enxame 2: grupo de 5. Elo 2: 80%.
	_clear()
	for k in 7:
		_h.append(_put(Vector2(400 + 12 * k, 0)))
	_combat.call("strike", _h[0], 100.0, "teste", _bite)
	_check(int(_infest.call("size_of", _g(_h[0]))) == 5, "Enxame 2 = grupo de 5: %s" % _infest.call("size_of", _g(_h[0])))
	_check(_lost(_h[0]) == 100.0 and _lost(_h[1]) == 80.0, "Elo no golpe: %s" % _lost(_h[1]))
	_player.set("perks", old)
	_player.call("rebuild_stats")
	# No máximo: 7 no grupo, 100%.
	_player.set("perks", _perks(10, {"infestn": 4, "infestpct": 4}))
	_player.call("rebuild_stats")
	_clear()
	for k in 9:
		_h.append(_put(Vector2(400 + 10 * k, 0)))
	_combat.call("strike", _h[0], 100.0, "teste", _bite)
	_check(int(_infest.call("size_of", _g(_h[0]))) == 7 and _lost(_h[1]) == 100.0, "no máximo: 7 e 100%%: %s, %s" % [_infest.call("size_of", _g(_h[0])), _lost(_h[1])])
	_player.set("perks", old)
	_player.call("rebuild_stats")


## O companheiro usa as melhorias da linha dele, não as do jogador.
func _companion() -> void:
	var up := root.get_node("Upgrades")
	var data: Dictionary = root.get_node("SaveGame").call("data")
	data["pupg"][str(up.call("root_of", 123))] = {"infestn": 1, "infestpct": 3, "multihit": 2}
	var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
	_ally = team.call("adopt", 123, (load("res://scripts/ivs.gd") as GDScript).call("neutral"), 0)
	(_ally.get("bag").get("moves") as Array).clear()
	_ally.set_physics_process(false)
	_check(int(_ally.get("infest_add")) == 1 and int(_ally.get("infest_link")) == 3 and int(_ally.get("multi_add")) == 2, "o companheiro não leu as melhorias")
	var pins: Dictionary = (_ally.get("caster") as Node).call("_adjusted", (_moves["pin-missile"] as Dictionary).duplicate(true))
	_check(int(pins["hitsMin"]) == 4 and int(pins["hitsMax"]) == 7, "Multigolpe do companheiro: %s a %s" % [pins["hitsMin"], pins["hitsMax"]])
	_clear()
	for k in 6:
		_h.append(_put(Vector2(400 + 12 * k, 0)))
	_combat.set("by_ally", true)
	_combat.set("ally_kit", _combat.call("kit_of", _ally))
	_combat.call("strike", _h[0], 100.0, "teste", _bite)
	_combat.set("by_ally", false)
	_check(int(_infest.call("size_of", _g(_h[0]))) == 4 and _lost(_h[1]) == 90.0, "golpe do companheiro: grupo %s, repartido %s" % [_infest.call("size_of", _g(_h[0])), _lost(_h[1])])
	# Dano sem dono usa o Elo do jogador (nenhum).
	var before := _lost(_h[1])
	_combat.call("hurt", _h[0], 100.0, "Bomba")
	_check(_lost(_h[1]) - before == 60.0, "dano sem dono usa os 60%% do jogador: %s" % (_lost(_h[1]) - before))


## Tiro do companheiro: as melhorias viajam com o projétil e valem no acerto.
func _companion_shot() -> void:
	_clear()
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	shots.set("count", 0)
	var needle: Dictionary = (_moves["pin-missile"] as Dictionary).duplicate(true)
	needle.merge({"hitsMin": 1, "hitsMax": 1, "cat": "", "pierce": 0}, true)
	for k in 6:
		_h.append(_put(Vector2(400 + 14 * k, -300)))
	_combat.set("by_ally", true)
	_combat.set("ally_kit", _combat.call("kit_of", _ally))
	shots.call("fire", needle, Vector2(340, -300), 0.0, 100.0, Color.WHITE, 0)
	_combat.set("by_ally", false)
	_combat.set("ally_kit", 0)


func _shot_landed() -> void:
	var g := _g(_h[0])
	_check(g > 0 and int(_infest.call("size_of", g)) == 4, "tiro do companheiro: grupo de 4: %s" % _infest.call("size_of", g))
	_check(_lost(_h[0]) > 0.0 and _lost(_h[1]) == float(roundi(_lost(_h[0]) * 0.9)), "tiro do companheiro reparte 90%%: %s de %s" % [_lost(_h[1]), _lost(_h[0])])


func _clear() -> void:
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_infest.call("reset")
	_h.clear()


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


func _g(h: int) -> int:
	return int(_infest.call("group_of", h))


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG
