extends Control

## Menu da tela inicial sobre o acampamento (plano acampamento-inicio): barra de abas no topo,
## painel da aba à direita e rodapé com dicas de controle. Só UI: quem decide o que cada
## escolha faz é title_screen.gd, pelos sinais.

signal tab_changed(tab: String)
## "Partir": abre o mapa-múndi (a dificuldade e o local se escolhem lá; plano kanto, K1).
signal depart_requested
## "Insígnias" (aba Jogar): abre o estojo de insígnias (plano kanto, K4).
signal badges_requested
signal dex_requested
## Atalho da placa do parceiro: a aba Visual da Pokédex, já no parceiro (plano skins-e-shinies-do-web, F3).
signal looks_requested
signal gacha_requested
## Abrir a tela de Traits (plano 2026-12-09-traits).
signal traits_requested
## Abrir a tela de Álbum TCG (plano 2026-12-09-album-tcg).
signal tcg_requested
## Abrir a tela Social (plano 2026-12-13-online-profile).
signal social_requested
## Abrir a Tenda de Pesquisa (a tela das melhorias; plano hud-melhorias).
signal upgrades_requested
## Abrir a tela de Maestria (plano maestria).
signal mastery_requested
## Abrir a Loja Kecleon (`tab` "shop") ou a Mochila ("bag") (plano loja-kecleon).
signal shop_requested(tab: String)
signal quit_requested
## Ajustes → Importar partida do web (plano 2026-12-13-importar-partida-web): o título abre o seletor de arquivo.
signal web_import_requested
## Diário (plano diario-missoes, T3): pegar o prêmio de uma missão e trocar uma diária.
signal claim_requested(is_weekly: bool, index: int)
signal reroll_requested(index: int)

const TABS: Array[String] = ["play", "collection", "progress", "market", "journal"]
const TAB_LABELS := {
	"play": "Jogar",
	"collection": "Coleção",
	"progress": "Progresso",
	"market": "Mercado",
	"journal": "Diário",
	"settings": "Ajustes",
}
## Abas internas do Progresso (plano melhorias, T3).
const BAD := Color("ff8a7a")
const SocialStyle := preload("res://scripts/online/social_style.gd")
const SOCIAL_SUB := "Perfil, vitrine de cartas, amigos e trocas."
const JOURNAL_KINDS: Array[Array] = [["missions", "Missões"], ["achievements", "Conquistas"]]
## Medalhas das conquistas (tier 1 bronze, 2 prata, 3 ouro).
const MEDALS: Array[Color] = [Color("c98a4b"), Color("c9d2dc"), Color("ffd23f")]
const BAR_W := 148.0
const SOON := {}
## Ajustes (chave do GameSettings, título, explicação), na ordem do painel.
const SETTING_ROWS: Array[Array] = preload("res://scripts/game_settings.gd").ROWS
## Altura das linhas de Ajustes para manter a saída acima do rodapé em 720p.
const SETTING_ROW_H := 48.0
## Células do painel de recordes: chave e legenda (js/ui/menu.js:107-110).
const RECORD_CELLS: Array[Array] = [["runs", "Partidas"], ["best_time", "Melhor tempo"], ["best_level", "Melhor nível"], ["kills", "Derrotados"]]
const PAD_DEADZONE := 0.5
const BAR_H := 52.0
const STATIONS := {
	"play": "campfire", "collection": "gacha_machine", "progress": "tent_research",
	"market": "stall_kecleon", "journal": "notice_board_new",
}
const HEADINGS := {
	"play": "Expedição", "collection": "Coleção", "progress": "Pesquisa",
	"market": "Mercado", "journal": "Diário", "settings": "Ajustes",
}
## Painel da aba na tela de referência (1280 × 720): preso à direita; os altos esticam com a altura.
const PANEL_RECT := Rect2(824, 72, 432, 592)
const BASE := Vector2(1280, 720)
const INK := Color("f4ecd8")
const INK_SOFT := Color("bdd3c7")
const GOLD := Color("ffd23f")

var _daily: Button
var _route: HBoxContainer

var tab := "play"
## Último dispositivo usado foi controle (troca as dicas do rodapé).
var pad := false
var _resolution_btn: Button
var _tickets := Vector2i.ZERO
var _coins := 0
## Progresso: aba interna aberta, linhas por (kind, id) e textos do cabeçalho.
## Diário: aba interna, linhas de missão ("daily/0", "weekly/1") e de conquista (id).
var journal_kind := "missions"
var _journal_lists: Dictionary = {}
var _journal_buttons: Dictionary = {}
var _mission_rows: Dictionary = {}
var _ach_rows: Dictionary = {}
var _upgrade_sub: Label
var _mastery_sub: Label
var _shop_sub: Label
var _bag_sub: Label
var _journal_scroll: ScrollContainer
var _journal_note: Label
var _last_mission := ""
var _records: Dictionary = {}
## Aba para onde Esc/F1 voltam ao sair de Ajustes.
var _before_settings := "play"

var _bold: Font
var _tab_buttons: Dictionary = {}
var _settings_btn: Button
var _panels: Dictionary = {}
var _depart: Button
var _region_sub: Label
var _badges_btn: Button
var _partner_name: Label
var _chips: HBoxContainer
var _looks_btn: Button
var _footer: Label
var _plaque: PanelContainer
var _type_colors: Dictionary = {}


func _ready() -> void:
	_bold = load("res://assets/fonts/Silkscreen-Bold.ttf")
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/type_color.json"))
	if parsed is Dictionary:
		_type_colors = parsed
	_ensure_actions()
	_build_bar()
	_build_panels()
	_build_footer()
	select("play")


## Q/E e LB/RB trocam de aba; F1/Start abre Ajustes. Registradas aqui (e não no
## project.godot) para a tela inicial não depender de configuração externa.
func _ensure_actions() -> void:
	_add_action("ui_tab_prev", KEY_Q, JOY_BUTTON_LEFT_SHOULDER)
	_add_action("ui_tab_next", KEY_E, JOY_BUTTON_RIGHT_SHOULDER)
	_add_action("ui_settings", KEY_F1, JOY_BUTTON_START)


func _add_action(action: String, key: Key, pad: JoyButton) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	var k := InputEventKey.new()
	k.physical_keycode = key
	InputMap.action_add_event(action, k)
	var j := InputEventJoypadButton.new()
	j.button_index = pad
	InputMap.action_add_event(action, j)


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_tab_prev"):
		step(-1)
	elif event.is_action_pressed("ui_tab_next"):
		step(1)
	elif event.is_action_pressed("ui_settings"):
		select(_before_settings if tab == "settings" else "settings")
	elif event.is_action_pressed("ui_cancel") and tab == "settings":
		select(_before_settings)
	else:
		return
	get_viewport().set_input_as_handled()


