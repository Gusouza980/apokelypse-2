extends SceneTree

## Tela de Traits, Pokédex e gacha mostrando traits (plano 2026-12-09-traits). Uso:
## godot --headless --path . --script res://tools/check_trait_ui.gd
## Confere: a Coleção do acampamento tem a opção "Traits" com a contagem; a tela abre na linha do parceiro, lista as
## linhas (parceiro primeiro), mostra a coleção da mais rara para a mais comum, a vaga e a comparação; Enter num cartão
## equipa (e de novo tira), Del tira, [1..N] troca a vaga ativa; o save muda junto; com 3 vagas forçadas a tela desenha 3
## vagas e equipa em cada uma; nada sai de 1280×720 (vagas, cartões, comparação e nota dentro do painel); Esc volta.
## Pokédex: a ficha (tela principal) mostra a trait equipada na cor da raridade, a aba Dados tem o bloco Trait com o
## botão; [R] abre a tela de Traits na linha da ficha e Esc volta para a Pokédex; filtros e abas seguem funcionando.
## Gacha: o ×1 mostra a trait (nome, efeito, NOVA/JÁ TINHA) e o ×10 põe o selo na casa e conta as traits no resumo.

var _fail := ""
var _started := false
var _done := false


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.physical_keycode = code
	e.pressed = true
	root.push_input(e)
	var up := e.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)


func _inside(c: Control, area: Rect2, what: String) -> void:
	var r := c.get_global_rect()
	_check(area.grow(1.0).encloses(r), "%s fora: %s em %s" % [what, r, area])


