extends SceneTree

## Raro gigante, final da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_safari_boss.gd [-- --dex=115] [-- --fall]
## Confere, para um dos cinco (128 sem argumento): dados dos cinco; vida, arena e duas fases com todos os golpes do kit; a
## investida na rocha derruba; vencer paga o local. Com --fall, a derrota encerra a run e não grava a vitória.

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
		print("check_safari_boss: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true


var _battle: Node
var _dex := 128
var _fall := false


func _data() -> void:
	var all := Gyms.legend_dexes(SITE)
	_check(all.size() == 5, "cinco chefes: %s" % [all])
	for dex: int in all:
		_check(Gyms.pick_legend(SITE, dex), "escolha %d" % dex)
		var g := Gyms.legend_of(SITE)
		_check(g.team[0].dex == dex and g.team[0].kit.size() == 4 and g.team[0].phases == 2 and g.tiles == 20, "ficha de %d" % dex)
		for m in g.team[0].kit:
			_check(m.tele >= 0.6, "%s: aviso curto (%.2f)" % [m.id, m.tele])
	for a: Dictionary in SiteTheme.of(SITE).event_cfg["areas"]:
		for r: Variant in a["rares"]:
			_check(all.has(int(r)), "o raro %s tem luta" % r)


func _process(_delta: float) -> bool:
	_wait += 1
	_ticks += 1
	if _ticks > 7000:
		_check(false, "preso neste passo")
		return _finish()
	match _step:
		0:
			for a in OS.get_cmdline_user_args():
				if a.begins_with("--dex="):
					_dex = int(a.trim_prefix("--dex="))
				if a == "--fall":
					_fall = true
			root.get_node("SaveGame").call("use_memory_defaults")
			_data()
			_open(SITE)
			_next()
		1:
			if _wait < 5:
				return false
			_begin(SITE)
			Gyms.pick_legend(SITE, _dex)
			_at(599.5)
			_next()
		2:
			_battle = _run.get_node_or_null("Gym")
			if _battle == null or str(_battle.get("phase")) != "fight":
				_check(_wait < 900, "a luta não começou")
				return _finish() if _wait >= 900 else false
			var body := _battle.get("body") as Node2D
			var want := 60000.0 * float(root.get_node("RunConfig").call("boss_hp_mul")) * Regions.threat_of(SITE)
			_check(int(body.get("dex")) == _dex and absf(float(body.get("max_hp")) - want) < 2.0, "vida %s, esperada %s" % [body.get("max_hp"), want])
			_check(is_equal_approx(float((_battle.get("arena") as Node).get("radius")), 640.0), "arena de 640 px")
			_check((body.get_meta("hud_marks") as PackedFloat32Array).size() == 1, "um traço de fase")
			if _fall:
				_player.set("dev_god", false)
				_player.call("hurt", 1.0e9, "check")
				_step = 20
				_wait = 0
				return false
			_next()
		3, 4:
			var body := _battle.get("body") as Node2D
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * [0.9, 0.4][_step - 3])
			var c: Vector2 = (_battle.get("arena") as Node2D).get("center")
			_player.global_position = c + Vector2.from_angle(float(_wait) * 0.006) * 330.0
			if _wait < 1500:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			for i in kit.size():
				if kit[i].phase <= _step - 2 and not (kit[i].rage and _step == 3):
					_check(fired[i] > 0, "fase %d: %s não saiu (%s)" % [_step - 2, kit[i].id, fired])
			_next()
		5:
			# Uma investida (ou só a mecânica, em quem não investe) contra a rocha.
			var mech: Node = (_battle.get("arena") as Node).get("mechanic")
			var rocks: PackedVector2Array = mech.get("rock_at")
			_check(rocks.size() == 8, "oito rochas")
			mech.call("_physics_process", 100.0)
			_check(float(mech.call("strike_pillar", rocks[0] + Vector2(50, 0), 30.0, true)) == 0.0, "o pouso não conta")
			_check(float(mech.call("strike_pillar", rocks[0] + Vector2(50, 0), 30.0, false)) > 2.0, "a investida na rocha derruba")
			_check(float(mech.call("strike_pillar", rocks[0] + Vector2(50, 0), 30.0, false)) == 0.0, "a mesma rocha descansa")
			_next()
		6:
			# O dano por golpe no chefe tem teto, e o corpo some no meio do Estouro: insiste até cair.
			var b: Variant = _battle.get("body")
			if not bool(_run.get("won")) and _wait < 900:
				for _k in 160:
					if b == null or not is_instance_valid(b) or float(b.get("hp")) <= 0.0:
						break
					b.call("hurt", 1.0e9, "check")
				return false
			_check(bool(_run.get("won")), "vencer o raro vence o local")
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			var paid: Dictionary = (_run.get("_payout") as Dictionary).get("site", {})
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE) and int(paid.get("coins", 0)) == 1200, "pagamento: %s" % [paid])
			return _finish()
		20:
			if str(_run.get("state")) != "over" and _wait < 900:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(str(_run.get("state")) == "over" and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota encerra sem vitória: %s" % _run.get("state"))
			return _finish()
	return false
