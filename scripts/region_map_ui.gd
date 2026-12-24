extends Control

## Mapa-múndi e mapa regional em pixel art cartográfica (planos docs/plans/2026-12-09-regioes-estrutura.md
## e 2026-12-09-kanto.md).
## Tela cheia do acampamento, aberta pelo "Partir" da aba Jogar (title_screen.gd).
## - Mundo: mapa-múndi 616×256 em escala 2× (1232×512) com shader de ondas/nuvens, marcadores por região
##   e Barra Inferior do Cartógrafo.
## - Região (plano docs/plans/2026-12-11-mapa-kanto.md): mapa regional em escala 2× (800×560) com pinos MapArt,
##   plaquinhas curtas com selo de opcional, a estrada do local escolhido acesa (data/map_trails.json), seta do
##   próximo passo, legenda com ícones e painel lateral: o que é o local, estado e dependências, ficha, quadro da
##   dificuldade, termômetro de poder e "Iniciar". Nada aqui redesenha por quadro: só quando a escolha muda.
## Só lê Regions (dados e progresso); quem começa a run é title_screen (`start_requested`).
## Teclado e controle: setas/direcional andam entre os locais (o foco escolhe), Enter/A vai para o painel,
## Esc/B volta um nível (`back`, chamado pelo title_screen).

signal closed
signal start_requested(site_id: String, mode: String)

const RUN_END := preload("res://scripts/run_end_ui.gd")
const MODE_NAME: Dictionary = RUN_END.MODE_NAME
const MapArt := preload("res://scripts/map_art.gd")
const MAP_SHADER := preload("res://shaders/pixel_map.gdshader")
const KIND_NAME := {"special": "Local especial", "gym": "Ginásio", "final": "Final da região", "league": "Liga de Kanto"}
const VERDICT_TEXT: Array[String] = ["Arriscado", "Equilibrado", "Tranquilo"]
const VERDICT_COLOR: Array[Color] = [UiStyle.RED, UiStyle.GOLD, UiStyle.GREEN]

## Composição em 1280 × 720 (UiStyle.stage).
const WORLD_FRAME := Rect2(24, 80, 1232, 512)
const WORLD_BAR := Rect2(24, 600, 1232, 102)
const WORLD_PIN_BOX := Vector2(40, 44)
const MAP_BOX := Rect2(24, 84, 848, 612)
const MAP_PAD := Vector2(24, 26) ## o quadro do mapa (Region.map_size = 800×560) dentro de MAP_BOX
const PANEL_BOX := Rect2(888, 84, 368, 612)
const NODE := 38.0
const PLAQUE_H := 16.0 ## altura da plaquinha de nome de um local
const TAG_H := 12.0 ## altura do selo ("OPCIONAL", "VENÇA ANTES") preso à plaquinha
const TRAIL_ARROW := 44.0 ## px entre as setas da trilha acesa
const TRAILS_PATH := "res://data/map_trails.json"
const THERMO_H := 14.0
## Boato das três penas (KeyItems.world_hint): ponto do mar, em px da tela do mapa-múndi, e as penas em volta dele, cada uma
## com a ponta para dentro. O ponto é o meio do anel de ilhotas ao sul de Johto. Tudo em px pares: a arte do mapa sai em 2×.
const HINT_SEA := Vector2(706, 464)
const HINT_FEATHERS := [["feather_flame", Vector2(-60, -22), false, true], ["feather_storm", Vector2(-60, 26), false, false], ["feather_frost", Vector2(60, 26), true, false]]
const HINT_STEP_S := 0.28 ## s por passo da animação das penas
const HINT_PUSH: Array[int] = [0, 0, 2, 4, 2, 0, 0, 0] ## px que a pena avança para o mar em cada passo
const REVEAL_S := 1.2 ## s da névoa abrindo sobre um local secreto recém-descoberto
const REVEAL_FLASH := 4 ## quadro da névoa (MapArt.fog) em que o "?" vira clarão; no seguinte entra o pino de verdade
## Esboço do painel secreto, em px de arte: alto com um bilhete só, baixo quando há mais (os três da Estrada Vitória).
const SKETCH := Vector2i(148, 96)
const SKETCH_LOW := Vector2i(148, 54)
const NOTE_INK := Color("3d2712")
const NOTE_INK_FADED := Color("54452f")

## Paleta cartográfica quente (madeira escura, ouro antigo, pergaminho).
const BG_TOP := Color("0d0b09")
const BG_BOT := Color("18130d")
const WOOD_PANEL := Color("16110c")
const WOOD_CARD := Color("201811")
const BRASS := Color("b88b3a")
const BRASS_HI := Color("ffe27a")
const BRASS_DIM := Color("5e4b2c")
const PARCHMENT := Color("f0e2c4")
const PARCHMENT_MUTED := Color("bfa984")
const OPTIONAL := Color("7fd0b8") ## azinhavre: tudo que marca um local opcional
const OPTIONAL_FILL := Color("10241ff0")
const LOCKED := Color("7d8a94")
const LOCKED_TEXT := Color("aab5be") ## nome de local bloqueado na plaquinha (legível sobre o mapa)
const WON := Color("e0b84a")
const BODY := 13 ## texto corrido do painel (fonte padrão, mais legível que a de pixel)
const SMALL := 12 ## ficha do local e quadro da dificuldade (muitas linhas num painel apertado)
const FX_COLS: Array[float] = [66.0, 50.0, 50.0, 50.0, 0.0] ## larguras do quadro da dificuldade (a última estica)
const FX_ROW_NAME: Array[String] = ["Você", "Selvagens", "Chefes"] ## linhas de Difficulty.table()
const SCROLL_STEP := 40 ## px por toque de cima/baixo na rolagem dos detalhes
const TONE_COLOR := {1: UiStyle.GREEN, -1: UiStyle.RED, 0: PARCHMENT}

## Lado da plaquinha de cada local (o padrão é embaixo), escolhido para não tapar marcos do mapa de Kanto.
const SITE_ANCHORS := {"victory_road": "right", 
	"safari_zone": "right",
	"seafoam_islands": "right",
	"pewter_gym": "top",
	"cerulean_cave": "top",
	"cerulean_gym": "right",
	"celadon_gym": "top",
	"vermilion_gym": "right",
}
const WORLD_ANCHORS := {
	"hoenn": "top",
}

var _view := "world"
var _region_id := ""
var _site_id := ""
var _mode := "easy"
var _anim_t := 0.0 ## só o mapa-múndi anima por quadro
var _world_focus_id := ""
var _world_hint := "" ## boato das três penas, "" enquanto falta alguma (relido em _refresh_world)

var _stage: Control
var _title: Label
var _sub: Label

var _world: Control
var _world_frame: Control
var _world_tex: TextureRect
var _world_fx: Control
var _world_bar: PanelContainer
var _wb_name: Label
var _wb_badge: Label
var _wb_summary: Label
var _wb_hint: Label
var _wb_enter: Button
var _cards: Dictionary = {} ## id da região -> Button
var _soon_cards: Array[Button] = [] ## cartões das regiões que ainda não existem (Regions.upcoming), na ordem
var _soon_meta: Array[Dictionary] = [] ## dados extras para a Barra Inferior do Cartógrafo

var _region_box: Control
var _region_map_tex: TextureRect
var _region_fallback: ColorRect
var _routes: Control ## camada dos locais; desenha a trilha do escolhido
var _reticle: Control
var _next_mark: Control
var _trails: Dictionary = {} ## região -> local -> exigido -> PackedVector2Array (data/map_trails.json)
var _nodes: Dictionary = {} ## id do local -> Button
var _node_labels: Dictionary = {} ## id do local -> Label
var _fogs: Dictionary = {} ## id do local secreto -> TextureRect da névoa, por baixo dos pinos
var _hops: Dictionary = {} ## id do local com boato -> Tween do pulinho do balão
var _panel: PanelContainer
var _panel_rivets: Control
var _p_name: Label
var _p_kind: Label
var _p_need: Label ## selo OBRIGATÓRIO / OPCIONAL / FINAL
var _p_status: PanelContainer
var _p_unlocks: Label
var _p_facts: RichTextLabel ## ficha do local (chave em latão, valor em pergaminho)
var _p_chips: HBoxContainer
var _p_theme: Label
var _p_info: Label ## a mesma ficha em texto puro, oculta (lida pelos checks)
var _p_state: Label
var _p_reward: Label
var _p_hard: Label ## visual extra do Difícil (Regions.hard_reward_text)
var _mode_buttons: Dictionary = {}
var _p_scroll: ScrollContainer ## detalhes do local; rola quando o texto (ginásios) não cabe
var _p_secret: PanelContainer ## quadro de pistas, no lugar dos detalhes de um local secreto
var _p_clues: VBoxContainer
var _p_known: Array[Control] = [] ## partes do painel que só fazem sentido num local revelado
var _p_mode_fx: Dictionary = {} ## modo -> quadro da dificuldade (os três empilhados; só o do modo aparece)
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
	_load_trails()
	_build_header()
	_build_world()
	_build_region()
	_build_panel()
	_refresh_world()
	_show_view("world")


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_anim_t += delta
	if _view == "world":
		_update_world_anim()


# ---------------------------------------------------------------- API (title_screen e checks)

## Abre no mapa-múndi, com a dificuldade da última escolha.
func open(mode := "") -> void:
	if MODE_NAME.has(mode):
		_mode = mode
	_refresh_world()
	_show_view("world")


func focus_default() -> void:
	if _view == "world":
		var first: Button = _cards.get(Regions.current_region(_save_data())) if not Regions.regions.is_empty() else null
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
	_reveal_new(r)
	(_nodes[target] as Button).grab_focus.call_deferred()
	return true


## Mostra o local `id` no painel (o foco num ponto do mapa também chama isto).
func select_site(id: String) -> void:
	var s := Regions.site(id)
	if s == null or s.region != _region_id:
		return
	if id != _site_id:
		_p_scroll.scroll_vertical = 0
	_site_id = id
	_paint_nodes()
	_paint_panel()


## Locais secretos que o jogador acabou de descobrir: a névoa do pino abre uma vez só, na primeira visita ao mapa depois do
## achado (marcado em stats["reveal_<local>"]).
func _reveal_new(r: Regions.Region) -> void:
	var save := _save_data()
	var stats: Dictionary = save.get("stats", {})
	var wrote := false
	for s in r.sites:
		if s.req_keys.is_empty() or Regions.debug_open() or Regions.knowledge(save, s.id) != Regions.REVEALED or stats.has("reveal_" + s.id):
			continue
		stats["reveal_" + s.id] = 1
		wrote = true
		_play_reveal(s.id)
	var sg := get_node_or_null("/root/SaveGame")
	if wrote and sg != null:
		sg.call("commit", "reveal")


