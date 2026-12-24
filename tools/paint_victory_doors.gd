extends "res://tools/paint_victory.gd"

## Portas, parede trincada e pedras do teto da Estrada Vitória (S4v): assets/maps/victory_doors.png e victory_rocks.png.
## victory_doors: células de 144 × 112 com o pé em (72, 100), que é o chão diante da porta; o vão tem 64 px de largura e as
## folhas ficam de 16 a 48 px acima do pé (depois do recuo de um tile). Linhas: pedra, lutador, fogo, terra, saída do norte (Liga)
## e parede trincada (duas). Colunas: fachada, folhas, luzes A, luzes B e o ícone da vantagem da linha; na parede trincada, a parada,
## os 5 estágios do empurrão, a aberta e 3 quadros do pó que ela solta no pé.
## victory_rocks: células de 72 × 72 com o ponto do impacto em (36, 40). Ver VictoryRocks.
const DW := 144
const DH := 112
const PX := 49 ## meio do pilar
const RED: Array[Color] = [Color("2c0d10"), Color("571519"), Color("8a2222"), Color("b83a2c"), Color("dc6244"), Color("f49a6c")]
const SAND: Array[Color] = [Color("35220f"), Color("5f411d"), Color("8f6832"), Color("bb8f4a"), Color("dcb76c"), Color("f5dda0")]
const COAL: Array[Color] = [Color("120d10"), Color("221a1e"), Color("352a2e"), Color("4c3e40"), Color("6b5856"), Color("8f7a72")]
const SKIN: Array[Color] = [Color("3a2620"), Color("6a4638"), Color("98705a"), Color("c09678"), Color("dfbd98"), Color("f6e2c0")]


func _initialize() -> void:
	clip = Rect2i(-72, -100, DW, DH)
	atlas = Image.create(DW * 5, DH * 7, false, Image.FORMAT_RGBA8)
	for r in 5:
		for c in 5:
			rng.seed = 7300 + r
			origin = Vector2i(c * DW + 72, r * DH + 100)
			match c:
				0: frame(r)
				1: leaves(r)
				2, 3: lights(r, c - 2)
				4: icon(r)
	for c in 10:
		rng.seed = 7400
		origin = Vector2i((c % 5) * DW + 72, (5 + c / 5) * DH + 100)
		if c < 7:
			cracked(c)
		else:
			grit(c - 7)
	var err := atlas.save_png("res://assets/maps/victory_doors.png")
	clip = Rect2i(-36, -40, 72, 72)
	atlas = Image.create(72 * 5, 72 * 3, false, Image.FORMAT_RGBA8)
	for i in 14:
		rng.seed = 7500 + (i if i < 5 or i > 9 else 5)
		origin = Vector2i((i % 5) * 72 + 36, (i / 5) * 72 + 40)
		if i < 5:
			warning(i)
		elif i < 8:
			rng.seed = 7600 + i
			falling(i - 5)
		elif i < 10:
			impact(i - 8)
		else:
			dent(i - 10)
	quit(maxi(err, atlas.save_png("res://assets/maps/victory_rocks.png")))


# ---------------------------------------------------------------- portas

func frame(r: int) -> void:
	# Penumbra do vão, em faixas; cobre também as folhas.
	for y in range(-48, -34):
		for x in range(-32, 32):
			var a := 0.62 if y < -44 else (0.42 if y < -39 or bayer(x, y) > 0.5 else 0.0)
			if a > 0.0:
				raw(x, y, Color(SHADE, a))
	for y in range(-48, 0):
		raw(-32, y, Color(SHADE, 0.6))
		raw(-31, y, Color(SHADE, 0.35))
		raw(31, y, Color(SHADE, 0.35))
	for x in range(-32, 32): # soleira gasta
		for j in 3:
			raw(x, -3 + j, Color(STONE[[5, 3, 1][j]] if h(x >> 2, j, 90) > 0.14 else STONE[2], 0.76))
	# Terra e lajes que as bases levantaram.
	for s: int in [-1, 1]:
		for j in range(0, 9):
			for i in range(-17, 18):
				var d := float(i * i) / 289.0 + float(j * j) / 64.0
				if d < 1.0 and bayer(i, j) > d - 0.35:
					raw(s * PX + i, 1 + j, Color(ROCK[1], 0.74))
	pillar(r, -1)
	pillar(r, 1)
	lintel(r)
	outline(INK, 5)
	chips(14, 62, 4, 10, STONE)
	for y in range(3, 11):
		for x in range(-30, 30):
			raw(x, y, Color.TRANSPARENT)


