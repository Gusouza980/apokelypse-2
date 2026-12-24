extends "res://tools/pixel_painter.gd"

## Atlas da Estrada Vitória (plano 2026-12-22-kanto-mapas-secretos, S4v): assets/maps/victory.png, células de 96 × 80 px de arte
## com o pé em (48, 58), em 4 colunas, na ordem de VictoryArt.Piece. A luz vem do noroeste. O que tem alfa < 0,78 é chão (sombra,
## terra, laje quebrada) ou fogo e não encobre ninguém. Alfa 0,85 é brasa, que pulsa no shader da decoração.
## O segundo número de cada peça é a semente dela (não muda com a ordem).
## Gerar com godot --headless --script tools/paint_victory.gd e reimportar. As portas são de tools/paint_victory_doors.gd.
const W := 96
const H := 80
const INK := Color("0e0a0c")
const SHADE := Color(0.05, 0.03, 0.05)
const STONE: Array[Color] = [Color("2c2522"), Color("4a4038"), Color("6c5f51"), Color("8f816c"), Color("b6a88a"), Color("ddd0b0")]
const ROCK: Array[Color] = [Color("191416"), Color("2b2324"), Color("403534"), Color("5a4b46"), Color("7d6c61"), Color("a08d7e")]
const CLOTH: Array[Color] = [Color("12152c"), Color("1f2750"), Color("303e7c"), Color("4a5ea8"), Color("7f94d6"), Color("b9c8f2")]
const BURNT: Array[Color] = [Color("100c10"), Color("231a20"), Color("3a2b30"), Color("574043"), Color("7a5a50"), Color("a07a62")]
const GOLD: Array[Color] = [Color("3d2b18"), Color("6d4f26"), Color("a67e3a"), Color("dcb45e"), Color("ffe7a0"), Color("fff8da")]
const IRON: Array[Color] = [Color("151417"), Color("26252b"), Color("3d3c43"), Color("5c5a60"), Color("858084"), Color("b4aca8")]
const WOOD: Array[Color] = [Color("1a100d"), Color("33201a"), Color("503325"), Color("714a33"), Color("966646"), Color("bb8a60")]
const HOT: Array[Color] = [Color("4a1510"), Color("9c3014"), Color("e87020"), Color("ffb347"), Color("ffe08a"), Color("fff8d8")]
const LEATHER: Array[Color] = [Color("3a1512"), Color("5c211b"), Color("852f22"), Color("ac4a30"), Color("cf7448"), Color("eaa673")]

const CANVAS: Array[Color] = [Color("2a2118"), Color("4d3f2c"), Color("776446"), Color("a08a62"), Color("c4ae82"), Color("e2d2a8")]
const STRAW: Array[Color] = [Color("2e1f10"), Color("5a4020"), Color("876432"), Color("b48c4a"), Color("d6b46c"), Color("f0da9c")]
const VITREOUS: Array[Color] = [Color("09070d"), Color("15111d"), Color("231d31"), Color("3a3150"), Color("6d6290"), Color("cfc6ee")]
const CHAR: Array[Color] = [Color("0e0b0d"), Color("1a1517"), Color("282023"), Color("3a2f31"), Color("544645"), Color("7a6962")]
const PLUMAGE: Array[Color] = [Color("35141a"), Color("66211c"), Color("93381f"), Color("b3622c"), Color("cf9a58"), Color("ead8a8")] ## fosca: pena, não chama
const BONE: Array[Color] = [Color("3a2c22"), Color("6b5743"), Color("9a8465"), Color("c4af8a"), Color("e2d2ae"), Color("f8eed0")]
const CLAYPOT: Array[Color] = [Color("2c140d"), Color("562818"), Color("824226"), Color("ab6238"), Color("cc8a56"), Color("e8b88a")]


func _initialize() -> void:
	var jobs: Array[Array] = [
		[trainer, 1], [trainer_broken, 2], [standard, 3], [standard_torn, 4], [brazier.bind(0), 5], [brazier.bind(1), 5], [brazier.bind(2), 5], [stele, 6],
		[shoring, 7], [crag, 8], [crag_b, 9], [boulders, 10], [trainer_b, 11],
		[tent, 26], [dummy, 27], [cart, 28], [signpost, 29], [block_statue, 30], [column, 31], [obsidian, 32], [obsidian_b, 33], [melted, 34],
		[plume, 35], [perch, 36], [ash_pole, 37], [plaques, 38],
		[rubble, 12], [offerings, 13], [claws, 14], [scorch, 15], [crater, 16], [fallen_banner, 17], [head, 18], [beams, 19], [vent, 20], [crumbs, 21],
		[fossil_a, 22], [fossil_b, 23], [drum, 24], [weights, 25],
		[campfire, 39], [bedroll, 40], [mason_tools, 41], [plume_low, 42], [capital, 43], [wheel_low, 44], [slag, 45], [scree, 46],
		[talons, 47], [forge, 48], [anvil, 49], [jars, 50], [skull, 51]]
	atlas = Image.create(W * 4, H * ceili(jobs.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in jobs.size():
		rng.seed = 9100 + int(jobs[i][1])
		origin = Vector2i((i % 4) * W + 48, (i / 4) * H + 58)
		(jobs[i][0] as Callable).call()
	quit(atlas.save_png("res://assets/maps/victory.png"))


func at(x: int, y: int) -> Color:
	return atlas.get_pixel(origin.x + x, origin.y + y) if clip.has_point(Vector2i(x, y)) else Color.TRANSPARENT


func raw(x: int, y: int, c: Color) -> void:
	if clip.has_point(Vector2i(x, y)):
		atlas.set_pixel(origin.x + x, origin.y + y, c)


func h(x: int, y: int, s: int) -> float:
	return PmdHash.unit(x, y, s)


func bayer(x: int, y: int) -> float:
	const B: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	return (float(B[(posmod(y, 4)) * 4 + posmod(x, 4)]) + 0.5) / 16.0


## Volume: polígono sombreado por fila (fio claro à esquerda, sombra à direita) com um traço escuro que o separa do que já
## está atrás. `lean`: desloca os tons (−1 mais escuro). `top`: fio de luz também na aresta de cima.
func part(pts: PackedVector2Array, pal: Array[Color], lean := 0, top := true, wear := 0.10) -> void:
	var bounds := Rect2(pts[0], Vector2.ZERO)
	for p in pts:
		bounds = bounds.expand(p)
	var x0 := floori(bounds.position.x) - 1
	var y0 := floori(bounds.position.y) - 1
	var w := ceili(bounds.size.x) + 4
	var n := ceili(bounds.size.y) + 4
	var on: Dictionary = {}
	for j in n:
		for i in w:
			if Geometry2D.is_point_in_polygon(Vector2(x0 + i, y0 + j) + Vector2(0.01, 0.01), pts):
				on[Vector2i(x0 + i, y0 + j)] = true
	for q: Vector2i in on:
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if not on.has(q + d) and at(q.x + d.x, q.y + d.y).a > 0.78:
				raw(q.x + d.x, q.y + d.y, pal[0].darkened(0.35))
	for j in n:
		var l := 999
		var r := -999
		for i in w:
			if on.has(Vector2i(x0 + i, y0 + j)):
				l = mini(l, x0 + i)
				r = maxi(r, x0 + i)
		for x in range(l, r + 1):
			var y := y0 + j
			if not on.has(Vector2i(x, y)):
				continue
			var u := float(x - l) / maxf(1.0, r - l)
			var tone := 4 if x == l and r - l > 2 else (3 if u < 0.40 else (2 if u < 0.76 else 1))
			if top and not on.has(Vector2i(x, y - 1)):
				tone = mini(5, tone + 1)
			elif not on.has(Vector2i(x, y + 1)):
				tone = maxi(0, tone - 1)
			if h(x >> 1, y >> 1, 71) < wear:
				tone = maxi(0, tone - 1)
			raw(x, y, pal[clampi(tone + lean, 0, 5)])


func rect(x: int, y: int, w: int, n: int) -> PackedVector2Array:
	return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + n), Vector2(x, y + n)])


func disc(x: float, y: float, w: float, n: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for k in 20:
		out.append(Vector2(x + cos(TAU * k / 20.0) * w + 0.5, y + sin(TAU * k / 20.0) * n + 0.5))
	return out


## Bloco visto de frente e um pouco de cima: tampo claro de `d` px, frente sombreada.
func block(x: int, foot: int, w: int, tall: int, d: int, pal: Array[Color], lean := 0) -> void:
	part(rect(x, foot - tall, w, tall), pal, lean, false)
	for j in d:
		for i in w:
			var t := 5 if j == 0 else 4
			if h((x + i) >> 1, j, 72) < 0.16:
				t -= 1
			raw(x + i, foot - tall - d + j, pal[clampi(t + lean, 0, 5)])
	for i in w:
		raw(x + i, foot - tall, pal[clampi(2 + lean, 0, 5)])


func outline(ink := INK, floor_y := 3) -> void:
	var edge: Array[Vector2i] = []
	for y in range(clip.position.y, mini(clip.end.y, floor_y)):
		for x in range(clip.position.x, clip.end.x):
			if at(x, y).a > 0.78:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if at(x + d.x, y + d.y).a > 0.78:
					edge.append(Vector2i(x, y))
					break
	for e in edge:
		raw(e.x, e.y, ink)


## Sombra de contato em dois planos, borda pontilhada, puxada para a direita. Só onde ainda não há nada.
func shadow(x: int, y: int, w: int, hh: int, a := 0.52) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh) + (h((x + i) >> 2, (y + j) >> 1, 73) - 0.5) * 0.3
			if at(x + i, y + j).a < 0.1 and d < 1.0 - bayer(x + i, y + j) * 0.34:
				raw(x + i, y + j, Color(SHADE, a if d < 0.5 else a * 0.62))


