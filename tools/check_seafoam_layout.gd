extends SceneTree

## Peças das Ilhas Espuma (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S3v).
## Uso: godot --headless --path . --script res://tools/check_seafoam_layout.gd
## Confere, na chegada e na galeria: cada peça pisa em chão firme e não tampa altar nem baú; nenhuma encosta em trilho de
## pedra, margem de canal, gelo fino, queda, subida ou baú da galeria; nada que se alcançava a pé deixa de se alcançar e não
## sobra bolso em que o jogador caiba e a horda não. As marcas do piso (rachadura, canal, galeria, lugar) saem certas.
## Fora da chegada (`_regions`): as peças de FAR × FAR lugares passam pelos mesmos testes, há os cinco lugares, nenhum repete o
## vizinho, uma peça de um não encosta na do outro, e os bolsos são medidos em volta de um de cada tipo.

const Gen := preload("res://scripts/world_gen.gd")
const Art := preload("res://scripts/seafoam_art.gd")
const HALF := 44 ## tiles para cada lado do centro
const N := HALF * 4 ## células de 16 px
const HORDE_R := 16.0
const PLAYER_R := 12.0
const FAR := 6 ## lugares para cada lado
const RAIL := 34.0 ## px de cada lado do trilho sem base
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		_failed = true


func _test() -> void:
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", SeafoamLayout.SITE)
	Specials.ensure()
	Gen.configure(SiteTheme.current())
	var bases: Array[Vector3] = []
	for p in Art.PLACED:
		_piece(p, bases)
	for a in SeafoamLayout.ROCK_FROM:
		bases.append(Vector3(a.x, a.y, 26.0))
	_pockets(Vector2i.ZERO, Vector2i.ZERO, bases, "chegada")
	_pockets(SeafoamLayout.GALLERY, SeafoamLayout.GALLERY + SeafoamLayout.LANDING, bases, "galeria (norte)")
	_pockets(SeafoamLayout.GALLERY, SeafoamLayout.GALLERY + SeafoamLayout.EXIT, bases, "galeria (sul)")
	_regions()
	_marks()
	SeafoamLayout.begin()
	if not _failed:
		print("SEAFOAM_LAYOUT_OK")
	quit(int(_failed))


func _piece(p: Vector3i, bases: Array[Vector3]) -> void:
	var tall := p.z < Art.LOW
	var reach := 24.0
	var any := false
	for b in Art.BASES:
		if int(b.x) != p.z:
			continue
		any = true
		var at := Vector2(p.x + b.y, p.y + Art.BASE_Y)
		bases.append(Vector3(at.x, at.y, b.z))
		reach = maxf(reach, absf(b.y) + b.z)
		for i in 3:
			var gap := at.distance_to(Geometry2D.get_closest_point_to_segment(at, SeafoamLayout.ROCK_FROM[i], SeafoamLayout.ROCK_TO[i])) - b.z
			_check(gap > RAIL, "peça %s no trilho %d" % [p, i])
	_check(any == tall, "peça %s: alta sem base, ou baixa com base" % p)
	for x in range(floori((p.x - reach) / 32.0), floori((p.x + reach) / 32.0) + 1):
		var t := Vector2i(x, floori((p.y + Art.BASE_Y) / 32.0))
		_check(Gen.terrain(t.x, t.y) == Gen.FLOOR, "peça %s fora do chão em %s" % [p, t])
		if tall:
			_check(not SeafoamLayout.thin(t.x, t.y), "peça %s em gelo fino" % p)
			_check(SeafoamLayout.canal_of(t.x, t.y, 1) < 0, "peça %s na margem de um canal" % p)
		for y in range(floori((p.y - (96.0 if tall else 20.0)) / 32.0), floori((p.y + 12.0) / 32.0) + 1):
			_check(Gen.special_at(x, y) < 0 and Gen.chest_at(x, y, 4.0) < 0, "peça %s tampa altar ou baú em %d,%d" % [p, x, y])
	if tall:
		# A silhueta (96 px de cada lado) longe de onde a da pedra é apagada e carimbada (ReliefField.move_guest).
		var box := Rect2(p.x - 90, p.y - 112, 180, 118)
		for i in 3:
			var rail := Rect2(SeafoamLayout.ROCK_FROM[i], Vector2.ZERO).expand(SeafoamLayout.ROCK_TO[i])
			_check(not box.intersects(Rect2(rail.position - Vector2(40, 56), rail.size + Vector2(80, 60))), "silhueta da peça %s sobre o trilho %d" % [p, i])
		for spot: Vector2i in [SeafoamLayout.LANDING, SeafoamLayout.EXIT, SeafoamLayout.PRIZE]:
			_check(Vector2(p.x, p.y).distance_to(SeafoamLayout.gallery_px(spot)) > reach + 60.0, "peça %s em cima de um ponto da galeria" % p)


