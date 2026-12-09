extends SceneTree

## Animação da tela de subida de nível (plano hud-subida-de-nivel, T4): a entrada termina opaca e com
## as cartas no tamanho certo; a escolha aplica na hora e a tela some depois da saída (OUT_TIME), sem
## aceitar entrada e sem bloquear o mouse; uma nova subida durante a saída reabre a tela.

var _scene: Node
var _ui: Node
var _run: Node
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
		{"kind": "stat", "id": "spd", "title": "Corrida", "desc": "+7% de velocidade."}])
	_t0 = Time.get_ticks_msec()

func _since() -> int:
	return Time.get_ticks_msec() - _t0

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	match _step:
		0:
			_ui = _scene.get_node("LevelUI")
			_run = _scene.get_node("RunDirector")
			_open()
			if float(_ui._root.modulate.a) >= 1.0:
				return _fail("entrada sem fade (alfa %s logo ao abrir)" % _ui._root.modulate.a)
			_step = 1
		1:
			if _since() < 700:
				return false
			if float(_ui._root.modulate.a) < 1.0 or (_ui._panels[0] as Control).scale != Vector2.ONE or float(_ui._slider.position.y) != 0.0:
				return _fail("entrada não terminou: alfa %s, escala %s" % [_ui._root.modulate.a, (_ui._panels[0] as Control).scale])
			if not (_ui._glow as Tween).is_valid():
				return _fail("sem brilho na carta em foco")
			_key(KEY_1)
			if bool(_ui.is_open()) or not bool(_ui.visible):
				return _fail("saída: aberta %s, visível %s (esperado fechada e ainda visível)" % [_ui.is_open(), _ui.visible])
			if (_ui._dim as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
				return _fail("a saída bloqueia o mouse")
			_key(KEY_2)
			if int((_scene.get_node("Charmander").get("stat_stacks") as Dictionary).get("spd", 0)) != 0:
				return _fail("aceitou escolha durante a saída")
			_t0 = Time.get_ticks_msec()
			_step = 2
		2:
			if _since() < 400:
				return false
			if bool(_ui.visible) or float(_ui._root.modulate.a) != 1.0:
				return _fail("não sumiu depois da saída (visível %s, alfa %s)" % [_ui.visible, _ui._root.modulate.a])
			# Nova subida no meio da saída: reabre e não some.
			_open()
			_step = 3
		3:
			if _since() < 700:
				return false
			_key(KEY_1)
			_open()
			_t0 = Time.get_ticks_msec()
			_step = 4
		4:
			if _since() < 400:
				return false
			if not bool(_ui.is_open()) or float(_ui._root.modulate.a) < 1.0:
				return _fail("reabrir durante a saída: aberta %s, alfa %s" % [_ui.is_open(), _ui._root.modulate.a])
			print("LEVEL_UI_T4_OK")
			quit()
			return true
	return false
