extends Control

## Tenda de Pesquisa (plano hud-melhorias): a tela das melhorias permanentes, no padrão da Pokédex e do
## gacha (tela cheia sobre o acampamento, Esc volta). Visual de caderno de campo: o interior da tenda de lona
## à luz de um lampião, um quadro de madeira e fichas de papel presas com fita. Montada em código, nós
## criados uma vez. T2: o quadro, o lampião, o cabeçalho (abas, saldo, voltar) e o lugar das fichas;
## o conteúdo das fichas e a ficha do parceiro vêm nos passos seguintes.

signal closed

const KINDS: Array = [["poke", "POKÉMON"], ["trainer", "TREINADOR"]]
const BOARD := Rect2(24, 100, 1008, 576)
const SIDE := Rect2(46, 124, 288, 536)
const GRID_AT := Vector2(356, 124)
## Fichas deitadas em duas colunas (plano companheiros-captura, T3; layout dinâmico no plano vagas-e-repertorio, V4):
## mesmo papel, medalhão, marcas e selo. Se as linhas de ficha alta (CARD/PARTS: efeito em duas linhas, "agora" e
## "próximo" um embaixo do outro) cabem no quadro, a aba usa a alta; senão, a baixa (CARD_LOW/PARTS_LOW: nome na
## largura toda, efeito numa linha, nível e marcas, e "agora"/"próximo" ao lado do selo). Se nem as baixas cabem
## (Pokémon com 17 fichas = 9 linhas), o quadro rola por linhas e o foco puxa a linha para a vista (setas na
## moldura e um trilho mostram o que falta). Cada aba usa um formato só, para as fichas ficarem iguais entre si.
## Peças: medalhão; [pos, tam, fonte] de nome, efeito, nível, agora e próximo; [pos, tam] das marcas; selo [pos, tam,
## fonte]; moeda do selo [pos, tam]; e o x da letra do selo com e sem a moeda (e o y dela).
const CARD := Vector2(320, 102)
const GAP := Vector2(12, 6)
const PARTS := {"medal": Vector2(12, 8), "name": [Vector2(64, 10), Vector2(244, 16), 11], "unit": [Vector2(64, 28), Vector2(244, 26), 10],
	"lvl": [Vector2(12, 56), Vector2(86, 14), 10], "marks": [Vector2(100, 56), Vector2(208, 12)], "now": [Vector2(12, 72), Vector2(140, 14), 10],
	"next": [Vector2(12, 86), Vector2(140, 14), 10], "seal": [Vector2(154, 68), Vector2(156, 28), 11], "coin": [Vector2(6, 2), Vector2(24, 24)],
	"seal_x": [36.0, 8.0], "seal_y": 6.0}
const CARD_LOW := Vector2(320, 84)
const GAP_LOW := Vector2(12, 6)
const PARTS_LOW := {"medal": Vector2(10, 20), "name": [Vector2(60, 6), Vector2(252, 16), 11], "unit": [Vector2(60, 25), Vector2(256, 13), 9],
	"lvl": [Vector2(60, 42), Vector2(90, 13), 9], "marks": [Vector2(152, 43), Vector2(158, 10)], "now": [Vector2(58, 58), Vector2(118, 13), 9],
	"next": [Vector2(58, 70), Vector2(118, 13), 9], "seal": [Vector2(178, 59), Vector2(134, 22), 10], "coin": [Vector2(3, 3), Vector2(16, 16)],
	"seal_x": [21.0, 6.0], "seal_y": 4.0}
## Altura útil das fichas no quadro (do GRID_AT até o friso de baixo da moldura) e a folga de cima que mostra a fita.
const GRID_H := 537.0
const TAPE_ROOM := 9.0
## Tempo do deslize de uma linha quando o quadro rola.
const SCROLL_TIME := 0.12
## Cor de cada melhoria (medalhão, marcas de nível e faixa da ficha).
const ACCENT := {
	"hp": Color("ff5f6d"), "atk": Color("ff8a3d"), "spd": Color("4fb4ff"), "cd": Color("ffd23f"), "def": Color("9fb1c9"),
	"regen": Color("5fe08a"), "xp": Color("c47bff"), "area": Color("5fd0ff"), "mreach": Color("ff7aa8"),
	"crit": Color("ffa640"), "infestn": Color("e8a33d"), "infestpct": Color("ff7ad0"), "multihit": Color("7a8cff"),
	"coins": Color("ffcb3d"), "ticket": Color("ff9a3d"), "magnet": Color("e6484a"), "tmag": Color("ff9a3d"), "start": Color("ffe27a"),
	"ally": Color("5fe08a"), "allycap": Color("ff5f6d"), "catchspd": Color("4fb4ff"), "allytier": Color("ffcb3d"), "allytrait": Color("c47bff"), "legcap": Color("b48aff"), "shiny": Color("ffe066"),
	"moves": Color("ffcb3d"), "slotsDmg": Color("ff5f6d"), "slotsBuf": Color("4fb4ff"), "slotsStat": Color("5fe08a"),
	"cards4": Color("8fd0ff"), "double": Color("ff9ec8"), "reroll": Color("4fd8a0"), "ban": Color("e84a5f"),
	"luck": Color("6fdc7a"),
	"dotdmg": Color("b865e0"), "dotcd": Color("a86cf0"), "shots": Color("6fe0f0"), "start2": Color("5f9aff"),
	"gachaball": Color("5a7cff"), "eye": Color("c8843a"),
	"chest": Color("d8a04a"), "map": Color("e8c88a"),
	"slots": Color("c08a4b"), "itemluck": Color("7fd0f0"),
	"heldslots": Color("c47bff"),
	"megabracelet": Color("ff6fb0"), "megaluck": Color("7fe8ff"),
}
## Ids repetidos entre as abas: o "start" do Pokémon é o Golpe inicial (o do Treinador é o Arranque).
const POKE_ACCENT := {"start": Color("ff7a5c")}
const POKE_SHORT := {"start": "GOLPE INIC."}
## Unidade que o valor leva no "AGORA" e no "PRÓXIMO" da ficha (Olho de águia: "+180 px"); no "Seu bônus" ela vai no
## nome curto ("+180 PX DE AVISO"), porque a coluna do valor é estreita.
const AMOUNT_SUFFIX := {"eye": " px", "map": " px"}
## Melhorias cujo efeito tem uma base fixa somada (Mapa do tesouro: alcance 1400 + 400 por nível, trainer.js mapRange):
## a ficha e o "Seu bônus" mostram o alcance de verdade ("1800 px", "1800 PX DE RADAR"), sem sinal.
const AMOUNT_BASE := {"map": 1400}
## Nome curto de cada melhoria no "Seu bônus".
const SHORT := {
	"hp": "VIDA", "atk": "DANO", "spd": "VELOC.", "cd": "RECARGA", "def": "DEFESA", "regen": "REGEN.", "xp": "XP",
	"area": "ÁREA", "mreach": "ALCANCE", "crit": "CRÍTICO",
	"infestn": "ENXAME", "infestpct": "ELO", "multihit": "MULTIGOLPE", "coins": "MOEDAS", "ticket": "TICKETS", "magnet": "ÍMÃ", "tmag": "ÍMÃ TICKET", "start": "ARRANQUE",
	"ally": "AJUDANTES", "allycap": "CAPTURA", "catchspd": "CAPT. VELOZ", "allytier": "RAR. AJUDANTE", "allytrait": "RAR. VÍNCULO", "legcap": "CAPT. LENDÁRIO", "shiny": "BRILHANTE",
	"moves": "REPERTÓRIO", "slotsDmg": "ATAQUES", "slotsBuf": "POTENC.", "slotsStat": "MELHORIAS",
	"dotdmg": "TOXINAS", "dotcd": "CONTÁGIO", "shots": "RAJADA", "start2": "2º GOLPE",
	"cards4": "4 CARTAS", "double": "DUPLA", "reroll": "TROCAS", "ban": "VETOS", "luck": "SORTE",
	"gachaball": "BOLA MELHOR", "eye": "PX DE AVISO",
	"chest": "BAÚS", "map": "PX DE RADAR",
	"slots": "ESPAÇOS", "itemluck": "ITEM", "heldslots": "BOLSOS",
	"megabracelet": "MEGAPULSEIRA", "megaluck": "MEGAPEDRA",
}
## Melhorias com o efeito sem número no `unit` que contam pontos (Sorte de raridade: cada nível é 1 ponto de sorte no
## sorteio da raridade): "AGORA +2" e "+2 SORTE" no Seu bônus, em vez de ATIVO.
const POINTS := ["luck"]
## Medalhas das dificuldades vencidas com a linha: nome, cor e o teto que dão.
## As fichas que abrem o seletor de ataque (Golpe inicial e Segundo golpe inicial) e a chave de cada uma no save.
const PICK_KEYS := {"start": "pstart", "start2": "pstart2"}
## Seletor de ataque: a ficha de papel sobre o quadro, a grade (3 colunas) e o tamanho de cada botão. Os botões são
## criados uma vez (PICK_SLOTS, mais que o maior número de opções de um Pokémon, 31, e o "Ao acaso").
const PICK_RECT := Rect2(352, 112, 660, 560)
const PICK_COLS := 3
const PICK_BTN := Vector2(196, 44)
const PICK_SLOTS := 40
const TIERS: Array = [["FÁCIL", Color("5fe08a")], ["NORMAL", Color("ffd23f")], ["DIFÍCIL", Color("ff5f6d")]]
const STAGE := Vector2(240, 124)
## Primeiro lugar do "Seu bônus" do Pokémon na ficha do parceiro e a altura máxima de cada linha (com mais
## melhorias as linhas se apertam até caber no pé da ficha: 17 em 9 linhas de 14 px).
const BONUS_POKE_AT := Vector2(24, 398)
const BONUS_POKE_STEP := 17.0
const PAPER_INK := Color("3a2410")
const PAPER_SOFT := Color("7a6038")
const BAD := Color("a8321f")
const GOOD := Color("2f7a3c")
const CANVAS_TOP := Color("14100c")
const CANVAS_BOT := Color("231b13")
const SEAM := Color("2c2318")
const WOOD := Color("3d2815")
const WOOD_DARK := Color("2e1d0f")
const WOOD_LITE := Color("57391c")
const FRAME := Color("5d3b1e")
const FRAME_LITE := Color("7d5230")
const INK := Color("1a0f08")
const GOLD := Color("ffd23f")
const LAMP_AT := Vector2(64, 0)
const LAMP_GLOW := Color(1.0, 0.72, 0.32)

