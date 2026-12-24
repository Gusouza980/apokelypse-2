extends SceneTree

## Cenário da Zona Safari (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S2v).
## Uso: godot --headless --path . --script res://tools/check_safari_layout.gd
## Confere, em 352 × 352 tiles (as três áreas e os marcos em volta): as peças pisam em chão (as de água, em água) e não tampam
## altar nem baú; nada fecha área, altar, baú nem bolso onde o jogador caiba e a horda não; toda árvore de WorldGen é
## desenhada e toda árvore a mais tem base; cada peça tem as suas bases; o capim não tem base. Cerca derrubada: desenho e
## bases somem juntos, ficam assim com o cache refeito e voltam na run seguinte.

const Gen := preload("res://scripts/world_gen.gd")
const Map := preload("res://scripts/clearing_map.gd")
const HALF := 176 ## tiles para cada lado da chegada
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
	Specials.ensure()
	SafariLayout.ensure()
	for p in SafariLayout.fixed():
		var reach := 12
		for b in SafariLayout.BASES:
			if int(b.x) == p.z:
				reach = maxi(reach, absi(int(b.y)) + 8)
		for x in range(p.x - reach, p.x + reach + 1, 8):
			var t := Vector2i(floori(x / 32.0), floori((p.y - 2) / 32.0))
			_check(Gen.terrain(t.x, t.y) == (Gen.LIQUID if p.z in SafariLayout.WATER else Gen.FLOOR), "peça %d fora do chão em %s" % [p.z, t])
			_check(Gen.special_at(t.x, t.y) < 0 and Gen.chest_at(t.x, t.y, 4.0) < 0, "peça %d tampa altar ou baú em %s" % [p.z, t])
	var trees: Array[Vector3] = []
	var bases: Array[Vector3] = []
	var span := ceili(HALF / float(Gen.CHUNK))
	var drawn: Dictionary = {}
	var want := 0 # bases que as peças desenhadas pedem
	var extra := 0
	var marks: Dictionary = {}
	for cy in range(-span, span):
		for cx in range(-span, span):
			var c := SafariLayout.chunk(cx, cy)
			for b in c.bases:
				bases.append(b)
			for o in range(0, c.buf.size(), SafariLayout.STRIDE):
				var id := int(c.buf[o + 8])
				var foot := Vector2(c.buf[o + 10], c.buf[o + 11])
				var t := Vector2i((foot / 32.0).floor())
				if id <= SafariLayout.Piece.THORN or (id >= SafariLayout.Piece.FIG and id <= SafariLayout.Piece.SLIM):
					drawn[t] = true
					if not Gen.is_tree(t.x, t.y):
						extra += 1
						want += 1
						_check(c.bases.has(Vector3(foot.x, foot.y, 13)), "árvore a mais sem base em %s" % t)
					continue
				for b in SafariLayout.BASES:
					want += int(int(b.x) == id)
				if id >= SafariLayout.Piece.FIG and id < SafariLayout.Piece.PIER:
					marks[id] = true
	var solid := 0
	for ty in range(-HALF, HALF):
		for tx in range(-HALF, HALF):
			var is_tree := Gen.is_tree(tx, ty)
			_check(not is_tree or drawn.has(Vector2i(tx, ty)), "árvore sem desenho em %d,%d" % [tx, ty])
			if is_tree:
				trees.append(Vector3(tx * 32 + 16, ty * 32 + 28, Map.TREE_R))
				solid += 1
	_check(bases.size() == want, "bases: %d nos pedaços, %d nas peças desenhadas" % [bases.size(), want])
	var all: Array[Vector3] = trees + bases
	var bare := _flood(_free(HORDE_R, trees))
	var horde := _flood(_free(HORDE_R, all))
	var player := _flood(_free(PLAYER_R, all))
	var shut := 0
	var where := Vector2i.ZERO
	var safe := 0
	for y in range(2, N - 2):
		for x in range(2, N - 2):
			var c := y * N + x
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
	for a: Dictionary in SiteTheme.of(SafariLayout.SITE).event_cfg["areas"]:
		var tile: Array = a["tile"]
		var open := 0
		for y in range((int(tile[1]) + HALF) * 2 - 24, (int(tile[1]) + HALF) * 2 + 24):
			for x in range((int(tile[0]) + HALF) * 2 - 24, (int(tile[0]) + HALF) * 2 + 24):
				open += int(horde[y * N + x] == 2)
		_check(open > 24 * 48, "área %s: só %d de %d células alcançáveis" % [str(tile), open, 48 * 48])
	# Altar e baú: a vizinhança do tile continua com a passagem que tinha.
	var stops := 0
	for ty in range(-HALF + 3, HALF - 3):
		for tx in range(-HALF + 3, HALF - 3):
			if Gen.special_at(tx, ty) < 0 and Gen.chest_at(tx, ty, 4.0) < 0:
				continue
			stops += 1
			var before := false
			var after := false
			for y in range((ty + HALF) * 2 - 2, (ty + HALF) * 2 + 4):
				for x in range((tx + HALF) * 2 - 2, (tx + HALF) * 2 + 4):
					before = before or bare[y * N + x] == 2
					after = after or player[y * N + x] == 2
			_check(after or not before, "altar ou baú fechado em %d,%d" % [tx, ty])
	_fences(span)
	print("cenário: %d árvores, %d a mais na mata, %d bases novas, %d tipos de peça alta, %d altares e baús" % [solid, extra, bases.size(), marks.size(), stops])
	if not _failed:
		print("check_safari_layout: OK")
	quit(int(_failed))


