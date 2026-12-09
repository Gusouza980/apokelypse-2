extends SceneTree

## Custo da entrada épica e de um elite vivo (plano 2026-12-08-elites, E3). Monta a cena de estresse e alterna blocos:
## - "entrada": no começo do bloco o EliteRun põe o presságio (herald); o bloco cobre presságio, grito e ondas (BLOCK quadros);
##   o elite sai no fim do bloco. Contra um bloco "sem" do mesmo tamanho.
## - "vivo": um elite (Trampeiro + Salto, com poças à mostra) perto do jogador o bloco todo, contra um bloco sem elite.
## Mede o tempo de GPU do viewport principal (RenderingServer.viewport_get_measured_render_time_gpu), o do quadro e os
## monitores de processo e física. Blocos intercalados: a horda muda devagar, a diferença entre blocos é o custo. Precisa de janela.
## Uso:
##   __GL_SYNC_TO_VBLANK=0 godot --path . --fixed-fps 60 --disable-vsync -s res://tools/bench_elite_e3.gd -- \
##     --count=1000 --horde=1 --aim=auto --size=1920x1080 [--pairs=5]
## Imprime uma linha ELITE_BENCH por caso (gpu_on, gpu_off, frame, proc, phys).

const WARMUP := 240
const BLOCK := 210 ## presságio (72) + grito (96) + ondas (~25) e folga
const SKIP := 3

var _pairs := 5
var _stress: Node
var _frame := 0
var _case := -1
var _cases: Array[String] = ["entrada", "vivo"]
var _block := 0
var _in_block := 0
var _sum := {}
var _n := [0, 0]
var _last := 0
var _er: Node
var _player: Node2D
var _elite: Node2D


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pairs="):
			_pairs = int(arg.substr(8))


func _process(_delta: float) -> bool:
	if _stress == null:
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 99999.0)
		root.add_child(_stress)
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(), true)
		return false
	_frame += 1
	var now := Time.get_ticks_usec()
	var frame_ms := float(now - _last) / 1000.0
	_last = now
	if _frame < WARMUP:
		return false
	if _case < 0:
		_er = get_first_node_in_group("elite_run")
		_player = get_first_node_in_group("player") as Node2D
		_er.connect("arrived", func(e: Node2D) -> void: _tough(e))
		_next_case()
		return false
	var on := _block % 2 == 0
	_in_block += 1
	if _in_block > SKIP:
		var i := 0 if on else 1
		_add(i, "gpu", RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
		_add(i, "frame", frame_ms)
		_add(i, "proc", Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
		_add(i, "phys", Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		_n[i] += 1
	if _in_block >= BLOCK:
		_in_block = 0
		_end_block()
		_block += 1
		if _block >= _pairs * 2:
			_report()
			if not _next_case():
				return true
		_begin_block()
	return false


func _add(i: int, key: String, v: float) -> void:
	var k := "%s%d" % [key, i]
	_sum[k] = float(_sum.get(k, 0.0)) + v


func _tough(e: Node2D) -> void:
	e.set("max_hp", 1.0e9)
	e.set("hp", 1.0e9)
	_elite = e


func _next_case() -> bool:
	_case += 1
	if _case >= _cases.size():
		return false
	_block = 0
	_in_block = 0
	_sum = {}
	_n = [0, 0]
	_begin_block()
	return true


func _begin_block() -> void:
	if _block % 2 != 0:
		return
	var ids: Array[String] = ["trapper", "blink"]
	if _cases[_case] == "entrada":
		_er.call("herald", 300.0, ids)
	else:
		var e: Node2D = _er.call("summon", 300.0, ids)
		if e != null:
			var cry := e.get_node_or_null("Entrance")
			if cry != null:
				cry.free()
			e.set("hold_t", 0.0)
			var fx: Node = e.get_node("Affix")
			var pp := PackedVector2Array([_player.global_position + Vector2(-60, 40), _player.global_position + Vector2(90, 70), _player.global_position + Vector2(10, -80)])
			fx.set("pool_pos", pp)
			fx.set("pool_age", PackedFloat32Array([1.0, 3.0, 5.0]))


func _end_block() -> void:
	if _block % 2 != 0:
		return
	for e in get_nodes_in_group("elite"):
		e.free()
	_elite = null


func _report() -> void:
	var line := "ELITE_BENCH case=%s" % _cases[_case]
	for key in ["gpu", "frame", "proc", "phys"]:
		var a := float(_sum.get(key + "0", 0.0)) / maxf(1.0, float(_n[0]))
		var b := float(_sum.get(key + "1", 0.0)) / maxf(1.0, float(_n[1]))
		line += " %s_on=%.3f %s_off=%.3f %s_delta=%.3f" % [key, a, key, b, key, a - b]
	if _cases[_case] == "entrada":
		var cry := load("res://scripts/elite_entrance.gd") as GDScript
		var ticks := int(cry.get("push_ticks"))
		line += " push_ms_per_tick=%.3f push_ticks=%d" % [float(cry.get("push_usec")) / 1000.0 / maxf(1.0, float(ticks)), ticks]
	line += " frames=%d window=%dx%d gpu=\"%s\"" % [_n[0] + _n[1], root.size.x, root.size.y, RenderingServer.get_video_adapter_name()]
	print(line)
