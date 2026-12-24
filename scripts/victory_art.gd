class_name VictoryArt
extends RefCounted

## Desenho da Estrada Vitória (plano 2026-12-22-kanto-mapas-secretos, S4v): onde ficam as peças, as bases sólidas delas e o que o
## piso (shaders/terrain_victory.gdshaderinc) precisa saber de cada tile além do VictoryLayout. Só arte e base das peças.
## A cena: a via por onde todo desafiante subiu. Os oito marcos das insígnias, estátuas de treinadores e estandartes da Liga
## acompanham a pedra clara; as marcas de batalha e as oferendas são de quem passou. O pano da Liga é a única cor fria.
## Cada salão é um grau da subida (cinza, ferrugem, carvão), e cada canto dele tem um motivo só: ver os títulos em PLACED. O que é
## riscado no chão (quadra, trilha das carroças, asas queimadas, clarões do céu) fica no shader do piso.

const ART := preload("res://assets/maps/victory.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_victory.gd), na grade de 4 colunas. De LOW em diante são de chão ou encostadas na parede das
## salas: sem volume, sem base. BRAZIER ocupa três células (os quadros do fogo).
enum Piece { TRAINER, TRAINER_BROKEN, STANDARD, STANDARD_TORN, BRAZIER, BRAZIER_2, BRAZIER_3, STELE,
	SHORING, CRAG, CRAG_B, BOULDERS, TRAINER_B,
	TENT, DUMMY, CART, SIGNPOST, BLOCK, COLUMN, OBSIDIAN, OBSIDIAN_B, MELTED, PLUME, PERCH, ASH_POLE, PLAQUES,
	RUBBLE, OFFERINGS, CLAWS, SCORCH, CRATER, FALLEN_BANNER, HEAD, BEAMS, VENT, CHIPS, FOSSIL_A, FOSSIL_B, DRUM, WEIGHTS,
	CAMPFIRE, BEDROLL, TOOLS, PLUME_LOW, CAPITAL, WHEEL, SLAG, SCREE, TALONS, FORGE, ANVIL, JARS, SKULL }
const LOW := Piece.RUBBLE
## Pé (px de mundo) e peça. Os patamares da via vêm a cada 192 px; estátuas e estandartes ficam neles, aos pares.
const PLACED: Array[Vector3i] = [
	# Chegada: a guarda de estandartes ao sul e o primeiro par de estátuas ao norte. Uma delas caiu.
	Vector3i(-140, 176, Piece.STANDARD), Vector3i(142, 180, Piece.STANDARD_TORN), Vector3i(214, 206, Piece.FALLEN_BANNER),
	Vector3i(-152, -204, Piece.TRAINER), Vector3i(152, -204, Piece.TRAINER_BROKEN), Vector3i(216, -166, Piece.HEAD), Vector3i(-196, -174, Piece.OFFERINGS),
	Vector3i(118, -30, Piece.STELE), Vector3i(-250, 40, Piece.CRATER), Vector3i(24, -132, Piece.SCORCH), Vector3i(-30, 250, Piece.CLAWS),
	Vector3i(-470, 150, Piece.CRAG), Vector3i(-400, 196, Piece.RUBBLE), Vector3i(590, 300, Piece.CRAG_B), Vector3i(530, 316, Piece.RUBBLE),
	Vector3i(-620, -170, Piece.CRAG_B), Vector3i(560, -210, Piece.CRAG), Vector3i(640, -176, Piece.RUBBLE),
	# Bifurcação: o fogo na cunha dos dois lados; o tronco velho segue sozinho, com entulho em cima.
	Vector3i(-122, -430, Piece.BRAZIER), Vector3i(122, -430, Piece.BRAZIER), Vector3i(50, -560, Piece.RUBBLE), Vector3i(-40, -692, Piece.CLAWS),
	Vector3i(-288, -580, Piece.SHORING), Vector3i(-190, -586, Piece.BEAMS), Vector3i(404, -424, Piece.BOULDERS), Vector3i(212, -520, Piece.RUBBLE),
	Vector3i(-430, -430, Piece.STELE), Vector3i(-520, -474, Piece.OFFERINGS), Vector3i(300, -330, Piece.SCORCH),
	Vector3i(-14, -948, Piece.CHIPS), Vector3i(-84, -876, Piece.RUBBLE),
	# Frente das portas: fogo dos dois lados, bem fora do caminho.
	Vector3i(-780, -784, Piece.BRAZIER), Vector3i(-500, -784, Piece.BRAZIER), Vector3i(500, -784, Piece.BRAZIER), Vector3i(780, -784, Piece.BRAZIER),
	Vector3i(-880, -640, Piece.TRAINER_B), Vector3i(-820, -616, Piece.OFFERINGS), Vector3i(-384, -690, Piece.STANDARD), Vector3i(440, -700, Piece.STANDARD),
	Vector3i(880, -640, Piece.TRAINER), Vector3i(930, -612, Piece.OFFERINGS), Vector3i(700, -650, Piece.CRATER), Vector3i(-660, -700, Piece.CLAWS),
	# Salas: encostadas na parede do norte, dos dois lados da saída.
	Vector3i(-798, -1467, Piece.FOSSIL_A), Vector3i(-482, -1467, Piece.FOSSIL_B), Vector3i(482, -1467, Piece.DRUM), Vector3i(798, -1467, Piece.WEIGHTS),
	# Segundo salão: a mesma via, mais quente. O pano está chamuscado e o chão abre.
	Vector3i(-732, -1736, Piece.STANDARD_TORN), Vector3i(-548, -1736, Piece.STANDARD_TORN), Vector3i(548, -1736, Piece.STANDARD_TORN), Vector3i(732, -1736, Piece.STANDARD_TORN),
	Vector3i(-420, -2130, Piece.TRAINER_BROKEN), Vector3i(-352, -2100, Piece.HEAD), Vector3i(420, -2130, Piece.TRAINER_B), Vector3i(-440, -1830, Piece.VENT),
	Vector3i(430, -1836, Piece.VENT), Vector3i(60, -1880, Piece.VENT), Vector3i(-120, -1990, Piece.CRAG_B), Vector3i(780, -2040, Piece.CRAG), Vector3i(700, -2010, Piece.VENT),
	Vector3i(-96, -2260, Piece.STELE), Vector3i(250, -1900, Piece.SCORCH), Vector3i(-820, -2010, Piece.BOULDERS),
	# --- Primeiro salão, fora da via. A entrada que desabou: as duas colunas do portal e o que caiu dele.
	Vector3i(-160, 600, Piece.COLUMN), Vector3i(160, 612, Piece.COLUMN), Vector3i(262, 640, Piece.CAPITAL), Vector3i(-40, 640, Piece.RUBBLE), Vector3i(-250, 590, Piece.FALLEN_BANNER),
	# Acampamento, a sudoeste: quem ia tentar de novo de manhã.
	Vector3i(-720, 268, Piece.TENT), Vector3i(-500, 410, Piece.TENT), Vector3i(-566, 316, Piece.CAMPFIRE), Vector3i(-480, 290, Piece.BEDROLL), Vector3i(-780, 330, Piece.OFFERINGS),
	# Quadra de treino, a sudeste (os riscos são do piso).
	Vector3i(784, 306, Piece.STANDARD), Vector3i(1130, 400, Piece.DUMMY), Vector3i(1140, 520, Piece.DUMMY), Vector3i(900, 520, Piece.CRATER), Vector3i(660, 420, Piece.SCORCH), Vector3i(720, 560, Piece.CLAWS),
	# Memorial, a noroeste: as lápides dos que não passaram, com velas.
	Vector3i(-1140, -430, Piece.PLAQUES), Vector3i(-980, -430, Piece.PLAQUES), Vector3i(-1060, -306, Piece.PLAQUES), Vector3i(-1060, -390, Piece.OFFERINGS), Vector3i(-960, -300, Piece.OFFERINGS),
	Vector3i(-1210, -262, Piece.STANDARD_TORN),
	# Dentes de ardósia, a nordeste.
	Vector3i(1110, -400, Piece.CRAG), Vector3i(960, -290, Piece.CRAG_B), Vector3i(1050, -300, Piece.SCREE), Vector3i(1180, -330, Piece.SCREE),
	# Escoras, a leste: seguraram o teto aqui.
	Vector3i(930, -70, Piece.SHORING), Vector3i(850, -20, Piece.BEAMS), Vector3i(1010, 0, Piece.RUBBLE),
	Vector3i(-930, 640, Piece.BOULDERS), Vector3i(-850, 670, Piece.SCREE), Vector3i(800, 700, Piece.CRAG_B), Vector3i(870, 730, Piece.SCREE),
	# --- Segundo salão. Ateliê do escultor, a sudoeste: a próxima estátua nunca saiu do bloco.
	Vector3i(-1030, -2230, Piece.BLOCK), Vector3i(-850, -2280, Piece.BLOCK), Vector3i(-940, -2190, Piece.TOOLS), Vector3i(-1110, -2180, Piece.HEAD), Vector3i(-1060, -2340, Piece.TOOLS),
	# Campo dos estandartes, a oeste: a última batalha antes da crista.
	Vector3i(-1160, -2640, Piece.STANDARD_TORN), Vector3i(-1010, -2700, Piece.STANDARD_TORN), Vector3i(-850, -2630, Piece.STANDARD_TORN), Vector3i(-1080, -2590, Piece.SCORCH),
	Vector3i(-940, -2580, Piece.CRATER), Vector3i(-760, -2700, Piece.FALLEN_BANNER), Vector3i(-1100, -2740, Piece.CLAWS),
	# A escolha: a placa na bifurcação, as colunas que marcam a fenda e a carroça que não deu a volta.
	Vector3i(170, -2640, Piece.SIGNPOST), Vector3i(-150, -2806, Piece.COLUMN), Vector3i(176, -2806, Piece.COLUMN), Vector3i(-230, -2770, Piece.CAPITAL),
	Vector3i(1150, -2700, Piece.CART), Vector3i(1070, -2640, Piece.WHEEL), Vector3i(690, -2560, Piece.STANDARD_TORN), Vector3i(700, -2740, Piece.BEAMS),
	# Mirante, a leste: rocha e um marco sozinho.
	Vector3i(1090, -2330, Piece.CRAG), Vector3i(960, -2290, Piece.CRAG_B), Vector3i(1030, -2240, Piece.SCREE), Vector3i(860, -2360, Piece.STELE), Vector3i(790, -2330, Piece.OFFERINGS),
	# Passada a crista: a primeira obsidiana e a primeira estátua que o calor venceu.
	Vector3i(-1060, -3190, Piece.OBSIDIAN_B), Vector3i(-820, -3330, Piece.OBSIDIAN_B), Vector3i(-840, -3190, Piece.SLAG), Vector3i(-540, -3160, Piece.MELTED), Vector3i(-450, -3120, Piece.SCREE),
	Vector3i(300, -3230, Piece.COLUMN), Vector3i(390, -3190, Piece.CAPITAL), Vector3i(430, -3330, Piece.CRATER), Vector3i(-250, -3340, Piece.VENT), Vector3i(1080, -3480, Piece.BOULDERS),
	# Frente do segundo portão.
	Vector3i(-780, -3530, Piece.BRAZIER), Vector3i(-500, -3530, Piece.BRAZIER), Vector3i(500, -3530, Piece.BRAZIER), Vector3i(770, -3500, Piece.BRAZIER),
	Vector3i(-960, -3470, Piece.TRAINER_B), Vector3i(-1040, -3440, Piece.OFFERINGS), Vector3i(-384, -3430, Piece.STANDARD_TORN), Vector3i(420, -3430, Piece.STANDARD_TORN), Vector3i(-200, -3480, Piece.TRAINER_BROKEN),
	# Salas do Fogo e da Terra.
	Vector3i(-798, -4219, Piece.FORGE), Vector3i(-482, -4219, Piece.ANVIL), Vector3i(482, -4219, Piece.JARS), Vector3i(798, -4219, Piece.SKULL),
	# --- Terceiro salão: o alto. As hastes queimadas de um lado e do outro de cada chegada.
	Vector3i(-732, -4488, Piece.ASH_POLE), Vector3i(548, -4488, Piece.ASH_POLE), Vector3i(732, -4488, Piece.ASH_POLE),
	Vector3i(-280, -4840, Piece.MELTED), Vector3i(230, -4740, Piece.TRAINER_BROKEN), Vector3i(130, -4870, Piece.TALONS),
	# Lago do sudeste e a obsidiana em volta.
	Vector3i(720, -4960, Piece.OBSIDIAN), Vector3i(690, -4890, Piece.SLAG), Vector3i(760, -5200, Piece.OBSIDIAN_B), Vector3i(850, -5170, Piece.SLAG), Vector3i(1000, -4950, Piece.PLUME_LOW),
	Vector3i(1010, -5170, Piece.PLUME), Vector3i(1090, -5130, Piece.TALONS),
	# Campo de cinza, a sudoeste: a guarda que ficou.
	Vector3i(-900, -4830, Piece.ASH_POLE), Vector3i(-760, -4900, Piece.ASH_POLE), Vector3i(-1010, -4940, Piece.ASH_POLE), Vector3i(-880, -4720, Piece.TRAINER_BROKEN), Vector3i(-810, -4690, Piece.HEAD),
	Vector3i(-620, -4960, Piece.PLUME_LOW), Vector3i(-930, -5150, Piece.OBSIDIAN), Vector3i(-1000, -5090, Piece.SLAG),
	# O pouso: as asas queimadas no chão, os poleiros dos dois lados e as penas que ele largou.
	Vector3i(-390, -5560, Piece.PLUME), Vector3i(400, -5500, Piece.PLUME), Vector3i(-440, -6060, Piece.PERCH), Vector3i(440, -5990, Piece.PERCH), Vector3i(340, -5930, Piece.PLUME_LOW), Vector3i(-360, -6010, Piece.TALONS),
	Vector3i(-20, -5410, Piece.TALONS), Vector3i(-330, -5490, Piece.SCREE),
	# A via acaba na lava do norte, entre as últimas colunas.
	Vector3i(-160, -6060, Piece.COLUMN), Vector3i(180, -6050, Piece.COLUMN), Vector3i(-250, -6100, Piece.CAPITAL), Vector3i(260, -6090, Piece.SLAG), Vector3i(270, -5250, Piece.MELTED),
	# Margens de leste e de oeste.
	Vector3i(-1020, -5720, Piece.OBSIDIAN), Vector3i(-960, -5650, Piece.SLAG), Vector3i(-800, -6130, Piece.OBSIDIAN_B), Vector3i(-800, -5560, Piece.PLUME_LOW),
	Vector3i(850, -6040, Piece.OBSIDIAN), Vector3i(780, -5980, Piece.SLAG), Vector3i(960, -5720, Piece.OBSIDIAN_B), Vector3i(660, -5720, Piece.MELTED),
]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.TRAINER, -16, 15), Vector3(Piece.TRAINER, 14, 15),
	Vector3(Piece.TRAINER_B, -16, 15), Vector3(Piece.TRAINER_B, 14, 15),
	Vector3(Piece.TRAINER_BROKEN, -16, 15), Vector3(Piece.TRAINER_BROKEN, 14, 15),
	Vector3(Piece.STANDARD, 0, 12), Vector3(Piece.STANDARD_TORN, 0, 12), Vector3(Piece.BRAZIER, 0, 15), Vector3(Piece.STELE, 0, 15),
	Vector3(Piece.SHORING, -52, 9), Vector3(Piece.SHORING, 50, 9),
	Vector3(Piece.CRAG, -44, 13), Vector3(Piece.CRAG, -20, 17), Vector3(Piece.CRAG, 10, 19), Vector3(Piece.CRAG, 42, 14),
	Vector3(Piece.CRAG_B, -14, 15), Vector3(Piece.CRAG_B, 12, 15),
	Vector3(Piece.BOULDERS, -36, 14), Vector3(Piece.BOULDERS, -6, 18), Vector3(Piece.BOULDERS, 28, 16),
	Vector3(Piece.TENT, -52, 13), Vector3(Piece.TENT, -26, 15), Vector3(Piece.TENT, 4, 16), Vector3(Piece.TENT, 34, 13),
	Vector3(Piece.DUMMY, 0, 12), Vector3(Piece.SIGNPOST, 0, 11), Vector3(Piece.ASH_POLE, 0, 11), Vector3(Piece.PLUME, -4, 10),
	Vector3(Piece.CART, -44, 14), Vector3(Piece.CART, -16, 16), Vector3(Piece.CART, 14, 15), Vector3(Piece.CART, 42, 12),
	Vector3(Piece.BLOCK, -24, 15), Vector3(Piece.BLOCK, 0, 16), Vector3(Piece.BLOCK, 26, 15), Vector3(Piece.COLUMN, -10, 14), Vector3(Piece.COLUMN, 10, 14),
	Vector3(Piece.OBSIDIAN, -44, 12), Vector3(Piece.OBSIDIAN, -18, 16), Vector3(Piece.OBSIDIAN, 12, 18), Vector3(Piece.OBSIDIAN, 42, 13),
	Vector3(Piece.OBSIDIAN_B, -12, 14), Vector3(Piece.OBSIDIAN_B, 10, 14), Vector3(Piece.MELTED, -16, 15), Vector3(Piece.MELTED, 14, 15),
	Vector3(Piece.PERCH, -14, 15), Vector3(Piece.PERCH, 14, 15),
	Vector3(Piece.PLAQUES, -52, 13), Vector3(Piece.PLAQUES, -28, 12), Vector3(Piece.PLAQUES, -4, 13), Vector3(Piece.PLAQUES, 20, 12), Vector3(Piece.PLAQUES, 44, 13),
]
const BASE_Y := -4.0
const LIGHT_LIFT := 74.0 ## px do pé ao fogo do braseiro (luz da escuridão)

