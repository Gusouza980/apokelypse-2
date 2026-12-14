extends RefCounted

## Cores e peças da tela Social (madeira, couro e dourado), compartilhadas pela aba Perfil, pela aba Amigos e pela ficha
## de perfil (social_ui.gd, friends_page.gd e profile_card.gd).

const BG_TOP := Color("1d1510")
const BG_BOT := Color("281d14")
const LEATHER := Color("281d14")
const LEATHER_DARK := Color("16100c")
const POCKET_EMPTY := Color("0e0a08")
const BORDER_WOOD := Color("8a6a3e")
const BORDER_MUTED := Color("4f3c24")
const GOLD := Color("ffd23f")
const INK := Color("f4ecd8")
const INK_SOFT := Color("c9bfa6")
const INK_FAINT := Color("6e5a44")
const FOCUS_RING := Color("94f3cd")
const BETA := Color("7fd8e8")
const ONLINE := Color("7ad36b")
const PLAYING := Color("ffb347")
const DANGER := Color("ff7a6b")
const DANGER_SOFT := Color("ffb3a8")
const CARD_W := 600.0


## O apelido aparece numa fonte com minúsculas de verdade: a Silkscreen desenha tudo em caixa alta, e quem escolhe um
## apelido para sempre precisa ver "Ana" e "ANA" diferentes.
static func name_font() -> Font:
	var f := FontVariation.new()
	f.base_font = ThemeDB.fallback_font
	f.variation_embolden = 0.6
	return f


## Texto livre dos jogadores (mensagens do chat, campos de texto): a mesma fonte com minúsculas, sem o negrito do
## apelido, para frases longas lerem bem e "oi" não virar "OI".
static func text_font() -> Font:
	return ThemeDB.fallback_font


## Selo das cartas vindas do vínculo beta (decisão D9): só visual.
static func beta_chip() -> PanelContainer:
	var chip := PanelContainer.new()
	chip.name = "Beta"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(BETA, Color("12303a"), 2, 0).duplicate() as StyleBoxFlat
	box.content_margin_left = 5
	box.content_margin_right = 5
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	chip.add_theme_stylebox_override("panel", box)
	chip.add_child(UiStyle.label("BETA", UiStyle.bold, 9, Color("0b1d24")))
	return chip


## Selo vermelho com um número (pedidos de amizade pendentes).
static func count_pill(node_name: String) -> PanelContainer:
	var pill := PanelContainer.new()
	pill.name = node_name
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(Color("c8402f"), Color("ffd9c9"), 2, 0).duplicate() as StyleBoxFlat
	box.content_margin_left = 6
	box.content_margin_right = 6
	box.content_margin_top = 0
	box.content_margin_bottom = 1
	pill.add_theme_stylebox_override("panel", box)
	var l := UiStyle.label("", UiStyle.bold, 11, Color("fff4ea"))
	l.name = "Numero"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pill.add_child(l)
	pill.visible = false
	return pill


static func set_pill(pill: Control, n: int) -> void:
	pill.visible = n > 0
	(pill.get_node("Numero") as Label).text = str(n) if n < 100 else "99+"


