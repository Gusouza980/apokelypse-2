class_name GoldenrodMilk
extends Node2D

## Garrafa de leite que a Miltank solta (Ginásio de Goldenrod, J5): voa até o lugar, espera o jogador e, no fim do tempo, pisca e
## some. São poucas por batida, então é nó. Quem cura é o GoldenrodRoll.

const REACH := 38.0
const FLY_S := 0.45

var life := 14.0
var _from := Vector2.ZERO
var _to := Vector2.ZERO
var _t := 0.0


func setup(from: Vector2, to: Vector2, secs: float) -> void:
	name = "GoldenrodMilk"
	_from = from
	_to = (to * 0.5).round() * 2.0
	life = secs
	position = from
	z_index = -1
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func taken_by(p: Vector2) -> bool:
	return _t >= FLY_S and position.distance_squared_to(p) < REACH * REACH


func _physics_process(delta: float) -> void:
	_t += delta
	position = _from.lerp(_to, minf(1.0, _t / FLY_S))
	if _t > life:
		queue_free()
	queue_redraw()


func _draw() -> void:
	if life - _t < 3.0 and int(_t * 8.0) % 2 == 0:
		return
	var up := sin(minf(1.0, _t / FLY_S) * PI) * 60.0 + (4.0 if int(_t * 3.0) % 2 == 0 else 0.0)
	draw_texture_rect_region(GoldenrodBall.BITS, Rect2(-32, -56.0 - snappedf(up, 2.0), 64, 64), Rect2(int(_t * 6.0) % 4 * 32, 0, 32, 32))
