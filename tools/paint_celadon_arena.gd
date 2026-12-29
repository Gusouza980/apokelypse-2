extends "res://tools/paint_celadon.gd"

## Peças da arena da Erika (plano 2026-12-28-celadon-visual), com os pincéis do atlas do jardim.
## assets/arena/celadon/block.png: a flor gigante em repouso e puxando o ar (80 × 88, pé em (40, 76)), o canteiro deitado
## (80 × 88, mesmo pé) e o canteiro de pé (o mesmo). O pé é a borda de baixo dos tiles sólidos (ArenaBlock).
## Gerar com godot --headless --script tools/paint_celadon_arena.gd e reimportar.
const PETAL: Array[Color] = [Color("4d0f33"), Color("8a1a4c"), Color("bd2c62"), Color("e24a7e"), Color("f77fa3"), Color("ffb9cb"), Color("fff0ee")]
const GOLD: Array[Color] = [Color("5a2a12"), Color("9a5518"), Color("d98f22"), Color("ffcf4a"), Color("fff3b4")]


func _initialize() -> void:
	atlas = Image.create(320, 88, false, Image.FORMAT_RGBA8)
	clip = Rect2i(-40, -76, 80, 88)
	var jobs: Array[Callable] = [flower.bind(false), flower.bind(true), bed_wide, bed_tall]
	for i in jobs.size():
		rng.seed = 8600 + (0 if i == 1 else i)
		origin = Vector2i(i * 80 + 40, 76)
		jobs[i].call()
	atlas.save_png("res://assets/arena/celadon/block.png")
	quit()


## Carimba uma parte (Vector2i -> Color) com o contorno de 1 px dela, por cima do que já está pintado.
func part(px: Dictionary, ink: Color) -> void:
	for p: Vector2i in px:
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not px.has(p + o):
				raw(p.x + o.x, p.y + o.y, ink)
	for p: Vector2i in px:
		raw(p.x, p.y, px[p])


## Folha larga que sai de (0, y) no ângulo `a` e dobra para o chão; nervura clara, metade de baixo na sombra.
func big_leaf(y: int, a: float, len: float, wide: float) -> void:
	var px := {}
	var dir := Vector2(cos(a), sin(a) * 0.62)
	var side := Vector2(-dir.y, dir.x).normalized()
	for j in int(len * 2.0):
		var f := j / (len * 2.0)
		var c := Vector2(0, y) + dir * f * len + Vector2(0, f * f * 7.0)
		var half := wide * sin(pow(f, 0.7) * PI)
		for w in range(-ceili(half * 2.0), ceili(half * 2.0) + 1):
			if absf(w * 0.5) > half:
				continue
			var p := c + side * w * 0.5
			var up := side.y * w < 0.0
			var tone := 4 if up else 2
			if absi(w) <= 1 and f < 0.92:
				tone = 5
			elif posmod(int(f * len) + absi(w), 5) == 0:
				tone -= 1
			px[Vector2i(roundi(p.x), roundi(p.y))] = GREENLEAF[tone]
	part(px, GREENLEAF[0])


func flower(drawing: bool) -> void:
	cast(7, 2, 32, 11)
	moss_bed(0, -1, 25, 8)
	for a: float in [-2.75, -0.4, -2.2, -0.95]:
		big_leaf(-14, a, 31.0, 7.5)
	for a: float in [2.75, 0.4, 2.1, 1.05]:
		big_leaf(-12, a, 27.0, 7.5)
	# Caule bojudo.
	var stem := {}
	for y in range(-34, -2):
		var half := 4.5 + 3.5 * smoothstep(-16.0, -4.0, y)
		for i in range(-int(half), int(half) + 1):
			var u := i / half
			var tone := 4 if u < -0.45 else (3 if u < 0.2 else (2 if u < 0.65 else 1))
			if posmod(i * 3 + int(y * 0.4), 7) == 0:
				tone -= 1
			stem[Vector2i(i, y)] = GREENLEAF[tone]
	part(stem, GREENLEAF[0])
	# Cinco pétalas grossas, de trás para a frente, com a ponta virada; puxando o ar, elas sobem e fecham.
	var cy := -45 if not drawing else -47
	var order: Array[float] = [-PI * 0.5, -PI * 0.1, -PI * 0.9, PI * 0.3, PI * 0.7]
	for k in order.size():
		var a := order[k]
		var px := {}
		var warts: Array[Vector2] = []
		for i in 9:
			warts.append(Vector2(rng.randf_range(-9.0, 12.0), rng.randf_range(-11.0, 11.0)))
		var c := Vector2(cos(a) * (18.0 if not drawing else 15.0), cy + sin(a) * 11.0 - (0.0 if not drawing else 3.0))
		for y in range(-15, 16):
			for x in range(-18, 19):
				var q := Vector2(x, y / 0.68)
				var along := q.dot(Vector2(cos(a), sin(a)))
				var over := q.dot(Vector2(-sin(a), cos(a)))
				var d := pow(along / 15.0, 2.0) + pow(over / (15.0 + along * 0.18), 2.0)
				if d > 1.0:
					continue
				var tone := 3.0 + along * 0.075 - (over * cos(a) + along * sin(a)) * 0.045 - x * 0.02 + (bayer(x, y) - 0.5) * 0.7
				if d > 0.80:
					tone += 1.0 if y < 0 else -1.3
				if absf(over) < 1.0 and along < 6.0:
					tone -= 1.0
				# Verrugas claras com sombra embaixo.
				for w in warts:
					var e := Vector2(along, over) - w
					if absf(e.x) < 2.2 and absf(e.y) < 1.8 and d < 0.8:
						tone = 6.0 if e.length() < 1.4 else 5.0
				px[Vector2i(int(c.x) + x, int(c.y) + y)] = PETAL[clampi(roundi(tone), 1, 6)]
		part(px, PETAL[0])
	# Cálice: borda grossa, fundo escuro e os grãos de pólen; aceso quando puxa o ar.
	var cup := {}
	for y in range(-9, 10):
		for x in range(-13, 14):
			var d := pow(x / 12.5, 2.0) + pow(y / 8.0, 2.0)
			if d > 1.0:
				continue
			var c := PETAL[4 if y < 1 else 2]
			if d > 0.86:
				c = PETAL[0]
			elif d < 0.52:
				c = GOLD[0] if y < -1 else GOLD[1]
				if h(x >> 1, y >> 1, 8611) < 0.55 or drawing:
					c = GOLD[3 if y > -2 else 2]
				if h(x, y, 8612) < (0.45 if drawing else 0.14):
					c = GOLD[4]
			cup[Vector2i(x, cy + y)] = c
	part(cup, PETAL[0])
	if drawing:
		for k in 16: # grãos no ar em volta do cálice
			raw(rng.randi_range(-22, 22), cy - rng.randi_range(8, 24), GOLD[3 + rng.randi_range(0, 1)])
	foot_leaves(0, 1, 16, 21, 6)


