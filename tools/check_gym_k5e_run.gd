extends SceneTree

## Ginásio de Saffron, K5e (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_k5e_run.gd
## Três runs seguidas no mesmo processo:
## 1. Derrota (com a ameaça trocada para 1,2, para a conta da ameaça nos chefes não ser ×1): 8:00 de horda (placar "/8:00",
##    chão estilo 7 no shader), a luta começa (arena Psíquica com estantes, cristais e estátuas, o quad do ar, cartão parado,
##    horda limpa), vida/toque/tiro do Kadabra e o dano dos objetos × dificuldade × ameaça, o jogador cai e nada é gravado.
## 2. Abandono pelo menu de pausa no meio da luta: nada gravado.
## 3. Vitória: as ondas na ordem (Kadabra atira os dois; um por vez, pausa sem horda), selos do quadro; com o Kadabra: o
##    jogador anda para dentro de um portal e sai pelo par, e um tiro do lote passa por outro; com o Mr. Mime: o salto (o
##    Pokémon para, o portal acende e ele aparece nele); com o Venomoth: um objeto levanta, voa pela linha e fere o jogador
##    (vida cai, tranco), passando pelo Venomoth parado no meio da linha; com o Alakazam: fúria na metade da vida (corpo, salão mais rápido,
##    cortinas em fúria, o anel que só sai na fúria), 15 s sozinho (trocas, saltos, objetos); vencer o ás vence o local,
##    grava a insígnia do Pântano, a MT Psíquico e 1300 moedas, e o fim de run mostra a insígnia com o bônus.

