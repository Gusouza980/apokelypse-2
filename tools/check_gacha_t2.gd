extends SceneTree

## Tela do gacha (plano gacha-maquina, T2): a máquina e a grade do que pode sair (uma célula por
## inicial do banner em ordem de Pokédex, os cartões das bolas (nome, chance de sair e de IV melhor), os sprites carregam), ←→ trocam o banner com volta, a
## contagem "seus", os botões giram (x1, x10 com ticket ×10, X no teclado) e sem ticket nada é gasto,
## a mensagem aparece. Trocar de banner e abrir a tela não passam de um quadro (< 16 ms).
## (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0
var _roll: GDScript


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]
	cfg.tickets = 11
	cfg.tickets_ten = 1
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	_roll = load("res://scripts/gacha_roll.gd") as GDScript


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _cells() -> Array[Control]:
	var out: Array[Control] = []
	for c: Control in _ui.get("_cells"):
		if c.visible:
			out.append(c)
	return out


func _label(name: String) -> String:
	return (_ui.get(name) as Label).text


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	_ui._unhandled_input(e)


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	match _step:
		0:
			var t0 := Time.get_ticks_usec()
			_scene.call("open_gacha")
			var ms := float(Time.get_ticks_usec() - t0) / 1000.0
			_ui = _scene.get("_gacha")
			if not _ui.visible or _ui.size.x < 1000.0:
				return _fail("gacha não abriu ou sem tamanho: %s" % _ui.size)
			if ms > 16.0:
				return _fail("abrir levou %.1f ms" % ms)
			var kanto: Array[int] = _roll.call("banner", 1)
			if _cells().size() != kanto.size() or _label("_count") != "3 / 63 SEUS":
				return _fail("grade %d, contagem '%s'" % [_cells().size(), _label("_count")])
			# Sem raridade: todas as iniciais em ordem de Pokédex, e os cartões mostram as bolas.
			var cells: Array = _ui.get("_cell_dex")
			if int(cells[0]) != int(kanto.min()) or int(cells[kanto.size() - 1]) != int(kanto.max()):
				return _fail("a grade não está em ordem de Pokédex")
			var texts: Array[String] = []
			for n in _ui.find_children("*", "Label", true, false):
				texts.append((n as Label).text)
			for want in ["POKÉ", "SAI 50%", "IV+ 20%", "SUPER", "SAI 30%", "IV+ 40%", "ULTRA", "SAI 18%", "IV+ 60%", "MASTER", "SAI 2%", "IV+ 85%"]:
				if not texts.has(want):
					return _fail("cartão das bolas sem '%s'" % want)
			if _label("_odds") != "CADA INICIAL: 1 EM 63, DE QUALQUER BOLA   BRILHANTE: 1 EM 100":
				return _fail("odds '%s'" % _label("_odds"))
			_step = 1
			_wait = 0
		1:
			if _wait < 20:
				return false
			# Os sprites carregaram (todas as células com textura) e quem é seu não tem silhueta.
			for c in _cells():
				if (c.get_node("Mini") as TextureRect).texture == null:
					return _fail("sprite não carregou")
			var own_plain := 0
			for c in _cells():
				if (c.get_node("Mini") as TextureRect).material == null:
					own_plain += 1
			if own_plain != 3:
				return _fail("%d sprites sem silhueta, esperado 3" % own_plain)
			# ←→ nos botões trocam o banner, com volta; o letreiro e os pontos seguem.
			var left := InputEventAction.new()
			left.action = "ui_left"
			left.pressed = true
			_ui.call("_button_input", left)
			if int(_ui.get("_gen")) != 9 or _label("_sign_label") != "PALDEA" or int(_ui.get("_machine").get("gen")) != 9:
				return _fail("← de Kanto não foi para Paldea: %s" % _label("_sign_label"))
			var t0 := Time.get_ticks_usec()
			var right := InputEventAction.new()
			right.action = "ui_right"
			right.pressed = true
			_ui.call("_button_input", right)
			var ms := float(Time.get_ticks_usec() - t0) / 1000.0
			if int(_ui.get("_gen")) != 1 or ms > 16.0:
				return _fail("→ voltou a Kanto %s em %.1f ms" % [_ui.get("_gen"), ms])
			# x1 gasta 1 ticket; X com 10 comuns gasta os 10 (o ticket ×10 fica); sem 10, X gasta o ticket ×10.
			var cfg: Node = root.get_node("RunConfig")
			_ui.call("_spin", 1)
			if int(cfg.tickets) != 10 or not bool(_ui.get("_busy")):
				return _fail("x1 não gastou 1 ticket ou não abriu a cena")
			# Durante a cena X e Enter só adiantam: nenhum ticket a mais; no fim, outro volta à máquina.
			_key(KEY_X)
			if int(cfg.tickets) != 10 or not bool(_ui.get("_done")):
				return _fail("X na cena gastou ticket ou não adiantou")
			_key(KEY_X)
			if bool(_ui.get("_busy")) or (_ui.get("_stage") as Control).visible:
				return _fail("X no fim da cena não voltou à máquina")
			_key(KEY_X)
			if int(cfg.tickets) != 0 or int(cfg.tickets_ten) != 1:
				return _fail("X: tickets %d, ×10 %d" % [cfg.tickets, cfg.tickets_ten])
			_ui.call("_advance")
			_ui.call("_advance")
			_key(KEY_X)
			if int(cfg.tickets_ten) != 0 or cfg.owned.size() < 4:
				return _fail("X com só o ticket ×10 não girou")
			# Sem nada: não gasta e a mensagem explica.
			_ui.call("_advance")
			_ui.call("_advance")
			_ui.call("_spin", 1)
			if int(cfg.tickets) != 0 or not _label("_hint").begins_with("SEM TICKETS"):
				return _fail("sem ticket: '%s'" % _label("_hint"))
			print("GACHA_T2_OK")
			quit()
			return true
	return false
