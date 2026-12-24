extends "res://tools/paint_victory.gd"

## Atlas do Ginásio de Violet (plano 2026-12-24-johto, J2): assets/maps/violet.png, células de 96 × 80 px de arte com o pé em
## (48, 58), em 4 colunas, na ordem de VioletArt.Piece. Luz da manhã, do noroeste; alfa < 0,78 é chão e não encobre ninguém. O
## pano das birutas não está aqui: é do VioletFlags, que o estica com o vento.
## Gerar com godot --headless --script tools/paint_violet.gd e reimportar.
const PALE: Array[Color] = [Color("4a3426"), Color("7c5c42"), Color("a98460"), Color("ccaa80"), Color("e6cca2"), Color("fbeecb")]
const GLAZE: Array[Color] = [Color("1f1a48"), Color("342c74"), Color("4f47a0"), Color("7269c4"), Color("a09be2"), Color("d6d6fa")]
const TEAL: Array[Color] = [Color("0f3340"), Color("1c5562"), Color("2f7f88"), Color("54a9a8"), Color("8fd2c6"), Color("d2f4e6")]
const WHITE: Array[Color] = [Color("5a6484"), Color("8d99b8"), Color("bcc8dc"), Color("dfe8f2"), Color("f6fafc"), Color("ffffff")]
const RUST: Array[Color] = [Color("4c1620"), Color("83252c"), Color("b83e38"), Color("dc6650"), Color("f29a78"), Color("ffd2b0")]
const PINE: Array[Color] = [Color("12332c"), Color("1f5340"), Color("357a50"), Color("5da25e"), Color("93c878"), Color("d0eda4")]
const DUSK := Color("2a2140") ## contorno: roxo escuro, não preto


func _initialize() -> void:
	var jobs: Array[Callable] = [sock_pole, cage, perch_t, dovecote,
		great_nest, bird_statue, kite_rack, vane,
		sacks, tile_stack, lattice, pinwheels,
		bonsai, chimes, cage_low, telescope,
		feathers, nest_low, tiles_low, seeds,
		coil, cushion, flowers, kite_low,
		patch, bowls, wings, chart]
	atlas = Image.create(W * 4, H * ceili(jobs.size() / 4.0), false, Image.FORMAT_RGBA8)
	for i in jobs.size():
		rng.seed = 8100 + i
		origin = Vector2i((i % 4) * W + 48, (i / 4) * H + 58)
		jobs[i].call()
	var err := atlas.save_png("res://assets/maps/violet.png")
	ride_feather()
	quit(err)


## A pena que leva o jogador na corrente: dois quadros de 64 × 64, deitada (para o leste) e em pé (para o sul).
func ride_feather() -> void:
	atlas = Image.create(128, 64, false, Image.FORMAT_RGBA8)
	clip = Rect2i(-32, -32, 64, 64)
	for f in 2:
		origin = Vector2i(32 + f * 64, 32)
		for u in range(-28, 27):
			var k := (u + 28) / 54.0
			var w := sin(PI * pow(k, 0.75)) * 10.0
			var bow := roundi(sin(k * PI) * 3.0)
			for v in range(-ceili(w), ceili(w) + 1):
				if absf(v) > w or (absf(v) > w * 0.55 and (u + absi(v)) % 9 == 0):
					continue
				var c: Color = GLAZE[4 if v < 0 else 3] if k < 0.3 else WHITE[5 if v < -2 else (4 if v < 1 else 3)]
				if absf(v) > w - 1.4:
					c = GLAZE[2]
				_pen(f, u, v - bow, c)
			_pen(f, u, -bow, GLAZE[1])
		for u in range(26, 31):
			_pen(f, u, 0, GOLD[3])
		outline(DUSK, 32)
	atlas.save_png("res://assets/maps/violet_feather.png")


func _pen(f: int, u: int, v: int, c: Color) -> void:
	raw(u if f == 0 else v, v if f == 0 else u, c)


