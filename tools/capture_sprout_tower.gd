extends SceneTree

## Capturas da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_sprout_tower.gd -- --out=/pasta [--only=a,b]
## Salão: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena e golpes do Ancião Li: `--moves` (MOVES) e
## `--arena`. As pranchas de docs/johto saem de tools/sprout_sheet.py.

const SITE := "sprout_tower"
## Nome, lugar do jogador (px), quadros até a foto, preparo.
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 40), 170, ""],
	["aviso", Vector2(-40, -40), 80, "warn"],
	["inclinado", Vector2(-120, -96), 120, "tilt"],
	["horda", Vector2(330, -110), 100, "horde"],
	["ponte", Vector2(640, -210), 100, "bridge"],
	["virada", Vector2(-90, -90), 110, "crack"],
	["girando", Vector2(-150, 60), 330, "spin"],
	["pilar-atras", Vector2(0, -330), 60, ""],
	["pilar-perto", Vector2(16, -268), 60, ""],
	["pilar-frente", Vector2(0, -186), 60, ""],
	["viga-atras", Vector2(-310, -56), 60, ""],
	["viga-frente", Vector2(-310, 24), 60, ""],
	["sino-atras", Vector2(-200, -362), 60, ""],
	["incenso", Vector2(-900, -900), 90, ""],
	["tatame", Vector2(900, -900), 90, ""],
	["raizes", Vector2(-900, 420), 90, ""],
	["sutras", Vector2(900, 420), 90, ""],
	["oratorio", Vector2(0, -950), 90, ""],
	["sul", Vector2(-20, 660), 90, ""],
	["parede", Vector2(-940, -520), 90, ""],
]

var _out := "user://sprout"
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
	["raizes", 0, "root-stomp", Vector2(-40, 20), Vector2(110, 60), [20, 44, 54, 72]],
	["chicote", 0, "vine-whip", Vector2(-150, -40), Vector2(110, 50), [20, 38, 46, 60]],
	["sementes", 0, "seed-rain", Vector2(-150, -60), Vector2(70, 60), [20, 44, 58, 78]],
	["enredar", 0, "entangle", Vector2(-180, -40), Vector2(90, 40), [20, 46, 90, 150]],
	["rasante", 1, "night-swoop", Vector2(-230, 0), Vector2(100, 40), [20, 44, 58, 80]],
	["penas", 1, "feather-volley", Vector2(-180, -20), Vector2(150, 40), [14, 32, 48, 64]],
	["hipnose", 1, "owl-hypnosis", Vector2(-150, 0), Vector2(110, 40), [20, 48, 60, 76]],
	["cravadas", 1, "feather-rain", Vector2(-180, -60), Vector2(60, 60), [20, 42, 54, 76]],
	["folhas", 2, "razor-leaf", Vector2(-180, -10), Vector2(150, 40), [14, 32, 48, 64]],
	["acido", 2, "acid", Vector2(-150, -20), Vector2(110, 60), [16, 34, 44, 90]],
	["succao", 2, "swallow", Vector2(-30, 0), Vector2(140, 60), [20, 44, 80, 130]],
	["curvada", 2, "tower-bow", Vector2(-120, -40), Vector2(170, 60), [40, 90, 150, 220]],
]
const ARENA: Array[Array] = [["centro", Vector2(0, 90)], ["norte", Vector2(0, -540)], ["sul", Vector2(0, 580)], ["leste", Vector2(560, 60)],
	["poste-atras", Vector2(-272, -262)], ["poste-frente", Vector2(-272, -160)]]
## Na arena, depois do passeio: tique do aviso, da inclinação, do sino que acerta e do Exposto.
const SWAY_AT: Array[int] = [40, 95, 150, 185, 230, 290]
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
		_ev.call("_level")
		_ev.set("_t", 1000.0)
		if mode in ["horde", "tilt", "crack", "spin", "warn"]:
			for k in 90:
				var a := Vector2.from_angle(k * 2.4) * (120.0 + k * 4.2)
				var p := at + Vector2(-60 if mode == "horde" else 0, 0) + a
				if int(_ev.call("cell", p)) == 1 and not Obstacles.blocks(p, 16.0):
					_horde.call("spawn", k % 24, p) # os dois primeiros tramos
		match mode:
			"warn", "horde", "bridge":
				_ev.call("start", SproutLayout.EAST)
			"tilt":
				_ev.call("start", SproutLayout.WEST)
				_ev.set("_t", 0.6)
			"crack":
				_ev.call("crack")
			"spin":
				if not bool(_ev.get("cracked")):
					_ev.call("crack")
				_ev.call("start", SproutLayout.SOUTH)
		if mode in ["horde", "bridge"]:
			_ev.set("_t", 0.3)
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
		if f < -20:
			mech.set("_t", 1.0e9 if int(mech.get("phase")) == 0 else 0.0)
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
	if _wait == 1:
		mech.set("phase", 0)
		mech.set("_t", 0.0)
		_player.global_position = c + Vector2(60, 70)
	if _wait == 3: # rumo fixo e o Pokémon na pista do sino do jogador
		mech.call("_warn", Vector2.RIGHT, 1.7, 3.0)
	if _wait < 110:
		body.global_position = c + Vector2(210, 70)
	var n := SWAY_AT.find(_wait)
	if n >= 0:
		_shot("arena-balanco-%d" % n)
	if _wait > SWAY_AT[-1]:
		quit(0)
		return true
	return false
