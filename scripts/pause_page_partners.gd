extends HBoxContainer

## Aba "Companheiros" do menu de pausa (plano companheiros-captura, T5). À esquerda, cada companheiro do time numa linha
## (retrato, nome, nível, vínculo, modo atual) com o SELETOR DE MODO logo abaixo: três botões (Agressivo, Defensor,
## Suporte) que as setas percorrem e Enter ou clique escolhem (RunAlly.set_mode), e a descrição do modo em foco.
## À direita, a ficha do companheiro em foco: cabeçalho (retrato, nome, tipos, nível, XP, selo do vínculo, IV),
## atributos com o IV de cada um (AllySheet.of), golpes com os números de agora (MoveSheet, com o fator de ataque e a
## recarga DELE) e as traits com a descrição (AllyRoll.trait_name/trait_desc), na cor da raridade.
## Embaixo dos atributos e traits, as reações do time (plano 2026-12-14-reacoes-implementacao): nome, quem as forma e a
## descrição; as que envolvem o companheiro em foco vêm primeiro e as outras, apagadas.
## Sem companheiros, uma mensagem diz como conseguir um. Cores, ícones e textos dos modos em data/allies.json ("hud").

const LIST_W := 330.0
const PORTRAIT := 40.0
const HEAD_PORTRAIT := 72.0
const MODE_H := 34.0
const PIP := 7.0
const IV_MAX := 31.0

var _menu: Node
var _cfg: Dictionary = {}
var _allies: Array[RunAlly] = []
var _items: Array[Control] = []
var _item_ally := PackedInt32Array() ## companheiro de cada item
var _item_mode := PackedInt32Array() ## modo do botão (-1 = a linha do companheiro)
var _mode_btns: Array = [] ## por companheiro: Array[Button] dos 3 modos
var _mode_tags: Array[Label] = [] ## por companheiro: o modo atual na linha
var _descs: Array[Label] = [] ## por companheiro: descrição do modo em foco
var _sheet: VBoxContainer
var _shown := -1


func build(menu: Node) -> void:
	_menu = menu
	_cfg = AllyRoll.data().get("hud", {})
	add_theme_constant_override("separation", 24)
	var world := get_tree().get_first_node_in_group("world") if is_inside_tree() else null
	var team := world.get_node_or_null("AllyTeam") as AllyTeam if world else null
	if team != null:
		_allies.assign(team.allies)
	if _allies.is_empty():
		_build_empty()
		return
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(LIST_W, 0)
	left.add_theme_constant_override("separation", 6)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	left.add_child(PauseTabs.section("Time · %d/%d" % [_allies.size(), AllyTeam.max_allies()], Color("2f7a3c")))
	for i in _allies.size():
		_ally_block(left, i)
	left.add_child(PauseTabs.body("↑↓ escolhem · Enter troca o modo · na partida, %s." % _keys_hint(), 12, PauseTabs.SOFT))
	var rule := ColorRect.new()
	rule.color = PauseTabs.FAINT
	rule.custom_minimum_size = Vector2(2, 0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(scroll)
	_sheet = VBoxContainer.new()
	_sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sheet.add_theme_constant_override("separation", 6)
	_sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(_sheet)
	_paint(0)


func items() -> Array[Control]:
	return _items


func on_select(item: Control) -> void:
	var k := _items.find(item)
	if k < 0:
		return
	var i := _item_ally[k]
	if i != _shown:
		_paint(i)
	_describe(i, _item_mode[k] if _item_mode[k] >= 0 else int(_allies[i].mode))


## Escolhe o modo `mode` do companheiro `i` (botão, Enter, clique; também para os checks).
func choose_mode(i: int, mode: int) -> void:
	if i < 0 or i >= _allies.size() or not is_instance_valid(_allies[i]):
		return
	_allies[i].set_mode(mode)
	_style_modes(i)
	_mode_tags[i].text = _allies[i].mode_name().to_upper()
	_mode_tags[i].add_theme_color_override("font_color", _paper_tint(int(_allies[i].mode)).darkened(0.35))
	_describe(i, mode)


## Companheiro da ficha à mostra (para os checks).
func shown_index() -> int:
	return _shown


# ---------------------------------------------------------------- sem companheiros

func _build_empty() -> void:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.custom_minimum_size = Vector2(520, 0)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(col)
	var ball := PauseTabs.icon(UiIcons.stat_icon("ball"), 48.0)
	ball.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(ball)
	var title := UiStyle.label("NENHUM COMPANHEIRO AINDA", UiStyle.bold, 18, PauseTabs.INK)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var msg := PauseTabs.body("Capture um Pokémon atordoado para ter um companheiro.", 16, PauseTabs.INK)
	msg.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(msg)
	var how := PauseTabs.body("Às vezes um selvagem derrotado fica tonto, com estrelas sobre a cabeça. Chegue perto e aperte C para lançar a Pokébola. Ele luta ao seu lado, sobe de nível e evolui; até 2 por run.", 13, PauseTabs.SOFT)
	how.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(how)


# ---------------------------------------------------------------- lista e seletor de modo

func _ally_block(parent: VBoxContainer, i: int) -> void:
	var a := _allies[i]
	var bond_col := _bond_color(a.bond)
	var b := PauseTabs.row_button(56.0)
	b.name = "Companheiro_%d" % (i + 1)
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, 6 if side != "left" else 8)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	row.add_child(_portrait_box(a.dex, PORTRAIT, bond_col))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 1)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(UiStyle.label("%d · %s" % [i + 1, str(Stats.mon_of(a.dex).get("name", "")).to_upper()], UiStyle.bold, 14, PauseTabs.INK))
	text.add_child(PauseTabs.body("Nível %d · Vínculo %s" % [a.level, AllySheet.bond_name(a.bond)], 12, PauseTabs.SOFT, false))
	var tag := UiStyle.label(a.mode_name().to_upper(), UiStyle.bold, 12, _paper_tint(int(a.mode)).darkened(0.35))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	_mode_tags.append(tag)
	parent.add_child(b)
	_add_item(b, i, -1)
	# Seletor: os três modos lado a lado.
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	modes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(modes)
	var btns: Array[Button] = []
	for m in RunAlly.MODE_NAMES.size():
		var mb := _mode_button(m)
		mb.name = "Modo_%d_%d" % [i + 1, m]
		mb.pressed.connect(choose_mode.bind(i, m))
		modes.add_child(mb)
		btns.append(mb)
		_add_item(mb, i, m)
	_mode_btns.append(btns)
	var desc := PauseTabs.body("", 12, PauseTabs.INK)
	desc.custom_minimum_size = Vector2(0, 34)
	parent.add_child(desc)
	_descs.append(desc)
	_style_modes(i)
	_describe(i, int(a.mode))


