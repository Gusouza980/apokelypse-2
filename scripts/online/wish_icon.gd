extends Control

## Estrela desenhada (sem textura): carta na lista de desejos (plano 2026-12-13-online-wishlist). Ocupa o maior quadrado
## centrado no retângulo do controle, com contorno escuro e um brilho na ponta de cima.

var color := Color("ffd23f")
var outline := Color("1a1008")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var side := minf(size.x, size.y)
	var center := size * 0.5 + Vector2(0, side * 0.04)
	var outer := side * 0.5
	var inner := outer * 0.45
	var points := PackedVector2Array()
	for i in 10:
		var r := outer if i % 2 == 0 else inner
		var a := -PI * 0.5 + float(i) * PI / 5.0
		points.append(center + Vector2(cos(a), sin(a)) * r)
	var ring := points.duplicate()
	ring.append(points[0])
	draw_colored_polygon(points, color)
	draw_polyline(ring, outline, maxf(1.5, side * 0.08), true)
	draw_circle(center + Vector2(0, -outer * 0.42), maxf(1.0, side * 0.07), color.lightened(0.55))
