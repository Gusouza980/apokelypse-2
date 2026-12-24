extends SceneTree

## Capturas do Lago da Fúria (plano docs/plans/2026-12-24-johto.md, J10).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_lake_of_rage.gd -- --out=/pasta [--only=a,b]
## Mapa: nomes em SHOTS (o preparo diz a maré). `--at=x,y;x,y`: lugares soltos, na baixa, sem HUD nem horda (`--level=0.6`: outro
## nível). Arena: `--moves` (MOVES do Gyarados, com aviso, golpe e saída). As pranchas de docs/johto saem de tools/rage_sheet.py.

const SITE := "lake_of_rage"
## Nome, lugar do jogador (px), quadros até a foto, preparo: low, high, up (aviso de subida), down (aviso de descida), rise; com h, a horda.
const SHOTS: Array[Array] = [
	["aquece", Vector2(0, 60), 900, "low"], # o aviso de conquista da sessão nova passa aqui
	["chegada", Vector2(0, 60), 100, "low"],
	["chegada-cheia", Vector2(0, 60), 100, "high"],
	["barcos", Vector2(-770, -400), 70, "low"],
	["barcos-cheia", Vector2(-770, -400), 70, "high"],
	["barcos-aviso", Vector2(-770, -400), 70, "up"],
	["pinheiros", Vector2(760, -390), 70, "low"],
	["vila", Vector2(-760, 520), 70, "low"],
	["rocket", Vector2(820, 610), 70, "low"],
	["rocket-cheia", Vector2(820, 610), 70, "high"],
	["cais", Vector2(20, -480), 70, "high"],
	["margem", Vector2(60, 960), 70, "low"],
	["desliga", Vector2(800, -404), 110, "lowx"],
	["desligada", Vector2(800, -404), 260, "lowx"],
	["horda", Vector2(-330, -130), 100, "lowh"],
	["horda-aviso", Vector2(-420, -170), 90, "uph"],
	["horda-cheia", Vector2(60, 120), 110, "highh"],
	["onda", Vector2(-560, -260), 150, "rise"],
	["desce", Vector2(-420, -170), 90, "downh"],
	["atras", Vector2(-250, -152), 60, "low"],
	["atras-barco", Vector2(-640, -560), 60, "low"],
]
## Golpes: nome, id no kit, maré da arena, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["arena-baixa", "", 0, Vector2(120, -330), Vector2(0, 120), [20]],
	["arena-aviso", "", 1, Vector2(120, -330), Vector2(-150, 210), [100]],
	["arena-cheia", "", 3, Vector2(-250, 300), Vector2(0, 60), [40]],
	["arena-desce", "", 4, Vector2(-250, 300), Vector2(0, 60), [70]],
	["encalha", "", 5, Vector2(-250, 300), Vector2(-60, 90), [60]],
	["jato", "hydro-jet", 3, Vector2(-330, 210), Vector2(60, 40), [40, 70]],
	["jato-pedra", "hydro-jet", 0, Vector2(400, 60), Vector2(60, 50), [70]],
	["boca", "jaws", 0, Vector2(-260, -120), Vector2(60, 60), [40, 58, 96]],
	["cauda", "tail-wave", 0, Vector2(-300, 0), Vector2(60, 100), [40, 88, 118]],
	["redemoinho", "whirls", 3, Vector2(-330, 210), Vector2(-40, 100), [45, 130]],
	["dragao", "dragon-rage", 0, Vector2(-300, 60), Vector2(90, 60), [40, 90, 150]],
	["salto", "lake-leap", 0, Vector2(-300, 60), Vector2(60, 160), [35, 110, 190, 222]],
	["raio", "hyper-beam", 0, Vector2(-300, -30), Vector2(150, -40), [70, 130, 220]],
]

const INTRO: Array[int] = [100, 200, 236, 300, 345]

var _out := "user://rage"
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
var _level := RageLayout.LOW
var _shown := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_spots = SHOTS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
		if a == "--moves":
			_moves = true
		if a.begins_with("--level="):
			_level = float(a.trim_prefix("--level="))
		if a.begins_with("--at="):
			_spots.clear()
			_bare = true
			for s in a.trim_prefix("--at=").split(";"):
				var v := s.split(",")
				_spots.append(["at_%s_%s" % [v[0], v[1]], Vector2(float(v[0]), float(v[1])), 60, ""])



