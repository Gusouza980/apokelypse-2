extends Control

## Gacha da tela inicial (plano gacha-maquina, T2): a máquina de cápsulas no centro-esquerda, o que
## pode sair do banner à direita (silhueta para quem você ainda não tem), tickets como canhotos e
## os botões de girar. Montada em código, nós criados uma vez; trocar de banner só repinta.
## Gasta os tickets ganhos na run (gacha_roll.gd tem a regra).

signal closed

const GENS: Array[String] = [
	"KANTO", "JOHTO", "HOENN", "SINNOH", "TESELIA", "KALOS", "ALOLA", "GALAR", "PALDEA",
]
const Roll := preload("res://scripts/gacha_roll.gd")
const Machine := preload("res://scripts/gacha_machine.gd")

const MACHINE_AT := Vector2(96, 112)
const PANEL_AT := Vector2(470, 100)
const COLS := 10
const CELL := 44.0
const GAP := 3.0
const PANEL_H := 474.0
const CELLS := 70
const BG_TOP := Color("0b0f1e")
const BG_BOT := Color("1a1330")
const ONE_COLOR := Color("ff9a3d")
const TEN_COLOR := Color("3dd6c6")
const SIL_TINT := Color("36406a")
# Cena da cápsula (T3): onde ela sai, onde pousa e onde abre (coordenadas da tela do gacha).
const DOOR := Vector2(96, 112) + Vector2(50, 127) * 3.0
const FLOOR_Y := 112.0 + 138.0 * 3.0
const CAP := 36.0
const CAP_SCALE := 5.0
const MON_MAX := 240.0
const SHINY_INK := Color("ffe9a0")
const PROMPT_DONE := "[ENTER] CONTINUAR      [ESC] FECHAR"
const PROMPT_CHOOSE := "[ENTER] ESCOLHER      [ESC] MANTER O MEU"

var _gen := 1
var _meta: Dictionary = {}
var _machine: GachaMachine
var _sign_label: Label
var _count: Label
var _cells: Array[Panel] = []
var _cell_dex: Array[int] = []
var _odds: Label
## "SAI %" de cada bola, com os pesos já deslocados pela Mão experiente no gacha (refresh).
var _sai: Array[Label] = []
var _one_stock: Label
var _ten_stock: Label
var _one: Button
var _ten: Button
var _one_cost: Label
var _ten_cost: Label
var _hint: Label
var _sil: ShaderMaterial
var _pending: Dictionary = {}
var _tex_cache: Dictionary = {}
var _styles: Dictionary = {}
var _tween: Tween
# Cena da tiragem.
var _busy := false
var _done := false
var _seq: Tween
var _subs: Array[Tween] = []
var _stage: Control
var _veil: ColorRect
var _burst: ColorRect
var _capsule: Control
var _half_top: TextureRect
var _half_bot: TextureRect
var _mon: TextureRect
var _mon_mat: ShaderMaterial
var _flash: ColorRect
var _ball_lbl: Label
var _name_lbl: Label
var _stamp: Panel
var _coin_lbl: Label
## Trait que veio na tirada (plano 2026-12-09-traits): nome na cor da raridade, efeito, "NOVA" ou "JÁ TINHA".
var _trait_lbl: Label
var _prompt: Label
var _sparks: CPUParticles2D
var _ten_mode := false
var _iv_card: IvCard
var _iv_lbl: Label
var _cont: Button
var _compare_open := false
var _compare_slot := -1
var _iv_item: Dictionary = {}
var _scene_center := Vector2(528.0, 290.0)
var _items: Array[Dictionary] = []
var _slots: Array[Dictionary] = []
var _grid: Control
## Aceita de uma vez todos os IVs melhores da tiragem de 10 (plano 2026-12-12-gacha-resultado-aceitar-todos).
var _accept: Button
var _best := 0
var _order: Array[int] = []
var _chips: Array[ColorRect] = []
var _coin_hdr: Label
var _coin_icon: Control
var _coins_shown := 0
var _rainbow := false
var _t := 0.0
var _warmed := false
var _warm_left := 0


func _ready() -> void:
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	_meta = meta if meta is Dictionary else {}
	_sil = ShaderMaterial.new()
	_sil.shader = load("res://shaders/dex_silhouette.gdshader")
	_sil.set_shader_parameter("tint", SIL_TINT)
	# Âncoras de tela cheia já ocupam o pai (a moldura do título).
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_header()
	_build_machine()
	_build_panel()
	_build_buttons()
	_build_stage()
	visibility_changed.connect(_on_visibility)
	_paint()
	refresh()


func _draw() -> void:
	# Fundo: degradê noturno, feixe de luz sobre a máquina e o piso.
	var w := size.x
	var h := size.y
	var rect := PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)])
	draw_polygon(rect, PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))
	var cx := MACHINE_AT.x + GachaMachine.UNITS.x * GachaMachine.PX * 0.5
	var beam := PackedVector2Array([Vector2(cx - 40, 0), Vector2(cx + 40, 0), Vector2(cx + 250, 600), Vector2(cx - 250, 600)])
	draw_polygon(beam, PackedColorArray([Color(1, 0.85, 0.5, 0.16), Color(1, 0.85, 0.5, 0.16), Color(1, 0.85, 0.5, 0.0), Color(1, 0.85, 0.5, 0.0)]))
	var floor_y := MACHINE_AT.y + GachaMachine.UNITS.y * GachaMachine.PX - 6.0
	draw_rect(Rect2(0, floor_y, w, h - floor_y), Color(0.05, 0.04, 0.1, 0.9))
	draw_rect(Rect2(0, floor_y, w, 3), Color(1, 1, 1, 0.08))
	for k in 24:
		draw_rect(Rect2(float(k) * 48.0 + (24.0 if k % 2 == 0 else 0.0), floor_y + 14.0, 24, 3), Color(1, 1, 1, 0.04))


func focus_default() -> void:
	if _one:
		_one.grab_focus.call_deferred()


## Tickets, custo dos botões e o que você já tem do banner.
func refresh() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	var n := int(cfg.tickets) if cfg else 0
	var ten := int(cfg.tickets_ten) if cfg else 0
	_one_stock.text = "x %d" % n
	_ten_stock.text = "x %d" % ten
	_one_cost.text = "1 TICKET"
	_ten_cost.text = "10 TICKETS" if n >= 10 or ten < 1 else "1 TICKET x10"
	for pair: Array in [[_one, 1], [_ten, 10]]:
		var btn := pair[0] as Button
		btn.modulate = Color.WHITE if Roll.can_pull(int(pair[1])) else Color(1, 1, 1, 0.45)
	_coin_hdr.text = UiStyle.thousands(_coins_shown if _busy else _coins())
	var weights := Roll.ball_weights(get_tree())
	for r in _sai.size():
		_sai[r].text = "SAI %s" % odds_text(weights[r])
	_fill_grid()


## Chance de uma bola em texto: "35%", ou "26,7%" quando o peso deslocado não é inteiro (os pesos somam 100).
static func odds_text(weight: float) -> String:
	var tenth := roundi(weight * 10.0)
	if tenth % 10 == 0:
		return "%d%%" % (tenth / 10)
	return ("%.1f%%" % (float(tenth) / 10.0)).replace(".", ",")


func _coins() -> int:
	var save := get_node_or_null("/root/SaveGame")
	return int(save.call("coins")) if save else 0


func _build_header() -> void:
	var title := UiStyle.label("GACHA", UiStyle.bold, 30, Color("ffe27a"))
	title.position = Vector2(34, 22)
	add_child(title)
	var sub := UiStyle.label("MAQUINA DE CAPSULAS", UiStyle.regular, 11, UiStyle.MUTED)
	sub.position = Vector2(36, 62)
	add_child(sub)
	var back := Button.new()
	back.text = "VOLTAR [ESC]"
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override("font", UiStyle.bold)
	back.add_theme_font_size_override("font_size", 12)
	_flat(back, Color("2b2347"), Color("5a4c8a"))
	back.pressed.connect(func() -> void: closed.emit())
	add_child(back)
	back.set_anchors_preset(PRESET_TOP_RIGHT)
	back.offset_left = -190.0
	back.offset_right = -40.0
	back.offset_top = 22.0
	back.offset_bottom = 56.0
	# Canhotos: ticket comum (laranja) e ticket ×10 (verde-água), cada um com a quantidade.
	var stock := Control.new()
	stock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(stock)
	stock.set_anchors_preset(PRESET_TOP_RIGHT)
	stock.offset_left = -690.0
	stock.offset_right = -200.0
	stock.offset_top = 20.0
	stock.offset_bottom = 60.0
	var ticket_one := _ticket_icon(ONE_COLOR)
	ticket_one.position = Vector2(0, 4)
	stock.add_child(ticket_one)
	_one_stock = UiStyle.label("x 0", UiStyle.bold, 18, UiStyle.GOLD)
	_one_stock.position = Vector2(66, 8)
	stock.add_child(_one_stock)
	var ticket_ten := _ticket_icon(TEN_COLOR)
	ticket_ten.position = Vector2(150, 4)
	stock.add_child(ticket_ten)
	_ten_stock = UiStyle.label("x 0", UiStyle.bold, 18, TEN_COLOR)
	_ten_stock.position = Vector2(216, 8)
	stock.add_child(_ten_stock)
	_coin_icon = Control.new()
	_coin_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_coin_icon.position = Vector2(304, 9)
	_coin_icon.size = Vector2(21, 21)
	_coin_icon.draw.connect(_draw_coin)
	stock.add_child(_coin_icon)
	_coin_hdr = UiStyle.label("0", UiStyle.bold, 18, UiStyle.TEXT)
	_coin_hdr.position = Vector2(334, 8)
	stock.add_child(_coin_hdr)
	var x10 := UiStyle.label("10", UiStyle.bold, 12, Color("0a2a28"))
	x10.position = Vector2(21, 8)
	ticket_ten.add_child(x10)
	var x1 := UiStyle.label("1", UiStyle.bold, 12, Color("3a1a05"))
	x1.position = Vector2(25, 8)
	ticket_one.add_child(x1)


func _ticket_icon(col: Color) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(54, 30)
	c.size = Vector2(54, 30)
	c.draw.connect(func() -> void: GachaMachine.draw_ticket(c, Rect2(Vector2.ZERO, c.size), col, BG_TOP))
	return c


