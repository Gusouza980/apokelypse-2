extends "res://tools/paint_safari.gd"

## Atlas do jardim da Erika, Ginásio de Celadon (plano 2026-12-28-celadon-visual).
## assets/maps/celadon.png, na mesma grade da Zona Safari (os pincéis de tronco, copa e contorno são os de lá): linhas 0 a 3,
## peças de 96 × 80 px de arte com o pé em (48, 58), na ordem de CeladonLayout.Piece; de y = 320 a 383, plantas baixas de 32 × 32
## com o pé em (16, 31), na ordem das constantes de CeladonLayout; a partir de y = 384, mais linhas de peças de 96 × 80.
## O que tem alfa < 0,78 é chão (sombra, musgo, pétala) e não encobre ninguém.
## Gerar com godot --headless --script tools/paint_celadon.gd e reimportar.
const COOL := Color(0.05, 0.09, 0.13)
const NIGHT := Color("14201c")
const SAKURA: Array[Color] = [Color("5e2946"), Color("944a6c"), Color("c56d8c"), Color("e697ae"), Color("f8bccb"), Color("ffdce2"), Color("fff7f3")]
const SNOWY: Array[Color] = [Color("56384f"), Color("806079"), Color("ab8ca0"), Color("cfb5c1"), Color("e7d5da"), Color("f6ebea"), Color("ffffff")]
const MOMIJI: Array[Color] = [Color("35101c"), Color("561725"), Color("7c222d"), Color("a13236"), Color("bf4a42"), Color("d76a52"), Color("eb9670")]
const GREENLEAF: Array[Color] = [Color("17301f"), Color("234a28"), Color("346531"), Color("4e843b"), Color("73a54a"), Color("a0c563"), Color("d2e393")]
const PINE: Array[Color] = [Color("0d211f"), Color("15342a"), Color("1f4a34"), Color("2e633d"), Color("478049"), Color("6da05a"), Color("a3c57c")]
const WISTERIA: Array[Color] = [Color("2f2352"), Color("4a3780"), Color("6b54a9"), Color("9079cb"), Color("b7a3e4"), Color("ddd0f7")]
const MOSS: Array[Color] = [Color("22371f"), Color("2f4b27"), Color("43642f"), Color("5d803a"), Color("80a04a"), Color("adc268")]
const CANE: Array[Color] = [Color("23391f"), Color("3d5c27"), Color("618531"), Color("8dac45"), Color("bccd69"), Color("e6eba4")]
const ROCK: Array[Color] = [Color("2b2f33"), Color("454a4d"), Color("666a68"), Color("8b8c84"), Color("b2b0a3"), Color("d8d4c3")]
const DARKBARK: Array[Color] = [Color("1c1417"), Color("33242a"), Color("4e383a"), Color("6d504a"), Color("92705f"), Color("b99a80")]
const RED: Array[Color] = [Color("3f1218"), Color("6d1b20"), Color("9c2a29"), Color("c03f35"), Color("d96350"), Color("efa184")]
const HINOKI: Array[Color] = [Color("2e211b"), Color("503a2b"), Color("755740"), Color("9c7a58"), Color("c2a077"), Color("e4cba1")]
const BLUES: Array[Color] = [Color("22325e"), Color("34509a"), Color("5478c6"), Color("83a5e2"), Color("bdd3f6")]
const MAGENTA: Array[Color] = [Color("6b1440"), Color("a81e5b"), Color("dd3d7d"), Color("fa78a4"), Color("ffc4d5")]
const GLOW: Array[Color] = [Color("f08a35"), Color("ffc864"), Color("fff0b8")]


func _initialize() -> void:
	atlas = Image.create(W * 4, 384 + H * 3, false, Image.FORMAT_RGBA8)
	var first: Array[Callable] = [sakura, sakura_twin, sakura_white, maple, maple_green, niwaki, weeping, bamboo.bind(0),
		bamboo.bind(1), torii, pergola, glasshouse, rocks, basin, topiary, bamboo_fence]
	clip = Rect2i(-48, -58, W, H)
	for i in first.size():
		rng.seed = 8100 + i
		origin = Vector2i((i % 4) * W + 48, (i / 4) * H + 58)
		first[i].call()
	clip = Rect2i(-16, -31, 32, 32)
	for i in 24:
		rng.seed = 8300 + i
		origin = Vector2i(i % 12 * 32 + 16, 4 * H + i / 12 * 32 + 31)
		plant(i)
	var more: Array[Callable] = [parasol, bonsai, big_lantern, stump_seat, bridge, zen_rings, stepping, petals, river_end.bind(-1), river_end.bind(1)]
	clip = Rect2i(-48, -58, W, H)
	for i in more.size():
		rng.seed = 8400 + i
		origin = Vector2i((i % 4) * W + 48, 384 + (i / 4) * H + 58)
		more[i].call()
	atlas.save_png("res://assets/maps/celadon.png")
	quit()


# ---------------------------------------------------------------- chão das peças

## Sombra curta e fria, de borda pontilhada, deitada para baixo e para a direita.
func cast(x: int, y: int, w: int, hh: int, a := 0.40) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh)
			d += (h((x + i) >> 2, (y + j) >> 1, 41) - 0.5) * 0.3
			if d < 1.0 - bayer(x + i, y + j) * 0.3 and at(x + i, y + j).a < 0.1:
				raw(x + i, y + j, Color(COOL, a))


## Almofada de musgo no pé: mancha irregular com luz em cima-esquerda, por baixo do volume. Alfa de chão.
func moss_bed(x: int, y: int, w: int, hh: int) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var u := float(i) / w
			var v := float(j) / hh
			var d := u * u + v * v + (h((x + i) >> 1, (y + j) >> 1, 47) - 0.5) * 0.5
			if d > 1.0:
				continue
			var tone := 2.6 - v * 1.2 - u * 0.5 + (h(x + i, y + j, 48) - 0.5) * 1.3
			if d > 0.82:
				tone = 0.6
			raw(x + i, y + j, Color(MOSS[clampi(int(tone), 0, 4)], 0.76))


## Folhas finas no pé, por cima da peça: prendem o objeto no chão.
func foot_leaves(x: int, y: int, n: int, spread: int, tall := 5) -> void:
	for k in n:
		var bx := x + rng.randi_range(-spread, spread)
		var by := y + rng.randi_range(0, 2)
		var len := rng.randi_range(2, tall)
		var lean := rng.randi_range(-1, 1)
		for j in len:
			raw(bx + (lean if j > len / 2 else 0), by - j, MOSS[clampi(1 + j * 4 / len, 1, 5)])


## Pétalas caídas em grupinhos de 2 e 3 px, mais juntas perto do tronco.
func fallen_petals(x: int, y: int, w: int, hh: int, n: int, pal: Array[Color]) -> void:
	for k in n:
		var r := sqrt(rng.randf())
		var a := rng.randf() * TAU
		var px := x + int(cos(a) * r * w)
		var py := y + int(sin(a) * r * hh)
		if at(px, py).a > 0.78:
			continue
		raw(px, py, Color(pal[4 + rng.randi_range(0, 1)], 0.77))
		if rng.randf() < 0.6:
			raw(px + 1, py, Color(pal[3], 0.77))


