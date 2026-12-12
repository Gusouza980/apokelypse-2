extends SceneTree

## Custo e capturas da entrada do Mewtwo (docs/plans/2026-11-29-mewtwo-surgimento-epico.md).
## Roda a partida real (modo fácil), pula para o chefe com debug_to_boss, deixa a cinemática
## inteira tocar e mais FIGHT segundos de luta na arena. Precisa de janela (sem --headless).
## Uso:
##   __GL_SYNC_TO_VBLANK=0 godot --path . --disable-vsync --fixed-fps 60 \
##     -s res://tools/bench_mewtwo.gd -- [--out=/pasta] [--fight=10] [--site=cerulean_cave]
## Com --out, salva quadros nos tempos da cinemática listados em SHOTS (cine_TT.png) e um da luta.
## Resultado: linhas "MEWBENCH cine ..." e "MEWBENCH fight ..." no stdout.

const SHOTS: Array[float] = [1.5, 3.25, 4.2, 6.0, 8.0, 9.9, 10.3, 12.0, 13.2, 14.0, 14.4, 15.75, 17.0, 20.5]

var _scene: Node
var _run: Node
var _intro: Node
var _out := ""
var _fight := 10.0
var _frame := 0
var _phase := 0
var _fight_clock := 0.0
var _last_usec := 0
var _cine_ms := PackedFloat32Array()
var _fight_ms := PackedFloat32Array()
var _draws := [0.0, 0.0]
var _nodes := [0.0, 0.0]
var _shot_i := 0
var _fight_shot := false


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--site="):
			root.get_node("RunConfig").set("site", arg.trim_prefix("--site="))
		elif arg.begins_with("--fight="):
			_fight = float(arg.substr(8))
	root.get_node("Rng").set("fixed_seed", 1)
	seed(1)
	root.get_node("RunConfig").set("dex", 4)
	root.get_node("RunConfig").set("mode", "easy")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	var player := _scene.get_node("Charmander")
	player.set("dev_god", true)
	player.set("aim_mouse", false)


func _process(_delta: float) -> bool:
	_frame += 1
	var now := Time.get_ticks_usec()
	var dt_ms := float(now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	if _frame == 3:
		_run = _scene.get_node("RunDirector")
		_run.call("debug_to_boss")
		_intro = _run.get_node("MewtwoCine/MewtwoIntro")
		_phase = 1
		return false
	if _phase == 1:
		var clock := float(_intro.call("clock"))
		if clock > 0.05:
			_sample(_cine_ms, 0, dt_ms)
		if _out != "" and _shot_i < SHOTS.size() and clock >= SHOTS[_shot_i]:
			_save("cine_%05.2f" % SHOTS[_shot_i])
			_shot_i += 1
		if str(_run.get("state")) == "playing":
			_phase = 2
		return false
	if _phase == 2:
		_fight_clock += 1.0 / 60.0
		_sample(_fight_ms, 1, dt_ms)
		if _out != "" and not _fight_shot and _fight_clock >= 3.0:
			_save("fight")
			_fight_shot = true
		if _fight_clock >= _fight:
			_report("cine", _cine_ms, 0)
			_report("fight", _fight_ms, 1)
			return true
	return false


func _sample(into: PackedFloat32Array, slot: int, dt_ms: float) -> void:
	into.append(dt_ms)
	_draws[slot] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_nodes[slot] += Performance.get_monitor(Performance.OBJECT_NODE_COUNT)


func _save(name_: String) -> void:
	var image := root.get_texture().get_image()
	image.save_png(_out.path_join(name_ + ".png"))


func _report(label: String, ms: PackedFloat32Array, slot: int) -> void:
	if ms.is_empty():
		print("MEWBENCH %s sem amostras" % label)
		return
	var sorted := ms.duplicate()
	sorted.sort()
	var total := 0.0
	for v in ms:
		total += v
	var n := sorted.size()
	print("MEWBENCH %s frames=%d avg=%.2f p95=%.2f p99=%.2f max=%.2f draws=%.0f nodes=%.0f gpu=\"%s\"" % [
		label, n, total / float(n), sorted[int(n * 0.95)], sorted[int(n * 0.99)], sorted[n - 1],
		_draws[slot] / float(n), _nodes[slot] / float(n), RenderingServer.get_video_adapter_name(),
	])
