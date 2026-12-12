extends "res://tools/pixel_painter.gd"

## godot --headless --script tools/paint_cerulean.gd
## Duas famílias de afloramentos, quatro pilares, arco e folhas do portão.
const ROCK := [Color("071021"), Color("101f36"), Color("193650"), Color("28526a"), Color("407896")]
const AQUA := [Color("212754"), Color("31569b"), Color("318eb8"), Color("49d9db"), Color("c1fff1")]
const IRIS := [Color("25194b"), Color("453587"), Color("7555c0"), Color("bb91ff"), Color("ffddff")]


func _initialize() -> void:
	atlas = Image.create(384, 400, false, Image.FORMAT_RGBA8)
	rng.seed = 150
	for row in 3:
		for col in 4:
			origin = Vector2i(col * 96 + 48, row * 80 + 58)
			outcrop(col, row)
	clip = Rect2i(-112, -135, 224, 160)
	origin = Vector2i(112, 375)
	gate()
	origin = Vector2i(272, 320)
	clip = Rect2i(-42, -74, 84, 74)
	for side in [-1, 1]:
		for i in range(5, -1, -1):
			prism(side * (i * 8 + 3), 2, 9, 112 - i * 5, side * 14, IRIS if i % 3 == 0 else AQUA)
		for y in range(-74, 0):
			var x := roundi(absf(y + 37) * 0.65)
			dot(side * x, y, IRIS[3])
			dot(side * (x + 1), y, IRIS[1])
			dot(side, y, IRIS[4])
	eye(0, -37, 16)
	quit(atlas.save_png("res://assets/maps/cerulean.png"))


func shale(x: int, y: int, w: int, h: int) -> void:
	var k := rng.randi_range(0, 1)
	var a := Vector2(-w, -h * 0.65)
	var b := Vector2(-w * 0.4, -h)
	var c := Vector2(w * 0.7, -h * 0.86)
	var d := Vector2(w, -h * 0.48)
	var e := Vector2(w * 0.55, 0)
	var f := Vector2(-w * 0.85, -h * 0.12)
	var m := Vector2(-w * 0.22, -h * 0.42)
	polygon(x, y, [a, b, c, d, e, f], ROCK[0])
	polygon(x, y, [a, b, c, d, m], ROCK[k + 2])
	polygon(x, y, [a, m, m + Vector2(1, h * 0.32), f], ROCK[k + 1])
	polygon(x, y, [m, d, e], ROCK[1])
	line(x - w, y + int(a.y), x + int(b.x), y - h, ROCK[k + 3])
	line(x + int(b.x), y - h, x + int(c.x), y + int(c.y), ROCK[k + 3])
	if w > 4:
		line(x + int(m.x), y + int(m.y), x + w - 1, y + int(d.y), ROCK[3])
		line(x, y - h + 1, x - 2, y + int(m.y), ROCK[1])


func prism(x: int, y: int, w: int, h: int, lean: int, pal: Array) -> void:
	var tip := Vector2(lean, -h)
	var l := Vector2(lean - w, -h + w * 1.5)
	var r := Vector2(lean + w, -h + w * 1.85)
	var ridge := Vector2(lean + w * 0.23, -h + w * 2.4)
	var a := Vector2(-w * 0.75, -1)
	var b := Vector2(w * 0.22, 1)
	var c := Vector2(w * 0.81, 0)
	polygon(x, y, [a, l, tip, r, c, b], pal[0])
	polygon(x, y, [a, l, ridge, b], pal[2])
	polygon(x, y, [b, ridge, r, c], pal[1])
	polygon(x, y, [l, tip, ridge], pal[4])
	polygon(x, y, [ridge, tip, r], pal[3])
	polygon(x, y, [l, l.lerp(a, 0.65), ridge.lerp(b, 0.33), ridge], pal[3])
	polygon(x, y, [a, l.lerp(a, 0.41), b, ridge.lerp(b, 0.83)], pal[1])
	polygon(x, y, [a, ridge.lerp(b, 0.69), c, b], pal[0])
	polygon(x, y, [ridge.lerp(b, 0.68), r.lerp(c, 0.37), c], pal[2])
	line(x + int(l.x), y + int(l.y), x + int(a.x), y - 2, pal[3])
	line(x + int(ridge.x), y + int(ridge.y), x + int(b.x), y, pal[3])
	line(x + lean, y - h, x + int(r.x), y + int(r.y), pal[4])
	for j in range(2, w):
		var t := rng.randf_range(0.12, 0.86)
		var pt := l.lerp(a, t)
		line(x + int(pt.x) + 1, y + int(pt.y), x + int(pt.x) + j, y + int(pt.y) - j + 1, Color(pal[4], 0.37))