func pillar(r: int, s: int) -> void:
	var c := PX * s
	block(c - 12, 4, 24, 6, 3, STONE, -1)
	match r:
		0: # matacões empilhados com um caracol fóssil no de cima
			rock_ball(c, -14, 13, 12)
			rock_ball(c + s, -32, 12, 11, STONE)
			rock_ball(c, -49, 12, 11)
			rock_ball(c, -70, 15, 15, STONE)
			ammonite(c, -69, 11)
		1: # um braço de pedra que sai do chão, faixas no pulso e o punho fechado
			part(PackedVector2Array([Vector2(c - 11, -2), Vector2(c - 8, -60), Vector2(c + 8, -60), Vector2(c + 11, -2)]), STONE)
			for k in 6:
				var y := -58 + k * 6
				part(PackedVector2Array([Vector2(c - 10, y), Vector2(c + 10, y + 2), Vector2(c + 10, y + 6), Vector2(c - 10, y + 4)]), RED if k % 2 == 0 else STONE, 0 if k % 2 == 0 else 1)
			fist(c, -73, 1.12, STONE, s)
		2: # colunas de basalto rachadas, com fogo dentro e uma bacia em cima
			for k in 3:
				part(rect(c - 11 + k * 7, -62 + (k % 2) * 7, 8, 60 - (k % 2) * 7), COAL)
			crack(c - 6, -54, 24, 0.5, 1.0, HOT[2])
			crack(c + 5, -30, 16, -0.4, 1.0, HOT[2])
			part(PackedVector2Array([Vector2(c - 14, -72), Vector2(c + 14, -72), Vector2(c + 9, -60), Vector2(c - 9, -60)]), COAL, 1)
			for i in range(-10, 11):
				raw(c + i, -72, HOT[1])
		3: # camadas de arenito, cada uma avançando para um lado, e duas garras no topo
			for k in 7:
				var o := [0, -2, 1, -1, 2, 0, 1][k] as int
				part(rect(c - 11 + o, -10 - k * 8, 22, 9), SAND, [0, -1, 1, 0, -1, 0, 1][k])
			for k: int in [2, 0, 1]: # a pata que sai do alto e segura a verga: dedos grossos, garras curvas para o vão
				var x := c - 9 + k * 9
				var n := [0, 7, 0][k] as int
				part(PackedVector2Array([Vector2(x - 5, -58), Vector2(x - 5, -72 - n), Vector2(x - 2, -76 - n), Vector2(x + 3, -76 - n), Vector2(x + 5, -72 - n), Vector2(x + 5, -58)]), SAND, 0 if k != 2 else -1)
				part(PackedVector2Array([Vector2(x - 4, -73 - n), Vector2(x - 3 - s * 2, -84 - n), Vector2(x - s * 7, -90 - n), Vector2(x + 2 - s, -83 - n), Vector2(x + 4, -73 - n)]), SKIN, 1)
		4: # a saída: pilar da via e o pano da Liga
			block(c - 10, -2, 20, 74, 3, STONE)
			for y in range(-66, -22):
				for x in range(-7, 8):
					if y > -27 and absi(absi(x) - 4) < y + 28:
						continue
					raw(c + x, y, GOLD[3 if x < 0 else 1] if absi(x) > 5 else CLOTH[4 if x == -3 or x == 3 else (3 if x < 2 else 2)])
			seal(c, -54, 5, GOLD[4], CLOTH[1])


