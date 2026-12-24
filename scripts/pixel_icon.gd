extends RefCounted

## Ícones de pixel 12×12 dos itens da run, no mesmo traço do jogo antigo.

const KEY_TEETH_PAL := {"k": Color("2a1410"), "p": Color("d8697a"), "P": Color("f29aa4"), "d": Color("a03e52"), "S": Color("3a0f1c"), "y": Color("ffc928"),
	"h": Color("fff0a0"), "w": Color("fffbe4"), "o": Color("c0801a"), "s": Color("8a5410")}
const KEY_CARD_PAL := {"k": Color("1b1528"), "w": Color("f4f1e4"), "s": Color("b9b4c4"), "S": Color("8d88a0"), "b": Color("3f7fd0"), "d": Color("27549a"),
	"y": Color("ffc928"), "o": Color("d9801c"), "c": Color("9fc4de"), "H": Color("e9b48c"), "a": Color("3a3a4a"), "l": Color("5fe08a"),
	"r": Color("e2404e"), "R": Color("93222f")}
const KEY_CHART_PAL := {"k": Color("1f1a2b"), "w": Color("f6ecca"), "s": Color("d5c08c"), "S": Color("a98a58"), "h": Color("fffbe6"), "o": Color("8a6a3e"),
	"b": Color("3a86b8"), "B": Color("1f5b8a"), "t": Color("9fd0d6"), "T": Color("6aa9b8"), "g": Color("5f8f6a"), "G": Color("3d6650"), "r": Color("d8434a")}

const KEY_WAX_PAL := {"k": Color("3a1c0c"), "h": Color("fff0a8"), "y": Color("ffc93a"), "o": Color("e0921e"), "s": Color("a85c14")}
const KEY_MOON_PAL := {"k": Color("1b1830"), "h": Color("ffffff"), "w": Color("c9cbe0"), "s": Color("9294b8"), "S": Color("65678f"), "y": Color("fff2b0"),
	"p": Color("f0a6d0"), "P": Color("fff0fa")}
const KEY_BONE_PAL := {"k": Color("241c22"), "h": Color("fffdf0"), "w": Color("ece0c0"), "s": Color("b8a47e"), "v": Color("8a5ac0"), "V": Color("c39aec")}
const KEY_STORM_PAL := {"k": Color("221608"), "h": Color("fff8b0"), "y": Color("ffd428"), "o": Color("d88a14"), "s": Color("4a3420"), "w": Color("f4ead0")}
const KEY_FROST_PAL := {"k": Color("0c1c3c"), "h": Color("f0fdff"), "b": Color("8ed8f8"), "m": Color("4a9ae0"), "d": Color("2a5cae"), "w": Color("ffffff")}
const KEY_FLAME_PAL := {"k": Color("2e0c08"), "h": Color("fff4a0"), "y": Color("ffc22c"), "o": Color("ff7a1c"), "r": Color("d83418"), "w": Color("fff0d8")}

static var _cache: Dictionary = {}