func eye(x: int, y: int, w: int) -> void:
	for i in range(-w, w + 1):
		var h := roundi((w - abs(i)) * 0.62)
		box(x + i, y - h, 1, h * 2 + 1, IRIS[0])
		dot(x + i, y - h, IRIS[3])
		dot(x + i, y + h, IRIS[2])
	oval(x, y, w / 3, w / 2, IRIS[3])
	oval(x, y, 1, w / 3, IRIS[0])
	box(x - 2, y - 2, 2, 2, IRIS[4])


func outcrop(col: int, row: int) -> void:
	var pillar := row == 2
	var w := 28 if pillar else 17 + row * 4
	var pal := IRIS if (col + row) % 2 else AQUA
	oval(0, 1, w + 11, 14, Color("030a1bd7"), true)
	oval(-3, -4, w + 12, 22, Color(pal[2], 0.24), true)
	for side in [-1, 1]:
		var x := 0
		var y := 1
		for i in 5:
			var nx: int = x + side * rng.randi_range(3, 7)
			var ny := y + rng.randi_range(-4, 4)
			line(x, y + 1, nx, ny + 1, Color(ROCK[0], 0.7))
			line(x, y, nx, ny, Color(pal[2], 0.7 - i * 0.12))
			x=nx
			y=ny
		for i in 10:
			shale(side * rng.randi_range(4, w), rng.randi_range(-4, 6), rng.randi_range(2, 6), rng.randi_range(3, 7))
	if pillar or col == 0:
		var h := [50, 42, 54, 27][col] as int if pillar else 24 + row * 9
		prism(6, 0, h / 7, h * 2 / 3, 11, pal)
		prism(-7, 1, h / 6, h * 3 / 4, -8, AQUA)
		prism(0, 0, h / 5, h, 3 - row * 3, pal)
		prism(-6, 2, 4, 15, -6, IRIS)
		prism(6, 2, 3, 12, 5, AQUA)
	elif col == 1:
		oval(0, 0, 13, 4, ROCK[1])
		oval(0, 0, 8, 2, ROCK[0])
		shale(0, -6, 9 + row * 2, 13 + row * 3)
		prism(2, -14, 3, 10, 2, pal)
		shale(-11, -10, 2, 4)
		shale(10, -6, 3, 5)
	elif col == 2:
		oval(0, 1, w, 6, ROCK[0])
		oval(0, 2, w - 2, 5, ROCK[3])
		oval(0, 1, w - 3, 4, ROCK[1])
		prism(-7, 0, 4, 14, -4, pal)
		for j in 10:
			box(rng.randi_range(-10, 8), rng.randi_range(0, 4), rng.randi_range(2, 6), 1, Color(AQUA[3], 0.6))
	else:
		shale(0, 1, 13, 35)
		eye(0, -17, 9)
		prism(-9, 0, 4, 13, -4, pal)
	for i in 12:
		shale(rng.randi_range(-w, w), rng.randi_range(3, 8), rng.randi_range(2, 5), rng.randi_range(3, 6))
	for i in 18:
		box(rng.randi_range(-w - 5, w + 5), rng.randi_range(3, 10), 2, 1, Color(pal[3], rng.randf_range(0.1, 0.6)))


func gate() -> void:
	for side in [-1, 1]:
		for j in 6:
			for i in 3:
				shale(side * (52 + i * 16), -84 + j * 16 + i * 8, 19, 33)
		for i in 9:
			shale(side * (48 + i * 6), 3 + i, 14, 19)
		prism(side * 66, 0, 13, 77, side * 15, AQUA)
		prism(side * 55, 2, 10, 55, side * 2, IRIS)
		prism(side * 76, 4, 7, 39, side * 15, AQUA)
		for i in 30:
			shale(side * rng.randi_range(45, 99), rng.randi_range(4, 15), rng.randi_range(3, 10), rng.randi_range(3, 14))
		for i in 5:
			shale(side * i * 11, -68 + i * i, 13, 31)
			prism(side * (i * 10 + 3), -83 + i * i, 6, 40 - i * 3, side * (i * 2 + 2), IRIS if i % 2 else AQUA)
		for i in 4:
			shale(side * 47, -i * 14, 8, 18)
	for j in 3:
		var w := 43 + j * 6
		box(-w, j * 4, w * 2, 5, ROCK[0])
		box(-w, j * 4, w * 2, 2, ROCK[3])
		for i in 6:
			box(rng.randi_range(-w, w - 7), j * 4, 6, 1, ROCK[4])
	eye(0, -79, 17)
