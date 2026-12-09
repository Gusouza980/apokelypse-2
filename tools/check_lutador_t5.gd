extends SceneTree

## Visual dos golpes de Lutador (plano 2026-12-06-golpes-lutador, T5): o que dá para conferir sem olho. Shaders novos
## carregam (a compilação no GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos
## novos no FireFx, looks novos no ShotSystem (Esfera, filha, bola, Corte Cruzado, onda, estilhaço), indicador do
## Vulnerável na horda e no nó com 1 a 8 acúmulos, marca de Agrupados, aura de defesa baixa do Combate Corpo a Corpo e
## todos os efeitos de fight_fx.gd sem erro.
## Uso: godot --headless --path . --script res://tools/check_lutador_t5.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const FightFx := preload("res://scripts/fight_fx.gd")

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _boss: Node2D
var _cc_t := 0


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
		for n in range(1, 9):
			var h := _put(Vector2(-300 + n * 60, 200))
			_combat.call("vuln_apply", h, n)
		var g := _put(Vector2(0, -200))
		_combat.call("group_mark", g, 5.0)
		_boss = _make_boss()
		_combat.call("vuln_apply", int(_combat.call("ref_of", _boss)), 5)
		_boss.set("group_t", 5.0)
		var cc := _move("close-combat")
		_area().call("cast", cc, _player, 10.0, Color.RED)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	var aura := _player.get_node_or_null("RushAura")
	if _tick == 30:
		_check(aura != null, "Combate Corpo a Corpo não criou a aura de defesa baixa")
		if aura:
			_check((aura.get_child(0) as CanvasItem).visible, "aura de defesa baixa escondida com a defesa baixa")
	if _tick == 60:
		_status_checks()
	if _tick == 5 + 180:
		_check(aura != null and not (aura.get_child(0) as CanvasItem).visible, "aura de defesa baixa ainda à vista sem rush_t")
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("LUTADOR_T5_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in ["res://shaders/fx_fight.gdshader", "res://shaders/shot_blob.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/fight_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("ft_fist"), "fight_common.gdshaderinc não carrega")
	var kinds := [Fx.FT_CHOP, Fx.FT_PUNCH, Fx.FT_BRICK, Fx.FT_KICK, Fx.FT_AXE, Fx.FT_PRESS, Fx.FT_SUCK, Fx.FT_BURST,
		Fx.FT_DASH, Fx.FT_FISTS, Fx.FT_LAST, Fx.FT_CHARGE, Fx.FT_BOOM, Fx.FT_FEED, Fx.FT_CROSS, Fx.FT_SIPHON, Fx.FT_STAR,
		Fx.FT_SHOCK, Fx.FT_CRACK, Fx.FT_RIFT, Fx.FT_TWIN_WARN, Fx.FT_VULN, Fx.FT_GROUP]
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.FT_GROUP, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k: int in kinds:
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == "res://shaders/fx_fight.gdshader", "efeito %d fora das camadas de Lutador" % k)
	_check(Fx.MODE_OF[Fx.FT_VULN] == 40.0 and Fx.MODE_OF[Fx.FT_GROUP] == 41.0, "modos do Vulnerável/Agrupados")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	for id: String in ["aura-sphere", "focus-blast", "karate-chop#xchop", "brick-break#wave", "dynamic-punch#shard"]:
		_check(int(look.get(id, 0)) >= 44, "sem look próprio: " + id)
	_check((consts["LOOK_MUL"] as Array).size() >= 50, "LOOK_MUL sem os looks 44 a 49")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	FightFx.chop(self, o, 0.0, 60.0, 0.75, 1)
	FightFx.cross(self, o, 0.0)
	FightFx.punch(self, o, 0.0, 44.0, false)
	FightFx.punch(self, o, 0.0, 57.0, true)
	FightFx.brick(self, o, 0.0, 70.0)
	FightFx.rift(self, o, 0.0, 160.0, 0.5, 1.0)
	for k in 6:
		FightFx.star(self, o, k)
	FightFx.spin_kick(self, o, 60.0, 0.3, 0.13)
	FightFx.spin_ring(self, o, 96.0)
	FightFx.axe_kick(self, o, 48.0)
	FightFx.vacuum_wave(self, o, 88.0)
	FightFx.vacuum_pull(self, o, 110.0, 0.35)
	FightFx.vacuum_burst(self, o, 88.0)
	FightFx.mach(self, o, o + Vector2(140, 0), 52.0, true)
	FightFx.barrage(self, o, 0.0, 90.0, 60.0, 0.25)
	FightFx.last_punch(self, o, 0.0, 90.0, 60.0)
	FightFx.focus_charge(self, o, 0.7)
	FightFx.focus_boom(self, o, 72.0)
	FightFx.siphon(self, o, o + Vector2(20, 0))
	FightFx.feed(self, o)
	FightFx.twin_warn(self, o, 75.0, 0.25)
	FightFx.twin_burst(self, o, 75.0)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var layers: Array = fx.get("_layers")
		var n := 0
		for li in range(44, 48):
			n += int(layers[li].get("count"))
		_check(n >= 30, "efeitos de Lutador não entraram nas camadas: %d" % n)


func _shots() -> void:
	var script := load("res://scripts/shot_system.gd") as GDScript
	var shots: Node = script.call("of", self)
	shots.set("count", 0)
	var aura := _move("aura-sphere")
	shots.call("fire", aura, Vector2(0, 0), 0.0, 17.0, Color.RED, 0)
	_check(int(shots.get("count")) == 1 and (shots.get("look") as PackedInt32Array)[0] == 44, "Esfera de Aura sem o look 44")
	# Filha: o desenho troca para 45 pela bandeira.
	var flags: PackedInt32Array = shots.get("flags")
	flags[0] |= int(script.get_script_constant_map()["FLAG_WAVECHILD"])
	shots.set("flags", flags)
	shots.call("_sync_draw")
	var buf: PackedFloat32Array = shots.get("_buffer")
	_check(int(buf[15]) == 45, "esfera filha sem o look 45: %s" % buf[15])
	shots.set("count", 0)
	shots.call("dart", _derived("karate-chop", "#xchop"), Vector2.ZERO, 0.0, 5.0, 9.0, Color.RED)
	shots.call("dart", _derived("brick-break", "#wave"), Vector2.ZERO, 0.0, 5.0, 16.0, Color.RED)
	shots.call("dart", _derived("dynamic-punch", "#shard"), Vector2.ZERO, 0.0, 5.0, 6.0, Color.RED)
	var looks: PackedInt32Array = shots.get("look")
	_check(looks[0] == 47 and looks[1] == 48 and looks[2] == 49, "looks dos tiros derivados: %s %s %s" % [looks[0], looks[1], looks[2]])
	shots.set("count", 0)


func _status_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.FT_VULN]]
	var count := int(layer.get("count"))
	var mode: PackedFloat32Array = layer.get("mode")
	var extra: PackedFloat32Array = layer.get("extra")
	var seen := {}
	var group := 0
	for i in count:
		if mode[i] == 40.0:
			seen[int(extra[i])] = true
		elif mode[i] == 41.0:
			group += 1
	for n in range(1, 9):
		_check(seen.has(n), "Vulnerável com %d acúmulos sem indicador" % n)
	_check(group >= 2, "Agrupados sem marca na horda e no nó: %d" % group)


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


func _derived(id: String, tag: String) -> Dictionary:
	var m := _move(id)
	m["id"] = id + tag
	m["kind"] = "projectile"
	return m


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
