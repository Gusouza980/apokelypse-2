extends "res://tools/paint_celadon.gd"

## Atlas da aldeia do Koga, Ginásio de Fuchsia (plano 2026-12-28-fuchsia-visual), com os pincéis da Zona Safari e de Celadon.
## assets/maps/fuchsia.png, na mesma grade (PlotSheet): linhas 0 a 3 e de y = 384 em diante, peças de 96 × 80 px de arte com o pé
## em (48, 58), na ordem de FuchsiaLayout.Piece; de y = 320 a 383, plantas baixas de 32 × 32 com o pé em (16, 31).
## O que tem alfa < 0,78 é chão e não encobre ninguém. Nada aqui parece líquido roxo: veneno no mapa é só o pântano.
## Gerar com godot --headless --script tools/paint_fuchsia.gd e reimportar.
const GREYBARK: Array[Color] = [Color("1b1719"), Color("2f282a"), Color("473c3b"), Color("635350"), Color("84705f"), Color("ab9378")]
const SWAMPLEAF: Array[Color] = [Color("0e1d1e"), Color("16302c"), Color("214539"), Color("315d43"), Color("4a7a4c"), Color("749c5a"), Color("b0c376")]
const OLIVELEAF: Array[Color] = [Color("171c16"), Color("27301f"), Color("3d482a"), Color("596435"), Color("7b8444"), Color("a5a85a"), Color("d4d083")]
const BEARD: Array[Color] = [Color("2b3a34"), Color("44594b"), Color("677d62"), Color("8da07b"), Color("b6c298"), Color("dadfbc")]
const TILE: Array[Color] = [Color("181b27"), Color("282d3e"), Color("3b4258"), Color("545c76"), Color("778099"), Color("a7b0c2")]
const CHAR: Array[Color] = [Color("17110f"), Color("2b201c"), Color("443329"), Color("61493a"), Color("836550"), Color("a98a6b")]
const PLASTER: Array[Color] = [Color("5b525c"), Color("7c717a"), Color("a0948f"), Color("c3b6a4"), Color("ddd1b9")]
const PAPER: Array[Color] = [Color("7d4a2a"), Color("c4853f"), Color("f0bd63"), Color("ffe39c"), Color("fff8dc")]
const PURPLE: Array[Color] = [Color("1e1032"), Color("36195a"), Color("52297f"), Color("7343a8"), Color("9c6fd0"), Color("d6baf0")]
const STEEL: Array[Color] = [Color("272c37"), Color("4c5667"), Color("7f8b9c"), Color("bcc6d1"), Color("f0f5f8")]
const TATAMI: Array[Color] = [Color("4c4a2c"), Color("6c683c"), Color("8c8650"), Color("aba468"), Color("c9c084")]
## Musgo roxo: malva rosado e seco, de ponta clara. Longe do violeta azulado do pântano.
const MAUVE: Array[Color] = [Color("241230"), Color("452250"), Color("6d3877"), Color("94529b"), Color("b979ba"), Color("dba7d4"), Color("f7dcee")]
const PEAT: Array[Color] = [Color("1d1a1b"), Color("2b2523"), Color("3d3430"), Color("54483e")]


func _initialize() -> void:
	atlas = Image.create(W * 4, 384 + H * 3, false, Image.FORMAT_RGBA8)
	var first: Array[Callable] = [cypress, cypress_twin, mangrove, snag_tree, gate_house, house, workshop, watchtower,
		toad, dummies, targets, paper_lantern, nobori, barrels, tube_rack, rope_fence]
	clip = Rect2i(-48, -58, W, H)
	for i in first.size():
		rng.seed = 9100 + i
		origin = Vector2i((i % 4) * W + 48, (i / 4) * H + 58)
		first[i].call()
	clip = Rect2i(-16, -31, 32, 32)
	for i in 24:
		rng.seed = 9300 + i
		origin = Vector2i(i % 12 * 32 + 16, 4 * H + i / 12 * 32 + 31)
		low(i)
	var more: Array[Callable] = [drying_rack, stump, shrine, well, herb_bed.bind(0), herb_bed.bind(1), mats, crest, slabs, leaf_litter]
	clip = Rect2i(-48, -58, W, H)
	for i in more.size():
		rng.seed = 9400 + i
		origin = Vector2i((i % 4) * W + 48, 384 + (i / 4) * H + 58)
		more[i].call()
	atlas.save_png("res://assets/maps/fuchsia.png")
	quit()


# ---------------------------------------------------------------- comum

## Turfa remexida no pé, com torrões e a beira comida: por baixo do volume.
func peat(x: int, y: int, w: int, hh: int) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := pow(float(i) / w, 2.0) + pow(float(j) / hh, 2.0) + (h((x + i) >> 1, (y + j) >> 1, 47) - 0.5) * 0.6
			if d > 1.0:
				continue
			var tone := 2 if d < 0.5 else 1
			if h(x + i, y + j, 48) < 0.14:
				tone += 1
			raw(x + i, y + j, Color(PEAT[tone], 0.75))


## Barba-de-velho: fios que pendem de (x, y), clareando para a ponta.
func beard(x: int, y: int, n: int, spread: int, len: int) -> void:
	for k in n:
		var bx := x + rng.randi_range(-spread, spread)
		var by := y + rng.randi_range(-2, 2)
		var tall := rng.randi_range(len / 2, len)
		for j in tall:
			var f := float(j) / tall
			var tone := clampi(1 + int(f * 3.6) + (1 if h(bx, by + j, 9001) < 0.25 else 0), 1, 5)
			raw(bx + (1 if posmod(j / 3 + k, 4) == 0 else 0), by + j, BEARD[tone])
			if f < 0.55:
				raw(bx + 1, by + j, BEARD[maxi(0, tone - 2)])


## Raízes que saem do pé e mergulham na turfa.
func roots(spread: int, n: int, pal := GREYBARK) -> void:
	for k in n:
		var u := lerpf(-1.0, 1.0, k / float(n - 1))
		var ex := u * spread
		var ey := 5.0 - absf(u) * 3.0 + rng.randf_range(-1.0, 1.0)
		limb(ex * 0.55, -3.0 + absf(u) * 2.0, ex, ey, 1.5, 0.7, pal)
		limb(0, -8, ex * 0.55, -3.0 + absf(u) * 2.0, 2.4, 1.5, pal)


## Volume redondo de pedra ou palha: elipse com luz de cima-esquerda.
func lump(cx: int, cy: int, rx: float, ry: float, pal: Array[Color], rough := 0.9, s := 9010) -> void:
	for j in range(-ceili(ry), ceili(ry) + 1):
		for i in range(-ceili(rx), ceili(rx) + 1):
			var u := i / rx
			var v := j / ry
			var d := u * u + v * v
			if d > 1.0:
				continue
			var up := sqrt(1.0 - d)
			var tone := 2.0 + (-u * 0.55 - v * 0.75) * 1.9 + up * 0.8 + (h((cx + i) >> 1, (cy + j) >> 1, s) - 0.5) * rough
			raw(cx + i, cy + j, pal[clampi(roundi(tone), 0, pal.size() - 1)])


## Parede de tábua carbonizada (yakisugi), de pé.
func boards(x0: int, x1: int, y0: int, y1: int) -> void:
	for y in range(y0, y1):
		for x in range(x0, x1):
			var k := floori(x / 4.0)
			var r := posmod(x, 4)
			var tone := 1.6 + h(k, 1, 9021) * 1.1 + (0.9 if r == 1 else 0.0) - (0.7 if h(x, y >> 2, 9022) < 0.2 else 0.0)
			if x > (x0 + x1) / 2 + (x1 - x0) / 4:
				tone -= 0.5
			raw(x, y, CHAR[0 if r == 0 else clampi(int(tone), 1, 4)])


