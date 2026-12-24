class_name GymIntro
extends Control

## Cartão de apresentação do líder (plano docs/plans/2026-12-09-kanto.md, fatia K3). O jogo fica parado enquanto ele
## está na tela (`Gyms.intro_s` s; Enter/A/Esc pula depois de Kit.SKIP_AFTER s). Composição em 1280 × 720 escalada para a
## janela: faixa diagonal na cor do tipo que corta a tela, o retrato do líder entrando pela esquerda sobre um brilho da
## cor do tipo, e à direita o nome, o título, o chip do tipo, a equipe, a arena e a dica de contra-tipo (chips nas cores
## dos tipos que acertam o líder em cheio). Peça única de UI.
## Líder final (fatia K5g, `card` nos dados: Giovanni): o cartão dura mais e ganha drama — faixas pretas de cinema que
## fecham em cima e embaixo, o canhão de luz caindo sobre o retrato, poeira que cai pela tela, o selo vermelho com a faixa
## ("O ÚLTIMO LÍDER DE KANTO") batendo com um tranco, e as pokébolas da equipe acendendo uma a uma.

signal finished

const STAGE := Vector2(1280, 720)
const Kit := preload("res://scripts/cine_kit.gd")
const IN_T := 0.45
const OUT_T := 0.35

var gym: Gyms.Gym
var _t := 0.0
var _len := 3.8
var _on := false
var _portrait: Texture2D
var _type_col := Color("b8a06a")
var _counters: Array[String] = []
var _boss := false
var _band_fill := Color("52482f") ## fundo e fios da faixa (a cor do tipo; intro_paddock.gd troca)
var _band_edge := Color("b8a06a")
var _mon_card := false ## retrato = o próprio Pokémon (Liga e finais com lendário)
const STAMP_AT := 0.95 ## s em que o selo do líder final bate


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func play(g: Gyms.Gym) -> void:
	gym = g
	_len = g.card_s if g.card_s > 0.0 else Gyms.intro_s
	_boss = g.card_tag != ""
	_t = 0.0
	_on = true
	visible = true
	_portrait = load(g.portrait) as Texture2D if g.portrait != "" and ResourceLoader.exists(g.portrait) else null
	_mon_card = g.league_stage >= 0 or (g.legend and not g.trainer)
	if _mon_card:
		_portrait = HudKit.idle_portrait(g.team[-1].dex)
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_type_col = UiIcons.type_color(g.badge_type)
	_band_fill = _type_col.darkened(0.55)
	_band_edge = _type_col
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
	if not _on:
		return
	if Kit.wants_skip(event, _t):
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
	_draw_backdrop(view, a)
	if _boss:
		# O tranco do selo sacode o cartão por um instante.
		var kick := clampf(1.0 - (_t - STAMP_AT) / 0.35, 0.0, 1.0) if _t >= STAMP_AT else 0.0
		off += Vector2(sin(_t * 90.0), cos(_t * 77.0)) * 7.0 * kick * k
	draw_set_transform(off, 0.0, Vector2(k, k))
	if _boss:
		_draw_boss_back(a)
	# Faixa diagonal na cor do tipo, entrando da direita.
	var slide := (1.0 - fade_in) * 900.0
	var low := _rule_room()
	var band := PackedVector2Array([Vector2(380 + slide, 150), Vector2(1400 + slide, 110), Vector2(1400 + slide, 520 + low), Vector2(300 + slide, 600 + low)])
	draw_colored_polygon(band, Color(_band_fill, 0.92 * a))
	var edge := PackedVector2Array([Vector2(380 + slide, 150), Vector2(1400 + slide, 110), Vector2(1400 + slide, 122), Vector2(378 + slide, 162)])
	draw_colored_polygon(edge, Color(_band_edge, a))
	var edge2 := PackedVector2Array([Vector2(300 + slide, 600 + low), Vector2(1400 + slide, 520 + low), Vector2(1400 + slide, 532 + low), Vector2(298 + slide, 612 + low)])
	draw_colored_polygon(edge2, Color(_band_edge, a))
	# Retrato: brilho da cor do tipo atrás e o líder entrando pela esquerda.
	var px := -260.0 * (1.0 - fade_in)
	for i in 6:
		var r := 300.0 - float(i) * 40.0
		draw_circle(Vector2(250 + px, 380), r, Color(_type_col, 0.05 * a * float(i + 1) / 6.0))
	if _portrait != null:
		var ps := Vector2(_portrait.get_size())
		var h := 640.0
		if _mon_card:
			h = minf(448.0, 400.0 * ps.y / ps.x)
		var w := ps.x * h / ps.y
		var rect := Rect2(Vector2(250 + px - w * 0.5, 720 - h - 10), Vector2(w, h))
		if _mon_card:
			rect.position.y = 380.0 - h * 0.5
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
	if gym.badge_name != "":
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
	if gym.league_stage >= 0:
		var bonus := roundi(gym.team[0].bar_bonus * 100.0)
		var head := "Golpes fixos por Pokémon" if not gym.team[0].kit.is_empty() else "Golpes no nível máximo"
		_text(font, Vector2(tx, 474), "%s · +%d%% de dano e cadência por barra" % [head, bonus], 13, Color(UiStyle.GOLD, a))
	if gym.rule != null and gym.rule.text != "":
		# Regra do integrante da Liga (plano 2026-12-12-elite-quatro-ataques): o nome num selo e uma linha de texto.
		_text(font, Vector2(tx, 542), "REGRA", 12, Color(UiStyle.MUTED, a))
		var rx := tx + 96.0
		if gym.rule.name != "":
			rx += _chip(Vector2(rx, 527), gym.rule.name.to_upper(), _type_col, a, 12) + 8.0
		_wrap(reg, Vector2(rx, 542), gym.rule.text, 14, _rule_width(), Color(UiStyle.GOLD, a))
	if _boss:
		_draw_boss_front(a, tx)
	draw_set_transform(Vector2.ZERO)
	if _t > Kit.SKIP_AFTER and _t < _len - OUT_T:
		Kit.text(self, Kit.SKIP_HINT, Vector2(view.x - 150.0, view.y - 22.0), 14, Color(UiStyle.TEXT, 0.6 * a))


