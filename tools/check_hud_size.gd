extends SceneTree

## Tamanho da HUD (plano 2026-12-08-tamanho-da-hud).
## Uso: godot --headless --path . --script res://tools/check_hud_size.gd
## Confere: o tamanho grava e volta do arquivo (de teste), começa em Grande e dá a volta; as escalas são 1,0 / 0,8 / 0,64;
## a raiz das peças tem escala k e tamanho vista / k (também depois de a janela mudar); Grande é a HUD de antes (raiz na
## origem, sem escala, do tamanho da vista, e o dock centrado embaixo); a mudança vale na hora durante a run; a seta do
## brilhante fica dentro da tela e na borda do lado do alvo nos três tamanhos; as linhas existem na pausa e no acampamento e
## avançam no clique; clima, vinheta do elite e clarão dos ativos ficam fora da raiz.

const TEST_FILE := "user://check_hud_size.cfg"
const SCALES: Array[float] = [1.0, 0.8, 0.64]
const SIZES: Array[String] = ["large", "normal", "small"]

var _scene: Node
var _frame := 0
var _fail := ""
var _foe: Node2D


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
		_hud_checks()
		root.size = Vector2i(1280, 800)
		return false
	if _frame == 9:
		_resize_checks()
		return _finish()
	return false


func _settings_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	_check(str(store.call("get_hud_size")) == "large", "padrão %s" % str(store.call("get_hud_size")))
	for i in SIZES.size():
		store.call("set_hud_size", SIZES[i])
		_check(is_equal_approx(float(store.call("hud_scale")), SCALES[i]), "escala de %s: %s" % [SIZES[i], str(store.call("hud_scale"))])
	store.call("set_hud_size", "normal")
	var fresh: Node = (load("res://scripts/game_settings.gd") as Script).new()
	fresh.set("path", TEST_FILE)
	root.add_child(fresh)
	_check(str(fresh.call("get_hud_size")) == "normal", "arquivo não guardou: %s" % str(fresh.call("get_hud_size")))
	_check(bool(fresh.call("get_value", "damage_numbers")), "ajuste bool perdeu o padrão")
	fresh.queue_free()
	store.call("set_hud_size", "small")
	store.call("next_hud_size")
	_check(str(store.call("get_hud_size")) == "large", "não deu a volta")


func _menu_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	var menu: Node = _scene.get_node("UI/Menu")
	_scene.call("select_tab", "settings")
	var row: Button = menu.find_child("Ajuste_hud_size", true, false)
	if row == null:
		_check(false, "sem linha de tamanho da HUD no acampamento")
	else:
		var value := row.get_node("Valor") as Label
		_check(value.text == "< GRANDE >", "acampamento: %s" % value.text)
		row.pressed.emit()
		_check(value.text == "< NORMAL >" and str(store.call("get_hud_size")) == "normal", "clique no acampamento: %s" % value.text)
	var page: Control = (load("res://scripts/pause_page_settings.gd") as GDScript).new()
	root.add_child(page)
	page.call("build", null)
	var b: Button = page.find_child("Ajuste_hud_size", true, false)
	var names: Array = (page.call("items") as Array).map(func(c: Node) -> String: return str(c.name))
	_check(b != null and names.has("Ajuste_hud_size"), "sem linha na pausa %s" % str(names))
	if b != null:
		b.pressed.emit()
		_check(str(store.call("get_hud_size")) == "small", "clique na pausa: %s" % str(store.call("get_hud_size")))
		_check(_has_text(b, "< PEQUENA >"), "pausa não repintou")
	page.free()
	store.call("set_hud_size", "large")


func _has_text(node: Node, text: String) -> bool:
	for l in node.find_children("*", "Label", true, false):
		if (l as Label).text == text:
			return true
	return false


