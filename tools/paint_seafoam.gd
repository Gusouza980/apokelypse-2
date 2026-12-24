extends "res://tools/pixel_painter.gd"

## Atlas das Ilhas Espuma (plano 2026-12-22-kanto-mapas-secretos, S3v): assets/maps/seafoam.png, células de 96 × 80 px de arte
## com o pé em (48, 58), em 4 colunas, na ordem de SeafoamArt.Piece: as altas, as de chão (com as duas barragens de gelo e
## pedra que fecham o canal; centro no pé) e quatro quadros da água que salta quando a pedra cai. A luz vem sempre do noroeste:
## variante espelhada é desenhada de novo, não virada. O segundo número de cada peça é a semente dela (não muda com a ordem).
## O que tem alfa < 0,78 é chão (sombra, gelo rente, areia revolvida) e não encobre ninguém.
## Gerar com godot --headless --script tools/paint_seafoam.gd e reimportar.
const W := 96
const H := 80
const INK := Color("0e0d14")
const SHADE := Color(0.03, 0.05, 0.10)
const ROCK: Array[Color] = [Color("17151e"), Color("2b2833"), Color("443f4a"), Color("635b63"), Color("8c827f"), Color("b6aba0")]
const ICE: Array[Color] = [Color("2c5464"), Color("4a7c8f"), Color("6fa3b4"), Color("9ccad6"), Color("cdebf0"), Color("f6ffff")]
const WOOD: Array[Color] = [Color("1d1210"), Color("38231b"), Color("573828"), Color("7b5238"), Color("a3734b"), Color("c99d6b")]
const GRANITE: Array[Color] = [Color("2b2624"), Color("50473f"), Color("7a6d5e"), Color("a39380"), Color("c9b99f"), Color("ebdfc6")]
const CORAL: Array[Color] = [Color("4d1a30"), Color("862f45"), Color("bf4f59"), Color("e98070"), Color("ffb99a")]
const PLUM: Array[Color] = [Color("2c1d3d"), Color("4d3364"), Color("77518c"), Color("a77db3"), Color("d9b4d8")]
const KELP: Array[Color] = [Color("14211a"), Color("233a28"), Color("3a5a35"), Color("5e7e42"), Color("93a75a")]
const IRON: Array[Color] = [Color("17191f"), Color("2e323b"), Color("4d525c"), Color("777d84"), Color("a9aca9")]
const RUST: Array[Color] = [Color("4a2418"), Color("80401f"), Color("b76b30")]
const SAIL: Array[Color] = [Color("564f4c"), Color("857c72"), Color("b3a994"), Color("ddd5bd"), Color("f6f1de")]
const SEA: Array[Color] = [Color("071521"), Color("0b2230"), Color("103341"), Color("1f515d"), Color("528e92")]
const FOAM := Color("e3f6f1")


func _initialize() -> void:
	var jobs: Array[Array] = [
		[columns, 0], [steps, 1], [ice_column, 2], [pendants, 3], [prow, 4], [ribs, 5], [mast, 6], [coral, 7], [anchor, 8], [boulder, 9],
		[organ, 30], [columns_b, 31], [stack, 32], [steps_b, 33], [toppled, 34], [ice_pair, 35], [pendants_b, 36], [stern, 37], [hull, 38],
		[gorgon, 39], [brain, 40], [clam, 41], [skull, 42], [whale_ribs, 43],
		[shells, 10], [pool, 11], [shards, 12], [planks, 13], [kelp, 14], [fallen, 15], [dam_across, 16], [dam_down, 17],
		[slabs, 50], [slabs_b, 51], [coral_bed, 52], [foam_heap, 53], [bones, 54], [net, 55],
		[splash.bind(0), 18], [splash.bind(1), 19], [splash.bind(2), 20], [splash.bind(3), 21]]
	atlas = Image.create(W * 4, H * ceili(jobs.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in jobs.size():
		rng.seed = 8300 + int(jobs[i][1])
		origin = Vector2i((i % 4) * W + 48, (i / 4) * H + 58)
		(jobs[i][0] as Callable).call()
	quit(atlas.save_png("res://assets/maps/seafoam.png"))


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


## Contorno escuro de 1 px em volta do volume; não desce abaixo do pé, onde a peça entra no chão.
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


## Sombra de contato, chapada, borda pontilhada, puxada para a direita e para baixo.
func shadow(x: int, y: int, w: int, hh: int, a := 0.46) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh) + (h((x + i) >> 2, (y + j) >> 1, 41) - 0.5) * 0.3
			if d < 1.0 - bayer(x + i, y + j) * 0.34 and at(x + i, y + j).a < 0.1:
				raw(x + i, y + j, Color(SHADE, a))


## Gelo rente ao chão que sobe pela base da peça: mancha irregular, beira branca ao norte e trincas que saem dela.
func skirt(x: int, y: int, w: int, hh: int, cracks := 5) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh) + (h((x + i) >> 2, (y + j) >> 1, 47) - 0.5) * 0.5
			if d > 1.0:
				continue
			var tone := 2 if h((x + i + (y + j) * 2) >> 2, 0, 48) < 0.6 else 3
			if d > 0.80:
				tone = 4 if j < 0 else 1
			raw(x + i, y + j, Color(ICE[tone], 0.74))
	for k in cracks:
		var a := TAU * (k + rng.randf() * 0.7) / cracks
		var px := x + cos(a) * w * 0.4
		var py := y + sin(a) * hh * 0.4
		for s in int(w * rng.randf_range(0.25, 0.62)):
			px += cos(a)
			py += sin(a) * maxf(0.45, float(hh) / w * 1.6)
			if s % 4 == 3:
				a += rng.randf_range(-0.9, 0.9)
			raw(int(px), int(py), Color(ICE[5], 0.74))
			raw(int(px), int(py) + 1, Color(ICE[0], 0.70))


## Areia preta amontoada no pé.
func sand(x: int, y: int, w: int, hh: int) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			var d := float(i * i) / (w * w) + float(j * j) / (hh * hh) + (h((x + i) >> 1, (y + j) >> 1, 49) - 0.5) * 0.6
			if d < 1.0:
				raw(x + i, y + j, Color(ROCK[1 if d < 0.5 else 2], 0.74))


## Lascas e pedaços de coluna no chão.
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


## Coluna de basalto: prisma de três faces, juntas quebradas e a cabeça hexagonal clara. `cap`: gelo no topo.
func prism(x: int, foot: int, half: int, tall: int, cap := false, key := 0) -> void:
	for j in tall:
		var y := foot - j
		for i in range(-half, half + 1):
			var u := float(i + half) / (half * 2)
			var tone := 4 if u < 0.12 else (3 if u < 0.42 else (2 if u < 0.76 else 1))
			var joint := (j + key * 5 + int(h(x, key, 50) * 6)) % 11
			if joint == 0:
				tone = maxi(0, tone - 2)
			elif joint == 1:
				tone = mini(5, tone + 1)
			if j < 5:
				tone = maxi(0, tone - 1)
			if h((x + i) >> 1, y >> 2, 51) < 0.12:
				tone = maxi(0, tone - 1)
			raw(x + i, y, ROCK[tone])
	# Cabeça: hexágono achatado, com a face clara, a quina da frente e a junta escura embaixo dela.
	var top := foot - tall
	var pal := ICE if cap else ROCK
	for j in range(-3, 4):
		var wide := half - maxi(0, absi(j) - 1) * 2 + (1 if absi(j) == 3 else 0)
		for i in range(-wide, wide + 1):
			var tone := 4
			if j == -3 or i == -wide:
				tone = 5
			elif j == 3 or i >= wide - 1:
				tone = 3
			elif h((x + i) >> 1, (top + j) >> 1, 53) < 0.18:
				tone = 3
			raw(x + i, top + j, pal[tone])
	for i in range(-half + 1, half):
		if at(x + i, top + 4 - maxi(0, absi(i) - half + 3)).a > 0.78:
			raw(x + i, top + 4 - maxi(0, absi(i) - half + 3), ROCK[1])
	for y in range(foot - tall + 2, foot + 1):
		raw(x + half + 1, y, INK)
		raw(x - half - 1, y, INK)
	if cap:
		for i in range(-half, half + 1, 2):
			icicle(x + i, top + 4 - absi(i) / 3, int(h(x + i, key, 52) * 9.0))


## Só pende de alguma coisa: sobe até achar a peça, ou não nasce.
func icicle(x: int, y: int, n: int) -> void:
	for k in 9:
		if at(x, y).a > 0.78:
			break
		y -= 1
		if k == 8:
			return
	for j in n:
		raw(x, y + j, ICE[5 if j < n / 2 else 4])
		if j < n / 2:
			raw(x + 1, y + j, ICE[2])


