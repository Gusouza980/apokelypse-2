extends SceneTree

## Visual e interface do brilhante (plano 2026-12-08-shinies, S7):
## - Pokédex com um brilhante na coleção: a marca ✦ na linha de quem o tem (e só nela); o botão "Aparência" leva à aba Visual
##   (plano skins-e-shinies-do-web, F3), onde um clique no cartão Brilhante troca a folha do herói e os atributos (×1,15) e grava
##   a versão (shinyOff), e o cartão Normal volta sem trocar de parceiro.
## - WildEnemy brilhante: halo, estrelinhas e brilho no sprite, aviso no tom "shiny"; ao morrer a rajada some sozinha e nada vaza
##   (da segunda vida em diante, cada vida e morte deixa a mesma contagem de nós, fora as gemas soltas).
## - Gacha ×10 com todos brilhantes: miniaturas da folha brilhante, selo NOVO! dourado, nenhum "REPETIDO +0".
## - Ícone próprio da Sorte brilhante.
## Uso: godot --headless --fixed-fps 60 --path . --script res://tools/check_shiny_s7.gd

const ShinyFx := preload("res://scripts/shiny_fx.gd")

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


func _run() -> void:
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	await _dex_part()
	if _fail == "":
		await _wild_part()
	if _fail == "":
		await _gacha_part()
	if _fail == "":
		_check(UiIcons.UPGRADE_ICON["shiny"] == "shiny_star" and UiIcons.upgrade_icon("shiny").get_width() == 12,
			"Sorte brilhante com ícone próprio de 12 px")
	_finish()


func _frames(n: int) -> void:
	for k in n:
		await process_frame


# ---------------------------------------------------------------- Pokédex

func _dex_part() -> void:
	var save: Node = root.get_node("SaveGame")
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4, 1, 7] as Array[int]
	save.call("grant_shiny", 4, "test")
	save.call("set_partner_shiny", false)
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(3)
	title.call("open_dex")
	await _frames(3)
	var dex: Node = title.get("_dex")
	dex.call("_select", 4)
	var row4 := _row(dex, 4)
	var row1 := _row(dex, 1)
	_check(row4 != null and row1 != null, "linhas do Charmander e do Bulbasaur na lista")
	if _fail != "":
		return
	_check((row4.get_node("Brilho") as CanvasItem).visible, "marca de brilhante na linha do Charmander")
	_check(not (row1.get_node("Brilho") as CanvasItem).visible, "sem marca no Bulbasaur (não tem o brilhante)")
	_check(not str((row4.get_node("Mini") as TextureRect).texture.get("atlas").resource_path).contains("/s/"), "a miniatura da lista continua normal")
	# Aparência (plano skins-e-shinies-do-web, F3): o botão "Ver brilhante" virou "Aparência [V]", que leva à aba Visual; lá
	# um clique no cartão usa a versão e grava (o botão de parceiro não escolhe mais a versão).
	var btn := dex.get("_look_btn") as Button
	var pick := dex.get("_pick") as Button
	_check(btn.visible and btn.text.begins_with("APARÊNCIA"), "botão Aparência (%s, %s)" % [btn.visible, btn.text])
	_check(pick.text == "É o seu parceiro" and pick.disabled, "parceiro atual: É o seu parceiro (%s)" % pick.text)
	var hp_normal := _stat_value(dex, "Vida")
	btn.emit_signal("pressed")
	_check(int(dex.get("_tab")) == int(dex.get("LOOK_TAB")), "o botão abre a aba Visual")
	var cards: Array = dex.get("_look_cards")
	var looks: Array = dex.call("looks")
	var lit_at := -1
	var plain_at := -1
	for i in looks.size():
		if bool(looks[i]["shiny"]) and str(looks[i]["skin"]) == "":
			lit_at = i
		if not bool(looks[i]["shiny"]) and str(looks[i]["skin"]) == "":
			plain_at = i
	_check(lit_at >= 0 and plain_at >= 0 and bool(looks[lit_at]["own"]), "cartões Normal e Brilhante (liberado)")
	(cards[lit_at] as Button).emit_signal("pressed")
	_check(bool(save.call("partner_shiny")), "um clique no cartão grava o parceiro brilhante")
	_check(bool(dex.get("_view_shiny")) and _hero_path(dex).contains("/s/"), "o herói usa a folha brilhante (%s)" % _hero_path(dex))
	_check((dex.get("_hero_sprite") as CanvasItem).material is ShaderMaterial, "brilho no herói brilhante")
	dex.call("_set_tab", 0)
	var hp_shiny := _stat_value(dex, "Vida")
	_check(hp_normal > 0 and absf(float(hp_shiny) / float(hp_normal) - 1.15) < 0.02, "vida ×1,15 na versão brilhante (%d → %d)" % [hp_normal, hp_shiny])
	_check(pick.text == "É o seu parceiro" and pick.disabled, "a versão não mexe no parceiro (%s)" % pick.text)
	# Outro Pokémon sem brilhante nem skin: sem botão.
	dex.call("_select", 1)
	_check(not btn.visible or (dex.call("looks") as Array).size() > 1, "sem o que escolher, sem botão")
	dex.call("_select", 4)
	_check(bool(dex.get("_view_shiny")), "o parceiro brilhante abre na versão brilhante")
	# Tecla V abre a aba Visual; o cartão Normal volta à versão normal sem trocar de parceiro.
	var e := InputEventKey.new()
	e.pressed = true
	e.keycode = KEY_V
	dex.call("_unhandled_input", e)
	_check(int(dex.get("_tab")) == int(dex.get("LOOK_TAB")), "V abre a aba Visual")
	cards = dex.get("_look_cards")
	(cards[plain_at] as Button).emit_signal("pressed")
	_check(not bool(save.call("partner_shiny")) and int(cfg.dex) == 4, "volta ao normal sem trocar de parceiro")
	dex.call("_set_tab", 0)
	save.call("set_partner_shiny", true)
	title.queue_free()
	await _frames(2)