func _hud_checks() -> void:
	var store: Node = root.get_node("GameSettings")
	var hud: Node = _scene.get_node("HUD")
	var scaled := hud.get_node_or_null("Scaled") as Control
	if scaled == null:
		_check(false, "sem raiz Scaled")
		return
	_check(hud.get_node_or_null("WeatherFx") != null and hud.get_node_or_null("EliteScreenFx") != null, "efeitos saíram da camada")
	var view := scaled.get_viewport().get_visible_rect().size
	# Grande: igual à HUD de antes.
	_check(scaled.position == Vector2.ZERO and scaled.scale == Vector2.ONE and scaled.size == view, "grande: pos %s escala %s tamanho %s vista %s" % [scaled.position, scaled.scale, scaled.size, view])
	var dock := hud.call("piece", "Dock") as Control
	var r := dock.get_global_rect()
	_check(absf(r.get_center().x - view.x * 0.5) <= 1.0 and r.end.y <= view.y and r.end.y > view.y - 40.0, "dock fora do lugar no grande %s" % r)
	# Seta do brilhante: um alvo bem à direita do jogador.
	var player := _scene.get_tree().get_first_node_in_group("player") as Node2D
	_foe = Node2D.new()
	_scene.add_child(_foe)
	_foe.add_to_group("shiny")
	_foe.global_position = player.global_position + Vector2(3000, 0)
	var arrows := hud.call("piece", "ShinyArrows") as Control
	for i in SIZES.size():
		store.call("set_hud_size", SIZES[i])
		var k := SCALES[i]
		_check(is_equal_approx(scaled.scale.x, k) and scaled.size.is_equal_approx(view / k), "%s: escala %s tamanho %s" % [SIZES[i], scaled.scale, scaled.size])
		_check(is_equal_approx(float(hud.call("hud_scale")), k), "hud_scale %s" % str(hud.call("hud_scale")))
		var d := dock.get_global_rect()
		_check(d.position.x >= 0.0 and d.end.x <= view.x and d.end.y <= view.y + 0.5 and absf(d.get_center().x - view.x * 0.5) <= 1.0, "%s: dock %s" % [SIZES[i], d])
		var card := (hud.call("piece", "PartnerCard") as Control).get_global_rect()
		_check(card.position.x >= 0.0 and card.position.y >= 0.0, "%s: cartão %s" % [SIZES[i], card])
		hud.call("_process", 0.016)
		if int(arrows.call("arrow_count")) != 1:
			_check(false, "%s: setas %d" % [SIZES[i], int(arrows.call("arrow_count"))])
			continue
		var at := scaled.get_global_transform() * (arrows.call("arrow_at", 0) as Vector2)
		var margin := float((arrows.get_script() as GDScript).get_script_constant_map()["MARGIN"]) * k
		_check(at.x > 0.0 and at.x < view.x and at.y > 0.0 and at.y < view.y, "%s: seta fora da tela %s" % [SIZES[i], at])
		_check(absf(at.x - (view.x - margin)) <= 1.0, "%s: seta não está na borda direita %s (esperado x=%.1f)" % [SIZES[i], at, view.x - margin])
	# Alvo à esquerda e acima: a seta vai para o canto de cima à esquerda, ainda na tela.
	_foe.global_position = player.global_position + Vector2(-3000, -3000)
	store.call("set_hud_size", "small")
	hud.call("_process", 0.016)
	var tl := scaled.get_global_transform() * (arrows.call("arrow_at", 0) as Vector2)
	_check(tl.x > 0.0 and tl.x < view.x * 0.2 and tl.y > 0.0 and tl.y < view.y * 0.3, "pequena: seta do canto %s" % tl)
	store.call("set_hud_size", "normal")


## Depois de a janela mudar (1280 × 800), a raiz acompanha a nova vista.
func _resize_checks() -> void:
	var hud: Node = _scene.get_node("HUD")
	var scaled := hud.get_node("Scaled") as Control
	var view := scaled.get_viewport().get_visible_rect().size
	_check(view.y > 721.0, "vista não mudou %s" % view)
	_check(scaled.size.is_equal_approx(view / 0.8), "depois da janela: %s (vista %s)" % [scaled.size, view])
	var store: Node = root.get_node("GameSettings")
	store.call("set_hud_size", "large")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_FILE))


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("HUD_SIZE_OK")
		quit()
	return true