## Salas cujo interior já se vê: até a porta abrir, a montanha parece maciça.
static var shown := PackedByteArray([0, 0, 0, 0, 0])
static var _by_tile: Dictionary = {}


static func begin() -> void:
	shown = PackedByteArray([0, 0, 0, 0, 0])


## Sala do tile, com as passagens dela (−1: nenhuma).
static func room_of(tx: int, ty: int) -> int:
	# Quase todo tile fica fora das duas faixas de rocha: sai sem olhar sala por sala.
	var band := ty - VictoryLayout.GATE_Y[0 if ty > VictoryLayout.GATE_Y[1] else 1]
	if band >= 0 or band < -VictoryLayout.BAND:
		return -1
	for r in VictoryLayout.ROOM_X.size():
		var c := VictoryLayout.center(r)
		var hf := VictoryLayout.half(r)
		var dx := tx - c.x
		if absi(dx) <= hf.x and absi(ty - c.y) <= hf.y:
			return r
		var dy := ty - VictoryLayout.GATE_Y[VictoryLayout.ROOM_GATE[r]]
		if dx >= -VictoryLayout.PASS and dx < VictoryLayout.PASS and dy < 0 and dy >= -VictoryLayout.BAND and (r != VictoryLayout.SECRET or ty > c.y):
			return r
	return -1


