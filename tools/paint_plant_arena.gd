extends SceneTree

## Arte da arena do Zapdos, final da Usina (plano docs/plans/2026-12-23-zapdos-usina-entrada.md, S1f). Pixels de arte
## (1 = 2 px de mundo). Lê pilares e cabos de data/legend_finales.json: a arte sai sempre em cima das posições de jogo.
## Gerar com `godot --headless --path . --script res://tools/paint_plant_arena.gd` e reimportar (`--import`).
## Saída em assets/arena/plant/:
## - floor.png (2 × SIZE por SIZE): à esquerda o piso apagado; à direita os mesmos pixels acesos, com a classe no alfa
##   (classe × 32 + fase; shaders/plant_arena_floor.gdshader). Classes: 1 a 4 = gerador 0 a 3 (feixe, fio solto, terminal e
##   quarto do coletor), 5 = cobre do estator (fúria), 6 = brasa do ninho. Fase 31 = luz fixa; as outras correm.
## - pylon.png: 5 quadros de 32 × 80 do pilar (livre, carregado A e B, queimado A e B) e, embaixo, a marca de queimado do
##   piso (64 × 48).

const SIZE := 1088
const HALF := SIZE / 2
const OPEN := 402.0 ## raio livre (804 px de mundo)
const RIM := 440.0
const DECK := 170.0
const BAY0 := 318.0
const BAY_W := 0.33 ## meia abertura da baia, rad
const COLLAR := 29.0
const STEADY := 31
const INK := Color("070d0f")
const MOSS: Array[Color] = [Color("1b2a2b"), Color("28403f"), Color("375452"), Color("4b6d67"), Color("7b9f92")]
const RUST := Color("8a4522")
const SLAB := Color("5d584b")
const YELLOW := Color("ffe04f")
const T: Array[Color] = [Color("121e20"), Color("1f3133"), Color("2f4847"), Color("466562"), Color("67897f"), Color("9cbbaa")]
const C: Array[Color] = [Color("35180f"), Color("70351b"), Color("ad5c28"), Color("de9142"), Color("ffcf86")]
const K: Array[Color] = [Color("371f1c"), Color("693628"), Color("a35539"), Color("d88a5c"), Color("f6c79a")]
const E: Array[Color] = [Color("7d4f10"), Color("d99a1a"), Color("ffe04f"), Color("fffbd2")]
const N: Array[Color] = [Color("1b1c1a"), Color("2f2f2b"), Color("47453d"), Color("625e52"), Color("807a69")]
const I: Array[Color] = [Color("14110f"), Color("27211e"), Color("3d3630"), Color("584f46"), Color("7a7163")]
const P: Array[Color] = [Color("2b2f28"), Color("474d40"), Color("6b7159"), Color("8e9271"), Color("b2b28d"), Color("d8d5b2")]
const HALL := Color("04060d")
## Porcelana dos isoladores (creme, do escuro ao claro) e a mesma, queimada.
const PORC: Array[Color] = [Color("4a4234"), Color("7d745c"), Color("aaa283"), Color("d6d0b0"), Color("f6f2dc")]
const SOOT: Array[Color] = [Color("0c0a09"), Color("191513"), Color("2a2420"), Color("423a33"), Color("5e554a")]
const SKINS: Array[Color] = [Color(0.10, 0.11, 0.12), Color(0.26, 0.09, 0.08), Color(0.30, 0.21, 0.08)]
## Diagonal de cada gerador (S1f, tabela do roteiro): 0 SE, 1 SO, 2 NO, 3 NE.
const DIAG: Array[Vector2] = [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)]
## Símbolo de cada setor, 12 × 12: engrenagem, chama, mostrador e gota.
const SIGNS: Array = [
	["....##......", ".#..##..#...", ".########...", "..######....", "###....###..", "###....###..", "..######....", ".########...", ".#..##..#...", "....##......", "............", "............"],
	[".....#......", "....##......", "....###.....", "...####..#..", "..#####.##..", ".######.##..", ".###.#####..", ".##...####..", ".##....###..", "..##..###...", "...#####....", "............"],
	["...#####....", "..#.....#...", ".#...#...#..", "#....#....#.", "#....#....#.", "#....###..#.", "#.........#.", ".#.......#..", "..#.....#...", "...#####....", "............", "............"],
	[".....#......", ".....#......", "....###.....", "....###.....", "...#####....", "..#######...", "..#######...", "..#######...", "..#######...", "...#####....", "....###.....", "............"],
]

var base: Image
var lit: Image
var pillars := PackedVector2Array()
var cables: Array[Vector2i] = []


func _initialize() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/legend_finales.json"))
	var arena: Dictionary = data["leaders"]["power_plant"]["arena"]
	for p: Array in arena["pillars"]:
		pillars.append(Vector2((float(p[0]) + 1.0) * 16.0 - 8.0, (float(p[1]) + 1.0) * 16.0 - 8.0))
	for e: Array in arena["cables"]:
		cables.append(Vector2i(int(e[0]), int(e[1])))
	base = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	lit = Image.create(SIZE, SIZE, false, Image.FORMAT_RGBA8)
	lit.fill(Color(0, 0, 0, 0))
	_ground()
	_bay_signs()
	_feeders()
	_trenches()
	_nest_wires()
	_collars()
	_nest()
	_rim_pieces()
	_fade()
	var sheet := Image.create(SIZE * 2, SIZE, false, Image.FORMAT_RGBA8)
	sheet.blit_rect(base, Rect2i(0, 0, SIZE, SIZE), Vector2i.ZERO)
	sheet.blit_rect(lit, Rect2i(0, 0, SIZE, SIZE), Vector2i(SIZE, 0))
	DirAccess.make_dir_recursive_absolute("res://assets/arena/plant")
	var err := sheet.save_png("res://assets/arena/plant/floor.png")
	err = maxi(err, _pylons().save_png("res://assets/arena/plant/pylon.png"))
	quit(err)


# ---------------------------------------------------------------- primitivas

func h(x: int, y: int, s: int) -> float:
	return PmdHash.unit(x, y, s)


func noise(x: float, y: float, s: int) -> float:
	var ix := floori(x)
	var iy := floori(y)
	var fx := x - ix
	var fy := y - iy
	fx = fx * fx * (3.0 - 2.0 * fx)
	fy = fy * fy * (3.0 - 2.0 * fy)
	return lerpf(lerpf(h(ix, iy, s), h(ix + 1, iy, s), fx), lerpf(h(ix, iy + 1, s), h(ix + 1, iy + 1, s), fx), fy)


func fbm(x: float, y: float, s: int) -> float:
	return noise(x, y, s) * 0.5 + noise(x * 2.0, y * 2.0, s + 1) * 0.3 + noise(x * 4.0, y * 4.0, s + 2) * 0.2


func bayer(x: int, y: int) -> float:
	const M: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	return (float(M[(y & 3) * 4 + (x & 3)]) + 0.5) / 16.0


