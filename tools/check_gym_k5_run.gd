extends SceneTree

## Ginásio de Cerulean, K5 (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_k5_run.gd
## Três runs seguidas no mesmo processo:
## 1. Derrota (com a ameaça trocada para 1,2, para a conta da ameaça nos chefes não ser ×1): 8:00 de horda (placar "/8:00",
##    piso do ginásio aquático no shader), a luta começa (arena de Água, cartão parado, horda limpa), vida/toque do Psyduck ×
##    dificuldade × ameaça, o jogador cai e nada é gravado (local, insígnia, MT, moedas do local).
## 2. Abandono pelo menu de pausa no meio da luta: nada gravado.
## 3. Vitória: as ondas na ordem (Psyduck, Starmie, Gyarados; um por vez, pausa sem horda), tiros e investidas em lote,
##    selos do quadro; com o Gyarados: a poça deixa o jogador lento pelo `wade` (×0,6 na velocidade; quem voa por cima não
##    sente), o Gyarados na piscina não fica lento, a horda na água leva lentidão, a correnteza leva o jogador e a horda no
##    sentido da faixa (e não passa da coluna), a fúria na metade da vida (corpo, arena mais forte, Surfar que só sai na
##    fúria), o ciclo natural da maré e das faixas; vencer o ás vence o local, grava a insígnia da Cascata, a MT Redemoinho
##    e 900 moedas, e o fim de run mostra a insígnia com o bônus.

