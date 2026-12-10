extends SceneTree

## Ginásio de Cinnabar, K5f (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_k5f_run.gd
## Três runs seguidas no mesmo processo:
## 1. Derrota (com a ameaça trocada para 1,2, para a conta da ameaça nos chefes não ser ×1): 8:00 de horda (placar "/8:00",
##    chão estilo 8 no shader), a luta começa (arena de Fogo com ruínas, agulhas e gêiseres, os quads do ar e do calor, as
##    brasas em GPU, cartão parado, horda limpa), vida/toque/tiro do Growlithe e o dano da lava e do gêiser × dificuldade ×
##    ameaça, o jogador cai e nada é gravado.
## 2. Abandono pelo menu de pausa no meio da luta: nada gravado.
## 3. Vitória: as ondas na ordem (um por vez, pausa sem horda), selos do quadro; com o Growlithe (que atira os dois): o
##    jogador (Charmander, de Fogo) na lava perde vida em tiques sem ganhar a proteção do `hurt` e não fica queimando ao sair;
##    com o Ponyta: o gêiser mais perto chia, fere o jogador de perto e esfria a lava em volta; com o Rapidash: a horda na
##    lava fica queimada (a de Fogo não); com o Arcanine: fúria na metade da vida (corpo, alvos da fúria, chão em fúria, o
##    anel que só sai na fúria), 15 s sozinho (ondas, erupções); vencer o ás vence o local, grava a insígnia do Vulcão, a MT
##    Ataque de Chamas e 1400 moedas, e o fim de run mostra a insígnia com o bônus.

