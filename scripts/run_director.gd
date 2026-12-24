extends Node

## Relógio e estado da run Fácil. Continua a processar com a árvore pausada.

signal league_changed(stage: int, battle: bool)

var league_stage := -1
var league_wave := -1
var league_elapsed := 0.0 ## tempo de horda ou duelo na câmara atual, sem as pausas

var time: float = 0.0
var state: String = "playing"
var pending_levels: int = 0
var won: bool = false
var level: int = 1
var xp: float = 0.0
var xp_next: int = 62
var _offering := false
## Cartas de nível (plano cartas-de-nivel): trocas e vetos gastos, fichas de chefe, ids vetados e a escolha dupla.
var rerolls_used := 0
var bans_used := 0
var reroll_tok := 0
var ban_tok := 0
var banned: Dictionary = {}
var _second_due := false ## sorteada com a oferta: depois da 1ª carta vem uma 2ª oferta
var _second_pick := false ## a oferta à vista é a 2ª (não encadeia uma 3ª)
var _cine: Control
var _evo_job: Dictionary = {}
var kills := 0
var bosses := 0
## O pagamento do fim da run (SaveGame.record_run) acontece uma vez só.
var _paid := false
var _online: Node
var _payout: Dictionary = {}
var pickup_coins := 0
var _mark_done: Dictionary = {}
var _mark_cursor := 0.0
var _finale_spawned := false
## Tema do local (SiteTheme, plano kanto K2): a duração da run (`run_s`, 15:00 sem final próprio) e o final.
var theme: SiteTheme
var run_s := 900.0
var _mew: Control
var _banner_left := 0.0
## Menu de pausa (plano 2026-12-03-melhorias-visuais-da-run, item 4): abre e fecha em set_paused.
var _pause_menu: CanvasLayer

# Fácil: 35 * 900 * 0,75 = 23625. Normal 31500. Difícil 45675.

const _MARKS: Array[Dictionary] = [
	{"at": 240, "hp": 1400, "dmg": 34, "xp": 220, "shot": 34},
	{"at": 360, "hp": 3200, "dmg": 42, "xp": 420, "shot": 42},
	{"at": 540, "hp": 5600, "dmg": 48, "xp": 680, "shot": 48},
	{"at": 720, "hp": 9000, "dmg": 56, "xp": 1000, "shot": 56},
]
## Folga mínima entre o último chefe de marco e o fim do tempo (plano 2026-12-14-runs-10min-e-opacidade-zero): sem ela
## o chefe dos 9:00 cairia a 60 s do chefe final numa run de 10 min. Na de 10 min ele sai aos 8:00.
const _MARK_LEAD := 120

var _end_left := 0.0
var _end_shown := false
var found_keys: Array[String] = [] ## itens-chave achados nesta run (KeyItems.find)
var _hid_for_end := false ## hide_for_end já rodou (os autoloads voltam em _exit_tree)

const Offer := preload("res://scripts/level_offer.gd")
const PauseMenuScript := preload("res://scripts/pause_menu.gd")
const SecondWindScript := preload("res://scripts/second_wind.gd")
const MegaCineScene := preload("res://scenes/mega_cinematic.tscn")


func _ready() -> void:
	add_to_group("run")
	process_mode = Node.PROCESS_MODE_ALWAYS
	Rng.begin_run()
	_report_presence(true)
	theme = SiteTheme.current()
	run_s = theme.run_s
	_online = get_node("/root/SaveGame").get("sync")
	if _online:
		var config: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/online_economy.json"))
		var settings := get_node("/root/RunConfig")
		_online.enqueue({"kind":"start","dex":settings.dex,"site":settings.site,"mode":settings.mode})
		var checkpoint := Timer.new()
		checkpoint.ignore_time_scale = true
		checkpoint.wait_time = float(config.checkpoint_seconds)
		checkpoint.timeout.connect(_checkpoint)
		add_child(checkpoint)
		checkpoint.start()
	Obstacles.clear() # sobrou algo de uma run anterior? (os dois campos abaixo registram os seus)
	ArenaGrid.close() # e a arena de um ginásio anterior (estado estático)
	ChestField.spawn.call_deferred(get_parent())
	SpecialField.spawn.call_deferred(get_parent())
	DamageMeter.reset()
	var journal := get_node_or_null("/root/Journal")
	if journal:
		journal.call("begin_run")
	if OS.is_debug_build():
		var panel := CanvasLayer.new()
		panel.name = "DevPanel"
		panel.set_script(preload("res://scripts/dev_panel.gd"))
		add_child(panel)
	var layer := CanvasLayer.new()
	layer.name = "EvolveCine"
	layer.layer = 45
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	_cine = Control.new()
	_cine.set_script(preload("res://scripts/evolve_cine.gd"))
	_cine.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(_cine)
	_cine.finished.connect(_on_evo_cine)
	var mew_layer := CanvasLayer.new()
	mew_layer.name = "MewtwoCine"
	mew_layer.layer = 40
	mew_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(mew_layer)
	_mew = Control.new()
	_mew.name = "MewtwoIntro"
	_mew.set_script(preload("res://scripts/mewtwo_intro.gd"))
	_mew.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mew_layer.add_child(_mew)
	_mew.finished.connect(_on_mewtwo_cine)
	add_child(MegaCineScene.instantiate())
	var rift := Node.new()
	rift.name = "Rift"
	rift.set_script(preload("res://scripts/rift_system.gd"))
	add_child(rift)
	var weather := WeatherRun.new()
	weather.name = "Weather"
	add_child(weather)
	var elites := EliteRun.new()
	elites.name = "Elite"
	add_child(elites)
	# Evento próprio do local (Colmeia da Floresta K2; Dança da Lua, Assalto e Marowak fantasma da K6).
	var ev := SiteEvent.make(theme.event_id)
	if ev != null:
		add_child(ev)
	KeySpot.place(get_parent(), theme.site) # item-chave enterrado neste local (Dentes de Ouro, na Floresta)
	TideWhirl.place(get_parent(), theme.site) # item-chave no redemoinho (Carta das Marés, em Cerulean)
	# Meowth ladrão e emboscadas da Equipe Rocket (blocos `thief` e `ambush` do tema; plano kanto, K6).
	if not theme.thief_cfg.is_empty():
		var thief := ThiefSchedule.new()
		thief.name = "Thief"
		add_child(thief)
	if not theme.ambush_cfg.is_empty():
		var ambush := RocketAmbush.new()
		ambush.name = "Ambush"
		add_child(ambush)
	if theme.finale == SiteTheme.FINALE_LEAGUE:
		var halls := preload("res://scripts/arena_league.gd").new()
		halls.name = "LeagueHall"
		add_child(halls)
		halls.watch(self)
		_start_chamber()
	_pause_menu = CanvasLayer.new()
	_pause_menu.name = "PauseMenu"
	_pause_menu.set_script(PauseMenuScript)
	add_child(_pause_menu)


