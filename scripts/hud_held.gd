extends HudPiece

## Objetos equipados na HUD (plano 2026-12-08-itens, B5). Uma fileira de fichas no canto de cima à direita, logo abaixo
## da bolsa de itens ativos e das fichas de efeito dela (hud_actives.gd), encostada na direita. Cada espaço
## (HeldBag.capacity(), 1 a 4) é uma ficha octogonal (o item ativo é um poço quadrado na placa de madeira; aqui não há
## placa, só as fichas soltas, para não competir com a bolsa): contorno de tinta, borda e fundo na cor da raridade
## (HeldItems.rarity_colors) e o ícone 12 × 12 em 24 px (UiIcons.held_icon). O lendário ganha quatro pontinhos claros
## nos cantos. Espaço vazio: só o contorno escuro. Objeto novo pisca branco e solta o efeito de equipar (active_fx.gd).
## Recargas: Faixa Focus, Argila Leve e Balão de Ar escurecem de cima para baixo pela fração que falta (em degraus de
## 2 px) e piscam ao ficar prontos; Baga Oran e Pluma Resistente gastas ficam apagadas. Parar o mouse em cima mostra
## nome, raridade e descrição.
## Também liga a tela "manter ou trocar" (active_pick_ui.gd, a mesma do item ativo) ao HeldBag.
##
## Custo: só remonta em `changed`. Sem objeto com recarga e sem piscada, `tick` só confere a bolsa e sai. Com recarga,
## lê um float por objeto por quadro (HeldBag.recharge_left, sem alocar) e só redesenha quando o degrau muda.

const ActiveFx := preload("res://scripts/active_fx.gd")
const RIGHT := 10.0
## Topo da fileira: abaixo da placa da bolsa (10 + 60) e das fichas de efeito (4 + 28) dela, com folga.
const TOP := 108.0
const CHIP := 34.0
const GAP := 4.0
const ICON := 24.0
const STEPS := 15 ## degraus do escurecimento da recarga (2 px cada no miolo de 30 px)
const NEW_PULSE := 0.5
const READY_PULSE := 0.35
const POLL := 0.25
const CD_HOOKS: Array[String] = ["sash", "clay", "balloon", "berry", "feather"]

var _player: Node2D
var _bag: HeldBag
var _ui_bound := false
var _poll := 0.0
var _dirty := false
var _n := 0 ## espaços à mostra
var _items := PackedInt32Array() ## objeto em cada espaço (HeldItems.NONE = vazio)
var _hook := PackedStringArray() ## gancho com recarga do espaço ("" = nenhum)
var _cool := PackedFloat32Array() ## duração da recarga do espaço (s)
var _step := PackedInt32Array() ## degrau à mostra: 0 pronto, 1..STEPS recarregando, -1 gasto
var _pulse := PackedFloat32Array()
var _pulse_max := PackedFloat32Array()
var _cd_on := false
var _hover := -1
var redraws := 0 ## quantas vezes a peça pediu redesenho (checks: zero com nada mudando)


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	anchor_left = 1.0
	anchor_right = 1.0
	HeldItems.ensure()
	visible = false


# ---------------------------------------------------------------- leitura (para checks)

## Objeto de cada espaço como a HUD mostra (HeldItems.NONE = vazio).
func shown_items() -> PackedInt32Array:
	return _items


## Degrau de recarga de cada espaço (0 pronto, >0 recarregando, -1 gasto).
func shown_steps() -> PackedInt32Array:
	return _step


## Retângulo do espaço `i` em coordenadas da peça.
func slot_rect(i: int) -> Rect2:
	return Rect2(float(i) * (CHIP + GAP), 0.0, CHIP, CHIP)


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
	if not _ui_bound:
		_bind_ui()
	var dirty := _dirty
	if _dirty:
		_dirty = false
		_rebuild()
	for i in _n:
		if _pulse[i] > 0.0:
			_pulse[i] = maxf(0.0, _pulse[i] - delta)
			dirty = true
	if _cd_on:
		dirty = _tick_cd() or dirty
	if dirty:
		redraws += 1
		queue_redraw()


func _bind() -> void:
	_player = hud.player as Node2D
	_bag = _player.get_node_or_null("HeldBag") as HeldBag if _player else null
	if _bag == null:
		visible = false
		return
	if not _bag.changed.is_connected(_on_changed):
		_bag.changed.connect(_on_changed)
	_n = 0
	_items.resize(0)
	_dirty = true
	visible = true
	_ui_bound = false


