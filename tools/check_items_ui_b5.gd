extends SceneTree

## Objetos equipáveis, visual (plano 2026-12-08-itens, B5): ícones dos 53 objetos, fichas na HUD (uma por espaço, a
## cor e a recarga), parada sem redesenho, tela "manter ou trocar" (abre com swap_requested, pausa, troca pela tecla,
## descarta com Esc, fila de dois pedidos), aba Itens da pausa, pickup no chão e a ficha Bolsos de objeto na Tenda.
## Só memória.
## Uso: godot --headless --path . --script res://tools/check_items_ui_b5.gd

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


func _wait_ms(ms: int) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame


## Espera o GUARD da tela (relógio de verdade).
func _guard() -> void:
	await _wait_ms(360)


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
	var H: GDScript = load("res://scripts/held_items.gd")
	H.call("ensure")
	var ids: Array = H.get("ids")
	var UI: GDScript = load("res://scripts/ui_icons.gd")
	# Ícones: os 53 existem, 12 × 12, nenhum cai no coração de reserva e nenhum repete outro.
	var heart: PackedByteArray = (UI.call("stat_icon", "heart") as Texture2D).get_image().get_data()
	var seen := {}
	_check(ids.size() == 53, "esperava 53 objetos (%d)" % ids.size())
	for i in ids.size():
		var tex: Texture2D = UI.call("held_icon", i)
		_check(tex != null and tex.get_width() == 12 and tex.get_height() == 12, "ícone de %s não é 12 × 12" % ids[i])
		var data := tex.get_image().get_data()
		_check(data != heart, "ícone de %s sem desenho" % ids[i])
		_check(not seen.has(data), "ícone de %s repete %s" % [ids[i], str(seen.get(data, ""))])
		seen[data] = ids[i]
	# Bolsos de objeto: ícone próprio na Tenda.
	var pouch := (UI.call("upgrade_icon", "heldslots", "trainer") as Texture2D).get_image().get_data()
	for id: String in UI.get("UPGRADE_ICON"):
		if id != "heldslots":
			_check((UI.call("upgrade_icon", id) as Texture2D).get_image().get_data() != pouch, "Bolsos de objeto com o ícone de %s" % id)
	_check(pouch != heart, "Bolsos de objeto sem ícone")
	var player: Node2D = _scene.get_node("Charmander")
	player.set("dev_god", true)
	var bag: Node = player.get_node("HeldBag")
	var hud: Node = _scene.get_node("HUD")
	var run: Node = _scene.get_node("RunDirector")
	var piece: Control = hud.call("piece", "Held")
	_check(piece != null, "a peça Held não está na HUD")
	if _fail != "":
		_end()
		return
	var ix := func(id: String) -> int: return int(H.call("index_of", id))
	# Três espaços (Bolsos de objeto 2), vazios.
	root.get_node("Upgrades").set("run_held_slots", 3)
	bag.emit_signal("changed")
	await _frames(3)
	_check(piece.visible, "a peça Held não aparece")
	var shown: PackedInt32Array = piece.call("shown_items")
	_check(shown.size() == 3 and shown.count(-1) == 3, "HUD com 3 espaços vazios (%s)" % str(shown))
	# N fichas para N objetos.
	var sash: int = ix.call("focussash")
	var balloon: int = ix.call("airballoon")
	var chain: int = ix.call("chainlightning")
	var lefto: int = ix.call("leftovers")
	var fire: int = ix.call("tb_fire")
	bag.call("offer", sash)
	await _frames(2)
	shown = piece.call("shown_items")
	_check(shown.size() == 3 and shown[0] == sash and shown.count(-1) == 2, "1 objeto, 1 ficha (%s)" % str(shown))
	_check(get_nodes_in_group("active_fx").size() > 0, "equipar não soltou o efeito")
	bag.call("offer", balloon)
	bag.call("offer", chain)
	await _frames(2)
	shown = piece.call("shown_items")
	_check(shown == PackedInt32Array([sash, balloon, chain]), "3 objetos, 3 fichas (%s)" % str(shown))
	# Na tela, sem cobrir a bolsa de itens ativos nem o placar.
	var view := Rect2(Vector2.ZERO, Vector2(root.get_visible_rect().size))
	_check(view.encloses(piece.get_global_rect()), "as fichas saem da tela %s" % str(piece.get_global_rect()))
	var act: Control = hud.call("piece", "Actives")
	var plate := Rect2(act.get_global_rect().position + Vector2(act.size.x - float(act.get("_plate_w")), 0.0), Vector2(float(act.get("_plate_w")), float(act.get("PLATE_H"))))
	_check(not plate.intersects(piece.get_global_rect()), "as fichas cobrem a bolsa de itens ativos")
	for other: String in ["PartnerCard", "Clock", "Power", "Radar"]:
		var o: Control = hud.call("piece", other)
		if o and o.size.x > 0.0:
			_check(not piece.get_global_rect().intersects(o.get_global_rect()), "as fichas cobrem %s" % other)
	# Recarga: a Faixa Focus escurece com a recarga e volta a 0 pronta; o Balão começa pronto.
	bag.set("_sash_cd", 30.0)
	await _frames(2)
	var steps: PackedInt32Array = piece.call("shown_steps")
	_check(steps[0] > 0 and steps[1] == 0 and steps[2] == 0, "recarga da Faixa Focus não aparece (%s)" % str(steps))
	bag.set("_sash_cd", 0.0)
	await _frames(2)
	_check((piece.call("shown_steps") as PackedInt32Array)[0] == 0, "a Faixa Focus não voltou a pronta")
	# Parada: nada muda, nada redesenha (depois das piscadas).
	await _wait_ms(800)
	var r0 := int(piece.get("redraws"))
	await _frames(30)
	_check(int(piece.get("redraws")) == r0, "a fileira redesenhou sem mudança (%d vezes)" % (int(piece.get("redraws")) - r0))
	# Troca: cheio, chega outro; abre pausado; a tecla no GUARD não vale; a tecla 2 troca o espaço 2.
	var ui: Node = act.call("pick_ui")
	bag.call("offer", lefto)
	await _frames(2)
	_check(ui != null and bool(ui.call("is_open")) and int(ui.get("mode")) == 3, "a troca de objeto não abriu")
	_check(paused and str(run.get("state")) == "item", "a troca de objeto não pausou")
	_check(int(ui.call("option_count")) == 3, "a troca devia mostrar 3 equipados (%d)" % int(ui.call("option_count")))
	_check(str(ui.call("title_text")) == "Manter ou trocar?", "título da troca: %s" % str(ui.call("title_text")))
	_key(KEY_2)
	await _frames(2)
	_check(bool(ui.call("is_open")), "a troca aceitou a tecla no GUARD")
	await _guard()
	_key(KEY_2)
	await _frames(2)
	_check(not bool(ui.call("is_open")) and not paused and str(run.get("state")) == "playing", "a troca não fechou e soltou o jogo")
	_check((bag.get("owned") as Array) == [sash, lefto, chain], "a troca não pôs Sobras no espaço 2 (%s)" % str(bag.get("owned")))
	await _frames(2)
	_check((piece.call("shown_items") as PackedInt32Array)[1] == lefto, "a HUD não mostrou a troca")
	# Esc descarta o novo.
	bag.call("offer", fire)
	await _frames(2)
	await _guard()
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not bool(ui.call("is_open")) and not paused and str(run.get("state")) == "playing", "Esc não fechou a troca")
	_check(not (bag.get("owned") as Array).has(fire) and int(bag.call("pending")) == -1, "Esc devia descartar o novo")
	# Dois pedidos no mesmo quadro: o segundo abre logo depois do primeiro (setas + Enter, depois Esc).
	bag.call("offer", fire)
	bag.call("offer", balloon)
	await _frames(2)
	await _guard()
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	await _frames(3)
	_check((bag.get("owned") as Array)[2] == fire, "setas + Enter não trocaram o espaço 3 (%s)" % str(bag.get("owned")))
	_check(bool(ui.call("is_open")) and int(bag.call("pending")) == balloon, "o segundo pedido não abriu a troca de novo")
	await _guard()
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(not bool(ui.call("is_open")) and not paused and int(bag.call("pending")) == -1, "a fila de trocas não terminou")
	# Pausa: a aba Itens lista os equipados, na ordem.
	run.call("set_paused", true)
	await _frames(2)
	var menu: Node = run.get_node("PauseMenu")
	menu.call("select_tab", "items")
	await _frames(2)
	var page: Node = menu.get("_page")
	var want: Array[String] = []
	for it: int in bag.get("owned"):
		want.append(str((H.get("names") as Array)[it]))
	_check(str(menu.get("tab")) == "items" and page != null, "a aba Itens não abriu")
	if page != null:
		_check(page.call("held_names") == want, "a pausa lista %s (esperado %s)" % [str(page.call("held_names")), str(want)])
	run.call("set_paused", false)
	await _frames(3)
	_check(not paused, "a pausa não soltou")
	# Pickup no chão: o objeto lendário desenha e anima.
	var WE: GDScript = load("res://scripts/wild_enemy.gd")
	player.set("magnet", 0.0)
	_check(bool(WE.call("drop_held", _scene, true, player.global_position + Vector2(400, 0))), "drop_held não soltou")
	await _frames(3)
	var drop: Node = null
	for n in get_nodes_in_group("pickup"):
		if str(n.get("kind")) == "held":
			drop = n
	_check(drop != null and float(drop.get("_t")) > 0.0, "o pickup do objeto não anima")
	if drop != null:
		drop.set("value", chain)
		await _frames(3)
	_scene.queue_free()
	await _frames(3)
	root.get_node("Upgrades").set("run_held_slots", 1)
	await _tent()
	_end()


