extends HudPiece

## Indicador do clima na HUD (plano 2026-12-08-clima, W3; web hud.js:617). Uma plaquinha no canto de cima à direita,
## encostada na direita, abaixo da bolsa de itens ativos e dos objetos equipados (hud_actives.gd, hud_held.gd): poço com o
## ícone 12 × 12 do clima em 24 px (UiIcons "wx_<clima>"), o nome na cor dele, a contagem regressiva (Weather.left()) e
## um fio do tempo que esvazia. A borda é a cor do clima; nos últimos BLINK s ela pisca. Só aparece com clima.
## Ao chegar, a placa salta e um anel de pixels na cor do clima abre em volta do ícone (POP s).
##
## Custo: sem clima, `tick` só compara Weather.kind com "" e sai. Com clima, redesenha no máximo STEP_HZ vezes por
## segundo (o segundo, o fio e o piscar mudam devagar); só o salto de chegada (POP s) anda a POP_HZ.

const CineKit := preload("res://scripts/cine_kit.gd")
const RIGHT := 10.0
## Abaixo dos objetos equipados (hud_held.gd: 108 + 34) com folga.
const TOP := 150.0
const H := 44.0
const PX := HudKit.PX
const ICON := 24.0
const WELL := 30.0
const NAME_FONT := 10
const TIME_FONT := 12
const STEP_HZ := 4.0
const POP_HZ := 12.0
const POP := 0.75
const BLINK := 5.0
const RING_MAX := 44.0

var redraws := 0 ## quantas vezes a peça pediu redesenho (checks)
var _kind := ""
var _name := ""
var _color := Color.WHITE
var _icon: Texture2D
var _w := 0.0
var _secs := -1
var _time_text := ""
var _bar := -1 ## fio do tempo em degraus de PX
var _blink := false
var _t := 0.0
var _pop_step := -1
var _since := 0.0
var _pending := false


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	visible = false


## Leitura para os checks.
func shown_kind() -> String:
	return _kind if visible else ""


func time_text() -> String:
	return _time_text


func icon() -> Texture2D:
	return _icon


func tick(delta: float) -> void:
	if Weather.kind == "":
		if visible:
			visible = false
			_kind = ""
		return
	if Weather.kind != _kind:
		_arrive(Weather.kind)
	_t += delta
	_since += delta
	var left := Weather.left()
	var secs := ceili(left)
	if secs != _secs:
		_secs = secs
		_time_text = HudKit.mmss(secs)
		_pending = true
	var room := _w - WELL - PX * 14.0 ## miolo do fio (ver _paint)
	var bar := int(room * clampf(left / maxf(Weather.dur, 0.001), 0.0, 1.0) / PX)
	if bar != _bar:
		_bar = bar
		_pending = true
	var blink := left < BLINK and int(_t * STEP_HZ) % 2 == 1
	if blink != _blink:
		_blink = blink
		_pending = true
	if _t < POP + 1.0 / POP_HZ:
		var step := int(_t * POP_HZ)
		if step != _pop_step:
			_pop_step = step
			_redraw()
		return
	if _pending and _since >= 1.0 / STEP_HZ:
		_redraw()


func _redraw() -> void:
	_pending = false
	_since = 0.0
	redraws += 1
	queue_redraw()


func _arrive(k: String) -> void:
	_kind = k
	var def: Dictionary = Weather.kinds[k]
	_name = str(def["name"])
	_color = Color(str(def["color"]))
	_icon = UiIcons.stat_icon("wx_" + k)
	_w = roundf(PX * 3.0 + WELL + PX * 4.0 + HudKit.text_width(UiStyle.bold, _name, NAME_FONT) + PX * 6.0 + HudKit.text_width(UiStyle.bold, "0:00", TIME_FONT) + PX * 6.0)
	offset_left = -RIGHT - _w
	offset_right = -RIGHT
	offset_top = TOP
	offset_bottom = TOP + H
	_secs = -1
	_bar = -1
	_t = 0.0
	_pop_step = -1
	_since = 0.0
	visible = true


func _draw() -> void:
	if _kind == "":
		return
	var pop := clampf(_t / POP, 0.0, 1.0)
	var k := 0.7 + 0.3 * CineKit.back_out(pop) if pop < 1.0 else 1.0
	var ic := Vector2(PX * 3.0 + WELL * 0.5, H * 0.5)
	if k != 1.0:
		draw_set_transform(ic * (1.0 - k), 0.0, Vector2(k, k))
	HudKit.paint(_paint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	# anel de chegada: pixels na cor do clima que abrem do ícone e se apagam em pontilhado
	if pop < 1.0:
		var rad := 10.0 + (RING_MAX - 10.0) * pop
		var n := int(rad * 0.9)
		var keep := 1 if pop < 0.4 else (2 if pop < 0.75 else 3)
		for i in n:
			if i % keep != 0:
				continue
			var a := TAU * float(i) / float(n)
			var at := (ic + Vector2(cos(a), sin(a)) * rad).snapped(Vector2(PX, PX))
			draw_rect(Rect2(at, Vector2(PX, PX)), _color.lightened(0.3))


func _paint() -> void:
	var r := Rect2(Vector2.ZERO, Vector2(_w, H))
	var edge := _color.lightened(0.45) if _blink else _color
	if HudKit.shapes():
		draw_rect(Rect2(r.position + Vector2(PX, PX + 1.0), r.size), HudKit.SHADOW)
		draw_rect(r, HudKit.INK)
		draw_rect(r.grow(-PX), edge.darkened(0.25))
		draw_rect(Rect2(r.position + Vector2(PX, PX), Vector2(r.size.x - PX * 2.0, PX)), edge.lightened(0.35))
		var core := r.grow(-PX * 3.0)
		draw_rect(core.grow(PX), HudKit.INK)
		draw_rect(core, HudKit.PANEL)
		draw_rect(Rect2(core.position, Vector2(core.size.x, PX)), HudKit.PANEL_HI)
	var well := Rect2(Vector2(PX * 3.0, (H - WELL) * 0.5), Vector2(WELL, WELL))
	HudKit.well(self, well, _color.darkened(0.72))
	HudKit.icon(self, _icon, well.position + Vector2((WELL - ICON) * 0.5, (WELL - ICON) * 0.5), ICON)
	var x := well.end.x + PX * 4.0
	HudKit.text(self, UiStyle.bold, Vector2(x, 21.0), _name, NAME_FONT, _color, 0, 4)
	HudKit.text(self, UiStyle.bold, Vector2(_w - PX * 5.0, 22.0), _time_text, TIME_FONT, UiStyle.TEXT if not _blink else _color, 2, 4)
	if HudKit.shapes():
		var bar := Rect2(x, 28.0, _w - x - PX * 5.0, PX * 3.0)
		draw_rect(bar, HudKit.INK)
		var fill := minf(float(_bar) * PX, bar.size.x - PX * 2.0)
		if fill > 0.0:
			draw_rect(Rect2(bar.position + Vector2(PX, PX), Vector2(fill, PX)), _color)
