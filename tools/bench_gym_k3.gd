extends SceneTree

## Custo da luta do líder (plano docs/plans/2026-12-09-kanto.md, fatia K3): a cena de estresse no Ginásio de Pewter sem
## horda, com a luta (arena, chão, peças de pedra, pedregulhos, muros, um chefe atirando) ou sem ela (`--plain`), por
## `SECS` s depois do aquecimento. O jogador é imortal e fica parado no lado dele do campo. Imprime "GYM_BENCH".
## Uso: __GL_SYNC_TO_VBLANK=0 godot --fixed-fps 60 --disable-vsync --path . -s res://tools/bench_gym_k3.gd [-- --plain]
## [--site=cerulean_gym] (fatia K5: outro ginásio; a linha mostra os contadores da mecânica que existirem)

const SECS := 20.0
const WARM := 3.0

var _stress: Node
var _run: Node
var _player: Node2D
var _plain := false
var _site := "pewter_gym"
var _t := 0.0
var _phase := 0
var _last := 0
var _ms := PackedFloat32Array()


func _initialize() -> void:
	_plain = OS.get_cmdline_user_args().has("--plain")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--site="):
			_site = arg.substr(7)


func _process(delta: float) -> bool:
	if _stress == null:
		var cfg := root.get_node("RunConfig")
		cfg.set("site", _site)
		cfg.set("mode", "normal")
		cfg.set("threat", Regions.threat_of(_site))
		_stress = (load("res://scenes/stress_horde.tscn") as PackedScene).instantiate()
		_stress.set("quit_when_done", false)
		_stress.set("duration", 9999.0)
		_stress.set("count", 0)
		_stress.set("use_horde", true)
		_stress.set("run_cast", true)
		_stress.set("floaters", false)
		root.add_child(_stress)
		return false
	if _player == null:
		_player = _stress.find_child("Charmander", true, false) as Node2D
		_run = _stress.find_child("RunDirector", true, false)
		return false
	_t += delta
	match _phase:
		0:
			if _t < 1.0:
				return false
			if not _plain:
				_run.set("time", float(_run.get("run_s")) - 0.05)
				_run.set("_mark_cursor", float(_run.get("run_s")) - 0.05)
				_run.set("state", "playing")
			_phase = 1
			_t = 0.0
		1:
			var gym := _run.get_node_or_null("Gym")
			if gym != null and gym.call("intro") != null and bool(gym.call("intro").call("playing")):
				gym.call("intro").call("skip")
			if _t < WARM:
				return false
			_phase = 2
			_t = 0.0
			_last = Time.get_ticks_usec()
		2:
			var now := Time.get_ticks_usec()
			_ms.append(float(now - _last) / 1000.0)
			_last = now
			if _t >= SECS:
				var sum := 0.0
				for v in _ms:
					sum += v
				var sorted := _ms.duplicate()
				sorted.sort()
				var gym := _run.get_node_or_null("Gym")
				var mech: Node = gym.get("arena").get("mechanic") if gym != null else null
				var extra := ""
				for key in ["dropped", "closes", "floods", "surges", "wet_s", "waves", "zaps", "player_hits", "puffs", "confusions", "vines_cast", "roots", "vents", "gas_ticks", "bombs", "clones_made", "mimics", "warps", "shots_warped", "shifts", "blinks", "lifts", "throws", "object_hits", "lava_ticks", "eruptions", "foe_burned", "quakes", "falls", "dives", "emerges"]:
					if mech != null and key in mech:
						extra += " %s=%s" % [key, str(snappedf(float(mech.get(key)), 0.1))]
				print("GYM_BENCH %s %s frames=%d avg=%.2f p95=%.2f nodes=%d draws=%d%s" % [_site, "plain" if _plain else "gym", _ms.size(),
					sum / float(_ms.size()), sorted[int(sorted.size() * 0.95)], int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
					int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), extra])
				quit()
				return true
	return false
