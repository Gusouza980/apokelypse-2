extends SceneTree

## Visual dos golpes de Inseto e da Infestação (plano 2026-12-05-golpes-inseto, T4), no que dá para conferir sem tela:
## cada um dos 9 golpes (e as 5 evoluções) põe o seu desenho nos sistemas de efeito, com o tamanho da área que acerta;
## o enxame cobre exatamente os infestados vivos (horda e chefe), some com a horda guardada; o fio do dano repartido
## nasce no repasse e respeita o limite por tique; o desenho não gasta RNG de jogo.
## Uso: godot --headless --path . --script res://tools/check_infest_t4.gd

const BIG := 100000.0
## Carregados depois dos autoloads (um preload aqui compilaria antes deles).
var Fx: Variant
var BugFx: Variant
var Area: Variant

var _fail := ""
var _tick := 0
var _done := false
var _scene: Node
var _player: Node2D
var _horde: Node
var _combat: Node
var _moves: Dictionary
var _steps: Array = []
var _queue: Array = []
var _start := 0
var _t: Array[int] = []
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
		Fx = load("res://scripts/fire_fx.gd")
		BugFx = load("res://scripts/bug_fx.gd")
		Area = load("res://scripts/area_system.gd")
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_combat = root.get_node("Combat")
		_player.set("dev_god", true)
		_player.set("aim_mouse", false)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("FaseFacil").queue_free()
		_scene.get_node("RunDirector").set("state", "stress")
		_queue = [
			[[1, _bite.bind(false)], [2, _bite_seen.bind(false)]],
			[[1, _bite.bind(true)], [2, _bite_seen.bind(true)]],
			[[1, _horn], [2, _horn_seen]],
			[[1, _buzz.bind(false)], [2, _buzz_seen.bind(false)]],
			[[1, _buzz.bind(true)], [2, _buzz_seen.bind(true)]],
			[[1, _web.bind(false)], [3, _web_live.bind(false)], [40, _web_step], [42, _web_pop]],
			[[1, _web.bind(true)], [3, _web_live.bind(true)]],
			[[1, _needles], [4, _needle_look], [13, _needle_hit]],
			[[1, _wind], [2, _wind_seen]],
			[[1, _twin], [2, _twin_seen.bind(0)], [9, _twin_seen.bind(1)]],
			[[1, _beam.bind(false)], [3, _beam_seen.bind(false)]],
			[[1, _beam.bind(true)], [3, _beam_seen.bind(true)]],
			[[1, _uturn.bind(false)], [2, _uturn_seen.bind(false)]],
			[[1, _uturn.bind(true)], [2, _uturn_seen.bind(true)]],
			[[1, _swarm], [3, _swarm_seen], [4, _swarm_kill], [6, _swarm_less], [7, _swarm_stash], [9, _swarm_hidden]],
			[[1, _links], [2, _links_seen], [3, _links_many], [4, _links_cap]],
			[[1, _no_rng]],
		]
	_player.set("aim", 0.0)
	if _steps.is_empty():
		if _queue.is_empty() or _fail != "":
			if _fail != "":
				push_error(_fail)
				quit(1)
			else:
				print("INFEST_T4_OK")
				quit()
			_done = true
			return true
		_clear()
		_start = _tick
		_steps = (_queue.pop_front() as Array).duplicate()
	while not _steps.is_empty() and _tick - _start >= int(_steps[0][0]):
		(_steps.pop_front()[1] as Callable).call()
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _near(a: float, b: float, tol := 0.5) -> bool:
	return absf(a - b) <= tol


func _move(id: String, evolved := false) -> Dictionary:
	var m: Dictionary = (_moves[id] as Dictionary).duplicate(true)
	if evolved:
		(load("res://scripts/move_bag.gd") as GDScript).call("apply_mods", m, m["evo_mods"])
		m["evolved"] = true
	m["cat"] = ""
	return m


func _cast(m: Dictionary) -> void:
	_player.set("aim", 0.0)
	if str(m["kind"]) == "projectile":
		_shots().call("fire", m, _player.global_position, 0.0, float(m["dmg"]), Color.WHITE, 0)
	else:
		_sys().call("cast", m, _player, float(m["dmg"]), Color.WHITE)


## Efeito vivo do FireFx do tipo `kind`: [tamanho, extra, posição, ângulo] do mais novo, ou [] se não há.
func _fx(kind: int) -> Array:
	var host: Node = Fx._inst
	if host == null:
		return []
	var layer: Object = (host.get("_layers") as Array)[Fx.LAYER_OF[kind]]
	var mode: float = Fx.MODE_OF[kind]
	for k in range(int(layer.get("count")) - 1, -1, -1):
		if absf(float((layer.get("mode") as PackedFloat32Array)[k]) - mode) < 0.01:
			return [(layer.get("size") as PackedVector2Array)[k], (layer.get("extra") as PackedFloat32Array)[k],
				(layer.get("from") as PackedVector2Array)[k], (layer.get("angle") as PackedFloat32Array)[k]]
	return []


