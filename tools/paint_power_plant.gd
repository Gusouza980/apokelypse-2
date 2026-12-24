extends "res://tools/pixel_painter.gd"

## Atlas da Usina (plano 2026-12-22-kanto-mapas-secretos, S1v). Células de 96 × 80 pixels de arte, pé em (48, 58).
## Linha 0: peças do cenário (transformador, painel, turbina, carretel). Linha 1: gerador apagado, ligado A, ligado B e a
## base dele no chão (centro em (48, 40)). Linha 2: bolas do apagão, de 24 × 24.
## Linhas 3 a 7: o resto da usina (ordem em `more`; as quatro últimas são de chão, sem volume).
## Lâmpadas do cenário têm alfa LAMP: scenery_deco.gdshader as acende com o setor.
## Gerar com godot --headless --script tools/paint_power_plant.gd e reimportar.
const W := 96
const H := 80
const LAMP := 0.85
const INK := Color("070d0f")
const T: Array[Color] = [Color("121e20"), Color("1f3133"), Color("2f4847"), Color("466562"), Color("67897f"), Color("9cbbaa")]
const R: Array[Color] = [Color("2c150e"), Color("56291a"), Color("873f1f"), Color("b8672d"), Color("dd9a4c")]
const C: Array[Color] = [Color("35180f"), Color("70351b"), Color("ad5c28"), Color("de9142"), Color("ffcf86")]
const K: Array[Color] = [Color("371f1c"), Color("693628"), Color("a35539"), Color("d88a5c"), Color("f6c79a")]
const E: Array[Color] = [Color("7d4f10"), Color("d99a1a"), Color("ffe04f"), Color("fffbd2")]
const N: Array[Color] = [Color("1b1c1a"), Color("2f2f2b"), Color("47453d"), Color("625e52"), Color("807a69")]
## Cada setor tem a sua tinta: ferro com fuligem (caldeiras), esmalte creme (comando) e azul (bombas).
const I: Array[Color] = [Color("14110f"), Color("27211e"), Color("3d3630"), Color("584f46"), Color("7a7163"), Color("a89f8a")]
const P: Array[Color] = [Color("2b2f28"), Color("474d40"), Color("6b7159"), Color("8e9271"), Color("b2b28d"), Color("d8d5b2")]
const B: Array[Color] = [Color("0f1d2b"), Color("183248"), Color("234c66"), Color("356a88"), Color("5891aa"), Color("98c3cc")]
const V: Array[Color] = [Color("14362f"), Color("24594c"), Color("3d8570"), Color("6fb59a")] # azinhavre e musgo
## Luz de cima-esquerda num cilindro: índice da paleta por fração da largura.
const ROUND: Array[int] = [1, 3, 4, 5, 4, 3, 3, 2, 2, 1, 1, 0]


func _initialize() -> void:
	atlas = Image.create(W * 4, H * 8, false, Image.FORMAT_RGBA8)
	rng.seed = 2212
	var jobs: Array[Callable] = [transformer, panel, turbine, spool, generator.bind(0), generator.bind(1), generator.bind(2), pad]
	for i in jobs.size():
		origin = Vector2i((i % 4) * W + W / 2, (i / 4) * H + 58)
		jobs[i].call()
	clip = Rect2i(-12, -12, 24, 24)
	for i in 5:
		origin = Vector2i(i * 24 + 12, 2 * H + 12)
		ball(i)
	clip = Rect2i(-48, -58, 96, 80)
	var more: Array[Callable] = [boiler, coal, manifold, tower, battery, switchgear, pump, tank, coils, barrels, crates,
		tubes, forklift, column, tools_low, glass_low, plates_low, hose_low]
	for i in more.size():
		rng.seed = 900 + i
		origin = Vector2i(((12 + i) % 4) * W + W / 2, ((12 + i) / 4) * H + 58)
		more[i].call()
	quit(atlas.save_png("res://assets/maps/power_plant.png"))


func at(x: int, y: int) -> Color:
	return atlas.get_pixel(origin.x + x, origin.y + y) if clip.has_point(Vector2i(x, y)) else Color.TRANSPARENT


## Troca o pixel sem misturar (lâmpada).
func raw(x: int, y: int, c: Color) -> void:
	if clip.has_point(Vector2i(x, y)):
		atlas.set_pixel(origin.x + x, origin.y + y, c)


func lamp(x: int, y: int, w: int, h: int, c: Color) -> void:
	box(x - 1, y - 1, w + 2, h + 2, INK)
	for j in h:
		for i in w:
			raw(x + i, y + j, Color(c, LAMP))


## Cilindro em pé, com a boca de cima e o pé arredondados.
func drum(cx: int, half: int, y0: int, y1: int, pal: Array[Color], bow := 3) -> void:
	for i in range(-half, half + 1):
		var u := float(i + half) / float(half * 2 + 1)
		var c := pal[mini(ROUND[int(u * 12.0)], pal.size() - 1)]
		var drop := int(round(sqrt(maxf(0.0, 1.0 - pow(float(i) / (half + 0.5), 2.0))) * bow))
		for y in range(y0 + drop, y1 + drop + 1):
			dot(cx + i, y, c)


## Cilindro deitado.
func pipe(x0: int, x1: int, y: int, h: int, pal: Array[Color]) -> void:
	for j in h:
		var c := pal[mini(ROUND[clampi(int(float(j) / h * 12.0), 0, 11)], pal.size() - 1)]
		box(x0, y + j, x1 - x0 + 1, 1, c)


## Isolador de louça: pratos empilhados e o borne.
func bushing(x: int, y: int, n: int, live := false) -> void:
	box(x - 1, y - n * 3, 3, n * 3, K[1])
	for k in n:
		var w := 4 if k < n - 1 else 3
		var yy := y - k * 3 - 2
		box(x - w, yy + 1, w * 2 + 1, 1, K[0])
		box(x - w, yy, w * 2 + 1, 1, K[2])
		box(x - w + 1, yy, 3, 1, K[4])
	box(x - 1, y - n * 3 - 3, 3, 3, E[2] if live else T[4])
	dot(x - 1, y - n * 3 - 3, E[3] if live else T[5])
	dot(x + 1, y - n * 3 - 1, E[1] if live else T[2])


## Ferrugem que escorre das juntas, só por cima do metal já pintado.
func rust(x: int, y: int, w: int, h: int, n: int) -> void:
	for k in n:
		var px := rng.randi_range(x, x + w - 1)
		var py := rng.randi_range(y, y + h / 2)
		var len := rng.randi_range(2, maxi(3, h / 2))
		for j in len:
			if at(px, py + j).a < 0.99:
				break
			dot(px, py + j, R[3] if j == 0 else (R[2] if j < len / 2 else R[1]))
		if rng.randf() < 0.6 and at(px + 1, py).a > 0.99:
			dot(px + 1, py, R[2])
			if at(px + 1, py + 1).a > 0.99:
				dot(px + 1, py + 1, R[1])


## Contorno escuro de 1 px em volta do volume opaco.
func outline() -> void:
	var edge: Array[Vector2i] = []
	for y in range(clip.position.y, clip.end.y):
		for x in range(clip.position.x, clip.end.x):
			if at(x, y).a > 0.78:
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if at(x + d.x, y + d.y).a > 0.78:
					edge.append(Vector2i(x, y))
					break
	for e in edge:
		raw(e.x, e.y, INK)


