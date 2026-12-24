class_name MapArt
extends RefCounted

## Pixel art dos pinos e ornamentos do Mapa-Múndi e do Mapa Regional (`ChestArt.rows_image`).
## Todas as texturas ficam em cache estático por chave e são desenhadas em escala inteira 2×
## com TEXTURE_FILTER_NEAREST.

const INK := Color("1b1426")
const GOLD_HI := Color("fff6c4")
const GOLD_LT := Color("ffe27a")
const GOLD_MD := Color("d99b26")
const GOLD_DK := Color("8c5a18")

const WORLD_PIN_OPEN_ROWS := [
	"....kkkkkkkk....",
	"..kkhrrrrrrrkk..",
	".khhrrrrrrrrrsk.",
	".khwrrrrrrrrssk.",
	"khhrrrrrrrrrrssk",
	"krrrrrrrrrrrrssk",
	"krrrrrkkkkrrrrsk",
	"kkkkkkwwwwkkkkkk",
	"kggggkwggwkggggk",
	"kwwwwkwwwwkggggk",
	"kwwwwwkkkkgggggk",
	"kwwwwwwwwggggggk",
	".kwwwwwwggggggk.",
	".kggggggggggggk.",
	"..kkggggggggkk..",
	"...kkggggggkk...",
	"....kkyyyyok....",
	".....kkyyok.....",
	"......kyok......",
	".......kk.......",
]

const WORLD_PIN_DONE_ROWS := [
	"..k...kkkk...k..",
	"..kwk.kwwk.kwk..",
	"..kyyykwwkyyyk..",
	"..kkyyyyyyyykk..",
	".kkhhyyyyyyookk.",
	"khhhyyyyyyyyyosk",
	"kyyyyykkkkyysook",
	"kkkkkkwwwwkkkkkk",
	"kwwwwkwggwkggggk",
	"kwwwwkwwwwkggggk",
	"kwwwwwkkkkgggggk",
	"kwwwwwwwwggggggk",
	".kwwwwwwggggggk.",
	".kggggggggggggk.",
	"..kkggggggggkk..",
	"...kkggggggkk...",
	"....kkyyyyok....",
	".....kkyyok.....",
	"......kyok......",
	".......kk.......",
]

const WORLD_PIN_LOCKED_ROWS := [
	"....kkkkkk....",
	"...kssssssk...",
	"..ksskkkkssk..",
	"..ksk....ksk..",
	"..ksk....ksk..",
	"..ksk....ksk..",
	".kkkkkkkkkkkk.",
	".kbbddddddbbk.",
	".kbmdddddddbk.",
	".kbmddkkdddbk.",
	".kbmddwwdddbk.",
	".kbmddkkdddbk.",
	".kbmddwkdddbk.",
	".kbmddkkdddbk.",
	".kbddddddddbk.",
	".kddddddddssk.",
	"..kkkkkkkkkk..",
]

const SITE_GYM_ROWS := [
	"..kkkkkkkkkkkk..",
	".kyyyyyyyyyyyok.",
	".kykllllllllkok.",
	".kyklmmmmmmmdok.",
	".kyklmwwmmmmdok.",
	".kyklmwwmmmmdok.",
	".kyklmmmmmmmdok.",
	".kykmmmmmmmmdok.",
	".kykmmmddmmmdok.",
	"..kykmmddddkok..",
	"..kykmdddddkok..",
	"...kykddddkok...",
	"....kykddkok....",
	".....kykkok.....",
	"......kyok......",
	".......kk.......",
]

const SITE_SPECIAL_ROWS := [
	".......kk.......",
	"......kllk......",
	".....klmmlk.....",
	"....klmmmmlk....",
	"...klmmwwmmlk...",
	"..klmmwwwwmmmk..",
	".klmmwwyywwmmdk.",
	"klmmwwyyyywwmmdk",
	"klmmwwyyyywwdddk",
	".kmmwwyywwddddk.",
	"..kmmwwwwddddk..",
	"...kmmwwddddk...",
	"....kmdddddk....",
	".....kddddk.....",
	"......kddk......",
	".......kk.......",
]

