extends CanvasLayer

## Menu de pausa da run (plano 2026-12-03-melhorias-visuais-da-run, item 4). Filho do RunDirector, que o abre
## em set_paused(true) (Esc ou P com a partida correndo) e o fecha em set_paused(false). Continua vivo com a
## árvore pausada (PROCESS_MODE_ALWAYS). Montado em código, como as outras telas da run.
##
## Desenho: o jogo congelado escurece por trás; no meio, um quadro de madeira com o cabeçalho do Pokémon
## (retrato animado, nome, tipos, tempo, nível e abates), as abas (registro em PauseTabs.LIST) e a página da
## aba em papel; embaixo, as dicas de teclas e os botões Continuar e Voltar ao acampamento (com confirmação).
##
## Teclado: Q/E, A/D ou ←/→ trocam de aba; ↑/↓ ou W/S percorrem os itens da página e os botões; Enter aperta;
## Esc fecha a confirmação ou continua o jogo. As teclas são tratadas em _input e consumidas enquanto o menu
## está aberto (nada vaza para o jogo nem para os atalhos de depuração). Mouse: clique e passar por cima.

const MODE_NAME: Dictionary = preload("res://scripts/run_end_ui.gd").MODE_NAME
const PX := 3.0 ## pixel do quadro de madeira
const MARGIN := Vector2(44, 28) ## folga do quadro até a borda da tela
const PORTRAIT := 96.0
const IN_TIME := 0.18
const OUT_TIME := 0.12
const SLIDE := 14.0
## Quadro de madeira (as mesmas tintas da Tenda de Pesquisa, upgrades_ui.gd).
const WOOD := Color("3d2815")
const WOOD_LITE := Color("57391c")
const WOOD_DARK := Color("2e1d0f")
const INK := Color("1a0f08")
const GOLD := UiStyle.GOLD
const DANGER := Color("ff8a7a")

var tab := ""
var _root: Control
var _dim: ColorRect
var _stage: Control
var _tabs: Dictionary = {} ## id -> Button
var _page_box: MarginContainer
var _page: Control
var _items: Array[Control] = []
var _sel := 0
var _resume: Button
var _leave: Button
var _confirm: Control
var _confirm_items: Array[Button] = []
var _confirm_sel := 0
var _anim: Tween
var _open := false
# Cabeçalho.
var _holder: Node2D
var _sprite: PmdSprite
var _sprite_dex := -1
var _name: Label
var _sub: Label
var _types: HBoxContainer
var _chips: Dictionary = {} ## legenda -> Label do valor


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 55 # acima do painel de depuração (50); não convive com cartas, fim de run nem cinemáticas
	_build()
	_root.visible = false


func is_open() -> bool:
	return _open


## Para as páginas (contrato em PauseTabs).
func run() -> Node:
	return get_parent()


func player() -> Node:
	return get_tree().get_first_node_in_group("player") if is_inside_tree() else null


func config() -> Node:
	return get_node_or_null("/root/RunConfig")


func open() -> void:
	if _open:
		return
	_open = true
	_root.visible = true
	_close_confirm()
	_paint_header()
	select_tab(tab if tab != "" else _first_tab())
	_kill()
	_dim.modulate.a = 0.0
	_stage.modulate.a = 0.0
	_stage.position.y = SLIDE
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_dim, "modulate:a", 1.0, IN_TIME * 0.8)
	_anim.tween_property(_stage, "modulate:a", 1.0, IN_TIME)
	_anim.tween_property(_stage, "position:y", 0.0, IN_TIME).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


## Fecha (o RunDirector já soltou o jogo): a saída corre por cima do jogo andando.
func close() -> void:
	if not _open:
		return
	_open = false
	var focused := _root.get_viewport().gui_get_focus_owner() if _root.is_inside_tree() else null
	if focused:
		focused.release_focus()
	_kill()
	_anim = create_tween().set_parallel(true)
	_anim.tween_property(_dim, "modulate:a", 0.0, OUT_TIME)
	_anim.tween_property(_stage, "modulate:a", 0.0, OUT_TIME)
	_anim.chain().tween_callback(func() -> void: _root.visible = false)


