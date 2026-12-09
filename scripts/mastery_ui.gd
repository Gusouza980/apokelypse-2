extends Control

## Maestria (plano docs/plans/2026-12-09-maestria.md): tela cheia do acampamento, aberta pela opção "Maestria" da
## aba Progresso (title_screen.gd a hospeda na moldura de 1056 px, como a Tenda de Pesquisa).
## Esquerda: os 18 tipos (cor, nome, nível/30, barra com as marcas dos temáticos; o do 30 em dourado) e o total de
## níveis e medalhas. Direita: o tipo escolhido (nível, estado que os temáticos fortalecem, próximo nível), os 30
## níveis (ganhos, próximo, bloqueados; 10/20/30 temáticos na cor do tipo), o que o nível atual dá, e os Pokémon do
## jogador daquele tipo (principal e, à parte, os híbridos) com medalhas e a barra até a próxima.
## Só lê a API estática `Mastery`; montada uma vez, preenchida em `open`/`select_type`.
## Setas (ou direcional) trocam o tipo, PgUp/PgDn rolam os Pokémon, Esc volta (title_screen).

signal closed

const GRID := Rect2(24, 84, 336, 616)
const DETAIL := Rect2(372, 84, 660, 616)
const COLS := 3
const CELL := Vector2(100, 70)
const CELL_GAP := Vector2(8, 8)
## Dentro de DETAIL.
const LEVELS_RECT := Rect2(16, 152, 330, 452)
const BONUS_RECT := Rect2(362, 152, 282, 148)
const MONS_RECT := Rect2(362, 330, 282, 274)
const LEVEL_ROW_H := 32.0
const MON_ROW_H := 50.0
const PORTRAIT := 40.0
const SCROLL_W := 8.0
const BG_TOP := Color("0c130f")
const BG_BOT := Color("152019")
const LOCKED := Color("5d6e61")

var _selected := ""
var _lv := 0
var _tint := Color.WHITE
var _cells: Dictionary = {} ## tipo -> {button, name, level, bar, box}
var _buttons: Array[Button] = []
var _total: Label
var _medal_total: Label
var _total_bar: Control
var _detail_box: StyleBoxFlat
var _swatch: ColorRect
var _d_name: Label
var _d_level: Label
var _d_theme: Label
var _track: Control
var _next_box: StyleBoxFlat
var _next_key: Label
var _next_text: Label
var _levels_scroll: ScrollContainer
var _level_rows: Array[Dictionary] = []
var _bonus_head: Label
var _bonus_list: VBoxContainer
var _mons_head: Label
var _mons_scroll: ScrollContainer
var _mons_list: VBoxContainer
var _mon_lines: Array[String] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_header()
	_build_grid()
	_build_detail()
	_link_focus()
	open()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))
	# Brilho suave da cor do tipo atrás do detalhe.
	var at := Vector2(DETAIL.position.x + DETAIL.size.x * 0.5, DETAIL.position.y + 40.0)
	for ring in 5:
		draw_circle(at, 120.0 + float(ring) * 70.0, Color(_tint, 0.05 - float(ring) * 0.008))


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_page_down") or event.is_action_pressed("ui_page_up"):
		var dir := 1.0 if event.is_action_pressed("ui_page_down") else -1.0
		_mons_scroll.scroll_vertical = int(float(_mons_scroll.scroll_vertical) + dir * MON_ROW_H * 3.0)
		get_viewport().set_input_as_handled()


## Foco inicial para teclado e controle: o tipo escolhido.
func focus_default() -> void:
	var cell: Dictionary = _cells.get(_selected, {})
	if not cell.is_empty():
		(cell["button"] as Button).grab_focus.call_deferred()


## Ao abrir: totais e grade de novo e o tipo principal do parceiro da próxima run.
func open() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	var tl: Array = Mastery.types_of(int(cfg.dex)) if cfg else []
	refresh()
	select_type(str(tl[0]) if not tl.is_empty() else Mastery.TYPES[0])


func refresh() -> void:
	var total := Mastery.total_levels()
	var top := Mastery.TYPES.size() * Mastery.max_level
	_total.text = "%d / %d" % [total, top]
	var medals := Mastery.medal_count()
	_medal_total.text = "%s medalha%s" % [UiStyle.thousands(medals), "" if medals == 1 else "s"]
	MasteryKit.set_bar(_total_bar, float(total) / float(top), UiStyle.GOLD)
	for t: String in Mastery.TYPES:
		_paint_cell(t)


