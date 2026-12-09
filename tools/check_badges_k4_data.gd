extends SceneTree

## Insígnias, K4 (plano docs/plans/2026-12-09-kanto.md): dados dos marcos, contagem, save e o estojo de insígnias.
## Uso: godot --headless --path . --script res://tools/check_badges_k4_data.gd
## Confere: `badge_sets` de Kanto (4 Segundo Fôlego, 8 Campeão, números) e os retratos dos 8 líderes; contagem de 0 a 8 pelo
## save; marcos ativos com 3, 4, 7 e 8; begin_run (Segundo Fôlego uma vez por run, recomeça na run seguinte; vaga só com 8);
## record_win diz o marco que a insígnia acabou de liberar (e só uma vez); ida e volta pelo JSON e save antigo sem o campo;
## o estojo no acampamento: botão na aba Jogar, abre, 8 cartões com retrato, contagem, marcos, setas andam entre cartões,
## Esc volta ao botão; com 4 e com 8 insígnias os marcos acendem.

var _scene: Node
var _case: Control
var _step := 0
var _wait := 0
var _fail := ""


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	_data_checks()
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _data_checks() -> void:
	Regions.ensure()
	var r := Regions.region("kanto")
	_check(r != null and r.sets.size() == 2, "Kanto devia ter 2 marcos")
	if r == null or r.sets.size() < 2:
		return
	var wind := r.sets[0]
	var champ := r.sets[1]
	_check(wind.id == Regions.SET_SECOND_WIND and wind.need == 4 and wind.name == "Segundo Fôlego", "marco de 4: %s %d" % [wind.id, wind.need])
	_check(is_equal_approx(wind.revive_hp, 0.5) and wind.grace_s > 0.0 and wind.wave_r > 0.0 and wind.wave_push > 0.0 and wind.wave_time > 0.0,
		"números do Segundo Fôlego")
	_check(champ.id == Regions.SET_CHAMPION and champ.need == 8 and champ.slot_dmg == 1, "marco de 8: %s %d %d" % [champ.id, champ.need, champ.slot_dmg])
	var gyms := 0
	for s in r.sites:
		if s.kind != Regions.KIND_GYM:
			continue
		gyms += 1
		_check(s.portrait != "" and ResourceLoader.exists(s.portrait) and load(s.portrait) is Texture2D, "retrato de %s: %s" % [s.leader, s.portrait])
		_check(is_equal_approx(s.badge_bonus, 0.08), "bônus de %s" % s.badge_name)
	_check(gyms == 8, "8 ginásios: %d" % gyms)
	# Contagem e marcos.
	var save := {"regions": {}}
	for n in 9:
		Regions.grant_badges_for_test(save, "kanto", n)
		_check(Regions.badge_count(save, "kanto") == n and Regions.badge_total(save) == n, "contagem %d: %d" % [n, Regions.badge_count(save, "kanto")])
	for pair: Array in [[0, 0], [3, 0], [4, 1], [7, 1], [8, 2]]:
		Regions.grant_badges_for_test(save, "kanto", int(pair[0]))
		_check(Regions.active_sets(save).size() == int(pair[1]), "%d insígnias: %d marcos ativos" % [pair[0], Regions.active_sets(save).size()])
	# begin_run: Segundo Fôlego uma vez por run; a vaga só com 8.
	for pair: Array in [[3, false, 0], [4, true, 0], [7, true, 0], [8, true, 1]]:
		Regions.grant_badges_for_test(save, "kanto", int(pair[0]))
		Regions.begin_run(save)
		_check((Regions.second_wind != null) == bool(pair[1]) and Regions.slot_dmg == int(pair[2]),
			"%d insígnias: fôlego %s, vagas %d" % [pair[0], Regions.second_wind != null, Regions.slot_dmg])
		var first := Regions.take_second_wind()
		var second := Regions.take_second_wind()
		_check((first != null) == bool(pair[1]) and second == null, "%d insígnias: o fôlego devia valer uma vez só" % pair[0])
	Regions.begin_run(save)
	_check(Regions.take_second_wind() != null, "a run seguinte devia ter o fôlego de novo")
	Regions.begin_run({})
	_check(Regions.second_wind == null and Regions.slot_dmg == 0 and Regions.run_sets.is_empty(), "save vazio sem marcos")
	# record_win: o marco liberado agora (e não de novo).
	Regions.grant_badges_for_test(save, "kanto", 3)
	var out := Regions.record_win(save, "celadon_gym", "easy", 5)
	_check(out.get("sets_new") == ["Segundo Fôlego"], "4ª insígnia: %s" % [out.get("sets_new")])
	out = Regions.record_win(save, "celadon_gym", "hard", 6)
	_check((out.get("sets_new") as Array).is_empty(), "vitória repetida não libera nada: %s" % [out.get("sets_new")])
	out = Regions.record_win(save, "mt_moon", "easy", 7)
	_check((out.get("sets_new") as Array).is_empty(), "local especial não libera marco")
	Regions.grant_badges_for_test(save, "kanto", 7)
	out = Regions.record_win(save, "viridian_gym", "normal", 8)
	_check(out.get("sets_new") == ["Campeão"] and Regions.badge_count(save, "kanto") == 8, "8ª insígnia: %s" % [out.get("sets_new")])
	# Ida e volta pelo JSON e save antigo.
	var back: Dictionary = JSON.parse_string(JSON.stringify(save))
	Regions.sanitize(back)
	_check(Regions.badge_count(back, "kanto") == 8 and Regions.active_sets(back).size() == 2, "JSON perdeu insígnias")
	var old := {"coins": 10}
	Regions.sanitize(old)
	_check(Regions.badge_count(old, "kanto") == 0 and Regions.active_sets(old).is_empty(), "save antigo com marco")


