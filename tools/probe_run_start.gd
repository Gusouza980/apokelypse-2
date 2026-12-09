extends SceneTree

## Medição do começo de uma run (análise do engasgo dos primeiros segundos). Precisa de janela, SEM
## --fixed-fps (tempo real). Uso: godot --path . -s res://tools/probe_run_start.gd [-- --secs=15 --dex=4]
## Entra na run como o botão Partir faz (mode + change_scene_to_file) e anota cada quadro acima de 25 ms
## com o tempo desde a entrada, além do tempo gasto na troca de cena. O Charmander anda em círculo (a tecla
## física não dá para simular), a Brasa e a horda rodam como numa partida de verdade.
## Com --thr=N muda o limite do que conta como engasgo (ms).

var _secs := 15.0
var _t0 := 0
var _frame := 0
var _last := 0
var _title: Node
var _in_run := false
var _stalls: Array[String] = []
var _slow := 0
var _total := 0
var _worst := 0.0
var _loading := false
var _load_worst := 0.0
var _thr := 25.0
var _warm := false
var _warm_at := -1
var _stopped_noted := false
var _player: Node2D
var _first_run_frame_ms := 0.0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--secs="):
			_secs = float(arg.substr(7))
		elif arg.begins_with("--thr="):
			_thr = float(arg.substr(6))
		elif arg == "--warm":
			_warm = true
		elif arg.begins_with("--dex="):
			root.get_node("RunConfig").dex = int(arg.substr(6))
	_title = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_title)


func _process(_delta: float) -> bool:
	_frame += 1
	var now := Time.get_ticks_usec()
	if _frame == 90 and not _in_run:
		_title.call("confirm_mode")
		_in_run = true
		_t0 = Time.get_ticks_usec()
		_last = _t0
		_loading = true
		return false
	if not _in_run:
		return false
	# Loading (RunLoader): mede quanto dura e o pior quadro; a partida só conta depois dele.
	if _loading:
		if root.has_node("RunLoader") or current_scene == null or current_scene.name == "Title":
			_load_worst = maxf(_load_worst, float(now - _last) / 1000.0)
			_last = now
			return false
		_loading = false
		print("PROBE loading ms ", snappedf(float(now - _t0) / 1000.0, 1.0), "; pior quadro do loading ms ", snappedf(_load_worst, 0.1))
		_t0 = now
		_last = now
		return false
	var dt := float(now - _last) / 1000.0
	_last = now
	var since := float(now - _t0) / 1000000.0
	_total += 1
	if _player == null and current_scene != null:
		_player = current_scene.get_node_or_null("Charmander") as Node2D
	if _player != null and is_instance_valid(_player):
		_player.set_physics_process(true)
		_player.global_position += Vector2.from_angle(since * 0.8) * 2.1
		# A mira vai para o inimigo mais perto (como a mira do mouse faria), para a Brasa acertar, matar e soltar loot.
		var foe: int = int(root.get_node("Combat").call("nearest_ref", _player.global_position, 500.0))
		if foe != int(root.get_node("Combat").get("NONE")):
			_player.set("aim", (root.get_node("Combat").call("pos", foe) - _player.global_position).angle())
		_player.set("aim_mouse", false)
	if _total == 1:
		_first_run_frame_ms = dt
		if _warm:
			_do_warm()
			_warm_at = _total
	if _warm_at > 0 and _total == _warm_at + 3:
		current_scene.get_node("Horda").call("clear")
	if dt > _thr:
		_slow += 1
		var run: Node = current_scene.get_node_or_null("RunDirector") if current_scene else null
		var horde: Node = current_scene.get_node_or_null("Horda") if current_scene else null
		_stalls.append("%.2fs %.0fms [nível %s, tempo %.1f, mortes %s, vivos %s, nós %d]" % [since, dt,
			str(run.get("level")) if run else "?", float(run.get("time")) if run else 0.0, str(run.get("kills")) if run else "?",
			str(horde.call("alive_count")) if horde else "?", int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))])
	_worst = maxf(_worst, dt)
	var run2: Node = current_scene.get_node_or_null("RunDirector") if current_scene else null
	if run2 != null and str(run2.get("state")) != "playing" and not _stopped_noted:
		_stopped_noted = true
		print("PROBE a partida saiu de 'playing' em ", snappedf(since, 0.1), " s (estado ", run2.get("state"), ", nível ", run2.get("level"), ")")
	if since >= _secs or (run2 != null and str(run2.get("state")) != "playing"):
		print("PROBE primeiro quadro da partida ms ", snappedf(_first_run_frame_ms, 0.1))
		print("PROBE quadros ", _total, " acima de ", _thr, " ms: ", _slow, " pior: ", snappedf(_worst, 0.1), " ms")
		var meter: Variant = load("res://scripts/damage_meter.gd")
		print("PROBE dano causado ", snappedf(float(meter.call("total")) if meter.has_method("total") else -1.0, 1.0), ", vida do jogador ", str(_player.get("hp")) if _player else "?", ", mortes ", str(current_scene.get_node("RunDirector").get("kills")))
		print("PROBE engasgos: ", " | ".join(_stalls.slice(0, 40)))
		quit()
		return true
	return false


## Experimento (--warm): cria já no começo o que a partida cria só no primeiro uso: a camada de efeitos
## (FireFx), as partículas em lote e uma criatura de cada espécie da horda, fora da tela.
func _do_warm() -> void:
	var far := Vector2(90000, 90000)
	var fx: GDScript = load("res://scripts/fire_fx.gd")
	fx.call("spawn", self, 0, far, Vector2(2, 2), 0.1)
	var parts: GDScript = load("res://scripts/fx_particles.gd")
	for kind in 8:
		parts.call("burst", self, kind, far, 1, 10.0, 0.0, 0.1, Color.WHITE, 3.0, 0.1)
	var horde: Node = current_scene.get_node("Horda")
	for sid in int(horde.call("species_count")):
		horde.call("spawn", sid, far)
