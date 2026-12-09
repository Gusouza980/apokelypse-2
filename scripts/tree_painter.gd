extends RefCounted

## Árvores do mapa aberto em pixel art (plano 2026-11-29-visual-cenario, seção 7).
## As 6 silhuetas seguem a ordem do web (PAINT.tree em js/world/tiles.js: bolas, pino, roble,
## bifurcada, baixa, torcida), mas a copa é feita de cachos: cada cacho é uma elipse com volume
## (normal de esfera) e textura de folhas (montinhos de ~5 px), iluminada de cima-esquerda e
## quantizada numa paleta de 7 tons. Cachos da frente ganham borda escura onde encontram os de
## trás, o contorno externo é verde-escuro (claro do lado do sol) e o tronco tem casca e raízes.
## Tudo pintado uma vez no carregamento.

const PAD := 3 ## folga lateral para o balanço (tree_sway.gdshader)
const CLUMP := 5 ## lado da célula dos montinhos de folha, em px de arte
const LIGHT := Vector3(-0.55, -0.72, 0.6)

const LEAF_COOL: Array[Color] = [Color("#143823"), Color("#1d4d2a"), Color("#28652f"), Color("#367d35"), Color("#4f963e"), Color("#73b34f"), Color("#a8d870")]
const LEAF_WARM: Array[Color] = [Color("#22381c"), Color("#2f4f22"), Color("#40692a"), Color("#548331"), Color("#6f9c3a"), Color("#93b54c"), Color("#c3d673")]
const PINE: Array[Color] = [Color("#0f2e22"), Color("#163f2a"), Color("#1f5332"), Color("#2b6a3a"), Color("#3e8445"), Color("#5c9f55"), Color("#8cc46e")]
const BARK: Array[Color] = [Color("#2c1b12"), Color("#47301d"), Color("#654327"), Color("#845a33"), Color("#a67745")]
const OUTLINE := Color("#0d2116")
## Mata da Floresta de Viridian (style "forest", plano kanto K2): copas mais escuras e frias (luz filtrada), casca
## escura com musgo, barba-de-velho pendurada, orelhas-de-pau no tronco e raízes largas. Árvores maiores que as do bosque.
const LEAF_DEEP: Array[Color] = [Color("#0a1f17"), Color("#0f2d1e"), Color("#163d25"), Color("#1d502c"), Color("#286634"), Color("#3a7e3e"), Color("#64a052")]
const LEAF_MOSS: Array[Color] = [Color("#16241a"), Color("#1f331f"), Color("#2a4625"), Color("#38592b"), Color("#4a6f32"), Color("#64893b"), Color("#97ad57")]
const PINE_DEEP: Array[Color] = [Color("#071a16"), Color("#0c281f"), Color("#123526"), Color("#1a462d"), Color("#255a36"), Color("#367243"), Color("#5a955a")]
const BARK_DARK: Array[Color] = [Color("#1b120c"), Color("#302018"), Color("#463122"), Color("#5c432e"), Color("#77593c")]
const BARK_MOSS: Array[Color] = [Color("#2c4a22"), Color("#3f6430"), Color("#5c8540")]
const FUNGUS: Array[Color] = [Color("#7a4a1e"), Color("#c98a3e"), Color("#efc47a")]
const LICHEN: Array[Color] = [Color("#3c5a34"), Color("#5f7f4c"), Color("#8eaa6c")]
## Jardim de Celadon (style "garden", plano kanto K5c): cerejeiras em flor (rosa; a quente, quase branca), bordos
## japoneses (vermelho; a quente, laranja) e o pinheiro podado em nuvens (niwaki), de casca escura.
const SAKURA: Array[Color] = [Color("#7a2f4c"), Color("#a3456a"), Color("#c9628a"), Color("#e486a8"), Color("#f2a9c3"), Color("#fbcadb"), Color("#fff0f5")]
const SAKURA_WHITE: Array[Color] = [Color("#7d4a5c"), Color("#a86a80"), Color("#cf93a8"), Color("#e9b8c8"), Color("#f6d6e0"), Color("#fdeef2"), Color("#ffffff")]
const MAPLE: Array[Color] = [Color("#4a0f12"), Color("#6e161a"), Color("#952321"), Color("#b8352a"), Color("#d6503a"), Color("#ec7a4c"), Color("#ffb070")]
const MAPLE_ORANGE: Array[Color] = [Color("#5a2a0e"), Color("#7e3c12"), Color("#a65518"), Color("#c9721f"), Color("#e2922c"), Color("#f2b448"), Color("#ffd98a")]
const NIWAKI: Array[Color] = [Color("#0f2a1e"), Color("#173c28"), Color("#1f5030"), Color("#2c663a"), Color("#3f7f45"), Color("#5f9b55"), Color("#93c475")]