## Verga: a laje que atravessa o vão, com a tábua escura da vantagem. O texto e o ícone são do nó.
func lintel(r: int) -> void:
	var pal: Array[Color] = [ROCK, STONE, COAL, SAND, STONE][r]
	block(-38, -46, 76, 31 if r != 4 else 22, 4, pal, 1 if r == 0 else 0)
	if r == 4:
		seal(0, -58, 7, GOLD[4], CLOTH[1])
		for s: int in [-1, 1]:
			for k in 3:
				box(s * (14 + k * 8) - 2, -59, 5, 3, GOLD[2])
				box(s * (14 + k * 8) - 2, -59, 5, 1, GOLD[4])
		return
	# Tábua encaixada, com cravos.
	box(-37, -77, 74, 30, INK)
	box(-36, -76, 72, 28, GOLD[1])
	box(-36, -76, 72, 1, GOLD[3])
	box(-35, -75, 70, 26, Color("17131c"))
	box(-35, -75, 70, 1, Color("0a080c"))
	for x: int in [-36, 34]:
		for y: int in [-76, -50]:
			box(x, y, 2, 2, GOLD[4])


func ammonite(x: int, y: int, r: int) -> void:
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var d := Vector2(i, j).length()
			if d > r + 0.3:
				continue
			var turn := log(maxf(d, 1.0) / 1.0) / log(2.0) - atan2(j, i) / TAU
			var w := fposmod(turn, 1.0)
			var rib := fposmod(atan2(j, i) / TAU * 13.0 + w * 0.8, 1.0)
			raw(x + i, y + j, STONE[0] if w < 0.2 or d > r - 0.6 else STONE[3 if rib < 0.34 else (5 if i + j < 0 else 4)])


## Punho fechado visto de frente: quatro dedos em cima, o polegar atravessado.
func fist(x: int, y: int, k: float, pal: Array[Color], s := 1) -> void:
	var u := func(a: float, b: float) -> Vector2: return Vector2(x + a * k * s, y + b * k)
	# Uma massa só, larga e baixa; os dedos são riscos nela, e não colunas.
	part(PackedVector2Array([u.call(-8, 14), u.call(-13, 6), u.call(-13, -6), u.call(-10, -10), u.call(-3, -11), u.call(5, -10), u.call(11, -8), u.call(13, -4), u.call(13, 5), u.call(8, 14)]), pal, 0, true, 0.0)
	for i in 3:
		var a: Vector2 = u.call(-6.5 + i * 6.4, -8.5 + i * 0.6)
		var b: Vector2 = u.call(-6.5 + i * 6.2, 3)
		line(int(a.x), int(a.y), int(b.x), int(b.y), pal[0])
		line(int(a.x) + 1, int(a.y) + 1, int(b.x) + 1, int(b.y), pal[4])
	for i in 4: # dobra dos dedos
		var a: Vector2 = u.call(-12.0 + i * 6.3, -3)
		line(int(a.x) + (1 if s > 0 else -4), int(a.y), int(a.x) + (4 if s > 0 else -1), int(a.y), pal[1])
	part(PackedVector2Array([u.call(-13, 2), u.call(-8, 1), u.call(4, 2), u.call(7, 4), u.call(5, 8), u.call(-9, 9), u.call(-13, 7)]), pal, 1, true, 0.0)


## Folhas: cada metade tem 32 px; o emblema grande fica partido pela junta.
func leaves(r: int) -> void:
	var pal: Array[Color] = [STONE, RED, COAL, SAND, CLOTH][r]
	for s: int in [0, 1]:
		var x0 := -32 + s * 32
		part(rect(x0, -48, 32, 32), pal, 0 if r != 4 else -1, true, 0.12)
		for x in 32: # moldura
			raw(x0 + x, -48, pal[4])
			raw(x0 + x, -17, pal[0])
			raw(x0 + x, -18, pal[1])
		match r:
			0:
				for k in 5:
					crack(x0 + rng.randi_range(3, 28), -46 + k * 6, 7, 1.0, 0.3, STONE[1])
			1:
				for x in range(x0 + 5, x0 + 32, 7):
					line(x, -47, x, -18, RED[1])
				for y: int in [-45, -21]:
					for x in range(x0 + 2, x0 + 31, 7):
						box(x, y, 3, 3, GOLD[2])
						raw(x, y, GOLD[5])
						box(x, y + 3, 3, 1, RED[0])
			2:
				for x in range(x0 + 3, x0 + 32, 8):
					box(x, -47, 2, 30, COAL[4])
					raw(x, -44, HOT[2])
			3:
				for y in range(-44, -18, 5):
					for x in 32:
						raw(x0 + x, y + int(sin((x0 + x) * 0.4) * 1.5), SAND[1])
			4:
				for y in range(-46, -18):
					raw(x0 + 2, y, GOLD[3])
					raw(x0 + 29, y, GOLD[2])
	emblem(r, 0, -33)
	for y in range(-48, -16): # junta
		raw(-1, y, INK)
		raw(0, y, Color(pal[4], 1.0) if at(0, y).a > 0.0 and h(0, y, 91) > 0.3 else pal[2])


