extends GymIntro

## Cartão do Falkner, final do Ginásio de Violet (J2): o de sempre, com o alto da torre de manhã no fundo
## (assets/arena/violet/card.png, de tools/paint_violet_arena.gd) e a faixa violeta com fio creme.

const CARD := preload("res://assets/arena/violet/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("2c2558")
	_band_edge = Color("f0d9a8")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
