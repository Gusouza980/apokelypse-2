extends Control

## Mapa-múndi e mapa regional (planos docs/plans/2026-12-09-regioes-estrutura.md e 2026-12-09-kanto.md, fatia K1).
## Tela cheia do acampamento, aberta pelo "Partir" da aba Jogar (title_screen.gd). Versão funcional: a arte final
## do mapa fica para depois.
## - Mundo: um cartão por região (as de data/regions.json e, apagadas, as que ainda virão).
## - Região: os locais ligados pelas rotas, cada um com estado (aberto, vencido, bloqueado), número da ordem sugerida,
##   nome e ameaça; à direita, o painel do local escolhido (tema, duração, ameaça, estado e motivo, recompensa da
##   primeira vitória, dificuldade e o termômetro de poder) e "Iniciar".
## Só lê Regions (dados e progresso); quem começa a run é title_screen (`start_requested`).
## Teclado e controle: setas/direcional andam entre os locais (o foco escolhe), Enter/A vai para o painel, Esc/B volta
## um nível (`back`, chamado pelo title_screen).

signal closed
signal start_requested(site_id: String, mode: String)

const MODE_NAME: Dictionary = preload("res://scripts/run_end_ui.gd").MODE_NAME
const MODE_TEXTS := {
	"easy": "Você anda e bate mais forte. Os selvagens são mais lentos.",
	"normal": "Sem bônus nem penalidade.",
	"hard": "Os chefes têm 45% mais vida, batem 15% mais forte e atacam mais rápido.",
}
const KIND_NAME := {"special": "Local especial", "gym": "Ginásio", "final": "Final da região"}
const VERDICT_TEXT: Array[String] = ["Arriscado", "Equilibrado", "Tranquilo"]
const VERDICT_COLOR: Array[Color] = [UiStyle.RED, UiStyle.GOLD, UiStyle.GREEN]
## Composição em 1280 × 720 (UiStyle.stage).
const CARD := Vector2(392, 180)
const CARD_GAP := 16.0
const CARD_ORIGIN := Vector2(24, 96)
const CARD_COLS := 3
const MAP_BOX := Rect2(24, 84, 848, 612)
const MAP_PAD := Vector2(24, 26) ## o quadro do mapa (Region.map_size) dentro de MAP_BOX
const PANEL_BOX := Rect2(888, 84, 368, 612)
const NODE := 34.0
const NODE_LABEL_W := 160.0
const THERMO_H := 14.0
const BG_TOP := Color("0c130f")
const BG_BOT := Color("152019")
const ROUTE := Color("6f5a3a")
const ROUTE_OPEN := Color("c9a25e")
const LOCKED := Color("4b564d")
const WON := Color("e0b84a")
const BODY := 13 ## texto corrido do painel (fonte padrão, mais legível que a de pixel)

var _view := "world"
var _region_id := ""
var _site_id := ""
var _mode := "easy"
var _stage: Control
var _title: Label
var _sub: Label
var _world: Control
var _cards: Dictionary = {} ## id da região -> Button
var _soon_cards: Array[Button] = [] ## cartões das regiões que ainda não existem (Regions.upcoming), na ordem
var _region_box: Control
var _routes: Control
var _nodes: Dictionary = {} ## id do local -> Button
var _node_labels: Dictionary = {} ## id do local -> Label
var _panel: PanelContainer
var _p_name: Label
var _p_kind: Label
var _p_chips: HBoxContainer
var _p_theme: Label
var _p_info: Label
var _p_state: Label
var _p_reward: Label
var _mode_buttons: Dictionary = {}
var _p_mode_text: Label
var _p_power: Label
var _thermo: Control
var _p_verdict: Label
var _start: Button
var _power_player := 0
var _power_rec := 1


func _ready() -> void:
	Regions.ensure()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_stage = UiStyle.stage()
	add_child(_stage)
	_build_header()
	_build_world()
	_build_region()
	_build_panel()
	_show_view("world")


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))


