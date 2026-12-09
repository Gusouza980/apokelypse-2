extends SceneTree

## Radar do Mapa do tesouro e fichas dos baús (plano 2026-12-08-baus-e-mapa-do-tesouro, B5):
## - Radar: escondido sem a melhoria (Upgrades.run_map_range = 0) e à mostra com ela (posto à mão); raio da fórmula do
##   web; posição calculada de um inimigo da horda e de um baú dentro do alcance; fora do alcance o baú fica preso na
##   borda (inset 12) e o inimigo não aparece; baú aberto some; a contagem de pontos desenhados é a dos inimigos no
##   alcance (horda + nós) até o teto; chefe (grupo "boss") com raio 4 e os comuns 2,4; os cartões dos companheiros
##   descem para baixo do radar; a HUD fica abaixo da subida de nível.
## - Tenda, aba Treinador: Caça-tesouros e Mapa do tesouro com ícones próprios (diferentes de todas as outras fichas e
##   entre si), "AGORA" e o "Seu bônus" ("+70% BAÚS", "1800 PX DE RADAR") cabendo na ficha.
## Uso: godot --headless --path . --script res://tools/check_chests_ui_b5.gd (sem --fixed-fps: espera quadros reais)

# Carregados em tempo de execução: os dois dependem dos autoloads (Combat), que este script não vê ao compilar.
var RadarScript: GDScript
var ChestScript: GDScript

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


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg


func _run() -> void:
	await _frames(2)
	RadarScript = load("res://scripts/hud_radar.gd")
	ChestScript = load("res://scripts/chest.gd")
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	await _radar(save)
	await _tent(save)
	if _fail != "":
		push_error(_fail)
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("CHESTS_UI_B5_OK")
		quit(0)
	_done = true


