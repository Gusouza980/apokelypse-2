extends SceneTree

## Mecânica base dos golpes de Dragão (plano 2026-12-06-golpes-dragao, T2): crítico da Garra contra ferido, arco da Cauda para trás,
## crescendo e cansaço do Enfado, Meteoro no grupo mais denso com fragmentos nos mais feridos, Pulso que caça o mais ferido e salta,
## Muda da Rajada de Escamas e a fenda do Corte Vacío (puxa para a linha e corta ao fechar).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dragao_t2.gd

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
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _claw()
	await _tail()
	await _outrage()
	await _meteor()
	await _pulse()
	await _scales()
	await _rift()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("DRAGAO_T2_OK")
		quit()
	_done = true


func _reset() -> void:
	_clear()
	_shots.set("count", 0)
	_area.set("count", 0)
	_player.global_position = Vector2.ZERO
	_player.set("tire_t", 0.0)
	_player.set("shed_n", 0)
	_player.set("shed_t", 0.0)
	(_player.get("buffs") as RefCounted).call("clear")
	var combo: PackedInt32Array = _area.get("_combo")
	combo.fill(0)
	_area.set("_combo", combo)


func _claw() -> void:
	_reset()
	var prof := _profile("dragon-claw", {})
	var h := _put(Vector2(400, 0))
	_check(is_equal_approx(_crit_at(h, prof), 0.0), "vida cheia: sem crítico extra (%s)" % _crit_at(h, prof))
	_set_hp(h, 0.6)
	_check(is_equal_approx(_crit_at(h, prof), 0.0), "40%% perdidos: ainda sem (%s)" % _crit_at(h, prof))
	_set_hp(h, 0.5)
	_check(is_equal_approx(_crit_at(h, prof), 0.3), "50%% perdidos: +30%% (%s)" % _crit_at(h, prof))
	_set_hp(h, 0.9)
	_check(is_equal_approx(_crit_at(h, prof), 0.0), "10%% perdidos sem Ferida: sem")
	_combat.call("wound_apply", h)
	_set_hp(h, 0.75)
	_check(is_equal_approx(_crit_at(h, prof), 0.3), "25%% perdidos + Ferida (0,25) = 50%%: +30%% (%s)" % _crit_at(h, prof))
	var other := _profile("dragon-rage", {})
	_check(is_equal_approx(_crit_at(h, other), 0.0), "a Fúria não tem critVsWound")
	await _wait(1)


func _tail() -> void:
	_reset()
	var behind := _put(Vector2(-40, 0))
	var front := _put(Vector2(40, 0))
	_cast(_move("dragon-tail"))
	_check(_lost(behind) > 0.0, "a Cauda acerta quem está atrás")
	_check(_lost(front) == 0.0, "a Cauda não acerta quem está à frente (%s)" % _lost(front))
	_check(bool(_combat.call("is_wounded", behind)), "a Cauda fere (Ferida)")
	await _wait(2)
	_reset()
	behind = _put(Vector2(-40, 0))
	front = _put(Vector2(40, 0))
	_cast(_move("dragon-claw"))
	_check(_lost(front) > 0.0 and _lost(behind) == 0.0, "a Garra acerta à frente e não atrás")
	await _wait(2)


func _outrage() -> void:
	_reset()
	var speed0 := float(_player.call("speed_now"))
	var h := _put(Vector2(30, 0))
	_cast(_move("outrage"))
	await _wait(125) # o 8º golpe sai por volta de 1,8 s
	# 8 golpes de 100 com +8% por golpe anterior: 100, 108, 116, 124, 132, 140, 148, 156 = 1024 (a regra do tipo soma poucos pontos: o alvo perde ~0,1% da vida).
	_check(absf(_lost(h) - 1024.0) <= 8.0, "Enfado: 8 golpes em crescendo = 1024 (%s)" % _lost(h))
	_check(float(_player.get("tire_t")) > 0.5, "ao acabar, o cansaço de 1 s (%s)" % _player.get("tire_t"))
	_check(is_equal_approx(float(_player.call("speed_now")), speed0 * 0.85), "cansaço: −15%% de velocidade (%s × %s)" % [_player.call("speed_now"), speed0])
	await _wait(80)
	_check(float(_player.get("tire_t")) == 0.0 and is_equal_approx(float(_player.call("speed_now")), speed0), "o cansaço passa depois de 1 s")
	_reset()
	h = _put(Vector2(30, 0))
	_cast(_move("outrage", true))
	await _wait(150)
	_check(float(_player.get("tire_t")) == 0.0, "evoluído: sem cansaço (%s)" % _player.get("tire_t"))
	_check(_lost(h) > 1024.0, "evoluído bate mais (%s)" % _lost(h))


