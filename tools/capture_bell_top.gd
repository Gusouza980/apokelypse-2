extends SceneTree

## Capturas da entrada do Ho-Oh e do Terraço das Sete Cores (plano docs/plans/2026-12-24-johto.md, "J13 (entrada e arena)").
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_bell_top.gd -- --out=/pasta [--woken=N] [--only=a,b] [--skip-intro]
## Tira os momentos de INTRO (s de cena) e, na luta, os de SHOTS: nome, golpe ("" nenhum, ringN o jogador toca o sino N), lugar do
## corpo e do jogador a partir do centro, tiques das fotos e se é na fase final. As pranchas saem de tools/bell_top_sheet.py.

const SITE := "bell_tower"
const INTRO: Array[float] = [0.5, 1.5, 3.55, 4.45, 5.25, 7.0, 7.95, 8.95, 9.62, 10.4, 11.85]
const SHOTS: Array[Array] = [
	["arena", "", Vector2(0, -352), Vector2(0, 70), [40], false],
	["norte", "", Vector2(-230, -330), Vector2(0, -610), [150], false],
	["oeste", "", Vector2(60, -300), Vector2(-390, -610), [150], false],
	["sul", "", Vector2(0, 60), Vector2(150, 640), [150], false],
	["leste", "", Vector2(0, -200), Vector2(650, -60), [150], false],
	["sinos", "ring4", Vector2(-60, -290), Vector2(120, 330), [70, 118], false],
	["penas", "rainbow-feathers", Vector2(-260, -140), Vector2(60, 80), [45, 90], false],
	["fogo", "sacred-fire", Vector2(-200, -180), Vector2(20, 60), [45, 130], false],
	["voo", "golden-pass", Vector2(-330, -160), Vector2(40, 80), [48, 85], false],
	["carrilhao", "carillon", Vector2(0, -130), Vector2(150, 160), [60, 135], false],
	["cinza", "sacred-ash", Vector2(-60, -330), Vector2(-20, 60), [60, 325], false],
	["ceu", "sky-star", Vector2(0, -330), Vector2(20, 60), [60, 150], false],
	["furia", "", Vector2(0, -352), Vector2(0, 70), [30, 60, 140], true],
	["furia-norte", "", Vector2(-230, -330), Vector2(0, -610), [150], true],
	["furia-sul", "", Vector2(0, 60), Vector2(-150, 640), [150], true],
	["furia-fogo", "sacred-fire", Vector2(-200, -180), Vector2(20, 60), [130], true],
	["furia-ceu", "sky-star", Vector2(0, -330), Vector2(20, 60), [60], true],
	["arco-iris", "rainbow-road", Vector2(-100, -240), Vector2(230, 60), [90, 200, 320], true],
]

var _out := "user://bell_top"
var _only: PackedStringArray = []
var _woken := 2
var _skip := false
var _scene: Node
var _run: Node
var _player: Node2D
var _i := 0
var _wait := 0
var _ready_scene := false
var _intro_i := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			_only = a.trim_prefix("--only=").split(",")
		if a.begins_with("--woken="):
			_woken = int(a.trim_prefix("--woken="))
		if a == "--skip-intro":
			_skip = true


func _physics_process(_d: float) -> bool:
	_wait += 1
	if _run != null and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if not _ready_scene:
		_boot()
		return false
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
			(load("res://scripts/bell_song.gd") as GDScript).set("woken", _woken)
			_run.set("time", 599.5)
			_run.set("_mark_cursor", 599.5)
		_wait = 0
		return false
	if str(gym.get("phase")) == "intro":
		var intro: Node = gym.call("intro")
		var t := float(intro.get("_t"))
		if _skip and t > 1.0:
			intro.call("skip")
		elif _intro_i < INTRO.size() and t >= INTRO[_intro_i]:
			_shot("entrada-%02d" % _intro_i)
			_intro_i += 1
		return false
	var body := gym.get("body") as Node2D if is_instance_valid(gym.get("body")) else null
	if str(gym.get("phase")) != "fight" or body == null:
		_wait = 0
		return false
	var arena: Node = gym.get("arena")
	var c: Vector2 = arena.get("center")
	var mech: Node = arena.get("mechanic")
	var brain: Node = gym.get("brain")
	var weapons := _player.get_node_or_null("Combat")
	if weapons != null:
		weapons.process_mode = Node.PROCESS_MODE_DISABLED
	while _i < SHOTS.size() and not _only.is_empty() and not _only.has(str(SHOTS[_i][0])):
		_i += 1
	if _i >= SHOTS.size():
		quit(0)
		return true
	var m := SHOTS[_i]
	var f := _wait - (150 if bool(m[5]) and _wait_rage else 40)
	if _wait == 1:
		arena.call("set_rage", bool(m[5]))
		_wait_rage = bool(m[5]) and not _raged
		_raged = bool(m[5])
		f = _wait - (150 if _wait_rage else 40)
	if f <= 0:
		body.global_position = c + (m[2] as Vector2)
		brain.set("_rest", 1.0e9)
	_player.global_position = c + (m[3] as Vector2)
	_player.set("velocity", Vector2.ZERO)
	body.set("hold_t", 0.2)
	if f == 0 and str(m[1]) != "":
		if str(m[1]).begins_with("ring"):
			(mech.get("chime") as Node).call("ring", int(str(m[1])))
		var kit := Gyms.legend_of(SITE).team[0].kit
		for k in kit.size():
			if kit[k].id == str(m[1]):
				brain.call("_kit_start", k)
	var at: Array = m[4]
	var n := at.find(f)
	if n >= 0:
		_shot("%s-%d" % [m[0], n])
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


var _wait_rage := false
var _raged := false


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
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	(get_first_node_in_group("horde") as Node).call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_run.set("time", 70.0)
	_run.set("_mark_cursor", 70.0)
	_ready_scene = true
	_wait = 0


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)
