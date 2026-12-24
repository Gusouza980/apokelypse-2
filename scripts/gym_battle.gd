class_name GymBattle
extends Node

## Luta do líder do ginásio (plano docs/plans/2026-12-09-kanto.md, fatia K3): a moldura genérica, por dados
## (data/gyms.json, Gyms). Filho "Gym" do RunDirector, criado quando a horda do local acaba (RunDirector._begin_finale):
## 1. limpa a horda, monta a arena onde o jogador está (GymArena: disco, chão, pilares, muros e a mecânica do tipo) e põe
##    o jogador no lugar dele;
## 2. aviso e cartão de apresentação (GymIntro: retrato, nome, tipo, equipe, arena, dica de contra-tipo) com o jogo parado;
## 3. ondas de chefe: um Pokémon da equipe por vez (WildEnemy em nó, peça única, CLAUDE.md 1.1, com o cérebro GymMon),
##    o ás por último, maior, no grupo "finale" (vencê-lo vence o local) e com fúria na metade da vida.
## Vida e toque × dificuldade (RunConfig.boss_*) × ameaça do local (RunConfig.threat); o dano dos tiros e da arena também.
## Enquanto a luta dura este nó fica nos grupos "gym_fight" (a horda e os elites não nascem, nem entre um Pokémon e outro)
## e "finale" (o placar mostra o tempo de luta com o nome do líder e a fenda não abre).

signal member_spawned(index: int, body: Node2D)
signal member_down(index: int)
signal chamber_cleared

const Parts := preload("res://scripts/fx_particles.gd")
const IntroScript := preload("res://scripts/gym_intro.gd")
const TILE := 32

var gym: Gyms.Gym
var arena: GymArena
var index := -1 ## Pokémon da equipe em campo (ou o último que saiu)
var body: Node2D
var brain: GymMon
var phase := "" ## "intro", "gap", "fight", "done"
var raged := false
## Fração da vida com que a equipe entra (os geradores religados da Usina tiram energia do Zapdos).
var start_hp_k := 1.0
var _run: Node
var _gap := 0.0
var _intro: GymIntro
var _layer: CanvasLayer
var _hp_k := 1.0
var _dmg_k := 1.0
var _spd_k := 1.0
var _cd_k := 1.0
var _books: Dictionary = {}
var _shot_col := Color.WHITE
var _type_ix := -1
var _warm: LegendHazardArt ## aquecimento das famílias de shader da Liga durante o cartão (solto no fim dele)
var _return_at := Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


