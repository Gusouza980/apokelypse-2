extends GymIntro

## Cartão do Enxame, final das Ruínas de Alph (J3): o de sempre, com a câmara funda no fundo e, no retrato, as letras em volta do
## núcleo (assets/arena/alph/card.png e swarm.png, de tools/paint_alph.py) no lugar do Unown sozinho.

const CARD := preload("res://assets/arena/alph/card.png")
const SWARM := preload("res://assets/arena/alph/swarm.png")


func play(g: Gyms.Gym) -> void:
	super.play(g)
	_portrait = SWARM
	_band_fill = Color("33213f")
	_band_edge = Color("e2c484")


func _draw_backdrop(view: Vector2, a: float) -> void:
	var art := CARD.get_size()
	var k := ceilf(maxf(view.x / art.x, view.y / art.y))
	draw_texture_rect(CARD, Rect2(((view - art * k) * 0.5).floor(), art * k), false, Color(1, 1, 1, a))
