extends SceneTree

## Capturas do Ginásio de Goldenrod (plano docs/plans/2026-12-24-johto.md, J5).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_goldenrod_gym.gd -- --out=/pasta [--only=a,b]
## Mapa: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena e golpes da Whitney: `--moves` (MOVES) e
## `--arena`. As pranchas de docs/johto saem de tools/goldenrod_sheet.py.

const SITE := "goldenrod_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo.
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 60), 90, ""],
	["mira", Vector2(60, 40), 92, "aim"],
	["rola", Vector2(60, 90), 172, "roll"],
	["horda", Vector2(-120, 60), 196, "roll-horde"],
	["vitrine-trinca", Vector2(-420, -420), 30, "case-direct"],
	["vitrine-quebra", Vector2(-420, -420), 80, "case-bank"],
	["virada", Vector2(0, 60), 112, "turn"],
	["batida", Vector2(0, 150), 26, "crash"],
	["palco", Vector2(0, -820), 60, ""],
	["discos", Vector2(-1090, -780), 60, ""],
	["butique", Vector2(1050, -780), 60, ""],
	["pelucias", Vector2(-1100, -80), 60, ""],
	["leiteria", Vector2(1100, -80), 60, ""],
	["jogos", Vector2(-1080, 720), 60, ""],
	["ginasio", Vector2(1080, 720), 60, ""],
	["entrada", Vector2(0, 820), 60, ""],
	["quiosque", Vector2(0, -480), 60, ""],
	["atras-escada", Vector2(-120, -1000), 60, ""],
	["atras-pelucia", Vector2(-1220, -346), 60, ""],
	["atras-pilar", Vector2(-384, -384), 60, ""],
	["atras-balcao", Vector2(1326, 276), 60, ""],
	["atras-disco", Vector2(-1000, -510), 60, ""],
]
## Golpes: nome, membro da equipe, id no kit, deslocamento do Pokémon e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["canto", 0, "sing", Vector2(0, -60), Vector2(130, 110), [44, 92, 120]],
	["lua", 0, "moonblast", Vector2(-40, -60), Vector2(160, 90), [36, 54, 70]],
	["punho", 0, "meteor-mash", Vector2(-180, -60), Vector2(100, 90), [34, 48, 58]],
	["mordida", 1, "crunch", Vector2(-120, 0), Vector2(60, 60), [38, 48, 60]],
	["cabecada", 1, "headbutt", Vector2(-240, 0), Vector2(150, 60), [40, 62, 84]],
	["briga", 1, "play-rough", Vector2(-60, -90), Vector2(120, 80), [40, 56, 76]],
	["raio", 2, "psybeam", Vector2(-240, -20), Vector2(130, 60), [40, 56, 70]],
	["pisao", 2, "stomp", Vector2(0, 0), Vector2(120, 80), [40, 57, 66]],
	["cauda", 2, "tail-heads", Vector2(-180, -60), Vector2(150, 80), [30, 58, 84]],
	["pancada", 3, "body-slam", Vector2(-180, -80), Vector2(90, 90), [36, 50, 60]],
	["atracao", 3, "attract", Vector2(-30, -30), Vector2(170, 110), [34, 64, 96]],
	["rolamento", 3, "rollout", Vector2(-200, 40), Vector2(60, 100), [50, 92, 130]],
	["leite", 3, "milk-drink", Vector2(0, 70), Vector2(150, -40), [60, 130]],
	["leite-quebra", 3, "milk-drink", Vector2(0, 70), Vector2(150, -40), [98, 106]],
	["pilar", 3, "rollout", Vector2(60, 180), Vector2(250, 120), [84, 96, 130]],
	["bola", 1, "", Vector2(-20, -40), Vector2(60, 130), [70, 126, 170]],
	["bola-tabela", 2, "", Vector2(40, -160), Vector2(150, 160), [90, 215, 262]],
	["furia", 3, "rollout", Vector2(-120, -120), Vector2(60, 120), [60, 100, 140]],
]
const ARENA: Array[Array] = [["centro", Vector2(0, 90)], ["norte", Vector2(-120, -520)], ["sul", Vector2(120, 540)], ["leste", Vector2(520, 120)]]

