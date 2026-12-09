extends Control

## Traits (plano docs/plans/2026-12-09-traits.md): tela cheia do acampamento, aberta pela opção "Traits" da aba Coleção
## e pela ficha da Pokédex ([R]); title_screen.gd a hospeda na moldura de 1056 px, como a Maestria.
## Esquerda: as linhas evolutivas que o jogador tem (o parceiro primeiro), com quantas traits cada uma tem e as gemas
## das equipadas. Direita: a linha escolhida, as VAGAS (N, de Traits.slots_for; hoje 1), a coleção dela (cartões da cor da
## raridade, da mais rara para a mais comum) e a comparação "na vaga" × "escolhida".
## Teclado/controle: ↑↓ na lista, → entra nos cartões; Enter/A equipa o cartão na vaga ativa (ou tira, se já está nela);
## [1]..[N] ou clique escolhem a vaga ativa; Del/X tira a trait da vaga ativa; Esc/B volta.
## Só lê/grava pela API estática `Traits` (o save do web: ptraitOwn/ptraitSel). Montada uma vez; refeita em `open`.

signal closed

const LIST := Rect2(24, 84, 300, 616)
const DETAIL := Rect2(336, 84, 696, 616)
const ROW_H := 52.0
const CARD := Vector2(324, 66)
const CARD_GAP := Vector2(12, 8)
const SLOT_H := 78.0
const SCROLL_W := 8.0
const BG_TOP := Color("0d1014")
const BG_BOT := Color("171c22")
const ACCENT := Color("c47bff")

