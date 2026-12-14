extends Control

## Álbum TCG do acampamento (plano 2026-12-09-album-tcg): fluxo em 2 níveis dentro de 1056x720.
## Tela 1 ("sets"): estante de madeira com capas de fichário fechado (logo oficial, símbolo na lombada,
## cantoneiras, fecho, progresso e coroa de 100%). Tela 2 ("binder"): fichário 3x3 aberto do set
## escolhido com argolas metálicas, shader por raridade e painel de inspeção lateral.
## Trocas (plano 2026-12-13-online-trades), só com sessão online: cadeado nas cartas oferecidas em propostas abertas e,
## no detalhe, "Cópias e trocas" [H] lista cada cópia (número de série, desde quando é sua, quantas vezes foi trocada).
## Lista de desejos (plano 2026-12-13-online-wishlist), também só online: na carta que falta, [H] vira "Desejar"/"Não
## desejar" (até 20), com uma estrela no bolso e na carta grande e o contador no estado da carta.

signal closed

const STAGE_SIZE := Vector2(1056.0, 720.0)
const SHELF_RECT := Rect2(24, 84, 1008, 576)
const COVER_SIZE := Vector2(296.0, 444.0)
const COVER_GAP := 36.0
const BINDER_RECT := Rect2(24, 84, 616, 612)
const INSPECT_RECT := Rect2(656, 84, 376, 612)
const PAGE_SIZE := 9
const POCKET_SIZE := Vector2(166.0, 166.0)
const POCKET_GAP := Vector2(12.0, 10.0)
const PREVIEW_SIZE := Vector2(224.0, 312.0)

const BG_TOP := Color("1d1510")
const BG_BOT := Color("281d14")
const LEATHER := Color("281d14")
const LEATHER_DARK := Color("16100c")
const PAGE_BG := Color("1d1510")
const POCKET_EMPTY := Color("0e0a08")
const POCKET_OWNED := Color("211710")
const BORDER_WOOD := Color("8a6a3e")
const BORDER_MUTED := Color("4f3c24")
const GOLD := Color("ffd23f")
const INK := Color("f4ecd8")
const INK_SOFT := Color("c9bfa6")

const CARD_FX := preload("res://shaders/tcg_card_fx.gdshader")
const LockIcon := preload("res://scripts/online/lock_icon.gd")
const WishIcon := preload("res://scripts/online/wish_icon.gd")
const TradeService := preload("res://scripts/online/trade_service.gd")
const SocialStyle := preload("res://scripts/online/social_style.gd")
const FILTER_MODES: Array[String] = ["all", "owned", "missing"]
const FILTER_LABELS := {"all": "TODOS", "owned": "OBTIDAS", "missing": "FALTAM"}
const EXTRA_COVER_PALETTES := [
	{"cover": Color("162d22"), "cover_hi": Color("214233"), "spine": Color("0e1e17"), "accent": Color("7ad36b"), "trim": Color("ffd23f")},
	{"cover": Color("332014"), "cover_hi": Color("472d1c"), "spine": Color("20130b"), "accent": Color("e59b45"), "trim": Color("ffd23f")},
	{"cover": Color("221b3b"), "cover_hi": Color("312754"), "spine": Color("151026"), "accent": Color("a47eff"), "trim": Color("ffd23f")},
	{"cover": Color("36171b"), "cover_hi": Color("4d2227"), "spine": Color("220d10"), "accent": Color("ff7a6b"), "trim": Color("ffd23f")},
]

var _built := false
var _stage: Control
var _view_mode := "sets" ## "sets" | "binder"

# Tela 1: Seleção de Sets (Estante de Capas)
var _sets_view: Control
var _sets_global_lbl: Label
var _sets_back_btn: Button
var _sets_scroll: ScrollContainer
var _covers_row: HBoxContainer
var _set_ids: Array[String] = []
var _cover_buttons: Array[Button] = []
var _cover_widgets: Array[Dictionary] = []
var _focused_cover_idx := 0
var _hovered_cover_idx := -1

# Tela 2: Fichário do Set Aberto
var _binder_view: Control
var _binder_header_sym: TextureRect
var _binder_header_name: Label
var _binder_header_sub: Label
var _binder_header_bar: ColorRect
var _filter_buttons: Dictionary = {} ## mode -> Button
var _binder_back_btn: Button

var _binder_title: Label
var _binder_count: Label
var _grid: GridContainer
var _empty_label: Label
var _prev_btn: Button
var _next_btn: Button
var _page_label: Label

var _slot_buttons: Array[Button] = []
var _slot_styles: Array[StyleBoxFlat] = []
var _slot_cards_wrap: Array[Panel] = []
var _slot_tex_rects: Array[TextureRect] = []
var _slot_mats: Array[ShaderMaterial] = []
var _slot_empty_boxes: Array[Control] = []
var _slot_num_labels: Array[Label] = []
var _slot_rarity_icons: Array[TextureRect] = []
var _slot_name_labels: Array[Label] = []
var _slot_count_badges: Array[PanelContainer] = []
var _slot_count_labels: Array[Label] = []

var _inspect_box: StyleBoxFlat
var _preview_frame: Panel
var _preview_frame_box: StyleBoxFlat
var _preview_card: TextureRect
var _preview_mat: ShaderMaterial
var _preview_empty: Control
var _info_name: Label
var _info_num: Label
var _rarity_panel: PanelContainer
var _rarity_box: StyleBoxFlat
var _rarity_icon: TextureRect
var _rarity_label: Label
var _info_set: Label
var _info_artist: Label
var _status_panel: PanelContainer
var _status_box: StyleBoxFlat
var _status_label: Label
## Vitrine do perfil online (plano 2026-12-13-online-profile). Sem serviço ou sem sessão, nada disso aparece.
var _profile: Node
var _showcase_btn: Button
var _beta_badge: PanelContainer
var _showcase_error := ""
var _showcase_waiting := false
## Trocas online (autoload OnlineTrades). Sem serviço ou sem sessão, nada disso aparece.
var _trades: Node
var _slot_locks: Array[Control] = []
var _history_btn: Button
var _history: Panel
var _history_title: Label
var _history_scroll: ScrollContainer
var _history_list: VBoxContainer
var _history_note: Label
var _history_close: Button
## Carta do histórico aberto ("" = fechado) e se a resposta ainda não chegou.
var _history_card := ""
var _history_waiting := false
## Lista de desejos (plano 2026-12-13-online-wishlist), também só online: estrela no bolso e no detalhe das cartas que
## faltam, e "Desejar"/"Não desejar" [H] no lugar de "Cópias e trocas".
var _slot_wish_icons: Array[Control] = []
var _slot_silhouettes: Array[Control] = []
var _slot_q_labels: Array[Label] = []
var _wish_btn: Button
var _preview_badge_icon: TextureRect
var _preview_badge_star: Control
var _preview_badge_label: Label
## Carta cujo pedido de desejo está em andamento ("" = nenhum) e a recusa do último pedido (vale só para essa carta).
var _wish_waiting := ""
var _wish_error := ""
var _wish_error_card := ""
## Altura do estado da carta (58; 44 com o botão da vitrine). Reaplicada no _process: o PanelContainer só aceita
## encolher depois que o tamanho mínimo do texto novo é recalculado.
var _status_h := 58.0

var _set_id := ""
var _filter := "all"
var _page := 0
var _selected_slot := 0
var _filtered_cards: Array = []
var _page_cards: Array = []

var _time := 0.0
var _preview_hovered := false
var _preview_tilt := Vector2.ZERO
var _hovered_slot := -1
var _focus_pending := false


func _ready() -> void:
	_ensure_built()
	open()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(
		PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT])
	)
	var center := Vector2(w * 0.5, h * 0.45) if _view_mode == "sets" else Vector2(w * 0.62, h * 0.48)
	for ring in 5:
		draw_circle(center, 140.0 + float(ring) * 90.0, Color(GOLD, 0.028 - float(ring) * 0.0045))


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _view_mode != "binder":
		return
	_time += delta
	var target_tilt := Vector2(sin(_time * 1.1) * 0.45, cos(_time * 0.85) * 0.30)
	if _preview_hovered and _preview_card.visible:
		var local := _preview_card.get_local_mouse_position()
		var sz := _preview_card.size
		if sz.x > 1.0 and sz.y > 1.0:
			target_tilt = Vector2(
				clampf((local.x / sz.x - 0.5) * 2.0, -1.0, 1.0),
				clampf((local.y / sz.y - 0.5) * 2.0, -1.0, 1.0)
			)
	_preview_tilt = _preview_tilt.lerp(target_tilt, minf(1.0, delta * 10.0))
	if _status_panel.size.y != _status_h:
		_status_panel.size.y = _status_h
	if _preview_mat != null:
		_preview_mat.set_shader_parameter("time_sec", _time)
		_preview_mat.set_shader_parameter("tilt", _preview_tilt)
	var active_n := _page_cards.size()
	var pocket_sway := Vector2(sin(_time * 0.9) * 0.25, cos(_time * 0.7) * 0.20)
	for i in active_n:
		var mat := _slot_mats[i]
		mat.set_shader_parameter("time_sec", _time)
		if i == _selected_slot or i == _hovered_slot:
			mat.set_shader_parameter("tilt", _preview_tilt * 0.85)
		else:
			mat.set_shader_parameter("tilt", pocket_sway)


