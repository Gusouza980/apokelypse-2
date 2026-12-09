extends SceneTree

## Personalidades da horda (plano horda-variada, T2): investida, bomba e salto, com o aviso no chão. Cada caso
## põe um inimigo de cada tipo perto do jogador parado e mede as fases e o dano pelos tempos de data/enemies.json.

const KIND_CHARGER := 1
const KIND_BOMBER := 2
const KIND_JUMPER := 3
const PH_WALK := 0
const PH_AIM := 1
const PH_DASH := 2
const PH_FUSE := 3
const PH_WIND := 4
const PH_AIR := 5
const DT := 1.0 / 60.0

var _scene: Node
var _horde: Node
var _player: Node2D
var _hazards: Node
var _cfg: Dictionary
var _step := 0
var _frame := 0
var _h := -1
var _hp0 := 0.0
var _seen := {}


func _initialize() -> void:
	_cfg = (JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json")) as Dictionary)["behaviors"]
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
		_scene.get_node("RunDirector").set("state", "stress")
		var phase := _scene.get_node_or_null("FaseFacil")
		if phase:
			phase.queue_free()
		_player.set("aim_mouse", false)
		_player.set("dev_god", false)
		_player.set("max_hp", 100000.0)
		_player.set("hp", 100000.0)
		_hazards = _horde.get("hazards")
		# Números de comportamento do elenco da run; as espécies do elenco fixo ganham a personalidade do caso.
		_horde.call("_read_behaviors", RunCast.roll(_rng()).behaviors)
		return false
	match _step:
		0: return _charger()
		1: return _bomber()
		2: return _jumper()
	print("BEHAVIORS_T2_OK")
	quit()
	return true


func _rng() -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = 3
	return r


## Põe um inimigo da espécie 0 com a personalidade `kind` a `dist` px à direita do jogador.
func _place(kind: int, dist: float) -> void:
	var kinds: PackedInt32Array = _horde.get("species_kind")
	kinds[0] = kind
	_horde.set("species_kind", kinds)
	var hp: PackedFloat64Array = _horde.get("species_hp")
	hp[0] = 1.0e9
	_horde.set("species_hp", hp)
	_h = int(_horde.call("spawn", 0, _player.global_position + Vector2(dist, 0)))
	_hp0 = float(_player.get("hp"))
	_frame = 0
	_seen.clear()


func _idx() -> int:
	return int(_horde.call("index_of", _h))


func _arr(name: String) -> Variant:
	return _horde.get(name)


func _charger() -> bool:
	var c: Dictionary = _cfg["charger"]
	if _h < 0:
		_place(KIND_CHARGER, 150.0)
		return false
	var i := _idx()
	var ph := int((_arr("phase") as PackedInt32Array)[i])
	if ph == PH_AIM and not _seen.has("aim"):
		_seen["aim"] = _frame
		_seen["aim_at"] = (_arr("pos") as PackedVector2Array)[i]
	if ph == PH_DASH and not _seen.has("dash"):
		_seen["dash"] = _frame
		_seen["dash_at"] = (_arr("pos") as PackedVector2Array)[i]
	if ph == PH_WALK and _seen.has("dash") and not _seen.has("rest"):
		_seen["rest"] = _frame
		_seen["rest_at"] = (_arr("pos") as PackedVector2Array)[i]
	if _seen.has("rest") or _frame > 300:
		if not (_seen.has("aim") and _seen.has("dash") and _seen.has("rest")):
			return _fail("investida nao fechou o ciclo: %s" % str(_seen))
		var aim_s := float(int(_seen["dash"]) - int(_seen["aim"])) * DT
		var dash_s := float(int(_seen["rest"]) - int(_seen["dash"])) * DT
		if absf(aim_s - float(c["aim"])) > 0.06 or absf(dash_s - float(c["dash"])) > 0.06:
			return _fail("investida: mira %.2f s e investida %.2f s" % [aim_s, dash_s])
		if (_seen["aim_at"] as Vector2).distance_to(_seen["dash_at"] as Vector2) > 1.0:
			return _fail("andou durante a mira")
		var run_px := (_seen["dash_at"] as Vector2).distance_to(_seen["rest_at"] as Vector2)
		var spd := float((_arr("speed") as PackedFloat64Array)[i])
		if run_px < spd * float(c["dash_spd"]) * float(c["dash"]) * 0.6:
			return _fail("investida curta: %.1f px" % run_px)
		_kill_all()
		_h = -1
		_step = 1
	return false


func _bomber() -> bool:
	var b: Dictionary = _cfg["bomber"]
	if _h < 0:
		_place(KIND_BOMBER, 30.0)
		return false
	var i := _idx()
	if _frame == 2:
		if i < 0 or int((_arr("phase") as PackedInt32Array)[i]) != PH_FUSE:
			return _fail("bomba nao acendeu o pavio")
		if int(_hazards.get("count")) != 1 or absf(float((_hazards.get("radius") as PackedFloat32Array)[0]) - float(b["zone_r"])) > 0.01:
			return _fail("aviso da bomba")
		_seen["dmg"] = float((_hazards.get("dmg") as PackedFloat32Array)[0])
	if _frame > 55 and _frame < 62 and int(_hazards.get("count")) == 0:
		return _fail("o aviso sumiu antes de 1 s")
	if _frame == 80:
		if i >= 0:
			return _fail("a bomba nao explodiu")
		var lost := _hp0 - float(_player.get("hp"))
		var want := float(_seen["dmg"])
		if lost < want * 0.9 or lost > want * 1.01 + 0.5:
			return _fail("dano da bomba %.1f, esperado %.1f" % [lost, want])
		_h = -1
		_step = 2
		_player.set("hp", 100000.0)
	return false


func _jumper() -> bool:
	var j: Dictionary = _cfg["jumper"]
	if _h < 0:
		_place(KIND_JUMPER, 200.0)
		var cd: PackedFloat64Array = _arr("skill_cd")
		cd[_idx()] = 0.0
		_horde.set("skill_cd", cd)
		return false
	var i := _idx()
	var ph := int((_arr("phase") as PackedInt32Array)[i])
	if ph == PH_WIND and not _seen.has("wind"):
		_seen["wind"] = _frame
		if int(_hazards.get("count")) != 1:
			return _fail("salto sem aviso")
		var zone_at := (_hazards.get("pos") as PackedVector2Array)[0]
		if zone_at.distance_to(_player.global_position) > 1.0 or absf(float((_hazards.get("radius") as PackedFloat32Array)[0]) - float(j["zone_r"])) > 0.01:
			return _fail("aviso do salto fora do jogador")
		_seen["dmg"] = float((_hazards.get("dmg") as PackedFloat32Array)[0])
	if ph == PH_AIR and not _seen.has("air"):
		_seen["air"] = _frame
	if ph == PH_AIR and float((_arr("lift") as PackedFloat32Array)[i]) > 5.0:
		_seen["lifted"] = true
	if ph == PH_WALK and _seen.has("air") and not _seen.has("land"):
		_seen["land"] = _frame
		var land_at := (_arr("pos") as PackedVector2Array)[i]
		if land_at.distance_to(_player.global_position) > 2.0:
			return _fail("caiu a %.1f px do jogador" % land_at.distance_to(_player.global_position))
		if float((_arr("lift") as PackedFloat32Array)[i]) != 0.0:
			return _fail("ficou no ar")
	if _frame > 120:
		if not (_seen.has("wind") and _seen.has("air") and _seen.has("land") and _seen.has("lifted")):
			return _fail("salto nao fechou o ciclo: %s" % str(_seen))
		var wind_s := float(int(_seen["air"]) - int(_seen["wind"])) * DT
		var air_s := float(int(_seen["land"]) - int(_seen["air"])) * DT
		if absf(wind_s - float(j["wind"])) > 0.06 or absf(air_s - float(j["air"])) > 0.06:
			return _fail("salto: agacha %.2f s, voa %.2f s" % [wind_s, air_s])
		var lost := _hp0 - float(_player.get("hp"))
		if lost < float(_seen["dmg"]) * 0.9:
			return _fail("o aviso do salto nao feriu: %.1f de %.1f" % [lost, float(_seen["dmg"])])
		_kill_all()
		_step = 3
	return false


func _kill_all() -> void:
	_horde.call("clear")
	(_hazards as Node).call("clear")


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
