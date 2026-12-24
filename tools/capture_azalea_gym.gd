extends SceneTree

## Capturas do Ginásio de Azalea (plano docs/plans/2026-12-24-johto.md, J4).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_azalea_gym.gd -- --out=/pasta [--only=a,b]
## Estufa: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves` (MOVES), com o aviso, o golpe e a
## saída de cada um. As pranchas de docs/johto saem de tools/azalea_sheet.py.

const SITE := "azalea_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo.
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, -60), 170, ""],
	["puxa", Vector2(-60, -180), 58, "pull"],
	["voo", Vector2(10, -196), 65, "fly"],
	["horda", Vector2(40, 60), 110, "horde"],
	["presos", Vector2(-240, 200), 190, "horde"],
	["bola", Vector2(-6, -196), 78, "bowl"],
	["virada", Vector2(-400, -120), 250, "ripe"],
	["rompe", Vector2(-420, -190), 20, "burst"],
	["ninhada", Vector2(-330, -120), 40, "hatch"],
	["bercario", Vector2(-1000, -640), 90, ""],
	["viveiro", Vector2(1000, -640), 90, ""],
	["poco", Vector2(-1040, 740), 90, ""],
	["mata", Vector2(1040, 740), 90, ""],
	["casulo-atras", Vector2(-470, -300), 60, ""],
	["casulo-frente", Vector2(-470, -205), 60, ""],
	["poste-atras", Vector2(-118, -232), 60, ""],
	["poste-frente", Vector2(-118, -150), 60, ""],
	["teia-atras", Vector2(-330, 60), 60, ""],
	["teia-frente", Vector2(-330, 170), 60, ""],
]
## Golpes: nome, integrante, id no kit, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["cometa", 0, "comet-fists", Vector2(-160, -140), Vector2(40, 40), [40, 62, 100]],
	["rasante", 0, "ledian-swoop", Vector2(-260, -60), Vector2(90, 100), [30, 66, 105]],
	["estrelas", 0, "swift", Vector2(-160, -140), Vector2(60, 60), [30, 70, 100]],
	["guilhotina", 1, "guillotine", Vector2(-160, -140), Vector2(60, 40), [40, 69, 100]],
	["tora", 1, "log-throw", Vector2(-60, -200), Vector2(30, 90), [36, 80, 110]],
	["investida", 1, "pinsir-charge", Vector2(-240, 0), Vector2(120, 60), [36, 70, 104]],
	["teia", 2, "orb-web", Vector2(-200, -160), Vector2(60, 40), [50, 90, 180]],
	["ferroes", 2, "stingers", Vector2(-200, -100), Vector2(110, 40), [30, 58, 74]],
	["salto", 2, "spider-leap", Vector2(-200, -140), Vector2(80, 60), [46, 66, 98]],
	["punho", 3, "bullet-punch", Vector2(-210, -60), Vector2(110, 60), [34, 58, 100]],
	["tesoura", 3, "x-scissor", Vector2(-160, -120), Vector2(80, 40), [36, 50, 78]],
	["corte", 3, "web-cut", Vector2(0, -60), Vector2(-190, 140), [44, 66, 90]],
	["danca", 3, "blade-dance", Vector2(-60, -20), Vector2(210, 90), [50, 130, 190]],
	["puxao", 3, "", Vector2(-120, -40), Vector2(-320, 190), [60, 76, 86]],
	["ultima", 3, "", Vector2(-60, -30), Vector2(320, 196), [60, 78, 84, 112, 160]],
]

var _out := "user://azalea"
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


func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = down
	Input.parse_input_event(e)


func _keys_up() -> void:
	for k: Key in [KEY_W, KEY_A, KEY_S, KEY_D]:
		_key(k, false)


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
		_ev.get("sling").call("drop")
		(_ev.get("sling").get("rest") as PackedFloat32Array).fill(0.0)
		if mode in ["horde", "fly", "ripe", "burst", "hatch"]:
			for k in 90:
				var a := Vector2.from_angle(k * 2.4) * (120.0 + k * 4.2)
				if AzaleaLayout.inside(at + a) and not Obstacles.blocks(at + a, 16.0):
					_horde.call("spawn", k % 24, at + a) # os dois primeiros tramos
		if mode in ["ripe", "burst", "hatch"]:
			if not bool(_ev.get("turned")):
				_ev.call("turn")
			if int(_ev.get("ripe")) >= 0:
				_ev.call("_end_ripe")
			_ev.call("begin_ripe", 0)
			_ev.set("_next_ripe", 1000.0)
			if mode == "burst":
				_ev.call("burst")
			elif mode == "hatch":
				_ev.set("ripe_t", 0.35)
	if mode in ["pull", "fly", "bowl"]:
		if _wait == 3:
			_player.global_position = at + Vector2(0, -30)
		if _wait == 6:
			_key(KEY_S, true)
		if _wait == 58 and mode != "pull":
			_keys_up()
	elif _wait < int(s[2]) and mode != "burst":
		_player.global_position = at
		for i in int(_horde.get("count")) if _bare or mode == "" else 0:
			(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(3000, 0)
	if _wait >= int(s[2]):
		_shot(str(s[0]))
		_keys_up()
		_wait = 0
		_i += 1
		_horde.call("clear")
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
	while _i < MOVES.size() and not _only.is_empty() and not _only.has(str(MOVES[_i][0])):
		_i += 1
	if _i >= MOVES.size():
		quit(0)
		return true
	var m := MOVES[_i]
	if int(gym.get("index")) < int(m[1]): # o próximo da equipe
		body.set("hp", 1.0)
		body.call("hurt", 1.0e9, "captura")
		_wait = 0
		return false
	for n in get_nodes_in_group("pickup"): # o que cai do Pokémon vencido abre o cartão de troca por cima da foto
		if n.has_method("clear"):
			n.call("clear")
		else:
			n.queue_free()
	var f := _wait - 160
	var sling: AzaleaSling = mech.get("sling")
	if f < 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		sling.rest.fill(0.0)
		mech.set("again", 0.0)
	if f <= 0:
		_player.global_position = c + (m[4] as Vector2)
		_player.set("velocity", Vector2.ZERO)
	if f == -30 and _i == 0:
		_shot("arena")
	if f == 0 and str(m[2]) != "":
		var kit := Gyms.legend_of(SITE).team[int(m[1])].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
	if str(m[2]) == "":
		if f == 0 and str(m[0]) == "ultima":
			for w in 3:
				mech.call("cut_web", w)
		if f == 2:
			_key(KEY_S, true)
		if f == 72:
			_keys_up()
		if f < 73:
			body.global_position = c + (m[3] as Vector2)
	elif f > 0:
		_player.global_position = c + (m[4] as Vector2)
	var at: Array = m[5]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s-%d" % [m[0], n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
			brain.call("halt")
			mech.call("clear_attack")
			mech.call("regrow")
	return false
