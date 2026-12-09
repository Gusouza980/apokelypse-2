extends HBoxContainer

## Aba "Itens" do menu de pausa (plano 2026-12-08-itens, B5). Duas colunas no papel:
## - Objetos equipados (HeldBag): um cartão por objeto, com a ficha octogonal na cor da raridade e o ícone, o nome, o
##   selo da raridade, a descrição e, nos que têm recarga ou são de uma vez por run, o estado de agora (pronto, recarga
##   em segundos, gasto). Os espaços livres aparecem vazios (1 + Bolsos de objeto).
## - Bolsa de itens ativos (ActiveBag): os espaços com a tecla, o ícone, o nome e a descrição.
## Só leitura: nenhum botão (as setas vão direto a Continuar e Voltar ao acampamento). Montada a cada abertura da aba.

const HELD_W := 470.0
const ICON_BOX := 44.0
const CARD_H := 64.0


func build(menu: Node) -> void:
	add_theme_constant_override("separation", 24)
	var player: Node = menu.call("player")
	var held: HeldBag = player.get_node_or_null("HeldBag") as HeldBag if player else null
	var actives: ActiveBag = player.get_node_or_null("ActiveBag") as ActiveBag if player else null
	if held == null and actives == null:
		add_child(PauseTabs.body("Sem partida.", 15, PauseTabs.SOFT))
		return
	add_child(_held_column(held))
	var rule := ColorRect.new()
	rule.color = PauseTabs.FAINT
	rule.custom_minimum_size = Vector2(2, 0)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(rule)
	add_child(_active_column(actives))


func items() -> Array[Control]:
	return [] as Array[Control]


## Nomes dos objetos listados, na ordem (para os checks).
func held_names() -> Array[String]:
	var out: Array[String] = []
	for c in find_children("Held_*", "", true, false):
		out.append(str(c.get_meta("item_name", "")))
	return out


# ---------------------------------------------------------------- objetos equipados

func _held_column(bag: HeldBag) -> Control:
	var col := _column()
	col.custom_minimum_size = Vector2(HELD_W, 0)
	var cap := bag.capacity() if bag else 1
	var owned: Array[int] = bag.owned if bag else ([] as Array[int])
	col.add_child(PauseTabs.section("Objetos equipados · %d/%d" % [owned.size(), cap], Color("8a4ad0")))
	for i in cap:
		if i < owned.size():
			col.add_child(_held_card(bag, owned[i]))
		else:
			col.add_child(_empty_card())
	if owned.is_empty():
		col.add_child(PauseTabs.body("Baús e chefes soltam objetos. Cada um vale até o fim da run.", 13, PauseTabs.SOFT))
	else:
		col.add_child(PauseTabs.body("Mais espaços: Bolsos de objeto, na Tenda do Treinador.", 12, PauseTabs.SOFT))
	return col


func _held_card(bag: HeldBag, item: int) -> Control:
	var tint := HeldItems.color_of(item)
	var row := HBoxContainer.new()
	row.name = "Held_%s" % HeldItems.ids[item]
	row.set_meta("item_name", HeldItems.names[item])
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size = Vector2(0, CARD_H)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_token(UiIcons.held_icon(item), tint))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 2)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(top)
	top.add_child(UiStyle.label(HeldItems.names[item].to_upper(), UiStyle.bold, 13, PauseTabs.INK))
	top.add_child(_seal(HeldItems.rarity_names[HeldItems.rarities[item]], tint))
	var state := _state_of(bag, item)
	if state != "":
		top.add_child(UiStyle.label(state, UiStyle.bold, 10, PauseTabs.BAD if state == "GASTO" else PauseTabs.SOFT))
	text.add_child(PauseTabs.body(HeldItems.descs[item], 13, PauseTabs.INK))
	return row


## Estado da recarga: "PRONTO", "RECARGA 12s" ou "GASTO" (só nos objetos que têm).
func _state_of(bag: HeldBag, item: int) -> String:
	var hook := HeldItems.hooks[item]
	if not ["sash", "clay", "balloon", "berry", "feather"].has(hook):
		return ""
	var left := bag.recharge_left(hook)
	if is_inf(left):
		return "GASTO"
	if left > 0.0:
		return "RECARGA %ds" % ceili(left)
	return "PRONTO"