## Telhado de telha com cumeeira e beiral de ponta erguida. `ridge` e `eave`: meias larguras; `top` e `foot`: linhas de arte.
func tiled_roof(cx: int, top: int, foot: int, ridge: int, eave: int, lift := 4.0) -> void:
	for x in range(-eave, eave + 1):
		var a := absf(x) / float(eave)
		var low := foot - int(lift * pow(a, 5.0))
		# Linha de cima: a cumeeira no meio e a água que desce em curva para as pontas.
		var hi := top
		if absi(x) > ridge:
			var f := float(absi(x) - ridge) / maxf(1.0, eave - ridge)
			hi = top + int((low - top - 3) * pow(f, 0.72))
		for y in range(hi, low + 1):
			var f := float(y - top) / maxf(1.0, foot - top)
			var wide := lerpf(ridge, eave, pow(f, 1.25))
			var rib := x * 26.0 / maxf(8.0, wide) # as canaletas abrem para o beiral
			var r := fposmod(rib, 4.0)
			var tone := 3.0 - (x / float(eave)) * 0.8 + (h(floori(rib / 4.0), y >> 2, 9031) - 0.5) * 0.9 - f * 0.3
			if r < 1.0:
				tone -= 1.6
			elif r < 2.0:
				tone += 0.9
			if posmod(y - top, 4) == 3:
				tone -= 1.0
			if y < hi + 2 and absi(x) > ridge:
				tone += 1.2 # espigão
			raw(cx + x, y, TILE[clampi(roundi(tone), 0, 5)])
		# Beiral: pontas redondas das telhas, ripa clara e a sombra embaixo.
		raw(cx + x, low, TILE[5 if posmod(x, 4) == 1 else (3 if posmod(x, 4) == 2 else 1)])
		raw(cx + x, low + 1, TILE[3 if posmod(x, 4) in [1, 2] else 0])
		raw(cx + x, low + 2, CHAR[3 if x < eave / 2 else 2])
	for x in range(-ridge - 2, ridge + 3): # cumeeira
		for j in 4:
			raw(cx + x, top - 3 + j, TILE[5 if j == 0 else (3 if j < 3 else 1)])
		if posmod(x, 6) == 0:
			raw(cx + x, top - 2, TILE[1])
	for s: int in [-1, 1]: # onigawara
		box(cx + s * (ridge + 2) - 1, top - 6, 3, 6, TILE[3])
		raw(cx + s * (ridge + 2) - 1, top - 6, TILE[5])
		raw(cx + s * (ridge + 2), top - 7, TILE[4])


## Lanterna de papel pendurada, gomos e o brasão.
func chochin(x: int, y: int, r := 4, tall := 10) -> void:
	for j in tall:
		var half := r - (1 if j == 0 or j == tall - 1 else 0)
		for i in range(-half, half + 1):
			var tone := 3 if absi(i) < half - 1 else 2
			if i > half - 2:
				tone = 1
			if posmod(j, 3) == 2:
				tone -= 1
			raw(x + i, y + j, PAPER[clampi(tone + (1 if absi(i) < 2 and posmod(j, 3) != 2 else 0), 0, 4)])
	for i in range(-r + 1, r):
		raw(x + i, y - 1, CHAR[1])
		raw(x + i, y + tall, CHAR[1])
	raw(x, y - 2, CHAR[2])
	raw(x, y + tall + 1, PURPLE[4])
	raw(x, y + tall + 2, PURPLE[3])


## Brasão do dojo: shuriken de quatro pontas num anel. Meia largura 5.
func mark(cx: int, cy: int, c: Color) -> void:
	for p: Vector2i in [Vector2i(0, -4), Vector2i(0, -3), Vector2i(0, -2), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1), Vector2i(-4, 0), Vector2i(-3, 0), Vector2i(-2, 0), Vector2i(-1, 0),
			Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1), Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)]:
		raw(cx + p.x, cy + p.y, c)


## Shuriken cravada: cruz de aço com fio de luz.
func star(x: int, y: int) -> void:
	for p: Vector2i in [Vector2i(-2, 0), Vector2i(2, 0), Vector2i(0, -2), Vector2i(0, 2), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(0, 1)]:
		raw(x + p.x, y + p.y, STEEL[4 if p.x + p.y < 0 else 2])
	raw(x, y, STEEL[0])


## Capim curto e fio de junco no pé, por cima da peça.
func foot_sedge(x: int, y: int, n: int, spread: int, tall := 5) -> void:
	for k in n:
		var bx := x + rng.randi_range(-spread, spread)
		var by := y + rng.randi_range(0, 2)
		var len := rng.randi_range(2, tall)
		var lean := rng.randi_range(-1, 1)
		for j in len:
			raw(bx + (lean if j > len / 2 else 0), by - j, OLIVELEAF[clampi(1 + j * 4 / len, 1, 5)])


## Barril fechado: aduelas, dois aros, tampa de madeira com a marca do veneno. Pé em (x, y).
func cask(x: int, y: int, half := 9, tall := 19) -> void:
	for j in range(-tall, 1):
		var f := float(-j) / tall
		var w := half - 1 + roundi(sin(f * PI) * 1.4)
		raw(x - w - 1, y + j, CHAR[0])
		raw(x + w + 1, y + j, CHAR[0])
		for i in range(-w, w + 1):
			var u := float(i) / w
			var tone := 4 if u < -0.55 else (3 if u < 0.05 else (2 if u < 0.6 else 1))
			if posmod(i + 20, 4) == 0:
				tone -= 1
			var c := CHAR[clampi(tone, 0, 5)]
			if absi(j + int(tall * 0.24)) < 1 or absi(j + int(tall * 0.74)) < 1:
				c = STEEL[3 if u < -0.4 else (2 if u < 0.3 else 1)]
			elif absi(j + int(tall * 0.24) - 1) < 1 or absi(j + int(tall * 0.74) - 1) < 1:
				c = STEEL[0]
			raw(x + i, y + j, c)
	oval(x, y - tall, half, 4, CHAR[0])
	oval(x, y - tall, half - 1, 3, CHAR[5])
	oval(x, y - tall, half - 2, 2, CHAR[3])
	for i in range(-half + 4, half - 3, 4):
		raw(x + i, y - tall, CHAR[2])
	# Rótulo de papel com a caveirinha.
	box(x - 3, y - tall / 2 - 4, 7, 7, PLASTER[4])
	box(x - 2, y - tall / 2 - 3, 5, 3, PURPLE[2])
	raw(x - 1, y - tall / 2 - 2, PLASTER[4])
	raw(x + 1, y - tall / 2 - 2, PLASTER[4])
	box(x - 1, y - tall / 2, 3, 1, PURPLE[2])


# ---------------------------------------------------------------- árvores do pântano

## Cipreste torto: tronco grosso em S com raízes, copas achatadas em patamares e barba-de-velho.
func cypress() -> void:
	cast(8, 7, 37, 10, 0.44)
	peat(0, 3, 24, 7)
	roots(21, 6)
	limb(0, 1, -5, -14, 5.6, 4.0, GREYBARK)
	limb(-5, -13, 5, -28, 4.0, 2.8, GREYBARK)
	limb(5, -27, -3, -43, 2.6, 1.4, GREYBARK)
	limb(-4, -15, -25, -25, 2.2, 1.1, GREYBARK)
	limb(4, -26, 27, -32, 2.2, 1.1, GREYBARK)
	limb(1, -34, -17, -41, 1.5, 0.8, GREYBARK)
	oval(-3, -8, 2, 3, GREYBARK[0])
	canopy([Vector4(-28, -28, 16, 5), Vector4(-19, -33, 12, 4)], SWAMPLEAF, 0.05)
	canopy([Vector4(29, -35, 17, 5), Vector4(19, -40, 13, 5)], SWAMPLEAF, 0.05)
	canopy([Vector4(-16, -44, 16, 5), Vector4(6, -47, 19, 6), Vector4(-4, -52, 14, 5)], SWAMPLEAF, 0.05)
	beard(-29, -25, 11, 12, 14)
	beard(29, -31, 11, 13, 16)
	beard(-15, -40, 6, 9, 9)
	beard(9, -42, 5, 9, 9)
	outline(SWAMPLEAF[0])
	foot_sedge(0, 5, 15, 20)


func cypress_twin() -> void:
	cast(9, 7, 34, 9, 0.44)
	peat(0, 3, 22, 6)
	roots(19, 5)
	limb(-3, 1, -14, -17, 4.0, 2.8, GREYBARK)
	limb(-14, -16, -11, -36, 2.8, 1.6, GREYBARK)
	limb(3, 1, 15, -13, 4.0, 2.6, GREYBARK)
	limb(15, -12, 17, -29, 2.6, 1.3, GREYBARK)
	limb(-13, -20, -29, -29, 1.7, 0.9, GREYBARK)
	limb(16, -18, 31, -24, 1.6, 0.9, GREYBARK)
	canopy([Vector4(-30, -32, 13, 5), Vector4(-14, -40, 18, 6), Vector4(-19, -47, 12, 5), Vector4(-6, -45, 12, 5)], SWAMPLEAF, 0.05)
	canopy([Vector4(31, -26, 13, 4), Vector4(17, -31, 17, 6), Vector4(21, -37, 11, 4)], OLIVELEAF, 0.05)
	beard(-28, -29, 8, 10, 14)
	beard(-10, -36, 7, 11, 11)
	beard(20, -26, 9, 14, 13)
	outline(SWAMPLEAF[0])
	foot_sedge(0, 5, 13, 18)


