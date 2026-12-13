extends Control

## Pokédex como aparelho vermelho aberto em duas metades (plano pokedex-dispositivo).

signal partner_changed
signal closed
## Abrir a tela de Traits na linha de `dex` (plano 2026-12-09-traits; [R] ou Y na aba Dados).
signal traits_requested(dex: int)

const GENS: Array[String] = [
	"Kanto", "Johto", "Hoenn", "Sinnoh", "Teselia", "Kalos", "Alola", "Galar", "Paldea",
]

var _roster: Array = []
var _by_dex: Dictionary = {}
var _evo: Dictionary = {}
var _moves: Dictionary = {}
var _starters: Dictionary = {}
var _colors: Dictionary = {}
var _meta: Dictionary = {}
var _bold: Font
var _list: Control ## lista virtual: as linhas do conjunto ficam posicionadas aqui dentro
var _body: VBoxContainer
var _count: Label
var _search: LineEdit
var _tab_buttons: Array[Button] = []
var _tex_cache: Dictionary = {}
var _gen: int = 0
var _sel: int = 4
var _pick: Button
var _device: HBoxContainer
var _left_body: DexBody
var _right_body: DexBody

const LCD := preload("res://shaders/dex_lcd.gdshader")
const ShinyFx := preload("res://scripts/shiny_fx.gd")
## Silhueta por shader (T5): uma só para todos os sprites de quem o jogador não tem.
var _sil_mat: ShaderMaterial
## Folhas de sprite pedidas em segundo plano para as linhas da lista (T5): caminho → linhas à espera.
var _pending: Dictionary = {}
const ROW_H := 30 ## altura de uma linha da lista
const POOL := 24 ## linhas reaproveitadas da lista virtual (mais que as visíveis)
const HERO_SCALE := 4.0 ## escala do sprite na tela principal
var _list_scroll: ScrollContainer
var _pool: Array[Button] = []
var _rows_dex: Array[int] = [] ## números da lista filtrada, na ordem
var _empty: Label
var _hero_no: Label
var _hero_type: Label
var _hero_name: Label
var _hero_sprite: TextureRect
var _screen: PanelContainer
var _glass: Array[ShaderMaterial] = []
var _anim: Array[Texture2D] = [] ## quadros da pose parada (folha Idle, de frente)
var _anim_d: Array[float] = [] ## duração de cada quadro (s)
var _anim_i := 0
var _anim_t := 0.0
var _foot_cache: Dictionary = {}
## Abas da tela de dados (T3), trocadas com [Q]/[E], ←→ ou clique; ficam ao trocar de Pokémon.
const TABS: Array[String] = ["Dados", "Golpes", "Evolução", "Mega", "Maestria", "Visual"]
## As teclas de aba têm a largura do texto mais TAB_PAD de cada lado e dividem a sobra: 6 (com a Visual) cabem com o
## "[Q] [E]" na metade esquerda em 1280×720.
const TAB_PAD := 7
var _tab := 0
var _arrow_tex: Dictionary = {} ## seta da natureza (1 sobe, 0 desce), feita uma vez
var _tab_keys: Array[Button] = []
## Vida do aparelho (T4): a tela principal acende, as luzes piscam e a lente pulsa ao trocar de
## Pokémon; o aparelho sobe ao abrir.
const POWER_TIME := 0.25
const LED_STEP := 0.07
const OPEN_RISE := 40.0
var _screen_glass: ShaderMaterial
var _fx: Tween
var _shown_dex := -1 ## último Pokémon mostrado na tela (só acende quando muda)

## Cores de LCD das telas do aparelho.
const LCD_BG := Color("0f2a22")
const LCD_INK := Color("9ff0c0")
const LCD_DIM := Color("4f7a62")
## Formas só VISTAS (companheiro capturado ou evoluído numa run, sem ter a espécie): coloridas e com nome, mas com o
## selo "VISTO" em âmbar onde ficaria o "possui"; atributos e IVs só para quem o jogador tem (companheiros-captura, T6).
const SEEN_INK := Color("ffc857")
const SEEN_TAG := "VISTO"
var _hero_seen: Label
var _hero_trait: Label
## Brilhante (plano shinies, S7): quem tem o brilhante alterna a versão vista no detalhe; a lista só ganha a marca ✦ (ícone).
const SHINY_NAME_INK := Color("ffe9a0")
## Aparência mostrada na tela principal e nos atributos (plano skins-e-shinies-do-web, F3): a que o Pokémon usa
## (SaveGame.appearance) ou, na aba Visual, a do cartão escolhido, se o jogador a tem.
var _view_shiny := false
var _view_skin := ""
var _hero_glint: ShaderMaterial
## Aba Visual: aparências do Pokémon (SaveGame.appearances), o cartão escolhido ([A]/[D], ←→, mouse), os cartões montados
## e os quadros animados de cada miniatura.
const LOOK_TAB := 5
const LOOK_CARD_H := 84.0
const LOOK_THUMB_TOP := 4.0
const LOOK_THUMB_H := 64.0 ## altura livre da miniatura no cartão (as poses paradas têm até ~31 px: cabem em 2×)
const LOOK_COLS := 4
const LOOK_USE_INK := Color("ffc857") ## selo EM USO e borda da aparência em uso (o âmbar do VISTO e do filtro)
const LOOK_SHINY_INK := Color("ffe9a0")
var _look_btn: Button ## "Aparência [V]" na tela principal: leva à aba Visual
var _look_list: Array[Dictionary] = []
var _look_at := 0
var _look_dex := -1 ## Pokémon da lista; ao trocar, o cartão escolhido volta para a aparência em uso
var _look_cards: Array[Button] = []
var _look_thumbs: Array[Dictionary] = [] ## {rect, frames, d, i, t} por cartão
var _look_note := "" ## resultado do último clique (fica até trocar de Pokémon)
var _look_cache: Dictionary = {} ## caminho da folha -> {frames, d, size}: quadros recortados no que tem pixel
## Aba Mega (plano 2026-12-08-megaevolucao, M4): pedras da linha por raridade, vínculo, bônus, equipar e fundir.
## [A]/[D] escolhem a pedra (ou clique na célula), [X] equipa, [U] desequipa, [F] funde 10 → 1 (controle: X, B, Y).
const MEGA_TAB := 3
const BOND_SEGS := 20
const BOND_HALF := 10 ## segmento do mínimo de 50%
var _mega_root := -1 ## linha da escolha atual (ao trocar, a escolha volta para a pedra equipada)
var _mega_dex := 0 ## célula escolhida: espécie mega e raridade
var _mega_tier := ""
var _mega_cells: Array[Button] = [] ## células da aba montada (checks e cliques)
var _mega_note := "" ## resultado da última ação (fica até trocar de Pokémon)
var _hero_scale := HERO_SCALE ## a forma mega (maior) desce até caber na tela principal
const HERO_STAGE_H := 182.0 ## altura livre do sprite na tela principal (258 − cabeçalho 24 − nome 52)
const MEGA_NAME_INK := Color("ffc2ee")
var _btn_equip: Button
var _btn_unequip: Button
var _btn_fuse: Button
## Filtros (plano 2026-12-09-filtros-da-pokedex; web js/ui/menu.js:6-8 e 343-418): só em memória, combinam com a geração
## e a busca (a busca ignora a geração, como no web). A Maestria entrou assim (`_f_mastery`). Ganchos para Favoritos e
## "Mais usados" (fora de escopo):
## um campo `_f_*` a mais, um teste em `_passes_filters`, uma tecla na faixa e, para "Mais usados", uma chave em `_sort_key`.
enum { STATUS_ALL, STATUS_OWN, STATUS_MISS }
enum { SORT_NUM, SORT_NAME, SORT_NEW }
const STATUS_TEXT: Array[String] = ["TODOS", "TENHO", "FALTAM"]
const SORT_TEXT: Array[String] = ["ORD Nº", "ORD A-Z", "ORD NOVOS"]
const TYPES: Array[String] = [
	"normal", "fire", "water", "grass", "electric", "ice", "fighting", "poison", "ground",
	"flying", "psychic", "bug", "rock", "ghost", "dragon", "dark", "steel", "fairy",
]
const DEX_BITS := 11 ## nº da Pokédex cabe em 11 bits (até 2047): a chave de ordem leva o nº nos bits de baixo
const DEX_MASK := (1 << DEX_BITS) - 1
const AT_CEIL := 1 << 42 ## teto do instante de obtenção (ms desde 1970, até ~2109) na chave de "recém-conseguidos"
const OWN_BIT := 1
const KNOW_BIT := 2
const SHINY_BIT := 4
const NAT_UP := Color("7dff9a") ## natureza: atributo que sobe (verde de LCD)
const NAT_DOWN := Color("ff7a7a") ## natureza: atributo que desce
const FILTER_INK := Color("ffc857") ## âmbar do LED e das teclas com filtro ligado (o mesmo do selo VISTO)
var _f_status := STATUS_ALL
var _f_type := -1 ## índice em TYPES; -1 = todos
var _f_shiny := false
var _f_roots := false ## "esconder formas evoluídas" do web (rootsOnly); aqui desligado por padrão (ver plano)
var _f_sort := SORT_NUM
## Pokédex em arrays tipados, montados uma vez no carregamento (índice = posição em _roster).
var _r_dex := PackedInt32Array()
var _r_gen := PackedInt32Array()
var _r_types := PackedInt32Array() ## bit k = TYPES[k]
var _r_root := PackedByteArray() ## 1 = primeira forma da linha (data/evo.json: root == dex)
var _r_fold := PackedStringArray() ## nome em minúsculas e sem acento, para a busca
var _r_rank := PackedInt32Array() ## posição em ordem alfabética
## Coleção do jogador por nº (refeita a cada filtragem a partir do RunConfig e do save; buffers reaproveitados).
var _have := PackedByteArray() ## OWN_BIT | KNOW_BIT | SHINY_BIT
var _got_at := PackedInt64Array() ## instante em que o jogador o ganhou (save.owned[dex].at, em ms); 0 = sem data
var _keys := PackedInt64Array() ## chaves de ordem da filtragem atual
var _scope_n := 0 ## quantos a geração/busca deixam antes dos filtros (o M de "N de M")
var _filter_bar: HBoxContainer
var _led: Panel
var _led_on: StyleBoxFlat
var _led_off: StyleBoxFlat
var _key_status: Button
var _key_type: Button
var _key_shiny: Button
var _key_roots: Button
var _key_sort: Button
var _key_clear: Button
var _type_pop: PanelContainer
var _type_keys: Array[Button] = [] ## [0] = todos, [k + 1] = TYPES[k]
## Maestria (plano 2026-12-09-maestria, seção 8; web menu.js:349-350, 410-411, 459-576): filtro "tem maestria" / "sem
## maestria" (só quem o jogador tem), progresso e medalhas na linha da lista e a aba Maestria na ficha.
enum { MASTERY_ALL, MASTERY_GOT, MASTERY_MISS }
const MASTERY_TEXT: Array[String] = ["MAESTRIA", "MAESTRIA", "SEM MAEST."]
const MASTERY_BIT := 8 ## em _have: tem a 1ª medalha do tipo principal (Mastery.done)
const MASTERY_TAB := 4
var _f_mastery := MASTERY_ALL
var _key_mastery: Button
## Ensinar MT e usar Menta pela ficha (plano 2026-12-09-loja-kecleon, Ajustes pós-aprovação): [X] (controle: X) abre o
## seletor sobre a tela da lista, com as MTs da Mochila que ele aprende (aba Golpes) ou as 25 naturezas (aba Dados).
const USE_TM := "tm"
const USE_MINT := "mint"
## Naturezas neutras na diagonal do quadro 5 × 5 (o atributo "subiria e desceria"), como o quadro dos jogos.
const NEUTRAL_AT := {"hardy": "pa", "docile": "df", "serious": "spd", "bashful": "sa", "quirky": "sd"}
const NAT_STATS: Array[String] = ["pa", "df", "spd", "sa", "sd"]
const NAT_SHORT := {"pa": "ATQ", "df": "DEF", "spd": "VEL", "sa": "AT.E", "sd": "DF.E"}
var _use_pop: PanelContainer
var _use_kind := "" ## "" fechado, USE_TM ou USE_MINT
var _use_title: Label
var _use_note: Label
var _use_info: Label
var _use_body: Control ## conteúdo refeito a cada abertura (≤ 25 botões, num evento de menu)
var use_keys: Dictionary = {} ## "tm:<golpe>" ou "nat:<id>" -> Button (checks)
var _btn_use: Button ## botão "[X] Ensinar MT" / "[X] Usar Menta" da ficha aberta
var _use_msg := "" ## resultado do último uso (fica até trocar de Pokémon)
var _use_msg_dex := -1


func _ready() -> void:
	_bold = load("res://assets/fonts/Silkscreen-Bold.ttf")
	mouse_filter = Control.MOUSE_FILTER_STOP
	_fit()
	_load()
	_build()
	refresh()


func _fit() -> void:
	var parent := get_parent() as Control
	if parent == null:
		return
	position = Vector2.ZERO
	size = Vector2(maxf(400.0, parent.size.x), parent.size.y)


func refresh() -> void:
	_fit()
	_fill_list()
	_fill_detail()


func _load() -> void:
	var dex: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pokedex.json"))
	_roster = dex if dex is Array else []
	for entry in _roster:
		if entry is Dictionary:
			_by_dex[int(entry.get("dex", 0))] = entry
	var evo: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/evo.json"))
	_evo = evo if evo is Dictionary else {}
	var moves: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/moves.json"))
	_moves = moves if moves is Dictionary else {}
	var starters: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/starters.json"))
	_starters = starters if starters is Dictionary else {}
	var colors: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/type_color.json"))
	_colors = colors if colors is Dictionary else {}
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	_meta = meta if meta is Dictionary else {}
	_load_index()


## Converte a Pokédex para os arrays tipados dos filtros (uma vez).
func _load_index() -> void:
	for entry in _roster:
		if not (entry is Dictionary):
			continue
		var info: Dictionary = entry
		var dex := int(info.get("dex", 0))
		_r_dex.append(dex)
		_r_gen.append(int(info.get("gen", 0)))
		var mask := 0
		for typ in info.get("types", []):
			var k := TYPES.find(str(typ))
			if k >= 0:
				mask |= 1 << k
		_r_types.append(mask)
		var evo: Dictionary = _evo.get(str(dex), {})
		_r_root.append(1 if int(evo.get("root", dex)) == dex else 0)
		_r_fold.append(fold(str(info.get("name", ""))))
	# Posição alfabética de cada um (desempate pelo nº).
	var order: Array[int] = []
	for i in _r_dex.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return _r_fold[a] < _r_fold[b] or (_r_fold[a] == _r_fold[b] and _r_dex[a] < _r_dex[b]))
	_r_rank.resize(_r_dex.size())
	for pos in order.size():
		_r_rank[order[pos]] = pos
	var top := 0
	for dex in _r_dex:
		top = maxi(top, dex)
	_have.resize(top + 1)
	_got_at.resize(top + 1)


## Minúsculas e sem acento (web menu.js:392 `fold`).
static func fold(text: String) -> String:
	var out := text.to_lower()
	const FROM := "áàâãäéèêëíìîïóòôõöúùûüçñ"
	const TO := "aaaaaeeeeiiiiooooouuuucn"
	for k in FROM.length():
		out = out.replace(FROM[k], TO[k])
	return out