## Anda `dir` abas (com volta). Em Ajustes, volta para a primeira/última.
func step(dir: int) -> void:
	var at := TABS.find(tab)
	if at < 0:
		at = 0 if dir > 0 else TABS.size() - 1
	else:
		at = posmod(at + dir, TABS.size())
	select(TABS[at])


func select(id: String) -> void:
	if not _panels.has(id):
		return
	Sfx.ui(Sfx.SELECT)
	if id == "settings" and tab != "settings":
		_before_settings = tab
	tab = id
	for key: String in _panels.keys():
		(_panels[key] as Control).visible = key == id
	_paint_tabs()
	_focus_panel()
	tab_changed.emit(id)


func show_partner(mon: Dictionary) -> void:
	_partner_name.text = str(mon.get("name", "Charmander"))
	for child in _chips.get_children():
		child.queue_free()
	for typ in mon.get("types", []):
		var id := str(typ)
		var chip := PanelContainer.new()
		var box := _flat(type_color(id), Color(1, 1, 1, 0.35), 1, 6)
		box.content_margin_left = 8
		box.content_margin_right = 8
		box.content_margin_top = 2
		box.content_margin_bottom = 2
		chip.add_theme_stylebox_override("panel", box)
		var label := Label.new()
		label.text = type_name(id)
		label.add_theme_font_size_override("font_size", 12)
		label.add_theme_color_override("font_color", Color("102323") if type_color(id).get_luminance() > 0.3 else Color.WHITE)
		chip.add_child(label)
		_chips.add_child(chip)
	var types: Array = mon.get("types", [])
	var edge := type_color(str(types[0])) if not types.is_empty() else GOLD
	var wood := _flat(Color("203e38"), edge, 0, 2)
	wood.set_content_margin_all(7)
	wood.border_width_left = 4
	wood.shadow_color = Color(0, 0, 0, 0.4)
	wood.shadow_size = 2
	_plaque.add_theme_stylebox_override("panel", wood)


## Atalho de aparência na placa: só aparece se o parceiro tem o que escolher (`total` > 1); `have` = quantas ele já tem.
func set_partner_looks(have: int, total: int) -> void:
	if _looks_btn == null:
		return
	_looks_btn.visible = total > 1
	_looks_btn.text = "Visual %d/%d" % [have, total]


func set_tickets(single: int, ten: int) -> void:
	_tickets = Vector2i(single, ten)
	_paint_footer()


func set_coins(amount: int) -> void:
	_coins = amount
	_paint_footer()


## Painel de recordes do web (js/ui/menu.js:107-110): runs, melhor tempo, melhor nível e
## derrotados. `best_time` em segundos.
func set_records(runs: int, best_time: int, best_level: int, total_kills: int) -> void:
	var values := {
		"runs": str(runs),
		"best_time": "%d:%02d" % [best_time / 60, best_time % 60],
		"best_level": str(best_level),
		"kills": _thousands(total_kills),
	}
	for key: String in values.keys():
		(_records[key] as Label).text = str(values[key])


static func _thousands(n: int) -> String:
	var digits := str(n)
	var out := ""
	var count := 0
	for i in range(digits.length() - 1, -1, -1):
		out = digits[i] + out
		count += 1
		if count % 3 == 0 and i > 0:
			out = "." + out
	return out


## Cada segmento representa um local da região, independente da ordem de vitória.
func set_region_summary(text: String, won: int, total: int) -> void:
	_region_sub.text = text
	if _route.get_child_count() != total:
		for child in _route.get_children():
			child.free()
		for i in total:
			var segment := ColorRect.new()
			segment.size_flags_horizontal = SIZE_EXPAND_FILL
			segment.custom_minimum_size.y = 5
			_route.add_child(segment)
	for i in total:
		(_route.get_child(i) as ColorRect).color = Color("78dca6") if i < won else Color("39534d")


## Legenda do botão "Insígnias": contagem e o marco de conjunto mais alto ativo (ou o próximo).
func set_badges_summary(text: String) -> void:
	(_badges_btn.get_node("Sub") as Label).text = text


func type_color(typ: String) -> Color:
	if _type_colors.has(typ):
		return Color(str(_type_colors[typ]))
	return Color("ff7b3d")


static func type_name(typ: String) -> String:
	var names: Dictionary = {
		"fire": "Fogo", "water": "Água", "grass": "Grama", "electric": "Elétrico",
		"psychic": "Psíquico", "poison": "Veneno", "ground": "Terra", "flying": "Voador",
		"bug": "Inseto", "rock": "Pedra", "ice": "Gelo", "fighting": "Lutador",
		"ghost": "Fantasma", "dragon": "Dragão", "fairy": "Fada", "steel": "Aço",
		"dark": "Noturno", "normal": "Normal",
	}
	return str(names.get(typ, typ))


func _hints() -> String:
	if pad:
		return "LB / RB  trocar aba     Direcional  escolher     A  confirmar     B  voltar     Start  ajustes"
	return "Q / E  trocar aba     Setas  escolher     Enter  confirmar     Esc  voltar     F1  ajustes"


## O rodapé mostra os botões do último dispositivo usado (teclado/mouse ou controle).
func _input(event: InputEvent) -> void:
	var now := pad
	if event is InputEventJoypadButton:
		now = true
	elif event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > PAD_DEADZONE:
		now = true
	elif event is InputEventKey or event is InputEventMouseButton:
		now = false
	if now != pad:
		pad = now
		_paint_footer()


func _paint_footer() -> void:
	_footer.text = _hints() + "      Moedas: %s   ·   Tickets: %d   ·   ×10: %d" % [_thousands(_coins), _tickets.x, _tickets.y]


# ---------------------------------------------------------------- construção

func _build_bar() -> void:
	var bar := ColorRect.new()
	bar.color = Color(0.03, 0.04, 0.06, 0.78)
	bar.anchor_right = 1.0
	bar.offset_bottom = BAR_H
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bar)
	var logo := TextureRect.new()
	logo.texture = load("res://assets/ui/logo.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	logo.position = Vector2(16, 4)
	logo.size = Vector2(142, 44)
	logo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(logo)
	var row := HBoxContainer.new()
	_pin(row, Rect2(250, 6, 780, 40), Vector2(0.5, 0.0))
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 6)
	add_child(row)
	row.add_child(_key_hint("Q"))
	for id in TABS:
		var b := Button.new()
		b.name = "Aba_" + id
		b.text = str(TAB_LABELS[id])
		b.custom_minimum_size = Vector2(138, 40)
		b.icon = load("res://assets/camp/%s.png" % STATIONS[id])
		b.expand_icon = true
		b.texture_filter = TEXTURE_FILTER_NEAREST
		b.add_theme_constant_override("icon_max_width", 30)
		b.add_theme_constant_override("h_separation", 6)
		b.focus_mode = FOCUS_NONE
		b.add_theme_font_override("font", _bold)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(select.bind(id))
		row.add_child(b)
		_tab_buttons[id] = b
	row.add_child(_key_hint("E"))
	_settings_btn = Button.new()
	_settings_btn.name = "Aba_settings"
	_settings_btn.text = "Ajustes"
	_pin(_settings_btn, Rect2(1140, 6, 124, 40), Vector2(1.0, 0.0))
	_settings_btn.focus_mode = FOCUS_NONE
	_settings_btn.add_theme_font_override("font", _bold)
	_settings_btn.add_theme_font_size_override("font_size", 14)
	_settings_btn.pressed.connect(select.bind("settings"))
	add_child(_settings_btn)
	_tab_buttons["settings"] = _settings_btn


