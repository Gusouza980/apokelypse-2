extends SceneTree

## Visual dos golpes de Dragão (plano 2026-12-06-golpes-dragao, T6): o que dá para conferir sem olho. Shaders novos carregam
## (a compilação no GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos novos no
## FireFx, looks novos no ShotSystem (com a escama acesa da Muda completa), marca da Ferida na horda e no nó, número violeta
## só para golpe de Dragão acima de ×1,15, camadas vivas de Dragão no AreaSystem (brasas, meteoro, fenda, aura do Enfado, Muda
## e cansaço), tetos por quadro e todos os efeitos de dragon_fx.gd sem erro.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dragao_t6.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const DragonFx := preload("res://scripts/dragon_fx.gd")

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _boss: Node2D


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_moves = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	return _done


func _physics_process(_delta: float) -> bool:
	if _scene == null or _done:
		return false
	_tick += 1
	if _tick < 5:
		return false
	if _tick == 5:
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_static_checks()
		_all_fx()
		_shots()
		_num_checks()
		_clear()
		# Feridos na horda e um nó (chefe) ferido.
		for n in 4:
			var h := _put(Vector2(-200 + n * 60, 200))
			_combat.call("wound_apply", h)
		_boss = _make_boss()
		_boss.set("wound_left", 4.0)
		# Camadas vivas: brasa, meteoro (com alvo), fenda, Enfado, Muda e cansaço.
		for k in 3:
			_put(Vector2(120 + k * 10, -40))
		_area().call("ember", _move("dragon-breath"), Vector2(60, 60), 10.0)
		_area().call("cast", _move("draco-meteor"), _player, 10.0, Color.MEDIUM_PURPLE)
		_area().call("cast", _move("spacial-rend"), _player, 10.0, Color.MEDIUM_PURPLE)
		_area().call("cast", _move("outrage"), _player, 10.0, Color.MEDIUM_PURPLE)
		_player.set("shed_n", 2)
		_player.set("shed_t", 2.5)
		_player.set("tire_t", 3.0)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	if _tick == 20:
		var air: Variant = _area().get("_live_dragon_air")
		var ground: Variant = _area().get("_live_dragon_ground")
		_check(air != null and int((air as Object).get("shown")) >= 5, "camada viva de Dragão no ar com menos de 5 peças")
		_check(ground != null and int((ground as Object).get("shown")) >= 1, "alvo do meteoro não desenhado")
		if air != null:
			var buf: PackedFloat32Array = (air as Object).get("buf")
			var seen := {}
			for k in int((air as Object).get("shown")):
				seen[int(buf[k * 12 + 11])] = true
			for m in [60, 61, 63, 64, 65, 66]:
				_check(seen.has(m), "peça viva de Dragão sem o modo %d" % m)
	if _tick == 60:
		_wound_checks()
		_cap_checks()
	if _tick == 80:
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("DRAGAO_T6_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in ["res://shaders/fx_dragon_type.gdshader", "res://shaders/shot_blob.gdshader", "res://shaders/fx_glow.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/dragon_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("dr_col") and inc.code.contains("dr_scale"), "dragon_common.gdshaderinc não carrega")
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.DR_WOUND, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k in range(Fx.DR_BEAM, Fx.DR_WOUND + 1):
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == "res://shaders/fx_dragon_type.gdshader", "efeito %d fora das camadas de Dragão" % k)
	_check(Fx.MODE_OF[Fx.DR_HIT] == 30.0 and Fx.MODE_OF[Fx.DR_WOUND] == 50.0 and Fx.MODE_OF[Fx.DR_CRATER] == 40.0, "modos do acerto, da Ferida e da cratera")
	_check(Fx.LAYER_OF[Fx.DR_WOUND] != Fx.LAYER_OF[Fx.DR_BEAM] and Fx.LAYER_OF[Fx.DR_HIT] != Fx.LAYER_OF[Fx.DR_BEAM],
		"Ferida e acertos precisam de camada própria")
	_check(Fx.LAYER_Z[Fx.LAYER_OF[Fx.DR_CRATER]] < 0, "cratera do Meteoro fora do chão")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	for id: String in ["dragon-pulse", "scale-shot", "dragon-darts"]:
		_check(int(look.get(id, 0)) >= 56, "sem look próprio: " + id)
	_check((consts["LOOK_MUL"] as Array).size() >= 60, "LOOK_MUL sem os looks 56 a 59")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	var t := self as SceneTree
	DragonFx.rage_beam(t, o, o + Vector2(100, 0), 0.0, 200.0, 34.0, false)
	DragonFx.rage_beam(t, o, o + Vector2(100, 0), 0.0, 200.0, 34.0, true)
	DragonFx.fork(t, o, o + Vector2(40, 50))
	DragonFx.ember_pop(t, o, 40.0)
	DragonFx.breath_mouth(t, o, 96.0, 0.9, 0.0)
	DragonFx.ember_born(t, o)
	DragonFx.claw(t, o, 0.0, 63.0, 1.1, false)
	DragonFx.claw(t, o, 0.0, 63.0, 1.1, true)
	DragonFx.pounce(t, o, o + Vector2(90, 0), true)
	DragonFx.tail(t, o, PI, 65.0, 1.5, false)
	DragonFx.tail(t, o, 0.0, 65.0, 1.5, true)
	DragonFx.outrage_hit(t, o, 62.0, 0.0, 0.0, false)
	DragonFx.outrage_hit(t, o, 62.0, 1.0, 1.0, true)
	DragonFx.cresc(t, o, 3)
	DragonFx.roar(t, o, 90.0)
	DragonFx.soul(t, o)
	DragonFx.meteor_land(t, o, 68.0, false)
	DragonFx.meteor_land(t, o, 85.0, true)
	DragonFx.shard(t, o, o + Vector2(80, 0), 0.2)
	DragonFx.shard_hit(t, o, 0.0)
	DragonFx.shard_hit(t, o, 32.0)
	DragonFx.dodge(t, o)
	DragonFx.rift_open(t, o, 0.5, 150.0)
	DragonFx.rift_close(t, o, 0.5, 150.0)
	DragonFx.rift_call(t, o, 0.5, 150.0)
	DragonFx.leap(t, o, o + Vector2(100, 20), true)
	DragonFx.dart_burst(t, o, 36.0)
	DragonFx.shed(t, o, 3)
	DragonFx.wound(t, o)
	for v in 5:
		DragonFx.hit(t, o, v)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var layers: Array = fx.get("_layers")
		var n := 0
		for li in range(Fx.LAYER_OF[Fx.DR_BEAM], Fx.LAYER_OF[Fx.DR_WOUND] + 1):
			n += int(layers[li].get("count"))
		_check(n >= 30, "efeitos de Dragão não entraram nas camadas: %d" % n)