func inside(x: int, y: int) -> bool:
	return x >= -HALF and y >= -HALF and x < HALF and y < HALF


func put(x: int, y: int, c: Color) -> void:
	if inside(x, y):
		base.set_pixel(x + HALF, y + HALF, Color(c, 1.0))


func got(x: int, y: int) -> Color:
	return base.get_pixel(x + HALF, y + HALF) if inside(x, y) else HALL


func shade(x: int, y: int, k: float) -> void:
	if inside(x, y):
		var c := got(x, y)
		base.set_pixel(x + HALF, y + HALF, Color(c.r * k, c.g * k, c.b * k, 1.0))


## Pixel aceso: cor de quando a classe liga, classe (1..7) e fase (0..31).
func glow(x: int, y: int, c: Color, cls: int, phase: int) -> void:
	if inside(x, y):
		lit.set_pixel(x + HALF, y + HALF, Color(c.r, c.g, c.b, float(cls * 32 + (phase & 31)) / 255.0))


func unlit(x: int, y: int) -> void:
	if inside(x, y):
		lit.set_pixel(x + HALF, y + HALF, Color(0, 0, 0, 0))


func mul(c: Color, k: float) -> Color:
	return Color(c.r * k, c.g * k, c.b * k, 1.0)


func rust(col: Color, k: float) -> Color:
	if k > 2.0:
		return mul(RUST, 0.42)
	if k > 1.0:
		return mul(RUST, 0.72)
	return col.lerp(RUST, 0.62)


## Gerador da baia em (x, y); -1 fora das baias. `edge` = px até a beira da baia.
func bay_of(x: float, y: float, r: float) -> Vector2i:
	if r < BAY0 or r >= OPEN:
		return Vector2i(-1, 0)
	var ang := atan2(y, x)
	for i in 4:
		var d := absf(angle_difference(ang, DIAG[i].angle()))
		if d < BAY_W:
			return Vector2i(i, int(minf((BAY_W - d) * r, r - BAY0)))
	return Vector2i(-1, 0)


# ---------------------------------------------------------------- piso

## Chapa de aço da Usina (mesma receita de shaders/terrain_plant.gdshaderinc, plant_ground): fiadas de 22 px, chapas de 56
## ou 28, gotas antiderrapantes gastas, rebites, ferrugem que sai das juntas e óleo.
func plate(x: int, y: int) -> Color:
	var b := bayer(x, y)
	var row := floori(y / 22.0)
	var shift := int(h(row, 3, 1401) * 56.0)
	var cx := floori((x + shift) / 56.0)
	var qx := x + shift - cx * 56
	var qy := y - row * 22
	var id := cx * 2
	var wide := 56
	if h(id, row, 1402) < 0.45:
		wide = 28
		if qx >= 28:
			qx -= 28
			id += 1
	var key := h(id, row, 1403)
	var wear := fbm(x / 58.0, y / 58.0, 1404)
	var grime := noise(x / 11.0, y / 11.0, 1405)
	var edge := mini(mini(qx, wide - 1 - qx), mini(qy, 21 - qy))
	var i := clampi(int(floor(0.7 + key * 1.5 + (wear - 0.5) * 2.6 + (b - 0.5) * 0.5)), 0, 3)
	var col := MOSS[i]
	var gx := posmod(x, 6)
	var gy := posmod(y, 6)
	var odd := ((floori(x / 6.0) + floori(y / 6.0)) & 1) == 0
	if key > 0.42 and edge > 2 and grime + key * 0.3 > 0.62:
		if (odd and gy == 2 and gx >= 1 and gx <= 3) or (not odd and gx == 3 and gy >= 1 and gy <= 3):
			col = MOSS[i + 1]
		elif (odd and gy == 3 and gx >= 2 and gx <= 4) or (not odd and gx == 4 and gy >= 2 and gy <= 4):
			col = MOSS[maxi(0, i - 1)]
	if qx == 0 or qy == 0:
		col = Color("0b1213")
	elif qy == 1 or qx == 1:
		col = MOSS[mini(4, i + 1)]
	elif qy == 21 or qx == wide - 1:
		col = mul(MOSS[maxi(0, i - 1)], 0.85)
	var rvx := mini(qx, wide - 1 - qx) - 4
	var rvy := mini(qy, 21 - qy) - 4
	if rvx >= 0 and rvy >= 0 and rvx < 2 and rvy < 2:
		var lost := h(id * 2 + (1 if qx > wide / 2 else 0), row * 2 + (1 if qy > 11 else 0), 1407) < 0.3
		if lost:
			col = mul(RUST, 0.35 if rvx == 0 and rvy == 0 else 0.7)
		else:
			col = MOSS[4] if rvx == 0 and rvy == 0 else MOSS[0]
	var eat := wear * 1.25 + grime * 0.5 + (0.14 - float(edge) * 0.03 if edge < 4 else 0.0) + (b - 0.5) * 0.09 + (key - 0.5) * 0.34
	var crumb := noise(x / 5.0, y / 3.0, 1412)
	if eat > 1.19 and crumb < 0.9 - (1.36 - eat) * 1.2:
		col = rust(col, (eat - 1.19) * 7.0 + (crumb - 0.5) * 3.4)
	var drip := h(x, row, 1408)
	if drip > 0.8 and wear > 0.42 and qy > 0 and float(qy) < (drip - 0.8) * 85.0:
		col = col.lerp(RUST, 0.6 if float(qy) < (drip - 0.8) * 40.0 else 0.3)
	var oil := fbm(x / 40.0 + 31.0, y / 40.0 + 7.0, 1409) + (grime - 0.5) * 0.08
	if oil > 0.745:
		col = mul(col, 0.46) + Color(0.010, 0.030, 0.045, 0.0)
		if fbm(x / 40.0 + 31.0, (y - 1) / 40.0 + 7.0, 1409) + (noise(x / 11.0, (y - 1) / 11.0, 1405) - 0.5) * 0.08 <= 0.745:
			col = Color(0.24, 0.35, 0.40)
		elif h(floori((x + (y & 7) * 3) / 9.0), y, 1413) < 0.05 and oil > 0.755:
			col = Color(0.17, 0.27, 0.33)
	elif oil > 0.733:
		col = mul(col, 0.6 if b > 0.5 else 0.8)
	return col


