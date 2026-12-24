extends "res://tools/paint_violet.gd"

## Arte da arena do Falkner (plano 2026-12-24-johto, J2): assets/arena/violet/crest.png (o brasão do chão: a ave de asas abertas da
## Insígnia Zéfiro) e card.png (o fundo do cartão). Gerar com godot --headless --script tools/paint_violet_arena.gd.


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/arena/violet")
	crest()
	card()
	quit()


## Ave de frente, asas abertas em leque, dentro de um aro de penas.
func crest() -> void:
	rng.seed = 8400
	atlas = Image.create(192, 192, false, Image.FORMAT_RGBA8)
	origin = Vector2i(96, 96)
	clip = Rect2i(-96, -96, 192, 192)
	for y in range(-96, 96):
		for x in range(-96, 96):
			var r := Vector2(x + 0.5, y + 0.5).length()
			if r > 84.0 and r < 94.0:
				raw(x, y, PALE[0] if r > 93.0 or r < 85.0 else GLAZE[2])
			elif r > 78.0 and r < 80.0:
				raw(x, y, GLAZE[2])
	for k in 24: # penas curtas no aro
		plume_at(cos(TAU * k / 24.0) * 89.0 - 6.0 * cos(TAU * k / 24.0 + PI * 0.5), sin(TAU * k / 24.0) * 89.0 - 6.0 * sin(TAU * k / 24.0 + PI * 0.5), TAU * k / 24.0 + PI * 0.5, 12, GOLD if k % 6 == 0 else WHITE)
	for s: int in [-1, 1]:
		for k in 7: # rêmiges, de fora para dentro
			var a := -0.16 - k * 0.20
			var d := Vector2(cos(a) * s, sin(a))
			var root_ := Vector2(s * (9 + k), -2.0 + k * 0.5)
			var far := 66.0 - k * 5.5
			var n := d.orthogonal() * 6.5
			part(PackedVector2Array([root_ - n * 0.4, root_ + d * far * 0.62 - n, root_ + d * far, root_ + d * far * 0.80 + n * 0.7, root_ + n * 0.4]), GLAZE if k % 2 == 0 else WHITE, 1 if k % 2 == 0 else -1, true, 0.0)
		for j in 2: # coberteiras de ouro, em duas fileiras
			for k in 6:
				plume_at(s * (10 + k * 6), -8 - k * 3 - j * 5, PI * 0.5 - s * (0.9 - k * 0.05), 14 - j * 2, GOLD)
		for k in 3: # cauda
			part(PackedVector2Array([Vector2(s * (1 + k * 2), 26), Vector2(s * (7 + k * 9), 58 - k * 6), Vector2(s * (12 + k * 9), 52 - k * 7), Vector2(s * (6 + k * 3), 22)]), GLAZE if k % 2 == 0 else WHITE, 0, true, 0.0)
	part(PackedVector2Array([Vector2(-5, 20), Vector2(5, 20), Vector2(4, 62), Vector2(0, 68), Vector2(-4, 62)]), GLAZE, 1, true, 0.0)
	part(PackedVector2Array([Vector2(-7, -22), Vector2(7, -22), Vector2(13, -4), Vector2(11, 14), Vector2(4, 26), Vector2(-4, 26), Vector2(-11, 14), Vector2(-13, -4)]), WHITE, -1, true, 0.0)
	for j in 6: # penugem do peito
		for i in 5 - j % 2:
			raw(-8 + i * 4 + j % 2 * 2, -8 + j * 5, GLAZE[4])
			raw(-7 + i * 4 + j % 2 * 2, -7 + j * 5, GLAZE[4])
	part(disc(0, -27, 10, 9), GLAZE, 1, true, 0.0)
	part(PackedVector2Array([Vector2(-4, -34), Vector2(-15, -50), Vector2(-1, -39), Vector2(1, -52), Vector2(5, -38), Vector2(15, -47), Vector2(6, -32)]), GOLD, 0, true, 0.0)
	part(PackedVector2Array([Vector2(-4, -26), Vector2(4, -26), Vector2(0, -15)]), GOLD, 1, true, 0.0)
	for s: int in [-1, 1]:
		part(disc(s * 5, -29, 2.4, 2.4), WHITE, 1, false, 0.0)
		raw(s * 5, -29, DUSK)
		raw(s * 5, -28, DUSK)
	atlas.save_png("res://assets/arena/violet/crest.png")


const SKY: Array[Color] = [Color("3f7fc4"), Color("5c9cd8"), Color("82bce6"), Color("aed8ee"), Color("d8ecee"), Color("fbeed0")]


