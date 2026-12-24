class_name SeafoamArt
extends RefCounted

## Desenho do chão das Ilhas Espuma (plano 2026-12-22-kanto-mapas-secretos, S3v): onde ficam as peças altas e baixas, as bases
## sólidas delas e o que o piso (shaders/terrain_seafoam.gdshaderinc) precisa saber de cada tile além do SeafoamLayout. Só arte
## e base das peças: canais, gelo, trilhos e galeria continuam lá.
## A cena: um veleiro que a maré trouxe pela gruta e o gelo prendeu, no meio da calçada de basalto (PLACED). Daí para fora o
## mapa é infinito e se divide em lugares (`biome`), um a cada REGION tiles, com respiro entre eles; cada um tem o seu chão, o
## seu marco e as suas peças (SETS). Tudo é função pura do tile.

const Gen := preload("res://scripts/world_gen.gd")
const ART := preload("res://assets/maps/seafoam.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_seafoam.gd), na grade de 4 colunas. BOULDER é a pedra do SeafoamRock (só a silhueta entra na
## profundidade). De LOW em diante são de chão, sem volume.
enum Piece { COLUMNS, STEPS, ICE_COLUMN, PENDANTS, PROW, RIBS, MAST, CORAL, ANCHOR, BOULDER,
	ORGAN, COLUMNS_B, STACK, STEPS_B, TOPPLED, ICE_PAIR, PENDANTS_B, STERN, HULL, GORGON, BRAIN, CLAM, SKULL, WHALE_RIBS,
	SHELLS, POOL, SHARDS, PLANKS, KELP, FALLEN, DAM_ACROSS, DAM_DOWN, SLABS, SLABS_B, CORAL_BED, FOAM_HEAP, BONES, NET, SPLASH }
const LOW := Piece.SHELLS
const G := SeafoamLayout.GALLERY.y * 32
## Pé (px de mundo) e peça. No miolo da chegada só o naufrágio é sólido (e o órgão, no canto do nordeste): a horda chega de
## todo lado e cada base ali custa caminho (medido no plano, S3v).
const PLACED: Array[Vector3i] = [
	# O naufrágio, a sudoeste da chegada: proa, cavername e mastro na mesma linha, com vãos para passar.
	Vector3i(-250, 296, Piece.PROW), Vector3i(-40, 330, Piece.RIBS), Vector3i(150, 262, Piece.MAST), Vector3i(-430, 400, Piece.ANCHOR),
	Vector3i(-140, 392, Piece.PLANKS), Vector3i(66, 404, Piece.SHELLS), Vector3i(-440, 262, Piece.SHELLS), Vector3i(236, 356, Piece.NET),
	# Nordeste: o órgão de basalto e a calçada que aflora em volta.
	Vector3i(300, -196, Piece.COLUMNS), Vector3i(196, -160, Piece.SLABS), Vector3i(112, -222, Piece.SHARDS), Vector3i(330, -110, Piece.POOL),
	# Gelo do leste.
	Vector3i(560, -220, Piece.PENDANTS), Vector3i(576, -96, Piece.SHARDS), Vector3i(590, 160, Piece.ICE_COLUMN), Vector3i(520, 214, Piece.KELP),
	# Canteiro de coral, junto do canal do oeste.
	Vector3i(-520, -96, Piece.CORAL), Vector3i(-440, -48, Piece.POOL), Vector3i(-560, -8, Piece.CORAL_BED), Vector3i(-372, -190, Piece.SLABS_B),
	Vector3i(-470, -236, Piece.KELP),
	# Sul: a única passagem da horda a pé fica aberta; só um marco junto ao canal do leste.
	Vector3i(530, 470, Piece.COLUMNS_B), Vector3i(400, 484, Piece.SLABS), Vector3i(330, 560, Piece.KELP), Vector3i(-540, 352, Piece.KELP),
	Vector3i(64, 612, Piece.SHARDS), Vector3i(-150, 540, Piece.SHARDS),
	# A pedra do norte: calçada quebrada dos dois lados do trilho; a leste, o lago de gelo fino com o barco que ele levou.
	Vector3i(-480, -590, Piece.STACK), Vector3i(-590, -548, Piece.SLABS), Vector3i(-400, -540, Piece.POOL), Vector3i(-590, -706, Piece.TOPPLED), Vector3i(-560, -820, Piece.SLABS_B),
	Vector3i(-90, -560, Piece.SHARDS), Vector3i(330, -880, Piece.ICE_PAIR), Vector3i(400, -664, Piece.STEPS), Vector3i(290, -650, Piece.SHELLS),
	Vector3i(580, -720, Piece.STERN), Vector3i(610, -590, Piece.PLANKS), Vector3i(450, -760, Piece.NET),
	# A pedra do leste: a parede de colunas ao sul dela.
	Vector3i(1010, 170, Piece.STEPS_B), Vector3i(930, 250, Piece.SLABS), Vector3i(1090, 330, Piece.POOL), Vector3i(980, -420, Piece.PENDANTS_B), Vector3i(1180, -90, Piece.SLABS_B),
	# A pedra do oeste: coral que cresceu na água parada e gelo escorrido.
	Vector3i(-920, 140, Piece.ICE_COLUMN), Vector3i(-860, 60, Piece.KELP), Vector3i(-900, -420, Piece.GORGON), Vector3i(-820, -470, Piece.CORAL_BED), Vector3i(-1000, -390, Piece.SHELLS),
	# Galeria de baixo: a queda, o outro pedaço do casco, o baú e as colunas perto da subida.
	Vector3i(-400, G - 304, Piece.FALLEN), Vector3i(-500, G - 236, Piece.PENDANTS), Vector3i(-300, G - 196, Piece.SHARDS), Vector3i(-190, G - 340, Piece.COLUMNS),
	Vector3i(-100, G - 300, Piece.SLABS), Vector3i(120, G - 180, Piece.BRAIN), Vector3i(180, G - 128, Piece.CORAL_BED), Vector3i(330, G - 300, Piece.ICE_PAIR),
	Vector3i(500, G - 200, Piece.STACK), Vector3i(-330, G + 250, Piece.RIBS), Vector3i(-180, G + 226, Piece.MAST), Vector3i(-250, G + 330, Piece.PLANKS),
	Vector3i(350, G + 210, Piece.COLUMNS_B), Vector3i(430, G + 180, Piece.SLABS_B), Vector3i(700, G + 230, Piece.ICE_COLUMN), Vector3i(420, G + 400, Piece.KELP),
	Vector3i(60, G + 200, Piece.PENDANTS_B), Vector3i(130, G + 270, Piece.SHARDS), Vector3i(-600, G + 400, Piece.NET), Vector3i(-420, G + 440, Piece.FOAM_HEAP),
	Vector3i(200, G + 420, Piece.CLAM),
]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.COLUMNS, -40, 14), Vector3(Piece.COLUMNS, -14, 16), Vector3(Piece.COLUMNS, 12, 16), Vector3(Piece.COLUMNS, 40, 14),
	Vector3(Piece.STEPS, -46, 13), Vector3(Piece.STEPS, -20, 15), Vector3(Piece.STEPS, 8, 15), Vector3(Piece.STEPS, 36, 14),
	Vector3(Piece.ICE_COLUMN, -14, 14), Vector3(Piece.ICE_COLUMN, 12, 14),
	Vector3(Piece.PENDANTS, -44, 9), Vector3(Piece.PENDANTS, 4, 11), Vector3(Piece.PENDANTS, 32, 9),
	Vector3(Piece.PROW, -60, 13), Vector3(Piece.PROW, -34, 14), Vector3(Piece.PROW, -8, 14), Vector3(Piece.PROW, 18, 14), Vector3(Piece.PROW, 44, 14), Vector3(Piece.PROW, 68, 13),
	Vector3(Piece.RIBS, -70, 13), Vector3(Piece.RIBS, -44, 13), Vector3(Piece.RIBS, -18, 13), Vector3(Piece.RIBS, 8, 13), Vector3(Piece.RIBS, 34, 13), Vector3(Piece.RIBS, 60, 13),
	Vector3(Piece.MAST, -12, 11),
	Vector3(Piece.CORAL, -38, 12), Vector3(Piece.CORAL, -8, 12), Vector3(Piece.CORAL, 14, 11), Vector3(Piece.CORAL, 38, 13),
	Vector3(Piece.ANCHOR, -10, 11), Vector3(Piece.ANCHOR, 26, 13), Vector3(Piece.ANCHOR, 48, 10),
	Vector3(Piece.ORGAN, -60, 15), Vector3(Piece.ORGAN, -34, 16), Vector3(Piece.ORGAN, -6, 16), Vector3(Piece.ORGAN, 22, 16), Vector3(Piece.ORGAN, 50, 15), Vector3(Piece.ORGAN, 68, 12),
	Vector3(Piece.COLUMNS_B, -46, 12), Vector3(Piece.COLUMNS_B, -20, 15), Vector3(Piece.COLUMNS_B, 8, 16), Vector3(Piece.COLUMNS_B, 36, 16), Vector3(Piece.COLUMNS_B, 54, 12),
	Vector3(Piece.STACK, -38, 15), Vector3(Piece.STACK, -14, 13), Vector3(Piece.STACK, 12, 13), Vector3(Piece.STACK, 38, 15),
	Vector3(Piece.STEPS_B, -40, 12), Vector3(Piece.STEPS_B, -14, 14), Vector3(Piece.STEPS_B, 14, 15), Vector3(Piece.STEPS_B, 42, 15),
	Vector3(Piece.TOPPLED, -68, 12), Vector3(Piece.TOPPLED, -42, 13), Vector3(Piece.TOPPLED, -16, 13), Vector3(Piece.TOPPLED, 10, 13), Vector3(Piece.TOPPLED, 36, 14), Vector3(Piece.TOPPLED, 60, 14),
	Vector3(Piece.ICE_PAIR, -28, 13), Vector3(Piece.ICE_PAIR, 24, 14), Vector3(Piece.ICE_PAIR, 52, 10),
	Vector3(Piece.PENDANTS_B, -44, 9), Vector3(Piece.PENDANTS_B, -14, 11), Vector3(Piece.PENDANTS_B, 36, 9),
	Vector3(Piece.STERN, -28, 14), Vector3(Piece.STERN, 0, 15), Vector3(Piece.STERN, 28, 14),
	Vector3(Piece.HULL, -64, 13), Vector3(Piece.HULL, -38, 15), Vector3(Piece.HULL, -10, 16), Vector3(Piece.HULL, 18, 16), Vector3(Piece.HULL, 44, 15), Vector3(Piece.HULL, 66, 13),
	Vector3(Piece.GORGON, -20, 11), Vector3(Piece.GORGON, 32, 11), Vector3(Piece.GORGON, 54, 10),
	Vector3(Piece.BRAIN, -52, 10), Vector3(Piece.BRAIN, -30, 14), Vector3(Piece.BRAIN, -4, 16), Vector3(Piece.BRAIN, 22, 14), Vector3(Piece.BRAIN, 48, 13),
	Vector3(Piece.CLAM, -28, 13), Vector3(Piece.CLAM, 0, 15), Vector3(Piece.CLAM, 28, 13),
	Vector3(Piece.SKULL, -66, 9), Vector3(Piece.SKULL, -44, 10), Vector3(Piece.SKULL, -20, 12), Vector3(Piece.SKULL, 6, 14), Vector3(Piece.SKULL, 34, 16), Vector3(Piece.SKULL, 60, 14),
	Vector3(Piece.WHALE_RIBS, -68, 11), Vector3(Piece.WHALE_RIBS, -44, 12), Vector3(Piece.WHALE_RIBS, -20, 12), Vector3(Piece.WHALE_RIBS, 4, 12), Vector3(Piece.WHALE_RIBS, 28, 12), Vector3(Piece.WHALE_RIBS, 52, 12), Vector3(Piece.WHALE_RIBS, 72, 9),
]
const BASE_Y := -4.0

