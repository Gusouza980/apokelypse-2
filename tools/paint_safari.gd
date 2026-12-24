extends "res://tools/pixel_painter.gd"

## Atlas da Zona Safari (plano 2026-12-22-kanto-mapas-secretos, S2v).
## assets/maps/safari.png: linhas 0 a 3, peças de 96 × 80 px de arte com o pé em (48, 58), na ordem de SafariLayout.Piece;
## linhas de 32 px a partir de y = 320, capim em células de 32 × 32 com o pé em (16, 31): a primeira é a da savana, a segunda
## a da mata e a do lago; a partir de y = 384, mais seis linhas de peças de 96 × 80 (SafariLayout.Piece de FIG em diante).
## assets/maps/safari_hunt.png: peças da caça (ver `hunt`).
## O que tem alfa < 0,78 é chão (sombra, terra remexida) e não encobre ninguém.
## Gerar com godot --headless --script tools/paint_safari.gd e reimportar.
const W := 96
const H := 80
const INK := Color("1d1210")
const SHADE := Color(0.10, 0.05, 0.13)
## Folha de acácia ao fim da tarde: oliva fria embaixo, ouro onde o sol raso bate.
const LEAF: Array[Color] = [Color("1c2a1c"), Color("2c3f22"), Color("43592a"), Color("647632"), Color("90953f"), Color("c3b554"), Color("ecd987")]
const DRYLEAF: Array[Color] = [Color("35271a"), Color("4f3b20"), Color("6f5528"), Color("937332"), Color("b9953f"), Color("dcb957"), Color("f5e08e")]
const BARK: Array[Color] = [Color("24150f"), Color("3f271b"), Color("5f3e29"), Color("85593a"), Color("b0814f"), Color("d9ad72")]
const WOOD: Array[Color] = [Color("2a1c16"), Color("4a3426"), Color("6c4f38"), Color("8f6d4b"), Color("b39267"), Color("d8bd8c")]
const CLAY: Array[Color] = [Color("34170f"), Color("5a2a19"), Color("824025"), Color("a95c34"), Color("cc8049"), Color("edab69")]
const EARTH: Array[Color] = [Color("3b2115"), Color("55321f"), Color("73472b"), Color("925f3a")]
const STRAW: Array[Color] = [Color("3a2c16"), Color("5c4720"), Color("86692c"), Color("b0903d"), Color("d3b557"), Color("f0db8c")]
const THATCH: Array[Color] = [Color("3a2616"), Color("5d4122"), Color("856232"), Color("ae8746"), Color("d3b065"), Color("f0d796")]
const BONE: Array[Color] = [Color("6b5c4a"), Color("a3927a"), Color("d6c8aa"), Color("f6efda")]
## Mata alta, sob sombra: verde frio e fundo. Capim do lago: verde vivo. Casca clara, barro da mata, baobá, lona, listras do jipe.
const JUNGLE: Array[Color] = [Color("0c1a19"), Color("142b26"), Color("1d3f2e"), Color("2c5736"), Color("44743c"), Color("6d9645"), Color("a3bf58")]
const FERN: Array[Color] = [Color("10211c"), Color("1b3828"), Color("2a5232"), Color("41713a"), Color("659442"), Color("9dbb56")]
const LUSH: Array[Color] = [Color("26401f"), Color("3f5f28"), Color("5f8434"), Color("86a942"), Color("b3c95a"), Color("e2e08a")]
const PALE: Array[Color] = [Color("2c2421"), Color("4e433b"), Color("756757"), Color("9c8c75"), Color("c2b295"), Color("e2d5b6")]
const MOUND: Array[Color] = [Color("2a1714"), Color("49291f"), Color("6b3e2c"), Color("8d573b"), Color("b0764f"), Color("d19c6c")]
const FLESH: Array[Color] = [Color("38231f"), Color("5a3b32"), Color("7f5947"), Color("a57b60"), Color("c9a07c"), Color("e8c79d")]
const CANVAS: Array[Color] = [Color("3a3422"), Color("5f5636"), Color("8b7f4e"), Color("b3a468"), Color("d3c486"), Color("efe3ad")]
const ZEBRA: Array[Color] = [Color("2b2326"), Color("54484a"), Color("b9ab98"), Color("ded2ba"), Color("fbf3dc")]
const PAINT: Array[Color] = [Color("16302f"), Color("23504c"), Color("35756a"), Color("55998a"), Color("8cc0a4")]
const STONE: Array[Color] = [Color("3c2a26"), Color("5d443b"), Color("826254"), Color("aa8671"), Color("d1b193")]


func _initialize() -> void:
	atlas = Image.create(W * 4, 384 + H * 6, false, Image.FORMAT_RGBA8)
	var jobs: Array[Callable] = [acacia, acacia_twin, acacia_young, dead_tree, termite, thorn, tower, gate,
		fence.bind(false), fence.bind(true), fence_side, fence_side.bind(true), bones, log_low, rocks_low, bush_low]
	for i in jobs.size():
		rng.seed = 7100 + i
		clip = Rect2i(-48, -58, W, H)
		origin = Vector2i((i % 4) * W + 48, (i / 4) * H + 58)
		jobs[i].call()
	clip = Rect2i(-16, -31, 32, 32)
	for i in 12:
		rng.seed = 7300 + i
		origin = Vector2i(i * 32 + 16, 4 * H + 31)
		grass(i)
	for i in 12:
		rng.seed = 7350 + i
		origin = Vector2i(i * 32 + 16, 4 * H + 32 + 31)
		wild_grass(i)
	var more: Array[Callable] = [fig, kapok, slim, blind, cathedral, fallen, snag, boat, trough, baobab, tent, jeep, windpump, kopje,
		signpost, boathouse, pier, pier_end, wreck, wreck_side, wreck_end, campfire, ribs, pads]
	clip = Rect2i(-48, -58, W, H)
	for i in more.size():
		rng.seed = 7400 + i
		origin = Vector2i((i % 4) * W + 48, 384 + (i / 4) * H + 58)
		more[i].call()
	atlas.save_png("res://assets/maps/safari.png")
	hunt()
	quit()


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


## Contorno escuro de 1 px em volta do volume opaco; `lit`: a borda virada para o sol fica no tom dado.
func outline(ink := INK) -> void:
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
		raw(e.x, e.y, ink)


## Sombra comprida do fim da tarde: elipse de borda pontilhada, chapada, deitada para baixo e para a direita.
func shadow(x: int, y: int, w: int, hh: int, a := 0.42) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh)
			d += (h((x + i) >> 2, (y + j) >> 1, 41) - 0.5) * 0.3
			if d < 1.0 - bayer(x + i, y + j) * 0.34 and at(x + i, y + j).a < 0.1:
				raw(x + i, y + j, Color(SHADE, a))


## Terra remexida no pé: mancha irregular com torrões, por baixo do volume.
func soil(x: int, y: int, w: int, hh: int) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh)
			d += (h((x + i) >> 1, (y + j) >> 1, 47) - 0.5) * 0.7
			if d > 1.0:
				continue
			var k := 1 if d < 0.45 else (2 if h(x + i, y + j, 48) < 0.8 else 3)
			raw(x + i, y + j, Color(EARTH[k], 0.74))


## Lâminas de capim no pé de uma peça, por cima dela: é o que prende a madeira no chão.
func foot_grass(x: int, y: int, n: int, spread: int, tall := 6) -> void:
	for k in n:
		var bx := x + rng.randi_range(-spread, spread)
		var by := y + rng.randi_range(0, 2)
		var len := rng.randi_range(3, tall)
		var lean := rng.randi_range(-1, 1)
		for j in len:
			var c := STRAW[clampi(1 + j * 4 / len, 1, 4)]
			raw(bx + (lean if j > len / 2 else 0), by - j, c)


## Tronco: linha grossa com três planos (luz à esquerda) e veios. Meias larguras w0 no pé e w1 na ponta.
func limb(x0: float, y0: float, x1: float, y1: float, w0: float, w1: float, pal := BARK) -> void:
	var n := int(maxf(absf(x1 - x0), absf(y1 - y0))) * 2 + 1
	for k in n + 1:
		var t := float(k) / n
		var cx := lerpf(x0, x1, t)
		var cy := lerpf(y0, y1, t)
		var w := lerpf(w0, w1, t)
		for i in range(floori(-w), ceili(w) + 1):
			if absf(i) > w + 0.3:
				continue
			var u := (i + w) / maxf(0.5, w * 2.0)
			var tone := 4 if u < 0.25 else (3 if u < 0.5 else (2 if u < 0.78 else 1))
			var px := roundi(cx + i)
			var py := roundi(cy)
			if h(px, py >> 2, 52) < 0.24:
				tone = maxi(1, tone - 1)
			dot(px, py, pal[tone])


## Copa: cachos achatados iluminados de cima-esquerda, folha miúda em montinhos, borda comida e furos de céu.
func canopy(clumps: Array[Vector4], pal := LEAF, holes := 0.05) -> void:
	for ci in clumps.size():
		var c := clumps[ci]
		for j in range(-int(c.w) - 1, int(c.w) + 2):
			for i in range(-int(c.z) - 1, int(c.z) + 2):
				var x := int(c.x) + i
				var y := int(c.y) + j
				var u := i / c.z
				var v := j / c.w
				var d := u * u + v * v
				var leaf := h(floori((x + (y >> 1)) / 3.0), y >> 1, 60 + ci)
				if d + (leaf - 0.5) * 0.55 > 1.0:
					continue
				var up := sqrt(maxf(0.0, 1.0 - d))
				var lit := -u * 0.42 - v * 0.95 + up * 0.32
				var tone := 2.7 + lit * 2.5 + (leaf - 0.5) * 2.1 + (bayer(x, y) - 0.5) * 0.6
				if d > 0.7 and v > 0.1:
					tone -= 1.0
				if leaf < holes and d > 0.3:
					raw(x, y, Color.TRANSPARENT)
					continue
				raw(x, y, pal[clampi(int(tone), 0, 6)])


func acacia() -> void:
	shadow(9, 8, 38, 10)
	soil(0, 1, 13, 4)
	limb(-9, 2, -3, -3, 1.4, 2.2) # raízes
	limb(9, 2, 3, -3, 1.4, 2.2)
	limb(0, 1, -1, -15, 4.2, 3.0)
	limb(-1, -14, -17, -36, 2.4, 1.2)
	limb(-1, -14, 5, -30, 2.6, 1.6)
	limb(5, -28, 22, -38, 1.8, 1.0)
	limb(4, -26, 0, -40, 1.5, 1.0)
	limb(-10, -27, -30, -38, 1.4, 0.8)
	canopy([Vector4(-22, -42, 19, 5), Vector4(24, -41, 18, 5), Vector4(0, -41, 22, 5), Vector4(-10, -48, 22, 6), Vector4(15, -47, 21, 6), Vector4(2, -52, 20, 4)])
	outline(LEAF[0])
	foot_grass(0, 3, 13, 13)