## A tela de troca é a dos itens ativos (criada pela peça Actives ao achar a bolsa dela).
func _bind_ui() -> void:
	var act: Node = hud.call("piece", "Actives")
	var ui: Node = act.call("pick_ui") if act else null
	if ui == null or not is_instance_valid(ui):
		return
	ui.call("bind_held", _bag)
	_ui_bound = true


func _on_changed() -> void:
	_dirty = true


## Relê os espaços; objeto novo pisca e solta o efeito de equipar.
func _rebuild() -> void:
	var n := _bag.capacity()
	if n != _n:
		var was := _items.duplicate()
		_n = n
		_items.resize(n)
		_items.fill(HeldItems.NONE)
		for i in mini(n, was.size()):
			_items[i] = was[i]
		_hook.resize(n)
		_cool.resize(n)
		_step.resize(n)
		_pulse.resize(n)
		_pulse_max.resize(n)
		for i in n:
			_hook[i] = ""
			_step[i] = 0
			_pulse[i] = 0.0
			_pulse_max[i] = 1.0
		var w := float(n) * CHIP + float(n - 1) * GAP
		offset_left = -RIGHT - w
		offset_right = -RIGHT
		offset_top = TOP
		offset_bottom = TOP + CHIP
	var owned := _bag.owned
	_cd_on = false
	for i in n:
		var now := owned[i] if i < owned.size() else HeldItems.NONE
		if now != _items[i]:
			_items[i] = now
			if now != HeldItems.NONE:
				_pulse[i] = NEW_PULSE
				_pulse_max[i] = NEW_PULSE
				if _player != null:
					ActiveFx.play_held(get_tree(), now, _player)
		_hook[i] = ""
		_cool[i] = 1.0
		_step[i] = 0
		if now != HeldItems.NONE and CD_HOOKS.has(HeldItems.hooks[now]):
			_hook[i] = HeldItems.hooks[now]
			_cool[i] = maxf(0.1, float(HeldItems.params[now].get("cool", 1.0)))
			_cd_on = true
	if _cd_on:
		_tick_cd()


## Lê a recarga de cada objeto com gancho; true se algum degrau mudou (o que fica pronto pisca).
func _tick_cd() -> bool:
	var changed := false
	for i in _n:
		if _hook[i] == "":
			continue
		var left := _bag.recharge_left(_hook[i])
		var step := -1 if is_inf(left) else ceili(clampf(left / _cool[i], 0.0, 1.0) * float(STEPS))
		if step != _step[i]:
			if step == 0 and _step[i] > 0:
				_pulse[i] = READY_PULSE
				_pulse_max[i] = READY_PULSE
			_step[i] = step
			changed = true
	return changed


# ---------------------------------------------------------------- mouse

func _has_point(point: Vector2) -> bool:
	return Rect2(Vector2.ZERO, size).has_point(point)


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


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _hover != -1:
		_hover = -1
		queue_redraw()


func _get_tooltip(at_position: Vector2) -> String:
	var i := _slot_at(at_position)
	if i < 0 or i >= _n or _items[i] == HeldItems.NONE:
		return ""
	var it := _items[i]
	return "%s\n%s\n%s" % [HeldItems.names[it], HeldItems.rarity_names[HeldItems.rarities[it]], HeldItems.descs[it]]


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
	var it := HeldItems.names.find(parts[0])
	var tint := HeldItems.color_of(it) if it >= 0 else UiStyle.TEXT
	col.add_child(UiStyle.label(parts[0].to_upper(), UiStyle.bold, 12, tint.lightened(0.3)))
	col.add_child(UiStyle.label("Objeto · " + parts[1], UiStyle.regular, 10, tint))
	var desc := UiStyle.label(parts[2], UiStyle.regular, 10, UiStyle.TEXT, true)
	desc.custom_minimum_size = Vector2(240, 0)
	col.add_child(desc)
	return box


# ---------------------------------------------------------------- desenho