# ---------------------------------------------------------------- API (title_screen e checks)

## Abre no mapa-múndi, com a dificuldade da última escolha.
func open(mode := "") -> void:
	if MODE_NAME.has(mode):
		_mode = mode
	_refresh_world()
	_show_view("world")


func focus_default() -> void:
	if _view == "world":
		var first: Button = _cards.get(Regions.regions[0].id) if not Regions.regions.is_empty() else null
		if first:
			first.grab_focus.call_deferred()
	elif _nodes.has(_site_id):
		(_nodes[_site_id] as Button).grab_focus.call_deferred()


func view() -> String:
	return _view


func selected_site() -> String:
	return _site_id


func picked_mode() -> String:
	return _mode


func region_id() -> String:
	return _region_id


## Abre o mapa da região (se aberta) com o foco no primeiro local aberto e ainda não vencido, na ordem sugerida.
func open_region(id: String) -> bool:
	var save := _save_data()
	var r := Regions.region(id)
	if r == null or not Regions.region_open(save, id):
		return false
	Sfx.ui(Sfx.CLICK)
	_region_id = id
	_build_nodes(r)
	var target := r.sites[0].id
	for s in r.sites:
		if Regions.is_open(save, s.id) and not Regions.site_won(save, s.id):
			target = s.id
			break
	_show_view("region")
	select_site(target)
	(_nodes[target] as Button).grab_focus.call_deferred()
	return true


## Mostra o local `id` no painel (o foco num ponto do mapa também chama isto).
func select_site(id: String) -> void:
	var s := Regions.site(id)
	if s == null or s.region != _region_id:
		return
	_site_id = id
	_paint_nodes()
	_paint_panel()


func pick_mode(mode: String) -> void:
	if not MODE_NAME.has(mode) or mode == _mode:
		return
	Sfx.ui(Sfx.CLICK)
	_mode = mode
	_paint_panel()


## Começa a run no local escolhido (se estiver aberto).
func start() -> bool:
	if _site_id == "" or not Regions.is_open(_save_data(), _site_id):
		return false
	Sfx.ui(Sfx.CONFIRM)
	start_requested.emit(_site_id, _mode)
	return true


## Esc/B: do painel volta para o ponto do mapa, do mapa para o mundo, do mundo fecha a tela.
func back() -> void:
	Sfx.ui(Sfx.BACK)
	if _view == "region":
		var owner_focus := get_viewport().gui_get_focus_owner()
		if owner_focus and _panel.is_ancestor_of(owner_focus) and _nodes.has(_site_id):
			(_nodes[_site_id] as Button).grab_focus()
			return
		_refresh_world()
		_show_view("world")
		var card: Button = _cards.get(_region_id)
		if card:
			card.grab_focus.call_deferred()
		return
	closed.emit()


## Texto do termômetro (checks): "você N · recomendado M · Veredito".
func power_text() -> String:
	return "%s · %s" % [_p_power.text, _p_verdict.text]


func state_text() -> String:
	return _p_state.text


# ---------------------------------------------------------------- construção

func _build_header() -> void:
	_title = UiStyle.label("MAPA-MÚNDI", UiStyle.bold, 22, UiStyle.GOLD)
	_title.position = Vector2(24, 20)
	_stage.add_child(_title)
	_sub = UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	_sub.position = Vector2(26, 54)
	_stage.add_child(_sub)
	var hint := UiStyle.label("SETAS  ESCOLHER     ENTER/A  CONFIRMAR     ESC/B  VOLTAR", UiStyle.regular, 10, UiStyle.MUTED)
	hint.position = Vector2(540, 40)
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


