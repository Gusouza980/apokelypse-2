extends SceneTree

## Capturas do Ginásio de Blackthorn (plano docs/plans/2026-12-24-johto.md, J12).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_blackthorn_gym.gd -- --out=/pasta [--only=a,b]
## Salão: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves` (MOVES), com o aviso, o golpe e a
## saída de cada um. As pranchas de docs/johto saem de tools/blackthorn_sheet.py.

const SITE := "blackthorn_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo (palavras soltas: horde, dragons, warn, flip, jetN, egg, fed, hatch, turn).
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 130), 150, ""],
	["anel", Vector2(330, 60), 60, ""],
	["aviso", Vector2(300, 130), 130, "warn horde"],
	["casca", Vector2(300, 130), 42, "flip horde"],
	["horda", Vector2(-260, 90), 150, "horde"],
	["jato-lava", Vector2(690, -90), 62, "horde jet2"],
	["jato-agua", Vector2(-92, 690), 62, "horde jet1"],
	["norte", Vector2(92, -700), 66, "jet0"],
	["dragoes", Vector2(420, 60), 70, "dragons"],
	["ovo", Vector2(800, 626), 70, "egg"],
	["ovo-gota", Vector2(800, 626), 62, "egg jet4"],
	["nasceu", Vector2(800, 626), 110, "hatch"],
	["virada", Vector2(-300, 60), 420, "horde turn"],
	["assento", Vector2(0, -790), 60, ""],
	["bercario", Vector2(-1120, 40), 60, ""],
	["capas", Vector2(1120, 40), 60, ""],
	["portao", Vector2(0, 800), 60, ""],
	["lagoa", Vector2(-900, -560), 60, ""],
	["canto", Vector2(1180, -850), 60, ""],
	["estatua-atras", Vector2(-860, -34), 40, ""],
	["ninho-atras", Vector2(960, 590), 40, ""],
	["santuario-atras", Vector2(-20, -28), 40, ""],
	["coluna-atras", Vector2(180, -140), 40, ""],
]
## Golpes: nome, integrante, id no kit, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["certo", 0, "", Vector2(0, 300), Vector2(336, 436), [16, 44, 66]],
	["bocarra", 0, "crunch", Vector2(-190, 150), Vector2(40, 180), [36, 60, 112]],
	["barbatanas", 0, "fin-wave", Vector2(-240, 120), Vector2(40, 190), [50, 104, 160]],
	["furia", 0, "dragon-rage", Vector2(-120, 60), Vector2(110, 190), [44, 90, 130]],
	["rasante", 1, "flame-dash", Vector2(-260, 140), Vector2(120, 200), [36, 66, 110]],
	["roda", 1, "fire-wheel", Vector2(-220, 80), Vector2(60, 190), [50, 72, 108]],
	["garras", 1, "sky-claws", Vector2(-200, 60), Vector2(60, 180), [44, 60, 94]],
	["laco", 2, "serpent-wrap", Vector2(-240, 40), Vector2(40, 170), [54, 90, 120]],
	["perolas", 2, "dragon-pearls", Vector2(-240, 160), Vector2(110, 190), [44, 76, 110]],
	["cometa", 2, "draco-meteor", Vector2(-220, 40), Vector2(40, 190), [52, 72, 100]],
	["tufao", 3, "twister", Vector2(-80, 90), Vector2(110, 210), [44, 110, 180]],
	["canhao", 3, "tide-cannon", Vector2(-240, 130), Vector2(80, 200), [48, 84, 120]],
	["escamas", 3, "scale-cut", Vector2(-110, 90), Vector2(110, 200), [48, 76, 110]],
	["dois-dragoes", 3, "twin-dragons", Vector2(-160, 160), Vector2(60, 330), [60, 240, 330]],
	["choque", 3, "", Vector2(280, 90), Vector2(60, 200), [100, 175, 200]],
]

var _out := "user://blackthorn"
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
	_ev.set("_next_nest", 1.0e9)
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
	var last := int(s[2])
	if _wait == 1:
		_put(at)
		_prepare(mode, at)
	if _wait < last:
		_player.global_position = at
	var jet := mode.find("jet")
	if jet >= 0 and _wait == last - 40: # pisa na laje, cospe e volta ao lugar
		var s2: Object = _ev.get("statues")
		var n := int(mode[jet + 3])
		var t: PackedFloat32Array = s2.get("t")
		t[n] = 0.0
		s2.set("t", t)
		var je: PackedByteArray = s2.get("jet")
		je[n] = (_ev.get("pools").get("el") as PackedByteArray)[(s2.get("pool") as PackedInt32Array)[n]]
		s2.set("jet", je)
		s2.set("spat", 5)
		var se: PackedInt32Array = s2.get("serial")
		se[n] = 5
		s2.set("serial", se)
	for i in int(_horde.get("count")) if _bare or not (mode.contains("horde") or mode.contains("dragons")) else 0:
		(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(3000, 0)
	if _wait >= last:
		_shot(str(s[0]))
		_keys_up()
		_wait = 0
		_i += 1
		_horde.call("clear")
	return false


func _prepare(mode: String, at: Vector2) -> void:
	var pools: Object = _ev.get("pools")
	pools.set("el", PackedByteArray(BlackthornLayout.START))
	var phase := PackedByteArray()
	var left := PackedFloat32Array()
	for i in 8:
		phase.append(1 if mode.contains("warn") or mode.contains("flip") else 0)
		left.append(3.2 if mode.contains("warn") else 0.05 if mode.contains("flip") else 11.0)
	pools.set("phase", phase)
	pools.set("left", left)
	_ev.set("nest", -1)
	_ev.set("nest_state", 0)
	if mode.contains("dragons"):
		var sid := int(_horde.call("species_index", 147))
		for k in 14:
			_horde.call("spawn", maxi(sid, 0), Vector2(300 + k % 5 * 30, 130 + k / 5 * 44))
	if mode.contains("horde"):
		for k in 120:
			var a := Vector2.from_angle(k * 2.4) * (90.0 + k * 4.0)
			if BlackthornLayout.inside(at + a) and not Obstacles.blocks(at + a, 16.0):
				_horde.call("spawn", k % 24, at + a)
	if mode.contains("egg") or mode.contains("hatch"):
		_ev.call("wake", 0)
		_ev.set("got", [true, false])
	if mode.contains("hatch"):
		_ev.call("hatch")
	if mode.contains("turn"):
		_ev.set("turned", false)
		_ev.call("turn")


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
	if f < 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		mech.set("cracks", 0)
		if f == -1: # leste com lava, oeste com água, parados
			var pools: Object = mech.get("pools")
			var shock := str(m[0]) == "choque"
			pools.set("el", PackedByteArray([0, 1]))
			pools.set("phase", PackedByteArray([1, 1] if shock else [0, 0]))
			pools.set("left", PackedFloat32Array([2.6, 2.6] if shock else [60.0, 60.0]))
			mech.set("aura_t", 60.0)
			mech.get("statues").set("cool", PackedFloat32Array([0, 0, 0, 0]) if str(m[0]) == "certo" else PackedFloat32Array([9, 9, 9, 9]))
			mech.set("cracks", 0)
	_player.global_position = c + (m[4] as Vector2)
	_player.set("velocity", Vector2.ZERO)
	if f == -30 and _i == 0:
		_shot("arena")
	if str(m[2]) == "":
		body.global_position = c + (m[3] as Vector2)
	elif f == 0:
		var kit := Gyms.legend_of(SITE).team[int(m[1])].kit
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
			brain.call("halt")
			mech.call("clear_attack")
	return false