## A névoa abre em passos (MapArt.fog): o "?" some num clarão e o pino e a placa aparecem no meio dela. Só anima agora:
## acabou, o mapa volta a ficar parado.
func _play_reveal(id: String) -> void:
	var node: Button = _nodes[id]
	var pin := node.get_node("Pin") as TextureRect
	var fog_rect: TextureRect = _fogs[id]
	var old := MapArt.site_pin_secret(true)
	var mark := _pixel_rect(Vector2(old.get_size()) * 2.0, old)
	mark.position = ((node.size - mark.size) * 0.5).round()
	node.add_child(mark)
	pin.modulate.a = 0.0
	(node.get_node("Ordem") as Control).modulate.a = 0.0
	(_node_labels[id] as Control).modulate.a = 0.0
	fog_rect.set_meta("busy", true)
	fog_rect.visible = true
	fog_rect.texture = MapArt.fog(1)
	var tw := fog_rect.create_tween()
	for step in range(2, MapArt.FOG_STEPS):
		tw.tween_interval(REVEAL_S / float(MapArt.FOG_STEPS - 1))
		tw.tween_callback(_reveal_step.bind(id, step, mark))
	tw.tween_interval(REVEAL_S / float(MapArt.FOG_STEPS - 1))
	tw.tween_callback(func() -> void:
		mark.queue_free()
		fog_rect.set_meta("busy", false)
		fog_rect.visible = false)
	Sfx.ui(Sfx.LEGEND)


func _reveal_step(id: String, step: int, mark: TextureRect) -> void:
	(_fogs[id] as TextureRect).texture = MapArt.fog(step)
	if step == REVEAL_FLASH:
		var pin := (_nodes[id] as Button).get_node("Pin") as TextureRect
		mark.texture = MapArt.flash_of(pin.texture)
		mark.size = pin.size
		mark.position = pin.position
	elif step == REVEAL_FLASH + 1:
		mark.visible = false # solto só no fim: os passos seguintes ainda o recebem
		for c: Control in [(_nodes[id] as Button).get_node("Pin"), (_nodes[id] as Button).get_node("Ordem"), _node_labels[id]]:
			c.modulate.a = 1.0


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
	_title.position = Vector2(24, 18)
	_stage.add_child(_title)
	_sub = UiStyle.label("", UiStyle.regular, 11, PARCHMENT_MUTED)
	_sub.position = Vector2(26, 52)
	_stage.add_child(_sub)
	var hint := UiStyle.label("SETAS  ESCOLHER     ENTER/A  CONFIRMAR     ESC/B  VOLTAR", UiStyle.regular, 10, PARCHMENT_MUTED)
	hint.position = Vector2(520, 38)
	_stage.add_child(hint)
	var back_btn := Button.new()
	back_btn.name = "Voltar"
	back_btn.text = "VOLTAR [ESC]"
	back_btn.focus_mode = Control.FOCUS_NONE
	back_btn.position = Vector2(1106, 24)
	back_btn.size = Vector2(150, 36)
	back_btn.add_theme_font_override("font", UiStyle.bold)
	back_btn.add_theme_font_size_override("font_size", 12)
	back_btn.pressed.connect(back)
	for state in ["normal", "pressed", "focus"]:
		back_btn.add_theme_stylebox_override(state, UiStyle.box(Color("3a2915"), BRASS_HI, 2, 0))
	back_btn.add_theme_stylebox_override("hover", UiStyle.box(Color("5c4020"), BRASS_HI, 2, 0))
	back_btn.add_theme_color_override("font_color", UiStyle.GOLD)
	back_btn.add_theme_color_override("font_hover_color", UiStyle.GOLD)
	_stage.add_child(back_btn)


## Mapa-múndi em pixel art + marcadores geográficos + Barra Inferior do Cartógrafo.
func _build_world() -> void:
	_world = Control.new()
	_world.name = "Mundo"
	_world.set_anchors_preset(Control.PRESET_FULL_RECT)
	_world.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_world)

	_world_frame = Control.new()
	_world_frame.name = "MolduraMundo"
	_world_frame.position = WORLD_FRAME.position
	_world_frame.size = WORLD_FRAME.size
	_world_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(_world_frame)

	var frame_back := Panel.new()
	frame_back.position = Vector2(-3, -3)
	frame_back.size = WORLD_FRAME.size + Vector2(6, 6)
	frame_back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_back.add_theme_stylebox_override("panel", UiStyle.box(WOOD_PANEL, Color("5a3d1f"), 2, 0))
	_world_frame.add_child(frame_back)

	var world_tex := _load_map_texture("res://assets/maps/world_map.png")
	_world_tex = _pixel_rect(WORLD_FRAME.size, world_tex)
	_world_tex.name = "MapaMundoArte"
	_world_tex.material = _map_shader_mat(Vector2(616.0, 256.0))
	_world_frame.add_child(_world_tex)

	var frame_border := Panel.new()
	frame_border.position = Vector2.ZERO
	frame_border.size = WORLD_FRAME.size
	frame_border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame_border.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0), BRASS, 2, 0))
	_world_frame.add_child(frame_border)
	_add_corner_rivets(_world_frame, WORLD_FRAME.size, 0.0)

	_world_fx = Control.new()
	_world_fx.name = "MundoBrilho"
	_world_fx.position = Vector2.ZERO
	_world_fx.size = WORLD_FRAME.size
	_world_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world_fx.draw.connect(_draw_world_fx)
	_world_frame.add_child(_world_fx)

	for r in Regions.regions:
		var anchor := str(WORLD_ANCHORS.get(r.id, "bottom"))
		var marker := _world_marker("Regiao_" + r.id, r.world_pos, anchor, false)
		marker.pressed.connect(open_region.bind(r.id))
		marker.focus_entered.connect(_focus_world_region.bind(r.id))
		marker.mouse_entered.connect(_focus_world_region.bind(r.id))
		_cards[r.id] = marker
		if _world_focus_id == "":
			_world_focus_id = r.id

	for up: Array in Regions.upcoming:
		var gen := int(up[0])
		var name_str := str(up[1])
		var wp := up[2] as Vector2 if up.size() >= 3 and up[2] is Vector2 else Vector2(120, 120)
		var anchor := str(WORLD_ANCHORS.get(name_str.to_lower(), "bottom"))
		var marker := _world_marker("Regiao_gen%d" % gen, wp, anchor, true)
		marker.disabled = true
		marker.focus_mode = Control.FOCUS_NONE
		var soon_id := "gen%d" % gen
		marker.mouse_entered.connect(_preview_upcoming.bind(soon_id))
		marker.mouse_exited.connect(_reset_world_preview)
		_card_text(marker, name_str, "Geração %d" % gen, "Em breve.", LOCKED)
		_soon_cards.append(marker)
		_soon_meta.append({"id": soon_id, "gen": gen, "name": name_str, "pos": wp})

	_build_world_bar()


func _world_marker(marker_name: String, world_pos: Vector2, anchor: String, is_locked: bool) -> Button:
	var b := Button.new()
	b.name = marker_name
	b.size = WORLD_PIN_BOX
	b.position = (world_pos - WORLD_PIN_BOX * 0.5).round()
	b.clip_contents = false
	_style_pin_button(b)

	var pin_tex: Texture2D = MapArt.world_pin_locked() if is_locked else MapArt.world_pin_open()
	var pin_sz := Vector2(pin_tex.get_size()) * 2.0
	var pin := _pixel_rect(pin_sz, pin_tex)
	pin.name = "Pin"
	pin.position = ((WORLD_PIN_BOX - pin_sz) * 0.5).round()
	b.add_child(pin)

	var plaque := Label.new()
	plaque.name = "Placa"
	plaque.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plaque.clip_text = true
	plaque.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
	plaque.add_theme_font_override("font", UiStyle.bold)
	plaque.add_theme_font_size_override("font_size", 10 if not is_locked else 9)
	plaque.add_theme_constant_override("line_spacing", -1)
	plaque.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pw := 124.0 if not is_locked else 108.0
	var ph := 28.0 if not is_locked else 25.0
	var px := (WORLD_PIN_BOX.x - pw) * 0.5
	var py := WORLD_PIN_BOX.y + 2.0 if anchor == "bottom" else -ph - 2.0
	# Mantém a plaquinha dentro da moldura do mapa-múndi.
	var abs_pos := b.position + Vector2(px, py)
	abs_pos.x = clampf(abs_pos.x, 4.0, WORLD_FRAME.size.x - pw - 4.0)
	abs_pos.y = clampf(abs_pos.y, 4.0, WORLD_FRAME.size.y - ph - 4.0)
	plaque.position = (abs_pos - b.position).round()
	plaque.size = Vector2(pw, ph)
	b.add_child(plaque)

	# Rótulos de dados compatíveis com os checks (mantidos ocultos; a Barra Inferior os exibe).
	for child_name: String in ["Titulo", "Geracao", "Corpo"]:
		var lbl := Label.new()
		lbl.name = child_name
		lbl.visible = false
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(lbl)

	_world_frame.add_child(b)
	return b


