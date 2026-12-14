class_name TcgArt
extends RefCounted

## Pixel art procedural do Álbum TCG e do Baú de Vitória (plano 2026-12-09-album-tcg).
## Todas as texturas geradas por código usam ChestArt.rows_image e ficam em cache estático;
## as imagens das cartas são carregadas sob demanda (LRU) para nunca inflar a RAM na abertura.

const MAX_CARD_CACHE := 96
const CHEST_SEAM := 8

const CARD_BACK_ROWS := [
	".kkkkkkkkkkkkkkkkkkkkkk.",
	"kwyyyyyyyyyyyyyyyyyyyyok",
	"kyddddddddddddddddddddyk",
	"kydbbbbbbbbbbbbbbbbbbdyk",
	"kydboyyyyyyyyyyyyyyobdyk",
	"kydbyllbbbccccbbbllybdyk",
	"kydbylccbbbbbbbbcclybdyk",
	"kydbybbllbbbbbbllbbybdyk",
	"kydbybbbccbbbbccbbbybdyk",
	"kydbybbbbllbbllbbbbybdyk",
	"kydbybbbccccccccbbbybdyk",
	"kydbybccckkkkkkcccbybdyk",
	"kydbybcckpprrrrkccbybdyk",
	"kydbybckpprrrrrrkcbybdyk",
	"kydbybckrrrrrrrrkcbybdyk",
	"kydbybkrrrrrrrrrmkbybdyk",
	"kydbybkkkkkhhkkkkkbybdyk",
	"kydbybkkkkksskkkkkbybdyk",
	"kydbybkssssssssggkbybdyk",
	"kydbybckssssssggkcbybdyk",
	"kydbybcksssssgggkcbybdyk",
	"kydbybcckssggggkccbybdyk",
	"kydbybccckkkkkkcccbybdyk",
	"kydbybbbccccccccbbbybdyk",
	"kydbybbbbllbbllbbbbybdyk",
	"kydbybbbccbbbbccbbbybdyk",
	"kydbybbllbbbbbbllbbybdyk",
	"kydbylccbbbbbbbbcclybdyk",
	"kydbyllbbbccccbbbllybdyk",
	"kydboyyyyyyyyyyyyyyobdyk",
	"kydbbbbbbbbbbbbbbbbbbdyk",
	"kyddddddddddddddddddddyk",
	"koyyyyyyyyyyyyyyyyyyyyok",
	".kkkkkkkkkkkkkkkkkkkkkk.",
]
const CARD_BACK_PAL := {
	"k": Color("0c1328"),
	"d": Color("14265c"),
	"b": Color("1f3f94"),
	"l": Color("3869cf"),
	"c": Color("5b94f0"),
	"y": Color("ffd23f"),
	"o": Color("c08a10"),
	"w": Color("fff4b0"),
	"r": Color("e63b3b"),
	"p": Color("ff8073"),
	"m": Color("a81e28"),
	"s": Color("dce6f7"),
	"g": Color("8d9fc2"),
	"h": Color("ffffff"),
}

const EMPTY_SLOT_ROWS := [
	".....kkkkkk.....",
	"...kkmmmmmmkk...",
	"..kmmddddddmmk..",
	".kmddddddddddmk.",
	".kddddddddddddk.",
	"kddddddddddddddk",
	"kdddddkkkkdddddk",
	"kkkkkkkhhkkkkkkk",
	"kkkkkkkhhkkkkkkk",
	"kbbbbbkkkkbbbbbk",
	"kbbbbbbbbbbbbbbk",
	".kbbbbbbbbbbbbk.",
	".kbbbbbbbbbbbbk.",
	"..kbbbbbbbbbbk..",
	"...kkbbbbbbkk...",
	".....kkkkkk.....",
]
const EMPTY_SLOT_PAL := {
	"k": Color("1c1410"),
	"d": Color("382b22"),
	"m": Color("4a3a2d"),
	"b": Color("2d221b"),
	"h": Color("5e4b3a"),
}