func _add_item(c: Control, ally: int, mode: int) -> void:
	_items.append(c)
	_item_ally.append(ally)
	_item_mode.append(mode)


func _mode_button(m: int) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.custom_minimum_size = Vector2(0, MODE_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.text = RunAlly.MODE_NAMES[m].to_upper()
	b.icon = UiIcons.stat_icon(_mode_icon_name(m))
	b.expand_icon = false
	b.add_theme_constant_override("icon_max_width", 24)
	b.add_theme_constant_override("h_separation", 4)
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", 11)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	return b


## Pinta os três botões do companheiro `i`: o modo atual cheio na cor dele; o foco ganha a borda de tinta.
func _style_modes(i: int) -> void:
	var current := int(_allies[i].mode)
	var btns: Array = _mode_btns[i]
	for m in btns.size():
		var b: Button = btns[m]
		var on := m == current
		var tint := _paper_tint(m)
		var fill := tint.lerp(PaperCard.PAPER, 0.35) if on else PauseTabs.WELL
		var calm := UiStyle.box(fill, tint.darkened(0.45) if on else PauseTabs.WELL_EDGE, 2, 0).duplicate() as StyleBoxFlat
		calm.content_margin_left = 6
		calm.content_margin_right = 6
		var hot := calm.duplicate() as StyleBoxFlat
		hot.border_color = PauseTabs.INK
		hot.set_border_width_all(3)
		for st: String in ["normal", "pressed"]:
			b.add_theme_stylebox_override(st, calm)
		for st: String in ["hover", "focus", "hover_pressed"]:
			b.add_theme_stylebox_override(st, hot)
		var ink := PauseTabs.INK if on else PauseTabs.SOFT
		for which: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			b.add_theme_color_override(which, ink if which == "font_color" else PauseTabs.INK)
		b.modulate = Color.WHITE
		b.self_modulate = Color.WHITE if on else Color(1, 1, 1, 0.92)
		b.tooltip_text = _mode_desc(m)


## Descrição do modo `mode` sob o seletor do companheiro `i` ("atual" quando é o modo dele).
func _describe(i: int, mode: int) -> void:
	var now := mode == int(_allies[i].mode)
	_descs[i].text = "%s%s: %s" % [RunAlly.MODE_NAMES[mode], " (atual)" if now else "", _mode_desc(mode)]


# ---------------------------------------------------------------- ficha

func _paint(i: int) -> void:
	_shown = i
	for child in _sheet.get_children():
		_sheet.remove_child(child)
		child.queue_free()
	var a := _allies[i]
	var sheet := AllySheet.of(a)
	var bond_col := _bond_color(a.bond)
	_sheet.add_child(_head(a, sheet, bond_col))
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(cols)
	var col_a := _column(0.85)
	cols.add_child(col_a)
	col_a.add_child(PauseTabs.section("Atributos e IV", Color("c23a4b")))
	_stats(col_a, sheet)
	col_a.add_child(_gap(4))
	col_a.add_child(PauseTabs.section("Traits · %d · valem para você" % (sheet["traits"] as Array).size(), Color("8a4ab8")))
	_traits(col_a, sheet["traits"])
	col_a.add_child(_gap(4))
	_reactions(col_a, i)
	var col_b := _column(1.15)
	cols.add_child(col_b)
	col_b.add_child(PauseTabs.section("Ataques", Color("c23a4b")))
	_moves(col_b, a, sheet["attacks"])
	col_b.add_child(PauseTabs.section("Potenciadores", Color("3a7ac2")))
	_moves(col_b, a, sheet["buffs"])


func _head(a: RunAlly, sheet: Dictionary, bond_col: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_portrait_box(a.dex, HEAD_PORTRAIT, bond_col))
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(info)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top)
	top.add_child(UiStyle.label(str(sheet["name"]).to_upper(), UiStyle.bold, 20, PauseTabs.INK))
	for t in (sheet["types"] as Array):
		var tc := UiIcons.type_color(str(t))
		top.add_child(_chip(MoveText.type_name(str(t)).to_upper(), tc.darkened(0.2), Color.WHITE, tc.darkened(0.55)))
	top.add_child(_chip("VÍNCULO " + str(sheet["bond_name"]).to_upper(), bond_col, PauseTabs.INK))
	var iv_pct := int(sheet["iv_pct"])
	var iv := UiStyle.label("IV %d%%" % iv_pct, UiStyle.bold, 13, _iv_color(float(iv_pct) * IV_MAX / 100.0))
	iv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(iv)
	var lv := HBoxContainer.new()
	lv.add_theme_constant_override("separation", 10)
	lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(lv)
	var lvl := UiStyle.label("NÍVEL %d" % a.level, UiStyle.bold, 14, PauseTabs.HEAD)
	lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lv.add_child(lvl)
	var bar_box := VBoxContainer.new()
	bar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar_box.add_theme_constant_override("separation", 0)
	bar_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lv.add_child(bar_box)
	bar_box.add_child(PauseTabs.bar(a.xp_fraction(), Color("4f8fd6"), 10.0))
	var xp := PauseTabs.body("%d / %d XP" % [floori(a.xp), a.xp_next], 12, PauseTabs.SOFT, false)
	lv.add_child(xp)
	var evo := a.evolution_row()
	var nxt: Array = evo.get("next", [])
	var line := "Nº %03d · " % a.dex
	if not nxt.is_empty() and int(evo.get("at", 0)) > 0:
		line += "evolui para %s no nível %d" % [str(Stats.mon_of(int(nxt[0])).get("name", "")), int(evo.get("at", 0))]
	else:
		line += "forma final"
	info.add_child(PauseTabs.body(line + " · seus potenciadores valem para quem estiver a até 200 px dele.", 12, PauseTabs.SOFT))
	return row