## Põe `c` onde `r` fica na tela de referência, presa ao ponto `anchor` da tela (0 a 1).
static func _pin(c: Control, r: Rect2, anchor: Vector2) -> void:
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = r.position.x - BASE.x * anchor.x
	c.offset_top = r.position.y - BASE.y * anchor.y
	c.offset_right = r.end.x - BASE.x * anchor.x
	c.offset_bottom = r.end.y - BASE.y * anchor.y


func _key_hint(key: String) -> Label:
	var l := Label.new()
	l.text = key
	l.custom_minimum_size = Vector2(28, 40)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", INK_SOFT)
	return l


## `tall`: o painel ocupa a altura toda (Diário, Ajustes); os outros encolhem até o conteúdo.
func _panel_shell(id: String, tall: bool = false) -> VBoxContainer:
	var shell := PanelContainer.new()
	shell.name = "Painel_" + id
	var bounds := PANEL_RECT if tall else Rect2(PANEL_RECT.end.x - 374, PANEL_RECT.position.y, 374, 0)
	_pin(shell, bounds, Vector2(1.0, 0.0))
	if tall:
		shell.anchor_bottom = 1.0
		shell.offset_bottom = PANEL_RECT.end.y - BASE.y
	var box := _flat(Color("102323fa"), Color("bb9458"), 2, 3)
	box.border_width_bottom = 5
	box.shadow_color = Color("050e12bc")
	box.shadow_size = 5
	box.shadow_offset = Vector2(0, 3)
	box.set_content_margin_all(14)
	shell.add_theme_stylebox_override("panel", box)
	add_child(shell)
	_panels[id] = shell
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 7)
	shell.add_child(col)
	var heading := Label.new()
	heading.text = HEADINGS[id]
	heading.add_theme_font_override("font", _bold)
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", GOLD)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	col.add_child(header)
	header.add_child(heading)
	var line := ColorRect.new()
	line.color = Color("826d45")
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	line.size_flags_vertical = SIZE_SHRINK_CENTER
	line.custom_minimum_size.y = 2
	header.add_child(line)
	if STATIONS.has(id):
		var emblem := TextureRect.new()
		emblem.texture = load("res://assets/camp/%s.png" % STATIONS[id])
		emblem.texture_filter = TEXTURE_FILTER_NEAREST
		emblem.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		emblem.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		emblem.custom_minimum_size = Vector2(48, 36)
		header.add_child(emblem)
	return col


func _build_panels() -> void:
	_build_play()
	_build_collection()
	_build_progress()
	_build_journal()
	_build_market()
	for id: String in SOON.keys():
		var col := _panel_shell(id)
		col.add_child(_text(str(SOON[id]), 15, INK))
		var soon := _text("Em breve", 18, GOLD)
		soon.add_theme_font_override("font", _bold)
		col.add_child(soon)
	_build_settings()


func _build_play() -> void:
	var col := _panel_shell("play")
	# Placa de madeira do parceiro; a borda pega a cor do primeiro tipo (como o palco do web).
	_plaque = PanelContainer.new()
	_plaque.name = "Placa"
	col.add_child(_plaque)
	var who := HBoxContainer.new()
	who.add_theme_constant_override("separation", 10)
	_plaque.add_child(who)
	_partner_name = Label.new()
	_partner_name.add_theme_font_override("font", _bold)
	_partner_name.add_theme_font_size_override("font_size", 16)
	_partner_name.clip_text = true
	_partner_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_partner_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_partner_name.add_theme_color_override("font_color", INK)
	who.add_child(_partner_name)
	_chips = HBoxContainer.new()
	_chips.add_theme_constant_override("separation", 6)
	who.add_child(_chips)
	# Aparência do parceiro (brilhante e skins): um clique leva à aba Visual da Pokédex com ele escolhido.
	_looks_btn = Button.new()
	_looks_btn.name = "Aparencia"
	_looks_btn.text = "Visual"
	_looks_btn.icon = UiIcons.stat_icon("outfit")
	_looks_btn.tooltip_text = "Trocar a aparência do parceiro (brilhante e skins)."
	_looks_btn.custom_minimum_size = Vector2(0, 26)
	_looks_btn.add_theme_constant_override("h_separation", 5)
	_looks_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_ghost(_looks_btn, 11)
	for which in ["normal", "hover", "pressed", "focus"]:
		var box := (_looks_btn.get_theme_stylebox(which) as StyleBoxFlat).duplicate() as StyleBoxFlat
		box.content_margin_left = 7
		box.content_margin_right = 8
		box.set_corner_radius_all(6)
		_looks_btn.add_theme_stylebox_override(which, box)
	_looks_btn.visible = false
	_looks_btn.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		looks_requested.emit())
	who.add_child(_looks_btn)
	col.add_child(_build_records())
	_region_sub = _text("", 14, INK)
	_region_sub.name = "ResumoRegiao"
	col.add_child(_region_sub)
	_route = HBoxContainer.new()
	_route.add_theme_constant_override("separation", 3)
	col.add_child(_route)
	# Estojo de insígnias (plano kanto, K4): mora junto do resumo de Kanto, acima do "Partir".
	_badges_btn = _option("Insígnias", "")
	_badges_btn.name = "Insignias"
	_badges_btn.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		badges_requested.emit())
	col.add_child(_badges_btn)
	_daily = _option("Missões diárias", "")
	_daily.name = "Diarias"
	_daily.pressed.connect(func() -> void:
		show_journal_kind("missions")
		select("journal"))
	col.add_child(_daily)
	_depart = Button.new()
	_depart.name = "Partir"
	_depart.text = "Partir"
	_depart.custom_minimum_size = Vector2(0, 46)
	_gold(_depart, 18)
	_depart.pressed.connect(func() -> void:
		Sfx.ui(Sfx.CONFIRM)
		depart_requested.emit())
	col.add_child(_depart)


func _build_records() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "Recordes"
	row.add_theme_constant_override("separation", 6)
	for pair: Array in RECORD_CELLS:
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		var box := _flat(Color("0b191b"), Color("0b191b"), 0, 0)
		box.set_content_margin_all(3)
		cell.add_theme_stylebox_override("panel", box)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		cell.add_child(col)
		var value := Label.new()
		value.name = "Recorde_" + str(pair[0])
		value.text = "0"
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.add_theme_font_override("font", _bold)
		value.add_theme_font_size_override("font_size", 13)
		value.add_theme_color_override("font_color", GOLD)
		col.add_child(value)
		var caption := Label.new()
		caption.text = str(pair[1])
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.add_theme_font_size_override("font_size", 11)
		caption.add_theme_color_override("font_color", INK_SOFT)
		col.add_child(caption)
		_records[str(pair[0])] = value
		row.add_child(cell)
	return row