func emblem(r: int, x: int, y: int) -> void:
	# Disco que o separa da folha.
	for j in range(-14, 15):
		for i in range(-15, 16):
			var d := Vector2(i, j * 1.06).length()
			if d < 14.6:
				raw(x + i, y + j, GOLD[3 if i + j < 0 else 1] if d > 13.2 else ([ROCK[0], RED[0], HOT[0], SAND[0], CLOTH[0]][r] as Color))
	match r:
		0: # pedra: o matacão facetado
			rock_ball(x, y + 1, 11, 11, SKIN)
		1:
			fist(x, y, 0.72, SKIN)
		2:
			for i in range(-9, 10):
				var tall := 21.0 * (1.0 - absf(i + 1) / 11.0) + (5.0 if i == 5 or i == 6 else 0.0) + (3.0 if i == -6 else 0.0)
				var low := int(9.0 - i * i * 0.07)
				for j in int(minf(tall, low + 11.0)):
					var u := (j + absf(i) * 0.9) / maxf(1.0, tall)
					raw(x + i, y + low - j, HOT[5 if u < 0.28 else (4 if u < 0.46 else (3 if u < 0.68 else (2 if u < 0.95 else 1)))])
		3: # terra: a pegada de garras, funda na areia
			part(disc(x, y + 4, 6.4, 5.0), SKIN, 0)
			for k in 3:
				var tx := x - 7 + k * 7
				var ty := y - 2 - (3 if k == 1 else 0)
				part(disc(tx, ty, 2.6, 3.0), SKIN, 0 if k < 2 else -1)
				part(PackedVector2Array([Vector2(tx - 1.6, ty - 3), Vector2(tx + 0.5, ty - 8), Vector2(tx + 2.4, ty - 3)]), SKIN, 1)
		4:
			seal(x, y, 11, GOLD[4], CLOTH[1])


## O que acende quando a porta abre: a moldura da tábua, as divisas que sobem e os olhos do pilar. Dois quadros.
func lights(r: int, f: int) -> void:
	var hot: Color = GOLD[4 + f]
	if r < 4:
		for x in range(-36, 36):
			raw(x, -76, hot)
			raw(x, -49, hot)
			if (x + f * 3) % 6 == 0:
				raw(x, -78, Color(GOLD[4], 0.7))
		for y in range(-76, -48):
			raw(-36, y, hot)
			raw(35, y, hot)
	for s: int in [-1, 1]: # divisas para cima, dos dois lados do número: vantagem
		if r == 4:
			break
		for k in 2:
			var y := -65 - k * 4 - f
			for i in 4:
				raw(s * 30 - i, y + i, GOLD[4 if k == f else 2])
				raw(s * 30 + i, y + i, GOLD[4 if k == f else 2])
				raw(s * 30 - i, y + i + 1, GOLD[2 if k == f else 1])
				raw(s * 30 + i, y + i + 1, GOLD[2 if k == f else 1])
	var ink: Color = [GOLD[4], Color("ff8a68"), HOT[3], SAND[5], CLOTH[5]][r]
	for s: int in [-1, 1]:
		var c := PX * s
		if r == 2:
			for x in range(-9, 10):
				var tall := int((1.0 - x * x / 90.0) * (12.0 + sin(x * 0.9 + f * 2.4) * 6.0))
				for j in tall:
					raw(c + x, -73 - j, Color(HOT[4 if j < tall * 0.35 else (3 if j < tall * 0.7 else 2)], 0.77))
		else:
			for i in range(-4, 5): # veio aceso na base do pilar
				raw(c + i, -4 + (absi(i) + f) % 2, ink)
	# Luz que vaza do vão para a soleira.
	for y in range(-3, 9):
		for x in range(-30, 30):
			if bayer(x, y + f) > 0.55 + (y + 3) * 0.035:
				raw(x, y, Color(ink, 0.34))


