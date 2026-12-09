extends Node2D

## Piso da arena da fenda: círculo fechado, no raio do jogo antigo (11 tiles).

const RADIUS := 11.0 * 32.0

var tint := Color("b48aff")


func _ready() -> void:
	z_index = -1


func _draw() -> void:
	draw_rect(Rect2(-1400, -1400, 2800, 2800), Color(0.015, 0.01, 0.04, 0.94))
	draw_circle(Vector2.ZERO, RADIUS + 18.0, Color(0.05, 0.02, 0.1))
	draw_circle(Vector2.ZERO, RADIUS, Color(0.07, 0.05, 0.12))
	for i in 7:
		var r := 40.0 + float(i) * 46.0
		var a := 0.18 + 0.08 * sin(Time.get_ticks_msec() / 700.0 + float(i))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 72, Color(tint.r, tint.g, tint.b, a), 2.0, true)
	for i in 10:
		var ang := TAU * float(i) / 10.0
		draw_line(Vector2.from_angle(ang) * 36.0, Vector2.from_angle(ang) * (RADIUS - 16.0), Color(tint.r, tint.g, tint.b, 0.28), 2.0)
	draw_arc(Vector2.ZERO, RADIUS - 8.0, 0.0, TAU, 80, Color(tint.r, tint.g, tint.b, 0.9), 6.0, true)
	draw_circle(Vector2(0, 4), 28.0, Color(0, 0, 0, 0.45))