var _kind := "poke"
var _t := 0.0
var _board: Control
var _tabs: Dictionary = {}
var _purse: Label
var _purse_fit := ""
var _side: PaperCard
var _side_title: Label
var _cards: Dictionary = {}
var _nodes: Dictionary = {}
var _dex := 4
var _note: Label
var _back: Button
var _meta: Dictionary = {}
var _evo_book: Dictionary = {}
var _poke_group: Array[CanvasItem] = []
var _trainer_group: Array[CanvasItem] = []
var _stage_box: Control
var _holder: Node2D
var _sprite: PmdSprite
var _sprite_dex := -1
var _mon_name: Label
var _mon_no: Label
var _type_chips: Array[Label] = []
var _evo: Label
var _points_lbl: Label
var _meter: Control
var _medals: Control
var _hint: Label
var _bonus_poke: Array[Dictionary] = []
var _bonus_trainer: Array[Dictionary] = []
var _bonus_empty: Label
var _prev: Button
var _next: Button
var _sparks: CPUParticles2D
var _stamp: Panel
var _tweens: Dictionary = {}
## Rolagem do quadro por aba: a vista (recorta), a página de cada aba, a 1ª linha à vista, as linhas que cabem,
## o total de linhas e o passo de uma linha.
var _view: Control
var _pages: Dictionary = {}
var _top_row: Dictionary = {}
var _fit_rows: Dictionary = {}
var _row_count: Dictionary = {}
var _row_step: Dictionary = {}
var _scroll_marks: Control
## Golpes (data/moves.json), lidos uma vez, e o seletor de ataque: a camada, a ficha, o título, a explicação, a rolagem,
## os botões (cada um com o ícone, o nome e a linha de baixo), a melhoria aberta ("start"/"start2") e os ids na grade.
var _moves: Dictionary = {}
var _picker: Control
var _pick_card: PaperCard
var _pick_title: Label
var _pick_sub: Label
var _pick_scroll: ScrollContainer
var _pick_buttons: Array[Button] = []
var _pick_for := ""
var _pick_ids: Array[String] = []


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	_meta = meta if meta is Dictionary else {}
	var evo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
	_evo_book = evo if evo is Dictionary else {}
	var moves: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	_moves = moves if moves is Dictionary else {}
	_build_header()
	_build_board()
	show_kind("poke")
	refresh()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()
	_fit_purse()
	if _kind == "poke" and _sprite != null:
		_sprite.advance(delta)


## O saldo com muitos dígitos não pode entrar no botão VOLTAR: a letra desce até caber (só quando o texto muda).
func _fit_purse() -> void:
	if _purse.text == _purse_fit:
		return
	_purse_fit = _purse.text
	var room := _back.position.x - _purse.position.x - 8.0
	var px := 20
	while px > 12 and UiStyle.bold.get_string_size(_purse.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > room:
		px -= 1
	_purse.add_theme_font_size_override("font_size", px)
	_purse.position.y = 36.0 + float(20 - px) * 0.5


## Foco inicial para teclado e controle: a primeira ficha da aba.
func focus_default() -> void:
	_focus_first()


func _focus_first() -> void:
	var list: Array = _cards[_kind]
	if not list.is_empty():
		((list[0] as PaperCard).get_meta("button") as Button).grab_focus.call_deferred()


## Ao abrir a tela: começa pelo parceiro da próxima run.
func open() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	_dex = int(cfg.dex) if cfg else 4
	refresh()


## Moedas, fichas, ficha do parceiro e "Seu bônus" (o Pokémon mostrado é o `_dex`).
func refresh() -> void:
	var save := get_node_or_null("/root/SaveGame")
	_purse.text = UiStyle.thousands(int(save.call("coins")) if save else 0)
	for key: String in _nodes.keys():
		_fill_card(key)
	_fill_side()


## Pokémon vizinho entre os que o jogador tem (por número, com volta).
func step_mon(dir: int) -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	var owned: Array[int] = []
	if cfg:
		for id: int in cfg.owned:
			owned.append(id)
	owned.sort()
	if owned.size() < 2:
		return
	var at := owned.find(_dex)
	_dex = owned[posmod((at if at >= 0 else 0) + dir, owned.size())]
	_note.text = ""
	refresh()


func show_kind(kind: String) -> void:
	_kind = kind
	for id: String in _tabs.keys():
		_paint_tab(_tabs[id] as Button, id == kind)
	for id: String in _cards.keys():
		for card: PaperCard in _cards[id]:
			card.visible = id == kind
			(card.get_meta("button") as Control).visible = id == kind
	for id: String in _pages.keys():
		(_pages[id] as Control).visible = id == kind
	if _scroll_marks != null:
		_scroll_marks.queue_redraw()
	_side_title.text = "FICHA DO PARCEIRO" if kind == "poke" else "SEU BÔNUS"
	_note.text = ""
	for node in _poke_group:
		node.visible = kind == "poke"
	for node in _trainer_group:
		node.visible = kind == "trainer"
	if _stage_box != null:
		_fill_side()


func current_kind() -> String:
	return _kind


## Roda do mouse sobre as fichas: rola uma linha (só nas abas que rolam).
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree() or picker_open() or not (event is InputEventMouseButton) or not (event as InputEventMouseButton).pressed:
		return
	var wheel := (event as InputEventMouseButton).button_index
	if wheel != MOUSE_BUTTON_WHEEL_UP and wheel != MOUSE_BUTTON_WHEEL_DOWN:
		return
	if _view == null or not _view.get_global_rect().has_point((event as InputEventMouseButton).global_position):
		return
	if int(_fit_rows.get(_kind, 0)) >= int(_row_count.get(_kind, 0)):
		return
	scroll_to_row(_kind, int(_top_row[_kind]) + (1 if wheel == MOUSE_BUTTON_WHEEL_DOWN else -1))
	get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	# Com o seletor de ataque aberto, Esc (ou o B do controle) fecha só ele, e os atalhos da Tenda ficam parados.
	if is_visible_in_tree() and picker_open():
		if event.is_action_pressed("ui_cancel"):
			close_picker()
			get_viewport().set_input_as_handled()
		elif event is InputEventKey and (event as InputEventKey).pressed:
			get_viewport().set_input_as_handled()
		return
	if not is_visible_in_tree() or not (event is InputEventKey) or not (event as InputEventKey).pressed or (event as InputEventKey).echo:
		return
	match (event as InputEventKey).keycode:
		KEY_Q:
			show_kind("poke")
			_focus_first()
			get_viewport().set_input_as_handled()
		KEY_E:
			show_kind("trainer")
			_focus_first()
			get_viewport().set_input_as_handled()
		KEY_Z:
			if _kind == "poke":
				step_mon(-1)
				get_viewport().set_input_as_handled()
		KEY_C:
			if _kind == "poke":
				step_mon(1)
				get_viewport().set_input_as_handled()


func _draw() -> void:
	# Lona da tenda: degradê e emendas verticais.
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([CANVAS_TOP, CANVAS_TOP, CANVAS_BOT, CANVAS_BOT]))
	for k in 12:
		draw_rect(Rect2(float(k) * 96.0 + 40.0, 0, 3, h), SEAM)
	# Luz do lampião: círculos suaves que tremem de leve (soma de senos, sem aleatoriedade).
	var flick := 0.5 + 0.5 * (sin(_t * 7.3) * 0.5 + sin(_t * 11.9 + 1.7) * 0.3 + sin(_t * 3.1) * 0.2)
	for ring in 5:
		var rad := 90.0 + float(ring) * 70.0
		draw_circle(LAMP_AT + Vector2(0, 60), rad, Color(LAMP_GLOW, (0.11 - float(ring) * 0.018) * (0.8 + 0.4 * flick)))
	_lantern(flick)


## O lampião pendurado: corda, tampa, corpo de latão com o vidro aceso e a base.
func _lantern(flick: float) -> void:
	var u := 4.0
	var c := LAMP_AT
	draw_rect(Rect2(c.x - 1.0, 0, 2, 22), Color("8a7448"))
	draw_rect(Rect2(c.x - u * 4.0, 22, u * 8.0, u * 2.0), INK)
	draw_rect(Rect2(c.x - u * 3.0, 22 + u, u * 6.0, u), Color("b88a3a"))
	draw_rect(Rect2(c.x - u * 5.0, 22 + u * 2.0, u * 10.0, u * 12.0), INK)
	draw_rect(Rect2(c.x - u * 4.0, 22 + u * 3.0, u * 8.0, u * 10.0), Color("2a1a0c"))
	draw_rect(Rect2(c.x - u * 3.0, 22 + u * 4.0, u * 6.0, u * 8.0), Color(1.0, 0.86, 0.45).lerp(Color(1.0, 0.95, 0.7), flick))
	draw_rect(Rect2(c.x - u * 2.0, 22 + u * 5.0, u * 2.0, u * 5.0), Color(1.0, 0.98, 0.85))
	draw_rect(Rect2(c.x - u * 5.0, 22 + u * 14.0, u * 10.0, u * 2.0), INK)
	draw_rect(Rect2(c.x - u * 4.0, 22 + u * 14.0, u * 8.0, u), Color("b88a3a"))