## O chão que a peça deslocou: terra solta, lajes levantadas com a quina clara e trincas que saem dela.
func bed(w: int, hh: int, slabs := 5, cracks := 5) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh) + (h(i >> 2, j >> 1, 74) - 0.5) * 0.7
			if d < 0.92 and (d < 0.6 or bayer(i, j) > (d - 0.6) * 2.6):
				raw(i, 1 + j, Color(ROCK[1 if d < 0.45 else 2], 0.74))
	for k in cracks:
		var a := TAU * (k + rng.randf() * 0.7) / cracks
		var px := cos(a) * w * 0.7
		var py := 1.0 + sin(a) * hh * 0.7
		for s in rng.randi_range(6, 13):
			px += cos(a)
			py += sin(a) * 0.6
			if s % 3 == 2:
				a += rng.randf_range(-0.8, 0.8)
			raw(int(px), int(py), Color(INK, 0.74))
			if s < 7:
				raw(int(px), int(py) + 1, Color(STONE[3], 0.60))
	for k in slabs:
		var x := rng.randi_range(-w, w - 6)
		var y := rng.randi_range(1, hh)
		var n := rng.randi_range(5, 9)
		for i in n:
			raw(x + i, y, Color(STONE[4], 0.76))
			raw(x + i, y + 1, Color(STONE[3 if i < n - 2 else 2], 0.76))
			raw(x + i, y + 2, Color(STONE[1], 0.76))
			raw(x + i + 1, y + 3, Color(SHADE, 0.55))


func chips(n: int, w: int, y0: int, y1: int, pal := ROCK) -> void:
	for k in n:
		var x := rng.randi_range(-w, w)
		var y := rng.randi_range(y0, y1)
		var s := rng.randi_range(1, 3)
		if at(x, y).a > 0.78:
			continue
		for j in s:
			for i in s + 1:
				raw(x + i, y + j, Color(pal[4 if j == 0 else 2], 0.77))
		for i in s + 1:
			raw(x + i + 1, y + s, Color(SHADE, 0.6))


func crack(x: int, y: int, n: int, dx: float, dy: float, ink: Color) -> void:
	var px := float(x)
	var py := float(y)
	for k in n:
		if at(int(px), int(py)).a > 0.78:
			raw(int(px), int(py), ink)
		px += dx + rng.randf_range(-0.7, 0.7)
		py += dy + rng.randf_range(-0.4, 0.4)


## Pedestal em dois degraus, com a Poké Bola da Liga gravada na frente.
func plinth(w: int) -> int:
	block(-w - 4, 4, w * 2 + 8, 4, 3, STONE, -1)
	block(-w, -2, w * 2, 9, 3, STONE)
	seal(0, -6, 3, GOLD[2], GOLD[0])
	return -14


func seal(x: int, y: int, r: int, ink: Color, back: Color) -> void:
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var d := sqrt(float(i * i + j * j))
			if d > r + 0.35:
				continue
			var c := ink if d > r - 0.75 or (j == 0) else back
			if d < 1.1:
				c = ink.lightened(0.35) if d < 0.5 else back
			raw(x + i, y + j, c)


## Treinador de pedra: boné, jaqueta aberta, uma mão na cintura e a Poké Bola erguida.
func trainer() -> void:
	bed(34, 9)
	shadow(12, 3, 36, 8)
	var y := plinth(17)
	part(rect(-9, y - 12, 7, 13), STONE, -1)
	part(rect(2, y - 12, 7, 13), STONE, -1)
	part(PackedVector2Array([Vector2(-11, y - 3), Vector2(-1, y - 3), Vector2(-1, y + 1), Vector2(-12, y + 1)]), STONE)
	part(PackedVector2Array([Vector2(2, y - 3), Vector2(11, y - 3), Vector2(12, y + 1), Vector2(2, y + 1)]), STONE)
	part(PackedVector2Array([Vector2(8, y - 25), Vector2(13, y - 36), Vector2(17, y - 35), Vector2(13, y - 21), Vector2(8, y - 19)]), STONE, -1) # braço erguido
	part(PackedVector2Array([Vector2(-9, y - 25), Vector2(-17, y - 18), Vector2(-15, y - 13), Vector2(-8, y - 11), Vector2(-8, y - 15), Vector2(-12, y - 17), Vector2(-7, y - 21)]), STONE)
	part(PackedVector2Array([Vector2(-10, y - 26), Vector2(10, y - 26), Vector2(9, y - 9), Vector2(-9, y - 9)]), STONE)
	line(0, y - 25, 0, y - 10, STONE[1])
	line(-4, y - 26, -1, y - 21, STONE[5])
	line(4, y - 26, 1, y - 21, STONE[1])
	box(-9, y - 12, 18, 2, STONE[1])
	part(disc(0, y - 32, 5.4, 5.6), STONE)
	box(-3, y - 31, 2, 1, STONE[0])
	box(2, y - 31, 2, 1, STONE[0])
	part(PackedVector2Array([Vector2(-6, y - 34), Vector2(-5, y - 38), Vector2(0, y - 40), Vector2(5, y - 38), Vector2(6, y - 34)]), STONE, 1)
	part(PackedVector2Array([Vector2(-9, y - 35), Vector2(3, y - 35), Vector2(2, y - 32), Vector2(-9, y - 33)]), STONE)
	part(disc(15, y - 39, 4.2, 4.2), GOLD, 0, true, 0.2)
	box(11, y - 39, 9, 1, GOLD[0])
	box(14, y - 40, 3, 3, GOLD[5])
	crack(6, y - 24, 12, -0.5, 1.0, STONE[0])
	crack(-14, -4, 10, 0.9, 0.3, STONE[0])
	outline()
	chips(5, 30, 5, 10, STONE)


## A outra estátua: braços cruzados, cabelo comprido e um Pokémon pequeno no ombro.
func trainer_b() -> void:
	bed(34, 9)
	shadow(12, 3, 36, 8)
	var y := plinth(17)
	part(rect(-8, y - 12, 7, 13), STONE, -1)
	part(rect(1, y - 12, 7, 13), STONE, -1)
	part(PackedVector2Array([Vector2(-7, y - 36), Vector2(8, y - 36), Vector2(10, y - 18), Vector2(-9, y - 18)]), STONE, -2) # cabelo atrás
	part(PackedVector2Array([Vector2(-9, y - 26), Vector2(9, y - 26), Vector2(8, y - 14), Vector2(12, y - 7), Vector2(-12, y - 7), Vector2(-8, y - 14)]), STONE)
	part(PackedVector2Array([Vector2(-10, y - 25), Vector2(-13, y - 18), Vector2(6, y - 15), Vector2(7, y - 19), Vector2(-7, y - 21)]), STONE)
	part(PackedVector2Array([Vector2(10, y - 25), Vector2(13, y - 18), Vector2(-5, y - 17), Vector2(-6, y - 20), Vector2(7, y - 21)]), STONE, -1)
	part(disc(-1, y - 31, 5.0, 5.4), STONE)
	part(PackedVector2Array([Vector2(-7, y - 33), Vector2(-5, y - 38), Vector2(2, y - 38), Vector2(6, y - 33), Vector2(1, y - 35)]), STONE, 0)
	box(-4, y - 31, 2, 1, STONE[0])
	box(1, y - 31, 2, 1, STONE[0])
	# Pokémon no ombro: orelhas compridas.
	part(disc(11, y - 30, 4.2, 4.0), STONE, 0)
	part(PackedVector2Array([Vector2(8, y - 33), Vector2(6, y - 41), Vector2(10, y - 34)]), STONE)
	part(PackedVector2Array([Vector2(12, y - 34), Vector2(17, y - 41), Vector2(15, y - 32)]), STONE, -1)
	raw(10, y - 31, STONE[0])
	raw(13, y - 31, STONE[0])
	crack(-6, y - 8, 9, 0.8, 0.6, STONE[0])
	crack(10, -8, 9, -0.6, 0.8, STONE[0])
	outline()
	chips(5, 30, 5, 10, STONE)


## A que caiu: só as pernas e um pedaço da jaqueta, com a quebra clara e a ferragem à mostra.
func trainer_broken() -> void:
	bed(36, 10, 8)
	shadow(12, 3, 36, 8)
	var y := plinth(17)
	part(rect(-9, y - 12, 7, 13), STONE, -1)
	part(rect(2, y - 12, 7, 13), STONE, -1)
	part(PackedVector2Array([Vector2(-11, y - 3), Vector2(-1, y - 3), Vector2(-1, y + 1), Vector2(-12, y + 1)]), STONE)
	part(PackedVector2Array([Vector2(2, y - 3), Vector2(11, y - 3), Vector2(12, y + 1), Vector2(2, y + 1)]), STONE)
	part(PackedVector2Array([Vector2(-10, y - 14), Vector2(-6, y - 17), Vector2(-2, y - 14), Vector2(3, y - 20), Vector2(9, y - 18), Vector2(9, y - 9), Vector2(-9, y - 9)]), STONE)
	line(-10, y - 14, -6, y - 17, STONE[5])
	line(-2, y - 14, 3, y - 20, STONE[5])
	line(3, y - 20, 9, y - 18, STONE[5])
	line(0, y - 16, 1, y - 25, IRON[3])
	line(1, y - 25, 4, y - 27, IRON[4])
	box(-9, y - 11, 18, 2, STONE[1])
	crack(12, y, 14, -0.8, 0.9, STONE[0])
	crack(2, -12, 10, -0.5, 1.0, STONE[0])
	outline()
	chips(16, 36, 4, 12, STONE)


