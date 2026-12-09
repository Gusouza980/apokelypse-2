extends SceneTree

## Interface das cartas de nível do Treinador (plano 2026-12-08-cartas-de-nivel, C4): rodapé com Trocar (n) e Vetar (n)
## (somem com n = 0, Vetar some com 1 carta); trocar gasta 1 e refaz as cartas sem fechar a tela ([R] também); modo
## veto liga e desliga ([V], [Esc]), vetar tira a carta e desliga o modo; escolha dupla abre a 2ª oferta sem fechar
## (também depois da troca "vagas cheias") e finish_card roda uma vez só, no fim; 4 cartas cabem na tela com [1]..[4];
## a Tenda mostra as 4 fichas novas na aba Treinador (nome, efeito inteiro, preço e ícone próprio).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_cards_ui_c4.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	player.set("dev_god", true)
	var save: Node = root.get_node("SaveGame")
	var run: Node = _scene.get_node("RunDirector")
	var ui: Node = _scene.get_node("LevelUI")
	((save.call("data") as Dictionary)["tupg"] as Dictionary).merge({"cards4": 0, "double": 0, "reroll": 2, "ban": 2}, true)
	player.call("_apply_species")
	var rr_btn := ui.get("_reroll") as Button
	var ban_btn := ui.get("_ban") as Button
	# Abre a oferta: Trocar (3) e Vetar (2) à vista.
	run.set("pending_levels", 1)
	run.call("request_level_up")
	await _frames(20)
	_check(bool(ui.call("is_open")), "a tela de nível não abriu")
	_check(rr_btn.visible and rr_btn.text.begins_with("Trocar (3)"), "botão Trocar: %s %s" % [rr_btn.visible, rr_btn.text])
	_check(ban_btn.visible and ban_btn.text.begins_with("Vetar (2)"), "botão Vetar: %s %s" % [ban_btn.visible, ban_btn.text])
	# Trocar: gasta 1, refaz as cartas e a tela não fecha nem apaga o fundo.
	var root_ui := ui.get("_root") as Control
	ui.call("reroll")
	_check(int(run.call("rerolls_left")) == 2 and rr_btn.text.begins_with("Trocar (2)"), "trocar devia gastar 1 (%d, %s)" % [run.call("rerolls_left"), rr_btn.text])
	_check(bool(ui.call("is_open")) and is_equal_approx(root_ui.modulate.a, 1.0), "trocar não pode fechar nem piscar a tela")
	await _frames(20)
	_key(ui, KEY_R)
	_check(int(run.call("rerolls_left")) == 1, "[R] devia trocar (%d)" % run.call("rerolls_left"))
	await _frames(20)
	# Modo veto: V liga e desliga, Esc desliga, a dica muda e as cartas ganham a borda vermelha.
	_key(ui, KEY_V)
	_check(bool(ui.call("ban_mode")) and (ui.get("_hint") as Label).text.contains("vetá-la"), "[V] devia ligar o modo veto")
	_check(ban_btn.text.begins_with("Cancelar veto"), "o botão Vetar devia acender no modo veto: %s" % ban_btn.text)
	_key(ui, KEY_V)
	_check(not bool(ui.call("ban_mode")), "[V] devia desligar o modo veto")
	ui.call("toggle_ban")
	var esc := InputEventAction.new()
	esc.action = "ui_cancel"
	esc.pressed = true
	ui._unhandled_input(esc)
	_check(not bool(ui.call("ban_mode")) and bool(ui.call("is_open")), "[Esc] devia só desligar o modo veto")
	# Vetar uma carta: ela sai, as outras ficam, o modo desliga e o veto é gasto (vale mesmo na proteção de abertura).
	ui.call("toggle_ban")
	var before: Array = (ui.get("_cards") as Array).duplicate()
	ui.set("_opened_ms", Time.get_ticks_msec())
	ui.call("_player_pick", 0)
	var after: Array = ui.get("_cards")
	_check(after.size() == before.size() - 1 and int(run.call("bans_left")) == 1, "vetar devia tirar 1 carta (%d → %d, vetos %d)" % [before.size(), after.size(), run.call("bans_left")])
	_check(not bool(ui.call("ban_mode")) and bool(ui.call("is_open")), "o modo veto devia desligar depois de vetar")
	var shown := 0
	for p: PanelContainer in ui.get("_panels"):
		if (p.get_parent() as Control).visible:
			shown += 1
	_check(shown == after.size(), "cartas à vista %d (esperado %d)" % [shown, after.size()])
	# Sem trocas ou sem vetos o botão some; com 1 carta Vetar some.
	run.set("rerolls_used", 99)
	run.set("bans_used", 99)
	ui.call("_refresh_actions")
	_check(not rr_btn.visible and not ban_btn.visible, "sem trocas e vetos os botões deviam sumir")
	ui.call("reroll")
	ui.call("toggle_ban")
	_check(not bool(ui.call("ban_mode")), "sem vetos o modo veto não liga")
	run.set("rerolls_used", 0)
	run.set("bans_used", 0)
	ui.call("_present", [{"kind": "stat", "id": "atk", "title": "Potência", "desc": "+10%"}])
	_check(not ban_btn.visible and rr_btn.visible, "com 1 carta Vetar some e Trocar fica")
	# Escolha dupla: a 1ª carta aplica, a tela fica aberta com a faixa "Segunda escolha" e finish_card ainda não rodou.
	ui.call("_present", [{"kind": "stat", "id": "atk", "title": "Potência", "desc": "+10%"}, {"kind": "stat", "id": "spd", "title": "Corrida", "desc": "+7%"},
		{"kind": "stat", "id": "cd", "title": "Reflexos", "desc": "-8%"}])
	run.set("_second_due", true)
	ui.call("_paint_banner")
	_check(str(ui.call("kicker_text")).contains("Escolha dupla"), "a faixa devia avisar a escolha dupla: %s" % ui.call("kicker_text"))
	run.set("pending_levels", 1) # se finish_card rodar cedo, abre outra oferta e a 2ª escolha some
	ui.set("_opened_ms", 0)
	ui.call("_choose", 0)
	var stacks: Dictionary = player.get("stat_stacks")
	_check(int(stacks.get("atk", 0)) == 1, "a 1ª carta devia valer na hora")
	_check(bool(ui.call("is_open")) and bool(ui.call("second_pick")) and str(ui.call("kicker_text")).contains("Segunda escolha"), "a 2ª oferta devia abrir sem fechar (%s)" % ui.call("kicker_text"))
	_check(int(run.get("pending_levels")) == 1 and bool(run.get("_second_pick")), "finish_card rodou antes da 2ª escolha")
	_check(rr_btn.visible and ban_btn.visible, "na 2ª escolha Trocar e Vetar continuam")
	# Trocar na 2ª escolha não sorteia outra escolha dupla.
	ui.call("reroll")
	_check(bool(ui.call("second_pick")) and not bool(run.call("needs_second")), "trocar na 2ª escolha não encadeia outra")
	# A 2ª escolha fecha pelo caminho normal: finish_card uma vez (a próxima oferta pendente abre; com duas chamadas o
	# jogo voltaria a correr).
	ui.call("_present", [{"kind": "stat", "id": "spd", "title": "Corrida", "desc": "+7%"}, {"kind": "stat", "id": "cd", "title": "Reflexos", "desc": "-8%"}])
	ui.set("_opened_ms", 0)
	ui.call("_choose", 0)
	await _frames(2)
	_check(int(stacks.get("spd", 0)) == 1, "a 2ª carta devia valer")
	_check(int(run.get("pending_levels")) == 0 and str(run.get("state")) == "levelup" and bool(run.get("_offering")), "finish_card devia rodar uma vez (estado %s, pendentes %d)" % [run.get("state"), run.get("pending_levels")])
	_check(not bool(ui.call("second_pick")), "a oferta seguinte não é 2ª escolha")
	await _frames(30)
	# Troca "vagas cheias" na 1ª carta também abre a 2ª oferta.
	for id in ["def", "xp", "mag", "area", "rgn", "hp"]:
		if (player.get("stat_order") as Array).size() < int(player.get("max_stat")):
			run.call("_give_stat", player, id)
	var order: Array = player.get("stat_order")
	_check(order.size() == int(player.get("max_stat")), "melhorias cheias: %d/%d" % [order.size(), player.get("max_stat")])
	ui.call("_present", [{"kind": "stat", "id": "crit", "title": "Crítico", "desc": "", "replace": true}, {"kind": "stat", "id": "heal", "title": "Fruta", "desc": ""}])
	run.set("_second_due", true)
	run.set("pending_levels", 0)
	ui.set("_opened_ms", 0)
	ui.call("_choose", 0)
	_check(not (ui.get("_swapping") as Dictionary).is_empty() and not rr_btn.visible and not ban_btn.visible, "na troca vagas cheias Trocar e Vetar somem")
	var old := str(order[0])
	ui.set("_opened_ms", 0)
	ui.call("_choose", 0)
	_check(order.has("crit") and not order.has(old), "a troca vagas cheias devia soltar %s: %s" % [old, str(order)])
	_check(bool(ui.call("is_open")) and bool(ui.call("second_pick")) and bool(run.get("_offering")), "depois da troca vagas cheias a 2ª oferta devia abrir")
	ui.set("_opened_ms", 0)
	ui.call("_present", [{"kind": "stat", "id": "heal", "title": "Fruta", "desc": ""}, {"kind": "stat", "id": "heal", "title": "Fruta", "desc": ""}])
	ui.call("_choose", 1)
	await _frames(2)
	_check(not bool(run.get("_offering")) and str(run.get("state")) == "playing", "a 2ª escolha devia fechar (estado %s)" % run.get("state"))
	await _frames(30)
	# 4 cartas: cabem na tela, sem sobrepor, com [1]..[4], e [4] escolhe a 4ª.
	((save.call("data") as Dictionary)["tupg"] as Dictionary)["cards4"] = 5
	player.call("_apply_species")
	run.set("pending_levels", 1)
	run.call("request_level_up")
	var four: Array = []
	for k in 60:
		four = run.call("_roll_cards", false)
		if four.size() == 4:
			break
	_check(four.size() == 4, "Oferta extra no máximo devia dar 4 cartas")
	ui.call("_present", four)
	await _frames(20)
	_cards_on_screen(ui, 4)
	_check((ui.get("_hint") as Label).text.begins_with("[1][2][3][4]"), "dica das 4 teclas: %s" % (ui.get("_hint") as Label).text)
	var key4 := (ui.get("_panels") as Array)[3].find_child("Tecla", true, false) as Label
	_check(key4.text == "[4]", "tecla da 4ª carta: %s" % key4.text)
	for p: PanelContainer in ui.get("_panels"):
		if not (p.get_parent() as Control).visible:
			continue
		var nome := p.find_child("Nome", true, false) as Label
		_check(p.get_global_rect().grow(1.0).encloses(nome.get_global_rect()), "o nome %s passa da carta" % nome.text)
	var footer := rr_btn.get_parent() as Control
	_check(root.get_visible_rect().encloses(footer.get_global_rect()), "o rodapé passa da tela com 4 cartas: %s" % str(footer.get_global_rect()))
	ui.set("_opened_ms", 0)
	_key(ui, KEY_4)
	await _frames(2)
	_check(not bool(ui.call("is_open")), "[4] devia escolher a 4ª carta")
	await _frames(30)
	# Tenda: a aba Treinador mostra as 4 fichas novas, com o efeito inteiro, preço e ícone próprio.
	_scene.queue_free()
	await _frames(3)
	paused = false
	var data: Dictionary = save.call("data")
	data["coins"] = 24000
	data["tupg"] = {"cards4": 2, "double": 1, "reroll": 3, "ban": 1}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(5)
	title.call("open_upgrades")
	await _frames(10)
	var up_ui: Node = title.get("_upgrades")
	up_ui.call("show_kind", "trainer")
	await _frames(5)
	var nodes: Dictionary = up_ui.get("_nodes")
	var trainer_cards: Array = (up_ui.get("_cards") as Dictionary)["trainer"]
	_check(trainer_cards.size() == 26, "a aba Treinador devia ter 26 fichas (%d)" % trainer_cards.size())
	var want := {"cards4": ["OFERTA EXTRA", "COMPRAR  7700"], "double": ["ESCOLHA DUPLA", "COMPRAR  4750"], "reroll": ["TROCA DE CARTAS", "COMPRAR  16000"], "ban": ["VETO", "COMPRAR  4290"]}
	var seen := {}
	for id: String in want:
		var key := "trainer/%s" % id
		_check(nodes.has(key), "a Tenda não tem a ficha %s" % id)
		if not nodes.has(key):
			continue
		var n: Dictionary = nodes[key]
		_check((n["name"] as Label).text == str(want[id][0]), "nome de %s: %s" % [id, (n["name"] as Label).text])
		_check((n["seal_text"] as Label).text == str(want[id][1]), "preço de %s: %s" % [id, (n["seal_text"] as Label).text])
		var unit := n["unit"] as Label
		var px := unit.get_theme_font_size("font_size")
		_check(UiStyle.regular.get_string_size(unit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= unit.size.x, "o efeito de %s não cabe: %s" % [id, unit.text])
		var bytes := UiIcons.upgrade_icon(id, "trainer").get_image().get_data()
		_check(not seen.has(bytes), "o ícone de %s é igual ao de %s" % [id, seen.get(bytes, "")])
		seen[bytes] = id
	_check((nodes["trainer/cards4"]["now"] as Label).text.contains("+28%"), "agora da Oferta extra: %s" % (nodes["trainer/cards4"]["now"] as Label).text)
	var bonus_ids: Array[String] = []
	for slot: Dictionary in up_ui.get("_bonus_trainer"):
		if (slot["amount"] as Label).visible:
			bonus_ids.append("%s %s" % [(slot["amount"] as Label).text, (slot["label"] as Label).text])
	_check(bonus_ids == ["+28% 4 CARTAS", "+8% DUPLA", "+3 TROCAS", "+1 VETOS"], "Seu bônus: %s" % str(bonus_ids))
	# A última ficha (Veto), com o foco, fica à vista dentro do quadro.
	((nodes["trainer/ban"] as Dictionary)["button"] as Button).grab_focus()
	await _frames(30)
	var view := (up_ui.get("_view") as Control).get_global_rect().grow(1.0)
	_check(view.encloses((nodes["trainer/ban"]["card"] as Control).get_global_rect()), "a ficha do Veto não ficou à vista ao receber o foco")
	title.queue_free()
	await _frames(2)
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("CARDS_UI_C4_OK")
		quit(0)
	_done = true


## `n` cartas à vista, todas inteiras dentro da tela e sem se sobrepor.
func _cards_on_screen(ui: Node, n: int) -> void:
	var shown: Array[Rect2] = []
	for p: PanelContainer in ui.get("_panels"):
		if (p.get_parent() as Control).visible:
			shown.append(p.get_global_rect())
	_check(shown.size() == n, "%d cartas à vista (esperado %d)" % [shown.size(), n])
	var screen := root.get_visible_rect()
	for i in shown.size():
		_check(screen.encloses(shown[i]), "carta %d fora da tela %s" % [i + 1, str(shown[i])])
		for j in i:
			_check(not shown[i].intersects(shown[j]), "cartas %d e %d sobrepostas" % [j + 1, i + 1])


func _key(ui: Node, code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	ui._unhandled_input(e)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
