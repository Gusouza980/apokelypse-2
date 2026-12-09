extends SceneTree

## Pares de Fada (plano 2026-12-07-golpes-fada, T5): cada par só vale com o outro golpe na mão.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_fada_t5.gd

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
		print("FADA_T5_OK")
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


func _equip(ids: Array) -> void:
	var bag := _player.get_node("MoveBag")
	(bag.get("moves") as Array).clear()
	(bag.get("buffs") as Array).clear()
	for id in ids:
		var m := _move(id, false)
		if str(m.get("kind", "")) == "buff":
			(bag.get("buffs") as Array).append(m)
		else:
			(bag.get("moves") as Array).append(m)


## P1: pétalas dentro do clarão: +50% de dano e +1 perfuração, só com o Vento equipado.
func _p1() -> void:
	for with in [false, true]:
		_reset()
		_equip(["fairy-wind"] if with else [])
		_shots.call("fire", _move("fairy-wind", false), Vector2.ZERO, 0.0, D, Color.WHITE)
		var d0 := float((_shots.get("dmg") as PackedFloat32Array)[0])
		var p0 := int((_shots.get("pierce") as PackedInt32Array)[0])
		_area.set("_beats", {"dazzling-gleam": 3})
		_put(Vector2(40, 0))
		_cast(_move("dazzling-gleam", false))
		var d1 := float((_shots.get("dmg") as PackedFloat32Array)[0])
		var p1 := int((_shots.get("pierce") as PackedInt32Array)[0])
		if with:
			_check(absf(d1 / d0 - 1.5) < 0.01 and p1 == p0 + 1, "P1 com o Vento: ×1,5 e +1 perfuração (%s, %d)" % [d1 / d0, p1 - p0])
		else:
			_check(d1 == d0 and p1 == p0, "P1 sem o Vento equipado nada muda")


## P2: a cura do beijo cresce 10% por acúmulo do Luar (até +40%); a cura em si já é testada no T2.
func _p2() -> void:
	var heal := []
	for stacks in [0, 2, 4, 5]:
		_reset()
		_equip(["draining-kiss", "moonlight"])
		var b: RefCounted = _player.get("buffs")
		for k in stacks:
			b.call("cast", _move("moonlight"))
		_shots.call("fire", _move("draining-kiss", false), Vector2.ZERO, 0.0, D, Color.WHITE)
		heal.append(float(_shots.call("kiss_heal", int(_shots.call("_slot_of_id", "draining-kiss")), 0)))
	_check(absf(heal[1] / heal[0] - 1.2) < 0.01 and absf(heal[2] / heal[0] - 1.4) < 0.01 and absf(heal[3] - heal[2]) < 0.001, "P2 Luar +10%% por acúmulo, até +40%% (%s)" % [heal])


## P3: a voz incha a nuvem da briga.
func _p3() -> void:
	var reach := []
	for with in [false, true]:
		_reset()
		_equip(["play-rough", "disarming-voice"] if with else ["disarming-voice"])
		_area.set("_swell", 0)
		_cast(_move("disarming-voice", false))
		await _wait(30)
		var h := _put(Vector2(84, 0))
		_cast(_move("play-rough", false))
		await _wait(30)
		reach.append(_lost(h))
	_check(reach[1] > reach[0], "P3 a nuvem incha e alcança mais longe (%s)" % [reach])


## P4: a lua cai na fechadura mais perto do alvo e a dispara (sem o par equipado a fechadura fica onde está). O jogador também
## lança sozinho o que está equipado, então a prova é a idade da fechadura mais velha: a primeira some.
func _p4() -> void:
	var oldest := []
	for with in [false, true]:
		_reset()
		_equip(["moonblast", "fairy-lock"] if with else ["moonblast"])
		_put(Vector2(0, 150))
		_area.call("cast", _move("fairy-lock", false), _player, D, Color.WHITE)
		_cast(_move("moonblast", false))
		await _wait(120)
		var top := 0.0
		var kinds: PackedInt32Array = _area.get("kind")
		var ages: PackedFloat32Array = _area.get("age")
		for j in int(_area.get("count")):
			if kinds[j] == int(_area.MINE):
				top = maxf(top, ages[j])
		oldest.append(top)
	_check(oldest[0] > 1.5 and oldest[1] < 1.0, "P4 a primeira fechadura foi disparada pela lua (idade da mais velha: %s)" % [oldest])


## P5: a investida que cruza a fechadura a dispara.
func _p5() -> void:
	for with in [false, true]:
		_reset()
		_equip(["spirit-break", "fairy-lock"] if with else ["spirit-break"])
		_area.call("cast", _move("fairy-lock", false), _player, D, Color.WHITE)
		# a mina fica sob o jogador; a investida parte para a direita e a atravessa (a 0 px).
		_cast(_move("spirit-break", false))
		await _wait(5)
		var left := 0
		var kinds: PackedInt32Array = _area.get("kind")
		for j in int(_area.get("count")):
			if kinds[j] == int(_area.MINE):
				left += 1
		_check((left == 0) if with else (left == 1), "P5 fechadura restante: %d (com o par: %s)" % [left, with])


## P6: cada 2 acúmulos de Geocontrol alongam o atordoamento do Encanto em 0,15 s (o jogador também lança o Geocontrol sozinho,
## então os acúmulos são lidos na hora do disparo).
func _p6() -> void:
	for stacks in [0, 4]:
		_reset()
		_equip([])
		var b: RefCounted = _player.get("buffs")
		for k in stacks:
			b.call("cast", _move("geomancy"))
		var h := _put(Vector2(120, 0), false)
		var st := int(b.call("stacks_of", &"geomancy"))
		_shots.call("fire", _move("charm", false), Vector2.ZERO, 0.0, D, Color.WHITE)
		var seen := 0.0
		for k in 150:
			await _wait(1)
			if _i(h) < 0:
				break
			seen = maxf(seen, float((_horde.get("stun") as PackedFloat64Array)[_i(h)]))
		var want := 0.6 + float(st / 2) * 0.15
		_check(absf(seen - want) < 0.06, "P6 atordoamento %s, esperado %s (%d acúmulos)" % [seen, want, st])


## P7: o clarão soma +1 de Fraqueza em quem está na névoa.
func _p7() -> void:
	for with in [false, true]:
		_reset()
		_equip(["dazzling-gleam", "misty-terrain"] if with else ["dazzling-gleam"])
		var inside := _put(Vector2(150, 0))
		_area.call("cast", _move("misty-terrain", false), _player, D, Color.WHITE)
		var w0 := int(_combat.call("weak_stacks", inside))
		_area.set("_beats", {"dazzling-gleam": 3})
		_cast(_move("dazzling-gleam", false))
		var w1 := int(_combat.call("weak_stacks", inside))
		_check(w1 == w0 + (1 if with else 0), "P7 Fraqueza %d -> %d (com o par: %s)" % [w0, w1, with])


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