var _w := 0
var _h := 0
var _img: Image
var _id := PackedInt32Array() ## cacho dono de cada pixel (-1 = vazio)
var _tone := PackedInt32Array() ## tom do pixel de copa (0..6), -1 = não é copa
var _pal: Array[Color] = []
var _bark: Array[Color] = BARK
var _seed := 0


## shape 0..5 (ordem do web); warm escolhe a paleta amarelada (na mata, a musgosa). `style` "forest" pinta a mata da
## Floresta de Viridian (_paint_forest).
func paint(shape: int, warm: bool, style := "") -> Image:
	if style == "forest":
		return _paint_forest(shape, warm)
	if style == "garden":
		return _paint_garden(shape, warm)
	_bark = BARK
	_seed = 101 + shape * 17
	_pal = LEAF_WARM if warm else LEAF_COOL
	match shape:
		0:
			_begin(34, 43)
			_trunk(15, 19, 28, 41, 0.0)
			_canopy([Vector4(17, 11, 9, 8), Vector4(9, 16, 7, 6), Vector4(25, 16, 7, 6), Vector4(17, 19, 11, 8), Vector4(10, 24, 7, 5), Vector4(24, 24, 7, 5), Vector4(17, 28, 9, 4)])
		1:
			_pal = PINE if not warm else LEAF_WARM
			_begin(30, 52)
			_trunk(13, 16, 40, 50, 0.0)
			_pine(15, [Vector3i(29, 42, 13), Vector3i(20, 34, 11), Vector3i(11, 25, 9), Vector3i(4, 15, 6), Vector3i(0, 7, 3)])
		2:
			_begin(44, 42)
			_trunk(19, 24, 27, 40, 0.0)
			_canopy([Vector4(22, 10, 8, 6), Vector4(13, 14, 8, 6), Vector4(31, 13, 8, 6), Vector4(22, 18, 13, 8), Vector4(10, 21, 8, 6), Vector4(34, 20, 8, 6), Vector4(22, 26, 11, 5)])
		3:
			_begin(40, 44)
			_trunk(18, 21, 28, 42, 0.0)
			_branch(18, 30, 11, 20)
			_branch(21, 30, 28, 19)
			_canopy([Vector4(11, 8, 6, 5), Vector4(29, 6, 6, 5), Vector4(12, 14, 9, 7), Vector4(28, 12, 9, 7), Vector4(15, 20, 7, 5), Vector4(25, 19, 7, 5)])
		4:
			_begin(40, 36)
			_trunk(18, 22, 23, 34, 0.0)
			_canopy([Vector4(20, 9, 9, 6), Vector4(11, 13, 8, 6), Vector4(29, 12, 8, 6), Vector4(20, 16, 13, 7), Vector4(20, 21, 10, 4)])
		_:
			_begin(34, 46)
			_trunk(15, 18, 26, 44, 3.0 / 18.0)
			_canopy([Vector4(20, 5, 5, 4), Vector4(19, 12, 8, 7), Vector4(13, 17, 7, 6), Vector4(25, 16, 6, 5), Vector4(18, 22, 9, 6), Vector4(18, 27, 7, 3)])
	_outline()
	var out := _img
	_img = null
	return out