func _build_header() -> void:
	var title := UiStyle.label("TENDA DE PESQUISA", UiStyle.bold, 22, GOLD)
	title.position = Vector2(116, 24)
	add_child(title)
	var sub := UiStyle.label("MELHORIAS PERMANENTES", UiStyle.regular, 11, UiStyle.MUTED)
	sub.position = Vector2(118, 58)
	add_child(sub)
	var x := 440.0
	for pair: Array in KINDS:
		var tab := Button.new()
		tab.name = "Aba_%s" % pair[0]
		tab.text = str(pair[1])
		tab.position = Vector2(x, 26)
		tab.size = Vector2(140, 38)
		tab.add_theme_font_override("font", UiStyle.bold)
		tab.add_theme_font_size_override("font_size", 13)
		tab.pressed.connect(show_kind.bind(str(pair[0])))
		add_child(tab)
		_tabs[str(pair[0])] = tab
		x += 150.0
	var q := UiStyle.label("Q", UiStyle.bold, 11, UiStyle.MUTED)
	q.position = Vector2(420, 38)
	add_child(q)
	var e := UiStyle.label("E", UiStyle.bold, 11, UiStyle.MUTED)
	e.position = Vector2(742, 38)
	add_child(e)
	var coin := Control.new()
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.position = Vector2(758, 30)
	coin.size = Vector2(36, 36)
	coin.draw.connect(func() -> void: coin.draw_texture_rect(UiIcons.stat_icon("coin"), Rect2(0, 0, 36, 36), false))
	add_child(coin)
	_purse = UiStyle.label("0", UiStyle.bold, 20, GOLD)
	_purse.position = Vector2(798, 36)
	add_child(_purse)
	_back = Button.new()
	_back.text = "VOLTAR [ESC]"
	_back.focus_mode = Control.FOCUS_NONE
	_back.add_theme_font_override("font", UiStyle.bold)
	_back.add_theme_font_size_override("font_size", 12)
	_back.pressed.connect(func() -> void: closed.emit())
	var box := UiStyle.box(Color("3a2a16"), GOLD, 2, 0)
	for state in ["normal", "pressed", "focus"]:
		_back.add_theme_stylebox_override(state, box)
	_back.add_theme_stylebox_override("hover", UiStyle.box(Color("5a3f1f"), GOLD, 2, 0))
	_back.add_theme_color_override("font_color", GOLD)
	add_child(_back)
	_back.set_anchors_preset(PRESET_TOP_RIGHT)
	_back.offset_left = -150.0
	_back.offset_right = -24.0
	_back.offset_top = 26.0
	_back.offset_bottom = 62.0


func _paint_tab(tab: Button, on: bool) -> void:
	var face := Color("7d5230") if on else Color("2e1d0f")
	var edge := GOLD if on else Color("5d3b1e")
	tab.add_theme_stylebox_override("normal", UiStyle.box(face, edge, 3, 0))
	tab.add_theme_stylebox_override("hover", UiStyle.box(face.lightened(0.12), edge, 3, 0))
	tab.add_theme_stylebox_override("pressed", UiStyle.box(face.darkened(0.1), edge, 3, 0))
	tab.add_theme_stylebox_override("focus", UiStyle.box(face, Color.WHITE, 3, 0))
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		tab.add_theme_color_override(which, GOLD if on else Color("c9bfa6"))