## Convés do rotor: chapas em anel, mais claras que o resto, com junta e quina de luz.
func deck(x: int, y: int, r: float) -> Color:
	var ang := atan2(float(y), float(x))
	var ring := 0 if r < 96.0 else (1 if r < 134.0 else 2)
	var r0: float = [56.0, 96.0, 134.0][ring]
	var segs: int = [12, 18, 24][ring]
	var a := fposmod(ang / TAU * segs + ring * 0.37, float(segs))
	var seg := int(a)
	var f := a - seg
	var arc := minf(f, 1.0 - f) * TAU / segs * r
	var key := h(seg, ring, 1501)
	var wear := fbm(x / 40.0, y / 40.0, 1502)
	var i := clampi(int(floor(1.6 + key * 1.3 + (wear - 0.5) * 1.8 + (bayer(x, y) - 0.5) * 0.5)), 1, 3)
	var col := T[i + 1]
	# Luz de cima-esquerda: a metade de baixo-direita do convés fica um tom abaixo, em pontilhado.
	if (float(x) + float(y)) / maxf(r, 1.0) > 0.5 + (bayer(x, y) - 0.5) * 0.5:
		col = T[i]
	if arc < 0.8 or r - r0 < 1.0:
		col = INK
	elif r - r0 < 2.0 or (f < 0.5 and arc < 1.8):
		col = T[mini(5, i + 2)]
	# Parafusos nos cantos da chapa.
	if arc > 3.0 and arc < 5.0 and (r - r0 > 4.0 and r - r0 < 6.0):
		col = T[5] if f < 0.5 else T[0]
	var grime := noise(x / 9.0, y / 9.0, 1503)
	if wear * 1.2 + grime * 0.55 > 1.2:
		col = rust(col, (wear * 1.2 + grime * 0.55 - 1.2) * 8.0)
	return col


## Piso do setor do gerador `g` na baia (as mesmas receitas das salas do mapa).
func sector(g: int, x: int, y: int) -> Color:
	var b := bayer(x, y)
	var wear := fbm(x / 58.0, y / 58.0, 1404)
	var grime := noise(x / 11.0, y / 11.0, 1405)
	match g:
		0: # casa de máquinas: chapa xadrez clara, losangos em relevo
			var col := T[3] if wear + (b - 0.5) * 0.2 > 0.48 else T[2]
			var u := posmod(x + y, 8)
			var v := posmod(x - y, 8)
			var cell := (floori((x + y) / 8.0) + floori((x - y) / 8.0)) & 1
			if cell == 0 and u >= 2 and u <= 5 and v == 3:
				col = T[4]
			elif cell == 1 and v >= 2 and v <= 5 and u == 3:
				col = T[4]
			elif (cell == 0 and u >= 3 and u <= 6 and v == 4) or (cell == 1 and v >= 3 and v <= 6 and u == 4):
				col = T[1]
			if posmod(x, 44) == 0 or posmod(y, 44) == 0:
				col = INK
			if wear * 1.2 + grime * 0.5 > 1.22:
				col = rust(col, 0.6 + b)
			return col
		1: # caldeiras: tijolo com fuligem
			var row := floori(y / 6.0)
			var sx := x + (row & 1) * 7
			var qx := posmod(sx, 14)
			var qy := y - row * 6
			var key := h(floori(sx / 14.0), row, 1470)
			if key < 0.05:
				return mul(SLAB, 0.35 if qy < 2 else 0.6)
			var brick := Color(0.20, 0.11, 0.09).lerp(Color(0.34, 0.17, 0.115), floorf(key * 4.0) / 3.0)
			if qx == 0 or qy == 0:
				brick = Color(0.09, 0.07, 0.065)
			elif qy == 1:
				brick = mul(brick, 1.3)
			if wear + (b - 0.5) * 0.12 > 0.52:
				brick = mul(brick, 0.45 if grime > 0.5 else 0.62)
			return brick
		2: # comando: ladrilho creme e verde
			var cx := floori(x / 14.0)
			var cy := floori(y / 14.0)
			var qx := x - cx * 14
			var qy := y - cy * 14
			var key := h(cx, cy, 1471)
			if key < 0.09:
				return mul(SLAB, 0.4 if qy == 0 or qx == 0 else 0.7)
			var tile := Color(0.37, 0.38, 0.30) if ((cx + cy) & 1) == 0 else Color(0.18, 0.27, 0.235)
			tile = mul(tile, 0.86 + floorf(key * 3.0) * 0.07)
			if qx == 0 or qy == 0:
				tile = Color(0.10, 0.125, 0.11)
			elif qx == 1 or qy == 1:
				tile = mul(tile, 1.18)
			if key > 0.84 and absi(qx - qy + int(key * 20.0) - 18) < 1:
				tile = mul(tile, 0.5)
			if wear + (grime - 0.5) * 0.5 + (b - 0.5) * 0.08 > 0.62:
				tile = mul(tile, 0.68)
			return tile
	# bombas: ripas de ferro sobre a água, viga a cada 36 px
	var qx := posmod(x, 36)
	var qy := posmod(y, 5)
	if qx < 3:
		return MOSS[3] if qx == 0 else (MOSS[2] if qx == 1 else Color("0b1213"))
	if qy == 0:
		return Color(0.20, 0.38, 0.31) if grime > 0.66 else MOSS[3]
	if qy == 1:
		return MOSS[1]
	var flow := noise(x / 9.0, floorf(y / 5.0), 1472)
	return Color(0.22, 0.47, 0.54) if flow > 0.72 else (Color(0.07, 0.22, 0.29) if flow > 0.42 else Color(0.04, 0.14, 0.20))


## Estator (a borda): polos de aço e bobinas de cobre em anel. Ao norte vê-se a face de dentro (as espiras de pé); ao sul,
## só o alto. O cobre é a classe 5 (pulsa na fúria).
func stator(x: int, y: int, r: float) -> void:
	var ang := atan2(float(y), float(x))
	var a := fposmod(ang / TAU * 40.0 + 0.5, 40.0)
	var seg := int(a)
	var f := a - seg
	var s := (f - 0.5) * TAU / 40.0 * r # px ao longo do arco, a partir do meio da bobina
	var north := -float(y) / r # 1 no norte: face de dentro à vista
	var face := 3.0 + 7.0 * maxf(0.0, north) # altura da face de dentro, px
	var key := h(seg, 0, 1601)
	var coil := absf(s) < 24.0
	var col: Color
	var cls := 0
	if r < OPEN + 1.5:
		col = INK
	elif r < OPEN + face:
		# Face de dentro: espiras de pé (riscas ao longo do raio); polo com ranhuras.
		if coil:
			var t := posmod(int(s + 100.0), 3)
			col = C[1] if t == 0 else (C[2] if t == 1 else C[0])
			col = mul(col, 0.8)
			cls = 5
		else:
			col = T[1] if posmod(int(r), 2) == 0 else T[0]
	elif r < OPEN + face + 1.5:
		col = T[5] if not coil else C[4]
	elif r < RIM - 4.0:
		# Alto: as espiras dão a volta no polo (riscas ao longo do arco).
		var d := r - (OPEN + face)
		if coil:
			var t := posmod(int(d), 3)
			var light := -(float(x) + float(y)) / r * 0.7 + (key - 0.5) * 0.6
			var k := 3 if light > 0.45 else (2 if light > -0.25 else 1)
			col = C[k] if t == 0 else (C[k - 1] if t == 1 else C[maxi(0, k - 2)])
			if absf(s) > 22.0:
				col = C[0]
			# Cinta de amarração no meio da bobina.
			if absf(s) < 2.0:
				col = I[3] if absf(s) < 1.0 else I[1]
			else:
				cls = 5
		else:
			col = T[3] if key > 0.5 else T[2]
			if absf(s) > 31.5 or absf(s) < 25.0:
				col = T[1]
			if posmod(int(d), 9) == 4 and absf(absf(s) - 28.5) < 1.2:
				col = T[5]
	elif r < RIM - 1.5:
		col = T[1]
	else:
		col = INK
	put(x, y, col)
	if cls == 5:
		var hot := col.lerp(E[2], 0.55)
		glow(x, y, hot, 5, seg)


