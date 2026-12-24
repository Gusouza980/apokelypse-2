class_name SproutArt
extends RefCounted

## Desenho da Torre Sprout (plano docs/plans/2026-12-24-johto.md, J1): onde ficam as peças, as bases sólidas delas e o que o piso
## (shaders/terrain_sprout.gdshaderinc) precisa saber de cada tile além do SproutLayout: a zona e a claridade das lanternas.
## A cena: um andar inteiro da torre em volta do pilar vivo. Ao norte o oratório; nos cantos, a sala do incenso (noroeste), o
## tatame de treino (nordeste), a sala que as raízes tomaram (sudoeste) e a dos sutras (sudeste). Só arte e base das peças.

const ART := preload("res://assets/maps/sprout.png")
const CELL := Vector2(96, 80) ## px de arte; pé em FOOT
const FOOT := Vector2(48, 58)
## Peças do atlas (tools/paint_sprout.gd), na grade de 4 colunas. De LOW em diante são de chão: sem volume, sem base. BELL ocupa
## três células (parado e pendendo para cada lado). BELL_LOOSE a OWL_LOOSE são as peças soltas (SproutLoose), nunca em PLACED.
enum Piece { BEAM, BEAM_VINE, BELL, BELL_L, BELL_R, ANDON, ALTAR, SCREEN, MONK, ROOTS, SHRINE, TAIKO,
	BELL_LOOSE, BARREL_LOOSE, OWL_LOOSE, PILLAR_FOOT,
	CUSHIONS, ASH_BOWL, SPROUTS, BOARDS, LANTERN_LOW, SCROLLS, TEA, TALISMANS, MAT, LEAVES, SUTRAS, ROPE }
