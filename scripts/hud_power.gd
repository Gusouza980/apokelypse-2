extends HudPiece

## Poder do altar na HUD (plano 2026-12-08-altares-fontes-armadilhas, P3; web ui/hud.js 768–778: texto `NOME 25s` na cor
## do poder). Cápsula logo abaixo do cartão do parceiro, encostada na borda direita dele: fica junto da vida e do chip
## do Mar das Chamas (que vai na esquerda), à direita do radar do Mapa do tesouro e acima dos cartões dos
## companheiros. Runa do poder (a do altar), `NOME 25s` e um fio embaixo que esvazia com o tempo. Ao acender, a cápsula dá um
## pulo de brilho; nos últimos BLINK s pisca. Só redesenha quando o segundo, o fio (de 2 em 2 px) ou a animação mudam.

const CARD_RIGHT := 334.0 ## borda direita do cartão do parceiro (10 + 324)
const TOP := 105.0 ## logo abaixo do cartão (10 + 92 + 3)
const H := 20.0
const FONT := 10
const RUNE_POS := Vector2(8.0, 4.0)
const TEXT_X := 22.0
const POP_TIME := 0.35
const BLINK := 3.0

var shown_text := "" ## o que a cápsula mostra agora (checks): `NOME 25s`
var _label := "" ## `NOME 25`; o "s" vai à parte, mais apagado (na fonte de pixel "25s" se lia "255")
var _label_w := 0.0
var _id := -1
var _secs := -1
var _bar := -1.0
var _w := 0.0
var _pop := 0.0
var _clock := 0.0
var _dim := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_TOP_LEFT)
	visible = false


func tick(delta: float) -> void:
	var p: Node = hud.player
	var id: int = p.get(&"power") if p else -1
	if id < 0 or id >= Specials.power_name.size():
		if visible:
			visible = false
			shown_text = ""
			_id = -1
		return
	var left: float = p.get(&"power_t")
	var secs := ceili(left)
	_clock += delta
	var dim := left < BLINK and fmod(_clock * 3.0, 1.0) < 0.4
	var dirty := false
	if id != _id:
		_id = id
		_pop = POP_TIME
		_secs = -1
		visible = true
	if secs != _secs:
		_secs = secs
		_label = "%s %d" % [Specials.power_name[id].to_upper(), secs]
		shown_text = _label + "s"
		_label_w = HudKit.text_width(UiStyle.bold, _label, FONT)
		_w = _label_w + HudKit.PX + HudKit.text_width(UiStyle.bold, "s", FONT) + TEXT_X + HudKit.PX * 4.0
		position = Vector2(CARD_RIGHT - _w, TOP)
		size = Vector2(_w, H)
		dirty = true
	var bar := floorf(clampf(left / Specials.power_time, 0.0, 1.0) * (_w - HudKit.PX * 4.0) / HudKit.PX) * HudKit.PX
	if bar != _bar or dim != _dim:
		_bar = bar
		_dim = dim
		dirty = true
	if _pop > 0.0:
		_pop = maxf(0.0, _pop - delta)
		dirty = true
	if dirty:
		queue_redraw()


func _draw() -> void:
	HudKit.paint(_paint)


func _paint() -> void:
	if _id < 0:
		return
	var c := Specials.power_color[_id]
	var r := Rect2(Vector2.ZERO, Vector2(_w, H))
	var glow := _pop / POP_TIME
	if HudKit.shapes():
		draw_rect(Rect2(r.position + Vector2(HudKit.PX, HudKit.PX), r.size), HudKit.SHADOW)
		draw_rect(r, HudKit.INK)
		draw_rect(r.grow(-HudKit.PX), c.darkened(0.62).lerp(c, glow * 0.6))
		draw_rect(Rect2(HudKit.PX, HudKit.PX, _w - HudKit.PX * 2.0, HudKit.PX), c.darkened(0.25))
		# Fio do tempo que falta.
		draw_rect(Rect2(HudKit.PX * 2.0, H - HudKit.PX * 2.0, _w - HudKit.PX * 4.0, HudKit.PX), Color(0, 0, 0, 0.45))
		draw_rect(Rect2(HudKit.PX * 2.0, H - HudKit.PX * 2.0, _bar, HudKit.PX), c.lightened(0.2))
		if glow > 0.0:
			draw_rect(r.grow(HudKit.PX), Color(c.lightened(0.4), glow * 0.8), false, HudKit.PX)
		# A runa do altar (4 × 5 px de arte, em PX), na cor do poder: liga a cápsula ao altar que deu o poder.
		var src := Rect2(Vector2(SpecialArt.RUNE_AT), Vector2(4, 5))
		draw_texture_rect_region(SpecialArt.rune(_id), Rect2(RUNE_POS + Vector2(HudKit.PX, HudKit.PX), src.size * HudKit.PX), src, HudKit.INK)
		draw_texture_rect_region(SpecialArt.rune(_id), Rect2(RUNE_POS, src.size * HudKit.PX), src, c.lightened(0.35))
	var ink := c.lightened(0.45)
	if _dim:
		ink = ink.darkened(0.45)
	HudKit.text(self, UiStyle.bold, Vector2(TEXT_X, 13.0), _label, FONT, ink, 0, 4)
	HudKit.text(self, UiStyle.bold, Vector2(TEXT_X + _label_w + HudKit.PX, 13.0), "s", FONT, ink.darkened(0.35), 0, 4)
