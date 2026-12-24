extends SceneTree

## Ilhas Espuma, a fase (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3). A luta é do check_seafoam_boss.gd.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_seafoam.gd
## Confere: terreno (chegada e galeria ligadas a pé, trilho das pedras livre); a pedra anda empurrada e represa (o canal vira
## chão de gelo, a corrente de baixo enfraquece); inverter no gelo leva ~0,35 s; a horda não entra no canal; o gelo fino
## racha em 3 e derruba, menos perto de chefe; a galeria tem baú, arrasta e devolve; a maré devolve antes do final.

const SITE := "seafoam_islands"
const Gen := preload("res://scripts/world_gen.gd")

var _scene: Node
var _run: Node
var _player: Node2D
var _tide: Node
var _step := 0
var _wait := 0
var _fail := ""
var _seen: Dictionary = {}


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _walk(from: Vector2i, half: int, dry: bool) -> Dictionary:
	var out := {from: true}
	var queue: Array[Vector2i] = [from]
	while not queue.is_empty():
		var t: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
			var n := t + d
			if out.has(n) or maxi(absi(n.x - from.x), absi(n.y - from.y)) > half:
				continue
			var k := Gen.terrain(n.x, n.y)
			if k == Gen.FLOOR or (k == Gen.LIQUID and not dry):
				out[n] = true
				queue.append(n)
	return out


