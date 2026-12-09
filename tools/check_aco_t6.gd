extends SceneTree

## Visual dos golpes de Aço (plano 2026-12-07-golpes-aco, T6): o que dá para conferir sem olho. Shaders novos carregam (a compilação
## no GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos novos no FireFx, looks novos no
## ShotSystem (espelho e bomba), marca do Ímã e da Armadura rota na horda e no nó, camadas vivas de Aço no AreaSystem (punho caindo e
## mira, estrepe armado, trilho, canteiro, bomba grudada), a aura dos potenciadores no jogador, tetos por quadro e todos os efeitos
## de steel_fx.gd sem erro.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_aco_t6.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const SteelFx := preload("res://scripts/steel_fx.gd")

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
		(_player.get_node("MoveBag").get("buffs") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_static_checks()
		_all_fx()
		_shots()
		_clear()
		# Ímã e Armadura rota na horda (Ímã 1 a 4; Armadura rota 0, 0, 2, 6) e um nó (chefe) com os dois.
		for n in 4:
			var h := _put(Vector2(-200 + n * 60, 200))
			_combat.call("magnet_apply", h, n + 1)
			if n >= 2:
				_combat.call("break_apply", h, 2 if n == 2 else 6)
		_boss = _make_boss()
		_boss.call("magnet_add", 2)
		_boss.call("brk_add", 3)
		# Camadas vivas: punho (com mira), estrepes, trilho, bomba grudada e canteiro.
		for k in 3:
			_put(Vector2(120 + k * 10, -40))
		_area().call("cast", _move("meteor-mash"), _player, 10.0, Color.STEEL_BLUE)
		_area().call("cast", _move("steel-spikes", true), _player, 10.0, Color.STEEL_BLUE)
		_area().call("cast", _move("flash-cannon", true), _player, 10.0, Color.STEEL_BLUE)
		_area().call("stick_bomb", _move("magnet-bomb", true), Vector2(-300, -300), 10.0, 60.0)
		var kinds: PackedInt32Array = _area().get("kind")
		for i in int(_area().get("count")):
			if kinds[i] == 6: ## MINE
				_area().call("_bed_add", i)
				break
		# Potenciadores: aura no jogador.
		for k in 3:
			(_player.get("buffs") as RefCounted).call("cast", _move("iron-defense"))
		SteelFx.cast(_player, false)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	if _tick == 12:
		var air: Variant = _area().get("_live_steel_air")
		var ground: Variant = _area().get("_live_steel_ground")
		_check(air != null and int((air as Object).get("shown")) >= 2, "punho caindo ou bomba grudada não desenhados")
		_check(ground != null and int((ground as Object).get("shown")) >= 4, "camada viva de Aço no chão com menos de 4 peças")
		for pair: Array in [[air, [60, 65]], [ground, [61, 62, 63, 64]]]:
			if pair[0] == null:
				continue
			var buf: PackedFloat32Array = (pair[0] as Object).get("buf")
			var seen := {}
			for k in int((pair[0] as Object).get("shown")):
				seen[int(buf[k * 12 + 11])] = true
			for m: int in pair[1]:
				_check(seen.has(m), "peça viva de Aço sem o modo %d" % m)
		var aura: Node = _player.get_node_or_null("SteelAura")
		_check(aura != null, "a Defesa de Ferro não criou a aura no jogador")
		if aura:
			var shown := 0
			for c in aura.get_children():
				if c is MultiMeshInstance2D and (c as MultiMeshInstance2D).visible:
					shown += 1
			_check(shown == 2, "aura do Aço sem as passadas de trás e da frente: %d" % shown)
	if _tick == 60:
		_mark_checks()
		_cap_checks()
	if _tick == 80:
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ACO_T6_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in ["res://shaders/fx_steel_type.gdshader", "res://shaders/shot_blob.gdshader", "res://shaders/fx_glow.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/steel_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("st_gear") and inc.code.contains("st_chrome") and inc.code.contains("st_bomb"),
		"steel_common.gdshaderinc não carrega")
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.ST_MARK, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k in range(Fx.ST_CLAW, Fx.ST_MARK + 1):
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == "res://shaders/fx_steel_type.gdshader", "efeito %d fora das camadas de Aço" % k)
	_check(Fx.MODE_OF[Fx.ST_HIT] == 30.0 and Fx.MODE_OF[Fx.ST_MARK] == 50.0 and Fx.MODE_OF[Fx.ST_CRATER] == 40.0
		and Fx.MODE_OF[Fx.ST_CAST] == 12.0 and Fx.MODE_OF[Fx.ST_SHOCK_WARN] == 43.0, "modos do acerto, da marca, da cratera e do lançamento")
	_check(Fx.LAYER_OF[Fx.ST_MARK] != Fx.LAYER_OF[Fx.ST_CLAW] and Fx.LAYER_OF[Fx.ST_HIT] != Fx.LAYER_OF[Fx.ST_CLAW]
		and Fx.LAYER_OF[Fx.ST_MARK] != Fx.LAYER_OF[Fx.ST_HIT], "marca e acertos precisam de camada própria")
	_check(Fx.LAYER_Z[Fx.LAYER_OF[Fx.ST_CRATER]] < 0 and Fx.LAYER_Z[Fx.LAYER_OF[Fx.ST_SHOCK]] < 0, "marcas de chão do Aço fora do chão")
	_check(Fx.FOLLOWS.has(Fx.ST_GYRO), "a Girobola não segue quem lançou")
	_check(Fx.LIGHT_STEEL == 12 and Fx.LIGHT_MAGNET == 13, "luzes do Aço fora de fx_glow (12 e 13)")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	_check(int(look.get("mirror-shot", 0)) == 65 and int(look.get("magnet-bomb", 0)) == 66, "Espelho e Bomba sem look próprio")
	_check((consts["LOOK_MUL"] as Array).size() >= 67, "LOOK_MUL sem os looks 65 e 66")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	var t := self as SceneTree
	SteelFx.claw(t, o, 0.3, 63.0, 1.0, false)
	SteelFx.claw(t, o, 0.3, 63.0, 1.1, true)
	SteelFx.punch(t, o, 0.0, 70.0, 1, false)
	SteelFx.punch(t, o, 0.0, 70.0, 3, true)
	SteelFx.stunned(t, o)
	SteelFx.cannon(t, o, o + Vector2(110, 0), 0.0, 220.0, 30.0, false)
	SteelFx.cannon(t, o, o + Vector2(120, 0), 0.0, 246.0, 37.0, true)
	SteelFx.meteor_land(t, o, 54.0, false)
	SteelFx.meteor_land(t, o, 59.0, true)
	SteelFx.crush(t, o, 80.0)
	SteelFx.gyro(t, o, 60.0, false, 0.25)
	SteelFx.gyro(t, o, 80.0, true, 0.25)
	SteelFx.spikes_pop(t, o, 44.0, true)
	SteelFx.spikes_pop(t, o, 44.0, false)
	SteelFx.dash(t, o, o + Vector2(120, 0), 34.0, false)
	SteelFx.dash(t, o, o + Vector2(120, 0), 34.0, true)
	SteelFx.slam(t, o, 70.0, 0.0)
	SteelFx.slam(t, o, 91.0, 1.0)
	SteelFx.shock_warn(t, o, 112.0, 0.25)
	SteelFx.shock(t, o, 112.0)
	SteelFx.shards(t, o, 36.0)
	SteelFx.bomb_boom(t, o, 48.0, false)
	SteelFx.bomb_boom(t, o, 60.0, true)
	SteelFx.magnet_pop(t, o)
	SteelFx.status(t, o, 4, 6)
	for v in 4:
		SteelFx.hit(t, o, v)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var layers: Array = fx.get("_layers")
		var n := 0
		for li in range(Fx.LAYER_OF[Fx.ST_CLAW], Fx.LAYER_OF[Fx.ST_MARK] + 1):
			n += int(layers[li].get("count"))
		_check(n >= 30, "efeitos de Aço não entraram nas camadas: %d" % n)


