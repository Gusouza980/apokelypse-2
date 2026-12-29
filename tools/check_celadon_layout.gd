extends SceneTree

## Jardim da Erika, a horda de Celadon (plano docs/plans/2026-12-28-celadon-visual.md).
## Uso: godot --headless --path . --script res://tools/check_celadon_layout.gd
## Confere, em 192 × 192 tiles: azaleia, lanterna e bambu nos mesmos pontos do sorteio de SceneryDeco (a área que cura é a mesma);
## toda árvore de WorldGen é desenhada, nenhuma a mais; peça em chão livre, sem tampar altar, baú nem azaleia; as bases são as das
## peças; nada fecha passagem nem deixa o jogador a salvo da horda; as alamedas não entram em muro nem lago; a profundidade das peças
## altas encobre o corpo e a dos canteiros só as pernas.

const Gen := preload("res://scripts/world_gen.gd")
const Map := preload("res://scripts/clearing_map.gd")
const Deco := preload("res://scripts/scenery_deco.gd")
const HALF := 96 ## tiles para cada lado da chegada
const N := HALF * 4 ## células de 16 px
const HORDE_R := 16.0
const PLAYER_R := 12.0
var _failed := false


func _initialize() -> void:
	_test.call_deferred()


func _check(ok: bool, msg: String) -> void:
	if not ok:
		push_error(msg)
		_failed = true


func _test() -> void:
	var theme := SiteTheme.of(CeladonLayout.SITE)
	Gen.configure(theme)
	CeladonLayout.begin()
	var trees: Array[Vector3] = []
	var bases: Array[Vector3] = []
	var span := HALF / Gen.CHUNK
	var drawn: Dictionary = {}
	var relics: Dictionary = {}
	var heal: Dictionary = {}
	var kinds: Dictionary = {}
	var want := 0
	for cy in range(-span, span):
		for cx in range(-span, span):
			var c := CeladonLayout.chunk(cx, cy)
			bases.append_array(c.bases)
			for a in c.azaleas:
				heal[Vector2i(a.x, a.y)] = Vector2i(cx * Gen.CHUNK + a.z % Gen.CHUNK, cy * Gen.CHUNK + a.z / Gen.CHUNK)
			for o in range(0, c.buf.size(), CeladonLayout.STRIDE):
				var id := int(c.buf[o + 8])
				var foot := Vector2i(int(c.buf[o + 10]), int(c.buf[o + 11]))
				var t := Vector2i(foot.x >> 5, foot.y >> 5)
				kinds[id] = int(kinds.get(id, 0)) + 1
				if id >= CeladonLayout.AZALEA and id < CeladonLayout.LANTERN:
					relics[foot] = Deco.AZALEA
				elif id == CeladonLayout.LANTERN:
					relics[foot] = Deco.LANTERN
				elif id == CeladonLayout.Piece.BAMBOO or id == CeladonLayout.Piece.BAMBOO_B:
					relics[foot] = Deco.BAMBOO
				elif id <= CeladonLayout.Piece.WEEPING and Gen.is_tree(t.x, t.y):
					_check(not drawn.has(t), "duas árvores no tile %s" % t)
					drawn[t] = true
				elif id < CeladonLayout.AZALEA or id >= CeladonLayout.Piece.PARASOL:
					_check(id == CeladonLayout.Piece.WEEPING or id > CeladonLayout.Piece.WEEPING, "árvore a mais em %s" % t)
					var at := Vector2i(foot.x >> 5, (foot.y - 4) >> 5)
					_check(Gen.terrain(at.x, at.y) == Gen.FLOOR, "peça %d fora do chão em %s" % [id, at])
					_check(Gen.special_at(at.x, at.y) < 0 and Gen.chest_at(at.x, at.y, 4.0) < 0, "peça %d tampa altar ou baú em %s" % [id, at])
					for b in CeladonLayout.BASES:
						want += int(int(b.x) == id)
	# As peças da mecânica e do cenário antigo: mesmo sorteio, mesmo ponto.
	var deco: Node = Deco.new()
	deco.call("use_theme", theme)
	var spots: Array[Vector3] = []
	for ty in range(-HALF, HALF):
		for tx in range(-HALF, HALF):
			deco.call("tile", tx, ty, spots)
			var is_tree := Gen.is_tree(tx, ty)
			_check(is_tree == drawn.has(Vector2i(tx, ty)), "árvore e desenho não batem em %d,%d" % [tx, ty])
			if is_tree:
				trees.append(Vector3(tx * 32 + 16, ty * 32 + 28, Map.TREE_R))
	deco.free()
	var old := {Deco.AZALEA: 0, Deco.LANTERN: 0, Deco.BAMBOO: 0}
	for s in spots:
		var kind := int(s.z)
		if old.has(kind):
			var at := Vector2i(int(s.x), int(s.y))
			old[kind] += 1
			_check(int(relics.get(at, -1)) == kind, "peça antiga %d não está em %s" % [kind, at])
			if kind == Deco.AZALEA:
				_check(heal.has(at) and heal[at] == Vector2i(at.x >> 5, at.y >> 5), "azaleia sem cura em %s" % at)
	_check(relics.size() == old[Deco.AZALEA] + old[Deco.LANTERN] + old[Deco.BAMBOO], "%d peças da mecânica, eram %s" % [relics.size(), old])
	_check(heal.size() == old[Deco.AZALEA], "%d azaleias que curam, eram %d" % [heal.size(), old[Deco.AZALEA]])
	_check(bases.size() == want, "bases: %d nos pedaços, %d nas peças" % [bases.size(), want])
	for id: int in [CeladonLayout.Piece.TORII, CeladonLayout.Piece.PERGOLA, CeladonLayout.Piece.GLASSHOUSE, CeladonLayout.Piece.ROCKS, CeladonLayout.Piece.BASIN,
			CeladonLayout.Piece.TOPIARY, CeladonLayout.Piece.BRIDGE, CeladonLayout.Piece.PARASOL, CeladonLayout.Piece.WEEPING]:
		_check(int(kinds.get(id, 0)) > 0, "nenhuma peça %d em volta da chegada" % id)
	_routes(trees, bases)
	_ways()
	_depth()
	print("jardim: %d árvores, %s, %d bases" % [trees.size(), old, bases.size()])
	if not _failed:
		print("check_celadon_layout: OK")
	quit(int(_failed))