const RARITY_SPECS := {
	"common": {
		"rows": [
			"...kkkk...",
			"..kllllk..",
			".klwwllbk.",
			"klwlllbbbk",
			"kllllbbbbk",
			"klllbbbssk",
			"kllbbbsssk",
			".kbbssssk.",
			"..kssssk..",
			"...kkkk...",
		],
		"pal": {"k": Color("1a1d24"), "b": Color("969ba8"), "l": Color("d2d6e2"), "w": Color("f2f5ff"), "s": Color("6c717e")},
	},
	"uncommon": {
		"rows": [
			"....kk....",
			"...kllk...",
			"..klwwlk..",
			".klwllbbk.",
			"klwlllbbbk",
			"kllllbbssk",
			".kllbbssk.",
			"..klbssk..",
			"...kssk...",
			"....kk....",
		],
		"pal": {"k": Color("122618"), "b": Color("59b866"), "l": Color("8ee899"), "w": Color("dcffe0"), "s": Color("368042")},
	},
	"rare": {
		"rows": [
			"....kk....",
			"...kwwk...",
			"...kllk...",
			"kkkkllkkkk",
			"klwllllbbk",
			".klbbsssk.",
			"..kbbssk..",
			".kbskksbk.",
			"klk....ksk",
			"kk......kk",
		],
		"pal": {"k": Color("102036"), "b": Color("4aa3f5"), "l": Color("8fd1ff"), "w": Color("e8f7ff"), "s": Color("286db8")},
	},
	"holo": {
		"rows": [
			".......y..",
			"..kk..ywy.",
			".kwwk..y..",
			"kkkllkkk..",
			"klwlllbk..",
			".klbbssk..",
			".kbsksbk.w",
			"klk..ksk..",
			"kk....kk..",
			"..........",
		],
		"pal": {"k": Color("241236"), "b": Color("b868f5"), "l": Color("e0a8ff"), "w": Color("fff4ff"), "s": Color("7e36b8"), "y": Color("ffd23f")},
	},
	"ultra": {
		"rows": [
			"....yy....",
			".c.kwwk.c.",
			"..kllllk..",
			".kkwllwkk.",
			"ykwllllwky",
			"cklbbbbbkc",
			".kkbllbkk.",
			"..kbbbbk..",
			".c.kssk.c.",
			"....yy....",
		],
		"pal": {"k": Color("331026"), "b": Color("ff5aa8"), "l": Color("ffa6d4"), "w": Color("ffffff"), "s": Color("b8266d"), "c": Color("5ce1ff"), "y": Color("ffd23f")},
	},
	"secret": {
		"rows": [
			"....kk....",
			".k..ww..k.",
			"kwkkyykkwk",
			"kykyyyykok",
			"kyyyryyyok",
			"kycyrrycyk",
			"kyyyyyyyok",
			"kwwwwwwwwk",
			"kooooooook",
			".kkkkkkkk.",
		],
		"pal": {"k": Color("2a1b06"), "y": Color("ffd23f"), "w": Color("fff6b3"), "o": Color("c78610"), "r": Color("ff4f5e"), "c": Color("5ce1ff")},
	},
}

const BINDER_RING_ROWS := [
	".....kkkkkkkkkk...",
	".kkkllllllllllllk.",
	"krrkwwwwllllllssdk",
	"krbkkkkkkkkkkkssdk",
	"krbk..........ksdk",
	"krbk..........ksdk",
	"krbk..........ksdk",
	"krbk..........ksdk",
	"krbkkkkkkkkkkkssdk",
	"krrkssssssssdddddk",
	".kkkddddddddddddk.",
	".....kkkkkkkkkk...",
]
const BINDER_RING_PAL := {
	"k": Color("181c24"),
	"d": Color("586278"),
	"s": Color("98a4bc"),
	"l": Color("d6e0f0"),
	"w": Color("ffffff"),
	"b": Color("2d2016"),
	"r": Color("7a5c38"),
}

