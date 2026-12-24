extends GymIntro

## Cartão da Jasmine, final do Ginásio de Olivine (J9): o de sempre, com o farol no penhasco e o facho sobre o mar no fundo
## (assets/arena/olivine/card.png, de tools/paint_olivine.py) e a faixa azul de noite com fio de latão.

const CARD := preload("res://assets/arena/olivine/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("16244a")
	_band_edge = Color("ecc25a")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
