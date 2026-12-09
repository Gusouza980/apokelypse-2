extends SceneTree

## Visual dos golpes de Pedra (plano 2026-12-06-golpes-pedra, T5): o que dá para conferir sem olho. Shaders novos carregam
## (a compilação no GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos novos no
## FireFx, looks novos no ShotSystem, indicador do Fragmentado na horda e no nó com 1 a 6 acúmulos (e as pedras cravadas),
## estouro das Astilhas desenhado (com teto por quadro), camadas vivas de Pedra no AreaSystem e todos os efeitos de
## rock_fx.gd sem erro.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_pedra_t5.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const RockFx := preload("res://scripts/rock_fx.gd")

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
		_clear()
		# Fragmentado 1..6 (6 posto direto: com 6 e poço o estado estoura) e pedras cravadas 1..4.
		for n in range(1, 7):
			var h := _put(Vector2(-300 + n * 60, 200))
			var i := int(_horde.call("index_of", h))
			var sh: PackedInt32Array = _horde.get("shat")
			sh[i] = n
			_horde.set("shat", sh)
			var sl: PackedFloat32Array = _horde.get("shat_left")
			sl[i] = 5.0
			_horde.set("shat_left", sl)
			if n <= 4:
				_combat.call("stick_add", h, n, 4)
		_boss = _make_boss()
		_boss.set("shat", 4)
		_boss.set("_shat_left", 5.0)
		_boss.set("stuck", 2)
		# Camadas vivas: pedras furtivas, rochas em órbita, Deslize caindo e carga da Detonação.
		_area().call("cast", _move("stealth-rock"), _player, 10.0, Color.GRAY)
		_area().call("cast", _move("ancient-power"), _player, 10.0, Color.GRAY)
		_area().call("cast", _move("rock-slide"), _player, 10.0, Color.GRAY)
		_area().call("cast", _move("rock-wrecker"), _player, 10.0, Color.GRAY)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	if _tick == 20:
		var air: Variant = _area().get("_live_rock_air")
		var ground: Variant = _area().get("_live_rock_ground")
		_check(air != null and int((air as Object).get("shown")) >= 4, "camada viva de Pedra no ar vazia")
		_check(ground != null and int((ground as Object).get("shown")) >= 1, "sombra do Deslize não desenhada")
	if _tick == 60:
		_status_checks()
		_shatter_checks()
	if _tick == 80:
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("PEDRA_T5_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in ["res://shaders/fx_rock_type.gdshader", "res://shaders/shot_blob.gdshader", "res://shaders/fx_rock.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/rock_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("rk_rock") and inc.code.contains("rk_diamond"), "rock_common.gdshaderinc não carrega")
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.RK_SHAT, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k in range(Fx.RK_BURST, Fx.RK_SHAT + 1):
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == "res://shaders/fx_rock_type.gdshader", "efeito %d fora das camadas de Pedra" % k)
	_check(Fx.MODE_OF[Fx.RK_SHATTER] == 40.0 and Fx.MODE_OF[Fx.RK_SHAT] == 50.0, "modos do estouro e do Fragmentado")
	_check(Fx.LAYER_OF[Fx.RK_SHAT] != Fx.LAYER_OF[Fx.RK_BURST] and Fx.LAYER_OF[Fx.RK_SHATTER] != Fx.LAYER_OF[Fx.RK_BURST],
		"Fragmentado e estouros precisam de camada própria")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	for id: String in ["rock-throw", "rock-blast", "rollout", "power-gem", "ancient-power#fling"]:
		_check(int(look.get(id, 0)) >= 50, "sem look próprio: " + id)
	_check((consts["LOOK_MUL"] as Array).size() >= 56, "LOOK_MUL sem os looks 50 a 55")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	var t := self as SceneTree
	for k in 4:
		RockFx.chip(t, o, k)
	RockFx.impact(t, o, 9.0, 0.5)
	RockFx.slide_land(t, o, 50.0)
	RockFx.rubble(t, o, 45.0, 3.0)
	RockFx.crack(t, o, 50.0)
	RockFx.tomb(t, o, 56.0, 0.9)
	RockFx.cage_pillar(t, o, 1.2)
	RockFx.cage_pop(t, o + Vector2(30, 0), o, 38.0)
	RockFx.edge(t, o, 0.0, 34.0, 0)
	RockFx.edge(t, o, 0.0, 34.0, 1)
	RockFx.edge(t, o, 0.4, 34.0, 2)
	RockFx.wreck_boom(t, o, 90.0, false)
	RockFx.wreck_boom(t, o, 72.0, true)
	RockFx.gem_ring(t, o, 80.0)
	RockFx.gem_touch(t, o)
	RockFx.stone_pop(t, o, 54.0, true)
	RockFx.stone_pop(t, o, 54.0, false)
	RockFx.field_split(t, o)
	RockFx.detonate(t, o)
	RockFx.eat(t, o, o + Vector2(40, 0))
	RockFx.stick_pop(t, o, 40.0)
	RockFx.rip(t, o, 3)
	RockFx.roll_burst(t, o, 80.0)
	RockFx.status(t, o, 3, 2, 0.62)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var layers: Array = fx.get("_layers")
		var n := 0
		for li in range(48, 52):
			n += int(layers[li].get("count"))
		_check(n >= 30, "efeitos de Pedra não entraram nas camadas: %d" % n)