const VICTORY_CHEST_ROWS := [
	"...kkkkkkkkkkkkkkkkkk...",
	"..kyyyyyyyyyyyyyyyyyyk..",
	".kywllllyyppppyylllloyk.",
	"kyllbbbbbyyrryybbbbbllok",
	"kybbbbbbbyyrryybbbbbbbok",
	"kydddddddkwyywkdddddddyk",
	"kyyyyyyyykwwwwkyyyyyyyyk",
	"kkkkkkkkkkyyyykkkkkkkkkk",
	"kyyyyyyyykoyyokyyyyyyyyk",
	"kybbbbbbbkkookkbbbbbbbyk",
	"kybbbbbbbyyrryybbbbbbbyk",
	"kybbbbbbbyyrryybbbbbbbyk",
	"kyddbbbbbyyrryybbbbbddyk",
	"kydddddddyyrryydddddddyk",
	"kyyyyyyyyyyooyyyyyyyyyyk",
	"kyooooooooooooooooooooyk",
	"kssssssssssssssssssssssk",
	".kkkkkkkkkkkkkkkkkkkkkk.",
]
const VICTORY_CHEST_PAL := {
	"k": Color("141024"),
	"b": Color("254799"),
	"l": Color("4372d9"),
	"d": Color("172c66"),
	"r": Color("c22d44"),
	"p": Color("eb596e"),
	"y": Color("ffd23f"),
	"w": Color("fff6b0"),
	"o": Color("c08a10"),
	"s": Color("0c132e"),
}

const COIN_PILE_ROWS := [
	"......kkkkkk......",
	".....kwwwwyyk.....",
	"....kwyyyyooyk....",
	"....kddddddddk....",
	"..kkkkyyyyyyykkkk.",
	".kwwwykddddddyyyyk",
	"kwyyyyokyyyyywyyok",
	"kddddddkddddddoook",
	"kyyyyyykdddddddddk",
	"kddddddkyywwwyyook",
	"kyyyyyykyywwwyyyk.",
	"kddddddkwyyyyyyok.",
	"kyyyyyykddddddddk.",
	".kdddddkkyyyyyyok.",
	"..kkkkk.kddddddk..",
	".........kkkkkk...",
]
const COIN_PILE_PAL := {
	"k": Color("2a1a10"),
	"y": Color("ffd23f"),
	"w": Color("fff6b3"),
	"o": Color("c98810"),
	"d": Color("8f5708"),
}

const BINDER_CORNER_ROWS := [
	"kkkkkkkkkk",
	"kwwwwwwwok",
	"kwkyyyyyok",
	"kwyyydkkkk",
	"kwydkk....",
	"kyydk.....",
	"kyydk.....",
	"kyydk.....",
	"koook.....",
	"kkkkk.....",
]
const BINDER_CORNER_PAL := {
	"k": Color("241807"),
	"w": Color("fff6b3"),
	"y": Color("ffd23f"),
	"o": Color("c78610"),
	"d": Color("805008"),
}

