class_name AlphDoor
extends Node2D

## Porta com mural de um cofre das Ruínas de Alph (peça única): afunda no chão quando uma palavra é escrita na câmara dela. Só
## desenho e relógio; o terreno é do AlphLayout (quem abre é o AlphWords).

const ART := preload("res://assets/maps/alph_door.png")
const SIZE := Vector2(96, 60)
const SINK_S := 1.6
const STEPS := 15.0
const Parts := preload("res://scripts/fx_particles.gd")

var _v := 0
var _t := -1.0
var _step := 0


func setup(v: int) -> void:
	_v = v
	var box := AlphLayout.DOORS[v]
	position = Vector2((box.position.x + box.size.x * 0.5) * 32.0, box.end.y * 32.0)
	z_index = -4
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func open() -> void:
	_t = 0.0
	Sfx.at(Sfx.TEMPLE_CREAK, position)


func _process(delta: float) -> void:
	if _t < 0.0 or _step >= int(STEPS):
		return
	_t += delta
	var s := mini(int(STEPS), int(_t / SINK_S * STEPS))
	if s != _step:
		_step = s
		Parts.burst(get_tree(), Parts.DUST, position + Vector2(-70 + (s * 53) % 140, -4), 4, 80.0, -PI * 0.5, 2.4, AlphWords.DUST, 7.0, 0.5)
		queue_redraw()


## Afunda: o alto da laje desce e o pé some no chão. No fim fica só a soleira.
func _draw() -> void:
	var rows := roundf(SIZE.y * (1.0 - float(_step) / STEPS))
	if rows > 0.0:
		draw_texture_rect_region(ART, Rect2(-SIZE.x, -rows * 2.0 + 4.0, SIZE.x * 2.0, rows * 2.0), Rect2(_v * SIZE.x, 0, SIZE.x, rows))
	if _step > 0:
		draw_rect(Rect2(-80, -4, 160, 6), Color("2a1a18"))
		draw_rect(Rect2(-80, 2, 160, 2), Color("d8b27a"))