## A sala ainda não se vê: o chão dela é desenhado como rocha. O recuo diante das portas do sul fica à mostra.
static func unseen(tx: int, ty: int) -> bool:
	var r := room_of(tx, ty)
	return r >= 0 and shown[r] == 0 and ty <= VictoryLayout.GATE_Y[VictoryLayout.ROOM_GATE[r]] + VictoryLayout.SOUTH_DOOR.y


static func room_rect(r: int) -> Rect2i:
	var c := VictoryLayout.center(r)
	var hf := VictoryLayout.half(r)
	var top := VictoryLayout.GATE_Y[VictoryLayout.ROOM_GATE[r]] - VictoryLayout.BAND
	return Rect2i(c.x - hf.x, top, hf.x * 2 + 1, VictoryLayout.BAND)


## Canal A de map_tex: bit 0 entulho.
static func mark(tx: int, ty: int) -> int:
	if ty < VictoryLayout.buried:
		return 0
	if room_of(tx, ty) >= 0:
		return 1
	for h in VictoryLayout.HALLS:
		if h.has_point(Vector2i(tx, ty)):
			return 1
	return 0


## Peças com o pé neste tile (nada sob o entulho nem em sala que ainda não se vê), no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		for p in PLACED:
			var t := Vector2i(p.x >> 5, p.y >> 5)
			if not _by_tile.has(t):
				_by_tile[t] = []
			(_by_tile[t] as Array).append(p)
	var here: Array = _by_tile.get(Vector2i(tx, ty), [])
	if here.is_empty() or ty >= VictoryLayout.buried or unseen(tx, ty):
		return
	for p: Vector3i in here:
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