## Mancha chapada de borda irregular, atrás do que já existe não: chame antes do volume.
func stain(x: int, y: int, w: int, h: int, c: Color) -> void:
	for j in range(-h, h + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (h * h)
			var wob := 0.24 * sin(i * 0.55 + x) + 0.2 * sin(j * 1.3 + i * 0.21 + y)
			if d < 0.86 + wob or (d < 1.05 + wob and (i + j) % 2 == 0):
				raw(x + i, y + j, c)


## Pé de concreto: laje baixa com quina gasta, por baixo do volume. Lascas em volta.
func plinth(x0: int, x1: int, top: int, foot: int) -> void:
	stain((x0 + x1) / 2 + 3, foot, (x1 - x0) / 2 + 9, 8, Color(0.02, 0.04, 0.04, 0.42))
	# Contrapiso rasgado em volta: a chapa foi cortada para assentar o bloco, com a borda irregular e a quina clara.
	for i in range(x0 - 9, x1 + 10):
		var out := maxi(0, maxi(x0 - i, i - x1))
		var low := foot + 8 - out * 2 / 3 + int(round(1.4 * sin(i * 0.21 + x0) + 0.9 * sin(i * 0.83)))
		var high := foot + 1 if out == 0 else top + 1 + out / 2
		for y in range(high, low + 1):
			var c := N[2] if posmod(i * 5 + y * 3, 13) > 1 else N[1]
			if y == low or (out == 9 and y > high):
				c = T[4] if posmod(i, 9) > 1 else T[2]
			elif y == low - 1 or (out == 0 and y < foot + 3):
				c = N[0]
			raw(i, y, Color(c, 0.76))
	for k in 5: # rachaduras que saem do bloco e atravessam as chapas
		var x := rng.randi_range(x0, x1)
		var y := foot + 8
		for j in rng.randi_range(4, 7):
			raw(x, y, Color(INK, 0.7))
			x += rng.randi_range(-1, 1)
			y += 1
	for i in range(x0 + 2, x1 + 7): # sombra curta do bloco, em dois planos
		for y in range(foot + 1, foot + 4):
			if y < foot + 3 or (i & 1) == 0:
				raw(i, y, Color(N[0], 0.77))
	for k in 9: # ferrugem lavada que desce do pé para o piso
		var x := rng.randi_range(x0 + 2, x1 - 2)
		var len := rng.randi_range(4, 12)
		for j in len:
			if j < len - 3 or (x + j) % 2 == 0:
				raw(x, foot + 1 + j, Color(R[2] if j < 4 else R[1], 0.62))
				if j < len / 2:
					raw(x + 1, foot + 1 + j, Color(R[1], 0.55))
	box(x0, top, x1 - x0 + 1, foot - top + 1, N[1])
	box(x0, top, x1 - x0 + 1, maxi(2, (foot - top) / 2), N[3])
	box(x0, top, x1 - x0 + 1, 1, N[4])
	for k in 7:
		var x := rng.randi_range(x0, x1 - 3)
		box(x, top + rng.randi_range(1, 2), rng.randi_range(1, 4), 1, N[2])
		box(rng.randi_range(x0, x1 - 2), foot, 2, 1, N[0])


func debris(spread: int, n: int) -> void:
	for k in n:
		var x := rng.randi_range(-spread, spread)
		var y := rng.randi_range(5, 13)
		if at(x, y).a > 0.9:
			continue
		var c := [N[3], T[3], R[2]][rng.randi_range(0, 2)] as Color
		raw(x, y, c)
		raw(x + 1, y, c.darkened(0.3))
		raw(x, y + 1, Color(INK, 0.6))
		raw(x + 1, y + 1, Color(INK, 0.6))


func transformer() -> void:
	plinth(-36, 36, -3, 4)
	# Óleo que vaza do registro.
	stain(25, 11, 15, 5, Color(0.03, 0.05, 0.07, 0.72))
	raw(18, 9, Color(T[4], 0.7))
	for i in 6:
		raw(19 + i, 8, Color(T[3], 0.7))
		raw(28 + i, 13, Color(T[2], 0.7))
	# Radiadores: aletas dos dois lados.
	for side: int in [-1, 1]:
		for k in 4:
			var x := side * (24 + k * 3) - (1 if side < 0 else 0)
			var c := 3 if side < 0 else 2
			box(x, -31 + k, 2, 29 - k, T[c])
			box(x, -31 + k, 1, 29 - k, T[c + 1])
			box(x, -31 + k, 2, 1, T[5])
			box(x + (2 if side > 0 else -1), -30 + k, 1, 28 - k, T[0])
		pipe(-34 if side < 0 else 22, -22 if side < 0 else 34, -27, 3, T)
		pipe(-34 if side < 0 else 22, -22 if side < 0 else 34, -9, 3, T)
	# Tanque: tampa clara, cara em três planos e nervuras.
	box(-23, -35, 46, 34, T[2])
	box(-23, -35, 14, 34, T[3])
	box(14, -35, 9, 34, T[1])
	box(-24, -40, 48, 6, T[4])
	box(-24, -40, 48, 1, T[5])
	box(-24, -35, 48, 1, T[1])
	for x: int in [-22, -8, 7, 20]:
		box(x, -34, 2, 32, T[4] if x < 0 else T[3])
		box(x + 2, -34, 1, 32, T[0])
	box(-23, -4, 46, 3, T[1])
	for x in range(-22, 23, 5): # parafusos da tampa
		dot(x, -37, T[1])
		dot(x, -38, T[5])
	# Conservador de óleo deitado no alto, em dois pés.
	box(11, -46, 2, 7, T[1])
	box(20, -46, 2, 7, T[1])
	pipe(8, 30, -54, 10, T)
	box(8, -54, 2, 10, T[4])
	box(29, -54, 2, 10, T[0])
	box(18, -54, 1, 10, T[1])
	# Buchas de louça.
	bushing(-18, -38, 4)
	bushing(-9, -38, 4)
	bushing(0, -38, 3)
	# Placa de alta tensão: triângulo amarelo gasto com o raio.
	# Mostrador e lâmpada do setor.
	oval(14, -24, 3, 3, INK)
	oval(14, -24, 2, 2, N[4])
	dot(15, -25, R[2])
	dot(14, -24, INK)
	lamp(11, -14, 3, 3, E[2])
	# Registro que pinga.
	box(17, -7, 4, 3, R[2])
	box(18, -9, 2, 2, R[3])
	rust(-23, -34, 46, 24, 26)
	rust(-35, -30, 11, 22, 8)
	rust(24, -30, 11, 22, 8)
	rust(9, -52, 20, 8, 7)
	for j in 11:
		box(-1 - j / 2, -28 + j, (j / 2) * 2 + 3, 1, INK)
		if j > 1 and j < 10:
			box(-j / 2, -28 + j, (j / 2) * 2 + 1, 1, E[1] if j != 7 else E[0])
	for p: Vector2i in [Vector2i(1, -25), Vector2i(0, -24), Vector2i(-1, -23), Vector2i(0, -22), Vector2i(1, -22), Vector2i(0, -21), Vector2i(-1, -20)]:
		dot(p.x, p.y, INK)
	debris(40, 10)
	outline()


func panel() -> void:
	plinth(-23, 23, -2, 3)
	# Três gabinetes; o do meio é mais alto, o da direita está aberto.
	for k in 3:
		var x := -22 + k * 15
		var top := -38 if k == 1 else -34
		box(x, top, 14, -top - 1, T[3 - k / 2])
		box(x, top - 3, 14, 3, T[4])
		box(x, top - 3, 14, 1, T[5])
		box(x, top, 1, -top - 1, T[4])
		box(x + 13, top, 1, -top - 1, T[0])
		box(x, -5, 14, 3, T[1])
		for v in 3: # venezianas
			box(x + 3, -13 + v * 3, 8, 1, T[0])
			box(x + 3, -12 + v * 3, 8, 1, T[4])
	# Mostradores do gabinete da esquerda.
	for g in 2:
		var gx := -18 + g * 7
		oval(gx, -27, 3, 3, INK)
		oval(gx, -27, 2, 2, N[4])
		line(gx, -27, gx + (1 if g == 0 else -1), -29, R[2])
	for g in 3:
		lamp(-19 + g * 4, -20, 2, 2, [E[2], Color("7dff9a"), Color("ff5a3c")][g])
	# Meio: quadro mímico com a rede e a alavanca grande.
	box(-5, -35, 10, 12, INK)
	for p: Vector4i in [Vector4i(-4, -33, 3, -33), Vector4i(3, -33, 3, -27), Vector4i(3, -27, -2, -27), Vector4i(-2, -27, -2, -30)]:
		line(p.x, p.y, p.z, p.w, C[2])
	for p: Vector2i in [Vector2i(-4, -33), Vector2i(3, -33), Vector2i(3, -27), Vector2i(-2, -30)]:
		raw(p.x, p.y, Color(E[2], LAMP))
	box(-2, -20, 5, 5, T[1])
	line(0, -18, 3, -23, N[4])
	box(3, -25, 2, 3, R[3])
	# Direita: porta caída e fios soltos.
	box(10, -32, 9, 18, INK)
	for w in 4:
		var c := [R[3], C[2], T[4], E[0]][w] as Color
		var x := 11 + w * 2
		var y := -31
		for s in 13 + w * 2:
			dot(x, y + s, c)
			if s % 5 == 4:
				x += 1 if (s / 5 + w) % 2 == 0 else -1
	polygon(22, -2, PackedVector2Array([Vector2(0, -30), Vector2(6, -25), Vector2(6, 2), Vector2(0, 0)]), T[2])
	line(22, -32, 28, -27, T[5])
	line(28, -26, 28, 0, T[1])
	dot(26, -16, N[4])
	rust(-22, -34, 12, 5, 4)
	rust(-22, -12, 44, 9, 12)
	rust(-7, -38, 13, 4, 4)
	rust(8, -34, 14, 4, 3)
	rust(22, -28, 6, 20, 5)
	debris(27, 8)
	outline()


func turbine() -> void:
	plinth(-42, 41, -5, 4)
	# Berços.
	for x: int in [-24, 2, 26]:
		box(x, -12, 9, 9, T[1])
		box(x, -12, 2, 9, T[3])
	# Carcaça deitada, em três diâmetros, com cintas aparafusadas.
	pipe(-20, 10, -39, 31, T)
	pipe(11, 27, -35, 24, T)
	pipe(28, 40, -29, 14, T)
	for b: Vector3i in [Vector3i(-7, -40, 33), Vector3i(9, -40, 33), Vector3i(26, -36, 26), Vector3i(39, -30, 16)]:
		pipe(b.x, b.x + 3, b.y, b.z, T)
		box(b.x + 4, b.y + 2, 1, b.z - 4, T[0])
		for j in range(3, b.z - 2, 5):
			dot(b.x + 1, b.y + j, T[5])
			dot(b.x + 1, b.y + j + 1, T[0])
	# Rasgo de chapa arrancada: o cobre do estator aparece.
	polygon(-2, -23, PackedVector2Array([Vector2(-3, -6), Vector2(8, -8), Vector2(9, 5), Vector2(4, 7), Vector2(-4, 4)]), INK)
	for j in range(-28, -17):
		for i in range(-3, 7):
			if at(i, j).is_equal_approx(INK) and j % 3 != 0:
				dot(i, j, C[3] if (i + j) % 5 == 0 else C[2 - (j % 3) / 2])
	# Cano de vapor que sobe e dobra para trás.
	drum(18, 5, -50, -35, T, 2)
	box(12, -44, 13, 2, T[4])
	box(12, -42, 13, 1, T[0])
	oval(18, -50, 5, 2, T[4])
	oval(18, -50, 3, 1, INK)
	# Boca com as pás do rotor.
	oval(-25, -23, 17, 18, T[1])
	oval(-26, -24, 16, 17, T[4])
	oval(-25, -23, 14, 15, INK)
	for k in 10:
		var a := TAU * k / 10.0
		var tip := Vector2(cos(a) * 12.5, sin(a) * 13.5)
		var side := Vector2(cos(a + 0.42) * 12.0, sin(a + 0.42) * 13.0)
		polygon(-25, -23, PackedVector2Array([Vector2.ZERO, tip, side]), T[3] if sin(a) < 0.2 else T[2])
		line(-25, -23, -25 + int(tip.x), -23 + int(tip.y), T[5] if sin(a) < 0.0 else T[4])
	oval(-25, -23, 4, 4, R[1])
	oval(-26, -24, 3, 3, R[3])
	dot(-27, -25, R[4])
	lamp(32, -24, 3, 2, E[2])
	rust(-18, -38, 57, 26, 34)
	debris(44, 12)
	outline()


func spool() -> void:
	stain(3, 3, 22, 8, Color(0.02, 0.04, 0.04, 0.45))
	# Ponta do cabo que escapa para o chão.
	for i in 26:
		var y := 8 + int(round(sin(i * 0.33) * 2.0))
		raw(-2 - i, y + 1, Color(INK, 0.7))
		raw(-2 - i, y, T[0])
		raw(-2 - i, y - 1, N[3] if i % 6 < 4 else N[2])
	# Carretel de pé: dois discos de madeira e o cabo enrolado.
	oval(14, -13, 11, 14, R[0])
	oval(13, -13, 11, 14, R[1])
	for i in range(-2, 17):
		for j in range(-11, 11):
			dot(i, -13 + j, [INK, N[1], N[4], N[2]][posmod(i, 4)] if j < 5 else [INK, INK, N[2], N[1]][posmod(i, 4)])
	oval(-7, -13, 12, 14, R[1])
	oval(-8, -14, 11, 13, R[2])
	for y in range(-26, 0, 6):
		for i in range(-20, 5):
			if at(i, y).is_equal_approx(R[2]):
				dot(i, y, R[1])
	for k in 14:
		var y := rng.randi_range(-24, -4)
		var x := rng.randi_range(-17, -1)
		for i in rng.randi_range(2, 5):
			if at(x + i, y).is_equal_approx(R[2]):
				dot(x + i, y, R[3])
	oval(-8, -14, 4, 4, INK)
	oval(-8, -14, 3, 3, T[3])
	oval(-8, -14, 1, 1, INK)
	for d: Vector2i in [Vector2i(0, -9), Vector2i(8, 0), Vector2i(0, 9), Vector2i(-8, 0)]:
		dot(-8 + d.x, -14 + d.y, T[5])
		dot(-8 + d.x, -13 + d.y, R[0])
	debris(18, 5)
	outline()


## Dínamo vertical. `live` 0 apagado, 1 e 2 os dois quadros ligados: a mesma silhueta, só a luz muda.
func generator(live: int) -> void:
	rng.seed = 77 # a ferrugem é a mesma nos três quadros
	var hot := live > 0
	# Flange aparafusado na base.
	drum(0, 14, -7, -1, T, 5)
	oval(0, -7, 14, 5, T[3])
	oval(-1, -8, 12, 4, T[4])
	for b: Vector2i in [Vector2i(-12, -5), Vector2i(-7, -3), Vector2i(0, -2), Vector2i(7, -3), Vector2i(12, -5)]:
		box(b.x, b.y, 2, 2, T[5])
		dot(b.x + 1, b.y + 1, T[0])
	# Corpo com a janela do enrolamento.
	drum(0, 11, -33, -9, T, 3)
	for y in range(-27, -9):
		for x in range(-8, 9):
			var drop := int(round(sqrt(1.0 - pow(x / 11.5, 2.0)) * 3.0)) - 2
			var band := posmod(y, 4)
			var c := C[1] if band == 0 else (C[3] if band == 1 else (C[2] if band == 2 else C[0]))
			if x > 4:
				c = c.darkened(0.35)
			if hot:
				var run := posmod(y + live * 2, 4)
				c = E[3] if run == 0 else (E[2] if run < 3 else E[1])
				if x > 4 or x < -6:
					c = E[1] if run < 3 else E[0]
			dot(x, y + drop, c)
	for x: int in [-9, -4, 1, 6]: # costelas da grade
		var drop := int(round(sqrt(1.0 - pow(x / 11.5, 2.0)) * 3.0)) - 2
		box(x, -28 + drop, 2, 20, T[2])
		box(x, -28 + drop, 1, 20, E[2] if hot and x > -9 else T[4])
	# Cintas.
	drum(0, 13, -33, -30, T, 3)
	oval(0, -34, 13, 4, T[3])
	oval(-1, -35, 11, 3, T[4])
	oval(0, -36, 7, 3, T[2])
	oval(-1, -37, 6, 2, T[4])
	for x in range(-11, 12, 5):
		dot(x, -29 + int(round(sqrt(1.0 - pow(x / 13.5, 2.0)) * 3.0)), T[5])
	# Cano que desce do lado e entra no piso.
	box(-17, -24, 6, 3, T[4])
	box(-17, -22, 6, 1, T[1])
	box(-18, -24, 3, 23, T[3])
	box(-18, -24, 1, 23, T[5])
	box(-16, -21, 1, 20, T[1])
	box(-19, -3, 5, 3, T[2])
	box(-19, -3, 5, 1, T[4])
	# Caixa de comando com o mostrador.
	box(10, -22, 8, 12, T[2])
	box(10, -22, 8, 2, T[4])
	box(17, -20, 1, 10, T[0])
	oval(14, -16, 2, 2, E[3] if hot else INK)
	dot(14, -16, R[2] if hot else T[2])
	box(12, -12, 2, 1, Color("7dff9a") if hot else R[1])
	box(12, -10, 1, 9, INK)
	box(13, -10, 1, 9, N[2])
	bushing(-6, -36, 4, hot)
	bushing(6, -36, 4, hot)
	if hot: # faísca entre os bornes, em dois desenhos
		var pts: Array[Vector2i] = [Vector2i(-4, -50), Vector2i(-2, -53), Vector2i(0, -50), Vector2i(2, -52), Vector2i(4, -50)]
		if live == 2:
			pts = [Vector2i(-4, -50), Vector2i(-2, -48), Vector2i(1, -52), Vector2i(2, -49), Vector2i(4, -50)]
		for i in 4:
			line(pts[i].x, pts[i].y, pts[i + 1].x, pts[i + 1].y, E[3])
	rust(-11, -32, 22, 12, 6)
	rust(-14, -6, 28, 6, 8)
	outline()
	# Bornes com o contorno quente quando ligados.
	if hot:
		for s: int in [-6, 6]:
			for p: Vector2i in [Vector2i(-2, -50), Vector2i(2, -50), Vector2i(-2, -51), Vector2i(2, -51), Vector2i(0, -52), Vector2i(-1, -52), Vector2i(1, -52)]:
				raw(s + p.x, p.y, E[1])


## Base no chão, vista de cima: bloco de concreto oitavado, chapa redonda aparafusada, tinta de perigo gasta e rachaduras.
func pad() -> void:
	var c0 := Vector2i(0, -18) # centro da célula em relação ao pé
	for y in range(-40, 40):
		for x in range(-46, 47):
			var ax := absf(x)
			var ay := absf(y)
			var oct := maxf(maxf(ax, ay), (ax + ay) * 0.72)
			var chip := -2.6 * maxf(0.0, sin(x * 0.23 + y * 0.31 + 0.6) - 0.55) + 0.5 * sin(x * 1.9 + y * 2.3)
			var d := sqrt(float(x * x + y * y))
			var c := Color.TRANSPARENT
			if oct < 27.0 + chip:
				var tone := 2 + (1 if sin(x * 0.31 + 2.0) + sin(y * 0.27 + x * 0.08) > 0.35 else 0)
				c = N[tone]
				if oct > 25.6 + chip:
					c = N[4] if (x + y) < 0 else N[0]
				elif oct > 20.0 and oct < 24.5 and posmod(x + y, 10) < 5 and sin(x * 0.5 + 1.0) * sin(y * 0.4) > -0.55 and sin(x * 2.9) * sin(y * 2.3 + x) > -0.7:
					c = E[1].darkened(0.28) if posmod(x * 7 + y * 3, 11) > 2 else E[0]
				if absf(x * 0.8 + y - 9.0 + 2.0 * sin(x * 0.7)) < 0.8 and x > 4 or absf(y - x * 0.5 + 8.0 + 2.0 * sin(x * 0.6)) < 0.7 and x < -9:
					c = N[0]
			if d < 17.5:
				c = T[2] if sin(x * 0.5) + sin(y * 0.6 + x * 0.2) < 0.5 else T[1]
				if d > 16.2:
					c = T[4] if x + y < 0 else INK
			if c.a > 0.0:
				raw(x + c0.x, y + c0.y, c)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		var bx := int(round(cos(a) * 14.5))
		var by := int(round(sin(a) * 14.5)) + c0.y
		box(bx - 1, by - 1, 3, 3, T[0])
		box(bx - 1, by - 1, 2, 2, T[5] if k != 1 else R[3])
		for j in rng.randi_range(5, 12): # a ferrugem de cada parafuso escorre para o concreto
			if at(bx, by + 2 + j).a > 0.0:
				raw(bx, by + 2 + j, R[2] if j < 5 else R[1])


## 0 fechada (a mesma para as duas), 1 olhos do Voltorb, 2 e 3 pavio aceso, 4 só a sombra.
func ball(k: int) -> void:
	var white := [Color("8e97a3"), Color("c8cfd6"), Color("f4f3ea"), Color("ffffff")]
	var red := [Color("6d1620"), Color("a9242a"), Color("dc4038"), Color("ff8a6a")]
	if k == 4:
		for x in range(-7, 9):
			raw(x, 7, Color(INK, 0.6))
			if x > -6 and x < 7:
				raw(x, 8, Color(INK, 0.6))
			if x > -4 and (x & 1) == 0:
				raw(x, 9, Color(INK, 0.6))
		return
	var flash := k == 3
	for y in range(-7, 8):
		for x in range(-7, 8):
			var d := x * x + y * y
			if d > 52:
				continue
			if d > 38:
				raw(x, y, INK)
				continue
			var lum := 2
			if (x + 2) * (x + 2) + (y + 3) * (y + 3) > 34:
				lum = 1
			if (x + 3) * (x + 3) + (y + 3) * (y + 3) > 62:
				lum = 0
			var c := (red if y < 0 else white)[lum] as Color
			if flash:
				c = E[3] if y < 0 else E[2]
			raw(x, y, c)
	if k == 0:
		box(-6, 0, 13, 1, INK)
		oval(0, 0, 2, 2, INK)
		box(-1, -1, 3, 3, white[2])
		dot(1, 1, white[0])
	else:
		# Sem a fita nem o botão: Voltorb. Olhos bravos, na metade de cima.
		for s: int in [-1, 1]:
			box(s * 3 - 1, -3, 3, 3, INK if flash else white[3])
			dot(s * 2 - (0 if s > 0 else 0), -2, white[3] if flash else INK)
			dot(s * 2, -1, white[3] if flash else INK)
			line(s * 5, -5, s * 1, -3, INK)
	if not flash:
		box(-4, -5, 2, 1, red[3])
		dot(-5, -4, red[3])
	if k >= 2: # pavio torto e a brasa em cruz, que troca de forma a cada quadro
		for p: Vector2i in [Vector2i(0, -8), Vector2i(1, -8), Vector2i(1, -9), Vector2i(2, -9)]:
			raw(p.x, p.y, N[4] if p.x < 2 else INK)
		var arm := 2 if k == 2 else 1
		for i in range(-arm, arm + 1):
			raw(3 + i, -10, E[2])
			if -10 + i >= -12:
				raw(3, -10 + i, E[2])
		if k == 3:
			for p: Vector2i in [Vector2i(1, -12), Vector2i(5, -12), Vector2i(5, -8), Vector2i(6, -10), Vector2i(0, -10)]:
				raw(p.x, p.y, R[4])
		raw(3, -10, E[3])


## Placa retangular com a quina clara em cima e à esquerda e escura à direita e embaixo.
func slab(x: int, y: int, w: int, h: int, pal: Array[Color], k: int) -> void:
	box(x, y, w, h, pal[k])
	box(x, y, w, 1, pal[mini(k + 2, 5)])
	box(x, y, 1, h, pal[mini(k + 1, 5)])
	box(x + w - 1, y + 1, 1, h - 1, pal[maxi(k - 2, 0)])
	box(x, y + h - 1, w, 1, pal[maxi(k - 1, 0)])


func ring(x: int, y: int, r: int, c: Color, lit: Color) -> void:
	for k in 40:
		var a := TAU * k / 40.0
		dot(x + int(round(cos(a) * r)), y + int(round(sin(a) * r)), lit if a > PI and a < PI * 1.7 else c)


## Volante de registro, vermelho.
func valve(x: int, y: int, r: int) -> void:
	oval(x, y, r + 1, r + 1, INK)
	ring(x, y, r, Color("a32a22"), Color("e8604a"))
	line(x - r + 1, y, x + r - 1, y, Color("7a1f1a"))
	line(x, y - r + 1, x, y + r - 1, Color("a32a22"))
	dot(x, y, N[4])


## Tinta descascada: some em placas e deixa o metal e a ferrugem.
func peel(x: int, y: int, w: int, h: int, n: int) -> void:
	for k in n:
		var px := rng.randi_range(x, x + w - 1)
		var py := rng.randi_range(y, y + h - 1)
		for j in rng.randi_range(1, 3):
			for i in rng.randi_range(2, 5):
				if at(px + i, py + j).a > 0.99:
					dot(px + i, py + j, T[2] if j > 0 else R[2])


func boiler() -> void:
	plinth(-35, 35, -3, 4)
	# Chaminé atrás, alvenaria e a frente redonda de ferro.
	drum(24, 6, -57, -36, I, 2)
	drum(24, 8, -44, -42, I, 2)
	oval(24, -57, 6, 1, INK)
	box(-33, -37, 66, 35, R[1])
	for y in range(-37, -2):
		var row := (y + 37) / 4
		for x in range(-33, 33):
			var q := posmod(x + row * 4, 9)
			var c := R[1] if posmod(x / 9 + row * 3, 5) > 1 else Color("6b3524")
			if (y + 37) % 4 == 3 or q == 0:
				c = R[0]
			elif (y + 37) % 4 == 0:
				c = R[2]
			dot(x, y, c.darkened(0.3) if x > 18 else c)
	slab(-35, -41, 70, 5, I, 3)
	oval(-3, -26, 20, 19, I[1])
	oval(-4, -27, 19, 18, I[3])
	oval(-3, -26, 17, 16, I[2])
	for k in 14:
		var a := TAU * k / 14.0
		dot(-3 + int(cos(a) * 18.0), -26 + int(sin(a) * 17.0), I[5])
	# Fornalhas: a grade acende com o setor.
	for x: int in [-14, 1]:
		slab(x, -21, 12, 13, I, 1)
		box(x + 2, -18, 8, 7, INK)
		for i in 4:
			for j in 5:
				raw(x + 2 + i * 2, -17 + j, Color(Color("ff8a2a") if j > 1 else E[2], LAMP))
	for x: int in [-10, 3]:
		oval(x, -33, 4, 4, INK)
		oval(x, -33, 3, 3, P[5])
		line(x, -33, x + (2 if x < 0 else -2), -35, R[2])
	# Fuligem que sobe das portas e cano de cobre do lado.
	for k in 40:
		var x := rng.randi_range(-18, 12)
		var y := rng.randi_range(-28, -22)
		if (x + y) % 2 == 0:
			dot(x, y, I[0])
	box(29, -34, 4, 32, C[1])
	box(29, -34, 2, 32, C[3])
	for y: int in [-30, -16, -6]:
		box(28, y, 6, 3, C[2])
	rust(-33, -40, 60, 14, 12)
	debris(40, 10)
	outline()


func coal() -> void:
	stain(0, 4, 40, 10, Color(0.03, 0.03, 0.035, 0.62))
	# Monte facetado: pedras de cima para baixo, as de baixo por cima.
	for k in 150:
		var u := float(k) / 150.0
		var y := int(lerpf(-24, 6, u))
		var half := int(lerpf(5, 33, sqrt(u)))
		var x := rng.randi_range(-half, half) - 3
		var r := rng.randi_range(2, 4)
		polygon(x, y, PackedVector2Array([Vector2(-r, 0), Vector2(-r + 1, -r), Vector2(r - 1, -r), Vector2(r, 0), Vector2(0, r)]), I[0])
		polygon(x, y, PackedVector2Array([Vector2(-r + 1, -r + 1), Vector2(r - 1, -r + 1), Vector2(0, 0)]), I[2] if x < 4 else I[1])
		if rng.randf() < 0.4:
			dot(x - 1, y - r + 1, I[5] if x < 0 else I[4])
	# Pá fincada.
	line(16, -34, 22, -10, C[1])
	line(15, -34, 21, -10, C[3])
	box(13, -36, 6, 2, C[2])
	polygon(22, -9, PackedVector2Array([Vector2(-3, 0), Vector2(4, -2), Vector2(5, 6), Vector2(1, 9), Vector2(-2, 7)]), T[3])
	line(20, -8, 21, -2, T[5])
	for k in 16:
		var x := rng.randi_range(-42, 42)
		var y := rng.randi_range(6, 13)
		box(x, y, 2, 2, I[0])
		dot(x, y, I[3])
	outline()


func manifold() -> void:
	plinth(-37, 37, -2, 3)
	# Quatro descidas, o coletor deitado e os registros.
	for k in 4:
		var x := -28 + k * 18
		drum(x, 4, -40, -4, C if k % 2 == 0 else I, 1)
		for y: int in [-30, -7]:
			drum(x, 6, y, y + 2, I, 1)
	pipe(-37, 37, -50, 13, I)
	for x: int in [-37, -20, -2, 16, 34]:
		pipe(x, x + 3, -52, 17, I)
		box(x + 4, -49, 1, 11, I[0])
	pipe(-10, 28, -19, 6, C)
	valve(-28, -19, 5)
	valve(8, -26, 4)
	valve(26, -20, 5)
	oval(-10, -43, 4, 4, INK)
	oval(-10, -43, 3, 3, P[5])
	line(-10, -43, -9, -45, R[2])
	lamp(20, -45, 3, 2, Color("ff8a2a"))
	rust(-36, -48, 72, 26, 26)
	debris(38, 8)
	outline()


func tower() -> void:
	stain(3, 4, 27, 8, Color(0.02, 0.04, 0.04, 0.4))
	var stone: Array[Color] = [N[0], N[1], N[2], N[3], N[4], N[4]]
	for x: int in [-20, 13]: # duas sapatas
		slab(x, -3, 9, 8, stone, 3)
	# Pernas, travessas em X e os dois braços.
	for j in 4:
		var y0 := -2 - j * 13
		var y1 := y0 - 13
		var a := int(lerpf(16, 5, j / 4.0))
		var b := int(lerpf(16, 5, (j + 1) / 4.0))
		line(-a, y0, b, y1, T[1])
		line(a, y0, -b, y1, T[2])
		box(-b, y1, b * 2 + 1, 2, T[3])
		box(-b, y1, b * 2 + 1, 1, T[4])
		for w in 3:
			line(-a + w, y0, -b + w, y1, T[5] if w == 0 else T[3])
			line(a - w, y0, b - w, y1, T[1] if w == 0 else T[2])
	for arm: Vector2i in [Vector2i(-52, 26), Vector2i(-37, 20)]:
		box(-arm.y, arm.x, arm.y * 2 + 1, 3, T[2])
		box(-arm.y, arm.x, arm.y * 2 + 1, 1, T[5])
		for s: int in [-1, 1]:
			var x := s * (arm.y - 2)
			for k in 3:
				box(x - 3, arm.x + 3 + k * 3, 7, 2, K[2])
				box(x - 3, arm.x + 3 + k * 3, 3, 1, K[4])
			box(x - 1, arm.x + 12, 3, 2, T[4])
	# Um cabo partido pende do braço.
	for j in 20:
		dot(-26 + int(round(sin(j * 0.4) * 1.5)), -38 + j, INK if j % 4 == 3 else N[2])
	lamp(-1, -57, 3, 2, Color("ff5a3c"))
	rust(-14, -30, 28, 26, 14)
	debris(22, 7)
	outline()


func battery() -> void:
	stain(-4, 9, 34, 7, Color(0.16, 0.26, 0.10, 0.6)) # ácido derramado
	for k in 9:
		raw(rng.randi_range(-30, 22), rng.randi_range(6, 12), Color(Color("a8c860"), 0.7))
	# Estante de ferro com dois andares de vidros.
	box(-34, -40, 68, 42, INK)
	for shelf: int in [-22, -1]:
		for k in 7:
			var x := -31 + k * 9
			var broken := shelf == -1 and k == 4
			var h := 6 if broken else 14
			box(x, shelf - h, 8, h, Color("2c4a40"))
			box(x + 1, shelf - h + (0 if broken else 5), 6, h - (0 if broken else 5), Color("6f9a5a") if k % 3 != 1 else Color("50754e"))
			box(x + 1, shelf - h, 1, h, Color("cfe6c0"))
			box(x + 3, shelf - h + 5, 1, maxi(0, h - 6), I[1])
			box(x + 5, shelf - h + 5, 1, maxi(0, h - 6), I[1])
			if not broken:
				box(x, shelf - h - 1, 8, 2, I[1])
				box(x + 1, shelf - h - 3, 2, 2, R[3])
				box(x + 5, shelf - h - 3, 2, 2, T[4])
				if k < 6 and k != 3:
					box(x + 6, shelf - h - 3, 6, 1, C[3])
		slab(-35, shelf, 70, 4, P, 2)
	for x: int in [-36, 0, 33]:
		box(x, -42, 3, 46, P[2])
		box(x, -42, 1, 46, P[4])
		box(x + 2, -42, 1, 46, P[0])
	slab(-37, -44, 74, 3, P, 3)
	lamp(26, -50, 3, 3, Color("7dff9a"))
	box(25, -46, 5, 2, P[2])
	rust(-36, -43, 72, 12, 10)
	debris(36, 9)
	outline()


func switchgear() -> void:
	plinth(-37, 37, -2, 3)
	slab(-37, -46, 74, 44, I, 1)
	# Quadros de mármore com chaves de faca; o terceiro está quebrado e mostra a barra de cobre.
	for k in 4:
		var x := -35 + k * 18
		box(x, -44, 16, 40, INK)
		if k == 2:
			for y in range(-42, -6, 6):
				box(x + 1, y, 14, 2, C[2])
				box(x + 1, y, 14, 1, C[4])
			polygon(x, -4, PackedVector2Array([Vector2(0, 0), Vector2(0, -15), Vector2(5, -11), Vector2(8, -16), Vector2(12, -7), Vector2(16, -9), Vector2(16, 0)]), P[4])
			continue
		slab(x, -44, 16, 40, P, 4)
		for j in 14: # veio do mármore
			dot(x + 2 + (j * 5 + k) % 12, -42 + j * 2 + (j % 3), P[3])
		for c in 2:
			var cx := x + 4 + c * 7
			box(cx - 1, -36, 3, 3, C[1])
			box(cx - 1, -25, 3, 3, C[1])
			var open := (k + c) % 2 == 0
			if open:
				line(cx, -24, cx + 4, -33, C[3])
				line(cx + 1, -24, cx + 5, -33, C[4])
			else:
				box(cx, -35, 1, 11, C[4])
				box(cx + 1, -35, 1, 11, C[2])
			box(cx + (4 if open else 0) - 1, -39 if not open else -36, 3, 3, I[0])
		oval(x + 7, -14, 4, 4, INK)
		oval(x + 7, -14, 3, 3, P[5])
		line(x + 7, -14, x + 9, -16, R[2])
		lamp(x + 3, -8, 2, 2, [E[2], Color("7dff9a"), E[2], Color("ff5a3c")][k])
	slab(-39, -50, 78, 5, P, 3)
	bushing(-28, -48, 2)
	bushing(28, -48, 2)
	rust(-37, -49, 74, 16, 9)
	debris(38, 9)
	outline()


func pump() -> void:
	plinth(-36, 36, -4, 4)
	# Motor com aletas, eixo, caracol e a subida com flange.
	pipe(-34, -8, -29, 22, B)
	for x in range(-31, -10, 3):
		box(x, -28, 1, 20, B[0])
		box(x + 1, -28, 1, 20, B[4])
	pipe(-36, -33, -25, 14, I)
	box(-28, -8, 6, 4, B[1])
	box(-16, -8, 6, 4, B[1])
	pipe(-7, 2, -21, 6, I)
	oval(16, -21, 18, 17, B[1])
	oval(15, -22, 17, 16, B[3])
	oval(16, -21, 13, 12, B[2])
	ring(15, -21, 13, B[1], B[5])
	oval(15, -21, 7, 7, B[1])
	oval(14, -22, 6, 6, B[4])
	oval(15, -21, 4, 4, INK)
	for k in 6:
		var a := TAU * k / 6.0
		dot(15 + int(cos(a) * 10.0), -21 + int(sin(a) * 9.5), B[5])
	drum(27, 6, -50, -26, B, 2)
	drum(27, 8, -53, -50, B, 2)
	drum(27, 8, -38, -36, B, 2)
	oval(27, -53, 6, 2, INK)
	valve(27, -44, 4)
	lamp(-22, -34, 3, 2, Color("7dff9a"))
	box(-24, -31, 7, 2, B[2])
	peel(-34, -28, 26, 20, 7)
	peel(4, -34, 26, 26, 9)
	rust(-34, -28, 66, 20, 16)
	debris(38, 8)
	outline()


func tank() -> void:
	stain(4, 4, 27, 10, Color(0.03, 0.10, 0.12, 0.62)) # água que mina do pé
	for k in 8:
		raw(rng.randi_range(-16, 24), rng.randi_range(7, 12), Color(B[4], 0.6))
	drum(0, 21, -47, -3, B, 5)
	oval(0, -47, 21, 6, B[2])
	oval(-1, -48, 20, 5, B[4])
	oval(1, -48, 15, 3, B[3])
	drum(4, 4, -53, -48, I, 1)
	oval(4, -53, 4, 1, I[4])
	for y: int in [-36, -20, -6]: # cintas rebitadas
		drum(0, 22, y, y + 1, I, 5)
		for x in range(-20, 21, 5):
			dot(x, y + int(round(sqrt(1.0 - pow(x / 22.5, 2.0)) * 5.0)), I[5])
	# Escada de marinheiro e o visor de nível.
	box(-13, -44, 1, 44, I[5])
	box(-6, -43, 1, 44, I[3])
	for y in range(-41, 0, 4):
		box(-12, y, 6, 1, I[4])
		box(-12, y + 1, 6, 1, B[0])
	box(9, -35, 5, 26, INK)
	box(10, -34, 3, 24, V[0])
	box(10, -22, 3, 12, Color("3fa0a8"))
	box(10, -34, 1, 24, B[5])
	lamp(8, -41, 3, 2, Color("7dff9a"))
	peel(-20, -38, 40, 34, 14)
	rust(-20, -36, 40, 26, 18)
	for x in range(-21, 22): # musgo que sobe do chão
		var foot := int(round(sqrt(maxf(0.0, 1.0 - pow(x / 21.5, 2.0))) * 5.0)) - 3
		for j in rng.randi_range(0, 6):
			dot(x, foot - j, V[1 + (x + j) % 2] if j > 0 else V[0])
	debris(26, 6)
	outline()


func coils() -> void:
	plinth(-34, 34, -2, 3)
	slab(-33, -48, 66, 46, I, 1)
	box(-29, -40, 58, 34, INK)
	# Serpentina de cobre com azinhavre.
	for k in 6:
		var y := -39 + k * 6
		pipe(-26, 26, y, 3, C)
		for x in range(-26, 27):
			if sin(x * 0.4 + k * 2.1) > 0.35:
				dot(x, y, V[3])
				dot(x, y + 1, V[2])
				dot(x, y + 2, V[1])
		var side := 26 if k % 2 == 0 else -28
		if k < 5:
			box(side, y, 3, 9, C[2] if k % 2 == 0 else V[2])
			box(side, y, 1, 9, C[4] if k % 2 == 0 else V[3])
	for x: int in [-12, 10]: # montantes
		box(x, -41, 3, 36, I[3])
		box(x, -41, 1, 36, I[5])
	slab(-35, -52, 70, 6, B, 3)
	oval(0, -54, 12, 2, B[1])
	oval(0, -55, 12, 2, B[4])
	oval(0, -55, 9, 1, INK)
	lamp(26, -50, 3, 2, Color("7dff9a"))
	peel(-34, -51, 60, 4, 5)
	rust(-33, -46, 66, 12, 10)
	for k in 6:
		var x := rng.randi_range(-28, 26)
		raw(x, 7, Color(B[4], 0.7))
		raw(x + 1, 7, Color(B[4], 0.7))
	debris(34, 6)
	outline()


func keg(x: int, y: int, pal: Array[Color]) -> void:
	var groove: Array[Color] = [INK, INK, pal[0], pal[1], pal[1], pal[2]]
	drum(x, 9, y - 22, y - 3, pal, 3)
	oval(x, y - 22, 9, 3, pal[1])
	oval(x - 1, y - 23, 8, 2, pal[4])
	oval(x, y - 22, 6, 1, pal[2])
	dot(x + 3, y - 22, INK)
	for yy: int in [y - 15, y - 8]:
		drum(x, 10, yy, yy, pal, 3)
		drum(x, 9, yy + 1, yy + 1, groove, 3)


func barrels() -> void:
	stain(6, 5, 38, 9, Color(0.02, 0.03, 0.04, 0.55))
	var red: Array[Color] = [Color("2a100e"), Color("4d1b17"), Color("752a20"), Color("9c4230"), Color("c26a48"), Color("e0a27a")]
	keg(-6, -7, B)
	keg(-24, 0, red)
	keg(-1, 3, T)
	# O tombado, com a boca para a frente e o que vazou.
	pipe(12, 33, -16, 18, red)
	box(18, -16, 1, 18, red[1])
	box(26, -16, 1, 18, red[1])
	oval(34, -7, 5, 9, red[1])
	oval(34, -8, 4, 8, red[3])
	oval(35, -7, 2, 5, INK)
	stain(36, 9, 11, 5, Color(0.035, 0.05, 0.065, 0.76))
	for i in 5:
		raw(32 + i, 7, Color(T[4], 0.7))
	polygon(-24, -10, PackedVector2Array([Vector2(-3, 4), Vector2(0, -2), Vector2(4, 4)]), E[1])
	dot(-24, -9, INK)
	dot(-24, -8, INK)
	rust(-33, -22, 40, 18, 14)
	rust(12, -15, 20, 12, 6)
	debris(38, 7)
	outline()


func crate(x: int, y: int, w: int, h: int) -> void:
	box(x, y - h, w, h, C[0])
	for i in range(0, w, 5): # tábuas
		box(x + i, y - h, 4, h, C[1] if (i / 5) % 2 == 0 else Color("7f4522"))
		box(x + i, y - h, 1, h, C[2])
	box(x, y - h - 4, w, 4, C[2])
	box(x, y - h - 4, w, 1, C[3])
	for yy: int in [y - h, y - 4]:
		box(x, yy, w, 3, Color("8f5228"))
		box(x, yy, w, 1, C[3])
		dot(x + 2, yy + 1, INK)
		dot(x + w - 3, yy + 1, INK)
	line(x + 2, y - 5, x + w - 3, y - h + 3, Color("8f5228"))
	line(x + 3, y - 5, x + w - 2, y - h + 3, C[0])


func crates() -> void:
	stain(4, 4, 37, 8, Color(0.02, 0.04, 0.04, 0.5))
	crate(-33, 0, 30, 20)
	crate(0, 2, 26, 17)
	crate(-20, -24, 25, 16)
	# Lona que cobre a caixa da direita.
	polygon(0, 0, PackedVector2Array([Vector2(8, -22), Vector2(30, -22), Vector2(33, -6), Vector2(29, -3), Vector2(26, -8), Vector2(22, -2), Vector2(17, -8), Vector2(12, -5)]), V[1])
	polygon(0, 0, PackedVector2Array([Vector2(8, -22), Vector2(30, -22), Vector2(28, -17), Vector2(11, -17)]), V[2])
	line(15, -16, 13, -7, V[0])
	line(23, -16, 25, -8, V[0])
	line(11, -18, 28, -18, V[3])
	for p: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 2), Vector2i(0, 3), Vector2i(1, 3), Vector2i(0, 4), Vector2i(-1, 5)]: # raio carimbado
		box(-19 + p.x, -14 + p.y, 2, 1, E[1])
	debris(36, 8)
	outline()