const SITE_FINAL_ROWS := [
	"........kk........",
	".......kllk.......",
	"......klmmlk......",
	".....klmwwmlk.....",
	"..kk.klmwwmlk.kk..",
	".kyykklmmmmkkkyyk.",
	".koyykmmwwmkyyook.",
	"..koyklwwwwlkook..",
	"kkoyyklwwwwlkyyokk",
	"kyyookmwwwwmkooyyk",
	"kkookkmddddmkkookk",
	"..kkkkmddddmkkkk..",
	".....kmddddmk.....",
	".....kddssddk.....",
	"......kddddk......",
	".......kddk.......",
	".......kssk.......",
	"........kk........",
]

const SITE_WON_ROWS := [
	"....kkkkkkkk....",
	"..kkhhyyyyookk..",
	".khhhyyyyyyyook.",
	".khyyykwwkyyyok.",
	"khyyyykwwkyyyysk",
	"kykwwwwwwwwwwkyk",
	"kyykwwwwwwwwkyok",
	"kyyykwwwwwwkyook",
	"kyyykwwwwwwkyook",
	"kyykwwkwwkwwkyok",
	"koykwk.kk.kwkook",
	".koyyyyyyyyyook.",
	".koyyyyyyyyyook.",
	".kooyyyyyyyoook.",
	"..kkkooooookkk..",
	"....kkkkkkkk....",
]

## Local secreto sem pista: disco de pedra gasto com o "?" quase apagado.
const SITE_SECRET_ROWS := [
	"...kkkkkkkk...",
	"..kllllllbbk..",
	".kllbqqqqbbdk.",
	"klbbqqbbqqbbdk",
	"klbbqqbbqqbbdk",
	"klbbbbbbqqbbdk",
	"klbbbbbqqbbbdk",
	"klbbbbqqbbbbdk",
	"kbbbbbqqbbbbdk",
	"kbbbbbbbbbbddk",
	"kbbbbbqqbbbddk",
	".kbbbbqqbbddk.",
	"..kddddddddk..",
	"...kkkkkkkk...",
]

## Local secreto com boato: balão de fala em pergaminho, com a ponta no lugar.
const SITE_RUMOR_ROWS := [
	"..kkkkkkkkkkkk..",
	".khhhhhhhhhhhpk.",
	"khhppqqqqqppppsk",
	"khppqqppqqrpppsk",
	"khppqqppqqrpppsk",
	"khppppppqqrpppsk",
	"khpppppqqrppppsk",
	"khpppppqrpppppsk",
	"khppppppppppppsk",
	"kpppppqqrpppppsk",
	"kpppppqqrppppssk",
	".kssssssssssssk.",
	"..kkkkkppskkkk..",
	"......kpsk......",
	"......ksk.......",
	".......k........",
]

## "?" à mão, em tinta, no esboço do painel do local secreto.
const INK_QUESTION_ROWS := [
	"...qqqqqq...",
	"..qqqqqqqq..",
	".qqq....qqq.",
	".qq......qq.",
	"qq.......qq.",
	".........qq.",
	"........qqq.",
	"......qqqq..",
	".....qqq....",
	".....qq.....",
	"....qqq.....",
	"....qq......",
	"............",
	"....qq......",
	"...qqqq.....",
	"....qq......",
]

const TACK_ROWS := [
	"..kkkk..",
	".khhyyk.",
	"khwhyyok",
	"khhyyyok",
	"kyyyyook",
	".kyyook.",
	"..kkkk..",
]

## Névoa sobre um local secreto: tamanho em px de arte, quadros (0 fechada, 1 entreaberta pelo boato, o resto é a abertura) e
## os tufos (x, y, raio) a partir do centro, de trás para a frente.
const FOG_SIZE := Vector2i(72, 44)
const FOG_STEPS := 9
const FOG_PUFFS: Array[Vector3] = [
	Vector3(-7, -8, 6), Vector3(5, -9, 7), Vector3(15, -5, 5), Vector3(-16, -3, 6), Vector3(-1, -4, 8), Vector3(19, 1, 5),
	Vector3(-21, 3, 4), Vector3(10, 0, 8), Vector3(-10, 2, 8), Vector3(1, 5, 8), Vector3(-16, 6, 5), Vector3(14, 6, 6),
	Vector3(-6, 9, 5), Vector3(7, 9, 5),
]
const BAYER: Array[int] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]

