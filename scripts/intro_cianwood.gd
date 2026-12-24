extends GymIntro

## Cartão do Chuck, final do Ginásio de Cianwood (J8): o de sempre, com a cachoeira e o tatame no fundo
## (assets/arena/cianwood/card.png, de tools/paint_cianwood.py) e a faixa azul-mar com fio dourado.

const CARD := preload("res://assets/arena/cianwood/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("12344a")
	_band_edge = Color("ecc460")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
