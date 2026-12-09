extends CanvasLayer

## Telas dos itens ativos (plano 2026-12-08-itens, A4), no estilo da subida de nível (UiStyle, paleta do bosque):
## - TROCA: a bolsa está cheia e chegou um item (ActiveBag.swap_requested). Mostra o item novo (ícone, nome, raridade e
##   descrição) e os espaços atuais; escolher um espaço chama `swap_pick(espaço)`, "Descartar o novo" chama `swap_pick(-1)`.
## - DOCE RARO: ActiveBag.candy_requested. Lista os golpes e potenciadores que ainda sobem (nome, tipo, nível e a raridade
##   de agora → a próxima, CardRarity.label); escolher chama `candy_pick(espaço, id)`; cancelar não gasta o doce.
## As duas pausam o jogo como a subida de nível: RunDirector.state = "item" e a árvore pausada, então o Esc do menu de
## pausa (que só age em "playing"/"paused") não briga com o Esc daqui. Se o pedido chega com outra tela aberta (subida
## de nível no mesmo quadro), ele espera a run voltar a "playing". Teclado (1..N, setas, Enter, Esc), mouse e controle
## (ações ui_*: direcional, A confirma, B cancela). Nos primeiros GUARD s nenhuma escolha vale: a troca abre no meio do
## combate, com o jogador apertando teclas (como o GUARD da subida de nível).
## - OBJETO (plano 2026-12-08-itens, B5): os espaços de objeto equipável estão cheios e chegou outro
##   (HeldBag.swap_requested). Mesma tela da troca, com o objeto novo (ícone, nome, raridade, descrição) e os equipados,
##   cada um com a descrição; escolher um chama `HeldBag.swap_pick(espaço)`, "Descartar o novo" chama `swap_pick(-1)`.
##   A HUD dos objetos (hud_held.gd) liga a bolsa com `bind_held`. Pedido de objeto e de item ao mesmo tempo: um espera o
##   outro fechar.
## Montada em código uma vez; o miolo de cada tela é refeito a cada abertura (raro, com o jogo parado).

enum { NONE, SWAP, CANDY, HELD }

const LAYER := 21 ## acima da subida de nível (20), abaixo do fim de run (30) e da pausa (55)
const STATE := "item"
const GUARD := 0.3
const PANEL_W := 760.0
const SLOT_SIZE := Vector2(112, 134)
const ROW_SIZE := Vector2(660, 50)
const LIST_MAX_H := 360.0
const IN_TIME := 0.14
const MAX_KEYS := 9
const HELD_SIZE := Vector2(164, 182) ## espaço de objeto na troca: leva a descrição

var mode := NONE
var _bag: ActiveBag
var _item := ActiveItems.NONE ## TROCA: o item que chegou
var _candy_slot := -1
var _ids: Array[String] = []
var _wait := NONE ## pedido à espera da run voltar a "playing"
var _wait_item := ActiveItems.NONE
var _wait_slot := -1
var _wait_ids: Array[String] = []
var _focus := 0
var _opened_ms := 0
var _held := false ## esta tela pausou a árvore (e deve soltá-la)
var _held_bag: HeldBag
var _held_wait := HeldItems.NONE ## objeto à espera da run voltar a "playing"

var _root: Control
var _panel: PanelContainer
var _kicker: Label
var _title: Label
var _hint: Label
var _body: VBoxContainer ## miolo refeito a cada abertura
var _options: Array[Button] = []
var _option_tint: Array[Color] = []
var _foot: Button
var _scroll: ScrollContainer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = LAYER
	visible = false
	_build()
	set_process(false)


## Liga a tela à bolsa da run (a HUD chama uma vez, ao achar a bolsa).
func bind(bag: ActiveBag) -> void:
	if bag == _bag:
		return
	_bag = bag
	bag.swap_requested.connect(_on_swap)
	bag.candy_requested.connect(_on_candy)
	bag.changed.connect(_on_bag_changed)


