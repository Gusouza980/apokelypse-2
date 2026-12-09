extends SceneTree

## Visual dos golpes de Fantasma (plano 2026-12-07-golpes-fantasma, T6): o que dá para conferir sem olho. Shaders novos carregam (a
## compilação no GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos novos no FireFx, looks novos
## no ShotSystem (Bola, Sombra Furtiva, Osso e Laço), os golpes de área lançam o próprio desenho (e não mais a marca provisória), o Vento
## Sinistro e o Rancor na camada viva, marca da Maldição na horda e no nó, a aura dos potenciadores no jogador, tetos por quadro e todos
## os efeitos de ghost_fx.gd sem erro.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ghost_t6.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const GhostFx := preload("res://scripts/ghost_fx.gd")
const GHOST := "res://shaders/fx_ghost_type.gdshader"

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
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
		# Maldição 1 a 4 na horda; um chefe (nó) com Maldição.
		for n in 4:
			var h := _put(Vector2(-200 + n * 60, 200))
			_put_arr("hexc", h, n + 1)
			_put_arr("hexc_left", h, 30.0)
			_put_arr("hexc_tick", h, 30.0)
		_boss = _make_boss()
		_boss.set("hexc", 3)
		_boss.set("_hexc_left", 30.0)
		_boss.set("_hexc_tick", 30.0)
		for k in 2:
			(_player.get("buffs") as RefCounted).call("cast", _move("curse"))
		(_player.get("buffs") as RefCounted).call("cast", _move("phantom-force"))
		GhostFx.cast(_player, false)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	if _tick == 12:
		var aura: Node = _player.get_node_or_null("GhostAura")
		_check(aura != null, "a Maldição (potenciador) não criou a aura no jogador")
		if aura:
			var shown := 0
			for c in aura.get_children():
				if c is MultiMeshInstance2D and (c as MultiMeshInstance2D).visible:
					shown += 1
			_check(shown == 2, "aura do Fantasma sem as passadas de trás e da frente: %d" % shown)
	if _tick == 60:
		_mark_checks()
		_cap_checks()
	if _tick == 80:
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("GHOST_T6_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in [GHOST, "res://shaders/shot_blob.gdshader", "res://shaders/fx_glow.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/ghost_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("gh_flame") and inc.code.contains("gh_face") and inc.code.contains("gh_chain"),
		"ghost_common.gdshaderinc não carrega")
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.GH_BIND, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k in range(Fx.GH_LICK, Fx.GH_BIND + 1):
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == GHOST, "efeito %d fora das camadas de Fantasma" % k)
	_check(Fx.MODE_OF[Fx.GH_HIT] == 30.0 and Fx.MODE_OF[Fx.GH_CURSE] == 50.0 and Fx.MODE_OF[Fx.GH_BIND] == 51.0
		and Fx.MODE_OF[Fx.GH_POOL] == 40.0 and Fx.MODE_OF[Fx.GH_STEP] == 42.0 and Fx.MODE_OF[Fx.GH_SUMMON] == 11.0,
		"modos do acerto, das marcas, do chão e do nascimento")
	_check(Fx.LAYER_OF[Fx.GH_CURSE] != Fx.LAYER_OF[Fx.GH_LICK] and Fx.LAYER_OF[Fx.GH_HIT] != Fx.LAYER_OF[Fx.GH_LICK]
		and Fx.LAYER_OF[Fx.GH_CURSE] != Fx.LAYER_OF[Fx.GH_HIT], "marcas e acertos precisam de camada própria")
	_check(Fx.LAYER_Z[Fx.LAYER_OF[Fx.GH_POOL]] < 0 and Fx.LAYER_Z[Fx.LAYER_OF[Fx.GH_STEP]] < 0, "chão do Fantasma fora do chão")
	_check(Fx.LIGHT_GHOST == 16 and Fx.LIGHT_GHOST_GREEN == 17, "luzes do Fantasma fora de fx_glow (16 e 17)")
	var glow := (load("res://shaders/fx_glow.gdshader") as Shader).code
	_check(glow.contains("16.5"), "fx_glow sem as cores 16 e 17")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	for pair: Array in [["shadow-ball", 71], ["shadow-sneak", 72], ["shadow-bone", 73], ["spirit-shackle", 74]]:
		_check(int(look.get(pair[0], 0)) == pair[1], "%s sem o look %d" % pair)
	_check((consts["LOOK_MUL"] as Array).size() >= 75, "LOOK_MUL sem os looks 71 a 74")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	var t := self as SceneTree
	for st in 3:
		GhostFx.lick(t, o, 0.3, 60.0, 1.1, st, st == 2)
	GhostFx.ball_pop(t, o, 34.0)
	GhostFx.wind_end(t, o, 100.0, 6)
	GhostFx.hex(t, o, o + Vector2(120, 0), 0.0, false)
	GhostFx.hex(t, o, o + Vector2(120, 0), 0.1, true)
	GhostFx.thief(t, o, o + Vector2(150, 0), o + Vector2(160, 0), 54.0)
	GhostFx.thief_pop(t, o, 48.0, true)
	GhostFx.bone_cone(t, o, 0.4)
	GhostFx.shackle_link(t, o, o + Vector2(80, 20))
	GhostFx.bind(t, o, 2.0)
	GhostFx.grudge_birth(t, o, 36.0)
	GhostFx.summon(t, o)
	GhostFx.curse_tick(t, o)
	GhostFx.status(t, o, 4, o)
	for v in 6:
		GhostFx.hit(t, o, v)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var n := 0
		for li in range(Fx.LAYER_OF[Fx.GH_LICK], Fx.LAYER_OF[Fx.GH_BIND] + 1):
			n += int(_layer(li).get("count"))
		_check(n >= 30, "efeitos de Fantasma não entraram nas camadas: %d" % n)