const SITE := "saffron_gym"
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
var _warps0 := 0
var _blink_to := -1
var _obj := -1
var _boss_hp := 0.0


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
					_mech().call("quiet", 60.0)
					_warps0 = int(_mech().get("warps"))
					_step = 5
			_wait = 0
		5:
			# O jogador anda para dentro do portal NO (para a direita) e sai pelo SE.
			var mech := _mech()
			var p0: Vector2 = mech.call("portal_at", 0)
			var p3: Vector2 = mech.call("portal_at", 3)
			if int(mech.get("warps")) == _warps0:
				_player.global_position = p0 + Vector2(-50.0 + float(mini(_wait, 30)) * 2.0, 0.0)
				_player.set("velocity", Vector2(120, 0))
				if _wait > 60:
					_check(false, "o jogador não passou pelo portal")
					return _finish()
				return false
			_check(_player.global_position.distance_to(p3) < 60.0, "o jogador devia sair pelo par: %.0f px" % _player.global_position.distance_to(p3))
			# Um tiro do lote que entra no portal NE sai pelo SO.
			var shots: Node = _horde.get("shots")
			shots.call("add", (mech.call("portal_at", 1) as Vector2) + Vector2(0, -40), Vector2.DOWN, 1.0, Color.WHITE, 0)
			_player.global_position = _center() + Vector2(0, 300)
			_step = 6
			_wait = 0
		6:
			_player.global_position = _center() + Vector2(0, 300)
			if int(_mech().get("shots_warped")) == 0:
				if _wait > 60:
					_check(false, "o tiro não passou pelo portal")
					return _finish()
				return false
			if _wait < 420:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(fired.size() == 4, "Kadabra: golpes %s" % [fired])
			_hud_checks("KADABRA", "SABRINA 1/4")
			_kill_gym(_battle.get("body"))
			_step = 7
			_wait = 0
		7:
			# Teletransporte: o corpo some por um instante e não leva dano; bate de novo até cair.
			if _wait < 60 and _wait % 10 == 0 and _battle.get("phase") == "fight" and _battle.get("index") == 0:
				_kill_gym(_battle.get("body"))
			if _wait == 90:
				_check(_battle.get("phase") == "gap" and int(_horde.get("count")) == 0 and not bool(_run.get("won")), "pausa entre os Pokémon: %s %d" % [_battle.get("phase"), int(_horde.get("count"))])
			if _battle.get("phase") != "fight" or _battle.get("index") != 1:
				if _wait > 400:
					_check(false, "Mr. Mime não entrou")
					return _finish()
				return false
			_member_checks(1)
			_hud_checks("MR. MIME", "SABRINA 2/4")
			_mech().call("quiet", 60.0)
			_player.global_position = (_mech().call("portal_at", 1) as Vector2) + Vector2(-40, 180)
			_mech().call("force_blink")
			_step = 8
			_wait = 0
		8:
			# Salto: o Mr. Mime para, um portal acende e ele aparece nele.
			_player.global_position = (_mech().call("portal_at", 1) as Vector2) + Vector2(-40, 180)
			if _wait == 4:
				_blink_to = int(_mech().call("blink_target"))
				_check(_blink_to >= 0 and float((_battle.get("body") as Node).get("hold_t")) > 0.0, "aviso do salto com o Mr. Mime parado")
			if int(_mech().get("blinks")) == 0:
				if _wait > 120:
					_check(false, "o salto não saiu")
					return _finish()
				return false
			var b := _battle.get("body") as Node2D
			_check(_blink_to >= 0 and b.global_position.distance_to(_mech().call("portal_at", _blink_to)) < 40.0, "o Mr. Mime devia aparecer no portal")
			_kill_gym(b)
			_step = 9
			_wait = 0
		9:
			if _battle.get("phase") != "fight" or _battle.get("index") != 2:
				if _wait > 400:
					_check(false, "Venomoth não entrou")
					return _finish()
				return false
			_member_checks(2)
			_check(not bool(_mech().get("raging")), "salão em fúria antes da hora")
			_arm_object()
			_step = 10
			_wait = 0
		10:
			# Objeto: o jogador fica no meio, sem a proteção de dev; o Venomoth na linha, parado.
			_player.global_position = _center() + Vector2(-90, -20)
			var b := _battle.get("body") as Node2D
			b.global_position = _center() + Vector2(-210, -100)
			b.set("hold_t", 0.5)
			if int(_mech().get("object_hits")) == 0:
				if _wait > 180:
					_check(false, "o objeto não acertou o jogador (estado %d)" % int(_mech().call("object_state", _obj)))
					return _finish()
				return false
			_check(_wait >= int(float(Gyms.of(SITE).arena_cfg["telekinesis"]["lift"]) * 60.0) - 2, "o objeto voou antes do aviso: %d quadros" % _wait)
			_check(float(_player.get("hp")) < _hp0, "o objeto devia ferir o jogador")
			# O Venomoth estava parado no meio da linha: o objeto passou por ele (imune) e só parou no jogador.
			_check(int(_mech().get("crashes")) == 1, "o objeto parou antes do jogador: quebras %d" % int(_mech().get("crashes")))
			_player.set("dev_god", true)
			_mech().call("quiet", 60.0)
			_kill_gym(b)
			_step = 11
			_wait = 0
		11:
			if _battle.get("phase") != "fight" or _battle.get("index") != 3:
				if _wait > 400:
					_check(false, "Alakazam não entrou")
					return _finish()
				return false
			_member_checks(3)
			_hud_checks("ALAKAZAM", "ÁS DE SABRINA")
			var rage: PackedInt32Array = _battle.get("brain").get("fired")
			_check(rage[4] == 0, "a Profecia saiu antes: %s" % [rage])
			var b: Variant = _battle.get("body")
			_hurt_gym_to_rage(b)
			_step = 12
			_wait = 0
		12:
			if _wait < 10:
				return false
			_rage_checks()
			_step = 13
			_wait = 0
		13:
			# Deixa a luta correr sozinha: salão em fúria. O jogador fica no lado dele.
			if _wait < 900:
				return false
			var mech := _mech()
			_check(int(mech.get("shifts")) >= 1 and int(mech.get("blinks")) >= 2 and int(mech.get("lifts")) >= 8, "salão em fúria: trocas %d, saltos %d, objetos %d"
				% [int(mech.get("shifts")), int(mech.get("blinks")), int(mech.get("lifts"))])
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(fired.size() == 8 and fired[4] > 0, "a Profecia não saiu: %s" % [fired])
			_kill_gym(_battle.get("body"))
			_step = 14
			_wait = 0
		14:
			if _wait < 4:
				return false
			_check(bool(_run.get("won")) and str(_run.get("state")) == "over", "vencer o ás devia vencer o local")
			_check(_down_seen == [0, 1, 2, 3], "ordem das ondas: %s" % [_down_seen])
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
			_check(not payout.has("site") and not Regions.site_won(data, SITE) and not Regions.has_badge(data, "kanto", "psychic")
				and KecleonShop.tm_count(data, "psychic") == 0, "%s gravou algo: %s" % ["derrota" if _scenario == 0 else "abandono", payout.get("site", {})])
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
	_check(int(mat.get_shader_parameter("ground_style")) == 7, "chão de Saffron no shader")
	_check(is_equal_approx(Regions.badge_mul("psychic"), 1.0), "a run sem insígnia já tinha o bônus de Psíquico")
	var cast: RunCast = _horde.get("run_cast")
	var p := _player.global_position
	for k in 12:
		_horde.call("spawn", cast.pick(470.0, root.get_node("Rng").get("spawn")), p + Vector2.from_angle(float(k)) * 300.0, 1.0, 1.0, 1.0)