func _build_world_bar() -> void:
	_world_bar = PanelContainer.new()
	_world_bar.name = "BarraCartografo"
	_world_bar.position = WORLD_BAR.position
	_world_bar.size = WORLD_BAR.size
	var box := UiStyle.box(WOOD_PANEL, BRASS, 2, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(14)
	_world_bar.add_theme_stylebox_override("panel", box)
	_world.add_child(_world_bar)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 18)
	_world_bar.add_child(hbox)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(260, 0)
	left.add_theme_constant_override("separation", 6)
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hbox.add_child(left)

	_wb_name = UiStyle.label("KANTO", UiStyle.bold, 20, UiStyle.GOLD)
	left.add_child(_wb_name)

	_wb_badge = UiStyle.label(" GERAÇÃO 1 · ABERTA ", UiStyle.bold, 10, Color.WHITE)
	_wb_badge.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(_wb_badge)

	var mid := VBoxContainer.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mid.add_theme_constant_override("separation", 4)
	hbox.add_child(mid)

	_wb_summary = _body("", PARCHMENT)
	mid.add_child(_wb_summary)

	_wb_hint = UiStyle.label("", UiStyle.regular, 10, PARCHMENT_MUTED)
	mid.add_child(_wb_hint)

	_wb_enter = Button.new()
	_wb_enter.name = "EntrarRegiao"
	_wb_enter.text = "ENTRAR [ENTER]"
	_wb_enter.focus_mode = Control.FOCUS_NONE
	_wb_enter.custom_minimum_size = Vector2(210, 48)
	_wb_enter.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_wb_enter.add_theme_font_override("font", UiStyle.bold)
	_wb_enter.add_theme_font_size_override("font_size", 14)
	_wb_enter.pressed.connect(_enter_focused_region)
	_style_gold(_wb_enter)
	hbox.add_child(_wb_enter)

	var bar_rivets := Control.new()
	bar_rivets.name = "RebitesBarra"
	bar_rivets.position = WORLD_BAR.position
	bar_rivets.size = WORLD_BAR.size
	bar_rivets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world.add_child(bar_rivets)
	_add_corner_rivets(bar_rivets, WORLD_BAR.size, 2.0)


func _card_text(card: Button, title: String, gen: String, body: String, tint: Color) -> void:
	(card.get_node("Titulo") as Label).text = title
	(card.get_node("Titulo") as Label).add_theme_color_override("font_color", tint)
	(card.get_node("Geracao") as Label).text = gen
	(card.get_node("Corpo") as Label).text = body
	var plaque := card.get_node_or_null("Placa") as Label
	if plaque != null:
		var is_open_card := not card.disabled
		var sub_tag := ""
		if is_open_card:
			var save := _save_data()
			var r := _region_from_card(card)
			if r != null:
				var badges := Regions.badge_count(save, r.id)
				var gyms := r.gyms()
				sub_tag = ("CAMPEÃO · %d/%d" if Regions.region_done(save, r.id) else "ABERTA · %d/%d") % [badges, gyms]
			else:
				sub_tag = "ABERTA"
			plaque.text = "%s\n%s" % [title.to_upper(), sub_tag]
			plaque.add_theme_color_override("font_color", BRASS_HI)
			plaque.add_theme_stylebox_override("normal", _plaque_box(Color("17110ceb"), BRASS_HI))
		else:
			plaque.text = "%s\n%s · BLOQ." % [title.to_upper(), gen.to_upper().replace("GERAÇÃO ", "GEN ")]
			plaque.add_theme_color_override("font_color", Color("b9c5cf"))
			plaque.add_theme_stylebox_override("normal", _plaque_box(Color("111519e0"), Color("4a5763")))


func _region_from_card(card: Button) -> Regions.Region:
	for rid: String in _cards.keys():
		if _cards[rid] == card:
			return Regions.region(rid)
	return null


func _build_region() -> void:
	_region_box = Panel.new()
	_region_box.name = "Regiao"
	_region_box.position = MAP_BOX.position
	_region_box.size = MAP_BOX.size
	_region_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_box.add_theme_stylebox_override("panel", UiStyle.box(WOOD_PANEL, BRASS, 2, 0))
	_stage.add_child(_region_box)

	_region_fallback = ColorRect.new()
	_region_fallback.name = "MapaFundo"
	_region_fallback.position = MAP_PAD
	_region_fallback.size = Vector2(800, 560)
	_region_fallback.color = Color("1d2a1c")
	_region_fallback.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_box.add_child(_region_fallback)

	_region_map_tex = _pixel_rect(Vector2(800, 560))
	_region_map_tex.name = "MapaRegionalArte"
	_region_map_tex.position = MAP_PAD
	_region_box.add_child(_region_map_tex)

	var inner_rim := Panel.new()
	inner_rim.name = "BordaMapa"
	inner_rim.position = MAP_PAD - Vector2.ONE
	inner_rim.size = Vector2(802, 562)
	inner_rim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inner_rim.add_theme_stylebox_override("panel", UiStyle.box(Color(0, 0, 0, 0), BRASS_DIM, 1, 0))
	_region_box.add_child(inner_rim)

	# Camada dos locais: por baixo dos pinos ela desenha a trilha do local escolhido (só quando a escolha muda).
	_routes = Control.new()
	_routes.name = "Rotas"
	_routes.position = MAP_PAD
	_routes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_routes.draw.connect(_draw_trails)
	_region_box.add_child(_routes)

	# Mira do local escolhido e seta do próximo passo: desenhadas uma vez; o pulso é um Tween (sem redesenho).
	_reticle = _marker("Mira", _draw_reticle)
	var pulse := _reticle.create_tween().set_loops()
	pulse.tween_property(_reticle, "modulate:a", 0.5, 0.5).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(_reticle, "modulate:a", 1.0, 0.5).set_trans(Tween.TRANS_SINE)
	_next_mark = _marker("Proximo", _draw_next_mark)
	var arrow := Control.new()
	arrow.name = "Seta"
	arrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	arrow.draw.connect(_draw_next_arrow.bind(arrow))
	_next_mark.add_child(arrow)
	var bob := arrow.create_tween().set_loops()
	bob.tween_property(arrow, "position:y", -4.0, 0.45).set_trans(Tween.TRANS_SINE)
	bob.tween_property(arrow, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_SINE)

	_add_corner_rivets(_region_box, MAP_BOX.size, 2.0)
	_build_legend()


func _marker(marker_name: String, on_draw: Callable) -> Control:
	var m := Control.new()
	m.name = marker_name
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.draw.connect(on_draw)
	_routes.add_child(m)
	return m


## Legenda do mapa: os mesmos ícones dos pinos, cada um com o nome ao lado, mais o selo de opcional e a ordem.
func _build_legend() -> void:
	var row := HBoxContainer.new()
	row.name = "Legenda"
	row.position = Vector2(MAP_PAD.x, MAP_PAD.y + 560.0 + 5.0)
	row.size = Vector2(800.0, 16.0)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 5)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_region_box.add_child(row)
	var sample := Color("c9b98f")
	var icons := [[MapArt.site_pin_gym(sample), "GINÁSIO"], [MapArt.site_pin_special(sample), "LOCAL"],
		[MapArt.site_pin_final(), "FINAL"], [MapArt.site_pin_won(), "VENCIDO"], [MapArt.site_pin_locked(), "BLOQUEADO"]]
	for item: Array in icons:
		var icon := _pixel_rect(Vector2(16, 16), item[0] as Texture2D)
		icon.custom_minimum_size = Vector2(16, 16)
		icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(icon)
		_legend_text(row, str(item[1]))
	var chip := UiStyle.label(" OPCIONAL ", UiStyle.bold, 8, OPTIONAL)
	chip.add_theme_stylebox_override("normal", _order_box(OPTIONAL_FILL, OPTIONAL))
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chip)
	_legend_text(row, "NÃO TRAVA O AVANÇO")
	var num := UiStyle.label("1", UiStyle.bold, 9, PARCHMENT)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.custom_minimum_size = Vector2(14, 14)
	num.add_theme_stylebox_override("normal", _order_box(Color("140f0aee"), BRASS_DIM))
	num.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(num)
	_legend_text(row, "ORDEM SUGERIDA")


func _legend_text(row: HBoxContainer, text: String) -> void:
	var l := UiStyle.label(text, UiStyle.regular, 9, PARCHMENT)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(l)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(9, 0)
	row.add_child(gap)


## Pontos dos locais (refeitos ao abrir a região: só uma existe hoje, mas o mapa já serve para N).
func _build_nodes(r: Regions.Region) -> void:
	_update_region_art(r)
	if _nodes.has(r.sites[0].id):
		return
	for c: Control in _nodes.values() + _node_labels.values():
		_routes.remove_child(c)
		c.queue_free()
	_nodes.clear()
	_node_labels.clear()
	for c: Control in _fogs.values():
		c.queue_free()
	_fogs.clear()
	_routes.size = r.map_size
	for s in r.sites:
		var b := Button.new()
		b.name = "Local_" + s.id
		b.position = (s.pos - Vector2(NODE, NODE) * 0.5).round()
		b.size = Vector2(NODE, NODE)
		b.clip_contents = false
		_style_pin_button(b)
		b.focus_entered.connect(select_site.bind(s.id))
		b.pressed.connect(_enter_panel.bind(s.id))

		var pin := _pixel_rect(Vector2(32, 32))
		pin.name = "Pin"
		pin.position = Vector2(3, 3)
		b.add_child(pin)

		var ord_lbl := UiStyle.label(str(s.order), UiStyle.bold, 9, PARCHMENT)
		ord_lbl.name = "Ordem"
		ord_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		ord_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		ord_lbl.position = Vector2(-4, -4)
		ord_lbl.size = Vector2(14, 14)
		ord_lbl.add_theme_stylebox_override("normal", _order_box(Color("140f0aee"), BRASS_DIM))
		b.add_child(ord_lbl)

		_routes.add_child(b)
		_nodes[s.id] = b

		# Plaquinha curta, só com o nome (o pino já diz o estado); o selo embaixo avisa "opcional" ou "vença antes".
		var l := UiStyle.label(_plaque_name(s), UiStyle.regular, 9, PARCHMENT)
		l.name = "Nome_" + s.id
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var top := _place_site_label(s, l, r.map_size)
		var tag := UiStyle.label("", UiStyle.bold, 8, OPTIONAL)
		tag.name = "Selo"
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag.set_meta("above", top)
		tag.visible = false
		l.add_child(tag)
		_routes.add_child(l)
		_node_labels[s.id] = l
		if not s.req_keys.is_empty():
			var fog_size := Vector2(MapArt.FOG_SIZE) * 2.0
			var fog_rect := _pixel_rect(fog_size)
			fog_rect.name = "Nevoa_" + s.id
			fog_rect.position = ((s.pos - fog_size * 0.5) * 0.5).round() * 2.0
			_routes.add_child(fog_rect)
			_routes.move_child(fog_rect, 0) # por baixo de todos os pinos e placas
			_fogs[s.id] = fog_rect
	_reticle.move_to_front()
	_next_mark.move_to_front()


## Nome na plaquinha: o ginásio leva só a cidade (o escudo do pino já diz que é ginásio).
static func _plaque_name(s: Regions.Site) -> String:
	return s.name.trim_prefix("Ginásio de ") if s.kind == Regions.KIND_GYM else s.name