func _build_progress() -> void:
	var col := _panel_shell("progress")
	col.add_child(_text("Melhorias permanentes, compradas com moedas.", 14, INK_SOFT))
	var tent := _option("Tenda de Pesquisa", "")
	tent.name = "Tenda"
	tent.pressed.connect(func() -> void: upgrades_requested.emit())
	col.add_child(tent)
	_upgrade_sub = tent.get_node("Sub") as Label
	# Maestria (plano maestria): níveis por tipo ganhos com as medalhas dos Pokémon.
	var mastery := _option("Maestria", "")
	mastery.name = "Maestria"
	mastery.pressed.connect(func() -> void: mastery_requested.emit())
	col.add_child(mastery)
	_mastery_sub = mastery.get_node("Sub") as Label


## Mercado (plano loja-kecleon): a Loja Kecleon e a Mochila. A Loja da Mimikyu (evento de Halloween do web) não existe.
func _build_market() -> void:
	var col := _panel_shell("market")
	var shop := _option("Loja Kecleon", "")
	shop.name = "Loja"
	shop.pressed.connect(func() -> void: shop_requested.emit("shop"))
	col.add_child(shop)
	_shop_sub = shop.get_node("Sub") as Label
	var bag := _option("Mochila", "")
	bag.name = "Mochila"
	bag.pressed.connect(func() -> void: shop_requested.emit("bag"))
	col.add_child(bag)
	_bag_sub = bag.get_node("Sub") as Label


func set_market_summary(shop: String, bag: String) -> void:
	_shop_sub.text = shop
	_bag_sub.text = bag


## O resumo do Progresso: o parceiro, os pontos da linha dele e as moedas (a Tenda de Pesquisa tem o resto).
func set_upgrades_summary(partner_name: String, points: Vector2i) -> void:
	_upgrade_sub.text = "%s · %d / %d pontos · %s moedas" % [partner_name, points.x, points.y, _thousands(_coins)]


## Subtítulo da Maestria: "N / 540 níveis · M medalhas".
func set_mastery_summary(levels: int, top: int, medals: int) -> void:
	_mastery_sub.text = "%d / %d níveis · %s medalha%s" % [levels, top, _thousands(medals), "" if medals == 1 else "s"]


func _build_journal() -> void:
	var col := _panel_shell("journal", true)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	col.add_child(tabs)
	for pair: Array in JOURNAL_KINDS:
		var b := Button.new()
		b.name = "Diario_" + str(pair[0])
		b.text = str(pair[1])
		b.custom_minimum_size = Vector2(130, 34)
		b.add_theme_font_override("font", _bold)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(show_journal_kind.bind(str(pair[0])))
		tabs.add_child(b)
		_journal_buttons[str(pair[0])] = b
	var scroll := ScrollContainer.new()
	scroll.name = "RolagemDiario"
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	_journal_scroll = scroll
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(stack)
	for pair: Array in JOURNAL_KINDS:
		var list := VBoxContainer.new()
		list.name = "ListaDiario_" + str(pair[0])
		list.size_flags_horizontal = SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 6)
		stack.add_child(list)
		_journal_lists[str(pair[0])] = list
	_journal_note = _text("", 13, INK_SOFT)
	_journal_note.name = "AvisoDiario"
	col.add_child(_journal_note)
	show_journal_kind("missions")


func show_journal_kind(kind: String) -> void:
	journal_kind = kind
	for key: String in _journal_lists.keys():
		(_journal_lists[key] as Control).visible = key == kind
	for key: String in _journal_buttons.keys():
		var on := key == kind
		var b: Button = _journal_buttons[key]
		b.add_theme_stylebox_override("normal", _flat(Color("364332") if on else Color(0, 0, 0, 0), GOLD if on else Color(1, 1, 1, 0.25), 2, 6))
		b.add_theme_stylebox_override("hover", _flat(Color(1, 1, 1, 0.08), GOLD if on else Color.WHITE, 2, 6))
		b.add_theme_stylebox_override("focus", _flat(Color(1, 1, 1, 0.08), Color.WHITE, 2, 6))
		b.add_theme_color_override("font_color", GOLD if on else INK_SOFT)
	# O aviso da troca e do prêmio só faz sentido nas missões.
	_journal_note.visible = kind == "missions"


## Repinta as missões. `rows`: [{slot ("daily/0"), title, prog, goal, reward, done, claimed,
## can_reroll}]. Linhas criadas uma vez por posição; só os textos mudam (o foco fica).
func set_missions(rows: Array, rerolled: bool) -> void:
	var completed := 0
	var total := 0
	var ready_count := 0
	var objective := ""
	var list: VBoxContainer = _journal_lists["missions"]
	for row: Dictionary in rows:
		var slot := str(row["slot"])
		if not _mission_rows.has(slot):
			if slot == "weekly/0":
				list.add_child(_section("Semanais"))
			elif slot == "daily/0":
				list.add_child(_section("Diárias"))
			_mission_rows[slot] = _mission_row(slot)
		if slot.begins_with("daily/"):
			total += 1
			if bool(row["done"]):
				completed += 1
				if not bool(row["claimed"]):
					ready_count += 1
			elif objective.is_empty():
				objective = str(row["title"])
		var parts: Dictionary = _mission_rows[slot]
		var b: Button = parts["button"]
		(b.get_node("Titulo") as Label).text = str(row["title"])
		var goal := maxi(1, int(row["goal"]))
		var prog := mini(int(row["prog"]), goal)
		(b.get_node("Progresso") as Label).text = "%s / %s" % [_thousands(prog), _thousands(goal)]
		(b.get_node("Premio") as Label).text = str(row["reward"])
		var fill := b.get_node("Barra/Cheio") as ColorRect
		fill.size.x = BAR_W * float(prog) / float(goal)
		var state := b.get_node("Estado") as Label
		if bool(row["claimed"]):
			state.text = "Prêmio pego"
			state.add_theme_color_override("font_color", INK_SOFT)
			fill.color = Color(0.5, 0.45, 0.35)
		elif bool(row["done"]):
			state.text = "Pegar prêmio"
			state.add_theme_color_override("font_color", GOLD)
			fill.color = GOLD
		else:
			state.text = ""
			fill.color = Color("6fbf4a")
		b.set_meta("ready", bool(row["done"]) and not bool(row["claimed"]))
		_card_style(b, bool(row["done"]) and not bool(row["claimed"]))
		var swap: Button = parts["swap"]
		if swap:
			swap.visible = bool(row["can_reroll"]) and not rerolled
	var summary := "%d / %d" % [completed, total]
	if ready_count > 0:
		objective = "Resgatar recompensas (%d)" % ready_count
	elif objective.is_empty():
		objective = "Todas concluídas" if total > 0 else "Ver diário"
	(_daily.get_node("Sub") as Label).text = summary + "   ·   " + objective
	_card_style(_daily, ready_count > 0)
	_journal_note.text = "Troca de diária usada hoje." if rerolled else "Uma diária por dia pode ser trocada."


