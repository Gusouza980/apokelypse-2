extends SceneTree

## Ensinar MT e usar Menta pela Pokédex (plano 2026-12-09-loja-kecleon, Ajustes pós-aprovação), em 1280×720.
## Uso: godot --headless --path . --script res://tools/check_pokedex_use.gd
## Confere: aba Golpes do Charmander (seu) tem "[X] Ensinar MT" com as MTs da Mochila que ele aprende (as mesmas de
## KecleonShop.can_learn; a que ele não aprende fica fora); [X] abre o seletor sobre a lista (a lista some), Esc fecha só o
## seletor; ensinar grava a linha, gasta a MT, fecha o seletor e mostra o resultado e a MT aprendida; sem MT o botão
## apaga e [X] não abre; o X do controle abre; quem você só viu não tem botão; aba Dados: "[X] Menta ×1" na linha da
## natureza, o quadro 5 × 5 com as 25 naturezas (a atual apagada) cabe na tela sem cortar nome; escolher troca a natureza
## da linha e gasta a Menta; depois disso os filtros e a lista seguem funcionando; nenhum nó novo na lista virtual.

var _scene: Node
var _dex: Node
var _wait := 0
var _step := 0
var _fail := ""
var _nodes := 0


func _initialize() -> void:
	root.size = Vector2i(1280, 720)
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7, 158] as Array[int]
	cfg.seen = [5] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	_dex.call("_unhandled_input", e)


func _esc() -> void:
	var e := InputEventAction.new()
	e.action = "ui_cancel"
	e.pressed = true
	_dex.call("_unhandled_input", e)


func _body() -> Node:
	return _dex.get("_body") as Node


func _find(name_: String) -> Node:
	return _body().find_child(name_, true, false)


func _pop() -> Control:
	return _dex.get("_use_pop") as Control


func _keys() -> Dictionary:
	return _dex.get("use_keys")


