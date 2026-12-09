extends SceneTree

## Custo de gravar o save (plano persistencia, seção 4): save cheio, com os 969 Pokémon possuídos,
## 30 gravações. Meta: menos de 5 ms por gravação (um ticket pego no meio da horda grava).
## Uso: godot --headless --path . -s tools/bench_save.gd

const FILE := "user://save_bench.json"
const RUNS := 30

var _frames := 0


## No _process: o _ready do autoload SaveGame só roda depois do _initialize do script.
func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_run()
	return true


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	save.set("path", FILE)
	save.set("enabled", true)
	var all: Array[int] = []
	for dex in range(1, 970):
		all.append(dex)
	cfg.owned = all
	save.call("pull_from_config", "gacha")
	var times := PackedFloat32Array()
	for _i in RUNS:
		var t0 := Time.get_ticks_usec()
		save.call("commit", "gacha")
		times.append(float(Time.get_ticks_usec() - t0) / 1000.0)
	times.sort()
	var total := 0.0
	for v in times:
		total += v
	var size := FileAccess.get_file_as_bytes(FILE).size()
	print("SAVE_BENCH owned=%d bytes=%d avg=%.2f p50=%.2f max=%.2f" % [all.size(), size, total / RUNS, times[RUNS / 2], times[RUNS - 1]])
	for side in ["", ".tmp", ".bak", ".bad"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_bench%s.json" % side))
