extends "res://tools/paint_sprout.gd"

## Arte da arena do Ancião Li (plano 2026-12-24-johto, J1): assets/arena/sprout/crest.png (o brasão do chão) e post.png (o poste de
## 2 × 2 tiles onde se firmar, quadros inteiro e rachado) e card.png (o fundo do
## cartão). Gerar com godot --headless --script tools/paint_sprout_arena.gd.


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute("res://assets/arena/sprout")
	crest()
	post()
	card()
	quit()


## Bellsprout de frente em laca: a flor, os olhos, o talo em S, as duas folhas e as raízes, num aro de laca vermelha.
func crest() -> void:
	atlas = Image.create(208, 208, false, Image.FORMAT_RGBA8)
	origin = Vector2i(104, 104)
	clip = Rect2i(-104, -104, 208, 208)
	for y in range(-104, 104):
		for x in range(-104, 104):
			var r := Vector2(x, y).length()
			if r > 96.0 and r < 103.0:
				raw(x, y, GOLD[3] if r > 100.0 or r < 97.5 else RED[2])
			elif r > 84.0 and r < 87.0:
				raw(x, y, RED[2])
	for k in 16: # gomos entre os aros
		var a := TAU * k / 16.0
		part(disc(cos(a) * 91.5, sin(a) * 91.5, 2.6, 2.6), GOLD, 0, true, 0.0)
	# talo
	for k in 90:
		var t := k / 89.0
		var x := roundi(sin(t * 4.6) * 9.0)
		var y := roundi(lerpf(-14.0, 58.0, t))
		for i in range(-3, 4):
			raw(x + i, y, LEAF[1] if absi(i) == 3 else LEAF[3 if i < 0 else 2])
	for s in [-1, 1]:
		part(PackedVector2Array([Vector2(s * 6, 18), Vector2(s * 26, -2), Vector2(s * 58, 0), Vector2(s * 70, 14), Vector2(s * 46, 28), Vector2(s * 20, 28)]), LEAF)
		line(s * 8, 19, s * 60, 12, LEAF[1])
		for k in 3: # raízes
			line(s * 2, 56, s * (12 + k * 11), 70 + k % 2 * 6, ROOT[4])
			line(s * 2, 57, s * (12 + k * 11), 71 + k % 2 * 6, ROOT[1])
	part(disc(0, -38, 35, 31), GOLD, 0, true, 0.05)
	part(disc(0, -22, 17, 12), RED, 1, true, 0.0)
	part(disc(0, -21, 11, 7), RED, -1, true, 0.0)
	for s in [-1, 1]:
		part(disc(s * 13, -46, 4.2, 5.6), IRON, -1, false, 0.0)
		raw(s * 13 - 1, -49, PAPER[5])
	for k in 5:
		line(-24 + k * 12, -64, -20 + k * 10, -58, GOLD[1])
	atlas.save_png("res://assets/arena/sprout/crest.png")


## Poste da arena, 64 × 88 por quadro, pé do retângulo sólido (2 × 2 tiles = 32 × 32 de arte) em (32, 80).
func post() -> void:
	atlas = Image.create(128, 88, false, Image.FORMAT_RGBA8)
	for f in 2:
		rng.seed = 7300
		origin = Vector2i(32 + f * 64, 80)
		clip = Rect2i(-32, -80, 64, 88)
		splint(26, 6, 5)
		shadow(5, 0, 26, 7)
		block(-16, 0, 32, 7, 24, GRANITE)
		block(-13, -8, 26, 4, 17, GRANITE, -1)
		part(PackedVector2Array([Vector2(-10, -66), Vector2(10, -66), Vector2(11, -16), Vector2(-11, -16)]), CEDAR, 0, true, 0.06)
		for y in range(-64, -16):
			for x in [-4, 3]:
				if h(x, y >> 2, 91) < 0.62:
					raw(x, y, CEDAR[1 if x > 0 else 2])
		block(-16, -64, 32, 6, 4, RED)
		for x in range(-13, 14, 5):
			raw(x, -66, GOLD[3])
		rope(-13, -42, 26)
		if f == 1:
			var x := -2
			for y in range(-60, -17):
				x += 1 if h(y >> 1, 3, 97) < 0.5 else -1
				x = clampi(x, -6, 6)
				raw(x, y, INK)
				raw(x + 1, y, INK)
				raw(x + 2, y, CEDAR[5])
			line(-14, -2, -6, -12, INK)
		else:
			sprout(-13, 1, 7)
		outline()
	atlas.save_png("res://assets/arena/sprout/post.png")