func _checkpoint() -> void:
	if state != "over" and is_instance_valid(_online):
		_online.enqueue({"kind":"tick","seconds":int(time),"kills":kills,"bosses":bosses})


func _start_chamber() -> void:
	league_stage += 1
	league_elapsed = 0.0
	_finale_spawned = false
	_league_wave(0)
	league_changed.emit(league_stage, false)


func _league_wave(index: int) -> void:
	league_wave = index
	var horde := get_parent().get_node_or_null("Horda") as HordeSystem
	if horde != null and horde.run_cast != null:
		horde.run_cast.set_league_wave(league_stage, index)
	var g := Gyms.league[league_stage]
	var line := "%s · Onda %d/%d" % [g.leader, index + 1, g.waves.size()]
	if index == 0 and league_stage > 0:
		line = "Vitória sobre %s!  %s" % [Gyms.league[league_stage - 1].leader, line]
	announce(line, 3.0, "tide")


## O relógio da partida continua durante os duelos. Só o da câmara decide quando mudar de onda.
func _physics_process(delta: float) -> void:
	if league_stage < 0 or state != "playing" or get_tree().paused:
		return
	var rift := get_node_or_null("Rift")
	if rift != null and rift.call("busy"):
		return
	league_elapsed += delta
	if _finale_spawned:
		return
	var g := Gyms.league[league_stage]
	if league_elapsed + 0.00001 >= g.horde_s:
		_begin_gym()
	elif league_elapsed + 0.00001 >= float(league_wave + 1) * g.horde_s / float(g.waves.size()):
		_league_wave(league_wave + 1)


func _process(delta: float) -> void:
	if state == "over":
		if _end_shown:
			return
		_end_left -= delta
		if _end_left <= 0.0:
			_end_shown = true
			_show_end()
		return
	if state == "evolve" or state == "mewtwo" or state == "gym":
		return
	if state == "playing":
		time += delta
		var rift := get_node_or_null("Rift")
		var held := rift != null and rift.has_method("busy") and bool(rift.call("busy"))
		if not held and league_stage < 0:
			_cross_marks(_mark_cursor, time)
			_mark_cursor = time
		if _banner_left > 0.0:
			_banner_left -= delta
			if _banner_left <= 0.0:
				_banner("")
		if league_stage < 0 and time >= run_s:
			_begin_finale()


func _cross_marks(prev: float, now: float) -> void:
	if league_stage >= 0:
		return
	for slot in _MARKS:
		var key := int(slot["at"])
		# Marco no fim da run ou depois dele não sai (web enemies.js rollRun: slot.at >= finaleAt).
		if float(key) >= run_s:
			continue
		var at := mark_at(key)
		if _mark_done.has(key) or prev >= at or now < at:
			continue
		_mark_done[key] = true
		_spawn_milestone(slot)


## Segundo em que o marco `key` (o `at` de _MARKS) sai nesta run.
func mark_at(key: int) -> float:
	return minf(float(key), run_s - float(_MARK_LEAD))


func _spawn_milestone(slot: Dictionary) -> void:
	var host: Node = get_tree().get_first_node_in_group("world")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if host == null or player == null:
		return
	var text := FileAccess.get_file_as_string("res://data/wild_easy.json")
	var cast: Variant = JSON.parse_string(text)
	var info: Dictionary = {}
	if cast is Array:
		for item in cast:
			if item is Dictionary and int(item.get("dex", 0)) == 25:
				info = (item as Dictionary).duplicate(true)
	info["name"] = "Chefe"
	var cfg: Node = get_node_or_null("/root/RunConfig")
	var diff: Difficulty = cfg.get("diff") if cfg else Difficulty.of("easy")
	var tough := diff.boss_milestones
	var dmg_k := diff.boss_dmg if tough else 1.0
	info["hp"] = int(round(float(slot["hp"]) * (diff.boss_hp if tough else 1.0)))
	info["spd"] = 66
	info["dmg"] = int(round(float(slot["dmg"]) * dmg_k))
	info["xp"] = int(slot["xp"])
	var body := Node2D.new()
	body.set_script(load("res://scripts/wild_enemy.gd"))
	host.add_child(body)
	body.global_position = player.global_position + Vector2(180, 0)
	body.setup(info)
	if tough:
		body.speed = 66.0 * diff.boss_spd # no lugar do × velocidade dos selvagens do setup
	body.add_to_group("boss")
	body.add_to_group("milestone")
	Sfx.ui(Sfx.BOSS)
	var brain := Node.new()
	brain.set_script(load("res://scripts/milestone_boss.gd"))
	body.add_child(brain)
	brain.setup(float(slot["shot"]) * dmg_k, diff.boss_cd if tough else 1.0)


## Segundo do próximo chefe (marco ainda não saído ou o final), para quem não quer atropelar a luta (Colmeia).
func next_boss_at(t: float) -> float:
	if league_stage >= 0:
		return t + maxf(0.0, Gyms.league[league_stage].horde_s - league_elapsed)
	var best := run_s
	for slot in _MARKS:
		var at := mark_at(int(slot["at"]))
		if at > t and at < best and not _mark_done.has(int(slot["at"])):
			best = at
	return best


## Fim do tempo do local: a luta do líder (ginásio com luta nos dados), o final próprio do tema (Floresta: Beedrill-rei)
## ou o Mewtwo de sempre.
func _begin_finale() -> void:
	if league_stage >= 0 or (theme != null and theme.arena_finale()):
		_begin_gym()
	elif theme != null and theme.own_finale():
		_begin_own_finale()
	else:
		_begin_mewtwo()


## Luta do líder do ginásio (plano kanto, K3): GymBattle (filho "Gym") monta a arena, mostra o cartão e solta a equipe.
func _begin_gym() -> void:
	if _finale_spawned or state == "over" or state == "evolve":
		return
	var rift := get_node_or_null("Rift")
	if rift and rift.has_method("busy") and bool(rift.call("busy")):
		return
	if rift and rift.has_method("dismiss"):
		rift.call("dismiss")
	_finale_spawned = true
	var ui := _level_ui()
	_offering = false
	if ui and ui.has_method("close_cards"):
		ui.close_cards()
	var battle := GymBattle.new()
	battle.name = "Gym"
	add_child(battle)
	if not battle.begin(theme.site, league_stage):
		battle.queue_free()
		_finale_spawned = false
		if league_stage < 0:
			_begin_mewtwo()
	elif league_stage >= 0:
		league_elapsed = 0.0
		battle.chamber_cleared.connect(_start_chamber, CONNECT_ONE_SHOT)
		league_changed.emit(league_stage, true)