func _shots() -> void:
	var script := load("res://scripts/shot_system.gd") as GDScript
	var shots: Node = script.call("of", self)
	shots.set("count", 0)
	for id: String in ["mirror-shot", "magnet-bomb"]:
		shots.call("fire", _move(id), Vector2.ZERO, 0.0, 10.0, Color.STEEL_BLUE, 0)
	var looks: PackedInt32Array = shots.get("look")
	var seen := {}
	for i in int(shots.get("count")):
		seen[looks[i]] = true
	for lk in [65, 66]:
		_check(seen.has(lk), "tiro de Aço sem o look %d" % lk)
	shots.call("_sync_draw")
	shots.set("count", 0)


func _mark_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.ST_MARK]]
	var count := int(layer.get("count"))
	var mode: PackedFloat32Array = layer.get("mode")
	var from: PackedVector2Array = layer.get("from")
	var extra: PackedFloat32Array = layer.get("extra")
	var horde_n := 0
	var boss_n := 0
	var seen := {}
	for i in count:
		if mode[i] == 50.0:
			if from[i].y > 150.0 and from[i].y < 200.0:
				horde_n += 1
				seen[int(extra[i])] = true
			elif from[i].distance_to(_boss.global_position - Vector2(0, SteelFx.MARK_LIFT)) < 2.0:
				boss_n += 1
				_check(int(extra[i]) == 32, "marca do nó sem Ímã 2 e Armadura rota 3: %d" % int(extra[i]))
	_check(horde_n >= 4, "inimigos com Ímã sem a marca: %d" % horde_n)
	for want in [1, 2, 23, 64]:
		_check(seen.has(want), "a marca não leva Ímã + 10 × Armadura rota (%d): %s" % [want, str(seen.keys())])
	_check(boss_n >= 1, "chefe com Ímã sem a marca")


func _cap_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.ST_HIT]]
	var before := int(layer.get("count"))
	for k in 30:
		SteelFx.hit(self, Vector2(k * 10, 0), SteelFx.HIT_SPARK)
	_check(int(layer.get("count")) - before <= SteelFx.HIT_PER_FRAME, "acertos de Aço sem teto por quadro")
	var b2 := int(layer.get("count"))
	SteelFx._hits = 0
	for k in 12:
		SteelFx.magnet_pop(self, Vector2(k * 5, 0))
	_check(int(layer.get("count")) - b2 <= SteelFx.POP_PER_FRAME, "Ímãs que pegam sem teto por quadro")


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


func _move(id: String, evolved := false) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	if evolved:
		(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
		m["evolved"] = true
	return m


func _area() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _clear() -> void:
	_player.global_position = Vector2.ZERO
	_horde.call("clear")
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
	var spd: PackedFloat64Array = _horde.get("speed")
	spd[i] = 0.0
	_horde.set("speed", spd)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
