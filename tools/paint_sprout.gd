extends "res://tools/paint_victory.gd"

## Atlas da Torre Sprout (plano 2026-12-24-johto, J1): assets/maps/sprout.png, células de 96 × 80 px de arte com o pé em
## (48, 58), em 4 colunas, na ordem de SproutArt.Piece, e o pilar central em assets/maps/sprout_pillar.png. As mesmas regras do
## atlas da Estrada Vitória, de onde vêm os utensílios: luz do noroeste, alfa < 0,78 é chão, 0,85 é lâmpada.
## Gerar com godot --headless --script tools/paint_sprout.gd e reimportar.
const CEDAR: Array[Color] = [Color("1c100c"), Color("3a2016"), Color("5c3520"), Color("7f4d2c"), Color("a56c3e"), Color("cd955a")]
const DARKWOOD: Array[Color] = [Color("120b0c"), Color("251617"), Color("3b2420"), Color("54352a"), Color("744c38"), Color("99694c")]
const BRONZE: Array[Color] = [Color("14201c"), Color("26403a"), Color("3f6354"), Color("5f8a6c"), Color("93b489"), Color("d3e0ae")]
const PAPER: Array[Color] = [Color("5a3a26"), Color("94683f"), Color("c89a62"), Color("e6c78c"), Color("f6e6b8"), Color("fffbe2")]
const LEAF: Array[Color] = [Color("12241a"), Color("1f4527"), Color("336b30"), Color("549440"), Color("86bf55"), Color("c4e684")]
const ROOT: Array[Color] = [Color("1d1410"), Color("3a2a1c"), Color("5b4429"), Color("7f633a"), Color("a78a50"), Color("d1b777")]
const RED: Array[Color] = [Color("2b0b0f"), Color("571519"), Color("842722"), Color("ad402d"), Color("d0683f"), Color("ed9c5e")]
const GRANITE: Array[Color] = [Color("1d1b20"), Color("38353b"), Color("565258"), Color("787275"), Color("9d9690"), Color("c6beb0")]
const LAMP: Array[Color] = [Color("c8702a"), Color("eda04a"), Color("ffd07a"), Color("fff0b4")]


