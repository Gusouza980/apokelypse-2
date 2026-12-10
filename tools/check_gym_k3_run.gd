extends SceneTree

## Moldura do ginásio + Pewter, K3 (plano docs/plans/2026-12-09-kanto.md), parte da run (clareira com o local escolhido).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_gym_k3_run.gd
## Três runs seguidas no mesmo processo:
## 1. Derrota: 8:00 de horda (placar "/8:00", chão de pedra; 7:59 ainda é horda), a luta começa (arena, cartão parado,
##    horda limpa), o jogador cai na luta e nada é gravado (local, insígnia, MT).
## 2. Abandono pelo menu de pausa no meio da luta: nada gravado.
## 3. Vitória: cartão (retrato, tipo, dica), as ondas na ordem (Geodude, Onix, Kabutops; um por vez, pausa entre eles sem
##    horda nem elite), vida/toque × dificuldade × ameaça, tiros em lote, o ás no grupo "finale" com fúria na metade da
##    vida (corpo, arena e pedregulhos mais seguidos), pedregulhos (sombra, queda, dano no jogador), muros que fecham e abrem
##    (colisão pela grade, tiro inimigo parado no muro, ninguém dentro do muro), placar e quadro de chefe; vencer o ás vence
##    o local, grava a insígnia (e a MT da 1ª vitória) e o fim de run mostra a insígnia com o bônus. Por fim o bônus de tipo
##    da insígnia no Combat.attack_mul: ×1,08 só em Pedra, depois da maestria (×1,40) e da trait de tipo (+32%).

const SITE := "pewter_gym"
const THREAT := 0.9

var _scene: Node
var _run: Node
var _horde: Node2D
var _step := 0
var _wait := 0
var _fail := ""
var _scenario := 0
var _battle: Node
var _first_ok := false
var _down_seen: Array[int] = []


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _cfg() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(SITE))
	cfg.set("dex", 4)


