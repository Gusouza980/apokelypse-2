extends GymIntro

## Cartão do Pryce, final do Ginásio de Mahogany (J11): o de sempre, com a casa de inverno na neve ao fundo
## (assets/arena/mahogany/card.png, de tools/paint_mahogany.py) e a faixa de mogno com fio de gelo.

const CARD := preload("res://assets/arena/mahogany/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("35131a")
	_band_edge = Color("a4e0ea")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