func _build_machine() -> void:
	_machine = GachaMachine.new()
	_machine.position = MACHINE_AT
	add_child(_machine)
	# Nome do banner dentro do visor escuro do letreiro.
	_sign_label = UiStyle.label("KANTO", UiStyle.bold, 22, Color("ffe27a"))
	_sign_label.add_theme_color_override("font_outline_color", Color("3a0a0c"))
	_sign_label.add_theme_constant_override("outline_size", 4)
	_sign_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sign_label.position = MACHINE_AT + Vector2(21, 2.4) * GachaMachine.PX
	_sign_label.size = Vector2(58, 11) * GachaMachine.PX
	_sign_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_sign_label)
	for side in [-1, 1]:
		var arrow := Button.new()
		arrow.text = "<" if side < 0 else ">"
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_override("font", UiStyle.bold)
		arrow.add_theme_font_size_override("font_size", 22)
		_flat(arrow, Color("8e1a1e"), Color("2a0f14"))
		var at_x := 9.0 if side < 0 else 78.0
		arrow.position = MACHINE_AT + Vector2(at_x, 3) * GachaMachine.PX
		arrow.size = Vector2(13, 11) * GachaMachine.PX
		arrow.pressed.connect(_step_gen.bind(side))
		add_child(arrow)
	_sign_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_machine.gens = GENS.size()


func _build_panel() -> void:
	var w := float(COLS) * CELL + float(COLS - 1) * GAP + 28.0
	var panel := Panel.new()
	panel.position = PANEL_AT
	panel.size = Vector2(w, PANEL_H)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiStyle.box(Color(0.05, 0.06, 0.12, 0.85), Color("3a3c66"), 3, 0))
	add_child(panel)
	var head := UiStyle.label("O QUE PODE SAIR", UiStyle.bold, 14, UiStyle.TEXT)
	head.position = PANEL_AT + Vector2(14, 12)
	add_child(head)
	_count = UiStyle.label("0 / 0 SEUS", UiStyle.bold, 14, UiStyle.GOLD)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count.position = PANEL_AT + Vector2(w - 14 - 220, 12)
	_count.size = Vector2(220, 18)
	add_child(_count)
	var grid_at := PANEL_AT + Vector2(14, 40)
	for i in CELLS:
		var cell := Panel.new()
		cell.size = Vector2(CELL, CELL)
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.position = grid_at + Vector2(float(i % COLS) * (CELL + GAP), float(i / COLS) * (CELL + GAP))
		var spr := TextureRect.new()
		spr.name = "Mini"
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr.stretch_mode = TextureRect.STRETCH_SCALE
		spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cell.add_child(spr)
		cell.visible = false
		add_child(cell)
		_cells.append(cell)
		_cell_dex.append(-1)
	# As quatro bolas: a cápsula, o nome, a chance de sair e a chance de IV melhor num repetido.
	var cards_at := PANEL_AT + Vector2(14, 40.0 + 7.0 * (CELL + GAP) + 6.0)
	var card_w := (float(COLS) * CELL + float(COLS - 1) * GAP - 24.0) / 4.0
	var outcome: PackedInt32Array = get_node("/root/Balance").get("iv_outcome")
	for r in 4:
		var card := Panel.new()
		card.position = cards_at + Vector2(float(r) * (card_w + 8.0), 0)
		card.size = Vector2(card_w, 54)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_stylebox_override("panel", UiStyle.box(Color(GachaMachine.BALL_COLOR[r], 0.12), Color(GachaMachine.BALL_COLOR[r], 0.7), 2, 0))
		add_child(card)
		var icon := TextureRect.new()
		icon.texture = GachaMachine.capsule(r)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.position = Vector2(6, 9)
		icon.size = Vector2(36, 36)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(icon)
		var name := UiStyle.label(GachaMachine.BALL_NAME[r].split(" ")[0].to_upper(), UiStyle.bold, 11, GachaMachine.BALL_COLOR[r].lightened(0.25))
		name.position = Vector2(46, 6)
		card.add_child(name)
		var sai := UiStyle.label("", UiStyle.regular, 10, UiStyle.TEXT)
		sai.position = Vector2(46, 24)
		card.add_child(sai)
		_sai.append(sai)
		var better := UiStyle.label("IV+ %d%%" % outcome[r * 3 + 2], UiStyle.regular, 10, UiStyle.GOLD)
		better.position = Vector2(46, 37)
		card.add_child(better)
	var notes_at := cards_at + Vector2(0, 62)
	_odds = UiStyle.label("", UiStyle.regular, 10, UiStyle.MUTED)
	_odds.position = notes_at
	add_child(_odds)
	var iv_note := UiStyle.label("IV+: CHANCE DE O REPETIDO TRAZER IV MELHOR QUE O SEU", UiStyle.regular, 10, UiStyle.MUTED)
	iv_note.position = notes_at + Vector2(0, 15)
	add_child(iv_note)


func _build_buttons() -> void:
	var w := float(COLS) * CELL + float(COLS - 1) * GAP + 28.0
	var by := PANEL_AT.y + PANEL_H + 14.0
	var bw := (w - 16.0) * 0.5
	_one = _big_button("GIRAR x1", "[ENTER]", ONE_COLOR, Vector2(PANEL_AT.x, by), bw)
	_ten = _big_button("GIRAR x10", "[X]", TEN_COLOR, Vector2(PANEL_AT.x + bw + 16.0, by), bw)
	_one.name = "Tirar1"
	_one.pressed.connect(_spin.bind(1))
	_ten.pressed.connect(_spin.bind(10))
	_one_cost = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_one_cost.position = Vector2(PANEL_AT.x + 4, by + 62)
	add_child(_one_cost)
	_ten_cost = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_ten_cost.position = Vector2(PANEL_AT.x + bw + 20.0, by + 62)
	add_child(_ten_cost)
	_hint = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED, true)
	_hint.position = Vector2(PANEL_AT.x, by + 82)
	_hint.size = Vector2(w, 40)
	add_child(_hint)
	for btn in [_one, _ten]:
		btn.gui_input.connect(_button_input)


## Botão grande de pixel art: face colorida, contorno escuro e lábio mais escuro embaixo.
func _big_button(text: String, key: String, col: Color, at: Vector2, width: float) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.position = at
	btn.set_meta("home_x", at.x)
	btn.size = Vector2(width, 56)
	btn.add_theme_font_override("font", UiStyle.bold)
	btn.add_theme_font_size_override("font_size", 20)
	btn.add_theme_constant_override("outline_size", 0)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(which, Color("2a0f14"))
	var face := _face(col, Color("2a0f14"), 6)
	var lit := _face(col.lightened(0.18), Color("2a0f14"), 6)
	var down := _face(col.darkened(0.12), Color("2a0f14"), 2)
	var ring := _face(col, Color.WHITE, 6)
	btn.add_theme_stylebox_override("normal", face)
	btn.add_theme_stylebox_override("hover", lit)
	btn.add_theme_stylebox_override("pressed", down)
	btn.add_theme_stylebox_override("focus", ring)
	var tag := UiStyle.label(key, UiStyle.bold, 11, Color("2a0f14"))
	tag.position = Vector2(12, 4)
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tag.set_anchors_preset(PRESET_TOP_LEFT)
	btn.add_child(tag)
	add_child(btn)
	return btn


