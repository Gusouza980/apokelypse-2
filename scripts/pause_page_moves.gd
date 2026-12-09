extends HBoxContainer

## Aba "Ataques" do menu de pausa (plano 2026-12-03-melhorias-visuais-da-run, item 4): à esquerda os golpes da
## run (emblema do tipo, nome, nível e pontos de nível), separados em Ataques e Potenciadores como na barra
## do HUD; à direita a ficha do golpe em foco, com os números reais do port (MoveSheet.rows e
## MoveSheet.effects, os mesmos da ficha das cartas de nível) e a próxima melhoria.

const BagScript := preload("res://scripts/move_bag.gd")
const LIST_W := 380.0
const PIP := 9.0
## Altura da linha do golpe; com mais de ROOMY golpes (vagas extras: até 5 + 5) a linha fica baixa e a lista rola
## com o foco (plano vagas-e-repertorio, V4).
const ROW_H := 64.0
const ROW_H_LOW := 50.0
const ROOMY := 5
## Raridade do golpe (plano raridade-das-cartas, R4): selo "Lendário ×1,4" ao lado do nome, na cor da raridade e com o
## texto escuro; o Comum em tom de papel.
const RARITY_INK := Color("10131c")

var _menu: Node
var _rows: Array[Control] = []
var _moves: Array[Dictionary] = []
var _book: Dictionary = {}
var _sheet: VBoxContainer
var _row_h := ROW_H


func build(menu: Node) -> void:
	_menu = menu
	add_theme_constant_override("separation", 24)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	if parsed is Dictionary:
		_book = parsed
	var player: Node = menu.call("player")
	var bag: Node = player.get_node_or_null("MoveBag") if player else null
	var attacks: Array[Dictionary] = []
	var buffs: Array[Dictionary] = []
	if bag:
		attacks.assign(bag.get("moves"))
		buffs.assign(bag.get("buffs"))
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(LIST_W, 0)
	left.add_theme_constant_override("separation", 6)
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left)
	left.add_child(PauseTabs.section("Golpes · %d/%d" % [attacks.size(), int(bag.get("max_dmg")) if bag else BagScript.MAX_DMG], Color("c23a4b")))
	_row_h = ROW_H if attacks.size() + buffs.size() <= ROOMY else ROW_H_LOW
	# A lista rola sozinha até o golpe em foco (follow_focus); a barra fica escondida para não sujar o papel.
	var list_scroll := ScrollContainer.new()
	list_scroll.name = "ListaGolpes"
	list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	list_scroll.follow_focus = true
	list_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	left.add_child(list_scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6 if _row_h >= ROW_H else 3)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_scroll.add_child(list)
	_group(list, "Ataques", attacks)
	_group(list, "Potenciadores %d/%d" % [buffs.size(), int(bag.get("max_buf")) if bag else Balance.buff_max_slots], buffs)
	var hint := PauseTabs.body("Setas escolhem o golpe; a ficha mostra os números de agora.", 13, PauseTabs.SOFT)
	left.add_child(hint)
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
	if _moves.is_empty():
		_sheet.add_child(PauseTabs.body("Nenhum golpe ainda.", 15, PauseTabs.SOFT))
	else:
		_paint(_moves[0])


func items() -> Array[Control]:
	return _rows


func on_select(item: Control) -> void:
	var i := _rows.find(item)
	if i >= 0:
		_paint(_moves[i])


# ---------------------------------------------------------------- lista

func _group(parent: VBoxContainer, title: String, moves: Array[Dictionary]) -> void:
	parent.add_child(UiStyle.label(title.to_upper(), UiStyle.bold, 11, PauseTabs.SOFT))
	if moves.is_empty():
		parent.add_child(PauseTabs.body("Vazio", 14, PauseTabs.FAINT))
	for move in moves:
		parent.add_child(_row(move))


