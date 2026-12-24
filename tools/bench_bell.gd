extends SceneTree

## Custo por quadro da entrada e da luta da Torre Sino, e o do evento do mapa (plano docs/plans/2026-12-24-johto.md, J13).
## Uso: __GL_SYNC_TO_VBLANK=0 godot --disable-vsync --fixed-fps 60 --resolution 1280x720 --path . --script res://tools/bench_bell.gd [-- --rage | --event]
## Mede o tempo de parede entre quadros: a entrada inteira (sem pular) e FIGHT_S s de luta com o Ho-Oh atacando sozinho e o jogador
## andando em roda (imortal, sem armas). `--rage`: a luta medida é a fase final.
## Como no carregamento do jogo (run_loader.gd), a camada FireFx nasce antes: sem isso, a 1ª queimadura do Charmander trava ~0,7 s.
## `--event`: no mapa, com 1000 inimigos vivos e uma corrente de sinos tocada a cada 2 s; imprime µs por tick de BellSong.

const SITE := "bell_tower"
const FIGHT_S := 10.0

var _scene: Node
var _run: Node
var _player: Node2D
var _ev: Node
var _wait := 0
var _rage := false
var _event := false
var _waves := 0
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
		elif a == "--event":
			_event = true


func _process(_d: float) -> bool:
	var now := Time.get_ticks_usec()
	var ms := float(now - _last) / 1000.0
	_last = now
	if _phase == "intro":
		_intro.append(ms)
	elif _phase == "fight" and ms > 60.0:
		print("travada de %.0f ms aos %.2f s de luta, golpe %s (script: process %.0f ms, physics %.0f ms)" % [ms, _fight_t, (_run.get_node("Gym").get("arena") as Node).get("mechanic").get("what"),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
	if _phase in ["intro", "gap"] and ms > 40.0:
		print("quadro de %.0f ms na fase %s (quadro %d da entrada; script: process %.0f ms, physics %.0f ms)" % [ms, _phase, _intro.size(),
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0])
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
	if _event:
		return _measure_event()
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


## 60 ticks de aquecimento e 900 medidos; a horda é completada até 1000 a cada tick.
func _measure_event() -> bool:
	var horde: Variant = get_first_node_in_group("horde")
	var ev: Variant = _ev
	_fight_t += 1.0
	_player.global_position = Vector2(0, 40)
	while horde.count < 1000:
		var i := int(horde.count)
		if int(horde.call("spawn", i % 24, Vector2.from_angle(i * 2.4) * (120.0 + float(i % 40) * 14.0))) < 0:
			break
	if _fight_t == 60.0:
		ev.usec = 0.0
		ev.ticks = 0
	if int(_fight_t) % 120 == 0:
		ev.chime.ready_all()
		ev.chime.ring(int(_fight_t / 120.0) % 7)
	_waves = maxi(_waves, ev.chime.w_at.size())
	if _fight_t >= 960.0:
		print("BENCH evento vivos=%d ticks=%d media_us=%.1f ondas_max=%d feridos=%d" % [horde.count, ev.ticks, ev.usec / maxf(1.0, ev.ticks), _waves, ev.struck])
		quit(0)
		return true
	return false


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
	var fx: GDScript = load("res://scripts/fire_fx.gd")
	fx.call("spawn", self, fx.get_script_constant_map()["FLARE"], Vector2(-9000, -9000), Vector2(2, 2), 0.1)
	_ready_scene = true