## Começa a luta do líder do local `site_id`. false se o local não tem luta (o RunDirector cai no Mewtwo).
func begin(site_id: String, league_stage := -1) -> bool:
	gym = Gyms.league[league_stage] if league_stage >= 0 else Gyms.fight_of(site_id)
	_run = get_parent()
	var player := get_tree().get_first_node_in_group("player") as Node2D
	var world := get_tree().get_first_node_in_group("world")
	if gym == null or player == null or world == null:
		return false
	var cfg := get_node_or_null("/root/RunConfig")
	var threat := float(cfg.get("threat")) if cfg != null else 1.0
	_hp_k = _cfg_num("boss_hp_mul", 1.0) * threat
	_dmg_k = _cfg_num("boss_dmg_mul", 1.0) * threat
	_spd_k = _cfg_num("boss_spd_mul", 1.0)
	_cd_k = _cfg_num("boss_cd_mul", 1.0)
	_shot_col = Gyms.shot_color(gym.badge_type)
	var journal := get_node_or_null("/root/Journal")
	if journal != null:
		_type_ix = (journal.get("types") as Array).find(gym.badge_type)
	_load_books()
	add_to_group(&"gym_fight")
	add_to_group(&"finale")
	_sweep()
	# A arena nasce em volta do jogador (o centro é o tile dele) e ele vai para o seu lado do campo.
	var at := player.global_position
	_return_at = at
	var center_tile := Vector2i(floori(at.x / float(TILE)), floori(at.y / float(TILE)))
	arena = GymArena.new()
	arena.name = "GymArena"
	world.add_child(arena)
	arena.build(gym, center_tile, _dmg_k)
	if gym.legend and arena.mechanic != null and arena.mechanic.has_method("hp_factor"):
		start_hp_k = float(arena.mechanic.call("hp_factor"))
	get_tree().call_group("power_grid", "stop") # Usina: geradores e Pokébolas saem do mapa (a contagem já foi lida)
	get_tree().call_group("safari_hunt", "stop")
	get_tree().call_group("seafoam_tide", "stop")
	get_tree().call_group("victory_climb", "stop")
	get_tree().call_group("sprout_sway", "stop")
	get_tree().call_group("violet_wind", "stop")
	get_tree().call_group("alph_words", "stop")
	get_tree().call_group("goldenrod_roll", "stop")
	get_tree().call_group("ecruteak_candles", "stop")
	get_tree().call_group("cianwood_sluice", "stop")
	get_tree().call_group("azalea_webs", "stop")
	get_tree().call_group("burned_hunt", "stop")
	get_tree().call_group("mahogany_cold", "stop")
	get_tree().call_group("olivine_beacon", "stop")
	get_tree().call_group("rage_tide", "stop")
	get_tree().call_group("whirl_tide", "stop")
	get_tree().call_group("blackthorn_tide", "stop")
	get_tree().call_group("bell_song", "stop")
	get_tree().call_group("silver_climb", "stop")
	_hide_props()
	player.global_position = arena.center + Vector2((gym.player if gym.legend else Gyms.player_tile) * TILE)
	player.set("velocity", Vector2.ZERO)
	var map := get_tree().get_first_node_in_group("clearing_map")
	if map != null and map.has_method("warp_to"):
		map.call("warp_to", player.global_position)
	if not gym.legend: # a entrada do lendário já conta a chegada
		_announce("%s entra na arena!" % gym.leader, 3.0)
	_start_intro()
	return true


func _cfg_num(method: String, fallback: float) -> float:
	var cfg := get_node_or_null("/root/RunConfig")
	return float(cfg.call(method)) if cfg != null and cfg.has_method(method) else fallback


## Folhas (Idle/Walk) das espécies da equipe, lidas uma vez (data/sprites_meta.json).
func _load_books() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	if not (parsed is Dictionary):
		return
	for m in gym.team:
		_books[m.dex] = (parsed as Dictionary).get(str(m.dex), {})


## A horda, os nós inimigos (chefe de marco, elite, brilhante) e os tiros saem: a arena é só do líder.
func _sweep() -> void:
	for node in Combat.enemy_nodes():
		node.queue_free()
	var horde := Combat.horde()
	if horde != null:
		horde.clear()
		if horde.shots != null:
			horde.shots.clear()
		if horde.hazards != null:
			horde.hazards.clear()
	if gym.league_stage >= 0:
		_clear_player_shots()
	# Presságio de elite que ia surgir: cancelado (não entra na arena).
	var elites := _run.get_node_or_null("Elite") if _run != null else null
	if elites != null and elites.has_method("reset"):
		elites.call("reset")


func _clear_player_shots() -> void:
	var shots := _run.get_parent().get_node_or_null("ShotSystem") as ShotSystem
	if shots != null:
		shots.clear()


## Peças do mapa que caíram dentro do disco (altar, armadilha, baú, fonte): somem e não nascem durante a luta (o chão da
## arena cobre o terreno de baixo; a run acaba na luta, então não voltam). Zona quadrada que cobre o disco.
func _hide_props() -> void:
	var props := get_tree().get_first_node_in_group("prop_stream")
	if props != null:
		# A câmera da Liga enquadra também as arquibancadas.
		props.call("hold", arena.center, GymArena.FLOOR_HALF if gym.league_stage >= 0 or gym.legend else arena.radius + 48.0)