## Repinta as conquistas: [{id, cat, cat_name, tier, name, desc, value, goal, reward, done}].
func set_achievements(rows: Array) -> void:
	var list: VBoxContainer = _journal_lists["achievements"]
	var last_cat := ""
	for row: Dictionary in rows:
		var id := str(row["id"])
		if not _ach_rows.has(id):
			if str(row["cat"]) != last_cat:
				list.add_child(_section(str(row["cat_name"])))
			_ach_rows[id] = _ach_row(id, int(row["tier"]))
		last_cat = str(row["cat"])
		var b: Button = _ach_rows[id]
		(b.get_node("Titulo") as Label).text = str(row["name"])
		(b.get_node("Descricao") as Label).text = str(row["desc"])
		(b.get_node("Premio") as Label).text = str(row["reward"])
		var state := b.get_node("Estado") as Label
		if bool(row["done"]):
			state.text = "Conquistada"
			state.add_theme_color_override("font_color", GOLD)
		else:
			state.text = "%s / %s" % [_thousands(mini(int(row["value"]), int(row["goal"]))), _thousands(int(row["goal"]))]
			state.add_theme_color_override("font_color", INK_SOFT)
		(b.get_node("Medalha") as ColorRect).modulate.a = 1.0 if bool(row["done"]) else 0.3
		_card_style(b, false)


## Prêmios esperando: aparece no rótulo da aba ("Diário · 2").
func set_journal_pending(count: int) -> void:
	var b: Button = _tab_buttons["journal"]
	b.text = "Diário · %d" % count if count > 0 else "Diário"


func journal_note(text: String) -> void:
	_journal_note.text = text


func _section(title: String) -> Label:
	var l := Label.new()
	l.text = title
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", GOLD)
	return l


func _mission_row(slot: String) -> Dictionary:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	(_journal_lists["missions"] as Node).add_child(line)
	var b := Button.new()
	b.name = "Missao_" + slot.replace("/", "_")
	b.custom_minimum_size = Vector2(0, 62)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var weekly := slot.begins_with("weekly")
	var index := int(slot.get_slice("/", 1))
	b.pressed.connect(func() -> void:
		_last_mission = b.name
		claim_requested.emit(weekly, index))
	line.add_child(b)
	var title := _label_in(b, "Titulo", Vector2(12, 6), Vector2(300, 20), 14, false, INK, false)
	_stretch(title)
	var bar := ColorRect.new()
	bar.name = "Barra"
	bar.position = Vector2(12, 29)
	bar.size = Vector2(BAR_W, 8)
	bar.color = Color(0, 0, 0, 0.45)
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(bar)
	var fill := ColorRect.new()
	fill.name = "Cheio"
	fill.size = Vector2(0, 8)
	fill.mouse_filter = MOUSE_FILTER_IGNORE
	bar.add_child(fill)
	_label_in(b, "Progresso", Vector2(0, 22), Vector2(140, 20), 11, true, INK_SOFT, true)
	_label_in(b, "Premio", Vector2(12, 38), Vector2(180, 20), 12, false, INK_SOFT, false)
	_label_in(b, "Estado", Vector2(0, 42), Vector2(140, 20), 11, true, GOLD, true)
	var swap: Button = null
	if not weekly:
		swap = Button.new()
		swap.name = "Trocar_" + str(index)
		swap.text = "Trocar"
		swap.custom_minimum_size = Vector2(64, 62)
		swap.add_theme_font_size_override("font_size", 12)
		_ghost(swap, 11)
		swap.pressed.connect(func() -> void: reroll_requested.emit(index))
		line.add_child(swap)
	return {"button": b, "swap": swap}


func _ach_row(id: String, tier: int) -> Button:
	var b := Button.new()
	b.name = "Conquista_" + id
	b.custom_minimum_size = Vector2(0, 64)
	(_journal_lists["achievements"] as Node).add_child(b)
	var medal := ColorRect.new()
	medal.name = "Medalha"
	medal.position = Vector2(10, 10)
	medal.size = Vector2(14, 14)
	medal.color = MEDALS[clampi(tier - 1, 0, 2)]
	medal.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(medal)
	_label_in(b, "Titulo", Vector2(32, 6), Vector2(220, 20), 13, true, INK, false)
	_stretch(_label_in(b, "Descricao", Vector2(12, 26), Vector2(300, 20), 12, false, INK_SOFT, false))
	_label_in(b, "Premio", Vector2(12, 42), Vector2(220, 20), 11, false, INK_SOFT, false)
	_label_in(b, "Estado", Vector2(0, 6), Vector2(128, 20), 12, true, INK_SOFT, true)
	return b


## Rótulo à esquerda que vai até a borda direita da linha, com reticências se não couber.
static func _stretch(l: Label) -> void:
	var top := l.position.y
	var height := l.size.y
	l.anchor_left = 0.0
	l.anchor_right = 1.0
	l.offset_left = 12.0 if l.position.x < 20.0 else l.position.x
	l.offset_right = -10.0
	l.offset_top = top
	l.offset_bottom = top + height
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


func _label_in(parent: Control, id: String, at: Vector2, size: Vector2, font_size: int, bold: bool, color: Color, right: bool) -> Label:
	var l := Label.new()
	l.name = id
	l.clip_text = true
	if right:
		# Presa à borda direita da linha (a largura muda com o botão "Trocar" e a rolagem).
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.anchor_left = 1.0
		l.anchor_right = 1.0
		l.offset_left = -size.x - 10.0
		l.offset_right = -10.0
		l.offset_top = at.y
		l.offset_bottom = at.y + size.y
	else:
		l.position = at
		l.size = size
	if bold:
		l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _build_collection() -> void:
	var col := _panel_shell("collection")
	var dex := _option("Pokédex", "Veja a coleção, o parceiro e o visual.")
	dex.add_child(_count_label("ContagemDex"))
	dex.name = "Pokedex"
	dex.pressed.connect(func() -> void: dex_requested.emit())
	col.add_child(dex)
	var gacha := _option("Gacha", "Use tickets para ganhar Pokémon.")
	gacha.add_child(_count_label("ContagemGacha"))
	gacha.name = "Gacha"
	gacha.pressed.connect(func() -> void: gacha_requested.emit())
	col.add_child(gacha)
	var traits := _option("Traits", "Equipe emblemas por linha evolutiva.")
	traits.add_child(_count_label("ContagemTraits"))
	traits.name = "Traits"
	traits.pressed.connect(func() -> void: traits_requested.emit())
	col.add_child(traits)
	var tcg := _option("Álbum TCG", "Veja suas cartas colecionáveis por set.")
	tcg.add_child(_count_label("ContagemTcg"))
	tcg.name = "AlbumTCG"
	tcg.pressed.connect(func() -> void: tcg_requested.emit())
	col.add_child(tcg)
	var social := _option("Social", SOCIAL_SUB)
	social.add_child(_count_label("ContagemSocial"))
	# Pedidos de amizade pendentes (plano 2026-12-13-online-friends): selo vermelho ao lado do título.
	var pill := SocialStyle.count_pill("SeloSocial")
	pill.position = Vector2(92, 5)
	social.add_child(pill)
	social.name = "Social"
	social.pressed.connect(func() -> void: social_requested.emit())
	col.add_child(social)