## Lugares do mapa (bits 5 a 7 do canal A): 0 é o de sempre, calçada e areia misturadas, que também é o respiro entre eles.
enum { B_NONE, B_WRECKS, B_CORAL, B_ORGAN, B_BEACH, B_ICE }
const REGION := 38 ## tiles entre os meios de dois lugares vizinhos
const REGION_R := 14.5 ## raio do lugar, em tiles
const QUIET := 44.0 ## tiles em volta da chegada em que só PLACED vale
## Recantos de lugar fixo na chegada: tile, raio e lugar.
const CORNERS: Array[Vector4i] = [Vector4i(-16, -4, 5, B_CORAL), Vector4i(9, -6, 5, B_ORGAN), Vector4i(-4, 11, 7, B_WRECKS), Vector4i(18, -21, 5, B_WRECKS),
	Vector4i(-14, -20, 7, B_ORGAN), Vector4i(-28, -14, 5, B_CORAL), Vector4i(31, 5, 5, B_ORGAN)]
## Conjuntos de cada lugar: o primeiro item é o marco, no meio sorteado; os outros, em px a partir dele. Peça sem chão livre em
## volta não entra (`fits`).
const SETS: Array[Array] = [
	[], # B_NONE
	[ # cemitério de barcos
		[Vector3i(0, 0, Piece.STERN), Vector3i(-230, 60, Piece.HULL), Vector3i(210, 90, Piece.MAST), Vector3i(-40, 170, Piece.NET), Vector3i(150, 210, Piece.PLANKS), Vector3i(-330, 230, Piece.ANCHOR), Vector3i(300, -90, Piece.PLANKS)],
		[Vector3i(0, 0, Piece.PROW), Vector3i(250, -60, Piece.RIBS), Vector3i(-210, 130, Piece.PLANKS), Vector3i(90, 170, Piece.HULL), Vector3i(330, 160, Piece.NET), Vector3i(-280, -120, Piece.MAST)],
		[Vector3i(0, 0, Piece.HULL), Vector3i(200, 120, Piece.STERN), Vector3i(-220, 110, Piece.ANCHOR), Vector3i(20, 210, Piece.PLANKS), Vector3i(-160, -130, Piece.NET), Vector3i(330, -60, Piece.MAST)],
	],
	[ # jardim de coral
		[Vector3i(0, 0, Piece.BRAIN), Vector3i(200, -50, Piece.GORGON), Vector3i(-200, 60, Piece.CORAL), Vector3i(60, 120, Piece.CORAL_BED), Vector3i(250, 130, Piece.POOL), Vector3i(-110, 190, Piece.SHELLS), Vector3i(-330, 170, Piece.CORAL_BED), Vector3i(-90, -140, Piece.KELP)],
		[Vector3i(0, 0, Piece.GORGON), Vector3i(-190, 80, Piece.BRAIN), Vector3i(190, 110, Piece.CLAM), Vector3i(10, 140, Piece.POOL), Vector3i(-60, -120, Piece.CORAL_BED), Vector3i(320, -20, Piece.CORAL_BED), Vector3i(-330, -40, Piece.KELP)],
		[Vector3i(0, 0, Piece.CORAL), Vector3i(190, 60, Piece.BRAIN), Vector3i(-180, 100, Piece.CLAM), Vector3i(60, 170, Piece.CORAL_BED), Vector3i(-80, -120, Piece.POOL), Vector3i(-300, -20, Piece.CORAL_BED), Vector3i(310, 180, Piece.SHELLS)],
	],
	[ # órgão de basalto
		[Vector3i(0, 0, Piece.ORGAN), Vector3i(-240, 90, Piece.COLUMNS_B), Vector3i(230, 60, Piece.STEPS), Vector3i(0, 110, Piece.SLABS), Vector3i(130, 190, Piece.SLABS_B), Vector3i(-130, 230, Piece.TOPPLED)],
		[Vector3i(0, 0, Piece.COLUMNS), Vector3i(210, 70, Piece.ORGAN), Vector3i(-200, 100, Piece.STEPS_B), Vector3i(20, 130, Piece.SLABS_B), Vector3i(-60, -130, Piece.SLABS), Vector3i(330, 210, Piece.TOPPLED)],
		[Vector3i(0, 0, Piece.STACK), Vector3i(-210, 30, Piece.ORGAN), Vector3i(180, 120, Piece.TOPPLED), Vector3i(-40, 130, Piece.SLABS), Vector3i(220, -90, Piece.COLUMNS_B), Vector3i(-280, 170, Piece.SLABS_B)],
	],
	[ # praia de espuma: aberta, quase tudo rente ao chão; o marco é a baleia
		[Vector3i(0, 0, Piece.WHALE_RIBS), Vector3i(230, 50, Piece.SKULL), Vector3i(-170, 110, Piece.BONES), Vector3i(90, 160, Piece.FOAM_HEAP), Vector3i(-280, -60, Piece.FOAM_HEAP), Vector3i(330, 190, Piece.SHELLS), Vector3i(-60, 240, Piece.KELP)],
		[Vector3i(0, 0, Piece.SKULL), Vector3i(-190, 70, Piece.BONES), Vector3i(170, 110, Piece.BONES), Vector3i(20, 170, Piece.FOAM_HEAP), Vector3i(260, -70, Piece.FOAM_HEAP), Vector3i(-310, 180, Piece.NET), Vector3i(-120, -130, Piece.SHELLS)],
		[Vector3i(0, 0, Piece.CLAM), Vector3i(-160, 80, Piece.SHELLS), Vector3i(180, 60, Piece.FOAM_HEAP), Vector3i(60, 170, Piece.KELP), Vector3i(-260, -70, Piece.FOAM_HEAP), Vector3i(300, 170, Piece.BONES), Vector3i(-40, -150, Piece.FOAM_HEAP)],
	],
	[ # floresta de gelo
		[Vector3i(0, 0, Piece.ICE_PAIR), Vector3i(190, 60, Piece.PENDANTS), Vector3i(-190, 70, Piece.ICE_COLUMN), Vector3i(50, 130, Piece.SHARDS), Vector3i(-90, 210, Piece.PENDANTS_B), Vector3i(270, -90, Piece.SHARDS)],
		[Vector3i(0, 0, Piece.PENDANTS), Vector3i(-200, -30, Piece.ICE_PAIR), Vector3i(180, 90, Piece.ICE_COLUMN), Vector3i(-60, 130, Piece.SHARDS), Vector3i(300, -60, Piece.PENDANTS_B), Vector3i(-280, 150, Piece.SHARDS)],
		[Vector3i(0, 0, Piece.ICE_COLUMN), Vector3i(170, -40, Piece.PENDANTS_B), Vector3i(-180, 90, Piece.PENDANTS), Vector3i(60, 140, Piece.SHARDS), Vector3i(290, 110, Piece.ICE_PAIR), Vector3i(-60, -140, Piece.SHARDS)],
	],
]
const TRIES: Array[Vector2i] = [Vector2i.ZERO, Vector2i(4, -3), Vector2i(-5, 2), Vector2i(3, 5), Vector2i(-4, -5), Vector2i(7, 1), Vector2i(-7, -2), Vector2i(0, 7), Vector2i(1, -8)]
const NUDGE: Array[Vector3i] = [Vector3i.ZERO, Vector3i(0, 70, 0), Vector3i(72, -40, 0), Vector3i(-72, -40, 0), Vector3i(100, 60, 0), Vector3i(-100, 60, 0)]
const FIT := 42.0 ## px livres em volta de uma base: a horda (raio 16) dá a volta em toda peça, então nada fecha nem isola
const CHUNKS_MAX := 256
const NOWHERE := Vector2i(1 << 20, 0)
const WARM_R := 3 ## regiões para cada lado do jogador que ficam prontas (na vertical, uma a menos: a janela é mais baixa)
const WARM_USEC := 700
const WARM_SIDE := 4 ## pedaços de terreno por lado de uma região (38 tiles e a sobra das peças)

