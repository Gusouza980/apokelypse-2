extends SceneTree

## Troca na subida de nível (plano hud-subida-de-nivel, T3): golpe novo com as vagas cheias abre
## "Soltar qual golpe?" com o que entra, barra vermelha e botão Voltar; a proteção vale de novo ao
## entrar na troca; [Esc] e Voltar voltam às cartas sem nova proteção e com o foco na carta da troca;
## soltar troca o golpe. O mesmo para atributo ("Soltar qual melhoria?").

const RED := Color("ff7a6b")

var _scene: Node
var _ui: Node
var _run: Node
var _player: Node
var _bag: Node
var _step := 0
var _frames := 0
var _t0 := 0

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 1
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

func _cancel() -> void:
	var e := InputEventAction.new()
	e.action = "ui_cancel"
	e.pressed = true
	_ui._unhandled_input(e)

func _waited() -> bool:
	return Time.get_ticks_msec() - _t0 >= 700

func _open_moves() -> void:
	_run.pending_levels = 1
	_run.request_level_up()
	_ui.open_cards(3, [
		{"kind": "stat", "id": "atk", "title": "Potência", "desc": "+10% de dano em todos os golpes."},
		{"kind": "new", "id": "leaf-storm", "title": "Tempestade de Folhas", "replace": true},
		{"kind": "stat", "id": "spd", "title": "Corrida", "desc": "+7% de velocidade."}])
	_t0 = Time.get_ticks_msec()

func _in_swap(what: String, incoming: String, n: int) -> String:
	if str(_ui._title.text) != what:
		return "título %s" % _ui._title.text
	if not str(_ui._incoming.text).contains(incoming) or not bool(_ui._incoming.visible):
		return "o que entra: %s" % _ui._incoming.text
	if not bool(_ui._back.visible) or (_ui._bar as ColorRect).color != RED:
		return "sem botão Voltar ou barra vermelha"
	var hint := str(_ui._hint.text)
	if not hint.contains("[%d]" % n) or hint.contains("[%d]" % (n + 1)):
		return "teclas no rodapé: %s" % hint
	if int(_ui.focused()) != 0:
		return "foco na troca %s" % _ui.focused()
	return ""

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	match _step:
		0:
			_ui = _scene.get_node("LevelUI")
			_run = _scene.get_node("RunDirector")
			_player = _scene.get_node("Charmander")
			_bag = _player.get_node("MoveBag")
			_bag.call("try_add", "razor-leaf")
			_open_moves()
			_step = 1
		1:
			if not _waited():
				return false
			_key(KEY_2)
			var err := _in_swap("Soltar qual golpe?", "Tempestade de Folhas", 2)
			if err != "":
				return _fail("troca de golpe: " + err)
			# Proteção de novo: soltar logo depois de entrar não vale.
			_key(KEY_1)
			if not bool(_bag.call("has", "vine-whip")):
				return _fail("soltou dentro da proteção da troca")
			# [Esc] volta às cartas, sem proteção e com o foco na carta da troca.
			_cancel()
			if not str(_ui._title.text).begins_with("Nível") or bool(_ui._back.visible) or int(_ui.focused()) != 1:
				return _fail("Esc não voltou certo: %s, foco %s" % [_ui._title.text, _ui.focused()])
			_key(KEY_2)
			if str(_ui._title.text) != "Soltar qual golpe?":
				return _fail("depois de voltar, a tecla 2 não reabriu a troca (proteção indevida)")
			# Botão Voltar faz o mesmo.
			_ui._back.pressed.emit()
			if not str(_ui._title.text).begins_with("Nível"):
				return _fail("botão Voltar não voltou")
			_key(KEY_2)
			_t0 = Time.get_ticks_msec()
			_step = 2
		2:
			if not _waited():
				return false
			_key(KEY_2)
			if bool(_ui.is_open()) or bool(_bag.call("has", "razor-leaf")) or not bool(_bag.call("has", "leaf-storm")):
				return _fail("soltar a Folha Navalha não trocou: aberta %s" % _ui.is_open())
			# Atributo: vagas de melhoria cheias.
			_player.stat_stacks = {"hp": 1, "atk": 1, "spd": 1}
			var order: Array[String] = ["hp", "atk", "spd"]
			_player.stat_order = order
			_player.rebuild_stats()
			_run.pending_levels = 1
			_run.request_level_up()
			_ui.open_cards(4, [{"kind": "stat", "id": "def", "title": "Couraça", "desc": "+6% de redução do dano recebido.", "replace": true}])
			_t0 = Time.get_ticks_msec()
			_step = 3
		3:
			if not _waited():
				return false
			_key(KEY_1)
			var err := _in_swap("Soltar qual melhoria?", "Couraça", 3)
			if err != "":
				return _fail("troca de atributo: " + err)
			_t0 = Time.get_ticks_msec()
			_step = 4
		4:
			if not _waited():
				return false
			_key(KEY_1)
			var stacks: Dictionary = _player.get("stat_stacks")
			if bool(_ui.is_open()) or stacks.has("hp") or int(stacks.get("def", 0)) != 1:
				return _fail("soltar Vigor não trocou: %s" % str(stacks))
			print("LEVEL_UI_T3_OK")
			quit()
			return true
	return false
