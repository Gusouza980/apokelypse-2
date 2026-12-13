extends SceneTree

## Mural do Diário (plano diario-missoes, T3): painel com Missões e Conquistas, pegar prêmio pela
## linha (o foco fica), aviso de missão não terminada, troca de diária uma vez, pendentes na aba
## e brilho do mural. Só memória.

var _scene: Node
var _step := 0
var _wait := 0
var _menu: Node
var _j: Node

func _mission(id: String, goal: int, prog: int, param: Variant = null) -> Dictionary:
	return {"id": id, "goal": goal, "param": param, "prog": prog, "claimed": false, "told": prog >= goal}

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 2:
		return false
	match _step:
		0:
			_j = root.get_node("Journal")
			var data: Dictionary = root.get_node("SaveGame").call("data")
			data["coins"] = 0
			data["ach"] = {}
			var mm: Dictionary = _j.call("ensure")
			mm["rerolled"] = false
			mm["daily"] = [_mission("boss", 1, 1), _mission("kill", 300, 120), _mission("level", 12, 3)]
			mm["weekly"] = [_mission("wsurvive", 12, 12), _mission("wevolve", 3, 0)]
			root.get_node("RunConfig").tickets = 0
			_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			_menu = _scene.get_node("UI/Menu")
			var daily := _menu.find_child("Diarias", true, false) as Button
			if not (daily.get_node("Sub") as Label).text.begins_with("1 / 3"):
				return _fail("resumo das diárias em Jogar")
			daily.pressed.emit()
			if str(_scene.call("current_tab")) != "journal":
				return _fail("atalho das diárias")
			_step = 2
			_wait = 0
		2:
			var tab_label := str((_menu.find_child("Aba_journal", true, false) as Button).text)
			if tab_label != "Diário · 2":
				return _fail("aba: %s" % tab_label)
			if not bool(_scene.get_node("Acampamento").call("journal_glows")):
				return _fail("mural sem brilho")
			var focus := root.gui_get_focus_owner()
			if focus == null or str(focus.name) != "Missao_daily_0":
				return _fail("foco inicial %s" % str(focus))
			# Pegar o prêmio pela linha: boss = 3 tickets + 250 moedas.
			(focus as Button).pressed.emit()
			_step = 3
			_wait = 0
		3:
			var data: Dictionary = root.get_node("SaveGame").call("data")
			if int(root.get_node("RunConfig").tickets) < 3 or int(data["coins"]) < 250:
				return _fail("premio nao pago")
			var row: Node = _menu.find_child("Missao_daily_0", true, false)
			if str((row.get_node("Estado") as Label).text) != "Prêmio pego":
				return _fail("estado da linha")
			var focus := root.gui_get_focus_owner()
			if focus == null or str(focus.name) != "Missao_daily_0":
				return _fail("foco saiu da linha")
			if str((_menu.find_child("Aba_journal", true, false) as Button).text) != "Diário · 1":
				return _fail("pendentes nao baixaram")
			# Missão não terminada: só avisa.
			(_menu.find_child("Missao_daily_1", true, false) as Button).pressed.emit()
			if not str((_menu.find_child("AvisoDiario", true, false) as Label).text).begins_with("Ainda falta"):
				return _fail("aviso de missao nao terminada")
			# Troca: uma por dia; depois os botões somem.
			var before := str((_j.call("daily") as Array)[2]["id"])
			(_menu.find_child("Trocar_2", true, false) as Button).pressed.emit()
			var after := str((_j.call("daily") as Array)[2]["id"])
			if after == before or (_menu.find_child("Trocar_1", true, false) as Button).visible:
				return _fail("troca: %s -> %s" % [before, after])
			if bool(_scene.call("reroll_mission", 1)):
				return _fail("trocou duas vezes")
			# Semanal pronta pelo título; zera os pendentes e apaga o brilho.
			_scene.call("claim_mission", true, 0)
			if str((_menu.find_child("Aba_journal", true, false) as Button).text) != "Diário" or bool(_scene.get_node("Acampamento").call("journal_glows")):
				return _fail("pendentes zerados")
			# Conquistas: 30 linhas; own1 ganha ao abrir (o título confere, como o menu do web).
			_menu.call("show_journal_kind", "achievements")
			var rows := _menu.find_child("ListaDiario_achievements", true, false).find_children("Conquista_*", "Button", true, false)
			if rows.size() != 30:
				return _fail("conquistas %d" % rows.size())
			var own1: Node = _menu.find_child("Conquista_own1", true, false)
			if str((own1.get_node("Estado") as Label).text) != "Conquistada":
				return _fail("own1 nao conquistada")
			if (_menu.find_child("AvisoDiario", true, false) as Label).visible:
				return _fail("aviso das missoes nas conquistas")
			print("JOURNAL_T3_OK")
			quit()
			return true
	return false

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true
