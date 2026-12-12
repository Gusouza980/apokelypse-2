extends SceneTree

## ACEITAR IVS MELHORES no resultado do ×10 (plano 2026-12-12-gacha-resultado-aceitar-todos): o botão só aparece com
## algum IV melhor pendente; [T] (ou o botão) troca de uma vez todo IV melhor que o atual pela mesma regra da escolha
## no cartão (duas cópias da mesma espécie: fica a maior); piores, iguais e novos não mudam; depois o botão some, o
## contador zera, as casas viram "IV ATUAL"/"=" e o foco não fica num botão escondido. Com o cartão aberto, [T] não faz
## nada. O fundo do resultado fica opaco. (Com -s o SaveGame fica desligado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets = 10
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _item(dex: int, ball: int, fresh: bool, iv: int) -> Dictionary:
	return {"dex": dex, "name": "Mon%d" % dex, "ball": ball, "shiny": false, "fresh": fresh, "refund": 0 if fresh else 12,
		"iv": PackedInt32Array([iv, iv, iv, iv, iv, iv]), "ref": PackedInt32Array()}


func _iv(n: int) -> Array:
	return [n, n, n, n, n, n]


func _slot(i: int) -> Dictionary:
	return (_ui.get("_slots") as Array)[i]


func _key_t() -> void:
	var ev := InputEventKey.new()
	ev.keycode = KEY_T
	ev.pressed = true
	_ui._unhandled_input(ev)


func _setup(cfg: Node) -> void:
	# Atuais: Squirtle 10, Bulbasaur 15, outros 14; o Charmander (4) é novo com IV 31.
	cfg.owned = [4, 7, 1, 2, 10, 11, 12, 13, 14] as Array[int]
	for d in cfg.owned:
		cfg.ivs[d] = PackedInt32Array([14, 14, 14, 14, 14, 14])
	cfg.ivs[7] = PackedInt32Array([10, 10, 10, 10, 10, 10])
	cfg.ivs[1] = PackedInt32Array([15, 15, 15, 15, 15, 15])
	cfg.ivs[4] = PackedInt32Array([31, 31, 31, 31, 31, 31])


func _items() -> Array:
	# Melhores: as duas cópias do Squirtle (20 e 25) e o 11 (17); piores: 1 e 13; iguais: 2, 12, 14; novo: 4.
	return [
		_item(7, 1, false, 25), _item(7, 2, false, 20), _item(1, 0, false, 5), _item(4, 3, true, 31),
		_item(2, 0, false, 14), _item(10, 0, false, 9), _item(11, 1, false, 17), _item(12, 2, false, 14),
		_item(13, 0, false, 3), _item(14, 1, false, 14)]


func _play(cfg: Node) -> void:
	_setup(cfg)
	_ui.set("_busy", true)
	_ui.call("_play_ten", _items())
	_ui.call("_advance")


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var cfg: Node = root.get_node("RunConfig")
	match _step:
		0:
			_scene.call("open_gacha")
			_ui = _scene.get("_gacha")
			_play(cfg)
			var accept := _ui.get("_accept") as Button
			var cont := _ui.get("_cont") as Button
			var iv_lbl := _ui.get("_iv_lbl") as Label
			var prompt := _ui.get("_prompt") as Label
			if not bool(_ui.get("_done")) or not cont.visible:
				return _fail("o ×10 não terminou ou sem Continuar")
			if not is_equal_approx((_ui.get("_veil") as ColorRect).color.a, 1.0):
				return _fail("o fundo do resultado devia ser opaco")
			if not accept.visible or accept.focus_mode != Control.FOCUS_ALL or iv_lbl.text != "3 COM IV MELHOR: ESCOLHA PARA COMPARAR":
				return _fail("com 3 pendentes: botão %s, '%s'" % [accept.visible, iv_lbl.text])
			if not prompt.text.contains("[T] ACEITAR IVS MELHORES"):
				return _fail("a linha de teclas devia mostrar [T]: '%s'" % prompt.text)
			if accept.position.x + accept.size.x > cont.position.x:
				return _fail("ACEITAR e CONTINUAR se sobrepõem")
			# Com o cartão aberto, [T] não aceita nada.
			(_slot(0)["btn"] as Button).pressed.emit()
			_key_t()
			if Array(cfg.call("iv_of", 7)) != _iv(10):
				return _fail("[T] com o cartão aberto trocou o IV")
			_ui.call("_close_compare")
			# Foco no botão e [T]: aceita tudo.
			accept.grab_focus()
			_key_t()
			if Array(cfg.call("iv_of", 7)) != _iv(25) or Array(cfg.call("iv_of", 11)) != _iv(17):
				return _fail("melhores não trocados: 7=%s 11=%s" % [cfg.call("iv_of", 7), cfg.call("iv_of", 11)])
			if Array(cfg.call("iv_of", 1)) != _iv(15) or Array(cfg.call("iv_of", 13)) != _iv(14) or Array(cfg.call("iv_of", 4)) != _iv(31) \
					or Array(cfg.call("iv_of", 2)) != _iv(14):
				return _fail("piores, iguais ou novo mudaram")
			var items: Array = _ui.get("_items")
			if not bool((items[0] as Dictionary).get("kept", false)) or not bool((items[6] as Dictionary).get("kept", false)) \
					or bool((items[2] as Dictionary).get("kept", false)):
				return _fail("marca 'kept' errada")
			if accept.visible or iv_lbl.text != "NENHUM REPETIDO TRAZ IV MELHOR" or prompt.text.contains("[T]"):
				return _fail("depois de aceitar: botão %s, '%s', '%s'" % [accept.visible, iv_lbl.text, prompt.text])
			if root.gui_get_focus_owner() != cont:
				return _fail("o foco devia ir para CONTINUAR")
			if (_slot(0)["tag2"] as Label).text != "IV ATUAL" or (_slot(0)["delta"] as Label).text != "=" \
					or (_slot(1)["delta"] as Label).text == "" or (_slot(1)["delta"] as Label).text.begins_with("+") \
					or (_slot(6)["tag2"] as Label).text != "IV ATUAL":
				return _fail("casas não repintadas: '%s' '%s' '%s'" % [(_slot(0)["tag2"] as Label).text, (_slot(0)["delta"] as Label).text, (_slot(1)["delta"] as Label).text])
			# CONTINUAR segue igual: volta à máquina.
			cont.pressed.emit()
			if bool(_ui.get("_busy")) or (_ui.get("_grid") as Control).visible:
				return _fail("Continuar não voltou à máquina")
			_step = 1
		1:
			# De novo, agora pelo botão (clique), com a cópia menor (20) aceita antes no cartão.
			_play(cfg)
			(_slot(1)["btn"] as Button).pressed.emit()
			((_ui.get("_iv_card") as IvCard).get("_keep_new") as Button).pressed.emit()
			_ui.call("_close_compare")
			if Array(cfg.call("iv_of", 7)) != _iv(20) or (_ui.get("_iv_lbl") as Label).text != "2 COM IV MELHOR: ESCOLHA PARA COMPARAR":
				return _fail("escolha individual não atualizou o contador: '%s'" % (_ui.get("_iv_lbl") as Label).text)
			(_ui.get("_accept") as Button).pressed.emit()
			if Array(cfg.call("iv_of", 7)) != _iv(25) or Array(cfg.call("iv_of", 11)) != _iv(17) or (_ui.get("_accept") as Button).visible:
				return _fail("o botão não aceitou os melhores")
			(_ui.get("_cont") as Button).pressed.emit()
			print("GACHA_ACCEPT_ALL_OK")
			quit()
			return true
	return false
