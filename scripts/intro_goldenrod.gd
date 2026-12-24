extends GymIntro

## Cartão da Whitney, final do Ginásio de Goldenrod (J5): o de sempre, com a galeria acesa no fundo
## (assets/arena/goldenrod/card.png, de tools/paint_goldenrod.py) e a faixa ameixa com fio rosa.

const CARD := preload("res://assets/arena/goldenrod/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("4a1f4e")
	_band_edge = Color("ff8fc0")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