## Pedra de perfil irregular: planos de luz por faixa, crista clara, pé escuro e musgo no lado da sombra.
func stone(cx: int, foot: int, w: int, tall: int, s: int, mossy := 0.25) -> void:
	for y in range(-tall, 1):
		var f := float(-y) / tall
		var half := w * (1.0 - 0.72 * pow(f, 2.6)) * (0.92 + 0.16 * h(y >> 2, s, 91))
		var lean := (h(s, 3, 92) - 0.5) * 5.0 * f
		for i in range(-ceili(half), ceili(half) + 1):
			if absf(i) > half:
				continue
			var u := i / maxf(1.0, half)
			# Facetas: três planos cortados em diagonal.
			var plane := u + f * 0.55 * (1.0 if h(s, 1, 93) > 0.5 else -0.4)
			var tone := 4.0 if plane < -0.38 else (3.0 if plane < 0.22 else (2.0 if plane < 0.68 else 1.0))
			tone += (h((cx + i) >> 1, (foot + y) >> 1, 94 + s) - 0.5) * 0.9
			if f > 0.84:
				tone += 1.0
			if y > -3:
				tone -= 1.4
			var c := ROCK[clampi(roundi(tone), 0, 5)]
			if h((cx + i) >> 2, (foot + y) >> 1, 97 + s) < mossy * (1.6 - f) and plane > -0.5:
				c = MOSS[clampi(roundi(tone), 0, 4)]
			raw(cx + i + roundi(lean), foot + y, c)


# ---------------------------------------------------------------- árvores

func sakura() -> void:
	cast(8, 7, 38, 10)
	moss_bed(0, 2, 16, 5)
	fallen_petals(2, 6, 40, 11, 90, SAKURA)
	limb(-11, 3, -3, -3, 1.2, 2.4, DARKBARK)
	limb(10, 3, 3, -3, 1.2, 2.4, DARKBARK)
	limb(0, 2, -2, -16, 4.6, 3.4, DARKBARK)
	limb(-2, -14, -20, -30, 2.6, 1.4, DARKBARK)
	limb(-1, -14, 16, -29, 2.8, 1.5, DARKBARK)
	limb(-1, -16, 1, -36, 2.0, 1.0, DARKBARK)
	canopy([Vector4(-27, -30, 14, 8), Vector4(27, -29, 14, 8), Vector4(-9, -27, 12, 6), Vector4(12, -26, 11, 6), Vector4(-17, -39, 17, 9), Vector4(18, -38, 17, 9), Vector4(0, -37, 14, 8), Vector4(-6, -47, 16, 7), Vector4(11, -47, 14, 7)], SAKURA, 0.03)
	outline(SAKURA[0])
	foot_leaves(0, 4, 13, 13)


func sakura_twin() -> void:
	cast(10, 7, 35, 9)
	moss_bed(0, 2, 15, 5)
	fallen_petals(3, 6, 38, 10, 80, SAKURA)
	limb(-2, 2, -14, -22, 3.4, 2.0, DARKBARK)
	limb(2, 2, 12, -17, 3.4, 2.0, DARKBARK)
	limb(-13, -20, -26, -31, 1.7, 1.0, DARKBARK)
	limb(11, -16, 25, -25, 1.8, 1.0, DARKBARK)
	canopy([Vector4(-28, -31, 13, 7), Vector4(-10, -31, 12, 7), Vector4(-20, -40, 17, 9), Vector4(-15, -48, 12, 6)], SAKURA, 0.03)
	canopy([Vector4(29, -23, 12, 6), Vector4(13, -23, 11, 6), Vector4(21, -31, 16, 8), Vector4(23, -38, 11, 5)], SAKURA, 0.03)
	outline(SAKURA[0])
	foot_leaves(0, 4, 12, 12)


func sakura_white() -> void:
	cast(7, 6, 27, 8)
	moss_bed(0, 2, 12, 4)
	fallen_petals(2, 5, 28, 8, 50, SNOWY)
	limb(0, 2, 2, -16, 3.2, 2.2, DARKBARK)
	limb(2, -14, -11, -26, 1.7, 0.9, DARKBARK)
	limb(2, -14, 14, -26, 1.7, 0.9, DARKBARK)
	canopy([Vector4(-15, -26, 11, 6), Vector4(18, -26, 10, 6), Vector4(2, -26, 11, 6), Vector4(-7, -34, 14, 8), Vector4(11, -34, 13, 8), Vector4(2, -42, 12, 6)], SNOWY, 0.03)
	outline(SNOWY[0])
	foot_leaves(0, 4, 10, 10)


## Bordo: copas em leques achatados e abertos, com céu entre as camadas.
func _momiji(pal: Array[Color], litter: Array[Color]) -> void:
	cast(9, 7, 33, 9)
	moss_bed(0, 2, 14, 4)
	fallen_petals(2, 5, 32, 9, 60, litter)
	limb(-8, 3, -2, -2, 1.1, 2.0, DARKBARK)
	limb(0, 2, 4, -14, 3.4, 2.4, DARKBARK)
	limb(4, -13, -15, -25, 1.9, 0.9, DARKBARK)
	limb(4, -13, 20, -27, 2.0, 1.0, DARKBARK)
	limb(4, -14, 0, -38, 1.9, 0.9, DARKBARK)
	canopy([Vector4(-20, -24, 16, 4), Vector4(23, -26, 17, 5), Vector4(-11, -31, 16, 5), Vector4(4, -28, 11, 4)], pal, 0.10)
	canopy([Vector4(14, -36, 18, 5), Vector4(-13, -39, 15, 5), Vector4(1, -44, 17, 5), Vector4(4, -50, 10, 4)], pal, 0.10)
	outline(pal[0])
	foot_leaves(0, 4, 11, 11)


func maple() -> void:
	_momiji(MOMIJI, MOMIJI)


func maple_green() -> void:
	_momiji(GREENLEAF, GREENLEAF)


## Pinheiro podado em nuvens: tronco em S e almofadas separadas, com cascalho e uma pedra no pé.
func niwaki() -> void:
	cast(8, 7, 30, 8)
	moss_bed(0, 2, 20, 6)
	limb(-9, 3, -2, -2, 1.2, 2.2, DARKBARK)
	limb(8, 3, 2, -2, 1.2, 2.2, DARKBARK)
	limb(0, 2, 7, -11, 4.0, 3.2, DARKBARK)
	limb(7, -11, -5, -25, 3.2, 2.4, DARKBARK)
	limb(-5, -25, 4, -42, 2.4, 1.4, DARKBARK)
	limb(6, -11, 25, -17, 1.7, 1.0, DARKBARK)
	limb(-3, -22, -24, -26, 1.7, 1.0, DARKBARK)
	limb(0, -32, 18, -35, 1.5, 0.9, DARKBARK)
	for pad: Vector3i in [Vector3i(27, -19, 14), Vector3i(-25, -28, 15), Vector3i(20, -37, 13), Vector3i(1, -48, 16)]:
		canopy([Vector4(pad.x, pad.y + 1, pad.z, 4), Vector4(pad.x - 2, pad.y - 3, pad.z * 0.72, 4)], PINE, 0.0)
	outline(PINE[0])
	stone(-16, 5, 6, 7, 5, 0.3)
	outline(NIGHT)
	foot_leaves(0, 5, 14, 17)


