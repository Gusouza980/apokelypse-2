extends SceneTree

## Tiragem de 10 (plano gacha-maquina, T4): gasta os tickets e abre a cena da grade; adiantar leva ao
## fim com as dez casas reveladas (nome, selo, moldura), a melhor da tiragem por último (maior
## raridade, brilhante à frente) e o resumo com os novos e as moedas (iguais ao que o save ganhou);
## o contador só sobe no fim; Enter no fim volta à máquina e esconde a grade.
## (Com -s o SaveGame fica desligado: nada é gravado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0
var _t0 := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets = 20
	cfg.tickets_ten = 0
	root.get_node("Rng").gacha.seed = 31
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _slots() -> Array:
	return _ui.get("_slots")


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
			var coins0 := int(save.call("coins"))
			_ui.call("_spin", 10)
			if not bool(_ui.get("_busy")) or not bool(_ui.get("_ten_mode")) or int(cfg.tickets) != 10:
				return _fail("x10 não abriu a cena ou não gastou 10 tickets (%d)" % int(cfg.tickets))
			if (_ui.get("_coin_hdr") as Label).text != UiStyle.thousands(coins0):
				return _fail("o contador devia ficar em %d até o fim" % coins0)
			_t0 = Time.get_ticks_msec()
			_step = 1
		1:
			if Time.get_ticks_msec() - _t0 < 3000:
				return false
			# No meio: as cápsulas já caíram e abrem uma a uma (algumas já reveladas, a melhor não).
			var open_now := 0
			for slot: Dictionary in _slots():
				if (slot["mon"] as TextureRect).visible:
					open_now += 1
			if open_now < 1 or open_now > 9:
				return _fail("no meio da cena %d casas abertas" % open_now)
			_ui.call("_advance")
			if not bool(_ui.get("_done")):
				return _fail("adiantar não chegou ao fim")
			var items: Array = _ui.get("_items")
			var best := int(_ui.get("_best"))
			var best_score := -1
			for item: Dictionary in items:
				best_score = maxi(best_score, int(item["ball"]) * 2 + (1 if bool(item["shiny"]) else 0))
			var got: Dictionary = items[best]
			if int(got["ball"]) * 2 + (1 if bool(got["shiny"]) else 0) != best_score:
				return _fail("a melhor não é a de maior nota")
			var order: Array = _ui.get("_order")
			if int(order[order.size() - 1]) != best or order.size() != 10:
				return _fail("a melhor não abre por último")
			var fresh := 0
			var coins := 0
			var shinies := 0
			for i in 10:
				var slot: Dictionary = _slots()[i]
				var item: Dictionary = items[i]
				if not (slot["mon"] as TextureRect).visible or (slot["cap"] as TextureRect).visible or (slot["name"] as Label).text != str(item["name"]).to_upper() or (slot["tag"] as Label).text == "":
					return _fail("casa %d não terminou" % i)
				fresh += 1 if bool(item["fresh"]) else 0
				coins += int(item["refund"])
				shinies += 1 if bool(item["shiny"]) else 0
			var summary := (_ui.get("_summary_lbl") as Label).text
			if not summary.begins_with("%d " % fresh) or (coins > 0 or shinies == 0) and not summary.ends_with("+%d MOEDAS" % coins) or not (_ui.get("_summary_lbl") as Label).visible:
				return _fail("resumo '%s', esperado %d novos e %d moedas" % [summary, fresh, coins])
			if (_ui.get("_coin_hdr") as Label).text != UiStyle.thousands(int(save.call("coins"))):
				return _fail("contador final '%s'" % (_ui.get("_coin_hdr") as Label).text)
			if (_ui.get("_mon") as TextureRect).visible:
				return _fail("o Pokémon do centro devia ter saído")
			_ui.call("_advance")
			if bool(_ui.get("_busy")) or (_ui.get("_stage") as Control).visible or (_ui.get("_grid") as Control).visible:
				return _fail("Enter no fim não voltou à máquina")
			# Só repetidos: o resumo soma as moedas e o save sobe o mesmo tanto.
			cfg.owned = (load("res://scripts/gacha_roll.gd") as GDScript).call("banner", 1)
			var before := int(save.call("coins"))
			_ui.call("_spin", 10)
			_ui.call("_advance")
			var paid := 0
			for item: Dictionary in _ui.get("_items"):
				paid += int(item["refund"])
				if bool(item["fresh"]):
					return _fail("tudo era repetido")
			if paid <= 0 or int(save.call("coins")) != before + paid or not (_ui.get("_summary_lbl") as Label).text.begins_with("0 NOVOS"):
				return _fail("repetidos: pagou %d, save %d -> %d, '%s'" % [paid, before, int(save.call("coins")), (_ui.get("_summary_lbl") as Label).text])
			print("GACHA_T4_OK")
			quit()
			return true
	return false
