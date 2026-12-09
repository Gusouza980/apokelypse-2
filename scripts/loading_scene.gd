class_name LoadingScene
extends Control

## Parte visual da tela de loading da run (plano 2026-12-03-loading-pikachu). O RunLoader orquestra o
## carregamento e só passa o progresso real (set_progress); aqui o Pikachu solta o Choque do Trovão numa
## bateria grande e a carga mostrada sobe em direção ao progresso real com easing, sem passar dele e sem
## recuar. No 100% a bateria completa com um clarão (is_finished avisa quando o pico passou).
## Toda a animação anda num relógio próprio com passo limitado, para retomar sem salto depois dos
## quadros que o carregamento trava (~200 ms na troca de cena e no atlas da horda).
##
## Grade: esta tela usa 4 px de tela por px de arte (o mundo usa 2): a cena é pequena e precisa ler em
## ~1 s, então os pixels ficam maiores (desvio registrado no plano).

const ART_PX := 4.0
const BASE := Vector2(1280, 720)
const PIKACHU := 25
const GROUND_Y := 132.0 ## linha do chão, px de arte
const PIKA_FEET := Vector2(90, 132)
const CHEEK := Vector2(8, -12) ## bochechas em relação aos pés (Pikachu virado para a direita), px de arte
const FACING := 2 ## direita (PmdSprite: 0 baixo, 2 direita)
const FACING_DONE := 1 ## baixo-direita: de frente para a tela, ainda de olho na bateria
const BATTERY_AT := Vector2(141, 84) ## canto da textura da bateria, px de arte
const BOLT_RECT := Rect2(76, 64, 78, 72) ## área dos raios e faíscas, px de arte
## Suavização da carga: aproxima-se do real em ~1/EASE s, com velocidade mínima para fechar o 100%.
const EASE := 16.0
const MIN_SPEED := 2.2
const MAX_DT := 1.0 / 30.0
## Clarão da bateria completa: sobe em FLASH_UP s e apaga em FLASH_DOWN s; o loader espera FLASH_HOLD (o
## auge) e o resto do clarão acontece durante o fade de saída.
const FLASH_UP := 0.06
const FLASH_DOWN := 0.45
const FLASH_HOLD := 0.06
## Raio de pixel art ao lado do logotipo (Y amarelo, W claro, O sombra).
const BOLT_ICON: Array[String] = [
	"....OYYY",
	"...OYYW.",
	"..OYYW..",
	".OYYW...",
	"OYYYYYYY",
	"....OYW.",
	"...OYW..",
	"..OYW...",
	"..OW....",
	".OW.....",
	".W......",
]
const BOLT_INK := {"Y": Color("#ffd21a"), "W": Color("#fff36a"), "O": Color("#c48a00")}
const LOGO_BOLT_X := 312.0 ## distância do centro do logotipo até cada raio, px de tela
## Ritmo do Pikachu: dois Choques do Trovão (Shoot) e uma carga (Charge).
const SHOTS_PER_CHARGE := 2

var _target := 0.0
var _shown := 0.0
var _clock := 0.0
var _lit := 0
var _pop_at := -9.0
var _done_at := -1.0
var _shots := 0
var _last_prog := 0.0
var _was_charging := false
var _pct_shown := -1

var _stage: Control
var _backdrop: ColorRect
var _battery: Sprite2D
var _bolt: ColorRect
var _logo: Label
var _pct: Label
var _step: Label
var _pika: PmdSprite
var _back_mat: ShaderMaterial
var _battery_mat: ShaderMaterial
var _bolt_mat: ShaderMaterial
var _logo_mat: ShaderMaterial

