extends SceneTree

## Tela de subida de nível (plano hud-subida-de-nivel, T1): foco começa na carta do meio; setas e
## mouse mudam o foco; nos primeiros 0,6 s nem tecla nem Enter escolhem; depois, Enter escolhe a carta
## em foco e a tecla 1–3 a carta do número. Cartas conhecidas (atributos), para conferir o efeito.

var _scene: Node
var _ui: Node
var _run: Node
var _player: Node
var _step := 0
var _frames := 0
var _t0 := 0

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _action(name: String) -> void:
	var e := InputEventAction.new()
	e.action = name
	e.pressed = true
	_ui._unhandled_input(e)

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	_ui._unhandled_input(e)

func _open() -> void:
	_run.pending_levels = 1
	_run.request_level_up()
	_ui.open_cards(2, [
		{"kind": "stat", "id": "atk", "title": "Potência", "desc": "+10% de dano em todos os golpes."},
		{"kind": "stat", "id": "spd", "title": "Corrida", "desc": "+7% de velocidade."},
		{"kind": "stat", "id": "def", "title": "Couraça", "desc": "+6% de redução do dano recebido."}])

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	match _step:
		0:
			_ui = _scene.get_node("LevelUI")
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander")
			_open()
			if int(_ui.focused()) != 1:
				return _fail("foco inicial %s (esperado 1, o meio)" % _ui.focused())
			# Proteção: logo ao abrir, tecla e Enter não escolhem.
			_key(KEY_1)
			_action("ui_accept")
			if not bool(_ui.is_open()) or (_player.get("stat_stacks") as Dictionary).size() != 0:
				return _fail("escolheu dentro da proteção de 0,6 s")
			# Setas: direita vai a 2 e para; esquerda volta a 1.
			_action("ui_right")
			_action("ui_right")
			if int(_ui.focused()) != 2:
				return _fail("seta direita: foco %s" % _ui.focused())
			_action("ui_left")
			if int(_ui.focused()) != 1:
				return _fail("seta esquerda: foco %s" % _ui.focused())
			# Mouse por cima foca.
			_ui._hover(0)
			if int(_ui.focused()) != 0:
				return _fail("mouse: foco %s" % _ui.focused())
			_t0 = Time.get_ticks_msec()
			_step = 1
		1:
			if Time.get_ticks_msec() - _t0 < 700:
				return false
			# Depois da proteção, Enter escolhe a carta em foco (Potência).
			_action("ui_accept")
			var stacks: Dictionary = _player.get("stat_stacks")
			if bool(_ui.is_open()) or int(stacks.get("atk", 0)) != 1 or _run.state != "playing":
				return _fail("Enter não escolheu a carta em foco: %s, aberta %s" % [str(stacks), _ui.is_open()])
			# Tecla 3 escolhe a terceira (Couraça), mesmo com o foco em outra.
			_open()
			_t0 = Time.get_ticks_msec()
			_step = 2
		2:
			if Time.get_ticks_msec() - _t0 < 700:
				return false
			_key(KEY_3)
			var stacks: Dictionary = _player.get("stat_stacks")
			if bool(_ui.is_open()) or int(stacks.get("def", 0)) != 1:
				return _fail("tecla 3 não escolheu Couraça: %s" % str(stacks))
			print("LEVEL_UI_T1_OK")
			quit()
			return true
	return false
