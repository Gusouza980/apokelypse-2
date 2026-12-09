class_name ChestArt
extends RefCounted

## Pixel art dos baús (plano 2026-12-08-baus-e-mapa-do-tesouro, B6), no traço das árvores e dos ícones: linhas de
## caracteres → Image, feitas uma vez e guardadas. 1 px de arte = PX px de mundo (web PX = 2).
## - Baú pequeno (16 × 13): madeira clara com cintas douradas e a lingueta no meio; duas camadas de rachadura que
##   aparecem quando a vida cai (2/3 e 1/3).
## - Baú com cadeado (22 × 16): madeira vermelha escura, moldura dourada; o cadeado (8 × 10) é peça à parte, para tremer
##   enquanto a barra enche e saltar ao abrir.
## A tampa e o corpo saem do mesmo desenho (recorte na linha da junta) para o estouro (chest_burst.gd).
## Cada textura tem a versão "branca" (silhueta) para o clarão do golpe.

const PX := 2.0
const SMALL_SEAM := 5 ## linha da junta tampa/corpo no desenho do baú pequeno
const BIG_SEAM := 6
const INK := Color("2a1a10")

const SMALL_ROWS := [
	"..kkkkkkkkkkkk..", ".klwyllllllyllk.", "klbbybbbbbbybbnk", "kbbbybbbbbbybbnk", "knnnonnnnnnonnnk",
	"kkkkkkkyykkkkkkk", "kbbbybkyykbybbnk", "kbbbybkookbybbnk", "kbbbybbkkbbybbnk", "knbbybbbbbbybbnk",
	"knnnonnnnnnonnnk", "kssssssssssssssk", "kkkkkkkkkkkkkkkk"]
const BIG_ROWS := [
	"...kkkkkkkkkkkkkkkk...", "..kyyyyyyyyyyyyyyyyk..", ".kylwlllllyylllllllyk.", "kybbbbbbbbyybbbbbbbbyk",
	"kybbbbbbbbyybbbbbbbbyk", "kynnnnnnnnoonnnnnnnnyk", "kkkkkkkkkkkkkkkkkkkkkk", "kyyyyyyyyyyyyyyyyyyyyk",
	"kybbbbbbbbyybbbbbbbbyk", "kybbbbbbbbyybbbbbbbbyk", "kybbbbbbbbyybbbbbbbbyk", "kynbbbbbbbyybbbbbbbnyk",
	"kynnnnnnnnoonnnnnnnnyk", "kyyyyyyyyyyyyyyyyyyyyk", "kssssssssssssssssssssk", "kkkkkkkkkkkkkkkkkkkkkk"]
const LOCK_ROWS := [
	"..kkkk..", ".kggggk.", ".kgkkgk.", ".kgkkgk.", "kkkkkkkk", "kwyyyyok", "kyykkyok", "kyyokyok", "kooooook",
	"kkkkkkkk"]
const CRACK1_ROWS := [
	"................", "................", "......c.........", ".......c........", "................",
	"................", "...........c....", "..........c.c...", "................", "................",
	"................", "................", "................"]
const CRACK2_ROWS := [
	"................", "............c...", "...........c....", "..c.............", "...c............",
	"................", "................", "................", "...c............", "....cc..........",
	"................", "................", "................"]

const SMALL_PAL := {"k": Color("2a1a10"), "l": Color("d09a58"), "w": Color("f4d49a"), "b": Color("a8703a"),
	"n": Color("74482a"), "s": Color("4a2c16"), "y": Color("ffcb3d"), "o": Color("c08a10")}
const BIG_PAL := {"k": Color("1e0f0a"), "l": Color("b85a3c"), "w": Color("e08a64"), "b": Color("8e3b2a"),
	"n": Color("5e2318"), "s": Color("3a140e"), "y": Color("ffcb3d"), "o": Color("c08a10")}
const LOCK_PAL := {"k": Color("1b1528"), "g": Color("c9c9e0"), "w": Color("fff4b0"), "y": Color("ffd23f"), "o": Color("c08a10")}
const CRACK_PAL := {"c": Color(0.12, 0.06, 0.03, 0.9)}

enum { SMALL_BODY, SMALL_LID, SMALL_FULL, BIG_BODY, BIG_LID, BIG_FULL, LOCK, CRACK1, CRACK2 }

static var _tex: Array[Texture2D] = []
static var _white: Array[Texture2D] = []


## Textura `id` (SMALL_FULL, LOCK...); `white` = a silhueta branca para o clarão.
static func tex(id: int, white := false) -> Texture2D:
	if _tex.is_empty():
		_build()
	return _white[id] if white else _tex[id]


## Tamanho em px de mundo.
static func size_of(id: int) -> Vector2:
	var t := tex(id)
	return Vector2(float(t.get_width()), float(t.get_height())) * PX


static func _build() -> void:
	var small := rows_image(SMALL_ROWS, SMALL_PAL)
	var big := rows_image(BIG_ROWS, BIG_PAL)
	var images: Array[Image] = [
		small.get_region(Rect2i(0, SMALL_SEAM + 1, small.get_width(), small.get_height() - SMALL_SEAM - 1)),
		small.get_region(Rect2i(0, 0, small.get_width(), SMALL_SEAM + 1)),
		small,
		big.get_region(Rect2i(0, BIG_SEAM + 1, big.get_width(), big.get_height() - BIG_SEAM - 1)),
		big.get_region(Rect2i(0, 0, big.get_width(), BIG_SEAM + 1)),
		big,
		rows_image(LOCK_ROWS, LOCK_PAL),
		rows_image(CRACK1_ROWS, CRACK_PAL),
		rows_image(CRACK2_ROWS, CRACK_PAL),
	]
	for img in images:
		_tex.append(ImageTexture.create_from_image(img))
		var w := img.duplicate() as Image
		for y in w.get_height():
			for x in w.get_width():
				if w.get_pixel(x, y).a > 0.0:
					w.set_pixel(x, y, Color.WHITE)
		_white.append(ImageTexture.create_from_image(w))


## Imagem de pixel art a partir de linhas de caracteres e da paleta (caractere → cor); o resto fica transparente.
## Também usada pela arte dos altares, fontes e armadilhas (special_art.gd).
static func rows_image(rows: Array, pal: Dictionary) -> Image:
	var h := rows.size()
	var wid := (rows[0] as String).length()
	var img := Image.create(wid, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row := rows[y] as String
		for x in row.length():
			var ch := row[x]
			if pal.has(ch):
				img.set_pixel(x, y, pal[ch])
	return img
