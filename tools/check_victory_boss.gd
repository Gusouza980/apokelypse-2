extends SceneTree

## Final da Estrada Vitória: Moltres (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S4).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_victory_boss.gd [-- --fall]
## Confere: dados; fogo vira cinza e a cinza não pega fogo; o Incêndio fere fora da cinza e sempre há cinza perto; a coluna sobe,
## queima quem encosta e faz a única sombra do sol; o vento empurra para a coluna; as três fases soltam os golpes de cada
## uma; na primeira queda vira brasa com 20% da vida, o dano na brasa conta e ele volta; a segunda vence e paga; `--fall`:
## a derrota não grava.
## Desenho dos golpes (S4g, scripts/pyre_moves_art.gd): asas apagadas em todo Exposto e só nele; nada de golpe sobrando na entrada,
## na brasa, na vitória nem na derrota, com vento, sol, colunas e trilha em cena; o renascido tem a cor dele.
## Entrada (S4f, scripts/intro_pyre.gd): começa no lugar do cartão, não pula antes de 0,8 s, a câmera sobe, a faixa da sombra
## queima e vira cinza, a onda dele queima em volta e não a cinza, a coluna sobe sem fechar a grade, termina sozinha aos
## 10,6 s; depois é tocada mais duas vezes e pulada com a tecla cedo e tarde. Em cada fim: câmera, HUD e tiros de volta,
## nada ferido e nenhum fogo, cinza, aviso, coluna ou crosta sobrando.

const SITE := "victory_road"