## Mata (style "forest"): as 6 silhuetas ficam na mesma ordem (bolas, pino, roble, bifurcada, baixa, torcida), mas
## maiores, com casca escura e musgo. Número de imagens igual ao do bosque (tree_index não muda).
func _paint_forest(shape: int, warm: bool) -> Image:
	_bark = BARK_DARK
	_seed = 307 + shape * 23
	_pal = LEAF_MOSS if warm else LEAF_DEEP
	var trunk := Vector4i.ZERO # x0, x1, y0, y1 (para musgo, fungos e raízes)
	match shape:
		0:
			_begin(50, 60)
			trunk = Vector4i(21, 28, 40, 58)
			_trunk(21, 28, 40, 58, 0.0)
			_canopy([Vector4(25, 13, 12, 10), Vector4(13, 20, 10, 8), Vector4(37, 20, 10, 8), Vector4(25, 25, 15, 10), Vector4(11, 31, 9, 6), Vector4(39, 31, 9, 6), Vector4(25, 36, 12, 5)])
		1:
			_pal = PINE_DEEP if not warm else LEAF_MOSS
			_begin(38, 70)
			trunk = Vector4i(17, 21, 56, 68)
			_trunk(17, 21, 56, 68, 0.0)
			_pine(19, [Vector3i(42, 58, 18), Vector3i(32, 48, 15), Vector3i(22, 38, 12), Vector3i(12, 27, 9), Vector3i(4, 16, 6), Vector3i(0, 8, 3)])
		2:
			_begin(58, 54)
			trunk = Vector4i(25, 32, 34, 52)
			_trunk(25, 32, 34, 52, 0.0)
			_branch(25, 38, 14, 24)
			_branch(32, 38, 44, 23)
			_canopy([Vector4(29, 11, 10, 7), Vector4(16, 15, 10, 7), Vector4(42, 14, 10, 7), Vector4(29, 21, 17, 9), Vector4(12, 24, 9, 7), Vector4(46, 23, 9, 7), Vector4(29, 30, 14, 6)])
		3:
			_begin(50, 58)
			trunk = Vector4i(22, 26, 36, 56)
			_trunk(22, 26, 36, 56, 0.0)
			_branch(22, 40, 12, 24)
			_branch(26, 40, 38, 22)
			_canopy([Vector4(13, 10, 8, 6), Vector4(37, 8, 8, 6), Vector4(14, 18, 11, 8), Vector4(36, 16, 11, 8), Vector4(19, 26, 9, 6), Vector4(31, 25, 9, 6)])
		4:
			_begin(50, 42)
			trunk = Vector4i(22, 27, 28, 40)
			_trunk(22, 27, 28, 40, 0.0)
			_canopy([Vector4(25, 11, 11, 7), Vector4(13, 16, 10, 7), Vector4(37, 15, 10, 7), Vector4(25, 20, 16, 8), Vector4(25, 26, 12, 5)])
		_:
			_begin(42, 60)
			trunk = Vector4i(18, 22, 32, 58)
			_trunk(18, 22, 32, 58, 3.0 / 26.0)
			_canopy([Vector4(24, 7, 6, 5), Vector4(23, 15, 10, 8), Vector4(15, 21, 9, 7), Vector4(31, 20, 8, 6), Vector4(22, 27, 11, 7), Vector4(22, 32, 9, 4)])
	_roots(trunk.x, trunk.y, trunk.w)
	_bark_moss(trunk)
	if shape != 1:
		_lichen()
	_fungi(trunk)
	_outline()
	var out := _img
	_img = null
	return out


