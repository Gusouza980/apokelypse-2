extends SceneTree

## Fichas da Tenda de Pesquisa (plano hud-melhorias, T3): cada ficha mostra nome, efeito, nível em marcas,
## "agora" e "próximo" (só o valor) e o selo de preço com o estado certo (COMPRAR, FALTAM n, MÁXIMO, TETO
## ATINGIDO) com os números do `Upgrades`; comprar (clique ou Enter de verdade) sobe o nível, desconta as
## moedas e repinta; sem moedas ou no máximo, avisa e não compra; Q e E levam o foco para a primeira ficha
## da aba. (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _ui: Control
var _up: Node
var _save: Node
var _step := 0
var _wait := 0
var _t0 := 0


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


func _node(kind: String, id: String) -> Dictionary:
	return (_ui.get("_nodes") as Dictionary)["%s/%s" % [kind, id]]


func _text(kind: String, id: String, key: String) -> String:
	return (_node(kind, id)[key] as Label).text


func _press(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	_wait = 0
	match _step:
		0:
			_up = root.get_node("Upgrades")
			_save = root.get_node("SaveGame")
			var data: Dictionary = _save.call("data")
			data["coins"] = 1500
			data["pupg"] = {"4": {"hp": 3, "atk": 5, "cd": 8, "xp": 8, "infestn": 2, "infestpct": 4, "multihit": 1}}
			data["tupg"] = {"coins": 2}
			data["pdiff"] = {"4": 0}
			_scene.call("open_upgrades")
			_ui = _scene.get("_upgrades")
			_step = 1
		1:
			# Vitalidade (nível 3 de 10, +8 de vida): marcas, agora, próximo e o preço do nível 4.
			if _text("poke", "hp", "name") != "VITALIDADE" or _text("poke", "hp", "unit") != "+8 de vida" or _text("poke", "hp", "lvl") != "NÍVEL 3 / 10":
				return _fail("textos da Vitalidade: %s | %s | %s" % [_text("poke", "hp", "name"), _text("poke", "hp", "unit"), _text("poke", "hp", "lvl")])
			var marks := _node("poke", "hp")["marks"] as Control
			if int(marks.get_meta("level")) != 3 or int(marks.get_meta("top")) != 10:
				return _fail("marcas da Vitalidade")
			if _text("poke", "hp", "now") != "AGORA    +24" or _text("poke", "hp", "next") != "PRÓXIMO  +32":
				return _fail("agora e próximo: '%s' '%s'" % [_text("poke", "hp", "now"), _text("poke", "hp", "next")])
			var price := int(_up.call("cost", "poke", "hp", 3))
			if _text("poke", "hp", "seal_text") != "COMPRAR  %d" % price:
				return _fail("selo de compra: '%s' (custo %d)" % [_text("poke", "hp", "seal_text"), price])
			# Estados: FALTAM n (Força custa mais que as moedas), MÁXIMO (Reflexos 8/8), nada ainda (Síntese).
			if _text("poke", "cd", "seal_text") != "MÁXIMO" or _text("poke", "cd", "next") != "NO MÁXIMO":
				return _fail("Reflexos no máximo: '%s' '%s'" % [_text("poke", "cd", "seal_text"), _text("poke", "cd", "next")])
			if _text("poke", "regen", "now") != "AGORA    nada ainda" or _text("poke", "regen", "next") != "PRÓXIMO  +0,2":
				return _fail("Síntese sem nível: '%s' '%s'" % [_text("poke", "regen", "now"), _text("poke", "regen", "next")])
			# Enxame (2/4), Elo (4/4, no máximo) e Multigolpe (1/4): nome, efeito, nível e agora → próximo.
			var fresh := [["infestn", "ENXAME", "+1 inimigo na Infestação", "NÍVEL 2 / 4", "AGORA    +2", "PRÓXIMO  +3"],
				["infestpct", "ELO", "+10% de dano compartilhado na Infestação", "NÍVEL 4 / 4", "AGORA    +40%", "NO MÁXIMO"],
				["multihit", "MULTIGOLPE", "+1 no mínimo e no máximo do multigolpe", "NÍVEL 1 / 4", "AGORA    +1", "PRÓXIMO  +2"]]
			for row: Array in fresh:
				var got := [_text("poke", row[0], "name"), _text("poke", row[0], "unit"), _text("poke", row[0], "lvl"), _text("poke", row[0], "now"), _text("poke", row[0], "next")]
				if got != row.slice(1):
					return _fail("textos de %s: %s" % [row[0], str(got)])
			if _text("poke", "infestpct", "seal_text") != "MÁXIMO":
				return _fail("selo do Elo: '%s'" % _text("poke", "infestpct", "seal_text"))
			# Foco inicial na primeira ficha (aplicado no quadro seguinte).
			var first := (_ui.get("_cards") as Dictionary)["poke"][0] as Control
			if root.gui_get_focus_owner() != first.get_meta("button"):
				return _fail("o foco devia estar na primeira ficha, está em %s" % str(root.gui_get_focus_owner()))
			# Enter de verdade compra o nível 4 da Vitalidade.
			_press(KEY_ENTER)
			_step = 2
		2:
			var price := int(_up.call("cost", "poke", "hp", 3))
			if int(_up.call("level", "poke", "hp", 4)) != 4 or int(_save.call("coins")) != 1500 - price:
				return _fail("Enter não comprou: nível %d, moedas %d" % [int(_up.call("level", "poke", "hp", 4)), int(_save.call("coins"))])
			if _text("poke", "hp", "lvl") != "NÍVEL 4 / 10" or _text("poke", "hp", "now") != "AGORA    +32" or _text("poke", "hp", "next") != "PRÓXIMO  +40":
				return _fail("ficha não repintou depois da compra")
			# O saldo desce contando (T5): espera o fim da animação antes de conferir.
			if (_ui.get("_note") as Label).text != "VITALIDADE  NÍVEL 4: +32 DE VIDA":
				return _fail("aviso depois de comprar: '%s'" % (_ui.get("_note") as Label).text)
			_t0 = Time.get_ticks_msec()
			_step = 22
			return false
		22:
			if Time.get_ticks_msec() - _t0 < 600:
				return false
			var price := int(_up.call("cost", "poke", "hp", 3))
			if (_ui.get("_purse") as Label).text != UiStyle.thousands(1500 - price):
				return _fail("saldo não desceu: %s" % (_ui.get("_purse") as Label).text)
			# Sem moedas: a Força (nível 6) custa mais que o que sobrou; avisa quanto falta e não compra.
			var left := int(_save.call("coins"))
			var cost := int(_up.call("cost", "poke", "atk", 5))
			if cost <= left:
				_save.call("spend_coins", left - (cost - 7))
				left = int(_save.call("coins"))
				_ui.call("refresh")
			(_node("poke", "atk")["button"] as Button).pressed.emit()
			if int(_up.call("level", "poke", "atk", 4)) != 5 or (_ui.get("_note") as Label).text != "Faltam %d moedas." % (cost - left):
				return _fail("sem moedas: nível %d, aviso '%s'" % [int(_up.call("level", "poke", "atk", 4)), (_ui.get("_note") as Label).text])
			if _text("poke", "atk", "seal_text") != "FALTAM  %d" % (cost - left):
				return _fail("selo FALTAM: '%s'" % _text("poke", "atk", "seal_text"))
			# No máximo: avisa e não compra.
			(_node("poke", "cd")["button"] as Button).pressed.emit()
			if (_ui.get("_note") as Label).text != "Esta melhoria já está no máximo.":
				return _fail("aviso no máximo: '%s'" % (_ui.get("_note") as Label).text)
			# Teto da linha: com os pontos no limite, as que não estão no máximo mostram TETO ATINGIDO.
			var data: Dictionary = _save.call("data")
			data["pupg"]["4"] = {"hp": 10, "atk": 10, "spd": 8, "cd": 8, "def": 8, "regen": 5, "xp": 8}
			_ui.call("refresh")
			if _up.call("spent", 4) != 57:
				return _fail("pontos gastos %d" % int(_up.call("spent", 4)))
			data["pupg"]["4"]["area"] = 3
			data["pdiff"] = {}  # sem vitória com a linha: o teto é 60
			_ui.call("refresh")
			if _text("poke", "mreach", "seal_text") != "TETO ATINGIDO" or _text("poke", "hp", "seal_text") != "MÁXIMO":
				return _fail("teto: '%s' / '%s'" % [_text("poke", "mreach", "seal_text"), _text("poke", "hp", "seal_text")])
			# Q e E levam o foco para a primeira ficha da aba.
			_press(KEY_E)
			_step = 3
		3:
			if _ui.call("current_kind") != "trainer" or root.gui_get_focus_owner() != ((_ui.get("_cards") as Dictionary)["trainer"][0] as Control).get_meta("button"):
				return _fail("E não levou o foco à primeira ficha do Treinador")
			if _text("trainer", "coins", "lvl") != "NÍVEL 2 / 8" or _text("trainer", "coins", "now") != "AGORA    +16%":
				return _fail("Fortuna: '%s' '%s'" % [_text("trainer", "coins", "lvl"), _text("trainer", "coins", "now")])
			print("UPGRADES_UI_T3_OK")
			quit()
			return true
	return false
