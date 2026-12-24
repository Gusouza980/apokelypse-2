class_name UiIcons
extends RefCounted

## Ícones em pixel art do HUD (plano hud-subida-de-nivel, T1): atributos (12 × 12) e emblemas de golpe
## (16 × 16, tipo + forma). Saíram da HUD antiga para a barra de golpes e a tela de subida de nível
## usarem o mesmo desenho. Feitos uma vez por nome e guardados.

const INK := Color("1b1528")
const STAT_ICON := {
	"hp": "heart", "atk": "fist", "spd": "boot", "cd": "clock", "def": "shield",
	"rgn": "sprout", "mag": "magnet", "xp": "book", "heal": "berry", "area": "area",
	"shots": "shots", "syn_orbit": "area",
	# Melhorias especiais (plano 2026-12-04-ataques-erros-e-evolucao, T2): um desenho próprio para cada uma.
	"syn_mine": "mine", "syn_dash": "dash", "syn_turret": "turret", "syn_multi": "multi", "syn_vortex": "vortex",
	"syn_meteor": "meteor", "syn_toxin": "toxin", "syn_blaze": "blaze", "syn_mind": "mind", "syn_frenzy": "frenzy",
	"syn_grit": "grit", "syn_aura": "wide_aura", "pspd": "impulse", "syn_cover": "cover",
}

## Ícone de cada melhoria permanente (data/upgrades.json e data/trainer.json), para a Tenda de Pesquisa.
const UPGRADE_ICON := {
	"hp": "heart", "atk": "fist", "spd": "boot", "cd": "clock", "def": "shield", "regen": "sprout",
	"xp": "book", "area": "area", "mreach": "reach", "crit": "crit",
	"infestn": "friends", "infestpct": "bond", "multihit": "shots",
	"coins": "coin", "ticket": "ticket", "magnet": "magnet", "tmag": "tmag", "start": "coins",
	"ally": "paw", "allycap": "ballplus", "catchspd": "ballfast", "allytier": "allyeye", "allytrait": "rosette", "legcap": "act_master", "shiny": "shiny_star",
	"moves": "slot_start", "slotsDmg": "slot_atk", "slotsBuf": "slot_buff", "slotsStat": "slot_stat",
	"cards4": "cards", "double": "pair", "reroll": "reroll", "ban": "ban", "luck": "clover",
	# Tenda do Pokémon (plano 2026-12-08-melhorias-tenda-pokemon, M3): frasco de toxina, ampulheta, rajada de três
	# projéteis e as bandeiras 1 e 2 do Golpe inicial e do Segundo golpe inicial.
	"dotdmg": "flask", "dotcd": "hourglass", "shots": "volley", "start2": "flag2",
	# Melhorias do Treinador (plano 2026-12-08-melhorias-treinador, T2): Ultra Ball com seta (Mão experiente no gacha) e
	# cabeça de águia (Olho de águia).
	"gachaball": "ball_up", "eye": "eagle",
	# Baús (plano 2026-12-08-baus-e-mapa-do-tesouro, B5): baú de madeira com cintas douradas (Caça-tesouros) e o
	# pergaminho com o X vermelho e a trilha pontilhada (Mapa do tesouro).
	"chest": "treasure_chest", "map": "treasure_map",
	# Itens ativos (plano 2026-12-08-itens, A4): a bolsa de couro (Bolsa grande) e a lupa com brilho (Faro de tesouro).
	"slots": "bag", "itemluck": "item_sniff",
	# Objetos equipáveis (plano 2026-12-08-itens, B5): a bolsinha de cinto com a gema (Bolsos de objeto).
	"heldslots": "held_pouch",
	# Megaevolução (plano 2026-12-08-megaevolucao, M4): a pulseira de prata com a pedra-chave (Megapulseira) e a
	# megapedra com a hélice e o trevo (Sorte de megapedra).
	"megabracelet": "mega_bracelet", "megaluck": "mega_luck",
}
## O mesmo id em abas diferentes: o "start" do Pokémon (Golpe inicial) não é o "start" do Treinador (Arranque).
const POKE_ICON := {"start": "flag1"}

static var _icon_cache: Dictionary = {}
static var _emblem_cache: Dictionary = {}
static var _colors: Dictionary = {}
static var _held_cache: Array[Texture2D] = []


## Cor do tipo (data/type_color.json), lida uma vez.
static func type_color(type_id: String) -> Color:
	if _colors.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/type_color.json"))
		if parsed is Dictionary:
			_colors = parsed
	return Color(str(_colors.get(type_id, "#b0a99f")))


static func stat_icon(name: String) -> Texture2D:
	if _icon_cache.has(name):
		return _icon_cache[name] as Texture2D
	var spec: Dictionary = _ui_spec(name)
	var tex := _rows_tex(spec["rows"], spec["pal"])
	_icon_cache[name] = tex
	return tex


## Ícone do objeto equipável `i` (HeldItems), 12 × 12: desenho próprio dos nomeados ("held_" + id) e, nos 18 de tipo, a
## plaquinha na cor do tipo com o símbolo dele (type_tag). Guardado por índice: a HUD pede a cada redesenho.
static func held_icon(i: int) -> Texture2D:
	HeldItems.ensure()
	if _held_cache.size() != HeldItems.ids.size():
		_held_cache.resize(HeldItems.ids.size())
	if i < 0 or i >= _held_cache.size():
		return stat_icon("heart")
	if _held_cache[i] == null:
		var ty := HeldItems.types[i]
		_held_cache[i] = type_tag(ty) if ty != "" else stat_icon("held_" + HeldItems.ids[i])
	return _held_cache[i]


## Ícone de um item-chave (KeyItems), pelo id.
static func key_icon(id: String) -> Texture2D:
	return preload("res://scripts/pixel_icon.gd").texture("key_" + id)