## Jardim (style "garden"): mesmas 6 formas e o mesmo número de imagens (tree_index não muda). 0, 2 e 4: cerejeiras em
## flor; 3 e 5: bordos; 1: pinheiro podado em nuvens (camadas chatas presas a galhos tortos).
func _paint_garden(shape: int, warm: bool) -> Image:
	_bark = BARK_DARK
	_seed = 503 + shape * 29
	match shape:
		0:
			_pal = SAKURA_WHITE if warm else SAKURA
			_begin(40, 46)
			_trunk(18, 21, 30, 44, 0.0)
			_branch(18, 32, 10, 22)
			_branch(21, 32, 30, 21)
			_canopy([Vector4(20, 10, 10, 7), Vector4(10, 16, 8, 6), Vector4(30, 15, 8, 6), Vector4(20, 19, 12, 7), Vector4(11, 24, 6, 4), Vector4(29, 24, 6, 4)])
		1:
			_pal = NIWAKI
			_begin(44, 46)
			_trunk(20, 23, 30, 44, 3.0 / 14.0)
			_branch(20, 34, 9, 27)
			_branch(23, 30, 35, 23)
			_branch(21, 24, 18, 12)
			_canopy([Vector4(20, 9, 9, 4), Vector4(9, 24, 8, 4), Vector4(35, 19, 8, 4), Vector4(24, 30, 7, 3)])
		2:
			_pal = SAKURA_WHITE if warm else SAKURA
			_begin(50, 42)
			_trunk(23, 27, 27, 40, 0.0)
			_branch(23, 32, 12, 22)
			_branch(27, 32, 39, 21)
			_canopy([Vector4(25, 10, 10, 6), Vector4(13, 14, 9, 6), Vector4(37, 13, 9, 6), Vector4(25, 18, 15, 7), Vector4(9, 21, 7, 5), Vector4(41, 20, 7, 5)])
		3:
			_pal = MAPLE_ORANGE if warm else MAPLE
			_begin(40, 44)
			_trunk(18, 21, 28, 42, 0.0)
			_branch(18, 30, 10, 20)
			_branch(21, 30, 29, 19)
			_canopy([Vector4(11, 9, 7, 5), Vector4(28, 8, 7, 5), Vector4(13, 16, 9, 6), Vector4(27, 15, 9, 6), Vector4(20, 21, 9, 5)])
		4:
			_pal = SAKURA_WHITE if warm else SAKURA
			_begin(44, 34)
			_trunk(20, 23, 22, 32, 0.0)
			_canopy([Vector4(22, 10, 10, 6), Vector4(12, 13, 8, 5), Vector4(32, 12, 8, 5), Vector4(22, 16, 13, 6)])
		_:
			_pal = MAPLE_ORANGE if warm else MAPLE
			_begin(36, 46)
			_trunk(16, 19, 26, 44, 4.0 / 18.0)
			_canopy([Vector4(21, 6, 6, 4), Vector4(20, 13, 9, 6), Vector4(12, 18, 7, 5), Vector4(28, 17, 7, 5), Vector4(19, 23, 9, 5)])
	_outline()
	var out := _img
	_img = null
	return out


## Raízes largas no pé: 2 de cada lado, descendo em diagonal (casca escura, luz por cima).
func _roots(x0: int, x1: int, y1: int) -> void:
	for side: int in [-1, 1]:
		var from: int = x0 if side < 0 else x1
		for k in 2:
			var length := 3 + k * 2
			for i in length:
				var x: int = from + side * (i + 1 + k)
				var y := y1 - 1 - k + int(float(i) * 0.5)
				if y > y1:
					continue
				_put(x, y, _bark[3] if i == 0 else _bark[1])
				_put(x, y + 1, _bark[0])