func _build_board() -> void:
	_board = Control.new()
	_board.position = BOARD.position
	_board.size = BOARD.size
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	add_child(_board)
	_side = PaperCard.new()
	_side.position = SIDE.position
	_side.size = SIDE.size
	_side.accent = Color("ffd23f")
	add_child(_side)
	_side_title = UiStyle.label("", UiStyle.bold, 14, Color("3a2410"))
	_side_title.position = Vector2(24, 20)
	_side.add_child(_side_title)
	_build_side()
	# A vista das fichas: recorta o que passa do quadro (a folga de cima deixa a fita da 1ª linha à vista).
	_view = Control.new()
	_view.name = "VistaFichas"
	_view.position = GRID_AT - Vector2(0, TAPE_ROOM)
	_view.size = Vector2(CARD.x * 2.0 + GAP.x + 8.0, GRID_H + TAPE_ROOM)
	_view.clip_contents = true
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	_scroll_marks = Control.new()
	_scroll_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_marks.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scroll_marks.draw.connect(_draw_scroll_marks)
	add_child(_scroll_marks)
	var up := get_node_or_null("/root/Upgrades")
	for pair: Array in KINDS:
		var kind := str(pair[0])
		var list: Array[PaperCard] = []
		var ids: Array = up.call("ids", kind) if up else []
		var rows := (ids.size() + 1) / 2
		var low := rows > _rows_that_fit(CARD.y, GAP.y)
		var step := (CARD_LOW + GAP_LOW) if low else (CARD + GAP)
		var page := Control.new()
		page.name = "Pagina_%s" % kind
		page.position = Vector2(0, TAPE_ROOM)
		page.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_view.add_child(page)
		_pages[kind] = page
		_top_row[kind] = 0
		_row_count[kind] = rows
		_fit_rows[kind] = _rows_that_fit(step.y - (GAP_LOW.y if low else GAP.y), GAP_LOW.y if low else GAP.y)
		_row_step[kind] = step.y
		for i in ids.size():
			var card := _build_card(kind, str(ids[i]), PARTS_LOW if low else PARTS, CARD_LOW if low else CARD)
			card.position = Vector2(float(i % 2) * step.x, float(i / 2) * step.y)
			card.set_meta("home", card.position)
			card.set_meta("row", i / 2)
			page.add_child(card)
			var button := card.get_meta("button") as Button
			button.position = card.position
			button.focus_entered.connect(_follow.bind(kind, i / 2))
			page.add_child(button)
			list.append(card)
		_cards[kind] = list
		# ↑ e ↓ entre as fichas vão à de cima/baixo na mesma coluna por caminho fixo: as linhas roladas para
		# fora ficam em cima das abas (ou embaixo do quadro), e a busca por distância do Godot pularia para lá.
		for i in list.size():
			var button := list[i].get_meta("button") as Button
			if i >= 2:
				button.focus_neighbor_top = button.get_path_to(list[i - 2].get_meta("button") as Button)
			if i + 2 < list.size():
				button.focus_neighbor_bottom = button.get_path_to(list[i + 2].get_meta("button") as Button)
		_show_rows(kind)
	_note = UiStyle.label("", UiStyle.bold, 12, GOLD)
	_note.position = Vector2(48, 690)
	_note.size = Vector2(700, 20)
	add_child(_note)
	var hint := UiStyle.label("SETAS ESCOLHER   ENTER COMPRAR   Q E ABAS   Z C POKEMON", UiStyle.regular, 10, UiStyle.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hint.position = Vector2(620, 694)
	hint.size = Vector2(400, 16)
	add_child(hint)
	_sparks = CPUParticles2D.new()
	_sparks.one_shot = true
	_sparks.emitting = false
	_sparks.explosiveness = 1.0
	_sparks.lifetime = 0.7
	_sparks.direction = Vector2(0, -1)
	_sparks.spread = 90.0
	_sparks.initial_velocity_min = 90.0
	_sparks.initial_velocity_max = 220.0
	_sparks.gravity = Vector2(0, 420)
	_sparks.scale_amount_min = 3.0
	_sparks.scale_amount_max = 6.0
	var ramp := Gradient.new()
	ramp.colors = PackedColorArray([Color.WHITE, Color.WHITE, Color(1, 1, 1, 0)])
	ramp.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	_sparks.color_ramp = ramp
	add_child(_sparks)
	_stamp = Panel.new()
	_stamp.size = Vector2(150, 46)
	_stamp.pivot_offset = _stamp.size * 0.5
	_stamp.rotation = -0.14
	_stamp.visible = false
	_stamp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stamp.add_theme_stylebox_override("panel", UiStyle.box(Color("3fd46a"), Color("0d3a1c"), 4, 0))
	var stamp_text := UiStyle.label("MÁXIMO!", UiStyle.bold, 22, Color("0d3a1c"))
	stamp_text.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	stamp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stamp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stamp.add_child(stamp_text)
	add_child(_stamp)
	_build_picker()


## Quantas linhas de fichas de altura `card_h` (com `gap` entre elas) cabem na altura útil do quadro.
func _rows_that_fit(card_h: float, gap: float) -> int:
	return maxi(1, int(floorf((GRID_H + gap) / (card_h + gap))))


## O foco entrou numa ficha da linha `row`: se ela está fora da vista, o quadro rola o mínimo para mostrá-la.
func _follow(kind: String, row: int) -> void:
	var top := int(_top_row[kind])
	var fit := int(_fit_rows[kind])
	if row < top:
		scroll_to_row(kind, row)
	elif row >= top + fit:
		scroll_to_row(kind, row - fit + 1)


## Rola a aba até a linha `row` ficar no alto (presa entre a 1ª e a última posição possível).
func scroll_to_row(kind: String, row: int) -> void:
	var top := clampi(row, 0, maxi(0, int(_row_count[kind]) - int(_fit_rows[kind])))
	if top == int(_top_row[kind]):
		return
	_top_row[kind] = top
	_show_rows(kind)
	var page := _pages[kind] as Control
	var goal := TAPE_ROOM - float(top) * float(_row_step[kind])
	if is_inside_tree() and is_visible_in_tree():
		_tween(kind, "rolagem").tween_property(page, "position:y", goal, SCROLL_TIME).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	else:
		page.position.y = goal
	_scroll_marks.queue_redraw()


## As linhas fora da vista ficam transparentes e sem mouse (continuam no foco, para as setas chegarem nelas):
## assim a borda da linha de cima não aparece na folga da fita e um clique fora do quadro não compra nada.
func _show_rows(kind: String) -> void:
	var top := int(_top_row[kind])
	var fit := int(_fit_rows[kind])
	for card: PaperCard in _cards.get(kind, []):
		var row := int(card.get_meta("row"))
		var shown := row >= top and row < top + fit
		var button := card.get_meta("button") as Button
		card.modulate.a = 1.0 if shown else 0.0
		button.modulate.a = 1.0 if shown else 0.0
		button.mouse_filter = Control.MOUSE_FILTER_STOP if shown else Control.MOUSE_FILTER_IGNORE


## Retângulo da ficha nas coordenadas desta tela (a ficha mora na página que rola).
func card_rect(card: Control) -> Rect2:
	return Rect2(card.get_global_rect().position - get_global_rect().position, card.size)


## Sinais de rolagem: um trilho de latão à direita das fichas com o pegador na parte à vista, e uma plaquinha
## na moldura de cima e de baixo com a seta e quantas fichas há para aquele lado.
func _draw_scroll_marks() -> void:
	if not _row_count.has(_kind):
		return
	var rows := int(_row_count[_kind])
	var fit := int(_fit_rows[_kind])
	if fit >= rows:
		return
	var top := int(_top_row[_kind])
	var rail := Rect2(GRID_AT.x + CARD.x * 2.0 + GAP.x + 1.0, GRID_AT.y, 6.0, GRID_H)
	_scroll_marks.draw_rect(rail, INK)
	_scroll_marks.draw_rect(rail.grow(-1.0), WOOD_DARK)
	var nub_h := maxf(18.0, rail.size.y * float(fit) / float(rows))
	var nub_y := rail.position.y + (rail.size.y - nub_h) * float(top) / float(rows - fit)
	_scroll_marks.draw_rect(Rect2(rail.position.x, nub_y, rail.size.x, nub_h), INK)
	_scroll_marks.draw_rect(Rect2(rail.position.x + 1.0, nub_y + 1.0, rail.size.x - 2.0, nub_h - 2.0), GOLD.darkened(0.15))
	_scroll_marks.draw_rect(Rect2(rail.position.x + 1.0, nub_y + 1.0, 2.0, nub_h - 2.0), Color("fff0a8"))
	var total := (_cards[_kind] as Array).size()
	var above := top * 2
	var below := maxi(0, total - (top + fit) * 2)
	var mid_x := GRID_AT.x + CARD.x + GAP.x * 0.5
	if above > 0:
		_scroll_tag(Vector2(mid_x, BOARD.position.y + 6.0), true, above)
	if below > 0:
		_scroll_tag(Vector2(mid_x, BOARD.end.y - 6.0), false, below)


## Plaquinha na moldura: seta (desenhada em pixels) e "MAIS n".
func _scroll_tag(center: Vector2, up: bool, count: int) -> void:
	var text := "MAIS %d" % count
	var tw := UiStyle.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var w := tw + 30.0
	var r := Rect2(center.x - w * 0.5, center.y - 8.0, w, 16.0)
	_scroll_marks.draw_rect(r, INK)
	_scroll_marks.draw_rect(r.grow(-2.0), GOLD)
	var ax := r.position.x + 11.0
	for k in 4:
		var y := center.y + (float(k) * 2.0 - 4.0 if up else 3.0 - float(k) * 2.0)
		_scroll_marks.draw_rect(Rect2(ax - float(k) - 1.0, y, float(k) * 2.0 + 2.0, 2.0), INK)
	_scroll_marks.draw_string(UiStyle.bold, Vector2(r.position.x + 20.0, center.y + 4.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, INK)


## Uma ficha de melhoria: medalhão com o ícone, nome, efeito por nível, nível em marcas, "agora" e "próximo",
## o selo de preço e um botão transparente por cima (foco, mouse e compra). Os textos vêm de _fill_card.
func _build_card(kind: String, id: String, at: Dictionary, card_size: Vector2) -> PaperCard:
	var card := PaperCard.new()
	card.name = "Ficha_%s_%s" % [kind, id]
	card.size = card_size
	var accent := _accent_of(kind, id)
	card.accent = accent
	var medal := Control.new()
	medal.position = at["medal"]
	medal.size = Vector2(44, 44)
	medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	medal.draw.connect(func() -> void: _draw_medal(medal, kind, id, accent))
	card.add_child(medal)
	var name := _card_label(card, at["name"], UiStyle.bold, PAPER_INK)
	name.clip_text = true
	# O efeito quebra em duas linhas na ficha alta; na baixa ele cabe numa linha só.
	var unit := _card_label(card, at["unit"], UiStyle.regular, PAPER_SOFT)
	if (at["unit"][1] as Vector2).y > 20.0:
		unit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else:
		unit.clip_text = true
	var lvl := _card_label(card, at["lvl"], UiStyle.bold, PAPER_INK)
	var marks := Control.new()
	marks.position = at["marks"][0]
	marks.size = at["marks"][1]
	marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	marks.draw.connect(func() -> void: _draw_marks(marks, accent))
	card.add_child(marks)
	var now := _card_label(card, at["now"], UiStyle.regular, PAPER_SOFT)
	now.clip_text = true
	var next := _card_label(card, at["next"], UiStyle.bold, PAPER_INK)
	next.clip_text = true
	var seal := Panel.new()
	seal.position = at["seal"][0]
	seal.size = at["seal"][1]
	seal.set_meta("home_y", seal.position.y)
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(seal)
	var coin := TextureRect.new()
	coin.texture = UiIcons.stat_icon("coin")
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.stretch_mode = TextureRect.STRETCH_SCALE
	coin.position = at["coin"][0]
	coin.size = at["coin"][1]
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	seal.add_child(coin)
	var seal_x: Array = at["seal_x"]
	var seal_text := UiStyle.label("", UiStyle.bold, int(at["seal"][2]), PAPER_INK)
	seal_text.position = Vector2(float(seal_x[0]), float(at["seal_y"]))
	seal_text.size = Vector2(seal.size.x - float(seal_x[0]) - 4.0, 16)
	seal.add_child(seal_text)
	var button := Button.new()
	button.name = "Botao_%s_%s" % [kind, id]
	button.size = card.size
	button.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(1, 1, 1, 0.1)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = Color.WHITE
	ring.set_border_width_all(3)
	button.add_theme_stylebox_override("focus", ring)
	button.pressed.connect(_buy.bind(kind, id))
	# O botão fica na tela, parado no lugar da ficha: o balanço e o tranco da compra mexem só no papel, e a
	# navegação por foco (que olha a posição) não se confunde no meio da animação.
	card.set_meta("button", button)
	_nodes["%s/%s" % [kind, id]] = {"card": card, "name": name, "unit": unit, "unit_font": int(at["unit"][2]), "lvl": lvl, "marks": marks, "now": now, "next": next,
		"seal": seal, "coin": coin, "seal_text": seal_text, "seal_x": seal_x, "seal_font": int(at["seal"][2]), "seal_y": float(at["seal_y"]), "button": button, "kind": kind, "id": id}
	return card


## Um texto da ficha na posição, tamanho e fonte de `spec` ([pos, tam, tamanho da fonte]).
func _card_label(card: PaperCard, spec: Array, font: Font, color: Color) -> Label:
	var l := UiStyle.label("", font, int(spec[2]), color)
	l.position = spec[0]
	l.size = spec[1]
	card.add_child(l)
	return l


func _draw_medal(ci: Control, kind: String, id: String, accent: Color) -> void:
	var c := Vector2(22, 22)
	for k in range(-9, 10):
		var half := floorf(sqrt(maxf(0.0, 22.0 * 22.0 - float(k * k) * 4.0)) / 2.0) * 2.0
		ci.draw_rect(Rect2(c.x - half, c.y + float(k) * 2.0 - 1.0, half * 2.0, 2.0), PaperCard.INK)
	for k in range(-8, 9):
		var half := floorf(sqrt(maxf(0.0, 19.0 * 19.0 - float(k * k) * 4.0)) / 2.0) * 2.0
		ci.draw_rect(Rect2(c.x - half, c.y + float(k) * 2.0 - 1.0, half * 2.0, 2.0), accent.darkened(0.35))
	for k in range(-6, 5):
		var half := floorf(sqrt(maxf(0.0, 14.0 * 14.0 - float(k * k) * 4.0)) / 2.0) * 2.0
		ci.draw_rect(Rect2(c.x - half - 2.0, c.y + float(k) * 2.0 - 5.0, half * 2.0, 2.0), accent.lightened(0.1))
	ci.draw_texture_rect(UiIcons.upgrade_icon(id, kind), Rect2(c.x - 18.0, c.y - 18.0, 36, 36), false)


## Nível em marcas: um segmento por nível, cheios com a cor da melhoria, vazios como casas de tinta.
func _draw_marks(ci: Control, accent: Color) -> void:
	var top := int(ci.get_meta("top", 1))
	var level := int(ci.get_meta("level", 0))
	var gap := 3.0
	var w := (ci.size.x - gap * float(top - 1)) / float(top)
	for i in top:
		var r := Rect2(float(i) * (w + gap), 0, w, ci.size.y)
		ci.draw_rect(r, PaperCard.INK)
		var inner := r.grow(-2.0)
		if i < level:
			ci.draw_rect(inner, accent)
			ci.draw_rect(Rect2(inner.position, Vector2(inner.size.x, 2.0)), accent.lightened(0.45))
			if i == int(ci.get_meta("flash_i", -1)) and float(ci.get_meta("flash", 0.0)) > 0.0:
				var f := float(ci.get_meta("flash"))
				ci.draw_rect(r.grow(f * 3.0), Color(1, 1, 1, f * 0.55))
				ci.draw_rect(inner, Color(1, 1, 1, f))
		else:
			ci.draw_rect(inner, Color("d9c79a"))


## O quadro: tábuas horizontais de madeira escura com veios, moldura com bisel e quatro pregos.
func _draw_board() -> void:
	var r := Rect2(Vector2.ZERO, BOARD.size)
	_board.draw_rect(Rect2(r.position + Vector2(6, 8), r.size), Color(0, 0, 0, 0.45))
	_board.draw_rect(r, INK)
	var inner := r.grow(-12.0)
	_board.draw_rect(inner, WOOD)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var y := inner.position.y
	while y < inner.end.y:
		var plank := minf(44.0, inner.end.y - y)
		var shade := rng.randf_range(-0.05, 0.06)
		_board.draw_rect(Rect2(inner.position.x, y, inner.size.x, plank), WOOD.lightened(shade) if shade > 0.0 else WOOD.darkened(-shade))
		_board.draw_rect(Rect2(inner.position.x, y, inner.size.x, 2), WOOD_DARK)
		_board.draw_rect(Rect2(inner.position.x, y + 2, inner.size.x, 2), WOOD_LITE)
		for k in 9:
			var gx := inner.position.x + rng.randf() * inner.size.x
			var gy := y + 8.0 + rng.randf() * (plank - 14.0)
			_board.draw_rect(Rect2(gx, gy, 20.0 + rng.randf() * 60.0, 2), Color(WOOD_DARK, 0.55))
		y += plank
	# Moldura: duas bordas (escura por fora, clara por dentro).
	_board.draw_rect(Rect2(0, 0, r.size.x, 12), FRAME)
	_board.draw_rect(Rect2(0, r.size.y - 12, r.size.x, 12), FRAME)
	_board.draw_rect(Rect2(0, 0, 12, r.size.y), FRAME)
	_board.draw_rect(Rect2(r.size.x - 12, 0, 12, r.size.y), FRAME)
	_board.draw_rect(Rect2(3, 3, r.size.x - 6, 3), FRAME_LITE)
	_board.draw_rect(Rect2(3, 3, 3, r.size.y - 6), FRAME_LITE)
	_board.draw_rect(Rect2(12, 12, r.size.x - 24, 3), INK)
	_board.draw_rect(Rect2(12, r.size.y - 15, r.size.x - 24, 3), INK)
	_board.draw_rect(Rect2(12, 12, 3, r.size.y - 24), INK)
	_board.draw_rect(Rect2(r.size.x - 15, 12, 3, r.size.y - 24), INK)
	for corner in [Vector2(6, 6), Vector2(r.size.x - 9, 6), Vector2(6, r.size.y - 9), Vector2(r.size.x - 9, r.size.y - 9)]:
		_board.draw_rect(Rect2(corner, Vector2(3, 3)), Color("b8b0a0"))


## Textos e estado da ficha, com os números do `Upgrades`.
func _fill_card(key: String) -> void:
	var n: Dictionary = _nodes[key]
	var up := get_node("/root/Upgrades")
	var kind := str(n["kind"])
	var id := str(n["id"])
	var row: Dictionary = up.call("info", kind, id)
	var level := int(up.call("level", kind, id, _dex))
	var top := int(row["max"])
	var unit := str(row["unit"])
	(n["name"] as Label).text = str(row["name"]).to_upper()
	var unit_label := n["unit"] as Label
	unit_label.text = unit
	(n["lvl"] as Label).text = "NÍVEL %d / %d" % [level, top]
	var marks := n["marks"] as Control
	marks.set_meta("level", level)
	marks.set_meta("top", top)
	marks.queue_redraw()
	(n["now"] as Label).text = "AGORA    %s" % (_amount(unit, level, id) if level > 0 else "nada ainda")
	(n["next"] as Label).text = "PRÓXIMO  %s" % _amount(unit, level + 1, id) if level < top else "NO MÁXIMO"
	var reason := str(up.call("block_reason", kind, id, _dex))
	# Golpe inicial e Segundo golpe inicial comprados: o efeito diz o ataque que vale, e a ficha abre o seletor.
	var picks := kind == "poke" and PICK_KEYS.has(id) and level > 0
	if picks:
		unit_label.text = _pick_line(id)
		(n["next"] as Label).text = "ENTER  TROCAR"
	# Ficha baixa (efeito numa linha só): a letra desce até a frase inteira caber ("+14% de chance de 4 cartas ao
	# subir de nível", cartas-de-nivel C4; o nome do ataque escolhido, M3), sem cortar.
	if unit_label.clip_text:
		var unit_px := int(n["unit_font"])
		while unit_px > 7 and UiStyle.regular.get_string_size(unit_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, unit_px).x > unit_label.size.x:
			unit_px -= 1
		unit_label.add_theme_font_size_override("font_size", unit_px)
	var cost := int(up.call("cost", kind, id, level))
	var fill := Color("ffd23f")
	var ink := PAPER_INK
	var text := "COMPRAR  %d" % cost
	match reason:
		"coins":
			fill = Color("b3a47c")
			ink = BAD
			text = "FALTAM  %d" % (cost - int((get_node("/root/SaveGame") as Node).call("coins")))
		"max":
			fill = Color("5fe08a")
			ink = Color("0d3a1c")
			text = "MÁXIMO"
		"cap":
			fill = Color("8a4a3a")
			ink = Color("f4ecd8")
			text = "TETO ATINGIDO"
		"needs":
			fill = Color("8a4a3a")
			ink = Color("f4ecd8")
			text = str(up.call("block_text", kind, id, _dex)).trim_suffix(".").to_upper()
	if picks:
		fill = Color("5fe08a")
		ink = Color("0d3a1c")
		text = "TROCAR ATAQUE"
	(n["seal"] as Panel).add_theme_stylebox_override("panel", UiStyle.box(fill, PaperCard.INK, 3, 0))
	var seal_text := n["seal_text"] as Label
	seal_text.text = text
	seal_text.add_theme_color_override("font_color", ink)
	(n["coin"] as TextureRect).visible = reason == "" or reason == "coins"
	(n["coin"] as TextureRect).modulate = Color.WHITE if reason == "" else Color(1, 1, 1, 0.5)
	var seal_x: Array = n["seal_x"]
	seal_text.position.x = float(seal_x[0]) if reason == "" or reason == "coins" else float(seal_x[1])
	# Preços grandes (o Treinador passa de 100 mil): a letra do selo desce até caber, sem cortar.
	var room := (n["seal"] as Control).size.x - seal_text.position.x - 4.0
	var font_px := int(n["seal_font"])
	while font_px > 7 and UiStyle.bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px).x > room:
		font_px -= 1
	seal_text.add_theme_font_size_override("font_size", font_px)
	seal_text.position.y = float(n["seal_y"]) + float(int(n["seal_font"]) - font_px) * 0.5
	(n["card"] as Control).set_meta("reason", reason)


## O valor do efeito no nível em texto curto; um efeito sem número (Repertório: "Começa com 2 golpes") vira ATIVO, e o
## que conta pontos (POINTS: Sorte de raridade) vira "+N".
static func _amount(unit: String, level: int, id := "") -> String:
	if bool(UpgradeText.parse(unit)["ok"]):
		return _bonus_amount(unit, level, id) + str(AMOUNT_SUFFIX.get(id, ""))
	return "+%d" % level if POINTS.has(id) else "ATIVO"


## O valor do efeito no nível, com a base fixa somada quando a melhoria tem uma (AMOUNT_BASE): "+24", "1800".
static func _bonus_amount(unit: String, level: int, id: String) -> String:
	if AMOUNT_BASE.has(id):
		return "%d" % roundi(float(AMOUNT_BASE[id]) + UpgradeText.value(unit, level))
	return UpgradeText.amount(unit, level)


## Comprar o próximo nível da melhoria: o `Upgrades` decide e grava; a tela repinta e dá o retorno
## (ou balança a ficha e avisa por que não).
func _buy(kind: String, id: String) -> void:
	var up := get_node("/root/Upgrades")
	if kind == "poke" and PICK_KEYS.has(id) and int(up.call("level", kind, id, _dex)) > 0:
		open_picker(id)
		return
	var key := "%s/%s" % [kind, id]
	var save := get_node("/root/SaveGame")
	var before := int(save.call("coins"))
	if not bool(up.call("buy", kind, id, _dex)):
		_note.add_theme_color_override("font_color", Color("ff8a7a"))
		_note.text = str(up.call("block_text", kind, id, _dex))
		_shake(key)
		return
	refresh()
	_celebrate(key, before)
	if kind == "poke" and PICK_KEYS.has(id):
		_note.text = "%s COMPRADO: ENTER NA FICHA PARA ESCOLHER O ATAQUE" % str((up.call("info", kind, id) as Dictionary)["name"]).to_upper()


## Um tween da ficha `key` para o efeito `fx`; o anterior do mesmo efeito para onde estava.
func _tween(key: String, fx: String) -> Tween:
	var id := "%s|%s" % [key, fx]
	if _tweens.has(id) and (_tweens[id] as Tween).is_valid():
		(_tweens[id] as Tween).kill()
	var t := create_tween()
	_tweens[id] = t
	return t


## A compra deu certo: a marca nova acende, o saldo desce contando, o preço dá um pulinho, saem faíscas, o
## bônus pisca e, no último nível, o carimbo MÁXIMO bate na ficha.
func _celebrate(key: String, coins_before: int) -> void:
	var n: Dictionary = _nodes[key]
	var up := get_node("/root/Upgrades")
	var kind := str(n["kind"])
	var id := str(n["id"])
	var row: Dictionary = up.call("info", kind, id)
	var level := int(up.call("level", kind, id, _dex))
	var top := int(row["max"])
	var card := n["card"] as PaperCard
	var accent := _accent_of(kind, id)
	_note.add_theme_color_override("font_color", GOLD)
	_note.text = "%s  NÍVEL %d: %s" % [str(row["name"]).to_upper(), level, UpgradeText.total(str(row["unit"]), level).to_upper()]
	# A marca nova: clarão que apaga.
	var marks := n["marks"] as Control
	marks.set_meta("flash_i", level - 1)
	_tween(key, "marca").tween_method(func(v: float) -> void:
		marks.set_meta("flash", v)
		marks.queue_redraw(), 1.0, 0.0, 0.5)
	# O saldo desce contando, com um piscar.
	var coins_after := int(get_node("/root/SaveGame").call("coins"))
	_purse.text = UiStyle.thousands(coins_before)
	_purse.modulate = Color(1.0, 0.6, 0.5)
	var purse := _tween("purse", "saldo").set_parallel()
	purse.tween_method(func(v: float) -> void: _purse.text = UiStyle.thousands(int(v)), float(coins_before), float(coins_after), 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	purse.tween_property(_purse, "modulate", Color.WHITE, 0.4)
	# O selo de preço pula e a ficha dá um tranco para cima.
	var seal := n["seal"] as Control
	var seal_y := float(seal.get_meta("home_y"))
	seal.position.y = seal_y
	var hop := _tween(key, "selo")
	hop.tween_property(seal, "position:y", seal_y - 8.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	hop.tween_property(seal, "position:y", seal_y, 0.18).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var home: Vector2 = card.get_meta("home")
	card.position = home
	var lift := _tween(key, "ficha")
	lift.tween_property(card, "position:y", home.y - 4.0, 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	lift.tween_property(card, "position:y", home.y, 0.16).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	# Faíscas na marca nova (mais no último nível).
	var seg_w := (marks.size.x - 3.0 * float(top - 1)) / float(top)
	_sparks.position = card_rect(card).position + marks.position + Vector2(float(level - 1) * (seg_w + 3.0) + seg_w * 0.5, 7.0)
	_sparks.color = accent.lightened(0.3)
	_sparks.amount = 36 if level >= top else 14
	_sparks.restart()
	_sparks.emitting = true
	# O bônus da melhoria pisca e a barra de pontos também.
	var slots: Array[Dictionary] = _bonus_poke if kind == "poke" else _bonus_trainer
	for slot in slots:
		if slot.get("id", "") == id and (slot["amount"] as Label).visible:
			var amount := slot["amount"] as Label
			amount.modulate = Color(2.2, 2.0, 1.0)
			_tween(key, "bonus").tween_property(amount, "modulate", Color.WHITE, 0.6)
	if kind == "poke":
		_meter.modulate = Color(1.6, 1.5, 1.0)
		_tween("medidor", "pulso").tween_property(_meter, "modulate", Color.WHITE, 0.5)
	# O último nível: carimbo MÁXIMO no meio da ficha.
	if level >= top:
		_stamp.position = card_rect(card).position + (card.size - _stamp.size) * 0.5
		_stamp.visible = true
		_stamp.modulate = Color(1, 1, 1, 0)
		_stamp.scale = Vector2.ONE * 3.0
		var stamp := _tween(key, "carimbo")
		stamp.tween_property(_stamp, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		stamp.parallel().tween_property(_stamp, "modulate:a", 1.0, 0.1)
		stamp.tween_interval(1.1)
		stamp.tween_property(_stamp, "modulate:a", 0.0, 0.3)
		stamp.tween_callback(func() -> void: _stamp.visible = false)


## Não deu para comprar: a ficha balança e o selo pisca em vermelho.
func _shake(key: String) -> void:
	var n: Dictionary = _nodes[key]
	var card := n["card"] as Control
	var home: Vector2 = card.get_meta("home")
	card.position = home
	var t := _tween(key, "balanco")
	for dx in [7.0, -7.0, 5.0, -5.0, 2.0, 0.0]:
		t.tween_property(card, "position:x", home.x + dx, 0.04)
	var seal := n["seal"] as Control
	seal.modulate = Color(1.5, 0.7, 0.6)
	_tween(key, "selo_erro").tween_property(seal, "modulate", Color.WHITE, 0.35)


# --- A ficha lateral: o parceiro (aba Pokémon) e o "Seu bônus" (as duas abas) -------------------------------

func _build_side() -> void:
	# Palco: o sprite animado sobre um piso na cor do tipo, com ◀ ▶ nas pontas.
	_stage_box = Control.new()
	_stage_box.position = Vector2(24, 44)
	_stage_box.size = STAGE
	_stage_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_box.draw.connect(_draw_stage)
	_side.add_child(_stage_box)
	_poke_group.append(_stage_box)
	_holder = Node2D.new()
	_holder.position = Vector2(STAGE.x * 0.5, STAGE.y - 20.0)
	_stage_box.add_child(_holder)
	_sprite = PmdSprite.new()
	_holder.add_child(_sprite)
	_prev = _arrow_button("<", Vector2(6, STAGE.y * 0.5 - 20.0), -1)
	_next = _arrow_button(">", Vector2(STAGE.x - 34.0, STAGE.y * 0.5 - 20.0), 1)
	_mon_name = UiStyle.label("", UiStyle.bold, 16, PAPER_INK)
	_mon_name.position = Vector2(24, 176)
	_mon_name.size = Vector2(190, 20)
	_mon_name.clip_text = true
	_side.add_child(_mon_name)
	_poke_group.append(_mon_name)
	_mon_no = UiStyle.label("", UiStyle.regular, 10, PAPER_SOFT)
	_mon_no.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_mon_no.position = Vector2(180, 180)
	_mon_no.size = Vector2(84, 14)
	_side.add_child(_mon_no)
	_poke_group.append(_mon_no)
	for i in 2:
		var chip := UiStyle.label("", UiStyle.bold, 10, Color.WHITE)
		chip.position = Vector2(24.0 + float(i) * 82.0, 198)
		chip.size = Vector2(76, 16)
		chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_side.add_child(chip)
		_type_chips.append(chip)
		_poke_group.append(chip)
	_evo = UiStyle.label("", UiStyle.regular, 10, PAPER_SOFT, true)
	_evo.position = Vector2(24, 218)
	_evo.size = Vector2(240, 26)
	_side.add_child(_evo)
	_poke_group.append(_evo)
	_points_lbl = UiStyle.label("", UiStyle.bold, 12, PAPER_INK)
	_points_lbl.position = Vector2(24, 246)
	_points_lbl.size = Vector2(240, 16)
	_side.add_child(_points_lbl)
	_poke_group.append(_points_lbl)
	_meter = Control.new()
	_meter.position = Vector2(24, 264)
	_meter.size = Vector2(240, 30)
	_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_meter.draw.connect(_draw_meter)
	_side.add_child(_meter)
	_poke_group.append(_meter)
	_medals = Control.new()
	_medals.position = Vector2(24, 294)
	_medals.size = Vector2(240, 58)
	_medals.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_medals.draw.connect(_draw_medals)
	_side.add_child(_medals)
	_poke_group.append(_medals)
	_hint = UiStyle.label("", UiStyle.regular, 10, PAPER_SOFT, true)
	_hint.position = Vector2(24, 352)
	_hint.size = Vector2(240, 28)
	_side.add_child(_hint)
	_poke_group.append(_hint)
	# "Seu bônus" do Pokémon: um lugar por melhoria da aba, em duas colunas; o do treinador: 10 em uma.
	var head := UiStyle.label("SEU BÔNUS", UiStyle.bold, 11, PAPER_INK)
	head.position = Vector2(24, BONUS_POKE_AT.y - 18.0)
	_side.add_child(head)
	_poke_group.append(head)
	var up := get_node_or_null("/root/Upgrades")
	var poke_n: int = (up.call("ids", "poke") as Array).size() if up else 0
	var rows := maxi(1, (poke_n + 1) / 2)
	var step := BONUS_POKE_STEP if rows < 2 else minf(BONUS_POKE_STEP, floorf((SIDE.size.y - 8.0 - BONUS_POKE_AT.y - 14.0) / float(rows - 1)))
	# Com muitas melhorias (22: 11 linhas de 11 px) o ícone e a letra encolhem junto com o passo, sem se sobrepor.
	var icon_px := 14 if step < BONUS_POKE_STEP else 16
	icon_px = mini(icon_px, int(step) - 1)
	var font := 14 if step >= 14.0 else 13
	for i in poke_n:
		_bonus_poke.append(_bonus_slot(BONUS_POKE_AT + Vector2(float(i % 2) * 130.0, float(i / 2) * step), font, icon_px, _poke_group))
	var note := UiStyle.label("Valem em todas as partidas, com qualquer Pokémon.", UiStyle.regular, 10, PAPER_SOFT, true)
	note.position = Vector2(24, 48)
	note.size = Vector2(240, 28)
	_side.add_child(note)
	_trainer_group.append(note)
	# Do treinador: uma coluna, uma linha por melhoria (o passo aperta para caber no pé da ficha).
	var trainer_n: int = (up.call("ids", "trainer") as Array).size() if up else 0
	var t_step := 42.0 if trainer_n < 2 else minf(42.0, floorf((SIDE.size.y - 8.0 - 88.0 - 28.0) / float(trainer_n - 1)))
	# O ícone (28 px) encolhe junto quando as linhas apertam (16 melhorias: passo 27), com 2 px entre eles.
	var t_icon := mini(28, int(t_step) - 2)
	# Com 21 melhorias (baús e Mapa do tesouro: passo 20) a letra encolhe junto, para as linhas não se tocarem.
	var t_font := 20 if t_step >= 24.0 else 17
	for i in trainer_n:
		_bonus_trainer.append(_bonus_slot(Vector2(24, 88.0 + float(i) * t_step), t_font, t_icon, _trainer_group))
	_bonus_empty = UiStyle.label("Nenhuma melhoria ainda.", UiStyle.regular, 11, PAPER_SOFT)
	_bonus_empty.position = BONUS_POKE_AT
	_side.add_child(_bonus_empty)


func _arrow_button(text: String, at: Vector2, dir: int) -> Button:
	var b := Button.new()
	b.text = text
	b.position = at
	b.size = Vector2(28, 40)
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", 18)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, GOLD)
	b.add_theme_stylebox_override("normal", UiStyle.box(Color(0.1, 0.07, 0.04, 0.8), PaperCard.INK, 3, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color(0.25, 0.17, 0.08, 0.9), GOLD, 3, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color(0.25, 0.17, 0.08, 0.9), GOLD, 3, 0))
	b.add_theme_stylebox_override("focus", UiStyle.box(Color(0.1, 0.07, 0.04, 0.8), Color.WHITE, 3, 0))
	b.pressed.connect(step_mon.bind(dir))
	_stage_box.add_child(b)
	return b


## Um lugar do "Seu bônus": ícone, valor em negrito e nome curto; o texto e o ícone vêm de _fill_side.
func _bonus_slot(at: Vector2, font: int, icon_px: int, group: Array[CanvasItem]) -> Dictionary:
	var icon := TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.position = at
	icon.size = Vector2(icon_px, icon_px)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_side.add_child(icon)
	var lift := float(icon_px - font) * 0.5
	var amount := UiStyle.label("", UiStyle.bold, font - 3, PAPER_INK)
	amount.position = at + Vector2(float(icon_px) + 6.0, lift + 1.0)
	_side.add_child(amount)
	var label := UiStyle.label("", UiStyle.regular, font - 5, PAPER_SOFT)
	# Coluna do valor: estreita nas duas colunas do Pokémon (letra até 14), larga na coluna única do Treinador.
	label.position = at + Vector2(float(icon_px) + 6.0 + (46.0 if font < 16 else 92.0), lift + 2.0)
	_side.add_child(label)
	group.append(icon)
	group.append(amount)
	group.append(label)
	return {"icon": icon, "amount": amount, "label": label}


func _draw_stage() -> void:
	var mon := Stats.mon_of(_dex)
	var types: Array = mon.get("types", [])
	var tint := UiIcons.type_color(str(types[0])) if not types.is_empty() else Color("b0a99f")
	var r := Rect2(Vector2.ZERO, STAGE)
	_stage_box.draw_rect(r, PaperCard.INK)
	var inner := r.grow(-3.0)
	_stage_box.draw_polygon(PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)]),
		PackedColorArray([tint.darkened(0.82), tint.darkened(0.82), tint.darkened(0.5), tint.darkened(0.5)]))
	_stage_box.draw_rect(Rect2(inner.position.x, inner.end.y - 34.0, inner.size.x, 2.0), Color(tint, 0.35))
	# Piso: elipse em degraus sob os pés.
	var c := Vector2(STAGE.x * 0.5, STAGE.y - 20.0)
	for k in range(-3, 4):
		var half := floorf(sqrt(maxf(0.0, 1.0 - float(k * k) / 12.0)) * 46.0 / 3.0) * 3.0
		_stage_box.draw_rect(Rect2(c.x - half, c.y + float(k) * 3.0 - 1.0, half * 2.0, 3.0), Color(0, 0, 0, 0.45))
	_stage_box.draw_rect(Rect2(inner.position.x, inner.position.y, inner.size.x, 3.0), Color(tint, 0.3))


func _draw_meter() -> void:
	var up := get_node("/root/Upgrades")
	var spent := int(up.call("spent", _dex))
	var cap := int(up.call("cap_of", _dex))
	var top := int(up.call("cap_at", 2))
	var w := _meter.size.x
	var bar := Rect2(0, 0, w, 14)
	_meter.draw_rect(bar, PaperCard.INK)
	var inner := bar.grow(-2.0)
	_meter.draw_rect(inner, Color("d9c79a"))
	# A parte acima do teto atual fica riscada (ainda trancada).
	var open_w := inner.size.x * float(cap) / float(top)
	var x := inner.position.x + open_w
	while x < inner.end.x:
		_meter.draw_rect(Rect2(x, inner.position.y, 2, inner.size.y), Color("a89a78"))
		x += 6.0
	_meter.draw_rect(Rect2(inner.position, Vector2(inner.size.x * float(spent) / float(top), inner.size.y)), GOLD)
	_meter.draw_rect(Rect2(inner.position, Vector2(inner.size.x * float(spent) / float(top), 2.0)), Color("fff0a8"))
	for tier in range(-1, 3):
		var mark := int(up.call("cap_at", tier))
		var tx := 2.0 + (w - 4.0) * float(mark) / float(top)
		_meter.draw_rect(Rect2(tx - 1.0, 0, 2, 18), PaperCard.INK)
		_meter.draw_string(UiStyle.regular, Vector2(minf(tx - 12.0, w - 24.0), 29), str(mark), HORIZONTAL_ALIGNMENT_CENTER, 24.0, 9, PAPER_SOFT)


func _draw_medals() -> void:
	var up := get_node("/root/Upgrades")
	var beaten := int(up.call("beaten_of", _dex))
	for tier in TIERS.size():
		var col: Color = (TIERS[tier] as Array)[1]
		var on := beaten >= tier
		var cx := 40.0 + float(tier) * 80.0
		for k in range(-6, 7):
			var half := floorf(sqrt(maxf(0.0, 13.0 * 13.0 - float(k * k) * 4.0)) / 2.0) * 2.0
			_medals.draw_rect(Rect2(cx - half, 14.0 + float(k) * 2.0 - 1.0, half * 2.0, 2.0), PaperCard.INK)
		for k in range(-5, 6):
			var half := floorf(sqrt(maxf(0.0, 10.0 * 10.0 - float(k * k) * 4.0)) / 2.0) * 2.0
			_medals.draw_rect(Rect2(cx - half, 14.0 + float(k) * 2.0 - 1.0, half * 2.0, 2.0), col if on else Color("c2b48c"))
		if on:
			# Visto (pixels): o jogador venceu com esta linha.
			for p: Vector2 in [Vector2(-5, 0), Vector2(-3, 2), Vector2(-1, 4), Vector2(1, 2), Vector2(3, 0), Vector2(5, -2), Vector2(7, -4)]:
				_medals.draw_rect(Rect2(cx + p.x - 1.0, 12.0 + p.y, 3, 3), PaperCard.INK)
		_medals.draw_string(UiStyle.bold, Vector2(cx - 36.0, 40), str((TIERS[tier] as Array)[0]), HORIZONTAL_ALIGNMENT_CENTER, 72.0, 9, PAPER_INK if on else PAPER_SOFT)
		_medals.draw_string(UiStyle.regular, Vector2(cx - 36.0, 52), "TETO %d" % int(up.call("cap_at", tier)), HORIZONTAL_ALIGNMENT_CENTER, 72.0, 9, PAPER_SOFT)


func _fill_side() -> void:
	var up := get_node("/root/Upgrades")
	if _kind == "poke":
		var mon := Stats.mon_of(_dex)
		_mon_name.text = str(mon.get("name", "")).to_upper()
		_mon_no.text = "Nº %03d" % _dex
		var types: Array = mon.get("types", [])
		for i in 2:
			var chip := _type_chips[i]
			chip.visible = i < types.size()
			if chip.visible:
				var col := UiIcons.type_color(str(types[i]))
				chip.text = MoveText.type_name(str(types[i])).to_upper()
				chip.add_theme_stylebox_override("normal", UiStyle.box(col.darkened(0.25), PaperCard.INK, 2, 0))
				chip.add_theme_color_override("font_color", Color.WHITE)
		_evo.text = _line_text(_dex)
		_show_sprite()
		var spent := int(up.call("spent", _dex))
		var cap := int(up.call("cap_of", _dex))
		_points_lbl.text = "PONTOS  %d / %d" % [spent, cap]
		var beaten := int(up.call("beaten_of", _dex))
		var tiers: Array[String] = ["o Fácil", "o Normal", "o Difícil"]
		_hint.text = "Vença %s com esta linha para subir o teto a %d." % [tiers[beaten + 1], int(up.call("cap_at", beaten + 1))] if beaten < 2 else "Esta linha já tem o teto máximo."
		_meter.queue_redraw()
		_medals.queue_redraw()
		_stage_box.queue_redraw()
	var kind := "poke" if _kind == "poke" else "trainer"
	var slots: Array[Dictionary] = _bonus_poke if kind == "poke" else _bonus_trainer
	var shown := 0
	for id: String in up.call("ids", kind):
		var level := int(up.call("level", kind, id, _dex))
		if level <= 0 or shown >= slots.size():
			continue
		var unit := str((up.call("info", kind, id) as Dictionary)["unit"])
		var slot := slots[shown]
		slot["id"] = id
		(slot["icon"] as TextureRect).texture = UiIcons.upgrade_icon(id, kind)
		# Um efeito sem número (Repertório) conta como "+1" no bônus.
		(slot["amount"] as Label).text = _bonus_amount(unit, level, id) if bool(UpgradeText.parse(unit)["ok"]) else "+%d" % level
		(slot["label"] as Label).text = _short_of(kind, id)
		shown += 1
	for i in slots.size():
		for node: Control in [slots[i]["icon"], slots[i]["amount"], slots[i]["label"]]:
			node.visible = i < shown and _kind == kind
	_bonus_empty.visible = shown == 0
	_bonus_empty.position = BONUS_POKE_AT if kind == "poke" else Vector2(24, 92)


## O sprite animado do Pokémon mostrado: troca só quando muda, na escala inteira que cabe no palco.
func _show_sprite() -> void:
	# O parceiro pode ter trocado de versão (normal/brilhante) na Pokédex com esta tela fechada: a folha segue o save.
	var save := get_node_or_null("/root/SaveGame")
	_sprite.shiny = save != null and bool(save.call("partner_shiny")) and _dex == int(save.call("partner_dex"))
	_sprite.skin = str(save.call("partner_skin")) if save != null and _dex == int(save.call("partner_dex")) else ""
	if _sprite_dex == _dex:
		return
	_sprite_dex = _dex
	var book: Dictionary = _meta.get(str(_dex), {})
	if book.is_empty() or not ResourceLoader.exists("res://assets/pokemon/%d/Idle.png" % _dex):
		_sprite.visible = false
		return
	_sprite.visible = true
	_sprite.use_line(_dex, book)
	var frame_h := float((book.get("Idle", {}) as Dictionary).get("h", 32))
	var k := clampf(floorf((STAGE.y - 26.0) / frame_h), 1.0, 3.0)
	_holder.scale = Vector2.ONE * k / PmdSprite.ART


## "Charmander > Charmeleon > Charizard": a linha evolutiva (o primeiro ramo; "+N" se tem mais).
func _line_text(dex: int) -> String:
	var names: Array[String] = []
	var at := int(get_node("/root/Upgrades").call("root_of", dex))
	var extra := 0
	for _i in 6:
		names.append(str(Stats.mon_of(at).get("name", "")))
		var next: Array = (_evo_book.get(str(at), {}) as Dictionary).get("next", [])
		if next.is_empty():
			break
		extra += next.size() - 1
		at = int(next[0])
	return " > ".join(names) + ("  (+%d)" % extra if extra > 0 else "")


## Cor e nome curto da melhoria, com os ids que se repetem entre as abas separados pela aba.
func _accent_of(kind: String, id: String) -> Color:
	if kind == "poke" and POKE_ACCENT.has(id):
		return POKE_ACCENT[id]
	return ACCENT.get(id, GOLD)


func _short_of(kind: String, id: String) -> String:
	if kind == "poke" and POKE_SHORT.has(id):
		return str(POKE_SHORT[id])
	return str(SHORT.get(id, id)).to_upper()


# --- Seletor de ataque do Golpe inicial e do Segundo golpe inicial (plano melhorias-tenda-pokemon, M3) ----------

func _types() -> Array:
	return Stats.mon_of(_dex).get("types", [])


func _start_base() -> String:
	return StartPick.base_of(_dex, _types())


func _bought(id: String) -> bool:
	return int(get_node("/root/Upgrades").call("level", "poke", id, _dex)) > 0


## O golpe com que a run do Pokémon mostrado começa (o escolhido, se vale; senão o de série).
func start_first() -> String:
	return StartPick.first(_dex, _types(), _start_base(), _moves, _bought("start"))


## O segundo golpe escolhido, ou "" (ao acaso).
func start_second() -> String:
	return StartPick.second(_dex, _types(), _start_base(), _moves, _bought("start2"), start_first())


func _move_name(id: String) -> String:
	return str((_moves.get(id, {}) as Dictionary).get("name", id))


## O efeito da ficha comprada: o ataque que vale agora.
func _pick_line(id: String) -> String:
	if id == "start":
		var first := start_first()
		return "Começa com %s%s" % [_move_name(first), " (de série)" if first == _start_base() else ""]
	var second := start_second()
	return "2º ataque: %s" % (_move_name(second) if second != "" else "ao acaso")


## A camada escura, a ficha de papel do seletor, o título, a explicação, o botão de fechar, a grade com rolagem
## (botões criados uma vez) e a dica do pé.
func _build_picker() -> void:
	_picker = Control.new()
	_picker.name = "SeletorAtaque"
	_picker.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker.visible = false
	_picker.draw.connect(func() -> void: _picker.draw_rect(Rect2(Vector2.ZERO, _picker.size), Color(0.03, 0.02, 0.01, 0.62)))
	# Clique fora da ficha fecha o seletor.
	_picker.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			close_picker())
	add_child(_picker)
	_pick_card = PaperCard.new()
	_pick_card.position = PICK_RECT.position
	_pick_card.size = PICK_RECT.size
	_picker.add_child(_pick_card)
	# Depois de entrar na árvore (o _ready da ficha deixa o papel sem mouse): clique no papel não fecha o seletor.
	_pick_card.mouse_filter = Control.MOUSE_FILTER_STOP
	_pick_title = UiStyle.label("", UiStyle.bold, 16, PAPER_INK)
	_pick_title.position = Vector2(24, 18)
	_pick_title.size = Vector2(480, 22)
	_pick_title.clip_text = true
	_pick_card.add_child(_pick_title)
	_pick_sub = UiStyle.label("", UiStyle.regular, 10, PAPER_SOFT)
	_pick_sub.position = Vector2(24, 44)
	_pick_sub.size = Vector2(600, 16)
	_pick_card.add_child(_pick_sub)
	var shut := Button.new()
	shut.name = "FecharSeletor"
	shut.text = "FECHAR [ESC]"
	shut.focus_mode = Control.FOCUS_NONE
	shut.position = Vector2(PICK_RECT.size.x - 136.0, 16)
	shut.size = Vector2(112, 28)
	shut.add_theme_font_override("font", UiStyle.bold)
	shut.add_theme_font_size_override("font_size", 11)
	shut.add_theme_stylebox_override("normal", UiStyle.box(Color("3a2a16"), PaperCard.INK, 2, 0))
	shut.add_theme_stylebox_override("hover", UiStyle.box(Color("5a3f1f"), PaperCard.INK, 2, 0))
	shut.add_theme_stylebox_override("pressed", UiStyle.box(Color("5a3f1f"), PaperCard.INK, 2, 0))
	shut.add_theme_color_override("font_color", GOLD)
	shut.add_theme_color_override("font_hover_color", GOLD)
	shut.pressed.connect(close_picker)
	_pick_card.add_child(shut)
	_pick_scroll = ScrollContainer.new()
	_pick_scroll.position = Vector2(22, 72)
	_pick_scroll.size = Vector2(PICK_BTN.x * float(PICK_COLS) + 8.0 * float(PICK_COLS - 1) + 14.0, 444)
	_pick_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_pick_scroll.follow_focus = true
	_pick_card.add_child(_pick_scroll)
	var grid := GridContainer.new()
	grid.columns = PICK_COLS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 6)
	_pick_scroll.add_child(grid)
	for i in PICK_SLOTS:
		var b := Button.new()
		b.name = "Ataque_%d" % i
		b.custom_minimum_size = PICK_BTN
		b.clip_contents = true
		var icon := TextureRect.new()
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_SCALE
		icon.position = Vector2(6, 6)
		icon.size = Vector2(32, 32)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(icon)
		var name := UiStyle.label("", UiStyle.bold, 11, PAPER_INK)
		name.position = Vector2(46, 5)
		name.size = Vector2(PICK_BTN.x - 52.0, 16)
		name.clip_text = true
		b.add_child(name)
		var sub := UiStyle.label("", UiStyle.regular, 9, PAPER_SOFT)
		sub.position = Vector2(46, 24)
		sub.size = Vector2(PICK_BTN.x - 52.0, 14)
		sub.clip_text = true
		b.add_child(sub)
		b.set_meta("icon", icon)
		b.set_meta("name", name)
		b.set_meta("sub", sub)
		b.pressed.connect(_on_pick_pressed.bind(i))
		grid.add_child(b)
		_pick_buttons.append(b)
	var hint := UiStyle.label("SETAS ESCOLHER   ENTER CONFIRMAR   ESC VOLTAR   TROCAR É GRÁTIS", UiStyle.regular, 10, PAPER_SOFT)
	hint.position = Vector2(24, PICK_RECT.size.y - 30.0)
	hint.size = Vector2(612, 16)
	_pick_card.add_child(hint)