## O pé da peça no assoalho claro: sombra comprida de manhã para sudeste e poeira e palha juntas na base.
func ground(w: int, hh := 5) -> void:
	for j in range(-hh, hh + 4):
		for i in range(-w, w + 12):
			var q := Vector2(i - 5 - j * 0.6, j - 1)
			var d := q.x * q.x / (w * w) + q.y * q.y / (hh * hh)
			if d < 1.0 - bayer(i, j) * 0.3 and at(i, j + 1).a < 0.1:
				raw(i, j + 1, Color(0.20, 0.14, 0.36, 0.5 if d < 0.55 else 0.32))
	for k in w / 2:
		var x := rng.randi_range(-w - 2, w + 2)
		var y := rng.randi_range(1, hh)
		for i in rng.randi_range(2, 5):
			raw(x + i, y - (i / 3), Color(STRAW[4 if i % 2 == 0 else 3], 0.76))


func done() -> void:
	outline(DUSK)


## Pena: haste curva e barbas. `a`: ângulo; `n`: comprimento.
func plume_at(x: float, y: float, a: float, n: int, pal: Array[Color], alpha := 1.0) -> void:
	var d := Vector2.from_angle(a)
	var s := d.orthogonal()
	for k in n * 2:
		var t := k / (n * 2.0)
		var w := sin(PI * minf(1.0, t * 0.9 + 0.12)) * n * 0.22
		var c := Vector2(x, y) + d * (t * n) + s * sin(t * 2.2) * n * 0.10
		for m in range(-ceili(w), ceili(w) + 1):
			if absf(m) > w:
				continue
			var q := (c + s * m).round()
			raw(int(q.x), int(q.y), Color(pal[5 if m < 0 else (3 if t < 0.72 else 2)], alpha))
		var r := c.round()
		raw(int(r.x), int(r.y), Color(pal[1], alpha))


## Mastro da biruta: pé de pedra clara, mastro listrado e o aro onde o pano prende (o pano é do VioletFlags).
func sock_pole() -> void:
	ground(13, 4)
	block(-8, 4, 17, 4, 3, WHITE, -1)
	block(-5, 0, 11, 3, 2, GLAZE)
	for y in range(-52, -3):
		var red := ((y + 60) / 7) % 2 == 0
		var pal := RUST if red else WHITE
		raw(-1, y, pal[4])
		raw(0, y, pal[3])
		raw(1, y, pal[1])
	part(disc(0, -54, 2.6, 2.6), GOLD)
	part(rect(-3, -50, 7, 2), IRON, 1)
	done()


## Gaiola alta de porta aberta: vazia, só com o poleiro.
func cage() -> void:
	ground(20)
	block(-17, 4, 34, 5, 4, PALE)
	box(-15, -34, 30, 32, Color(0.27, 0.22, 0.42, 0.80))
	for x in range(-15, 16, 5):
		for y in range(-36 - roundi(sqrt(maxf(0.0, 225.0 - x * x)) * 0.55), -2):
			raw(x, y, GOLD[4])
			raw(x + 1, y, GOLD[1])
	for y in [-34, -19, -4]:
		box(-16, y, 33, 1, GOLD[4])
		box(-16, y + 1, 33, 1, GOLD[1])
	for a in 25: # cúpula
		var p := Vector2(cos(PI * a / 24.0) * 16.0, -sin(PI * a / 24.0) * 10.0 - 35.0)
		raw(roundi(p.x), roundi(p.y), GOLD[4])
		raw(roundi(p.x), roundi(p.y) + 1, GOLD[2])
	box(-9, -12, 19, 2, PALE[4])
	box(-9, -11, 19, 1, PALE[1])
	line(0, -44, 0, -34, GOLD[3])
	part(disc(0, -48, 3.0, 3.0), GOLD, 1)
	# porta aberta para a frente
	part(PackedVector2Array([Vector2(16, -30), Vector2(24, -26), Vector2(24, -5), Vector2(16, -9)]), GOLD, -1)
	for y in range(-24, -9, 4):
		line(18, y - 1, 22, y + 1, GOLD[0])
	plume_at(-6, -5, -0.2, 9, WHITE)
	done()


