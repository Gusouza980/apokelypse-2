extends SceneTree

## Ímã, Armadura rota e eixo lastro/marcha do Aço (plano 2026-12-07-golpes-aco, T1; web: combat-steel.js e type-status.js): todo golpe de Aço que não é
## buff soma 1 de Armadura rota (teto 6, 4 s, Aço imune), que só encolhe o escudo; ímã soma até 4 por 5 s e pode ser gasto; lastro e marcha leem o buff por id.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_aco_t1.gd

const BIG := 100000.0
const D := 100.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary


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
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	await _apply()
	await _cap_time()
	await _immune()
	await _magnet()
	await _shield()
	await _swap()
	await _nodes()
	await _axes()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ACO_T1_OK")
		quit()
	_done = true


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "aco-test-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


func _brk(h: int) -> int:
	return int((_horde.get("brk") as PackedInt32Array)[_i(h)])


func _left(h: int) -> float:
	return float((_horde.get("brk_left") as PackedFloat64Array)[_i(h)])


func _mag(h: int) -> int:
	return int((_horde.get("magnet") as PackedInt32Array)[_i(h)])


func _magleft(h: int) -> float:
	return float((_horde.get("magnet_left") as PackedFloat64Array)[_i(h)])


## Só golpe de Aço que não é buff aplica Armadura rota, 1 por acerto.
func _apply() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	var claw := _profile("metal-claw", {})
	var ember := _profile("ember", {})
	var buff := _profile("iron-defense", {})
	_combat.call("strike", h, 1.0, "teste", ember)
	_combat.call("strike", h, 1.0, "teste", buff)
	_check(_brk(h) == 0, "golpe de outro tipo e buff de Aço não aplicam (%s)" % _brk(h))
	_combat.call("strike", h, 1.0, "teste", claw)
	_check(_brk(h) == 1, "um golpe de Aço soma 1 acúmulo (%s)" % _brk(h))
	_combat.call("strike", h, 1.0, "teste", claw)
	_check(_brk(h) == 2, "o segundo soma mais 1 (%s)" % _brk(h))
	_check(absf(_left(h) - 4.0) < 0.01, "dura 4 s (%s)" % _left(h))
	await _wait(1)


## Teto 6; renova a cada acerto; some depois de 4 s.
func _cap_time() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("break_apply", h, 20)
	_check(_brk(h) == 6, "teto de 6 acúmulos (%s)" % _brk(h))
	await _wait(120)
	_check(_brk(h) == 6 and _left(h) < 2.2 and _left(h) > 1.8, "2 s depois ainda tem (%s s)" % _left(h))
	_combat.call("break_apply", h, 1)
	_check(absf(_left(h) - 4.0) < 0.01, "um acerto novo renova para 4 s (%s)" % _left(h))
	await _wait(250)
	_check(_brk(h) == 0, "depois de 4 s some (%s)" % _brk(h))


## Inimigo de Aço é imune à Armadura rota, mas pode ser imantado.
func _immune() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	var flags: PackedInt32Array = _horde.get("flags")
	flags[_i(h)] |= int(_horde.FLAG_STEEL)
	_horde.set("flags", flags)
	_combat.call("break_apply", h, 3)
	_check(_brk(h) == 0, "Aço é imune à Armadura rota (%s)" % _brk(h))
	_combat.call("magnet_apply", h, 2)
	_check(_mag(h) == 2, "Aço pode ser imantado (%s)" % _mag(h))


## Ímã: teto 4, 5 s, renova ao aplicar, gasta com n < 0 sem renovar.
func _magnet() -> void:
	_clear()
	var h := _put(Vector2(400, 0))
	_combat.call("magnet_apply", h, 9)
	_check(_mag(h) == 4, "teto de 4 (%s)" % _mag(h))
	_check(absf(_magleft(h) - 5.0) < 0.01, "dura 5 s (%s)" % _magleft(h))
	await _wait(60)
	_combat.call("magnet_apply", h, -1)
	_check(_mag(h) == 3 and _magleft(h) < 4.2, "gastar tira 1 e não renova (%s, %s s)" % [_mag(h), _magleft(h)])
	_check(int(_combat.call("magnet_stacks", h)) == 3, "magnet_stacks lê o estado")
	_combat.call("magnet_apply", h, 1)
	_check(absf(_magleft(h) - 5.0) < 0.01, "aplicar renova para 5 s (%s)" % _magleft(h))
	_combat.call("magnet_apply", h, -9)
	_check(_mag(h) == 0, "gastar demais para em 0 (%s)" % _mag(h))
	_combat.call("magnet_apply", h, 2)
	await _wait(320)
	_check(_mag(h) == 0, "depois de 5 s some (%s)" % _mag(h))