## Broto de trepadeira enrolado na ponta, com folha e espinho.
func tendril(x: int, y: int, tall: int, side: int) -> void:
	var px := {}
	for j in tall:
		var at_x := x + roundi(sin(j * 0.45) * 1.4)
		px[Vector2i(at_x, y - j)] = CANE[4]
		px[Vector2i(at_x + 1, y - j)] = CANE[2]
		if j % 5 == 3:
			for q in 4:
				px[Vector2i(at_x + (2 + q if j % 2 == 0 else -1 - q), y - j + q / 2)] = GREENLEAF[5 if q < 2 else 4]
	for k in 40:
		var a := k * 0.16
		var r := 4.6 - k * 0.07
		var p := Vector2i(x + side * roundi(4.6 - cos(a) * r), y - tall - roundi(sin(a) * r))
		px[p] = CANE[4 if k < 24 else 5]
	part(px, NIGHT)


## Caixa de madeira de cedro com a planta transbordando: `w` meia-largura, `deep` fundo do topo, `face` altura da frente.
func planter(w: int, deep: int, face: int) -> void:
	for y in range(-face - deep, 1):
		for x in range(-w, w):
			var c: Color
			if y >= -face:
				var row := (y + face) / 3
				var tone := 3 if (y + face) % 3 == 0 else 2
				if (y + face) % 3 == 2:
					tone = 1
				if h((x + 60) >> 3, row, 8620) < 0.3:
					tone -= 1
				c = HINOKI[maxi(tone, 0)]
				if x < -w + 3 or x >= w - 3:
					c = HINOKI[4 if x == -w or x == w - 3 else 2]
			else:
				c = HINOKI[4] if y == -face - deep or y == -face - 1 else (HINOKI[3] if x < -w + 2 or x >= w - 2 else HINOKI[0])
			raw(x, y, c)
	outline(NIGHT)


func bed_wide() -> void:
	cast(5, 1, 28, 6)
	planter(24, 16, 7)
	var clumps: Array[Vector4] = []
	for i in 6:
		clumps.append(Vector4(-19 + i * 7.6, -19 + (i % 2) * 2, 7, 5))
	for i in 7:
		clumps.append(Vector4(-20 + i * 6.6, -12 + (i % 2) * 2, 6, 5))
	canopy(clumps, GREENLEAF, 0.02)
	outline(GREENLEAF[0])
	_blossoms(-22, 22, -23, -7, 34)
	tendril(-16, -18, 13, 1)
	tendril(1, -19, 17, -1)
	tendril(15, -18, 12, 1)
	foot_leaves(0, 1, 16, 25, 4)


func bed_tall() -> void:
	cast(4, -8, 13, 14)
	planter(8, 48, 7)
	var clumps: Array[Vector4] = []
	for i in 9:
		clumps.append(Vector4(-3 if i % 2 == 0 else 3, -51 + i * 5.2, 7, 5))
	canopy(clumps, GREENLEAF, 0.02)
	outline(GREENLEAF[0])
	_blossoms(-8, 8, -54, -8, 34)
	tendril(-2, -47, 12, 1)
	tendril(2, -30, 12, -1)
	tendril(-3, -15, 11, 1)
	foot_leaves(0, 1, 8, 10, 4)


## Florzinhas de 3 px em cruz, brancas e roxas, na folhagem do canteiro.
func _blossoms(x0: int, x1: int, y0: int, y1: int, n: int) -> void:
	for k in n:
		var x := rng.randi_range(x0, x1)
		var y := rng.randi_range(y0, y1)
		if at(x, y).a < 0.9 or at(x, y) == GREENLEAF[0]:
			continue
		var c := WISTERIA[4] if k % 3 else SNOWY[6]
		for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, -1)]:
			raw(x + o.x, y + o.y, c)
		raw(x, y + 1, c.darkened(0.25))
		raw(x, y, GOLD[3])