## A luta do líder em curso (null fora do ginásio).
func gym_battle() -> GymBattle:
	return get_node_or_null("Gym") as GymBattle


## Final próprio do local (sem cinemática): o rei com séquito do tema (cérebro HiveKing): Beedrill-rei da Floresta (K2),
## Clefable do Monte Lua, Weezing do Esconderijo Rocket e Gengar da Torre (K6).
func _begin_own_finale() -> void:
	if _finale_spawned or state == "over" or state == "evolve":
		return
	var rift := get_node_or_null("Rift")
	if rift and rift.has_method("busy") and bool(rift.call("busy")):
		return
	if rift and rift.has_method("dismiss"):
		rift.call("dismiss")
	var host: Node = get_tree().get_first_node_in_group("world")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var horde := get_parent().get_node_or_null("Horda") as HordeSystem if get_parent() else null
	if host == null or player == null or horde == null or horde.run_cast == null:
		return
	_finale_spawned = true
	var cfg := theme.finale_cfg
	var cast := horde.run_cast
	var info: Dictionary = ShinyWild.def_of(cast, int(cfg["dex"]), cast.swarm_sid).duplicate()
	var dex := int(cfg["dex"])
	if int(info.get("dex", dex)) != dex:
		# Séquito de outra espécie (K6: Clefable com Clefairy, Weezing com Koffing, Gengar com Gastly): o corpo é o do chefe.
		var bk := SiteEvent.book(dex)
		info["dex"] = dex
		info["idle"] = bk.get("Idle", {})
		info["walk"] = bk.get("Walk", {})
		info["hovers"] = SiteEvent.hovers(dex)
	info["name"] = str(cfg["name"])
	info["hp"] = float(cfg["hp"]) * _cfg_num("boss_hp_mul", 0.75)
	info["spd"] = float(cfg["spd"]) * _cfg_num("boss_spd_mul", 0.88)
	info["dmg"] = float(cfg["touch"]) * _cfg_num("boss_dmg_mul", 0.80)
	info["xp"] = 0
	var body := Node2D.new()
	body.set_script(load("res://scripts/wild_enemy.gd"))
	host.add_child(body)
	var at := player.global_position + Vector2(220, 0)
	var map := get_tree().get_first_node_in_group("clearing_map")
	for _i in 8:
		if map == null or not bool(map.call("solid", at)):
			break
		at += Vector2(32, 0)
	body.global_position = at
	body.setup(info)
	body.add_to_group("boss")
	body.add_to_group("finale")
	HiveEvent.dress(body, float(cfg["scale"]), float(cfg["radius_k"]))
	Sfx.ui(Sfx.BOSS)
	var brain := HiveKing.new()
	brain.name = "Hive"
	body.add_child(brain)
	var sting: Dictionary = cfg["sting"]
	brain.setup(theme.hive_cfg(), cfg, cast.swarm_sid, cast.hp_mul(time), cast.dmg_mul(time), cast.spd_mul(time),
		float(sting["dmg"]) * _cfg_num("boss_dmg_mul", 0.80), 0.0, _cfg_num("boss_cd_mul", 1.20))
	_banner(str(cfg["banner"]), "boss")
	_banner_left = 3.0


func _begin_mewtwo() -> void:
	if _finale_spawned or state == "over" or state == "mewtwo" or state == "evolve":
		return
	var rift := get_node_or_null("Rift")
	if rift and rift.has_method("busy") and bool(rift.call("busy")):
		return
	if rift and rift.has_method("dismiss"):
		rift.call("dismiss")
	_finale_spawned = true
	var ui := _level_ui()
	_offering = false
	if ui and ui.has_method("close_cards"):
		ui.close_cards()
	state = "mewtwo"
	get_tree().paused = true
	if _mew and _mew.has_method("play"):
		_mew.call("play")
		return
	state = "playing"
	get_tree().paused = false
	_spawn_mewtwo(false)


func _on_mewtwo_cine() -> void:
	get_tree().paused = false
	state = "playing"
	_spawn_mewtwo(true)


func _spawn_mewtwo(from_cine: bool = false) -> void:
	var host: Node = get_tree().get_first_node_in_group("world")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if host == null or player == null:
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo_sheets.json"))
	var book: Dictionary = {}
	if parsed is Dictionary and (parsed as Dictionary).has("150"):
		book = (parsed as Dictionary)["150"]
	var info := {
		"dex": 150,
		"name": "Mewtwo",
		"hp": _finale_hp(),
		"spd": 96,
		"dmg": 14.4,
		"xp": 0,
		"idle": book.get("Idle", {}),
		"walk": book.get("Walk", {}),
	}
	var body := Node2D.new()
	body.set_script(load("res://scripts/wild_enemy.gd"))
	host.add_child(body)
	var at := player.global_position + Vector2(200, 0)
	if from_cine:
		var lab := get_parent().get_node_or_null("LabArena") if get_parent() else null
		at = (lab as Node2D).global_position if lab is Node2D else player.global_position + Vector2(0, -210)
	else:
		var map := get_tree().get_first_node_in_group("clearing_map")
		for _i in 8:
			if map == null or not map.has_method("solid") or not bool(map.call("solid", at)):
				break
			at += Vector2(32, 0)
	body.global_position = at
	body.setup(info)
	body.speed = 96.0 * _cfg_num("boss_spd_mul", 0.88)
	body.touch = 18.0 * _cfg_num("boss_dmg_mul", 0.80) * _threat()
	body.xp_value = 0
	var sprite: Node = body.get_node_or_null("Sprite")
	if sprite and sprite.has_method("use_line"):
		sprite.call("use_line", 150, book)
	body.add_to_group("boss")
	body.add_to_group("finale")
	Sfx.ui(Sfx.BOSS)
	var brain := Node.new()
	brain.set_script(load("res://scripts/legend_brain.gd"))
	body.add_child(brain)
	# Ataques do Mewtwo (plano ataques-dos-lendarios, L5): 3/7/10 por fase de vida; a pausa segue a dificuldade.
	brain.set("pace", _cfg_num("boss_cd_mul", 1.20) / 1.20)
	brain.call("setup", 2.2 * _cfg_num("boss_cd_mul", 1.20), 14.0 * _cfg_num("boss_dmg_mul", 0.80) * _threat(), 150, Color("c9a0ff"), int(body.get("side")))
	body.call("start_orbit", brain.get("orbit_radius"))
	_banner("Mewtwo despertou" if from_cine else "Mewtwo apareceu!", "boss")
	# A faixa sai antes do primeiro aviso do leque.
	_banner_left = 0.95


