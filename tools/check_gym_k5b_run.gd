extends SceneTree

## Ginásio de Vermilion, K5b (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_k5b_run.gd
## Três runs seguidas no mesmo processo:
## 1. Derrota (com a ameaça trocada para 1,2, para a conta da ameaça nos chefes não ser ×1): 8:00 de horda (placar "/8:00",
##    piso de aço no shader), a luta começa (arena Elétrica com bobinas, transformadores e latas, cartão parado, horda
##    limpa), vida/toque/tiro do Voltorb × dificuldade × ameaça, o jogador cai e nada é gravado.
## 2. Abandono pelo menu de pausa no meio da luta: nada gravado.
## 3. Vitória: as ondas na ordem (Voltorb investe e solta o anel, Pikachu atira os leques; um por vez, pausa sem horda),
##    selos do quadro; com o Raichu: o jogador sobre uma placa que descarrega leva o choque (vida cai, atordoado: não anda
##    com a tecla apertada e volta a andar depois), o Raichu numa placa do mesmo grupo não perde vida na descarga (imune),
##    um da horda numa placa leva dano e paralisia, fora da placa ninguém leva; fúria na metade da vida (corpo, placas
##    mais rápidas, xadrez na onda seguinte, o Trovão que só sai na fúria); vencer o ás vence o local, grava a insígnia
##    do Trovão, a MT Bola Elétrica e 1000 moedas, e o fim de run mostra a insígnia com o bônus.

const SITE := "vermilion_gym"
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
var _spot := Vector2.ZERO
var _boss_spot := Vector2.ZERO
var _foe := -1
var _foe_spot := Vector2.ZERO
var _hp0 := 0.0
var _boss_hp := 0.0
var _zaps0 := 0
var _hits0 := 0
var _foes0 := 0
var _boss_checked := false
var _waves0 := 0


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
	_dismiss_pick()
	_wait += 1
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) == "levelup":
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
					_step = 5
			_wait = 0
		5:
			if _wait < 480:
				return false
			var brain: Node = _battle.get("brain")
			_check(int(brain.get("shots")) > 0, "Voltorb: tiros %d, investidas %d" % [int(brain.get("shots")), int(brain.get("dashes"))])
			_hud_checks("VOLTORB", "LT. SURGE 1/3")
			_kill_gym(_battle.get("body"))
			_step = 6
			_wait = 0
		6:
			if _wait == 60:
				_check(_battle.get("phase") == "gap" and int(_horde.get("count")) == 0 and not bool(_run.get("won")), "pausa entre os Pokémon: %s %d" % [_battle.get("phase"), int(_horde.get("count"))])
			if _battle.get("phase") != "fight" or _battle.get("index") != 1:
				if _wait > 400:
					_check(false, "Pikachu não entrou")
					return _finish()
				return false
			_member_checks(1)
			_step = 7
			_wait = 0
		7:
			if _wait < 420:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(int(_battle.get("brain").get("shots")) > 0, "Pikachu: leques %s" % [fired])
			_kill_gym(_battle.get("body"))
			_step = 8
			_wait = 0
		8:
			if _battle.get("phase") != "fight" or _battle.get("index") != 2:
				if _wait > 400:
					_check(false, "Raichu não entrou")
					return _finish()
				return false
			_member_checks(2)
			_hud_checks("RAICHU", "ÁS DE LT. SURGE")
			_check(not bool(_mech().get("raging")), "placas em fúria antes da hora")
			_arm_shock()
			_step = 9
			_wait = 0
		9:
			# Até a placa do jogador descarregar: ele, o Raichu e o da horda ficam nos lugares; o Raichu parado.
			_player.global_position = _spot
			_park_boss(_boss_spot)
			var i := int(_horde.call("index_of", _foe))
			if i >= 0:
				var pos: PackedVector2Array = _horde.get("pos")
				pos[i] = _foe_spot
			var mech := _mech()
			var b := _battle.get("body") as Node2D
			if int(mech.get("zaps")) == _zaps0 and not _boss_checked:
				_boss_hp = float(b.get("hp"))
			elif not _boss_checked:
				_boss_checked = true
				_check(is_equal_approx(float(b.get("hp")), _boss_hp), "o Raichu na placa perdeu vida na descarga: %s -> %s" % [_boss_hp, b.get("hp")])
			if int(mech.get("player_hits")) == _hits0:
				if _wait > 400:
					_check(false, "a placa do jogador não descarregou (zaps %d)" % int(mech.get("zaps")))
					return _finish()
				return false
			_shock_checks()
			_spot = _player.global_position
			_press(true)
			_step = 10
			_wait = 0
		10:
			# Atordoado: com a tecla apertada não sai do lugar.
			if _wait < 12:
				return false
			_check(_player.global_position.distance_to(_spot) < 1.0 and float(_player.get("daze_t")) > 0.0, "atordoado andou: %s" % (_player.global_position - _spot))
			_step = 11
			_wait = 0
		11:
			if float(_player.get("daze_t")) > 0.0:
				_spot = _player.global_position
				return false
			if _wait < 50:
				return false
			_press(false)
			_check(_player.global_position.distance_to(_spot) > 20.0, "depois do atordoamento devia andar: %.1f" % _player.global_position.distance_to(_spot))
			_horde.call("clear")
			# Metade da vida menos um pouco: fúria.
			_waves0 = int(_mech().get("waves"))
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
			# Deixa a luta correr sozinha: ondas da fúria e o Trovão. O jogador fica no lado dele (sem morrer).
			_player.set("dev_god", true)
			if _wait < 900:
				return false
			var mech := _mech()
			_check(int(mech.get("waves")) >= _waves0 + 3 and int(mech.get("feeds")) > 0, "ondas em fúria: %d" % (int(mech.get("waves")) - _waves0))
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(fired.size() == 4 and fired[3] > 0, "o Trovão não saiu na fúria: %s" % [fired])
			_kill_gym(_battle.get("body"))
			_step = 15
			_wait = 0
		15:
			if _wait < 4:
				return false
			_check(bool(_run.get("won")) and str(_run.get("state")) == "over", "vencer o ás devia vencer o local")
			_check(_down_seen == [0, 1, 2], "ordem das ondas: %s" % [_down_seen])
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
			_check(not payout.has("site") and not Regions.site_won(data, SITE) and not Regions.has_badge(data, "kanto", "electric")
				and KecleonShop.tm_count(data, "electro-ball") == 0, "%s gravou algo: %s" % ["derrota" if _scenario == 0 else "abandono", payout.get("site", {})])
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
	_check(int(mat.get_shader_parameter("ground_style")) == 4, "piso de aço no shader")
	_check(is_equal_approx(Regions.badge_mul("electric"), 1.0), "a run sem insígnia já tinha o bônus do Elétrico")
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
	_check(_battle.call("intro") != null and _battle.call("intro").get("gym") == _battle.get("gym"), "cartão de apresentação")
	_check(int(_horde.get("count")) == 0, "a horda devia sumir na arena: %d" % int(_horde.get("count")))
	var arena := _battle.get("arena") as Node
	_check(ArenaGrid.active and arena.get("mechanic") != null and arena.get("mechanic").has_method("plate_at"), "arena Elétrica montada")
	var floor_mat := (arena.get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(floor_mat.shader.resource_path.ends_with("gym_floor_electric.gdshader"), "chão da arena Elétrica")
	_check((arena.get("blocks") as Array).size() == 21, "bobinas, transformadores e latas: %d" % (arena.get("blocks") as Array).size())
	var intro: Variant = _battle.call("intro")
	_check(intro.get("_portrait") is Texture2D and (intro.get("_counters") as Array).size() == 1, "retrato e dica (Terra) no cartão")
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	_scene.get_node("HUD").set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "LT. SURGE", "placar na luta: %s" % str(clock.get("_limit_text")))


