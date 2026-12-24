extends Control

## Estojo de insígnias (plano docs/plans/2026-12-09-kanto.md, fatia K4). Tela cheia do acampamento (1280 × 720,
## UiStyle.stage), aberta pelo botão "Insígnias" da aba Jogar (title_screen.gd), ao lado do resumo de Kanto.
## - Esquerda: as 8 insígnias da região, uma por cartão (retrato do líder, a insígnia desenhada por UiIcons.badge, nome,
##   líder e cidade, tipo e o bônus de tipo lido de data/regions.json). Não conquistada: retrato em silhueta e insígnia
##   apagada, com o que falta para ganhá-la.
## - Direita: a contagem X/8 com as 8 insígnias em fila, o detalhe da insígnia escolhida e os marcos de conjunto
##   (`badge_sets`: o que dão e se estão ativos).
## Só lê Regions (dados e save). Setas/direcional andam entre os cartões (o foco escolhe); Esc/B fecha (title_screen).

signal closed

const GRID := Rect2(24, 84, 848, 612)
const COLS := 4
const CARD := Vector2(203, 300)
const GAP := 12.0
const ART := Rect2(8, 8, 187, 150) ## janela do retrato dentro do cartão
const BADGE_PX := 40.0 ## insígnia no cartão (o desenho tem 20 px: ×2, sem filtro)
const PANEL_BOX := Rect2(888, 84, 368, 612)
const PIP := 32.0
const BG_TOP := Color("0c130f")
const BG_BOT := Color("152019")
const LOCKED := Color("5d6e61")
const SILHOUETTE := Color(0.03, 0.05, 0.04, 0.92)
const BODY := 13
const MODE_NAME: Dictionary = preload("res://scripts/run_end_ui.gd").MODE_NAME

var _region_id := ""
var _selected := ""
var _stage: Control
var _title: Label
var _sub: Label
var _cards: Dictionary = {} ## id do local (ginásio) -> Button
var _portraits: Dictionary = {} ## id do local -> Texture2D (ou null)
var _count: Label
var _pips: Control
var _d_name: Label
var _d_leader: Label
var _d_bonus: Label
var _d_state: Label
var _sets_box: VBoxContainer
var _sets_head: Label
var _swap: Button ## troca de região (só com mais de uma aberta)
var _set_rows: Dictionary = {} ## id do marco -> {"head", "state", "text", "bar"}
## Selo de campeão da região (fatia K7): a medalha e o texto, acesos com a região concluída.
var _champ_pic: TextureRect
var _champ_text: Label
var _clock := 0.0


func _ready() -> void:
	Regions.ensure()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage = UiStyle.stage()
	add_child(_stage)
	_build_header()
	_build_panel()
	if not Regions.regions.is_empty():
		_build_cards(Regions.regions[0].id) # open() troca para a região atual


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))


## Brilho que passa pelas insígnias conquistadas (só enquanto a tela está aberta).
func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_clock += delta
	for c: Button in _cards.values():
		(c.get_node("Arte") as Control).queue_redraw()
	_pips.queue_redraw()


# ---------------------------------------------------------------- API (title_screen e checks)

## Repinta com o save atual e escolhe a primeira insígnia que falta (ou a primeira, com todas).
func open(region_id := "") -> void:
	if region_id == "" and not Regions.regions.is_empty():
		region_id = Regions.current_region(_save_data())
	if region_id != _region_id:
		_build_cards(region_id)
	var save := _save_data()
	var target := ""
	for id: String in _cards.keys():
		if target == "":
			target = id
		if not Regions.has_badge(save, _region_id, Regions.site(id).badge_type):
			target = id
			break
	_paint_all()
	select(target)
	_paint_swap()


## Região aberta seguinte à mostrada ("" com uma só).
func _next_region() -> String:
	var save := _save_data()
	var ids: Array[String] = []
	for r in Regions.regions:
		if Regions.region_open(save, r.id):
			ids.append(r.id)
	var at := ids.find(_region_id)
	return "" if ids.size() < 2 else ids[(at + 1) % ids.size()]


func _paint_swap() -> void:
	var next := _next_region()
	_swap.visible = next != ""
	if next != "":
		_swap.text = "VER %s [R]" % Regions.region(next).name.to_upper()