func head() -> void:
	shadow(4, 3, 15, 5)
	part(disc(0, -3, 7.5, 7.0), STONE)
	part(PackedVector2Array([Vector2(-8, -5), Vector2(-5, -11), Vector2(3, -12), Vector2(8, -7), Vector2(7, -4)]), STONE, 1)
	part(PackedVector2Array([Vector2(-14, -4), Vector2(-5, -7), Vector2(-3, -4), Vector2(-12, -1)]), STONE)
	box(-4, -2, 2, 1, STONE[0])
	box(2, -3, 2, 1, STONE[0])
	line(-2, 1, 2, 1, STONE[1])
	for i in range(-8, 9): # meia enterrada
		var y := 2 + (1 if h(i >> 1, 0, 75) < 0.5 else 0)
		for j in range(y, 6):
			raw(i, j, Color(ROCK[1], 0.74) if absi(i) < 7 else Color(SHADE, 0.4))
	outline(INK, 2)
	# Vira chão: sem volume para a profundidade.
	for y in range(-20, 8):
		for x in range(-20, 20):
			if at(x, y).a > 0.78:
				raw(x, y, Color(at(x, y), 0.77))
	chips(8, 22, 3, 8, STONE)


## Estandarte da Liga: haste de ferro num cepo de pedra, travessa e pano anil com a borda de ouro. `burnt`: rasgado e torto.
func pole(burnt: bool) -> void:
	bed(18, 6, 3, 4)
	shadow(10, 2, 20, 5)
	block(-7, 4, 14, 5, 3, STONE, -1)
	var pal := BURNT if burnt else CLOTH
	part(rect(-1, -52, 3, 50), IRON)
	part(rect(-16, -52, 33, 3), IRON, 1)
	part(PackedVector2Array([Vector2(-2, -53), Vector2(0.5, -58), Vector2(3, -53)]), GOLD)
	for x in range(-14, 15):
		var fold := sin(float(x) * 0.62 + 0.8)
		var tail := -13 + absi(absi(x) - 7) - 7 # duas pontas
		if burnt:
			tail = -30 + int(h(x >> 1, 3, 76) * 18.0) - (0 if x < 2 else 6)
		for y in range(-49, tail):
			var tone := 3 if fold > 0.45 else (2 if fold > -0.45 else 1)
			if burnt and h(x >> 1, y >> 2, 77) < 0.10 and y > -42:
				continue
			if burnt and y > tail - 4:
				tone = 0
			var edge := x < -11 or x > 11 or y > tail - 3
			raw(x, y, pal[tone] if burnt and y > tail - 4 else (GOLD[tone] if edge and not (burnt and h(x, y, 78) < 0.35) else pal[tone + (1 if y < -46 else 0)]))
	if not burnt:
		seal(0, -34, 6, GOLD[4], CLOTH[1])
		box(-6, -24, 13, 1, GOLD[3])
	else:
		seal(-3, -39, 5, GOLD[2], BURNT[1])
		for k in 7:
			raw(rng.randi_range(-13, 1), rng.randi_range(-26, -19), Color(HOT[2], 0.85))
	outline()


func standard() -> void:
	pole(false)


func standard_torn() -> void:
	pole(true)


## Braseiro: bacia de bronze num pé de pedra talhada, brasa e fogo de três quadros. O chão em volta guarda fuligem.
func brazier(frame: int) -> void:
	bed(20, 7, 3, 5)
	shadow(9, 2, 22, 6)
	for j in range(-7, 9): # clarão em planos no chão
		for i in range(-30, 31):
			var d := float(i * i) / 900.0 + float(j * j) / 64.0
			if d < 1.0 and bayer(i, j) > d and at(i, j + 2).a < 0.1:
				raw(i, j + 2, Color(HOT[2], 0.20))
	block(-10, 4, 20, 4, 3, STONE, -1)
	part(PackedVector2Array([Vector2(-6, -3), Vector2(-4, -12), Vector2(-7, -20), Vector2(8, -20), Vector2(5, -12), Vector2(7, -3)]), STONE)
	box(-4, -12, 9, 2, GOLD[1])
	box(-4, -12, 3, 1, GOLD[3])
	part(PackedVector2Array([Vector2(-14, -29), Vector2(15, -29), Vector2(11, -21), Vector2(6, -18), Vector2(-5, -18), Vector2(-10, -21)]), GOLD, -1)
	part(rect(-16, -31, 33, 3), GOLD, 0)
	for i in range(-12, 13):
		raw(i, -32, HOT[3 if h(i, frame, 79) > 0.5 else 1])
		raw(i, -31, HOT[0] if h(i, frame, 80) > 0.4 else HOT[2])
	outline()
	# Fogo: línguas que sobem, em planos de cor. Fora da silhueta (alfa 0,77).
	for x in range(-12, 13):
		var arch := 1.0 - float(x * x) / 170.0
		var lick := sin(float(x) * 0.75 + frame * 2.1) * 0.5 + sin(float(x) * 0.33 - frame * 2.6) * 0.5
		var tall := int(arch * (15.0 + lick * 9.0))
		for j in tall:
			var k := float(j) / maxf(1.0, tall)
			var rim := absf(float(x)) / 12.0
			var c := HOT[5] if k < 0.22 and rim < 0.5 else (HOT[4] if k < 0.42 and rim < 0.7 else (HOT[3] if k < 0.66 and rim < 0.85 else (HOT[2] if k < 0.88 else HOT[1])))
			raw(x, -33 - j, Color(c, 0.77))
	for k in 3:
		raw(rng.randi_range(-7, 8), -50 - ((k * 5 + frame * 3) % 8), Color(HOT[3], 0.77))


## Marco da subida: laje em pé com oito encaixes de insígnia; os de ouro são os já vencidos.
func stele() -> void:
	bed(22, 7, 4, 5)
	shadow(10, 2, 22, 6)
	block(-14, 4, 28, 4, 3, STONE, -1)
	part(PackedVector2Array([Vector2(-10, -3), Vector2(-11, -36), Vector2(-6, -43), Vector2(7, -43), Vector2(12, -36), Vector2(11, -3)]), STONE)
	for y in range(-38, -5):
		raw(-8, y, STONE[2])
		raw(9, y, STONE[1])
	for k in 8:
		var x := -4 + (k % 2) * 8
		var y := -34 + (k / 2) * 7
		var full := k < 5
		for d: Vector2i in [Vector2i(0, -2), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)]:
			raw(x + d.x, y + d.y, (GOLD[4 if d.x + d.y < 0 else 2] if full else STONE[0 if d.x + d.y < 1 else 1]))
	crack(8, -42, 16, -0.4, 1.0, STONE[0])
	outline()
	chips(5, 22, 4, 9, STONE)


## Escora: dois prumos, viga e mãos-francesas segurando o teto, cunhas e entulho no pé.
func shoring() -> void:
	bed(40, 6, 3, 4)
	shadow(-20, 3, 14, 5)
	shadow(33, 3, 14, 5)
	part(rect(-31, -46, 7, 50), WOOD)
	part(rect(22, -46, 7, 50), WOOD, -1)
	part(PackedVector2Array([Vector2(-24, -28), Vector2(-24, -34), Vector2(-10, -46), Vector2(-4, -46)]), WOOD, -1)
	part(PackedVector2Array([Vector2(22, -28), Vector2(22, -34), Vector2(8, -46), Vector2(2, -46)]), WOOD, -1)
	part(rect(-40, -53, 79, 8), WOOD)
	for x in range(-38, 38, 3):
		if h(x, 0, 81) < 0.6:
			box(x, -50 + int(h(x, 1, 81) * 4.0), 4, 1, WOOD[1])
	for x in [-28, 25]:
		box(x - 4, -40, 9, 2, IRON[2])
		box(x - 4, -40, 4, 1, IRON[4])
		box(x - 1, -50, 2, 2, IRON[4])
	part(PackedVector2Array([Vector2(-37, 4), Vector2(-33, -4), Vector2(-29, 4)]), WOOD, 0)
	part(PackedVector2Array([Vector2(26, 4), Vector2(31, -3), Vector2(35, 4)]), WOOD, 0)
	outline()
	chips(12, 40, 3, 8)


## Afloramento da ardósia do chão: lâminas inclinadas que saem da terra, a mais alta atrás.
func blades(list: Array[Vector4]) -> void:
	for v in list: # x, largura, altura, pé
		var x := int(v.x)
		var w := int(v.y)
		var t := int(v.z)
		var f := int(v.w)
		part(PackedVector2Array([Vector2(x - w, f), Vector2(x - w * 0.8 + t * 0.10, f - t * 0.72), Vector2(x - w * 0.1 + t * 0.22, f - t), Vector2(x + w * 0.5 + t * 0.20, f - t * 0.80), Vector2(x + w, f)]), ROCK, 0, true, 0.16)
		# Face virada para a sombra e os planos de clivagem.
		for j in range(2, t - 3):
			var u := x + int(w * 0.28) + int(j * 0.20)
			for i in range(0, int(w * 0.9 - j * 0.12 * w / 10.0)):
				if at(u + i, f - j).a > 0.78 and i + u < x + w:
					raw(u + i, f - j, ROCK[1 if (i + j * 2) % 9 > 1 else 2])
			if at(u, f - j).a > 0.78:
				raw(u, f - j, ROCK[5 if j % 7 > 1 else 3])


func crag() -> void:
	bed(42, 9, 2, 7)
	shadow(14, 4, 42, 9)
	blades([Vector4(14, 15, 50, 0), Vector4(-12, 13, 38, 1), Vector4(32, 10, 27, 2), Vector4(-31, 10, 21, 3), Vector4(4, 11, 17, 5)])
	outline(INK, 7)
	bury(-44, 46, 2)
	chips(14, 42, 5, 13)