## Musgo na casca: manchas verdes do lado do sol (esquerda) e no pé do tronco.
func _bark_moss(trunk: Vector4i) -> void:
	for y in range(trunk.z, trunk.w + 1):
		for x in range(trunk.x - 3, trunk.y + 4):
			var px := x + PAD
			if px < 0 or px >= _w or _img.get_pixel(px, y).a < 0.5 or _tone[y * _w + px] >= 0:
				continue
			var k := float(x - trunk.x) / float(maxi(trunk.y - trunk.x, 1))
			var foot := float(y - trunk.z) / float(maxi(trunk.w - trunk.z, 1))
			var chance := (0.55 - k * 0.5) + foot * 0.25
			if _h01(x / 2, y / 2, 61) < chance * 0.6:
				_put(x, y, BARK_MOSS[clampi(int(_h01(x, y, 62) * 3.0 - k), 0, 2)])


## Barba-de-velho: fios de líquen que caem da borda de baixo da copa (2 a 6 px), em ~1 de cada 3 colunas.
func _lichen() -> void:
	for x in _w:
		var low := -1
		for y in range(_h - 1, -1, -1):
			if _tone[y * _w + x] >= 0:
				low = y
				break
		if low < 0 or _h01(x, 0, 71) > 0.34:
			continue
		var length := 2 + int(_h01(x, 1, 72) * 5.0)
		for i in length:
			var y := low + 1 + i
			if y >= _h or _img.get_pixel(x, y).a > 0.5:
				break
			_img.set_pixel(x, y, LICHEN[2] if i == 0 else (LICHEN[1] if i < length - 1 else LICHEN[0]))


## Orelhas-de-pau: 1 ou 2 fungos em prateleira no lado da sombra do tronco.
func _fungi(trunk: Vector4i) -> void:
	var n := 1 + int(_h01(trunk.x, trunk.w, 81) * 2.0)
	for k in n:
		var y := trunk.z + 6 + int(_h01(k, trunk.w, 82) * float(maxi(trunk.w - trunk.z - 10, 1)))
		var x := trunk.y + (1 if k == 0 else 0)
		_put(x - 1, y, FUNGUS[1])
		_put(x, y, FUNGUS[2])
		_put(x + 1, y, FUNGUS[1])
		_put(x, y + 1, FUNGUS[0])
		_put(x - 1, y + 1, FUNGUS[0])


func _begin(w: int, h: int) -> void:
	_w = w + PAD * 2
	_h = h
	_img = Image.create(_w, _h, false, Image.FORMAT_RGBA8)
	_id = PackedInt32Array()
	_id.resize(_w * _h)
	_id.fill(-1)
	_tone = PackedInt32Array()
	_tone.resize(_w * _h)
	_tone.fill(-1)


## Ponto em coordenadas da silhueta (sem a folga).
func _put(x: int, y: int, c: Color) -> void:
	var px := x + PAD
	if px < 0 or y < 0 or px >= _w or y >= _h:
		return
	_img.set_pixel(px, y, c)


func _h01(x: int, y: int, s: int) -> float:
	return PmdHash.unit(x, y, _seed + s)


## Tronco com casca: luz à esquerda, sombra à direita, veios verticais, raízes no pé e sombra da
## copa no alto. lean = quanto o tronco anda para a esquerda por linha, de baixo para cima.
func _trunk(x0: int, x1: int, y0: int, y1: int, lean: float) -> void:
	for y in range(y0, y1 + 1):
		var shift := int(floor(float(y1 - y) * lean))
		var a := x0 + shift
		var b := x1 + shift
		var flare := 0
		if y >= y1 - 1:
			flare = 2 if y == y1 else 1
		for x in range(a - flare, b + flare + 1):
			var k := float(x - a) / float(maxi(b - a, 1))
			var tone := 3 if k < 0.25 else (2 if k < 0.7 else 1)
			if x == a - flare:
				tone = 2
			if x == b + flare:
				tone = 0
			# Veios: riscos verticais escuros, em trechos de 3 linhas.
			if x > a and x < b and _h01(x, y / 3, 7) < 0.28:
				tone = maxi(tone - 1, 0)
			if x == a + 1 and _h01(x, y / 2, 8) > 0.25:
				tone = 4 if _h01(x, y, 9) < 0.6 else 3
			# Sombra da copa nas primeiras linhas.
			if y < y0 + 6:
				tone = maxi(tone - (2 if y < y0 + 3 else 1), 0)
			_put(x, y, _bark[tone])