static var _pika_book: Dictionary = {}
static var _bolt_tex: ImageTexture


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _ready() -> void:
	_backdrop = ColorRect.new()
	_backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	_back_mat = _material("res://shaders/loading_backdrop.gdshader")
	_backdrop.material = _back_mat
	_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_backdrop)
	_back_mat.set_shader_parameter(&"art", ART_PX)
	_back_mat.set_shader_parameter(&"ground_y", GROUND_Y)
	_back_mat.set_shader_parameter(&"pika_pos", PIKA_FEET)
	var body := Vector2(BatteryPainter.BODY.position) + BATTERY_AT
	_back_mat.set_shader_parameter(&"battery_span", Vector2(body.x, body.x + float(BatteryPainter.BODY.size.x)))
	_back_mat.set_shader_parameter(&"glow_pos", body + Vector2(BatteryPainter.BODY.size) * 0.5)
	var nub := BATTERY_AT + Vector2(BatteryPainter.NUB.end.x, BatteryPainter.NUB.position.y + BatteryPainter.NUB.size.y / 2)
	_back_mat.set_shader_parameter(&"nub", nub)

	# Palco de 1280x720 no centro: as peças ficam em posições fixas da composição.
	_stage = Control.new()
	_stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage.anchor_left = 0.5
	_stage.anchor_top = 0.5
	_stage.anchor_right = 0.5
	_stage.anchor_bottom = 0.5
	_stage.offset_left = -BASE.x * 0.5
	_stage.offset_top = -BASE.y * 0.5
	_stage.offset_right = BASE.x * 0.5
	_stage.offset_bottom = BASE.y * 0.5
	add_child(_stage)
	_add_logo()
	_add_battery()
	_add_pikachu()
	_add_bolt()
	_pct = _text("", UiStyle.bold, 32, UiStyle.GOLD, 8)
	_pct.position = (BATTERY_AT + Vector2(BatteryPainter.BODY.get_center().x, -2)) * ART_PX - Vector2(80, 40)
	_pct.size = Vector2(160, 40)
	_add_step()
	resized.connect(_layout)
	_layout()
	_apply()


