extends SceneTree

## Raridade das cartas na interface (plano 2026-12-08-raridade-das-cartas, R4): textos multiplicados (CardRarity.stat_desc
## e tier_text, com 1 casa e vírgula), o selo "Nome ×1,1" de cada raridade nas cartas (e nenhum selo sem `show_tier`), o
## halo (Incomum a Lendário) e o brilho do Lendário, a linha da carta com os números já multiplicados, o bloco da ficha
## ("Raridade: … ×X", sem → com raridade), a coluna inteira dentro da tela, a raridade na pausa (golpes e melhorias) e no
## dock, e a Sorte de raridade na Tenda (ícone próprio, "AGORA +N" e "+N SORTE" no Seu bônus).
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_rarity_ui_r4.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false
var _cr: GDScript


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if _scene == null:
		root.get_node("SaveGame").call("use_memory_defaults")
		_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
		root.add_child(_scene)
	elif not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _run() -> void:
	for k in 5:
		await physics_frame
	_cr = load("res://scripts/card_rarity.gd")
	_texts()
	var player: Node = _scene.get_node("Charmander")
	player.set("dev_god", true)
	player.call("_apply_species")
	var run: Node = _scene.get_node("RunDirector")
	run.set("state", "stress")
	var bag: Node = player.get_node("MoveBag")
	(bag.get("moves") as Array).clear()
	bag.call("try_add", "ember", 4)
	bag.call("level_up", "ember") # Nv 2: o próximo passo é "+45% de dano"
	var ui: Node = _scene.get_node("LevelUI")
	await _cards(ui)
	await _sheet(ui)
	ui.call("close_cards", true)
	await _frames(3)
	await _pause_and_dock(run, player, bag)
	await _tent()
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("RARITY_UI_R4_OK")
		quit(0)
	_done = true


# ---------------------------------------------------------------- textos

func _texts() -> void:
	var stat_cases := [
		["atk", "+10% de dano em todos os golpes.", 1.4, "+14% de dano em todos os golpes."],
		["atk", "+10% de dano", 1.4, "+14% de dano"],
		["cd", "-8% de recarga", 1.2, "-9,6% de recarga"],
		["rgn", "+0,9 de vida por segundo.", 1.3, "+1,2 de vida por segundo."],
		["hp", "+20 de vida máxima", 1.1, "+22 de vida máxima"],
		["heal", "Recupera 45% da vida agora.", 1.4, "Recupera 63% da vida agora."],
		["atk", "+10% de dano", 1.0, "+10% de dano"],
		# Melhorias sem raridade (contagens) voltam como vieram.
		["syn_dash", "Suas investidas batem 20% mais", 1.4, "Suas investidas batem 20% mais"],
		["shots", "+1 projétil nos golpes que disparam.", 1.4, "+1 projétil nos golpes que disparam."],
	]
	for c: Array in stat_cases:
		var got := str(_cr.call("stat_desc", c[0], c[1], c[2]))
		_check(got == str(c[3]), "stat_desc(%s, %s, %s) = '%s' (esperado '%s')" % [c[0], c[1], c[2], got, c[3]])
	var step_cases := [
		["+45% de dano", 1.4, "+63% de dano"], ["×1,8", 1.4, "×2,1"], ["-10% de recarga", 1.4, "-14% de recarga"],
		["+1 projétil", 1.4, "+1 projétil"], ["-25% de recarga e +2 ondas", 1.3, "-32,5% de recarga e +2 ondas"],
		["+45% de dano", 1.0, "+45% de dano"],
	]
	for c: Array in step_cases:
		var got := str(_cr.call("tier_text", c[0], c[1]))
		_check(got == str(c[2]), "tier_text(%s, %s) = '%s' (esperado '%s')" % [c[0], c[1], got, c[2]])
	_check(str(_cr.call("mult_text", 0)) == "×1,0" and str(_cr.call("mult_text", 4)) == "×1,4", "mult_text")
	_check(str(_cr.call("label", 2)) == "Raro ×1,2", "label(2) = %s" % str(_cr.call("label", 2)))
	_check(str(_cr.call("first_amount", "-9,6% de recarga")) == "-9,6%", "first_amount")


# ---------------------------------------------------------------- cartas

func _card(kind: String, id: String, desc: String, tier: int, show := true) -> Dictionary:
	return {"kind": kind, "id": id, "title": id, "desc": desc, "slot": "move", "replace": false, "tier": tier, "show_tier": show}


