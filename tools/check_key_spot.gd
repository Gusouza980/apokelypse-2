extends SceneTree

## Dentes de Ouro enterrados na Floresta de Viridian (plano 2026-12-22-kanto-mapas-secretos, 6.2).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_key_spot.gd
## Confere: só existem com Fuchsia vencido; chão livre alcançável a pé do começo, sem altar nem baú; o brilho aparece a 500 px;
## sair antes desfaz; 3 s no anel cavam; o item vale na hora e abre a Zona Safari.

const SITE := "viridian_forest"
const TEETH := "gold_teeth"

var _scene: Node
var _run: Node
var _horde: Node2D
var _player: Node2D
var _step := 0
var _wait := 0
var _ticks := 0
var _fail := ""
var _seen: Dictionary = {}


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")


func _open(site: String) -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", site)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(site))
	cfg.set("dex", 4)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _begin(site: String) -> void:
	_run = _scene.get_node("RunDirector")
	_horde = _scene.get_node("Horda") as Node2D
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(site), SiteTheme.current()))
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED


func _at(t: float) -> void:
	for m in [240, 360, 480]:
		(_run.get("_mark_done") as Dictionary)[m] = true
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[passo %d] %s" % [_step, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_key_spot: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true


func _reach(goal: Vector2i) -> bool:
	const Gen := preload("res://scripts/world_gen.gd")
	Gen.configure(SiteTheme.of(SITE))
	for b in range(-2, 3):
		for a in range(-2, 3):
			if Gen.terrain(goal.x + a, goal.y + b) != Gen.FLOOR or Gen.is_tree(goal.x + a, goal.y + b):
				return false
	if Gen.special_at(goal.x, goal.y) >= 0 or Gen.chest_at(goal.x, goal.y, 4.0) >= 0:
		return false
	var seen := {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var i := 0
	while i < queue.size():
		var c := queue[i]
		i += 1
		if c == goal:
			return true
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			var k := c + d
			if absi(k.x) > 125 or absi(k.y) > 60 or seen.has(k) or Gen.terrain(k.x, k.y) != Gen.FLOOR or Gen.is_tree(k.x, k.y):
				continue
			seen[k] = true
			queue.append(k)
	return false


func _process(_delta: float) -> bool:
	_wait += 1
	_ticks += 1
	if _ticks > 2500:
		_check(false, "preso neste passo")
		return _finish()
	var sv: Node = root.get_node("SaveGame")
	match _step:
		0:
			sv.call("use_memory_defaults")
			var it := KeyItems.of(TEETH)
			_check(it.dig_s > 0.0 and _reach(it.spot_tile), "o ponto é chão livre e alcançável")
			_check(not KeyItems.can_find(sv.call("data"), TEETH, SITE, 100.0), "sem Fuchsia não existe")
			_check(not Regions.is_open(sv.call("data"), "safari_zone"), "a Safari começa fechada")
			Regions.record_win(sv.call("data"), "fuchsia_gym", "normal", 1000)
			_check(Regions.rumors(sv.call("data"), "safari_zone") == [it.rumor], "Fuchsia dá o boato")
			_open(SITE)
			_next()
		1:
			if _wait < 5:
				return false
			_begin(SITE)
			_at(30.0)
			var spots := get_nodes_in_group("key_spot")
			_check(spots.size() == 1, "um ponto enterrado: %d" % spots.size())
			if spots.is_empty():
				return _finish()
			_seen["spot"] = spots[0]
			_player.global_position = spots[0].global_position + Vector2(560, 0)
			_next()
		2:
			if _wait < 5:
				return false
			_check(not (_seen["spot"] as Node2D).visible, "longe não brilha")
			_player.global_position = (_seen["spot"] as Node2D).global_position + Vector2(300, 0)
			_next()
		3:
			if _wait < 5:
				return false
			_check((_seen["spot"] as Node2D).visible and float(_seen["spot"].get("dug")) == 0.0, "a 300 px brilha, sem cavar")
			_player.set("magnet", 0.0)
			_next()
		4:
			if _wait <= 90:
				_player.global_position = (_seen["spot"] as Node2D).global_position + Vector2(20, 0)
				return false
			if _wait == 91:
				_seen["dug"] = float(_seen["spot"].get("dug"))
				_check(float(_seen["dug"]) > 0.4 and float(_seen["dug"]) < 0.6, "metade em 1,5 s: %s" % _seen["dug"])
				_player.global_position += Vector2(200, 0)
			if _wait < 130:
				return false
			_check(float(_seen["spot"].get("dug")) < float(_seen["dug"]), "sair desfaz")
			_next()
		5:
			if is_instance_valid(_seen["spot"]):
				_player.global_position = (_seen["spot"] as Node2D).global_position + Vector2(20, 0)
				_seen["at"] = (_seen["spot"] as Node2D).global_position
				return false
			_player.global_position = _seen["at"]
			if not KeyItems.has(sv.call("data"), TEETH) and _wait < 400:
				return false
			_check(KeyItems.has(sv.call("data"), TEETH) and (_run.get("found_keys") as Array).has(TEETH), "o item vale na hora")
			_check(Regions.is_open(sv.call("data"), "safari_zone"), "a Safari abre: %s" % Regions.lock_reason(sv.call("data"), "safari_zone"))
			return _finish()
	return false