## Liga a tela aos objetos equipáveis da run (hud_held.gd chama uma vez, ao achar a bolsa).
func bind_held(bag: HeldBag) -> void:
	if bag == _held_bag:
		return
	_held_bag = bag
	bag.swap_requested.connect(_on_held_swap)
	bag.changed.connect(_on_held_changed)
	# O pedido pode ter chegado antes de a HUD ligar a tela (o mesmo quadro em que a bolsa nasceu).
	if bag.pending() != HeldItems.NONE and mode != HELD:
		_on_held_swap(bag.pending())


func is_open() -> bool:
	return mode != NONE


## Opções à vista (para os checks): nomes dos espaços na troca, ids na escolha do Doce Raro.
func option_count() -> int:
	return _options.size()


func title_text() -> String:
	return _title.text


# ---------------------------------------------------------------- pedidos

func _on_swap(item: int) -> void:
	if mode == SWAP:
		# Dois itens no mesmo quadro com a bolsa cheia: a bolsa guarda só o último pedido; a tela mostra esse.
		_item = item
		_fill_swap()
		return
	_wait = SWAP
	_wait_item = item
	_try_open()


func _on_held_swap(item: int) -> void:
	if mode == HELD:
		_item = item
		_fill_held()
		return
	_held_wait = item
	_try_open()


## Resolvido por fora (outro código chamou HeldBag.swap_pick): fecha e solta o jogo.
func _on_held_changed() -> void:
	if mode == HELD and _held_bag.pending() == HeldItems.NONE:
		_close()


func _on_candy(slot: int, move_ids: Array[String]) -> void:
	if mode != NONE:
		return
	_wait = CANDY
	_wait_slot = slot
	_wait_ids = move_ids.duplicate()
	_try_open()


## O pedido foi resolvido por fora da tela (outro código chamou swap_pick/candy_pick): fecha e solta o jogo.
func _on_bag_changed() -> void:
	if mode == SWAP and int(_bag.get("_pending_swap")) == ActiveItems.NONE:
		_close()
	elif mode == CANDY and (_candy_slot >= _bag.slots.size() or _bag.slots[_candy_slot] != ActiveItems.index_of("rarecandy")):
		_close()


func _run() -> Node:
	return get_tree().get_first_node_in_group("run")


func _try_open() -> void:
	var run := _run()
	if run != null and (str(run.get("state")) != "playing" or get_tree().paused):
		set_process(true)
		return
	if mode != NONE:
		set_process(true)
		return
	set_process(false)
	var what := _wait
	_wait = NONE
	if what == NONE:
		if _held_wait == HeldItems.NONE:
			return
		what = HELD
	if run != null:
		run.set("state", STATE)
	get_tree().paused = true
	_held = true
	if what == SWAP:
		_open_swap(_wait_item)
	elif what == CANDY:
		_open_candy(_wait_slot, _wait_ids)
	else:
		var item := _held_wait
		_held_wait = HeldItems.NONE
		_open_held(item)


func _process(_delta: float) -> void:
	if _wait != NONE or _held_wait != HeldItems.NONE:
		_try_open()
	else:
		set_process(false)


# ---------------------------------------------------------------- montagem

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = UiStyle.DIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(PANEL_W, 0)
	_panel.add_theme_stylebox_override("panel", _pad(UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 3, 0), 22, 18))
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(col)
	_kicker = UiStyle.label("", UiStyle.bold, 12, UiStyle.GREEN)
	_kicker.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_kicker)
	_title = UiStyle.label("", UiStyle.bold, 28, UiStyle.GOLD)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_color_override("font_outline_color", UiStyle.SHADE)
	_title.add_theme_constant_override("outline_size", 8)
	col.add_child(_title)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 10)
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_body)
	_hint = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED, true)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_hint)
	_foot = _button(Vector2(0, 34))
	_foot.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var foot_text := UiStyle.label("", UiStyle.bold, 12, UiStyle.TEXT)
	foot_text.name = "Text"
	foot_text.position = Vector2(14, 9)
	_foot.add_child(foot_text)
	_foot.pressed.connect(_on_foot)
	_foot.mouse_entered.connect(_hover_foot)
	col.add_child(_foot)


func _pad(box: StyleBoxFlat, h: int, v: int) -> StyleBoxFlat:
	var b := box.duplicate() as StyleBoxFlat
	b.content_margin_left = h
	b.content_margin_right = h
	b.content_margin_top = v
	b.content_margin_bottom = v
	return b


