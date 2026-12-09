extends SceneTree

## Tenda do Pokémon, visual (plano 2026-12-08-melhorias-tenda-pokemon, M3): as 5 fichas novas (Toxinas, Contágio,
## Rajada, Golpe inicial e Segundo golpe inicial) com ícone próprio, cor, nome curto e efeito no "Seu bônus"; o
## seletor de ataque (só abre com a melhoria comprada, "(de série)", o escolhido destacado, "Ao acaso" e sem o 1º
## golpe no Segundo, setas presas na grade, Esc fecha, a escolha vai para o save e aparece na ficha); o Segundo sem
## Repertório mostra "Precisa de Repertório"; as 22 fichas rolam e o "Seu bônus" com tudo comprado não se sobrepõe.
## Uso: godot --headless --path . --script res://tools/check_tent_ui_m3.gd   (sem --fixed-fps: usa frames, não tempo)

const NEW := ["dotdmg", "dotcd", "shots", "start", "start2"]

var _scene: Node
var _ui: Control
var _started := false
var _done := false
var _fails: Array[String] = []


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, msg: String) -> void:
	if not ok:
		_fails.append(msg)
		push_error(msg)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _nodes() -> Dictionary:
	return _ui.get("_nodes")


func _seal(id: String) -> String:
	return ((_nodes()["poke/%s" % id] as Dictionary)["seal_text"] as Label).text


func _unit(id: String) -> String:
	return ((_nodes()["poke/%s" % id] as Dictionary)["unit"] as Label).text


func _press(id: String) -> void:
	((_nodes()["poke/%s" % id] as Dictionary)["button"] as Button).pressed.emit()


func _bonus() -> Array[String]:
	var out: Array[String] = []
	for slot: Dictionary in _ui.get("_bonus_poke"):
		if (slot["amount"] as Label).visible:
			out.append("%s %s" % [(slot["amount"] as Label).text, (slot["label"] as Label).text])
	return out