func _process(_delta: float) -> bool:
	_wait += 1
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
			# 7:59,5 ainda é horda; 0,5 s depois começa a luta.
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
					_scene.get_node("Charmander").set("dev_god", false)
					_scene.get_node("Charmander").call("hurt", 1.0e9, "check")
					_step = 20
				1:
					_run.call("set_paused", true)
					_run.call("abandon")
					_step = 20
				_:
					_step = 5
			_wait = 0
		5:
			# Vitória: Geodude chega perto e atira; a pausa entre ele e o Onix não tem horda.
			if _wait < 420:
				return false
			_check(_battle.get("brain") != null and int(_battle.get("brain").get("shots")) > 0, "Geodude não atirou")
			_hud_checks("GEODUDE", "BROCK 1/3")
			_kill_gym(_battle.get("body"))
			_step = 6
			_wait = 0
		6:
			if _wait == 60:
				_check(_battle.get("phase") == "gap" and int(_horde.get("count")) == 0 and not bool(_run.get("won")), "pausa entre os Pokémon: %s %d" % [_battle.get("phase"), int(_horde.get("count"))])
			if _battle.get("phase") != "fight" or _battle.get("index") != 1:
				if _wait > 400:
					_check(false, "Onix não entrou")
					return _finish()
				return false
			_check(_wait >= int(Gyms.gap_s * 60.0) - 2, "a pausa entre os Pokémon foi curta: %d quadros" % _wait)
			_member_checks(1)
			_step = 7
			_wait = 0
		7:
			if _wait < 240:
				return false
			var on := _battle.get("body") as Node2D
			var pl := _scene.get_node("Charmander") as Node2D
			_check(int(_battle.get("brain").get("shots")) > 0, "Onix não atirou: dist %.0f, hold %s, timers %s, %s" % [on.global_position.distance_to(pl.global_position), on.get("hold_t"), _battle.get("brain").get("_timers"), on.global_position - (_battle.get("arena") as Node2D).get("center")])
			_kill_gym(_battle.get("body"))
			_step = 8
			_wait = 0
		8:
			if _battle.get("phase") != "fight" or _battle.get("index") != 2:
				if _wait > 400:
					_check(false, "Kabutops não entrou")
					return _finish()
				return false
			_member_checks(2)
			_arena_checks_before_rage()
			# Teto de 1% da vida máxima por golpe e depois metade da vida menos um pouco: fúria.
			var b: Variant = _battle.get("body")
			var hp_before := float(b.get("hp"))
			var mhp := float(b.get("max_hp"))
			b.call("hurt", 1.0e9, "check")
			var one_hit := hp_before - float(b.get("hp"))
			_check(one_hit <= mhp * 0.01 + 0.01, "dano em Pokémon de ginásio excedeu 1%% da vida máxima: %.1f / %.1f" % [one_hit, mhp])
			_hurt_gym_to_rage(b)
			_step = 9
			_wait = 0
		9:
			if _wait < 10:
				return false
			_rage_checks()
			_step = 10
			_wait = 0
		10:
			# Deixa a luta correr: muros e pedregulhos.
			if _wait < 900:
				return false
			_arena_checks()
			_kill_gym(_battle.get("body"))
			_step = 11
			_wait = 0
		11:
			if _wait < 4:
				return false
			_check(bool(_run.get("won")) and str(_run.get("state")) == "over", "vencer o ás devia vencer o local")
			_check(_down_seen == [0, 1, 2], "ordem das ondas: %s" % [_down_seen])
			_run.call("_show_end")
			_win_checks()
			_badge_stack_checks()
			return _finish()
		20:
			# Derrota ou abandono: o fim de run não grava nada do local.
			if _wait < 120:
				return false
			_check(str(_run.get("state")) == "over" and not bool(_run.get("won")), "%s devia acabar a run: %s" % ["derrota" if _scenario == 0 else "abandono", _run.get("state")])
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			var data: Dictionary = root.get_node("SaveGame").call("data")
			var payout: Dictionary = _run.get("_payout")
			_check(not payout.has("site") and not Regions.site_won(data, SITE) and not Regions.has_badge(data, "kanto", "rock")
				and KecleonShop.tm_count(data, "rock-tomb") == 0, "%s gravou algo: %s" % ["derrota" if _scenario == 0 else "abandono", payout.get("site", {})])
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
	_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, "normal", THREAT, SiteTheme.current()))
	for other in ["Elite", "Rift"]:
		var n := _run.get_node_or_null(other)
		if n != null:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	_scene.get_node("Charmander").set("dev_god", true)
	# Marcos já passaram (a horda do local é o que importa aqui).
	for at in [240, 360]:
		(_run.get("_mark_done") as Dictionary)[at] = true
	_check(is_equal_approx(float(_run.get("run_s")), 480.0), "duração da horda: %s" % _run.get("run_s"))
	_check(is_equal_approx(float(_run.call("next_boss_at", 400.0)), 480.0), "próximo chefe depois de 400 s: %s" % _run.call("next_boss_at", 400.0))
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "/8:00", "placar: %s" % str(clock.get("_limit_text")))
	var mat := (_scene.get_node("ClearingMap").get_node("TerrainLayer") as Polygon2D).material as ShaderMaterial
	_check(int(mat.get_shader_parameter("ground_style")) == 2, "chão de pedra no shader")
	_check(is_equal_approx(Regions.badge_mul("rock"), 1.0), "a run sem insígnia já tinha o bônus da Pedra")
	# Uma horda de verdade antes do fim: alguns comuns vivos para a limpeza ter o que limpar.
	var cast: RunCast = _horde.get("run_cast")
	var p := (_scene.get_node("Charmander") as Node2D).global_position
	for k in 12:
		_horde.call("spawn", cast.pick(470.0, root.get_node("Rng").get("spawn")), p + Vector2.from_angle(float(k)) * 300.0, 1.0, 1.0, 1.0)