func _kill() -> void:
	if _anim and _anim.is_valid():
		_anim.kill()


func _process(delta: float) -> void:
	if _open and _sprite and _sprite.visible:
		_sprite.advance(delta)


# ---------------------------------------------------------------- abas

func _first_tab() -> String:
	for spec: Dictionary in PauseTabs.LIST:
		if not bool(spec.get("soon", false)):
			return str(spec["id"])
	return ""


## Abre a aba `id` (as "em breve" não abrem). A página é montada de novo a cada vez: os números mudam.
func select_tab(id: String) -> void:
	var spec := _spec(id)
	if spec.is_empty() or bool(spec.get("soon", false)):
		return
	Sfx.ui(Sfx.SELECT)
	tab = id
	for key: String in _tabs.keys():
		_style_tab(_tabs[key] as Button, key == id, bool(_spec(key).get("soon", false)))
	if _page:
		_page_box.remove_child(_page)
		_page.queue_free()
	_page = (spec["page"] as GDScript).new() as Control
	_page.name = "Pagina_" + id
	_page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_page_box.add_child(_page)
	_page.call("build", self)
	_items.clear()
	if _page.has_method("items"):
		for item: Control in _page.call("items"):
			_hook(item)
			_items.append(item)
	_items.append(_resume)
	_items.append(_leave)
	_select(0 if _items.size() > 2 else _items.find(_resume))


## Anda `dir` abas, pulando as "em breve" (com volta).
func step_tab(dir: int) -> void:
	var ids: Array[String] = []
	for spec: Dictionary in PauseTabs.LIST:
		if not bool(spec.get("soon", false)):
			ids.append(str(spec["id"]))
	if ids.is_empty():
		return
	select_tab(ids[posmod(ids.find(tab) + dir, ids.size())])


func _spec(id: String) -> Dictionary:
	for spec: Dictionary in PauseTabs.LIST:
		if str(spec["id"]) == id:
			return spec
	return {}


func _hook(item: Control) -> void:
	if not item.mouse_entered.is_connected(_on_hover.bind(item)):
		item.mouse_entered.connect(_on_hover.bind(item))


func _on_hover(item: Control) -> void:
	if _confirm.visible:
		return
	var i := _items.find(item)
	if i >= 0 and i != _sel:
		_select(i)


func _select(i: int) -> void:
	if _items.is_empty():
		return
	Sfx.ui(Sfx.HOVER)
	_sel = posmod(i, _items.size())
	var item := _items[_sel]
	item.grab_focus()
	if _page and _page.has_method("on_select") and item != _resume and item != _leave:
		_page.call("on_select", item)


## O item em foco (para a verificação e para quem testar o menu).
func selected() -> Control:
	return _items[_sel] if _sel < _items.size() else null


# ---------------------------------------------------------------- teclado

