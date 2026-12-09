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

var _w := 0
var _h := 0
var _img: Image
var _id := PackedInt32Array() ## cacho dono de cada pixel (-1 = vazio)
var _tone := PackedInt32Array() ## tom do pixel de copa (0..6), -1 = não é copa
var _pal: Array[Color] = []
var _seed := 0


## shape 0..5 (ordem do web); warm escolhe a paleta amarelada.
func paint(shape: int, warm: bool) -> Image:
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
			_put(x, y, BARK[tone])


## Galho do tronco até a copa (bifurcada), 2 px de largura.
func _branch(x0: int, y0: int, x1: int, y1: int) -> void:
	var steps := maxi(absi(x1 - x0), absi(y1 - y0))
	for i in steps + 1:
		var t := float(i) / float(steps)
		var x := int(round(lerpf(float(x0), float(x1), t)))
		var y := int(round(lerpf(float(y0), float(y1), t)))
		_put(x, y, BARK[3])
		_put(x + 1, y, BARK[1])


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
