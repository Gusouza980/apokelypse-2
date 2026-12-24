extends SceneTree

## Capturas das Ruínas de Alph (plano docs/plans/2026-12-24-johto.md, J3).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_ruins_of_alph.gd -- --out=/pasta [--only=a,b]
## Câmaras: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves` (MOVES), com o aviso, o golpe e a
## saída de cada palavra. As pranchas de docs/johto saem de tools/alph_sheet.py.

const SITE := "ruins_of_alph"
## Nome, lugar do jogador (px), quadros até a foto, preparo.
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 60), 170, ""],
	["letras", Vector2(-120, 30), 90, "typing"],
	["horda", Vector2(60, 40), 100, "horde"],
	["areia", Vector2(-60, -40), 60, "sand"],
	["luz", Vector2(0, 30), 100, "luz"],
	["peso", Vector2(0, 30), 100, "peso"],
	["eco", Vector2(0, 30), 100, "eco"],
	["cofre", Vector2(-1040, -960), 170, "vault"],
	["virada", Vector2(0, 40), 370, "curse"],
	["voo", Vector2(0, 40), 110, "curse"],
	["pedras", Vector2(-60, 60), 60, "rocks"],
	["kabuto", Vector2(-1040, -880), 90, ""],
	["aerodactyl", Vector2(1040, -880), 90, ""],
	["omanyte", Vector2(-1040, 700), 90, ""],
	["hooh", Vector2(1040, 700), 90, ""],
	["norte", Vector2(0, -900), 90, ""],
	["sul", Vector2(0, 900), 90, ""],
	["oeste", Vector2(-1040, -150), 90, ""],
	["coluna-atras", Vector2(-420, -290), 60, ""],
	["coluna-frente", Vector2(-420, -200), 60, ""],
	["mural-atras", Vector2(-1050, -520), 60, ""],
	["mural-frente", Vector2(-1056, -260), 60, ""],
]
## Golpes: nome, id no kit, deslocamento do núcleo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["raio", "raio", Vector2(-120, -110), Vector2(90, 90), [40, 66, 100, 150]],
	["chuva", "chuva", Vector2(-120, -110), Vector2(90, 90), [40, 66, 100, 190]],
	["anel", "anel", Vector2(-60, -120), Vector2(60, 60), [50, 100, 150, 240]],
	["onda", "onda", Vector2(-80, -60), Vector2(130, 90), [44, 90, 130, 210]],
	["muro", "muro", Vector2(-80, -120), Vector2(30, 80), [60, 130, 170, 260]],
	["olho", "olho", Vector2(-180, -60), Vector2(160, 40), [40, 78, 104, 170]],
	["abrigo", "olho", Vector2(120, 90), Vector2(490, 310), [60, 104]], # atrás do obelisco: o olhar para nele
	["fim", "fim", Vector2(0, -150), Vector2(-160, 10), [70, 190, 270, 330]],
	["quebra", "", Vector2(-40, -120), Vector2(60, 60), [20, 60, 100, 140]],
]

var _out := "user://alph"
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


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_spots = SHOTS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
		_moves = _moves or a == "--moves"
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


func _reset() -> void:
	_ev.call("_end_word")
	_ev.call("_clear_curse")
	_ev.set("rest", 0.0)
	_ev.set("hush", 0.0)
	_ev.set("typed", 0)
	_ev.set("asked", 0)
	var clean := PackedFloat32Array()
	clean.resize(40)
	_ev.set("sand", clean)
	_ev.set("rock_at", PackedVector2Array())
	_ev.set("rock_t", PackedFloat32Array())
	_ev.set("_next_curse", 1000.0)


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
		_reset()
		if mode in ["horde", "luz", "peso", "eco", "curse", "rocks", "sand"]:
			for k in 90:
				var a := Vector2.from_angle(k * 2.4) * (120.0 + k * 4.2)
				if AlphLayout.inside(at + a) and not Obstacles.blocks(at + a, 16.0):
					_horde.call("spawn", k % 24, at + a) # os dois primeiros tramos
		match mode:
			"typing":
				_ev.call("step", 0)
			"horde":
				_ev.call("step", 0)
			"sand":
				var level := PackedFloat32Array([0.2, 0.45, 1.0, 0.7, 1.0, 0.45, 0.2, 1.0])
				level.resize(40)
				_ev.set("sand", level)
			"luz", "peso", "eco":
				_ev.call("write", ["luz", "peso", "eco"].find(mode))
			"vault":
				_ev.set("dial", 1)
				_ev.call("write", 0)
			"curse", "rocks":
				if not bool(_ev.get("turned")):
					_ev.call("turn")
				_ev.set("_next_curse", 1000.0)
				_ev.call("begin_curse", 0)
				if mode == "rocks":
					_ev.call("_fire_curse", _player)
	if _wait < int(s[2]):
		_player.global_position = at
		if mode == "":
			_ev.set("pressed", 0) # quem está parado para a foto não escreve
			for i in int(_horde.get("count")) if _bare else 0:
				(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(3000, 0)
	if _wait >= int(s[2]):
		_shot(str(s[0]))
		_wait = 0
		_i += 1
		_horde.call("clear")
	return false


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
			_time(599.5)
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
	while _i < MOVES.size() and not _only.is_empty() and not _only.has(str(MOVES[_i][0])):
		_i += 1
	if _i >= MOVES.size():
		quit(0)
		return true
	var m := MOVES[_i]
	var f := _wait - 160
	if f < 0:
		body.global_position = c + (m[2] as Vector2)
		brain.set("_rest", 1.0e9)
		mech.set("rest", 0.0)
	_player.global_position = c + (m[3] as Vector2)
	if f == -30 and _i == 0:
		_shot("arena")
	if f == 0:
		if str(m[1]) == "":
			mech.call("_write", 0, gym)
		else:
			var kit := Gyms.legend_of(SITE).team[0].kit
			for k in kit.size():
				if kit[k].id == str(m[1]):
					brain.call("_kit_start", k)
	var at: Array = m[4]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s-%d" % [m[0], n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
			brain.call("halt")
			mech.call("clear_attack")
			mech.call("_end_word")
	return false