func swap_region() -> void:
	var next := _next_region()
	if next == "":
		return
	Sfx.ui(Sfx.CLICK)
	open(next)
	focus_default()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var k := event as InputEventKey
	var j := event as InputEventJoypadButton
	if (k != null and k.pressed and not k.echo and k.physical_keycode == KEY_R) \
			or (j != null and j.pressed and j.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		get_viewport().set_input_as_handled()
		swap_region()


func focus_default() -> void:
	if _cards.has(_selected):
		(_cards[_selected] as Button).grab_focus.call_deferred()


func back() -> void:
	Sfx.ui(Sfx.BACK)
	closed.emit()


## Mostra a insígnia do ginásio `site_id` no painel (o foco num cartão também chama isto).
func select(site_id: String) -> void:
	if not _cards.has(site_id):
		return
	_selected = site_id
	_paint_detail()


func selected() -> String:
	return _selected


func count_text() -> String:
	return _count.text


## Estado do marco `id` como aparece no painel ("ATIVO" ou "FALTAM N"), para os checks.
func set_state(id: String) -> String:
	return (_set_rows[id]["state"] as Label).text if _set_rows.has(id) else ""


## Texto do selo de campeão (checks).
func champion_text() -> String:
	return _champ_text.text


func card(site_id: String) -> Button:
	return _cards.get(site_id) as Button


func detail_text() -> String:
	return "\n".join([_d_name.text, _d_leader.text, _d_bonus.text, _d_state.text])


# ---------------------------------------------------------------- construção

func _build_header() -> void:
	_title = UiStyle.label("INSÍGNIAS", UiStyle.bold, 22, UiStyle.GOLD)
	_title.position = Vector2(24, 20)
	_stage.add_child(_title)
	_sub = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_sub.position = Vector2(26, 54)
	_stage.add_child(_sub)
	var hint := UiStyle.label("SETAS  ESCOLHER     ESC/B  VOLTAR", UiStyle.regular, 10, UiStyle.MUTED)
	hint.position = Vector2(640, 40)
	_stage.add_child(hint)
	var back_btn := Button.new()
	back_btn.name = "Voltar"
	back_btn.text = "VOLTAR [ESC]"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.position = Vector2(1106, 26)
	back_btn.size = Vector2(150, 36)
	back_btn.add_theme_font_override("font", UiStyle.bold)
	back_btn.add_theme_font_size_override("font_size", 12)
	back_btn.pressed.connect(back)
	for state in ["normal", "pressed", "focus"]:
		back_btn.add_theme_stylebox_override(state, UiStyle.box(Color("3a2a16"), UiStyle.GOLD, 2, 0))
	back_btn.add_theme_stylebox_override("hover", UiStyle.box(Color("5a3f1f"), UiStyle.GOLD, 2, 0))
	back_btn.add_theme_color_override("font_color", UiStyle.GOLD)
	back_btn.add_theme_color_override("font_hover_color", UiStyle.GOLD)
	_stage.add_child(back_btn)
	_swap = back_btn.duplicate(0) as Button
	_swap.name = "TrocarRegiao"
	_swap.position = Vector2(940, 26)
	_swap.visible = false
	_swap.pressed.connect(swap_region)
	_stage.add_child(_swap)


## Um cartão por ginásio da região, na ordem dos dados (a ordem sugerida do mapa).
func _build_cards(region_id: String) -> void:
	for c: Button in _cards.values():
		_stage.remove_child(c)
		c.queue_free()
	_cards.clear()
	_portraits.clear()
	_region_id = region_id
	var r := Regions.region(region_id)
	if r == null:
		return
	_title.text = "INSÍGNIAS DE %s" % r.name.to_upper()
	var slot := 0
	for s in r.sites:
		if s.kind != Regions.KIND_GYM:
			continue
		var b := Button.new()
		b.name = "Insignia_" + s.id
		b.position = GRID.position + Vector2(float(slot % COLS) * (CARD.x + GAP), float(slot / COLS) * (CARD.y + GAP))
		b.size = CARD
		b.focus_entered.connect(select.bind(s.id))
		b.mouse_entered.connect(func() -> void: b.grab_focus())
		_stage.add_child(b)
		_cards[s.id] = b
		_portraits[s.id] = load(s.portrait) as Texture2D if s.portrait != "" and ResourceLoader.exists(s.portrait) else null
		var art := Control.new()
		art.name = "Arte"
		art.position = ART.position
		art.size = ART.size
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.clip_contents = true # os raios atrás do líder não passam da janela do retrato
		art.draw.connect(_draw_art.bind(art, s.id))
		b.add_child(art)
		var y := ART.end.y + 10.0
		var name_l := UiStyle.label("", UiStyle.bold, 12, UiStyle.GOLD, true)
		name_l.name = "Nome"
		name_l.position = Vector2(10, y)
		name_l.size = Vector2(CARD.x - 20.0, 34)
		name_l.add_theme_constant_override("line_spacing", -2)
		b.add_child(name_l)
		var who := _body("", UiStyle.MUTED)
		who.name = "Lider"
		who.position = Vector2(10, y + 36.0)
		who.size = Vector2(CARD.x - 20.0, 20)
		b.add_child(who)
		var chip := UiStyle.label(" %s " % Mastery.type_name(s.badge_type), UiStyle.bold, 10, Color.WHITE)
		chip.name = "Tipo"
		chip.position = Vector2(10, y + 60.0)
		chip.add_theme_stylebox_override("normal", UiStyle.box(UiIcons.type_color(s.badge_type), Color(1, 1, 1, 0.35), 1, 0))
		b.add_child(chip)
		var bonus := UiStyle.label("", UiStyle.bold, 11, UiStyle.GREEN)
		bonus.name = "Bonus"
		bonus.position = Vector2(10, y + 82.0)
		b.add_child(bonus)
		var state := _body("", UiStyle.MUTED)
		state.name = "Estado"
		state.add_theme_font_size_override("font_size", 11)
		state.position = Vector2(10, y + 104.0)
		state.size = Vector2(CARD.x - 20.0, 20)
		b.add_child(state)
		slot += 1


func _build_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "PainelInsignias"
	panel.position = PANEL_BOX.position
	panel.size = PANEL_BOX.size
	var box := UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", box)
	_stage.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	panel.add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	_count = UiStyle.label("0 / 8", UiStyle.bold, 26, UiStyle.GOLD)
	_count.name = "Contagem"
	head.add_child(_count)
	var cap := UiStyle.label("INSÍGNIAS", UiStyle.bold, 12, UiStyle.MUTED)
	cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(cap)
	_pips = Control.new()
	_pips.name = "Fila"
	_pips.custom_minimum_size = Vector2(0, PIP + 4.0)
	_pips.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pips.draw.connect(_draw_pips)
	col.add_child(_pips)
	col.add_child(_rule())
	_d_name = UiStyle.label("", UiStyle.bold, 15, UiStyle.GOLD, true)
	_d_name.name = "DetalheNome"
	col.add_child(_d_name)
	_d_leader = _body("", UiStyle.TEXT)
	col.add_child(_d_leader)
	_d_bonus = _body("", UiStyle.GREEN)
	col.add_child(_d_bonus)
	_d_state = _body("", UiStyle.MUTED)
	col.add_child(_d_state)
	col.add_child(_rule())
	_sets_head = UiStyle.label("MARCOS DE CONJUNTO", UiStyle.bold, 12, UiStyle.GOLD)
	col.add_child(_sets_head)
	_sets_box = VBoxContainer.new()
	_sets_box.add_theme_constant_override("separation", 8)
	col.add_child(_sets_box)
	var champ := HBoxContainer.new()
	champ.name = "SeloCampeao"
	champ.add_theme_constant_override("separation", 8)
	col.add_child(champ)
	_champ_pic = TextureRect.new()
	_champ_pic.texture = UiIcons.champion_seal()
	_champ_pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_champ_pic.custom_minimum_size = Vector2(40, 40)
	_champ_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_champ_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	champ.add_child(_champ_pic)
	_champ_text = _body("", UiStyle.MUTED)
	_champ_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_champ_text.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	champ.add_child(_champ_text)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var note := _body("Valem em qualquer dificuldade, só para você, a partir da próxima run.", UiStyle.MUTED)
	note.add_theme_font_size_override("font_size", 11)
	col.add_child(note)


## Uma linha por marco da região (refeita ao trocar de região: Johto não tem marcos ainda).
func _build_sets(r: Regions.Region) -> void:
	for child in _sets_box.get_children():
		child.queue_free()
	_set_rows.clear()
	_sets_head.visible = not r.sets.is_empty()
	for b in r.sets:
		var cell := PanelContainer.new()
		cell.name = "Marco_" + b.id
		var sb := UiStyle.box(Color("0c160f"), UiStyle.EDGE, 1, 0).duplicate() as StyleBoxFlat
		sb.set_content_margin_all(8)
		cell.add_theme_stylebox_override("panel", sb)
		_sets_box.add_child(cell)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		cell.add_child(v)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var title := UiStyle.label("%d · %s" % [b.need, b.name.to_upper()], UiStyle.bold, 12, UiStyle.TEXT)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var state := UiStyle.label("", UiStyle.bold, 10, Color.WHITE)
		state.name = "Estado"
		state.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(state)
		var text := _body(b.text, UiStyle.MUTED)
		text.add_theme_font_size_override("font_size", 12)
		v.add_child(text)
		var bar := Control.new()
		bar.custom_minimum_size = Vector2(0, 8)
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.draw.connect(_draw_set_bar.bind(bar, b))
		v.add_child(bar)
		_set_rows[b.id] = {"head": title, "state": state, "text": text, "bar": bar, "cell": cell}


# ---------------------------------------------------------------- pintura

func _paint_all() -> void:
	var r := Regions.region(_region_id)
	if r == null:
		return
	var save := _save_data()
	var have := Regions.badge_count(save, _region_id)
	var total := r.gyms()
	_count.text = "%d / %d" % [have, total]
	_sub.text = "%d / %d CONQUISTADAS   ·   O BÔNUS DE TIPO VALE POR CIMA DOS TETOS DE BÔNUS" % [have, total]
	for id: String in _cards.keys():
		var s := Regions.site(id)
		var won := Regions.has_badge(save, _region_id, s.badge_type)
		var b: Button = _cards[id]
		var edge := UiIcons.type_color(s.badge_type) if won else UiStyle.EDGE
		b.add_theme_stylebox_override("normal", UiStyle.box(UiStyle.PANEL if won else Color("0d1510"), edge, 2, 0))
		b.add_theme_stylebox_override("pressed", UiStyle.box(UiStyle.PANEL_HI, edge, 2, 0))
		b.add_theme_stylebox_override("hover", UiStyle.box(UiStyle.PANEL_HI, UiStyle.GOLD, 2, 0))
		# Foco em branco, como no mapa (a borda da conquistada já tem a cor do tipo, e Pedra/Elétrico são dourados).
		b.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), Color.WHITE, 3, 0))
		var name_l := b.get_node("Nome") as Label
		name_l.text = s.badge_name.to_upper()
		name_l.add_theme_color_override("font_color", UiStyle.GOLD if won else LOCKED)
		(b.get_node("Lider") as Label).text = "%s · %s" % [s.leader, _city(s)]
		var bonus := b.get_node("Bonus") as Label
		bonus.text = "+%d%% %s" % [roundi(s.badge_bonus * 100.0), Mastery.type_name(s.badge_type)]
		bonus.add_theme_color_override("font_color", UiStyle.GREEN if won else LOCKED)
		(b.get_node("Tipo") as Label).modulate = Color.WHITE if won else Color(0.55, 0.6, 0.56)
		var state := b.get_node("Estado") as Label
		state.text = _state_short(save, s)
		state.add_theme_color_override("font_color", UiStyle.TEXT if won else UiStyle.MUTED)
	_build_sets(r)
	for set_b in r.sets:
		var row: Dictionary = _set_rows[set_b.id]
		var on := have >= set_b.need
		var state := row["state"] as Label
		state.text = " ATIVO " if on else " FALTAM %d " % (set_b.need - have)
		state.add_theme_stylebox_override("normal", UiStyle.box(Color("2f7a3c") if on else Color("2a332c"), Color(1, 1, 1, 0.3), 1, 0))
		state.add_theme_color_override("font_color", Color.WHITE if on else UiStyle.MUTED)
		(row["head"] as Label).add_theme_color_override("font_color", UiStyle.GOLD if on else UiStyle.TEXT)
		var cell := row["cell"] as PanelContainer
		var sb := UiStyle.box(Color("13261a") if on else Color("0c160f"), UiStyle.GREEN if on else UiStyle.EDGE, 1, 0).duplicate() as StyleBoxFlat
		sb.set_content_margin_all(8)
		cell.add_theme_stylebox_override("panel", sb)
	# Selo de campeão (fatia K7): aceso com a região concluída; apagado, diz onde se ganha.
	var done := Regions.region_done(save, _region_id)
	var fin := Regions.site(r.final_site)
	_champ_text.text = ("%s · %s" % [r.champion_title.to_upper(), r.done_text]) if done else \
		"Selo %s: vença %s." % [r.champion_title, fin.name if fin else r.final_site]
	_champ_text.add_theme_color_override("font_color", UiStyle.GOLD if done else UiStyle.MUTED)
	_champ_pic.modulate = Color.WHITE if done else Color(0.22, 0.24, 0.26, 0.8)
	_pips.queue_redraw()