const SITE := "cerulean_gym"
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
var _coins0 := 0
var _mark := Vector2.ZERO
var _foe := -1
var _dry_speed := 0.0
var _floods0 := 0
var _surges0 := 0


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
	# O XP dos Pokémon da líder sobe o nível: fecha as cartas para a luta seguir.
	if _run != null and is_instance_valid(_run) and str(_run.get("state")) == "levelup":
		_calm()
	match _step:
		0:
			_cfg()
			if _scenario == 0:
				root.get_node("SaveGame").call("use_memory_defaults")
			_coins0 = int((root.get_node("SaveGame").call("data") as Dictionary).get("coins", 0))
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
			if _wait < 360:
				return false
			_check(int(_battle.get("brain").get("shots")) > 0, "Psyduck não atirou")
			_hud_checks("PSYDUCK", "MISTY 1/3")
			_kill_gym(_battle.get("body"))
			_step = 6
			_wait = 0
		6:
			if _wait == 60:
				_check(_battle.get("phase") == "gap" and int(_horde.get("count")) == 0 and not bool(_run.get("won")), "pausa entre os Pokémon: %s %d" % [_battle.get("phase"), int(_horde.get("count"))])
			if _battle.get("phase") != "fight" or _battle.get("index") != 1:
				if _wait > 400:
					_check(false, "Starmie não entrou")
					return _finish()
				return false
			_member_checks(1)
			_step = 7
			_wait = 0
		7:
			if _wait < 420:
				return false
			var brain: Node = _battle.get("brain")
			_check(int(brain.get("shots")) > 0 and int(brain.get("dashes")) > 0, "Starmie: tiros %d, investidas %d" % [int(brain.get("shots")), int(brain.get("dashes"))])
			_kill_gym(_battle.get("body"))
			_step = 8
			_wait = 0
		8:
			if _battle.get("phase") != "fight" or _battle.get("index") != 2:
				if _wait > 400:
					_check(false, "Gyarados não entrou: fase %s índice %s pausado %s estado %s" % [_battle.get("phase"), _battle.get("index"), paused, _run.get("state")])
					return _finish()
				return false
			_member_checks(2)
			_hud_checks("GYARADOS", "ÁS DE MISTY")
			# Poça: primeiro a velocidade no seco (vazante, longe da piscina e das poças).
			var mech := _mech()
			_check(not bool(mech.get("raging")), "maré em fúria antes da hora")
			_quiet_lanes()
			mech.call("force_level", 0.0)
			_player.set("wade_t", 0.0)
			_player.set("wade_k", 1.0)
			_dry_speed = float(_player.call("speed_now"))
			_player.global_position = _center()
			_park_boss(_center() + Vector2(64, 0))
			_step = 9
			_wait = 0
		9:
			# Pisando na piscina (sempre com água): lento pelo wade; o Gyarados na piscina não.
			_player.global_position = _center()
			_park_boss(_center() + Vector2(64, 0))
			if _wait < 20:
				return false
			var mech := _mech()
			_check(float(_player.get("wade_t")) > 0.0 and is_equal_approx(float(_player.get("wade_k")), float(_gym_cfg()["slow"]["player"])), "a água não deixou o jogador lento: %s %s" % [_player.get("wade_t"), _player.get("wade_k")])
			_check(is_equal_approx(float(_player.call("speed_now")), _dry_speed * float(_gym_cfg()["slow"]["player"])), "velocidade na água: %.1f (seco %.1f)" % [float(_player.call("speed_now")), _dry_speed])
			_check(float(mech.get("wet_s")) > 0.2, "tempo na água: %s" % mech.get("wet_s"))
			var b := _battle.get("body") as Node2D
			_check(bool(mech.call("water_at", b.global_position)) and float(b.get("slow")) == 0.0, "o Gyarados na piscina ficou lento: %s" % b.get("slow"))
			# Horda na água: lentidão de sempre (HordeSystem.slow_add).
			var cast: RunCast = _horde.get("run_cast")
			var ref := int(_horde.call("spawn", cast.pick(470.0, root.get_node("Rng").get("spawn")), _center() + Vector2(-60, 20), 1.0, 1.0, 1.0))
			_foe = ref
			# Quem voa por cima não sente.
			_player.set("hovers", true)
			_player.set("wade_t", 0.0)
			_player.set("wade_k", 1.0)
			_step = 10
			_wait = 0
		10:
			_player.global_position = _center()
			if _wait < 10:
				return false
			_check(float(_player.get("wade_t")) == 0.0, "quem voa por cima ficou lento na água")
			_player.set("hovers", false)
			var i := int(_horde.call("index_of", _foe))
			_check(i >= 0 and float((_horde.get("slow") as PackedFloat64Array)[i]) > 0.0 and int(_mech().get("foe_slowed")) > 0, "a horda na água não ficou lenta")
			_horde.call("clear")
			# Correnteza: a faixa 0 corre; o jogador (parado) e um da horda vão no sentido dela.
			var mech := _mech()
			mech.call("force_level", 0.0)
			mech.call("force_lane", 0, 1.5)
			_player.global_position = mech.call("lane_point", 0, -120.0)
			_mark = _player.global_position
			var cast: RunCast = _horde.get("run_cast")
			_foe = int(_horde.call("spawn", cast.pick(470.0, root.get_node("Rng").get("spawn")), mech.call("lane_point", 0, 120.0) + Vector2(0, 10), 1.0, 1.0, 1.0))
			_park_boss(_center() + Vector2(0, 200))
			_step = 11
			_wait = 0
		11:
			if _wait < 30:
				return false
			var mech := _mech()
			var dir := _lane_dir(0)
			var moved := _player.global_position - _mark
			var push := float(_gym_cfg()["current"]["push"])
			_check(moved.dot(dir) > push * 0.5 * 0.7 and absf(moved.dot(Vector2(-dir.y, dir.x))) < 4.0 and float(mech.get("pushed_px")) > 30.0,
				"correnteza no jogador: %s (sentido %s)" % [moved, dir])
			var i := int(_horde.call("index_of", _foe))
			var fp: Vector2 = (_horde.get("pos") as PackedVector2Array)[i] if i >= 0 else Vector2.ZERO
			_check(i >= 0 and (fp - (mech.call("lane_point", 0, 120.0) as Vector2)).dot(dir) > 5.0, "correnteza na horda: %s" % [fp])
			_horde.call("clear")
			# A correnteza não passa do muro do anel: o jogador na ponta da faixa, empurrado contra ele.
			var open := float((_battle.get("arena") as Node2D).get("radius")) - ArenaGrid.RING
			mech.call("force_lane", 0, 1.0)
			_player.global_position = mech.call("lane_point", 0, open - 40.0)
			_step = 12
			_wait = 0
		12:
			if _wait < 50:
				return false
			var open := float((_battle.get("arena") as Node2D).get("radius")) - ArenaGrid.RING
			_check(_player.global_position.distance_to(_center()) < open and not ArenaGrid.blocks(_player.global_position, 8.0),
				"a correnteza levou o jogador para dentro do muro: %.1f px do centro" % _player.global_position.distance_to(_center()))
			# Metade da vida menos um pouco: fúria.
			var b: Variant = _battle.get("body")
			_hurt_gym_to_rage(b)
			_step = 13
			_wait = 0
		13:
			if _wait < 10:
				return false
			_rage_checks()
			_floods0 = int(_mech().get("floods"))
			_surges0 = int(_mech().get("surges"))
			_step = 14
			_wait = 0
		14:
			# Deixa a luta correr sozinha: maré, faixas e o Surfar.
			if _wait < 900:
				return false
			var mech := _mech()
			_check(int(mech.get("floods")) >= _floods0 + 1 and int(mech.get("surges")) >= _surges0 + 2, "ciclo em fúria: cheias %d, faixas %d" % [int(mech.get("floods")) - _floods0, int(mech.get("surges")) - _surges0])
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(fired.size() == 3 and fired[2] > 0, "o Surfar não saiu na fúria: %s" % [fired])
			_check(not ArenaGrid.blocks(_player.global_position, 8.0), "jogador dentro da coluna")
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
			_check(not payout.has("site") and not Regions.site_won(data, SITE) and not Regions.has_badge(data, "kanto", "water")
				and KecleonShop.tm_count(data, "whirlpool") == 0, "%s gravou algo: %s" % ["derrota" if _scenario == 0 else "abandono", payout.get("site", {})])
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
	_check(int(mat.get_shader_parameter("ground_style")) == 3, "piso do ginásio aquático no shader")
	_check(is_equal_approx(Regions.badge_mul("water"), 1.0), "a run sem insígnia já tinha o bônus da Água")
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
	_check(ArenaGrid.active and arena.get("mechanic") != null and arena.get("mechanic").has_method("water_at"), "arena de Água montada")
	var floor_mat := (arena.get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(floor_mat.shader.resource_path.ends_with("gym_floor_water.gdshader"), "chão da arena de Água")
	_check((arena.get("blocks") as Array).size() == 4, "4 colunas de azulejo: %d" % (arena.get("blocks") as Array).size())
	var intro: Variant = _battle.call("intro")
	_check(intro.get("_portrait") is Texture2D and (intro.get("_counters") as Array).size() == 2, "retrato e dica no cartão")
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	_scene.get_node("HUD").set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "MISTY", "placar na luta: %s" % str(clock.get("_limit_text")))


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