## Galho do tronco até a copa (bifurcada), 2 px de largura.
func _branch(x0: int, y0: int, x1: int, y1: int) -> void:
	var steps := maxi(absi(x1 - x0), absi(y1 - y0))
	for i in steps + 1:
		var t := float(i) / float(steps)
		var x := int(round(lerpf(float(x0), float(x1), t)))
		var y := int(round(lerpf(float(y0), float(y1), t)))
		_put(x, y, _bark[3])
		_put(x + 1, y, _bark[1])


## Distância normalizada ao centro do montinho de folhas mais perto (0 no centro, ~1 na borda).
func _clump(x: int, y: int) -> Vector3:
	var cx := int(floor(float(x) / float(CLUMP)))
	var cy := int(floor(float(y) / float(CLUMP)))
	var best := 99.0
	var bd := Vector2.ZERO
	for b in range(-1, 2):
		for a in range(-1, 2):
			var gx := cx + a
			var gy := cy + b
			var c := Vector2(float(gx * CLUMP) + 1.0 + _h01(gx, gy, 31) * 3.0, float(gy * CLUMP) + 1.0 + _h01(gx, gy, 32) * 3.0)
			var d := (Vector2(float(x) + 0.5, float(y) + 0.5) - c) / 2.9
			var l := d.length_squared()
			if l < best:
				best = l
				bd = d
	return Vector3(bd.x, bd.y, sqrt(best))


## Copa de cachos (x, y, rx, ry), do fundo para a frente.
func _canopy(clusters: Array) -> void:
	var light := LIGHT.normalized()
	var bottom := 0.0
	for c in clusters:
		bottom = maxf(bottom, c.y + c.w)
	for k in clusters.size():
		var c: Vector4 = clusters[k]
		# Cachos de cima recebem mais sol; os de baixo ficam na sombra dos outros.
		var bias := (0.5 - (c.y - c.w) / maxf(bottom, 1.0)) * 0.22
		for y in range(int(c.y - c.w) - 2, int(c.y + c.w) + 3):
			for x in range(int(c.x - c.z) - 2, int(c.x + c.z) + 3):
				var px := x + PAD
				if px < 0 or y < 0 or px >= _w or y >= _h:
					continue
				var nx := (float(x) + 0.5 - c.x) / c.z
				var ny := (float(y) + 0.5 - c.y) / c.w
				var d := nx * nx + ny * ny
				var cl := _clump(x, y)
				# Borda recortada pelos montinhos de folha.
				if d > 1.0 + (0.55 - minf(cl.z, 1.0)) * 0.45:
					continue
				var sphere := Vector3(nx, ny, sqrt(maxf(0.0, 1.0 - minf(d, 1.0))))
				var leaf := Vector3(cl.x, cl.y, sqrt(maxf(0.0, 1.0 - minf(cl.z * cl.z, 1.0))))
				var n := (sphere * 0.85 + leaf * 0.38).normalized()
				# Sol no alto da copa, sombra embaixo (gradiente da copa inteira e de cada cacho).
				var level := n.dot(light) * 0.5 + 0.5 + bias + (0.45 - float(y) / maxf(bottom, 1.0)) * 0.45
				if ny > 0.45:
					level -= 0.08
				if cl.z > 0.85:
					level -= 0.12 # fresta entre montinhos
				level += (_h01(x, y, 33) - 0.5) * 0.08
				var tone := clampi(int(floor(level * 6.6)) - 1, 0, 5)
				var i := y * _w + px
				_id[i] = k
				_tone[i] = tone
	# Borda escura onde um cacho da frente encontra um de trás (do lado da sombra) e borda clara
	# do lado do sol.
	var marks := PackedInt32Array()
	marks.resize(_w * _h)
	marks.fill(0)
	for y in _h:
		for x in _w:
			var i := y * _w + x
			var k := _id[i]
			if k < 0:
				continue
			var behind := false
			for off in [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1)]:
				var xx: int = x + off.x
				var yy: int = y + off.y
				if xx < 0 or yy < 0 or xx >= _w or yy >= _h:
					continue
				var j := _id[yy * _w + xx]
				if j >= 0 and j < k:
					behind = true
			if behind:
				marks[i] = 1 if _tone[i] >= 3 else 2
	for y in _h:
		for x in _w:
			var i := y * _w + x
			var t := _tone[i]
			if t < 0:
				continue
			if marks[i] == 2:
				t = maxi(t - 2, 0)
			elif marks[i] == 1:
				t = mini(t + 1, 5)
			var col: Color = _pal[t]
			if t == 5 and _h01(x, y, 34) < 0.3:
				col = _pal[6] # brilho de folha
			_img.set_pixel(x, y, col)