var _root := -1 ## linha escolhida (raiz)
var _slot := 0 ## vaga ativa
var _focus_id := "" ## cartão com foco (para a comparação)
var _rows: Array[Button] = []
var _row_dex: Array[int] = []
var _list_box: VBoxContainer
var _list_scroll: ScrollContainer
var _d_name: Label
var _d_sub: Label
var _d_portrait: Control
var _slots_row: HBoxContainer
var _slot_buttons: Array[Button] = []
var _coll_head: Label
var _cards_scroll: ScrollContainer
var _cards: GridContainer
var _card_buttons: Array[Button] = []
var _card_ids: Array[String] = []
var _cmp_now: RichTextLabel
var _cmp_pick: RichTextLabel
var _note: Label
var _msg_lbl: Label
var _msg := ""


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_build_header()
	_build_list()
	_build_detail()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))
	var at := Vector2(DETAIL.position.x + DETAIL.size.x * 0.5, DETAIL.position.y + 60.0)
	for ring in 5:
		draw_circle(at, 110.0 + float(ring) * 70.0, Color(ACCENT, 0.045 - float(ring) * 0.008))


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		if key.keycode >= KEY_1 and key.keycode <= KEY_9:
			var k := int(key.keycode - KEY_1)
			if k < _slot_buttons.size():
				set_slot(k)
				get_viewport().set_input_as_handled()
			return
		if key.keycode == KEY_DELETE or key.keycode == KEY_BACKSPACE:
			clear_slot()
			get_viewport().set_input_as_handled()
			return
	var pad := event as InputEventJoypadButton
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_X:
		clear_slot()
		get_viewport().set_input_as_handled()
	elif pad and pad.pressed and (pad.button_index == JOY_BUTTON_LEFT_SHOULDER or pad.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		if not _slot_buttons.is_empty():
			set_slot(posmod(_slot + (1 if pad.button_index == JOY_BUTTON_RIGHT_SHOULDER else -1), _slot_buttons.size()))
		get_viewport().set_input_as_handled()


## Abre na linha de `dex` (0 = a do parceiro).
func open(dex := 0) -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	if dex <= 0 and cfg:
		dex = int(cfg.dex)
	_msg = ""
	_fill_list()
	select_line(Traits.root_of(maxi(1, dex)))


func focus_default() -> void:
	if not _card_buttons.is_empty():
		var at := _card_ids.find(_equipped()[_slot]) if _slot < _equipped().size() else -1
		_card_buttons[maxi(0, at)].grab_focus.call_deferred()
		return
	var i := _row_dex.find(_root)
	if i >= 0:
		_rows[i].grab_focus.call_deferred()


func selected_root() -> int:
	return _root


func active_slot() -> int:
	return _slot


## Ids dos cartões na ordem em que aparecem (checks).
func card_ids() -> Array[String]:
	return _card_ids.duplicate()


## Textos das vagas, da comparação e do cabeçalho (checks).
func detail_lines() -> Array[String]:
	var out: Array[String] = [_d_name.text, _d_sub.text, _coll_head.text, _cmp_now.get_parsed_text(), _cmp_pick.get_parsed_text(), _note.text]
	for b in _slot_buttons:
		out.append((b.get_meta("text") as String))
	return out


func slot_button(i: int) -> Button:
	return _slot_buttons[i] if i < _slot_buttons.size() else null


func card_button(id: String) -> Button:
	var i := _card_ids.find(id)
	return _card_buttons[i] if i >= 0 else null


func list_rows() -> Array[Button]:
	return _rows


# ---------------------------------------------------------------- ações

func select_line(root_dex: int) -> void:
	_root = root_dex
	_slot = clampi(_slot, 0, Traits.slots_for(_root) - 1)
	var empty := _equipped().find("")
	if empty >= 0 and _slot >= _equipped().size():
		_slot = empty
	_focus_id = ""
	for i in _rows.size():
		_paint_row(i)
	_paint_detail()


func set_slot(i: int) -> void:
	if i < 0 or i >= Traits.slots_for(_root):
		return
	_slot = i
	Sfx.ui(Sfx.SELECT)
	_paint_slots()
	_paint_compare()


## Enter num cartão: equipa na vaga ativa; se já está nela, tira.
func pick(id: String) -> bool:
	var data := _save_data()
	var sel := Traits.equipped(data, _root)
	var ok := false
	if _slot < sel.size() and sel[_slot] == id:
		ok = Traits.unequip(data, _root, _slot)
		_msg = "%s saiu da vaga %d." % [Traits.name_of(id), _slot + 1]
	else:
		ok = Traits.equip(data, _root, _slot, id)
		_msg = "%s equipada na vaga %d." % [Traits.name_of(id), _slot + 1]
	if not ok:
		Sfx.ui(Sfx.ERROR)
		return false
	_saved()
	Sfx.ui(Sfx.CONFIRM)
	_after_change(id)
	return true


## Tira a trait da vaga ativa.
func clear_slot() -> bool:
	var data := _save_data()
	var sel := Traits.equipped(data, _root)
	if _slot >= sel.size() or sel[_slot] == "":
		Sfx.ui(Sfx.ERROR)
		return false
	var was := sel[_slot]
	Traits.unequip(data, _root, _slot)
	_msg = "Vaga %d vazia." % (_slot + 1)
	_saved()
	Sfx.ui(Sfx.CONFIRM)
	_after_change(was)
	return true


func _after_change(focus_id: String) -> void:
	_paint_row(_row_dex.find(_root))
	_paint_detail()
	_focus_id = focus_id
	var b := card_button(focus_id)
	if b:
		b.grab_focus.call_deferred()
	_paint_compare()


func _saved() -> void:
	var save := get_node_or_null("/root/SaveGame")
	if save:
		save.call("save_file")


func _save_data() -> Dictionary:
	var save := get_node_or_null("/root/SaveGame")
	return save.call("data") if save else {}


func _equipped() -> Array[String]:
	return Traits.equipped(_save_data(), _root)


# ---------------------------------------------------------------- montagem (uma vez)

func _build_header() -> void:
	var title := UiStyle.label("TRAITS", UiStyle.bold, 22, UiStyle.GOLD)
	title.position = Vector2(24, 24)
	add_child(title)
	var sub := UiStyle.label("EMBLEMAS PERMANENTES DE CADA LINHA EVOLUTIVA", UiStyle.regular, 11, UiStyle.MUTED)
	sub.position = Vector2(26, 58)
	add_child(sub)
	var hint := UiStyle.label("ENTER EQUIPA/TIRA   1-%d VAGA   DEL TIRA   ESC VOLTAR" % Traits.slots_max, UiStyle.regular, 10, UiStyle.MUTED)
	hint.name = "Dicas"
	hint.position = Vector2(336, 44)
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


func _build_list() -> void:
	var panel := _panel(LIST, UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 2, 0))
	_place(panel, UiStyle.label("SUAS LINHAS", UiStyle.bold, 10, UiStyle.MUTED), Vector2(12, 10), Vector2(200, 14))
	_list_scroll = _scroll(panel, Rect2(8, 30, LIST.size.x - 14, LIST.size.y - 38))
	_list_box = VBoxContainer.new()
	_list_box.add_theme_constant_override("separation", 4)
	_list_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_list_scroll.add_child(_list_box)


