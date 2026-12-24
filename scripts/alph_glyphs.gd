class_name AlphGlyphs
extends RefCounted

## Alfabeto Unown das Ruínas de Alph (tools/paint_alph.py): recortes das folhas de letras e de lajes e os desenhos que o chão das
## câmaras (AlphMarks) e a arena (AlphSwarm) têm em comum. Px de arte × 2 = px de mundo.

const TEX := preload("res://assets/maps/alph_glyphs.png")
const SLAB_TEX := preload("res://assets/maps/alph_slab.png")
const CELL := 32
const SLAB_CELL := 56
## Linhas da folha de letras.
enum { CARVED, LIT, EMBER, ALIVE, BLINK, SHADOW }
## Colunas da folha de lajes; SAND é a primeira das quatro de areia.
enum { STONE, STONE_LIT, STONE_EMBER, SAND }
const HALF := 42.0 ## meia laje que conta como pisada, em px
const INK := Color(0.05, 0.03, 0.05, 0.85)
const BLUE: Array[Color] = [Color("0f1f46"), Color("3f9cf0"), Color("8fdcff"), Color("eafcff")]
const EMBERS: Array[Color] = [Color("3a0a18"), Color("a01830"), Color("f04040"), Color("ffb060")]


static func index_of(letter: String) -> int:
	return letter.unicode_at(0) - 65


static func region(n: int, row: int) -> Rect2:
	return Rect2(n * CELL, row * CELL, CELL, CELL)


static func slab_region(col: int, row := 0) -> Rect2:
	return Rect2(col * SLAB_CELL, row * SLAB_CELL, SLAB_CELL, SLAB_CELL)


## A letra `n` com o centro em `at`, `k` px de mundo por px de arte.
static func letter(on: CanvasItem, n: int, row: int, at: Vector2, k := 2.0, tint := Color.WHITE) -> void:
	var s := CELL * k
	on.draw_texture_rect_region(TEX, Rect2((at - Vector2(s, s) * 0.5).round(), Vector2(s, s)), region(n, row), tint)


static func slab(on: CanvasItem, col: int, row: int, at: Vector2, tint := Color.WHITE) -> void:
	on.draw_texture_rect_region(SLAB_TEX, Rect2(at - Vector2(SLAB_CELL, SLAB_CELL), Vector2(SLAB_CELL, SLAB_CELL) * 2.0), slab_region(col, row), tint)


static func on_slab(p: Vector2, at: Vector2) -> bool:
	var d := (p - at).abs()
	return d.x < HALF and d.y < HALF and d.x + d.y < HALF * 1.6


## Moldura quebrada em volta de uma laje: o aviso de "pise aqui" que não depende da cor. `beat` anda os traços.
static func frame(on: CanvasItem, at: Vector2, half: float, ink: Color, light: Color, beat: int) -> void:
	for side in 4:
		var d := Vector2.RIGHT.rotated(side * PI * 0.5)
		var n := Vector2(-d.y, d.x)
		for e in range(-5, 6):
			if posmod(e + beat, 4) == 3:
				continue
			var q := ((at + d * half + n * e * half * 0.155) * 0.5).round() * 2.0
			on.draw_rect(Rect2(q - Vector2(4, 4), Vector2(10, 10)), ink)
			on.draw_rect(Rect2(q - Vector2(2, 2), Vector2(6, 6)), light)


## Farol da letra seguinte: feixe de luz que sobe da laje, a letra grande flutuando e uma seta para baixo. Fica acima da horda.
static func beacon(on: CanvasItem, at: Vector2, n: int, row: int, ink: Color, light: Color, clock: float) -> void:
	var bob := roundf(sin(clock * 4.0) * 2.0) * 2.0
	for k in 7:
		var y := at.y - 24.0 - k * 10.0
		if (k + int(clock * 8.0)) % 3 != 0:
			on.draw_rect(Rect2(at.x - 30.0, y, 4, 6), Color(light, 0.75 - k * 0.09))
			on.draw_rect(Rect2(at.x + 26.0, y, 4, 6), Color(light, 0.75 - k * 0.09))
	var top := at + Vector2(0, -100.0 + bob)
	on.draw_rect(Rect2(top - Vector2(36, 36), Vector2(72, 72)), ink)
	on.draw_rect(Rect2(top - Vector2(36, 36), Vector2(72, 72)), light, false, 4.0)
	letter(on, n, row, top)
	for k in 6:
		var w := 24.0 - k * 4.0
		on.draw_rect(Rect2(at.x - w - 2.0, top.y + 38.0 + k * 4.0, w * 2.0 + 4.0, 6.0), ink)
	for k in 5:
		var w := 20.0 - k * 4.0
		on.draw_rect(Rect2(at.x - w, top.y + 38.0 + k * 4.0, w * 2.0, 4.0), light)


## Sinais das palavras, 11 × 11: LUZ (sol), PESO (bigorna), ECO (ondas) e, da maldição, FIM (pedra que cai), DOR (garras) e NÃO
## (barrado).
const ICONS: Array = [
	["....#.#....", ".#..#.#..#.", "..#.....#..", "....###....", "##.#####.##", "...#####...", "##.#####.##", "....###....", "..#.....#..", ".#..#.#..#.", "....#.#...."],
	["....###....", "...#...#...", "...#...#...", "..#######..", ".#########.", ".#########.", "###########", "###########", "###########", "###########", "..........."],
	["...........", "#..#....#..", ".#..#....#.", ".#..#.....#", ".#...#....#", ".#...#....#", ".#...#....#", ".#..#.....#", ".#..#....#.", "#..#....#..", "..........."],
	[".#...#...#.", ".#...#...#.", ".....#.....", "...#####...", "..#######..", ".#########.", ".#########.", "..#######..", "...#####...", "...........", "#.#.#.#.#.#"],
	["#...#...#..", "##..##..##.", ".#...#...#.", ".##..##..##", "..#...#...#", "..##..##..#", "...#...#...", "...##..##..", "....#...#..", "....#...#..", "..........."],
	["...#####...", "..#######..", ".##...####.", "##...###.##", "##..###..##", "##.###...##", "#####....##", ".###....##.", "..#######..", "...#####...", "..........."]]


static func icon(on: CanvasItem, n: int, at: Vector2, px: float, color: Color) -> void:
	for y in 11:
		var row: String = ICONS[n][y]
		var x := 0
		while x < 11:
			if row[x] != "#":
				x += 1
				continue
			var from := x
			while x < 11 and row[x] == "#":
				x += 1
			on.draw_rect(Rect2(at + Vector2(from, y) * px, Vector2(x - from, 1) * px), color)