## Aparelho aberto em duas metades (plano pokedex-dispositivo, T1): à esquerda a lente, as luzes e a
## tela do Pokémon; à direita a busca, a lista, o teclado de gerações e os botões. O corpo é desenhado
## pelo DexBody atrás de cada metade; as peças são as mesmas de antes.
func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.02, 0.04, 0.55)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_device = HBoxContainer.new()
	_device.add_theme_constant_override("separation", 0)
	add_child(_device)
	# Metade esquerda.
	var left := Control.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.15
	_device.add_child(left)
	_left_body = DexBody.new()
	_left_body.side = 0
	_left_body.set_anchors_preset(PRESET_FULL_RECT)
	left.add_child(_left_body)
	var lpad := _pad(28, DexBody.HEAD + 18, 30, 56)
	left.add_child(lpad)
	var lcol := VBoxContainer.new()
	lcol.add_theme_constant_override("separation", 14)
	lpad.add_child(lcol)
	# Tela principal: o Pokémon grande (T2).
	_screen = _lcd_panel("TelaPrincipal")
	_screen_glass = _glass[_glass.size() - 1]
	_screen.custom_minimum_size = Vector2(0, 258)
	lcol.add_child(_screen)
	_left_body.watch(_screen)
	var hero := Control.new()
	hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.add_child(hero)
	_screen.move_child(hero, 1)
	_hero_no = _lcd_label("", 13, LCD_INK)
	_hero_no.position = Vector2(12, 8)
	hero.add_child(_hero_no)
	_hero_type = _lcd_label("", 13, LCD_INK)
	_hero_type.set_anchors_preset(PRESET_TOP_RIGHT)
	_hero_type.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hero_type.position = Vector2(-212, 8)
	_hero_type.size = Vector2(200, 20)
	hero.add_child(_hero_type)
	# Sprite em escala inteira (HERO_SCALE), centrado entre o cabeçalho e o nome.
	var stage := CenterContainer.new()
	stage.set_anchors_preset(PRESET_FULL_RECT)
	stage.offset_top = 24
	stage.offset_bottom = -52
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hero.add_child(stage)
	_hero_sprite = TextureRect.new()
	_hero_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hero_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_sprite.stretch_mode = TextureRect.STRETCH_SCALE
	_hero_sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(_hero_sprite)
	# Atalho para a aba Visual (troca de aparência), à vista em todas as abas de quem tem o que escolher.
	_look_btn = Button.new()
	_look_btn.name = "Aparencia"
	_look_btn.position = Vector2(10, 30)
	_look_btn.focus_mode = Control.FOCUS_NONE
	_look_btn.icon = UiIcons.stat_icon("outfit")
	_look_btn.text = "APARÊNCIA [V]"
	_look_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_look_btn.add_theme_font_override("font", _bold)
	_look_btn.add_theme_font_size_override("font_size", 10)
	_look_btn.add_theme_constant_override("h_separation", 6)
	var lcd_key := _flat(LCD_BG, LCD_INK, 2, 0)
	lcd_key.content_margin_left = 6
	lcd_key.content_margin_right = 8
	lcd_key.content_margin_top = 3
	lcd_key.content_margin_bottom = 3
	var lcd_lit := lcd_key.duplicate() as StyleBoxFlat
	lcd_lit.bg_color = Color(LCD_INK, 0.22)
	for state in ["normal", "focus"]:
		_look_btn.add_theme_stylebox_override(state, lcd_key)
	for state in ["hover", "pressed"]:
		_look_btn.add_theme_stylebox_override(state, lcd_lit)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_look_btn.add_theme_color_override(which, LCD_INK)
	_look_btn.pressed.connect(func() -> void: open_looks())
	_look_btn.visible = false
	hero.add_child(_look_btn)
	_hero_seen = _seen_tag(12)
	_hero_seen.position = Vector2(12, 30)
	_hero_seen.visible = false
	hero.add_child(_hero_seen)
	_hero_name = _lcd_label("", 22, Color("e9fff2"))
	_hero_name.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_hero_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_name.offset_top = -50
	_hero_name.offset_bottom = -22
	hero.add_child(_hero_name)
	# Trait(s) equipada(s) da linha (plano 2026-12-09-traits), embaixo do nome: à vista em todas as abas.
	_hero_trait = _lcd_label("", 10, LCD_DIM)
	_hero_trait.name = "TraitHeroi"
	_hero_trait.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_hero_trait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hero_trait.clip_text = true
	_hero_trait.offset_top = -22
	_hero_trait.offset_bottom = -6
	_hero_trait.offset_left = 12
	_hero_trait.offset_right = -12
	hero.add_child(_hero_trait)
	# Abas como teclas do aparelho, entre a tela principal e a de dados.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	lcol.add_child(tabs)
	for i in TABS.size():
		var key := Button.new()
		key.text = TABS[i]
		key.name = "Aba%s" % TABS[i]
		key.custom_minimum_size = Vector2(0, 28)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.focus_mode = Control.FOCUS_NONE
		key.add_theme_font_override("font", _bold)
		key.add_theme_font_size_override("font_size", 10)
		key.pressed.connect(_set_tab.bind(i))
		tabs.add_child(key)
		_tab_keys.append(key)
	var tab_hint := Label.new()
	tab_hint.text = "[Q] [E]"
	tab_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	tab_hint.add_theme_font_override("font", _bold)
	tab_hint.add_theme_font_size_override("font_size", 10)
	tab_hint.add_theme_color_override("font_color", Color("ffd9d9"))
	tabs.add_child(tab_hint)
	_paint_tab_keys()
	# Tela de dados: o conteúdo da aba.
	var data := _lcd_panel("TelaDados")
	data.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lcol.add_child(data)
	_left_body.watch(data)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	detail_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	data.add_child(detail_scroll)
	data.move_child(detail_scroll, 1)
	_body = VBoxContainer.new()
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 8)
	detail_scroll.add_child(_body)
	# Dobradiça.
	var hinge := ColorRect.new()
	hinge.color = DexBody.INK
	hinge.custom_minimum_size = Vector2(10, 0)
	_device.add_child(hinge)
	# Metade direita.
	var right := Control.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_device.add_child(right)
	_right_body = DexBody.new()
	_right_body.side = 1
	_right_body.set_anchors_preset(PRESET_FULL_RECT)
	right.add_child(_right_body)
	var rpad := _pad(30, 30, 30, 28)
	right.add_child(rpad)
	var rcol := VBoxContainer.new()
	rcol.add_theme_constant_override("separation", 12)
	rpad.add_child(rcol)
	var head := HBoxContainer.new()
	rcol.add_child(head)
	var title := Label.new()
	title.text = "Pokédex"
	title.add_theme_font_override("font", _bold)
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color("ffe9e9"))
	title.add_theme_color_override("font_outline_color", DexBody.INK)
	title.add_theme_constant_override("outline_size", 6)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	_count = Label.new()
	_count.add_theme_font_override("font", _bold)
	_count.add_theme_font_size_override("font_size", 11)
	_count.add_theme_color_override("font_color", Color("ffd9d9"))
	_count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_count)
	_search = LineEdit.new()
	_search.placeholder_text = "> buscar nome ou número"
	_search.custom_minimum_size = Vector2(0, 32)
	_search.add_theme_font_override("font", _bold)
	_search.add_theme_font_size_override("font_size", 12)
	_search.add_theme_color_override("font_color", LCD_INK)
	_search.add_theme_color_override("font_placeholder_color", LCD_DIM)
	_search.add_theme_color_override("caret_color", LCD_INK)
	for state in ["normal", "focus", "read_only"]:
		_search.add_theme_stylebox_override(state, _lcd_box(6))
	_search.text_changed.connect(func(_t: String) -> void: _apply_filters())
	# Esc na busca fecha a Pokédex direto (o campo de texto comia a tecla e era preciso apertar duas
	# vezes; visto no T5).
	_search.gui_input.connect(func(e: InputEvent) -> void:
		if e.is_action_pressed("ui_cancel"):
			_search.release_focus()
			get_viewport().set_input_as_handled()
			closed.emit())
	rcol.add_child(_search)
	_right_body.watch(_search)
	_build_filter_bar(rcol)
	# Lista virtual (T2): POOL linhas reaproveitadas, posicionadas pela rolagem. O ↑↓ é nosso (a
	# lista não segue o foco), então escolher nunca rola a lista sozinha.
	var list_bg := _lcd_panel("TelaLista")
	list_bg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rcol.add_child(list_bg)
	_right_body.watch(list_bg)
	_list_scroll = ScrollContainer.new()
	_list_scroll.follow_focus = false
	_list_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	list_bg.add_child(_list_scroll)
	list_bg.move_child(_list_scroll, 1)
	_list = Control.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.mouse_filter = Control.MOUSE_FILTER_PASS
	_list_scroll.add_child(_list)
	_list_scroll.get_v_scroll_bar().value_changed.connect(func(_v: float) -> void: _layout_rows())
	_list.resized.connect(_layout_rows)
	for k in POOL:
		_pool.append(_make_row())
	_empty = _lcd_label("Nenhum com estes filtros.\nLimpar (ou [Del]) zera tudo.", 12, LCD_DIM)
	_empty.name = "Vazio"
	_empty.position = Vector2(10, 8)
	_list.add_child(_empty)
	_build_type_pop(list_bg)
	_build_use_pop(list_bg)
	# Teclado de gerações: 10 teclas azuis em duas fileiras.
	var keys := GridContainer.new()
	keys.columns = 5
	keys.add_theme_constant_override("h_separation", 6)
	keys.add_theme_constant_override("v_separation", 6)
	rcol.add_child(keys)
	for i in GENS.size() + 1:
		var key := Button.new()
		key.text = "Todos" if i == 0 else GENS[i - 1]
		key.custom_minimum_size = Vector2(0, 30)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.add_theme_font_override("font", _bold)
		key.add_theme_font_size_override("font_size", 10)
		key.pressed.connect(_set_gen.bind(i))
		keys.add_child(key)
		_tab_buttons.append(key)
	_paint_tabs()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	rcol.add_child(row)
	_pick = Button.new()
	_pick.custom_minimum_size = Vector2(0, 40)
	_pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gold(_pick)
	_pick.pressed.connect(_choose)
	row.add_child(_pick)
	var back := Button.new()
	back.text = "Voltar"
	back.custom_minimum_size = Vector2(110, 40)
	_ghost(back)
	back.pressed.connect(func() -> void: closed.emit())
	row.add_child(back)
	resized.connect(_place_device)
	_place_device()
	visibility_changed.connect(_on_shown)


## Faixa de filtros entre a busca e a lista: o LED âmbar (aceso com algo para limpar) e teclas pequenas de LCD.
## Situação [S] alterna Todos/Tenho/Faltam; Tipo [T] abre o seletor; ✦ só brilhantes; 1ª forma esconde as evoluídas;
## Maestria [M] cicla com/sem maestria; a ordem cicla Nº/A-Z/Novos; Limpar [Del] zera tudo. Todas recebem foco (Tab)
## e respondem a Enter/A.
func _build_filter_bar(parent: Control) -> void:
	_filter_bar = HBoxContainer.new()
	_filter_bar.name = "Filtros"
	_filter_bar.add_theme_constant_override("separation", 3) ## 4 → 3 com a tecla da Maestria (cabe em 1280×720)
	parent.add_child(_filter_bar)
	_led_off = _flat(Color("3b2608"), DexBody.INK, 1, 2)
	_led_on = _flat(FILTER_INK, Color("fff1c4"), 1, 2)
	_led_on.shadow_color = Color(FILTER_INK, 0.55)
	_led_on.shadow_size = 5
	_led = Panel.new()
	_led.name = "LedFiltro"
	_led.custom_minimum_size = Vector2(10, 10)
	_led.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_led.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_led.add_theme_stylebox_override("panel", _led_off)
	var led_box := MarginContainer.new()
	led_box.add_theme_constant_override("margin_left", 2)
	led_box.add_theme_constant_override("margin_right", 2)
	led_box.add_child(_led)
	_filter_bar.add_child(led_box)
	_key_status = _filter_key("Situação", "Situação [S]: todos, os que você tem ou os que faltam", _cycle_status)
	_key_type = _filter_key("Tipo", "Tipo [T]: só quem você conhece desse tipo", _open_type_pop)
	_key_shiny = _filter_key("Brilhante", "Só os que você tem em versão brilhante", _toggle_shiny_filter)
	_key_shiny.icon = UiIcons.stat_icon("shiny_star")
	_key_shiny.expand_icon = true
	_key_shiny.add_theme_constant_override("icon_max_width", 14)
	# Maestria [M]: uma tecla que cicla, como a Situação (o web tem dois botões no mesmo campo, menu.js:349-350).
	_key_mastery = _filter_key("Maestria", "Maestria [M]: os seus com maestria (a 1ª medalha do tipo principal) ou os seus ainda sem", _cycle_mastery)
	_key_roots = _filter_key("PrimeiraForma", "Esconder formas evoluídas: só a 1ª forma de cada linha", _toggle_roots)
	_key_roots.text = "1ª FORMA"
	_key_sort = _filter_key("Ordem", "Ordem: Nº, nome ou recém-conseguidos", _cycle_sort)
	_key_clear = _filter_key("Limpar", "Limpar [Del]: zera filtros, ordem e busca", clear_filters)
	_key_clear.text = "LIMPAR"
	# Proporções = largura do texto mais longo de cada tecla (Silkscreen 9 px) + margens, para nenhuma cortar em 1280×720
	# (a do Tipo com um tipo escolhido já cortava nomes longos antes da Maestria).
	_key_status.size_flags_stretch_ratio = 1.02
	_key_type.size_flags_stretch_ratio = 0.72
	_key_shiny.size_flags_stretch_ratio = 0.4
	_key_mastery.size_flags_stretch_ratio = 1.54
	_key_roots.size_flags_stretch_ratio = 1.28
	_key_sort.size_flags_stretch_ratio = 1.52
	_key_clear.size_flags_stretch_ratio = 1.02
	_right_body.watch(_filter_bar)


func _filter_key(name_: String, tip: String, fn: Callable) -> Button:
	var b := Button.new()
	b.name = "Filtro" + name_
	b.tooltip_text = tip
	b.custom_minimum_size = Vector2(0, 24)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", _bold)
	b.add_theme_font_size_override("font_size", 9)
	b.add_theme_constant_override("h_separation", 4)
	b.pressed.connect(fn)
	_filter_bar.add_child(b)
	return b


## Tecla de filtro: apagada (LCD escuro, texto verde) ou ligada (âmbar, como o LED).
func _paint_filter_key(b: Button, on: bool) -> void:
	var ink := FILTER_INK if on else LCD_INK
	var box := _flat(Color(FILTER_INK, 0.16) if on else LCD_BG, ink if on else LCD_DIM, 2, 0)
	box.content_margin_left = 3
	box.content_margin_right = 3
	var hover := box.duplicate() as StyleBoxFlat
	hover.bg_color = Color(ink, 0.28)
	var ring := box.duplicate() as StyleBoxFlat
	ring.border_color = Color.WHITE
	var off := box.duplicate() as StyleBoxFlat
	off.border_color = Color(LCD_DIM, 0.45)
	b.add_theme_stylebox_override("normal", box)
	b.add_theme_stylebox_override("pressed", hover)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("focus", ring)
	b.add_theme_stylebox_override("disabled", off)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, ink)
	b.add_theme_color_override("font_disabled_color", Color(LCD_DIM, 0.6))
	b.add_theme_color_override("icon_normal_color", Color.WHITE if on else Color(1, 1, 1, 0.55))


## Textos e cores da faixa conforme o estado; o LED acende com algo para limpar.
func _paint_filters() -> void:
	if _filter_bar == null:
		return
	_key_status.text = STATUS_TEXT[_f_status]
	_paint_filter_key(_key_status, _f_status != STATUS_ALL)
	_key_type.text = _type_name(TYPES[_f_type]).to_upper() if _f_type >= 0 else "TIPO"
	_key_type.icon = UiIcons.type_tag(TYPES[_f_type]) if _f_type >= 0 else null
	_paint_filter_key(_key_type, _f_type >= 0)
	_paint_filter_key(_key_shiny, _f_shiny)
	_paint_filter_key(_key_roots, _f_roots)
	_key_mastery.text = MASTERY_TEXT[_f_mastery]
	_paint_filter_key(_key_mastery, _f_mastery != MASTERY_ALL)
	_key_sort.text = SORT_TEXT[_f_sort]
	_paint_filter_key(_key_sort, _f_sort != SORT_NUM)
	var busy := filters_busy()
	_key_clear.disabled = not busy
	_paint_filter_key(_key_clear, false)
	_led.add_theme_stylebox_override("panel", _led_on if busy else _led_off)


## Seletor de tipo: cobre a tela da lista (fica sob o vidro do LCD) com "Todos" e os 18 tipos em ícone, nome e quantos
## a lista mostraria com ele. Montado uma vez; abrir só repinta.
func _build_type_pop(screen: PanelContainer) -> void:
	_type_pop = PanelContainer.new()
	_type_pop.name = "SeletorTipo"
	var bg := _flat(Color(LCD_BG, 0.97), FILTER_INK, 2, 0)
	bg.set_content_margin_all(10)
	_type_pop.add_theme_stylebox_override("panel", bg)
	_type_pop.visible = false
	screen.add_child(_type_pop)
	screen.move_child(_type_pop, screen.get_child_count() - 2)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_type_pop.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _lcd_label("FILTRAR POR TIPO", 11, FILTER_INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	head.add_child(_lcd_label("[ESC] FECHA", 9, LCD_DIM))
	var note := _lcd_label("Conta quem você tem ou viu, nos filtros de agora.", 9, LCD_DIM)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(note)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for k in TYPES.size() + 1:
		var b := Button.new()
		b.name = "Tipo_" + ("todos" if k == 0 else TYPES[k - 1])
		b.custom_minimum_size = Vector2(0, 28)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.add_theme_font_override("font", _bold)
		b.add_theme_font_size_override("font_size", 9)
		b.add_theme_constant_override("h_separation", 6)
		if k > 0:
			b.icon = _big_tag(TYPES[k - 1])
		b.pressed.connect(_set_type.bind(k - 1))
		grid.add_child(b)
		_type_keys.append(b)


## Plaquinha do tipo em 24 px (o dobro, sem borrar).
func _big_tag(typ: String) -> Texture2D:
	var img := UiIcons.type_tag(typ).get_image()
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(img)


## Abre o seletor de tipo sobre a lista, com a contagem de cada tipo e o foco no tipo atual.
func _open_type_pop() -> void:
	_close_use_pop()
	var counts := PackedInt32Array()
	counts.resize(TYPES.size())
	var query := _query()
	var num := _query_number(query)
	var all_n := 0
	for i in _r_dex.size():
		if not _in_scope(i, query, num) or not _passes_filters(i, false):
			continue
		all_n += 1
		if _have[_r_dex[i]] & KNOW_BIT == 0:
			continue
		for k in TYPES.size():
			if _r_types[i] & (1 << k) != 0:
				counts[k] += 1
	for k in _type_keys.size():
		var b := _type_keys[k]
		var n := all_n if k == 0 else counts[k - 1]
		b.text = "%s  %d" % ["TODOS" if k == 0 else _type_name(TYPES[k - 1]).to_upper(), n]
		# Sem ninguém desse tipo nos filtros de agora: a tecla apaga (a não ser a do tipo escolhido, para poder sair dele).
		b.disabled = n == 0 and k - 1 != _f_type
		_paint_filter_key(b, k - 1 == _f_type and k > 0)
	_list_scroll.visible = false
	_type_pop.visible = true
	_type_keys[_f_type + 1].grab_focus.call_deferred()


## Fecha o seletor; `refocus` devolve o foco à tecla Tipo (Esc).
func _close_type_pop(refocus := false) -> void:
	if _type_pop == null or not _type_pop.visible:
		return
	_type_pop.visible = false
	_list_scroll.visible = true
	if refocus:
		_key_type.grab_focus.call_deferred()


# ---------------------------------------------------------------- Ensinar MT e Menta pela ficha

## Seletor de MT/Menta: cobre a tela da lista como o seletor de tipo (fica sob o vidro do LCD). Montado uma vez; o
## conteúdo (as MTs ou o quadro de naturezas) é refeito ao abrir.
func _build_use_pop(screen: PanelContainer) -> void:
	_use_pop = PanelContainer.new()
	_use_pop.name = "SeletorUso"
	var bg := _flat(Color(LCD_BG, 0.97), LCD_INK, 2, 0)
	bg.set_content_margin_all(10)
	_use_pop.add_theme_stylebox_override("panel", bg)
	_use_pop.visible = false
	screen.add_child(_use_pop)
	screen.move_child(_use_pop, screen.get_child_count() - 2)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	_use_pop.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	_use_title = _lcd_label("", 11, Color("e9fff2"))
	_use_title.name = "TituloUso"
	_use_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_use_title.clip_text = true
	head.add_child(_use_title)
	head.add_child(_lcd_label("[ESC] FECHA", 9, LCD_DIM))
	_use_note = _lcd_label("", 9, LCD_DIM)
	_use_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_use_note)
	_use_body = VBoxContainer.new()
	_use_body.name = "ConteudoUso"
	col.add_child(_use_body)
	_use_info = _lcd_label("", 10, SEEN_INK)
	_use_info.name = "InfoUso"
	_use_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_use_info)


