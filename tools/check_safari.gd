extends SceneTree

## Caça da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_safari.gd
## Confere: horda 25% menor; a área troca a cada 200 s e pesa a sacola; o raro mexe o capim 2 s, a pressa gasta o tempo dele,
## a isca o segura e soma captura, a pedra atordoa; a Safari Ball gasta e acaba; o último que foge vira o chefe; a manada
## avisa, fere jogador e horda e vira para a isca; tudo sai quando o final começa.

const SITE := "safari_zone"

var _scene: Node
var _run: Node
var _horde: Node2D
var _player: Node2D
var _step := 0
var _wait := 0
var _ticks := 0
var _fail := ""
var _seen: Dictionary = {}


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("Rng").call("begin_run")


func _open(site: String) -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", site)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(site))
	cfg.set("dex", 4)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _begin(site: String) -> void:
	_run = _scene.get_node("RunDirector")
	_horde = _scene.get_node("Horda") as Node2D
	_player = _scene.get_node("Charmander") as Node2D
	_player.set("dev_god", true)
	_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", Regions.threat_of(site), SiteTheme.current()))
	_run.set("state", "playing")
	_run.set("xp_next", 1000000000)
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED


func _at(t: float) -> void:
	for m in [240, 360, 480]:
		(_run.get("_mark_done") as Dictionary)[m] = true
	_run.set("time", t)
	_run.set("_mark_cursor", t)


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[passo %d] %s" % [_step, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_safari: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true


var _hunt: Node ## SafariHunt (sem tipo: a classe usa autoloads que ainda não existem quando o check compila)