const SITE_LOCKED_ROWS := [
	"....kkkkkk....",
	"...kssssssk...",
	"..ksskkkkssk..",
	"..ksk....ksk..",
	"..ksk....ksk..",
	".kkkkkkkkkkkk.",
	".kbbddddddbbk.",
	".kbmddkkdddbk.",
	".kbmddwwdddbk.",
	".kbmddwkdddbk.",
	".kbmddkkdddbk.",
	".kbddddddddbk.",
	".kddddddddssk.",
	"..kkkkkkkkkk..",
]

const CORNER_RIVET_ROWS := [
	"kkkkkkkk",
	"khhyyyok",
	"khykkyok",
	"kykwwkyk",
	"kykwwkyk",
	"kyokkyok",
	"kooooook",
	"kkkkkkkk",
]

const HINT_SWIRL_ROWS: Array = [
	["............", "...mmmmm....", "..mdddddm...", ".mdd...wdm..", ".md.ddd.dm..", ".md.dww.dm..", ".mdd...ddm..", "..mwddddm...", "...mmmmm...."],
	["............", "...wwmmm....", "..mdddddw...", ".mdd...ddm..", ".mw.dwd.dm..", ".md.dwd.dm..", ".mdd...dwm..", "..mdddddm...", "...mmmww...."],
	["............", "...mmmww....", "..wdddddm...", ".wdd...ddm..", ".md.wwd.dm..", ".md.ddd.wm..", ".mdd...ddm..", "..mdddwdm...", "...wwmmm...."],
]

static var _cache: Dictionary = {}


static func world_pin_open() -> Texture2D:
	return _cached("world_open", WORLD_PIN_OPEN_ROWS, {
		"k": INK,
		"r": Color("e63e32"),
		"h": Color("ff8a7a"),
		"s": Color("a62020"),
		"w": Color("f7f9fc"),
		"g": Color("b8c6d8"),
		"y": GOLD_LT,
		"o": GOLD_MD,
	})


static func world_pin_done() -> Texture2D:
	return _cached("world_done", WORLD_PIN_DONE_ROWS, {
		"k": INK,
		"y": GOLD_LT,
		"h": GOLD_HI,
		"s": GOLD_MD,
		"o": GOLD_DK,
		"w": Color("f7f9fc"),
		"g": Color("b8c6d8"),
	})


static func world_pin_locked() -> Texture2D:
	return _cached("world_locked", WORLD_PIN_LOCKED_ROWS, {
		"k": Color("181d26"),
		"s": Color("b5c2d1"),
		"b": Color("657587"),
		"m": Color("7d8fa3"),
		"d": Color("414c5c"),
		"w": Color("dce6f2"),
	})


## Pena do boato no mapa-múndi: o ícone 12 × 12 do item-chave (cálamo embaixo à esquerda, ponta no alto à direita), espelhado
## em pixels inteiros para a ponta mirar outro canto, com 1 px de papel em volta para não sumir na água nem na mata.
static func hint_feather(id: String, flip_x: bool, flip_y: bool) -> Texture2D:
	var key := "feather|%s|%d%d" % [id, int(flip_x), int(flip_y)]
	if not _cache.has(key):
		var art := UiIcons.key_icon(id).get_image()
		if flip_x:
			art.flip_x()
		if flip_y:
			art.flip_y()
		var img := Image.create(art.get_width() + 2, art.get_height() + 2, false, Image.FORMAT_RGBA8)
		for y in art.get_height():
			for x in art.get_width():
				if art.get_pixel(x, y).a > 0.0:
					for near: Vector2i in [Vector2i(0, 1), Vector2i(2, 1), Vector2i(1, 0), Vector2i(1, 2)]:
						img.set_pixel(x + near.x, y + near.y, Color("f6ecca"))
		img.blend_rect(art, Rect2i(Vector2i.ZERO, art.get_size()), Vector2i.ONE)
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key] as Texture2D


## Redemoinho pequeno que respira no ponto do mar para onde as penas apontam (3 passos).
static func hint_swirl(step: int) -> Texture2D:
	return _cached("swirl|%d" % step, HINT_SWIRL_ROWS[step], {"d": Color("123a78"), "m": Color("2f7fc4"), "w": Color("d8f6ff")})