func _build_detail() -> void:
	var box := UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 2, 0).duplicate() as StyleBoxFlat
	box.border_width_top = 4
	box.border_color = ACCENT.darkened(0.35)
	var panel := _panel(DETAIL, box)
	_d_portrait = Control.new()
	_d_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_d_portrait.draw.connect(_draw_portrait)
	_place(panel, _d_portrait, Vector2(16, 14), Vector2(56, 56))
	_d_name = UiStyle.label("", UiStyle.bold, 20, UiStyle.TEXT)
	_d_name.name = "NomeLinha"
	_place(panel, _d_name, Vector2(84, 16), Vector2(DETAIL.size.x - 100, 26))
	_d_sub = UiStyle.label("", UiStyle.regular, 10, UiStyle.MUTED)
	_d_sub.name = "SubLinha"
	_place(panel, _d_sub, Vector2(84, 48), Vector2(DETAIL.size.x - 100, 16))
	_place(panel, UiStyle.label("VAGAS", UiStyle.bold, 10, UiStyle.MUTED), Vector2(16, 82), Vector2(200, 14))
	_msg_lbl = UiStyle.label("", UiStyle.bold, 10, UiStyle.GOLD)
	_msg_lbl.name = "Resultado"
	_msg_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_msg_lbl.clip_text = true
	_place(panel, _msg_lbl, Vector2(120, 82), Vector2(DETAIL.size.x - 136, 14))
	_slots_row = HBoxContainer.new()
	_slots_row.name = "Vagas"
	_slots_row.add_theme_constant_override("separation", 10)
	_place(panel, _slots_row, Vector2(16, 100), Vector2(DETAIL.size.x - 32, SLOT_H))
	_coll_head = UiStyle.label("", UiStyle.bold, 10, UiStyle.MUTED)
	_coll_head.name = "TituloColecao"
	_place(panel, _coll_head, Vector2(16, 192), Vector2(DETAIL.size.x - 32, 14))
	_cards_scroll = _scroll(panel, Rect2(16, 210, DETAIL.size.x - 24, 262))
	_cards = GridContainer.new()
	_cards.name = "Cartoes"
	_cards.columns = 2
	_cards.add_theme_constant_override("h_separation", int(CARD_GAP.x))
	_cards.add_theme_constant_override("v_separation", int(CARD_GAP.y))
	_cards_scroll.add_child(_cards)
	# Comparação: na vaga ativa × escolhida (foco).
	var cmp := PanelContainer.new()
	cmp.name = "Comparacao"
	cmp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cbox := UiStyle.box(UiStyle.PANEL_HI, UiStyle.EDGE_HI, 1, 0).duplicate() as StyleBoxFlat
	cbox.set_content_margin_all(8)
	cmp.add_theme_stylebox_override("panel", cbox)
	_place(panel, cmp, Vector2(16, 482), Vector2(DETAIL.size.x - 32, 86))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 14)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cmp.add_child(cols)
	_cmp_now = UiStyle.rich(10)
	_cmp_now.custom_minimum_size = Vector2((DETAIL.size.x - 32 - 16 - 14) * 0.5, 0)
	cols.add_child(_cmp_now)
	_cmp_pick = UiStyle.rich(10)
	_cmp_pick.custom_minimum_size = Vector2((DETAIL.size.x - 32 - 16 - 14) * 0.5, 0)
	cols.add_child(_cmp_pick)
	_note = UiStyle.label("", UiStyle.regular, 10, UiStyle.MUTED, true)
	_note.name = "Nota"
	_place(panel, _note, Vector2(16, 574), Vector2(DETAIL.size.x - 32, 34))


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


# ---------------------------------------------------------------- lista de linhas

## Raízes das linhas que o jogador tem: a do parceiro, depois as com trait (mais primeiro), depois as outras por nº.
func _lines() -> Array[int]:
	var cfg := get_node_or_null("/root/RunConfig")
	var out: Array[int] = []
	if cfg == null:
		return out
	for dex: int in cfg.owned:
		var r := Traits.root_of(dex)
		if not out.has(r):
			out.append(r)
	var partner := Traits.root_of(int(cfg.dex))
	var data := _save_data()
	out.sort_custom(func(a: int, b: int) -> bool:
		if (a == partner) != (b == partner):
			return a == partner
		var na := Traits.owned(data, a).size()
		var nb := Traits.owned(data, b).size()
		return na > nb if na != nb else a < b)
	return out


func _fill_list() -> void:
	for c in _list_box.get_children():
		_list_box.remove_child(c)
		c.queue_free()
	_rows.clear()
	_row_dex.clear()
	for r in _lines():
		var b := _line_row(r)
		_list_box.add_child(b)
		_rows.append(b)
		_row_dex.append(r)