const SITE := "cinnabar_gym"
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
var _ticks0 := 0
var _foes: Array[int] = []
var _fire_t := -1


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
					_arm_lava()
					_step = 5
			_wait = 0
		5:
			# Lava no jogador (Charmander, Fogo): tiques sem a proteção do hurt; ao sair, nada de queimadura.
			if _wait < 150:
				_park_boss(Vector2(0, -300))
			if _wait < 70:
				_player.global_position = _bank()
			if _wait == 70:
				var mech := _mech()
				_check(int(mech.get("lava_ticks")) >= _ticks0 + 2 and float(_player.get("hp")) < _hp0, "a lava devia ferir em tiques: %d" % (int(mech.get("lava_ticks")) - _ticks0))
				_check(float(_player.get("_hurt_cd")) <= 0.0, "o tique da lava deu a proteção do hurt: %.2f" % float(_player.get("_hurt_cd")))
				_check(bool(mech.get("_fire_player")), "o Charmander devia contar como Fogo")
				_player.global_position = _center() + Vector2(0, 300)
			if _wait < 150:
				return false
			if _wait == 150:
				_check(not bool(_mech().call("burning")) and int(_mech().get("burn_ticks")) == 0, "o Charmander não devia ficar queimando")
				_player.set("dev_god", true)
				_mech().call("quiet", 60.0)
			if _wait < 600:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(int(_battle.get("brain").get("shots")) > 0, "Growlithe: leque e investida %s" % [fired])
			_hud_checks("GROWLITHE", "BLAINE 1/4")
			_kill_gym(_battle.get("body"))
			_step = 7
			_wait = 0
		7:
			if _wait == 60:
				_check(_battle.get("phase") == "gap" and int(_horde.get("count")) == 0 and not bool(_run.get("won")), "pausa entre os Pokémon: %s %d" % [_battle.get("phase"), int(_horde.get("count"))])
			if _battle.get("phase") != "fight" or _battle.get("index") != 1:
				if _wait > 400:
					_check(false, "Ponyta não entrou")
					return _finish()
				return false
			_member_checks(1)
			_hud_checks("PONYTA", "BLAINE 2/4")
			# Gêiser: o jogador ao lado do primeiro gêiser, com a lava cheia.
			var mech := _mech()
			mech.call("quiet", 60.0)
			mech.call("set_level", 4.6)
			_player.set("dev_god", false)
			_player.set("max_hp", 1.0e6)
			_player.set("hp", 1.0e6)
			_player.set("_hurt_cd", 0.0)
			_player.global_position = (mech.call("geyser_at", 0) as Vector2) + Vector2(0, 34)
			mech.call("force_geyser", 0)
			_step = 8
			_wait = 0
		8:
			var mech := _mech()
			_player.global_position = (mech.call("geyser_at", 0) as Vector2) + Vector2(0, 34)
			_park_boss(Vector2(0, -300))
			if int(mech.get("eruptions")) == 0:
				if _wait > 120:
					_check(false, "o gêiser não explodiu")
					return _finish()
				return false
			_check(int(mech.get("geyser_hits")) == 1 and float(mech.call("cooling", 0)) > 0.0, "o gêiser devia ferir de perto e esfriar a lava")
			_check(not bool(mech.call("lava_at", _player.global_position)), "a crosta em volta do gêiser devia estar segura")
			_player.set("dev_god", true)
			mech.call("quiet", 60.0)
			_kill_gym(_battle.get("body"))
			_step = 9
			_wait = 0
		9:
			if _battle.get("phase") != "fight" or _battle.get("index") != 2:
				if _wait > 400:
					_check(false, "Rapidash não entrou")
					return _finish()
				return false
			_member_checks(2)
			_check(not bool(_mech().get("raging")), "cratera em fúria antes da hora")
			_arm_foes()
			_step = 10
			_wait = 0
		10:
			_park_boss(Vector2(0, -300))
			_player.global_position = _center() + Vector2(0, 300)
			if _wait < 80:
				return false
			_foe_checks()
			for ref in _foes:
				var fi := int(_horde.call("index_of", ref))
				if fi >= 0:
					_horde.call("hurt", fi, 1.0e12, "check")
			_mech().call("quiet", 60.0)
			_kill_gym(_battle.get("body"))
			_step = 11
			_wait = 0
		11:
			if _battle.get("phase") != "fight" or _battle.get("index") != 3:
				if _wait > 400:
					_check(false, "Arcanine não entrou")
					return _finish()
				return false
			_member_checks(3)
			_hud_checks("ARCANINE", "ÁS DE BLAINE")
			var rage: PackedInt32Array = _battle.get("brain").get("fired")
			_check(rage[rage.size() - 1] == 0, "o anel da fúria saiu antes: %s" % [rage])
			var b: Variant = _battle.get("body")
			_hurt_gym_to_rage(b)
			_step = 12
			_wait = 0
		12:
			if _wait < 10:
				return false
			_rage_checks()
			_mech().call("quiet", 0.1)
			_step = 13
			_wait = 0
		13:
			# Deixa a luta correr sozinha: cratera em fúria. O jogador fica no lado dele (com a proteção de dev).
			if _wait < 900:
				return false
			var mech := _mech()
			_check(int(mech.get("waves")) >= 1 and int(mech.get("eruptions")) >= 3, "cratera em fúria: ondas %d, erupções %d" % [int(mech.get("waves")), int(mech.get("eruptions"))])
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			_check(fired.size() == 4 and fired[3] > 0, "o anel da fúria não saiu: %s" % [fired])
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
			_check(not payout.has("site") and not Regions.site_won(data, SITE) and not Regions.has_badge(data, "kanto", "fire")
				and KecleonShop.tm_count(data, "flame-charge") == 0, "%s gravou algo: %s" % ["derrota" if _scenario == 0 else "abandono", payout.get("site", {})])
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
	_check(int(mat.get_shader_parameter("ground_style")) == 8, "chão de Cinnabar no shader")
	_check(is_equal_approx(Regions.badge_mul("fire"), 1.0), "a run sem insígnia já tinha o bônus de Fogo")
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
	_check(ArenaGrid.active and arena.get("mechanic") != null and arena.get("mechanic").has_method("force_wave"), "arena de Fogo montada")
	var floor_mat := (arena.get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(floor_mat.shader.resource_path.ends_with("gym_floor_fire.gdshader"), "chão da arena de Fogo")
	_check((arena.get("blocks") as Array).size() == 14 and arena.get_node_or_null("FireAir") != null and arena.get_node_or_null("FireHaze") != null
		and arena.get_node_or_null("FireEmbers") is GPUParticles2D, "ruínas, agulhas, gêiseres e o ar: %d" % (arena.get("blocks") as Array).size())
	var intro: Variant = _battle.call("intro")
	_check(intro.get("_portrait") is Texture2D and (intro.get("_counters") as Array).size() == 3, "retrato e dica (3 tipos) no cartão")
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	_scene.get_node("HUD").set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "BLAINE", "placar na luta: %s" % str(clock.get("_limit_text")))