## Derruba todas as cercas: cada uma vira destroço, as bases dela saem e as de quem não é cerca ficam.
func _fences(span: int) -> void:
	var feet: Array[Vector2] = []
	for round in 3:
		var up := 0
		var down := 0
		var bases := 0
		var others := 0
		for cy in range(-span, span):
			for cx in range(-span, span):
				var c := SafariLayout.chunk(cx, cy)
				bases += c.bases.size()
				others += c.owner.count(-1)
				for o in range(0, c.buf.size(), SafariLayout.STRIDE):
					var id := int(c.buf[o + 8])
					if id >= SafariLayout.Piece.FENCE and id <= SafariLayout.Piece.FENCE_END:
						up += 1
						if round == 0:
							feet.append(Vector2(c.buf[o + 10], c.buf[o + 11]))
					down += int(id >= SafariLayout.Piece.WRECK and id <= SafariLayout.Piece.WRECK_END)
		if round == 0:
			_check(up > 12 and down == 0 and bases > others, "começo: %d cercas em pé, %d caídas" % [up, down])
			var out := PackedVector2Array()
			SafariLayout.fell(feet[0] + Vector2(0, 80), 28.0, out)
			_check(out.is_empty(), "a manada que passa a 80 px não derruba")
			for at in feet:
				SafariLayout.fell(at, 28.0, out)
			_check(out.size() == feet.size(), "%d cercas, %d derrubadas" % [feet.size(), out.size()])
		else:
			_check(up == 0 and down == feet.size() and bases == others, "volta %d: %d em pé, %d destroços de %d, %d bases sobrando" % [round, up, down, feet.size(), bases - others])
			if round == 1:
				SafariLayout._cache.clear() # o jogador foi longe e voltou
	SafariLayout.begin()
	var back := 0
	for at in feet:
		var c := SafariLayout.chunk(floori(at.x / Gen.CHUNK_PX), floori(at.y / Gen.CHUNK_PX))
		for o in range(0, c.buf.size(), SafariLayout.STRIDE):
			back += int(Vector2(c.buf[o + 10], c.buf[o + 11]) == at and int(c.buf[o + 8]) in [SafariLayout.Piece.FENCE, SafariLayout.Piece.FENCE_BROKEN, SafariLayout.Piece.FENCE_SIDE, SafariLayout.Piece.FENCE_END])
	_check(back == feet.size(), "run nova: %d de %d cercas voltaram" % [back, feet.size()])


## 1 = cabe um corpo de raio `r` no centro da célula de 16 px.
func _free(r: float, solids: Array[Vector3]) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(N * N)
	out.fill(1)
	for ty in range(-HALF, HALF):
		for tx in range(-HALF, HALF):
			if Gen.terrain(tx, ty) == Gen.FLOOR:
				continue
			var x0 := (tx + HALF) * 2
			var y0 := (ty + HALF) * 2
			for y in range(maxi(0, y0 - 1), mini(N, y0 + 3)):
				for x in range(maxi(0, x0 - 1), mini(N, x0 + 3)):
					var gap := Vector2(maxf(0.0, maxf(x0 - x - 0.5, x + 0.5 - x0 - 2)), maxf(0.0, maxf(y0 - y - 0.5, y + 0.5 - y0 - 2))) * 16.0
					if gap.length_squared() < r * r:
						out[y * N + x] = 0
	for b in solids:
		var c := Vector2(b.x, b.y) / 16.0 + Vector2(HALF, HALF) * 2.0
		var reach := (b.z + r) / 16.0
		for y in range(maxi(0, floori(c.y - reach)), mini(N, ceili(c.y + reach) + 1)):
			for x in range(maxi(0, floori(c.x - reach)), mini(N, ceili(c.x + reach) + 1)):
				if Vector2(x + 0.5, y + 0.5).distance_squared_to(c) < reach * reach:
					out[y * N + x] = 0
	return out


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