var _scene: Node
var _run: Node
var _player: Node2D
var _battle: Node
var _mech: Node
var _step := 0
var _wait := 0
var _fail := ""
var _fall := false
var _at := Vector2.ZERO
var _intro_at := -1
var _intro_done := false
var _again: Node
var _skips := 0
var _hp0 := 0.0
var _out_n := 0 ## quadros com as asas apagadas
var _out_lag := 0 ## quadros seguidos em que o sinal discorda do Exposto
const SKIP_AT: Array[int] = [60, 525] ## quadros: 1,0 s e 8,75 s (com fogo, cinza e a coluna em cena)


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
			_check(g != null and g.team.size() == 1 and g.team[0].dex == 146 and (g.arena_cfg["walls"] as Dictionary).size() == 8, "dados do final")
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
			_run.set("time", 599.5)
			_run.set("_mark_cursor", 599.5)
			_next()
		2:
			_battle = _run.get_node_or_null("Gym")
			# No quadro em que a entrada acaba a luta já saiu de "intro": o fim é conferido uma vez mais.
			if _battle != null and not _fall and not _intro_done and (_intro_at >= 0 or str(_battle.get("phase")) == "intro"):
				return _intro_checks()
			if _fall and _battle != null and str(_battle.get("phase")) == "intro" and _wait % 30 == 0:
				_press()
			if _battle == null or str(_battle.get("phase")) != "fight":
				_at = Vector2(_wait, 0)
				return false
			if _wait < int(_at.x) + 5:
				return false
			_mech = (_battle.get("arena") as Node).get("mechanic")
			var b := _battle.get("body") as Node2D
			var want := 140000.0 * float(root.get_node("RunConfig").call("boss_hp_mul")) * Regions.threat_of(SITE)
			_check(absf(float(b.get("max_hp")) - want) < 2.0, "vida: %s, esperado %s" % [b.get("max_hp"), want])
			_check(_scene.find_children("*", "VictoryDoor", true, false).is_empty(), "as portas saem do mapa")
			_check(_fall or _skips == SKIP_AT.size(), "a entrada não foi conferida")
			var ghost := (_battle.get("arena") as Node).get_node_or_null("IntroMoltres")
			_check(ghost == null or ghost.is_queued_for_deletion(), "o Moltres da entrada sai quando o de verdade nasce")
			if _fall:
				_player.set("dev_god", false)
				_cast_all()
				_player.call("hurt", 1.0e9, "check")
				_step = 40
				_wait = 0
				return false
			_battle.get("brain").set("_rest", 1.0e9)
			_rules()
			_battle.get("brain").set("_rest", 0.5)
			_player.set("dev_god", true)
			_next()
		3, 4, 5:
			var body := _battle.get("body") as Node2D
			if _wait == 1:
				body.set("hp", float(body.get("max_hp")) * [0.9, 0.6, 0.2][_step - 3])
			_player.global_position = _center() + Vector2.from_angle(float(_wait) * 0.006) * 340.0
			_wings()
			if _wait < 2100:
				return false
			var fired: PackedInt32Array = _battle.get("brain").get("fired")
			var kit := Gyms.legend_of(SITE).team[0].kit
			for k in kit.size():
				var want: bool = kit[k].phase <= _step - 2
				_check((fired[k] > 0) == want, "fase %d, %s: %d vezes" % [_step - 2, kit[k].id, fired[k]])
			_next()
		6: # primeira queda: brasa
			_check(_out_n > 60, "as asas apagam no Exposto: %d quadros" % _out_n)
			_check(int(_mech.get("suns")) > 0 and int(_mech.get("infernos")) > 0, "sol e incêndio caíram")
			var body := _battle.get("body") as Node2D
			body.set("taken_k", 1.0)
			body.set("hp", 1.0)
			_cast_all()
			body.call("hurt", 1000.0, "check")
			_clean("na brasa")
			var mx := float(body.get("max_hp"))
			_check(is_equal_approx(float(body.get("hp")), mx * 0.2) and bool(_mech.get("reborn")) and not bool(_run.get("won")), "vira brasa com 20%%: %s" % body.get("hp"))
			_at = body.global_position
			body.call("hurt", mx * 0.005, "check")
			_check(float(body.get("hp")) < mx * 0.2, "o dano na brasa conta")
			_next()
		7:
			var body := _battle.get("body") as Node2D
			if _wait < 340:
				_check(body.global_position.distance_to(_at) < 6.0, "a brasa não anda")
				_clean("durante a brasa")
				return false
			if float(_mech.get("ember")) > 0.0:
				return false
			_check(float(body.get("speed")) > 0.0 and (_battle.get("brain") as Node).is_physics_processing(), "renasceu")
			_check(float(body.get("hp")) <= float(body.get("max_hp")) * 0.2, "volta com o que sobrou")
			if not bool(_moves().get("reborn_look")): # o desenho troca no tique seguinte
				_check(_wait < 2000, "o renascido tem a cor dele")
				return false
			_check(_body_mode() == 2, "a cor do renascido: modo %d" % _body_mode())
			body.set("hp", 1.0)
			_cast_all()
			_next()
		8:
			if not bool(_run.get("won")):
				var b: Variant = _battle.get("body") if is_instance_valid(_battle) else null
				if b != null and is_instance_valid(b):
					b.set("taken_k", 1.0)
					b.call("hurt", 1.0e9, "check")
				_check(_wait < 200, "a segunda queda vence")
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			if is_instance_valid(_mech):
				_clean("na vitória")
			_check(Regions.site_won(root.get_node("SaveGame").call("data"), SITE), "vencer grava o local")
			_check(int((_run.get("_payout") as Dictionary).get("site", {}).get("coins", 0)) == 2000, "pagamento")
			return _finish()
		30:
			return _skip_checks()
		40:
			if _wait < 120:
				return false
			if not bool(_run.get("_end_shown")):
				_run.call("_show_end")
			_clean("na derrota")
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
	var c := _center()
	if _intro_at < 0:
		_intro_at = _wait - 1
	var w := _wait - _intro_at
	if w == 2:
		_check(intro != null and (intro.get_script() as Script).resource_path.ends_with("intro_pyre.gd"), "a entrada do final não é a do cartão")
		_check(bool(intro.call("playing")) and paused and cam.top_level, "a entrada começa com o jogo parado e a câmera dela")
		_check(not (_scene.get_node("ShotSystem") as CanvasItem).visible, "a entrada esconde os tiros que estavam no ar")
		_check(not (_scene.get_node("HUD") as CanvasLayer).visible, "a entrada esconde a HUD")
		_player.set("dev_god", false)
		_player.set("_hurt_cd", 0.0)
		_hp0 = float(_player.get("hp"))
	if w == 20:
		_press()
	if w == 30:
		_check(bool(intro.call("playing")), "a entrada não pula antes de 0,8 s")
	if w == 100:
		_check(cam.global_position.distance_to(_player.global_position) > 200.0, "a câmera sobe a via")
		_check(_lit("fire") + _lit("ash") + _lit("warn") == 0, "antes da sombra não há fogo")
	if w == 200: # 3,3 s: a faixa da sombra queimando
		_check(_lit("fire") > 4, "a sombra deixa fogo: %d" % _lit("fire"))
	if w == 300: # 5,0 s: virou cinza, e ele pousou
		_check(_lit("ash") > 10 and _lit("fire") == 0, "o fogo da sombra vira cinza: %d" % _lit("ash"))
		var ghost := arena.get_node_or_null("IntroMoltres") as Node2D
		_check(ghost != null and ghost.visible, "ele pousa")
	if w == 450: # 7,5 s: a onda queima em volta e não a cinza
		_check(bool(_mech.call("ashen", c + Vector2(96, 104))) and not bool(_mech.call("burning", c + Vector2(96, 104))), "a cinza da entrada não pega fogo")
		_check(bool(_mech.call("burning", c + Vector2(-168, 104))), "a onda da entrada queima a pedra")
		_check(not bool(_mech.call("burning", _player.global_position)), "a onda para antes do jogador")
	if w == 550: # 9,2 s: a coluna C de pé, só no desenho
		_check(not ArenaGrid.group_closed("C") and _risen(arena, "C") >= 1.0, "a coluna da entrada é só desenho: %s" % _risen(arena, "C"))
	if bool(intro.call("playing")):
		return false
	_intro_done = true
	_check(w >= 628 and w <= 648, "a entrada termina sozinha aos 10,6 s: quadro %d" % w)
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
		if _skips == 1:
			_check(_lit("fire") + _lit("ash") > 10 and _risen(_battle.get("arena") as Node, "C") > 0.0, "o pulo tardio pega fogo e coluna em cena")
		_press()
		return false
	if _wait < at + 4:
		return false
	_check(not bool(_again.call("playing")), "a tecla pula a entrada aos %d quadros" % at)
	_intro_over("ao pular aos %d quadros" % at)
	var ghost: Variant = _again.get("_actor")
	if ghost != null and is_instance_valid(ghost):
		(ghost as Node).free() # o Moltres da cena repetida: quem o tiraria é a entrada, que sai agora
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
	_check(_lit("fire") + _lit("ash") + _lit("warn") == 0, "sobra fogo, cinza ou aviso da entrada %s" % tag)
	_check((art.get("col_show") as PackedInt32Array).count(-1) == 8 and _risen(arena, "C") <= 0.0 and int(_mech.call("up_count")) == 0, "sobra coluna da entrada %s" % tag)
	for letter: String in _mech.get("columns"):
		_check(not ArenaGrid.group_closed(letter), "coluna %s fechada %s" % [letter, tag])
	var plug := 0.0
	for v in (art.get("_plug") as PackedFloat32Array):
		plug += v
	_check(plug == 0.0, "sobra crosta da entrada %s" % tag)
	_check(not bool(art.get("hold")), "a arena continua presa na entrada %s" % tag)
	_check(float(_mech.get("ember")) == 0.0 and not bool(_mech.call("busy")), "sobra aviso da entrada %s" % tag)
	_clean("da entrada " + tag)
	_check(int(_mech.get("player_hits")) == 0 and is_equal_approx(float(_player.get("hp")), _hp0), "a entrada feriu o jogador %s" % tag)