## Volumes (plano 2026-12-08-som) entram numa linha só, Música e Efeitos lado a lado. Para caber acima do rodapé em
## 1280 × 720, Ajustes perdeu a linha de explicação e as linhas ficam em SETTING_ROW_H de verdade. Com "Aviso de
## mensagem" (plano 2026-12-13-online-chat), o espaço entre as linhas caiu de 6 para 5, os volumes para 40 px e
## "Importar partida do web" e "Sair do jogo" dividem uma linha de 38 px (sem conta conectada aparecem os dois; com
## conta, "Sair da conta" toma o lugar da importação).
func _build_settings() -> void:
	var col := _panel_shell("settings", true)
	col.add_theme_constant_override("separation", 5)
	for row in SETTING_ROWS:
		col.add_child(_toggle(str(row[0]), str(row[1]), str(row[2])))
		if str(row[0]) == "fullscreen":
			col.add_child(_resolution_row())
	col.add_child(_hud_size_row())
	col.add_child(_visual_style_row())
	col.add_child(_attack_opacity_row())
	col.add_child(_volume_pair())
	var last := HBoxContainer.new()
	last.name = "AcoesFinais"
	last.add_theme_constant_override("separation", 8)
	col.add_child(last)
	var web := Button.new()
	web.name = "ImportarWeb"
	web.visible = get_node("/root/OnlineAuth").user_id.is_empty() # A importação online será feita no vínculo.
	web.text = "Importar do web"
	web.tooltip_text = "Importar partida do web"
	web.custom_minimum_size = Vector2(0, 38)
	web.size_flags_horizontal = SIZE_EXPAND_FILL
	_ghost(web, 14)
	web.pressed.connect(func() -> void: web_import_requested.emit())
	last.add_child(web)
	if not web.visible:
		last.add_child(_logout_button())
	var leave := Button.new()
	leave.name = "Sair"
	leave.text = "Sair do jogo"
	leave.custom_minimum_size = Vector2(0, 38)
	leave.size_flags_horizontal = SIZE_EXPAND_FILL
	_ghost(leave, 14)
	leave.pressed.connect(func() -> void: quit_requested.emit())
	last.add_child(leave)


## "Sair da conta" pede um segundo clique; se a gravação não for confirmada, um terceiro sai mesmo assim.
func _logout_button() -> Button:
	var b := Button.new()
	b.name = "SairConta"
	b.text = "Sair da conta"
	b.tooltip_text = "Apaga o login salvo neste computador"
	b.custom_minimum_size = Vector2(0, 38)
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	_ghost(b, 14)
	# "Salvando..." fica desabilitado: contorno apagado, no mesmo desenho dos outros.
	b.add_theme_stylebox_override("disabled", _flat(Color(0, 0, 0, 0), Color(1, 1, 1, 0.15), 2, 9))
	b.add_theme_color_override("font_disabled_color", Color(INK, 0.55))
	b.pressed.connect(func() -> void:
		if not b.has_meta("armed"):
			b.set_meta("armed", false)
			b.text = "Confirmar saída"
			return
		var force: bool = b.get_meta("armed")
		b.disabled = true
		b.text = "Salvando..."
		if not await get_node("/root/OnlineAuth").logout(force):
			b.disabled = false
			b.set_meta("armed", true)
			b.text = "Sair sem salvar")
	b.focus_exited.connect(func() -> void:
		if not b.disabled:
			b.remove_meta("armed")
			b.text = "Sair da conta")
	return b


## Linha de ajuste: CheckButton (Enter/A alterna) que lê e grava no autoload GameSettings.
func _toggle(key: String, title: String, sub: String) -> CheckButton:
	var b := CheckButton.new()
	b.name = "Ajuste_" + key
	b.custom_minimum_size = Vector2(0, SETTING_ROW_H)
	_card_style(b, false)
	_label_in(b, "Titulo", Vector2(12, 4), Vector2(330, 20), 14, true, INK, false).text = title
	_label_in(b, "Sub", Vector2(12, 25), Vector2(330, 21), 13, false, INK_SOFT, false).text = sub
	var settings := _settings()
	if settings:
		b.set_pressed_no_signal(bool(settings.call("get_value", key)))
		# Mudou por outro caminho (outra tela, teste): o interruptor acompanha.
		settings.connect("changed", func(k: String, on: bool) -> void:
			if k == key and is_instance_valid(b):
				b.set_pressed_no_signal(on))
	b.toggled.connect(func(on: bool) -> void:
		var store := _settings()
		if store:
			store.call("set_value", key, on))
	return b


## Linha da resolução: Enter/clique passa para a próxima; travada em tela cheia.
func _resolution_row() -> Button:
	var b := _option("Resolução", "")
	b.name = "Ajuste_resolution"
	b.custom_minimum_size = Vector2(0, SETTING_ROW_H)
	_card_style(b, false)
	b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
	(b.get_child(0) as Label).position = Vector2(12, 4)
	(b.get_node("Sub") as Label).position = Vector2(12, 25)
	_label_in(b, "Valor", Vector2(0, 4), Vector2(200, 20), 13, true, GOLD, true)
	_resolution_btn = b
	var settings := _settings()
	if settings:
		settings.connect("window_changed", _paint_resolution)
		b.pressed.connect(settings.next_resolution)
		_paint_resolution()
	return b


## Linha do tamanho da HUD (plano 2026-12-08-tamanho-da-hud): Enter/clique alterna Grande → Normal → Pequena.
func _hud_size_row() -> Button:
	var b := _option("Tamanho da HUD", "Menor deixa mais campo à mostra.")
	b.name = "Ajuste_hud_size"
	b.custom_minimum_size = Vector2(0, SETTING_ROW_H)
	_card_style(b, false)
	(b.get_child(0) as Label).position = Vector2(12, 4)
	(b.get_node("Sub") as Label).position = Vector2(12, 25)
	_label_in(b, "Valor", Vector2(0, 4), Vector2(200, 20), 13, true, GOLD, true)
	var settings := _settings()
	if settings:
		var paint := func(_k: float = 1.0) -> void:
			var s := _settings()
			if s != null and is_instance_valid(b):
				(b.get_node("Valor") as Label).text = str(s.call("hud_size_text"))
		settings.connect("hud_size_changed", paint)
		b.pressed.connect(settings.next_hud_size)
		paint.call()
	return b


