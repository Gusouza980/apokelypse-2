extends SceneTree

## Itens ativos, visual (plano 2026-12-08-itens, A4): ícones, bolsa na HUD, fichas de efeito, clique, tela de troca,
## seletor do Doce Raro, clarão da Bomba de Clarão, bolha do Escudo e o pickup no chão. Só memória.
## Uso: godot --headless --path . --script res://tools/check_actives_ui_a4.gd

var _fail := ""
var _scene: Node
var _started := false
var _done := false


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


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _frames(n: int) -> void:
	for k in n:
		await process_frame


## Espera o GUARD da tela (relógio de verdade: com passo fixo os quadros passam sem tempo real).
func _guard() -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 360:
		await process_frame


func _key(code: Key) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	root.push_input(ev)
	var up := ev.duplicate() as InputEventKey
	up.pressed = false
	root.push_input(up)


func _run() -> void:
	await _frames(6)
	var I: GDScript = load("res://scripts/active_items.gd")
	I.call("ensure")
	var ids: Array = I.get("ids")
	var icons: Array = I.get("icons")
	var UI: GDScript = load("res://scripts/ui_icons.gd")
	# Ícones: um desenho próprio por item (nenhum cai no coração de reserva nem repete outro).
	var heart: PackedByteArray = (UI.call("stat_icon", "heart") as Texture2D).get_image().get_data()
	var seen := {}
	for icon: String in icons:
		var tex: Texture2D = UI.call("stat_icon", icon)
		_check(tex.get_width() == 12 and tex.get_height() == 12, "ícone %s não é 12 × 12" % icon)
		var data := tex.get_image().get_data()
		_check(data != heart, "ícone %s sem desenho" % icon)
		_check(not seen.has(data), "ícone %s repete %s" % [icon, str(seen.get(data, ""))])
		seen[data] = icon
	for id: String in ["slots", "itemluck"]:
		_check((UI.call("upgrade_icon", id) as Texture2D).get_image().get_data() != heart, "melhoria %s sem ícone" % id)
	var player: Node2D = _scene.get_node("Charmander")
	player.set("dev_god", true)
	var bag: Node = player.get_node("ActiveBag")
	var hud: Node = _scene.get_node("HUD")
	var run: Node = _scene.get_node("RunDirector")
	var piece: Control = hud.call("piece", "Actives")
	_check(piece != null and piece.visible, "a peça Actives não está na HUD")
	if _fail != "":
		_end()
		return
	var potion := int(I.call("index_of", "potion"))
	var shield := int(I.call("index_of", "shield"))
	var flash := int(I.call("index_of", "flash"))
	var vac := int(I.call("index_of", "vacuum"))
	var candy := int(I.call("index_of", "rarecandy"))
	var xspeed := int(I.call("index_of", "xspeed"))
	# Um espaço por capacidade, todos vazios.
	var shown: PackedInt32Array = piece.call("shown_items")
	_check(shown.size() == 3 and shown.count(-1) == 3, "HUD com 3 espaços vazios (%s)" % str(shown))
	# Parada: nada muda, nada redesenha.
	await _frames(10)
	var r0 := int(piece.get("redraws"))
	await _frames(30)
	_check(int(piece.get("redraws")) == r0, "a bolsa redesenhou sem mudança (%d vezes)" % (int(piece.get("redraws")) - r0))
	# Na tela: dentro da janela, sem tocar o cartão do parceiro, o poder do altar e o placar.
	var view := Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size))
	var plate := Rect2(piece.get_global_rect().position + Vector2(piece.size.x - float(piece.get("_plate_w")), 0.0), Vector2(float(piece.get("_plate_w")), float(piece.get("PLATE_H"))))
	_check(view.encloses(piece.get_global_rect()), "a bolsa sai da tela %s" % str(piece.get_global_rect()))
	for other: String in ["PartnerCard", "Clock", "Radar"]:
		var o: Control = hud.call("piece", other)
		if o and o.size.x > 0.0:
			_check(not plate.intersects(o.get_global_rect()), "a bolsa cobre %s" % other)
	# `changed` reflete na HUD.
	bag.call("grant", potion)
	await _frames(2)
	_check((piece.call("shown_items") as PackedInt32Array)[0] == potion, "a HUD não mostrou a poção")
	# Clique no espaço usa o item (vida baixa: a poção tem efeito).
	player.set("hp", float(player.get("max_hp")) * 0.3)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = (piece.call("slot_rect", 0) as Rect2).get_center()
	piece.call("_gui_input", click)
	await _frames(2)
	_check((bag.get("slots") as Array)[0] == -1 and float(player.get("hp")) > float(player.get("max_hp")) * 0.5, "o clique não usou a poção")
	_check((piece.call("shown_items") as PackedInt32Array)[0] == -1, "a HUD não esvaziou o espaço usado")
	_check(get_nodes_in_group("active_fx").size() > 0, "sem efeito de uso no mundo")
	# Escudo: ficha com contagem e a bolha no jogador.
	bag.call("grant", shield)
	bag.call("grant", xspeed)
	await _frames(1)
	bag.call("use", 0)
	bag.call("use", 1)
	await _frames(3)
	var buffs: Control = hud.call("piece", "Buffs")
	var chips: Array = buffs.call("chip_texts")
	_check(chips.size() == 2 and str(chips[0]).begins_with("X VELOCIDADE|") and str(chips[1]).begins_with("ESCUDO BRILHANTE|"), "fichas no painel de buffs: %s" % str(chips))
	var bubble: Node = player.get_node_or_null("ShieldBubble")
	_check(bubble != null and bool(bubble.get("active")) and (bubble as CanvasItem).visible, "a bolha do escudo não apareceu")
	# Bomba de Clarão: flash de tela cheia que some e a onda no mundo.
	bag.call("grant", flash)
	await _frames(1)
	var flash_slot := (bag.get("slots") as Array).find(flash)
	bag.call("use", flash_slot)
	await _frames(1)
	_check(float(piece.call("flash_alpha")) > 0.5, "sem clarão branco (%.2f)" % float(piece.call("flash_alpha")))
	var flash_rect: Control = hud.get_node("ItemFlash")
	_check(flash_rect.get_global_rect().size == view.size, "o clarão não cobre a tela")
	var t0 := Time.get_ticks_msec()
	while float(piece.call("flash_alpha")) > 0.0 and Time.get_ticks_msec() - t0 < 3000:
		await process_frame
	_check(float(piece.call("flash_alpha")) == 0.0, "o clarão não sumiu")
	# Tela de troca: bolsa cheia, chega um item; pausa, Esc do menu não abre, tecla 2 troca o espaço 2.
	for i in 3:
		(bag.get("slots") as Array)[i] = [potion, shield, flash][i]
	bag.emit_signal("changed")
	bag.call("offer", vac)
	await _frames(2)
	var ui: Node = piece.call("pick_ui")
	_check(ui != null and bool(ui.call("is_open")) and paused and str(run.get("state")) == "item", "a troca não abriu pausada")
	_check(int(ui.call("option_count")) == 3, "a troca devia mostrar 3 espaços (%d)" % int(ui.call("option_count")))
	_key(KEY_2) # no GUARD: não vale
	await _frames(2)
	_check(bool(ui.call("is_open")), "a troca aceitou a tecla no GUARD")
	await _guard()
	_key(KEY_2)
	await _frames(2)
	_check(not bool(ui.call("is_open")) and not paused and str(run.get("state")) == "playing", "a troca não fechou e soltou o jogo")
	_check((bag.get("slots") as Array)[1] == vac and (bag.get("slots") as Array)[0] == potion, "a troca não pôs o ímã no espaço 2")
	# Troca pelo controle/setas: direita, Enter (espaço 2 de novo); depois Esc descarta o novo.
	bag.call("offer", potion)
	await _frames(2)
	await _guard()
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _frames(2)
	_check(not paused and (bag.get("slots") as Array)[1] == potion, "setas + Enter não trocaram o espaço 2")
	bag.call("offer", vac)
	await _frames(2)
	await _guard()
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not paused and str(run.get("state")) == "playing", "Esc não fechou a troca")
	_check(not (bag.get("slots") as Array).has(vac), "Esc devia descartar o novo")
	# Seletor do Doce Raro: Esc cancela sem gastar; a tecla 1 sobe a raridade do primeiro.
	(bag.get("slots") as Array)[0] = candy
	bag.emit_signal("changed")
	var mbag: Node = player.get_node("MoveBag")
	var want: Array = bag.call("rankable_ids")
	bag.call("use", 0)
	await _frames(2)
	_check(bool(ui.call("is_open")) and paused and str(run.get("state")) == "item", "o seletor do Doce Raro não abriu pausado")
	_check(int(ui.call("option_count")) == want.size(), "o seletor devia listar %d (%d)" % [want.size(), int(ui.call("option_count"))])
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not bool(ui.call("is_open")) and not paused and (bag.get("slots") as Array)[0] == candy, "Esc devia cancelar sem gastar o doce")
	var first := str(want[0])
	var tier0 := int((mbag.call("get_move", first) as Dictionary).get("tier", 0))
	bag.call("use", 0)
	await _frames(2)
	await _guard()
	_key(KEY_1)
	await _frames(2)
	_check(not paused and str(run.get("state")) == "playing", "o seletor não soltou o jogo")
	_check(int((mbag.call("get_move", first) as Dictionary).get("tier", 0)) == tier0 + 1 and (bag.get("slots") as Array)[0] == -1, "o Doce Raro não subiu %s" % first)
	# Pickup no chão: desenha sem erro e anima.
	var WE: GDScript = load("res://scripts/wild_enemy.gd")
	WE.call("drop_active", _scene, candy, player.global_position + Vector2(400, 0))
	await _frames(3)
	var drop: Node = null
	for n in get_nodes_in_group("pickup"):
		if str(n.get("kind")) == "active":
			drop = n
	_check(drop != null and float(drop.get("_t")) > 0.0, "o pickup do item não anima")
	# Capacidade maior (Bolsa grande): a HUD acompanha.
	root.get_node("Upgrades").set("run_bag_slots", 6)
	bag.call("grant", vac)
	await _frames(2)
	_check((piece.call("shown_items") as PackedInt32Array).size() == 6, "a HUD não acompanhou 6 espaços")
	_check(view.encloses(piece.get_global_rect()), "com 6 espaços a bolsa sai da tela")
	root.get_node("Upgrades").set("run_bag_slots", 3)
	_scene.queue_free()
	await _frames(3)
	await _tent()
	_end()