func crag_b() -> void:
	bed(26, 7, 1, 5)
	shadow(10, 3, 26, 7)
	blades([Vector4(6, 11, 37, 0), Vector4(-11, 9, 23, 2), Vector4(16, 7, 14, 4)])
	outline(INK, 7)
	bury(-24, 26, 1)
	chips(8, 26, 4, 10)


## Bloco de pedra em facetas: um leque de planos em volta de um ponto alto, cada um com a luz da sua inclinação.
func rock_ball(x: int, y: int, w: int, n: int, pal := ROCK) -> void:
	var pts := PackedVector2Array()
	var sides := 7
	for k in sides:
		var a := TAU * (k + rng.randf_range(-0.32, 0.32)) / sides
		pts.append(Vector2(x + cos(a) * w, y + sin(a) * n * (0.8 if sin(a) > 0.0 else 1.0)))
	part(pts, pal, -1, false, 0.0)
	var top := Vector2(x - w * 0.14, y - n * 0.24)
	for k in sides:
		var a := pts[k]
		var c := pts[(k + 1) % sides]
		var mid := (a + c) * 0.5 - top
		var lit := mid.normalized().dot(Vector2(-0.55, -0.83))
		var tone := 5 if lit > 0.80 else (4 if lit > 0.35 else (3 if lit > -0.15 else (2 if lit > -0.6 else 1)))
		var tri := PackedVector2Array([top, a, c])
		for j in range(y - n - 1, y + n + 2):
			for i in range(x - w - 1, x + w + 2):
				if Geometry2D.is_point_in_polygon(Vector2(i + 0.01, j + 0.01), tri) and at(i, j).a > 0.78:
					raw(i, j, pal[maxi(0, tone - (1 if h(i >> 1, j >> 1, 86) < 0.13 else 0))])


## A terra sobe pelo pé da peça: nada termina numa linha reta.
func bury(x0: int, x1: int, y: int) -> void:
	for x in range(x0, x1 + 1):
		var up := int(h(x >> 1, 0, 87) * 3.4 + h(x >> 3, 1, 87) * 2.6)
		for j in range(y - up, y + 9):
			if at(x, j).a > 0.78:
				raw(x, j, Color(ROCK[2 if j == y - up else 1], 0.77))


func boulders() -> void:
	bed(40, 9, 3, 6)
	shadow(12, 4, 42, 9)
	rock_ball(-2, -16, 20, 17)
	rock_ball(-23, -8, 14, 12)
	rock_ball(20, -8, 15, 12)
	rock_ball(2, 0, 11, 8, STONE)
	outline(INK, 8)
	bury(-40, 40, 3)
	chips(16, 42, 5, 13)


## Vira peça de chão: nada nela encobre.
func flatten() -> void:
	for y in range(clip.position.y, clip.end.y):
		for x in range(clip.position.x, clip.end.x):
			if at(x, y).a > 0.78:
				raw(x, y, Color(at(x, y), 0.77))


func rubble() -> void:
	shadow(2, 2, 34, 9, 0.4)
	for k in 11:
		var x := -26 + k * 5 + rng.randi_range(-3, 3)
		var y := -7 + (k * 7) % 14
		var big := 1.0 - absf(x) / 44.0
		rock_ball(x, y, int(4.0 + big * rng.randf_range(3.0, 7.0)), int(3.0 + big * rng.randf_range(2.0, 6.0)), STONE if k % 4 == 1 else ROCK)
	outline(INK, 12)
	flatten()
	chips(22, 38, -8, 12)


## Oferendas de quem passou: Poké Bolas usadas, uma vela, uma garrafa de poção e uma fita.
func offerings() -> void:
	shadow(0, 3, 24, 6, 0.4)
	for p: Vector3i in [Vector3i(-14, 0, 0), Vector3i(-4, 4, 1), Vector3i(9, 2, 0)]:
		part(disc(p.x, p.y, 3.6, 3.6), STONE, 1)
		for j in range(-4, 0):
			for i in range(-4, 5):
				if i * i + j * j < 15 and at(p.x + i, p.y + j).a > 0.78:
					raw(p.x + i, p.y + j, CLOTH[4 if i < -1 else 3] if p.z == 1 else LEATHER[4 if i < -1 else 3])
		box(p.x - 3, p.y, 7, 1, INK)
		raw(p.x, p.y, STONE[5])
	part(rect(15, -7, 4, 9), STONE, 1)
	box(15, -9, 4, 2, CLOTH[4])
	for x: int in [-22, 0]:
		part(rect(x, -5, 3, 6), STONE, 1)
		raw(x + 1, -7, HOT[4])
		raw(x + 1, -8, HOT[3])
	outline(INK, 12)
	flatten()
	chips(5, 24, 2, 8, STONE)


## Três talhos paralelos na pedra, com a beira levantada.
func claws() -> void:
	for k in 3:
		for s in 34:
			var x := -24 + s + k * 8
			var y := -8 + int(s * 0.55) - k * 5 - int(sin(s / 34.0 * PI) * 3.0)
			var wide := 1 + int(sin(s / 34.0 * PI) * 1.9)
			for j in wide:
				raw(x, y + j, Color(ROCK[0], 0.77))
			raw(x, y - 1, Color(ROCK[1], 0.5))
			raw(x, y + wide, Color(STONE[4], 0.70))
	chips(9, 24, 6, 14, STONE)


## Queimado de um golpe de fogo: estrela de fuligem com o centro limpo.
func scorch() -> void:
	for j in range(-15, 16):
		for i in range(-26, 27):
			var a := atan2(j * 1.7, i)
			var r := Vector2(i, j * 1.7).length()
			var reach := 15.0 + 9.0 * h(int((a / TAU + 0.5) * 17.0), 0, 82)
			if r < reach and bayer(i, j) > (r / reach - 0.35) * 1.5:
				raw(i, j, Color(INK, 0.66) if r > 6.0 else Color(ROCK[2], 0.5))
	for k in 6:
		raw(rng.randi_range(-10, 10), rng.randi_range(-6, 6), Color(ROCK[4], 0.7))


## Cratera de impacto: fundo escuro, borda levantada a noroeste clara e lajes rachadas para fora.
func crater() -> void:
	bed(34, 15, 7, 9)
	for j in range(-13, 14):
		for i in range(-23, 24):
			var d := float(i * i) / 529.0 + float(j * j) / 169.0 + (h(i >> 2, j >> 1, 83) - 0.5) * 0.24
			if d < 0.42:
				raw(i, j, Color(ROCK[0] if i + j < 4 else ROCK[1], 0.76))
			elif d < 0.66:
				raw(i, j, Color(ROCK[1] if i + j < 0 else ROCK[3], 0.76))
			elif d < 0.95:
				raw(i, j, Color(STONE[4] if i + j < -6 else (STONE[2] if i + j < 10 else STONE[1]), 0.76))
	chips(14, 34, -12, 16, STONE)


## O pano caído ao lado do estandarte rasgado, com dobras.
func fallen_banner() -> void:
	shadow(2, 3, 28, 7, 0.42)
	for x in range(-24, 25):
		var mid := int(sin(x * 0.17) * 3.0)
		for y in range(-7 + mid + int(h(x >> 2, 0, 84) * 3.0), 6 + mid - int(h(x >> 1, 1, 84) * 5.0)):
			var fold := sin(x * 0.55 + y * 0.35)
			var tone := 3 if fold > 0.4 else (2 if fold > -0.3 else 1)
			var edge := y < -5 + mid or absi(x) > 21
			raw(x, y, GOLD[tone] if edge else CLOTH[tone])
	for s in 26:
		raw(-30 + s, 7 - s / 6, IRON[3])
		raw(-30 + s, 8 - s / 6, IRON[1])
	outline(INK, 14)
	flatten()


func beams() -> void:
	shadow(2, 4, 34, 6, 0.42)
	part(PackedVector2Array([Vector2(-34, 3), Vector2(20, -7), Vector2(22, -1), Vector2(-32, 9)]), WOOD)
	part(PackedVector2Array([Vector2(-12, -8), Vector2(32, 5), Vector2(30, 10), Vector2(-14, -3)]), WOOD, -1)
	for k in 6:
		line(-26 + k * 8, 4 - k, -21 + k * 8, 3 - k, WOOD[1])
	outline(INK, 14)
	flatten()
	chips(10, 34, -4, 12)


## Fenda do segundo salão: o chão abriu, a beira ficou queimada e no fundo só resta brasa velha (alfa 0,85), quase toda coberta de
## crosta. Escura de propósito: laranja e amarelo são da lava que queima, dos avisos e dos golpes.
func vent() -> void:
	bed(38, 9, 4, 8)
	var y := -2.0
	for x in range(-32, 33):
		y += rng.randf_range(-0.9, 0.9) - y * 0.06
		var wide := int((1.0 - absf(x) / 34.0) * 5.5 + h(x >> 1, 0, 85) * 2.0)
		for j in range(-wide - 2, wide + 3):
			var c := Color(INK, 0.76)
			if absi(j) < wide - 1:
				var crust := h(x >> 2, (int(y) + j) >> 1, 88)
				c = Color(ROCK[0], 0.76) if crust < 0.56 else Color(HOT[1 if crust > 0.84 and absi(j) < wide - 2 else 0], 0.85)
			elif absi(j) < wide:
				c = Color(ROCK[1], 0.76)
			elif j == -wide - 2:
				c = Color(STONE[3], 0.76)
			raw(x, int(y) + j, c)
	chips(12, 38, -10, 12)


