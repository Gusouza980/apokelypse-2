extends SceneTree

## Uso completo da Tenda de Pesquisa só com entrada de verdade pelo `Input` (plano hud-melhorias, T7): na aba
## Progresso, Enter no botão da tenda abre; Enter compra na ficha com o foco; → e ↓ andam pelas fichas e Enter
## compra nelas; ← na primeira coluna leva ao ◀ do palco e Enter troca de Pokémon; E vai ao Treinador e Enter
## compra lá; Q volta; ↓ até a última linha rola o quadro e Enter compra nela, ↑ volta ao alto; Esc volta ao acampamento com o foco no botão da tenda; o clique na tenda do cenário
## abre de novo e Esc fecha. Os preços e o saldo conferem com o `Upgrades`. (Com -s o SaveGame fica desligado.)

var _scene: Node
var _ui: Control
var _up: Node
var _save: Node
var _step := 0
var _moves := 0
var _wait := 0
var _coins := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 7] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _focus_is(kind: String, id: String) -> bool:
	var n: Dictionary = (_ui.get("_nodes") as Dictionary)["%s/%s" % [kind, id]]
	return root.gui_get_focus_owner() == n["button"]


func _focus_name() -> String:
	var f := root.gui_get_focus_owner()
	return str(f.get_parent().name) + "/" + str(f.name) if f else "nenhum"


