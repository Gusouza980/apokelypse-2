extends HBoxContainer

## Aba "Configurações" do menu de pausa (plano 2026-12-03-melhorias-visuais-da-run, item 4): os ajustes deste
## computador (GameSettings.ROWS, os mesmos de Ajustes no acampamento), que valem na hora, e a lista de
## controles da partida.

const Settings := preload("res://scripts/game_settings.gd")
## Controles da partida: tecla e o que faz.
const CONTROLS: Array[Array] = [
	["WASD / setas", "Anda"],
	["Mouse", "Mira"],
	["Q", "Troca a mira: mouse ou inimigo mais perto"],
	["Esc / P", "Pausa e abre este menu"],
	["1 · 2 · 3", "Escolhem a carta ao subir de nível"],
	["Q / E", "Trocam de aba neste menu"],
]

## Ajustes de GameSettings.ROWS que moram na coluna da direita (que rola): "Aviso de mensagem" (plano
## 2026-12-13-online-chat) não cabe mais na da esquerda em 1280 × 720.
const RIGHT_KEYS: Array[String] = ["chat_notice"]

var _rows: Array[Control] = []
var _resolution: Button
var _resolution_value: Label
var _resolution_hint: Label
var _hud_size_value: Label
var _visual_style_value: Label
## Rolagem da coluna da direita (checks).
var scroll: ScrollContainer
var _pin := -1 ## rolagem pedida para o próximo quadro: 0 topo, 1 fim, -1 nada

const SCROLL_W := 10.0 ## largura da barra de rolagem, px
const JOY_DEADZONE := 0.3
const JOY_SCROLL := 700.0 ## px por s com a alavanca toda inclinada


func build(_menu: Node) -> void:
	add_theme_constant_override("separation", 28)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.2
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	left.add_child(PauseTabs.section("Ajustes", Color("4f6fa8")))
	left.add_child(PauseTabs.body("Ficam neste computador e valem na hora.", 14, PauseTabs.SOFT))
	var store := _settings()
	for row: Array in Settings.ROWS:
		if str(row[0]) in RIGHT_KEYS:
			continue
		left.add_child(_toggle(str(row[0]), str(row[1]), str(row[2]), store))
		if str(row[0]) == "fullscreen":
			left.add_child(_resolution_row(store))
	# Coluna da direita numa rolagem (plano 2026-12-10-correcoes-pos-release, item 3): HUD, som e controles passam da
	# altura do papel em 1280 × 720. `follow_focus` rola até o item que as setas/controle selecionam.
	scroll = _paper_scroll()
	add_child(scroll)
	var gutter := MarginContainer.new()
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 12)
	gutter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(gutter)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 5)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gutter.add_child(right)
	# Tamanho da HUD (plano 2026-12-08-tamanho-da-hud) no alto da coluna da direita: na da esquerda não cabe mais uma linha.
	# Volumes (plano 2026-12-08-som) na mesma seção, logo abaixo: uma seção a mais não cabe no quadro em 1280 × 720.
	# Enter/clique sobe 10% (depois de 100% vai ao mudo); clique direito desce.
	right.add_child(PauseTabs.section("HUD e som", Color("4f6fa8")))
	right.add_child(_hud_size_row(store))
	right.add_child(_visual_style_row(store))
	right.add_child(_attack_opacity_row(store))
	for row: Array in Settings.VOLUME_ROWS:
		right.add_child(_volume_row(store, str(row[0]), str(row[2]), str(row[3])))
	right.add_child(PauseTabs.section("Online", Color("4f6fa8")))
	for row: Array in Settings.ROWS:
		if str(row[0]) in RIGHT_KEYS:
			right.add_child(_toggle(str(row[0]), str(row[1]), str(row[2]), store))
	right.add_child(PauseTabs.section("Controles", Color("2f7a3c")))
	for c: Array in CONTROLS:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var key := PanelContainer.new()
		var cap := UiStyle.box(PauseTabs.WELL, PauseTabs.INK, 2, 0).duplicate() as StyleBoxFlat
		cap.content_margin_left = 8
		cap.content_margin_right = 8
		cap.content_margin_top = 2
		cap.content_margin_bottom = 2
		key.add_theme_stylebox_override("panel", cap)
		key.custom_minimum_size = Vector2(150, 0)
		key.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var kl := UiStyle.label(str(c[0]).to_upper(), UiStyle.bold, 12, PauseTabs.INK)
		kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.add_child(kl)
		line.add_child(key)
		var what := PauseTabs.body(str(c[1]), 15, PauseTabs.INK, true)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		right.add_child(line)


func items() -> Array[Control]:
	return _rows