func _radar(save: Node) -> void:
	(save.call("data") as Dictionary)["tupg"] = {}
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 5:
		await physics_frame
	var player := scene.get_node("Charmander") as Node2D
	player.set("dev_god", true)
	var radar := scene.get_node("HUD").call("piece", "Radar") as Control
	_check(radar != null, "a HUD não tem a peça Radar")
	if radar == null:
		scene.queue_free()
		return
	var up: Node = root.get_node("Upgrades")
	_check(float(up.get("run_map_range")) == 0.0, "run sem Mapa do tesouro com alcance %s" % up.get("run_map_range"))
	await _frames(3)
	_check(not radar.visible, "radar à mostra sem o Mapa do tesouro")
	var allies := scene.get_node("HUD").call("piece", "Allies") as Control
	_check(is_equal_approx(allies.position.y, 126.0), "companheiros fora do lugar sem radar: %s" % allies.position.y)
	# Com a melhoria (alcance do nível 1).
	var reach := 1800.0
	up.set("run_map_range", reach)
	await _frames(3)
	_check(radar.visible, "radar escondido com o Mapa do tesouro")
	var h := radar.get_viewport_rect().size.y
	var rad := float(radar.call("radius"))
	_check(is_equal_approx(rad, RadarScript.call("radar_radius", h)), "raio %s para h %s" % [rad, h])
	_check(is_equal_approx(RadarScript.call("radar_radius", 720.0), 86.0) and is_equal_approx(RadarScript.call("radar_radius", 400.0), 48.0)
		and is_equal_approx(RadarScript.call("radar_radius", 300.0), 38.0) and is_equal_approx(RadarScript.call("radar_radius", 600.0), 86.0),
		"fórmula do raio")
	_check(is_equal_approx(radar.position.y, 112.0) and is_equal_approx(radar.position.x, 10.0), "radar fora do canto: %s" % radar.position)
	var partner := scene.get_node("HUD").call("piece", "PartnerCard") as Control
	_check(radar.position.y >= partner.position.y + partner.size.y, "radar por cima do cartão do parceiro")
	_check(allies.position.y >= radar.position.y + rad * 2.0, "companheiros (y %s) sobrepostos ao radar (até %s)" % [allies.position.y, radar.position.y + rad * 2.0])
	var me := player.global_position
	var c := Vector2(rad, rad)
	radar.call("set_view", me, reach)
	# Baús: um pequeno dentro do alcance, um com cadeado fora (preso na borda).
	var near_tile := Vector2i(floori(me.x / 32.0) + 12, floori(me.y / 32.0) + 6)
	var near := Node2D.new()
	near.set_script(ChestScript)
	scene.add_child(near)
	near.call("setup", 0, near_tile)
	var far := Node2D.new()
	far.set_script(ChestScript)
	scene.add_child(far)
	far.call("setup", 1, Vector2i(floori(me.x / 32.0) + 70, floori(me.y / 32.0) - 3))
	# Horda: um inimigo dentro do alcance e um fora; um "chefe" (nó do grupo boss) dentro.
	var horde := get_first_node_in_group("horde")
	_check(horde != null, "sem HordeSystem na cena")
	# Parada: com o mapa infinito a horda traz de volta quem fica a mais de 1400 px (rezagados, plano
	# 2026-12-08-mapa-infinito), e o inimigo de fora daqui fica a 2600 px.
	horde.set_physics_process(false)
	var inside_h := int(horde.call("spawn", 0, me + Vector2(600, -300)))
	var outside_h := int(horde.call("spawn", 0, me + Vector2(2600, 0)))
	_check(inside_h >= 0 and outside_h >= 0, "a horda não aceitou o spawn")
	var boss := Node2D.new()
	scene.add_child(boss)
	boss.add_to_group("boss")
	boss.global_position = me + Vector2(-500, 250)
	await _frames(2)
	radar.call("set_view", me, reach)
	await _frames(1)
	radar.call("set_view", me, reach)
	radar.call("update_view")
	# Baú dentro: posição pelo alcance com inset 12; o de fora: na borda, na direção dele.
	var want_near := c + (near.global_position - me) / reach * (rad - 12.0)
	var d_far := (far.global_position - me) / reach
	var want_far := c + d_far / d_far.length() * (rad - 12.0)
	_check(d_far.length() > 1.0, "o baú de fora está dentro do alcance")
	var got_near := -1
	var got_far := -1
	for i in int(radar.call("chest_count")):
		var at: Vector2 = radar.call("chest_at", i)
		if at.distance_to(want_near) < 0.01 and not bool(radar.call("chest_is_big", i)):
			got_near = i
		if at.distance_to(want_far) < 0.01 and bool(radar.call("chest_is_big", i)):
			got_far = i
	_check(got_near >= 0, "baú pequeno não está em %s no radar" % want_near)
	_check(got_far >= 0, "baú com cadeado de fora não está preso na borda em %s" % want_far)
	if got_far >= 0:
		var at_far: Vector2 = radar.call("chest_at", got_far)
		_check(absf(at_far.distance_to(c) - (rad - 12.0)) < 0.01, "baú de fora não está na borda (inset 12)")
	# Inimigos: o de dentro na posição certa, o de fora ausente, o chefe com raio 4.
	var pos: PackedVector2Array = horde.get("pos")
	var i_in := int(horde.call("index_of", inside_h))
	var i_out := int(horde.call("index_of", outside_h))
	_check(i_in >= 0 and i_out >= 0, "inimigos do teste morreram")
	var want_in := c + (pos[i_in] - me) / reach * (rad - 8.0)
	var want_boss := c + (boss.global_position - me) / reach * (rad - 8.0)
	var edge_out := c + (pos[i_out] - me).normalized() * (rad - 8.0)
	var found_in := false
	var found_boss := false
	for i in int(radar.call("dot_count")):
		var at: Vector2 = radar.call("dot_at", i)
		var r := float(radar.call("dot_radius", i))
		if at.distance_to(want_in) < 0.01 and is_equal_approx(r, 2.4):
			found_in = true
		if at.distance_to(want_boss) < 0.01 and is_equal_approx(r, 4.0):
			found_boss = true
		_check(at.distance_to(c) <= rad - 8.0 + 0.01, "ponto fora do círculo: %s" % at)
		_check(at.distance_to(edge_out) > 0.5, "o inimigo fora do alcance apareceu na borda")
	_check(found_in, "o inimigo da horda não aparece em %s" % want_in)
	_check(found_boss, "o chefe não aparece maior em %s" % want_boss)
	_check((pos[i_out] - me).length() > reach, "o inimigo de fora está dentro do alcance")
	_check(int(radar.call("dot_count")) == _in_range(horde, me, reach), "pontos %d, inimigos no alcance %d" % [int(radar.call("dot_count")), _in_range(horde, me, reach)])
	# Baú aberto some do radar.
	var before := int(radar.call("chest_count"))
	near.set("opened", true)
	radar.call("update_view")
	_check(int(radar.call("chest_count")) == before - 1, "baú aberto continua no radar")
	near.set("opened", false)
	# Dezenas e centenas: pontos == inimigos no alcance, até o teto (1200).
	for k in 1400:
		var a := float(k) * 2.399
		horde.call("spawn", k % maxi(1, int(horde.call("species_count"))), me + Vector2.from_angle(a) * (200.0 + float(k % 37) * 40.0))
	radar.call("update_view")
	var want_n := mini(_in_range(horde, me, reach), int(RadarScript.get_script_constant_map()["MAX_DOTS"]))
	_check(int(radar.call("dot_count")) == want_n, "com a horda cheia: pontos %d, esperado %d" % [int(radar.call("dot_count")), want_n])
	_check(want_n == int(RadarScript.get_script_constant_map()["MAX_DOTS"]), "o teste da horda cheia não chegou ao teto (%d)" % want_n)
	# Fica abaixo da tela de subida de nível.
	var layer := (scene.get_node("HUD") as CanvasLayer).layer
	_check(layer < (scene.get_node("LevelUI") as CanvasLayer).layer, "o radar (camada %d) desenha por cima da subida de nível" % layer)
	# Sem a melhoria de novo: some.
	up.set("run_map_range", 0.0)
	await _frames(2)
	_check(not radar.visible, "radar ficou depois de tirar o Mapa do tesouro")
	scene.queue_free()
	await _frames(3)


