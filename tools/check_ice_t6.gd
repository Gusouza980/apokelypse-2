extends SceneTree

## Visual dos golpes de Gelo (plano 2026-12-08-golpes-gelo, T6): o que dá para conferir sem olho. Shaders novos carregam (a compilação no
## GL Compatibility é vista nas capturas em janela; o --headless não compila), camadas e modos novos no FireFx, looks novos no ShotSystem
## (Estilhaço, Lança, Nevasca e Sopro), os golpes de área lançam o próprio desenho (e não mais a marca provisória), as 5 evoluções
## desenham, o Granizo e o campo do Alude na camada viva, Frio, quebradiço e congelado na horda e no nó, a aura dos potenciadores no
## jogador, tetos por quadro, nenhum nó por golpe e todos os efeitos de ice_fx.gd sem erro.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_ice_t6.gd

const BIG := 100000.0
const Fx := preload("res://scripts/fire_fx.gd")
const IceFx := preload("res://scripts/ice_fx.gd")
const ICE := "res://shaders/fx_ice_type.gdshader"
const ATTACKS := ["ice-beam", "powder-snow", "hail", "ice-shard", "freeze-dry", "blizzard", "frost-breath", "icicle-spear", "avalanche",
	"aurora-beam"]

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _moves: Dictionary
var _boss: Node2D
var _nodes0 := 0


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
		_nodes0 = _count_nodes(root)
		_leak_checks()
		_clear()
		# Frio 1, 4 e 8 e quebradiço na horda; um chefe (nó) com Frio e quebradiço.
		for n in 4:
			var h := _put(Vector2(-200 + n * 60, 200))
			_put_arr("cold", h, [1, 4, 8, 0][n])
			_put_arr("cold_left", h, 30.0)
			if n >= 2:
				_put_arr("brittle", h, 1)
		_boss = _make_boss()
		_boss.set("cold", 5)
		_boss.set("_cold_left", 30.0)
		_boss.set("brittle", true)
		for k in 2:
			(_player.get("buffs") as RefCounted).call("cast", _move("snowscape"))
		(_player.get("buffs") as RefCounted).call("cast", _move("aurora-veil"))
		IceFx.cast(_player, false)
		return false
	_player.global_position = Vector2.ZERO
	_boss.call("_tick_status", 0.0)
	if _tick == 12:
		var aura: Node = _player.get_node_or_null("IceAura")
		_check(aura != null, "a Paisagem Nevada não criou a aura no jogador")
		if aura:
			var shown := 0
			for c in aura.get_children():
				if c is MultiMeshInstance2D and (c as MultiMeshInstance2D).visible:
					shown += 1
			_check(shown == 2, "aura do Gelo sem as passadas de trás e da frente: %d" % shown)
	if _tick == 60:
		_mark_checks()
		_freeze_checks()
		_cap_checks()
	if _tick == 80:
		if _fail != "":
			push_error(_fail)
			quit(1)
		else:
			print("ICE_T6_OK")
			quit()
		_done = true
		return true
	return false


