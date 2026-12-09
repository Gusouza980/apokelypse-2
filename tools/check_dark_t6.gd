extends SceneTree

## Visual dos golpes de Sombrio (plano 2026-12-07-golpes-sombrio, T6): o que dá para conferir sem olho. Shaders novos carregam (a
## compilação no GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos novos no FireFx, looks novos
## no ShotSystem (Pulso, Soco Enganador, Rosnado e Ladrão), os golpes de área lançam o próprio desenho (e não mais a marca provisória),
## marca da Anticura e do Medo na horda e no nó, o tremor do assustado no HordeRender, a aura dos potenciadores no jogador, tetos por
## quadro e todos os efeitos de dark_fx.gd sem erro.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_dark_t6.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const DarkFx := preload("res://scripts/dark_fx.gd")
const DARK := "res://shaders/fx_dark_type.gdshader"

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _boss: Node2D
var _marks_before := 0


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
		_area_checks()
		_clear()
		# Anticura 1 a 4 e um assustado na horda; um chefe (nó) com Anticura.
		for n in 5:
			var h := _put(Vector2(-200 + n * 60, 200))
			if n < 4:
				_put_arr("curse", h, n + 1)
				_put_arr("curse_left", h, 30.0)
			else:
				_put_arr("fear_left", h, 30.0)
		_boss = _make_boss()
		_boss.set("curse", 3)
		_boss.set("_curse_left", 30.0)
		for k in 3:
			(_player.get("buffs") as RefCounted).call("cast", _move("nasty-plot"))
		DarkFx.cast(_player, false)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	if _tick == 12:
		var aura: Node = _player.get_node_or_null("DarkAura")
		_check(aura != null, "a Trama Maldosa não criou a aura no jogador")
		if aura:
			var shown := 0
			for c in aura.get_children():
				if c is MultiMeshInstance2D and (c as MultiMeshInstance2D).visible:
					shown += 1
			_check(shown == 2, "aura do Sombrio sem as passadas de trás e da frente: %d" % shown)
	if _tick == 60:
		_mark_checks()
		_cap_checks()
	if _tick == 80:
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("DARK_T6_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in [DARK, "res://shaders/shot_blob.gdshader", "res://shaders/fx_glow.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/dark_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("dk_jaw") and inc.code.contains("dk_eyes") and inc.code.contains("dk_fbm"),
		"dark_common.gdshaderinc não carrega")
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.DK_FEAR, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k in range(Fx.DK_BITE, Fx.DK_FEAR + 1):
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == DARK, "efeito %d fora das camadas de Sombrio" % k)
	_check(Fx.MODE_OF[Fx.DK_HIT] == 30.0 and Fx.MODE_OF[Fx.DK_CURSE] == 50.0 and Fx.MODE_OF[Fx.DK_FEAR] == 51.0
		and Fx.MODE_OF[Fx.DK_POOL] == 40.0 and Fx.MODE_OF[Fx.DK_SOUL] == 11.0, "modos do acerto, das marcas, da poça e da alma")
	_check(Fx.LAYER_OF[Fx.DK_CURSE] != Fx.LAYER_OF[Fx.DK_BITE] and Fx.LAYER_OF[Fx.DK_HIT] != Fx.LAYER_OF[Fx.DK_BITE]
		and Fx.LAYER_OF[Fx.DK_CURSE] != Fx.LAYER_OF[Fx.DK_HIT], "marcas e acertos precisam de camada própria")
	_check(Fx.LAYER_Z[Fx.LAYER_OF[Fx.DK_POOL]] < 0 and Fx.LAYER_Z[Fx.LAYER_OF[Fx.DK_CRACK]] < 0, "chão do Sombrio fora do chão")
	_check(Fx.FOLLOWS.has(Fx.DK_SHADE) and Fx.FOLLOWS.has(Fx.DK_POOL) and Fx.FOLLOWS.has(Fx.DK_SLASH), "Sombra e Talho não seguem quem lançou")
	_check(Fx.LIGHT_DARK == 14 and Fx.LIGHT_FEAR == 15, "luzes do Sombrio fora de fx_glow (14 e 15)")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	for pair: Array in [["dark-pulse", 67], ["sucker-punch", 68], ["snarl", 69], ["thief", 70]]:
		_check(int(look.get(pair[0], 0)) == pair[1], "%s sem o look %d" % pair)
	_check((consts["LOOK_MUL"] as Array).size() >= 71, "LOOK_MUL sem os looks 67 a 70")
	var rc := (load("res://scripts/horde_render.gd") as GDScript).get_script_constant_map()
	_check(rc.has("FEAR_SHAKE") and rc.has("FEAR_TINT"), "o assustado não treme no HordeRender")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	var t := self as SceneTree
	DarkFx.bite(t, o, 0.3, 58.0, false)
	DarkFx.bite(t, o, 0.3, 75.0, true)
	DarkFx.leap(t, o, 45.0, 0.2)
	DarkFx.leap_hit(t, o)
	DarkFx.pulse(t, o, false)
	DarkFx.pulse(t, o, true, 0.3)
	DarkFx.snarl(t, o, 0.0, 112.0, 1.0, false)
	DarkFx.snarl(t, o, 0.0, 112.0, 1.0, true)
	DarkFx.shade(t, o, 72.0, 0.55, false)
	DarkFx.shade(t, o, 97.0, 0.55, true)
	DarkFx.soul(t, o + Vector2(50, 0), o)
	DarkFx.slash(t, o, 62.0, 1.0, 0.3)
	DarkFx.xslash(t, o, 93.0)
	for v in 3:
		DarkFx.dash(t, o, o + Vector2(150, 0), 30.0, v)
	DarkFx.knock(t, o, 0.0, 60.0, false)
	DarkFx.knock(t, o, 0.0, 69.0, true)
	DarkFx.shield_break(t, o)
	DarkFx.payback(t, o, 90.0, 0.0)
	DarkFx.payback(t, o, 117.0, 1.0)
	DarkFx.steal_gem(t, o)
	DarkFx.scared(t, o)
	DarkFx.status(t, o, 8, o)
	DarkFx.fear(t, o, o + Vector2(10, 0))
	for v in 5:
		DarkFx.hit(t, o, v)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var n := 0
		for li in range(Fx.LAYER_OF[Fx.DK_BITE], Fx.LAYER_OF[Fx.DK_FEAR] + 1):
			n += int(_layer(li).get("count"))
		_check(n >= 35, "efeitos de Sombrio não entraram nas camadas: %d" % n)


