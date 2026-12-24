extends SceneTree

## Capturas das Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14).
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_whirl_islands.gd -- --out=/pasta [--only=a,b]
## Mapa: nomes em SHOTS (o preparo diz a maré). `--at=x,y;x,y`: lugares soltos, sem HUD nem horda. Arena: `--moves` (MOVES do Lugia,
## com aviso, golpe e saída; antes deles pula a entrada). `--intro`: a entrada inteira, uma foto em cada instante de INTRO, e a volta.
## As pranchas de docs/johto saem de tools/whirl_sheet.py.

const SITE := "whirl_islands"
## Nome, lugar do jogador (px), quadros até a foto, preparo: run, fade, still, storm (raios pares alagados), warn (aviso de alagar),
## feather (pena na água), ride (entra no redemoinho), push (pego pela corrente). Com h no fim, a horda.
const SHOTS: Array[Array] = [
	["aquece", Vector2(0, 60), 900, "run"], # o aviso de conquista da sessão nova passa aqui
	["boca", Vector2(0, 40), 100, "run"],
	["ossario", Vector2(-1250, -790), 90, "run"],
	["templo", Vector2(60, -1040), 90, "run"],
	["cascatas", Vector2(1230, -790), 90, "run"],
	["medusas", Vector2(1230, 800), 90, "run"],
	["algas", Vector2(40, 1050), 90, "run"],
	["conchas", Vector2(-1230, 800), 90, "run"],
	["galeria", Vector2(-600, -400), 90, "run"],
	["perde", Vector2(1230, -790), 60, "fade"],
	["parado", Vector2(1230, -790), 40, "still"],
	["pena", Vector2(1230, 800), 90, "feather"],
	["pega", Vector2(1376, 900), 24, "ride"],
	["chega", Vector2(1376, 900), 58, "ride"],
	["alaga", Vector2(600, -400), 90, "warn"],
	["alagada", Vector2(700, -330), 90, "storm"],
	["corrente", Vector2(520, -346), 22, "push"],
	["tempestade", Vector2(0, 60), 90, "storm"],
	["horda", Vector2(1230, 800), 100, "runh"],
	["horda-aviso", Vector2(560, -300), 100, "warnh"],
	["horda-boca", Vector2(0, 40), 100, "stormh"],
	["atras", Vector2(-318, -1222), 60, "run"],
]
## Golpes: nome, id no kit, preparo da arena (pena, troca), deslocamento do corpo e do jogador em relação ao centro, tiques das fotos.
const INTRO: Array[float] = [0.9, 2.0, 3.3, 4.6, 5.3, 6.5, 7.3, 7.9, 8.8, 9.4, 9.75, 10.5, 11.9]
const MOVES: Array[Array] = [
	["arena", "", "", Vector2(0, -250), Vector2(0, 160), [20]],
	["leito", "", "", Vector2(-330, -330), Vector2(110, 20), [30]],
	["furia", "", "rage", Vector2(0, -250), Vector2(0, 160), [150]],
	["beira-norte", "", "", Vector2(-260, -520), Vector2(40, -700), [30]],
	["beira-sul", "", "", Vector2(-260, 420), Vector2(60, 716), [30]],
	["beira-leste", "", "", Vector2(420, -250), Vector2(700, 60), [30]],
	["beira-furia", "", "rage", Vector2(-260, -520), Vector2(40, -700), [150]],
	["troca", "", "fade", Vector2(0, -250), Vector2(250, 170), [50]],
	["pena", "", "feather", Vector2(0, -250), Vector2(250, -170), [40]],
	["aero", "aeroblast", "", Vector2(-250, 40), Vector2(170, 60), [40, 85]],
	["aero-volta", "aeroblast", "", Vector2(0, 0), Vector2(270, 176), [65, 82, 110]],
	["penas", "silver-feathers", "", Vector2(-260, -60), Vector2(130, 60), [40, 90]],
	["mergulho", "abyss-dive", "", Vector2(-260, -60), Vector2(130, 60), [40, 130, 190, 230]],
	["mergulho-preso", "abyss-dive", "", Vector2(100, 0), Vector2(310, 196), [180, 250]],
	["ressaca", "surge", "", Vector2(-260, -60), Vector2(130, 60), [70, 190, 232]],
	["canto", "abyss-song", "", Vector2(-200, -60), Vector2(130, 60), [60, 170]],
	["trombas", "waterspouts", "", Vector2(-200, -160), Vector2(60, 60), [50, 210]],
	["olho", "storm-eye", "rage", Vector2(-200, -60), Vector2(60, 60), [90, 185, 212]],
]