## Arma o choque: o jogador numa placa, o Raichu e um da horda em placas do mesmo grupo de xadrez (descarregam juntas), a onda de xadrez começa com o grupo do jogador.
func _arm_shock() -> void:
	var mech := _mech()
	var n := int(mech.call("grid"))
	var c := _center()
	_spot = c + Vector2(0, 96) # placa logo abaixo do centro (linha 5, coluna 4)
	var pi := int(mech.call("plate_at", _spot))
	_check(pi >= 0, "sem placa no lugar do jogador")
	_spot = mech.call("plate_center", pi)
	_boss_spot = mech.call("plate_center", pi - 2 * n) # duas linhas acima: mesma cor do xadrez
	_foe_spot = mech.call("plate_center", pi + 2)
	_check(int(mech.call("plate_at", _boss_spot)) >= 0 and int(mech.call("plate_at", _foe_spot)) >= 0, "placas do Raichu e da horda")
	var parity := (pi % n + pi / n) & 1
	# O Raichu não lança golpe enquanto se mede a placa (o puxão e os avisos tirariam o jogador do lugar).
	var gm: Node = _battle.get("brain")
	gm.set("_rest", 1.0e9)
	(gm.get("hazards") as LegendHazards).clear()
	_player.set("dev_god", false)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	_hp0 = 1.0e6
	_player.set("_hurt_cd", 0.0)
	var cast: RunCast = _horde.get("run_cast")
	_foe = int(_horde.call("spawn", cast.pick(470.0, root.get_node("Rng").get("spawn")), _foe_spot, 5.0, 1.0, 0.0))
	_zaps0 = int(mech.get("zaps"))
	_hits0 = int(mech.get("player_hits"))
	_foes0 = int(mech.get("foe_hits"))
	_boss_checked = false
	mech.call("force_wave", "checker", parity == 1)