func acacia_twin() -> void:
	shadow(10, 8, 34, 9)
	soil(0, 1, 14, 4)
	limb(-3, 1, -16, -26, 3.2, 1.7)
	limb(2, 1, 13, -20, 3.4, 1.8)
	limb(-14, -22, -27, -33, 1.6, 0.8)
	limb(-15, -24, -8, -34, 1.4, 0.8)
	limb(12, -18, 26, -28, 1.7, 0.9)
	limb(12, -19, 9, -30, 1.4, 0.8)
	canopy([Vector4(-22, -35, 17, 5), Vector4(-14, -41, 18, 6), Vector4(-20, -46, 12, 4)])
	canopy([Vector4(24, -29, 16, 5), Vector4(16, -34, 18, 5), Vector4(23, -39, 13, 4)])
	outline(LEAF[0])
	foot_grass(0, 3, 12, 12)


func acacia_young() -> void:
	shadow(7, 6, 24, 7)
	soil(0, 1, 9, 3)
	limb(0, 1, 1, -13, 2.6, 1.9)
	limb(1, -12, -10, -25, 1.6, 0.8)
	limb(1, -12, 11, -24, 1.6, 0.8)
	limb(1, -13, 1, -26, 1.4, 0.8)
	canopy([Vector4(-9, -27, 13, 4), Vector4(11, -26, 13, 4), Vector4(0, -31, 17, 5), Vector4(3, -35, 11, 3)], DRYLEAF, 0.08)
	outline(DRYLEAF[0])
	foot_grass(0, 3, 9, 9)


## Árvore morta, com um ninho de tecelão pendurado.
func dead_tree() -> void:
	shadow(13, 7, 24, 5, 0.34)
	soil(0, 1, 11, 4)
	limb(-7, 2, -2, -3, 1.2, 1.8)
	limb(8, 2, 3, -3, 1.2, 1.8)
	limb(0, 1, 2, -20, 3.6, 2.4)
	limb(2, -18, -12, -37, 2.0, 0.7)
	limb(-6, -29, -20, -33, 1.2, 0.5)
	limb(2, -20, 9, -42, 2.0, 0.6)
	limb(6, -32, 20, -38, 1.2, 0.5)
	limb(4, -26, 16, -27, 1.2, 0.5)
	limb(-10, -34, -10, -44, 0.8, 0.4)
	limb(9, -40, 14, -47, 0.7, 0.4)
	oval(1, -9, 1, 2, BARK[0]) # oco
	line(16, -27, 16, -23, STRAW[2])
	oval(16, -19, 3, 4, STRAW[2])
	oval(15, -20, 2, 3, STRAW[4])
	dot(16, -16, BARK[0])
	dot(17, -17, BARK[0])
	outline()
	foot_grass(0, 3, 10, 11)


## Cupinzeiro: torres de barro fundidas, com sulcos de chuva e a terra vermelha escorrida em volta.
func termite() -> void:
	shadow(11, 6, 20, 6)
	soil(1, 2, 20, 6)
	var towers: Array[Vector4] = [Vector4(-7, -20, 5, 0), Vector4(8, -24, 5, 0), Vector4(0, -38, 6, 0), Vector4(-11, -9, 5, 2), Vector4(12, -11, 5, 2)]
	for t in towers:
		for y in range(int(t.y), int(t.w) + 2):
			var f := float(y - t.y) / maxf(1.0, t.w + 1 - t.y)
			var w := t.z * (0.35 + 0.75 * pow(f, 0.6)) + (h(int(t.x), y >> 1, 71) - 0.5) * 1.6
			for i in range(-int(w), int(w) + 1):
				var u := i / maxf(1.0, w)
				var tone := 4.0 - (u + 1.0) * 1.35 + (h((int(t.x) + i) >> 1, y >> 1, 72) - 0.5) * 1.3
				if h(int(t.x) + i, y >> 3, 73) < 0.18:
					tone -= 1.2
				dot(int(t.x) + i, y, CLAY[clampi(int(tone + 0.4), 1, 5)])
	for p: Vector2i in [Vector2i(-1, -26), Vector2i(3, -17), Vector2i(-7, -11), Vector2i(8, -14), Vector2i(1, -7)]:
		box(p.x, p.y, 2, 2, CLAY[0])
		dot(p.x, p.y + 2, CLAY[4])
	outline(Color("2a110b"))
	for k in 12: # torrões caídos
		var x := rng.randi_range(-20, 22)
		var y := rng.randi_range(3, 7)
		raw(x, y, CLAY[3])
		raw(x + 1, y, CLAY[2])
		raw(x, y + 1, Color(SHADE, 0.5))
		raw(x + 1, y + 1, Color(SHADE, 0.5))
	foot_grass(-14, 4, 5, 4)
	foot_grass(14, 5, 5, 4)


## Moita alta de espinho, vários caules.
func thorn() -> void:
	shadow(8, 5, 25, 7)
	soil(0, 1, 13, 4)
	for k in 7:
		var a := -14 + k * 5
		limb(a * 0.25, 1, a, -15 - (3 - absi(k - 3)) * 2, 1.2, 0.6)
	canopy([Vector4(-13, -14, 9, 5), Vector4(13, -14, 10, 5), Vector4(-6, -20, 10, 6), Vector4(8, -20, 10, 6), Vector4(0, -13, 11, 5), Vector4(1, -25, 8, 4)], LEAF, 0.1)
	for k in 9: # flor amarela da acácia-amarela
		var x := rng.randi_range(-18, 18)
		var y := rng.randi_range(-26, -11)
		if at(x, y).a > 0.78:
			raw(x, y, Color("ffe07a"))
			raw(x + 1, y, Color("e0a83a"))
	outline(LEAF[0])
	foot_grass(0, 3, 12, 14)


## Mourão: roliço, topo cortado claro, rachas; `lean` entorta.
func post(x: int, foot: int, tall: int, half := 2, lean := 0) -> void:
	for j in tall:
		var cx := x + (lean * j) / tall
		for i in range(-half, half + 1):
			var tone := 4 if i == -half else (3 if i < 0 else (2 if i < half else 1))
			if h(x + i, (foot - j) >> 2, 81) < 0.25:
				tone -= 1
			if j < 3:
				tone = maxi(0, tone - 2) # pé úmido, enterrado
			raw(cx + i, foot - j, WOOD[tone])
	box(x + lean - half, foot - tall, half * 2 + 1, 1, WOOD[5])
	dot(x + lean, foot - tall, WOOD[3])


func rail(x0: int, y0: int, x1: int, y1: int) -> void:
	for x in range(x0, x1 + 1):
		var y := roundi(lerpf(y0, y1, float(x - x0) / maxi(1, x1 - x0)) + sin(x * 0.19 + y0) * 0.6)
		raw(x, y, WOOD[4] if h(x >> 2, y0, 82) > 0.2 else WOOD[3])
		raw(x, y + 1, WOOD[3] if h(x >> 1, y0, 83) > 0.3 else WOOD[2])
		raw(x, y + 2, WOOD[1])


func rope(x: int, y: int) -> void:
	for j in 4:
		box(x - 3, y + j, 7, 1, STRAW[4 - (j & 1) * 2])


## Cerca deitada: período de 96 px (o fio continua na peça ao lado). `broken`: o vão do meio caiu.
func fence(broken: bool) -> void:
	for x in range(-48, 48):
		# Sombra comprida dos dois varões e a trilha de terra que o gado abre rente à cerca.
		for j in range(1, 6):
			if h(x >> 2, j, 85) + j * 0.1 < 0.9:
				raw(x, j - 1, Color(EARTH[1 if j < 3 else 2], 0.72))
		if not broken or absi(x) > 22:
			for y: int in [5, 6, 10]:
				if (x + y) % 2 == 0 or y == 5:
					raw(x, y, Color(SHADE, 0.36))
	var feet: Array[int] = [-36, -12, 12, 36]
	for x in feet:
		for j in 12:
			for i in 4:
				if (i + j) % 2 == 0 or i < 3:
					raw(x + i + j, 1 + j, Color(SHADE, 0.38))
	if not broken:
		rail(-48, -16, 47, -16)
		rail(-48, -8, 47, -8)
	else:
		rail(-48, -16, -24, -14)
		rail(-48, -8, -20, -7)
		rail(26, -13, 47, -16)
		rail(20, -6, 47, -8)
		# Varão caído, uma ponta no chão.
		for x in range(-17, 14):
			var y := 1 + (x + 17) / 7
			raw(x, y, WOOD[4])
			raw(x, y + 1, WOOD[2])
			raw(x, y + 2, Color(SHADE, 0.55))
		raw(-24, -13, WOOD[5])
		raw(-20, -6, WOOD[5])
		raw(19, -5, WOOD[5])
	for k in feet.size():
		var x := feet[k]
		if broken and (k == 1 or k == 2):
			if k == 1:
				post(x, 1, 7, 2, -1) # toco quebrado
				raw(x - 1, -7, WOOD[4])
				raw(x - 1, -8, WOOD[3])
			continue
		post(x, 1, 21 + (k * 5) % 3, 2, [-1, 0, 1, 0][k])
		if k == 0 or k == 3:
			rope(x, -16)
	outline()
	for x in feet:
		if not broken or absi(x) > 20:
			foot_grass(x, 2, 5, 4, 7)
	foot_grass(-24, 3, 4, 5, 5)
	foot_grass(25, 3, 4, 5, 5)


## Cerca na diagonal: um mourão no pé e os varões que sobem para o de trás, 24 px à direita e 20 acima. `last`: só o mourão,
## a ponta da fila.
func fence_side(last := false) -> void:
	for k in 25 if not last else 3:
		var y := -int(k * 20.0 / 24.0)
		for i in range(-2, 5):
			if h(k + i, y >> 1, 86) < 0.72:
				raw(k + i, y + 2, Color(EARTH[1 if i < 2 else 2], 0.72))
		if not last:
			for j: int in [6, 10]:
				if (k + j) % 2 == 0 or j == 6:
					raw(k + 4, y + j, Color(SHADE, 0.36))
	for j in 10:
		for i in 4:
			raw(1 + i + j, 1 + j, Color(SHADE, 0.38))
	if not last:
		for top: int in [-8, -16]:
			for k in 25:
				var y := top - roundi(k * 20.0 / 24.0)
				raw(k, y - 1, WOOD[5] if h(top, k >> 2, 87) > 0.3 else WOOD[4])
				raw(k, y, WOOD[3])
				raw(k, y + 1, WOOD[1])
	post(0, 1, 21, 2, 0)
	if not last:
		rope(0, -16)
	outline()
	foot_grass(0, 2, 6, 4, 7)