func selected_type() -> String:
	return _selected


func select_type(t: String) -> void:
	if not _cells.has(t):
		return
	var was := _selected
	_selected = t
	_lv = Mastery.level(t)
	_tint = UiIcons.type_color(t)
	if was != "" and was != t:
		_paint_cell(was)
	_paint_cell(t)
	_paint_detail()
	queue_redraw()


## Textos dos 18 cartões de tipo ("Fogo|12"), para os checks.
func type_cells() -> Array[String]:
	var out: Array[String] = []
	for t: String in Mastery.TYPES:
		out.append("%s|%d" % [(_cells[t]["name"] as Label).text, Mastery.level(t)])
	return out


## Textos do detalhe (nome, nível, próximo nível, total, Pokémon), para os checks.
func detail_lines() -> Array[String]:
	var out: Array[String] = [_d_name.text, _d_level.text, _d_theme.text, "%s %s" % [_next_key.text, _next_text.text], _total.text, _medal_total.text]
	out.append_array(_mon_lines)
	return out


# ---------------------------------------------------------------- montagem (uma vez)

func _build_header() -> void:
	var title := UiStyle.label("MAESTRIA", UiStyle.bold, 22, UiStyle.GOLD)
	title.position = Vector2(24, 24)
	add_child(title)
	var sub := UiStyle.label("BÔNUS PERMANENTES POR TIPO", UiStyle.regular, 11, UiStyle.MUTED)
	sub.position = Vector2(26, 58)
	add_child(sub)
	var hint := UiStyle.label("SETAS  TIPO     PGUP/PGDN  POKÉMON     ESC  VOLTAR", UiStyle.regular, 10, UiStyle.MUTED)
	hint.position = Vector2(372, 44)
	add_child(hint)
	var back := Button.new()
	back.name = "Voltar"
	back.text = "VOLTAR [ESC]"
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override("font", UiStyle.bold)
	back.add_theme_font_size_override("font_size", 12)
	back.pressed.connect(func() -> void: closed.emit())
	for state in ["normal", "pressed", "focus"]:
		back.add_theme_stylebox_override(state, UiStyle.box(Color("3a2a16"), UiStyle.GOLD, 2, 0))
	back.add_theme_stylebox_override("hover", UiStyle.box(Color("5a3f1f"), UiStyle.GOLD, 2, 0))
	back.add_theme_color_override("font_color", UiStyle.GOLD)
	back.add_theme_color_override("font_hover_color", UiStyle.GOLD)
	add_child(back)
	back.set_anchors_preset(PRESET_TOP_RIGHT)
	back.offset_left = -150.0
	back.offset_right = -24.0
	back.offset_top = 26.0
	back.offset_bottom = 62.0


func _panel(r: Rect2, box: StyleBoxFlat) -> Panel:
	var p := Panel.new()
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box)
	add_child(p)
	return p


func _place(parent: Control, c: Control, at: Vector2, sz := Vector2.ZERO) -> Control:
	c.position = at
	if sz != Vector2.ZERO:
		c.size = sz
	parent.add_child(c)
	return c