func tubes() -> void:
	stain(4, 4, 40, 7, Color(0.02, 0.04, 0.04, 0.5))
	for row in 3:
		var y := -9 - row * 9
		var x0 := -38 + row * 4
		var x1 := 30 - row * 3
		var pal: Array[Color] = I if row == 1 else T
		pipe(x0, x1, y, 11, pal)
		box(x0 + 9, y + 1, 2, 10, pal[1])
		box(x0 + 11, y + 1, 1, 10, pal[4])
		oval(x1 + 2, y + 5, 4, 5, pal[4])
		oval(x1 + 3, y + 5, 3, 4, INK)
		dot(x1 + 1, y + 2, pal[5])
	for x: int in [-26, 14]: # cintas e calços
		box(x, -28, 2, 30, R[2])
		box(x, -28, 1, 30, R[3])
		box(x - 4, 0, 11, 4, C[1])
		box(x - 4, 0, 11, 1, C[3])
	rust(-36, -26, 66, 22, 26)
	debris(38, 7)
	outline()


func forklift() -> void:
	stain(2, 4, 36, 8, Color(0.02, 0.04, 0.04, 0.5))
	stain(-14, 8, 12, 4, Color(0.03, 0.05, 0.07, 0.74))
	var y: Array[Color] = [Color("3a2408"), Color("6b4510"), Color("9c6a18"), Color("c9921f"), Color("e8bd45"), Color("fbe59a")]
	# Torre e garfos à esquerda, contrapeso à direita, gaiola em cima.
	box(-26, -52, 3, 54, I[2])
	box(-26, -52, 1, 54, I[5])
	box(-20, -52, 3, 54, I[1])
	box(-26, -52, 9, 2, I[4])
	box(-26, -30, 9, 2, I[3])
	box(-43, 0, 20, 3, I[3])
	box(-43, 0, 20, 1, I[5])
	slab(-16, -20, 44, 17, y, 3)
	polygon(12, -20, PackedVector2Array([Vector2(0, 0), Vector2(2, -9), Vector2(14, -8), Vector2(18, 0)]), y[3])
	line(14, -29, 26, -28, y[5])
	box(24, -19, 4, 15, y[1])
	for i in 5: # listras de perigo no contrapeso
		line(15 + i * 3, -6, 18 + i * 3, -11, INK)
	box(-14, -46, 2, 27, I[3])
	box(8, -46, 2, 19, I[2])
	slab(-16, -49, 28, 4, y, 3)
	box(-6, -26, 10, 6, I[1])
	box(2, -33, 3, 12, I[1])
	line(-10, -21, -7, -30, I[4])
	oval(-7, -31, 3, 1, I[0])
	for x: int in [-8, 19]:
		oval(x, -2, 7, 7, INK)
		oval(x, -2, 6, 6, I[1])
		oval(x, -2, 3, 3, y[2])
		dot(x - 1, -3, y[5])
	rust(-16, -19, 42, 12, 16)
	rust(-15, -48, 26, 4, 3)
	debris(36, 6)
	outline()