## Plaquinha 12 × 12 de objeto de tipo (gemas e amuletos de tipo): quadrado de cantos cortados na cor do tipo, luz em
## cima à esquerda, sombra embaixo à direita, e o símbolo 8 × 8 do tipo (o mesmo dos emblemas) em branco com sombra.
static func type_tag(type_id: String) -> Texture2D:
	var key := "tag|" + type_id
	if _icon_cache.has(key):
		return _icon_cache[key] as Texture2D
	var col := type_color(type_id)
	var dark := _shade(col, 0.55)
	var lite := _shade(col, 1.3)
	var img := Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 12:
		for x in 12:
			var corner := (x == 0 or x == 11) and (y == 0 or y == 11)
			if corner:
				continue
			var edge := x == 0 or x == 11 or y == 0 or y == 11 or ((x == 1 or x == 10) and (y == 1 or y == 10))
			var f := col
			if edge:
				f = INK
			elif x + y <= 3:
				f = lite
			elif x + y >= 17 or x == 10 or y == 10:
				f = dark
			img.set_pixel(x, y, f)
	_stamp(img, _glyph(type_id), 3, 3, _shade(col, 0.4))
	_stamp(img, _glyph(type_id), 2, 2, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[key] = tex
	return tex


## Ícone da melhoria `id` (vida, ataque, moedas...), 12 × 12; `kind` "poke" separa os ids repetidos entre as abas.
static func upgrade_icon(id: String, kind := "") -> Texture2D:
	if kind == "poke" and POKE_ICON.has(id):
		return stat_icon(str(POKE_ICON[id]))
	return stat_icon(str(UPGRADE_ICON.get(id, "heart")))


static func emblem(type_id: String, kind: String) -> Texture2D:
	var key := type_id + "|" + kind
	if _emblem_cache.has(key):
		return _emblem_cache[key] as Texture2D
	var col := type_color(type_id)
	var dark := _shade(col, 0.55)
	var lite := _shade(col, 1.3)
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 16:
		for x in 16:
			var d := Vector2(float(x) - 7.5, float(y) - 7.5).length()
			if d > 7.6:
				continue
			var f := col
			if d > 6.6:
				f = INK
			elif (float(x) - 7.5) + (float(y) - 7.5) > 6.0:
				f = dark
			elif (float(x) - 7.5) + (float(y) - 7.5) < -6.5:
				f = lite
			img.set_pixel(x, y, f)
	_stamp(img, _glyph(type_id), 5, 5, dark)
	_stamp(img, _glyph(type_id), 4, 4, Color.WHITE)
	var badge := _kind_glyph(kind)
	if not badge.is_empty():
		for y in 7:
			for x in 7:
				img.set_pixel(9 + x, 9 + y, INK if y < 7 else INK)
		for y in 5:
			for x in 5:
				img.set_pixel(10 + x, 10 + y, Color("2b3454"))
		_stamp(img, badge, 10, 10, Color("ffd23f"))
	var tex := ImageTexture.create_from_image(img)
	_emblem_cache[key] = tex
	return tex


## Insígnia de ginásio (plano kanto, K3): octógono na cor do tipo, aro dourado, facetas de luz e o glifo do tipo. 20 px.
static func badge(type_id: String) -> Texture2D:
	var key := type_id + "|badge"
	if _emblem_cache.has(key):
		return _emblem_cache[key] as Texture2D
	var col := type_color(type_id)
	var dark := _shade(col, 0.6)
	var lite := _shade(col, 1.35)
	var gold := Color("ffd23f")
	var gold_dk := Color("b8860b")
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in 20:
		for x in 20:
			var u := absf(float(x) - 9.5)
			var v := absf(float(y) - 9.5)
			var oct := maxf(maxf(u, v), (u + v) * 0.72)
			if oct > 9.6:
				continue
			var f := col
			if oct > 8.6:
				f = INK
			elif oct > 7.4:
				f = gold if (float(x) - 9.5) + (float(y) - 9.5) < 2.0 else gold_dk
			elif (float(x) - 9.5) < 0.0 and (float(y) - 9.5) < 0.0:
				f = lite
			elif (float(x) - 9.5) > 0.0 and (float(y) - 9.5) > 0.0:
				f = dark
			img.set_pixel(x, y, f)
	_stamp(img, _glyph(type_id), 7, 7, INK)
	_stamp(img, _glyph(type_id), 6, 6, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_emblem_cache[key] = tex
	return tex


## Selo de campeão da região (plano kanto, K7): medalha redonda de aro dourado com o miolo violeta (a cor da Caverna
## Cerúlea e do Mewtwo), a estrela branca no meio e as duas fitas por baixo. 20 px, como a insígnia.
static func champion_seal() -> Texture2D:
	var key := "champion|seal"
	if _emblem_cache.has(key):
		return _emblem_cache[key] as Texture2D
	var gold := Color("ffd23f")
	var gold_dk := Color("b8860b")
	var core := Color("7b4fd8")
	var core_lt := Color("b48cff")
	var ribbon := Color("2fb8d8")
	var ribbon_dk := Color("1a6f8a")
	var img := Image.create(20, 20, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	# Fitas (atrás da medalha): duas tiras que descem em V com o corte em bico.
	for y in range(11, 20):
		for side in [-1, 1]:
			var cx := 9.5 + float(side) * (2.0 + float(y - 11) * 0.45)
			for x in 20:
				var d := absf(float(x) - cx)
				if d <= 1.6 and not (y >= 18 and d < 0.8):
					img.set_pixel(x, y, INK if d > 1.0 else (ribbon if side < 0 else ribbon_dk))
	for y in 15:
		for x in 20:
			var r := Vector2(float(x) - 9.5, float(y) - 7.0).length()
			if r > 7.4:
				continue
			var f := core
			if r > 6.5:
				f = INK
			elif r > 5.0:
				f = gold if float(x) + float(y) < 17.0 else gold_dk
			elif float(x) < 9.5 and float(y) < 7.0:
				f = core_lt
			img.set_pixel(x, y, f)
	var star := PackedStringArray(["..#..", "..#..", "#####", ".###.", ".#.#."])
	_stamp(img, star, 8, 5, INK)
	_stamp(img, star, 7, 4, Color.WHITE)
	var tex := ImageTexture.create_from_image(img)
	_emblem_cache[key] = tex
	return tex


static func _stamp(img: Image, rows: PackedStringArray, ox: int, oy: int, col: Color) -> void:
	for y in rows.size():
		var row := rows[y]
		for x in row.length():
			if row[x] != "#":
				continue
			var px := ox + x
			var py := oy + y
			if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
				continue
			img.set_pixel(px, py, col)


static func _rows_tex(rows: PackedStringArray, pal: Dictionary) -> Texture2D:
	var h := rows.size()
	var w := 0
	for row in rows:
		w = maxi(w, row.length())
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		var row := rows[y]
		for x in row.length():
			var ch := row[x]
			if ch == "." or ch == " " or not pal.has(ch):
				continue
			img.set_pixel(x, y, pal[ch])
	return ImageTexture.create_from_image(img)


static func _shade(col: Color, k: float) -> Color:
	return Color(clampf(col.r * k, 0.0, 1.0), clampf(col.g * k, 0.0, 1.0), clampf(col.b * k, 0.0, 1.0), 1.0)


static func _glyph(type_id: String) -> PackedStringArray:
	var book := {
		"normal": ["..####..", ".#....#.", "#......#", "#..##..#", "#..##..#", "#......#", ".#....#.", "..####.."],
		"fire": ["...#....", "...##...", "..###.#.", ".#####..", ".######.", "##.####.", "##..###.", ".######."],
		"water": ["...##...", "...##...", "..####..", ".######.", ".##.###.", ".#.####.", ".######.", "..####.."],
		"grass": [".....###", "...#####", "..######", ".####.##", ".###.###", ".##.####", ".#.####.", "#......."],
		"electric": ["....###.", "...###..", "..###...", ".######.", "...###..", "..###...", ".##.....", "#......."],
		"psychic": [".######.", "#......#", "#.####.#", "#.#..#.#", "#.#.##.#", "#.#....#", "#.######", "#......."],
		"ice": ["...#....", ".#.#.#..", "..###...", "#######.", "..###...", ".#.#.#..", "...#....", "........"],
		"fighting": [".######.", "########", "########", "#.#.#.##", "########", ".#######", "..#####.", "..####.."],
		"poison": [".....##.", "....####", ".....##.", ".###....", "#####...", "#####.##", ".###.###", ".....##."],
		"ground": ["........", "...##...", "..####..", ".##..##.", ".######.", "##.##.##", "########", "........"],
		"flying": ["#.......", "##......", "###.....", "####....", "######..", "########", ".#######", "...####."],
		"bug": [".#....#.", "..#..#..", "..####..", ".##.###.", "########", "###.####", ".######.", "..####.."],
		"rock": ["...###..", "..#####.", ".###.###", "######.#", "##.#####", "#######.", ".#####..", "........"],
		"ghost": ["..####..", ".######.", "##.##.##", "##.##.##", "########", "########", "########", "#.#..#.#"],
		"dragon": ["#.......", "##....#.", ".##..##.", ".######.", "..####..", ".######.", "##.##.##", "#..##..#"],
		"dark": ["..####..", ".###....", "###.....", "###.....", "###.....", "###.....", ".###....", "..####.."],
		"steel": ["..####..", ".######.", "###..###", "##....##", "##....##", "###..###", ".######.", "..####.."],
		"fairy": ["...#....", "...#....", "..###...", "#######.", "..###...", "..#.#...", ".#...#..", "........"],
	}
	var rows: Variant = book.get(type_id, book["normal"])
	return PackedStringArray(rows)


static func _kind_glyph(kind: String) -> PackedStringArray:
	var book := {
		"projectile": ["..#..", "...#.", "#####", "...#.", "..#.."],
		"melee": ["....#", "...#.", "..#..", ".#...", "#...."],
		"beam": [".....", "#####", ".....", "#####", "....."],
		"orbit": [".###.", "#...#", "#...#", "#...#", ".###."],
		"nova": ["#.#.#", ".###.", "#####", ".###.", "#.#.#"],
		"aura": [".###.", "#...#", "#.#.#", "#...#", ".###."],
		"buff": ["..#..", ".###.", "#####", "..#..", "..#.."],
		"pulse": ["#####", "#...#", "#.#.#", "#...#", "#####"],
		"jet": ["....#", "..###", "#####", "..###", "....#"],
	}
	if not book.has(kind):
		return PackedStringArray()
	return PackedStringArray(book[kind])


static func _ui_spec(name: String) -> Dictionary:
	var k := Color("1b1528")
	var book := {
		"heart": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("ffd3d8")}, "rows": PackedStringArray([
			"............", ".kkk....kkk.", "kwwrk..krrrk", "kwrrrkkrrrsk", "krrrrrrrrrsk", "krrrrrrrrrsk",
			".krrrrrrrsk.", "..krrrrrsk..", "...krrrsk...", "....krsk....", ".....kk.....", "............"])},
		"fist": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("ffd3d8"), "c": Color("e8e8f0")}, "rows": PackedStringArray([
			"............", "..kkkkkk....", ".krrrrrrk...", "krwwrrrrrkk.", "krwrrrrrrrrk", "krrrrrrrkrsk",
			"krrrrrrrkrsk", ".krrrrrrskk.", "..kssssssk..", "..kcccccck..", "..kkkkkkkk..", "............"])},
		"boot": {"pal": {"k": k, "b": Color("4fb4ff"), "d": Color("2a6fb0"), "w": Color("e6f4ff"), "g": Color("e8e8f0")}, "rows": PackedStringArray([
			"............", "....kkkk....", "....kbbk....", "....kbbk....", "....kbbk....", "....kbbbkk..",
			"...kbwbbbbk.", "..kbbbbbbbbk", "..kdddddddbk", "..kgggggggk.", "...kkkkkkk..", "............"])},
		"clock": {"pal": {"k": k, "w": Color("f4f4ff"), "y": Color("ffd23f"), "o": Color("c9c9e0")}, "rows": PackedStringArray([
			"....kkkk....", "..kkyyyykk..", ".kyywwwwyyk.", ".kywwwkwwyk.", "kywwwwkwwwyk", "kywwwwkwwwyk",
			"kywwwwkkkwyk", "kywwwwwwwwyk", ".kywwwwwwyk.", ".kyyowwwyyk.", "..kkyyyykk..", "....kkkk...."])},
		"shield": {"pal": {"k": k, "s": Color("9fb1c9"), "d": Color("5d6f8c"), "w": Color("e6eef8"), "r": Color("4fb4ff")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkkk.", ".kwwsssssdk.", ".kwssrrssdk.", ".kwssrrssdk.", ".kssrrrrsdk.",
			".kssrrrrsdk.", "..kssrrsdk..", "..kssssddk..", "...ksssdk...", "....kddk....", ".....kk....."])},
		"sprout": {"pal": {"k": k, "g": Color("5fe08a"), "d": Color("2f9a52"), "b": Color("8a5a2b")}, "rows": PackedStringArray([
			"............", "..kkk..kkk..", ".kgggk.kgggk", ".kggggkgggdk", "..kdggkggdk.", "...kkdgdkk..",
			".....kgk....", ".....kgk....", "...kkkdkkk..", "..kbbbbbbbk.", "..kbbbbbbbk.", "...kkkkkkk.."])},
		"magnet": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("e8e8f0")}, "rows": PackedStringArray([
			"............", "..kkkkkkkk..", ".krrrrrrrrk.", "krrsskkssrrk", "krrk....krrk", "krrk....krrk",
			"krrk....krrk", "kwwk....kwwk", "kwwk....kwwk", "kkkk....kkkk", "............", "............"])},
		"book": {"pal": {"k": k, "c": Color("4fb4ff"), "d": Color("2a6fb0"), "p": Color("f4f4ff"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkkk.", ".kcccccccck.", ".kcyyyyyyck.", ".kcccccccck.", ".kccyyyyyck.",
			".kcccccccck.", ".kcccccccck.", ".kddddddddk.", ".kppppppppk.", ".kkkkkkkkkk.", "............"])},
		"berry": {"pal": {"k": k, "r": Color("ff7a9e"), "s": Color("c23a6b"), "w": Color("ffd3e0"), "g": Color("5fe08a"), "d": Color("2f9a52")}, "rows": PackedStringArray([
			"............", ".....kkk....", "....kgggk...", "..kkkgdkkk..", ".krrrkkrrrk.", "krwwrrrrrrsk",
			"krwrrrrrrrsk", "krrrrrrrrrsk", "krrrrrrrrssk", ".krrrrrrssk.", "..kkssssskk.", "....kkkkk..."])},
		"area": {"pal": {"k": k, "c": Color("7fc8ff"), "d": Color("3a7ec0"), "w": Color("e6f4ff")}, "rows": PackedStringArray([
			"............", "....kkkk....", "..kkcccckk..", ".kcwcccccdk.", ".kcwwccwwdk.", "kcw......wdk",
			"kcw......wdk", ".kcwwccwwdk.", ".kcdcccccdk.", "..kkddddkk..", "....kkkk....", "............"])},
		"shots": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0")}, "rows": PackedStringArray([
			"............", "kk..........", "kyk.kk......", "kok.kyk.kk..", ".kk.kok.kyk.", "....kk..kok.",
			"........kk..", "..kk........", ".kyk.kk.....", ".kok.kyk....", "..kk.kok....", "......kk...."])},
		# Golpe Crítico: estrela de impacto de 4 pontas, laranja com miolo claro.
		"crit": {"pal": {"k": k, "o": Color("ffa640"), "d": Color("c8641a"), "y": Color("ffe27a"), "w": Color("fffbe6")}, "rows": PackedStringArray([
			".....kk.....", "....kwyk....", "....kyok....", "...kkyookk..", ".kkwyyyyookk", "kwyyyyyyoook",
			"kyyyyyoooodk", ".kkyyyooddkk", "...kkyodkk..", "....kyok....", "....kodk....", ".....kk....."])},
		# Sorte brilhante e a marca de brilhante (plano shinies, S7): estrela de 4 pontas dourada com miolo branco e uma cintila
		# prismática (azul-claro e rosa) no canto.
		"shiny_star": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fffbe6"), "c": Color("9ae6ff"), "p": Color("ff9ee0")}, "rows": PackedStringArray([
			".....k....c.", "....kwk..cwp", "....kyk...p.", "...kywok....", "...kyyok....", ".kkyywyookk.",
			"kwyywwwyyook", ".kkoyyyookk.", "...kyyok....", "...kyook....", "....kok.....", ".....k......"])},
		# Vagas (plano vagas-e-repertorio): uma caixa com um "+", na cor da vaga: golpe (vermelho), potenciador (azul), melhoria (verde) e golpe inicial (dourado).
		"slot_atk": {"pal": {"k": k, "f": Color("8a2a35"), "p": Color("ffd3d8")}, "rows": PackedStringArray([
			"kkkkkkkkkkkk", "kffffffffffk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kfppppppppfk",
			"kfppppppppfk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kffffffffffk", "kkkkkkkkkkkk"])},
		"slot_buff": {"pal": {"k": k, "f": Color("2a4f80"), "p": Color("d8ecff")}, "rows": PackedStringArray([
			"kkkkkkkkkkkk", "kffffffffffk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kfppppppppfk",
			"kfppppppppfk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kffffffffffk", "kkkkkkkkkkkk"])},
		"slot_stat": {"pal": {"k": k, "f": Color("2f6a3c"), "p": Color("ddffe6")}, "rows": PackedStringArray([
			"kkkkkkkkkkkk", "kffffffffffk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kfppppppppfk",
			"kfppppppppfk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kffffffffffk", "kkkkkkkkkkkk"])},
		"slot_start": {"pal": {"k": k, "f": Color("8a6a10"), "p": Color("fff4b0")}, "rows": PackedStringArray([
			"kkkkkkkkkkkk", "kffffffffffk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kfppppppppfk",
			"kfppppppppfk", "kffffppffffk", "kffffppffffk", "kffffppffffk", "kffffffffffk", "kkkkkkkkkkkk"])},
		# Infestação (Enxame e Elo): dois bichinhos juntos, o da frente em verde-inseto, e dois elos de corrente
		# entrelaçados na diagonal (cada um passa por cima do outro de um lado).
		"friends": {"pal": {"k": k, "g": Color("9ad84a"), "d": Color("4f8a2a"), "w": Color("e4ffc0"), "c": Color("5f9a3a"), "e": Color("3a6a20")}, "rows": PackedStringArray([
			".......kkk..", "......kccek.", "......kccek.", "..kkk..kkk..", ".kwggkkkkkk.", ".kggdkccccek",
			".kgddkccccek", "..kkkkccccek", ".kkkkkkcccek", "kwgggdkcccek", "kgggddkcccek", "kkkkkkkkkkkk"])},
		"bond": {"pal": {"k": k, "t": Color("5fe0c8"), "d": Color("2a9a88"), "w": Color("d8fff6")}, "rows": PackedStringArray([
			".kkkkkk.....", "kwttttdk....", "ktkkkkdk....", "ktk..kdk....", "ktk..kdkkkk.", "ktkkkkdkttdk",
			"kdddktdkkkdk", ".kkkktk..kdk", "....ktk..kdk", "....ktkkkkdk", "....kddddddk", ".....kkkkkk."])},
		"reach": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("ffd3d8")}, "rows": PackedStringArray([
			"............", "............", "....kkkkkk..", "kkkkkrrrrrk.", "kwwwwrwwrrrk", "krrrrrrrrrsk",
			"kssssrrrrrsk", "kkkkksrrrsk.", "....kkkkkk..", "............", "............", "............"])},
		# Loja Kecleon (plano 2026-12-09-loja-kecleon): Menta (duas folhas com o talo) e disco de MT.
		"mint": {"pal": {"k": k, "g": Color("5fe08a"), "d": Color("2f9a52"), "w": Color("d8ffe0"), "b": Color("8a5a2b")}, "rows": PackedStringArray([
			"............", ".kkk...kkk..", "kwggk.kggdk.", "kwgggkgggdk.", "kggggkggddk.", ".kgggkgddk..", "..kkdkdkk...",
			"....kbk.....", "....kbk.....", "...kbk......", "...kk.......", "............"])},
		"tm": {"pal": {"k": k, "s": Color("c9d2dc"), "d": Color("7d8a99"), "w": Color("ffffff"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"....kkkk....", "..kkwwsskk..", ".kwwsssssdk.", ".kwsssssssdk", "kwsssyyssssk", "kssyykkyysdk",
			"kssyykkyysdk", "kssssyysssdk", ".ksssssssddk", ".kdssssdddk.", "..kkddddkk..", "....kkkk...."])},
		"coin": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0")}, "rows": PackedStringArray([
			".....kk.....", "...kkwwkk...", "..kwwwyyyk..", ".kwwwooyyok.", ".kwwyooyook.", "kwwyyooooook",
			"kwyyyooooook", ".kyyyoooook.", ".kyyooooook.", "..kooooook..", "...kkookk...", ".....kk....."])},
		"coins": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0")}, "rows": PackedStringArray([
			"............", "...kkkkkk...", ".kkwyyyookk.", ".kwwyyyoook.", ".kkwyyyookk.", ".kkkkkkkkkk.",
			".kwwyyyoook.", ".kkwyyyookk.", ".kkkkkkkkkk.", ".kwwyyyoook.", ".kkwyyyookk.", "...kkkkkk..."])},
		"ticket": {"pal": {"k": k, "o": Color("ff9a3d"), "d": Color("c06a1a"), "w": Color("ffe0b8")}, "rows": PackedStringArray([
			"............", "............", "kkkkkkkkkkkk", "kwwwwwwkwwwk", "kooooooooook", ".koooookook.",
			".kooooooook.", "kooooookoook", "kddddddddddk", "kkkkkkkkkkkk", "............", "............"])},
		"tmag": {"pal": {"k": k, "r": Color("ff9a3d"), "s": Color("c06a1a"), "w": Color("e8e8f0")}, "rows": PackedStringArray([
			"............", "..kkkkkkkk..", ".krrrrrrrrk.", "krrsskkssrrk", "krrk....krrk", "krrk....krrk",
			"krrk....krrk", "kwwk....kwwk", "kwwk....kwwk", "kkkk....kkkk", "............", "............"])},
		# Melhorias de treinador da captura (plano 2026-12-03-companheiros-captura, T3): pata (Treino de ajudantes),
		# bola com trevo (Sorte de captura), bola com rastro (Captura veloz), olho dourado (Olho para ajudantes) e
		# roseta (Vínculos finos).
		"paw": {"pal": {"k": k, "g": Color("5fe08a"), "d": Color("2f9a52"), "w": Color("c8ffd8")}, "rows": PackedStringArray([
			"..kk....kk..", ".kwgk..kwgk.", ".kgdkkkkgdk.", "kk.kk..kk.kk", "kwgk....kwgk", "kgdk.kk.kgdk",
			".kk.kwgk.kk.", "...kwgggk...", "..kwggggdk..", "..kgggggdk..", "..kggggddk..", "...kkkkkk..."])},
		"ballplus": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("f4f4ff"), "g": Color("c9c9e0"), "p": Color("5fe08a")}, "rows": PackedStringArray([
			".........k..", "........kpk.", ".......kpppk", "........kpk.", "..kkkk...k..", ".kwrrsk.....",
			"krrkkrsk....", "kkkwwkkk....", "kwwkkwgk....", "kwwwwwgk....", ".kgwwgk.....", "..kkkk......"])},
		"ballfast": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("f4f4ff"), "g": Color("c9c9e0"), "l": Color("9fd8ff")}, "rows": PackedStringArray([
			"............", "............", "......kkkk..", ".....kwrrsk.", "ll..krrkkrsk", ".lllkkkwwkkk",
			"ll..kwwkkwgk", "....kwwwwwgk", ".....kgwwgk.", "......kkkk..", "............", "............"])},
		"allyeye": {"pal": {"k": k, "e": Color("f4f4ff"), "b": Color("ffcb3d"), "d": Color("8a5a10"), "w": Color("ffffff")}, "rows": PackedStringArray([
			"............", "............", "...kkkkkk...", ".kkeeeeeekk.", "keeekkkkeeek", "keekbbwbkeek",
			"keekbddbkeek", "keeekkkkeeek", ".kkeeeeeekk.", "...kkkkkk...", "............", "............"])},
		"rosette": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0"), "r": Color("ff5f6d"), "p": Color("c47bff")}, "rows": PackedStringArray([
			"...kkkkkk...", "..kyyyyyyk..", ".kyywwyyyok.", ".kywyyyyyok.", ".kyyyyyyyok.", "..kyyyyyok..",
			"...kkkkkk...", "...krkkpk...", "..krrk.kppk.", "..krk...kpk.", "..kk.....kk.", "............"])},
		# Melhorias especiais de nível (plano 2026-12-04-ataques-erros-e-evolucao, T2): mina com luz, investida (seta com
		# rastro), torreta, rajada (três impactos), redemoinho (funil), meteoro, toxina (gota com bolhas), incêndio (chama
		# que salta), mente (olho hipnótico), frenesi (garras de Dragão), revancha (veia de raiva), aura ampla (brilho que se
		# expande), impulso (orbe veloz) e cobertura (roda de quatro tipos).
		"mine": {"pal": {"k": k, "s": Color("9a9aa8"), "d": Color("5a5a6a"), "w": Color("d8d8e0"), "r": Color("ff3d4d"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"............", ".....kk.....", "....kwrk....", "..k.krrk.k..", "..kkkkkkkk..", ".kwwsssssdk.",
			"kswssssssddk", "kssssssssddk", "kkkkkkkkkkkk", "kdyddyddyddk", ".kkkkkkkkkk.", "............"])},
		"dash": {"pal": {"k": k, "o": Color("ff9a3d"), "d": Color("c06a1a"), "w": Color("ffe0b8"), "l": Color("9fd8ff")}, "rows": PackedStringArray([
			"............", ".......k....", "ll.....kk...", ".......kwk..", "...kkkkkwwk.", "l..kwwwwwwok",
			"ll.koooooook", "...kkkkkddk.", ".......kdk..", "ll.....kk...", ".......k....", "............"])},
		"turret": {"pal": {"k": k, "s": Color("9fc9b8"), "d": Color("4f7f70"), "w": Color("e0f8ee"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"..........ky", ".........kwk", "........kwk.", "...kkkkkwk..", "..kwssskk...", ".kwsssssdk..",
			".ksssssddk..", ".kkkkkkkkk..", "..kdk..kdk..", ".kdk....kdk.", "kdk......kdk", "kk........kk"])},
		"multi": {"pal": {"k": k, "o": Color("ff8a3d"), "w": Color("fff4b0")}, "rows": PackedStringArray([
			"..k......k..", ".kok....kok.", "kowok..kowok", ".kok....kok.", "..k......k..", "......k.....",
			".....kok....", "....kowok...", "...kowwwok..", "....kowok...", ".....kok....", "......k....."])},
		"vortex": {"pal": {"k": k, "c": Color("5fd0d0"), "d": Color("2f8a8a"), "w": Color("d8fff8")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkkk.", "kwccccccccdk", ".kkcccccdkk.", "..kwcccccdk.", "...kkccdkk..",
			"...kwcccdk..", "....kkcdk...", "....kwcdk...", ".....kcdk...", "......kk....", "............"])},
		"meteor": {"pal": {"k": k, "r": Color("d0683a"), "s": Color("8a3a2b"), "w": Color("ffd0a0"), "y": Color("ffd23f"), "o": Color("ff8a3d")}, "rows": PackedStringArray([
			"...........y", ".........yyo", ".......yyoo.", "......yooo..", "...kkkkoo...", "..krrrrko...",
			".krwrrrsk...", ".krrrrssk...", ".krrrsssk...", "..kssssk....", "...kkkk.....", "............"])},
		"toxin": {"pal": {"k": k, "p": Color("b865e0"), "d": Color("7a3aa0"), "w": Color("e8c8ff"), "g": Color("8fe05f")}, "rows": PackedStringArray([
			"....k.......", "...kpk......", "..kwppk..kk.", "..kwppk.kpgk", ".kwpppdk.kk.", ".kwpppdk....",
			".kppppdk..k.", ".kpppddk.kgk", "..kdddk...k.", "...kkk......", "............", "............"])},
		"blaze": {"pal": {"k": k, "o": Color("ff8a3d"), "y": Color("ffd23f"), "w": Color("fff4b0")}, "rows": PackedStringArray([
			".........k..", ".....y..kok.", "...y....kyk.", ".........k..", "...k........", "..kok.y...k.",
			".koyok...kok", "koyyyok..kyk", "koywyok...k.", "kooyook.....", ".koook......", "..kkk......."])},
		"mind": {"pal": {"k": k, "p": Color("ff6ab8"), "d": Color("a02a70"), "w": Color("ffe8f4")}, "rows": PackedStringArray([
			"............", ".p..pppp..p.", "..pkkkkkkp..", ".kkwwwwwwkk.", "kwwwkkkkwwwk", "kwwkpwppkwwk",
			"kwwkpkkdkwwk", "kwwkddddkwwk", "kwwwkkkkwwwk", ".kkwwwwwwkk.", "...kkkkkk...", "............"])},
		"frenzy": {"pal": {"k": k, "v": Color("a07cff"), "d": Color("5a3ab0"), "w": Color("e0d0ff")}, "rows": PackedStringArray([
			"....k..k..k.", "...kwkkwkkwk", "...kvkkvkkvk", "..kvkkvkkvk.", "..kvkkvkkvk.", ".kvkkvkkvk..",
			".kvkkvkkvk..", "kvkkvkkvk...", "kvkkvkkvk...", "vkkvkkvk....", "dkkdkkdk....", "k..k..k....."])},
		"grit": {"pal": {"k": k, "r": Color("ff3d4d"), "w": Color("ffb0b8")}, "rows": PackedStringArray([
			"..kkk..kkk..", "..kwk..krk..", "kkkrk..krkkk", "kwrrk..krrrk", "kkkkk..kkkkk", "............",
			"............", "kkkkk..kkkkk", "kwrrk..krrrk", "kkkrk..krkkk", "..krk..krk..", "..kkk..kkk.."])},
		"wide_aura": {"pal": {"k": k, "g": Color("c8f070"), "d": Color("8ab040"), "w": Color("ffffff"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"kkkk....kkkk", "kyyk....kyyk", "kykk.kk.kkyk", "kk..kggk..kk", "...kgwggk...", "..kgwggggk..",
			"..kgggggdk..", "...kgggdk...", "kk..kddk..kk", "kykk.kk.kkyk", "kyyk....kyyk", "kkkk....kkkk"])},
		"impulse": {"pal": {"k": k, "b": Color("5fe0ff"), "d": Color("2a8ab0"), "w": Color("ffffff"), "l": Color("9fd8ff")}, "rows": PackedStringArray([
			"............", "............", ".......kkk..", "lllll.kwwbk.", "..lllkwbbbdk", "llll.kbbbbdk",
			"...llkbbbddk", "lll...kbddk.", ".......kkk..", "............", "............", "............"])},
		"cover": {"pal": {"k": k, "r": Color("ff5f3d"), "b": Color("4fb4ff"), "g": Color("5fe08a"), "y": Color("ffd23f"), "w": Color("ffd0c0")}, "rows": PackedStringArray([
			"....kkkk....", "..kkrrbbkk..", ".kwrrrbbbbk.", ".krrrrbbbbk.", "krrrrrbbbbbk", "krrrrrbbbbbk",
			"kgggggyyyyyk", "kgggggyyyyyk", ".kggggyyyyk.", ".kggggyyyyk.", "..kkggyykk..", "....kkkk...."])},
		# Cartas de nível do Treinador (plano 2026-12-08-cartas-de-nivel, C4): quatro cartas empilhadas (Oferta extra), duas
		# cartas lado a lado (Escolha dupla), setas em círculo (Troca de cartas) e o sinal de proibido (Veto).
		"cards": {"pal": {"k": k, "c": Color("8fd0ff"), "d": Color("4a88c0"), "w": Color("f4fbff"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"kkkkkk......", "kdkkkkkk....", "kdkdkkkkkk..", "kdkdkckkkkkk", "kdkdkckwwcck", "kdkdkckwccck",
			"kdkdkckcccck", "kdkdkckcyyck", "kkkdkckcyyck", "..kkkckcccck", "....kkkcccck", "......kkkkkk"])},
		"pair": {"pal": {"k": k, "p": Color("ff9ec8"), "d": Color("c05088"), "w": Color("ffe8f4"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"............", "kkkkkk......", "kwwppkkkkkkk", "kwpppkkwwppk", "kppppkkwpppk", "kpyypkkppppk",
			"kpyypkkpyypk", "kppppkkpyypk", "kddddkkppppk", "kkkkkkkddddk", "......kkkkkk", "............"])},
		"reroll": {"pal": {"k": k, "g": Color("5fe08a")}, "rows": PackedStringArray([
			"............", "...kkkkk.k..", "..kgggggkgk.", ".kggkkkkggk.", ".kgk...kgggk", ".kgk...kkkk.",
			".kkkk...kgk.", "kgggk...kgk.", ".kggkkkkggk.", ".kgkgggggk..", "..k.kkkkk...", "............"])},
		"ban": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("fff0f0")}, "rows": PackedStringArray([
			"....kkkk....", "..kkrrrrkk..", ".krrrrrrrrk.", ".krrrwwwrrk.", "krrrrrwwwrrk", "krrwrrrwwrrk",
			"krrwwrrrwrsk", "krrwwwrrrssk", ".krrwwwrssk.", ".krrrrrsssk.", "..kkrrsskk..", "....kkkk...."])},
		# Sorte de raridade (plano 2026-12-08-raridade-das-cartas, R4): trevo de quatro folhas com o miolo dourado.
		"clover": {"pal": {"k": k, "g": Color("6fdc7a"), "d": Color("2f9a52"), "w": Color("d8ffd8"), "y": Color("ffcb3d")}, "rows": PackedStringArray([
			"............", ".kkk....kkk.", "kwggk..kwggk", "kgggdkkgggdk", ".kgddkkgddk.", "..kkkyykkk..",
			"..kkkyykkk..", ".kwggkkwggk.", "kgggdkkgggdk", "kggdk..kgddk", ".kkk.kk.kkk.", ".....kdk...."])},
		# Tenda do Pokémon (plano 2026-12-08-melhorias-tenda-pokemon, M3). Toxinas: frasco de vidro com veneno roxo e
		# bolhas; Contágio: ampulheta de areia roxa (tiques mais curtos); Rajada: três projéteis com rastro; Golpe inicial e
		# Segundo golpe inicial: bandeira de largada com 1 (coral) e 2 (azul).
		"flask": {"pal": {"k": k, "b": Color("8a5a2b"), "w": Color("f0e0ff"), "p": Color("b865e0"), "d": Color("7a3aa0"), "g": Color("8fe05f")}, "rows": PackedStringArray([
			"....kkkk....", "....kbbk....", "....kkkk....", "....kwwk..g.", "....kwwk.g..", "...kwppwk...",
			"..kppppppk..", ".kpwppppppk.", ".kpwpppgppk.", ".kppgppppdk.", "..kddddddk..", "...kkkkkk..."])},
		"hourglass": {"pal": {"k": k, "b": Color("8a5a2b"), "w": Color("e8f4ff"), "s": Color("a86cf0")}, "rows": PackedStringArray([
			"..kkkkkkkk..", "..kbbbbbbk..", "..kkkkkkkk..", "...kssssk...", "....kssk....", ".....kk.....",
			".....kk.....", "....kwsk....", "...kwwssk...", "..kkkkkkkk..", "..kbbbbbbk..", "..kkkkkkkk.."])},
		"volley": {"pal": {"k": k, "y": Color("8fe8ff"), "o": Color("3a9ad0"), "w": Color("ffffff"), "l": Color("c8f0ff")}, "rows": PackedStringArray([
			".......kkkk.", "..lll.kwyyok", ".......kkkk.", "............", ".....kkkk...", "lll.kwyyok..",
			".....kkkk...", "............", ".......kkkk.", "..lll.kwyyok", ".......kkkk.", "............"])},
		"flag1": {"pal": {"k": k, "y": Color("ffd23f"), "r": Color("ff6a4a"), "s": Color("c23a2a"), "w": Color("ffffff")}, "rows": PackedStringArray([
			".y..........", ".kkkkkkkkkk.", ".krrrrwwrrk.", ".krrrwwwrrk.", ".krrrrwwrrk.", ".krrrrwwrrk.",
			".krrrwwwwrk.", ".kssssssssk.", ".kkkkkkkkkk.", ".k..........", ".k..........", "kkk........."])},
		"flag2": {"pal": {"k": k, "y": Color("ffd23f"), "r": Color("4f9aff"), "s": Color("2a5fb0"), "w": Color("ffffff")}, "rows": PackedStringArray([
			".y..........", ".kkkkkkkkkk.", ".krrrwwwrrk.", ".krrrrrrwrk.", ".krrrrrwrrk.", ".krrrrwrrrk.",
			".krrrwwwwrk.", ".kssssssssk.", ".kkkkkkkkkk.", ".k..........", ".k..........", "kkk........."])},
		# Melhorias do Treinador (plano 2026-12-08-melhorias-treinador, T2). 
		# Mão experiente no gacha: Ultra Ball com uma seta verde para cima (bola melhor); Olho de águia: cabeça de águia de
		# perfil, bico dourado, com a cintila azul da seta de brilhante.
		"ball_up": {"pal": {"k": k, "b": Color("3a3a4a"), "y": Color("ffd23f"), "w": Color("f4f4ff"), "g": Color("c9c9e0"), "u": Color("5fe08a"), "d": Color("2f9a52")}, "rows": PackedStringArray([
			".........k..", "........kuk.", ".......kuuuk", "..kkkkkkkuk.", ".kbyyybkkuk.", "kbbbybbbkdk.",
			"kkkkwkkkkkk.", "kwwkwkwwk...", "kwwwkwwgk...", "kwwwwwwgk...", ".kgwwwggk...", "..kkkkkk...."])},
		"treasure_chest": {"pal": {"k": k, "l": Color("c48a4a"), "b": Color("9a6534"), "n": Color("6b4423"), "y": Color("ffcb3d"), "o": Color("c08a10")}, "rows": PackedStringArray([
			"............", "..kkkkkkkk..", ".klyllllylk.", "kbbybbbbybbk", "knnonnnnonnk", "kkkkkyykkkkk",
			"kbbykookybbk", "kbbybbbbybbk", "knbybbbbybnk", "knnonnnnonnk", "kkkkkkkkkkkk", "............"])},
		# Baú com cadeado no radar (B5): madeira vermelha, moldura dourada e o cadeado de aço no meio.
		# Aparências da Pokédex (plano skins-e-shinies-do-web, F3): cadeado da aparência trancada e camiseta de quem tem skin.
		"padlock": {"pal": {"k": k, "w": Color("e8e8f0"), "g": Color("9a9ab4"), "y": Color("ffcb3d"), "d": Color("b8862a")}, "rows": PackedStringArray([
			"............", "....kkkk....", "...kwggwk...", "..kwk..kgk..", "..kgk..kgk..", ".kkkkkkkkkk.",
			".kyyyyyyyyk.", ".kyyykkyyyk.", ".kyyykkyyyk.", ".kyyyykyyyk.", ".kddddddddk.", ".kkkkkkkkkk."])},
		"outfit": {"pal": {"k": k, "p": Color("c78bff"), "d": Color("8a55c9"), "w": Color("f1e2ff")}, "rows": PackedStringArray([
			"............", "..kkk..kkk..", ".kpppkkpppk.", "kppppwwppppk", "kpwppppppppk", ".kkppppppkk.",
			"..kppppppk..", "..kppppppk..", "..kppppppk..", "..kddddddk..", "..kkkkkkkk..", "............"])},
		"chest_lock": {"pal": {"k": k, "l": Color("b85a3c"), "b": Color("8e3b2a"), "y": Color("ffcb3d"), "g": Color("c9c9e0")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkkk.", "kyllllllllyk", "kybbbkkbbbyk", "kkkkkggkkkkk", "kybbkyykbbyk",
			"kybbkyykbbyk", "kybbbkkbbbyk", "kybbbbbbbbyk", "kyyyyyyyyyyk", "kkkkkkkkkkkk", "............"])},
		"treasure_map": {"pal": {"k": k, "p": Color("f2dca0"), "q": Color("b08850"), "r": Color("e84a4a")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkkk.", "kqpppppprprk", "kqppppppprpk", "kqpppppprprk", "kqppppppqppk",
			"kqpppppqpppk", "kqppqqqppppk", "kqpqpppppppk", "kqppppppppqk", ".kkkkkkkkkk.", "............"])},
		"eagle": {"pal": {"k": k, "w": Color("f4f4ff"), "g": Color("c9c9e0"), "b": Color("8a5a2b"), "n": Color("5a3a1b"), "y": Color("ffcb3d"), "o": Color("c08a10"), "c": Color("9ae6ff")}, "rows": PackedStringArray([
			"..........c.", "...kkkk..ccc", "..kwwwwk..c.", ".kwwwwwwkk..", ".kwwwkwwyyk.", "kwwwwwwwyyyk",
			"kgwwwwwkkoyk", "kggwwwk..kok", "kbggwwk...k.", "kbbbggk.....", "knbbbbk.....", ".kkkkk......"])},
		# Menu de pausa (plano 2026-12-03-melhorias-visuais-da-run, item 4): abas de configurações, companheiros e itens.
		"gear": {"pal": {"k": k, "s": Color("c9d2dc"), "d": Color("7d8796"), "w": Color("f4f4ff")}, "rows": PackedStringArray([
			".....kk.....", "..kk.kwk.kk.", ".kwsksskkwsk", "..kssssssdk.", ".kssskksssk.", "kwssk..ksssk",
			"kssdk..kdsdk", ".ksskkkksdk.", "..ksssssddk.", ".kwdkdddkdk.", "..kk.kdk.kk.", ".....kk....."])},
		"ball": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("f4f4ff"), "g": Color("c9c9e0")}, "rows": PackedStringArray([
			"....kkkk....", "..kkrrrrkk..", ".kwrrrrrrsk.", ".krrrrrrrsk.", "krrrrkkrrrsk", "kkkkkwwkkkkk",
			"kwwwkwwkwwgk", "kwwwwkkwwwgk", ".kwwwwwwwgk.", ".kgwwwwwggk.", "..kkggggkk..", "....kkkk...."])},
		"bag": {"pal": {"k": k, "b": Color("c08a4b"), "d": Color("8a5a2b"), "w": Color("e8c48a"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"............", "....kkkk....", "...kk..kk...", "..kkkkkkkk..", ".kwwbbbbbbk.", "kwbbbbbbbbdk",
			"kbbbkyykbbdk", "kbbbkyykbbdk", "kbbbbkkbbbdk", "kbbbbbbbbddk", ".kdddddddk..", "..kkkkkkkk.."])},
		# Itens ativos (plano 2026-12-08-itens, A4; ids em data/actives.json `icon`): bala embrulhada azul (Doce Raro), peixinho
		# dourado no anzol (Isca Dourada), escudo de cristal com brilho (Escudo Brilhante), raio (X Velocidade), estouro
		# branco de raios (Bomba de Clarão), frasco roxo com a cruz (Superpoção) e o ímã azul e vermelho com um orbe (Superímã).
		"act_candy": {"pal": {"k": k, "w": Color("f4fbff"), "c": Color("6fb8ff"), "d": Color("3a7ec0"), "p": Color("f0c8ff"), "q": Color("b080e8")}, "rows": PackedStringArray([
			"............", "............", "....kkkk....", "kk.kwccck.kk", "kpkkwccdkkpk", "kpqkcccdkqpk",
			"kpqkccddkqpk", "kpkkcdddkkpk", "kk.kddddk.kk", "....kkkk....", "............", "............"])},
		# Master Ball (plano 2026-12-09-captura-de-lendarios): metade de cima roxa com as duas bolinhas rosa e o "M" branco.
		"act_master": {"pal": {"k": k, "p": Color("a45fe0"), "d": Color("6a2fa8"), "m": Color("ff8fd0"), "w": Color("f4f4ff"), "g": Color("c9c9e0")}, "rows": PackedStringArray([
			"....kkkk....", "..kkppppkk..", ".kmpwpwpmdk.", ".kmmwwwpmdk.", "kppwpwpwppdk", "kkkkkwwkkkkk",
			"kwwwkwwkwwgk", "kwwwwkkwwwgk", ".kwwwwwwwgk.", ".kgwwwwwggk.", "..kkggggkk..", "....kkkk...."])},
		"act_lure": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0"), "g": Color("c9c9e0")}, "rows": PackedStringArray([
			"............", "...kkkkk....", "..kwwyyyk.kk", ".kwkyyyyykyk", "kyyyyyyyyyyk", "kyyyyyyyokyk",
			".kooyyook.kk", "..kkkkkk....", ".....kgk....", "..k..kgk....", "..kgkkgk....", "...kggk....."])},
		"act_shield": {"pal": {"k": k, "c": Color("8fe0ff"), "d": Color("3a9ad0"), "w": Color("ffffff"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkkk.", ".kyyyyyyyyk.", ".kwcccwcddk.", ".kcccwwwcdk.", ".kwcccwccdk.",
			".kcccccccdk.", "..kccccddk..", "..kcccdddk..", "...kccddk...", "....kddk....", ".....kk....."])},
		"act_bolt": {"pal": {"k": k, "y": Color("ffe14a"), "o": Color("e0a020"), "w": Color("fffbe0")}, "rows": PackedStringArray([
			"......kkkkk.", ".....kwyyok.", "....kwyyok..", "...kwyyok...", "..kwyyyykkk.", ".kyyyyyyyyk.",
			".kkkkyyyyk..", "....kyyok...", "...kyyok....", "..kyok......", "..kok.......", "..kk........"])},
		"act_flash": {"pal": {"k": k, "y": Color("ffd23f"), "w": Color("ffffff"), "l": Color("fff4b0")}, "rows": PackedStringArray([
			".....kk.....", ".k...kyk..k.", "kyk..kyk.kyk", ".kyk.kwkkyk.", "..kkwwwwkk..", "kkkwwlwwwkkk",
			"kyywwwwwwyyk", "kkkwwwwwlkkk", "..kkwwwwkk..", ".kyk.kwkkyk.", "kyk..kyk.kyk", ".k...kk...k."])},
		"act_rock_sun": {"pal": {"k": k, "s": Color("a6a6b8"), "d": Color("6f6f86"), "w": Color("e6e6f2"), "c": Color("ffcb3d")}, "rows": PackedStringArray([
			"............", "...kkkkkk...", "..kwsssssk..", ".kwssccsssk.", ".kssccccssk.", ".ksscccccsk.",
			".kssscccssk.", ".ksssssssdk.", ".kssssssddk.", "..kdddddddk.", "...kkkkkkk..", "............"])},
		"act_rock_rain": {"pal": {"k": k, "s": Color("a6a6b8"), "d": Color("6f6f86"), "w": Color("e6e6f2"), "c": Color("7fb8ff")}, "rows": PackedStringArray([
			"............", "...kkkkkk...", "..kwsssssk..", ".kwssccsssk.", ".kssccccssk.", ".ksscccccsk.",
			".kssscccssk.", ".ksssssssdk.", ".kssssssddk.", "..kdddddddk.", "...kkkkkkk..", "............"])},
		"act_rock_sand": {"pal": {"k": k, "s": Color("a6a6b8"), "d": Color("6f6f86"), "w": Color("e6e6f2"), "c": Color("e0bf73")}, "rows": PackedStringArray([
			"............", "...kkkkkk...", "..kwsssssk..", ".kwssccsssk.", ".kssccccssk.", ".ksscccccsk.",
			".kssscccssk.", ".ksssssssdk.", ".kssssssddk.", "..kdddddddk.", "...kkkkkkk..", "............"])},
		"act_rock_snow": {"pal": {"k": k, "s": Color("a6a6b8"), "d": Color("6f6f86"), "w": Color("e6e6f2"), "c": Color("d8f1ff")}, "rows": PackedStringArray([
			"............", "...kkkkkk...", "..kwsssssk..", ".kwssccsssk.", ".kssccccssk.", ".ksscccccsk.",
			".kssscccssk.", ".ksssssssdk.", ".kssssssddk.", "..kdddddddk.", "...kkkkkkk..", "............"])},
		# Clima (plano 2026-12-08-clima, W3): indicador da HUD e aviso de chegada.
		"wx_sun": {"pal": {"k": k, "y": Color("ffcb3d"), "o": Color("e8902a"), "w": Color("fff4b0")}, "rows": PackedStringArray([
			".....yy.....", ".y...yy...y.", "..y.kkkk.y..", "...kwwyyk...", "..kwyyyyok..", "yykyyyyyokyy",
			"yykyyyyyokyy", "..kyyyyook..", "...kyoook...", "..y.kkkk.y..", ".y...yy...y.", ".....yy....."])},
		"wx_rain": {"pal": {"k": k, "w": Color("eef3fb"), "c": Color("b8c6da"), "g": Color("8a9ab3"), "b": Color("4fa8ff"), "l": Color("a9d4ff")}, "rows": PackedStringArray([
			"....kkkk....", "..kkwwwwkk..", ".kwwwwwwwck.", "kwwwwwwwwcck", "kccwwwwwcggk", ".kkkkkkkkkk.",
			"...l...l...l", "..b...b...b.", "............", ".l...l...l..", "b...b...b...", "............"])},
		"wx_sand": {"pal": {"k": k, "s": Color("e0bf73"), "d": Color("b08a43"), "l": Color("f5e2b0")}, "rows": PackedStringArray([
			".kkkkkkk....", "klllllldk.d.", ".kkkkkkk....", "....kkkkkk..", "...klllldk.d", "....kkkkkk..",
			".....kkk....", "...kkssskk..", "..kssslssdk.", ".kssssssdddk", "kssssssddddk", "kkkkkkkkkkkk"])},
		"wx_snow": {"pal": {"k": k, "w": Color("f4fbff"), "b": Color("a9d8ff")}, "rows": PackedStringArray([
			".....kk.....", "..k.kwwk.k..", ".kwkkbbkkwk.", "..kwkwwkwk..", ".kkkwbbwkkk.", "kwbwwkkwwbwk",
			"kwbwwkkwwbwk", ".kkkwbbwkkk.", "..kwkwwkwk..", ".kwkkbbkkwk.", "..k.kwwk.k..", ".....kk....."])},
		"wx_fog": {"pal": {"k": k, "w": Color("eef0f5"), "g": Color("c9cfdc"), "d": Color("8f97a8")}, "rows": PackedStringArray([
			"....kkkk....", "..kkwwwwkk..", ".kwwwwwwwgk.", "kwwwwwwwwggk", "kgggggggggdk", ".kkkkkkkkkk.",
			"kkkkkkkkkkk.", "kwwggggggdk.", "kkkkkkkkkkk.", ".kkkkkkkkkkk", ".kwwgggggddk", ".kkkkkkkkkkk"])},
		"act_potion": {"pal": {"k": k, "g": Color("c9c9e0"), "p": Color("c47bff"), "q": Color("8a3fd0"), "w": Color("f4f4ff"), "r": Color("ff5f6d")}, "rows": PackedStringArray([
			"...kkkkk....", "...kgggkkk..", "...kkgkkgk..", "....kgk.kk..", "..kkkkkkk...", ".kwppppppk..",
			".kpwwwwwqk..", ".kpwwrwwqk..", ".kpwrrrwqk..", ".kpwwrwwqk..", ".kpppppqqk..", "..kkkkkkk..."])},
		"act_magnet": {"pal": {"k": k, "b": Color("4fb4ff"), "d": Color("2a6fb0"), "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("e8e8f0"), "y": Color("ffd23f"), "l": Color("fff4b0")}, "rows": PackedStringArray([
			"..kkkkkkkk..", ".kbbbbrrrrk.", "kbbddkkssrrk", "kbbk....krrk", "kbbk....krrk", "kbbk....krrk",
			"kwwk....kwwk", "kwwk....kwwk", "kkkk....kkkk", ".....kk.....", "....kylk....", ".....kk....."])},
		# Faro de tesouro (Tenda do Treinador): lupa com um brilho dourado no vidro e cabo de madeira.
		"item_sniff": {"pal": {"k": k, "c": Color("bfe8ff"), "w": Color("ffffff"), "y": Color("ffd23f"), "b": Color("8a5a2b")}, "rows": PackedStringArray([
			"............", "..kkkk......", ".kccwck.....", "kcwccyck....", "kcccyyyk....", "kccccyck....",
			".kccccck....", "..kkkkkk....", "......kbk...", ".......kbk..", "........kbk.", ".........kk."])},
		# Objetos equipáveis (plano 2026-12-08-itens, B5): um desenho por objeto nomeado ("held_" + id de data/held_items.json;
		# os 18 de tipo usam type_tag, gerado) e a bolsinha de cinto dos Bolsos de objeto da Tenda.
		# Sobras: maçã mordida com a polpa à mostra.
		"held_leftovers": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("ffd3d8"), "c": Color("fff0c8"), "b": Color("8a5a2b"), "g": Color("5fe08a")}, "rows": PackedStringArray([
			"......k.....", ".....kbk.kk.", "..kkkkbkkggk", ".krrrrkrrkk.", "krwrrrrrkcck", "krwrrrrkccck",
			"krrrrrrkccck", "krrrrrrrkcck", "krrrrrrrrkk.", ".krrrrrrrsk.", "..kssssssk..", "...kkkkkk..."])},
		# Faixa Escolha: faixa de cabeça vermelha com as pontas do nó.
		"held_choiceband": {"pal": {"k": k, "r": Color("ff4a4a"), "s": Color("b02a2a"), "w": Color("ffb0b0")}, "rows": PackedStringArray([
			"............", "............", ".kkkkkkkkkk.", "kwwwwwwwwwrk", "krrrrrrrrrsk", "kssssssssssk",
			".kkkkkkkkkk.", ".....kk.kk..", "....krk.krk.", "...krsk.krsk", "...kkk...kkk", "............"])},
		# Garra Rápida: garra azul curva com riscos de velocidade.
		"held_quickclaw": {"pal": {"k": k, "b": Color("5fc8ff"), "d": Color("2a7ab0"), "w": Color("e0f6ff"), "l": Color("9fd8ff")}, "rows": PackedStringArray([
			".......kkk..", "......kwwbk.", ".....kwbbbk.", "....kwbbkkk.", "....kbbk....", "l..kbbk.....",
			"...kbbk..ll.", "ll.kbbdk....", "...kbbddk.l.", "....kdddkk..", ".....kkkk...", "............"])},
		# Faixa Focus: faixa laranja larga na diagonal, com as pontas do laço.
		"held_focussash": {"pal": {"k": k, "o": Color("ff9a3d"), "d": Color("c06a1a"), "w": Color("ffe0b8")}, "rows": PackedStringArray([
			"kkk.........", "kwok........", "kwook.......", ".kwook......", "..kwook.....", "...kwook....",
			"....kwook...", ".....kwook..", "......kwodkk", ".......kdkok", "......kodkdk", "......kkk.kk"])},
		# Concha Sino: sino em forma de concha rosada, com o badalo.
		"held_shellbell": {"pal": {"k": k, "y": Color("ffd0e0"), "o": Color("d08aa8"), "w": Color("ffffff"), "p": Color("ff7aa8")}, "rows": PackedStringArray([
			".....kk.....", "....kwwk....", "...kwyyok...", "..kwyyyyok..", "..kyykyyok..", "..kyykyyok..",
			".kyyykyyyok.", ".kyyyykyyok.", "kooooooooook", "kkkkkkkkkkkk", ".....kpk....", "......k....."])},
		# Moeda Amuleto: moeda dourada furada presa num cordão vermelho.
		"held_amuletcoin": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0"), "r": Color("ff5f6d")}, "rows": PackedStringArray([
			"....krrk....", "...kr..rk...", "...kr..rk...", "....kkkk....", "..kkyyyykk..", ".kwwyyyyook.",
			".kwyykkyook.", ".kyyk..kyok.", ".kyyykkyyok.", ".kyyyyyyook.", "..kkooookk..", "....kkkk...."])},
		# Ovo da Sorte: ovo branco com pintas vermelhas.
		"held_luckyegg": {"pal": {"k": k, "w": Color("fbfbff"), "g": Color("c9c9e0"), "r": Color("ff5f6d")}, "rows": PackedStringArray([
			"....kkkk....", "...kwwwwk...", "..kwwwwwgk..", "..kwwrwwgk..", ".kwwrrwwwgk.", ".kwwwwwrwgk.",
			".kwwwwrrrgk.", ".kwrwwwrwgk.", ".kwrrwwwggk.", "..kwwwwggk..", "...kggggk...", "....kkkk...."])},
		# Orbe da Vida: esfera roxa com o redemoinho vermelho.
		"held_lifeorb": {"pal": {"k": k, "p": Color("a05ad8"), "q": Color("5a2a8a"), "w": Color("e8c8ff"), "r": Color("ff3d5d")}, "rows": PackedStringArray([
			"....kkkk....", "..kkppppkk..", ".kwwpppppqk.", ".kwppprrpqk.", "kpppprrrrpqk", "kppprrkrrpqk",
			"kpppprrrppqk", "kppppprpppqk", ".kpppppppqk.", ".kqppppqqqk.", "..kkqqqqkk..", "....kkkk...."])},
		# Orbe Dourado: esfera dourada com o brilho da megapedra.
		"held_goldorb": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0"), "r": Color("ff5f6d")}, "rows": PackedStringArray([
			"....kkkk....", "..kkyyyykk..", ".kwwyyyyyok.", ".kwyyyrryyok", "kyyyyrwwryok", "kyyyyrwwryok",
			"kyyyyyrryyok", "kyyyyyyyyyok", ".kyyyyyyyook", ".koyyyyoook.", "..kkoooookk.", "....kkkk...."])},
		# Rocha do Clima: pedra cinza com meio sol e uma gota.
		"held_weatherrock": {"pal": {"k": k, "s": Color("a6a6b8"), "d": Color("6f6f86"), "w": Color("e6e6f2"), "y": Color("ffcb3d"), "b": Color("4fa8ff")}, "rows": PackedStringArray([
			"..y...y.....", "...y.y..kkk.", "....yyykswwk", "..yyyyykssbk", "....yyykssbk", "...y.y.ksbbk",
			"..y...ykssbk", "...kkkkksddk", "..kswwsssddk", ".kssssssdddk", ".kddddddddkk", "..kkkkkkkk.."])},
		# Lenço Escolha: lenço azul enrolado, com as franjas.
		"held_choicescarf": {"pal": {"k": k, "b": Color("4fa8ff"), "d": Color("2a5fb0"), "w": Color("d8ecff")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkk..", "kwwwwwwwwbk.", "kbbbbbbbbbbk", ".kddddddddbk", "..kkkkkkkbbk",
			"........kbbk", "........kbdk", ".......kbbdk", ".......kbbbk", ".......kbkdk", ".......kk.kk"])},
		# Capacete Áspero: capacete de pedra com espinhos.
		"held_rockyhelmet": {"pal": {"k": k, "s": Color("b8a070"), "d": Color("7a6440"), "w": Color("e8d8b0")}, "rows": PackedStringArray([
			"..k...k...k.", ".kwk.kwk.kwk", ".kssksssksk.", "..kssssssssk", ".kssssssssdk", "kwsssssssddk",
			"kssssssssddk", "ksskkkkkkddk", "kssk....kddk", "kkkk....kkkk", "............", "............"])},
		# Colete de Assalto: colete verde-oliva com bolsos dourados.
		"held_assaultvest": {"pal": {"k": k, "g": Color("8a9a4a"), "d": Color("5a6a2a"), "w": Color("c8d890"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"..kk....kk..", ".kgk....kgk.", ".kggk..kggk.", "kgggkkkkgggk", "kwggk..kggdk", "kgggk..kggdk",
			"kgygk..kgydk", "kgggk..kggdk", "kgygk..kgydk", "kgggkkkkggdk", "kddddddddddk", "kkkkkkkkkkkk"])},
		# Pedra do Rei: coroa dourada com pedras.
		"held_kingsrock": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0"), "r": Color("ff5f6d"), "b": Color("4fb4ff")}, "rows": PackedStringArray([
			"............", ".k...kk...k.", "kwk.kwyk.kwk", "kyykyyyykyyk", "kyyyyyyyyyok", "kyyrryybbyok",
			"kyyrryybbyok", "kyyyyyyyyyok", "kooooooooook", "kkkkkkkkkkkk", "............", "............"])},
		# Metrônomo: pirâmide de madeira com o pêndulo.
		"held_metronome": {"pal": {"k": k, "b": Color("c48a4a"), "d": Color("8a5a2b"), "w": Color("e8c48a"), "g": Color("c9c9e0")}, "rows": PackedStringArray([
			"..........kk", ".....kk..kgk", "....kwbk.kk.", "....kbbkkk..", "...kwbbkk...", "...kbbkbk...",
			"..kwbkbbbk..", "..kbkbbbbk..", ".kwbbbbbbbk.", ".kbbbbbbbdk.", "kddddddddddk", "kkkkkkkkkkkk"])},
		# Evolitis: cristal lapidado rosa.
		"held_eviolite": {"pal": {"k": k, "p": Color("ff8ad8"), "q": Color("c050a0"), "w": Color("ffe0f4")}, "rows": PackedStringArray([
			"....kkkk....", "...kwwppk...", "..kwwpppqk..", ".kwwppppqqk.", "kkkkkkkkkkkk", "kwpppppppqqk",
			".kwppppppqk.", "..kwpppppk..", "...kppppk...", "....kpqk....", ".....kk.....", "............"])},
		# Lente de Escopo: lente verde com a mira vermelha.
		"held_scopelens": {"pal": {"k": k, "c": Color("8fe0a0"), "d": Color("3a9a5a"), "w": Color("e8fff0"), "r": Color("ff3d4d")}, "rows": PackedStringArray([
			"....kkkk....", "..kkcccckk..", ".kwccrcccck.", ".kwcccrccdk.", "kccccrcccddk", "kcrrrrrrrcdk",
			"kcccccrcccdk", "kcccccrccddk", ".kccccrccdk.", ".kccccccddk.", "..kkddddkk..", "....kkkk...."])},
		# Garra Navalha: garra branca afiada com a ponta vermelha.
		"held_razorclaw": {"pal": {"k": k, "w": Color("ffffff"), "g": Color("c9c9e0"), "d": Color("8a8aa0"), "r": Color("ff3d4d")}, "rows": PackedStringArray([
			"........kk..", ".......krk..", "......kwrk..", ".....kwwgk..", "....kwwgk...", "...kwwgk....",
			"..kwwggk....", "..kwggk.....", ".kwggdk.....", ".kggddk.....", "kgddkk......", "kkkk........"])},
		# Faixa Muscular: munhequeira laranja vista de lado.
		"held_muscleband": {"pal": {"k": k, "o": Color("ff8a3d"), "d": Color("c0561a"), "w": Color("ffd0a8"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"............", "............", "..kkkkkkkk..", ".kwwooooook.", "kwkkkkkkkkok", "kok......kok",
			"kok......kdk", "kokkkkkkkkdk", ".koyoooyodk.", "..kddddddk..", "...kkkkkk...", "............"])},
		# Óculos Sábios: óculos redondos de lentes azuis.
		"held_wiseglasses": {"pal": {"k": k, "c": Color("8fd0ff"), "d": Color("3a7ec0"), "w": Color("ffffff"), "g": Color("3a3a4a")}, "rows": PackedStringArray([
			"............", "............", "............", ".kkkk..kkkk.", "kwcck..kwcck", "kcccckkkccck",
			"kcccd..kcccd", "kccdk..kccdk", ".kkkk..kkkk.", "............", "............", "............"])},
		# Lente de Zoom: objetiva amarela com anéis.
		"held_zoomlens": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "c": Color("9fe0ff"), "d": Color("3a7ec0"), "w": Color("ffffff")}, "rows": PackedStringArray([
			"....kkkk....", "..kkyyyykk..", ".kyykkkkyok.", ".kykcccckook", "kyk.cwccdkok", "kykcwcccdkok",
			"kykcccccdkok", "kykcccccdkok", ".kykcdddkook", ".koykkkkook.", "..kkooookk..", "....kkkk...."])},
		# Orbe Flamejante: esfera escura com uma chama dentro.
		"held_flameorb": {"pal": {"k": k, "q": Color("5a2a1a"), "p": Color("8a3a2a"), "o": Color("ff8a3d"), "y": Color("ffd23f"), "w": Color("fff4b0")}, "rows": PackedStringArray([
			"....kkkk....", "..kkppppkk..", ".kwpppoppqk.", ".kpppooppqk.", "kppppooyppqk", "kpppoyyoppqk",
			"kppoyyyyopqk", "kppoywyyopqk", ".kpooyyoopk.", ".kqpooooqqk.", "..kkqqqqkk..", "....kkkk...."])},
		# Faixa Poder: munhequeira roxa com três projéteis.
		"held_powerband": {"pal": {"k": k, "p": Color("b865e0"), "d": Color("7a3aa0"), "w": Color("e8c8ff"), "y": Color("ffe14a")}, "rows": PackedStringArray([
			"..y...y...y.", "..y...y...y.", "..kkkkkkkk..", ".kwwppppppk.", "kwkkkkkkkkpk", "kpk......kpk",
			"kpk......kdk", "kpkkkkkkkkdk", ".kpppppppdk.", "..kddddddk..", "...kkkkkk...", "............"])},
		# Presa Navalha: presa branca, larga em cima e pontuda.
		"held_razorfang": {"pal": {"k": k, "w": Color("ffffff"), "g": Color("d8d8e8"), "d": Color("9a9ab0")}, "rows": PackedStringArray([
			"............", ".kkkkkkkkkk.", ".kwwwwwwwgk.", ".kwwwwwwggk.", "..kwwwwwgk..", "..kwwwwggk..",
			"...kwwwgk...", "...kwwggk...", "....kwgk....", "....kwdk....", ".....kk.....", "............"])},
		# Baga Oran: baga azul redonda com a folha.
		"held_oranberry": {"pal": {"k": k, "b": Color("4f8aff"), "d": Color("2a4fb0"), "w": Color("c8dcff"), "g": Color("5fe08a"), "e": Color("2f9a52")}, "rows": PackedStringArray([
			"............", "......kk....", "....kkgek...", "...kbbkkbk..", "..kwwbbbbbk.", ".kwwbbbbbbdk",
			".kwbbbbbbbdk", ".kbbbbbbbbdk", ".kbbbbbbbddk", "..kbbbbbddk.", "...kddddkk..", "....kkkk...."])},
		# Baga Lum: baga verde-lima em gomos, com duas folhas.
		"held_lumberry": {"pal": {"k": k, "l": Color("b8f05a"), "d": Color("6aa02a"), "w": Color("f0ffc8"), "g": Color("2f9a52")}, "rows": PackedStringArray([
			"...kk..kk...", "..kggkkggk..", "...kkggkk...", "..kklkkdkk..", ".kwllkllldk.", "kwlllklllldk",
			"kllllklllldk", "kllllkllldk.", ".klllklldk..", "..kddkddk...", "...kkkkk....", "............"])},
		# Lodo Negro: gosma escura com bolhas roxas.
		"held_blacksludge": {"pal": {"k": k, "q": Color("2a2238"), "p": Color("6a4a8a"), "w": Color("b090d8"), "g": Color("8fe05f")}, "rows": PackedStringArray([
			"............", "........kk..", ".......kpwk.", "...kk...kk..", "..kwqk......", "..kqqkkkkk..",
			".kqqqqqqpqk.", "kpqqwqqqqqpk", "kqqqqqqpqqqk", "kqqpqqqqqqqk", ".kkkkkkkkkk.", "............"])},
		# Argila Leve: torrão de argila azul-esverdeada com brilho.
		"held_lightclay": {"pal": {"k": k, "c": Color("5fd0c0"), "d": Color("2a8a80"), "w": Color("d0fff8")}, "rows": PackedStringArray([
			"............", "............", "....kkkk....", "..kkwwcckk..", ".kwwcccccck.", ".kwcccccccdk",
			"kcccccccccdk", "kccccccccddk", "kcccccccdddk", ".kddddddddk.", "..kkkkkkkk..", "............"])},
		# Balão de Ar: balão vermelho com o cordão.
		"held_airballoon": {"pal": {"k": k, "r": Color("ff5f6d"), "s": Color("c23a4b"), "w": Color("ffd3d8"), "g": Color("c9c9e0")}, "rows": PackedStringArray([
			"...kkkkkk...", "..kwwrrrsk..", ".kwwrrrrrsk.", ".kwrrrrrrsk.", ".krrrrrrrsk.", ".krrrrrrssk.",
			"..krrrrssk..", "...kssssk...", "....kkkk....", ".....kg.....", "......kg....", ".....kg....."])},
		# Incenso Puro: incensário com a fumaça subindo.
		"held_pureincense": {"pal": {"k": k, "b": Color("c48a4a"), "d": Color("8a5a2b"), "y": Color("ffd23f"), "s": Color("d8c8ff"), "q": Color("a890e0")}, "rows": PackedStringArray([
			"....s.......", "...s..s.....", "....ss.s....", ".....qs.....", "....q.......", "..kkkkkkkk..",
			".kyyyyyyyyk.", ".kbbbbbbbdk.", "..kbbbbbdk..", "...kbbbdk...", "..kkdddkkk..", "..kkkkkkkk.."])},
		# Sino de Fuga: sininho dourado com riscos de corrida.
		"held_escapebell": {"pal": {"k": k, "y": Color("ffd23f"), "o": Color("c08a10"), "w": Color("fff4b0"), "l": Color("9fd8ff")}, "rows": PackedStringArray([
			"......kk....", ".....kwyk...", "....kwyyok..", "l..kwyyyyok.", "...kyyyyyok.", "ll.kyyyyyok.",
			"...kyyyyyok.", "l.kyyyyyyyok", "..kooooooook", "..kkkkkkkkkk", "......kok...", ".......k...."])},
		# Fragmento Estelar: estrela rosa-alaranjada lapidada.
		"held_starpiece": {"pal": {"k": k, "p": Color("ff8a7a"), "q": Color("c84a4a"), "w": Color("ffe0d8"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			".....kk.....", ".....kwk....", "....kwpk....", "kkkkkwppkkkk", "kwwppwppppqk", ".kpppyypppk.",
			"..kppyypqk..", "..kpppppqk..", ".kppqkkpqqk.", ".kpqk..kqqk.", "kpqk....kqk.", "kkk......kk."])},
		# Sino de Cristal: sino de cristal azul com brilhos.
		"held_crystalbell": {"pal": {"k": k, "c": Color("9ae6ff"), "d": Color("3a9ad0"), "w": Color("ffffff"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"y....kk.....", "....kwck..y.", "...kwccdk...", "..kwcwccdk..", "..kcwcccdk..", "..kwcccccdk.",
			".kwccccccdk.", ".kccwcccccdk", "kddddddddddk", "kkkkkkkkkkkk", ".....kwk..y.", "......k....."])},
		# Pluma Resistente: pena branca com o veio dourado.
		"held_sturdyfeather": {"pal": {"k": k, "w": Color("ffffff"), "g": Color("d0d8f0"), "d": Color("8a9ac0"), "y": Color("ffd23f")}, "rows": PackedStringArray([
			"..........kk", "........kkwk", "......kkwwyk", ".....kwwwykk", "....kwwwygk.", "...kwwwygk..",
			"..kwwwygdk..", "..kwwygdk...", ".kwwyggk....", ".kgygdk.....", "..kyk.......", ".kyk........"])},
		# Cadeia de Raios: raio amarelo preso por elos de corrente.
		"held_chainlightning": {"pal": {"k": k, "y": Color("ffe14a"), "o": Color("e0a020"), "w": Color("fffbe0"), "g": Color("c9c9e0"), "d": Color("7a7a90")}, "rows": PackedStringArray([
			".kk...kkkk..", "kgdk.kwyyk..", "kd.dkwyyk...", ".kkkwyyk....", "...kwyyykkk.", "..kyyyyyyyk.",
			"..kkkyyyyk..", "....kyyok...", "...kyyokkk..", "..kyok.kgdk.", "..kok..kd.dk", "..kk....kkk."])},
		# Bolsos de objeto (Tenda): bolsinha de cinto com uma gema roxa.
		"held_pouch": {"pal": {"k": k, "n": Color("5a3a1b"), "b": Color("c48a4a"), "d": Color("8a5a2b"), "w": Color("e8c48a"), "p": Color("c47bff"), "q": Color("7a3aa0")}, "rows": PackedStringArray([
			"kkkkkkkkkkkk", "knnnnnnnnnnk", "kkkkkkkkkkkk", "..kddddddk..", ".kwbbbbbbdk.", ".kbbbkkbbdk.",
			".kbbkppkbdk.", ".kbbkpqkbdk.", ".kbbbkkbbdk.", ".kbbbbbbbdk.", "..kddddddk..", "...kkkkkk..."])},
		# Megapulseira (Tenda): aro de prata visto de cima, com a pedra-chave de arco-íris no engaste dourado.
		"mega_bracelet": {"pal": {"k": k, "s": Color("d8dde8"), "d": Color("8a93a8"), "w": Color("ffffff"), "c": Color("6fe0ff"), "p": Color("ff6fb0"), "y": Color("ffd23f"), "o": Color("c08a10"), "n": Color("3a3550")}, "rows": PackedStringArray([
			"....kkkk....", "...kwcypk...", "...kcpwyk...", "..kkkyykkk..", ".ksskooksssk", "kswknnnnkdsk",
			"kskndddnnkdk", "ksknnnnnnkdk", "kswknnnnkddk", ".kssskkkddk.", "..kkkkkkkk..", "............"])},
		# Sorte de megapedra (Tenda): megapedra rosada com a hélice ciano e dourada, e um trevo de quatro folhas.
		"mega_luck": {"pal": {"k": k, "a": Color("ff9ec8"), "b": Color("c45a90"), "w": Color("ffffff"), "c": Color("7fe8ff"), "y": Color("ffd23f"), "g": Color("6fdc7a"), "h": Color("2f9a4a")}, "rows": PackedStringArray([
			"...kkkk.....", "..kwwaak....", ".kwacccak...", "kwacaaacbk..", "kaacyyacbk..", "kaaacccabk..",
			"kaaaaaabbk..", ".kaaabbbk.k.", "..kbbbbkkgkk", "...kkkkkgygk", "......kkhgkk", ".......kh.k."])},
		# Afixos do elite (plano 2026-12-08-elites, E3), nas cores de data/elite.json (affix_info).
		# Espelho: espelho de mão com reflexo azul-prata.
		"affix_mirror": {"pal": {"k": k, "w": Color("ffffff"), "c": Color("c9d6ff"), "s": Color("7f8fc0"), "g": Color("e8c060"), "d": Color("a07820")}, "rows": PackedStringArray(["...kkkkk....", "..kwwcccck..", ".kwwcccccsk.", ".kwcccccssk.", ".kccccccssk.", ".kcccccsssk.", "..kcccssssk.", "...kkkkkkk..", ".....kgk....", ".....kgk....", "....kgdgk...", "....kkkkk..."])},
		# Escudo de Raios: escudo amarelo com o raio.
		"affix_rayshield": {"pal": {"k": k, "y": Color("ffe14d"), "o": Color("c09a10"), "w": Color("fff8c0")}, "rows": PackedStringArray([".kkkkkkkkkk.", ".kwyyyyyyok.", ".kwyyykkyok.", ".kyyykkyyok.", ".kyykkkkyok.", ".kyyyykkyok.", "..kyykkyok..", "..kyykyyok..", "...kyyyok...", "....kyok....", ".....kk.....", "............"])},
		# Reflexo: seta que faz a volta.
		"affix_reflect": {"pal": {"k": k, "p": Color("ff8da8"), "s": Color("c0506e"), "w": Color("ffe0ea")}, "rows": PackedStringArray(["............", "...kk.......", "..kpk.......", ".kppkkkkkk..", "kpwppppppppk", ".kppkkkkkpsk", "..kpk....kpk", "...kk....kpk", "..kkkkkkkpsk", ".kpppppppsk.", "..kkkkkkkk..", "............"])},
		# Salto: portal em espiral com o brilho no meio.
		"affix_blink": {"pal": {"k": k, "v": Color("b98bff"), "d": Color("6a40b0"), "w": Color("ffffff")}, "rows": PackedStringArray(["....kkkk....", "..kkvvvvkk..", ".kvvkkkkvvk.", ".kvk....kvk.", "kvk..kk..kvk", "kvk.kwwk.kdk", "kvk.kwwk.kdk", "kvk..kk..kdk", ".kvk....kdk.", ".kvvk..kddk.", "..kkk.kddk..", "......kkk..."])},
		# Invocador: um chefe e dois capangas.
		"affix_summoner": {"pal": {"k": k, "q": Color("c47bff"), "s": Color("7a3aa0"), "w": Color("ffffff")}, "rows": PackedStringArray(["....kkkk....", "...kqqqqk...", "...kwkwkk...", "...kqqqsk...", "..k.kkkk.k..", ".kqk....kqk.", "kqqqk..kqqqk", "kwkwk..kwkwk", "kqqsk..kqqsk", ".kkk....kkk.", "............", "............"])},
		# Trampeiro: poça de gosma com bolha.
		"affix_trapper": {"pal": {"k": k, "g": Color("8fdc5a"), "d": Color("4a9a2a"), "w": Color("e8ffd0")}, "rows": PackedStringArray(["............", "......kk....", ".....kwgk...", "......kk....", "..kkkkkkkk..", ".kgggwggggk.", "kgwwgggggddk", "kggggggggddk", ".kddgggdddk.", "..kkkkkkkk..", "............", "............"])},
		# Sifão: gota que escorre para baixo.
		"affix_siphon": {"pal": {"k": k, "p": Color("ff5f9a"), "s": Color("b02a60"), "w": Color("ffd0e0")}, "rows": PackedStringArray([".....kk.....", "....kppk....", "...kpwppk...", "..kpwppppk..", "..kpppppsk..", "..kppppssk..", "...kpsssk...", "....kkkk....", "..kk....kk..", "..kpk..kpk..", "...kpkkpk...", "....kkkk...."])},
		# Furioso: a marca de raiva.
		"affix_furious": {"pal": {"k": k, "r": Color("ff7b3d"), "o": Color("ffc08a")}, "rows": PackedStringArray(["............", "...kk..kk...", "..kok..kok..", ".kkrk..krkk.", "korrk..krrok", "kkkk....kkkk", "kkkk....kkkk", "korrk..krrok", ".kkrk..krkk.", "..kok..kok..", "...kk..kk...", "............"])},
	}
	return book.get(name, book["heart"])