func _routes(trees: Array[Vector3], bases: Array[Vector3]) -> void:
	var bare := _flood(_free(HORDE_R, trees))
	var horde := _flood(_free(HORDE_R, trees + bases))
	var player := _flood(_free(PLAYER_R, trees + bases))
	var shut := 0
	var safe := 0
	var where := Vector2i.ZERO
	var before := 0
	var after := 0
	for y in range(2, N - 2):
		for x in range(2, N - 2):
			var c := y * N + x
			before += int(bare[c] == 2)
			after += int(horde[c] == 2)
			if bare[c] == 2 and horde[c] == 1:
				shut += 1
				where = Vector2i(x / 2 - HALF, y / 2 - HALF)
			if player[c] == 2:
				var near := false
				var was := false
				for dy in range(-1, 2):
					for dx in range(-1, 2):
						near = near or horde[c + dy * N + dx] == 2
						was = was or bare[c + dy * N + dx] == 2
				if was and not near:
					safe += 1
					where = Vector2i(x / 2 - HALF, y / 2 - HALF)
	_check(shut == 0, "%d células fechadas pelas peças, a última no tile %s" % [shut, where])
	_check(safe == 0, "%d células em que o jogador fica a salvo da horda, a última no tile %s" % [safe, where])
	print("rotas: %d células livres antes, %d agora (%.2f%% a menos)" % [before, after, 100.0 * (before - after) / before])
	_check(after > before * 0.985, "as peças tomam chão demais")


func _ways() -> void:
	var points := 0
	for ry in range(-3, 4):
		for rx in range(-3, 4):
			for side in 2:
				for q in CeladonLayout.way(rx, ry, side):
					points += 1
					_check(Gen.terrain(roundi(q.x), roundi(q.y)) == Gen.FLOOR, "alameda %d,%d,%d fora do chão em %s" % [rx, ry, side, q])
	_check(points > 1500, "só %d pontos de alameda" % points)


func _depth() -> void:
	var img := Image.create(Gen.CHUNK * 16, Gen.CHUNK * 16, false, Image.FORMAT_RG8)
	var tall := 0
	var soft := 0
	for cy in range(-5, 5):
		for cx in range(-5, 5):
			CeladonLayout.stamp_depth(cx, cy, img)
			var c := CeladonLayout.chunk(cx, cy)
			for o in range(0, c.buf.size(), CeladonLayout.STRIDE):
				var id := int(c.buf[o + 8])
				var p := Vector2i(int(c.buf[o + 10]) / 2 - cx * 256, int(c.buf[o + 11]) / 2 - cy * 256)
				if p.y < 40 or p.x < 33 or p.x > 254 or p.y > 250:
					continue
				if id == CeladonLayout.Piece.TORII: # o poste da esquerda, 20 px acima do pé, e o vão do meio, livre
					tall += 1
					var px := img.get_pixel(p.x - 31, p.y - 20)
					_check(px.r8 >= 20 and px.g8 == 0, "torii em %s não encobre: %s" % [p, px])
				elif id >= CeladonLayout.AZALEA and id < CeladonLayout.LANTERN:
					soft += int(img.get_pixel(p.x, p.y - 8).g8 == 255)
	_check(tall > 0 and soft > 0, "profundidade: %d torii, %d azaleias" % [tall, soft])


## 1 = cabe um corpo de raio `r` no centro da célula de 16 px.
func _free(r: float, solids: Array[Vector3]) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(N * N)
	out.fill(1)
	for ty in range(-HALF, HALF):
		for tx in range(-HALF, HALF):
			if Gen.terrain(tx, ty) == Gen.WALL:
				_fill(out, Rect2(tx * 32, ty * 32, 32, 32), r)
	for b in solids:
		_fill(out, Rect2(b.x, b.y, 0, 0), b.z + r)
	return out


## Zera as células a menos de `r` px do retângulo.
func _fill(out: PackedByteArray, box: Rect2, r: float) -> void:
	var o := Vector2(HALF, HALF) * 32.0
	var a := ((box.position + o - Vector2(r, r)) / 16.0).floor()
	var z := ((box.end + o + Vector2(r, r)) / 16.0).ceil()
	for y in range(maxi(0, int(a.y)), mini(N, int(z.y) + 1)):
		for x in range(maxi(0, int(a.x)), mini(N, int(z.x) + 1)):
			var p := Vector2(x + 0.5, y + 0.5) * 16.0 - o
			if p.distance_squared_to(p.clamp(box.position, box.end)) < r * r:
				out[y * N + x] = 0


## Marca com 2 o que se alcança da chegada.
func _flood(cells: PackedByteArray) -> PackedByteArray:
	var queue := PackedInt32Array([(N / 2) * N + N / 2])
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