func _gym_cfg() -> Dictionary:
	return Gyms.of(SITE).arena_cfg


func _lane_dir(k: int) -> Vector2:
	var ld: Dictionary = (_gym_cfg()["current"]["lanes"] as Array)[k]
	return Vector2(float(ld["dir"]), 0.0) if str(ld["axis"]) == "h" else Vector2(0.0, float(ld["dir"]))


func _quiet_lanes() -> void:
	var mech := _mech()
	var phase: PackedInt32Array = mech.get("_l_phase")
	var left: PackedFloat32Array = mech.get("_l_left")
	for k in phase.size():
		phase[k] = 0
		left[k] = 30.0
	mech.set("_l_phase", phase)
	mech.set("_l_left", left)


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
	_check(get_nodes_in_group("gym_member").size() == 1, "um Pokémon da líder por vez")
	_check(int(_horde.get("count")) == 0, "horda nasceu durante a luta: %d" % int(_horde.get("count")))
	var brain: Node = b.get_node("Gym")
	_check(brain != null and is_equal_approx(float(brain.get("_dmg_k")), float(cfg.call("boss_dmg_mul")) * _threat), "dano dos tiros × ameaça")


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
	_check(bool(mech.get("raging")), "a maré devia acelerar com a fúria")
	var b: Variant = _battle.get("body")
	_check(is_equal_approx(float(b.get("speed")), float(brain.get("_base_speed")) * Gyms.rage_spd_k), "velocidade da fúria")
	var floor_mat := ((_battle.get("arena") as Node).get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("rage")) > 0.0, "anel da arena em fúria")
	mech.call("force_lane", 1, 0.2)
	var p1: Vector2 = mech.call("lane_point", 1, 0.0)
	_check(is_equal_approx((mech.call("push_at", p1) as Vector2).length(), float(_gym_cfg()["current"]["rage_push"])), "correnteza mais forte na fúria")
	var fired: PackedInt32Array = brain.get("fired")
	_check(fired[2] == 0, "o Surfar saiu antes da fúria: %s" % [fired])


func _win_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(str(site.get("badge", "")) == "Insígnia da Cascata" and str(site.get("badge_type", "")) == "water" and str(site.get("tm", "")) == "whirlpool"
		and int(site.get("coins", 0)) == 900, "pagamento do ginásio: %s" % [site])
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(Regions.has_badge(data, "kanto", "water") and Regions.site_won(data, SITE) and KecleonShop.tm_count(data, "whirlpool") == 1, "save sem a insígnia/MT")
	var end_ui: Node = _scene.get_node("RunEnd")
	var text := str(end_ui.call("reward_text"))
	_check(text.contains("Insígnia da Cascata · +8% no dano de golpes de Água") and text.contains("Local vencido: Ginásio de Cerulean") and text.contains("900"), "resumo: %s" % text)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[run %d] %s" % [_scenario, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5_run: OK")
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
