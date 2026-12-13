extends SceneTree

## Maestria na Pokédex (plano 2026-12-09-maestria, seção 8; web menu.js:459-576), em 1280×720, com os dados de exemplo
## de tools/mastery_fixture.gd (só em memória).
## Uso: godot --headless --path . --script res://tools/check_pokedex_mastery.gd
## Confere: linha da lista "MAESTRIA OBTIDA" com a medalha na cor do tipo (Bulbasaur com as duas, Charizard pela linha do
## Charmander), "MAESTRIA x%" com os derrotados sobre a próxima medalha (Ekans, Torchic) e nada para quem não é seu;
## aba Maestria (5ª, [Q] da primeira): Charmander com Fogo no nível do tipo, 3 medalhas, "Maestria máxima" e só o
## temático do 10 aceso; Bulbasaur com Grama e Veneno (secundário "bônus a 60%", medalha do secundário); Torchic com a
## barra a caminho da 1ª medalha e as divisórias nos limiares; quem não é seu, só o aviso; nada estoura em 1280×720:
## teclas de aba, as 8 teclas da faixa de filtros em todos os estados (a do Tipo sem tipo escolhido), os textos da aba.

const Fixture := preload("res://tools/mastery_fixture.gd")

var _scene: Node
var _dex: Node
var _wait := 0
var _step := 0
var _fail := ""


func _initialize() -> void:
	root.size = Vector2i(1280, 720)


func _check(ok: bool, msg: String) -> void:
	if not ok and _fail == "":
		_fail = msg
		push_error(msg)


func _row(dex: int) -> Button:
	for r: Button in _dex.get("_pool"):
		if r.visible and int(r.get_meta("dex", -1)) == dex:
			return r
	return null


func _body() -> Node:
	return _dex.get("_body") as Node


func _text_need(b: Button) -> float:
	var box := b.get_theme_stylebox("normal")
	var w := b.get_theme_font("font").get_string_size(b.text, HORIZONTAL_ALIGNMENT_LEFT, -1, b.get_theme_font_size("font_size")).x
	if b.icon:
		w += float(b.get_theme_constant("icon_max_width")) + (float(b.get_theme_constant("h_separation")) if b.text != "" else 0.0)
	return w + box.content_margin_left + box.content_margin_right


## Textos da aba cabem na tela de dados (sem quebra, o texto inteiro; com quebra, a caixa).
func _tab_fits(what: String) -> void:
	var screen := ((_body().get_parent() as Control).get_parent() as Control).get_global_rect().grow(1.0)
	for n in _body().find_children("*", "Label", true, false):
		var l := n as Label
		if not l.is_visible_in_tree() or l.text == "":
			continue
		var r := l.get_global_rect()
		_check(r.position.x >= screen.position.x and r.end.x <= screen.end.x, "%s: '%s' sai da tela de dados (%s em %s)" % [what, l.text, str(r), str(screen)])
		if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.clip_text:
			_check(l.get_minimum_size().x <= l.size.x + 1.0, "%s: '%s' estoura (%d > %d)" % [what, l.text, int(l.get_minimum_size().x), int(l.size.x)])


