extends Control

## Loja Kecleon e Mochila (plano docs/plans/2026-12-09-loja-kecleon.md; js/ui/shop-ui.js e js/ui/dex-extras.js).
## Tela cheia do acampamento, hospedada por title_screen.gd na moldura de 1056 px, aberta pela aba Mercado ou pela
## barraca do cenário. Esquerda: a barraca com os dois Kecleon (o verde e o irmão roxo), o balão do que dizem, a troca
## das MTs e o saldo. Direita: LOJA (Menta e as 8 MTs do dia, com preço, quantas tem e por que não pode comprar) ou
## MOCHILA (o que comprou; escolher uma MT lista quem pode aprender; a Menta escolhe o Pokémon e depois a natureza).
## A lógica é toda de KecleonShop; aqui só monta, pinta e grava o save depois de cada compra ou uso.
## Q/E (LB/RB) trocam LOJA/MOCHILA; Esc volta um passo (a natureza, depois a tela).
## Abertura própria (plano, Ajustes pós-aprovação; não é a persiana/confete/letreiro do web): ~1 s em que o acampamento
## está no escuro, o Kecleon verde se revela da camuflagem sob a luz de um lampião que acende, saúda e pula para o seu
## lugar na barraca enquanto a luz do dia volta. Qualquer tecla, botão ou clique pula.

signal closed

const STALL := Rect2(24, 84, 344, 616)
const LIST := Rect2(384, 84, 648, 616)
const ROW := Vector2(624, 54)
const BAG_W := 236.0
const TARGET_W := 380.0
const KECLEON := 352
const STALL_SCALE := 4.0
const KECLEON_SCALE := 1.5 ## sobre o ART 2 do PmdSprite: 3 px de tela por px de arte
const BG_TOP := Color("0c130f")
const BG_BOT := Color("152019")
const SKY_TOP := Color("6fb8f0")
const SKY_BOT := Color("bfe6ff")
const GRASS := Color("4f9a4a")
const PATH := Color("c9a46a")
const COIN_GOLD := Color("ffd23f")
const GREETINGS: Array[String] = ["Bem-vindo à Loja Kecleon!", "Olá! Dê uma olhada, hein?"]
const THANKS: Array[String] = ["Muito obrigado!", "Obrigado, volte sempre!"]
const HOP_PX := 14.0
const CAMO_EVERY := Vector2(5.0, 9.0) ## s entre um camuflar e outro (mín., máx.)
const INTRO_T := 1.0 ## s da abertura
const INTRO_REVEAL := 0.55 ## fração da abertura em que a camuflagem some
const INTRO_HOP := Vector2(0.55, 0.7) ## fração em que ele salta e saúda
const INTRO_LEAVE := 0.68 ## fração em que a noite começa a ir embora e ele vai para a barraca
const INTRO_SCALE := 3.5 ## sobre o ART 2 do PmdSprite: 7 px de tela por px de arte
const INTRO_EMBERS := 18
const NIGHT := Color("060c09")
const LAMP := Color("ffb45a")

## Tempo da abertura em s; < 0 = sem abertura.
var intro_t := -1.0

var tab := "shop"
## Mochila: o que está escolhido ("mint" ou "tm:<golpe>") e, na Menta, o Pokémon cuja natureza vai trocar.
var bag_pick := ""
var mint_dex := -1
var bubble_text := ""

var _tab_buttons: Dictionary = {}
var _coins: Label
var _list_host: Control
var _bubble: PanelContainer
var _bubble_label: Label
var _bubble_t := 0.0
var _rotation_label: Label
var _partner_label: Label
var _stall: Control
var _keepers: Array[Node2D] = []
var _sprites: Array[PmdSprite] = []
var _mats: Array[ShaderMaterial] = []
var _camo := PackedFloat32Array([0.0, 0.0])
var _camo_t := PackedFloat32Array([6.0, 8.5])
var _clock := 0.0
var _rng := RandomNumberGenerator.new()
## Linhas da lista visível: chave -> Button (para os checks e para devolver o foco).
var rows: Dictionary = {}
var _last_focus := ""
var _today_label: Label
## Peças da abertura (montadas uma vez; só aparecem durante ela).
var _intro: Control
var _intro_dim: ColorRect
var _intro_glow: TextureRect
var _intro_fx: Control
var _intro_body: Node2D
var _intro_sprite: PmdSprite
var _intro_mat: ShaderMaterial
var _intro_sfx := 0 ## sons já tocados nesta abertura (revelar, saudar)
var _embers := PackedVector3Array() ## faíscas do lampião: x (−1..1), fase, velocidade
var _kecleon_book: Dictionary = {}


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_rng.seed = 352
	_build_header()
	_build_stall()
	var panel := Panel.new()
	panel.position = LIST.position
	panel.size = LIST.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 2, 0))
	add_child(panel)
	_list_host = Control.new()
	_list_host.name = "Lista"
	_list_host.position = LIST.position + Vector2(12, 10)
	_list_host.size = LIST.size - Vector2(24, 20)
	add_child(_list_host)
	_build_intro()


func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([BG_TOP, BG_TOP, BG_BOT, BG_BOT]))


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		if intro_t >= 0.0:
			_end_intro()
		return
	if intro_t >= 0.0:
		_intro_sprite.advance(delta)
		_intro_step(delta)
	_clock += delta
	for i in _sprites.size():
		_sprites[i].advance(delta)
		_camo_t[i] -= delta
		if _camo_t[i] <= 0.0:
			_camo_t[i] = _rng.randf_range(CAMO_EVERY.x, CAMO_EVERY.y)
			_camouflage(i)
		_mats[i].set_shader_parameter("camo", _camo[i])
	if _bubble_t > 0.0:
		_bubble_t -= delta
		if _bubble_t <= 0.0:
			_bubble.visible = false
	_rotation_label.text = "MTs novas em " + _span(KecleonShop.seconds_to_rotation())


