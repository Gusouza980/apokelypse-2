extends SceneTree

## Tela inicial "Acampamento" (plano acampamento-inicio, T1): abre sem a run, com as 5 abas,
## Ajustes com Sair e a câmera no lugar da aba escolhida.

var _scene: Node
var _wait := 0

func _initialize() -> void:
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	if _scene.get_node_or_null("Charmander") != null:
		return _fail("titulo abriu a run")
	var menu: Node = _scene.get_node("UI/Menu")
	for id in ["play", "collection", "progress", "market", "journal", "settings"]:
		if menu.find_child("Aba_" + id, true, false) == null or menu.find_child("Painel_" + id, true, false) == null:
			return _fail("aba %s" % id)
	if menu.find_child("Sair", true, false) == null or menu.find_child("Partir", true, false) == null:
		return _fail("botoes")
	for m in ["open_modes", "open_dex", "open_gacha", "back_to_title", "confirm_mode", "select_tab", "_quit"]:
		if not _scene.has_method(m):
			return _fail("metodo %s" % m)
	if str(_scene.call("current_tab")) != "play":
		return _fail("nao abriu em jogar")
	var camp: Node = _scene.get_node("Acampamento")
	var cam: Camera2D = camp.get_node("Camera")
	# Q/E: E anda para a próxima aba (com volta), Q para a anterior.
	menu.call("step", 1)
	if str(_scene.call("current_tab")) != "collection" or str(camp.call("focused")) != "collection":
		return _fail("E nao foi para colecao")
	menu.call("step", -1)
	menu.call("step", -1)
	if str(_scene.call("current_tab")) != "journal":
		return _fail("Q nao deu a volta")
	_scene.call("select_tab", "progress")
	camp.call("focus", "progress", true)
	if cam.position.distance_to(camp.call("camera_target")) > 0.5:
		return _fail("camera fora do lugar")
	_scene.call("select_tab", "settings")
	if str(camp.call("focused")) != "progress":
		return _fail("ajustes mexeu a camera")
	if not ResourceLoader.exists("res://scenes/slice_clearing.tscn"):
		return _fail("run sumiu")
	print("T1_OK")
	quit()
	return true

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