func _update_region_art(r: Regions.Region) -> void:
	_region_fallback.size = r.map_size
	_region_map_tex.size = r.map_size
	var tex := _load_map_texture("res://assets/maps/%s_map.png" % r.id)
	if tex != null:
		_region_map_tex.texture = tex
		_region_map_tex.material = _map_shader_mat(r.map_size * 0.5)
		_region_map_tex.visible = true
		return
	_region_map_tex.texture = null
	_region_map_tex.visible = false


## Põe a plaquinha do lado combinado em SITE_ANCHORS (longe dos marcos do mapa) e devolve se ficou acima do pino.
func _place_site_label(s: Regions.Site, l: Label, map_size: Vector2) -> bool:
	var anchor := str(SITE_ANCHORS.get(s.id, "bottom"))
	var sz := Vector2(ceilf(UiStyle.regular.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 9).x) + 14.0, PLAQUE_H)
	var gap := 21.0
	var p := Vector2.ZERO
	match anchor:
		"top":
			p = Vector2(s.pos.x - sz.x * 0.5, s.pos.y - gap - sz.y)
		"left":
			p = Vector2(s.pos.x - gap - sz.x, s.pos.y - sz.y * 0.5)
		"right":
			p = Vector2(s.pos.x + gap, s.pos.y - sz.y * 0.5)
		_:
			p = Vector2(s.pos.x - sz.x * 0.5, s.pos.y + gap)
	p.x = clampf(p.x, 4.0, map_size.x - sz.x - 4.0)
	p.y = clampf(p.y, 4.0, map_size.y - sz.y - 4.0)
	l.position = p.round()
	l.size = sz
	return anchor == "top"


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "PainelLocal"
	_panel.position = PANEL_BOX.position
	_panel.size = PANEL_BOX.size
	var box := UiStyle.box(WOOD_PANEL, BRASS, 2, 0).duplicate() as StyleBoxFlat
	box.set_content_margin_all(14)
	_panel.add_theme_stylebox_override("panel", box)
	_stage.add_child(_panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)

	# 1. O que é o local: ordem e tipo, selo obrigatório/opcional, nome e tipos da horda.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 6)
	col.add_child(head)
	_p_kind = UiStyle.label("", UiStyle.regular, 10, PARCHMENT)
	_p_kind.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_p_kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_p_kind)
	_p_need = UiStyle.label("", UiStyle.bold, 9, OPTIONAL)
	_p_need.name = "SeloLocal"
	head.add_child(_p_need)
	_p_name = UiStyle.label("", UiStyle.bold, 16, UiStyle.GOLD, true)
	col.add_child(_p_name)
	_p_chips = HBoxContainer.new()
	_p_chips.add_theme_constant_override("separation", 6)
	col.add_child(_p_chips)

	# 2. Estado: aberto, vencido ou bloqueado (com o motivo) e o que vencer aqui libera.
	_p_status = PanelContainer.new()
	_p_status.name = "EstadoLocal"
	_p_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_p_status)
	var status_col := VBoxContainer.new()
	status_col.add_theme_constant_override("separation", 1)
	_p_status.add_child(status_col)
	_p_state = _body("", PARCHMENT)
	status_col.add_child(_p_state)
	_p_unlocks = _body("", PARCHMENT_MUTED, SMALL)
	status_col.add_child(_p_unlocks)

	# 3. Detalhes do local numa rolagem: os textos longos (equipe, arena) ficam aqui e nunca empurram o resto.
	_p_scroll = ScrollContainer.new()
	_p_scroll.name = "DetalhesLocal"
	_p_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_p_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_p_scroll.focus_mode = Control.FOCUS_NONE
	_p_scroll.draw_focus_border = true
	_p_scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_p_scroll.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), BRASS, 1, 0))
	_style_scroll_bar(_p_scroll.get_v_scroll_bar())
	_p_scroll.get_v_scroll_bar().changed.connect(_sync_scroll_focus)
	_p_scroll.gui_input.connect(_on_scroll_input)
	col.add_child(_p_scroll)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	_p_scroll.add_child(info)
	_p_theme = _body("", PARCHMENT)
	info.add_child(_p_theme)
	_p_facts = _rich_text()
	_p_facts.name = "FichaLocal"
	info.add_child(_p_facts)
	# Texto puro da ficha ("Chave: valor" por linha): é o que os checks leem; a tela mostra _p_facts.
	_p_info = Label.new()
	_p_info.visible = false
	info.add_child(_p_info)

	# 3b. Local secreto: o quadro de pistas toma o lugar dos detalhes (_paint_secret_panel).
	_p_secret = PanelContainer.new()
	_p_secret.name = "QuadroPistas"
	_p_secret.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_p_secret.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_secret.visible = false
	var wood := StyleBoxTexture.new()
	wood.texture = MapArt.planks()
	wood.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	wood.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	wood.set_content_margin_all(12)
	_p_secret.add_theme_stylebox_override("panel", wood)
	_p_secret.draw.connect(func() -> void:
		_p_secret.draw_rect(Rect2(Vector2.ONE, _p_secret.size - Vector2(2, 2)), Color("0d0906"), false, 2.0)
		_p_secret.draw_rect(Rect2(Vector2(3, 3), _p_secret.size - Vector2(6, 6)), BRASS_DIM, false, 2.0))
	col.add_child(_p_secret)
	_p_clues = VBoxContainer.new()
	_p_clues.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_p_clues.alignment = BoxContainer.ALIGNMENT_CENTER
	_p_clues.add_theme_constant_override("separation", 8)
	_p_secret.add_child(_p_clues)

	# 4. Dificuldade: botões e o quadro do que ela muda (data/difficulty.json via Difficulty).
	_p_known.append(_p_scroll)
	var modes := HBoxContainer.new()
	_p_known.append(modes)
	modes.add_theme_constant_override("separation", 6)
	col.add_child(modes)
	for m: String in Regions.MODES:
		var b := Button.new()
		b.name = "Modo_" + m
		b.text = str(MODE_NAME[m])
		b.custom_minimum_size = Vector2(0, 30)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_override("font", UiStyle.bold)
		b.add_theme_font_size_override("font_size", 12)
		b.focus_entered.connect(pick_mode.bind(m))
		b.pressed.connect(pick_mode.bind(m))
		modes.add_child(b)
		_mode_buttons[m] = b
	# Os três quadros ficam empilhados e o maior dá a altura: trocar de modo não mexe nos botões nem no "Iniciar".
	var fx := MarginContainer.new()
	fx.name = "EfeitosModo"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(fx)
	_p_known.append(fx)
	for m: String in Regions.MODES:
		var blk := _mode_block(Difficulty.of(m))
		blk.name = "Efeitos_" + m
		fx.add_child(blk)
		_p_mode_fx[m] = blk
	_p_reward = _body("", PARCHMENT, SMALL)
	col.add_child(_p_reward)
	_p_known.append(_p_reward)
	_p_hard = _body("", PARCHMENT, SMALL)
	col.add_child(_p_hard)
	_p_known.append(_p_hard)

	# 5. Termômetro de poder e o botão de entrar.
	var power := HBoxContainer.new()
	power.add_theme_constant_override("separation", 8)
	col.add_child(power)
	_p_known.append(power)
	_p_power = _body("", PARCHMENT, SMALL)
	_p_power.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power.add_child(_p_power)
	_p_verdict = UiStyle.label("", UiStyle.bold, 10, PARCHMENT)
	_p_verdict.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	power.add_child(_p_verdict)
	_thermo = Control.new()
	_thermo.name = "Termometro"
	_thermo.custom_minimum_size = Vector2(0, THERMO_H)
	_thermo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_thermo.draw.connect(_draw_thermo)
	col.add_child(_thermo)
	_p_known.append(_thermo)
	_start = Button.new()
	_start.name = "Iniciar"
	_start.text = "Iniciar"
	_start.custom_minimum_size = Vector2(0, 42)
	_start.add_theme_font_override("font", UiStyle.bold)
	_start.add_theme_font_size_override("font_size", 18)
	_start.pressed.connect(start)
	col.add_child(_start)
	_style_gold(_start)
	_panel_rivets = Control.new()
	_panel_rivets.name = "RebitesPainel"
	_panel_rivets.position = PANEL_BOX.position
	_panel_rivets.size = PANEL_BOX.size
	_panel_rivets.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.add_child(_panel_rivets)
	_add_corner_rivets(_panel_rivets, PANEL_BOX.size, 2.0)
	# Foco preso no painel: modos em linha, "Iniciar" embaixo (Esc volta ao mapa).
	var first: Button = _mode_buttons[Regions.MODES[0]]
	var last: Button = _mode_buttons[Regions.MODES[Regions.MODES.size() - 1]]
	first.focus_neighbor_left = first.get_path_to(first)
	last.focus_neighbor_right = last.get_path_to(last)
	for m: String in Regions.MODES:
		var b: Button = _mode_buttons[m]
		b.focus_neighbor_bottom = b.get_path_to(_start)
		b.focus_neighbor_top = b.get_path_to(b)
	_p_scroll.focus_neighbor_bottom = _p_scroll.get_path_to(_mode_buttons[_mode] as Button)
	_p_scroll.focus_neighbor_top = _p_scroll.get_path_to(_p_scroll)
	_p_scroll.focus_neighbor_left = _p_scroll.get_path_to(_p_scroll)
	_p_scroll.focus_neighbor_right = _p_scroll.get_path_to(_p_scroll)
	_start.focus_neighbor_left = _start.get_path_to(_start)
	_start.focus_neighbor_right = _start.get_path_to(_start)
	_start.focus_neighbor_bottom = _start.get_path_to(_start)


## Título pequeno de bloco do painel ("PRÊMIOS", cabeçalho do quadro).
func _heading(text: String) -> Label:
	var l := UiStyle.label(text, UiStyle.bold, 8, BRASS)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Quadro do que a dificuldade muda, sempre na mesma forma (fica fácil comparar ao trocar de modo):
