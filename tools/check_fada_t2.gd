extends SceneTree

## Mecânica base dos 8 golpes de Fada (plano 2026-12-07-golpes-fada, T2): pétalas que curvam, clarão a cada 4 pulsos, beijo que volta e
## cura, briga em 3 golpes, voz em ecos, lua no mais perto com Fraqueza, fechadura que prende e investida que lança o último.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_fada_t2.gd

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
	await _wind()
	await _gleam()
	await _kiss()
	await _brawl()
	await _voice()
	await _moon()
	await _lock()
	await _spirit()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("FADA_T2_OK")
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


## Vento de Fada: a pétala curva (o ângulo da velocidade gira ~2,2 rad/s).
func _wind() -> void:
	_reset()
	_shots.call("fire", _unit("fairy-wind"), Vector2.ZERO, 0.0, D, Color.WHITE)
	var vel0: PackedVector2Array = (_shots.get("vel") as PackedVector2Array).duplicate()
	var n := int(_shots.get("count"))
	_check(n == 8, "8 pétalas (%d)" % n)
	await _wait(30)
	var vel1: PackedVector2Array = _shots.get("vel")
	var turned := absf(angle_difference(vel0[0].angle(), vel1[0].angle()))
	_check(turned > 0.9 and turned < 1.3, "meio segundo de curva ≈ 1,1 rad (%s)" % turned)


## Brilho: a cada 4 pulsos um clarão ×3 (e +1 de Fraqueza).
func _gleam() -> void:
	_reset()
	_area.set("_beats", {})
	var h := _put(Vector2(40, 0))
	var losses := []
	var before := 0.0
	for k in 4:
		_cast(_unit("dazzling-gleam"))
		losses.append(_lost(h) - before)
		before = _lost(h)
	_check(losses[0] > 0.0 and absf(losses[1] / losses[0] - 1.0) < 0.05 and absf(losses[2] / losses[0] - 1.0) < 0.05, "pulsos 1 a 3 iguais (%s)" % [losses])
	_check(absf(losses[3] / losses[0] - 3.0) < 0.1, "o 4º pulso bate ×3 (%s)" % (losses[3] / losses[0]))
	var stacks := int(_combat.call("weak_stacks", h))
	_check(stacks == 5, "4 acertos + 1 do clarão = 5 de Fraqueza (%d)" % stacks)
	_cast(_unit("dazzling-gleam"))
	_check(absf((_lost(h) - before) / losses[0] - 1.0) < 0.05, "o 5º volta ao normal")


## Beijo: persegue, acerta, volta e cura 1 × (1 + 0,1 por acúmulo de Fraqueza do alvo).
func _kiss() -> void:
	for pre in [0, 5]:
		_reset()
		var max_hp := float(_player.get("max_hp"))
		_player.set("hp", max_hp - 20.0)
		var h := _put(Vector2(150, 0))
		if pre > 0:
			_combat.call("weak_apply", h, pre)
		_shots.call("fire", _unit("draining-kiss"), Vector2.ZERO, 0.0, D, Color.WHITE)
		await _wait(5)
		_check(float(_player.get("hp")) == max_hp - 20.0, "a cura ainda não chegou (%s)" % _player.get("hp"))
		await _wait(200)
		var healed := float(_player.get("hp")) - (max_hp - 20.0)
		var want := 1.1 if pre == 0 else 1.6
		_check(_lost(h) > 0.0, "o beijo acertou na ida")
		_check(absf(healed - want) < 0.05, "cura %s (Fraqueza antes %d): %s" % [want, pre, healed])
		_check(int(_shots.get("count")) == 0, "o beijo some ao chegar (%s)" % _shots.get("count"))


## Brincadeira: 3 golpes por lançamento (a volta cobre o arco).
func _brawl() -> void:
	_reset()
	var h := _put(Vector2(35, 0))
	_cast(_unit("play-rough"))
	await _wait(40)
	var three := _lost(h)
	_reset()
	h = _put(Vector2(35, 0))
	_cast(_unit("play-rough", {"rapid": 1}))
	await _wait(40)
	var one := _lost(h)
	_check(one > 0.0 and absf(three / one - 3.0) < 0.2, "3 golpes contra 1 (%s / %s)" % [three, one])