## Vida do Mewtwo (RunConfig.finale_hp: 35 × 900 × dificuldade × ameaça do local; o Fácil sem o RunConfig).
func _finale_hp() -> int:
	return int(_cfg_num("finale_hp", 35.0 * 900.0 * 0.75))


## Ameaça do local da run (RunConfig.threat; 1 sem local). Multiplica vida, toque e tiro do Mewtwo (pergunta da K1 fechada na K7).
func _threat() -> float:
	var cfg := get_tree().root.get_node_or_null("RunConfig") if is_inside_tree() else null
	return float(cfg.get("threat")) if cfg != null else 1.0


func _cfg_num(method: String, fallback: float) -> float:
	var cfg := get_tree().root.get_node_or_null("RunConfig") if is_inside_tree() else null
	if cfg and cfg.has_method(method):
		return float(cfg.call(method))
	return fallback


## Aviso curto no topo da tela (a maré de Pokémon, a fenda): some depois de `secs`. `tone` escolhe as cores
## da plaquinha na HUD ("", "tide", "boss", "rift"; hud_banner.gd).
func announce(text: String, secs: float, tone := "") -> void:
	_banner(text, tone)
	_banner_left = secs


func _banner(text: String, tone := "") -> void:
	var hud := get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud and hud.has_method("show_banner"):
		hud.call("show_banner", text, tone)


func note_kill(big := false, dex := 0) -> void:
	kills += 1
	Combat.note_held_kill(big)
	Combat.note_mega_kill(dex, big)


## Chefe derrotado (grupo "boss": marco, Mewtwo, lendário da fenda), como pl.bosses no web
## (js/entities/enemy.js:1491). Entra no pagamento do fim da run.
func note_boss() -> void:
	bosses += 1


func debug_open_rift() -> void:
	var rift := get_node_or_null("Rift")
	if rift and rift.has_method("debug_open"):
		rift.call("debug_open")


## Painel DEV: fenda do Mew colada no jogador (a entrada "O Jogo da Imitação" começa em seguida).
func debug_mew_rift() -> void:
	var rift := get_node_or_null("Rift")
	if state == "playing" and rift and rift.has_method("debug_force"):
		rift.call("debug_force", 151)


## Painel DEV: fenda do Moltres colada no jogador (a entrada "A Última Volta da Chama" começa em
## seguida; plano 2026-12-04-moltres-ultima-volta-da-chama).
func debug_moltres_rift() -> void:
	var rift := get_node_or_null("Rift")
	if state == "playing" and rift and rift.has_method("debug_force"):
		rift.call("debug_force", 146)


## Painel DEV: fenda do Articuno colada no jogador (a entrada "O Gelo que Respira" começa em
## seguida; plano 2026-12-11-articuno-pixel-art).
func debug_articuno_rift() -> void:
	var rift := get_node_or_null("Rift")
	if state == "playing" and rift and rift.has_method("debug_force"):
		rift.call("debug_force", 144)


## Painel DEV: fenda do Zapdos colada no jogador (a entrada "A Carga do Raio" começa em seguida;
## plano 2026-12-11-correcoes-2, item 4).
func debug_zapdos_rift() -> void:
	var rift := get_node_or_null("Rift")
	if state == "playing" and rift and rift.has_method("debug_force"):
		rift.call("debug_force", 145)


func player_fell() -> void:
	if state == "over":
		return
	var rift := get_node_or_null("Rift")
	if rift and rift.has_method("busy") and bool(rift.call("busy")):
		return
	# Segundo Fôlego (4 insígnias; plano kanto, K4): uma vez por run, a queda vira um levantar com onda de choque.
	var wind := Regions.take_second_wind()
	if wind != null:
		_second_wind(wind)
		return
	won = false
	state = "over"
	Sfx.ui(Sfx.GAMEOVER)
	get_tree().paused = true
	_end_left = 1.3
	_end_shown = false


## Levanta o jogador caído (SecondWind: vida, carência e a onda) e avisa na faixa da HUD.
func _second_wind(wind: Regions.BadgeSet) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null:
		return
	var node := SecondWindScript.new()
	node.name = "SecondWind"
	node.process_mode = Node.PROCESS_MODE_PAUSABLE # o diretor roda sempre; a onda para com a pausa
	add_child(node)
	node.call("begin", player, wind)
	announce("%s!\nVocê levantou com %d%% da vida." % [wind.name, roundi(wind.revive_hp * 100.0)], 2.6)


## Abandonar pelo menu de pausa: conta como derrota (web: quitRun -> endRun(false)). Paga a run, grava os recordes e as
## missões, e mostra o resumo, de onde o jogador volta ao acampamento.
func abandon() -> void:
	if state != "paused":
		return
	won = false
	state = "over"
	Sfx.ui(Sfx.BACK)
	_end_left = 0.0
	_end_shown = false
	if _pause_menu:
		_pause_menu.call("close")


func win() -> void:
	if state == "over":
		return
	won = true
	state = "over"
	Sfx.ui(Sfx.LEGEND)
	get_tree().paused = true
	_end_left = 1.05
	_end_shown = false


## `same`: recomeça já na clareira com o mesmo Pokémon e a mesma dificuldade (RunConfig fica como
## está); senão, volta ao acampamento (título). Plano hud-fim-de-run, T1.
func play_again(same := false) -> void:
	get_tree().paused = false
	if same:
		RunLoader.start(get_tree())
	else:
		get_tree().change_scene_to_file("res://scenes/title.tscn")


## Fim de run (RunEnd.show_result): só o resumo fica na tela. Somem as peças da HUD e a HUD da fenda, o painel
## DEV, os avisos do diário (guardados), o contador de FPS, os marcadores em campo (companheiros, atordoado) e os
## números de dano. O resumo só fecha trocando de cena (play_again, também o "jogar de novo", que recarrega a
## clareira): a cena nova nasce com a HUD visível, e os autoloads (diário, FPS) voltam em _exit_tree.
func hide_for_end() -> void:
	var hud := get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud and hud.has_method("hide_for_end"):
		hud.call("hide_for_end")
	var dev := get_node_or_null("DevPanel") as CanvasLayer
	if dev:
		dev.visible = false
	var rift_hud := get_node_or_null("Rift/RiftHud") as CanvasLayer
	if rift_hud:
		rift_hud.visible = false
	get_tree().call_group("field_marker", "hide_for_end")
	DamageNumbers.hide_all()
	_hold_overlays(true)
	_hid_for_end = true