func _process(_delta: float) -> bool:
	_wait += 1
	if _wait < 4:
		return false
	match _step:
		0:
			Fixture.fill(self)
			root.get_node("RunConfig").set("seen", [2] as Array[int])
			_scene = (load("res://scenes/title.tscn") as PackedScene).instantiate()
			root.add_child(_scene)
			_step = 1
			_wait = 0
		1:
			_scene.call("open_dex")
			_dex = _scene.get("_dex")
			_dex.call("_select", 4)
			_step = 2
			_wait = 0
		2:
			# Lista.
			var r4 := _row(4)
			_check(r4 != null and (r4.get_node("Maestria") as Label).text == "MAESTRIA OBTIDA" and (r4.get_node("Medalha0") as Control).visible and not (r4.get_node("Medalha1") as Control).visible, "linha do Charmander")
			_check((r4.get_node("Medalha0") as Control).get_meta("tint") == UiIcons.type_color("fire"), "medalha na cor do Fogo")
			var r1 := _row(1)
			_check((r1.get_node("Medalha0") as Control).visible and (r1.get_node("Medalha1") as Control).visible, "Bulbasaur com as duas medalhas")
			_check((r1.get_node("Medalha1") as Control).get_meta("tint") == UiIcons.type_color("poison"), "medalha do secundário na cor do Veneno")
			var r6 := _row(6)
			_check(r6 != null and (r6.get_node("Maestria") as Label).text == "MAESTRIA OBTIDA", "Charizard pela linha do Charmander")
			_check(not (_row(2).get_node("Maestria") as Label).visible, "Ivysaur (só visto) com maestria")
			var lbl := r1.get_node("Maestria") as Label
			_check(r1.get_node("Medalha1").get_global_rect().end.x <= lbl.get_global_rect().end.x - 1.0 and r1.get_node("Medalha0").get_global_rect().position.x > (r1.get_node("Nome") as Label).get_global_rect().end.x, "medalhas fora do lugar na linha")
			_dex.call("_select", 23)
			var r23 := _row(23)
			var want := "MAESTRIA %d%%" % roundi(100.0 * float(Mastery.kills_of(23)) / float(Mastery.next_need(23, false)))
			_check(r23 != null and (r23.get_node("Maestria") as Label).text == want, "Ekans: %s (queria %s)" % [(r23.get_node("Maestria") as Label).text if r23 else "?", want])
			_check(not (r23.get_node("Medalha0") as Control).visible, "Ekans sem medalha")
			# Aba Maestria: [Q] [Q] da primeira aba.
			_dex.call("_select", 4)
			_dex.call("_set_tab", 0)
			var q := InputEventKey.new()
			q.keycode = KEY_Q
			q.pressed = true
			_dex.call("_unhandled_input", q)
			_dex.call("_unhandled_input", q) # a última aba é a Visual (plano skins-e-shinies-do-web, F3); a Maestria vem antes
			_check(int(_dex.get("_tab")) == 4, "[Q] não foi para a Maestria")
			_step = 3
			_wait = 0
		3:
			var prim := _body().find_child("MaestriaPrincipal", true, false)
			_check(prim != null and _body().find_child("MaestriaSecundario", true, false) == null, "Charmander: só o principal")
			_check((prim.find_child("NivelMaestria", true, false) as Label).text == "Nv. %d / 30" % Mastery.level("fire"), "nível do Fogo")
			_check(int((prim.find_child("Medalhas", true, false) as Control).get_meta("count")) == 3, "3 medalhas")
			_check((prim.find_child("ProximaMedalha", true, false) as Label).text == "Maestria máxima", "maestria máxima")
			_check(Mastery.level("fire") >= 10 and Mastery.level("fire") < 20, "premissa: Fogo entre 10 e 19 (%d)" % Mastery.level("fire"))
			_check(bool(prim.find_child("Tematico10", true, false).get_meta("got")) and not bool(prim.find_child("Tematico20", true, false).get_meta("got")) and not bool(prim.find_child("Tematico30", true, false).get_meta("got")), "temáticos acesos")
			_check((prim.find_child("Tematico10", true, false) as Label).text == "Nv. 10 · " + Mastery.perk_label(10, "fire"), "texto do temático: " + (prim.find_child("Tematico10", true, false) as Label).text)
			_tab_fits("Charmander")
			# Bulbasaur: Grama e Veneno.
			_dex.call("_select", 1)
			var sec := _body().find_child("MaestriaSecundario", true, false)
			_check(sec != null, "Bulbasaur sem o secundário")
			var texts: Array[String] = []
			for n in sec.find_children("*", "Label", true, false):
				texts.append((n as Label).text)
			_check(texts.has("VENENO") and texts.has("TIPO SECUNDÁRIO · BÔNUS A 60%"), "secundário: %s" % str(texts))
			_check(int((sec.find_child("Medalhas", true, false) as Control).get_meta("count")) == Mastery.medals(1).y, "medalhas do secundário")
			_check((sec.find_child("Tematico10", true, false) as Label).text.ends_with("(a 60%)"), "temático do secundário a 60%")
			_tab_fits("Bulbasaur")
			# Torchic: a caminho da 1ª medalha.
			_dex.call("_select", 255)
			var t := _body().find_child("MaestriaPrincipal", true, false)
			var m := Mastery.marks(255, false)
			_check((t.find_child("ProximaMedalha", true, false) as Label).text == "Próxima medalha: %s" % MasteryKit.count_text(Mastery.kills_of(255), int((m["marks"] as Array)[0])), "próxima medalha do Torchic")
			var bar := t.find_child("BarraMaestria", true, false) as Control
			_check(absf(float(bar.get_meta("frac")) - float(Mastery.kills_of(255)) / float((m["marks"] as Array)[2])) < 0.001, "barra do Torchic")
			_tab_fits("Torchic")
			# Quem não é seu (Ivysaur, só visto).
			_dex.call("_select", 2)
			var only := _body().find_children("*", "Label", true, false)
			_check(only.size() == 2 and (only[1] as Label).text.begins_with("A maestria aparece"), "não possuído")
			_dex.call("_select", 4)
			_step = 4
			_wait = 0
		4:
			# Teclas de aba dentro da metade esquerda (a tela principal não alarga).
			var keys: Array = _dex.get("_tab_keys")
			var screen := (_dex.get("_screen") as Control).get_global_rect()
			var last := keys[keys.size() - 1] as Button
			_check(last.get_global_rect().end.x <= screen.end.x + 1.0, "aba Maestria sai da metade esquerda (%d > %d)" % [int(last.get_global_rect().end.x), int(screen.end.x)])
			_check(screen.end.x < (_dex.get("_right_body") as Control).get_global_rect().position.x, "a metade esquerda invadiu a direita")
			for k: Button in keys:
				_check(_text_need(k) <= k.size.x + 0.5, "aba '%s' corta" % k.text)
			# Faixa de filtros: nenhuma tecla corta o texto (Situação, Maestria e Ordem em todos os estados).
			for st in 3:
				_dex.set("_f_status", st)
				_dex.set("_f_mastery", st)
				_dex.set("_f_sort", st)
				_dex.call("_paint_filters")
				for b: Button in [_dex.get("_key_status"), _dex.get("_key_type"), _dex.get("_key_shiny"), _dex.get("_key_mastery"), _dex.get("_key_roots"), _dex.get("_key_sort"), _dex.get("_key_clear")]:
					_check(_text_need(b) <= b.size.x + 0.5, "tecla '%s' corta (%d > %d)" % [b.text, int(_text_need(b)), int(b.size.x)])
			var bar := _dex.get("_filter_bar") as Control
			_check(bar.get_global_rect().end.x <= (_dex.get("_search") as Control).get_global_rect().end.x + 1.0, "faixa de filtros mais larga que a busca")
			_dex.set("_f_status", 0)
			_dex.set("_f_mastery", 0)
			_dex.set("_f_sort", 0)
			_dex.call("_apply_filters")
			if _fail == "":
				print("check_pokedex_mastery: OK")
			else:
				print("check_pokedex_mastery: FALHOU: " + _fail)
			quit(0 if _fail == "" else 1)
			return true
	return false