## Cerejeira-chorona: cúpula e cortinas de flor que descem quase até o chão.
func weeping() -> void:
	cast(5, 7, 40, 11)
	moss_bed(0, 2, 18, 5)
	fallen_petals(0, 7, 43, 13, 170, SAKURA)
	limb(-12, 3, -3, -4, 1.4, 2.8, DARKBARK)
	limb(12, 3, 3, -4, 1.4, 2.8, DARKBARK)
	limb(0, 2, 2, -30, 5.0, 3.0, DARKBARK)
	limb(1, -26, -24, -40, 2.4, 1.2, DARKBARK)
	limb(1, -27, 26, -39, 2.4, 1.2, DARKBARK)
	canopy([Vector4(-22, -42, 17, 8), Vector4(22, -41, 17, 8), Vector4(0, -46, 21, 9), Vector4(-33, -34, 9, 6), Vector4(34, -33, 9, 6)], SAKURA, 0.02)
	for x in range(-43, 44):
		var strand := h(x >> 1, 1, 8501)
		var u := absf(x) / 43.0
		# Cortinas em grupos: vãos no meio deixam o tronco à mostra.
		if h(floori(x / 5.0), 2, 8502) < 0.22 or (absi(x) < 9 and strand < 0.75):
			continue
		var top := -38 + int(u * u * 8.0)
		var len := int((14.0 + 20.0 * h(floori(x / 5.0), 3, 8503)) * (0.72 + 0.4 * u) + strand * 5.0)
		for j in len:
			var y := top + j
			if y > -2 or ((j + x * 3) % 7 == 0 and j > len / 2):
				continue
			var tone := 4.4 - u * float(signi(x)) * 0.9 - 2.0 * float(j) / len + (h(x, y >> 1, 8504) - 0.5) * 2.2
			if posmod(x, 5) == 4:
				tone -= 1.4
			raw(x, y, SAKURA[clampi(int(tone), 1, 6)])
	outline(SAKURA[0])
	foot_leaves(0, 4, 14, 14)


## Touceira de bambu: varas com nós em profundidade, folha em lança no alto e brotos no pé.
func bamboo(kind: int) -> void:
	cast(7, 5, 27, 8)
	moss_bed(0, 2, 20, 6)
	for k in 26: # folha seca no chão
		var px := rng.randi_range(-22, 24)
		var py := rng.randi_range(-1, 8)
		raw(px, py, Color(HINOKI[4], 0.76))
		raw(px + 1, py, Color(HINOKI[3], 0.76))
	var n := 10 if kind == 0 else 8
	for k in n:
		var back := k < n / 2
		var x := -17 + (k * 7) % 35 + rng.randi_range(-1, 1)
		var foot := (-4 if back else 1) + rng.randi_range(0, 2)
		var tall := rng.randi_range(40, 52) - (0 if back else 6) - (6 if kind == 1 else 0)
		var bend := rng.randf_range(-6.0, 6.0) + x * 0.18
		var gap := rng.randi_range(6, 8)
		var tone := 1 if back else 2
		for j in tall:
			var f := float(j) / tall
			var cx := x + roundi(bend * f * f)
			var y := foot - j
			var wide := 3 if j < tall * 0.7 else 2
			for i in wide:
				raw(cx + i, y, CANE[clampi(tone + (2 if i == 0 else (1 if i == 1 else 0)) - (1 if j < 3 else 0), 0, 5)])
			if j % gap == gap - 1:
				for i in wide:
					raw(cx + i, y, CANE[5 if i < 2 and not back else 4])
					raw(cx + i, y + 1, CANE[0])
			if (j > tall * 0.5 and j % 4 == k % 4) or j == tall - 1:
				for q in 2:
					var side := 1 if q == 0 else -1
					lance(cx + (wide if side > 0 else -1), y, side, rng.randi_range(5, 9), GREENLEAF[(2 if back else 3) + rng.randi_range(0, 2)])
	outline(NIGHT)
	for q: Vector2i in [Vector2i(-21, 5), Vector2i(20, 4)]: # brotos
		for j in 6:
			for i in range(-(6 - j) / 3, (6 - j) / 3 + 1):
				raw(q.x + i, q.y - j, HINOKI[3 if i < 0 else 2] if j < 5 else CANE[4])
	foot_leaves(0, 4, 16, 20, 4)


## Folha em lança, caída.
func lance(x: int, y: int, side: int, len: int, c: Color) -> void:
	for i in len:
		var yy := y + (i * i) / (len * 2) - (1 if i < 2 else 0)
		raw(x + side * i, yy, c)
		if i > 0 and i < len - 2:
			raw(x + side * i, yy + 1, c.darkened(0.28))


# ---------------------------------------------------------------- marcos

## Pilar redondo de madeira pintada.
func pillar(x: int, foot: int, top: int, half: int, pal: Array[Color]) -> void:
	for y in range(top, foot + 1):
		for i in range(-half, half + 1):
			var u := float(i + half) / (half * 2)
			var tone := 4 if u < 0.2 else (3 if u < 0.55 else (2 if u < 0.85 else 1))
			if h(x + i, y >> 3, 8511) < 0.16:
				tone -= 1
			raw(x + i, y, pal[clampi(tone, 0, 5)])


func torii() -> void:
	for s: int in [-1, 1]:
		cast(s * 31 + 8, 3, 15, 5)
		moss_bed(s * 31, 2, 10, 4)
	for s: int in [-1, 1]:
		pillar(s * 31 - s, 2, -36, 3, RED)
		for y in range(-3, 3): # sapata de pedra
			for i in range(-5, 6):
				raw(s * 31 - s + i, y, ROCK[4 if y == -3 else (3 if i < 1 else 2)])
		for y in range(-9, -3):
			for i in range(-3, 4):
				raw(s * 31 - s + i, y, NIGHT.lightened(0.16 if i < 0 else 0.05))
	for x in range(-38, 39): # travessa de baixo
		for j in 5:
			raw(x, -31 + j, RED[4 if j == 0 else (3 if j < 3 else 1)])
	for x in range(-46, 47): # viga de cima, de pontas erguidas, com a capa preta
		var up := int(pow(absf(x) / 46.0, 3.0) * 6.0)
		for j in 5:
			raw(x, -42 - up + j, RED[4 if j == 0 else (3 if j < 3 else 1)])
		for j in 4:
			raw(x, -46 - up + j, NIGHT.lightened(0.24 if j == 0 else 0.08))
	for y in range(-37, -31): # tabuleta com a flor da insígnia
		for i in range(-5, 6):
			raw(i, y, HINOKI[4] if absi(i) < 5 else HINOKI[1])
	for p: Vector2i in [Vector2i(-2, -35), Vector2i(2, -35), Vector2i(0, -36), Vector2i(-1, -33), Vector2i(1, -33)]:
		raw(p.x, p.y, MAGENTA[2])
	raw(0, -34, GLOW[1])
	for x in range(-27, 28): # corda de palha com os papéis
		var sag := -25 + int(4.0 - 4.0 * pow(x / 27.0, 2.0))
		for j in 3:
			raw(x, sag + j, HINOKI[5 if (x + j) % 4 < 2 else 3])
	for x: int in [-15, 0, 15]:
		for j in 7:
			raw(x + (j / 2) % 2, -19 + j, Color("fff8ea"))
			raw(x + 1 + (j / 2) % 2, -19 + j, Color("cfd3d2"))
	outline(NIGHT)
	for s: int in [-1, 1]:
		foot_leaves(s * 31, 5, 7, 8)