## Durante a abertura, qualquer tecla, botão do controle ou clique pula (e não faz mais nada).
func _input(event: InputEvent) -> void:
	if intro_t < 0.0 or not is_visible_in_tree():
		return
	var press := (event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo) \
		or (event is InputEventJoypadButton and (event as InputEventJoypadButton).pressed) \
		or (event is InputEventMouseButton and (event as InputEventMouseButton).pressed)
	if press:
		_end_intro()
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event.is_action_pressed("ui_tab_prev") or event.is_action_pressed("ui_tab_next"):
		set_tab("bag" if tab == "shop" else "shop")
	elif event.is_action_pressed("ui_cancel") and tab == "bag" and mint_dex > 0:
		mint_dex = -1
		Sfx.ui(Sfx.BACK)
		_fill()
	elif event.is_action_pressed("ui_cancel") and tab == "bag" and bag_pick != "":
		bag_pick = ""
		Sfx.ui(Sfx.BACK)
		_fill()
	else:
		return
	get_viewport().set_input_as_handled()


## Ao abrir (title_screen): aba pedida, saudação e a lista de novo.
func open(which := "shop") -> void:
	tab = which if which in ["shop", "bag"] else "shop"
	bag_pick = ""
	mint_dex = -1
	_last_focus = ""
	say(GREETINGS[_rng.randi() % GREETINGS.size()])
	refresh()
	if tab == "shop":
		_start_intro()
	else:
		_end_intro()


func focus_default() -> void:
	_focus_first.call_deferred()


func set_tab(which: String) -> void:
	if which == tab:
		return
	tab = which
	bag_pick = ""
	mint_dex = -1
	_last_focus = ""
	Sfx.ui(Sfx.SELECT)
	refresh()
	_focus_first.call_deferred()


func refresh() -> void:
	_coins.text = UiStyle.thousands(int(_save().get("coins", 0)))
	for id: String in _tab_buttons.keys():
		_paint_tab(_tab_buttons[id] as Button, id == tab)
	var partner := _partner()
	var fits := 0
	for id in KecleonShop.daily_tms(_save()):
		if KecleonShop.can_learn(_save(), partner, id):
			fits += 1
	_partner_label.text = "%s aprende %d das MTs de hoje." % [_name(partner), fits]
	var got := 0
	for id in KecleonShop.daily_tms(_save()):
		if KecleonShop.bought_today(_save(), id) > 0:
			got += 1
	_today_label.text = "COMPRADAS HOJE: %d DE %d" % [got, KecleonShop.daily]
	_today_label.add_theme_color_override("font_color", UiStyle.GOLD if got > 0 else UiStyle.MUTED)
	_fill()


## O Kecleon roxo fala (balão por 6 s), como shop-ui.js say.
func say(text: String, bad := false) -> void:
	bubble_text = text
	_bubble_label.text = text
	_bubble_label.add_theme_color_override("font_color", Color("a8322a") if bad else Color("2a2214"))
	_bubble.visible = true
	_bubble_t = 6.0


## Compra a linha `key` ("mint" ou "tm:<golpe>"). Devolve se comprou.
func buy(key: String) -> bool:
	var r := KecleonShop.buy(_save(), key, _owned())
	if not bool(r["ok"]):
		Sfx.ui(Sfx.ERROR)
		say(str(r["error"]), true)
		return false
	_commit({"kind":"buy","key":key})
	Sfx.ui(Sfx.BUY)
	say(THANKS[_rng.randi() % THANKS.size()])
	_cheer()
	_last_focus = key
	refresh()
	return true


## Mochila: escolhe o objeto `key`.
func pick_bag(key: String) -> void:
	bag_pick = key
	mint_dex = -1
	_last_focus = key
	Sfx.ui(Sfx.SELECT)
	_fill()


## Mochila: usa o escolhido em `dex` (MT: ensina; Menta: abre as naturezas).
func use_on(dex: int) -> bool:
	if bag_pick == "mint":
		mint_dex = dex
		Sfx.ui(Sfx.SELECT)
		_fill()
		return true
	var id := bag_pick.substr(3)
	if not KecleonShop.teach(_save(), dex, id):
		Sfx.ui(Sfx.ERROR)
		say("%s não pode aprender esta MT." % _name(dex), true)
		return false
	_commit({"kind":"teach","dex":dex,"id":id})
	Sfx.ui(Sfx.CONFIRM)
	say("%s aprendeu %s! Ela já sai nas cartas de nível." % [_name(dex), _move_name(id)])
	_cheer()
	if KecleonShop.tm_count(_save(), id) <= 0:
		bag_pick = ""
	refresh()
	return true


## Menta: a natureza de `mint_dex` vira `nature`.
func use_mint(nature: String) -> bool:
	if mint_dex <= 0 or not KecleonShop.use_mint(_save(), mint_dex, nature):
		Sfx.ui(Sfx.ERROR)
		return false
	_commit({"kind":"mint","dex":mint_dex,"nature":nature,"at":_save().pnat[str(Natures.root_of(mint_dex))][1]})
	Sfx.ui(Sfx.CONFIRM)
	say("%s agora é %s." % [_name(mint_dex), str(Natures.info(nature)["name"])])
	_cheer()
	_last_focus = "mon:%d" % mint_dex
	mint_dex = -1
	if KecleonShop.count(_save(), "mint") <= 0:
		bag_pick = ""
	refresh()
	return true


# ---------------------------------------------------------------- montagem fixa

