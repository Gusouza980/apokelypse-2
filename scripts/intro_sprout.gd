extends GymIntro

## Cartão do Ancião Li, final da Torre Sprout (J1): o de sempre, com o alto da torre à noite no fundo
## (assets/arena/sprout/card.png, de tools/paint_sprout_arena.gd) e a faixa de laca com fio dourado.

const CARD := preload("res://assets/arena/sprout/card.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = Color("4a141a")
	_band_edge = Color("dfb45c")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