## Poleiro em T com duas argolas, comedouro e pena presa.
func perch_t() -> void:
	ground(15, 4)
	block(-10, 4, 21, 4, 3, PALE, -1)
	part(rect(-2, -38, 5, 40), PALE)
	part(rect(-22, -40, 45, 5), PALE, 1)
	box(-22, -38, 6, 3, GLAZE[3])
	box(17, -38, 6, 3, GLAZE[3])
	for s: int in [-14, 14]:
		line(s, -35, s, -31, STRAW[2])
		for a in 20:
			var p := Vector2.from_angle(TAU * a / 20.0) * 5.0 + Vector2(s, -26)
			raw(roundi(p.x), roundi(p.y), GOLD[4 if a > 9 and a < 17 else 2])
	part(PackedVector2Array([Vector2(3, -20), Vector2(13, -20), Vector2(11, -14), Vector2(3, -14)]), TEAL)
	box(4, -20, 8, 1, STRAW[5])
	plume_at(-1, -22, 2.5, 10, GLAZE)
	done()


## Pombal: casinha branca de telhado vidrado no poste, com três bocas.
func dovecote() -> void:
	ground(17, 4)
	block(-9, 4, 18, 4, 3, WHITE, -1)
	part(rect(-3, -20, 7, 22), PALE)
	part(rect(-16, -38, 33, 17), WHITE)
	part(rect(-18, -22, 37, 3), PALE, 1)
	for x: int in [-11, -1, 9]:
		part(disc(x, -31, 3.2, 4.0), DUSKY)
		box(x - 3, -26, 8, 1, PALE[2])
	part(PackedVector2Array([Vector2(-22, -37), Vector2(-8, -52), Vector2(9, -52), Vector2(23, -37)]), GLAZE)
	for r in 4: # fiadas de telha
		var y := -48 + r * 4
		var half := 9 + r * 4
		for x in range(-half, half + 1):
			raw(x, y, GLAZE[1])
			if posmod(x + r * 2, 5) == 0:
				raw(x, y + 1, GLAZE[1])
				raw(x + 1, y + 1, GLAZE[4])
	part(rect(-7, -55, 15, 4), GLAZE, 1)
	# pombo na janela do meio
	part(disc(0, -30, 2.4, 2.4), WHITE, 1)
	raw(1, -31, DUSK)
	raw(3, -30, GOLD[3])
	done()

const DUSKY: Array[Color] = [Color("17122c"), Color("211a3e"), Color("2c2350"), Color("382d62"), Color("463a74"), Color("5a4c8c")]


## Ninho enorme de galhos e palha com três ovos: ocupa o chão.
func great_nest() -> void:
	ground(38, 7)
	part(PackedVector2Array([Vector2(-36, -12), Vector2(-22, -19), Vector2(22, -19), Vector2(36, -12), Vector2(32, 0), Vector2(16, 5), Vector2(-16, 5), Vector2(-32, 0)]), STRAW, -1)
	part(disc(0, -13, 26, 7), STRAW, -3)
	for e: Vector2 in [Vector2(-11, -18), Vector2(9, -19), Vector2(-1, -15)]:
		part(disc(e.x, e.y, 6.0, 7.5), WHITE)
		for k in 4:
			raw(int(e.x) - 3 + k * 2, int(e.y) - 2 + (k * 5) % 6, GLAZE[4])
	for k in 110: # galhos trançados na beira
		var a := rng.randf() * TAU
		var c := Vector2(cos(a) * rng.randf_range(27, 35), -8 + sin(a) * rng.randf_range(7, 11))
		if c.y < -12 and absf(c.x) < 22:
			continue
		var dir := Vector2(-sin(a), cos(a) * 0.35).rotated(rng.randf_range(-0.5, 0.5))
		var tone := rng.randi_range(1, 5)
		for s in rng.randi_range(5, 11):
			var q := (c + dir * s).round()
			if at(int(q.x), int(q.y)).a > 0.78:
				raw(int(q.x), int(q.y), STRAW[tone])
	for k in 7:
		line(-30 + k * 10, 0, -35 + k * 11, -5 - k % 3 * 3, PALE[1 + k % 3])
	plume_at(24, -9, -0.7, 13, GLAZE)
	plume_at(-27, -10, -2.3, 11, WHITE)
	done()