static func site_pin_gym(tint: Color) -> Texture2D:
	var key := "gym|" + tint.to_html(false)
	if _cache.has(key):
		return _cache[key] as Texture2D
	var pal := {
		"k": INK,
		"y": GOLD_LT,
		"o": GOLD_MD,
		"l": tint.lightened(0.34),
		"m": tint,
		"d": tint.darkened(0.36),
		"w": Color("fff9e6"),
	}
	return _cached(key, SITE_GYM_ROWS, pal)


static func site_pin_special(tint: Color) -> Texture2D:
	var key := "spec|" + tint.to_html(false)
	if _cache.has(key):
		return _cache[key] as Texture2D
	var pal := {
		"k": INK,
		"l": tint.lightened(0.36),
		"m": tint,
		"d": tint.darkened(0.38),
		"w": Color("f7fbff"),
		"y": GOLD_LT,
	}
	return _cached(key, SITE_SPECIAL_ROWS, pal)


static func site_pin_final() -> Texture2D:
	return _cached("site_final", SITE_FINAL_ROWS, {
		"k": INK,
		"l": Color("d4a8ff"),
		"m": Color("9658eb"),
		"d": Color("632ea8"),
		"s": Color("3f1b73"),
		"w": Color("f2e8ff"),
		"y": GOLD_LT,
		"o": GOLD_MD,
	})


static func site_pin_won() -> Texture2D:
	return _cached("site_won", SITE_WON_ROWS, {
		"k": INK,
		"h": GOLD_HI,
		"y": GOLD_LT,
		"s": GOLD_MD,
		"o": GOLD_DK,
		"w": Color("fffef2"),
	})


## Local secreto: pedra apagada com "?" sem pista; balão de pergaminho com boato.
static func site_pin_secret(rumor: bool) -> Texture2D:
	if rumor:
		return _cached("site_rumor", SITE_RUMOR_ROWS, {
			"k": INK, "h": Color("fff6dc"), "p": Color("efdcb0"), "s": Color("c49f62"), "q": Color("c8392f"), "r": Color("8a2220"),
		})
	return _cached("site_secret", SITE_SECRET_ROWS, {
		"k": Color("181d26"), "l": Color("5b6878"), "b": Color("424d5b"), "d": Color("2f3845"), "q": Color("8f9dad"),
	})


## O mesmo desenho todo em creme: o clarão de um quadro na revelação.
static func flash_of(tex: Texture2D) -> Texture2D:
	var key := "flash|%d" % tex.get_instance_id()
	if not _cache.has(key):
		var img := tex.get_image()
		for y in img.get_height():
			for x in img.get_width():
				if img.get_pixel(x, y).a > 0.0:
					img.set_pixel(x, y, Color("fffbe6"))
		_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key] as Texture2D


static func tack() -> Texture2D:
	return _cached("tack", TACK_ROWS, {"k": INK, "w": Color("fffbe0"), "h": GOLD_HI, "y": GOLD_LT, "o": GOLD_MD})


