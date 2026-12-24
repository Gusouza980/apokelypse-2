extends SceneTree

## Capturas do Ginásio de Cianwood (plano docs/plans/2026-12-24-johto.md, J8).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_cianwood_gym.gd -- --out=/pasta [--only=a,b]
## Mapa: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena e golpes do Chuck: `--moves` (MOVES) e
## `--arena`. As pranchas de docs/johto saem de tools/cianwood_sheet.py.

const SITE := "cianwood_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo ("horde": com a horda; "open0"/"open1": solta o leito no quadro 1; "N": quadros
## que a cheia já andou; "break": comportas quebradas).
const SHOTS: Array[Array] = [
	["chegada", Vector2(16, 60), 60, ""],
	["represa", Vector2(16, -640), 60, "full"],
	["alavanca", Vector2(-240, -600), 24, "full"],
	["aviso", Vector2(720, 200), 60, "open1-horde"],
	["cheia", Vector2(560, 60), 204, "open1-horde"],
	["cheia-oeste", Vector2(-760, 60), 300, "open0-horde"],
	["comporta", Vector2(-200, -600), 112, "open0"],
	["curva", Vector2(-900, -420), 170, "open0"],
	["levado", Vector2(688, 200), 230, "open1-free"],
	["carga", Vector2(-800, -480), 60, ""],
	["entrega", Vector2(600, 330), 266, "open1"],
	["foz", Vector2(688, 860), 300, "open1-horde"],
	["virada", Vector2(40, 100), 200, "break-horde"],
	["bambuzal", Vector2(-1180, -500), 60, ""],
	["treino", Vector2(-860, 420), 60, ""],
	["patio", Vector2(80, 480), 60, ""],
	["praia", Vector2(-700, 780), 60, ""],
	["rochedo", Vector2(1000, -520), 60, ""],
	["leste", Vector2(1080, 160), 60, ""],
	["ponte", Vector2(688, 640), 262, "open1"],
	["atras-gongo", Vector2(40, -690), 60, ""],
	["atras-rocha", Vector2(40, 640), 60, ""],
	["atras-saco", Vector2(100, -262), 60, ""],
	["atras-bambu", Vector2(-1310, 80), 60, ""],
]
## Golpes: nome, membro da equipe, id no kit, deslocamento do Pokémon e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["carate", 0, "karate-chop", Vector2(-10, -90), Vector2(0, 70), [36, 54, 66]],
	["pedra", 0, "rock-tomb", Vector2(0, -90), Vector2(20, 70), [26, 62]],
	["cruzado", 0, "cross-chop", Vector2(-120, -90), Vector2(20, 70), [30, 56, 60]],
	["pioes", 1, "spinning-tops", Vector2(0, -60), Vector2(20, 90), [30, 76]],
	["giratoria", 1, "rolling-kick", Vector2(-240, -70), Vector2(100, 60), [34, 66]],
	["ciclone", 1, "sand-cyclone", Vector2(-60, -90), Vector2(90, 80), [40, 86]],
	["agulhas", 2, "pin-missile", Vector2(0, -90), Vector2(20, 70), [24, 66]],
	["megachifre", 2, "megahorn", Vector2(-240, -80), Vector2(100, 50), [34, 66]],
	["chifres", 2, "ground-horns", Vector2(0, -90), Vector2(20, 70), [40, 58]],
	["bolhas", 3, "bubble-spiral", Vector2(0, -90), Vector2(20, 70), [26, 80]],
	["punho", 3, "dynamic-punch", Vector2(-60, -90), Vector2(20, 60), [36, 58, 70]],
	["mergulho", 3, "waterfall-dive", Vector2(40, -160), Vector2(60, 60), [40, 150, 445, 480]],
	["encalhe", 3, "waterfall-dive", Vector2(100, -160), Vector2(130, 60), [190, 262]],
	["tambor", 3, "belly-drum", Vector2(0, -60), Vector2(20, 90), [40, 110]],
	["aviso", 0, "", Vector2(-224, -60), Vector2(-60, 60), [40, 84]],
	["derrubado", 0, "", Vector2(-224, 40), Vector2(-60, 60), [154, 170]],
]
const ARENA: Array[Array] = [["centro", Vector2(0, 90)], ["norte", Vector2(-120, -520)], ["sul", Vector2(120, 540)], ["leste", Vector2(520, 120)]]

var _out := "user://cianwood"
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
		(_scene.get_node("HUD") as CanvasLayer).visible = not _bare and (mode.contains("horde") or str(s[0]) == "chegada")
		(_ev.get("hud") as CanvasLayer).visible = not _bare
		_horde.call("clear")
		_ev.set("phase", PackedInt32Array([0, 0]))
		_ev.set("cargo", PackedInt32Array([0, 2]))
		_ev.set("riding", PackedFloat32Array([-1, -1]))
		_ev.set("damp", PackedFloat32Array([0, 0]))
		_ev.set("turned", mode.contains("break"))
		_ev.set("_auto", 0.3 if mode.contains("break") else 0.0)
		_ev.set("next_bed", 1)
		_ev.set("_brim", 0.0)
		_ev.set("level", 3.0 if mode != "" else 1.4)
		if mode.contains("horde"):
			for k in 190:
				var p := at + Vector2.from_angle(k * 2.4) * (70.0 + k * 3.0)
				if CianwoodLayout.inside(p) and not Obstacles.blocks(p, 16.0):
					_horde.call("spawn", k % 24, p) # os dois primeiros tramos
		if mode.begins_with("open"):
			_ev.call("open", int(mode[4]))
	if not mode.contains("free"):
		_player.global_position = at
	if not mode.contains("horde"):
		_horde.call("clear")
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
	brain.set("_rest", 1.0e9)
	if f < 0:
		if _wait == 1:
			mech.call("reset")
			mech.set("_rage", false)
		body.global_position = c + (m[3] as Vector2)
	if name == "encalhe" and f >= 200:
		_player.global_position = (mech.get("post_at") as PackedVector2Array)[2] + Vector2(-10, 60)
	else:
		_player.global_position = c + (m[4] as Vector2)
	if str(m[2]) == "" and f < 140:
		body.global_position = c + (m[3] as Vector2)
	if f == 0 and str(m[2]) == "":
		mech.call("open", 0)
	if f == 0:
		(brain.get("hazards") as LegendHazards).clear()
		var kit := Gyms.legend_of(SITE).team[_member].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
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
	if _i >= ARENA.size():
		quit(0)
		return true
	var at: Vector2 = ARENA[_i][1]
	_player.global_position = c + at
	body.global_position = c + at * 0.5 + Vector2(130, -90)
	if _wait >= (190 if _i == 0 else 60):
		_shot("arena-" + str(ARENA[_i][0]))
		_i += 1
		_wait = 0
	return false
