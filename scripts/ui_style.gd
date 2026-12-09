class_name UiStyle
extends RefCounted

## Estilo comum das telas da run (subida de nível, fim de run): paleta do bosque, Silkscreen, caixas de
## borda reta e os construtores de rótulo. Saiu de level_ui.gd (plano hud-fim-de-run, T1) para as
## telas não duplicarem cores e helpers.

const DIM := Color(0.016, 0.04, 0.024, 0.74)
const PANEL := Color("101c14")
const PANEL_HI := Color("1b3322")
const EDGE := Color("2e4a36")
const EDGE_HI := Color("4a6b55")
const TEXT := Color("e8f0e0")
const MUTED := Color("9fb59a")
const GOLD := Color("ffe27a")
const GREEN := Color("7ad36b")
const RED := Color("ff7a6b")
const SHADE := Color(0, 0, 0, 0.85)
const STAGE := Vector2(1280, 720) ## tela de referência das composições

static var bold: Font = load("res://assets/fonts/Silkscreen-Bold.ttf")
static var regular: Font = load("res://assets/fonts/Silkscreen-Regular.ttf")
static var _boxes: Dictionary = {}


## Palco de 1280 × 720 centrado na tela, para composições de posições fixas: em janelas de outra
## proporção o palco não deforma (o fundo ou o escurecimento, fora dele, seguem na tela toda).
static func stage() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_CENTER)
	c.offset_left = -STAGE.x * 0.5
	c.offset_top = -STAGE.y * 0.5
	c.offset_right = STAGE.x * 0.5
	c.offset_bottom = STAGE.y * 0.5
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## `wrap`: só para textos com largura dada pelo pai; num HBox, um Label com quebra fica sem largura
## e quebra letra por letra.
static func label(text: String, font: Font, size: int, color: Color, wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Caixa de borda reta, guardada por cor/largura (compartilhada: não animar a que vem daqui).
static func box(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var key := "%s|%s|%d|%d" % [fill.to_html(true), border.to_html(true), width, radius]
	if _boxes.has(key):
		return _boxes[key] as StyleBoxFlat
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.border_color = border
	b.set_border_width_all(width)
	b.set_corner_radius_all(radius)
	_boxes[key] = b
	return b


## Texto com negrito e cor por BBCode (rótulos em destaque no meio do texto).
static func rich(size := 11) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_override("normal_font", regular)
	r.add_theme_font_override("bold_font", bold)
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_color_override("default_color", TEXT)
	r.add_theme_constant_override("line_separation", 3)
	return r


## "Rótulo: resto" com o rótulo em negrito e colorido; sem ":", o texto todo normal (BBCode).
static func lead(text: String, color: Color) -> String:
	var cut := text.find(": ")
	if cut < 0:
		return esc(text)
	return "[b][color=#%s]%s[/color][/b] %s" % [color.to_html(false), esc(text.substr(0, cut)), esc(text.substr(cut + 2))]


## Texto vindo de dados dentro de BBCode.
static func esc(text: String) -> String:
	return text.replace("[", "[lb]")


## Número com ponto de milhar: 3104 → "3.104".
static func thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "." + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