## Porteira: dois mourões altos, travessa com a tábua e a caveira de boi.
func gate() -> void:
	for side: int in [-31, 31]:
		soil(side, 1, 9, 3)
		for j in 16:
			for i in 6:
				raw(side + i + j, 2 + j / 2, Color(SHADE, 0.4))
	for x in range(-24, 40): # sombra da travessa, quebrada
		if h(x >> 2, 3, 88) < 0.8:
			raw(x + 8, 14 + (x & 1), Color(SHADE, 0.36))
			raw(x + 8, 16 + (x & 1), Color(SHADE, 0.36))
	for side: int in [-31, 31]:
		limb(side + signi(side) * 9, 1, side, -15, 1.6, 1.4, WOOD)
		post(side, 2, 48, 3, 0)
		rope(side, -39)
		rope(side, -36)
	for x in range(-40, 41):
		var y := -44 + int(absf(x) / 22.0)
		for j in 5:
			raw(x, y + j, WOOD[[5, 4, 3, 3, 1][j] if h(x >> 3, j, 89) > 0.18 else [4, 3, 2, 2, 1][j]])
	for side: int in [-14, 14]:
		line(side, -39, side, -35, STRAW[2])
	box(-19, -35, 39, 10, WOOD[3])
	box(-19, -35, 39, 1, WOOD[5])
	box(-19, -26, 39, 1, WOOD[1])
	box(-19, -31, 39, 1, WOOD[2])
	# "SAFARI" entalhado, 3 × 5 por letra.
	var glyphs: Array[int] = [0b011100010001110, 0b010101111101101, 0b111100110100100, 0b010101111101101, 0b110101110101101, 0b111010010010111]
	for k in 6:
		for b in 15:
			if (glyphs[k] >> (14 - b)) & 1:
				dot(-14 + k * 5 + b % 3, -33 + b / 3, Color("ffe6a0"))
				dot(-14 + k * 5 + b % 3, -32 + b / 3, WOOD[0]) if b >= 12 else null
	# Caveira com chifres sobre a travessa.
	for j in 9:
		var w := [3, 4, 4, 3, 2, 2, 2, 2, 1][j] as int
		box(-w, -51 + j, w * 2 + 1, 1, BONE[3] if j < 4 else BONE[2])
		dot(w, -51 + j, BONE[1])
	box(-3, -48, 2, 2, INK)
	box(2, -48, 2, 2, INK)
	dot(-1, -43, INK)
	dot(1, -43, INK)
	for side: int in [-1, 1]:
		for k in 9:
			var y := -50 - [0, 0, 0, 1, 2, 3, 4, 5, 6][k] as int
			box(side * (4 + k) , y, 1, 2 if k < 6 else 1, BONE[2] if side < 0 else BONE[1])
	outline()
	foot_grass(-31, 3, 9, 7, 8)
	foot_grass(31, 3, 9, 7, 8)


## Torre de observação: quatro pernas, plataforma, guarda-corpo e teto de palha. Dá para passar entre as pernas da frente.
func tower() -> void:
	shadow(17, 9, 27, 9, 0.44)
	for p: Vector2i in [Vector2i(-18, 1), Vector2i(18, 1), Vector2i(-13, -8), Vector2i(13, -8)]:
		soil(p.x, p.y, 7, 3)
	for side: int in [-1, 1]: # pernas de trás
		limb(side * 13, -8, side * 12, -34, 1.6, 1.4, BARK)
	line(-13, -13, 12, -28, WOOD[1])
	line(-13, -12, 12, -27, WOOD[0])
	line(13, -13, -12, -28, WOOD[1])
	line(13, -12, -12, -27, WOOD[0])
	for side: int in [-1, 1]:
		limb(side * 18, 2, side * 17, -31, 2.2, 2.0, WOOD)
		for k in 5: # pedras calçando o pé
			var x := side * 18 - 5 + k * 2 + rng.randi_range(0, 1)
			box(x, 1 + (k & 1), 3, 2, STONE[2 + (k & 1)])
			box(x, 1 + (k & 1), 2, 1, STONE[4])
	line(-17, -4, 16, -22, WOOD[4])
	line(-17, -3, 16, -21, WOOD[2])
	line(17, -4, -16, -22, WOOD[3])
	line(17, -3, -16, -21, WOOD[1])
	rope(0, -15)
	# Plataforma: tábuas de topo e a testa escura.
	for x in range(-24, 25):
		var seam := posmod(x, 6) == 0
		box(x, -33, 1, 3, WOOD[1] if seam else WOOD[4 if h(floori(x / 6.0), 0, 91) > 0.4 else 3])
		box(x, -30, 1, 2, WOOD[1])
	# Escada, encostada na frente.
	for j in 32:
		var x := 6 + (31 - j) / 8
		dot(x, -30 + j, WOOD[4])
		dot(x + 6, -30 + j, WOOD[2])
		if j % 4 == 1:
			box(x + 1, -30 + j, 5, 1, WOOD[5])
			box(x + 1, -29 + j, 5, 1, WOOD[1])
	# Vão escuro sob o teto, guarda-corpo e postes.
	box(-21, -46, 43, 13, Color("33201c"))
	box(-21, -46, 43, 4, Color("1f1213"))
	for x: int in [-22, -8, 7, 21]:
		box(x, -46, 2, 13, WOOD[4] if x < 0 else WOOD[2])
	box(-23, -39, 47, 2, WOOD[4])
	box(-23, -37, 47, 1, WOOD[1])
	line(-21, -34, -9, -37, WOOD[3])
	line(9, -34, 21, -37, WOOD[2])
	# Lampião aceso no vão.
	box(-2, -45, 1, 2, WOOD[4])
	box(-3, -43, 3, 4, Color("ffcf5a"))
	dot(-2, -42, Color("fff4c0"))
	box(-3, -39, 3, 1, INK)
	# Teto de palha em três fiadas, beiral desfiado.
	for x in range(-28, 29):
		var top := -57 + int(absf(x) * absf(x) / 95.0)
		var low := -46 + int(h(x, 1, 92) * 3.0) + int(absf(x) / 14.0)
		for y in range(top, low + 1):
			var row := (y + 57) / 4
			var tone := 4.2 - (x + 28) / 24.0 + (h(x, row, 93) - 0.5) * 1.8
			if (y + 57 + (x & 1)) % 4 == 3:
				tone -= 1.3
			if y == top:
				tone += 1.0
			if y >= low - 1:
				tone -= 1.0
			dot(x, y, THATCH[clampi(int(tone), 0, 5)])
	outline()
	foot_grass(-18, 4, 8, 7, 7)
	foot_grass(19, 4, 8, 7, 7)
	foot_grass(-13, -6, 4, 4, 5)


# ---------------------------------------------------------------- peças baixas (chão)

## Desenho em letras: cada letra é uma cor de `pal`; ponto é vazio. (x, y) = canto de cima à esquerda.
func stamp(x: int, y: int, rows: Array[String], pal: Dictionary) -> void:
	for j in rows.size():
		for i in rows[j].length():
			if pal.has(rows[j][i]):
				raw(x + i, y + j, pal[rows[j][i]])


## Ossada de Tauros: costelas que saem da terra e a caveira de chifres, de frente.
func bones() -> void:
	var pal := {"o": INK, "d": BONE[1], "m": BONE[2], "l": BONE[3]}
	soil(-6, 2, 17, 5)
	soil(19, 3, 9, 4)
	for k in 6:
		var x := -22 + k * 5
		var tall := [6, 9, 11, 11, 9, 6][k] as int
		for j in tall:
			var bow := roundi(sin(float(j) / tall * PI * 0.62) * 3.0)
			raw(x + bow - 1, 2 - j, INK)
			raw(x + bow, 2 - j, BONE[3] if j > tall / 2 else BONE[2])
			raw(x + bow + 1, 2 - j, BONE[1])
			raw(x + bow + 2, 2 - j, INK)
		raw(x + 2, 2 - tall, INK)
		for j in 6:
			raw(x + 3 + j, 3 + j / 3, Color(SHADE, 0.45))
	stamp(9, -10, [
		"oo...............oo",
		"olo.............olo",
		"olo..ooooooooo..olo",
		"omloomlllllllmoolmo",
		".ommmmlllllllmmmmo.",
		"..ooomllllllldooo..",
		"....omoolllood.....",
		"....omoolllood.....",
		".....omlllldo......",
		".....oomllmdo......",
		"......omllmo.......",
		"......oloolo.......",
		"......odmmdo.......",
		".......oooo........"], pal)
	foot_grass(-22, 5, 5, 4)
	foot_grass(14, 6, 5, 4)


func log_low() -> void:
	shadow(4, 5, 25, 5)
	soil(0, 4, 24, 4)
	for x in range(-21, 20):
		var bow := int(sin(x * 0.13) * 1.4)
		for j in 7:
			raw(x, -4 + j + bow, BARK[[5, 4, 4, 3, 2, 1, 0][j] if h(x >> 2, j, 95) > 0.25 else [4, 3, 3, 2, 1, 1, 0][j]])
	oval(-21, 0, 3, 4, WOOD[4])
	oval(-21, 0, 2, 2, WOOD[2])
	dot(-21, 0, WOOD[0])
	limb(8, -4, 13, -11, 1.4, 0.7)
	foot_grass(-14, 5, 6, 6)
	foot_grass(12, 5, 6, 7)


func rocks_low() -> void:
	shadow(4, 4, 17, 5)
	soil(0, 3, 17, 5)
	for r: Vector4i in [Vector4i(-6, -1, 8, 6), Vector4i(6, 1, 6, 4), Vector4i(-1, 4, 3, 2)]:
		for j in range(-r.w, r.w + 1):
			for i in range(-r.z, r.z + 1):
				var u := float(i) / r.z
				var v := float(j) / r.w
				if absf(u) * 0.6 + absf(v) * 0.55 + (u * u + v * v) * 0.45 > 1.0 + (h(i, j, r.x + 50) - 0.5) * 0.12:
					continue
				var facet := -u * 0.8 - v * 1.1
				dot(r.x + i, r.y + j, STONE[clampi(int(2.4 + facet * 1.8 + (h(i >> 1, j >> 1, 96) - 0.5)), 0, 4)])
	outline()
	foot_grass(-14, 6, 6, 4)
	foot_grass(10, 6, 5, 5)


func bush_low() -> void:
	shadow(5, 3, 15, 5)
	soil(0, 2, 11, 3)
	canopy([Vector4(-6, -4, 8, 4), Vector4(7, -4, 7, 4), Vector4(0, -7, 9, 5)], DRYLEAF, 0.1)
	outline(DRYLEAF[0])
	foot_grass(0, 3, 8, 11)


# ---------------------------------------------------------------- capim

## 0–4 capim alto (touceira larga e fechada até ~13 px, lâminas soltas e espigas até 27), 5–6 beira do capinzal, 7 tufo
## seco médio, 8–9 tufo baixo, 10–11 junco da margem.
func grass(k: int) -> void:
	if k <= 6:
		var tall := k < 5
		var n := 74 if tall else 40
		for b in n:
			var x := rng.randi_range(-15, 15)
			var room := 1.0 - pow(absf(x) / 17.0, 2.0)
			var len := int(rng.randf_range(6.0, 12.0) * (0.7 + 0.3 * room))
			if tall and b > n - 12:
				len = int(rng.randf_range(15.0, 23.0) * (0.75 + 0.25 * room)) # só estas passam da metade do corpo
			elif not tall:
				len = int(rng.randf_range(4.0, 12.0) * (0.55 + 0.45 * room))
			var y := -rng.randi_range(0, 3)
			var lean := rng.randf_range(-0.22, 0.30)
			_blade(x, y, len, lean, tall and b > n - 7)
		return
	if k == 7 or k == 8 or k == 9:
		var spread := 7 if k == 7 else 4
		for b in (22 if k == 7 else 11):
			var x := rng.randi_range(-spread, spread)
			_blade(x, -1, rng.randi_range(4, 11 if k == 7 else 7), x * 0.07 + rng.randf_range(-0.1, 0.1), false)
		return
	for b in 11: # junco: verde-oliva, com a espiga marrom
		var x := rng.randi_range(-11, 11)
		var len := rng.randi_range(10, 24)
		var lean := rng.randf_range(-0.12, 0.16)
		for j in len:
			raw(x + roundi(lean * j), -j, LEAF[clampi(2 + j * 3 / len, 2, 5)])
		if b % 3 == 0:
			var tx := x + roundi(lean * len)
			box(tx, -len - 4, 2, 5, Color("6b3d22"))
			dot(tx, -len - 4, Color("a86a3a"))


