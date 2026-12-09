extends SceneTree

## Emblema Teleguiado no Fogo (plano 2026-12-09-fogo-no-sistema-comum): a Brasa é um tiro do ShotSystem, então
## `Traits.homing` a curva para o alvo, como os tiros dos outros tipos. Sem a trait, segue reta. A rajada do Fogo-fátuo
## (brasa do fantasma) também é um tiro reto e curva igual.
## Uso: godot --headless --path . --script res://tools/check_fire_homing.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _equip(ids: Array[String]) -> void:
	var data: Dictionary = root.get_node("SaveGame").call("data")
	data["ptraitOwn"] = {}
	data["ptraitSel"] = {}
	Traits.slots_override = maxi(1, ids.size())
	for i in ids.size():
		Traits.grant(data, 4, ids[i])
		Traits.equip(data, 4, i, ids[i])
	_scene.get_node("Charmander").call("_apply_species")


## Lança a Brasa do jogador mirando 0 rad com um inimigo parado abaixo da linha e devolve o seno do rumo do tiro depois de
## `frames` passos (0 = reto; > 0 = curvou para o alvo).
func _bend(frames: int) -> float:
	var player: Node2D = _scene.get_node("Charmander")
	var horde: Node = _scene.get_node("Horda")
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	shots.set("count", 0)
	var h := int(horde.call("spawn", int(horde.call("species_index", 19)), player.global_position + Vector2(220, 110)))
	horde.call("stun_for", int(horde.call("index_of", h)), 60.0)
	horde.get("grid").call("rebuild", horde.get("pos"), int(horde.get("count")))
	player.set("aim", 0.0)
	var ember: Dictionary = player.get_node("MoveBag").call("get_move", "ember")
	player.get("caster").call("spawn_generic", ember)
	if int(shots.call("alive")) != 1:
		_fail = "a Brasa não saiu pelo ShotSystem (%d tiros)" % int(shots.call("alive"))
		return 0.0
	for k in frames:
		shots.call("_physics_process", 1.0 / 60.0)
	var v: Vector2 = (shots.get("vel") as PackedVector2Array)[0]
	horde.call("hurt", int(horde.call("index_of", h)), 1.0e12, "teste")
	return v.normalized().y


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node2D = _scene.get_node("Charmander")
	player.set("aim_mouse", false)
	player.set("dev_god", true)
	_scene.get_node("RunDirector").set("state", "stress")
	var phase := _scene.get_node_or_null("FaseFacil")
	if phase:
		phase.free()
	(player.get_node("MoveBag").get("moves") as Array).clear()
	player.get_node("MoveBag").call("try_add", "ember")
	_equip([])
	var straight := _bend(20)
	if _fail == "" and absf(straight) > 0.001:
		_fail = "sem Teleguiado a Brasa curvou (rumo %.3f)" % straight
	_equip(["homing:4"])
	if _fail == "" and Traits.homing <= 0.0:
		_fail = "a trait não ligou o Teleguiado"
	var bent := _bend(20)
	if _fail == "" and bent < 0.1:
		_fail = "com Teleguiado a Brasa não curvou para o alvo (rumo %.3f)" % bent
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	var wisp_shot := {"id": "will-o-wisp#ember", "type": "fire", "kind": "projectile", "palette": "wisp"}
	if _fail == "" and float(shots.call("_homing_of", wisp_shot)) <= 0.0:
		_fail = "a brasa do Fogo-fátuo não curva com o Teleguiado"
	_equip([])
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("FIRE_HOMING_OK")
		quit()
	_done = true