## Fundo do cartão, 480 × 270: o último terraço de manhã, com o sol nascendo, o mar de nuvens, as birutas e um bando ao longe.
func card() -> void:
	rng.seed = 8500
	atlas = Image.create(480, 270, false, Image.FORMAT_RGBA8)
	origin = Vector2i(240, 190)
	clip = Rect2i(-240, -190, 480, 270)
	var sun := Vector2(-116, -62)
	for y in range(-190, 80):
		for x in range(-240, 240):
			if y < 4:
				var k := clampf((y + 190) / 190.0, 0.0, 1.0) * 5.0
				var glow := maxf(0.0, 1.0 - Vector2(x, y).distance_to(sun) / 130.0)
				var i := clampi(int(k + glow * 1.6 + (bayer(x, y) - 0.5) * 0.9), 0, 5)
				var c := SKY[i]
				var far := Vector2(x, y).distance_to(sun)
				if far < 20.0:
					c = Color("fffbe4") if far < 17.0 else GOLD[4]
				elif far < 120.0 and int((atan2(y - sun.y, x - sun.x) / TAU + 0.5) * 40.0) % 4 == 0 and bayer(x, y) < 0.32 * (1.0 - far / 120.0):
					c = Color("fffbe4")
				raw(x, y, c)
	for deck in 3: # mar de nuvens, do fundo para a frente
		for k in 26:
			var x := -250 + k * 20 + rng.randi_range(-6, 6)
			var r := rng.randf_range(12.0, 24.0) + deck * 4.0
			var y := -34 + deck * 18 + rng.randi_range(-5, 5)
			for j in range(-int(r * 0.7), 40):
				for i in range(-int(r), int(r) + 1):
					var q := Vector2(i / r, j / (r * 0.7))
					if j > 0 and absf(i) < r * 0.95 or q.length() < 1.0:
						if y + j > 6:
							continue
						var up := -q.x * 0.5 - q.y * 0.9
						var c := WHITE[5 if up > 0.62 else (4 if up > 0.1 else (3 if up > -0.6 else 2))]
						raw(x + i, y + j, c.lerp(SKY[3], 0.42 - deck * 0.18))
	for k in 9: # bando
		var c := Vector2(60 + k * 17 + (k % 2) * 6, -140 + absi(k - 4) * 9 - (k % 3) * 3)
		for i in range(-6, 7):
			raw(int(c.x) + i, int(c.y) - roundi(sin(absf(i) / 6.0 * PI) * 3.0), DUSK)
			if absi(i) < 3:
				raw(int(c.x) + i, int(c.y) + 1, DUSK)
	for y in range(4, 80): # piso em fuga
		for x in range(-240, 240):
			var depth := 1.0 + (y - 4) / 24.0
			var u := x / depth
			var id := floori(u / 15.0)
			var c := PALE[2 if h(id, 1, 63) < 0.3 else 3]
			if posmod(floori(u), 15) == 0:
				c = PALE[0]
			elif h(floori(u), floori(y / 6.0), 64) < 0.10:
				c = PALE[2]
			if (x + y * 2) < -60 and bayer(x, y) < 0.55:
				c = c.lerp(PALE[5], 0.5)
			raw(x, y, c)
	part(rect(-240, 0, 480, 5), GLAZE, 0, true, 0.0)
	part(rect(-240, -26, 480, 4), WHITE, 0, true, 0.0)
	for x in range(-236, 240, 16):
		part(rect(x, -22, 5, 22), GLAZE, 0 if x % 32 == 4 else -1, true, 0.0)
	for x: int in [-206, 36, 118, 214]:
		windsock(x, 6, 128)
	for i in 21: # bandeirolas entre dois mastros
		var k := i / 20.0
		var x := roundi(lerpf(36, 118, k))
		var y := -118 + roundi(sin(PI * k) * 13.0)
		raw(x, y, DUSK)
		raw(x + 1, y, DUSK)
		if i % 3 == 1:
			var pal: Array[Color] = [GLAZE, GOLD, TEAL, RUST][i / 3 % 4]
			part(PackedVector2Array([Vector2(x - 4, y + 1), Vector2(x + 4, y + 1), Vector2(x + 3, y + 10)]), pal, 0, true, 0.0)
	for k in 9: # penas soltas
		plume_at(rng.randi_range(-40, 230), rng.randi_range(-80, 60), rng.randf_range(-0.7, 0.4), rng.randi_range(9, 15), WHITE if k % 3 else GLAZE)
	atlas.save_png("res://assets/arena/violet/card.png")


## Mastro com a biruta esticada pelo vento, para a direita.
func windsock(x: int, y: int, n: int) -> void:
	block(x - 7, y, 15, 5, 5, WHITE, -1)
	for j in range(y - n, y - 3):
		var pal := RUST if posmod(j, 24) < 12 else WHITE
		for i in range(-2, 3):
			raw(x + i, j, pal[4 if i < 0 else (3 if i < 2 else 1)])
	part(disc(x, y - n - 3, 4, 4), GOLD, 0, true, 0.0)
	for k in 6:
		var w := 9.0 - k * 1.0
		var top := y - n + 9 + roundi(sin(k * 0.9) * 2.0)
		part(PackedVector2Array([Vector2(x + 3 + k * 8, top - w), Vector2(x + 11 + k * 8, top - w + 1), Vector2(x + 11 + k * 8, top + w - 1), Vector2(x + 3 + k * 8, top + w)]), RUST if k % 2 == 0 else WHITE, 0, true, 0.0)
