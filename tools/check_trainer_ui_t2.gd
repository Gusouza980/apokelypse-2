extends SceneTree

## Visual das melhorias do Treinador (plano 2026-12-08-melhorias-treinador, T2):
## - Tenda, aba Treinador: 26 fichas (baus-e-mapa-do-tesouro; Bolsa grande e Faro de tesouro, itens A4; Bolsos de objeto, B5; Caçador de fendas, captura-de-lendarios); Mão experiente no gacha e Olho de águia com nome, cor e ícone
##   próprios (ícone diferente do de todas as outras fichas das duas abas); "Seu bônus" com "+15% BOLA MELHOR", "+180 PX DE AVISO",
##   "+15% BOLA MELHOR" e "+180 PX DE AVISO" sem se sobrepor nem passar da ficha; a aba rola até a última ficha.
## - Gacha: os "SAI %" das 4 bolas seguem GachaRoll.ball_weights (50/30/18/2 sem a Mão; 35/35/23/7 no nível 5) e o
##   texto com casa decimal só quando o peso não é inteiro.
## - Seta de brilhante: nenhuma sem brilhante e com brilhante na tela; uma, na borda (margem 34, faixa de cima 60 e de
##   baixo 70) com brilhante fora da tela; com Olho de águia margem 42, escala 1,25 e ícone 30. Posição calculada,
##   sem captura de tela.
## Uso: godot --headless --path . --script res://tools/check_trainer_ui_t2.gd (sem --fixed-fps: espera quadros reais)

const ArrowScript := preload("res://scripts/hud_shiny_arrows.gd")
const GachaUi := preload("res://scripts/gacha_ui.gd")
const GachaRoll := preload("res://scripts/gacha_roll.gd")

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
	var save: Node = root.get_node("SaveGame")
	save.call("use_memory_defaults")
	await _tent(save)
	await _gacha(save)
	await _arrow(save)
	if _fail != "":
		push_error(_fail)
		print("ERROR: %s" % _fail)
		quit(1)
	else:
		print("TRAINER_UI_T2_OK")
		quit(0)
	_done = true


func _tent(save: Node) -> void:
	var data: Dictionary = save.call("data")
	data["coins"] = 50000
	data["tupg"] = {"gachaball": 5, "eye": 2}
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
	var want := {"gachaball": "MÃO EXPERIENTE NO GACHA", "eye": "OLHO DE ÁGUIA"}
	var now := {"gachaball": "AGORA    +15%", "eye": "AGORA    +180 px"}
	# Ícones de todas as fichas das duas abas: os três novos não repetem nenhum.
	var up: Node = root.get_node("Upgrades")
	var others := {}
	for kind: String in ["poke", "trainer"]:
		for id: String in up.call("ids", kind):
			if kind == "trainer" and want.has(id):
				continue
			others[UiIcons.upgrade_icon(id, kind).get_image().get_data()] = "%s/%s" % [kind, id]
	var mine := {}
	var accents := {}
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
		var accent: Color = ui.call("_accent_of", "trainer", id)
		_check(accent != Color("ffd23f") and not accents.has(accent), "cor de %s não é própria: %s" % [id, accent])
		accents[accent] = id
	# Seu bônus: os três textos, cada um com o valor antes do nome e dentro da ficha lateral.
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
	_check(bonus == ["+15% BOLA MELHOR", "+180 PX DE AVISO"], "Seu bônus: %s" % str(bonus))
	# A aba rola: a última ficha nova (com o foco) fica à vista dentro do quadro.
	_check(int((ui.get("_row_count") as Dictionary)["trainer"]) == 13 and int((ui.get("_fit_rows") as Dictionary)["trainer"]) < 13,
		"a aba Treinador devia rolar: %s linhas, %s à vista" % [(ui.get("_row_count") as Dictionary)["trainer"], (ui.get("_fit_rows") as Dictionary)["trainer"]])
	var last := cards[cards.size() - 1] as Control
	(last.get_meta("button") as Button).grab_focus()
	await _frames(30)
	var view := (ui.get("_view") as Control).get_global_rect().grow(1.0)
	_check(view.encloses(last.get_global_rect()) and last.visible, "a última ficha do Treinador não ficou à vista ao receber o foco")
	title.queue_free()
	await _frames(3)


