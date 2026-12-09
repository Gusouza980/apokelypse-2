extends SceneTree

## Resumo do fim da run com os companheiros capturados (plano 2026-12-03-companheiros-captura, T6, parte visual, e o
## ajuste do dono depois do T6): o resumo é UMA coluna numa rolagem só; a seção dos capturados fica entre o card de
## moedas e os botões; um cartão por captura com o estado certo; o cartão de IV dentro do cartão do repetido; ↑↓/←→
## entre os botões dos cartões e os de baixo, com a rolagem acompanhando o foco; roda do mouse rola; os botões são
## alcançáveis rolando; a proteção de abertura vale também para os cartões; Enter grava a escolha (AllyTeam.keep_iv) e
## o cartão mostra o resultado. Sem capturas: sem seção, coluna de 660 no centro e sem rolagem. Ao abrir o resumo, a
## HUD da partida, o painel DEV, o aviso do diário e os marcadores em campo somem.
## Uso: godot --headless --path . --script res://tools/check_run_end_allies.gd

var _scene: Node
var _end: Node
var _cfg: Node
var _frame := 0
var _t0 := 0
var _step := 0
var _wait := 0


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 3)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _key(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	_end.call("_unhandled_input", ev)


func _wheel(down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_WHEEL_DOWN if down else MOUSE_BUTTON_WHEEL_UP
	ev.pressed = true
	ev.factor = 1.0
	_end.call("_input", ev)


func _meta(team: Node, dex: int, fill: int) -> AllyMeta:
	var m: AllyMeta = team.call("roll_meta", dex)
	var iv := Ivs.neutral()
	iv.fill(fill)
	m.iv = iv
	return m


## `c` inteiro na área visível da rolagem. Conta pela posição dentro do conteúdo e pelo valor da rolagem (os filhos
## só são reposicionados no quadro seguinte).
func _in_view(c: Control) -> bool:
	var scroll: ScrollContainer = _end.get("_scroll")
	var content := scroll.get_child(0) as Control
	var y := c.get_global_rect().position.y - content.get_global_rect().position.y
	var v := float(scroll.scroll_vertical)
	return y >= v - 1.0 and y + c.size.y <= v + scroll.size.y + 1.0


## A HUD da partida e o resto que não é o resumo estão escondidos.
func _hud_hidden() -> String:
	var hud: Node = _scene.get_node("HUD")
	if not bool(hud.call("is_hidden_for_end")):
		return "HUD não recebeu hide_for_end"
	for piece in hud.get_node("Scaled").get_children():
		if piece is HudPiece and (piece as Control).visible:
			return "peça da HUD visível: %s" % piece.name
	var dev := _scene.get_node_or_null("RunDirector/DevPanel") as CanvasLayer
	if dev and dev.visible:
		return "painel DEV visível"
	var rift_hud := _scene.get_node_or_null("RunDirector/Rift/RiftHud") as CanvasLayer
	if rift_hud and rift_hud.visible:
		return "HUD da fenda visível"
	if str(root.get_node("Journal").call("toast_text")) != "":
		return "aviso do diário na tela"
	if bool(root.get_node("GameSettings").call("fps_visible")):
		return "contador de FPS visível"
	for n in get_nodes_in_group("field_marker"):
		if (n as CanvasItem).visible:
			return "marcador em campo visível: %s" % n.get_path()
	return ""


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame == 1:
		root.get_node("SaveGame").call("use_memory_defaults")
		_cfg = root.get_node("RunConfig")
		_cfg.call("set_iv", 4, PackedInt32Array([10, 10, 10, 10, 10, 10]))
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
		return false
	if _frame < 4:
		return false
	if _wait > 0:
		_wait -= 1
		return false
	match _step:
		0:
			_end = _scene.get_node("RunEnd")
			# Aviso do diário na fila antes do resumo: tem de sumir com a HUD.
			root.get_node("Journal").emit_signal("notice", "Conquista: teste", "")
			if str(root.get_node("Journal").call("toast_text")) == "":
				return _fail("o aviso de teste não abriu")
			# Sem capturas: sem seção, coluna de sempre, sem rolagem.
			_end.call("show_result", true, "15:00", 3, 10, {"coins": 5, "total_coins": 5})
			_step = 1
			_wait = 2
		1:
			var why := _hud_hidden()
			if why != "":
				return _fail(why)
			var column: Control = _end.get("_column")
			if (_end.get("_allies_panel") as Control).visible or column.custom_minimum_size.x != 660.0:
				return _fail("seção de capturados aberta sem capturas")
			if float(_end.call("scroll_left")) > 0.0:
				return _fail("rolagem sem capturas: %s" % _end.call("scroll_left"))
			if absf(column.get_global_rect().get_center().x - 640.0) > 1.0 or absf(column.size.x - 660.0) > 0.5:
				return _fail("coluna fora do centro: %s" % column.get_global_rect())
			if not _in_view(_end.get("_buttons")[0]):
				return _fail("sem capturas os botões deveriam caber na tela")
			var team: Node = (load("res://scripts/ally_team.gd") as GDScript).call("of", self)
			team.call("resolve", _meta(team, 7, 20), "keep", -1)
			team.call("resolve", _meta(team, 4, 25), "release", -1)
			team.call("resolve", _meta(team, 25, 12), "release", -1)
			var run: Node = _scene.get_node("RunDirector")
			run.set("won", false)
			run.set("state", "over")
			run.set("_end_shown", true) # sem isso o RunDirector reabre o resumo sozinho depois do atraso de fim
			run.call("_show_end")
			_step = 2
			_wait = 2
		2:
			var why := _hud_hidden()
			if why != "":
				return _fail(why)
			if get_nodes_in_group("field_marker").is_empty():
				return _fail("o companheiro no time deveria ter marcador em campo (escondido)")
			var cards: Array = _end.call("ally_cards")
			if cards != ["Squirtle|NOVO NA COLEÇÃO|NO TIME||", "Charmander|REPETIDO|SOLTO||", "Pichu|NOVO NA COLEÇÃO|SOLTO||"]:
				return _fail("cartões: %s" % str(cards))
			# Uma rolagem só, com o resumo inteiro; seção entre as recompensas e os botões.
			var scrolls := (_end as Node).find_children("*", "ScrollContainer", true, false)
			if scrolls.size() != 1 or scrolls[0] != _end.get("_scroll"):
				return _fail("deveria haver uma ScrollContainer só: %d" % scrolls.size())
			var scroll: ScrollContainer = scrolls[0]
			var column: Control = _end.get("_column")
			var panel: Control = _end.get("_allies_panel")
			var reward: Control = _end.get("_reward_panel")
			var buttons: Array = _end.get("_buttons")
			var title: Control = _end.get("_title")
			for c: Control in [title, reward, panel, buttons[0] as Control]:
				if not scroll.is_ancestor_of(c):
					return _fail("%s fora da rolagem" % c.name)
			if panel.get_parent() != column or not panel.visible:
				return _fail("a seção dos capturados deveria ser filha da coluna")
			var row: Control = (buttons[0] as Control).get_parent()
			if not (reward.get_index() < panel.get_index() and panel.get_index() < row.get_index()):
				return _fail("ordem na coluna: recompensas %d, capturados %d, botões %d" % [reward.get_index(), panel.get_index(), row.get_index()])
			if not (reward.get_global_rect().end.y <= panel.get_global_rect().position.y and panel.get_global_rect().end.y <= row.get_global_rect().position.y):
				return _fail("ordem vertical errada: %s %s %s" % [reward.get_global_rect(), panel.get_global_rect(), row.get_global_rect()])
			if column.custom_minimum_size.x != 660.0 or absf(column.get_global_rect().get_center().x - 640.0) > 1.0:
				return _fail("com capturas a coluna deveria seguir com 660 no centro: %s" % column.get_global_rect())
			if float(_end.call("scroll_left")) <= 0.0 or scroll.scroll_vertical != 0:
				return _fail("com 3 capturas e um repetido o resumo deveria rolar e abrir no topo")
			if not scroll.get_v_scroll_bar().visible:
				return _fail("barra de rolagem escondida")
			if not _in_view(title) or _in_view(buttons[0]):
				return _fail("ao abrir: título na tela e botões abaixo")
			if not (_end.get("_more") as Control).visible:
				return _fail("sem o aviso de rolar para baixo")
			# Cartão de IV dentro do cartão do repetido.
			var ivs: Array = _end.get("_iv_cards")
			var card_list: Array = _end.get("_cards")
			if ivs[0] != null or ivs[2] != null or ivs[1] == null or not (card_list[1] as Node).is_ancestor_of(ivs[1]) or not (ivs[1] as Control).visible:
				return _fail("cartão de IV só no repetido e dentro do cartão dele")
			# Novos primeiro (grade de 2, mesma altura), repetido depois, numa linha só dele.
			var sq: Control = card_list[0]
			var pi: Control = card_list[2]
			var ch: Control = card_list[1]
			if sq.get_parent() != pi.get_parent() or sq.get_global_rect().position.x >= pi.get_global_rect().position.x:
				return _fail("os dois novos deveriam dividir a primeira linha")
			if absf(sq.size.y - pi.size.y) > 0.5:
				return _fail("novos com alturas diferentes: %s %s" % [sq.size.y, pi.size.y])
			if ch.get_global_rect().position.y < pi.get_global_rect().end.y or ch.get_parent() != panel.get_child(0).get_child(2):
				return _fail("o repetido deveria vir depois dos novos, numa linha só dele")
			if (_end.get("_order") as Array) != [0, 2, 1]:
				return _fail("ordem na tela: %s" % str(_end.get("_order")))
			if (_end.get("_cbtn") as Array).size() != 2:
				return _fail("botões do repetido ausentes")
			if int(_end.get("_focus")) != 0:
				return _fail("o foco inicial deveria seguir em Tentar de novo")
			# ↑ sobe para o repetido (Manter o novo IV) e a rolagem vai até o cartão.
			_key("ui_up")
			if int(_end.get("_focus")) != 2:
				return _fail("↑ não subiu ao cartão: %d" % int(_end.get("_focus")))
			if not _in_view(card_list[1]):
				return _fail("a rolagem não acompanhou o foco no cartão")
			_key("ui_right")
			if int(_end.get("_focus")) != 3:
				return _fail("→ no cartão: %d" % int(_end.get("_focus")))
			_key("ui_down")
			if int(_end.get("_focus")) != 1:
				return _fail("↓ deveria voltar ao botão de baixo do mesmo lado: %d" % int(_end.get("_focus")))
			if not _in_view(buttons[1]) or float(_end.call("scroll_left")) > 0.0:
				return _fail("a rolagem não desceu até os botões")
			# Roda do mouse: sobe até o topo e desce de volta até os botões.
			for i in 40:
				_wheel(false)
			if scroll.scroll_vertical != 0 or _in_view(buttons[0]):
				return _fail("a roda não subiu até o topo: %d" % scroll.scroll_vertical)
			for i in 40:
				_wheel(true)
			if float(_end.call("scroll_left")) > 0.0 or not _in_view(buttons[0]):
				return _fail("a roda não desceu até os botões")
			# ↓ sem linha para onde ir rola (aqui já está no fim: fica).
			_key("ui_down")
			if int(_end.get("_focus")) != 1:
				return _fail("↓ no fim mudou o foco")
			_key("ui_up")
			_key("ui_left")
			# Dentro da proteção, Enter no cartão não grava.
			_key("ui_accept")
			if _cfg.call("iv_of", 4) != PackedInt32Array([10, 10, 10, 10, 10, 10]):
				return _fail("escolheu dentro da proteção")
			_t0 = Time.get_ticks_msec()
			_step = 3
		3:
			if Time.get_ticks_msec() - _t0 < 900:
				return false
			_key("ui_accept")
			var iv: PackedInt32Array = _cfg.call("iv_of", 4)
			if iv != PackedInt32Array([25, 25, 25, 25, 25, 25]):
				return _fail("Manter o novo IV não gravou: %s" % str(iv))
			var cards: Array = _end.call("ally_cards")
			if str(cards[1]) != "Charmander|REPETIDO|SOLTO||IV novo mantido":
				return _fail("cartão depois da escolha: %s" % str(cards[1]))
			if int(_end.get("_focus")) != 0 or (_end.get("_cbtn") as Array)[0].visible:
				return _fail("depois da escolha o foco volta para baixo e os botões somem")
			if not _in_view((_end.get("_buttons") as Array)[0]):
				return _fail("depois da escolha pelo teclado a rolagem deveria seguir até os botões")
			# Sem repetido pendente, ↑ rola para cima (é o jeito de ver as capturas pelo teclado).
			var before := int((_end.get("_scroll") as ScrollContainer).scroll_vertical)
			_key("ui_up")
			if int(_end.get("_focus")) != 0:
				return _fail("↑ subiu para um cartão já decidido")
			if int((_end.get("_scroll") as ScrollContainer).scroll_vertical) >= before:
				return _fail("↑ sem linha para onde ir deveria rolar para cima")
			# Só novos, em número ímpar: o último fica sozinho, sem esticar, e sem o grupo dos repetidos.
			var fresh: Array = []
			for d: Array in [[7, "Squirtle"], [25, "Pichu"], [133, "Eevee"]]:
				fresh.append({"dex": d[0], "captured_dex": d[0], "final_dex": d[0], "name": d[1], "bond": 0, "traits": [],
					"iv": Ivs.neutral(), "owned_iv": PackedInt32Array(), "new": true, "in_team": false, "decision": ""})
			_end.call("show_result", true, "15:00", 3, 10, {"coins": 5, "total_coins": 5, "allies": fresh})
			_step = 4
			_wait = 2
		4:
			var cards: Array = _end.get("_cards")
			var w := float(_end.get("CARD_W"))
			var last: Control = cards[2]
			if last.get_parent().get_child_count() != 1 or absf(last.size.x - w) > 0.5 or absf((cards[0] as Control).size.x - w) > 0.5:
				return _fail("novo ímpar: %s (esperado %s)" % [last.size, w])
			if absf(last.size.y - (cards[0] as Control).size.y) > 0.5:
				return _fail("novos com alturas diferentes")
			var list: Node = (_end.get("_allies_panel") as Node).get_child(0).get_child(2)
			for c in list.get_children():
				if c is Label and str((c as Label).text).begins_with("REPETIDOS"):
					return _fail("grupo dos repetidos vazio na tela")
			print("RUN_END_ALLIES_OK")
			quit()
			return true
	return false