## Cracas e limo na faixa que a maré molha.
func barnacles(x0: int, x1: int, y0: int, y1: int, n: int) -> void:
	for k in n:
		var x := rng.randi_range(x0, x1)
		var y := rng.randi_range(y0, y1)
		if at(x, y).a > 0.78 and at(x + 1, y + 1).a > 0.78:
			raw(x, y, SAIL[4])
			raw(x + 1, y, SAIL[2])
			raw(x, y + 1, SAIL[1])


func columns() -> void:
	shadow(8, 4, 38, 9)
	sand(0, 2, 34, 6)
	var set_a: Array[Vector4i] = [Vector4i(-14, -9, 4, 36), Vector4i(-5, -11, 5, 45), Vector4i(5, -10, 4, 38), Vector4i(14, -8, 4, 27),
		Vector4i(-22, -5, 4, 24), Vector4i(-13, -4, 4, 29), Vector4i(-3, -4, 5, 33), Vector4i(7, -4, 4, 25), Vector4i(16, -3, 4, 17), Vector4i(24, -4, 3, 10),
		Vector4i(-26, 1, 3, 8), Vector4i(-18, 1, 4, 15), Vector4i(-8, 2, 4, 20), Vector4i(1, 2, 4, 13), Vector4i(11, 2, 4, 9)]
	for k in set_a.size():
		var c := set_a[k]
		prism(c.x, c.y, c.z, c.w, k in [1, 2, 6], k)
	outline()
	barnacles(-26, 26, -8, 1, 26)
	chips(9, 38, 3, 9)


## Escada de colunas baixas: dá para ler o hexágono de cada cabeça.
func steps() -> void:
	shadow(8, 4, 40, 8)
	sand(0, 2, 36, 6)
	var set_b: Array[Vector4i] = [Vector4i(-20, -8, 5, 9), Vector4i(-9, -9, 5, 15), Vector4i(2, -9, 5, 22), Vector4i(13, -8, 5, 14), Vector4i(24, -7, 4, 7),
		Vector4i(-26, -2, 5, 5), Vector4i(-14, -3, 5, 8), Vector4i(-3, -3, 5, 12), Vector4i(8, -3, 5, 9), Vector4i(19, -2, 5, 6),
		Vector4i(-19, 3, 4, 3), Vector4i(-8, 3, 5, 5), Vector4i(3, 3, 5, 6), Vector4i(14, 3, 4, 3)]
	for k in set_b.size():
		var c := set_b[k]
		prism(c.x, c.y, c.z, c.w, k == 2, k)
	outline(INK, 5)
	barnacles(-28, 28, -4, 3, 18)
	chips(8, 40, 4, 10)
	# Estrela-do-mar no degrau.
	for p: Vector2i in [Vector2i(0, 0), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, -1), Vector2i(-2, 1), Vector2i(2, 1), Vector2i(0, -2), Vector2i(-1, 1), Vector2i(1, 1)]:
		raw(-3 + p.x, -15 + p.y, CORAL[3] if p.y < 1 else CORAL[2])


## Coluna de gelo que desceu do teto e encontrou o chão: caneluras, pé largo que escorre, miolo de basalto.
func ice_column() -> void:
	shadow(9, 4, 28, 7)
	skirt(0, 3, 33, 9, 7)
	for y in range(-54, 4):
		var f := float(y + 54) / 57.0
		var half := 9.0 - 3.6 * sin(f * PI * 0.9) + pow(f, 5.0) * 14.0
		half += sin(y * 0.5) * 0.7
		for i in range(-int(half), int(half) + 1):
			if y < -54 + int(h(i >> 1, 9, 59) * 11.0) + absi(i):
				continue # alto quebrado
			var u := float(i) / half
			var flute := sin(u * 7.5 + sin(y * 0.09) * 0.8)
			var tone := 3.1 - u * 1.5 + flute * 1.2 + (h(i >> 1, y >> 3, 54) - 0.5) * 0.8
			var c := ICE[clampi(int(tone), 0, 5)]
			if absf(u + 0.05) < 0.34 and f > 0.16 and f < 0.88 and h(i >> 1, y >> 2, 55) < 0.75:
				c = c.lerp(ROCK[2], 0.42) # a pedra lá dentro
			raw(i, y, c)
	for k in 9: # escorridos no pé
		var x := -20 + k * 5
		for j in range(0, 6 + rng.randi_range(0, 4)):
			raw(x + j / 3, -3 + j, ICE[4 if x < 4 else 2])
	for k in 5:
		icicle(-5 + k * 2, -36 + absi(k - 2) * 3, 5 + k % 3 * 2)
	outline(Color("14303d"))


## Pingentes que se soltaram do teto e cravaram de ponta: largos e quebrados em cima, finos no chão, com a cratera em volta.
func pendants() -> void:
	shadow(8, 4, 30, 7)
	skirt(-2, 2, 34, 9, 11)
	for p: Array in [[-15, -4, -23, -39, 7.0], [16, -3, 27, -33, 6.0], [3, 1, 1, -52, 9.0], [-24, 3, -34, -15, 4.0]]:
		var a := Vector2(p[0], p[1])
		var z := Vector2(p[2], p[3])
		var n := int(a.distance_to(z)) * 2
		for k in n + 1:
			var f := float(k) / n
			var c := a.lerp(z, f)
			var half := 1.0 + (float(p[4]) - 1.0) * pow(f, 0.75) + sin(f * 19.0) * 0.6
			for i in range(-int(half), int(half) + 1):
				var u := float(i) / maxf(half, 1.0)
				var top := f > 0.94 - h(i + int(p[0]), 3, 56) * 0.10
				if top and h(i + int(p[0]), 5, 57) < 0.5:
					continue
				var tone := 4 if u < -0.45 else (5 if u < -0.15 else (3 if u < 0.35 else (2 if u < 0.7 else 1)))
				if h(i, int(c.y) >> 2, 58) < 0.16:
					tone = maxi(1, tone - 1)
				raw(roundi(c.x) + i, roundi(c.y), ICE[tone if not top else 5])
	outline(Color("14303d"))
	for k in 12: # lascas em volta
		var x := rng.randi_range(-36, 36)
		var y := rng.randi_range(2, 11)
		raw(x, y, Color(ICE[5], 0.77))
		raw(x + 1, y, Color(ICE[3], 0.77))
		raw(x + 1, y + 1, Color(SHADE, 0.6))


func plank(x0: float, y0: float, x1: float, y1: float, wide: int, tone0 := 3) -> void:
	var n := int(maxf(absf(x1 - x0), absf(y1 - y0))) + 1
	for k in n + 1:
		var x := roundi(lerpf(x0, x1, float(k) / n))
		var y := roundi(lerpf(y0, y1, float(k) / n))
		for i in wide:
			var tone := tone0 + (1 if i == 0 else (-1 if i == wide - 1 else 0))
			if h(x >> 2, y + i, 60) < 0.25:
				tone -= 1
			if absf(x1 - x0) > absf(y1 - y0):
				raw(x, y + i, WOOD[clampi(tone, 0, 5)])
			else:
				raw(x + i, y, WOOD[clampi(tone, 0, 5)])


## Proa de um veleiro presa no gelo: costado de tábuas em curva, roda de proa alta, gurupés quebrado e o rombo no casco.
func prow() -> void:
	shadow(6, 5, 44, 8)
	skirt(0, 3, 46, 9, 10)
	for x in range(-34, 41):
		var f := float(x + 34) / 74.0
		var top := -30.0 - 12.0 * pow(1.0 - f, 2.2) - 5.0 * f
		var foot := 2.0 - 7.0 * pow(1.0 - f, 5.0)
		if x > 30: # a quebra do casco, em dentes
			top += h(x, 1, 61) * 14.0 + (x - 30) * 1.6
			foot -= h(x, 2, 61) * 4.0
		for y in range(int(top), int(foot) + 1):
			var g := (y - top) / maxf(1.0, foot - top)
			var row := int(g * 7.0 + 0.01)
			var seam := g * 7.0 - row < 0.24
			var tone := 4 - int(g * 3.2) - (1 if f > 0.72 else 0)
			if h((x + row * 13) >> 3, row, 62) < 0.4:
				tone -= 1
			if posmod(x + row * 11, 23) == 0:
				tone -= 2
			if h(x >> 1, y, 63) < 0.10:
				tone -= 1
			raw(x, y, WOOD[clampi(0 if seam else tone, 0, 5)])
		for j in 3: # borda falsa clara
			if x <= 30:
				raw(x, int(top) - 1 + j, WOOD[5 - j])
	# Roda de proa e gurupés.
	for y in range(-50, 0):
		var x := -36 + int(pow(float(y + 50) / 50.0, 2.0) * 5.0)
		for i in 4:
			raw(x + i, y, WOOD[[5, 4, 3, 1][i]])
	plank(-34, -44, -46, -53, 3, 4)
	raw(-47, -54, WOOD[5])
	# Escovém com a corrente e o rombo, por onde se vê o escuro.
	oval(-22, -27, 3, 3, WOOD[0])
	oval(-22, -27, 1, 1, SEA[0])
	for k in 9:
		raw(-22 + (k & 1), -23 + k * 2, IRON[3])
		raw(-21 + (k & 1), -22 + k * 2, IRON[1])
	var gash: PackedVector2Array = [Vector2(4, -22), Vector2(12, -25), Vector2(20, -19), Vector2(17, -11), Vector2(9, -8), Vector2(6, -14)]
	polygon(0, 0, gash, WOOD[0])
	for k in 3:
		plank(7 + k * 5, -21 + k, 9 + k * 4, -13 + k * 2, 2, 2)
	# Gelo que subiu pelo costado, em línguas, e pingentes na borda.
	for x in range(-32, 38):
		var tall := int(2 + PmdHash.unit(x / 7 + 9, 3, 64) * 8.0 + h(x >> 1, 4, 64) * 3.0)
		for j in tall:
			var y := 2 - j
			if at(x, y).a > 0.78:
				raw(x, y, ICE[5 if j == tall - 1 else (3 if h(x, y >> 1, 65) < 0.7 else 2)])
	for x in range(-30, 30, 3):
		icicle(x, int(-27.0 - 12.0 * pow(1.0 - float(x + 34) / 74.0, 2.2)), int(h(x, 7, 66) * 9.0) - 1)
	outline()
	chips(6, 42, 5, 10, WOOD)