## - tabela Você / Selvagens / Chefes × Vida / Dano / Veloc. / outro (Difficulty.table), uma célula por efeito;
## - regras da horda, uma por linha (Difficulty.rules);
## - prêmios em pares "o quê  quanto" (Difficulty.rewards).
## Cor pelo tom: verde bom para o jogador, vermelho ruim, pergaminho apagado quando é igual ao Normal.
func _mode_block(d: Difficulty) -> VBoxContainer:
	var blk := VBoxContainer.new()
	blk.mouse_filter = Control.MOUSE_FILTER_IGNORE
	blk.add_theme_constant_override("separation", 3)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 2)
	blk.add_child(grid)
	var heads: Array[String] = ["", "VIDA", "DANO", "VELOC.", "OUTRO"]
	for k in heads.size():
		var h := _heading(heads[k])
		h.custom_minimum_size = Vector2(FX_COLS[k], 0)
		if k == heads.size() - 1:
			h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(h)
	var table := d.table()
	for row in table.size():
		grid.add_child(_fx_label(FX_ROW_NAME[row], BRASS.lightened(0.25)))
		for cell: Array in table[row]:
			grid.add_child(_fx_cell(str(cell[0]), int(cell[1])))
	var rules := d.rules()
	if rules.is_empty() and d.summary().is_empty():
		blk.add_child(_fx_label("Referência: as outras dificuldades são comparadas com esta.", PARCHMENT_MUTED, true))
	if not rules.is_empty():
		var horde := HBoxContainer.new()
		horde.mouse_filter = Control.MOUSE_FILTER_IGNORE
		horde.add_theme_constant_override("separation", 3)
		blk.add_child(horde)
		var horde_name := _fx_label("Horda", BRASS.lightened(0.25))
		horde_name.custom_minimum_size = Vector2(FX_COLS[0], 0)
		horde_name.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		horde.add_child(horde_name)
		var list := VBoxContainer.new()
		list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_theme_constant_override("separation", 0)
		horde.add_child(list)
		for line: Array in rules:
			list.add_child(_fx_label("· " + str(line[3]), TONE_COLOR.get(int(line[1]), PARCHMENT) as Color, true))
	blk.add_child(_rule_line())
	var prizes := GridContainer.new()
	prizes.columns = 2
	prizes.mouse_filter = Control.MOUSE_FILTER_IGNORE
	prizes.add_theme_constant_override("h_separation", 12)
	prizes.add_theme_constant_override("v_separation", 0)
	blk.add_child(prizes)
	for item: Array in d.rewards(false):
		var text := str(item[0])
		var cut := text.find(": ")
		var pair := HBoxContainer.new()
		pair.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var key := _fx_label(text if cut < 0 else text.substr(0, cut), PARCHMENT_MUTED if cut >= 0 else TONE_COLOR.get(int(item[1]), PARCHMENT) as Color)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pair.add_child(key)
		if cut >= 0:
			pair.add_child(_fx_label(text.substr(cut + 2), TONE_COLOR.get(int(item[1]), PARCHMENT) as Color))
		prizes.add_child(pair)
	return blk


func _fx_label(text: String, color: Color, wrap := false) -> Label:
	var l := _body(text, color, SMALL)
	if not wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l


## Célula da tabela: o efeito sobre um fundo leve da cor do tom; "—" (igual ao Normal) fica apagado.
func _fx_cell(text: String, tone: int) -> Label:
	var l := _fx_label(text, (TONE_COLOR.get(tone, PARCHMENT) as Color) if tone != 0 else BRASS_DIM.lightened(0.2))
	if tone != 0:
		var tint := TONE_COLOR[tone] as Color
		var bg := UiStyle.box(Color(tint.r, tint.g, tint.b, 0.13), Color(0, 0, 0, 0), 0, 0).duplicate() as StyleBoxFlat
		bg.content_margin_left = 4
		bg.content_margin_right = 4
		l.add_theme_stylebox_override("normal", bg)
	else:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l


## Fio de latão com o título "PRÊMIOS" (separa os efeitos do que a dificuldade paga).
func _rule_line() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.add_child(_heading("PRÊMIOS"))
	var line := ColorRect.new()
	line.color = BRASS_DIM
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	return row


func _rich_text() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", SMALL)
	r.add_theme_color_override("default_color", PARCHMENT)
	r.add_theme_constant_override("line_separation", 1)
	return r


## Barra da rolagem dos detalhes: trilho de madeira, pegador de latão.
func _style_scroll_bar(bar: VScrollBar) -> void:
	bar.custom_minimum_size = Vector2(6, 0)
	var track := UiStyle.box(WOOD_CARD, BRASS_DIM, 1, 0).duplicate() as StyleBoxFlat
	for state in ["scroll", "scroll_focus"]:
		bar.add_theme_stylebox_override(state, track)
	for pair: Array in [["grabber", BRASS_DIM.lightened(0.2)], ["grabber_highlight", BRASS], ["grabber_pressed", BRASS_HI]]:
		bar.add_theme_stylebox_override(str(pair[0]), UiStyle.box(pair[1] as Color, pair[1] as Color, 0, 0))


## Só quando os detalhes não cabem a rolagem entra no foco (cima, a partir dos modos), para teclado e controle
## rolarem com as setas; senão os modos seguem presos no lugar.
func _sync_scroll_focus() -> void:
	if _mode_buttons.size() < Regions.MODES.size():
		return
	var bar := _p_scroll.get_v_scroll_bar()
	var scrolls := bar.max_value - bar.page > 1.0
	_p_scroll.focus_mode = Control.FOCUS_ALL if scrolls else Control.FOCUS_NONE
	for m: String in Regions.MODES:
		var b: Button = _mode_buttons[m]
		b.focus_neighbor_top = b.get_path_to(_p_scroll if scrolls else b)


## Com a rolagem no foco, cima/baixo rolam os detalhes; baixo no fim volta aos modos (navegação normal do foco).
func _on_scroll_input(event: InputEvent) -> void:
	var dir := 0
	if event.is_action_pressed("ui_down", true):
		dir = 1
	elif event.is_action_pressed("ui_up", true):
		dir = -1
	if dir == 0:
		return
	var bar := _p_scroll.get_v_scroll_bar()
	var end := bar.max_value - bar.page
	if dir > 0 and _p_scroll.scroll_vertical >= end - 1.0:
		return
	_p_scroll.scroll_vertical = clampi(_p_scroll.scroll_vertical + dir * SCROLL_STEP, 0, int(end))
	_p_scroll.accept_event()


func _body(text: String, color: Color, font_size := BODY) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


# ---------------------------------------------------------------- estado

func _show_view(which: String) -> void:
	_view = which
	_world.visible = which == "world"
	_region_box.visible = which == "region"
	_panel.visible = which == "region"
	if _panel_rivets != null:
		_panel_rivets.visible = which == "region"
	var save := _save_data()
	if which == "world":
		_title.text = "MAPA-MÚNDI"
		_sub.text = "ESCOLHA UMA REGIÃO"
	else:
		var r := Regions.region(_region_id)
		_title.text = r.name.to_upper()
		_sub.text = "%d / %d LOCAIS VENCIDOS   ·   %d / %d INSÍGNIAS" % [Regions.sites_won(save, r.id), Regions.sites_total(save, r.id),
			Regions.badge_count(save, r.id), r.gyms()]


func _refresh_world() -> void:
	var save := _save_data()
	_world_hint = KeyItems.world_hint(save)
	for i in Regions.regions.size():
		var r := Regions.regions[i]
		var card: Button = _cards[r.id]
		var open_now := Regions.region_open(save, r.id)
		var done := Regions.region_done(save, r.id)
		card.disabled = not open_now
		var pin := card.get_node_or_null("Pin") as TextureRect
		if pin != null:
			var ptex := MapArt.world_pin_done() if done else (MapArt.world_pin_open() if open_now else MapArt.world_pin_locked())
			var psz := Vector2(ptex.get_size()) * 2.0
			pin.texture = ptex
			pin.size = psz
			pin.position = ((WORLD_PIN_BOX - psz) * 0.5).round()
		var body := "%d / %d locais vencidos · %d / %d insígnias\n%s" % [Regions.sites_won(save, r.id), Regions.sites_total(save, r.id),
			Regions.badge_count(save, r.id), r.gyms(), r.unlock_text]
		if not open_now:
			body = "Vença o final de %s para abrir." % Regions.regions[i - 1].name
		elif done and r.champion_title != "":
			body = "%d / %d locais vencidos · %d / %d insígnias\n%s · %s" % [Regions.sites_won(save, r.id), Regions.sites_total(save, r.id),
				Regions.badge_count(save, r.id), r.gyms(), r.champion_title, r.done_text]
		if _is_hint_gen(r.gen) and not open_now:
			body += "\nBoato: " + _world_hint
		_card_text(card, r.name, "Geração %d   ·   %s" % [r.gen, "ABERTA" if open_now else "BLOQUEADA"], body,
			UiStyle.GOLD if open_now else LOCKED)
	if not _soon_cards.is_empty() and not Regions.regions.is_empty():
		var last := Regions.regions[Regions.regions.size() - 1]
		var up: Array = Regions.upcoming[0]
		var done := Regions.region_done(save, last.id)
		_card_text(_soon_cards[0], str(up[1]), "Geração %d" % int(up[0]),
			("%s concluída.\n%s" % [last.name, Regions.next_region_text(last.id)]) if done else "Em breve.", UiStyle.GOLD if done else LOCKED)
		# As três penas das aves (KeyItems.world_hint): se a região do boato ainda não existe, ele fica no marcador dela.
		for i in _soon_meta.size():
			if _is_hint_gen(int(_soon_meta[i]["gen"])):
				_card_text(_soon_cards[i], str(_soon_meta[i]["name"]), "Boato", _world_hint, UiStyle.GOLD)
				var plaque := _soon_cards[i].get_node("Placa") as Label
				plaque.add_theme_color_override("font_color", BRASS_HI)
				plaque.add_theme_stylebox_override("normal", _plaque_box(Color("111519e0"), BRASS))
	_paint_world_bar()


func _is_hint_gen(gen: int) -> bool:
	return _world_hint != "" and gen == KeyItems.hint_gen


func _focus_world_region(id: String) -> void:
	_world_focus_id = id
	_paint_world_bar()
	if _world_fx != null:
		_world_fx.queue_redraw()


func _preview_upcoming(soon_id: String) -> void:
	_world_focus_id = soon_id
	_paint_world_bar()


func _reset_world_preview() -> void:
	if not Regions.regions.is_empty():
		_world_focus_id = Regions.current_region(_save_data())
		_paint_world_bar()


func _enter_focused_region() -> void:
	if _cards.has(_world_focus_id):
		open_region(_world_focus_id)
	elif not Regions.regions.is_empty():
		open_region(Regions.regions[0].id)