func _build_header() -> void:
	var title := UiStyle.label("LOJA KECLEON", UiStyle.bold, 22, UiStyle.GOLD)
	title.position = Vector2(24, 24)
	add_child(title)
	var sub := UiStyle.label("MTS DO DIA, MENTA E MOCHILA", UiStyle.regular, 11, UiStyle.MUTED)
	sub.position = Vector2(26, 58)
	add_child(sub)
	var x := LIST.position.x
	for pair: Array in [["shop", "LOJA"], ["bag", "MOCHILA"]]:
		var b := Button.new()
		b.name = "Aba_" + str(pair[0])
		b.text = str(pair[1])
		b.focus_mode = Control.FOCUS_NONE
		b.position = Vector2(x, 34)
		b.size = Vector2(120, 34)
		b.add_theme_font_override("font", UiStyle.bold)
		b.add_theme_font_size_override("font_size", 13)
		b.pressed.connect(set_tab.bind(str(pair[0])))
		add_child(b)
		_tab_buttons[str(pair[0])] = b
		x += 128.0
	var keys := UiStyle.label("Q / E", UiStyle.regular, 10, UiStyle.MUTED)
	keys.position = Vector2(x + 4, 45)
	add_child(keys)
	var coin := TextureRect.new()
	coin.texture = UiIcons.stat_icon("coin")
	coin.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	coin.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin.position = Vector2(724, 40)
	coin.size = Vector2(24, 24)
	add_child(coin)
	_coins = UiStyle.label("0", UiStyle.bold, 18, COIN_GOLD)
	_coins.name = "Saldo"
	_coins.position = Vector2(754, 40)
	_coins.size = Vector2(120, 24)
	add_child(_coins)
	var back := Button.new()
	back.name = "Voltar"
	back.text = "VOLTAR [ESC]"
	back.focus_mode = Control.FOCUS_NONE
	back.add_theme_font_override("font", UiStyle.bold)
	back.add_theme_font_size_override("font_size", 12)
	back.pressed.connect(func() -> void: closed.emit())
	for state in ["normal", "pressed", "focus"]:
		back.add_theme_stylebox_override(state, UiStyle.box(Color("3a2a16"), UiStyle.GOLD, 2, 0))
	back.add_theme_stylebox_override("hover", UiStyle.box(Color("5a3f1f"), UiStyle.GOLD, 2, 0))
	back.add_theme_color_override("font_color", UiStyle.GOLD)
	back.add_theme_color_override("font_hover_color", UiStyle.GOLD)
	add_child(back)
	back.set_anchors_preset(PRESET_TOP_RIGHT)
	back.offset_left = -150.0
	back.offset_right = -24.0
	back.offset_top = 26.0
	back.offset_bottom = 62.0


func _paint_tab(b: Button, on: bool) -> void:
	var box := UiStyle.box(Color("3a2a16") if on else UiStyle.PANEL, UiStyle.GOLD if on else UiStyle.EDGE, 2, 0)
	for state in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, box)
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("5a3f1f") if on else UiStyle.PANEL_HI, UiStyle.GOLD if on else UiStyle.EDGE_HI, 2, 0))
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(c, UiStyle.GOLD if on else UiStyle.MUTED)


## A barraca: céu, colinas, caminho, a barraca do acampamento ampliada e os dois Kecleon na frente, um de cada lado.
func _build_stall() -> void:
	var frame := Panel.new()
	frame.position = STALL.position
	frame.size = STALL.size
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", UiStyle.box(UiStyle.PANEL, UiStyle.EDGE, 2, 0))
	add_child(frame)
	_stall = Control.new()
	_stall.name = "Barraca"
	_stall.position = Vector2(2, 2)
	_stall.size = Vector2(STALL.size.x - 4, 330)
	_stall.clip_contents = true
	_stall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stall.draw.connect(_draw_stall)
	frame.add_child(_stall)
	var tex := load("res://assets/camp/stall_kecleon.png") as Texture2D
	var art := TextureRect.new()
	art.texture = tex
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = tex.get_size() * STALL_SCALE
	art.position = Vector2((_stall.size.x - art.size.x) * 0.5, 292.0 - art.size.y)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stall.add_child(art)
	var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
	var book: Dictionary = (meta as Dictionary).get(str(KECLEON), {}) if meta is Dictionary else {}
	_kecleon_book = book
	var shader := load("res://shaders/kecleon_hue.gdshader") as Shader
	for i in 2:
		var body := Node2D.new()
		body.name = "Kecleon_" + ("roxo" if i == 1 else "verde")
		body.position = Vector2(46.0 if i == 0 else _stall.size.x - 46.0, 318.0)
		body.scale = Vector2(KECLEON_SCALE, KECLEON_SCALE)
		_stall.add_child(body)
		var shadow := Polygon2D.new()
		shadow.color = Color(0, 0, 0, 0.3)
		var pts := PackedVector2Array()
		for k in 16:
			var a := TAU * float(k) / 16.0
			pts.append(Vector2(cos(a) * 14.0, sin(a) * 4.0))
		shadow.polygon = pts
		body.add_child(shadow)
		var sp := PmdSprite.new()
		sp.facing = 1 if i == 0 else 7
		body.add_child(sp)
		sp.use_line(KECLEON, book)
		var mat := ShaderMaterial.new()
		mat.shader = shader
		mat.set_shader_parameter("purple", 1.0 if i == 1 else 0.0)
		sp.material = mat
		_keepers.append(body)
		_sprites.append(sp)
		_mats.append(mat)
	# Balão do Kecleon roxo.
	_bubble = PanelContainer.new()
	_bubble.name = "Balao"
	var bb := UiStyle.box(Color("fff4dc"), Color("2a2214"), 2, 6).duplicate() as StyleBoxFlat
	bb.content_margin_left = 10
	bb.content_margin_right = 10
	bb.content_margin_top = 6
	bb.content_margin_bottom = 6
	_bubble.add_theme_stylebox_override("panel", bb)
	_bubble.position = Vector2(16, 342)
	_bubble.custom_minimum_size = Vector2(STALL.size.x - 32, 0)
	_bubble.size = Vector2(STALL.size.x - 32, 40)
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_bubble)
	_bubble_label = UiStyle.label("", UiStyle.regular, 11, Color("2a2214"), true)
	_bubble_label.custom_minimum_size = Vector2(STALL.size.x - 52, 0)
	_bubble.add_child(_bubble_label)
	var info := VBoxContainer.new()
	info.position = Vector2(16, 410)
	info.size = Vector2(STALL.size.x - 32, 130)
	info.add_theme_constant_override("separation", 8)
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(info)
	var line := ColorRect.new()
	line.color = UiStyle.EDGE
	line.custom_minimum_size = Vector2(0, 2)
	info.add_child(line)
	_rotation_label = UiStyle.label("", UiStyle.bold, 11, UiStyle.TEXT)
	_rotation_label.name = "Troca"
	info.add_child(_rotation_label)
	_partner_label = UiStyle.label("", UiStyle.regular, 10, UiStyle.MUTED, true)
	_partner_label.custom_minimum_size = Vector2(STALL.size.x - 32, 0)
	info.add_child(_partner_label)
	_today_label = UiStyle.label("", UiStyle.bold, 10, UiStyle.MUTED)
	_today_label.name = "CompradasHoje"
	info.add_child(_today_label)
	var how := UiStyle.label("Cada MT sai 1 vez por dia; a cópia fica na Mochila para qualquer Pokémon seu que a aprenda. Ensinada, vale para a linha evolutiva para sempre, mesmo de outro tipo, e sai nas cartas de nível. Use na Mochila ou na Pokédex.", UiStyle.regular, 9, UiStyle.MUTED, true)
	how.custom_minimum_size = Vector2(STALL.size.x - 32, 0)
	info.add_child(how)


