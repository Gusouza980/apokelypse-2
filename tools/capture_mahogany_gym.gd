extends SceneTree

## Capturas do Ginásio de Mahogany (plano docs/plans/2026-12-24-johto.md, J11).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_mahogany_gym.gd -- --out=/pasta [--only=a,b]
## Casa: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves` (MOVES), com o aviso, o golpe e a
## saída de cada um. As pranchas de docs/johto saem de tools/mahogany_sheet.py.

const SITE := "mahogany_gym"
## Nome, lugar do jogador (px), quadros até a foto, preparo: `cold=N` põe a casca no estágio N; `shed` a estoura.
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 40), 170, ""],
	["sopro", Vector2(-120, 60), 100, "cold=1.4"],
	["pes", Vector2(-120, 60), 100, "cold=2.4 horde"],
	["peito", Vector2(-120, 60), 100, "cold=3.5 horde"],
	["estouro", Vector2(-120, 60), 108, "cold=3.5 horde shed"],
	["blocos", Vector2(-120, 60), 135, "cold=3.5 horde shed"],
	["poca", Vector2(-10, -20), 116, "cold=3.5 horde shed"],
	["congelado", Vector2(-120, 60), 100, "cold=4 horde"],
	["calor", Vector2(80, -60), 100, "horde"],
	["rajada-aviso", Vector2(0, -540), 100, "warn horde"],
	["rajada", Vector2(0, -540), 150, "gust horde"],
	["carga", Vector2(-1220, -720), 108, "cold=3.5 shed"],
	["loja", Vector2(-1000, -680), 90, ""],
	["camara", Vector2(0, -740), 90, ""],
	["banho", Vector2(940, -680), 90, ""],
	["jardim", Vector2(-960, 760), 90, ""],
	["salao", Vector2(960, 780), 90, ""],
	["corredor", Vector2(1120, 40), 90, ""],
	["atras", Vector2(-470, -300), 60, ""],
	["frente", Vector2(-470, -235), 60, ""],
	["fogo-atras", Vector2(144, -150), 60, ""],
	["fogo-frente", Vector2(144, -76), 60, ""],
]
## Golpes: nome, integrante, id no kit, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["estalactites", 0, "icicle-rain", Vector2(-160, -140), Vector2(40, 40), [40, 66, 110]],
	["chifrada", 0, "horn-slide", Vector2(-260, -60), Vector2(90, 60), [30, 66, 100]],
	["bola", 0, "snowball", Vector2(-240, -140), Vector2(120, 60), [36, 90, 130]],
	["beijo", 1, "sweet-kiss", Vector2(-160, -140), Vector2(60, 60), [30, 78, 110]],
	["leque", 1, "fan-dance", Vector2(-220, -100), Vector2(130, 60), [34, 76, 130]],
	["floco", 1, "giant-flake", Vector2(-220, -140), Vector2(70, 40), [44, 66, 100]],
	["presas", 2, "ground-tusks", Vector2(-220, -100), Vector2(110, 40), [34, 62, 82]],
	["sacudida", 2, "fur-shake", Vector2(-60, -100), Vector2(120, 60), [34, 80, 110]],
	["investida", 2, "pilo-charge", Vector2(-240, 0), Vector2(120, 40), [40, 66, 110]],
	["gelo", 2, "", Vector2(-60, -30), Vector2(60, 40), [20, 34, 60]],
	["mamute", 3, "mammoth-charge", Vector2(-300, 40), Vector2(160, 40), [50, 78, 100]],
	["avalanche", 3, "avalanche", Vector2(-60, -180), Vector2(60, 80), [60, 130, 170]],
	["bloco", 3, "ice-boulder", Vector2(-200, -140), Vector2(80, 40), [46, 57, 74]],
	["coroa", 3, "stalagmite-crown", Vector2(0, -40), Vector2(190, 120), [60, 80, 112]],
	["afunda", 3, "mammoth-charge", Vector2(-40, -200), Vector2(420, 220), [56, 86, 114, 150]],
]

var _out := "user://mahogany"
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


## A casca no ponto pedido, parada ali.
func _hold(shell: RefCounted, cold: float) -> void:
	shell.set("rest", 0.0)
	shell.set("cold", cold)
	shell.set("stage", int(cold))


func _hall_tick() -> bool:
	while _i < _spots.size() and not _only.is_empty() and not _only.has(str(_spots[_i][0])):
		_i += 1
	if _i >= _spots.size():
		quit(0)
		return true
	var s := _spots[_i]
	var mode := str(s[3])
	var at: Vector2 = s[1]
	var shell: RefCounted = _ev.get("shell")
	if _wait == 1:
		_put(at)
		shell.call("drop")
		_ev.set("gust", 0)
		(_ev.get("frost") as Node).set("wind_k", 0.0)
		if not mode.contains("gust") and not mode.contains("warn"):
			for k in 10:
				_ev.call("light", k)
		if mode.contains("horde"):
			for k in 110:
				var a := Vector2.from_angle(k * 2.4) * (90.0 + k * 3.8)
				if MahoganyLayout.inside(at + a) and not Obstacles.blocks(at + a, 16.0):
					_horde.call("spawn", k % 24, at + a) # os dois primeiros tramos
		if mode.contains("gust") or mode.contains("warn"):
			_ev.set("turned", false)
			_ev.call("turn")
			_ev.set("gust_t", 0.0)
	if not mode.contains("shed") or _wait < 100:
		_player.global_position = at
		if mode == "":
			shell.set("rest", 1.0)
	if mode.contains("cold=4"):
		if _wait == 40:
			_hold(shell, 3.97)
	elif mode.contains("cold=") and _wait < 100:
		_hold(shell, minf(9.0 if mode.contains("cold=4") else 3.98, float(mode.get_slice("cold=", 1).get_slice(" ", 0)) - (0.05 if _wait < 90 else 0.0)))
	elif mode.contains("cold=") and _wait == 100 and mode.contains("shed"):
		_ev.call("shatter", at, 3)
		shell.call("drop")
		shell.set("rest", 9.0)
	if mode.begins_with("warn") and int(_ev.get("gust")) == 1:
		_ev.set("gust_t", maxf(1.0, float(_ev.get("gust_t"))))
	if _bare:
		for i in int(_horde.get("count")):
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
	var shell: RefCounted = mech.get("shell")
	if f < 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		mech.set("again", 0.0)
	if f <= 0:
		_player.global_position = c + (m[4] as Vector2)
		_player.set("velocity", Vector2.ZERO)
	if str(m[0]) != "gelo":
		shell.set("rest", 1.0)
	if f == -30 and _i == 0:
		_shot("arena")
	if f == 0 and str(m[2]) != "":
		for i in 4:
			mech.call("light", i)
		var kit := Gyms.legend_of(SITE).team[int(m[1])].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
	if str(m[0]) == "gelo":
		if f < 30:
			body.global_position = c + (m[3] as Vector2)
			_hold(shell, 3.4)
		elif f == 30:
			mech.call("shatter", _player.global_position, 3, body, gym)
			shell.call("drop")
	elif f > 0:
		_player.global_position = c + (m[4] as Vector2)
	if str(m[0]) == "afunda" and f == 122:
		mech.call("shatter", c + Vector2(320, 120), 3, body, gym)
	var at: Array = m[5]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s-%d" % [m[0], n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
			brain.call("halt")
			mech.call("clear_attack")
			mech.set("sunk", 0.0)
			mech.set("iced", 0.0)
	return false