const LOW := Piece.CUSHIONS
## Pé (px de mundo) e peça.
const PLACED: Array[Vector3i] = [
	Vector3i(0, -224, Piece.PILLAR_FOOT),
	# Os sinos em volta do pilar e os das paredes: os do lado para onde o piso vai pender tocam.
	Vector3i(268, -214, Piece.BELL), Vector3i(-268, -214, Piece.BELL), Vector3i(0, -452, Piece.BELL),
	Vector3i(-150, 118, Piece.BELL), Vector3i(150, 118, Piece.BELL),
	Vector3i(1196, -212, Piece.BELL), Vector3i(-1196, -212, Piece.BELL), Vector3i(300, -1100, Piece.BELL), Vector3i(-300, -1100, Piece.BELL),
	Vector3i(300, 676, Piece.BELL), Vector3i(-300, 676, Piece.BELL),
	# Vigas: em volta do pilar, na entrada de cada ponte e em malha pelo salão.
	Vector3i(-300, -430, Piece.BEAM), Vector3i(300, -430, Piece.BEAM_VINE), Vector3i(-310, -6, Piece.BEAM_VINE), Vector3i(310, -6, Piece.BEAM),
	Vector3i(-130, -690, Piece.BEAM), Vector3i(162, -690, Piece.BEAM), Vector3i(-140, 262, Piece.BEAM_VINE), Vector3i(172, 262, Piece.BEAM),
	Vector3i(-660, -330, Piece.BEAM), Vector3i(-660, -72, Piece.BEAM_VINE), Vector3i(660, -330, Piece.BEAM), Vector3i(660, -72, Piece.BEAM),
	Vector3i(-480, -520, Piece.BEAM_VINE), Vector3i(480, -520, Piece.BEAM), Vector3i(-440, 300, Piece.BEAM_VINE), Vector3i(440, 300, Piece.BEAM),
	Vector3i(-420, 560, Piece.BEAM), Vector3i(420, 560, Piece.BEAM), Vector3i(-400, -880, Piece.BEAM), Vector3i(400, -880, Piece.BEAM),
	Vector3i(-1180, -440, Piece.BEAM), Vector3i(1180, -440, Piece.BEAM), Vector3i(-1180, 70, Piece.BEAM_VINE), Vector3i(1180, 70, Piece.BEAM),
	Vector3i(-760, -820, Piece.BEAM), Vector3i(-1070, -930, Piece.BEAM), Vector3i(760, -820, Piece.BEAM), Vector3i(1080, -930, Piece.BEAM),
	Vector3i(-760, 420, Piece.BEAM_VINE), Vector3i(-1060, 560, Piece.BEAM_VINE), Vector3i(760, 420, Piece.BEAM), Vector3i(1060, 560, Piece.BEAM),
	# Chegada: lanternas, almofadas de quem esperava e os brotos que já entraram.
	Vector3i(-96, 196, Piece.ANDON), Vector3i(110, 196, Piece.ANDON), Vector3i(-216, 40, Piece.CUSHIONS), Vector3i(214, 30, Piece.TEA),
	Vector3i(120, -60, Piece.SPROUTS), Vector3i(-118, -70, Piece.LEAVES), Vector3i(-36, 210, Piece.LEAVES),
	Vector3i(-150, -330, Piece.TALISMANS), Vector3i(140, -350, Piece.SPROUTS), Vector3i(170, -130, Piece.ROPE),
	# Norte: o oratório, com os monges de pedra dos dois lados.
	Vector3i(0, -1104, Piece.SHRINE), Vector3i(-124, -1108, Piece.MONK), Vector3i(124, -1108, Piece.MONK),
	Vector3i(-210, -1000, Piece.ANDON), Vector3i(228, -1000, Piece.ANDON), Vector3i(-440, -1090, Piece.ALTAR), Vector3i(440, -1090, Piece.ALTAR),
	Vector3i(-300, -780, Piece.MAT), Vector3i(300, -770, Piece.SCROLLS), Vector3i(-220, -610, Piece.ANDON), Vector3i(236, -610, Piece.ANDON),
	Vector3i(20, -620, Piece.TALISMANS),
	# Sala do incenso (noroeste).
	Vector3i(-920, -1096, Piece.ALTAR), Vector3i(-1090, -1100, Piece.MONK), Vector3i(-740, -1100, Piece.MONK), Vector3i(-1010, -1030, Piece.ANDON),
	Vector3i(-830, -1030, Piece.ANDON), Vector3i(-920, -960, Piece.CUSHIONS), Vector3i(-920, -870, Piece.CUSHIONS), Vector3i(-1190, -1010, Piece.ASH_BOWL),
	Vector3i(-1190, -760, Piece.ALTAR), Vector3i(-660, -960, Piece.ASH_BOWL), Vector3i(-1120, -720, Piece.TALISMANS), Vector3i(-640, -740, Piece.ANDON),
	# Tatame de treino (nordeste).
	Vector3i(920, -1096, Piece.TAIKO), Vector3i(740, -1104, Piece.SCREEN), Vector3i(1100, -1104, Piece.SCREEN), Vector3i(640, -990, Piece.ANDON),
	Vector3i(1210, -990, Piece.ANDON), Vector3i(930, -760, Piece.CUSHIONS), Vector3i(1200, -760, Piece.MAT), Vector3i(620, -760, Piece.TEA),
	Vector3i(920, -950, Piece.ROPE),
	# Sala das raízes (sudoeste).
	Vector3i(-920, 300, Piece.LEAVES), Vector3i(-1130, 380, Piece.ROOTS), Vector3i(-900, 520, Piece.ROOTS), Vector3i(-680, 640, Piece.ROOTS),
	Vector3i(-1180, 690, Piece.ROOTS), Vector3i(-1010, 680, Piece.SPROUTS), Vector3i(-820, 660, Piece.LEAVES), Vector3i(-650, 330, Piece.BOARDS),
	Vector3i(-1220, 530, Piece.SPROUTS), Vector3i(-640, 500, Piece.SPROUTS), Vector3i(-840, 400, Piece.ANDON),
	# Sala dos sutras (sudeste).
	Vector3i(700, 340, Piece.SUTRAS), Vector3i(1180, 330, Piece.SCREEN), Vector3i(1200, 460, Piece.SUTRAS), Vector3i(900, 470, Piece.SCROLLS),
	Vector3i(660, 640, Piece.SCREEN), Vector3i(1130, 690, Piece.SHRINE), Vector3i(890, 640, Piece.ANDON), Vector3i(980, 340, Piece.ANDON),
	Vector3i(1210, 600, Piece.SCROLLS), Vector3i(780, 560, Piece.SUTRAS), Vector3i(920, 700, Piece.TEA),
	# Sul: a escada por onde se chega ficou para trás das lanternas.
	Vector3i(-160, 690, Piece.ANDON), Vector3i(176, 690, Piece.ANDON), Vector3i(-480, 690, Piece.MONK), Vector3i(480, 690, Piece.MONK),
	Vector3i(10, 672, Piece.MAT), Vector3i(-330, 440, Piece.BOARDS), Vector3i(330, 450, Piece.LANTERN_LOW),
	# Corredores de leste e oeste, junto dos rombos.
	Vector3i(-560, -200, Piece.ANDON), Vector3i(560, -200, Piece.ANDON), Vector3i(-820, -470, Piece.BOARDS), Vector3i(860, -470, Piece.LANTERN_LOW),
	Vector3i(-860, 60, Piece.SPROUTS), Vector3i(860, 60, Piece.BOARDS), Vector3i(-1180, -80, Piece.ANDON), Vector3i(1180, -80, Piece.ANDON),
	Vector3i(-1000, -500, Piece.ROOTS), Vector3i(1010, -500, Piece.TALISMANS), Vector3i(-540, 80, Piece.ROOTS), Vector3i(540, 90, Piece.CUSHIONS),
	Vector3i(-500, -330, Piece.LEAVES), Vector3i(500, -120, Piece.LEAVES),
	Vector3i(-1000, 110, Piece.LEAVES), Vector3i(1000, 120, Piece.ROPE)]