const BINDER_CLASP_ROWS := [
	"..kkkkkkkkkkkkkkkk",
	".klllllllllllllllk",
	"kllbbbbbbbbbbbbbbk",
	"kbbtbbtbbtbbtbbtbk",
	"kbbbbbbbbbbbbbbbbk",
	"kbbbbbbbbbbbbbbbbk",
	"kbkkkkkkkkkkkkbbbk",
	"kbkwwwwwwwwwokbbbk",
	"kbkwyyyyyyyyokbbbk",
	"kbkwyyyyyyyyokbbbk",
	"kbkwyykkkkyyokbbbk",
	"kbkwykwwwwkyokbbbk",
	"kbkwykwyywkyokbbbk",
	"kbkwykyyyykyokbbbk",
	"kbkwykyyyokyokbbbk",
	"kbkwykooookyokbbbk",
	"kbkwyykkkkyyokbbbk",
	"kbkwyyyyyyyyokbbbk",
	"kbkwyyyyyyyyokbbbk",
	"kbkddddddddookbbbk",
	"kbkkkkkkkkkkkkbbbk",
	"kbbbbbbbbbbbbbbbbk",
	"kbbbbbbbbbbbbbbbbk",
	"kbbtbbtbbtbbtbbtbk",
	"kddbbbbbbbbbbbbddk",
	"kssssssssssssssssk",
	".ksssssssssssssssk",
	"..kkkkkkkkkkkkkkkk",
]
const BINDER_CLASP_PAL := {
	"k": Color("140d09"),
	"l": Color("6b4728"),
	"b": Color("4d311b"),
	"s": Color("2e1c0e"),
	"t": Color("9c7848"),
	"y": Color("ffd23f"),
	"w": Color("fff6b3"),
	"o": Color("c78610"),
	"d": Color("784b08"),
}

const COMPLETE_CROWN_ROWS := [
	"......kk......",
	".kk..kwwk..kk.",
	"kwwk.kyyk.kwwk",
	"kyykkyyyykkyyk",
	"kyyykyrrykyyyk",
	"kycyyrrrryycyk",
	"kyyyyyrryyyyok",
	"kyyyyyyyyyyyok",
	"kwwwwwwwwwwwwk",
	"kooooooooooook",
	"kddddddddddddk",
	".kkkkkkkkkkkk.",
]
const COMPLETE_CROWN_PAL := {
	"k": Color("2a1b06"),
	"y": Color("ffd23f"),
	"w": Color("fff6b3"),
	"o": Color("c78610"),
	"d": Color("805008"),
	"r": Color("ff4f5e"),
	"c": Color("5ce1ff"),
}

static var _card_back_tex: Texture2D
static var _empty_slot_tex: Texture2D
static var _binder_ring_tex: Texture2D
static var _binder_corner_tex: ImageTexture
static var _binder_clasp_tex: ImageTexture
static var _complete_crown_tex: ImageTexture
static var _chest_closed_tex: Texture2D
static var _chest_lid_tex: Texture2D
static var _chest_body_tex: Texture2D
static var _coin_pile_tex: Texture2D
static var _rarity_tex: Dictionary = {}
static var _card_tex_cache: Dictionary = {}
static var _card_tex_order: Array[String] = []


## Verso pixel art (24x34) das cartas TCG antes do flip ou em slots vazios.
static func card_back() -> Texture2D:
	if _card_back_tex == null:
		_card_back_tex = ImageTexture.create_from_image(ChestArt.rows_image(CARD_BACK_ROWS, CARD_BACK_PAL))
	return _card_back_tex


## Silhueta Pokébola fosca (16x16) para bolsos vazios do álbum.
static func empty_slot_icon() -> Texture2D:
	if _empty_slot_tex == null:
		_empty_slot_tex = ImageTexture.create_from_image(ChestArt.rows_image(EMPTY_SLOT_ROWS, EMPTY_SLOT_PAL))
	return _empty_slot_tex


## Ícone 10x10 por tier de raridade (common, uncommon, rare, holo, ultra, secret).
static func rarity_icon(tier: String) -> Texture2D:
	var key := tier if RARITY_SPECS.has(tier) else "common"
	if not _rarity_tex.has(key):
		var spec: Dictionary = RARITY_SPECS[key] as Dictionary
		var img := ChestArt.rows_image(spec["rows"] as Array, spec["pal"] as Dictionary)
		_rarity_tex[key] = ImageTexture.create_from_image(img)
	return _rarity_tex[key] as Texture2D


## Argola metálica em D (18x12) da lombada do fichário.
static func binder_ring() -> Texture2D:
	if _binder_ring_tex == null:
		_binder_ring_tex = ImageTexture.create_from_image(ChestArt.rows_image(BINDER_RING_ROWS, BINDER_RING_PAL))
	return _binder_ring_tex


