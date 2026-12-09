extends SceneTree

## Cartão de IVs no ×1 (plano ivs-e-bolas-do-gacha, T4): Pokémon novo mostra os seis valores e a nota
## sem escolha; repetido mostra a comparação (SEU > NOVO, diferença, total, veredito) e dois botões com o
## foco no melhor; ficar com o novo troca o IV e grava no RunConfig; manter o meu e sair sem escolher
## não mudam nada; o cartão só responde uma vez. (Com -s o SaveGame fica desligado.)

var _scene: Node
var _ui: Control
var _step := 0
var _wait := 0


func _initialize() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets = 20
	root.get_node("Rng").gacha.seed = 3
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)


func _fail(msg: String) -> bool:
	push_error(msg)
	quit(1)
	return true


func _card() -> IvCard:
	return _ui.get("_iv_card")


func _text(name: String) -> String:
	return (_card().get(name) as Label).text


func _play(item: Dictionary) -> void:
	_ui.set("_busy", true)
	_ui.call("_play_single", item)
	_ui.call("_advance")


func _item(ball: int, fresh: bool, iv: Array, ref: Array) -> Dictionary:
	return {"dex": 7, "name": "Squirtle", "ball": ball, "shiny": false, "fresh": fresh, "refund": 0,
		"iv": PackedInt32Array(iv), "ref": PackedInt32Array(ref)}


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 3:
		return false
	var cfg: Node = root.get_node("RunConfig")
	match _step:
		0:
			_scene.call("open_gacha")
			_ui = _scene.get("_gacha")
			# Pokémon novo: valores e nota, sem botões nem escolha.
			_play(_item(1, true, [31, 0, 15, 8, 22, 30], []))
			var card := _card()
			if not card.visible or card.decision_pending() or _text("_title") != "IVS DO NOVO" or _text("_pct") != "%d%%" % Ivs.pct(PackedInt32Array([31, 0, 15, 8, 22, 30])):
				return _fail("novo: '%s' '%s'" % [_text("_title"), _text("_pct")])
			if (card.get("_keep_new") as Button).visible or str((card.get("_val_lbls") as Array)[0].text) != "31" or str((card.get("_val_lbls") as Array)[5].text) != "30":
				return _fail("novo: valores ou botões")
			if float(card.progress) < 1.0:
				return _fail("as barras não terminaram de encher")
			_ui.call("_advance")
			# Repetido melhor: foco no "FICAR COM O NOVO", veredito verde, diferenças por atributo.
			_play(_item(2, false, [20, 18, 16, 14, 12, 10], [10, 18, 20, 14, 5, 1]))
			card = _card()
			if not card.decision_pending() or _text("_title") != "COMPARAR IVS":
				return _fail("repetido sem escolha pendente")
			var deltas: Array = card.get("_delta_lbls")
			if (deltas[0] as Label).text != "+10" or (deltas[1] as Label).text != "=" or (deltas[2] as Label).text != "-4":
				return _fail("diferenças: %s %s %s" % [(deltas[0] as Label).text, (deltas[1] as Label).text, (deltas[2] as Label).text])
			if not _text("_verdict").begins_with("MELHOR +") or _text("_total_lbl") != "%d%% > %d%%" % [Ivs.pct(PackedInt32Array([10, 18, 20, 14, 5, 1])), Ivs.pct(PackedInt32Array([20, 18, 16, 14, 12, 10]))]:
				return _fail("veredito '%s', total '%s'" % [_text("_verdict"), _text("_total_lbl")])
			if root.gui_get_focus_owner() != card.get("_keep_new"):
				return _fail("o foco devia estar em FICAR COM O NOVO")
			cfg.owned = [4, 7] as Array[int]
			cfg.ivs[7] = PackedInt32Array([10, 18, 20, 14, 5, 1])
			(card.get("_keep_new") as Button).pressed.emit()
			if Array(cfg.call("iv_of", 7)) != [20, 18, 16, 14, 12, 10]:
				return _fail("ficar com o novo não trocou o IV: %s" % str(cfg.call("iv_of", 7)))
			if not (card.get("_keep_new") as Button).disabled or (card.get("_keep_new") as Button).text != "CONSERVADO":
				return _fail("o cartão não mostrou a escolha")
			(card.get("_keep_old") as Button).pressed.emit()
			if Array(cfg.call("iv_of", 7)) != [20, 18, 16, 14, 12, 10]:
				return _fail("o cartão respondeu duas vezes")
			_ui.call("_advance")
			# Repetido pior: foco em "MANTER O MEU"; manter não muda o IV.
			cfg.ivs[7] = PackedInt32Array([25, 25, 25, 25, 25, 25])
			_play(_item(0, false, [5, 6, 7, 8, 9, 10], [25, 25, 25, 25, 25, 25]))
			card = _card()
			if not _text("_verdict").begins_with("PIOR -") or root.gui_get_focus_owner() != card.get("_keep_old"):
				return _fail("pior: '%s'" % _text("_verdict"))
			(card.get("_keep_old") as Button).pressed.emit()
			if Array(cfg.call("iv_of", 7)) != [25, 25, 25, 25, 25, 25]:
				return _fail("manter o meu trocou o IV")
			_ui.call("_advance")
			# Igual: veredito neutro e foco em manter; sair sem escolher mantém o seu.
			_play(_item(1, false, [25, 25, 25, 25, 25, 25], [25, 25, 25, 25, 25, 25]))
			card = _card()
			if _text("_verdict") != "IGUAL" or root.gui_get_focus_owner() != card.get("_keep_old"):
				return _fail("igual: '%s'" % _text("_verdict"))
			_play(_item(3, false, [31, 31, 31, 31, 31, 31], [25, 25, 25, 25, 25, 25]))
			if Array(cfg.call("iv_of", 7)) != [25, 25, 25, 25, 25, 25]:
				return _fail("sair sem escolher trocou o IV")
			_ui.call("_advance")
			# Fluxo real pelo Roll: repetido de verdade com a seed, o cartão traz o IV do sorteio.
			cfg.owned = (load("res://scripts/gacha_roll.gd") as GDScript).call("banner", 1)
			for d in cfg.owned:
				cfg.ivs[d] = PackedInt32Array([14, 14, 14, 14, 14, 14])
			_ui.call("_spin", 1)
			_ui.call("_advance")
			var item: Dictionary = _ui.get("_iv_item")
			if not _card().decision_pending() or Array(item["ref"]) != [14, 14, 14, 14, 14, 14]:
				return _fail("tiragem real: sem comparação")
			(_card().get("_keep_new") as Button).pressed.emit()
			if Array(cfg.call("iv_of", int(item["dex"]))) != Array(item["iv"]) or not bool(item["kept"]):
				return _fail("tiragem real: conservar não gravou o IV do sorteio")
			print("GACHA_IV_T4_OK")
			quit()
			return true
	return false
