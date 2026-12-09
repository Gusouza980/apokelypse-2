extends SceneTree

## Escolha de vitamina ao pular a carta de nível (plano 2026-12-09-naturezas-e-vitaminas; web run-ui.js skip).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_vitamin_skip.gd
## Confere: o botão "Pular [Espaço]" aparece na oferta normal (não só em debug) e some na troca "vagas cheias"; [Espaço]
## pula (antes do ui_accept, que também é Espaço no Godot); a tela fica aberta com 2 cartas de vitamina, título "Escolha
## uma vitamina", faixa rosada e sem Trocar/Vetar/Pular; [R] e [V] não fazem nada; a proteção de abertura vale; [2] escolhe a
## 2ª, a vitamina entra no parceiro, o nível conta (finish_card uma vez) e a escolha dupla não abre; Select do controle também
## pula; o mesmo seed dá o mesmo par; as cartas cabem em 1280×720 com os textos sem corte nos 3 tamanhos de HUD.

var _fail := ""
var _scene: Node
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.size = Vector2i(1280, 720)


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


func _key(ui: Node, code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.pressed = true
	ui._unhandled_input(ev)


func _run() -> void:
	for k in 5:
		await physics_frame
	var player: Node = _scene.get_node("Charmander")
	player.set("dev_god", true)
	var run: Node = _scene.get_node("RunDirector")
	var ui: Node = _scene.get_node("LevelUI")
	var skip := ui.get("_skip") as Button
	run.set("pending_levels", 1)
	run.call("request_level_up")
	await _frames(20)
	_check(bool(ui.call("is_open")) and skip.visible and skip.text.contains("Pular"), "Pular devia aparecer: %s %s" % [skip.visible, skip.text])
	# Troca "vagas cheias": Pular some.
	ui.set("_opened_ms", 0)
	ui.set("_swapping", {"kind": "stat", "id": "crit"})
	ui.call("_refresh_actions")
	_check(not skip.visible, "Pular devia sumir na troca")
	ui.set("_swapping", {})
	ui.call("_refresh_actions")
	# [Espaço] pula: 2 vitaminas, título e botões.
	var stacks0: PackedInt32Array = (player.get("vit_stacks") as PackedInt32Array).duplicate()
	run.set("_second_due", true)
	_key(ui, KEY_SPACE)
	await _frames(20)
	var cards: Array = ui.get("_cards")
	_check(bool(ui.call("vitamin_pick")) and bool(ui.call("is_open")) and cards.size() == 2, "Espaço devia abrir as vitaminas (%s)" % str(cards))
	for c: Dictionary in cards:
		_check(str(c.get("kind", "")) == "vitamin", "carta que não é vitamina: %s" % str(c))
	_check((ui.get("_title") as Label).text == "Escolha uma vitamina" and str(ui.call("kicker_text")).contains("pulada"), "título: %s / %s" % [(ui.get("_title") as Label).text, ui.call("kicker_text")])
	_check(not skip.visible and not (ui.get("_reroll") as Button).visible and not (ui.get("_ban") as Button).visible, "botões deviam sumir na vitamina")
	_check(not bool(run.call("needs_second")), "pular devia cancelar a escolha dupla")
	var shown: Array = ui.call("shown_texts")
	_check(shown.size() == 2, "cartas à vista: %d" % shown.size())
	var rr := int(run.call("rerolls_left"))
	_key(ui, KEY_R)
	_key(ui, KEY_V)
	_check(bool(ui.call("vitamin_pick")) and int(run.call("rerolls_left")) == rr and not bool(ui.call("ban_mode")), "R/V não deviam agir na vitamina")
	_key(ui, KEY_SPACE)
	_check((ui.get("_cards") as Array) == cards, "Espaço de novo não devia sortear outro par")
	# Proteção: logo depois de pular, [1] não vale.
	ui.set("_opened_ms", Time.get_ticks_msec())
	_key(ui, KEY_1)
	_check(bool(ui.call("vitamin_pick")), "a proteção de abertura devia segurar a escolha")
	# Layout: cartas dentro de 1280×720, nome e linha sem corte, nos 3 tamanhos de HUD.
	var store: Node = root.get_node("GameSettings")
	var keep := str(store.call("get_hud_size"))
	for size in ["large", "normal", "small"]:
		store.call("set_hud_size", size)
		await _frames(3)
		var view := Rect2(Vector2.ZERO, Vector2(root.size))
		for i in 2:
			var card := (ui.get("_panels") as Array)[i] as PanelContainer
			var r := card.get_global_rect()
			_check(view.encloses(r), "carta %d fora da tela (%s) em %s" % [i, r, size])
			var line := card.find_child("Linha", true, false) as Label
			_check(line.get_line_count() <= line.get_visible_line_count() or line.get_visible_line_count() == 0 or not line.text.ends_with("…"), "linha cortada: %s" % line.text)
		var sheet := (ui.get("_sheet_title") as Label)
		_check(view.encloses(sheet.get_global_rect()), "ficha fora da tela em %s" % size)
		var hint := ui.get("_hint") as Label
		_check(view.encloses(hint.get_global_rect()), "dica fora da tela em %s" % size)
	store.call("set_hud_size", keep)
	# [2] escolhe a 2ª: a dose entra, o nível conta e o jogo volta.
	var want := str((cards[1] as Dictionary)["id"])
	ui.set("_opened_ms", 0)
	_key(ui, KEY_2)
	await _frames(2)
	var stacks: PackedInt32Array = player.get("vit_stacks")
	var idx := Vitamins.index_of(want)
	_check(idx < 0 or stacks[idx] == stacks0[idx] + 1, "a vitamina %s não entrou: %s" % [want, stacks])
	_check(not bool(ui.call("is_open")) and str(run.get("state")) == "playing" and int(run.get("pending_levels")) == 0, "devia fechar e voltar ao jogo (%s)" % run.get("state"))
	await _frames(20)
	# Controle: Select pula.
	run.set("pending_levels", 1)
	run.call("request_level_up")
	await _frames(20)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_BACK
	pad.pressed = true
	ui._unhandled_input(pad)
	_check(bool(ui.call("vitamin_pick")), "Select do controle devia pular")
	# Enter (ui_accept) confirma a vitamina em foco.
	ui.set("_opened_ms", 0)
	var accept := InputEventAction.new()
	accept.action = "ui_accept"
	accept.pressed = true
	ui._unhandled_input(accept)
	await _frames(2)
	_check(not bool(ui.call("is_open")) and str(run.get("state")) == "playing", "Enter devia confirmar a vitamina")
	# Mesmo seed, mesmo par: duas runs pulam no mesmo ponto.
	var rng: Node = root.get_node("Rng")
	rng.call("begin_run", 99)
	var p1: Array = Vitamins.roll_skip(Vitamins.empty(), rng.get("vitamin") as RandomNumberGenerator)
	rng.call("begin_run", 99)
	var p2: Array = Vitamins.roll_skip(Vitamins.empty(), rng.get("vitamin") as RandomNumberGenerator)
	_check(str(p1) == str(p2), "seed igual, par diferente: %s %s" % [p1, p2])
	if _fail == "":
		print("check_vitamin_skip: OK")
	else:
		push_error(_fail)
	_done = true
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
