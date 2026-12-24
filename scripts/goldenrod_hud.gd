class_name GoldenrodHud
extends SproutHud

## Aviso de tela do Ginásio de Goldenrod: a Miltank enrolada (ou a bola de corda, na arena) na beira de onde ela vem, quando mira ou rola fora da vista.


func _shown() -> bool:
	return _sway.call("playing") and int(_sway.get("phase")) == GoldenrodRoll.WARN


func _size() -> Vector2:
	return Vector2(88, 88)


func _picture(box: Rect2, beat: int) -> void:
	_root.draw_rect(box, Color("52308c"))
	var row := GoldenrodBall.facing(-(_sway.get("dir") as Vector2))
	_root.draw_texture_rect_region(GoldenrodBall.SHEETS[int(_sway.get("kind"))], box, Rect2(Vector2(beat % 8, row) * GoldenrodBall.CELL, Vector2(GoldenrodBall.CELL, GoldenrodBall.CELL)))