func _build_grid() -> void:
	var panel := _panel(GRID, UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 2, 0))
	var grid_w := CELL.x * COLS + CELL_GAP.x * (COLS - 1)
	var x0 := (GRID.size.x - grid_w) * 0.5
	for i in Mastery.TYPES.size():
		var t: String = Mastery.TYPES[i]
		var at := Vector2(x0 + float(i % COLS) * (CELL.x + CELL_GAP.x), 10.0 + float(i / COLS) * (CELL.y + CELL_GAP.y))
		var b := Button.new()
		b.name = "Tipo_" + t
		b.focus_mode = Control.FOCUS_ALL
		_place(panel, b, at, CELL)
		var box := UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 2, 0).duplicate() as StyleBoxFlat
		box.border_width_left = 5
		for state in ["normal", "hover", "pressed", "disabled"]:
			b.add_theme_stylebox_override(state, box)
		b.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), Color.WHITE, 2, 0))
		var nm := UiStyle.label(Mastery.type_name(t).to_upper(), UiStyle.bold, 11, UiStyle.TEXT)
		_place(b, nm, Vector2(12, 9), Vector2(CELL.x - 18, 16))
		var lvl := UiStyle.label("", UiStyle.regular, 10, UiStyle.MUTED)
		_place(b, lvl, Vector2(12, 29), Vector2(CELL.x - 18, 14))
		var bar := _place(b, _theme_bar(t), Vector2(12, 52), Vector2(CELL.x - 22, 8))
		b.pressed.connect(func() -> void:
			select_type(t)
			b.grab_focus())
		b.focus_entered.connect(select_type.bind(t))
		b.mouse_entered.connect(_hover_cell.bind(t, true))
		b.mouse_exited.connect(_hover_cell.bind(t, false))
		_cells[t] = {"button": b, "name": nm, "level": lvl, "bar": bar, "box": box, "hover": false}
		_buttons.append(b)
	# Total de níveis e medalhas, embaixo da grade.
	var y := 10.0 + 6.0 * (CELL.y + CELL_GAP.y) + 4.0
	var line := ColorRect.new()
	line.color = UiStyle.EDGE
	_place(panel, line, Vector2(12, y), Vector2(GRID.size.x - 24, 2))
	_place(panel, UiStyle.label("NÍVEIS DE MAESTRIA", UiStyle.regular, 10, UiStyle.MUTED), Vector2(14, y + 12), Vector2(180, 14))
	_total = UiStyle.label("", UiStyle.bold, 20, UiStyle.GOLD)
	_place(panel, _total, Vector2(14, y + 28), Vector2(180, 26))
	_medal_total = UiStyle.label("", UiStyle.bold, 11, UiStyle.TEXT)
	_medal_total.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(panel, _medal_total, Vector2(GRID.size.x - 14 - 150, y + 34), Vector2(150, 16))
	_total_bar = _place(panel, MasteryKit.bar(0.0, UiStyle.GOLD, 10.0), Vector2(14, y + 60), Vector2(GRID.size.x - 28, 10))
	_place(panel, UiStyle.label("Cada medalha: +1 nível do tipo", UiStyle.regular, 9, UiStyle.MUTED), Vector2(14, y + 80), Vector2(GRID.size.x - 28, 12))
	_place(panel, UiStyle.label("Temáticos nos níveis 10, 20 e 30", UiStyle.regular, 9, UiStyle.MUTED), Vector2(14, y + 96), Vector2(GRID.size.x - 28, 12))


## Barra de nível de um cartão: cheia até nível/30, com as marcas dos temáticos (10 e 20).
func _theme_bar(t: String) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		var lv := Mastery.level(t)
		var tint := UiIcons.type_color(t)
		var r := Rect2(Vector2.ZERO, c.size)
		c.draw_rect(r, MasteryKit.DIM)
		var frac := float(lv) / float(Mastery.max_level)
		if frac > 0.0:
			c.draw_rect(Rect2(1, 1, (r.size.x - 2.0) * frac, r.size.y - 2.0), UiStyle.GOLD if lv >= Mastery.max_level else tint)
		for k in [10, 20]:
			var x := roundf((r.size.x - 2.0) * float(k) / float(Mastery.max_level)) + 1.0
			c.draw_rect(Rect2(x, 0, 1, r.size.y), Color(0, 0, 0, 0.6))
		c.draw_rect(r, MasteryKit.DIM_EDGE, false, 1.0))
	return c


