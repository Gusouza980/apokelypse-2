extends SceneTree

## Visual dos golpes de Terra (plano 2026-12-05-golpes-terra, T5): o terreno é desenhado num único MultiMesh, um quad
## por terreno; o Ancorado aparece nos pés (e cede à Cegueira, de prioridade maior); o Cavar esconde o corpo e a sombra
## enquanto `hide_t` > 0; o número de dano sai marrom só quando o Ancorado multiplica o acerto de Terra acima de ×1,15.
## Uso: godot --headless --path . --script res://tools/check_root_t5.gd

const BIG := 100000.0

var _fail := ""
var _started := false
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _terrain: RefCounted
var _area: Node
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
	_terrain = _combat.get("terrain")
	_player.set("dev_god", true)
	_player.set("aim_mouse", false)
	(_player.get_node("MoveBag").get("moves") as Array).clear()
	_scene.get_node("FaseFacil").queue_free()
	_scene.get_node("RunDirector").set("state", "stress")
	_area = (load("res://scripts/area_system.gd") as GDScript).call("of", self)
	await _terrain_batch()
	await _root_mark()
	await _dig_hides()
	await _brown_number()
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("ROOT_T5_OK")
		quit()
	_done = true


## Cinco terrenos (lama, rocha, areia que desaba, duas estacas): um nó de desenho, um MultiMesh, um quad por terreno.
func _terrain_batch() -> void:
	_terrain.call("reset")
	var o := _player.global_position
	_terrain.call("add", o + Vector2(-120, 0), 30.0, 3.0, 1, 0.0, 1.0, -1, "t", 0)
	_terrain.call("add", o + Vector2(-40, 0), 30.0, 3.0, 1, 0.0, 0.0, -1, "t", 1)
	_terrain.call("add", o + Vector2(60, 0), 60.0, 3.0, 1, 0.2, 1.0, -1, "t", 2, -1.0, 0, 0.4, 2.0)
	_terrain.call("add", o + Vector2(0, 80), 23.0, 3.0, 1, 0.0, 0.0, -1, "t", 1, -1.0, 1)
	_terrain.call("add", o + Vector2(40, 80), 23.0, 3.0, 1, 0.0, 0.0, -1, "t", 1, -1.0, 1)
	await _wait(3)
	var fx: Node = (load("res://scripts/terrain_fx.gd") as GDScript).get("_inst")
	_check(fx != null and fx.is_inside_tree(), "o TerrainFx nasce com o primeiro terreno")
	if fx == null:
		return
	var layers := 0
	var mm: MultiMesh = null
	for c in fx.get_children():
		if c is MultiMeshInstance2D:
			layers += 1
			mm = (c as MultiMeshInstance2D).multimesh
	_check(layers == 1, "uma camada só: %d" % layers)
	_check(int(fx.call("drawn")) == 5 and mm != null and mm.visible_instance_count == 5, "um quad por terreno: %d" % int(fx.call("drawn")))
	_terrain.call("reset")
	await _wait(2)
	_check(int(fx.call("drawn")) == 0 and mm.visible_instance_count == 0, "sem terreno, nada desenhado")


## Ancorado nos pés de um inimigo da horda; com Cegueira, a Cegueira (prioridade maior) aparece no lugar.
func _root_mark() -> void:
	_clear()
	var fx := _fx()
	var a := _put(Vector2(120, 0))
	_combat.call("anchor", a, 4)
	var root_layer := _layer_of("GR_ROOT")
	var blind_layer := _layer_of("FL_BLIND")
	var seen := 0
	for k in 40:
		await _wait(1)
		seen = maxi(seen, _layer_count(fx, root_layer))
	_check(seen >= 1, "o Ancorado aparece nos pés: %d" % seen)
	_clear()
	await _wait(40)
	var b := _put(Vector2(120, 0))
	_combat.call("anchor", b, 4)
	_combat.call("blind", b, 2)
	var roots := 0
	var blinds := 0
	for k in 40:
		await _wait(1)
		roots = maxi(roots, _layer_count(fx, root_layer))
		blinds = maxi(blinds, _layer_count(fx, blind_layer))
	_check(roots == 0 and blinds >= 1, "a Cegueira vem antes do Ancorado: raiz %d, cegueira %d" % [roots, blinds])
	_clear()