func _lvl(kind: String, id: String, dex: int) -> int:
	return int(_up.call("level", kind, id, dex))


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 5:
		return false
	_wait = 0
	match _step:
		0:
			_up = root.get_node("Upgrades")
			_save = root.get_node("SaveGame")
			var data: Dictionary = _save.call("data")
			data["coins"] = 5000
			data["pupg"] = {}
			data["tupg"] = {}
			data["pdiff"] = {}
			_ui = _scene.get("_upgrades")
			_scene.call("select_tab", "progress")
			_step = 1
		1:
			var f := root.gui_get_focus_owner()
			if f == null or str(f.name) != "Tenda":
				return _fail("o foco devia estar no botão da tenda: %s" % _focus_name())
			_press(KEY_ENTER)
			_step = 2
		2:
			if not _ui.visible:
				return _fail("Enter no botão não abriu a tenda")
			if not _focus_is("poke", "hp"):
				return _fail("o foco devia estar na Vitalidade: %s" % _focus_name())
			_coins = int(_save.call("coins"))
			_press(KEY_ENTER)
			_step = 3
		3:
			var cost := int(_up.call("cost", "poke", "hp", 0))
			if _lvl("poke", "hp", 4) != 1 or int(_save.call("coins")) != _coins - cost:
				return _fail("Enter não comprou a Vitalidade (nível %d, moedas %d)" % [_lvl("poke", "hp", 4), int(_save.call("coins"))])
			_press(KEY_RIGHT)
			_step = 4
		4:
			if not _focus_is("poke", "atk"):
				return _fail("→ devia levar à Força: %s" % _focus_name())
			_press(KEY_ENTER)
			_step = 5
		5:
			if _lvl("poke", "atk", 4) != 1:
				return _fail("Enter não comprou a Força")
			_press(KEY_DOWN)
			_step = 6
		6:
			if not _focus_is("poke", "cd"):
				return _fail("↓ devia levar aos Reflexos (linha de baixo): %s" % _focus_name())
			_press(KEY_ENTER)
			_step = 7
		7:
			if _lvl("poke", "cd", 4) != 1:
				return _fail("Enter não comprou os Reflexos")
			# ← até a primeira coluna e mais uma vez: o foco sai das fichas e vai para os botões do palco.
			_press(KEY_LEFT)
			_step = 8
		8:
			if not _focus_is("poke", "spd"):
				return _fail("← devia levar à Passada: %s" % _focus_name())
			_press(KEY_LEFT)
			_step = 9
		9:
			var f := root.gui_get_focus_owner()
			if f != _ui.get("_prev") and f != _ui.get("_next"):
				return _fail("← na primeira coluna devia ir para o palco: %s" % _focus_name())
			_press(KEY_ENTER)
			_step = 10
		10:
			if (_ui.get("_mon_name") as Label).text != "SQUIRTLE":
				return _fail("Enter no palco devia trocar para o Squirtle: %s" % (_ui.get("_mon_name") as Label).text)
			if _lvl("poke", "hp", 7) != 0 or _lvl("poke", "hp", 4) != 1:
				return _fail("as melhorias do Squirtle começam zeradas")
			_press(KEY_E)
			_step = 11
		11:
			if _ui.call("current_kind") != "trainer" or not _focus_is("trainer", "coins"):
				return _fail("E devia levar à primeira ficha do Treinador: %s" % _focus_name())
			_coins = int(_save.call("coins"))
			_press(KEY_ENTER)
			_step = 12
		12:
			var cost := int(_up.call("cost", "trainer", "coins", 0))
			if _lvl("trainer", "coins", 0) != 1 or int(_save.call("coins")) != _coins - cost:
				return _fail("Enter não comprou a Fortuna (moedas %d, esperado %d)" % [int(_save.call("coins")), _coins - cost])
			_press(KEY_Q)
			_step = 13
		13:
			if _ui.call("current_kind") != "poke" or not _focus_is("poke", "hp"):
				return _fail("Q devia voltar ao Pokémon, na 1ª ficha: %s" % _focus_name())
			# ↓ até a última linha (o quadro rola junto) e Enter compra lá; ↑ volta ao alto.
			_moves = 0
			_step = 20
		20:
			if _moves < 8:
				_press(KEY_DOWN)
				_moves += 1
				return false
			var page := (_ui.get("_pages") as Dictionary)["poke"] as Control
			if absf(page.position.y - (float(_ui.get("TAPE_ROOM")) - float((_ui.get("_top_row") as Dictionary)["poke"]) * float((_ui.get("_row_step") as Dictionary)["poke"]))) > 0.5:
				return false
			if not _focus_is("poke", "slotsStat"):
				return _fail("↓ até o fim devia chegar aos Espaços de melhoria: %s" % _focus_name())
			var last := (_ui.get("_nodes") as Dictionary)["poke/slotsStat"]["card"] as Control
			var board := Rect2(_ui.get("BOARD").position + Vector2(15, 15), _ui.get("BOARD").size - Vector2(30, 30))
			if not board.encloses(_ui.call("card_rect", last) as Rect2) or last.modulate.a < 1.0:
				return _fail("a última ficha devia estar à vista no quadro: %s" % str(_ui.call("card_rect", last)))
			_press(KEY_ENTER)
			_step = 21
		21:
			if _lvl("poke", "slotsStat", 7) != 1:
				return _fail("Enter não comprou os Espaços de melhoria")
			_moves = 0
			_step = 22
		22:
			if _moves < 8:
				_press(KEY_UP)
				_moves += 1
				return false
			if not _focus_is("poke", "hp") or int((_ui.get("_top_row") as Dictionary)["poke"]) != 0:
				return _fail("↑ até o alto devia voltar à Vitalidade com o quadro no alto: %s" % _focus_name())
			_press(KEY_ESCAPE)
			_step = 14
		14:
			if _ui.visible or not (_scene.get("_menu") as Control).visible:
				return _fail("Esc devia voltar ao acampamento")
			var f := root.gui_get_focus_owner()
			if f == null or str(f.name) != "Tenda":
				return _fail("foco depois do Esc: %s" % _focus_name())
			var sub := (f.get_node("Sub") as Label).text
			if not sub.begins_with("Charmander · 3 / 60 pontos"):
				return _fail("resumo depois das compras: '%s'" % sub)
			# Pela tenda do cenário.
			if not bool((_scene.get("_camp") as Node).call("click_at", Vector2(245, -70))):
				return _fail("o clique na tenda não acertou")
			_step = 15
		15:
			if not _ui.visible or (_ui.get("_mon_name") as Label).text != "CHARMANDER":
				return _fail("a tenda do cenário devia abrir no parceiro")
			_press(KEY_ESCAPE)
			_step = 16
		16:
			if _ui.visible:
				return _fail("Esc devia fechar a tenda aberta pelo cenário")
			print("UPGRADES_UI_T7_OK")
			quit()
			return true
	return false