## Tenda do Treinador: Bolsa grande e Faro de tesouro com nome, ícone próprio, AGORA e o Seu bônus.
func _tent() -> void:
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	data["tupg"] = {"slots": 2, "itemluck": 3}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(5)
	title.call("open_upgrades")
	await _frames(10)
	var ui: Node = title.get("_upgrades")
	ui.call("show_kind", "trainer")
	await _frames(5)
	var nodes: Dictionary = ui.get("_nodes")
	var want := {"slots": "BOLSA GRANDE", "itemluck": "FARO DE TESOURO"}
	var now := {"slots": "AGORA    +2", "itemluck": "AGORA    +45%"}
	var up: Node = root.get_node("Upgrades")
	var UI: GDScript = load("res://scripts/ui_icons.gd")
	var others := {}
	for kind: String in ["poke", "trainer"]:
		for id: String in up.call("ids", kind):
			if kind == "trainer" and want.has(id):
				continue
			others[(UI.call("upgrade_icon", id, kind) as Texture2D).get_image().get_data()] = "%s/%s" % [kind, id]
	for id: String in want:
		var key := "trainer/%s" % id
		_check(nodes.has(key), "a Tenda não tem a ficha %s" % id)
		if not nodes.has(key):
			continue
		var n: Dictionary = nodes[key]
		_check((n["name"] as Label).text == str(want[id]), "nome de %s: %s" % [id, (n["name"] as Label).text])
		_check((n["now"] as Label).text == str(now[id]), "agora de %s: %s" % [id, (n["now"] as Label).text])
		var bytes := (UI.call("upgrade_icon", id, "trainer") as Texture2D).get_image().get_data()
		_check(not others.has(bytes), "o ícone de %s é igual ao de %s" % [id, others.get(bytes, "")])
	var bonus: Array[String] = []
	for slot: Dictionary in ui.get("_bonus_trainer"):
		if (slot["amount"] as Label).visible:
			bonus.append("%s %s" % [(slot["amount"] as Label).text, (slot["label"] as Label).text])
	_check(bonus == ["+2 ESPAÇOS", "+45% ITEM"], "Seu bônus: %s" % str(bonus))
	title.queue_free()
	await _frames(3)


func _end() -> void:
	_done = true
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("ACTIVES_UI_A4_OK")
		quit(0)
