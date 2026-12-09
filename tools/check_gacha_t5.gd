extends SceneTree

## Uso completo do gacha com entrada de verdade (plano gacha-maquina, T5): do acampamento, com o
## teclado e o mouse pelo Input, abre o gacha, troca o banner com ←→, gira com Enter (só um ticket
## é gasto), Enter adianta e volta, X gira o ×10 com o ticket ×10, clique do mouse adianta, Esc no
## meio da cena fecha a tela sem perder a tiragem. (Com -s o SaveGame fica desligado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets = 3
	cfg.tickets_ten = 1
	root.get_node("Rng").gacha.seed = 1  # sem repetido na primeira tiragem (o cartão de IVs tiraria o foco do Enter)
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


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = at
		e.global_position = at
		e.pressed = down
		Input.parse_input_event(e)


func _busy() -> bool:
	return bool(_ui.get("_busy"))


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	_wait = 0
	var cfg: Node = root.get_node("RunConfig")
	match _step:
		0:
			_scene.call("open_gacha")
			_ui = _scene.get("_gacha")
			_step = 1
		1:
			var f := root.gui_get_focus_owner()
			if f == null or str(f.name) != "Tirar1":
				return _fail("o foco devia estar em Tirar1")
			_press(KEY_RIGHT)
			_step = 2
		2:
			if int(_ui.get("_gen")) != 2:
				return _fail("→ não trocou o banner (gen %s)" % _ui.get("_gen"))
			_press(KEY_LEFT)
			_step = 3
		3:
			if int(_ui.get("_gen")) != 1:
				return _fail("← não voltou ao banner 1")
			_press(KEY_ENTER)
			_step = 4
		4:
			if not _busy() or int(cfg.tickets) != 2:
				return _fail("Enter não girou (tickets %d)" % int(cfg.tickets))
			# Enter, Enter, Enter e mais Enter: adianta, volta, gira de novo e adianta. Nada além de 2 tiragens.
			_press(KEY_ENTER)
			_step = 5
		5:
			if not bool(_ui.get("_done")) or int(cfg.tickets) != 2:
				return _fail("Enter na cena não adiantou sem gastar (tickets %d)" % int(cfg.tickets))
			_press(KEY_ENTER)
			_step = 6
		6:
			if _busy() or int(cfg.tickets) != 2:
				return _fail("Enter no fim não voltou à máquina")
			_press(KEY_X)
			_step = 7
		7:
			# 2 comuns: o ×10 usa o ticket ×10.
			if not _busy() or not bool(_ui.get("_ten_mode")) or int(cfg.tickets_ten) != 0 or int(cfg.tickets) != 2:
				return _fail("X não girou o x10 com o ticket x10 (%d, %d)" % [int(cfg.tickets), int(cfg.tickets_ten)])
			_click(Vector2(140, 705))
			_step = 8
		8:
			if not bool(_ui.get("_done")):
				return _fail("o clique não adiantou")
			_click(Vector2(140, 705))
			_step = 9
		9:
			if _busy():
				return _fail("o clique no fim não voltou")
			_press(KEY_ENTER)
			_step = 10
		10:
			# 3 tickets: 1 do x1, o ticket x10 e outro x1 (as conquistas do diário podem devolver tickets depois).
			if not _busy() or int(cfg.tickets) != 1 or int(cfg.tickets_ten) != 0:
				return _fail("não girou de novo ou gastou a mais (%d, %d)" % [int(cfg.tickets), int(cfg.tickets_ten)])
			# Esc no meio da cena: fecha a tela, recolhe a cena, o ticket continua gasto.
			_press(KEY_ESCAPE)
			_step = 11
		11:
			if _busy() or (_scene.get("_gacha") as Control).visible:
				return _fail("Esc no meio não fechou o gacha")
			print("GACHA_T5_OK")
			quit()
			return true
	return false
