extends GymIntro

## Cartão da Clair, final do Ginásio de Blackthorn (J12): o de sempre, com a Toca dos Dragões no fundo, lava de um lado e água do outro
## (assets/arena/blackthorn/card.png, de tools/paint_blackthorn.py), e a faixa roxa da capa dela com fio de jade.

const CARD := preload("res://assets/arena/blackthorn/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("241d4a")
	_band_edge = Color("78c0a0")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
