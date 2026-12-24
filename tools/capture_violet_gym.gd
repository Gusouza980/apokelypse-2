extends SceneTree

## Capturas do Ginásio de Violet (plano docs/plans/2026-12-24-johto.md, J2).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_violet_gym.gd -- --out=/pasta [--only=a,b]
## Mapa: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena e golpes do Falkner: `--moves` (MOVES) e
## `--arena`. As pranchas de docs/johto saem de tools/violet_sheet.py.

const SITE := "violet_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo.
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 60), 90, ""],
	["aviso", Vector2(210, 60), 86, "warn-h"],
	["voo", Vector2(330, 60), 122, "ride-h"],
	["queda", Vector2(300, 60), 116, "horde-h"],
	["ninho", Vector2(560, 90), 90, ""],
	["voo-norte", Vector2(100, -270), 122, "ride-v"],
	["virada", Vector2(-240, -96), 150, "turn"],
	["norte", Vector2(-40, -760), 60, ""],
	["sul", Vector2(20, 760), 60, ""],
	["pipas", Vector2(-1010, -60), 60, ""],
	["poleiros", Vector2(1060, -20), 60, ""],
	["jardim", Vector2(-1000, -780), 60, ""],
	["observatorio", Vector2(1040, -790), 60, ""],
	["sementes", Vector2(-1020, 830), 60, ""],
	["obra", Vector2(1040, 800), 60, ""],
	["passarela", Vector2(560, -190), 60, ""],
	["nuvens", Vector2(1190, 40), 60, ""],
	["atras-pipas", Vector2(-990, 8), 60, ""],
	["atras-gaiola", Vector2(1110, -262), 60, ""],
	["atras-ave", Vector2(-80, -912), 60, ""],
	["atras-mastro", Vector2(-326, -4), 60, ""],
]

var _out := "user://violet"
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
## Golpes: nome, membro da equipe, id no kit, deslocamento do Pokémon e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["voz", 0, "echoed-voice", Vector2(-60, -60), Vector2(110, 60), [24, 46, 70, 100]],
	["bote", 0, "talon-pounce", Vector2(-190, -90), Vector2(70, 50), [16, 40, 53, 62]],
	["hipnose", 0, "owl-hypnosis", Vector2(-150, -30), Vector2(110, 40), [20, 48, 60, 76]],
	["broca", 1, "drill-beak", Vector2(-230, -110), Vector2(130, 90), [20, 44, 58, 80]],
	["bicadas", 1, "peck-fury", Vector2(-170, -80), Vector2(70, 60), [24, 48, 70, 100]],
	["cortante", 1, "razor-wind", Vector2(-180, -40), Vector2(150, 50), [16, 46, 66, 90]],
	["asa", 2, "steel-wing", Vector2(-170, -70), Vector2(80, 50), [24, 46, 54, 66]],
	["espinhos", 2, "spikes", Vector2(-170, -60), Vector2(80, 60), [20, 38, 60, 120]],
	["acos", 2, "steel-plumes", Vector2(-60, -50), Vector2(150, 60), [16, 50, 80, 110]],
	["rajada", 3, "gust", Vector2(-150, -40), Vector2(110, 40), [20, 40, 49, 60]],
	["brava", 3, "brave-bird", Vector2(-240, -110), Vector2(130, 90), [20, 44, 58, 80]],
	["danca", 3, "feather-dance", Vector2(-40, -40), Vector2(150, 70), [16, 50, 76, 110]],
	["furacao", 3, "hurricane", Vector2(-190, -70), Vector2(80, 60), [24, 48, 80, 150]],
	["alto", 3, "high-flight", Vector2(60, -110), Vector2(150, 60), [50, 100, 160, 230, 352, 378, 398, 412]],
]
const ARENA: Array[Array] = [["centro", Vector2(0, 90)], ["norte", Vector2(-120, -540)], ["sul", Vector2(120, 580)], ["leste", Vector2(540, 120)]]
## Na arena, depois do passeio: tiques do aviso, do sopro, do voo que acerta e do Exposto.
const WIND_AT: Array[int] = [40, 96, 128, 134, 142, 170]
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


func _hall_tick() -> bool:
	while _i < _spots.size() and not _only.is_empty() and not _only.has(str(_spots[_i][0])):
		_i += 1
	if _i >= _spots.size():
		quit(0)
		return true
	var s := _spots[_i]
	var mode := str(s[3])
	var at: Vector2 = s[1]
	if _wait == 1:
		_put(at)
		_ev.call("_rest")
		_ev.set("_t", 1000.0)
		if mode != "":
			for k in 90:
				var p := at + Vector2.from_angle(k * 2.4) * (110.0 + k * 3.6)
				if int(_ev.call("cell", p)) == 1 and not Obstacles.blocks(p, 16.0):
					_horde.call("spawn", k % 24, p) # os dois primeiros tramos
		if mode == "turn":
			_ev.call("turn")
		if mode != "":
			_ev.call("start", 1 if mode.ends_with("v") else 0)
			if mode.begins_with("horde") or mode.begins_with("ride"):
				_ev.set("_t", 0.9)
	if mode.begins_with("ride") and _wait < 74 or mode.begins_with("horde") or mode.begins_with("warn"):
		_player.global_position = at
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
	var f := _wait - 160
	if f < 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		mech.set("_t", 1.0e9 if int(mech.get("phase")) == 0 else 0.0)
	_player.global_position = c + (m[4] as Vector2)
	if f == 0:
		mech.set("_t", 1.0e9)
		(brain.get("hazards") as LegendHazards).clear()
		var kit := Gyms.legend_of(SITE).team[_member].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
	var at: Array = m[5]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s-%d" % [m[0], n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
	return false


func _arena_tick(c: Vector2, mech: Node, body: Node2D, brain: Node) -> bool:
	brain.set("_rest", 1.0e9)
	if _i < ARENA.size():
		mech.set("_t", 1.0e9)
		var at: Vector2 = ARENA[_i][1]
		_player.global_position = c + at
		body.global_position = c + at * 0.5 + Vector2(130, -90)
		if _wait >= (190 if _i == 0 else 45):
			_shot("arena-" + str(ARENA[_i][0]))
			_i += 1
			_wait = 0
		return false
	if _wait == 1: # corrente deitada, para o leste, com o Pokémon do outro lado do vão
		mech.set("_sign", [1.0, -1.0] as Array[float])
		mech.call("start", 0, false, 1.7, 4.0)
	if _wait < 100:
		_player.global_position = c + Vector2(190, 10)
	if _wait < 134:
		body.global_position = c + Vector2(410, 0)
	var n := WIND_AT.find(_wait)
	if n >= 0:
		_shot("arena-vento-%d" % n)
	if _wait == 200: # fúria: as duas correntes
		mech.call("start", 1, true, 1.7, 4.0)
	if _wait > 200:
		_player.global_position = c + Vector2(120, 120)
		body.global_position = c + Vector2(-140, -110)
	if _wait == 260 or _wait == 350:
		_shot("arena-furia-%d" % (0 if _wait == 260 else 1))
	if _wait > 350:
		quit(0)
		return true
	return false
