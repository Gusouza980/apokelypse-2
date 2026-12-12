extends SceneTree

## Caverna Cerúlea, K7 (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_cerulean_cave_run.gd
## Sete runs, cada uma num save em memória com as 8 insígnias (as duas últimas continuam o save da 5ª):
##  0. derrota na luta do Mewtwo e 1. abandono pela pausa: nada gravado (local, região concluída, MT, moedas e ticket do local,
##     captura do Mewtwo, captura de lendários continua trancada) e o resumo sem o selo;
##  2. Fácil: a fenda vencida com a captura trancada não abre a Pokébola; depois a vitória (2, 3 e 4 nas três dificuldades):
##     11:00 e o placar, chão estilo 13, o ar da caverna e a aura que cresce com o relógio, o Mewtwo no fim com a entrada no
##     santuário de cristal ("Fundo da Caverna Cerúlea", lab_arena `cave`), vida/toque/tiro × dificuldade × ameaça 1,35; vencer
##     grava o local e a região concluída (dificuldade da vitória), libera a captura, dá a MT Hiper-Raio, 2000 moedas e 1 ticket
##     ×10, captura o Mewtwo (garantido, origem "cave") e o fim de run mostra o selo "Campeão de Kanto", a captura liberada e
##     "Johto: em breve.";
##  5. com a captura liberada, a fenda vencida abre a Pokébola;
##  6. segunda vitória: sem o selo, sem a recompensa única de novo.

const SITE := "cerulean_cave"
const LEGEND := 145
## Cenário -> dificuldade.
const MODES: Array[String] = ["normal", "normal", "easy", "normal", "hard", "normal", "normal"]

var _scene: Node
var _run: Node
var _horde: Node2D
var _player: Node2D
var _rift: Node
var _step := 0
var _wait := 0
var _fail := ""
var _scenario := 0
var _before: Dictionary = {}
var _mew: Node2D


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _cfg() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", MODES[_scenario])
	cfg.set("threat", Regions.threat_of(SITE))
	cfg.set("dex", 4)


func _data() -> Dictionary:
	return root.get_node("SaveGame").call("data")