## Fundo: escurece a arena montada atrás. Uma entrada própria pode pôr outro.
func _draw_backdrop(view: Vector2, a: float) -> void:
	draw_rect(Rect2(Vector2.ZERO, view), Color(0.03, 0.025, 0.02, 0.78 * a))


## Líder final, atrás: o canhão de luz em cone caindo sobre o retrato e a poeira que cai pela tela.
func _draw_boss_back(a: float) -> void:
	var on := _ease((_t - 0.15) / 0.5)
	var cone := PackedVector2Array([Vector2(200, -20), Vector2(300, -20), Vector2(470, 720), Vector2(30, 720)])
	draw_colored_polygon(cone, Color(1.0, 0.93, 0.75, 0.07 * a * on))
	var inner := PackedVector2Array([Vector2(225, -20), Vector2(275, -20), Vector2(380, 720), Vector2(120, 720)])
	draw_colored_polygon(inner, Color(1.0, 0.95, 0.8, 0.06 * a * on))
	for i in 46:
		var sx := fmod(float(i) * 137.5 + 40.0, 1280.0)
		var sp := 40.0 + fmod(float(i) * 53.0, 70.0)
		var sy := fmod(float(i) * 97.0 + _t * sp, 760.0) - 20.0
		var lit := 1.0 if sx > 60.0 and sx < 460.0 else 0.45
		draw_rect(Rect2(Vector2(sx + sin(_t * 1.3 + float(i)) * 6.0, sy), Vector2(2, 2)), Color(0.85, 0.76, 0.6, 0.5 * a * lit))