## Cartões das regiões: as que existem (abertas ou não) e as que ainda virão, apagadas.
func _build_world() -> void:
	_world = Control.new()
	_world.name = "Mundo"
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_world)
	var slot := 0
	for r in Regions.regions:
		var card := _card(slot, "Regiao_" + r.id)
		card.pressed.connect(open_region.bind(r.id))
		_cards[r.id] = card
		slot += 1
	for up: Array in Regions.upcoming:
		var card := _card(slot, "Regiao_gen%d" % int(up[0]))
		card.disabled = true
		card.focus_mode = Control.FOCUS_NONE
		_card_text(card, str(up[1]), "Geração %d" % int(up[0]), "Em breve.", LOCKED)
		_soon_cards.append(card)
		slot += 1


func _card(slot: int, card_name: String) -> Button:
	var b := Button.new()
	b.name = card_name
	b.position = CARD_ORIGIN + Vector2(float(slot % CARD_COLS) * (CARD.x + CARD_GAP), float(slot / CARD_COLS) * (CARD.y + CARD_GAP))
	b.size = CARD
	_style_button(b, UiStyle.PANEL, UiStyle.EDGE)
	var title := UiStyle.label("", UiStyle.bold, 20, UiStyle.TEXT)
	title.name = "Titulo"
	title.position = Vector2(18, 16)
	b.add_child(title)
	var gen := UiStyle.label("", UiStyle.regular, 11, UiStyle.MUTED)
	gen.name = "Geracao"
	gen.position = Vector2(20, 48)
	b.add_child(gen)
	var body := _body("", UiStyle.TEXT)
	body.name = "Corpo"
	body.position = Vector2(20, 76)
	body.size = Vector2(CARD.x - 40.0, CARD.y - 90.0)
	b.add_child(body)
	_world.add_child(b)
	return b


func _card_text(card: Button, title: String, gen: String, body: String, tint: Color) -> void:
	(card.get_node("Titulo") as Label).text = title
	(card.get_node("Titulo") as Label).add_theme_color_override("font_color", tint)
	(card.get_node("Geracao") as Label).text = gen
	(card.get_node("Corpo") as Label).text = body


func _build_region() -> void:
	_region_box = Panel.new()
	_region_box.name = "Regiao"
	_region_box.position = MAP_BOX.position
	_region_box.size = MAP_BOX.size
	_region_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_box.add_theme_stylebox_override("panel", UiStyle.box(Color("1d2a1c"), UiStyle.EDGE_HI, 2, 0))
	_stage.add_child(_region_box)
	_routes = Control.new()
	_routes.name = "Rotas"
	_routes.position = MAP_PAD
	_routes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_routes.draw.connect(_draw_routes)
	_region_box.add_child(_routes)
	var legend := _body("Dourado: vencido   ·   Cor do tipo: aberto   ·   Cinza: bloqueado   ·   Número: ordem sugerida", UiStyle.MUTED)
	legend.add_theme_font_size_override("font_size", 11)
	legend.position = Vector2(14, MAP_BOX.size.y - 24.0)
	legend.size = Vector2(MAP_BOX.size.x - 28.0, 20.0)
	_region_box.add_child(legend)


