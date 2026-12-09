extends SceneTree

## Quem ataca de longe (plano horda-variada, T3): tiro, leque por tempo e modo, raio com aviso e zonas, mais manter a
## distância. Espécie 0 vira cada personalidade com dano de disparo 10, recarga 2 s e alcance 190; números de
## data/enemies.json (origem: js/entities/enemy.js 781-796 e 1002-1050).

const KIND_RANGED := 4
const KIND_FAN := 5
const KIND_BEAMER := 6
const KIND_ZONER := 7
const DT := 1.0 / 60.0

var _scene: Node
var _horde: Node
var _player: Node2D
var _hazards: Node
var _shots: Node
var _run: Node
var _cfg: Dictionary
var _step := 0
var _frame := 0
var _h := -1
var _hp0 := 0.0
var _d0 := 0.0


func _initialize() -> void:
	_cfg = ((JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json")) as Dictionary)["behaviors"] as Dictionary)["shooters"]
	root.get_node("Rng").set("fixed_seed", 1)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _physics_process(_delta: float) -> bool:
	_frame += 1
	if _horde == null:
		if _frame < 3:
			return false
		_horde = _scene.get_node("Horda")
		_player = _scene.get_node("Charmander")
		_run = _scene.get_node("RunDirector")
		_run.set("state", "stress")
		var phase := _scene.get_node_or_null("FaseFacil")
		if phase:
			phase.queue_free()
		_player.set("aim_mouse", false)
		_player.set("dev_god", false)
		_player.set("max_hp", 100000.0)
		_player.set("hp", 100000.0)
		_hazards = _horde.get("hazards")
		_shots = _horde.get("shots")
		var r := RandomNumberGenerator.new()
		r.seed = 3
		_horde.call("_read_behaviors", RunCast.roll(r).behaviors)
		_set_species(10.0, 2.0, 190.0, 5, 3)
		return false
	match _step:
		0: return _keep_distance()
		1: return _ranged()
		2: return _fan()
		3: return _beam()
		4: return _zones()
	print("SHOOTERS_T3_OK")
	quit()
	return true


func _set_species(dmg: float, cd: float, reach: float, fan_n: int, zones: int) -> void:
	var a: PackedFloat32Array = _horde.get("species_shot_dmg")
	a[0] = dmg
	_horde.set("species_shot_dmg", a)
	var b: PackedFloat32Array = _horde.get("species_shot_cd")
	b[0] = cd
	_horde.set("species_shot_cd", b)
	var c: PackedFloat32Array = _horde.get("species_range")
	c[0] = reach
	_horde.set("species_range", c)
	var d: PackedInt32Array = _horde.get("species_fan_n")
	d[0] = fan_n
	_horde.set("species_fan_n", d)
	var e: PackedInt32Array = _horde.get("species_zones")
	e[0] = zones
	_horde.set("species_zones", e)
	var hp: PackedFloat64Array = _horde.get("species_hp")
	hp[0] = 1.0e9
	_horde.set("species_hp", hp)


func _place(kind: int, dist: float) -> void:
	var kinds: PackedInt32Array = _horde.get("species_kind")
	kinds[0] = kind
	_horde.set("species_kind", kinds)
	_h = int(_horde.call("spawn", 0, _player.global_position + Vector2(dist, 0)))
	_hp0 = float(_player.get("hp"))
	_frame = 0


func _idx() -> int:
	return int(_horde.call("index_of", _h))


func _pos() -> Vector2:
	return (_horde.get("pos") as PackedVector2Array)[_idx()]


func _clean() -> void:
	_horde.call("clear")
	_hazards.call("clear")
	_shots.call("clear")
	_h = -1


## Perto demais (menos de 75% de 82% do alcance), o atirador recua em linha reta.
func _keep_distance() -> bool:
	if _h < 0:
		_place(KIND_RANGED, 80.0)
		var cd: PackedFloat64Array = _horde.get("skill_cd")
		cd[_idx()] = 99.0
		_horde.set("skill_cd", cd)
		_d0 = _pos().distance_to(_player.global_position)
		return false
	if _frame == 30:
		var d := _pos().distance_to(_player.global_position)
		if d < _d0 + 8.0:
			return _fail("nao recuou: %.1f -> %.1f px" % [_d0, d])
		_clean()
		_step = 1
	return false


func _ranged() -> bool:
	if _h < 0:
		_place(KIND_RANGED, 150.0)
		var cd: PackedFloat64Array = _horde.get("skill_cd")
		cd[_idx()] = 0.0
		_horde.set("skill_cd", cd)
		return false
	if _frame == 3:
		if int(_shots.get("count")) != 1:
			return _fail("tiros no ar: %d" % int(_shots.get("count")))
		var speed := (_shots.get("vel") as PackedVector2Array)[0].length()
		if absf(speed - float(((_cfg["shot"]) as Dictionary)["spd"])) > 0.01:
			return _fail("velocidade do tiro %.1f" % speed)
	if _frame == 90:
		var lost := _hp0 - float(_player.get("hp"))
		# O jogador reduz o tiro pela defesa do lado forte do atacante (Charmander.hurt).
		var side := int((_horde.get("species_side") as PackedInt32Array)[0])
		var want := 10.0 * (1.0 - float(_player.get("dmg_reduce"))) * float((_player.get("guard") as PackedFloat32Array)[side])
		if absf(lost - want) > 0.05:
			return _fail("tiro feriu %.2f, esperado %.2f" % [lost, want])
		if int(_shots.get("count")) != 0:
			return _fail("o tiro nao sumiu ao acertar")
		_clean()
		_step = 2
	return false


## Tiros de um leque por tempo e modo: Fácil sempre 1; Normal 1 até 4 min, 2 até 8 min, depois os 5 da espécie.
func _fan() -> bool:
	if _h < 0:
		_place(KIND_FAN, 150.0)
		return false
	var cases := [["easy", 600.0, 1], ["normal", 100.0, 1], ["normal", 300.0, 2], ["normal", 600.0, 5]]
	var k := _frame / 4 - 1
	if _frame % 4 == 0 and k >= 0 and k < cases.size():
		var c: Array = cases[k]
		root.get_node("RunConfig").set("mode", str(c[0]))
		_run.set("time", float(c[1]))
	if _frame % 4 == 2 and _frame / 4 - 1 >= 0 and _frame / 4 - 1 < cases.size():
		var c: Array = cases[_frame / 4 - 1]
		_shots.call("clear")
		_horde.call("_fire", _idx(), KIND_FAN, _player.global_position)
		var n := int(_shots.get("count"))
		if n != int(c[2]):
			return _fail("leque %s aos %s s: %d tiros, esperado %d" % [c[0], c[1], n, c[2]])
		if n == 5:
			var vel: PackedVector2Array = _shots.get("vel")
			var spread := absf(angle_difference(vel[0].angle(), vel[4].angle()))
			if absf(spread - float(((_cfg["shot"]) as Dictionary)["spread_more"])) > 0.001:
				return _fail("abertura do leque %.3f" % spread)
			var dmg := float((_shots.get("dmg") as PackedFloat32Array)[0])
			if absf(dmg - 10.0 * float(((_cfg["shot"]) as Dictionary)["fan_k"])) > 0.01:
				return _fail("dano do leque %.2f" % dmg)
	if _frame > 4 * cases.size() + 6:
		root.get_node("RunConfig").set("mode", "easy")
		_run.set("time", 0.0)
		_clean()
		_step = 3
	return false


## Raio: faixa de 360 x 22 que avisa 1 s; fere quem está na faixa e poupa quem está fora dela.
func _beam() -> bool:
	if _h < 0:
		_place(KIND_BEAMER, 100.0)
		_horde.call("_fire", _idx(), KIND_BEAMER, _player.global_position)
		return false
	if _frame == 2:
		var b: Dictionary = (_cfg["beam"] as Dictionary)
		if int(_hazards.get("count")) != 1 or absf(float((_hazards.get("radius") as PackedFloat32Array)[0]) - float(b["len"])) > 0.01 \
				or absf(float((_hazards.get("width") as PackedFloat32Array)[0]) - float(b["w"])) > 0.01:
			return _fail("faixa do raio")
		if absf(float((_hazards.get("delay") as PackedFloat32Array)[0]) - float(b["delay"])) > 0.001:
			return _fail("aviso do raio")
		# Duas faixas que erram: uma ao lado (40 px do eixo) e uma curta demais.
		(_hazards as Node).call("add_beam", _player.global_position + Vector2(100, 40), PI, 360.0, 22.0, 1.0, 10.0, Color.RED, 2)
		(_hazards as Node).call("add_beam", _player.global_position + Vector2(100, 0), PI, 50.0, 22.0, 1.0, 10.0, Color.RED, 2)
	if _frame == 100:
		var lost := _hp0 - float(_player.get("hp"))
		var want := 10.0 * float((_cfg["beam"] as Dictionary)["dmg"])
		# Só a faixa certeira fere (10,5); as duas que erram (10 cada) não podem ter somado.
		if lost < want * 0.9 or lost > want * 1.01 + 0.5:
			return _fail("raio feriu %.2f, esperado %.2f" % [lost, want])
		_clean()
		_step = 4
	return false


func _zones() -> bool:
	if _h < 0:
		_place(KIND_ZONER, 150.0)
		_horde.call("_fire", _idx(), KIND_ZONER, _player.global_position)
		return false
	if _frame == 2:
		var z: Dictionary = (_cfg["zone"] as Dictionary)
		var n := int(_hazards.get("count"))
		if n < 1 or n > 3:
			return _fail("zonas: %d" % n)
		for i in n:
			if absf(float((_hazards.get("radius") as PackedFloat32Array)[i]) - float(z["r"])) > 0.01 \
					or absf(float((_hazards.get("delay") as PackedFloat32Array)[i]) - float(z["delay"])) > 0.001:
				return _fail("zona %d" % i)
		if (_hazards.get("pos") as PackedVector2Array)[0].distance_to(_player.global_position) > 0.01:
			return _fail("a primeira zona nao cai no jogador")
	if _frame == 100:
		var lost := _hp0 - float(_player.get("hp"))
		var want := 10.0 * float((_cfg["zone"] as Dictionary)["dmg"])
		if lost < want * 0.9:
			return _fail("zona feriu %.2f, esperado %.2f" % [lost, want])
		_clean()
		_step = 5
	return false


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