func _run() -> void:
	await _frames(2)
	root.size = Vector2i(1280, 720)
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	var data: Dictionary = save.call("data")
	var cfg: Node = root.get_node("RunConfig")
	cfg.owned = [4, 1, 7] as Array[int]
	cfg.dex = 4
	for id in ["atk:2", "typeAtk:fire:4", "hp:0"]:
		Traits.grant(data, 4, id)
	Traits.equip(data, 4, 0, "")
	Traits.grant(data, 7, "crit:4")
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(6)
	var menu: Node = title.get("_menu")
	var opt := (menu.get("_panels") as Dictionary)["collection"].find_child("Traits", true, false) as Button
	_check(opt != null, "Coleção sem a opção Traits")
	_check((opt.find_child("ContagemTraits", true, false) as Label).text == "4", "contagem de traits: %s" % (opt.find_child("ContagemTraits", true, false) as Label).text)
	opt.pressed.emit()
	await _frames(4)
	var ui: Control = title.get("_traits")
	_check(ui.is_visible_in_tree() and str(title.get("_open_screen")) == "traits", "a tela de Traits não abriu")
	_check(int(ui.call("selected_root")) == 4, "devia abrir na linha do parceiro")
	var rows: Array = ui.call("list_rows")
	_check(rows.size() == 3 and (rows[0] as Button).name == "Linha_4" and (rows[1] as Button).name == "Linha_7", "ordem das linhas: %s" % [rows.map(func(b: Button) -> String: return b.name)])
	_check(ui.call("card_ids") == ["typeAtk:fire:4", "atk:2", "hp:0"], "cartões: %s" % [ui.call("card_ids")])
	# Enter num cartão equipa; de novo tira.
	var card := ui.call("card_button", "typeAtk:fire:4") as Button
	card.grab_focus()
	await _frames(2)
	_check(str((ui.call("detail_lines") as Array)[4]).contains("Emblema de Fogo"), "comparação sem a escolhida: %s" % (ui.call("detail_lines") as Array)[4])
	card.pressed.emit()
	await _frames(2)
	_check(Traits.equipped(data, 4) == ["typeAtk:fire:4"], "Enter não equipou: %s" % [Traits.equipped(data, 4)])
	_check(str((ui.call("detail_lines") as Array)[6]) == "0|typeAtk:fire:4", "vaga desenhada: %s" % (ui.call("detail_lines") as Array)[6])
	(ui.call("card_button", "typeAtk:fire:4") as Button).pressed.emit()
	await _frames(2)
	_check(Traits.equipped(data, 4) == [""], "Enter de novo devia tirar")
	(ui.call("card_button", "atk:2") as Button).pressed.emit()
	await _frames(2)
	_key(KEY_DELETE)
	await _frames(2)
	_check(Traits.equipped(data, 4) == [""], "Del não tirou")
	# Três vagas forçadas.
	Traits.slots_override = 3
	ui.call("open", 4)
	await _frames(2)
	_check(ui.find_child("Vagas", true, false).get_child_count() == 3, "3 vagas desenhadas")
	_key(KEY_3)
	await _frames(2)
	_check(int(ui.call("active_slot")) == 2, "[3] devia escolher a vaga 3")
	(ui.call("card_button", "hp:0") as Button).pressed.emit()
	await _frames(2)
	ui.call("set_slot", 0)
	(ui.call("card_button", "atk:2") as Button).pressed.emit()
	await _frames(2)
	_check(Traits.equipped(data, 4) == ["atk:2", "", "hp:0"], "3 vagas: %s" % [Traits.equipped(data, 4)])
	# Nada sai do palco.
	var stage := Rect2(Vector2.ZERO, Vector2(1280, 720))
	var detail := Rect2(ui.get_global_rect().position + Vector2(336, 84), Vector2(696, 616))
	for b: Button in [ui.call("slot_button", 0), ui.call("slot_button", 2)]:
		_inside(b, detail, "vaga")
	for id: String in ui.call("card_ids"):
		_inside(ui.call("card_button", id), detail, "cartão " + id)
	_inside(ui.find_child("Comparacao", true, false) as Control, detail, "comparação")
	_inside(ui.find_child("Nota", true, false) as Control, detail, "nota")
	_inside(ui, stage, "tela")
	for r: Button in rows:
		_inside(r, Rect2(ui.get_global_rect().position + Vector2(24, 84), Vector2(300, 616)), "linha")
	Traits.slots_override = 0
	Traits.equip(data, 4, 0, "typeAtk:fire:4")
	# Esc volta ao acampamento.
	_key(KEY_ESCAPE)
	await _frames(4)
	_check(str(title.get("_open_screen")) == "", "Esc devia fechar a tela de Traits")
	# Pokédex: tela principal e bloco Trait; [R] abre e Esc volta.
	title.call("open_dex")
	var dex: Node = title.get("_dex")
	dex.call("_set_tab", 0)
	dex.call("_select", 4)
	await _frames(4)
	var hero := dex.find_child("TraitHeroi", true, false) as Label
	_check(hero != null and hero.visible and hero.text == "TRAIT LENDÁRIA: EMBLEMA DE FOGO", "ficha sem a trait: %s" % (hero.text if hero else "?"))
	_check(hero.get_theme_color("font_color").is_equal_approx(Traits.rarity_color(4)), "cor da raridade na ficha")
	var block := dex.find_child("Traits", true, false) as Control
	_check(block != null and block.find_child("BotaoTraits", true, false) != null, "aba Dados sem o bloco Trait")
	_check((block.find_child("TraitVaga0", true, false) as Label).text.contains("+32% de dano dos golpes de Fogo"), "bloco sem o efeito")
	dex.call("_select", 25 if (cfg.owned as Array).has(25) else 2)
	await _frames(2)
	_check(not hero.visible, "quem o jogador não tem não mostra trait")
	dex.call("_select", 4)
	_key(KEY_R)
	await _frames(4)
	_check(str(title.get("_open_screen")) == "traits" and int(ui.call("selected_root")) == 4, "[R] devia abrir Traits na linha da ficha")
	_key(KEY_ESCAPE)
	await _frames(4)
	_check(str(title.get("_open_screen")) == "dex", "Esc devia voltar para a Pokédex: %s" % title.get("_open_screen"))
	# Abas e filtros seguem.
	dex.call("_set_tab", 1)
	_check(int(dex.get("_tab")) == 1, "aba Golpes")
	dex.call("_set_tab", 0)
	title.call("back_to_title")
	# Gacha ×1 e ×10.
	title.call("open_gacha")
	var gacha: Node = title.get("_gacha")
	await _frames(4)
	gacha.set("_busy", true)
	gacha.call("_play_single", {"dex": 7, "name": "Squirtle", "ball": 0, "shiny": false, "fresh": false, "refund": 10,
		"iv": Ivs.neutral(), "ref": Ivs.neutral(), "trait": "crit:4", "trait_new": false})
	gacha.call("_advance")
	await _frames(4)
	var tl := gacha.get("_trait_lbl") as Label
	_check(tl.visible and tl.text.contains("LENDÁRIA") and tl.text.contains("JÁ TINHA") and tl.text.contains("+8% de chance de crítico"), "×1 sem a trait: %s" % tl.text)
	var tr := tl.get_global_rect()
	var center_x := tr.get_center().x
	_check(tl.get_theme_font("font").get_multiline_string_size(tl.text, HORIZONTAL_ALIGNMENT_CENTER, -1, 13).x * 0.5 < 1056.0 - 340.0 - 30.0 - (center_x - gacha.get_global_rect().position.x), "texto da trait encosta no cartão de IVs")
	gacha.call("_end_scene")
	var items: Array = []
	for i in 10:
		items.append({"dex": 1, "name": "Bulbasaur", "ball": 0, "shiny": false, "fresh": i == 0, "refund": 5, "iv": Ivs.neutral(), "ref": Ivs.neutral(),
			"trait": "atk:2" if i < 3 else "", "trait_new": i < 2})
	gacha.set("_busy", true)
	gacha.call("_play_ten", items)
	gacha.call("_advance")
	await _frames(4)
	var slots: Array = gacha.get("_slots")
	# Casas redesenhadas (plano 2026-12-10-correcoes-pos-release, item 6): faixa com nome, raridade, NOVA!/JÁ TINHA e efeito curto.
	var s0 := slots[0] as Dictionary
	var s2 := slots[2] as Dictionary
	var s5 := slots[5] as Dictionary
	_check((s0["badge"] as Control).visible and (s0["t_name"] as Label).text == "Emblema do Punho" and (s0["t_rar"] as Label).text == "RARA"
		and (s0["t_new"] as Label).text == "NOVA!" and (s0["t_desc"] as Label).text == "+9% de dano.", "faixa nova: %s / %s / %s / %s" % [
		(s0["t_name"] as Label).text, (s0["t_rar"] as Label).text, (s0["t_new"] as Label).text, (s0["t_desc"] as Label).text])
	_check((s2["t_new"] as Label).text == "JÁ TINHA", "faixa repetida: %s" % (s2["t_new"] as Label).text)
	_check((s5["t_name"] as Label).text == "SEM TRAIT" and (s5["t_desc"] as Label).text == "", "casa sem trait: %s" % (s5["t_name"] as Label).text)
	for key in ["t_name", "t_rar", "t_new"]:
		var l := s0[key] as Label
		_check(l.get_theme_font("font").get_string_size(l.text.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x <= l.size.x, "%s não cabe" % key)
	_check((gacha.get("_summary_lbl") as Label).text.contains("2 TRAITS"), "resumo sem traits: %s" % (gacha.get("_summary_lbl") as Label).text)
	gacha.call("_show_detail", 0)
	_check((gacha.get("_detail") as Control).visible and (gacha.get("_d_trait_name") as Label).text == "EMBLEMA DO PUNHO"
		and (gacha.get("_d_trait_desc") as Label).text == "+9% de dano.", "painel de detalhe sem a trait: %s" % (gacha.get("_d_trait_name") as Label).text)
	gacha.call("_end_scene")
	if _fail == "":
		print("check_trait_ui: OK")
	else:
		push_error(_fail)
	_done = true
	quit(0 if _fail == "" else 1)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