func _row(move: Dictionary) -> Control:
	var type_id := str(move.get("type", "normal"))
	var b := PauseTabs.row_button(_row_h)
	b.name = "Golpe_" + str(move.get("id", ""))
	var pad := MarginContainer.new()
	pad.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		pad.add_theme_constant_override("margin_" + side, (8 if _row_h >= ROW_H else 4) if side != "left" else 10)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(pad)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(row)
	var badge := PanelContainer.new()
	badge.add_theme_stylebox_override("panel", UiStyle.box(UiIcons.type_color(type_id).darkened(0.35), PauseTabs.INK, 2, 0))
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(PauseTabs.icon(UiIcons.emblem(type_id, str(move.get("kind", ""))), 40.0 if _row_h >= ROW_H else 32.0))
	row.add_child(badge)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2 if _row_h >= ROW_H else 0)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(UiStyle.label(str(move.get("name", "")).to_upper(), UiStyle.bold, 13, PauseTabs.INK))
	# Segunda linha: o selo da raridade e o tipo · forma (ao lado do nome, nomes longos empurravam o nível para fora).
	var sub := HBoxContainer.new()
	sub.add_theme_constant_override("separation", 6)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.add_child(rarity_chip(int(move.get("tier", 0)), 9))
	sub.add_child(PauseTabs.body("%s · %s" % [MoveText.type_name(type_id), MoveText.kind_name(str(move.get("kind", "")))], 13, PauseTabs.SOFT, false))
	text.add_child(sub)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(right)
	var lvl := int(move.get("lvl", 1))
	var top := int(move.get("max_lvl", 5))
	var tag := "EVO" if bool(move.get("evolved", false)) else "NV %d/%d" % [lvl, top]
	var lv := UiStyle.label(tag, UiStyle.bold, 12, PauseTabs.HEAD)
	lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	right.add_child(lv)
	right.add_child(_pips(lvl, top, UiIcons.type_color(type_id)))
	_rows.append(b)
	_moves.append(move)
	return b


## Selo da raridade no papel da pausa: "Raro ×1,2" com o fundo na cor dela (Comum: fundo de papel e tinta suave).
static func rarity_chip(tier: int, size: int) -> Label:
	var t := clampi(tier, 0, CardRarity.MAX_TIER)
	var color: Color = CardRarity.info(t)["color"]
	var chip := UiStyle.label(" %s " % CardRarity.label(t), UiStyle.bold, size, RARITY_INK if t > 0 else PauseTabs.SOFT)
	chip.name = "Raridade"
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_theme_stylebox_override("normal", UiStyle.box(color if t > 0 else PauseTabs.WELL, PauseTabs.INK if t > 0 else PauseTabs.WELL_EDGE, 1, 0))
	return chip


## Pontos de nível: cheios até o nível do golpe.
func _pips(lvl: int, top: int, tint: Color) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	row.alignment = BoxContainer.ALIGNMENT_END
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for k in top:
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(PIP, PIP)
		dot.color = tint.darkened(0.15) if k < lvl else PauseTabs.WELL_EDGE
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(dot)
	return row


# ---------------------------------------------------------------- ficha

