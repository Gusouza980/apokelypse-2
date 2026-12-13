extends SceneTree

## Liga de Kanto. Uma run só, transições simuladas em passos fixos, vinte Pokémon e um pagamento.
## Uso: tools/run_checks.sh elite_four

const SITE := "elite_four"
const TEAMS := [[87, 91, 80, 124, 131], [95, 107, 106, 95, 68], [94, 42, 93, 24, 94], [130, 148, 148, 142, 149]]
var _failed := false
var _run: Node
var _scene: Node
var _player: Node2D
var _cast: RunCast
var _data: Dictionary


func _initialize() -> void:
	_test.call_deferred()


func _check(value: bool, label: String) -> void:
	if not value:
		push_error("Elite 4: " + label)
		_failed = true


func _test() -> void:
	var save := root.get_node("SaveGame")
	save.call("use_memory_defaults")
	_data = save.call("data")
	root.get_node("Rng").set("fixed_seed", 1)
	var cfg := root.get_node("RunConfig")
	cfg.set("site", SITE)
	cfg.set("mode", "normal")
	cfg.set("threat", Regions.threat_of(SITE))
	_check(not Regions.is_open(_data, SITE), "fechada no começo")
	Regions.grant_badges_for_test(_data, "kanto", 8)
	_check(not Regions.is_open(_data, SITE), "ainda falta Mewtwo")
	Regions.record_win(_data, "cerulean_cave", "normal", 100)
	_check(Regions.is_open(_data, SITE) and Regions.region_done(_data, "kanto"), "abre após Mewtwo")
	var theme := SiteTheme.current()
	_check(theme.run_s == 720.0 and theme.final_ready() and Gyms.league.size() == 4, "12 min, quatro duelos")
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_run = _scene.get_node("RunDirector")
	_player = _scene.get_node("Charmander")
	_player.set("dev_god", true)
	_player.set_physics_process(false)
	_run.get_node("Rift").process_mode = Node.PROCESS_MODE_DISABLED
	_cast = RunCast.roll(root.get_node("Rng").get("spawn"), 1, "normal", Regions.threat_of(SITE), theme)
	_scene.get_node("Horda").call("set_cast", _cast)
	for stage in 4:
		await _chamber(stage)
		if _failed:
			quit(1)
			return
	_check(_run.get("state") == "over" and _run.get("won"), "vitória depois de Dragonite")
	for i in 72:
		await process_frame
	var receipt: Dictionary = _run.get("_payout")
	_check(receipt.has("site") and receipt.site.site == SITE and receipt.site.coins == 2500 and receipt.site.ticket10 == 2, "prêmio")
	_check(Regions.site_best(_data, SITE) == 1 and _data.regions.kanto.sites.elite_four.wins == 1, "uma vitória")
	var repeat := Regions.record_win(_data, SITE, "hard", 1234)
	_check(repeat.coins == 0 and repeat.ticket10 == 0 and not repeat.first, "prêmio único")
	_check(Regions.badge_count(_data, "kanto") == 8 and Regions.legend_capture_open(_data), "progresso preservado")
	_scene.queue_free()
	paused = false
	await process_frame
	if not _failed:
		print("check_elite_four: OK")
	quit(1 if _failed else 0)