## Ave de bronze dourado de asas abertas, sobre o pedestal com o emblema.
func bird_statue() -> void:
	ground(25, 6)
	block(-19, 4, 39, 5, 4, WHITE, -1)
	block(-14, -3, 29, 10, 4, GLAZE)
	part(disc(0, -8, 4, 3.4), GOLD)
	for s: int in [-1, 1]:
		for k in 5: # rêmiges
			part(PackedVector2Array([Vector2(s * (4 + k * 3), -34 + k), Vector2(s * (13 + k * 4), -53 + k * 6), Vector2(s * (16 + k * 4), -49 + k * 6), Vector2(s * (9 + k * 3), -27 + k)]), GOLD, 0 if s < 0 else -1)
		part(PackedVector2Array([Vector2(s * 2, -36), Vector2(s * 13, -48), Vector2(s * 18, -44), Vector2(s * 7, -28)]), GOLD, 1 if s < 0 else 0)
	part(PackedVector2Array([Vector2(-3, -22), Vector2(4, -22), Vector2(9, -13), Vector2(4, -15), Vector2(0, -12), Vector2(-4, -15), Vector2(-8, -13)]), GOLD, -1)
	part(PackedVector2Array([Vector2(-3, -40), Vector2(4, -40), Vector2(8, -32), Vector2(7, -24), Vector2(3, -18), Vector2(-3, -18), Vector2(-7, -24), Vector2(-8, -32)]), GOLD)
	for r in 3:
		for k in 3 - r % 2:
			raw(-3 + k * 3 + r % 2, -31 + r * 4, GOLD[1])
			raw(-2 + k * 3 + r % 2, -30 + r * 4, GOLD[1])
	part(disc(0, -41, 5, 5), GOLD, 1)
	part(PackedVector2Array([Vector2(-3, -46), Vector2(-7, -53), Vector2(1, -48)]), RUST, 1)
	raw(-3, -42, DUSK)
	raw(3, -42, DUSK)
	part(PackedVector2Array([Vector2(-2, -40), Vector2(3, -40), Vector2(0, -35)]), PALE, 1)
	done()


func kite(x: int, y: int, r: int, pal: Array[Color], mark: Array[Color]) -> void:
	part(PackedVector2Array([Vector2(x, y - r), Vector2(x + r * 0.75, y), Vector2(x, y + r * 1.25), Vector2(x - r * 0.75, y)]), pal, 0, true, 0.02)
	line(x, y - r, x, y + roundi(r * 1.2), PALE[1])
	line(x - roundi(r * 0.7), y, x + roundi(r * 0.7), y, PALE[1])
	part(disc(x, y, r * 0.24, r * 0.24), mark, 1)


## Varal de pipas: três, com as rabiolas penduradas.
func kite_rack() -> void:
	ground(35, 6)
	for s: int in [-1, 1]:
		block(s * 32 - 5, 4, 11, 3, 2, PALE, -1)
		part(rect(s * 32 - 2, -44, 5, 46), PALE)
	part(rect(-35, -46, 71, 4), PALE, 1)
	kite(-18, -26, 14, RUST, WHITE)
	kite(1, -23, 13, WHITE, GLAZE)
	kite(19, -26, 14, TEAL, GOLD)
	for k in 3:
		var x := -18 + k * 19
		for j in 14:
			raw(x + roundi(sin(j * 0.7 + k) * 2.0), -10 + j - k % 2 * 2, STRAW[4])
			if j % 5 == 3:
				box(x - 2 + roundi(sin(j * 0.7 + k) * 2.0), -10 + j - k % 2 * 2, 4, 2, [RUST[3], GLAZE[3], TEAL[3]][k])
	done()