func _fight_start_checks() -> void:
	_battle = _run.get_node_or_null("Gym")
	_check(_battle != null, "a luta do líder não começou às 8:00")
	if _battle == null:
		return
	_down_seen.clear()
	_battle.connect("member_down", _on_down)
	_check(_battle.get("phase") == "intro" and str(_run.get("state")) == "gym" and paused, "cartão com o jogo parado: %s %s %s" % [_battle.get("phase"), _run.get("state"), paused])
	_check(_battle.call("intro") != null and _battle.call("intro").call("playing") and _battle.call("intro").get("gym") == _battle.get("gym"), "cartão de apresentação")
	_check(_battle.is_in_group("gym_fight") and _battle.is_in_group("finale"), "grupos da luta")
	_check(int(_horde.get("count")) == 0, "a horda devia sumir na arena: %d" % int(_horde.get("count")))
	_check(ArenaGrid.active and _battle.get("arena") != null and (_battle.get("arena") as Node).get("mechanic") != null, "arena montada")
	var player := _scene.get_node("Charmander") as Node2D
	_check(player.global_position.distance_to((_battle.get("arena") as Node2D).get("center") + Vector2(0, 320)) < 1.0, "jogador no lado dele do campo")
	var map := _scene.get_node("ClearingMap")
	var veil: Vector3 = map.call("veil")
	_check(Vector2(veil.x, veil.y) == (_battle.get("arena") as Node2D).get("center") and is_equal_approx(veil.z, 416.0), "disco do mapa: %s" % veil)
	_check((_battle.get("arena") as Node).get("blocks").size() >= 10, "peças de pedra da arena: %d" % (_battle.get("arena") as Node).get("blocks").size())
	var intro: Variant = _battle.call("intro")
	_check(intro.get("_portrait") is Texture2D and (intro.get("_counters") as Array).size() == 5, "retrato e dica no cartão")
	var clock: Control = _scene.get_node("HUD").call("piece", "Clock")
	_scene.get_node("HUD").set("finale_up", true)
	clock.call("tick", 0.0)
	_check(str(clock.get("_limit_text")) == "BROCK", "placar na luta: %s" % str(clock.get("_limit_text")))


func _on_down(i: int) -> void:
	_down_seen.append(i)


func _member_checks(i: int) -> void:
	var m: Variant = _battle.get("gym").get("team")[i]
	var b: Variant = _battle.get("body")
	_check(b != null and int(b.get("dex")) == m.dex and _battle.get("index") == i, "Pokémon %d em campo: %s" % [i, b.get("dex") if b else -1])
	if b == null:
		return
	var hp: float = m.hp * float(root.get_node("RunConfig").call("boss_hp_mul")) * THREAT
	_check(is_equal_approx(float(b.get("max_hp")), hp), "vida de %s × dificuldade × ameaça: %s (esperado %s)" % [m.name, b.get("max_hp"), hp])
	_check(is_equal_approx(float(b.get("touch")), m.touch * float(root.get_node("RunConfig").call("boss_dmg_mul")) * THREAT), "toque de %s × ameaça: %s" % [m.name, b.get("touch")])
	_check(b.is_in_group("boss") and b.is_in_group("gym_member") and b.is_in_group("finale") == m.ace, "grupos de %s" % m.name)
	_check(is_equal_approx(float(b.get_node("Sprite").get("art_mul")), m.scale), "tamanho de %s" % m.name)
	_check(get_nodes_in_group("gym_member").size() == 1, "um Pokémon do líder por vez: %d" % get_nodes_in_group("gym_member").size())
	_check(int(_horde.get("count")) == 0, "horda nasceu durante a luta: %d" % int(_horde.get("count")))
	var brain: Node = b.get_node("Gym")
	_check(brain != null and is_equal_approx(float(brain.get("_dmg_k")), float(root.get_node("RunConfig").call("boss_dmg_mul")) * THREAT), "dano dos tiros × ameaça")


