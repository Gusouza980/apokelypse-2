extends SceneTree

## Ficha do parceiro e "Seu bônus" da Tenda de Pesquisa (plano hud-melhorias, T4): nome, número, tipos e linha
## evolutiva do Pokémon mostrado; pontos e dica do teto; "Seu bônus" só com o que tem nível; ◀ ▶ e Z/C trocam
## entre os Pokémon que o jogador tem (com volta) e as fichas passam a mostrar e comprar as melhorias dele;
## abrir de novo volta ao parceiro; a aba Treinador mostra o bônus do treinador.
## (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _ui: Control
var _up: Node
var _save: Node
var _step := 0
var _wait := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 7, 1] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _t(name: String) -> String:
	return (_ui.get(name) as Label).text


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	_ui._unhandled_input(e)


func _bonus(slots: String) -> Array[String]:
	var out: Array[String] = []
	for slot: Dictionary in _ui.get(slots):
		if (slot["amount"] as Label).visible:
			out.append("%s %s" % [(slot["amount"] as Label).text, (slot["label"] as Label).text])
	return out


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	_wait = 0
	match _step:
		0:
			_up = root.get_node("Upgrades")
			_save = root.get_node("SaveGame")
			var data: Dictionary = _save.call("data")
			data["coins"] = 5000
			data["pupg"] = {"4": {"hp": 3, "atk": 5, "cd": 8, "infestn": 2, "infestpct": 4, "multihit": 1}}
			data["tupg"] = {"coins": 2}
			data["pdiff"] = {"4": 0}
			_scene.call("open_upgrades")
			_ui = _scene.get("_upgrades")
			_step = 1
		1:
			# O parceiro: nome, número, um tipo, linha evolutiva, pontos e dica do teto.
			var chips: Array = _ui.get("_type_chips")
			if _t("_mon_name") != "CHARMANDER" or _t("_mon_no") != "Nº 004" or (chips[0] as Label).text != "FOGO" or (chips[1] as Label).visible:
				return _fail("ficha: %s %s %s" % [_t("_mon_name"), _t("_mon_no"), (chips[0] as Label).text])
			if _t("_evo") != "Charmander > Charmeleon > Charizard":
				return _fail("linha evolutiva: '%s'" % _t("_evo"))
			if _t("_points_lbl") != "PONTOS  23 / 70" or _t("_hint") != "Vença o Normal com esta linha para subir o teto a 85.":
				return _fail("pontos: '%s' / '%s'" % [_t("_points_lbl"), _t("_hint")])
			var bonus := _bonus("_bonus_poke")
			if bonus != ["+24 VIDA", "+20% DANO", "-24% RECARGA", "+2 ENXAME", "+40% ELO", "+1 MULTIGOLPE"] or (_ui.get("_bonus_empty") as Label).visible:
				return _fail("seu bônus: %s" % str(bonus))
			if not (_ui.get("_sprite") as Node2D).visible:
				return _fail("sprite do parceiro escondido")
			# ▶ vai para o próximo que o jogador tem (por número: 1, 4, 7).
			(_ui.get("_next") as Button).pressed.emit()
			if _t("_mon_name") != "SQUIRTLE" or _t("_points_lbl") != "PONTOS  0 / 60" or _t("_hint") != "Vença o Fácil com esta linha para subir o teto a 70.":
				return _fail("▶ para o Squirtle: '%s' '%s' '%s'" % [_t("_mon_name"), _t("_points_lbl"), _t("_hint")])
			if (_ui.get("_bonus_empty") as Label).visible == false or not _bonus("_bonus_poke").is_empty():
				return _fail("o Squirtle não tem bônus ainda")
			# As fichas passam a ser as dele, e comprar vale para a linha dele (não para o Charmander).
			var nodes: Dictionary = _ui.get("_nodes")
			if ((nodes["poke/hp"] as Dictionary)["lvl"] as Label).text != "NÍVEL 0 / 10":
				return _fail("a ficha de Vitalidade ainda mostra o Charmander")
			((nodes["poke/hp"] as Dictionary)["button"] as Button).pressed.emit()
			if int(_up.call("level", "poke", "hp", 7)) != 1 or int(_up.call("level", "poke", "hp", 4)) != 3 or _t("_points_lbl") != "PONTOS  1 / 60":
				return _fail("a compra do Squirtle: nível %d, Charmander %d" % [int(_up.call("level", "poke", "hp", 7)), int(_up.call("level", "poke", "hp", 4))])
			if _bonus("_bonus_poke") != ["+8 VIDA"]:
				return _fail("bônus do Squirtle: %s" % str(_bonus("_bonus_poke")))
			# Z/C trocam também, com volta: ▶ do Squirtle (7) vai ao Bulbasaur (1), com dois tipos.
			_key(KEY_C)
			var chips2: Array = _ui.get("_type_chips")
			if _t("_mon_name") != "BULBASAUR" or not (chips2[1] as Label).visible or (chips2[0] as Label).text != "PLANTA":
				return _fail("C: %s %s" % [_t("_mon_name"), (chips2[0] as Label).text])
			_key(KEY_Z)
			_key(KEY_Z)
			if _t("_mon_name") != "CHARMANDER":
				return _fail("Z Z não voltou ao Charmander: %s" % _t("_mon_name"))
			# Treinador: o bônus dele e a ficha do parceiro some.
			_key(KEY_E)
			var tb := _bonus("_bonus_trainer")
			if tb != ["+16% MOEDAS"] or (_ui.get("_stage_box") as Control).visible or not (_ui.get("_bonus_trainer") as Array)[0]["amount"].visible:
				return _fail("bônus do treinador: %s" % str(tb))
			# Fechar e abrir de novo volta ao parceiro.
			_key(KEY_Q)
			_key(KEY_C)
			_scene.call("back_to_title")
			_scene.call("open_upgrades")
			_step = 2
		2:
			if _t("_mon_name") != "CHARMANDER":
				return _fail("abrir de novo devia voltar ao parceiro: %s" % _t("_mon_name"))
			print("UPGRADES_UI_T4_OK")
			quit()
			return true
	return false
