extends RefCounted

## A textura R8 é a mesma da copa das árvores. Nestes dois temas sem árvores, um byte
## guarda a altura do pixel acima do pé + 1. Só a silhueta sólida recebe profundidade.
const Deco := preload("res://scripts/scenery_deco.gd")
const Gen := preload("res://scripts/world_gen.gd")
const LEAGUE := preload("res://assets/maps/league_reliefs.png")
const SIZE := Vector2i(96, 80)
const FOOT := Vector2i(48, 58)
const CELL := 32
const GRID := 256
const MAX_BASES := 1024
var depth: Image
var _codes := Image.create(96, 80, false, Image.FORMAT_R8)
var _masks: Array[Image] = []
var _positions: Array[Vector3] = []
var _near := PackedByteArray()
var _heads := PackedInt32Array()
var _next := PackedInt32Array()
## Por célula, as bases que alcançam um corpo de até REACH px com o centro nela (listas em _touch_id/_touch_next): a pergunta
## da horda ("cabe aqui?") lê uma lista curta, em vez das 9 células em volta. A resposta é a mesma de `resolve`.
const REACH := 16.0
var _touch := PackedInt32Array()
var _touch_id := PackedInt32Array()
var _touch_next := PackedInt32Array()
var centers := PackedVector2Array()
var radii := PackedFloat32Array()
var count := 0
var stage := -1
var sanctuary := false
var suspended := false


## Só as bases sólidas: quem chama carimba a profundidade (Zona Safari, SafariLayout.stamp_depth).
static func bare(target: Image) -> RefCounted:
	return new(target, false, false, true)


## Ilhas Espuma: as peças de SeafoamArt e as três pedras (`guests`).
static func seafoam(target: Image) -> RefCounted:
	return new(target, false, false, false, true)


## Estrada Vitória: as peças de VictoryArt e as fachadas das portas (`gate`).
static func victory(target: Image) -> RefCounted:
	return new(target, false, false, false, false, true)


## `plant`: Usina, com as peças altas do atlas dela e o gerador (a máscara 4).
func _init(target: Image, league: bool, plant := false, bases_only := false, foam_art := false, climb := false) -> void:
	depth = target
	_near.resize(GRID * GRID)
	_heads.resize(GRID * GRID)
	_heads.fill(-1)
	_touch.resize(GRID * GRID)
	_touch.fill(-1)
	_next.resize(MAX_BASES)
	centers.resize(MAX_BASES)
	radii.resize(MAX_BASES)
	if bases_only:
		return
	if climb:
		_gate_codes = Image.create(GATE_FOOT.x * 2, GATE_FOOT.y + 1, false, Image.FORMAT_R8)
		for y in GATE_FOOT.y + 1:
			_gate_codes.fill_rect(Rect2i(0, y, GATE_FOOT.x * 2, 1), Color(float(GATE_FOOT.y + 1 - y) / 255.0, 0, 0))
	for y in FOOT.y + 1:
		_codes.fill_rect(Rect2i(0, y, SIZE.x, 1), Color(float(FOOT.y + 1 - y) / 255.0, 0, 0))
	var atlas := (VictoryArt.ART if climb else SeafoamArt.ART if foam_art else LEAGUE if league else (Deco.PLANT_ART if plant else Deco.CAVE_ART)).get_image()
	# Exclui brilho, reflexos, sombras e o cascalho de chão.
	for i in (VictoryArt.LOW if climb else SeafoamArt.LOW if foam_art else 16 if league else (PlantLayout.LOW if plant else 12)):
		var mask := atlas.get_region(Rect2i(Vector2i(i % 4, i / 4) * SIZE, SIZE))
		for y in SIZE.y:
			for x in SIZE.x:
				if y > FOOT.y or mask.get_pixel(x, y).a < 0.78:
					mask.set_pixel(x, y, Color.TRANSPARENT)
		_masks.append(mask)
		var mirrored := mask.duplicate() as Image
		mirrored.flip_x()
		_masks.append(mirrored)


func _reset() -> void:
	depth.fill(Color.BLACK)
	_positions.clear()
	_clear_bases()