## Vantagem da porta desta linha: coração, espada, ampulheta e bota com asa. 13 × 13, centro no pé da célula.
func icon(r: int) -> void:
	match r:
		0:
			const HEART: Array[String] = ["..###...###..", ".#oo##.#oo##.", "#owoo###oooo#", "#ooooooooooo#", "#ooooooooooo#", ".#ooooooooo#.", "..#ooooooo#..", "...#ooooo#...", "....#ooo#....", ".....#o#.....", "......#......"]
			stamp(HEART, {"#": Color("5a1218"), "o": Color("ee4a4a"), "w": Color("ffe0d8")})
		1:
			const SWORD: Array[String] = ["..........###", ".........#ws#", "........#ws#.", ".......#ws#..", "......#ws#...", ".#...#ws#....", ".##.#ws#.....", "..###s#......", "...###.......", "..#b###......", ".#b#..#......", "#b#..........", "##..........."]
			stamp(SWORD, {"#": Color("2a2230"), "w": Color("ffffff"), "s": Color("a8b4d8"), "b": Color("dc6244")})
		2:
			const GLASS: Array[String] = ["###########", "#ggggggggg#", ".#wwwwwww#.", ".#wsssssw#.", "..#wsssw#..", "...#wsw#...", "...#wsw#...", "..#wwsww#..", ".#wwsssww#.", ".#wsssssw#.", "#ggggggggg#", "###########"]
			stamp(GLASS, {"#": Color("3d2b18"), "g": Color("dcb45e"), "w": Color("d8ecff"), "s": Color("ff9a3a")})
		3:
			const BOOT: Array[String] = [".....#####...", ".ww..#bbb#...", "wwww.#bbb#...", ".wwww#bbb#...", "wwwww#bbb##..", ".wwww#bbbbb#.", "...ww#bbbbbb#", ".....#bbbbbb#", ".....#######.", ".....#kk#kk#."]
			stamp(BOOT, {"#": Color("2c1a14"), "b": Color("c87a3c"), "w": Color("e8f4ff"), "k": Color("6d4f26")})


func stamp(rows: Array[String], pal: Dictionary) -> void:
	for y in rows.size():
		for x in rows[y].length():
			if pal.has(rows[y][x]):
				raw(x - rows[0].length() / 2, y - rows.size() / 2, pal[rows[y][x]])


# ---------------------------------------------------------------- parede trincada