func _cards(ui: Node) -> void:
	var names: Array = _rarity()["names"]
	# Uma carta por raridade (Comum a Lendário) e uma sem raridade, em duas ofertas.
	var first: Array = [
		_card("stat", "atk", "+10% de dano em todos os golpes.", 0),
		_card("stat", "cd", "-8% de recarga em todos os golpes.", 1),
		_card("new", "flamethrower", "Aprende este golpe.", 2),
	]
	ui.call("open_cards", 3, first)
	await _frames(20)
	_expect_card(ui, 0, 0, "+10% de dano em todos os golpes.")
	_expect_card(ui, 1, 1, "-8,8% de recarga em todos os golpes.")
	_expect_card(ui, 2, 2, "")
	var second: Array = [
		_card("stat", "atk", "+10% de dano em todos os golpes.", 3),
		_card("new", "flamethrower", "Aprende este golpe.", 4),
		_card("stat", "syn_dash", "Suas investidas batem 20% mais e recarregam 15% mais rápido.", 0, false),
	]
	ui.call("_present", second)
	await _frames(20)
	_expect_card(ui, 0, 3, "+13% de dano em todos os golpes.")
	_expect_card(ui, 1, 4, "")
	var none: Dictionary = ui.call("card_rarity", 2)
	_check(str(none["chip"]) == "" and not bool(none["halo"]) and not bool(none["legend"]), "carta sem raridade com selo/halo: %s" % str(none))
	_check(str(none["line"]).begins_with("Suas investidas batem 20%"), "carta sem raridade mudou o texto: %s" % str(none["line"]))
	# O brilho do Lendário roda com a árvore pausada (tween da tela, que processa sempre).
	paused = true
	var fx := (ui.get("_panels") as Array)[1].find_child("Brilho", true, false) as Control
	var streak := fx.get_node("Reflexo") as Control
	var x0 := streak.position.x
	await _frames(30)
	_check(not is_equal_approx(streak.position.x, x0), "o reflexo do Lendário não andou com o jogo pausado")
	paused = false
	# Modo veto: os halos somem (as bordas vermelhas mandam) e voltam ao cancelar.
	ui.set("_ban_mode", true)
	ui.call("_set_focus", 0)
	_check(not bool((ui.call("card_rarity", 1) as Dictionary)["halo"]), "halo no modo veto")
	ui.set("_ban_mode", false)
	ui.call("_set_focus", 0)
	_check(bool((ui.call("card_rarity", 1) as Dictionary)["halo"]), "o halo não voltou depois do veto")
	# Cartas de subir de nível e de evolução herdam a raridade; o texto do passo sai multiplicado.
	ui.call("_present", [{"kind": "up", "id": "ember", "title": "Brasa", "desc": "", "tier": 4, "show_tier": true}])
	await _frames(10)
	_expect_card(ui, 0, 4, "+63% de dano")
	if names.size() != 5:
		_check(false, "nomes das raridades: %s" % str(names))


## A carta `i` mostra o selo da raridade `tier` (o nome sempre; o "×" quando cabe), o halo de Incomum para cima, o brilho
## só no Lendário e, se `line` não for vazio, essa linha.
func _expect_card(ui: Node, i: int, tier: int, line: String) -> void:
	var got: Dictionary = ui.call("card_rarity", i)
	var name := str((_rarity()["names"] as Array)[tier])
	var full := str(_cr.call("label", tier))
	_check(str(got["chip"]) == full or str(got["chip"]) == name, "selo da carta %d: '%s' (esperado '%s')" % [i, got["chip"], full])
	_check(bool(got["halo"]) == (tier > 0), "halo da carta %d (raridade %d): %s" % [i, tier, got["halo"]])
	_check(bool(got["legend"]) == (tier == 4), "brilho da carta %d (raridade %d): %s" % [i, tier, got["legend"]])
	if line != "":
		_check(str(got["line"]) == line, "linha da carta %d: '%s' (esperado '%s')" % [i, got["line"], line])


# ---------------------------------------------------------------- ficha

