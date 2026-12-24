extends GymIntro

## Cartão do raro gigante, final da Zona Safari (S2v): o de sempre, com o fim de tarde da savana no fundo
## (assets/arena/paddock/card.png, de tools/paint_paddock_arena.py) e a faixa de madeira escura da cerca com fio de corda.

const CARD := preload("res://assets/arena/paddock/card.png")
const PLANK := Color("3a241c")
const ROPE := Color("d4b054")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_band_fill = PLANK
	_band_edge = ROPE


## Pixel inteiro: a menor escala que cobre a janela, com o chão da figura na base da tela.
func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * Vector2(0.5, 1.0)).floor(), art * k), false, Color(1, 1, 1, a))