func _meteor() -> void:
	_reset()
	# Um grupo de 5 a 250 px e um sozinho mais perto, a 60 px.
	var lone := _put(Vector2(60, 0))
	var group: Array[int] = []
	for off: Vector2 in [Vector2(250, 0), Vector2(270, 10), Vector2(235, -12), Vector2(255, 25), Vector2(245, -28)]:
		group.append(_put(off))
	# O mais ferido de todos, fora do raio do impacto, a 130 px do grupo.
	var hurt_far := _put(Vector2(380, 0))
	_set_hp(hurt_far, 0.5)
	var hp_before := _hp(hurt_far)
	_cast(_move("draco-meteor"))
	await _wait(120)
	var hit := 0
	for g in group:
		if _lost(g) > 0.0:
			hit += 1
	_check(hit == 5, "o meteoro cai no grupo mais denso: %d de 5 atingidos" % hit)
	_check(_lost(lone) == 0.0, "e não no inimigo sozinho mais perto (%s)" % _lost(lone))
	# O fragmento vai para o mais ferido: 40% de 100 = 40 × regra do Dragão (×1,375 com metade da vida) = 55.
	_check(is_equal_approx(hp_before - _hp(hurt_far), 55.0), "fragmento no mais ferido: 55 (%s)" % (hp_before - _hp(hurt_far)))
	# Sem fragmentos (frags 0), o ferido de longe não é tocado.
	_reset()
	var far2 := _put(Vector2(380, 0))
	_set_hp(far2, 0.5)
	for off: Vector2 in [Vector2(250, 0), Vector2(270, 10), Vector2(235, -12)]:
		_put(off)
	var before2 := _hp(far2)
	_cast(_move("draco-meteor", false, {"frags": 0}))
	await _wait(120)
	_check(is_equal_approx(before2 - _hp(far2), 0.0), "sem fragmentos o ferido de longe fica intacto (%s)" % (before2 - _hp(far2)))