## Tudo o que está visível no seletor cabe nele e na tela; texto de tecla sem corte.
func _fits(what: String) -> void:
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 720)).grow(1.0)
	var pop := _pop().get_global_rect().grow(1.0)
	_check(screen.encloses(pop), "%s: seletor fora da tela %s" % [what, str(pop)])
	for b: Button in _keys().values():
		var r := b.get_global_rect()
		_check(pop.encloses(r), "%s: tecla %s fora do seletor (%s em %s)" % [what, b.name, str(r), str(pop)])
		var font := b.get_theme_font("font")
		var box := b.get_theme_stylebox("normal")
		var need := font.get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x + box.content_margin_left + box.content_margin_right
		if b.icon:
			need += float(b.get_theme_constant("icon_max_width")) + float(b.get_theme_constant("h_separation"))
		_check(need <= b.size.x + 0.5, "%s: '%s' corta (%d > %d)" % [what, b.text, int(need), int(b.size.x)])
	for n in _pop().find_children("*", "Label", true, false):
		var l := n as Label
		if l.is_visible_in_tree() and l.text != "":
			_check(pop.encloses(l.get_global_rect()), "%s: rótulo '%s' fora do seletor" % [what, l.text])


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	var data: Dictionary = root.get_node("SaveGame").call("data")
	match _step:
		0:
			data["bag"] = {"mint": 1}
			data["tms"] = {"dragon-claw": 1, "psycho-cut": 1}
			data["ptm"] = {}
			data["pnat"] = {}
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
			_nodes = (_dex.get("_list") as Control).get_child_count()
			_dex.call("_select", 4)
			_dex.call("_set_tab", 1)
			_step = 1
			_wait = 0
		1:
			var btn := _find("BotaoEnsinarMT") as Button
			_check(btn != null and not btn.disabled, "aba Golpes sem o botão Ensinar MT")
			_check(not KecleonShop.can_learn(data, 4, "psycho-cut") and KecleonShop.can_learn(data, 4, "dragon-claw"), "premissa: Charmander aprende Garra de Dragão e não Corte Psíquico")
			_check((_find("DicaUso") as Label).text == "1 MT da Mochila que ele aprende.", "dica: " + (_find("DicaUso") as Label).text)
			_key(KEY_X)
			_check(str(_dex.get("_use_kind")) == "tm" and _pop().visible and not (_dex.get("_list_scroll") as Control).visible, "[X] não abriu o seletor de MT")
			_check(_keys().has("tm:dragon-claw") and not _keys().has("tm:psycho-cut") and _keys().size() == 1, "MTs no seletor: %s" % str(_keys().keys()))
			_step = 2
			_wait = 0
		2:
			_fits("MT")
			var focus := root.gui_get_focus_owner()
			_check(focus == _keys()["tm:dragon-claw"], "foco não foi para a MT (%s)" % str(focus))
			_esc()
			_check(str(_dex.get("_use_kind")) == "" and not _pop().visible and (_dex.get("_list_scroll") as Control).visible and _dex.is_visible_in_tree(), "Esc devia fechar só o seletor")
			_key(KEY_X)
			(_keys()["tm:dragon-claw"] as Button).pressed.emit()
			_check(KecleonShop.taught(data, 4) == (["dragon-claw"] as Array[String]) and KecleonShop.tm_count(data, "dragon-claw") == 0, "ensinar pela Pokédex: %s" % str(data["ptm"]))
			_check(KecleonShop.taught(data, 6) == (["dragon-claw"] as Array[String]), "a linha toda aprende")
			_check(not _pop().visible and str(_dex.get("_use_kind")) == "", "seletor ficou aberto")
			var msg := _find("ResultadoUso") as Label
			_check(msg != null and msg.text.begins_with("Charmander aprendeu Garra de Dragão"), "resultado: %s" % (msg.text if msg else "nenhum"))
			_check(_find("GradeMT") != null, "a MT aprendida não apareceu na aba")
			var btn := _find("BotaoEnsinarMT") as Button
			_check(btn.disabled, "sem MT que ele aprende, o botão devia apagar")
			_key(KEY_X)
			_check(str(_dex.get("_use_kind")) == "", "[X] abriu sem MT")
			# Controle: X abre (outra MT que ele aprende).
			data["tms"] = {KecleonShop.learnable(data, 4)[0]: 1}
			_dex.call("_fill_detail")
			var pad := InputEventJoypadButton.new()
			pad.button_index = JOY_BUTTON_X
			pad.pressed = true
			_dex.call("_unhandled_input", pad)
			_check(str(_dex.get("_use_kind")) == "tm", "X do controle não abriu (%s)" % str(data["tms"]))
			_esc()
			# Só visto: sem botão e [X] não abre.
			_dex.call("_select", 5)
			_check(_find("BotaoEnsinarMT") == null, "Charmeleon só visto ganhou o botão")
			_key(KEY_X)
			_check(str(_dex.get("_use_kind")) == "", "[X] abriu para quem não é seu")
			# Menta, aba Dados.
			_dex.call("_select", 4)
			_dex.call("_set_tab", 0)
			var mint := _find("BotaoMenta") as Button
			_check(mint != null and not mint.disabled and mint.text == "[X] Menta ×1", "botão da Menta: %s" % (mint.text if mint else "nenhum"))
			_key(KEY_X)
			_check(str(_dex.get("_use_kind")) == "mint" and _pop().visible, "[X] não abriu a Menta")
			var nats := 0
			for k: String in _keys().keys():
				if k.begins_with("nat:"):
					nats += 1
			var cur := Natures.of_save(data, 4)
			_check(nats == 25 and (_keys()["nat:" + cur] as Button).disabled, "naturezas: %d, atual %s" % [nats, cur])
			_check((_pop().find_child("QuadroNaturezas", true, false) as GridContainer).columns == 6, "quadro 5 × 5 com cabeçalhos")
			_step = 3
			_wait = 0
		3:
			_fits("Menta")
			var cur := Natures.of_save(data, 4)
			var pick := "adamant" if cur != "adamant" else "modest"
			(_keys()["nat:" + pick] as Button).pressed.emit()
			_check(Natures.of_save(data, 4) == pick and Natures.of_save(data, 5) == pick and KecleonShop.count(data, "mint") == 0, "Menta pela Pokédex: %s" % str(data["pnat"]))
			_check(not _pop().visible, "seletor da Menta ficou aberto")
			var msg := _find("ResultadoUso") as Label
			_check(msg != null and msg.text.ends_with("agora é %s." % str(Natures.info(pick)["name"])), "resultado da Menta: %s" % (msg.text if msg else "nenhum"))
			_check((_find("NomeNatureza") as Label).text == str(Natures.info(pick)["name"]), "a ficha não mostrou a natureza nova")
			var mint := _find("BotaoMenta") as Button
			_check(mint.disabled and mint.text == "Sem Menta", "sem Menta o botão devia apagar")
			_key(KEY_X)
			_check(str(_dex.get("_use_kind")) == "", "[X] abriu sem Menta")
			# Filtros e lista seguem iguais.
			_key(KEY_S)
			_check(int(_dex.get("_f_status")) == 1 and (_dex.get("_rows_dex") as Array).size() == 4, "filtro depois do uso: %s" % str(_dex.get("_rows_dex")))
			_dex.call("clear_filters")
			_check((_dex.get("_list") as Control).get_child_count() == _nodes, "a lista virtual ganhou nós")
			if _fail == "":
				print("check_pokedex_use: OK")
			else:
				print("check_pokedex_use: FALHOU: " + _fail)
			quit(0 if _fail == "" else 1)
			return true
	return false