func column() -> void:
	plinth(-13, 13, -6, 4)
	slab(-10, -10, 20, 5, I, 2)
	# Viga I em pé, quebrada no alto, com uma escora torta.
	box(-7, -56, 4, 47, T[4])
	box(-7, -56, 1, 47, T[5])
	box(-3, -54, 6, 45, T[1])
	box(3, -57, 4, 48, T[3])
	box(6, -57, 1, 48, T[1])
	for y in range(-50, -12, 8):
		dot(-5, y, T[1])
		dot(4, y, T[5])
		box(-2, y, 4, 1, T[0])
	for x: int in [-9, 6]:
		box(x, -9, 2, 2, T[5])
	line(3, -44, 16, -54, R[2])
	line(3, -43, 16, -53, R[1])
	line(3, -42, 17, -52, R[3])
	for k in 5: # faixa de perigo pintada
		line(-7, -20 + k, 6, -26 + k, E[1] if k % 5 < 3 else E[0])
	# Quadro de luz com o fio.
	slab(-6, -36, 10, 8, P, 3)
	lamp(-3, -33, 3, 2, E[2])
	rust(-7, -54, 14, 40, 14)
	debris(16, 6)
	outline()


## Peças de chão: sem volume, só a sombra de 1 px e a quina clara.
func flat(x: int, y: int, w: int, h: int, c: Color, lit: Color) -> void:
	for j in h:
		for i in w:
			raw(x + i, y + j, c)
	for i in w:
		raw(x + i, y, lit)
		raw(x + i + 1, y + h, Color(INK, 0.7))


