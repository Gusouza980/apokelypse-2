extends SceneTree

## Ginásio de Viridian, K5g (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_k5g_run.gd
## Três runs seguidas no mesmo processo:
## 1. Derrota (com a ameaça trocada para 1,2, para a conta da ameaça nos chefes não ser ×1): 8:00 de horda (placar "/8:00",
##    chão estilo 9 no shader), a luta começa (salão com escavadeiras, cofres, caixotes e andaimes, o quad do ar e a poeira em
##    GPU, o cartão de líder final parado e mais longo, horda limpa), vida/toque/tiro do Rhyhorn e o dano da queda e da saída
##    do Dugtrio × dificuldade × ameaça, o jogador cai e nada é gravado.
## 2. Abandono pelo menu de pausa no meio da luta: nada gravado.
## 3. Vitória com 7 insígnias no save: as 5 ondas na ordem (um por vez, pausa sem horda), selos do quadro; com o Rhyhorn: o
##    jogador na terra solta cai quando ela desaba (dano, tontura, cuspido para fora; o Rhyhorn não fica preso no fosso);
##    com o Dugtrio: ele cava (some, sem alvo e sem atirar), o buraco avisa e ele sai lá com o anel de tiros; com a
##    Nidoqueen: a horda comum na zona que desaba cai (leva o dano); com o Nidoking: o quadro; com o Rhydon: fúria na metade
##    da vida (corpo, duas zonas por tremor, chão em fúria, o anel que só sai na fúria), 15 s sozinho; vencer o ás vence o
##    local, grava a insígnia da Terra (a 8ª), a MT Tremor e 1500 moedas, o fim de run mostra a insígnia com o bônus e
##    "Campeão desbloqueado", e a run seguinte tem a vaga do Campeão.

const SITE := "viridian_gym"
const DEFEAT_THREAT := 1.2

var _scene: Node
var _run: Node
var _horde: Node2D
var _player: Node2D
var _step := 0
var _wait := 0
var _fail := ""
var _scenario := 0
var _battle: Node
var _down_seen: Array[int] = []
var _threat := 1.0
var _hp0 := 0.0
var _foes: Array[int] = []
var _zone := 0
var _max_open := 0
var _shots0 := 0
var _q0 := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _cfg() -> void:
	var cfg: Node = root.get_node("RunConfig")
	_threat = DEFEAT_THREAT if _scenario == 0 else Regions.threat_of(SITE)
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", _threat)
	cfg.set("dex", 4)