## Cavername: a quilha e as costelas do casco que o gelo não esmagou.
func ribs() -> void:
	shadow(6, 5, 44, 8)
	skirt(0, 3, 45, 9, 8)
	for back: bool in [true, false]:
		for k in 5:
			var x0 := -34 + k * 17 + (5 if back else 0)
			var tall: int = [31, 37, 40, 34, 22][k] - (5 if back else 0)
			if back and k == 3:
				tall = 12
			for j in tall:
				var f := float(j) / 40.0
				var bow := int(sin(f * 2.4) * 8.0)
				var x := x0 + (bow if not back else bow / 2) - 4
				var y := (-6 if back else 2) - j
				for i in 4:
					raw(x + i, y, WOOD[clampi([4, 3, 2, 0][i] - (1 if back else 0) - (1 if j % 9 == 0 else 0), 0, 5)])
			raw(x0 - 3 + int(sin(tall / 40.0 * 2.4) * 8.0) / (2 if back else 1), (-6 if back else 2) - tall, WOOD[5])
		if back:
			plank(-42, -5, 40, -3, 5, 2) # quilha
			plank(-38, -23, 6, -20, 3, 3) # tábua de forro que restou
	plank(-20, -12, 24, -9, 3, 4)
	for k in 5:
		var x := -34 + k * 17
		for i in range(-4, 6): # o gelo agarra cada costela
			for j in 3 + int(h(x + i, 1, 67) * 4.0):
				if at(x + i, 2 - j).a > 0.78:
					raw(x + i, 2 - j, ICE[4 if j > 2 else 3])
		icicle(x + 1, -26 + k % 2 * 5, 5)
	outline()
	chips(7, 42, 4, 10, WOOD)


## Mastro tombado, cravado de lado, com a verga e a vela em farrapos dura de gelo.
func mast() -> void:
	shadow(10, 4, 34, 7)
	skirt(-4, 3, 24, 8, 8)
	for k in 116:
		var f := k / 115.0
		var x := roundi(lerpf(-8, 16, f))
		var y := roundi(lerpf(3, -54, f))
		for i in 5 if f < 0.75 else 4:
			raw(x + i, y, WOOD[[5, 4, 3, 2, 1][i]])
	plank(-22, -39, 38, -29, 3, 3)
	for x in range(-18, 33):
		var top := -36 + (x + 22) * 10 / 60
		var tall := int(18 + 9 * sin(x * 0.17) + h(x >> 1, 1, 68) * 8.0)
		if x > 4 and x < 11:
			tall = 6
		for j in tall:
			var fold := sin(x * 0.55 + j * 0.06)
			var tone := 3 + (1 if fold > 0.35 else (-1 if fold < -0.4 else 0)) - (1 if j > tall - 4 else 0)
			if h(x >> 1, j >> 2, 69) < 0.10:
				continue
			raw(x, top + j, SAIL[clampi(tone, 0, 4)])
	for x in range(-16, 33, 4):
		icicle(x, -12 + (x * 7) % 5, 5)
	for k in 9: # cordas
		raw(-22 + k, -38 + k * 4, SAIL[2])
		raw(-22 + k, -37 + k * 4, SAIL[1])
		raw(38 - k / 2, -28 + k * 3, SAIL[2])
	for y in range(-52, -40, 3):
		for i in 5:
			raw(roundi(lerpf(-8, 16, (3.0 - y) / 57.0)) + i, y, SAIL[3])
	outline()
	chips(6, 32, 4, 9, WOOD)


func branch(x: float, y: float, a: float, len: float, wide: float, pal: Array[Color]) -> void:
	if len < 2.5:
		raw(roundi(x), roundi(y), ICE[5])
		return
	for k in int(len):
		x += cos(a)
		y += sin(a)
		for i in range(-int(wide), int(wide) + 1):
			raw(roundi(x) + i, roundi(y), pal[3 if i < 0 else (2 if i == 0 else 1)] if wide >= 1.0 else pal[3])
	branch(x, y, a - 0.35 - rng.randf() * 0.3, len * 0.72, wide - 0.6, pal)
	branch(x, y, a + 0.35 + rng.randf() * 0.3, len * 0.70, wide - 0.6, pal)


## Coral gelado: leques rosa e roxo de pontas brancas, com um coral-cérebro no pé.
func coral() -> void:
	shadow(7, 4, 30, 7)
	sand(0, 3, 30, 7)
	branch(13, 0, -1.35, 11, 1.7, PLUM)
	branch(-15, 0, -1.9, 9, 1.6, PLUM)
	branch(-3, 2, -1.62, 14, 2.4, CORAL)
	branch(5, 2, -0.85, 8, 1.4, CORAL)
	for p: Array in [[19, 0, 8, GRANITE], [-20, 2, 7, CORAL]]:
		for j in range(-int(p[2]), 3):
			for i in range(-int(p[2]), int(p[2]) + 1):
				var r := int(p[2])
				if i * i + j * j * 1.5 > r * r:
					continue
				var groove := sin(i * 1.1 + sin(j * 0.9) * 2.0) > 0.35
				var tone := 3 - (i + j) / 5 - (1 if groove else 0)
				raw(int(p[0]) + i, int(p[1]) + j, (p[3] as Array[Color])[clampi(tone, 0, 4)])
	outline(Color("1b0f1c"))
	chips(6, 30, 4, 9)


## Âncora de ferro encostada na pedra, meio enterrada, com a corrente solta na areia.
func anchor() -> void:
	shadow(8, 4, 26, 6)
	sand(0, 3, 26, 6)
	prism(13, 0, 6, 17, false, 3)
	prism(23, 1, 4, 8, false, 4)
	for k in 46: # haste
		var x := roundi(lerpf(-6, 5, k / 45.0))
		for i in 4:
			raw(x + i, 0 - k, IRON[[4, 3, 2, 1][i]])
	for a in 24:
		var q := a * TAU / 24.0
		for r: int in [4, 5]:
			raw(8 + roundi(cos(q) * r), -49 + roundi(sin(q) * r), IRON[4 if q > PI else 2])
	plank(-7, -40, 17, -34, 3, 3) # cepo de madeira
	for k in 25: # braço que saiu do chão
		var a := PI * 0.55 + k * 0.05
		for r in range(18, 22):
			raw(-2 + roundi(cos(a) * r * 1.2), -14 + roundi(sin(a) * r * 0.8), IRON[4 if r == 21 else 2])
	polygon(-27, -11, [Vector2(0, 0), Vector2(8, 3), Vector2(2, -9)], IRON[3])
	for k in 14:
		var x := rng.randi_range(-24, 8)
		var y := rng.randi_range(-44, 0)
		if at(x, y).a > 0.78:
			raw(x, y, RUST[k % 3])
			raw(x, y + 1, RUST[1])
	outline()
	for k in 13:
		var x := -6 - k * 2
		var y := 5 + roundi(sin(k * 0.7) * 2.0)
		raw(x, y, Color(IRON[4], 0.77))
		raw(x + 1, y, Color(IRON[2], 0.77))
		raw(x, y + 1, Color(SHADE, 0.6))