## Estágio 0: um raio fino que nenhuma outra parede tem e lascas novas no chão. 1 a 5, enquanto se empurra: já no primeiro a
## fresta engrossa, ganha ramos e solta um bloco do lugar; do segundo em diante há ouro por trás. 6: aberta, os cacos que ficaram
## presos nas beiras e o entulho para os lados.
func cracked(stage: int) -> void:
	if stage == 6:
		for s: int in [-1, 1]:
			for k in 7:
				var y := -47 + k * 5
				rock_ball(s * (31 - int(h(k, s, 92) * 5.0)), y, 4 + int(h(k, s, 93) * 4.0), 4, ROCK)
			for k in 4:
				rock_ball(s * (22 + k * 5), -11 + int(h(k, s, 94) * 8.0), 3 + k % 3, 3, STONE if k == 1 else ROCK)
		for y in range(-48, -38):
			for x in range(-27, 28):
				if at(x, y).a < 0.1 and bayer(x, y) > (y + 48) * 0.09:
					raw(x, y, Color(SHADE, 0.55))
		outline(INK, 0)
		flatten()
		chips(16, 30, -14, 2)
		return
	var trunk: Array[Vector2i] = [Vector2i(-2, -17), Vector2i(1, -22), Vector2i(-4, -27), Vector2i(2, -32), Vector2i(-1, -37), Vector2i(5, -43)]
	var arms: Array[Vector4i] = [Vector4i(1, -22, 11, -25), Vector4i(11, -25, 17, -22), Vector4i(-4, -27, -13, -31), Vector4i(-13, -31, -17, -38),
		Vector4i(2, -32, 13, -37), Vector4i(-1, -37, -9, -42), Vector4i(-4, -27, -15, -21), Vector4i(13, -37, 21, -34), Vector4i(17, -22, 24, -26),
		Vector4i(-17, -38, -25, -35), Vector4i(-15, -21, -23, -18), Vector4i(21, -34, 24, -42), Vector4i(-25, -35, -28, -43)]
	var many := [4, 8, 10, 11, 13, 13][stage] as int
	var fat := [0, 2, 2, 2, 3, 3][stage] as int
	# Blocos que saíram do lugar: o tampo pega luz e embaixo abre uma sombra.
	var loose: Array[Vector3i] = [Vector3i(8, -31, 8), Vector3i(-11, -25, 8), Vector3i(12, -18, 7), Vector3i(-15, -34, 7), Vector3i(2, -41, 6)]
	for k in stage:
		var b := loose[k]
		rock_ball(b.x + (stage - k) / 2 * signi(b.x), b.y + (stage - k) / 2, b.z, b.z - 3, ROCK)
		for i in range(-b.z + 1, b.z):
			raw(b.x + i, b.y + b.z - 2 + (stage - k) / 2, INK)
	for k in trunk.size() - 1:
		slit(trunk[k], trunk[k + 1], fat, stage)
	for k in many:
		var a := arms[k]
		slit(Vector2i(a.x, a.y), Vector2i(a.z, a.w), maxi(0, fat - (1 if k < 7 else 2)), stage)
	chips(3 + stage * 4, 16 + stage * 3, -14, -7)
	if stage == 0:
		for k in 16:
			raw(rng.randi_range(-10, 12), rng.randi_range(-15, -9), Color(ROCK[4], 0.5))
	for k in stage:
		rock_ball([-14, 12, -22, 21, 3][k] as int, -12 + (k % 2) * 4, 3 + k % 2, 3)


## Pó que a parede solta no pé enquanto cede: chumaços que se abrem para os lados.
func grit(f: int) -> void:
	for k in 8:
		var s := -1 if k % 2 == 0 else 1
		var x := s * (5 + (k / 2) * 6 + f * 4)
		var y := -11 - int(h(k, 0, 115) * 5.0) - f * 2
		var r := 5.5 - (k / 2) * 0.6 - f * 0.7 + h(k, 1, 115) * 2.0
		for j in range(-8, 9):
			for i in range(-8, 9):
				var d := Vector2(i, j * 1.2).length()
				if d > r or bayer(x + i, y + j) < f * 0.30:
					continue
				var lit := Vector2(i, j).dot(Vector2(-0.6, -0.8)) / r
				raw(x + i, y + j, Color(ROCK[5 if lit > 0.35 else (4 if lit > -0.3 else 3)], 0.9))


func slit(a: Vector2i, b: Vector2i, fat: int, stage: int) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for k in n + 1:
		var x := roundi(lerpf(a.x, b.x, float(k) / n))
		var y := roundi(lerpf(a.y, b.y, float(k) / n))
		for i in range(-fat, fat + 1):
			raw(x + i, y, (GOLD[4 if i == 0 and stage == 5 else (3 if stage > 3 else 2)] if stage > 1 else ROCK[0]) if absi(i) < fat else INK)
		if fat == 0:
			raw(x, y, INK)
		if at(x + fat + 1, y).a < 0.1:
			raw(x + fat + 1, y, Color(ROCK[4 if stage == 0 else 5], 1.0))


# ---------------------------------------------------------------- pedras do teto