func _moves() -> Node:
	return _mech.get("moves")


## Vento, sol, colunas e trilha no ar ao mesmo tempo: o que a limpeza tem de apagar.
func _cast_all() -> void:
	var body := _battle.get("body") as Node2D
	for id: String in ["columns", "wildfire", "heat-gale", "sunfall"]:
		_mech.call("cast_move", _move(id), body, 1.0, 0.0, 0)
	_moves().call("step", 1.0 / 60.0)
	_check(not bool(_moves().call("idle")), "os golpes não apareceram")


func _clean(tag: String) -> void:
	_check(bool(_moves().call("idle")), "sobra desenho de golpe %s" % tag)
	var brain: Variant = _battle.get("brain") if is_instance_valid(_battle) else null
	if brain != null and is_instance_valid(brain):
		_check(float(brain.get("art_lift")) == 0.0, "o corpo ficou no ar %s" % tag)


func _body_mode() -> int:
	var sprite := (_battle.get("body") as Node).get_node("Sprite") as PmdSprite
	return int((sprite.material as ShaderMaterial).get_shader_parameter("mode"))


## O sinal das asas apagadas acompanha o Exposto (no máximo 2 quadros de atraso) e muda o corpo de verdade.
func _wings() -> void:
	var out := bool(_moves().get("wings_out"))
	_out_lag = _out_lag + 1 if out != bool(_battle.get("brain").call("exposed")) else 0
	_check(_out_lag < 3, "asas apagadas = %s com Exposto = %s" % [out, not out])
	_out_n += int(out)
	_check(_body_mode() == (1 if out else 0), "o corpo não acompanha as asas: modo %d" % _body_mode())
	_check((_battle.get("body").get_node("Sprite").get("_held") as bool) == out, "as asas caídas")


func _lit(key: String) -> int:
	var n := 0
	for v in (_mech.get(key) as PackedFloat32Array):
		n += int(v > 0.0)
	return n


func _risen(arena: Node, letter: String) -> float:
	for b: ArenaBlock in arena.get("blocks"):
		if b.gate and b.letter == letter:
			return b.rise
	return -1.0


func _move(id: String) -> Gyms.Move:
	for m in Gyms.legend_of(SITE).team[0].kit:
		if m.id == id:
			return m
	return null