## Foco por setas/mouse (PauseMenu): `follow_focus` já rola até o item; nas pontas da coluna da direita a rolagem
## vai até o fim, para o título "HUD e som" (no primeiro) e a lista de controles (no último, que não tem foco) aparecerem.
func on_select(item: Control) -> void:
	if scroll == null or not scroll.is_ancestor_of(item):
		return
	var first := -1
	var last := -1
	for i in _rows.size():
		if scroll.is_ancestor_of(_rows[i]):
			last = i
			if first < 0:
				first = i
	# No quadro seguinte: a página pode ter acabado de ser montada, e o máximo da barra só existe depois do layout.
	if item == _rows[first]:
		_pin = 0
	elif item == _rows[last]:
		_pin = 1


## Alavanca direita do controle rola a coluna (o menu de pausa ainda não navega por controle).
func _process(delta: float) -> void:
	if scroll == null:
		return
	if _pin >= 0:
		var bar := scroll.get_v_scroll_bar()
		scroll.scroll_vertical = 0 if _pin == 0 else int(bar.max_value)
		_pin = -1
	var axis := Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y)
	if absf(axis) > JOY_DEADZONE:
		scroll.scroll_vertical += int(axis * JOY_SCROLL * delta)


## Rolagem vertical no papel: trilho rebaixado (WELL) e pegador de tinta, sem a barra horizontal.
func _paper_scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.name = "Rolagem"
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	sc.focus_mode = Control.FOCUS_NONE
	sc.mouse_filter = Control.MOUSE_FILTER_PASS
	sc.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	sc.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	var bar := sc.get_v_scroll_bar()
	bar.custom_minimum_size = Vector2(SCROLL_W, 0)
	var track := UiStyle.box(PauseTabs.WELL, PauseTabs.WELL_EDGE, 2, 0).duplicate() as StyleBoxFlat
	track.content_margin_left = SCROLL_W * 0.5
	track.content_margin_right = SCROLL_W * 0.5
	for state: String in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(state, track)
	var looks: Array[Color] = [PauseTabs.SOFT, PauseTabs.HEAD, PauseTabs.INK]
	var states: Array[String] = ["grabber", "grabber_highlight", "grabber_pressed"]
	for i in states.size():
		var grab := UiStyle.box(looks[i], looks[i], 0, 0).duplicate() as StyleBoxFlat
		grab.content_margin_top = 12.0
		grab.content_margin_bottom = 12.0
		bar.add_theme_stylebox_override(states[i], grab)
	return sc


## Linha de ajuste: botão de alternar com caixa de marcar em pixel, título e explicação.
func _toggle(key: String, title: String, sub: String, store: Node) -> Button:
	var b := PauseTabs.row_button(58.0)
	b.name = "Ajuste_" + key
	b.toggle_mode = true
	if store:
		b.set_pressed_no_signal(bool(store.call("get_value", key)))
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	var box := CheckMark.new()
	box.button = b
	box.custom_minimum_size = Vector2(26, 26)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(box)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(UiStyle.label(title.to_upper(), UiStyle.bold, 13, PauseTabs.INK))
	text.add_child(PauseTabs.body(sub, 14, PauseTabs.SOFT, false))
	var state := UiStyle.label("", UiStyle.bold, 12, PauseTabs.SOFT)
	row.add_child(state)
	var paint := func(on: bool) -> void:
		state.text = "LIGADO" if on else "DESLIGADO"
		state.add_theme_color_override("font_color", PauseTabs.GOOD if on else PauseTabs.SOFT)
		box.queue_redraw()
	paint.call(b.button_pressed)
	b.toggled.connect(func(on: bool) -> void:
		var s := _settings()
		if s:
			s.call("set_value", key, on)
		paint.call(on))
	_rows.append(b)
	return b


## Linha da resolução: Enter/clique passa para a próxima; travada em tela cheia.
func _resolution_row(store: Node) -> Button:
	var b := PauseTabs.row_button(58.0)
	b.name = "Ajuste_resolution"
	b.add_theme_stylebox_override("disabled", b.get_theme_stylebox("normal"))
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	var indent := Control.new() ## no lugar da caixa de marcar, para os títulos se alinharem
	indent.custom_minimum_size = Vector2(26, 0)
	indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(indent)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(UiStyle.label("RESOLUÇÃO", UiStyle.bold, 13, PauseTabs.INK))
	_resolution_hint = PauseTabs.body("", 14, PauseTabs.SOFT, false)
	text.add_child(_resolution_hint)
	_resolution_value = UiStyle.label("", UiStyle.bold, 12, PauseTabs.INK)
	row.add_child(_resolution_value)
	_resolution = b
	if store:
		store.connect("window_changed", _paint_resolution)
		b.pressed.connect(store.next_resolution)
		_paint_resolution()
	_rows.append(b)
	return b