## Caramanchão de glicínia: dois pares de esteios, ripado visto de cima e cachos que pendem da frente.
func pergola() -> void:
	cast(5, 2, 42, 11, 0.36)
	for p: Vector2i in [Vector2i(-37, 2), Vector2i(37, 2), Vector2i(-31, -13), Vector2i(31, -13)]:
		moss_bed(p.x, p.y + 1, 7, 3)
	fallen_petals(0, 4, 38, 9, 70, [WISTERIA[0], WISTERIA[1], WISTERIA[2], WISTERIA[3], WISTERIA[4], WISTERIA[5], WISTERIA[5]])
	for s: int in [-1, 1]:
		pillar(s * 31, -12, -40, 2, HINOKI)
	for y in range(-52, -36): # ripado
		var wide := 44 - (-36 - y) / 3
		for x in range(-wide, wide + 1):
			if y % 4 == 0:
				raw(x, y, HINOKI[4])
			elif y % 4 == -3:
				raw(x, y, HINOKI[1])
			elif posmod(x, 9) < 2:
				raw(x, y, HINOKI[3 if posmod(x, 9) == 0 else 2])
	canopy([Vector4(-32, -46, 13, 6), Vector4(-12, -50, 14, 6), Vector4(12, -47, 14, 6), Vector4(32, -46, 13, 6), Vector4(-22, -41, 12, 4), Vector4(3, -43, 13, 4), Vector4(26, -41, 13, 4)], GREENLEAF, 0.16)
	for s: int in [-1, 1]:
		pillar(s * 37, 3, -37, 2, HINOKI)
		for j in 6:
			raw(s * (35 - j), -30 - j, HINOKI[4]) # mão-francesa
			raw(s * (35 - j), -29 - j, HINOKI[2])
	for x in range(-46, 47):
		for j in 4:
			raw(x, -38 + j, HINOKI[5 if j == 0 else (3 if j < 3 else 1)])
	for k in 17: # cachos: largos em cima, ponta fina, clareando para baixo
		var x := -42 + k * 5 + rng.randi_range(-1, 1)
		var len := rng.randi_range(11, 21) - (4 if absi(x) < 14 else 0)
		for j in len:
			var f := float(j) / len
			var half := roundi((1.0 - f) * 2.6 + 0.2)
			for i in range(-half, half + 1):
				var tone := 1.6 + f * 2.4 - i * 0.45 + (h(x + i, j, 8521) - 0.5) * 1.8
				raw(x + i, -37 + j, WISTERIA[clampi(int(tone + 0.5), 0, 5)])
	for k in 22:
		var x := rng.randi_range(-43, 43)
		lance(x, -39 + rng.randi_range(-2, 2), 1 if k % 2 else -1, 4, GREENLEAF[rng.randi_range(3, 5)])
	outline(NIGHT)
	for s: int in [-1, 1]:
		foot_leaves(s * 37, 5, 6, 6)
		foot_leaves(s * 31, -10, 4, 4, 4)


## Estufa de vidro: base de pedra, armação clara, telhado curvo e as flores da Erika lá dentro.
func glasshouse() -> void:
	cast(7, 2, 45, 9)
	moss_bed(0, 2, 46, 5)
	const FRAME: Array[Color] = [Color("35524a"), Color("5f8476"), Color("a9c8b4"), Color("e9f5e4")]
	const GLASS: Array[Color] = [Color("1c4448"), Color("2b6263"), Color("438684"), Color("76b5ab"), Color("c0e6d6")]
	for y in range(-24, 2): # paredes
		for x in range(-42, 43):
			var tone := 1.4 + (h((x + y) >> 3, 3, 8531) - 0.5) * 1.2
			if posmod(x + y * 2, 22) < 5:
				tone += 1.2
			raw(x, y, GLASS[clampi(int(tone), 0, 3)])
	canopy([Vector4(-31, -7, 9, 7), Vector4(-17, -5, 7, 5), Vector4(18, -6, 8, 6), Vector4(32, -8, 8, 8)], GREENLEAF, 0.1)
	for k in 26: # flores por trás do vidro
		var x := (rng.randi_range(-39, -11) if k % 2 else rng.randi_range(11, 39))
		var y := rng.randi_range(-14, -5)
		var c: Color = [MAGENTA[2], WISTERIA[4], GLOW[1]][k % 3]
		box(x, y, 2, 2, c)
		raw(x, y, c.lightened(0.4))
	for y in range(-24, 2):
		for x in range(-42, 43):
			if posmod(x + 42, 12) == 0 or y == -13:
				raw(x, y, FRAME[2 if x < 20 else 1])
			elif posmod(x + 42, 12) == 1:
				raw(x, y, FRAME[0])
	for y in range(-3, 4): # rodapé de pedra
		for x in range(-44, 45):
			var brick := posmod(x + (4 if (y + 3) / 3 % 2 else 0), 9) == 0 or posmod(y, 3) == 2
			raw(x, y, ROCK[1] if brick else ROCK[4 if y < -1 else 3])
	for y in range(-54, -23): # telhado em arco
		var f := float(y + 54) / 30.0
		var half := int(46.0 * (0.50 + 0.50 * sin(f * PI * 0.5)))
		for x in range(-half, half + 1):
			var u := float(x) / half
			var tone := 3.2 - u * 1.1 - f * 0.9 + (h((x - y) >> 3, 5, 8532) - 0.5) * 1.1
			var c := GLASS[clampi(int(tone), 0, 4)]
			if absf(fposmod(u * 4.0 + 0.5, 1.0) - 0.5) < 2.2 / half:
				c = FRAME[3 if u < 0.3 else 2]
			elif posmod(y, 10) == 4:
				c = FRAME[2]
			elif posmod(y, 10) == 5:
				c = GLASS[0]
			if absi(x) >= half - 1:
				c = FRAME[2 if x < 0 else 1]
			raw(x, y, c)
	for x in range(-46, 47):
		for j in 3:
			raw(x, -25 + j, FRAME[3 if j == 0 else (2 if j == 1 else 0)])
	for x in range(-23, 24): # cumeeira com pinhas
		raw(x, -55, FRAME[3])
		raw(x, -54, FRAME[1])
		if posmod(x, 8) == 0:
			raw(x, -56, FRAME[3])
			raw(x, -57, FRAME[2])
	for y in range(-19, 4): # porta
		for x in range(-8, 9):
			var edge := absi(x) > 6 or y == -19 or x == 0
			raw(x, y, FRAME[3 if x < 4 else 2] if edge else (GLASS[3] if y < -8 and posmod(x + y, 9) < 3 else (GLASS[1] if y < -4 else FRAME[1])))
	raw(-2, -7, GLOW[1])
	raw(2, -7, GLOW[1])
	outline(NIGHT)
	for x in range(-10, 11): # degrau
		raw(x, 4, ROCK[4])
		raw(x, 5, ROCK[3])
		raw(x, 6, ROCK[1])
	for s: int in [-1, 1]: # canteiro de flor colado no rodapé
		for k in 15:
			var x := s * rng.randi_range(13, 43)
			var y := rng.randi_range(2, 6)
			for j in 3:
				raw(x, y - j, MOSS[2 + j])
			var c: Color = [MAGENTA[3], Color("fff6dd"), WISTERIA[4]][k % 3]
			raw(x, y - 3, c)
			raw(x + 1, y - 3, c.darkened(0.2))
			raw(x, y - 4, c.lightened(0.3))


