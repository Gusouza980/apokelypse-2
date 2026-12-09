extends SceneTree

## Megaevolução, telas (plano 2026-12-08-megaevolucao, M4). Só memória.
## A) Pokédex, aba Mega do Charmander: prévia da forma (folha mega Idle), nome e tipos; vínculo 60% com o mínimo de
##    50%; aviso da Megapulseira (some depois de comprar); cinco células por raridade com as contagens; [X] equipa
##    (bônus previsto da pedra), [D] anda, clique escolhe, botão Fundir funde 10 → 1, [U] desequipa, [F] funde pela
##    tecla; equipar sem pedra fica desligado; Bulbasaur mostra "sem megaevolução".
## B) Run com Charizard: MegaRun.stone_found vira aviso com ícone na fila do Journal.
## C) Fim de run: a linha "Megaevoluiu" com os derrotados na forma e as pedras achadas em coluna única (cartões iguais).
## D) Tenda: Megapulseira e Sorte de megapedra no port, com ícone próprio, cor e nome curto.
## Uso: godot --headless --path . --script res://tools/check_mega_ui_m4.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false
var M: GDScript


func _initialize() -> void:
	root.get_node("Rng").set("fixed_seed", 1)


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run()
	return _done


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _frames(n: int) -> void:
	for k in n:
		await process_frame


func _key(dex: Node, code: Key) -> void:
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = code
	dex._unhandled_input(e)


func _texts(dex: Node) -> Array[String]:
	var out: Array[String] = []
	for n in (dex.get("_body") as Node).find_children("*", "Label", true, false):
		out.append((n as Label).text)
	return out


func _has_text(dex: Node, part: String) -> bool:
	for t in _texts(dex):
		if t.contains(part):
			return true
	return false


func _cell(dex: Node, d: int, tier: String) -> Button:
	for c: Button in dex.get("_mega_cells"):
		if int(c.get_meta("dex")) == d and str(c.get_meta("tier")) == tier:
			return c
	return null


func _run() -> void:
	root.get_node("SaveGame").call("use_memory_defaults")
	M = load("res://scripts/mega_evo.gd")
	M.call("ensure")
	await _pokedex()
	if _fail == "":
		await _in_run()
	if _fail == "":
		_tent()
	print("ERROR: %s" % _fail if _fail != "" else "MEGA_UI_M4_OK")
	quit(1 if _fail != "" else 0)
	_done = true


