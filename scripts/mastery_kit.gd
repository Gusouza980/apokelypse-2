class_name MasteryKit
extends RefCounted

## Peças desenhadas da Maestria, usadas pela tela do acampamento (mastery_ui.gd) e pela seção do fim da run
## (run_end_ui.gd): as 3 medalhas de um tipo e a barra até a próxima medalha. Desenho num `draw` só (sem nó por
## medalha).

const MEDAL := 14.0 ## lado de cada medalha
const MEDAL_GAP := 4.0
const DIM := Color(0.06, 0.08, 0.07)
const DIM_EDGE := Color("3d5546")


## As 3 medalhas: `count` ganhas na cor `tint`; as `fresh` últimas delas são novas desta run (aro dourado).
static func medals(count: int, fresh: int, tint: Color, total := 3) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(MEDAL * total + MEDAL_GAP * (total - 1), MEDAL)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.set_meta("count", count)
	c.set_meta("fresh", fresh)
	c.set_meta("tint", tint)
	c.draw.connect(func() -> void: _draw_medals(c, total))
	return c


## Troca o que as medalhas mostram (a tela do acampamento reaproveita o nó).
static func set_medals(c: Control, count: int, fresh: int, tint: Color) -> void:
	c.set_meta("count", count)
	c.set_meta("fresh", fresh)
	c.set_meta("tint", tint)
	c.queue_redraw()


static func _draw_medals(c: Control, total: int) -> void:
	draw_medals(c, Vector2(0.0, c.size.y * 0.5), int(c.get_meta("count")), int(c.get_meta("fresh")), c.get_meta("tint"), total)


## As medalhas desenhadas direto num CanvasItem (dentro do _draw dele): `left` é a ponta esquerda, na linha do meio.
## Usado também pelo aviso de medalha da HUD (hud_medal.gd).
static func draw_medals(c: CanvasItem, left: Vector2, count: int, fresh: int, tint: Color, total := 3) -> void:
	var first_new := count - fresh
	var r := MEDAL * 0.5
	var cy := left.y
	for i in total:
		var at := Vector2(left.x + r + float(i) * (MEDAL + MEDAL_GAP), cy)
		if i < count:
			if i >= first_new:
				c.draw_circle(at, r + 2.0, Color(UiStyle.GOLD, 0.35))
			c.draw_circle(at, r, tint.darkened(0.45))
			c.draw_circle(at, r - 2.0, tint)
			c.draw_circle(at + Vector2(-1.5, -1.5), 1.6, tint.lightened(0.55))
			c.draw_arc(at, r, 0.0, TAU, 16, tint.lightened(0.25), 1.0)
			if i >= first_new:
				c.draw_arc(at, r + 1.0, 0.0, TAU, 20, UiStyle.GOLD, 2.0)
		else:
			c.draw_circle(at, r, DIM)
			c.draw_arc(at, r - 0.5, 0.0, TAU, 16, DIM_EDGE, 1.0)


## Barra até a próxima medalha: `frac` (0..1) cheia na cor `tint`.
static func bar(frac: float, tint: Color, height := 8.0) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.custom_minimum_size = Vector2(0, height)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.set_meta("frac", frac)
	c.set_meta("tint", tint)
	c.draw.connect(func() -> void: _draw_bar(c))
	return c


static func set_bar(c: Control, frac: float, tint: Color) -> void:
	c.set_meta("frac", frac)
	c.set_meta("tint", tint)
	c.queue_redraw()


static func _draw_bar(c: Control) -> void:
	var frac := clampf(float(c.get_meta("frac")), 0.0, 1.0)
	var tint: Color = c.get_meta("tint")
	var r := Rect2(Vector2.ZERO, c.size)
	c.draw_rect(r, DIM)
	if frac > 0.0:
		c.draw_rect(Rect2(1, 1, maxf(1.0, (r.size.x - 2.0) * frac), r.size.y - 2.0), tint)
		c.draw_rect(Rect2(1, 1, maxf(1.0, (r.size.x - 2.0) * frac), 1.0), tint.lightened(0.35))
	c.draw_rect(r, DIM_EDGE, false, 1.0)


## Fração da barra: abates acumulados sobre o limiar da próxima medalha.
static func frac_of(have: int, need: int) -> float:
	return clampf(float(have) / float(need), 0.0, 1.0) if need > 0 else 1.0


## "1.234 / 3.000".
static func count_text(have: int, need: int) -> String:
	return "%s / %s" % [UiStyle.thousands(have), UiStyle.thousands(need)]