## Mangue: raízes em arco que levantam o tronco, com o escuro da turfa por baixo.
func mangrove() -> void:
	cast(7, 7, 32, 9, 0.44)
	peat(0, 3, 27, 7)
	for p: Vector3i in [Vector3i(-23, 3, 0), Vector3i(-14, 6, 1), Vector3i(-5, 7, 0), Vector3i(7, 7, 1), Vector3i(16, 5, 0), Vector3i(24, 2, 1)]:
		var mid := Vector2(p.x * 0.72, -9.0 + absf(p.x) * 0.10)
		limb(0, -18, mid.x, mid.y, 1.9, 1.5, GREYBARK)
		limb(mid.x, mid.y, p.x, p.y, 1.5, 0.9, GREYBARK)
	limb(0, -14, 2, -28, 3.8, 2.8, GREYBARK)
	limb(2, -26, -14, -37, 2.0, 1.0, GREYBARK)
	limb(2, -26, 17, -36, 2.0, 1.0, GREYBARK)
	canopy([Vector4(-22, -36, 15, 7), Vector4(23, -35, 14, 7), Vector4(-8, -34, 12, 5), Vector4(9, -35, 12, 5), Vector4(-12, -44, 16, 7), Vector4(12, -44, 16, 7), Vector4(0, -50, 14, 6)], OLIVELEAF, 0.04)
	beard(-20, -31, 7, 11, 11)
	beard(21, -30, 7, 10, 11)
	outline(OLIVELEAF[0])
	foot_sedge(0, 7, 14, 25, 6)


## Árvore morta, com teia, casulo e talismãs de papel amarrados.
func snag_tree() -> void:
	cast(11, 6, 26, 6, 0.40)
	peat(0, 3, 18, 5)
	roots(17, 5)
	limb(0, 1, 3, -21, 4.4, 2.8, GREYBARK)
	limb(3, -19, -14, -39, 2.2, 0.8, GREYBARK)
	limb(-8, -32, -25, -36, 1.4, 0.6, GREYBARK)
	limb(3, -21, 12, -45, 2.2, 0.7, GREYBARK)
	limb(8, -33, 25, -41, 1.4, 0.6, GREYBARK)
	limb(5, -26, 20, -26, 1.3, 0.6, GREYBARK)
	limb(-13, -37, -12, -49, 0.9, 0.4, GREYBARK)
	limb(12, -43, 19, -52, 0.8, 0.4, GREYBARK)
	oval(1, -10, 2, 3, GREYBARK[0])
	beard(-20, -34, 6, 6, 12)
	beard(20, -37, 5, 6, 12)
	for y in range(-17, -13): # corda de palha
		for i in range(-5, 7):
			raw(i + 1, y, HINOKI[5 if posmod(i + y, 4) < 2 else 3])
	for q: Vector2i in [Vector2i(-3, -13), Vector2i(4, -13)]:
		for j in 7:
			raw(q.x + (j / 2) % 2, q.y + j, PLASTER[4])
			raw(q.x + 1 + (j / 2) % 2, q.y + j, PLASTER[3])
	lump(19, -20, 3.0, 5.0, BEARD)
	raw(19, -25, BEARD[4])
	outline(GREYBARK[0])
	foot_sedge(0, 5, 11, 15)


# ---------------------------------------------------------------- construções

## Portão da aldeia: dois esteios, telhadinho de telha, tabuleta com o brasão e uma lanterna de papel de cada lado.
func gate_house() -> void:
	for s: int in [-1, 1]:
		cast(s * 32 + 7, 3, 15, 5)
		peat(s * 32, 2, 11, 4)
		_glow(s * 22, 4, 14, 6)
	for s: int in [-1, 1]:
		pillar(s * 32, 2, -38, 3, CHAR)
		for y in range(-3, 4): # sapata
			for i in range(-6, 7):
				raw(s * 32 + i, y, ROCK[4 if y == -3 else (3 if i < 1 else 2)])
		for j in 9: # mão-francesa
			for w in 2:
				raw(s * (29 - j), -28 - j + w, CHAR[4 - w * 2])
		for y in range(-18, -14):
			for i in range(-4, 5):
				raw(s * 32 + i, y, HINOKI[5 if posmod(i + y, 4) < 2 else 3])
	for x in range(-40, 41):
		for j in 5:
			raw(x, -36 + j, CHAR[5 if j == 0 else (3 if j < 3 else 1)])
	tiled_roof(0, -53, -40, 33, 46, 3.0)
	for y in range(-33, -22): # tabuleta
		for x in range(-9, 10):
			raw(x, y, PURPLE[1] if absi(x) == 9 or y == -33 or y == -23 else PURPLE[2 if x < 4 else 1])
	mark(0, -28, PURPLE[5])
	for s: int in [-1, 1]:
		raw(s * 21, -31, CHAR[1])
		raw(s * 21, -30, CHAR[1])
		chochin(s * 21, -27, 4, 10)
	outline(CHAR[0])
	for s: int in [-1, 1]:
		foot_sedge(s * 32, 5, 8, 9)


## Casa de palafita: telhado de telha, reboco com madeira queimada, shoji aceso, varanda e escada.
func house() -> void:
	cast(6, 4, 44, 9, 0.46)
	peat(0, 3, 45, 6)
	for y in range(-6, 3): # vão escuro sob o piso
		for x in range(-36, 37):
			raw(x, y, PEAT[0] if y < 0 or h(x >> 1, y, 9041) < 0.5 else PEAT[1])
	for x: int in [-37, -20, 18, 35]:
		pillar(x + 1, 4, -8, 1, CHAR)
	boards(-36, 37, -30, -9)
	for y in range(-26, -10): # reboco dos panos laterais
		for x in range(-33, 34):
			if absi(x) > 14 and absi(x) < 32 and y < -13:
				var tone := 3 if x < 0 else 2
				if h(x >> 1, y >> 1, 9042) < 0.14:
					tone -= 1
				raw(x, y, PLASTER[tone])
	for s: int in [-1, 1]: # janela redonda com treliça
		oval(s * 23, -20, 5, 5, CHAR[1])
		oval(s * 23, -20, 4, 4, PAPER[2])
		oval(s * 23 - 1, -21, 2, 2, PAPER[3])
		for i in range(-4, 5):
			raw(s * 23, -20 + i, CHAR[1])
			raw(s * 23 + i, -20, CHAR[1])
	for y in range(-28, -9): # shoji da porta
		for x in range(-13, 14):
			var c := PAPER[3 if absi(x) < 8 and y > -24 else 2]
			if posmod(x, 13) == 0 or absi(x) == 7 or y in [-28, -22, -16, -10] or absi(x) == 13:
				c = CHAR[1]
			raw(x, y, c)
	for x in range(-41, 42): # varanda
		for j in 4:
			raw(x, -9 + j, HINOKI[4 if j == 0 else (3 if j == 1 else 1)] if posmod(x, 7) > 0 or j > 1 else HINOKI[1])
	for x: int in [-40, -29, 28, 39]: # guarda-corpo
		for y in range(-16, -8):
			raw(x, y, CHAR[4])
			raw(x + 1, y, CHAR[2])
	for s: int in [-1, 1]:
		for x in range(17, 42):
			raw(s * x, -16, CHAR[5])
			raw(s * x, -15, CHAR[2])
			raw(s * x, -12, CHAR[3])
	for k in 3: # escada
		for x in range(-9 - k, 10 + k):
			raw(x, -5 + k * 3, HINOKI[5])
			raw(x, -4 + k * 3, HINOKI[3])
			raw(x, -3 + k * 3, HINOKI[1])
	tiled_roof(0, -52, -28, 24, 46, 5.0)
	for k in 26: # musgo e folha no telhado
		var x := rng.randi_range(-38, 38)
		var y := rng.randi_range(-46, -29)
		if at(x, y).a > 0.9:
			raw(x, y, OLIVELEAF[3])
			raw(x + 1, y, OLIVELEAF[2])
	chochin(-37, -22, 3, 8)
	chochin(37, -22, 3, 8)
	outline(CHAR[0])
	foot_sedge(-26, 5, 10, 14)
	foot_sedge(27, 5, 9, 14)


