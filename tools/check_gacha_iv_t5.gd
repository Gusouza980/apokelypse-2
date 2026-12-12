extends SceneTree

## IV no ×10 (plano ivs-e-bolas-do-gacha, T5): cada casa mostra a bola, a nota do IV, a diferença para o IV atual
## ("+33%" verde, "-5%" vermelho, "=" cinza, nada no novo; plano 2026-12-12-gacha-resultado-aceitar-todos) e o selo
## "IV ATUAL"; depois do resumo as casas viram botões (foco na primeira com IV melhor) e o resumo conta
## as melhores; o cartão de uma repetida compara com o IV ATUAL (que muda a cada escolha); só uma cópia por
## espécie fica; casas novas só mostram os IVs (FECHAR); Esc fecha o cartão e não o gacha; Continuar volta à
## máquina. (Com -s o SaveGame fica desligado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets = 10
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _item(dex: int, ball: int, fresh: bool, iv: int) -> Dictionary:
	return {"dex": dex, "name": "Mon%d" % dex, "ball": ball, "shiny": false, "fresh": fresh, "refund": 0 if fresh else 12,
		"iv": PackedInt32Array([iv, iv, iv, iv, iv, iv]), "ref": PackedInt32Array()}


func _slot(i: int) -> Dictionary:
	return (_ui.get("_slots") as Array)[i]


func _tag2(i: int) -> String:
	return (_slot(i)["tag2"] as Label).text


func _delta(i: int) -> String:
	return (_slot(i)["delta"] as Label).text


func _gain(a: int, b: int) -> String:
	var d := Ivs.pct(PackedInt32Array([a, a, a, a, a, a])) - Ivs.pct(PackedInt32Array([b, b, b, b, b, b]))
	return ("+%d%%" if d > 0 else "%d%%") % d


func _card() -> IvCard:
	return _ui.get("_iv_card")