## Rachaduras vivas do SeafoamTide (o mesmo dicionário: tile -> estágio).
static var cracks: Dictionary = {}


static var _chunks: Dictionary = {} ## pedaço -> peças dele (Array[Vector3i])
static var _sets: Dictionary = {} ## região -> peças postas (Array[Vector3i])


static var _warm_at := NOWHERE ## região do jogador em que tudo em volta já está pronto
static var _warm_k := 0 ## próximo pedaço de terreno da região em preparo
static var _draft: Array[Vector3i] = [] ## peças da região `_draft_of`, ainda em montagem
static var _draft_of := NOWHERE
static var _draft_k := 0


static func begin() -> void:
	cracks = {}
	_warm_at = NOWHERE
	_draft_of = NOWHERE
	_warm_k = 0
	_chunks.clear()
	_sets.clear()


## Canal A de map_tex: bits 0-1 estágio da rachadura, 2-3 canal + 1 (cheio ou seco), 4 galeria, 5-7 lugar (`biome`).
static func mark(tx: int, ty: int) -> int:
	if SeafoamLayout.in_gallery(tx, ty):
		return 16
	var c := SeafoamLayout.canal_of(tx, ty)
	if c >= 0:
		return (c + 1) << 2
	return (int(cracks.get(Vector2i(tx, ty), 0)) & 3) | (biome(tx, ty) << 5)