## Cavar: o corpo e a sombra somem enquanto `hide_t` > 0 e voltam na saída.
func _dig_hides() -> void:
	_clear()
	_player.global_position = Vector2.ZERO
	_put(Vector2(150, 30))
	_put(Vector2(160, 40))
	var sprite := _player.get_node("Sprite") as CanvasItem
	var shadow := _player.get_node("Shadow") as CanvasItem
	var m: Dictionary = (_moves["dig"] as Dictionary).duplicate(true)
	m["cat"] = ""
	_player.set("aim", 0.0)
	_area.call("cast", m, _player, 10.0, Color.WHITE)
	await _wait(2)
	_check(float(_player.get("hide_t")) > 0.0 and not sprite.visible and not shadow.visible, "sob a terra o corpo some")
	await _wait(25)
	_check(float(_player.get("hide_t")) == 0.0 and sprite.visible and shadow.visible, "na saída o corpo volta")
	_player.global_position = Vector2.ZERO


## Número marrom: Clava de Osso (k = 1) em quem tem 6 acúmulos (×1,30) sai marrom; com 1 (×1,05), na cor de sempre.
func _brown_number() -> void:
	_clear()
	var dn: GDScript = load("res://scripts/damage_numbers.gd")
	dn.set("enabled", true)
	var brown: Color = _combat.get_script().get_script_constant_map()["ROOT_NUM_COLOR"]
	var m: Dictionary = (_moves["bone-club"] as Dictionary).duplicate(true)
	var prof := int(_combat.call("profile", m))
	var a := _put(Vector2(300, 0))
	var b := _put(Vector2(-300, 0))
	_combat.call("anchor", a, 6)
	_combat.call("anchor", b, 1)
	var before := _browns(dn, brown)
	_combat.call("strike", a, 50.0, "Clava de Osso", prof)
	var after_a := _browns(dn, brown)
	_combat.call("strike", b, 50.0, "Clava de Osso", prof)
	var after_b := _browns(dn, brown)
	_check(after_a == before + 1, "×1,30 sai marrom: %d → %d" % [before, after_a])
	_check(after_b == after_a, "×1,05 não sai marrom")
	_check(not bool(_combat.get("root_hit_now")), "a marca do marrom é consumida")


func _browns(dn: GDScript, brown: Color) -> int:
	var inst: Object = dn.get("_instance")
	if inst == null:
		return 0
	var cols: PackedColorArray = inst.get("_color")
	var n := 0
	for i in int(inst.get("_count")):
		if cols[i].is_equal_approx(brown):
			n += 1
	return n


func _fx() -> Object:
	var F: GDScript = load("res://scripts/fire_fx.gd")
	F.call("spawn", self, int(F.get_script_constant_map()["GR_POP"]), Vector2(-9999, -9999), Vector2.ONE, 0.01)
	return F.get("_inst")


## Camada do FireFx onde o efeito `kind` é desenhado.
func _layer_of(kind: String) -> int:
	var c: Dictionary = (load("res://scripts/fire_fx.gd") as GDScript).get_script_constant_map()
	return int((c["LAYER_OF"] as Array)[int(c[kind])])


func _layer_count(fx: Object, layer: int) -> int:
	var layers: Array = fx.get("_layers")
	return int(layers[layer].get("count"))


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _wait(ticks: int) -> void:
	for k in ticks:
		await physics_frame


func _clear() -> void:
	_terrain.call("reset")
	var n := int(_horde.get("count"))
	for i in range(n - 1, -1, -1):
		_horde.call("hurt", i, 1.0e12, "teste")
	_horde.call("tick", 0.0)


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	var i := int(_horde.call("index_of", h))
	var hps: PackedFloat64Array = _horde.get("hp")
	var maxes: PackedFloat64Array = _horde.get("max_hp")
	hps[i] = BIG
	maxes[i] = BIG
	_horde.set("hp", hps)
	_horde.set("max_hp", maxes)
	_horde.call("stun_for", i, 600.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h
