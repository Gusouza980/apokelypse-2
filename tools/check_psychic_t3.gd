extends SceneTree

## Regras Psíquicas (plano golpes-psiquico-veneno, T3), com os números de
## js/systems/combat-psychic.js. Alvos da horda parados (paralisados), com vida alta; dano 10.
## Ressonância: +4% por acúmulo de confusão (k 1). O dano de cada acerto é truncado (HordeSystem.hurt: int, mín. 1).

const BIG := 100000.0
const CASES: Array = [
	["weave", 30], ["focus", 12], ["psycho_cut", 90], ["equalize", 4], ["mist", 64],
	["carry", 4], ["future", 100], ["blink", 70], ["zone", 62],
]

var _scene: Node
var _case := 0
var _wait := -1
var _horde: Node
var _area: Node
var _shots: Node
var _combat: Node
var _player: Node2D
var _t: Array[int] = []
var _keep: Array = []

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _place(offsets: Array) -> void:
	for h in _t:
		var j := int(_horde.call("index_of", h))
		if j >= 0:
			_horde.call("hurt", j, 1.0e12, "teste")
	_t.clear()
	var sid := int(_horde.call("species_index", 19))
	for off: Vector2 in offsets:
		var h := int(_horde.call("spawn", sid, _player.global_position + off))
		var i := int(_horde.call("index_of", h))
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = BIG
		_horde.set("hp", hp)
		_horde.call("stun_for", i, 60.0)
		_t.append(h)

func _i(k: int) -> int:
	return int(_horde.call("index_of", _t[k]))

func _lost(k: int) -> float:
	var i := _i(k)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else -1.0

func _pos(k: int) -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_i(k)]

func _conf(k: int) -> int:
	return int(_combat.call("conf_stacks", _t[k]))

func _confuse(k: int, n: int) -> void:
	_combat.call("confuse", _t[k], n, 0.0)

func _move(over: Dictionary) -> Dictionary:
	var m := {"type": "psychic", "name": "teste", "cd": 0.5}
	for k in over:
		m[k] = over[k]
	return m