func _hold_overlays(on: bool) -> void:
	var journal := get_node_or_null("/root/Journal")
	if journal and journal.has_method("hold_toasts"):
		journal.call("hold_toasts", on)
	var settings := get_node_or_null("/root/GameSettings")
	if settings and settings.has_method("hold_fps"):
		settings.call("hold_fps", on)


func _exit_tree() -> void:
	_report_presence(false)
	if _hid_for_end:
		_hid_for_end = false
		_hold_overlays(false)


## Presença para os amigos (plano 2026-12-13-online-friends): só no início e no fim da partida.
func _report_presence(playing: bool) -> void:
	var social := get_node_or_null("/root/OnlineSocial")
	if social:
		var cfg := get_node_or_null("/root/RunConfig")
		social.call("set_run", playing, int(cfg.dex) if cfg else 4)


func _show_end() -> void:
	if not _paid:
		_paid = true
		# Vitória sobe o teto de melhorias da linha (upgrades.js recordWin) antes de gravar.
		var raised := false
		var up := get_node_or_null("/root/Upgrades")
		var cfg := get_node_or_null("/root/RunConfig")
		if won and up and cfg:
			raised = bool(up.call("record_win", int(cfg.dex), str(cfg.mode)))
		var save := get_node_or_null("/root/SaveGame")
		if save:
			# Maestria (mastery.js endRun): os abates entram na linha do Pokémon antes do record_run, que grava.
			var mastery := Mastery.end_run(int(cfg.dex), kills) if cfg else {}
			# Local do mapa regional (plano kanto, K1): a vitória grava o local e, no ginásio, a insígnia; a derrota não
			# dá nada. Antes do record_run, que grava o arquivo.
			var site := {}
			if won and cfg and str(cfg.site) != "":
				site = Regions.record_win(save.call("data"), str(cfg.site), str(cfg.mode), int(Time.get_unix_time_from_system() * 1000.0))
			# Dificuldade (data/difficulty.json reward; plano dificuldades): × moedas, tickets por sobreviver e o ticket ×10
			# da vitória (o commit do record_run grava o contador do RunConfig).
			if cfg:
				KeyItems.note_run(save.call("data"), str(cfg.site), time)
			var diff: Difficulty = cfg.diff if cfg else Difficulty.of("easy")
			var win_t10 := diff.win_ticket10 if won and cfg else 0
			if win_t10 > 0:
				cfg.tickets_ten += win_t10
			_payout = save.call("record_run", time, level, kills, bosses, pickup_coins, _ally_coin_mul(), diff.coins, diff.run_tickets)
			_payout["mode_t10"] = win_t10
			if won and _online == null:
				var chest_rng := RandomNumberGenerator.new()
				chest_rng.randomize()
				var chest_mode := str(cfg.mode) if cfg else "easy"
				var tcg_chest := TcgCollection.roll_victory_chest(save.call("data"), chest_mode, chest_rng)
				if not tcg_chest.is_empty():
					var bonus_coins := int(tcg_chest.get("total_bonus_coins", 0))
					if bonus_coins > 0:
						save.call("add_coins", bonus_coins)
					save.call("commit", "tcg_chest")
					_payout["total_coins"] = int(save.call("coins"))
					_payout["tcg_chest"] = tcg_chest
			if not site.is_empty():
				_payout["site"] = site
			for id: String in site.get("keys", []): # as penas das aves: a vitória as entrega
				found_keys.append(id)
			if not found_keys.is_empty():
				_payout["key_items"] = found_keys
			if not mastery.is_empty():
				_payout["mastery"] = mastery
			if raised:
				_payout["cap"] = int(up.call("cap_of", int(cfg.dex)))
			# Vitória no local final da região (Caverna Cerúlea, plano kanto K7; no web, tiers.js onWin no Difícil): captura
			# do Mewtwo em qualquer dificuldade, depois do record_win, que concluiu a região e liberou a captura.
			if won and cfg and _final_site(str(cfg.site)):
				LegendCapture.final_win(get_tree())
			elif won and cfg and LegendCapture.site_boss(str(cfg.site)) > 0:
				LegendCapture.site_win(get_tree(), str(cfg.site))
				if not LegendCapture.unlocked(get_tree()):
					_payout["capture_locked"] = str(Stats.mon_of(LegendCapture.site_boss(str(cfg.site))).get("name", ""))
			# Companheiros e lendários capturados (vitória, derrota ou abandono): a forma inicial vai para o jogador (T6).
			var team := AllyTeam.of(get_tree())
			if team != null and not team.caught.is_empty():
				_payout["allies"] = team.settle()
		# Missões e conquistas do fim da run (progress.js 'runEnd'), depois do pagamento.
		var journal := get_node_or_null("/root/Journal")
		if journal and cfg:
			var kinds: Vector2i = journal.call("dex_types", int(cfg.dex))
			var names: Array = []
			for k in [kinds.x, kinds.y]:
				if k >= 0:
					names.append((journal.get("types") as Array)[k])
			journal.call("run_end", time, level, int(_payout.get("coins", 0)), names)
		if is_instance_valid(_online):
			var caught: Array[Dictionary] = []
			for ally: Dictionary in _payout.get("allies", []):
				caught.append({"dex":ally.dex,"iv":Array(ally.iv)})
			var extra := float(up.get("run_held_coin")) * Traits.coin * _ally_coin_mul()
			var response: Dictionary = await _online.transact({"kind":"finish","seconds":int(time),
				"kills":kills,"bosses":bosses,"pickup":pickup_coins,"extra":extra,"won":won,
				"level":level,"earned":_payout.coins,"caught":caught})
			if response.has("chest"):
				_payout["tcg_chest"] = response.chest
				_payout["total_coins"] = int(save.call("coins"))
	var ui := get_parent().get_node_or_null("RunEnd") if get_parent() else null
	if ui and ui.has_method("show_result"):
		ui.call("show_result", won, _clock(), level, kills, _payout)


## O local é o final de uma região (Caverna Cerúlea).
func _final_site(site_id: String) -> bool:
	var s := Regions.site(site_id) if site_id != "" else null
	return s != null and s.kind == Regions.KIND_FINAL