## Armadura rota só encolhe o escudo: 6 acúmulos absorvem 28% (1 − 0,12 × 6) e duram 10% (piso).
func _shield() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	for h in [a, b]:
		var sh: PackedFloat64Array = _horde.get("shield")
		var st: PackedFloat64Array = _horde.get("shield_t")
		sh[_i(h)] = 100.0
		st[_i(h)] = 8.0
		_horde.set("shield", sh)
		_horde.set("shield_t", st)
	_combat.call("break_apply", b, 6)
	_check(absf(float(_horde.call("brk_absorb", _i(b))) - 0.28) < 0.0001, "6 acúmulos: absorve 28%% (%s)" % _horde.call("brk_absorb", _i(b)))
	_check(absf(float(_horde.call("brk_dur", _i(b))) - 0.10) < 0.0001, "6 acúmulos: dura 10%% (%s)" % _horde.call("brk_dur", _i(b)))
	var hp: PackedFloat64Array = _horde.get("hp")
	var hp_a := hp[_i(a)]
	var hp_b := hp[_i(b)]
	_horde.call("hurt", _i(a), 50.0, "teste")
	_horde.call("hurt", _i(b), 50.0, "teste")
	hp = _horde.get("hp")
	_check(absf((hp_a - hp[_i(a)])) < 0.5, "sem Armadura rota o escudo absorve os 50 (%s)" % (hp_a - hp[_i(a)]))
	_check(absf((hp_b - hp[_i(b)]) - 22.0) < 1.0, "com 6 acúmulos o escudo absorve só 28 e 22 passam (%s)" % (hp_b - hp[_i(b)]))
	_horde.call("tick", 0.5)
	var st2: PackedFloat64Array = _horde.get("shield_t")
	_check(st2[_i(b)] < st2[_i(a)] - 0.05, "o escudo rompido dura menos (%s x %s)" % [st2[_i(a)], st2[_i(b)]])


## O estado acompanha o inimigo que muda de posição no swap-remove.
func _swap() -> void:
	_clear()
	var a := _put(Vector2(400, 0))
	var b := _put(Vector2(450, 0))
	_combat.call("break_apply", b, 4)
	_combat.call("magnet_apply", b, 3)
	_horde.call("hurt", _i(a), 1.0e12, "teste")
	_horde.call("tick", 0.0)
	_check(_i(b) >= 0 and _brk(b) == 4 and _mag(b) == 3 and _left(b) > 3.0, "depois do swap-remove o estado fica com quem o tem (%s, %s)" % [_brk(b), _mag(b)])
	var c := _put(Vector2(500, 0))
	_check(_brk(c) == 0 and _mag(c) == 0, "um inimigo novo nasce limpo")
	await _wait(1)


## Nós (selvagens, chefes).
func _nodes() -> void:
	_clear()
	var boss := Node2D.new()
	boss.set_script(load("res://scripts/wild_enemy.gd"))
	_scene.add_child(boss)
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info := {}
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	boss.call("setup", info)
	boss.global_position = Vector2(400, 300)
	boss.set_process(false)
	boss.set_physics_process(false)
	var ref := int(_combat.call("ref_of", boss))
	_combat.call("magnet_apply", ref, 9)
	_check(int(_combat.call("magnet_stacks", ref)) == 4, "nó: ímã com teto 4")
	_combat.call("magnet_apply", ref, -1)
	_check(int(_combat.call("magnet_stacks", ref)) == 3, "nó: gastar 1")
	_combat.call("break_apply", ref, 10)
	_check(int(boss.get("brk")) == 6, "nó: Armadura rota com teto 6")
	boss.free()
	_clear()
	await _wait(1)


## Lastro e marcha leem o buff por id; Rizo Defensa (defense-curl) não conta. Fórmulas do web.
func _axes() -> void:
	var buffs: Object = _player.get("buffs")
	_check(int(_combat.call("steel_lastro")) == 0 and int(_combat.call("steel_marcha")) == 0, "sem buffs: lastro 0 e marcha 0")
	_check(absf(float(_combat.call("steel_giro_mul")) - 1.0) < 0.0001, "sem buffs: giro ×1")
	for k in 5:
		buffs.call("cast", _moves["iron-defense"])
	_check(int(_combat.call("steel_lastro")) == 5, "5 casts da Defesa de Ferro: lastro 5 (%s)" % _combat.call("steel_lastro"))
	_check(absf(float(_combat.call("steel_giro_mul")) - 1.5) < 0.0001, "lastro 5: giro ×1,50 (%s)" % _combat.call("steel_giro_mul"))
	_check(absf(float(_combat.call("steel_head_mul", 0.08, 0.05)) - 0.75) < 0.0001, "lastro 5: cabeçada ×0,75 (%s)" % _combat.call("steel_head_mul", 0.08, 0.05))
	_check(absf(float(_combat.call("steel_spike_mul", 0.06)) - 1.3) < 0.0001, "lastro 5: espinhos ×1,30")
	buffs.call("cast", _moves["defense-curl"])
	_check(int(_combat.call("steel_lastro")) == 5, "Rizo Defensa não conta como lastro (%s)" % _combat.call("steel_lastro"))
	for k in 5:
		buffs.call("cast", _moves["shift-gear"])
	_check(int(_combat.call("steel_marcha")) == 5, "5 casts da Troca de Marcha: marcha 5")
	_check(absf(float(_combat.call("steel_giro_mul")) - 0.9) < 0.0001, "os dois em 5: giro ×0,90 (%s)" % _combat.call("steel_giro_mul"))
	_check(absf(float(_combat.call("steel_head_mul", 0.08, 0.05)) - 1.05) < 0.0001, "os dois em 5: cabeçada ×1,05 (%s)" % _combat.call("steel_head_mul", 0.08, 0.05))
	buffs.call("clear")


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


func _put(at: Vector2, still := true, dex := 19) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", dex)), at))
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