## Três pedras do jardim seco sobre ilha de musgo.
func rocks() -> void:
	cast(10, 4, 34, 9)
	moss_bed(0, 3, 34, 9)
	stone(-4, 0, 9, 32, 1, 0.18)
	stone(15, 4, 12, 16, 2, 0.22)
	stone(-20, 5, 11, 11, 3, 0.3)
	outline(NIGHT)
	foot_leaves(-6, 7, 16, 28, 4)


## Bacia de pedra com a bica de bambu.
func basin() -> void:
	cast(8, 4, 28, 8)
	moss_bed(0, 3, 27, 8)
	stone(-20, 0, 7, 13, 7, 0.3)
	stone(19, 1, 8, 10, 8, 0.3)
	for y in range(-14, 5):
		var half := 14 - (absi(y + 4) / 4)
		for x in range(-half, half + 1):
			var u := float(x) / half
			var tone := 4 if u < -0.45 else (3 if u < 0.25 else (2 if u < 0.7 else 1))
			if h(x >> 1, y >> 1, 8541) < 0.2:
				tone -= 1
			if y > 1:
				tone -= 1
			raw(x, y, ROCK[clampi(tone, 0, 5)])
	oval(0, -13, 13, 4, ROCK[5])
	oval(0, -13, 11, 3, Color("1f5a5c"))
	oval(-1, -13, 7, 1, Color("5fb0a8"))
	raw(-4, -14, Color("e4fbf0"))
	raw(3, -12, Color("e4fbf0"))
	for y in range(-34, 1): # poste da bica
		for i in 3:
			raw(-13 + i, y - 2, CANE[4 - i])
	for x in range(-15, 3):
		for j in 3:
			raw(x, -31 + (x + 15) / 5 + j, CANE[5 - j])
	for q: int in [-22, -12]:
		for i in 3:
			raw(-13 + i, q, CANE[0])
	for y in range(-24, -13): # fio de água
		raw(1, y, Color("d5f5ee"))
		if y % 3:
			raw(2, y, Color("8fd2cb"))
	outline(NIGHT)
	foot_leaves(0, 7, 18, 23, 4)


## Topiaria de Vileplume: corpo podado em bola e a flor de canteiro na cabeça.
func topiary() -> void:
	cast(7, 5, 28, 8)
	moss_bed(0, 3, 22, 6)
	canopy([Vector4(-9, 0, 7, 4), Vector4(9, 0, 7, 4)], PINE, 0.0)
	canopy([Vector4(0, -11, 17, 13)], GREENLEAF, 0.0)
	for q: Vector2i in [Vector2i(-6, -10), Vector2i(6, -10)]:
		oval(q.x, q.y, 2, 3, NIGHT)
		raw(q.x - 1, q.y - 2, Color("fff6dd"))
	for x in range(-3, 4):
		raw(x, -4 + (1 if absi(x) < 2 else 0), NIGHT)
	var petals: Array[Vector4] = [Vector4(-19, -30, 13, 7), Vector4(19, -30, 13, 7), Vector4(-10, -40, 13, 8), Vector4(11, -40, 13, 8), Vector4(0, -26, 14, 7)]
	for p in petals:
		canopy([p], MOMIJI, 0.0)
		for k in 7:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 0.6
			box(int(p.x + cos(a) * r * p.z), int(p.y + sin(a) * r * p.w), 3, 2, Color("f6d8c4"))
	oval(0, -34, 8, 5, HINOKI[2])
	oval(0, -35, 7, 4, GLOW[1])
	oval(0, -35, 4, 2, HINOKI[1])
	raw(-3, -38, GLOW[2])
	outline(NIGHT)
	foot_leaves(0, 6, 16, 20, 4)


## Cerca baixa de bambu amarrado (yotsume-gaki), 96 px: continua na peça ao lado.
func bamboo_fence() -> void:
	for x in range(-48, 48):
		for j in 4:
			if h(x >> 1, j, 8551) + j * 0.14 < 0.9:
				raw(x, j - 1, Color(MOSS[1], 0.72))
			raw(x, j + 3, Color(COOL, 0.30) if h(x >> 2, j, 8552) > j * 0.2 else at(x, j + 3))
	for x in range(-45, 48, 9):
		for y in range(-17, 1):
			for i in 2:
				raw(x + i, y, CANE[4 - i * 2 - (1 if y > -3 else 0)])
		raw(x, -17, CANE[5])
		raw(x, -9, CANE[0])
	for row: int in [-14, -7]:
		for x in range(-48, 48):
			for j in 2:
				raw(x, row + j, CANE[(4 if j == 0 else 2) - (1 if posmod(x + row, 23) == 0 else 0)])
		for x in range(-45, 48, 9):
			box(x, row, 2, 2, NIGHT)
	for x: int in [-30, 24]:
		for y in range(-21, 2):
			for i in range(-2, 2):
				raw(x + i, y, HINOKI[4 if i < -1 else (3 if i < 0 else (2 if i < 1 else 1))])
		box(x - 2, -21, 4, 1, HINOKI[5])
	outline(NIGHT)
	foot_leaves(0, 3, 26, 46, 6)


## Guarda-sol de papel vermelho com o banco de pano.
func parasol() -> void:
	cast(4, 5, 37, 9)
	for y in range(-9, 3): # banco
		for x in range(-24, 25):
			if y < -3:
				raw(x, y, RED[4 if y == -9 else (3 if x < 6 else 2)])
			elif y == -3:
				raw(x, y, HINOKI[3])
			elif absi(x) > 19 and absi(x) < 23:
				raw(x, y, HINOKI[2 if x < 0 else 1])
	box(-15, -11, 6, 2, Color("f4ecd8")) # bandeja com chá
	raw(-14, -12, Color("6fae78"))
	raw(-11, -12, Color("6fae78"))
	pillar(10, 3, -44, 1, HINOKI)
	for y in range(-52, -29):
		var f := float(y + 52) / 22.0
		var half := int(37.0 * pow(f, 0.72))
		for x in range(-half, half + 1):
			var u := float(x) / maxf(1.0, half)
			var tone := 3.8 - u * 1.3 - f * 0.4
			var rib := absf(fposmod(u * 5.0 + 0.5, 1.0) - 0.5) < 0.7 / maxf(1.0, half * 0.2)
			var c := RED[clampi(int(tone + 0.5) - (1 if rib else 0), 1, 5)]
			if y == -36 or y == -35:
				c = Color("fff1da") if u < 0.35 else Color("d9c3b2")
			raw(10 + x - 6, y, c)
	for x in range(-33, 42): # barra do guarda-sol
		if posmod(x, 3) > 0:
			raw(x, -29, RED[1])
	box(3, -55, 3, 3, HINOKI[4])
	outline(NIGHT)
	foot_leaves(0, 5, 10, 24, 4)


