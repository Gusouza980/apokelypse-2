extends RefCounted

## Ícones de pixel 12×12 dos itens da run, no mesmo traço do jogo antigo.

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