func _input(event: InputEvent) -> void:
	if not _open:
		return
	var key := event as InputEventKey
	if key == null:
		return
	get_viewport().set_input_as_handled()
	if not key.pressed:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if _confirm.visible:
		_confirm_key(code, key.echo)
		return
	match code:
		KEY_ESCAPE, KEY_P:
			if not key.echo:
				resume()
		KEY_Q, KEY_A, KEY_LEFT:
			step_tab(-1)
		KEY_E, KEY_D, KEY_RIGHT:
			step_tab(1)
		KEY_UP, KEY_W:
			_select(_sel - 1)
		KEY_DOWN, KEY_S:
			_select(_sel + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not key.echo:
				Sfx.ui(Sfx.CLICK)
				_press(_items[_sel] as BaseButton)


func _press(b: BaseButton) -> void:
	if b == null or b.disabled:
		return
	if b.toggle_mode:
		b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()


func resume() -> void:
	var r := run()
	if r and r.has_method("set_paused"):
		r.call("set_paused", false)


# ---------------------------------------------------------------- voltar ao acampamento

func ask_leave() -> void:
	_confirm.visible = true
	_confirm.modulate.a = 0.0
	create_tween().tween_property(_confirm, "modulate:a", 1.0, 0.1)
	_confirm_sel = 0
	_confirm_items[0].grab_focus()


func _close_confirm() -> void:
	if _confirm and _confirm.visible:
		_confirm.visible = false
		if not _items.is_empty():
			_items[_sel].grab_focus()


func _confirm_key(code: Key, echo: bool) -> void:
	match code:
		KEY_ESCAPE:
			if not echo:
				_close_confirm()
		KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_A, KEY_D, KEY_W, KEY_S, KEY_Q, KEY_E:
			_confirm_sel = 1 - _confirm_sel
			_confirm_items[_confirm_sel].grab_focus()
		KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
			if not echo:
				_confirm_items[_confirm_sel].pressed.emit()


## Abandona a run: conta como derrota, com pagamento e resumo (RunDirector.abandon), como no web.
func leave_run() -> void:
	var r := run()
	if r and r.has_method("abandon"):
		r.call("abandon")


# ---------------------------------------------------------------- montagem (uma vez)

func _build() -> void:
	_root = Control.new()
	_root.name = "Raiz"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_dim = ColorRect.new()
	_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_dim.color = Color(0.02, 0.03, 0.02, 0.72)
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_dim)
	# O quadro fica no palco centrado; _stage desliza dentro dele nas animações.
	var frame := UiStyle.stage()
	_root.add_child(frame)
	_stage = Control.new()
	_stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_stage)
	var board := Board.new()
	board.name = "Quadro"
	board.set_anchors_preset(Control.PRESET_FULL_RECT)
	board.offset_left = MARGIN.x
	board.offset_right = -MARGIN.x
	board.offset_top = MARGIN.y
	board.offset_bottom = -MARGIN.y
	board.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.add_child(board)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right"]:
		pad.add_theme_constant_override("margin_" + side, 26)
	pad.add_theme_constant_override("margin_top", 20)
	pad.add_theme_constant_override("margin_bottom", 16)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)
	col.add_child(_header())
	col.add_child(_gap(14))
	col.add_child(_tab_bar())
	var paper := PaperCard.new()
	paper.name = "Papel"
	paper.tape = false
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(paper)
	_page_box = MarginContainer.new()
	_page_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page_box.add_theme_constant_override("margin_left", 26)
	_page_box.add_theme_constant_override("margin_right", 26)
	_page_box.add_theme_constant_override("margin_top", 22)
	_page_box.add_theme_constant_override("margin_bottom", 18)
	_page_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	paper.add_child(_page_box)
	col.add_child(_gap(12))
	col.add_child(_footer())
	_build_confirm()


func _header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Retrato: o Pokémon animado num nicho do quadro.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL_HI, INK, 3, 0))
	frame.custom_minimum_size = Vector2(PORTRAIT, PORTRAIT)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.clip_contents = true
	row.add_child(frame)
	var stage := Control.new()
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(stage)
	var ground := ColorRect.new()
	ground.color = Color(0, 0, 0, 0.3)
	ground.position = Vector2(PORTRAIT * 0.5 - 22, PORTRAIT - 22)
	ground.size = Vector2(44, 6)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(ground)
	_holder = Node2D.new()
	_holder.position = Vector2(PORTRAIT * 0.5, PORTRAIT - 18)
	stage.add_child(_holder)
	_sprite = PmdSprite.new()
	_holder.add_child(_sprite)
	# Nome, tipos e linha de baixo.
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 4)
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(names)
	names.add_child(UiStyle.label("RUN PAUSADA", UiStyle.bold, 11, UiStyle.MUTED))
	_name = UiStyle.label("", UiStyle.bold, 30, GOLD)
	_name.add_theme_color_override("font_outline_color", UiStyle.SHADE)
	_name.add_theme_constant_override("outline_size", 6)
	names.add_child(_name)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.add_child(line)
	_types = HBoxContainer.new()
	_types.add_theme_constant_override("separation", 6)
	_types.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(_types)
	_sub = UiStyle.label("", UiStyle.regular, 12, UiStyle.MUTED)
	_sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(_sub)
	# Números da run.
	var chips := HBoxContainer.new()
	chips.add_theme_constant_override("separation", 10)
	chips.alignment = BoxContainer.ALIGNMENT_END
	chips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(chips)
	for spec: Array in [["Tempo", "clock"], ["Nível", "book"], ["Abates", "fist"], ["Modo", "shield"]]:
		chips.add_child(_chip(str(spec[0]), str(spec[1])))
	return row


