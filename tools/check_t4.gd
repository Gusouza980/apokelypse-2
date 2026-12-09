extends SceneTree

var _scene: Node
var _frames: int = 0

func _initialize() -> void:
	# Seed fixa: as cartas sorteadas (Rng.offer) saem iguais em toda execução.
	root.get_node("Rng").set("fixed_seed", 1)
	var packed: PackedScene = load("res://scenes/slice_clearing.tscn")
	_scene = packed.instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 2:
		return false
	_check()
	return true

func _check() -> void:
	var run: Node = _scene.get_node("RunDirector")
	var ui: Node = _scene.get_node("LevelUI")
	var player: Node = _scene.get_node("Charmander")
	run.pending_levels = 2
	run.request_level_up()
	if run.state != "levelup" or not paused or not bool(ui.is_open()):
		push_error("primeira carta nao abriu")
		quit(1)
		return
	if str(ui._title.text).find("Nível") < 0:
		push_error("titulo %s" % str(ui._title.text))
		quit(1)
		return
	var shown: int = 0
	# Tela nova (plano hud-subida-de-nivel): nome e linha de cada carta à vista.
	for text in ui.shown_texts():
		if true:
			shown += 1
			var label := str(text)
			# Toda carta tem nome e linha de mudança.
			var parts := label.split("\n")
			if parts.size() < 2 or parts[0].strip_edges() == "" or parts[1].strip_edges() == "":
				push_error("carta estranha %s" % label)
				quit(1)
				return
	if shown < 1 or shown > 3:
		push_error("quantidade %s" % shown)
		quit(1)
		return
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	ui._unhandled_input(esc)
	run._unhandled_input(esc)
	if not bool(ui.is_open()) or run.state != "levelup":
		push_error("escape fechou a carta")
		quit(1)
		return
	if not bool(run.apply_card({"kind": "stat", "id": "hp", "replace": false})):
		push_error("vigor recusado")
		quit(1)
		return
	if not is_equal_approx(float(player.max_hp), 107.0) or not is_equal_approx(float(player.hp), 107.0):
		push_error("vigor hp %s %s" % [str(player.max_hp), str(player.hp)])
		quit(1)
		return
	ui._choose(0)
	if int(run.pending_levels) != 0 or not bool(ui.is_open()):
		push_error("segunda carta nao abriu pending %s" % str(run.pending_levels))
		quit(1)
		return
	ui._choose(0)
	if bool(ui.is_open()) or run.state != "playing" or paused:
		push_error("nao voltou a jogar")
		quit(1)
		return
	# As duas cartas escolhidas podem ter ocupado o segundo espaço de golpe (teto 2).
	# Nesse caso o lança-chamas entra trocando o golpe novo, como a carta de troca faz.
	var bag: Node = player.get_node("MoveBag")
	var learned := bool(bag.call("has", "flamethrower"))
	if not learned:
		var card := {"kind": "new", "id": "flamethrower", "replace": false}
		if (bag.get("moves") as Array).size() >= 2:
			var other := str(((bag.get("moves") as Array)[1] as Dictionary).get("id", ""))
			learned = bool(run.replace_with(card, other))
		else:
			learned = bool(run.apply_card(card))
	if not learned or not bool(bag.call("has", "flamethrower")):
		push_error("nao aprendeu lanca-chamas")
		quit(1)
		return
	player._physics_process(0.6)
	var jet: Node = player.get_node("FlameJet")
	if not bool(jet.get("active")):
		push_error("jato nao disparou")
		quit(1)
		return
	print("T4_OK")
	quit()