func _process(_delta: float) -> bool:
	_wait += 1
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) in ["levelup", "item"]:
		_calm()
	match _step:
		0:
			_cfg()
			if _scenario < 5:
				root.get_node("SaveGame").call("use_memory_defaults")
				var data := _data()
				Regions.record_win(data, "viridian_forest", "normal", 100)
				Regions.grant_badges_for_test(data, "kanto", 8)
				_check(Regions.is_open(data, SITE) and not Regions.legend_capture_open(data) and not bool(data.get("legend_legacy", true)),
					"save novo com 8 insígnias: Caverna aberta e a captura trancada")
			var d := _data()
			_before = {"coins": int(d.get("coins", 0)), "t10": int((d["tickets"] as Dictionary).get("t10", 0)),
				"tm": KecleonShop.tm_count(d, "hyper-beam"), "owned150": (d["owned"] as Dictionary).has("150")}
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			_setup()
			if _scenario == 0:
				_theme_checks()
			_run.set("state", "playing")
			if _scenario == 2 or _scenario == 5:
				_rift.call("debug_force", LEGEND)
				_step = 30
			else:
				_step = 2
				_run.set("time", 659.5)
				_run.set("_mark_cursor", 659.5)
			_wait = 0
		2:
			# O fim do tempo abre a entrada do Mewtwo (árvore parada, estado "mewtwo").
			if str(_run.get("state")) != "mewtwo":
				if _wait > 200:
					_check(false, "a entrada do Mewtwo não começou: %s" % _run.get("state"))
					return _finish()
				return false
			_intro_checks()
			_run.get("_mew").call("skip")
			_step = 3
			_wait = 0
		3:
			_mew = get_first_node_in_group("finale") as Node2D
			if _mew == null or str(_run.get("state")) != "playing":
				if _wait > 300:
					_check(false, "o Mewtwo não entrou")
					return _finish()
				return false
			_mewtwo_checks()
			_step = 4
			_wait = 0
		4:
			if _wait < 30:
				return false
			match _scenario:
				0:
					# Com 8 insígnias a run tem o Segundo Fôlego: gasto antes, para a queda acabar a run.
					Regions.second_wind_used = true
					_player.set("dev_god", false)
					_player.call("hurt", 1.0e9, "check")
					_step = 20
				1:
					_run.call("set_paused", true)
					_run.call("abandon")
					_step = 20
				_:
					_mew.call("hurt", 1.0e12, "check")
					_step = 10
			_wait = 0
		10:
			if _wait < 4:
				return false
			_check(bool(_run.get("won")) and str(_run.get("state")) == "over", "vencer o Mewtwo devia vencer o local")
			_run.call("_show_end")
			if _scenario == 6:
				_repeat_checks()
			else:
				_win_checks()
			_next()
		20:
			if _wait < 120:
				return false
			_check(str(_run.get("state")) == "over" and not bool(_run.get("won")), "%s devia acabar a run" % _lose_name())
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_lose_checks()
			_next()
		30:
			# Fenda: entra e derruba o lendário (o Zapdos tem cena de entrada: pula; plano 2026-12-11-correcoes-2).
			if str(_rift.call("phase")) != "fight":
				var intro: Node = _rift.call("intro")
				if intro != null and float(intro.call("clock")) > 0.2 and float(intro.call("clock")) < 14.0:
					intro.call("skip")
				if _wait > 600:
					_check(false, "a luta da fenda não começou")
					return _finish()
				return false
			for body in get_nodes_in_group("legend"):
				body.set("hp", 0.0)
			_step = 31
			_wait = 0
		31:
			if _wait < 40:
				return false
			var cap: Variant = _rift.call("capture")
			if _scenario == 2:
				_check(str(_rift.call("phase")) == "won" and cap == null,
					"captura trancada: a fenda vencida não devia abrir a Pokébola (%s %s)" % [_rift.call("phase"), cap])
				_step = 32
			else:
				_check(cap != null, "captura liberada: a fenda vencida devia abrir a Pokébola")
				_next()
			_wait = 0
		32:
			# A fenda fecha sozinha (sem captura) e a run segue para o final.
			if str(_rift.call("phase")) != "":
				if _wait > 900:
					_check(false, "a fenda não fechou: %s" % _rift.call("phase"))
					return _finish()
				return false
			_rift.process_mode = Node.PROCESS_MODE_DISABLED
			_run.set("time", 659.5)
			_run.set("_mark_cursor", 659.5)
			_step = 2
			_wait = 0
		40:
			if _wait < 4:
				return false
			if _scenario >= MODES.size() or _fail != "":
				return _finish()
			_step = 0
			_wait = 0
	return false


func _next() -> void:
	paused = false
	if _scene != null:
		_scene.queue_free()
	_scene = null
	_run = null
	_scenario += 1
	_step = 40
	_wait = 0


func _lose_name() -> String:
	return "derrota" if _scenario == 0 else "abandono"


func _setup() -> void:
	_run = _scene.get_node("RunDirector")
	_horde = _scene.get_node("Horda") as Node2D
	_player = _scene.get_node("Charmander") as Node2D
	_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, MODES[_scenario], Regions.threat_of(SITE), SiteTheme.current()))
	_run.set("state", "loading")
	var phase := _scene.get_node_or_null("FaseFacil")
	if phase != null:
		phase.queue_free()
	_rift = _run.get_node("Rift")
	var elite := _run.get_node_or_null("Elite")
	if elite != null:
		elite.process_mode = Node.PROCESS_MODE_DISABLED
	if _scenario != 2 and _scenario != 5:
		_rift.process_mode = Node.PROCESS_MODE_DISABLED
	_player.set("dev_god", true)
	_check(is_equal_approx(float(_run.get("run_s")), 660.0), "duração do local: %s" % _run.get("run_s"))