## A pedra que represa: bloco de granito claro lascado em planos, larga embaixo e meio torta, com areia e gelo no pé. É a única
## coisa clara e bege da gruta. Cracas até a linha da maré e a calota de gelo. O centro do círculo sólido (13 px de arte) é o
## pé da célula.
func boulder() -> void:
	shadow(5, 8, 20, 8, 0.58)
	# Planos: polígono e tom. A luz vem do noroeste.
	var planes: Array = [
		[[-17, 6, -18, -6, -12, -18, -3, -24, 7, -22, 15, -13, 18, 0, 16, 8, 8, 12, -9, 12], 2],
		[[-18, -6, -12, -18, -7, -10, -10, 1, -17, 6], 3],
		[[-12, -18, -3, -24, 4, -15, -7, -10], 5],
		[[-3, -24, 7, -22, 11, -14, 4, -15], 4],
		[[-7, -10, 4, -15, 8, -3, -2, 3, -10, 1], 4],
		[[4, -15, 11, -14, 15, -4, 8, -3], 3],
		[[11, -14, 15, -13, 18, 0, 15, -4], 1],
		[[-10, 1, -2, 3, -3, 12, -9, 12, -17, 6], 2],
		[[-2, 3, 8, -3, 11, 6, 8, 12, -3, 12], 2],
		[[8, -3, 15, -4, 18, 0, 16, 8, 8, 12, 11, 6], 1],
	]
	for plane: Array in planes:
		var pts := PackedVector2Array()
		for k in range(0, (plane[0] as Array).size(), 2):
			pts.append(Vector2(plane[0][k], plane[0][k + 1]))
		polygon(0, 0, pts, GRANITE[plane[1]])
	for y in range(-25, 13): # grão da pedra e quinas gastas
		for x in range(-19, 20):
			var c := at(x, y)
			if c.a < 0.78:
				continue
			var tone := GRANITE.find(c)
			if tone < 0:
				continue
			var n := h((x + 40) >> 1, (y + 40) >> 1, 72)
			if at(x - 1, y - 1).a > 0.78 and n > 0.35 and at(x - 1, y) != c and at(x + 1, y) == c and y > -20:
				raw(x, y, GRANITE[mini(5, tone + 1)])
			elif n < 0.10:
				raw(x, y, GRANITE[maxi(0, tone - 1)])
	for seg: Array in [[-7, -10, -10, 1], [4, -15, 8, -3], [8, -3, 11, 6], [-2, 3, 8, -3]]: # trincas entre planos
		line(seg[0], seg[1], seg[2], seg[3], GRANITE[1])
	for p: Vector2i in [Vector2i(-5, -6), Vector2i(-4, -6), Vector2i(-3, -5), Vector2i(-2, -5), Vector2i(-1, -4), Vector2i(1, -4), Vector2i(2, -5)]:
		raw(p.x, p.y, RUST[2])
	for x in range(-11, 10): # calota que escorre
		var top := -99
		for y in range(-25, -8):
			if at(x, y).a > 0.78:
				top = y
				break
		for k in 3 + int(h(x >> 1, 2, 73) * 6.0) - absi(x) / 5:
			if top > -99:
				raw(x, top + k, ICE[5 if k < 2 else (4 if x < 2 else 3)])
	barnacles(-14, 13, 2, 9, 22)
	outline(INK, 13)
	for x in range(-18, 19): # areia e gelo que ela junta no pé
		var foot := 12 - x * x / 40
		for k in 1 + int(h(x >> 1, 6, 74) * 3.0):
			raw(x, foot - k + 1, Color((ICE[3] if h(x >> 1, 7, 74) < 0.35 else ROCK[2 - mini(k, 1)]), 1.0))


func _bundle(set_: Array[Vector4i], caps: Array[int], floor_y := 3) -> void:
	for k in set_.size():
		var c := set_[k]
		prism(c.x, c.y, c.z, c.w, k in caps, k)
	outline(INK, floor_y)


## Órgão de basalto: os tubos em pé, em curva, como a fachada de um órgão de igreja. O marco do órgão grande.
func organ() -> void:
	shadow(8, 4, 45, 9)
	sand(0, 2, 42, 6)
	var set_: Array[Vector4i] = [Vector4i(-36, -9, 3, 17), Vector4i(-28, -10, 4, 28), Vector4i(-19, -10, 4, 37), Vector4i(-10, -11, 4, 43), Vector4i(-1, -11, 4, 34),
		Vector4i(8, -11, 4, 43), Vector4i(17, -10, 4, 38), Vector4i(26, -10, 4, 29), Vector4i(35, -9, 3, 19),
		Vector4i(-32, -4, 4, 9), Vector4i(-23, -4, 4, 19), Vector4i(-14, -4, 4, 26), Vector4i(-5, -4, 4, 20), Vector4i(4, -4, 4, 21), Vector4i(13, -4, 4, 27), Vector4i(22, -4, 4, 20), Vector4i(31, -4, 4, 11),
		Vector4i(-27, 2, 4, 5), Vector4i(-17, 2, 4, 10), Vector4i(-8, 2, 4, 13), Vector4i(1, 3, 4, 8), Vector4i(10, 2, 4, 12), Vector4i(19, 2, 4, 9), Vector4i(28, 2, 3, 4)]
	_bundle(set_, [3, 5, 11])
	barnacles(-36, 36, -9, 1, 34)
	chips(10, 44, 3, 9)


## Colunas que sobem para a direita, com o alto quebrado em lasca.
func columns_b() -> void:
	shadow(8, 4, 40, 8)
	sand(0, 2, 36, 6)
	var set_: Array[Vector4i] = [Vector4i(-22, -7, 4, 11), Vector4i(-12, -8, 4, 19), Vector4i(-2, -9, 5, 26), Vector4i(9, -10, 5, 38), Vector4i(20, -9, 5, 45), Vector4i(30, -8, 3, 31),
		Vector4i(-28, -1, 4, 6), Vector4i(-17, -2, 4, 11), Vector4i(-7, -3, 4, 15), Vector4i(3, -3, 5, 20), Vector4i(14, -3, 4, 27), Vector4i(24, -2, 4, 18),
		Vector4i(-10, 3, 4, 6), Vector4i(0, 3, 4, 8), Vector4i(10, 3, 4, 13), Vector4i(20, 3, 4, 7)]
	_bundle(set_, [4])
	barnacles(-28, 28, -8, 1, 24)
	chips(9, 38, 3, 9)


## Dois feixes estreitos separados por um vão tapado de entulho: agulhas que sobraram da erosão.
func stack() -> void:
	shadow(8, 4, 36, 7)
	sand(0, 2, 32, 6)
	var set_: Array[Vector4i] = [Vector4i(-21, -7, 4, 35), Vector4i(-13, -8, 3, 44), Vector4i(17, -7, 4, 27), Vector4i(25, -6, 3, 20),
		Vector4i(-26, -2, 3, 17), Vector4i(-17, -2, 4, 24), Vector4i(-8, -3, 4, 12), Vector4i(2, -4, 4, 6), Vector4i(12, -2, 4, 14), Vector4i(21, -1, 4, 9),
		Vector4i(-20, 3, 4, 9), Vector4i(-10, 3, 4, 5), Vector4i(7, 3, 4, 4), Vector4i(16, 3, 4, 5)]
	_bundle(set_, [1])
	barnacles(-28, 26, -6, 1, 18)
	chips(12, 34, 3, 9)


## Escada que desce para a esquerda, com a poça no patamar.
func steps_b() -> void:
	shadow(8, 4, 40, 8)
	sand(0, 2, 36, 6)
	var set_: Array[Vector4i] = [Vector4i(-25, -7, 5, 4), Vector4i(-14, -8, 5, 7), Vector4i(-3, -9, 5, 11), Vector4i(8, -9, 5, 18), Vector4i(19, -8, 5, 25), Vector4i(29, -6, 4, 16),
		Vector4i(-20, -2, 5, 3), Vector4i(-9, -3, 5, 6), Vector4i(2, -3, 5, 9), Vector4i(13, -3, 5, 13), Vector4i(24, -1, 5, 9),
		Vector4i(-3, 3, 5, 3), Vector4i(8, 3, 5, 5), Vector4i(18, 4, 4, 4)]
	_bundle(set_, [4], 5)
	for p: Vector2i in [Vector2i(2, -12), Vector2i(-9, -9)]: # topo côncavo com água
		for j in range(-1, 2):
			for i in range(-2, 3):
				if absi(i) + absi(j) < 3:
					raw(p.x + i, p.y + j, SEA[4] if j < 0 else SEA[3])
	barnacles(-26, 28, -5, 3, 18)
	chips(8, 40, 4, 10)


