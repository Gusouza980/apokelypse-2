class_name PauseTabs
extends RefCounted

## Registro das abas do menu de pausa (plano 2026-12-03-melhorias-visuais-da-run, item 4) e o material
## comum das páginas (cores de tinta sobre papel e construtores de rótulo, seção e barra).
##
## Para ACRESCENTAR uma aba: crie um script de página e ponha uma linha em LIST. Nada mais muda.
## Cada linha: `id`, `title` (texto da aba), `icon` (nome de UiIcons.stat_icon) e `page` (script que
## estende Control) ou `soon: true` (aparece apagada, com "em breve", e não abre).
##
## Contrato de uma página (o menu chama, nesta ordem):
## - `build(menu: Node) -> void`: monta o conteúdo. `menu.player()`, `menu.run()` e `menu.config()` dão o
##   jogador, o RunDirector e o RunConfig. Chamado a cada vez que a aba abre (os números mudam na run).
## - `items() -> Array[Control]` (opcional): os botões que as setas percorrem, em ordem.
## - `on_select(item: Control) -> void` (opcional): o item em foco mudou (por teclado ou mouse).
## Enter num item aperta o botão (alterna, se for de alternar).

const LIST: Array[Dictionary] = [
	{"id": "status", "title": "Status", "icon": "heart", "page": preload("res://scripts/pause_page_status.gd")},
	{"id": "moves", "title": "Ataques", "icon": "fist", "page": preload("res://scripts/pause_page_moves.gd")},
	{"id": "settings", "title": "Configurações", "icon": "gear", "page": preload("res://scripts/pause_page_settings.gd")},
	{"id": "partners", "title": "Companheiros", "icon": "ball", "page": preload("res://scripts/pause_page_partners.gd")},
	{"id": "items", "title": "Itens", "icon": "bag", "page": preload("res://scripts/pause_page_items.gd")},
]

## Tinta sobre o papel (PaperCard), a mesma família da Tenda de Pesquisa (upgrades_ui.gd).
const INK := Color("3a2410")
const SOFT := Color("7a6038")
const FAINT := Color("b8a578")
const GOOD := Color("2f7a3c")
const BAD := Color("a8321f")
const HEAD := Color("8a4a12")
const WELL := Color("e4d3a6")
const WELL_EDGE := Color("c2ab78")


## Rótulo de título de seção: quadradinho na cor `tint` e o texto em negrito.
static func section(text: String, tint: Color = HEAD) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mark := ColorRect.new()
	mark.color = tint
	mark.custom_minimum_size = Vector2(8, 8)
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(mark)
	row.add_child(UiStyle.label(text.to_upper(), UiStyle.bold, 13, INK))
	return row


## Texto corrido (fonte padrão, legível em tamanho pequeno), na tinta do papel.
static func body(text: String, size := 15, color := INK, wrap := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Texto com BBCode na tinta do papel.
static func rich(size := 14) -> RichTextLabel:
	var r := UiStyle.rich(size)
	r.remove_theme_font_override("normal_font")
	r.remove_theme_font_override("bold_font")
	r.add_theme_color_override("default_color", INK)
	return r


## "Rótulo: resto" com o rótulo em negrito e colorido; sem ":", o texto todo normal.
static func lead(text: String, color: Color) -> String:
	return UiStyle.lead(text, color)


## Barra de papel: fundo rebaixado, preenchida até `frac` com `fill`.
static func bar(frac: float, fill: Color, height := 8.0) -> Control:
	var b := PaperBar.new()
	b.frac = clampf(frac, 0.0, 1.0)
	b.fill = fill
	b.custom_minimum_size = Vector2(0, height)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


## Ícone de pixel ampliado sem borrar (12 × 12 → 24 × 24).
static func icon(tex: Texture2D, side := 24.0) -> TextureRect:
	var r := TextureRect.new()
	r.texture = tex
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(side, side)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Botão de linha sobre o papel (golpe, ajuste): fundo transparente; com foco ou mouse, um quadro de tinta.
static func row_button(min_h: float) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, min_h)
	b.focus_mode = Control.FOCUS_ALL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var calm := UiStyle.box(Color(WELL, 0.0), Color(WELL_EDGE, 0.0), 2, 0)
	var hot := UiStyle.box(WELL, INK, 2, 0)
	b.add_theme_stylebox_override("normal", calm)
	b.add_theme_stylebox_override("hover", hot)
	b.add_theme_stylebox_override("pressed", calm)
	b.add_theme_stylebox_override("hover_pressed", hot)
	b.add_theme_stylebox_override("focus", hot)
	return b


## Barra rebaixada no papel, em pixels inteiros.
class PaperBar extends Control:
	var frac := 0.0
	var fill := GOOD

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size).abs()
		draw_rect(r, INK)
		draw_rect(r.grow(-2.0), WELL)
		var w := floorf((r.size.x - 4.0) * frac)
		if w > 0.0:
			draw_rect(Rect2(2, 2, w, r.size.y - 4.0), fill)
			draw_rect(Rect2(2, 2, w, 2.0), fill.lightened(0.3))