func _start_intro() -> void:
	phase = "intro"
	_layer = CanvasLayer.new()
	_layer.name = "GymIntroLayer"
	_layer.layer = 41
	_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(_layer)
	# Final com lendário: a cena de entrada própria da arena (scripts/intro_<mecânica>.gd, uma GymIntro) no lugar do cartão.
	var scene_path := "res://scripts/intro_%s.gd" % gym.mechanic
	if gym.legend and ResourceLoader.exists(scene_path):
		_intro = (load(scene_path) as GDScript).new() as GymIntro
	else:
		_intro = IntroScript.new()
	_intro.name = "GymIntro"
	_layer.add_child(_intro)
	_intro.finished.connect(_on_intro_done)
	if _run != null:
		_run.set("state", "gym")
	_hide_hud(true)
	get_tree().paused = true
	_intro.play(gym)
	var skin_stage := GymMon.skin_stage(gym)
	if skin_stage >= 0:
		# Risco 2 do plano: compilar as famílias do integrante (elite, ginásio e as de lendário dos kits) e os sinais do
		# corpo agora, com o jogo parado, e não no meio do primeiro aviso.
		var fams := PackedInt32Array()
		for m in gym.team:
			for f in GymMon.kit_families(m, skin_stage):
				if not fams.has(f):
					fams.append(f)
		var extra: Array[Material] = []
		for m in GymMon.sign_materials():
			extra.append(m)
		_warm = LegendHazardArt.new()
		_warm.set_elite_stage(skin_stage) # o shader elite deste integrante (ou do líder com golpes desenhados)
		_warm.prewarm(_intro, fams, extra)


func _on_intro_done() -> void:
	_warm = null
	_hide_hud(false)
	get_tree().paused = false
	if _run != null and str(_run.get("state")) == "gym":
		_run.set("state", "playing")
	phase = "gap"
	_gap = 0.6


func _hide_hud(hidden: bool) -> void:
	var hud := _run.get_parent().get_node_or_null("HUD") if _run != null and _run.get_parent() != null else null
	if hud is CanvasLayer:
		(hud as CanvasLayer).visible = not hidden


func intro() -> GymIntro:
	return _intro


func _physics_process(delta: float) -> void:
	match phase:
		"gap":
			_gap -= delta
			if _gap <= 0.0:
				_spawn(index + 1)
		"fight":
			# O corpo some no mesmo quadro em que cai (WildEnemy.hurt); o sinal tree_exiting chama _on_down. Isto só cobre
			# um corpo que tenha ficado com vida 0 sem sair.
			if body == null or not is_instance_valid(body) or float(body.get("hp")) <= 0.0:
				_on_down()


func _spawn(i: int) -> void:
	if i >= gym.team.size():
		return
	index = i
	var m := gym.team[i]
	var world := get_tree().get_first_node_in_group("world")
	if world == null:
		return
	var book: Dictionary = _books.get(m.dex, {})
	var info := {
		"dex": m.dex,
		"name": m.name,
		"hp": m.hp * _hp_k * start_hp_k,
		"spd": m.spd * _spd_k,
		"dmg": m.touch * _dmg_k,
		"xp": Gyms.member_xp,
		"idle": book.get("Idle", {}),
		"walk": book.get("Walk", {}),
	}
	var b := Node2D.new()
	b.set_script(load("res://scripts/wild_enemy.gd"))
	world.add_child(b)
	b.global_position = arena.center + Vector2((gym.enter if gym.legend else Gyms.enter_tile) * TILE)
	b.call("setup", info)
	var sprite: Node = b.get_node_or_null("Sprite")
	if sprite != null and sprite.has_method("use_line") and not book.is_empty():
		sprite.call("use_line", m.dex, book)
	b.add_to_group("boss")
	b.add_to_group("gym_member")
	if m.ace:
		if not _another_chamber():
			b.add_to_group("finale")
		b.set_meta("hud_tag", gym.title.to_upper() if gym.legend and not gym.trainer else "ÁS DE %s" % gym.leader.to_upper())
		b.set_meta("hud_marks", _phase_marks(m.phases) if gym.legend else PackedFloat32Array([Gyms.rage_at]))
	else:
		b.set_meta("hud_tag", "%s %d/%d" % [gym.leader.to_upper(), i + 1, gym.team.size()])
	if gym.league_stage >= 0:
		var marks := PackedFloat32Array()
		for bar in range(1, m.bars):
			marks.append(float(bar) / float(m.bars))
		b.set_meta("hud_marks", marks)
	HiveEvent.dress(b, m.scale, m.radius_k)
	var g := GymMon.new()
	g.name = "Gym"
	b.add_child(g)
	g.setup(m, _dmg_k, _cd_k, _shot_col, _type_ix, arena if gym.league_stage >= 0 or gym.legend else null)
	g.enraged.connect(_on_rage)
	b.tree_exiting.connect(_on_body_exit.bind(b))
	body = b
	brain = g
	phase = "fight"
	# Entrada: a bola abre num clarão e a poeira sobe em volta.
	var at := b.global_position
	Parts.burst(get_tree(), Parts.SPARK, at - Vector2(0, 20), 14, 220.0, -PI * 0.5, TAU, Color(1.0, 0.96, 0.85), 2.0, 0.45)
	Parts.burst(get_tree(), Parts.DUST, at, 4, 70.0, -PI * 0.5, TAU, Color(0.82, 0.76, 0.62), 14.0, 0.6)
	Sfx.ui(Sfx.BOSS)
	var line := "%s: vai, %s!" % [gym.leader, m.name]
	if _silent(): # quem não fala (o Red): só o nome do Pokémon
		line = "...... %s!" % m.name
	if gym.legend and not gym.trainer:
		line = gym.call_text
	elif m.ace and not _silent():
		line = "%s manda o ás: %s!" % [gym.leader, m.name]
	_announce(line, 2.4)
	member_spawned.emit(i, b)