## Painel de couro com a borda de cima mais grossa.
static func panel(node_name: String, r: Rect2) -> Panel:
	var p := Panel.new()
	p.name = node_name
	p.position = r.position
	p.size = r.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(LEATHER, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	box.border_width_top = 4
	p.add_theme_stylebox_override("panel", box)
	return p


## Cartão central (mensagens, formulários e confirmações) centrado em `area`; devolve a coluna de conteúdo.
static func card(parent: Control, node_name: String, area: Rect2) -> VBoxContainer:
	var center := CenterContainer.new()
	center.name = node_name
	center.position = area.position
	center.size = area.size
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)
	var pc := PanelContainer.new()
	pc.custom_minimum_size = Vector2(CARD_W, 0)
	var box := UiStyle.box(LEATHER, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	box.border_width_top = 4
	box.set_content_margin_all(24)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_size = 6
	box.shadow_offset = Vector2(0, 4)
	pc.add_theme_stylebox_override("panel", box)
	center.add_child(pc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	pc.add_child(col)
	return col


## Botão de texto: `kind` "gold" (ação principal), "leather" ou "danger" (remover, bloquear).
static func button(node_name: String, text: String, kind := "leather", font_size := 0) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	match kind:
		"gold":
			gold(b, font_size if font_size > 0 else 13)
		"danger":
			danger(b, font_size if font_size > 0 else 12)
		_:
			leather(b, font_size if font_size > 0 else 12)
	return b


static func leather(b: Button, font_size: int) -> void:
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", UiStyle.box(Color("3a2a16"), BORDER_WOOD, 2, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color("2a1e10"), GOLD, 2, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("523a1e"), GOLD, 2, 0))
	b.add_theme_stylebox_override("focus", ring())
	b.add_theme_stylebox_override("disabled", UiStyle.box(Color("221810"), BORDER_MUTED, 2, 0))
	for fc: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, INK)
	b.add_theme_color_override("font_hover_color", GOLD)
	b.add_theme_color_override("font_disabled_color", INK_FAINT)


static func gold(b: Button, font_size: int) -> void:
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", font_size)
	var box := UiStyle.box(Color("f0a31e"), Color("c47a27"), 2, 0).duplicate() as StyleBoxFlat
	box.border_width_bottom = 4
	var hot := UiStyle.box(Color("ffe37a"), Color("c47a27"), 2, 0).duplicate() as StyleBoxFlat
	hot.border_width_bottom = 4
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color("d4890f"), Color("c47a27"), 2, 0))
	b.add_theme_stylebox_override("focus", ring())
	b.add_theme_stylebox_override("disabled", UiStyle.box(Color("5a4426"), Color("4f3c24"), 2, 0))
	for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, Color("3a2300"))
	b.add_theme_color_override("font_disabled_color", Color("9a8462"))


## Couro com texto e borda avermelhados: ações que desfazem algo (remover, recusar, bloquear).
static func danger(b: Button, font_size: int) -> void:
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", UiStyle.box(Color("3a1d16"), Color("9a4a3a"), 2, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color("2a130e"), DANGER, 2, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("5a2a1f"), DANGER, 2, 0))
	b.add_theme_stylebox_override("focus", ring())
	b.add_theme_stylebox_override("disabled", UiStyle.box(Color("221810"), BORDER_MUTED, 2, 0))
	for fc: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, DANGER_SOFT)
	b.add_theme_color_override("font_hover_color", Color("ffd9cf"))
	b.add_theme_color_override("font_disabled_color", INK_FAINT)


## Anel de foco por cima do estilo do botão (o foco fica visível em qualquer estado).
static func ring() -> StyleBoxFlat:
	var r := StyleBoxFlat.new()
	r.draw_center = false
	r.border_color = FOCUS_RING
	r.set_border_width_all(3)
	r.expand_margin_left = 3
	r.expand_margin_right = 3
	r.expand_margin_top = 3
	r.expand_margin_bottom = 3
	return r


## Campo de apelido (formulário do perfil e "adicionar amigo").
static func name_field(node_name: String, placeholder: String, font_size := 20) -> LineEdit:
	var f := LineEdit.new()
	f.name = node_name
	f.max_length = 16
	f.placeholder_text = placeholder
	f.custom_minimum_size = Vector2(0, 44)
	f.context_menu_enabled = false
	f.virtual_keyboard_enabled = true
	f.add_theme_font_override("font", name_font())
	f.add_theme_font_size_override("font_size", font_size)
	f.add_theme_color_override("font_color", INK)
	f.add_theme_color_override("font_placeholder_color", INK_FAINT)
	f.add_theme_color_override("caret_color", GOLD)
	var fbox := UiStyle.box(LEATHER_DARK, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	fbox.content_margin_left = 12
	fbox.content_margin_right = 12
	f.add_theme_stylebox_override("normal", fbox)
	var ffocus := fbox.duplicate() as StyleBoxFlat
	ffocus.border_color = FOCUS_RING
	ffocus.set_border_width_all(3)
	ffocus.draw_center = false
	f.add_theme_stylebox_override("focus", ffocus)
	return f
