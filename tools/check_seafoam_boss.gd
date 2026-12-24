extends SceneTree

## Final das Ilhas Espuma: Articuno (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_seafoam_boss.gd [-- --fall]
## Confere: dados (avisos >= 0,6 s, 5 poças, 4 muralhas); canal represado tira a zona de gelo; a rajada fere na faixa,
## congela e fecha a poça, e a muralha a segura; a investida na muralha derruba; o Zero Absoluto poupa só perto da água
## aberta e sempre resta uma; as três fases soltam os golpes de cada uma; vencer paga; `--fall`: a derrota não grava.
## Entrada (S3f, scripts/intro_frost.gd): começa no lugar do cartão com os canais da run, não pula antes de 0,8 s, a água
## para e congela, a regra é mostrada sem ferir nem fechar muro, termina sozinha aos 10,4 s e devolve câmera, HUD, gelo,
## canais e muralhas; tocada de novo, pula cedo e tarde com a tecla; o Articuno da cena sai quando o de verdade nasce.

const SITE := "seafoam_islands"

var _scene: Node
var _run: Node
var _player: Node2D
var _battle: Node
var _mech: Node
var _step := 0
var _wait := 0
var _fail := ""
var _fall := false
var _fight_at := 0
var _intro_at := -1
var _intro_done := false
var _hp0 := 0.0
var _ice0 := PackedFloat32Array()
var _again: Node
var _skips := 0
const SKIP_AT: Array[int] = [60, 525] ## quadros em que a entrada repetida é pulada: 1,0 s e 8,75 s (com gelo e cacos da regra)


func _initialize() -> void:
	_fall = OS.get_cmdline_user_args().has("--fall")
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait > 2500:
		_check(false, "preso neste passo")
	if _fail != "":
		return _finish()
	if _run != null and str(_run.get("state")) == "levelup":
		_run.set("pending_levels", 0)
		_run.call("finish_card")
		paused = false
	match _step:
		0:
			var cfg: Node = root.get_node("RunConfig")
			cfg.set("site", SITE)
			cfg.set("mode", "normal")
			cfg.set("threat", Regions.threat_of(SITE))
			cfg.set("dex", 4)
			root.get_node("SaveGame").call("use_memory_defaults")
			Gyms.ensure()
			var g := Gyms.legend_of(SITE)
			_check(g != null and g.team.size() == 1 and g.team[0].dex == 144 and (g.arena_cfg["pools"] as Array).size() == 5, "dados do final")
			for m in g.team[0].kit:
				_check(m.tele >= 0.6, "%s: aviso curto" % m.id)
			_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_next()
		1:
			if _wait < 5:
				return false
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander") as Node2D
			_player.set("dev_god", true)
			_run.set("state", "playing")
			_run.set("xp_next", 1000000000)
			for other in ["Elite", "Rift"]:
				var n := _run.get_node_or_null(other)
				if n != null:
					n.process_mode = Node.PROCESS_MODE_DISABLED
			for m in [240, 360, 480]:
				(_run.get("_mark_done") as Dictionary)[m] = true
			SeafoamLayout.dams[0] = 1 # canal do norte represado
			_run.set("time", 599.5)
			_run.set("_mark_cursor", 599.5)
			_next()
		2:
			_battle = _run.get_node_or_null("Gym")
			# No quadro em que a entrada acaba a luta já saiu de "intro": o fim é conferido uma vez mais.
			if _battle != null and not _fall and not _intro_done and (_intro_at >= 0 or str(_battle.get("phase")) == "intro"):
				return _intro_checks()
			if _battle == null or str(_battle.get("phase")) != "fight":
				_fight_at = _wait
				return false
			if _wait < _fight_at + 5: # o cérebro do chefe acha o jogador no primeiro tique
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			var b := _battle.get("body") as Node2D
			var want := 110000.0 * float(root.get_node("RunConfig").call("boss_hp_mul")) * Regions.threat_of(SITE)
			_check(absf(float(b.get("max_hp")) - want) < 2.0, "vida: %s, esperado %s" % [b.get("max_hp"), want])
			_check(get_nodes_in_group("seafoam_rock").is_empty(), "as pedras saem do mapa")
			_check(_fall or _skips == SKIP_AT.size(), "a entrada não foi conferida")
			var ghost := (_battle.get("arena") as Node).get_node_or_null("IntroArticuno")
			_check(ghost == null or ghost.is_queued_for_deletion(), "o Articuno da entrada sai quando o de verdade nasce")
			if _fall:
				_player.set("dev_god", false)
				_player.call("hurt", 1.0e9, "check")
				_step = 40
				_wait = 0
				return false
			_battle.get("brain").set("_rest", 1.0e9)
			_rules()
			_next()
		3:
			if int(_battle.get("brain").get("knocks")) == 0:
				_check(_wait < 200, "a investida não achou a muralha")
				return false
			_check(int(_mech.get("knocks")) == 1, "a muralha quebra")
			_next()
		4:
			if not bool(_battle.get("brain").call("exposed")):
				_check(_wait < 60, "derrubado não ficou Exposto")
				return false
			_mech.set("_body", null) # como antes do primeiro golpe de arena: o corpo vem da luta
			_check((_mech.get("moves") as Node).call("_down") != null, "caído sem as estrelas")
			_battle.get("brain").set("_rest", 0.5)
			_player.set("dev_god", true)
			_next()
		5, 6, 7:
			var body := _battle.get("body") as Node2D
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * [0.9, 0.6, 0.2][_step - 5])
			_player.global_position = _center() + Vector2.from_angle(float(_wait) * 0.006) * 340.0
			_check(int(_mech.call("open_pools")) >= 1 or not bool(_mech.call("busy")), "Zero Absoluto sem água aberta")
			if _wait < 1900:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			for k in kit.size():
				var want: bool = kit[k].phase <= _step - 4
				_check((fired[k] > 0) == want, "fase %d, %s: %d vezes" % [_step - 4, kit[k].id, fired[k]])
			_next()
		8:
			_check(bool(_mech.get("white")) and int(_mech.get("zeros")) > 0, "fase 3: nevasca e Zero Absoluto")
			_next()
		9:
			if not bool(_run.get("won")):
				var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
				if b != null and is_instance_valid(b):
					b.call("hurt", 1.0e9, "check")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 1400, "pagamento")
			_check(float(get_first_node_in_group("atmosphere").get("dark_goal")) < 0.5, "a nevasca passa")
			return _finish()
		30:
			return _skip_checks()
		40:
			if _wait < 120:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_check(not bool(_run.get("won")) and not Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "a derrota não grava")
			return _finish()
	return false