## Pontos dos locais (refeitos ao abrir a região: só uma existe hoje, mas o mapa já serve para N).
func _build_nodes(r: Regions.Region) -> void:
	if _nodes.has(r.sites[0].id):
		return
	# Outra região: os pontos da anterior saem já (o nome "Local_<id>" fica livre para os novos).
	for c: Control in _nodes.values() + _node_labels.values():
		_routes.remove_child(c)
		c.queue_free()
	_nodes.clear()
	_node_labels.clear()
	_routes.size = r.map_size
	for s in r.sites:
		var b := Button.new()
		b.name = "Local_" + s.id
		b.text = str(s.order)
		b.position = s.pos - Vector2(NODE, NODE) * 0.5
		b.size = Vector2(NODE, NODE)
		b.add_theme_font_override("font", UiStyle.bold)
		b.add_theme_font_size_override("font_size", 13)
		b.focus_entered.connect(select_site.bind(s.id))
		b.pressed.connect(_enter_panel.bind(s.id))
		_routes.add_child(b)
		_nodes[s.id] = b
		var l := Label.new()
		l.name = "Nome_" + s.id
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.position = s.pos + Vector2(-NODE_LABEL_W * 0.5, NODE * 0.5 + 2.0)
		l.size = Vector2(NODE_LABEL_W, 30)
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
		l.add_theme_constant_override("outline_size", 4)
		l.add_theme_constant_override("line_spacing", -2)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_routes.add_child(l)
		_node_labels[s.id] = l


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "PainelLocal"
	_panel.position = PANEL_BOX.position
	_panel.size = PANEL_BOX.size
	var box := UiStyle.box(UiStyle.PANEL, UiStyle.EDGE_HI, 2, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", box)
	_stage.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	_p_name = UiStyle.label("", UiStyle.bold, 16, UiStyle.GOLD, true)
	col.add_child(_p_name)
	_p_kind = UiStyle.label("", UiStyle.regular, 10, UiStyle.MUTED)
	col.add_child(_p_kind)
	_p_chips = HBoxContainer.new()
	_p_chips.add_theme_constant_override("separation", 6)
	col.add_child(_p_chips)
	_p_theme = _body("", UiStyle.TEXT)
	col.add_child(_p_theme)
	_p_info = _body("", UiStyle.MUTED)
	col.add_child(_p_info)
	_p_state = _body("", UiStyle.TEXT)
	col.add_child(_p_state)
	_p_reward = _body("", UiStyle.TEXT)
	col.add_child(_p_reward)
	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 6)
	col.add_child(modes)
	for m: String in Regions.MODES:
		var b := Button.new()
		b.name = "Modo_" + m
		b.text = str(MODE_NAME[m])
		b.custom_minimum_size = Vector2(0, 34)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", UiStyle.bold)
		b.add_theme_font_size_override("font_size", 12)
		b.focus_entered.connect(pick_mode.bind(m))
		b.pressed.connect(pick_mode.bind(m))
		modes.add_child(b)
		_mode_buttons[m] = b
	_p_mode_text = _body("", UiStyle.MUTED)
	col.add_child(_p_mode_text)
	_p_power = _body("", UiStyle.TEXT)
	col.add_child(_p_power)
	_thermo = Control.new()
	_thermo.name = "Termometro"
	_thermo.custom_minimum_size = Vector2(0, THERMO_H)
	_thermo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thermo.draw.connect(_draw_thermo)
	col.add_child(_thermo)
	_p_verdict = UiStyle.label("", UiStyle.bold, 11, UiStyle.TEXT)
	col.add_child(_p_verdict)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(gap)
	_start = Button.new()
	_start.name = "Iniciar"
	_start.text = "Iniciar"
	_start.custom_minimum_size = Vector2(0, 46)
	_start.add_theme_font_override("font", UiStyle.bold)
	_start.add_theme_font_size_override("font_size", 18)
	_start.pressed.connect(start)
	col.add_child(_start)
	_style_gold(_start)
	# Foco preso no painel: modos em linha, "Iniciar" embaixo (Esc volta ao mapa).
	var first: Button = _mode_buttons[Regions.MODES[0]]
	var last: Button = _mode_buttons[Regions.MODES[Regions.MODES.size() - 1]]
	first.focus_neighbor_left = first.get_path_to(first)
	last.focus_neighbor_right = last.get_path_to(last)
	for m: String in Regions.MODES:
		var b: Button = _mode_buttons[m]
		b.focus_neighbor_bottom = b.get_path_to(_start)
		b.focus_neighbor_top = b.get_path_to(b)
	_start.focus_neighbor_left = _start.get_path_to(_start)
	_start.focus_neighbor_right = _start.get_path_to(_start)
	_start.focus_neighbor_bottom = _start.get_path_to(_start)