func _clear_bases() -> void:
	_near.fill(0)
	_heads.fill(-1)
	_touch.fill(-1)
	_touch_id.clear()
	_touch_next.clear()
	count = 0


func cave(buf: PackedFloat32Array) -> void:
	_reset()
	for i in range(0, buf.size(), Deco.INSTANCE_FLOATS):
		var column := int(buf[i + 8]) - Deco.SPIRE
		if column < 0 or column > 3:
			continue
		var at := Vector2(buf[i + 10], buf[i + 11])
		var variant := int(buf[i + 9])
		var flip := variant >= 2
		var index := (variant % 2) * 4 + column
		_positions.append(Vector3(at.x, at.y, index * 2 + int(flip)))
		if column == 0 or column == 3:
			_base(at, 18.0 if column == 0 else 15.0)
	_finish()


## Usina: as peças de PlantLayout, com várias bases ao longo do bloco de concreto. `guests` são os geradores de pé: o
## desenho e o obstáculo são do nó, aqui entra só a silhueta que encobre quem passa por trás.
var guests := PackedVector2Array()
const GUEST_MASK := 4


func plant(buf: PackedFloat32Array) -> void:
	_reset()
	for i in range(0, buf.size(), Deco.INSTANCE_FLOATS):
		if int(buf[i + 8]) != Deco.SPIRE:
			continue
		var piece := int(buf[i + 9]) & 31
		if piece >= PlantLayout.LOW:
			continue
		var at := Vector2(buf[i + 10], buf[i + 11])
		_positions.append(Vector3(at.x, at.y, piece * 2))
		var span := PlantLayout.bases_of(piece)
		for k in range(span.x, span.y):
			_base(at + Vector2(PlantLayout.BASES[k].y, PlantLayout.BASE_Y), PlantLayout.BASES[k].z)
	for g in guests:
		_positions.append(Vector3(g.x, g.y, GUEST_MASK * 2))
	_finish()


## Ilhas Espuma: peças altas de SeafoamArt e as pedras, que só entram com a janela em cima delas (as texturas dão a volta).
func foam(buf: PackedFloat32Array, area: Rect2) -> void:
	_reset()
	for i in range(0, buf.size(), Deco.INSTANCE_FLOATS):
		if int(buf[i + 8]) != Deco.SPIRE:
			continue
		var piece := int(buf[i + 9])
		if piece >= SeafoamArt.LOW:
			continue
		var at := Vector2(buf[i + 10], buf[i + 11])
		_positions.append(Vector3(at.x, at.y, piece * 2))
		for b in SeafoamArt.BASES:
			if int(b.x) == piece:
				_base(at + Vector2(b.y, SeafoamArt.BASE_Y), b.z)
	for g in guests:
		if area.has_point(g):
			_positions.append(Vector3(g.x, g.y, SeafoamArt.Piece.BOULDER * 2))
	_finish()


## Estrada Vitória: peças altas de VictoryArt e a silhueta das fachadas que estão de pé (`gates`: pé e máscara, em px de arte).
var gates: Dictionary = {} ## pé (px de mundo) -> Image: alfa só onde a fachada encobre
var _gate_codes: Image
const GATE_FOOT := Vector2i(72, 100)


func climb(buf: PackedFloat32Array) -> void:
	_reset()
	for i in range(0, buf.size(), Deco.INSTANCE_FLOATS):
		if int(buf[i + 8]) != Deco.SPIRE:
			continue
		var piece := int(buf[i + 9])
		if piece >= VictoryArt.LOW:
			continue
		var at := Vector2(buf[i + 10], buf[i + 11])
		_positions.append(Vector3(at.x, at.y, piece * 2))
		for b in VictoryArt.BASES:
			if int(b.x) == piece:
				_base(at + Vector2(b.y, VictoryArt.BASE_Y), b.z)
	_finish()


## Carimba as fachadas com o pé dentro da janela.
func stamp_gates(area: Rect2) -> void:
	for foot: Vector2 in gates:
		if area.has_point(foot):
			_blit(gates[foot], _gate_codes, Vector2i(foot * 0.5) - GATE_FOOT)