func _empty_card() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.custom_minimum_size = Vector2(0, CARD_H)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_token(null, PauseTabs.WELL_EDGE))
	var l := PauseTabs.body("Espaço livre", 13, PauseTabs.FAINT, false)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	return row


# ---------------------------------------------------------------- bolsa de itens ativos

func _active_column(bag: ActiveBag) -> Control:
	var col := _column()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var slots: Array[int] = bag.slots if bag else ([] as Array[int])
	var used := 0
	for it in slots:
		if it != ActiveItems.NONE:
			used += 1
	col.add_child(PauseTabs.section("Bolsa de itens · %d/%d" % [used, slots.size()], Color("c08a4b")))
	for i in slots.size():
		var it := slots[i]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.custom_minimum_size = Vector2(0, 40)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(row)
		var key := UiStyle.label("%d" % (i + 1), UiStyle.bold, 12, PauseTabs.SOFT)
		key.custom_minimum_size = Vector2(14, 0)
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(key)
		if it == ActiveItems.NONE:
			row.add_child(_square(null, PauseTabs.WELL_EDGE))
			var l := PauseTabs.body("Vazio", 13, PauseTabs.FAINT, false)
			l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(l)
			continue
		var tint := ActiveItems.color_of(it)
		row.add_child(_square(UiIcons.stat_icon(ActiveItems.icons[it]), tint))
		var text := VBoxContainer.new()
		text.add_theme_constant_override("separation", 0)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(text)
		text.add_child(UiStyle.label(ActiveItems.names[it].to_upper(), UiStyle.bold, 12, PauseTabs.INK))
		text.add_child(PauseTabs.body(ActiveItems.descs[it], 12, PauseTabs.SOFT))
	col.add_child(PauseTabs.body("Na partida, as teclas 1 a %d usam cada espaço." % maxi(1, slots.size()), 12, PauseTabs.SOFT))
	return col


# ---------------------------------------------------------------- peças

func _column() -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return col


## Ficha octogonal do objeto (a mesma da HUD), desenhada no papel.
func _token(tex: Texture2D, tint: Color) -> Control:
	var t := HeldToken.new()
	t.tex = tex
	t.tint = tint
	t.custom_minimum_size = Vector2(ICON_BOX, ICON_BOX)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Poço quadrado do item ativo (o da bolsa na HUD).
func _square(tex: Texture2D, tint: Color) -> Control:
	var well := PanelContainer.new()
	well.custom_minimum_size = Vector2(34, 34)
	well.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	well.add_theme_stylebox_override("panel", UiStyle.box(tint.darkened(0.72) if tex else PauseTabs.WELL, tint, 2, 0))
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex:
		var c := CenterContainer.new()
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		well.add_child(c)
		c.add_child(PauseTabs.icon(tex, 24.0))
	return well


func _seal(text: String, tint: Color) -> Label:
	var l := UiStyle.label(" %s " % text.to_upper(), UiStyle.bold, 9, Color("10131c"))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_stylebox_override("normal", UiStyle.box(tint, PauseTabs.INK, 1, 0))
	return l


class HeldToken extends Control:
	var tex: Texture2D
	var tint := Color.WHITE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		_oct(r, PauseTabs.INK)
		_oct(r.grow(-2.0), tint)
		_oct(r.grow(-4.0), tint.darkened(0.72) if tex else PauseTabs.WELL)
		if tex:
			var side := 24.0
			draw_texture_rect(tex, Rect2(((size - Vector2(side, side)) * 0.5).round(), Vector2(side, side)), false)

	func _oct(r: Rect2, col: Color) -> void:
		var c := 4.0
		draw_rect(Rect2(r.position.x + c, r.position.y, r.size.x - c * 2.0, r.size.y), col)
		draw_rect(Rect2(r.position.x, r.position.y + c, r.size.x, r.size.y - c * 2.0), col)
		draw_rect(Rect2(r.position.x + 2.0, r.position.y + 2.0, r.size.x - 4.0, r.size.y - 4.0), col)
