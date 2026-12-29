extends "res://tools/paint_fuchsia.gd"

## Peças da arena do Koga (plano 2026-12-28-fuchsia-visual), com os pincéis do atlas da aldeia.
## assets/arena/fuchsia/block.png: biombo de 5 tiles, de 3 tiles, barris em repouso e chiando (96 × 64, pé em (48, 54)). O pé é a
## borda de baixo dos tiles sólidos (ArenaBlock).
## Gerar com godot --headless --script tools/paint_fuchsia_arena.gd e reimportar.
const LACQUER: Array[Color] = [Color("150e14"), Color("2c1a24"), Color("4a2530"), Color("733440"), Color("a85a55")]
const GOLDLEAF: Array[Color] = [Color("7d6236"), Color("a98a4e"), Color("cbae6d"), Color("e2cb90"), Color("f2e4b8")]
const SUMI: Array[Color] = [Color("26233c"), Color("423d5e"), Color("6a6488"), Color("9992ab")]


func _initialize() -> void:
	atlas = Image.create(384, 64, false, Image.FORMAT_RGBA8)
	clip = Rect2i(-48, -54, 96, 64)
	var jobs: Array[Callable] = [screen.bind(5), screen.bind(3), pair.bind(false), pair.bind(true)]
	for i in jobs.size():
		rng.seed = 9600 + mini(i, 2)
		origin = Vector2i(i * 96 + 48, 54)
		jobs[i].call()
	atlas.save_png("res://assets/arena/fuchsia/block.png")
	quit()


## Biombo de `n` folhas em zigue-zague: cada folha é um plano inclinado (o pé e o topo sobem ou descem 4 px), a que olha para a luz
## clara e a outra na sombra. Folha de ouro com a serra, o lago, a lua e o bambu pintados a nanquim, atravessando as folhas.
func screen(n: int) -> void:
	var wide := 16
	var x0 := -n * wide / 2
	for x in range(x0, -x0): # sombra no tatame, que acompanha as dobras
		var u := _fold(x - x0, wide)
		for j in range(-3, 6):
			var y := -2 - int(u * 5.0) + j
			if bayer(x, y) < 0.95 - maxf(0.0, j - 2) * 0.28:
				raw(x + 4, y, Color(COOL, 0.46))
	var moon := Vector2(x0 + n * wide * 0.70, -31.0)
	for x in range(x0, -x0):
		var k := (x - x0) / wide
		var r := (x - x0) % wide
		var lift := int(_fold(x - x0, wide) * 5.0)
		var foot := -1 - lift
		var lit := k % 2 == 0
		for y in range(foot - 36, foot + 1):
			var v := y - (foot - 36) # 0 no topo
			var c: Color
			if v < 2:
				c = LACQUER[4 if v == 0 else 3]
			elif v > 33:
				c = LACQUER[2 if v == 34 else 1] if r > 0 and r < wide - 1 else LACQUER[0]
			elif r == 0 or r == wide - 1:
				c = LACQUER[3 if r == 0 and lit else 1]
				if v in [5, 6, 29, 30]: # dobradiça
					c = GOLDLEAF[4 if v % 2 else 2]
			elif v == 2 or v == 33:
				c = LACQUER[1]
			else:
				var wy := y + lift # a pintura acompanha a folha
				var tone := 3 if h(x / 6, wy / 6, 9611) < 0.62 else 2 # quadros de folha de ouro
				var ridge := -14.0 - 9.0 * pow(absf(sin(x * 0.062 + 0.5)), 1.6)
				if Vector2(x, wy).distance_to(moon) < 5.0:
					tone = 5
				c = GOLDLEAF[tone] if tone < 5 else PLASTER[4].lightened(0.35)
				if wy > ridge + 9.0: # névoa no pé da serra
					c = GOLDLEAF[4]
				elif wy > ridge:
					c = SUMI[1 if wy < ridge + 1.5 else (2 if wy < ridge + 6.0 else 3)]
				if wy > -8:
					c = SUMI[3 if posmod(wy, 3) == 0 and h(x / 5, wy, 9612) < 0.6 else 2] # lago
			if not lit:
				c = c.darkened(0.24)
			raw(x, y, c)
	for x: int in [x0 + 9, x0 + 12, -x0 - 9] if n > 3 else [x0 + 8]: # colmos de bambu em primeiro plano
		for wy in range(-33, -5):
			for i in 2:
				if posmod(wy, 8) != 0:
					raw(x + i, wy - int(_fold(x + i - x0, wide) * 5.0), SUMI[1 - i])
		for q in 5:
			var ly := -31 + q * 4
			for j in 4:
				var lx := x + (1 + j if q % 2 else -j)
				var r := posmod(lx - x0, wide)
				if r > 0 and r < wide - 1:
					raw(lx, ly + j / 2 - int(_fold(lx - x0, wide) * 5.0), SUMI[0])
	outline(LACQUER[0])
	for k in range(0, n + 1): # pés de latão
		var x := x0 + k * wide
		var y := -int(_fold(k * wide, wide) * 5.0)
		box(x - 1, y - 1, 3, 2, GOLDLEAF[1])
		raw(x - 1, y - 1, GOLDLEAF[4])


## 0 na dobra da frente, 1 na de trás.
func _fold(x: int, wide: int) -> float:
	var m := posmod(x, wide * 2)
	return float(m if m < wide else wide * 2 - m) / wide


## Dois barris no estrado, amarrados; chiando, a tampa salta e a fresta mostra o veneno.
func pair(hiss: bool) -> void:
	for y in range(-6, 6):
		for x in range(-20, 26):
			if pow((x - 3) / 22.0, 2.0) + pow(y / 5.5, 2.0) < 1.0 and bayer(x, y) < 0.9:
				raw(x, y, Color(COOL, 0.46))
	for x in range(-19, 20): # estrado
		for j in 4:
			raw(x, -3 + j, HINOKI[4 if j == 0 else (2 if j < 3 else 0)] if posmod(x, 8) else HINOKI[0])
	for s: int in [-1, 1]:
		cask(s * 9, -3, 9, 20)
		if hiss:
			var y := -23
			oval(s * 9, y, 8, 3, Color("2a4a12"))
			oval(s * 9, y, 7, 2, Color("a8e04a"))
			oval(s * 9 - 1, y, 4, 1, Color("ecffb0"))
			oval(s * 9 + 1, y - 6, 8, 3, CHAR[0])
			oval(s * 9 + 1, y - 7, 8, 3, CHAR[5])
			oval(s * 9 + 1, y - 7, 7, 2, CHAR[3])
	for x in range(-17, 18): # corda
		var y := -9 + int(absf(sin(x * 0.17)) * 1.5)
		raw(x, y, HINOKI[5 if posmod(x, 3) else 3])
		raw(x, y + 1, HINOKI[2])
	outline(CHAR[0])
