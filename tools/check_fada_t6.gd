extends SceneTree

## Visual dos golpes de Fada (plano 2026-12-07-golpes-fada, T6): o que dá para conferir sem olho. Shaders novos carregam (a
## compilação no GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos novos no FireFx,
## looks novos no ShotSystem (pétala, beijo, coração, lasca, nuvem) e a cor de desenho da pétala acesa (P1) e do beijo que volta,
## marca da Fraqueza na horda e no nó, camadas vivas de Fada no AreaSystem (lua caindo e alvo, fechadura armada, névoa), tetos
## por quadro e todos os efeitos de fairy_fx.gd sem erro.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_fada_t6.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const FairyFx := preload("res://scripts/fairy_fx.gd")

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
		# Fraqueza na horda (1 a 4 acúmulos) e um nó (chefe) com Fraqueza.
		for n in 4:
			var h := _put(Vector2(-200 + n * 60, 200))
			_combat.call("weak_apply", h, n + 1)
		_boss = _make_boss()
		_boss.set("weak", 3)
		_boss.set("_weak_left", 4.0)
		# Camadas vivas: lua (com alvo), fechadura armada e névoa.
		for k in 3:
			_put(Vector2(120 + k * 10, -40))
		_area().call("cast", _move("moonblast"), _player, 10.0, Color.HOT_PINK)
		_area().call("cast", _move("fairy-lock"), _player, 10.0, Color.HOT_PINK)
		_area().call("cast", _move("misty-terrain"), _player, 10.0, Color.HOT_PINK)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	if _tick == 20:
		var air: Variant = _area().get("_live_fairy_air")
		var ground: Variant = _area().get("_live_fairy_ground")
		_check(air != null and int((air as Object).get("shown")) >= 1, "lua caindo não desenhada")
		_check(ground != null and int((ground as Object).get("shown")) >= 3, "camada viva de Fada no chão com menos de 3 peças")
		if ground != null:
			var buf: PackedFloat32Array = (ground as Object).get("buf")
			var seen := {}
			for k in int((ground as Object).get("shown")):
				seen[int(buf[k * 12 + 11])] = true
			for m in [61, 62, 63]:
				_check(seen.has(m), "peça viva de Fada sem o modo %d" % m)
	if _tick == 60:
		_weak_checks()
		_cap_checks()
	if _tick == 80:
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("FADA_T6_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in ["res://shaders/fx_fairy_type.gdshader", "res://shaders/shot_blob.gdshader", "res://shaders/fx_glow.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/fairy_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("fy_heart") and inc.code.contains("fy_sparkle"), "fairy_common.gdshaderinc não carrega")
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.FY_WEAK, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k in range(Fx.FY_GLEAM, Fx.FY_WEAK + 1):
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == "res://shaders/fx_fairy_type.gdshader", "efeito %d fora das camadas de Fada" % k)
	_check(Fx.MODE_OF[Fx.FY_HIT] == 30.0 and Fx.MODE_OF[Fx.FY_WEAK] == 50.0 and Fx.MODE_OF[Fx.FY_CRATER] == 40.0, "modos do acerto, da Fraqueza e da marca da lua")
	_check(Fx.LAYER_OF[Fx.FY_WEAK] != Fx.LAYER_OF[Fx.FY_GLEAM] and Fx.LAYER_OF[Fx.FY_HIT] != Fx.LAYER_OF[Fx.FY_GLEAM]
		and Fx.LAYER_OF[Fx.FY_WEAK] != Fx.LAYER_OF[Fx.FY_HIT], "Fraqueza e acertos precisam de camada própria")
	_check(Fx.LAYER_Z[Fx.LAYER_OF[Fx.FY_CRATER]] < 0 and Fx.LAYER_Z[Fx.LAYER_OF[Fx.FY_LOCK_HOLD]] < 0, "marcas de chão da Fada fora do chão")
	_check(Fx.LIGHT_FAIRY == 10 and Fx.LIGHT_FAIRY_SILVER == 11, "luzes da Fada fora de fx_glow (10 e 11)")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	var want := {"fairy-wind": 60, "draining-kiss": 61, "charm": 62, "moonblast#shard": 63, "play-rough#roll": 64}
	for id: String in want:
		_check(int(look.get(id, 0)) == int(want[id]), "sem look próprio: " + id)
	_check((consts["LOOK_MUL"] as Array).size() >= 65, "LOOK_MUL sem os looks 60 a 64")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	var t := self as SceneTree
	FairyFx.wind(t, o, false)
	FairyFx.wind(t, o, true)
	FairyFx.glint(t, o, 72.0)
	FairyFx.gleam(t, o, 72.0, false, false)
	FairyFx.gleam(t, o, 72.0, true, false)
	FairyFx.gleam(t, o, 86.0, true, true)
	FairyFx.dazzled(t, o)
	FairyFx.kiss_mark(t, o)
	FairyFx.heal(t, o, 0.5, false)
	FairyFx.heal(t, o, 1.0, true)
	FairyFx.relaunch(t, o, o + Vector2(100, 0))
	FairyFx.brawl(t, o, 0.3, 55.0, 1, 0)
	FairyFx.brawl(t, o, 0.3, 66.0, 2, 2)
	FairyFx.roll_start(t, o, 0.0)
	FairyFx.echo_ring(t, o, 96.0, 0, 3, false)
	FairyFx.echo_ring(t, o, 115.0, 3, 4, true)
	FairyFx.charm_max(t, o)
	FairyFx.moon_land(t, o, 66.0, false)
	FairyFx.moon_land(t, o, 76.0, true)
	FairyFx.lock_pop(t, o, 62.0, true, false, 99.0, 1.0)
	FairyFx.lock_pop(t, o, 74.0, true, true, 119.0, 1.0)
	FairyFx.lock_pop(t, o, 62.0, false, false, 99.0, 1.0)
	FairyFx.lock_cross(t, o, false)
	FairyFx.lock_cross(t, o, true)
	FairyFx.spirit_dash(t, o, o + Vector2(130, 0))
	FairyFx.bowl(t, o, o + Vector2(100, 0))
	FairyFx.bowl(t, o, o)
	FairyFx.spirit_back(t, o + Vector2(130, 0), o)
	FairyFx.charm_seal(t, o, 0.6, false)
	FairyFx.charm_seal(t, o, 0.9, true)
	FairyFx.charm_hop(t, o, o + Vector2(60, 20))
	FairyFx.mist_glow(t, o, 80.0)
	FairyFx.mist_burst(t, o, 104.0)
	FairyFx.weak(t, o, 6)
	for v in 7:
		FairyFx.hit(t, o, v)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var layers: Array = fx.get("_layers")
		var n := 0
		for li in range(Fx.LAYER_OF[Fx.FY_GLEAM], Fx.LAYER_OF[Fx.FY_WEAK] + 1):
			n += int(layers[li].get("count"))
		_check(n >= 40, "efeitos de Fada não entraram nas camadas: %d" % n)


