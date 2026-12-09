extends SceneTree

## Clima no mapa (plano 2026-12-08-clima-no-mapa): +10% de andar da Tempestade de Areia lançada para Terra/Pedra/Aço
## (jogador e companheiros, números do web), marcas graduais no cenário (neve, seca, areia, molhado) que voltam a 0
## quando o clima passa, e a névoa que esmaece só a horda longe do jogador.

var _scene: Node
var _frames := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(a: float, b: float, tol := 1e-3) -> bool:
	return absf(a - b) < tol


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	_frames += 1
	if _frames < 5:
		return false
	_sand_speed()
	_map_marks()
	_fog()
	print("ERROR: %s" % _fail if _fail != "" else "WEATHER_MAP_OK")
	quit(1 if _fail != "" else 0)
	return true


func _sand_speed() -> void:
	var W := load("res://scripts/weather.gd")
	var cfg: Dictionary = W.get("cfg")
	_check(_near(float(cfg["sand_speed"]), 0.1), "sand_speed 0,1 em data/weather.json (player.js:237)")
	var types: Array = root.get_node("Journal").get("types")
	var ground := types.find("ground")
	var rock := types.find("rock")
	var steel := types.find("steel")
	var fire := types.find("fire")
	W.call("clear")
	W.set("sand_boost_t", 0.0)
	_check(_near(float(W.call("sand_speed_of", ground, -1)), 1.0), "sem Tempestade lançada, Terra anda normal")
	# Lançar a Tempestade de Areia (golpe sandstorm-ground) liga o +10% por `dur` s (combat-ground.js:184).
	var moves: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	var p := get_first_node_in_group("player")
	var buffs: Object = p.get("buffs")
	buffs.call("cast", moves["sandstorm-ground"], 1.0)
	_check(_near(float(W.get("sand_boost_t")), float(moves["sandstorm-ground"]["dur"])), "Tempestade liga o +10%% por dur s (%s)" % W.get("sand_boost_t"))
	_check(W.get("kind") == "sand", "Tempestade põe o clima de areia")
	for idx: int in [ground, rock, steel]:
		_check(_near(float(W.call("sand_speed_of", idx, -1)), 1.1), "tipo %d ganha +10%%" % idx)
	_check(_near(float(W.call("sand_speed_of", fire, rock)), 1.1), "segundo tipo Pedra também ganha")
	_check(_near(float(W.call("sand_speed_of", fire, -1)), 1.0), "Fogo não ganha")
	# Jogador: Sandshrew (Terra) anda 10% mais; Charmander (Fogo) não.
	var sp0: int = p.get("species")
	var mon: Dictionary = load("res://scripts/stats.gd").call("mon_of", 27)
	_check((mon.get("types", []) as Array).has("ground"), "dex 27 é Terra")
	p.set("species", 27)
	var fast: float = p.call("speed_now")
	W.set("sand_boost_t", 0.0)
	var slow: float = p.call("speed_now")
	_check(_near(fast / slow, 1.1), "jogador Terra +10%% (%s)" % (fast / slow))
	p.set("species", 4)
	W.set("sand_boost_t", 10.0)
	fast = p.call("speed_now")
	W.set("sand_boost_t", 0.0)
	_check(_near(fast / float(p.call("speed_now")), 1.0), "jogador Fogo sem bônus")
	p.set("species", sp0)
	# Companheiro do time com tipo Terra também ganha.
	var ally: Object = load("res://scripts/run_ally.gd").new()
	ally.set("_ty_a", ground)
	W.set("sand_boost_t", 10.0)
	fast = ally.call("speed_now")
	W.set("sand_boost_t", 0.0)
	_check(_near(fast / float(ally.call("speed_now")), 1.1), "companheiro Terra +10%%")
	ally.free()
	# O bônus dura só o tempo do golpe, independe do clima acabar e é contado pelo WeatherRun.
	var wr := get_first_node_in_group("weather_run")
	var run := get_first_node_in_group("run")
	var state: Variant = run.get("state")
	run.set("state", "playing")
	W.set("sand_boost_t", 1.5)
	W.call("clear")
	_check(_near(float(W.get("sand_boost_t")), 1.5), "o fim do clima não zera o bônus")
	wr.call("_physics_process", 1.0)
	_check(_near(float(W.get("sand_boost_t")), 0.5), "o bônus conta o tempo (%s)" % W.get("sand_boost_t"))
	wr.call("_physics_process", 1.0)
	_check(_near(float(W.get("sand_boost_t")), 0.0), "o bônus acaba")
	run.set("state", state)
	W.call("clear")