## Cantoneira metálica em latão/ouro (10x10) para os 4 cantos da capa do fichário.
static func binder_corner() -> ImageTexture:
	if _binder_corner_tex == null:
		_binder_corner_tex = ImageTexture.create_from_image(ChestArt.rows_image(BINDER_CORNER_ROWS, BINDER_CORNER_PAL))
	return _binder_corner_tex


## Fecho em tira de couro com botão metálico dourado (18x28) da borda direita do fichário.
static func binder_clasp() -> ImageTexture:
	if _binder_clasp_tex == null:
		_binder_clasp_tex = ImageTexture.create_from_image(ChestArt.rows_image(BINDER_CLASP_ROWS, BINDER_CLASP_PAL))
	return _binder_clasp_tex


## Coroa dourada de conclusão (14x12) exibida na capa quando um set atinge 100%.
static func complete_crown() -> ImageTexture:
	if _complete_crown_tex == null:
		_complete_crown_tex = ImageTexture.create_from_image(ChestArt.rows_image(COMPLETE_CROWN_ROWS, COMPLETE_CROWN_PAL))
	return _complete_crown_tex


static func _build_chest_textures() -> void:
	if _chest_closed_tex != null:
		return
	var full := ChestArt.rows_image(VICTORY_CHEST_ROWS, VICTORY_CHEST_PAL)
	var lid := full.get_region(Rect2i(0, 0, full.get_width(), CHEST_SEAM))
	var body := full.get_region(Rect2i(0, CHEST_SEAM, full.get_width(), full.get_height() - CHEST_SEAM))
	_chest_closed_tex = ImageTexture.create_from_image(full)
	_chest_lid_tex = ImageTexture.create_from_image(lid)
	_chest_body_tex = ImageTexture.create_from_image(body)


## Baú de Vitória fechado (24x18).
static func victory_chest_closed() -> Texture2D:
	_build_chest_textures()
	return _chest_closed_tex


## Tampa do Baú de Vitória (24x8), recortada da mesma arte para voar ao abrir.
static func victory_chest_lid() -> Texture2D:
	_build_chest_textures()
	return _chest_lid_tex


## Corpo do Baú de Vitória (24x10).
static func victory_chest_body() -> Texture2D:
	_build_chest_textures()
	return _chest_body_tex


## Pilha de moedas douradas (18x16) para prêmios em dinheiro do baú.
static func coin_pile() -> Texture2D:
	if _coin_pile_tex == null:
		_coin_pile_tex = ImageTexture.create_from_image(ChestArt.rows_image(COIN_PILE_ROWS, COIN_PILE_PAL))
	return _coin_pile_tex


## Carrega textura de carta ou símbolo sob demanda (LRU), funcionando mesmo sem arquivo .import.
static func load_card_texture(res_path: String) -> Texture2D:
	if res_path == "":
		return null
	if _card_tex_cache.has(res_path):
		var idx := _card_tex_order.find(res_path)
		if idx >= 0:
			_card_tex_order.remove_at(idx)
		_card_tex_order.append(res_path)
		return _card_tex_cache[res_path] as Texture2D

	var tex: Texture2D = null
	# As cartas ficam em WebP no PCK. Ler via res:// também funciona no editor.
	if res_path.ends_with(".webp"):
		var img := Image.new()
		if img.load_webp_from_buffer(FileAccess.get_file_as_bytes(res_path)) == OK:
			tex = ImageTexture.create_from_image(img)
	if tex == null and ResourceLoader.exists(res_path):
		var loaded: Variant = ResourceLoader.load(res_path)
		if loaded is Texture2D:
			tex = loaded as Texture2D

	if tex == null:
		return null

	_card_tex_cache[res_path] = tex
	_card_tex_order.append(res_path)
	while _card_tex_order.size() > MAX_CARD_CACHE:
		var evict := _card_tex_order[0]
		_card_tex_order.remove_at(0)
		_card_tex_cache.erase(evict)
	return tex
