class_name MahoganyHud
extends CanvasLayer

## Painel do frio de Mahogany: PARE, GELE, ANDE, em três quadros com desenho, o do momento aceso. Aparece até o jogador estilhaçar a
## casca TEACH vezes e sempre que há casca no corpo. Por cima dele, o aviso da rajada com o tempo que falta. Serve à casa
## (MahoganyCold) e à arena do Pryce (arena_mahogany.gd).

const INK := Color(0.05, 0.05, 0.11, 0.9)
const CELL := Vector2(108, 100)
const FOOT := Vector2(16, 66) ## canto de baixo à esquerda: px da beira ao painel
const TEACH := 3
const LIT := Color("8fe0ff")
const DIM := Color("586682")
const NAMES: Array[String] = ["PARE", "GELE", "ANDE"]
const HINTS: Array[String] = ["a casca cresce", "2 ou 3 cristais", "ela estoura"]
## 13 × 13: o corpo parado, a casca nele, o estouro. 'o' corpo, '#' gelo, '+' claro.
const ICONS: Array = [
	[".............", "....+...+....", ".....+.+.....", "....+...+....", ".............", ".....ooo.....", "....ooooo....", "....ooooo....", "....ooooo....", ".....ooo.....", "....oo.oo....", ".............", "..+++++++++.."],
	[".............", ".....ooo.....", "....ooooo....", "....ooooo....", ".#..ooooo..#.", ".##.ooooo.##.", ".+#.ooooo.#+.", ".+##.ooo.##+.", ".+###o.o###+.", ".++#######++.", "..+########..", "...#######...", "............."],
	["#.....+.....#", ".#....#....#.", "..#...#...#..", "...#.....#...", ".....ooo.....", "....ooooo....", "+##.ooooo.##+", "....ooooo....", ".....ooo.....", "...#oo.oo#...", "..#...#...#..", ".#....#....#.", "#.....+.....#"]]

## Lê: `shell`, `playing()` e, se houver, `alert()`, `alert_text()`, `alert_k()`, `tip()`.
var _w: Node
var _s: MahoganyShell
var _root: Control
var _font: Font


func setup(owner_: Node) -> void:
	_w = owner_
	_s = owner_.get("shell")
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


## Passo do momento: 0 parar, 1 gelar, 2 andar.
func step() -> int:
	return 2 if _s.stage >= 2 else 1 if _s.cold > 0.2 else 0


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 90)
	var top := _root.size.y - FOOT.y
	if _s.sheds < TEACH or _s.stage >= 2:
		top -= CELL.y
		for k in 3:
			var box := Rect2(FOOT.x + k * (CELL.x + 6.0), top, CELL.x, CELL.y)
			var on := k == step()
			_root.draw_rect(box, INK)
			_root.draw_rect(box, Color.WHITE if on and beat % 6 < 3 else LIT if on else DIM, false, 4.0 if on else 2.0)
			_icon(ICONS[k], box.position + Vector2(CELL.x * 0.5 - 26.0, 7.0), 4.0, on)
			_text(NAMES[k], Vector2(box.get_center().x, box.position.y + 76.0), 16, Color.WHITE if on else Color("a8b4c8"))
			_text(HINTS[k], Vector2(box.get_center().x, box.position.y + 92.0), 10, Color("d4f2ff") if on else Color("7e8aa2"))
		top -= 12.0
	if _w.has_method("alert") and bool(_w.call("alert")):
		var box := _panel(top, beat, _w.call("alert_text"))
		_root.draw_rect(Rect2(box.position.x + 6, box.end.y - 10, roundf((box.size.x - 12) * float(_w.call("alert_k"))), 5), LIT)
	elif _w.has_method("tip") and str(_w.call("tip")) != "":
		_panel(top, beat, _w.call("tip"))


func _panel(foot: float, beat: int, text: String) -> Rect2:
	var box := Rect2(FOOT.x, foot - 58.0, 336, 58)
	_root.draw_rect(box, Color(0.08, 0.10, 0.24, 0.94))
	for q in 21: # moldura de pingentes: aviso que não depende da cor
		var h := 9.0 if (q + beat / 3) % 2 == 0 else 4.0
		_root.draw_rect(Rect2(box.position.x + q * 16.0, box.end.y, 8.0, h), LIT)
	_root.draw_rect(box, LIT, false, 3.0)
	_text(text.get_slice("|", 0), Vector2(box.get_center().x, box.position.y + 21), 15, Color.WHITE)
	_text(text.get_slice("|", 1), Vector2(box.get_center().x, box.position.y + 39), 13, Color("d4f2ff"))
	return box


func _icon(rows: Array, at: Vector2, px: float, on: bool) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				var c := Color("ff9a4a") if row[x] == "o" else Color.WHITE if row[x] == "+" else LIT
				_root.draw_rect(Rect2(at + Vector2(x, y) * px, Vector2(px, px)), c if on else c.lerp(Color("36425c"), 0.6))


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var q := (at - Vector2(w * 0.5, 0)).round()
	_root.draw_string_outline(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("0a0c18"))
	_root.draw_string(_font, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
