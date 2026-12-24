class_name AlphHud
extends CanvasLayer

## Painel da palavra nas Ruínas de Alph: o sinal do efeito, as letras Unown em ordem com a letra comum embaixo (acesa a já pisada,
## piscando a seguinte), o tempo que resta e, na beira da tela, a seta para a letra seguinte fora da vista. A maldição tem painel
## próprio, em vermelho e com moldura dentada. Serve às câmaras (AlphWords) e à arena (ArenaAlph).

const INK := Color(0.05, 0.03, 0.05, 0.86)
const BOX := 58.0
const GAP := 6.0
const FOOT := Vector2(16, 66) ## canto de baixo à esquerda: px da beira ao painel
const EDGE := Vector2(90, 120)

## Lê: `asked`, `typed`, `spoken`, `left`, `rest`, `hush`, `curse`, `curse_n`, `playing()`, `asleep()`, `word_total()`,
## `mark_at()` e `curse_word()`.
var _w: Node
var _root: Control
var _font: Font


func setup(words: Node) -> void:
	_w = words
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
	var spoken := int(_w.get("spoken"))
	var word: String = AlphWords.WORDS[spoken if spoken >= 0 else int(_w.get("asked"))]
	var w := 74.0 + word.length() * (BOX + GAP) + 96.0
	var box := Rect2(FOOT.x, _root.size.y - FOOT.y - 92.0, w, 92.0)
	var asleep: bool = _w.call("asleep")
	var line := AlphGlyphs.BLUE[2] if spoken >= 0 or not asleep else Color("7a6a5a")
	_root.draw_rect(box, INK)
	_root.draw_rect(box, line, false, 3.0)
	AlphGlyphs.icon(_root, AlphWords.WORDS.find(word), box.position + Vector2(14, 15), 4.0, line)
	var typed := int(_w.get("typed"))
	for k in word.length():
		var c := box.position + Vector2(74.0 + k * (BOX + GAP) + BOX * 0.5, 34.0)
		var done := spoken >= 0 or k < typed
		var next := not asleep and k == typed
		var cell := Rect2(c - Vector2(BOX, 52.0) * 0.5, Vector2(BOX, 52.0))
		_root.draw_rect(cell, Color("123a78") if done else Color("4a3026") if not next else Color("8a5c30"))
		if next:
			_root.draw_rect(cell.grow(2 if beat % 6 < 3 else 0), Color("eafcff"), false, 3.0)
		AlphGlyphs.letter(_root, AlphGlyphs.index_of(word[k]), AlphGlyphs.LIT if done or next else AlphGlyphs.CARVED, c, 1.5, Color.WHITE if done or next else Color(1.9, 1.7, 1.5))
		_text(word[k], c + Vector2(0, 44), 17, Color("eafcff") if done or next else Color("c8a878"))
	var right := box.end.x - 50.0
	if spoken >= 0:
		_text("%d s" % ceili(float(_w.get("left"))), Vector2(right, box.position.y + 40), 24, Color("eafcff"))
		_bar(box, float(_w.get("left")) / float(_w.call("word_total")), AlphGlyphs.BLUE[2])
	elif asleep:
		_text("mudas" if float(_w.get("hush")) > 0.0 else "volta em", Vector2(right, box.position.y + 30), 14, Color("c8a878"))
		_text("%d s" % ceili(maxf(float(_w.get("rest")), float(_w.get("hush")))), Vector2(right, box.position.y + 56), 22, Color("e8d0a8"))
	else:
		_text("PISE", Vector2(right, box.position.y + 28), 16, Color("eafcff"))
		_text(word[typed], Vector2(right, box.position.y + 62), 32, AlphGlyphs.BLUE[2])
		_pointer(_w.call("mark_at"), AlphGlyphs.BLUE[2], AlphGlyphs.index_of(word[typed]), AlphGlyphs.LIT)
	_draw_curse(box.position.y - 14.0, beat)