func _bite(evo: bool) -> void:
	_put(Vector2(50, 0))
	_cast(_move("bug-bite", evo))


func _bite_seen(evo: bool) -> void:
	var m := _move("bug-bite", evo)
	var r := float(m["radius"])
	var e := _fx(Fx.BG_BITE)
	_check(not e.is_empty(), "Picada sem mandíbulas")
	if e.is_empty():
		return
	_check(_near((e[0] as Vector2).x, (r + 10.0) * 2.0), "Picada: o desenho não tem o raio do golpe: %s" % e[0])
	var half := minf(float(m["arc"]), TAU) * 0.5
	_check(_near(float(e[1]), half + (10.0 if evo else 0.0), 0.01), "Picada: arco/evolução no desenho: %s" % e[1])


func _horn() -> void:
	_put(Vector2(100, 0))
	_cast(_move("megahorn"))


func _horn_seen() -> void:
	var m: Vector2 = Area.horn_metrics(80.0)
	var f: Dictionary = root.get_node("Balance").get("shapes")
	var lead := float(f["horn_body"]) + float(f["horn_lead"])
	for kind in [Fx.BG_HORN, Fx.BG_G_HORN]:
		var e := _fx(kind)
		_check(not e.is_empty(), "Megachifre sem desenho (%d)" % kind)
		if e.is_empty():
			return
		var size: Vector2 = e[0]
		_check(_near(size.x, m.x + 24.0) and _near(size.y, (m.y + 8.0) * 2.0), "Megachifre: quad %s, faixa %s" % [size, m])
		_check(_near(float(e[1]), float(f["horn_taper"]), 0.001), "Megachifre: afinamento %s" % e[1])
		var mid := _player.global_position + Vector2(lead + m.x * 0.5, 0.0)
		var lift: float = Area.LIFT if kind == Fx.BG_HORN else 0.0
		_check((e[2] as Vector2).distance_to(mid - Vector2(0, lift)) < 0.5, "Megachifre fora da faixa: %s, esperado %s" % [e[2], mid])


func _buzz(evo: bool) -> void:
	_put(Vector2(40, 0))
	_cast(_move("bug-buzz", evo))


func _buzz_seen(evo: bool) -> void:
	var r := float(_move("bug-buzz", evo)["radius"])
	var e := _fx(Fx.BG_BUZZ)
	_check(not e.is_empty() and _near((e[0] as Vector2).x, (r + 10.0) * 2.0) and _near(float(e[1]), 1.0 if evo else 0.0),
		"Zumbido: desenho do raio %s (evoluído %s): %s" % [r, evo, e])


func _web(evo: bool) -> void:
	_put(Vector2(200, 0))
	_cast(_move("string-shot", evo))


func _web_live(evo: bool) -> void:
	var live: Object = _sys().get("_live_bug_ground")
	var want := int(_move("string-shot", evo)["count"])
	_check(live != null and int(live.get("shown")) == want, "Teia: %d teias vivas desenhadas, esperado %d" % [int(live.get("shown")) if live else -1, want])
	if live == null:
		return
	var buf: PackedFloat32Array = live.get("buf")
	var r := float(_move("string-shot", evo)["radius"])
	_check(_near(buf[0] * Fx.QUAD_PX, (r + 6.0) * 2.0) and buf[11] == 30.0, "Teia: tamanho %s, raio %s" % [buf[0] * Fx.QUAD_PX, r])
	_check((buf[10] >= 100.0) == evo, "Teia evoluída no desenho: %s" % buf[10])


func _web_step() -> void:
	var spots: PackedVector2Array = _sys().get("at")
	_t = [_put(spots[0] - _player.global_position)]


func _web_pop() -> void:
	var e := _fx(Fx.BG_WEB_POP)
	_check(not e.is_empty() and _near((e[0] as Vector2).x, (56.0 + 10.0) * 2.0) and _near(float(e[1]), 0.0),
		"Teia pisada: estouro no raio 56: %s" % [e])


func _needles() -> void:
	_put(Vector2(70, 0))
	_cast(_move("pin-missile"))


func _needle_look() -> void:
	var looks: PackedInt32Array = _shots().get("look")
	_check(int(_shots().get("count")) > 0 and looks[0] == 34, "Míssil de Espinhos sem a agulha (visual 34)")