func _button(min_size: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


func _set_foot(text: String) -> void:
	var l := _foot.get_node("Text") as Label
	l.text = text
	_foot.custom_minimum_size.x = HudKit.text_width(UiStyle.bold, text, 12) + 28.0


func _clear_body() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	_options.clear()
	_option_tint.clear()
	_scroll = null


# ---------------------------------------------------------------- TROCA

func _open_swap(item: int) -> void:
	mode = SWAP
	_item = item
	_kicker.text = "BOLSA CHEIA"
	_kicker.add_theme_color_override("font_color", UiStyle.GOLD)
	_title.text = "Trocar por qual item?"
	_hint.text = "O item do espaço escolhido sai da bolsa. Esc descarta o item novo."
	_set_foot("Descartar o novo  [Esc]")
	_fill_swap()
	_show()


func _fill_swap() -> void:
	_clear_body()
	_body.add_child(_new_card(_item))
	var head := UiStyle.label("SEUS ESPAÇOS", UiStyle.bold, 11, UiStyle.MUTED)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(head)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(row)
	var slots: Array[int] = _bag.slots if _bag else ([] as Array[int])
	for i in slots.size():
		row.add_child(_slot_card(i, slots[i]))
	_focus = 0
	_paint_focus()


## Catálogo da tela aberta: o dos objetos (HELD) ou o dos itens ativos.
func _color_of(item: int) -> Color:
	if item < 0:
		return UiStyle.EDGE
	return HeldItems.color_of(item) if mode == HELD else ActiveItems.color_of(item)


func _name_of(item: int) -> String:
	return HeldItems.names[item] if mode == HELD else ActiveItems.names[item]


func _rarity_of(item: int) -> String:
	return HeldItems.rarity_names[HeldItems.rarities[item]] if mode == HELD else ActiveItems.rarity_names[ActiveItems.rarities[item]]


func _desc_of(item: int) -> String:
	return HeldItems.descs[item] if mode == HELD else ActiveItems.descs[item]


## O item novo: ícone grande numa moldura da raridade, NOVO, nome, raridade e descrição.
func _new_card(item: int) -> Control:
	var col := _color_of(item)
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _pad(UiStyle.box(UiStyle.PANEL_HI, col, 3, 0), 14, 12))
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	row.add_child(_icon_box(item, 48, 64))
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 4)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text.add_child(top)
	top.add_child(_chip("NOVO", UiStyle.GREEN.darkened(0.45), UiStyle.TEXT, 10))
	if mode == HELD:
		top.add_child(_chip("OBJETO", UiStyle.PANEL_HI, UiStyle.MUTED, 10))
	top.add_child(_chip(_rarity_of(item), col, Color("10131c"), 10))
	var name_l := UiStyle.label(_name_of(item).to_upper(), UiStyle.bold, 20, col.lightened(0.35))
	name_l.name = "NewName"
	text.add_child(name_l)
	var desc := UiStyle.label(_desc_of(item), UiStyle.regular, 12, UiStyle.TEXT, true)
	desc.custom_minimum_size = Vector2(560, 0)
	text.add_child(desc)
	return card