func _hud_checks(name: String, tag: String) -> void:
	var bosses: Control = _scene.get_node("HUD").call("piece", "Bosses")
	if bosses == null:
		return
	bosses.set("_poll", 0.0)
	bosses.call("tick", 0.3)
	_check((bosses.call("shown") as PackedStringArray).has(name), "quadro de chefe: %s" % [bosses.call("shown")])
	var views: Array = bosses.get("_views")
	_check(not views.is_empty() and str(views[0].tag) == tag, "selo do quadro: %s" % (views[0].tag if not views.is_empty() else ""))


func _arena_checks_before_rage() -> void:
	var mech: Variant = (_battle.get("arena") as Node).get("mechanic")
	_check(not bool(mech.get("raging")), "pedregulhos com fúria antes da hora")
	_hud_checks("KABUTOPS", "ÁS DE BROCK")


func _rage_checks() -> void:
	var brain: Variant = _battle.get("brain")
	_check(brain != null and bool(brain.get("angry")) and bool(_battle.get("raged")), "fúria do ás na metade da vida")
	_check(bool((_battle.get("arena") as Node).get("mechanic").get("raging")), "a arena devia acelerar com a fúria")
	var b: Variant = _battle.get("body")
	_check(is_equal_approx(float(b.get("speed")), float(brain.get("_base_speed")) * Gyms.rage_spd_k), "velocidade da fúria")
	var floor_mat := ((_battle.get("arena") as Node).get_node("Floor") as Polygon2D).material as ShaderMaterial
	_check(float(floor_mat.get_shader_parameter("rage")) > 0.0, "anel da arena em fúria")
	# Um pedregulho na cabeça do jogador.
	var player := _scene.get_node("Charmander") as Node2D
	_check((_battle.get("arena") as Node).get("mechanic").call("drop", player.global_position), "pedregulho forçado")


func _arena_checks() -> void:
	var mech: Variant = (_battle.get("arena") as Node).get("mechanic")
	_check(int(mech.get("dropped")) >= 8, "poucos pedregulhos: %d" % int(mech.get("dropped")))
	_check(int(mech.get("hits")) >= 1, "o pedregulho na cabeça não acertou")
	_check(int(mech.get("closes")) >= 2, "muros fecharam %d vezes" % int(mech.get("closes")))
	var a := ArenaGrid.group_closed("A")
	var b := ArenaGrid.group_closed("B")
	_check(not (a and b), "os dois muros fechados juntos")
	var player := _scene.get_node("Charmander") as Node2D
	_check(not ArenaGrid.blocks(player.global_position, 8.0), "jogador dentro de pedra")
	_check(not ArenaGrid.blocks((_battle.get("body") as Node2D).global_position, 8.0), "Kabutops dentro de pedra")
	# Um muro fechado para o tiro inimigo e o corpo; aberto, deixa passar.
	ArenaGrid.set_group("A", true)
	var map := _scene.get_node("ClearingMap")
	var c := ArenaGrid.center
	var gate_pt := c + Vector2(0, -6 * 32)
	_check(int(map.call("shot_block", gate_pt)) != 0 and bool(map.call("solid", gate_pt)), "muro fechado no mapa")
	var shots: EnemyShots = _horde.get("shots")
	var n0 := shots.count
	shots.add(gate_pt + Vector2(0, 40), Vector2(0, -1), 5.0, Color.WHITE, 0, -1)
	_check(shots.count == n0 + 1, "tiro de teste")
	ArenaGrid.set_group("A", false)
	_check(int(map.call("shot_block", gate_pt)) == 0 and not bool(map.call("solid", gate_pt)), "muro aberto no mapa")
	# Pilar fixo bloqueia sempre.
	var pillar := c + Vector2(-6 * 32 + 8, -6 * 32 + 8)
	_check(bool(map.call("solid", pillar)), "pilar sólido")
	var pushed: Vector2 = map.call("push_out", pillar, 12.0)
	_check(not ArenaGrid.blocks(pushed, 11.0), "push_out tira do pilar: %s -> %s (grade: %s, centro %s)" % [pillar, pushed, ArenaGrid.push(pillar, 12.0), c])
	var gate_block: ArenaBlock = null
	for blk in (_battle.get("arena") as Node).get("blocks"):
		if blk.gate:
			gate_block = blk
	_check(gate_block != null, "peça de muro")