func _blade(x: int, y: int, len: int, lean: float, seed_head: bool) -> void:
	var tint := rng.randi_range(-1, 0)
	for j in len:
		var u := float(j) / len
		var bend := lean * j + lean * 1.8 * u * u * 3.0
		var c := clampi(int(u * 4.6) + tint + (1 if x < 0 and u > 0.5 else 0), 0, 4)
		raw(x + roundi(bend), y - j, STRAW[c])
	var tip := Vector2i(x + roundi(lean * len + lean * 5.4), y - len)
	raw(tip.x, tip.y, STRAW[5 if tint == 0 else 4])
	if seed_head:
		var s := 1 if lean > 0.0 else -1
		for q: Vector2i in [Vector2i(0, 0), Vector2i(s, 1), Vector2i(0, -1), Vector2i(s, -1), Vector2i(s, -2), Vector2i(s * 2, 0)]:
			raw(tip.x + q.x, tip.y + q.y, STRAW[5] if q.y < 0 else Color("b9824a"))


## 0–3 capim da mata (lâminas largas até 30 px, a ponta dobra), 4–5 beira da mata, 6 samambaia, 7 folhagem larga; 8–9 papiro, 10
## capim verde alto do lago, 11 tufo verde.
func wild_grass(k: int) -> void:
	if k < 6:
		var tall := k < 4
		for b in (64 if tall else 34):
			var x := rng.randi_range(-15, 15)
			var room := 1.0 - pow(absf(x) / 17.0, 2.0)
			var len := int(rng.randf_range(7.0, 13.0) * (0.7 + 0.3 * room))
			if tall and b > 48:
				len = int(rng.randf_range(17.0, 26.0) * (0.72 + 0.28 * room))
			elif not tall:
				len = int(rng.randf_range(4.0, 12.0) * (0.5 + 0.5 * room))
			_leaf(x, -rng.randi_range(0, 3), len, rng.randf_range(-0.3, 0.34), FERN, 1 if b % 3 == 0 else 0, tall and b > 48)
		return
	match k:
		6: # samambaia: arcos com folíolos dos dois lados
			for a in 7:
				var side := (a - 3) / 3.0
				for j in 15:
					var u := j / 14.0
					var x := roundi(side * 13.0 * u)
					var y := -roundi(sin(u * PI * 0.72) * (17.0 - absf(side) * 7.0)) - 1
					raw(x, y, FERN[2])
					var w := int(3.0 * (1.0 - u)) + 1
					if j % 2 == 0:
						for i in range(1, w + 1):
							raw(x - i, y + i / 2, FERN[4 if side < 0.2 else 3])
							raw(x + i, y + i / 2, FERN[3 if side < 0.2 else 2])
		7: # folhas largas
			for leaf: Vector3i in [Vector3i(-8, -5, 0), Vector3i(8, -5, 1), Vector3i(-4, -10, 0), Vector3i(5, -11, 1), Vector3i(0, -5, 0)]:
				oval(leaf.x, leaf.y, 6, 4, FERN[0])
				oval(leaf.x, leaf.y, 5, 3, FERN[3 if leaf.z == 0 else 2])
				oval(leaf.x - 1, leaf.y - 1, 3, 1, FERN[4 if leaf.z == 0 else 3])
				line(leaf.x - 4, leaf.y + 1, leaf.x + 4, leaf.y - 1, FERN[1])
		8, 9: # papiro: haste lisa e o pompom de fios
			for b in 7:
				var x := -12 + b * 4 + rng.randi_range(-1, 1)
				var len := rng.randi_range(13, 23)
				var lean := rng.randf_range(-0.12, 0.12)
				for j in len:
					raw(x + roundi(lean * j), -j, LUSH[1 + j * 3 / len])
				var tip := Vector2i(x + roundi(lean * len), -len)
				for r in 9:
					var a := PI + PI * r / 8.0
					for q in range(1, 5):
						raw(tip.x + roundi(cos(a) * q), tip.y + roundi(sin(a) * q * 0.8) + (1 if q == 4 else 0), LUSH[3 if q < 3 else (5 if r < 5 else 4)])
		10:
			for b in 60:
				var x := rng.randi_range(-15, 15)
				var len := int(rng.randf_range(6.0, 13.0)) if b < 46 else rng.randi_range(14, 21)
				_leaf(x, -rng.randi_range(0, 3), len, rng.randf_range(-0.2, 0.26), LUSH, 0, b >= 46)
		11:
			for b in 20:
				var x := rng.randi_range(-7, 7)
				_leaf(x, -1, rng.randi_range(4, 10), x * 0.07, LUSH, 0, false)


## Lâmina larga (2 px no pé, 1 na ponta) que dobra para um lado.
func _leaf(x: int, y: int, len: int, lean: float, pal: Array[Color], dark: int, droop: bool) -> void:
	for j in len:
		var u := float(j) / len
		var px := x + roundi(lean * j + lean * u * u * 5.0)
		var py := y - j + (int((u - 0.75) * 10.0) if droop and u > 0.75 else 0)
		var c := clampi(int(u * 4.8) - dark, 0, 5)
		raw(px, py, pal[c])
		if u < 0.6:
			raw(px + 1, py, pal[maxi(0, c - 1)])


# ---------------------------------------------------------------- mata

func fig() -> void:
	shadow(8, 9, 40, 11, 0.5)
	soil(0, 2, 19, 5)
	for r: Vector2i in [Vector2i(-17, 4), Vector2i(17, 4), Vector2i(-9, 5), Vector2i(9, 6)]: # raízes em contraforte
		limb(r.x, r.y, r.x * 0.25, -10, 1.0, 2.6, BARK)
	limb(0, 3, -1, -22, 7.0, 4.6, BARK)
	limb(-2, -18, -22, -33, 2.8, 1.4, BARK)
	limb(1, -18, 21, -32, 2.8, 1.4, BARK)
	for x: int in [-4, 1, 4]: # sulcos do tronco
		line(x, -18, x + (1 if x > 0 else -1), 2, BARK[1])
	canopy([Vector4(-27, -29, 17, 9), Vector4(27, -28, 17, 9), Vector4(0, -28, 20, 8), Vector4(-16, -39, 20, 10), Vector4(18, -38, 20, 10), Vector4(1, -46, 22, 10)], JUNGLE, 0.03)
	for v: Vector3i in [Vector3i(-31, -21, 13), Vector3i(-13, -21, 9), Vector3i(14, -21, 11), Vector3i(33, -20, 15), Vector3i(24, -20, 7)]: # cipós
		for j in v.z:
			raw(v.x + roundi(sin(j * 0.5) * 0.8), v.y + j, JUNGLE[2 if j % 3 else 4])
	outline(JUNGLE[0])
	moss_foot(0, 4, 18, 18)


func kapok() -> void:
	shadow(10, 8, 34, 9, 0.5)
	soil(0, 2, 13, 4)
	limb(-10, 4, -1, -8, 1.0, 2.2, PALE)
	limb(11, 4, 2, -8, 1.0, 2.2, PALE)
	limb(0, 2, 1, -32, 4.0, 2.6, PALE)
	limb(1, -26, -17, -38, 1.8, 1.0, PALE)
	limb(1, -28, 19, -40, 1.8, 1.0, PALE)
	canopy([Vector4(-20, -38, 18, 7), Vector4(21, -39, 18, 7), Vector4(0, -37, 18, 6), Vector4(-9, -47, 20, 8), Vector4(12, -47, 19, 8), Vector4(2, -52, 14, 5)], JUNGLE, 0.05)
	for v: Vector3i in [Vector3i(-26, -31, 17), Vector3i(9, -31, 10), Vector3i(27, -32, 20)]:
		for j in v.z:
			raw(v.x + roundi(sin(j * 0.45) * 1.0), v.y + j, JUNGLE[2 if j % 3 else 4])
	oval(-5, -18, 3, 2, JUNGLE[2]) # orelha-de-pau e musgo no tronco
	oval(4, -11, 2, 1, Color("d9a45c"))
	outline(JUNGLE[0])
	moss_foot(0, 4, 13, 13)


func slim() -> void:
	shadow(7, 6, 25, 7, 0.46)
	soil(0, 1, 12, 4)
	limb(-4, 2, -11, -24, 2.4, 1.5, BARK)
	limb(4, 2, 9, -29, 2.4, 1.5, BARK)
	canopy([Vector4(-15, -25, 13, 8), Vector4(-8, -32, 12, 7), Vector4(12, -29, 15, 9), Vector4(8, -39, 13, 8), Vector4(0, -26, 10, 6)], JUNGLE, 0.05)
	outline(JUNGLE[0])
	moss_foot(0, 4, 12, 12)


## Folhagem e folha caída no pé, em vez da palha da savana.
func moss_foot(x: int, y: int, n: int, spread: int) -> void:
	for k in n:
		var bx := x + rng.randi_range(-spread, spread)
		_leaf(bx, y + rng.randi_range(-1, 2), rng.randi_range(3, 7), rng.randf_range(-0.3, 0.3), FERN, 0, false)
	for k in n / 2:
		var bx := x + rng.randi_range(-spread - 5, spread + 5)
		var by := y + rng.randi_range(0, 4)
		raw(bx, by, Color("a4512c"))
		raw(bx + 1, by, Color("6d3424"))


## Esconderijo de observação: ramos trançados em arco, fresta escura com a luneta, rede de camuflagem por cima.
func blind() -> void:
	shadow(9, 6, 34, 8, 0.46)
	soil(0, 2, 30, 5)
	for x in range(-28, 29):
		var top := -33 + int(pow(absf(x) / 28.0, 2.4) * 17.0)
		for y in range(top, 3):
			# Galhos em pé, cada um de um tom, amarrados por duas cintas de cipó.
			var stick := floori((x + sin(y * 0.24 + floorf(x / 9.0)) * 1.4) / 3.0)
			var part := posmod(roundi(x + sin(y * 0.24 + floorf(x / 9.0)) * 1.4), 3)
			var tone := (3 if h(stick, 1, 181) > 0.5 else 2) + (1 if part == 0 else (-1 if part == 2 else 0))
			if h(stick, y >> 2, 182) < 0.16:
				tone -= 1
			if y == -5 or y == -4:
				raw(x, y, FERN[4 if (x + y) % 3 else 2])
				continue
			if x < -14:
				tone += 1
			elif x > 15:
				tone -= 1
			raw(x, y, WOOD[clampi(tone, 0, 5)])
	box(-19, -19, 38, 7, Color("120d10")) # a fresta
	box(-19, -20, 38, 1, WOOD[1])
	box(-20, -12, 40, 2, WOOD[4])
	box(-20, -10, 40, 1, WOOD[0])
	box(-1, -17, 5, 3, STONE[1]) # luneta
	box(3, -18, 5, 5, STONE[2])
	box(8, -18, 1, 5, Color("bfe8f0"))
	for side: int in [-1, 1]:
		post(side * 27, 3, 22, 2, side * -3)
	for k in 46: # rede com folhas
		var x := rng.randi_range(-27, 27)
		var y := -34 + int(pow(absf(x) / 28.0, 2.4) * 17.0) + rng.randi_range(-1, 11)
		var tone := 4 if x < 0 else 3
		for j in rng.randi_range(2, 5):
			raw(x + j - 2, y + (j & 1), FERN[clampi(tone - (j >> 1), 0, 5)])
			raw(x + j - 2, y + 1 + (j & 1), FERN[1])
	for k in 5:
		_leaf(-24 + k * 12, -30 + absi(k - 2) * 4, rng.randi_range(7, 12), rng.randf_range(-0.5, 0.5), FERN, 0, false)
	outline()
	moss_foot(-20, 4, 9, 9)
	moss_foot(20, 4, 9, 9)