## Linha da opacidade dos golpes (plano 2026-12-10-tremor-e-opacidade): Enter/clique alterna 100 → 75 → 50 → 25 → 0%.
func _attack_opacity_row() -> Button:
	var b := _option("Opacidade dos golpes", "Menos efeito cobrindo o campo.")
	b.name = "Ajuste_attack_opacity"
	b.custom_minimum_size = Vector2(0, SETTING_ROW_H)
	_card_style(b, false)
	(b.get_child(0) as Label).position = Vector2(12, 4)
	(b.get_node("Sub") as Label).position = Vector2(12, 25)
	_label_in(b, "Valor", Vector2(0, 4), Vector2(200, 20), 13, true, GOLD, true)
	var settings := _settings()
	if settings:
		var paint := func(_p: int = 0) -> void:
			var s := _settings()
			if s != null and is_instance_valid(b):
				(b.get_node("Valor") as Label).text = str(s.call("attack_opacity_text"))
		settings.connect("attack_opacity_changed", paint)
		b.pressed.connect(settings.next_attack_opacity)
		paint.call()
	return b


## Linha do estilo visual (plano 2026-12-09-hd2d-nivel-1): Enter/clique alterna Clássico ↔ HD-2D.
func _visual_style_row() -> Button:
	var b := _option("Estilo visual", "HD-2D: foco suave, brilho e luz.")
	b.name = "Ajuste_visual_style"
	b.custom_minimum_size = Vector2(0, SETTING_ROW_H)
	_card_style(b, false)
	(b.get_child(0) as Label).position = Vector2(12, 4)
	(b.get_node("Sub") as Label).position = Vector2(12, 25)
	_label_in(b, "Valor", Vector2(0, 4), Vector2(200, 20), 13, true, GOLD, true)
	var settings := _settings()
	if settings:
		var paint := func(_s: String = "") -> void:
			var s := _settings()
			if s != null and is_instance_valid(b):
				(b.get_node("Valor") as Label).text = str(s.call("visual_style_text"))
		settings.connect("visual_style_changed", paint)
		b.pressed.connect(settings.next_visual_style)
		paint.call()
	return b


## Linha de volumes (plano 2026-12-08-som): dois botões lado a lado; Enter/clique sobe 10% (depois de 100% vai ao
## mudo), clique direito desce.
func _volume_pair() -> HBoxContainer:
	var pair := HBoxContainer.new()
	pair.name = "Volumes"
	pair.add_theme_constant_override("separation", 8)
	for row: Array in preload("res://scripts/game_settings.gd").VOLUME_ROWS:
		var key := str(row[0])
		var b := Button.new()
		b.name = "Ajuste_" + key
		b.custom_minimum_size = Vector2(0, 40)
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		_card_style(b, false)
		_label_in(b, "Titulo", Vector2(12, 4), Vector2(170, 20), 14, true, INK, false).text = str(row[2])
		_label_in(b, "Sub", Vector2(12, 22), Vector2(170, 18), 12, false, INK_SOFT, false).text = "Volume"
		_label_in(b, "Valor", Vector2(0, 12), Vector2(90, 20), 13, true, GOLD, true)
		var settings := _settings()
		if settings:
			# método (e não lambda): a ligação some sozinha quando o menu sai da árvore
			if not settings.is_connected("volume_changed", _paint_volume):
				settings.connect("volume_changed", _paint_volume)
			b.pressed.connect(settings.next_volume.bind(key))
			b.gui_input.connect(func(e: InputEvent) -> void:
				var mb := e as InputEventMouseButton
				if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
					settings.call("step_volume", key, -1))
			_paint_volume(key, 0, b)
		pair.add_child(b)
	return pair


## Repinta a linha do volume `key` (sinal GameSettings.volume_changed; `b` já dado na montagem, antes de entrar na árvore).
func _paint_volume(key: String, _percent: int, b: Button = null) -> void:
	var settings := _settings()
	if b == null:
		b = find_child("Ajuste_" + key, true, false) as Button
	if settings != null and b != null:
		(b.get_node("Valor") as Label).text = str(settings.call("volume_text", key))


func _paint_resolution() -> void:
	var settings := _settings()
	if settings == null or _resolution_btn == null:
		return
	_resolution_btn.disabled = bool(settings.call("get_value", "fullscreen"))
	(_resolution_btn.get_node("Valor") as Label).text = str(settings.call("resolution_text"))
	(_resolution_btn.get_node("Sub") as Label).text = str(settings.call("resolution_hint"))


func _settings() -> Node:
	return get_node_or_null("/root/GameSettings") if is_inside_tree() else null


func _build_footer() -> void:
	var strip := ColorRect.new()
	strip.color = Color(0.03, 0.04, 0.06, 0.7)
	strip.anchor_top = 1.0
	strip.anchor_right = 1.0
	strip.anchor_bottom = 1.0
	strip.offset_top = -36.0
	strip.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(strip)
	_footer = Label.new()
	_footer.anchor_top = 1.0
	_footer.anchor_right = 1.0
	_footer.anchor_bottom = 1.0
	_footer.offset_left = 16.0
	_footer.offset_top = -36.0
	_footer.offset_right = -16.0
	_footer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_footer.add_theme_font_size_override("font_size", 13)
	_footer.add_theme_color_override("font_color", INK_SOFT)
	_footer.text = _hints()
	add_child(_footer)


func _option(title: String, sub: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 54)
	var t := Label.new()
	t.text = title
	t.position = Vector2(12, 4)
	t.add_theme_font_override("font", _bold)
	t.add_theme_font_size_override("font_size", 14)
	t.add_theme_color_override("font_color", INK)
	t.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(t)
	var s := Label.new()
	s.name = "Sub"
	s.text = sub
	s.position = Vector2(12, 26)
	s.size = Vector2(320, 22)
	s.clip_text = true
	s.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	s.add_theme_font_size_override("font_size", 13)
	s.add_theme_color_override("font_color", INK_SOFT)
	s.mouse_filter = MOUSE_FILTER_IGNORE
	b.add_child(s)
	_card_style(b, false)
	return b


## Contador no canto direito de uma opção (ex.: "1 / 975"), como as linhas de estado do web
## (js/ui/shell.js, NAV_SUB e setSub).
func _count_label(id: String) -> Label:
	var l := Label.new()
	l.name = id
	l.position = Vector2(158, 4)
	l.size = Vector2(176, 24)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", GOLD)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	return l


