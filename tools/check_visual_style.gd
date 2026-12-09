extends SceneTree

## Estilo visual Clássico / HD-2D (plano 2026-12-09-hd2d-nivel-1, T1).
## Uso: godot --headless --path . --script res://tools/check_visual_style.gd
## Confere: padrão Clássico; grava e volta do arquivo (de teste); alterna; valor inválido é recusado; o nó Hd2dStyle da
## clareira segue o ajuste na hora; as linhas existem na pausa e no acampamento e avançam no clique.

const TEST_FILE := "user://check_visual_style.cfg"

var _scene: Node
var _frame := 0
var _fail := ""


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	var store: Node = root.get_node("GameSettings")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	store.set("path", TEST_FILE)
	store.call("load_file")


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 3:
		_settings_checks()
		_menu_checks()
		_scene.free()
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame == 6:
		_run_checks()
		return _finish()
	return false


func _settings_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	_check(str(store.call("get_visual_style")) == "classic" and not bool(store.call("is_hd2d")), "padrão não é Clássico")
	store.call("set_visual_style", "hd2d")
	_check(bool(store.call("is_hd2d")), "não virou HD-2D")
	var fresh: Node = (load("res://scripts/game_settings.gd") as Script).new()
	fresh.set("path", TEST_FILE)
	root.add_child(fresh)
	_check(str(fresh.call("get_visual_style")) == "hd2d", "arquivo não guardou: %s" % str(fresh.call("get_visual_style")))
	_check(bool(fresh.call("get_value", "damage_numbers")), "ajuste bool perdeu o padrão")
	fresh.queue_free()
	store.call("set_visual_style", "lixo")
	_check(str(store.call("get_visual_style")) == "hd2d", "aceitou estilo inválido")
	store.call("next_visual_style")
	_check(str(store.call("get_visual_style")) == "classic", "não alternou de volta")
	_check(str(store.call("visual_style_text")) == "< CLÁSSICO >", "texto %s" % str(store.call("visual_style_text")))


func _menu_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	var menu: Node = _scene.get_node("UI/Menu")
	_scene.call("select_tab", "settings")
	var row: Button = menu.find_child("Ajuste_visual_style", true, false)
	if row == null:
		_check(false, "sem linha de estilo visual no acampamento")
	else:
		var value := row.get_node("Valor") as Label
		_check(value.text == "< CLÁSSICO >", "acampamento: %s" % value.text)
		row.pressed.emit()
		_check(value.text == "< HD-2D >" and str(store.call("get_visual_style")) == "hd2d", "clique no acampamento: %s" % value.text)
	var page: Control = (load("res://scripts/pause_page_settings.gd") as GDScript).new()
	root.add_child(page)
	page.call("build", null)
	var b: Button = page.find_child("Ajuste_visual_style", true, false)
	_check(b != null, "sem linha na pausa")
	if b != null:
		b.pressed.emit()
		_check(str(store.call("get_visual_style")) == "classic", "clique na pausa: %s" % str(store.call("get_visual_style")))
		_check(_has_text(b, "< CLÁSSICO >"), "pausa não repintou")
	page.free()
	store.call("set_visual_style", "classic")


func _run_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	var style := _scene.get_node_or_null("Hd2dStyle")
	if style == null:
		_check(false, "clareira sem Hd2dStyle")
		return
	_check(not bool(style.get("active")), "Clássico: Hd2dStyle ativo")
	store.call("set_visual_style", "hd2d")
	_check(bool(style.get("active")), "HD-2D: Hd2dStyle não ligou na hora")
	store.call("set_visual_style", "classic")
	_check(not bool(style.get("active")), "Clássico: Hd2dStyle não desligou")


func _has_text(node: Node, text: String) -> bool:
	for l in node.find_children("*", "Label", true, false):
		if (l as Label).text == text:
			return true
	return false


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("VISUAL_STYLE_OK")
		quit()
	return true