func _regions() -> void:
	var bases: Array[Vector3] = []
	var solid: Array[Vector3i] = []
	for p in Art.PLACED:
		if p.z < Art.LOW:
			solid.append(p)
			for b in Art.BASES:
				if int(b.x) == p.z:
					bases.append(Vector3(p.x + b.y, p.y + Art.BASE_Y, b.z))
	var count := PackedInt32Array([0, 0, 0, 0, 0, 0])
	var empty := 0
	var probe: Dictionary = {}
	for ry in range(-FAR, FAR):
		for rx in range(-FAR, FAR):
			var kind := Art._kind(rx, ry)
			_check(kind >= 1 and kind <= 5, "lugar %d em %d,%d" % [kind, rx, ry])
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]:
				_check(Art._kind(rx + d.x, ry + d.y) != kind, "vizinhos iguais em %d,%d" % [rx, ry])
			var got := Art._place_set(rx, ry)
			if got.is_empty():
				empty += 1
				continue
			count[kind] += 1
			var mid := Art._middle(rx, ry)
			_check(Art.biome(mid.x, mid.y) == kind and Art.mark(mid.x, mid.y) >> 5 == kind, "marca do lugar em %s" % mid)
			if not probe.has(kind) and got.size() > 4:
				probe[kind] = mid
			for p: Vector3i in got:
				_piece(p, bases)
				var spots: Array[Vector3] = []
				Art.pieces(p.x >> 5, p.y >> 5, 20, spots)
				_check(spots.any(func(q: Vector3) -> bool: return Vector2i(int(q.x), int(q.y)) == Vector2i(p.x, p.y)), "peça %s fora do pedaço dela" % p)
				if p.z < Art.LOW:
					for o in solid:
						_check(absi(p.y - o.y) > 70 or absi(p.x - o.x) > Art.half_of(p.z) + Art.half_of(o.z) + HORDE_R * 2.0, "peças %s e %s encostadas" % [p, o])
					solid.append(p)
	print("lugares: %s com peças, %d sem marco, %d peças sólidas" % [count, empty, solid.size()])
	for kind in range(1, 6):
		_check(count[kind] > FAR, "só %d lugares do tipo %d" % [count[kind], kind])
		_check(probe.has(kind), "nenhum lugar cheio do tipo %d" % kind)
		if probe.has(kind):
			_pockets(probe[kind], _start(probe[kind], bases), bases, "lugar %d em %s" % [kind, probe[kind]])


## Um tile perto do meio de onde se anda bastante (o meio pode ter peça, muro ou água).
func _start(center: Vector2i, bases: Array[Vector3]) -> Vector2i:
	var free := _free(HORDE_R, center, bases)
	for r in range(0, 14, 2):
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1)]:
			var at := d * r
			if free[((at.y + HALF) * 2 + 1) * N + (at.x + HALF) * 2 + 1] == 1 and _flood(free.duplicate(), at).count(2) > 4000:
				return center + at
	_check(false, "sem chão aberto em volta de %s" % center)
	return center