func _save_data() -> Dictionary:
	var save := get_node_or_null("/root/SaveGame")
	return save.call("data") if save else {}


## MTs da Mochila que `dex` aprende agora (as mesmas regras da Mochila da loja: KecleonShop.can_learn).
func _tms_for(dex: int) -> Array[String]:
	var save := _save_data()
	var out: Array[String] = []
	for id in KecleonShop.bag_tms(save):
		if KecleonShop.can_learn(save, dex, id):
			out.append(id)
	return out


## Botão "[X] Menta ×n" da linha da natureza (aba Dados); apagado sem Menta na Mochila.
func _mint_button() -> Button:
	var n := KecleonShop.count(_save_data(), "mint")
	_btn_use = _lcd_button("[X] Menta ×%d" % n if n > 0 else "Sem Menta", func() -> void: open_use_pop())
	_btn_use.name = "BotaoMenta"
	_btn_use.tooltip_text = "Troca a natureza da linha (gasta 1 Menta)." if n > 0 else "Compre Menta na Loja Kecleon (%s)." % UiStyle.thousands(KecleonShop.item_price("mint"))
	_btn_use.size_flags_horizontal = Control.SIZE_SHRINK_END
	_btn_use.custom_minimum_size = Vector2(118, 24)
	_btn_use.disabled = n <= 0
	return _btn_use


## Linha da aba Golpes com o botão "[X] Ensinar MT" (controle: X) e quantas MTs da Mochila ele aprende. O resultado do
## último uso aparece embaixo até trocar de Pokémon.
func _tm_row() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "UsoMochila"
	box.add_theme_constant_override("separation", 3)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	var n := _tms_for(_sel).size()
	_btn_use = _lcd_button("[X] Ensinar MT", func() -> void: open_use_pop())
	_btn_use.name = "BotaoEnsinarMT"
	_btn_use.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_btn_use.custom_minimum_size = Vector2(150, 26)
	_btn_use.disabled = n <= 0
	row.add_child(_btn_use)
	var hint := ("%d MT%s da Mochila que ele aprende." % [n, "s" if n != 1 else ""]) if n > 0 else "Nenhuma MT da Mochila serve a ele (Loja Kecleon)."
	var l := _lcd_label(hint, 10, LCD_INK if n > 0 else LCD_DIM)
	l.name = "DicaUso"
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_wrap(l))
	if _use_msg != "":
		var msg := _wrap(_lcd_label(_use_msg, 10, SEEN_INK))
		msg.name = "ResultadoUso"
		box.add_child(msg)
	return box


## Abre o seletor da aba (Golpes: MTs; Dados: Menta) para o Pokémon da ficha, se ele é seu e há o que usar.
func open_use_pop() -> bool:
	var cfg := get_node_or_null("/root/RunConfig")
	if _tab > 1 or cfg == null or not bool(cfg.call("owns", _sel)):
		return false
	var kind := USE_TM if _tab == 1 else USE_MINT
	if (kind == USE_TM and _tms_for(_sel).is_empty()) or (kind == USE_MINT and KecleonShop.count(_save_data(), "mint") <= 0):
		Sfx.ui(Sfx.ERROR)
		return false
	_close_type_pop()
	_use_kind = kind
	_fill_use_pop()
	_list_scroll.visible = false
	_use_pop.visible = true
	Sfx.ui(Sfx.SELECT)
	_focus_use.call_deferred()
	return true


func _close_use_pop(refocus := false) -> void:
	if _use_kind == "" or _use_pop == null:
		return
	_use_kind = ""
	_use_pop.visible = false
	_list_scroll.visible = true
	use_keys.clear()
	if refocus:
		focus_default()


func _focus_use() -> void:
	for b: Button in use_keys.values():
		if not b.disabled and b.is_visible_in_tree():
			b.grab_focus()
			return


func _fill_use_pop() -> void:
	for c in _use_body.get_children():
		_use_body.remove_child(c)
		c.queue_free()
	use_keys.clear()
	_use_info.text = ""
	var name := _mon_name(_sel).to_upper()
	if _use_kind == USE_TM:
		_use_title.text = "ENSINAR MT A %s" % name
		_use_note.text = "Gasta 1 MT da Mochila. O golpe vale para a linha evolutiva para sempre e passa a sair nas cartas de nível."
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		_use_body.add_child(grid)
		var save := _save_data()
		for id in _tms_for(_sel):
			var m: Dictionary = _moves.get(id, {})
			var b := _pop_key("%s  ×%d" % [str(m.get("name", id)).to_upper(), KecleonShop.tm_count(save, id)])
			b.name = "MT_" + id
			b.icon = UiIcons.emblem(str(m.get("type", "normal")), str(m.get("kind", "")))
			b.add_theme_constant_override("icon_max_width", 18)
			b.custom_minimum_size = Vector2(0, 30)
			var info := "%s · %s · %s" % [str(m.get("name", id)), MoveText.type_name(str(m.get("type", ""))), MoveText.kind_name(str(m.get("kind", "")))]
			b.focus_entered.connect(func() -> void: _use_info.text = info)
			b.pressed.connect(_use_tm.bind(id))
			grid.add_child(b)
			use_keys["tm:" + id] = b
		return
	# Menta: quadro 5 × 5 como o dos jogos (linha = o atributo que sobe, coluna = o que desce; a diagonal, as neutras).
	var cur := Natures.of_save(_save_data(), _sel)
	_use_title.text = "MENTA: NATUREZA NOVA DE %s" % name
	_use_note.text = "Gasta 1 Menta (×%d). Linha: o atributo que sobe 10%%; coluna: o que desce. A diagonal não muda nada. Vale para a linha evolutiva." % KecleonShop.count(_save_data(), "mint")
	var at := {}
	for i in Natures.count():
		var n: Dictionary = Natures._list[i]
		var id := str(n["id"])
		var up := str(n.get("up", ""))
		var key := "%s|%s" % [up, str(n.get("down", ""))] if up != "" else "%s|%s" % [NEUTRAL_AT.get(id, ""), NEUTRAL_AT.get(id, "")]
		at[key] = id
	var grid := GridContainer.new()
	grid.name = "QuadroNaturezas"
	grid.columns = NAT_STATS.size() + 1
	grid.add_theme_constant_override("h_separation", 3)
	grid.add_theme_constant_override("v_separation", 4)
	_use_body.add_child(grid)
	var corner := _lcd_label("+ \\ −", 9, LCD_DIM)
	corner.custom_minimum_size = Vector2(34, 0)
	grid.add_child(corner)
	for down in NAT_STATS:
		var h := _lcd_label("−" + str(NAT_SHORT[down]), 9, NAT_DOWN)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(h)
	for up in NAT_STATS:
		var rh := _lcd_label("+" + str(NAT_SHORT[up]), 9, NAT_UP)
		rh.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		grid.add_child(rh)
		for down in NAT_STATS:
			var id := str(at.get("%s|%s" % [up, down], ""))
			var b := _pop_key(str(Natures.info(id).get("name", id)).to_upper() if id != "" else "")
			b.name = "Nat_" + id
			b.custom_minimum_size = Vector2(0, 28)
			b.add_theme_font_size_override("font_size", 8) ## o tamanho de desenho da Silkscreen: "IMPASSÍVEL" cabe na célula
			b.alignment = HORIZONTAL_ALIGNMENT_CENTER
			var neutral := up == down
			if id == cur:
				b.disabled = true
				_paint_filter_key(b, true)
				b.add_theme_color_override("font_disabled_color", FILTER_INK)
			elif neutral:
				b.add_theme_color_override("font_color", LCD_DIM)
			# Margem de 2 px (as teclas de filtro têm 3): o nome mais longo cabe na célula em 1280×720.
			for state in ["normal", "pressed", "hover", "focus", "disabled"]:
				var box := (b.get_theme_stylebox(state) as StyleBoxFlat).duplicate() as StyleBoxFlat
				box.content_margin_left = 2
				box.content_margin_right = 2
				b.add_theme_stylebox_override(state, box)
			var info := "%s%s: %s" % [str(Natures.info(id).get("name", id)), " (a de agora)" if id == cur else "", Natures.effect_text(id)]
			b.focus_entered.connect(func() -> void: _use_info.text = info)
			b.mouse_entered.connect(func() -> void: _use_info.text = info)
			b.pressed.connect(_use_mint.bind(id))
			grid.add_child(b)
			use_keys["nat:" + id] = b
	_use_info.text = "Agora: %s: %s" % [str(Natures.info(cur).get("name", cur)), Natures.effect_text(cur)]


## Tecla do seletor no estilo das teclas de filtro (LCD).
func _pop_key(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = true
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", _bold)
	b.add_theme_font_size_override("font_size", 9)
	b.add_theme_constant_override("h_separation", 6)
	_paint_filter_key(b, false)
	return b


func _use_tm(id: String) -> void:
	var save := _save_data()
	if not KecleonShop.teach(save, _sel, id):
		Sfx.ui(Sfx.ERROR)
		return
	_mega_saved()
	Sfx.ui(Sfx.CONFIRM)
	_use_msg = "%s aprendeu %s! Já sai nas cartas de nível." % [_mon_name(_sel), str((_moves.get(id, {}) as Dictionary).get("name", id))]
	_use_msg_dex = _sel
	_close_use_pop()
	_fill_detail()
	focus_default()


func _use_mint(nature: String) -> void:
	if not KecleonShop.use_mint(_save_data(), _sel, nature):
		Sfx.ui(Sfx.ERROR)
		return
	_mega_saved()
	Sfx.ui(Sfx.CONFIRM)
	_use_msg = "%s agora é %s." % [_mon_name(_sel), str(Natures.info(nature).get("name", nature))]
	_use_msg_dex = _sel
	_close_use_pop()
	_fill_detail()
	focus_default()


# ---------------------------------------------------------------- aba Maestria

## Aba Maestria (web menu.js masteryLine/masteryRow): uma linha por tipo da linha evolutiva (principal; secundário com
## o peso menor), cada uma com o nível do tipo, a barra dos derrotados com as 3 divisórias (uma por medalha), as
## medalhas e os bônus temáticos do tipo (níveis 10, 20 e 30). Só de quem o jogador tem.
func _tab_mastery(own: bool) -> void:
	if not own:
		_body.add_child(_lcd_head("Maestria"))
		_body.add_child(_wrap(_lcd_label("A maestria aparece nos Pokémon que você tem.", 12, LCD_DIM)))
		return
	var root := Mastery.root_of(_sel)
	var head := _lcd_head("Maestria da linha de %s · %s derrotados" % [_mon_name(root), UiStyle.thousands(Mastery.kills_of(_sel))])
	head.name = "TituloMaestria"
	_body.add_child(head)
	for sec in [false, true]:
		var m := Mastery.marks(_sel, sec)
		if not m.is_empty():
			_body.add_child(_mastery_row(m, sec))
	var mul := "%d×, %d× e %d×" % [Mastery.medal_mul(false, 0), Mastery.medal_mul(false, 1), Mastery.medal_mul(false, 2)]
	var mul2 := "%d×, %d× e %d×" % [Mastery.medal_mul(true, 0), Mastery.medal_mul(true, 1), Mastery.medal_mul(true, 2)]
	var legend := _wrap(_lcd_label("Cada divisória é uma medalha: +1 nível na maestria do tipo. As medalhas pedem %s os derrotados do nível do tipo; no tipo secundário, %s." % [mul, mul2], 9, LCD_DIM))
	legend.name = "LegendaMaestria"
	_body.add_child(legend)


func _mastery_row(m: Dictionary, sec: bool) -> VBoxContainer:
	var typ := str(m["type"])
	var tint := UiIcons.type_color(typ)
	var marks: Array = m["marks"]
	var count := int(m["count"])
	var lv := int(m["lv"])
	var kills := Mastery.kills_of(_sel)
	var box := VBoxContainer.new()
	box.name = "MaestriaSecundario" if sec else "MaestriaPrincipal"
	box.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	box.add_child(top)
	var tag := TextureRect.new()
	tag.texture = _big_tag(typ)
	tag.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tag.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(tag)
	var name := _lcd_label(_type_name(typ).to_upper(), 12, tint.lightened(0.35))
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(name)
	var pct := roundi(Mastery.w_theme_sec * 100.0)
	var role := _lcd_label("TIPO SECUNDÁRIO · BÔNUS A %d%%" % pct if sec else "TIPO PRINCIPAL", 9, LCD_DIM)
	role.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	role.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(role)
	var lvl := _lcd_label("Nv. %d / %d" % [lv, Mastery.max_level], 11, Color("e9fff2"))
	lvl.name = "NivelMaestria"
	lvl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(lvl)
	var medals := MasteryKit.medals(count, 0, tint, Mastery.max_medals)
	medals.name = "Medalhas"
	top.add_child(medals)
	# Barra: derrotados da linha sobre o limiar da 3ª medalha, com as divisórias das duas primeiras.
	var last := maxi(1, int(marks[marks.size() - 1]))
	var bar := Control.new()
	bar.name = "BarraMaestria"
	bar.custom_minimum_size = Vector2(0, 12)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_meta("frac", clampf(float(kills) / float(last), 0.0, 1.0))
	var ticks := PackedFloat32Array()
	for i in marks.size() - 1:
		ticks.append(float(marks[i]) / float(last))
	bar.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, bar.size)
		bar.draw_rect(r, MasteryKit.DIM)
		var f := float(bar.get_meta("frac"))
		if f > 0.0:
			bar.draw_rect(Rect2(1, 1, maxf(1.0, (r.size.x - 2.0) * f), r.size.y - 2.0), tint)
			bar.draw_rect(Rect2(1, 1, maxf(1.0, (r.size.x - 2.0) * f), 2.0), tint.lightened(0.4))
		for k in ticks.size():
			var x := roundf(1.0 + (r.size.x - 2.0) * ticks[k]) - 1.0
			bar.draw_rect(Rect2(x, -2, 2, r.size.y + 4), UiStyle.GOLD if k < count else Color("e9fff2"))
		bar.draw_rect(r, MasteryKit.DIM_EDGE, false, 1.0))
	box.add_child(bar)
	var foot := _lcd_label("", 10, LCD_INK)
	foot.name = "ProximaMedalha"
	if count >= Mastery.max_medals:
		foot.text = "Maestria máxima"
		foot.add_theme_color_override("font_color", SEEN_INK)
	else:
		foot.text = "Próxima medalha: %s" % MasteryKit.count_text(kills, int(marks[count]))
	box.add_child(foot)
	# Bônus temáticos do tipo (níveis 10, 20, 30): acesos os que o nível do tipo já deu.
	for n in range(1, Mastery.max_level + 1):
		if not Mastery.is_theme(n):
			continue
		var got := lv >= n
		var line := _wrap(_lcd_label("Nv. %d · %s%s" % [n, Mastery.perk_label(n, typ), " (a %d%%)" % pct if sec else ""], 10, tint.lightened(0.45) if got else LCD_DIM))
		line.name = "Tematico%d" % n
		line.set_meta("got", got)
		box.add_child(line)
	return box


