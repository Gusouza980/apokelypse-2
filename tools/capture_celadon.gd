extends SceneTree

## Capturas do jardim da Erika, a horda do Ginásio de Celadon (plano 2026-12-28-celadon-visual). Precisa de janela.
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_celadon.gd -- --out=/pasta
##   [--only=lugares,horda,profundidade,azaleia] [--spot=X,Y;X,Y] (px de mundo; só esses lugares) [--wide] (câmera recuada)

const FRAMES := 50 ## quadros depois do salto, para o fluxo da janela e a câmera assentarem
const HORDE_FRAMES := 240
const CROWD := 190
var site := "celadon_gym"
var layout: Script = CeladonLayout ## quem dá as peças (capture_fuchsia troca)
var _out := "user://"
var _only := "lugares,horda,profundidade,azaleia"
var _wide := false
var _scene: Node
var _run: Node
var _player: Node2D
var _step := 0
var _wait := 0
var _queue: Array[Dictionary] = []
var _hidden: Array[CanvasLayer] = []


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		elif a.begins_with("--only="):
			_only = a.trim_prefix("--only=")
		elif a == "--wide":
			_wide = true
		elif a.begins_with("--spot="):
			_only = ""
			for q in a.trim_prefix("--spot=").split(";"):
				_queue.append({"name": "spot_%s" % q.replace(",", "_"), "at": Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1)))})
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")


func _plan() -> void:
	CeladonLayout.begin()
	if _only.contains("lugares"):
		_queue.append({"name": "chegada", "at": Vector2(0, 20)})
		var seen: Dictionary = {}
		for r in range(1, 4): # um pátio de cada conjunto, do mais perto ao mais longe
			for ry in range(-r, r + 1):
				for rx in range(-r, r + 1):
					var n := CeladonLayout.node(rx, ry)
					if n.z >= 0 and not seen.has(n.z):
						seen[n.z] = true
						_queue.append({"name": "conjunto_%d" % n.z, "at": Vector2(n.x * 32 + 16, n.y * 32 + (190 if n.z == 5 else 70))})
		_queue.append({"name": "bosque", "at": _find(func(t: Vector2i) -> bool: return WorldGen.is_tree(t.x, t.y) and CeladonLayout.land_at(t.x, t.y) > 0.9) + Vector2(60, 60)})
		_queue.append({"name": "musgo", "at": _find(func(t: Vector2i) -> bool: return WorldGen.is_tree(t.x, t.y) and CeladonLayout.land_at(t.x, t.y) < -0.9) + Vector2(60, 60)})
		_queue.append({"name": "lago", "at": _find(func(t: Vector2i) -> bool: return WorldGen.terrain(t.x, t.y) == WorldGen.LIQUID and WorldGen.terrain(t.x + 5, t.y + 3) == WorldGen.LIQUID and WorldGen.terrain(t.x - 3, t.y) == WorldGen.LIQUID)})
	if _only.contains("azaleia"):
		_queue.append({"name": "azaleia", "at": _find(func(t: Vector2i) -> bool: return CeladonLayout.relic(t.x, t.y).z == CeladonLayout.SceneryCells.AZALEA)})
	if _only.contains("profundidade"):
		for id: int in [CeladonLayout.Piece.TORII, CeladonLayout.Piece.PERGOLA, CeladonLayout.Piece.GLASSHOUSE, CeladonLayout.Piece.WEEPING, CeladonLayout.Piece.BAMBOO, CeladonLayout.Piece.SAKURA]:
			var foot := _piece(id)
			var side := 60.0 if id == CeladonLayout.Piece.TORII else (74.0 if id == CeladonLayout.Piece.PERGOLA else 0.0)
			for d: Array in [["atras", -52.0], ["encostado", -22.0 if id != CeladonLayout.Piece.GLASSHOUSE else -34.0], ["frente", 26.0]]:
				_queue.append({"name": "prof_%d_%s" % [id, d[0]], "at": foot + Vector2(side, d[1]), "still": true})
	if _only.contains("horda"):
		_queue.append({"name": "horda_a", "at": Vector2(0, 20), "horde": true})
		var n := CeladonLayout.node(-1, 0)
		_queue.append({"name": "horda_b", "at": Vector2(n.x * 32 + 16, n.y * 32 + 150), "horde": true})


func _find(ok: Callable) -> Vector2:
	for r in range(10, 90):
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				if maxi(absi(x), absi(y)) == r and ok.call(Vector2i(x, y)):
					return Vector2(x * 32 + 16, y * 32 + 16)
	return Vector2.ZERO


func _piece(id: int) -> Vector2:
	var best := Vector2.INF
	for cy in range(-4, 4):
		for cx in range(-4, 4):
			var c: SafariLayout.Chunk = layout.chunk(cx, cy)
			for o in range(0, c.buf.size(), PlotSheet.STRIDE):
				var at := Vector2(c.buf[o + 10], c.buf[o + 11])
				if int(c.buf[o + 8]) == id and at.length() < best.length():
					best = at
	return best


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT %s %s" % [name, _player.global_position])


func _hud(on: bool) -> void:
	if on:
		for l in _hidden:
			l.visible = true
		_hidden.clear()
	elif _hidden.is_empty():
		for l in root.find_children("*", "CanvasLayer", true, false):
			if (l as CanvasLayer).visible and (l as CanvasLayer).layer > 0:
				_hidden.append(l)
				(l as CanvasLayer).visible = false


func _process(_delta: float) -> bool:
	_wait += 1
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", site)
			cfg.set("mode", "normal")
			cfg.set("threat", Regions.threat_of(site))
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 5:
				return false
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_scene.get_node("Horda").call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(site), SiteTheme.current()))
			_run.set("state", "playing")
			_run.set("xp_next", 1000000000)
			_plan()
			_next_spot()
		2:
			var cur := _queue[0]
			var horde := bool(cur.get("horde", false))
			if cur.get("still", false):
				_player.global_position = cur["at"]
			if not horde and _wait < FRAMES - 2:
				_clear_horde()
			if horde and _wait == HORDE_FRAMES - 90:
				_crowd()
			if _wait < (HORDE_FRAMES if horde else FRAMES):
				return false
			_shot(cur["name"])
			_queue.pop_front()
			if _queue.is_empty():
				quit()
				return true
			_next_spot()
	return false


func _next_spot() -> void:
	var cur := _queue[0]
	_player.global_position = cur["at"]
	_scene.find_child("ClearingMap", true, false).call("warp_to", _player.global_position)
	var cam := root.get_camera_2d()
	if cam != null:
		cam.reset_smoothing()
		if _wide:
			cam.zoom = Vector2(0.5, 0.5)
	_hud(bool(cur.get("horde", false)))
	if cur.get("horde", false): # minuto 3: relógio e HUD do meio da run
		for m in [240, 360, 480]:
			(_run.get("_mark_done") as Dictionary)[m] = true
		if float(_run.get("time")) < 200.0:
			_run.set("time", 200.0)
			_run.set("_mark_cursor", 200.0)
	_step = 2
	_wait = 0


## Horda cheia de uma vez, num anel que fecha até a foto.
func _crowd() -> void:
	var horde := _scene.get_node("Horda")
	var map := _scene.find_child("ClearingMap", true, false)
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for i in CROWD:
		var at := _player.global_position + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(150.0, 720.0) * Vector2(1.0, 0.7)
		if not bool(map.call("solid", at)):
			horde.call("spawn", rng.randi() % int(horde.call("species_count")), at, 40.0)


func _clear_horde() -> void:
	var horde := _scene.get_node("Horda")
	if horde.has_method("clear"):
		horde.call("clear")
