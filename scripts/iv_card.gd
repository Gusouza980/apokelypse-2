class_name IvCard
extends Control

## Cartão de IVs do gacha (plano ivs-e-bolas-do-gacha, T4), montado em código como o resto da UI.
## Pokémon novo: os seis IVs sorteados em barras de 31 segmentos e a nota total. Repetido: a mesma barra
## mostra o IV NOVO (verde se acima do seu, vermelho se abaixo, cinza se igual) com um traço branco no
## IV que você TEM, o número de cada um ("14 > 22"), a diferença, o total e um veredito ("MELHOR +9%"),
## e dois botões: ficar com o novo ou manter o seu. Escolher é opcional (sair mantém o seu).
## `progress` (0 a 1) enche as barras: a cena anima isso com um Tween.

signal chosen(keep_new: bool)
## O jogador fechou o cartão de ver (botão FECHAR).
signal closed

const W := 340.0
const H_NEW := 316.0
const H_CMP := 392.0
const H_SHORT := 310.0 ## comparação sem os botões (set_choice_visible)
const BAR_X := 92.0
const SEG := 4.0
const SEGMENTS := 31
const ROW_Y := 64.0
const ROW_H := 28.0
const NAMES: Array[String] = ["VIDA", "ATAQUE", "AT. ESP.", "DEFESA", "DEF. ESP.", "VELOC."]
const PANEL := Color("0f1226")
const UP := Color("5fe08a")
const DOWN := Color("ff7a6b")
const SAME := Color("9fb0c8")

var progress := 0.0:
	set(v):
		progress = v
		queue_redraw()

var _new := PackedInt32Array()
var _old := PackedInt32Array()
var _accent := Color.WHITE
var _compare := false
var _name_lbls: Array[Label] = []
var _val_lbls: Array[Label] = []
var _delta_lbls: Array[Label] = []
var _title: Label
var _hint: Label
var _pct: Label
var _total_lbl: Label
var _verdict: Label
var _icon: TextureRect
var _keep_new: Button
var _keep_old: Button
var _close: Button
var _closable := false
var _decided := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	size = Vector2(W, H_NEW)
	_icon = TextureRect.new()
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_SCALE
	_icon.position = Vector2(14, 10)
	_icon.size = Vector2(36, 36)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_icon)
	_title = UiStyle.label("IVS", UiStyle.bold, 16, UiStyle.TEXT)
	_title.position = Vector2(58, 12)
	add_child(_title)
	_hint = UiStyle.label("", UiStyle.regular, 10, UiStyle.MUTED)
	_hint.position = Vector2(58, 34)
	add_child(_hint)
	_pct = UiStyle.label("", UiStyle.bold, 24, UiStyle.GOLD)
	_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pct.position = Vector2(W - 14 - 120, 14)
	_pct.size = Vector2(120, 30)
	add_child(_pct)
	for i in Ivs.KEYS.size():
		var y := ROW_Y + float(i) * ROW_H
		var name := UiStyle.label(NAMES[i], UiStyle.bold, 11, UiStyle.MUTED)
		name.position = Vector2(14, y + 6)
		add_child(name)
		_name_lbls.append(name)
		var val := UiStyle.label("", UiStyle.bold, 12, UiStyle.TEXT)
		val.position = Vector2(BAR_X + SEG * float(SEGMENTS) + 8.0, y + 5)
		add_child(val)
		_val_lbls.append(val)
		var delta := UiStyle.label("", UiStyle.bold, 11, SAME)
		delta.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		delta.position = Vector2(W - 14 - 44, y + 6)
		delta.size = Vector2(44, 14)
		add_child(delta)
		_delta_lbls.append(delta)
	_total_lbl = UiStyle.label("", UiStyle.bold, 12, UiStyle.TEXT)
	_total_lbl.position = Vector2(BAR_X + SEG * float(SEGMENTS) + 8.0, ROW_Y + float(Ivs.KEYS.size()) * ROW_H + 13.0)
	add_child(_total_lbl)
	var total_name := UiStyle.label("TOTAL", UiStyle.bold, 11, UiStyle.TEXT)
	total_name.position = Vector2(14, ROW_Y + float(Ivs.KEYS.size()) * ROW_H + 14.0)
	add_child(total_name)
	_verdict = UiStyle.label("", UiStyle.bold, 22, SAME)
	_verdict.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_verdict.position = Vector2(0, 268)
	_verdict.size = Vector2(W, 28)
	add_child(_verdict)
	_keep_new = _button("FICAR COM O NOVO", UP, Vector2(14, 332))
	_keep_old = _button("MANTER O MEU", SAME, Vector2(W * 0.5 + 4.0, 332))
	_keep_new.pressed.connect(_choose.bind(true))
	_keep_old.pressed.connect(_choose.bind(false))
	_keep_new.focus_neighbor_right = _keep_new.get_path_to(_keep_old)
	_keep_old.focus_neighbor_left = _keep_old.get_path_to(_keep_new)
	_keep_new.focus_neighbor_left = _keep_new.get_path_to(_keep_new)
	_keep_old.focus_neighbor_right = _keep_old.get_path_to(_keep_old)
	_close = _button("FECHAR", SAME, Vector2(W * 0.5 - (W * 0.5 - 18.0) * 0.5, 332))
	_close.pressed.connect(func() -> void: closed.emit())
	visible = false