## Lava cheia e o jogador na margem do rio do oeste, fora da proteção de dev.
func _arm_lava() -> void:
	var mech := _mech()
	mech.call("quiet", 60.0)
	mech.call("set_level", 3.4)
	_player.global_position = _bank()
	_player.set("dev_god", false)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	_player.set("_hurt_cd", 0.0)
	_hp0 = 1.0e6
	_ticks0 = int(mech.get("lava_ticks"))


## Horda na lava: três comuns parados na margem (a de Fogo, se sair, não queima).
func _arm_foes() -> void:
	var mech := _mech()
	mech.call("quiet", 60.0)
	mech.call("set_level", 3.4)
	var cast: RunCast = _horde.get("run_cast")
	var rng: RandomNumberGenerator = root.get_node("Rng").get("spawn")
	_fire_t = (root.get_node("Journal").get("types") as Array).find("fire")
	_foes.clear()
	var want_fire := true
	var ta: PackedInt32Array = _horde.get("species_type_a")
	var tb: PackedInt32Array = _horde.get("species_type_b")
	for k in 60:
		if _foes.size() >= 3:
			break
		var sid := int(cast.pick(470.0, rng))
		var fire := ta[sid] == _fire_t or tb[sid] == _fire_t
		# Pelo menos um que não é de Fogo e, se houver, um de Fogo.
		if fire != want_fire and k < 50:
			continue
		want_fire = false
		_foes.append(int(_horde.call("spawn", sid, _bank() + Vector2(float(_foes.size()) * 18.0 - 18.0, 0.0), 50.0, 1.0, 0.0)))


func _foe_checks() -> void:
	var mech := _mech()
	var burns: PackedInt32Array = _horde.get("burn_stacks")
	var species: PackedInt32Array = _horde.get("species")
	var ta: PackedInt32Array = _horde.get("species_type_a")
	var tb: PackedInt32Array = _horde.get("species_type_b")
	var plain := 0
	for ref in _foes:
		var i := int(_horde.call("index_of", ref))
		if i < 0:
			continue
		var sid := species[i]
		var fire := ta[sid] == _fire_t or tb[sid] == _fire_t
		if fire:
			_check(burns[i] == 0, "a horda de Fogo queimou na lava")
		else:
			plain += 1
			_check(burns[i] > 0, "a horda na lava devia queimar")
	_check(plain >= 1 and int(mech.get("foe_burned")) > 0, "nenhum comum queimou na lava: %d" % plain)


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


## Chão colado no rio de magma do oeste (vira lava em qualquer onda).
func _bank() -> Vector2:
	return _center() + Vector2(-8, 0) * 32.0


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
	_check(is_equal_approx(float(mech.get("_p_dmg")), float(acfg["burn"]["dmg"]) * k) and is_equal_approx(float(mech.get("_gy_dmg")), float(acfg["geyser"]["dmg"]) * k),
		"lava e gêiser × dificuldade × ameaça: %s %s" % [mech.get("_p_dmg"), mech.get("_gy_dmg")])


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
	_check(bool(mech.get("raging")) and Array(mech.call("levels_now")) == Array(PackedFloat32Array(cfg["lava"]["rage_levels"]))
		and is_equal_approx(float(mech.call("geyser_every")), float(cfg["geyser"]["rage_every"])), "cratera mais alta e mais rápida na fúria")
	var b: Variant = _battle.get("body")
	_check(is_equal_approx(float(b.get("speed")), float(brain.get("_base_speed")) * Gyms.rage_spd_k), "velocidade da fúria")
	var floor_mat := ((_battle.get("arena") as Node).get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("rage")) > 0.0, "cratera em fúria no shader")


func _win_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(str(site.get("badge", "")) == "Insígnia do Vulcão" and str(site.get("badge_type", "")) == "fire" and str(site.get("tm", "")) == "flame-charge"
		and int(site.get("coins", 0)) == 1400, "pagamento do ginásio: %s" % [site])
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(Regions.has_badge(data, "kanto", "fire") and Regions.site_won(data, SITE) and KecleonShop.tm_count(data, "flame-charge") == 1, "save sem a insígnia/MT")
	var end_ui: Node = _scene.get_node("RunEnd")
	var text := str(end_ui.call("reward_text"))
	_check(text.contains("Insígnia do Vulcão · +8% no dano de golpes de Fogo") and text.contains("Local vencido: Ginásio de Cinnabar") and text.contains("1400"), "resumo: %s" % text)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[run %d] %s" % [_scenario, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k5f_run: OK")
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