func picker_open() -> bool:
	return _picker != null and _picker.visible


## Os ids na grade do seletor aberto ("" é o "Ao acaso").
func picker_ids() -> Array[String]:
	return _pick_ids


## Abre o seletor da melhoria `id` ("start" ou "start2") do Pokémon mostrado. Só abre com a melhoria comprada.
func open_picker(id: String) -> bool:
	if not PICK_KEYS.has(id) or not _bought(id) or _moves.is_empty():
		return false
	_pick_for = id
	var base := _start_base()
	var first := start_first()
	var chosen := first if id == "start" else start_second()
	var all := StartPick.choices(_types(), base, _moves, _dex)
	# Ordem: o de série primeiro (no 1º golpe) ou "Ao acaso" (no 2º, sem o 1º golpe); o resto por nome.
	var rest: Array[String] = []
	for move_id in all:
		if move_id == first and id == "start2":
			continue
		if move_id == base and id == "start":
			continue
		rest.append(move_id)
	rest.sort_custom(func(a: String, b: String) -> bool: return _move_name(a).naturalnocasecmp_to(_move_name(b)) < 0)
	_pick_ids.clear()
	_pick_ids.append(base if id == "start" else "")
	_pick_ids.append_array(rest)
	var mon_name := str(Stats.mon_of(_dex).get("name", "")).to_upper()
	_pick_title.text = "%s  ·  %s" % ["GOLPE INICIAL" if id == "start" else "SEGUNDO GOLPE INICIAL", mon_name]
	_pick_sub.text = "Escolha o ataque com que a run começa." if id == "start" else "Escolha o segundo ataque (o primeiro é %s)." % _move_name(first)
	var focus_i := 0
	for i in _pick_buttons.size():
		var b := _pick_buttons[i]
		b.visible = i < _pick_ids.size()
		if not b.visible:
			continue
		var move_id := _pick_ids[i]
		var on := move_id == chosen
		if on:
			focus_i = i
		_paint_pick(b, move_id, on, id == "start" and move_id == base)
	_pick_neighbors()
	_picker.visible = true
	_pick_scroll.scroll_vertical = 0
	_note.text = ""
	if is_inside_tree():
		_pick_buttons[focus_i].grab_focus.call_deferred()
	return true