func _clock() -> String:
	var secs := int(floor(time))
	var mins := int(secs / 60)
	return "%d:%02d" % [mins, secs % 60]


func playing() -> bool:
	return state == "playing"


## Pausa com o menu de pausa. Só abre com a partida correndo e a árvore solta: nunca sobre as cartas de nível,
## a evolução, o fim da run, as cinemáticas, o loading nem a viagem da fenda (que pausa a árvore sozinha).
func set_paused(on: bool) -> void:
	if on:
		if state != "playing" or get_tree().paused:
			return
		state = "paused"
		get_tree().paused = true
		Sfx.ui(Sfx.PAUSE)
		if _pause_menu:
			_pause_menu.call("open")
		return
	if state != "paused":
		return
	state = "playing"
	get_tree().paused = false
	Sfx.ui(Sfx.PAUSE)
	if _pause_menu:
		_pause_menu.call("close")


## A cinemática da mega (mega_cinematic.gd, plano 2026-12-08-megaevolucao M3) começa: árvore pausada, state "mega".
func begin_mega() -> bool:
	if state != "playing" or get_tree().paused:
		return false
	state = "mega"
	get_tree().paused = true
	return true


func end_mega() -> void:
	if state != "mega":
		return
	state = "playing"
	get_tree().paused = false


## A cena da Pokébola abre: o jogo para e o menu de pausa não abre (state "capture").
func begin_capture() -> void:
	if state != "playing":
		return
	state = "capture"
	Sfx.ui(Sfx.BALL)
	get_tree().paused = true


func end_capture() -> void:
	if state != "capture":
		return
	state = "playing"
	get_tree().paused = false


func request_level_up() -> void:
	if _offering or pending_levels <= 0 or _player_down():
		return
	pending_levels -= 1
	state = "levelup"
	Sfx.ui(Sfx.LEVELUP)
	get_tree().paused = true
	_offering = true
	var player := get_tree().get_first_node_in_group("player")
	var bag: Node = player.get_node("MoveBag") if player else null
	_second_pick = false
	var cards: Array = _roll_cards(true)
	var ui := _level_ui()
	if ui:
		ui.open_cards(level, cards)


## Sorteia as cartas da oferta: 3 (ou 4 com a Oferta extra) e, se `may_double`, a chance da escolha dupla.
## Só consome o stream quando a chance é maior que zero (sem melhoria, o sorteio é o de antes).
func _roll_cards(may_double: bool) -> Array:
	_second_due = false
	var player := get_tree().get_first_node_in_group("player")
	var bag: Node = player.get_node_or_null("MoveBag") if player else null
	if bag == null:
		return []
	var p: RefCounted = player.get("perks")
	var count := 3
	if p != null and float(p.get("cards4")) > 0.0 and Rng.offer.randf() < float(p.get("cards4")):
		count = 4
	var cards: Array = Offer.build(bag, player.get("stat_stacks"), player.get("stat_order"), count, banned, (int(p.get("luck")) if p != null else 0) + Upgrades.run_held_luck)
	var chance := double_chance()
	if may_double and chance > 0.0 and cards.size() >= 2:
		_second_due = Rng.offer.randf() < chance
	return cards


## Chance de escolher duas cartas: Escolha dupla da Tenda + Vínculo Duplo dos companheiros.
func double_chance() -> float:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return 0.0
	var p: RefCounted = player.get("perks")
	var b: RefCounted = player.get("bonus")
	var total := 0.0
	if p != null:
		total += float(p.get("double_pick"))
	if b != null:
		total += float(b.get("double_pick"))
	total += Traits.double_pick # Emblema Duplo (traits.js apply: Trainer.run.double)
	return clampf(total, 0.0, 1.0)


## Trocas: 1 grátis por run + Tenda + fichas, menos as usadas (run-ui.js rerollsLeft).
func rerolls_left() -> int:
	var player := get_tree().get_first_node_in_group("player")
	var p: RefCounted = player.get("perks") if player else null
	var extra := int(p.get("rerolls")) if p != null else 0
	return maxi(0, 1 + extra + reroll_tok - rerolls_used)


## Vetos: Tenda + fichas, menos os usados; não há veto grátis (run-ui.js bansLeft).
func bans_left() -> int:
	var player := get_tree().get_first_node_in_group("player")
	var p: RefCounted = player.get("perks") if player else null
	var extra := int(p.get("bans")) if p != null else 0
	return maxi(0, extra + ban_tok - bans_used)


## Refaz as cartas gastando uma troca; devolve [] sem trocas. A escolha dupla é sorteada de novo (menos na 2ª oferta).
func reroll_cards() -> Array:
	if rerolls_left() <= 0 or not _offering:
		return []
	rerolls_used += 1
	return _roll_cards(not _second_pick)


## Veta a carta `index` de `cards` (gasta um veto): sai da oferta e, se for golpe, potenciador ou evolução,
## não volta na run. Devolve as cartas que sobram; com uma carta só (ou sem vetos) não faz nada.
func ban_card(cards: Array, index: int) -> Array:
	if bans_left() <= 0 or cards.size() <= 1 or index < 0 or index >= cards.size() or not _offering:
		return cards
	bans_used += 1
	var card: Dictionary = cards[index]
	if str(card.get("kind", "")) in ["new", "up", "evo"]:
		banned[str(card.get("id", ""))] = true
	var left: Array = cards.duplicate()
	left.remove_at(index)
	if _second_due and left.size() < 2:
		_second_due = false
	return left


func needs_second() -> bool:
	return _second_due and _offering


## Chamado depois da 1ª carta aplicada: devolve a 2ª oferta (nova, sem sortear outra escolha dupla) ou [].
func begin_second() -> Array:
	if not needs_second():
		return []
	_second_due = false
	_second_pick = true
	return _roll_cards(false)


## Pular a carta (run-ui.js skip): a oferta e a escolha dupla somem e saem as vitaminas (Vitamins.roll_skip, stream
## próprio). Devolve as cartas {kind: "vitamin", id}; [] fora da oferta.
func skip_offer() -> Array:
	var player := get_tree().get_first_node_in_group("player")
	if not _offering or player == null:
		return []
	_second_due = false
	var stacks: PackedInt32Array = player.get("vit_stacks")
	return Vitamins.roll_skip(stacks, Rng.vitamin)