## Lugar do tile. A borda serpenteia com um ruído; entre dois lugares sobra sempre o chão comum.
static func biome(tx: int, ty: int) -> int:
	if tx * tx + ty * ty < QUIET * QUIET:
		var wob := (Gen._noise(tx / 4.0, ty / 4.0, 5601) - 0.5) * 3.0
		for c in CORNERS:
			var r := c.z + wob
			if (tx - c.x) * (tx - c.x) + (ty - c.y) * (ty - c.y) * 1.4 < r * r:
				return c.w
		return B_NONE
	var rx := floori(tx / float(REGION))
	var ry := floori(ty / float(REGION))
	var mid := _middle(rx, ry)
	var reach := REGION_R + (Gen._noise(tx / 7.0, ty / 7.0, 5602) - 0.5) * 7.0
	if float((tx - mid.x) * (tx - mid.x) + (ty - mid.y) * (ty - mid.y)) > reach * reach:
		return B_NONE
	return _kind(rx, ry)


static func _middle(rx: int, ry: int) -> Vector2i:
	return Vector2i(rx * REGION + 17 + int(PmdHash.unit(rx, ry, 5603) * 5.0), ry * REGION + 17 + int(PmdHash.unit(rx, ry, 5604) * 5.0))


## Nenhum dos 8 vizinhos repete o lugar.
static func _kind(rx: int, ry: int) -> int:
	return 1 + posmod(rx + 2 * ry + 1, 5)


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	for p: Vector3i in chunk(tx >> 4, ty >> 4):
		if p.x >> 5 == tx and p.y >> 5 == ty:
			spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Peças do pedaço de WorldGen, guardadas: as de lugar fixo e as dos conjuntos dos lugares que chegam até ele.
