class_name AzaleaHud
extends CanvasLayer

## Painel das teias do Ginásio de Azalea: PUXE, MIRE, SOLTE, em três quadros com desenho, o do momento aceso. Aparece perto de uma
## teia pronta (e sempre, até o jogador se lançar TEACH vezes). O casulo maduro tem painel próprio, com o tempo que falta e a seta
## na beira da tela. Serve à estufa (AzaleaWebs) e à arena do Bugsy (arena_azalea.gd).

const INK := Color(0.04, 0.08, 0.09, 0.88)
const CELL := Vector2(108, 74)
const FOOT := Vector2(16, 66) ## canto de baixo à esquerda: px da beira ao painel
const EDGE := Vector2(90, 120)
const TEACH := 3
const SEE := 300.0
const LIT := Color("c987ff")
const DIM := Color("5a6f6c")
const NAMES: Array[String] = ["PUXE", "MIRE", "SOLTE"]
const HINTS: Array[String] = ["ande contra a teia", "ande de lado", "pare de andar"]
## 13 × 13: a teia com o corpo puxado, a mira, o voo. '#' teia, 'o' corpo, '+' seta.
const ICONS: Array = [
	["#...........#", "##.........##", "#.#.......#.#", "#..#.....#..#", "...#.ooo.#...", "....#ooo#....", ".....ooo.....", ".............", "......+......", "......+......", "....+++++....", ".....+++.....", "......+......"],
	["......+......", ".....+++.....", "....+.+.+....", "......+......", ".............", "#.....+.....#", "##....+....##", "#.#.......#.#", "#..#.....#..#", "....#ooo#....", ".....ooo.....", ".....ooo.....", "............."],
	[".....ooo.....", ".....ooo.....", ".....ooo.....", ".............", "...+..+..+...", "...+..+..+...", "...+..+..+...", "......+......", "#############", "#...........#", "#############", "#...........#", "............."]]

## Lê: `sling`, `playing()` e, se houver, `alert()`, `alert_at()`, `alert_k()`.
var _w: Node
var _s: AzaleaSling
var _root: Control
var _font: Font
var _near := false


func setup(webs: Node) -> void:
	_w = webs
	_s = webs.get("sling")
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
	if not _root.visible:
		return
	_near = false
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player != null:
		for w in _s.size():
			_near = _near or (_s.usable(w) and _s.mid[w].distance_squared_to(player.global_position) < SEE * SEE)
	_root.queue_redraw()


## Passo do momento: 0 puxar, 1 mirar (ainda curto), 2 soltar.
func step() -> int:
	return 0 if _s.held < 0 else 2 if _s.stretch > 0.62 else 1


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 90)
	var top := _root.size.y - FOOT.y
	if _near or _s.held >= 0 or _s.launches < TEACH:
		top -= CELL.y + 26.0
		var lit := _near or _s.held >= 0
		for k in 3:
			var box := Rect2(FOOT.x + k * (CELL.x + 6.0), top, CELL.x, CELL.y + 26.0)
			var on := lit and k == step()
			_root.draw_rect(box, INK)
			_root.draw_rect(box, Color.WHITE if on and beat % 6 < 3 else LIT if on else DIM, false, 4.0 if on else 2.0)
			_icon(ICONS[k], box.position + Vector2(CELL.x * 0.5 - 26.0, 6.0), 4.0, on)
			_text(NAMES[k], Vector2(box.get_center().x, box.position.y + 74.0), 16, Color.WHITE if on else Color("a8bab4"))
			_text(HINTS[k], Vector2(box.get_center().x, box.position.y + 91.0), 10, Color("e8d4ff") if on else Color("7f928d"))
		top -= 12.0
	if _w.has_method("alert") and bool(_w.call("alert")):
		_draw_alert(top, beat)
	elif _w.has_method("tip") and str(_w.call("tip")) != "":
		_panel(top, beat, _w.call("tip"))


func _draw_alert(foot: float, beat: int) -> void:
	var box := _panel(foot, beat, "O CASULO VAI ECLODIR|arremesse-se nele")
	var k := float(_w.call("alert_k"))
	_root.draw_rect(Rect2(box.position.x + 6, box.end.y - 10, roundf((box.size.x - 12) * clampf(k, 0.0, 1.0)), 5), Color.WHITE if k < 0.35 and beat % 4 < 2 else LIT)
	_pointer(_w.call("alert_at"))


## Quadro de aviso acima dos passos: título e o que fazer.
func _panel(foot: float, beat: int, text: String) -> Rect2:
	var box := Rect2(FOOT.x, foot - 54.0, 336, 54)
	_root.draw_rect(box, Color(0.16, 0.05, 0.22, 0.92))
	for q in 20: # moldura dentada: aviso que não depende da cor
		var h := 8.0 if (q + beat / 3) % 2 == 0 else 3.0
		_root.draw_rect(Rect2(box.position.x + q * 16.8, box.position.y - h, 16.8, h), LIT)
	_root.draw_rect(box, LIT, false, 3.0)
	_text(text.get_slice("|", 0), Vector2(box.get_center().x, box.position.y + 21), 15, Color.WHITE)
	_text(text.get_slice("|", 1), Vector2(box.get_center().x, box.position.y + 38), 13, Color("e8d4ff"))
	return box


## Casulo fora da vista: ele na beira da tela, com a seta.
func _pointer(at: Vector2) -> void:
	var screen := _root.get_viewport().get_canvas_transform() * at
	var mid := _root.size * 0.5
	if Rect2(Vector2(20, 20), _root.size - Vector2(40, 40)).has_point(screen):
		return
	var d := (screen - mid).normalized()
	var half := mid - EDGE
	var c := (mid + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))).round()
	_root.draw_rect(Rect2(c - Vector2(30, 30), Vector2(60, 60)), INK)
	_root.draw_rect(Rect2(c - Vector2(30, 30), Vector2(60, 60)), LIT, false, 3.0)
	_root.draw_texture_rect_region(AzaleaArt.ART, Rect2(c - Vector2(20, 27), Vector2(40, 54)), Rect2(AzaleaArt.region(AzaleaArt.Piece.RIPE).position + Vector2(28, 6), Vector2(40, 54)))
	AzaleaMarks.chevron(_root, c + d * 50.0, d, Color.WHITE, 6.0)


func _icon(rows: Array, at: Vector2, px: float, on: bool) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				var c := Color("ff9a4a") if row[x] == "o" else Color.WHITE if row[x] == "+" else LIT
				_root.draw_rect(Rect2(at + Vector2(x, y) * px, Vector2(px, px)), c if on else c.lerp(Color("37504e"), 0.6))


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_root.draw_string_outline(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("08100f"))
	_root.draw_string(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