## Fora do estator: carcaça, passarela de grade e o salão que some no escuro.
func outside(x: int, y: int, r: float) -> Color:
	var b := bayer(x, y)
	if r < RIM + 3.0:
		return T[0]
	var col: Color
	if r < RIM + 26.0:
		# Passarela: grade em losango sobre o vão escuro.
		var u := posmod(x + y, 6)
		var v := posmod(x - y, 6)
		col = T[1] if u == 0 or v == 0 else Color(0.03, 0.045, 0.05)
		if r > RIM + 23.0:
			col = T[3] if r < RIM + 24.5 else INK
	else:
		var cx := floori(x / 40.0)
		var cy := floori(y / 30.0)
		col = mul(MOSS[0], 0.7 + h(cx, cy, 1701) * 0.3)
		if posmod(x, 40) == 0 or posmod(y, 30) == 0:
			col = mul(col, 0.55)
		elif posmod(x, 40) == 1 or posmod(y, 30) == 1:
			col = mul(col, 1.25)
	return col


func _ground() -> void:
	for y in range(-HALF, HALF):
		for x in range(-HALF, HALF):
			var r := sqrt(float(x * x + y * y))
			if r >= RIM:
				put(x, y, outside(x, y, r))
				continue
			if r >= OPEN:
				stator(x, y, r)
				continue
			var b := bayer(x, y)
			var col: Color
			var bay := bay_of(float(x), float(y), r)
			if r < DECK:
				col = deck(x, y, maxf(r, 56.0)) if r >= 56.0 else T[3]
				# Faixa de perigo na beira do convés, gasta.
				if r > DECK - 6.0 and r < DECK - 1.0:
					var st := posmod(floori(atan2(float(y), float(x)) / TAU * 96.0), 2) == 0
					if noise(x / 7.0, y / 7.0, 1510) > 0.3:
						col = mul(YELLOW, 0.62) if st else INK
				elif r >= DECK - 1.0:
					col = T[5] if x + y < 0 else T[1]
			elif bay.x >= 0:
				col = sector(bay.x, x, y)
				if bay.y < 3:
					col = T[4] if bay.y == 1 else (INK if bay.y == 0 else T[2]) # soleira de aço
			else:
				col = plate(x, y)
				# O convés é um degrau mais alto: sombra a sudeste.
				if r < DECK + 5.0 and x + y > 0:
					col = mul(col, 0.55 if r < DECK + 3.0 or b > 0.5 else 0.8)
			# Sombra do estator no piso (a luz vem de cima-esquerda: mais funda ao norte e a oeste).
			var near := OPEN - r
			var reach := 5.0 + 13.0 * clampf(-(float(x) + float(y)) / r * 0.7 + 0.35, 0.0, 1.0) if r > 1.0 else 0.0
			if near < reach * 0.55:
				col = mul(col, 0.55)
			elif near < reach * (0.75 + b * 0.5):
				col = mul(col, 0.75)
			put(x, y, col)


## Some para o breu do salão em pontilhado.
func _fade() -> void:
	for y in range(-HALF, HALF):
		for x in range(-HALF, HALF):
			var r := sqrt(float(x * x + y * y))
			if r < RIM + 26.0:
				continue
			var k := clampf((r - RIM - 26.0) / 70.0, 0.0, 1.0)
			var q := floorf(k * 5.0 + bayer(x, y)) / 5.0
			var c := got(x, y)
			base.set_pixel(x + HALF, y + HALF, c.lerp(HALL, clampf(0.35 + q * 0.65, 0.0, 1.0)))


## Símbolo do setor pintado no chão da baia, gasto, ao lado do feixe.
func _bay_signs() -> void:
	for g in 4:
		var u := DIAG[g].normalized()
		var side := Vector2(-u.y, u.x)
		for flip: float in [-1.0, 1.0]:
			var at := (u * 362.0 + side * 64.0 * flip).round()
			for j in 12:
				for i in 12:
					if str(SIGNS[g][j])[i] != "#":
						continue
					for sy in 2:
						for sx in 2:
							var x := int(at.x) + (i - 6) * 2 + sx
							var y := int(at.y) + (j - 6) * 2 + sy
							if noise(x / 3.0, y / 3.0, 1520 + g) > 0.28:
								put(x, y, got(x, y).lerp(mul(YELLOW, 0.8), 0.7))


# ---------------------------------------------------------------- feixes e fios

## Um fio de 2 px (o de cima-esquerda pega a luz) com sombra; `cls` > 0 grava o pulso que corre no sentido de `phase`.
func wire(x: int, y: int, skin: Color, cls: int, phase: int, hot: Color) -> void:
	shade(x + 1, y + 2, 0.5)
	shade(x + 2, y + 2, 0.5)
	put(x, y, mul(skin, 2.7) + Color(0.07, 0.07, 0.07, 0))
	put(x + 1, y, mul(skin, 1.5))
	put(x, y + 1, mul(skin, 1.5))
	put(x + 1, y + 1, mul(skin, 0.7))
	if cls > 0:
		glow(x, y, hot.lerp(Color.WHITE, 0.6), cls, phase)
		glow(x + 1, y, hot, cls, phase)
		glow(x, y + 1, hot, cls, phase)
		glow(x + 1, y + 1, mul(hot, 0.7), cls, phase)


## O feixe de três fios do mapa (preto, vinho e ocre) do terminal até o pilar de dentro, com braçadeira e sinaleira; do
## lado de fora do estator ele segue para o gerador.
func _feeders() -> void:
	for g in 4:
		var u := DIAG[g].normalized()
		var side := Vector2(-u.y, u.x)
		var r0 := pillars[_inner(g)].length() + COLLAR
		for part in 2:
			var from := r0 if part == 0 else RIM + 4.0
			var to := OPEN + 12.0 if part == 0 else float(HALF) * 1.4
			var r := to
			while r > from:
				for k in 3:
					var off := float(k - 1) * 4.0 + roundf(2.0 * sin(r / 19.0 + k * 2.1 + g) + (noise(r / 9.0, float(k + g * 3), 1530) - 0.5) * 3.0)
					var p := (u * r + side * off).round()
					wire(int(p.x), int(p.y), SKINS[k], g + 1, int((r - r0) / 3.0) + k * 5, YELLOW)
				r -= 0.7
			# Braçadeira com sinaleira a cada 46 px.
			r = from + 30.0
			var n := 0
			while r < to - 8.0:
				var c := (u * r).round()
				for j in range(-8, 9):
					for i in range(-8, 9):
						var q := Vector2(i, j)
						var along := q.dot(u)
						var across := q.dot(side)
						if absf(along) > 2.6 or absf(across) > 8.2:
							continue
						var col := T[4] if along < -1.4 else (T[2] if along < 1.4 else INK)
						if absf(across) > 7.0:
							col = INK
						var x := int(c.x) + i
						var y := int(c.y) + j
						put(x, y, col)
						unlit(x, y)
						if absf(along) < 1.4 and absf(across) < 1.6:
							put(x, y, mul(YELLOW, 0.2))
							glow(x, y, YELLOW if q != Vector2.ZERO else Color.WHITE, g + 1, (n % 2) * 16 + 4)
				r += 46.0
				n += 1