## A entrada do começo ao fim, sem pular. O jogador fica mortal: nada pode feri-lo.
func _intro_checks() -> bool:
	var intro: Node = _battle.call("intro")
	var arena := _battle.get("arena") as Node
	_mech = arena.get("mechanic")
	var art: Node = _mech.get("art")
	var cam := _player.get_node("Camera") as Camera2D
	if _intro_at < 0:
		_intro_at = _wait - 1
	var w := _wait - _intro_at
	if w == 2:
		_check(intro != null and (intro.get_script() as Script).resource_path.ends_with("intro_frost.gd"), "a entrada do final não é a do cartão")
		_check(bool(intro.call("playing")) and paused and cam.top_level, "a entrada começa com o jogo parado e a câmera dela")
		_check(not (_scene.get_node("ShotSystem") as CanvasItem).visible, "a entrada esconde os tiros que estavam no ar")
		_check(art.get("tide") == Vector3(0, 1, 1) and is_equal_approx(float(art.get("flow")), 1.0), "a entrada mostra a água dos canais abertos da run: %s" % art.get("tide"))
		_player.set("dev_god", false)
		_player.set("_hurt_cd", 0.0)
		_hp0 = float(_player.get("hp"))
		_ice0 = _mech.call("ice_copy")
	if w == 20:
		_press()
	if w == 30:
		_check(bool(intro.call("playing")), "a entrada não pula antes de 0,8 s")
	if w == 150:
		_check(is_zero_approx(float(art.get("flow"))) and art.get("tide") == Vector3(0, 1, 1), "a água para antes de congelar")
		_check(cam.global_position.distance_to(_player.global_position) > 300.0, "a câmera sobe o canal do norte")
	if w == 270:
		_check(art.get("tide") == Vector3.ZERO, "os canais abertos viram gelo: %s" % art.get("tide"))
	if w == 480: # 8,0 s: a muralha B de pé e a rajada em aviso
		_check(float(_mech.get("_gale_t")) > 0.0, "a entrada mostra o aviso da rajada")
		_check(not ArenaGrid.group_closed("B") and _risen(arena, "B") >= 1.0, "a muralha da entrada é só desenho")
	if w == 518: # 8,63 s: a rajada deixou gelo e a muralha rachou
		_check(_iced() > _iced_in(_ice0), "a rajada da entrada deixa gelo")
		_check(int((art.get("wall_show") as PackedInt32Array)[1]) == 2, "a muralha racha")
	if w == 570:
		_check(float(_mech.get("_zero_t")) > 0.0, "a entrada mostra o abrigo do Zero Absoluto")
	if bool(intro.call("playing")):
		return false
	_intro_done = true
	_check(w >= 616 and w <= 634, "a entrada termina sozinha aos 10,4 s: quadro %d" % w)
	_intro_over("no fim")
	_check(not paused and str(_run.get("state")) == "playing" and (_scene.get_node("HUD") as CanvasLayer).visible, "o controle e a HUD voltam")
	_replay()
	return false