func _body(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", BODY)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- estado

func _show_view(which: String) -> void:
	_view = which
	_world.visible = which == "world"
	_region_box.visible = which == "region"
	_panel.visible = which == "region"
	var save := _save_data()
	if which == "world":
		_title.text = "MAPA-MÚNDI"
		_sub.text = "ESCOLHA UMA REGIÃO"
	else:
		var r := Regions.region(_region_id)
		_title.text = r.name.to_upper()
		_sub.text = "%d / %d LOCAIS VENCIDOS   ·   %d / %d INSÍGNIAS" % [Regions.sites_won(save, r.id), r.sites.size(),
			Regions.badge_count(save, r.id), r.gyms()]


func _refresh_world() -> void:
	var save := _save_data()
	for i in Regions.regions.size():
		var r := Regions.regions[i]
		var card: Button = _cards[r.id]
		var open_now := Regions.region_open(save, r.id)
		card.disabled = not open_now
		var body := "%d / %d locais vencidos · %d / %d insígnias\n%s" % [Regions.sites_won(save, r.id), r.sites.size(),
			Regions.badge_count(save, r.id), r.gyms(), r.unlock_text]
		if not open_now:
			body = "Vença o final de %s para abrir." % Regions.regions[i - 1].name
		elif Regions.region_done(save, r.id) and r.champion_title != "":
			# Região concluída (fatia K7): o selo e o que ela liberou no lugar da promessa.
			body = "%d / %d locais vencidos · %d / %d insígnias\n%s · %s" % [Regions.sites_won(save, r.id), r.sites.size(),
				Regions.badge_count(save, r.id), r.gyms(), r.champion_title, r.done_text]
		_card_text(card, r.name, "Geração %d   ·   %s" % [r.gen, "ABERTA" if open_now else "BLOQUEADA"], body,
			UiStyle.GOLD if open_now else LOCKED)
	# A região seguinte ainda não existe (fatia K7): com a última concluída, o primeiro cartão "em breve" dá o aviso dela.
	if not _soon_cards.is_empty() and not Regions.regions.is_empty():
		var last := Regions.regions[Regions.regions.size() - 1]
		var up: Array = Regions.upcoming[0]
		var done := Regions.region_done(save, last.id)
		_card_text(_soon_cards[0], str(up[1]), "Geração %d" % int(up[0]),
			("%s concluída.\n%s" % [last.name, Regions.next_region_text(last.id)]) if done else "Em breve.", UiStyle.GOLD if done else LOCKED)


func _enter_panel(id: String) -> void:
	select_site(id)
	(_mode_buttons[_mode] as Button).grab_focus()


func _paint_nodes() -> void:
	var save := _save_data()
	for id: String in _nodes.keys():
		var s := Regions.site(id)
		var b: Button = _nodes[id]
		var open_now := Regions.is_open(save, id)
		var won := Regions.site_won(save, id)
		var fill := WON if won else (UiIcons.type_color(s.types[0]) if open_now else LOCKED)
		var edge := UiStyle.GOLD if id == _site_id else Color(0, 0, 0, 0.8)
		_style_button(b, fill, edge, 3 if id == _site_id else 2)
		b.add_theme_color_override("font_color", Color("2a1f05") if won else (Color.WHITE if open_now else Color("9aa39b")))
		var l: Label = _node_labels[id]
		var tag := "VENCIDO" if won else ("×%s" % _num(s.threat) if open_now else "BLOQUEADO")
		l.text = "%s\n%s" % [s.name, tag]
		l.add_theme_color_override("font_color", UiStyle.GOLD if id == _site_id else (UiStyle.TEXT if open_now or won else UiStyle.MUTED))
	_routes.queue_redraw()


func _paint_panel() -> void:
	var s := Regions.site(_site_id)
	if s == null:
		return
	var save := _save_data()
	_p_name.text = s.name
	_p_kind.text = "%s   ·   ORDEM SUGERIDA %d" % [str(KIND_NAME.get(s.kind, "")).to_upper(), s.order]
	for child in _p_chips.get_children():
		child.queue_free()
	for t in s.types:
		var chip := UiStyle.label(" %s " % Mastery.type_name(t), UiStyle.bold, 10, Color.WHITE)
		chip.add_theme_stylebox_override("normal", UiStyle.box(UiIcons.type_color(t), Color(1, 1, 1, 0.35), 1, 0))
		_p_chips.add_child(chip)
	_p_theme.text = s.theme
	var lines: Array[String] = []
	var mins := s.duration_s / 60
	match s.kind:
		Regions.KIND_GYM:
			var gym := Gyms.of(s.id)
			if gym != null:
				# Luta do líder de verdade (fatia K3): a equipe, a arena e a dica de contra-tipo vêm de data/gyms.json.
				lines.append("Duração: %d min de horda + luta contra %s" % [mins, gym.leader])
				lines.append("Tipo do líder: %s" % Mastery.type_name(gym.badge_type))
				lines.append("Equipe: %s" % gym.team_text())
				lines.append("Arena: %s" % gym.arena_text)
				lines.append("Dica: golpes de %s" % Gyms.counter_text(gym.badge_type))
			var bonus := Regions.badge_bonus_text(s.id)
			if bonus != "":
				lines.append("%s: %s" % [s.badge_name, bonus])
		Regions.KIND_FINAL:
			# Final da região (fatia K7): o chefe com a ameaça do local, a dica de tipos do elenco e o que vencer libera.
			lines.append("Duração: %d min + %s" % [mins, s.boss_name])
			lines.append("Chefe: %s, com a ameaça do local na vida e no dano" % s.boss_name)
			var fhint := Regions.counter_types(s.id)
			if not fhint.is_empty():
				lines.append("Dica: golpes de %s" % Gyms.types_text(fhint))
		_:
			var th := SiteTheme.of(s.id)
			lines.append("Duração: %d min + %s" % [int(th.run_s) / 60, th.finale_name()])
			if th.event_name() != "":
				lines.append("Evento: %s" % th.event_name())
			var hint := Regions.counter_types(s.id)
			if not hint.is_empty():
				lines.append("Dica: golpes de %s" % Gyms.types_text(hint))
	lines.append("Ameaça: ×%s na vida e no dano dos selvagens" % _num(s.threat))
	_p_info.text = "\n".join(lines)
	var reason := Regions.lock_reason(save, s.id)
	var best := Regions.site_best(save, s.id)
	if reason != "":
		_p_state.text = "Bloqueado: " + reason
		_p_state.add_theme_color_override("font_color", UiStyle.RED)
	elif best >= 0:
		_p_state.text = "Vencido (melhor: %s)" % str(MODE_NAME[Regions.MODES[best]])
		_p_state.add_theme_color_override("font_color", WON)
	else:
		_p_state.text = "Aberto"
		_p_state.add_theme_color_override("font_color", UiStyle.GREEN)
	_p_reward.text = ("Primeira vitória (já recebida): " if best >= 0 else "Primeira vitória: ") + Regions.reward_text(s.id)
	for m: String in _mode_buttons.keys():
		var on := m == _mode
		var b: Button = _mode_buttons[m]
		_style_button(b, Color("3a2a16") if on else UiStyle.PANEL_HI, UiStyle.GOLD if on else UiStyle.EDGE)
		b.add_theme_color_override("font_color", UiStyle.GOLD if on else UiStyle.TEXT)
		b.add_theme_color_override("font_focus_color", UiStyle.GOLD if on else UiStyle.TEXT)
	_p_mode_text.text = str(MODE_TEXTS[_mode])
	_power_player = _player_power(save)
	_power_rec = Regions.recommended_power(s.id, _mode)
	_p_power.text = "Poder: você %d · recomendado %d" % [_power_player, _power_rec]
	var v := Regions.verdict(_power_player, _power_rec)
	_p_verdict.text = VERDICT_TEXT[v].to_upper()
	_p_verdict.add_theme_color_override("font_color", VERDICT_COLOR[v])
	_thermo.queue_redraw()
	_start.disabled = reason != ""
	_start.text = "Iniciar" if reason == "" else "Bloqueado"
	if _view == "region":
		_show_view("region")


## Poder estimado do jogador (Regions.player_power): pontos de melhoria da linha do parceiro, maior nível de maestria
## entre os tipos dele e insígnias de todas as regiões.
func _player_power(save: Dictionary) -> int:
	var cfg := get_node_or_null("/root/RunConfig")
	var dex := int(cfg.dex) if cfg else SaveGame.STARTER_DEX
	var up := get_node_or_null("/root/Upgrades")
	var points := int(up.call("spent", dex)) if up else 0
	var mastery := 0
	for t in Mastery.types_of(dex):
		mastery = maxi(mastery, Mastery.level(str(t)))
	return Regions.player_power(points, mastery, Regions.badge_total(save))


func _draw_routes() -> void:
	var r := Regions.region(_region_id)
	if r == null:
		return
	var save := _save_data()
	for link in r.links:
		var a := r.sites[link.x]
		var b := r.sites[link.y]
		var lit := Regions.is_open(save, a.id) and Regions.is_open(save, b.id)
		_routes.draw_line(a.pos, b.pos, Color(0, 0, 0, 0.5), 7.0)
		_routes.draw_line(a.pos, b.pos, ROUTE_OPEN if lit else ROUTE, 3.0)


## Barra do termômetro: cheia até o poder do jogador, com a marca do recomendado (escala até 2× o recomendado).
func _draw_thermo() -> void:
	var w := _thermo.size.x
	var h := _thermo.size.y
	var top := float(_power_rec) * 2.0
	_thermo.draw_rect(Rect2(0, 0, w, h), Color(0, 0, 0, 0.6))
	var v := Regions.verdict(_power_player, _power_rec)
	var fill := clampf(float(_power_player) / top, 0.0, 1.0)
	_thermo.draw_rect(Rect2(2, 2, (w - 4.0) * fill, h - 4.0), VERDICT_COLOR[v].darkened(0.15))
	var x := 2.0 + (w - 4.0) * 0.5
	_thermo.draw_rect(Rect2(x - 1.0, -3.0, 3.0, h + 6.0), Color.WHITE)


func _save_data() -> Dictionary:
	var save := get_node_or_null("/root/SaveGame")
	return save.call("data") if save else {}


func _style_button(b: Button, fill: Color, edge: Color, width := 2) -> void:
	b.add_theme_stylebox_override("normal", UiStyle.box(fill, edge, width, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(fill, edge, width, 0))
	b.add_theme_stylebox_override("disabled", UiStyle.box(fill.darkened(0.3), edge, width, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(fill.lightened(0.12), UiStyle.GOLD, width, 0))
	b.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), Color.WHITE, 2, 0))


func _style_gold(b: Button) -> void:
	b.add_theme_stylebox_override("normal", UiStyle.box(Color("f0a31e"), Color("fff7d6"), 3, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("ffe37a"), Color("fff7d6"), 3, 0))
	b.add_theme_stylebox_override("focus", UiStyle.box(Color("ffe37a"), Color("fff7d6"), 3, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color("d4890f"), Color("fff7d6"), 3, 0))
	b.add_theme_stylebox_override("disabled", UiStyle.box(Color("5d554a"), Color("8a8170"), 3, 0))
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, Color("3a2300"))
	b.add_theme_color_override("font_disabled_color", Color("c9bfa6"))


## 0.85 -> "0,85".
static func _num(x: float) -> String:
	return ("%.2f" % x).replace(".", ",")