## Pilar de dentro que recebe o feixe do gerador `g` (o mais perto da diagonal).
func _inner(g: int) -> int:
	var best := 0
	for i in 4:
		if pillars[i].normalized().dot(DIAG[g].normalized()) > pillars[best].normalized().dot(DIAG[g].normalized()):
			best = i
	return best


## Fios que o Zapdos arrancou: do pilar de dentro até o ninho, soltos no convés.
func _nest_wires() -> void:
	for g in 4:
		var from := pillars[_inner(g)]
		var u := -from.normalized()
		var side := Vector2(-u.y, u.x)
		var total := from.length() - COLLAR - 46.0
		for k in 2:
			var s := 0.0
			while s < total:
				var taper := minf(1.0, minf(s, total - s) / 30.0)
				var off := (9.0 * sin(s / 23.0 + g * 1.7 + k * 2.4) + 5.0 * sin(s / 9.0 + g + k * 4.0)) * taper + (k * 2.0 - 1.0) * 3.0 * taper
				var p := (from + u * (COLLAR + s) + side * off).round()
				var x := int(p.x)
				var y := int(p.y)
				shade(x + 1, y + 1, 0.5)
				var skin := C[3] if k == 0 else Color(0.10, 0.11, 0.12)
				# O cobre nu aparece onde a capa rasgou.
				if k == 1 and noise(s / 6.0, float(g), 1540) > 0.62:
					skin = C[2]
				put(x, y, skin)
				glow(x, y, YELLOW.lerp(Color.WHITE, 0.4) if k == 0 else YELLOW, g + 1, int((total - s) / 3.0) + 9 + k * 4)
				s += 0.6


# ---------------------------------------------------------------- canaletas e pilares

## Os 18 cabos de jogo: canaleta de 22 px (a largura que fere), moldura de aço, grade e barra de cobre com isoladores.
func _trenches() -> void:
	for e in cables:
		var a := pillars[e.x]
		var b := pillars[e.y]
		var len := a.distance_to(b)
		var u := (b - a) / len
		var n := Vector2(-u.y, u.x)
		# O lado da moldura que olha para cima-esquerda pega a luz.
		var lit_side := signf(n.dot(Vector2(-1, -1)))
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(13.0)
		for y in range(int(box.position.y), int(box.end.y) + 1):
			for x in range(int(box.position.x), int(box.end.x) + 1):
				var q := Vector2(x, y) - a
				var t := q.dot(u)
				var d := q.dot(n)
				if t < COLLAR - 1.0 or t > len - COLLAR + 1.0 or absf(d) > 11.0:
					continue
				var ad := absf(d)
				var up := d * lit_side > 0.0
				var ti := int(floor(t))
				var col: Color
				if ad > 10.0:
					col = INK
				elif ad > 8.0:
					col = (T[5] if ad > 9.0 else T[4]) if up else (T[1] if ad > 9.0 else T[2])
				elif ad > 2.6:
					# Grade sobre o fosso: travessas a cada 4 px e a sombra da moldura do lado da luz.
					col = Color(0.025, 0.04, 0.045)
					if posmod(ti, 4) == 0:
						col = T[2] if up else T[1]
					elif posmod(ti, 4) == 1:
						col = Color(0.05, 0.08, 0.085)
					if absf(ad - 5.5) < 0.6:
						col = T[1]
					if up and ad > 6.6 and posmod(ti, 4) != 0:
						col = INK
				else:
					col = C[2] if d * lit_side > 0.9 else (C[0] if d * lit_side < -0.9 else C[1])
					# Isolador de porcelana que segura a barra, a cada 16 px.
					var m := posmod(ti, 16)
					if m < 3:
						col = P[4] if m == 0 and up else (P[3] if m < 2 else P[1])
					elif m == 3:
						col = C[0]
					elif noise(t / 5.0, d + float(e.x * 7 + e.y), 1550) > 0.78:
						col = Color("3d8570") if ad < 1.2 else C[1] # azinhavre
				put(x, y, col)
				unlit(x, y)


## Colar de cada pilar: placa de concreto, anel de perigo e 12 lâmpadas apagadas em volta (acesas pelo
## plant_arena_art.gd quando o pilar carrega); sombra pontilhada a sudeste e fuligem.
func _collars() -> void:
	for p in pillars:
		var c := Vector2i(p)
		for j in range(-52, 53):
			for i in range(-52, 76):
				var r := sqrt(float(i * i + j * j))
				var x := c.x + i
				var y := c.y + j
				if r > COLLAR + 1.0:
					# Fuligem em volta e a sombra comprida do isolador (para baixo e à direita).
					var soot := noise(x / 6.0, y / 6.0, 1560) + (COLLAR + 14.0 - r) * 0.035
					if r < COLLAR + 14.0 and soot > 0.72 + bayer(x, y) * 0.2:
						shade(x, y, 0.72)
					var along := (float(i) + float(j) * 0.55) / 1.14
					var across := (float(j) - float(i) * 0.55) / 1.14
					if along > 0.0 and along < 66.0 and absf(across) < 12.0 - along * 0.1:
						if along < 44.0 or bayer(x, y) > (along - 44.0) / 22.0:
							shade(x, y, 0.62)
					continue
				unlit(x, y)
				var col: Color
				if r > COLLAR - 1.0:
					col = INK
				elif r > COLLAR - 2.2:
					col = T[5] if i + j < 0 else T[1]
				elif r > COLLAR - 8.0:
					var st := posmod(floori(atan2(float(j), float(i)) / TAU * 20.0 + r * 0.12), 2) == 0
					col = mul(YELLOW, 0.72) if st else Color(0.05, 0.06, 0.06)
					if noise(x / 4.0, y / 4.0, 1561) < 0.3:
						col = T[2]
				elif r > COLLAR - 9.2:
					col = T[1] if i + j < 0 else T[4]
				else:
					col = N[2] if noise(x / 5.0, y / 5.0, 1562) + (bayer(x, y) - 0.5) * 0.3 > 0.5 else N[1]
					if h(x, y, 1563) > 0.95:
						col = N[3]
				put(x, y, col)
		for k in 12:
			var q := (Vector2.from_angle(TAU * (k + 0.5) / 12.0) * 34.0).round()
			for j in 2:
				for i in 2:
					put(c.x + int(q.x) + i, c.y + int(q.y) + j, Color("3a2a08") if i + j < 2 else INK)
			put(c.x + int(q.x) - 1, c.y + int(q.y), INK)
			put(c.x + int(q.x), c.y + int(q.y) - 1, INK)