var _out := "user://goldenrod"
var _only: PackedStringArray = []
var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _horde: Node
var _i := 0
var _wait := 0
var _ready_scene := false
var _spots: Array[Array] = []
var _bare := false
var _moves := false
var _arena := false
var _member := -1


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_spots = SHOTS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
		_moves = _moves or a == "--moves"
		_arena = _arena or a == "--arena"
		if a.begins_with("--at="):
			_spots.clear()
			_bare = true
			for s in a.trim_prefix("--at=").split(";"):
				var v := s.split(",")
				_spots.append(["at_%s_%s" % [v[0], v[1]], Vector2(float(v[0]), float(v[1])), 60, ""])


func _process(_delta: float) -> bool:
	_wait += 1
	if _run != null and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if not _ready_scene:
		_boot()
		return false
	return _final_tick() if _moves or _arena else _hall_tick()


func _boot() -> void:
	if _scene == null:
		var cfg: Node = root.get_node("RunConfig")
		cfg.set("site", SITE)
		cfg.set("mode", "normal")
		cfg.set("threat", Regions.threat_of(SITE))
		cfg.set("dex", 4)
		root.get_node("SaveGame").call("use_memory_defaults")
		DirAccess.make_dir_recursive_absolute(_out)
		root.mode = Window.MODE_WINDOWED
		root.size = Vector2i(1280, 720)
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		_wait = 0
		return
	if _wait < 6:
		return
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_ev = _run.get_node("Event")
	_horde = get_first_node_in_group("horde")
	# Sem a tela de carga, quem sorteia o elenco é a ferramenta.
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	_horde.call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_time(70.0)
	_ready_scene = true
	_wait = 0
	if _bare:
		(_scene.get_node("HUD") as CanvasLayer).visible = false


func _time(t: float) -> void:
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _put(at: Vector2) -> void:
	_player.global_position = at
	get_first_node_in_group("clearing_map").call("warp_to", at)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


func _balls() -> Array:
	return _ev.get("balls") as Array


