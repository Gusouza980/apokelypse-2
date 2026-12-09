extends SceneTree

## Evoluções dos 5 golpes antigos de Lutador (plano 2026-12-06-golpes-lutador, T2): Golpe de Caratê (duplo e Corte
## Cruzado), Esfera de Aura (racha e crítico em Vulnerável), Chute Giratório (anel e chute final), Onda de Vácuo (puxa e
## estoura) e Soco Dinâmico (cratera dupla e estilhaços). Sempre com a forma normal ao lado, para ver o que muda.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_lutador_t2.gd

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
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _karate()
	await _aura()
	await _kick()
	await _vacuum()
	await _punch()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("LUTADOR_T2_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	var combo: PackedInt32Array = _area.get("_combo")
	combo.fill(0)
	_area.set("_combo", combo)


func _karate() -> void:
	# Normal: um golpe só; sem ondas mesmo no terceiro.
	_reset()
	var one := _put(Vector2(40, 0))
	var m := _move("karate-chop", false)
	for k in 3:
		_cast(m)
	await _wait(20)
	_check(absf(_lost(one) - 312.0) < 1.0, "normal: 3 golpes só (100 + 104 + 108): %s" % _lost(one))
	_check(int(_shots.get("count")) == 0, "normal não solta ondas: %d" % int(_shots.get("count")))
	# Evoluído: cada golpe sai duplo (a segunda batida 0,16 s depois).
	_reset()
	one = _put(Vector2(40, 0))
	m = _move("karate-chop", true)
	_cast(m)
	_check(absf(_lost(one) - 100.0) < 1.0, "evoluído: a primeira batida na hora: %s" % _lost(one))
	await _wait(14)
	_check(absf(_lost(one) - 204.0) < 1.0, "e a segunda 0,16 s depois (×1,04): %s" % _lost(one))
	_check(int(_shots.get("count")) == 0, "ainda sem ondas no segundo golpe")
	# O terceiro solta o X: duas ondas que atravessam e deixam 2 de Vulnerável cada.
	_reset()
	var far := _put(Vector2(100, 0))
	_cast(m)
	_cast(m)
	_check(int(_shots.get("count")) == 0, "primeiro e segundo golpes sem ondas: %d, combo %s" % [int(_shots.get("count")), _area.get("_combo")])
	_cast(m)
	_check(int(_shots.get("count")) == 2, "o terceiro solta 2 ondas: %d" % int(_shots.get("count")))
	await _wait(40)
	var got := _lost(far)
	_check(got >= 118.0 and got <= 130.0, "as duas ondas (60 cada, a segunda ×1,08) cruzam em quem está à frente: %s" % got)
	_check(_vuln_of(far) == 4, "2 ondas × 2 de Vulnerável = 4: %d" % _vuln_of(far))
	# Atravessam: uma segunda vítima atrás também apanha.
	_reset()
	var first := _put(Vector2(100, 0))
	var behind := _put(Vector2(120, 0))
	for k in 3:
		_cast(m)
	await _wait(60)
	_check(_lost(first) > 0.0 and _lost(behind) > 0.0, "as ondas atravessam: %s e %s" % [_lost(first), _lost(behind)])


func _aura() -> void:
	var crit_mul := float(root.get_node("Balance").get("crit_mul"))
	# Base: um acerto, sem filhas.
	_reset()
	var a := _put(Vector2(70, 0))
	var b := _put(Vector2(70, 90))
	_shots.call("fire", _move("aura-sphere", false), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait(40)
	_check(_lost(a) >= D and _lost(b) == 0.0, "normal: só o da frente apanha: %s e %s" % [_lost(a), _lost(b)])
	# Evoluída: racha em 3 que vão atrás do outro.
	_reset()
	a = _put(Vector2(70, 0))
	b = _put(Vector2(70, 90))
	_shots.call("fire", _move("aura-sphere", true), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
	await _wait(60)
	_check(_lost(a) >= D, "evoluída acerta o primeiro")
	_check(_lost(b) >= 45.0, "e as esferas pequenas caçam o outro: %s" % _lost(b))
	# Crítico contra 4 ou mais de Vulnerável; abaixo disso, não.
	for stacks in [3, 4]:
		_reset()
		a = _put(Vector2(70, 0))
		_combat.call("vuln_apply", a, stacks)
		var mult := 1.0 + 0.04 * float(stacks)
		_shots.call("fire", _move("aura-sphere", true), Vector2.ZERO, 0.0, D, Color.WHITE, 0)
		await _wait(30)
		var hit := _lost(a)
		var plain := D * mult
		var want := plain * crit_mul if stacks >= 4 else plain
		_check(hit >= want - 1.0 and hit < want + 60.0, "Vulnerável %d: dano %s, esperado ~%s" % [stacks, hit, want])


func _kick() -> void:
	_reset()
	var near := _put(Vector2(30, 0))
	var out := _put(Vector2(95, 0))
	_cast(_move("rolling-kick", false))
	await _wait(60)
	var base_near := _lost(near)
	_check(_lost(out) == 0.0, "normal: nada fora do raio: %s" % _lost(out))
	_reset()
	near = _put(Vector2(30, 0))
	out = _put(Vector2(95, 0))
	var from := _pos(out).x
	_cast(_move("rolling-kick", true))
	await _wait(80)
	_check(_lost(out) > 0.0, "evoluído: o anel alcança quem está fora: %s" % _lost(out))
	_check(_pos(out).x > from + 20.0, "e empurra para fora: %s" % (_pos(out).x - from))
	_check(_lost(near) > base_near * 1.5, "mais voltas e o chute final no centro: %s contra %s" % [_lost(near), base_near])


func _vacuum() -> void:
	_reset()
	var a := _put(Vector2(70, 0))
	_cast(_move("vacuum-wave", false))
	_check(_lost(a) == D and _vuln_of(a) == 1, "normal: acerta na hora, 1 de Vulnerável: %s, %d" % [_lost(a), _vuln_of(a)])
	_reset()
	a = _put(Vector2(100, 0))
	var b := _put(Vector2(0, 100))
	_cast(_move("vacuum-wave", true))
	await _wait(8)
	_check(_lost(a) == 0.0, "evoluída: ainda não feriu enquanto puxa: %s" % _lost(a))
	_check(_pos(a).x < 80.0 and _pos(b).y < 85.0, "e puxa para o centro: %s e %s" % [_pos(a), _pos(b)])
	await _wait(20)
	_check(absf(_lost(a) - 120.0) < 1.0, "estoura com 120%% do dano: %s" % _lost(a))
	_check(_vuln_of(a) == 3, "e deixa 3 de Vulnerável: %d" % _vuln_of(a))
	_check(_pos(a).x > 30.0, "e empurra: %s" % _pos(a))


func _punch() -> void:
	_reset()
	var a := _put(Vector2(100, 0))
	_cast(_move("dynamic-punch", false))
	await _wait(60)
	_check(absf(_lost(a) - D) < 1.0 and int(_shots.get("count")) == 0, "normal: um impacto e nada mais: %s" % _lost(a))
	_reset()
	a = _put(Vector2(100, 0))
	_cast(_move("dynamic-punch", true))
	var seen := 0
	var first := 0.0
	for k in 60:
		await _wait(1)
		if seen == 0 and _lost(a) > 0.0:
			first = _lost(a)
			seen = int(_shots.get("count"))
			break
	_check(absf(first - D) < 1.0, "evoluído: o primeiro impacto é inteiro: %s" % first)
	_check(seen == 6, "e solta 6 estilhaços: %d" % seen)
	await _wait(80)
	_check(_lost(a) >= D + 69.0, "a cratera acerta de novo (70%%): %s" % _lost(a))


func _pos(h: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(h)]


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


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := _i(h)
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _i(h: int) -> int:
	return int(_horde.call("index_of", h))


func _vuln_of(h: int) -> int:
	return int(_combat.call("vuln_stacks", h))


func _lost(h: int) -> float:
	var i := _i(h)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else BIG


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, D, Color.WHITE)