func _paint_detail() -> void:
	var s := Regions.site(_selected)
	if s == null:
		return
	var save := _save_data()
	var won := Regions.has_badge(save, _region_id, s.badge_type)
	_d_name.text = s.badge_name.to_upper()
	_d_name.add_theme_color_override("font_color", UiStyle.GOLD if won else UiStyle.TEXT)
	_d_leader.text = "Líder %s · %s (ordem sugerida %d)" % [s.leader, s.name, s.order]
	_d_bonus.text = ("Bônus de tipo: " + Regions.badge_bonus_text(s.id)) if s.badge_bonus > 0.0 else ""
	_d_bonus.add_theme_color_override("font_color", UiStyle.GREEN if won else UiStyle.MUTED)
	_d_state.text = _state_long(save, s)
	_d_state.add_theme_color_override("font_color", UiStyle.TEXT if won else UiStyle.MUTED)


## "Pewter" a partir de "Ginásio de Pewter" (o nome do local já traz a cidade).
static func _city(s: Regions.Site) -> String:
	var cut := s.name.find(" de ")
	return s.name.substr(cut + 4) if cut >= 0 else s.name


func _state_short(save: Dictionary, s: Regions.Site) -> String:
	if Regions.has_badge(save, s.region, s.badge_type):
		return "Conquistada · %s" % _mode_of(save, s)
	if not Regions.is_open(save, s.id):
		return "Bloqueada"
	return "Vença o ginásio"