func _shots() -> void:
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	shots.set("count", 0)
	for id: String in ["dark-pulse", "sucker-punch", "snarl", "thief"]:
		shots.call("fire", _move(id), Vector2.ZERO, 0.0, 10.0, Color.PURPLE, 0)
	var looks: PackedInt32Array = shots.get("look")
	var seen := {}
	for i in int(shots.get("count")):
		seen[looks[i]] = true
	for lk in [67, 68, 69, 70]:
		_check(seen.has(lk), "tiro de Sombrio sem o look %d" % lk)
	shots.call("_sync_draw")
	shots.set("count", 0)


## Cada golpe de área lança o desenho próprio (e não a marca provisória do AreaSystem).
func _area_checks() -> void:
	var a := _put(Vector2(40, 0))
	_put_arr("shield", a, 40.0)
	_put(Vector2(30, 30))
	var area := _area()
	var marks0 := int(area.get("mark_n"))
	var cases := [["bite", Fx.DK_BITE], ["knock-off", Fx.DK_KNOCK], ["night-shade", Fx.DK_POOL], ["night-slash", Fx.DK_SLASH],
		["payback", Fx.DK_PAYBACK], ["pursuit", Fx.DK_DASH]]
	for c: Array in cases:
		var before := _kind_count(c[1])
		_player.global_position = Vector2.ZERO
		_player.set("aim", 0.0)
		area.call("cast", _move(c[0]), _player, 10.0, Color.PURPLE)
		if c[0] == "night-slash":
			for k in 20:
				area.call("_physics_process", 1.0 / 60.0)
		_check(_kind_count(c[1]) > before, "%s não lançou o desenho próprio" % c[0])
	_check(int(area.get("mark_n")) == marks0, "golpe de Sombrio ainda usa a marca provisória do AreaSystem")
	_check(_mode_seen(Fx.DK_HIT, 2.0), "Derrubar sem o escudo arrancado")