func _physics_process(_d: float) -> bool:
	_wait += 1
	if _run != null and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	for ui in root.find_children("*", "", true, false) if _wait % 10 == 0 else []:
		if ui.has_method("bind_held") and ui.has_method("cancel") and bool(ui.call("is_open")):
			ui.call("cancel") # quem cai deixa objeto: fica com os que tem
	if not _ready_scene:
		_boot()
		return false
	return _final_tick() if _moves else _hall_tick()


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
	while _i < _spots.size() and not _only.is_empty() and not _only.has(str(_spots[_i][0])) and str(_spots[_i][0]) != "aquece":
		_i += 1
	if _i >= _spots.size():
		quit(0)
		return true
	var s := _spots[_i]
	var mode := str(s[3])
	var at: Vector2 = s[1]
	if _wait == 1:
		_put(at)
		_prepare(mode, at)
	if not mode.ends_with("x") and mode != "rise":
		_player.global_position = at
	if not mode.ends_with("h"):
		for i in int(_horde.get("count")):
			(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(5000, 0)
	if _wait >= int(s[2]):
		_shot(str(s[0]))
		_wait = 0
		_i += 1
		_horde.call("clear")
	return false


## Põe a maré na parte pedida, com o nível assentado.
func _prepare(mode: String, at: Vector2) -> void:
	var low := not (mode.begins_with("high") or mode.begins_with("down"))
	var lv := (_level if mode == "" else RageLayout.LOW) if low else RageLayout.HIGH
	RageLayout.set_level(lv)
	_ev.set("signal_on", true)
	_ev.set("carried", false)
	_ev.set("next_level", RageLayout.HIGH if low else RageLayout.LOW)
	_ev.set("phase", {"low": 0, "": 0, "lowh": 0, "lowx": 0, "up": 1, "uph": 1, "rise": 1, "high": 3, "highh": 3, "down": 4, "downh": 4}[mode])
	_ev.set("left", {"up": 3.4, "uph": 3.4, "down": 2.6, "downh": 2.6, "rise": 0.4}.get(mode, 22.0))
	_ev.set("_dry", at)
	if mode.ends_with("h"):
		for k in 110:
			var a := Vector2.from_angle(k * 2.4) * (110.0 + k * 4.4)
			var q := at + a
			if RageLayout.inside(q) and not Obstacles.blocks(q, 16.0) and (RageLayout.depth(q) < 0.0 or k % 3 == 0):
				_horde.call("spawn", k % 24, q)


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
			(load("res://scripts/rage_tide.gd").get("antennas_off") as Array).assign([0, 2])
			_time(599.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		if INTRO.has(_wait) and _only.is_empty() or _only.has("entrada") and INTRO.has(_wait):
			_shot("entrada-%d" % INTRO.find(_wait))
		if _wait == INTRO[-1] + 2:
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
	while _i < MOVES.size() and not _only.is_empty() and not _only.has(str(MOVES[_i][0])):
		_i += 1
	if _i >= MOVES.size():
		quit(0)
		return true
	var m := MOVES[_i]
	var f := _wait - 40
	var part := int(m[2])
	if f <= 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		mech.set("phase", part)
		mech.set("level", RageLayout.HIGH if part in [3, 4, 5] else RageLayout.LOW)
		mech.set("_from_level", RageLayout.HIGH)
		mech.set("next_level", RageLayout.LOW if part >= 3 else RageLayout.HIGH)
		mech.set("left", [30.0, 4.0, 3.0, 30.0, 2.5, 0.6][part])
	_player.global_position = c + (m[4] as Vector2)
	_player.set("velocity", Vector2.ZERO)
	body.set("hold_t", 0.2)
	if f == 0:
		var kit := Gyms.legend_of(SITE).team[0].kit
		for k in kit.size():
			if kit[k].id == str(m[1]):
				brain.call("_kit_start", k)
	var at: Array = m[5]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s-%d" % [m[0], n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
			brain.call("halt")
			mech.call("clear_attack")
			mech.set("beached", 0.0)
	return false