## Aviso no chão, no raio exato do golpe (58 px = 29 de arte): anel de terra que treme e a sombra que cresce.
func warning(f: int) -> void:
	var grow := 6.0 + f * 4.6
	for j in range(-29, 30):
		for i in range(-29, 30):
			var d := Vector2(i, j).length()
			if d > 29.4:
				continue
			var a := atan2(j, i)
			if d > 27.4:
				if fposmod(a / TAU * 20.0 + f * 0.5, 1.0) < 0.66:
					raw(i, j, Color("ffe9b8") if d < 28.5 else Color("ffb45a"))
				else:
					raw(i, j, Color(INK, 0.6))
			elif d > 26.4:
				raw(i, j, Color(INK, 0.6))
			elif d < grow:
				raw(i, j, Color(SHADE, 0.68 if d < grow - 3.0 or bayer(i, j) > 0.4 else 0.4))
			elif bayer(i, j) > 0.62:
				raw(i, j, Color(Color("ffb45a"), 0.30))
	for k in 5: # pedrinhas que já caem
		var q := Vector2i(roundi(cos(k * 2.3 + f) * 17.0), roundi(sin(k * 2.3 + f) * 15.0))
		box(q.x, q.y, 2, 1, ROCK[5])
		box(q.x, q.y + 1, 2, 1, ROCK[1])


func falling(k: int) -> void:
	var y := -10
	rock_ball(0, y, 20, 18, ROCK)
	rock_ball(-9 + k * 8, y + 7, 9, 8, ROCK if k != 1 else STONE)
	rock_ball(8 - k * 6, y - 8, 8, 7)
	outline(INK, 30)
	for i in 7: # rastro de pó
		var x := -15 + i * 5
		for j in range(-39, y - 14 + int(h(i, k, 95) * 6.0)):
			if at(x, j).a < 0.1 and h(x, j >> 1, 96) < 0.55:
				raw(x, j, Color(ROCK[5], 0.55))


func impact(f: int) -> void:
	for k in 15 if f == 0 else 11: # nuvem baixa que se abre, em chumaços de tamanhos diferentes
		var a := k * 2.4 if f == 0 else TAU * (k + h(k, 3, 97) * 0.8) / 11.0
		var far := 19.0 - k * 1.2 if f == 0 else 23.0 + h(k, f, 97) * 6.0
		var size := (5.0 + h(k, 5, 97) * 5.0) * (1.0 if f == 0 else 0.75)
		var q := Vector2(cos(a) * far, sin(a) * far * 0.8)
		for j in range(-10, 11):
			for i in range(-10, 11):
				var p := Vector2(i, j)
				var x := roundi(q.x) + i
				var y := roundi(q.y) + j
				if p.length() > size + h(x >> 1, y >> 1, 99) * 1.6 or not clip.has_point(Vector2i(x, y)):
					continue
				if f == 1 and bayer(x, y) < 0.40:
					continue
				var lit := p.dot(Vector2(-0.6, -0.8)) / size
				raw(x, y, Color(ROCK[5 if lit > 0.35 else (4 if lit > -0.3 else 3)], 0.94))
	for k in 9:
		var a := TAU * k / 9.0 + 0.3
		rock_ball(roundi(cos(a) * (8 + (k * 5) % 13 + f * 9)), roundi(sin(a) * (7 + (k * 3) % 9 + f * 8)) - 5 + f * 3, 2 + (k + f) % 3, 2 + k % 2, ROCK)


## Marca que fica: cratera rasa e cacos; os dois últimos quadros se desfazem em pontilhado.
func dent(f: int) -> void:
	for j in range(-14, 15):
		for i in range(-22, 23):
			var d := float(i * i) / 484.0 + float(j * j) / 196.0 + (h(i >> 2, j >> 1, 98) - 0.5) * 0.3
			if d < 0.9:
				raw(i, j, Color(ROCK[0] if d < 0.5 else (ROCK[4] if i + j < -4 else ROCK[2]), 0.74))
	for k in 7:
		rock_ball(roundi(cos(k * 0.9) * 15.0), roundi(sin(k * 0.9) * 9.0), 3 + k % 4, 3 + k % 2, STONE if k == 2 else ROCK)
	outline(INK, 28)
	if f > 0:
		for y in range(-30, 28):
			for x in range(-34, 34):
				if bayer(x, y) < f * 0.27:
					raw(x, y, Color.TRANSPARENT)