func _build_detail() -> void:
	_detail_box = UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 2, 0).duplicate() as StyleBoxFlat
	_detail_box.border_width_top = 4
	var panel := _panel(DETAIL, _detail_box)
	_swatch = ColorRect.new()
	_place(panel, _swatch, Vector2(16, 18), Vector2(8, 46))
	_d_name = UiStyle.label("", UiStyle.bold, 22, UiStyle.TEXT)
	_place(panel, _d_name, Vector2(34, 16), Vector2(380, 28))
	_d_level = UiStyle.label("", UiStyle.bold, 20, UiStyle.TEXT)
	_d_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(panel, _d_level, Vector2(DETAIL.size.x - 16 - 220, 18), Vector2(220, 26))
	_d_theme = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_place(panel, _d_theme, Vector2(34, 50), Vector2(DETAIL.size.x - 50, 16))
	_track = Control.new()
	_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_track.draw.connect(_draw_track)
	_place(panel, _track, Vector2(16, 74), Vector2(DETAIL.size.x - 32, 12))
	var next := PanelContainer.new()
	next.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_next_box = UiStyle.box(UiStyle.PANEL_HI, UiStyle.EDGE_HI, 1, 0).duplicate() as StyleBoxFlat
	_next_box.border_width_left = 4
	_next_box.content_margin_left = 10
	_next_box.content_margin_right = 8
	_next_box.content_margin_top = 6
	_next_box.content_margin_bottom = 6
	next.add_theme_stylebox_override("panel", _next_box)
	_place(panel, next, Vector2(16, 96), Vector2(DETAIL.size.x - 32, 30))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	next.add_child(row)
	_next_key = UiStyle.label("", UiStyle.bold, 11, UiStyle.GOLD)
	_next_key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_next_key)
	_next_text = UiStyle.label("", UiStyle.regular, 10, UiStyle.TEXT)
	_next_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_next_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(_next_text)
	# Os 30 níveis.
	_place(panel, UiStyle.label("OS 30 NÍVEIS", UiStyle.bold, 10, UiStyle.MUTED), Vector2(LEVELS_RECT.position.x, 136), Vector2(200, 14))
	_levels_scroll = _scroll(panel, LEVELS_RECT)
	var levels := VBoxContainer.new()
	levels.add_theme_constant_override("separation", 3)
	levels.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_levels_scroll.add_child(levels)
	for n in Mastery.max_level:
		_level_rows.append(_level_row(levels))
	# O que o nível atual dá.
	_bonus_head = UiStyle.label("", UiStyle.bold, 10, UiStyle.MUTED)
	_place(panel, _bonus_head, Vector2(BONUS_RECT.position.x, 136), Vector2(BONUS_RECT.size.x, 14))
	var bonus_scroll := _scroll(panel, BONUS_RECT)
	_bonus_list = VBoxContainer.new()
	_bonus_list.add_theme_constant_override("separation", 3)
	_bonus_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bonus_scroll.add_child(_bonus_list)
	# Os Pokémon do jogador.
	_mons_head = UiStyle.label("", UiStyle.bold, 10, UiStyle.MUTED)
	_place(panel, _mons_head, Vector2(MONS_RECT.position.x, MONS_RECT.position.y - 18), Vector2(MONS_RECT.size.x, 14))
	_mons_scroll = _scroll(panel, MONS_RECT)
	_mons_list = VBoxContainer.new()
	_mons_list.add_theme_constant_override("separation", 4)
	_mons_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mons_scroll.add_child(_mons_list)


## Rolagem vertical com a barra no estilo das caixas (trilho escuro, pegador claro).
func _scroll(parent: Control, r: Rect2) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.focus_mode = Control.FOCUS_NONE
	sc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	sc.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_place(parent, sc, r.position, r.size)
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(SCROLL_W, 0)
	var track := UiStyle.box(Color(0, 0, 0, 0.35), UiStyle.EDGE, 1, 0).duplicate() as StyleBoxFlat
	track.content_margin_left = SCROLL_W * 0.5
	track.content_margin_right = SCROLL_W * 0.5
	for state in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(state, track)
	for pair: Array in [["grabber", UiStyle.EDGE_HI], ["grabber_highlight", UiStyle.MUTED], ["grabber_pressed", UiStyle.GOLD]]:
		var grab := UiStyle.box(pair[1] as Color, pair[1] as Color, 0, 0).duplicate() as StyleBoxFlat
		grab.content_margin_top = 10.0
		grab.content_margin_bottom = 10.0
		bar.add_theme_stylebox_override(str(pair[0]), grab)
	return sc


## Largura útil dentro de uma rolagem (a barra e um vão ficam de fora).
static func _inner_w(r: Rect2) -> float:
	return r.size.x - SCROLL_W - 6.0