func _pulse() -> void:
	_reset()
	var ahead := _put(Vector2(150, 0)) # vida cheia, direto na frente
	var wounded := _put(Vector2(150, 110))
	_set_hp(wounded, 0.5)
	var before := _hp(wounded)
	_shots.call("fire", _move("dragon-pulse"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(90)
	_check(is_equal_approx(before - _hp(wounded), 137.0), "o Pulso vai ao mais ferido: 100 × 1,375 = 137 (%s)" % (before - _hp(wounded)))
	_check(_lost(ahead) == 0.0, "e não ao que está na frente (%s)" % _lost(ahead))
	# Salto: o alvo fica com menos de 15% e o pulso segue para o próximo mais ferido (não para o de vida cheia).
	_reset()
	var weak := _put(Vector2(150, 0))
	_set_hp(weak, 0.1)
	var next_ := _put(Vector2(150, 100))
	_set_hp(next_, 0.5)
	var full := _put(Vector2(150, -60)) # mais perto do alvo que o próximo, mas de vida cheia
	var nb := _hp(next_)
	_shots.call("fire", _move("dragon-pulse"), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(120)
	_check(_hp(next_) < nb, "o pulso salta para o próximo mais ferido")
	_check(_lost(full) == 0.0, "e não para o de vida cheia (%s)" % _lost(full))
	# Sem `leap` o pulso termina no alvo.
	_reset()
	weak = _put(Vector2(150, 0))
	_set_hp(weak, 0.1)
	next_ = _put(Vector2(150, 100))
	_set_hp(next_, 0.5)
	nb = _hp(next_)
	_shots.call("fire", _move("dragon-pulse", false, {"leap": 0}), Vector2.ZERO, 0.0, D, Color.WHITE)
	await _wait(120)
	_check(_hp(next_) == nb, "sem `leap` não salta (%s)" % (nb - _hp(next_)))


func _scales() -> void:
	_reset()
	_shots.set("owner_node", _player)
	var speed0 := float(_player.call("speed_now"))
	var mv := _move("scale-shot")
	_shots.call("fire", mv, Vector2.ZERO, 0.0, D, Color.WHITE)
	_check(int(_player.get("shed_n")) == 1, "1 rajada = 1 de Muda (%s)" % _player.get("shed_n"))
	_check(is_equal_approx(float(_player.call("speed_now")), speed0 * 1.06), "Muda: +6%% de velocidade (%s)" % _player.call("speed_now"))
	for k in 5:
		_shots.call("fire", mv, Vector2.ZERO, 0.0, D, Color.WHITE)
	_check(int(_player.get("shed_n")) == 3, "teto de 3 (%s)" % _player.get("shed_n"))
	_check(is_equal_approx(float(_player.call("speed_now")), speed0 * 1.18), "3 de Muda: +18%% de velocidade")
	# Defesa: com 3 de Muda o dano recebido sobe 15%.
	_player.set("dev_god", false)
	var hp0 := float(_player.get("hp"))
	_player.set("_hurt_cd", 0.0)
	_player.call("hurt", 40.0, "t")
	var with_shed := hp0 - float(_player.get("hp"))
	_player.set("shed_n", 0)
	_player.set("hp", hp0)
	_player.set("_hurt_cd", 0.0)
	_player.call("hurt", 40.0, "t")
	var without := hp0 - float(_player.get("hp"))
	_check(without > 0.0 and absf(with_shed / without - 1.15) < 0.04, "Muda: +15%% de dano recebido (%s / %s)" % [with_shed, without])
	_player.set("hp", hp0)
	_player.set("_hurt_cd", 0.0)
	_player.set("dev_god", true)
	_player.set("shed_n", 3)
	_player.set("shed_t", 2.5)
	await _wait(160)
	_check(int(_player.get("shed_n")) == 0, "a Muda passa depois de 2,5 s (%s)" % _player.get("shed_n"))
	_shots.set("owner_node", null)


func _rift() -> void:
	_reset()
	var target := _put(Vector2(150, 0))
	var on_line := _put(Vector2(150, 60))
	var pulled := _put(Vector2(190, 0))
	_cast(_move("spacial-rend"))
	_check(int(_area.get("count")) == 1, "uma fenda (%s)" % _area.get("count"))
	await _wait(30)
	_check(float(_pos(pulled).x) < 185.0, "a fenda puxa para a linha: x %s" % _pos(pulled).x)
	await _wait(60)
	# 3 tiques de 100 na linha + corte ×4 ao fechar = 700.
	_check(_lost(on_line) >= 700.0, "o corte ao fechar fere a linha: %s" % _lost(on_line))
	_check(_lost(target) >= 700.0, "o alvo, no centro da linha, também: %s" % _lost(target))
	_reset()
	_put(Vector2(150, 0))
	_cast(_move("spacial-rend", true))
	_check(int(_area.get("count")) == 2, "evoluído: duas fendas em X (%s)" % _area.get("count"))


func _crit_at(h: int, prof: int) -> float:
	return float(_combat.call("crit_chance", h, prof))


func _profile(id: String, extra: Dictionary) -> int:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate()
	m.merge({"id": "dra2-%s-%d" % [id, extra.hash()], "cat": ""}, true)
	m.merge(extra, true)
	return int(_combat.call("profile", m))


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