func _face(col: Color, edge: Color, lip: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = col
	b.border_color = edge
	b.set_border_width_all(3)
	b.border_width_bottom = 3 + lip
	b.content_margin_top = 12.0
	b.content_margin_bottom = 4.0
	return b


func _flat(btn: Button, fill: Color, edge: Color) -> void:
	var box := UiStyle.box(fill, edge, 3, 0)
	var lit := UiStyle.box(fill.lightened(0.18), edge, 3, 0)
	btn.add_theme_stylebox_override("normal", box)
	btn.add_theme_stylebox_override("pressed", box)
	btn.add_theme_stylebox_override("hover", lit)
	btn.add_theme_stylebox_override("focus", lit)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(which, Color("ffe27a"))


## ←→ nos botões trocam o banner (e não o foco).
func _button_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_left"):
		_step_gen(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_step_gen(1)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if _compare_open and event.is_action_pressed("ui_cancel"):
		_close_compare()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	if _ten_mode and _done and not _compare_open and (key and key.pressed and not key.echo and key.keycode == KEY_T
			or pad and pad.pressed and pad.button_index == JOY_BUTTON_Y):
		_accept_better()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo \
			and (event as InputEventKey).keycode == KEY_X:
		_spin(10)
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_X:
				_spin(10)
			JOY_BUTTON_LEFT_SHOULDER:
				_step_gen(-1)
			JOY_BUTTON_RIGHT_SHOULDER:
				_step_gen(1)
			_:
				return
		get_viewport().set_input_as_handled()


func _step_gen(dir: int) -> void:
	if _busy:
		return
	_gen = (_gen - 1 + dir + GENS.size()) % GENS.size() + 1
	_paint()
	_fill_grid()


func _paint() -> void:
	_sign_label.text = GENS[_gen - 1]
	_machine.gen = _gen


## As formas iniciais do banner por número da Pokédex, todas iguais (sem raridade); quem você ainda não
## tem aparece em silhueta. Os cartões das bolas ficam embaixo (montados no _build_panel).
func _fill_grid() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	var list: Array[int] = Roll.banner(_gen).duplicate()
	list.sort()
	var owned := 0
	for i in CELLS:
		var cell := _cells[i]
		if i >= list.size():
			cell.visible = false
			_cell_dex[i] = -1
			continue
		var dex := list[i]
		var own: bool = cfg != null and bool(cfg.call("owns", dex))
		if own:
			owned += 1
		cell.visible = true
		cell.add_theme_stylebox_override("panel", _cell_style(own))
		var spr := cell.get_node("Mini") as TextureRect
		spr.material = null if own else _sil
		if _cell_dex[i] != dex:
			_cell_dex[i] = dex
			_place(spr, dex)
	_count.text = "%d / %d SEUS" % [owned, list.size()]
	_odds.text = "CADA INICIAL: 1 EM %d, DE QUALQUER BOLA   BRILHANTE: 1 EM 100" % list.size()


func _cell_style(own: bool) -> StyleBoxFlat:
	var key := 1 if own else 0
	if _styles.has(key):
		return _styles[key]
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.55, 0.65, 0.85, 0.14 if own else 0.05)
	b.border_color = Color(0.7, 0.78, 0.95, 0.7 if own else 0.25)
	b.set_border_width_all(2)
	_styles[key] = b
	return b


## Põe o sprite da forma na célula: tamanho inteiro do quadro (nitidez) e textura quando carregar.
func _place(spr: TextureRect, dex: int) -> void:
	var spec: Dictionary = (_meta.get(str(dex), {}) as Dictionary).get("Idle", {})
	var fw := float(spec.get("w", 32))
	var fh := float(spec.get("h", 32))
	var k := maxf(1.0, floorf((CELL - 6.0) / maxf(fw, fh)))
	if maxf(fw, fh) > CELL - 6.0:
		k = (CELL - 6.0) / maxf(fw, fh)
	spr.size = Vector2(fw, fh) * k
	spr.position = (Vector2(CELL, CELL) - spr.size) * 0.5
	spr.texture = null
	if _tex_cache.has(dex):
		spr.texture = _tex_cache[dex]
		return
	var path := "res://assets/pokemon/%d/Idle.png" % dex
	if not _pending.has(path):
		ResourceLoader.load_threaded_request(path)
		_pending[path] = [dex, Vector2(fw, fh)]


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	if _warm_left > 0:
		_warm_left -= 1
		if _warm_left == 0:
			_stage.modulate.a = 1.0
			_mon.visible = _busy and _mon.visible
			_stage.visible = _busy
	if _busy:
		_ambient()
	if _pending.is_empty():
		return
	for path: String in _pending.keys():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
			continue
		var info: Array = _pending[path]
		_pending.erase(path)
		var sheet := ResourceLoader.load_threaded_get(path) as Texture2D
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(Vector2.ZERO, info[1] as Vector2)
		var dex: int = info[0]
		_tex_cache[dex] = at
		for i in CELLS:
			if _cell_dex[i] == dex:
				(_cells[i].get_node("Mini") as TextureRect).texture = at


## Gira a máquina. Durante a cena, o botão só adianta; nunca gasta outro ticket.
func _spin(count: int) -> void:
	if _busy:
		_advance()
		return
	if not Roll.can_pull(count):
		_deny(_one if count == 1 else _ten)
		return
	_coins_shown = _coins()
	var save := get_node("/root/SaveGame")
	var got: Array = []
	if save.sync != null:
		_busy = true
		var was_paused := get_tree().paused
		get_tree().paused = true
		var response: Dictionary = await save.sync.transact({"kind":"pull","count":count,"gen":_gen})
		get_tree().paused = was_paused
		_busy = false
		got = response.get("draws", [])
		for row: Dictionary in got:
			row.iv = PackedInt32Array(row.iv)
			row.ref = PackedInt32Array(row.ref)
	else:
		got = Roll.pull(count, _gen)
	if got.is_empty():
		return
	_busy = true
	refresh()
	_hint.text = ""
	if count == 1:
		_play_single(got[0] as Dictionary)
	else:
		_play_ten(got)


## Sem ticket: o botão treme e a mensagem diz de onde eles vêm.
func _deny(btn: Button) -> void:
	Sfx.ui(Sfx.ERROR)
	_hint.add_theme_color_override("font_color", UiStyle.RED)
	_hint.text = "SEM TICKETS. ELES CAEM NA PARTIDA: 1 A CADA 750 SELVAGENS, E OS CHEFES PODEM SOLTAR O TICKET x10."
	if _tween and _tween.is_valid():
		_tween.kill()
	var home: float = btn.get_meta("home_x")
	_tween = create_tween()
	for dx in [8.0, -8.0, 6.0, -6.0, 3.0, 0.0]:
		_tween.tween_property(btn, "position:x", home + dx, 0.04)


# --- A cena da tiragem (T3) ---------------------------------------------------------------------

func _draw_coin() -> void:
	var u := 3.0
	var rows := [[2, 3], [1, 5], [0, 7], [0, 7], [0, 7], [1, 5], [2, 3]]
	for y in rows.size():
		var row: Array = rows[y]
		_coin_icon.draw_rect(Rect2(float(row[0]) * u, float(y) * u, float(row[1]) * u, u), Color("2a1a05"))
	for y in range(1, 6):
		var row: Array = rows[y]
		_coin_icon.draw_rect(Rect2(float(row[0] + 1) * u, float(y) * u, float(row[1] - 2) * u, u), Color("ffcb3d"))
	_coin_icon.draw_rect(Rect2(2 * u, 2 * u, u, u), Color("fff0a8"))


func _build_stage() -> void:
	_stage = Control.new()
	_stage.name = "Cena"
	_stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.visible = false
	_stage.gui_input.connect(_stage_input)
	add_child(_stage)
	_veil = ColorRect.new()
	_veil.color = Color(0.02, 0.01, 0.06, 0.0)
	_veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_veil)
	_build_grid()
	var center := _center()
	_burst = ColorRect.new()
	_burst.size = Vector2(1100, 1100)
	_burst.position = center - _burst.size * 0.5
	_burst.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var burst_mat := ShaderMaterial.new()
	burst_mat.shader = load("res://shaders/gacha_burst.gdshader")
	_burst.material = burst_mat
	_stage.add_child(_burst)
	_capsule = Control.new()
	_capsule.size = Vector2(CAP, CAP)
	_capsule.pivot_offset = Vector2(CAP, CAP) * 0.5
	_capsule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_half_top = _half(Rect2(0, 0, 12, 6), Vector2(0, 0))
	_half_bot = _half(Rect2(0, 6, 12, 6), Vector2(0, CAP * 0.5))
	_stage.add_child(_capsule)
	_mon = TextureRect.new()
	_mon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_mon.stretch_mode = TextureRect.STRETCH_SCALE
	_mon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mon_mat = ShaderMaterial.new()
	_mon_mat.shader = load("res://shaders/gacha_reveal.gdshader")
	_mon.material = _mon_mat
	_stage.add_child(_mon)
	_sparks = _make_sparks(_stage, _center())
	_flash = ColorRect.new()
	_flash.color = Color(1, 1, 1, 0)
	_flash.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_flash)
	_ball_lbl = _stage_label(36, center.y + 150.0)
	_ball_lbl.add_theme_color_override("font_outline_color", Color("1a0a14"))
	_ball_lbl.add_theme_constant_override("outline_size", 8)
	_name_lbl = _stage_label(22, center.y + 200.0)
	_name_lbl.add_theme_color_override("font_outline_color", Color("1a0a14"))
	_name_lbl.add_theme_constant_override("outline_size", 6)
	_coin_lbl = _stage_label(20, center.y + 240.0)
	_coin_lbl.add_theme_color_override("font_color", Color("ffcb3d"))
	_coin_lbl.add_theme_color_override("font_outline_color", Color("1a0a14"))
	_coin_lbl.add_theme_constant_override("outline_size", 6)
	_trait_lbl = _stage_label(13, center.y + 272.0)
	_trait_lbl.name = "TraitDaTirada"
	_trait_lbl.size.y = 46.0
	_trait_lbl.pivot_offset.y = 23.0
	_trait_lbl.add_theme_color_override("font_outline_color", Color("1a0a14"))
	_trait_lbl.add_theme_constant_override("outline_size", 5)
	_stamp = Panel.new()
	_stamp.size = Vector2(150, 56)
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.position = center + Vector2(80, -170)
	_stamp.rotation = -0.16
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.add_theme_stylebox_override("panel", UiStyle.box(Color("3fd46a"), Color("0d3a1c"), 4, 0))
	var stamp_text := UiStyle.label("NOVO!", UiStyle.bold, 30, Color("0d3a1c"))
	stamp_text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stamp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stamp.add_child(stamp_text)
	_stage.add_child(_stamp)
	_iv_card = IvCard.new()
	_iv_card.position = Vector2(1056.0 - IvCard.W - 30.0, 120.0)
	_iv_card.chosen.connect(_on_iv_chosen)
	_iv_card.closed.connect(_close_compare)
	_stage.add_child(_iv_card)
	_prompt = _stage_label(12, 664.0)
	_prompt.add_theme_color_override("font_color", UiStyle.MUTED)
	# Moedas que voam até o contador: poucas peças reaproveitadas.
	for _i in 8:
		var chip := ColorRect.new()
		chip.color = Color("ffcb3d")
		chip.size = Vector2(12, 12)
		chip.visible = false
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(chip)
		_chips.append(chip)


func _center() -> Vector2:
	return _scene_center


## Muda o centro da cena (o ×1 sai à esquerda, para o cartão de IVs caber à direita; o ×10 usa o meio).
func _set_center(c: Vector2) -> void:
	_scene_center = c
	_burst.position = c - _burst.size * 0.5
	_sparks.position = c
	_stamp.position = c + Vector2(80, -170)
	for l: Label in [_ball_lbl, _name_lbl, _coin_lbl, _trait_lbl]:
		l.position.x = c.x - 528.0


func _half(region: Rect2, at: Vector2) -> TextureRect:
	var r := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = GachaMachine.capsule(0)
	atlas.region = region
	r.texture = atlas
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_SCALE
	r.size = Vector2(CAP, CAP * 0.5)
	r.position = at
	r.pivot_offset = r.size * 0.5
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capsule.add_child(r)
	return r