static func chunk(cx: int, cy: int) -> Array:
	var key := Vector2i(cx, cy)
	var got: Variant = _chunks.get(key)
	if got != null:
		return got
	if _chunks.size() >= CHUNKS_MAX:
		_chunks.clear()
	var out: Array[Vector3i] = []
	for p in PLACED:
		if p.x >> 9 == cx and p.y >> 9 == cy:
			out.append(p)
	for ry in range(floori((cy * 16 - 3) / float(REGION)), floori((cy * 16 + 18) / float(REGION)) + 1):
		for rx in range(floori((cx * 16 - 3) / float(REGION)), floori((cx * 16 + 18) / float(REGION)) + 1):
			for p in _place_set(rx, ry):
				if p.x >> 9 == cx and p.y >> 9 == cy:
					out.append(p)
	_chunks[key] = out
	return out


## Alguns passos por quadro (até WARM_USEC): prepara as regiões em volta do jogador antes que a janela do mapa chegue nelas. Cada `_place_set` lê uns
## 12 pedaços de terreno, e fazê-los todos no mesmo quadro travava 13 ms ao andar.
static func warm(focus: Vector2) -> void:
	var here := Vector2i(floori(focus.x / 32.0 / REGION), floori(focus.y / 32.0 / REGION))
	var t0 := Time.get_ticks_usec()
	while here != _warm_at and Time.get_ticks_usec() - t0 < WARM_USEC:
		_warm_next(here)