## Aplica a vitamina escolhida ao pular (vitamins.js apply): troca e veto extras aqui, o resto no parceiro.
func apply_vitamin(card: Dictionary) -> bool:
	var id := str(card.get("id", ""))
	if id == "rr_tok":
		reroll_tok += 1
		return true
	if id == "ban_tok":
		ban_tok += 1
		return true
	var player := get_tree().get_first_node_in_group("player")
	return player != null and player.has_method("take_vitamin") and bool(player.call("take_vitamin", id))


## Ficha de chefe (rrTok / banTok): +1 troca ou +1 veto.
## Moedas pegas na run (baús; web pl.coins): entram no pagamento do fim, com o multiplicador de moedas.
func add_coins(amount: int) -> void:
	pickup_coins += amount


func add_token(kind: String) -> void:
	if kind == "rrTok":
		reroll_tok += 1
	else:
		ban_tok += 1


func apply_card(card: Dictionary) -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return false
	var kind := str(card.get("kind", ""))
	var id := str(card.get("id", ""))
	var bag: Node = player.get_node_or_null("MoveBag")
	if kind == "new":
		if bag == null:
			return false
		if bool(bag.call("is_buff", id)):
			return bool(bag.call("try_add_buff", id, int(card.get("tier", 0))))
		var owned_now: Variant = bag.get("moves")
		if bool(card.get("replace", false)) and owned_now is Array and (owned_now as Array).size() >= 2:
			return false
		return bool(bag.call("try_add", id, int(card.get("tier", 0))))
	if kind == "evo":
		if bag == null:
			return false
		var evolved := bool(bag.call("evolve", id))
		var journal := get_node_or_null("/root/Journal")
		if evolved and journal:
			journal.call("note_evolve", id)
		return evolved
	if kind == "up":
		if bag == null:
			return false
		return bool(bag.call("level_up", id))
	if kind == "stat" and id == "heal":
		var max_hp := float(player.get("max_hp"))
		player.set("hp", minf(max_hp, float(player.get("hp")) + max_hp * 0.45 * CardRarity.mult(int(card.get("tier", 0)))))
		return true
	if kind == "stat":
		return _give_stat(player, id, int(card.get("tier", 0)))
	return false


func replace_with(card: Dictionary, old_id: String) -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null:
		return false
	var bag: Node = player.get_node_or_null("MoveBag")
	var kind := str(card.get("kind", ""))
	var id := str(card.get("id", ""))
	if kind == "new":
		if bag == null or not bool(bag.call("replace", old_id, id, int(card.get("tier", 0)))):
			return false
		return true
	if kind != "stat":
		return false
	var stacks: Dictionary = player.get("stat_stacks")
	var order: Array = player.get("stat_order")
	var tiers: Dictionary = player.get("stat_tiers")
	stacks.erase(old_id)
	tiers.erase(old_id)
	order.erase(old_id)
	stacks[id] = int(stacks.get(id, 0)) + 1
	tiers[id] = [int(card.get("tier", 0))]
	if not order.has(id):
		order.append(id)
	if player.has_method("rebuild_stats"):
		player.call("rebuild_stats")
	return true


func finish_card() -> void:
	_offering = false
	_second_due = false
	_second_pick = false
	if pending_levels > 0 and not _player_down():
		request_level_up()
		return
	state = "playing"
	get_tree().paused = false
	_begin_ally_evolution() # um companheiro que subiu de nível durante as cartas evolui agora


func _give_stat(player: Node, id: String, tier := 0) -> bool:
	var stacks: Dictionary = player.get("stat_stacks")
	var tiers: Dictionary = player.get("stat_tiers")
	var mult := CardRarity.mult(tier)
	var order: Array = player.get("stat_order")
	var fresh := int(stacks.get(id, 0)) == 0
	if fresh and order.size() >= int(player.get("max_stat")):
		return false
	if id == "hp":
		player.set("max_hp", float(player.get("max_hp")) + 20.0 * mult)
		player.set("hp", float(player.get("hp")) + 20.0 * mult)
	if fresh:
		order.append(id)
	stacks[id] = int(stacks.get(id, 0)) + 1
	var list: Array = tiers.get(id, [])
	list.append(tier)
	tiers[id] = list
	if id != "hp" and player.has_method("apply_stat_effect"):
		player.call("apply_stat_effect", id, mult)
	return true


func _level_ui() -> Node:
	var parent := get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("LevelUI")


func xp_for(rank: int) -> int:
	return int(floor((8.0 + float(rank) * 6.0 + pow(float(rank), 1.75) * 1.6) * 4.0))


func add_xp(amount: float) -> void:
	xp += amount
	var team := AllyTeam.of(get_tree())
	if team != null and not team.allies.is_empty():
		team.share_xp(amount, level)
	var gained := 0
	while xp >= float(xp_next) and gained < 500:
		xp -= float(xp_next)
		level += 1
		pending_levels += 1
		xp_next = xp_for(level)
		gained += 1
	if pending_levels <= 0 or state != "playing" or _player_down():
		return
	if _begin_species(false):
		return
	request_level_up()


## Algum companheiro atingiu o nível de evoluir? Abre a mesma cena do jogador para ele (se a run está em andamento).
func check_ally_evolution() -> bool:
	if state != "playing" or _player_down():
		return false
	return _begin_ally_evolution()


func _begin_ally_evolution() -> bool:
	if state == "evolve" or state == "mewtwo":
		return false
	var team := AllyTeam.of(get_tree())
	if team == null:
		return false
	for ally in team.allies:
		var dest: int = ally.evolution_ready()
		if dest <= 0:
			continue
		var mon := _mon_of(dest)
		var from_name := str(_mon_of(ally.dex).get("name", str(ally.dex)))
		var to_name := str(mon.get("name", str(dest)))
		var types: Array = mon.get("types", [])
		var type_id := str(types[0]) if not types.is_empty() else "normal"
		_evo_job = {"ally": ally, "dex": dest, "banner": "%s evoluiu para %s!" % [from_name, to_name]}
		state = "evolve"
		get_tree().paused = true
		_offering = false
		ally.set_sprite_visible(false)
		if _cine and _cine.has_method("play"):
			_cine.call("play", ally.dex, dest, from_name, to_name, _type_color(type_id))
		return true
	return false


