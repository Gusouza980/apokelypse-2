extends SceneTree

## Quadros da entrada do Mew e da luta no Jardim das Pegadas (docs/plans/2026-12-04-mew-jogo-da-imitacao.md).
## Precisa de janela.
## Uso:
##   godot --fixed-fps 60 --path . -s res://tools/capture_mew_intro.gd -- --out=/pasta [--dex=4] [--tag=mew]
##         [--at=1.3,2.2,...] [--fight=3]
## Salva TAG_dDEX_tNN.NN.png nos instantes da cena (segundos de mew_cue.gd) e, com --fight=N, um
## quadro N s depois de o controle voltar. Não grava o save.
## --bench=1: não salva quadros; mede o tempo de quadro da cena inteira e de --fight s de luta e
## imprime "MEWINTRO cine ..." e "MEWINTRO fight ..." (rodar com __GL_SYNC_TO_VBLANK=0 --disable-vsync).

const DEFAULT_AT: Array[float] = [0.9, 1.35, 1.8, 2.35, 2.7, 4.1, 5.6, 6.3, 7.6, 8.6, 9.3, 9.95, 10.2, 10.8, 11.25, 11.6, 11.95, 12.35, 12.6, 13.3, 13.9, 14.45]

var _out := "user://"
var _tag := "mew"
var _dex := 4
var _at: Array[float] = []
var _fight := 3.0
var _scene: Node
var _frame := 0
var _next := 0
var _fight_t := -1.0
var _done_fight := false
var _bench := false
var _legend := 151 ## --legend=N: outro lendário (comparação da luta na arena genérica)
var _last_usec := 0
var _cine_ms := PackedFloat32Array()
var _fight_ms := PackedFloat32Array()
var _draws := [0.0, 0.0]
var _nodes := [0.0, 0.0]
var _label := "MEWINTRO" ## prefixo das linhas de medição (capture_moltres_intro.gd usa outro)


func _initialize() -> void:
	_at = DEFAULT_AT.duplicate()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.substr(6)
		elif arg.begins_with("--tag="):
			_tag = arg.substr(6)
		elif arg.begins_with("--dex="):
			_dex = int(arg.substr(6))
		elif arg.begins_with("--fight="):
			_fight = float(arg.substr(8))
		elif arg.begins_with("--legend="):
			_legend = int(arg.substr(9))
		elif arg.begins_with("--bench="):
			_bench = arg.substr(8) != "0"
		elif arg.begins_with("--at="):
			_at.clear()
			for part in arg.substr(5).split(","):
				_at.append(float(part))
	root.get_node("SaveGame").set("enabled", false)
	var numbers: Variant = load("res://scripts/damage_numbers.gd")
	numbers.enabled = false
	root.get_node("Rng").set("fixed_seed", 1)
	seed(1)
	var cfg := root.get_node("RunConfig")
	cfg.dex = _dex
	cfg.mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	(_scene.get_node("Charmander") as Node2D).set("dev_god", true)


func _process(delta: float) -> bool:
	_frame += 1
	var now := Time.get_ticks_usec()
	var dt_ms := float(now - _last_usec) / 1000.0 if _last_usec > 0 else 0.0
	_last_usec = now
	if _frame < 5:
		return false
	var run: Node = _scene.get_node("RunDirector")
	var rift: Node = run.get_node("Rift")
	if _frame == 5:
		if _legend == 151:
			run.call("debug_mew_rift")
		else:
			rift.call("debug_force", _legend)
		return false
	var intro: Node = rift.call("intro")
	if intro:
		var t := float(intro.call("clock"))
		if _bench:
			if t > 0.05:
				_sample(0, dt_ms)
			return false
		if _next < _at.size() and t >= _at[_next]:
			_save("t%05.2f" % _at[_next])
			_next += 1
		return false
	if str(rift.call("phase")) == "fight":
		if _fight_t < 0.0:
			_fight_t = 0.0
		_fight_t += delta
		if _bench:
			_sample(1, dt_ms)
			if _fight_t >= _fight:
				_report("cine", 0)
				_report("fight", 1)
				return true
			return false
		if _fight <= 0.0 or (_fight_t >= _fight and not _done_fight):
			if _fight > 0.0:
				_save("luta")
			_done_fight = true
			return true
	return _frame > 6000


func _save(name_: String) -> void:
	var image := root.get_texture().get_image()
	image.save_png("%s/%s_d%d_%s.png" % [_out, _tag, _dex, name_])


func _sample(slot: int, dt_ms: float) -> void:
	if slot == 0:
		_cine_ms.append(dt_ms)
	else:
		_fight_ms.append(dt_ms)
	_draws[slot] += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_nodes[slot] += Performance.get_monitor(Performance.OBJECT_NODE_COUNT)


func _report(label: String, slot: int) -> void:
	var ms := _cine_ms if slot == 0 else _fight_ms
	if ms.is_empty():
		print("%s %s sem amostras" % [_label, label])
		return
	var sorted := ms.duplicate()
	sorted.sort()
	var total := 0.0
	for v in ms:
		total += v
	var n := sorted.size()
	var worst := 0
	for i in ms.size():
		if ms[i] > ms[worst]:
			worst = i
	print("%s %s dex=%d frames=%d avg=%.2f p95=%.2f p99=%.2f max=%.2f (quadro %d) draws=%.0f nodes=%.0f window=%dx%d gpu=\"%s\"" % [
		_label, label, _dex, n, total / float(n), sorted[int(n * 0.95)], sorted[int(n * 0.99)], sorted[n - 1], worst,
		_draws[slot] / float(n), _nodes[slot] / float(n), root.size.x, root.size.y, RenderingServer.get_video_adapter_name(),
	])