func set_collection(owned: int, total: int, tickets: int, tickets_ten: int) -> void:
	var panel := _panels["collection"] as Control
	(panel.find_child("ContagemDex", true, false) as Label).text = "%d / %d" % [owned, total]
	(panel.find_child("ContagemGacha", true, false) as Label).text = "%d · ×10: %d" % [tickets, tickets_ten]


## Quantas traits o jogador tem (todas as linhas).
func set_traits_count(n: int) -> void:
	var panel := _panels["collection"] as Control
	(panel.find_child("ContagemTraits", true, false) as Label).text = str(n)


## Cartas TCG únicas obtidas no álbum / total do catálogo.
func set_tcg_count(owned: int, total: int) -> void:
	var panel := _panels["collection"] as Control
	var lbl := panel.find_child("ContagemTcg", true, false) as Label
	if lbl:
		lbl.text = "%d / %d" % [owned, total]


## Legenda à direita do botão Social: o apelido, ou como entrar.
func set_social_summary(text: String) -> void:
	var lbl := (_panels["collection"] as Control).find_child("ContagemSocial", true, false) as Label
	if lbl:
		lbl.text = text


## Selo do botão Social: pedidos de amizade, mensagens não lidas (plano 2026-12-13-online-chat) e propostas de troca
## recebidas (plano 2026-12-13-online-trades); a linha de baixo diz o que é cada parte.
func set_social_pending(requests: int, messages := 0, trades := 0) -> void:
	var btn := (_panels["collection"] as Control).find_child("Social", true, false) as Control
	if btn == null:
		return
	SocialStyle.set_pill(btn.get_node("SeloSocial") as Control, requests + messages + trades)
	var parts: Array[String] = []
	# Com as três partes, a forma curta (a linha não cabe a longa em 800 × 450).
	var short := requests > 0 and messages > 0 and trades > 0
	if requests > 0:
		var word := "pedido" if short else "pedido de amizade"
		parts.append("1 %s" % word if requests == 1 else "%d %s" % [requests, word.replace("pedido", "pedidos")])
	if messages > 0:
		parts.append(("1 mensagem" if short else "1 mensagem nova") if messages == 1
			else ("%d mensagens" if short else "%d mensagens novas") % messages)
	if trades > 0:
		parts.append("1 proposta de troca" if trades == 1 else "%d propostas de troca" % trades)
	var text := SOCIAL_SUB
	if parts.size() == 1:
		text = parts[0] + "."
	elif parts.size() > 1:
		text = ", ".join(parts.slice(0, parts.size() - 1)) + " e " + parts[-1] + "."
	(btn.get_node("Sub") as Label).text = text


## Devolve o foco para a opção que abriu a tela (ou a padrão da aba).
func refocus(which: String = "") -> void:
	if which != "":
		var target := (_panels[tab] as Control).find_child(which, true, false) as Control
		if target:
			target.grab_focus.call_deferred()
			return
	_focus_panel()


func _text(body: String, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = body
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l


# ---------------------------------------------------------------- estado visual

func _paint_tabs() -> void:
	for id: String in _tab_buttons.keys():
		var b: Button = _tab_buttons[id]
		var on := id == tab
		var box := _flat(Color("364332") if on else Color(0, 0, 0, 0), GOLD if on else Color(0, 0, 0, 0), 2, 2)
		var hot := _flat(Color(1, 1, 1, 0.08), GOLD if on else Color(1, 1, 1, 0.25), 2, 2)
		for style in [box, hot]:
			style.content_margin_left = 6
			style.content_margin_right = 6
		b.add_theme_stylebox_override("normal", box)
		b.add_theme_stylebox_override("hover", hot)
		b.add_theme_stylebox_override("pressed", box)
		for which in ["font_color", "font_pressed_color"]:
			b.add_theme_color_override(which, GOLD if on else INK_SOFT)
		b.add_theme_color_override("font_hover_color", GOLD if on else INK)


func _card_style(b: Button, on: bool) -> void:
	var box := _flat(Color("364332") if on else Color("1c3635"), GOLD if on else Color("41625a"), 1, 2)
	var hot := _flat(Color("30504a"), GOLD if on else Color(1, 1, 1, 0.5), 2, 2)
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", box)
	b.add_theme_stylebox_override("focus", _flat(Color(0, 0, 0, 0), Color("94f3cd"), 2, 2))


func _focus_panel() -> void:
	if not is_inside_tree():
		return
	var target: Control = null
	match tab:
		"play":
			target = _depart
		"collection":
			target = (_panels["collection"] as Control).find_child("Pokedex", true, false)
		"journal":
			var jlist: Node = _journal_lists.get(journal_kind)
			if _last_mission != "" and journal_kind == "missions":
				target = jlist.find_child(_last_mission, true, false)
			if target == null and jlist:
				target = jlist.find_children("*", "Button", true, false).front() if not jlist.find_children("*", "Button", true, false).is_empty() else null
				_top_of(_journal_scroll)
		"progress":
			target = (_panels["progress"] as Control).find_child("Tenda", true, false)
		"market":
			target = (_panels["market"] as Control).find_child("Loja", true, false)
		"settings":
			target = (_panels["settings"] as Control).find_child("Ajuste_fullscreen", true, false)
	if target:
		target.grab_focus.call_deferred()
	else:
		var owner_focus := get_viewport().gui_get_focus_owner()
		if owner_focus:
			owner_focus.release_focus()


## Zera a rolagem depois que o quadro monta o layout (o foco chega com a rolagem ainda em 0 px
## de altura e rolaria uma linha para fora).
func _top_of(scroll: ScrollContainer) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(scroll):
		scroll.scroll_vertical = 0


func _gold(btn: Button, size: int) -> void:
	var box := _flat(Color("f0a31e"), Color("c47a27"), 2, 2)
	var hot := _flat(Color("ffe37a"), Color("c47a27"), 2, 2)
	box.border_width_bottom = 5
	hot.border_width_bottom = 5
	btn.add_theme_stylebox_override("normal", box)
	btn.add_theme_stylebox_override("hover", hot)
	btn.add_theme_stylebox_override("pressed", _flat(Color("d4890f"), Color("c47a27"), 2, 2))
	btn.add_theme_stylebox_override("focus", hot)
	btn.add_theme_font_override("font", _bold)
	btn.add_theme_font_size_override("font_size", size)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(which, Color("3a2300"))


func _ghost(btn: Button, size: int) -> void:
	var box := _flat(Color(0, 0, 0, 0), Color(1, 1, 1, 0.35), 2, 9)
	btn.add_theme_stylebox_override("normal", box)
	btn.add_theme_stylebox_override("pressed", box)
	var hot := _flat(Color(1, 1, 1, 0.08), Color.WHITE, 2, 9)
	btn.add_theme_stylebox_override("hover", hot)
	btn.add_theme_stylebox_override("focus", hot)
	btn.add_theme_font_override("font", _bold)
	btn.add_theme_font_size_override("font_size", size)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(which, INK)


static func _flat(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box