## Leva a silhueta da pedra `i` para `at` sem refazer o campo: apaga o retângulo antigo e carimba o novo. Vale porque nenhuma
## peça alta encosta nos trilhos (tools/check_seafoam_layout.gd). true quando algo mudou na textura.
func move_guest(i: int, at: Vector2, area: Rect2) -> bool:
	while guests.size() <= i:
		guests.append(Vector2.INF)
	var old := guests[i]
	guests[i] = at
	if suspended or sanctuary:
		return false
	if area.has_point(old):
		_stamp(Vector3(old.x, old.y, -1.0))
	if area.has_point(at):
		_stamp(Vector3(at.x, at.y, SeafoamArt.Piece.BOULDER * 2))
	return true


## Troca as bases por `list` (x, y, raio) sem tocar na profundidade.
func fixed(list: PackedVector3Array) -> void:
	_clear_bases()
	for b in list:
		_base(Vector2(b.x, b.y), b.z)


## A mesma grade de 128 × 96 pixels de arte do piso. A tabela alimenta também o shader.
const SPAN := Vector2i(128, 96)
const TABLE := Vector2i(32, 32)
var cells := Image.create(TABLE.x, TABLE.y, false, Image.FORMAT_RGBA8)
var placements := ImageTexture.create_from_image(cells)


func league(area: Rect2) -> void:
	_reset()
	cells.fill(Color.TRANSPARENT)
	if stage < 0:
		return
	var begin := Vector2i((area.position * 0.5 / Vector2(SPAN)).floor())
	var end := Vector2i((area.end * 0.5 / Vector2(SPAN)).ceil())
	for y in range(begin.y, end.y):
		for x in range(begin.x, end.x):
			var roll := PmdHash.unit(x, y, 391 + stage)
			if roll < 0.21:
				continue
			var a := PmdHash.unit(x, y, 136)
			var b := PmdHash.unit(x, y, 453)
			var off := Vector2i(64 + floori((a - 0.5) * 30), 65 + floori((b - 0.5) * 12))
			var anchor := Vector2i(x, y) * SPAN + off
			var local := Vector2i(posmod(anchor.x + 256, 512) - 256, posmod(anchor.y + 192, 384) - 192)
			if local.length_squared() < 130 * 130 or Gen.terrain(anchor.x >> 4, anchor.y >> 4) != Gen.FLOOR:
				continue
			var variant := maxi(2, floori((roll - 0.21) * 5.05))
			if absi(local.y) < 98 and absi(local.x) < 216:
				variant = 0 if local.y < 0 else (3 if local.x > 0 else 2)
			var flip := a < 0.48
			cells.set_pixel(posmod(x, TABLE.x), posmod(y, TABLE.y), Color8(off.x, off.y, variant + 1, 255 if flip else 0))
			# Entulho, neve baixa e degraus sem coluna são piso.
			if variant == 3 or (stage == 3 and variant == 2):
				continue
			var at := Vector2(anchor * 2)
			_positions.append(Vector3(at.x, at.y, (stage * 4 + variant) * 2 + int(flip)))
			var radius := 22.0 if variant == 0 else 15.0
			if stage == 1 and variant == 2:
				at.x += 36.0 if flip else -36.0
			_base(at, radius)
			if stage == 1 and variant == 0:
				_base(at + Vector2(-43, 2), 13.0)
				_base(at + Vector2(43, 2), 13.0)
	placements.update(cells)
	_finish()


func pillars(feet: PackedVector2Array, variants: PackedInt32Array) -> void:
	_reset()
	sanctuary = true
	for i in feet.size():
		var at := feet[i]
		_positions.append(Vector3(at.x, at.y, (8 + variants[i]) * 2))
		_base(at, 24.0)
	_finish()


func _finish() -> void:
	_positions.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.y < b.y)
	for piece in _positions:
		_stamp(piece)


## Uma peça no campo: x e y do pé e a máscara (-1: apaga a silhueta da pedra).
func _stamp(piece: Vector3) -> void:
	_blit(_masks[int(piece.z)] if piece.z >= 0.0 else null, _codes, Vector2i(piece.x * 0.5, piece.y * 0.5) - FOOT)