func _paint_world_bar() -> void:
	if _world_bar == null:
		return
	var save := _save_data()
	var r := Regions.region(_world_focus_id)
	if r != null:
		var open_now := Regions.region_open(save, r.id)
		var done := Regions.region_done(save, r.id)
		var card: Button = _cards.get(r.id)
		_wb_name.text = r.name.to_upper()
		_wb_name.add_theme_color_override("font_color", UiStyle.GOLD if open_now else LOCKED)
		if done:
			_wb_badge.text = " GERAÇÃO %d · CAMPEÃO " % r.gen
			_wb_badge.add_theme_stylebox_override("normal", UiStyle.box(Color("3a2b0d"), BRASS_HI, 1, 0))
			_wb_badge.add_theme_color_override("font_color", BRASS_HI)
		elif open_now:
			_wb_badge.text = " GERAÇÃO %d · ABERTA " % r.gen
			_wb_badge.add_theme_stylebox_override("normal", UiStyle.box(Color("1c4727"), UiStyle.GREEN, 1, 0))
			_wb_badge.add_theme_color_override("font_color", Color.WHITE)
		else:
			_wb_badge.text = " GERAÇÃO %d · BLOQUEADA " % r.gen
			_wb_badge.add_theme_stylebox_override("normal", UiStyle.box(Color("252c32"), Color("55626e"), 1, 0))
			_wb_badge.add_theme_color_override("font_color", LOCKED)
		_wb_summary.text = (card.get_node("Corpo") as Label).text if card != null else ""
		if _world_hint != "" and open_now:
			_wb_hint.text = "Boato: %s" % _world_hint # os marcadores fechados não recebem foco; sem mouse, o texto só chega por aqui
		elif done and r.next_text != "":
			_wb_hint.text = "Próxima fronteira: %s" % r.next_text
		elif open_now:
			_wb_hint.text = "Clique no marcador de %s no mapa ou pressione ENTER para explorar." % r.name
		else:
			_wb_hint.text = "Conclua a região anterior para desbloquear."
		_wb_enter.disabled = not open_now
		_wb_enter.text = "ENTRAR [ENTER]" if open_now else "BLOQUEADA"
		return
	for meta in _soon_meta:
		if str(meta["id"]) == _world_focus_id:
			var gen := int(meta["gen"])
			var name_str := str(meta["name"])
			_wb_name.text = name_str.to_upper()
			var rumor := _is_hint_gen(gen)
			_wb_name.add_theme_color_override("font_color", UiStyle.GOLD if rumor else LOCKED)
			_wb_badge.text = " GERAÇÃO %d · %s " % [gen, "BOATO" if rumor else "EM BREVE"]
			_wb_badge.add_theme_stylebox_override("normal", UiStyle.box(Color("2a2212") if rumor else Color("222930"), BRASS if rumor else Color("4f5d69"), 1, 0))
			_wb_badge.add_theme_color_override("font_color", BRASS_HI if rumor else Color("b4c0c9"))
			var soon_idx := _find_soon_index(gen)
			var body_txt := "Em breve."
			if soon_idx >= 0 and soon_idx < _soon_cards.size():
				body_txt = (_soon_cards[soon_idx].get_node("Corpo") as Label).text
			_wb_summary.text = body_txt
			_wb_hint.text = "A região ainda não abre: por ora, só as penas sabem o caminho." if rumor else "Região futura em desenvolvimento no mapa-múndi."
			_wb_enter.disabled = true
			_wb_enter.text = "AINDA FECHADA" if rumor else "EM BREVE"
			return


func _find_soon_index(gen: int) -> int:
	for i in _soon_meta.size():
		if int(_soon_meta[i]["gen"]) == gen:
			return i
	return -1


func _update_world_anim() -> void:
	var save := _save_data()
	var bob := float(roundi(sin(_anim_t * 3.0) * 1.0) * 2)
	for rid: String in _cards.keys():
		var card: Button = _cards[rid]
		var pin := card.get_node_or_null("Pin") as TextureRect
		if pin == null:
			continue
		var base_y := (WORLD_PIN_BOX.y - pin.size.y) * 0.5
		if Regions.region_open(save, rid):
			pin.position.y = roundf(base_y + bob)
		else:
			pin.position.y = roundf(base_y)
	if _world_fx != null:
		_world_fx.queue_redraw()


func _draw_world_fx() -> void:
	if _world_fx == null:
		return
	var save := _save_data()
	var pulse := 0.5 + 0.5 * sin(_anim_t * 4.2)
	for r in Regions.regions:
		if not Regions.region_open(save, r.id):
			continue
		var rad := 20.0 + float(roundi(pulse * 3.0) * 2)
		var c := r.world_pos.round()
		var col := Color(BRASS_HI.r, BRASS_HI.g, BRASS_HI.b, 0.35 + 0.35 * pulse)
		_draw_pixel_ring(_world_fx, c, rad, col)
	if _world_hint != "":
		_draw_world_hint()


## As três penas apontando para o mesmo mar: avançam uma de cada vez, em passos de 1 px de arte, e a água gira devagar.
func _draw_world_hint() -> void:
	var step := int(_anim_t / HINT_STEP_S)
	var swirl := MapArt.hint_swirl((step / 2) % 3)
	_world_fx.draw_texture_rect(swirl, Rect2(HINT_SEA - Vector2(swirl.get_size()), Vector2(swirl.get_size()) * 2.0), false)
	for i in HINT_FEATHERS.size():
		var row: Array = HINT_FEATHERS[i]
		var from: Vector2 = row[1]
		var push := HINT_PUSH[(step + HINT_PUSH.size() - i * 2) % HINT_PUSH.size()]
		var tex := MapArt.hint_feather(str(row[0]), bool(row[2]), bool(row[3]))
		var box := Vector2(tex.get_size()) * 2.0
		_world_fx.draw_texture_rect(tex, Rect2(HINT_SEA + from - from.sign() * float(push) - box * 0.5, box), false)


func _enter_panel(id: String) -> void:
	select_site(id)
	if Regions.knowledge(_save_data(), id) == Regions.REVEALED:
		(_mode_buttons[_mode] as Button).grab_focus()


func _paint_nodes() -> void:
	var save := _save_data()
	var sel := Regions.site(_site_id)
	var sel_known := sel != null and Regions.knowledge(save, _site_id) == Regions.REVEALED
	var next_id := ""
	for id: String in _nodes.keys():
		var s := Regions.site(id)
		var b: Button = _nodes[id]
		var open_now := Regions.is_open(save, id)
		var won := Regions.site_won(save, id)
		var selected := id == _site_id
		var known := Regions.knowledge(save, id)
		if open_now and not won and (next_id == "" or s.order < Regions.site(next_id).order):
			next_id = id
		var tex: Texture2D
		if won:
			tex = MapArt.site_pin_won()
		elif known != Regions.REVEALED:
			tex = MapArt.site_pin_secret(known == Regions.RUMOR)
		elif not open_now:
			tex = MapArt.site_pin_locked()
		elif s.kind == Regions.KIND_FINAL:
			tex = MapArt.site_pin_final()
		elif s.kind == Regions.KIND_GYM:
			var bt := s.badge_type if s.badge_type != "" else s.types[0]
			tex = MapArt.site_pin_gym(UiIcons.type_color(bt))
		else:
			tex = MapArt.site_pin_special(UiIcons.type_color(s.types[0]))
		var pin := b.get_node_or_null("Pin") as TextureRect
		if pin != null:
			var psz := Vector2(tex.get_size()) * 2.0
			pin.texture = tex
			pin.size = psz
			pin.position = ((b.size - psz) * 0.5).round()
			_hop(id, pin, known == Regions.RUMOR)
		if _fogs.has(id) and not bool((_fogs[id] as TextureRect).get_meta("busy", false)):
			(_fogs[id] as TextureRect).visible = known != Regions.REVEALED
			(_fogs[id] as TextureRect).texture = MapArt.fog(1 if known == Regions.RUMOR else 0)
		var ord_lbl := b.get_node_or_null("Ordem") as Label
		if ord_lbl != null:
			var oborder := BRASS_HI if (selected or won) else (UiIcons.type_color(s.types[0]) if open_now else Color("4a5763"))
			ord_lbl.visible = known == Regions.REVEALED
			ord_lbl.add_theme_stylebox_override("normal", _order_box(Color("120d09f0"), oborder))
			ord_lbl.add_theme_color_override("font_color", BRASS_HI if (selected or won) else (PARCHMENT if open_now else LOCKED))
		var l: Label = _node_labels[id]
		var plaque := _plaque_name(s) if known == Regions.REVEALED else "???"
		if l.text != plaque:
			l.text = plaque
			_place_site_label(s, l, _routes.size)
		var lborder := BRASS_HI if selected else (Color("8a6a2e") if won else (Color("5a6a5c") if open_now else Color("3b444d")))
		var lfill := Color("1a140cf4") if selected else (Color("111512ec") if open_now or won else Color("101316ec"))
		l.add_theme_stylebox_override("normal", _plaque_box(lfill, lborder))
		l.add_theme_color_override("font_color", BRASS_HI if selected else (PARCHMENT if open_now or won else LOCKED_TEXT))
		# Selo: "vença antes" no local que trava o escolhido; senão "opcional" enquanto não foi vencido.
		# (um local secreto não diz o que exige: seria entregar a pista)
		var blocks_sel := sel_known and sel.req_sites.has(id) and not won
		var tag := "OPCIONAL" if s.optional and not won else ""
		if known != Regions.REVEALED:
			tag = "BOATO" if known == Regions.RUMOR else ""
		elif s.wip:
			tag = "EM OBRAS"
		_paint_tag(l, "VENÇA ANTES" if blocks_sel else tag,
			UiStyle.RED if blocks_sel else OPTIONAL, Color("2a1412f0") if blocks_sel else OPTIONAL_FILL)
	if sel != null and _nodes.has(_site_id):
		_reticle.position = sel.pos.round()
	_reticle.visible = sel != null and _nodes.has(_site_id)
	_next_mark.visible = next_id != ""
	if next_id != "":
		_next_mark.position = Regions.site(next_id).pos.round()
	_routes.queue_redraw()


