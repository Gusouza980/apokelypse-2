extends SceneTree

## Lugares do acampamento e Ajustes (plano acampamento-inicio, T6; desde a loja-kecleon nenhum lugar tem "Em breve"),
## os três ajustes gravam em arquivo e valem na hora, Esc sai de Ajustes para a aba anterior.

const TEST_FILE := "user://settings_check.cfg"

var _scene: Node
var _wait := 0

func _initialize() -> void:
	var store: Node = root.get_node("GameSettings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	store.set("path", TEST_FILE)
	store.call("load_file")
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	var store: Node = root.get_node("GameSettings")
	var menu: Node = _scene.get_node("UI/Menu")
	var camp: Node = _scene.get_node("Acampamento")
	# Lugares fechados: placa no cenário e "Em breve" no painel.
	var signs := 0
	for spr in camp.find_children("*", "Sprite2D", true, false):
		var tex := (spr as Sprite2D).texture
		if tex and tex.resource_path.ends_with("sign_soon.png"):
			signs += 1
	# Progresso, Diário e Mercado abriram (planos melhorias T3, diario-missoes T3 e loja-kecleon): nenhuma placa, e o
	# Mercado tem a Loja Kecleon e a Mochila.
	if signs != 0:
		return _fail("placas %d" % signs)
	var market := menu.find_child("Painel_market", true, false)
	if market == null or market.find_child("Loja", true, false) == null or market.find_child("Mochila", true, false) == null:
		return _fail("Mercado sem Loja e Mochila")
	for l in market.find_children("*", "Label", true, false):
		if (l as Label).text == "Em breve":
			return _fail("Mercado ainda com Em breve")
	# Padrões do web (settings.js DEF): fps desligado, números de dano ligados.
	if bool(store.call("get_value", "fps")) or not bool(store.call("get_value", "damage_numbers")):
		return _fail("padroes")
	_scene.call("select_tab", "journal")
	_scene.call("select_tab", "settings")
	var fps: CheckButton = menu.find_child("Ajuste_fps", true, false)
	var dmg: CheckButton = menu.find_child("Ajuste_damage_numbers", true, false)
	var full: CheckButton = menu.find_child("Ajuste_fullscreen", true, false)
	if fps == null or dmg == null or full == null or menu.find_child("Sair", true, false) == null:
		return _fail("opcoes de ajustes")
	if fps.button_pressed or not dmg.button_pressed:
		return _fail("botoes nao refletem os ajustes")
	fps.button_pressed = true
	dmg.button_pressed = false
	full.button_pressed = true
	if not bool(store.call("fps_visible")) or DamageNumbers.enabled:
		return _fail("ajuste nao valeu na hora")
	# Grava em arquivo: uma instância nova lê o mesmo.
	var fresh: Node = (load("res://scripts/game_settings.gd") as Script).new()
	fresh.set("path", TEST_FILE)
	root.add_child(fresh)
	if not bool(fresh.call("get_value", "fps")) or bool(fresh.call("get_value", "damage_numbers")) or not bool(fresh.call("get_value", "fullscreen")):
		return _fail("arquivo nao guardou")
	fresh.queue_free()
	# Esc sai de Ajustes para a aba de onde veio.
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	menu.call("_unhandled_input", esc)
	if str(_scene.call("current_tab")) != "journal":
		return _fail("esc voltou para %s" % str(_scene.call("current_tab")))
	# Limpa: nada do teste fica nos ajustes de quem joga.
	store.call("set_value", "fps", false)
	store.call("set_value", "damage_numbers", true)
	store.call("set_value", "fullscreen", false)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	print("CAMP_T6_OK")
	quit()
	return true

func _fail(msg: String) -> bool:
	push_error(msg)
	DamageNumbers.enabled = true
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	quit(1)
	return true