func _shots() -> void:
	var script := load("res://scripts/shot_system.gd") as GDScript
	var shots: Node = script.call("of", self)
	shots.set("count", 0)
	var want := {"rock-throw": 50, "rock-blast": 52, "rollout": 53, "power-gem": 54}
	for id: String in want:
		shots.call("fire", _move(id), Vector2.ZERO, 0.0, 10.0, Color.GRAY, 0)
	var looks: PackedInt32Array = shots.get("look")
	var n := int(shots.get("count"))
	var seen := {}
	for i in n:
		seen[looks[i]] = true
	for id: String in want:
		_check(seen.has(int(want[id])), "tiro sem look próprio: %s" % id)
	# A lasca (raio pequeno) vira o look 51 no desenho.
	var radius: PackedFloat32Array = shots.get("radius")
	if n > 0:
		for i in n:
			if looks[i] == 50:
				radius[i] = 4.0
		shots.set("radius", radius)
		shots.call("_sync_draw")
		var buf: PackedFloat32Array = shots.get("_buffer")
		var got51 := false
		for i in n:
			if int(buf[i * 16 + 15]) == 51:
				got51 = true
		_check(got51, "lasca da Pedra Afiada sem o look 51")
	shots.set("count", 0)


func _status_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.RK_SHAT]]
	var count := int(layer.get("count"))
	var mode: PackedFloat32Array = layer.get("mode")
	var extra: PackedFloat32Array = layer.get("extra")
	var seen := {}
	var stuck_seen := {}
	for i in count:
		if mode[i] == 50.0:
			var v := int(extra[i] + 0.5)
			seen[v % 10] = true
			stuck_seen[v / 10] = true
	for n in range(1, 7):
		_check(seen.has(n), "Fragmentado com %d acúmulos sem indicador" % n)
	for n in range(1, 5):
		_check(stuck_seen.has(n), "%d pedras cravadas sem marca" % n)


func _shatter_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.RK_SHATTER]]
	var before := int(layer.get("count"))
	# Estouro de verdade na horda: poço e 6 acúmulos.
	var h := _put(Vector2(0, -200))
	_put(Vector2(20, -200))
	var i := int(_horde.call("index_of", h))
	_combat.call("shatter_apply", h, 1)
	_horde.call("hurt", i, 50.0, "teste")
	_combat.call("shatter_apply", h, 5)
	var after := int(layer.get("count"))
	_check(after > before, "estouro das Astilhas sem desenho")
	# Teto por quadro: muitos estouros no mesmo tique não passam de SHATTER_PER_FRAME.
	for k in 20:
		RockFx.shatter(self, Vector2(k * 10, 0), 0)
	_check(int(layer.get("count")) - after <= RockFx.SHATTER_PER_FRAME, "estouros das Astilhas sem teto por quadro")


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