func _level_row(parent: VBoxContainer) -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(_inner_w(LEVELS_RECT), LEVEL_ROW_H)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.set_border_width_all(1)
	box.border_width_left = 4
	box.content_margin_left = 4
	box.content_margin_right = 6
	box.content_margin_top = 2
	box.content_margin_bottom = 2
	card.add_theme_stylebox_override("panel", box)
	parent.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var num := UiStyle.label("", UiStyle.bold, 11, UiStyle.TEXT)
	num.custom_minimum_size = Vector2(26, 0)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(num)
	var text := UiStyle.label("", UiStyle.regular, 10, UiStyle.TEXT, true)
	text.custom_minimum_size = Vector2(_inner_w(LEVELS_RECT) - 26.0 - 8.0 - 14.0, 0)
	text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(text)
	return {"card": card, "box": box, "num": num, "text": text}


## Setas: esquerda/direita andam na linha (com volta), cima/baixo na coluna (com volta).
func _link_focus() -> void:
	var n := _buttons.size()
	var rows := ceili(float(n) / float(COLS))
	for i in n:
		var b := _buttons[i]
		var r := i / COLS
		var c := i % COLS
		var row_len := mini(COLS, n - r * COLS)
		b.focus_neighbor_left = b.get_path_to(_buttons[r * COLS + posmod(c - 1, row_len)])
		b.focus_neighbor_right = b.get_path_to(_buttons[r * COLS + posmod(c + 1, row_len)])
		var up := posmod(r - 1, rows) * COLS + c
		var down := posmod(r + 1, rows) * COLS + c
		b.focus_neighbor_top = b.get_path_to(_buttons[mini(up, n - 1)])
		b.focus_neighbor_bottom = b.get_path_to(_buttons[mini(down, n - 1)])
		b.focus_next = b.get_path_to(_buttons[(i + 1) % n])
		b.focus_previous = b.get_path_to(_buttons[posmod(i - 1, n)])


# ---------------------------------------------------------------- pintura

func _hover_cell(t: String, on: bool) -> void:
	(_cells[t] as Dictionary)["hover"] = on
	_paint_cell(t)


func _paint_cell(t: String) -> void:
	var cell: Dictionary = _cells[t]
	var lv := Mastery.level(t)
	var tint := UiIcons.type_color(t)
	var maxed := lv >= Mastery.max_level
	var on := t == _selected
	var box: StyleBoxFlat = cell["box"]
	var base := UiStyle.PANEL.lerp(tint, 0.22) if on else (UiStyle.PANEL.lerp(tint, 0.08) if bool(cell["hover"]) else UiStyle.PANEL)
	box.bg_color = base
	box.border_color = tint if on else (UiStyle.GOLD.darkened(0.25) if maxed else UiStyle.EDGE)
	box.border_width_top = 2
	box.border_width_left = 5
	(cell["button"] as Button).queue_redraw()
	var nm: Label = cell["name"]
	nm.add_theme_color_override("font_color", tint.lightened(0.35) if on else UiStyle.TEXT)
	var lvl: Label = cell["level"]
	lvl.text = "MÁXIMO" if maxed else "NV. %d/%d" % [lv, Mastery.max_level]
	lvl.add_theme_color_override("font_color", UiStyle.GOLD if maxed else (UiStyle.TEXT if lv > 0 else UiStyle.MUTED))
	(cell["bar"] as Control).queue_redraw()


func _paint_detail() -> void:
	var t := _selected
	var tint := _tint
	var maxed := _lv >= Mastery.max_level
	_detail_box.border_color = tint.darkened(0.2)
	_swatch.color = tint
	_d_name.text = Mastery.type_name(t).to_upper()
	_d_name.add_theme_color_override("font_color", tint.lightened(0.2))
	_d_level.text = "NV. %d / %d" % [_lv, Mastery.max_level]
	_d_level.add_theme_color_override("font_color", UiStyle.GOLD if maxed else UiStyle.TEXT)
	_d_theme.text = "Os níveis 10, 20 e 30 fortalecem: %s" % Mastery.theme_state(t)
	_track.queue_redraw()
	if maxed:
		_next_key.text = "MÁXIMO"
		_next_text.text = "todos os %d níveis ganhos" % Mastery.max_level
		_next_box.border_color = UiStyle.GOLD
	else:
		_next_key.text = "PRÓXIMO · NV. %d" % (_lv + 1)
		_next_text.text = Mastery.perk_label(_lv + 1, t)
		_next_box.border_color = tint if Mastery.is_theme(_lv + 1) else UiStyle.EDGE_HI
	_next_text.add_theme_color_override("font_color", tint.lightened(0.3) if not maxed and Mastery.is_theme(_lv + 1) else UiStyle.TEXT)
	_paint_levels(t, tint)
	_paint_bonus(t, tint)
	_paint_mons(t, tint)


