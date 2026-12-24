class_name BlackthornHud
extends CanvasLayer

## Painel da toca. Sempre: o relógio da bacia mais perto do jogador (o que ela tem, para o que vai e quanto falta), que cresce no aviso.
## Até o jogador usar TEACH estátuas, a regra em dois quadros desenhados. O ovo que acordou tem painel próprio e a seta na beira da tela.
## Serve ao salão (BlackthornTide) e à arena da Clair (que tem `tip`).

const INK := Color(0.075, 0.047, 0.11, 0.92)
const CELL := Vector2(132, 88)
const FOOT := Vector2(16, 66)
const EDGE := Vector2(90, 120)
const TEACH := 2
const LIT := Color("78c0a0")
const DIM := Color("6f6480")
const LAVA := Color("ff802e")
const WATER := Color("4cc4c4")
## 17 × 9: 'o' o jogador, '#' a laje e a estátua, '=' o jato, 'w' a bacia.
const ICONS: Array = [
	["..........####...", "..o......######..", ".ooo.....##.###..", "..o......######..", ".o.o.......####..", "+++++...######...", ".+++....#######..", "........########.", "................."],
	["####.............", "#.###.......x....", "#####======.xx...", "##..=========xx..", "#####======.xx...", "####........x....", ".................", "wwwwww..wwwwww...", "wwwwww..wwwwww..."]]
const NAMES: Array[String] = ["PISE NA LAJE", "ELA CUSPE A BACIA"]

var _w: Node
var _p: BlackthornPools
var _s: BlackthornStatues
var _root: Control
var _font: Font


func setup(owner_: Node) -> void:
	_w = owner_
	_p = owner_.get("pools")
	_s = owner_.get("statues")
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
	if _s.spat < TEACH:
		top -= CELL.y
		for k in 2:
			var on := (_s.on >= 0) == (k == 1)
			var box := Rect2(FOOT.x + float(k) * (CELL.x + 6.0), top, CELL.x, CELL.y)
			_root.draw_rect(box, INK)
			_root.draw_rect(box, LIT if on else DIM, false, 4.0 if on else 2.0)
			_icon(ICONS[k], box.position + Vector2(CELL.x * 0.5 - 51.0, 10.0), on, beat)
			_text(NAMES[k], Vector2(box.get_center().x, box.end.y - 9.0), 11, Color.WHITE if on else Color("b4a8c0"))
		top -= 10.0
	top = _clock(top, beat)
	if _w.has_method("alert") and bool(_w.call("alert")):
		_nest(top, beat)
	elif _w.has_method("tip") and str(_w.call("tip")) != "":
		_panel(top, _w.call("tip"), 54.0)


## O relógio: selo de agora, seta, selo do que vem e os gomos que faltam.
func _clock(foot: float, beat: int) -> float:
	var player := get_tree().get_first_node_in_group("player") as Node2D
	if player == null or _p.count == 0:
		return foot
	var i := int(_w.call("near_pool", player.global_position))
	var el := int(_p.el[i])
	var flip := _p.phase[i] == BlackthornPools.FLIP
	var warn := _p.phase[i] == BlackthornPools.WARN
	var box := Rect2(FOOT.x, foot - 58.0, 270, 58)
	_root.draw_rect(box, INK)
	_root.draw_rect(box, Color.WHITE if warn and beat % 4 < 2 else DIM, false, 4.0 if warn else 2.0)
	BlackthornMarks.seal(_root, 1 - el if flip else el, box.position + Vector2(32, 29), not flip and not (warn and beat % 4 < 2))
	OlivineMarks.chevron(_root, box.position + Vector2(66, 29), Vector2.RIGHT, Color.WHITE if warn or flip else DIM, 9.0)
	BlackthornMarks.seal(_root, el if flip else 1 - el, box.position + Vector2(98, 29), warn or flip)
	var left := clampf(_p.until(i) / (_p.dwell + _p.warn), 0.0, 1.0)
	_text("CHOQUE!" if flip else "SAIA DA BACIA!" if warn else "TROCA DA BACIA", box.position + Vector2(192, 25), 13, Color.WHITE if warn or flip else Color("d8cce0"))
	for k in 8:
		_root.draw_rect(Rect2(box.position + Vector2(130 + 16 * k, 34), Vector2(13, 11)), (Color.WHITE if warn else LAVA if el == 0 else WATER) if left * 8.0 > float(k) + 0.02 else Color("3a2f4a"))
	return foot - 70.0


func _nest(foot: float, beat: int) -> void:
	var got: Array = _w.get("got")
	var need := "falta a gota: espere a água" if bool(got[0]) else "falta a chama: espere a lava" if bool(got[1]) else "pise na laje da estátua do ninho"
	var box := _panel(foot, "OVO ACORDADO|" + need, 66.0)
	var left := clampf(float(_w.get("nest_t")) / float(_w.get("nest_len")), 0.0, 1.0)
	_root.draw_rect(Rect2(box.position.x + 60, box.end.y - 16, roundf(210.0 * left), 7), Color.WHITE if left < 0.25 and beat % 6 < 3 else LIT)
	for el in 2:
		BlackthornMarks.seal(_root, el, box.position + Vector2(28 + 280 * el, 34), bool(got[el]))
	_pointer(BlackthornLayout.NESTS[int(_w.get("nest"))])


func _panel(foot: float, text: String, tall: float) -> Rect2:
	var box := Rect2(FOOT.x, foot - tall, 336, tall)
	_root.draw_rect(box, INK)
	for q in 21: # moldura de escamas
		_root.draw_rect(Rect2(box.position.x + q * 16.0, box.position.y - 4.0, 14, 4), LIT)
		_root.draw_rect(Rect2(box.position.x + q * 16.0 + 4.0, box.position.y - 8.0, 6, 4), LIT)
	_root.draw_rect(box, LIT, false, 3.0)
	_text(text.get_slice("|", 0), Vector2(box.get_center().x, box.position.y + 22), 15, Color.WHITE)
	_text(text.get_slice("|", 1), Vector2(box.get_center().x, box.position.y + 40), 13, Color("c8eecc"))
	return box


func _pointer(at: Vector2) -> void:
	var screen := _root.get_viewport().get_canvas_transform() * at
	if Rect2(Vector2(20, 20), _root.size - Vector2(40, 40)).has_point(screen):
		return
	var mid := _root.size * 0.5
	var d := (screen - mid).normalized()
	var half := mid - EDGE
	var c := (mid + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))).round()
	_root.draw_rect(Rect2(c - Vector2(32, 34), Vector2(64, 68)), INK)
	_root.draw_rect(Rect2(c - Vector2(32, 34), Vector2(64, 68)), LIT, false, 3.0)
	_root.draw_texture_rect_region(BlackthornEgg.TEX, Rect2(c - Vector2(26, 34), Vector2(53, 64)), Rect2(40, 0, 40, 48))
	OlivineMarks.chevron(_root, c + d * 54.0, d, Color.WHITE, 15.0)


func _icon(rows: Array, at: Vector2, on: bool, beat: int) -> void:
	var el := (beat / 8) % 2
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var c := Color("c4bace")
			match row[x]:
				".":
					continue
				"o":
					c = Color("ffd45c")
				"+":
					c = LIT
				"x":
					c = Color("cc5458")
				"=", "w":
					c = LAVA if el == 0 else WATER
			_root.draw_rect(Rect2(at + Vector2(x, y) * 6.0, Vector2(6, 6)), c if on else c.lerp(Color("382e4a"), 0.55))


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_root.draw_string_outline(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("150d1e"))
	_root.draw_string(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