## Coluna que tombou e se partiu em tambores; o toco ficou de pé.
func toppled() -> void:
	shadow(6, 5, 42, 7)
	sand(-2, 4, 40, 5)
	prism(26, -5, 5, 21, false, 2)
	prism(35, -2, 4, 11, false, 5)
	prism(19, 0, 4, 8, false, 7)
	var x := -40
	for k in 5:
		var wide: int = [12, 10, 13, 9, 8][k]
		var drop: int = [2, 1, 0, 1, 3][k]
		for j in 14:
			for i in wide:
				var tone := 4 if j < 2 else (3 if j < 6 else (2 if j < 10 else 1))
				if i == 0:
					tone = mini(5, tone + 1)
				elif i >= wide - 1:
					tone = maxi(0, tone - 2)
				if h((x + i) >> 1, j >> 1, 81) < 0.12:
					tone = maxi(0, tone - 1)
				raw(x + i, -11 + j + drop, ROCK[tone])
		if k == 0: # a face quebrada, hexágono claro
			for j in range(-7, 8):
				for i in range(-4, 5):
					if absi(i) * 1.6 + absi(j) * 0.9 < 7.0:
						raw(x + i, -4 + j + drop, ROCK[5 if i + j < -3 else (4 if i + j < 4 else 3)])
		x += wide + (1 if k % 2 == 0 else 2)
	outline(INK, 4)
	barnacles(-40, 34, -4, 3, 20)
	chips(12, 42, 4, 10)


func _ice_tower(cx: int, y0: int, foot: int, wide: float) -> void:
	for y in range(y0, foot):
		var f := float(y - y0) / float(foot - y0)
		var half := wide - wide * 0.4 * sin(f * PI * 0.9) + pow(f, 5.0) * wide * 1.4
		half += sin(y * 0.5 + cx) * 0.7
		for i in range(-int(half), int(half) + 1):
			if y < y0 + int(h((i + cx) >> 1, 9, 59) * 11.0) + absi(i):
				continue
			var u := float(i) / half
			var tone := 3.1 - u * 1.5 + sin(u * 7.5 + sin(y * 0.09 + cx) * 0.8) * 1.2 + (h((i + cx) >> 1, y >> 3, 54) - 0.5) * 0.8
			raw(cx + i, y, ICE[clampi(int(tone), 0, 5)])


## Duas colunas de gelo que quase se tocam e o toco de uma terceira.
func ice_pair() -> void:
	shadow(9, 4, 32, 7)
	skirt(0, 3, 38, 9, 8)
	_ice_tower(-14, -46, -1, 5.5)
	_ice_tower(12, -55, 3, 7.0)
	_ice_tower(28, -17, 4, 4.5)
	for k in 5:
		icicle(-17 + k * 2, -30 + absi(k - 2) * 3, 5)
		icicle(7 + k * 2, -34 + absi(k - 2) * 3, 4 + k % 3 * 2)
	outline(Color("14303d"))


## Pingentes cravados, a outra touceira: um grande tombado para a direita e dois menores.
func pendants_b() -> void:
	shadow(8, 4, 30, 6)
	skirt(2, 2, 32, 8, 10)
	for p: Array in [[-8, -2, 10, -47, 9.0], [18, 1, 33, -22, 5.0], [-22, 1, -27, -29, 5.0], [6, 3, 5, -13, 3.0]]:
		var a := Vector2(p[0], p[1])
		var z := Vector2(p[2], p[3])
		var n := int(a.distance_to(z)) * 2
		for k in n + 1:
			var f := float(k) / n
			var c := a.lerp(z, f)
			var half := 1.0 + (float(p[4]) - 1.0) * pow(f, 0.75) + sin(f * 17.0) * 0.6
			for i in range(-int(half), int(half) + 1):
				var u := float(i) / maxf(half, 1.0)
				var top := f > 0.94 - h(i + int(p[0]), 3, 82) * 0.10
				if top and h(i + int(p[0]), 5, 83) < 0.5:
					continue
				var tone := 4 if u < -0.45 else (5 if u < -0.15 else (3 if u < 0.35 else (2 if u < 0.7 else 1)))
				raw(roundi(c.x) + i, roundi(c.y), ICE[tone if not top else 5])
	outline(Color("14303d"))
	for k in 10:
		var x := rng.randi_range(-34, 36)
		var y := rng.randi_range(2, 10)
		raw(x, y, Color(ICE[5], 0.77))
		raw(x + 1, y, Color(ICE[3], 0.77))
		raw(x + 1, y + 1, Color(SHADE, 0.6))


## Popa de um barco: o espelho de tábuas com duas janelas, a amurada torta, o leme pendurado e a lanterna apagada.
func stern() -> void:
	shadow(7, 5, 38, 8)
	skirt(0, 3, 40, 9, 9)
	for y in range(-44, 3):
		var g := float(y + 44) / 46.0
		var half := int(lerpf(29.0, 17.0, pow(g, 1.6)))
		var lean := int((1.0 - g) * 5.0) # adernada para a direita
		for i in range(-half, half + 1):
			var row := (y + 44) / 6
			var tone := 4 - int(g * 2.6) - (1 if i > half * 0.5 else 0) + (1 if i < -half + 3 else 0)
			if (y + 44) % 6 == 5:
				tone = 0
			elif h((i + row * 9 + 60) >> 3, row, 84) < 0.35:
				tone -= 1
			if posmod(i + row * 13, 19) == 0:
				tone -= 2
			raw(i + lean, y, WOOD[clampi(tone, 0, 5)])
	for sx: int in [-12, 9]: # janelas do camarote
		for j in 11:
			for i in 12:
				var rim := i == 0 or j == 0 or i == 11 or j == 10
				var bar := i == 5 or j == 5
				raw(sx - 1 + i, -36 + j, WOOD[5] if rim else (WOOD[2] if bar else (SEA[3] if i + j < 7 else SEA[0])))
	plank(-26, -46, 36, -43, 3, 4) # amurada
	for k in 7:
		if k != 4:
			plank(-23 + k * 9, -53 + k / 2, -23 + k * 9, -46 + k / 2, 2, 4)
	plank(-26, -55, 8, -53, 2, 4)
	for y in range(-20, 3): # leme
		for i in 6:
			raw(1 + i, y, WOOD[[4, 3, 3, 2, 1, 0][i]])
	for y: int in [-17, -7]:
		for i in 9:
			raw(-1 + i, y, IRON[3 if i < 5 else 2])
			raw(-1 + i, y + 1, IRON[1])
	var gash: PackedVector2Array = [Vector2(-17, -16), Vector2(-9, -19), Vector2(-6, -9), Vector2(-12, -4), Vector2(-16, -8)]
	polygon(0, 0, gash, WOOD[0])
	for x in range(-22, 24):
		var tall := int(2 + PmdHash.unit(x / 6 + 9, 4, 85) * 7.0 + h(x >> 1, 4, 85) * 3.0)
		for j in tall:
			if at(x, 2 - j).a > 0.78:
				raw(x, 2 - j, ICE[5 if j == tall - 1 else (3 if h(x, j >> 1, 86) < 0.7 else 2)])
	for x in range(-24, 34, 3):
		icicle(x, -41, int(h(x, 7, 87) * 8.0) - 1)
	outline()
	chips(6, 38, 5, 10, WOOD)


## Bote emborcado: o casco de quilha para cima, tábuas em curva, um rombo que mostra as cavernas.
func hull() -> void:
	shadow(7, 5, 44, 8)
	sand(0, 3, 43, 6)
	for x in range(-40, 41):
		var f := float(x) / 40.0
		var top := -24.0 * sqrt(maxf(0.0, 1.0 - pow(absf(f), 2.6))) - 1.0 + f * 3.0
		for y in range(int(top), 3):
			var g := (y - top) / maxf(1.0, 3.0 - top)
			var row := int(g * 5.0)
			var tone := 4 - int(g * 3.4) + (1 if g < 0.12 else 0) - (1 if f > 0.55 else 0)
			if g * 5.0 - row < 0.2 and row > 0:
				tone = 0
			elif h((x + row * 17 + 80) >> 3, row, 88) < 0.35:
				tone -= 1
			if posmod(x + row * 9, 21) == 0:
				tone -= 1
			raw(x, y, WOOD[clampi(tone, 0, 5)])
	for x in range(-33, 34): # quilha
		var f := float(x) / 40.0
		var y := int(-24.0 * sqrt(maxf(0.0, 1.0 - pow(absf(f), 2.6))) - 1.0 + f * 3.0)
		raw(x, y - 2, WOOD[5])
		raw(x, y - 1, WOOD[4])
		raw(x, y, WOOD[1])
	var gash: PackedVector2Array = [Vector2(6, -16), Vector2(17, -19), Vector2(25, -12), Vector2(22, -4), Vector2(12, -3), Vector2(8, -9)]
	polygon(0, 0, gash, WOOD[0])
	for k in 3:
		plank(10 + k * 5, -16 + k, 9 + k * 5, -4, 2, 2)
	for k in 26: # cracas e limo no fundo do casco
		var x := rng.randi_range(-34, 30)
		var y := rng.randi_range(-18, 0)
		if at(x, y).a > 0.78 and at(x, y) != WOOD[0]:
			raw(x, y, SAIL[4] if k % 3 else KELP[3])
			raw(x + 1, y, SAIL[2] if k % 3 else KELP[2])
			raw(x, y + 1, SAIL[1] if k % 3 else KELP[1])
	outline()
	chips(7, 42, 4, 10, WOOD)


