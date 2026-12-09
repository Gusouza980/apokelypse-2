extends SceneTree

## Telas da Maestria (plano 2026-12-09-maestria): com dados de exemplo só na memória (tools/mastery_fixture.gd), em
## 1280×720 confere a opção "Maestria" na aba Progresso (subtítulo com níveis e medalhas); a tela aberta pela opção
## (18 tipos, total certo, o tipo do parceiro escolhido, nível e Pokémon do Fogo, híbrido no Veneno, Dragão no máximo);
## que nenhum Label sai do retângulo do pai nem da tela nos 18 tipos; setas trocam o tipo; Esc fecha e devolve o foco à
## opção. Depois, nos três tamanhos de HUD, o fim da run com payout["mastery"] (subiu de nível, medalha nova; e um
## Pokémon com as 3 medalhas): seção, textos, selos e nada fora da coluna/tela.
## Uso: godot --headless --path . --script res://tools/check_mastery_ui.gd

const Fixture := preload("res://tools/mastery_fixture.gd")
const VIEW := Rect2(0, 0, 1280, 720)

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _run() -> void:
	root.size = Vector2i(1280, 720)
	Fixture.fill(self)
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(3)
	await _camp_option()
	await _screen()
	_scene.free()
	await _frames(1)
	await _run_end()
	if _fail != "":
		quit(1)
	else:
		print("MASTERY_UI_OK")
		quit()
	_done = true


func _camp_option() -> void:
	_scene.call("select_tab", "progress")
	await _frames(2)
	var menu: Node = _scene.get_node("UI/Menu")
	var opt := menu.find_child("Maestria", true, false) as Button
	_check(opt != null, "sem opção Maestria no Progresso")
	if opt == null:
		return
	var sub := opt.get_node("Sub") as Label
	var want := "%d / 540 níveis · %d medalhas" % [Fixture.LEVELS, Fixture.MEDALS]
	_check(sub.text == want, "subtítulo da Maestria: %s (queria %s)" % [sub.text, want])
	_check(VIEW.encloses(opt.get_global_rect()), "opção Maestria fora da tela: %s" % str(opt.get_global_rect()))
	_check(opt.get_global_rect().encloses(sub.get_global_rect()), "subtítulo estoura a opção: %s" % str(sub.get_global_rect()))
	opt.grab_focus()
	await _frames(1)
	_press(KEY_ENTER)
	await _frames(3)