func _initialize() -> void:
	var jobs: Array[Callable] = [beam.bind(0), beam.bind(1), bell_stand.bind(0), bell_stand.bind(-1),
		bell_stand.bind(1), andon, altar, screen,
		monk, root_burst, shrine, taiko,
		loose_bell, loose_barrel, loose_owl, pillar_foot,
		cushions, ash_bowl, sprouts_low, broken_boards, lantern_low, scrolls, tea, talismans, straw_mat, leaves_low, sutra_box, bell_rope]
	atlas = Image.create(W * 4, H * ceili(jobs.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in jobs.size():
		rng.seed = 7100 + i
		origin = Vector2i((i % 4) * W + 48, (i / 4) * H + 58)
		jobs[i].call()
	var err := atlas.save_png("res://assets/maps/sprout.png")
	pillar()
	quit(err)


## Tábuas que a peça deslocou: lascas claras, frestas e pó. O chão aqui é assoalho, não terra.
func splint(w: int, hh: int, n := 7) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh) + (h(i >> 2, j >> 1, 84) - 0.5) * 0.6
			if d < 0.9 and bayer(i, j) > d * 0.9 and at(i, j + 1).a < 0.1:
				raw(i, 1 + j, Color(DARKWOOD[1], 0.62))
	for k in n:
		var x := rng.randi_range(-w, w - 8)
		var y := rng.randi_range(-1, hh)
		var m := rng.randi_range(5, 11)
		for i in m:
			raw(x + i, y, Color(CEDAR[4 if i < m - 2 else 3], 0.76))
			raw(x + i, y + 1, Color(CEDAR[1], 0.76))


## Corda torcida de palha (shimenawa) com as tiras de papel.
func rope(x: int, y: int, w: int, strips := 2) -> void:
	for i in w:
		var sag := roundi(sin(PI * i / maxf(1.0, w - 1)) * 2.0)
		for j in 3:
			var tone := 4 if j == 0 else (3 if j == 1 else 1)
			if (i + j) % 4 == 0:
				tone = 1
			raw(x + i, y + sag + j, STRAW[tone])
	for k in strips:
		var sx := x + roundi(w * (k + 1.0) / (strips + 1.0)) - 1
		for j in 7:
			for i in 3:
				raw(sx + i + (1 if j / 2 % 2 == 1 else 0), y + 4 + j, PAPER[5 if i < 2 else 3])


## Viga: poste grosso de cedro num pé de granito, corda e talismã. `vine`: a trepadeira subiu por ele.
func beam(vine: int) -> void:
	splint(24, 7)
	shadow(9, 3, 25, 6)
	block(-13, 4, 26, 5, 4, GRANITE)
	part(PackedVector2Array([Vector2(-8, -48), Vector2(8, -48), Vector2(9, -4), Vector2(-9, -4)]), CEDAR, 0, true, 0.06)
	for y in range(-46, -4): # veio
		for x in [-3, 3]:
			if h(x, y >> 2, 91) < 0.62:
				raw(x + (1 if h(x, y >> 3, 92) < 0.4 else 0), y, CEDAR[1 if x > 0 else 2])
	block(-13, -47, 26, 5, 3, DARKWOOD) # capitel
	block(-10, -41, 20, 3, 0, DARKWOOD, -1)
	rope(-11, -27, 22)
	box(-9, -9, 18, 2, IRON[2])
	box(-9, -9, 6, 1, IRON[4])
	if vine == 1:
		for y in range(-46, 2):
			var x := roundi(sin(y * 0.24) * 8.0)
			raw(x, y, LEAF[2])
			raw(x + 1, y, LEAF[1])
			if y % 6 == 0:
				leaf(x + (3 if x >= 0 else -3), y, 1 if x >= 0 else -1, 4)
		sprout(-13, 3, 9)
	outline()


func leaf(x: int, y: int, dir: int, n: int) -> void:
	for i in n + 1:
		var w := roundi(sin(PI * (i + 0.6) / (n + 1.0)) * n * 0.45)
		for j in range(-w, w + 1):
			raw(x + i * dir, y + j - i / 3, LEAF[5 if j == -w else (4 if j < 0 else (3 if j < w else 2))])


## Broto de Bellsprout: talo fino e duas folhas.
func sprout(x: int, y: int, tall: int) -> void:
	for j in tall:
		raw(x + (1 if j > tall / 2 else 0), y - j, LEAF[3])
		raw(x + 1 + (1 if j > tall / 2 else 0), y - j, LEAF[1])
	leaf(x + 1, y - tall, 1, 5)
	leaf(x, y - tall, -1, 5)


## Bronze: perfil de sino, com a faixa de botões e o disco do badalo. `lean`: px que a boca corre para o lado.
func bronze_bell(x: int, y: int, k: float, lean: int) -> void:
	var pts := PackedVector2Array()
	var prof: Array[Vector2] = [Vector2(3, -20), Vector2(7, -18), Vector2(8.5, -13), Vector2(9.2, -6), Vector2(11, 0), Vector2(11, 2)]
	for p in prof:
		pts.append(Vector2(x + p.x * k + lean * (p.y + 20.0) / 20.0, y + p.y * k))
	for i in range(prof.size() - 1, -1, -1):
		pts.append(Vector2(x - prof[i].x * k + lean * (prof[i].y + 20.0) / 20.0, y + prof[i].y * k))
	part(pts, BRONZE, 0, true, 0.14)
	for i in range(-7, 8):
		var lx := roundi(x + i * k + lean * 0.35)
		raw(lx, roundi(y - 13 * k), BRONZE[1])
		if i % 3 == 0:
			raw(lx, roundi(y - 15.5 * k), BRONZE[5])
		raw(roundi(x + i * k * 1.1 + lean * 0.8), roundi(y - 5 * k), BRONZE[1])
	part(disc(x + lean * 0.65, y - 2 * k, 2.2 * k, 2.0 * k), GOLD)


## Sino no cavalete, três quadros: parado e pendendo para cada lado.
func bell_stand(lean: int) -> void:
	splint(34, 8)
	shadow(8, 3, 34, 7)
	for s in [-1, 1]:
		block(s * 24 - 7, 4, 14, 3, 2, GRANITE)
		part(PackedVector2Array([Vector2(s * 21 - 3, -45), Vector2(s * 21 + 3, -45), Vector2(s * 24 + 3, 2), Vector2(s * 24 - 3, 2)]), RED, 0, true, 0.1)
	part(rect(-25, -36, 50, 4), RED, -1)
	part(PackedVector2Array([Vector2(-32, -49), Vector2(-26, -47), Vector2(26, -47), Vector2(32, -49), Vector2(30, -43), Vector2(-30, -43)]), DARKWOOD, 1)
	line(-31, -50, -25, -48, GOLD[4])
	line(31, -50, 25, -48, GOLD[3])
	line(0, -32, lean, -28, IRON[4])
	bronze_bell(0, -9, 1.0, lean * 6)
	outline()


## Andon: lanterna de papel no pé laqueado. A folha é a lâmpada (alfa 0,85).
func andon() -> void:
	splint(16, 5, 4)
	shadow(6, 3, 17, 5)
	block(-9, 4, 18, 3, 3, DARKWOOD)
	part(rect(-2, -14, 5, 15), DARKWOOD)
	block(-9, -13, 18, 3, 2, DARKWOOD)
	part(rect(-8, -36, 16, 21), PAPER, 0)
	for y in range(-35, -16):
		for x in range(-7, 8):
			var d := absf(x) / 8.0 + absf(y + 25) / 14.0
			raw(x, y, Color(LAMP[3 if d < 0.42 else (2 if d < 0.8 else (1 if d < 1.2 else 0))], 0.85))
	for x in [-8, 0, 7]:
		line(x, -36, x, -16, DARKWOOD[1])
	line(-8, -26, 7, -26, DARKWOOD[1])
	# broto pintado no papel
	line(-4, -19, -4, -23, RED[2])
	line(-6, -23, -3, -24, RED[2])
	block(-10, -36, 20, 3, 3, DARKWOOD)
	part(rect(-1, -45, 3, 4), GOLD)
	outline()


## Altar de incenso: mesa laqueada com o queimador, varetas acesas e oferendas.
func altar() -> void:
	splint(38, 8)
	shadow(9, 3, 39, 7)
	for s in [-1, 1]:
		part(PackedVector2Array([Vector2(s * 27 - 4, -10), Vector2(s * 27 + 4, -10), Vector2(s * 29 + 4, 4), Vector2(s * 29 - 3, 4)]), RED, -1)
	part(rect(-26, -8, 52, 7), RED, -2)
	block(-33, -8, 66, 6, 7, RED)
	for x in range(-30, 31, 6):
		raw(x, -11, GOLD[3])
		raw(x + 1, -11, GOLD[2])
	part(PackedVector2Array([Vector2(-9, -30), Vector2(10, -30), Vector2(12, -24), Vector2(8, -17), Vector2(-7, -17), Vector2(-11, -24)]), BRONZE)
	part(rect(-11, -32, 23, 3), BRONZE, 1)
	for k in 3: # varetas
		var x := -5 + k * 5
		line(x, -33, x + k - 1, -43, STRAW[2])
		raw(x + k - 1, -44, Color(LAMP[0], 0.85))
		raw(x + k - 1, -45, Color(LAMP[2], 0.85))
	for s in [-1, 1]:
		part(rect(s * 24 - 2, -26, 4, 10), PAPER)
		raw(s * 24, -28, Color(LAMP[3], 0.85))
		raw(s * 24, -27, Color(LAMP[1], 0.85))
	part(disc(-16, -19, 2.6, 2.4), RED, 1)
	part(disc(-13, -18, 2.2, 2.2), LEAF)
	part(disc(17, -18, 2.8, 2.2), GOLD)
	outline()


## Biombo de quatro folhas: a torre entre nuvens de ouro e um Bellsprout a nanquim.
func screen() -> void:
	splint(42, 6)
	shadow(6, 3, 43, 6)
	for k in 4:
		var x := -40 + k * 20
		var up := k % 2 * 4
		part(PackedVector2Array([Vector2(x, -42 + up), Vector2(x + 20, -46 + up + (4 - up) * 2 - 4), Vector2(x + 20, 4 - (4 - up)), Vector2(x, 4 - up)]), DARKWOOD)
		for i in range(2, 18):
			var slope := roundi(float(i) / 20.0 * (4 - up * 2))
			for y in range(-39 + up, 0 - up):
				var yy := y - (slope if k % 2 == 0 else slope)
				var n := sin(i * 0.35 + k * 1.7) * 3.0 + cos(y * 0.4)
				var c := PAPER[3 if k % 2 == 0 else 2]
				if y > -12 and y < -4 + n:
					c = GOLD[3 if (i + y) % 3 > 0 else 2]
				if y < -31 + n:
					c = GOLD[4 if (i + y) % 4 > 0 else 3]
				raw(x + i, yy, c)
	# desenho a tinta: o broto na folha 2 e 3
	for j in 20:
		raw(-8 + roundi(sin(j * 0.3) * 2.0), -10 - j, LEAF[1])
		raw(-7 + roundi(sin(j * 0.3) * 2.0), -10 - j, LEAF[2])
	part(disc(-8, -32, 4.5, 4.0), GOLD, 1)
	leaf(-5, -17, 1, 5)
	leaf(-9, -20, -1, 4)
	for k in 4: # a torre
		box(9 - (3 - k) , -14 - k * 5, 9 + (3 - k) * 2, 1, RED[2])
		box(11, -13 - k * 5, 5, 4, RED[1])
	outline()


## Monge de granito com cabeça de Bellsprout e avental vermelho.
func monk() -> void:
	splint(24, 7)
	shadow(9, 3, 25, 6)
	block(-15, 4, 30, 5, 4, GRANITE)
	part(PackedVector2Array([Vector2(-8, -27), Vector2(8, -27), Vector2(13, -5), Vector2(-13, -5)]), GRANITE)
	part(PackedVector2Array([Vector2(-7, -24), Vector2(7, -24), Vector2(6, -10), Vector2(0, -7), Vector2(-6, -10)]), RED, 1)
	part(PackedVector2Array([Vector2(-9, -25), Vector2(-14, -14), Vector2(-1, -14), Vector2(-3, -19)]), GRANITE, 0)
	part(PackedVector2Array([Vector2(9, -25), Vector2(14, -14), Vector2(1, -14), Vector2(3, -19)]), GRANITE, -1)
	part(disc(0, -35, 9.5, 8.5), GRANITE)
	part(disc(0, -29, 4.0, 3.2), GRANITE, -1)
	raw(-4, -36, INK)
	raw(-4, -35, INK)
	raw(4, -36, INK)
	raw(4, -35, INK)
	box(-2, -29, 4, 2, INK)
	line(0, -43, 1, -47, GRANITE[3])
	line(1, -47, 4, -48, GRANITE[4])
	for x in range(-12, 13, 3): # musgo
		if h(x, 1, 95) < 0.6:
			raw(x, -6, LEAF[3])
			raw(x + 1, -5, LEAF[2])
	outline()


## Raiz que rompeu o assoalho: arcos grossos, tábuas de pé e brotos.
func root_burst() -> void:
	splint(42, 11, 12)
	shadow(8, 4, 42, 9)
	for k in 5: # tábuas arrancadas
		var x := -34 + k * 17
		part(PackedVector2Array([Vector2(x, 3), Vector2(x - 5 + k * 2, -11 - k % 2 * 6), Vector2(x + 2 + k * 2, -14 - k % 3 * 4), Vector2(x + 7, 3)]), CEDAR, -1)
	for arc in [Vector4(-38, 2, -2, 22), Vector4(-8, 4, 36, 32), Vector4(6, 5, 24, 13)]:
		var a: Vector4 = arc
		for k in 61:
			var t := k / 60.0
			var x := lerpf(a.x, a.z, t)
			var y := a.y - sin(PI * t) * a.w
			var r := 5.4 - absf(t - 0.5) * 3.4
			for j in range(-6, 7):
				if absf(j) > r:
					continue
				for i in 2:
					raw(roundi(x) + i, roundi(y) + j, ROOT[4 if j < -r + 1.4 else (3 if j < 0 else (2 if j < r - 1.2 else 1))])
			if k % 7 == 3:
				raw(roundi(x), roundi(y), ROOT[1])
				raw(roundi(x) + 1, roundi(y) + 1, ROOT[1])
	sprout(-20, -19, 13)
	sprout(15, -27, 11)
	sprout(30, -13, 7)
	outline()


## Oratório: telhado curvo, portas abertas e o espelho dentro.
func shrine() -> void:
	splint(34, 7)
	shadow(9, 3, 35, 7)
	block(-26, 4, 52, 6, 4, GRANITE)
	part(rect(-20, -28, 40, 23), DARKWOOD)
	part(rect(-11, -26, 22, 20), RED, -2)
	part(disc(0, -16, 5.4, 5.4), GOLD, 1)
	part(disc(0, -16, 3.2, 3.2), PAPER, 1)
	for s in [-1, 1]:
		part(PackedVector2Array([Vector2(s * 12, -26), Vector2(s * 21, -24), Vector2(s * 21, -4), Vector2(s * 12, -6)]), RED)
		raw(s * 14, -15, GOLD[4])
	part(PackedVector2Array([Vector2(-34, -29), Vector2(-24, -34), Vector2(-12, -46), Vector2(12, -46), Vector2(24, -34), Vector2(34, -29), Vector2(24, -27), Vector2(-24, -27)]), GRANITE, -1)
	for x in range(-26, 27, 5):
		line(x, -30, roundi(x * 0.45), -44, GRANITE[1])
	part(rect(-14, -49, 28, 4), GRANITE, 1)
	rope(-18, -27, 36, 3)
	outline()


## Taiko no suporte: o couro de frente, com o redemoinho.
func taiko() -> void:
	splint(28, 7)
	shadow(8, 3, 29, 6)
	for s in [-1, 1]:
		part(PackedVector2Array([Vector2(s * 9, -8), Vector2(s * 15, -8), Vector2(s * 21, 4), Vector2(s * 14, 4)]), DARKWOOD)
	part(rect(-18, -7, 36, 4), DARKWOOD, 1)
	part(disc(0, -25, 20, 19), RED)
	part(disc(-1, -25, 15.5, 15), PAPER, 0, true, 0.04)
	for a in 24:
		var p := Vector2.from_angle(TAU * a / 24.0) * 17.5
		raw(roundi(p.x), -25 + roundi(p.y), GOLD[4])
	for arm in 3:
		for k in 16:
			var p := Vector2.from_angle(TAU * arm / 3.0 + k * 0.17) * (1.5 + k * 0.6)
			for i in maxi(1, 4 - k / 4):
				raw(-1 + roundi(p.x) + i, -25 + roundi(p.y), INK)
	outline()


## Sino de bronze caído, de pé no chão, com a boca lascada: pesado, desliza.
func loose_bell() -> void:
	shadow(6, 1, 26, 7)
	bronze_bell(0, -1, 1.65, 0)
	part(rect(-4, -40, 8, 6), BRONZE, 0)
	box(-1, -39, 3, 3, INK)
	line(-15, 2, -9, 2, INK)
	line(6, -20, 3, -8, BRONZE[0])
	line(3, -8, 7, 1, BRONZE[0])
	outline(INK, 5)


## Barril de incenso: aduelas, cintas de corda e o selo do broto.
func loose_barrel() -> void:
	shadow(6, 1, 24, 7)
	part(PackedVector2Array([Vector2(-14, -30), Vector2(14, -30), Vector2(18, -15), Vector2(15, 3), Vector2(-15, 3), Vector2(-18, -15)]), CEDAR)
	for x in [-10, -4, 3, 9]:
		line(x, -29, roundi(x * 1.2), -15, CEDAR[1])
		line(roundi(x * 1.2), -15, x, 2, CEDAR[1])
	for y in [-25, -4]:
		for i in range(-17, 18):
			if at(i, y).a > 0.78:
				raw(i, y, STRAW[1 if i % 4 == 0 else 4])
				raw(i, y + 1, STRAW[2])
	part(disc(0, -31, 14, 4.5), DARKWOOD, 1)
	part(disc(0, -32, 10, 2.6), GRANITE, 0)
	box(-6, -34, 3, 2, Color(LAMP[1], 0.85))
	box(2, -33, 4, 1, Color(LAMP[0], 0.85))
	part(disc(0, -14, 6.5, 6.5), PAPER)
	line(0, -11, 0, -16, RED[2])
	line(-3, -17, 0, -16, RED[2])
	line(3, -17, 0, -16, RED[2])
	outline(INK, 5)


## Coruja entalhada: estátua de Hoothoot em madeira clara, sobre roda de toco.
func loose_owl() -> void:
	shadow(6, 1, 24, 7)
	block(-15, 4, 30, 6, 4, DARKWOOD)
	part(disc(0, -19, 14.5, 14.5), CEDAR)
	part(disc(0, -11, 8.0, 7.5), PAPER, -1)
	for y in range(-15, -4, 3):
		for x in range(-6, 7, 4):
			raw(x + (y % 2), y, PAPER[1])
			raw(x + 1 + (y % 2), y, PAPER[1])
	for s in [-1, 1]:
		part(disc(s * 6, -24, 5.6, 5.6), PAPER, 1)
		part(disc(s * 6, -24, 3.2, 3.2), RED)
		raw(s * 6 - 1, -25, PAPER[5])
		part(PackedVector2Array([Vector2(s * 5, -31), Vector2(s * 14, -38), Vector2(s * 12, -27)]), DARKWOOD, 1)
		line(s * 13, -20, s * 11, -8, CEDAR[1])
	part(PackedVector2Array([Vector2(-2, -22), Vector2(3, -22), Vector2(0, -16)]), GOLD)
	outline(INK, 5)


## Pé do pilar: anel de granito, corda grossa e raízes. O tronco é outro desenho (pillar) por cima.
func pillar_foot() -> void:
	splint(46, 13, 10)
	shadow(3, 4, 47, 12)
	part(disc(0, -4, 34, 13), GRANITE, -1)
	part(disc(0, -7, 33, 12), GRANITE)
	part(disc(0, -9, 27, 9.5), DARKWOOD)
	for a in 9:
		var ang := PI * (a + 0.3) / 9.0
		var x := cos(ang) * 25.0
		var y := -8.0 + sin(ang) * 9.0
		for k in 13: # raízes que abraçam a pedra
			var q := Vector2(x, y) + Vector2(cos(ang) * 1.3, sin(ang) * 0.75 + 0.3) * k
			var r := 3.0 - k * 0.17
			for j in range(-2, 3):
				if absf(j) < r:
					raw(roundi(q.x) + j, roundi(q.y), ROOT[4 if j < 0 else (3 if j == 0 else 2)])
	outline()


func pillar() -> void:
	atlas = Image.create(144, 101, false, Image.FORMAT_RGBA8)
	origin = Vector2i(72, 100)
	clip = Rect2i(-72, -100, 144, 101)
	rng.seed = 7200
	for y in range(-100, 1):
		var u := -y / 100.0
		var w := 22.0 - sin(u * PI * 0.8) * 3.0 + maxf(0.0, 0.10 - u) * 60.0
		var bend := sin(u * 2.4) * 2.0
		for x in range(-34, 35):
			var q := (x - bend) / w
			if absf(q) > 1.0:
				continue
			var lit := 4 if q < -0.88 else (3 if q < -0.35 else (2 if q < 0.45 else 1))
			var grain := h(roundi(q * 13.0), y >> 3, 96)
			if grain < 0.22:
				lit -= 1
			elif grain > 0.9:
				lit += 1
			if absf(q) > 0.95 and q > 0.0:
				lit = 0
			# torção do tronco vivo
			if fposmod(q * 5.0 + u * 7.0 + sin(u * 9.0) * 0.4, 1.6) < 0.16:
				lit = maxi(0, lit - 1)
			raw(x, y, CEDAR[clampi(lit, 0, 5)])
	rope(-23, -36, 46, 0)
	rope(-24, -33, 48, 4)
	for y in range(-98, 0): # trepadeira
		var x := roundi(sin(y * 0.11 + 1.0) * 18.0)
		if y > -92:
			raw(x, y, LEAF[3])
			raw(x + 1, y, LEAF[1])
			if y % 9 == 0:
				leaf(x + (2 if x > 0 else -2), y, 1 if x > 0 else -1, 6)
	outline(INK, 1)
	# o alto some na penumbra, em pontilhado
	for y in range(-100, -76):
		for x in range(-72, 72):
			var fade := (y + 100) / 24.0
			if at(x, y).a > 0.0 and bayer(x, y) > fade:
				raw(x, y, Color.TRANSPARENT)
	atlas.save_png("res://assets/maps/sprout_pillar.png")


# ---------------------------------------------------------------- rente ao chão

## Vira chão: nada aqui tem volume para a profundidade.
func low() -> void:
	for y in range(-58, 22):
		for x in range(-48, 48):
			if at(x, y).a > 0.77:
				raw(x, y, Color(at(x, y), 0.77))


func cushions() -> void:
	for k in 2:
		var x := -22 + k * 34
		var y := -4 + k * 7
		shadow(x + 3, y + 5, 15, 5, 0.4)
		part(disc(x, y, 13, 7), CLOTH if k == 0 else RED, 0)
		part(disc(x, y - 1, 2, 1.2), GOLD)
		for s in [-1, 1]:
			raw(x + s * 13, y + 2, GOLD[3])
			raw(x + s * 14, y + 3, GOLD[2])
	low()


func ash_bowl() -> void:
	shadow(3, 3, 14, 5, 0.4)
	part(disc(0, 0, 11, 6), BRONZE)
	part(disc(0, -1, 8.5, 4), GRANITE, 1)
	for k in 4:
		line(-4 + k * 3, -2, -6 + k * 4, -9, STRAW[3])
	low()


func sprouts_low() -> void:
	for k in 3:
		for i in range(-20, 21):
			raw(i + k * 3, -4 + k * 5, Color(INK, 0.74))
	sprout(-13, 3, 8)
	sprout(2, 0, 10)
	sprout(14, 6, 7)
	low()


func broken_boards() -> void:
	shadow(4, 3, 32, 8, 0.4)
	for k in 5:
		var a := rng.randf_range(-0.6, 0.6)
		var c := Vector2(rng.randi_range(-14, 14), rng.randi_range(-7, 7))
		var d := Vector2.from_angle(a) * rng.randi_range(12, 19)
		var n := Vector2(0, 2.6)
		part(PackedVector2Array([c - d - n, c + d - n, c + d * 0.9, c + d + n, c - d + n, c - d * 0.92]), CEDAR if k % 2 == 0 else DARKWOOD, 0)
	low()


func lantern_low() -> void:
	shadow(4, 5, 20, 6, 0.4)
	part(PackedVector2Array([Vector2(-14, -7), Vector2(10, -10), Vector2(14, -2), Vector2(11, 6), Vector2(-12, 7), Vector2(-16, 0)]), PAPER, -1)
	for x in range(-11, 12, 4):
		line(x, -8, x + 2, 6, PAPER[1])
	box(-18, -4, 4, 9, DARKWOOD[2])
	box(12, -7, 4, 11, DARKWOOD[2])
	box(-4, -4, 7, 6, INK)
	low()


func scrolls() -> void:
	shadow(2, 4, 24, 6, 0.4)
	part(PackedVector2Array([Vector2(-20, -5), Vector2(12, -8), Vector2(14, 4), Vector2(-18, 7)]), PAPER, 1, true, 0.02)
	for k in 5:
		line(-14 + k * 5, -4, -13 + k * 5, 4 - k % 2 * 3, INK)
	part(rect(-23, -7, 4, 15), RED)
	part(rect(12, -10, 4, 15), RED)
	part(rect(-2, 10, 22, 4), PAPER)
	box(7, 10, 2, 4, RED[3])
	low()


func tea() -> void:
	shadow(2, 4, 22, 7, 0.4)
	part(PackedVector2Array([Vector2(-20, -6), Vector2(16, -8), Vector2(20, 7), Vector2(-16, 9)]), DARKWOOD, 1)
	part(disc(-7, -2, 6, 4.6), GRANITE, -1)
	line(-1, -3, 4, -6, GRANITE[3])
	part(disc(9, 1, 3.2, 2.4), PAPER)
	raw(9, 0, LEAF[3])
	part(disc(4, 5, 2.8, 2.0), PAPER)
	low()


func talismans() -> void:
	for k in 5:
		var x := rng.randi_range(-22, 18)
		var y := rng.randi_range(-10, 8)
		shadow(x + 3, y + 4, 5, 2, 0.35)
		part(PackedVector2Array([Vector2(x, y), Vector2(x + 5, y - 1 + k % 3), Vector2(x + 6, y + 8), Vector2(x + 1, y + 9)]), PAPER, 1, true, 0.0)
		line(x + 3, y + 2, x + 3, y + 7, RED[3])
	low()


func straw_mat() -> void:
	shadow(2, 6, 32, 8, 0.4)
	for j in range(-10, 9):
		for i in range(-28, 29):
			if absi(i) == 28 and j % 2 == 0:
				continue
			raw(i, j, STRAW[(4 if (j + 20) % 3 == 0 else 3) - (1 if (i + j / 3 * 5 + 60) % 11 == 0 else 0)])
	for s in [-20, 20]:
		line(s, -10, s, 8, RED[2])
	low()


func leaves_low() -> void:
	for k in 11:
		var x := rng.randi_range(-30, 30)
		var y := rng.randi_range(-12, 10)
		leaf(x, y, -1 if k % 2 == 0 else 1, 3 + k % 3)
	low()


func sutra_box() -> void:
	shadow(3, 5, 19, 5, 0.4)
	part(PackedVector2Array([Vector2(-14, -4), Vector2(14, -4), Vector2(14, 6), Vector2(-14, 6)]), DARKWOOD, 1)
	part(PackedVector2Array([Vector2(-14, -10), Vector2(14, -10), Vector2(14, -4), Vector2(-14, -4)]), RED)
	box(-2, -8, 4, 11, GOLD[3])
	low()


func bell_rope() -> void:
	shadow(3, 3, 30, 13, 0.3)
	for k in 420:
		var a := k * 0.03
		var r := 5.0 + k * 0.037
		var p := Vector2(cos(a) * r * 1.4, sin(a) * r * 0.7)
		for j in 3:
			raw(roundi(p.x), roundi(p.y) + j, STRAW[4 if j == 0 else (3 if k % 9 > 2 else 1)] if j < 2 else STRAW[1])
	low()