func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if history_open():
		_history_input(event)
		return
	if _view_mode == "sets":
		_handle_sets_input(event)
		return

	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var kc: Key = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
		if kc == KEY_Q:
			go_page(-1)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_E:
			go_page(1)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_V and _showcase_btn != null and _showcase_btn.visible:
			toggle_showcase()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_H and _history_btn != null and _history_btn.visible:
			open_history()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_H and _wish_btn != null and _wish_btn.visible:
			toggle_wish()
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_F:
			var next_idx := (FILTER_MODES.find(_filter) + 1) % FILTER_MODES.size()
			set_filter(FILTER_MODES[next_idx])
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_W or kc == KEY_UP:
			_move_grid(0, -1)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_S or kc == KEY_DOWN:
			_move_grid(0, 1)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_A or kc == KEY_LEFT:
			_move_grid(-1, 0)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_D or kc == KEY_RIGHT:
			_move_grid(1, 0)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("ui_up"):
		_move_grid(0, -1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_down"):
		_move_grid(0, 1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_left"):
		_move_grid(-1, 0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right"):
		_move_grid(1, 0)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_page_up"):
		go_page(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_page_down"):
		go_page(1)
		get_viewport().set_input_as_handled()


func _handle_sets_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo:
		var kc: Key = key.keycode if key.keycode != KEY_NONE else key.physical_keycode
		if kc >= KEY_1 and kc <= KEY_9:
			var s_idx := int(kc - KEY_1)
			if s_idx < _set_ids.size():
				open_set(_set_ids[s_idx])
				get_viewport().set_input_as_handled()
			return
		if kc == KEY_A or kc == KEY_LEFT or kc == KEY_W or kc == KEY_UP:
			_move_cover_selection(-1)
			get_viewport().set_input_as_handled()
			return
		if kc == KEY_D or kc == KEY_RIGHT or kc == KEY_S or kc == KEY_DOWN:
			_move_cover_selection(1)
			get_viewport().set_input_as_handled()
			return

	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_up"):
		_move_cover_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_right") or event.is_action_pressed("ui_down"):
		_move_cover_selection(1)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_cancel"):
		back()
		get_viewport().set_input_as_handled()
		return
	if _view_mode == "sets":
		if event.is_action_pressed("ui_accept") and _focused_cover_idx >= 0 and _focused_cover_idx < _set_ids.size():
			open_set(_set_ids[_focused_cover_idx])
			get_viewport().set_input_as_handled()
		return

	var pad := event as InputEventJoypadButton
	if pad and pad.pressed:
		if pad.button_index == JOY_BUTTON_LEFT_SHOULDER:
			go_page(-1)
			get_viewport().set_input_as_handled()
		elif pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			go_page(1)
			get_viewport().set_input_as_handled()
		elif pad.button_index == JOY_BUTTON_Y and _showcase_btn != null and _showcase_btn.visible:
			toggle_showcase()
			get_viewport().set_input_as_handled()
		elif pad.button_index == JOY_BUTTON_X and _history_btn != null and _history_btn.visible:
			open_history()
			get_viewport().set_input_as_handled()
		elif pad.button_index == JOY_BUTTON_X and _wish_btn != null and _wish_btn.visible:
			toggle_wish()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- API pública

## Abre o álbum na seleção de sets (Tela 1), reconstruindo capas e atualizando contagens.
func open() -> void:
	_ensure_built()
	_rebuild_set_covers()
	if _set_id == "" or TcgCollection.set_by_id(_set_id).is_empty():
		_set_id = _set_ids[0] if not _set_ids.is_empty() else ""
	_focused_cover_idx = maxi(0, _set_ids.find(_set_id))
	_view_mode = "sets"
	_sync_views()
	_paint_set_covers()
	focus_default()
	# O servidor já tira da lista as cartas obtidas: a lista é pedida de novo a cada abertura.
	if trades_enabled():
		_trades.call("request_wishes")


## Abre diretamente o fichário 3x3 de `set_id` (Tela 2).
func open_set(set_id: String) -> void:
	_ensure_built()
	if _set_ids.is_empty():
		_rebuild_set_covers()
	if TcgCollection.set_by_id(set_id).is_empty():
		return
	if _set_id != set_id:
		_set_id = set_id
		_page = 0
		_selected_slot = 0
	_focused_cover_idx = maxi(0, _set_ids.find(_set_id))
	_view_mode = "binder"
	Sfx.ui(Sfx.SELECT)
	_sync_views()
	refresh()
	focus_default()


## Serviço de perfil (title_screen.gd): liga o botão da vitrine e o selo Beta quando há sessão.
func set_profile_service(service: Node) -> void:
	if _profile == service:
		return
	_profile = service
	if _profile != null:
		_profile.connect("updated", _on_profile_updated)
		_profile.connect("failed", _on_profile_failed)


## Serviço de trocas (title_screen.gd): cadeados e histórico das cópias quando há sessão.
func set_trade_service(service: Node) -> void:
	if _trades == service:
		return
	if _trades != null:
		_trades.disconnect("updated", _on_trades_updated)
		_trades.disconnect("history_ready", _on_history_ready)
		_trades.disconnect("failed", _on_trades_failed)
	_trades = service
	if _trades != null:
		_trades.connect("updated", _on_trades_updated)
		_trades.connect("history_ready", _on_history_ready)
		_trades.connect("failed", _on_trades_failed)
	if _built:
		close_history()
		refresh()


func trades_enabled() -> bool:
	return _trades != null and bool(_trades.call("is_online"))


func _locked(cid: String) -> int:
	return int(_trades.call("locked_count", cid)) if trades_enabled() else 0


## As cartas mudaram de dono, os cadeados ou os desejos mudaram: repinta o que está à vista.
func _on_trades_updated() -> void:
	if _wish_waiting != "" and (_trades == null or not bool(_trades.call("busy"))):
		_wish_waiting = ""
	if _built and is_visible_in_tree() and _view_mode == "binder":
		refresh()


## Há sessão e a lista de desejos chegou? Sem isso, as cartas que faltam ficam como antes.
func wishes_enabled() -> bool:
	return trades_enabled() and bool(_trades.get("wishes_loaded"))


func _wished(cid: String) -> bool:
	return wishes_enabled() and bool(_trades.call("is_wished", cid))


func _wish_total() -> int:
	return (_trades.get("wishes") as Array).size() if wishes_enabled() else 0


## Deseja (ou deixa de desejar) a carta selecionada, que precisa estar faltando. Acima do limite, só avisa.
func toggle_wish() -> void:
	var cid := selected_card_id()
	if not wishes_enabled() or cid == "" or _wish_waiting != "" or TcgCollection.card_count(_save_data(), cid) > 0:
		return
	var on := not _wished(cid)
	_wish_error_card = cid
	if on and _wish_total() >= TradeService.WISH_LIMIT:
		Sfx.ui(Sfx.BACK)
		_wish_error = str(TradeService.MESSAGES.wish_limit)
		_paint_inspect()
		return
	Sfx.ui(Sfx.CONFIRM)
	_wish_error = ""
	_wish_waiting = cid
	_trades.call("set_wish", cid, on)
	_paint_inspect()


func history_open() -> bool:
	return _history != null and _history.visible


func history_card() -> String:
	return _history_card


## Abre "Cópias e trocas" da carta selecionada e pede as cópias ao servidor.
func open_history() -> void:
	var cid := selected_card_id()
	if not trades_enabled() or cid == "" or TcgCollection.card_count(_save_data(), cid) <= 0:
		return
	Sfx.ui(Sfx.SELECT)
	_history_card = cid
	_history_waiting = true
	_history.visible = true
	_history_title.text = str(TcgCollection.card_by_id(cid).get("name", cid))
	_clear_history_rows()
	_history_note.text = "Buscando as cópias no servidor..."
	_history_note.add_theme_color_override("font_color", INK_SOFT)
	_history_note.visible = true
	_trades.call("request_history", cid)
	_history_close.grab_focus.call_deferred()


func close_history() -> void:
	if _history == null or not _history.visible:
		return
	_history.visible = false
	_history_card = ""
	_history_waiting = false
	focus_default()


## Com "Cópias e trocas" aberto: Esc/B, H/X ou Enter fecham; cima/baixo rolam; o resto não chega ao fichário.
func _history_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	var pad := event as InputEventJoypadButton
	var handled := true
	if event.is_action_pressed("ui_cancel") or (key != null and key.pressed and not key.echo and key.keycode == KEY_H) \
			or (pad != null and pad.pressed and pad.button_index == JOY_BUTTON_X) or event.is_action_pressed("ui_accept"):
		Sfx.ui(Sfx.BACK)
		close_history()
	elif event.is_action_pressed("ui_up", true):
		_history_scroll.scroll_vertical -= 60
	elif event.is_action_pressed("ui_down", true):
		_history_scroll.scroll_vertical += 60
	else:
		handled = (key != null and key.pressed) or (pad != null and pad.pressed)
	if handled:
		get_viewport().set_input_as_handled()


func _on_history_ready(card_id: String, copies: Array) -> void:
	if card_id != _history_card or not history_open():
		return
	_history_waiting = false
	_clear_history_rows()
	_history_note.visible = copies.is_empty()
	_history_note.text = "Nenhuma cópia desta carta na sua conta online."
	for copy: Variant in copies:
		if copy is Dictionary:
			_history_list.add_child(_history_row(copy as Dictionary))


func _on_trades_failed(message: String) -> void:
	if _wish_waiting != "":
		_wish_error_card = _wish_waiting
		_wish_error = message
		_wish_waiting = ""
		if _built:
			_paint_inspect()
		return
	if not history_open() or not _history_waiting:
		return
	_history_waiting = false
	_history_note.text = message
	_history_note.add_theme_color_override("font_color", UiStyle.RED)
	_history_note.visible = true


func _clear_history_rows() -> void:
	for c: Node in _history_list.get_children():
		_history_list.remove_child(c)
		c.queue_free()


## Data local (dd/mm/aaaa) de um instante Unix.
static func _date(unix: int) -> String:
	if unix <= 0:
		return "?"
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var at := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%02d/%02d/%d" % [int(at.day), int(at.month), int(at.year)]


func _history_row(copy: Dictionary) -> Control:
	var p := PanelContainer.new()
	p.name = "Copia_%d" % int(copy.get("serial_no", 0))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := UiStyle.box(LEATHER_DARK, BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(8)
	box.content_margin_left = 10
	p.add_theme_stylebox_override("panel", box)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var serial := UiStyle.label("Nº %s" % UiStyle.thousands(int(copy.get("serial_no", 0))), UiStyle.bold, 15, GOLD)
	serial.name = "Serie"
	top.add_child(serial)
	if bool(copy.get("beta", false)):
		var chip := SocialStyle.beta_chip()
		chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(chip)
	var since := UiStyle.label("Criada em %s" % _date(int(copy.get("issued_at", 0))), UiStyle.regular, 11, INK)
	since.name = "Desde"
	col.add_child(since)
	var n := int(copy.get("trades", 0))
	var traded := UiStyle.label("Nunca trocada" if n == 0 else ("Trocada 1 vez" if n == 1 else "Trocada %d vezes" % n),
		UiStyle.regular, 11, INK_SOFT if n == 0 else Color("7fd8e8"))
	traded.name = "Trocas"
	col.add_child(traded)
	if bool(copy.get("locked", false)):
		var lock_col := VBoxContainer.new()
		lock_col.alignment = BoxContainer.ALIGNMENT_CENTER
		lock_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		h.add_child(lock_col)
		var lock := LockIcon.new()
		lock.name = "Cadeado"
		lock.custom_minimum_size = Vector2(18, 22)
		lock.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		lock_col.add_child(lock)
		lock_col.add_child(UiStyle.label("RESERVADA", UiStyle.bold, 9, GOLD))
	return p


## Há sessão online? Sem ela o álbum é o de sempre (sem botão nem selo).
func social_enabled() -> bool:
	return _profile != null and bool(_profile.call("is_online"))


## Põe ou tira da vitrine a carta selecionada (só carta possuída). Sem o perfil carregado, pede o perfil antes.
func toggle_showcase() -> void:
	var cid := selected_card_id()
	if not social_enabled() or cid == "" or TcgCollection.card_count(_save_data(), cid) <= 0 or bool(_profile.get("busy")):
		return
	Sfx.ui(Sfx.CONFIRM)
	_showcase_error = ""
	_showcase_waiting = true
	if (_profile.get("profile") as Dictionary).is_empty():
		_profile.call("refresh")
	else:
		_profile.call("toggle_showcase", cid)
	if _built:
		_paint_inspect()


func showcase_error() -> String:
	return _showcase_error


func _on_profile_updated() -> void:
	_showcase_waiting = false
	_showcase_error = ""
	if _built:
		_paint_inspect()


func _on_profile_failed(message: String) -> void:
	if not _showcase_waiting:
		return
	_showcase_waiting = false
	_showcase_error = message
	if _built:
		_paint_inspect()


## Alias de compatibilidade para abrir um set específico no fichário.
func select_set(set_id: String) -> void:
	open_set(set_id)


## Volta um nível: do fichário retorna para a seleção de sets; dos sets fecha o álbum.
func back() -> void:
	_ensure_built()
	if history_open():
		close_history()
		return
	if _view_mode == "binder":
		Sfx.ui(Sfx.SELECT)
		_view_mode = "sets"
		_focused_cover_idx = maxi(0, _set_ids.find(_set_id))
		_sync_views()
		_paint_set_covers()
		focus_default()
	else:
		_emit_closed()


## Recarrega os dados do save e repinta estante, cabeçalho do set, fichário e inspeção.
func refresh() -> void:
	_ensure_built()
	if _set_ids.is_empty():
		_rebuild_set_covers()
	if _set_id == "" or TcgCollection.set_by_id(_set_id).is_empty():
		_set_id = _set_ids[0] if not _set_ids.is_empty() else ""
	_paint_set_covers()
	_rebuild_filtered_cards()
	_paint_binder_header()
	_paint_binder()
	_paint_inspect()


## Foca o elemento principal do modo atual (capa na estante ou bolso no fichário).
func focus_default() -> void:
	if not is_inside_tree():
		return
	if _view_mode == "sets" and not _cover_buttons.is_empty():
		_focused_cover_idx = clampi(_focused_cover_idx, 0, _cover_buttons.size() - 1)
		_paint_cover_highlights()
	if not _focus_pending:
		_focus_pending = true
		call_deferred("_apply_focus_default")


func _apply_focus_default() -> void:
	_focus_pending = false
	if not is_inside_tree():
		return
	if _view_mode == "sets":
		if not _cover_buttons.is_empty():
			var idx := clampi(_focused_cover_idx, 0, _cover_buttons.size() - 1)
			_focused_cover_idx = idx
			_paint_cover_highlights()
			_cover_buttons[idx].grab_focus()
		elif _sets_back_btn != null:
			_sets_back_btn.grab_focus()
		return

	if not _page_cards.is_empty():
		var s_idx := clampi(_selected_slot, 0, _page_cards.size() - 1)
		_slot_buttons[s_idx].grab_focus()
	elif _binder_back_btn != null:
		_binder_back_btn.grab_focus()


func is_set_picker_open() -> bool:
	return _view_mode == "sets"


func set_count() -> int:
	return _set_ids.size()


func current_set_id() -> String:
	return _set_id


func current_page() -> int:
	return _page


func total_pages() -> int:
	return maxi(1, ceili(float(_filtered_cards.size()) / float(PAGE_SIZE)))


func selected_card_id() -> String:
	if _selected_slot >= 0 and _selected_slot < _page_cards.size():
		return str((_page_cards[_selected_slot] as Dictionary).get("id", ""))
	return ""


func slot_count() -> int:
	return _page_cards.size()


func set_filter(mode: String) -> void:
	_ensure_built()
	var norm := mode.to_lower()
	if norm == "todos":
		norm = "all"
	elif norm == "obtidas":
		norm = "owned"
	elif norm == "faltam":
		norm = "missing"
	if not FILTER_MODES.has(norm):
		return
	if _filter != norm:
		_filter = norm
		_page = 0
		_selected_slot = 0
		Sfx.ui(Sfx.SELECT)
	refresh()
	if _view_mode == "binder":
		focus_default()


func go_page(delta: int) -> void:
	_ensure_built()
	var next := clampi(_page + delta, 0, total_pages() - 1)
	if next == _page:
		return
	_page = next
	_selected_slot = 0
	_showcase_error = ""
	Sfx.ui(Sfx.SELECT)
	refresh()
	if _view_mode == "binder":
		focus_default()


func select_slot(idx: int) -> void:
	_ensure_built()
	if idx < 0 or idx >= _page_cards.size():
		return
	if _selected_slot != idx:
		_selected_slot = idx
		_showcase_error = ""
		Sfx.ui(Sfx.SELECT)
	_paint_binder_highlights()
	_paint_inspect()
	if is_inside_tree() and _view_mode == "binder" and not _slot_buttons[idx].has_focus():
		focus_default()


# ---------------------------------------------------------------- construção

func _ensure_built() -> void:
	if _built:
		return
	_built = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_stage = Control.new()
	_stage.name = "PalcoAlbum"
	_stage.set_anchors_preset(Control.PRESET_CENTER)
	_stage.offset_left = -STAGE_SIZE.x * 0.5
	_stage.offset_top = -STAGE_SIZE.y * 0.5
	_stage.offset_right = STAGE_SIZE.x * 0.5
	_stage.offset_bottom = STAGE_SIZE.y * 0.5
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stage)

	_build_sets_view()
	_build_binder_view()
	_sync_views()


func _sync_views() -> void:
	_sets_view.visible = _view_mode == "sets"
	_binder_view.visible = _view_mode == "binder"
	queue_redraw()


func _build_sets_view() -> void:
	_sets_view = Control.new()
	_sets_view.name = "SelecaoSets"
	_sets_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sets_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_sets_view)

	var title := UiStyle.label("ÁLBUM TCG", UiStyle.bold, 22, GOLD)
	title.position = Vector2(24, 14)
	_sets_view.add_child(title)

	var sub := UiStyle.label("Selecione um set para abrir o fichário", UiStyle.regular, 10, INK_SOFT)
	sub.position = Vector2(26, 46)
	sub.size = Vector2(460, 16)
	sub.clip_text = true
	sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	_sets_view.add_child(sub)

	_sets_global_lbl = UiStyle.label("0 / 0 cartas", UiStyle.bold, 11, INK)
	_sets_global_lbl.name = "ProgressoGlobal"
	_sets_global_lbl.position = Vector2(496, 28)
	_sets_global_lbl.size = Vector2(400, 20)
	_sets_global_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_sets_global_lbl.clip_text = true
	_sets_global_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	_sets_view.add_child(_sets_global_lbl)

	_sets_back_btn = _make_back_button("Voltar", "[Esc] Voltar")
	_sets_view.add_child(_sets_back_btn)

	# Estante de madeira/couro das capas fechadas
	var shelf := Panel.new()
	shelf.name = "EstanteSets"
	shelf.position = SHELF_RECT.position
	shelf.size = SHELF_RECT.size
	shelf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_theme_stylebox_override("panel", UiStyle.box(Color("140d09"), BORDER_WOOD, 2, 0))
	_sets_view.add_child(shelf)

	var inner_frame := Panel.new()
	inner_frame.position = Vector2(8, 8)
	inner_frame.size = SHELF_RECT.size - Vector2(16, 16)
	inner_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_frame.add_theme_stylebox_override("panel", UiStyle.box(Color("19110c"), BORDER_MUTED, 1, 0))
	shelf.add_child(inner_frame)

	var plank := ColorRect.new()
	plank.position = Vector2(10, SHELF_RECT.size.y - 36.0)
	plank.size = Vector2(SHELF_RECT.size.x - 20.0, 24)
	plank.color = Color("2b1d12")
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_child(plank)

	var plank_lip := ColorRect.new()
	plank_lip.position = Vector2(10, SHELF_RECT.size.y - 38.0)
	plank_lip.size = Vector2(SHELF_RECT.size.x - 20.0, 3)
	plank_lip.color = Color("725534")
	plank_lip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shelf.add_child(plank_lip)

	_sets_scroll = ScrollContainer.new()
	_sets_scroll.name = "RolagemSets"
	_sets_scroll.position = Vector2(16, 16)
	_sets_scroll.size = Vector2(SHELF_RECT.size.x - 32.0, SHELF_RECT.size.y - 44.0)
	_sets_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_sets_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_sets_scroll.follow_focus = true
	_sets_scroll.focus_mode = Control.FOCUS_NONE
	_sets_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_sets_scroll.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	shelf.add_child(_sets_scroll)

	var hbar := _sets_scroll.get_h_scroll_bar()
	hbar.custom_minimum_size = Vector2(0, 8)
	var track := UiStyle.box(Color(0, 0, 0, 0.35), BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	track.content_margin_top = 4.0
	track.content_margin_bottom = 4.0
	for st: String in ["scroll", "scroll_focus"]:
		hbar.add_theme_stylebox_override(st, track)
	for pair: Array in [["grabber", BORDER_WOOD], ["grabber_highlight", GOLD], ["grabber_pressed", GOLD]]:
		var grab := UiStyle.box(pair[1] as Color, pair[1] as Color, 0, 0).duplicate() as StyleBoxFlat
		grab.content_margin_left = 14.0
		grab.content_margin_right = 14.0
		hbar.add_theme_stylebox_override(str(pair[0]), grab)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sets_scroll.add_child(center)

	_covers_row = HBoxContainer.new()
	_covers_row.name = "CapasSets"
	_covers_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_covers_row.add_theme_constant_override("separation", int(COVER_GAP))
	_covers_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(_covers_row)

	var footer := UiStyle.label("[A/D] Escolher set   [Enter] Abrir álbum   [Esc] Acampamento", UiStyle.bold, 11, INK_SOFT)
	footer.position = Vector2(24, 676)
	footer.size = Vector2(1008, 22)
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.clip_text = true
	footer.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	_sets_view.add_child(footer)


func _rebuild_set_covers() -> void:
	for child in _covers_row.get_children():
		_covers_row.remove_child(child)
		child.queue_free()
	_set_ids.clear()
	_cover_buttons.clear()
	_cover_widgets.clear()

	var all_sets := TcgCollection.sets()
	for idx in all_sets.size():
		var s: Dictionary = all_sets[idx] as Dictionary
		var sid := str(s.get("id", ""))
		if sid == "":
			continue
		var cover_idx := _set_ids.size()
		_set_ids.append(sid)

		var pal := _cover_palette(s, cover_idx)
		var btn := Button.new()
		btn.name = "Capa_" + sid
		btn.custom_minimum_size = COVER_SIZE
		btn.focus_mode = Control.FOCUS_ALL
		var empty_sb := StyleBoxEmpty.new()
		for st: String in ["normal", "hover", "pressed", "focus", "disabled"]:
			btn.add_theme_stylebox_override(st, empty_sb)
		_covers_row.add_child(btn)

		var root := Control.new()
		root.position = Vector2.ZERO
		root.size = COVER_SIZE
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(root)

		var shadow := ColorRect.new()
		shadow.position = Vector2(8, 10)
		shadow.size = Vector2(280, 430)
		shadow.color = Color(0, 0, 0, 0.55)
		shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		root.add_child(shadow)

		# Lombada esquerda em couro escuro com costuras e símbolo estampado
		var spine := Panel.new()
		spine.position = Vector2(2, 4)
		spine.size = Vector2(34, 432)
		spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spine.add_theme_stylebox_override("panel", UiStyle.box(pal["spine"] as Color, (pal["accent"] as Color).darkened(0.35), 2, 0))
		root.add_child(spine)

		for rib_y: float in [42.0, 50.0, 380.0, 388.0]:
			var rib := ColorRect.new()
			rib.position = Vector2(4, rib_y)
			rib.size = Vector2(26, 3)
			rib.color = pal["trim"] as Color
			rib.mouse_filter = Control.MOUSE_FILTER_IGNORE
			spine.add_child(rib)

		var spine_badge := Panel.new()
		spine_badge.position = Vector2(5, 200)
		spine_badge.size = Vector2(24, 24)
		spine_badge.clip_contents = true
		spine_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spine_badge.add_theme_stylebox_override("panel", UiStyle.box(Color("e2d8c0"), pal["accent"] as Color, 1, 0))
		spine.add_child(spine_badge)

		var spine_sym := TextureRect.new()
		spine_sym.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spine_sym.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spine_sym.position = Vector2(2, 2)
		spine_sym.size = Vector2(20, 20)
		spine_sym.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spine_sym.texture = TcgArt.load_card_texture(str(s.get("symbol", "")))
		spine_badge.add_child(spine_sym)

		# Capa frontal do fichário
		var cover_panel := Panel.new()
		cover_panel.position = Vector2(34, 4)
		cover_panel.size = Vector2(250, 432)
		cover_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var cover_box := UiStyle.box(pal["cover"] as Color, pal["accent"] as Color, 2, 0).duplicate() as StyleBoxFlat
		cover_panel.add_theme_stylebox_override("panel", cover_box)
		root.add_child(cover_panel)

		var inner_trim := Panel.new()
		inner_trim.position = Vector2(10, 10)
		inner_trim.size = Vector2(230, 412)
		inner_trim.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var trim_box := UiStyle.box(Color(0, 0, 0, 0), (pal["accent"] as Color).darkened(0.45), 1, 0).duplicate() as StyleBoxFlat
		trim_box.draw_center = false
		inner_trim.add_theme_stylebox_override("panel", trim_box)
		cover_panel.add_child(inner_trim)

		# 4 Cantoneiras metálicas douradas
		var corner_tex := TcgArt.binder_corner()
		var corner_specs: Array[Array] = [
			[Vector2(34, 4), false, false],
			[Vector2(264, 4), true, false],
			[Vector2(34, 416), false, true],
			[Vector2(264, 416), true, true],
		]
		for spec: Array in corner_specs:
			var c_rect := TextureRect.new()
			c_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			c_rect.stretch_mode = TextureRect.STRETCH_SCALE
			c_rect.position = spec[0] as Vector2
			c_rect.size = Vector2(20, 20)
			c_rect.flip_h = bool(spec[1])
			c_rect.flip_v = bool(spec[2])
			c_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			c_rect.texture = corner_tex
			root.add_child(c_rect)

		# Janela / medalhão central com o logo oficial
		var medallion := Panel.new()
		medallion.position = Vector2(50, 30)
		medallion.size = Vector2(214, 142)
		medallion.clip_contents = true
		medallion.mouse_filter = Control.MOUSE_FILTER_IGNORE
		medallion.add_theme_stylebox_override("panel", UiStyle.box(Color("ece3ce"), pal["accent"] as Color, 2, 0))
		root.add_child(medallion)

		var logo_rect := TextureRect.new()
		logo_rect.name = "LogoSet"
		logo_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		logo_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		logo_rect.position = Vector2(14, 12)
		logo_rect.size = Vector2(186, 118)
		logo_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		logo_rect.texture = TcgArt.load_card_texture(str(s.get("logo", "")))
		medallion.add_child(logo_rect)

		# Placa de identificação do set (termina em x=256 para não cruzar o fecho em x=260)
		var plaque := Panel.new()
		plaque.position = Vector2(48, 186)
		plaque.size = Vector2(208, 98)
		plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plaque.add_theme_stylebox_override("panel", UiStyle.box(Color(0.05, 0.04, 0.04, 0.72), (pal["accent"] as Color).darkened(0.25), 1, 0))
		root.add_child(plaque)

		var ptcgo := str(s.get("ptcgo_code", ""))
		var name_w := 142.0 if ptcgo != "" else 188.0
		var set_name_lbl := UiStyle.label(str(s.get("name", sid)), UiStyle.bold, 20, GOLD)
		set_name_lbl.position = Vector2(10, 8)
		set_name_lbl.size = Vector2(name_w, 26)
		set_name_lbl.clip_text = true
		set_name_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
		plaque.add_child(set_name_lbl)

		if ptcgo != "":
			var code_badge := PanelContainer.new()
			code_badge.position = Vector2(156, 10)
			code_badge.size = Vector2(42, 22)
			code_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var cb_style := UiStyle.box(pal["spine"] as Color, pal["accent"] as Color, 1, 0).duplicate() as StyleBoxFlat
			cb_style.content_margin_left = 4
			cb_style.content_margin_right = 4
			cb_style.content_margin_top = 2
			cb_style.content_margin_bottom = 2
			code_badge.add_theme_stylebox_override("panel", cb_style)
			plaque.add_child(code_badge)

			var code_lbl := UiStyle.label(ptcgo, UiStyle.bold, 10, INK)
			code_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			code_lbl.clip_text = true
			code_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
			code_badge.add_child(code_lbl)

		var rel_year := str(s.get("release_date", "")).left(4)
		var series_str := str(s.get("series", ""))
		var meta_line := ("%s · %s" % [series_str, rel_year]) if rel_year != "" else series_str
		var meta_lbl := UiStyle.label(meta_line, UiStyle.regular, 10, INK)
		meta_lbl.position = Vector2(10, 40)
		meta_lbl.size = Vector2(188, 16)
		meta_lbl.clip_text = true
		meta_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
		plaque.add_child(meta_lbl)

		var raw_cards: Variant = s.get("cards", [])
		var stotal := int(s.get("total", (raw_cards as Array).size() if raw_cards is Array else 0))
		var printed := int(s.get("printed_total", 0))
		var total_desc := ("%d cartas (%d base)" % [stotal, printed]) if (printed > 0 and printed != stotal) else ("%d cartas no set" % stotal)
		var desc_lbl := UiStyle.label(total_desc, UiStyle.regular, 9, INK_SOFT)
		desc_lbl.position = Vector2(10, 64)
		desc_lbl.size = Vector2(188, 16)
		desc_lbl.clip_text = true
		desc_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
		plaque.add_child(desc_lbl)

		# Progresso e selo de conclusão na capa
		var prog_lbl := UiStyle.label("0 / %d cartas" % stotal, UiStyle.bold, 11, INK)
		prog_lbl.position = Vector2(50, 304)
		prog_lbl.size = Vector2(150, 18)
		prog_lbl.clip_text = true
		prog_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
		root.add_child(prog_lbl)

		var pct_lbl := UiStyle.label("0%", UiStyle.bold, 11, GOLD)
		pct_lbl.position = Vector2(204, 304)
		pct_lbl.size = Vector2(60, 18)
		pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		root.add_child(pct_lbl)

		var bar_track := Panel.new()
		bar_track.position = Vector2(50, 328)
		bar_track.size = Vector2(214, 10)
		bar_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_track.add_theme_stylebox_override("panel", UiStyle.box(Color("0b0806"), BORDER_WOOD, 1, 0))
		root.add_child(bar_track)

		var bar_fill := ColorRect.new()
		bar_fill.position = Vector2(1, 1)
		bar_fill.size = Vector2(0, 8)
		bar_fill.color = GOLD
		bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar_track.add_child(bar_fill)

		var crown_row := HBoxContainer.new()
		crown_row.position = Vector2(50, 348)
		crown_row.size = Vector2(214, 26)
		crown_row.alignment = BoxContainer.ALIGNMENT_CENTER
		crown_row.add_theme_constant_override("separation", 6)
		crown_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crown_row.visible = false
		root.add_child(crown_row)

		var crown_icon := TextureRect.new()
		crown_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		crown_icon.stretch_mode = TextureRect.STRETCH_SCALE
		crown_icon.custom_minimum_size = Vector2(28, 24)
		crown_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		crown_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crown_icon.texture = TcgArt.complete_crown()
		crown_row.add_child(crown_icon)
		crown_row.add_child(UiStyle.label("COMPLETO", UiStyle.bold, 11, GOLD))

		var prompt_lbl := UiStyle.label("ABRIR ÁLBUM >", UiStyle.bold, 11, INK_SOFT)
		prompt_lbl.position = Vector2(50, 386)
		prompt_lbl.size = Vector2(214, 22)
		prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prompt_lbl.clip_text = true
		prompt_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
		root.add_child(prompt_lbl)

		# Fecho lateral de couro com botão metálico na borda direita
		var clasp := TextureRect.new()
		clasp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		clasp.stretch_mode = TextureRect.STRETCH_SCALE
		clasp.position = Vector2(260, 193)
		clasp.size = Vector2(36, 56)
		clasp.mouse_filter = Control.MOUSE_FILTER_IGNORE
		clasp.texture = TcgArt.binder_clasp()
		root.add_child(clasp)

		btn.pressed.connect(open_set.bind(sid))
		btn.focus_entered.connect(func() -> void:
			_focused_cover_idx = cover_idx
			_paint_cover_highlights())
		btn.mouse_entered.connect(func() -> void:
			_hovered_cover_idx = cover_idx
			_paint_cover_highlights())
		btn.mouse_exited.connect(func() -> void:
			if _hovered_cover_idx == cover_idx:
				_hovered_cover_idx = -1
				_paint_cover_highlights())

		_cover_buttons.append(btn)
		_cover_widgets.append({
			"set_id": sid,
			"root": root,
			"cover_box": cover_box,
			"cover_col": pal["cover"] as Color,
			"cover_hi": pal["cover_hi"] as Color,
			"accent_col": pal["accent"] as Color,
			"prog": prog_lbl,
			"pct": pct_lbl,
			"bar_fill": bar_fill,
			"bar_max_w": 212.0,
			"crown": crown_row,
			"prompt": prompt_lbl,
			"key_num": cover_idx + 1,
		})


func _build_binder_view() -> void:
	_binder_view = Control.new()
	_binder_view.name = "FicharioSet"
	_binder_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_binder_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_binder_view)

	# Cabeçalho limpo do Set (sem tabs de sets)
	var sym_frame := Panel.new()
	sym_frame.position = Vector2(24, 16)
	sym_frame.size = Vector2(44, 44)
	sym_frame.clip_contents = true
	sym_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sym_frame.add_theme_stylebox_override("panel", UiStyle.box(Color("e2d8c0"), GOLD, 2, 0))
	_binder_view.add_child(sym_frame)

	_binder_header_sym = TextureRect.new()
	_binder_header_sym.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_binder_header_sym.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_binder_header_sym.position = Vector2(4, 4)
	_binder_header_sym.size = Vector2(36, 36)
	_binder_header_sym.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sym_frame.add_child(_binder_header_sym)

	_binder_header_name = UiStyle.label("", UiStyle.bold, 20, GOLD)
	_binder_header_name.name = "NomeSetAberto"
	_binder_header_name.position = Vector2(78, 12)
	_binder_header_name.size = Vector2(562, 26)
	_binder_header_name.clip_text = true
	_binder_header_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	_binder_view.add_child(_binder_header_name)

	_binder_header_sub = UiStyle.label("", UiStyle.regular, 10, INK_SOFT)
	_binder_header_sub.name = "ResumoSetAberto"
	_binder_header_sub.position = Vector2(78, 40)
	_binder_header_sub.size = Vector2(562, 16)
	_binder_header_sub.clip_text = true
	_binder_header_sub.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	_binder_view.add_child(_binder_header_sub)

	var track := ColorRect.new()
	track.position = Vector2(78, 60)
	track.size = Vector2(320, 5)
	track.color = POCKET_EMPTY
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_binder_view.add_child(track)

	_binder_header_bar = ColorRect.new()
	_binder_header_bar.position = Vector2.ZERO
	_binder_header_bar.size = Vector2(0, 5)
	_binder_header_bar.color = GOLD
	_binder_header_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	track.add_child(_binder_header_bar)

	var filters := HBoxContainer.new()
	filters.name = "Filtros"
	filters.position = Vector2(656, 22)
	filters.size = Vector2(244, 36)
	filters.add_theme_constant_override("separation", 6)
	_binder_view.add_child(filters)

	for mode: String in FILTER_MODES:
		var fb := Button.new()
		fb.name = "Filtro_" + mode
		fb.text = str(FILTER_LABELS[mode])
		fb.custom_minimum_size = Vector2(76, 34)
		fb.focus_mode = Control.FOCUS_NONE
		fb.add_theme_font_override("font", UiStyle.bold)
		fb.add_theme_font_size_override("font_size", 10)
		fb.pressed.connect(set_filter.bind(mode))
		filters.add_child(fb)
		_filter_buttons[mode] = fb

	_binder_back_btn = _make_back_button("VoltarSets", "[Esc] Sets")
	_binder_view.add_child(_binder_back_btn)

	_build_binder()
	_build_inspect()


func _make_back_button(node_name: String, label_text: String) -> Button:
	var b := Button.new()
	b.name = node_name
	b.text = label_text
	b.position = Vector2(912, 22)
	b.size = Vector2(120, 34)
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", 11)
	b.pressed.connect(back)
	for st: String in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(st, UiStyle.box(Color("3a2a16"), GOLD, 2, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("523a1e"), GOLD, 2, 0))
	for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(fc, GOLD)
	return b


func _build_binder() -> void:
	var binder := Panel.new()
	binder.name = "Fichario"
	binder.position = BINDER_RECT.position
	binder.size = BINDER_RECT.size
	binder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	binder.add_theme_stylebox_override("panel", UiStyle.box(LEATHER, BORDER_WOOD, 2, 0))
	_binder_view.add_child(binder)

	var inner := Panel.new()
	inner.position = Vector2(44, 10)
	inner.size = Vector2(BINDER_RECT.size.x - 54.0, BINDER_RECT.size.y - 20.0)
	inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner.add_theme_stylebox_override("panel", UiStyle.box(PAGE_BG, BORDER_MUTED, 2, 0))
	binder.add_child(inner)

	var spine := ColorRect.new()
	spine.position = Vector2(2, 2)
	spine.size = Vector2(42, BINDER_RECT.size.y - 4.0)
	spine.color = LEATHER_DARK
	spine.mouse_filter = Control.MOUSE_FILTER_IGNORE
	binder.add_child(spine)

	var seam := ColorRect.new()
	seam.position = Vector2(40, 2)
	seam.size = Vector2(2, BINDER_RECT.size.y - 4.0)
	seam.color = BORDER_MUTED
	seam.mouse_filter = Control.MOUSE_FILTER_IGNORE
	binder.add_child(seam)

	var ring_tex := TcgArt.binder_ring()
	for r_idx in 4:
		var ring := TextureRect.new()
		ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ring.stretch_mode = TextureRect.STRETCH_SCALE
		ring.position = Vector2(12, 94 + r_idx * 136)
		ring.size = Vector2(36, 24)
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ring.texture = ring_tex
		binder.add_child(ring)

	_binder_title = UiStyle.label("", UiStyle.bold, 12, GOLD)
	_binder_title.position = Vector2(64, 18)
	_binder_title.size = Vector2(330, 18)
	_binder_title.clip_text = true
	_binder_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	binder.add_child(_binder_title)

	_binder_count = UiStyle.label("", UiStyle.regular, 10, INK_SOFT)
	_binder_count.position = Vector2(394, 20)
	_binder_count.size = Vector2(192, 16)
	_binder_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	binder.add_child(_binder_count)

	_grid = GridContainer.new()
	_grid.name = "GradeCartas"
	_grid.columns = 3
	_grid.position = Vector2(64, 44)
	_grid.size = Vector2(522, 518)
	_grid.add_theme_constant_override("h_separation", int(POCKET_GAP.x))
	_grid.add_theme_constant_override("v_separation", int(POCKET_GAP.y))
	binder.add_child(_grid)

	for i in PAGE_SIZE:
		_build_pocket(i)

	_empty_label = UiStyle.label("", UiStyle.regular, 12, INK_SOFT, true)
	_empty_label.name = "EstadoVazio"
	_empty_label.position = Vector2(84, 240)
	_empty_label.size = Vector2(482, 110)
	_empty_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_empty_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_empty_label.visible = false
	binder.add_child(_empty_label)

	var footer_y := BINDER_RECT.size.y - 44.0
	_prev_btn = Button.new()
	_prev_btn.name = "Anterior"
	_prev_btn.text = "[Q] < Anterior"
	_prev_btn.position = Vector2(64, footer_y)
	_prev_btn.size = Vector2(148, 30)
	_prev_btn.focus_mode = Control.FOCUS_NONE
	_prev_btn.add_theme_font_override("font", UiStyle.bold)
	_prev_btn.add_theme_font_size_override("font_size", 10)
	_prev_btn.pressed.connect(go_page.bind(-1))
	binder.add_child(_prev_btn)

	_page_label = UiStyle.label("Página 1 / 1", UiStyle.bold, 12, INK)
	_page_label.name = "Pagina"
	_page_label.position = Vector2(216, footer_y + 4.0)
	_page_label.size = Vector2(218, 22)
	_page_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	binder.add_child(_page_label)

	_next_btn = Button.new()
	_next_btn.name = "Proxima"
	_next_btn.text = "Próxima > [E]"
	_next_btn.position = Vector2(438, footer_y)
	_next_btn.size = Vector2(148, 30)
	_next_btn.focus_mode = Control.FOCUS_NONE
	_next_btn.add_theme_font_override("font", UiStyle.bold)
	_next_btn.add_theme_font_size_override("font_size", 10)
	_next_btn.pressed.connect(go_page.bind(1))
	binder.add_child(_next_btn)


func _build_pocket(i: int) -> void:
	var btn := Button.new()
	btn.name = "Slot_%d" % i
	btn.custom_minimum_size = POCKET_SIZE
	btn.focus_mode = Control.FOCUS_ALL

	var box := UiStyle.box(POCKET_EMPTY, BORDER_MUTED, 2, 0).duplicate() as StyleBoxFlat
	for st: String in ["normal", "hover", "pressed", "disabled"]:
		btn.add_theme_stylebox_override(st, box)
	var focus_ring := StyleBoxFlat.new()
	focus_ring.draw_center = false
	focus_ring.border_color = GOLD
	focus_ring.set_border_width_all(2)
	btn.add_theme_stylebox_override("focus", focus_ring)

	var wrap := Panel.new()
	wrap.position = Vector2(31, 6)
	wrap.size = Vector2(104, 136)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_theme_stylebox_override("panel", UiStyle.box(POCKET_EMPTY, BORDER_MUTED, 1, 0))
	btn.add_child(wrap)

	var card_tex := TextureRect.new()
	card_tex.position = Vector2(2, 2)
	card_tex.size = Vector2(100, 132)
	card_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	card_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	card_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = CARD_FX
	mat.set_shader_parameter("pixel_grid", 48.0)
	card_tex.material = mat
	wrap.add_child(card_tex)

	var empty_box := Control.new()
	empty_box.position = Vector2(2, 2)
	empty_box.size = Vector2(100, 132)
	empty_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wrap.add_child(empty_box)

	var sil := TextureRect.new()
	sil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sil.stretch_mode = TextureRect.STRETCH_SCALE
	sil.position = Vector2(34, 38)
	sil.size = Vector2(32, 32)
	sil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sil.texture = TcgArt.empty_slot_icon()
	empty_box.add_child(sil)

	var q_lbl := UiStyle.label("???", UiStyle.bold, 11, Color("6e5a44"))
	q_lbl.position = Vector2(0, 78)
	q_lbl.size = Vector2(100, 18)
	q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_box.add_child(q_lbl)

	# Desejada (online): a estrela toma o lugar da silhueta e o "???" vira "DESEJADA".
	var star := WishIcon.new()
	star.name = "Desejo"
	star.position = Vector2(30, 30)
	star.size = Vector2(40, 40)
	star.visible = false
	empty_box.add_child(star)

	var badge := PanelContainer.new()
	badge.position = Vector2(124, 8)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge_box := UiStyle.box(LEATHER_DARK, GOLD, 1, 0).duplicate() as StyleBoxFlat
	badge_box.content_margin_left = 4
	badge_box.content_margin_right = 4
	badge_box.content_margin_top = 1
	badge_box.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", badge_box)
	badge.visible = false
	btn.add_child(badge)

	var badge_lbl := UiStyle.label("x1", UiStyle.bold, 9, GOLD)
	badge.add_child(badge_lbl)

	# Cadeado (trocas online): cópia oferecida numa proposta aberta.
	var lock_box := PanelContainer.new()
	lock_box.name = "Cadeado"
	lock_box.position = Vector2(6, 8)
	lock_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lock_style := UiStyle.box(LEATHER_DARK, GOLD, 1, 0).duplicate() as StyleBoxFlat
	lock_style.set_content_margin_all(3)
	lock_box.add_theme_stylebox_override("panel", lock_style)
	var lock := LockIcon.new()
	lock.custom_minimum_size = Vector2(14, 17)
	lock_box.add_child(lock)
	lock_box.visible = false
	btn.add_child(lock_box)

	var num_lbl := UiStyle.label("#001", UiStyle.regular, 9, INK_SOFT)
	num_lbl.position = Vector2(6, 145)
	num_lbl.size = Vector2(36, 16)
	btn.add_child(num_lbl)

	var r_icon := TextureRect.new()
	r_icon.position = Vector2(43, 145)
	r_icon.size = Vector2(14, 14)
	r_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(r_icon)

	var nm_lbl := UiStyle.label("???", UiStyle.bold, 9, INK)
	nm_lbl.position = Vector2(61, 145)
	nm_lbl.size = Vector2(97, 16)
	nm_lbl.clip_text = true
	nm_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	btn.add_child(nm_lbl)

	btn.pressed.connect(select_slot.bind(i))
	btn.focus_entered.connect(select_slot.bind(i))
	btn.mouse_entered.connect(func() -> void:
		_hovered_slot = i
		if i < _page_cards.size():
			_paint_binder_highlights())
	btn.mouse_exited.connect(func() -> void:
		if _hovered_slot == i:
			_hovered_slot = -1
			_paint_binder_highlights())

	_grid.add_child(btn)
	_slot_buttons.append(btn)
	_slot_styles.append(box)
	_slot_cards_wrap.append(wrap)
	_slot_tex_rects.append(card_tex)
	_slot_mats.append(mat)
	_slot_empty_boxes.append(empty_box)
	_slot_num_labels.append(num_lbl)
	_slot_rarity_icons.append(r_icon)
	_slot_name_labels.append(nm_lbl)
	_slot_count_badges.append(badge)
	_slot_count_labels.append(badge_lbl)
	_slot_locks.append(lock_box)
	_slot_wish_icons.append(star)
	_slot_silhouettes.append(sil)
	_slot_q_labels.append(q_lbl)


func _build_inspect() -> void:
	var panel := Panel.new()
	panel.name = "Inspecao"
	panel.position = INSPECT_RECT.position
	panel.size = INSPECT_RECT.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_inspect_box = UiStyle.box(LEATHER, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	_inspect_box.border_width_top = 4
	panel.add_theme_stylebox_override("panel", _inspect_box)
	_binder_view.add_child(panel)

	var stage_x := (INSPECT_RECT.size.x - PREVIEW_SIZE.x) * 0.5
	var shadow := ColorRect.new()
	shadow.position = Vector2(stage_x + 5.0, 25.0)
	shadow.size = PREVIEW_SIZE
	shadow.color = Color(0, 0, 0, 0.45)
	shadow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(shadow)

	_preview_frame = Panel.new()
	_preview_frame.position = Vector2(stage_x, 20.0)
	_preview_frame.size = PREVIEW_SIZE
	_preview_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_frame_box = UiStyle.box(POCKET_EMPTY, BORDER_WOOD, 2, 0).duplicate() as StyleBoxFlat
	_preview_frame.add_theme_stylebox_override("panel", _preview_frame_box)
	panel.add_child(_preview_frame)

	_preview_card = TextureRect.new()
	_preview_card.name = "CartaGrande"
	_preview_card.position = Vector2(4, 4)
	_preview_card.size = PREVIEW_SIZE - Vector2(8, 8)
	_preview_card.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_preview_card.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_preview_card.mouse_filter = Control.MOUSE_FILTER_PASS
	_preview_mat = ShaderMaterial.new()
	_preview_mat.shader = CARD_FX
	_preview_mat.set_shader_parameter("pixel_grid", 64.0)
	_preview_card.material = _preview_mat
	_preview_card.mouse_entered.connect(func() -> void: _preview_hovered = true)
	_preview_card.mouse_exited.connect(func() -> void: _preview_hovered = false)
	_preview_frame.add_child(_preview_card)

	_preview_empty = Control.new()
	_preview_empty.position = Vector2(4, 4)
	_preview_empty.size = PREVIEW_SIZE - Vector2(8, 8)
	_preview_empty.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_preview_frame.add_child(_preview_empty)

	var back_art := TextureRect.new()
	back_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	back_art.position = Vector2(24, 34)
	back_art.size = Vector2(168, 238)
	back_art.modulate = Color(0.55, 0.55, 0.65, 0.55)
	back_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	back_art.texture = TcgArt.card_back()
	_preview_empty.add_child(back_art)

	var lock_badge := PanelContainer.new()
	lock_badge.position = Vector2(42, 134)
	lock_badge.size = Vector2(132, 34)
	lock_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lb_style := UiStyle.box(Color(0.05, 0.04, 0.03, 0.9), BORDER_MUTED, 1, 0).duplicate() as StyleBoxFlat
	lb_style.set_content_margin_all(4)
	lock_badge.add_theme_stylebox_override("panel", lb_style)
	_preview_empty.add_child(lock_badge)

	var lb_row := HBoxContainer.new()
	lb_row.alignment = BoxContainer.ALIGNMENT_CENTER
	lb_row.add_theme_constant_override("separation", 6)
	lb_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_badge.add_child(lb_row)

	var lock_icon := TextureRect.new()
	lock_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock_icon.custom_minimum_size = Vector2(20, 20)
	lock_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lock_icon.texture = TcgArt.empty_slot_icon()
	lb_row.add_child(lock_icon)
	_preview_badge_icon = lock_icon
	_preview_badge_star = WishIcon.new()
	_preview_badge_star.name = "DesejoGrande"
	_preview_badge_star.custom_minimum_size = Vector2(20, 20)
	_preview_badge_star.visible = false
	lb_row.add_child(_preview_badge_star)
	_preview_badge_label = UiStyle.label("NÃO OBTIDA", UiStyle.bold, 10, INK_SOFT)
	_preview_badge_label.name = "SeloCartaVazia"
	lb_row.add_child(_preview_badge_label)

	var info_x := 20.0
	var info_w := INSPECT_RECT.size.x - 40.0

	_info_name = UiStyle.label("", UiStyle.bold, 18, GOLD)
	_info_name.name = "CartaNome"
	_info_name.position = Vector2(info_x, 346)
	_info_name.size = Vector2(info_w, 26)
	_info_name.clip_text = true
	_info_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	panel.add_child(_info_name)

	_info_num = UiStyle.label("", UiStyle.regular, 10, INK_SOFT)
	_info_num.name = "CartaNumero"
	_info_num.position = Vector2(info_x, 376)
	_info_num.size = Vector2(info_w, 16)
	_info_num.clip_text = true
	_info_num.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	panel.add_child(_info_num)

	_rarity_panel = PanelContainer.new()
	_rarity_panel.position = Vector2(info_x, 402)
	_rarity_panel.size = Vector2(info_w, 34)
	_rarity_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rarity_box = UiStyle.box(LEATHER_DARK, BORDER_WOOD, 1, 0).duplicate() as StyleBoxFlat
	_rarity_box.content_margin_left = 8
	_rarity_box.content_margin_right = 8
	_rarity_box.content_margin_top = 4
	_rarity_box.content_margin_bottom = 4
	_rarity_panel.add_theme_stylebox_override("panel", _rarity_box)
	panel.add_child(_rarity_panel)

	var r_row := HBoxContainer.new()
	r_row.add_theme_constant_override("separation", 8)
	r_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rarity_panel.add_child(r_row)

	_rarity_icon = TextureRect.new()
	_rarity_icon.custom_minimum_size = Vector2(20, 20)
	_rarity_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rarity_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_rarity_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_rarity_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r_row.add_child(_rarity_icon)

	_rarity_label = UiStyle.label("", UiStyle.bold, 11, INK)
	_rarity_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rarity_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_rarity_label.clip_text = true
	_rarity_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	r_row.add_child(_rarity_label)

	_info_set = UiStyle.label("", UiStyle.regular, 10, INK)
	_info_set.position = Vector2(info_x, 448)
	_info_set.size = Vector2(info_w, 16)
	_info_set.clip_text = true
	_info_set.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	panel.add_child(_info_set)

	_info_artist = UiStyle.label("", UiStyle.regular, 10, INK_SOFT)
	_info_artist.position = Vector2(info_x, 468)
	_info_artist.size = Vector2(info_w, 16)
	_info_artist.clip_text = true
	_info_artist.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	panel.add_child(_info_artist)

	_status_panel = PanelContainer.new()
	_status_panel.position = Vector2(info_x, 498)
	_status_panel.size = Vector2(info_w, 58)
	_status_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_box = UiStyle.box(POCKET_EMPTY, BORDER_MUTED, 2, 0).duplicate() as StyleBoxFlat
	_status_box.set_content_margin_all(10)
	_status_panel.add_theme_stylebox_override("panel", _status_box)
	panel.add_child(_status_panel)

	_status_label = UiStyle.label("", UiStyle.bold, 10, INK_SOFT, true)
	_status_label.name = "CartaEstado"
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_status_panel.add_child(_status_label)

	# Vitrine (online): o botão fica sob o estado da carta, que encolhe para dar lugar a ele.
	_showcase_btn = Button.new()
	_showcase_btn.name = "BotaoVitrine"
	_showcase_btn.position = Vector2(info_x, 548)
	_showcase_btn.size = Vector2(info_w, 30)
	_showcase_btn.focus_mode = Control.FOCUS_NONE
	_showcase_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_showcase_btn.add_theme_font_override("font", UiStyle.bold)
	_showcase_btn.add_theme_font_size_override("font_size", 11)
	for st: String in ["normal", "pressed", "focus"]:
		_showcase_btn.add_theme_stylebox_override(st, UiStyle.box(Color("3a2a16"), GOLD, 2, 0))
	_showcase_btn.add_theme_stylebox_override("hover", UiStyle.box(Color("523a1e"), GOLD, 2, 0))
	_showcase_btn.add_theme_stylebox_override("disabled", UiStyle.box(Color("221810"), BORDER_MUTED, 2, 0))
	for fc: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		_showcase_btn.add_theme_color_override(fc, INK)
	_showcase_btn.add_theme_color_override("font_hover_color", GOLD)
	_showcase_btn.add_theme_color_override("font_disabled_color", Color("8a7962"))
	_showcase_btn.pressed.connect(toggle_showcase)
	_showcase_btn.visible = false
	panel.add_child(_showcase_btn)

	# Cópias e trocas (online): divide a linha com o botão da vitrine.
	_history_btn = Button.new()
	_history_btn.name = "BotaoHistorico"
	_history_btn.text = "Cópias e trocas   [H]"
	_history_btn.position = Vector2(info_x, 548)
	_history_btn.size = Vector2(info_w, 30)
	_history_btn.focus_mode = Control.FOCUS_NONE
	_history_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_history_btn.add_theme_font_override("font", UiStyle.bold)
	_history_btn.add_theme_font_size_override("font_size", 11)
	for st: String in ["normal", "pressed", "focus"]:
		_history_btn.add_theme_stylebox_override(st, UiStyle.box(Color("3a2a16"), BORDER_WOOD, 2, 0))
	_history_btn.add_theme_stylebox_override("hover", UiStyle.box(Color("523a1e"), GOLD, 2, 0))
	for fc: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		_history_btn.add_theme_color_override(fc, INK)
	_history_btn.add_theme_color_override("font_hover_color", GOLD)
	_history_btn.pressed.connect(open_history)
	_history_btn.visible = false
	panel.add_child(_history_btn)

	# Desejar (online): na carta que falta, o mesmo lugar e a mesma tecla de "Cópias e trocas".
	_wish_btn = Button.new()
	_wish_btn.name = "BotaoDesejo"
	_wish_btn.position = Vector2(info_x, 548)
	_wish_btn.size = Vector2(info_w, 30)
	_wish_btn.focus_mode = Control.FOCUS_NONE
	_wish_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_wish_btn.add_theme_font_override("font", UiStyle.bold)
	_wish_btn.add_theme_font_size_override("font_size", 11)
	_wish_btn.add_theme_stylebox_override("hover", UiStyle.box(Color("523a1e"), GOLD, 2, 0))
	_wish_btn.add_theme_stylebox_override("disabled", UiStyle.box(Color("221810"), BORDER_MUTED, 2, 0))
	for fc: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		_wish_btn.add_theme_color_override(fc, INK)
	_wish_btn.add_theme_color_override("font_hover_color", GOLD)
	_wish_btn.add_theme_color_override("font_disabled_color", Color("8a7962"))
	_wish_btn.pressed.connect(toggle_wish)
	_wish_btn.visible = false
	panel.add_child(_wish_btn)

	# Selo das cartas vindas do vínculo beta (decisão D9), colado no canto da carta grande.
	_beta_badge = PanelContainer.new()
	_beta_badge.name = "SeloBeta"
	_beta_badge.position = Vector2(stage_x + PREVIEW_SIZE.x - 52.0, 10.0)
	_beta_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var beta_box := UiStyle.box(Color("7fd8e8"), Color("12303a"), 2, 0).duplicate() as StyleBoxFlat
	beta_box.content_margin_left = 7
	beta_box.content_margin_right = 7
	beta_box.content_margin_top = 2
	beta_box.content_margin_bottom = 2
	_beta_badge.add_theme_stylebox_override("panel", beta_box)
	_beta_badge.add_child(UiStyle.label("BETA", UiStyle.bold, 11, Color("0b1d24")))
	_beta_badge.visible = false
	panel.add_child(_beta_badge)

	var hint := UiStyle.label("WASD/Setas Navegar · Q/E Página · F Filtro · Esc Sets", UiStyle.regular, 8, Color("8a7962"))
	hint.position = Vector2(info_x, 586)
	hint.size = Vector2(info_w, 14)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.clip_text = true
	hint.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	panel.add_child(hint)
	_build_history()


## "Cópias e trocas": por cima do painel de inspeção, com a lista das cópias da carta selecionada.
func _build_history() -> void:
	_history = Panel.new()
	_history.name = "HistoricoCopias"
	_history.position = INSPECT_RECT.position
	_history.size = INSPECT_RECT.size
	_history.mouse_filter = Control.MOUSE_FILTER_STOP
	var box := UiStyle.box(LEATHER, GOLD.darkened(0.35), 2, 0).duplicate() as StyleBoxFlat
	box.border_width_top = 4
	_history.add_theme_stylebox_override("panel", box)
	_history.visible = false
	_binder_view.add_child(_history)
	var w := INSPECT_RECT.size.x - 40.0
	var head := UiStyle.label("CÓPIAS E TROCAS", UiStyle.bold, 16, GOLD)
	head.position = Vector2(20, 18)
	_history.add_child(head)
	_history_title = UiStyle.label("", UiStyle.bold, 12, INK)
	_history_title.name = "HistoricoCarta"
	_history_title.position = Vector2(20, 44)
	_history_title.size = Vector2(w, 18)
	_history_title.clip_text = true
	_history_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_history.add_child(_history_title)
	var about := UiStyle.label("Cada cópia tem um número de série único. Numa troca sai a de número mais alto que não esteja na vitrine.",
		UiStyle.regular, 10, INK_SOFT, true)
	about.name = "HistoricoExplica"
	about.position = Vector2(20, 66)
	about.size = Vector2(w, 44)
	_history.add_child(about)
	# Folga entre o texto (até 3 linhas) e o primeiro cartão de cópia.
	_history_scroll = ScrollContainer.new()
	_history_scroll.name = "RolagemHistorico"
	_history_scroll.position = Vector2(20, 124)
	_history_scroll.size = Vector2(w, 422)
	_history_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_history.add_child(_history_scroll)
	_history_list = VBoxContainer.new()
	_history_list.name = "ListaCopias"
	_history_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_history_list.add_theme_constant_override("separation", 6)
	_history_scroll.add_child(_history_list)
	_history_note = UiStyle.label("", UiStyle.bold, 11, INK_SOFT, true)
	_history_note.name = "HistoricoAviso"
	_history_note.position = Vector2(20, 128)
	_history_note.size = Vector2(w, 60)
	_history.add_child(_history_note)
	_history_close = Button.new()
	_history_close.name = "FecharHistorico"
	_history_close.text = "Fechar   [H · Esc]"
	_history_close.position = Vector2(20, 556)
	_history_close.size = Vector2(w, 34)
	_history_close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_history_close.add_theme_font_override("font", UiStyle.bold)
	_history_close.add_theme_font_size_override("font_size", 11)
	_history_close.add_theme_stylebox_override("normal", UiStyle.box(Color("3a2a16"), BORDER_WOOD, 2, 0))
	_history_close.add_theme_stylebox_override("hover", UiStyle.box(Color("523a1e"), GOLD, 2, 0))
	_history_close.add_theme_stylebox_override("pressed", UiStyle.box(Color("2a1e10"), GOLD, 2, 0))
	_history_close.add_theme_stylebox_override("focus", SocialStyle.ring())
	for fc: String in ["font_color", "font_pressed_color", "font_focus_color"]:
		_history_close.add_theme_color_override(fc, INK)
	_history_close.add_theme_color_override("font_hover_color", GOLD)
	_history_close.pressed.connect(func() -> void:
		Sfx.ui(Sfx.BACK)
		close_history())
	_history.add_child(_history_close)


# ---------------------------------------------------------------- dados & pintura

func _save_data() -> Dictionary:
	var save := get_node_or_null("/root/SaveGame")
	if save and save.has_method("data"):
		var d: Variant = save.call("data")
		if d is Dictionary:
			return d as Dictionary
	return {}


func _cover_palette(s: Dictionary, fallback_idx: int) -> Dictionary:
	var sid := str(s.get("id", ""))
	var series := str(s.get("series", ""))
	if sid == "base1" or series == "Base":
		return {
			"cover": Color("19243d"),
			"cover_hi": Color("233357"),
			"spine": Color("10182b"),
			"accent": Color("d9a432"),
			"trim": Color("b83535"),
		}
	if sid == "sv3pt5" or series == "Scarlet & Violet":
		return {
			"cover": Color("2a162c"),
			"cover_hi": Color("3b1e3d"),
			"spine": Color("1a0d1c"),
			"accent": Color("e05368"),
			"trim": Color("ffd23f"),
		}
	var pick_idx := posmod(sid.hash() + fallback_idx, EXTRA_COVER_PALETTES.size())
	return EXTRA_COVER_PALETTES[pick_idx] as Dictionary


func _paint_set_covers() -> void:
	var save := _save_data()
	var total := TcgCollection.total_cards()
	var owned := TcgCollection.owned_total(save)
	var tcg_dict: Variant = save.get("tcg", {})
	var chests := int((tcg_dict as Dictionary).get("chests_opened", 0)) if tcg_dict is Dictionary else 0
	var base_summary := "%d / %d cartas · %d sets" % [owned, total, _set_ids.size()]
	_sets_global_lbl.text = (base_summary + " · %d baús" % chests) if chests > 0 else base_summary

	for w in _cover_widgets:
		var sid := str(w["set_id"])
		var s := TcgCollection.set_by_id(sid)
		var raw_cards: Variant = s.get("cards", [])
		var stotal := int(s.get("total", (raw_cards as Array).size() if raw_cards is Array else 0))
		var sowned := TcgCollection.owned_in_set(save, sid)
		var pct := int(round(100.0 * float(sowned) / float(maxi(1, stotal))))
		var complete := stotal > 0 and sowned >= stotal

		(w["prog"] as Label).text = "%d / %d cartas" % [sowned, stotal]
		var pct_lbl := w["pct"] as Label
		pct_lbl.text = "%d%%" % pct
		pct_lbl.add_theme_color_override("font_color", UiStyle.GREEN if complete else GOLD)

		var bar := w["bar_fill"] as ColorRect
		var frac := clampf(float(sowned) / float(maxi(1, stotal)), 0.0, 1.0)
		bar.size.x = float(w["bar_max_w"]) * frac
		bar.color = UiStyle.GREEN if complete else GOLD

		(w["crown"] as Control).visible = complete

	_paint_cover_highlights()


func _paint_cover_highlights() -> void:
	for i in _cover_widgets.size():
		var w := _cover_widgets[i]
		var active := i == _focused_cover_idx or i == _hovered_cover_idx
		var root := w["root"] as Control
		root.position.y = -4.0 if active else 0.0
		var box := w["cover_box"] as StyleBoxFlat
		box.bg_color = (w["cover_hi"] as Color) if active else (w["cover_col"] as Color)
		box.border_color = GOLD if active else (w["accent_col"] as Color)
		box.set_border_width_all(3 if active else 2)
		var prompt := w["prompt"] as Label
		prompt.text = "[%d] ABRIR ÁLBUM >" % int(w["key_num"]) if int(w["key_num"]) <= 9 else "ABRIR ÁLBUM >"
		prompt.add_theme_color_override("font_color", GOLD if active else INK_SOFT)


func _rebuild_filtered_cards() -> void:
	_filtered_cards.clear()
	_page_cards.clear()
	var s := TcgCollection.set_by_id(_set_id)
	if s.is_empty():
		return
	var save := _save_data()
	var raw_cards: Variant = s.get("cards", [])
	if not (raw_cards is Array):
		return
	var sid := str(s.get("id", ""))
	var sname := str(s.get("name", sid))
	var stotal := int(s.get("total", (raw_cards as Array).size()))
	for raw: Variant in raw_cards:
		if not (raw is Dictionary):
			continue
		var cd := raw as Dictionary
		var cid := str(cd.get("id", ""))
		var owned := TcgCollection.has_card(save, cid)
		if _filter == "owned" and not owned:
			continue
		if _filter == "missing" and owned:
			continue
		var copy := cd.duplicate(false)
		copy["set_id"] = sid
		copy["set_name"] = sname
		copy["set_total"] = stotal
		_filtered_cards.append(copy)

	_page = clampi(_page, 0, total_pages() - 1)
	var start := _page * PAGE_SIZE
	var stop := mini(start + PAGE_SIZE, _filtered_cards.size())
	for idx in range(start, stop):
		_page_cards.append(_filtered_cards[idx])
	if _page_cards.is_empty():
		_selected_slot = 0
	else:
		_selected_slot = clampi(_selected_slot, 0, _page_cards.size() - 1)


func _paint_binder_header() -> void:
	var save := _save_data()
	var s := TcgCollection.set_by_id(_set_id)
	if s.is_empty():
		_binder_header_sym.texture = null
		_binder_header_name.text = "ÁLBUM TCG"
		_binder_header_sub.text = "Nenhum set disponível"
		_binder_header_bar.size.x = 0.0
	else:
		_binder_header_sym.texture = TcgArt.load_card_texture(str(s.get("symbol", "")))
		_binder_header_name.text = str(s.get("name", _set_id))
		var raw_cards: Variant = s.get("cards", [])
		var stotal := int(s.get("total", (raw_cards as Array).size() if raw_cards is Array else 0))
		var sowned := TcgCollection.owned_in_set(save, _set_id)
		var pct := int(round(100.0 * float(sowned) / float(maxi(1, stotal))))
		var rel := str(s.get("release_date", "")).left(4)
		var series := str(s.get("series", ""))
		var head_prefix := ("%s · %s" % [series, rel]) if rel != "" else series
		_binder_header_sub.text = "%s · %d / %d cartas (%d%%)" % [head_prefix, sowned, stotal, pct]
		var frac := clampf(float(sowned) / float(maxi(1, stotal)), 0.0, 1.0)
		_binder_header_bar.size.x = 320.0 * frac
		_binder_header_bar.color = UiStyle.GREEN if (stotal > 0 and sowned >= stotal) else GOLD

	for mode: String in _filter_buttons.keys():
		var fb := _filter_buttons[mode] as Button
		var on := mode == _filter
		var fill := Color("3a2a16") if on else BG_TOP
		var edge := GOLD if on else BORDER_WOOD
		for st: String in ["normal", "pressed", "focus"]:
			fb.add_theme_stylebox_override(st, UiStyle.box(fill, edge, 2, 0))
		fb.add_theme_stylebox_override("hover", UiStyle.box(fill.lightened(0.08), GOLD if on else edge.lightened(0.15), 2, 0))
		for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			fb.add_theme_color_override(fc, GOLD if on else INK_SOFT)


func _paint_binder() -> void:
	var save := _save_data()
	var s := TcgCollection.set_by_id(_set_id)
	if s.is_empty():
		_binder_title.text = "Sem sets carregados"
		_binder_count.text = ""
	else:
		var rel := str(s.get("release_date", "")).left(4)
		var year_str := (" (%s)" % rel) if rel != "" else ""
		_binder_title.text = "%s · %s%s" % [str(s.get("name", "")), str(s.get("series", "")), year_str]
		var raw_cards: Variant = s.get("cards", [])
		var stotal := int(s.get("total", (raw_cards as Array).size() if raw_cards is Array else 0))
		var sowned := TcgCollection.owned_in_set(save, _set_id)
		_binder_count.text = "%d / %d obtidas (%d no filtro)" % [sowned, stotal, _filtered_cards.size()]

	var active_n := _page_cards.size()
	for i in PAGE_SIZE:
		var btn := _slot_buttons[i]
		if i >= active_n:
			btn.visible = false
			continue
		btn.visible = true
		var cd := _page_cards[i] as Dictionary
		var cid := str(cd.get("id", ""))
		var tier := str(cd.get("tier", "common"))
		var count := TcgCollection.card_count(save, cid)
		var owned := count > 0
		var num_str := _format_number(str(cd.get("number", "?")))

		_slot_num_labels[i].text = num_str
		_slot_rarity_icons[i].texture = TcgArt.rarity_icon(tier)
		_slot_empty_boxes[i].visible = not owned
		_slot_tex_rects[i].visible = owned
		_slot_count_badges[i].visible = owned and count > 1
		_slot_locks[i].visible = owned and _locked(cid) > 0
		if owned:
			_slot_count_labels[i].text = "x%d" % count
			_slot_name_labels[i].text = str(cd.get("name", ""))
			_slot_name_labels[i].add_theme_color_override("font_color", INK)
			var tex := TcgArt.load_card_texture(str(cd.get("image", "")))
			_slot_tex_rects[i].texture = tex if tex != null else TcgArt.card_back()
			_slot_mats[i].set_shader_parameter("tier", TcgCollection.tier_index(tier))
			_slot_mats[i].set_shader_parameter("reveal", 0.0)
			var tinfo := TcgCollection.tier_info(tier)
			var tcol := Color(str(tinfo.get("color", "#b4b8c4")))
			_slot_cards_wrap[i].add_theme_stylebox_override("panel", UiStyle.box(POCKET_OWNED, tcol.darkened(0.15), 2, 0))
		else:
			var wished := _wished(cid)
			_slot_tex_rects[i].texture = null
			_slot_name_labels[i].text = "???"
			_slot_name_labels[i].add_theme_color_override("font_color", INK_SOFT)
			_slot_cards_wrap[i].add_theme_stylebox_override("panel", UiStyle.box(Color("1a130b") if wished else POCKET_EMPTY,
				GOLD.darkened(0.3) if wished else BORDER_MUTED, 2 if wished else 1, 0))
		_paint_wish_marker(i, not owned and _wished(cid))

	if active_n == 0:
		_empty_label.visible = true
		if _filter == "owned":
			_empty_label.text = "Nenhuma carta obtida neste set ainda.\nVença runs para abrir Baús de Vitória!"
		elif _filter == "missing":
			_empty_label.text = "Coleção completa neste set!\nTodas as cartas foram obtidas."
		else:
			_empty_label.text = "Nenhuma carta encontrada neste set."
	else:
		_empty_label.visible = false

	_paint_binder_highlights()

	var tp := total_pages()
	_page_label.text = "Página %d / %d" % [_page + 1, tp]
	_paint_page_btn(_prev_btn, _page > 0)
	_paint_page_btn(_next_btn, _page < tp - 1)


## Estrela no bolso de uma carta desejada (no lugar da silhueta), com "DESEJADA" no lugar do "???".
func _paint_wish_marker(i: int, wished: bool) -> void:
	_slot_wish_icons[i].visible = wished
	_slot_silhouettes[i].visible = not wished
	_slot_q_labels[i].text = "DESEJADA" if wished else "???"
	_slot_q_labels[i].add_theme_color_override("font_color", GOLD if wished else Color("6e5a44"))


func _paint_binder_highlights() -> void:
	var save := _save_data()
	for i in _page_cards.size():
		var cd := _page_cards[i] as Dictionary
		var cid := str(cd.get("id", ""))
		var owned := TcgCollection.has_card(save, cid)
		var tier := str(cd.get("tier", "common"))
		var tcol := Color(str(TcgCollection.tier_info(tier).get("color", "#b4b8c4")))
		var selected := i == _selected_slot
		var hovered := i == _hovered_slot
		var box := _slot_styles[i]
		if selected:
			box.bg_color = Color("342619") if owned else Color("1a130e")
			box.border_color = GOLD
			box.set_border_width_all(2)
		elif hovered:
			box.bg_color = Color("2b1f15") if owned else Color("140f0b")
			box.border_color = tcol if owned else BORDER_WOOD
			box.set_border_width_all(2)
		else:
			box.bg_color = POCKET_OWNED if owned else POCKET_EMPTY
			box.border_color = tcol.darkened(0.35) if owned else BORDER_MUTED
			box.set_border_width_all(2 if owned else 1)
		_slot_buttons[i].queue_redraw()


func _paint_page_btn(btn: Button, enabled_btn: bool) -> void:
	btn.disabled = not enabled_btn
	var fill := Color("332414") if enabled_btn else POCKET_EMPTY
	var edge := BORDER_WOOD if enabled_btn else BORDER_MUTED
	for st: String in ["normal", "pressed", "focus", "disabled"]:
		btn.add_theme_stylebox_override(st, UiStyle.box(fill, edge, 2, 0))
	btn.add_theme_stylebox_override("hover", UiStyle.box(Color("4a341c"), GOLD, 2, 0) if enabled_btn else UiStyle.box(fill, edge, 2, 0))
	var col := INK if enabled_btn else Color("5e503d")
	for fc: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		btn.add_theme_color_override(fc, GOLD if (enabled_btn and fc == "font_hover_color") else col)


func _paint_inspect() -> void:
	_showcase_btn.visible = false
	_history_btn.visible = false
	_wish_btn.visible = false
	_preview_badge_icon.visible = true
	_preview_badge_star.visible = false
	_preview_badge_label.text = "NÃO OBTIDA"
	_preview_badge_label.add_theme_color_override("font_color", INK_SOFT)
	_beta_badge.visible = false
	_status_h = 58.0
	_status_panel.size.y = _status_h
	_status_box.content_margin_top = 10
	_status_box.content_margin_bottom = 10
	if _page_cards.is_empty() or _selected_slot < 0 or _selected_slot >= _page_cards.size():
		_inspect_box.border_color = BORDER_WOOD
		_preview_frame_box.border_color = BORDER_MUTED
		_preview_card.visible = false
		_preview_card.texture = null
		_preview_empty.visible = true
		_info_name.text = "Sem seleção"
		_info_name.add_theme_color_override("font_color", INK_SOFT)
		_info_num.text = "Escolha outro filtro ou set."
		_rarity_icon.texture = TcgArt.rarity_icon("common")
		_rarity_label.text = "---"
		_rarity_label.add_theme_color_override("font_color", INK_SOFT)
		_rarity_box.border_color = BORDER_MUTED
		_info_set.text = ""
		_info_artist.text = ""
		_status_box.bg_color = POCKET_EMPTY
		_status_box.border_color = BORDER_MUTED
		_status_label.text = "Nenhuma carta visível nesta página."
		_status_label.add_theme_color_override("font_color", INK_SOFT)
		return

	var save := _save_data()
	var cd := _page_cards[_selected_slot] as Dictionary
	var cid := str(cd.get("id", ""))
	var count := TcgCollection.card_count(save, cid)
	var owned := count > 0
	var tier := str(cd.get("tier", "common"))
	var tinfo := TcgCollection.tier_info(tier)
	var tcol := Color(str(tinfo.get("color", "#b4b8c4")))
	var tlabel := str(tinfo.get("label", "Comum"))
	var orig_rar := str(cd.get("rarity", tlabel))
	var num_fmt := _format_number(str(cd.get("number", "?")))
	var set_total := int(cd.get("set_total", 0))

	_inspect_box.border_color = tcol.darkened(0.15) if owned else BORDER_WOOD
	_preview_frame_box.border_color = tcol if owned else BORDER_MUTED

	if owned:
		_preview_card.visible = true
		_preview_empty.visible = false
		var tex := TcgArt.load_card_texture(str(cd.get("image", "")))
		_preview_card.texture = tex if tex != null else TcgArt.card_back()
		_preview_mat.set_shader_parameter("tier", TcgCollection.tier_index(tier))
		_preview_mat.set_shader_parameter("reveal", 0.0)
		_info_name.text = str(cd.get("name", ""))
		_info_name.add_theme_color_override("font_color", GOLD if tier in ["holo", "ultra", "secret"] else INK)

		var details: Array[String] = ["%s / %d" % [num_fmt, set_total]]
		var types_raw: Variant = cd.get("types", [])
		if types_raw is Array and not (types_raw as Array).is_empty():
			var t_parts: Array[String] = []
			for tv: Variant in (types_raw as Array):
				t_parts.append(str(tv))
			details.append(", ".join(t_parts))
		var hp := str(cd.get("hp", ""))
		if hp != "":
			details.append("%s HP" % hp)
		_info_num.text = " · ".join(details)

		var artist := str(cd.get("artist", ""))
		_info_artist.text = "Ilustrador: %s" % (artist if artist != "" else "Desconhecido")
		_status_box.bg_color = Color("162618")
		_status_box.border_color = UiStyle.GREEN.darkened(0.2)
		_status_label.text = "Na coleção · x%d" % count
		_status_label.add_theme_color_override("font_color", GOLD if count > 1 else UiStyle.GREEN)
	else:
		_preview_card.visible = false
		_preview_card.texture = null
		_preview_empty.visible = true
		_info_name.text = "???"
		_info_name.add_theme_color_override("font_color", INK_SOFT)
		_info_num.text = "%s / %d · Carta desconhecida" % [num_fmt, set_total]
		_info_artist.text = "Ilustrador: ???"
		_status_box.bg_color = POCKET_EMPTY
		_status_box.border_color = BORDER_MUTED
		_status_label.text = "Slot vazio · Vença runs para ganhar no Baú!"
		_status_label.add_theme_color_override("font_color", INK_SOFT)

	_rarity_icon.texture = TcgArt.rarity_icon(tier)
	_rarity_label.text = "%s · %s" % [tlabel, orig_rar]
	_rarity_label.add_theme_color_override("font_color", tcol)
	_rarity_box.border_color = tcol.darkened(0.25)

	var s := TcgCollection.set_by_id(_set_id)
	_info_set.text = "Set: %s (%s)" % [str(cd.get("set_name", "")), str(s.get("series", ""))]
	if owned and social_enabled():
		_paint_showcase(cid, count)
	if owned and trades_enabled():
		_paint_trades(cid, count)
	elif not owned and trades_enabled():
		_paint_wish(cid)


## "Desejar"/"Não desejar" [H], o contador da lista e a estrela na carta grande (só online e com a carta faltando).
func _paint_wish(cid: String) -> void:
	_status_box.content_margin_top = 5
	_status_box.content_margin_bottom = 5
	_status_h = 44.0
	_status_panel.size.y = _status_h
	_wish_btn.visible = true
	var loaded := wishes_enabled()
	var wished := _wished(cid)
	var total := _wish_total()
	var full := not wished and total >= TradeService.WISH_LIMIT
	var waiting := _wish_waiting == cid
	_wish_btn.disabled = not loaded or _wish_waiting != ""
	if not loaded:
		_wish_btn.text = "Carregando os desejos..."
	elif waiting:
		_wish_btn.text = "Salvando..."
	elif wished:
		_wish_btn.text = "Não desejar   [H]"
	else:
		_wish_btn.text = "Desejar   [H]"
	# Desejar em dourado; "Não desejar" e a lista cheia em couro.
	var edge := GOLD if loaded and not wished and not full else BORDER_WOOD
	for st: String in ["normal", "pressed", "focus"]:
		_wish_btn.add_theme_stylebox_override(st, UiStyle.box(Color("3a2a16"), edge, 2, 0))
	if wished:
		_preview_badge_icon.visible = false
		_preview_badge_star.visible = true
		_preview_badge_label.text = "DESEJADA"
		_preview_badge_label.add_theme_color_override("font_color", GOLD)
		_status_box.bg_color = Color("241b0c")
		_status_box.border_color = GOLD.darkened(0.35)
	if _wish_error != "" and _wish_error_card == cid:
		_status_box.bg_color = Color("2c1611")
		_status_box.border_color = UiStyle.RED.darkened(0.2)
		_status_label.text = _wish_error
		_status_label.add_theme_color_override("font_color", UiStyle.RED)
		return
	if not loaded:
		_status_label.text = "Slot vazio · Vença runs para ganhar no Baú!"
		return
	var counter := "Desejos %d/%d" % [total, TradeService.WISH_LIMIT]
	if wished:
		_status_label.text = "Desejada · %s\nAparece para os amigos e nas sugestões." % counter
		_status_label.add_theme_color_override("font_color", GOLD)
	elif full:
		_status_label.text = "Lista cheia · %s\nTire uma carta para desejar outra." % counter
	else:
		_status_label.text = "Slot vazio · %s\nDeseje para pedir aos amigos." % counter


## Botão "Cópias e trocas" e o aviso de cópias reservadas (só online e com a carta na coleção).
func _paint_trades(cid: String, count: int) -> void:
	var info_x := 20.0
	var info_w := INSPECT_RECT.size.x - 40.0
	_status_box.content_margin_top = 5
	_status_box.content_margin_bottom = 5
	_status_h = 44.0
	_status_panel.size.y = _status_h
	_history_btn.visible = true
	if _showcase_btn.visible:
		var half := (info_w - 8.0) * 0.5
		_showcase_btn.size.x = half
		_history_btn.position.x = info_x + half + 8.0
		_history_btn.size.x = half
		_history_btn.text = "Cópias  [H]"
		# Meia largura: textos curtos ("Carregando a vitrine..." não cabe).
		_showcase_btn.text = _showcase_btn.text.replace("   [V]", "  [V]").replace(" a vitrine...", "...")
	else:
		_history_btn.position.x = info_x
		_history_btn.size.x = info_w
		_history_btn.text = "Cópias e trocas   [H]"
	var locked := _locked(cid)
	if locked > 0 and _showcase_error == "":
		_status_label.text = "Na coleção · x%d · %s" % [count,
			"1 reservada em troca" if locked == 1 else "%d reservadas em troca" % locked]
		_status_label.add_theme_color_override("font_color", GOLD)


## Botão da vitrine, selo Beta e erro da última tentativa (só online e com a carta na coleção).
func _paint_showcase(cid: String, count: int) -> void:
	_status_box.content_margin_top = 5
	_status_box.content_margin_bottom = 5
	_status_h = 44.0
	_status_panel.size.y = _status_h
	_showcase_btn.visible = true
	_showcase_btn.size.x = INSPECT_RECT.size.x - 40.0
	_beta_badge.visible = bool(_profile.call("is_beta", cid))
	var busy := bool(_profile.get("busy"))
	var shown := bool(_profile.call("in_showcase", cid))
	_showcase_btn.disabled = busy
	if busy and _showcase_waiting:
		_showcase_btn.text = "Salvando a vitrine..."
	elif busy:
		_showcase_btn.text = "Carregando a vitrine..."
	else:
		_showcase_btn.text = ("Tirar da vitrine" if shown else "Pôr na vitrine") + "   [V]"
	if _showcase_error != "":
		_status_box.bg_color = Color("2c1611")
		_status_box.border_color = UiStyle.RED.darkened(0.2)
		_status_label.text = _showcase_error
		_status_label.add_theme_color_override("font_color", UiStyle.RED)
	elif shown:
		_status_label.text = "Na coleção · x%d · Na vitrine" % count


# ---------------------------------------------------------------- navegação

func _move_cover_selection(delta: int) -> void:
	if _cover_buttons.is_empty():
		return
	var next := clampi(_focused_cover_idx + delta, 0, _cover_buttons.size() - 1)
	if next == _focused_cover_idx:
		return
	_focused_cover_idx = next
	Sfx.ui(Sfx.SELECT)
	_paint_cover_highlights()
	focus_default()


func _move_grid(dx: int, dy: int) -> void:
	if _page_cards.is_empty():
		return
	var count := _page_cards.size()
	var col := _selected_slot % 3
	var row := _selected_slot / 3
	if dx < 0:
		if col > 0:
			select_slot(_selected_slot - 1)
		elif _page > 0:
			_page -= 1
			refresh()
			var target := mini(row * 3 + 2, _page_cards.size() - 1)
			select_slot(target)
		return
	if dx > 0:
		if col < 2 and _selected_slot + 1 < count:
			select_slot(_selected_slot + 1)
		elif _page < total_pages() - 1:
			_page += 1
			refresh()
			var target := mini(row * 3, _page_cards.size() - 1)
			select_slot(target)
		return
	if dy < 0 and _selected_slot >= 3:
		select_slot(_selected_slot - 3)
	elif dy > 0 and _selected_slot + 3 < count:
		select_slot(_selected_slot + 3)


func _format_number(raw: String) -> String:
	if raw.is_valid_int():
		return "#%03d" % int(raw)
	return "#" + raw


func _emit_closed() -> void:
	Sfx.ui(Sfx.BACK)
	closed.emit()