## Trilho de 30 casas: ganhas na cor do tipo, a próxima com borda dourada, temáticos com a casa mais alta.
func _draw_track() -> void:
	var n := Mastery.max_level
	var w := _track.size.x
	var gap := 2.0
	var cw := (w - gap * float(n - 1)) / float(n)
	for i in n:
		var lvl := i + 1
		var theme := Mastery.is_theme(lvl)
		var r := Rect2(float(i) * (cw + gap), 0.0 if theme else 2.0, cw, _track.size.y if theme else _track.size.y - 4.0)
		if lvl <= _lv:
			_track.draw_rect(r, _tint.lightened(0.15) if theme else _tint)
		else:
			_track.draw_rect(r, MasteryKit.DIM)
			_track.draw_rect(r, _tint.darkened(0.3) if theme else MasteryKit.DIM_EDGE, false, 1.0)
		if lvl == _lv + 1:
			_track.draw_rect(r.grow(1.0), UiStyle.GOLD, false, 1.0)


func _paint_levels(t: String, tint: Color) -> void:
	var rows := Mastery.level_rows(t)
	for i in rows.size():
		var data: Dictionary = rows[i]
		var row: Dictionary = _level_rows[i]
		var got := bool(data["got"])
		var theme := bool(data["theme"])
		var next := int(data["n"]) == _lv + 1
		var box: StyleBoxFlat = row["box"]
		if got:
			box.bg_color = UiStyle.PANEL_HI.lerp(tint, 0.18 if theme else 0.06)
			box.border_color = tint.darkened(0.3) if theme else UiStyle.EDGE
		elif next:
			box.bg_color = UiStyle.PANEL_HI
			box.border_color = UiStyle.GOLD
		else:
			box.bg_color = UiStyle.PANEL.darkened(0.25)
			box.border_color = UiStyle.PANEL.lightened(0.06)
		box.border_width_left = 4 if theme or next else 1
		if theme and not next:
			box.border_color = tint if got else tint.darkened(0.45)
		(row["card"] as Control).queue_redraw()
		var num: Label = row["num"]
		num.text = str(int(data["n"]))
		num.add_theme_color_override("font_color", UiStyle.GOLD if next else (tint.lightened(0.3) if theme else (UiStyle.GREEN if got else LOCKED)))
		var text: Label = row["text"]
		text.text = str(data["text"])
		var ink := UiStyle.TEXT if got or next else LOCKED
		if theme:
			ink = tint.lightened(0.35) if got or next else tint.darkened(0.15).lerp(LOCKED, 0.4)
		text.add_theme_color_override("font_color", ink)
		(text as Label).add_theme_font_override("font", UiStyle.bold if theme else UiStyle.regular)
	# A lista abre perto do próximo nível.
	_levels_scroll.scroll_vertical = int(maxf(0.0, float(_lv - 3)) * (LEVEL_ROW_H + 3.0))


func _paint_bonus(t: String, tint: Color) -> void:
	for child in _bonus_list.get_children():
		_bonus_list.remove_child(child)
		child.queue_free()
	_bonus_head.text = "NO NÍVEL %d VOCÊ GANHA" % _lv
	var lines := Mastery.total_lines(t, _lv)
	var w := _inner_w(BONUS_RECT)
	if lines.is_empty():
		var none := UiStyle.label("Nada ainda. Cada medalha de um Pokémon deste tipo dá +1 nível.", UiStyle.regular, 10, UiStyle.MUTED, true)
		none.custom_minimum_size = Vector2(w, 0)
		_bonus_list.add_child(none)
		return
	var themes := mini(3, int(Mastery.mods_at(_lv)["themes"]))
	for i in lines.size():
		var theme := i >= lines.size() - themes
		var l := UiStyle.label(lines[i], UiStyle.bold if theme else UiStyle.regular, 10, tint.lightened(0.35) if theme else UiStyle.TEXT, true)
		l.custom_minimum_size = Vector2(w, 0)
		_bonus_list.add_child(l)