func _process(_delta: float) -> bool:
	_wait += 1
	match _step:
		0:
			if _wait < 3 or _fail != "":
				return _fail != "" and _finish()
			var save: Node = root.get_node("SaveGame")
			save.call("use_memory_defaults")
			_scene.call("back_to_title")
			var menu: Node = _scene.get_node("UI/Menu")
			var btn := menu.find_child("Insignias", true, false) as Button
			_check(btn != null and btn.is_visible_in_tree(), "botão Insígnias na aba Jogar")
			if btn == null:
				return _finish()
			_check((btn.get_node("Sub") as Label).text.begins_with("0 / 8") and (btn.get_node("Sub") as Label).text.contains("Segundo Fôlego com 4"),
				"legenda: %s" % (btn.get_node("Sub") as Label).text)
			btn.pressed.emit()
			_case = _scene.get("_badges")
			_check(_case.is_visible_in_tree() and str(_scene.get("_open_screen")) == "badges", "o estojo não abriu")
			_check(_case.find_children("Insignia_*", "Button", true, false).size() == 8, "8 cartões")
			_check(str(_case.call("count_text")) == "0 / 8", "contagem: %s" % _case.call("count_text"))
			_check(str(_case.call("set_state", "second_wind")).strip_edges() == "FALTAM 4" and str(_case.call("set_state", "champion")).strip_edges() == "FALTAM 8",
				"marcos: %s / %s" % [_case.call("set_state", "second_wind"), _case.call("set_state", "champion")])
			_check(str(_case.call("selected")) == "pewter_gym", "começa na 1ª que falta: %s" % _case.call("selected"))
			for id: String in (_case.get("_portraits") as Dictionary).keys():
				_check((_case.get("_portraits") as Dictionary)[id] != null, "sem retrato: %s" % id)
			_check(str(_case.call("detail_text")).contains("Brock") and str(_case.call("detail_text")).contains("+8% no dano de golpes de Pedra"),
				"detalhe: %s" % _case.call("detail_text"))
			_step = 1
			_wait = 0
		1:
			if _wait < 2:
				return false
			var owner_focus := root.gui_get_focus_owner()
			_check(owner_focus != null and str(owner_focus.name) == "Insignia_pewter_gym", "foco inicial: %s" % [owner_focus])
			_push("ui_right")
			_step = 2
			_wait = 0
		2:
			_check(str(_case.call("selected")) == "cerulean_gym", "seta para a direita: %s" % _case.call("selected"))
			_push("ui_down")
			_step = 3
		3:
			_check(str(_case.call("selected")) == "saffron_gym", "seta para baixo: %s" % _case.call("selected"))
			_push("ui_cancel")
			_step = 4
		4:
			_check(not _case.is_visible_in_tree() and (_scene.get_node("UI/Menu") as Control).visible, "Esc devia fechar o estojo")
			var data: Dictionary = root.get_node("SaveGame").call("data")
			Regions.grant_badges_for_test(data, "kanto", 4)
			_scene.call("open_badges")
			_check(str(_case.call("count_text")) == "4 / 8", "contagem com 4: %s" % _case.call("count_text"))
			_check(str(_case.call("set_state", "second_wind")).strip_edges() == "ATIVO" and str(_case.call("set_state", "champion")).strip_edges() == "FALTAM 4",
				"marcos com 4: %s / %s" % [_case.call("set_state", "second_wind"), _case.call("set_state", "champion")])
			_check(str(_case.call("selected")) == "fuchsia_gym", "com 4, a 1ª que falta: %s" % _case.call("selected"))
			_case.call("select", "pewter_gym")
			_check(str(_case.call("detail_text")).contains("Conquistada"), "detalhe da conquistada: %s" % _case.call("detail_text"))
			_scene.call("back_to_title")
			Regions.grant_badges_for_test(data, "kanto", 8)
			_scene.call("open_badges")
			_check(str(_case.call("count_text")) == "8 / 8" and str(_case.call("set_state", "champion")).strip_edges() == "ATIVO", "com 8: %s" % _case.call("set_state", "champion"))
			_scene.call("back_to_title")
			var sub := (_scene.get_node("UI/Menu").find_child("Insignias", true, false) as Button).get_node("Sub") as Label
			_check(sub.text == "8 / 8 conquistadas · Campeão ativo", "legenda com 8: %s" % sub.text)
			return _finish()
	return false


func _push(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	root.push_input(ev)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _finish() -> bool:
	if _fail == "":
		print("check_badges_k4_data: OK")
		quit(0)
	else:
		push_error(_fail)
		quit(1)
	return true