func _screen() -> void:
	var ui := _scene.get("_mastery") as Control
	_check(ui != null and ui.is_visible_in_tree(), "Enter na opção não abriu a Maestria")
	if ui == null or not ui.is_visible_in_tree():
		return
	_check(VIEW.encloses(ui.get_global_rect()), "tela fora da vista: %s" % str(ui.get_global_rect()))
	var cells: Array = ui.call("type_cells")
	_check(cells.size() == 18, "tipos na grade: %d" % cells.size())
	_check(cells.has("FOGO|12") and cells.has("ÁGUA|5") and cells.has("DRAGÃO|30") and cells.has("VENENO|3"), "cartões: %s" % str(cells))
	_check(str(ui.call("selected_type")) == "fire", "abriu em %s (parceiro é Fogo)" % str(ui.call("selected_type")))
	var lines: Array = ui.call("detail_lines")
	_check(lines[0] == "FOGO" and lines[1] == "NV. 12 / 30", "cabeçalho: %s" % str(lines.slice(0, 2)))
	_check(str(lines[2]).ends_with("Queimadura"), "estado: %s" % str(lines[2]))
	_check(str(lines[3]).begins_with("PRÓXIMO · NV. 13 "), "próximo: %s" % str(lines[3]))
	_check(lines[4] == "%d / 540" % Fixture.LEVELS and lines[5] == "%d medalhas" % Fixture.MEDALS, "total: %s %s" % [lines[4], lines[5]])
	_check(lines.has("prim|Charmander|3|max") and lines.has("prim|Ponyta|2|4200/12000"), "Pokémon do Fogo: %s" % str(lines.slice(6)))
	await _frames(2)
	_fits(ui, "fogo")
	# Setas: → anda na linha, ↓ na coluna.
	var focus := root.gui_get_focus_owner()
	_check(focus != null and str(focus.name) == "Tipo_fire", "foco ao abrir: %s" % (str(focus.name) if focus else "nenhum"))
	_press(KEY_RIGHT)
	await _frames(2)
	_check(str(ui.call("selected_type")) == "water", "→ foi para %s" % str(ui.call("selected_type")))
	_press(KEY_DOWN)
	await _frames(2)
	_check(str(ui.call("selected_type")) == "ice", "↓ foi para %s" % str(ui.call("selected_type")))
	_press(KEY_DOWN)
	await _frames(2)
	_press(KEY_LEFT)
	await _frames(2)
	_check(str(ui.call("selected_type")) == "poison", "↓ ← foi para %s" % str(ui.call("selected_type")))
	lines = ui.call("detail_lines")
	_check(lines.has("sec|Bulbasaur|1|4100/6000") and lines.has("prim|Grimer|2|5000/6000"), "Veneno: %s" % str(lines.slice(6)))
	_press(KEY_LEFT)
	await _frames(2)
	_check(str(ui.call("selected_type")) == "fighting", "← foi para %s" % str(ui.call("selected_type")))
	# Todos os tipos cabem.
	for t: String in Mastery.TYPES:
		ui.call("select_type", t)
		await _frames(2)
		_fits(ui, t)
	ui.call("select_type", "dragon")
	lines = ui.call("detail_lines")
	_check(str(lines[3]).begins_with("MÁXIMO"), "dragão no 30: %s" % str(lines[3]))
	# Esc fecha e o foco volta para a opção.
	_press(KEY_ESCAPE)
	await _frames(3)
	_check(not ui.is_visible_in_tree(), "Esc não fechou a Maestria")
	focus = root.gui_get_focus_owner()
	_check(focus != null and str(focus.name) == "Maestria", "foco depois de fechar: %s" % (str(focus.name) if focus else "nenhum"))


## Nenhum Label visível sai do retângulo do pai (fora das rolagens, nem da tela); conteúdo das rolagens sem estourar
## a largura.
func _fits(ui: Control, tag: String) -> void:
	for n in ui.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text == "":
			continue
		var r := l.get_global_rect()
		var parent := l.get_parent() as Control
		if parent:
			_check(parent.get_global_rect().grow(0.5).encloses(r), "[%s] '%s' estoura o pai %s: %s em %s" % [tag, l.text, parent.name, str(r), str(parent.get_global_rect())])
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.clip_text:
			var w := (l.get_theme_font("font")).get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			_check(w <= r.size.x + 0.5, "[%s] '%s' mais largo que o rótulo (%.0f > %.0f)" % [tag, l.text, w, r.size.x])
		if _in_scroll(l) == null:
			_check(VIEW.encloses(r), "[%s] '%s' fora da tela: %s" % [tag, l.text, str(r)])
	for n in ui.find_children("*", "ScrollContainer", true, false):
		var sc := n as ScrollContainer
		var inner := sc.get_child(0) as Control
		var room := sc.size.x - sc.get_v_scroll_bar().size.x
		_check(inner.get_combined_minimum_size().x <= room + 0.5, "[%s] rolagem %s larga demais: %.0f > %.0f" % [tag, sc.get_path(), inner.get_combined_minimum_size().x, room])
		_check(VIEW.encloses(sc.get_global_rect()), "[%s] rolagem fora da tela" % tag)


func _in_scroll(c: Node) -> ScrollContainer:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return p as ScrollContainer
		p = p.get_parent()
	return null


func _payout_up() -> Dictionary:
	return {"coins": 140, "total_coins": 1900, "parts": {"time": 80, "kills": 60}, "record": true, "ticket": 1, "cap": 100,
		"mastery": {"dex": 1, "name": "Bulbasaur", "kills": 1340, "total": 4100,
			"medals": [{"type": "grass", "sec": false, "idx": 1, "need": 3000}],
			"rows": [{"type": "grass", "sec": false, "count": 2, "have": 4100, "need": 6000, "lv_from": 1, "lv_to": 2},
				{"type": "poison", "sec": true, "count": 1, "have": 4100, "need": 6000, "lv_from": 3, "lv_to": 3}]}}