## Tema na run: placar, chão, ar e a aura que cresce com o relógio (só no primeiro cenário).
func _theme_checks() -> void:
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "/11:00", "placar: %s" % str(clock.get("_limit_text")))
	var map := _scene.get_node("ClearingMap")
	var mat := (map.get_node("TerrainLayer") as Polygon2D).material as ShaderMaterial
	_check(int(mat.get_shader_parameter("ground_style")) == 13, "chão da Caverna Cerúlea no shader")
	var deco_mat := (map.get_node("Deco") as CanvasItem).material as ShaderMaterial
	_check(int(deco_mat.get_shader_parameter("float_cell")) == preload("res://scripts/scenery_deco.gd").FLOATSTONE, "pedra que flutua ligada no shader do mato")
	var atmo := _scene.find_child("Atmosphere", true, false)
	_check(atmo.get_node_or_null("CeruleanAir") != null and atmo.get_node_or_null("PsyMotes") != null and atmo.get_node_or_null("CaveDark") == null
		and atmo.get_node_or_null("TowerMist") == null, "ar da Caverna Cerúlea (e só ele)")
	_run.set("time", 0.0)
	atmo.call("_update_aura")
	var k0 := float(atmo.get("aura_k"))
	_run.set("time", 330.0)
	atmo.call("_update_aura")
	var k1 := float(atmo.get("aura_k"))
	_run.set("time", 660.0)
	atmo.call("_update_aura")
	var k2 := float(atmo.get("aura_k"))
	var motes := atmo.get_node("PsyMotes") as GPUParticles2D
	_check(k0 < 0.01 and absf(k1 - 0.5) < 0.01 and k2 > 0.99 and motes.amount_ratio > 0.99, "aura: %f %f %f (partículas %f)" % [k0, k1, k2, motes.amount_ratio])
	_run.set("time", 0.0)
	_run.set("_mark_cursor", 0.0)


func _intro_checks() -> void:
	var intro: Node = _run.get("_mew")
	_check(bool(intro.get("_cave")) and str(intro.get("_where")) == "Fundo da Caverna Cerúlea", "entrada sem o santuário de cristal")


func _mewtwo_checks() -> void:
	var cfg: Node = root.get_node("RunConfig")
	var threat := Regions.threat_of(SITE)
	var hp := int(35.0 * 900.0 * float(cfg.call("boss_hp_mul")) * threat)
	_check(is_equal_approx(threat, 1.35), "ameaça da Caverna: %f" % threat)
	_check(int(_mew.get("max_hp")) == hp and str(_mew.get("mon_name")) == "Mewtwo" and int(_mew.get("dex")) == 150,
		"vida do Mewtwo × dificuldade × ameaça: %s (esperado %d)" % [_mew.get("max_hp"), hp])
	_check(is_equal_approx(float(_mew.get("touch")), 18.0 * float(cfg.call("boss_dmg_mul")) * threat), "toque do Mewtwo: %s" % _mew.get("touch"))
	var brain: Node = null
	for c in _mew.get_children():
		if c.get_script() == load("res://scripts/legend_brain.gd"):
			brain = c
	_check(_mew.is_physics_processing() and not _mew.is_processing() and float(_mew.get("orbit_radius")) > 0.0, "órbita do Mewtwo em passo fixo")
	_check(brain != null and is_equal_approx(float(brain.get("power")), 14.0 * float(cfg.call("boss_dmg_mul")) * threat), "tiro do Mewtwo: %s" % [brain.get("power") if brain else null])
	var map := _scene.get_node("ClearingMap")
	var pillars := Obstacles.relief
	_check(pillars != null and pillars.sanctuary and pillars.count == 16, "bases da arena de Mewtwo")
	for i in pillars.count:
		var p := pillars.centers[i]
		var out: Vector2 = map.call("push_out", p + p.normalized() * 2.0, 12.0)
		_check(out.length() <= 728.01 and out.distance_to(p) >= 35.99, "contato entre a parede e o pilar %d" % i)
	var lab := _scene.find_child("LabArena", true, false)
	_check(lab != null and bool(lab.get("cave")) and float(((lab.get_node("Floor") as CanvasItem).material as ShaderMaterial).get_shader_parameter("cave")) > 0.5,
		"arena do Mewtwo devia ser o santuário de cristal")