func _stats(col: VBoxContainer, sheet: Dictionary) -> void:
	var stats: Dictionary = sheet["stats"]
	var iv: PackedInt32Array = sheet["iv"]
	for k in AllySheet.STAT_KEYS.size():
		var key := AllySheet.STAT_KEYS[k]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		var name_lbl := PauseTabs.body(AllySheet.STAT_NAMES[k], 12, PauseTabs.INK, false)
		name_lbl.custom_minimum_size = Vector2(92, 0)
		row.add_child(name_lbl)
		var value := float(stats[key])
		var v := UiStyle.label(("×%.2f" % value).replace(".", ",") if key == "pa" or key == "sa" else str(roundi(value)), UiStyle.bold, 13, PauseTabs.INK)
		v.custom_minimum_size = Vector2(50, 0)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(v)
		var n := iv[k] if k < iv.size() else 0
		row.add_child(PauseTabs.bar(float(n) / IV_MAX, _iv_color(float(n)), 10.0))
		var ivn := UiStyle.label("%d" % n, UiStyle.bold, 11, PauseTabs.SOFT)
		ivn.custom_minimum_size = Vector2(18, 0)
		ivn.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(ivn)


func _traits(col: VBoxContainer, traits: Array) -> void:
	if traits.is_empty():
		col.add_child(PauseTabs.body("Nenhuma.", 13, PauseTabs.FAINT, false))
		return
	var names: Array = AllyRoll.data()["trait_rarity"]["names"]
	for t: AllyTrait in traits:
		var tint := _trait_color(t.rarity)
		var chip := PanelContainer.new()
		var style := UiStyle.box(tint.lerp(PaperCard.PAPER, 0.62), tint.darkened(0.35), 2, 0).duplicate() as StyleBoxFlat
		style.border_width_left = 6
		style.border_color = tint.darkened(0.25)
		style.content_margin_left = 8
		style.content_margin_right = 6
		style.content_margin_top = 1
		style.content_margin_bottom = 1
		chip.add_theme_stylebox_override("panel", style)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.tooltip_text = AllyRoll.trait_desc(t)
		col.add_child(chip)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", -2)
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(v)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(top)
		var n := UiStyle.label(AllyRoll.trait_name(t).to_upper(), UiStyle.bold, 10, PauseTabs.INK)
		n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		n.clip_text = true
		n.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		n.custom_minimum_size = Vector2(20, 0)
		top.add_child(n)
		top.add_child(UiStyle.label(str(names[clampi(t.rarity, 0, names.size() - 1)]).to_upper(), UiStyle.bold, 9, tint.darkened(0.55)))
		v.add_child(_line(AllyRoll.trait_desc(t), PauseTabs.INK.lightened(0.15)))