## Bancada de bonsais: três vasos.
func bonsai() -> void:
	cast(5, 4, 35, 7)
	for x in range(-32, 33):
		for j in 4:
			raw(x, -12 + j, HINOKI[5 if j == 0 else (3 if j < 3 else 1)])
	for x: int in [-27, 25]:
		for y in range(-8, 4):
			for i in 4:
				raw(x + i, y, HINOKI[4 - i])
	for x in range(-24, 25):
		raw(x, -2, HINOKI[2])
		raw(x, -1, HINOKI[1])
	var pots: Array = [[-21, BLUES, PINE], [1, RED, SAKURA], [22, MAGENTA, GREENLEAF]]
	for p: Array in pots:
		var x := int(p[0])
		var glaze: Array[Color] = p[1]
		for y in range(-18, -12):
			for i in range(-6 + (y + 18) / 3, 7 - (y + 18) / 3):
				raw(x + i, y, glaze[4 if y == -18 else (3 if i < -2 else (2 if i < 3 else 1))])
		limb(x, -19, x + 3, -26, 1.4, 1.0, DARKBARK)
		limb(x + 3, -26, x - 3, -32, 1.0, 0.7, DARKBARK)
		var leaf: Array[Color] = p[2]
		canopy([Vector4(x + 6, -27, 7, 3), Vector4(x - 5, -31, 8, 4), Vector4(x + 1, -36, 7, 3)], leaf, 0.0)
	outline(NIGHT)
	foot_leaves(0, 5, 12, 30, 4)


## Lanterna de pedra alta, a das entradas.
func big_lantern() -> void:
	cast(7, 4, 16, 5)
	moss_bed(0, 3, 14, 5)
	_glow(0, 3, 21, 8)
	for y in range(-4, 4):
		var half := 8 if y > -1 else 6
		for x in range(-half, half + 1):
			raw(x, y, ROCK[5 if (y == -4 or (y == 0 and absi(x) > 6)) else (4 if x < -2 else (3 if x < 4 else 2))])
	pillar(0, -5, -22, 2, ROCK)
	for y in range(-26, -22):
		var half := 4 + (-22 - y)
		for x in range(-half, half + 1):
			raw(x, y, ROCK[5 if y == -26 else (4 if x < 0 else 2)])
	for y in range(-36, -26):
		for x in range(-6, 7):
			var c := ROCK[4 if x < -3 else (3 if x < 3 else 2)]
			if absi(x) < 4 and y > -35 and y < -27:
				c = GLOW[2 if absi(x) < 2 and y < -29 else 1]
				if x == 0 or y == -31:
					c = HINOKI[1]
			raw(x, y, c)
	for y in range(-44, -36):
		var half := 3 + (y + 44) + (2 if y > -39 else 0)
		for x in range(-half, half + 1):
			raw(x, y, ROCK[5 if y < -42 or x == -half else (4 if x < 0 else (3 if x < half - 2 else 1))])
	for q: Vector2i in [Vector2i(-13, -38), Vector2i(13, -38)]:
		raw(q.x, q.y, ROCK[4])
	oval(0, -47, 2, 3, ROCK[4])
	raw(-1, -49, ROCK[5])
	for k in 14:
		var x := rng.randi_range(-11, 11)
		if at(x, -38).a > 0.78:
			raw(x, -38 - rng.randi_range(0, 2), MOSS[rng.randi_range(3, 4)])
	outline(NIGHT)
	foot_leaves(0, 6, 11, 12, 4)


## Luz quente no chão, pontilhada: alfa de chão.
func _glow(x: int, y: int, w: int, hh: int) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh)
			if d < 1.0 and bayer(x + i, y + j) > d and at(x + i, y + j).a < 0.7:
				raw(x + i, y + j, Color(GLOW[1], 0.42))


## Assento de pedra com um vaso de ikebana.
func stump_seat() -> void:
	cast(6, 4, 22, 7)
	moss_bed(0, 3, 20, 6)
	stone(0, 3, 17, 12, 12, 0.12)
	for x in range(-13, 14):
		raw(x, -9, ROCK[5])
		raw(x, -8, ROCK[4])
	for y in range(-23, -9): # vaso
		var half := 4 + int(3.0 * sin(float(y + 23) / 13.0 * PI))
		for x in range(-half, half + 1):
			raw(x, y, BLUES[4 if x < -half / 2 else (3 if x < 1 else (2 if x < half - 1 else 1))])
		if y == -18 or y == -14:
			for x in range(-half + 1, half):
				raw(x, y, Color("f4f0e4"))
	limb(0, -24, -17, -45, 1.0, 0.6, DARKBARK)
	limb(-7, -34, -4, -50, 0.8, 0.5, DARKBARK)
	limb(0, -24, 16, -34, 0.9, 0.5, DARKBARK)
	for q: Vector2i in [Vector2i(-17, -45), Vector2i(-12, -39), Vector2i(-4, -49), Vector2i(-7, -42), Vector2i(-20, -41), Vector2i(-1, -44)]:
		oval(q.x, q.y, 3, 2, SAKURA[4])
		raw(q.x - 1, q.y - 1, SAKURA[6])
		raw(q.x + 1, q.y + 1, SAKURA[2])
	for k in 5:
		lance(2 + k, -24 - k * 2, 1, 9, GREENLEAF[3 + k % 3])
	oval(9, -31, 5, 4, MAGENTA[2])
	oval(8, -32, 3, 2, MAGENTA[3])
	raw(8, -32, GLOW[2])
	oval(-3, -27, 4, 3, Color("fff3dc"))
	raw(-3, -27, GLOW[1])
	outline(NIGHT)
	foot_leaves(0, 6, 13, 18, 4)


# ---------------------------------------------------------------- peças de chão

## Ponte de laca sobre o rio seco de cascalho azulado: o caminho passa de norte a sul.
func bridge() -> void:
	_river(-48, 48, 0)
	for y in range(-40, 11): # tábuas, com o meio mais claro: é a parte alta do arco
		var hump := 1.0 - pow((y + 15) / 25.0, 2.0)
		for x in range(-15, 16):
			var seam := posmod(y, 5) == 0
			var tone := 2.4 + hump * 1.6 + (h(floori(y / 5.0), 4, 8564) - 0.5) - (0.8 if x > 11 else 0.0)
			if h(x >> 2, y, 8565) < 0.12:
				tone -= 0.8
			raw(x, y, Color(HINOKI[1] if seam else HINOKI[clampi(int(tone), 1, 5)]))
	for s: int in [-1, 1]:
		for y in range(-42, 13): # corrimão, com a sombra dele na tábua
			for i in range(-1, 3):
				raw(s * 17 + i - 1, y, Color(RED[(4 if i < 0 else (3 if i == 0 else 1))]))
			if s < 0:
				raw(-14, y, Color(HINOKI[0]))
				raw(-13, y, Color(HINOKI[1]))
			else:
				for j in range(20, 24):
					if h(j, y >> 1, 8566) < 0.8:
						raw(j, y, Color(COOL, 0.42))
		for y: int in [-42, -24, -6, 12]:
			for j in 6:
				for i in range(-2, 4):
					raw(s * 17 + i - 1, y - j, Color(NIGHT if j == 0 or i == 3 else (GLOW[1] if j > 3 else RED[4 if i < 0 else 2])))


