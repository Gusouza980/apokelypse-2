class_name OlivineHud
extends CanvasLayer

## Painel do farol. Até o jogador virar TEACH espelhos (e sempre que encosta num que pode virar), mostra a regra em dois quadros
## desenhados: EMPURRE o espelho, a LUZ SAI PELA SETA. O barco tem painel próprio, com o tempo que resta, a luz já entregue e a seta na
## beira da tela. No apagão, diz o que fazer. Serve ao salão (OlivineBeacon) e à arena da Jasmine (que só tem `tip`).

const INK := Color(0.04, 0.06, 0.13, 0.9)
const CELL := Vector2(132, 88)
const FOOT := Vector2(16, 66) ## canto de baixo à esquerda: px da beira ao painel
const EDGE := Vector2(90, 120)
const TEACH := 2
const LIT := Color("ffd35a")
const DIM := Color("5a6a86")
const BOAT := preload("res://assets/maps/olivine_boat.png")
## 17 × 9: 'o' o jogador, '#' o espelho, '+' a seta, '=' a luz.
const ICONS: Array = [
	["......###........", ".....#...#.......", ".oo..#...#....+..", "oooo.#...#....++.", "oooo.#...#.++++++", ".oo..#...#....++.", "......###.....+..", ".......#.........", ".....#####......."],
	["......###........", ".....#===#.......", ".....#===#....=..", "=====#===#....==.", "=====#===#=======", "=====#===#....==.", "......###.....=..", ".......#.........", ".....#####......."]]
const NAMES: Array[String] = ["EMPURRE O ESPELHO", "A LUZ SAI PELA SETA"]

var _w: Node
var _g: OlivineGrip
var _root: Control
var _font: Font


func setup(owner_: Node) -> void:
	_w = owner_
	_g = owner_.get("grip")
	layer = 9
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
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
	var near := _g.near >= 0
	if _g.turns < TEACH:
		top -= CELL.y
		for k in 2:
			var on := near == (k == 0)
			var box := Rect2(FOOT.x + float(k) * (CELL.x + 6.0), top, CELL.x, CELL.y)
			_root.draw_rect(box, INK)
			_root.draw_rect(box, LIT if on else DIM, false, 4.0 if on else 2.0)
			_icon(ICONS[k], box.position + Vector2(CELL.x * 0.5 - 51.0, 10.0), 6.0, on)
			_text(NAMES[k], Vector2(box.get_center().x, box.end.y - 9.0), 11, Color.WHITE if on else Color("a8b4c8"))
		top -= 12.0
	if _w.has_method("alert") and bool(_w.call("alert")):
		_draw_ship(top, beat)
		top -= 86.0
	if _w.has_method("tip") and str(_w.call("tip")) != "":
		_panel(top, beat, _w.call("tip"), 54.0)
	elif float(_w.get("dim")) > 0.5:
		_panel(top, beat, "A LANTERNA APAGOU|dois espelhos alinhados seguem acesos", 54.0)


func _draw_ship(foot: float, beat: int) -> void:
	var cure := bool(_w.get("medicine"))
	var box := _panel(foot, beat, "BARCO DO REMÉDIO NA JANELA|leve a luz até ela" if cure else "BARCO NA JANELA|leve a luz até ela", 72.0)
	var left := clampf(float(_w.get("ship_t")) / float(_w.get("ship_len")), 0.0, 1.0)
	var got := clampf(float(_w.get("ship_k")), 0.0, 1.0)
	_root.draw_rect(Rect2(box.position.x + 6, box.end.y - 26, roundf((box.size.x - 12) * left), 5), Color.WHITE if left < 0.25 and beat % 6 < 3 else DIM.lightened(0.3))
	for k in 6: # a luz entregue, em gomos
		_root.draw_rect(Rect2(box.position.x + 6 + float(k) * 54.0, box.end.y - 16, 50, 9), LIT if got * 6.0 > float(k) + 0.01 else Color("28324c"))
	_pointer(_w.call("port_at"), 2 if cure else 0)


## Quadro de aviso: título e o que fazer.
func _panel(foot: float, beat: int, text: String, tall: float) -> Rect2:
	var box := Rect2(FOOT.x, foot - tall, 336, tall)
	_root.draw_rect(box, INK)
	for q in 20: # moldura de dentes de engrenagem
		_root.draw_rect(Rect2(box.position.x + q * 16.8, box.position.y - (6.0 if (q + beat / 4) % 2 == 0 else 2.0), 16.8, 6), LIT)
	_root.draw_rect(box, LIT, false, 3.0)
	_text(text.get_slice("|", 0), Vector2(box.get_center().x, box.position.y + 21), 15, Color.WHITE)
	_text(text.get_slice("|", 1), Vector2(box.get_center().x, box.position.y + 38), 13, Color("ffeab0"))
	return box


## Janela fora da vista: o barco na beira da tela, com a seta.
func _pointer(at: Vector2, kind: int) -> void:
	var screen := _root.get_viewport().get_canvas_transform() * at
	var mid := _root.size * 0.5
	if Rect2(Vector2(20, 20), _root.size - Vector2(40, 40)).has_point(screen):
		return
	var d := (screen - mid).normalized()
	var half := mid - EDGE
	var c := (mid + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))).round()
	_root.draw_rect(Rect2(c - Vector2(34, 32), Vector2(68, 64)), INK)
	_root.draw_rect(Rect2(c - Vector2(34, 32), Vector2(68, 64)), LIT, false, 3.0)
	_root.draw_texture_rect_region(BOAT, Rect2(c - Vector2(33, 32), Vector2(66, 60)), Rect2(4, kind * 72.0 + 2.0, 72, 66))
	OlivineMarks.chevron(_root, c + d * 54.0, d, Color.WHITE, 15.0)


func _icon(rows: Array, at: Vector2, px: float, on: bool) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var c := LIT
			match row[x]:
				".":
					continue
				"o":
					c = Color("ff9a4a")
				"#":
					c = Color("d8a24a")
				"+":
					c = Color.WHITE
			_root.draw_rect(Rect2(at + Vector2(x, y) * px, Vector2(px, px)), c if on else c.lerp(Color("2c3650"), 0.6))


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_root.draw_string_outline(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("080c18"))
	_root.draw_string(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