func _run() -> void:
	await _frames(3)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	data["coins"] = 100000
	data["pupg"] = {"4": {}}
	_scene.call("open_upgrades")
	await _frames(3)
	_ui = _scene.get("_upgrades")
	_check(_ui.visible and _ui.call("current_kind") == "poke", "a Tenda abriu no Pokémon")
	var SP: GDScript = load("res://scripts/start_pick.gd")

	# 1. As 22 fichas, as 5 novas com ícone 12×12 próprio (diferente entre si e de toda outra ficha da Tenda).
	var cards: Array = (_ui.get("_cards") as Dictionary)["poke"]
	_check(cards.size() == 22, "22 fichas do Pokémon (%d)" % cards.size())
	var up: Node = root.get_node("Upgrades")
	var seen := {}
	for kind in ["poke", "trainer"]:
		for id: String in up.call("ids", kind):
			var tex := UiIcons.upgrade_icon(id, kind)
			_check(tex.get_width() == 12 and tex.get_height() == 12, "ícone 12×12 de %s/%s" % [kind, id])
			var bytes := tex.get_image().get_data()
			if NEW.has(id) and kind == "poke":
				_check(not seen.has(bytes), "o ícone de %s repete o de %s" % [id, seen.get(bytes, "")])
			elif seen.has(bytes) and NEW.has(str(seen[bytes]).trim_prefix("poke/")):
				_check(false, "o ícone de %s/%s repete o de %s" % [kind, id, seen[bytes]])
			seen[bytes] = "%s/%s" % [kind, id]
	for id: String in NEW:
		_check((_ui.get("ACCENT") as Dictionary).has(id) or (_ui.get("POKE_ACCENT") as Dictionary).has(id), "cor de %s" % id)
	_check(str(_ui.call("_short_of", "poke", "start")) == "GOLPE INIC." and str(_ui.call("_short_of", "trainer", "start")) == "ARRANQUE", "nome curto do start nas duas abas")

	# 2. Toxinas, Contágio e Rajada: compra pela ficha, aviso com o efeito, "agora" e "Seu bônus".
	_press("dotdmg")
	await _frames(1)
	var note := _ui.get("_note") as Label
	_check(note.text == "TOXINAS  NÍVEL 1: +6% DE DANO DE QUEIMADURA E VENENO", "aviso da compra de Toxinas: %s" % note.text)
	data["pupg"] = {"4": {"dotdmg": 8, "dotcd": 6, "shots": 2}}
	_ui.call("refresh")
	await _frames(1)
	_check(((_nodes()["poke/dotdmg"] as Dictionary)["now"] as Label).text == "AGORA    +48%", "agora das Toxinas: %s" % ((_nodes()["poke/dotdmg"] as Dictionary)["now"] as Label).text)
	_check(((_nodes()["poke/dotcd"] as Dictionary)["now"] as Label).text == "AGORA    -30%", "agora do Contágio")
	_check(UpgradeText.total(_unit("dotdmg"), 8) == "+48% de dano de queimadura e veneno", "total das Toxinas")
	_check(_bonus() == ["+48% TOXINAS", "-30% CONTÁGIO", "+2 RAJADA"], "Seu bônus: %s" % str(_bonus()))
	for id in ["dotdmg", "dotcd", "shots"]:
		_check(_seal(id) == "MÁXIMO", "selo de %s no máximo: %s" % [id, _seal(id)])

	# 3. Golpe inicial sem comprar: o seletor não abre; comprar pela ficha e então abrir.
	_check(not bool(_ui.call("open_picker", "start")), "o seletor abriu sem a melhoria")
	_check(_seal("start") == "COMPRAR  400", "preço do Golpe inicial: %s" % _seal("start"))
	_press("start")
	await _frames(1)
	_check(int(up.call("level", "poke", "start", 4)) == 1, "comprou o Golpe inicial")
	_check(not bool(_ui.call("picker_open")), "a compra não abre o seletor sozinha")
	_check(_seal("start") == "TROCAR ATAQUE", "selo do Golpe inicial comprado: %s" % _seal("start"))
	_check(_unit("start") == "Começa com Brasa (de série)", "efeito do Golpe inicial: %s" % _unit("start"))
	_press("start")
	await _frames(2)
	_check(bool(_ui.call("picker_open")), "a ficha comprada abre o seletor")
	var ids: Array[String] = _ui.call("picker_ids")
	var book: Dictionary = _ui.get("_moves")
	var choices: Array[String] = SP.call("choices", ["fire"], "ember", book)
	_check(ids.size() == choices.size() and ids[0] == "ember", "opções do Golpe inicial: %s" % str(ids))
	var buttons: Array = _ui.get("_pick_buttons")
	var b0 := buttons[0] as Button
	_check((b0.get_meta("name") as Label).text == "Brasa (de série)" and (b0.get_meta("sub") as Label).text == "ESCOLHIDO", "Brasa marcada de série e escolhida")
	_check(root.gui_get_focus_owner() == b0, "o foco abre no escolhido")
	var shown := 0
	for b: Button in buttons:
		if b.visible:
			shown += 1
	_check(shown == ids.size(), "botões à vista: %d de %d" % [shown, ids.size()])
	# Setas presas na grade: ← no primeiro fica nele, → vai ao segundo, ↓ ao da linha de baixo.
	_check(b0.get_node(b0.focus_neighbor_left) == b0 and b0.get_node(b0.focus_neighbor_right) == buttons[1] and b0.get_node(b0.focus_neighbor_bottom) == buttons[3], "vizinhos do 1º botão")
	_check(b0.get_node(b0.focus_neighbor_top) == b0, "↑ no 1º fica nele")
	var last := buttons[ids.size() - 1] as Button
	_check(last.get_node(last.focus_neighbor_bottom) == last, "↓ no último fica nele")
	# A ficha do seletor fica na tela e os botões dentro dela.
	var card_rect := (_ui.get("_pick_card") as Control).get_global_rect()
	_check(Rect2(Vector2.ZERO, Vector2(1280, 720)).encloses(card_rect), "o seletor cabe na tela: %s" % str(card_rect))
	var scroll := _ui.get("_pick_scroll") as ScrollContainer
	_check(card_rect.encloses(scroll.get_global_rect()), "a grade cabe na ficha")
	# Esc fecha só o seletor (a Tenda segue aberta e a ficha volta a ter o foco).
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	_ui._unhandled_input(esc)
	await _frames(2)
	_check(not bool(_ui.call("picker_open")) and _ui.visible, "Esc fechou o seletor e a Tenda ficou")
	_check(root.gui_get_focus_owner() == (_nodes()["poke/start"] as Dictionary)["button"], "o foco voltou à ficha")
	# Escolher outro golpe pelo clique: grava no save, avisa e aparece na ficha.
	_ui.call("open_picker", "start")
	await _frames(1)
	var pick := ids[1]
	(buttons[1] as Button).pressed.emit()
	await _frames(1)
	var name := str((book[pick] as Dictionary)["name"])
	_check(str((data.get("pstart", {}) as Dictionary).get("4", "")) == pick, "pstart gravado: %s" % str(data.get("pstart")))
	_check(not bool(_ui.call("picker_open")), "escolher fecha o seletor")
	_check(note.text == "GOLPE INICIAL: %s" % name.to_upper(), "aviso da escolha: %s" % note.text)
	_check(_unit("start") == "Começa com %s" % name, "ficha com o escolhido: %s" % _unit("start"))
	_check(str(_ui.call("start_first")) == pick, "StartPick.first segue a escolha")
	# De novo o seletor: o escolhido destacado; voltar ao de série apaga a escolha.
	_ui.call("open_picker", "start")
	await _frames(1)
	_check(((buttons[1] as Button).get_meta("sub") as Label).text == "ESCOLHIDO" and (b0.get_meta("sub") as Label).text != "ESCOLHIDO", "o escolhido destacado")
	_ui.call("pick_move", "ember")
	_check(not (data.get("pstart", {}) as Dictionary).has("4") and _unit("start") == "Começa com Brasa (de série)", "de volta ao de série")
	_ui.call("pick_move", pick)
	_ui.call("open_picker", "start")
	_ui.call("pick_move", pick)

	# 4. Segundo golpe: sem Repertório, bloqueado com "Precisa de Repertório"; o seletor não abre.
	_check(_seal("start2") == "PRECISA DE REPERTÓRIO", "selo do Segundo sem Repertório: %s" % _seal("start2"))
	_press("start2")
	await _frames(1)
	_check(note.text == "Precisa de Repertório." and not bool(_ui.call("picker_open")), "aviso do Segundo bloqueado: %s" % note.text)
	_check(int(up.call("level", "poke", "start2", 4)) == 0, "não comprou o Segundo sem Repertório")
	# Com Repertório: compra, abre com "Ao acaso" em primeiro e sem o 1º golpe.
	_press("moves")
	await _frames(1)
	_press("start2")
	await _frames(1)
	_check(int(up.call("level", "poke", "start2", 4)) == 1, "comprou o Segundo com Repertório")
	_check(_unit("start2") == "2º ataque: ao acaso", "efeito do Segundo: %s" % _unit("start2"))
	_press("start2")
	await _frames(1)
	var ids2: Array[String] = _ui.call("picker_ids")
	_check(ids2.size() == choices.size() and ids2[0] == "" and not ids2.has(pick) and ids2.has("ember"), "opções do Segundo: %s" % str(ids2))
	_check((b0.get_meta("name") as Label).text == "Ao acaso" and (b0.get_meta("sub") as Label).text == "ESCOLHIDO", "Ao acaso escolhido de início")
	var pick2 := ids2[2]
	_ui.call("pick_move", pick2)
	_check(str((data.get("pstart2", {}) as Dictionary).get("4", "")) == pick2 and str(_ui.call("start_second")) == pick2, "pstart2 gravado")
	_check(_unit("start2") == "2º ataque: %s" % str((book[pick2] as Dictionary)["name"]), "ficha do Segundo: %s" % _unit("start2"))
	_ui.call("open_picker", "start2")
	_ui.call("pick_move", "")
	_check(not (data.get("pstart2", {}) as Dictionary).has("4") and _unit("start2") == "2º ataque: ao acaso", "Ao acaso apaga a escolha")

	# 5. Tudo comprado: as 22 fichas rolam (a última com o foco fica à vista) e o "Seu bônus" não se sobrepõe.
	var all := {}
	for id: String in up.call("ids", "poke"):
		all[id] = int((up.call("info", "poke", id) as Dictionary)["max"])
	data["pupg"] = {"4": all}
	_ui.call("refresh")
	await _frames(1)
	var slots: Array = _ui.get("_bonus_poke")
	var side := _ui.get("_side") as Control
	var prev_bottom := -1.0
	var prev_x := -1.0
	for slot: Dictionary in slots:
		var icon := slot["icon"] as Control
		_check(icon.visible, "lugar do Seu bônus apagado")
		_check(icon.position.y + icon.size.y <= side.size.y - 6.0, "Seu bônus passa do pé: %s" % str(icon.position))
		if is_equal_approx(icon.position.x, prev_x):
			_check(icon.position.y >= prev_bottom, "ícones do Seu bônus sobrepostos em %s" % str(icon.position))
		prev_x = icon.position.x
		prev_bottom = icon.position.y + icon.size.y
	# Coluna a coluna: os da mesma coluna não se tocam.
	for i in slots.size():
		if i >= 2:
			var a := (slots[i - 2] as Dictionary)["icon"] as Control
			var b := (slots[i] as Dictionary)["icon"] as Control
			_check(a.position.y + a.size.y <= b.position.y, "ícones %d e %d do Seu bônus se tocam" % [i - 2, i])
	_check(_bonus().size() == 22, "22 bônus à vista (%d)" % _bonus().size())
	((cards[21] as Control).get_meta("button") as Button).grab_focus()
	await _frames(20)
	var board := Rect2((_ui.get("BOARD") as Rect2).position + Vector2(15, 15), (_ui.get("BOARD") as Rect2).size - Vector2(30, 30))
	_check(board.encloses(_ui.call("card_rect", cards[21]) as Rect2), "a última ficha (Segundo golpe) fica à vista")
	_check(str((cards[21] as Control).name) == "Ficha_poke_start2", "a última ficha é o Segundo golpe: %s" % (cards[21] as Control).name)

	if _fails.is_empty():
		print("TENT_UI_M3_OK")
		quit()
	else:
		print("TENT_UI_M3 falhou: %d" % _fails.size())
		quit(1)
	_done = true