func _shock_checks() -> void:
	var mech := _mech()
	var cfg: Dictionary = Gyms.of(SITE).arena_cfg
	_check(float(_player.get("hp")) < _hp0 and float(_player.get("daze_t")) > 0.0 and float(_player.get("daze_t")) <= float(cfg["player"]["daze"]),
		"choque no jogador: vida %s, atordoado %s" % [_player.get("hp"), _player.get("daze_t")])
	_check(_boss_checked, "a descarga não passou pelo Raichu")
	var i := int(_horde.call("index_of", _foe))
	var stun: PackedFloat64Array = _horde.get("stun")
	_check(int(mech.get("foe_hits")) > _foes0 and (i < 0 or stun[i] > 0.0), "a horda na placa não levou o choque: hits %d" % int(mech.get("foe_hits")))
	_check(int(mech.get("player_hits")) == _hits0 + 1, "choques no jogador: %d" % (int(mech.get("player_hits")) - _hits0))
	_player.set("dev_god", true)


func _press(on: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_D
	ev.keycode = KEY_D
	ev.pressed = on
	Input.parse_input_event(ev)


func _calm() -> void:
	for n in get_nodes_in_group("pickup"):
		n.queue_free()
	_run.set("pending_levels", 0)
	var ui := _scene.get_node_or_null("LevelUI")
	if ui != null and ui.has_method("close_cards"):
		ui.call("close_cards")
	if str(_run.get("state")) == "levelup":
		_run.call("finish_card")
	paused = false


func _on_down(i: int) -> void:
	_down_seen.append(i)


func _mech() -> Node:
	return (_battle.get("arena") as Node).get("mechanic")


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


func _park_boss(at: Vector2) -> void:
	var b := _battle.get("body") as Node2D
	if b != null:
		b.global_position = at
		b.set("hold_t", 0.5)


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
	_check(brain != null and is_equal_approx(float(brain.get("_dmg_k")), float(cfg.call("boss_dmg_mul")) * _threat), "dano dos tiros × ameaça")
	var mech := _mech()
	var want := float(Gyms.of(SITE).arena_cfg["player"]["dmg"]) * float(cfg.call("boss_dmg_mul")) * _threat
	_check(is_equal_approx(float(mech.get("_p_dmg")), want), "choque × dificuldade × ameaça: %s (esperado %s)" % [mech.get("_p_dmg"), want])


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
	_check(bool(mech.get("raging")) and float(mech.call("charge_time")) < float(cfg["charge"]) and float(mech.call("step_time")) < float(cfg["step"]), "placas mais rápidas na fúria")
	var b: Variant = _battle.get("body")
	_check(is_equal_approx(float(b.get("speed")), float(brain.get("_base_speed")) * Gyms.rage_spd_k), "velocidade da fúria")
	var floor_mat := ((_battle.get("arena") as Node).get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("rage")) > 0.0, "anel da arena em fúria")
	var fired: PackedInt32Array = brain.get("fired")
	_check(fired[fired.size() - 1] == 0, "o Trovão saiu antes da fúria: %s" % [fired])


func _win_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(str(site.get("badge", "")) == "Insígnia do Trovão" and str(site.get("badge_type", "")) == "electric" and str(site.get("tm", "")) == "electro-ball"
		and int(site.get("coins", 0)) == 1000, "pagamento do ginásio: %s" % [site])
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(Regions.has_badge(data, "kanto", "electric") and Regions.site_won(data, SITE) and KecleonShop.tm_count(data, "electro-ball") == 1, "save sem a insígnia/MT")
	var end_ui: Node = _scene.get_node("RunEnd")
	var text := str(end_ui.call("reward_text"))
	_check(text.contains("Insígnia do Trovão · +8% no dano de golpes de Elétrico") and text.contains("Local vencido: Ginásio de Vermilion") and text.contains("1000"), "resumo: %s" % text)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[run %d] %s" % [_scenario, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5b_run: OK")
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
	_battle.get("brain").set("_rest", 0.5) # volta a lançar golpes (o choque da placa parou o Raichu)
	var cap := float(n.get("max_hp")) * 0.48
	for _k in 80:
		if n == null or not is_instance_valid(n) or float(n.get("hp")) <= cap:
			break
		n.call("hurt", 1.0e9, "check")



## Uma oferta de item (troca/doce) que caia no meio da luta pausa a árvore; o check a recusa para seguir o roteiro.
func _dismiss_pick() -> void:
	var ui: Node = _scene.find_child("ActivePickUI", true, false) if _scene != null else null
	if ui != null and bool(ui.call("is_open")):
		ui.set("_opened_ms", 0) # tira a guarda de cliques acidentais (o check roda mais rápido que o relógio)
		ui.call("cancel")