func _shots() -> void:
	var script := load("res://scripts/shot_system.gd") as GDScript
	var shots: Node = script.call("of", self)
	shots.set("count", 0)
	for id: String in ["fairy-wind", "draining-kiss", "charm"]:
		shots.call("fire", _move(id), Vector2.ZERO, 0.0, 10.0, Color.HOT_PINK, 0)
	var looks: PackedInt32Array = shots.get("look")
	var n := int(shots.get("count"))
	var seen := {}
	for i in n:
		seen[looks[i]] = true
	for lk in [60, 61, 62]:
		_check(seen.has(lk), "tiro de Fada sem o look %d" % lk)
	# P1: a pétala acesa pelo clarão fica marcada na cor de desenho (alfa < 0,9); o dano e a perfuração são da lógica (T5).
	var lit := int(shots.call("brighten_petals", Vector2.ZERO, 400.0, 1.5, 1))
	_check(lit >= 8, "pétalas não acenderam: %d" % lit)
	var cols: PackedColorArray = shots.get("color")
	var marked := 0
	for i in int(shots.get("count")):
		if looks[i] == 60 and cols[i].a < 0.9:
			marked += 1
	_check(marked == lit, "pétala acesa sem a marca de desenho")
	shots.call("_sync_draw")
	shots.set("count", 0)


func _weak_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.FY_WEAK]]
	var count := int(layer.get("count"))
	var mode: PackedFloat32Array = layer.get("mode")
	var from: PackedVector2Array = layer.get("from")
	var extra: PackedFloat32Array = layer.get("extra")
	var horde_n := 0
	var boss_n := 0
	var stacks := {}
	for i in count:
		if mode[i] == 50.0:
			if from[i].y > 150.0 and from[i].y < 200.0:
				horde_n += 1
				stacks[int(extra[i])] = true
			elif from[i].distance_to(_boss.global_position - Vector2(0, FairyFx.WEAK_LIFT)) < 2.0:
				boss_n += 1
	_check(horde_n >= 4, "inimigos com Fraqueza sem a marca: %d" % horde_n)
	_check(stacks.size() >= 4, "a marca não leva os acúmulos (1 a 4): %s" % str(stacks.keys()))
	_check(boss_n >= 1, "chefe com Fraqueza sem a marca")


func _cap_checks() -> void:
	var fx: Node = Fx._inst
	var layer: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.FY_HIT]]
	var before := int(layer.get("count"))
	for k in 30:
		FairyFx.hit(self, Vector2(k * 10, 0), FairyFx.HIT_PETAL)
	_check(int(layer.get("count")) - before <= FairyFx.HIT_PER_FRAME, "acertos de Fada sem teto por quadro")
	var air: Object = (fx.get("_layers") as Array)[Fx.LAYER_OF[Fx.FY_LOCK_CROSS]]
	var b2 := int(air.get("count"))
	for k in 12:
		FairyFx.lock_cross(self, Vector2(k * 5, 0), false)
	_check(int(air.get("count")) - b2 <= FairyFx.POP_PER_FRAME, "fechaduras disparadas sem teto por quadro")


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
