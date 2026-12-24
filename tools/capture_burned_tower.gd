extends SceneTree

## Capturas do Torre Queimada (plano docs/plans/2026-12-24-johto.md, J6).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_burned_tower.gd -- --out=/pasta [--only=a,b]
## Salão: nomes em SHOTS. `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves=0|1|2` (MOVES da besta), com o aviso, o golpe e a
## saída de cada um. As pranchas de docs/johto saem de tools/burned_sheet.py.

const SITE := "burned_tower"
## Nome, lugar do jogador (px), quadros até a foto, preparo.
const SHOTS: Array[Array] = [
	["chegada", Vector2(0, 40), 120, ""],
	["estatuas", Vector2(-900, -780), 60, ""],
	["telhado", Vector2(600, -780), 60, ""],
	["escadaria", Vector2(-900, 800), 60, ""],
	["biombos", Vector2(760, 790), 60, ""],
	["porao", Vector2(0, 6520), 90, "below"],
	["rampa", Vector2(-640, 5990), 40, "below"],
	["rachado", Vector2(-10, 176), 40, "stage1"],
	["afunda", Vector2(-10, 176), 40, "stage2"],
	["buraco", Vector2(-60, 90), 60, "stage3"],
	["horda", Vector2(-60, 60), 100, "horde"],
	["viga", Vector2(50, -560), 32, "push"],
	["cai", Vector2(50, -560), 66, "push"],
	["fecha", Vector2(50, -570), 110, "push"],
	["viga-leste", Vector2(840, 70), 100, "push_e"],
	["viga-sul", Vector2(-60, 610), 100, "push_s"],
	["raikou", Vector2(-420, -560), 110, "run0"],
	["entei", Vector2(-420, -560), 250, "run1"],
	["suicune", Vector2(800, 380), 230, "run2"],
	["caca-horda", Vector2(330, -560), 235, "run1h"],
	["encurralado", Vector2(150, -560), 62, "catch"],
	["atras", Vector2(-515, -330), 60, ""],
	["frente", Vector2(-515, -255), 60, ""],
	["poste-atras", Vector2(0, -625), 60, ""],
	["caida-atras", Vector2(960, -45), 70, "down_e"],
]
## Golpes: nome, integrante, id no kit, deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const MOVES: Array[Array] = [
	["presas", 0, "thunder-fangs", Vector2(-230, -90), Vector2(60, 40), [30, 52, 90]],
	["lancas", 0, "storm-spears", Vector2(-230, -130), Vector2(40, 40), [40, 62, 100]],
	["esferas", 0, "static-orbs", Vector2(-120, -100), Vector2(90, 70), [30, 90, 170]],
	["corrente", 0, "beam-chain", Vector2(-60, -90), Vector2(40, 60), [50, 90, 150]],
	["anel", 0, "thunder-ring", Vector2(-120, -80), Vector2(90, 60), [40, 88, 130]],
	["corrida", 0, "storm-run", Vector2(-120, -80), Vector2(60, 40), [50, 92, 150]],
	["magma", 1, "magma-charge", Vector2(-240, -90), Vector2(70, 50), [36, 70, 115]],
	["erupcao", 1, "eruption", Vector2(-220, -120), Vector2(40, 40), [44, 66, 110]],
	["fendas", 1, "fissure", Vector2(-220, -120), Vector2(70, 50), [40, 62, 80]],
	["sagrado", 1, "sacred-fire", Vector2(-120, -80), Vector2(90, 60), [40, 100, 140]],
	["queima", 1, "burn-beams", Vector2(-60, 60), Vector2(20, -60), [50, 84, 150]],
	["cataclismo", 1, "cataclysm", Vector2(0, -60), Vector2(60, 60), [70, 104, 176]],
	["crista", 2, "aurora-crest", Vector2(-20, -200), Vector2(20, 60), [50, 130, 190]],
	["espinhos", 2, "ice-spikes", Vector2(-220, -120), Vector2(70, 50), [40, 60, 76]],
	["vento", 2, "north-wind", Vector2(-230, -90), Vector2(70, 50), [30, 60, 110]],
	["redemoinhos", 2, "whirls", Vector2(-120, -90), Vector2(110, 60), [30, 100, 200]],
	["geada", 2, "freeze-beams", Vector2(-60, 60), Vector2(20, -60), [50, 76, 110]],
	["roda", 2, "crystal-wheel", Vector2(-60, -60), Vector2(110, 60), [50, 110, 220]],
	["viga", -1, "", Vector2(-110, -262), Vector2(-300, -200), [20, 34, 70]],
]

