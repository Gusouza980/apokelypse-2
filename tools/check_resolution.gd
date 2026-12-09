extends SceneTree

## Opções de resolução (plano 2026-12-03-resolucoes).
## Uso: godot --headless --path . --script res://tools/check_resolution.gd
## Confere: a lista só tem o que cabe no monitor; a escolha grava e volta do arquivo (de teste); uma salva grande
## demais cai para a maior que cabe; o zoom da câmera nunca mostra menos que 1130 × 618 px de mundo e em 16:9 é
## o de antes; a linha existe nos dois menus, avança no clique e trava em tela cheia; os quadros de posições fixas
## ficam centrados e o menu do acampamento acompanha as bordas numa tela larga.

const TEST_FILE := "user://check_resolution.cfg"

var _scene: Node
var _frame := 0
var _fail := ""


func _initialize() -> void:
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
		_list_checks()
		_zoom_checks()
		_camp_checks()
		root.size = Vector2i(1720, 720)
		return false
	if _frame == 6:
		_wide_checks()
		return _finish()
	return false


func _list_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	store.set("screen_override", Vector2i(1920, 1080))
	var list: Array = store.call("available_resolutions")
	_check(list.has(Vector2i(1280, 720)) and list.has(Vector2i(1920, 1080)), "lista sem as básicas %s" % str(list))
	_check(not list.has(Vector2i(1920, 1200)) and not list.has(Vector2i(2560, 1440)), "lista com o que não cabe %s" % str(list))
	_check(store.call("get_resolution") == Vector2i(1280, 720), "sem escolha deveria ser a base")
	store.call("save_file")
	var cfg := ConfigFile.new()
	cfg.load(TEST_FILE)
	_check(not cfg.has_section_key("ajustes", "resolution"), "gravou resolução sem escolha")
	store.call("set_resolution", Vector2i(1600, 900))
	var fresh: Node = (load("res://scripts/game_settings.gd") as Script).new()
	fresh.set("path", TEST_FILE)
	fresh.set("screen_override", Vector2i(1920, 1080))
	root.add_child(fresh)
	_check(fresh.call("get_resolution") == Vector2i(1600, 900), "arquivo não guardou %s" % str(fresh.call("get_resolution")))
	fresh.call("set_resolution", Vector2i(1920, 1080))
	fresh.set("screen_override", Vector2i(1366, 768))
	_check(fresh.call("get_resolution") == Vector2i(1366, 768), "salva grande demais virou %s" % str(fresh.call("get_resolution")))
	fresh.queue_free()
	store.call("set_resolution", Vector2i(1920, 1080))
	store.call("next_resolution")
	_check(store.call("get_resolution") == Vector2i(1280, 720), "não deu a volta")


func _zoom_checks() -> void:
	var cam := load("res://scripts/camera_follow.gd") as GDScript
	for view: Vector2 in [Vector2(1280, 720), Vector2(1280, 800), Vector2(1280, 960), Vector2(1720, 720)]:
		var z: Vector2 = cam.call("zoom_for", view)
		var seen := view / z
		_check(seen.x >= 1129.9 and seen.y >= 617.9, "mundo visível %s em %s" % [str(seen), str(view)])
		_check(is_equal_approx(seen.x, 1130.0) or is_equal_approx(seen.y, 618.0), "mundo sobrando nos dois eixos em %s" % str(view))
	_check(is_equal_approx((cam.call("zoom_for", Vector2(1280, 720)) as Vector2).x, 1280.0 / 1130.0), "16:9 mudou o enquadramento")


func _camp_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	var menu: Node = _scene.get_node("UI/Menu")
	_scene.call("select_tab", "settings")
	var row: Button = menu.find_child("Ajuste_resolution", true, false)
	if row == null:
		_check(false, "sem linha de resolução no acampamento")
		return
	var value := row.get_node("Valor") as Label
	store.call("set_resolution", Vector2i(1280, 720))
	row.pressed.emit()
	_check(value.text == "< 1280 × 800 >", "clique não avançou: %s" % value.text)
	store.call("set_value", "fullscreen", true)
	_check(row.disabled and value.text == "1920 × 1080", "tela cheia: %s travada=%s" % [value.text, row.disabled])
	store.call("set_value", "fullscreen", false)
	_check(not row.disabled and value.text == "< 1280 × 800 >", "fora da tela cheia: %s" % value.text)
	var page: Control = (load("res://scripts/pause_page_settings.gd") as GDScript).new()
	root.add_child(page)
	page.call("build", null)
	var names: Array = (page.call("items") as Array).map(func(c: Node) -> String: return str(c.name))
	_check(names.find("Ajuste_resolution") == 1, "linha na pausa %s" % str(names))
	page.free()


## Tela 21:9 lógica (1720 × 720).
func _wide_checks() -> void:
	var menu: Control = _scene.get_node("UI/Menu")
	var view := root.get_visible_rect().size
	_check(view.is_equal_approx(Vector2(1720, 720)), "a vista não alargou %s" % str(view))
	var panel: Control = menu.find_child("Painel_settings", true, false)
	_check(absf(panel.get_global_rect().end.x - (view.x - 24.0)) < 1.0, "painel solto da direita %s" % str(panel.get_global_rect()))
	var gear: Control = menu.find_child("Aba_settings", true, false)
	_check(absf(gear.get_global_rect().end.x - (view.x - 16.0)) < 1.0, "botão Ajustes %s" % str(gear.get_global_rect()))
	var host: Control = _scene.find_child("Moldura", true, false)
	_check(absf(host.get_global_rect().get_center().x - view.x * 0.5) < 1.0, "moldura fora do centro %s" % str(host.get_global_rect()))


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fail += msg + "; "


func _finish() -> bool:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("RESOLUTION_OK")
		quit()
	return true