## Leque-do-mar: uma grade fina de ramos, larga e chapada, com um coral-mesa ao pé.
func gorgon() -> void:
	shadow(7, 4, 32, 7)
	sand(0, 3, 32, 7)
	for f: Array in [[-10, 25, PLUM, -0.12], [16, 18, CORAL, 0.16]]:
		var x0 := int(f[0])
		var r := int(f[1])
		var pal: Array[Color] = f[2]
		var cy := -r - 5
		for y in range(-r, r + 1):
			for x in range(-r, r + 1):
				var d := sqrt(float(x * x) * 1.1 + y * y)
				var edge := r - 2.0 + (h((x + 60) >> 2, (y + 60) >> 2, 89) - 0.5) * 5.0
				if d > edge or y > r - 1:
					continue
				var a := atan2(float(x), float(r - y) + 3.0)
				var rr := Vector2(x, r - y).length()
				var vein := absf(fposmod(a * 9.0 + sin(rr * 0.3) * 0.3, 1.0) - 0.5) < 0.17
				var cross := int(rr + absf(a) * 4.0) % 5 == 0
				if not vein and not cross:
					continue
				var tone := 3 if d < edge - 3.0 else 4
				if x > r * 0.35:
					tone -= 1
				raw(x0 + x + int((r - y) * float(f[3])), cy + y, pal[tone])
		for y in range(-7, 2):
			for i in range(-2, 3):
				raw(x0 + i, y, pal[3 if i < 0 else (2 if i == 0 else 1)])
	for j in range(-6, 3): # coral-mesa
		for i in range(-13, 14):
			if absf(i) < (13.0 if j < -3 else 5.0 - j * 0.3) and (j >= -3 or absf(i) + absf(j + 5) * 2.0 < 14.0):
				raw(27 + i / 2, j, GRANITE[4 if j == -6 else (3 if j < -3 else 2 - int(i > 1))])
	outline(Color("1b0f1c"))
	chips(6, 32, 4, 9)


## Coral-cérebro do tamanho de uma pedra, com esponjas em tubo ao lado.
func brain() -> void:
	shadow(7, 4, 34, 7)
	sand(0, 3, 34, 7)
	var tubes: Array[Vector3i] = [Vector3i(17, -2, 27), Vector3i(24, 0, 19), Vector3i(31, 1, 11), Vector3i(-27, 1, 13)]
	for t in tubes:
		for j in t.z:
			for i in range(-3, 4):
				var tone := 4 if i < -1 else (3 if i < 1 else (2 if i < 3 else 1))
				if (j + t.x) % 6 == 0:
					tone = maxi(0, tone - 1)
				raw(t.x + i, t.y - j, PLUM[tone])
		for i in range(-3, 4):
			raw(t.x + i, t.y - t.z, PLUM[4])
			if absi(i) < 3:
				raw(t.x + i, t.y - t.z + 1, PLUM[0])
	for y in range(-25, 4):
		for x in range(-19, 20):
			var d := x * x / 361.0 + (y + 4) * (y + 4) / (440.0 if y < -4 else 60.0)
			if d > 1.0:
				continue
			var groove := sin(x * 0.75 + sin(y * 0.62) * 2.2 + sin(x * 0.2) * 2.0)
			var tone := 3 - int((x + y + 16) / 13.0) + (1 if groove > 0.55 else 0) - (1 if groove < -0.25 else 0)
			raw(x - 4, y, CORAL[clampi(tone, 0, 4)])
	outline(Color("1b0f1c"))
	chips(7, 34, 4, 9)


## Marisco gigante aberto: duas valvas de borda em onda, o manto roxo e a pérola.
func clam() -> void:
	shadow(6, 4, 26, 6)
	sand(0, 3, 27, 6)
	for x in range(-22, 23): # valva de trás, em leque
		var f := float(x) / 22.0
		var wave := sin(f * 13.0) * 2.6
		var top := -25.0 * sqrt(maxf(0.0, 1.0 - f * f * 0.92)) + wave
		for y in range(int(top), -5):
			var rib := sin(f * 13.0 / maxf(0.35, float(-y) / 25.0) * 0.6)
			var tone := 3 + (1 if y < top + 2.0 else 0) - (1 if rib < -0.2 else 0) - (1 if x > 11 else 0)
			raw(x, y, SAIL[clampi(tone, 0, 4)])
	for x in range(-19, 20): # manto
		var y0 := -9 + int(sin(x * 0.6) * 1.6)
		for y in range(y0, -2):
			raw(x, y, PLUM[4 if y == y0 else (3 if (x + y) % 5 else 2)])
	for x in range(-23, 24): # valva da frente
		var f := float(x) / 23.0
		var y0 := -5.0 + sin(f * 13.0 + 1.6) * 2.2
		var y1 := 4.0 * sqrt(maxf(0.0, 1.0 - f * f))
		for y in range(int(y0), int(y1) + 1):
			var tone := 4 if y < y0 + 1.5 else (3 if y < 0 else 2)
			if sin(f * 13.0 + 1.6) > 0.5:
				tone -= 1
			raw(x, y, SAIL[clampi(tone - (1 if x > 13 else 0), 0, 4)])
	oval(-2, -10, 3, 3, SAIL[4])
	raw(-1, -8, ICE[3])
	raw(0, -9, ICE[3])
	raw(-3, -11, Color.WHITE)
	outline()
	chips(6, 28, 4, 9, SAIL)


## Crânio de baleia meio enterrado: a testa redonda, a órbita e o bico comprido, gasto pela maré.
func skull() -> void:
	shadow(7, 5, 44, 7)
	sand(0, 3, 43, 6)
	for x in range(-42, 38):
		var f := float(x + 42) / 80.0
		var top := -4.0 - 7.0 * smoothstep(0.0, 0.55, f)
		if f > 0.52:
			top = -11.0 - 17.0 * sin(clampf((f - 0.52) / 0.48, 0.0, 1.0) * PI * 0.93)
		var foot := 2.0 - 2.0 * (1.0 - f)
		for y in range(int(top), int(foot) + 1):
			var g := (y - top) / maxf(1.0, foot - top)
			var tone := 4 if g < 0.22 else (3 if g < 0.62 else 2)
			if f > 0.86:
				tone -= 1
			if h((x + 50) >> 2, (y + 50) >> 1, 90) < 0.14:
				tone -= 1
			if f < 0.55 and absf(g - 0.55) < 0.09: # a linha entre o bico e a queixada
				tone = 0
			raw(x, y, SAIL[clampi(tone, 0, 4)])
	oval(12, -10, 5, 4, INK) # órbita
	oval(12, -10, 3, 2, SEA[1])
	for k in 5:
		raw(7 + k, -15 + k / 3, SAIL[1])
	for k in 9: # suturas
		raw(22 + int(sin(k * 1.3) * 2.0), -25 + k * 2, SAIL[1])
	for k in 5:
		var x := -34 + k * 7
		raw(x, -4 - k, SAIL[1])
		raw(x + 1, -4 - k, SAIL[1])
	outline()
	for k in 10:
		var x := rng.randi_range(-30, 32)
		if at(x, 0).a > 0.78:
			raw(x, 0, KELP[3])
			raw(x, 1, KELP[2])
			raw(x + 1, 1, KELP[1])
	chips(6, 42, 4, 9, SAIL)


## Costelas de baleia: arcos altos que se fecham no alto, com as vértebras saindo da areia.
func whale_ribs() -> void:
	shadow(7, 5, 44, 7)
	sand(0, 3, 43, 6)
	for back: bool in [true, false]:
		for k in 5:
			var x0 := -35 + k * 17 + (6 if back else 0)
			var tall: int = [28, 40, 46, 41, 27][k] - (5 if back else 0)
			if back and k == 1:
				tall = 15 # quebrada
			for j in tall:
				var f := float(j) / float(tall)
				var bow := int(sin(f * PI * 0.72) * (9.0 if back else -8.0)) + int(f * f * (-4.0 if back else 9.0))
				var y := (-6 if back else 2) - j
				var wide := 4 if f < 0.55 else (3 if f < 0.88 else 2)
				for i in wide:
					var tone: int = [4, 3, 2, 1][i] - (1 if back else 0) - (1 if j < 4 else 0)
					if h(j >> 2, k + int(back) * 7, 91) < 0.18:
						tone -= 1
					raw(x0 + bow + i, y, SAIL[clampi(tone, 0, 4)])
		if back:
			for k in 9:
				var x := -36 + k * 9
				for j in 6:
					for i in 6:
						if i + j > 0 and i + j < 10:
							raw(x + i, -8 + j, SAIL[3 if j < 2 else (2 if i < 4 else 1)])
				raw(x + 2, -10, SAIL[3])
				raw(x + 2, -9, SAIL[2])
	outline()
	chips(7, 42, 4, 9, SAIL)


