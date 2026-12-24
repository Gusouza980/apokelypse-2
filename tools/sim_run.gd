extends SceneTree

## Partida simulada da horda (plano horda-variada, T6): um bot foge do aglomerado mais próximo (ou gira, sem ninguém
## perto), mira no inimigo mais perto e escolhe sempre a primeira carta de nível, até `--secs` de tempo de jogo, com o elenco da run e todas as personalidades. Mostra
## uma linha por minuto (nível, abates, vivos, vida, tramo) para olhar o balanço. Sem janela e sem pressa:
##   godot --headless --fixed-fps 60 --path . --script res://tools/sim_run.gd -- --mode=easy --secs=900 --seed=1 --dex=4
## --level=N: 15 s antes do fim da horda o bot sobe até o nível N (chega ao chefe com a construção de quem jogou bem).
## --immortal=1: a vida volta a um valor enorme a cada quadro e o dano do duelo é somado, em barras de vida cheias (mede a duração e a
## pressão de um chefe a que o bot não chega vivo; ele não desvia nem usa as regras da arena).
## Não mexe em `save.json`: usa o save padrão na memória (como a stress_horde).

var _secs := 900.0
var _mode := "easy"
var _site := "" ## --site=elite_four: tema, ameaça e requisitos de insígnias do local
var _seed := 1
var _dex := 4
var _no_buffs := false ## --nobuffs=1: sem potenciadores nas cartas (comparar o balanço, plano potenciadores T5)
var _allies := 0 ## --allies=N (0 a 2): N companheiros desde o começo (plano companheiros-captura, T7)
var _ally_mode := 0 ## --allymode=0|1|2: Agressivo, Defensor, Suporte
var _immortal := false
var _level := 0
var _horde_bars := 0.0 ## barras de vida levadas da horda, antes do duelo
var _horde_kos := 0 ## golpes da horda que tirariam a vida cheia inteira
var _worst := 0.0
const BIG := 1.0e6
var _duel_bars := 0.0
var _duel_hits := 0
var _legacy := false ## --legacy=1: o elenco fixo de 5 espécies de antes do plano (sem escala, sem personalidades)
var _scene: Node
var _director: Node
var _player: Node2D
var _horde: Node
var _frame := 0
var _next_row := 60.0
var _row_every := 60.0
var _wall0 := 0
var _peak := 0
var _tides := 0
var _near := PackedInt32Array()
var _duel_body := 0 ## instância do Pokémon do duelo em campo (linha a cada troca)
var _duel_t0 := -1.0
var _duel_frames := 0 ## quadros jogados em duelo (o relógio da horda para durante ele)
var _duel_name := ""
const STEP := 2.1 # px por quadro (≈ 126 px/s)
const SEE := 240.0 # raio em que o bot enxerga o aglomerado
const LEASH := 380.0 # distância máxima do ponto de partida


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--secs="):
			_secs = float(arg.substr(7))
		elif arg.begins_with("--mode="):
			_mode = arg.substr(7)
		elif arg.begins_with("--site="):
			_site = arg.substr(7)
		elif arg.begins_with("--seed="):
			_seed = int(arg.substr(7))
		elif arg.begins_with("--dex="):
			_dex = int(arg.substr(6))
		elif arg.begins_with("--every="):
			_row_every = float(arg.substr(8))
			_next_row = _row_every
		elif arg.begins_with("--allies="):
			_allies = clampi(int(arg.substr(9)), 0, 2)
		elif arg.begins_with("--allymode="):
			_ally_mode = int(arg.substr(11))
		elif arg.begins_with("--level="):
			_level = int(arg.substr(8))
		elif arg == "--immortal=1":
			_immortal = true
		elif arg == "--nobuffs=1":
			_no_buffs = true
		elif arg == "--legacy=1":
			_legacy = true
	_begin.call_deferred()


func _begin() -> void:
	var save := root.get_node_or_null("SaveGame")
	if save:
		save.call("use_memory_defaults")
	var cfg := root.get_node("RunConfig")
	cfg.mode = _mode
	if _site != "":
		var where := Regions.site(_site)
		cfg.site = _site
		cfg.threat = where.threat
		Regions.grant_badges_for_test(save.call("data"), where.region, where.req_badges)
	cfg.dex = _dex
	cfg.owned = [_dex] as Array[int]
	root.get_node("Rng").set("fixed_seed", _seed)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_wall0 = Time.get_ticks_msec()