func _fight_start_checks() -> void:
	_battle = _run.get_node_or_null("Gym")
	_check(_battle != null, "a luta da líder não começou às 8:00")
	if _battle == null:
		return
	_down_seen.clear()
	_battle.connect("member_down", _on_down)
	_check(_battle.get("phase") == "intro" and str(_run.get("state")) == "gym" and paused, "cartão com o jogo parado")
	_check(_battle.call("intro") != null and _battle.call("intro").get("gym") == _battle.get("gym"), "cartão de apresentação")
	_check(int(_horde.get("count")) == 0, "a horda devia sumir na arena: %d" % int(_horde.get("count")))
	var arena := _battle.get("arena") as Node
	_check(ArenaGrid.active and arena.get("mechanic") != null and arena.get("mechanic").has_method("force_lift"), "arena Psíquica montada")
	var floor_mat := (arena.get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(floor_mat.shader.resource_path.ends_with("gym_floor_psychic.gdshader"), "chão da arena Psíquica")
	_check((arena.get("blocks") as Array).size() == 10 and arena.get_node_or_null("PsychicAir") != null, "estantes, cristais e estátuas: %d" % (arena.get("blocks") as Array).size())
	var intro: Variant = _battle.call("intro")
	_check(intro.get("_portrait") is Texture2D and (intro.get("_counters") as Array).size() == 3, "retrato e dica (3 tipos) no cartão")
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	_scene.get_node("HUD").set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "SABRINA", "placar na luta: %s" % str(clock.get("_limit_text")))


## Objeto: a cadeira do noroeste, com o jogador no meio, fora da proteção de dev.
func _arm_object() -> void:
	var mech := _mech()
	mech.call("quiet", 60.0)
	_obj = 4
	_player.global_position = _center() + Vector2(-90, -20)
	var b := _battle.get("body") as Node2D
	b.global_position = _center() + Vector2(-210, -100)
	_boss_hp = float(b.get("hp"))
	mech.call("force_lift", _obj)
	_player.set("dev_god", false)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	_player.set("_hurt_cd", 0.0)
	_hp0 = 1.0e6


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
	_check(get_nodes_in_group("gym_member").size() == 1, "um Pokémon da líder por vez")
	_check(int(_horde.get("count")) == 0, "horda nasceu durante a luta: %d" % int(_horde.get("count")))
	var brain: Node = b.get_node("Gym")
	_check(brain != null and is_equal_approx(float(brain.get("_dmg_k")), float(cfg.call("boss_dmg_mul")) * _threat), "dano dos tiros × ameaça")
	var mech := _mech()
	var want := float(Gyms.of(SITE).arena_cfg["telekinesis"]["dmg"]) * float(cfg.call("boss_dmg_mul")) * _threat
	_check(is_equal_approx(float(mech.get("_p_dmg")), want), "objeto × dificuldade × ameaça: %s (esperado %s)" % [mech.get("_p_dmg"), want])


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
	_check(bool(mech.get("raging")) and is_equal_approx(float(mech.call("shift_every")), float(cfg["portals"]["rage_shift"]))
		and int(mech.call("throws_per_wave")) == int(cfg["telekinesis"]["rage_n"]), "salão mais rápido na fúria")
	var b: Variant = _battle.get("body")
	_check(is_equal_approx(float(b.get("speed")), float(brain.get("_base_speed")) * Gyms.rage_spd_k), "velocidade da fúria")
	var floor_mat := ((_battle.get("arena") as Node).get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("rage")) > 0.0, "cortinas em fúria")


func _win_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(str(site.get("badge", "")) == "Insígnia do Pântano" and str(site.get("badge_type", "")) == "psychic" and str(site.get("tm", "")) == "psychic"
		and int(site.get("coins", 0)) == 1300, "pagamento do ginásio: %s" % [site])
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(Regions.has_badge(data, "kanto", "psychic") and Regions.site_won(data, SITE) and KecleonShop.tm_count(data, "psychic") == 1, "save sem a insígnia/MT")
	var end_ui: Node = _scene.get_node("RunEnd")
	var text := str(end_ui.call("reward_text"))
	_check(text.contains("Insígnia do Pântano · +8% no dano de golpes de Psíquico") and text.contains("Local vencido: Ginásio de Saffron") and text.contains("1300"), "resumo: %s" % text)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[run %d] %s" % [_scenario, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5e_run: OK")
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