## Espaço da bolsa na troca: tecla, ícone, nome e raridade (vazio não acontece aqui: a bolsa está cheia).
func _slot_card(i: int, item: int) -> Button:
	var b := _button(SLOT_SIZE)
	b.name = "Slot%d" % (i + 1)
	var col := ActiveItems.color_of(item) if item != ActiveItems.NONE else UiStyle.EDGE
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 8
	box.offset_bottom = -8
	box.offset_left = 6
	box.offset_right = -6
	box.add_theme_constant_override("separation", 4)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var key := UiStyle.label("[%d]" % (i + 1), UiStyle.bold, 11, UiStyle.GOLD)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(key)
	var icon_holder := CenterContainer.new()
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon_holder)
	icon_holder.add_child(_icon_box(item, 36, 44))
	var nm := UiStyle.label(ActiveItems.names[item] if item != ActiveItems.NONE else "Vazio", UiStyle.bold, 10, UiStyle.TEXT, true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.custom_minimum_size = Vector2(SLOT_SIZE.x - 12.0, 0)
	box.add_child(nm)
	if item != ActiveItems.NONE:
		var rar := UiStyle.label(ActiveItems.rarity_names[ActiveItems.rarities[item]], UiStyle.regular, 10, col.lightened(0.3))
		rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(rar)
	var idx := _options.size()
	b.pressed.connect(_pick.bind(idx))
	b.mouse_entered.connect(_hover.bind(idx))
	_options.append(b)
	_option_tint.append(col)
	return b


## Ícone de item (12 × 12 em `side` px) num poço `frame` px escurecido na cor da raridade (do objeto, na tela OBJETO).
func _icon_box(item: int, side: int, frame: int) -> Control:
	var col := _color_of(item)
	var well := PanelContainer.new()
	well.custom_minimum_size = Vector2(frame, frame)
	well.add_theme_stylebox_override("panel", UiStyle.box(col.darkened(0.72), col, 2, 0))
	well.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if item == ActiveItems.NONE:
		return well
	var c := CenterContainer.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	well.add_child(c)
	var tex := TextureRect.new()
	tex.texture = UiIcons.held_icon(item) if mode == HELD else UiIcons.stat_icon(ActiveItems.icons[item])
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	tex.custom_minimum_size = Vector2(side, side)
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(tex)
	return well


func _chip(text: String, fill: Color, ink: Color, font_size: int) -> Label:
	var l := UiStyle.label(" %s " % text, UiStyle.bold, font_size, ink)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	l.add_theme_stylebox_override("normal", UiStyle.box(fill, Color("10131c"), 1, 0))
	return l


# ---------------------------------------------------------------- OBJETO

func _open_held(item: int) -> void:
	mode = HELD
	_item = item
	_kicker.text = "ESPAÇOS DE OBJETO CHEIOS"
	_kicker.add_theme_color_override("font_color", HeldItems.color_of(item).lightened(0.3))
	_title.text = "Manter ou trocar?"
	_hint.text = "O objeto escolhido sai e o novo fica no lugar dele até o fim da run. Esc descarta o novo."
	_set_foot("Manter os meus e descartar o novo  [Esc]")
	_fill_held()
	_show()


func _fill_held() -> void:
	_clear_body()
	_body.add_child(_new_card(_item))
	var owned: Array[int] = _held_bag.owned if _held_bag else ([] as Array[int])
	var head := UiStyle.label("EQUIPADOS · %d/%d" % [owned.size(), _held_bag.capacity() if _held_bag else 0], UiStyle.bold, 11, UiStyle.MUTED)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_body.add_child(head)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(row)
	for i in owned.size():
		row.add_child(_held_card(i, owned[i]))
	_focus = 0
	_paint_focus()


## Objeto equipado na troca: tecla, ícone, nome, raridade e a descrição (para decidir o que sai).
func _held_card(i: int, item: int) -> Button:
	var b := _button(HELD_SIZE)
	b.name = "Slot%d" % (i + 1)
	var col := HeldItems.color_of(item)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.offset_top = 8
	box.offset_bottom = -8
	box.offset_left = 8
	box.offset_right = -8
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var key := UiStyle.label("[%d]  TROCAR" % (i + 1), UiStyle.bold, 10, UiStyle.GOLD)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(key)
	var icon_holder := CenterContainer.new()
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon_holder)
	icon_holder.add_child(_icon_box(item, 32, 40))
	var nm := UiStyle.label(HeldItems.names[item], UiStyle.bold, 11, col.lightened(0.35), true)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.custom_minimum_size = Vector2(HELD_SIZE.x - 16.0, 0)
	box.add_child(nm)
	var rar := UiStyle.label(HeldItems.rarity_names[HeldItems.rarities[item]], UiStyle.regular, 9, col)
	rar.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(rar)
	var desc := UiStyle.label(HeldItems.descs[item], UiStyle.regular, 9, UiStyle.MUTED, true)
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.custom_minimum_size = Vector2(HELD_SIZE.x - 16.0, 0)
	box.add_child(desc)
	var idx := _options.size()
	b.pressed.connect(_pick.bind(idx))
	b.mouse_entered.connect(_hover.bind(idx))
	_options.append(b)
	_option_tint.append(col)
	return b


# ---------------------------------------------------------------- DOCE RARO

