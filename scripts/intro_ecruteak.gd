extends GymIntro

## Cartão do Morty, final do Ginásio de Ecruteak (J7): o de sempre, com o palco à luz de velas no fundo
## (assets/arena/ecruteak/card.png, de tools/paint_ecruteak.py) e a faixa índigo com fio lilás.

const CARD := preload("res://assets/arena/ecruteak/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("241d44")
	_band_edge = Color("b49cec")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