## Cupinzeiro da mata: catedral de barro cinza-avermelhado, com contrafortes, musgo no pé e luz só no alto.
func cathedral() -> void:
	shadow(13, 8, 31, 9, 0.5)
	soil(1, 3, 28, 7)
	for t: Vector4 in [Vector4(-13, -34, 6, 0), Vector4(12, -39, 6, 0), Vector4(-1, -55, 8, 1), Vector4(-20, -17, 6, 3), Vector4(21, -20, 6, 3), Vector4(6, -23, 7, 5), Vector4(-9, -14, 6, 5)]:
		for y in range(int(t.y), int(t.w) + 2):
			var f := float(y - t.y) / maxf(1.0, t.w + 1 - t.y)
			var w := t.z * (0.28 + 0.95 * pow(f, 0.62)) + (h(int(t.x), y >> 1, 171) - 0.5) * 1.8
			for i in range(-int(w), int(w) + 1):
				var u := i / maxf(1.0, w)
				var tone := 4.1 - (u + 1.0) * 1.45 + (h((int(t.x) + i) >> 1, y >> 1, 172) - 0.5) * 1.3 - f * 0.4
				if h(int(t.x) + i, y >> 3, 173) < 0.22:
					tone -= 1.1
				dot(int(t.x) + i, y, MOUND[clampi(int(tone + 0.4), 1, 5)])
	for p: Vector2i in [Vector2i(-2, -40), Vector2i(3, -31), Vector2i(-13, -21), Vector2i(12, -25), Vector2i(-3, -18), Vector2i(20, -9), Vector2i(4, -9)]:
		box(p.x, p.y, 2, 3, MOUND[0])
		dot(p.x, p.y + 3, MOUND[5])
	for k in 60: # musgo que sobe do chão
		var x := rng.randi_range(-26, 27)
		var y := rng.randi_range(-9, 4)
		if at(x, y).a > 0.78:
			raw(x, y, FERN[3 if x < 0 else 2])
			raw(x + 1, y, FERN[2])
	outline(Color("1c100e"))
	for k in 14:
		var x := rng.randi_range(-27, 29)
		var y := rng.randi_range(5, 10)
		raw(x, y, MOUND[4])
		raw(x + 1, y, MOUND[2])
		raw(x, y + 1, Color(SHADE, 0.5))
	moss_foot(-20, 5, 8, 8)
	moss_foot(21, 5, 8, 8)


## Tronco gigante caído: oco na ponta, musgo em cima e orelhas-de-pau.
func fallen() -> void:
	shadow(4, 8, 45, 7, 0.5)
	soil(0, 6, 43, 5)
	for x in range(-38, 44):
		var bow := int(sin((x + 38) * 0.05) * 2.0)
		var half := 9 - int((x + 38) / 30.0)
		for j in range(-half, half + 1):
			var u := float(j + half) / (half * 2)
			var tone := 4 if u < 0.2 else (3 if u < 0.45 else (2 if u < 0.75 else 1))
			if h(x >> 3, j, 195) < 0.3:
				tone -= 1
			raw(x, -4 + j - bow, BARK[clampi(tone, 0, 5)])
		var moss := int(h(x >> 1, 4, 196) * 6.0) + (3 if sin(x * 0.21) > 0.0 else 0)
		for j in moss:
			raw(x, -4 - half - bow + j, FERN[clampi(4 - j / 2, 2, 5)])
	oval(-38, -4, 5, 9, WOOD[3])
	oval(-38, -4, 4, 7, WOOD[1])
	oval(-37, -3, 3, 5, INK)
	limb(14, -10, 24, -27, 2.4, 1.2, BARK)
	limb(20, -20, 30, -24, 1.2, 0.6, BARK)
	limb(-12, -11, -18, -22, 1.8, 0.9, BARK)
	for p: Vector2i in [Vector2i(-24, 0), Vector2i(-20, 2), Vector2i(4, 0), Vector2i(9, 2), Vector2i(29, 0)]:
		oval(p.x, p.y, 3, 1, Color("f0c27a"))
		box(p.x - 3, p.y + 1, 7, 1, Color("9a5a34"))
	outline()
	moss_foot(-26, 7, 11, 12)
	moss_foot(4, 7, 11, 14)
	moss_foot(32, 6, 9, 10)


# ---------------------------------------------------------------- lago

## Anéis na água em volta de um pé: traços claros em passos, sem terra.
func ripple(x: int, y: int, w: int, hh: int) -> void:
	for i in range(-w, w + 1):
		var yy := roundi(sqrt(maxf(0.0, 1.0 - float(i * i) / (w * w))) * hh)
		if posmod(i + w, 9) < 6:
			raw(x + i, y + yy, Color("f2cf8a"))
			raw(x + i, y + yy + 1, Color(0.10, 0.17, 0.17, 0.6))
		if posmod(i + w, 11) < 3:
			raw(x + i, y - yy, Color("8fb0a0"))


## Árvore afogada: casca prateada, linha de lodo e o reflexo quebrado.
func snag() -> void:
	for j in 15: # reflexo
		for i in range(-3, 5):
			if (j + i / 3) % 3 != 0:
				raw(i + j / 4, 3 + j, Color(0.07, 0.12, 0.13, 0.55))
	limb(0, 2, 2, -24, 4.0, 2.4, PALE)
	limb(1, -18, -15, -38, 2.0, 0.7, PALE)
	limb(-8, -29, -21, -31, 1.2, 0.5, PALE)
	limb(2, -23, 11, -46, 1.9, 0.6, PALE)
	limb(7, -36, 22, -43, 1.2, 0.5, PALE)
	limb(3, -20, 17, -24, 1.3, 0.5, PALE)
	limb(-12, -35, -13, -45, 0.8, 0.4, PALE)
	for i in range(-4, 5):
		for j in 4:
			raw(i, 2 - j, LUSH[1 if j else 0])
	stamp(-20, -38, ["..oo.....", ".owwo....", "yywwwo...", ".owwwwwo.", "..owwwwwo", "...ooooo.", "....o.o.."], {"o": Color("2b2f33"), "w": Color("f4f1e4"), "y": Color("f0a040")}) # garça
	outline(Color("231a17"))
	ripple(0, 3, 9, 3)
	ripple(1, 4, 16, 6)


## Bote a remo amarrado: casco de tábuas visto de lado e por cima.
func boat() -> void:
	for x in range(-27, 29):
		if h(x >> 2, 1, 197) < 0.85:
			for j in range(6, 11):
				raw(x + 2, j - int(absf(x) / 12.0), Color(0.06, 0.10, 0.11, 0.5))
	for x in range(-28, 29):
		var u := absf(x) / 28.0
		var top := -5 - int(u * u * u * 7.0)
		var low := 6 - int(u * u * 6.0)
		for y in range(top, low + 1):
			var band := (y - top) / 3
			raw(x, y, PAINT[clampi(3 - band + (1 if x < -8 else 0), 0, 4)] if (y - top) % 3 != 2 else PAINT[0])
		raw(x, top, WOOD[5])
		raw(x, top + 1, WOOD[3])
	for x in range(-23, 24): # interior
		var u := absf(x) / 23.0
		for y in range(-9 - int(u * u * 2.0), -5 - int(u * u * u * 5.0)):
			raw(x, y, WOOD[1])
		raw(x, -10 - int(u * u * 2.0), WOOD[4])
	for x: int in [-11, 8]:
		box(x, -10, 5, 5, WOOD[4])
		box(x, -7, 5, 1, WOOD[2])
	for k in 34: # remo
		raw(-16 + k, -13 + k / 5, WOOD[5])
		raw(-16 + k, -12 + k / 5, WOOD[2])
	oval(20, -5, 5, 2, WOOD[4])
	outline()
	ripple(0, 4, 31, 5)


## Bebedouro de tábuas com a bomba manual, no meio do barro pisoteado.
func trough() -> void:
	for j in range(-4, 12):
		for i in range(-38, 39):
			var d := pow(i / 36.0, 2.0) + pow((j - 3) / 8.0, 2.0) + (h(i >> 1, j >> 1, 198) - 0.5) * 0.5
			if d < 1.0:
				raw(i, j, Color(EARTH[0 if d < 0.6 else 1], 0.74))
	for k in 9: # cascos
		var x := rng.randi_range(-30, 28)
		var y := rng.randi_range(6, 9)
		raw(x, y, Color(INK, 0.7))
		raw(x + 2, y, Color(INK, 0.7))
	for x in range(-25, 16):
		box(x, -11, 1, 3, WOOD[4])
		for y in range(-8, 4):
			raw(x, y, WOOD[[4, 3, 3, 1, 4, 3, 2, 1, 3, 2, 2, 0][y + 8]])
	box(-23, -10, 37, 3, Color("3f6e6c"))
	for x in range(-22, 13):
		if posmod(x * 5, 13) < 5:
			raw(x, -9, Color("ffe2a0"))
	for x: int in [-26, -6, 14]:
		box(x, -12, 3, 17, WOOD[3])
		box(x, -12, 1, 17, WOOD[5])
	# Bomba de ferro
	box(21, -26, 5, 29, STONE[1])
	box(21, -26, 2, 29, STONE[3])
	box(20, -28, 7, 3, STONE[2])
	line(26, -26, 35, -31, STONE[3])
	line(26, -25, 35, -30, STONE[1])
	box(34, -31, 2, 6, STONE[2])
	box(15, -20, 7, 3, STONE[3])
	box(14, -20, 2, 5, STONE[2])
	box(14, -14, 1, 4, Color("bfe8e0"))
	outline()
	foot_grass(-26, 6, 6, 5)
	foot_grass(24, 5, 6, 6)


