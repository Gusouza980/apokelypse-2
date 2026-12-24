class_name VioletHud
extends SproutHud

## Aviso de tela do Ginásio de Violet: a biruta na beira para onde a corrente vai soprar. Só durante o aviso; com o vento no ar, a
## própria corrente se mostra.

const CLOTH: Array[Color] = [Color("dc6650"), Color("f6fafc")]
const DARK := Color("2a2140")


func _shown() -> bool:
	return _sway.call("playing") and int(_sway.get("phase")) == VioletWind.WARN


func _size() -> Vector2:
	return Vector2(96, 78)


func _picture(box: Rect2, beat: int) -> void:
	_root.draw_rect(box, Color("8fc4e8"))
	var d: Vector2 = _sway.get("dir")
	var flat := absf(d.x) > 0.5
	var from := box.get_center() - d * (34.0 if flat else 26.0)
	if flat:
		_root.draw_rect(Rect2(from.x - 3, box.position.y + 18, 6, box.size.y - 18), DARK)
	for pass_ in 2:
		for i in 6:
			var c := from + d * (6.0 + i * (11.0 if flat else 8.0)) + d.orthogonal() * roundf(sin(beat * 0.9 - i)) * 2.0
			var w := 30.0 - i * 3.0
			var size := Vector2(12, w) if flat else Vector2(w, 9)
			var r := Rect2((c - size * 0.5).round(), size)
			_root.draw_rect(r.grow(3) if pass_ == 0 else r, DARK if pass_ == 0 else CLOTH[i % 2])
