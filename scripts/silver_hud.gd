class_name SilverHud
extends CanvasLayer

## Painel do Monte Prateado. Até o jogador soltar TEACH placas, a regra em três quadros desenhados (pise em volta, feche o rastro, a placa
## desce). Na subida: a passagem aberta com o tempo que falta, a rajada e a avalanche que vêm, e a seta para o norte. Na arena do Red, a
## faixa vem de `tip`.

const INK := Color(0.08, 0.06, 0.16, 0.92)
const LIT := Color("ffd968")
const DIM := Color("6c6a90")
const PAPER := Color("f2f0fa")
const CELL := Vector2(118, 84)
const FOOT := Vector2(16, 66)
const TEACH := 3
## 17 × 9: 'o' jogador, 'x' inimigo, '.' neve, 'p' pegada, 'g' a pegada que fecha, '#' placa, 'r' rocha.
const ICONS: Array = [
	["                 ", "      p p p      ", "    p       p    ", "   p   xx    p   ", "       xx        ", "   p         oo  ", "    p        oo  ", "      p p        ", "                 "],
	["                 ", "      ppppp      ", "    p       p    ", "   p   xx    p   ", "   p   xx    p   ", "   p         p   ", "    gg     p     ", "    ggoo pp      ", "      oo         "],
	["                 ", "      rrrrr      ", "    rrrrrrrrr    ", "   rrrrrrrrrrr   ", "   rrrrrrrrrrr   ", "    rrrrrrrrr    ", "  oo             ", "  oo  ##x## ##   ", "     ## ##x ##   "]]
const NAMES: Array[String] = ["ANDE EM VOLTA", "FECHE O RASTRO", "A NEVE DESCE"]

var _w: Node
var _f: SilverField
var _root: Control
var _font: Font


func setup(owner_: Node) -> void:
	_w = owner_
	_f = owner_.get("field")
	layer = 9
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.draw.connect(_draw_root)
	add_child(_root)
	_font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	_root.visible = _w.call("playing")
	if _root.visible:
		_root.queue_redraw()


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 90)
	var top := _root.size.y - FOOT.y
	if _f.closed_n < TEACH and (not _w is SilverClimb or SilverLayout.stage < SilverLayout.SUMMIT):
		top -= CELL.y
		var step := 2 if _f.slab_t > -1.2 else 1 if _f.goal >= 0 else 0
		for k in 3:
			var box := Rect2(FOOT.x + float(k) * (CELL.x + 6.0), top, CELL.x, CELL.y)
			_root.draw_rect(box, INK)
			_root.draw_rect(box, LIT if k == step else DIM, false, 4.0 if k == step else 2.0)
			_icon(ICONS[k], box.position + Vector2(CELL.x * 0.5 - 51.0, 8.0), k == step, beat)
			_text(NAMES[k], Vector2(box.get_center().x, box.end.y - 8.0), 11, Color.WHITE if k == step else Color("b4b2cc"))
		top -= 10.0
	if _w is SilverClimb:
		_climb_panel(_w as SilverClimb, top, beat)
	elif str(_w.call("tip")) != "":
		_panel(top, str(_w.call("tip")), beat)


func _climb_panel(w: SilverClimb, top: float, beat: int) -> void:
	if w.lane_warn > 0.0 or w.lane_y != INF:
		_panel(top, "AVALANCHE!|saia da faixa, ou pise na rocha à mostra", beat, true)
	elif w.gust_warn > 0.0 or w.gust_t > 0.0:
		_panel(top, "RAJADA!|o vento apaga as pegadas", beat, true)
	elif w.camp == SilverClimb.OPEN:
		_panel(top, "PASSAGEM AO NORTE|a nevasca chega em %d s" % maxi(0, ceili(w.deadline())), beat, w.deadline() < 15.0)
		_pointer(SilverLayout.door_px(SilverLayout.stage, false), beat)
	elif w.camp == SilverClimb.INSIDE:
		_panel(top, "LEVE UMA COISA SÓ|pare em cima dela", beat)
	elif w.camp == SilverClimb.PICKED:
		_pointer(SilverLayout.door_px(SilverLayout.stage, true), beat)
	elif SilverLayout.stage == SilverLayout.SUMMIT:
		_panel(top, "......|siga as pegadas", beat)


func _panel(foot: float, text: String, beat: int, hot := false) -> void:
	var box := Rect2(FOOT.x, foot - 54.0, 366, 54)
	_root.draw_rect(box, INK)
	for q in 23: # beiral de neve
		_root.draw_rect(Rect2(box.position.x + q * 16.0 - 2.0, box.position.y - 6.0 - float((q * 7) % 3) * 2.0, 18, 8.0 + float((q * 7) % 3) * 2.0), PAPER)
	_root.draw_rect(box, (Color("ff6a58") if beat % 4 < 2 else PAPER) if hot else LIT, false, 3.0)
	_text(text.get_slice("|", 0), Vector2(box.get_center().x, box.position.y + 23), 15, Color.WHITE)
	_text(text.get_slice("|", 1), Vector2(box.get_center().x, box.position.y + 42), 13, Color("dce4fa"))


## Seta na beira da tela até a passagem.
func _pointer(at: Vector2, beat: int) -> void:
	var screen := _root.get_viewport().get_canvas_transform() * at
	var mid := _root.size * 0.5
	var d := (screen - mid).normalized()
	var c := screen - Vector2(0, 60)
	if not Rect2(Vector2(60, 90), _root.size - Vector2(120, 180)).has_point(screen):
		var half := mid - Vector2(90, 120)
		c = mid + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	else:
		d = Vector2.DOWN
	for k in 2:
		AzaleaMarks.chevron(_root, c + d * (18.0 * float(k) + 3.0 * float(beat % 4)), d, LIT if k == 0 else PAPER, 6.0)


func _icon(rows: Array, at: Vector2, on: bool, beat: int) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var c := Color("a9b8dc")
			match row[x]:
				"o":
					c = Color("ff8c4c")
				"x":
					c = Color("6a4a94")
				"p":
					c = Color("3c3a78")
				"g":
					c = LIT if beat % 6 < 4 else Color("3c3a78")
				"r":
					c = Color("5a4438")
				"#":
					c = Color.WHITE
			_root.draw_rect(Rect2(at + Vector2(x, y) * 6.0, Vector2(6, 6)), c if on else c.lerp(Color("34305a"), 0.55))


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_root.draw_string_outline(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("150f26"))
	_root.draw_string(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