## Casa de barcos na margem: tábuas, teto de palha, remos e boia na parede.
func boathouse() -> void:
	shadow(12, 7, 36, 8, 0.46)
	soil(0, 2, 34, 5)
	for x: int in [-27, -10, 10, 27]:
		limb(x, 4, x, -8, 2.0, 1.8, WOOD)
	box(-31, -9, 63, 3, WOOD[4])
	box(-31, -6, 63, 2, WOOD[1])
	for x in range(-27, 28):
		var seam := posmod(x, 5) == 0
		for y in range(-30, -9):
			raw(x, y, WOOD[0 if seam else (3 if h(floori(x / 5.0), y >> 3, 199) > 0.4 else 2)])
	box(-9, -26, 18, 17, Color("1b1214")) # porta
	box(-10, -27, 20, 1, WOOD[5])
	box(3, -22, 4, 3, Color("ffcf5a"))
	dot(4, -21, Color("fff4c0"))
	for k in 20: # remos
		raw(-22 + k / 6, -28 + k, WOOD[5])
		raw(-16 - k / 6, -28 + k, WOOD[4])
	oval(18, -20, 5, 5, Color("e8dcc0")) # boia
	oval(18, -20, 2, 2, WOOD[1])
	for q: Vector2i in [Vector2i(18, -25), Vector2i(18, -16), Vector2i(13, -21), Vector2i(22, -21)]:
		box(q.x, q.y, 2, 2, Color("c23a35"))
	for x in range(-35, 36):
		var top := -50 + int(absf(x) * 0.28)
		var low := -30 + int(h(x, 1, 192) * 4.0)
		for y in range(top, low + 1):
			var row := (y + 50) / 4
			var tone := 4.3 - (x + 35) / 26.0 + (h(x, row, 193) - 0.5) * 1.8
			if (y + 50 + (x & 1)) % 4 == 3:
				tone -= 1.3
			if y == top:
				tone += 1.0
			if y >= low - 1:
				tone -= 1.0
			dot(x, y, THATCH[clampi(int(tone), 0, 5)])
	outline()
	for x: int in [-27, 27]:
		foot_grass(x, 5, 9, 7, 7)


## Tábuas do píer sobre a água, de lado a lado da célula; faltam algumas e a água lava as da ponta.
func _deck(from: int, to: int, gaps: Array[int]) -> void:
	for x in range(from, to): # sombra na água
		for j in 6:
			if h(x >> 2, j, 201) < 0.8:
				raw(x + 2, 9 + j, Color(0.05, 0.09, 0.10, 0.5))
	for x in range(from, to):
		var plank := floori(x / 6.0)
		if plank in gaps:
			for y: int in [-6, 5]: # só as longarinas
				raw(x, y, WOOD[2])
				raw(x, y + 1, WOOD[0])
			continue
		var edge := posmod(x, 6)
		var up := int(h(plank, 0, 202) * 3.0) - 1
		for y in range(-8 + up, 8 + up):
			var tone := 3 if edge < 2 else (2 if edge < 5 else 0)
			if h(plank, y >> 2, 203) < 0.3 and edge < 5:
				tone += 1
			raw(x, y, WOOD[tone])
		raw(x, -8 + up, WOOD[4])
		raw(x, 8 + up, WOOD[1])
		raw(x, 9 + up, INK)
		if edge == 2:
			raw(x, -5 + up, INK)
			raw(x, 5 + up, INK)


func _pile(x: int, y: int, tall: int) -> void:
	post(x, y, tall, 2, 0)
	for i in range(-3, 4):
		raw(x + i, y, LUSH[1])
	raw(x - 5, y + 1, Color("f2cf8a"))
	raw(x - 4, y + 1, Color("f2cf8a"))
	raw(x + 4, y + 2, Color("8fb0a0"))
	raw(x + 5, y + 2, Color("8fb0a0"))


func pier() -> void:
	_deck(-48, 48, [2, -5])
	for x: int in [-40, -8, 24]:
		_pile(x, -8, 9)
		_pile(x, 12, 10)


func pier_end() -> void:
	_deck(-36, 48, [3])
	for x: int in [-34, 0, 32]:
		_pile(x, -8, 9)
		_pile(x, 12, 10)
	# Lampião na ponta, corda enrolada e um balde.
	post(-28, -7, 27, 1, 0)
	box(-28, -34, 8, 1, WOOD[4])
	box(-23, -33, 5, 6, INK)
	box(-22, -32, 3, 4, Color("ffcf5a"))
	dot(-21, -31, Color("fff4c0"))
	oval(-12, 1, 5, 3, STRAW[1])
	oval(-12, 0, 4, 2, STRAW[4])
	oval(-12, 0, 2, 1, STRAW[1])
	box(4, -6, 6, 6, STONE[3])
	box(4, -6, 6, 1, STONE[4])
	box(8, -5, 2, 5, STONE[1])


func pads() -> void:
	for p: Vector4i in [Vector4i(-22, -4, 8, 0), Vector4i(-6, 3, 9, 1), Vector4i(12, -5, 7, 0), Vector4i(24, 5, 8, 1), Vector4i(2, -12, 5, 0), Vector4i(-14, 11, 5, 0)]:
		var hh := p.z / 2
		oval(p.x + 1, p.y + 2, p.z, hh, Color(0.05, 0.10, 0.10, 0.5))
		oval(p.x, p.y, p.z, hh, LUSH[0])
		oval(p.x, p.y, p.z - 1, hh - 1, LUSH[3])
		oval(p.x - 1, p.y - 1, p.z - 3, maxi(1, hh - 2), LUSH[4])
		for i in p.z: # o corte da folha
			raw(p.x + i, p.y + i / 3, Color(0.13, 0.24, 0.24))
		if p.w == 1:
			oval(p.x - 2, p.y - 3, 3, 2, Color("d86a86"))
			oval(p.x - 2, p.y - 4, 2, 2, Color("ffb3bd"))
			dot(p.x - 2, p.y - 4, Color("fff2b0"))


# ---------------------------------------------------------------- marcos do resto da savana

func baobab() -> void:
	shadow(14, 9, 33, 10, 0.44)
	soil(0, 3, 24, 6)
	for r: Vector2i in [Vector2i(-21, 5), Vector2i(21, 5), Vector2i(-9, 7), Vector2i(10, 7)]:
		limb(r.x, r.y, r.x * 0.45, -6, 1.2, 3.4, FLESH)
	for y in range(-33, 5):
		var u := float(y + 33) / 38.0
		var w := 10.0 + sin(u * PI * 0.85) * 5.0 + u * 2.0
		for i in range(-int(w), int(w) + 1):
			var v := (i + w) / (w * 2.0)
			var tone := 4.6 - v * 3.6 + (h(i >> 1, y >> 3, 211) - 0.5) * 1.5
			if h(i, y >> 4, 212) < 0.14:
				tone -= 1.3
			raw(i, y, FLESH[clampi(int(tone), 0, 5)])
	for b: Array in [[-8, -31, -27, -43, 3.0], [-3, -32, -10, -50, 2.6], [4, -32, 12, -51, 2.6], [9, -31, 29, -42, 3.0]]:
		limb(b[0], b[1], b[2], b[3], b[4], 1.0, FLESH)
	limb(-20, -39, -36, -40, 1.4, 0.7, FLESH)
	limb(21, -38, 37, -37, 1.4, 0.7, FLESH)
	canopy([Vector4(-34, -43, 11, 4), Vector4(-24, -48, 11, 4), Vector4(-9, -53, 11, 4), Vector4(13, -54, 11, 3), Vector4(28, -47, 11, 4), Vector4(37, -40, 9, 4)], LEAF, 0.06)
	oval(2, -13, 3, 5, FLESH[0]) # oco
	outline(Color("2a1a17"))
	foot_grass(0, 5, 18, 22)


func tent() -> void:
	shadow(12, 7, 36, 8, 0.44)
	soil(0, 3, 33, 5)
	for side: int in [-1, 1]: # espias e estacas
		line(side * 22, -12, side * 38, 5, STRAW[4])
		box(side * 38 - 1, 3, 2, 4, WOOD[2])
	for y in range(-34, 4):
		var u := float(y + 34) / 38.0
		var w := int(3.0 + u * 24.0 + sin(u * PI) * -2.0)
		for x in range(-w - 6, w + 1):
			var front := x > -w * 0.2 - 4.0 + u * 2.0
			var tone := (3 if x < w * 0.45 else 2) if front else 4
			if (x + y * 2) % 13 == 0:
				tone -= 1
			raw(x, y, CANVAS[clampi(tone, 0, 5)])
	for y in range(-22, 4): # abertura
		var w := int((y + 22) * 0.42)
		for x in range(6 - w, 7 + w):
			raw(x, y, Color("1b1216") if absi(x - 6) < w - 1 else CANVAS[5])
	line(-6, -35, 0, -35, WOOD[5])
	box(0, -39, 1, 5, WOOD[4])
	stamp(1, -39, ["rrrr", "rrr.", "rr.."], {"r": Color("cf3a35")})
	box(-22, -4, 9, 7, WOOD[3]) # caixote
	box(-22, -4, 9, 1, WOOD[5])
	line(-22, -3, -14, 2, WOOD[1])
	outline()
	foot_grass(-24, 5, 8, 8)
	foot_grass(24, 5, 8, 8)


## Jipe do parque largado: listras de zebra, pneu murcho, estepe e bagageiro.
func jeep() -> void:
	shadow(9, 7, 40, 7, 0.5)
	soil(0, 5, 38, 4)
	for x in range(-34, 36): # carroceria
		var top := -17 if x > 4 else -18
		if x > 30:
			top = -15
		for y in range(top, 0):
			var stripe := posmod(x + int(sin(y * 0.55) * 2.0) + y / 3, 9) < 3
			var c := (ZEBRA[0] if stripe else ZEBRA[3 if y < -9 else 2])
			if y == top:
				c = ZEBRA[1] if stripe else ZEBRA[4]
			raw(x, y, c)
	box(-34, -3, 70, 3, STONE[0])
	for side: int in [-20, 21]:
		oval(side, 0, 8, 7, INK)
		oval(side, 1, 6, 6, Color("2d2628"))
		oval(side, 1, 3, 3, STONE[3])
		dot(side - 1, 0, STONE[4])
	box(14, 6, 15, 2, Color("2d2628")) # o da frente murchou
	# Cabine aberta: para-brisa, capota de lona e bancos.
	box(-24, -25, 9, 8, Color("7a4a2c"))
	box(-9, -25, 8, 8, Color("7a4a2c"))
	box(-24, -25, 9, 1, Color("b27644"))
	box(-9, -25, 8, 1, Color("b27644"))
	for x: int in [-31, -14, 5]:
		box(x, -36, 2, 19, STONE[2])
	line(7, -34, 11, -18, STONE[3])
	line(8, -34, 12, -18, Color("9fc7c4"))
	for x in range(-34, 10):
		box(x, -39 + int(sin(x * 0.3)), 1, 4, CANVAS[4 if x < -10 else 3])
		raw(x, -35 + int(sin(x * 0.3)), CANVAS[1])
	box(-28, -45, 14, 6, WOOD[3]) # bagagem
	box(-28, -45, 14, 1, WOOD[5])
	box(-12, -43, 12, 4, Color("4f6a3a"))
	box(33, -12, 3, 4, Color("fff0b8"))
	box(35, -5, 3, 3, STONE[2])
	oval(-36, -11, 3, 6, INK)
	oval(-36, -11, 2, 4, STONE[1])
	outline()
	foot_grass(-24, 7, 9, 9, 8)
	foot_grass(4, 7, 6, 10, 6)
	foot_grass(30, 7, 9, 8, 8)


