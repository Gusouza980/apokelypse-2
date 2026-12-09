extends SceneTree

## Regras de Veneno (plano golpes-psiquico-veneno, T4), com os números de js/systems/combat-poison.js.
## Alvos da horda parados (paralisados), vida alta e vida máxima 1 (o tique do veneno fica em
## 0,83 e só aparece no 2º tique, depois de 0,6 s). Dano 10; o dano de cada acerto é truncado.

const BIG := 100000.0
const CASES: Array = [
	["splat", 20], ["sting", 30], ["venom", 70], ["acid", 40], ["spikes", 83], ["rapid", 20], ["toxic", 40],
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

func _clear() -> void:
	for h in _t:
		var j := int(_horde.call("index_of", h))
		if j >= 0:
			_horde.call("hurt", j, 1.0e12, "teste")
	_t.clear()

func _place(offsets: Array) -> void:
	_clear()
	_add(offsets)

func _add(offsets: Array) -> void:
	var sid := int(_horde.call("species_index", 19))
	for off: Vector2 in offsets:
		var h := int(_horde.call("spawn", sid, _player.global_position + off))
		var i := int(_horde.call("index_of", h))
		var hp: PackedFloat64Array = _horde.get("hp")
		hp[i] = BIG
		_horde.set("hp", hp)
		var mh: PackedFloat64Array = _horde.get("max_hp")
		mh[i] = 1.0
		_horde.set("max_hp", mh)
		_horde.call("stun_for", i, 60.0)
		_t.append(h)

func _i(k: int) -> int:
	return int(_horde.call("index_of", _t[k]))

func _lost(k: int) -> float:
	var i := _i(k)
	return BIG - float((_horde.get("hp") as PackedFloat64Array)[i]) if i >= 0 else -1.0

func _poison(k: int) -> int:
	return int(_combat.call("poison_stacks", _t[k]))

func _move(over: Dictionary) -> Dictionary:
	var m := {"type": "poison", "name": "teste", "cd": 0.5}
	for k in over:
		m[k] = over[k]
	return m

func _fire(over: Dictionary) -> void:
	_shots.call("fire", _move(over), _player.global_position, 0.0, 10.0, Color.WHITE, 0)

func _cast(over: Dictionary) -> void:
	_player.set("aim", 0.0)
	_area.call("cast", _move(over), _player, 10.0, Color.WHITE)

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
		print("POISON_T4_OK")
		quit()
		return true
	var name_: String = CASES[_case][0]
	var frames: int = CASES[_case][1]
	_wait += 1
	if _wait == 0:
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

# Lama Tóxica: acerta A (10, veneno 1) e solta 3 gotas em leque para trás (0, ±0,61 rad) com 35%
# (3,5 → 3) e veneno; a gota do meio acerta B, 40 px atrás; a de cima acerta C. A não leva de novo.
func _setup_splat() -> void:
	_place([Vector2(60, 0), Vector2(100, 0), Vector2(95, 24)])
func _fire_splat() -> void:
	_fire({"id": "t_sludge", "kind": "projectile", "speed": 290.0, "life": 1.3, "size": 8.0, "count": 1, "poison": 1, "splat": 3, "splatK": 0.35})
func _check_splat() -> String:
	if _lost(0) != 10.0 or _lost(1) != 3.0 or _lost(2) != 3.0:
		return "dano %s, %s, %s (esperado 10, 3, 3)" % [_lost(0), _lost(1), _lost(2)]
	if _poison(0) != 1 or _poison(1) != 1 or _poison(2) != 1:
		return "veneno %s, %s, %s" % [_poison(0), _poison(1), _poison(2)]
	return ""

# Ferrão Venenoso: 2 ferrões vão nos 2 sem veneno mais perto (Q, R), não no envenenado da mira (P).
func _setup_sting() -> void:
	_place([Vector2(50, 0), Vector2(100, 50), Vector2(-120, 0)])
	_combat.call("poison", _t[0], 1)
func _fire_sting() -> void:
	_fire({"id": "t_sting", "kind": "projectile", "speed": 420.0, "life": 1.0, "size": 4.0, "count": 2, "spread": 0.08, "poison": 1, "seekClean": 1})
func _check_sting() -> String:
	if _lost(0) != 0.0 or _lost(1) != 10.0 or _lost(2) != 10.0:
		return "envenenado %s, limpos %s e %s (esperado 0, 10, 10)" % [_lost(0), _lost(1), _lost(2)]
	return ""

# Venenochoque: a esfera caça o envenenado mais perto (V, abaixo) e faz 10 × 1,35 = 13,5 → 13; o
# limpo do outro lado não leva. O tique do veneno é descontado com um gêmeo envenenado longe (W).
func _setup_venom() -> void:
	_place([Vector2(0, 120), Vector2(0, -120), Vector2(-200, 200)])
	_combat.call("poison", _t[0], 1)
	_combat.call("poison", _t[2], 1)
func _fire_venom() -> void:
	_fire({"id": "t_venom", "kind": "homing", "speed": 300.0, "life": 2.0, "size": 8.0, "count": 1, "homing": 5.0, "poison": 1, "venom": 1.35})
func _check_venom() -> String:
	if _lost(0) - _lost(2) != 13.0 or _lost(1) != 0.0:
		return "envenenado %s − tique %s (esperado 13), limpo %s" % [_lost(0), _lost(2), _lost(1)]
	return ""

# Spray Ácido: depois de A, o rebote vai no envenenado ainda não corroído (F, 120 px) e não no limpo
# mais perto (N, ~36 px); F fica Corroído.
func _setup_acid() -> void:
	_place([Vector2(60, 0), Vector2(90, 20), Vector2(60, 120)])
	_combat.call("poison", _t[2], 1)
func _fire_acid() -> void:
	_fire({"id": "t_acid", "kind": "bounce", "speed": 310.0, "life": 1.6, "size": 7.0, "count": 1, "bounce": 1, "poison": 1, "corrode": 4})
func _check_acid() -> String:
	# O dano exato mistura o tique do veneno ×1,5 do Corroído; o que prova o rebote é o veneno.
	if _poison(0) != 1 or _lost(1) != 0.0 or _poison(2) != 2:
		return "veneno A %s, perto levou %s, envenenado %s (esperado 1, 0, 2)" % [_poison(0), _lost(1), _poison(2)]
	if not bool(_combat.call("is_corroded", _t[2])):
		return "o envenenado não ficou Corroído"
	return ""

# Espinhos Tóxicos: o espinho cai a 70–130 px na mira; não explode; quem pisa leva 10 e 2 de veneno
# ao pousar (0,25 s) e de novo 0,8 s depois → 2 acertos (veneno 4) em ~1,3 s; o espinho continua lá.
func _setup_spikes() -> void:
	_clear()
func _fire_spikes() -> void:
	_cast({"id": "t_spikes", "kind": "mine", "count": 1, "radius": 20.0, "dur": 6.0, "poison": 2, "carpet": 1})
	var spot := Vector2.INF
	var kinds: PackedInt32Array = _area.get("kind")
	for j in int(_area.get("count")):
		if kinds[j] == 13:
			spot = (_area.get("at") as PackedVector2Array)[j]
	_keep = [spot - _player.global_position]
	if spot != Vector2.INF:
		_add([spot - _player.global_position])
func _check_spikes() -> String:
	var off: Vector2 = _keep[0]
	if off.x < 60.0 or off.x > 131.0:
		return "espinho fora de 70–130 px: %s" % off
	# 2 acertos de 10 (veneno 2 + 2) mais os tiques do veneno (menos de 10 em 1,3 s).
	if _lost(0) < 20.0 or _lost(0) >= 30.0 or _poison(0) != 4:
		return "pisado: %s de dano, veneno %s (esperado 2 acertos: 20 + tiques e 4)" % [_lost(0), _poison(0)]
	var n := 0
	var kinds: PackedInt32Array = _area.get("kind")
	for j in int(_area.get("count")):
		if kinds[j] == 13:
			n += 1
	return "" if n == 1 else "o espinho sumiu (%s)" % n

# Corte Venenoso: 2 cortes, 0,08 s entre eles, a −0,5 e +0,5 rad da mira (arco 2): o primeiro só
# pega o da esquerda (−0,9 rad), o segundo só o da direita (+0,9).
func _setup_rapid() -> void:
	_place([Vector2.from_angle(-0.9) * 40.0, Vector2.from_angle(0.9) * 40.0])
func _fire_rapid() -> void:
	_cast({"id": "t_cross", "kind": "melee", "radius": 58.0, "arc": 2.0, "poison": 1, "rapid": 2, "rapidGap": 0.08, "side": 0.5, "xcut": 1})
	_keep = [_lost(0), _lost(1)]
func _check_rapid() -> String:
	if float(_keep[0]) != 10.0 or float(_keep[1]) != 0.0 or _lost(0) != 10.0 or _lost(1) != 10.0:
		return "1º corte %s/%s, depois %s/%s (esperado 10/0 e 10/10)" % [_keep[0], _keep[1], _lost(0), _lost(1)]
	return ""

# Tóxico: a poça põe veneno e +1 de Gravemente envenenado a cada tique (0 e 0,5 s).
func _setup_toxic() -> void:
	_place([Vector2(10, 0)])
func _fire_toxic() -> void:
	_cast({"id": "t_toxic", "kind": "trail", "radius": 30.0, "dur": 3.0, "poison": 1, "badPoison": 1})
func _check_toxic() -> String:
	var bad := int((_horde.get("bad_poison") as PackedInt32Array)[_i(0)])
	if bad != 2 or _poison(0) != 2:
		return "Gravemente envenenado %s, veneno %s (esperado 2 e 2)" % [bad, _poison(0)]
	return ""