func _button(text: String, col: Color, at: Vector2) -> Button:
	var b := Button.new()
	b.text = text
	b.position = at
	b.size = Vector2(W * 0.5 - 18.0, 40)
	b.add_theme_font_override("font", UiStyle.bold)
	b.add_theme_font_size_override("font_size", 11)
	for which in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(which, Color("12081a"))
	var face := _face(col, Color("12081a"))
	b.add_theme_stylebox_override("normal", face)
	b.add_theme_stylebox_override("hover", _face(col.lightened(0.18), Color("12081a")))
	b.add_theme_stylebox_override("pressed", _face(col.darkened(0.12), Color("12081a")))
	b.add_theme_stylebox_override("disabled", _face(col.darkened(0.45), Color("12081a")))
	b.add_theme_stylebox_override("focus", _face(col, Color.WHITE))
	add_child(b)
	return b


func _face(col: Color, edge: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.border_color = edge
	s.set_border_width_all(3)
	s.border_width_bottom = 6
	s.content_margin_top = 6.0
	s.content_margin_bottom = 2.0
	return s


## Monta o cartão para uma tiragem. `ref` vazio = só os valores (sem comparação); `closable` põe o
## botão FECHAR (cartão que o jogador abre e fecha, como no ×10).
func show_for(ball: int, shiny: bool, new_iv: PackedInt32Array, ref: PackedInt32Array, closable := false) -> void:
	_new = new_iv
	_old = ref
	_compare = not ref.is_empty()
	_decided = false
	_accent = GachaMachine.BALL_COLOR[ball]
	_icon.texture = GachaMachine.capsule(GachaMachine.SHINY if shiny else ball)
	_closable = closable and not _compare
	size = Vector2(W, H_CMP if _compare else (H_NEW + 60.0 if _closable else H_NEW))
	_title.text = "COMPARAR IVS" if _compare else "IVS DO NOVO"
	_pct.text = "" if _compare else "%d%%" % Ivs.pct(new_iv)
	_hint.text = "O TRACO BRANCO E O SEU IV" if _compare else "0 A 31 EM CADA ATRIBUTO"
	var better := false
	for i in Ivs.KEYS.size():
		if _compare:
			var d := new_iv[i] - ref[i]
			_val_lbls[i].text = "%d > %d" % [ref[i], new_iv[i]]
			_delta_lbls[i].text = "+%d" % d if d > 0 else ("%d" % d if d < 0 else "=")
			_delta_lbls[i].add_theme_color_override("font_color", UP if d > 0 else (DOWN if d < 0 else SAME))
		else:
			_val_lbls[i].text = str(new_iv[i])
			_delta_lbls[i].text = ""
		_val_lbls[i].add_theme_color_override("font_color", _accent.lightened(0.3) if not _compare else UiStyle.TEXT)
	if _compare:
		var tn := Ivs.total(new_iv)
		var to := Ivs.total(ref)
		better = tn > to
		_total_lbl.text = "%d%% > %d%%" % [Ivs.pct(ref), Ivs.pct(new_iv)]
		var dp := Ivs.pct(new_iv) - Ivs.pct(ref)
		var mag := "%d%%" % absi(dp) if dp != 0 else "%d PT" % absi(tn - to)
		_verdict.text = "MELHOR +%s" % mag if tn > to else ("PIOR -%s" % mag if tn < to else "IGUAL")
		_verdict.add_theme_color_override("font_color", UP if tn > to else (DOWN if tn < to else SAME))
		_keep_new.disabled = false
		_keep_old.disabled = false
		_keep_new.visible = true
		_keep_old.visible = true
		_keep_new.text = "FICAR COM O NOVO"
		_keep_old.text = "MANTER O MEU"
	else:
		_total_lbl.text = "%d / %d" % [Ivs.total(new_iv), Ivs.max_total()]
		var perfect := Ivs.total(new_iv) == Ivs.max_total()
		_verdict.text = "IV PERFEITO!" if perfect else ""
		_verdict.add_theme_color_override("font_color", UiStyle.GOLD)
		_keep_new.visible = false
		_keep_old.visible = false
	_verdict.position.y = 268.0
	_close.visible = _closable
	_keep_new.set_meta("better", better)
	progress = 0.0
	modulate.a = 1.0
	visible = true


## Uso fora do gacha (resumo do fim da run, companheiros capturados): a cor e o ícone da bola dão lugar aos do
## companheiro, e o título muda. Chamar depois de `show_for`.
func restyle(accent: Color, icon: Texture2D, title: String) -> void:
	_accent = accent
	_icon.texture = icon
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_title.text = title
	queue_redraw()


## Esconde os dois botões de escolha (quem usa o cartão tem os próprios) e encurta o cartão até o veredito.
func set_choice_visible(on: bool) -> void:
	_keep_new.visible = on and _compare
	_keep_old.visible = on and _compare
	if _compare:
		size.y = H_CMP if on else H_SHORT
	custom_minimum_size = size
	queue_redraw()


## Há escolha a fazer (repetido ainda sem resposta)?
func decision_pending() -> bool:
	return visible and _compare and not _decided


## Foco no melhor dos dois botões (o novo se ele é melhor; senão manter o seu).
func focus_best() -> void:
	if _closable:
		_close.grab_focus()
		return
	if not decision_pending():
		return
	var better: bool = _keep_new.get_meta("better", false)
	(_keep_new if better else _keep_old).grab_focus()


func _choose(keep_new: bool) -> void:
	if _decided:
		return
	_decided = true
	_keep_new.disabled = true
	_keep_old.disabled = true
	_keep_new.text = "CONSERVADO" if keep_new else "FICAR COM O NOVO"
	_keep_old.text = "MANTER O MEU" if keep_new else "CONSERVADO"
	chosen.emit(keep_new)


func _draw() -> void:
	var h := size.y
	draw_rect(Rect2(0, 0, W, h), Color(_accent, 0.55))
	draw_rect(Rect2(3, 3, W - 6, h - 6), PANEL)
	draw_rect(Rect2(3, 3, W - 6, 50), Color(_accent, 0.16))
	draw_rect(Rect2(3, 53, W - 6, 3), Color(_accent, 0.6))
	if _new.size() != Ivs.KEYS.size():
		return
	for i in Ivs.KEYS.size():
		var y := ROW_Y + float(i) * ROW_H + 4.0
		var fill := _new[i]
		var col := _accent
		if _compare:
			col = UP if _new[i] > _old[i] else (DOWN if _new[i] < _old[i] else SAME)
		_bar(BAR_X, y, 31, float(fill) * progress, col, 16.0)
		if _compare:
			draw_rect(Rect2(BAR_X + float(_old[i]) * SEG - 1.0, y - 3.0, 3.0, 22.0), Color.WHITE)
	var ty := ROW_Y + float(Ivs.KEYS.size()) * ROW_H + 10.0
	var total_max := float(Ivs.max_total())
	var width := SEG * float(SEGMENTS) - 1.0
	draw_rect(Rect2(BAR_X, ty, width, 18), Color(1, 1, 1, 0.08))
	var tcol := _accent
	if _compare:
		var tn := Ivs.total(_new)
		var to := Ivs.total(_old)
		tcol = UP if tn > to else (DOWN if tn < to else SAME)
		draw_rect(Rect2(BAR_X + float(to) / total_max * width - 1.0, ty - 3.0, 3.0, 24.0), Color.WHITE)
	draw_rect(Rect2(BAR_X, ty, float(Ivs.total(_new)) / total_max * width * progress, 18), tcol)


## Barra de `count` segmentos de 1 IV (SEG px com 1 px de vão): os cheios na cor, o resto escuro.
func _bar(x: float, y: float, count: int, filled: float, col: Color, height: float) -> void:
	for s in count:
		var on := float(s) + 1.0 <= filled
		var part := clampf(filled - float(s), 0.0, 1.0)
		var r := Rect2(x + float(s) * SEG, y, SEG - 1.0, height)
		draw_rect(r, Color(1, 1, 1, 0.08))
		if on:
			draw_rect(r, col)
		elif part > 0.0:
			draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y)), Color(col, part * 0.9))
