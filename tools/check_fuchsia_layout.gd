extends "res://tools/check_celadon_layout.gd"

## Aldeia do Koga, a horda de Fuchsia (plano docs/plans/2026-12-28-fuchsia-visual.md), com as contas de rota do check de Celadon.
## Uso: godot --headless --path . --script res://tools/check_fuchsia_layout.gd
## Confere, em 192 × 192 tiles: musgo nos mesmos pontos do sorteio de SceneryDeco, desenhado e carimbado no mapa de efeitos com a
## mesma pegada; peça sólida em chão livre, sem tampar altar, baú nem musgo; árvore de dentro da paliçada só em muro e nenhuma copa
## sobre musgo ou pântano; as bases são as das peças; nada fecha passagem nem deixa o jogador a salvo da horda; passarela só em chão;
## planta alta nenhuma ao sul do pântano; a profundidade.


func _test() -> void:
	var L := FuchsiaLayout
	var theme := SiteTheme.of(L.SITE)
	Gen.configure(theme)
	L.begin()
	var bases: Array[Vector3] = []
	var span := HALF / Gen.CHUNK
	var drawn: Dictionary = {}
	var slow: Dictionary = {}
	var kinds: Dictionary = {}
	var want := 0
	var planks := 0
	var tufts := 0
	var marks := 0 # tufos carimbados no mapa de efeitos
	for cy in range(-span, span):
		for cx in range(-span, span):
			var c: FuchsiaLayout.Plot = L.chunk(cx, cy)
			bases.append_array(c.bases)
			marks += c.moss.size()
			for m in c.moss:
				slow[Vector2i(m.x, m.y)] = Vector2i(cx * Gen.CHUNK + m.z % Gen.CHUNK, cy * Gen.CHUNK + m.z / Gen.CHUNK)
			for k in c.land.size():
				if c.land[k] >= 64:
					planks += 1
					var p := Vector2i(cx * Gen.CHUNK + k % Gen.CHUNK, cy * Gen.CHUNK + k / Gen.CHUNK)
					_check(Gen.terrain(p.x, p.y) == Gen.FLOOR, "passarela fora do chão em %s" % p)
			for o in range(0, c.buf.size(), L.STRIDE):
				var id := int(c.buf[o + 8])
				var foot := Vector2i(int(c.buf[o + 10]), int(c.buf[o + 11]))
				var at := Vector2i(foot.x >> 5, (foot.y - 4) >> 5)
				kinds[id] = int(kinds.get(id, 0)) + 1
				if id >= L.MOSS and id < L.MOSS + 4:
					drawn[foot] = true
					tufts += 1
				elif id >= L.REED and id < L.THORN and id not in [L.FERN, L.FERN + 1, L.SEDGE, L.SEDGE + 1]:
					_check(Gen.terrain(at.x, at.y) == Gen.LIQUID or Gen.terrain(at.x, at.y - 1) != Gen.LIQUID, "junco tapa o pântano em %s" % at)
				elif id <= L.Piece.SNAG or (id > L.Piece.SNAG and id < 16) or (id >= 40 and id < L.Piece.HERBS):
					if Gen.terrain(at.x, at.y) == Gen.WALL:
						_check(id <= L.Piece.SNAG, "peça %d no muro em %s" % [id, at])
					else:
						_check(Gen.terrain(at.x, at.y) == Gen.FLOOR, "peça %d fora do chão em %s" % [id, at])
						_check(Gen.special_at(at.x, at.y) < 0 and Gen.chest_at(at.x, at.y, 4.0) < 0 and L.moss(at.x, at.y) == 0, "peça %d tampa altar, baú ou musgo em %s" % [id, at])
						for b in L.BASES:
							want += int(int(b.x) == id)
					if id <= L.Piece.SNAG:
						for y in range(at.y - 2, at.y + 1):
							for x in range(at.x - 1, at.x + 2):
								_check(L.moss(x, y) == 0 and Gen.terrain(x, y) != Gen.LIQUID, "copa em %s esconde perigo" % at)
	# O musgo da mecânica: mesmo sorteio, mesmo ponto.
	var deco: Node = Deco.new()
	deco.call("use_theme", theme)
	var spots: Array[Vector3] = []
	for ty in range(-HALF, HALF):
		for tx in range(-HALF, HALF):
			deco.call("tile", tx, ty, spots)
	deco.free()
	var old := 0
	for s in spots:
		if int(s.z) == Deco.MOSS or int(s.z) == Deco.MOSS_B:
			var at := Vector2i(int(s.x), int(s.y))
			old += 1
			_check(drawn.has(at), "musgo antigo sem desenho em %s" % at)
			_check(slow.has(at) and slow[at] == Vector2i(at.x >> 5, at.y >> 5), "musgo antigo sem efeito em %s" % at)
	_check(old > 100 and tufts == old and marks == old, "musgo: %d antes, %d desenhados, %d no efeito" % [old, tufts, marks])
	_check(bases.size() == want, "bases: %d nos pedaços, %d nas peças" % [bases.size(), want])
	for id in range(L.Piece.CYPRESS, L.Piece.FENCE):
		_check(int(kinds.get(id, 0)) > 0, "nenhuma peça %d em volta da chegada" % id)
	_check(planks > 900, "só %d tiles de passarela" % planks)
	_routes([], bases)
	_depth()
	print("aldeia: %d musgos (%d antes), %d bases, %d tiles de passarela" % [tufts, old, bases.size(), planks])
	if not _failed:
		print("check_fuchsia_layout: OK")
	quit(int(_failed))


func _depth() -> void:
	var img := Image.create(Gen.CHUNK * 16, Gen.CHUNK * 16, false, Image.FORMAT_RG8)
	var tall := 0
	var soft := 0
	for cy in range(-6, 6):
		for cx in range(-6, 6):
			FuchsiaLayout.stamp_depth(cx, cy, img)
			var c: FuchsiaLayout.Plot = FuchsiaLayout.chunk(cx, cy)
			for o in range(0, c.buf.size(), FuchsiaLayout.STRIDE):
				var id := int(c.buf[o + 8])
				var p := Vector2i(int(c.buf[o + 10]) / 2 - cx * 256, int(c.buf[o + 11]) / 2 - cy * 256)
				if p.y < 44 or p.x < 33 or p.x > 222 or p.y > 250:
					continue
				if id == FuchsiaLayout.Piece.GATE: # o esteio encobre; pelo vão do meio se passa
					tall += 1
					var px := img.get_pixel(p.x - 31, p.y - 20)
					_check(px.r8 >= 20 and px.g8 == 0, "portão em %s não encobre: %s" % [p, px])
				elif id >= FuchsiaLayout.MOSS and id < FuchsiaLayout.MOSS + 4:
					soft += int(img.get_pixel(p.x, p.y - 8).g8 == 255)
	_check(tall > 0 and soft > 0, "profundidade: %d portões, %d musgos" % [tall, soft])