func _draw_stall() -> void:
	var w := _stall.size.x
	var ground := 292.0
	for y in int(ground):
		var t := float(y) / ground
		_stall.draw_rect(Rect2(0, y, w, 1), SKY_TOP.lerp(SKY_BOT, t))
	_stall.draw_circle(Vector2(w * 0.84, 40), 16.0, Color("fff4b0"))
	_stall.draw_circle(Vector2(w * 0.84, 40), 12.0, Color("ffe066"))
	for x in range(0, int(w), 3):
		var hh := 18.0 + sin(float(x) * 0.035) * 9.0 + sin(float(x) * 0.09 + 1.0) * 4.0
		_stall.draw_rect(Rect2(x, ground - 40.0 - hh, 3, hh + 40.0), Color("6fae76"))
	_stall.draw_rect(Rect2(0, ground - 6, w, 6), GRASS)
	_stall.draw_rect(Rect2(0, ground, w, _stall.size.y - ground), PATH)
	_stall.draw_rect(Rect2(0, ground, w, 2), Color("8f6a3a"))


func _camouflage(i: int) -> void:
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void: _camo[i] = v, 0.0, 1.0, 0.35)
	tw.tween_interval(1.1)
	tw.tween_method(func(v: float) -> void: _camo[i] = v, 1.0, 0.0, 0.35)


## Compra ou uso: os dois pulam e fazem a pose de ataque.
func _cheer() -> void:
	for i in _keepers.size():
		var body := _keepers[i]
		var base := Vector2(46.0 if i == 0 else _stall.size.x - 46.0, 318.0)
		body.position = base
		_camo[i] = 0.0
		var hop := create_tween().set_trans(Tween.TRANS_QUAD)
		hop.tween_property(body, "position", base + Vector2(0, -HOP_PX), 0.16).set_ease(Tween.EASE_OUT)
		hop.tween_property(body, "position", base, 0.16).set_ease(Tween.EASE_IN)
		_sprites[i].play("Shoot", 1.0)


# ---------------------------------------------------------------- abertura

## Noite sobre a tela, a luz do lampião (gradiente radial somado), as faíscas e o anel (um `draw`), e um Kecleon verde
## grande com o mesmo shader de camuflagem da barraca.
func _build_intro() -> void:
	_intro = Control.new()
	_intro.name = "Abertura"
	_intro.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	_intro.visible = false
	add_child(_intro)
	_intro_dim = ColorRect.new()
	_intro_dim.color = NIGHT
	_intro_dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_intro_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(_intro_dim)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	grad.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0)])
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill = GradientTexture2D.FILL_RADIAL
	tex.fill_from = Vector2(0.5, 0.5)
	tex.fill_to = Vector2(1.0, 0.5)
	tex.width = 256
	tex.height = 256
	_intro_glow = TextureRect.new()
	_intro_glow.name = "Lampiao"
	_intro_glow.texture = tex
	_intro_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_intro_glow.stretch_mode = TextureRect.STRETCH_SCALE
	_intro_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_intro_glow.material = add
	_intro.add_child(_intro_glow)
	_intro_fx = Control.new()
	_intro_fx.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_intro_fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro_fx.draw.connect(_draw_intro_fx)
	_intro.add_child(_intro_fx)
	_intro_body = Node2D.new()
	_intro_body.name = "KecleonAbertura"
	_intro.add_child(_intro_body)
	_intro_sprite = PmdSprite.new()
	_intro_sprite.facing = 0
	_intro_body.add_child(_intro_sprite)
	_intro_sprite.use_line(KECLEON, _kecleon_book)
	_intro_mat = ShaderMaterial.new()
	_intro_mat.shader = load("res://shaders/kecleon_hue.gdshader") as Shader
	_intro_mat.set_shader_parameter("camo", 1.0)
	_intro_sprite.material = _intro_mat
	var r := RandomNumberGenerator.new()
	r.seed = 352
	for k in INTRO_EMBERS:
		_embers.append(Vector3(r.randf_range(-1.0, 1.0), r.randf(), r.randf_range(0.7, 1.4)))