func _sheet(ui: Node) -> void:
	# Golpe novo Lendário: bloco com o nome e ×1,4; nas linhas da direita, o número sem raridade » com raridade.
	ui.call("_present", [_card("new", "flamethrower", "Aprende este golpe.", 4), _card("stat", "atk", "+10% de dano em todos os golpes.", 3),
		_card("stat", "hp", "+20 de vida máxima, e recupera esses 20.", 0)])
	await _frames(10)
	ui.call("_set_focus", 0)
	await _frames(5)
	var tier_text := str((ui.call("sheet_texts") as Dictionary)["tier"])
	_check(tier_text.contains("Raridade: Lendário") and tier_text.contains("todos os números base e de melhoria ×1,4"), "bloco da ficha: '%s'" % tier_text)
	var base: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json")) as Dictionary)["flamethrower"]
	var rows: Array = ((ui.get("_views") as Array)[0] as Dictionary)["rows"]
	var dmg := {}
	for r: Dictionary in rows:
		if str(r["label"]) == "Dano base":
			dmg = r
	_check(not dmg.is_empty() and bool(dmg.get("rare", false)) and str(dmg["cur"]) == "%d" % roundi(float(base["dmg"]))
		and str(dmg["next"]) == "%d" % roundi(float(base["dmg"]) * 1.4), "dano base sem » com raridade: %s" % str(dmg))
	_on_screen(ui)
	# Melhoria de atributo Épica: "Efeito +10% → +13%".
	ui.call("_set_focus", 1)
	await _frames(5)
	tier_text = str((ui.call("sheet_texts") as Dictionary)["tier"])
	_check(tier_text.contains("Raridade: Épico") and tier_text.contains("Efeito +10% → +13%"), "bloco da melhoria Épica: '%s'" % tier_text)
	# Comum: sem bloco.
	ui.call("_set_focus", 2)
	await _frames(5)
	_check(str((ui.call("sheet_texts") as Dictionary)["tier"]) == "", "bloco de raridade numa carta Comum")
	# Subir de nível um golpe Lendário (Brasa Nv 2 → 3): sem → com raridade no bloco.
	ui.call("_present", [{"kind": "up", "id": "ember", "title": "Brasa", "desc": "", "tier": 4, "show_tier": true}])
	await _frames(10)
	tier_text = str((ui.call("sheet_texts") as Dictionary)["tier"])
	var ember: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json")) as Dictionary)["ember"]
	var plain := float(ember["dmg"]) * 1.45
	var tiered := float(ember["dmg"]) * 1.4 * (1.0 + 0.45 * 1.4)
	var want := "Dano base %d → %d" % [roundi(plain), roundi(tiered)]
	_check(tier_text.contains(want), "bloco da melhoria do golpe: '%s' (esperado '%s')" % [tier_text, want])
	_on_screen(ui)


## A coluna da tela de nível (faixa, cartas, ficha e rodapé) cabe inteira na tela.
func _on_screen(ui: Node) -> void:
	var screen := root.get_visible_rect()
	var sheet := (ui.get("_sheet_title") as Control)
	var panel := sheet.get_parent().get_parent().get_parent().get_parent() as Control
	_check(screen.encloses(panel.get_global_rect()), "a ficha sai da tela: %s" % str(panel.get_global_rect()))
	_check((ui.get("_title") as Control).get_global_rect().position.y >= 0.0, "a faixa sai da tela por cima")


# ---------------------------------------------------------------- pausa e dock

func _pause_and_dock(run: Node, player: Node, bag: Node) -> void:
	bag.call("try_add_buff", "work-up", 2)
	player.set("stat_stacks", {})
	player.set("stat_tiers", {})
	(player.get("stat_order") as Array).clear()
	for t in [4, 0, 1]:
		run.call("_give_stat", player, "atk", t)
	await _frames(5)
	var hud: Node = _scene.get_node("HUD")
	var dock: Node = hud.call("piece", "Dock")
	hud.call("_process", 0.016)
	var by_id := {}
	for slot: Dictionary in dock.call("slots"):
		by_id[str(slot["id"])] = slot
	_check(by_id.has("ember") and int(by_id["ember"]["tier"]) == 4, "raridade da Brasa no dock: %s" % str(by_id.get("ember")))
	_check(by_id.has("work-up") and int(by_id["work-up"]["tier"]) == 2, "raridade do potenciador no dock: %s" % str(by_id.get("work-up")))
	# A assinatura do dock muda com a raridade (o dock remonta sem criar nada por quadro).
	var sig := int(dock.get("_sig"))
	((bag.get("moves") as Array)[0] as Dictionary)["tier"] = 3
	hud.call("_process", 0.016)
	_check(int(dock.get("_sig")) != sig, "a assinatura do dock não inclui a raridade")
	((bag.get("moves") as Array)[0] as Dictionary)["tier"] = 4
	hud.call("_process", 0.016)
	var menu: Node = run.get_node("PauseMenu")
	run.call("set_paused", true)
	menu.call("open")
	await _frames(5)
	menu.call("select_tab", "moves")
	await _frames(5)
	var page := menu.get("_page") as Node
	var row := page.find_child("Golpe_ember", true, false)
	var chip := row.find_child("Raridade", true, false) as Label if row else null
	_check(chip != null and chip.text.strip_edges() == "Lendário ×1,4", "selo na lista de golpes da pausa: %s" % (chip.text if chip else "nenhum"))
	var buff_row := page.find_child("Golpe_work-up", true, false)
	var buff_chip := buff_row.find_child("Raridade", true, false) as Label if buff_row else null
	_check(buff_chip != null and buff_chip.text.strip_edges() == "Raro ×1,2", "selo do potenciador na pausa: %s" % (buff_chip.text if buff_chip else "nenhum"))
	var rare := page.find_child("RaridadeFicha", true, false) as RichTextLabel
	_check(rare != null and rare.get_parsed_text().contains("Lendário") and rare.get_parsed_text().contains("×1,4"), "ficha da pausa sem a raridade")
	menu.call("select_tab", "status")
	await _frames(5)
	page = menu.get("_page") as Node
	var dots := page.find_child("Raridades", true, false) as HBoxContainer
	_check(dots != null and dots.get_child_count() == 3, "pontos de raridade da Potência: %s" % (str(dots.get_child_count()) if dots else "nenhum"))
	if dots != null and dots.get_child_count() > 0:
		var first := (dots.get_child(0) as Control).get_theme_stylebox("panel") as StyleBoxFlat
		_check(first != null and first.bg_color == Color(str((_rarity()["color"] as Array)[4])), "o 1º ponto devia ser o Lendário")
	menu.call("close")
	run.call("set_paused", false)
	await _frames(3)


