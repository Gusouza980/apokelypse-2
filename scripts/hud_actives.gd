extends HudPiece

## Bolsa de itens ativos na HUD (plano 2026-12-08-itens, A4). Placa de madeira no canto de cima à direita (o canto livre:
## o cartão do parceiro, o poder do altar, o radar e os companheiros ficam à esquerda; o placar e os chefes, no meio; a
## tela lógica nunca tem menos de 1280 px de largura, stretch "canvas_items" + "expand"). Um poço por espaço
## (ActiveBag.capacity(), 3 a 6): moldura na cor da raridade e o ícone 12 × 12 em 24 px; vazio fica escuro e discreto. A
## tecla do espaço (1 a 6) numa plaquinha no canto. Clicar no espaço usa o item (como a tecla); parar o mouse em cima
## mostra nome, raridade e descrição. Item novo pisca branco; item usado pisca na cor dele.
## Os efeitos com tempo (Escudo, X Velocidade, Isca) aparecem no painel de buffs (hud_buffs.gd), não aqui.
##
## Custo: a peça só remonta quando a bolsa emite `changed`; enquanto não há piscada, `tick` só confere se a bolsa ainda é
## a mesma e sai (nada redesenhado).
## Também é quem liga a bolsa ao resto do visual: ao ouvir `used`, o efeito no mundo (active_fx.gd), a bolha do Escudo
## (shield_bubble.gd) e o clarão branco de tela cheia da Bomba de Clarão (um ColorRect nesta camada, sem
## BackBufferCopy); e cria a tela de troca e do Doce Raro (active_pick_ui.gd).

const ActiveFx := preload("res://scripts/active_fx.gd")
const PickUi := preload("res://scripts/active_pick_ui.gd")
const RIGHT := 10.0
const TOP := 10.0
const SLOT := 40.0
const GAP := 4.0
const INSET := HudKit.PX * 3.0 + 4.0 ## da borda da placa até os poços
const PLATE_H := SLOT + INSET * 2.0
const ICON := 24.0
const KEY_TAB := Vector2(10, 12)
const KEY_FONT := 8
const KEYS: Array[String] = ["1", "2", "3", "4", "5", "6"]
const NEW_PULSE := 0.45
const USE_PULSE := 0.4
const POLL := 0.25 ## de quanto em quanto tempo procura a bolsa enquanto ela não existe
## Clarão da Bomba de Clarão (web: flash branco na tela).
const FLASH_ALPHA := 0.85
const FLASH_TIME := 0.45

var _player: Node2D
var _bag: ActiveBag
var _ui: CanvasLayer
var _flash: ColorRect
var _poll := 0.0
var _dirty := false
var _n := 0
var _plate_w := 0.0
var _items := PackedInt32Array() ## item à mostra em cada espaço
var _pulse := PackedFloat32Array()
var _pulse_col := PackedColorArray()
var _hover := -1
var redraws := 0 ## quantas vezes a peça pediu redesenho (checks: zero com nada mudando)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 1.0
	anchor_right = 1.0
	ActiveItems.ensure()
	visible = false


# ---------------------------------------------------------------- leitura (para checks)

## Item de cada espaço como a HUD mostra (ActiveItems.NONE = vazio).
func shown_items() -> PackedInt32Array:
	return _items


func flash_alpha() -> float:
	return _flash.modulate.a if _flash and _flash.visible else 0.0


func pick_ui() -> CanvasLayer:
	return _ui


## Retângulo do espaço `i` em coordenadas da peça (checks e clique).
func slot_rect(i: int) -> Rect2:
	var x0 := size.x - _plate_w + INSET
	return Rect2(x0 + float(i) * (SLOT + GAP), INSET, SLOT, SLOT)


# ---------------------------------------------------------------- tique

