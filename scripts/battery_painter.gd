class_name BatteryPainter
extends RefCounted

## Carcaça da bateria da tela de loading (plano 2026-12-03-loading-pikachu) em pixel art pintada uma vez:
## pilha deitada com corpo cilíndrico (luz de cima, reflexo em faixa), tampas de latão com frisos, polo
## "+" à direita, bobina de cobre à esquerda (onde o raio do Pikachu acerta) e a janela de vidro escura
## onde o shader loading_battery acende as células. Contorno escuro de 1 px em volta de tudo.
## As medidas abaixo (px de arte) são compartilhadas com o shader e com a LoadingScene.

const W := 104
const H := 50
const BODY := Rect2i(12, 8, 78, 40) ## corpo; a última linha (y 47) encosta no chão
const RADIUS := 5
const CAP_L := Rect2i(12, 8, 8, 40) ## tampa esquerda (latão)
const CAP_R := Rect2i(82, 8, 8, 40)
const NUB := Rect2i(90, 19, 6, 18) ## polo positivo
const COIL := Rect2i(4, 21, 8, 12) ## bobina de cobre (entrada da carga)
const TIP := Vector2i(3, 27) ## ponta da bobina: onde o raio chega
const WINDOW := Rect2i(23, 13, 56, 30) ## moldura da janela (por fora)
const GLASS := Rect2i(25, 15, 52, 26) ## vidro (por dentro da moldura)
const CELLS := 10
const CELL_ORIGIN := Vector2i(26, 17)
const CELL_SIZE := Vector2i(4, 22)
const CELL_STEP := 5

const OUTLINE := Color("#0a0f12")
const METAL: Array[Color] = [Color("#0f2129"), Color("#17323d"), Color("#214654"), Color("#2f6070"), Color("#4f8f98"), Color("#a6e0da")]
const BRASS: Array[Color] = [Color("#3f2608"), Color("#6b4210"), Color("#9c6618"), Color("#cf9a2c"), Color("#f2c95a"), Color("#fff1a8")]
const COPPER: Array[Color] = [Color("#3a1a0c"), Color("#6e3318"), Color("#a8552a"), Color("#d9824a"), Color("#ffc08a")]
const GLASS_DARK := Color("#061217")
const GLASS_MID := Color("#0b1f26")

static var _cached: ImageTexture


## A textura sai pintada só na primeira tela de loading do processo.
static func texture() -> ImageTexture:
	if _cached == null:
		_cached = ImageTexture.create_from_image(BatteryPainter.new().paint())
	return _cached


func paint() -> Image:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var mask := PackedByteArray()
	mask.resize(W * H)
	for y in H:
		for x in W:
			var c := _shade(x, y)
			if c.a > 0.0:
				img.set_pixel(x, y, c)
				mask[y * W + x] = 1
	# Contorno: pixel vazio encostado (8 vizinhos) em pixel pintado.
	for y in H:
		for x in W:
			if mask[y * W + x] == 1:
				continue
			var near := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var nx := x + dx
					var ny := y + dy
					if nx >= 0 and ny >= 0 and nx < W and ny < H and mask[ny * W + nx] == 1:
						near = true
			if near:
				img.set_pixel(x, y, OUTLINE)
	return img


## Faixa de tom do cilindro deitado (0 = embaixo, escuro; 5 = reflexo), com pontilhado nas transições.
static func _cyl_tone(x: int, y: int, top: int, h: int) -> int:
	var t := (float(y - top) + 0.5) / float(h)
	var dith := 0.035 if (x + y) % 2 == 0 else -0.035
	t += dith
	if t < 0.07:
		return 3
	if t < 0.16:
		return 5
	if t < 0.24:
		return 4
	if t < 0.5:
		return 3
	if t < 0.74:
		return 2
	if t < 0.9:
		return 1
	return 0


static func _in_round(r: Rect2i, rad: int, x: int, y: int) -> bool:
	if not r.has_point(Vector2i(x, y)):
		return false
	var cx := clampi(x, r.position.x + rad, r.end.x - 1 - rad)
	var cy := clampi(y, r.position.y + rad, r.end.y - 1 - rad)
	var dx := float(x - cx)
	var dy := float(y - cy)
	return dx * dx + dy * dy <= float(rad * rad) + 0.5


func _shade(x: int, y: int) -> Color:
	var p := Vector2i(x, y)
	# Bobina de cobre: anéis de 2 px, com a ponta arredondada que recebe o raio.
	if COIL.has_point(p) or (absi(x - TIP.x) <= 1 and absi(y - TIP.y) <= 1):
		if x <= TIP.x + 1 and absi(y - TIP.y) <= 1:
			return COPPER[4] if y == TIP.y - 1 else COPPER[3]
		var ring := (x - COIL.position.x) % 3
		var tone := _cyl_tone(x, y, COIL.position.y, COIL.size.y)
		var k := clampi(tone - 1, 0, 4) if ring != 2 else 0
		return COPPER[k]
	if _in_round(Rect2i(NUB.position.x - 2, NUB.position.y, NUB.size.x + 2, NUB.size.y), 2, x, y):
		var tn := _cyl_tone(x, y, NUB.position.y, NUB.size.y)
		if x == NUB.end.x - 1:
			tn = maxi(tn - 1, 0)
		return BRASS[tn]
	if not _in_round(BODY, RADIUS, x, y):
		return Color(0, 0, 0, 0)
	var tone := _cyl_tone(x, y, BODY.position.y, BODY.size.y)
	if CAP_L.has_point(p) or CAP_R.has_point(p):
		var cap := CAP_L if CAP_L.has_point(p) else CAP_R
		var lx := x - cap.position.x
		# Frisos: duas colunas mais escuras e uma clara colada à emenda com o corpo.
		if lx == 1 or lx == 6:
			tone = maxi(tone - 2, 0)
		if (cap == CAP_L and lx == cap.size.x - 1) or (cap == CAP_R and lx == 0):
			return OUTLINE
		var sign_c := _cap_sign(cap == CAP_R, lx, y)
		if sign_c:
			return BRASS[maxi(tone - 3, 0)]
		return BRASS[tone]
	# Moldura da janela: aro escuro com quina clara em cima e à esquerda.
	if WINDOW.has_point(p) and not GLASS.has_point(p):
		if x == WINDOW.position.x or y == WINDOW.position.y:
			return METAL[0]
		if x == WINDOW.end.x - 1 or y == WINDOW.end.y - 1:
			return METAL[4]
		return OUTLINE
	if GLASS.has_point(p):
		return GLASS_MID if y < GLASS.position.y + 3 else GLASS_DARK
	# Corpo: faixa de raio (amarelo-elétrico) abaixo da janela, com um ziguezague escuro em relevo.
	if y >= WINDOW.end.y + 1 and y <= WINDOW.end.y + 3 and x > CAP_L.end.x and x < CAP_R.position.x - 1:
		var zz := (x / 2) % 2
		if y == WINDOW.end.y + 1 + zz * 2:
			return BRASS[1]
		return BRASS[mini(tone + 1, 5)]
	return METAL[tone]


## "−" gravado na tampa esquerda e "+" na direita (altura do meio).
static func _cap_sign(plus: bool, lx: int, y: int) -> bool:
	var cy := BODY.position.y + BODY.size.y / 2 - 1
	var cx := 4 if plus else 3
	var hor := y == cy and absi(lx - cx) <= 2
	var ver := plus and lx == cx and absi(y - cy) <= 2
	return hor or ver