## Leito de seixo azulado de x0 a x1, com margem de pedra redonda. `tip`: para que lado ele afina e some.
func _river(x0: int, x1: int, tip: int) -> void:
	const RIVER: Array[Color] = [Color("5f7277"), Color("7d9294"), Color("a0b3b0"), Color("c9d5cc")]
	for y in range(-33, 0):
		for x in range(x0, x1):
			var gone := clampf((x * tip + 48) / 96.0, 0.0, 1.0) if tip != 0 else 0.0
			var bank := absf(y + 17 + 2.5 * sin(x * TAU / 48.0)) + (h(x >> 1, y >> 1, 8561) - 0.5) * 1.6 + 13.0 * pow(gone, 2.2)
			if bank > 13.0:
				continue
			var wave := posmod(y + int(2.5 * sin(x * TAU / 48.0)) + 40, 5)
			var c := RIVER[3] if wave == 0 else (RIVER[0] if wave == 1 else (RIVER[2] if h(x, y, 8562) < 0.55 else RIVER[1]))
			if bank > 9.5:
				var cell := floori((x + (3 if y < -17 else 0)) / 5.0)
				var u := posmod(x + (3 if y < -17 else 0), 5)
				var k := h(cell, 1 if y < -17 else 2, 8563)
				c = ROCK[0] if u == 4 or bank > 12.4 else (ROCK[5 if u < 2 and bank < 11.4 else (4 if u < 3 else 2)] if k < 0.8 else MOSS[3 if u < 2 else 2])
			raw(x, y, c)


## Ponta do rio seco, que afina e some no gramado.
func river_end(side: int) -> void:
	_river(-48, 48, side)
	foot_leaves(side * 30, -14, 10, 14, 5)


## Ondas do ancinho em volta das pedras.
func zen_rings() -> void:
	for y in range(-24, 21):
		for x in range(-47, 48):
			var d := sqrt(pow(x / 1.0, 2.0) + pow(y / 0.52, 2.0)) + (h(x >> 2, y >> 1, 8571) - 0.5) * 0.8
			if d > 46.0 or d < 24.0:
				continue
			var ring := fposmod(d, 5.5)
			if ring < 1.4:
				raw(x, y, Color("8d8676"))
			elif ring < 2.9:
				raw(x, y, Color("f4eedd"))


## Pedras de pisar, em passo de gente, com musgo na junta.
func stepping() -> void:
	for k in 6:
		var x := -40 + k * 16 + rng.randi_range(-1, 1)
		var y := -3 + int(6.0 * sin(k * 1.5))
		var w := rng.randi_range(5, 7)
		for j in range(-5, 6):
			for i in range(-w - 1, w + 2):
				var d := float(i * i) / (w * w) + float(j * j) / 16.0 + (h(x + i, (y + j) >> 1, 8581) - 0.5) * 0.12
				if d > 1.35:
					continue
				var c := ROCK[4 if j < -1 and i < 3 else 3]
				if d > 1.0:
					c = MOSS[1]
				elif d > 0.72:
					c = ROCK[5] if j < 0 and i < 2 else ROCK[1]
				raw(x + i, y + j, Color(c))


## Tapete de pétalas amontoado pelo vento.
func petals() -> void:
	fallen_petals(0, 0, 44, 15, 420, SAKURA)
	fallen_petals(-8, 1, 24, 8, 260, SAKURA)


# ---------------------------------------------------------------- plantas baixas (32 × 32)

func plant(i: int) -> void:
	if i < 3:
		azalea(i)
	elif i == 3:
		lantern()
	elif i < 6:
		tuft(20, 13, 15, MOSS)
	elif i < 8:
		tuft(6 if i == 6 else 8, 6, 6, MOSS)
	elif i < 10:
		daisies(i == 9)
	elif i < 12:
		iris(9 + (i - 10) * 3, 13)
	elif i < 14:
		hydrangea(i - 12)
	elif i < 16:
		spires()
	elif i < 18:
		hosta(i == 17)
	elif i == 18:
		iris(6, 16)
	elif i == 19:
		mound()
	elif i == 20:
		cobbles()
	elif i == 21:
		tuft(16, 11, 13, GREENLEAF)
	elif i == 22:
		tuft(22, 13, 21, [HINOKI[1], MOSS[2], MOSS[3], MOSS[4], HINOKI[4], HINOKI[5]])
	else:
		shrub()


## Moita de lâminas em leque.
func tuft(n: int, spread: int, tall: int, pal: Array[Color]) -> void:
	for k in n:
		var x := rng.randi_range(-spread, spread)
		var len := rng.randi_range(tall / 2, tall)
		var lean := x * 0.35 + rng.randf_range(-1.5, 1.5)
		var by := -rng.randi_range(0, 2)
		for j in len:
			var f := float(j) / len
			raw(x + roundi(lean * f * f), by - j, pal[clampi(1 + int(f * 4.4), 1, 5)])
			if f < 0.45:
				raw(x + 1 + roundi(lean * f * f), by - j, pal[0 if f < 0.2 else 1])


## A azaleia que cura: bola podada, coberta de flor magenta, num anel de pedrinhas com pétalas em volta. A arte ocupa a pegada
## de data/map_mechanics.json (centro 10,5 px acima do pé, meios eixos de 6,6 × 5,2 px mais a folga da célula).
func azalea(kind: int) -> void:
	for j in range(-7, 7): # berço de musgo e pedrinhas em anel
		for i in range(-14, 15):
			var d := float(i * i) / 169.0 + float(j * j) / 36.0
			if d < 1.0:
				raw(i, j - 6, Color(MOSS[0 if j > 0 else 1], 0.77))
	canopy([Vector4(-6, -11, 7, 6), Vector4(6, -11, 7, 6), Vector4(0, -14, 9, 7)], GREENLEAF, 0.0)
	for k in 80:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var x := int(cos(a) * r * 12.0)
		var y := -13 + int(sin(a) * r * 7.0)
		if at(x, y).a < 0.9:
			continue
		var lit := -x * 0.06 - (y + 13) * 0.16
		var t := clampi(int(2.4 + lit * 1.6 + rng.randf_range(-0.6, 0.6)), 1, 4)
		raw(x, y, MAGENTA[t])
		raw(x + 1, y, MAGENTA[t])
		raw(x, y + 1, MAGENTA[t - 1])
		raw(x + 1, y + 1, MAGENTA[maxi(0, t - 1)])
		if t > 2:
			raw(x, y, MAGENTA[4])
	outline(Color("2b1226"))
	for k in 17: # só a metade da frente do anel aparece
		var a := k * TAU / 17.0
		var x := roundi(cos(a) * 13.0)
		var y := roundi(sin(a) * 5.4) - 6
		if at(x, y).a > 0.9 and y < -4:
			continue
		var c := ROCK[4 if h(k, kind, 8591) < 0.6 else 5]
		raw(x, y, c)
		raw(x + 1, y, c.darkened(0.18))
		raw(x, y + 1, ROCK[1])
		raw(x + 1, y + 1, ROCK[1])
	for k in 9:
		var x := rng.randi_range(-14, 13)
		var y := rng.randi_range(-4, 0)
		if at(x, y).a < 0.9:
			raw(x, y, Color(MAGENTA[3], 0.77))


