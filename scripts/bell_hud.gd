class_name BellHud
extends CanvasLayer

## Painel da Torre Sino. No mapa: o andar, os três Grandes Sinos, quantos sinos a corrente precisa e o que fazer agora; embaixo, o que
## cada sino faz, com o desenho dele. Na arena (arena_bell.gd), só a regra da luta.

const INK := Color(0.055, 0.050, 0.075, 0.92)
const LINE := Color("9a8450")
const PAPER := Color("fff4dc")
const DIM := Color("b9b2a2")
const BOX := Vector2(262, 144)
const FOOT := Vector2(16, 66)

var _w: Node
var _root: Control
var _font: Font


func setup(owner_: Node) -> void:
	_w = owner_
	layer = 9
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.draw.connect(_draw_root)
	add_child(_root)
	_font = ThemeDB.fallback_font


func _process(_delta: float) -> void:
	_root.visible = bool(_w.call("playing"))
	if _root.visible:
		_root.queue_redraw()


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 90)
	var song := _w as BellSong
	var box := Rect2(FOOT.x, _root.size.y - FOOT.y - BOX.y, BOX.x, BOX.y)
	_root.draw_rect(box, INK)
	_root.draw_rect(box, LINE, false, 3.0)
	var x := box.position.x + 12.0
	var y := box.position.y
	var ch: BellChime = _w.get("chime")
	if song == null:
		_text("SINOS CONTRA O HO-OH", Vector2(x, y + 24), 15, Color.WHITE)
		BellMarks.beads(_root, Vector2(x + 36, y + 48), 3, 3, beat % 6 < 3)
		_text("a 3ª onda o derruba", Vector2(x + 84, y + 53), 13, PAPER)
		var n := 0
		for i in ch.size():
			n += 1 if ch.can(i) else 0
			_bell(Vector2(x + 14 + 38 * i, y + 88), ch.kind[i], ch.can(i), i == ch.near)
		_text("ande contra um sino, longe dele", Vector2(x, y + 124), 12, DIM)
		return
	var f := BellLayout.floor_now
	_text(BellLayout.NAMES[f], Vector2(x, y + 24), 15, Color.WHITE)
	for k in 3: # os Grandes Sinos, do térreo ao alto
		_bell(Vector2(box.end.x - 66 + 24 * k, y + 20), BellLayout.GREAT, song.awake[k] == 1, k == f and beat % 8 < 4)
	var need := ch.need[song.great()]
	var line := "corrente de %d sinos abre a escada" % need
	if song.awake[f] == 1:
		line = "Grande Sino acordado" if f == 2 else "escada aberta: suba"
	elif f == 2:
		line = "corrente de %d: o último Grande Sino" % need
	elif BellLayout.open[f] == 1:
		line = "escada aberta; faltou o Grande Sino"
	var hot := song.hint_s > 0.0
	_text(song.hint if hot else line, Vector2(x, y + 45), 12 if hot else 13, Color("ffd873") if hot else PAPER, box.size.x - 20.0)
	var rows: Array[String] = ["fere a horda", "atordoa, puxa gemas", "dano e cura"]
	for k in 3:
		_bell(Vector2(x + 10, y + 66 + 21 * k), k, true, ch.near >= 0 and ch.kind[ch.near] == k)
		_text(rows[k], Vector2(x + 30, y + 71 + 21 * k), 13, Color.WHITE if ch.near >= 0 and ch.kind[ch.near] == k else DIM)
	_text("ande contra um sino para tocá-lo", Vector2(x, y + 135), 12, DIM)


## Miniatura do sino, por tipo: sino, redoma com tira, cacho de guizos, sino largo.
func _bell(at: Vector2, kind: int, on: bool, hot: bool) -> void:
	var c := BellSong.KIND_COLOR[kind] if on else Color("5a5560")
	at = at.round()
	if hot:
		_root.draw_rect(Rect2(at - Vector2(11, 11), Vector2(22, 22)), Color(1, 1, 1, 0.22))
	match kind:
		BellLayout.GLASS:
			_root.draw_circle(at - Vector2(0, 3), 7.0, c)
			_root.draw_rect(Rect2(at + Vector2(-2, 4), Vector2(4, 6)), PAPER if on else c)
		BellLayout.SUZU:
			for q: Vector2 in [Vector2(0, -5), Vector2(-5, 3), Vector2(5, 3)]:
				_root.draw_circle(at + q, 4.5, c)
				_root.draw_rect(Rect2(at + q + Vector2(-2, 1), Vector2(4, 1)), INK)
		_:
			var w := 9.0 if kind == BellLayout.GREAT else 7.0
			_root.draw_colored_polygon(PackedVector2Array([at + Vector2(-3, -8), at + Vector2(3, -8), at + Vector2(w - 2, 3), at + Vector2(w, 7), at + Vector2(-w, 7), at + Vector2(-w + 2, 3)]), c)
			_root.draw_rect(Rect2(at + Vector2(-w + 2, 1), Vector2(w * 2 - 4, 2)), INK)


func _text(s: String, at: Vector2, size: int, color: Color, wide := -1.0) -> void:
	if wide > 0.0:
		while size > 9 and _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > wide:
			size -= 1
	_root.draw_string_outline(_font, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("0a0b10"))
	_root.draw_string(_font, at.round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