func _paint_mons(t: String, tint: Color) -> void:
	for child in _mons_list.get_children():
		_mons_list.remove_child(child)
		child.queue_free()
	_mon_lines.clear()
	var ros := Mastery.roster(t)
	var prim: Array[int] = ros["prim"]
	var sec: Array[int] = ros["sec"]
	_mons_head.text = "SEUS POKÉMON · %d" % (prim.size() + sec.size())
	var w := _inner_w(MONS_RECT)
	if prim.is_empty() and sec.is_empty():
		var none := UiStyle.label("Você ainda não tem Pokémon de %s." % Mastery.type_name(t), UiStyle.regular, 10, UiStyle.MUTED, true)
		none.custom_minimum_size = Vector2(w, 0)
		_mons_list.add_child(none)
		_mons_scroll.scroll_vertical = 0
		return
	if not prim.is_empty():
		_mons_list.add_child(_group_head("TIPO PRINCIPAL · %d" % prim.size(), w))
		for dex in prim:
			_mons_list.add_child(_mon_row(dex, false, tint, w))
	if not sec.is_empty():
		_mons_list.add_child(_group_head("HÍBRIDOS · TIPO SECUNDÁRIO · %d" % sec.size(), w))
		var why := UiStyle.label("pedem o dobro de derrotados por medalha", UiStyle.regular, 9, UiStyle.MUTED, true)
		why.custom_minimum_size = Vector2(w, 0)
		_mons_list.add_child(why)
		for dex in sec:
			_mons_list.add_child(_mon_row(dex, true, tint, w))
	_mons_scroll.scroll_vertical = 0


func _group_head(text: String, w: float) -> Label:
	var l := UiStyle.label(text, UiStyle.bold, 9, UiStyle.MUTED)
	l.custom_minimum_size = Vector2(w, 16)
	l.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return l


## Uma linha por Pokémon: retrato, nome, medalhas e a barra até a próxima medalha (ou "Maestria máxima").
func _mon_row(dex: int, sec: bool, tint: Color, w: float) -> Control:
	var m := Mastery.marks(dex, sec)
	var count := int(m.get("count", 0))
	var have := Mastery.kills_of(dex)
	var need := Mastery.next_need(dex, sec)
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(w, MON_ROW_H)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(UiStyle.PANEL_HI.darkened(0.15), UiStyle.EDGE, 1, 0).duplicate() as StyleBoxFlat
	box.content_margin_left = 4
	box.content_margin_right = 6
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	card.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(_portrait(dex, tint))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)
	var nm := str(Stats.mon_of(dex).get("name", "#%d" % dex))
	var name_l := UiStyle.label(nm, UiStyle.bold, 11, UiStyle.TEXT)
	name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_l.custom_minimum_size = Vector2(20, 0)
	name_l.clip_text = true
	top.add_child(name_l)
	top.add_child(MasteryKit.medals(count, 0, tint, Mastery.max_medals))
	var line := ""
	if need <= 0:
		var done := UiStyle.label("Maestria máxima", UiStyle.bold, 9, UiStyle.GOLD)
		info.add_child(done)
		line = "%s|%d|max" % [nm, count]
	else:
		info.add_child(MasteryKit.bar(MasteryKit.frac_of(have, need), tint, 6.0))
		var txt := UiStyle.label("%s derrotados" % MasteryKit.count_text(have, need), UiStyle.regular, 9, UiStyle.MUTED)
		info.add_child(txt)
		line = "%s|%d|%d/%d" % [nm, count, have, need]
	_mon_lines.append(("sec|" if sec else "prim|") + line)
	return card


## Retrato parado (primeiro quadro da folha Idle, recortado), em escala inteira sobre um nicho na cor do tipo.
func _portrait(dex: int, tint: Color) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := HudKit.idle_portrait(dex)
	c.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, c.size)
		c.draw_rect(r, UiStyle.PANEL.darkened(0.3))
		c.draw_rect(Rect2(2, r.size.y * 0.55, r.size.x - 4, r.size.y * 0.45 - 2), Color(tint, 0.22))
		c.draw_rect(r, tint.darkened(0.4), false, 1.0)
		if tex:
			c.draw_texture_rect(tex, HudKit.portrait_rect(tex, r, 4.0, 3.0, 2.0), false))
	return c
