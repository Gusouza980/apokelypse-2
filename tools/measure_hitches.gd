extends SceneTree

## Travadas do começo da partida pelo caminho real (tela de loading, RunLoader), com janela e tempo de verdade:
## o bot gira, mira no inimigo mais perto e escolhe a primeira carta. Lista cada quadro acima de --over ms com os
## nós que nasceram nele. Rodar com o cache de shaders vazio e com ele cheio (plano 2026-12-23-travada-primeiro-tiro):
##   XDG_DATA_HOME=<pasta vazia> MESA_SHADER_CACHE_DISABLE=true godot --disable-vsync --path . --script res://tools/measure_hitches.gd -- --secs=25
## --boss: depois de 3 s pula para 1 s antes do chefe do local (e a entrada dele); --secs conta desde o começo.
## --loader=0: monta a cena direto, como as capturas e os checks fazem.

var _secs := 25.0
var _over := 40.0
var _dex := 4
var _site := ""
var _boss := false
var _hop := false
var _loader := true
var _scene: Node
var _director: Node
var _player: Node2D
var _last := 0
var _t0 := 0
var _born := PackedStringArray()
var _slow := 0
var _worst := 0.0
var _frames := 0
var _begin_ms := 0
var _seen_loading := false ## o diretor nasce em "playing" antes de o RunLoader o segurar


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--secs="):
			_secs = float(arg.substr(7))
		elif arg.begins_with("--over="):
			_over = float(arg.substr(7))
		elif arg.begins_with("--dex="):
			_dex = int(arg.substr(6))
		elif arg.begins_with("--site="):
			_site = arg.substr(7)
		elif arg == "--boss":
			_boss = true
		elif arg == "--loader=0":
			_loader = false
	_begin.call_deferred()


func _begin() -> void:
	root.get_node("SaveGame").call("use_memory_defaults")
	var cfg := root.get_node("RunConfig")
	cfg.set("mode", "easy")
	cfg.set("dex", _dex)
	cfg.set("owned", [_dex] as Array[int])
	if _site != "":
		cfg.set("site", _site)
	root.get_node("Rng").set("fixed_seed", 1)
	node_added.connect(func(n: Node) -> void: _born.append("%s:%s" % [n.get_parent().name if n.get_parent() else &"", n.name]))
	_begin_ms = Time.get_ticks_msec()
	if _loader:
		var blank := Node.new()
		root.add_child(blank)
		current_scene = blank
		(load("res://scripts/run_loader.gd") as GDScript).call("start", self)
	else:
		change_scene_to_file("res://scenes/slice_clearing.tscn")


func _process(_delta: float) -> bool:
	var now := Time.get_ticks_usec()
	if _director == null:
		if current_scene == null or not current_scene.has_node("RunDirector"):
			return false
		var d := current_scene.get_node("RunDirector")
		_seen_loading = _seen_loading or str(d.get("state")) == "loading" or not _loader
		if not _seen_loading or paused or str(d.get("state")) != "playing":
			return false
		_scene = current_scene
		_director = d
		_player = _scene.get_node("Charmander")
		_player.set("aim_mouse", false)
		_t0 = now
		_last = now
		_born.clear()
		print("jogando depois de %d ms de carga" % (Time.get_ticks_msec() - _begin_ms))
		return false
	var ms := float(now - _last) / 1000.0
	_last = now
	_frames += 1
	_worst = maxf(_worst, ms)
	if ms > _over:
		_slow += 1
		print("t=%.2f s  %.0f ms  estado=%s  nasceram %d: %s" % [float(now - _t0) / 1.0e6, ms, _director.get("state"), _born.size(), ", ".join(_born.slice(0, 7))])
	_born.clear()
	if str(_director.get("state")) == "levelup" and _scene.get_node_or_null("LevelUI") != null:
		_scene.get_node("LevelUI").call("_choose", 0)
	_player.set("hp", _player.get("max_hp"))
	if _boss and not _hop and now - _t0 > 3000000:
		_hop = true
		var end := float((load("res://scripts/regions.gd").call("site", _site) as Object).get("duration_s")) - 1.0
		_director.set("time", end)
		_director.set("_mark_cursor", end)
	var gym := _director.get_node_or_null("Gym")
	if gym != null and str(gym.get("phase")) == "intro" and gym.call("intro") != null and Engine.get_process_frames() % 60 == 0:
		(gym.call("intro") as Node).call("skip")
	if float(now - _t0) / 1.0e6 >= _secs:
		print("HITCHES total=%d pior=%.0f ms quadros=%d media=%.1f ms" % [_slow, _worst, _frames, _secs * 1000.0 / float(_frames)])
		quit(0)
	return false