## Tela de LCD: fundo com o shader (camada 0), o conteúdo entra depois, e o vidro por cima (camada
## 1, varredura e o "acender").
func _lcd_panel(name_: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = name_
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	var bg := ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = LCD
	mat.set_shader_parameter("layer", 0)
	bg.material = mat
	panel.add_child(bg)
	var glass := ColorRect.new()
	glass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var gm := ShaderMaterial.new()
	gm.shader = LCD
	gm.set_shader_parameter("layer", 1)
	glass.material = gm
	panel.add_child(glass)
	_glass.append(gm)
	return panel


## Selo "VISTO" (âmbar, caixa com borda): forma só vista, sem possuir.
func _seen_tag(size_: int) -> Label:
	var l := _lcd_label(SEEN_TAG, size_, LCD_BG)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_paint_seen_tag(l, false)
	return l


## Na linha escolhida (vídeo inverso) o selo vira contorno escuro sobre a barra clara.
func _paint_seen_tag(tag: Label, on: bool) -> void:
	var box := _flat(LCD_BG if on else SEEN_INK, LCD_BG if on else SEEN_INK, 1, 0)
	box.content_margin_left = 4
	box.content_margin_right = 4
	tag.add_theme_stylebox_override("normal", box)
	tag.add_theme_color_override("font_color", SEEN_INK if on else LCD_BG)


func _lcd_label(text: String, size_: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", _bold)
	l.add_theme_font_size_override("font_size", size_)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## O aparelho centrado, com no máximo 1240 × 690.
func _place_device() -> void:
	var w := minf(size.x - 32.0, 1240.0)
	var h := minf(size.y - 24.0, 690.0)
	_device.position = Vector2((size.x - w) * 0.5, (size.y - h) * 0.5)
	_device.size = Vector2(w, h)
	if _left_body:
		_left_body.queue_redraw()
		_right_body.queue_redraw()


func _pad(l: int, t: float, r: int, b: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.set_anchors_preset(PRESET_FULL_RECT)
	m.add_theme_constant_override("margin_left", l)
	m.add_theme_constant_override("margin_top", int(t))
	m.add_theme_constant_override("margin_right", r)
	m.add_theme_constant_override("margin_bottom", b)
	return m


## Fundo de tela de LCD (verde-escuro; o shader com varredura entra no T2).
func _lcd_box(pad: int) -> StyleBoxFlat:
	var box := _flat(LCD_BG, Color("071510"), 2, 0)
	box.content_margin_left = pad
	box.content_margin_right = pad
	box.content_margin_top = pad
	box.content_margin_bottom = pad
	return box


## A lista mostra o selecionado da geração nova (a rolagem antiga podia deixá-lo fora da vista); o foco que estava numa
## linha reaproveitada segue o selecionado (senão o anel ficaria na linha que agora mostra outro Pokémon).
func _set_gen(gen: int) -> void:
	_gen = gen
	_apply_filters()


## Teclas azuis do aparelho: a da geração ativa mais clara, com borda clara. Com texto na busca nenhuma fica acesa: a
## busca vale para todas as gerações (web menu.js:331).
func _paint_tabs() -> void:
	var searching := _query() != ""
	for i in _tab_buttons.size():
		var on := i == _gen and not searching
		var btn := _tab_buttons[i]
		var box := _flat(Color("4aa6ff") if on else Color("1b5fa8"), Color("e6f4ff") if on else Color("0c2f57"), 2, 0)
		var hover := _flat(Color("2f8fe8"), Color("0c2f57"), 2, 0)
		for state in ["normal", "pressed"]:
			btn.add_theme_stylebox_override(state, box)
		btn.add_theme_stylebox_override("hover", box if on else hover)
		var ring := box.duplicate() as StyleBoxFlat
		ring.border_color = Color.WHITE
		btn.add_theme_stylebox_override("focus", ring)
		var ink := Color.WHITE if on else Color("cfe6ff")
		for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(which, ink)


## Refiltra a lista (geração, busca e filtros), ordena e reposiciona as linhas; não cria nem destrói nós.
func _fill_list() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	_sync_have(cfg)
	var query := _query()
	var num := _query_number(query)
	_keys.clear()
	_scope_n = 0
	for i in _r_dex.size():
		if not _in_scope(i, query, num):
			continue
		_scope_n += 1
		if _passes_filters(i, true):
			_keys.append(_sort_key(i))
	_keys.sort()
	_rows_dex.resize(_keys.size())
	for k in _keys.size():
		_rows_dex[k] = int(_keys[k] & DEX_MASK)
	var owned: int = (cfg.get("owned") as Array).size() if cfg else 0
	if filtering():
		_count.text = "%d de %d" % [_rows_dex.size(), _scope_n]
	else:
		var seen_only := 0
		if cfg:
			for id: int in (cfg.get("seen") as Array):
				if not bool(cfg.call("owns", id)):
					seen_only += 1
		_count.text = "%d / %d" % [owned, _roster.size()]
		if seen_only > 0:
			_count.text += " · %d visto%s" % [seen_only, "s" if seen_only > 1 else ""]
	_empty.visible = _rows_dex.is_empty()
	# O escolhido sumiu da lista: vai para o parceiro, se ele ficou, ou para o primeiro (web menu.js:387). Lista vazia
	# mantém a ficha de quem estava escolhido.
	if not _rows_dex.is_empty() and not _rows_dex.has(_sel):
		var partner := int(cfg.dex) if cfg else -1
		_sel = partner if _rows_dex.has(partner) else _rows_dex[0]
	_list.custom_minimum_size = Vector2(0, _rows_dex.size() * ROW_H)
	_paint_filters()
	_layout_rows()


## Texto da busca, dobrado (minúsculas, sem acento e sem espaços nas pontas).
func _query() -> String:
	return fold(_search.text.strip_edges()) if _search else ""


## Busca só com dígitos (com ou sem "#") procura o nº exato (web menu.js:395); senão -1.
static func _query_number(query: String) -> int:
	var digits := query.trim_prefix("#")
	return int(digits) if digits != "" and digits.is_valid_int() and not digits.contains("-") and not digits.contains("+") else -1


## Coleção do jogador por nº: possui, conhece (possui ou viu), tem o brilhante, e quando o ganhou.
func _sync_have(cfg: Node) -> void:
	_have.fill(0)
	_got_at.fill(0)
	var top := _have.size()
	if cfg:
		for id: int in (cfg.get("owned") as Array):
			if id >= 0 and id < top:
				_have[id] = OWN_BIT | KNOW_BIT
		for id: int in (cfg.get("seen") as Array):
			if id >= 0 and id < top:
				_have[id] |= KNOW_BIT
	var save := get_node_or_null("/root/SaveGame")
	if save == null:
		return
	# Maestria (web menu.js:410-411): só de quem o jogador tem; a medalha é da linha (Mastery.root_of).
	if cfg:
		for id: int in (cfg.get("owned") as Array):
			if id >= 0 and id < top and Mastery.done(id):
				_have[id] |= MASTERY_BIT
	var data: Dictionary = save.call("data")
	var shiny: Variant = data.get("shiny")
	if shiny is Dictionary:
		for key: Variant in (shiny as Dictionary).keys():
			var id := int(str(key))
			if id >= 0 and id < top:
				_have[id] |= SHINY_BIT
	var owned: Variant = data.get("owned")
	if owned is Dictionary:
		for key: Variant in (owned as Dictionary).keys():
			var id := int(str(key))
			var entry: Variant = (owned as Dictionary)[key]
			if id >= 0 and id < top and entry is Dictionary:
				_got_at[id] = clampi(int((entry as Dictionary).get("at", 0)), 0, AT_CEIL - 1)


## Geração e busca: com texto, a busca vale para todas as gerações; nome só de quem o jogador conhece (quem não conhece
## aparece como "???"), nº exato de qualquer um (web menu.js:390-398).
func _in_scope(i: int, query: String, num: int) -> bool:
	if query == "":
		return _gen == 0 or _r_gen[i] == _gen
	if num >= 0:
		return _r_dex[i] == num
	return _have[_r_dex[i]] & KNOW_BIT != 0 and _r_fold[i].contains(query)


## Situação, brilhante, tipo e primeira forma (web menu.js:399-406). O tipo só casa com quem o jogador conhece: na
## Pokédex do port o tipo aparece para quem ele tem ou viu (o web usa só quem tem, porque lá não há "visto").
func _passes_filters(i: int, use_type: bool) -> bool:
	var have := _have[_r_dex[i]]
	var own := have & OWN_BIT != 0
	if _f_status == STATUS_OWN and not own:
		return false
	if _f_status == STATUS_MISS and own:
		return false
	if _f_shiny and (have & (OWN_BIT | SHINY_BIT)) != (OWN_BIT | SHINY_BIT):
		return false
	if use_type and _f_type >= 0 and (have & KNOW_BIT == 0 or _r_types[i] & (1 << _f_type) == 0):
		return false
	if _f_roots and _r_root[i] == 0:
		return false
	if _f_mastery == MASTERY_GOT and (have & (OWN_BIT | MASTERY_BIT)) != (OWN_BIT | MASTERY_BIT):
		return false
	if _f_mastery == MASTERY_MISS and (not own or have & MASTERY_BIT != 0):
		return false
	return true


## Chave de ordem com o nº nos bits de baixo (desempate pelo nº, como no web menu.js:408-413), ordenada nativamente.
## Nome: quem o jogador conhece primeiro, em ordem alfabética; os "???" depois, pelo nº.
## Recém-conseguidos: o mais novo primeiro; quem não tem (ou não tem data) depois, pelo nº.
func _sort_key(i: int) -> int:
	var dex := _r_dex[i]
	match _f_sort:
		SORT_NAME:
			var known := _have[dex] & KNOW_BIT != 0
			return ((0 if known else 1) << 40 | (_r_rank[i] if known else dex)) << DEX_BITS | dex
		SORT_NEW:
			var at := _got_at[dex] if _have[dex] & OWN_BIT != 0 else 0
			return (AT_CEIL - at) << DEX_BITS | dex
	return dex


## Há filtro mexendo na lista (a ordem não conta: não muda quantos aparecem).
func filtering() -> bool:
	return _query() != "" or _f_status != STATUS_ALL or _f_type >= 0 or _f_shiny or _f_roots or _f_mastery != MASTERY_ALL


## Algo para o "Limpar" zerar (filtros, ordem ou busca): acende o LED.
func filters_busy() -> bool:
	return filtering() or _f_sort != SORT_NUM


## Aplica uma mudança de geração ou de filtro: refiltra, mostra o selecionado e, se o foco estava numa linha
## reaproveitada, ele segue o selecionado.
func _apply_filters() -> void:
	_close_use_pop()
	_paint_tabs()
	refresh()
	var idx := _rows_dex.find(_sel)
	if idx >= 0:
		_ensure_visible(idx)
	var owner := get_viewport().gui_get_focus_owner()
	if owner is Button and _pool.has(owner as Button):
		focus_default()


func _cycle_status() -> void:
	_f_status = (_f_status + 1) % STATUS_TEXT.size()
	_apply_filters()


func _toggle_shiny_filter() -> void:
	_f_shiny = not _f_shiny
	_apply_filters()


func _toggle_roots() -> void:
	_f_roots = not _f_roots
	_apply_filters()


## Maestria: todos → com maestria → sem maestria → todos.
func _cycle_mastery() -> void:
	_f_mastery = (_f_mastery + 1) % MASTERY_TEXT.size()
	_apply_filters()


func _cycle_sort() -> void:
	_f_sort = (_f_sort + 1) % SORT_TEXT.size()
	_apply_filters()


func _set_type(k: int) -> void:
	_f_type = k
	_close_type_pop()
	_apply_filters()
	focus_default()


## Limpar: zera filtros, ordem e busca (web DEX0, menu.js:6); a geração fica.
func clear_filters() -> void:
	_f_status = STATUS_ALL
	_f_type = -1
	_f_shiny = false
	_f_roots = false
	_f_mastery = MASTERY_ALL
	_f_sort = SORT_NUM
	_close_type_pop()
	if _search:
		_search.set_block_signals(true)
		_search.text = ""
		_search.set_block_signals(false)
	_apply_filters()


## Põe as linhas do conjunto nos lugares visíveis da rolagem atual.
func _layout_rows() -> void:
	if _list == null:
		return
	var first := int(_list_scroll.scroll_vertical / ROW_H)
	var cfg := get_node_or_null("/root/RunConfig")
	for k in _pool.size():
		var row := _pool[k]
		var idx := first + k
		if idx >= _rows_dex.size():
			row.visible = false
			continue
		row.visible = true
		row.position = Vector2(0, idx * ROW_H)
		row.size = Vector2(_list.size.x, ROW_H - 2)
		var dex := _rows_dex[idx]
		if int(row.get_meta("dex", -1)) != dex:
			_fill_row(row, dex, cfg)
		_paint_row(row, dex == _sel)


func _make_row() -> Button:
	var row := Button.new()
	row.text = ""
	row.focus_mode = Control.FOCUS_ALL
	row.set_meta("dex", -1)
	row.pressed.connect(func() -> void: _select(int(row.get_meta("dex", -1))))
	row.gui_input.connect(_row_input.bind(row))
	var num := _lcd_label("", 12, LCD_DIM)
	num.name = "Numero"
	num.position = Vector2(8, 7)
	row.add_child(num)
	var spr := TextureRect.new()
	spr.name = "Mini"
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	spr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	spr.position = Vector2(48, 1)
	spr.size = Vector2(28, ROW_H - 4)
	spr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(spr)
	var name := _lcd_label("", 12, LCD_INK)
	name.name = "Nome"
	name.position = Vector2(84, 7)
	row.add_child(name)
	var star := _lcd_label("", 12, Color("ffd23f"))
	star.name = "Parceiro"
	star.set_anchors_preset(PRESET_TOP_RIGHT)
	star.position = Vector2(-28, 7)
	row.add_child(star)
	var mark := TextureRect.new()
	mark.name = "Brilho"
	mark.texture = UiIcons.stat_icon("shiny_star")
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mark.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	mark.stretch_mode = TextureRect.STRETCH_SCALE
	mark.set_anchors_preset(PRESET_TOP_RIGHT)
	mark.position = Vector2(-56, 3)
	mark.size = Vector2(24, 24)
	mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mark.visible = false
	row.add_child(mark)
	# Aparências (plano skins-e-shinies-do-web, F3): camiseta acesa = tem skin para escolher; apagada = a forma tem skin que
	# ainda falta. Fica à esquerda da estrela do brilhante (ou no lugar dela).
	var outfit := TextureRect.new()
	outfit.name = "Skin"
	outfit.texture = UiIcons.stat_icon("outfit")
	outfit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	outfit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	outfit.stretch_mode = TextureRect.STRETCH_SCALE
	outfit.set_anchors_preset(PRESET_TOP_RIGHT)
	outfit.position = Vector2(-56, 3)
	outfit.size = Vector2(24, 24)
	outfit.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outfit.visible = false
	row.add_child(outfit)
	var seen := _seen_tag(9)
	seen.name = "Visto"
	seen.set_anchors_preset(PRESET_TOP_RIGHT)
	seen.position = Vector2(-84, 6)
	seen.visible = false
	row.add_child(seen)
	# Maestria (web menu.js:539-548 e 572-576): "MAESTRIA 37%" ou "MAESTRIA OBTIDA" e as medalhas da linha (principal e
	# secundário), à esquerda do brilho. Só de quem o jogador tem.
	var mast := _lcd_label("", 9, LCD_DIM)
	mast.name = "Maestria"
	mast.set_anchors_preset(PRESET_TOP_RIGHT)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mast.position = Vector2(-182, 9)
	mast.size = Vector2(120, 14)
	mast.visible = false
	row.add_child(mast)
	for k in 2:
		var medal := MasteryKit.medals(1, 0, Color.WHITE, 1)
		medal.name = "Medalha%d" % k
		medal.set_anchors_preset(PRESET_TOP_RIGHT)
		medal.position = Vector2(-216.0 + 17.0 * float(k), 8)
		medal.size = Vector2(MasteryKit.MEDAL, MasteryKit.MEDAL)
		medal.visible = false
		row.add_child(medal)
	row.visible = false
	_list.add_child(row)
	return row


func _fill_row(row: Button, dex: int, cfg: Node) -> void:
	row.set_meta("dex", dex)
	var own: bool = cfg != null and bool(cfg.call("owns", dex))
	var know: bool = cfg != null and bool(cfg.call("knows", dex))
	(row.get_node("Numero") as Label).text = "%03d" % dex
	(row.get_node("Nome") as Label).text = str((_by_dex.get(dex, {}) as Dictionary).get("name", "")) if know else "???"
	(row.get_node("Parceiro") as Label).text = "★" if cfg and int(cfg.dex) == dex else ""
	(row.get_node("Visto") as Label).visible = know and not own
	var lit := own and _owns_shiny(dex)
	(row.get_node("Brilho") as TextureRect).visible = lit
	var outfit := row.get_node("Skin") as TextureRect
	var skins := Skins.of(dex)
	outfit.visible = own and not skins.is_empty()
	# Ancorados à direita: a posição vai nos offsets (a linha já tem largura; `position` seria a partir da esquerda).
	var mast := row.get_node("Maestria") as Label
	var shift := 24.0 if outfit.visible and lit else 0.0
	mast.offset_left = -182.0 - shift
	mast.offset_right = -62.0 - shift
	if outfit.visible:
		var save := get_node_or_null("/root/SaveGame")
		var got := save != null and Skins.owned_count(save.call("data"), dex) > 0
		outfit.modulate = Color.WHITE if got else Color(1, 1, 1, 0.3)
		outfit.offset_left = -80.0 if lit else -56.0
		outfit.offset_right = outfit.offset_left + 24.0
	_fill_row_mastery(row, dex, own)
	var mini := row.get_node("Mini") as TextureRect
	mini.material = null if know else _silhouette()
	# Sprite já carregado: na hora. Senão, pede em segundo plano e a linha o recebe quando chegar
	# (carregar 24 folhas do disco de uma vez travava a primeira troca de geração).
	if _tex_cache.has(dex):
		mini.texture = _tex_cache[dex]
		return
	mini.texture = null
	var path := "res://assets/pokemon/%d/Idle.png" % dex
	if not ResourceLoader.exists(path):
		return
	if not _pending.has(path):
		ResourceLoader.load_threaded_request(path)
		_pending[path] = dex


## Progresso de maestria da linha (web dexRowSub): com a 1ª medalha do principal, "MAESTRIA OBTIDA"; senão, os
## derrotados da linha sobre o limiar da próxima medalha. Medalhas: principal e secundário, na cor do tipo.
func _fill_row_mastery(row: Button, dex: int, own: bool) -> void:
	var mast := row.get_node("Maestria") as Label
	var m0 := row.get_node("Medalha0") as Control
	var m1 := row.get_node("Medalha1") as Control
	mast.visible = own
	m0.visible = false
	m1.visible = false
	if not own:
		return
	var done := Mastery.done(dex)
	var got := Mastery.medals(dex)
	if done:
		mast.text = "MAESTRIA OBTIDA"
	else:
		var need := Mastery.next_need(dex, false)
		mast.text = "MAESTRIA %d%%" % mini(100, roundi(100.0 * float(Mastery.kills_of(dex)) / float(need))) if need > 0 else "MAESTRIA"
	mast.set_meta("done", done)
	var types := Mastery.types_of(dex)
	var at := 0
	for k in 2:
		if (got.x if k == 0 else got.y) <= 0 or types.size() <= k:
			continue
		var medal := m0 if at == 0 else m1
		MasteryKit.set_medals(medal, 1, 0, UiIcons.type_color(str(types[k])))
		medal.visible = true
		at += 1
	# As medalhas encostam no texto (que é alinhado à direita).
	var text_w := _bold.get_string_size(mast.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x
	var right := mast.position.x + mast.size.x - text_w - 6.0
	if m1.visible:
		m1.position.x = right - MasteryKit.MEDAL
		right = m1.position.x - 3.0
	if m0.visible:
		m0.position.x = right - MasteryKit.MEDAL


## Linha escolhida em vídeo inverso (barra clara, texto escuro), como num LCD.
func _paint_row(row: Button, on: bool) -> void:
	var box := _flat(LCD_INK if on else Color(0, 0, 0, 0), LCD_INK if on else Color(0, 0, 0, 0), 2, 0)
	var hover := _flat(Color(LCD_INK, 0.16), Color(0, 0, 0, 0), 2, 0)
	for state in ["normal", "pressed"]:
		row.add_theme_stylebox_override(state, box)
	row.add_theme_stylebox_override("hover", box if on else hover)
	var ring := box.duplicate() as StyleBoxFlat
	ring.border_color = Color.WHITE
	row.add_theme_stylebox_override("focus", ring)
	var cfg := get_node_or_null("/root/RunConfig")
	var know: bool = cfg != null and bool(cfg.call("knows", int(row.get_meta("dex", -1))))
	var ink := LCD_BG if on else (LCD_INK if know else LCD_DIM)
	(row.get_node("Nome") as Label).add_theme_color_override("font_color", ink)
	_paint_seen_tag(row.get_node("Visto") as Label, on)
	(row.get_node("Numero") as Label).add_theme_color_override("font_color", LCD_BG if on else LCD_DIM)
	var mast := row.get_node("Maestria") as Label
	var lit := bool(mast.get_meta("done", false))
	mast.add_theme_color_override("font_color", LCD_BG if on else (SEEN_INK if lit else LCD_DIM))


## ↑↓ e PgUp/PgDn na lista: escolhe o vizinho e rola só o necessário para mostrá-lo.
func _row_input(event: InputEvent, row: Button = null) -> void:
	# Enter na linha já escolhida: escolhe como parceiro (o clique só seleciona).
	if event.is_action_pressed("ui_accept") and row and int(row.get_meta("dex", -1)) == _sel:
		get_viewport().set_input_as_handled()
		if not _pick.disabled:
			_choose()
		return
	if event.is_action_pressed("ui_left") or event.is_action_pressed("ui_right"):
		get_viewport().set_input_as_handled()
		var dir := 1 if event.is_action_pressed("ui_right") else -1
		# Na aba Visual, ←→ andam pelos cartões; passando do primeiro ou do último, trocam de aba.
		if _tab == LOOK_TAB and _look_cards.size() > 1 and _look_at + dir >= 0 and _look_at + dir < _look_cards.size():
			_look_pick(_look_at + dir)
			return
		_set_tab(_tab + dir)
		return
	var step := 0
	if event.is_action_pressed("ui_up"):
		step = -1
	elif event.is_action_pressed("ui_down"):
		step = 1
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_PAGEUP:
		step = -10
	elif event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_PAGEDOWN:
		step = 10
	if step == 0 or _rows_dex.is_empty():
		return
	get_viewport().set_input_as_handled()
	var at := clampi(_rows_dex.find(_sel) + step, 0, _rows_dex.size() - 1)
	_select(_rows_dex[at])


## Rola só o necessário para a linha do índice ficar à vista.
func _ensure_visible(idx: int) -> void:
	var top := idx * ROW_H
	var view := _list_scroll.size.y
	if view <= 0.0:
		_list_scroll.scroll_vertical = maxi(0, top - ROW_H * 3)
	elif top < _list_scroll.scroll_vertical:
		_list_scroll.scroll_vertical = top
	elif top + ROW_H > _list_scroll.scroll_vertical + view:
		_list_scroll.scroll_vertical = int(top + ROW_H - view)
	_layout_rows()


## Escolher só repinta a lista e a ficha (sem refazer nós; a lista não pula).
func _select(dex: int) -> void:
	if dex != _sel:
		_close_use_pop()
	_sel = dex
	var idx := _rows_dex.find(dex)
	if idx >= 0:
		_ensure_visible(idx)
	_layout_rows()
	_fill_detail()
	focus_default()


## Foco inicial para teclado/controle: a linha do Pokémon selecionado.
func focus_default() -> void:
	for row in _pool:
		if row.visible and int(row.get_meta("dex", -1)) == _sel:
			row.grab_focus.call_deferred()
			return


func _fill_detail() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_mega_cells.clear()
	_mega_sync()
	_btn_equip = null
	_btn_unequip = null
	_btn_fuse = null
	_btn_use = null
	if _use_msg_dex != _sel:
		_use_msg = ""
	var mon: Dictionary = _by_dex.get(_sel, {})
	if mon.is_empty():
		_pick.visible = false
		_paint_hero({}, false)
		return
	_pick.visible = true
	var cfg := get_node_or_null("/root/RunConfig")
	var own: bool = cfg != null and bool(cfg.call("owns", _sel))
	var know: bool = cfg != null and bool(cfg.call("knows", _sel))
	_sync_looks(own)
	_look_btn.visible = own and _look_list.size() > 1 and _tab != LOOK_TAB
	# A aparência (brilhante e skin) se escolhe na aba Visual e vale na hora; escolher o parceiro não mexe nela.
	var current := cfg != null and int(cfg.dex) == _sel
	_pick.text = "É o seu parceiro" if current else "Escolher como parceiro"
	var base_dex := ShinyCollection.root_of(_sel)
	if own and base_dex != _sel:
		# Forma evoluída: só registro. A run começa na forma inicial.
		_pick.text = "Comece com %s" % str(Stats.mon_of(base_dex).get("name", base_dex))
	_pick.disabled = current or not own or base_dex != _sel
	_pick.add_theme_font_size_override("font_size", 14)
	if not own:
		_pick.text = "Só visto: ainda não o tem" if know else "Ainda não o tem"
	_paint_hero(mon, know)
	_hero_seen.visible = know and not own
	_paint_hero_trait(own)
	if not know:
		var locked := _lcd_label("Registro incompleto: ainda não o tem.", 12, LCD_DIM)
		_body.add_child(locked)
		return
	if not own and (_tab == 0 or _tab == LOOK_TAB):
		# Visto numa run (companheiro capturado ou evoluído): forma e nome, sem atributos nem IVs.
		_body.add_child(_lcd_head("Registro de campo"))
		var note := _lcd_label("Visto numa run, como companheiro. Atributos e IVs aparecem quando ele for seu.", 12, SEEN_INK)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(note)
		# Natureza (plano naturezas-e-vitaminas): só a de quem é seu; a do visto fica escondida.
		_body.add_child(_lcd_head("Natureza"))
		_body.add_child(_lcd_label("???", 12, SEEN_INK))
		_body.add_child(_lcd_head("Estilo"))
		var lead := _lcd_label(_lead_text(mon), 11, LCD_INK)
		lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_body.add_child(lead)
		return
	match _tab:
		0:
			_tab_data(mon)
		1:
			_tab_moves(mon, own)
		2:
			_body.add_child(_lcd_head("Linha evolutiva"))
			_body.add_child(_evo_row(_sel))
		MASTERY_TAB:
			_tab_mastery(own)
		LOOK_TAB:
			_tab_looks()
		_:
			_tab_mega(own)


func _set_tab(i: int) -> void:
	var was := _tab
	_tab = posmod(i, TABS.size())
	# Entrando na aba Visual, o cartão escolhido começa na aparência em uso.
	if _tab == LOOK_TAB and was != LOOK_TAB:
		_look_dex = -1
	_close_use_pop()
	_paint_tab_keys()
	_fill_detail()


## Tecla da aba ativa: tela escura com texto de LCD; as outras, vermelho-escuro.
func _paint_tab_keys() -> void:
	for i in _tab_keys.size():
		var on := i == _tab
		var box := _flat(LCD_BG if on else Color("5a0d10"), DexBody.INK, 2, 0)
		var hover := _flat(Color("7a1418"), DexBody.INK, 2, 0)
		for b: StyleBoxFlat in [box, hover]:
			b.content_margin_left = TAB_PAD
			b.content_margin_right = TAB_PAD
		for state in ["normal", "pressed"]:
			_tab_keys[i].add_theme_stylebox_override(state, box)
		_tab_keys[i].add_theme_stylebox_override("hover", box if on else hover)
		var ink := LCD_INK if on else Color("f0b4b4")
		for which in ["font_color", "font_hover_color", "font_pressed_color"]:
			_tab_keys[i].add_theme_color_override(which, ink)


## Atalhos: [Q]/[E] trocam a aba (o ←→ vem das linhas da lista, em _row_input); [Z]/[C] e os
## gatilhos de ombro do controle trocam a geração; [S] (ou Select do controle) alterna a situação, [T] abre o seletor
## de tipo e [Del] limpa os filtros.
func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	# Esc com o seletor de tipo aberto só fecha o seletor (o título fecharia a Pokédex).
	if _type_pop.visible and event.is_action_pressed("ui_cancel"):
		_close_type_pop(true)
		get_viewport().set_input_as_handled()
		return
	# Esc com o seletor de MT/Menta aberto também só fecha o seletor.
	if _use_kind != "" and event.is_action_pressed("ui_cancel"):
		_close_use_pop(true)
		get_viewport().set_input_as_handled()
		return
	var pad := event as InputEventJoypadButton
	# X do controle: a ação da aba (Ensinar MT na aba Golpes, Usar Menta na aba Dados).
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_X and _tab < 2 and _use_kind == "":
		if open_use_pop():
			get_viewport().set_input_as_handled()
			return
	# Select/Back do controle alterna a situação (Todos/Tenho/Faltam).
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_BACK:
		_cycle_status()
		get_viewport().set_input_as_handled()
		return
	# Y do controle na aba Dados: a tela de Traits.
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_Y and _tab == 0 and _use_kind == "":
		if open_traits():
			get_viewport().set_input_as_handled()
			return
	# X do controle na aba Visual: usa a aparência escolhida.
	if pad and pad.pressed and pad.button_index == JOY_BUTTON_X and _tab == LOOK_TAB:
		if look_key(KEY_X):
			get_viewport().set_input_as_handled()
			return
	if pad and pad.pressed and _tab == MEGA_TAB and _mega_pad(pad.button_index):
		get_viewport().set_input_as_handled()
		return
	if pad and pad.pressed:
		if pad.button_index == JOY_BUTTON_LEFT_SHOULDER:
			_step_gen(-1)
		elif pad.button_index == JOY_BUTTON_RIGHT_SHOULDER:
			_step_gen(1)
		else:
			return
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_Q:
			_set_tab(_tab - 1)
		KEY_E:
			_set_tab(_tab + 1)
		KEY_Z:
			_step_gen(-1)
		KEY_C:
			_step_gen(1)
		KEY_V:
			if not open_looks(true):
				return
		KEY_S:
			_cycle_status()
		KEY_T:
			_open_type_pop()
		KEY_DELETE:
			clear_filters()
			focus_default()
		KEY_M:
			_cycle_mastery()
		KEY_R when _tab == 0:
			if _use_kind != "" or not open_traits():
				return
		KEY_X when _tab < 2:
			if _use_kind != "" or not open_use_pop():
				return
		KEY_A, KEY_D, KEY_X, KEY_U, KEY_F:
			if _tab == LOOK_TAB:
				if not look_key(key.keycode):
					return
			elif _tab != MEGA_TAB or not mega_key(key.keycode):
				return
		_:
			return
	get_viewport().set_input_as_handled()


func _step_gen(step: int) -> void:
	_set_gen(posmod(_gen + step, GENS.size() + 1))
	focus_default()


## A tela principal acende de cima para baixo, as três luzes piscam em sequência e a lente pulsa.
func _power_on() -> void:
	if _fx and _fx.is_valid():
		_fx.kill()
	# O estado inicial vale já neste quadro (o tween só aplica no próximo): tela apagada, luzes e
	# lente acesas, sem um quadro da tela antiga.
	_screen_glass.set_shader_parameter("power", 0.0)
	for k in 3:
		_left_body.led_glow[k] = 1.0
	_left_body.lens_glow = 1.0
	_left_body.queue_redraw()
	_fx = create_tween().set_parallel(true)
	_fx.tween_method(func(v: float) -> void: _screen_glass.set_shader_parameter("power", v), 0.0, 1.0, POWER_TIME)
	for k in 3:
		_fx.tween_method(_set_led.bind(k), 1.0, 0.0, 0.3).set_delay(LED_STEP * float(k))
	_fx.tween_method(_set_lens, 1.0, 0.0, 0.45)


func _set_led(v: float, k: int) -> void:
	_left_body.led_glow[k] = v
	_left_body.queue_redraw()


func _set_lens(v: float) -> void:
	_left_body.lens_glow = v
	_left_body.queue_redraw()


## Ao abrir: o aparelho sobe OPEN_RISE px e aparece; a tela acende.
func _on_shown() -> void:
	if not visible or _device == null:
		return
	# A coleção pode ter mudado desde a montagem (formas vistas ou ganhas numa run): as linhas se preenchem de novo.
	for row in _pool:
		row.set_meta("dex", -1)
	_fill_list()
	_place_device()
	var end := _device.position
	_device.position = end + Vector2(0, OPEN_RISE)
	_device.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_device, "position", end, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(_device, "modulate:a", 1.0, 0.18)
	_power_on()


## Aba Dados: os seis atributos em barras de segmentos (os do seu Pokémon, já com os IVs, e o IV de cada
## um à direita), a nota total dos IVs e a frase do estilo. Escalas das barras: as do web (js/ui/menu.js:
## vida 340, ataques 3,1, defesas 160, velocidade 230).
func _tab_data(mon: Dictionary) -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	var iv: PackedInt32Array = cfg.call("iv_of", _sel) if cfg else Ivs.neutral()
	# Natureza da linha (mons.js monFor, como na ficha da coleção do web): os atributos já saem com ela.
	var nat := Natures.of_dex(_sel)
	var st := Stats.play_stats(Natures.apply(mon, nat), iv, float(Balance.shiny["stat_mul"]) if _view_shiny else 1.0)
	_body.add_child(_lcd_head("Atributos e IVs (0 a 31)" + (" · brilhante +15%" if _view_shiny else "")))
	_body.add_child(_seg_bar("Vida", float(st["hp"]) / 340.0, str(int(st["hp"])), iv[Ivs.HP]))
	_body.add_child(_seg_bar("Ataque", float(st["pa"]) / 3.1, ("×%.2f" % float(st["pa"])).replace(".", ","), iv[Ivs.ATK], _nat_dir(nat, "pa")))
	_body.add_child(_seg_bar("At. Esp.", float(st["sa"]) / 3.1, ("×%.2f" % float(st["sa"])).replace(".", ","), iv[Ivs.SPA], _nat_dir(nat, "sa")))
	_body.add_child(_seg_bar("Defesa", float(st["df"]) / 160.0, str(int(st["df"])), iv[Ivs.DEF], _nat_dir(nat, "df")))
	_body.add_child(_seg_bar("Def. Esp.", float(st["sd"]) / 160.0, str(int(st["sd"])), iv[Ivs.SDF], _nat_dir(nat, "sd")))
	_body.add_child(_seg_bar("Velocidade", float(st["spd"]) / 230.0, str(int(st["spd"])), iv[Ivs.SPD], _nat_dir(nat, "spd")))
	_body.add_child(_seg_bar("IV total", float(Ivs.pct(iv)) / 100.0, "%d%%" % Ivs.pct(iv)))
	# A Menta fica na linha da natureza (à vista sem rolar a tela de dados); só de quem o jogador tem.
	_body.add_child(_nature_block(nat, cfg != null and bool(cfg.call("owns", _sel))))
	# Traits da linha (plano 2026-12-09-traits): as equipadas e o botão que abre a tela de Traits.
	if cfg != null and bool(cfg.call("owns", _sel)):
		_body.add_child(_trait_block())
	_body.add_child(_lcd_head("Estilo"))
	var lead := _lcd_label(_lead_text(mon), 11, LCD_INK)
	lead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_body.add_child(lead)


## Aba Golpes: o golpe inicial e os que pode aprender, cada um com o emblema (tipo + forma).
func _tab_moves(mon: Dictionary, own := false) -> void:
	var types: Array = mon.get("types", [])
	var start := _start_id(int(mon.get("dex", 0)), types)
	if own:
		_body.add_child(_tm_row())
	_body.add_child(_lcd_head("Golpe inicial"))
	if _moves.has(start):
		_body.add_child(_move_line(start, true))
	# MTs da Loja Kecleon (plano 2026-12-09-loja-kecleon): os golpes que a linha aprendeu, marcados "MT", entram no pool
	# da run; os que ela ainda pode aprender por MT ficam apagados, embaixo.
	var dex := int(mon.get("dex", 0))
	var save := get_node_or_null("/root/SaveGame")
	var save_data: Dictionary = save.call("data") if save else {}
	var taught := KecleonShop.taught(save_data, dex)
	if not taught.is_empty():
		_body.add_child(_lcd_head("Aprendidos por MT"))
		_body.add_child(_move_grid(taught, true, false))
	_body.add_child(_lcd_head("Pode aprender"))
	_body.add_child(_move_grid(_learnable(types), false, false))
	var by_tm := KecleonShop.learnable(save_data, dex)
	if not by_tm.is_empty():
		_body.add_child(_lcd_head("Por MT (Loja Kecleon)"))
		_body.add_child(_move_grid(by_tm, true, true))


## Grade de 2 colunas de golpes; `tm` põe a etiqueta "MT" (dourada) e `dim` apaga (ainda não aprendido).
func _move_grid(ids: Array[String], tm: bool, dim: bool) -> GridContainer:
	var grid := GridContainer.new()
	grid.name = "GradeMT" if tm and not dim else ("GradePorMT" if tm else "GradeGolpes")
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	for id in ids:
		var line := _move_line(id, false)
		if tm:
			var tag := _lcd_label("MT", 9, SEEN_INK if not dim else LCD_DIM)
			tag.name = "EtiquetaMT"
			tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			line.add_child(tag)
		if dim:
			line.modulate = Color(1, 1, 1, 0.55)
		grid.add_child(line)
	return grid


func _move_line(id: String, big: bool) -> HBoxContainer:
	var move: Dictionary = _moves.get(id, {})
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var icon := TextureRect.new()
	icon.texture = UiIcons.emblem(str(move.get("type", "normal")), str(move.get("kind", "")))
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_SCALE
	icon.custom_minimum_size = Vector2(32, 32) if big else Vector2(16, 16)
	row.add_child(icon)
	var name := _lcd_label(str(move.get("name", id)), 12 if big else 10, Color("e9fff2") if big else LCD_INK)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(name)
	if big:
		var kind := _lcd_label("%s · %s" % [MoveText.type_name(str(move.get("type", ""))), MoveText.kind_name(str(move.get("kind", "")))], 10, LCD_DIM)
		kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(kind)
	return row


# ---------------------------------------------------------------- aba Mega (M4)

## Aba Mega: a prévia da forma (folha mega Idle) com nome e tipos, o vínculo da linha (barra com o mínimo de 50% e o
## tempo até o cheio), o bônus previsto, a pulseira, as pedras da linha por raridade (células coloridas) e as ações.
func _tab_mega(own: bool) -> void:
	var root := MegaEvo.root_of(_sel)
	var megas := MegaEvo.species_for_root(root)
	if megas.is_empty():
		_body.add_child(_lcd_head("Megaevolução"))
		_body.add_child(_wrap(_lcd_label("Esta linha evolutiva não tem megaevolução.", 12, LCD_DIM)))
		return
	var eq := MegaEvo.equipped(root)
	var b01 := MegaEvo.bond01(root)
	_body.add_child(_bond_bar(b01))
	var left := maxf(0.0, MegaEvo.bond_full - MegaEvo.bond_of(root))
	var when := "Vínculo cheio." if left <= 0.0 else "Cheio em %s de run com esta linha." % _span(left)
	_body.add_child(_wrap(_lcd_label(when, 10, LCD_DIM)))
	_body.add_child(_wrap(_lcd_label(_bonus_text(b01, str(eq.get("tier", _mega_tier)), not eq.is_empty()), 10, Color("e9fff2"))))
	if not _has_bracelet():
		_body.add_child(_wrap(_lcd_label("Falta a Megapulseira (Tenda, Treinador) para megaevoluir.", 10, SEEN_INK)))
	# As pedras da linha: uma fileira por forma mega, cinco células (Comum a Lendário).
	_body.add_child(_lcd_head("Megapedras · [A] [D] escolhem"))
	for d in megas:
		_body.add_child(_stone_row(d, eq))
	# Ações.
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_body.add_child(row)
	_btn_equip = _lcd_button("[X] Equipar", _mega_equip)
	_btn_unequip = _lcd_button("[U] Desequipar", _mega_unequip)
	var nxt := str(MegaEvo.tier_next.get(_mega_tier, ""))
	_btn_fuse = _lcd_button("[F] Fundir %d → 1 %s" % [MegaEvo.fuse_cost, str(MegaEvo.tier_names.get(nxt, ""))] if nxt != "" else "[F] Fundir", _mega_fuse)
	_btn_equip.size_flags_stretch_ratio = 0.8
	_btn_fuse.size_flags_stretch_ratio = 1.45
	for b in [_btn_equip, _btn_unequip, _btn_fuse]:
		row.add_child(b)
	var sel_eq := not eq.is_empty() and int(eq["dex"]) == _mega_dex and str(eq["tier"]) == _mega_tier
	_btn_equip.disabled = not own or sel_eq or MegaEvo.count(_mega_dex, _mega_tier) <= 0
	_btn_unequip.disabled = not own or eq.is_empty()
	_btn_fuse.disabled = not own or nxt == "" or MegaEvo.count(_mega_dex, _mega_tier) < MegaEvo.fuse_cost
	var note := _mega_note
	if not own:
		note = "Equipar e fundir só com um Pokémon que você tem."
	elif note == "":
		note = "Megaevolui na run como %s após %d derrotados." % [_mon_name(MegaEvo.final_dex_of(root)), MegaEvo.kills_need]
	_body.add_child(_wrap(_lcd_label(note, 10, SEEN_INK if _mega_note != "" or not own else LCD_DIM)))


## Linha e escolha da aba Mega: ao trocar de linha, a célula escolhida volta para a pedra equipada (ou a primeira com
## pedra). Roda antes da tela principal, que mostra a forma mega da célula escolhida.
func _mega_sync() -> void:
	var root := MegaEvo.root_of(_sel)
	var megas := MegaEvo.species_for_root(root)
	if megas.is_empty():
		_mega_root = root
		return
	if root != _mega_root:
		_mega_root = root
		_mega_note = ""
		var eq := MegaEvo.equipped(root)
		_mega_dex = int(eq.get("dex", megas[0]))
		_mega_tier = str(eq.get("tier", _first_tier(_mega_dex)))
	if not megas.has(_mega_dex):
		_mega_dex = megas[0]


## Forma mega que a tela principal mostra (0 = a normal): na aba Mega, de quem você tem, a da célula escolhida.
func mega_view_dex() -> int:
	if _tab != MEGA_TAB or not MegaEvo.species_for_root(MegaEvo.root_of(_sel)).has(_mega_dex):
		return 0
	var cfg := get_node_or_null("/root/RunConfig")
	return _mega_dex if cfg != null and bool(cfg.call("owns", _sel)) and MegaSprites.has(_mega_dex) else 0


func _first_tier(dex: int) -> String:
	for t in MegaEvo.tiers:
		if MegaEvo.count(dex, t) > 0:
			return t
	return MegaEvo.tiers[0]


func _wrap(l: Label) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _mon_name(dex: int) -> String:
	return str((_by_dex.get(dex, {}) as Dictionary).get("name", "#%d" % dex))


func _has_bracelet() -> bool:
	var up := get_node_or_null("/root/Upgrades")
	return up != null and int(up.call("level", "trainer", "megabracelet")) > 0


## "2h 05min" ou "37 min".
static func _span(secs: float) -> String:
	var mins := ceili(secs / 60.0)
	return "%dh %02dmin" % [floori(float(mins) / 60.0), mins % 60] if mins >= 60 else "%d min" % mins


func _bonus_text(b01: float, tier: String, equipped: bool) -> String:
	var tier_name := str(MegaEvo.tier_names.get(tier, tier))
	var cap := roundi(float(MegaEvo.tier_max.get(tier, 0.0)) * 100.0)
	var lead := "Equipada (%s)" % tier_name if equipped else "Escolhida (%s)" % tier_name
	var now := MegaEvo.bonus(b01, tier)
	if now <= 0.0:
		var low := roundi(MegaEvo.bonus(MegaEvo.bond_min, tier) * 100.0)
		return "%s: sem bônus abaixo de 50%% de vínculo (de +%d%% a +%d%%)." % [lead, low, cap]
	return "%s: +%d%% de vida, ataque e veloc. (teto +%d%%)." % [lead, roundi(now * 100.0), cap]


## Barra do vínculo em segmentos, com o mínimo de 50% marcado embaixo, e o % à direita.
func _bond_bar(b01: float) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var head := _lcd_head("Vínculo")
	head.custom_minimum_size = Vector2(70, 0)
	head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(head)
	var bar := Control.new()
	bar.name = "BarraVinculo"
	bar.custom_minimum_size = Vector2(BOND_SEGS * 10, 30)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lit := floori(clampf(b01, 0.0, 1.0) * float(BOND_SEGS) + 0.0001)
	var font := _bold
	bar.draw.connect(func() -> void:
		for k in BOND_SEGS:
			var on := k < lit
			var c := (SEEN_INK if k >= BOND_HALF else LCD_INK) if on else Color(LCD_INK, 0.12)
			bar.draw_rect(Rect2(k * 10, 2, 8, 12), c)
		var mx := float(BOND_HALF) * 10.0 - 1.0
		bar.draw_rect(Rect2(mx, 0, 2, 16), Color("e9fff2"))
		bar.draw_string(font, Vector2(mx - 2.0, 28), "mín. 50%", HORIZONTAL_ALIGNMENT_LEFT, -1, 9, LCD_DIM))
	row.add_child(bar)
	var pct := _lcd_label("%d%%" % floori(b01 * 100.0), 12, SEEN_INK if b01 >= MegaEvo.bond_min else LCD_INK)
	pct.name = "VinculoPct"
	pct.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(pct)
	return row


## Fileira de uma forma mega: ícone e nome da pedra, e as cinco raridades em células (cor da raridade, quantidade);
## a célula equipada leva "EQUIP." e a escolhida, a borda branca.
func _stone_row(dex: int, eq: Dictionary) -> Control:
	var cells := HBoxContainer.new()
	cells.add_theme_constant_override("separation", 4)
	var icon := TextureRect.new()
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(30, 30)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if ResourceLoader.exists(MegaEvo.stone_icon_path(dex)):
		icon.texture = load(MegaEvo.stone_icon_path(dex)) as Texture2D
	cells.add_child(icon)
	var name := _lcd_label(MegaEvo.stone_name(dex), 10, Color("e9fff2") if dex == _mega_dex else LCD_INK)
	name.custom_minimum_size = Vector2(112, 0)
	name.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name.clip_text = true
	cells.add_child(name)
	for t in MegaEvo.tiers:
		var n := MegaEvo.count(dex, t)
		var is_eq := not eq.is_empty() and int(eq["dex"]) == dex and str(eq["tier"]) == t
		var on := dex == _mega_dex and t == _mega_tier
		var tint := MegaEvo.tier_color(t)
		var cell := Button.new()
		cell.name = "Pedra_%d_%s" % [dex, t]
		cell.focus_mode = Control.FOCUS_NONE
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.custom_minimum_size = Vector2(0, 34)
		cell.text = "%s\n%s" % [str(MegaEvo.tier_names[t]), "EQUIP." if is_eq else "×%d" % n]
		cell.add_theme_font_override("font", _bold)
		cell.add_theme_font_size_override("font_size", 9)
		cell.add_theme_constant_override("line_spacing", -2)
		var lit := n > 0 or is_eq
		var box := _flat(tint if is_eq else (Color(tint, 0.22) if lit else Color(tint, 0.05)), Color.WHITE if on else (tint if lit else Color(tint, 0.35)), 2, 0)
		var hover := _flat(Color(tint, 0.4), Color.WHITE if on else tint, 2, 0)
		for state in ["normal", "pressed", "focus"]:
			cell.add_theme_stylebox_override(state, box)
		cell.add_theme_stylebox_override("hover", hover)
		var ink := LCD_BG if is_eq else (tint.lightened(0.35) if lit else Color(tint, 0.5))
		for which in ["font_color", "font_pressed_color", "font_focus_color"]:
			cell.add_theme_color_override(which, ink)
		cell.add_theme_color_override("font_hover_color", Color.WHITE)
		cell.set_meta("dex", dex)
		cell.set_meta("tier", t)
		cell.pressed.connect(_mega_choose.bind(dex, t))
		cells.add_child(cell)
		_mega_cells.append(cell)
	return cells


func _lcd_button(text: String, fn: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 30)
	b.add_theme_font_override("font", _bold)
	b.add_theme_font_size_override("font_size", 10)
	var box := _flat(LCD_BG, LCD_INK, 2, 0)
	var lit := _flat(Color(LCD_INK, 0.22), LCD_INK, 2, 0)
	var off := _flat(LCD_BG, Color(LCD_INK, 0.2), 2, 0)
	for state in ["normal", "focus"]:
		b.add_theme_stylebox_override(state, box)
	for state in ["hover", "pressed"]:
		b.add_theme_stylebox_override(state, lit)
	b.add_theme_stylebox_override("disabled", off)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(which, LCD_INK)
	b.add_theme_color_override("font_disabled_color", Color(LCD_INK, 0.3))
	b.pressed.connect(fn)
	return b


func _mega_choose(dex: int, tier: String) -> void:
	_mega_dex = dex
	_mega_tier = tier
	_fill_detail()


## Teclas da aba Mega ([A]/[D] andam pelas células, [X] equipa, [U] desequipa, [F] funde). true se usou a tecla.
func mega_key(code: Key) -> bool:
	if _mega_cells.is_empty():
		return false
	match code:
		KEY_A, KEY_D:
			var at := 0
			for i in _mega_cells.size():
				if int(_mega_cells[i].get_meta("dex")) == _mega_dex and str(_mega_cells[i].get_meta("tier")) == _mega_tier:
					at = i
			var nxt := _mega_cells[posmod(at + (1 if code == KEY_D else -1), _mega_cells.size())]
			_mega_choose(int(nxt.get_meta("dex")), str(nxt.get_meta("tier")))
		KEY_X:
			_mega_equip()
		KEY_U:
			_mega_unequip()
		KEY_F:
			_mega_fuse()
		_:
			return false
	return true


func _mega_pad(button: JoyButton) -> bool:
	match button:
		JOY_BUTTON_X:
			return mega_key(KEY_X)
		JOY_BUTTON_B:
			return mega_key(KEY_U)
		JOY_BUTTON_Y:
			return mega_key(KEY_F)
		JOY_BUTTON_DPAD_LEFT:
			return mega_key(KEY_A)
		JOY_BUTTON_DPAD_RIGHT:
			return mega_key(KEY_D)
	return false


## Equipa a pedra escolhida (troca a que estava: a antiga volta para a coleção).
func _mega_equip() -> void:
	if _btn_equip == null or _btn_equip.disabled:
		return
	var root := MegaEvo.root_of(_sel)
	var old := MegaEvo.equipped(root)
	if not old.is_empty():
		MegaEvo.unequip(root)
	if MegaEvo.equip(root, _mega_dex, _mega_tier):
		_mega_note = "Equipada: %s (%s)." % [MegaEvo.stone_name(_mega_dex), str(MegaEvo.tier_names[_mega_tier])]
		_mega_saved()
	elif not old.is_empty():
		MegaEvo.equip(root, int(old["dex"]), str(old["tier"]))
	_fill_detail()


func _mega_unequip() -> void:
	if _btn_unequip == null or _btn_unequip.disabled:
		return
	var root := MegaEvo.root_of(_sel)
	var old := MegaEvo.equipped(root)
	if MegaEvo.unequip(root):
		_mega_note = "%s (%s) voltou para a coleção." % [MegaEvo.stone_name(int(old["dex"])), str(MegaEvo.tier_names[str(old["tier"])])]
		_mega_saved()
	_fill_detail()


## Funde 10 pedras da célula escolhida em 1 da raridade seguinte; a escolha passa para a nova.
func _mega_fuse() -> void:
	if _btn_fuse == null or _btn_fuse.disabled:
		return
	var nxt := str(MegaEvo.tier_next.get(_mega_tier, ""))
	if MegaEvo.fuse(_mega_dex, _mega_tier):
		_mega_note = "Fundiu %d (%s) em 1 %s (%s)." % [MegaEvo.fuse_cost, str(MegaEvo.tier_names[_mega_tier]), MegaEvo.stone_name(_mega_dex), str(MegaEvo.tier_names[nxt])]
		if MegaEvo.count(_mega_dex, _mega_tier) < MegaEvo.fuse_cost:
			_mega_tier = nxt
		_mega_saved()
	_fill_detail()


func _mega_saved() -> void:
	var save := get_node_or_null("/root/SaveGame")
	if save:
		save.call("save_file")


## Barra de LCD em 10 segmentos. `iv` >= 0 acrescenta o IV à direita (31 em dourado). `nat` 1/-1: a natureza sobe/desce
## este atributo (rótulo verde/vermelho com a seta, como os distintivos da ficha do web).
func _seg_bar(label: String, frac: float, text: String, iv := -1, nat := 0) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name := _lcd_label(label, 11, LCD_DIM if nat == 0 else (NAT_UP if nat > 0 else NAT_DOWN))
	name.custom_minimum_size = Vector2(118, 0) ## 100 → 118: cabe "Velocidade" e a seta da natureza
	row.add_child(name)
	if nat != 0:
		# A seta fica solta dentro do rótulo, logo depois do texto (a linha continua rótulo, barra, número, IV).
		var arrow := _nat_arrow(nat > 0)
		arrow.size = arrow.custom_minimum_size
		arrow.position = Vector2(_bold.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 4.0, 4.0)
		name.add_child(arrow)
	var segs := HBoxContainer.new()
	segs.add_theme_constant_override("separation", 2)
	segs.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var lit := roundi(clampf(frac, 0.0, 1.0) * 10.0)
	for k in 10:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(12, 10)
		seg.color = LCD_INK if k < lit else Color(LCD_INK, 0.12)
		segs.add_child(seg)
	row.add_child(segs)
	var num := _lcd_label(text, 11, Color("e9fff2"))
	num.custom_minimum_size = Vector2(54, 0)
	row.add_child(num)
	if iv >= 0:
		var top := iv == Ivs.max_value()
		row.add_child(_lcd_label("IV %d" % iv, 10, Color("ffd23f") if top else LCD_DIM))
	return row


## 1 se a natureza `nat` sobe `key`, -1 se desce, 0 se não mexe.
func _nat_dir(nat: String, key: String) -> int:
	var f := Natures.factor(nat, key)
	return 1 if f > 1.0 else (-1 if f < 1.0 else 0)


## Bloco da natureza na aba Dados: nome, os dois distintivos (▲ verde / ▼ vermelho, ou "neutra" cinza) e o efeito.
func _nature_block(nat: String, mint := false) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Natureza"
	box.add_theme_constant_override("separation", 3)
	# Rótulo na mesma linha do nome (a tela de dados tem 226 px: o bloco cabe sem rolar, abaixo do IV total).
	# Quebra de linha própria (HFlow): nome e distintivos não empurram a tela para a direita (a Menta vai na linha de baixo).
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 3)
	var head := _lcd_head("Natureza")
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(head)
	var n := Natures.info(nat)
	var title := _lcd_label(str(n.get("name", nat)), 12, Color("e9fff2"))
	title.name = "NomeNatureza"
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(title)
	if str(n.get("up", "")) == "":
		row.add_child(_nat_badge("neutra", 0))
	else:
		row.add_child(_nat_badge(Natures.stat_name(str(n["up"])), 1))
		row.add_child(_nat_badge(Natures.stat_name(str(n["down"])), -1))
	box.add_child(row)
	var line := _lcd_label(Natures.desc(nat), 10, LCD_INK)
	line.name = "EfeitoNatureza"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(line)
	if mint:
		var mint_btn := _mint_button()
		mint_btn.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(mint_btn)
	if mint and _use_msg != "":
		var msg := _wrap(_lcd_label(_use_msg, 10, SEEN_INK))
		msg.name = "ResultadoUso"
		box.add_child(msg)
	return box


## Bloco "Trait" da aba Dados: título, o botão "[R] Traits" (controle: Y) e uma linha por vaga com a equipada (nome na cor
## da raridade e o efeito) ou "vazia". O botão abre a tela de Traits nesta linha (title_screen.open_traits).
func _trait_block() -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Traits"
	box.add_theme_constant_override("separation", 3)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var data := _save_data()
	var sel := Traits.equipped(data, _sel)
	var head := _lcd_head("Trait" if sel.size() == 1 else "Traits")
	head.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(head)
	var n := Traits.owned(data, _sel).size()
	var have := _lcd_label("%d na coleção" % n if n > 0 else "nenhuma ainda (Gacha)", 10, LCD_DIM)
	have.name = "ContaTraits"
	have.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(have)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(gap)
	var btn := _lcd_button("[R] Traits", func() -> void: open_traits())
	btn.name = "BotaoTraits"
	btn.tooltip_text = "Equipar e comparar as traits da linha."
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.custom_minimum_size = Vector2(118, 24)
	row.add_child(btn)
	box.add_child(row)
	for i in sel.size():
		var id := sel[i]
		var prefix := "%d. " % (i + 1) if sel.size() > 1 else ""
		var text := "%s%s · %s: %s" % [prefix, Traits.name_of(id), Traits.rarity_name(Traits.rarity_of(id)), Traits.desc(id)] if id != "" else prefix + "Vaga vazia."
		var line := _wrap(_lcd_label(text, 10, Traits.rarity_color(Traits.rarity_of(id)) if id != "" else LCD_DIM))
		line.name = "TraitVaga%d" % i
		box.add_child(line)
	return box


## Linha da trait na tela principal: "TRAIT LENDÁRIA: EMBLEMA DE FOGO" na cor da raridade (várias vagas: " + "); vazia
## em cinza; nada para quem o jogador não tem.
func _paint_hero_trait(own: bool) -> void:
	_hero_trait.visible = own
	if not own:
		return
	# Na aba Visual, embaixo do nome, a regra da escolha (no lugar da trait).
	if _tab == LOOK_TAB:
		_hero_trait.text = "A ESCOLHA VALE PARA A LINHA TODA"
		_hero_trait.add_theme_color_override("font_color", LCD_DIM)
		return
	var sel := Traits.equipped(_save_data(), _sel)
	var parts: Array[String] = []
	var best := -1
	for id in sel:
		if id != "":
			parts.append(Traits.name_of(id).to_upper())
			best = maxi(best, Traits.rarity_of(id))
	if parts.is_empty():
		_hero_trait.text = "SEM TRAIT [R]" if _tab == 0 else "SEM TRAIT"
		_hero_trait.add_theme_color_override("font_color", LCD_DIM)
		return
	_hero_trait.text = ("TRAIT %s: " % Traits.rarity_name(best).to_upper() if parts.size() == 1 else "TRAITS: ") + " + ".join(parts)
	_hero_trait.add_theme_color_override("font_color", Traits.rarity_color(best))


## Pede a tela de Traits para a linha da ficha (só de quem o jogador tem).
func open_traits() -> bool:
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg == null or not bool(cfg.call("owns", _sel)):
		Sfx.ui(Sfx.ERROR)
		return false
	_close_use_pop()
	Sfx.ui(Sfx.SELECT)
	traits_requested.emit(_sel)
	return true


## Distintivo de LCD: seta e atributo em verde (sobe), vermelho (desce) ou cinza (neutra).
func _nat_badge(text: String, dir: int) -> PanelContainer:
	var ink := NAT_UP if dir > 0 else (NAT_DOWN if dir < 0 else LCD_DIM)
	var badge := PanelContainer.new()
	var box := _flat(Color(ink, 0.14), ink, 1, 0)
	box.content_margin_left = 5
	box.content_margin_right = 5
	box.content_margin_top = 1
	box.content_margin_bottom = 1
	badge.add_theme_stylebox_override("panel", box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	if dir != 0:
		row.add_child(_nat_arrow(dir > 0))
	row.add_child(_lcd_label(("+" if dir > 0 else ("-" if dir < 0 else "")) + text + (" 10%" if dir != 0 else ""), 10, ink))
	badge.add_child(row)
	return badge


## Seta de 7 × 4 px em pixel art (a Silkscreen não tem ▲ ▼), feita uma vez para cada lado.
func _nat_arrow(up: bool) -> TextureRect:
	var key := 1 if up else 0
	if not _arrow_tex.has(key):
		var img := Image.create(7, 4, false, Image.FORMAT_RGBA8)
		var ink := NAT_UP if up else NAT_DOWN
		for r in 4:
			var y := 3 - r if up else r
			for x in range(r, 7 - r):
				img.set_pixel(x, y, ink)
		_arrow_tex[key] = ImageTexture.create_from_image(img)
	var rect := TextureRect.new()
	rect.texture = _arrow_tex[key]
	rect.custom_minimum_size = Vector2(14, 8)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _lcd_head(text: String) -> Label:
	return _lcd_label(text.to_upper(), 10, LCD_DIM)


## Tela principal: número e região, tipos, sprite grande animado (ou silhueta) e nome.
func _paint_hero(mon: Dictionary, own: bool) -> void:
	if mon.is_empty():
		_hero_no.text = ""
		_hero_type.text = ""
		_hero_name.text = ""
		_hero_sprite.texture = null
		_anim.clear()
		return
	var gen := int(mon.get("gen", 1))
	_hero_no.text = "Nº %03d · %s" % [_sel, GENS[gen - 1] if gen >= 1 and gen <= GENS.size() else ""]
	var names: PackedStringArray = []
	if own:
		for typ in mon.get("types", []):
			names.append(_type_name(str(typ)))
	_hero_type.text = " / ".join(names) if own else "???"
	_hero_name.text = str(mon.get("name", "")) if own else "???"
	_hero_name.add_theme_color_override("font_color", SHINY_NAME_INK if _view_shiny and own else Color("e9fff2"))
	_anim.clear()
	_anim_d.clear()
	_anim_i = 0
	_anim_t = 0.0
	_hero_scale = HERO_SCALE
	if _sel != _shown_dex:
		_shown_dex = _sel
		_power_on()
	# Aba Mega (M4): a tela principal mostra a forma mega da célula escolhida, com o nome e os tipos dela.
	var mega := mega_view_dex()
	if mega > 0:
		var mtypes: Array = MegaEvo.types_for(mega)
		if mtypes.is_empty():
			mtypes = (_by_dex.get(mega, {}) as Dictionary).get("types", [])
		names.clear()
		for typ in mtypes:
			names.append(_type_name(str(typ)))
		_hero_type.text = " / ".join(names)
		_hero_name.text = MegaEvo.form_name(mega)
		_hero_name.add_theme_color_override("font_color", MEGA_NAME_INK)
		_mega_frames(mega)
		if not _anim.is_empty():
			_hero_sprite.material = null
			_show_frame()
			return
	var hide := _tab == LOOK_TAB and own and _look_at < _look_list.size() and not bool(_look_list[_look_at]["own"])
	if own:
		_idle_frames(_sel, _view_shiny, _view_skin)
	if _anim.is_empty():
		var still := _frame(_sel)
		if still:
			_anim.append(still)
			_anim_d.append(1.0)
	# Na aba Visual, a aparência trancada escolhida aparece só como silhueta (o web não mostra o desenho).
	_hero_sprite.material = null if own and not hide else _silhouette()
	if hide:
		_hero_name.add_theme_color_override("font_color", LCD_DIM)
	elif own and _view_shiny:
		if _hero_glint == null:
			_hero_glint = ShinyFx.glint_for_ui(48.0 * HERO_SCALE, HERO_SCALE)
		_hero_sprite.material = _hero_glint
	_show_frame()


## Quadros da forma mega (folha mega Idle, linha de frente); a escala desce até a forma caber na tela principal.
func _mega_frames(dex: int) -> void:
	var spec: Dictionary = MegaSprites.book(dex).get("Idle", {})
	var path := MegaSprites.sheet_path(dex, "Idle")
	if spec.is_empty() or not ResourceLoader.exists(path):
		return
	var sheet := load(path) as Texture2D
	var w := int(spec.get("w", 32))
	var h := int(spec.get("h", 32))
	var d: Array = spec.get("d", [])
	for k in int(spec.get("n", 1)):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(k * w, 0, w, h)
		_anim.append(at)
		_anim_d.append(maxf(1.0, float(d[k]) if k < d.size() else 8.0) / 60.0)
	# A escala vem da parte visível do quadro (as folhas mega têm muita margem transparente).
	var vis := Vector2(w, h)
	var img := (_anim[0] as AtlasTexture).get_image() if not _anim.is_empty() else null
	if img != null:
		var used := img.get_used_rect()
		if used.size.x > 0 and used.size.y > 0:
			vis = Vector2(used.size)
	_hero_scale = clampf(floorf(minf(HERO_STAGE_H / vis.y, 360.0 / vis.x)), 1.0, HERO_SCALE)


## Folhas pedidas em segundo plano que chegaram: guarda o quadro e entrega às linhas que o mostram.
func _poll_pending() -> void:
	if _pending.is_empty():
		return
	for path: String in _pending.keys():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_LOADED:
			continue
		var dex: int = _pending[path]
		_pending.erase(path)
		ResourceLoader.load_threaded_get(path)
		var tex := _frame(dex)
		for row in _pool:
			if row.visible and int(row.get_meta("dex", -1)) == dex:
				(row.get_node("Mini") as TextureRect).texture = tex


func _silhouette() -> ShaderMaterial:
	if _sil_mat == null:
		_sil_mat = ShaderMaterial.new()
		_sil_mat.shader = load("res://shaders/dex_silhouette.gdshader")
	return _sil_mat


## Quadros da pose parada de frente (linha 0 da folha Idle) e a duração de cada um (d em 1/60 s). Com skin, a folha dela
## (Skins.sheet_path) e, se ela tem geometria própria (Giratina Halloween), a escala desce até caber, como a da mega.
func _idle_frames(dex: int, shiny := false, skin := "") -> void:
	var spec: Dictionary = Skins.book(dex, skin).get("Idle", {}) if skin != "" else {}
	var own_geometry := not spec.is_empty()
	if spec.is_empty():
		spec = (_meta.get(str(dex), {}) as Dictionary).get("Idle", {})
	var path := Skins.sheet_path(dex, skin, "Idle", shiny) if skin != "" else PokemonSprites.icon_path(dex, shiny)
	if spec.is_empty() or not ResourceLoader.exists(path):
		return
	var sheet := load(path) as Texture2D
	var w := int(spec.get("w", 32))
	var h := int(spec.get("h", 32))
	var d: Array = spec.get("d", [])
	for k in int(spec.get("n", 1)):
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(k * w, 0, w, h)
		_anim.append(at)
		_anim_d.append(maxf(1.0, float(d[k]) if k < d.size() else 8.0) / 60.0)
	if own_geometry and not _anim.is_empty():
		var img := (_anim[0] as AtlasTexture).get_image()
		var used := img.get_used_rect() if img != null else Rect2i()
		if used.size.x > 0 and used.size.y > 0:
			_hero_scale = clampf(floorf(minf(HERO_STAGE_H / float(used.size.y), 360.0 / float(used.size.x))), 1.0, HERO_SCALE)


func _show_frame() -> void:
	if _anim.is_empty():
		_hero_sprite.texture = null
		return
	var tex := _anim[_anim_i]
	_hero_sprite.texture = tex
	_hero_sprite.custom_minimum_size = Vector2(tex.get_width(), tex.get_height()) * _hero_scale


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_poll_pending()
	_tick_looks(delta)
	if _anim.size() < 2:
		return
	_anim_t += delta
	if _anim_t >= _anim_d[_anim_i]:
		_anim_t = 0.0
		_anim_i = (_anim_i + 1) % _anim.size()
		_hero_sprite.texture = _anim[_anim_i]


## A frase do estilo do Pokémon (ataques físicos ou especiais; monotipo).
func _lead_text(mon: Dictionary) -> String:
	var types: Array = mon.get("types", [])
	var side := "especiais" if float(mon.get("sa", 0)) >= float(mon.get("pa", 0)) else "físicos"
	var lead := "Pega melhor com ataques %s." % side
	if types.size() == 1:
		lead += " Monotipo: +20%% de dano com ataques de %s." % _type_name(str(types[0]))
	return lead


## Golpes que o Pokémon pode aprender (do tipo dele ou Normal, sem potencializadores), por nome.
func _learnable(types: Array) -> Array[String]:
	var ids: Array[String] = []
	for id in _moves.keys():
		var move: Dictionary = _moves[id]
		if str(move.get("kind", "")) == "buff":
			continue
		var typ := str(move.get("type", ""))
		if typ != "normal" and not types.has(typ):
			continue
		ids.append(str(id))
	ids.sort_custom(func(a: String, b: String) -> bool: return str((_moves[a] as Dictionary).get("name", a)) < str((_moves[b] as Dictionary).get("name", b)))
	return ids


func _evo_row(dex: int) -> Control:
	var line := _line(dex)
	var scale := 2.0
	# Colunas largas o bastante para a Silkscreen (mais larga que a fonte antiga): nome e nível não
	# encostam.
	var col_w := 112.0
	var gap := 64.0
	var feet: Array[float] = []
	var baseline := 1.0
	for step in line:
		var foot := _foot(int(step.get("dex", 0))) * scale
		feet.append(foot)
		baseline = maxf(baseline, foot)
	var host := Control.new()
	host.custom_minimum_size = Vector2(line.size() * col_w + maxi(0, line.size() - 1) * gap, baseline + 22.0)
	for i in line.size():
		var step: Dictionary = line[i]
		var id := int(step.get("dex", 0))
		var cfg := get_node_or_null("/root/RunConfig")
		var own: bool = cfg == null or bool(cfg.call("knows", id))
		var spr := _sprite(id, scale, not own)
		var x := float(i) * (col_w + gap)
		spr.position = Vector2(x + (col_w - spr.size.x) * 0.5, baseline - feet[i])
		host.add_child(spr)
		var label := Label.new()
		var mon: Dictionary = _by_dex.get(id, {})
		label.text = str(mon.get("name", "")) if own else "???"
		label.position = Vector2(x, baseline + 4.0)
		label.size = Vector2(col_w, 18)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.add_theme_font_override("font", _bold)
		label.add_theme_font_size_override("font_size", 10)
		label.add_theme_color_override("font_color", Color("e9fff2") if id == dex else LCD_DIM)
		host.add_child(label)
		var at := int(step.get("at", 0))
		if at > 0 and i + 1 < line.size():
			var arrow := Label.new()
			arrow.text = "Nv.%d" % at
			arrow.position = Vector2(x + col_w, baseline + 4.0)
			arrow.size = Vector2(gap, 18)
			arrow.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			arrow.add_theme_font_override("font", _bold)
			arrow.add_theme_font_size_override("font_size", 11)
			arrow.add_theme_color_override("font_color", LCD_INK)
			host.add_child(arrow)
	return host


func _line(dex: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var row: Dictionary = _evo.get(str(dex), {})
	var cur := int(row.get("root", dex))
	var guard := 0
	while cur > 0 and guard < 8:
		var here: Dictionary = _evo.get(str(cur), {})
		out.append({"dex": cur, "at": int(here.get("at", 0))})
		var nxt: Variant = here.get("next", [])
		if not (nxt is Array) or (nxt as Array).is_empty():
			break
		cur = int((nxt as Array)[0])
		guard += 1
	return out


# ---------------------------------------------------------------- aba Visual (aparências)

## Lista de aparências do Pokémon escolhido e a aparência mostrada (_view_shiny/_view_skin). Ao trocar de Pokémon, o cartão
## escolhido volta para a aparência em uso.
func _sync_looks(own: bool) -> void:
	var save := get_node_or_null("/root/SaveGame")
	_look_list.clear()
	if own and save != null:
		_look_list.assign(save.call("appearances", _sel))
	var cur: Dictionary = save.call("appearance", _sel) if own and save != null else {"shiny": false, "skin": ""}
	if _look_dex != _sel:
		_look_dex = _sel
		_look_note = ""
		_look_at = maxi(0, _look_index(cur))
	_look_at = clampi(_look_at, 0, maxi(0, _look_list.size() - 1))
	var shown := cur
	if _tab == LOOK_TAB and _look_at < _look_list.size() and bool(_look_list[_look_at]["own"]):
		shown = _look_list[_look_at]
	_view_shiny = own and bool(shown.get("shiny", false))
	_view_skin = str(shown.get("skin", "")) if own else ""


func _look_index(look: Dictionary) -> int:
	for i in _look_list.size():
		if bool(_look_list[i]["shiny"]) == bool(look.get("shiny", false)) and str(_look_list[i]["skin"]) == str(look.get("skin", "")):
			return i
	return -1


## Nome da aparência: Normal, Brilhante ou o nome da skin (a versão brilhante da skin leva a estrela no cartão).
func _look_name(look: Dictionary) -> String:
	var skin := str(look.get("skin", ""))
	if skin != "":
		return Skins.display_name(skin)
	return "Brilhante" if bool(look.get("shiny", false)) else "Normal"


## Abre a aba Visual (o botão "Aparência" e a tecla [V]; `toggle`: na própria aba, [V] volta para Dados). false se o
## Pokémon escolhido não tem o que escolher.
func open_looks(toggle := false) -> bool:
	if toggle and _tab == LOOK_TAB:
		_set_tab(0)
		return true
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg == null or not bool(cfg.call("owns", _sel)):
		return false
	Sfx.ui(Sfx.SELECT)
	_set_tab(LOOK_TAB)
	return true


## Aba Visual (plano skins-e-shinies-do-web, F3): as aparências em cartões com a prévia animada. A em uso leva o selo EM USO
## e a borda âmbar; a trancada, a silhueta e o cadeado (sem mostrar o desenho, como o web) e o texto de como conseguir.
## Um clique usa na hora; [A]/[D] (ou ←→) escolhem e [X] usa.
func _tab_looks() -> void:
	_look_cards.clear()
	_look_thumbs.clear()
	var save := get_node_or_null("/root/SaveGame")
	var cur: Dictionary = save.call("appearance", _sel) if save != null else {"shiny": false, "skin": ""}
	var have := 0
	for lk in _look_list:
		if bool(lk["own"]):
			have += 1
	var head := HBoxContainer.new()
	head.add_child(_lcd_head("Aparências · [A] [D] escolhem · [X] usa"))
	var tally := _lcd_label("%d / %d" % [have, _look_list.size()], 10, LCD_INK)
	tally.name = "VisuaisLiberados"
	tally.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tally.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(tally)
	_body.add_child(head)
	var grid := GridContainer.new()
	grid.name = "Visuais"
	grid.columns = LOOK_COLS
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	for i in _look_list.size():
		var card := _look_card(i, cur)
		grid.add_child(card)
		_look_cards.append(card)
	# Linha do cartão escolhido: nome e situação, ou como conseguir.
	var lk: Dictionary = _look_list[_look_at] if _look_at < _look_list.size() else {}
	var line := ""
	var ink := LCD_INK
	if not lk.is_empty():
		var nm := _look_name(lk) + (" brilhante" if bool(lk["shiny"]) and str(lk["skin"]) != "" and not Skins.shiny_only(str(lk["skin"])) else "")
		if not bool(lk["own"]):
			line = "%s: %s" % [nm, str(lk["how"])]
			ink = LCD_DIM
		elif _look_index(cur) == _look_at:
			line = "%s · em uso." % nm
			ink = LOOK_USE_INK
		else:
			line = "%s · [X] ou clique para usar. Na run, a skin segue na evolução se a forma nova também a tem." % nm if str(lk["skin"]) != "" else "%s · [X] ou clique para usar." % nm
	if _look_note != "":
		line = _look_note
		ink = LOOK_USE_INK
	var info := _wrap(_lcd_label(line, 10, ink))
	info.name = "VisualInfo"
	_body.add_child(info)


## Cartão de uma aparência: miniatura animada (ou silhueta com cadeado), estrela da versão brilhante, selo EM USO e nome.
func _look_card(i: int, cur: Dictionary) -> Button:
	var lk: Dictionary = _look_list[i]
	var own := bool(lk["own"])
	var lit := bool(lk["shiny"])
	var in_use := own and lit == bool(cur.get("shiny", false)) and str(lk["skin"]) == str(cur.get("skin", ""))
	var at := i == _look_at
	var b := Button.new()
	b.name = "Visual_%d" % i
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, LOOK_CARD_H)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.tooltip_text = "" if own else str(lk["how"])
	var edge := LOOK_USE_INK if in_use else (Color.WHITE if at else Color(LCD_INK, 0.28 if own else 0.14))
	var fill := Color("0b231c") if own else Color("08180f")
	var box := _flat(Color(LCD_INK, 0.16) if at else fill, edge, 2, 0)
	var hover := _flat(Color(LCD_INK, 0.12), Color.WHITE if at or in_use else Color(LCD_INK, 0.6), 2, 0)
	if in_use:
		hover.border_color = LOOK_USE_INK
	for state in ["normal", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("hover", hover)
	b.pressed.connect(_look_click.bind(i))
	b.mouse_entered.connect(_look_hover.bind(i))
	# Miniatura: os quadros recortados no que tem pixel, pés no chão do cartão, em escala inteira.
	var anim := _look_frames(_sel, lit if own else false, str(lk["skin"]) if own else "")
	var thumb := TextureRect.new()
	thumb.name = "Miniatura"
	thumb.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumb.stretch_mode = TextureRect.STRETCH_SCALE
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frames: Array = anim.get("frames", [])
	if not frames.is_empty():
		var fsize: Vector2 = anim["size"]
		# Escala inteira que cabe; só a folha grande demais (Giratina Halloween, desenhada em dobro) encolhe sem ser inteira.
		var fit := minf(LOOK_THUMB_H / fsize.y, 92.0 / fsize.x)
		var k := clampf(floorf(fit), 1.0, 3.0) if fit >= 1.0 else fit
		var px := fsize * k
		thumb.texture = frames[0]
		thumb.set_anchors_preset(Control.PRESET_CENTER_TOP)
		thumb.offset_left = -px.x * 0.5
		thumb.offset_right = px.x * 0.5
		thumb.offset_top = LOOK_THUMB_TOP + LOOK_THUMB_H - px.y
		thumb.offset_bottom = LOOK_THUMB_TOP + LOOK_THUMB_H
		if not own:
			thumb.material = _silhouette()
			thumb.modulate = Color(1, 1, 1, 0.5)
		elif lit:
			thumb.material = ShinyFx.glint_for_ui(maxf(px.x, px.y), k)
		_look_thumbs.append({"rect": thumb, "frames": frames, "d": anim["d"], "i": 0, "t": 0.0})
	b.add_child(thumb)
	# Sombra no chão da miniatura (a mesma linha de pés de todos os cartões).
	var ground := ColorRect.new()
	ground.color = Color(LCD_INK, 0.10)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.set_anchors_preset(Control.PRESET_TOP_WIDE)
	ground.offset_left = 10
	ground.offset_right = -10
	ground.offset_top = LOOK_THUMB_TOP + LOOK_THUMB_H
	ground.offset_bottom = LOOK_THUMB_TOP + LOOK_THUMB_H + 2.0
	b.add_child(ground)
	b.move_child(ground, 0)
	if not own:
		var lock := TextureRect.new()
		lock.name = "Cadeado"
		lock.texture = UiIcons.stat_icon("padlock")
		lock.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		lock.stretch_mode = TextureRect.STRETCH_SCALE
		lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lock.set_anchors_preset(Control.PRESET_CENTER_TOP)
		lock.offset_left = -12
		lock.offset_right = 12
		lock.offset_top = LOOK_THUMB_TOP + LOOK_THUMB_H * 0.5 - 12.0
		lock.offset_bottom = lock.offset_top + 24.0
		b.add_child(lock)
	if lit:
		var star := TextureRect.new()
		star.name = "Estrela"
		star.texture = UiIcons.stat_icon("shiny_star")
		star.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		star.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		star.stretch_mode = TextureRect.STRETCH_SCALE
		star.mouse_filter = Control.MOUSE_FILTER_IGNORE
		star.set_anchors_preset(Control.PRESET_TOP_RIGHT)
		star.offset_left = -22
		star.offset_right = -4
		star.offset_top = 4
		star.offset_bottom = 22
		star.modulate = Color.WHITE if own else Color(1, 1, 1, 0.4)
		b.add_child(star)
	if in_use:
		var tag := Label.new()
		tag.name = "EmUso"
		tag.text = "EM USO"
		tag.add_theme_font_override("font", _bold)
		tag.add_theme_font_size_override("font_size", 8)
		tag.add_theme_color_override("font_color", LCD_BG)
		var tbox := _flat(LOOK_USE_INK, LOOK_USE_INK, 0, 0)
		tbox.content_margin_left = 4
		tbox.content_margin_right = 4
		tag.add_theme_stylebox_override("normal", tbox)
		tag.position = Vector2(2, 2)
		tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(tag)
	var name := Label.new()
	name.name = "Nome"
	name.text = _look_name(lk).to_upper()
	name.clip_text = true
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name.add_theme_font_override("font", _bold)
	name.add_theme_font_size_override("font_size", 9)
	name.add_theme_color_override("font_color", (LOOK_SHINY_INK if lit else Color("e9fff2")) if own else LCD_DIM)
	name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	name.offset_left = 4
	name.offset_right = -4
	name.offset_top = -15
	name.offset_bottom = -3
	b.add_child(name)
	return b


## Quadros da pose parada de frente, recortados na união do que tem pixel em todos (a miniatura não pula), e as durações.
## Guardado por folha: a aba é refeita a cada troca, as folhas não.
func _look_frames(dex: int, shiny: bool, skin: String) -> Dictionary:
	var path := Skins.sheet_path(dex, skin, "Idle", shiny) if skin != "" else PokemonSprites.icon_path(dex, shiny)
	if _look_cache.has(path):
		return _look_cache[path]
	var out := {}
	_look_cache[path] = out
	var spec: Dictionary = Skins.book(dex, skin).get("Idle", {}) if skin != "" else {}
	if spec.is_empty():
		spec = (_meta.get(str(dex), {}) as Dictionary).get("Idle", {})
	if spec.is_empty() or not ResourceLoader.exists(path):
		return out
	var sheet := load(path) as Texture2D
	var img := sheet.get_image()
	if img == null:
		return out
	if img.is_compressed():
		img.decompress()
	var w := int(spec.get("w", 32))
	var h := int(spec.get("h", 32))
	var n := int(spec.get("n", 1))
	var union := Rect2i()
	for k in n:
		var used := img.get_region(Rect2i(k * w, 0, w, h)).get_used_rect()
		if used.size.x <= 0:
			continue
		union = used if union.size.x <= 0 else union.merge(used)
	if union.size.x <= 0:
		union = Rect2i(0, 0, w, h)
	var frames: Array[Texture2D] = []
	var durs := PackedFloat32Array()
	var d: Array = spec.get("d", [])
	for k in n:
		var at := AtlasTexture.new()
		at.atlas = sheet
		at.region = Rect2(k * w + union.position.x, union.position.y, union.size.x, union.size.y)
		frames.append(at)
		durs.append(maxf(1.0, float(d[k]) if k < d.size() else 8.0) / 60.0)
	out["frames"] = frames
	out["d"] = durs
	out["size"] = Vector2(union.size)
	return out


## Anima as miniaturas da aba Visual (no máximo uma dezena de cartões; só com a aba aberta).
func _tick_looks(delta: float) -> void:
	if _tab != LOOK_TAB:
		return
	for th in _look_thumbs:
		var frames: Array = th["frames"]
		if frames.size() < 2:
			continue
		var t: float = float(th["t"]) + delta
		var i: int = th["i"]
		var durs: PackedFloat32Array = th["d"]
		if t >= durs[i]:
			t = 0.0
			i = (i + 1) % frames.size()
			th["i"] = i
			(th["rect"] as TextureRect).texture = frames[i]
		th["t"] = t


## Escolhe o cartão `i` (prévia na tela principal; não usa).
func _look_pick(i: int) -> void:
	if i < 0 or i >= _look_list.size() or i == _look_at:
		return
	_look_at = i
	_look_note = ""
	Sfx.ui(Sfx.SELECT)
	_fill_detail()


func _look_hover(i: int) -> void:
	_look_pick(i)


## Clique: escolhe o cartão e, se o jogador tem a aparência, já usa.
func _look_click(i: int) -> void:
	if i != _look_at:
		_look_at = i
		_look_note = ""
	_use_look()


## Teclas da aba Visual: [A]/[D] andam pelos cartões, [X] usa. true se usou a tecla.
func look_key(code: Key) -> bool:
	if _look_list.is_empty():
		return false
	match code:
		KEY_A:
			_look_pick(posmod(_look_at - 1, _look_list.size()))
		KEY_D:
			_look_pick(posmod(_look_at + 1, _look_list.size()))
		KEY_X:
			_use_look()
		_:
			return false
	return true


## Usa a aparência do cartão escolhido (SaveGame.set_appearance) e grava. Trancada: só avisa como conseguir.
func _use_look() -> void:
	if _look_at >= _look_list.size():
		return
	var lk: Dictionary = _look_list[_look_at]
	var save := get_node_or_null("/root/SaveGame")
	if not bool(lk["own"]) or save == null:
		Sfx.ui(Sfx.ERROR)
		_fill_detail()
		return
	var cur: Dictionary = save.call("appearance", _sel)
	if _look_index(cur) == _look_at:
		_fill_detail()
		return
	if not bool(save.call("set_appearance", _sel, bool(lk["shiny"]), str(lk["skin"]))):
		Sfx.ui(Sfx.ERROR)
		return
	save.call("save_file")
	Sfx.ui(Sfx.CONFIRM)
	_look_note = "Agora em uso: %s%s." % [_look_name(lk), " brilhante" if bool(lk["shiny"]) and str(lk["skin"]) != "" and not Skins.shiny_only(str(lk["skin"])) else ""]
	# A tela acende de novo com a aparência nova.
	_shown_dex = -1
	_fill_detail()


## Aparência do Pokémon escolhido na Pokédex (testes e capturas).
func looks() -> Array[Dictionary]:
	return _look_list


func look_at() -> int:
	return _look_at


func _choose() -> void:
	var cfg := get_node_or_null("/root/RunConfig")
	if cfg and cfg.choose_partner(_sel):
		# Depois de escolher: o save grava a versão do parceiro novo (o choose_partner já pediu a gravação, adiada para o fim do quadro).
		partner_changed.emit()
		# A ★ do parceiro mudou de linha: as linhas se preenchem de novo.
		for row in _pool:
			row.set_meta("dex", -1)
		refresh()


func _owns_shiny(dex: int) -> bool:
	var save := get_node_or_null("/root/SaveGame")
	return save != null and bool(save.call("owns_shiny", dex))


func _sprite(dex: int, scale: float, silhouette: bool = false) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame := _frame(dex)
	if silhouette:
		rect.material = _silhouette()
	rect.texture = frame
	var w := 32.0
	var h := 32.0
	if frame != null:
		w = float(frame.get_width())
		h = float(frame.get_height())
	rect.custom_minimum_size = Vector2(w, h) * scale
	rect.size = rect.custom_minimum_size
	return rect


## Primeiro quadro da pose parada (folha Idle), guardado por Pokémon. A silhueta é por shader.
func _frame(dex: int) -> Texture2D:
	if _tex_cache.has(dex):
		return _tex_cache[dex]
	var spec: Dictionary = (_meta.get(str(dex), {}) as Dictionary).get("Idle", {})
	var w := int(spec.get("w", 32))
	var h := int(spec.get("h", 32))
	var path := "res://assets/pokemon/%d/Idle.png" % dex
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var at := AtlasTexture.new()
		at.atlas = load(path) as Texture2D
		at.region = Rect2(0, 0, w, h)
		tex = at
	_tex_cache[dex] = tex
	return tex


func _foot(dex: int) -> float:
	if _foot_cache.has(dex):
		return _foot_cache[dex]
	var tex := _frame(dex)
	if tex == null:
		return 32.0
	var img := tex.get_image()
	var bottom := 0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).a > 0.12:
				bottom = maxi(bottom, y + 1)
	var foot := float(bottom if bottom > 0 else img.get_height())
	_foot_cache[dex] = foot
	return foot


func _start_id(dex: int, types: Array) -> String:
	if _starters.has(str(dex)):
		return str(_starters[str(dex)])
	var table: Dictionary = {
		"fire": "ember", "water": "water-gun", "grass": "vine-whip", "electric": "thunder-shock",
		"psychic": "confusion", "poison": "sludge", "ground": "mud-shot", "flying": "gust",
		"bug": "bug-bite", "rock": "rock-throw", "ice": "ice-beam", "fighting": "karate-chop",
		"ghost": "shadow-ball", "dragon": "dragon-rage", "fairy": "fairy-wind", "steel": "metal-claw",
		"dark": "bite", "normal": "tackle",
	}
	var first := str(types[0]) if types.size() > 0 else "normal"
	return str(table.get(first, "tackle"))


func _type_name(typ: String) -> String:
	var names: Dictionary = {
		"fire": "Fogo", "water": "Água", "grass": "Grama", "electric": "Elétrico",
		"psychic": "Psíquico", "poison": "Veneno", "ground": "Terra", "flying": "Voador",
		"bug": "Inseto", "rock": "Pedra", "ice": "Gelo", "fighting": "Lutador",
		"ghost": "Fantasma", "dragon": "Dragão", "fairy": "Fada", "steel": "Aço",
		"dark": "Noturno", "normal": "Normal",
	}
	return str(names.get(typ, typ))


func _color(typ: String) -> Color:
	if _colors.has(typ):
		return Color(str(_colors[typ]))
	return Color("b0a99f")


func _flat(fill: Color, border: Color, width: int, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box


func _gold(btn: Button) -> void:
	var box := _flat(Color("f0a31e"), Color("fff7d6"), 3, 9)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, box)
	btn.add_theme_font_override("font", _bold)
	btn.add_theme_font_size_override("font_size", 14)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		btn.add_theme_color_override(which, Color("3a2300"))
	var off := _flat(Color(0.2, 0.2, 0.25, 0.8), Color(1, 1, 1, 0.2), 2, 9)
	btn.add_theme_stylebox_override("disabled", off)
	btn.add_theme_color_override("font_disabled_color", Color("b9cbf0"))


func _ghost(btn: Button) -> void:
	var box := _flat(Color(0, 0, 0, 0), Color(1, 1, 1, 0.35), 2, 9)
	for state in ["normal", "hover", "pressed", "focus"]:
		btn.add_theme_stylebox_override(state, box)
	btn.add_theme_font_override("font", _bold)
	btn.add_theme_color_override("font_color", Color("f4f8ff"))