var _out := "user://whirl"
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
var _intro := false
var _intro_i := 0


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
		if a == "--intro":
			_moves = true
			_intro = true
		if a.begins_with("--at="):
			_spots.clear()
			_bare = true
			for s in a.trim_prefix("--at=").split(";"):
				var v := s.split(",")
				_spots.append(["at_%s_%s" % [v[0], v[1]], Vector2(float(v[0]), float(v[1])), 60, "run"])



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
	if not mode in ["ride", "push"]:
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


## Põe os redemoinhos na parte pedida.
func _prepare(mode: String, at: Vector2) -> void:
	var m := mode.trim_suffix("h")
	var wet := m in ["storm", "warn", "push"]
	_ev.set("_told", true)
	_ev.set("part", {"fade": 1, "still": 2}.get(m, 0))
	_ev.set("left", {"fade": 3.0, "still": 5.0}.get(m, 30.0))
	_ev.set("storm", wet)
	_ev.set("_feather_t", 1.0e9)
	_ev.set("feather", 1 if m in ["feather", "ride"] else -1)
	_ev.set("feather_at", 3 if m in ["feather", "ride"] else -1)
	_ev.set("flood_left", 5.0 if m == "warn" else 30.0)
	var mask := 0b010101 if m in ["storm", "push"] else 0
	_ev.set("dry_mask", mask)
	_ev.set("next_mask", 0b101010 if mask != 0 else 0b010101)
	WhirlLayout.set_flooded(mask)
	if mode.ends_with("h"):
		for k in 130:
			var q := at + Vector2.from_angle(k * 2.4) * (110.0 + k * 4.0)
			if WhirlLayout.inside(q) and not Obstacles.blocks(q, 16.0):
				_horde.call("spawn", k % 24, q)


func _final_tick() -> bool:
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
			(load("res://scripts/whirl_tide.gd").get("feathers") as Array).assign([0, 2])
			_time(599.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		if _intro:
			if _intro_i < INTRO.size() and _wait == roundi(INTRO[_intro_i] * 60.0):
				_shot("entrada-%02d" % _intro_i)
				_intro_i += 1
		elif _wait == 60:
			(gym.call("intro") as Node).call("skip")
		return false
	if _intro:
		if _wait == 50:
			_shot("entrada-volta")
			quit(0)
			return true
		if str(gym.get("phase")) != "fight":
			_wait = 0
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
		body.global_position = c + (m[3] as Vector2)
		brain.set("_rest", 1.0e9)
		mech.set("part", 1 if str(m[2]) == "fade" else 0)
		mech.set("left", 1.6 if str(m[2]) == "fade" else 30.0)
		mech.set("dizzy", 0.0)
		mech.set("choke", PackedFloat32Array([0.0, 0.0, 0.0, 0.0]))
		mech.set("feather", 0 if str(m[2]) == "feather" else -1)
		mech.set("feather_at", 1)
		mech.set("feather_t", PackedFloat32Array([29.0, 35.0, 41.0]))
		mech.call("set_rage", str(m[2]) == "rage")
	_player.global_position = c + (m[4] as Vector2)
	_player.set("velocity", Vector2.ZERO)
	if f < 200 and not bool(mech.get("under")):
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
	return false