func _process(_delta: float) -> bool:
	_wait += 1
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) in ["levelup", "item"]:
		_calm()
	match _step:
		0:
			_cfg()
			if _scenario == 0:
				root.get_node("SaveGame").call("use_memory_defaults")
			if _scenario == 2:
				# A 8ª insígnia: o save chega com as outras 7.
				var data: Dictionary = root.get_node("SaveGame").call("data")
				Regions.record_win(data, "viridian_forest", "normal", 100)
				Regions.grant_badges_for_test(data, "kanto", 7)
				_check(Regions.is_open(data, SITE) and Regions.badge_count(data, "kanto") == 7, "save com 7 insígnias")
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			if _wait < 4:
				return false
			_setup()
			_run.set("time", 479.5)
			_run.set("_mark_cursor", 479.5)
			_run.set("state", "playing")
			_step = 2
			_wait = 0
		2:
			if _wait == 10:
				_check(_run.get_node_or_null("Gym") == null, "a luta começou antes das 8:00")
			if _wait < 50:
				return false
			_fight_start_checks()
			if _battle == null:
				return _finish()
			_step = 3
			_wait = 0
		3:
			if _wait < 5:
				return false
			_battle.call("intro").call("skip")
			_step = 4
			_wait = 0
		4:
			if _battle.get("phase") != "fight":
				if _wait > 200:
					_check(false, "o primeiro Pokémon não entrou: fase %s" % _battle.get("phase"))
					return _finish()
				return false
			match _scenario:
				0:
					_member_checks(0)
					_player.set("dev_god", false)
					_player.call("hurt", 1.0e9, "check")
					_step = 20
				1:
					_run.call("set_paused", true)
					_run.call("abandon")
					_step = 20
				_:
					_member_checks(0)
					_hud_checks("RHYHORN", "GIOVANNI 1/5")
					_arm_fall()
					_step = 5
			_wait = 0
		5:
			# O jogador na terra solta quando ela desaba: cai (dano, tontura) e é cuspido para fora.
			var mech := _mech()
			_park_boss(Vector2(0, -330))
			if int(mech.get("falls")) == 0:
				_player.global_position = mech.call("zone_center", _zone)
				if _wait > 200:
					_check(false, "o chão não desabou")
					return _finish()
				return false
			_check(float(_player.get("hp")) < _hp0 and float(_player.get("daze_t")) > 0.0, "a queda devia ferir e deixar tonto: %.0f, %.2f" % [_hp0 - float(_player.get("hp")), float(_player.get("daze_t"))])
			_check(int(mech.call("zone_at", _player.global_position)) != _zone and not ArenaGrid.blocks(_player.global_position, 10.0), "o jogador devia sair do fosso")
			_check(bool(mech.call("zone_open", _zone)) and ArenaGrid.solid_at(mech.call("zone_center", _zone)), "o fosso aberto devia bloquear")
			_player.set("dev_god", true)
			_step = 6
			_wait = 0
		6:
			_park_boss(Vector2(0, -200))
			_player.global_position = _center() + Vector2(0, 150)
			if _wait < 480:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(fired.size() == 3 and fired[0] > 0 and fired[1] > 0 and fired[2] > 0, "Rhyhorn: investida, anel e leque %s" % [fired])
			_mech().call("quiet", 60.0)
			_kill_gym(_battle.get("body"))
			_step = 7
			_wait = 0
		7:
			if _wait == 60:
				_check(_battle.get("phase") == "gap" and int(_horde.get("count")) == 0 and not bool(_run.get("won")), "pausa entre os Pokémon: %s %d" % [_battle.get("phase"), int(_horde.get("count"))])
			if _battle.get("phase") != "fight" or _battle.get("index") != 1:
				if _wait > 400:
					_check(false, "Dugtrio não entrou")
					return _finish()
				return false
			_member_checks(1)
			_hud_checks("DUGTRIO", "GIOVANNI 2/5")
			_mech().call("quiet", 60.0)
			_player.global_position = _center() + Vector2(0, 260)
			_park_boss(Vector2(0, -300))
			_mech().call("force_burrow")
			_step = 8
			_wait = 0
		8:
			# O Dugtrio cava: some (sem alvo e sem atirar), o buraco avisa e ele sai lá com o anel de tiros.
			var mech := _mech()
			var body := _battle.get("body") as Node2D
			_player.global_position = _center() + Vector2(0, 260)
			if _wait == 40:
				_check(int(mech.get("dives")) == 1 and not body.visible and int(mech.call("burrow_target")) >= 0, "o Dugtrio devia sumir no chão")
				_check(not _battle.get("brain").is_physics_processing(), "o Dugtrio atirou debaixo da terra")
				var combat: Node = root.get_node("Combat")
				var near := int(combat.call("nearest_ref", _player.global_position, INF))
				_check(near == int(combat.get("NONE")) or (combat.call("pos", near) as Vector2).distance_to(body.global_position) > 1.0, "o Dugtrio debaixo da terra ainda é alvo")
				_shots0 = int(_battle.get("brain").get("shots"))
			if int(mech.get("emerges")) == 0:
				if _wait > 200:
					_check(false, "o Dugtrio não saiu")
					return _finish()
				return false
			_check(body.visible and _battle.get("brain").is_physics_processing() and int(_battle.get("brain").get("shots")) >= _shots0 + 12,
				"o Dugtrio devia sair com o anel: %s %s %d→%d" % [body.visible, _battle.get("brain").is_physics_processing(), _shots0, int(_battle.get("brain").get("shots"))])
			mech.call("quiet", 60.0)
			_kill_gym(body)
			_step = 9
			_wait = 0
		9:
			if _battle.get("phase") != "fight" or _battle.get("index") != 2:
				if _wait > 400:
					_check(false, "Nidoqueen não entrou")
					return _finish()
				return false
			_member_checks(2)
			_arm_foes()
			_step = 10
			_wait = 0
		10:
			_park_boss(Vector2(0, -330))
			_player.global_position = _center() + Vector2(0, 300)
			var mech := _mech()
			if int(mech.get("quakes")) <= _q0:
				if _wait > 200:
					_check(false, "o tremor da horda não saiu")
					return _finish()
				return false
			_check(int(mech.get("foe_falls")) >= 1, "a horda na zona devia cair: %d" % int(mech.get("foe_falls")))
			for ref in _foes:
				var fi := int(_horde.call("index_of", ref))
				if fi >= 0:
					_horde.call("hurt", fi, 1.0e12, "check")
			mech.call("quiet", 60.0)
			_kill_gym(_battle.get("body"))
			_step = 11
			_wait = 0
		11:
			if _battle.get("phase") != "fight" or _battle.get("index") != 3:
				if _wait > 400:
					_check(false, "Nidoking não entrou")
					return _finish()
				return false
			_member_checks(3)
			_hud_checks("NIDOKING", "GIOVANNI 4/5")
			_kill_gym(_battle.get("body"))
			_step = 12
			_wait = 0
		12:
			if _battle.get("phase") != "fight" or _battle.get("index") != 4:
				if _wait > 400:
					_check(false, "Rhydon não entrou")
					return _finish()
				return false
			_member_checks(4)
			_hud_checks("RHYDON", "ÁS DE GIOVANNI")
			var rage: PackedInt32Array = _battle.get("brain").get("fired")
			_check(rage[3] == 0, "o anel da fúria saiu antes: %s" % [rage])
			var b: Variant = _battle.get("body")
			_hurt_gym_to_rage(b)
			_step = 13
			_wait = 0
		13:
			if _wait < 10:
				return false
			_rage_checks()
			_mech().call("quiet", 0.1)
			_max_open = 0
			_step = 14
			_wait = 0
		14:
			# Deixa a luta correr sozinha: salão em fúria. O jogador fica no lado dele (com a proteção de dev).
			var mech := _mech()
			var n := 0
			for z in int(mech.call("zone_count")):
				if bool(mech.call("zone_open", z)):
					n += 1
			_max_open = maxi(_max_open, n)
			if _wait < 900:
				return false
			_check(int(mech.get("quakes")) >= 1 and _max_open == 2, "salão em fúria: tremores %d, zonas abertas juntas %d" % [int(mech.get("quakes")), _max_open])
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(fired.size() == 4 and fired[3] > 0, "o anel da fúria não saiu: %s" % [fired])
			_kill_gym(_battle.get("body"))
			_step = 15
			_wait = 0
		15:
			if _wait < 4:
				return false
			_check(bool(_run.get("won")) and str(_run.get("state")) == "over", "vencer o ás devia vencer o local")
			_check(_down_seen == [0, 1, 2, 3, 4], "ordem das ondas: %s" % [_down_seen])
			_run.call("_show_end")
			_win_checks()
			return _finish()
		20:
			if _wait < 120:
				return false
			_check(str(_run.get("state")) == "over" and not bool(_run.get("won")), "%s devia acabar a run: %s" % ["derrota" if _scenario == 0 else "abandono", _run.get("state")])
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			var data: Dictionary = root.get_node("SaveGame").call("data")
			var payout: Dictionary = _run.get("_payout")
			_check(not payout.has("site") and not Regions.site_won(data, SITE) and not Regions.has_badge(data, "kanto", "ground")
				and KecleonShop.tm_count(data, "bulldoze") == 0, "%s gravou algo: %s" % ["derrota" if _scenario == 0 else "abandono", payout.get("site", {})])
			paused = false
			_scene.queue_free()
			_scenario += 1
			_step = 21
			_wait = 0
		21:
			if _wait < 4:
				return false
			_check(not ArenaGrid.active, "a arena ficou ativa depois da run")
			_step = 0
			_wait = 0
	return false


