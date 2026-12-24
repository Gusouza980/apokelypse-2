extends SceneTree

## Capturas do Ginásio de Ecruteak (plano docs/plans/2026-12-24-johto.md, J7).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_ecruteak_gym.gd -- --out=/pasta [--only=a,b]
## Mapa: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena e golpes do Morty: `--moves` (MOVES) e
## `--arena`. As pranchas de docs/johto saem de tools/ecruteak_sheet.py.

const SITE := "ecruteak_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo ("lit": as velas de perto acesas; "dark": apagadas; "-horde": com a horda).
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 60), 60, "dark"],
	["acesa", Vector2(90, -30), 70, ""],
	["abrindo", Vector2(90, -30), 17, ""],
	["horda-escuro", Vector2(0, 60), 70, "dark-horde"],
	["horda-luz", Vector2(90, -10), 70, "lit-horde"],
	["rachadura", Vector2(200, 10), 14, "dark-crack"],
	["queda", Vector2(200, 10), 25, "dark-crack"],
	["mao", Vector2(-560, 170), 60, "dark-hand"],
	["mao-horda", Vector2(560, 170), 70, "dark-hand-horde"],
	["aviso", Vector2(0, 200), 130, "lit-warn"],
	["troca", Vector2(0, 200), 176, "lit-warn"],
	["cofre-escuro", Vector2(-1080, -800), 50, "dark"],
	["cofre", Vector2(-1230, -900), 60, "dark-hand"],
	["palco", Vector2(0, -760), 70, "lit"],
	["camarins", Vector2(-900, -760), 70, "lit"],
	["tambores", Vector2(880, -760), 70, "lit"],
	["cha", Vector2(-1130, -60), 70, "lit"],
	["bonecos", Vector2(1130, -60), 70, "lit"],
	["lanternas", Vector2(-1060, 760), 70, "lit"],
	["figurinos", Vector2(1040, 720), 70, "lit"],
	["saguao", Vector2(0, 820), 70, "lit"],
	["atras-biombo", Vector2(-170, -290), 60, "lit"],
	["frente-biombo", Vector2(-170, -230), 60, "lit"],
	["atras-kimono", Vector2(1330, 420), 60, "lit"],
	["atras-castical", Vector2(144, -90), 60, "lit"],
	["atras-boneco", Vector2(1330, 280), 60, "lit"],
]
## Golpes: nome, membro da equipe, id no kit, deslocamento do Pokémon e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["canto", 0, "perish-wail", Vector2(0, -60), Vector2(130, 110), [44, 92, 120]],
	["perolas", 0, "pearls", Vector2(-180, -60), Vector2(120, 90), [30, 56, 80]],
	["fogo", 0, "will-o-wisp", Vector2(-30, -30), Vector2(170, 110), [34, 64, 96]],
	["maos", 1, "dark-hands", Vector2(-60, -90), Vector2(120, 80), [36, 52, 70]],
	["cortina", 1, "phantom-curtain", Vector2(-200, -40), Vector2(80, 60), [46, 110, 170]],
	["investida", 1, "shadow-rush", Vector2(-240, 0), Vector2(150, 60), [40, 62, 84]],
	["gema", 2, "power-gem", Vector2(-180, -60), Vector2(150, 80), [30, 56, 80]],
	["garra", 2, "shadow-claw", Vector2(-120, 0), Vector2(60, 60), [38, 48, 60]],
	["emboscada", 2, "ambush", Vector2(-180, -80), Vector2(90, 90), [36, 50, 60]],
	["bola", 3, "shadow-ball", Vector2(-200, -60), Vector2(140, 90), [30, 60, 90]],
	["sorriso", 3, "grin", Vector2(-120, 0), Vector2(70, 60), [38, 50, 62]],
	["mergulho", 3, "shadow-dive", Vector2(-200, 40), Vector2(60, 100), [40, 110, 170]],
	["mergulho-luz", 3, "shadow-dive", Vector2(120, 260), Vector2(150, 130), [100, 118, 150]],
	["sombras", 3, "shadow-play", Vector2(-120, -120), Vector2(60, 100), [40, 62, 90]],
	["velas", 3, "", Vector2(0, -60), Vector2(100, 120), [4, 40, 60]],
	["alcapao", 1, "", Vector2(0, -160), Vector2(100, 60), [60]],
]
const ARENA: Array[Array] = [["centro", Vector2(0, 90)], ["norte", Vector2(-120, -520)], ["sul", Vector2(120, 540)], ["leste", Vector2(520, 120)]]

var _out := "user://ecruteak"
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
		(_scene.get_node("HUD") as CanvasLayer).visible = not _bare and (mode.ends_with("horde") or str(s[0]) == "chegada" or mode.contains("warn"))
		_horde.call("clear")
		var lives: PackedInt32Array = _ev.get("lives")
		var power: PackedFloat32Array = _ev.get("power")
		var cool: PackedFloat32Array = _ev.get("_cool")
		for i in lives.size():
			lives[i] = 3 if mode.begins_with("lit") else 0
			power[i] = float(lives[i] > 0)
			cool[i] = 1000.0 if mode.begins_with("dark") else 0.0
		_ev.set("lives", lives)
		_ev.set("power", power)
		_ev.set("_cool", cool)
		_ev.set("_lamps_dirty", true)
		_ev.set("_blow_s", 2.0 if mode.ends_with("horde") else 1.0e9)
		_ev.call("_drop_hand")
		if mode.contains("hand"):
			_ev.call("take")
		if mode.contains("warn"):
			_ev.set("turned", true)
			_ev.set("swaps", 1)
			_ev.call("warn")
		if mode.ends_with("horde"):
			for k in 170:
				var p := at + Vector2.from_angle(k * 2.4) * (90.0 + k * 3.0)
				if EcruteakLayout.HALL.grow(-1).has_point(EcruteakLayout.tile_of(p)) and not Obstacles.blocks(p, 16.0):
					_horde.call("spawn", k % 24, p) # os dois primeiros tramos
	if (mode == "" or not mode.contains("crack")) and not mode.contains("warn"):
		_player.global_position = at
		if mode.begins_with("dark") or mode.begins_with("lit"):
			(_ev.get("marks") as Node).set("hold", 1.0) # a foto é do chão, não da queda
	if _bare or not mode.ends_with("horde"):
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
	brain.set("_rest", 1.0e9)
	if f < 0:
		if _wait == 1:
			mech.call("reset")
			mech.set("_rage", name == "sombras")
		body.global_position = c + (m[3] as Vector2)
	if name == "mergulho-luz" and f >= 0:
		_player.global_position = c + (m[4] as Vector2) if f < 104 else (mech.get("post_at") as PackedVector2Array)[2] + Vector2(-50, 20)
	elif name == "velas" and f >= 0 and f < 6:
		for k in 4:
			mech.call("light", k)
	elif name == "alcapao" and f == 0:
		for k in 3:
			mech.call("light", k)
	else:
		_player.global_position = c + (m[4] as Vector2)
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