## Toca a entrada de novo, com o jogo parado como a GymBattle o deixa.
func _replay() -> void:
	var intro: Node = _battle.call("intro")
	paused = true
	_again = (intro.get_script() as GDScript).new()
	intro.get_parent().add_child(_again)
	_again.call("play", Gyms.legend_of(SITE))
	_step = 30
	_wait = 0


## A mesma entrada, pulada com a tecla cedo e tarde (passo 30).
func _skip_checks() -> bool:
	var at := SKIP_AT[_skips]
	if _wait == at:
		_check(bool(_again.call("playing")) and float(_again.get("_t")) > 0.8, "a entrada repetida corre")
		_press()
		return false
	if _wait < at + 4:
		return false
	_check(not bool(_again.call("playing")), "a tecla pula a entrada aos %d quadros" % at)
	_intro_over("ao pular aos %d quadros" % at)
	var ghost: Variant = _again.get("_actor")
	if ghost != null and is_instance_valid(ghost):
		(ghost as Node).free() # o Articuno da cena repetida: quem o tiraria é a entrada, que sai agora
	_again.queue_free()
	_skips += 1
	if _skips < SKIP_AT.size():
		_replay()
		return false
	paused = false
	_player.set("dev_god", true)
	_step = 2
	_wait = 0
	return false


## Nada ferido e nada sobrando da cena.
func _intro_over(tag: String) -> void:
	var arena := _battle.get("arena") as Node
	var art: Node = _mech.get("art")
	var cam := _player.get_node("Camera") as Camera2D
	_check(not cam.top_level and cam.position == Vector2.ZERO and cam.offset == Vector2.ZERO, "a câmera volta ao jogador %s" % tag)
	_check((_scene.get_node("ShotSystem") as CanvasItem).visible, "os tiros voltam a aparecer %s" % tag)
	_check(_mech.get("ice") == _ice0, "o gelo volta ao que era %s" % tag)
	_check(art.get("tide") == Vector3.ZERO and is_equal_approx(float(art.get("flow")), 1.0), "os canais voltam %s" % tag)
	_check((art.get("wall_show") as PackedInt32Array).count(-1) == 4 and _risen(arena, "B") <= 0.0 and not ArenaGrid.group_closed("B"), "sobra muralha da entrada %s" % tag)
	var rubble := 0.0
	for v in (art.get("_rubble") as PackedFloat32Array):
		rubble += v
	_check(rubble == 0.0, "sobram cacos da entrada %s" % tag)
	_check(float(_mech.get("_gale_t")) == 0.0 and float(_mech.get("_zero_t")) == 0.0 and not bool(_mech.call("busy")), "sobra aviso da entrada %s" % tag)
	_check(int(_mech.get("player_hits")) == 0 and is_equal_approx(float(_player.get("hp")), _hp0), "a entrada feriu o jogador %s" % tag)
	_check(float(get_first_node_in_group("atmosphere").get("dark_goal")) < 0.5, "a luz da luta %s" % tag)


func _risen(arena: Node, letter: String) -> float:
	for b: ArenaBlock in arena.get("blocks"):
		if b.gate and b.letter == letter:
			return b.rise
	return -1.0


func _iced() -> int:
	return _iced_in(_mech.get("ice"))


func _iced_in(ice: PackedFloat32Array) -> int:
	var n := 0
	for v in ice:
		n += int(v > 0.0)
	return n


func _press() -> void:
	for down: bool in [true, false]:
		var ev := InputEventAction.new()
		ev.action = "ui_accept"
		ev.pressed = down
		Input.parse_input_event(ev)