## Tenda do Treinador: Bolsos de objeto com nome, AGORA e o Seu bônus.
func _tent() -> void:
	var save: Node = root.get_node("SaveGame")
	var data: Dictionary = save.call("data")
	data["tupg"] = {"heldslots": 2}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(5)
	title.call("open_upgrades")
	await _frames(10)
	var ui: Node = title.get("_upgrades")
	ui.call("show_kind", "trainer")
	await _frames(5)
	var nodes: Dictionary = ui.get("_nodes")
	_check(nodes.has("trainer/heldslots"), "a Tenda não tem a ficha Bolsos de objeto")
	if nodes.has("trainer/heldslots"):
		var n: Dictionary = nodes["trainer/heldslots"]
		_check((n["name"] as Label).text == "BOLSOS DE OBJETO", "nome: %s" % (n["name"] as Label).text)
		_check((n["now"] as Label).text == "AGORA    +2", "agora: %s" % (n["now"] as Label).text)
	var bonus: Array[String] = []
	for slot: Dictionary in ui.get("_bonus_trainer"):
		if (slot["amount"] as Label).visible:
			bonus.append("%s %s" % [(slot["amount"] as Label).text, (slot["label"] as Label).text])
	_check(bonus == ["+2 BOLSOS"], "Seu bônus: %s" % str(bonus))
	title.queue_free()
	await _frames(3)


func _end() -> void:
	_done = true
	if _fail != "":
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("ITEMS_UI_B5_OK")
		quit(0)