func _line_row(r: int) -> Button:
	var b := Button.new()
	b.name = "Linha_%d" % r
	b.custom_minimum_size = Vector2(LIST.size.x - 14 - SCROLL_W - 6, ROW_H)
	b.focus_mode = Control.FOCUS_ALL
	b.set_meta("box", UiStyle.box(UiStyle.PANEL_HI.darkened(0.15), UiStyle.EDGE, 1, 0).duplicate())
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, b.get_meta("box") as StyleBoxFlat)
	b.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), Color.WHITE, 2, 0))
	var pic := Control.new()
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := HudKit.idle_portrait(r)
	pic.draw.connect(func() -> void:
		var box := Rect2(Vector2.ZERO, pic.size)
		pic.draw_rect(box, UiStyle.PANEL.darkened(0.3))
		if tex:
			pic.draw_texture_rect(tex, HudKit.portrait_rect(tex, box, 3.0, 2.0, 2.0), false))
	_place(b, pic, Vector2(6, 6), Vector2(40, 40))
	var nm := UiStyle.label(str(Stats.mon_of(r).get("name", "#%d" % r)), UiStyle.bold, 11, UiStyle.TEXT)
	nm.clip_text = true
	_place(b, nm, Vector2(54, 8), Vector2(150, 16))
	var count := UiStyle.label("", UiStyle.regular, 9, UiStyle.MUTED)
	count.name = "Conta"
	_place(b, count, Vector2(54, 28), Vector2(140, 14))
	var gems := Control.new()
	gems.name = "Gemas"
	gems.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gems.draw.connect(_draw_gems.bind(gems, r))
	_place(b, gems, Vector2(b.custom_minimum_size.x - 70, 18), Vector2(62, 16))
	b.focus_entered.connect(func() -> void:
		if _root != r:
			select_line(r))
	b.pressed.connect(func() -> void:
		select_line(r)
		focus_default())
	return b


## Uma gema por vaga: cheia na cor da raridade da equipada, vazia com contorno.
func _draw_gems(c: Control, r: int) -> void:
	var sel := Traits.equipped(_save_data(), r)
	var x := c.size.x - 12.0
	for i in range(sel.size() - 1, -1, -1):
		var at := Vector2(x, 2)
		var pts := PackedVector2Array([at + Vector2(6, 0), at + Vector2(12, 6), at + Vector2(6, 12), at + Vector2(0, 6)])
		if sel[i] != "":
			c.draw_colored_polygon(pts, Traits.rarity_color(Traits.rarity_of(sel[i])))
		pts.append(pts[0])
		c.draw_polyline(pts, Color(0, 0, 0, 0.8) if sel[i] != "" else UiStyle.EDGE_HI, 1.0)
		x -= 16.0


func _paint_row(i: int) -> void:
	if i < 0 or i >= _rows.size():
		return
	var b := _rows[i]
	var r := _row_dex[i]
	var n := Traits.owned(_save_data(), r).size()
	(b.find_child("Conta", true, false) as Label).text = ("%d trait%s" % [n, "s" if n != 1 else ""]) if n > 0 else "nenhuma trait"
	(b.find_child("Conta", true, false) as Label).add_theme_color_override("font_color", UiStyle.TEXT if n > 0 else UiStyle.MUTED)
	var box := b.get_meta("box") as StyleBoxFlat
	var on := r == _root
	box.bg_color = UiStyle.PANEL_HI.lerp(ACCENT, 0.18) if on else UiStyle.PANEL_HI.darkened(0.15)
	box.border_color = ACCENT if on else UiStyle.EDGE
	box.border_width_left = 4 if on else 1
	b.queue_redraw()
	(b.find_child("Gemas", true, false) as Control).queue_redraw()


# ---------------------------------------------------------------- detalhe

func _draw_portrait() -> void:
	var box := Rect2(Vector2.ZERO, _d_portrait.size)
	_d_portrait.draw_rect(box, UiStyle.PANEL.darkened(0.3))
	_d_portrait.draw_rect(box, ACCENT.darkened(0.4), false, 1.0)
	if _root > 0:
		var tex := HudKit.idle_portrait(_root)
		if tex:
			_d_portrait.draw_texture_rect(tex, HudKit.portrait_rect(tex, box, 4.0, 3.0, 3.0), false)