## Oficina de venenos: telheiro de tábua aberto, bancada com frascos tampados, tubos de bambu, ervas penduradas e barris.
func workshop() -> void:
	cast(6, 3, 43, 8, 0.46)
	peat(0, 3, 44, 6)
	boards(-36, 37, -32, -3)
	for y in range(-32, -3):
		for x in range(-36, 37):
			raw(x, y, at(x, y).darkened(0.42)) # o fundo fica na sombra do telheiro
	for row: int in [-25, -17]: # prateleiras com potes tampados
		for x in range(-32, 9):
			raw(x, row, HINOKI[4])
			raw(x, row + 1, HINOKI[1])
		for k in 6:
			var x := -29 + k * 7
			var pal: Array[Color] = [PURPLE, BLUES, HINOKI, RED][(k + row) % 4]
			box(x - 1, row - 5, 4, 5, pal[2])
			box(x - 1, row - 5, 1, 5, pal[4])
			box(x - 1, row - 6, 4, 1, PLASTER[3])
	for k in 6: # maços de erva
		var x := 14 + k * 4
		for j in 9:
			for i in range(-1 - j / 5, 2 + j / 5):
				raw(x + i, -29 + j, (OLIVELEAF if k % 2 else SWAMPLEAF)[clampi(5 - j / 3 - (1 if i > 0 else 0), 1, 6)])
		raw(x, -30, HINOKI[5])
	for x in range(-34, 13): # bancada
		for j in 3:
			raw(x, -11 + j, HINOKI[5 if j == 0 else (3 if j == 1 else 1)])
	for x: int in [-32, 8]:
		box(x, -8, 3, 9, HINOKI[2])
		box(x, -8, 1, 9, HINOKI[4])
	oval(-22, -13, 5, 2, ROCK[2]) # pilão
	box(-26, -15, 9, 2, ROCK[4])
	line(-21, -16, -17, -21, HINOKI[5])
	for k in 5: # tubos de bambu na bancada
		box(-9 + k * 4, -18 + (k % 2) * 2, 3, 7 - (k % 2) * 2, CANE[3])
		box(-9 + k * 4, -18 + (k % 2) * 2, 1, 7 - (k % 2) * 2, CANE[5])
		box(-9 + k * 4, -19 + (k % 2) * 2, 3, 1, CANE[1])
	cask(22, 1, 9, 18)
	for s: int in [-1, 1]:
		pillar(s * 38, 3, -33, 2, CHAR)
	for y in range(-49, -30): # telhado de tábua com pedras em cima
		var f := (y + 49) / 18.0
		var half := int(lerpf(38.0, 46.0, f))
		for x in range(-half, half + 1):
			var k := floori(x * 40.0 / half / 7.0)
			var r := posmod(int(x * 40.0 / half), 7)
			var tone := 2.6 + h(k, y / 9, 9051) * 1.6 - x / float(half) * 0.5
			if posmod(y + 49, 9) == 8:
				tone -= 1.6
			if h(x, y >> 2, 9052) < 0.18:
				tone -= 0.8
			raw(x, y, HINOKI[0] if r == 0 else HINOKI[clampi(int(tone), 1, 4)])
	for x in range(-46, 47):
		raw(x, -30, HINOKI[5])
		raw(x, -29, HINOKI[1])
	for q: Vector3i in [Vector3i(-29, -38, 4), Vector3i(-6, -40, 5), Vector3i(20, -37, 4), Vector3i(36, -42, 3)]:
		lump(q.x, q.y, q.z, 2.6, ROCK)
	for k in 30:
		var x := rng.randi_range(-40, 40)
		raw(x, -31 - rng.randi_range(0, 3), OLIVELEAF[rng.randi_range(2, 4)])
	chochin(-37, -26, 3, 8)
	outline(CHAR[0])
	foot_sedge(-20, 5, 10, 22)
	foot_sedge(30, 5, 7, 12)


## Torre de vigia: quatro pernas travadas em X, plataforma com guarda-corpo, telhado e o sino de alarme.
func watchtower() -> void:
	cast(9, 4, 26, 8, 0.44)
	peat(0, 2, 26, 6)
	for s: int in [-1, 1]: # pernas de trás
		limb(s * 14, -5, s * 11, -32, 1.4, 1.2, CHAR)
	for s: int in [-1, 1]:
		limb(s * -19, 0, s * 15, -19, 0.9, 0.9, HINOKI)
	for s: int in [-1, 1]:
		limb(s * -17, -17, s * 14, -32, 0.9, 0.9, HINOKI)
	for s: int in [-1, 1]:
		limb(s * 21, 3, s * 15, -34, 2.2, 1.7, CHAR)
		for y in range(-2, 5):
			for i in range(-4, 5):
				raw(s * 21 + i, y, ROCK[4 if y == -2 else (3 if i < 0 else 2)])
	for y in range(-30, 3, 4): # escada de mão
		for x in range(-4, 5):
			raw(x, y, HINOKI[4])
			raw(x, y + 1, HINOKI[1])
	for y in range(-33, 4):
		raw(-5, y, HINOKI[4])
		raw(5, y, HINOKI[2])
	for x in range(-22, 23): # piso
		for j in 4:
			raw(x, -35 + j, HINOKI[5 if j == 0 else (3 if j < 3 else 0)])
	for y in range(-45, -35):
		for x in range(-20, 21):
			if y > -44:
				raw(x, y, PEAT[1] if y < -40 else CHAR[2 if posmod(x, 4) else 0])
			if y in [-41, -40]:
				raw(x, y, CHAR[5 if y == -41 else 2])
	for x: int in [-20, 18]:
		pillar(x + 1, -35, -47, 1, CHAR)
	oval(7, -40, 2, 3, PAPER[1]) # sino
	raw(6, -41, PAPER[3])
	raw(7, -36, CHAR[0])
	chochin(-10, -46, 3, 7)
	tiled_roof(0, -54, -46, 13, 27, 3.0)
	outline(CHAR[0])
	for s: int in [-1, 1]:
		foot_sedge(s * 21, 5, 7, 7)


## Sapo de pedra, guardião da aldeia, num pedestal de laje: musgo verde nas costas, corda e papéis no pescoço.
func toad() -> void:
	cast(8, 5, 36, 9, 0.46)
	peat(0, 4, 36, 8)
	for y in range(-7, 5): # pedestal
		var half := 31 + (y + 7) / 4
		for x in range(-half, half + 1):
			var seam := posmod(x + (6 if y > -2 else 0), 13) == 0 or y == -2
			raw(x, y, ROCK[1] if seam else ROCK[5 if y == -7 else (4 if x < -8 else (3 if x < 14 else 2))])
	const SKIN: Array[Color] = [Color("2b3136"), Color("464e50"), Color("677069"), Color("8b9384"), Color("b3b79f"), Color("d9d8bd")]
	lump(-22, -13, 11.0, 9.0, SKIN)
	lump(22, -13, 11.0, 9.0, SKIN)
	lump(0, -20, 24.0, 17.0, SKIN)
	lump(0, -31, 20.0, 11.0, SKIN)
	for s: int in [-1, 1]:
		lump(s * 12, -41, 7.0, 6.0, SKIN)
		oval(s * 12, -41, 4, 3, PAPER[1])
		oval(s * 12 - 1, -42, 3, 2, PAPER[3])
		box(s * 12 - 3, -41, 7, 1, CHAR[0])
		# Mãos.
		limb(s * 14, -18, s * 13, -8, 3.4, 2.8, SKIN)
		for k in 3:
			lump(s * 13 + (k - 1) * 4, -7, 2.4, 2.0, SKIN)
	for x in range(-18, 19): # boca larga
		var y := -27 - int(3.0 * pow(absf(x) / 18.0, 2.0))
		raw(x, y, SKIN[0])
		raw(x, y + 1, SKIN[4 if x < 6 else 3])
	for k in 13: # verrugas
		var a := rng.randf_range(-PI, 0.0)
		var p := Vector2i(int(cos(a) * rng.randf_range(12.0, 22.0)), -22 + int(sin(a) * rng.randf_range(2.0, 9.0)))
		oval(p.x, p.y, 1, 1, SKIN[5])
		raw(p.x + 1, p.y + 1, SKIN[1])
	for x in range(-16, 17): # corda
		var y := -20 + int(4.0 - 4.0 * pow(x / 16.0, 2.0))
		for j in 3:
			raw(x, y + j, HINOKI[5 if posmod(x + j, 4) < 2 else 3])
	for x: int in [-9, 0, 9]:
		for j in 7:
			raw(x + (j / 2) % 2, -14 + j, PLASTER[4])
			raw(x + 1 + (j / 2) % 2, -14 + j, PLASTER[3])
	for k in 60: # musgo verde nos ombros e na cabeça
		var x := rng.randi_range(-26, 26)
		var y := rng.randi_range(-40, -9)
		if at(x, y).a > 0.9 and at(x, y - 3).a < 0.9 or (at(x, y).a > 0.9 and h(x >> 2, y >> 1, 9061) < 0.09):
			raw(x, y, MOSS[4])
			raw(x + 1, y, MOSS[3])
			raw(x, y + 1, MOSS[2])
	outline(SKIN[0].darkened(0.4))
	foot_sedge(-18, 7, 11, 18)
	foot_sedge(20, 7, 9, 14)


