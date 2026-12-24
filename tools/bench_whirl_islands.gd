extends SceneTree

## Custo por quadro da luta e do evento das Ilhas Redemoinho (plano docs/plans/2026-12-24-johto.md, J14).
## Uso: __GL_SYNC_TO_VBLANK=0 godot --disable-vsync --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/bench_whirl_islands.gd [-- --rage | --map]
## Mede o tempo de parede entre quadros: a entrada (sem pular) e FIGHT_S s de luta com o Lugia atacando sozinho e o jogador
## andando em roda (imortal, sem armas). `--rage`: a luta medida é a fase final. `--map`: 600
## bichos junto de um redemoinho na tempestade, em fatias de 2 s com o evento ligado e desligado, alternadas.

const SITE := "whirl_islands"
const FIGHT_S := 10.0

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _wait := 0
var _rage := false
var _map := false
var _on := PackedFloat32Array()
var _off := PackedFloat32Array()
var _last := 0
var _phase := ""
var _intro := PackedFloat32Array()
var _fight := PackedFloat32Array()
var _draws := 0.0
var _fight_t := 0.0
var _ready_scene := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	for a in OS.get_cmdline_user_args():
		if a == "--rage":
			_rage = true
		if a == "--map":
			_map = true


func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	var ms := float(now - _last) / 1000.0
	_last = now
	if _phase == "intro":
		_intro.append(ms)
	elif _phase == "fight" and ms > 60.0:
		print("travada de %.0f ms aos %.2f s de luta (golpe %s)" % [ms, _fight_t, _run.get_node("Gym").get("arena").get("mechanic").get("what")])
	if _phase == "map" and _fight_t > 2.0 and fposmod(_fight_t, 2.0) > 0.2:
		(_on if int(_fight_t / 2.0) % 2 == 0 else _off).append(ms)
	if _phase == "fight" and _fight_t > 1.0:
		_fight.append(ms)
		_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	return false


func _physics_process(delta: float) -> bool:
	_wait += 1
	if _run != null and str(_run.get("state")) in ["levelup", "item"]:
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	if not _ready_scene:
		_boot()
		return false
	if _map:
		return _map_tick(delta)
	var gym := _run.get_node_or_null("Gym")
	if gym == null:
		if float(_run.get("time")) < 599.0:
			_run.set("time", 599.5)
			_run.set("_mark_cursor", 599.5)
		return false
	_phase = str(gym.get("phase"))
	if _phase != "fight" or not is_instance_valid(gym.get("body")):
		return false
	var body := gym.get("body") as Node2D
	var c: Vector2 = (gym.get("arena") as Node2D).get("center")
	if _fight_t == 0.0 and _rage:
		body.set("hp", float(body.get("max_hp")) * 0.2)
	_fight_t += delta
	_player.global_position = c + Vector2.from_angle(_fight_t * 0.7) * 150.0
	if _fight_t >= FIGHT_S + 1.0:
		_report("entrada", _intro)
		_report("arena", _fight)
		print("draws=%.0f gpu=\"%s\"" % [_draws / maxf(1.0, float(_fight.size())), RenderingServer.get_video_adapter_name()])
		quit(0)
		return true
	return false


func _map_tick(delta: float) -> bool:
	var horde: Variant = get_first_node_in_group("horde")
	var at := WhirlLayout.WHIRLS[3] + Vector2(-150, -130)
	if _phase == "":
		_phase = "map"
		_run.set("time", 301.0)
		_run.set("_mark_cursor", 301.0)
		get_first_node_in_group("clearing_map").call("warp_to", at)
	_player.global_position = at
	for k in 12:
		if int(horde.count) < 600:
			var q := at + Vector2.from_angle(float(_wait * 12 + k) * 2.4) * (90.0 + fposmod(float(_wait * 12 + k) * 7.0, 400.0))
			if WhirlLayout.inside(q):
				horde.call("spawn", k, q)
	_fight_t += delta
	var on := int(_fight_t / 2.0) % 2 == 0
	_ev.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
	var marks: CanvasItem = _ev.get("marks")
	marks.visible = on
	(_ev.get("_hud") as CanvasLayer).visible = on
	if _fight_t < 26.0:
		return false
	_report("evento ligado (%d bichos, levou %d)" % [horde.count, _ev.get("foe_rides")], _on)
	_report("evento desligado", _off)
	quit(0)
	return true


func _report(name: String, list: PackedFloat32Array) -> void:
	if list.is_empty():
		return
	var s := list.duplicate()
	s.sort()
	var sum := 0.0
	for v in s:
		sum += v
	print("BENCH rage=%s %s quadros=%d media=%.2f p95=%.2f p99=%.2f max=%.2f" % [_rage, name, s.size(), sum / float(s.size()),
		s[int(s.size() * 0.95)], s[int(s.size() * 0.99)], s[s.size() - 1]])


func _boot() -> void:
	if _scene == null:
		var cfg: Node = root.get_node("RunConfig")
		cfg.set("site", SITE)
		cfg.set("mode", "normal")
		cfg.set("threat", Regions.threat_of(SITE))
		cfg.set("dex", 4)
		root.get_node("SaveGame").call("use_memory_defaults")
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
	_ev = _run.get_node("Event")
	var theme: Object = load("res://scripts/site_theme.gd").call("current")
	(get_first_node_in_group("horde") as Node).call("set_cast", load("res://scripts/run_cast.gd").call("roll", root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(SITE), theme))
	_ready_scene = true
