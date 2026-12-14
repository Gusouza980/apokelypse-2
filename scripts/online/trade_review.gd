extends Control

## Os dois exemplares de uma troca lado a lado (plano 2026-12-13-online-trades), com número de série, selo Beta e o aviso
## de raridades diferentes. Serve à revisão da proposta (trade_proposer.gd, com "Trocar carta" em cada lado) e à
## confirmação do aceite (trades_page.gd). O foco começa em Cancelar.

signal confirmed
signal canceled
## "Trocar carta" de um lado: "mine" ou "theirs".
signal change_requested(side: String)

const S := preload("res://scripts/online/social_style.gd")
const CardView := preload("res://scripts/online/trade_card_view.gd")

const AREA := Rect2(24, 84, 1008, 584)
const CARD := Vector2(172, 240)
const VIEW_W := 300.0
const VIEW_TOP := 46.0

var mine: CardView
var theirs: CardView
var ok_button: Button
var cancel_button: Button
var change_mine: Button
var change_theirs: Button
var _head: Label
var _nick: Label
var _counter: Label
var _warn: PanelContainer
var _warn_text: Label
var _note: Label
var _status: Label
var _allow_change := false


func build(node_name: String, allow_change: bool) -> void:
	name = node_name
	_allow_change = allow_change
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	var panel := S.panel("Revisao", AREA)
	add_child(panel)
	var title_row := HBoxContainer.new()
	title_row.position = Vector2(22, 12)
	title_row.size = Vector2(600, 28)
	title_row.add_theme_constant_override("separation", 10)
	title_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(title_row)
	_head = UiStyle.label("", UiStyle.bold, 16, S.GOLD)
	_head.name = "TituloTroca"
	_head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_head)
	# O apelido vem do servidor: Label comum (nunca BBCode), na fonte com minúsculas.
	_nick = UiStyle.label("", S.name_font(), 19, S.INK)
	_nick.name = "ApelidoTroca"
	_nick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_nick)
	_counter = UiStyle.label("", UiStyle.bold, 12, S.INK_SOFT)
	_counter.name = "ContadorTroca"
	_counter.position = Vector2(AREA.size.x - 342, 18)
	_counter.size = Vector2(320, 20)
	_counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	panel.add_child(_counter)
	var gap := 168.0
	var left := (AREA.size.x - VIEW_W * 2.0 - gap) * 0.5
	mine = CardView.new()
	mine.name = "CartaMinha"
	panel.add_child(mine)
	mine.build(CARD, VIEW_W, "VOCÊ DÁ")
	mine.position = Vector2(left, VIEW_TOP)
	theirs = CardView.new()
	theirs.name = "CartaDele"
	panel.add_child(theirs)
	theirs.build(CARD, VIEW_W, "VOCÊ RECEBE")
	theirs.position = Vector2(left + VIEW_W + gap, VIEW_TOP)
	var arrows := Arrows.new()
	arrows.position = Vector2(left + VIEW_W + 14, VIEW_TOP + 26 + CARD.y * 0.5 - 40)
	arrows.size = Vector2(gap - 28, 80)
	panel.add_child(arrows)
	var btn_y := 408.0
	change_mine = S.button("TrocarMinha", "Escolher outra carta", "leather", 11)
	change_mine.position = Vector2(left + 40, btn_y)
	change_mine.size = Vector2(VIEW_W - 80, 32)
	change_mine.pressed.connect(func() -> void: change_requested.emit("mine"))
	panel.add_child(change_mine)
	change_theirs = S.button("TrocarDele", "Escolher outra carta", "leather", 11)
	change_theirs.position = Vector2(theirs.position.x + 40, btn_y)
	change_theirs.size = Vector2(VIEW_W - 80, 32)
	change_theirs.pressed.connect(func() -> void: change_requested.emit("theirs"))
	panel.add_child(change_theirs)
	change_mine.visible = allow_change
	change_theirs.visible = allow_change
	_warn = PanelContainer.new()
	_warn.name = "AvisoRaridade"
	_warn.position = Vector2(22, 454)
	_warn.size = Vector2(AREA.size.x - 44, 36)
	_warn.custom_minimum_size = _warn.size
	_warn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wbox := UiStyle.box(Color("2c1611"), UiStyle.RED.darkened(0.2), 2, 0).duplicate() as StyleBoxFlat
	wbox.content_margin_left = 12
	wbox.content_margin_right = 12
	wbox.content_margin_top = 6
	wbox.content_margin_bottom = 6
	_warn.add_theme_stylebox_override("panel", wbox)
	panel.add_child(_warn)
	_warn_text = UiStyle.label("", UiStyle.bold, 13, S.DANGER_SOFT, true)
	_warn_text.name = "TextoRaridade"
	_warn_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_warn.add_child(_warn_text)
	_note = UiStyle.label("", UiStyle.regular, 12, S.INK_SOFT, true)
	_note.name = "NotaTroca"
	_note.position = Vector2(22, 498)
	_note.size = Vector2(AREA.size.x - 44, 30)
	_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_note)
	_status = UiStyle.label("", UiStyle.bold, 12, S.INK_SOFT, true)
	_status.name = "EstadoTroca"
	_status.position = Vector2(22, 498)
	_status.size = Vector2(AREA.size.x - 44, 30)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status.visible = false
	panel.add_child(_status)
	var bw := 250.0
	ok_button = S.button("ConfirmarTroca", "", "gold", 13)
	ok_button.position = Vector2(AREA.size.x * 0.5 - 12 - bw, 534)
	ok_button.size = Vector2(bw, 40)
	ok_button.pressed.connect(func() -> void: confirmed.emit())
	panel.add_child(ok_button)
	cancel_button = S.button("CancelarTroca", "Cancelar", "leather", 13)
	cancel_button.position = Vector2(AREA.size.x * 0.5 + 12, 534)
	cancel_button.size = Vector2(bw, 40)
	cancel_button.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		canceled.emit())
	panel.add_child(cancel_button)
	_link_focus()