func tick(delta: float) -> void:
	if _bag == null or not is_instance_valid(_bag) or hud.player != _player:
		_poll -= delta
		if _poll > 0.0:
			return
		_poll = POLL
		_bind()
		if _bag == null:
			return
	var dirty := _dirty
	if _dirty:
		_dirty = false
		_rebuild()
	for i in _n:
		if _pulse[i] > 0.0:
			_pulse[i] = maxf(0.0, _pulse[i] - delta)
			dirty = true
	if dirty:
		redraws += 1
		queue_redraw()


func _bind() -> void:
	_player = hud.player as Node2D
	_bag = _player.get_node_or_null("ActiveBag") as ActiveBag if _player else null
	if _bag == null:
		visible = false
		return
	if not _bag.changed.is_connected(_on_changed):
		_bag.changed.connect(_on_changed)
		_bag.used.connect(_on_used)
	_n = 0
	_items.resize(0)
	_dirty = true
	visible = true
	if _flash == null:
		_flash = ColorRect.new()
		_flash.name = "ItemFlash"
		_flash.color = Color.WHITE
		_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
		_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_flash.visible = false
		hud.add_child(_flash)
		hud.move_child(_flash, 0) # atrás das peças: a HUD segue legível no clarão
	if _ui == null or not is_instance_valid(_ui):
		_ui = PickUi.new()
		_ui.name = "ActivePickUI"
		hud.get_parent().add_child(_ui)
	_ui.call("bind", _bag)


func _on_changed() -> void:
	_dirty = true


func _on_used(item: int) -> void:
	if _player == null:
		return
	ActiveFx.play(get_tree(), item, _player)
	match ActiveItems.ids[item]:
		"flash":
			flash()
		"shield":
			ShieldBubble.of(_player).ignite()


## Clarão branco de tela cheia que some em FLASH_TIME s.
func flash() -> void:
	if _flash == null:
		return
	_flash.visible = true
	_flash.modulate.a = FLASH_ALPHA
	var tw := _flash.create_tween()
	tw.tween_property(_flash, "modulate:a", 0.0, FLASH_TIME).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(_flash.hide)


## Relê os espaços; marca piscadas onde o item mudou (novo: branco; usado ou trocado: na cor do que saiu).
func _rebuild() -> void:
	var slots := _bag.slots
	var n := slots.size()
	if n != _n:
		_n = n
		_items.resize(n)
		_items.fill(ActiveItems.NONE)
		_pulse.resize(n)
		_pulse.fill(0.0)
		_pulse_col.resize(n)
		_plate_w = INSET * 2.0 + float(n) * SLOT + float(n - 1) * GAP
		offset_left = -RIGHT - _plate_w
		offset_right = -RIGHT
		offset_top = TOP
		offset_bottom = TOP + PLATE_H
	for i in n:
		var now := slots[i]
		var was := _items[i]
		if now == was:
			continue
		if now == ActiveItems.NONE:
			_pulse[i] = USE_PULSE
			_pulse_col[i] = ActiveItems.color_of(was)
		else:
			_pulse[i] = NEW_PULSE
			_pulse_col[i] = Color.WHITE
		_items[i] = now


# ---------------------------------------------------------------- mouse

## Só a placa recebe o mouse (as fichas e a folga não roubam cliques do jogo).
func _has_point(point: Vector2) -> bool:
	return Rect2(size.x - _plate_w, 0.0, _plate_w, PLATE_H).has_point(point)


func _slot_at(point: Vector2) -> int:
	for i in _n:
		if slot_rect(i).grow(GAP * 0.5).has_point(point):
			return i
	return -1


func _gui_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion:
		var h := _slot_at(motion.position)
		if h != _hover:
			_hover = h
			queue_redraw()
		return
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var i := _slot_at(click.position)
		accept_event()
		if i >= 0:
			use_slot(i)


## Usa o espaço `i` como a tecla (só com a partida correndo).
func use_slot(i: int) -> bool:
	if _bag == null or get_tree().paused:
		return false
	if hud.run != null and str(hud.run.get("state")) != "playing":
		return false
	return _bag.use(i)


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1
		queue_redraw()