func _static_checks() -> void:
	for path: String in [ICE, "res://shaders/shot_blob.gdshader", "res://shaders/fx_glow.gdshader"]:
		var sh := load(path) as Shader
		_check(sh != null and sh.get_mode() == Shader.MODE_CANVAS_ITEM, "shader não carrega: " + path)
	var inc := load("res://shaders/ice_common.gdshaderinc") as ShaderInclude
	_check(inc != null and inc.code.contains("ic_shard") and inc.code.contains("ic_flake") and inc.code.contains("ic_fern")
		and inc.code.contains("au_col"), "ice_common.gdshaderinc não carrega")
	_check(Fx.LAYER_OF.size() == Fx.MODE_OF.size() and Fx.LAYER_OF.size() > Fx.IC_FROZEN, "tabelas do FireFx desalinhadas")
	_check(Fx.SHADERS.size() == Fx.LAYER_Z.size(), "SHADERS e LAYER_Z desalinhados")
	for k in range(Fx.IC_BEAM, Fx.IC_FROZEN + 1):
		_check(Fx.SHADERS[Fx.LAYER_OF[k]] == ICE, "efeito %d fora das camadas de Gelo" % k)
	_check(Fx.MODE_OF[Fx.IC_HIT] == 30.0 and Fx.MODE_OF[Fx.IC_COLD] == 50.0 and Fx.MODE_OF[Fx.IC_FROZEN] == 51.0
		and Fx.MODE_OF[Fx.IC_FROST] == 40.0 and Fx.MODE_OF[Fx.IC_DRY_WARN] == 42.0 and Fx.MODE_OF[Fx.IC_CONE] == 11.0,
		"modos do acerto, das marcas, do chão e do Carambano")
	_check(Fx.LAYER_OF[Fx.IC_COLD] != Fx.LAYER_OF[Fx.IC_BEAM] and Fx.LAYER_OF[Fx.IC_HIT] != Fx.LAYER_OF[Fx.IC_BEAM]
		and Fx.LAYER_OF[Fx.IC_COLD] != Fx.LAYER_OF[Fx.IC_HIT], "marcas e acertos precisam de camada própria")
	_check(Fx.LAYER_Z[Fx.LAYER_OF[Fx.IC_FROST]] < 0 and Fx.LAYER_Z[Fx.LAYER_OF[Fx.IC_WAVE]] < 0, "chão do Gelo fora do chão")
	_check(Fx.LIGHT_ICE == 18 and Fx.LIGHT_AURORA == 19, "luzes do Gelo fora de fx_glow (18 e 19)")
	var glow := (load("res://shaders/fx_glow.gdshader") as Shader).code
	_check(glow.contains("18.5"), "fx_glow sem as cores 18 e 19")
	var consts := (load("res://scripts/shot_system.gd") as GDScript).get_script_constant_map()
	var look: Dictionary = consts["LOOK_OF"]
	for pair: Array in [["ice-shard", 75], ["icicle-spear", 76], ["blizzard", 77], ["frost-breath", 78]]:
		_check(int(look.get(pair[0], 0)) == pair[1], "%s sem o look %d" % pair)
	_check((consts["LOOK_MUL"] as Array).size() >= 79, "LOOK_MUL sem os looks 75 a 78")
	var blob := (load("res://shaders/shot_blob.gdshader") as Shader).code
	_check(blob.contains("look > 74.5"), "shot_blob sem os looks de Gelo")


func _all_fx() -> void:
	var o := Vector2(600, 600)
	var t := self as SceneTree
	IceFx.beam(t, o, o + Vector2(100, 0), 0.0, 200.0, 30.0, false)
	IceFx.beam(t, o, o + Vector2(100, 0), 0.2, 200.0, 45.0, true)
	IceFx.aurora(t, o, o + Vector2(80, 0), 0.0, 160.0, 20.0, true)
	IceFx.crystal(t, o, 1.5)
	for v in 3:
		IceFx.burst(t, o, 55.0, v)
	IceFx.snow(t, o, 76.0, true)
	IceFx.frost_wave(t, o, 120.0)
	IceFx.hail_land(t, o, 40.0, true)
	IceFx.dry_warn(t, o, 60.0, 0.45)
	IceFx.dry_burst(t, o, 60.0, true)
	IceFx.blizzard(t, o, 175.0, true)
	IceFx.breath(t, o, 0.3, 126.0, 1.5, true)
	IceFx.avalanche(t, o, 90.0, true)
	IceFx.shard_cone(t, o, 0.4)
	IceFx.brittle_snap(t, o)
	IceFx.freeze(t, o, 0.45)
	IceFx.status(t, o, 8, true, o)
	for v in 6:
		IceFx.hit(t, o, v)
	var fx: Node = Fx._inst
	_check(fx != null, "FireFx não nasceu")
	if fx:
		var n := 0
		for li in range(Fx.LAYER_OF[Fx.IC_BEAM], Fx.LAYER_OF[Fx.IC_FROZEN] + 1):
			n += int(_layer(li).get("count"))
		_check(n >= 26, "efeitos de Gelo não entraram nas camadas: %d" % n)


func _shots() -> void:
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	shots.set("count", 0)
	for id: String in ["ice-shard", "icicle-spear", "blizzard", "frost-breath"]:
		shots.call("fire", _move(id, true), Vector2.ZERO, 0.0, 10.0, Color.CYAN, 0)
	var looks: PackedInt32Array = shots.get("look")
	var seen := {}
	for i in int(shots.get("count")):
		seen[looks[i]] = true
	for lk in [75, 76, 77, 78]:
		_check(seen.has(lk), "tiro de Gelo sem o look %d" % lk)
	_check(_kind_count(Fx.IC_BLIZZ) > 0, "Nevasca sem a tempestade que sai do corpo")
	_check(_kind_count(Fx.IC_BREATH) > 0, "Sopro Gélido sem o cone de vapor")
	shots.call("_sync_draw")
	shots.set("count", 0)