func _payout_max() -> Dictionary:
	return {"coins": 90, "total_coins": 1990,
		"mastery": {"dex": 4, "name": "Charmander", "kills": 12345, "total": 30000,
			"medals": [{"type": "fire", "sec": false, "idx": 2, "need": 6000}],
			"rows": [{"type": "fire", "sec": false, "count": 3, "have": 30000, "need": 0, "lv_from": 11, "lv_to": 12}]}}


func _run_end() -> void:
	var settings: Node = root.get_node("GameSettings")
	var was := str(settings.call("get_hud_size"))
	var end: CanvasLayer = (load("res://scripts/run_end_ui.gd") as GDScript).new()
	root.add_child(end)
	await _frames(1)
	for size_id: String in ["large", "normal", "small"]:
		settings.call("set_hud_size", size_id)
		await _frames(1)
		end.call("show_result", true, "15:00", 12, 1340, _payout_up())
		await _frames(4)
		var ml: Array = end.call("mastery_lines")
		var want: Array[String] = ["Maestria · Bulbasaur", "+1.340 derrotados nesta run · total 4.100",
			"grass|prim|Nv. 1 → 2|2|1|4.100 / 6.000", "poison|sec|Nv. 3|1|0|4.100 / 6.000"]
		_check(ml == want, "[%s] seção: %s" % [size_id, str(ml)])
		var rewards := str(end.call("reward_text"))
		_check(rewards.contains("Nova medalha!") and rewards.contains("Maestria de %s Nv. 2!" % Mastery.type_name("grass")), "[%s] selos: %s" % [size_id, rewards])
		_end_fits(end, size_id)
		end.call("show_result", false, "08:12", 9, 12345, _payout_max())
		await _frames(4)
		ml = end.call("mastery_lines")
		_check(ml.size() == 3 and ml[2] == "fire|prim|Nv. 11 → 12|3|1|max", "[%s] máxima: %s" % [size_id, str(ml)])
		_end_fits(end, size_id + "/max")
		end.call("show_result", true, "15:00", 12, 10, {"coins": 5, "total_coins": 5})
		await _frames(2)
		_check((end.call("mastery_lines") as Array).is_empty() and not (end.get("_mastery_panel") as Control).visible, "[%s] seção sem payout" % size_id)
	settings.call("set_hud_size", was)
	end.free()


func _end_fits(end: CanvasLayer, tag: String) -> void:
	var panel := end.get("_mastery_panel") as Control
	_check(panel.visible, "[%s] seção escondida" % tag)
	var pr := panel.get_global_rect()
	_check(pr.position.x >= 0.0 and pr.end.x <= 1280.0, "[%s] seção fora da tela: %s" % [tag, str(pr)])
	_check(panel.get_combined_minimum_size().x <= 660.5, "[%s] seção mais larga que a coluna: %.0f" % [tag, panel.get_combined_minimum_size().x])
	var heights := {}
	for row in (end.get("_mastery_list") as Control).get_children():
		heights[roundi((row as Control).size.y)] = true
	_check(heights.size() == 1, "[%s] linhas de alturas diferentes: %s" % [tag, str(heights.keys())])
	for n in panel.find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text == "":
			continue
		_check(pr.encloses(l.get_global_rect()), "[%s] '%s' fora da seção" % [tag, l.text])
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var w := l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
			_check(w <= l.size.x + 0.5, "[%s] '%s' mais largo que o rótulo" % [tag, l.text])
	var reward := end.get("_reward_panel") as Control
	for b in (end.get("_badges") as Control).get_children():
		if (b as Control).is_queued_for_deletion():
			continue
		_check(reward.get_global_rect().grow(0.5).encloses((b as Control).get_global_rect()), "[%s] selo fora das recompensas: %s" % [tag, (b as Label).text])