## Cabeças de coluna quase rentes à areia: chão, sem volume. Uma calçada que aflora.
func _slabs(list: Array[Vector4i]) -> void:
	for y in range(-14, 13): # areia molhada em volta
		for x in range(-44, 45):
			var d := x * x / 1700.0 + y * y / 130.0 + (h((x + 60) >> 2, (y + 60) >> 1, 92) - 0.5) * 0.4
			if d < 1.0 - bayer(x, y) * 0.3:
				raw(x, y, Color(SHADE, 0.34))
	for k in list.size():
		var c := list[k]
		prism(c.x, c.y, c.z, c.w, false, k + 20)
	for y in range(-16, 14): # gastas pelo mar: um tom abaixo das colunas em pé, com o meio fundo
		for x in range(-46, 47):
			var c := at(x, y)
			if c.a > 0.78:
				raw(x, y, ROCK[maxi(0, ROCK.find(c) - 1)])
	for k in list.size():
		var c := list[k]
		if k % 3 == 1:
			for j in range(-1, 2):
				for i in range(-3, 4):
					if absi(i) + absi(j) < 4:
						raw(c.x + i, c.y - c.w + j, SEA[4] if j < 0 else SEA[3])
	outline(INK, 12)
	barnacles(-40, 40, -10, 10, 14)
	low_alpha(0.77)


func slabs() -> void:
	_slabs([Vector4i(-22, -8, 7, 1), Vector4i(-7, -9, 7, 3), Vector4i(8, -8, 7, 2), Vector4i(-30, -1, 7, 1), Vector4i(-15, -1, 7, 2), Vector4i(0, -1, 7, 4),
		Vector4i(15, -1, 7, 1), Vector4i(-22, 6, 7, 1), Vector4i(8, 7, 7, 1), Vector4i(23, 6, 7, 1)])


func slabs_b() -> void:
	_slabs([Vector4i(-2, -9, 7, 2), Vector4i(13, -9, 7, 3), Vector4i(28, -8, 7, 1), Vector4i(-26, -2, 7, 1), Vector4i(6, -2, 7, 2), Vector4i(21, -1, 7, 2),
		Vector4i(-19, 6, 7, 1), Vector4i(-2, 6, 7, 1), Vector4i(13, 6, 7, 1)])


## Canteiro de coral baixo, com estrelas e um ouriço.
func coral_bed() -> void:
	for k in 12:
		var x := -36 + k * 6 + rng.randi_range(-3, 3)
		var y := -8 + (k * 7) % 17 + rng.randi_range(-1, 1)
		var pal: Array[Color] = [CORAL, PLUM, CORAL, GRANITE][k % 4]
		var tall := 6 + k % 3 * 2
		for j in tall:
			for i in range(-j * 2 / 3, j * 2 / 3 + 1):
				if absi(i) == j * 2 / 3 or i == 0 or (j > tall - 3 and (i + j) % 2 == 0):
					raw(x + i, y - j, Color(pal[4 if j > tall - 3 else (3 if i <= 0 else 2)], 0.77))
		for i in range(-3, 6):
			raw(x + i, y + 1, Color(SHADE, 0.6))
	for c: Vector2i in [Vector2i(-20, 6), Vector2i(12, -4), Vector2i(26, 7)]:
		for k in 10:
			var a := (k % 5) * TAU / 5.0 - PI * 0.5
			var r := 1 + k / 5 * 2
			raw(c.x + roundi(cos(a) * r), c.y + roundi(sin(a) * r * 0.8), Color(CORAL[3 if k < 5 else 4], 0.77))
		raw(c.x, c.y, Color(CORAL[4], 0.77))


## Espuma que a maré largou em flocos na areia.
func foam_heap() -> void:
	var puffs: Array[Vector3i] = []
	for k in 17:
		puffs.append(Vector3i(rng.randi_range(-34, 34), rng.randi_range(-7, 8), rng.randi_range(3, 7)))
	puffs.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return a.y < b.y)
	for p in puffs:
		for y in range(-p.z, p.z + 2):
			for x in range(-p.z, p.z + 1):
				var d := x * x + y * y * 2.2
				var r := float(p.z * p.z)
				if d < r:
					var c := FOAM if x + y * 2 < p.z * 0.4 else (ICE[4] if x + y * 2 < p.z * 1.1 else ICE[3])
					if h(p.x + x, p.y + y, 93) < 0.07:
						c = ICE[3]
					raw(p.x + x, p.y + y, Color(c, 0.77))
				elif y > 0 and d < r + p.z * 3.0:
					raw(p.x + x, p.y + y, Color(SEA[2], 0.72))
	for k in 12:
		raw(rng.randi_range(-40, 40), rng.randi_range(-10, 11), Color(FOAM, 0.77))


## Vértebras soltas e uma costela deitada.
func bones() -> void:
	for p: Vector3i in [Vector3i(-26, 3, 5), Vector3i(-12, -3, 4), Vector3i(1, -5, 4), Vector3i(24, 5, 5)]:
		for y in range(-p.z, p.z + 1):
			for x in range(-p.z, p.z + 1):
				var e := absf(x) + absf(y) * 1.3
				var wing := absi(y) < 2 and absi(x) <= p.z + 1
				if e < p.z + 0.5 or wing:
					raw(p.x + x, p.y + y, Color(SAIL[4 if x + y < -1 else (3 if x + y < 3 else 2)], 0.77))
		raw(p.x, p.y, Color(SAIL[0], 0.77))
		raw(p.x + 1, p.y, Color(SAIL[1], 0.77))
		for x in range(-p.z + 1, p.z + 3):
			raw(p.x + x, p.y + p.z, Color(SHADE, 0.6))
	for k in 44:
		var a := PI * 1.08 + k * 0.03
		var x := 12 + roundi(cos(a) * 26.0)
		var y := 16 + roundi(sin(a) * 12.0)
		raw(x, y, Color(SAIL[4], 0.77))
		raw(x, y + 1, Color(SAIL[3], 0.77))
		raw(x + 1, y + 2, Color(SAIL[1], 0.77))
	chips(8, 34, -8, 9, SAIL)


## Rede de pesca largada, com boias e um barril deitado meio enterrado.
func net() -> void:
	for y in range(-9, 11):
		for x in range(-38, 9):
			var d := pow(float(x + 14) / 23.0, 2.0) + pow(float(y) / 10.0, 2.0) + (h((x + 60) >> 2, (y + 60) >> 2, 94) - 0.5) * 0.4
			if d > 1.0:
				continue
			var u := x + int(sin(y * 0.5) * 2.0)
			if posmod(u + y * 2, 7) == 0 or posmod(u - y * 2, 7) == 0:
				raw(x, y, Color(SAIL[2 if y < 2 else 1], 0.77))
				if at(x, y + 1).a < 0.1:
					raw(x, y + 1, Color(SHADE, 0.4))
	for c: Vector2i in [Vector2i(-34, 1), Vector2i(-22, -8), Vector2i(-4, 8), Vector2i(-26, 9)]:
		for y in range(-2, 3):
			for x in range(-2, 3):
				if absi(x) + absi(y) < 4:
					raw(c.x + x, c.y + y, Color(CORAL[4 if x + y < -1 else (3 if x + y < 2 else 1)], 0.77))
	for x in range(12, 36): # barril
		var half := 8 - int(pow(absf(x - 24) / 12.0, 2.0) * 2.0)
		for y in range(-half, half + 1):
			var tone := 4 if y < -half + 3 else (3 if y < 1 else 2 - int(y > half - 3))
			if posmod(y + 20, 4) == 0:
				tone = maxi(0, tone - 1)
			raw(x, y - 1, Color(IRON[3 if y < 0 else 1] if x in [15, 16, 31, 32] else WOOD[tone], 0.77))
	for y in range(-6, 7):
		for x in range(-2, 3):
			if x * x * 6 + y * y < 40:
				raw(12 + x, y - 1, Color(WOOD[1 if x * x * 6 + y * y < 22 else 4], 0.77))
	for x in range(12, 38):
		for k in 1 + int(h(x >> 1, 3, 95) * 3.0):
			raw(x, 7 - k, Color(ROCK[2 if k == 0 else 1], 0.77))
		raw(x, 8, Color(SHADE, 0.5))