## Cata-vento de puxar água: torre de ferro em treliça e a roda de pás.
func windpump() -> void:
	shadow(16, 7, 24, 7, 0.4)
	for x: int in [-13, 13]:
		soil(x, 2, 7, 3)
	for side: int in [-1, 1]:
		limb(side * 13, 3, side * 3, -38, 1.3, 1.0, STONE)
	for k in 4:
		var y0 := 1 - k * 10
		var w0 := 13 - k * 2.4
		line(-int(w0), y0, int(w0 - 2.4), y0 - 10, STONE[1])
		line(int(w0), y0, -int(w0 - 2.4), y0 - 10, STONE[3])
		line(-int(w0 - 2.4), y0 - 10, int(w0 - 2.4), y0 - 10, STONE[2])
	line(0, -36, 0, 3, STONE[4])
	for k in 14: # pás
		var a := TAU * k / 14.0
		for r in range(4, 16):
			for q in range(0, 3 if r > 8 else 2):
				var b := a + q * 0.10
				raw(roundi(cos(b) * r), -42 + roundi(sin(b) * r), ZEBRA[4 if k in [7, 8, 9, 10] else (3 if k > 4 else 2)])
	oval(0, -42, 2, 2, STONE[1])
	dot(-1, -43, STONE[4])
	line(2, -42, 23, -45, STONE[2])
	polygon(0, 0, PackedVector2Array([Vector2(21, -51), Vector2(33, -53), Vector2(33, -40), Vector2(21, -42)]), Color("b8452f"))
	line(21, -51, 33, -53, Color("e27a4c"))
	outline()
	foot_grass(-13, 4, 8, 7)
	foot_grass(13, 4, 8, 7)


## Penhasquinho de matacões equilibrados.
func kopje() -> void:
	shadow(12, 9, 38, 9, 0.46)
	soil(0, 5, 37, 6)
	for r: Vector4i in [Vector4i(-19, -6, 17, 13), Vector4i(18, -4, 19, 11), Vector4i(-2, -24, 17, 12), Vector4i(16, -23, 10, 8), Vector4i(2, -43, 12, 8), Vector4i(-4, 3, 13, 6)]:
		for j in range(-r.w, r.w + 1):
			for i in range(-r.z, r.z + 1):
				var u := float(i) / r.z
				var v := float(j) / r.w
				if absf(u) * 0.35 + absf(v) * 0.35 + (u * u + v * v) * 0.68 > 1.0 + (h(i >> 1, j >> 1, r.x + 90) - 0.5) * 0.10:
					continue
				var tone := 2.5 - u * 1.2 - v * 1.7 + (h((r.x + i) >> 2, (r.y + j) >> 1, 221) - 0.5) * 1.1
				if absf(v - 0.25 - u * 0.2) < 0.07:
					tone -= 1.2
				if v > 0.72:
					tone = 0.4
				raw(r.x + i, r.y + j, STONE[clampi(int(tone), 0, 4)])
			for i: int in [-r.z, r.z]:
				if at(r.x + i, r.y + j).a > 0.78:
					raw(r.x + i, r.y + j, STONE[0])
	for k in 16: # líquen
		var x := rng.randi_range(-30, 30)
		var y := rng.randi_range(-46, -4)
		if at(x, y) == STONE[3] or at(x, y) == STONE[4]:
			box(x, y, 3, 1, Color("c9a23c"))
	outline()
	foot_grass(-26, 8, 10, 10, 8)
	foot_grass(4, 10, 8, 12)
	foot_grass(30, 7, 9, 9, 8)


func signpost() -> void:
	shadow(9, 4, 15, 4, 0.4)
	soil(0, 1, 8, 3)
	post(0, 2, 29, 2, 1)
	for y in range(-27, -15): # tábua em seta
		var tip := 6 - absi(y + 21)
		for x in range(-15, 15 + tip):
			raw(x, y, WOOD[5 if y == -27 else (1 if y == -16 else (4 if h(x >> 3, y, 231) > 0.4 else 3))])
	for p: Vector2i in [Vector2i(-6, -23), Vector2i(-3, -25), Vector2i(0, -25), Vector2i(3, -23)]: # pegada
		box(p.x, p.y, 2, 2, WOOD[0])
	oval(-1, -19, 3, 2, WOOD[0])
	outline()
	foot_grass(0, 3, 8, 7, 7)


func campfire() -> void:
	soil(0, 1, 18, 7)
	oval(0, 1, 9, 4, Color("241a1c"))
	for k in 12:
		var a := TAU * k / 12.0
		var p := Vector2i(roundi(cos(a) * 12.0), 1 + roundi(sin(a) * 5.5))
		box(p.x - 2, p.y - 2, 5, 4, INK)
		box(p.x - 1, p.y - 2, 3, 2, STONE[4 if p.x < 4 else 3])
		box(p.x - 1, p.y, 3, 1, STONE[1])
	for k in 17:
		raw(-8 + k, 3 - k / 4, BARK[3])
		raw(-8 + k, 4 - k / 4, BARK[0])
		raw(-7 + k, -1 + k / 4, BARK[2])
	for q: Vector2i in [Vector2i(-2, 1), Vector2i(2, 2), Vector2i(0, 0), Vector2i(4, 0)]:
		box(q.x, q.y, 2, 1, Color("ff8a3c"))
	for side: int in [-15, 15]: # espeto e chaleira
		limb(side, 4, side, -15, 1.0, 0.8, WOOD)
	line(-16, -14, 16, -14, WOOD[4])
	box(-3, -13, 7, 6, INK)
	box(-2, -12, 5, 4, STONE[1])
	box(-2, -12, 2, 2, STONE[3])
	foot_grass(-19, 6, 5, 4)
	foot_grass(20, 6, 5, 4)


## Costelas enormes meio enterradas, em arco.
func ribs() -> void:
	soil(0, 3, 40, 7)
	for k in 7:
		var x := -33 + k * 10
		var tall := [13, 20, 25, 26, 23, 17, 11][k] as int
		for j in tall:
			var bow := roundi(sin(float(j) / tall * PI * 0.6) * 9.0)
			for i in 3:
				raw(x + bow + i, 3 - j, BONE[3 - i])
			raw(x + bow - 1, 3 - j, INK)
			raw(x + bow + 3, 3 - j, INK)
		for j in 12:
			raw(x + 5 + j, 5 + j / 3, Color(SHADE, 0.42))
			raw(x + 6 + j, 5 + j / 3, Color(SHADE, 0.42))
	for x in range(-30, 38): # espinha
		if posmod(x, 7) < 5:
			box(x, 5, 1, 3, BONE[2 if posmod(x, 7) else 1])
			raw(x, 5, BONE[3])
			raw(x, 8, INK)
	foot_grass(-30, 8, 8, 8)
	foot_grass(4, 10, 8, 16)
	foot_grass(34, 8, 7, 6)


# ---------------------------------------------------------------- cercas que a manada derrubou

## Lascas claras espalhadas, com a sombra de 1 px embaixo.
func _splinters(n: int, w: int, y0: int, y1: int) -> void:
	for k in n:
		var x := rng.randi_range(-w, w)
		var y := rng.randi_range(y0, y1)
		var len := rng.randi_range(2, 5)
		var up := rng.randi_range(-1, 1)
		for i in len:
			raw(x + i, y + i * up / 2 + 1, Color(SHADE, 0.5))
			raw(x + i, y + i * up / 2, WOOD[5 if i < len / 2 else 4])


## Varão deitado, torto, com as pontas estilhaçadas.
func _fallen_rail(x0: int, y0: int, x1: int, y1: int) -> void:
	var n := maxi(1, absi(x1 - x0))
	for k in n + 1:
		var x := x0 + signi(x1 - x0) * k
		var y := roundi(lerpf(y0, y1, float(k) / n))
		raw(x, y + 3, Color(SHADE, 0.5))
		raw(x, y, WOOD[5] if h(x >> 2, y0, 241) > 0.4 else WOOD[4])
		raw(x, y + 1, WOOD[3])
		raw(x, y + 2, WOOD[0])
	for e: Vector2i in [Vector2i(x0, y0), Vector2i(x1, y1)]:
		raw(e.x, e.y - 1, WOOD[5])
		raw(e.x, e.y, WOOD[5])


func _stub(x: int, y: int, tall: int, lean: int) -> void:
	for j in 5:
		raw(x + 2 + j, y + 1 + j / 2, Color(SHADE, 0.45))
	post(x, y, tall, 2, lean)
	raw(x + lean - 1, y - tall - 1, WOOD[5])
	raw(x + lean - 1, y - tall - 2, WOOD[4])
	raw(x + lean + 1, y - tall - 1, WOOD[4])
	for i in range(-3, 4):
		raw(x + i, y + 1, Color(EARTH[3], 0.76))