func _state_long(save: Dictionary, s: Regions.Site) -> String:
	if Regions.has_badge(save, s.region, s.badge_type):
		return "Conquistada no %s. O bônus já vale em toda run, com qualquer parceiro." % _mode_of(save, s)
	var why := Regions.lock_reason(save, s.id)
	if why != "":
		return "Ainda não conquistada. %s" % why
	return "Ainda não conquistada. Vença o %s em qualquer dificuldade." % s.name


func _mode_of(save: Dictionary, s: Regions.Site) -> String:
	var rec: Dictionary = (save.get("regions", {}) as Dictionary).get(s.region, {})
	var e: Variant = (rec.get("badges", {}) as Dictionary).get(s.badge_type)
	var idx := int((e as Dictionary).get("mode", 0)) if e is Dictionary else 0
	return str(MODE_NAME.get(Regions.MODES[clampi(idx, 0, Regions.MODES.size() - 1)], ""))


## Retrato (busto: o topo do corpo inteiro do web) sobre o fundo na cor do tipo e a insígnia no canto. Não conquistada:
## silhueta escura e insígnia apagada.
func _draw_art(art: Control, site_id: String) -> void:
	var s := Regions.site(site_id)
	var won := Regions.has_badge(_save_data(), _region_id, s.badge_type)
	var w := art.size.x
	var h := art.size.y
	var col := UiIcons.type_color(s.badge_type)
	var top := col.darkened(0.55) if won else Color("18221b")
	var bot := col.darkened(0.15) if won else Color("223026")
	art.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([top, top, bot, bot]))
	# Raios que partem de trás do líder (só na conquistada).
	if won:
		var c := Vector2(w * 0.5, h * 0.62)
		for k in 8:
			var a := float(k) * TAU / 8.0 + _clock * 0.15
			var p1 := c + Vector2.from_angle(a - 0.12) * w
			var p2 := c + Vector2.from_angle(a + 0.12) * w
			art.draw_colored_polygon(PackedVector2Array([c, p1, p2]), Color(1, 1, 1, 0.06))
	var tex: Texture2D = _portraits.get(site_id)
	if tex != null:
		var ts := Vector2(tex.get_size())
		# Busto: a largura da imagem inteira e a altura na proporção da janela (cabeça e tronco no topo do corpo inteiro).
		var src := Rect2(0, 0, ts.x, minf(ts.y, ts.x * h / w * 1.05))
		var scale := h / src.size.y
		var dst_size := src.size * scale
		var dst := Rect2(Vector2((w - dst_size.x) * 0.5, h - dst_size.y), dst_size)
		art.draw_texture_rect_region(tex, dst, src, Color.WHITE if won else SILHOUETTE)
	art.draw_rect(Rect2(0, h - 3.0, w, 3.0), Color(0, 0, 0, 0.35))
	# Insígnia no canto de baixo à direita, com aro escuro; a conquistada brilha numa faixa que passa.
	var icon := UiIcons.badge(s.badge_type)
	var at := Vector2(w - BADGE_PX - 6.0, h - BADGE_PX - 6.0)
	art.draw_circle(at + Vector2.ONE * BADGE_PX * 0.5, BADGE_PX * 0.56, Color(0, 0, 0, 0.55))
	art.draw_texture_rect(icon, Rect2(at, Vector2.ONE * BADGE_PX), false, Color.WHITE if won else Color(0.22, 0.27, 0.24))
	if won:
		var phase := fmod(_clock * 0.5 + float(s.order) * 0.13, 1.0)
		if phase < 0.25:
			var x := at.x + BADGE_PX * (phase / 0.25)
			art.draw_line(Vector2(x - 6.0, at.y + BADGE_PX * 0.85), Vector2(x + 6.0, at.y + BADGE_PX * 0.15), Color(1, 1, 1, 0.55), 3.0)


