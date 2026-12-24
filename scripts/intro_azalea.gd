extends GymIntro

## Cartão do Bugsy, final do Ginásio de Azalea (J4): o de sempre, com a rotunda da estufa no fundo
## (assets/arena/azalea/card.png, de tools/paint_azalea.py) e a faixa verde-escura com fio de seda.

const CARD := preload("res://assets/arena/azalea/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("17332c")
	_band_edge = Color("cfe3d0")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