static func texture(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var spec: Dictionary = _spec(id)
	var rows: PackedStringArray = spec["rows"]
	var pal: Dictionary = spec["pal"]
	var h := rows.size()
	var w := 0
	for row in rows:
		w = maxi(w, row.length())
	var image := Image.create(w, h, false, Image.FORMAT_RGBA8)
	image.fill(Color(0, 0, 0, 0))
	for y in h:
		var row := rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == "." or ch == " " or not pal.has(ch):
				continue
			image.set_pixel(x, y, pal[ch])
	var tex := ImageTexture.create_from_image(image)
	_cache[id] = tex
	return tex


static func has(id: String) -> bool:
	return id == "crystal" or _spec(id) != _spec("crystal")


static func _spec(id: String) -> Dictionary:
	var k := Color("1b1528")
	var book := {
		"heal": {"pal": {"k": k, "r": Color("ff7a9e"), "s": Color("c23a6b"), "w": Color("ffd3e0"), "g": Color("5fe08a"), "d": Color("2f9a52")}, "rows": PackedStringArray([
			"............", ".....kkk....", "....kgggk...", "..kkkgdkkk..", ".krrrkkrrrk.", "krwwrrrrrrsk",
			"krwrrrrrrrsk", "krrrrrrrrrsk", "krrrrrrrrssk", ".krrrrrrssk.", "..kkssssskk.", "....kkkkk..."])},
		"magnet": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("e8e8f0")}, "rows": PackedStringArray([
			"............", "..kkkkkkkk..", ".krrrrrrrrk.", "krrsskkssrrk", "krrk....krrk", "krrk....krrk",
			"krrk....krrk", "kwwk....kwwk", "kwwk....kwwk", "kkkk....kkkk", "............", "............"])},
		"bomb": {"pal": {"k": k, "b": Color("3a3a4a"), "w": Color("8a8aa0"), "f": Color("ffd23f"), "r": Color("ff7b3d")}, "rows": PackedStringArray([
			"........r...", ".......rfr..", "......kfr...", ".....kfk....", "...kkkkkk...", "..kbbbbbbk..",
			".kbwwbbbbbk.", ".kbwbbbbbbk.", ".kbbbbbbbbk.", ".kbbbbbbbbk.", "..kbbbbbbk..", "...kkkkkk..."])},
		# Itens-chave (KeyItems): "key_<id>" é o ícone 12 × 12 das telas; "key_<id>_floor", se houver, é a peça como caiu no
		# chão da run (pickups.gd, _draw_key). O Cartão da Usina é um crachá: faixa azul com o furo, foto, raio e o cordão.
		"key_plant_card": {"pal": KEY_CARD_PAL, "rows": PackedStringArray([
			"....rrrr....", "....r..R....", ".kkkkkkkkkk.", ".kbbbkkbbdk.", ".kbbbbbbbdk.", ".kwwwwwyysk.",
			".kcccwyyosk.", ".kcHcwyyyyk.", ".kcHcwwyyok.", ".kaaawyyosk.", ".kwwwwyossk.", ".kkkkkkkkkk."])},
		"key_plant_card_floor": {"pal": KEY_CARD_PAL, "rows": PackedStringArray([
			"...rrrrr.................",
			"..rR...rr.kkkkkkkkkkkkkk.",
			".rR.....rrkbbbbbkkbbbbdk.",
			".rR......rrbbbbbbbbbbbdk.",
			"..r.....RkbbbbbbbbbbbdkS.",
			"..rR...rRkwwwwwwwwwyysk..",
			"...rrrrR.kwcccccwwyyosk..",
			"....RRR.kwwcHHcwwyyoswk..",
			"........kwccHHcwyyyyyyk..",
			"........kwccHccwwwyyosk..",
			".......kwwaaaawwwyyoswk..",
			".......kwwwwwwwwyyowwsk..",
			".......kwlwwwwwwyowwsk...",
			".......kssssssssssssSk...",
			"........kkkkkkkkkkkkk...."])},
		# Carta das Marés: pergaminho enrolado em cima e embaixo, ilhas verdes, linhas de corrente azuis e a barra encharcada.
		# A grande ("_floor") é a que sobe da água no Ginásio de Cerulean (tide_whirl.gd).
		"key_tide_chart": {"pal": KEY_CHART_PAL, "rows": PackedStringArray([
			".kkkkkkkkkk.", "khhwwwwwwsok", ".kooooooook.", ".kwbwwwggwk.", ".kbwbwgGGsk.", ".kwwwwwgwsk.",
			".kwbwwbwwsk.", ".kbwrbwbwtk.", ".kwwwwwwtTk.", ".kwtbttbTTk.", "kttttttttTBk", ".kkkkkkkkkk."])},
		"key_tide_chart_floor": {"pal": KEY_CHART_PAL, "rows": PackedStringArray([
			"..kkkkkkkkkkkkkkkkkkk..",
			".khhhhwwwwwwwwwwwwssok.",
			".kSwwwwwwwwwwwwwwwssok.",
			"..kooooooooooooooooook.",
			"..kwwwwwwwwwwwwggwwwsk.",
			"..kwbbwwbbwwwwgggGwwsk.",
			"..kbwwbbwwbwwwwgGGGwsk.",
			"..kwwwwwwwwwwwwwwGwwsk.",
			"..kwwggwwwbbwwbbwwbwtk.",
			"..kwgGGwwbwwbbwwbbwttk.",
			"..kwwGwwwwwwwwwrwrwtTk.",
			"..kwtwwbbwwbbwwwrwttTk.",
			"..kttwbttbbttbwrtrtTTk.",
			"..kttttttttttttttttTTk.",
			".kttttttttttttttttTTBk.",
			".kTTTTTTTTTTTTTTTTTBBk.",
			"..kkkkkkkkkkkkkkkkkkk.."])},
		# Dentes de Ouro: dentadura aberta, gengiva rosada e dentes de ouro com o brilho em cima à esquerda.
		"key_gold_teeth": {"pal": KEY_TEETH_PAL, "rows": PackedStringArray([
			"..kkkkkkkk..", ".kpPpppppdk.", "kpPppppppddk", "kphyyhyyhydk", "kwyokyokyosk", "kyyokyokyosk",
			".kkkkkkkkkk.", "kyyokyokyosk", "khyokyokyosk", "kpyyyyyyyydk", ".kppppppddk.", "..kkkkkkkk.."])},
		"key_gold_teeth_floor": {"pal": KEY_TEETH_PAL, "rows": PackedStringArray([
			"......kkkkkkkkkkk......",
			"....kkpPPPpppppddkk....",
			"...kpPPpppppppppdddk...",
			"..kpPpphyyphyyphydddk..",
			"..kpphykhyykhyykhyodk..",
			"..kpwyokwyyokyyokyosk..",
			"..kpyyokyyyokyyokyosk..",
			"...kkkkkkkkkkkkkkkkk...",
			"..kddkkSSSSSSSSSSkkdk..",
			"..kpwyokhyyokhyokyosk..",
			"..kpyyokyyyokyyokyodk..",
			"...kpyyyoyyyoyyyoyddk..",
			"....kpppppppppppdddk...",
			".....kkdddddddddkkk....",
			".......kkkkkkkkk......."])},
		# Os três selos da Estrada Vitória. Colmeia: cera dourada com o favo prensado e o pingo que escorreu. Dança da Lua: disco de
		# pedra lunar com a crescente e o furo. Marowak: osso polido atado com fita, com a marca do crânio.
		"key_seal_hive": {"pal": KEY_WAX_PAL, "rows": PackedStringArray([
			"....kkkk....", "..kkhhyykk..", ".khhykkyyok.", ".khykhhkyok.", "khykkoykkyok", "kykhhkkhhkok",
			"kykyokkyoksk", "kyykkhhkkosk", ".kyykyokosk.", ".koyykkossk.", "..kkosyokk..", "....kkyk...."])},
		"key_seal_moon": {"pal": KEY_MOON_PAL, "rows": PackedStringArray([
			"....kkkk....", "..kkhwwskk..", ".khwwkkwssk.", ".kwyyywwwsk.", "khyywwwwwssk", "kwyywwwpwsSk",
			"kwyywwpPpsSk", "kwyyywwpwsSk", ".kwyyyywysk.", ".kswyyyysSk.", "..kkssSSkk..", "....kkkk...."])},
		"key_seal_ghost": {"pal": KEY_BONE_PAL, "rows": PackedStringArray([
			"........kk..", ".......khwk.", ".......kwwkk", "......kwwwwk", ".....kvwwskk", "....kvVvsk..",
			"...khvVvk...", ".kkhwwvk....", "khwwwskv....", "kwwwsk.kv...", ".kkwsk..k...", "...kk......."])},
		# As três penas das aves, com o cálamo embaixo à esquerda. Tempestade: farpas em degrau, como um raio partido. Geada: pluma
		# longa que dobra na ponta, com a raque branca. Chama: a ponta se abre em duas labaredas.
		"key_feather_storm": {"pal": KEY_STORM_PAL, "rows": PackedStringArray([
			"........kkkk", ".....kkkhyyk", "....khhkyyk.", "..kkkhyyyok.", ".khhkyyykkk.", ".kyyyykyyyok",
			"..kyykyyyok.", ".kkykyyokk..", "kyykyyosk...", ".kkwkook....", ".kwkkkk.....", "kwk........."])},
		"key_feather_frost": {"pal": KEY_FROST_PAL, "rows": PackedStringArray([
			"...kkkkkkk..", "..khhbbbbbk.", ".khbbwwwwbbk", ".kbbwmmkkwmk", "khbwmkk.kmdk", "kbbwmdk.kkk.",
			".kkwbmmk....", "khbwbmdk....", ".kbbwmkk....", "..kkwmdk....", "....kwkk....", ".....kwk...."])},
		"key_feather_flame": {"pal": KEY_FLAME_PAL, "rows": PackedStringArray([
			"........k...", ".......kyk..", "...k..kyyk..", "..kok.kyhyk.", "..koykyyhyk.", "..koyyyhhyok",
			"..kroyhhyork", "...kohhyyork", "...krhyoork.", "...kwoorrk..", "..kwkkkkk...", ".kwk........"])},
		# Flâmula azul da Liga que paira sobre o jogador na Estrada Vitória (BodyHalo).
		"league_flag": {"pal": {"k": Color("0d1022"), "w": Color("fff8e0"), "b": Color("3f6fe0"), "B": Color("274a9e"), "y": Color("ffd84a")}, "rows": PackedStringArray([
			"kkkkkkkkkkkkkkk", "kwwwwwwwwwwwwwk", "kwbbbbyyybbbBwk", "kwbbbyywyybbBwk", "kwwbbbyyybbBwwk", ".kwwbbbybbBwwk.", "..kwwbbbbBwwk..", "...kwwbbBwwk...",
			"....kwwBwwk....", ".....kwwwk.....", "......kwk......", ".......k......."])},
		# Seta de "olhe aqui" que paira sobre o item-chave no chão.
		"key_mark": {"pal": {"k": k, "h": Color("fff6c4"), "y": Color("ffd23f"), "o": Color("c08a10")}, "rows": PackedStringArray([
			"...kkkkkkk...", "...khyyyok...", "...khyyyok...", "...khyyyok...", "kkkkhyyyokkkk", "khhhhyyyyyook",
			".khhyyyyyook.", "..khyyyyook..", "...khyyook...", "....khyok....", ".....kyk.....", "......k......"])},
		"ticket": {"pal": {"k": k, "y": Color("ffd23f"), "d": Color("c08a10"), "w": Color("fff3b0"), "r": Color("ff5f6d")}, "rows": PackedStringArray([
			"............", "............", "kkkkkkkkkkkk", "kwyyydyyyyyk", "kyyyyyyrryyk", ".kyyydyrryk.",
			".kyyyyyrryk.", "kyyyydyyyyyk", "kddddddddddk", "kkkkkkkkkkkk", "............", "............"])},
		"ticket10": {"pal": {"k": k, "p": Color("c47bff"), "q": Color("8a3fd0"), "w": Color("f0d8ff"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"............", "............", "kkkkkkkkkkkk", "kwpppqppyypk", "kppppqpyyypk", ".kpppqpyyyk.",
			".kpppqppyyk.", "kppppqpppppk", "kqqqqqqqqqqk", "kkkkkkkkkkkk", "............", "............"])},
		# Fichas de chefe (plano 2026-12-08-cartas-de-nivel, C4): moeda verde com as setas da troca e moeda vermelha com o
		# sinal de proibido do veto; luz em cima à esquerda e sombra embaixo à direita, como as outras moedas.
		"rrTok": {"pal": {"k": k, "g": Color("5fe08a"), "s": Color("2f9a52"), "h": Color("a8f5c0"), "w": Color("ffffff")}, "rows": PackedStringArray([
			"....kkkk....", "..kkhgggkk..", ".khhggggggk.", ".khggggwggk.", "khgwwwwwwgsk", "kggggggwgssk",
			"kgggwgggsssk", "kggwwwwwwssk", ".kggwgssssk.", ".kgggsssssk.", "..kksssskk..", "....kkkk...."])},
		"banTok": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "h": Color("ffa8b0"), "w": Color("ffffff")}, "rows": PackedStringArray([
			"....kkkk....", "..kkhrrrkk..", ".khhwwwwrrk.", ".khwrrrrwrk.", "khwrwrrrrwsk", "krwrrwrrrwsk",
			"krwrrrwrswsk", "krwrrrrwswsk", ".krwrrsswsk.", ".krrwwwwssk.", "..kksssskk..", "....kkkk...."])},
		"crystal": {"pal": {"k": k, "c": Color("7fe0ff"), "w": Color("f4fbff"), "d": Color("2a8fd0")}, "rows": PackedStringArray([
			".....kk.....", "....kwck....", "...kwccck...", "..kwccccck..", ".kwcccccck..", "kwcccwcccck.",
			".kdccccccdk.", "..kdccccdk..", "...kdccdk...", "....kddk....", ".....kk.....", "............"])},
	}
	return book.get(id, book["crystal"])