## Um tique da mecânica com o jogador em `p`, sem a proteção de quem acabou de apanhar. Devolve quanto feriu.
func _tick(p: Vector2, secs: float) -> int:
	var was := int(_mech.get("player_hits"))
	var left := secs
	while left > 0.0:
		_player.global_position = p
		_mech.call("_physics_process", 1.0 / 60.0)
		left -= 1.0 / 60.0
	return int(_mech.get("player_hits")) - was


## As regras, com o cérebro parado e a mecânica passada à mão.
func _rules() -> void:
	var body := _battle.get("body") as Node2D
	var c := _center()
	var spot: Vector2 = _mech.call("cell_at", _mech.call("cell_of", c + Vector2(200, 0)))
	var j: int = _mech.call("cell_of", spot)
	_mech.call("ignite", j, 0.5)
	_check(_tick(spot, 0.4) == 0, "o aviso não fere")
	_check(_tick(spot, 0.3) > 0 and bool(_mech.call("burning", spot)), "o fogo fere")
	_tick(c + Vector2(0, 300), 3.0)
	_check(bool(_mech.call("ashen", spot)), "o fogo vira cinza")
	_mech.call("ignite", j, 0.1)
	_check(_tick(spot, 0.4) == 0, "a cinza segura o fogo")
	# Incêndio: na cinza não fere e ela some; sem cinza perto, um punhado aparece.
	_player.global_position = spot
	_mech.call("cast_move", _move("inferno"), body, 1.0, 10.0, 0)
	_check(_tick(spot, 1.1) == 0 and int(_mech.get("sheltered")) == 1, "a cinza abriga do incêndio")
	_check(not bool(_mech.call("ashen", spot)), "a cinza que abrigou some")
	var far := c + Vector2(-380, 200)
	_player.global_position = far
	_mech.call("cast_move", _move("inferno"), body, 1.0, 10.0, 0)
	var near := 1.0e9
	var ash: PackedFloat32Array = _mech.get("ash")
	for k in ash.size():
		if ash[k] > 0.0:
			near = minf(near, far.distance_to(_mech.call("cell_at", k)))
	_check(near < 330.0, "cinza perto do jogador: %s" % near)
	_check(_tick(far, 1.1) == 1, "fora da cinza o incêndio fere")
	# Colunas: sobem em sequência; a mais perto queima quem encosta.
	_mech.call("cast_move", _move("columns"), body, 0.5, 10.0, 0)
	_tick(far, 0.6)
	_check(int(_mech.call("up_count")) == 1, "uma de cada vez")
	_tick(far, 2.0)
	_check(int(_mech.call("up_count")) == 4, "quatro colunas: %s" % _mech.call("up_count"))
	var i: int = _mech.call("_column_near", far)
	var box: Rect2 = (_mech.get("col_box") as Array)[i]
	_check(ArenaGrid.group_closed((_mech.get("columns") as Array)[i]), "a coluna é sólida")
	_check(_tick(Vector2(box.end.x + 14.0, box.get_center().y), 0.1) > 0, "encostar queima")
	# Vento: leva para perto da coluna.
	_player.global_position = c + Vector2(-60, 40)
	box = (_mech.get("col_box") as Array)[int(_mech.call("_column_near", _player.global_position))]
	var d0 := _player.global_position.distance_to(box.get_center())
	_mech.call("cast_move", _move("heat-gale"), body, 0.2, 0.0, 0)
	for k in 90:
		_mech.call("_physics_process", 1.0 / 60.0)
	_check(_player.global_position.distance_to(box.get_center()) < d0 - 60.0, "o vento empurra para a coluna")
	_mech.set("gale_t", 0.0)
	# Sol: a sombra fica do lado de fora da coluna.
	var out := (box.get_center() - c).normalized()
	_player.global_position = far
	_mech.call("cast_move", _move("sunfall"), body, 1.0, 10.0, 0)
	_check(_tick(box.get_center() + out * 110.0, 1.1) == 0 and int(_mech.get("sheltered")) == 2, "a sombra abriga do sol")
	_mech.call("cast_move", _move("sunfall"), body, 1.0, 10.0, 0)
	_check(int(_mech.call("up_count")) >= 2, "sobram colunas para o próximo sol")
	_check(_tick(c + Vector2(30, 330), 1.1) == 1, "sem sombra o sol fere")


func _center() -> Vector2:
	return (_battle.get("arena") as Node).get("center")


func _press() -> void:
	for on in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_ENTER
		e.keycode = KEY_ENTER
		e.pressed = on
		Input.parse_input_event(e)


func _next() -> void:
	_step += 1
	_wait = 0


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_victory_boss: OK")
	else:
		push_error("passo %d: %s" % [_step, _fail])
	quit(0 if _fail == "" else 1)
	return true