## Pé da parede trincada: lascas claras e um fio de pó. Quase nada.
func crumbs() -> void:
	chips(9, 26, -5, 5, ROCK)
	for k in 26:
		raw(rng.randi_range(-24, 24), rng.randi_range(-6, 2), Color(ROCK[4], 0.45))
	for k in 2:
		rock_ball(-18 + k * 31, -3 + k * 2, 3, 2)
	flatten()


## Laje de fóssil encostada na parede: a moldura de cunhas e o bicho dentro.
func slab_of(w: int, tall: int) -> void:
	shadow(4, 2, w + 8, 4)
	block(-w - 3, 3, w * 2 + 6, 4, 2, STONE, -1)
	part(PackedVector2Array([Vector2(-w, -3), Vector2(-w - 1, -tall + 6), Vector2(-w + 7, -tall), Vector2(w - 9, -tall - 1), Vector2(w, -tall + 9), Vector2(w - 1, -3)]), ROCK, 1)


func fossil_a() -> void: # caracol em espiral
	slab_of(21, 42)
	for j in range(-16, 17):
		for i in range(-17, 18):
			var r := Vector2(i, j).length()
			if r > 16.0 or r < 0.5:
				continue
			var turn := log(maxf(r, 1.2) / 1.2) / log(1.9) - atan2(j, i) / TAU
			var w := fposmod(turn, 1.0)
			var rib := fposmod(atan2(j, i) / TAU * 17.0 + w * 0.8, 1.0)
			raw(i, -22 + j, STONE[1] if w < 0.16 else STONE[3 if rib < 0.3 else (5 if i + j < 0 else 4)])
	outline()
	flatten()
	chips(8, 24, 2, 6)


func fossil_b() -> void: # ave de asa aberta: crânio, costelas e os ossos das asas
	slab_of(24, 44)
	for s: int in [-1, 1]:
		line(s * 3, -30, s * 14, -37, STONE[5])
		line(s * 14, -37, s * 20, -24, STONE[4])
		line(s * 14, -36, s * 13, -18, STONE[3])
		line(s * 14, -36, s * 8, -16, STONE[3])
		for k in 4:
			line(s, -28 + k * 4, s * (6 - k), -26 + k * 4, STONE[4])
	line(0, -31, 0, -9, STONE[5])
	line(0, -9, 5, -6, STONE[4])
	part(PackedVector2Array([Vector2(-3, -31), Vector2(-4, -36), Vector2(0, -38), Vector2(9, -34), Vector2(3, -31)]), STONE, 1)
	raw(-1, -34, STONE[0])
	outline()
	flatten()
	chips(8, 24, 2, 6)


## Tambor de guerra num cavalete: couro claro, tachas e o corpo vermelho.
func drum() -> void:
	shadow(4, 2, 30, 4)
	part(PackedVector2Array([Vector2(-22, 3), Vector2(-15, -20), Vector2(-10, -20), Vector2(-14, 3)]), WOOD)
	part(PackedVector2Array([Vector2(22, 3), Vector2(16, -20), Vector2(11, -20), Vector2(15, 3)]), WOOD, -1)
	part(rect(-23, -2, 46, 4), WOOD, 0)
	part(disc(0, -23, 19, 19), LEATHER)
	part(disc(0, -23, 15.5, 15.5), STONE, 1)
	for k in 18:
		var a := TAU * k / 18.0
		raw(roundi(cos(a) * 17.0), roundi(-23 + sin(a) * 17.0), GOLD[4])
	# Punho pintado no couro.
	part(PackedVector2Array([Vector2(-7, -29), Vector2(6, -29), Vector2(7, -20), Vector2(4, -16), Vector2(-5, -16), Vector2(-7, -20)]), LEATHER, -1)
	for i in 3:
		line(-4 + i * 3, -29, -4 + i * 3, -24, LEATHER[0])
	line(-7, -23, 2, -22, LEATHER[0])
	outline()
	flatten()


## Pesos de treino: duas pedras redondas num eixo, faixas de pano e um poste marcado de socos.
func weights() -> void:
	shadow(4, 2, 32, 4)
	part(rect(12, -44, 9, 47), WOOD)
	for k in 6:
		box(12, -36 + k * 2, 9, 1, STONE[4 if k % 2 == 0 else 2])
	part(rect(7, -30, 7, 4), WOOD, 0)
	crack(14, -20, 9, 0.2, 1.0, WOOD[0])
	part(rect(-24, -9, 30, 3), IRON)
	part(disc(-22, -8, 8.5, 9.5), STONE)
	part(disc(4, -8, 8.5, 9.5), STONE, -1)
	box(-24, -10, 5, 5, STONE[1])
	box(2, -10, 5, 5, STONE[0])
	line(-14, -7, -11, 1, LEATHER[4])
	line(-13, -7, -10, 1, LEATHER[3])
	outline()
	flatten()


# ---------------------------------------------------------------- lugares (mapa inteiro)

## Barraca de quem parou para dormir: lona gasta em cumeeira, remendo, a boca escura virada para o jogador e as estacas.
func tent() -> void:
	bed(38, 8, 1, 2)
	shadow(6, 2, 42, 8)
	part(PackedVector2Array([Vector2(8, -32), Vector2(-20, -38), Vector2(-38, -5), Vector2(-10, 3)]), CANVAS, -1)
	for k in 3: # costuras e barriga da lona
		line(-13 + k * 7, -36 + k, -31 + k * 8, -3 + k * 2, CANVAS[1])
	part(PackedVector2Array([Vector2(8, -32), Vector2(-10, 3), Vector2(27, 3)]), CANVAS)
	part(PackedVector2Array([Vector2(8, -22), Vector2(1, 3), Vector2(17, 3)]), CHAR, -1, false, 0.0)
	line(8, -22, 1, 3, CANVAS[5])
	part(PackedVector2Array([Vector2(9, -21), Vector2(17, 3), Vector2(22, 3)]), CANVAS, 1)
	part(PackedVector2Array([Vector2(-22, -20), Vector2(-15, -19), Vector2(-17, -12), Vector2(-24, -13)]), CLOTH, 0)
	part(rect(7, -37, 2, 7), WOOD)
	line(9, -33, 33, 5, WOOD[3])
	line(-21, -38, -44, -2, WOOD[2])
	box(32, 2, 2, 5, WOOD[4])
	box(-45, -4, 2, 5, WOOD[4])
	outline()
	chips(6, 36, 5, 10)


## Boneco de treino: poste, saco de palha amarrado, a Poké Bola pintada no peito e palha arrancada no chão.
func dummy() -> void:
	bed(20, 7, 1, 3)
	shadow(9, 2, 20, 5)
	part(rect(-2, -14, 5, 18), WOOD)
	part(rect(-19, -31, 39, 4), WOOD, 1)
	part(PackedVector2Array([Vector2(-9, -35), Vector2(9, -35), Vector2(11, -24), Vector2(9, -11), Vector2(-9, -11), Vector2(-11, -24)]), STRAW)
	part(disc(0, -40, 6.5, 6.5), STRAW, 0)
	for y: int in [-34, -13]:
		box(-9, y, 19, 2, LEATHER[2])
		box(-9, y, 8, 1, LEATHER[4])
	for s: int in [-1, 1]:
		part(disc(17 * s, -29, 4.5, 4.5), STRAW, 0 if s < 0 else -1)
	seal(0, -23, 6, LEATHER[1], STRAW[4])
	line(-4, -42, -2, -40, STRAW[0])
	line(-2, -42, -4, -40, STRAW[0])
	line(2, -42, 4, -40, STRAW[0])
	line(4, -42, 2, -40, STRAW[0])
	for k in 5: # palha solta do rasgo
		line(8 + k % 2, -20 + k * 2, 12 + k % 3, -17 + k * 2, STRAW[4])
	outline()
	for k in 12:
		var x := rng.randi_range(-22, 20)
		line(x, 5 + k % 6, x + rng.randi_range(2, 4), 5 + k % 6 - 1, Color(STRAW[3], 0.76))


## Carroça quebrada na volta larga: a caixa tombada sobre o eixo, a roda de fora inteira e a carga amarrada.
func cart() -> void:
	bed(40, 8, 2, 5)
	shadow(6, 3, 44, 8)
	part(rect(-22, -39, 16, 16), WOOD, 0)
	box(-22, -32, 16, 2, WOOD[0])
	line(-22, -39, -7, -24, WOOD[1])
	part(rect(-5, -33, 13, 12), CANVAS, -1)
	box(1, -33, 2, 12, LEATHER[2])
	part(PackedVector2Array([Vector2(-33, -24), Vector2(27, -14), Vector2(25, 1), Vector2(-32, -10)]), WOOD)
	line(-33, -19, 26, -9, WOOD[0])
	line(-33, -15, 26, -5, WOOD[1])
	for x: int in [-24, -4, 16]:
		part(rect(x, -25 + (x + 24) / 6, 3, 15), IRON, 0)
	part(PackedVector2Array([Vector2(26, -11), Vector2(44, 2), Vector2(43, 5), Vector2(25, -6)]), WOOD, -1) # varal no chão
	wheel(-15, -6, 13)
	outline()
	chips(12, 40, 4, 12, WOOD)


func wheel(x: int, y: int, r: int) -> void:
	part(disc(x, y, r, r), WOOD, 0, true, 0.2)
	for j in range(-r + 3, r - 2):
		for i in range(-r + 3, r - 2):
			var d := Vector2(i, j).length()
			if d < r - 2.5:
				var a := fposmod(atan2(j, i) / TAU * 8.0 + 0.25, 1.0)
				raw(x + i, y + j, WOOD[4 if i + j < 0 else 3] if d < 3.4 or absf(a - 0.5) < 1.1 / maxf(2.0, d) else CHAR[0])
	raw(x, y, IRON[4])