func _layout() -> void:
	var land := _walk(Vector2i.ZERO, 60, true)
	for i in 3:
		var a := SeafoamLayout.ROCK_FROM[i]
		var b := SeafoamLayout.ROCK_TO[i]
		_check(SeafoamLayout.canal_of(floori(b.x / 32.0), floori(b.y / 32.0)) == i, "a pedra %d para no canal dela" % i)
		var out := (a - b).normalized()
		_check(land.has(Vector2i(((a + out * 48.0) / 32.0).floor())), "pedra %d alcançável a pé" % i)
		for k in 9: # do começo até a margem
			var p := a.lerp(b, float(k) / 8.0)
			if SeafoamLayout.canal_of(floori(p.x / 32.0), floori(p.y / 32.0)) < 0:
				for off: Vector2 in [Vector2(26, 26), Vector2(-26, 26), Vector2(26, -26), Vector2(-26, -26)]:
					_check(Gen.terrain(floori((p.x + off.x) / 32.0), floori((p.y + off.y) / 32.0)) != Gen.WALL, "trilho %d com muro" % i)
	var g := SeafoamLayout.GALLERY
	var cave := _walk(g + SeafoamLayout.LANDING, 60, false)
	_check(cave.has(g + SeafoamLayout.EXIT) and cave.has(g + SeafoamLayout.PRIZE), "a galeria liga queda, prêmio e subida")
	_check(cave.size() > 600 and cave.size() < 3000, "a galeria é fechada: %d" % cave.size())
	var thin := 0
	for y in range(-40, 40):
		for x in range(-60, 60):
			thin += int(SeafoamLayout.ground(x, y) == SeafoamLayout.G_THIN)
	_check(thin > 100, "gelo fino perto da chegada: %d" % thin)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 1500:
		_check(false, "preso neste passo")
	if _fail != "":
		return _finish()
	if _run != null and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("threat", Regions.threat_of(SITE))
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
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
			for m in [240, 360, 480]:
				(_run.get("_mark_done") as Dictionary)[m] = true
			_time(60.0)
			_tide = _run.get_node("Event")
			_check(_tide != null and (_tide.get("rocks") as Array).size() == 3, "3 pedras")
			_layout()
			var rock := (_tide.get("rocks") as Array)[1] as Node2D
			_player.global_position = rock.global_position + Vector2(46, 0)
			_key(KEY_A, true)
			_next()
		2: # empurra a pedra do leste andando de verdade
			var rock := (_tide.get("rocks") as Array)[1] as Node2D
			if not bool(rock.get("done")):
				return false
			_key(KEY_A, false)
			_check(_wait > 150 and _wait < 330, "tempo de empurrão: %d quadros" % _wait)
			_check(int(_tide.call("dam_count")) == 1 and Gen.terrain(23, 10) == Gen.FLOOR and Gen.terrain(23, -12) == Gen.LIQUID, "rio abaixo seca, rio acima não")
			_check(is_equal_approx(MapFx.push[MapFx.tile_code[SeafoamLayout.G_DEEP]].x, 84.0), "corrente de baixo: %s" % MapFx.push[MapFx.tile_code[SeafoamLayout.G_DEEP]])
			_check(MapFx.slip_s[MapFx.code_at(Vector2(23.5, 10.5) * 32.0)] > 0.0, "o canal seco escorrega")
			_player.global_position = Vector2(23.5, 14.5) * 32.0
			_next()
		3: # inverte a direção em cima do gelo
			if _wait == 1:
				_key(KEY_S, true)
			if _wait == 45:
				_seen["v"] = (_player.get("velocity") as Vector2).y
				_check(float(_seen["v"]) > 20.0, "anda no gelo: %s" % _seen["v"])
				_key(KEY_S, false)
				_key(KEY_W, true)
			if _wait < 46:
				return false
			var v := (_player.get("velocity") as Vector2).y
			if v > -0.97 * float(_seen["v"]):
				return false
			_key(KEY_W, false)
			_check(_wait - 45 >= 15 and _wait - 45 <= 27, "inverter no gelo: %d quadros" % (_wait - 45))
			_next()
		4: # a horda não entra no canal; quem nada entra
			var up := Vector2(0, -1)
			var at := Vector2(16.0, -11 * 32.0 + 2.0)
			var wild: GDScript = load("res://scripts/wild_enemy.gd") # em tempo de execução: usa autoloads
			var step: Vector2 = wild.call("free_step", at, up, 120.0, false, 0.05)
			_check(Gen.terrain(floori((at + step).x / 32.0), floori((at + step).y / 32.0)) != Gen.LIQUID, "selvagem de terra entrou no canal")
			var swim: Vector2 = wild.call("free_step", at, up, 120.0, false, 0.05, true)
			_check(swim.y < -1.0, "quem nada atravessa: %s" % swim)
			_player.global_position = _thin_px()
			_next()
		5:
			if int(_tide.get("falls")) == 0:
				_check(_wait < 200, "o gelo não cedeu")
				return false
			_check(_wait > 40, "racha antes de abrir: %d quadros" % _wait)
			_next()
		6:
			if not bool(_tide.get("below")) or _wait < 90:
				return false
			_check(_player.global_position.distance_to(SeafoamLayout.gallery_px(SeafoamLayout.LANDING)) < 40.0, "cai na galeria")
			_check(is_equal_approx(float(get_first_node_in_group("atmosphere").get("dark_goal")), 0.6), "a galeria é escura")
			var chests := 0
			for c in get_nodes_in_group("chest"):
				chests += int((c as Node2D).global_position.distance_to(SeafoamLayout.gallery_px(SeafoamLayout.PRIZE)) < 40.0)
			_check(chests == 1, "um baú: %d" % chests)
			_player.global_position = SeafoamLayout.gallery_px(Vector2i(-8, 0))
			_seen["x"] = _player.global_position.x
			_next()
		7:
			if _wait < 60:
				return false
			var dx := _player.global_position.x - float(_seen["x"])
			_check(dx > 60.0 and dx < 100.0, "a corrente arrasta: %.0f px em 1 s" % dx)
			_player.global_position = SeafoamLayout.gallery_px(SeafoamLayout.EXIT)
			_next()
		8:
			if bool(_tide.get("below")):
				return false
			_check(int(_tide.get("climbs")) == 1 and _player.global_position.length() < 3000.0, "a subida devolve à superfície")
			var t := Vector2i((_player.global_position / 32.0).floor())
			_check(Gen.terrain(t.x, t.y) == Gen.FLOOR and SeafoamLayout.ground(t.x, t.y) != SeafoamLayout.G_THIN, "volta para chão firme")
			_time(589.0) # a menos de 14 s do final: o gelo aguenta
			_player.global_position = _thin_px()
			_next()
		9:
			if _wait < 120:
				return false
			_check(int(_tide.get("falls")) == 1, "perto do chefe o gelo aguenta")
			_time(500.0)
			_tide.call("fall")
			_next()
		10:
			if not bool(_tide.get("below")):
				return false
			_time(587.0)
			_next()
		11:
			if bool(_tide.get("below")):
				return false
			_check(int(_tide.get("climbs")) == 2, "a maré devolve antes do final")
			return _finish()
	return false


## Tile de gelo fino inteiro no lago do norte.
func _thin_px() -> Vector2:
	for y in range(-32, -18):
		for x in range(-5, 12):
			if SeafoamLayout.ground(x, y) == SeafoamLayout.G_THIN and not (_tide.get("cracks") as Dictionary).has(Vector2i(x, y)):
				return (Vector2(x, y) + Vector2(0.5, 0.5)) * 32.0
	_check(false, "sem gelo fino")
	return Vector2.ZERO


func _key(code: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = down
	Input.parse_input_event(ev)


func _time(t: float) -> void:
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
		print("check_seafoam: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true