## Fundo do cartão, 480 × 270: o alto da torre à noite, com a lua na janela, os sinos e as lanternas na viga e o assoalho.
func card() -> void:
	rng.seed = 7400
	atlas = Image.create(480, 270, false, Image.FORMAT_RGBA8)
	origin = Vector2i(240, 210)
	clip = Rect2i(-240, -210, 480, 270)
	const NIGHT: Array[Color] = [Color("0f0b1c"), Color("181230"), Color("241c46"), Color("352a5e")]
	for y in range(-210, 60):
		for x in range(-240, 240):
			if y < 0: # parede de tábuas verticais
				var id := floori(x / 18.0)
				var col := CEDAR[1 if h(id, 0, 31) < 0.5 else 2].darkened(0.35 + 0.25 * clampf(-y / 210.0, 0.0, 1.0))
				if posmod(x, 18) == 0:
					col = INK
				elif h(x, floori(y / 14.0), 32) < 0.10:
					col = col.darkened(0.25)
				raw(x, y, col)
			else: # assoalho em fuga
				var depth := 1.0 + y / 26.0
				var u := x / depth
				var id := floori(u / 15.0)
				var col := CEDAR[2 if h(id, 1, 33) < 0.5 else 3].darkened(0.42 - minf(0.3, y / 200.0))
				if posmod(floori(u), 15) == 0:
					col = INK
				elif h(floori(u), floori(y / 5.0), 34) < 0.08:
					col = col.darkened(0.2)
				raw(x, y, col)
	for y in range(-160, -24): # janela redonda com a lua e o contorno das montanhas
		for x in range(-194, -56):
			var d := Vector2(x + 125, y + 92).length()
			if d < 58.0:
				var hill := -58.0 + 9.0 * sin(x * 0.09) + 6.0 * sin(x * 0.23 + 1.0)
				var col := NIGHT[clampi(int((y + 150) / 30.0 + h(x, y, 35) * 0.8), 0, 3)]
				if Vector2(x + 104, y + 112).length() < 17.0:
					col = PAPER[4] if Vector2(x + 109, y + 115).length() < 14.0 else PAPER[3]
				elif h(x, y, 36) < 0.006:
					col = PAPER[5]
				if y > hill:
					col = Color("0b0a16")
				raw(x, y, col)
			elif d < 64.0:
				raw(x, y, GOLD[2] if d > 62.0 else (RED[3] if y < -92 else RED[1]))
			elif d < 65.0:
				raw(x, y, INK)
	for k in [-1, 1]:
		part(rect(-125 + k * 20 - 1, -148, 3, 112), RED, 0, false)
	part(rect(-240, -196, 480, 13), RED)
	part(rect(-240, -183, 480, 4), GOLD)
	part(rect(-240, -5, 480, 6), DARKWOOD)
	for x in [-226, 34, 214]: # vigas em pé
		part(rect(x - 11, -210, 22, 212), CEDAR, 0, true, 0.06)
		part(rect(x - 14, -8, 28, 11), GRANITE)
		rope(x - 13, -70, 26)
	for x in [-30, 90, 164]:
		line(x, -179, x, -150, ROOT[4])
		bronze_bell(x, -128, 1.35, 0)
	for x in [-60, 0, 62, 126, 188]:
		line(x, -179, x, -170, INK)
		block(x - 6, -158, 12, 2, 2, DARKWOOD)
		for y in range(-170, -157):
			for i in range(-6, 6):
				var d := absf(i + 0.5) / 6.0 + absf(y + 164) / 9.0
				raw(x + i, y, LAMP[3 if d < 0.5 else (2 if d < 0.9 else 1)])
	for x in range(-236, 236, 23): # mato que entra pelas frestas
		if h(x, 7, 37) < 0.55:
			sprout(x, 40 + int(h(x, 8, 37) * 16.0), 5 + int(h(x, 9, 37) * 6.0))
	atlas.save_png("res://assets/arena/sprout/card.png")