func _setup() -> void:
	_run = _scene.get_node("RunDirector")
	_horde = _scene.get_node("Horda") as Node2D
	_player = _scene.get_node("Charmander") as Node2D
	_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", _threat, SiteTheme.current()))
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_player.set("dev_god", true)
	for at in [240, 360]:
		(_run.get("_mark_done") as Dictionary)[at] = true
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "duração da horda: %s" % _run.get("run_s"))
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "/8:00", "placar: %s" % str(clock.get("_limit_text")))
	var mat := (_scene.get_node("ClearingMap").get_node("TerrainLayer") as Polygon2D).material as ShaderMaterial
	_check(int(mat.get_shader_parameter("ground_style")) == 9, "chão de Viridian no shader")
	_check(is_equal_approx(Regions.badge_mul("ground"), 1.0), "a run sem insígnia já tinha o bônus de Terra")
	var cast: RunCast = _horde.get("run_cast")
	var p := _player.global_position
	for k in 12:
		_horde.call("spawn", cast.pick(470.0, root.get_node("Rng").get("spawn")), p + Vector2.from_angle(float(k)) * 300.0, 1.0, 1.0, 1.0)


func _fight_start_checks() -> void:
	_battle = _run.get_node_or_null("Gym")
	_check(_battle != null, "a luta do líder não começou às 8:00")
	if _battle == null:
		return
	_down_seen.clear()
	_battle.connect("member_down", _on_down)
	_check(_battle.get("phase") == "intro" and str(_run.get("state")) == "gym" and paused, "cartão com o jogo parado")
	var intro: Variant = _battle.call("intro")
	_check(intro != null and intro.get("gym") == _battle.get("gym"), "cartão de apresentação")
	_check(bool(intro.get("_boss")) and is_equal_approx(float(intro.get("_len")), 5.6), "cartão de líder final: %s %s" % [intro.get("_boss"), intro.get("_len")])
	_check(int(_horde.get("count")) == 0, "a horda devia sumir na arena: %d" % int(_horde.get("count")))
	var arena := _battle.get("arena") as Node
	_check(ArenaGrid.active and arena.get("mechanic") != null and arena.get("mechanic").has_method("force_quake"), "arena de Terra montada")
	var floor_mat := (arena.get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(floor_mat.shader.resource_path.ends_with("gym_floor_ground.gdshader"), "chão da arena de Terra")
	_check((arena.get("blocks") as Array).size() == 10 and arena.get_node_or_null("GroundAir") != null and arena.get_node_or_null("GroundMotes") is GPUParticles2D,
		"escavadeiras, cofres, caixotes, andaimes e o ar: %d" % (arena.get("blocks") as Array).size())
	_check(intro.get("_portrait") is Texture2D and (intro.get("_counters") as Array).size() == 3, "retrato e dica (3 tipos) no cartão")
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	_scene.get_node("HUD").set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "GIOVANNI", "placar na luta: %s" % str(clock.get("_limit_text")))