## O chão que a manada abriu por cima da cerca: terra revolvida e cascos.
func _trampled(w: int, y0: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(-w, w + 1):
			var edge := maxf(absf(x) / w, absf(y - (y0 + y1) * 0.5) / ((y1 - y0) * 0.5))
			if edge + (h(x >> 1, y >> 1, 242) - 0.5) * 0.7 < 0.92 and h(x >> 2, y >> 1, 243) < 0.8:
				raw(x, y, Color(EARTH[1 if h(x >> 2, y >> 2, 244) < 0.5 else 2], 0.66))
	for k in w / 5:
		var x := rng.randi_range(-w + 4, w - 6)
		var y := rng.randi_range(y0 + 3, y1 - 3)
		for i: int in [0, 1, 3, 4]:
			raw(x + i, y, Color(INK, 0.6))
			raw(x + i, y + 1, Color(INK, 0.6))


func wreck() -> void:
	_trampled(46, -13, 14)
	_fallen_rail(-46, -7, -9, -2)
	_fallen_rail(-30, 6, 8, 11)
	_fallen_rail(3, -9, 41, -4)
	_fallen_rail(16, 9, 45, 3)
	_fallen_rail(-6, 3, 20, -1)
	_stub(-36, 1, 7, -1)
	_stub(12, 2, 5, 1)
	_stub(37, 1, 8, 2)
	# Mourão arrancado, deitado, com a ponta de terra.
	for k in 19:
		for j in 5:
			raw(-22 + k, -4 + j + k / 5, WOOD[[5, 4, 3, 2, 0][j]])
		raw(-22 + k, 1 + k / 5, Color(SHADE, 0.5))
	oval(-23, -2, 3, 3, EARTH[1])
	oval(-24, -3, 1, 1, EARTH[3])
	_splinters(17, 42, -11, 13)
	foot_grass(-40, 5, 4, 4, 5)
	foot_grass(42, 6, 4, 4, 5)


func wreck_side() -> void:
	for k in 25:
		for i in range(-9, 11):
			if h(k + i, k >> 1, 245) < 0.72:
				raw(k + i, 4 - k * 20 / 24 + i / 3, Color(EARTH[1 if i < 3 else 2], 0.66))
	_fallen_rail(-8, 3, 16, -9)
	_fallen_rail(6, 5, 33, -10)
	_fallen_rail(10, -13, 27, -18)
	_stub(0, 1, 6, -1)
	_stub(25, -19, 5, 1)
	_splinters(9, 14, -8, 7)
	foot_grass(0, 3, 4, 4, 5)


func wreck_end() -> void:
	_trampled(11, -5, 7)
	_stub(0, 1, 6, 1)
	_fallen_rail(4, 4, 19, 7)
	_splinters(6, 11, -4, 7)
	foot_grass(0, 4, 4, 5, 5)


# ---------------------------------------------------------------- peças da caça

## safari_hunt.png, células de 32 × 32 com o pé em (16, 27):
## linha 0: isca (0 inteira; uma fruta a menos por célula até a 6, só migalhas; as três últimas depois da poeira); 4 Safari Ball; 5 isca e 6 pedra (ícones 16 × 16 no canto);
## linha 1: moita que mexe, 6 quadros de 48 × 40 (pé em (24, 36)), nas linhas 1 e 2;
## linha 3: poeira, 6 quadros; 6 e 7 pegada de casco (16 direções no shader não: duas metades soltas).
func hunt() -> void:
	atlas = Image.create(288, 160, false, Image.FORMAT_RGBA8)
	clip = Rect2i(-16, -27, 32, 32)
	for k in 7: # quatro na linha 0 e três depois da poeira
		origin = Vector2i(k * 32 + 16, 27) if k < 4 else Vector2i(192 + (k - 4) * 32 + 16, 72 + 27)
		rng.seed = 7480
		bait(k)
	clip = Rect2i(0, 0, 16, 16)
	origin = Vector2i(128, 0)
	icon_ball()
	origin = Vector2i(144, 0)
	icon_bait()
	origin = Vector2i(160, 0)
	icon_rock()
	clip = Rect2i(-24, -36, 48, 40)
	for f in 6:
		rng.seed = 7500 # as mesmas lâminas em todos os quadros: só o balanço muda
		origin = Vector2i(f * 48 + 24, 32 + 36)
		rustle(f)
	clip = Rect2i(-16, -16, 32, 32)
	for f in 6:
		origin = Vector2i(f * 32 + 16, 72 + 16)
		dust(f)
	clip = Rect2i(-24, -24, 48, 48)
	for f in 3:
		origin = Vector2i(f * 48 + 24, 108 + 24)
		bird(f)
	clip = Rect2i(-8, -8, 16, 16)
	for f in 4: # tábua que voa da cerca derrubada, quatro giros
		origin = Vector2i(144 + f * 16 + 8, 108 + 8)
		var d: Vector2 = [Vector2(6, 0), Vector2(4, 4), Vector2(0, 6), Vector2(-4, 4)][f]
		limb(-d.x, -d.y, d.x, d.y, 1.3, 1.0, WOOD)
		raw(int(d.x), int(d.y), WOOD[5])
		outline()
	atlas.save_png("res://assets/maps/safari_hunt.png")


## Monte de frutas sobre folhas largas, com o chão pisado em volta.
func bait(k: int) -> void:
	const F: Array[Color] = [Color("4a1220"), Color("8f1f2c"), Color("cf3a35"), Color("f0704a"), Color("ffc09a")]
	const G: Array[Color] = [Color("1f3a1f"), Color("3a6a2c"), Color("66993a"), Color("a5cc5a")]
	soil(0, 1, 13, 4)
	for side: int in [-1, 1]:
		for j in 12: # folhas de bananeira
			var y := -int(sin(j * 0.27) * 3.0)
			for i in range(-2, 3):
				raw(side * j, y + i + 1, G[2 if i < 0 else (3 if i == 0 else 1)])
	outline(G[0])
	var fruit: Array[Vector2i] = [Vector2i(-6, -2), Vector2i(6, -2), Vector2i(0, -1), Vector2i(-3, -6), Vector2i(4, -6), Vector2i(0, -10)]
	for i in fruit.size() - k:
		var p := fruit[i]
		oval(p.x, p.y, 4, 4, F[0])
		oval(p.x, p.y, 3, 3, F[1 if i % 2 == 0 else 2])
		oval(p.x - 1, p.y - 1, 2, 2, F[2 if i % 2 == 0 else 3])
		dot(p.x - 1, p.y - 2, F[4])
		dot(p.x + 1, p.y - 4, G[1])
		dot(p.x + 2, p.y - 5, G[2])
	if k > 0: # migalhas e caroços
		for c in k * 4:
			raw(rng.randi_range(-14, 14), rng.randi_range(1, 4), F[3] if c % 2 == 0 else BONE[3])


func icon_ball() -> void:
	const G: Array[Color] = [Color("26401f"), Color("4a7a31"), Color("7fae45"), Color("c3dd7e")]
	oval(8, 8, 7, 7, INK)
	oval(8, 8, 6, 6, G[1])
	oval(7, 6, 4, 3, G[2])
	box(5, 4, 2, 1, G[3])
	for p: Vector2i in [Vector2i(10, 4), Vector2i(11, 5), Vector2i(4, 7), Vector2i(8, 3), Vector2i(12, 7)]: # camuflagem
		box(p.x, p.y, 2, 1, Color("b08a4a"))
	for y in range(9, 15):
		for x in range(2, 15):
			if at(x, y) == G[1] or at(x, y) == G[2]:
				raw(x, y, Color("e9e2cc") if x < 10 else Color("b9ab8c"))
	box(2, 8, 13, 1, INK)
	box(6, 6, 5, 5, INK)
	box(7, 7, 3, 3, Color("fff8e2"))


func icon_bait() -> void:
	const F: Array[Color] = [Color("8f1f2c"), Color("cf3a35"), Color("f0704a"), Color("ffc09a")]
	for p: Vector2i in [Vector2i(5, 10), Vector2i(11, 10), Vector2i(8, 6)]:
		oval(p.x, p.y, 4, 4, INK)
	for p: Vector2i in [Vector2i(5, 10), Vector2i(11, 10), Vector2i(8, 6)]:
		oval(p.x, p.y, 3, 3, F[1])
		oval(p.x - 1, p.y - 1, 1, 1, F[2])
		dot(p.x - 1, p.y - 2, F[3])
		dot(p.x + 1, p.y + 2, F[0])
	line(8, 3, 10, 0, Color("4a7a31"))
	box(10, 1, 4, 2, Color("7fae45"))


func icon_rock() -> void:
	polygon(0, 0, PackedVector2Array([Vector2(3, 14), Vector2(1, 9), Vector2(4, 4), Vector2(9, 1.5), Vector2(14, 5), Vector2(15, 11), Vector2(12, 14.6)]), INK)
	polygon(0, 0, PackedVector2Array([Vector2(4, 13), Vector2(2.4, 9), Vector2(5, 5), Vector2(9, 3), Vector2(13, 6), Vector2(14, 11), Vector2(11, 13.4)]), STONE[2])
	polygon(0, 0, PackedVector2Array([Vector2(3, 9), Vector2(5, 5), Vector2(9, 3), Vector2(8, 7), Vector2(5, 10)]), STONE[4])
	polygon(0, 0, PackedVector2Array([Vector2(9, 3), Vector2(13, 6), Vector2(12, 9), Vector2(8, 7)]), STONE[3])
	line(8, 8, 10, 12, STONE[1])


## Moita em que o raro se esconde: abre e fecha, joga palha para o alto e mostra dois olhos nos quadros abertos.
func rustle(f: int) -> void:
	var push := [0, 3, 5, 2, -4, -2][f] as int
	var open := [0, 2, 4, 3, 2, 1][f] as int
	soil(0, 0, 21, 4)
	if open >= 2: # o vão escuro com os olhos
		oval(0, -9, 6 + open, 6, Color("2c1a10"))
		for side: int in [-1, 1]:
			box(side * 4 - 1, -12, 3, 3, Color("fff7d8"))
			box(side * 4 + (0 if push > 0 else -1), -11, 2, 2, INK)
	for b in 78:
		var x := rng.randi_range(-20, 20)
		var room := 1.0 - pow(absf(x) / 23.0, 2.0)
		var len := int(rng.randf_range(13.0, 30.0) * (0.55 + 0.45 * room))
		var y := rng.randi_range(-2, 2)
		var away := (1 if x >= 0 else -1) * open
		var bright := rng.randf() < 0.5
		if absi(x) < 5 + open and open >= 2:
			len = mini(len, 7)
		for j in len:
			var u := float(j) / len
			var c := clampi(int(u * 5.4), 0, 5)
			var px := x + roundi((push * 1.1 + away * 1.7) * u * u + x * 0.012 * j)
			raw(px, y - j, (STRAW[c] if not bright else [Color("4b4a1c"), Color("6f7426"), Color("a3a634"), Color("d6d34e"), Color("f4ee86"), Color("fffbd0")][c]))
	if open >= 2: # lâminas da frente, que quebram o vão
		for k in 9:
			var x := -8 + k * 2 + (f + k) % 2
			for j in 4 + int(h(k, f, 88) * 5.0):
				raw(x + (j * (k - 4)) / 9, 1 - j, STRAW[clampi(j / 2 + 1, 0, 4)])
	outline(Color("2c1d10"))
	for k in 11: # palha arrancada
		var a := k * 2.399 + f * 0.5
		var r := 9.0 + float((k * 7 + f * 5) % 17)
		var x := int(cos(a) * r)
		var y := -17 - int(absf(sin(a)) * r)
		if f > 0:
			raw(x, y, STRAW[5])
			raw(x + (1 if k % 2 == 0 else 0), y + 1, STRAW[4])
			raw(x + (2 if k % 2 == 0 else 0), y + (1 if k % 2 == 0 else 2), STRAW[3])


## Poeira: bola de torrões que cresce, fura e some (alfa cheio, em planos: o pontilhado é que rareia).
func dust(f: int) -> void:
	const D: Array[Color] = [Color("8a5c3a"), Color("b58352"), Color("d6aa74"), Color("f0d2a0")]
	var r := [5, 8, 11, 13, 14, 15][f] as int
	for j in range(-r, r + 1):
		for i in range(-r, r + 1):
			var d := sqrt(float(i * i) + float(j * j) * 1.5) / r
			var n := h((i + 40) >> 2, (j + 40 + f * 2) >> 2, 97)
			if d + (n - 0.5) * 0.7 > 0.92:
				continue
			var keep := [1.1, 1.0, 0.82, 0.6, 0.38, 0.2][f] as float
			if bayer(i + 16, j + 16) > keep + (0.25 if n > 0.6 else 0.0):
				continue
			var lit := -float(i) / r * 0.7 - float(j) / r + n
			raw(i, j, D[clampi(int(1.6 + lit * 1.5), 0, 3)])


## Codorna que levanta voo da moita: 3 quadros.
func bird(f: int) -> void:
	var pal := {"o": Color("2a1a14"), "b": Color("7a5232"), "c": Color("b98a56"), "w": Color("fff0cc"), "y": Color("f0a040")}
	var body: Array[String] = [
		"...........ooo...",
		"..........owwoo..",
		"ooo.oooooobbwoyyo",
		"obbobbbbbbbbboo..",
		".oobcccccccco....",
		"...owwwwwwoo.....",
		"....oooooo......."]
	var wing: Array[String]
	match f:
		0:
			wing = ["..oo......", ".occo.....", ".owcco....", "..owcco...", "..owccco..", "...owccco.", "....obccco", ".....obbbo"]
			stamp(-8, -3, body, pal)
			stamp(-7, -10, wing, pal)
			stamp(-1, -10, wing, pal)
		1:
			wing = ["ooooo.....", "owwccooo..", ".oowcccbo.", "...oobbbo."]
			stamp(-3, -5, wing, pal)
			stamp(-8, -3, body, pal)
			stamp(-10, -4, wing, pal)
		2:
			wing = [".....obbbo", "....occcbo", "...occcbo.", "..owcbo...", ".owcco....", ".owoo.....", "..o......."]
			stamp(-8, -3, body, pal)
			stamp(-7, 0, wing, pal)
