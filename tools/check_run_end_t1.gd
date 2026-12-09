extends SceneTree

## Tela de fim de run (plano hud-fim-de-run, T1): vitória e derrota com textos, números e recompensas
## do payout; proteção de 0,8 s; setas trocam o botão; Enter escolhe o botão em foco, Esc o
## acampamento; "Jogar de novo" recarrega a clareira com o mesmo RunConfig, sem pausa.

class Stub extends Node:
	var calls: Array = []
	var bosses := 3
	# Lidos pelo HUD do grupo "run" a cada quadro.
	var time := 0.0
	var level := 1
	var kills := 0
	var state := "over"
	var won := true
	var xp := 0.0
	var xp_next := 10
	var pending_levels := 0
	func play_again(same := false) -> void:
		calls.append(same)

var _scene: Node
var _end: Node
var _stub: Stub
var _step := 0
var _frames := 0
var _t0 := 0
var _children := 0

func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)
	root.get_node("RunConfig").dex = 7
	root.get_node("RunConfig").mode = "normal"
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
	_end._unhandled_input(e)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	match _step:
		0:
			_end = _scene.get_node("RunEnd")
			# Um diretor de mentira no grupo "run", para ver as escolhas sem trocar de cena.
			_scene.get_node("RunDirector").remove_from_group("run")
			_stub = Stub.new()
			_stub.add_to_group("run")
			root.add_child(_stub)
			_end.show_result(true, "15:00", 27, 3104, {"coins": 412, "parts": {"time": 120, "kills": 152, "bosses": 140, "start": 0},
				"record": true, "ticket": 1, "total_coins": 1662, "cap": 70})
			if str(_end._title.text) != "Vitória!" or not str(_end._kicker.text).begins_with("Normal"):
				return _fail("cabeçalho: %s / %s" % [_end._title.text, _end._kicker.text])
			var shown: Array = []
			for v: Label in _end._stat_values:
				shown.append(v.text)
			if shown != ["15:00", "27", "3.104", "3"]:
				return _fail("números: %s" % str(shown))
			var reward := str(_end.reward_text())
			for want in ["+412 moedas (total 1662)", "Novo recorde de tempo", "+1 ticket", "Teto de melhorias da linha: 70"]:
				if not reward.contains(want):
					return _fail("recompensas sem '%s': %s" % [want, reward])
			if str(_end._parts.text) != "tempo 120 · derrotados 152 · chefes 140":
				return _fail("parcelas: %s" % _end._parts.text)
			# Proteção: logo ao abrir, Enter não escolhe.
			_action("ui_accept")
			if not _stub.calls.is_empty():
				return _fail("escolheu dentro da proteção")
			_action("ui_right")
			if int(_end._focus) != 1:
				return _fail("seta não trocou o botão")
			_action("ui_left")
			_t0 = Time.get_ticks_msec()
			_step = 1
		1:
			if Time.get_ticks_msec() - _t0 < 900:
				return false
			_action("ui_accept")
			_action("ui_cancel")
			if _stub.calls != [true, false]:
				return _fail("Enter/Esc: %s (esperado [true, false])" % str(_stub.calls))
			# Derrota: título e cor própria, sem teto nem recorde.
			_end.show_result(false, "6:42", 14, 812, {"coins": 37, "parts": {"time": 20, "kills": 16, "bosses": 0, "start": 0},
				"record": false, "ticket": 0, "total_coins": 1250})
			if str(_end._title.text) != "Você caiu" or not str(_end._kicker.text).contains("caiu aos 6:42"):
				return _fail("derrota: %s / %s" % [_end._title.text, _end._kicker.text])
			if (_end._bar as ColorRect).color != Color("ff7a6b") or str(_end.reward_text()) != "+37 moedas (total 1250)":
				return _fail("derrota: cor %s, recompensas %s" % [(_end._bar as ColorRect).color, _end.reward_text()])
			# Jogar de novo de verdade: recarrega a clareira com o mesmo RunConfig, sem pausa.
			_stub.remove_from_group("run")
			_scene.get_node("RunDirector").add_to_group("run")
			_children = root.get_child_count()
			paused = true
			_scene.get_node("RunDirector").play_again(true)
			_step = 2
			_frames = 0
		2:
			# O RunLoader (tela de loading) segura a árvore pausada até a partida estar pronta.
			if _frames < 4 or (root.has_node("RunLoader") and _frames < 600):
				return false
			var cs := current_scene
			if cs == null or cs.scene_file_path != "res://scenes/slice_clearing.tscn" or paused:
				return _fail("jogar de novo: cena %s, pausado %s" % [cs.scene_file_path if cs else "nenhuma", paused])
			if int(root.get_node("RunConfig").dex) != 7 or str(root.get_node("RunConfig").mode) != "normal":
				return _fail("RunConfig mudou")
			print("RUN_END_T1_OK")
			quit()
			return true
	return false