## Cada golpe de área lança o desenho próprio (e não a marca provisória do AreaSystem); as evoluções desenham o que acrescentam.
func _area_checks() -> void:
	_put(Vector2(40, 0))
	_put(Vector2(30, 30))
	_put(Vector2(90, 10))
	var area := _area()
	var marks0 := int(area.get("mark_n"))
	var cases := [["ice-beam", Fx.IC_BEAM], ["aurora-beam", Fx.IC_AURORA], ["powder-snow", Fx.IC_SNOW], ["avalanche", Fx.IC_AVALANCHE],
		["freeze-dry", Fx.IC_DRY_WARN]]
	for c: Array in cases:
		var before := _kind_count(c[1])
		_player.global_position = Vector2.ZERO
		_player.set("aim", 0.0)
		area.call("cast", _move(c[0]), _player, 10.0, Color.CYAN)
		_check(_kind_count(c[1]) > before, "%s não lançou o desenho próprio" % c[0])
	_check(int(area.get("mark_n")) == marks0, "golpe de Gelo ainda usa a marca provisória do AreaSystem")
	# Ventisca: o cristal espera e estoura; Liofilização (Frio Polar): espinhos, bloco e estouro; Granizo (Alude): camada viva e o campo.
	var crystal0 := _kind_count(Fx.IC_CRYSTAL)
	area.call("cast", _move("ice-beam", true), _player, 10.0, Color.CYAN)
	_check(_kind_count(Fx.IC_CRYSTAL) > crystal0, "Ventisca sem o cristal na ponta do raio")
	area.call("cast", _move("freeze-dry", true), _player, 10.0, Color.CYAN)
	area.call("cast", _move("hail", true), _player, 10.0, Color.CYAN)
	var seen_air := 0
	var seen_field := 0
	var pops := 0
	var dry := 0
	var frozen := 0
	var shatter := 0
	for k in 140:
		area.call("_physics_process", 1.0 / 60.0)
		area.call("_draw_live", 1.0 / 60.0)
		var air: Object = area.get("_live_ice_air")
		var ground: Object = area.get("_live_ice_ground")
		if air != null:
			seen_air = maxi(seen_air, int(air.get("shown")))
		if ground != null and k > 60:
			seen_field = maxi(seen_field, int(ground.get("shown")))
		pops = maxi(pops, _kind_count(Fx.IC_HAIL_POP))
		dry = maxi(dry, _kind_count(Fx.IC_DRY))
		frozen = maxi(frozen, _kind_count(Fx.IC_FROZEN))
		shatter = maxi(shatter, _kind_count(Fx.IC_SHATTER))
	_check(seen_air >= 1, "Granizo sem a pedra caindo na camada viva")
	_check(seen_field >= 1, "Alude sem o campo de gelo na camada viva")
	_check(pops >= 1, "Granizo sem o estouro no chão")
	_check(dry >= 1, "Liofilização sem os espinhos de gelo")
	_check(frozen >= 1, "Liofilização sem o bloco de gelo nos atingidos")
	_check(shatter >= 1, "Ventisca ou Frio Polar sem o estouro de gelo")
	_check(int(area.get("mark_n")) == marks0, "Granizo, Liofilização ou Ventisca ainda usam a marca provisória")
	# Vento Gelado: a cada 3 pulsos, a onda de frio.
	var wave0 := _kind_count(Fx.IC_WAVE)
	for k in 3:
		area.call("cast", _move("powder-snow", true), _player, 10.0, Color.CYAN)
	_check(_kind_count(Fx.IC_WAVE) > wave0, "Vento Gelado sem a onda de frio")
	# Carambano: o estilhaço em quem tem 4+ de Frio se parte em cone.
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	shots.set("count", 0)
	var tgt := _put(Vector2(60, 0))
	_put_arr("cold", tgt, 6)
	_put_arr("cold_left", tgt, 30.0)
	var cone0 := _kind_count(Fx.IC_CONE)
	shots.call("fire", _move("ice-shard", true), Vector2.ZERO, 0.0, 10.0, Color.CYAN, 0)
	for k in 30:
		shots.call("_physics_process", 1.0 / 60.0)
	_check(_kind_count(Fx.IC_CONE) > cone0, "Carambano sem as lascas em cone")
	shots.set("count", 0)