func _needle_hit() -> void:
	_check(not _fx(Fx.BG_NEEDLE).is_empty(), "agulha sem desenho de acerto")


func _wind() -> void:
	_put(Vector2(60, 0))
	_cast(_move("silver-wind"))


func _wind_seen() -> void:
	var e := _fx(Fx.F_GUST)
	_check(not e.is_empty() and _near((e[0] as Vector2).x, 120.0 * 2.0 + 16.0) and _near(float(e[1]), 2.4, 0.01)
		and Fx.LAYER_OF[Fx.F_GUST] == Fx.LAYER_OF[Fx.BG_BITE], "Vento Prateado: %s" % [e])


func _twin() -> void:
	_cast(_move("twinneedle"))


func _twin_seen(n: int) -> void:
	var f: Dictionary = root.get_node("Balance").get("shapes")
	var side := -1.0 if n == 0 else 1.0
	var spot := _player.global_position + Vector2(float(f["sting_fwd"]), float(f["sting_side"]) * side)
	var e := _fx(Fx.F_STAB)
	var r := float(f["sting_radius"])
	_check(not e.is_empty() and (e[2] as Vector2).distance_to(spot - Vector2(0, Area.LIFT)) < 0.5 and _near(float(e[1]), r)
		and _near((e[0] as Vector2).x, (r + 16.0) * 2.0), "Agulha Dupla, picada %d fora do ponto %s: %s" % [n + 1, spot, e])


func _beam(evo: bool) -> void:
	_put(Vector2(150, 0))
	_cast(_move("signal-beam", evo))


func _beam_seen(evo: bool) -> void:
	var sys := _sys()
	_check(int(sys.get("_beam_used")) == 1, "Feixe Sinal sem raio desenhado")
	var vis: PackedFloat32Array = sys.get("_vis")
	var kinds: PackedInt32Array = sys.get("kind")
	var found := false
	for i in int(sys.get("count")):
		if kinds[i] == Area.SWEEP:
			found = true
			_check(vis[i] == (1.0 if evo else 0.0), "Feixe Sinal evoluído no desenho: %s" % vis[i])
	_check(found, "Feixe Sinal não ficou vivo")


func _uturn(evo: bool) -> void:
	_put(Vector2(60, 0))
	_player.set("_hurt_cd", 0.0)
	_cast(_move("u-turn", evo))


func _uturn_seen(evo: bool) -> void:
	var m := _move("u-turn", evo)
	var length := _player.global_position.x
	var w := float(m["width"])
	for kind in [Fx.BG_UTURN, Fx.BG_G_UTURN]:
		var e := _fx(kind)
		_check(not e.is_empty() and _near((e[0] as Vector2).x, length + w * 2.0) and _near((e[0] as Vector2).y, w * 2.6),
			"Ida e Volta: faixa de %s × %s: %s" % [length, w, e])
	var top := _fx(Fx.BG_UTURN)
	_check(not top.is_empty() and _near(float(top[1]), 1.0 if evo else 0.0), "Ida e Volta evoluída no desenho")


## Grade de inimigos e um chefe; todos ligados em grupos de 12.
func _swarm() -> void:
	_t.clear()
	for y in range(-3, 4):
		for x in range(-6, 7):
			if absi(x) > 1 or absi(y) > 1:
				_t.append(_put(Vector2(x * 34, y * 30)))
	var inf: Object = _combat.get("infest")
	for k in range(0, _t.size(), 4):
		inf.call("apply", _t[k], 12)
	_boss = _make_boss(Vector2(0, -160))
	inf.call("apply", _combat.call("ref_of", _boss), 3)


func _infested() -> int:
	var inf: Object = _combat.get("infest")
	var n := 0
	for k in int(inf.call("group_count")):
		n += int(inf.call("size_of", inf.call("live_group", k)))
	return n


func _bug() -> Node:
	return BugFx._inst


func _swarm_seen() -> void:
	var n := _infested()
	_check(n >= 60, "poucos infestados no teste: %d" % n)
	_check(_bug() != null and int(_bug().call("swarm_count")) == n, "enxame em %d de %d infestados" % [int(_bug().call("swarm_count")) if _bug() else -1, n])
	# O chefe (nó) também tem enxame: o quad dele está em volta do corpo.
	var buf: PackedFloat32Array = _bug().get("_swarm_buf")
	var boss_ok := false
	for k in int(_bug().call("swarm_count")):
		var at := Vector2(buf[k * 12 + 3], buf[k * 12 + 7])
		if at.distance_to(_boss.global_position) < 60.0 and buf[k * 12 + 11] == 40.0:
			boss_ok = true
	_check(boss_ok, "chefe infestado sem enxame")