func _process(_delta: float) -> bool:
	_wait += 1
	_ticks += 1
	if _ticks > 6000:
		_check(false, "preso neste passo")
		return _finish()
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	match _step:
		0:
			root.get_node("SaveGame").call("use_memory_defaults")
			_check(is_equal_approx(SiteTheme.of(SITE).horde_k, 0.75) and is_equal_approx(SiteTheme.of("viridian_forest").horde_k, 1.0), "horda menor só aqui")
			Gyms.pick_legend(SITE, 123) # sobra de outra run
			_open(SITE)
			_next()
		1:
			if _wait < 5:
				return false
			_begin(SITE)
			_hunt = _run.get_node("Event")
			_check(Gyms.legend_of(SITE).leader == "Tauros", "run nova volta ao Tauros")
			_at(20.0)
			_hunt.set("_spawn_t", 1.0e9)
			_next()
		2:
			if _wait < 5:
				return false
			_check(int(_hunt.get("area")) == 0, "primeira área")
			_seen["w0"] = (_horde.get("run_cast").species_weight as PackedFloat32Array).duplicate()
			_at(200.5)
			_next()
		3:
			if _wait < 5:
				return false
			_check(int(_hunt.get("area")) == 1 and _horde.get("run_cast").species_weight != _seen["w0"], "aos 200 s a área e os pesos mudam")
			_player.global_position = _hunt.call("area_center")
			_next()
		4:
			if _wait < 20:
				return false
			_seen["r"] = _hunt.call("spawn_rare", _player.global_position, 123)
			_check(_seen["r"] != null and int(_seen["r"].get("mode")) == 0 and not bool(_hunt.call("throw_rock")), "no capim ainda não se mira")
			_next()
		5:
			if _wait < 125:
				return false
			var r: Node2D = _seen["r"]
			_check(int(r.get("mode")) == 1 and int(_hunt.get("shown_n")) == 1, "saiu do capim aos 2 s")
			_player.global_position = r.global_position + Vector2(400, 0)
			_seen["left"] = float(r.get("left"))
			_next()
		6:
			if _wait < 30:
				return false
			var r: Node2D = _seen["r"]
			_seen["calm"] = float(_seen["left"]) - float(r.get("left"))
			_seen["left"] = float(r.get("left"))
			_player.global_position = r.global_position + Vector2(60, 0)
			_next()
		7:
			if _wait < 30:
				return false
			var r: Node2D = _seen["r"]
			var rushed := float(_seen["left"]) - float(r.get("left"))
			_check(rushed > float(_seen["calm"]) * 2.5, "a pressa espanta: %.2f contra %.2f" % [rushed, _seen["calm"]])
			_check(bool(_hunt.call("throw_bait")) and not bool(_hunt.call("throw_bait")), "isca com recarga")
			_seen["left"] = float(r.get("left"))
			_next()
		8:
			if _wait < 60:
				return false
			var r: Node2D = _seen["r"]
			_check(int(r.get("mode")) == 2 and is_equal_approx(float(r.get("left")), float(_seen["left"])), "comendo, o tempo não corre")
			_check(int(_horde.get("_lure_n")) == 1, "a isca puxa a horda")
			_check(bool(_hunt.call("throw_rock")) and int(r.get("mode")) == 3 and is_equal_approx(float(r.get("bonus")), 0.42), "pedra atordoa e soma: %s" % r.get("bonus"))
			var cap: Node = _scene.find_child("AllyCapture", true, false)
			_player.global_position = r.global_position + Vector2(20, 0)
			_check(bool(cap.call("start_capture", r)) and int(_hunt.get("balls")) == 7, "a Safari Ball é gasta")
			_seen["cap"] = cap
			_next()
		9:
			# A cena da Pokébola e a comparação correm pelo fim direto (sorteio fora do teste).
			if _wait < 5:
				return false
			_seen["cap"].call("_on_cine_finished", false)
			_check(int(_hunt.get("fled_n")) == 1 and Gyms.legend_of(SITE).leader == "Scyther" and int(_hunt.get("boss_dex")) == 123, "o que escapou é o chefe")
			_check((_hunt.get("rares") as Array).is_empty() and str(_run.get("state")) == "playing", "a run segue")
			_hunt.set("balls", 0)
			_seen["r"] = _hunt.call("spawn_rare", _player.global_position, 115)
			_next()
		10:
			if _wait < 125:
				return false
			var r: Node2D = _seen["r"]
			_player.global_position = r.global_position + Vector2(20, 0)
			_check(not bool(_seen["cap"].call("start_capture", r)), "sem bola não captura")
			_player.global_position = r.global_position + Vector2(300, 0)
			r.set("left", 0.05)
			_next()
		11:
			if _wait < 90:
				return false
			_check(not is_instance_valid(_seen["r"]) and int(_hunt.get("fled_n")) == 2 and Gyms.legend_of(SITE).leader == "Kangaskhan", "fugiu por tempo e virou o chefe")
			_check(int(_horde.get("_lure_n")) == 0 or is_instance_valid(_hunt.get("bait")), "a isca solta a vaga")
			# Manada em cima do jogador, com inimigos na faixa.
			_player.global_position = _hunt.call("area_center")
			_player.set("dev_god", false)
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_at(299.95)
			_next()
		12:
			var herd: Variant = _hunt.get("herd")
			if _wait < 10:
				return false
			if _wait == 10:
				_check(herd != null and not bool(herd.get("running")), "aos 300 s o aviso começa")
			if is_instance_valid(herd) and _wait < 700:
				if bool(herd.get("running")) and not _seen.has("near"):
					_seen["near"] = true
					for k in 12:
						_horde.call("spawn", 0, _player.global_position + Vector2(-60 + 10 * k, 20), 50.0)
				_seen["ph"] = int(herd.get("player_hits"))
				_seen["hh"] = int(herd.get("horde_hits"))
				return false
			_check(int(_seen.get("ph", 0)) > 0 and float(_player.get("hp")) < 1.0e6, "a manada fere quem fica na faixa")
			_check(int(_seen.get("hh", 0)) > 0, "a manada atropela a horda")
			_player.set("dev_god", true)
			_hunt.set("bait_cd", 0.0)
			_hunt.call("begin_herd")
			_next()
		13:
			# Isca longe da faixa, jogada depois da trava: a manada vira.
			var herd: Variant = _hunt.get("herd")
			if is_instance_valid(herd) and _wait < 700:
				if bool(herd.get("running")) and not _seen.has("bait"):
					_seen["bait"] = true
					_player.set("aim_mouse", false)
					_player.set("aim", float(herd.get("heading")) + PI * 0.5)
					_player.set_physics_process(false)
					_hunt.call("throw_bait")
				_seen["turn"] = float(herd.get("turned"))
				return false
			_player.set_physics_process(true)
			_check(float(_seen.get("turn", 0.0)) > 0.1, "a isca vira a manada: %s" % _seen.get("turn"))
			_hunt.call("spawn_rare", _player.global_position)
			_hunt.call("begin_herd")
			_hunt.call("begin_herd")
			_at(599.5)
			_next()
		14:
			if _run.get_node_or_null("Gym") == null and _wait < 120:
				return false
			var battle := _run.get_node_or_null("Gym")
			_check(battle != null and str((battle.get("gym") as Object).get("leader")) == "Kangaskhan", "o final é o que fugiu")
			_check((_hunt.get("rares") as Array).is_empty() and not is_instance_valid(_hunt.get("bait")) and get_nodes_in_group("safari_herd").is_empty(), "nada da caça sobra na luta")
			return _finish()
	return false