## O Pokémon em campo saiu da árvore (caiu; ou a cena acabou). Vale também com a árvore parada (a vitória pausa).
func _on_body_exit(b: Node2D) -> void:
	# Só quem caiu (vida 0); a cena saindo inteira (fim de run) não conta.
	if b == body and phase == "fight" and float(b.get("hp")) <= 0.0:
		_on_down()


func _on_down() -> void:
	if phase != "fight":
		return
	var was := index
	body = null
	brain = null
	member_down.emit(was)
	if was >= gym.team.size() - 1:
		# Só o último ás da Liga (ou o ás do ginásio) está no grupo que chama RunDirector.win.
		phase = "done"
		if is_instance_valid(arena):
			arena.stop()
		remove_from_group(&"gym_fight")
		remove_from_group(&"finale")
		if _another_chamber():
			_leave_arena.call_deferred()
		return
	phase = "gap"
	_gap = Gyms.gap_s
	_announce("%s volta para a bola. ......" % gym.team[was].name if _silent() else "%s volta para a bola. %s chama o próximo..." % [gym.team[was].name, gym.leader], Gyms.gap_s)


func _another_chamber() -> bool:
	return gym.league_stage >= 0 and gym.league_stage + 1 < Gyms.league.size()


## A saída do corpo ainda pode estar desmontando filhos do mundo. Só restaura as peças ao fim do quadro.
func _leave_arena() -> void:
	if not is_inside_tree() or _run.get("state") == "over":
		return
	var map := get_tree().get_first_node_in_group("clearing_map")
	var props := get_tree().get_first_node_in_group("prop_stream")
	var player := get_tree().get_first_node_in_group("player") as Node2D
	arena.queue_free()
	_clear_player_shots()
	if player != null:
		player.global_position = _return_at
		player.set("velocity", Vector2.ZERO)
	if map != null:
		map.call("release_disc")
		map.call("warp_to", _return_at)
	if props != null:
		props.call("release")
	chamber_cleared.emit()
	queue_free()


## Líder que não fala (`silent` no bloco da arena): as faixas são só reticências e o nome do Pokémon.
func _silent() -> bool:
	return bool(gym.arena_cfg.get("silent", false))


func _on_rage() -> void:
	raged = true
	arena.set_rage(true)
	_announce("%s está furioso! %s" % [gym.team[index].name, gym.rage_text], 2.6)


func _announce(text: String, secs: float) -> void:
	if _run != null and _run.has_method("announce"):
		_run.call("announce", text, secs, "boss")


## Checks e painel DEV: chama já o próximo Pokémon (pula a pausa).
func debug_next() -> void:
	if phase == "gap":
		_gap = 0.0


## Traços da barra de vida nas trocas de fase (1/3 e 2/3 com três fases; 1/2 com duas).
func _phase_marks(phases: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for k in range(1, phases):
		out.append(float(k) / float(phases))
	return out
