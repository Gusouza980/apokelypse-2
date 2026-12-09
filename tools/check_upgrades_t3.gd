extends SceneTree

## Progresso e Tenda de Pesquisa juntos (planos melhorias, T3, e hud-melhorias, T6): a aba Progresso mostra o
## resumo (parceiro, pontos, moedas) com o foco no botão da tenda; a tenda compra pelas fichas (Braços Longos dá
## +6% de alcance corpo a corpo e custa 120; o treinador também compra); trocar de parceiro muda o resumo; e a
## tenda do cenário aparece aberta. Só memória.

var _scene: Node
var _step := 0
var _wait := 0
var _menu: Node
var _ui: Control

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var save: Node = root.get_node("SaveGame")
	var up: Node = root.get_node("Upgrades")
	match _step:
		0:
			var data: Dictionary = save.call("data")
			data["coins"] = 500
			data["pupg"] = {}
			data["tupg"] = {}
			data["pdiff"] = {}
			# O título confere conquistas ao abrir (Diário, plano diario-missoes T3): own1 já ganha,
			# para as moedas medirem só a compra.
			data["ach"] = {"own1": 1}
			var cfg: Node = root.get_node("RunConfig")
			cfg.owned = [1, 4] as Array[int]
			cfg.dex = 4
			_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			_menu = _scene.get_node("UI/Menu")
			_scene.call("select_tab", "progress")
			_step = 2
			_wait = 0
		2:
			var focus := root.gui_get_focus_owner()
			if focus == null or str(focus.name) != "Tenda":
				return _fail("foco inicial: %s" % str(focus))
			var sub := (focus.get_node("Sub") as Label).text
			if sub != "Charmander · 0 / 60 pontos · 500 moedas":
				return _fail("resumo: '%s'" % sub)
			(focus as Button).pressed.emit()
			_step = 3
			_wait = 0
		3:
			_ui = _scene.get("_upgrades")
			if not _ui.visible:
				return _fail("o botão não abriu a tenda")
			# Braços Longos (plano fator-de-area): a compra dá +6% de alcance corpo a corpo e custa 120.
			((_ui.get("_nodes") as Dictionary)["poke/mreach"]["button"] as Button).pressed.emit()
			var perks: RefCounted = up.call("perks_for", 4)
			if int(up.call("level", "poke", "mreach", 4)) != 1 or int(save.call("coins")) != 380 or absf(float(perks.get("melee_reach_mul")) - 1.06) > 0.0001:
				return _fail("compra de Braços Longos: nível %s, moedas %s" % [up.call("level", "poke", "mreach", 4), save.call("coins")])
			# Treinador: a tenda compra a melhoria dele.
			(save.call("data") as Dictionary)["coins"] = 99999
			_ui.call("show_kind", "trainer")
			((_ui.get("_nodes") as Dictionary)["trainer/coins"]["button"] as Button).pressed.emit()
			if int(up.call("level", "trainer", "coins")) != 1:
				return _fail("compra do treinador")
			# Fechar volta ao Progresso com o resumo novo; trocar de parceiro muda os pontos.
			root.get_node("RunConfig").choose_partner(1)
			_scene.call("back_to_title")
			var tent := _menu.find_child("Tenda", true, false) as Button
			if (tent.get_node("Sub") as Label).text != "Bulbasaur · 0 / 60 pontos · %s moedas" % UiStyle.thousands(int(save.call("coins"))):
				return _fail("resumo do Bulbasaur: %s" % (tent.get_node("Sub") as Label).text)
			# Tenda aberta no cenário, sem placa.
			var open_tent := false
			for spr in _scene.get_node("Acampamento").find_children("*", "Sprite2D", true, false):
				var tex := (spr as Sprite2D).texture
				if tex and tex.resource_path.ends_with("tent_research_open.png"):
					open_tent = true
			if not open_tent:
				return _fail("tenda fechada")
			print("UPGRADES_T3_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