## Linha do tamanho da HUD (plano 2026-12-08-tamanho-da-hud): Enter/clique alterna Grande → Normal → Pequena.
func _hud_size_row(store: Node) -> Button:
	var b := _value_row("Ajuste_hud_size", "TAMANHO DA HUD", "Menor deixa mais campo à mostra.")
	_hud_size_value = b.find_child("Valor", true, false) as Label
	if store:
		store.connect("hud_size_changed", _paint_hud_size)
		b.pressed.connect(store.next_hud_size)
		_paint_hud_size()
	_rows.append(b)
	return b


## Linha da opacidade dos golpes (plano 2026-12-10-tremor-e-opacidade): Enter/clique alterna 100 → 75 → 50 → 25 → 0%.
func _attack_opacity_row(store: Node) -> Button:
	var b := _value_row("Ajuste_attack_opacity", "OPACIDADE DOS GOLPES", "Menos efeito cobrindo o campo.")
	var value := b.find_child("Valor", true, false) as Label
	if store:
		var paint := func(_p: int = 0) -> void:
			var s := _settings()
			if s != null and is_instance_valid(value):
				value.text = str(s.call("attack_opacity_text"))
		store.connect("attack_opacity_changed", paint)
		b.pressed.connect(store.next_attack_opacity)
		paint.call()
	_rows.append(b)
	return b


## Linha do estilo visual (plano 2026-12-09-hd2d-nivel-1): Enter/clique alterna Clássico ↔ HD-2D.
func _visual_style_row(store: Node) -> Button:
	var b := _value_row("Ajuste_visual_style", "ESTILO VISUAL", "HD-2D: foco suave, brilho e luz.")
	_visual_style_value = b.find_child("Valor", true, false) as Label
	if store:
		store.connect("visual_style_changed", _paint_visual_style)
		b.pressed.connect(store.next_visual_style)
		_paint_visual_style()
	_rows.append(b)
	return b


## Linha de volume (plano 2026-12-08-som): Enter/clique sobe um passo; clique direito desce.
func _volume_row(store: Node, key: String, title: String, sub: String) -> Button:
	var b := _value_row("Ajuste_" + key, title.to_upper(), sub)
	if store:
		# método (e não lambda): a ligação some sozinha quando a página sai
		if not store.is_connected("volume_changed", _paint_volume):
			store.connect("volume_changed", _paint_volume)
		b.pressed.connect(store.next_volume.bind(key))
		b.gui_input.connect(func(e: InputEvent) -> void:
			var mb := e as InputEventMouseButton
			if mb != null and mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
				store.call("step_volume", key, -1))
		_paint_volume(key, 0, b)
	_rows.append(b)
	return b


## Repinta a linha do volume `key` (sinal GameSettings.volume_changed; `b` já dado na montagem).
func _paint_volume(key: String, _percent: int, b: Button = null) -> void:
	var store := _settings()
	if b == null:
		b = find_child("Ajuste_" + key, true, false) as Button
	if store != null and b != null:
		(b.find_child("Valor", true, false) as Label).text = str(store.call("volume_text", key))


## Botão de linha com título, explicação e um valor à direita (Label "Valor"), alinhado às linhas com caixa de marcar.
func _value_row(node_name: String, title: String, sub: String) -> Button:
	var b := PauseTabs.row_button(58.0)
	b.name = node_name
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 10)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	var indent := Control.new()
	indent.custom_minimum_size = Vector2(26, 0)
	indent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(indent)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(UiStyle.label(title, UiStyle.bold, 13, PauseTabs.INK))
	text.add_child(PauseTabs.body(sub, 14, PauseTabs.SOFT, false))
	var value := UiStyle.label("", UiStyle.bold, 12, PauseTabs.INK)
	value.name = "Valor"
	row.add_child(value)
	return b


func _paint_hud_size(_scale := 1.0) -> void:
	var store := _settings()
	if store != null and _hud_size_value != null:
		_hud_size_value.text = str(store.call("hud_size_text"))


func _paint_visual_style(_style := "") -> void:
	var store := _settings()
	if store != null and _visual_style_value != null:
		_visual_style_value.text = str(store.call("visual_style_text"))


func _paint_resolution() -> void:
	var store := _settings()
	if store == null or _resolution == null:
		return
	_resolution.disabled = bool(store.call("get_value", "fullscreen"))
	_resolution_value.text = str(store.call("resolution_text"))
	_resolution_hint.text = str(store.call("resolution_hint"))


func _settings() -> Node:
	return get_node_or_null("/root/GameSettings")


## Caixa de marcar em pixel (3 px por pixel de arte), lida do botão dono.
class CheckMark extends Control:
	var button: Button

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, PauseTabs.INK)
		draw_rect(r.grow(-3.0), PauseTabs.WELL)
		if button and button.button_pressed:
			var k := 3.0
			for p: Vector2 in [Vector2(2, 4), Vector2(3, 5), Vector2(4, 4), Vector2(5, 3), Vector2(6, 2)]:
				draw_rect(Rect2(p * k, Vector2(k, k * 1.4)), PauseTabs.GOOD)