## Quadro `step` da névoa (0 a FOG_STEPS - 1): tufos em três planos com a passagem pontilhada. Ao abrir, eles se afastam,
## encolhem e se desfazem no pontilhado; na segunda metade, faíscas douradas saem do lugar.
static func fog(step: int) -> Texture2D:
	var key := "fog|%d" % step
	if _cache.has(key):
		return _cache[key] as Texture2D
	var img := Image.create(FOG_SIZE.x, FOG_SIZE.y, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var t := float(step) / float(FOG_STEPS - 1)
	var mid := Vector2(FOG_SIZE) * 0.5
	var light := Color("eef3f7")
	var body := Color("c3cfdc")
	var shade := Color("93a3b8")
	var edge := Color("5d6e88")
	for y in FOG_SIZE.y:
		for x in FOG_SIZE.x:
			var bayer := (float(BAYER[(y % 4) * 4 + x % 4]) + 0.5) / 16.0
			for i in range(FOG_PUFFS.size() - 1, -1, -1):
				var puff := FOG_PUFFS[i]
				var c := mid + Vector2(puff.x, puff.y) * (1.0 + 0.75 * t)
				var r := puff.z * (1.0 - 0.55 * t) + 0.4
				var q := Vector2(float(x) + 0.5, float(y) + 0.5) - c
				var d := q.length()
				if d > r:
					continue
				if step >= 2 and bayer < (t - 0.2) * 1.3:
					break
				var lit := (-q.x * 0.45 - q.y * 0.9) / r + (bayer - 0.5) * 0.34
				var col := light if lit > 0.34 else (body if lit > -0.36 else shade)
				if d > r - 1.0 and q.y > r * 0.45 and puff.y > 0.0:
					col = edge
				img.set_pixel(x, y, col)
				break
	if step >= 5 and step < FOG_STEPS - 1:
		for k in 8:
			var ray := Vector2.from_angle(float(k) * TAU / 8.0 + 0.39) * (11.0 + 3.0 * float(step - 5))
			var at := Vector2i((mid + ray * Vector2(1.0, 0.8)).round())
			img.set_pixelv(at, GOLD_HI)
			if step < 7: # estrelinha de cinco px; no último passo, só o ponto
				for off: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					img.set_pixelv(at + off, GOLD_LT if k % 2 == 0 else GOLD_MD)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


## Tábuas de madeira que se repetem (fundo do quadro de pistas), já em 2×.
static func planks() -> Texture2D:
	if _cache.has("planks"):
		return _cache["planks"] as Texture2D
	var img := Image.create(64, 40, false, Image.FORMAT_RGBA8)
	for y in 40:
		var row := y % 20
		var board := y / 20
		for x in 64:
			var col := Color("2a1f15")
			if row == 0:
				col = Color("120d09")
			elif row == 1:
				col = Color("38291b")
			elif row == 19:
				col = Color("1d150e")
			elif x == (20 if board == 0 else 51):
				col = Color("150f0a") # emenda
			else:
				# Veios: riscos compridos, deslocados por linha.
				var vein := posmod(x * 3 + row * row * 7 + board * 29, 61)
				if row % 4 == 2 and vein < 34:
					col = Color("231a11")
				elif row % 5 == 3 and vein > 44:
					col = Color("32251a")
			img.set_pixel(x, y, col)
	return _doubled("planks", img)


## Bilhete de pergaminho rasgado (nove partes, margem NOTE_MARGIN), já em 2×, com a sombra dele na madeira. `faded` = papel
## velho e sem nada escrito que preste.
const NOTE_MARGIN := 14
static func note(faded: bool) -> Texture2D:
	var key := "note|%s" % faded
	if _cache.has(key):
		return _cache[key] as Texture2D
	var w := 46
	var h := 30
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var paper := Color("b7a98a") if faded else Color("e9d6a8")
	var hi := paper.lightened(0.28)
	var low := paper.darkened(0.17)
	var rim := Color("4a3b28") if faded else Color("6e4c22")
	# Quanto o rasgo come de cada lado, por px: trechos de tamanhos diferentes, para não parecer picote de selo.
	var torn := "0000000011100000000001122110000000000011000000001000000000011100"
	var bite := func(k: int, salt: int) -> int: return int(torn[posmod(k + salt * 17, torn.length())])
	var inside := func(x: int, y: int) -> bool:
		return x >= bite.call(y, 1) and x < w - 2 - bite.call(y, 4) and y >= bite.call(x, 2) and y < h - 2 - bite.call(x, 3)
	for y in h:
		for x in w:
			if not inside.call(x, y):
				if inside.call(x - 1, y - 2) or inside.call(x - 2, y - 1):
					img.set_pixel(x, y, Color(0, 0, 0, 0.5))
				continue
			var col := paper
			if not (inside.call(x - 1, y) and inside.call(x + 1, y) and inside.call(x, y - 1) and inside.call(x, y + 1)):
				col = rim
			elif not (inside.call(x, y - 2) and inside.call(x - 2, y)):
				col = hi
			elif not (inside.call(x, y + 2) and inside.call(x + 2, y)) or (y > h - 7 and (x + y) % 2 == 0):
				col = low
			img.set_pixel(x, y, col)
	return _doubled(key, img)


## Esboço à mão do pedaço do mapa em volta de `at` (px de arte de `map`), em tons de sépia, com o "?" no meio. Com boato, o
## "?" é de tinta vermelha e alguém cercou o lugar; sem, o miolo está apagado. Do tamanho `size`, em px de arte.
static func sketch(key: String, map: Image, at: Vector2i, size: Vector2i, rumor: bool) -> Texture2D:
	key = "sketch|%s|%s|%d" % [key, rumor, size.y]
	if _cache.has(key):
		return _cache[key] as Texture2D
	var tones: Array[Color] = [Color("7a5a34"), Color("a98655"), Color("cdb07a"), Color("e3cd9b")]
	var img := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	var from := Vector2i(clampi(at.x - size.x / 2, 0, map.get_width() - size.x), clampi(at.y - size.y / 2, 0, map.get_height() - size.y))
	var mid := Vector2(at - from)
	for y in size.y:
		for x in size.x:
			var src := map.get_pixel(from.x + x, from.y + y)
			var bayer := (float(BAYER[(y % 4) * 4 + x % 4]) + 0.5) / 16.0
			var lum := src.get_luminance()
			var sea := _is_sea(src)
			var coast := sea and ((x > 0 and not _is_sea(map.get_pixel(from.x + x - 1, from.y + y))) or (y > 0 and not _is_sea(map.get_pixel(from.x + x, from.y + y - 1)))
				or (x < size.x - 1 and not _is_sea(map.get_pixel(from.x + x + 1, from.y + y))))
			var v := 0.86 if sea else lum * 0.95 + 0.1
			if sea and (y % 5 == 0 and (x + y * 3) % 11 < 5): # ondinhas a traço
				v = 0.5
			var away := (Vector2(x, y) - mid) * Vector2(1.0, 1.25)
			var fade := clampf(1.0 - (away.length() - (13.0 if rumor else 20.0)) / 12.0, 0.0, 1.0)
			var tone := 0 if coast else clampi(int(v * 4.0 + (bayer - 0.5) * 0.4), 0, 3)
			if fade > bayer:
				tone = 3
			img.set_pixel(x, y, tones[tone])
	var ink := Color("b8322a") if rumor else Color("94764a")
	if rumor:
		for k in 64: # o círculo de quem anotou, com falhas
			if k % 9 < 7:
				var p := Vector2i((mid + Vector2.from_angle(float(k) / 64.0 * TAU) * Vector2(17.0, 13.0 + float(k) / 40.0)).round())
				for q: Vector2i in [p, p + Vector2i(1, 0)]:
					if Rect2i(Vector2i.ZERO, size).has_point(q):
						img.set_pixelv(q, ink)
	var corner := Vector2i(mid) - Vector2i(6, 8)
	for y in INK_QUESTION_ROWS.size():
		for x in (INK_QUESTION_ROWS[y] as String).length():
			if (INK_QUESTION_ROWS[y] as String)[x] == "q" and Rect2i(Vector2i.ZERO, size).has_point(corner + Vector2i(x, y)):
				img.set_pixelv(corner + Vector2i(x, y), ink)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex


static func _is_sea(c: Color) -> bool:
	return c.b > c.g * 1.05 and c.b > c.r * 1.4


static func _doubled(key: String, img: Image) -> Texture2D:
	img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
	_cache[key] = ImageTexture.create_from_image(img)
	return _cache[key] as Texture2D


static func site_pin_locked() -> Texture2D:
	return _cached("site_locked", SITE_LOCKED_ROWS, {
		"k": Color("181d26"),
		"s": Color("9aa8b8"),
		"b": Color("5f6e80"),
		"m": Color("748496"),
		"d": Color("3a4452"),
		"w": Color("d5e0ed"),
	})


static func corner_rivet() -> Texture2D:
	return _cached("corner_rivet", CORNER_RIVET_ROWS, {
		"k": INK,
		"h": GOLD_HI,
		"y": GOLD_LT,
		"o": GOLD_MD,
		"w": Color("fffbe0"),
	})


static func _cached(key: String, rows: Array, pal: Dictionary) -> Texture2D:
	if _cache.has(key):
		return _cache[key] as Texture2D
	var tex := ImageTexture.create_from_image(ChestArt.rows_image(rows, pal))
	_cache[key] = tex
	return tex
