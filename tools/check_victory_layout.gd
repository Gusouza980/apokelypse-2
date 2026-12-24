extends SceneTree

## Peças da Estrada Vitória (plano docs/plans/2026-12-22-kanto-mapas-secretos.md, S4v).
## Uso: godot --headless --path . --script res://tools/check_victory_layout.gd
## Cada peça pisa em chão, não tampa altar nem baú e não encosta em outra; nenhuma base entra na frente das portas, no caminho
## entre elas, na parede trincada ou nas salas. Nada que se alcançava a pé deixa de se alcançar e não sobra bolso em que o
## jogador caiba e a horda não, com as portas fechadas, abertas e no segundo salão. As marcas do piso saem certas.

const Gen := preload("res://scripts/world_gen.gd")
const Art := preload("res://scripts/victory_art.gd")
const HALF := 44 ## tiles para cada lado do centro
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
	var cfg: Node = root.get_node("RunConfig")
	cfg.set("site", VictoryLayout.SITE)
	Specials.ensure()
	Gen.configure(SiteTheme.current())
	VictoryLayout.begin()
	Art.begin()
	var bases: Array[Vector3] = []
	for p in Art.PLACED:
		_piece(p, bases)
	Art.begin()
	_apart()
	_pockets(Vector2i(0, -8), Vector2i(0, 0), bases, "primeiro salão")
	for r in [0, 1, VictoryLayout.SECRET]:
		VictoryLayout.south[r] = 1
	for r in 2:
		VictoryLayout.north[r] = 1
	Gen.configure(SiteTheme.current())
	_pockets(Vector2i(0, -40), Vector2i(0, -20), bases, "portas abertas")
	_pockets(Vector2i(0, -80), Vector2i(0, -70), bases, "segundo salão")
	for r: int in [2, 3]:
		VictoryLayout.south[r] = 1
		VictoryLayout.north[r] = 1
	Gen.configure(SiteTheme.current())
	_pockets(Vector2i(0, -124), Vector2i(0, -100), bases, "segundo portão")
	_pockets(Vector2i(0, -170), Vector2i(0, -150), bases, "terceiro salão")
	_marks()
	VictoryLayout.begin()
	Art.begin()
	if not _failed:
		print("VICTORY_LAYOUT_OK")
	quit(int(_failed))


## O que tem de ficar livre, em px: a frente de cada porta, a faixa entre elas, a parede trincada e a chegada do norte.
func _clear() -> Array[Rect2]:
	var out: Array[Rect2] = [Rect2(-96, -1000, 192, 160)]
	for r in 4:
		var x := VictoryLayout.door_px(r, false).x
		var up := float(VictoryLayout.GATE_Y[VictoryLayout.ROOM_GATE[r]] - VictoryLayout.GATE_Y[0]) * 32.0
		out.append(Rect2(x - 100, up - 1000, 200, 260))
		out.append(Rect2(x - 70, up - 1850, 140, 180))
	# A crista do segundo salão: a fenda e a volta larga inteiras, com a chegada dos dois lados.
	for g in VictoryLayout.CREST_GAPS:
		out.append(Rect2(g.x * 32.0, (VictoryLayout.CREST.position.y - 2) * 32.0, (g.y - g.x) * 32.0, (VictoryLayout.CREST.size.y + 4) * 32.0))
	return out


func _piece(p: Vector3i, bases: Array[Vector3]) -> void:
	var tall := p.z < Art.LOW
	var reach := 20.0
	var any := false
	for b in Art.BASES:
		if int(b.x) != p.z:
			continue
		any = true
		var at := Vector2(p.x + b.y, p.y + Art.BASE_Y)
		bases.append(Vector3(at.x, at.y, b.z))
		reach = maxf(reach, absf(b.y) + b.z)
		for area in _clear():
			_check(not area.grow(b.z).has_point(at), "peça %s na passagem %s" % [p, area])
		_check(VictoryLayout.room_at(at) < 0, "peça %s dentro de sala" % p)
	_check(any == tall, "peça %s: alta sem base, ou baixa com base" % p)
	for x in range(floori((p.x - reach) / 32.0), floori((p.x + reach) / 32.0) + 1):
		var t := Vector2i(x, floori((p.y + Art.BASE_Y) / 32.0))
		_check(Gen.terrain(t.x, t.y) == Gen.FLOOR, "peça %s fora do chão em %s" % [p, t])
		for y in range(floori((p.y - (100.0 if tall else 20.0)) / 32.0), floori((p.y + 12.0) / 32.0) + 1):
			_check(Gen.special_at(x, y) < 0 and Gen.chest_at(x, y, 4.0) < 0, "peça %s tampa altar ou baú em %d,%d" % [p, x, y])
	var spots: Array[Vector3] = []
	var room := Art.room_of(p.x >> 5, p.y >> 5)
	if room >= 0:
		Art.begin()
		Art.pieces(p.x >> 5, p.y >> 5, 20, spots)
		_check(spots.is_empty(), "peça %s aparece antes da sala" % p)
		Art.shown[room] = 1
	Art.pieces(p.x >> 5, p.y >> 5, 20, spots)
	_check(spots.any(func(q: Vector3) -> bool: return Vector2i(int(q.x), int(q.y)) == Vector2i(p.x, p.y)), "peça %s fora do tile dela" % p)


func _apart() -> void:
	for i in Art.PLACED.size():
		var a := Art.PLACED[i]
		for j in i:
			var b := Art.PLACED[j]
			if a.z < Art.LOW and b.z < Art.LOW:
				_check(absi(a.y - b.y) > 60 or absi(a.x - b.x) > 110, "peças %s e %s encostadas" % [a, b])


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
	var c := VictoryLayout.center(0)
	_check(Art.room_of(c.x, c.y) == 0 and Art.room_of(0, -20) == -1, "sala do tile")
	_check(Art.unseen(c.x, c.y) and not Art.unseen(c.x, -31), "a sala fechada parece rocha; o recuo da porta, não")
	Art.shown[0] = 1
	_check(not Art.unseen(c.x, c.y), "a sala aberta aparece")
	_check(Art.mark(0, 0) == 0, "sem entulho no começo")
	VictoryLayout.buried = -20
	_check(Art.mark(0, 0) == 1 and Art.mark(0, -21) == 0, "entulho ao sul da linha")
	VictoryLayout.begin()