func _draw() -> void:
	if _n <= 0:
		return
	var PX := HudKit.PX
	for i in _n:
		var r := slot_rect(i)
		var it := _items[i]
		if it == HeldItems.NONE:
			_octagon(r, HudKit.INK)
			_octagon(r.grow(-PX), Color(HudKit.WELL, 0.75))
			_octagon(r.grow(-PX * 2.0), Color(UiStyle.EDGE, 0.35) if i == _hover else Color(HudKit.WELL, 0.0))
			draw_rect(Rect2(r.get_center() - Vector2(PX, PX) * 0.5, Vector2(PX, PX)), Color(UiStyle.EDGE, 0.8))
			continue
		var col := HeldItems.color_of(it)
		# Sombra, tinta, borda na cor da raridade, miolo escuro tingido e o fio de luz em cima.
		_octagon(Rect2(r.position + Vector2(PX, PX), r.size), HudKit.SHADOW)
		_octagon(r, HudKit.INK)
		_octagon(r.grow(-PX), col if i != _hover else col.lightened(0.45))
		var core := r.grow(-PX * 2.0)
		_octagon(core, col.darkened(0.74))
		draw_rect(Rect2(core.position.x + PX * 2.0, core.position.y, core.size.x - PX * 4.0, PX), Color(col.lightened(0.5), 0.35))
		var step := _step[i]
		var tint := Color.WHITE
		if step < 0:
			tint = Color(0.45, 0.45, 0.5, 0.7)
		HudKit.icon(self, UiIcons.held_icon(it), r.position + (r.size - Vector2(ICON, ICON)) * 0.5, ICON, tint)
		if step > 0:
			# Recarga: a parte que falta escurece de cima para baixo.
			var h := floorf(core.size.y * float(step) / float(STEPS) / PX) * PX
			draw_rect(Rect2(core.position, Vector2(core.size.x, h)), Color(0, 0, 0, 0.58))
			draw_rect(Rect2(core.position.x, core.position.y + h, core.size.x, PX * 0.5), Color(col.lightened(0.4), 0.8))
		if HeldItems.rarities[it] == 3:
			# Lendário: quatro pontinhos claros nos cortes da borda dourada.
			var dot := Vector2(PX, PX)
			var spark := Color("fffbe6")
			draw_rect(Rect2(r.position + dot, dot), spark)
			draw_rect(Rect2(Vector2(r.end.x - PX * 2.0, r.position.y + PX), dot), spark)
			draw_rect(Rect2(Vector2(r.position.x + PX, r.end.y - PX * 2.0), dot), spark)
			draw_rect(Rect2(r.end - dot * 2.0, dot), spark)
		if _pulse[i] > 0.0:
			var k := _pulse[i] / _pulse_max[i]
			var flash := Color.WHITE if _pulse_max[i] == NEW_PULSE else col.lightened(0.5)
			_octagon(core, Color(flash, 0.55 * k))
			_octagon_line(r.grow(PX * k), Color(flash, k))


## Octógono de pixel: retângulo com os cantos cortados em degrau de 2 PX.
func _octagon(r: Rect2, col: Color) -> void:
	if col.a <= 0.0:
		return
	var c := HudKit.PX * 2.0
	draw_rect(Rect2(r.position.x + c, r.position.y, r.size.x - c * 2.0, r.size.y), col)
	draw_rect(Rect2(r.position.x, r.position.y + c, c, r.size.y - c * 2.0), col)
	draw_rect(Rect2(r.end.x - c, r.position.y + c, c, r.size.y - c * 2.0), col)
	var s := HudKit.PX
	draw_rect(Rect2(r.position.x + s, r.position.y + s, s, s), col)
	draw_rect(Rect2(r.end.x - s * 2.0, r.position.y + s, s, s), col)
	draw_rect(Rect2(r.position.x + s, r.end.y - s * 2.0, s, s), col)
	draw_rect(Rect2(r.end.x - s * 2.0, r.end.y - s * 2.0, s, s), col)


func _octagon_line(r: Rect2, col: Color) -> void:
	var s := HudKit.PX
	var c := s * 2.0
	draw_rect(Rect2(r.position.x + c, r.position.y, r.size.x - c * 2.0, s), col)
	draw_rect(Rect2(r.position.x + c, r.end.y - s, r.size.x - c * 2.0, s), col)
	draw_rect(Rect2(r.position.x, r.position.y + c, s, r.size.y - c * 2.0), col)
	draw_rect(Rect2(r.end.x - s, r.position.y + c, s, r.size.y - c * 2.0), col)
	draw_rect(Rect2(r.position.x + s, r.position.y + s, s, s), col)
	draw_rect(Rect2(r.end.x - s * 2.0, r.position.y + s, s, s), col)
	draw_rect(Rect2(r.position.x + s, r.end.y - s * 2.0, s, s), col)
	draw_rect(Rect2(r.end.x - s * 2.0, r.end.y - s * 2.0, s, s), col)
