extends SceneTree

## Os pares do Fantasma (plano 2026-12-07-golpes-fantasma, T5): cada par muda o resultado só com o outro golpe/buff presente.
## P1 Laço + Feitiço, P2 Rancor + Feitiço, P3 Vento + Bola, P4 Últimas Honras + Maldição, P5 Ladrão + Passo Fantasma, P6 Osso + Rancor, P7 Lambida + Laço.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ghost_t5.gd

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
	await _p1()
	await _p2()
	await _p3()
	await _p4()
	await _p5()
	await _p6()
	await _p7()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("GHOST_T5_OK")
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


func _hxc(h: int) -> int:
	return int(_combat.call("hexc_stacks", h))


func _evo(id: String, extra := {}) -> Dictionary:
	return _move(id, true, extra)


func _equip(ids: Array) -> void:
	var bag := _player.get_node("MoveBag")
	(bag.get("moves") as Array).clear()
	(bag.get("buffs") as Array).clear()
	for id in ids:
		var m := _move(id, false)
		m["cd"] = 1.0e9 # equipado só para o par: não lança sozinho no teste
		if str(m.get("kind", "")) == "buff":
			(bag.get("buffs") as Array).append(m)
		else:
			(bag.get("moves") as Array).append(m)


func _strike(h: int, id: String) -> float:
	var prof := int(_combat.call("profile", _unit(id)))
	var before := _lost(h)
	_combat.call("strike", h, 100.0, "teste", prof)
	return _lost(h) - before


func _buff(id: String, n: int) -> void:
	for k in n:
		(_player.get("buffs") as RefCounted).call("cast", _moves[id])


## P1 Laço Espiritual + Feitiço: com os dois equipados quem está preso conta como "com dano contínuo" (×1,22) para todo golpe de Fantasma.
func _p1() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["spirit-shackle", "hex"] if with else [])
		var h := _put(Vector2(400, 0))
		_combat.call("slow", h, 0.6, 3.0)
		out.append(_strike(h, "shadow-ball"))
	_check(absf(float(out[1]) / float(out[0]) - 1.22) < 0.03, "P1: ×1,22 em quem está preso com os dois equipados (%s)" % (float(out[1]) / float(out[0])))


## P2 Rancor + Feitiço: com o Rancor equipado o Feitiço (sem evolução) deixa Maldição.
func _p2() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["grudge"] if with else [])
		var h := _put(Vector2(400, 0))
		_strike(h, "hex")
		out.append(_hxc(h))
	_check(out[0] == 0 and out[1] == 1, "P2: o Feitiço deixa Maldição só com o Rancor (sem %s, com %s)" % [out[0], out[1]])


## P3 Vento Sinistro + Bola Sombria: a Bola bate ×1,5 em quem está no redemoinho, só com o Vento equipado.
func _p3() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["ominous-wind"] if with else [])
		var h := _put(Vector2(30, 0))
		_cast(_unit("ominous-wind"))
		await _wait(3)
		out.append(_strike(h, "shadow-ball"))
	_check(absf(float(out[1]) / float(out[0]) - 1.5) < 0.05, "P3: ×1,5 no redemoinho com o Vento equipado (%s)" % (float(out[1]) / float(out[0])))


## P4 Últimas Honras + Maldição (buff): cada acúmulo soma 10% ao dano dos fantasmas.
func _p4() -> void:
	var out := []
	for stacks in [0, 5]:
		_reset()
		(_player.get("buffs") as RefCounted).call("clear")
		_buff("curse", stacks)
		_cast(_unit("last-respects"))
		await _wait(2)
		out.append(float((_area.get("power") as PackedFloat32Array)[0]))
	_check(absf(out[1] / out[0] - 1.5) < 0.02, "P4: 5 acúmulos de Maldição dão ×1,50 aos fantasmas (%s)" % (out[1] / out[0]))


## P5 Ladrão Espectral + Passo Fantasma: cada acúmulo soma 1 ao empilhamento de partida (até +3).
func _p5() -> void:
	var out := []
	for stacks in [0, 5]:
		_reset()
		_area.set("_thief_stk", 0)
		_area.set("_thief_t", 0.0)
		(_player.get("buffs") as RefCounted).call("clear")
		_buff("phantom-force", stacks)
		var h := _put(Vector2(120, 0))
		_cast(_unit("spectral-thief"))
		await _wait(4)
		out.append(_lost(h))
	_check(absf(float(out[1]) / float(out[0]) - 1.45) < 0.05, "P5: o 1º uso já vale +45%% com 5 acúmulos de Passo Fantasma (%s)" % (float(out[1]) / float(out[0])))


## P6 Osso Sombrio + Rancor: com o Rancor equipado os estilhaços do osso evoluído deixam Maldição.
func _p6() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["grudge"] if with else [])
		var front := _put(Vector2(100, 0))
		var behind := _put(Vector2(180, 20))
		_shots.call("fire", _evo("shadow-bone", {"count": 1}), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(40)
		out.append(_hxc(behind))
	_check(out[0] == 0 and out[1] >= 1, "P6: estilhaço deixa Maldição só com o Rancor (sem %s, com %s)" % [out[0], out[1]])


## P7 Lambida + Laço Espiritual: com o Laço equipado e alguém preso ao alcance, a lambida (sem evolução) dá 3 chicotadas.
func _p7() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["spirit-shackle"] if with else [])
		var h := _put(Vector2(40, 0))
		_combat.call("slow", h, 0.6, 3.0)
		_cast(_unit("lick"))
		await _wait(30)
		out.append(_lost(h))
	_check(absf(float(out[1]) / float(out[0]) - 3.0) < 0.25, "P7: 3 chicotadas com o Laço equipado (%s)" % (float(out[1]) / float(out[0])))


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