func _shots() -> void:
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	shots.set("count", 0)
	for id: String in ["shadow-ball", "shadow-sneak", "shadow-bone", "spirit-shackle"]:
		shots.call("fire", _move(id, true), Vector2.ZERO, 0.0, 10.0, Color.PURPLE, 0)
	var looks: PackedInt32Array = shots.get("look")
	var seen := {}
	for i in int(shots.get("count")):
		seen[looks[i]] = true
	for lk in [71, 72, 73, 74]:
		_check(seen.has(lk), "tiro de Fantasma sem o look %d" % lk)
	shots.call("_sync_draw")
	shots.set("count", 0)


## Cada golpe de área lança o desenho próprio (e não a marca provisória do AreaSystem); o Vento e o Rancor entram na camada viva.
func _area_checks() -> void:
	_put(Vector2(40, 0))
	_put(Vector2(30, 30))
	_put(Vector2(90, 10))
	var area := _area()
	var marks0 := int(area.get("mark_n"))
	var cases := [["lick", Fx.GH_LICK], ["hex", Fx.GH_HEX_EYE], ["spectral-thief", Fx.GH_THIEF_POP], ["last-respects", Fx.GH_SUMMON]]
	for c: Array in cases:
		var before := _kind_count(c[1])
		_player.global_position = Vector2.ZERO
		_player.set("aim", 0.0)
		area.call("cast", _move(c[0]), _player, 10.0, Color.PURPLE)
		_check(_kind_count(c[1]) > before, "%s não lançou o desenho próprio" % c[0])
	_check(int(area.get("mark_n")) == marks0, "golpe de Fantasma ainda usa a marca provisória do AreaSystem")
	# Vento Sinistro (evoluído: estouro final) e Rancor: camada viva enquanto duram.
	_player.global_position = Vector2.ZERO
	area.call("cast", _move("ominous-wind", true), _player, 10.0, Color.PURPLE)
	area.call("cast", _move("grudge", true), _player, 10.0, Color.PURPLE)
	area.call("_draw_live", 1.0 / 60.0)
	var ground: Object = area.get("_live_ghost_ground")
	var air: Object = area.get("_live_ghost_air")
	_check(ground != null and int(ground.get("shown")) >= 2, "Vento e Rancor sem o chão na camada viva")
	_check(air != null and int(air.get("shown")) >= 2, "Vento e Rancor sem o ar na camada viva")
	var end_before := _kind_count(Fx.GH_WIND_END)
	for k in 200:
		area.call("_physics_process", 1.0 / 60.0)
	_check(_kind_count(Fx.GH_WIND_END) > end_before or _seen_since(Fx.GH_WIND_END), "Vento Sinistro evoluído sem o estouro final")
	_check(int(area.get("mark_n")) == marks0, "Vento ou Rancor ainda usam a marca provisória")


func _seen_since(kind: int) -> bool:
	return _kind_count(kind) > 0


func _mark_checks() -> void:
	var layer := _layer(Fx.LAYER_OF[Fx.GH_CURSE])
	var count := int(layer.get("count"))
	var mode: PackedFloat32Array = layer.get("mode")
	var from: PackedVector2Array = layer.get("from")
	var extra: PackedFloat32Array = layer.get("extra")
	var seen := {}
	var boss_n := 0
	for i in count:
		if mode[i] == 50.0:
			if from[i].y > 150.0 and from[i].y < 200.0:
				seen[int(extra[i])] = true
			elif from[i].distance_to(_boss.global_position - Vector2(0, GhostFx.CURSE_LIFT)) < 2.0:
				boss_n += 1
				_check(int(extra[i]) == 3, "marca do nó sem Maldição 3: %d" % int(extra[i]))
	for want in [1, 2, 3, 4]:
		_check(seen.has(want), "a marca não leva os acúmulos de Maldição (%d): %s" % [want, str(seen.keys())])
	_check(boss_n >= 1, "chefe com Maldição sem a marca")


func _cap_checks() -> void:
	var layer := _layer(Fx.LAYER_OF[Fx.GH_HIT])
	var before := int(layer.get("count"))
	for k in 30:
		GhostFx.hit(self, Vector2(k * 10, 0), GhostFx.HIT_PASS)
	_check(int(layer.get("count")) - before <= GhostFx.HIT_PER_FRAME, "acertos de Fantasma sem teto por quadro")
	var b2 := int(layer.get("count"))
	for k in 12:
		GhostFx.curse_tick(self, Vector2(k * 5, 0))
	_check(int(layer.get("count")) - b2 <= GhostFx.POP_PER_FRAME, "tiques da Maldição sem teto por quadro")
	var st := _layer(Fx.LAYER_OF[Fx.GH_BIND])
	var b3 := int(st.get("count"))
	for k in 12:
		GhostFx.bind(self, Vector2(k * 5, 0), 2.0)
	_check(int(st.get("count")) - b3 <= GhostFx.POP_PER_FRAME, "algemas sem teto por quadro")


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