## Um botão do seletor: ícone do golpe (tipo e forma), nome (com "(de série)") e a linha de baixo (tipo e forma, ou
## ESCOLHIDO); o escolhido fica em papel dourado com borda grossa.
func _paint_pick(b: Button, move_id: String, on: bool, is_base: bool) -> void:
	var icon := b.get_meta("icon") as TextureRect
	var name := b.get_meta("name") as Label
	var sub := b.get_meta("sub") as Label
	if move_id == "":
		icon.texture = UiIcons.stat_icon("reroll")
		name.text = "Ao acaso"
		sub.text = "Sorteia o segundo ataque"
	else:
		var move: Dictionary = _moves.get(move_id, {})
		icon.texture = UiIcons.emblem(str(move.get("type", "normal")), str(move.get("kind", "")))
		name.text = "%s%s" % [_move_name(move_id), " (de série)" if is_base else ""]
		sub.text = "%s · %s" % [MoveText.type_name(str(move.get("type", "normal"))), MoveText.kind_name(str(move.get("kind", "")))]
	if on:
		sub.text = "ESCOLHIDO"
	var px := 11
	while px > 8 and UiStyle.bold.get_string_size(name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > name.size.x:
		px -= 1
	name.add_theme_font_size_override("font_size", px)
	sub.add_theme_color_override("font_color", Color("6a4a00") if on else PAPER_SOFT)
	var face := Color("ffd23f") if on else Color("e6d6a8")
	b.add_theme_stylebox_override("normal", UiStyle.box(face, PaperCard.INK, 3 if on else 2, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(face.lightened(0.25), PaperCard.INK, 3 if on else 2, 0))
	b.add_theme_stylebox_override("pressed", UiStyle.box(face.darkened(0.1), PaperCard.INK, 3, 0))
	b.add_theme_stylebox_override("focus", UiStyle.box(Color(1, 1, 1, 0), Color.WHITE, 3, 0))
	b.set_meta("move", move_id)


## Setas presas na grade do seletor (a busca do Godot pularia para as fichas atrás da camada): bordas param, e ↓
## na penúltima linha vai para o último botão quando a última linha é curta.
func _pick_neighbors() -> void:
	var n := _pick_ids.size()
	for i in n:
		var b := _pick_buttons[i]
		var me := b.get_path_to(b)
		var col := i % PICK_COLS
		b.focus_neighbor_left = b.get_path_to(_pick_buttons[i - 1]) if col > 0 else me
		b.focus_neighbor_right = b.get_path_to(_pick_buttons[i + 1]) if col < PICK_COLS - 1 and i + 1 < n else me
		b.focus_neighbor_top = b.get_path_to(_pick_buttons[i - PICK_COLS]) if i >= PICK_COLS else me
		var down := i + PICK_COLS
		if down >= n and i / PICK_COLS < (n - 1) / PICK_COLS:
			down = n - 1
		b.focus_neighbor_bottom = b.get_path_to(_pick_buttons[down]) if down < n else me
		b.focus_next = b.get_path_to(_pick_buttons[(i + 1) % n])
		b.focus_previous = b.get_path_to(_pick_buttons[(i - 1 + n) % n])


func _on_pick_pressed(i: int) -> void:
	if i < _pick_ids.size():
		pick_move(_pick_ids[i])


## Grava a escolha (o de série e o "Ao acaso" apagam a escolha do save), fecha o seletor e avisa.
func pick_move(move_id: String) -> void:
	if _pick_for == "" or not _pick_ids.has(move_id):
		return
	var which := _pick_for
	var store := "" if which == "start" and move_id == _start_base() else move_id
	StartPick.set_pick(str(PICK_KEYS[which]), _dex, store)
	close_picker()
	refresh()
	_note.add_theme_color_override("font_color", GOLD)
	var label := "GOLPE INICIAL" if which == "start" else "SEGUNDO GOLPE INICIAL"
	_note.text = "%s: %s" % [label, (_move_name(move_id) if move_id != "" else "ao acaso").to_upper()]
	var key := "poke/%s" % which
	if _nodes.has(key):
		var unit := (_nodes[key] as Dictionary)["unit"] as Label
		unit.modulate = Color(1.8, 1.5, 0.6)
		_tween(key, "escolha").tween_property(unit, "modulate", Color.WHITE, 0.6)


## Fecha o seletor e devolve o foco à ficha que o abriu.
func close_picker() -> void:
	if not picker_open():
		return
	_picker.visible = false
	var key := "poke/%s" % _pick_for
	if _nodes.has(key) and is_inside_tree():
		((_nodes[key] as Dictionary)["button"] as Button).grab_focus.call_deferred()