func tools_low() -> void:
	stain(0, -4, 26, 10, Color(0.03, 0.05, 0.06, 0.35))
	flat(-22, -9, 20, 9, Color("8f2b22"), Color("d0604a")) # caixa de ferramentas aberta
	flat(-20, -7, 16, 5, INK, I[2])
	flat(-18, -5, 9, 1, T[5], T[5])
	flat(-8, -6, 3, 3, C[3], C[4])
	for i in 13: # chave inglesa
		raw(4 + i, -8 + i / 2, T[4])
		raw(4 + i, -7 + i / 2, T[2])
	for p: Vector2i in [Vector2i(2, -10), Vector2i(3, -10), Vector2i(1, -9), Vector2i(1, -8), Vector2i(4, -9), Vector2i(17, -1), Vector2i(18, -2), Vector2i(18, 0)]:
		raw(p.x, p.y, T[5])
	flat(6, 4, 7, 4, Color("b98b3a"), Color("e8c07a")) # luva
	flat(12, 3, 3, 2, Color("b98b3a"), Color("e8c07a"))
	for p: Vector2i in [Vector2i(-10, 5), Vector2i(-3, 7), Vector2i(24, -5), Vector2i(21, 6)]:
		flat(p.x, p.y, 2, 2, T[2], T[5])