## Rosa dos ventos de ferro com o galo em cima.
func vane() -> void:
	ground(16, 5)
	block(-11, 4, 23, 5, 4, WHITE, -1)
	part(rect(-2, -36, 4, 36), IRON, 1)
	for s: int in [-1, 1]:
		line(0, -26, s * 15, -26, IRON[4])
		line(0, -25, s * 15, -25, IRON[1])
		part(disc(s * 17, -26, 3, 3), GLAZE, 1)
	part(PackedVector2Array([Vector2(-16, -42), Vector2(-9, -46), Vector2(-9, -44), Vector2(13, -44), Vector2(18, -48), Vector2(17, -37), Vector2(12, -40), Vector2(-9, -40), Vector2(-9, -38)]), IRON, 1)
	part(PackedVector2Array([Vector2(-7, -48), Vector2(-2, -49), Vector2(4, -53), Vector2(9, -56), Vector2(8, -47), Vector2(3, -44), Vector2(-4, -44)]), GOLD)
	part(disc(-7, -51, 3, 3), GOLD, 1)
	box(-9, -55, 4, 2, RUST[3])
	raw(-11, -51, RUST[4])
	done()


## Sacos de sementes e caixote.
func sacks() -> void:
	ground(27, 6)
	block(3, 3, 24, 13, 7, PALE)
	line(4, -6, 26, 2, PALE[1])
	for s: Vector2 in [Vector2(-13, -8), Vector2(12, -23), Vector2(-3, -5)]:
		part(PackedVector2Array([Vector2(s.x - 5, s.y - 11), Vector2(s.x + 5, s.y - 11), Vector2(s.x + 11, s.y + 1), Vector2(s.x + 9, s.y + 9), Vector2(s.x - 9, s.y + 9), Vector2(s.x - 11, s.y + 1)]), CANVAS, 1)
		part(rect(int(s.x) - 5, int(s.y) - 14, 11, 4), CANVAS, 1)
		box(int(s.x) - 5, int(s.y) - 11, 11, 1, RUST[2])
		part(disc(s.x, s.y + 1, 3, 3.6), GOLD, 0)
	box(-7, -15, 9, 2, GOLD[4])
	done()


## Pilha de telhas vidradas, como as do beiral.
func tile_stack() -> void:
	ground(23, 6)
	for r in 5:
		for c in 4 - r / 2:
			var x := -22 + c * 12 + r * 3
			var y := 3 - r * 6
			part(PackedVector2Array([Vector2(x, y), Vector2(x + 1, y - 5), Vector2(x + 5, y - 8), Vector2(x + 9, y - 5), Vector2(x + 11, y)]), GLAZE, 0 if (r + c) % 3 > 0 else 1)
			box(x + 4, y - 3, 4, 3, DUSKY[1])
	done()


## Treliça de madeira com glicínias: quebra-vento.
func lattice() -> void:
	ground(41, 5)
	for x: int in [-38, 0, 38]:
		block(x - 4, 4, 9, 3, 2, WHITE, -1)
		part(rect(x - 2, -36, 5, 38), PALE)
	part(rect(-41, -39, 83, 4), PALE, 1)
	part(rect(-38, -7, 77, 4), PALE)
	for k in range(-36, 38, 8):
		for j in 27:
			var a := k + j
			if at(a, -34 + j).a < 0.1 and a < 37:
				raw(a, -34 + j, PALE[3])
				raw(a + 1, -34 + j, PALE[1])
			var b := k + 26 - j
			if b < 37 and b > -37:
				raw(b, -34 + j, PALE[4])
	for k in 9: # cachos
		var x := -36 + k * 9
		var n := 8 + (k * 7) % 11
		for j in n:
			var w := roundi(3.0 * (1.0 - float(j) / n))
			for i in range(-w, w + 1):
				raw(x + i, -36 + j, GLAZE[clampi(5 - absi(i) - j / 5 + (i + j) % 2, 2, 5)])
		part(disc(x + 3, -38, 3, 2), PINE, 1)
	done()


func pinwheel(x: int, y: int, r: int, pal: Array[Color], turn: float) -> void:
	for k in 4:
		var a := turn + TAU * k / 4.0
		var p := Vector2.from_angle(a) * r
		var q := Vector2.from_angle(a + 0.85) * r * 0.62
		part(PackedVector2Array([Vector2(x, y), Vector2(x, y) + p, Vector2(x, y) + q]), pal if k % 2 == 0 else WHITE, 0, true, 0.0)
	raw(x, y, GOLD[5])
	raw(x + 1, y, GOLD[3])