func _gacha(save: Node) -> void:
	var data: Dictionary = save.call("data")
	_check(GachaUi.odds_text(35.0) == "35%" and GachaUi.odds_text(26.6667) == "26,7%" and GachaUi.odds_text(3.333) == "3,3%",
		"odds_text: %s %s %s" % [GachaUi.odds_text(35.0), GachaUi.odds_text(26.6667), GachaUi.odds_text(3.333)])
	for lvl in [0, 5]:
		data["tupg"] = {"gachaball": lvl}
		var title := (load("res://scenes/title.tscn") as PackedScene).instantiate()
		root.add_child(title)
		await _frames(5)
		title.call("open_gacha")
		await _frames(5)
		var gacha: Node = title.get("_gacha")
		var weights := GachaRoll.ball_weights(self)
		var got: Array[String] = []
		var expect: Array[String] = []
		var sum := 0.0
		for r in 4:
			got.append(((gacha.get("_sai") as Array)[r] as Label).text)
			expect.append("SAI %s" % GachaUi.odds_text(weights[r]))
			sum += weights[r]
		_check(got == expect, "SAI no nível %d: %s (esperado %s)" % [lvl, str(got), str(expect)])
		_check(is_equal_approx(sum, 100.0), "os pesos não somam 100: %s" % sum)
		var want: Array[String] = ["SAI 50%", "SAI 30%", "SAI 18%", "SAI 2%"]
		if lvl == 5:
			want = ["SAI 35%", "SAI 35%", "SAI 23%", "SAI 7%"]
		_check(got == want, "SAI no nível %d: %s" % [lvl, str(got)])
		title.queue_free()
		await _frames(3)


func _arrow(save: Node) -> void:
	(save.call("data") as Dictionary)["tupg"] = {}
	var scene := (load("res://scenes/slice_clearing.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	for k in 5:
		await physics_frame
	scene.get_node("Charmander").set("dev_god", true)
	var arrows := scene.get_node("HUD").call("piece", "ShinyArrows") as Control
	_check(arrows != null, "a HUD não tem a peça ShinyArrows")
	if arrows == null:
		return
	var up: Node = root.get_node("Upgrades")
	up.set("run_eye", 0)
	await _frames(3)
	_check(int(arrows.call("arrow_count")) == 0, "seta sem brilhante")
	var player := scene.get_node("Charmander") as Node2D
	var foe := Node2D.new()
	scene.add_child(foe)
	foe.add_to_group("shiny")
	# Na tela: nenhuma seta.
	foe.global_position = player.global_position + Vector2(40, 0)
	await _frames(3)
	_check(int(arrows.call("arrow_count")) == 0, "seta com o brilhante na tela")
	# Fora da tela, à direita e um pouco acima: seta na borda direita, na altura dele.
	foe.global_position = player.global_position + Vector2(4000, -30)
	await _frames(3)
	var size := arrows.get_viewport_rect().size
	var s := arrows.get_viewport().get_canvas_transform() * foe.global_position
	_check(int(arrows.call("arrow_count")) == 1, "seta com o brilhante fora da tela: %d" % int(arrows.call("arrow_count")))
	var want := Vector2(size.x - 34.0, clampf(s.y, 34.0 + 60.0, size.y - 34.0 - 70.0))
	var got: Vector2 = arrows.call("arrow_at", 0)
	_check(got.distance_to(want) < 0.5, "seta à direita em %s (esperado %s)" % [got, want])
	_check(is_equal_approx(float(arrows.call("arrow_scale")), 1.0) and is_equal_approx(float(arrows.call("icon_size")), 24.0), "tamanho da seta sem Olho")
	# Bem acima e à esquerda: canto de cima, abaixo do cartão (faixa de 60 px).
	foe.global_position = player.global_position + Vector2(-5000, -5000)
	await _frames(3)
	got = arrows.call("arrow_at", 0)
	_check(got.distance_to(Vector2(34.0, 94.0)) < 0.5, "seta no canto de cima em %s" % got)
	# Olho de águia: margem 42, escala 1,25, ícone 30.
	up.set("run_eye", 2)
	foe.global_position = player.global_position + Vector2(4000, -30)
	await _frames(3)
	s = arrows.get_viewport().get_canvas_transform() * foe.global_position
	want = Vector2(size.x - 42.0, clampf(s.y, 42.0 + 60.0, size.y - 42.0 - 70.0))
	got = arrows.call("arrow_at", 0)
	_check(got.distance_to(want) < 0.5, "seta com Olho em %s (esperado %s)" % [got, want])
	_check(is_equal_approx(float(arrows.call("arrow_scale")), 1.25) and is_equal_approx(float(arrows.call("icon_size")), 30.0), "tamanho da seta com Olho")
	# Fica abaixo da tela de subida de nível e da pausa (camadas 20 e 55).
	var layer := (scene.get_node("HUD") as CanvasLayer).layer
	_check(layer < (scene.get_node("LevelUI") as CanvasLayer).layer, "a HUD (camada %d) desenha por cima da subida de nível" % layer)
	# O brilhante sai: a seta some.
	foe.queue_free()
	await _frames(3)
	_check(int(arrows.call("arrow_count")) == 0, "a seta ficou depois de o brilhante sair")
	up.set("run_eye", 0)
	scene.queue_free()
	await _frames(3)