func _material(path: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(path) as Shader
	return m


func _text(text: String, font: Font, size_px: int, color: Color, outline: int) -> Label:
	var l := UiStyle.label(text, font, size_px, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_constant_override("outline_size", outline)
	l.add_theme_color_override("font_outline_color", Color("0a0f12"))
	_stage.add_child(l)
	return l


func _add_logo() -> void:
	_logo = _text("APOKELYPSE", UiStyle.bold, 64, UiStyle.GOLD, 14)
	_logo.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_logo.add_theme_constant_override("shadow_offset_x", 0)
	_logo.add_theme_constant_override("shadow_offset_y", 6)
	_logo.add_theme_constant_override("shadow_outline_size", 14)
	_logo.position = Vector2(0, 66)
	_logo.size = Vector2(BASE.x, 90)
	_logo_mat = _material("res://shaders/loading_logo.gdshader")
	_logo_mat.set_shader_parameter(&"width", BASE.x)
	_logo_mat.set_shader_parameter(&"height", 90.0)
	_logo.material = _logo_mat
	_add_logo_bolts()


## Raios de pixel art dos dois lados do logotipo (o da direita espelhado).
func _add_logo_bolts() -> void:
	var tex := _bolt_icon()
	for side in 2:
		var icon := Sprite2D.new()
		icon.texture = tex
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.scale = Vector2(ART_PX, ART_PX)
		icon.flip_h = side == 1
		icon.position = Vector2(BASE.x * 0.5 + (LOGO_BOLT_X if side == 1 else -LOGO_BOLT_X), _logo.position.y + 46.0)
		_stage.add_child(icon)


static func _bolt_icon() -> ImageTexture:
	if _bolt_tex != null:
		return _bolt_tex
	var w := BOLT_ICON[0].length() + 2
	var h := BOLT_ICON.size() + 2
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in BOLT_ICON.size():
		for x in BOLT_ICON[y].length():
			var ch := BOLT_ICON[y][x]
			if ch != ".":
				img.set_pixel(x + 1, y + 1, BOLT_INK[ch])
	# Contorno escuro de 1 px (8 vizinhos), como o resto da pixel art do jogo.
	var src := img.duplicate() as Image
	for y in h:
		for x in w:
			if src.get_pixel(x, y).a > 0.0:
				continue
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and ny >= 0 and nx < w and ny < h and src.get_pixel(nx, ny).a > 0.0:
						img.set_pixel(x, y, BatteryPainter.OUTLINE)
	_bolt_tex = ImageTexture.create_from_image(img)
	return _bolt_tex


## Texto da etapa numa plaquinha escura de borda reta, embaixo da cena.
func _add_step() -> void:
	var row := CenterContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.position = Vector2(0, (GROUND_Y + 14.0) * ART_PX)
	row.size = Vector2(BASE.x, 48)
	_stage.add_child(row)
	var plate := PanelContainer.new()
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.03, 0.06, 0.045, 0.88)
	box.border_color = UiStyle.EDGE_HI
	box.set_border_width_all(2)
	box.content_margin_left = 18
	box.content_margin_right = 18
	box.content_margin_top = 8
	box.content_margin_bottom = 8
	plate.add_theme_stylebox_override("panel", box)
	row.add_child(plate)
	_step = UiStyle.label("", UiStyle.regular, 16, UiStyle.TEXT)
	_step.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_step.custom_minimum_size = Vector2(300, 0)
	plate.add_child(_step)


func _add_battery() -> void:
	_battery = Sprite2D.new()
	_battery.texture = BatteryPainter.texture()
	_battery.centered = false
	_battery.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_battery.scale = Vector2(ART_PX, ART_PX)
	_battery.position = BATTERY_AT * ART_PX
	_battery_mat = _material("res://shaders/loading_battery.gdshader")
	_battery_mat.set_shader_parameter(&"cells", BatteryPainter.CELLS)
	_battery_mat.set_shader_parameter(&"cell_origin", Vector2(BatteryPainter.CELL_ORIGIN))
	_battery_mat.set_shader_parameter(&"cell_size", Vector2(BatteryPainter.CELL_SIZE))
	_battery_mat.set_shader_parameter(&"cell_step", float(BatteryPainter.CELL_STEP))
	var g := BatteryPainter.GLASS
	_battery_mat.set_shader_parameter(&"glass", Vector4(g.position.x, g.position.y, g.size.x, g.size.y))
	_battery_mat.set_shader_parameter(&"arc_span", Vector2(14.0, float(BatteryPainter.CAP_R.end.x - 2)))
	_battery.material = _battery_mat
	_stage.add_child(_battery)


## Sempre o Pikachu (dex 25), não o parceiro da run: é o mascote da tela.
func _add_pikachu() -> void:
	if _pika_book.is_empty():
		var meta: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/sprites_meta.json"))
		if meta is Dictionary:
			_pika_book = (meta as Dictionary).get(str(PIKACHU), {})
	var at := Node2D.new()
	at.position = PIKA_FEET * ART_PX
	# PmdSprite desenha a 2 px por px de arte; o pai em 2x leva aos 4 px desta tela.
	at.scale = Vector2(ART_PX / PmdSprite.ART, ART_PX / PmdSprite.ART)
	_stage.add_child(at)
	_pika = PmdSprite.new()
	_pika.facing = FACING
	at.add_child(_pika)
	_pika.use_line(PIKACHU, _pika_book)
	_pika.loop("Shoot")


func _add_bolt() -> void:
	_bolt = ColorRect.new()
	_bolt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bolt.position = BOLT_RECT.position * ART_PX
	_bolt.size = BOLT_RECT.size * ART_PX
	_bolt_mat = _material("res://shaders/loading_bolt.gdshader")
	_bolt_mat.set_shader_parameter(&"rect_size", _bolt.size)
	_bolt_mat.set_shader_parameter(&"art", ART_PX)
	_bolt_mat.set_shader_parameter(&"from", PIKA_FEET + CHEEK - BOLT_RECT.position)
	_bolt_mat.set_shader_parameter(&"to", BATTERY_AT + Vector2(BatteryPainter.TIP) - BOLT_RECT.position)
	_bolt_mat.set_shader_parameter(&"ground", GROUND_Y - BOLT_RECT.position.y)
	_bolt.material = _bolt_mat
	_stage.add_child(_bolt)


func _layout() -> void:
	_back_mat.set_shader_parameter(&"rect_size", size)
	_back_mat.set_shader_parameter(&"origin", ((size - BASE) * 0.5 / ART_PX).floor())


## Progresso real (0..1) e o texto da etapa. A carga mostrada segue sozinha em _process.
func set_progress(value: float, text: String) -> void:
	_target = maxf(_target, clampf(value, 0.0, 1.0))
	if _step != null and _step.text != text:
		_step.text = text


## Carga que a bateria mostra (0..1).
func charge() -> float:
	return _shown


## Bateria cheia e o clarão já no auge: a tela pode começar a sumir.
func is_finished() -> bool:
	return _done_at >= 0.0 and _clock - _done_at >= FLASH_HOLD


func _process(delta: float) -> void:
	step(delta)


## Um passo da animação (público para as verificações avançarem o tempo sem esperar quadros).
func step(delta: float) -> void:
	var dt := minf(delta, MAX_DT)
	_clock += dt
	var gap := _target - _shown
	if gap > 0.0:
		_shown = minf(_target, _shown + maxf(gap * (1.0 - exp(-EASE * dt)), MIN_SPEED * dt))
	var lit := int(floor(_shown * float(BatteryPainter.CELLS) + 0.0001))
	if lit > _lit:
		_lit = lit
		_pop_at = _clock
	if _shown >= 1.0 and _done_at < 0.0:
		_done_at = _clock
		_step.add_theme_color_override("font_color", UiStyle.GOLD)
		# Missão cumprida: o Pikachu se vira para quem joga e fica parado (Idle).
		_pika.facing = FACING_DONE
		_pika.play("Idle", 1.0)
		_pika.loop("Idle")
	_animate_pikachu(dt)
	_apply()


## Shoot em laço com uma Charge a cada SHOTS_PER_CHARGE disparos; o raio acompanha a pose.
func _animate_pikachu(dt: float) -> void:
	_pika.advance(dt)
	if _done_at >= 0.0:
		return
	var prog := _pika.progress()
	var charging := _pika.is_busy()
	if _was_charging and not charging:
		_last_prog = 0.0 # a Charge acabou e o Shoot recomeçou: não conta como disparo
	_was_charging = charging
	if not charging and prog < _last_prog:
		_shots += 1
		if _shots % SHOTS_PER_CHARGE == 0:
			_pika.play("Charge", 1.0)
			_was_charging = true
			prog = 0.0
	_last_prog = prog


func _apply() -> void:
	var flash := 0.0
	if _done_at >= 0.0:
		var age := _clock - _done_at
		flash = age / FLASH_UP if age < FLASH_UP else maxf(0.0, 1.0 - (age - FLASH_UP) / FLASH_DOWN)
	var power := 0.0
	var cheek := 0.0
	if _done_at < 0.0:
		if _pika.is_busy():
			power = 0.35
			cheek = 1.0
		else:
			power = 0.45 if _last_prog < 0.3 else 1.0
	else:
		cheek = maxf(0.0, 1.0 - (_clock - _done_at) * 2.0)
	_back_mat.set_shader_parameter(&"clock", _clock)
	_back_mat.set_shader_parameter(&"charge", _shown)
	_back_mat.set_shader_parameter(&"flash", flash)
	_battery_mat.set_shader_parameter(&"clock", _clock)
	_battery_mat.set_shader_parameter(&"charge", _shown)
	_battery_mat.set_shader_parameter(&"flash", flash)
	_battery_mat.set_shader_parameter(&"pop_cell", _lit - 1)
	_battery_mat.set_shader_parameter(&"pop_age", _clock - _pop_at)
	_bolt_mat.set_shader_parameter(&"clock", _clock)
	_bolt_mat.set_shader_parameter(&"power", power)
	_bolt_mat.set_shader_parameter(&"cheek", cheek)
	_bolt_mat.set_shader_parameter(&"sparks", 1.0 if power > 0.0 else 0.0)
	_logo_mat.set_shader_parameter(&"clock", _clock)
	_logo_mat.set_shader_parameter(&"flash", flash)
	var pct := int(floor(_shown * 100.0 + 0.0001))
	if pct != _pct_shown:
		_pct_shown = pct
		_pct.text = str(pct) + "%"
