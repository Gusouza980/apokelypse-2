extends SceneTree

## Os 2 golpes novos de Fada (plano 2026-12-07-golpes-fada, T4): Encanto e Névoa Encantada.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_fada_t4.gd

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
	await _charm()
	await _charm_evo()
	await _mist()
	await _mist_evo()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("FADA_T4_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("hp", float(_player.get("max_hp")))
	(_player.get("buffs") as RefCounted).call("clear")


func _unit(id: String, extra := {}) -> Dictionary:
	return _move(id, false, extra)


## Encanto: o coração procura o inimigo de MAIOR vida, e ele fica com a Fraqueza no máximo e preso.
func _charm() -> void:
	_reset()
	var weak := _put(Vector2(120, 80))
	var strong := _put(Vector2(120, -80))
	_set_hp(weak, 0.5)
	_shots.call("fire", _move("charm", false), Vector2.ZERO, 0.0, D, Color.WHITE)
	var tgt := int((_shots.get("target") as PackedInt32Array)[0])
	_check(tgt == strong, "o coração vai no mais forte (%d, esperado %d)" % [tgt, strong])
	await _wait(150)
	_check(int(_combat.call("weak_stacks", strong)) >= 6, "Fraqueza no teto (%d)" % _combat.call("weak_stacks", strong))
	_check(_lost(strong) > 0.0, "o coração fere")
	_check(int(_combat.call("weak_stacks", weak)) == 0, "o mais fraco não é tocado")
	_check(float((_horde.get("stun") as PackedFloat64Array)[_i(strong)]) > 0.0, "e fica preso")


## Encanto Duplo: +1 coração em outro forte; se o alvo já estava no máximo, rebate nos vizinhos.
func _charm_evo() -> void:
	_reset()
	var a := _put(Vector2(120, 0))
	var b := _put(Vector2(120, 30))
	var c := _put(Vector2(150, 0))
	_set_hp(c, 0.9)
	_combat.call("weak_apply", a, 6)
	_shots.call("fire", _move("charm", true), Vector2.ZERO, 0.0, D, Color.WHITE)
	_check(int(_shots.get("count")) == 2, "dois corações (%s)" % _shots.get("count"))
	await _wait(150)
	_check(int(_combat.call("weak_stacks", c)) >= 6, "o vizinho foi tocado pelo rebote (%d)" % _combat.call("weak_stacks", c))
	_check(_lost(b) > 0.0, "o segundo coração acertou outro forte")


## Névoa: a cada 0,5 s fere e soma +1 de Fraqueza; segue o jogador.
func _mist() -> void:
	_reset()
	var h := _put(Vector2(100, 0))
	_cast(_move("misty-terrain", false))
	await _wait(75)
	var st := int(_combat.call("weak_stacks", h))
	_check(st >= 4, "Fraqueza soma 2 por tique (o acerto e a névoa): %d" % st)
	_check(_lost(h) > 0.0, "a névoa fere")
	var at: PackedVector2Array = _area.get("at")
	var far := _put(Vector2(2000, 0))
	_check(int(_area.get("count")) == 1, "uma névoa (%s)" % _area.get("count"))
	_check(at[0].length() < 250.0, "a névoa está perto do jogador (%s)" % at[0])
	await _wait(300)
	_check(int(_area.get("count")) == 0, "a névoa some em 5 s (%s)" % _area.get("count"))
	_check(int(_combat.call("weak_stacks", far)) == 0, "quem está longe não é tocado")


## Névoa Densa: estoura ao se dissipar.
func _mist_evo() -> void:
	_reset()
	var h := _put(Vector2(60, 0))
	_cast(_move("misty-terrain", true))
	await _wait(290)
	var before := _lost(h)
	await _wait(25)
	var jump := _lost(h) - before
	_check(jump > 0.0, "o estouro final fere (%s)" % jump)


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
func _set_hp(h: int, frac: float) -> void:
	var hps: PackedFloat64Array = _horde.get("hp")
	hps[_i(h)] = BIG * frac
	_horde.set("hp", hps)


func _hp(h: int) -> float:
	var i := _i(h)
	return float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else 0.0


func _pos(h: int) -> Vector2:
	var i := _i(h)
	return (_horde.get("pos") as PackedVector2Array)[i] if i >= 0 else Vector2.ZERO


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)