# ---------------------------------------------------------------- ninho

## O coletor do dínamo (disco de cobre em gomos; cada quarto é do gerador da diagonal) coberto de fios e penas.
func _nest() -> void:
	for y in range(-40, 41):
		for x in range(-40, 41):
			var r := sqrt(float(x * x + y * y))
			if r > 38.5:
				continue
			unlit(x, y)
			var ang := atan2(float(y), float(x))
			var col: Color
			if r > 37.0:
				col = INK
			elif r > 34.0:
				col = T[5] if x + y < -8 else (T[1] if x + y > 8 else T[3])
			elif r > 10.0:
				var a := fposmod(ang / TAU * 32.0, 32.0)
				var seg := int(a)
				var f := a - seg
				var k := 2 + (1 if x + y < -12 else 0) - (1 if x + y > 14 else 0)
				col = C[k] if h(seg, 0, 1570) > 0.3 else C[k - 1]
				if f * TAU / 32.0 * r < 0.9:
					col = C[0]
				if absf(r - 18.0) < 0.6 or absf(r - 27.0) < 0.6:
					col = C[maxi(0, k - 2)] # trilha das escovas
				var g := 0 if x >= 0 and y >= 0 else (1 if y >= 0 else (2 if x < 0 else 3))
				glow(x, y, E[2] if (seg & 1) == 0 else E[3], g + 1, STEADY)
				if col == C[0]:
					glow(x, y, E[0], g + 1, STEADY)
			elif r > 9.0:
				col = INK
			else:
				col = T[4] if x + y < -3 else (T[2] if x + y > 4 else T[3])
				if absf(r - 6.0) < 0.8 and posmod(floori(ang / TAU * 12.0), 2) == 0:
					col = T[0]
				if r < 2.0:
					col = E[1]
					glow(x, y, E[3], 6, STEADY)
			put(x, y, col)
	# Emaranhado: arcos de fio empilhados em volta do coletor, com sombra; alguns escapam para fora.
	var rng := RandomNumberGenerator.new()
	rng.seed = 145
	var skins: Array[Color] = [C[2], C[3], SKINS[0], SKINS[1], SKINS[2], T[1], C[1]]
	for k in 92:
		var c := Vector2(rng.randf_range(-7, 7), rng.randf_range(-7, 7))
		var rad := rng.randf_range(34.0, 54.0) - (10.0 if k % 5 == 0 else 0.0)
		var a0 := rng.randf() * TAU
		var span := rng.randf_range(0.5, 2.1)
		var skin := skins[rng.randi() % skins.size()]
		var squash := rng.randf_range(0.82, 1.0)
		var steps := int(rad * span)
		for s in steps:
			var a := a0 + span * s / steps
			var p := (c + Vector2(cos(a), sin(a) * squash) * (rad + sin(a * 5.0 + k) * 1.6)).round()
			var x := int(p.x)
			var y := int(p.y)
			shade(x + 1, y + 1, 0.55)
			put(x, y, mul(skin, 1.9) + Color(0.03, 0.03, 0.03, 0) if (s + k) % 7 < 2 else skin)
			unlit(x, y)
			if skin == C[3] and (s + k) % 3 == 0:
				glow(x, y, E[2], 6, STEADY)
	for k in 9:
		var a := rng.randf() * TAU
		var len := rng.randf_range(8.0, 22.0)
		var bend := rng.randf_range(-0.5, 0.5)
		var skin := skins[rng.randi() % 5]
		for s in int(len):
			var p := (Vector2.from_angle(a + bend * s / len) * (52.0 + s)).round()
			shade(int(p.x) + 1, int(p.y) + 1, 0.55)
			put(int(p.x), int(p.y), skin if s < int(len) - 2 else C[3])
	# Penas: haste clara, barbas amarelas, a ponta escura (como as do Zapdos).
	for k in 22:
		var a := rng.randf() * TAU
		var at := (Vector2.from_angle(a) * rng.randf_range(30.0, 104.0)).round()
		var dir := Vector2.from_angle(rng.randf() * TAU)
		var long := 5 + (k % 3) * 2
		for s in long:
			var p := (at + dir * s).round()
			var x := int(p.x)
			var y := int(p.y)
			if s == 0:
				shade(x + 1, y + 1, 0.6)
			put(x, y, E[3] if s < 2 else (E[2] if s < long - 2 else INK))
			var w := (dir.orthogonal() * (1.0 if s > 0 and s < long - 1 else 0.0)).round()
			if w != Vector2.ZERO:
				put(x + int(w.x), y + int(w.y), E[1] if s < long - 2 else E[0])
				shade(x + int(w.x) + 1, y + int(w.y) + 1, 0.7)


# ---------------------------------------------------------------- peças da borda

func _rim_pieces() -> void:
	# Terminais dos geradores, nas diagonais: moldura de aço, boca do duto por onde o feixe entra e o farol.
	for g in 4:
		var u := DIAG[g].normalized()
		var side := Vector2(-u.y, u.x)
		var c := u * 421.0
		for j in range(-40, 41):
			for i in range(-40, 41):
				var q := Vector2(i, j)
				var x := int(roundf(c.x)) + i
				var y := int(roundf(c.y)) + j
				var rho := (q + c - u * 421.0).dot(u) + 421.0 - OPEN # 0 na beira de dentro
				var s := q.dot(side)
				if rho < -3.0 or rho > 46.0 or absf(s) > 21.0:
					continue
				unlit(x, y)
				var col := T[2]
				if absf(s) > 19.5 or rho > 44.5 or rho < -1.5:
					col = INK
				elif absf(s) > 17.5:
					col = T[4] if s * (side.x + side.y) < 0.0 else T[1]
				elif rho > 42.5:
					col = T[1]
				elif rho < 0.5:
					col = T[5]
				elif absf(s) < 8.5 and rho < 22.0:
					# Boca do duto.
					col = Color(0.02, 0.03, 0.035) if absf(s) < 7.5 and rho < 21.0 else INK
				elif absf(s) > 10.5 and absf(s) < 16.0 and rho < 22.0:
					col = mul(YELLOW, 0.7) if posmod(int(rho + absf(s)), 6) < 3 else Color(0.05, 0.06, 0.06)
				elif rho > 26.0 and rho < 40.0 and absf(s) < 7.0:
					# Farol: caixa, vidro e o filamento.
					var core := absf(s) < 4.0 and rho > 29.0 and rho < 37.0
					col = Color("3a2a08") if core else (INK if absf(s) > 5.5 or rho < 27.5 or rho > 38.5 else T[0])
					if core:
						glow(x, y, E[3] if absf(s) < 2.0 and rho > 31.0 and rho < 35.0 else E[2], g + 1, STEADY)
					elif col == T[0]:
						glow(x, y, E[1], g + 1, STEADY)
				elif rho > 24.0 and posmod(int(s + 40.0), 5) == 0:
					col = T[1] # aletas
				put(x, y, col)
	_breaker()
	_door()
	for sx: int in [-1, 1]:
		_fan(sx)