## Canteiro de cata-ventos.
func pinwheels() -> void:
	ground(27, 5)
	block(-24, 4, 49, 6, 4, PALE)
	box(-22, -5, 45, 2, PALE[0])
	for k: Vector2i in [Vector2i(-16, -26), Vector2i(1, -36), Vector2i(17, -25)]:
		part(rect(k.x - 1, k.y, 3, -4 - k.y), PALE, 0, false, 0.0)
	pinwheel(-16, -27, 13, RUST, 0.3)
	pinwheel(17, -26, 13, TEAL, 0.9)
	pinwheel(1, -40, 14, GLAZE, 0.1)
	done()


## Pinheiro anão que o vento penteou.
func bonsai() -> void:
	ground(22, 5)
	part(PackedVector2Array([Vector2(-17, -9), Vector2(17, -9), Vector2(13, 4), Vector2(-13, 4)]), TEAL)
	part(rect(-19, -12, 39, 4), TEAL, 1)
	box(-15, -11, 31, 2, PINE[1])
	part(PackedVector2Array([Vector2(-6, -11), Vector2(1, -11), Vector2(3, -21), Vector2(11, -31), Vector2(6, -33), Vector2(-3, -22)]), PALE, -1)
	for c: Vector4 in [Vector4(16, -31, 14, 6), Vector4(2, -39, 15, 7), Vector4(22, -42, 11, 5), Vector4(-9, -27, 9, 5)]:
		part(disc(c.x, c.y, c.z, c.w), PINE, 0, true, 0.22)
		for k in 6:
			raw(int(c.x + c.z) - k * 4, int(c.y - c.w) + 3 + k % 2, PINE[5])
	done()


## Mensageiros do vento: arco com tubos de latão e vidros.
func chimes() -> void:
	ground(25, 5)
	for s: int in [-1, 1]:
		block(s * 21 - 5, 4, 11, 3, 2, WHITE, -1)
		part(rect(s * 21 - 2, -44, 5, 46), GLAZE)
	part(PackedVector2Array([Vector2(-29, -48), Vector2(-20, -45), Vector2(20, -45), Vector2(29, -48), Vector2(27, -41), Vector2(-27, -41)]), GLAZE, 1)
	for k in 6:
		var x := -15 + k * 6
		var n := 12 + [6, 12, 3, 14, 8, 11][k] as int
		line(x + 1, -41, x + 1, -36, STRAW[4])
		part(rect(x, -36, 3, n), GOLD if k % 2 == 0 else TEAL, 0, true, 0.0)
	done()


## Gaiola baixa tombada, com a tampa ao lado.
func cage_low() -> void:
	ground(23, 6)
	part(disc(0, -10, 22, 13), DUSKY, -1)
	for k in 9:
		var x := -20 + k * 5
		var half := sqrt(maxf(0.0, 1.0 - x * x / 484.0)) * 13.0
		for y in range(roundi(-10 - half), roundi(-10 + half)):
			raw(x, y, GOLD[4 if y < -12 else 2])
	for a in 60:
		var p := Vector2.from_angle(TAU * a / 60.0)
		raw(roundi(p.x * 22), -10 + roundi(p.y * 13), GOLD[4 if p.y < 0 else 1])
		raw(roundi(p.x * 21), -10 + roundi(p.y * 12), GOLD[3])
	part(PackedVector2Array([Vector2(18, -18), Vector2(27, -14), Vector2(27, 2), Vector2(18, 0)]), PALE)
	plume_at(-30, 2, -0.3, 11, RUST)
	done()