func _swarm_kill() -> void:
	var hps: PackedFloat64Array = _horde.get("hp")
	for k in 5:
		var i := int(_horde.call("index_of", _t[k * 4]))
		_horde.call("hurt", i, hps[i] * 2.0, "teste")


func _swarm_less() -> void:
	var n := _infested()
	_check(int(_bug().call("swarm_count")) == n, "depois das mortes: enxame %d, infestados %d" % [int(_bug().call("swarm_count")), n])


func _swarm_stash() -> void:
	_horde.call("set_stashed", true)


func _swarm_hidden() -> void:
	# Com a horda guardada, só o chefe fica com enxame.
	_check(int(_bug().call("swarm_count")) == 1, "horda guardada ainda com enxame: %d" % int(_bug().call("swarm_count")))
	_horde.call("set_stashed", false)
	_boss.queue_free()


func _links() -> void:
	_t.clear()
	for k in 12:
		_t.append(_put(Vector2.from_angle(float(k) * 0.52) * 60.0))
	_combat.get("infest").call("apply", _t[0], 12)
	var i := int(_horde.call("index_of", _t[0]))
	_horde.call("hurt", i, 10.0, "teste")


func _links_seen() -> void:
	_check(_bug() != null and int(_bug().call("link_count")) == 11, "fio do dano repartido: %d fios, esperado 11" % (int(_bug().call("link_count")) if _bug() else -1))


func _links_many() -> void:
	# Num tique só, três repasses de 11: o limite por tique segura em LINK_PER_TICK novos.
	for k in 3:
		_horde.call("hurt", int(_horde.call("index_of", _t[k + 1])), 10.0, "teste")


func _links_cap() -> void:
	_check(int(_bug().call("link_count")) <= 11 + BugFx.LINK_PER_TICK, "fios novos num tique passaram do limite: %d" % int(_bug().call("link_count")))


## O desenho não gasta RNG de jogo: o enxame, os fios, as teias e as camadas rodam vários quadros sem mudar o estado.
func _no_rng() -> void:
	for k in 12:
		_put(Vector2.from_angle(float(k) * 0.52) * 60.0)
	_cast(_move("string-shot", true))
	var rng: Node = root.get_node("Rng")
	var before := []
	for name in ["combat", "horde", "loot"]:
		var r: Variant = rng.get(name)
		before.append((r as RandomNumberGenerator).state if r is RandomNumberGenerator else 0)
	_combat.get("infest").call("apply", _first_ref(), 12)
	for k in 5:
		_bug().call("_process", 1.0 / 60.0)
		_sys().call("_draw_webs")
		(Fx._inst as Node).call("_process", 1.0 / 60.0)
	var k := 0
	for name in ["combat", "horde", "loot"]:
		var r: Variant = rng.get(name)
		if r is RandomNumberGenerator:
			_check((r as RandomNumberGenerator).state == before[k], "o desenho gastou o RNG %s" % name)
		k += 1


func _first_ref() -> int:
	return (_horde.get("handle") as PackedInt32Array)[0]


## Chefe como no check_infest_t1: um wild_enemy parado (nó), com muita vida.
func _make_boss(at: Vector2) -> Node2D:
	var boss := Node2D.new()
	boss.set_script(load("res://scripts/wild_enemy.gd"))
	_scene.add_child(boss)
	var cast: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/wild_easy.json"))
	var info: Dictionary
	for entry: Dictionary in (cast["species"] if cast is Dictionary else cast):
		if int(entry.get("dex", 0)) == 19:
			info = entry.duplicate()
	info["hp"] = BIG
	boss.call("setup", info)
	boss.global_position = _player.global_position + at
	boss.set_process(false)
	return boss


func _sys() -> Node:
	return (load("res://scripts/area_system.gd") as GDScript).call("of", self)


func _shots() -> Node:
	return (load("res://scripts/shot_system.gd") as GDScript).call("of", self)


func _clear() -> void:
	_player.global_position = Vector2.ZERO
	_player.set("crit_chance", 0.0)
	_sys().set("count", 0)
	_sys().set("_pend_n", 0)
	_shots().set("count", 0)
	_horde.call("clear")
	_horde.call("tick", 0.0)
	_horde.get("shots").call("clear")
	_combat.get("infest").call("reset")
	if Fx._inst:
		for layer: Object in (Fx._inst.get("_layers") as Array):
			layer.set("count", 0)
	if BugFx._inst:
		BugFx._inst.set("_link_n", 0)


func _put(at: Vector2) -> int:
	var h := int(_horde.call("spawn", int(_horde.call("species_index", 19)), _player.global_position + at))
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
