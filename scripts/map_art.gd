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