## Norte: o quadro de disjuntores (frente à vista) e o avental de perigo no piso.
func _breaker() -> void:
	for y in range(-456, -400):
		for x in range(-48, 49):
			unlit(x, y)
			var col: Color
			var front := y >= -432
			if absi(x) == 48 or y == -456 or y == -401:
				col = INK
			elif not front:
				col = T[4] if y < -453 else (T[3] if posmod(x, 12) > 1 else T[1])
				if y > -436:
					col = T[5] if y == -433 else T[4]
			else:
				col = P[2] if posmod(x + 48, 32) > 1 else P[0]
				if y == -431:
					col = P[4]
				var cell := posmod(x + 48, 32)
				var dx := cell - 16
				var dy := y + 419
				var d := sqrt(float(dx * dx + dy * dy))
				if x > -48 + 32 * 0 and d < 7.5:
					# Mostrador: aro, vidro creme e a agulha.
					col = INK if d > 6.4 else P[5]
					if d <= 6.4 and dy <= 0 and absi(dx + dy / 2 * (1 if x < 0 else -1)) < 1:
						col = Color("a3221c")
					if d < 1.2:
						col = INK
				elif y > -410 and y < -403:
					# Chaves-faca de cobre.
					var m := posmod(x + 48, 16)
					col = C[3] if m == 7 else (C[1] if m == 8 else (INK if m == 6 or m == 9 else col))
					if y == -409 and m >= 5 and m <= 10:
						col = P[5]
			put(x, y, col)
	for y in range(-400, -382):
		for x in range(-60, 61):
			if sqrt(float(x * x + y * y)) >= OPEN - 1.0:
				continue
			if noise(x / 5.0, y / 5.0, 1580) < 0.26:
				continue
			var edge := y == -383 or absi(x) == 60
			put(x, y, got(x, y).lerp(mul(YELLOW, 0.7) if posmod(x + y, 12) < 6 or edge else Color(0.04, 0.05, 0.05), 0.8))


## Sul: a porta de serviço por onde o jogador entrou. O vão corta o estator; soleira de perigo e o piso gasto de passos.
func _door() -> void:
	for y in range(396, 446):
		for x in range(-26, 27):
			var r := sqrt(float(x * x + y * y))
			if r < OPEN - 3.0:
				continue
			unlit(x, y)
			var col: Color
			if absi(x) >= 24:
				col = INK if absi(x) == 26 or absi(x) == 24 else T[4]
				if y > 404 and y < 409 and absi(x) == 25:
					col = Color("d0321f") # luz de emergência
			elif r < OPEN + 4.0:
				col = mul(YELLOW, 0.75) if posmod(x + y, 8) < 4 else Color(0.04, 0.05, 0.05)
			elif y < 438:
				# Folha de telha ondulada, entreaberta: o vão escuro à direita.
				var fl := posmod(x, 4)
				col = T[3] if fl == 0 else (T[2] if fl == 1 else (T[1] if fl == 2 else T[0]))
				if x > 8:
					col = Color(0.015, 0.02, 0.025)
				elif x == 8:
					col = T[5]
			else:
				col = T[1]
			put(x, y, col)
	for y in range(330, 400):
		for x in range(-22, 23):
			var w := 20.0 * (float(y) - 322.0) / 78.0
			if absf(float(x)) < w and noise(x / 4.0, y / 6.0, 1581) + bayer(x, y) * 0.3 > 0.72:
				var c := got(x, y)
				put(x, y, c.lerp(MOSS[4], 0.35))


## Leste e oeste: exaustor grande deitado no alto do estator.
func _fan(sx: int) -> void:
	for y in range(-25, 26):
		for i in range(0, 46):
			var x := sx * (OPEN as int + i) - (1 if sx < 0 else 0)
			unlit(x, y)
			var dx := float(i) - 22.5
			var d := sqrt(dx * dx + float(y * y))
			var col := T[2]
			if absi(y) == 25 or i == 0 or i == 45:
				col = INK
			elif absi(y) == 24 or i == 1:
				col = T[5] if y < 0 or i == 1 else T[0]
			elif d < 19.0:
				var blade := fposmod(atan2(float(y), dx) / TAU * 6.0 + d * 0.035, 1.0)
				col = (T[4] if blade < 0.2 else T[3]) if blade < 0.5 else Color(0.02, 0.03, 0.035)
				if d > 17.5:
					col = INK
				elif d < 3.5:
					col = RUST if d < 2.0 else T[1]
			elif d < 20.5:
				col = T[4] if dx + y < 0 else T[1]
			put(x, y, col)


# ---------------------------------------------------------------- pilar