func _start_intro() -> void:
	intro_t = 0.0
	_intro_sfx = 0
	_intro.visible = true
	if not _keepers.is_empty():
		_keepers[0].visible = false
	_intro_sprite.loop("Idle")
	_intro_step(0.0)


## Fim da abertura (no tempo ou pulada): some tudo e o Kecleon verde da barraca volta.
func _end_intro() -> void:
	intro_t = -1.0
	if _intro:
		_intro.visible = false
	if not _keepers.is_empty():
		_keepers[0].visible = true


## Põe a abertura no instante `t` (capturas e checks).
func seek_intro(t: float) -> void:
	if intro_t < 0.0:
		_start_intro()
	intro_t = t
	_intro_step(0.0)


static func _smooth(x: float) -> float:
	x = clampf(x, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Centro da abertura (onde o lampião acende e o Kecleon aparece).
func _intro_center() -> Vector2:
	return Vector2(size.x * 0.5, size.y * 0.56)


func _intro_step(delta: float) -> void:
	intro_t += delta
	var p := clampf(intro_t / INTRO_T, 0.0, 1.0)
	var reveal := _smooth(p / INTRO_REVEAL)
	var leave := _smooth((p - INTRO_LEAVE) / (1.0 - INTRO_LEAVE))
	_intro_mat.set_shader_parameter("camo", 1.0 - reveal)
	_intro_dim.color = Color(NIGHT, 0.93 * (1.0 - leave))
	# Lampião: acende do centro e cresce; tremula um pouco; some com a noite.
	var c := _intro_center()
	var radius := lerpf(70.0, 380.0, _smooth(p / 0.5))
	_intro_glow.size = Vector2(radius, radius) * 2.0
	_intro_glow.position = c + Vector2(0, -60) - _intro_glow.size * 0.5
	var flick := 0.06 * sin(intro_t * 37.0) + 0.04 * sin(intro_t * 23.0 + 1.3)
	_intro_glow.modulate = Color(LAMP, clampf((0.2 + 0.5 * reveal + flick) * (1.0 - leave), 0.0, 1.0))
	# O Kecleon: grande no centro, salta e saúda, depois desce encolhendo para o lugar dele na barraca.
	var target := c
	if not _keepers.is_empty():
		target = _intro.get_global_transform().affine_inverse() * _keepers[0].global_position
	var pos := c.lerp(target, leave)
	var hop := clampf((p - INTRO_HOP.x) / (INTRO_HOP.y - INTRO_HOP.x), 0.0, 1.0)
	if hop > 0.0 and hop < 1.0:
		pos.y -= sin(hop * PI) * 22.0
	_intro_body.position = pos
	var s := lerpf(INTRO_SCALE, KECLEON_SCALE, leave)
	_intro_body.scale = Vector2(s, s)
	_intro_body.modulate = Color(1, 1, 1, lerpf(0.55, 1.0, reveal))
	if _intro_sfx == 0 and p >= 0.08:
		_intro_sfx = 1
		Sfx.ui(Sfx.SHINY)
	elif _intro_sfx == 1 and p >= INTRO_HOP.x:
		_intro_sfx = 2
		_intro_sprite.play("Shoot", 1.0)
		Sfx.ui(Sfx.SELECT)
	_intro_fx.queue_redraw()
	if p >= 1.0:
		_end_intro()


## Faíscas do lampião subindo e o anel de luz quando ele se revela.
func _draw_intro_fx() -> void:
	if intro_t < 0.0:
		return
	var p := clampf(intro_t / INTRO_T, 0.0, 1.0)
	var leave := _smooth((p - INTRO_LEAVE) / (1.0 - INTRO_LEAVE))
	var c := _intro_center()
	var fade := (1.0 - leave) * _smooth(p / 0.2)
	for e in _embers:
		var up := fmod(e.y + p * e.z * 1.6, 1.0)
		var at := c + Vector2(e.x * 150.0 + sin((up + e.y) * 9.0) * 10.0, 70.0 - up * 300.0)
		var a := fade * (1.0 - up) * (0.6 + 0.4 * sin(intro_t * 30.0 + e.y * 20.0))
		_intro_fx.draw_rect(Rect2(at.round(), Vector2(3, 3)), Color(LAMP.lightened(0.3), a))
	var ring := clampf((p - 0.42) / 0.36, 0.0, 1.0)
	if ring > 0.0 and ring < 1.0:
		var rr := lerpf(40.0, 260.0, _smooth(ring))
		_intro_fx.draw_arc(c + Vector2(0, -50), rr, 0.0, TAU, 64, Color(Color("fff1c4"), 0.75 * (1.0 - ring)), 3.0 * (1.0 - ring) + 1.0)
		_intro_fx.draw_arc(c + Vector2(0, -50), rr * 0.82, 0.0, TAU, 64, Color(Color("8fe07a"), 0.45 * (1.0 - ring)), 2.0)


# ---------------------------------------------------------------- listas (refeitas a cada mudança)

func _fill() -> void:
	for c in _list_host.get_children():
		_list_host.remove_child(c)
		c.queue_free()
	rows.clear()
	if tab == "shop":
		_fill_shop()
	else:
		_fill_bag()
	_restore_focus.call_deferred()


func _fill_shop() -> void:
	var col := _scroll_list(Rect2(Vector2.ZERO, _list_host.size))
	col.add_child(_head("OBJETOS"))
	for id in KecleonShop.order:
		var it := KecleonShop.item(id)
		var held := KecleonShop.count(_save(), id)
		var row := _row(id, UiIcons.stat_icon(id), str(it.get("name", id)).to_upper(), "[color=#%s]%s[/color]" % [UiStyle.MUTED.to_html(false), UiStyle.esc(str(it.get("desc", "")))], held, KecleonShop.item_price(id), KecleonShop.block_reason(_save(), id, _owned()))
		col.add_child(row)
	col.add_child(_head("MTS DE HOJE"))
	var partner := _partner()
	for id in KecleonShop.daily_tms(_save()):
		var m := KecleonShop.move_info(id)
		var typ := str(m.get("type", "normal"))
		var why := KecleonShop.block_reason(_save(), "tm:" + id, _owned())
		var note := ""
		if KecleonShop.can_learn(_save(), partner, id):
			note = "[color=#%s]%s pode aprender[/color]" % [UiStyle.GOLD.to_html(false), UiStyle.esc(_name(partner))]
		elif KecleonShop.taught(_save(), partner).has(id) or KecleonShop.natural(partner, id):
			note = "%s já sabe" % UiStyle.esc(_name(partner))
		else:
			var n := KecleonShop.learners(_save(), _owned(), id).size()
			note = "%d dos seus aprende%s" % [n, "m" if n != 1 else ""] if n > 0 else "Nenhum dos seus aprende"
		var bought := KecleonShop.bought_today(_save(), id) >= KecleonShop.tm_daily_limit
		if bought:
			note = "[color=#%s]Comprada hoje: volta amanhã[/color]" % UiStyle.GOLD.to_html(false)
		elif why != "" and why != "Moedas insuficientes.":
			note = "[color=#%s]%s[/color]" % [UiStyle.RED.to_html(false), UiStyle.esc(why)]
		var sub := "[color=#%s]%s · %s[/color]   %s" % [UiIcons.type_color(typ).lightened(0.25).to_html(false), MoveText.type_name(typ).to_upper(), MoveText.kind_name(str(m.get("kind", ""))), note]
		col.add_child(_row("tm:" + id, UiIcons.emblem(typ, str(m.get("kind", ""))), "MT " + str(m.get("name", id)).to_upper(), sub,
			KecleonShop.tm_count(_save(), id), KecleonShop.tm_price(id), why, bought))


func _fill_bag() -> void:
	var items: Array[String] = []
	if KecleonShop.count(_save(), "mint") > 0:
		items.append("mint")
	for id in KecleonShop.bag_tms(_save()):
		items.append("tm:" + id)
	if items.is_empty():
		var empty := UiStyle.label("Sua Mochila está vazia. Compre MTs e Mentas na aba LOJA (Q / E).", UiStyle.regular, 12, UiStyle.MUTED, true)
		empty.position = Vector2(8, 16)
		empty.size = Vector2(_list_host.size.x - 16, 60)
		_list_host.add_child(empty)
		return
	if bag_pick != "" and not items.has(bag_pick):
		bag_pick = ""
	var left := _scroll_list(Rect2(0, 0, BAG_W, _list_host.size.y))
	left.add_child(_head("MOCHILA"))
	for key in items:
		left.add_child(_bag_row(key))
	var right_rect := Rect2(_list_host.size.x - TARGET_W, 0, TARGET_W, _list_host.size.y)
	var split := ColorRect.new()
	split.color = UiStyle.EDGE
	split.position = Vector2(BAG_W + 6, 0)
	split.size = Vector2(2, _list_host.size.y)
	_list_host.add_child(split)
	if bag_pick == "":
		var hint := UiStyle.label("Escolha um objeto da Mochila para usar.", UiStyle.regular, 11, UiStyle.MUTED, true)
		hint.position = right_rect.position + Vector2(4, 24)
		hint.size = Vector2(TARGET_W - 8, 40)
		_list_host.add_child(hint)
		return
	if bag_pick == "mint" and mint_dex > 0:
		_fill_natures(right_rect)
		return
	var col := _scroll_list(right_rect)
	if bag_pick == "mint":
		col.add_child(_head("MENTA: DE QUEM TROCAR A NATUREZA?"))
		for dex in _lines(_owned()):
			var nat := Natures.of_save(_save(), dex)
			col.add_child(_mon_row(dex, "%s · %s" % [str(Natures.info(nat)["name"]), Natures.effect_text(nat)], true))
		return
	var id := bag_pick.substr(3)
	col.add_child(_head("ENSINAR %s A:" % str(KecleonShop.move_info(id).get("name", id)).to_upper()))
	var who := KecleonShop.learners(_save(), _owned(), id)
	for dex in who:
		col.add_child(_mon_row(dex, "Aprende: o golpe vale para a linha toda.", true))
	var knows: Array[String] = []
	for v: Variant in _owned():
		var dex := int(v)
		if KecleonShop.taught(_save(), dex).has(id) and not knows.has(_name(dex)):
			knows.append(_name(dex))
	if who.is_empty():
		var none := UiStyle.label("Nenhum Pokémon seu pode aprender esta MT agora.", UiStyle.regular, 11, UiStyle.MUTED, true)
		none.custom_minimum_size = Vector2(TARGET_W - 20, 0)
		col.add_child(none)
	if not knows.is_empty():
		var k := UiStyle.label("Já sabem: " + ", ".join(knows), UiStyle.regular, 10, UiStyle.MUTED, true)
		k.custom_minimum_size = Vector2(TARGET_W - 20, 0)
		col.add_child(k)


## Menta escolhida para `mint_dex`: as 25 naturezas em duas colunas (a de agora apagada).
func _fill_natures(r: Rect2) -> void:
	var head := _head("NATUREZA NOVA DE %s (ESC VOLTA)" % _name(mint_dex).to_upper())
	head.position = r.position
	head.size = Vector2(r.size.x, 16)
	_list_host.add_child(head)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.position = r.position + Vector2(0, 22)
	grid.size = Vector2(r.size.x, r.size.y - 22)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 3)
	_list_host.add_child(grid)
	var cur := Natures.of_save(_save(), mint_dex)
	var ids: Array[String] = []
	for i in Natures.count():
		ids.append(str(Natures._list[i]["id"]))
	for id in ids:
		var b := _plain_button(Vector2((r.size.x - 6.0) * 0.5, 40))
		b.name = "Nat_" + id
		var n := Natures.info(id)
		var nm := UiStyle.label(str(n["name"]).to_upper(), UiStyle.bold, 11, UiStyle.TEXT)
		nm.position = Vector2(8, 2)
		b.add_child(nm)
		var fx := UiStyle.label(_nature_short(id), UiStyle.regular, 9, UiStyle.MUTED)
		fx.position = Vector2(8, 17)
		fx.clip_text = true
		fx.size = Vector2(b.custom_minimum_size.x - 12, 12)
		# Fora da árvore o mínimo do Label ainda é o do texto inteiro e o size não encolhe: de novo depois de entrar.
		fx.set_deferred("size", Vector2(b.custom_minimum_size.x - 12, 12))
		b.add_child(fx)
		if id == cur:
			b.disabled = true
			b.modulate = Color(1, 1, 1, 0.45)
			nm.text += " (ATUAL)"
		b.pressed.connect(use_mint.bind(id))
		grid.add_child(b)
		rows["nat:" + id] = b


