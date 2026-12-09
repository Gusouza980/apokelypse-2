extends SceneTree

## Aba Jogar do acampamento (plano acampamento-inicio, T4): os três modos chegam ao RunConfig,
## o foco do teclado escolhe o modo, trocar o parceiro atualiza o mundo e a placa, e "Partir"
## escurece a tela antes de abrir a run.

var _scene: Node
var _step := 0
var _wait := 0

func _initialize() -> void:
	root.get_node("RunConfig").dex = 4
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _step == 0:
		if _wait < 2:
			return false
		var menu: Node = _scene.get_node("UI/Menu")
		var camp: Node = _scene.get_node("Acampamento")
		# Foco por teclado/controle escolhe o modo (focus_entered).
		var hard: Button = menu.find_child("Modo_hard", true, false)
		hard.grab_focus()
		if str(_scene.get("_picked")) != "hard" or str(menu.get("picked")) != "hard":
			return _fail("foco nao escolheu dificil")
		for mode in ["easy", "normal", "hard"]:
			menu.call("pick_mode", mode)
			if str(_scene.get("_picked")) != mode:
				return _fail("modo %s nao chegou" % mode)
		# Parceiro: troca no RunConfig e volta da Pokédex.
		if int(camp.call("partner_dex")) != 4:
			return _fail("parceiro inicial %s" % str(camp.call("partner_dex")))
		root.get_node("RunConfig").dex = 1
		_scene.call("back_to_title")
		if int(camp.call("partner_dex")) != 1:
			return _fail("parceiro no fogo nao trocou")
		var name_label: Label = null
		for child in menu.find_child("Placa", true, false).find_children("*", "Label", true, false):
			if (child as Label).text == "Bulbasaur":
				name_label = child
		if name_label == null:
			return _fail("placa nao trocou o nome")
		menu.call("pick_mode", "normal")
		_scene.call("depart")
		_scene.call("depart")
		_step = 1
		_wait = 0
		return false
	if _step == 1:
		var current := current_scene
		if current != null and str(current.name) == "SliceClearing":
			if _wait < 10:
				return _fail("entrou na run sem escurecer")
			var cfg: Node = root.get_node("RunConfig")
			if str(cfg.mode) != "normal" or int(cfg.dex) != 1:
				return _fail("run com modo %s dex %s" % [str(cfg.mode), str(cfg.dex)])
			print("CAMP_T4_OK")
			quit()
			return true
		if _wait > 120:
			return _fail("partir nao abriu a run")
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