## Placa da escolha: a tábua curta aponta a fenda, em degraus; a comprida, a volta, com a roda da carroça.
func signpost() -> void:
	bed(18, 6, 3, 3)
	shadow(9, 2, 20, 5)
	block(-6, 4, 12, 4, 2, STONE, -1)
	part(rect(-2, -50, 5, 50), WOOD)
	part(PackedVector2Array([Vector2(-13, -34), Vector2(-13, -46), Vector2(0, -56), Vector2(13, -46), Vector2(13, -34)]), WOOD, 1)
	for k in 4: # degraus que se estreitam
		box(-6 + k, -38 - k * 3, 12 - k * 2, 2, BONE[5])
		box(-6 + k, -36 - k * 3, 12 - k * 2, 1, WOOD[0])
	part(PackedVector2Array([Vector2(-11, -30), Vector2(26, -30), Vector2(34, -22), Vector2(26, -14), Vector2(-11, -14)]), WOOD, 1)
	seal(-2, -22, 5, BONE[5], WOOD[1])
	line(-6, -22, 2, -22, BONE[5])
	line(-2, -26, -2, -18, BONE[5])
	for y: int in [-23, -22]:
		line(8, y, 26, y, BONE[5])
	line(22, -26, 26, -23, BONE[5])
	line(22, -18, 26, -21, BONE[5])
	for p: Vector2i in [Vector2i(-11, -44), Vector2i(10, -44), Vector2i(-9, -28), Vector2i(-9, -17)]:
		box(p.x, p.y, 2, 2, IRON[4])
	outline()


## Estátua por terminar: do bloco bruto saem a cabeça e os ombros; embaixo, os sulcos do cinzel e uma escada encostada.
func block_statue() -> void:
	bed(34, 8, 6, 4)
	shadow(10, 3, 36, 8)
	part(PackedVector2Array([Vector2(-19, 3), Vector2(-20, -30), Vector2(-14, -36), Vector2(13, -35), Vector2(19, -28), Vector2(18, 3)]), STONE, -1)
	part(PackedVector2Array([Vector2(-13, -31), Vector2(-8, -38), Vector2(8, -38), Vector2(12, -31), Vector2(9, -19), Vector2(-10, -20)]), STONE)
	part(disc(0, -43, 6, 6), STONE)
	part(PackedVector2Array([Vector2(-7, -45), Vector2(-5, -50), Vector2(1, -52), Vector2(6, -49), Vector2(7, -45)]), STONE, 1)
	box(-3, -43, 2, 1, STONE[0])
	box(2, -43, 2, 1, STONE[0])
	line(0, -36, -1, -24, STONE[1])
	for k in 9: # cinzel
		var x := -17 + (k * 7) % 32
		var y := -16 + (k * 5) % 15
		line(x, y, x + 3, y + 4, STONE[1])
		line(x + 1, y, x + 4, y + 4, STONE[4])
	for x: int in [21, 30]:
		line(x - 7, -39, x, 4, WOOD[4])
		line(x - 6, -39, x + 1, 4, WOOD[2])
	for k in 6:
		line(15 + k, -33 + k * 6, 24 + k, -33 + k * 6, WOOD[3])
		line(15 + k, -32 + k * 6, 24 + k, -32 + k * 6, WOOD[1])
	outline()
	chips(18, 34, 4, 12, STONE)


## Coluna da via, quebrada no meio: caneluras, anel de bronze e a fratura clara.
func column() -> void:
	bed(26, 8, 6, 5)
	shadow(10, 3, 26, 7)
	block(-14, 4, 28, 5, 3, STONE, -1)
	part(PackedVector2Array([Vector2(-10, -4), Vector2(-9, -36), Vector2(-5, -41), Vector2(-1, -37), Vector2(4, -46), Vector2(9, -42), Vector2(10, -4)]), STONE)
	for x: int in [-6, -2, 2, 6]:
		line(x, -34 if x < 0 else -39, x, -5, STONE[1])
		line(x + 1, -34 if x < 0 else -39, x + 1, -5, STONE[4 if x < 2 else 3])
	line(-9, -36, -5, -41, STONE[5])
	line(-1, -37, 4, -46, STONE[5])
	line(4, -46, 9, -42, STONE[5])
	part(rect(-11, -13, 22, 4), GOLD, -1)
	part(rect(-12, -7, 24, 4), STONE, 1)
	outline()
	chips(10, 28, 4, 11, STONE)


## Obsidiana: lâminas de vidro negro com fio claro e um plano violeta; no pé, rocha queimada.
func shards(list: Array[Vector4]) -> void:
	for v in list: # x, largura, altura, pé
		var x := v.x
		var w := v.y
		var t := v.z
		var f := v.w
		var tip := Vector2(x + t * 0.16, f - t)
		part(PackedVector2Array([Vector2(x - w, f), Vector2(x - w * 0.75, f - t * 0.55), tip, Vector2(x + w * 0.7, f - t * 0.42), Vector2(x + w, f)]), VITREOUS, -1, false, 0.0)
		# Facetas: a da luz, estreita e violeta; o brilho em degraus; a quina.
		part(PackedVector2Array([Vector2(x - w, f), Vector2(x - w * 0.75, f - t * 0.55), tip, Vector2(x - w * 0.1, f - t * 0.40), Vector2(x - w * 0.3, f)]), VITREOUS, 0, false, 0.0)
		line(int(x - w * 0.75), int(f - t * 0.55), int(tip.x), int(tip.y), VITREOUS[4])
		for k in 3:
			var y := int(f - t * (0.62 - k * 0.13))
			line(int(x - w * 0.42) + k, y, int(x - w * 0.18) + k, y - 4, VITREOUS[5])
		line(int(x - w * 0.1), int(f - t * 0.40), int(tip.x), int(tip.y) + 2, VITREOUS[3])


func obsidian() -> void:
	bed(40, 9, 0, 7)
	shadow(12, 4, 42, 9)
	shards([Vector4(8, 13, 54, 0), Vector4(-15, 11, 40, 1), Vector4(27, 9, 30, 2), Vector4(-31, 7, 20, 3), Vector4(3, 9, 18, 5)])
	outline(INK, 7)
	bury(-40, 40, 2)
	chips(12, 40, 5, 13, VITREOUS)


func obsidian_b() -> void:
	bed(24, 7, 0, 5)
	shadow(9, 3, 24, 7)
	shards([Vector4(4, 9, 35, 0), Vector4(-10, 7, 22, 2), Vector4(14, 6, 15, 4)])
	outline(INK, 7)
	bury(-22, 24, 1)
	chips(8, 24, 4, 10, VITREOUS)


## A estátua que derreteu: o treinador escorreu sobre o pedestal; só o boné e o braço erguido ainda se adivinham.
func melted() -> void:
	bed(34, 9, 2, 6)
	shadow(12, 3, 36, 8)
	plinth(17)
	part(PackedVector2Array([Vector2(-15, -11), Vector2(-13, -20), Vector2(-9, -28), Vector2(-8, -40), Vector2(-3, -46), Vector2(4, -45), Vector2(7, -38), Vector2(9, -27), Vector2(14, -18), Vector2(16, -11)]), STONE, -1)
	part(PackedVector2Array([Vector2(6, -34), Vector2(11, -41), Vector2(16, -40), Vector2(19, -33), Vector2(17, -29), Vector2(14, -35), Vector2(9, -27)]), STONE)
	part(PackedVector2Array([Vector2(-14, -38), Vector2(-7, -44), Vector2(4, -43), Vector2(5, -39), Vector2(-3, -37), Vector2(-12, -35)]), STONE, 1)
	for k in 5: # escorridos: a pedra desceu pela frente e endureceu em gotas, cada uma de um tamanho
		var x := [-16, -9, -1, 4, 11][k] as int
		var w := [4, 6, 3, 5, 4][k] as int
		var n := [13, 22, 9, 17, 12][k] as int
		var y := [-13, -20, -15, -19, -13][k] as int
		part(PackedVector2Array([Vector2(x - 1, y), Vector2(x + w + 1, y), Vector2(x + w * 0.8, y + n * 0.6), Vector2(x + w, y + n), Vector2(x + w * 0.5, y + n + 2), Vector2(x, y + n), Vector2(x + w * 0.2, y + n * 0.6)]), STONE, 0, false, 0.0)
		raw(x + 1, y + n - 1, STONE[5])
	for k in 3:
		line(-6 + k * 5, -32 + k * 2, -5 + k * 5, -22 + k, STONE[1])
	outline()
	for k in 5:
		oval(-22 + k * 11, 7 + k % 2 * 2, 5, 2, Color(STONE[2], 0.76))
		oval(-23 + k * 11, 6 + k % 2 * 2, 3, 1, Color(STONE[4], 0.76))


## Pena dele: maior que uma pessoa, fincada na rocha. Barbas em degraus de cor, do vermelho no cabo ao ouro na ponta.
func feather(root_at: Vector2, tip: Vector2, wide: float, bend: float) -> void:
	var axis := tip - root_at
	var side := axis.normalized().orthogonal()
	var n := int(axis.length() * 1.6)
	for pass_i in 2: # primeiro o contorno, depois a cor
		for k in n + 1:
			var u := float(k) / n
			var c := root_at + axis * u + side * sin(u * PI) * bend
			var w := wide * pow(sin(clampf((u - 0.16) / 0.84, 0.0, 1.0) * PI * 0.94 + 0.06), 0.62) if u > 0.16 else 0.8
			var m := int(w * 2.0)
			for j in range(-m, m + 1):
				var off := j * 0.5
				var barb := fposmod(u * 17.0 + absf(off) / wide * 1.7, 1.0) # barbas inclinadas para a ponta
				var notch := absf(off) > w - 1.6 and barb > 0.62
				if notch and pass_i == 1:
					continue
				var p := c + side * off - axis.normalized() * absf(off) * 0.55
				if pass_i == 0:
					for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
						raw(int(p.x) + d.x, int(p.y) + d.y, PLUMAGE[0].darkened(0.45))
					continue
				var tone := 1 + int(u * 3.4) - (1 if off > 0.0 else 0) - (1 if barb < 0.2 else 0) + (1 if absf(off) > w * 0.6 and u > 0.5 else 0)
				if absf(off) < 0.6:
					tone = 5 if u > 0.5 else 4
				raw(int(p.x), int(p.y), PLUMAGE[clampi(tone, 0, 5)])