var _out := "user://burned"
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
var _beast := 0
var _shown := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_spots = SHOTS.duplicate()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
		if a.begins_with("--moves="): # --moves=0 Raikou, 1 Entei, 2 Suicune
			_moves = true
			_beast = int(a.trim_prefix("--moves="))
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
		BurnedLayout.below = at.y > 4000.0
		_put(at)
		_prepare(mode, at)
	if mode.begins_with("push"):
		if _wait == 10:
			_key({"push": KEY_A, "push_e": KEY_W, "push_s": KEY_D}[mode], true)
		if _wait == 66:
			_keys_up()
	elif _wait < int(s[2]):
		_player.global_position = at
		for i in int(_horde.get("count")) if _bare or not (mode in ["horde", "run1h", "stage2", "catch"]) else 0:
			(_horde.get("pos") as PackedVector2Array)[i] = at + Vector2(3000, 0)
	if _wait >= int(s[2]):
		_shot(str(s[0]))
		_keys_up()
		_wait = 0
		_i += 1
		_horde.call("clear")
		for k in BurnedLayout.WEAK.size():
			if BurnedLayout.stage[k] > 0:
				_ev.get("floor_").call("set_stage", k, 0)
				(_ev.get("floor_").get("charge") as PackedFloat32Array)[k] = 0.0
		if is_instance_valid(_ev.get("beast")):
			(_ev.get("beast") as Node).queue_free()
		_ev.set("beast", null)
		_ev.set("phase", 0)
		_ev.get("beams").call("restore")
	return false


func _prepare(mode: String, at: Vector2) -> void:
	var fl: Object = _ev.get("floor_")
	if mode.begins_with("stage"):
		var k := BurnedLayout.weak_at(BurnedLayout.tile_of(Vector2(-60, 190)))
		var n := int(mode.right(1))
		(fl.get("charge") as PackedFloat32Array)[k] = [0.0, 0.3, 0.62, 1.0][n]
		if n == 3:
			fl.call("open", k, null)
		else:
			fl.call("set_stage", k, n)
	if mode in ["horde", "run1h", "stage2", "catch"]:
		for k in 100:
			var a := Vector2.from_angle(k * 2.4) * (110.0 + k * 4.4)
			if BurnedLayout.inside(at + a) and not Obstacles.blocks(at + a, 16.0):
				_horde.call("spawn", k % 24, at + a)
	if mode.begins_with("run"):
		_ev.call("release", int(mode.substr(3, 1)))
	if mode == "down_e":
		_ev.get("beams").call("drop", 1)
	if mode == "catch":
		_ev.call("release", 0)
		var b: Node = _ev.get("beast")
		b.set("state", 1)
		b.set("s", BurnedLayout.gate_s(0) + 185.0)
		b.set("way", -1.0)
		b.get("_body").call("loop", "Walk")
		_ev.get("beams").call("drop", 0)


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 479.0:
			_ev.set("seen", [_beast] as Array[int])
			_ev.set("phase", 3)
			_ev.call("_pick")
			_time(479.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		if _wait == 90:
			_shot("cartao%d" % _beast)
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
	while _i < MOVES.size() and ((int(MOVES[_i][1]) >= 0 and int(MOVES[_i][1]) != _beast) or (not _only.is_empty() and not _only.has(str(MOVES[_i][0])))):
		_i += 1
	if _i >= MOVES.size():
		quit(0)
		return true
	var m := MOVES[_i]
	var f := _wait - 130
	if f < 0:
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
	if f <= 0 or str(m[2]) != "":
		_player.global_position = c + (m[4] as Vector2)
		_player.set("velocity", Vector2.ZERO)
	if f == -30 and not _shown:
		_shown = true
		_shot("arena%d" % _beast)
	if f == 0:
		if str(m[2]) == "":
			mech.get("beams").call("drop", 0)
		var kit := Gyms.legend_of(SITE).team[0].kit
		for k in kit.size():
			if kit[k].id == str(m[2]):
				brain.call("_kit_start", k)
	var at: Array = m[5]
	var n := at.find(f)
	if n >= 0:
		_shot("golpe-%s%s-%d" % [m[0], str(_beast) if int(m[1]) < 0 else "", n])
		if n == at.size() - 1:
			_i += 1
			_wait = 0
			brain.call("halt")
			mech.call("clear_attack")
			mech.get("beams").call("restore")
	return false
