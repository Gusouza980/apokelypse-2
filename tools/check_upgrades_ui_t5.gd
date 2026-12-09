extends SceneTree

## Comprar com vida na Tenda de Pesquisa (plano hud-melhorias, T5): a marca nova acende (clarão que apaga), o
## saldo desce contando até o valor certo, o preço dá um pulinho e volta ao lugar, saem faíscas (mais no
## último nível), o bônus pisca, o carimbo MÁXIMO bate e some no último nível, e uma compra que não dá
## balança a ficha e devolve ela ao lugar. A mensagem da barra de baixo diz o que aconteceu.
## (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _ui: Control
var _up: Node
var _save: Node
var _step := 0
var _wait := 0
var _t0 := 0
var _before := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _n(key: String) -> Dictionary:
	return (_ui.get("_nodes") as Dictionary)[key]


func _ms() -> int:
	return Time.get_ticks_msec() - _t0


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	_wait = 0
	match _step:
		0:
			_up = root.get_node("Upgrades")
			_save = root.get_node("SaveGame")
			var data: Dictionary = _save.call("data")
			data["coins"] = 5000
			data["pupg"] = {"4": {"hp": 3, "cd": 7}}
			data["tupg"] = {}
			data["pdiff"] = {}
			_scene.call("open_upgrades")
			_ui = _scene.get("_upgrades")
			_step = 1
		1:
			# Comprar a Vitalidade (nível 4): tudo começa na hora.
			_before = int(_save.call("coins"))
			(_n("poke/hp")["button"] as Button).pressed.emit()
			var marks := _n("poke/hp")["marks"] as Control
			if int(marks.get_meta("flash_i", -1)) != 3:
				return _fail("a marca nova devia ser a 4ª (índice 3): %s" % str(marks.get_meta("flash_i", -1)))
			var sparks := _ui.get("_sparks") as CPUParticles2D
			if not sparks.emitting or sparks.amount != 14 or (_ui.get("_stamp") as Control).visible:
				return _fail("faíscas %s/%d ou carimbo à toa" % [sparks.emitting, sparks.amount])
			if (_ui.get("_purse") as Label).text != UiStyle.thousands(_before):
				return _fail("o saldo devia começar no valor de antes: %s" % (_ui.get("_purse") as Label).text)
			_t0 = Time.get_ticks_msec()
			_step = 2
		2:
			# Um pouco depois: o clarão está acendendo e o bônus piscando.
			if _ms() < 120:
				return false
			var marks := _n("poke/hp")["marks"] as Control
			if float(marks.get_meta("flash", 0.0)) <= 0.0:
				return _fail("a marca nova devia estar piscando")
			var pulsing := false
			for slot: Dictionary in _ui.get("_bonus_poke"):
				if slot.get("id", "") == "hp" and (slot["amount"] as Label).modulate.r > 1.01:
					pulsing = true
			if not pulsing:
				return _fail("o bônus da Vitalidade devia piscar")
			if (_ui.get("_note") as Label).text != "VITALIDADE  NÍVEL 4: +32 DE VIDA":
				return _fail("mensagem: '%s'" % (_ui.get("_note") as Label).text)
			_step = 3
		3:
			if _ms() < 900:
				return false
			var price := int(_up.call("cost", "poke", "hp", 3))
			if (_ui.get("_purse") as Label).text != UiStyle.thousands(_before - price):
				return _fail("o saldo devia chegar a %d: %s" % [_before - price, (_ui.get("_purse") as Label).text])
			var n := _n("poke/hp")
			var card := n["card"] as Control
			if (n["seal"] as Control).position.y != float((n["seal"] as Control).get_meta("home_y")) or card.position != card.get_meta("home") or float((n["marks"] as Control).get_meta("flash")) != 0.0:
				return _fail("a ficha devia ter voltado ao lugar: selo %s, ficha %s" % [(n["seal"] as Control).position.y, card.position])
			# Comprar o último nível (Reflexos 7 para 8): faíscas maiores e o carimbo MÁXIMO.
			(_n("poke/cd")["button"] as Button).pressed.emit()
			if not (_ui.get("_stamp") as Control).visible or (_ui.get("_sparks") as CPUParticles2D).amount != 36:
				return _fail("no último nível: carimbo e faíscas maiores")
			if (_n("poke/cd")["seal_text"] as Label).text != "MÁXIMO":
				return _fail("o selo devia virar MÁXIMO")
			_t0 = Time.get_ticks_msec()
			_step = 4
		4:
			if _ms() < 250:
				return false
			var stamp := _ui.get("_stamp") as Control
			if not stamp.visible or stamp.scale.x > 1.05 or stamp.modulate.a < 0.9:
				return _fail("o carimbo devia ter batido: escala %s, alfa %s" % [stamp.scale.x, stamp.modulate.a])
			_step = 5
		5:
			if _ms() < 1800:
				return false
			if (_ui.get("_stamp") as Control).visible:
				return _fail("o carimbo devia ter sumido")
			# Sem moedas: a ficha balança e volta ao lugar, o aviso diz quanto falta.
			var data: Dictionary = _save.call("data")
			data["coins"] = 5
			_ui.call("refresh")
			var key := "poke/atk"
			var card := _n(key)["card"] as Control
			(_n(key)["button"] as Button).pressed.emit()
			var shaking: Tween = (_ui.get("_tweens") as Dictionary).get("%s|balanco" % key)
			if shaking == null or not shaking.is_valid():
				return _fail("a ficha devia estar balançando")
			var cost := int(_up.call("cost", "poke", "atk", 0))
			if (_ui.get("_note") as Label).text != "Faltam %d moedas." % (cost - 5):
				return _fail("aviso: '%s'" % (_ui.get("_note") as Label).text)
			_t0 = Time.get_ticks_msec()
			_step = 6
		6:
			if _ms() < 500:
				return false
			var card := _n("poke/atk")["card"] as Control
			if card.position != card.get_meta("home"):
				return _fail("a ficha devia voltar ao lugar depois de balançar: %s" % str(card.position))
			print("UPGRADES_UI_T5_OK")
			quit()
			return true
	return false
