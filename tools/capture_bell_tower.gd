extends SceneTree

## Capturas da Torre Sino (plano docs/plans/2026-12-24-johto.md, J13).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_bell_tower.gd -- --out=/pasta [--only=a,b]
## Mapa: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves` (MOVES do Ho-Oh, com aviso, golpe e
## saída). As pranchas de docs/johto saem de tools/bell_sheet.py.

const SITE := "bell_tower"
## Nome, lugar do jogador (px), quadros até a foto, preparo: "" nada, ringN toca o sino N, fire põe fogo no 2, open abre as portas,
## shade a sombra do Ho-Oh; com h no fim, a horda.
const SHOTS: Array[Array] = [
	["aquece", Vector2(0, 60), 900, ""], # o aviso de conquista da sessão nova passa aqui
	["chegada", Vector2(0, 60), 60, ""],
	["previa", Vector2(-300, 172), 40, ""],
	["corrente-a", Vector2(-100, 60), 26, "ring1"],
	["corrente-b", Vector2(60, -60), 70, "ring1"],
	["corrente-c", Vector2(330, -330), 128, "ring1"],
	["grande", Vector2(440, -440), 215, "ring1"],
	["escada", Vector2(704, -560), 40, "open"],
	["salao", Vector2(560, -1200), 40, "open"],
	["salao-corrente", Vector2(100, -1640), 66, "ring8"],
	["salao-oeste", Vector2(-330, -1900), 40, "open"],
	["salao-sul", Vector2(-460, -1420), 40, "open"],
	["mirante", Vector2(-500, -2760), 40, "open"],
	["mirante-leste", Vector2(380, -2880), 90, "ring16"],
	["altar", Vector2(0, -3200), 40, "open"],
	["fogo", Vector2(20, -80), 40, "fire"],
	["sombra", Vector2(60, 60), 72, "shade"],
	["atras-bordo", Vector2(-620, -290), 40, ""],
	["atras-sino", Vector2(-300, 80), 40, ""],
	["horda", Vector2(-160, 40), 34, "ring1h"],
	["horda-salao", Vector2(330, -1640), 60, "ring8h"],
	["horda-mirante", Vector2(-120, -2850), 80, "ring17h"],
	["oeste", Vector2(-820, 180), 40, ""],
	["leste", Vector2(860, 140), 40, ""],
]
## Golpes: nome, id no kit, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos; "ringN": o jogador toca o sino N.
const MOVES: Array[Array] = [
	["arena", "", Vector2(0, -300), Vector2(0, 90), [30]],
	["arena-sul", "", Vector2(0, 60), Vector2(192, 392), [30]],
	["sinos", "ring4", Vector2(-60, -290), Vector2(120, 330), [30, 70, 118, 170]],
	["penas", "rainbow-feathers", Vector2(-260, -140), Vector2(60, 80), [45, 90, 135, 200]],
	["fogo", "sacred-fire", Vector2(-200, -180), Vector2(20, 60), [45, 80, 130]],
	["voo", "golden-pass", Vector2(-330, -160), Vector2(40, 80), [48, 85]],
	["carrilhao", "carillon", Vector2(0, -130), Vector2(150, 160), [60, 100, 135]],
	["cinza", "sacred-ash", Vector2(-60, -330), Vector2(-20, 60), [60, 250, 325, 365]],
	["ceu", "sky-star", Vector2(0, -330), Vector2(20, 60), [60, 95, 150]],
	["arco-iris", "rainbow-road", Vector2(-100, -240), Vector2(230, 60), [90, 200, 320]],
]

var _out := "user://bell"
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


func _prepare(mode: String, at: Vector2) -> void:
	var chime: Node = _ev.get("chime")
	chime.call("quiet")
	chime.call("ready_all")
	_ev.set("shade_t", -1.0)
	_ev.set("_shade_next", 0.0 if mode == "shade" else 1.0e9)
	if at.y < -900.0 or mode == "open":
		_ev.call("unlock", 0)
		_ev.call("unlock", 1)
	if mode.begins_with("ring"):
		chime.call("ring", int(mode))
	if mode == "fire":
		chime.call("ignite", 2, 12.0)
	if mode.ends_with("h"):
		BellLayout.floor_now = BellLayout.floor_at(at.y)
		for k in 150:
			var q := at + Vector2.from_angle(k * 2.4) * (90.0 + k * 3.6)
			if BellLayout.inside(q) and not Obstacles.blocks(q, 16.0):
				_horde.call("spawn", k % 24, q)


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
			_time(599.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		if _wait == 90 and _only.is_empty():
			_shot("entrada")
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
	if f <= 0:
		body.global_position = c + (m[2] as Vector2)
		brain.set("_rest", 1.0e9)
	_player.global_position = c + (m[3] as Vector2)
	_player.set("velocity", Vector2.ZERO)
	body.set("hold_t", 0.2)
	if f == 0:
		if str(m[1]).begins_with("ring"):
			(mech.get("chime") as Node).call("ring", int(str(m[1])))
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
			mech.set("dazed", 0.0)
			(mech.get("lo_at") as PackedVector2Array).clear()
			var ch: Node = mech.get("chime")
			ch.call("quiet")
			ch.call("ready_all")
	return false