func _hall_tick() -> bool:
	while _i < _spots.size() and not _only.is_empty() and not _only.has(str(_spots[_i][0])):
		_i += 1
	if _i >= _spots.size():
		quit(0)
		return true
	var s := _spots[_i]
	var mode := str(s[3])
	var at: Vector2 = s[1]
	var balls := _balls()
	if _wait == 1:
		_put(at)
		(_scene.get_node("HUD") as CanvasLayer).visible = not _bare and (mode != "" or str(s[0]) == "chegada")
		for b: GoldenrodBall in balls:
			b.position = Vector2(0, -420)
			b.rest(0.0, 1000.0)
		if mode.ends_with("horde") or mode == "turn" or mode == "crash" or mode == "aim":
			for k in 110:
				var p := at + Vector2.from_angle(k * 2.4) * (90.0 + k * 3.4)
				if GoldenrodLayout.inside(p) and not Obstacles.blocks(p, 16.0):
					_horde.call("spawn", k % 24, p) # os dois primeiros tramos
	if _wait == 2:
		match mode:
			"aim", "roll", "roll-horde":
				balls[0].position = at + Vector2(330, -150)
				_ev.call("start", at)
			"case-direct", "case-bank":
				balls[0].position = Vector2(-500, -470) if mode == "case-direct" else Vector2(-300, -592)
				balls[0].aim(Vector2(-704, -592))
				balls[0].launch()
				if mode == "case-bank":
					balls[0].level = 1
				balls[0].t = 0.0
			"turn", "crash":
				if balls.size() == 1:
					_ev.call("turn")
				balls = _balls()
				balls[0].position = at + Vector2(-330, -120)
				balls[1].position = at + Vector2(330, -110)
				if mode == "turn":
					_ev.call("start", at)
				else:
					for k in 2:
						balls[k].position = at + Vector2(-90 if k == 0 else 90, -60)
						balls[k].aim(at + Vector2(0, -60))
						balls[k].launch()
	if mode == "" and _wait < int(s[2]):
		_player.global_position = at
		if _bare:
			for i in int(_horde.get("count")):
				(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(3000, 0)
	if _wait >= int(s[2]):
		_shot(str(s[0]))
		_wait = 0
		_i += 1
	return false


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 479.0:
			_time(479.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		if _wait == 90:
			_shot("cartao")
			(gym.call("intro") as Node).call("skip")
		return false
	var body := gym.get("body") as Node2D if is_instance_valid(gym.get("body")) else null
	if str(gym.get("phase")) != "fight" or body == null:
		_wait = 0
		return false
	var c: Vector2 = (gym.get("arena") as Node2D).get("center")
	var mech: Node = (gym.get("arena") as Node).get("mechanic")
	var brain: Node = gym.get("brain")
	var weapons := _player.get_node_or_null("Combat")
	if weapons != null:
		weapons.process_mode = Node.PROCESS_MODE_DISABLED
	return _move_tick(gym, c, mech, body, brain) if _moves else _arena_tick(c, mech, body, brain)


func _swap(gym: Node, want: int) -> void:
	_member = want
	(gym.get("body") as Node).free()
	gym.call("_spawn", want)
	_wait = 0


func _move_tick(gym: Node, c: Vector2, mech: Node, body: Node2D, brain: Node) -> bool:
	while _i < MOVES.size() and not _only.is_empty() and not _only.has(str(MOVES[_i][0])):
		_i += 1
	if _i >= MOVES.size():
		quit(0)
		return true
	var m := MOVES[_i]
	if _member != int(m[1]):
		if _member < 0 and int(m[1]) == 0:
			_member = 0
			_wait = 0
		else:
			gym.set("phase", "swap")
			_swap(gym, int(m[1]))
		return false
	var name := str(m[0])
	var f := _wait - 160
	mech.set("_t", 1.0e9)
	brain.set("_rest", 1.0e9)
	if f < 0:
		if _wait == 1:
			mech.call("_clear")
			mech.set("_rage", name == "furia")
			mech.set("post_rest", PackedFloat32Array([0, 0, 0, 0]))
		body.global_position = c + (m[3] as Vector2)
	if f < 0 or str(m[2]) != "rollout":
		_player.global_position = c + (m[4] as Vector2)
	var toys: Array = mech.get("toys")
	if f == 0:
		mech.set("_boss_cd", 0.0)
		(brain.get("hazards") as LegendHazards).clear()
		var kit := Gyms.legend_of(SITE).team[_member].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
		if name.begins_with("bola") or name == "furia" or name == "leite-bola":
			mech.call("_throw", _player.global_position)
		if name == "bola":
			(toys[0] as Node2D).position = c + Vector2(-240, -420)
		elif name == "bola-tabela":
			(toys[0] as Node2D).position = c + Vector2(-460, 40)
	if name.begins_with("bola"): # o alvo fica onde a bola passa: direto, ou depois da batida
		var pts := (toys[0] as GoldenrodBall).path.points
		if (toys[0] as GoldenrodBall).state == GoldenrodBall.AIM and pts.size() > 2:
			body.global_position = pts[0].lerp(pts[1], 0.4) if name == "bola" else pts[1].lerp(pts[2], 0.45)
	if name == "leite-quebra" and f == 90:
		brain.set("_op_hp", 1.0e9)
	var at: Array = m[5]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s-%d" % [name, n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
	return false


func _arena_tick(c: Vector2, mech: Node, body: Node2D, brain: Node) -> bool:
	brain.set("_rest", 1.0e9)
	mech.set("_t", 1.0e9)
	if _i >= ARENA.size():
		quit(0)
		return true
	var at: Vector2 = ARENA[_i][1]
	_player.global_position = c + at
	body.global_position = c + at * 0.5 + Vector2(130, -90)
	if _wait >= (190 if _i == 0 else 45):
		_shot("arena-" + str(ARENA[_i][0]))
		_i += 1
		_wait = 0
	return false