## O balão do boato dá dois pulinhos de 2 px e descansa: chama o olho sem redesenhar o mapa (só move o pino).
func _hop(id: String, pin: TextureRect, on: bool) -> void:
	if _hops.has(id):
		(_hops[id] as Tween).kill()
		_hops.erase(id)
	if not on:
		return
	var rest := pin.position.y
	var tw := pin.create_tween().set_loops()
	tw.tween_interval(1.6)
	for y: float in [-2.0, -4.0, -2.0, 0.0, -2.0, 0.0]:
		tw.tween_callback(pin.set_position.bind(Vector2(pin.position.x, rest + y)))
		tw.tween_interval(0.08)
	_hops[id] = tw


func _paint_tag(plaque: Label, text: String, color: Color, fill: Color) -> void:
	var tag := plaque.get_node("Selo") as Label
	tag.visible = text != ""
	if text == "":
		return
	tag.text = text
	tag.add_theme_color_override("font_color", color)
	tag.add_theme_stylebox_override("normal", _order_box(fill, color.darkened(0.25)))
	var w := ceilf(UiStyle.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 8).x) + 10.0
	tag.size = Vector2(w, TAG_H)
	tag.position = Vector2(roundf((plaque.size.x - w) * 0.5), -TAG_H + 1.0 if bool(tag.get_meta("above")) else plaque.size.y - 1.0)


func _paint_panel() -> void:
	var s := Regions.site(_site_id)
	if s == null:
		return
	var save := _save_data()
	var known := Regions.knowledge(save, s.id) == Regions.REVEALED
	for c in _p_known:
		c.visible = known
	_p_secret.visible = not known
	if not known:
		_paint_secret_panel(s, save)
		return
	var r := Regions.region(s.region)
	_p_name.text = s.name
	_p_kind.text = "Nº %d   ·   %s" % [s.order, str(KIND_NAME.get(s.kind, "")).to_upper()]
	var need_col := OPTIONAL if s.optional else (Color("d4a8ff") if s.kind == Regions.KIND_FINAL else BRASS_HI)
	_p_need.text = " OPCIONAL " if s.optional else (" FINAL " if s.kind == Regions.KIND_FINAL else " OBRIGATÓRIO ")
	_p_need.add_theme_color_override("font_color", need_col)
	_p_need.add_theme_stylebox_override("normal", _order_box(OPTIONAL_FILL if s.optional else WOOD_CARD, need_col.darkened(0.2)))
	for child in _p_chips.get_children():
		child.queue_free()
	for t in s.types:
		var chip := UiStyle.label(" %s " % Mastery.type_name(t), UiStyle.bold, 10, Color.WHITE)
		chip.add_theme_stylebox_override("normal", UiStyle.box(UiIcons.type_color(t), Color(1, 1, 1, 0.35), 1, 0))
		_p_chips.add_child(chip)
	_p_theme.text = s.theme
	# Ficha do local: pares [chave, valor], do mais útil para decidir ao mais longo.
	var facts: Array = []
	var mins := s.duration_s / 60
	match s.kind:
		Regions.KIND_LEAGUE:
			Gyms.ensure()
			facts.append(["Duração", "%d min de horda antes de cada duelo" % int(Gyms.league[0].horde_s / 60.0)])
			for g in Gyms.league:
				facts.append([g.leader, "%s · %s (ás)" % [g.arena_text, g.team[-1].name]])
		Regions.KIND_GYM:
			var gym := Gyms.of(s.id)
			if gym != null:
				facts.append(["Duração", "%d min de horda + luta contra %s" % [mins, gym.leader]])
				facts.append(["Dica", "golpes de %s" % Gyms.counter_text(gym.badge_type)])
				facts.append(["Tipo do líder", Mastery.type_name(gym.badge_type)])
				facts.append(["Equipe", gym.team_text()])
			var bonus := Regions.badge_bonus_text(s.id)
			if bonus != "":
				facts.append([s.badge_name, bonus])
			if gym != null:
				facts.append(["Arena", gym.arena_text])
		Regions.KIND_FINAL:
			facts.append(["Duração", "%d min + %s" % [mins, s.boss_name]])
			var fhint := Regions.counter_types(s.id)
			if not fhint.is_empty():
				facts.append(["Dica", "golpes de %s" % Gyms.types_text(fhint)])
			facts.append(["Chefe", "%s, com a ameaça do local na vida e no dano" % s.boss_name])
		_:
			var th := SiteTheme.of(s.id)
			if not s.wip: # em obras: ainda sem tema próprio, só o padrão
				facts.append(["Duração", "%d min + %s" % [int(th.run_s) / 60, th.finale_name()]])
			var hint := Regions.counter_types(s.id)
			if not hint.is_empty():
				facts.append(["Dica", "golpes de %s" % Gyms.types_text(hint)])
			if th.event_name() != "":
				facts.append(["Evento", th.event_name()])
	# Mecânicas do chão do mapa (plano 2026-12-11-mapas-interativos; data/map_mechanics.json).
	var ground := MapFx.site_text(s.id) if not s.wip else ""
	if ground != "":
		facts.append(["Mapa", ground])
	facts.append(["Ameaça", "×%s na vida e no dano dos selvagens" % _num(s.threat)])
	var plain: Array[String] = []
	var rich: Array[String] = []
	var key_hex := BRASS.lightened(0.25).to_html(false)
	for f: Array in facts:
		plain.append("%s: %s" % [f[0], f[1]])
		rich.append("[color=#%s]%s[/color]  %s" % [key_hex, UiStyle.esc(str(f[0])), UiStyle.esc(str(f[1]))])
	_p_info.text = "\n".join(plain)
	_p_facts.text = "\n".join(rich)
	# Estado e dependências.
	var reason := Regions.lock_reason(save, s.id)
	var best := Regions.site_best(save, s.id)
	var state_col := UiStyle.GREEN
	if reason != "":
		_p_state.text = "Bloqueado: " + reason
		state_col = UiStyle.RED
	elif best >= 0:
		_p_state.text = "Vencido (melhor: %s)" % str(MODE_NAME[Regions.MODES[best]])
		state_col = WON
	else:
		_p_state.text = "Aberto"
	_p_state.add_theme_color_override("font_color", state_col)
	var status_box := UiStyle.box(Color(state_col.r * 0.16, state_col.g * 0.16, state_col.b * 0.16, 1.0), state_col.darkened(0.35), 1, 0).duplicate() as StyleBoxFlat
	status_box.border_width_left = 4
	status_box.content_margin_left = 10
	status_box.content_margin_right = 8
	status_box.content_margin_top = 4
	status_box.content_margin_bottom = 5
	_p_status.add_theme_stylebox_override("panel", status_box)
	if s.optional:
		_p_unlocks.text = "Opcional: nenhum outro local depende deste."
	elif r != null and r.final_site == s.id:
		_p_unlocks.text = r.unlock_text
	else:
		var names: Array[String] = []
		for id in s.unlocks:
			names.append(Regions.site(id).name)
		_p_unlocks.text = "Libera: %s" % ", ".join(names) if not names.is_empty() else "Conta como insígnia para os locais adiante."
	_p_unlocks.visible = _p_unlocks.text != ""
	var diff := Difficulty.of(_mode)
	var gift_off := best < 0 and not diff.site_gift
	var lead := "1ª vitória (já recebida): " if best >= 0 else "1ª vitória: "
	if gift_off:
		lead = "1ª vitória (só no %s): " % RUN_END.gift_modes_text()
	_p_reward.text = lead + Regions.reward_text(s.id)
	_p_reward.add_theme_color_override("font_color", PARCHMENT_MUTED if gift_off or best >= 0 else UiStyle.GOLD)
	var hard := Regions.hard_reward_text(s.id)
	var got := hard != "" and Skins.owns(save, s.hard_skin_dex, s.hard_skin)
	_p_hard.text = ("Vitória no Difícil (já recebida): " if got else "Vitória no Difícil: ") + hard
	_p_hard.visible = hard != ""
	_p_hard.add_theme_color_override("font_color", UiStyle.GOLD if _mode == "hard" and not got else PARCHMENT_MUTED)
	for m: String in _mode_buttons.keys():
		var on := m == _mode
		var b: Button = _mode_buttons[m]
		_style_button(b, Color("3a2915") if on else WOOD_CARD, UiStyle.GOLD if on else BRASS_DIM)
		b.add_theme_color_override("font_color", UiStyle.GOLD if on else PARCHMENT)
		b.add_theme_color_override("font_focus_color", UiStyle.GOLD if on else PARCHMENT)
	for m: String in _p_mode_fx.keys():
		(_p_mode_fx[m] as Control).modulate.a = 1.0 if m == _mode else 0.0
	_p_scroll.focus_neighbor_bottom = _p_scroll.get_path_to(_mode_buttons[_mode] as Button)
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


## Painel de um local secreto: nada do que ele é, só as pistas que o jogador já ouviu.
func _paint_secret_panel(s: Regions.Site, save: Dictionary) -> void:
	_p_name.text = "???"
	_p_kind.text = "LUGAR SECRETO"
	_p_need.text = " OPCIONAL "
	_p_need.add_theme_color_override("font_color", OPTIONAL)
	_p_need.add_theme_stylebox_override("normal", _order_box(OPTIONAL_FILL, OPTIONAL.darkened(0.2)))
	for child in _p_chips.get_children():
		child.queue_free()
	var lines := Regions.rumors(save, s.id)
	for id in s.req_keys:
		if KeyItems.has(save, id):
			lines.append("Você já tem: %s." % KeyItems.of(id).name)
	_p_theme.text = "Ninguém fala deste lugar. Ainda." if lines.is_empty() else "\n\n".join(lines)
	_p_info.text = ""
	_p_state.text = "Boato" if not lines.is_empty() else "Desconhecido"
	_p_state.add_theme_color_override("font_color", PARCHMENT if not lines.is_empty() else LOCKED)
	var heard := not lines.is_empty()
	var status_box := UiStyle.box(WOOD_CARD, BRASS if heard else BRASS_DIM, 1, 0).duplicate() as StyleBoxFlat
	status_box.border_width_left = 4
	status_box.content_margin_left = 10
	status_box.content_margin_right = 8
	status_box.content_margin_top = 4
	status_box.content_margin_bottom = 5
	_p_status.add_theme_stylebox_override("panel", status_box)
	for child in _p_clues.get_children():
		_p_clues.remove_child(child)
		child.queue_free()
	_pin_sketch(s, heard, SKETCH if s.req_keys.size() == 1 else SKETCH_LOW)
	if not heard:
		_pin_note(_p_theme.text, null, 0, true)
	var slot := 0
	for id in s.req_keys:
		var it := KeyItems.of(id)
		if KeyItems.has(save, id):
			_pin_note("Você já tem: %s." % it.name, UiIcons.key_icon(id), slot, false)
		elif KeyItems.rumor_text(save, it) != "":
			_pin_note(KeyItems.rumor_text(save, it), MapArt.site_pin_secret(true), slot, false)
		else:
			continue
		slot += 1
	_p_unlocks.text = "Siga a pista em um mapa que você já conhece." if not lines.is_empty() else "Vença mais locais e fique de ouvido aberto."
	_p_unlocks.visible = true
	_start.disabled = true
	_start.text = "Bloqueado"
	if _view == "region":
		_show_view("region")


