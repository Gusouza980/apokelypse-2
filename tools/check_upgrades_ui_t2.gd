extends SceneTree

## Tenda de Pesquisa, o quadro (plano hud-melhorias, T2): abre pelo botão da aba Progresso e pela tenda do
## cenário, marca a aba Progresso, mostra o saldo de moedas, tem as duas abas (Pokémon com 22 lugares de ficha e
## Treinador com 15 desde as cartas de nível, 16 com a Sorte de raridade, 19 com as melhorias do Treinador e 21 com os baús, 22 com os itens ativos; Q e E trocam), e Esc volta ao acampamento com o foco no botão da tenda. Layout dinâmico
## (plano vagas-e-repertorio, V4): cada ficha, com o foco nela, fica à vista e inteira dentro do quadro (o Pokémon
## rola por linhas; a roda do mouse também rola) e o "Seu bônus" tem um lugar por melhoria nas duas abas.
## (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0
var _walk_kind := "poke"
var _walk_i := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	_ui._unhandled_input(e)


func _visible_cards() -> int:
	var n := 0
	for kind in ["poke", "trainer"]:
		for card: Control in (_ui.get("_cards") as Dictionary)[kind]:
			if card.visible:
				n += 1
	return n


## A ficha que acabou de ganhar o foco (a `_walk_i - 1`) está à vista, dentro do quadro e com mouse; as de
## linhas fora da vista estão transparentes e sem mouse.
## 0 = certo, 1 = o quadro ainda está deslizando, 2 = falhou.
func _check_walk() -> int:
	var cards: Array = (_ui.get("_cards") as Dictionary)[_walk_kind]
	var card := cards[_walk_i - 1] as Control
	var page := (_ui.get("_pages") as Dictionary)[_walk_kind] as Control
	var goal := float(_ui.get("TAPE_ROOM")) - float((_ui.get("_top_row") as Dictionary)[_walk_kind]) * float((_ui.get("_row_step") as Dictionary)[_walk_kind])
	if absf(page.position.y - goal) > 0.5:
		return 1
	var board := Rect2(_ui.get("BOARD").position + Vector2(15, 15), _ui.get("BOARD").size - Vector2(30, 30))
	var r: Rect2 = _ui.call("card_rect", card)
	if root.gui_get_focus_owner() != card.get_meta("button") or not board.encloses(r) or card.modulate.a < 1.0:
		_fail("ficha %s com foco fora do quadro ou apagada: %s" % [card.name, str(r)])
		return 2
	var top := int((_ui.get("_top_row") as Dictionary)[_walk_kind])
	var fit := int((_ui.get("_fit_rows") as Dictionary)[_walk_kind])
	for other: Control in cards:
		var row := int(other.get_meta("row"))
		var shown := row >= top and row < top + fit
		var b := other.get_meta("button") as Control
		if shown != (other.modulate.a > 0.5) or shown != (b.mouse_filter == Control.MOUSE_FILTER_STOP):
			_fail("ficha %s: à vista %s, alfa %.1f" % [other.name, shown, other.modulate.a])
			return 2
		if shown and not board.encloses(_ui.call("card_rect", other) as Rect2):
			_fail("ficha à vista %s fora do quadro" % other.name)
			return 2
	return 0


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	_wait = 0
	match _step:
		0:
			_ui = _scene.get("_upgrades")
			if _ui.visible:
				return _fail("a tenda não devia começar aberta")
			# Pelo botão da aba Progresso.
			_scene.call("select_tab", "progress")
			var button := (_scene.get("_menu") as Node).find_child("Tenda", true, false) as Button
			if button == null:
				return _fail("a aba Progresso não tem o botão da tenda")
			button.pressed.emit()
			_step = 1
		1:
			if not _ui.visible or _scene.call("current_tab") != "progress" or (_scene.get("_menu") as Control).visible:
				return _fail("o botão não abriu a tenda")
			var save: Node = root.get_node("SaveGame")
			if (_ui.get("_purse") as Label).text != UiStyle.thousands(int(save.call("coins"))):
				return _fail("saldo '%s'" % (_ui.get("_purse") as Label).text)
			if (_ui.get("_cards") as Dictionary)["poke"].size() != 22 or (_ui.get("_cards") as Dictionary)["trainer"].size() != 26:
				return _fail("lugares de ficha: %s" % str((_ui.get("_cards") as Dictionary).keys()))
			if _ui.call("current_kind") != "poke" or _visible_cards() != 22:
				return _fail("aba Pokémon: %d fichas à vista" % _visible_cards())
			# As fichas de cada aba são iguais entre si e não se sobrepõem (posições na página da aba).
			for kind in ["poke", "trainer"]:
				var cards: Array = (_ui.get("_cards") as Dictionary)[kind]
				var seen: Array[Rect2] = []
				for card: Control in cards:
					var r := Rect2(card.position, card.size)
					if card.size != (cards[0] as Control).size:
						return _fail("ficha %s de outro tamanho: %s" % [card.name, str(r)])
					for other in seen:
						if other.intersects(r):
							return _fail("fichas sobrepostas em %s: %s" % [kind, card.name])
					seen.append(r)
			# O Pokémon (22 fichas, 11 linhas) rola; o Treinador (21 com as melhorias-treinador e os baús, 11 linhas) também rola, com ao menos 6 linhas à vista.
			if int((_ui.get("_fit_rows") as Dictionary)["poke"]) >= 9 or int((_ui.get("_fit_rows") as Dictionary)["trainer"]) < 6:
				return _fail("linhas à vista: %s" % str(_ui.get("_fit_rows")))
			var side := _ui.get("_side") as Control
			var slots: Array = _ui.get("_bonus_poke")
			if slots.size() != 22 or (_ui.get("_bonus_trainer") as Array).size() != 26:
				return _fail("lugares do Seu bônus: %d e %d" % [slots.size(), (_ui.get("_bonus_trainer") as Array).size()])
			for slot: Dictionary in _ui.get("_bonus_trainer"):
				var t_icon := slot["icon"] as Control
				if t_icon.position.y + t_icon.size.y > side.size.y - 6.0:
					return _fail("Seu bônus do treinador passa do pé da ficha: %s" % str(t_icon.position))
			for slot: Dictionary in slots:
				var icon := slot["icon"] as Control
				if icon.position.y + icon.size.y > side.size.y - 6.0:
					return _fail("Seu bônus passa do pé da ficha: %s" % str(icon.position))
			_walk_kind = "poke"
			_walk_i = 0
			_step = 10
		10:
			# Cada ficha, com o foco nela, fica à vista e inteira dentro do quadro (o quadro rola até ela); as
			# linhas fora da vista ficam transparentes e sem mouse.
			if _walk_i > 0:
				var got := _check_walk()
				if got == 1:
					return false
				if got == 2:
					return true
			var cards: Array = (_ui.get("_cards") as Dictionary)[_walk_kind]
			if _walk_i >= cards.size():
				if _walk_kind == "poke":
					# Voltar à 1ª ficha rola o quadro de volta ao alto.
					((cards[0] as Control).get_meta("button") as Button).grab_focus()
					_step = 11
					return false
				_step = 12
				return false
			((cards[_walk_i] as Control).get_meta("button") as Button).grab_focus()
			_walk_i += 1
		11:
			if int((_ui.get("_top_row") as Dictionary)["poke"]) != 0:
				return _fail("o foco na 1ª ficha devia rolar o quadro ao alto")
			# A roda do mouse sobre as fichas rola uma linha.
			var wheel := InputEventMouseButton.new()
			wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
			wheel.pressed = true
			wheel.global_position = (_ui.get("_view") as Control).get_global_rect().get_center()
			_ui._input(wheel)
			if int((_ui.get("_top_row") as Dictionary)["poke"]) != 1:
				return _fail("a roda não rolou: %s" % str(_ui.get("_top_row")))
			for _k in 12:
				_ui._input(wheel)
			if int((_ui.get("_top_row") as Dictionary)["poke"]) != int((_ui.get("_row_count") as Dictionary)["poke"]) - int((_ui.get("_fit_rows") as Dictionary)["poke"]):
				return _fail("a roda passou do fim: %s" % str(_ui.get("_top_row")))
			wheel.button_index = MOUSE_BUTTON_WHEEL_UP
			for k in 5:
				_ui._input(wheel)
			if int((_ui.get("_top_row") as Dictionary)["poke"]) != 0:
				return _fail("a roda para cima não voltou ao alto")
			_key(KEY_E)
			_walk_kind = "trainer"
			_walk_i = 0
			_step = 10
		12:
			if _ui.call("current_kind") != "trainer" or _visible_cards() != 26 or (_ui.get("_side_title") as Label).text != "SEU BÔNUS":
				return _fail("E não foi para o Treinador (%d fichas)" % _visible_cards())
			_key(KEY_Q)
			if _ui.call("current_kind") != "poke" or _visible_cards() != 22:
				return _fail("Q não voltou ao Pokémon")
			# Esc volta ao acampamento, no botão da tenda.
			var esc := InputEventAction.new()
			esc.action = "ui_cancel"
			esc.pressed = true
			_scene._unhandled_input(esc)
			_step = 2
		2:
			if _ui.visible or not (_scene.get("_menu") as Control).visible:
				return _fail("Esc não voltou ao acampamento")
			var f := root.gui_get_focus_owner()
			if f == null or str(f.name) != "Tenda":
				return _fail("foco depois do Esc: %s" % (f.name if f else "nenhum"))
			# Pela tenda do cenário.
			if not bool((_scene.get("_camp") as Node).call("click_at", Vector2(245, -70))):
				return _fail("clique na tenda do cenário não acertou")
			_step = 3
		3:
			if not _ui.visible or _scene.call("current_tab") != "progress":
				return _fail("a tenda do cenário não abriu a tela")
			print("UPGRADES_UI_T2_OK")
			quit()
			return true
	return false