## Pinheiro em camadas (topo, base, meia-largura), de baixo para cima: cada camada cobre o alto da
## de baixo. Franja da base em dentes, luz à esquerda, agulhas em risco diagonal.
func _pine(cx: int, tiers: Array) -> void:
	for k in tiers.size():
		var t: Vector3i = tiers[k]
		var top := t.x
		var bot := t.y
		var half := t.z
		var span := float(maxi(bot - top, 1))
		for y in range(top, bot + 3):
			for x in range(cx - half - 1, cx + half + 2):
				var u := float(y - top) / span
				var hw := float(half) * (0.12 + 0.88 * minf(u, 1.0))
				var dx := float(x) + 0.5 - float(cx)
				if absf(dx) > hw:
					continue
				# Dentes da franja: a base desce 0..2 px em ondas.
				var tooth := int(round((sin(float(x) * 1.6 + float(k)) * 0.5 + 0.5) * 2.0))
				if y > bot + tooth:
					continue
				var side := -dx / maxf(hw, 1.0)
				var level := 0.45 + side * 0.32 - u * 0.25 + float(k) * 0.05
				if y >= bot - 1:
					level -= 0.22
				if (x + y) % 3 == 0 and _h01(x, y, 41) < 0.55:
					level -= 0.12
				level += (_h01(x, y, 42) - 0.5) * 0.08
				var tone := clampi(int(floor(level * 7.0)), 0, 5)
				var col: Color = _pal[tone]
				if tone == 5 and _h01(x, y, 43) < 0.3:
					col = _pal[6]
				var px := x + PAD
				if px >= 0 and px < _w and y >= 0 and y < _h:
					_img.set_pixel(px, y, col)
					_id[y * _w + px] = k
					_tone[y * _w + px] = tone


## Contorno de 1 px: verde-escuro, mais claro do lado do sol (cima-esquerda).
func _outline() -> void:
	var marks: Array[Vector3i] = []
	for y in _h:
		for x in _w:
			if _img.get_pixel(x, y).a > 0.1:
				continue
			var below := y + 1 < _h and _img.get_pixel(x, y + 1).a > 0.1
			var right := x + 1 < _w and _img.get_pixel(x + 1, y).a > 0.1
			var above := y > 0 and _img.get_pixel(x, y - 1).a > 0.1
			var left := x > 0 and _img.get_pixel(x - 1, y).a > 0.1
			if not (below or right or above or left):
				continue
			# Vizinho opaco embaixo/à direita = este ponto está do lado do sol.
			marks.append(Vector3i(x, y, 1 if (below or right) and not (above or left) else 0))
	for m in marks:
		_img.set_pixel(m.x, m.y, _pal[1] if m.z == 1 else OUTLINE)