## Esboço do pedaço do mapa em volta do lugar, preso no alto do quadro.
func _pin_sketch(s: Regions.Site, heard: bool, size_art: Vector2i) -> void:
	if _region_map_tex.texture == null:
		return
	var tex := MapArt.sketch(s.id, _region_map_tex.texture.get_image(), Vector2i(s.pos * 0.5), size_art, heard)
	var pic := _pixel_rect(Vector2(size_art) * 2.0, tex)
	pic.custom_minimum_size = Vector2(size_art) * 2.0
	pic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	pic.draw.connect(func() -> void:
		var full := Rect2(Vector2.ZERO, pic.size)
		pic.draw_rect(Rect2(4, full.size.y, full.size.x, 4), Color(0, 0, 0, 0.5))
		pic.draw_rect(Rect2(full.size.x, 4, 4, full.size.y - 4), Color(0, 0, 0, 0.5))
		pic.draw_rect(full.grow(-1.0), Color("6e4c22"), false, 2.0)
		_draw_tack(pic, Vector2(10, 4))
		_draw_tack(pic, Vector2(full.size.x - 26, 4)))
	_p_clues.add_child(pic)


## Um bilhete preso com tacha: o ícone (balão do boato ou o item já achado) e o texto em tinta. `slot` alterna o lado, para
## os três da Estrada Vitória não parecerem uma lista.
func _pin_note(text: String, icon: Texture2D, slot: int, faded: bool) -> void:
	var off := MarginContainer.new()
	off.mouse_filter = Control.MOUSE_FILTER_IGNORE
	off.add_theme_constant_override("margin_left", 0 if slot % 2 == 0 else 14)
	off.add_theme_constant_override("margin_right", 14 if slot % 2 == 0 else 0)
	var paper := PanelContainer.new()
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxTexture.new()
	sb.texture = MapArt.note(faded)
	sb.set_texture_margin_all(MapArt.NOTE_MARGIN)
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	sb.content_margin_left = 12
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	paper.add_theme_stylebox_override("panel", sb)
	paper.draw.connect(func() -> void: _draw_tack(paper, Vector2(roundf(paper.size.x * 0.25) * 2.0 - 8.0, -4)))
	off.add_child(paper)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 10)
	paper.add_child(row)
	if icon != null:
		var pic := _pixel_rect(Vector2(icon.get_size()) * 2.0, icon)
		pic.custom_minimum_size = Vector2(icon.get_size()) * 2.0
		pic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(pic)
	var words := _body(text, NOTE_INK_FADED if faded else NOTE_INK)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(words)
	_p_clues.add_child(off)


func _draw_tack(on: Control, at: Vector2) -> void:
	var tex := MapArt.tack()
	var tsize := tex.get_size() * 2.0
	on.draw_rect(Rect2(at + Vector2(4, 6), tsize - Vector2(4, 4)), Color(0, 0, 0, 0.35))
	on.draw_texture_rect(tex, Rect2(at, tsize), false)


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


## Trilhas do mapa (data/map_trails.json, gerado por tools/paint_maps.py): região -> local -> local exigido ->
## PackedVector2Array do caminho pela estrada desenhada. Convertido uma vez, na abertura da tela.
func _load_trails() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TRAILS_PATH))
	if not (parsed is Dictionary):
		return
	for region_key: String in (parsed as Dictionary).keys():
		if region_key.begins_with("_"):
			continue
		var by_site := {}
		var src: Dictionary = parsed[region_key]
		for site_key: String in src.keys():
			var by_need := {}
			for need_key: String in (src[site_key] as Dictionary).keys():
				var flat: Array = src[site_key][need_key]
				var pts := PackedVector2Array()
				for k in range(0, flat.size() - 1, 2):
					pts.append(Vector2(float(flat[k]), float(flat[k + 1])))
				by_need[need_key] = pts
			by_site[site_key] = by_need
		_trails[region_key] = by_site


## A estrada do local escolhido, acesa por cima do mapa: de cada local que ele exige até ele. Dourada quando o
## exigido já foi vencido, vermelha quando é ele que trava. Só é redesenhada quando a escolha muda (_paint_nodes).
func _draw_trails() -> void:
	var s := Regions.site(_site_id)
	if s == null or s.region != _region_id:
		return
	var save := _save_data()
	var by_need: Dictionary = (_trails.get(_region_id, {}) as Dictionary).get(_site_id, {})
	for need in s.req_sites:
		if not by_need.has(need):
			continue
		var pts: PackedVector2Array = by_need[need]
		var col := BRASS_HI if Regions.site_won(save, need) else UiStyle.RED
		_routes.draw_polyline(pts, Color(0.07, 0.05, 0.03, 0.62), 8.0)
		_routes.draw_polyline(pts, col, 4.0)
		_routes.draw_polyline(pts, col.lightened(0.55), 2.0)
		# Setas no sentido do avanço, a cada TRAIL_ARROW px.
		var walked := TRAIL_ARROW * 0.5
		for k in range(1, pts.size()):
			var seg := pts[k] - pts[k - 1]
			var seg_len := seg.length()
			while walked <= seg_len and seg_len > 0.0:
				var dir := seg / seg_len
				var tip := pts[k - 1] + dir * walked
				var side := Vector2(-dir.y, dir.x)
				var tri := PackedVector2Array([tip + dir * 7.0, tip - dir * 4.0 + side * 6.0, tip - dir * 4.0 - side * 6.0])
				_routes.draw_colored_polygon(tri, Color(0.07, 0.05, 0.03, 0.9))
				_routes.draw_colored_polygon(PackedVector2Array([tip + dir * 4.0, tip - dir * 2.0 + side * 3.5, tip - dir * 2.0 - side * 3.5]), col)
				walked += TRAIL_ARROW
			walked -= seg_len


## Cantoneiras da mira em volta do local escolhido.
func _draw_reticle() -> void:
	var half := 22.0
	var arm := 7.0
	var shade := Color(0.08, 0.05, 0.03, 0.85)
	for sx: float in [-1.0, 1.0]:
		for sy: float in [-1.0, 1.0]:
			var corner := Vector2(sx * half, sy * half)
			var hx := corner - Vector2(sx * arm, 0.0)
			var hy := corner - Vector2(0.0, sy * arm)
			_reticle.draw_line(hx, corner, shade, 4.0)
			_reticle.draw_line(hy, corner, shade, 4.0)
			_reticle.draw_line(hx, corner, BRASS_HI, 2.0)
			_reticle.draw_line(hy, corner, BRASS_HI, 2.0)


## Anel do próximo passo sugerido (o primeiro local aberto e ainda não vencido, na ordem).
func _draw_next_mark() -> void:
	_draw_pixel_ring(_next_mark, Vector2.ZERO, 21.0, Color(BRASS_HI.r, BRASS_HI.g, BRASS_HI.b, 0.75))


func _draw_next_arrow(arrow: Control) -> void:
	var tip := Vector2(0.0, -21.0)
	arrow.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, 2), tip + Vector2(-8, -10), tip + Vector2(8, -10)]), Color(0.08, 0.05, 0.03, 0.9))
	arrow.draw_colored_polygon(PackedVector2Array([tip + Vector2(0, -1), tip + Vector2(-5, -8), tip + Vector2(5, -8)]), BRASS_HI)


func _draw_pixel_ring(ctrl: Control, c: Vector2, rad: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 16:
		var a := float(k) * TAU / 16.0
		pts.append((c + Vector2(cos(a), sin(a)) * rad).round())
	pts.append(pts[0])
	ctrl.draw_polyline(pts, col, 2.0)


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


# ---------------------------------------------------------------- helpers visuais

func _load_map_texture(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		return load(path) as Texture2D
	if FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		if not bytes.is_empty() and img.load_png_from_buffer(bytes) == OK:
			return ImageTexture.create_from_image(img)
	return null


func _pixel_rect(rect_size: Vector2, tex: Texture2D = null) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tex != null:
		tr.texture = tex
	tr.size = rect_size
	return tr


func _map_shader_mat(art_size: Vector2) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = MAP_SHADER
	mat.set_shader_parameter("tex_size", art_size)
	mat.set_shader_parameter("shimmer_strength", 0.22)
	mat.set_shader_parameter("cloud_strength", 0.08)
	mat.set_shader_parameter("lava_pulse", 0.25)
	return mat


func _add_corner_rivets(parent: Control, box_size: Vector2, inset: float) -> void:
	var rtex := MapArt.corner_rivet()
	var rsz := Vector2(rtex.get_size()) * 2.0
	var corners := [
		Vector2(inset, inset),
		Vector2(box_size.x - rsz.x - inset, inset),
		Vector2(inset, box_size.y - rsz.y - inset),
		Vector2(box_size.x - rsz.x - inset, box_size.y - rsz.y - inset),
	]
	for pos: Vector2 in corners:
		var riv := _pixel_rect(rsz, rtex)
		riv.position = pos.round()
		parent.add_child(riv)


func _plaque_box(fill: Color, border: Color) -> StyleBoxFlat:
	var b := UiStyle.box(fill, border, 1, 0).duplicate() as StyleBoxFlat
	b.content_margin_left = 5
	b.content_margin_right = 5
	b.content_margin_top = 2
	b.content_margin_bottom = 2
	return b


func _order_box(fill: Color, border: Color) -> StyleBoxFlat:
	var b := UiStyle.box(fill, border, 1, 0).duplicate() as StyleBoxFlat
	b.content_margin_left = 1
	b.content_margin_right = 1
	b.content_margin_top = 0
	b.content_margin_bottom = 0
	return b


func _style_pin_button(b: Button) -> void:
	var empty := StyleBoxEmpty.new()
	for state: String in ["normal", "pressed", "disabled", "hover", "focus"]:
		b.add_theme_stylebox_override(state, empty)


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