func _paint_detail() -> void:
	var data := _save_data()
	var mon := Stats.mon_of(_root)
	var n := Traits.slots_for(_root)
	_d_name.text = "Linha de %s" % str(mon.get("name", "#%d" % _root))
	var cfg := get_node_or_null("/root/RunConfig")
	var partner := cfg != null and Traits.root_of(int(cfg.dex)) == _root
	_d_sub.text = "%d vaga%s de trait · vale para toda a linha evolutiva%s" % [n, "s" if n != 1 else "", " · parceiro da próxima run" if partner else ""]
	_d_portrait.queue_redraw()
	_paint_slots()
	# Coleção.
	for c in _cards.get_children():
		_cards.remove_child(c)
		c.queue_free()
	_card_buttons.clear()
	_card_ids.clear()
	var own := Traits.owned(data, _root)
	_coll_head.text = "COLEÇÃO DA LINHA · %d" % own.size()
	for id in own:
		var b := _card(id)
		_cards.add_child(b)
		_card_buttons.append(b)
		_card_ids.append(id)
	if own.is_empty():
		var none := UiStyle.label("Nenhuma trait desta linha ainda. Cada tirada do Gacha tem 30% de chance de trazer uma para o Pokémon que sair.", UiStyle.regular, 11, UiStyle.MUTED, true)
		none.name = "Vazio"
		none.custom_minimum_size = Vector2(CARD.x * 2 + CARD_GAP.x, 0)
		_cards.add_child(none)
	_link_focus()
	_paint_compare()
	var w := Traits.rarity_weights
	_msg_lbl.text = _msg
	_note.text = "No Gacha: 30%% das tiradas trazem trait. Comum %d · Incomum %d · Rara %d · Épica %d · Lendária %d (%%). A raridade decide o valor e quais podem vir; repetida não vale nada." % [int(w[0]), int(w[1]), int(w[2]), int(w[3]), int(w[4])]


func _paint_slots() -> void:
	for c in _slots_row.get_children():
		_slots_row.remove_child(c)
		c.queue_free()
	_slot_buttons.clear()
	var sel := _equipped()
	var n := sel.size()
	var w := (DETAIL.size.x - 32.0 - 10.0 * float(n - 1)) / float(n)
	for i in n:
		var b := Button.new()
		b.name = "Vaga_%d" % i
		b.custom_minimum_size = Vector2(w, SLOT_H)
		b.focus_mode = Control.FOCUS_NONE
		var id := sel[i]
		var on := i == _slot
		var col := Traits.rarity_color(Traits.rarity_of(id)) if id != "" else UiStyle.EDGE_HI
		var box := UiStyle.box(UiStyle.PANEL_HI.lerp(col, 0.14) if id != "" else UiStyle.PANEL.darkened(0.2), col if id != "" else UiStyle.EDGE, 2, 0).duplicate() as StyleBoxFlat
		box.border_width_left = 6 if id != "" else 2
		if on:
			box.border_color = Color.WHITE
			box.set_border_width_all(3)
			box.border_width_left = 6
		for state in ["normal", "hover", "pressed"]:
			b.add_theme_stylebox_override(state, box)
		var tag := UiStyle.label("VAGA %d%s" % [i + 1, "  · ATIVA" if on and n > 1 else ""], UiStyle.bold, 9, UiStyle.GOLD if on else UiStyle.MUTED)
		_place(b, tag, Vector2(14, 8), Vector2(w - 24, 12))
		var nm := UiStyle.label(Traits.name_of(id) if id != "" else "Vazia", UiStyle.bold, 13 if n <= 2 else 11, col.lightened(0.2) if id != "" else UiStyle.MUTED)
		nm.clip_text = true
		_place(b, nm, Vector2(14, 24), Vector2(w - 24, 18))
		var d := UiStyle.label(("%s · %s" % [Traits.rarity_name(Traits.rarity_of(id)), Traits.desc(id)]) if id != "" else "Escolha uma trait da coleção abaixo.", UiStyle.regular, 10 if n <= 2 else 9, UiStyle.TEXT if id != "" else UiStyle.MUTED, true)
		_place(b, d, Vector2(14, 46), Vector2(w - 24, 28))
		b.set_meta("text", "%d|%s" % [i, id])
		b.pressed.connect(set_slot.bind(i))
		_slots_row.add_child(b)
		_slot_buttons.append(b)


