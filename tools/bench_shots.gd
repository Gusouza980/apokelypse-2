extends SceneTree

## Carga do ShotSystem (plano golpes-agua-planta, T1): 1000 inimigos da horda num anel de 420 a
## 800 px e ~N tiros vivos voando no meio (90 px/s por 3 s: quase nenhum alcança o anel). Mede o
## custo de mover, consultar a grade e desenhar os tiros, sem o custo do dano em massa. Compara com
## o mesmo quadro sem tiros. Meta do CLAUDE.md 1.6: ~1000 inimigos e ~2000 projéteis.
## --cast=1 troca os 1000 Rattata parados por 1000 inimigos do elenco da run (RunCast, sacola do segundo 600) com as
## personalidades ligadas (investem, atiram, avisam no chão) entre 300 e 800 px, andando: a meta completa do
## plano horda-variada (1000 inimigos variados e agindo + 2000 tiros).
## --skin=1 liga a cor da skin do jogador nos tiros (Squirtle Halloween: Água em verde tóxico; plano skins-e-shinies-do-web,
## F2): mede o desvio por tiro no buffer e a troca de paleta no shader.
## Uso: godot --path . --fixed-fps 60 --disable-vsync -s tools/bench_shots.gd -- --shots=2000 [--cast=1] [--skin=1]

const WARMUP := 120
const FRAMES := 600

var _scene: Node
var _sys: Node
var _horde: Node
var _player: Node2D
var _frame := 0
var _phase := 0 ## 0 sem tiros, 1 com tiros
var _target := 2000
var _cast := false
var _skin := false
var _last := 0
var _ms := PackedFloat32Array()
var _move: Dictionary = {}
var _results: Array[String] = []


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--shots="):
			_target = int(arg.trim_prefix("--shots="))
		elif arg == "--cast=1":
			_cast = true
		elif arg == "--skin=1":
			_skin = true
	var cfg := root.get_node("RunConfig")
	cfg.dex = 7
	cfg.owned = [7] as Array[int]
	root.get_node("Rng").set("fixed_seed", 1)
	_move = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))["water-gun"]
	_move["id"] = "water-gun"
	_move["life"] = 3.0 ## vida longa e lenta para segurar muitos tiros vivos na tela
	_move["speed"] = 90.0
	_move["pierce"] = 0
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 3:
		_player = _scene.get_node("Charmander")
		_player.set("dev_god", true)
		(_player.get_node("MoveBag").get("moves") as Array).clear()
		_scene.get_node("RunDirector").set("state", "stress")
		for n in ["FaseFacil"]:
			var node := _scene.get_node_or_null(n)
			if node:
				node.queue_free()
		_horde = _scene.get_node("Horda")
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var cast: RunCast = null
		if _cast:
			cast = RunCast.roll(rng, -1, "normal")
			_horde.call("set_cast", cast)
		var sid := int(_horde.call("species_index", 19))
		if not _cast:
			# Horda parada no anel: sem isto ela anda até o jogador e os tiros a encontram.
			var spd: PackedFloat64Array = _horde.get("species_spd")
			spd[sid] = 0.0
			_horde.set("species_spd", spd)
		for k in 1000:
			var ring := Vector2.from_angle(rng.randf() * TAU) * (rng.randf_range(300, 800) if _cast else rng.randf_range(420, 800))
			var pick := cast.pick(600.0, rng) if _cast else sid
			var h := int(_horde.call("spawn", pick, _player.global_position + ring))
			var hp: PackedFloat64Array = _horde.get("hp")
			hp[int(_horde.call("index_of", h))] = 1.0e9
			_horde.set("hp", hp)
		_sys = (load("res://scripts/shot_system.gd") as GDScript).call("of", self)
		if _skin:
			_sys.call("set_skin_tints", {"water": Skins.attack_tint(7, "halloween", "water")})
		return false
	if _frame < 3:
		return false
	if _phase == 1:
		# Repõe até o alvo: 80 por quadro, em leque.
		var missing := mini(80, _target - int(_sys.call("alive")))
		for k in maxi(0, missing):
			_sys.call("fire", _move, _player.global_position, float(_frame * 40 + k) * 0.37, 1.0, Color.AQUA, 0)
	var now := Time.get_ticks_usec()
	var local := (_frame - 3) % (WARMUP + FRAMES)
	if local >= WARMUP and _last > 0:
		_ms.append(float(now - _last) / 1000.0)
	_last = now
	if local == WARMUP + FRAMES - 1:
		_report()
		_ms.resize(0)
		_phase += 1
		if _phase > 1:
			for line in _results:
				print(line)
			return true
	return false


func _report() -> void:
	var sorted := _ms.duplicate()
	sorted.sort()
	var total := 0.0
	for v in sorted:
		total += v
	var n := sorted.size()
	_results.append("SHOTS_BENCH tiros=%d vivos=%d avg=%.2f p95=%.2f p99=%.2f nodes=%d" % [
		_target if _phase == 1 else 0, int(_sys.call("alive")), total / n, sorted[int(n * 0.95)],
		sorted[mini(n - 1, int(n * 0.99))], int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