## Voz: anéis a 50%, 75% e 100% do raio; o de perto leva os 3, o de longe só o último.
func _voice() -> void:
	_reset()
	var near := _put(Vector2(30, 0))
	var mid := _put(Vector2(0, 65))
	var far := _put(Vector2(-100, 0))
	_cast(_unit("disarming-voice"))
	await _wait(40)
	var rings := [_lost(near), _lost(mid), _lost(far)]
	_reset()
	var one := _put(Vector2(0, 30))
	_cast(_unit("disarming-voice", {"echo": 0}))
	await _wait(5)
	var unit := _lost(one)
	_check(unit > 0.0, "um anel só fere (%s)" % unit)
	_check(rings[0] / unit > 2.4, "perto: 3 anéis (%s)" % (rings[0] / unit))
	_check(rings[1] / unit > 1.4 and rings[1] / unit < 2.6, "no meio: 2 anéis (%s)" % (rings[1] / unit))
	_check(rings[2] / unit > 0.8 and rings[2] / unit < 1.4, "longe: o último anel (%s)" % (rings[2] / unit))


## Lua: cai no inimigo mais perto e põe +2 de Fraqueza (+1 do próprio acerto) em todos dentro.
func _moon() -> void:
	_reset()
	var far := _put(Vector2(250, 0))
	var close := _put(Vector2(0, 150))
	var beside := _put(Vector2(30, 150))
	_cast(_unit("moonblast"))
	var kinds: PackedInt32Array = _area.get("kind")
	var at: PackedVector2Array = _area.get("at")
	var found := Vector2(INF, INF)
	for j in int(_area.get("count")):
		if kinds[j] == int(_area.METEOR):
			found = at[j]
	_check(found.distance_to(_pos(close)) < 2.0, "a lua cai no mais perto (%s)" % found)
	await _wait(60)
	_check(_lost(close) > 0.0 and _lost(beside) > 0.0, "a lua fere quem está dentro")
	_check(_lost(far) == 0.0, "e não o de longe")
	_check(int(_combat.call("weak_stacks", close)) == 3 and int(_combat.call("weak_stacks", beside)) == 3, "+2 da lua e +1 do acerto = 3 (%d)" % _combat.call("weak_stacks", close))
	_check(int(_combat.call("weak_stacks", far)) == 0, "o de longe sem Fraqueza")


## Fechadura: quem pisa o anel dispara; todos dentro ficam presos 1 s (chefes ×0,35).
func _lock() -> void:
	_reset()
	var h := _put(Vector2(60, 0), false)
	var out := _put(Vector2(300, 0))
	_horde.call("stun_for", _i(h), 0.0)
	var stun: PackedFloat64Array = _horde.get("stun")
	stun[_i(h)] = 0.0
	_horde.set("stun", stun)
	_cast(_unit("fairy-lock"))
	var seen := 0.0
	for k in 120:
		await _wait(1)
		if _i(h) < 0:
			break
		seen = maxf(seen, float((_horde.get("stun") as PackedFloat64Array)[_i(h)]))
		_horde.call("stun_for", _i(h), 0.0)
		if seen >= 0.9:
			break
	_check(seen >= 0.9 and seen <= 1.05, "preso por 1 s (%s)" % seen)
	_check(_lost(h) > 0.0, "o estouro fere")


## Quebra: o último cruzado leva o soco e voa; quem está no caminho leva 60%.
func _spirit() -> void:
	_reset()
	var first := _put(Vector2(50, 0))
	var last := _put(Vector2(110, 0))
	var behind := _put(Vector2(180, 0)) # no caminho do voo do último
	var x0 := _pos(last).x
	_cast(_unit("spirit-break"))
	_check(_pos(last).x > x0 + 60.0, "o último cruzado voa (%s -> %s)" % [x0, _pos(last).x])
	_check(_lost(behind) > 0.0, "quem está no caminho leva o impacto (%s)" % _lost(behind))
	_check(absf(_lost(last) / _lost(first) - 1.4) < 0.05, "o último leva a investida e mais o soco de 40%% (%s contra %s)" % [_lost(last), _lost(first)])
	_check(_player.global_position.x > 100.0, "o jogador avançou")
	await _wait(1)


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