func _chip(caption: String, icon_name: String) -> Control:
	var box := PanelContainer.new()
	var style := UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 10
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	row.add_child(PauseTabs.icon(UiIcons.stat_icon(icon_name), 24.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(v)
	v.add_child(UiStyle.label(caption.to_upper(), UiStyle.bold, 10, UiStyle.MUTED))
	var value := UiStyle.label("", UiStyle.bold, 16, UiStyle.TEXT)
	value.name = "Valor_" + caption
	v.add_child(value)
	_chips[caption] = value
	return box


func _tab_bar() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_keycap("Q"))
	for spec: Dictionary in PauseTabs.LIST:
		var id := str(spec["id"])
		var soon := bool(spec.get("soon", false))
		var b := Button.new()
		b.name = "Aba_" + id
		b.focus_mode = Control.FOCUS_NONE
		b.icon = UiIcons.stat_icon(str(spec.get("icon", "heart")))
		b.expand_icon = false
		b.text = str(spec["title"]).to_upper() + ("  · EM BREVE" if soon else "")
		b.add_theme_font_override("font", UiStyle.bold)
		b.add_theme_font_size_override("font_size", 13 if not soon else 10)
		b.add_theme_constant_override("h_separation", 8)
		b.add_theme_constant_override("icon_max_width", 24)
		b.custom_minimum_size = Vector2(0, 42)
		b.disabled = soon
		if soon:
			b.tooltip_text = "Chega numa próxima versão."
		else:
			b.pressed.connect(select_tab.bind(id))
		_tabs[id] = b
		row.add_child(b)
		_style_tab(b, false, soon)
	row.add_child(_keycap("E"))
	return row


func _style_tab(b: Button, on: bool, soon: bool) -> void:
	var fill := PaperCard.PAPER if on else (UiStyle.PANEL if not soon else Color(UiStyle.PANEL, 0.5))
	var edge := INK if on else UiStyle.EDGE
	var calm := UiStyle.box(fill, edge, 2, 0).duplicate() as StyleBoxFlat
	calm.content_margin_left = 12
	calm.content_margin_right = 14
	calm.border_width_bottom = 0 if on else 2
	var hot := calm.duplicate() as StyleBoxFlat
	if not on:
		hot.bg_color = UiStyle.PANEL_HI
		hot.border_color = UiStyle.EDGE_HI
	for st: String in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, calm)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("disabled", calm)
	var ink := PauseTabs.INK if on else UiStyle.MUTED
	for which: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, ink if on else (UiStyle.TEXT if which == "font_hover_color" else ink))
	b.add_theme_color_override("font_disabled_color", Color(UiStyle.MUTED, 0.45))
	b.modulate = Color(1, 1, 1, 0.55) if soon else Color.WHITE