## Três bonecos de palha do campo de treino, com lenço e shurikens cravadas.
func dummies() -> void:
	for x: int in [-28, 1, 29]:
		var y := 1 if x != 1 else 5
		cast(x + 6, y + 2, 13, 4)
		peat(x, y + 1, 10, 4)
		pillar(x, y, y - 38, 1, HINOKI)
		for i in range(-12, 13): # braços
			for j in 3:
				raw(x + i, y - 28 + j, HINOKI[4 - j])
		lump(x, y - 20, 7.0, 11.0, THATCH, 1.6, 9070 + x)
		lump(x, y - 37, 5.0, 5.0, THATCH, 1.6, 9080 + x)
		for s: int in [-1, 1]:
			lump(x + s * 11, y - 27, 3.0, 2.6, THATCH, 1.6, 9090 + x)
		for k in 9: # palha solta embaixo
			raw(x - 6 + k + (k % 2), y - 9 + (k % 3), THATCH[4])
		for row: int in [-25, -15]:
			for i in range(-7, 8):
				if at(x + i, y + row).a > 0.9:
					raw(x + i, y + row, HINOKI[1])
		for i in range(-5, 6): # faixa na testa, com a ponta ao vento
			raw(x + i, y - 38, PURPLE[4])
			raw(x + i, y - 37, PURPLE[2])
		for i in 7:
			raw(x + 5 + i, y - 38 + i / 2, PURPLE[4 if i < 4 else 3])
			raw(x + 5 + i, y - 37 + i / 2, PURPLE[2])
		star(x + (-3 if x < 0 else 2), y - 21)
		if x != 1:
			star(x + 3, y - 14)
	line(-3, -21, 5, -25, STEEL[3]) # kunai
	line(5, -25, 8, -26, PURPLE[3])
	outline(CHAR[0])
	for x: int in [-28, 1, 29]:
		foot_sedge(x, 5, 6, 8)


## Parede de alvos: tábua com três alvos, shurikens e kunais.
func targets() -> void:
	cast(6, 3, 37, 6)
	peat(0, 2, 37, 5)
	for x: int in [-33, 0, 33]:
		pillar(x, 3, -38, 2, CHAR)
	for y in range(-34, -6):
		for x in range(-36, 37):
			var row := floori((y + 34) / 7.0)
			var tone := 2.4 + h(row, x / 24, 9101) * 1.2 - x * 0.008
			if h(x >> 2, y, 9102) < 0.16:
				tone -= 0.8
			raw(x, y, HINOKI[0] if posmod(y + 34, 7) == 6 else HINOKI[clampi(int(tone), 1, 4)])
	for p: Vector2i in [Vector2i(-22, -20), Vector2i(0, -21), Vector2i(22, -20)]:
		for q: Array in [[9, CHAR[1]], [8, PLASTER[4]], [6, PURPLE[3]], [4, PLASTER[4]], [2, RED[3]]]:
			oval(p.x, p.y, q[0], q[0], q[1])
		for j in range(-9, 10):
			for i in range(3, 10):
				if i * i + j * j < 64 and i + j > 6:
					raw(p.x + i, p.y + j, at(p.x + i, p.y + j).darkened(0.2))
	for p: Vector2i in [Vector2i(-24, -23), Vector2i(-19, -17), Vector2i(1, -20), Vector2i(26, -15), Vector2i(-11, -28), Vector2i(12, -12)]:
		star(p.x, p.y)
	for p: Vector2i in [Vector2i(20, -22), Vector2i(-6, -15)]:
		line(p.x, p.y, p.x + 5, p.y - 3, STEEL[3])
		line(p.x + 5, p.y - 3, p.x + 8, p.y - 4, PURPLE[3])
	for x in range(-41, 42): # aba de telha
		for j in 6:
			var tone := 4 if j == 0 else (3 if j < 4 else 1)
			if posmod(x, 4) == 0:
				tone -= 1
			raw(x, -41 + j, TILE[clampi(tone + (1 if j == 3 and posmod(x, 4) == 1 else 0), 0, 5)])
	outline(CHAR[0])
	foot_sedge(0, 4, 18, 36)


## Poste com braço e lanterna de papel: aquece o chão em volta.
func paper_lantern() -> void:
	cast(5, 3, 12, 4)
	peat(0, 2, 9, 4)
	_glow(6, 5, 25, 10)
	pillar(-4, 3, -46, 1, CHAR)
	for y in range(-1, 4):
		for i in range(-4, 4):
			raw(-4 + i, y, ROCK[4 if y == -1 else (3 if i < 0 else 2)])
	for x in range(-10, 12):
		raw(x, -45, CHAR[5])
		raw(x, -44, CHAR[3])
		raw(x, -43, CHAR[1])
	for j in 6:
		raw(-2 + j, -37 - j, CHAR[4])
		raw(-2 + j, -36 - j, CHAR[2])
	for x in range(-9, 11): # telhadinho
		var up := absi(x - 1) / 4
		raw(x, -49 + up, TILE[5])
		raw(x, -48 + up, TILE[3])
		raw(x, -47 + up, TILE[1])
	raw(8, -42, CHAR[2])
	raw(8, -41, CHAR[2])
	chochin(8, -38, 6, 15)
	mark(8, -31, PURPLE[2])
	outline(CHAR[0])
	foot_sedge(-3, 5, 9, 9)


## Par de estandartes compridos com o brasão.
func nobori() -> void:
	for s: int in [-1, 1]:
		var x := s * 20
		cast(x + 6, 3, 12, 4)
		peat(x, 2, 8, 3)
	for s: int in [-1, 1]:
		var x := s * 20
		pillar(x - 8, 3, -56, 1, CANE)
		for i in range(-9, 11):
			raw(x + i, -55, CANE[5])
			raw(x + i, -54, CANE[2])
		for y in range(-53, -11):
			var wave := int(1.6 * sin((y + s * 9) * 0.16))
			for i in range(-6, 9):
				if y > -14 and posmod(i + 6, 8) > 5 - (y + 14):
					continue
				var fold := sin((i + wave * 2) * 0.6 + y * 0.05)
				var tone := 3 if fold > 0.35 else (2 if fold > -0.5 else 1)
				var c := PURPLE[tone]
				if i == -6 or i == 8:
					c = PURPLE[4 if i < 0 else 1]
				if y < -50 or (y > -20 and y < -17):
					c = PLASTER[4 if fold > -0.2 else 3]
				raw(x + i + (wave if y > -40 else 0), y, c)
		for q in 2:
			mark(x + 1, -43 + q * 14, PURPLE[5])
	outline(PURPLE[0])
	for s: int in [-1, 1]:
		foot_sedge(s * 20 - 8, 5, 6, 6)


## Barris fechados empilhados numa palete, com corda.
func barrels() -> void:
	cast(7, 4, 30, 7)
	peat(0, 3, 29, 6)
	for x in range(-27, 28):
		for j in 4:
			raw(x, 1 + j, HINOKI[4 if j == 0 else (2 if j < 3 else 0)] if posmod(x, 9) else HINOKI[0])
	cask(-6, -13, 9, 18)
	cask(-16, 0, 9, 19)
	cask(4, 1, 9, 19)
	cask(21, -1, 7, 14)
	outline(CHAR[0])
	foot_sedge(0, 5, 14, 27)


## Estante de zarabatanas e tubos de bambu, com potes tampados embaixo.
func tube_rack() -> void:
	cast(6, 3, 31, 6)
	peat(0, 2, 30, 5)
	for x: int in [-26, 26]:
		pillar(x, 3, -36, 2, CHAR)
	for row: int in [-33, -18]:
		for x in range(-28, 29):
			raw(x, row, CHAR[5])
			raw(x, row + 1, CHAR[3])
			raw(x, row + 2, CHAR[1])
	for k in 10: # tubos em pé
		var x := -21 + k * 5
		var top := -46 + (k * 7) % 9
		for y in range(top, -5):
			for i in 3:
				raw(x + i, y, CANE[clampi(4 - i + (1 if h(k, 2, 9111) > 0.6 else 0) - (1 if y > -10 else 0), 0, 5)])
			if posmod(y - top, 9) == 8:
				for i in 3:
					raw(x + i, y, CANE[1])
		box(x, top, 3, 1, CANE[0])
		if k % 3 == 1:
			box(x, top + 11, 3, 2, PURPLE[3])
	for x in range(-24, 25):
		raw(x, -22, HINOKI[4])
		raw(x, -21, HINOKI[2])
	for k in 4: # potes
		var x := -18 + k * 12
		var pal: Array[Color] = [CLAY, BLUES, CLAY, PURPLE][k]
		lump(x, -2, 5.0, 5.0, pal.slice(0, 5) if pal.size() > 5 else pal)
		box(x - 3, -8, 7, 2, PLASTER[4])
		box(x - 3, -6, 7, 1, HINOKI[2])
	outline(CHAR[0])
	foot_sedge(0, 5, 13, 28)


