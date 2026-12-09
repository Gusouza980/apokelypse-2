extends SceneTree

## Custo da camada do clima (plano 2026-12-08-clima, W3). Monta a cena de estresse e, para cada clima forçado no máximo,
## alterna blocos de BLOCK quadros com a camada à mostra e escondida, medindo o tempo de GPU do viewport principal
## (RenderingServer.viewport_get_measured_render_time_gpu) e o do quadro. Blocos intercalados: a horda e o resto da cena
## mudam devagar, então a diferença entre os blocos é o custo da camada. Precisa de janela.
## Uso:
##   __GL_SYNC_TO_VBLANK=0 godot --path . --fixed-fps 60 --disable-vsync -s res://tools/bench_weather_w3.gd -- \
##     --count=1000 --horde=1 --aim=auto --size=1920x1080 [--pairs=6]
## Imprime uma linha WEATHER_BENCH por clima (gpu_on, gpu_off, delta, frame_on, frame_off).

const KINDS: Array[String] = ["rain", "snow", "sand", "sun", "fog"]
const WARMUP := 240 ## quadros antes de medir (horda cheia)
const BLOCK := 30
const SKIP := 3 ## quadros descartados no começo de cada bloco (troca de estado)

var _pairs := 6
var _stress: Node
var _fx: CanvasItem
var _frame := 0
var _kind := -1
var _block := 0
var _in_block := 0
var _gpu := [0.0, 0.0]
var _cpu := [0.0, 0.0]
var _n := [0, 0]
var _last := 0
var _W: GDScript


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--pairs="):
			_pairs = int(arg.substr(8))
	_W = load("res://scripts/weather.gd")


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
	if _fx == null:
		_fx = _stress.find_child("WeatherFx", true, false) as CanvasItem
		_next_kind()
		return false
	var on := _block % 2 == 0
	_in_block += 1
	if _in_block > SKIP:
		var i := 0 if on else 1
		_gpu[i] += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
		_cpu[i] += frame_ms
		_n[i] += 1
	if _in_block >= BLOCK:
		_in_block = 0
		_block += 1
		_fx.visible = _block % 2 == 0
		if _block >= _pairs * 2:
			_report()
			if not _next_kind():
				return true
	return false


func _next_kind() -> bool:
	_kind += 1
	if _kind >= KINDS.size():
		return false
	_W.call("start", KINDS[_kind], 1.0e6, true)
	_fx.call("_on_started", KINDS[_kind])
	_fx.visible = true
	_block = 0
	_in_block = 0
	_gpu = [0.0, 0.0]
	_cpu = [0.0, 0.0]
	_n = [0, 0]
	return true


func _report() -> void:
	var g_on: float = _gpu[0] / maxf(1.0, float(_n[0]))
	var g_off: float = _gpu[1] / maxf(1.0, float(_n[1]))
	var c_on: float = _cpu[0] / maxf(1.0, float(_n[0]))
	var c_off: float = _cpu[1] / maxf(1.0, float(_n[1]))
	print("WEATHER_BENCH kind=%s gpu_on=%.3f gpu_off=%.3f gpu_delta=%.3f frame_on=%.2f frame_off=%.2f frames=%d window=%dx%d gpu=\"%s\"" % [
		KINDS[_kind], g_on, g_off, g_on - g_off, c_on, c_off, _n[0] + _n[1], root.size.x, root.size.y, RenderingServer.get_video_adapter_name()])