func _press(i: int) -> void:
	(_slot(i)["btn"] as Button).pressed.emit()


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var cfg: Node = root.get_node("RunConfig")
	match _step:
		0:
			_scene.call("open_gacha")
			_ui = _scene.get("_gacha")
			# Atuais: Squirtle 10, Bulbasaur 15, outros 14; o Charmander (4) é novo com IV 31.
			cfg.owned = [4, 7, 1, 2, 10, 11, 12, 13, 14] as Array[int]
			for d in cfg.owned:
				cfg.ivs[d] = PackedInt32Array([14, 14, 14, 14, 14, 14])
			cfg.ivs[7] = PackedInt32Array([10, 10, 10, 10, 10, 10])
			cfg.ivs[1] = PackedInt32Array([15, 15, 15, 15, 15, 15])
			cfg.ivs[4] = PackedInt32Array([31, 31, 31, 31, 31, 31])
			var items: Array = [
				_item(7, 1, false, 20), _item(7, 2, false, 25), _item(1, 0, false, 5), _item(4, 3, true, 31),
				_item(2, 0, false, 14), _item(10, 0, false, 9), _item(11, 1, false, 13), _item(12, 2, false, 14),
				_item(13, 0, false, 3), _item(14, 1, false, 14)]
			_ui.set("_busy", true)
			_ui.call("_play_ten", items)
			_ui.call("_advance")
			if not bool(_ui.get("_done")) or not (_ui.get("_cont") as Button).visible:
				return _fail("o ×10 não terminou ou sem Continuar")
			for i in 10:
				if not (_slot(i)["icon"] as TextureRect).visible or (_slot(i)["chip"] as Label).text == "":
					return _fail("casa %d sem bola ou nota" % i)
			if (_slot(0)["chip"] as Label).text != "%d%%" % Ivs.pct(PackedInt32Array([20, 20, 20, 20, 20, 20])):
				return _fail("nota da casa 0: '%s'" % (_slot(0)["chip"] as Label).text)
			if _tag2(0) != "" or _tag2(1) != "" or _tag2(2) != "" or _tag2(3) != "IV ATUAL":
				return _fail("selos: '%s' '%s' '%s' '%s'" % [_tag2(0), _tag2(1), _tag2(2), _tag2(3)])
			if _delta(0) != _gain(20, 10) or _delta(1) != _gain(25, 10) or _delta(2) != _gain(5, 15) or _delta(3) != "" or _delta(4) != "=":
				return _fail("diferenças: '%s' '%s' '%s' '%s' '%s'" % [_delta(0), _delta(1), _delta(2), _delta(3), _delta(4)])
			if (_slot(0)["delta"] as Label).get_theme_color("font_color") != UiStyle.GREEN or (_slot(2)["delta"] as Label).get_theme_color("font_color") != UiStyle.RED \
					or (_slot(4)["delta"] as Label).get_theme_color("font_color") != UiStyle.MUTED:
				return _fail("cores das diferenças")
			if not (_ui.get("_accept") as Button).visible:
				return _fail("com IV melhor pendente, ACEITAR IVS MELHORES devia aparecer")
			if (_ui.get("_iv_lbl") as Label).text != "2 COM IV MELHOR: ESCOLHA PARA COMPARAR":
				return _fail("resumo de IV: '%s'" % (_ui.get("_iv_lbl") as Label).text)
			if (_slot(0)["btn"] as Button).focus_mode != Control.FOCUS_ALL or root.gui_get_focus_owner() != _slot(0)["btn"]:
				return _fail("o foco devia estar na primeira casa com IV melhor")
			# Casa 0: melhor que o atual (10): comparação, foco em FICAR COM O NOVO, e conservar troca o IV.
			_press(0)
			var card := _card()
			if not card.visible or not card.decision_pending() or root.gui_get_focus_owner() != card.get("_keep_new"):
				return _fail("casa 0: sem comparação ou foco errado")
			(card.get("_keep_new") as Button).pressed.emit()
			_ui.call("_close_compare")
			if Array(cfg.call("iv_of", 7)) != [20, 20, 20, 20, 20, 20] or _tag2(0) != "IV ATUAL" or _delta(0) != "=" or _delta(1) != _gain(25, 20):
				return _fail("depois de conservar a casa 0: '%s' '%s' '%s'" % [_tag2(0), _delta(0), _delta(1)])
			# Casa 1 (mesma espécie): compara com o IV ATUAL (20), não com o do sorteio (10); conservar tira a casa 0.
			_press(1)
			if Array(card.get("_old")) != [20, 20, 20, 20, 20, 20] or not card.decision_pending():
				return _fail("casa 1 devia comparar com o IV atual: %s" % str(card.get("_old")))
			(card.get("_keep_new") as Button).pressed.emit()
			_ui.call("_close_compare")
			if Array(cfg.call("iv_of", 7)) != [25, 25, 25, 25, 25, 25] or _tag2(0) != "" or _tag2(1) != "IV ATUAL":
				return _fail("só uma cópia por espécie: '%s' '%s'" % [_tag2(0), _tag2(1)])
			if (_ui.get("_accept") as Button).visible or (_ui.get("_iv_lbl") as Label).text != "NENHUM REPETIDO TRAZ IV MELHOR":
				return _fail("sem pendente, ACEITAR IVS MELHORES devia sumir: '%s'" % (_ui.get("_iv_lbl") as Label).text)
			# Casa 2 (pior): foco em MANTER O MEU; manter não muda nada.
			_press(2)
			if root.gui_get_focus_owner() != card.get("_keep_old"):
				return _fail("casa 2: o foco devia estar em MANTER O MEU")
			(card.get("_keep_old") as Button).pressed.emit()
			_ui.call("_close_compare")
			if Array(cfg.call("iv_of", 1)) != [15, 15, 15, 15, 15, 15]:
				return _fail("manter o meu trocou o IV")
			# Casa nova (3): só ver, com FECHAR.
			_press(3)
			if not card.visible or card.decision_pending() or root.gui_get_focus_owner() != card.get("_close"):
				return _fail("casa nova: devia abrir só para ver, com o foco em FECHAR")
			card.closed.emit()
			if card.visible or root.gui_get_focus_owner() != _slot(3)["btn"]:
				return _fail("FECHAR não devolveu o foco à casa")
			# Esc fecha o cartão, não o gacha.
			_press(4)
			var esc := InputEventAction.new()
			esc.action = "ui_cancel"
			esc.pressed = true
			_ui._unhandled_input(esc)
			if card.visible or not _ui.visible or not bool(_ui.get("_busy")):
				return _fail("Esc devia fechar só o cartão")
			# Continuar volta à máquina.
			(_ui.get("_cont") as Button).pressed.emit()
			if bool(_ui.get("_busy")) or (_ui.get("_grid") as Control).visible:
				return _fail("Continuar não voltou à máquina")
			print("GACHA_IV_T5_OK")
			quit()
			return true
	return false