func plume() -> void:
	bed(18, 7, 2, 6)
	shadow(10, 3, 22, 5)
	feather(Vector2(-3, 1), Vector2(8, -54), 9.0, -5.0)
	outline(INK, 2)
	bury(-9, 6, 1)
	chips(6, 18, 4, 9, CHAR)


## Poleiro: pilar da via onde ele pousa. O topo foi roído pelas garras, a pedra tem um rastro de fogo e há galhos e uma pena.
func perch() -> void:
	bed(30, 9, 5, 7)
	shadow(12, 3, 30, 8)
	block(-17, 4, 34, 6, 3, STONE, -2)
	part(PackedVector2Array([Vector2(-12, -5), Vector2(-13, -40), Vector2(13, -40), Vector2(12, -5)]), STONE, -1)
	for y: int in [-14, -25]:
		line(-12, y, 12, y, STONE[0])
	for x in range(-11, 12): # fuligem que desceu
		var n := int(6.0 + h(x, 0, 101) * 19.0)
		for j in n:
			if bayer(x, j) > float(j) / n - 0.1:
				raw(x, -39 + j, CHAR[1 if x > 2 else 2])
	part(PackedVector2Array([Vector2(-17, -39), Vector2(-15, -46), Vector2(-8, -44), Vector2(-3, -47), Vector2(5, -44), Vector2(11, -47), Vector2(17, -42), Vector2(16, -38)]), STONE, 0)
	for k in 3: # sulcos das garras
		line(-9 + k * 8, -46, -12 + k * 8, -34, STONE[0])
		line(-8 + k * 8, -46, -11 + k * 8, -34, STONE[0])
		line(-7 + k * 8, -45, -10 + k * 8, -34, STONE[5])
	for k in 7:
		var x := -15 + k * 5
		line(x, -46 - k % 3, x + 8, -50 + (k * 3) % 5, CHAR[4 if k % 2 == 0 else 2])
	feather(Vector2(8, -45), Vector2(28, -55), 3.4, 2.0)
	outline()
	chips(12, 32, 4, 12, STONE)


## Do estandarte do alto só sobraram a haste torta e uma tira de pano que virou carvão.
func ash_pole() -> void:
	bed(18, 6, 2, 4)
	shadow(9, 2, 18, 5)
	block(-7, 4, 14, 5, 3, STONE, -2)
	part(PackedVector2Array([Vector2(-1, -2), Vector2(-1, -28), Vector2(4, -46), Vector2(7, -45), Vector2(2, -27), Vector2(2, -2)]), IRON, -1)
	part(PackedVector2Array([Vector2(-11, -40), Vector2(17, -48), Vector2(17, -45), Vector2(-11, -37)]), IRON, 0)
	for x in range(-10, 7):
		var n := 5 + int(h(x >> 1, 0, 102) * 20.0)
		for j in n:
			if h(x, j >> 1, 103) > 0.14:
				raw(x, -37 - x / 4 + j, CHAR[0] if j > n - 3 else BURNT[2 if (x >> 1) % 3 != 0 else 1])
	for k in 4:
		raw(rng.randi_range(-9, 5), rng.randi_range(-30, -20), Color(HOT[1], 0.85))
	outline()


## Memorial: três lápides baixas, uma para cada insígnia que alguém não chegou a ganhar.
func plaques() -> void:
	bed(36, 7, 3, 4)
	shadow(8, 3, 38, 6)
	for k in 3:
		var x := -26 + k * 24
		var t := [22, 29, 19][k] as int
		block(x - 9, 4, 18, 3, 2, STONE, -1)
		part(PackedVector2Array([Vector2(x - 7, 0), Vector2(x - 7, -t + 5), Vector2(x - 3, -t), Vector2(x + 4, -t), Vector2(x + 7, -t + 5), Vector2(x + 7, 0)]), STONE, 0 if k != 2 else -1)
		for d: Vector2i in [Vector2i(0, -2), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-2, 0), Vector2i(-1, 0), Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2)]:
			raw(x + d.x, -t + 9 + d.y, GOLD[4 if d.x + d.y < 0 else 2] if k == 1 else STONE[0 if d.x + d.y < 1 else 5])
		for j in 3:
			box(x - 4, -t + 14 + j * 2, 8 - j * 2, 1, STONE[1])
	crack(24, -18, 9, -0.6, 1.0, STONE[0])
	outline()
	chips(6, 36, 5, 10, STONE)


## Fogueira apagada: roda de pedras, tições, cinza e a panela no tripé.
func campfire() -> void:
	shadow(0, 3, 24, 7, 0.4)
	for j in range(-5, 6):
		for i in range(-13, 14):
			if i * i / 169.0 + j * j / 25.0 < 1.0:
				raw(i, 1 + j, Color(CHAR[4 if h(i >> 1, j, 104) > 0.55 else 2], 0.77))
	line(-9, 3, 7, -2, WOOD[1])
	line(-9, 4, 7, -1, CHAR[1])
	line(-6, -3, 9, 4, CHAR[2])
	line(-6, -2, 9, 5, CHAR[0])
	for k in 9:
		var a := TAU * k / 9.0
		rock_ball(roundi(cos(a) * 15.0), 1 + roundi(sin(a) * 6.0), 3 + k % 2, 3, STONE if k % 4 == 0 else ROCK)
	outline(INK, 14)
	flatten()


## Saco de dormir enrolado pela metade, mochila e cantil.
func bedroll() -> void:
	shadow(2, 4, 30, 6, 0.42)
	part(PackedVector2Array([Vector2(-26, -2), Vector2(10, -8), Vector2(13, 1), Vector2(-23, 8)]), CLOTH, -1)
	for k in 5:
		line(-20 + k * 7, -3 - k, -18 + k * 7, 5 - k, CLOTH[1])
	part(disc(-25, 2, 4.5, 6), CLOTH, 1)
	part(PackedVector2Array([Vector2(16, -13), Vector2(28, -13), Vector2(31, -2), Vector2(29, 5), Vector2(15, 5), Vector2(13, -2)]), LEATHER)
	part(PackedVector2Array([Vector2(15, -13), Vector2(29, -13), Vector2(28, -6), Vector2(16, -6)]), LEATHER, 1)
	box(21, -7, 3, 3, GOLD[4])
	part(rect(5, 3, 5, 6), IRON, 1)
	outline(INK, 14)
	flatten()


## Canteiro do escultor: maço, cinzéis, lascas claras e um pé de pedra que não serviu.
func mason_tools() -> void:
	shadow(2, 3, 30, 6, 0.4)
	block(8, 4, 17, 7, 3, STONE, 0)
	part(PackedVector2Array([Vector2(11, -6), Vector2(17, -12), Vector2(21, -11), Vector2(20, -5)]), STONE, 1)
	line(-22, 5, -6, -1, WOOD[4])
	line(-22, 6, -6, 0, WOOD[2])
	part(PackedVector2Array([Vector2(-9, -5), Vector2(-3, -7), Vector2(-1, 1), Vector2(-7, 3)]), IRON)
	for k in 3:
		line(-26 + k * 5, -5 + k, -20 + k * 5, -7 + k, IRON[5])
		line(-26 + k * 5, -4 + k, -20 + k * 5, -6 + k, IRON[1])
	outline(INK, 14)
	flatten()
	chips(24, 34, -6, 12, STONE)


func plume_low() -> void:
	shadow(2, 4, 32, 5, 0.42)
	feather(Vector2(-31, 6), Vector2(30, -7), 7.5, 4.0)
	outline(INK, 16)
	flatten()
	for k in 7:
		raw(rng.randi_range(-26, 28), rng.randi_range(-4, 10), Color(PLUMAGE[3], 0.77))


## O pedaço de coluna que caiu: dois tambores tombados e o capitel.
func capital() -> void:
	shadow(2, 4, 38, 7, 0.42)
	for k in 2:
		var x := -34 + k * 25
		var y := -8 + k * 4
		part(PackedVector2Array([Vector2(x, y), Vector2(x + 18, y - 3), Vector2(x + 18, y + 11), Vector2(x, y + 14)]), STONE, -1)
		for j in 3:
			line(x + 2, y + 4 + j * 4, x + 17, y + 1 + j * 4, STONE[1])
			line(x + 2, y + 3 + j * 4, x + 17, y + j * 4, STONE[4])
		part(disc(x + 18, y + 4, 4.0, 7.2), STONE, 1)
	block(21, 9, 14, 6, 3, STONE)
	box(21, 4, 14, 2, GOLD[2])
	outline(INK, 16)
	flatten()
	chips(14, 38, -3, 14, STONE)


func wheel_low() -> void:
	shadow(2, 3, 20, 7, 0.42)
	for j in range(-9, 10): # a roda deitada: um anel achatado com os raios
		for i in range(-19, 20):
			var d := Vector2(i / 19.0, j / 9.0).length()
			var a := fposmod(atan2(j * 2.1, i) / TAU * 8.0, 1.0)
			if d > 1.0 or (d < 0.74 and d > 0.2 and absf(a - 0.5) > 0.10 / maxf(0.22, d) or (d < 0.8 and d > 0.3 and i > 6 and j > 0)):
				continue
			raw(i, j, WOOD[4 if d > 0.88 and i + j < 0 else (3 if d > 0.74 else 2)])
	outline(INK, 14)
	flatten()
	chips(8, 24, -4, 11, WOOD)