## Luneta de latão no tripé, virada para a cidade.
func telescope() -> void:
	ground(18, 5)
	for l: Array in [[-13, 3], [2, 5], [15, 2]]:
		line(0, -23, l[0], l[1], PALE[4])
		line(1, -23, l[0] + 1, l[1], PALE[3])
		line(2, -23, l[0] + 2, l[1], PALE[1])
	part(disc(1, -24, 4, 3.4), IRON, 1)
	part(PackedVector2Array([Vector2(-20, -26), Vector2(12, -41), Vector2(16, -34), Vector2(-17, -21)]), GOLD)
	part(PackedVector2Array([Vector2(12, -43), Vector2(22, -47), Vector2(27, -37), Vector2(16, -32)]), GLAZE)
	part(PackedVector2Array([Vector2(-25, -25), Vector2(-20, -27), Vector2(-17, -21), Vector2(-22, -19)]), IRON)
	line(22, -46, 26, -38, WHITE[5])
	done()


func soft(x: int, y: int, w: int, hh: int) -> void:
	for j in range(-hh, hh + 1):
		for i in range(-w, w + 1):
			if float(i * i) / (w * w) + float(j * j) / (hh * hh) < 1.0 and at(x + i, y + j).a < 0.1:
				raw(x + i, y + j, Color(0.22, 0.16, 0.36, 0.40))


## Peça de chão pronta: o que era opaco vira chão (alfa 0,77) e ganha a sombra fina em volta.
func flat() -> void:
	for y in range(-40, 20):
		for x in range(-46, 46):
			var c := at(x, y)
			if c.a > 0.77:
				raw(x, y, Color(c, 0.77))
	for y in range(18, -40, -1):
		for x in range(45, -46, -1):
			if at(x, y).a < 0.1 and at(x - 1, y - 1).a > 0.7:
				raw(x, y, Color(0.22, 0.16, 0.36, 0.45))


func feathers() -> void:
	for f: Array in [[-24, -3, 0.2, 14, WHITE], [6, -7, -0.6, 16, GLAZE], [-6, 6, 0.5, 11, RUST], [22, 5, 2.7, 12, WHITE]]:
		plume_at(f[0], f[1], f[2], f[3], f[4])
	flat()


func nest_low() -> void:
	part(disc(0, 0, 14, 7), STRAW, -1)
	part(disc(0, -1, 9, 4), STRAW, -3)
	part(disc(-3, -2, 3, 3.4), WHITE)
	part(disc(3, -1, 3, 3.4), WHITE)
	for k in 16:
		var a := TAU * k / 16.0
		line(roundi(cos(a) * 11), roundi(sin(a) * 6), roundi(cos(a + 0.5) * 17), roundi(sin(a + 0.5) * 8), STRAW[3 + k % 3])
	flat()


func tiles_low() -> void:
	for t: Array in [[-20, 0], [-3, 6], [8, -4], [22, 5]]:
		var x: int = t[0]
		var y: int = t[1]
		part(PackedVector2Array([Vector2(x - 7, y + 3), Vector2(x - 5, y - 3), Vector2(x, y - 5), Vector2(x + 6, y - 2), Vector2(x + 7, y + 3)]), GLAZE, x % 2)
	flat()


func seeds() -> void:
	for k in 90:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var x := roundi(cos(a) * r * 24)
		var y := roundi(sin(a) * r * 9)
		raw(x, y, [GOLD[4], GOLD[3], PALE[1], STRAW[5]][k % 4])
		raw(x + 1, y, PALE[0])
	part(PackedVector2Array([Vector2(17, -7), Vector2(29, -10), Vector2(33, -2), Vector2(24, 3)]), CANVAS, 1)
	flat()


func coil() -> void:
	for r in 4:
		for a in 90:
			var p := Vector2.from_angle(TAU * a / 90.0) * Vector2(18 - r * 4, 8 - r * 1.8)
			raw(roundi(p.x), roundi(p.y), STRAW[5 if (a / 3) % 2 == 0 else 2])
			raw(roundi(p.x), roundi(p.y) + 1, STRAW[1])
	for i in 18:
		raw(16 + i, 3 + roundi(sin(i * 0.5) * 2.0), STRAW[4])
	flat()


