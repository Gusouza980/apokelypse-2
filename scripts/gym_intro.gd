class_name GymIntro
extends Control

## Cartão de apresentação do líder (plano docs/plans/2026-12-09-kanto.md, fatia K3). O jogo fica parado enquanto ele
## está na tela (`Gyms.intro_s` s; Enter/A/Esc pula depois de SKIP_AFTER s). Composição em 1280 × 720 escalada para a
## janela: faixa diagonal na cor do tipo que corta a tela, o retrato do líder entrando pela esquerda sobre um brilho da
## cor do tipo, e à direita o nome, o título, o chip do tipo, a equipe, a arena e a dica de contra-tipo (chips nas cores
## dos tipos que acertam o líder em cheio). Peça única de UI.

signal finished

const STAGE := Vector2(1280, 720)
const SKIP_AFTER := 0.8
const IN_T := 0.45
const OUT_T := 0.35

var gym: Gyms.Gym
var _t := 0.0
var _len := 3.8
var _on := false
var _portrait: Texture2D
var _type_col := Color("b8a06a")
var _counters: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func play(g: Gyms.Gym) -> void:
	gym = g
	_len = Gyms.intro_s
	_t = 0.0
	_on = true
	visible = true
	_portrait = load(g.portrait) as Texture2D if g.portrait != "" and ResourceLoader.exists(g.portrait) else null
	_type_col = UiIcons.type_color(g.badge_type)
	_counters = Gyms.counter_types(g.badge_type)
	_fit()
	queue_redraw()


func playing() -> bool:
	return _on


## Pula para o fim (checks e tecla).
func skip() -> void:
	if _on:
		_t = maxf(_t, _len - OUT_T)


func _unhandled_input(event: InputEvent) -> void:
	if not _on or _t < SKIP_AFTER:
		return
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		skip()
		get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if not _on:
		return
	_fit()
	_t += delta
	queue_redraw()
	if _t >= _len:
		_on = false
		visible = false
		finished.emit()


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size


func _ease(x: float) -> float:
	var u := clampf(x, 0.0, 1.0)
	return 1.0 - pow(1.0 - u, 3.0)


func _draw() -> void:
	if gym == null:
		return
	var view := size
	var k := minf(view.x / STAGE.x, view.y / STAGE.y)
	var off := (view - STAGE * k) * 0.5
	var fade_in := _ease(_t / IN_T)
	var fade_out := 1.0 - clampf((_t - (_len - OUT_T)) / OUT_T, 0.0, 1.0)
	var a := fade_in * fade_out
	# Fundo: escurece a arena montada atrás.
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.025, 0.02, 0.78 * a))
	draw_set_transform(off, 0.0, Vector2(k, k))
	# Faixa diagonal na cor do tipo, entrando da direita.
	var slide := (1.0 - fade_in) * 900.0
	var band := PackedVector2Array([Vector2(380 + slide, 150), Vector2(1400 + slide, 110), Vector2(1400 + slide, 520), Vector2(300 + slide, 600)])
	draw_colored_polygon(band, Color(_type_col.darkened(0.55), 0.92 * a))
	var edge := PackedVector2Array([Vector2(380 + slide, 150), Vector2(1400 + slide, 110), Vector2(1400 + slide, 122), Vector2(378 + slide, 162)])
	draw_colored_polygon(edge, Color(_type_col, a))
	var edge2 := PackedVector2Array([Vector2(300 + slide, 600), Vector2(1400 + slide, 520), Vector2(1400 + slide, 532), Vector2(298 + slide, 612)])
	draw_colored_polygon(edge2, Color(_type_col, a))
	# Retrato: brilho da cor do tipo atrás e o líder entrando pela esquerda.
	var px := -260.0 * (1.0 - fade_in)
	for i in 6:
		var r := 300.0 - float(i) * 40.0
		draw_circle(Vector2(250 + px, 380), r, Color(_type_col, 0.05 * a * float(i + 1) / 6.0))
	if _portrait != null:
		var ps := Vector2(_portrait.get_size())
		var h := 640.0
		var w := ps.x * h / ps.y
		var rect := Rect2(Vector2(250 + px - w * 0.5, 720 - h - 10), Vector2(w, h))
		draw_texture_rect(_portrait, Rect2(rect.position + Vector2(10, 8), rect.size), false, Color(0, 0, 0, 0.45 * a))
		draw_texture_rect(_portrait, rect, false, Color(1, 1, 1, a))
	# Texto à direita.
	var tx := 520.0 + slide * 0.6
	var font: Font = UiStyle.bold
	var reg: Font = UiStyle.regular
	_text(font, Vector2(tx, 196), gym.title.to_upper(), 16, Color(UiStyle.MUTED, a))
	_text(font, Vector2(tx + 4, 280), gym.leader.to_upper(), 72, Color(0, 0, 0, 0.6 * a))
	_text(font, Vector2(tx, 276), gym.leader.to_upper(), 72, Color(UiStyle.TEXT, a))
	var cx := tx
	cx += _chip(Vector2(cx, 300), "TIPO " + Mastery.type_name(gym.badge_type).to_upper(), _type_col, a) + 12.0
	_chip(Vector2(cx, 300), gym.badge_name.to_upper(), Color(UiStyle.GOLD).darkened(0.35), a)
	if gym.quote != "":
		_text(reg, Vector2(tx, 366), "\"%s\"" % gym.quote, 16, Color(UiStyle.GOLD, a))
	_text(font, Vector2(tx, 410), "EQUIPE", 12, Color(UiStyle.MUTED, a))
	_text(reg, Vector2(tx + 96, 410), gym.team_text(), 14, Color(UiStyle.TEXT, a))
	_text(font, Vector2(tx, 440), "ARENA", 12, Color(UiStyle.MUTED, a))
	_wrap(reg, Vector2(tx + 96, 440), gym.arena_text, 14, 620.0, Color(UiStyle.TEXT, a))
	_text(font, Vector2(tx, 512), "DICA", 12, Color(UiStyle.MUTED, a))
	_text(reg, Vector2(tx + 96, 512), "golpes de", 14, Color(UiStyle.TEXT, a))
	var hx := tx + 96 + reg.get_string_size("golpes de ", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	for t in _counters:
		hx += _chip(Vector2(hx, 497), Mastery.type_name(t).to_upper(), UiIcons.type_color(t), a, 12) + 6.0
	draw_set_transform(Vector2.ZERO)


func _text(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _wrap(font: Font, at: Vector2, text: String, fs: int, width: float, col: Color) -> void:
	draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, fs, -1, col)


## Chip com texto branco; devolve a largura.
func _chip(at: Vector2, text: String, fill: Color, a: float, fs := 14) -> float:
	var font: Font = UiStyle.bold
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0
	var h := float(fs) + 10.0
	draw_rect(Rect2(at, Vector2(w, h)), Color(fill, a))
	draw_rect(Rect2(at, Vector2(w, h)), Color(0, 0, 0, 0.6 * a), false, 2.0)
	draw_string(font, at + Vector2(9, h - 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, a))
	return w