## Cerca baixa de estacas e corda, 96 px: continua na peça ao lado.
func rope_fence() -> void:
	for x in range(-48, 48):
		for j in 4:
			if h(x >> 1, j, 9121) + j * 0.14 < 0.8:
				raw(x, j - 1, Color(PEAT[1], 0.72))
	for x in range(-48, 48): # corda dupla, com barriga entre as estacas
		var u := (posmod(x + 8, 16) - 8) / 8.0
		var sag := int(3.0 * (1.0 - u * u))
		for row: int in [-13, -7]:
			raw(x, row + sag, HINOKI[5 if posmod(x + row, 3) else 3])
			raw(x, row + sag + 1, HINOKI[2])
	for x in range(-40, 48, 16):
		var top := -17 - int(h(x, 4, 9122) * 4.0)
		for y in range(top, 2):
			for i in range(-2, 2):
				if y == top and i != -1:
					continue
				raw(x + i, y, CHAR[clampi((5 if i == -2 else (4 if i == -1 else (3 if i == 0 else 1))) - (1 if y > -2 else 0), 0, 5)])
		for y: int in [-13, -7]:
			box(x - 2, y, 4, 2, HINOKI[4])
	outline(CHAR[0])
	foot_sedge(0, 3, 24, 46, 6)


## Varal de ervas: dois cavaletes, a vara e os maços secando.
func drying_rack() -> void:
	cast(5, 3, 34, 6)
	peat(0, 2, 33, 5)
	for s: int in [-1, 1]:
		limb(s * 30, 3, s * 26, -36, 1.3, 1.1, CHAR)
		limb(s * 20, 3, s * 27, -36, 1.3, 1.1, CHAR)
	for x in range(-34, 35):
		raw(x, -34, CANE[5])
		raw(x, -33, CANE[3])
		raw(x, -32, CANE[1])
	for k in 8:
		var x := -21 + k * 6
		var pal: Array[Color] = [OLIVELEAF, SWAMPLEAF, DRYLEAF][k % 3]
		var len := 15 + (k * 5) % 7
		for j in len:
			var half := 1 + int(2.2 * sin(minf(1.0, j / float(len) * 1.25) * PI * 0.62))
			for i in range(-half, half + 1):
				var tone := 4.6 - j * 2.2 / len - i * 0.5 + (h(x + i, j >> 1, 9131) - 0.5) * 2.0
				raw(x + i, -30 + j, pal[clampi(int(tone), 1, 6)])
		box(x - 1, -31, 3, 3, HINOKI[5])
	outline(CHAR[0])
	foot_sedge(-25, 5, 7, 9)
	foot_sedge(25, 5, 7, 9)


## Toco de treino com kunais e orelhas-de-pau.
func stump() -> void:
	cast(6, 4, 21, 6)
	peat(0, 3, 20, 6)
	roots(16, 5)
	for y in range(-17, 3):
		var half := 12 + int(pow(maxf(0.0, y + 8) / 10.0, 2.0) * 4.0)
		for x in range(-half, half + 1):
			var u := float(x) / half
			var tone := 4 if u < -0.5 else (3 if u < 0.05 else (2 if u < 0.6 else 1))
			if posmod(x * 3 + (y >> 2), 7) == 0:
				tone -= 1
			raw(x, y, GREYBARK[clampi(tone, 0, 5)])
	oval(0, -17, 12, 5, GREYBARK[4])
	oval(0, -17, 10, 4, HINOKI[4])
	oval(1, -17, 6, 2, HINOKI[3])
	oval(1, -17, 3, 1, HINOKI[5])
	for p: Vector2i in [Vector2i(-13, -8), Vector2i(-12, -3), Vector2i(11, -6)]:
		oval(p.x, p.y, 4, 1, PAPER[3])
		box(p.x - 3, p.y + 1, 7, 1, PAPER[1])
	for p: Vector3i in [Vector3i(-3, -18, -1), Vector3i(4, -17, 1), Vector3i(1, -19, 0)]:
		for j in 6:
			raw(p.x + p.z * j / 3, p.y - j, STEEL[4 if j < 3 else 2])
			raw(p.x + 1 + p.z * j / 3, p.y - j, STEEL[1])
		for j in range(6, 11):
			raw(p.x + p.z * j / 3, p.y - j, PURPLE[4 if j % 2 else 2])
		oval(p.x + p.z * 4, p.y - 12, 1, 1, STEEL[3])
	outline(GREYBARK[0])
	foot_sedge(0, 5, 11, 16)


## Santuário de beira de caminho: nicho de pedra com jizo de babador e a vela.
func shrine() -> void:
	cast(6, 4, 19, 6)
	peat(0, 3, 18, 6)
	_glow(0, 5, 19, 7)
	for y in range(-6, 4):
		for x in range(-15, 16):
			raw(x, y, ROCK[1] if posmod(x + (5 if y > -1 else 0), 10) == 0 or y == -1 else ROCK[5 if y == -6 else (4 if x < -3 else (3 if x < 8 else 2))])
	for y in range(-31, -6):
		for x in range(-12, 13):
			raw(x, y, ROCK[0] if absi(x) < 9 else ROCK[4 if x < 0 else 2])
	lump(0, -12, 6.0, 7.0, ROCK, 0.4)
	lump(0, -22, 5.0, 5.0, ROCK, 0.4)
	for y in range(-18, -11):
		for x in range(-5 + (y + 18) / 3, 6 - (y + 18) / 3):
			raw(x, y, PURPLE[4 if y == -18 else (3 if x < 1 else 2)])
	raw(-2, -22, ROCK[0])
	raw(2, -22, ROCK[0])
	for x: int in [-7, 7]:
		box(x - 1, -10, 2, 4, PLASTER[4])
		raw(x, -12, PAPER[3])
		raw(x, -11, PAPER[2])
	tiled_roof(0, -40, -31, 9, 18, 2.0)
	for k in 14:
		raw(rng.randi_range(-15, 15), -5 + rng.randi_range(0, 1), MOSS[rng.randi_range(3, 4)])
	outline(ROCK[0].darkened(0.35))
	foot_sedge(0, 5, 12, 16)


## Poço de pedra com roldana e telhadinho; a água não aparece.
func well() -> void:
	cast(7, 4, 24, 7)
	peat(0, 3, 23, 7)
	for y in range(-12, 5):
		var half := 17 - (0 if y < 3 else 1)
		for x in range(-half, half + 1):
			var u := float(x) / half
			var row := floori((y + 12) / 5.0)
			var seam := posmod(y + 12, 5) == 4 or posmod(int(asin(clampf(u, -1.0, 1.0)) * 12.0) + row * 4, 8) == 0
			raw(x, y, ROCK[1] if seam else ROCK[4 if u < -0.4 else (3 if u < 0.35 else 2)])
	oval(0, -12, 17, 5, ROCK[5])
	oval(0, -12, 14, 4, ROCK[2])
	oval(0, -11, 13, 3, CHAR[0])
	for s: int in [-1, 1]:
		pillar(s * 15, -10, -36, 1, CHAR)
	for x in range(-16, 17):
		for j in 3:
			raw(x, -31 + j, HINOKI[4 - j])
	for y in range(-28, -17):
		raw(1, y, HINOKI[5 if y % 2 else 3])
	box(-3, -20, 9, 7, HINOKI[3])
	box(-3, -20, 2, 7, HINOKI[4])
	box(-3, -18, 9, 1, STEEL[2])
	tiled_roof(0, -46, -36, 10, 23, 2.0)
	outline(CHAR[0])
	foot_sedge(0, 6, 14, 20)


# ---------------------------------------------------------------- peças de chão