func shells() -> void:
	for p: Array in [[-14, 2, CORAL], [10, 5, SAIL], [1, -5, PLUM]]:
		for j in range(-5, 2):
			for i in range(-6, 7):
				if absf(i) > 6.0 - absf(j + 2.0) * 0.8 - (1.5 if j > 0 else 0.0):
					continue
				var rib := posmod(i, 3) == 0
				raw(int(p[0]) + i, int(p[1]) + j, Color((p[2] as Array[Color])[clampi((1 if rib else 3) + (1 if j < -2 else 0), 0, 4)], 0.77))
		for i in range(-5, 8):
			raw(int(p[0]) + i, int(p[1]) + 2, Color(SHADE, 0.6))
	for k in 12:
		var a := k * TAU / 5.0
		if k < 10:
			raw(22 + roundi(cos(a) * (1 + k / 5 * 2)), 0 + roundi(sin(a) * (1 + k / 5 * 1.5)), Color(CORAL[3], 0.77))
	raw(22, 0, Color(CORAL[4], 0.77))
	chips(7, 26, -6, 9, SAIL)


## Poça de maré entre cabeças de coluna, com anêmonas.
func pool() -> void:
	for y in range(-12, 13):
		for x in range(-26, 27):
			var d := x * x / 640.0 + y * y / 135.0 + (h((x + 50) >> 2, (y + 50) >> 2, 74) - 0.5) * 0.35
			if d > 1.0:
				continue
			var c := SEA[3] if d < 0.45 else SEA[2]
			if d > 0.80:
				c = ROCK[1] if y < 0 else ROCK[4]
			elif d > 0.68:
				c = SEA[4] if y > 0 else SEA[0]
			elif posmod(x - y * 2, 15) < 3 and y < 3:
				c = SEA[4]
			raw(x, y, Color(c, 0.77))
	for p: Vector3i in [Vector3i(-14, 1, 0), Vector3i(8, 4, 1), Vector3i(13, -4, 0)]:
		for k in 9:
			var a := k * TAU / 9.0
			raw(p.x + roundi(cos(a) * 3.0), p.y + roundi(sin(a) * 2.0), Color((CORAL if p.z == 0 else PLUM)[4], 0.77))
			raw(p.x + roundi(cos(a) * 1.6), p.y + roundi(sin(a) * 1.0), Color((CORAL if p.z == 0 else PLUM)[2], 0.77))


## Cacos de pingente no chão.
func shards() -> void:
	for k in 7:
		var x := -34 + k * 10 + rng.randi_range(-3, 3)
		var y := rng.randi_range(-8, 8)
		var n := rng.randi_range(8, 16)
		var tilt := rng.randf_range(-0.6, 0.6)
		for j in n:
			var half := (1.0 - float(j) / n) * 3.2
			for i in range(-int(half), int(half) + 1):
				raw(x + j, y + i + int(j * tilt), Color(ICE[5 if i < 0 else (3 if i == 0 else 1)], 0.77))
			raw(x + j, y + int(half) + 1 + int(j * tilt), Color(SHADE, 0.6))
	chips(8, 32, -10, 10, ICE)


func low_alpha(a: float) -> void:
	for y in range(clip.position.y, clip.end.y):
		for x in range(clip.position.x, clip.end.x):
			var c := at(x, y)
			if c.a > 0.78:
				raw(x, y, Color(c, a))


## Tábuas, caixote afundado na areia e um rolo de corda.
func planks() -> void:
	plank(-34, -4, 2, 4, 4, 3)
	plank(-20, 7, 8, -1, 3, 4)
	for y in range(-9, 6):
		for x in range(9, 28):
			var rim := x < 11 or x > 25 or y < -7
			raw(x, y, WOOD[4 if rim else (1 if posmod(x + y, 6) == 0 else 3 - int(y > 0))])
	for x in range(9, 28):
		if h(x >> 1, 3, 76) < 0.6:
			raw(x, 5, ROCK[1])
	for a in 40:
		var q := a * TAU / 20.0
		var r := 4.0 + a / 14.0
		raw(-24 + roundi(cos(q) * r), 9 + roundi(sin(q) * r * 0.55) - 2, SAIL[3 if q < PI or a > 20 else 1])
	outline(INK, 20)
	low_alpha(0.77)
	for x in range(-32, 30):
		if at(x, 9).a < 0.1 and h(x >> 1, 1, 75) < 0.4:
			raw(x, 9, Color(SHADE, 0.45))


func kelp() -> void:
	for k in 9:
		var x := rng.randf_range(-26.0, 14.0)
		var y := rng.randf_range(-6.0, 7.0)
		var a := rng.randf_range(-0.5, 0.5)
		for j in rng.randi_range(14, 26):
			a += sin(j * 0.6 + k) * 0.22
			x += cos(a)
			y += sin(a) * 0.7
			raw(roundi(x), roundi(y), Color(KELP[3], 0.77))
			raw(roundi(x), roundi(y) + 1, Color(KELP[1], 0.77))
			if j % 5 == 2:
				raw(roundi(x), roundi(y) - 1, Color(KELP[4], 0.77))
				raw(roundi(x) + 1, roundi(y) - 2, Color(KELP[2], 0.77))


## Onde se cai na galeria: as placas de gelo que vieram junto, em volta de um claro de luz.
func fallen() -> void:
	for y in range(-19, 20):
		for x in range(-42, 43):
			var d := x * x / 1700.0 + y * y / 330.0
			if d < 1.0 and bayer(x, y) < 1.15 - d * 0.9:
				raw(x, y, Color(ICE[4], 0.20 if d > 0.5 else 0.34))
	for p: Array in [[-24, -8, 9], [-8, 10, 7], [21, -10, 8], [28, 7, 10], [3, -14, 5], [-32, 6, 5]]:
		var r := int(p[2])
		for y in range(-r, r + 2):
			for x in range(-r, r + 1):
				var e := absf(x + y * 0.3) + absf(y) * 1.5 + (h((x + int(p[0])) >> 1, 1, 77) - 0.5) * 2.0
				if e < r:
					raw(int(p[0]) + x, int(p[1]) + y, Color(ICE[5 if y < 0 and e > r - 2.0 else (1 if e > r - 1.6 else (4 if x + y < 0 else 3))], 0.77))
				elif e < r + 2.2 and y > 0:
					raw(int(p[0]) + x, int(p[1]) + y, Color(ICE[0] if e < r + 1.2 else Color(SHADE), 0.72))


## Barragem deitada (canal que corre para o sul): 64 px de margem a margem, a água vem de cima. Blocos de gelo prensados e
## lascas de basalto de um lado e do outro da pedra, rentes o bastante para andar por cima.
func dam_across() -> void:
	_dam(false)


func dam_down() -> void:
	_dam(true)


func _dam(down: bool) -> void:
	var slabs: Array[Vector4i] = []
	for k in 26:
		slabs.append(Vector4i(rng.randi_range(-32, 32), rng.randi_range(-5, 6), rng.randi_range(4, 8), rng.randi_range(0, 5)))
	slabs.sort_custom(func(a: Vector4i, b: Vector4i) -> bool: return (a.x if down else a.y) < (b.x if down else b.y))
	for s in slabs:
		var cx := s.y if down else s.x
		var cy := s.x - 18 if down else s.y
		for y in range(-s.z, s.z + 3):
			for x in range(-s.z, s.z + 1):
				var e := absf(x + y * (0.5 if s.w & 1 else -0.4)) + absf(y) * 1.35
				var pal := ROCK if s.w == 5 else ICE
				if e < s.z:
					raw(cx + x, cy + y, Color(pal[5 if e > s.z - 1.6 and y < 1 else (4 if x < 0 else 3)] if pal == ICE else pal[4 if y < 0 else 2], 0.77))
				elif y > 0 and e < s.z + 2.4:
					raw(cx + x, cy + y, Color(pal[1 if e < s.z + 1.4 else 0], 0.77))


## Água que salta quando a pedra cai: coroa, colunas, gotas. Quatro quadros.
func splash(f: int) -> void:
	var tall: int = [15, 34, 40, 20][f]
	var wide: int = [20, 26, 34, 42][f]
	for k in 15:
		var x := -wide + k * wide * 2 / 14
		var top := int(tall * (0.45 + 0.55 * h(k, 1, 79)) * (1.0 - absf(x) / (wide * 1.7)))
		if f < 3:
			for j in top:
				var half := 2 if j < top * 0.6 else 1
				if f == 2 and j < top * 0.45:
					continue
				for i in range(-half, half + 1):
					raw(x + i + int(x * j * 0.012), 4 - j, FOAM if i < 1 else ICE[3])
		for d in f * 2 + 1:
			var px := x + rng.randi_range(-6, 6)
			var py := 2 - int(tall * rng.randf_range(0.3, 1.2))
			raw(px, py, FOAM)
			raw(px, py + 1, ICE[4])
			raw(px + 1, py + 1, ICE[2])
	for a in 60:
		var q := a * TAU / 60.0
		if h(a >> 1, f, 80) < 0.75:
			raw(roundi(cos(q) * wide), 5 + roundi(sin(q) * wide * 0.36), FOAM)
			raw(roundi(cos(q) * (wide - 1)), 5 + roundi(sin(q) * (wide * 0.36 - 1)), ICE[3])