# ---------------------------------------------------------------- peças das listas

func _scroll_list(r: Rect2) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.position = r.position
	sc.size = r.size
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.follow_focus = true
	_list_host.add_child(sc)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(col)
	return col


func _head(text: String) -> Label:
	var l := UiStyle.label(text, UiStyle.bold, 10, UiStyle.MUTED)
	l.custom_minimum_size = Vector2(0, 16)
	return l


func _plain_button(min_size: Vector2) -> Button:
	var b := Button.new()
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_ALL
	b.clip_contents = true
	for state in ["normal", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, UiStyle.box(UiStyle.PANEL_HI, UiStyle.EDGE, 1, 0))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color("23402b"), UiStyle.EDGE_HI, 1, 0))
	b.add_theme_stylebox_override("focus", UiStyle.box(Color(0, 0, 0, 0), Color.WHITE, 2, 0))
	return b


func _icon(tex: Texture2D, at: Vector2, side: float) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_SCALE
	t.position = at
	t.size = Vector2(side, side)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


## Linha da loja: ícone, nome, linha de baixo (BBCode), quantas tem e a placa de preço. `why` = por que não compra;
## `bought` = MT já comprada hoje: a placa vira o selo "COMPRADA" (limite de 1 por dia).
func _row(key: String, tex: Texture2D, title: String, sub: String, held: int, price: int, why: String, bought := false) -> Button:
	var b := _plain_button(ROW)
	b.name = "Linha_" + key.replace(":", "_")
	b.tooltip_text = why
	b.add_child(_icon(tex, Vector2(9, 9), 36))
	var t := UiStyle.label(title, UiStyle.bold, 13, UiStyle.TEXT)
	t.position = Vector2(56, 7)
	t.clip_text = true
	t.size = Vector2(ROW.x - 56 - 240, 18)
	# Fora da árvore o mínimo do Label ainda é o do texto inteiro e o size não encolhe: de novo depois de entrar.
	t.set_deferred("size", Vector2(ROW.x - 56 - 240, 18))
	b.add_child(t)
	var s := UiStyle.rich(10)
	s.autowrap_mode = TextServer.AUTOWRAP_OFF
	s.fit_content = false
	s.clip_contents = true
	s.position = Vector2(56, 29)
	s.size = Vector2(ROW.x - 56 - 116, 18)
	s.text = sub
	b.add_child(s)
	if held > 0:
		var h := UiStyle.label("×%d NA MOCHILA" % held, UiStyle.bold, 9, UiStyle.GOLD)
		h.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		h.position = Vector2(ROW.x - 236, 9)
		h.size = Vector2(120, 14)
		b.add_child(h)
	var plate := Panel.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var rich := int(_save().get("coins", 0)) >= price
	plate.add_theme_stylebox_override("panel", UiStyle.box(Color("3a2a16") if why == "" else Color("221a12"), COIN_GOLD if why == "" else UiStyle.EDGE, 2, 0))
	plate.position = Vector2(ROW.x - 104, 11)
	plate.size = Vector2(94, 32)
	b.add_child(plate)
	if bought:
		plate.name = "SeloComprada"
		plate.add_theme_stylebox_override("panel", UiStyle.box(Color("2a2214"), Color(UiStyle.GOLD, 0.7), 2, 0))
		var stamp := UiStyle.label("COMPRADA", UiStyle.bold, 11, UiStyle.GOLD)
		stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stamp.position = Vector2(4, 8)
		stamp.size = Vector2(86, 16)
		plate.add_child(stamp)
	else:
		plate.add_child(_icon(UiIcons.stat_icon("coin"), Vector2(8, 8), 16))
		var p := UiStyle.label(UiStyle.thousands(price), UiStyle.bold, 14, COIN_GOLD if rich else UiStyle.RED)
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		p.position = Vector2(28, 7)
		p.size = Vector2(58, 18)
		plate.add_child(p)
	if why != "":
		b.modulate = Color(1, 1, 1, 0.62)
	b.pressed.connect(buy.bind(key))
	b.focus_entered.connect(func() -> void: _last_focus = key)
	rows[key] = b
	return b