## Lançar cada ataque muitas vezes não cria nó novo (só as camadas fixas do FireFx, do Parts e as vivas do AreaSystem, que já nasceram).
func _leak_checks() -> void:
	var area := _area()
	var shots: Node = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
	for round_ in 2:
		for id: String in ATTACKS:
			for evo in [false, true]:
				var m := _move(id, evo)
				if str(m["kind"]) in ["projectile", "nova", "homing", "cone"]:
					shots.call("fire", m, Vector2.ZERO, 0.0, 10.0, Color.CYAN, 0)
				else:
					area.call("cast", m, _player, 10.0, Color.CYAN)
		for k in 30:
			area.call("_physics_process", 1.0 / 60.0)
			area.call("_draw_live", 1.0 / 60.0)
			shots.call("_physics_process", 1.0 / 60.0)
		if round_ == 0:
			_nodes0 = _count_nodes(root)
	_check(_count_nodes(root) == _nodes0, "golpes de Gelo criaram nós: %d → %d" % [_nodes0, _count_nodes(root)])
	shots.set("count", 0)


func _mark_checks() -> void:
	var layer := _layer(Fx.LAYER_OF[Fx.IC_COLD])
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
			elif from[i].distance_to(_boss.global_position - Vector2(0, IceFx.COLD_LIFT)) < 2.0:
				boss_n += 1
				_check(int(extra[i]) == 5 + 16, "marca do nó sem Frio 5 e quebradiço: %d" % int(extra[i]))
	for want in [1, 4, 8 + 16, 16]:
		_check(seen.has(want), "a marca não leva os acúmulos de Frio e o quebradiço (%d): %s" % [want, str(seen.keys())])
	_check(boss_n >= 1, "chefe com Frio sem a marca")


## Chegar a 8 de Frio congela: o bloco de gelo aparece na horda e no nó; gastar o quebradiço estala.
func _freeze_checks() -> void:
	var b0 := _kind_count(Fx.IC_FROZEN)
	var h := _put(Vector2(300, -200))
	var i := int(_horde.call("index_of", h))
	_horde.call("cold_add", i, 8)
	_check(_kind_count(Fx.IC_FROZEN) > b0, "congelar na horda sem o bloco de gelo")
	var s0 := _kind_count(Fx.IC_HIT)
	_check(bool(_horde.call("brittle_take", i)), "a horda não ficou quebradiça")
	_check(_kind_count(Fx.IC_HIT) > s0, "quebradiço gasto sem o estalo")
	_boss.set("cold", 0)
	var b1 := _kind_count(Fx.IC_FROZEN)
	_boss.call("cold_add", 8)
	_check(_kind_count(Fx.IC_FROZEN) > b1, "congelar no nó sem o bloco de gelo")


func _cap_checks() -> void:
	var layer := _layer(Fx.LAYER_OF[Fx.IC_HIT])
	var before := int(layer.get("count"))
	for k in 30:
		IceFx.hit(self, Vector2(k * 10, 0), IceFx.HIT_SHARD)
	_check(int(layer.get("count")) - before <= IceFx.HIT_PER_FRAME, "acertos de Gelo sem teto por quadro")
	var b2 := int(layer.get("count"))
	for k in 12:
		IceFx.brittle_snap(self, Vector2(k * 5, 0))
	_check(int(layer.get("count")) - b2 <= IceFx.POP_PER_FRAME, "estalos do quebradiço sem teto por quadro")
	var st := _layer(Fx.LAYER_OF[Fx.IC_FROZEN])
	var b3 := int(st.get("count"))
	for k in 20:
		IceFx.freeze(self, Vector2(k * 5, 0), 0.45)
	_check(int(st.get("count")) - b3 <= IceFx.FREEZE_PER_FRAME, "blocos de gelo sem teto por quadro")
	var air := _layer(Fx.LAYER_OF[Fx.IC_CONE])
	var b4 := int(air.get("count"))
	for k in 12:
		IceFx.shard_cone(self, Vector2(k * 5, 0), 0.0)
	_check(int(air.get("count")) - b4 <= IceFx.POP_PER_FRAME, "lascas do Carambano sem teto por quadro")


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


func _count_nodes(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _count_nodes(ch)
	return c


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