func _open_candy(slot: int, ids: Array[String]) -> void:
	mode = CANDY
	_candy_slot = slot
	_ids = ids
	var candy := ActiveItems.index_of("rarecandy")
	_kicker.text = "DOCE RARO"
	_kicker.add_theme_color_override("font_color", ActiveItems.color_of(candy).lightened(0.3))
	_title.text = "Subir a raridade de qual?"
	_hint.text = "Sobe um nível de raridade e mantém o nível do golpe. Esc cancela sem gastar o doce."
	_set_foot("Cancelar  [Esc]")
	_clear_body()
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_PASS
	_body.add_child(_scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll.add_child(list)
	for id in ids:
		var move := _move_of(id)
		if not move.is_empty():
			list.add_child(_move_row(move))
	var rows := _options.size()
	_scroll.custom_minimum_size = Vector2(ROW_SIZE.x, minf(LIST_MAX_H, float(rows) * (ROW_SIZE.y + 4.0)))
	_focus = 0
	_paint_focus()
	_show()


func _move_of(id: String) -> Dictionary:
	var player := _bag.get_parent() if _bag else null
	var mb: Node = player.get_node_or_null("MoveBag") if player else null
	if mb == null:
		return {}
	for m: Dictionary in (mb.get("moves") as Array) + (mb.get("buffs") as Array):
		if str(m.get("id", "")) == id:
			return m
	return {}


## Linha de golpe: tecla, emblema, nome, tipo · forma · nível, e a raridade de agora → a próxima.
func _move_row(move: Dictionary) -> Button:
	var idx := _options.size()
	var b := _button(ROW_SIZE)
	b.name = "Move_" + str(move.get("id", ""))
	var type_id := str(move.get("type", "normal"))
	var kind := str(move.get("kind", ""))
	var tier := int(move.get("tier", 0))
	var row := HBoxContainer.new()
	row.set_anchors_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -12
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var key := UiStyle.label("[%d]" % (idx + 1) if idx < MAX_KEYS else "", UiStyle.bold, 12, UiStyle.GOLD)
	key.custom_minimum_size = Vector2(30, 0)
	key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(key)
	var emb := TextureRect.new()
	emb.texture = UiIcons.emblem(type_id, kind)
	emb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	emb.stretch_mode = TextureRect.STRETCH_SCALE
	emb.custom_minimum_size = Vector2(32, 32)
	emb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	emb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	emb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(emb)
	var text := VBoxContainer.new()
	text.add_theme_constant_override("separation", 1)
	text.alignment = BoxContainer.ALIGNMENT_CENTER
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(text)
	text.add_child(UiStyle.label(str(move.get("name", "")).to_upper(), UiStyle.bold, 13, UiStyle.TEXT))
	var lvl := int(move.get("lvl", 1))
	var top := int(move.get("max_lvl", 5))
	var level := "EVO" if bool(move.get("evolved", false)) else "Nível %d de %d" % [lvl, top]
	var group := "Potenciador" if kind == "buff" else MoveText.kind_name(kind)
	text.add_child(UiStyle.label("%s · %s · %s" % [MoveText.type_name(type_id), group, level], UiStyle.regular, 10, UiStyle.MUTED))
	var now_info := CardRarity.info(tier)
	var next_info := CardRarity.info(tier + 1)
	row.add_child(_rarity_chip(tier, now_info["color"]))
	var arrow := UiStyle.label("→", UiStyle.bold, 14, UiStyle.GOLD)
	arrow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(arrow)
	row.add_child(_rarity_chip(tier + 1, next_info["color"]))
	b.pressed.connect(_pick.bind(idx))
	b.mouse_entered.connect(_hover.bind(idx))
	_options.append(b)
	_option_tint.append(next_info["color"])
	return b


## Selo "Raro ×1,2" no fundo da cor da raridade (Comum: fundo escuro e letra clara), como na pausa de ataques.
func _rarity_chip(tier: int, color: Color) -> Label:
	var common := tier <= 0
	var l := _chip(CardRarity.label(tier), UiStyle.PANEL_HI if common else color, UiStyle.MUTED if common else Color("10131c"), 10)
	l.custom_minimum_size = Vector2(104, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


# ---------------------------------------------------------------- abrir e fechar

func _show() -> void:
	visible = true
	_opened_ms = Time.get_ticks_msec()
	# Só o esmaecer: o CenterContainer reposiciona o painel quando o miolo muda, e um deslize brigaria com ele.
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, IN_TIME)


func _close() -> void:
	# O miolo só é refeito na próxima abertura: aqui ainda estamos dentro do `pressed` de um dos botões dele.
	mode = NONE
	visible = false
	if _held:
		_held = false
		var run := _run()
		if run != null and str(run.get("state")) == STATE:
			run.set("state", "playing")
		get_tree().paused = false


func _guarded() -> bool:
	return Time.get_ticks_msec() - _opened_ms < int(GUARD * 1000.0)


func _pick(idx: int) -> void:
	if mode == NONE or _guarded() or idx < 0 or idx >= _options.size():
		return
	if mode == SWAP:
		# Fecha antes de responder: com outro item na fila, a bolsa pede a troca de novo dentro de swap_pick, e a tela
		# precisa estar livre para abrir esse pedido.
		var bag := _bag
		_close()
		bag.swap_pick(idx)
		return
	if mode == HELD:
		var held := _held_bag
		_close()
		held.swap_pick(idx)
		return
	var id := _ids[idx] if idx < _ids.size() else ""
	var move := _move_of(id)
	var tier := int(move.get("tier", 0))
	if _bag.candy_pick(_candy_slot, id):
		var run := _run()
		if run != null and run.has_method("announce"):
			run.call("announce", "%s: %s → %s" % [str(move.get("name", id)), str(CardRarity.info(tier)["name"]), str(CardRarity.info(tier + 1)["name"])], 2.2)
	_close()


## Descartar o novo (troca) ou cancelar (Doce Raro: não gasta).
func cancel() -> void:
	if mode == SWAP or mode == HELD:
		if _guarded():
			return
		var was := mode
		_close()
		if was == SWAP:
			_bag.swap_pick(-1)
		else:
			_held_bag.swap_pick(-1)
		return
	_close()


func _on_foot() -> void:
	cancel()


func _hover(idx: int) -> void:
	_focus = idx
	_paint_focus()


func _hover_foot() -> void:
	_focus = _options.size()
	_paint_focus()


func _paint_focus() -> void:
	for i in _options.size():
		var lit := i == _focus
		var tint: Color = _option_tint[i]
		var box := UiStyle.box(UiStyle.PANEL_HI if lit else UiStyle.PANEL, UiStyle.GOLD if lit else tint.darkened(0.25), 3 if lit else 2, 0)
		for which in ["normal", "hover", "pressed"]:
			_options[i].add_theme_stylebox_override(which, box)
	var foot_lit := _focus >= _options.size()
	var fb := UiStyle.box(Color("3a1a14") if foot_lit else UiStyle.PANEL, UiStyle.RED if foot_lit else UiStyle.EDGE, 2, 0)
	for which in ["normal", "hover", "pressed"]:
		_foot.add_theme_stylebox_override(which, fb)
	if _scroll != null and _focus < _options.size():
		_scroll.ensure_control_visible(_options[_focus])


func _input(event: InputEvent) -> void:
	if mode == NONE or event.is_echo():
		return
	if event is InputEventMouse:
		return
	var handled := true
	if event.is_action_pressed("ui_cancel"):
		cancel()
	elif event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		_focus = clampi(_focus - 1, 0, _options.size())
		_paint_focus()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		_focus = clampi(_focus + 1, 0, _options.size())
		_paint_focus()
	elif event.is_action_pressed("ui_accept"):
		if _focus >= _options.size():
			cancel()
		else:
			_pick(_focus)
	else:
		handled = false
		var key := event as InputEventKey
		if key != null and key.pressed:
			var idx := -1
			if key.keycode >= KEY_1 and key.keycode <= KEY_9:
				idx = int(key.keycode - KEY_1)
			elif key.keycode >= KEY_KP_1 and key.keycode <= KEY_KP_9:
				idx = int(key.keycode - KEY_KP_1)
			if idx >= 0:
				_pick(idx)
				handled = true
	if handled or event is InputEventKey:
		get_viewport().set_input_as_handled()
