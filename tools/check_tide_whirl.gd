extends SceneTree

## Carta das Marés no redemoinho de Cerulean (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_tide_whirl.gd
## Confere: abre na hora, na margem de um lago, na distância dos dados; fecha sozinho; o segundo puxa o jogador, dá o item na
## hora e abre as Ilhas Espuma; o boato vem de Cinnabar; com o item não nasce outro.

const SITE := "cerulean_gym"
const ITEM := "tide_chart"
const ISLES := "seafoam_islands"
const Gen := preload("res://scripts/world_gen.gd")

var _scene: Node
var _run: Node
var _player: Node2D
var _whirl: Node2D
var _step := 0
var _wait := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 2500:
		_check(false, "preso neste passo")
		return _finish()
	if _run != null and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	var sv: Node = root.get_node("SaveGame")
	match _step:
		0:
			sv.call("use_memory_defaults")
			Regions.record_win(sv.call("data"), "cinnabar_gym", "normal", 1000)
			KeyItems.ensure()
			_check(Regions.rumors(sv.call("data"), ISLES) == [KeyItems.of(ITEM).rumor], "Cinnabar dá o boato")
			Regions.record_win(sv.call("data"), SITE, "normal", 1000)
			_check(not Regions.is_open(sv.call("data"), ISLES), "as Ilhas começam fechadas")
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("dex", 4)
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_next()
		1:
			if _wait < 5:
				return false
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_run.set("state", "playing")
			_run.set("xp_next", 1000000000)
			for other in ["Elite", "Rift"]:
				var n := _run.get_node_or_null(other)
				if n != null:
					n.process_mode = Node.PROCESS_MODE_DISABLED
			_whirl = get_first_node_in_group("tide_whirl") as Node2D
			_check(_whirl != null, "o redemoinho existe na run")
			if _whirl == null:
				return _finish()
			_run.set("time", 149.0)
			_next()
		2:
			if not bool(_whirl.get("open")):
				_check(float(_run.get("time")) < 160.0, "não abriu aos 150 s")
				return false if _fail == "" else _finish()
			_open_ok()
			_run.set("time", 176.0)
			_whirl.set("left", 0.5)
			_next()
		3:
			if _wait < 60:
				return false
			_check(not bool(_whirl.get("open")) and not KeyItems.has(sv.call("data"), ITEM), "fecha sozinho e não dá o item")
			for m in [240, 360, 480]:
				(_run.get("_mark_done") as Dictionary)[m] = true
			_run.set("time", 299.5)
			_run.set("_mark_cursor", 299.5)
			_next()
		4:
			if not bool(_whirl.get("open")):
				return false
			_open_ok()
			_player.global_position = _whirl.get("shore")
			_next()
		5:
			if not KeyItems.has(sv.call("data"), ITEM) and _wait < 200:
				return false
			_check(KeyItems.has(sv.call("data"), ITEM) and (_run.get("found_keys") as Array).has(ITEM), "o redemoinho dá a carta na hora")
			_check(Regions.is_open(sv.call("data"), ISLES), "as Ilhas abrem: %s" % Regions.lock_reason(sv.call("data"), ISLES))
			(load("res://scripts/tide_whirl.gd") as GDScript).call("place", _scene, SITE)
			_next()
		6:
			if _wait < 5:
				return false
			_check(get_nodes_in_group("tide_whirl").is_empty(), "com a carta não nasce outro")
			return _finish()
	return false


func _open_ok() -> void:
	var s: Vector2 = _whirl.get("shore")
	var d := s.distance_to(_player.global_position)
	_check(d > 480.0 and d < 920.0, "distância da margem: %.0f" % d)
	_check(Gen.terrain(floori(s.x / 32.0), floori(s.y / 32.0)) == Gen.FLOOR, "a margem é chão")
	var w: Vector2 = _whirl.get("pool")
	_check(Gen.terrain(floori(w.x / 32.0), floori(w.y / 32.0)) == Gen.LIQUID, "o redemoinho fica na água")


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[passo %d] %s" % [_step, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_tide_whirl: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true