func _win_checks() -> void:
	var data := _data()
	var idx := Regions.mode_index(MODES[_scenario])
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(Regions.site_won(data, SITE) and Regions.region_done(data, "kanto") and int(data["regions"]["kanto"]["done"]["mode"]) == idx,
		"%s: região concluída no save" % MODES[_scenario])
	_check(Regions.legend_capture_open(data) and Regions.champion_titles(data) == ["Campeão de Kanto"], "%s: captura liberada e selo" % MODES[_scenario])
	var owned: Dictionary = data["owned"]
	_check(owned.has("150") and str((owned["150"] as Dictionary).get("from", "")) == "cave", "%s: Mewtwo capturado ao vencer a Caverna: %s" % [MODES[_scenario], owned.get("150")])
	var text := str(_scene.get_node("RunEnd").call("reward_text"))
	# O Fácil conclui a região mas guarda o prêmio do local (plano dificuldades).
	if MODES[_scenario] == "easy":
		_check(str(site.get("champion", "")) == "Campeão de Kanto" and bool(site.get("gift_held", false)) and str(site.get("tm", "")) == ""
			and int(site.get("coins", 0)) == 0 and int(site.get("ticket10", 0)) == 0, "%s: prêmio do local guardado %s" % [MODES[_scenario], site])
		_check(KecleonShop.tm_count(data, "hyper-beam") == int(_before["tm"]) and int((data["tickets"] as Dictionary)["t10"]) == int(_before["t10"]),
			"%s: o Fácil não devia dar MT/ticket do local" % MODES[_scenario])
		_check(text.contains("Local vencido: Caverna Cerúlea") and text.contains("Campeão de Kanto") and not text.contains("MT %s na Mochila" % Regions.tm_name("hyper-beam")),
			"%s: resumo %s" % [MODES[_scenario], text])
		return
	_check(str(site.get("champion", "")) == "Campeão de Kanto" and str(site.get("next_text", "")) == "Johto: em breve." and str(site.get("tm", "")) == "hyper-beam"
		and int(site.get("coins", 0)) == 2000 and int(site.get("ticket10", 0)) == 1, "%s: pagamento do local %s" % [MODES[_scenario], site])
	# O Difícil soma o ticket ×10 da vitória (data/difficulty.json reward.win_ticket10) ao do local.
	var mode_t10 := Difficulty.of(MODES[_scenario]).win_ticket10
	_check(KecleonShop.tm_count(data, "hyper-beam") == int(_before["tm"]) + 1 and int((data["tickets"] as Dictionary)["t10"]) == int(_before["t10"]) + 1 + mode_t10,
		"%s: MT/ticket no save" % MODES[_scenario])
	_check(int(data["coins"]) >= int(_before["coins"]) + 2000, "%s: moedas %d -> %d" % [MODES[_scenario], int(_before["coins"]), int(data["coins"])])
	_check(text.contains("Local vencido: Caverna Cerúlea") and text.contains("Campeão de Kanto") and text.contains("Captura de lendários liberada.")
		and text.contains("Johto: em breve.") and text.contains("MT %s na Mochila" % Regions.tm_name("hyper-beam")) and text.contains("+2000 moedas do local"),
		"%s: resumo %s" % [MODES[_scenario], text])


func _repeat_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(not bool(site.get("first", true)) and str(site.get("champion", "x")) == "" and int(site.get("coins", 1)) == 0 and str(site.get("tm", "x")) == "",
		"segunda vitória repetiu o selo/recompensa: %s" % [site])
	var text := str(_scene.get_node("RunEnd").call("reward_text"))
	_check(not text.contains("Campeão de Kanto") and not text.contains("Johto"), "segunda vitória com o selo no resumo: %s" % text)
	var data := _data()
	_check(KecleonShop.tm_count(data, "hyper-beam") == int(_before["tm"]), "segunda vitória deu outra MT")


func _lose_checks() -> void:
	var data := _data()
	var payout: Dictionary = _run.get("_payout")
	_check(not payout.has("site") and not Regions.site_won(data, SITE) and not Regions.region_done(data, "kanto") and not Regions.legend_capture_open(data)
		and KecleonShop.tm_count(data, "hyper-beam") == 0 and int((data["tickets"] as Dictionary)["t10"]) == int(_before["t10"])
		and not (data["owned"] as Dictionary).has("150"), "%s gravou algo: %s" % [_lose_name(), payout.get("site", {})])
	var text := str(_scene.get_node("RunEnd").call("reward_text"))
	_check(not text.contains("Campeão") and not text.contains("Johto"), "%s com o selo no resumo: %s" % [_lose_name(), text])


func _calm() -> void:
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	_run.set("pending_levels", 0)
	var ui := _scene.get_node_or_null("LevelUI")
	if ui != null and ui.has_method("close_cards"):
		ui.call("close_cards")
	if str(_run.get("state")) == "levelup":
		_run.call("finish_card")
	for n in _scene.get_children():
		if n.has_method("is_open") and n.has_method("cancel") and bool(n.call("is_open")):
			n.set("_opened_ms", 0)
			n.call("cancel")
	paused = false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[cenário %d] %s" % [_scenario, msg]


func _finish() -> bool:
	paused = false
	if _fail == "":
		print("check_cerulean_cave_run: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