func glass_low() -> void:
	for k in 26:
		var x := rng.randi_range(-30, 30)
		var y := rng.randi_range(-10, 9)
		var w := rng.randi_range(1, 4)
		for i in w:
			raw(x + i, y - i / 2, Color("b7d8c8") if i == 0 else Color("5d8a7c"))
			raw(x + i, y - i / 2 + 1, Color(INK, 0.6))
	for k in 5: # folhas de registro
		var x := -26 + k * 11
		var y := rng.randi_range(-9, 4)
		for j in 8:
			for i in 7:
				raw(x + i + j / 3, y + j, P[4] if j % 2 == 0 or i == 0 or i == 6 else P[2])
			raw(x + 7 + j / 3, y + j, Color(INK, 0.6))
		if k == 3:
			for i in 4:
				raw(x + 1 + i, y + 5, R[2])


func plates_low() -> void:
	polygon(-14, 0, PackedVector2Array([Vector2(-14, -6), Vector2(12, -11), Vector2(17, 2), Vector2(-9, 8)]), Color(INK))
	polygon(-15, -1, PackedVector2Array([Vector2(-14, -6), Vector2(12, -11), Vector2(16, 1), Vector2(-9, 7)]), T[3])
	line(-29, -7, -3, -12, T[5])
	line(-29, -7, -24, 6, T[4])
	for k in 10:
		var x := rng.randi_range(-26, -4)
		dot(x, -3 + rng.randi_range(-3, 5), R[2])
		dot(x + 1, -2, R[1])
	for i in 34: # corrente
		var x := 6 + i
		var y := int(round(sin(i * 0.28) * 4.0)) + 2
		raw(x, y, T[4] if i % 4 < 2 else T[1])
		raw(x, y + 1, T[2] if i % 4 < 2 else INK)
	flat(18, -10, 9, 4, R[2], R[3])


func hose_low() -> void:
	stain(4, 0, 32, 10, Color(0.10, 0.20, 0.23, 0.62)) # poça rasa: as chapas aparecem por baixo
	for k in 12:
		var x := rng.randi_range(-20, 26)
		var y := rng.randi_range(-6, 6)
		for i in rng.randi_range(3, 7):
			raw(x + i, y, Color(B[4], 0.75))
	for i in 70: # mangueira
		var x := -34 + i
		var y := int(round(sin(i * 0.11 + 0.4) * 5.0 + sin(i * 0.27) * 2.4 + i * 0.05))
		raw(x, y, Color("a5512e"))
		raw(x, y + 1, Color("6b2f1d"))
		raw(x, y + 2, Color(INK, 0.7))
	flat(34, 0, 6, 4, C[2], C[4])
