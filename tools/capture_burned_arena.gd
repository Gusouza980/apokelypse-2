extends SceneTree

## Capturas da entrada e da arena final da Torre Queimada (plano docs/plans/2026-12-24-johto.md, "J6 (entrada e arena)").
## Uso: godot --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/capture_burned_arena.gd -- --out=/pasta --beast=0|1|2
##   [--marks=1,2] (marcas ganhas na caçada) [--at=0.5,1.6,...] (instantes da entrada, em s; padrão: TIMES da besta) [--arena=0] (só a entrada)
## Sai `entrada<besta>-<n>.png` em cada instante e, na luta: arena normal, com golpe, na beira, fase final e fase final com golpe.
## As pranchas de docs/johto saem de tools/burned_arena_sheet.py.

const SITE := "burned_tower"
const TIMES: Array = [
	[0.9, 1.62, 2.62, 3.42, 4.5, 5.2, 6.0, 6.95, 8.6],
	[0.9, 2.2, 3.5, 4.6, 5.9, 6.9, 7.3, 7.9, 8.9, 10.2],
	[0.8, 1.6, 2.5, 4.0, 4.9, 5.6, 6.7, 7.9, 9.4]]
## Golpe da foto normal e o da fase final, com os tiques das fotos.
const MOVE: Array = [["storm-spears", 62], ["eruption", 66], ["ice-spikes", 60]]
const BIG: Array = [["storm-run", 92], ["cataclysm", 104], ["crystal-wheel", 110]]

var _out := "user://burned"
var _beast := 0
var _marks: Array[int] = []
var _at: Array = []
var _arena := true
var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _wait := 0
var _ready_scene := false
var _n := 0
var _f := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			_out = a.trim_prefix("--out=")
		if a.begins_with("--beast="):
			_beast = int(a.trim_prefix("--beast="))
		if a.begins_with("--marks="):
			for s in a.trim_prefix("--marks=").split(",", false):
				_marks.append(int(s))
		if a.begins_with("--at="):
			for s in a.trim_prefix("--at=").split(",", false):
				_at.append(float(s))
		if a == "--arena=0":
			_arena = false
	if _at.is_empty():
		_at = TIMES[_beast]


func _process(_d: float) -> bool:
	# A entrada anda no _process (a árvore está parada): a foto sai aqui, no instante pedido.
	var gym := _run.get_node_or_null("Gym") if _run != null and is_instance_valid(_run) else null
	if gym != null and str(gym.get("phase")) == "intro" and _n < _at.size():
		var intro := gym.call("intro") as Node
		if float(intro.get("_t")) >= float(_at[_n]):
			_shot("entrada%d-%d" % [_beast, _n])
			_n += 1
	return false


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
		if float(_run.get("time")) < 479.0:
			(_ev.get("marks_won") as Array).assign(_marks)
			_ev.set("seen", [_beast] as Array[int])
			_ev.set("phase", 3)
			_ev.call("_pick")
			_run.set("time", 599.5)
			_run.set("_mark_cursor", 599.5)
		return false
	if str(gym.get("phase")) != "fight" or not is_instance_valid(gym.get("body")):
		return false
	if not _arena:
		quit(0)
		return true
	var body := gym.get("body") as Node2D
	var arena := gym.get("arena") as Node2D
	var c: Vector2 = arena.get("center")
	var mech: Node = arena.get("mechanic")
	var brain: Node = gym.get("brain")
	_f += 1
	if _f < 500 or _f > 620:
		brain.set("_rest", 1.0e9)
	var spot := Vector2(60, 60)
	if _f >= 300 and _f < 400:
		spot = Vector2(700, 150)
	elif _f >= 400 and _f < 500:
		spot = Vector2(-120, 715)
	if _f < 500 or _f >= 620:
		_player.global_position = c + spot
		_player.set("velocity", Vector2.ZERO)
	if _f < 300 or _f >= 620:
		body.global_position = c + Vector2(-200, -150)
	match _f:
		170:
			_shot("arena%d-normal" % _beast)
			_cast(gym, str(MOVE[_beast][0]))
		390:
			_shot("arena%d-beira" % _beast)
		490:
			_shot("arena%d-sul" % _beast)
			mech.call("clear_attack")
			arena.call("set_rage", true)
		780:
			_shot("arena%d-furia" % _beast)
			_cast(gym, str(BIG[_beast][0]))
	if _f == 170 + int(MOVE[_beast][1]):
		_shot("arena%d-golpe" % _beast)
	if _f == 780 + int(BIG[_beast][1]):
		_shot("arena%d-furia-golpe" % _beast)
		quit(0)
		return true
	return false


func _cast(gym: Node, id: String) -> void:
	var kit := Gyms.legend_of(SITE).team[0].kit
	for k in kit.size():
		if kit[k].id == id:
			(gym.get("brain") as Node).call("_kit_start", k)


func _shot(name: String) -> void:
	root.get_texture().get_image().save_png("%s/%s.png" % [_out, name])
	print("SHOT ", name)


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
	var weapons := _player.get_node_or_null("Combat")
	if weapons != null:
		weapons.process_mode = Node.PROCESS_MODE_DISABLED
	for n in _scene.find_children("*", "", true, false): # sem a horda da fase: só a cena
		if n.get_script() == load("res://scripts/easy_phase.gd"):
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_ev = _run.get_node("Event")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	(get_first_node_in_group("horde") as Node).call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_ready_scene = true