func _stage_label(font_size: int, y: float) -> Label:
	var l := UiStyle.label("", UiStyle.bold, font_size, UiStyle.TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.position = Vector2(0, y)
	l.size = Vector2(1056, font_size + 12)
	l.pivot_offset = Vector2(528, (font_size + 12) * 0.5)
	l.visible = false
	_stage.add_child(l)
	return l


## Emissor de faíscas (quadrados pequenos que saltam e caem, em pixel art); a cor vem de _spark_burst.
func _make_sparks(parent: Node, at: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = at
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 1.0
	p.lifetime = 1.2
	p.direction = Vector2(0, -1)
	p.spread = 180.0
	p.initial_velocity_min = 180.0
	p.initial_velocity_max = 520.0
	p.gravity = Vector2(0, 520)
	p.scale_amount_min = 3.0
	p.scale_amount_max = 6.0
	p.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	parent.add_child(p)
	return p


## Dispara as faíscas na cor da bola (arco-íris no brilhante).
func _spark_burst(p: CPUParticles2D, r: int, shiny: bool, amount: int) -> void:
	var ramp := Gradient.new()
	if shiny:
		ramp.colors = PackedColorArray([Color.RED, Color.YELLOW, Color.GREEN, Color.CYAN, Color.MAGENTA])
		ramp.offsets = PackedFloat32Array([0.0, 0.25, 0.5, 0.75, 1.0])
	else:
		var col := GachaMachine.BALL_COLOR[r]
		ramp.colors = PackedColorArray([col.lightened(0.3), col, Color(col, 0.0)])
		ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	p.color_ramp = ramp
	p.amount = amount
	p.restart()
	p.emitting = true


func _on_visibility() -> void:
	# Fechar no meio da cena (Esc): a tiragem já foi feita, só recolhe a cena.
	if not is_visible_in_tree() and _busy:
		_end_scene()
	elif is_visible_in_tree() and not _warmed:
		_warm()


## Desenha a cena uma vez, quase transparente, ao abrir a tela: os shaders do brilho e da revelação
## compilam aqui e não no meio da primeira tiragem (um engasgo de ~20 ms).
func _warm() -> void:
	_warmed = true
	_warm_left = 3
	_stage.modulate.a = 0.004
	_stage.visible = true
	_mon.texture = GachaMachine.capsule(0)
	_mon.size = Vector2(64, 64)
	_mon.visible = true


func _stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		_advance()
		_stage.accept_event()


## Enter durante a cena adianta até o fim; com a cena no fim, volta para a máquina.
func _advance() -> void:
	if not _busy:
		return
	if _compare_open:
		_close_compare()
		return
	if _done:
		_end_scene()
		return
	_skip()


func _skip() -> void:
	if _seq and _seq.is_valid():
		_seq.custom_step(100.0)
	for sub in _subs:
		if sub.is_valid():
			sub.custom_step(100.0)
	_done = true
	_prompt.visible = true
	_settle()


func _end_scene() -> void:
	for t in _subs:
		if t.is_valid():
			t.kill()
	_subs.clear()
	if _seq and _seq.is_valid():
		_seq.kill()
	_busy = false
	_done = false
	_stage.visible = false
	_iv_card.visible = false
	_compare_open = false
	_machine.agitation = 1.0
	_machine.shake = Vector2.ZERO
	position = Vector2.ZERO
	_sparks.emitting = false
	_end_ten()
	refresh()
	if is_visible_in_tree():
		focus_default()


func _sub() -> Tween:
	var t := create_tween()
	_subs.append(t)
	return t


## Movimentos leves da cena parada: o Pokémon flutua, o aviso pisca, o brilhante muda de cor.
func _ambient() -> void:
	if _mon.visible and _done:
		_mon.position.y = _mon_home.y + sin(_t * 2.4) * 5.0
	if _prompt.visible:
		_prompt.modulate.a = 0.55 + 0.45 * sin(_t * 5.0)
	if _rainbow and _ball_lbl.visible:
		_ball_lbl.add_theme_color_override("font_color", Color.from_hsv(fposmod(_t * 0.6, 1.0), 0.55, 1.0))


var _mon_home := Vector2.ZERO


func _play_single(item: Dictionary) -> void:
	var r := int(item["ball"])
	var shiny := bool(item["shiny"])
	_rainbow = shiny
	_ten_mode = false
	_grid.visible = false
	_set_center(Vector2(380.0, 290.0))
	_prep_scene(r, shiny, GachaMachine.BALL_COLOR[r])
	_request_mon(int(item["dex"]), shiny)
	_stage.visible = true
	_done = false
	_seq = create_tween()
	_seq.tween_property(_veil, "color:a", 0.55, 0.25)
	_crank_sounds()
	_seq.tween_method(_crank_step, 0.0, 1.0, 0.9)
	_seq.tween_callback(_prep_mon.bind(int(item["dex"]), shiny))
	_seq.tween_callback(_capsule_out)
	_seq.tween_property(_capsule, "position:y", FLOOR_Y - CAP * 0.5, 0.55).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_seq.parallel().tween_property(_capsule, "position:x", DOOR.x + 44.0 - CAP * 0.5, 0.55)
	_seq.tween_interval(0.2)
	_finale(item, r, shiny)
	_seq.tween_callback(_ready_prompt)


## A abertura completa no centro, da cápsula ao selo: vale para o ×1 e para a melhor do ×10.
func _finale(item: Dictionary, r: int, shiny: bool) -> void:
	_seq.tween_property(_capsule, "position", _center() - Vector2(CAP, CAP) * 0.5, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_seq.parallel().tween_property(_capsule, "scale", Vector2.ONE * CAP_SCALE, 0.65).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_seq.parallel().tween_property(_veil, "color:a", 0.84, 0.65)
	var amp := 5.0 + float(r) * 3.0 + (4.0 if shiny else 0.0)
	var beats := 4.0 + float(r) * 2.0 + (4.0 if shiny else 0.0)
	var dur := 0.7 + 0.2 * float(r) + (0.4 if shiny else 0.0)
	_seq.tween_callback(Sfx.ui.bind(Sfx.SHAKE))
	_seq.tween_method(_shake_capsule.bind(amp, beats, r, shiny), 0.0, 1.0, dur)
	_seq.tween_callback(_open.bind(r, shiny))
	_seq.tween_interval(0.4)
	_seq.tween_method(_reveal_step, 0.0, 1.0, 0.45)
	_seq.tween_callback(_labels.bind(item, r, shiny))
	_seq.tween_interval(0.9)


func _prep_scene(r: int, shiny: bool, col: Color) -> void:
	_veil.color.a = 0.0
	var idx := GachaMachine.SHINY if shiny else r
	for half in [_half_top, _half_bot]:
		var h := half as TextureRect
		(h.texture as AtlasTexture).atlas = GachaMachine.capsule(idx)
		h.rotation = 0.0
		h.modulate = Color.WHITE
	_half_top.position = Vector2.ZERO
	_half_bot.position = Vector2(0, CAP * 0.5)
	_capsule.visible = false
	_capsule.scale = Vector2.ONE * 0.6
	_capsule.rotation = 0.0
	var mat := _burst.material as ShaderMaterial
	mat.set_shader_parameter("tint", col)
	mat.set_shader_parameter("power", 0.0)
	mat.set_shader_parameter("ray_mix", 0.0)
	mat.set_shader_parameter("rainbow", 1.0 if shiny else 0.0)
	mat.set_shader_parameter("rays", 10 + r * 2)
	_flash.color.a = 0.0
	for l: Label in [_ball_lbl, _name_lbl, _coin_lbl, _trait_lbl, _prompt]:
		l.visible = false
		l.scale = Vector2.ONE
		l.modulate.a = 1.0
	_stamp.visible = false
	_stamp.modulate.a = 1.0
	_iv_card.visible = false
	_prompt.text = PROMPT_DONE
	for chip in _chips:
		chip.visible = false
	_mon.modulate.a = 1.0
	_mon.visible = false
	_mon_mat.set_shader_parameter("reveal", 0.0)
	_mon_mat.set_shader_parameter("tint", Color.WHITE)
	_mon.scale = Vector2.ONE
	_crank0 = _machine.crank_angle
	_subs.clear()


var _crank0 := 0.0


## Pede o arquivo do sprite em segundo plano, para estar pronto quando a cápsula abrir.
func _request_mon(dex: int, shiny := false) -> void:
	var path := PokemonSprites.icon_path(dex, shiny)
	if (shiny or not _tex_cache.has(dex)) and ResourceLoader.exists(path) and not ResourceLoader.has_cached(path):
		ResourceLoader.load_threaded_request(path)


## Monta o Pokémon da cena (recorte, tamanho inteiro, posição), com a cápsula ainda saindo.
func _prep_mon(dex: int, shiny := false) -> void:
	var tex := _mon_frame(dex, shiny)
	_mon.texture = tex
	var k := maxf(1.0, floorf(MON_MAX / maxf(float(tex.get_width()), float(tex.get_height())))) if tex else 1.0
	_mon.size = (Vector2(tex.get_size()) * k) if tex else Vector2(64, 64)
	_mon.pivot_offset = _mon.size * 0.5
	_mon_home = _center() - _mon.size * 0.5
	_mon.position = _mon_home + Vector2(0, 40)


## Quadro da pose parada recortado no conteúdo (as folhas têm folga em volta), para o Pokémon
## encher a cena. Um só arquivo por tiragem, carregado na hora.
func _mon_frame(dex: int, shiny := false) -> Texture2D:
	var cell: Texture2D = null if shiny else _tex_cache.get(dex)
	if cell == null:
		var spec: Dictionary = (_meta.get(str(dex), {}) as Dictionary).get("Idle", {})
		var path := PokemonSprites.icon_path(dex, shiny)
		if not ResourceLoader.exists(path):
			return null
		var whole := AtlasTexture.new()
		whole.atlas = load(path) as Texture2D
		whole.region = Rect2(0, 0, int(spec.get("w", 32)), int(spec.get("h", 32)))
		cell = whole
	var atlas := cell as AtlasTexture
	var used := atlas.get_image().get_used_rect()
	if used.size.x <= 0:
		return cell
	var trimmed := AtlasTexture.new()
	trimmed.atlas = atlas.atlas
	trimmed.region = Rect2(atlas.region.position + Vector2(used.position), Vector2(used.size))
	return trimmed


## Sons da manivela (item 7): três estalos ao longo da volta, em paralelo com o giro que vem a seguir no `_seq`.
func _crank_sounds() -> void:
	var clicks := _sub()
	clicks.tween_interval(0.25)
	for k in 3:
		clicks.tween_callback(Sfx.ui.bind(Sfx.CLICK))
		clicks.tween_interval(0.3)


func _crank_step(t: float) -> void:
	var e := t * t * (3.0 - 2.0 * t)
	_machine.crank_angle = _crank0 + TAU * 2.0 * e
	var pulse := sin(t * PI)
	_machine.agitation = 1.0 + 4.0 * pulse
	_machine.shake = Vector2(sin(t * 90.0), cos(t * 77.0)) * 1.6 * pulse


func _capsule_out() -> void:
	Sfx.ui(Sfx.BALL)
	_machine.agitation = 1.0
	_machine.shake = Vector2.ZERO
	_capsule.visible = true
	_capsule.scale = Vector2.ONE
	_capsule.position = DOOR - Vector2(CAP, CAP) * 0.5 + Vector2(0, -6)


## A cápsula treme cada vez mais forte (mais ainda nas raras) e o brilho cresce por trás.
func _shake_capsule(t: float, amp: float, beats: float, r: int, shiny: bool) -> void:
	_capsule.rotation = deg_to_rad(sin(t * beats * TAU) * amp * (0.3 + t))
	var mat := _burst.material as ShaderMaterial
	mat.set_shader_parameter("power", t * (0.35 + 0.12 * float(r) + (0.2 if shiny else 0.0)))


func _open(r: int, shiny: bool) -> void:
	# Abertura por bola (item 7): Poké = seleção, Super = confirmação, Ultra e Master = baú (a Master com fanfarra); brilhante = brilho.
	Sfx.ui(Sfx.SELECT if r == 0 else (Sfx.CONFIRM if r == 1 else Sfx.CHEST))
	if r >= 3:
		Sfx.ui(Sfx.LEVELUP)
	if shiny:
		Sfx.ui(Sfx.SHINY)
	_capsule.rotation = 0.0
	_flash.color.a = 1.0
	var fade := _sub()
	fade.tween_property(_flash, "color:a", 0.0, 0.4)
	# As metades se abrem e somem.
	var halves := _sub().set_parallel()
	halves.tween_property(_half_top, "position", Vector2(-40, -150), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	halves.tween_property(_half_top, "rotation", -0.9, 0.6)
	halves.tween_property(_half_top, "modulate:a", 0.0, 0.6)
	halves.tween_property(_half_bot, "position", Vector2(40, 190), 0.6).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	halves.tween_property(_half_bot, "rotation", 0.8, 0.6)
	halves.tween_property(_half_bot, "modulate:a", 0.0, 0.6)
	# Raios: estouram e assentam num brilho de fundo.
	var mat := _burst.material as ShaderMaterial
	mat.set_shader_parameter("ray_mix", 1.0)
	var rays := _sub()
	rays.tween_method(func(v: float) -> void: mat.set_shader_parameter("power", v), 1.0, 0.55, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	# Faíscas.
	_spark_burst(_sparks, r, shiny, (16 + r * 14) * (2 if shiny else 1))
	# Tremor de tela: de Rara para cima, e o brilhante.
	if r >= 2 or shiny:
		_jolt(5.0 + float(r) * 2.0 + (4.0 if shiny else 0.0), 0.35)
	# O Pokémon: mancha de luz que sobe e estala.
	_mon.visible = true
	_mon_mat.set_shader_parameter("tint", GachaMachine.BALL_COLOR[r].lightened(0.55))
	_mon.scale = Vector2.ONE * 0.4
	var rise := _sub().set_parallel()
	rise.tween_property(_mon, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	rise.tween_property(_mon, "position:y", _mon_home.y, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _reveal_step(t: float) -> void:
	_mon_mat.set_shader_parameter("reveal", t)


func _jolt(amp: float, dur: float) -> void:
	_sub().tween_method(func(t: float) -> void:
		position = Vector2(sin(t * 46.0), cos(t * 39.0)) * amp * (1.0 - t), 0.0, 1.0, dur)


## Raridade, nome e o selo NOVO! (ou as moedas do repetido).
func _labels(item: Dictionary, r: int, shiny: bool) -> void:
	var col := GachaMachine.BALL_COLOR[r]
	var rname: String = GachaMachine.BALL_NAME[r].to_upper()
	_ball_lbl.text = "BRILHANTE!" if shiny else rname + "!"
	_ball_lbl.add_theme_color_override("font_color", col.lightened(0.2))
	_ball_lbl.visible = true
	_ball_lbl.scale = Vector2.ONE * 0.2
	_name_lbl.text = str(item["name"]).to_upper() + ("  (" + rname + ")" if shiny else "")
	_name_lbl.visible = true
	_name_lbl.modulate.a = 0.0
	var pop := _sub().set_parallel()
	pop.tween_property(_ball_lbl, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_property(_name_lbl, "modulate:a", 1.0, 0.3).set_delay(0.15)
	if not _ten_mode:
		_show_iv(item, r, shiny)
	_show_trait(item)
	if bool(item["fresh"]) or bool(item.get("shiny_new", false)):
		# Brilhante novo (plano shinies, S7): o selo NOVO! fica dourado (também quando a versão normal já era sua).
		var gold := shiny and bool(item.get("shiny_new", false))
		if gold:
			_sub().tween_callback(Sfx.ui.bind(Sfx.SHINY_GET)).set_delay(0.4)
		_stamp.add_theme_stylebox_override("panel", UiStyle.box(Color("ffd23f") if gold else Color("3fd46a"), Color("5a3a00") if gold else Color("0d3a1c"), 4, 0))
		var stamp_text := _stamp.get_child(0) as Label
		stamp_text.add_theme_color_override("font_color", Color("5a3a00") if gold else Color("0d3a1c"))
		_stamp.visible = true
		_stamp.scale = Vector2.ONE * 3.0
		_stamp.modulate.a = 0.0
		var stamp := _sub().set_parallel()
		stamp.tween_property(_stamp, "scale", Vector2.ONE, 0.22).set_delay(0.4).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		stamp.tween_property(_stamp, "modulate:a", 1.0, 0.1).set_delay(0.4)
		stamp.chain().tween_callback(_jolt.bind(4.0, 0.2))
		return
	var refund := int(item["refund"])
	_coin_lbl.text = "REPETIDO  +%d MOEDAS" % refund
	_coin_lbl.visible = true
	_coin_lbl.modulate.a = 0.0
	_sub().tween_property(_coin_lbl, "modulate:a", 1.0, 0.25).set_delay(0.4)
	if not _ten_mode:
		_fly_coins(refund, _coin_lbl.position + Vector2(528, 16))


## Trait da tirada embaixo do nome, em duas linhas na cor da raridade: "TRAIT LENDÁRIA · NOVA!" e "EMBLEMA DO PUNHO: +20% de
## dano." (cabe à esquerda do cartão de IVs no ×1). Repetida: "JÁ TINHA", mais apagada.
func _show_trait(item: Dictionary) -> void:
	var id := str(item.get("trait", ""))
	if id == "":
		return
	var r := Traits.rarity_of(id)
	var fresh := bool(item.get("trait_new", false))
	_trait_lbl.text = "TRAIT %s  ·  %s\n%s: %s" % [Traits.rarity_name(r).to_upper(), "NOVA!" if fresh else "JÁ TINHA", Traits.name_of(id).to_upper(), Traits.desc(id)]
	_trait_lbl.add_theme_color_override("font_color", Traits.rarity_color(r) if fresh else Traits.rarity_color(r).darkened(0.35))
	_trait_lbl.visible = true
	_trait_lbl.modulate.a = 0.0
	_trait_lbl.scale = Vector2.ONE * (1.25 if r >= 3 and fresh else 1.0)
	var pop := _sub().set_parallel()
	pop.tween_property(_trait_lbl, "modulate:a", 1.0, 0.3).set_delay(0.55)
	pop.tween_property(_trait_lbl, "scale", Vector2.ONE, 0.35).set_delay(0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Moedas voam do aviso até o contador do cabeçalho e o número sobe.
func _fly_coins(refund: int, from: Vector2) -> void:
	if refund > 0:
		_sub().tween_callback(Sfx.ui.bind(Sfx.COIN)).set_delay(1.3)
	var to := _coin_icon.global_position - global_position + Vector2(10, 10)
	var flight := _sub()
	flight.set_parallel()
	for i in _chips.size():
		var chip := _chips[i]
		chip.visible = true
		chip.position = from + Vector2(float(i - 4) * 14.0, 0)
		flight.tween_property(chip, "position", to, 0.55).set_delay(0.8 + float(i) * 0.06).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		flight.tween_callback(chip.hide).set_delay(1.35 + float(i) * 0.06)
	var from_value := _coins_shown
	flight.tween_method(func(v: float) -> void: _coin_hdr.text = UiStyle.thousands(int(v)), float(from_value), float(from_value + refund), 0.6).set_delay(1.3)


func _ready_prompt() -> void:
	_done = true
	_coins_shown = _coins()
	_coin_hdr.text = UiStyle.thousands(_coins_shown)
	_prompt.visible = true
	_settle()


## Fim da cena: no ×1 o foco vai ao melhor botão do cartão; no ×10 as casas viram botões.
func _settle() -> void:
	if _ten_mode:
		_enter_results()
	else:
		_iv_card.focus_best()


## Cartão de IVs da tiragem do ×1 (novo: só os valores; repetido: comparação e escolha opcional).
func _show_iv(item: Dictionary, r: int, shiny: bool) -> void:
	_iv_item = item
	_iv_card.show_for(r, shiny, item["iv"] as PackedInt32Array, item["ref"] as PackedInt32Array)
	_iv_card.modulate.a = 0.0
	_prompt.text = PROMPT_CHOOSE if _iv_card.decision_pending() else PROMPT_DONE
	var slide := _sub().set_parallel()
	slide.tween_property(_iv_card, "modulate:a", 1.0, 0.3).set_delay(0.45)
	slide.tween_property(_iv_card, "position:x", 1056.0 - IvCard.W - 30.0, 0.4).from(1056.0 - IvCard.W + 20.0).set_delay(0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	slide.tween_property(_iv_card, "progress", 1.0, 0.8).set_delay(0.8)


## O jogador escolheu: ficar com o novo troca o IV da espécie e grava; manter o meu não muda nada.
func _on_iv_chosen(keep_new: bool) -> void:
	_iv_item["kept"] = keep_new
	Sfx.ui(Sfx.CONFIRM)
	if keep_new:
		_keep_iv(_iv_item)
	if _ten_mode:
		# No ×10 só uma cópia por espécie fica: a escolhida passa a ser o IV atual e as casas se repintam.
		var close := _sub()
		close.tween_interval(0.45)
		close.tween_callback(_close_compare)
		return
	_prompt.text = PROMPT_DONE
	_one.grab_focus()


# --- A tiragem de 10 (T4) -----------------------------------------------------------------------

## Casas da tiragem de 10 (plano 2026-12-10-correcoes-pos-release, item 6): sprite menor e mais informação por casa (bola, IV,
## brilhante, nome, situação e a trait com nome na cor da raridade, efeito curto e NOVA/JÁ TINHA). Embaixo, o painel de detalhe
## da casa com foco (ou mouse) traz o efeito completo da trait e o que Enter faz.
const SLOT := Vector2(192, 214)
const SLOT_GAP := Vector2(12, 10)
const SLOT_ORIGIN := Vector2(24, 36)
const SLOT_CAP := 80.0
const SLOT_MON := 64.0
const SLOT_MON_Y := 30.0 ## topo da área do sprite na casa
const TRAIT_BOX := Rect2(6, 140, 180, 68)
const DETAIL := Rect2(24, 480, 1008, 100)
const DETAIL_SPLIT := 470.0


func _slot_pos(i: int) -> Vector2:
	return SLOT_ORIGIN + Vector2(float(i % 5) * (SLOT.x + SLOT_GAP.x), float(i / 5) * (SLOT.y + SLOT_GAP.y))


func _slot_style(col: Color, lit: bool, thick: int) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.035, 0.03, 0.08, 0.94).lerp(Color(col, 0.94), 0.14 if lit else 0.03)
	b.border_color = col if lit else Color(1, 1, 1, 0.14)
	b.set_border_width_all(thick)
	return b


func _slot_label(parent: Control, size: int, bold: bool, col: Color, at: Vector2, box: Vector2, align := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := UiStyle.label("", UiStyle.bold if bold else UiStyle.regular, size, col)
	l.horizontal_alignment = align
	l.position = at
	l.size = box
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	parent.add_child(l)
	return l


## Dez casas vazias (cápsula, moldura, sprite, textos e a faixa da trait) e as linhas do resumo.
func _build_grid() -> void:
	_grid = Control.new()
	_grid.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_grid.visible = false
	_stage.add_child(_grid)
	for i in 10:
		var root := Control.new()
		root.position = _slot_pos(i)
		root.size = SLOT
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var frame := Panel.new()
		frame.size = SLOT
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_theme_stylebox_override("panel", _slot_style(Color.WHITE, false, 2))
		root.add_child(frame)
		var mon := TextureRect.new()
		mon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		mon.stretch_mode = TextureRect.STRETCH_SCALE
		mon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/gacha_reveal.gdshader")
		mon.material = mat
		mon.visible = false
		root.add_child(mon)
		# Linha de cima: o ícone da bola e a nota do IV que saiu; à direita, quanto ela ganha ou perde contra o IV atual.
		var ball_icon := TextureRect.new()
		ball_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ball_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ball_icon.stretch_mode = TextureRect.STRETCH_SCALE
		ball_icon.position = Vector2(7, 6)
		ball_icon.size = Vector2(20, 20)
		ball_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ball_icon.visible = false
		root.add_child(ball_icon)
		var chip := _slot_label(root, 14, true, UiStyle.TEXT, Vector2(31, 7), Vector2(70, 18))
		var delta := _slot_label(root, 14, true, UiStyle.MUTED, Vector2(SLOT.x - 8.0 - 76.0, 7), Vector2(76, 18), HORIZONTAL_ALIGNMENT_RIGHT)
		# Estrela do brilhante, ao lado do sprite.
		var star := TextureRect.new()
		star.texture = UiIcons.stat_icon("shiny_star")
		star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_SCALE
		star.position = Vector2(SLOT.x - 30.0, 34)
		star.size = Vector2(20, 20)
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.visible = false
		root.add_child(star)
		var name := _slot_label(root, 13, true, UiStyle.TEXT, Vector2(6, 98), Vector2(SLOT.x - 12.0, 18), HORIZONTAL_ALIGNMENT_CENTER)
		# Situação (NOVO!, BRILHANTE!, +moedas) à esquerda e IV ATUAL à direita.
		var tag := _slot_label(root, 11, true, UiStyle.GOLD, Vector2(9, 120), Vector2(SLOT.x * 0.5 - 6.0, 15))
		var tag2 := _slot_label(root, 10, true, UiStyle.GREEN, Vector2(SLOT.x * 0.5, 121), Vector2(SLOT.x * 0.5 - 9.0, 15), HORIZONTAL_ALIGNMENT_RIGHT)
		# Faixa da trait: borda esquerda na cor da raridade, nome, raridade e NOVA/JÁ TINHA, efeito curto.
		var badge := Panel.new()
		badge.name = "SeloTrait"
		badge.position = TRAIT_BOX.position
		badge.size = TRAIT_BOX.size
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.visible = false
		root.add_child(badge)
		var t_name := _slot_label(badge, 12, true, UiStyle.TEXT, Vector2(10, 4), Vector2(TRAIT_BOX.size.x - 14.0, 17))
		t_name.name = "Nome"
		var t_rar := _slot_label(badge, 9, true, UiStyle.MUTED, Vector2(10, 21), Vector2(90, 13))
		t_rar.name = "Raridade"
		var t_new := _slot_label(badge, 9, true, UiStyle.GREEN, Vector2(TRAIT_BOX.size.x - 86.0, 21), Vector2(80, 13), HORIZONTAL_ALIGNMENT_RIGHT)
		t_new.name = "Nova"
		var t_desc := _slot_label(badge, 10, false, UiStyle.TEXT, Vector2(10, 35), Vector2(TRAIT_BOX.size.x - 14.0, 30))
		t_desc.name = "Efeito"
		t_desc.clip_text = false
		t_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		t_desc.max_lines_visible = 2
		var btn := _slot_button(i)
		_grid.add_child(root)
		var cap := TextureRect.new()
		cap.texture = GachaMachine.capsule(0)
		cap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cap.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		cap.stretch_mode = TextureRect.STRETCH_SCALE
		cap.size = Vector2(SLOT_CAP, SLOT_CAP)
		cap.pivot_offset = cap.size * 0.5
		cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cap.visible = false
		root.add_child(cap)
		root.add_child(btn)
		var sparks := _make_sparks(root, Vector2(SLOT.x * 0.5, SLOT_MON_Y + SLOT_MON * 0.5))
		sparks.initial_velocity_min = 80.0
		sparks.initial_velocity_max = 260.0
		sparks.lifetime = 0.9
		_slots.append({"root": root, "frame": frame, "mon": mon, "mat": mat, "name": name, "tag": tag, "cap": cap, "sparks": sparks,
			"icon": ball_icon, "chip": chip, "delta": delta, "tag2": tag2, "btn": btn, "badge": badge, "star": star,
			"t_name": t_name, "t_rar": t_rar, "t_new": t_new, "t_desc": t_desc})
	_build_detail()
	# Embaixo do painel: quantos IVs melhores faltam decidir, ACEITAR IVS MELHORES (só com algum pendente) e CONTINUAR.
	_iv_lbl = UiStyle.label("", UiStyle.bold, 12, UiStyle.GOLD)
	_iv_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_iv_lbl.position = Vector2(24, 590)
	_iv_lbl.size = Vector2(1008, 18)
	_iv_lbl.visible = false
	_grid.add_child(_iv_lbl)
	_accept = _result_button("ACEITAR IVS MELHORES", ACCEPT_COLOR, RESULT_ACCEPT_W)
	_accept.pressed.connect(_accept_better)
	_grid.add_child(_accept)
	_cont = _result_button("CONTINUAR", ONE_COLOR, RESULT_CONT_W)
	_cont.pressed.connect(_end_scene)
	_grid.add_child(_cont)


const ACCEPT_COLOR := Color("5fe08a")
const RESULT_BTN_Y := 620.0
const RESULT_CONT_W := 220.0
const RESULT_ACCEPT_W := 300.0
const RESULT_BTN_GAP := 20.0


## Botão grande do resultado do ×10 (CONTINUAR, ACEITAR IVS MELHORES): face na cor, texto escuro, aro branco no foco.
func _result_button(text: String, col: Color, width: float) -> Button:
	var b := Button.new()
	b.text = text
	b.position = Vector2(528.0 - width * 0.5, RESULT_BTN_Y)
	b.size = Vector2(width, 40)
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", 16)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, Color("2a0f14"))
	b.add_theme_stylebox_override("normal", _face(col, Color("2a0f14"), 5))
	b.add_theme_stylebox_override("hover", _face(col.lightened(0.18), Color("2a0f14"), 5))
	b.add_theme_stylebox_override("pressed", _face(col.darkened(0.12), Color("2a0f14"), 2))
	b.add_theme_stylebox_override("focus", _face(col, Color.WHITE, 5))
	b.visible = false
	b.focus_mode = Control.FOCUS_NONE
	return b


var _detail: Panel
var _d_icon: TextureRect
var _d_name: Label
var _d_sub: Label
var _d_hint: Label
var _d_trait_head: Label
var _d_trait_name: Label
var _d_trait_desc: Label
var _d_slot := -1


## Painel de detalhe da casa com foco: à esquerda o Pokémon (bola, IV, situação e o que Enter faz), à direita a trait por inteiro.
func _build_detail() -> void:
	_detail = Panel.new()
	_detail.name = "DetalheDaCasa"
	_detail.position = DETAIL.position
	_detail.size = DETAIL.size
	_detail.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.visible = false
	_grid.add_child(_detail)
	_d_icon = TextureRect.new()
	_d_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_d_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d_icon.stretch_mode = TextureRect.STRETCH_SCALE
	_d_icon.position = Vector2(14, 14)
	_d_icon.size = Vector2(36, 36)
	_d_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(_d_icon)
	_d_name = _slot_label(_detail, 18, true, UiStyle.TEXT, Vector2(62, 10), Vector2(DETAIL_SPLIT - 72.0, 24))
	_d_sub = _slot_label(_detail, 12, false, UiStyle.TEXT, Vector2(62, 38), Vector2(DETAIL_SPLIT - 72.0, 18))
	_d_hint = _slot_label(_detail, 11, true, UiStyle.MUTED, Vector2(62, 66), Vector2(DETAIL_SPLIT - 72.0, 16))
	var line := ColorRect.new()
	line.color = Color(1, 1, 1, 0.12)
	line.position = Vector2(DETAIL_SPLIT, 12)
	line.size = Vector2(2, DETAIL.size.y - 24.0)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail.add_child(line)
	var x := DETAIL_SPLIT + 18.0
	var w := DETAIL.size.x - x - 14.0
	_d_trait_head = _slot_label(_detail, 11, true, UiStyle.MUTED, Vector2(x, 10), Vector2(w, 16))
	_d_trait_name = _slot_label(_detail, 17, true, UiStyle.TEXT, Vector2(x, 27), Vector2(w, 22))
	_d_trait_desc = _slot_label(_detail, 13, false, UiStyle.TEXT, Vector2(x, 52), Vector2(w, 40))
	_d_trait_desc.clip_text = false
	_d_trait_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_d_trait_desc.max_lines_visible = 2


## Mostra no painel a casa `i` (foco ou mouse). Repetido com IV diferente: Enter abre a comparação e a escolha.
func _show_detail(i: int) -> void:
	if i < 0 or i >= _items.size():
		return
	_d_slot = i
	var item := _items[i]
	var r := int(item["ball"])
	var shiny := bool(item["shiny"])
	var col: Color = Color.WHITE if shiny else GachaMachine.BALL_COLOR[r]
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.04, 0.03, 0.1, 0.92)
	box.border_color = col.darkened(0.15)
	box.set_border_width_all(2)
	box.border_width_left = 6
	_detail.add_theme_stylebox_override("panel", box)
	_d_icon.texture = GachaMachine.capsule(GachaMachine.SHINY if shiny else r)
	_d_name.text = str(item["name"]).to_upper() + ("  ✦ BRILHANTE" if shiny else "")
	_d_name.add_theme_color_override("font_color", SHINY_INK if shiny else UiStyle.TEXT)
	var cur: PackedInt32Array = get_node("/root/RunConfig").call("iv_of", int(item["dex"]))
	var iv := item["iv"] as PackedInt32Array
	var parts: Array[String] = [GachaMachine.BALL_NAME[r].to_upper(), "IV %d%%" % Ivs.pct(iv)]
	if bool(item["fresh"]):
		parts.append("NOVO NA COLEÇÃO")
	else:
		if not _is_current(item):
			parts[1] += " (SEU: %d%%)" % Ivs.pct(cur)
		if int(item["refund"]) > 0:
			parts.append("+%d MOEDAS" % int(item["refund"]))
	_d_sub.text = "  ·  ".join(parts)
	var decide := not bool(item["fresh"]) and not _is_current(item)
	_d_hint.text = "[ENTER] COMPARAR IVS E ESCOLHER" if decide else "[ENTER] VER OS IVS"
	_d_hint.add_theme_color_override("font_color", UiStyle.GOLD if decide and Ivs.total(iv) > Ivs.total(cur) else UiStyle.MUTED)
	var id := str(item.get("trait", ""))
	if id == "":
		_d_trait_head.text = "SEM TRAIT"
		_d_trait_head.add_theme_color_override("font_color", UiStyle.MUTED)
		_d_trait_name.text = ""
		_d_trait_desc.text = "Esta tirada não trouxe trait."
		_d_trait_desc.add_theme_color_override("font_color", UiStyle.MUTED)
		return
	var tr := Traits.rarity_of(id)
	var tcol := Traits.rarity_color(tr)
	var fresh := bool(item.get("trait_new", false))
	_d_trait_head.text = "TRAIT %s  ·  %s" % [Traits.rarity_name(tr).to_upper(), "NOVA! VAI PARA A LINHA EVOLUTIVA" if fresh else "JÁ TINHA: NÃO GANHA NADA"]
	_d_trait_head.add_theme_color_override("font_color", tcol if fresh else UiStyle.MUTED)
	_d_trait_name.text = Traits.name_of(id).to_upper()
	_d_trait_name.add_theme_color_override("font_color", tcol.lightened(0.2) if fresh else tcol.darkened(0.2))
	_d_trait_desc.text = Traits.desc(id)
	_d_trait_desc.add_theme_color_override("font_color", UiStyle.TEXT if fresh else UiStyle.MUTED)


## Nota para escolher a melhor: a bola, e o brilhante vale mais que qualquer bola igual.
func _score(item: Dictionary) -> int:
	return int(item["ball"]) * 2 + (1 if bool(item["shiny"]) else 0)


func _play_ten(got: Array) -> void:
	_ten_mode = true
	_items.clear()
	for item: Dictionary in got:
		_items.append(item)
	# Abre da pior para a melhor (empate: a ordem em que saíram); a última é a melhor da tiragem.
	_order.clear()
	for i in _items.size():
		_order.append(i)
	_order.sort_custom(func(a: int, b: int) -> bool:
		var sa := _score(_items[a])
		var sb := _score(_items[b])
		return sa < sb if sa != sb else a < b)
	_best = _order[_order.size() - 1]
	var best_item := _items[_best]
	var r := int(best_item["ball"])
	var shiny := bool(best_item["shiny"])
	_rainbow = shiny
	_set_center(Vector2(528.0, 290.0))
	_prep_scene(r, shiny, GachaMachine.BALL_COLOR[r])
	_prep_ten()
	for item in _items:
		_request_mon(int(item["dex"]), bool(item["shiny"]))
	_stage.visible = true
	_done = false
	_seq = create_tween()
	_seq.tween_property(_veil, "color:a", 0.55, 0.25)
	_crank_sounds()
	_seq.tween_method(_crank_step, 0.0, 1.0, 0.9)
	_seq.tween_callback(_drop_ten)
	_seq.tween_interval(1.0)
	for k in _order.size() - 1:
		_seq.tween_callback(_reveal_slot.bind(_order[k]))
		_seq.tween_interval(0.22)
	_seq.tween_interval(0.35)
	_seq.tween_callback(_best_to_stage)
	_finale(best_item, r, shiny)
	_seq.tween_callback(_clear_center)
	_seq.tween_interval(0.4)
	_seq.tween_callback(_reveal_slot.bind(_best))
	_seq.tween_callback(_summary)
	_seq.tween_interval(0.6)
	_seq.tween_callback(_ready_prompt)


func _prep_ten() -> void:
	_grid.visible = true
	_grid.modulate.a = 1.0
	_iv_lbl.visible = false
	_accept.visible = false
	_cont.visible = false
	_detail.visible = false
	_d_slot = -1
	_prompt.position.y = 664.0
	_set_slots_interactive(false)
	for i in _slots.size():
		var slot := _slots[i]
		(slot["frame"] as Panel).add_theme_stylebox_override("panel", _slot_style(Color.WHITE, false, 2))
		(slot["mon"] as TextureRect).visible = false
		(slot["name"] as Label).text = ""
		(slot["tag"] as Label).text = ""
		(slot["tag2"] as Label).text = ""
		(slot["chip"] as Label).text = ""
		(slot["delta"] as Label).text = ""
		(slot["icon"] as TextureRect).visible = false
		(slot["star"] as TextureRect).visible = false
		(slot["badge"] as Panel).visible = false
		var cap := slot["cap"] as TextureRect
		cap.texture = GachaMachine.capsule(GachaMachine.SHINY if bool(_items[i]["shiny"]) else int(_items[i]["ball"]))
		cap.visible = false
		cap.modulate.a = 1.0


## As dez cápsulas saem da boca da máquina e caem cada uma na sua casa, escalonadas.
func _drop_ten() -> void:
	_machine.agitation = 1.0
	_machine.shake = Vector2.ZERO
	Sfx.ui(Sfx.BALL)
	var fall := _sub().set_parallel()
	fall.tween_property(_veil, "color:a", 0.84, 0.5)
	for i in _slots.size():
		var cap := _slots[i]["cap"] as TextureRect
		var root := _slots[i]["root"] as Control
		cap.visible = true
		cap.scale = Vector2.ONE * 0.3
		cap.position = DOOR - root.position - cap.size * 0.5
		var home := Vector2((SLOT.x - SLOT_CAP) * 0.5, SLOT_MON_Y + (SLOT_MON - SLOT_CAP) * 0.5 + 4.0)
		fall.tween_property(cap, "position", home, 0.5).set_delay(float(i) * 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		fall.tween_property(cap, "scale", Vector2.ONE, 0.5).set_delay(float(i) * 0.07).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Abre uma casa: a cápsula some num clarão, a moldura ganha a cor da bola e o Pokémon estala.
func _reveal_slot(i: int) -> void:
	var item := _items[i]
	var r := int(item["ball"])
	var shiny := bool(item["shiny"])
	var slot := _slots[i]
	var col := GachaMachine.BALL_COLOR[r]
	(slot["cap"] as TextureRect).visible = false
	var best := i == _best
	(slot["frame"] as Panel).add_theme_stylebox_override("panel", _slot_style(Color.WHITE if shiny else col, true, 6 if best else 3))
	var mon := slot["mon"] as TextureRect
	var tex := _mon_frame(int(item["dex"]), shiny)
	mon.texture = tex
	var side := maxf(float(tex.get_width()), float(tex.get_height())) if tex else 32.0
	var k := floorf(SLOT_MON / side)
	k = k if k >= 1.0 else SLOT_MON / side
	mon.size = Vector2(tex.get_size()) * k if tex else Vector2(64, 64)
	mon.pivot_offset = mon.size * 0.5
	var home := Vector2((SLOT.x - mon.size.x) * 0.5, SLOT_MON_Y + (SLOT_MON - mon.size.y) * 0.5)
	mon.position = home
	mon.visible = true
	var mat := slot["mat"] as ShaderMaterial
	mat.set_shader_parameter("tint", col.lightened(0.55))
	mat.set_shader_parameter("reveal", 0.0)
	mon.scale = Vector2.ONE * 0.4
	var pop := _sub().set_parallel()
	pop.tween_property(mon, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop.tween_method(func(v: float) -> void: mat.set_shader_parameter("reveal", v), 0.0, 1.0, 0.18).set_delay(0.08)
	(slot["name"] as Label).text = str(item["name"]).to_upper()
	(slot["name"] as Label).add_theme_color_override("font_color", SHINY_INK if shiny else UiStyle.TEXT)
	var tag := slot["tag"] as Label
	if shiny:
		tag.text = "BRILHANTE!"
		tag.add_theme_color_override("font_color", Color.from_hsv(0.85, 0.5, 1.0))
	elif bool(item["fresh"]):
		tag.text = "NOVO!"
		tag.add_theme_color_override("font_color", Color("5fe08a"))
	else:
		tag.text = "+%d" % int(item["refund"])
		tag.add_theme_color_override("font_color", Color("ffcb3d"))
	(slot["star"] as TextureRect).visible = shiny
	_paint_slot_iv(i)
	_paint_slot_trait(i)
	# Som de cada casa (item 7): a abertura comum, o baú nas raras e o brilho no brilhante.
	Sfx.ui(Sfx.SHINY if shiny else (Sfx.CHEST if r >= 2 else Sfx.SELECT))
	_spark_burst(slot["sparks"] as CPUParticles2D, r, shiny, 8 + r * 5 + (10 if shiny else 0))
	if r >= 2 or shiny:
		_jolt(2.0 + float(r), 0.2)


## Nome da trait que cabe na faixa: sem caber, tira o "Emblema" da frente ("Emblema contra Lutador" → "Contra Lutador"); o nome
## completo fica no painel de detalhe.
func _fit_trait_name(full: String, l: Label) -> String:
	var font := l.get_theme_font("font")
	var fs := l.get_theme_font_size("font_size")
	if font == null or font.get_string_size(full.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x <= l.size.x:
		return full
	var short := full.trim_prefix("Emblema ")
	for lead in ["do ", "da ", "dos ", "das "]:
		short = short.trim_prefix(lead)
	return short.capitalize() if short != "" else full


## Faixa da trait da casa: borda e nome na cor da raridade, raridade, NOVA!/JÁ TINHA e o efeito curto (o completo fica no
## painel de detalhe). Sem trait: a faixa apagada diz "SEM TRAIT".
func _paint_slot_trait(i: int) -> void:
	var id := str(_items[i].get("trait", ""))
	var slot := _slots[i]
	var badge := slot["badge"] as Panel
	var t_name := slot["t_name"] as Label
	var t_rar := slot["t_rar"] as Label
	var t_new := slot["t_new"] as Label
	var t_desc := slot["t_desc"] as Label
	badge.visible = true
	var box := StyleBoxFlat.new()
	if id == "":
		box.bg_color = Color(1, 1, 1, 0.03)
		box.border_color = Color(1, 1, 1, 0.08)
		box.set_border_width_all(1)
		badge.add_theme_stylebox_override("panel", box)
		t_name.text = "SEM TRAIT"
		t_name.add_theme_color_override("font_color", Color(UiStyle.MUTED, 0.6))
		t_rar.text = ""
		t_new.text = ""
		t_desc.text = ""
		return
	var r := Traits.rarity_of(id)
	var col := Traits.rarity_color(r)
	var fresh := bool(_items[i].get("trait_new", false))
	box.bg_color = Color(col, 0.16 if fresh else 0.06)
	box.border_color = Color(col, 0.9 if fresh else 0.4)
	box.set_border_width_all(1)
	box.border_width_left = 4
	badge.add_theme_stylebox_override("panel", box)
	t_name.text = _fit_trait_name(Traits.name_of(id), t_name)
	t_name.add_theme_color_override("font_color", col.lightened(0.25) if fresh else col.darkened(0.1))
	t_rar.text = Traits.rarity_name(r).to_upper()
	t_rar.add_theme_color_override("font_color", col if fresh else col.darkened(0.3))
	t_new.text = "NOVA!" if fresh else "JÁ TINHA"
	t_new.add_theme_color_override("font_color", Color("5fe08a") if fresh else UiStyle.MUTED)
	t_desc.text = Traits.desc(id)
	t_desc.add_theme_color_override("font_color", UiStyle.TEXT if fresh else UiStyle.MUTED)


## A melhor cápsula sai da sua casa e vai para o centro; o resto da grade escurece.
func _best_to_stage() -> void:
	var slot := _slots[_best]
	var cap := slot["cap"] as TextureRect
	cap.visible = false
	_capsule.visible = true
	_capsule.scale = Vector2.ONE * (SLOT_CAP / CAP)
	_capsule.rotation = 0.0
	_capsule.position = (slot["root"] as Control).position + cap.position + cap.size * 0.5 - Vector2(CAP, CAP) * 0.5
	_prep_mon(int(_items[_best]["dex"]), bool(_items[_best]["shiny"]))
	_sub().tween_property(_grid, "modulate:a", 0.2, 0.4)


## Recolhe a cena do centro: o Pokémon, os rótulos e os raios se apagam e a grade volta.
func _clear_center() -> void:
	var fade := _sub().set_parallel()
	for node: CanvasItem in [_mon, _ball_lbl, _name_lbl, _coin_lbl, _trait_lbl, _stamp]:
		fade.tween_property(node, "modulate:a", 0.0, 0.35)
	fade.tween_method(func(v: float) -> void: (_burst.material as ShaderMaterial).set_shader_parameter("power", v), 0.55, 0.0, 0.35)
	fade.tween_property(_grid, "modulate:a", 1.0, 0.4)
	fade.chain().tween_callback(func() -> void:
		for node: CanvasItem in [_mon, _ball_lbl, _name_lbl, _coin_lbl, _trait_lbl, _stamp]:
			node.visible = false)


## Fim das revelações: o fundo fica opaco (o resto do gacha não polui o resultado), as moedas dos repetidos voam para o
## contador e aparece a linha dos IVs melhores. A linha de totais (novos, traits, moedas) saiu no plano
## 2026-12-12-gacha-resultado-aceitar-todos: cada casa já mostra NOVO!, a trait e as moedas.
func _summary() -> void:
	_sub().tween_property(_veil, "color:a", 1.0, 0.3)
	var coins := 0
	for item in _items:
		coins += int(item["refund"])
	_update_pending()
	if coins > 0:
		_fly_coins(coins, Vector2(528.0, 600.0))


## Repetido cujo IV sorteado é melhor que o atual da espécie: ainda dá para trocar.
func _is_better(item: Dictionary) -> bool:
	var cur: PackedInt32Array = get_node("/root/RunConfig").call("iv_of", int(item["dex"]))
	return not bool(item["fresh"]) and not _is_current(item) and Ivs.total(item["iv"] as PackedInt32Array) > Ivs.total(cur)


func _better_count() -> int:
	var n := 0
	for item in _items:
		n += 1 if _is_better(item) else 0
	return n


## Contador de IVs melhores, botão ACEITAR IVS MELHORES (só com algum pendente; CONTINUAR fica ao lado) e a linha de teclas.
func _update_pending() -> void:
	var better := _better_count()
	_iv_lbl.text = "%d COM IV MELHOR: ESCOLHA PARA COMPARAR" % better if better > 0 else "NENHUM REPETIDO TRAZ IV MELHOR"
	_iv_lbl.visible = true
	if not _cont.visible:
		return
	var show := better > 0
	if _accept.has_focus() and not show:
		_cont.grab_focus()
	_accept.visible = show
	_accept.focus_mode = _cont.focus_mode if show else Control.FOCUS_NONE
	_accept.mouse_filter = _cont.mouse_filter if show else Control.MOUSE_FILTER_IGNORE
	var total := RESULT_ACCEPT_W + RESULT_BTN_GAP + RESULT_CONT_W if show else RESULT_CONT_W
	var x := 528.0 - total * 0.5
	_accept.position.x = x
	_cont.position.x = x + RESULT_ACCEPT_W + RESULT_BTN_GAP if show else x
	_prompt.text = "[SETAS] ESCOLHER      [ENTER] VER OS IVS      %s[ESC] FECHAR" % ("[T] ACEITAR IVS MELHORES      " if show else "")


## Fica com o IV sorteado: vira o IV atual da espécie (a escolha no cartão e o ACEITAR IVS MELHORES passam por aqui).
func _keep_iv(item: Dictionary) -> void:
	item["kept"] = true
	get_node("/root/RunConfig").call("set_iv", int(item["dex"]), item["iv"] as PackedInt32Array)


## ACEITAR IVS MELHORES (botão, [T] ou Y do controle): troca o IV de toda casa melhor que o atual. Na ordem das casas, cada
## troca refaz a comparação; com duas cópias da mesma espécie, fica a de IV maior, como escolhendo uma a uma.
func _accept_better() -> void:
	if not _ten_mode or not _done or _compare_open:
		return
	var any := false
	for item in _items:
		if _is_better(item):
			_keep_iv(item)
			any = true
	if not any:
		return
	Sfx.ui(Sfx.CONFIRM)
	_repaint_slots()
	if _d_slot >= 0:
		_show_detail(_d_slot)


## Botão transparente sobre a casa: só responde depois do resumo (foco e clique), com anel branco.
func _slot_button(i: int) -> Button:
	var b := Button.new()
	b.size = SLOT
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var lit := StyleBoxFlat.new()
	lit.bg_color = Color(1, 1, 1, 0.08)
	b.add_theme_stylebox_override("hover", lit)
	b.add_theme_stylebox_override("pressed", lit)
	# Anel de foco por fora da moldura (a moldura do brilhante já é branca).
	var ring := StyleBoxFlat.new()
	ring.bg_color = Color(1, 1, 1, 0.07)
	ring.border_color = Color.WHITE
	ring.set_border_width_all(3)
	ring.set_expand_margin_all(5)
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(_open_compare.bind(i))
	# A casa com foco (ou mouse) vai para o painel de detalhe, com a trait por inteiro.
	b.focus_entered.connect(_show_detail.bind(i))
	b.mouse_entered.connect(_show_detail.bind(i))
	return b


## Liga ou desliga a interação das casas e do botão Continuar (só depois do resumo).
func _set_slots_interactive(on: bool) -> void:
	for slot in _slots:
		var b := slot["btn"] as Button
		b.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
		b.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	_cont.focus_mode = Control.FOCUS_ALL if on else Control.FOCUS_NONE
	_cont.mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE
	var accept := on and _accept.visible
	_accept.focus_mode = Control.FOCUS_ALL if accept else Control.FOCUS_NONE
	_accept.mouse_filter = Control.MOUSE_FILTER_STOP if accept else Control.MOUSE_FILTER_IGNORE


func _is_current(item: Dictionary) -> bool:
	return Array(item["iv"]) == Array(get_node("/root/RunConfig").call("iv_of", int(item["dex"])))


## Bola, nota do IV, diferença para o IV atual e selo de cada casa; refeito a cada escolha (o IV atual pode mudar).
## Diferença em pontos de %: verde "+3%" ganha, vermelho "-5%" perde, cinza "=" igual (ou já é o atual). Quando a soma muda
## mas o % arredondado não, mostra "+<1%"/"-<1%". Pokémon novo na coleção não tem IV anterior: sem diferença (já diz NOVO!).
func _paint_slot_iv(i: int) -> void:
	var item := _items[i]
	var slot := _slots[i]
	var icon := slot["icon"] as TextureRect
	icon.texture = GachaMachine.capsule(GachaMachine.SHINY if bool(item["shiny"]) else int(item["ball"]))
	icon.visible = true
	var cur: PackedInt32Array = get_node("/root/RunConfig").call("iv_of", int(item["dex"]))
	var iv := item["iv"] as PackedInt32Array
	(slot["chip"] as Label).text = "%d%%" % Ivs.pct(iv)
	var delta := slot["delta"] as Label
	var gain := Ivs.total(iv) - Ivs.total(cur)
	var pts := Ivs.pct(iv) - Ivs.pct(cur)
	if bool(item["fresh"]):
		delta.text = ""
	elif gain == 0 or _is_current(item):
		delta.text = "="
		delta.add_theme_color_override("font_color", UiStyle.MUTED)
	elif gain > 0:
		delta.text = "+%d%%" % pts if pts > 0 else "+<1%"
		delta.add_theme_color_override("font_color", UiStyle.GREEN)
	else:
		delta.text = "%d%%" % pts if pts < 0 else "-<1%"
		delta.add_theme_color_override("font_color", UiStyle.RED)
	var tag2 := slot["tag2"] as Label
	tag2.text = "IV ATUAL" if _is_current(item) else ""
	tag2.add_theme_color_override("font_color", UiStyle.GREEN)


func _repaint_slots() -> void:
	for i in _items.size():
		if (_slots[i]["icon"] as TextureRect).visible:
			_paint_slot_iv(i)
	_update_pending()


## Depois do resumo: as casas viram botões (setas e Enter ou mouse) e o foco vai para a primeira
## com IV melhor que o atual (ou para Continuar, se nenhuma tem).
func _enter_results() -> void:
	_veil.color.a = 1.0
	_cont.visible = true
	_prompt.position.y = 700.0
	_update_pending()
	_set_slots_interactive(true)
	var first := -1
	for i in _items.size():
		if _is_better(_items[i]):
			first = i
			break
	_detail.visible = true
	_show_detail(first if first >= 0 else _best)
	if first >= 0:
		(_slots[first]["btn"] as Button).grab_focus()
	else:
		_cont.grab_focus()


## Abre o cartão da casa: repetido com IV diferente do atual = comparação e escolha; os outros = só ver.
func _open_compare(i: int) -> void:
	if _compare_open:
		_close_compare()
		return
	var item := _items[i]
	var cur: PackedInt32Array = get_node("/root/RunConfig").call("iv_of", int(item["dex"]))
	var decide := not bool(item["fresh"]) and not _is_current(item)
	_iv_item = item
	_compare_open = true
	_compare_slot = i
	_iv_card.position = Vector2((1056.0 - IvCard.W) * 0.5, 70.0)
	_iv_card.show_for(int(item["ball"]), bool(item["shiny"]), item["iv"] as PackedInt32Array, cur if decide else PackedInt32Array(), not decide)
	_iv_card.progress = 1.0
	_set_slots_interactive(false)
	# Escurece sem ficar transparente: as casas são opacas e a máquina não aparece por trás.
	_sub().tween_property(_grid, "modulate", Color(0.32, 0.32, 0.38, 1.0), 0.15)
	_iv_card.focus_best()


func _close_compare() -> void:
	if not _compare_open:
		return
	_compare_open = false
	_iv_card.visible = false
	_grid.modulate = Color.WHITE
	_set_slots_interactive(true)
	_repaint_slots()
	_show_detail(_compare_slot)
	(_slots[_compare_slot]["btn"] as Button).grab_focus()


func _end_ten() -> void:
	_grid.visible = false
	_ten_mode = false
	for slot in _slots:
		(slot["sparks"] as CPUParticles2D).emitting = false