func _win_checks() -> void:
	var payout: Dictionary = _run.get("_payout")
	var site: Dictionary = payout.get("site", {})
	_check(str(site.get("badge", "")) == "Insígnia da Rocha" and str(site.get("badge_type", "")) == "rock" and str(site.get("tm", "")) == "rock-tomb",
		"pagamento do ginásio: %s" % [site])
	var data: Dictionary = root.get_node("SaveGame").call("data")
	_check(Regions.has_badge(data, "kanto", "rock") and Regions.site_won(data, SITE) and KecleonShop.tm_count(data, "rock-tomb") == 1, "save sem a insígnia")
	var end_ui: Node = _scene.get_node("RunEnd")
	var text := str(end_ui.call("reward_text"))
	_check(text.contains("Insígnia da Rocha · +8% no dano de golpes de Pedra") and text.contains("Local vencido: Ginásio de Pewter"), "resumo: %s" % text)
	var icon_rows := 0
	for child in (end_ui.get("_badges") as Node).get_children():
		if child is HBoxContainer and (child as Node).get_child(0) is TextureRect:
			icon_rows += 1
	_check(icon_rows == 1, "desenho da insígnia no fim de run: %d" % icon_rows)


## Bônus de tipo da insígnia depois dos tetos: maestria de Pedra no máximo (×1,40) e trait de Pedra (+32%).
func _badge_stack_checks() -> void:
	var combat: Node = root.get_node("Combat")
	var rock := Mastery.type_index("rock")
	var none := (root.get_node("SaveGame").call("new_save") as Dictionary)
	Regions.begin_run(none)
	combat.set("_mul_frame", -1)
	var base_rock := float(combat.call("attack_mul", Stats.SPECIAL, "rock"))
	var base_fire := float(combat.call("attack_mul", Stats.SPECIAL, "fire"))
	Mastery.dmg_by[rock] = 1.40
	Traits.type_atk.resize(Mastery.TYPES.size())
	Traits.type_atk[rock] = 0.32
	Traits.has_type_atk = true
	var capped := float(combat.call("attack_mul", Stats.SPECIAL, "rock")) / base_rock
	Regions.begin_run(root.get_node("SaveGame").call("data"))
	var with_badge := float(combat.call("attack_mul", Stats.SPECIAL, "rock")) / base_rock
	var fire := float(combat.call("attack_mul", Stats.SPECIAL, "fire")) / base_fire
	_check(is_equal_approx(capped, 1.40 * 1.32), "tetos de maestria × trait: %s" % capped)
	_check(is_equal_approx(with_badge, capped * 1.08), "insígnia depois dos tetos: %s (antes %s)" % [with_badge, capped])
	_check(is_equal_approx(fire, 1.0), "a insígnia da Rocha mexeu no Fogo: %s" % fire)
	# Ataque máximo empilhado do plano de traits: maestria 1,40 × itens 1,6 × IV 1,31 × natureza 1,10 × trait 1,32.
	var stack := 1.40 * 1.6 * 1.31 * 1.10 * 1.32
	print("ataque empilhado no tipo: antes ×%.3f, com a insígnia ×%.3f (medido no attack_mul: ×%.4f -> ×%.4f)" % [stack, stack * with_badge / capped, capped, with_badge])
	Mastery.reset_run()
	Traits.has_type_atk = false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[run %d] %s" % [_scenario, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_gym_k3_run: OK")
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