func _pokedex() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 5, 6, 1] as Array[int]
	var save: Dictionary = root.get_node("SaveGame").call("data")
	save["pbond"]["4"] = 9000.0 ## 60%
	M.call("add", 6, "c", 12)
	M.call("add", 6, "r", 1)
	_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(3)
	_scene.call("open_dex")
	var dex: Node = _scene.get("_dex")
	await _frames(3)
	dex.call("_select", 6)
	dex.call("_set_tab", 3)
	# Prévia da forma mega na tela principal (folha mega Idle), nome e tipos da forma; nas outras abas, a normal.
	var hero := dex.get("_hero_sprite") as TextureRect
	_check(hero.texture is AtlasTexture and (hero.texture as AtlasTexture).atlas.resource_path.ends_with("/6/mega/Idle.png"), "prévia da folha mega Idle")
	var vis_h := float((hero.texture as AtlasTexture).get_image().get_used_rect().size.y) * float(dex.get("_hero_scale"))
	_check(vis_h <= 182.0 and vis_h >= 100.0, "parte visível da prévia: %.0f px" % vis_h)
	_check((dex.get("_hero_name") as Label).text == "Mega Charizard X", "nome da forma: %s" % (dex.get("_hero_name") as Label).text)
	_check((dex.get("_hero_type") as Label).text == "Fogo / Dragão", "tipos da forma X: %s" % (dex.get("_hero_type") as Label).text)
	dex.call("_set_tab", 0)
	_check((dex.get("_hero_name") as Label).text == "Charizard" and not (hero.texture as AtlasTexture).atlas.resource_path.contains("/mega/"), "aba Dados mostra a forma normal")
	dex.call("_set_tab", 3)
	# Vínculo e pulseira.
	_check(_texts(dex).has("60%"), "vínculo 60%")
	_check(_has_text(dex, "Cheio em 1h 40min"), "tempo para o cheio: %s" % str(_texts(dex)))
	_check(_has_text(dex, "Falta a Megapulseira"), "aviso da pulseira")
	# Células: cinco por forma, com as contagens; a escolhida começa na primeira com pedra (Comum).
	var cells: Array = dex.get("_mega_cells")
	_check(cells.size() == 5, "células: %d" % cells.size())
	_check(_cell(dex, 6, "c").text.contains("×12") and _cell(dex, 6, "r").text.contains("×1") and _cell(dex, 6, "l").text.contains("×0"), "contagens nas células")
	_check(str(dex.get("_mega_tier")) == "c", "escolha inicial %s" % dex.get("_mega_tier"))
	# [X] equipa a Comum.
	_key(dex, KEY_X)
	_check((M.call("equipped", 4) as Dictionary) == {"dex": 6, "tier": "c"}, "X não equipou")
	_check(int(M.call("count", 6, "c")) == 11, "a equipada saiu da coleção")
	_check(_cell(dex, 6, "c").text.contains("EQUIP."), "célula equipada")
	var bonus := roundi(float(M.call("bonus", 0.6, "c")) * 100.0)
	_check(_has_text(dex, "Equipada (Comum): +%d%% de vida, ataque e veloc." % bonus), "bônus previsto: %s" % str(_texts(dex)))
	_check((dex.get("_btn_equip") as Button).disabled, "equipar a mesma pedra deveria ficar desligado")
	# [D] anda para a Incomum (vazia): equipar desligado.
	_key(dex, KEY_D)
	_check(str(dex.get("_mega_tier")) == "u" and (dex.get("_btn_equip") as Button).disabled, "D / equipar sem pedra")
	# Clique na Rara e equipar pelo botão: troca (a Comum volta).
	_cell(dex, 6, "r").pressed.emit()
	_check(str(dex.get("_mega_tier")) == "r", "clique não escolheu")
	(dex.get("_btn_equip") as Button).pressed.emit()
	_check((M.call("equipped", 4) as Dictionary) == {"dex": 6, "tier": "r"} and int(M.call("count", 6, "c")) == 12 and int(M.call("count", 6, "r")) == 0, "troca pelo botão")
	# Fundir pela UI: 12 Comuns → 2 Comuns + 1 Incomum.
	_cell(dex, 6, "c").pressed.emit()
	(dex.get("_btn_fuse") as Button).pressed.emit()
	_check(int(M.call("count", 6, "c")) == 2 and int(M.call("count", 6, "u")) == 1, "fundir pelo botão: c %d u %d" % [int(M.call("count", 6, "c")), int(M.call("count", 6, "u"))])
	_check((dex.get("_btn_fuse") as Button).disabled == false or str(dex.get("_mega_tier")) == "u", "depois de fundir a escolha passa para a nova")
	# [U] desequipa.
	_key(dex, KEY_U)
	_check((M.call("equipped", 4) as Dictionary).is_empty() and int(M.call("count", 6, "r")) == 1, "U não desequipou")
	# [F] funde pela tecla: 10 Incomuns → 1 Rara.
	M.call("add", 6, "u", 9)
	dex.call("_mega_choose", 6, "u")
	_key(dex, KEY_F)
	_check(int(M.call("count", 6, "u")) == 0 and int(M.call("count", 6, "r")) == 2, "F não fundiu")
	# Pulseira comprada: o aviso some.
	(root.get_node("Upgrades").call("_bag", "trainer", 0, true) as Dictionary)["megabracelet"] = 1
	dex.call("_fill_detail")
	_check(not _has_text(dex, "Falta a Megapulseira"), "aviso da pulseira com ela comprada")
	# Sem mega na linha.
	dex.call("_select", 1)
	_check(_has_text(dex, "não tem megaevolução"), "Bulbasaur: %s" % str(_texts(dex)))
	_scene.queue_free()
	_scene = null
	await _frames(2)