## Horta de ervas venenosas: canteiros elevados com moldura de tábua, terra em sulcos e fileiras de erva (acônito azul e
## dedaleira, ou beladona e urtiga). Baixa: não encobre ninguém.
func herb_bed(kind: int) -> void:
	for half: int in [-1, 1]:
		var cx := half * 22
		for y in range(-24, 17):
			for x in range(cx - 20, cx + 21):
				var edge := x < cx - 17 or x > cx + 17 or y < -22 or y > 12
				var c: Color
				if edge:
					c = HINOKI[4 if y < -22 or x < cx - 19 else (3 if y <= 14 and y > 12 or x < cx - 17 else 2)]
					if y > 14:
						c = HINOKI[1]
				else:
					var r := posmod(y + 22, 7)
					c = PEAT[3 if r < 2 else (2 if r < 4 else 1)]
					if h(x, y, 9141) < 0.12:
						c = PEAT[3]
				raw(x, y, Color(c, 0.99))
		for row in 5:
			for k in 8:
				var x := cx - 15 + k * 4 + rng.randi_range(0, 1)
				var y := -17 + row * 7
				var tall := 4 + rng.randi_range(0, 2)
				for j in tall:
					raw(x, y - j, OLIVELEAF[clampi(2 + j, 2, 5)])
					if j < 3:
						raw(x - 1 - (j % 2), y - j, SWAMPLEAF[4])
						raw(x + 1 + (j % 2), y - j, SWAMPLEAF[3])
				var bloom: Color
				if kind == 0:
					bloom = BLUES[3] if half < 0 else PLASTER[4]
				else:
					bloom = RED[4] if half < 0 else PAPER[2]
				if rng.randf() < 0.78:
					raw(x, y - tall, bloom)
					raw(x + 1, y - tall, bloom.darkened(0.25))
					raw(x, y - tall + 1, bloom.darkened(0.12))
	for x in range(-42, 43): # sombra embaixo da moldura
		for j in 3:
			if absi(x) > 1 and h(x >> 1, j, 9142) > j * 0.3:
				raw(x + 1, 17 + j, Color(COOL, 0.40))
	_lay_flat()


## Tudo o que foi pintado vira chão (não encobre ninguém).
func _lay_flat() -> void:
	for y in range(clip.position.y, clip.end.y):
		for x in range(clip.position.x, clip.end.x):
			var c := at(x, y)
			if c.a > 0.9:
				raw(x, y, Color(c, 0.99))


## Esteiras de treino: três tatames gastos na terra.
func mats() -> void:
	for p: Vector3i in [Vector3i(-24, -9, 0), Vector3i(23, -11, 1), Vector3i(-1, 11, 2)]:
		for y in range(-9, 11):
			for x in range(-22, 24):
				if y > 8 or x > 21: # sombra
					if x > -21 and h((p.x + x) >> 1, (p.y + y) >> 1, 9151) < 0.75 and at(p.x + x, p.y + y).a < 0.5:
						raw(p.x + x, p.y + y, Color(COOL, 0.38))
					continue
				if (absi(x) > 19 and h(p.x + x, (p.y + y) >> 1, 9152) < 0.18):
					continue
				var tone := 2.2 + h(p.x + (x >> 1), p.y + y, 9153) * 1.5 + (0.4 if y % 2 else -0.3)
				var c := TATAMI[clampi(int(tone), 0, 4)]
				if y == -9 or y == 8:
					c = PURPLE[2 if posmod(x, 4) else 4]
				raw(p.x + x, p.y + y, c)
	_lay_flat()


## Brasão do dojo assentado em pedra: anel e shuriken no meio do terreiro.
func crest() -> void:
	for y in range(-28, 21):
		for x in range(-46, 47):
			var d := sqrt(pow(x / 44.0, 2.0) + pow((y + 4) / 23.0, 2.0))
			if d > 1.0:
				continue
			var a := atan2((y + 4) / 23.0, x / 44.0)
			var grain := (h(x >> 1, y >> 1, 9161) - 0.5) * 0.9
			var tone := 2.6 + grain
			var ring := d > 0.80
			var arm := 0.14 + 0.62 * pow(absf(cos(a * 2.0)), 5.0)
			var pal: Array[Color] = ROCK
			if ring:
				if fposmod(a * 11.0 / PI, 1.0) < 0.07 or d > 0.965:
					tone = 0.6
				else:
					tone += 1.0 - (x + y * 1.6) * 0.012
			elif d < arm:
				pal = TILE
				tone = 1.7 + grain * 0.6 + (1.0 if fposmod(a * 2.0 / PI + 0.25, 1.0) < 0.5 else 0.0)
				if d < 0.09:
					pal = ROCK
					tone = 4.0
			elif d < arm + 0.045:
				tone = 0.8
			elif d > 0.765:
				tone = 0.8
			else:
				continue # terra batida entre o anel e a estrela
			if h(x >> 2, y >> 1, 9162) < 0.07: # laje gasta: a terra volta
				continue
			raw(x, y, pal[clampi(roundi(tone), 0, 5)])
	_lay_flat()


## Lajes de pedra soltas, em passo de gente.
func slabs() -> void:
	for k in 6:
		var x := -40 + k * 16 + rng.randi_range(-1, 1)
		var y := -3 + int(6.0 * sin(k * 1.7))
		var w := rng.randi_range(5, 7)
		var hh := rng.randi_range(3, 4)
		for j in range(-hh, hh + 2):
			for i in range(-w, w + 1):
				if absi(i) == w and absi(j) >= hh - 1:
					continue
				var c := ROCK[3 if h((x + i) >> 1, (y + j) >> 1, 9171) < 0.7 else 2]
				if j == -hh or i == -w:
					c = ROCK[4]
				if j >= hh:
					c = ROCK[0]
				raw(x + i, y + j, c)
		for q in 5:
			raw(x + rng.randi_range(-w - 1, w + 1), y + hh, MOSS[rng.randi_range(2, 4)])
	_lay_flat()


## Tapete de folha morta e gravetos.
func leaf_litter() -> void:
	for k in 190:
		var r := sqrt(rng.randf())
		var a := rng.randf() * TAU
		var x := int(cos(a) * r * 42.0)
		var y := int(sin(a) * r * 14.0)
		var c: Color = [HINOKI[2], HINOKI[3], DRYLEAF[2], CLAY[2]][rng.randi_range(0, 3)]
		raw(x, y, c)
		raw(x + 1, y, c.darkened(0.2))
	for k in 5:
		var x := rng.randi_range(-30, 24)
		var y := rng.randi_range(-8, 8)
		line(x, y, x + rng.randi_range(5, 9), y + rng.randi_range(-2, 2), GREYBARK[3])
	_lay_flat()


# ---------------------------------------------------------------- plantas baixas (32 × 32)

func low(i: int) -> void:
	if i < 4:
		mauve_moss(i)
	elif i < 6:
		reeds(i == 5)
	elif i < 8:
		tuft(18 if i == 6 else 11, 12 if i == 6 else 8, 13 if i == 6 else 8, OLIVELEAF.slice(0, 6))
	elif i < 10:
		fern(i == 9)
	elif i < 12:
		cattail(i == 11)
	elif i < 14:
		bramble(i == 13)
	elif i == 14:
		cobbles()
	elif i == 15:
		mossy_log()
	elif i < 18:
		toadstools(i == 17)
	elif i == 18:
		tuft(9, 6, 6, OLIVELEAF.slice(0, 6))
	elif i == 19:
		hemlock()
	elif i == 20:
		tuft(17, 12, 12, SWAMPLEAF.slice(0, 6))
	elif i == 21:
		thrown()
	elif i == 22:
		stake()
	else:
		canopy([Vector4(-5, -7, 8, 6), Vector4(6, -6, 8, 5), Vector4(0, -11, 9, 6)], SWAMPLEAF, 0.0)
		outline(SWAMPLEAF[0])
		foot_sedge(0, -1, 7, 11, 4)