## Isolador de porcelana sobre bloco de concreto. Quadros: 0 livre, 1 e 2 carregado, 3 e 4 queimado.
func _pylons() -> Image:
	const W := 32
	const H := 80
	var img := Image.create(W * 5, H + 48, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for f in 5:
		var charged := f == 1 or f == 2
		var burnt := f >= 3
		var ox := f * W
		# Bloco: alto (linhas 38 a 69) e frente (70 a 79).
		for y in range(38, H):
			for x in range(1, W - 1):
				var col: Color
				if y >= 70:
					col = N[2] if y > 71 else N[4]
					if x == 1 or x == W - 2 or y == H - 1:
						col = INK
					elif x > W - 6:
						col = N[1]
					if y >= 75 and y <= 77 and x > 2 and x < W - 3:
						col = mul(YELLOW, 0.8) if posmod(x + y, 6) < 3 else Color(0.05, 0.06, 0.06)
				else:
					col = N[3] if h(x / 2, y, 1590) > 0.12 else N[2]
					if y == 38 or x == 1 or x == W - 2:
						col = INK
					elif y == 39 or x == 2:
						col = N[4]
					if burnt and bayer(x, y) + h(x, y, 1591) * 0.4 < (30.0 - absf(x - 16.0) - absf(y - 54.0) * 1.4) * 0.045:
						col = N[0] if h(x, y, 1596) > 0.2 else Color("6a2410")
				img.set_pixel(ox + x, y, col)
		# Lâmpada-piloto na frente do bloco.
		var lamp := Color("6fd58a") if f == 0 else (E[3] if f == 1 else (E[1] if f == 2 else Color("2a0c0a")))
		for y in range(71, 75):
			for x in range(23, 27):
				img.set_pixel(ox + x, y, INK if x == 23 or x == 26 or y == 71 or y == 74 else lamp)
		# Flange de aço no pé da coluna.
		_ellipse(img, ox + 16, 55, 10, 4, T[1], T[3], T[5])
		# Saias de porcelana, de baixo para cima; a queimada perdeu as duas de cima e rachou.
		var sheds := 4 if burnt else 6
		for k in sheds:
			var cy := 50 - k * 6
			var hot := charged and (k + f) % 2 == 0
			var dark := SOOT if burnt else PORC
			# Pescoço.
			for y in range(cy - 4, cy):
				for x in range(11, 21):
					var t := x - 11
					var col: Color = dark[3] if t < 2 else (dark[2] if t < 6 else dark[1])
					if x == 11 or x == 20:
						col = INK
					if charged:
						col = E[2] if (y + f) % 2 == 0 and t > 1 and t < 8 else col
					img.set_pixel(ox + x, y, col)
			# Saia: disco largo, com a aba de baixo em sombra (ou acesa por dentro).
			for y in range(cy - 2, cy + 3):
				for x in range(5, 27):
					var dx := (float(x) - 15.5) / 11.0
					var dy := (float(y) - float(cy)) / 2.6
					var d := dx * dx + dy * dy
					if d > 1.0:
						continue
					var col: Color = dark[4] if dy < -0.3 and dx < 0.1 else (dark[3] if dy < 0.2 else dark[1])
					if dx > 0.55:
						col = dark[1] if dy < 0.2 else dark[0]
					if d > 0.74:
						col = INK
					if hot and dy >= 0.2 and d <= 0.74:
						col = E[3] if absf(dx) < 0.45 else E[2]
					elif charged and dy >= 0.2 and d <= 0.74:
						col = E[0]
					if burnt and h(x, y + k * 9, 1592) > 0.9 and d <= 0.74:
						col = Color("8a2c12") # brasa na racha
					img.set_pixel(ox + x, y, col)
			if burnt and k == sheds - 1:
				# Racha que desce pelo isolador.
				for s in 16:
					var x := 14 + int(sin(s * 1.3) * 2.0)
					if img.get_pixel(ox + x, cy + s - 3).a > 0.5:
						img.set_pixel(ox + x, cy + s - 3, INK)
		var top := 50 - (sheds - 1) * 6 - 5
		if burnt:
			# Toco quebrado, o cobre derretido que escorreu e a fumaça em dois quadros.
			for x in range(11, 21):
				var hgt := 1 + int(h(x, 3, 1593) * 4.0)
				for y in range(top - hgt + 1, top + 1):
					img.set_pixel(ox + x, y, SOOT[2] if y > top - hgt + 1 else SOOT[4])
			for s in 9:
				img.set_pixel(ox + 20, top + s, C[1] if s < 7 else C[0])
				img.set_pixel(ox + 21, top + 2 + s / 2, INK)
			for k in 3:
				var sy := top - 5 - k * 7 - (2 if f == 4 else 0)
				var sx := 15 + (k % 2) * 3 - (2 if f == 4 else 0) + k
				for y in range(-2, 3):
					for x in range(-3, 4):
						if absi(x) + absi(y) * 2 <= 4 - k and ((x + y + f) & 1) == 0 and sy + y >= 0:
							img.set_pixel(ox + sx + x, sy + y, N[4] if k < 2 else N[3])
		else:
			# Tampa de aço, anel de cobre (corona) e a ponta.
			for y in range(top - 3, top + 1):
				for x in range(12, 20):
					img.set_pixel(ox + x, y, INK if x == 12 or x == 19 or y == top - 3 else (T[5] if x < 15 else T[3]))
			_ellipse(img, ox + 16, top - 5, 9, 3, C[1], C[3] if not charged else E[2], C[4] if not charged else E[3])
			for y in range(top - 13, top - 6):
				img.set_pixel(ox + 15, y, C[4] if not charged else E[3])
				img.set_pixel(ox + 16, y, C[2] if not charged else E[2])
				img.set_pixel(ox + 14, y, INK)
				img.set_pixel(ox + 17, y, INK)
			img.set_pixel(ox + 15, top - 14, INK)
			img.set_pixel(ox + 16, top - 14, INK)
			if charged:
				# Arcos que saltam do anel, em zigue-zague de pixel (um desenho por quadro).
				var arcs: Array = [[Vector2i(6, -6), Vector2i(4, -8), Vector2i(3, -7), Vector2i(1, -10), Vector2i(26, -4), Vector2i(28, -6), Vector2i(29, -9), Vector2i(15, -16), Vector2i(14, -18)],
					[Vector2i(25, -7), Vector2i(27, -9), Vector2i(28, -8), Vector2i(30, -11), Vector2i(6, -3), Vector2i(4, -4), Vector2i(2, -3), Vector2i(17, -16), Vector2i(18, -18), Vector2i(17, -19)]]
				for p: Vector2i in arcs[f - 1]:
					if top + p.y >= 0:
						img.set_pixel(ox + p.x, top + p.y, E[3])
		_outline(img, Rect2i(ox, 0, W, H))
	# Marca de queimado do piso (64 × 48), pontilhada: fuligem em volta do pilar que queimou.
	for y in 48:
		for x in 64:
			var dx := (float(x) - 32.0) / 32.0
			var dy := (float(y) - 24.0) / 24.0
			var d := sqrt(dx * dx + dy * dy) + (noise(x / 5.0, y / 5.0, 1595) - 0.5) * 0.5
			var a := 0.0
			if d < 0.62:
				a = 0.7
			elif d < 0.95 and bayer(x, y) > (d - 0.62) / 0.33:
				a = 0.55
			if a > 0.0:
				img.set_pixel(x, H + y, Color(0.02, 0.02, 0.025, a))
	return img


func _ellipse(img: Image, cx: int, cy: int, rx: int, ry: int, dark: Color, mid: Color, light: Color) -> void:
	for y in range(cy - ry, cy + ry + 1):
		for x in range(cx - rx, cx + rx + 1):
			var dx := (float(x) - float(cx) + 0.5) / float(rx)
			var dy := (float(y) - float(cy)) / float(ry)
			if dx * dx + dy * dy > 1.0:
				continue
			img.set_pixel(x, y, light if dy < -0.3 and dx < 0.2 else (mid if dy < 0.4 and dx < 0.6 else dark))


## Contorno de 1 px em volta da silhueta do quadro.
func _outline(img: Image, cell: Rect2i) -> void:
	var marks: Array[Vector2i] = []
	for y in range(cell.position.y, cell.end.y):
		for x in range(cell.position.x, cell.end.x):
			if img.get_pixel(x, y).a > 0.5:
				continue
			for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + o
				if cell.has_point(q) and img.get_pixel(q.x, q.y).a > 0.5:
					marks.append(Vector2i(x, y))
					break
	for m in marks:
		img.set_pixel(m.x, m.y, INK)