func _cast(over: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", _move(over), _player, 10.0, Color.WHITE)

func _alive_kind(k: int) -> int:
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for j in int(_area.get("count")):
		if kinds[j] == k:
			n += 1
	return n

func _physics_process(_delta: float) -> bool:
	if _horde == null:
		_wait += 1
		if _wait < 3:
			return false
		_horde = _scene.get_node("Horda")
		_player = _scene.get_node("Charmander")
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_player.set("aim_mouse", false)
		_player.set("dev_god", true)
		_scene.get_node("RunDirector").set("state", "stress")
		for name_ in ["FaseFacil"]:
			var node := _scene.get_node_or_null(name_)
			if node:
				node.queue_free()
		_combat = root.get_node("Combat")
		_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
		_shots = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
		_wait = -1
	if _case >= CASES.size():
		print("PSYCHIC_T3_OK")
		quit()
		return true
	var name_: String = CASES[_case][0]
	var frames: int = CASES[_case][1]
	_wait += 1
	if _wait == 0:
		_combat.call("desv_reset")
		call("_setup_" + name_)
		return false
	if _wait == 3 and has_method("_fire_" + name_):
		call("_fire_" + name_)
	if _wait < frames:
		return false
	var err: String = call("_check_" + name_)
	if err != "":
		push_error("%s: %s" % [name_, err])
		quit(1)
		return true
	_case += 1
	_wait = -1
	return false

# Confusão (onda): o tiro mira 0 rad e se curva (troca de lado a cada 0,35 s; 1ª em 0,175 s).
func _setup_weave() -> void:
	_place([])
func _fire_weave() -> void:
	var m := _move({"id": "t_weave", "kind": "projectile", "speed": 200.0, "size": 6.0, "count": 1, "life": 2.0, "weave": 1})
	_shots.call("fire", m, _player.global_position, 0.0, 10.0, Color.WHITE, 0)
	_keep = [_player.global_position]
func _check_weave() -> String:
	if int(_shots.call("alive")) != 1:
		return "tiro sumiu"
	var dy := absf((_shots.get("pos") as PackedVector2Array)[0].y - (_keep[0] as Vector2).y)
	return "" if dy > 2.0 else "a onda não saiu da linha reta (dy %s)" % dy

# Psicorraio (foco): o confuso a ~0,54 rad da mira puxa o raio; o não confuso na mira fica de fora.
func _setup_focus() -> void:
	_place([Vector2(100, 60), Vector2(100, 0)])
func _fire_focus() -> void:
	_confuse(0, 3)
	_cast({"id": "t_psybeam", "kind": "beam", "radius": 215.0, "width": 24.0, "focus": 1})
func _check_focus() -> String:
	if _lost(0) <= 0.0 or _lost(1) != 0.0:
		return "foco: confuso %s, fora da mira %s" % [_lost(0), _lost(1)]
	return ""

# Psicocorte (volta): ida 10 (+1 confusão); volta 10 × 1,3 × Ressonância 1,04 × Colheita 1,12
# (gasta 1) = 15,14 → 15, sem pôr confusão → total 25 e confusão 0.
func _setup_psycho_cut() -> void:
	_place([Vector2(60, 0)])
func _fire_psycho_cut() -> void:
	var m := _move({"id": "t_pcut", "kind": "boomerang", "speed": 360.0, "radius": 200.0, "size": 7.0,
		"count": 1, "life": 1.0, "conf": 1, "reapBack": 3, "backMul": 1.3})
	_shots.call("fire", m, _player.global_position, 0.0, 10.0, Color.WHITE, 0)
func _check_psycho_cut() -> String:
	if not _lost(0) == 25.0 or _conf(0) != 0:
		return "volta: esperado 25 e confusão 0; veio %s e %s" % [_lost(0), _conf(0)]
	return ""

# Extrassensorial (igualar): 0, 0, 4 → o golpe põe +1 (1, 1, 5); média 2,33 → 2; os de 1 sobem a 2.
func _setup_equalize() -> void:
	_place([Vector2(50, 0), Vector2(0, 50), Vector2(-50, 0)])
	_confuse(2, 4)
func _fire_equalize() -> void:
	_cast({"id": "t_extra", "kind": "shove", "radius": 92.0, "knock": 0.0, "equalize": 1})
func _check_equalize() -> String:
	if _conf(0) != 2 or _conf(1) != 2 or _conf(2) != 5:
		return "igualar: %s, %s, %s (esperado 2, 2, 5)" % [_conf(0), _conf(1), _conf(2)]
	return ""

# Bola de Névoa: névoa com 3 de dano (bola 10 × mistDmg 3 ÷ dmg 10) em 0,25 s e 0,75 s.
# Sem confusão: 3 e depois 3 × 1,04 → 3 (confusão 2). Com 4: não põe mais; 3 × 1,16 → 3, duas vezes.
func _setup_mist() -> void:
	_place([Vector2(80, 0), Vector2(90, 0)])
	_confuse(1, 4)
func _fire_mist() -> void:
	var m := _move({"id": "t_mist", "kind": "homing", "dmg": 10.0, "radius": 40.0, "dur": 2.0, "mistDmg": 3.0, "mist": 1})
	_area.call("mist", _player.global_position + Vector2(85, 0), 10.0, m)
func _check_mist() -> String:
	if not _lost(0) == 6.0 or _conf(0) != 2:
		return "névoa sem confusão: %s, confusão %s" % [_lost(0), _conf(0)]
	if not _lost(1) == 6.0 or _conf(1) != 4:
		return "névoa com 4: %s, confusão %s" % [_lost(1), _conf(1)]
	return ""

# Psicocolisão (cadeia): começa no mais confuso (4 → 5); passa 5 − 1 = 4 ao próximo e 3 ao último.
func _setup_carry() -> void:
	_place([Vector2(100, 0), Vector2(100, 60), Vector2(100, 120)])
	_confuse(0, 4)
func _fire_carry() -> void:
	_cast({"id": "t_psyshock", "kind": "chain", "radius": 150.0, "count": 3, "carry": 1})
func _check_carry() -> String:
	if _conf(0) != 5 or _conf(1) != 4 or _conf(2) != 3:
		return "cadeia: %s, %s, %s (esperado 5, 4, 3)" % [_conf(0), _conf(1), _conf(2)]
	return ""

# Visão do Futuro: marca o mais confuso (+1), cai 1,4 s depois sem pôr confusão. Alvo com
# velocidade 0 → cai onde está: 10 × Ressonância (3, k 2) 1,24 × Colheita (6, gasta 3) 1,36 = 16,86 → 16.
func _setup_future() -> void:
	_place([Vector2(200, 0), Vector2(-150, 0)])
	_confuse(0, 2)
	var sp: PackedFloat64Array = _horde.get("speed")
	sp[_i(0)] = 0.0
	_horde.set("speed", sp)
func _fire_future() -> void:
	_cast({"id": "t_future", "kind": "meteor", "radius": 62.0, "fall": 1.4, "count": 1, "future": 1, "predict": 0.8, "reap": 6, "mindK": 2})
	_keep = [_conf(0), _alive_kind(12), _lost(0)]
func _check_future() -> String:
	if int(_keep[0]) != 3 or int(_keep[1]) != 1 or float(_keep[2]) != 0.0:
		return "marca: confusão %s, quedas %s, dano antes %s" % _keep
	if not _lost(0) == 16.0 or _conf(0) != 0 or _lost(1) != 0.0:
		return "queda: %s, confusão %s, outro %s" % [_lost(0), _conf(0), _lost(1)]
	return ""

# Teletransporte: parado, foge do grupo (à direita) 170 px; invulnerável 0,35 s; o eco puxa o alvo
# a 40 px para 8 px da origem e fere 10.
func _setup_blink() -> void:
	_player.set("velocity", Vector2.ZERO)
	_place([Vector2(40, 0)])
func _fire_blink() -> void:
	_keep = [_player.global_position]
	_cast({"id": "t_tele", "kind": "dash", "radius": 170.0, "blink": 1, "echoPull": 90.0, "conf": 2})
	_keep.append(_player.global_position)
	_keep.append(float(_player.get("_hurt_cd")))
func _check_blink() -> String:
	var o: Vector2 = _keep[0]
	var jump := (_keep[1] as Vector2) - o
	if jump.x > -60.0 or float(_keep[2]) < 0.34:
		return "salto %s, invulnerável %s" % [jump, _keep[2]]
	var d := _pos(0).distance_to(o)
	if _lost(0) != 10.0 or absf(d - 8.0) > 1.0:
		return "eco: dano %s, distância à origem %s" % [_lost(0), d]
	return ""

# Sala Invertida: no alvo; fere em 0, 0,4 e 0,8 s; põe confusão nos tiques ímpares (0 e 0,8):
# 10 + 10 + 10 (10,4 → 10) = 30; confusão 2; freado.
func _setup_zone() -> void:
	_place([Vector2(100, 0)])
func _fire_zone() -> void:
	_cast({"id": "t_room", "kind": "vortex", "radius": 105.0, "dur": 5.0, "slow": 0.4, "mindZone": 1, "holdConf": 4})
func _check_zone() -> String:
	var slow := float((_horde.get("slow") as PackedFloat64Array)[_i(0)])
	if not _lost(0) == 30.0 or _conf(0) != 2 or slow <= 0.0:
		return "zona: dano %s, confusão %s, freio %s" % [_lost(0), _conf(0), slow]
	return ""