func _row(dex: Node, n: int) -> Control:
	for row: Button in dex.get("_pool"):
		if row.visible and int(row.get_meta("dex", -1)) == n:
			return row
	return null


func _hero_path(dex: Node) -> String:
	var tex := (dex.get("_hero_sprite") as TextureRect).texture as AtlasTexture
	return tex.atlas.resource_path if tex and tex.atlas else ""


func _stat_value(dex: Node, label: String) -> int:
	for row in (dex.get("_body") as Node).get_children():
		if row is HBoxContainer and row.get_child_count() >= 3 and row.get_child(0) is Label and (row.get_child(0) as Label).text == label:
			return int((row.get_child(2) as Label).text)
	return -1


# ---------------------------------------------------------------- inimigo brilhante

func _wild_part() -> void:
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 5:
		await physics_frame
	scene.get_node("RunDirector").set("state", "stress")
	# Sem golpes do jogador: os tiros e brasas dele criariam e apagariam nós no meio da contagem.
	var player: Node = scene.get_node("Charmander")
	player.set("dev_god", true)
	(player.get_node("MoveBag").get("moves") as Array).clear()
	(player.get_node("MoveBag").get("buffs") as Array).clear()
	var phase: Node = scene.get_node("FaseFacil")
	var sw := load("res://scripts/shiny_wild.gd") as GDScript
	# Aquece os lotes de efeitos (FireFx, Parts) para que a contagem de nós só veja o que é do brilhante.
	ShinyFx.caught(self, Vector2(-4000, -4000))
	await _frames(70)
	var counts: Array[int] = []
	for cycle in 3:
		var before := root.get_tree().get_node_count() - _drops()
		sw.set("force_next", 1)
		var tries := 0
		while get_nodes_in_group("shiny").is_empty() and tries < 200:
			phase.call("_spawn_one")
			tries += 1
		var foes := get_nodes_in_group("shiny")
		_check(foes.size() == 1, "nasceu um brilhante (%d)" % foes.size())
		if _fail != "":
			return
		var e := foes[0] as Node2D
		var aura := e.get_node_or_null("ShinyAura")
		_check(aura != null and aura.get_node_or_null("Halo") != null and aura.get_node_or_null("Sparkles") != null, "halo e estrelinhas")
		var mat := (e.get_node("Sprite") as CanvasItem).material as ShaderMaterial
		_check(mat != null and mat.shader.resource_path.ends_with("shiny_glint.gdshader"), "brilho no material do sprite")
		await _frames(3)
		var hud: Node = scene.get_node_or_null("HUD")
		if hud == null:
			hud = scene.find_child("HUD", true, false)
		_check(hud != null and str(hud.get("banner_tone")) == "shiny" and str(hud.get("banner_text")).contains("brilhante"),
			"aviso no tom shiny (%s)" % (str(hud.get("banner_tone")) if hud else "sem HUD"))
		# A seta da borda (da HUD desde melhorias-treinador, T2) aparece com o brilhante longe da vista e some perto.
		var arrows := scene.get_node("HUD").call("piece", "ShinyArrows") as Control
		e.global_position += Vector2(5000, 0)
		await _frames(2)
		_check(int(arrows.call("arrow_count")) == 1, "seta na borda com o brilhante fora da tela")
		e.global_position = (scene.get_node("Charmander") as Node2D).global_position + Vector2(60, 0)
		await _frames(2)
		_check(int(arrows.call("arrow_count")) == 0, "sem seta com o brilhante na tela")
		e.call("hurt", 1.0e9, "teste")
		await _frames(2)
		_check(root.find_child("ShinyBurst", true, false) != null, "rajada da captura no mundo")
		await _frames(70)
		_check(root.find_child("ShinyBurst", true, false) == null and root.find_child("ShinyAura", true, false) == null,
			"a rajada e o halo somem depois da morte")
		counts.append(root.get_tree().get_node_count() - _drops() - before)
	# A primeira vida pode criar lotes compartilhados sob demanda; da segunda em diante, cada vida e morte volta ao mesmo número.
	_check(counts.size() == 3 and counts[1] == 0 and counts[2] == 0, "sem vazar nós depois da morte do brilhante (%s)" % str(counts))
	sw.set("force_next", 0)
	scene.queue_free()
	await _frames(2)


