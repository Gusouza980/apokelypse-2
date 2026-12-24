class_name SproutHud
extends CanvasLayer

## Aviso de tela da Torre Sprout: o sino que toca aparece na beira para onde o piso vai pender, com as setas da queda. Some com o
## piso no nível.

const SCALE := 3.0
const ROOM := Vector2(120, 118) ## beira livre do resto do HUD
const ARROW: Array[Color] = [Color("1c0c08"), Color("ffcf5a"), Color("fff6cf")]

var _sway: Node ## SproutSway no salão, ArenaSprout no final: `phase`, `dir` e `playing()`
var _root: Control


func setup(sway: Node) -> void:
	_sway = sway
	layer = 9
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_root.draw.connect(_draw_root)
	add_child(_root)


func _process(_delta: float) -> void:
	_root.visible = _shown()
	if _root.visible:
		_root.queue_redraw()


func _shown() -> bool:
	return _sway.call("playing") and int(_sway.get("phase")) in [SproutSway.WARN, SproutSway.TILT]


## Tamanho da figura na tela.
func _size() -> Vector2:
	return Vector2(38, 28) * SCALE


## Só o sino, sem o cavalete.
func _picture(box: Rect2, beat: int) -> void:
	var frame := SproutArt.Piece.BELL if int(_sway.get("phase")) == SproutSway.TILT else ([SproutArt.Piece.BELL, SproutArt.Piece.BELL_L, SproutArt.Piece.BELL, SproutArt.Piece.BELL_R][beat % 4] as int)
	_root.draw_texture_rect_region(SproutArt.ART, box, Rect2(SproutArt.region(frame).position + Vector2(29, 24), Vector2(38, 28)))


func _draw_root() -> void:
	var mid := _root.size * 0.5
	var d: Vector2 = _sway.get("dir")
	var half := mid - ROOM
	var at := mid + d * minf(half.x / maxf(absf(d.x), 0.001), half.y / maxf(absf(d.y), 0.001))
	at = at.round()
	var beat := int(Time.get_ticks_msec() / 110)
	var size := _size()
	var box := Rect2(at - size * 0.5, size)
	_root.draw_rect(box.grow(9), Color(0.05, 0.02, 0.03, 0.72))
	_root.draw_rect(box.grow(9), ARROW[1], false, 3.0)
	_picture(box, beat)
	var n := Vector2(-d.y, d.x)
	for k in 3:
		var c := at + d * (size.x * 0.5 * absf(d.x) + size.y * 0.5 * absf(d.y) + 22.0 + k * 15.0)
		for pass_ in 2:
			for e in range(-5, 6):
				var q := (c + n * e * 3.0 - d * absf(e) * 3.0).round()
				if pass_ == 0:
					_root.draw_rect(Rect2(q - Vector2(3, 3), Vector2(10, 10)), ARROW[0])
				else:
					_root.draw_rect(Rect2(q, Vector2(4, 4)), ARROW[2 if beat % 3 == k else 1])