func _in_run() -> void:
	# Charizard com a Rara equipada.
	M.call("equip", 4, 6, "r")
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 6
	cfg.mode = "easy"
	_scene = (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(_scene)
	await _frames(20)
	var p: Node = get_first_node_in_group("player")
	var mr: Node = p.get_node_or_null("MegaRun") if p else null
	_check(mr != null, "sem MegaRun")
	if mr == null:
		return
	(p as Node2D).set("dev_god", true)
	# B) Toast da pedra achada.
	var journal: Node = root.get_node("Journal")
	# Avisos de conquista da run nova na fila: esvazia para o da pedra vir agora.
	(journal.get("_toast_queue") as Array).clear()
	journal.call("_next_toast")
	M.call("add", 65, "c", 1)
	M.call("log_loot", 65, "c")
	mr.emit_signal("stone_found", 65, "c")
	await _frames(1)
	_check(str(journal.call("toast_text")) == "Megapedra: Alakazita", "aviso: '%s'" % str(journal.call("toast_text")))
	var icon := journal.get("_toast_icon") as TextureRect
	_check(icon != null and icon.visible and icon.texture != null and icon.texture.resource_path.ends_with("alakazite.png"), "ícone do aviso")
	_check((journal.get("_toast_sub") as Label).text == "Comum · você tem 1", "linha do aviso: %s" % (journal.get("_toast_sub") as Label).text)
	# C) Fim de run: megaevolui (seco), 3 derrotados na forma e duas Raras de Charizard.
	mr.call("become_mega")
	for k in 3:
		mr.call("on_kill", 0, false)
	M.call("log_loot", 6, "r")
	M.call("log_loot", 6, "r")
	var end: Node = _scene.get_node("RunEnd")
	end.call("show_result", true, "10:00", 12, 345, {})
	await _frames(3)
	var lines: Array = end.call("mega_lines")
	_check(lines.size() == 3, "linhas da mega: %s" % str(lines))
	_check(lines.size() > 0 and str(lines[0]) == "Megaevoluiu: Mega Charizard X · 3 derrotados na forma mega", "linha: %s" % str(lines))
	_check(lines.has("Charizardita X|Raro|2") and lines.has("Alakazita|Comum|1"), "pedras: %s" % str(lines))
	_check(lines.size() == 3 and str(lines[1]).begins_with("Charizardita"), "a mais rara primeiro")
	var panel := _scene.get_node("RunEnd").find_child("Mega", true, false) as Control
	_check(panel != null and panel.visible, "seção Mega no fim")
	if panel != null:
		var list: VBoxContainer = end.get("_mega_list")
		var cards: Array[Control] = []
		for c in list.get_children():
			if c is PanelContainer:
				cards.append(c as Control)
		_check(cards.size() == 2, "cartões: %d" % cards.size())
		if cards.size() == 2:
			_check(is_equal_approx(cards[0].size.y, cards[1].size.y) and is_equal_approx(cards[0].size.x, cards[1].size.x), "cartões de tamanhos diferentes")
			_check(cards[0].size.x >= list.size.x - 1.0, "cartão não ocupa a coluna")
	_check(not (_scene.get_node("HUD").call("piece", "Mega") as Control).visible, "HUD à mostra no fim")


func _tent() -> void:
	var up: Node = root.get_node("Upgrades")
	var ids: Array = up.call("ids", "trainer")
	_check(ids.has("megabracelet") and ids.has("megaluck"), "port do Treinador")
	var UI: GDScript = load("res://scripts/ui_icons.gd")
	var heart: PackedByteArray = (UI.call("stat_icon", "heart") as Texture2D).get_image().get_data()
	var a: PackedByteArray = (UI.call("upgrade_icon", "megabracelet") as Texture2D).get_image().get_data()
	var b: PackedByteArray = (UI.call("upgrade_icon", "megaluck") as Texture2D).get_image().get_data()
	_check(a != heart and b != heart and a != b, "ícones da Tenda")
	var consts: Dictionary = (load("res://scripts/upgrades_ui.gd") as GDScript).get_script_constant_map()
	for id in ["megabracelet", "megaluck"]:
		_check((consts["ACCENT"] as Dictionary).has(id) and (consts["SHORT"] as Dictionary).has(id), "cor/nome curto de %s" % id)
