extends SceneTree

## Interface das vagas extras (plano 2026-12-08-vagas-e-repertorio, V4) com as vagas no teto (5 golpes, 5 potenciadores,
## 7 melhorias): a dock tem as 18 vagas (com a mira) e cabe na tela; a página Ataques da pausa lista os 10 golpes numa
## lista que rola até o golpe em foco; a página Status mostra as 7 melhorias em grade dentro do papel; a troca "vagas
## cheias" mostra uma carta por golpe (5) e por melhoria (7), todas dentro da tela, e a tecla [5] / [7] solta o certo.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_slots_ui_v4.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	player.set("dev_god", true)
	var bag: Node = player.get_node("MoveBag")
	var save: Node = root.get_node("SaveGame")
	var run: Node = _scene.get_node("RunDirector")
	var hud: Node = _scene.get_node("HUD")
	((save.call("data") as Dictionary)["pupg"] as Dictionary)["4"] = {"slotsDmg": 3, "slotsBuf": 2, "slotsStat": 3}
	player.call("_apply_species")
	var bonus := AllyBonus.new()
	bonus.slot_buf = 1
	bonus.slot_stat = 1
	player.call("set_bonus", bonus)
	for id: String in ["flamethrower", "thunder-shock", "gust", "water-gun", "vine-whip"]:
		bag.call("try_add", id)
	for id: String in ["work-up", "defense-curl", "wish", "bulk-up", "calm-mind"]:
		bag.call("try_add_buff", id)
	player.set("stat_stacks", {})
	(player.get("stat_order") as Array).clear()
	for id in ["atk", "spd", "def", "area", "syn_vortex", "cd", "xp"]:
		run.call("_give_stat", player, id)
	var moves: Array = bag.get("moves")
	var buffs: Array = bag.get("buffs")
	var order: Array = player.get("stat_order")
	_check(moves.size() == 5 and buffs.size() == 5 and order.size() == 7, "montagem: %d golpes, %d potenciadores, %d melhorias" % [moves.size(), buffs.size(), order.size()])
	var screen := root.get_visible_rect()
	# Dock: 18 vagas e dentro da tela.
	hud.call("_process", 0.016)
	await _frames(2)
	var dock := hud.call("piece", "Dock") as Control
	_check((dock.call("slots") as Array).size() == 5 + 5 + 7 + 1, "a dock tem %d vagas (esperado 18)" % (dock.call("slots") as Array).size())
	_check(screen.encloses(dock.get_global_rect()), "a dock passa da tela: %s" % str(dock.get_global_rect()))
	# Pausa: Ataques (lista que rola com o foco) e Status (grade das melhorias dentro do papel).
	var menu: Node = run.get_node("PauseMenu")
	run.call("set_paused", true)
	menu.call("open")
	await _frames(3)
	menu.call("select_tab", "moves")
	await _frames(3)
	var page := menu.get("_page") as Control
	var items: Array = page.call("items")
	_check(items.size() == 10, "Ataques lista %d golpes (esperado 10)" % items.size())
	var list := page.find_child("ListaGolpes", true, false) as ScrollContainer
	_check(list != null, "Ataques sem a lista que rola")
	if list != null and items.size() == 10:
		menu.call("_select", 9)
		await _frames(4)
		var last := (items[9] as Control).get_global_rect()
		_check(list.get_global_rect().grow(1.0).encloses(last), "o último golpe em foco não ficou à vista: %s fora de %s" % [str(last), str(list.get_global_rect())])
		_check(page.get_global_rect().grow(1.0).encloses(list.get_global_rect()), "a lista passa do papel")
		menu.call("_select", 0)
		await _frames(4)
		_check(list.get_global_rect().grow(1.0).encloses((items[0] as Control).get_global_rect()), "voltar ao 1º golpe não rolou a lista para cima")
	menu.call("select_tab", "status")
	await _frames(3)
	page = menu.get("_page") as Control
	var grids := page.find_children("*", "GridContainer", true, false)
	var stat_grid: GridContainer = null
	for g: Node in grids:
		if (g as GridContainer).get_child_count() == 7:
			stat_grid = g as GridContainer
	_check(stat_grid != null, "Status sem a grade das 7 melhorias")
	if stat_grid != null:
		_check(page.get_global_rect().grow(1.0).encloses(stat_grid.get_global_rect()), "a grade das melhorias passa do papel: %s" % str(stat_grid.get_global_rect()))
	menu.call("close")
	run.call("set_paused", false)
	await _frames(2)
	# Troca "vagas cheias": golpes (5 cartas) e melhorias (7 cartas).
	var ui: Node = _scene.get_node("LevelUI")
	ui.call("open_cards", 3, [{"kind": "new", "id": "ember", "title": "Brasa", "replace": true, "slot": "move"},
		{"kind": "stat", "id": "crit", "title": "Crítico", "desc": "", "replace": true}])
	await _frames(20)
	ui.set("_opened_ms", 0)
	ui.call("_choose", 0)
	await _frames(20)
	_cards_on_screen(ui, 5, "golpes")
	ui.set("_opened_ms", 0) # a proteção contra clique duplo usa tempo real
	_key(ui, KEY_5)
	await _frames(20)
	_check(not bag.call("has", "vine-whip") and bool(bag.call("has", "ember")), "[5] devia soltar o 5º golpe (Chicote de Vinha)")
	ui.call("close_cards", true)
	await _frames(2)
	ui.call("open_cards", 3, [{"kind": "stat", "id": "crit", "title": "Crítico", "desc": "", "replace": true}])
	await _frames(20)
	ui.set("_opened_ms", 0)
	ui.call("_choose", 0)
	await _frames(20)
	_cards_on_screen(ui, 7, "melhorias")
	ui.set("_opened_ms", 0)
	_key(ui, KEY_7)
	await _frames(20)
	_check(not order.has("xp") and order.has("crit"), "[7] devia soltar a 7ª melhoria (Aprendizado): %s" % str(order))
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SLOTS_UI_V4_OK")
		quit()
	_done = true


## `n` cartas à vista, todas inteiras dentro da tela e sem se sobrepor.
func _cards_on_screen(ui: Node, n: int, what: String) -> void:
	var panels: Array = ui.get("_panels")
	var shown: Array[Rect2] = []
	for p: PanelContainer in panels:
		if (p.get_parent() as Control).visible:
			shown.append(p.get_global_rect())
	_check(shown.size() == n, "troca de %s: %d cartas à vista (esperado %d)" % [what, shown.size(), n])
	var screen := root.get_visible_rect()
	for i in shown.size():
		_check(screen.encloses(shown[i]), "troca de %s: carta %d fora da tela %s" % [what, i + 1, str(shown[i])])
		for j in i:
			_check(not shown[i].intersects(shown[j]), "troca de %s: cartas %d e %d sobrepostas" % [what, j + 1, i + 1])


func _key(ui: Node, code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	ui._unhandled_input(e)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