func _bag_row(key: String) -> Button:
	var b := _plain_button(Vector2(BAG_W - 12, 46))
	b.name = "Bolsa_" + key.replace(":", "_")
	var on := key == bag_pick
	if on:
		for state in ["normal", "pressed", "hover"]:
			b.add_theme_stylebox_override(state, UiStyle.box(Color("3a2a16"), UiStyle.GOLD, 2, 0))
	var tex: Texture2D
	var title := ""
	var n := 0
	if key == "mint":
		tex = UiIcons.stat_icon("mint")
		title = "MENTA"
		n = KecleonShop.count(_save(), "mint")
	else:
		var id := key.substr(3)
		var m := KecleonShop.move_info(id)
		tex = UiIcons.emblem(str(m.get("type", "normal")), str(m.get("kind", "")))
		title = "MT " + str(m.get("name", id)).to_upper()
		n = KecleonShop.tm_count(_save(), id)
	b.add_child(_icon(tex, Vector2(7, 7), 32))
	var t := UiStyle.label(title, UiStyle.bold, 11, UiStyle.GOLD if on else UiStyle.TEXT)
	t.position = Vector2(46, 6)
	t.clip_text = true
	t.size = Vector2(BAG_W - 70, 16)
	# Fora da árvore o mínimo do Label ainda é o do texto inteiro e o size não encolhe: de novo depois de entrar.
	t.set_deferred("size", Vector2(BAG_W - 70, 16))
	b.add_child(t)
	var c := UiStyle.label("×%d" % n, UiStyle.regular, 10, UiStyle.MUTED)
	c.position = Vector2(46, 24)
	b.add_child(c)
	b.pressed.connect(pick_bag.bind(key))
	b.focus_entered.connect(func() -> void: _last_focus = key)
	rows[key] = b
	return b