## Golpes do companheiro: emblema, nome, nível em pontos e os números de agora (MoveSheet.rows com o fator de ataque e a
## recarga dele), mais o primeiro efeito.
func _moves(col: VBoxContainer, a: RunAlly, moves: Array) -> void:
	if moves.is_empty():
		col.add_child(PauseTabs.body("Nenhum.", 13, PauseTabs.FAINT, false))
		return
	for item in moves:
		var move: Dictionary = item
		var type_id := str(move.get("type", "normal"))
		var tint := UiIcons.type_color(type_id)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		var badge := PanelContainer.new()
		badge.add_theme_stylebox_override("panel", UiStyle.box(tint.darkened(0.35), PauseTabs.INK, 2, 0))
		badge.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_child(PauseTabs.icon(UiIcons.emblem(type_id, str(move.get("kind", ""))), 32.0))
		row.add_child(badge)
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 1)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text)
		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_child(top)
		var name_lbl := UiStyle.label(str(move.get("name", "")).to_upper(), UiStyle.bold, 13, PauseTabs.INK)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(name_lbl)
		var lvl := int(move.get("lvl", 1))
		var cap := int(move.get("max_lvl", 5))
		var lv := UiStyle.label("EVO" if bool(move.get("evolved", false)) else "NV %d/%d" % [lvl, cap], UiStyle.bold, 11, PauseTabs.HEAD)
		lv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(lv)
		top.add_child(_pips(lvl, cap, tint))
		var dmg_mul := a.attack_factor(Combat.cat_of(move), type_id)
		var scaled := absf(dmg_mul - 1.0) > 0.005
		var parts: PackedStringArray = []
		for r: Dictionary in MoveSheet.rows({}, move, dmg_mul, a.cd_mul, a.multi_add):
			var label := str(r["label"])
			if scaled and label == "Dano base":
				continue # o "Dano com seu ataque" (renomeado abaixo) já traz o dano dele
			if label == "Dano com seu ataque":
				label = "Dano"
			parts.append("%s %s" % [label, str(r["next"])])
			if parts.size() >= 3:
				break
		text.add_child(_line(" · ".join(parts), PauseTabs.SOFT))
		var fx := MoveSheet.effects(move)
		if not fx.is_empty():
			text.add_child(_line(fx[0], tint.darkened(0.45)))


# ---------------------------------------------------------------- peças

## Linha única que corta com reticências (a ficha completa do golpe fica na dica do mouse).
func _line(text: String, color: Color) -> Label:
	var l := PauseTabs.body(text, 12, color, false)
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.custom_minimum_size = Vector2(20, 0)
	l.tooltip_text = text
	l.mouse_filter = Control.MOUSE_FILTER_PASS
	return l


func _portrait_box(dex: int, side: float, tint: Color) -> Control:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", UiStyle.box(tint.darkened(0.7), PauseTabs.INK, 2, 0))
	frame.custom_minimum_size = Vector2(side, side)
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tex := HudKit.idle_portrait(dex)
	if tex:
		var pic := TextureRect.new()
		pic.texture = tex
		pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		var k := clampf(floorf((side - 8.0) / maxf(tex.get_size().x, tex.get_size().y)), 1.0, 3.0)
		pic.custom_minimum_size = tex.get_size() * k
		pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(pic)
	return frame


