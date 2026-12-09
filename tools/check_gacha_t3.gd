extends SceneTree

## Cena da cápsula (plano gacha-maquina, T3): girar gasta o ticket e abre a cena (a manivela gira, o
## contador de moedas só sobe no fim); adiantar leva ao fim com o Pokémon, a raridade e o selo NOVO!
## (novo) ou as moedas (repetido); Enter no fim volta à máquina; o brilhante tem o rótulo próprio;
## fechar a tela no meio recolhe a cena. (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0
var _t0 := 0
var _coins0 := 0
var _crank0 := 0.0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.tickets = 6
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _text(name: String) -> String:
	return (_ui.get(name) as Label).text


func _vis(name: String) -> bool:
	return (_ui.get(name) as CanvasItem).visible


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var cfg: Node = root.get_node("RunConfig")
	var save: Node = root.get_node("SaveGame")
	match _step:
		0:
			_scene.call("open_gacha")
			_ui = _scene.get("_gacha")
			# Tudo do banner já é seu: a tiragem é repetida e devolve moedas.
			cfg.owned = (load("res://scripts/gacha_roll.gd") as GDScript).call("banner", 1)
			_coins0 = int(save.call("coins"))
			_crank0 = float(_ui.get("_machine").get("crank_angle"))
			_ui.call("_spin", 1)
			if not bool(_ui.get("_busy")) or not (_ui.get("_stage") as Control).visible or int(cfg.tickets) != 5:
				return _fail("girar não abriu a cena ou não gastou o ticket")
			if _text("_coin_hdr") != UiStyle.thousands(_coins0) or int(save.call("coins")) <= _coins0:
				return _fail("o contador devia mostrar %d até o fim (cena: '%s', save: %d)" % [_coins0, _text("_coin_hdr"), int(save.call("coins"))])
			_t0 = Time.get_ticks_msec()
			_step = 1
		1:
			if Time.get_ticks_msec() - _t0 < 500:
				return false
			if is_equal_approx(float(_ui.get("_machine").get("crank_angle")), _crank0):
				return _fail("a manivela não girou")
			_ui.call("_advance")
			if not bool(_ui.get("_done")) or not _vis("_mon") or (_ui.get("_mon") as TextureRect).texture == null:
				return _fail("adiantar não levou ao fim com o Pokémon")
			if not _text("_ball_lbl").ends_with("!") or not _text("_coin_lbl").begins_with("REPETIDO  +") or _vis("_stamp"):
				return _fail("repetido: '%s' / '%s'" % [_text("_ball_lbl"), _text("_coin_lbl")])
			if _text("_coin_hdr") != UiStyle.thousands(int(save.call("coins"))):
				return _fail("contador final '%s'" % _text("_coin_hdr"))
			_ui.call("_advance")
			if bool(_ui.get("_busy")) or (_ui.get("_stage") as Control).visible:
				return _fail("Enter no fim não voltou à máquina")
			# Novo: selo NOVO! e sem moedas.
			cfg.owned = [4] as Array[int]
			_ui.call("_spin", 1)
			_ui.call("_advance")
			if not _vis("_stamp") or _vis("_coin_lbl"):
				return _fail("novo: selo %s, moedas %s" % [_vis("_stamp"), _vis("_coin_lbl")])
			_ui.call("_advance")
			# Brilhante: rótulo próprio e arco-íris.
			_ui.set("_busy", true)
			_ui.call("_play_single", {"dex": 6, "name": "Charizard", "ball": 3, "shiny": true, "fresh": true, "refund": 0, "iv": PackedInt32Array([1, 2, 3, 4, 5, 6]), "ref": PackedInt32Array()})
			_ui.call("_advance")
			if _text("_ball_lbl") != "BRILHANTE!" or not bool(_ui.get("_rainbow")) or not _text("_name_lbl").contains("MASTER BALL"):
				return _fail("brilhante: '%s' / '%s'" % [_text("_ball_lbl"), _text("_name_lbl")])
			_ui.call("_advance")
			# Fechar no meio: a cena é recolhida e a máquina volta a aceitar.
			_ui.call("_spin", 1)
			_scene.call("back_to_title")
			if bool(_ui.get("_busy")) or (_ui.get("_stage") as Control).visible:
				return _fail("fechar no meio não recolheu a cena")
			print("GACHA_T3_OK")
			quit()
			return true
	return false