## Lanterna pequena (yukimi), de três pés, com a luz acesa e o chão aquecido.
func lantern() -> void:
	_glow(0, -4, 15, 4)
	for x in range(-9, 10):
		raw(x, -1, Color(COOL, 0.4))
	for x: int in [-5, 0, 5]:
		for y in range(-7, 0):
			raw(x + (signi(x) if y > -4 else 0), y, ROCK[4 if x < 3 else 2])
			raw(x + 1 + (signi(x) if y > -4 else 0), y, ROCK[2])
	for x in range(-7, 8):
		raw(x, -8, ROCK[3])
		raw(x, -9, ROCK[5 if x < 2 else 4])
	for y in range(-16, -9):
		for x in range(-5, 6):
			var c := ROCK[4 if x < -2 else (3 if x < 3 else 2)]
			if absi(x) < 4 and y > -16 and y < -10:
				c = GLOW[2] if absi(x) < 2 else GLOW[1]
				if x == 0:
					c = HINOKI[2]
			raw(x, y, c)
	for y in range(-22, -16):
		var half := 2 + (y + 22) * 2
		for x in range(-half, half + 1):
			raw(x, y, ROCK[5 if y < -20 or x < -half + 2 else (4 if x < 2 else 2)])
	raw(-12, -18, ROCK[4])
	raw(12, -18, ROCK[3])
	box(-1, -25, 3, 3, ROCK[4])
	raw(0, -26, ROCK[5])
	for x: int in [-7, -4, -3, 3, 6, 7]:
		raw(x, -18, MOSS[4])
	outline(NIGHT)
	foot_leaves(0, -2, 7, 9, 4)


func daisies(gold: bool) -> void:
	tuft(8, 9, 7, MOSS)
	for k in 7:
		var x := rng.randi_range(-11, 10)
		var y := rng.randi_range(-10, -3)
		var c := Color("f7cf58") if gold else Color("fdf6e6")
		for d: Vector2i in [Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
			raw(x + d.x, y + d.y, c if d.y < 1 and d.x < 1 else c.darkened(0.2))
		raw(x, y, Color("d98b2f") if not gold else Color("a45a22"))


func iris(n: int, tall: int) -> void:
	tuft(n + 9, 12, tall - 3, GREENLEAF)
	for k in n / 2 + 1:
		var x := rng.randi_range(-10, 9)
		var y := -rng.randi_range(tall - 4, tall + 2)
		for j in 4:
			raw(x, y + 2 + j, GREENLEAF[3])
		raw(x, y - 2, WISTERIA[4])
		raw(x - 1, y - 1, WISTERIA[3])
		raw(x + 1, y - 1, WISTERIA[3])
		raw(x, y - 1, WISTERIA[5])
		raw(x - 2, y, WISTERIA[2])
		raw(x + 2, y, WISTERIA[2])
		raw(x - 1, y, WISTERIA[3])
		raw(x + 1, y, WISTERIA[2])
		raw(x, y, GLOW[1])
		raw(x - 2, y + 1, WISTERIA[1])
		raw(x + 2, y + 1, WISTERIA[1])
		raw(x, y + 1, WISTERIA[2])


## Hortênsia: folhagem baixa e cachos redondos de azul.
func hydrangea(kind: int) -> void:
	canopy([Vector4(-8, -5, 7, 5), Vector4(8, -5, 7, 5), Vector4(0, -7, 9, 6)], GREENLEAF, 0.0)
	var heads: Array[Vector2i] = [Vector2i(-9, -9), Vector2i(-2, -12), Vector2i(6, -10), Vector2i(11, -6), Vector2i(-5, -5), Vector2i(3, -5)]
	for k in heads.size():
		var p := heads[k]
		for j in range(-3, 3):
			for i in range(-3, 4):
				if i * i + j * j * 1.5 > 10.0:
					continue
				var tone := 2.6 - i * 0.35 - j * 0.55 + (h(p.x + i, p.y + j, 8601) - 0.5) * 1.6
				var pal: Array[Color] = BLUES
				if (k + kind) % 3 == 0:
					pal = [WISTERIA[1], WISTERIA[2], WISTERIA[3], WISTERIA[4], WISTERIA[5]]
				raw(p.x + i, p.y + j, pal[clampi(int(tone), 0, 4)])
	outline(Color("17263a"))


## Espigas de sálvia: canteiro roxo.
func spires() -> void:
	tuft(20, 14, 8, GREENLEAF)
	for k in 14:
		var x := -14 + k * 2 + rng.randi_range(-1, 1)
		var by := -rng.randi_range(4, 6)
		var len := rng.randi_range(6, 11)
		for j in len:
			var f := float(j) / len
			raw(x, by - j, WISTERIA[clampi(2 + int(f * 3.2), 1, 5)])
			if f < 0.75:
				raw(x + 1, by - j, WISTERIA[clampi(1 + int(f * 2.0), 0, 3)])


func hosta(big: bool) -> void:
	# Folhas largas em roseta: as de trás em pé, as da frente deitadas, nervura clara.
	for ring in 2:
		var n := (7 if big else 5) - ring
		for k in n:
			var a := -PI * (0.10 + 0.80 * float(k) / (n - 1))
			var len := (12.0 if big else 9.0) - ring * 3.0
			for j in range(0, int(len * 2.0)):
				var f := j / (len * 2.0)
				var half := sin(pow(f, 0.8) * PI) * (2.4 if big else 1.9)
				var cx := cos(a) * f * len * 1.15
				var cy := sin(a) * f * len * 0.85 + f * f * 4.0 + ring * 3.0
				for w in range(-2, 3):
					if absf(w) > half:
						continue
					var tone := 5 if w == 0 and f > 0.2 else (4 if w < 0 else 2)
					raw(int(cx - sin(a) * w), int(cy + absf(cos(a)) * w * 0.7) - 5, GREENLEAF[clampi(tone - (1 if ring == 0 else 0), 0, 5)])
	outline(GREENLEAF[0])


func mound() -> void:
	moss_bed(0, -4, 14, 4)
	stone(-4, -3, 5, 6, 21, 0.4)
	stone(5, -2, 4, 4, 22, 0.4)
	outline(NIGHT)
	foot_leaves(0, -2, 6, 11, 4)


func cobbles() -> void:
	for p: Vector3i in [Vector3i(-7, -4, 4), Vector3i(3, -6, 3), Vector3i(7, -2, 4), Vector3i(-1, -1, 2)]:
		cast(p.x + 1, p.y + 1, p.z + 1, 2, 0.35)
		stone(p.x, p.y, p.z, p.z, 30 + p.x, 0.12)
	outline(NIGHT)


## Arbusto podado em bola, sem flor.
func shrub() -> void:
	cast(2, -2, 13, 3, 0.4)
	canopy([Vector4(0, -9, 12, 9)], PINE, 0.0)
	canopy([Vector4(-2, -11, 8, 6)], GREENLEAF, 0.0)
	outline(PINE[0])
	foot_leaves(0, -1, 7, 11, 4)
