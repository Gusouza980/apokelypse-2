extends SceneTree

## Vida da Pokédex (plano pokedex-dispositivo, T4): o aparelho sobe e aparece ao abrir; trocar de
## Pokémon acende a tela de cima para baixo, pisca as luzes e pulsa a lente (repetir o mesmo não
## acende de novo); [Z]/[C] trocam a geração com volta; Enter na linha já escolhida escolhe o parceiro
## e a ★ muda de linha. (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _dex: Node
var _step := 0
var _wait := 0
var _t0 := 0

func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)

func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true

func _power() -> float:
	return float((_dex.get("_screen_glass") as ShaderMaterial).get_shader_parameter("power"))

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	_dex._unhandled_input(e)

func _row(dex: int) -> Button:
	for r: Button in _dex.get("_pool"):
		if r.visible and int(r.get_meta("dex", -1)) == dex:
			return r
	return null

func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	match _step:
		0:
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
			var dev := _dex.get("_device") as Control
			if dev.modulate.a >= 1.0:
				return _fail("abrir sem animação")
			_t0 = Time.get_ticks_msec()
			_step = 1
		1:
			if Time.get_ticks_msec() - _t0 < 600:
				return false
			if (_dex.get("_device") as Control).modulate.a < 1.0 or _power() < 1.0:
				return _fail("abertura não terminou: alfa %s, tela %s" % [(_dex.get("_device") as Control).modulate.a, _power()])
			_dex.call("_select", 7)
			var body: Object = _dex.get("_left_body")
			if _power() >= 1.0 or float(body.get("lens_glow")) <= 0.0 or float((body.get("led_glow") as Array)[0]) <= 0.0:
				return _fail("trocar não acendeu: tela %s, lente %s" % [_power(), body.get("lens_glow")])
			_t0 = Time.get_ticks_msec()
			_step = 2
		2:
			if Time.get_ticks_msec() - _t0 < 600:
				return false
			if _power() < 1.0 or float(_dex.get("_left_body").get("lens_glow")) > 0.01:
				return _fail("o acender não terminou")
			_dex.call("_select", 7)
			if _power() < 1.0:
				return _fail("o mesmo Pokémon acendeu de novo")
			# [Z] volta de Todos para a última geração; [C] volta a Todos.
			_key(KEY_Z)
			if int(_dex.get("_gen")) != 9:
				return _fail("Z: geração %s (esperado 9)" % _dex.get("_gen"))
			_step = 3
			_wait = 0
		3:
			if _wait < 2:
				return false
			# O foco segue o selecionado da geração nova (linhas reaproveitadas).
			var f := root.gui_get_focus_owner()
			if f == null or int(f.get_meta("dex", -1)) != int(_dex.get("_sel")):
				return _fail("foco na linha %s, selecionado %s" % [f.get_meta("dex", -1) if f else "nenhuma", _dex.get("_sel")])
			_key(KEY_C)
			if int(_dex.get("_gen")) != 0:
				return _fail("C: geração %s (esperado 0)" % _dex.get("_gen"))
			# Enter na linha já escolhida (Squirtle) escolhe como parceiro; a ★ vai para a linha dele.
			# (Paldea não tem o Squirtle: a seleção foi para o primeiro de lá; escolhe-o de novo.)
			_dex.call("_select", 7)
			var row := _row(7)
			var enter := InputEventAction.new()
			enter.action = "ui_accept"
			enter.pressed = true
			_dex.call("_row_input", enter, row)
			if int(root.get_node("RunConfig").dex) != 7:
				return _fail("Enter não escolheu o parceiro (linha %s, sel %s, desligado %s, possui %s)" % [row, _dex.get("_sel"), (_dex.get("_pick") as Button).disabled, root.get_node("RunConfig").call("owns", 7)])
			# Entre as linhas à vista, só a do Squirtle tem a ★.
			for r: Button in _dex.get("_pool"):
				if not r.visible:
					continue
				var star := (r.get_node("Parceiro") as Label).text
				if (star == "★") != (int(r.get_meta("dex", -1)) == 7):
					return _fail("★ na linha errada: %s '%s'" % [r.get_meta("dex", -1), star])
			print("POKEDEX_LIFE_OK")
			quit()
			return true
	return false