func _paint(move: Dictionary) -> void:
	for child in _sheet.get_children():
		# Sai da árvore na hora: os nós novos têm os mesmos nomes ("RaridadeFicha") e não podem ganhar outro.
		_sheet.remove_child(child)
		child.queue_free()
	var id := str(move.get("id", ""))
	var type_id := str(move.get("type", "normal"))
	var tint := UiIcons.type_color(type_id)
	var player: Node = _menu.call("player")
	var cd_mul := float(player.get("cd_mul")) if player else 1.0
	var dmg_mul := Combat.attack_mul(Combat.cat_of(move), str(move.get("type", "")))
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(PauseTabs.icon(UiIcons.emblem(type_id, str(move.get("kind", ""))), 48.0))
	var names := VBoxContainer.new()
	names.add_theme_constant_override("separation", 2)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(names)
	var title := HBoxContainer.new()
	title.add_theme_constant_override("separation", 10)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.add_child(UiStyle.label(str(move.get("name", id)).to_upper(), UiStyle.bold, 20, PauseTabs.INK))
	title.add_child(rarity_chip(int(move.get("tier", 0)), 12))
	names.add_child(title)
	var cat := str(MoveText.CAT_NAME.get(str(move.get("cat", "")), ""))
	var meta := "%s · %s%s · Nível %d de %d" % [MoveText.type_name(type_id), MoveText.kind_name(str(move.get("kind", ""))),
		(" · " + cat) if cat != "" else "", int(move.get("lvl", 1)), int(move.get("max_lvl", 5))]
	names.add_child(PauseTabs.body(meta, 14, PauseTabs.SOFT, true))
	_sheet.add_child(head)
	var desc := str((_book.get(id, {}) as Dictionary).get("desc", ""))
	if desc != "":
		_sheet.add_child(PauseTabs.body(desc, 15, PauseTabs.INK))
	var tier := int(move.get("tier", 0))
	if tier > 0:
		var rare := PauseTabs.rich(14)
		rare.name = "RaridadeFicha"
		rare.text = "[b]Raridade:[/b] [b][color=#%s]%s[/color][/b] · todos os números base e de melhoria %s" % [
			(CardRarity.info(tier)["color"] as Color).darkened(0.35).to_html(false), str(CardRarity.info(tier)["name"]), CardRarity.mult_text(tier)]
		_sheet.add_child(rare)
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 22)
	cols.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sheet.add_child(cols)
	# Números de agora (MoveSheet.rows sem "atual": só o valor).
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 3)
	table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	table.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(table)
	table.add_child(UiStyle.label("NÚMEROS", UiStyle.bold, 11, PauseTabs.SOFT))
	for r: Dictionary in MoveSheet.rows({}, move, dmg_mul, cd_mul, int(player.get("multi_add")) if player else 0):
		var line := HBoxContainer.new()
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := PauseTabs.body(str(r["label"]), 14, PauseTabs.INK, false)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(l)
		line.add_child(UiStyle.label(str(r["next"]), UiStyle.bold, 13, PauseTabs.INK))
		table.add_child(line)
	# Efeitos e evolução.
	var side := VBoxContainer.new()
	side.add_theme_constant_override("separation", 4)
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cols.add_child(side)
	var fx := MoveSheet.effects(move)
	if not fx.is_empty():
		side.add_child(UiStyle.label("EFEITOS" if str(move.get("kind", "")) == "buff" else "AO ACERTAR", UiStyle.bold, 11, PauseTabs.SOFT))
		var text := PauseTabs.rich(14)
		var lines: PackedStringArray = []
		for f in fx:
			lines.append("• " + PauseTabs.lead(f, tint.darkened(0.35)))
		text.text = "\n".join(lines)
		side.add_child(text)
	var next := MoveSheet.next_of(move)
	var lvl := int(move.get("lvl", 1))
	var ups: Array = move.get("ups", [])
	side.add_child(UiStyle.label("PRÓXIMO NÍVEL", UiStyle.bold, 11, PauseTabs.SOFT))
	if not next.is_empty() and lvl - 1 < ups.size():
		var step := CardRarity.tier_text(str((ups[lvl - 1] as Dictionary).get("text", "")), CardRarity.mult(int(move.get("tier", 0))))
		side.add_child(PauseTabs.body("Nv %d: %s" % [lvl + 1, step], 14, PauseTabs.INK))
	else:
		side.add_child(PauseTabs.body("No nível máximo.", 14, PauseTabs.GOOD))
	if str(move.get("kind", "")) != "buff":
		_evo_block(side, move, player)


## Evolução: o requisito (ou "Evoluído") e o que ela dá ou deu (MoveSheet.evo_text, o texto da carta dourada).
func _evo_block(side: VBoxContainer, move: Dictionary, player: Node) -> void:
	var evolved := bool(move.get("evolved", false))
	var need := "" if evolved else MoveSheet.evo_line(move, player.get("stat_stacks") if player else {})
	if not evolved and need == "":
		return
	var gives := MoveSheet.evo_text(str(move.get("id", "")))
	side.add_child(UiStyle.label("EVOLUÇÃO", UiStyle.bold, 11, PauseTabs.SOFT))
	if evolved:
		side.add_child(PauseTabs.body("Evoluído.", 14, PauseTabs.GOOD))
	else:
		side.add_child(PauseTabs.body(need.left(1).to_upper() + need.substr(1), 14,
			PauseTabs.GOOD if need.begins_with("pronto") else PauseTabs.INK))
	if gives != "":
		var e := PauseTabs.rich(14)
		e.text = PauseTabs.lead(("Ganhou: " if evolved else "Dá: ") + gives, PauseTabs.HEAD)
		side.add_child(e)