func _keycap(text: String) -> Control:
	var l := UiStyle.label(text, UiStyle.bold, 12, UiStyle.MUTED)
	var box := PanelContainer.new()
	var style := UiStyle.box(Color(0, 0, 0, 0), UiStyle.EDGE, 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 8
	style.content_margin_right = 8
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(l)
	return box


func _footer() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hint := UiStyle.label("Q/E abas   ↑↓ escolher   Enter confirmar   Esc continuar", UiStyle.regular, 11, UiStyle.MUTED)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(hint)
	_leave = _button("Voltar ao acampamento", DANGER, false)
	_leave.name = "Sair"
	_leave.pressed.connect(ask_leave)
	_hook(_leave)
	row.add_child(_leave)
	_resume = _button("Continuar", GOLD, true)
	_resume.name = "Continuar"
	_resume.pressed.connect(resume)
	_hook(_resume)
	row.add_child(_resume)
	return row


## Botão do quadro escuro: `solid` = cheio na cor (principal); senão, só o contorno.
func _button(text: String, tint: Color, solid: bool) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(170, 44)
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", 14)
	var calm := UiStyle.box(Color(tint, 0.95) if solid else Color(0, 0, 0, 0), tint.darkened(0.35) if solid else Color(tint, 0.6), 2, 0).duplicate() as StyleBoxFlat
	calm.content_margin_left = 18
	calm.content_margin_right = 18
	var hot := calm.duplicate() as StyleBoxFlat
	hot.border_color = Color.WHITE
	hot.set_border_width_all(3)
	if not solid:
		hot.bg_color = Color(tint, 0.14)
	b.add_theme_stylebox_override("normal", calm)
	b.add_theme_stylebox_override("pressed", calm)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	var ink := INK if solid else tint
	for which: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, ink if (solid or which == "font_color") else Color.WHITE)
	return b


func _build_confirm() -> void:
	_confirm = Control.new()
	_confirm.name = "Confirmacao"
	_confirm.set_anchors_preset(Control.PRESET_FULL_RECT)
	_confirm.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm.visible = false
	_root.add_child(_confirm)
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.55)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm.add_child(center)
	var card := PaperCard.new()
	card.accent = Color("c23a4b")
	card.custom_minimum_size = Vector2(560, 214)
	center.add_child(card)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 28 if side != "top" else 26)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(pad)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(col)
	col.add_child(UiStyle.label("VOLTAR AO ACAMPAMENTO?", UiStyle.bold, 18, PauseTabs.INK))
	col.add_child(PauseTabs.body("A run termina aqui como uma derrota: você leva as moedas, as missões e os recordes de até agora.", 15, PauseTabs.INK))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(row)
	var stay := _paper_button("Ficar")
	stay.name = "Ficar"
	stay.pressed.connect(_close_confirm)
	var go := _paper_button("Voltar")
	go.name = "Voltar"
	go.pressed.connect(leave_run)
	row.add_child(stay)
	row.add_child(go)
	_confirm_items = [stay, go]
	for i in _confirm_items.size():
		_confirm_items[i].mouse_entered.connect(func() -> void:
			_confirm_sel = i
			_confirm_items[i].grab_focus())


func _paper_button(text: String) -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(130, 40)
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", 14)
	var calm := UiStyle.box(PauseTabs.WELL, PauseTabs.WELL_EDGE, 2, 0)
	var hot := UiStyle.box(PauseTabs.WELL, PauseTabs.INK, 3, 0)
	b.add_theme_stylebox_override("normal", calm)
	b.add_theme_stylebox_override("pressed", calm)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("focus", hot)
	for which: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, PauseTabs.INK)
	return b


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


# ---------------------------------------------------------------- cabeçalho (a cada abertura)

func _paint_header() -> void:
	var p := player()
	var r := run()
	var cfg := config()
	var dex := int(p.get("species")) if p else 4
	var mon := Stats.mon_of(dex)
	_name.text = str(mon.get("name", "Pokémon")).to_upper()
	for child in _types.get_children():
		child.queue_free()
	for t in mon.get("types", []):
		_types.add_child(_type_chip(str(t)))
	var iv: PackedInt32Array = cfg.call("iv_of", int(cfg.get("dex"))) if cfg else Ivs.neutral()
	_sub.text = "Nº %03d  ·  IV %d%%" % [dex, Ivs.pct(iv)]
	if r:
		var secs := int(floor(float(r.get("time"))))
		(_chips["Tempo"] as Label).text = "%d:%02d" % [secs / 60, secs % 60]
		(_chips["Nível"] as Label).text = str(int(r.get("level")))
		(_chips["Abates"] as Label).text = UiStyle.thousands(int(r.get("kills")))
	(_chips["Modo"] as Label).text = str(MODE_NAME.get(str(cfg.get("mode")) if cfg else "easy", "Fácil"))
	_show_sprite(dex)