func _card(id: String) -> Button:
	var r := Traits.rarity_of(id)
	var col := Traits.rarity_color(r)
	var b := Button.new()
	b.name = "Trait_" + id.replace(":", "_")
	b.custom_minimum_size = CARD
	b.focus_mode = Control.FOCUS_ALL
	var at := Traits.slot_of(_save_data(), _root, id)
	var box := UiStyle.box(UiStyle.PANEL_HI.darkened(0.1).lerp(col, 0.10 if at >= 0 else 0.04), col.darkened(0.25), 1, 0).duplicate() as StyleBoxFlat
	box.border_width_left = 6
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = box.bg_color.lerp(col, 0.12)
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("pressed", box)
	b.add_theme_stylebox_override("hover", hover)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color.WHITE
	ring.set_border_width_all(2)
	b.add_theme_stylebox_override("focus", ring)
	var nm := UiStyle.label(Traits.name_of(id), UiStyle.bold, 11, col.lightened(0.25))
	nm.clip_text = true
	_place(b, nm, Vector2(14, 7), Vector2(CARD.x - 110, 16))
	var rar := UiStyle.label(Traits.rarity_name(r).to_upper(), UiStyle.bold, 9, col)
	rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(b, rar, Vector2(CARD.x - 96, 8), Vector2(86, 14))
	var d := UiStyle.label(Traits.desc(id), UiStyle.regular, 10, UiStyle.TEXT, true)
	_place(b, d, Vector2(14, 26), Vector2(CARD.x - 24, 26))
	if at >= 0:
		var eq := UiStyle.label("EQUIPADA · VAGA %d" % (at + 1), UiStyle.bold, 8, UiStyle.GREEN)
		eq.name = "Equipada"
		eq.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_place(b, eq, Vector2(CARD.x - 150, 50), Vector2(140, 12))
	b.focus_entered.connect(func() -> void:
		_focus_id = id
		_paint_compare())
	b.mouse_entered.connect(func() -> void:
		_focus_id = id
		_paint_compare())
	b.pressed.connect(func() -> void: pick(id))
	return b


## Setas: os cartões navegam na grade; ← na 1ª coluna volta para a lista.
func _link_focus() -> void:
	var row_i := _row_dex.find(_root)
	for k in _card_buttons.size():
		var b := _card_buttons[k]
		if k % 2 == 0 and row_i >= 0:
			b.focus_neighbor_left = b.get_path_to(_rows[row_i])
	if row_i >= 0 and not _card_buttons.is_empty():
		_rows[row_i].focus_neighbor_right = _rows[row_i].get_path_to(_card_buttons[0])
	for i in _rows.size():
		_rows[i].focus_neighbor_top = _rows[i].get_path_to(_rows[posmod(i - 1, _rows.size())])
		_rows[i].focus_neighbor_bottom = _rows[i].get_path_to(_rows[(i + 1) % _rows.size()])


func _paint_compare() -> void:
	var sel := _equipped()
	var cur := sel[_slot] if _slot < sel.size() else ""
	_cmp_now.text = "[b][color=#%s]NA VAGA %d[/color][/b]\n%s" % [UiStyle.MUTED.to_html(false), _slot + 1, _trait_bb(cur)]
	if _focus_id == "" or _focus_id == cur:
		_cmp_pick.text = "[b][color=#%s]ESCOLHIDA[/color][/b]\n%s" % [UiStyle.MUTED.to_html(false), "Passe pelos cartões para comparar." if _focus_id == "" else "É a que está na vaga: Enter tira."]
		return
	var verdict := ""
	if cur != "":
		var dr := Traits.rarity_of(_focus_id) - Traits.rarity_of(cur)
		verdict = "  [color=#%s]%s[/color]" % [(UiStyle.GREEN if dr > 0 else (UiStyle.RED if dr < 0 else UiStyle.MUTED)).to_html(false), "RARIDADE MAIOR" if dr > 0 else ("RARIDADE MENOR" if dr < 0 else "MESMA RARIDADE")]
	_cmp_pick.text = "[b][color=#%s]ESCOLHIDA · ENTER EQUIPA[/color][/b]%s\n%s" % [UiStyle.GOLD.to_html(false), verdict, _trait_bb(_focus_id)]


func _trait_bb(id: String) -> String:
	if id == "":
		return "[color=#%s]Vazia[/color]" % UiStyle.MUTED.to_html(false)
	var col := Traits.rarity_color(Traits.rarity_of(id))
	return "[b][color=#%s]%s[/color][/b] · %s\n%s" % [col.to_html(false), UiStyle.esc(Traits.name_of(id)), Traits.rarity_name(Traits.rarity_of(id)), UiStyle.esc(Traits.desc(id))]
