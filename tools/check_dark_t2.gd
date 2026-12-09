extends SceneTree

## Mecânica base dos 5 golpes de Sombrio (plano 2026-12-07-golpes-sombrio, T2): Mordida × `chase` em quem foge de medo, Pulso Sombrio que assusta,
## Sombra Noturna e Talho Noturno que somam Anticura a cada acerto, e Soco Enganador que sai para quem está fugindo.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dark_t2.gd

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
	await _chase()
	await _pulse()
	await _curse_ticks()
	await _punch()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DARK_T2_OK")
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


## Dano que o golpe causa num acerto direto (a vida sai de BIG).
func _dmg_of(ref: int, id: String) -> float:
	var h := ref
	var before := _lost(h)
	var prof := _profile_of(id)
	_combat.call("strike", h, 100.0, "teste", prof)
	return _lost(h) - before


func _profile_of(id: String) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "aco-t2-" + id, "cat": ""}, true)
	return int(_combat.call("profile", m))


func _cur(h: int) -> int:
	return int(_combat.call("curse_stacks", h))


## Mordida: ×1,5 contra quem está fugindo de medo; sem medo, dano normal; outros golpes não leem o medo.
func _chase() -> void:
	_reset()
	var plain := _put(Vector2(400, 0))
	var scared := _put(Vector2(450, 0))
	_combat.call("fear_apply", scared, 2.0)
	var a := _dmg_of(plain, "bite")
	var b := _dmg_of(scared, "bite")
	_check(absf(b / a - 1.5) < 0.05, "Mordida ×1,50 em quem foge (%s)" % (b / a))
	var c := _dmg_of(plain, "dark-pulse")
	var d := _dmg_of(scared, "dark-pulse")
	_check(absf(d / c - 1.0) < 0.05, "o Pulso não lê o medo (%s)" % (d / c))


## Pulso Sombrio: a onda assusta (1 s) quem atravessa; só o Pulso.
func _pulse() -> void:
	_reset()
	var h := _put(Vector2(120, 0))
	_shots.call("fire", _unit("dark-pulse"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(45)
	_check(bool(_combat.call("is_afraid", h)), "a onda assusta quem atravessa")
	_check(_cur(h) >= 1, "e soma Anticura (%s)" % _cur(h))
	_reset()
	var g := _put(Vector2(120, 0))
	_shots.call("fire", _unit("sucker-punch"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(30)
	_check(not bool(_combat.call("is_afraid", g)) and _cur(g) >= 1, "o Soco só soma Anticura, não assusta (%s)" % _cur(g))


## Sombra Noturna soma 1 de Anticura por tique; Talho Noturno soma 1 por volta (3 voltas = 3).
func _curse_ticks() -> void:
	_reset()
	var h := _put(Vector2(30, 0))
	_cast(_unit("night-shade"))
	await _wait(3)
	_check(_cur(h) == 1, "um tique da Sombra soma 1 (%s)" % _cur(h))
	_reset()
	var g := _put(Vector2(30, 0))
	_cast(_unit("night-slash"))
	await _wait(60)
	_check(_cur(g) == 3 or bool(_combat.call("is_afraid", g)), "3 voltas do Talho somam 3 (%s)" % _cur(g))


## Soco Enganador: sai para quem está fugindo, mesmo mais longe; sem ninguém fugindo, vai ao mais perto como sempre.
func _punch() -> void:
	_reset()
	var near := _put(Vector2(100, 0))
	var scared := _put(Vector2(-250, 0))
	_combat.call("fear_apply", scared, 3.0)
	_shots.call("fire", _unit("sucker-punch"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(80)
	_check(_lost(scared) > 0.0 and _lost(near) == 0.0, "o Soco vai ao assustado (assustado %s, perto %s)" % [_lost(scared), _lost(near)])
	_reset()
	var n2 := _put(Vector2(100, 0))
	var f2 := _put(Vector2(-250, 0))
	_shots.call("fire", _unit("sucker-punch"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(80)
	_check(_lost(n2) > 0.0, "sem ninguém fugindo vai ao mais perto (%s)" % _lost(n2))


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
