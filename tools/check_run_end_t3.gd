extends SceneTree

## Animação do fim de run (plano hud-fim-de-run, T3): a entrada começa transparente e com o título
## grande; termina opaca, com o título no tamanho, as moedas no valor final e os selos acesos. Vitória
## solta faíscas e não tira a cor; derrota tira a cor da cena (DESAT) e não solta faíscas.

var _scene: Node
var _end: Node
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

func _desat() -> float:
	return float((_end._desat.material as ShaderMaterial).get_shader_parameter("amount"))

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	match _step:
		0:
			_end = _scene.get_node("RunEnd")
			_end.show_result(true, "15:00", 27, 3104, {"coins": 412, "parts": {"time": 120}, "record": true, "ticket": 1, "total_coins": 1662})
			if float(_end._root.modulate.a) >= 1.0 or (_end._title as Control).scale.x <= 1.0:
				return _fail("entrada sem animação: alfa %s, título %s" % [_end._root.modulate.a, (_end._title as Control).scale])
			if not bool(_end._sparks.emitting) or bool(_end._desat.visible):
				return _fail("vitória: faíscas %s, sem cor %s" % [_end._sparks.emitting, _end._desat.visible])
			_t0 = Time.get_ticks_msec()
			_step = 1
		1:
			if Time.get_ticks_msec() - _t0 < 1800:
				return false
			if float(_end._root.modulate.a) != 1.0 or (_end._title as Control).scale != Vector2.ONE:
				return _fail("entrada não terminou: alfa %s, título %s" % [_end._root.modulate.a, (_end._title as Control).scale])
			if str(_end._coins.text) != "+412 moedas" or float(_end._badges.modulate.a) < 1.0:
				return _fail("moedas %s, selos %s" % [_end._coins.text, _end._badges.modulate.a])
			for panel: Control in _end._stat_panels:
				if panel.modulate.a < 1.0:
					return _fail("quadro de número apagado")
			_end.show_result(false, "6:42", 14, 812, {"coins": 37, "parts": {"time": 20}, "record": false, "ticket": 0, "total_coins": 1250})
			if not bool(_end._desat.visible):
				return _fail("derrota sem tirar a cor")
			_t0 = Time.get_ticks_msec()
			_step = 2
		2:
			if Time.get_ticks_msec() - _t0 < 1800:
				return false
			if absf(_desat() - 0.65) > 0.01 or str(_end._coins.text) != "+37 moedas":
				return _fail("derrota: sem cor %s (0,65), moedas %s" % [_desat(), _end._coins.text])
			print("RUN_END_T3_OK")
			quit()
			return true
	return false