## O jogador parado na zona da vez, fora da proteção de dev; o tremor começa já nela.
func _arm_fall() -> void:
	var mech := _mech()
	mech.call("quiet", 60.0)
	_zone = 0
	_player.global_position = mech.call("zone_center", _zone)
	_player.set("dev_god", false)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	_player.set("_hurt_cd", 0.0)
	_hp0 = 1.0e6
	mech.call("force_quake", PackedInt32Array([_zone]))


## Horda na zona: três comuns parados nela (os que não voam caem quando ela desaba).
func _arm_foes() -> void:
	var mech := _mech()
	mech.call("quiet", 60.0)
	var cast: RunCast = _horde.get("run_cast")
	var rng: RandomNumberGenerator = root.get_node("Rng").get("spawn")
	_foes.clear()
	var zc: Vector2 = mech.call("zone_center", 2)
	for k in 3:
		_foes.append(int(_horde.call("spawn", int(cast.pick(470.0, rng)), zc + Vector2(float(k) * 16.0 - 16.0, 0.0), 50.0, 1.0, 0.0)))
	_q0 = int(mech.get("quakes"))
	mech.call("force_quake", PackedInt32Array([2]))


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


func _on_down(i: int) -> void:
	_down_seen.append(i)


func _mech() -> Node:
	return (_battle.get("arena") as Node).get("mechanic")


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


func _park_boss(off: Vector2) -> void:
	var b := _battle.get("body") as Node2D
	if b != null and is_instance_valid(b):
		b.global_position = _center() + off
		b.set("hold_t", 0.3)