func _mon_row(dex: int, note: String, usable: bool) -> Button:
	var b := _plain_button(Vector2(TARGET_W - 14, 46))
	b.name = "Mon_%d" % dex
	var mon := Stats.mon_of(dex)
	var t := UiStyle.label(_name(dex).to_upper(), UiStyle.bold, 11, UiStyle.TEXT)
	t.position = Vector2(10, 5)
	b.add_child(t)
	var x := 10.0 + t.get_minimum_size().x + 8.0
	for ty: Variant in mon.get("types", []):
		b.add_child(_icon(UiIcons.type_tag(str(ty)), Vector2(x, 6), 12))
		x += 15.0
	if dex == _partner():
		var p := UiStyle.label("PARCEIRO", UiStyle.bold, 8, UiStyle.GOLD)
		p.position = Vector2(x + 4, 8)
		b.add_child(p)
	var s := UiStyle.label(note, UiStyle.regular, 9, UiStyle.MUTED)
	s.position = Vector2(10, 22)
	s.clip_text = true
	s.size = Vector2(TARGET_W - 34, 14)
	# Fora da árvore o mínimo do Label ainda é o do texto inteiro e o size não encolhe: de novo depois de entrar.
	s.set_deferred("size", Vector2(TARGET_W - 34, 14))
	b.add_child(s)
	b.disabled = not usable
	b.pressed.connect(use_on.bind(dex))
	b.focus_entered.connect(func() -> void: _last_focus = "mon:%d" % dex)
	rows["mon:%d" % dex] = b
	return b


func _restore_focus() -> void:
	if not is_visible_in_tree():
		return
	var b: Button = rows.get(_last_focus)
	if b and not b.disabled:
		b.grab_focus()
		return
	_focus_first()


func _focus_first() -> void:
	if not is_visible_in_tree():
		return
	# Menta com Pokémon escolhido: a primeira natureza livre; senão a primeira linha da coluna da direita (Mochila com
	# objeto escolhido) ou da lista.
	for key: String in rows.keys():
		var b := rows[key] as Button
		if b.disabled:
			continue
		if mint_dex > 0 and not key.begins_with("nat:"):
			continue
		if mint_dex <= 0 and tab == "bag" and bag_pick != "" and not key.begins_with("mon:"):
			continue
		b.grab_focus()
		return


# ---------------------------------------------------------------- dados

func _save() -> Dictionary:
	var s := get_node_or_null("/root/SaveGame")
	return s.call("data") if s else {}


func _commit(event: Dictionary) -> void:
	var s := get_node_or_null("/root/SaveGame")
	if s:
		s.call("economy_event", event)
		s.call("save_file")


func _owned() -> Array:
	var cfg := get_node_or_null("/root/RunConfig")
	return cfg.owned if cfg else [4]


func _partner() -> int:
	var cfg := get_node_or_null("/root/RunConfig")
	return int(cfg.dex) if cfg else 4


## Um Pokémon por linha evolutiva (o mais evoluído que o jogador tem), o parceiro primeiro.
func _lines(owned: Array) -> Array[int]:
	var best := {}
	for v: Variant in owned:
		var dex := int(v)
		var root := Natures.root_of(dex)
		if not best.has(root) or dex == _partner() or (int(best[root]) != _partner() and dex > int(best[root])):
			best[root] = dex
	var out: Array[int] = []
	for root: Variant in best.keys():
		out.append(int(best[root]))
	out.sort()
	var p := _partner()
	if out.has(p):
		out.erase(p)
		out.push_front(p)
	return out


func _name(dex: int) -> String:
	return str(Stats.mon_of(dex).get("name", "#%d" % dex))


func _move_name(id: String) -> String:
	return str(KecleonShop.move_info(id).get("name", id))


## "+10% DEF.ESP -10% AT.ESP" (cabe no botão da natureza; Natures.effect_text é longo demais) ou "NEUTRA".
static func _nature_short(id: String) -> String:
	const SHORT := {"pa": "ATAQUE", "sa": "AT.ESP", "df": "DEFESA", "sd": "DEF.ESP", "spd": "VELOC."}
	var n := Natures.info(id)
	if str(n.get("up", "")) == "":
		return "NEUTRA: NADA MUDA"
	var pct := roundi(Natures.mul * 100.0)
	return "+%d%% %s  -%d%% %s" % [pct, SHORT[str(n["up"])], pct, SHORT[str(n["down"])]]


static func _span(secs: int) -> String:
	var h := secs / 3600
	var m := (secs % 3600) / 60
	return "%d h %02d min" % [h, m] if h > 0 else "%d min" % maxi(1, m)