func cushion() -> void:
	part(PackedVector2Array([Vector2(-18, -4), Vector2(0, -8), Vector2(18, -4), Vector2(18, 4), Vector2(0, 8), Vector2(-18, 4)]), GLAZE, 0)
	part(disc(0, -1, 9, 4), GLAZE, 1)
	part(disc(0, -1, 2, 1.4), GOLD)
	for s: int in [-19, 19]:
		box(s - 1, 3, 3, 4, GOLD[3])
	flat()


func flowers() -> void:
	part(PackedVector2Array([Vector2(-16, -1), Vector2(16, -1), Vector2(13, 6), Vector2(-13, 6)]), PALE, -1)
	for k in 26:
		var x := rng.randi_range(-15, 14)
		var y := rng.randi_range(-10, -1)
		box(x, y, 3, 2, PINE[2 + k % 3])
	for k in 14:
		var x := rng.randi_range(-15, 13)
		var y := rng.randi_range(-12, -3)
		var c: Color = [GLAZE[4], WHITE[4], GLAZE[3]][k % 3]
		box(x, y + 1, 3, 1, c)
		box(x + 1, y, 1, 3, c)
		raw(x + 1, y + 1, GOLD[4])
	flat()


func kite_low() -> void:
	part(PackedVector2Array([Vector2(-22, 2), Vector2(-4, -9), Vector2(16, -1), Vector2(-2, 7)]), RUST, 1)
	line(-22, 2, 15, -1, PALE[1])
	line(-4, -8, -2, 7, PALE[1])
	part(disc(-3, -1, 4, 2.4), WHITE, 1)
	for i in 22:
		var y := 1 + roundi(sin(i * 0.6) * 3.0)
		raw(15 + i, y, STRAW[4])
		if i % 7 == 4:
			box(14 + i, y - 1, 4, 3, GLAZE[3])
	flat()


## Remendo do assoalho: tábuas novas, pregadas de atravessado.
func patch() -> void:
	for k in 3:
		part(PackedVector2Array([Vector2(-26 + k * 3, -8 + k * 6), Vector2(20 + k * 3, -9 + k * 6), Vector2(20 + k * 3, -4 + k * 6), Vector2(-26 + k * 3, -3 + k * 6)]), PALE, k % 2)
		for x: int in [-23, 17]:
			raw(x + k * 3, -6 + k * 6, IRON[1])
			raw(x + k * 3 + 1, -6 + k * 6, WHITE[4])
	flat()


func bowls() -> void:
	part(disc(-12, 0, 10, 5), TEAL)
	part(disc(-12, -2, 7.4, 2.8), WHITE, -1)
	line(-16, -3, -11, -3, WHITE[5])
	part(disc(13, 2, 9, 4.6), RUST)
	part(disc(13, 0, 6.6, 2.6), GOLD, 1)
	flat()


## Asas de lona de treino, dobradas no chão.
func wings() -> void:
	for s: int in [-1, 1]:
		for k in 4:
			part(PackedVector2Array([Vector2(s * 3, -5), Vector2(s * (30 - k * 4), -10 + k * 5), Vector2(s * (27 - k * 4), -4 + k * 5), Vector2(s * 3, 3)]), WHITE if k % 2 == 0 else TEAL, 0)
		line(s * 3, -6, s * 30, -11, PALE[1])
	part(rect(-3, -8, 7, 13), LEATHER, 1)
	flat()


## Carta dos ventos aberta, com a rosa e as setas.
func chart() -> void:
	part(PackedVector2Array([Vector2(-24, -8), Vector2(20, -10), Vector2(25, 6), Vector2(-21, 8)]), CANVAS, 1, true, 0.03)
	for k in 8:
		var d := Vector2.from_angle(TAU * k / 8.0)
		line(0, -1, roundi(d.x * (9 if k % 2 == 0 else 5)), -1 + roundi(d.y * (6 if k % 2 == 0 else 3)), GLAZE[1])
	part(disc(0, -1, 2, 1.4), RUST, 1)
	for y: int in [-5, 2]:
		line(-18, y, -12, y - 1, TEAL[1])
		line(13, y, 18, y - 1, TEAL[1])
	block(-28, 9, 9, 3, 2, IRON)
	flat()