## `mask` null: apaga a silhueta da pedra.
func _blit(mask: Image, codes: Image, left: Vector2i) -> void:
	var dims := depth.get_size()
	var size := codes.get_size()
	var dst := Vector2i(posmod(left.x, dims.x), posmod(left.y, dims.y))
	# Blit recorta nas bordas. Repete só as partes que atravessam a emenda toroidal.
	for j in (2 if dst.y + size.y > dims.y else 1):
		for i in (2 if dst.x + size.x > dims.x else 1):
			var to := dst - Vector2i(i, j) * dims
			if mask == null:
				depth.fill_rect(Rect2i(to + Vector2i(28, 30), Vector2i(40, 30)), Color.BLACK)
			else:
				depth.blit_rect_mask(codes, mask, Rect2i(Vector2i.ZERO, size), to)


func _key(x: int, y: int) -> int:
	return (y & 255) * GRID + (x & 255)


func _base(at: Vector2, radius: float) -> void:
	assert(count < MAX_BASES)
	# Máscara conservadora para o raio comum de 12 px. O teste exato só roda perto da base.
	var margin := radius + REACH
	for y in range(floori((at.y - margin) / CELL), floori((at.y + margin) / CELL) + 1):
		for x in range(floori((at.x - margin) / CELL), floori((at.x + margin) / CELL) + 1):
			var cell := _key(x, y)
			_near[cell] = 1
			_touch_id.append(count)
			_touch_next.append(_touch[cell])
			_touch[cell] = _touch_id.size() - 1
	var key := _key(floori(at.x / CELL), floori(at.y / CELL))
	_next[count] = _heads[key]
	_heads[key] = count
	centers[count] = at
	radii[count] = radius
	count += 1


## Discos de contato são indexados pelo centro. Só consulta as células dentro do alcance.
func resolve(at: Vector2, body: float, test_only: bool) -> Vector2:
	if suspended or (body <= REACH and _near[_key(floori(at.x / CELL), floori(at.y / CELL))] == 0):
		return at
	var reach := body + 24.0
	var result := at
	for y in range(floori((at.y - reach) / CELL), floori((at.y + reach) / CELL) + 1):
		for x in range(floori((at.x - reach) / CELL), floori((at.x + reach) / CELL) + 1):
			var i := _heads[_key(x, y)]
			while i >= 0:
				var r := body + radii[i]
				var delta := result - centers[i]
				var d2 := delta.length_squared()
				if d2 < r * r:
					if test_only:
						return Vector2.INF
					result = centers[i] + (delta / sqrt(d2) if d2 > 0.0001 else Vector2.DOWN) * r
				i = _next[i]
	return result


func blocks(at: Vector2, body: float) -> bool:
	if suspended:
		return false
	if body <= REACH:
		var k := _touch[(floori(at.y / CELL) & 255) * GRID + (floori(at.x / CELL) & 255)]
		while k >= 0:
			var i := _touch_id[k]
			var r := body + radii[i]
			if at.distance_squared_to(centers[i]) < r * r:
				return true
			k = _touch_next[k]
		return false
	return resolve(at, body, true) == Vector2.INF


## Só os 16 pilares do santuário. Se o empurrão sair do disco, desliza até a
## interseção das duas circunferências em vez de prender o corpo entre elas.
func push_in_disc(at: Vector2, body: float, origin: Vector2, room: float) -> Vector2:
	var out := resolve(at, body, false)
	if out.distance_squared_to(origin) <= room * room:
		return out
	for i in count:
		var r := radii[i] + body
		if at.distance_squared_to(centers[i]) >= r * r:
			continue
		var offset := centers[i] - origin
		var d := offset.length()
		var axis := offset / d
		var along := (room * room + d * d - r * r) / (2.0 * d)
		var side := axis.orthogonal()
		if side.dot(at - origin) < 0.0:
			side = -side
		return origin + axis * along + side * sqrt(maxf(0.0, room * room - along * along))
	return at