static func _warm_next(here: Vector2i) -> void:
	for r in WARM_R + 1:
		for ry in range(here.y - mini(r, WARM_R - 1), here.y + mini(r, WARM_R - 1) + 1):
			for rx in range(here.x - r, here.x + r + 1):
				if maxi(absi(rx - here.x), absi(ry - here.y)) != r or _sets.has(Vector2i(rx, ry)):
					continue
				var cx := (rx * REGION - 1) >> 4
				var cy := (ry * REGION - 1) >> 4
				if _warm_k < WARM_SIDE * WARM_SIDE:
					Gen.terrain((cx + _warm_k % WARM_SIDE) * 16, (cy + _warm_k / WARM_SIDE) * 16)
					_warm_k += 1
				else:
					_place_next(Vector2i(rx, ry))
					if _sets.has(Vector2i(rx, ry)):
						_warm_k = 0
				return
	_warm_at = here


## As peças da região: o marco no primeiro dos TRIES em que cabe, e cada companheira no lugar dela ou num dos NUDGE.
static func _place_set(rx: int, ry: int) -> Array:
	var key := Vector2i(rx, ry)
	while not _sets.has(key):
		_place_next(key)
	return _sets[key]


## Põe a próxima peça da região `key`; com a última, guarda o conjunto em `_sets`.
static func _place_next(key: Vector2i) -> void:
	if key != _draft_of:
		_draft_of = key
		_draft_k = 0
		_draft = []
	var set_: Array = SETS[_kind(key.x, key.y)][int(PmdHash.unit(key.x, key.y, 5605) * 3.0)]
	if _draft_k == 0:
		var mid := _middle(key.x, key.y)
		for t in TRIES:
			var at := Vector3i((mid.x + t.x) * 32 + 16, (mid.y + t.y) * 32 + 20, (set_[0] as Vector3i).z)
			if fits(at):
				_draft.append(at)
				break
	else:
		for n in NUDGE:
			var at := _draft[0] + (set_[_draft_k] as Vector3i) + n
			at.z = (set_[_draft_k] as Vector3i).z
			if _apart(at, _draft) and fits(at):
				_draft.append(at)
				break
	_draft_k += 1
	if _draft.is_empty() or _draft_k >= set_.size():
		_sets[key] = _draft
		_draft_of = NOWHERE