func _pockets(center: Vector2i, start: Vector2i, bases: Array[Vector3], label: String) -> void:
	var none: Array[Vector3] = []
	var before := _flood(_free(PLAYER_R, center, none), start - center)
	var bare := _flood(_free(HORDE_R, center, none), start - center)
	var horde := _flood(_free(HORDE_R, center, bases), start - center)
	var player := _flood(_free(PLAYER_R, center, bases), start - center)
	var free := _free(PLAYER_R, center, bases)
	var lost := 0
	var shut := 0
	var walk := 0
	var where := Vector2i.ZERO
	for y in range(2, N - 2):
		for x in range(2, N - 2):
			var c := y * N + x
			if before[c] == 2 and free[c] == 1 and player[c] != 2:
				shut += 1
				where = center + Vector2i(x / 2 - HALF, y / 2 - HALF)
			if player[c] != 2:
				continue
			walk += 1
			var near := false
			var was := false
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					near = near or horde[c + dy * N + dx] == 2
					was = was or bare[c + dy * N + dx] == 2
			if was and not near:
				lost += 1
				where = center + Vector2i(x / 2 - HALF, y / 2 - HALF)
	_check(walk > 400, "%s: só %d células andáveis" % [label, walk])
	_check(lost == 0, "%s: %d células a salvo da horda, a última em %s" % [label, lost, where])
	_check(shut == 0, "%s: %d células fechadas pelas peças, a última em %s" % [label, shut, where])
	print("%s: %d células andáveis, %d a salvo, %d fechadas" % [label, walk, lost, shut])


## 1 = cabe um corpo de raio `r` no centro da célula de 16 px.
func _free(r: float, center: Vector2i, bases: Array[Vector3]) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(N * N)
	out.fill(1)
	for j in HALF * 2:
		for i in HALF * 2:
			if Gen.terrain(center.x + i - HALF, center.y + j - HALF) == Gen.FLOOR:
				continue
			for y in range(maxi(0, j * 2 - 1), mini(N, j * 2 + 3)):
				for x in range(maxi(0, i * 2 - 1), mini(N, i * 2 + 3)):
					var gap := Vector2(maxf(0.0, maxf(i * 2 - x - 0.5, x + 0.5 - i * 2 - 2)), maxf(0.0, maxf(j * 2 - y - 0.5, y + 0.5 - j * 2 - 2))) * 16.0
					if gap.length_squared() < r * r:
						out[y * N + x] = 0
	for b in bases:
		var c := (Vector2(b.x, b.y) / 32.0 - Vector2(center) + Vector2(HALF, HALF)) * 2.0
		var reach := (b.z + r) / 16.0
		for y in range(maxi(0, floori(c.y - reach)), mini(N, ceili(c.y + reach) + 1)):
			for x in range(maxi(0, floori(c.x - reach)), mini(N, ceili(c.x + reach) + 1)):
				if Vector2(x + 0.5, y + 0.5).distance_squared_to(c) < reach * reach:
					out[y * N + x] = 0
	return out


## Marca com 2 o que se alcança a partir do tile `from` (relativo ao centro).
func _flood(cells: PackedByteArray, from: Vector2i) -> PackedByteArray:
	var queue := PackedInt32Array([((from.y + HALF) * 2 + 1) * N + (from.x + HALF) * 2 + 1])
	cells[queue[0]] = 2
	var head := 0
	while head < queue.size():
		var c := queue[head]
		head += 1
		for d: int in [1, -1, N, -N]:
			var k := c + d
			if k >= 0 and k < cells.size() and cells[k] == 1 and absi(k % N - c % N) <= 1:
				cells[k] = 2
				queue.append(k)
	return cells


func _marks() -> void:
	_check(Art.mark(0, 0) == 0, "marca da chegada")
	for i in 3:
		var t := SeafoamLayout.CANALS[i].get_center()
		_check(Art.mark(t.x, t.y) == (i + 1) << 2, "marca do canal %d" % i)
		SeafoamLayout.dams[i] = 1
		_check(Art.mark(t.x, t.y) == (i + 1) << 2, "marca do canal %d seco" % i)
	_check(Art.mark(0, 1000) == 16, "marca da galeria")
	Art.cracks[Vector2i(3, -26)] = 2
	_check(Art.mark(3, -26) == 2, "marca da rachadura")
	var spots: Array[Vector3] = []
	var p := Art.PLACED[0]
	Art.pieces(p.x >> 5, p.y >> 5, 20, spots)
	_check(spots.size() == 1 and is_equal_approx(spots[0].z, 20.0 + p.z / 256.0), "peça no tile dela")
