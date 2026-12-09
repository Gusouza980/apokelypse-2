extends SceneTree

## Mecânica base dos 5 golpes de Gelo (plano 2026-12-08-golpes-gelo, T2): cada acerto real de Raio, Neve em Pó, Granizo, Estilhaço e Liofilização soma Frio,
## a lentidão do golpe continua valendo, e o Estilhaço (físico) bate ×1,25 num alvo quebradiço; Raio e Neve não gastam o quebradiço.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ice_t2.gd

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
	await _beam()
	await _aura()
	await _hail()
	await _shard()
	await _freeze_dry()
	await _brittle_shard()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ICE_T2_OK")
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


func _cold(h: int) -> int:
	return int(_combat.call("cold_stacks", h))


## Quantos de um grupo ficaram com Frio.
func _frosty(hs: Array) -> int:
	var n := 0
	for h: int in hs:
		if _cold(h) > 0:
			n += 1
	return n


## Raio de Gelo: quem o raio atravessa fica com Frio e lento; quem está fora não.
func _beam() -> void:
	_reset()
	var inn := _put(Vector2(120, 0))
	var out := _put(Vector2(120, 200))
	_cast(_unit("ice-beam"))
	await _wait(30)
	_check(_cold(inn) >= 1, "Raio: quem está na linha fica com Frio (%s)" % _cold(inn))
	_check(_cold(out) == 0, "Raio: quem está fora não (%s)" % _cold(out))
	_check(bool(_combat.call("is_slowed", inn)), "Raio: e continua lento (campo `slow`)")


## Neve em Pó: cada pulso da aura soma Frio a quem está dentro.
func _aura() -> void:
	_reset()
	var inn := _put(Vector2(40, 0))
	var out := _put(Vector2(300, 0))
	_cast(_unit("powder-snow"))
	await _wait(40)
	_check(_cold(inn) >= 1, "Neve: quem está dentro fica com Frio (%s)" % _cold(inn))
	_check(_cold(out) == 0, "Neve: quem está fora não (%s)" % _cold(out))


## Granizo: as bolas que caem põem Frio nos atingidos.
func _hail() -> void:
	_reset()
	var hs := []
	for k in 6:
		hs.append(_put(Vector2(60 + 20 * k, -30 + 12 * k)))
	_cast(_unit("hail"))
	await _wait(120)
	_check(_frosty(hs) >= 1, "Granizo: ao menos um atingido fica com Frio (%s de 6)" % _frosty(hs))


## Estilhaço de Gelo: o projétil que acerta soma Frio.
func _shard() -> void:
	_reset()
	var h := _put(Vector2(120, 0))
	_shots.call("fire", _unit("ice-shard"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(40)
	_check(_cold(h) >= 1, "Estilhaço: quem leva o tiro fica com Frio (%s)" % _cold(h))


## Liofilização: a área soma Frio a quem está dentro.
func _freeze_dry() -> void:
	_reset()
	var hs := []
	for k in 4:
		hs.append(_put(Vector2(70 + 15 * k, 10 * k)))
	_cast(_unit("freeze-dry"))
	await _wait(90)
	_check(_frosty(hs) >= 1, "Liofilização: ao menos um atingido fica com Frio (%s de 4)" % _frosty(hs))


## O Estilhaço é físico: contra quebradiço bate ×1,25 e gasta o estado; o Raio (especial) não gasta.
func _brittle_shard() -> void:
	_reset()
	var plain := _put(Vector2(400, 0))
	var brit := _put(Vector2(450, 0))
	var special := _put(Vector2(500, 0))
	for h in [brit, special]:
		_combat.call("cold", h, 8)
	var shard := _profile_of("ice-shard")
	var beam := _profile_of("ice-beam")
	var before := _lost(plain)
	_combat.call("strike", plain, 1000.0, "teste", shard)
	var a := _lost(plain) - before
	before = _lost(brit)
	_combat.call("strike", brit, 1000.0, "teste", shard)
	var b := _lost(brit) - before
	_check(absf(b / a - 1.25) < 0.05, "Estilhaço ×1,25 em quebradiço (%s)" % (b / a))
	before = _lost(special)
	_combat.call("strike", special, 1000.0, "teste", beam)
	_check(int(_horde.get("brittle")[_i(special)]) == 1, "o Raio (especial) não gasta o quebradiço")
	await _wait(1)


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _profile_of(id: String) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "ice-t2-" + id}, true)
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