func _link_focus() -> void:
	ok_button.focus_neighbor_left = ok_button.get_path()
	ok_button.focus_neighbor_right = ok_button.get_path_to(cancel_button)
	cancel_button.focus_neighbor_left = cancel_button.get_path_to(ok_button)
	cancel_button.focus_neighbor_right = cancel_button.get_path()
	ok_button.focus_next = ok_button.get_path_to(cancel_button)
	cancel_button.focus_previous = cancel_button.get_path_to(ok_button)
	for b: Button in [ok_button, cancel_button]:
		b.focus_neighbor_bottom = b.get_path()
	if _allow_change:
		ok_button.focus_neighbor_top = ok_button.get_path_to(change_mine)
		cancel_button.focus_neighbor_top = cancel_button.get_path_to(change_theirs)
		change_mine.focus_neighbor_right = change_mine.get_path_to(change_theirs)
		change_mine.focus_neighbor_left = change_mine.get_path()
		change_theirs.focus_neighbor_left = change_theirs.get_path_to(change_mine)
		change_theirs.focus_neighbor_right = change_theirs.get_path()
		change_mine.focus_neighbor_bottom = change_mine.get_path_to(ok_button)
		change_theirs.focus_neighbor_bottom = change_theirs.get_path_to(cancel_button)
		for b: Button in [change_mine, change_theirs]:
			b.focus_neighbor_top = b.get_path()
		cancel_button.focus_next = cancel_button.get_path_to(change_mine)
		change_mine.focus_next = change_mine.get_path_to(change_theirs)
		change_theirs.focus_next = change_theirs.get_path_to(ok_button)
	else:
		for b: Button in [ok_button, cancel_button]:
			b.focus_neighbor_top = b.get_path()
		cancel_button.focus_next = cancel_button.get_path_to(ok_button)
		ok_button.focus_previous = ok_button.get_path_to(cancel_button)


## Mostra os dois exemplares (`give` sai de mim, `get` chega). `extra_get` é uma linha verde sob a carta recebida.
func present(title: String, nick: String, give: Dictionary, get_copy: Dictionary, ok_text: String, note: String,
		counter: String, extra_get := "") -> void:
	_head.text = title
	_nick.text = nick
	_counter.text = counter
	mine.show_copy(give)
	theirs.show_copy(get_copy, extra_get)
	ok_button.text = ok_text
	var give_id := str(give.get("card_id", ""))
	var get_id := str(get_copy.get("card_id", ""))
	var differ := CardView.tier_of(give_id) != CardView.tier_of(get_id)
	_warn.visible = differ
	if differ:
		_warn_text.text = "Atenção: raridades diferentes. Você dá %s e recebe %s." % [CardView.tier_label(give_id),
			CardView.tier_label(get_id)]
	_note.text = note
	set_status("", false)
	set_locked(false, false)
	visible = true


## Linha de estado ("Enviando...", erro do servidor) no lugar da nota.
func set_status(text: String, error: bool) -> void:
	_status.text = text
	_status.visible = text != ""
	_note.visible = text == ""
	_status.add_theme_color_override("font_color", S.DANGER if error else S.INK_SOFT)


## `action_off`: confirmar e trocar carta desligados (há pedido em andamento); `all_off`: também o Cancelar.
func set_locked(action_off: bool, all_off: bool) -> void:
	ok_button.disabled = action_off or all_off
	change_mine.disabled = action_off or all_off
	change_theirs.disabled = action_off or all_off
	cancel_button.disabled = all_off


func status_text() -> String:
	return _status.text if _status.visible else ""


func warning_text() -> String:
	return _warn_text.text if _warn.visible else ""


func advance(delta: float) -> void:
	if visible:
		mine.advance(delta)
		theirs.advance(delta)


## Duas setas em sentidos opostos entre as cartas.
class Arrows extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := size.x
		var h := size.y
		var head := clampf(w * 0.3, 4.0, 16.0)
		var thick := clampf(w * 0.05, 2.0, 4.0)
		var y1 := h * 0.5 - clampf(h * 0.22, 6.0, 18.0)
		var y2 := h * 0.5 + clampf(h * 0.22, 6.0, 18.0)
		_arrow(Vector2(2, y1), Vector2(w - 2, y1), Color("ffd23f"), head, thick)
		_arrow(Vector2(w - 2, y2), Vector2(2, y2), Color("c9bfa6"), head, thick)

	func _arrow(a: Vector2, b: Vector2, c: Color, head: float, thick: float) -> void:
		var dir := (b - a).normalized()
		var side := Vector2(-dir.y, dir.x)
		draw_line(a, b - dir * head * 0.6, c, thick)
		draw_colored_polygon(PackedVector2Array([b, b - dir * head + side * head * 0.6, b - dir * head - side * head * 0.6]), c)