func _rules() -> void:
	var c := _center()
	var body := _battle.get("body") as Node2D
	var brain: Node = _battle.get("brain")
	_check(not bool(_mech.call("icy", c + Vector2(0, -16) * 32.0)) and bool(_mech.call("icy", c + Vector2(18, 1) * 32.0)), "canal represado tira só a zona dele")
	_check(int(_mech.call("open_pools")) == 5, "5 poças abertas")
	_mech.set("_body", body)
	_mech.set("_player", _player)
	_mortal()
	# Rajada: o jogador na poça de baixo, o Articuno acima.
	var pool: Vector2 = (_mech.get("pool_at") as PackedVector2Array)[2]
	body.global_position = c
	_player.global_position = pool
	var kit := Gyms.legend_of(SITE).team[0].kit
	_mech.call("cast_move", kit[0], body, 0.9, 30.0, 0)
	_mech.set("_gale_t", 0.0)
	_mech.call("_gale")
	_check(float(_player.get("hp")) < 1.0e6 and not bool(_mech.call("pool_open", 2)) and bool(_mech.call("icy", c + Vector2(0, 150))), "a rajada fere, fecha a poça e deixa gelo")
	_check(_wet_cells(2) == 0, "a poça tocada fecha inteira")
	# Muralha A no caminho segura a rajada e quebra.
	var a := _battle.get("arena") as Node
	_wall(a, 0)
	_mortal()
	var box: Rect2 = (_mech.get("wall_box") as Array)[0]
	body.global_position = box.get_center() + Vector2(170, 0)
	_player.global_position = box.get_center() - Vector2(170, 0)
	_mech.call("cast_move", kit[0], body, 0.9, 30.0, 0)
	_mech.set("_gale_t", 0.0)
	_mech.call("_gale")
	_check(is_equal_approx(float(_player.get("hp")), 1.0e6) and not ArenaGrid.group_closed("A"), "a muralha abriga e quebra")
	# Zero Absoluto: perto da água sim, no aberto não; a última aberta que abriga congela e outra abre.
	for k in [0, 1, 3]:
		_mech.call("freeze_pool", k, 50.0)
	_check(int(_mech.call("open_pools")) == 1, "só uma aberta")
	# Rajada em cima da última aberta durante o Zero Absoluto: ela continua toda água.
	var spared: Vector2 = (_mech.get("pool_at") as PackedVector2Array)[4]
	var water := _wet_cells(4)
	body.global_position = spared + Vector2(0, -150)
	_player.global_position = spared
	_mech.call("cast_move", kit[0], body, 0.9, 30.0, 0)
	_mech.set("_gale_t", 0.0)
	_mech.set("_zero_t", 1.0)
	_mech.call("_gale")
	_mech.set("_zero_t", 0.0)
	_check(bool(_mech.call("in_gale", spared, 0.0)) and water > 0 and _wet_cells(4) == water, "a rajada poupa a última poça no Zero Absoluto")
	_mortal()
	_mech.set("_zero_dmg", 50.0)
	var last: Vector2 = (_mech.get("pool_at") as PackedVector2Array)[4]
	_mech.call("_zero", last - Vector2(140, 0))
	_check(is_equal_approx(float(_player.get("hp")), 1.0e6) and not bool(_mech.call("pool_open", 4)) and int(_mech.call("open_pools")) >= 1, "a água abriga, congela e outra abre")
	_mech.call("_zero", c)
	_check(float(_player.get("hp")) < 1.0e6, "no aberto fere")
	# Investida contra a muralha B.
	_player.set("dev_god", true)
	(brain.get("hazards") as LegendHazards).clear()
	_wall(a, 1)
	box = (_mech.get("wall_box") as Array)[1]
	body.global_position = box.get_center() - Vector2(260, 0)
	_player.global_position = box.get_center() + Vector2(120, 0)
	for k in kit.size():
		if kit[k].id == "glide":
			brain.call("_kit_start", k)
	# O desenho da pista (S3g) para onde o corpo bate, a um passo da conta; a outra direção segue livre.
	var hz := brain.get("hazards") as LegendHazards
	var lane := hz.thick[0] if hz.count == 1 else -1.0
	var gap := 260.0 - box.size.x * 0.5 - float(body.get("radius"))
	_check(lane > gap - 32.0 and lane <= gap + 8.0, "a pista desenhada não para na muralha: %s de %s" % [lane, gap])
	_check(is_zero_approx(float(_mech.call("lane_stop", body.global_position, Vector2.LEFT, 300.0, float(body.get("radius"))))), "pista livre cortada")


func _wall(a: Node, i: int) -> void:
	var left: PackedFloat32Array = _mech.get("wall_left")
	left[i] = 60.0
	_mech.set("wall_left", left)
	a.call("set_group", (_mech.get("walls") as Array)[i], true)


func _mortal() -> void:
	_player.set("dev_god", false)
	_player.set("max_hp", 1.0e6)
	_player.set("hp", 1.0e6)
	_player.set("_hurt_cd", 0.0)


func _center() -> Vector2:
	return (_battle.get("arena") as Node2D).get("center")


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = "[passo %d] %s" % [_step, msg]


func _finish() -> bool:
	if _fail == "":
		print("check_seafoam_boss: OK")
	else:
		push_error(_fail)
	quit(0 if _fail == "" else 1)
	return true


## Células de água aberta da poça `k`.
func _wet_cells(k: int) -> int:
	var at: Vector2 = (_mech.get("pool_at") as PackedVector2Array)[k]
	var r: float = (_mech.get("pool_r") as PackedFloat32Array)[k]
	var n := 0
	for j in int(_mech.get("side")) * int(_mech.get("side")):
		var c: Vector2 = _mech.call("cell_at", j)
		if c.distance_squared_to(at) < r * r and bool(_mech.call("wet", c)):
			n += 1
	return n