## Painel da maldição: moldura dentada, letras em brasa e o que fazer.
func _draw_curse(foot: float, beat: int) -> void:
	var c := int(_w.get("curse"))
	if c < 0:
		return
	var word: String = _w.call("curse_word")
	var n := int(_w.get("curse_n"))
	var w := 74.0 + word.length() * (BOX + GAP) + 150.0
	var box := Rect2(FOOT.x, foot - 66.0, w, 66.0)
	_root.draw_rect(box, Color(0.14, 0.03, 0.05, 0.92))
	for k in int(w / 14.0):
		var h := 8.0 if (k + beat / 3) % 2 == 0 else 3.0
		_root.draw_rect(Rect2(box.position.x + k * 14.0, box.position.y - h, 14.0, h), AlphGlyphs.EMBERS[2])
	_root.draw_rect(box, AlphGlyphs.EMBERS[3], false, 3.0)
	AlphGlyphs.icon(_root, 3 + c, box.position + Vector2(14, 10), 4.0, AlphGlyphs.EMBERS[3])
	for k in word.length():
		var at := box.position + Vector2(74.0 + k * (BOX + GAP) + BOX * 0.5, 33.0)
		_root.draw_rect(Rect2(at - Vector2(BOX, 52) * 0.5, Vector2(BOX, 52)), Color("6a1626") if k < n else Color("2a1018"))
		AlphGlyphs.letter(_root, AlphGlyphs.index_of(word[k]), AlphGlyphs.EMBER if k < n else AlphGlyphs.CARVED, at, 1.5, Color.WHITE if k < n else Color(2.4, 1.6, 1.6))
	_text("DESFAÇA:", Vector2(box.end.x - 74, box.position.y + 28), 16, AlphGlyphs.EMBERS[3])
	_text("pise numa letra", Vector2(box.end.x - 74, box.position.y + 50), 15, Color("ffe8d0"))
	if n > 0:
		_pointer(_w.call("curse_mark"), AlphGlyphs.EMBERS[3], AlphGlyphs.index_of(word[0]), AlphGlyphs.EMBER)


func _bar(box: Rect2, k: float, color: Color) -> void:
	_root.draw_rect(Rect2(box.position.x + 6, box.end.y - 9, roundf((box.size.x - 12) * clampf(k, 0.0, 1.0)), 4), color)


## Letra pedida fora da vista: a letra na beira da tela, com a seta para ela.
func _pointer(at: Vector2, color: Color, n: int, row: int) -> void:
	if at == Vector2.INF:
		return
	var screen := _root.get_viewport().get_canvas_transform() * at
	var mid := _root.size * 0.5
	if Rect2(Vector2(20, 20), _root.size - Vector2(40, 40)).has_point(screen):
		return
	var d := (screen - mid).normalized()
	var half := mid - EDGE
	var c := (mid + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))).round()
	_root.draw_rect(Rect2(c - Vector2(30, 30), Vector2(60, 60)), INK)
	_root.draw_rect(Rect2(c - Vector2(30, 30), Vector2(60, 60)), color, false, 3.0)
	AlphGlyphs.letter(_root, n, row, c, 1.5)
	var side := Vector2(-d.y, d.x)
	for e in range(-5, 6):
		var q := (c + d * (52.0 - absf(e) * 3.0) + side * e * 4.0).round()
		_root.draw_rect(Rect2(q - Vector2(5, 5), Vector2(10, 10)), INK)
	for e in range(-5, 6):
		var q := (c + d * (52.0 - absf(e) * 3.0) + side * e * 4.0).round()
		_root.draw_rect(Rect2(q - Vector2(3, 3), Vector2(6, 6)), color)


func _text(s: String, at: Vector2, size: int, color: Color) -> void:
	var w := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_root.draw_string_outline(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color("1a100c"))
	_root.draw_string(_font, (at - Vector2(w * 0.5, 0)).round(), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
