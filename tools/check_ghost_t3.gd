extends SceneTree

## Evoluções dos golpes de Fantasma (plano 2026-12-07-golpes-fantasma, T3): explosões da Bola no fim do alcance, Maldição do Feitiço, chama da Sombra Furtiva,
## estouro final do Vento, estilhaços em cone do Osso e cópia sombria do Ladrão.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ghost_t3.gd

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
	await _edge()
	await _curse()
	await _flame()
	await _end()
	await _cone()
	await _twin()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("GHOST_T3_OK")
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


func _evo(id: String, extra := {}) -> Dictionary:
	return _move(id, true, extra)


func _hxc(h: int) -> int:
	return int(_combat.call("hexc_stacks", h))


## Bola Sombria evoluída: no fim do alcance estoura em 3 explosões pequenas que ferem quem o tiro não tocou.
func _edge() -> void:
	for evo in [true, false]:
		_reset()
		var h := _put(Vector2(25, 30))
		var m := _evo("shadow-ball", {"life": 0.2, "speed": 100.0})
		if not evo:
			m.erase("edgeBlast")
		_shots.call("fire", m, Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(40)
		_check((_lost(h) > 0.0) == evo, "fim de alcance %s (%s)" % ["estoura" if evo else "sem evolução não estoura", _lost(h)])


## Feitiço evoluído: o acerto deixa 1 Maldição que arde no dano base (não nos multiplicadores) a cada segundo.
func _curse() -> void:
	_reset()
	var h := _put(Vector2(400, 0))
	var m := _evo("hex")
	m["id"] = "hex-evo-curse"
	var prof := int(_combat.call("profile", m))
	_combat.call("strike", h, 100.0, "teste", prof)
	_check(_hxc(h) == 1, "o Feitiço evoluído deixa 1 Maldição (%s)" % _hxc(h))
	var first := _lost(h)
	await _wait(75)
	_check(absf((_lost(h) - first) - 100.0) < 8.0, "e ela arde 1 vez com o dano base (%s)" % (_lost(h) - first))


## Sombra Furtiva evoluída: a chama bate de novo (60%) em quem ela acerta.
func _flame() -> void:
	var out := []
	for flame in [0, 1]:
		_reset()
		var h := _put(Vector2(60, 0))
		_shots.call("fire", _evo("shadow-sneak", {"flame": flame, "bounce": 0, "count": 1}), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(30)
		out.append(_lost(h))
	_check(out[0] > 0.0 and absf(out[1] / out[0] - 1.6) < 0.1, "a chama soma 60%% (%s)" % (out[1] / out[0]))


## Vento Sinistro evoluído: ao acabar, estoura com ×(2,2 + 0,28 por preso) do dano.
func _end() -> void:
	var out := []
	for blast in [0, 1]:
		_reset()
		var hs := [_put(Vector2(40, 0)), _put(Vector2(-40, 0)), _put(Vector2(0, 40))]
		_cast(_evo("ominous-wind", {"endBlast": blast, "dmg": 1.0}))
		await _wait(190)
		var sum := 0.0
		for h in hs:
			sum += _lost(h)
		out.append(sum)
	_check(absf((out[1] - out[0]) - 3.0 * 100.0 * (2.2 + 0.28 * 3.0)) < 40.0, "o estouro final soma 3 × ×(2,2 + 0,28 × 3) do dano (sem %s, com %s)" % [out[0], out[1]])


## Osso Sombrio evoluído: quem está atrás do alvo, no cone, leva 60%; quem está fora do cone não.
func _cone() -> void:
	_reset()
	var front := _put(Vector2(100, 0))
	var behind := _put(Vector2(180, 20))
	var aside := _put(Vector2(100, 150))
	_shots.call("fire", _evo("shadow-bone", {"count": 1}), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(40)
	_check(_lost(front) > 0.0, "o osso acerta o primeiro")
	_check(_lost(behind) > 0.0 and _lost(behind) < _lost(front), "os estilhaços ferem quem está atrás (%s, osso %s)" % [_lost(behind), _lost(front)])
	_check(_lost(aside) == 0.0, "e não quem está fora do cone (%s)" % _lost(aside))


## Ladrão evoluído: uma cópia sombria repete o golpe 0,16 s depois (o dobro do dano em quem está embaixo).
func _twin() -> void:
	var out := []
	for twin in [0, 1]:
		_reset()
		_area.set("_thief_stk", 0)
		var h := _put(Vector2(120, 0))
		_cast(_evo("spectral-thief", {"twin": twin, "dmg": 1.0}))
		await _wait(20)
		out.append(_lost(h))
	_check(out[0] > 0.0 and absf(out[1] / out[0] - 2.0) < 0.1, "a cópia repete o golpe (%s)" % (out[1] / out[0]))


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