# ---------------------------------------------------------------- Tenda

func _tent() -> void:
	_scene.queue_free()
	await _frames(3)
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	data["coins"] = 50000
	data["tupg"] = {"luck": 2}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(5)
	title.call("open_upgrades")
	await _frames(10)
	var up_ui: Node = title.get("_upgrades")
	up_ui.call("show_kind", "trainer")
	await _frames(5)
	var nodes: Dictionary = up_ui.get("_nodes")
	_check(nodes.has("trainer/luck"), "a Tenda não tem a Sorte de raridade")
	if nodes.has("trainer/luck"):
		var n: Dictionary = nodes["trainer/luck"]
		_check((n["name"] as Label).text == "SORTE DE RARIDADE", "nome da Sorte: %s" % (n["name"] as Label).text)
		_check((n["now"] as Label).text == "AGORA    +2" and (n["next"] as Label).text == "PRÓXIMO  +3", "agora/próximo da Sorte: '%s' '%s'" % [(n["now"] as Label).text, (n["next"] as Label).text])
		_check((n["lvl"] as Label).text == "NÍVEL 2 / 5", "nível da Sorte: %s" % (n["lvl"] as Label).text)
		var unit := n["unit"] as Label
		var px := unit.get_theme_font_size("font_size")
		_check(UiStyle.regular.get_string_size(unit.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= unit.size.x, "o efeito da Sorte não cabe: %s" % unit.text)
	# Ícone próprio, diferente de todos os outros da Tenda.
	var mine := UiIcons.upgrade_icon("luck").get_image().get_data()
	for id: String in UiIcons.UPGRADE_ICON:
		if id != "luck" and UiIcons.upgrade_icon(id).get_image().get_data() == mine:
			_check(false, "o ícone da Sorte é igual ao de %s" % id)
	var bonus: Array[String] = []
	for slot: Dictionary in up_ui.get("_bonus_trainer"):
		if (slot["amount"] as Label).visible:
			bonus.append("%s %s" % [(slot["amount"] as Label).text, (slot["label"] as Label).text])
	_check(bonus == ["+2 SORTE"], "Seu bônus: %s" % str(bonus))
	# Os 22 lugares (melhorias-treinador; baus-e-mapa-do-tesouro; itens A4 e B5) do Seu bônus cabem na ficha lateral sem se sobrepor.
	var slots: Array = up_ui.get("_bonus_trainer")
	_check(slots.size() == 26, "lugares do Seu bônus do Treinador: %d" % slots.size())
	for i in range(1, slots.size()):
		var a := (slots[i - 1]["icon"] as Control).get_rect()
		var b := (slots[i]["icon"] as Control).get_rect()
		_check(not a.intersects(b), "ícones %d e %d do Seu bônus sobrepostos" % [i - 1, i])
	# Com o foco, a Sorte (última linha) fica à vista dentro do quadro que rola.
	((nodes["trainer/luck"] as Dictionary)["button"] as Button).grab_focus()
	await _frames(30)
	var view := (up_ui.get("_view") as Control).get_global_rect().grow(1.0)
	_check(view.encloses((nodes["trainer/luck"]["card"] as Control).get_global_rect()), "a ficha da Sorte não ficou à vista ao receber o foco")
	title.queue_free()
	await _frames(2)


## Seção `rarity` de balance.json (autoload Balance; pelo nó, porque este script compila antes dos autoloads).
func _rarity() -> Dictionary:
	return root.get_node("Balance").get("rarity")


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