func _pips(lvl: int, top: int, tint: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in top:
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(PIP, PIP)
		dot.color = tint.darkened(0.15) if k < lvl else PauseTabs.WELL_EDGE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
	return row


func _chip(text: String, fill: Color, ink: Color, edge: Color = PauseTabs.INK) -> Control:
	var box := PanelContainer.new()
	var style := UiStyle.box(fill, edge, 2, 0).duplicate() as StyleBoxFlat
	style.content_margin_left = 6
	style.content_margin_right = 6
	style.content_margin_top = 1
	style.content_margin_bottom = 1
	box.add_theme_stylebox_override("panel", style)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(UiStyle.label(text, UiStyle.bold, 11, ink))
	return box


## Reações do time: as do companheiro `i` (com quem ele as forma) e, apagadas, as que não passam por ele.
func _reactions(col: VBoxContainer, i: int) -> void:
	var members: Array = [AllySheet.player_attack_types(get_tree())]
	var names: Array = ["Você"]
	for a in _allies:
		members.append(AllySheet.attack_types(a.bag.get("moves") as Array))
		names.append(str(Stats.mon_of(a.dex).get("name", "")))
	var rows := AllySheet.team_reaction_rows(members, names)
	col.add_child(PauseTabs.section("Reações do time · %d" % rows.size(), Color("2f8a9a")))
	if rows.is_empty():
		col.add_child(PauseTabs.body("Nenhuma: os golpes de ataque do time são todos da mesma família.", 12, PauseTabs.FAINT))
		return
	var mine := str(names[i + 1])
	for pass_mine: bool in [true, false]:
		for row: Dictionary in rows:
			var who := str(row["who"])
			if who.contains(mine) != pass_mine:
				continue
			col.add_child(_reaction_row(row["r"] as Dictionary, who, pass_mine))


func _reaction_row(r: Dictionary, who: String, lit: bool) -> Control:
	var tint := Color(str(r.get("color", "#ffffff")))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.modulate = Color.WHITE if lit else Color(1, 1, 1, 0.55)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var gem := ColorRect.new()
	gem.color = tint.darkened(0.2)
	gem.custom_minimum_size = Vector2(8, 8)
	gem.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(gem)
	top.add_child(UiStyle.label(str(r["name"]).to_upper(), UiStyle.bold, 12, tint.darkened(0.55)))
	var pair := PauseTabs.body(who, 11, PauseTabs.SOFT, false)
	pair.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(pair)
	box.add_child(PauseTabs.body(str(r["desc"]), 12, PauseTabs.INK))
	return box


func _column(ratio: float) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_stretch_ratio = ratio
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return col


func _gap(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _keys_hint() -> String:
	var keys: Array = _cfg.get("mode_keys", [])
	var parts: PackedStringArray = []
	for i in mini(keys.size(), _allies.size()):
		parts.append("%s troca o do %dº" % [str(keys[i]), i + 1])
	return ", ".join(parts)


func _mode_desc(m: int) -> String:
	var list: Array = _cfg.get("mode_desc", [])
	return str(list[m]) if m < list.size() else ""


func _mode_icon_name(m: int) -> String:
	var list: Array = _cfg.get("mode_icons", [])
	return str(list[m]) if m < list.size() else "heart"


## Cor do modo para o papel: a da HUD, um pouco mais escura para ler sobre o claro.
func _paper_tint(m: int) -> Color:
	var list: Array = _cfg.get("mode_colors", [])
	return Color(str(list[m])).darkened(0.1) if m < list.size() else PauseTabs.HEAD


func _bond_color(bond: int) -> Color:
	var list: Array = _cfg.get("bond_colors", [])
	return Color(str(list[clampi(bond, 0, list.size() - 1)])) if not list.is_empty() else Color.WHITE


func _trait_color(rarity: int) -> Color:
	var list: Array = _cfg.get("trait_colors", [])
	return Color(str(list[clampi(rarity, 0, list.size() - 1)])) if not list.is_empty() else Color.WHITE


## Cor do IV pela nota (0–31): vermelho de papel → laranja → verde (a mesma régua da tela de comparação).
func _iv_color(v: float) -> Color:
	var f := clampf(v / IV_MAX, 0.0, 1.0)
	if f < 0.5:
		return PauseTabs.BAD.lerp(PauseTabs.HEAD, f * 2.0)
	return PauseTabs.HEAD.lerp(PauseTabs.GOOD, (f - 0.5) * 2.0)