func _shots() -> void:
	var script := load("res://scripts/shot_system.gd") as GDScript
	var shots: Node = script.call("of", self)
	shots.set("count", 0)
	var want := {"dragon-pulse": 56, "scale-shot": 57, "dragon-darts": 58}
	for id: String in want:
		shots.call("fire", _move(id), Vector2.ZERO, 0.0, 10.0, Color.MEDIUM_PURPLE, 0)
	# Escama evoluída com a Muda completa: look 59 (acesa) e fura.
	var evo := _move("scale-shot")
	(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", evo, evo["evo_mods"])
	_player.set("shed_n", 3)
	shots.set("owner_node", _player)
	shots.call("fire", evo, Vector2.ZERO, 0.0, 10.0, Color.MEDIUM_PURPLE, 0)
	shots.set("owner_node", null)
	var looks: PackedInt32Array = shots.get("look")
	var n := int(shots.get("count"))
	var seen := {}
	for i in n:
		seen[looks[i]] = true
	for id: String in want:
		_check(seen.has(int(want[id])), "tiro sem look próprio: %s" % id)
	# A escama acesa sai no pino (rajada): confere o protótipo guardado.
	var pins: Array = shots.get("_pin_proto")
	var lit := seen.has(59)
	for pr: Dictionary in pins:
		if int(pr["look"]) == 59:
			lit = true
	_check(lit, "escama com a Muda completa sem o look 59")
	shots.call("_sync_draw")
	shots.set("count", 0)
	_player.set("shed_n", 0)


func _num_checks() -> void:
	var rage := str(_moves["dragon-rage"]["name"])
	var claw := str(_moves["dragon-claw"]["name"])
	var ember := str(_moves["ember"]["name"]) if _moves.has("ember") else "Brasa"
	_check(not DragonFx.violet_num(claw, 0.0, 0.75), "número violeta com vida cheia")
	_check(not DragonFx.violet_num(claw, 0.15, 0.75), "número violeta abaixo de ×1,15 (Garra, 15% perdidos = ×1,11)")
	_check(DragonFx.violet_num(claw, 0.25, 0.75), "sem número violeta acima de ×1,15 (Garra, 25% perdidos = ×1,19)")
	_check(DragonFx.violet_num(rage, 0.15, 0.75), "Fúria (woundK 2) com 15% perdidos (×1,225) sem número violeta")
	_check(not DragonFx.violet_num(ember, 0.9, 0.75), "golpe de outro tipo com número violeta")


func _wound_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.DR_WOUND]]
	var count := int(layer.get("count"))
	var mode: PackedFloat32Array = layer.get("mode")
	var from: PackedVector2Array = layer.get("from")
	var horde_n := 0
	var boss_n := 0
	for i in count:
		if mode[i] == 50.0:
			if from[i].y > 150.0 and from[i].y < 200.0:
				horde_n += 1
			elif from[i].distance_to(_boss.global_position - Vector2(0, DragonFx.WOUND_LIFT)) < 2.0:
				boss_n += 1
	_check(horde_n >= 4, "Feridos da horda sem a marca: %d" % horde_n)
	_check(boss_n >= 1, "chefe Ferido sem a marca")


func _cap_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.DR_HIT]]
	var before := int(layer.get("count"))
	for k in 30:
		DragonFx.hit(self, Vector2(k * 10, 0), DragonFx.HIT_SCALE)
	_check(int(layer.get("count")) - before <= DragonFx.HIT_PER_FRAME, "acertos de Dragão sem teto por quadro")
	var air: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.DR_FORK]]
	var b2 := int(air.get("count"))
	for k in 12:
		DragonFx.fork(self, Vector2.ZERO, Vector2(50, k))
	_check(int(air.get("count")) - b2 <= DragonFx.POP_PER_FRAME * 2, "ramos da Fúria sem teto por quadro")


func _make_boss() -> Node2D:
	var boss := Node2D.new()
	boss.set_script(load("res://scripts/wild_enemy.gd"))
	_scene.add_child(boss)
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info := {}
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	boss.call("setup", info)
	boss.global_position = Vector2(400, 300)
	boss.set_process(false)
	boss.set_physics_process(false)
	return boss


func _move(id: String) -> Dictionary:
	return (_moves[id] as Dictionary).duplicate(true)


func _area() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _clear() -> void:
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