## O musgo que deixa lento: colchão fofo de tufos arredondados, malva, seco e de ponta clara, com hastes de esporo. Ocupa a pegada
## de data/map_mechanics.json (centro 9 px acima do pé, meios eixos de 7,4 × 4,4 px mais a folga da célula); a franja rala em
## volta prende no chão.
func mauve_moss(kind: int) -> void:
	for k in 70: # franja: fiapos soltos, cor de chão
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.8, 1.35)
		var x := int(cos(a) * r * 11.0)
		var y := -8 + int(sin(a) * r * 6.0)
		raw(x, y, Color(MAUVE[1 + rng.randi_range(0, 1)], 0.76))
	for x in range(-11, 13):
		for y in range(-5, -1):
			if pow((x - 1) / 11.5, 2.0) + pow((y + 5) / 3.4, 2.0) < 1.0:
				raw(x, y, Color(MAUVE[0], 0.77))
	var sets: Array = [
		[Vector4(-5, -11, 6, 5), Vector4(5, -12, 6, 5), Vector4(-8, -6, 5, 4), Vector4(8, -7, 5, 4), Vector4(0, -7, 7, 5)],
		[Vector4(0, -13, 7, 5), Vector4(-8, -9, 5, 5), Vector4(8, -9, 5, 4), Vector4(-3, -6, 6, 4), Vector4(6, -5, 5, 4)],
		[Vector4(-6, -12, 5, 4), Vector4(3, -11, 7, 6), Vector4(-7, -7, 6, 4), Vector4(9, -6, 4, 4), Vector4(2, -5, 6, 4)],
		[Vector4(-2, -11, 8, 5), Vector4(8, -10, 5, 5), Vector4(-9, -7, 4, 4), Vector4(4, -5, 7, 4), Vector4(-5, -5, 5, 3)]]
	for c: Vector4 in sets[kind]:
		for j in range(-int(c.w), int(c.w) + 1):
			for i in range(-int(c.z), int(c.z) + 1):
				var u := i / c.z
				var v := j / c.w
				var d := u * u + v * v
				var fuzz := h(int(c.x) + i, int(c.y) + j, 9201 + kind)
				if d + (fuzz - 0.5) * 0.28 > 1.0:
					continue
				var tone := 2.4 - u * 1.2 - v * 1.9 + sqrt(maxf(0.0, 1.0 - d)) * 0.4 + (fuzz - 0.5) * 1.7
				if d > 0.74 and v > 0.0:
					tone = 1.2
				raw(int(c.x) + i, int(c.y) + j, MAUVE[clampi(roundi(tone), 1, 6)])
	outline(MAUVE[0])
	for k in 3 if kind % 2 == 0 else 2: # hastes com a cápsula clara
		var x := rng.randi_range(-7, 7)
		var y := -13 - rng.randi_range(0, 2)
		var tall := rng.randi_range(3, 5)
		for j in tall:
			raw(x, y - j, MAUVE[4])
		raw(x, y - tall, PAPER[4])
		raw(x + 1, y - tall, PAPER[2])


## Junco alto, de folha dobrada.
func reeds(tall: bool) -> void:
	tuft(22, 12, 24 if tall else 19, [OLIVELEAF[1], OLIVELEAF[2], OLIVELEAF[3], OLIVELEAF[4], OLIVELEAF[5], BEARD[4]])
	for k in 5:
		var x := rng.randi_range(-10, 10)
		var y := -rng.randi_range(13, 18)
		lance(x, y, 1 if k % 2 else -1, 6, OLIVELEAF[4 + k % 2])


func cattail(tall: bool) -> void:
	tuft(15, 10, 17, OLIVELEAF.slice(0, 6))
	for k in 5:
		var x := -9 + k * 4 + rng.randi_range(-1, 1)
		var top := -rng.randi_range(18, 27) + (0 if tall else 5)
		for y in range(top, -4):
			raw(x, y, OLIVELEAF[4])
		for j in 6:
			raw(x, top + 1 + j, CLAY[3 if j < 2 else 2])
			raw(x + 1, top + 1 + j, CLAY[1])
		raw(x, top - 1, OLIVELEAF[5])


## Samambaia baixa: frondes em arco que caem, com os folíolos pendendo do fio de luz.
func fern(big: bool) -> void:
	var n := 7 if big else 5
	for pass_i in 2: # de trás primeiro
		for k in n:
			if (k % 2 == 0) == (pass_i == 1):
				continue
			var u := lerpf(-1.0, 1.0, k / float(n - 1))
			var span := (13.0 if big else 10.0) * u
			var rise := (15.0 if big else 11.0) * (1.0 - 0.45 * absf(u))
			var len := int(rise + absf(span)) + 2
			for j in len:
				var f := j / float(len)
				var x := int(span * f)
				var y := -2 - int(rise * sin(f * PI * (0.52 + 0.24 * absf(u))))
				var frond := int(3.2 * sin(minf(1.0, f * 1.15) * PI))
				for q in frond + 1:
					raw(x + (q / 2) * (1 if u >= 0.0 else -1), y + q, SWAMPLEAF[clampi(5 - q - (1 if pass_i == 0 else 0) - (1 if j % 2 else 0), 1, 5)])
	outline(SWAMPLEAF[0])


## Espinheiro seco: ramos em arco que nascem de um pé só, com espinhos claros.
func bramble(big: bool) -> void:
	cast(2, -2, 12, 3, 0.36)
	var n := 6 if big else 4
	for k in n:
		var a := -PI * lerpf(0.16, 0.84, k / float(n - 1))
		var len := rng.randf_range(15.0, 19.0) if big else rng.randf_range(11.0, 14.0)
		for j in int(len):
			var f := j / len
			var x := int(cos(a) * f * len * 0.95)
			var y := -2 + int(sin(a) * f * len + f * f * 8.0 * absf(cos(a)))
			raw(x, y, GREYBARK[4])
			raw(x, y + 1, GREYBARK[2])
			if j % 4 == 3:
				raw(x, y - 1, GREYBARK[5])
				raw(x + (1 if cos(a) > 0.0 else -1), y - 2, GREYBARK[5])
	outline(GREYBARK[0])


func mossy_log() -> void:
	cast(1, -2, 15, 3, 0.4)
	for x in range(-13, 13):
		for y in range(-9, -1):
			var tone := 4 if y < -7 else (3 if y < -5 else (2 if y < -3 else 1))
			if posmod(y + (x >> 3), 3) == 0:
				tone -= 1
			raw(x, y, GREYBARK[tone])
	oval(12, -5, 3, 4, HINOKI[4])
	oval(12, -5, 1, 2, HINOKI[2])
	for x in range(-12, 9):
		var deep := int(h(x >> 1, 3, 9211) * 4.0)
		for j in deep:
			raw(x, -10 + j, MOSS[4 - j])
	outline(GREYBARK[0])
	foot_sedge(-3, -1, 7, 11, 4)


## Cogumelos de chapéu bege.
func toadstools(many: bool) -> void:
	for k in 5 if many else 3:
		var x := -8 + k * 4 + rng.randi_range(-1, 1)
		var y := -2 - (k * 5) % 6
		var tall := rng.randi_range(4, 7)
		var r := rng.randi_range(3, 4)
		box(x, y - tall, 2, tall, PLASTER[4])
		box(x + 1, y - tall, 1, tall, PLASTER[2])
		for j in range(-r, 1):
			for i in range(-r, r + 2):
				if pow((i - 0.5) / (r + 0.5), 2.0) + pow(j / float(r), 2.0) <= 1.0:
					raw(x + i, y - tall + j + 1, CLAY[5 if j < -r + 2 and i < 1 else (4 if i < 2 else 3)])
		raw(x - 1, y - tall - 1, PLASTER[4])
	outline(CHAR[0])
	foot_sedge(0, -1, 5, 10, 4)


## Cicuta: umbelas de flor miúda, creme, em haste fina.
func hemlock() -> void:
	tuft(16, 11, 8, SWAMPLEAF.slice(0, 6))
	for k in 5:
		var x := -10 + k * 5 + rng.randi_range(-1, 1)
		var top := -rng.randi_range(11, 19)
		for y in range(top, -3):
			raw(x, y, OLIVELEAF[3])
		for i in range(-3, 4):
			var y := top + absi(i) / 2
			if absi(i) != 2:
				raw(x + i, y - 1, PLASTER[4 if i < 1 else 3])
			raw(x + i, y, PLASTER[3 if i < 1 else 2] if posmod(i, 2) == 0 else OLIVELEAF[4])


## Shuriken e kunais que erraram o alvo, cravadas na terra.
func thrown() -> void:
	for p: Vector3i in [Vector3i(-7, -4, -1), Vector3i(6, -7, 1)]:
		for q in 4:
			raw(p.x + 1 + q, p.y + 1, Color(COOL, 0.4))
		for j in 5:
			raw(p.x + p.z * j / 2, p.y - j, STEEL[4 if j > 1 else 3])
			raw(p.x + 1 + p.z * j / 2, p.y - j, STEEL[1])
		for j in range(5, 9):
			raw(p.x + p.z * j / 2, p.y - j, PURPLE[4 if j % 2 else 2])
	star(0, -4)
	outline(STEEL[0])


## Estaca quebrada com um trapo.
func stake() -> void:
	cast(2, -1, 7, 2, 0.4)
	for y in range(-19, 0):
		for i in range(-2, 3):
			if y < -15 and i > (y + 19) - 2:
				continue
			raw(i, y, CHAR[clampi((5 if i == -2 else (4 if i < 0 else (3 if i == 0 else 2))) - (1 if y > -3 else 0), 0, 5)])
	for j in 3:
		for i in range(-3, 4):
			raw(i, -13 + j, HINOKI[5 if posmod(i + j, 3) else 3])
	for j in 6:
		raw(3 + j / 2, -12 + j, PURPLE[4 if j < 3 else 3])
		raw(4 + j / 2, -12 + j, PURPLE[2])
	outline(CHAR[0])
	foot_sedge(0, 0, 6, 6, 4)
