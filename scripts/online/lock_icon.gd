extends Control

## Cadeado desenhado (sem textura): carta reservada numa proposta de troca aberta (plano 2026-12-13-online-trades).
## Ocupa o retângulo do controle; o arco fica na metade de cima e o corpo na de baixo.

var color := Color("ffd23f")
var outline := Color("1a1008")


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var w := size.x
	var h := size.y
	var body := Rect2(w * 0.1, h * 0.44, w * 0.8, h * 0.54)
	var center := Vector2(w * 0.5, h * 0.44)
	var r := w * 0.27
	var thick := maxf(2.0, w * 0.13)
	draw_arc(center, r, PI, TAU, 12, outline, thick + 2.0)
	draw_line(center + Vector2(-r, 0), center + Vector2(-r, h * 0.06), outline, thick + 2.0)
	draw_line(center + Vector2(r, 0), center + Vector2(r, h * 0.06), outline, thick + 2.0)
	draw_arc(center, r, PI, TAU, 12, color.darkened(0.15), thick)
	draw_line(center + Vector2(-r, 0), center + Vector2(-r, h * 0.06), color.darkened(0.15), thick)
	draw_line(center + Vector2(r, 0), center + Vector2(r, h * 0.06), color.darkened(0.15), thick)
	draw_rect(body.grow(1.0), outline)
	draw_rect(body, color)
	draw_rect(Rect2(body.position, Vector2(body.size.x, body.size.y * 0.25)), color.lightened(0.25))
	var hole := Vector2(w * 0.5, body.position.y + body.size.y * 0.45)
	draw_circle(hole, maxf(1.5, w * 0.08), outline)
	draw_rect(Rect2(hole.x - maxf(1.0, w * 0.04), hole.y, maxf(2.0, w * 0.08), body.size.y * 0.3), outline)
