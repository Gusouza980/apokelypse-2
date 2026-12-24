class_name CianwoodHud
extends CanvasLayer

## Painel das comportas de Cianwood (J8): as três marcas da represa e, por leito, o desenho dele, a carga que o espera e o estado (a
## seta que corre no aviso, o tempo quando a água vem sozinha). Só lê CianwoodSluice.

const FOOT := Vector2(16, 66) ## canto de baixo à esquerda
const SIZE := Vector2(236, 104)
const INK := Color(0.07, 0.08, 0.13, 0.86)
const EDGE := Color("bb875a")
const PALE := Color("fffbec")
const GOLD := Color("ecc460")

var _ev: CianwoodSluice
var _root: Control
var _font: Font


func setup(ev: CianwoodSluice) -> void:
	_ev = ev
	layer = 9
	_font = ThemeDB.fallback_font
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.draw.connect(_draw_root)
	add_child(_root)


func _process(_delta: float) -> void:
	_root.visible = _ev.playing()
	if _root.visible:
		_root.queue_redraw()


func _bit(at: Vector2, cell: Vector2i, size := 48.0, tint := Color.WHITE) -> void:
	_root.draw_texture_rect_region(CianwoodArt.BITS, Rect2(at.round(), Vector2(size, size)), Rect2(cell * 32, Vector2(32, 32)), tint)


func _draw_root() -> void:
	var beat := int(Time.get_ticks_msec() / 110)
	var box := Rect2(Vector2(FOOT.x, _root.size.y - FOOT.y - SIZE.y), SIZE)
	_root.draw_rect(box, INK)
	_root.draw_rect(box, EDGE, false, 3.0)
	# As marcas: gota cheia, enchendo ou vazia.
	for k in 3:
		var at := box.position + Vector2(6, 4 + k * 32)
		_bit(at, Vector2i(4, 1), 32)
		var full := clampf(_ev.level - k, 0.0, 1.0)
		var h := floorf(full * 32.0) # px da célula de 32
		if h > 0.0:
			_root.draw_texture_rect_region(CianwoodArt.BITS, Rect2(at + Vector2(0, 32 - h), Vector2(32, h)), Rect2(96, 64 - h, 32, h))
	for b in CianwoodSluice.BEDS:
		var y := box.position.y + 4 + b * 48
		var phase := _ev.phase[b]
		if phase != CianwoodSluice.DRY:
			_root.draw_rect(Rect2(box.position.x + 42, y, SIZE.x - 48, 47), Color("1e6076") if phase == CianwoodSluice.FLOOD or beat % 4 < 2 else Color("bb875a"))
		_bit(Vector2(box.position.x + 44, y), Vector2i(6 + b, 1))
		if phase != CianwoodSluice.DRY:
			for k in 3:
				_bit(Vector2(box.position.x + 92 + k * 26, y), Vector2i(5, 1), 48, Color.WHITE if beat % 3 == k else Color(1, 1, 1, 0.35))
		elif _ev.cargo[b] >= 0:
			_bit(Vector2(box.position.x + 98, y - 2), Vector2i(_ev.cargo[b], 0))
			for k in 2: # a carga pede duas marcas
				_bit(Vector2(box.position.x + 144 + k * 20, y + 12), Vector2i(3 if _ev.marks() > k else 4, 1), 24)
		if phase == CianwoodSluice.DRY and _ev.next_bed == b and _ev.due() >= 0.0:
			var due := _ev.due()
			_root.draw_string(_font, Vector2(box.end.x - 46, y + 32), "%d s" % ceili(due), HORIZONTAL_ALIGNMENT_CENTER, 40, 18, GOLD if due > 3.0 or beat % 4 < 2 else PALE)