## Bases sólidas: peça, x relativo ao pé, raio. O y é BASE_Y acima do pé.
const BASES: Array[Vector3] = [
	Vector3(Piece.BEAM, 0, 21), Vector3(Piece.BEAM_VINE, 0, 21), Vector3(Piece.BELL, -48, 14), Vector3(Piece.BELL, -24, 10), Vector3(Piece.BELL, 0, 13),
	Vector3(Piece.BELL, 24, 10), Vector3(Piece.BELL, 48, 14), Vector3(Piece.ANDON, 0, 14),
	Vector3(Piece.ALTAR, -50, 16), Vector3(Piece.ALTAR, -20, 18), Vector3(Piece.ALTAR, 16, 18), Vector3(Piece.ALTAR, 48, 16),
	Vector3(Piece.SCREEN, -68, 13), Vector3(Piece.SCREEN, -42, 14), Vector3(Piece.SCREEN, -14, 14), Vector3(Piece.SCREEN, 14, 14), Vector3(Piece.SCREEN, 42, 14), Vector3(Piece.SCREEN, 68, 13),
	Vector3(Piece.MONK, -10, 18), Vector3(Piece.MONK, 12, 18), Vector3(Piece.ROOTS, -68, 12), Vector3(Piece.ROOTS, -40, 14), Vector3(Piece.ROOTS, -12, 15),
	Vector3(Piece.ROOTS, 16, 15), Vector3(Piece.ROOTS, 44, 15), Vector3(Piece.ROOTS, 70, 12), Vector3(Piece.SHRINE, -36, 17), Vector3(Piece.SHRINE, -10, 19), Vector3(Piece.SHRINE, 14, 19), Vector3(Piece.SHRINE, 38, 17),
	Vector3(Piece.TAIKO, -26, 15), Vector3(Piece.TAIKO, 0, 17), Vector3(Piece.TAIKO, 26, 15),
	Vector3(Piece.PILLAR_FOOT, -50, 17), Vector3(Piece.PILLAR_FOOT, -26, 23), Vector3(Piece.PILLAR_FOOT, 0, 24), Vector3(Piece.PILLAR_FOOT, 26, 23), Vector3(Piece.PILLAR_FOOT, 50, 17)]
const BASE_Y := -6.0
const LIGHT_LIFT := 50.0 ## px do pé à folha da lanterna
const LIGHT_R := 210.0 ## alcance da lanterna no piso, em px
## Tatames (tiles): a sala de treino, a fileira diante do altar, o patamar do oratório e o canto dos sutras.
const MATS: Array[Rect2i] = [Rect2i(20, -33, 18, 10), Rect2i(-36, -31, 14, 6), Rect2i(-13, -34, 6, 4), Rect2i(8, -34, 6, 4), Rect2i(24, 12, 8, 6)]

static var _by_tile: Dictionary = {}
static var _lamps := PackedVector2Array()


static func _sort() -> void:
	for p in PLACED:
		var t := Vector2i(p.x >> 5, p.y >> 5)
		if not _by_tile.has(t):
			_by_tile[t] = []
		(_by_tile[t] as Array).append(p)
		if p.z == Piece.ANDON:
			_lamps.append(Vector2(p.x, p.y))


## Peças com o pé neste tile, no formato de SceneryDeco.tile: z = a célula grande `first` + peça / 256.
static func pieces(tx: int, ty: int, first: int, spots: Array[Vector3]) -> void:
	if _by_tile.is_empty():
		_sort()
	for p: Vector3i in _by_tile.get(Vector2i(tx, ty), []):
		spots.append(Vector3(p.x, p.y, first + p.z / 256.0))


## Canal B de map_tex: 1 no tatame.
static func zone(tx: int, ty: int) -> int:
	for m in MATS:
		if m.has_point(Vector2i(tx, ty)):
			return 1
	return 0


## Canal A de map_tex: claridade das lanternas no centro do tile.
static func light(tx: int, ty: int) -> int:
	if _by_tile.is_empty():
		_sort()
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 16)
	var sum := 0.0
	for l in _lamps:
		var d := l.distance_to(at)
		if d < LIGHT_R:
			sum += 1.0 - d / LIGHT_R
	return int(minf(1.0, sum) * 255.0)


## Tile sem lugar para baú ou altar sorteado: perto de peça, do pilar ou de um rombo.
static func taken(tx: int, ty: int) -> bool:
	if not SproutLayout.HALL.grow(-2).has_point(Vector2i(tx, ty)):
		return true
	for g in SproutLayout.GAPS:
		if g.grow(2).has_point(Vector2i(tx, ty)):
			return true
	var at := Vector2(tx, ty) * 32.0 + Vector2(16, 28)
	for p in PLACED:
		var room := 72.0 if p.z in [Piece.BEAM, Piece.BEAM_VINE, Piece.ANDON] or p.z >= LOW else 118.0
		if at.distance_squared_to(Vector2(p.x, p.y)) < room * room:
			return true
	return false


static func region(piece: int) -> Rect2:
	return Rect2(Vector2(piece % 4, piece / 4) * CELL, CELL)
