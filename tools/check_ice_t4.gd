extends SceneTree

## Os 5 ataques novos de Gelo (plano 2026-12-08-golpes-gelo, T4): Nevasca (nova com 2 de Frio), Sopro Gélido (crítico garantido em quem tem Frio),
## Lança de Gelo (3 lanças que furam), Avalanche (×2 em congelado) e Raio Aurora (Frio e Fraqueza). Escada de 4 melhorias e evolução em todos.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ice_t4.gd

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
	_player.set("crit_chance", 0.0)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	(_player.get_node("MoveBag").get("buffs") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	_data()
	await _blizzard()
	await _breath()
	await _spear()
	await _avalanche()
	await _aurora()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ICE_T4_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("hp", float(_player.get("max_hp")))
	(_player.get("buffs") as RefCounted).call("clear")


func _unit(id: String, evo := false, extra := {}) -> Dictionary:
	return _move(id, evo, extra)


func _cold(h: int) -> int:
	return int(_combat.call("cold_stacks", h))


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _kind_count(k: int) -> int:
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for i in int(_area.get("count")):
		if kinds[i] == k:
			n += 1
	return n


func _data() -> void:
	var bag := load("res://scripts/move_bag.gd") as GDScript
	for id in ["blizzard", "frost-breath", "icicle-spear", "avalanche", "aurora-beam"]:
		var m: Dictionary = _moves[id]
		_check(str(m["type"]) == "ice" and (m["ups"] as Array).size() == 4 and m.has("evo_mods") and int(m["max_lvl"]) == 5, "%s: tipo Gelo, 4 melhorias e evolução" % id)
		var item: Dictionary = m.duplicate(true)
		item["lvl"] = 1
		for l in 4:
			item = bag.call("leveled", item)
			_check(not item.is_empty(), "%s: sobe até o nível 5" % id)
			if item.is_empty():
				break


## Nevasca: a onda soma 2 de Frio por acerto (3 na evolução) em quem atravessa.
func _blizzard() -> void:
	for evo in [false, true]:
		_reset()
		var h := _put(Vector2(120, 0))
		var far := _put(Vector2(600, 0))
		_shots.call("fire", _unit("blizzard", evo), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(60)
		_check(_cold(h) >= (3 if evo else 2), "Nevasca: o acerto deixa %s de Frio (%s)" % [3 if evo else 2, _cold(h)])
		_check(_cold(far) == 0, "e a onda não chega longe (%s)" % _cold(far))


## Sopro Gélido: quem já tem Frio leva crítico garantido (×1,5); sem Frio, dano normal.
func _breath() -> void:
	_reset()
	var plain := _put(Vector2(400, 0))
	var chilled := _put(Vector2(450, 0))
	_combat.call("cold", chilled, 1)
	var prof := _profile_of("frost-breath")
	var a := _lost(plain)
	_combat.call("strike", plain, 1000.0, "teste", prof)
	a = _lost(plain) - a
	var b := _lost(chilled)
	_combat.call("strike", chilled, 1000.0, "teste", prof)
	b = _lost(chilled) - b
	_check(absf(b / a - 1.5) < 0.05, "Sopro: crítico garantido em quem tem Frio (×%s)" % (b / a))
	_reset()
	var h := _put(Vector2(90, 0))
	_shots.call("fire", _unit("frost-breath"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(30)
	_check(_lost(h) > 0.0 and _cold(h) >= 1, "o cone fere e deixa Frio (%s, %s)" % [_lost(h), _cold(h)])


## Lança de Gelo: 3 lanças em linha; furam 2 e deixam Frio nos dois da fila.
func _spear() -> void:
	_reset()
	var first := _put(Vector2(150, 0))
	var second := _put(Vector2(230, 0))
	var third := _put(Vector2(310, 0))
	_shots.call("fire", _unit("icicle-spear"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(60)
	_check(_cold(first) >= 1 and _cold(second) >= 1, "Lança: acerta os dois primeiros da fila (%s, %s)" % [_cold(first), _cold(second)])
	_check(_lost(first) > 0.0, "e fere (%s)" % _lost(first))
	_check(_cold(third) == 0, "e não fura o terceiro com pierce 2 (%s)" % _cold(third))


## Avalanche: ×2 em quem está congelado (Frio no teto), fora o quebradiço (físico, ×1,25); não lê com 7.
func _avalanche() -> void:
	_reset()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	var c := _put(Vector2(500, 0))
	_combat.call("cold", a, 7)
	_combat.call("cold", b, 8)
	var prof := _profile_of("avalanche")
	var la := _lost(a)
	_combat.call("strike", a, 1000.0, "teste", prof)
	la = _lost(a) - la
	var lb := _lost(b)
	_combat.call("strike", b, 1000.0, "teste", prof)
	lb = _lost(b) - lb
	var lc := _lost(c)
	_combat.call("strike", c, 1000.0, "teste", prof)
	lc = _lost(c) - lc
	_check(absf(lb / lc - 2.5) < 0.1, "Avalanche ×2 em congelado e ×1,25 do quebradiço (×%s)" % (lb / lc))
	_check(absf(la / lc - 1.0) < 0.05, "com 7 de Frio não lê o congelado (×%s)" % (la / lc))
	_reset()
	var h := _put(Vector2(40, 0))
	_cast(_unit("avalanche"))
	await _wait(5)
	_check(_lost(h) > 0.0, "o empurrão fere quem está perto (%s)" % _lost(h))


## Raio Aurora: o feixe deixa 2 de Frio e 2 de Fraqueza em quem está na linha.
func _aurora() -> void:
	_reset()
	var inn := _put(Vector2(100, 0))
	var out := _put(Vector2(100, 150))
	_cast(_unit("aurora-beam"))
	await _wait(10)
	_check(_cold(inn) >= 2, "Aurora: 2 de Frio (%s)" % _cold(inn))
	_check(int(_combat.call("weak_stacks", inn)) >= 2, "e 2 de Fraqueza (%s)" % _combat.call("weak_stacks", inn))
	_check(_cold(out) == 0 and int(_combat.call("weak_stacks", out)) == 0, "fora da linha, nada")


func _profile_of(id: String) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "ice-t4-" + id}, true)
	return int(_combat.call("profile", m))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _wait(ticks: int) -> void:
	for k in ticks:
		await physics_frame
		if _player:
			_player.global_position = Vector2.ZERO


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


func _put(at: Vector2, still := true) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	if still:
		_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


## Fração da vida cheia (BIG) que sobra.
