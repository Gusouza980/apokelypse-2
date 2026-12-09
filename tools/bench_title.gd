extends SceneTree

## Mede o tempo de quadro da tela inicial (plano acampamento-inicio, seção 5).
## Uso: godot --path . --fixed-fps 60 --disable-vsync -s tools/bench_title.gd [-- --tabs]
## Com --tabs, troca de aba a cada 45 quadros (se o título tiver `select_tab`).

const WARMUP := 60
const FRAMES := 900
const TABS: Array[String] = ["play", "collection", "progress", "market", "journal"]

var _scene: Node
var _count := 0
var _last := 0
var _ms := PackedFloat32Array()
var _nodes := 0.0
var _draws := 0.0
var _tabs := false


func _initialize() -> void:
	_tabs = OS.get_cmdline_user_args().has("--tabs")
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_count += 1
	var now := Time.get_ticks_usec()
	if _count > WARMUP:
		_ms.append(float(now - _last) / 1000.0)
		_nodes += Performance.get_monitor(Performance.OBJECT_NODE_COUNT)
		_draws += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
	_last = now
	if _tabs and _count % 45 == 0 and _scene.has_method("select_tab"):
		_scene.call("select_tab", TABS[(_count / 45) % TABS.size()])
	if _count < WARMUP + FRAMES:
		return false
	var sorted := _ms.duplicate()
	sorted.sort()
	var total := 0.0
	for v in sorted:
		total += v
	var n := float(sorted.size())
	print("TITLE tabs=%s frames=%d avg=%.2f p95=%.2f p99=%.2f max=%.2f nodes=%d draws=%d" % [
		str(_tabs), sorted.size(), total / n, _pct(sorted, 0.95), _pct(sorted, 0.99),
		sorted[sorted.size() - 1], int(_nodes / n), int(_draws / n)])
	return true


func _pct(sorted: PackedFloat32Array, q: float) -> float:
	return sorted[clampi(int(ceil(q * float(sorted.size()))) - 1, 0, sorted.size() - 1)]