## As 8 insígnias em fila, na ordem dos cartões: conquistadas em cor, as outras apagadas; a escolhida com sublinhado.
func _draw_pips() -> void:
	var save := _save_data()
	var n := _cards.size()
	if n == 0:
		return
	var step := minf(PIP + 8.0, (_pips.size.x - PIP) / maxf(1.0, float(n - 1)))
	var x := 0.0
	for id: String in _cards.keys():
		var s := Regions.site(id)
		var won := Regions.has_badge(save, _region_id, s.badge_type)
		var r := Rect2(Vector2(x, 0), Vector2.ONE * PIP)
		_pips.draw_texture_rect(UiIcons.badge(s.badge_type), r, false, Color.WHITE if won else Color(0.2, 0.25, 0.22))
		if id == _selected:
			_pips.draw_rect(Rect2(x + 4.0, PIP + 1.0, PIP - 8.0, 2.0), UiStyle.GOLD)
		x += step


func _draw_set_bar(bar: Control, b: Regions.BadgeSet) -> void:
	var have := Regions.badge_count(_save_data(), b.region)
	var w := bar.size.x
	var k := clampf(float(have) / float(maxi(1, b.need)), 0.0, 1.0)
	bar.draw_rect(Rect2(0, 0, w, bar.size.y), Color("0a120c"))
	bar.draw_rect(Rect2(0, 0, w * k, bar.size.y), UiStyle.GREEN if k >= 1.0 else UiStyle.GOLD.darkened(0.25))
	for i in range(1, b.need):
		var x := w * float(i) / float(b.need)
		bar.draw_line(Vector2(x, 0), Vector2(x, bar.size.y), Color(0, 0, 0, 0.6), 2.0)


# ---------------------------------------------------------------- peças

func _rule() -> Control:
	var c := ColorRect.new()
	c.color = UiStyle.EDGE
	c.custom_minimum_size = Vector2(0, 2)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


func _body(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", BODY)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _save_data() -> Dictionary:
	var save := get_node_or_null("/root/SaveGame")
	return save.call("data") if save else {}