func _get_tooltip(at_position: Vector2) -> String:
	var i := _slot_at(at_position)
	if i < 0 or i >= _n or _items[i] == ActiveItems.NONE:
		return ""
	var it := _items[i]
	return "%s\n%s\n%s" % [ActiveItems.names[it], ActiveItems.rarity_names[ActiveItems.rarities[it]], ActiveItems.descs[it]]


## Dica no estilo da HUD: nome na cor da raridade, raridade e descrição.
func _make_custom_tooltip(for_text: String) -> Object:
	var parts := for_text.split("\n")
	if parts.size() < 3:
		return null
	var box := PanelContainer.new()
	var sb := UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 0).duplicate() as StyleBoxFlat
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	box.add_theme_stylebox_override("panel", sb)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 3)
	box.add_child(col)
	var it := ActiveItems.names.find(parts[0])
	var tint := ActiveItems.color_of(it) if it >= 0 else UiStyle.TEXT
	col.add_child(UiStyle.label(parts[0].to_upper(), UiStyle.bold, 12, tint.lightened(0.3)))
	col.add_child(UiStyle.label(parts[1], UiStyle.regular, 10, tint))
	var desc := UiStyle.label(parts[2], UiStyle.regular, 10, UiStyle.TEXT, true)
	desc.custom_minimum_size = Vector2(240, 0)
	col.add_child(desc)
	return box


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	HudKit.paint(_paint)


func _paint() -> void:
	if _n <= 0:
		return
	var PX := HudKit.PX
	HudKit.plate(self, Rect2(size.x - _plate_w, 0.0, _plate_w, PLATE_H))
	for i in _n:
		var r := slot_rect(i)
		var it := _items[i]
		var full := it != ActiveItems.NONE
		if HudKit.shapes():
			if full:
				var col := ActiveItems.color_of(it)
				HudKit.well(self, r, col.darkened(0.74))
				_frame(r.grow(-PX), col if i != _hover else col.lightened(0.45))
				draw_rect(Rect2(r.position + Vector2(PX * 2.0, PX * 2.0), Vector2(r.size.x - PX * 4.0, PX)), Color(col.lightened(0.5), 0.35))
				HudKit.icon(self, UiIcons.stat_icon(ActiveItems.icons[it]), r.position + (r.size - Vector2(ICON, ICON)) * 0.5 + Vector2(0.0, PX), ICON)
			else:
				HudKit.well(self, r)
				if i == _hover:
					_frame(r.grow(-PX), UiStyle.EDGE)
				# Vazio: só um pontinho no meio.
				draw_rect(Rect2(r.get_center() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), Color(UiStyle.EDGE, 0.8))
			if _pulse[i] > 0.0:
				var k := _pulse[i] / (NEW_PULSE if _pulse_col[i] == Color.WHITE else USE_PULSE)
				draw_rect(r.grow(-PX), Color(_pulse_col[i], 0.55 * k))
				_frame(r.grow(PX * 0.5 * k), Color(_pulse_col[i].lightened(0.3), k))
			# Plaquinha da tecla, no canto de cima à esquerda do poço.
			draw_rect(Rect2(r.position, KEY_TAB), HudKit.INK)
		HudKit.text(self, UiStyle.bold, r.position + Vector2(PX + 1.0, KEY_TAB.y - PX), KEYS[i], KEY_FONT,
				UiStyle.TEXT if full else UiStyle.MUTED.darkened(0.3), 0, 0)


func _frame(r: Rect2, col: Color) -> void:
	var PX := HudKit.PX
	draw_rect(Rect2(r.position, Vector2(r.size.x, PX)), col)
	draw_rect(Rect2(r.position.x, r.end.y - PX, r.size.x, PX), col)
	draw_rect(Rect2(r.position.x, r.position.y + PX, PX, r.size.y - PX * 2.0), col)
	draw_rect(Rect2(r.end.x - PX, r.position.y + PX, PX, r.size.y - PX * 2.0), col)