## Passa um corpo da horda entre esta peça e as outras do conjunto, e nenhuma de chão fica por baixo de outra.
static func _apart(p: Vector3i, others: Array[Vector3i]) -> bool:
	for o in others:
		var solid := p.z < LOW and o.z < LOW
		if absi(p.y - o.y) < (84 if solid else 44) and absi(p.x - o.x) < (int(half_of(p.z) + half_of(o.z)) + 40 if solid else 110):
			return false
	return true


## Meia largura da base da peça (0: de chão).
static func half_of(piece: int) -> float:
	var out := 0.0
	for b in BASES:
		if int(b.x) == piece:
			out = maxf(out, absf(b.y) + b.z)
	return out


## Chão firme sob a peça e em volta dela, sem altar, baú, gelo fino, canal nem trilho. Só olha o que não muda na run.
static func fits(p: Vector3i) -> bool:
	if p.x * p.x + p.y * p.y < QUIET * QUIET * 1024.0 or SeafoamLayout.in_gallery(p.x >> 5, p.y >> 5):
		return false
	var tall := p.z < LOW
	var reach := 44.0
	var pad := 6.0
	if tall:
		pad = FIT + 14.0
		reach = maxf(reach, half_of(p.z)) + FIT
	for y in range(floori((p.y + BASE_Y - pad) / 32.0), floori((p.y + BASE_Y + pad) / 32.0) + 1):
		for x in range(floori((p.x - reach) / 32.0), floori((p.x + reach) / 32.0) + 1):
			if Gen.terrain(x, y) != Gen.FLOOR or SeafoamLayout.thin(x, y):
				return false
	# A silhueta não tampa altar, fonte nem baú.
	for y in range(floori((p.y - (100.0 if tall else 24.0)) / 32.0), floori((p.y + 24.0) / 32.0) + 1):
		for x in range(floori((p.x - reach) / 32.0), floori((p.x + reach) / 32.0) + 1):
			if Gen.special_at(x, y) >= 0 or Gen.chest_at(x, y, 4.0) >= 0:
				return false
	return true


## Os três trilhos para o piso, em px de arte: de onde sai (xy) e onde para (zw).
static func rails() -> PackedVector4Array:
	var out := PackedVector4Array()
	for i in SeafoamLayout.ROCK_FROM.size():
		var a := SeafoamLayout.ROCK_FROM[i] * 0.5
		var b := SeafoamLayout.ROCK_TO[i] * 0.5
		out.append(Vector4(a.x, a.y, b.x, b.y))
	return out


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
