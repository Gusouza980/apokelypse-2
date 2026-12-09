extends SceneTree

## Os pares do Sombrio (plano 2026-12-07-golpes-sombrio, T5): cada par muda o resultado só com o outro golpe/buff presente.
## P1 Soco + Pulso, P2 Mordida + Rosnado, P3 Perseguição + Pulso, P4 Derrubar + Sombra, P5 Retaliação + Afiar Garras, P6 Talho + Trama, P7 Ladrão + Sombra.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dark_t5.gd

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
		print("DARK_T5_OK")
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


func _strike(h: int, id: String, extra := {}) -> float:
	var m := _unit(id, extra)
	var prof := int(_combat.call("profile", m))
	var before := _lost(h)
	_combat.call("strike", h, 100.0, "teste", prof)
	return _lost(h) - before


## P1 Soco Enganador + Pulso Sombrio: com o Pulso equipado o Soco bate ×1,5 em quem foge (sem o Pulso, só ×1).
func _p1() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["dark-pulse"] if with else [])
		var h := _put(Vector2(400, 0))
		_combat.call("fear_apply", h, 5.0)
		out.append(_strike(h, "sucker-punch"))
	_check(absf(float(out[1]) / float(out[0]) - 1.5) < 0.05, "P1: ×1,5 em quem foge com o Pulso (%s)" % (float(out[1]) / float(out[0])))


## P2 Mordida + Rosnado: com o Rosnado equipado a Mordida em quem foge vale ×2,0 (sem ele, ×1,5).
func _p2() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["snarl"] if with else [])
		var h := _put(Vector2(400, 0))
		_combat.call("fear_apply", h, 5.0)
		out.append(_strike(h, "bite"))
	_check(absf(float(out[1]) / float(out[0]) - 2.0 / 1.5) < 0.05, "P2: ×2,0 em quem foge com o Rosnado (%s)" % (float(out[1]) / float(out[0])))


## P3 Perseguição + Pulso: com o Pulso equipado a corrida alcança 40% mais longe.
func _p3() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["dark-pulse"] if with else [])
		var scared := _put(Vector2(-200, 0))
		_combat.call("fear_apply", scared, 5.0)
		_cast(_unit("pursuit"))
		await _wait(8)
		out.append(_lost(scared))
	_check(float(out[0]) == 0.0 and float(out[1]) > 0.0, "P3: com o Pulso a corrida alcança quem está a 200 px (sem %s, com %s)" % [out[0], out[1]])


## P4 Derrubar + Sombra Noturna: quem perde o escudo com a Sombra equipada ganha 3 de Anticura de uma vez (sem ela, só 1 do acerto).
func _p4() -> void:
	var out := []
	for with in [false, true]:
		_reset()
		_equip(["night-shade"] if with else [])
		var h := _put(Vector2(400, 0))
		var sh: PackedFloat64Array = _horde.get("shield")
		sh[_i(h)] = 1000.0
		_horde.set("shield", sh)
		_strike(h, "knock-off")
		out.append(_cur(h))
	_check(out[0] == 1 and out[1] == 4, "P4: com a Sombra o escudo arrancado soma 3 (sem %s, com %s)" % [out[0], out[1]])


## P5 Retaliação + Afiar Garras: cada acúmulo soma 10% ao dano devolvido.
func _p5() -> void:
	var out := []
	for stacks in [0, 5]:
		_reset()
		_equip(["hone-claws"] if stacks > 0 else [])
		(_player.get("buffs") as RefCounted).call("clear")
		for k in stacks:
			(_player.get("buffs") as RefCounted).call("cast", _moves["hone-claws"])
		await _wait(260) # esvazia a janela de 4 s
		var h := _put(Vector2(40, 0))
		_combat.call("note_hurt", 400.0)
		_cast(_unit("payback"))
		await _wait(5)
		out.append(_lost(h))
	_check(absf(float(out[1]) / float(out[0]) - 1.5) < 0.05, "P5: 5 acúmulos de Garras devolvem ×1,50 (%s)" % (float(out[1]) / float(out[0])))


## P6 Talho Noturno + Trama Maldosa: cada volta soma Anticura extra (até 3).
func _p6() -> void:
	var out := []
	for stacks in [0, 3]:
		_reset()
		(_player.get("buffs") as RefCounted).call("clear")
		for k in stacks:
			(_player.get("buffs") as RefCounted).call("cast", _moves["nasty-plot"])
		var h := _put(Vector2(30, 0))
		_cast(_unit("night-slash", {"count": 1}))
		await _wait(8)
		out.append(_cur(h))
	_check(out[0] == 1 and out[1] == 4, "P6: Trama 3 soma até +3 de Anticura por volta (sem %s, com %s)" % [out[0], out[1]])


## P7 Ladrão + Sombra Noturna: com a Sombra equipada a chance de roubar sobe 10 pontos.
func _p7() -> void:
	var gems := []
	for with in [false, true]:
		_reset()
		_equip(["night-shade"] if with else [])
		var h := _put(Vector2(400, 0))
		var m := _unit("thief", {"thief": 0.0001})
		# 0% de base: só o par pode soltar gema; 400 acertos dão ~40 gemas com a Sombra e nenhuma sem.
		var prof := int(_combat.call("profile", m))
		var world := get_first_node_in_group("world")
		var before := world.get_child_count()
		for k in 400:
			_combat.call("strike", h, 1.0, "teste", prof)
		gems.append(world.get_child_count() - before)
	_check(int(gems[0]) == 0 and int(gems[1]) > 15, "P7: só com a Sombra o Ladrão rouba (sem %s, com %s)" % [gems[0], gems[1]])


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