## Líder final, na frente: as faixas pretas de cinema, o selo vermelho com a faixa do líder e as pokébolas da equipe.
func _draw_boss_front(a: float, tx: float) -> void:
	var bars := _ease(_t / 0.6) * 64.0
	draw_rect(Rect2(Vector2(-400, 0), Vector2(2080, bars)), Color(0, 0, 0, 0.92 * a))
	draw_rect(Rect2(Vector2(-400, 720 - bars), Vector2(2080, bars)), Color(0, 0, 0, 0.92 * a))
	var font: Font = UiStyle.bold
	if _t >= STAMP_AT:
		var u := clampf((_t - STAMP_AT) / 0.22, 0.0, 1.0)
		var s := lerpf(1.7, 1.0, _ease(u))
		var text := gym.card_tag
		var fs := 22
		var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var c := Vector2(640, 32)
		var k := minf(size.x / STAGE.x, size.y / STAGE.y)
		var off := (size - STAGE * k) * 0.5
		draw_set_transform(off + c * k, 0.0, Vector2(k * s, k * s))
		var box := Rect2(Vector2(-w * 0.5 - 22.0, -18.0), Vector2(w + 44.0, 34.0))
		draw_rect(box, Color(0.62, 0.05, 0.08, 0.95 * a * u))
		draw_rect(box, Color(1.0, 0.85, 0.6, 0.9 * a * u), false, 2.0)
		draw_rect(box.grow(-4.0), Color(1.0, 0.85, 0.6, 0.35 * a * u), false, 1.0)
		draw_string(font, Vector2(-w * 0.5, 8.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1.0, 0.95, 0.88, a * u))
		# Clarão branco no instante do tranco.
		var flash := clampf(1.0 - (_t - STAMP_AT) / 0.18, 0.0, 1.0)
		if flash > 0.0:
			draw_rect(box.grow(10.0), Color(1, 1, 1, 0.5 * flash * a))
		draw_set_transform(off, 0.0, Vector2(k, k))
	# Pokébolas da equipe, acendendo uma a uma, ao lado da palavra EQUIPE.
	var n := gym.team.size()
	for i in n:
		var pop := _ease((_t - 1.2 - float(i) * 0.14) / 0.2)
		if pop <= 0.0:
			continue
		var at := Vector2(tx + 8.0 + float(i) * 22.0, 384.0)
		var r := 8.0 * pop
		draw_circle(at, r + 1.5, Color(0, 0, 0, 0.8 * a))
		draw_circle(at, r, Color(0.92, 0.92, 0.9, a))
		draw_colored_polygon(_half_disc(at, r), Color(0.85, 0.12, 0.15, a) if i < n - 1 else Color(0.25, 0.25, 0.3, a))
		draw_line(at - Vector2(r, 0), at + Vector2(r, 0), Color(0, 0, 0, a), 2.0)
		draw_circle(at, 2.5 * pop, Color(0, 0, 0, a))
		draw_circle(at, 1.5 * pop, Color(1, 1, 1, a))
	var label := "%d POKÉMON · O ÁS POR ÚLTIMO" % n
	draw_string(font, Vector2(tx + 8.0 + float(n) * 22.0 + 6.0, 389.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(UiStyle.MUTED, a * _ease((_t - 1.2) / 0.4)))


## Metade de cima de um disco (a parte colorida da pokébola).
func _half_disc(at: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for j in 13:
		pts.append(at + Vector2.from_angle(PI + PI * float(j) / 12.0) * r)
	return pts


## Largura do texto da REGRA, já sem o selo com o nome dela.
func _rule_width() -> float:
	var chip := UiStyle.bold.get_string_size(gym.rule.name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 26.0 if gym.rule.name != "" else 0.0
	return 620.0 - chip


## Px que a faixa desce para a linha da REGRA (uma ou mais) caber dentro dela.
func _rule_room() -> float:
	if gym.rule == null or gym.rule.text == "":
		return 0.0
	return 20.0 + UiStyle.regular.get_multiline_string_size(gym.rule.text, HORIZONTAL_ALIGNMENT_LEFT, _rule_width(), 14).y


func _text(font: Font, at: Vector2, text: String, fs: int, col: Color) -> void:
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _wrap(font: Font, at: Vector2, text: String, fs: int, width: float, col: Color) -> void:
	draw_multiline_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, fs, -1, col)


## Chip com texto branco, ou escuro se a cor do chip é clara; devolve a largura.
func _chip(at: Vector2, text: String, fill: Color, a: float, fs := 14) -> float:
	var font: Font = UiStyle.bold
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 18.0
	var h := float(fs) + 10.0
	draw_rect(Rect2(at, Vector2(w, h)), Color(fill, a))
	draw_rect(Rect2(at, Vector2(w, h)), Color(0, 0, 0, 0.6 * a), false, 2.0)
	draw_string(font, at + Vector2(9, h - 6), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(Color("1c1622") if fill.get_luminance() > 0.5 else Color.WHITE, a))
	return w