## Gemas e itens soltos pelo inimigo ao morrer (nós da clareira, não do brilhante).
func _drops() -> int:
	var n := 0
	for node in root.find_children("*", "Node2D", true, false):
		var sc := node.get_script() as Script
		if sc and (sc.resource_path.ends_with("xp_gem.gd") or sc.resource_path.ends_with("pickups.gd")):
			n += 1
	return n


# ---------------------------------------------------------------- gacha ×10

func _gacha_part() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.dex = 4
	cfg.owned = [4] as Array[int]
	cfg.tickets_ten = 1
	var chance0 := float(root.get_node("Balance").get("gacha_shiny_chance"))
	root.get_node("Balance").set("gacha_shiny_chance", 1.0)
	var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
	root.add_child(title)
	await _frames(3)
	title.call("open_gacha")
	await _frames(3)
	var ui: Node = title.get("_gacha")
	ui.call("_spin", 10)
	var items: Array = ui.get("_items")
	_check(items.size() == 10, "dez itens (%d)" % items.size())
	var shiny := 0
	for it: Dictionary in items:
		if bool(it["shiny"]):
			shiny += 1
	_check(shiny == 10, "todos brilhantes com a chance 1 (%d)" % shiny)
	# Deixa a cena andar até o fim (a revelação das dez casas e a melhor no centro).
	var stamp := ui.get("_stamp") as Panel
	var stamp_ok := false
	var guard := 0
	while not bool(ui.get("_done")) and guard < 1200:
		await process_frame
		guard += 1
		if stamp.visible and not stamp_ok:
			var box := stamp.get_theme_stylebox("panel") as StyleBoxFlat
			stamp_ok = (stamp.get_child(0) as Label).text == "NOVO!" and box != null and box.bg_color.is_equal_approx(Color("ffd23f"))
	_check(bool(ui.get("_done")), "a cena do ×10 terminou")
	var slots: Array = ui.get("_slots")
	for i in slots.size():
		var mon := (slots[i] as Dictionary)["mon"] as TextureRect
		var tex := mon.texture as AtlasTexture
		_check(tex != null and tex.atlas.resource_path.contains("/s/"), "casa %d com a miniatura brilhante" % i)
		var tag := str(((slots[i] as Dictionary)["tag"] as Label).text)
		_check(tag == "BRILHANTE!", "casa %d diz BRILHANTE! (%s)" % [i, tag])
	var coin := ui.get("_coin_lbl") as Label
	_check(not (coin.visible and coin.text.contains("REPETIDO")), "sem REPETIDO +0 no brilhante (%s)" % coin.text)
	_check(stamp_ok, "selo NOVO! dourado no brilhante novo")
	root.get_node("Balance").set("gacha_shiny_chance", chance0)
	title.queue_free()
	await _frames(2)


func _finish() -> void:
	if _fail != "":
		push_error(_fail)
		quit(1)
	else:
		print("SHINY_S7_OK")
		quit()
	_done = true


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