func _physics_process(_delta: float) -> bool:
	if _scene == null:
		return false
	_frame += 1
	if _frame == 3:
		_director = _scene.get_node("RunDirector")
		_player = _scene.get_node("Charmander")
		_horde = _scene.get_node("Horda")
		_player.set("aim_mouse", false)
		if _allies > 0:
			var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
			var picks: Array[int] = [25, 7]
			for k in _allies:
				var ally: Node = team.call("adopt", picks[k], Ivs.neutral(), -1, [] as Array[AllyTrait], -1)
				ally.call("set_mode", _ally_mode)
		if _no_buffs:
			var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
			var all: Array = []
			for id: String in book:
				if str((book[id] as Dictionary).get("kind", "")) == "buff":
					all.append(id)
			root.get_node("Balance").set("buff_universal", [])
			root.get_node("Balance").set("buff_excluded", all)
		if not _legacy:
			_horde.call("set_cast", RunCast.roll(root.get_node("Rng").get("spawn"), -1, _mode, Regions.threat_of(_site), SiteTheme.current()))
		return false
	if _frame < 3:
		return false
	var state := str(_director.get("state"))
	if state == "levelup":
		var ui := _scene.get_node_or_null("LevelUI")
		if ui != null:
			ui.call("_choose", 0)
		return false
	if state == "item":
		for n in _scene.get_children():
			if n.has_method("is_open") and n.has_method("cancel") and bool(n.call("is_open")):
				n.set("_opened_ms", 0)
				n.call("cancel")
		return false
	var t := float(_director.get("time"))
	if state == "over":
		return _end("VENCEU" if bool(_director.get("won")) else "MORREU", t)
	if state != "playing":
		return false
	_duel_row(t)
	var combat := root.get_node("Combat")
	_move_bot(t)
	var foe: int = int(combat.call("nearest_ref", _player.global_position, 500.0))
	if foe != int(combat.get("NONE")):
		_player.set("aim", (combat.call("pos", foe) - _player.global_position).angle())
	_peak = maxi(_peak, int(_horde.call("alive_count")))
	if _duel_t0 >= 0.0 and _director.get_node_or_null("Gym") != null:
		_duel_frames += 1
	if _immortal and not bool(_player.get("down")):
		var full := float(_player.get("max_hp"))
		var lost := BIG - float(_player.get("hp"))
		# lost perto de BIG: a regeneração cortou a vida no máximo, não foi golpe.
		if _duel_t0 >= 0.0 and lost > 0.5 and lost < BIG * 0.5:
			_duel_bars += lost / full
			_duel_hits += 1
			_worst = maxf(_worst, lost / full)
		elif lost > 0.5 and lost < BIG * 0.5:
			_horde_bars += lost / full
			_horde_kos += int(lost >= full)
		_player.set("hp", BIG)
		if _duel_frames > 60 * 900:
			return _end("PASSOU DE 900 s DE DUELO", t)
	if bool(_player.get("down")):
		return _end("MORREU", t)
	if _level > 0 and int(_director.get("level")) < _level and _duel_t0 < 0.0 and t >= SiteTheme.of(_site).run_s - 15.0:
		_director.call("add_xp", float(_director.get("xp_next")))
	if t >= _secs and _duel_t0 < 0.0:
		return _end("FIM", t)
	if t >= _next_row:
		_next_row += _row_every
		_row(t)
	return false


## Foge do centro dos inimigos num raio de SEE; sem ninguém perto, gira; nunca passa de LEASH do ponto de partida.
func _move_bot(t: float) -> void:
	var at := _player.global_position
	if _near.is_empty():
		_near.resize(512)
	var n: int = _horde.get("grid").call("query_circle", at, SEE, _near)
	var dir := Vector2.from_angle(t * 0.8)
	if n > 0:
		var pos: PackedVector2Array = _horde.get("pos")
		var sum := Vector2.ZERO
		for k in n:
			sum += pos[_near[k]]
		var away := (at - sum / float(n)).normalized()
		dir = (away + dir * 0.35).normalized()
	if at.length() > LEASH:
		dir = (dir - at.normalized() * 1.5).normalized()
	_player.global_position += dir * STEP


func _row(t: float) -> void:
	var cast: RunCast = _horde.get("run_cast")
	print("SIM %s%s t=%4ds nivel=%2d abates=%5d vivos=%3d (pico %3d) vida=%3d/%3d tramo=%d  [%.0f s de relógio]" % [
		_mode, " (antigo)" if _legacy else "", int(t), int(_director.get("level")), int(_director.get("kills")), int(_horde.call("alive_count")), _peak,
		int(float(_player.get("hp"))), int(float(_player.get("max_hp"))), cast.tier_at(t) if cast else -1,
		float(Time.get_ticks_msec() - _wall0) / 1000.0])
	_peak = 0


## Duelo de ginásio ou da Liga: uma linha a cada Pokémon que entra (e no fim), com o tempo de jogo e o de duelo.
func _duel_row(t: float) -> void:
	var battle := _director.get_node_or_null("Gym")
	var body: Node2D = battle.get("body") as Node2D if battle != null else null
	var id := body.get_instance_id() if body != null and is_instance_valid(body) else 0
	if id == _duel_body:
		return
	_duel_body = id
	if id == 0:
		return
	if _duel_t0 < 0.0:
		_duel_t0 = t
	_duel_name = "dex %d" % int(body.get("dex"))
	print("SIM %s duelo: entra %s em t=%ds, %.0f s de duelo, vida %d" % [_mode, _duel_name, int(t), _duel_frames / 60.0, int(float(_player.get("hp")))])


func _end(why: String, t: float) -> bool:
	if _duel_t0 >= 0.0:
		var battle := _director.get_node_or_null("Gym")
		var body: Node2D = battle.get("body") as Node2D if battle != null else null
		var pct := 100.0 * float(body.get("hp")) / maxf(1.0, float(body.get("max_hp"))) if body != null and is_instance_valid(body) else -1.0
		print("SIM %s duelo: %.0f s de duelo; o último foi %s com %.0f%% de vida" % [_mode, _duel_frames / 60.0, _duel_name, pct])
		if _immortal:
			print("SIM %s %s duelo: %d golpes levados, %.1f barras de vida, %.2f por minuto, pior golpe %.2f, nível %d" % [_mode, _site, _duel_hits, _duel_bars, _duel_bars / maxf(0.01, _duel_frames / 3600.0), _worst, int(_director.get("level"))])
	if _immortal:
		print("SIM %s %s horda: %.1f barras de vida, %d golpes de vida cheia" % [_mode, _site, _horde_bars, _horde_kos])
	print("SIM %s %s em t=%ds nivel=%d abates=%d" % [_mode, why, int(t), int(_director.get("level")), int(_director.get("kills"))])
	quit()
	return true