func _begin_species(force: bool) -> bool:
	var player := get_tree().get_first_node_in_group("player")
	if player == null or state == "evolve" or state == "mewtwo":
		return false
	var who := int(player.get("species"))
	var row := _evo_of(who)
	var at := Mastery.evo_at(int(row.get("at", 0))) # maestria: evolui até 3 níveis antes (mastery.js evoNeed)
	var nxt: Array = row.get("next", [])
	if nxt.is_empty() or (not force and (at <= 0 or level < at)):
		return false
	var done: Dictionary = player.get("evo_done")
	if at > 0 and done.has(at):
		return false
	var dest := int(nxt[0])
	var mon := _mon_of(dest)
	var from_name := str(_mon_of(who).get("name", str(who)))
	var to_name := str(mon.get("name", str(dest)))
	var types: Array = mon.get("types", [])
	var type_id := str(types[0]) if not types.is_empty() else "normal"
	_evo_job = {
		"dex": dest, "mono": types.size() == 1, "at": at, "from": who,
		"banner": "%s evoluiu para %s!" % [from_name, to_name],
	}
	state = "evolve"
	get_tree().paused = true
	_offering = false
	var cards := _level_ui()
	if cards and cards.has_method("close_cards"):
		cards.close_cards()
	var sprite: CanvasItem = player.get_node_or_null("Sprite")
	if sprite:
		sprite.visible = false
	if _cine and _cine.has_method("play"):
		_cine.call("play", who, dest, from_name, to_name, _type_color(type_id))
	return true


func debug_evolve() -> bool:
	return _begin_species(true)


func _on_evo_cine() -> void:
	_apply_evo_job()
	_finish_species()


## Vínculo da Fortuna dos companheiros no time (AllyBonus.coins) para o pagamento do fim da run.
func _ally_coin_mul() -> float:
	var player := get_tree().get_first_node_in_group("player")
	var bonus: Variant = player.get("bonus") if player else null
	return (bonus as AllyBonus).coins if bonus is AllyBonus else 1.0


func _evo_of(dex: int) -> Dictionary:
	var parsed: Variant = _json_file("res://data/evo.json")
	if parsed is Dictionary and (parsed as Dictionary).has(str(dex)):
		return (parsed as Dictionary)[str(dex)]
	return {}


func _mon_of(dex: int) -> Dictionary:
	var parsed: Variant = _json_file("res://data/pokedex.json")
	if parsed is Array:
		for item in parsed:
			if item is Dictionary and int(item.get("dex", 0)) == dex:
				return item
	return {}


func _json_file(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _apply_evo_job() -> void:
	if _evo_job.is_empty():
		return
	var player := get_tree().get_first_node_in_group("player")
	if _evo_job.has("ally"):
		var ally: Node = _evo_job["ally"]
		if is_instance_valid(ally):
			ally.call("evolve_to", int(_evo_job["dex"]))
			ally.call("set_sprite_visible", true)
		_evo_job = {}
		var banner_hud := get_parent().get_node_or_null("HUD") if get_parent() else null
		if banner_hud and banner_hud.has_method("show_banner"):
			banner_hud.call("show_banner", "")
		return
	var dex := int(_evo_job.get("dex", 0))
	if player:
		# Atributos da nova forma com o IV, o brilhante e a natureza da run, mantendo a fração de vida (player.js evolveTo).
		player.call("evolve_species", dex, _cfg_num("spd_mul", 1.20))
		player.set("mono_fire", bool(_evo_job.get("mono", false)))
		var at := int(_evo_job.get("at", 0))
		if at > 0:
			var done: Dictionary = player.get("evo_done")
			done[at] = true
		if player.has_method("_pinch"):
			player.set("pinch_type", str(player.call("_pinch", dex)))
		var book := _sheet_book(dex)
		var sprite: Node = player.get_node_or_null("Sprite")
		if sprite and sprite.has_method("use_line"):
			sprite.call("use_line", dex, book)
		# Skin na forma nova (web evolve.js: Skins.forRun): segue se ela também a tem.
		if player.has_method("apply_skin"):
			player.call("apply_skin", dex)
		if sprite is CanvasItem:
			(sprite as CanvasItem).visible = true
	_evo_job = {}
	var hud := get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud and hud.has_method("show_banner"):
		hud.call("show_banner", "")


func _sheet_book(dex: int) -> Dictionary:
	var parsed: Variant = _json_file("res://data/sprites_meta.json")
	if parsed is Dictionary and (parsed as Dictionary).has(str(dex)):
		return (parsed as Dictionary)[str(dex)]
	return {}


func _type_color(typ: String) -> Color:
	var parsed: Variant = _json_file("res://data/type_color.json")
	if parsed is Dictionary and (parsed as Dictionary).has(typ):
		return Color(str((parsed as Dictionary)[typ]))
	return Color("ffd23f")


func _finish_species() -> void:
	var hud := get_parent().get_node_or_null("HUD") if get_parent() else null
	if hud and hud.has_method("show_banner"):
		hud.call("show_banner", "")
	if _begin_species(false) or _begin_ally_evolution():
		return
	if pending_levels > 0 and not _player_down():
		request_level_up()
		return
	state = "playing"
	get_tree().paused = false


func debug_add_time(seconds: float) -> void:
	if state != "playing":
		return
	var prev := time
	time += seconds
	if league_stage >= 0:
		league_elapsed += seconds
	_cross_marks(prev, time)


func debug_to_boss() -> void:
	if league_stage >= 0:
		if not _finale_spawned:
			time += maxf(0.0, Gyms.league[league_stage].horde_s - league_elapsed)
			_begin_gym()
		return
	for slot in _MARKS:
		_mark_done[int(slot["at"])] = true
	time = run_s
	_begin_finale()


func debug_level() -> void:
	level += 1
	xp_next = xp_for(level)
	var ui := _level_ui()
	if _offering:
		if ui and ui.has_method("set_rank"):
			ui.call("set_rank", level)
		return
	if _begin_species(false):
		return
	pending_levels += 1
	request_level_up()


func _player_down() -> bool:
	var player := get_tree().get_first_node_in_group("player")
	return player != null and bool(player.get("down"))


func _unhandled_input(event: InputEvent) -> void:
	var key_event: InputEventKey = event as InputEventKey
	if key_event == null or not key_event.pressed or key_event.echo:
		return
	var key: Key = key_event.keycode
	if key == KEY_ESCAPE or key == KEY_P:
		if state == "playing" or state == "paused":
			set_paused(state != "paused")
			get_viewport().set_input_as_handled()
		return
	if not OS.is_debug_build():
		return
	if key == KEY_F6 and state == "playing":
		debug_add_time(60.0)
		get_viewport().set_input_as_handled()
	elif key == KEY_F8 and state == "playing":
		debug_to_boss()
		get_viewport().set_input_as_handled()
	elif key == KEY_F9:
		pending_levels += 1
		request_level_up()
		get_viewport().set_input_as_handled()