## Língua de lava velha, já preta: cordas de pedra em arco, a beira levantada. Fria: não brilha.
func slag() -> void:
	for j in range(-15, 17):
		for i in range(-40, 41):
			var u := (i + 40) / 80.0
			var half := 6.0 + sin(u * 5.0 + 0.6) * 3.0 + u * 5.0 + (h(i >> 2, 0, 108) - 0.5) * 4.0
			var c := sin(u * 4.4) * 4.0
			var d := absf(j - c) / half
			if d > 1.0 or i > 36 - absf(j - c) * 0.9:
				continue
			# Dobras que se acumulam em lóbulos de larguras diferentes, cada um montado no anterior.
			var lobe := (i + d * d * 11.0 + sin(j * 0.7) * 1.4) / (7.0 + 6.0 * h(int(u * 6.0), 1, 108))
			var rope := fposmod(lobe, 1.0)
			var tone := 3 if rope < 0.16 else (1 if rope > 0.86 else 2)
			if h(i >> 1, j >> 1, 113) < 0.22:
				tone -= 1
			if d > 0.84:
				tone = 4 if j < c else 0
			raw(i, j, Color(CHAR[tone], 0.77))
	chips(12, 42, -12, 15, CHAR)


## Leque de lascas de ardósia que escorreu da parede.
func scree() -> void:
	for k in 46:
		var u := rng.randf()
		var x := int((rng.randf() - 0.5) * (22.0 + u * 58.0))
		var y := int(-14.0 + u * 28.0)
		var n := rng.randi_range(2, 4 + int(u * 5.0))
		for i in n:
			raw(x + i, y - i / 3, Color(ROCK[5 if k % 4 == 0 else 4], 0.77))
			raw(x + i, y + 1 - i / 3, Color(ROCK[2], 0.77))
			raw(x + i + 1, y + 2 - i / 3, Color(SHADE, 0.55))


## Garras dele: quatro sulcos fundos que vão se fechando; a beira ainda está queimada.
func talons() -> void:
	for k in 4:
		var n := 44 - absi(k - 1) * 7
		for s in n:
			var u := float(s) / n
			var x := -28 + s + k * 5
			var y := -15 + k * 9 + int(sin(u * 2.2) * (6.0 - k * 3.0))
			var wide := 1 + int(sin(u * PI) * 3.4)
			for j in wide:
				raw(x, y + j, Color(CHAR[0], 0.77))
			raw(x, y - 1, Color(CHAR[1], 0.7))
			raw(x, y + wide, Color(STONE[4], 0.72))
			if u > 0.3 and u < 0.7 and h(x >> 1, y, 109) > 0.66:
				raw(x, y + wide - 1, Color(HOT[0], 0.85))
	chips(14, 36, -14, 18, STONE)


# --- encostadas na parede das salas do segundo portão

## Forno da sala do Fogo: boca em arco com brasa funda, chaminé e a pilha de carvão.
func forge() -> void:
	shadow(4, 2, 32, 4)
	part(PackedVector2Array([Vector2(-9, -30), Vector2(-7, -56), Vector2(8, -56), Vector2(10, -30)]), COALS, -1)
	part(PackedVector2Array([Vector2(-25, 3), Vector2(-24, -20), Vector2(-15, -33), Vector2(16, -33), Vector2(25, -20), Vector2(26, 3)]), COALS)
	for k in 5: # fiadas
		line(-24 + k, -4 - k * 6, 24 - k, -4 - k * 6, COALS[0])
		for x in range(-20 + (k % 2) * 6, 22 - k * 2, 12):
			line(x, -4 - k * 6, x, -k * 6 + 1, COALS[0])
	for j in range(-17, 3):
		for i in range(-13, 14):
			if j < -5 and i * i + (j + 5) * (j + 5) > 170:
				continue
			var rim := absi(i) > 10 or (j < -5 and i * i + (j + 5) * (j + 5) > 118)
			raw(i, j, GOLD[3 if i + j < -8 else 1] if rim else CHAR[0])
	for i in range(-10, 11):
		var n := int(4.0 + h(i >> 1, 0, 110) * 5.0)
		for j in n:
			raw(i, 2 - j, Color(HOT[2 if j < n - 2 and h(i, j, 111) > 0.45 else (1 if j < n - 1 else 0)], 0.85))
	part(rect(-8, -58, 17, 4), COALS, 1)
	outline()
	for k in 9:
		rock_ball(29 + (k * 5) % 11, 1 - (k / 3) * 3, 3, 3, CHAR)
	flatten()
	chips(8, 30, 3, 7, CHAR)


const COALS: Array[Color] = [Color("1c1214"), Color("38211f"), Color("5a322a"), Color("7d4a3a"), Color("a06a52"), Color("c89678")]


## Bigorna num cepo, tenaz e as lâminas já prontas na parede.
func anvil() -> void:
	shadow(4, 2, 30, 4)
	for k in 3: # escudos de bronze pendurados
		part(disc(-20 + k * 20, -41, 7.0, 7.0), GOLD, -1)
		part(disc(-20 + k * 20, -41, 3.0, 3.0), GOLD, 1)
	part(rect(-8, -12, 17, 15), WOOD)
	for x: int in [-4, 1, 5]:
		line(x, -11, x, 2, WOOD[1])
	part(PackedVector2Array([Vector2(-20, -23), Vector2(12, -23), Vector2(12, -18), Vector2(5, -16), Vector2(8, -12), Vector2(-7, -12), Vector2(-4, -16), Vector2(-11, -18)]), IRON, 1)
	line(-20, -23, 12, -23, IRON[5])
	line(15, 2, 22, -20, IRON[3])
	line(19, 2, 21, -20, IRON[4])
	outline()
	flatten()


## Potes de barro da sala da Terra, um quebrado, com areia derramada.
func jars() -> void:
	shadow(4, 2, 34, 5)
	for v: Vector4 in [Vector4(-18, 0, 12, 33), Vector4(18, 0, 13, 28), Vector4(1, 3, 9, 21)]:
		var x := v.x
		var f := v.y
		var w := v.z
		var t := v.w
		part(PackedVector2Array([Vector2(x - w * 0.5, f), Vector2(x - w, f - t * 0.45), Vector2(x - w * 0.8, f - t * 0.76), Vector2(x - w * 0.42, f - t * 0.88), Vector2(x + w * 0.42, f - t * 0.88), Vector2(x + w * 0.8, f - t * 0.76), Vector2(x + w, f - t * 0.45), Vector2(x + w * 0.5, f)]), CLAYPOT)
		part(rect(int(x - w * 0.55), int(f - t), int(w * 1.1), 4), CLAYPOT, 1)
		for i in range(int(x - w * 0.86), int(x + w * 0.86)): # faixa pintada em zigue-zague
			var y := int(f - t * 0.56) + absi(posmod(i, 6) - 3)
			if at(i, y).a > 0.78:
				raw(i, y, BONE[4 if i < x else 3])
				raw(i, y + 5, CLAYPOT[0])
	for j in 6:
		for i in range(-9 - j, 14 + j):
			if h(i, j, 112) > 0.2:
				raw(10 + i, 1 + j, Color(STRAW[4 if j < 2 else 3], 1.0))
	outline(INK, 8)
	flatten()


## Crânio de uma fera de chifre, do tamanho da parede.
func skull() -> void:
	shadow(4, 2, 34, 5)
	for s: int in [-1, 1]: # chifres laterais, curvos
		part(PackedVector2Array([Vector2(s * 20, -38), Vector2(s * 34, -44), Vector2(s * 38, -55), Vector2(s * 42, -44), Vector2(s * 38, -33), Vector2(s * 22, -29)]), BONE, 0 if s < 0 else -1)
	part(PackedVector2Array([Vector2(-22, -40), Vector2(-9, -46), Vector2(9, -46), Vector2(22, -40), Vector2(23, -30), Vector2(13, -22), Vector2(11, -6), Vector2(-11, -6), Vector2(-13, -22), Vector2(-23, -30)]), BONE)
	part(PackedVector2Array([Vector2(-13, -8), Vector2(13, -8), Vector2(15, -1), Vector2(10, 4), Vector2(-10, 4), Vector2(-15, -1)]), BONE, -1)
	part(PackedVector2Array([Vector2(-5, -20), Vector2(-1, -36), Vector2(4, -40), Vector2(5, -20)]), BONE, 1) # chifre do focinho
	for s: int in [-1, 1]:
		part(PackedVector2Array([Vector2(s * 9, -34), Vector2(s * 19, -36), Vector2(s * 18, -29), Vector2(s * 11, -26)]), CHAR, -1, false, 0.0)
		part(PackedVector2Array([Vector2(s * 3, -17), Vector2(s * 8, -18), Vector2(s * 7, -13), Vector2(s * 4, -13)]), CHAR, -1, false, 0.0)
	for k in 4:
		part(PackedVector2Array([Vector2(-11 + k * 6, -9), Vector2(-7 + k * 6, -9), Vector2(-9 + k * 6, -1 if k % 3 == 0 else -4)]), BONE, 1, true, 0.0)
	line(-14, -44, -6, -38, BONE[1])
	line(14, -44, 8, -38, BONE[0])
	crack(16, -42, 10, -0.2, 1.0, BONE[0])
	outline()
	flatten()
	chips(8, 28, 3, 7, BONE)