func _member_checks(i: int) -> void:
	var m: Variant = _battle.get("gym").get("team")[i]
	var b: Variant = _battle.get("body")
	_check(b != null and int(b.get("dex")) == m.dex and _battle.get("index") == i, "Pokémon %d em campo" % i)
	if b == null:
		return
	var cfg := root.get_node("RunConfig")
	var hp: float = m.hp * float(cfg.call("boss_hp_mul")) * _threat
	_check(is_equal_approx(float(b.get("max_hp")), hp), "vida de %s × dificuldade × ameaça: %s (esperado %s)" % [m.name, b.get("max_hp"), hp])
	_check(is_equal_approx(float(b.get("touch")), m.touch * float(cfg.call("boss_dmg_mul")) * _threat), "toque de %s × ameaça: %s" % [m.name, b.get("touch")])
	_check(b.is_in_group("boss") and b.is_in_group("gym_member") and b.is_in_group("finale") == m.ace, "grupos de %s" % m.name)
	_check(get_nodes_in_group("gym_member").size() == 1, "um Pokémon do líder por vez")
	_check(int(_horde.get("count")) == 0, "horda nasceu durante a luta: %d" % int(_horde.get("count")))
	var brain: Node = b.get_node("Gym")
	var k := float(cfg.call("boss_dmg_mul")) * _threat
	_check(brain != null and is_equal_approx(float(brain.get("_dmg_k")), k), "dano dos tiros × ameaça")
	var mech := _mech()
	var acfg: Dictionary = Gyms.of(SITE).arena_cfg
	_check(is_equal_approx(float(mech.get("_fall_dmg")), float(acfg["fall"]["dmg"]) * k) and is_equal_approx(float(mech.get("_b_dmg")), float(acfg["burrow"]["dmg"]) * k),
		"queda e saída do Dugtrio × dificuldade × ameaça: %s %s" % [mech.get("_fall_dmg"), mech.get("_b_dmg")])


func _hud_checks(name: String, tag: String) -> void:
	var bosses: Control = _scene.get_node("HUD").call("piece", "Bosses")
	if bosses == null:
		return
	bosses.set("_poll", 0.0)
	bosses.call("tick", 0.3)
	_check((bosses.call("shown") as PackedStringArray).has(name), "quadro de chefe: %s" % [bosses.call("shown")])
	var views: Array = bosses.get("_views")
	_check(not views.is_empty() and str(views[0].tag) == tag, "selo do quadro: %s" % (views[0].tag if not views.is_empty() else ""))


func _rage_checks() -> void:
	var brain: Variant = _battle.get("brain")
	_check(brain != null and bool(brain.get("angry")) and bool(_battle.get("raged")), "fúria do ás na metade da vida")
	var mech := _mech()
	var cfg: Dictionary = Gyms.of(SITE).arena_cfg
	_check(bool(mech.get("raging")) and (mech.call("waves_now") as Array).size() == (cfg["quake"]["rage_waves"] as Array).size()
		and is_equal_approx(float(mech.call("calm_s")), float(cfg["quake"]["rage_calm"])), "salão mais rápido e com duas zonas na fúria")
	var b: Variant = _battle.get("body")
	_check(is_equal_approx(float(b.get("speed")), float(brain.get("_base_speed")) * Gyms.rage_spd_k), "velocidade da fúria")
	var floor_mat := ((_battle.get("arena") as Node).get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("rage")) > 0.0, "salão em fúria no shader")


func _win_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(str(site.get("badge", "")) == "Insígnia da Terra" and str(site.get("badge_type", "")) == "ground" and str(site.get("tm", "")) == "bulldoze"
		and int(site.get("coins", 0)) == 1500 and site.get("sets_new", []) == ["Campeão"], "pagamento do ginásio: %s" % [site])
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(Regions.has_badge(data, "kanto", "ground") and Regions.site_won(data, SITE) and KecleonShop.tm_count(data, "bulldoze") == 1
		and Regions.badge_count(data, "kanto") == 8, "save sem a insígnia/MT/8 insígnias")
	var end_ui: Node = _scene.get_node("RunEnd")
	var text := str(end_ui.call("reward_text"))
	_check(text.contains("Insígnia da Terra · +8% no dano de golpes de Terra") and text.contains("Campeão desbloqueado")
		and text.contains("Local vencido: Ginásio de Viridian") and text.contains("1500"), "resumo: %s" % text)
	Regions.begin_run(data)
	_check(Regions.slot_dmg == 1 and Regions.is_open(data, "cerulean_cave"), "a run seguinte devia ter a vaga do Campeão e a Caverna aberta")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[run %d] %s" % [_scenario, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5g_run: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true

func _kill_gym(b: Variant) -> void:
	var n := b as Node
	for _k in 140:
		if n == null or not is_instance_valid(n) or float(n.get("hp")) <= 0.0:
			break
		n.call("hurt", 1.0e9, "check")


func _hurt_gym_to_rage(b: Variant) -> void:
	var n := b as Node
	var cap := float(n.get("max_hp")) * 0.48
	for _k in 80:
		if n == null or not is_instance_valid(n) or float(n.get("hp")) <= cap:
			break
		n.call("hurt", 1.0e9, "check")