func _mark_checks() -> void:
	var layer := _layer(Fx.LAYER_OF[Fx.DK_CURSE])
	var count := int(layer.get("count"))
	var mode: PackedFloat32Array = layer.get("mode")
	var from: PackedVector2Array = layer.get("from")
	var extra: PackedFloat32Array = layer.get("extra")
	var seen := {}
	var fear_n := 0
	var boss_n := 0
	for i in count:
		if mode[i] == 50.0:
			if from[i].y > 150.0 and from[i].y < 200.0:
				seen[int(extra[i])] = true
			elif from[i].distance_to(_boss.global_position - Vector2(0, DarkFx.CURSE_LIFT)) < 2.0:
				boss_n += 1
				_check(int(extra[i]) == 3, "marca do nó sem Anticura 3: %d" % int(extra[i]))
		elif mode[i] == 51.0 and from[i].y > 150.0:
			fear_n += 1
	for want in [1, 2, 3, 4]:
		_check(seen.has(want), "a marca não leva os acúmulos de Anticura (%d): %s" % [want, str(seen.keys())])
	_check(fear_n >= 1, "inimigo com Medo sem a marca")
	_check(boss_n >= 1, "chefe com Anticura sem a marca")


func _cap_checks() -> void:
	var layer := _layer(Fx.LAYER_OF[Fx.DK_HIT])
	var before := int(layer.get("count"))
	for k in 30:
		DarkFx.hit(self, Vector2(k * 10, 0), DarkFx.HIT_SHADOW)
	_check(int(layer.get("count")) - before <= DarkFx.HIT_PER_FRAME, "acertos de Sombrio sem teto por quadro")
	var b2 := int(layer.get("count"))
	for k in 12:
		DarkFx.scared(self, Vector2(k * 5, 0))
	_check(int(layer.get("count")) - b2 <= DarkFx.POP_PER_FRAME, "sustos sem teto por quadro")


func _layer(li: int) -> Object:
	return (Fx._inst.get("_layers") as Array)[li]


func _kind_count(kind: int) -> int:
	var layer := _layer(Fx.LAYER_OF[kind])
	var mode: PackedFloat32Array = layer.get("mode")
	var n := 0
	for i in int(layer.get("count")):
		if mode[i] == Fx.MODE_OF[kind]:
			n += 1
	return n


func _mode_seen(kind: int, extra_want: float) -> bool:
	var layer := _layer(Fx.LAYER_OF[kind])
	var mode: PackedFloat32Array = layer.get("mode")
	var extra: PackedFloat32Array = layer.get("extra")
	for i in int(layer.get("count")):
		if mode[i] == Fx.MODE_OF[kind] and extra[i] == extra_want:
			return true
	return false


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


func _put_arr(arr_name: String, h: int, v: Variant) -> void:
	var i := int(_horde.call("index_of", h))
	var arr: Variant = _horde.get(arr_name)
	arr[i] = v
	_horde.set(arr_name, arr)


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), at))
	_put_arr("hp", h, BIG)
	_put_arr("max_hp", h, BIG)
	_put_arr("speed", h, 0.0)
	_horde.get("grid").call("rebuild", _horde.get("pos"), int(_horde.get("count")))
	return h


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