func _type_chip(type_id: String) -> Control:
	var tint := UiIcons.type_color(type_id)
	var box := PanelContainer.new()
	var style := UiStyle.box(tint.darkened(0.25), tint.lightened(0.35), 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	box.add_theme_stylebox_override("panel", style)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UiStyle.label(MoveText.type_name(type_id).to_upper(), UiStyle.bold, 11, Color.WHITE))
	return box


## Retrato: a folha Idle da espécie atual, de frente, na escala inteira que cabe no nicho.
func _show_sprite(dex: int) -> void:
	if _sprite_dex == dex:
		return
	_sprite_dex = dex
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	var book: Dictionary = (parsed as Dictionary).get(str(dex), {}) if parsed is Dictionary else {}
	if book.is_empty() or not ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % dex):
		_sprite.visible = false
		return
	_sprite.visible = true
	var save := get_node_or_null("/root/SaveGame")
	_sprite.shiny = save != null and bool(save.call("partner_shiny"))
	var p := player()
	_sprite.skin = str(p.get("run_skin")) if p != null and p.get("run_skin") != null else ""
	_sprite.use_line(dex, book)
	_sprite.facing = 0
	var frame_h := float((book.get("Idle", {}) as Dictionary).get("h", 32))
	var k := clampf(floorf((PORTRAIT - 16.0) / frame_h), 1.0, 3.0)
	_holder.scale = Vector2.ONE * k / PmdSprite.ART


## Quadro de madeira em pixel (PX px por pixel de arte): sombra, contorno de tinta, moldura com luz em cima e
## sombra embaixo, rebites dourados nos cantos e o miolo verde-escuro do bosque.
class Board extends Control:
	func _ready() -> void:
		resized.connect(queue_redraw)

	func _draw() -> void:
		var px := 3.0
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(Rect2(r.position + Vector2(px * 2.0, px * 3.0), r.size), Color(0, 0, 0, 0.45))
		draw_rect(r, Color("1a0f08"))
		var wood := r.grow(-px)
		draw_rect(wood, Color("57391c"))
		draw_rect(Rect2(wood.position, Vector2(wood.size.x, px)), Color("7d5230"))
		draw_rect(Rect2(wood.position + Vector2(0, wood.size.y - px), Vector2(wood.size.x, px)), Color("2e1d0f"))
		# Veios da madeira na moldura.
		var y := wood.position.y + px * 3.0
		while y < wood.end.y - px * 3.0:
			draw_rect(Rect2(wood.position.x + px, y, px * 2.0, px), Color("3d2815"))
			draw_rect(Rect2(wood.end.x - px * 3.0, y + px * 4.0, px * 2.0, px), Color("3d2815"))
			y += px * 11.0
		var inner := r.grow(-px * 5.0)
		draw_rect(inner.grow(px), Color("1a0f08"))
		draw_rect(inner, UiStyle.PANEL)
		draw_rect(Rect2(inner.position, Vector2(inner.size.x, px)), UiStyle.PANEL_HI)
		for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), Vector2(r.position.x, r.end.y), r.end]:
			var at := Vector2(clampf(c.x, r.position.x + px * 1.0, r.end.x - px * 3.0), clampf(c.y, r.position.y + px * 1.0, r.end.y - px * 3.0))
			draw_rect(Rect2(at, Vector2(px * 2.0, px * 2.0)), Color("1a0f08"))
			draw_rect(Rect2(at, Vector2(px, px)), GOLD)