func _map_marks() -> void:
	var W := load("res://scripts/weather.gd")
	var map := get_first_node_in_group("clearing_map")
	var wm: Node = map.get("weather_map")
	_check(wm != null, "ClearingMap tem o WeatherMap")
	if wm == null:
		return
	wm.set_process(false)
	var cfg: Dictionary = (W.get("cfg") as Dictionary)["map"]
	var terrain: ShaderMaterial = map.get("_terrain_mat")
	var tree: ShaderMaterial = map.get("_tree_mat")
	var deco: ShaderMaterial = map.get_node("Deco").get("_mat")
	var chans := {"snow": 0, "sun": 1, "sand": 2, "rain": 3}
	var keys := {"snow": "snow", "sun": "dry", "sand": "sand", "rain": "wet"}
	for k: String in chans:
		var c: int = chans[k]
		var t_in := float(cfg["%s_in" % keys[k]])
		var t_out := float(cfg["%s_out" % keys[k]])
		W.call("clear")
		wm.set("look", Vector4.ZERO)
		W.call("start", k, 600.0, true)
		wm.call("step", 1.0)
		var look: Vector4 = wm.get("look")
		_check(_near(look[c], 1.0 / t_in), "%s: acumula devagar (1 s → %s)" % [k, look[c]])
		_check(_near(look.x + look.y + look.z + look.w - look[c], 0.0), "%s: só a marca dele" % k)
		_check((terrain.get_shader_parameter("wx_look") as Vector4).is_equal_approx(look), "%s: chão recebe a marca" % k)
		_check((tree.get_shader_parameter("wx_look") as Vector4).is_equal_approx(look), "%s: árvores recebem a marca" % k)
		_check((deco.get_shader_parameter("wx_look") as Vector4).is_equal_approx(look), "%s: decoração recebe a marca" % k)
		for i in ceili(t_in) + 1:
			wm.call("step", 1.0)
		look = wm.get("look")
		_check(_near(look[c], 1.0), "%s: assenta por inteiro em %s s (%s)" % [k, t_in, look[c]])
		# A marca segue a intensidade: no meio da entrada ou da saída, só até lá.
		W.set("lvl", 0.5)
		for i in ceili(t_out) + 1:
			wm.call("step", 1.0)
		_check(_near((wm.get("look") as Vector4)[c], 0.5), "%s: segue a intensidade" % k)
		# O clima passou: volta a 0 em `*_out` s, não de uma vez.
		W.call("clear")
		wm.call("step", 1.0)
		look = wm.get("look")
		_check(_near(look[c], 0.5 - 1.0 / t_out), "%s: seca devagar (%s)" % [k, look[c]])
		for i in ceili(t_out):
			wm.call("step", 1.0)
		_check((wm.get("look") as Vector4) == Vector4.ZERO, "%s: volta ao normal" % k)
		_check((terrain.get_shader_parameter("wx_look") as Vector4) == Vector4.ZERO, "%s: chão volta ao normal" % k)
	# A névoa não marca o cenário.
	W.call("start", "fog", 600.0, true)
	wm.call("step", 5.0)
	_check((wm.get("look") as Vector4) == Vector4.ZERO, "névoa não marca o chão")
	W.call("clear")
	wm.call("step", 5.0)


func _fog() -> void:
	var W := load("res://scripts/weather.gd")
	var WM := load("res://scripts/weather_map.gd")
	var map := get_first_node_in_group("clearing_map")
	var wm: Node = map.get("weather_map")
	var mats: Array = wm.get("_horde_mats")
	_check(mats.size() >= 1, "material da horda ligado à névoa")
	if mats.is_empty():
		return
	var mat: ShaderMaterial = mats[0]
	var cfg: Dictionary = (W.get("cfg") as Dictionary)["map"]
	var p := get_first_node_in_group("player") as Node2D
	_check(_near(float(WM.get("fog")), 0.0), "sem névoa")
	_check(not bool(WM.call("fogged", p.global_position + Vector2(2000.0, 0.0))), "sem névoa ninguém some")
	W.call("start", "fog", 600.0, true)
	wm.call("step", 1.0)
	_check(_near(float(WM.get("fog")), 1.0 / float(cfg["fog_in"])), "névoa entra aos poucos")
	wm.call("step", float(cfg["fog_in"]))
	_check(_near(float(WM.get("fog")), 1.0), "névoa cheia")
	var u: Vector3 = mat.get_shader_parameter("wx_fog")
	_check(_near(u.z, 1.0) and Vector2(u.x, u.y).is_equal_approx(p.global_position), "horda recebe centro e força (%s)" % u)
	var r: Vector3 = mat.get_shader_parameter("wx_fog_r")
	_check(_near(r.x, float(cfg["fog_near"])) and _near(r.y, float(cfg["fog_far"])) and _near(r.z, float(cfg["fog_min"])), "raios da névoa do data (%s)" % r)
	var far := float(cfg["fog_far"])
	_check(bool(WM.call("fogged", p.global_position + Vector2(far + 10.0, 0.0))), "longe some")
	_check(not bool(WM.call("fogged", p.global_position + Vector2(far - 10.0, 0.0))), "perto fica à vista")
	# Chefes e elites são nós: o shader da horda é o único que lê a névoa.
	var src := FileAccess.get_file_as_string("res://shaders/horde_sheet.gdshader")
	_check(src.contains("wx_fog"), "a névoa está no shader da horda")
	W.call("clear")
	wm.call("step", float(cfg["fog_out"]) + 0.1)
	_check(_near(float(WM.get("fog")), 0.0) and _near((mat.get_shader_parameter("wx_fog") as Vector3).z, 0.0), "névoa some quando o clima passa")
	_check(not bool(WM.call("fogged", p.global_position + Vector2(2000.0, 0.0))), "depois da névoa todos à vista")