## Inimigos vivos da horda e nós dos grupos enemy/boss dentro do alcance.
func _in_range(horde: Node, me: Vector2, reach: float) -> int:
	var n := 0
	var pos: PackedVector2Array = horde.get("pos")
	var flags: PackedInt32Array = horde.get("flags")
	for i in int(horde.get("count")):
		if (flags[i] & 4) == 0 and pos[i].distance_squared_to(me) <= reach * reach:
			n += 1
	var seen := {}
	for g in ["enemy", "boss"]:
		for node in get_nodes_in_group(g):
			if seen.has(node) or node.is_queued_for_deletion():
				continue
			seen[node] = true
			if (node as Node2D).global_position.distance_squared_to(me) <= reach * reach:
				n += 1
	return n


func _tent(save: Node) -> void:
	var data: Dictionary = save.call("data")
	data["coins"] = 50000
	data["tupg"] = {"chest": 2, "map": 1}
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(5)
	title.call("open_upgrades")
	await _frames(10)
	var ui: Node = title.get("_upgrades")
	ui.call("show_kind", "trainer")
	await _frames(5)
	var cards: Array = (ui.get("_cards") as Dictionary)["trainer"]
	_check(cards.size() == 26, "a aba Treinador devia ter 26 fichas (%d)" % cards.size())
	var nodes: Dictionary = ui.get("_nodes")
	var want := {"chest": "CAÇA-TESOUROS", "map": "MAPA DO TESOURO"}
	var now := {"chest": "AGORA    +70%", "map": "AGORA    1800 px"}
	var up: Node = root.get_node("Upgrades")
	var others := {}
	for kind: String in ["poke", "trainer"]:
		for id: String in up.call("ids", kind):
			if kind == "trainer" and want.has(id):
				continue
			others[UiIcons.upgrade_icon(id, kind).get_image().get_data()] = "%s/%s" % [kind, id]
	var mine := {}
	for id: String in want:
		var key := "trainer/%s" % id
		_check(nodes.has(key), "a Tenda não tem a ficha %s" % id)
		if not nodes.has(key):
			continue
		var n: Dictionary = nodes[key]
		_check((n["name"] as Label).text == str(want[id]), "nome de %s: %s" % [id, (n["name"] as Label).text])
		_check((n["now"] as Label).text == str(now[id]), "agora de %s: %s" % [id, (n["now"] as Label).text])
		var unit := n["unit"] as Label
		var px := unit.get_theme_font_size("font_size")
		_check(UiStyle.regular.get_multiline_string_size(unit.text, HORIZONTAL_ALIGNMENT_LEFT, unit.size.x, px).y <= unit.size.y + 2.0,
			"o efeito de %s não cabe: %s" % [id, unit.text])
		var name_label := n["name"] as Label
		_check(UiStyle.bold.get_string_size(name_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, name_label.get_theme_font_size("font_size")).x <= name_label.size.x,
			"o nome de %s não cabe: %s" % [id, name_label.text])
		var bytes := UiIcons.upgrade_icon(id, "trainer").get_image().get_data()
		_check(not others.has(bytes), "o ícone de %s é igual ao de %s" % [id, others.get(bytes, "")])
		_check(not mine.has(bytes), "o ícone de %s é igual ao de %s" % [id, mine.get(bytes, "")])
		mine[bytes] = id
	# O ícone do radar para o baú com cadeado também é próprio.
	_check(not others.has(UiIcons.stat_icon("chest_lock").get_image().get_data()) and not mine.has(UiIcons.stat_icon("chest_lock").get_image().get_data()),
		"ícone do baú com cadeado repetido")
	var side := ui.get("_side") as Control
	var bonus: Array[String] = []
	for slot: Dictionary in ui.get("_bonus_trainer"):
		var amount := slot["amount"] as Label
		if not amount.visible:
			continue
		var label := slot["label"] as Label
		bonus.append("%s %s" % [amount.text, label.text])
		var a_w := UiStyle.bold.get_string_size(amount.text, HORIZONTAL_ALIGNMENT_LEFT, -1, amount.get_theme_font_size("font_size")).x
		var l_w := UiStyle.regular.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, label.get_theme_font_size("font_size")).x
		_check(amount.position.x + a_w < label.position.x, "o valor '%s' encosta no nome '%s'" % [amount.text, label.text])
		_check(label.position.x + l_w <= side.size.x - 4.0, "o nome '%s' passa da ficha" % label.text)
	_check(bonus == ["+70% BAÚS", "1800 PX DE RADAR"], "Seu bônus: %s" % str(bonus))
	title.queue_free()
	await _frames(3)