func _chamber(stage: int) -> void:
	var g := Gyms.league[stage]
	_check(_run.get("league_stage") == stage and g.horde_s == 180.0, "câmara de " + g.leader)
	_check(not ArenaGrid.active and _run.get_node_or_null("Gym") == null, "arena anterior liberada")
	_check(not Regions.site_won(_data, SITE) and not _run.get("won"), "sem vitória antecipada")
	var hall := _run.get_node("LeagueHall")
	_check(hall.get("_stage") == stage and hall.is_physics_processing(), "evento da horda")
	var ground := _scene.get_node("ClearingMap/TerrainLayer") as Polygon2D
	_check(ground.material.get_shader_parameter("hall") == stage, "medalhão e piso da câmara")
	var hit: Vector2 = [Vector2.ZERO, Vector2(160,0), Vector2(190,0), Vector2(0,150)][stage]
	var safe: Vector2 = [Vector2(0,80), Vector2(80,0), Vector2.ZERO, Vector2(80,80)][stage]
	_check(hall.call("touches", hit, 190.0) and not hall.call("touches", safe, 190.0), "perigo e rota de fuga")
	hall.set("_clock", -0.01)
	hall.call("_physics_process", 1.0 / 60.0)
	_check(hall.get("_quad").visible and not hall.get("_hit"), "aviso antes do impacto")
	# O relógio de cada sala parte do zero e fica independente do tempo total da run.
	_run.set("league_elapsed", 0.0)
	_run.set("time", 950.0 + stage * 180.0)
	for wave in 3:
		_check(_run.get("league_wave") == wave, "onda %d" % wave)
		var rng: RandomNumberGenerator = root.get_node("Rng").get("spawn")
		for n in 32:
			var sid := _cast.pick(float(_run.get("time")), rng)
			_check(g.waves[wave].has(int(_cast.defs[sid].dex)), "espécie da onda")
		for tick in 3599:
			_run.call("_physics_process", 1.0 / 60.0)
		_check(_run.get("league_wave") == wave and _run.get_node_or_null("Gym") == null, "sem antecipar onda ou duelo")
		_run.call("_physics_process", 1.0 / 60.0)
	var battle := _run.get_node_or_null("Gym")
	_check(battle != null and paused and battle.get("gym") == g and ArenaGrid.active, "duelo aos 180 s")
	if battle == null:
		return
	_check(battle.get("arena").get("mechanic").get("_stage") == stage, "evento do duelo")
	_check(not hall.is_physics_processing() and not hall.get("_quad").visible, "aviso antigo cancelado")
	_check(battle.call("intro").get("_portrait") != null, "retrato do ás")
	battle.call("intro").call("skip")
	for i in 28:
		await process_frame
	for index in 5:
		battle.call("debug_next")
		await process_frame
		await process_frame
		var body: Node2D = battle.get("body")
		if body == null:
			_check(false, "Pokémon %d de %s ausente" % [index, g.leader])
			return
		_check(_scene.get_node("Horda").get("count") == 0, "sem horda durante o duelo")
		_check(body.get("dex") == TEAMS[stage][index] and body.get_meta("hud_marks").size() == 2, "espécie e três barras")
		_check(body.is_in_group("finale") == (index == 4 and stage == 3), "só o último ás encerra")
		var brain := body.get_node("Gym")
		var cfg := root.get_node("RunConfig")
		body.global_position = _player.global_position + Vector2(130, 0)
		brain.set("_rest", 0.0)
		await process_frame
		_check(brain.get("last_level") == Gyms.lvl_dmg.size(), "ataque no nível máximo (o último de gym_moves.json `levels`)")
		# Lorelei (E1), Bruno (E2) e Agatha (E3) têm kit fixo (plano 2026-12-12-elite-quatro-ataques): o nome do golpe aparece
		# sob a barra do chefe.
		_check(bool(brain.get("kit")) == (stage <= 2), "kit fixo só na Lorelei, no Bruno e na Agatha (por enquanto)")
		if stage <= 2:
			var hud := _scene.find_child("Bosses", true, false)
			var label := ""
			for k in 40: # a HUD relê a lista de chefes a cada POLL s
				await process_frame
				for v: Object in (hud.get("_views") as Array if hud != null else []):
					if bool(v.get("move_on")):
						label = str(v.get("move"))
				if label != "":
					break
			_check(label != "" and label == str(brain.get("move_label")).to_upper(), "nome do golpe sob a barra (%s)" % label)
		for bar in 3:
			body.set("hp", float(body.get("max_hp")) * (1.0 - float(bar) / 3.0) - 1.0)
			await process_frame
			var k := 1.0 + 0.08 * float(index * 3 + bar)
			_check(is_equal_approx(float(brain.get("_dmg_k")), float(cfg.call("boss_dmg_mul")) * float(cfg.get("threat")) * k), "dano por barra")
			_check(is_equal_approx(float(brain.get("_cd_k")), float(cfg.call("boss_cd_mul")) / k), "cadência por barra")
		body.set("hp", 1.0)
		body.call("hurt", 12.0, "check")
		# Sumido (Soco Sombrio, Lambida e Duplicata da Agatha, Cavar do Onix) não recebe dano: bate de novo quando volta.
		for i in 40:
			if float(body.get("hp")) <= 0.0:
				break
			await process_frame
			body.call("hurt", 12.0, "check")
		for i in 4:
			await process_frame
